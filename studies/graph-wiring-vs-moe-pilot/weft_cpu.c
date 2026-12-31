/* Integer reference machine. All heads propose, one program executes.
   No data-dependent early exits or variable-sized model allocations. */
#include <stdint.h>
#include <stddef.h>
#include <string.h>

typedef int32_t I;
enum { N=64, K=5, L=10, D=43, F=4 };
typedef struct { I ref, cue, op[2], lit[2]; } Packet;
typedef struct { I k, hops, z[2], end, link[3][L], live[L]; Packet p[L]; } Input;
typedef struct { I pick[K], route[K], trace[12][3], answer[2]; } Label;
typedef struct { I rand[K], pick[K], route[K]; } Hints;
typedef struct { I pick[K], route[K], a[12], answer[2], nearest; } Result;
typedef struct { I hist[D], tape[K], answer[2]; } Example;
typedef struct { I gate[F][F], bank[F][F], prior[K+1][F]; } Weights;
typedef struct { Weights w; Example mem[N]; } Model;
typedef struct {
    uint64_t rows, tokens, gate_votes, expert_trials, histograms, spans, attention_cells,
             path_cells, distances, logits, proposals, calls, products, adaptations;
} Cost;
typedef struct {
    I hist[D], select[K], program[K], state[2], next[2], candidates[6];
} Scratch;
typedef struct {
    Model m;
    Weights support;
    Example temporary;
    Scratch s;
    Cost fit, eval;
} Arena;
_Static_assert(sizeof(Input)==420 && sizeof(Label)==192 && sizeof(Result)==100, "format");

size_t arena_bytes(void){return sizeof(Arena);}
size_t weights_bytes(void){return sizeof(Weights);}
size_t model_bytes(void){return sizeof(Model);}
size_t cost_bytes(void){return sizeof(Cost);}
void costs(Arena *a, Cost *out){out[0]=a->fit; out[1]=a->eval;}
void clear_cost(Arena *a){memset(&a->eval,0,sizeof(Cost));}

static I top(const I *v) {
    I best=0;
    for(I i=1;i<F;i++) best=(v[i]>v[best]) ? i : best;
    return best;
}

static void features(const Input *x, const I *pick, I *v, Cost *c) {
    memset(v,0,D*sizeof(I));
    for(I i=0;i<x->k;i++){
        const Packet *p=&x->p[2*i+pick[i]];
        v[p->lit[0]]++;
        v[17+p->lit[1]]++;
        v[34+p->cue]++;
        v[38+p->op[0]]++;
        v[38+p->op[1]]++;
    }
    v[D-1]=x->k;
    c->histograms+=5*x->k;
}

/* Pretrain once per arm. Both adaptation fits visit identical local demonstrations.
   Only the specified sixteen target scores are installed. */
void train(Arena *a, const Input *xs, const Label *ys, I n, I base, I shift){
    memset(a,0,sizeof(Arena));
    Cost *c=&a->fit;
    for(I r=0;r<n;r++){
        I target=(shift!=0) & (r>=48);
        Weights *w=target ? &a->support : &a->m.w;
        Example *e=target ? &a->temporary : &a->m.mem[r];
        const Input *x=&xs[r];
        const Label *y=&ys[r];
        features(x,y->pick,e->hist,c);
        memcpy(e->tape,y->route,sizeof(e->tape));
        memcpy(e->answer,y->answer,sizeof(e->answer));
        for(I i=0;i<x->k;i++){
            const Packet *p=&x->p[2*i+y->pick[i]];
            for(I j=0;j<F;j++){
                I hit=(j==y->route[i]);
                w->gate[p->cue][j]+=hit;
                w->prior[i][j]+=hit;
                w->prior[K][j]+=hit;
                c->gate_votes++;
            }
        }
        for(I i=0;i<2*x->k+2;i++){
            I id=(i>=2*x->k) ? x->end : x->p[2*(i/2)+y->pick[i/2]].op[i%2];
            for(I j=0;j<F;j++){
                I z=((base+j)*y->trace[i][0]+y->trace[i][1])%17;
                w->bank[id][j]+=(z==y->trace[i][2]);
                c->expert_trials++;
            }
        }
        c->tokens+=sizeof(Input)/sizeof(I);
        c->rows++;
    }
    if(shift){
        I (*dest)[F]=shift==1 ? a->m.w.gate : a->m.w.bank;
        I (*src)[F]=shift==1 ? a->support.gate : a->support.bank;
        memcpy(dest,src,F*F*sizeof(I));
        c->adaptations=F*F;
    }
}

/* Dense dot product on one-hot foreign keys. With unique keys the dot is 0 or 1. */
static I attend(const I *values, I q, I n, uint64_t *meter) {
    I total=0;
    for(I i=0;i<n;i++){
        total+=(q==i)*values[i];
        (*meter)++;
    }
    return total;
}

static I evidence(const Input *x, I key, I spans, I closure, Cost *c) {
    I n=2*x->k;
    I fused=attend(x->link[0],key,n,&c->attention_cells);
    c->spans++;
    I start[2]={key,fused};
    I q=attend(x->link[spans],start[spans],n,&c->attention_cells);
    I r=attend(x->link[spans+1],q,n,&c->attention_cells);
    I last=attend(x->link[2],r,n,&c->path_cells);
    /* Only a terminal can cast a dense vote. H adds the transitive root mask. */
    I done=(spans+2>=x->hops);
    I terminal[2]={last,r};
    I dense=attend(x->live,r,n,&c->attention_cells)*done;
    I mask=attend(x->live,terminal[done],n,&c->path_cells);
    I votes[2]={dense,mask};
    return votes[closure];
}

/* Equal-width scalar work. Graph mode gathers just the two operands.
   MoE has a fixed bus (left,right,literal), with expert-specific coefficients. */
static I execute(I left, I right, I literal, I a, I route, I lane, I moe, Cost *c) {
    I swap=lane^(route&1), mix=route>>1;
    I bus[3]={left,right,literal};
    I gathered[3]={swap, mix ? 1-swap : 2, 2};
    I dense[3]={a*(1-swap)+mix*swap, a*swap+mix*(1-swap), 1-mix};
    I sparse[3]={a,1,0};
    I total=0;
    for(I j=0;j<3;j++){
        I addresses[2]={gathered[j],j};
        I weights[2]={sparse[j],dense[j]};
        total+=weights[moe]*bus[addresses[moe]];
        c->products++;
    }
    c->calls++;
    return total%17;
}

static void forward(Arena *a, const Input *x, const Hints *hint, Result *out,
                    I train_n, I base, I spans, I closure, I mode, I answer_nn){
    Cost *c=&a->eval;
    const Model *m=&a->m;
    Scratch *s=&a->s;
    memset(out,0,sizeof(Result));
    c->rows++;
    c->tokens+=sizeof(Input)/sizeof(I);
    for(I i=0;i<x->k;i++){
        I u=evidence(x,x->p[2*i].ref,spans,closure,c);
        I v=evidence(x,x->p[2*i+1].ref,spans,closure,c);
        I picks[2]={v>u,hint->pick[i]};
        out->pick[i]=s->select[i]=picks[mode==5];
    }
    features(x,s->select,s->hist,c);
    I best=1000000, near=0;
    for(I i=0;i<train_n;i++){
        I sum=0;
        for(I j=0;j<D;j++){
            I d=m->mem[i].hist[j]-s->hist[j];
            sum+=d*d;
            c->distances++;
        }
        near=sum<best ? i : near;
        best=sum<best ? sum : best;
    }
    out->nearest=near;
    const Example *nn=&m->mem[near];
    memcpy(s->state,x->z,sizeof(x->z));
    for(I i=0;i<x->k;i++){
        const Packet *p=&x->p[2*i+s->select[i]];
        const I *prior=m->w.prior[i];
        I seen=prior[0]+prior[1]+prior[2]+prior[3];
        I modal[2]={top(m->w.prior[K]),top(prior)};
        s->candidates[0]=0;
        s->candidates[1]=top(m->w.gate[p->cue]);
        s->candidates[2]=modal[seen>0];
        s->candidates[3]=nn->tape[i%nn->hist[D-1]];
        s->candidates[4]=hint->rand[i];
        s->candidates[5]=hint->route[i];
        c->proposals+=6;
        c->logits+=3*F;
        /* The top-1 expert ID is also the observable route for a dense-bus MoE. */
        I route=out->route[i]=s->program[i]=s->candidates[mode==6 ? 1 : mode];
        for(I j=0;j<2;j++){
            I coeff=out->a[2*i+j]=base+top(m->w.bank[p->op[j]]);
            c->logits+=F;
            s->next[j]=execute(s->state[0],s->state[1],p->lit[j],coeff,route,j,mode==6,c);
        }
        memcpy(s->state,s->next,sizeof(s->state));
    }
    for(I j=0;j<2;j++){
        I coeff=out->a[2*x->k+j]=base+top(m->w.bank[x->end]);
        c->logits+=F;
        I y=execute(s->state[0],s->state[1],0,coeff,2*(base==2),j,mode==6,c);
        I choices[2]={y,nn->answer[j]};
        out->answer[j]=choices[answer_nn];
    }
}

void batch(Arena *a, const Input *xs, const Hints *h, Result *ys, I count,
           I n, I base, I spans, I closure, I mode, I answer_nn){
    for(I i=0;i<count;i++)
        forward(a,&xs[i],&h[i],&ys[i],n,base,spans,closure,mode,answer_nn);
}
