"""Event timings and numerical checks for sparse and dense transports."""
import math
from pathlib import Path
import statistics
import sys
import torch
from torch import nn
import triton
import triton.language as tl
sys.path.insert(0,str(Path(__file__).resolve().parent))
from gpu_common import start,clean,save,Meter
from triton_matching_cayley import matching,schedule,eager

SHIFTS = (1,2,3,4)
WIDTHS = (64,128,256,512,1024)
N = 4096


@triton.jit
def _factor(A,FACT,M,G:tl.constexpr):
    # One independent bordered tridiagonal factorization per cycle.
    r = tl.program_id(0)
    lo = r*M
    # For two vertices the interior and wrap contacts share one entry of I-B.
    top = tl.where(M==2,tl.load(A+lo),0.) - tl.load(A+lo+M-1)
    bottom = -top
    diag = 1.0
    border = 1.0
    for j in range(0,M-1):
        inv = 1.0/diag
        off = tl.load(A+lo+j)
        tl.store(FACT+4*(lo+j),inv)
        tl.store(FACT+4*(lo+j)+1,off)
        tl.store(FACT+4*(lo+j)+2,top)
        tl.store(FACT+4*(lo+j)+3,bottom)
        border -= bottom*inv*top
        diag = 1.+off*off*inv
        extra = tl.where(j==M-3,tl.load(A+lo+j+1),0.)
        top = extra+off*inv*top
        bottom = -extra-off*inv*bottom
    tl.store(FACT+4*(lo+M-1),1./border)


@triton.jit
def _border(X,FACT,Y,M,D:tl.constexpr,S:tl.constexpr,B:tl.constexpr):
    # Contiguous right hand sides. The output buffer doubles as forward scratch.
    rows = tl.program_id(0)*B+tl.arange(0,B)
    r = tl.program_id(1)
    lo = r*M
    last = ((r+(M-1)*S)%D)*4096+rows
    tail = 2.*tl.load(X+last)
    prior = tl.full((B,),0.,tl.float32)
    for j in range(0,M-1):
        i = ((r+j*S)%D)*4096+rows
        fact = FACT+4*(lo+j)
        q = (2.*tl.load(X+i)+prior)*tl.load(fact)
        tail -= tl.load(fact+3)*q
        tl.store(Y+i,q)
        prior = tl.load(fact+1)*q
    tail *= tl.load(FACT+4*(lo+M-1))
    tl.store(Y+last,tail-tl.load(X+last))
    following = tl.full((B,),0.,tl.float32)
    for k in range(0,M-1):
        j = M-2-k
        i = ((r+j*S)%D)*4096+rows
        fact = FACT+4*(lo+j)
        following = tl.load(Y+i)-tl.load(fact)*(tl.load(fact+1)*following+tl.load(fact+2)*tail)
        tl.store(Y+i,following-tl.load(X+i))


def solve_cycle(x,a,s):
    d,n = x.shape
    if n!=4096 or not x.is_contiguous() or x.dtype!=torch.float32:
        raise ValueError("cycle path expects 4096 contiguous fp32 columns")
    g = math.gcd(d,s)
    m = d//g
    y = torch.empty_like(x)
    fact = a.new_empty((d,4))
    _factor[(g,)](a,fact,m,g,num_warps=1)
    _border[(n//32,g)](x,fact,y,m,d,s,32,num_warps=1)
    return y


class Cycle(torch.autograd.Function):
    @staticmethod
    def forward(ctx,x,a,order):
        y = x.t().contiguous()
        states = [y]
        for k,s in enumerate(SHIFTS):
            y = solve_cycle(y,a[k],s)
            states.append(y)
        ctx.save_for_backward(a,order,*states)
        return y.t().contiguous()

    @staticmethod
    def backward(ctx,g):
        a,order,*states = ctx.saved_tensors
        grad = g.t().contiguous()
        da = torch.empty_like(a)
        for k in reversed(range(len(SHIFTS))):
            s = SHIFTS[k]
            prev = solve_cycle(grad,-a[k],s)
            h = (grad+prev)*.5
            mid = states[k]+states[k+1]
            da[k] = (h.roll(-s,0)*mid-mid.roll(-s,0)*h).sum(1)[order[k]]
            grad = prev
        return grad.t().contiguous(),da,None


def orders(d):
    return torch.tensor([[(r+i*s)%d for r in range(math.gcd(d,s))
                          for i in range(d//math.gcd(d,s))] for s in SHIFTS],device="cuda")


def cycle_reference(x,a,order):
    d = x.size(-1)
    eye = torch.eye(d,device=x.device,dtype=x.dtype)
    for u,t,s in zip(order,a,SHIFTS):
        m = torch.zeros_like(eye)
        m[(u+s)%d,u] = t
        b = m-m.t()
        x = torch.linalg.solve(eye-b,(eye+b)@x.t()).t()
    return x


def euler(x,a):
    y = x
    for t,s in zip(a,SHIFTS):
        y = y+2*((x*t).roll(s,-1)-t*x.roll(-s,-1))
    return y


def dense(x,a,eye):
    b = a-a.t()
    return torch.linalg.solve(eye-b,(eye+b)@x.t()).t()


def rel(x,y):
    return float((x.double()-y).norm()/y.norm())


def compare(fn,x,a,g):
    u = x.detach().requires_grad_()
    v = a.detach().requires_grad_()
    y = fn(u,v)
    return (y.detach(),)+torch.autograd.grad(y,(u,v),g)


def errors(test,ref):
    return dict(max_abs=float((test[0]-ref[0]).abs().max()),
                dx_rel=rel(test[1],ref[1]),da_rel=rel(test[2],ref[2]))


def correctness(d):
    idx = schedule(d,SHIFTS)
    fn = lambda x,a: matching(x,a,idx)
    ref = lambda x,a: eager(x,a,idx)
    x = torch.empty((64,d),device="cuda").uniform_(-1,1)
    a = torch.empty((8,d//2),device="cuda").uniform_(-.3,.3)
    g = torch.randn_like(x)
    args = [t.double() for t in (x,a,g)]
    exact = compare(ref,*args)
    fp32 = errors(compare(fn,x,a,g),exact)
    fp64 = errors(compare(fn,*args),exact)
    # Symmetric fourth-order directional differences on the unfused reference.
    u,v,r = args
    for name,dx,da,grad in [("x",torch.randn_like(u),torch.zeros_like(v),exact[1]),
                            ("a",torch.zeros_like(u),torch.randn_like(v),exact[2])]:
        direction = dx if name=="x" else da
        direction.div_(direction.abs().max())
        h = .0005
        def response(i):
            return ref(u+i*h*dx,v+i*h*da)
        diff = ((8*(response(1)-response(-1))-(response(2)-response(-2)))*r).sum()/(12*h)
        want = (grad*direction).sum()
        fp64["fd_"+name] = float(((diff-want)/want).abs())
    return dict(d=d,fp32=fp32,fp64=fp64)


def drift(d):
    idx = schedule(d,SHIFTS)
    x = torch.randn((64,d),device="cuda")
    a = torch.empty((4,d),device="cuda").uniform_(-.025,.025)
    packed = torch.stack([a[k//2,pair[0].long()] for k,pair in enumerate(idx)])
    result = {}
    for precision,dtype in [("fp32",torch.float32),("bf16",torch.bfloat16)]:
        for name in ("matching","euler"):
            y = x.to(dtype)
            q = y.double().square().sum(1)
            for _ in range(256):
                y = matching(y,packed,idx) if name=="matching" else euler(y,a).to(dtype)
            result[precision+"_"+name] = float((y.double().square().sum(1)/q-1).abs().max())
    return dict(d=d,**result)


def measure(call,repeats):
    for _ in range(5):
        call()
    torch.cuda.synchronize()
    samples = []
    for _ in range(7):
        a,b = torch.cuda.Event(enable_timing=True),torch.cuda.Event(enable_timing=True)
        a.record()
        for _ in range(repeats):
            call()
        b.record()
        b.synchronize()
        samples.append(a.elapsed_time(b)*1000/repeats)
    return dict(us=statistics.median(samples),samples_us=samples)


def sweep(d):
    x = torch.randn((N,d),device="cuda",requires_grad=True)
    a = torch.randn((4,d),device="cuda")*.03
    g = torch.randn_like(x)
    idx = schedule(d,SHIFTS)
    order = orders(d)
    seq = a.gather(1,order).requires_grad_()
    packed = torch.stack([a[k//2,pair[0].long()] for k,pair in enumerate(idx)]).requires_grad_()
    linear = nn.Linear(d,d,bias=False,device="cuda")
    cases = [
        ("matching",lambda:matching(x,packed,idx),packed),
        ("eager",lambda:eager(x,packed,idx),packed),
        ("cycle",lambda:Cycle.apply(x,seq,order),seq),
        ("linear",lambda:linear(x),linear.weight),
        ("euler",lambda:euler(x,a),a.requires_grad_())]
    if d<=512:
        eye = torch.eye(d,device="cuda")
        skew = (torch.randn_like(eye)*.01).requires_grad_()
        cases.append(("dense_solve",lambda:dense(x,skew,eye),skew))
    check = errors(compare(lambda x,a:Cycle.apply(x,a,order),x,seq,g),
                   compare(lambda x,a:cycle_reference(x,a,order),x.double(),seq.double(),g.double()))
    if max(check.values())>1e-4:
        raise ArithmeticError(check)
    result = {}
    for name,fn,par in cases:
        reps = 3 if name in ("cycle","dense_solve","eager") else 12
        with torch.no_grad():
            fwd = measure(fn,reps)
        both = measure(lambda:torch.autograd.grad(fn(),(x,par),g),reps)
        for item,count in ((fwd,2),(both,4)):
            item["useful_gb_s"] = count*x.numel()*4/(item["us"]*1000)
        result[name] = dict(forward=fwd,training=both)
    copy = torch.empty_like(x)
    with torch.no_grad():
        copy_time = measure(lambda:copy.copy_(x),24)
    return dict(d=d,times=result,cycle_check=check,
                copy_gb_s=8*x.numel()/(copy_time["us"]*1000))


def gates(checks,rows):
    numerical = all(r["fp32"]["max_abs"]<1e-6 and
                    max(r["fp32"][k] for k in ("dx_rel","da_rel"))<1e-4 and
                    max(r["fp64"].values())<1e-10 for r in checks)
    wins = {}
    for key in ("forward","training"):
        wins[key] = {base:[r["d"] for r in rows if r["times"]["matching"][key]["us"]
                           <r["times"][base][key]["us"]] for base in ("linear","cycle","eager")}
    shared = sorted(set.intersection(*(set(wins[k][b]) for k in wins for b in ("linear","cycle"))))
    return dict(numerical=numerical,winning_widths=wins,first_common=shared[0] if shared else None,
                K1=numerical and bool(shared))


def main():
    start()
    torch.manual_seed(816)
    torch.backends.cuda.matmul.allow_tf32 = False
    checks,depth,rows = [],[],[]
    peak = 0
    for d in (16,*WIDTHS):
        checks.append(correctness(d))
        print(checks[-1],flush=True)
        depth.append(drift(d))
        print(depth[-1],flush=True)
        peak = max(peak,torch.cuda.max_memory_allocated())
        clean()
    for d in WIDTHS:
        row = sweep(d)
        rows.append(row)
        print(d,{k:[v[m]["us"] for m in ("forward","training")]
                 for k,v in row["times"].items()},flush=True)
        peak = max(peak,torch.cuda.max_memory_allocated())
        clean()
    result = dict(device="sm86",compiler=triton.__version__,batch=N,shifts=SHIFTS,
                  checks=checks,depth256=depth,sweep=rows,peak_mib=peak/2**20,**gates(checks,rows))
    save("TRITON_GPU_BENCH.json",result)


if __name__=="__main__":
    main()
