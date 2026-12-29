// The synthesis executable does not link this file. All held-out trajectories
// instrument the same set of counterfactual proposals at their own weights.
#include "local.hpp"
#include <iostream>

using namespace lab;
namespace {
enum Method { LOCAL, SGD, ADAM, CHL, FA, FLIP, PERM, CENTER, WIDE, GATED, COUNT };
struct Audit {
    std::array<int,COUNT> equal{},active{};
    int writes=0,changes=0;
};
struct Instruments {
    Edges first{},second{},c1{},c2{};
    std::array<int,E> perm;
    Rng flips;
    explicit Instruments(int seed): flips{stream(seed,34)} {
        Rng r{stream(seed,33)};
        // Fixed nonzero cyclic permutation within each layer.
        int a=1+r.pick(K-1),b=1+r.pick(J-1);
        for (int k=0;k<E;++k) perm[k]=k<K?(k+a)%K:K+(k-K+b)%J;
        c1.fill(1);
        c2.fill(1);
    }
    void visit(Network &n,const Data &a,const Phase &ph,const Sample &ex,
               int method, double rate, Audit &audit) {
        Row clamped{},centered{};
        for (int j=0;j<H;++j) {
            clamped[j]=grid(n.u[j]+a.s*n.w[K+j]*ex.target,a.m);
            centered[j]=grid(n.u[j]+a.s*n.w[K+j]*ph.d,a.m);
        }
        clamped[H]=centered[H]=1;
        const Edges proposal=n.step,before=n.w;
        Rng mask=n.drops;
        for (int k=0;k<E;++k) {
            double g,fa,chl,center,wide,gate=1;
            if (k<K) {
                int j=k/I;
                double x=ex.x[k%I],sx=a.s*x;
                // Identity estimator for the rounding map, zero outside the box.
                gate=(std::abs(n.u[j])<1);
                wide=sx*a.s*ph.d*n.w[K+j];
                double b=sx*a.s*ph.d*gate;
                g=b*n.w[K+j];
                fa=b*n.v[j];
                chl=sx*(clamped[j]-n.h[j]);
                center=sx*(centered[j]-n.h[j]);
            } else {
                int j=k-K;
                wide=g=fa=a.s*n.h[j]*ph.d;
                chl=a.s*(clamped[j]*ex.target-n.h[j]*n.out);
                center=a.s*(centered[j]*ex.target-n.h[j]*n.out);
            }
            // One local clock per edge. Rejected writes leave all registers intact.
            bool take=a.task!=4 || mask.pick(5)>=2;
            double m=.9*first[k]+.1*g, v=.999*second[k]+.001*g*g;
            double p=.9*c1[k],q=.999*c2[k];
            double adam=(m/(1-p))/(std::sqrt(v/(1-q))+1e-8);
            if (take) {
                first[k]=m; second[k]=v; c1[k]=p; c2[k]=q;
            }
            double deltas[COUNT]={proposal[k],g,adam,chl,fa,flips.bit()*proposal[k],
                                   proposal[perm[k]],center,wide,gate*proposal[k]};
            for (int r=0;r<COUNT;++r) {
                audit.equal[r]+=(deltas[r]*g>0);
                audit.active[r]+=(deltas[r]!=0);
            }
            n.step[k]=deltas[method];
            audit.writes+=take;
        }
        n.commit(a,rate);
        for (int k=0;k<E;++k) audit.changes+=(before[k]!=n.w[k]);
    }
};
void job(int seed,int task,int bits,int direct,int method,int exp,int steps,
         const Program &p) {
    Data a(seed,task,bits,direct);
    Network n(a);
    Instruments instrument(seed);
    Audit audit;
    double rate=std::ldexp(1.,exp);
    for (int t=0;t<steps;++t) {
        const auto &ex=a.train[t];
        n.forward(ex.x,a);
        Phase phase(p,n,a,ex.target);
        // Post-selection interventions only. These routes cannot occur in search.
        if (p.route>=4) {
            for (int j=0;j<H;++j) {
                phase.link[j]=(p.route==4?0.:-sign(n.w[K+j]));
                phase.push[j]=a.s*phase.link[j]*phase.d;
                phase.plus[j]=grid(n.u[j]+phase.push[j],a.m);
            }
        }
        phase.propose(n,a,ex,p);
        // Shortlisting with only the selected circuit enabled.
        if (method==LOCAL && steps<N) n.commit(a,rate);
        else instrument.visit(n,a,phase,ex,method,rate,audit);
    }
    for (int j=0;j<3;++j) std::cout<<(j==0||task==2?n.score(a,j,T):-1)<<' ';
    std::cout<<audit.writes<<' '<<audit.changes;
    for (int r=0;r<COUNT;++r) std::cout<<' '<<audit.active[r]<<' '<<audit.equal[r];
    std::cout<<'\n';
}
}
int main() {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    int seed,task,bits,direct,method,exp,steps;
    while (std::cin>>seed>>task>>bits>>direct>>method>>exp>>steps) {
        Program p;
        std::cin>>p.input>>p.route>>p.len;
        if (method<0||method>=COUNT||steps<1||steps>N||p.input<0||p.input>=P||
            p.len<1||p.len>L||p.route<0||p.route>=6) return 2;
        for (auto &g:p.tape) {
            if (!(std::cin>>g.op>>g.port)||g.op<0||g.op>=O||g.port<0||g.port>=P) return 3;
        }
        job(seed,task,bits,direct,method,exp,steps,p);
    }
}
