"""Adaptive implicit sequence training. All state and adjoint ticks are monitored."""
from pathlib import Path
import sys, math
sys.path.insert(0,str(Path(__file__).resolve().parent))
from nvml_meter import torch,run,cleanup
from inputs import read,need,digest
from torch import nn
from torch.nn import functional as F

ARMS={'Base':0,'Signed':-2,'WrongSign':2,'InertialWave':None}
DT=.65
EPS=1.e-4
D=128

class Monitor:
    def __init__(self):
        self.data={}
    def tick(self,key,k,xnorm,res):
        need(math.isfinite(res) and 0<=xnorm<4,'unstable tick')
        record=self.data.setdefault(key,dict(ticks=0,solves=0,max_ratio=[],max_residual=[],worst_exit=0.,hist={}))
        if k>len(record['max_ratio']):
            record['max_ratio'].append(0.)
            record['max_residual'].append(0.)
        for tag,v in [('max_ratio',xnorm),('max_residual',res)]:
            record[tag][k-1]=max(record[tag][k-1],v)
        record['ticks']+=1
        if res<EPS:
            record['solves']+=1
            record['worst_exit']=max(record['worst_exit'],res)
            h=record['hist']
            h[str(k)]=h.get(str(k),0)+1

def lag(x,d,adjoint):
    d=min(d,x.size(1))
    return F.pad(x[:,d:],(0,0,0,d)) if adjoint else F.pad(x[:,:-d],(0,0,d,0))

def solve(rhs,a,b,gamma,d,adjoint,monitor):
    x=torch.zeros_like(rhs)
    denom=rhs.norm().clamp_min(1e-30)
    if gamma is None:
        # L = diag(a) - diag(b) S_d. a is constant across time per lane.
        def op(z):
            return a*z-(lag(b*z,d,True) if adjoint else b*lag(z,d,False))
        drag=torch.exp(-2*DT*a.sqrt())
        v=torch.zeros_like(x)
        residual=rhs
    else:
        K=torch.complex(a,-b if adjoint else b)
        B=complex(1,-gamma if adjoint else gamma)
        c=.5*DT*B*K
        M=(1-c)/(1+c)
        f=DT*B*rhs/(1+c)
    for k in range(1,65):
        if gamma is None:
            v=v+(.5*DT)*residual
            x=x+(.5*DT)*v
            v=drag*v
            x=x+(.5*DT)*v
            residual=rhs-op(x)
            v=v+(.5*DT)*residual
        else:
            x=M*x+f
            residual=rhs-K*x
        mag,err=(torch.stack((x.norm(),residual.norm()))/denom).tolist()
        monitor.tick('adjoint' if adjoint else 'forward',k,mag,err)
        if err<EPS:
            return x
    raise RuntimeError('64 ticks censored')

class Equilibrium(torch.autograd.Function):
    @staticmethod
    def forward(ctx,r,a,b,gamma,d,monitor):
        x=solve(r,a,b,gamma,d,False,monitor)
        ctx.save_for_backward(x,a,b)
        ctx.gamma,ctx.d,ctx.monitor=gamma,d,monitor
        return x
    @staticmethod
    def backward(ctx,g):
        x,a,b=ctx.saved_tensors
        y=solve(g,a,b,ctx.gamma,ctx.d,True,ctx.monitor)
        ba=-(y.conj()*x).real
        db=(y.conj()*lag(x,ctx.d,False)).real if ctx.gamma is None else (y.conj()*x).imag
        return y,ba,db,None,None,None

class Block(nn.Module):
    def __init__(self,d):
        super().__init__()
        self.d=d
        self.norm=nn.LayerNorm(D)
        self.qkv=nn.Linear(D,3*D)
        self.mix=nn.Linear(D,D)
        self.coef=nn.Linear(D,D)
        self.out=nn.Linear(D,D)
    def forward(self,x,gamma,monitor,diagnostic):
        h=self.norm(x)
        n,t,_=x.shape
        q,k,v=self.qkv(h).view(n,t,3,4,32).permute(2,0,3,1,4).unbind()
        context=F.scaled_dot_product_attention(q,k,v,is_causal=True)
        r=self.mix(h+context.transpose(1,2).reshape_as(h))
        a,b=self.coef(h).tanh().chunk(2,-1)
        a=(1+.05*a[:,:1]).expand_as(b)
        b=.19+.07*b
        if diagnostic is not None:
            z=torch.complex(a,b)
            data=dict(a_mean=a.mean().item(),b_mean=b.mean().item(),ratio=(b/a).mean().item())
            if gamma is not None:
                c=.5*DT*complex(1,gamma)*z
                rho=((1-c)/(1+c)).abs()
                data.update(rho=rho.mean().item(),rho_max=rho.max().item())
            diagnostic.append(data)
        r=torch.view_as_complex(r.view(n,t,-1,2))
        sol=Equilibrium.apply(r,a,b,gamma,self.d,monitor)
        return x+self.out(F.silu(torch.view_as_real(sol).reshape_as(h)))

class Model(nn.Module):
    def __init__(self,gamma):
        super().__init__()
        self.gamma=gamma
        self.embedding=nn.Embedding(262,D)
        self.layers=nn.ModuleList(Block(d) for d in (1,2,4,8))
        self.norm=nn.LayerNorm(D)
        self.head=nn.Linear(D,256)
        self.binary=nn.Linear(D,2)
    def forward(self,ids,mon,diag=None):
        h=self.embedding(ids)
        for layer in self.layers:
            h=layer(h,self.gamma,mon,diag)
        return self.norm(h)

def audit(gamma):
    # Compare the actual implicit VJP against exact FP64 autograd on a small triangular system.
    gen=torch.Generator().manual_seed(14000)
    r=torch.randn(2,8,3,generator=gen,dtype=torch.complex128,requires_grad=True)
    a=torch.full(r.shape,1.02,dtype=torch.float64,requires_grad=True)
    b=(.12+.14*torch.rand(r.shape,generator=gen,dtype=torch.float64)).requires_grad_()
    g=torch.randn(r.shape,generator=gen,dtype=r.dtype)
    x=Equilibrium.apply(r,a,b,gamma,2,Monitor())
    if gamma is None:
        v=[]
        for i in range(8):
            v.append((r[:,i]+(b[:,i]*v[i-2] if i>=2 else 0))/a[:,i])
        ref=torch.stack(v,1)
    else:
        ref=r/torch.complex(a,b)
    def gradients(z):
        return torch.autograd.grad(z,(r,a,b),g)
    err=[float((u-v).norm()/v.norm()) for u,v in zip(gradients(x),gradients(ref))]
    need(max(err)<.001,'implicit VJP')
    return err

def inputs_for(seed):
    w=read('windows.json')
    data={k:torch.tensor([list(bytes.fromhex(h)) for _,_,h in a],device='cuda') for k,a in w.items() if k.startswith('wiki')}
    gen=torch.Generator().manual_seed(seed+10000)
    def phase(count,length):
        x=torch.randint(0,2,(count,length),generator=gen)
        y=x[:,0]^x[:,-1]
        x+=256
        x[:,0]+=2
        x[:,-1]+=4
        return x.cuda(),y.cuda()
    order=torch.randperm(2048,generator=gen)
    data['train']=data['wiki_train'][order]
    data['phase']=phase(2048,64)
    data['eval']={t:phase(512,t) for t in (64,128,256)}
    return data

def train(model,opt,data,steps):
    losses=[]
    mon=Monitor()
    phase,label=data['phase']
    for i in range(steps):
        sl=slice(i*16,(i+1)*16)
        ids=data['train'][sl]
        opt.zero_grad(set_to_none=True)
        h=model(torch.cat([ids[:,:-1],phase[sl]]),mon)
        ce=F.cross_entropy(model.head(h[:16]).reshape(-1,256),ids[:,1:].reshape(-1))
        binary=F.cross_entropy(model.binary(h[16:,-1]),label[sl])
        (ce+binary).backward()
        nn.utils.clip_grad_norm_(model.parameters(),1.,error_if_nonfinite=True)
        opt.step()
        losses.append([ce.item(),binary.item()])
    return losses,mon.data

@torch.no_grad()
def evaluate(model,data):
    mon=Monitor()
    scores={}
    diag=[]
    for key in ('wiki_validation','wiki_test','wiki_test128','wiki_test256'):
        vals=[]
        for j,batch in enumerate(data[key].split(16)):
            h=model(batch[:,:-1],mon,diag if key=='wiki_test' and j==0 else None)
            loss=F.cross_entropy(model.head(h).flatten(0,1),batch[:,1:].reshape(-1),reduction='none')
            vals.extend(loss.reshape(len(batch),-1).mean(1).tolist())
        scores[key]=dict(windows=vals,nll=sum(vals)/len(vals))
    for t,(x,y) in data['eval'].items():
        pred=torch.cat([model.binary(model(b,mon)[:,-1]).argmax(1) for b in x.split(32)])
        scores[str(t)]=dict(correct=int((pred==y).sum()),total=len(y),accuracy=float((pred==y).float().mean()))
    return dict(metrics=scores,learned=diag,solves=mon.data)

@torch.no_grad()
def decode(model,prompt):
    mon=Monitor()
    x=prompt
    for _ in range(64):
        pred=model.head(model(x,mon)[:,-1]).argmax(1,keepdim=True)
        x=torch.cat((x,pred),1)
    return dict(solves=mon.data,output_sha=digest(x.tolist()))

def study(board,pre):
    out=[]
    checks={arm:audit(gamma) for arm,gamma in ARMS.items()}
    for i,seed in enumerate(pre['seeds']):
        data=inputs_for(seed)
        for j in range(4):
            arm=list(ARMS)[(i+j)%4]
            gamma=ARMS[arm]
            def init():
                torch.manual_seed(seed)
                model=Model(gamma).cuda()
                return model,torch.optim.AdamW(model.parameters(),lr=.002,weight_decay=.01,fused=True)
            model,opt=init()
            train(model,opt,data,2)
            del model,opt
            model,opt=init()
            key=f'{seed}/{arm}/'
            count=sum(p.numel() for p in model.parameters())
            (losses,solves),m=board.measure(key+'train',128*32*64,lambda:train(model,opt,data,128))
            model.eval()
            dec,dm=board.measure(key+'decode',64,lambda:decode(model,data['wiki_test'][:1,:1]))
            ev=evaluate(model,data)
            record=dict(seed=seed,arm=arm,gamma=gamma,parameters=count,vjp=checks[arm],losses=losses,
                        train=solves,train_ms_step=1000*m['wall_s']/128,decode=dec,
                        decode_ms_tok=1000*dm['wall_s']/64,evaluation=ev)
            out.append(record)
            print(seed,arm,record['train_ms_step'],ev['metrics']['wiki_test']['nll'],m['energy_tok_per_j'],flush=True)
            del model,opt
            cleanup()
        del data
    return out
if __name__=='__main__':
    run('E1',study)
