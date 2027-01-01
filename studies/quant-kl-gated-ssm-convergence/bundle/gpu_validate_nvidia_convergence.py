"""One guarded experiment. The supervisor owns NVML, the worker owns the context."""
import ctypes as ct
import gc
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import threading
import time

SEEDS = (1729, 2718, 3141)
ARMS = ("plain", "H4", "H16", "R4", "R16")
FORMATS = ("MX", "NV")
CASES = ("normal", "tail", "spike", "inverse4", "inverse16")
D = "cuda"


def require(test, why):
    if not test:
        raise RuntimeError(why)


def grid(bits, device):
    values = [i / 512 for i in range(8)]
    values += [(1 + m / 8) * 2**e for e in range(-6, 9) for m in range(8)]
    return t.tensor(values[:-1] if bits == 8 else [0, .5, 1, 1.5, 2, 3, 4, 6],
                    device=device, dtype=t.float64)


def nearest(y, g):
    a = y.abs()
    i = t.searchsorted(g, a.contiguous()).clamp_(1, len(g)-1)
    m = (g[i-1]+g[i]) / 2
    j = i - ((a < m) | ((a == m) & (i % 2 == 1))).long()
    return g[j] * y.sign()


def quant(x, fmt, grids):
    f, h = grids
    mx = fmt == "MX"
    g = f if mx else h
    block = x.reshape(-1, 32 if mx else 16)
    m = block.abs().amax(1, keepdim=True)
    if mx:
        scale = t.exp2(t.log2(m / 448).ceil().clamp(-127, 127))
    else:
        global_scale = t.exp2(t.log2(m.max() / 2688).ceil().clamp(-126, 127))
        scale = f[t.searchsorted(f * (6*global_scale), m).clamp_(1, 126)] * global_scale
        if fmt == "near":
            scale = nearest(m / (6*global_scale),f).clamp_min(1/512)*global_scale
    q = nearest(block / scale, g) * scale
    return q.reshape_as(x), scale.expand_as(block).reshape_as(x)*(16 if mx else 1)


def rotate(x, h, signs=1, inverse=False):
    a = x if inverse else x*signs
    y = (a.reshape(-1, len(h)) @ h).reshape_as(x)
    return y*signs if inverse else y


def had(n, dtype):
    h = t.ones(1, 1, device=D, dtype=dtype)
    while len(h) < n:
        h = t.cat([t.cat([h,h],1), t.cat([h,-h],1)],0)
    return h / n**.5


def measures(**metrics):
    return {k: format(float(v), ".16e") for k,v in metrics.items()}


def policy(x, w, z, fmt, grids):
    a, ra = quant(x, fmt, grids)
    b, rb = quant(w, fmt, grids)
    u = a @ b.T
    lg, lt = u.log_softmax(1), z.log_softmax(1)
    p, q = lg.exp(), lt.exp()
    l = lt-lg
    avg = lambda s: (p*s).sum(1, keepdim=True)
    k = -avg(l)
    rev = (q*l).sum(1, keepdim=True)
    var = avg(l.expm1().square())
    # Predict log-prob and divergence from input residuals and rollout alone.
    delta = (x-a) @ w.T + a @ (w-b).T
    box = ra @ w.abs().T + a.abs() @ rb.T
    span = delta.amax(1,True)-delta.amin(1,True)
    centered = delta-avg(delta)
    v = avg(centered.square())
    scale = (1-span/64).pow(-64)
    kb = t.minimum(span.square()/8, v*scale/2)
    lb = t.minimum(span, centered.abs().amax(1,True)+kb)
    vb = (scale-1).square()/(4*scale)
    # Full distribution IS gradient with a bounded action advantage.
    r = t.linspace(-1,1,w.shape[0],device=D,dtype=x.dtype)
    grad = q*(r-(q*r).sum(1,True))
    def after(penalty):
        h = (z + grad - penalty).log_softmax(1)
        return (h.exp()*(h-lg)).sum(1).mean()
    worst = t.stack([(delta.abs()-box).max(), (l.abs()-lb).max(),
                     (k-kb).max(), (rev-kb).max(), (var-vb).max(),
                     ((z-u)-delta).abs().max(), (avg(l.exp())-1).abs().max()]).max()
    return measures(log_mean=l.abs().mean(), log_max=l.abs().max(), forward=k.mean(),
                    reverse=rev.mean(), ratio_var=var.mean(), square=avg(l.square()).mean(),
                    free=after(0), penalized=after(q*(l-rev)), proxy=after(p*l-q*avg(l)),
                    log_bound=lb.max(), kl_bound=kb.mean(), var_bound=vb.mean(),
                    prior_log=2*box.max(), prior_kl=box.amax(1).square().mean()/2,
                    span=span.max(), defect=worst, logit=(u-z).abs().max(),
                    crest=(x.abs().amax(1)/x.norm(dim=1)).mean())


def policies(seed, grids):
    t.manual_seed(seed)
    args = dict(device=D, dtype=t.float64)
    n, d, v = 128, 256, 256
    h = {i: had(i,t.float64) for i in (4,16)}
    signs = t.randint(2,(d,),device=D)*2-1
    g = t.randn(n,d,**args)
    w = t.randn(v,d,**args) / d**.5
    tail = g / (t.randn(3,n,d,**args).square().mean(0)).sqrt()
    spike = g.clone()
    spike.scatter_(1,t.randint(d,(n,1),device=D),24.)
    unit = lambda x: x / x.norm(dim=1,keepdim=True) * d**.5
    spike = unit(spike)
    rows = []
    for case in CASES:
        weights = w
        if case.startswith("inverse"):
            m = h[int(case[7:])]
            a, weights = (rotate(y,m,signs,True) for y in (spike,w))
        else:
            a = dict(normal=unit(g),tail=unit(tail),spike=spike)[case]
        z = a @ weights.T
        for arm in ARMS:
            x, b = a, weights
            if arm != "plain":
                x, b = (rotate(y,h[int(arm[1:])],signs if arm[0]=="R" else 1)
                        for y in (x,b))
            for fmt in FORMATS:
                rows.append(dict(seed=seed, case=case, arm=arm, fmt=fmt,
                                 **policy(x,b,z,fmt,grids)))
    return rows


def step(s,k,b,d,v):
    u = s*d[:,None]
    return u + k[:,None]*(v-(k*b) @ u)


def wy(s,k,b,d,v):
    # Prefix products over one positive-decay chunk, solve in single precision.
    p = d.float().cumprod(0)
    y, x = (k.float()*b.float()*p).to(s.dtype), (k.float()/p).to(s.dtype)
    lower = (y @ x.T).float().tril(-1)
    rhs = (v-y@s).float()
    sol = t.linalg.solve_triangular(lower,rhs,upper=False,unitriangular=True)
    return ((s+x.T@sol.to(s.dtype)).float()*p[-1,:,None]).to(s.dtype)


def drift(seed, d, grids):
    t.manual_seed(seed+d)
    n, c = 8192, 32
    k = t.nn.functional.normalize(t.randn(n,d,device=D))
    b = t.rand_like(k)
    a = 1-t.rand_like(k)*.01
    v = t.randn(n,c,device=D)*t.rand(n,c,device=D)
    h = had(16,t.float32)
    kr = rotate(k,h)
    score = ((kr[:128] @ kr[128:256].T)-(k[:128] @ k[128:256].T)).abs().max()
    s = t.zeros(d,c,device=D)
    bf, wf, wb = s.bfloat16(),s.clone(),s.bfloat16()
    mx, nv, near = s.clone(), s.double(), s.clone()
    iso, iso_r, broken = s.clone(),s.clone(),s.clone()
    bs = b.mean(1,True).expand_as(b)
    ds = a.mean(1,True).expand_as(a)
    inputs = k,b,a,v
    high = tuple(u.double() for u in inputs)
    low = tuple(u.bfloat16() for u in inputs)
    rows = []
    rel = lambda x,y: (x.float()-y.float()).norm()/y.float().norm()
    for i in range(n):
        args = tuple(u[i] for u in inputs)
        s = step(s,*args)
        bf = step(bf,*(u[i] for u in low))
        mx = quant(step(mx,*args).double(),"MX",grids)[0].float()
        nv = quant(step(nv,*(u[i] for u in high)),"NV",grids)[0]
        near = quant(step(near,*args).double(),"near",grids)[0].float()
        iso = step(iso,k[i],bs[i],ds[i],v[i])
        iso_r = step(iso_r,kr[i],bs[i],ds[i],v[i])
        broken = step(broken,kr[i],b[i],a[i],v[i])
        if (i+1)%64 == 0:
            sl = slice(i-63,i+1)
            wf = wy(wf, *(u[sl] for u in inputs))
            wb = wy(wb, *(u[sl] for u in low))
        if i+1 in (1024,2048,4096,8192):
            rows.append(dict(seed=seed, width=d, length=i+1,
                **measures(attention=score, fp32=rel(wf,s), bf16=rel(wb,bf),
                           bf_ref=rel(bf,s), mx=rel(mx,s), nv=(nv-s).norm()/s.double().norm(), near=rel(near,s),
                           scalar=rel(iso_r,rotate(iso.T,h).T),
                           channel=rel(broken,rotate(s.T,h).T))))
    return rows


def probes(grids):
    dev = dict(device=D,dtype=t.float64)
    res = {}
    for n in (4,16):
        h = had(n,t.float64)
        e = t.eye(n,**dev)[0]
        signs = e*2-1
        res.update(measures(**{f"axis{n}":(h@e).abs().max(),
                               f"aligned{n}":(h@h[0]).abs().max(),
                               f"matched{n}":(h@(signs*(signs*h[0]))).abs().max()}))
    for g in grids:
        mid = (g[1:]+g[:-1])/2
        require(t.equal(nearest(mid,g),g[(t.arange(len(mid),device=D)+1)//2*2]),"ties")
    rows = t.tensor([262143,262144],device=D,dtype=t.int32)
    res["offsets"] = (rows*8192).tolist()
    vals = t.tensor([-1.,1.],**dev)
    for r in (0,16):
        out = t.tensor([0,r],**dev).softmax(0)@vals
        res.update(measures(**{f"drop{r}":out-vals[0]}))
    u = had(4,t.float64)[0]
    for name,b,d in (("uniform",[1]*4,[1]*4),("mixed",[1,0,1,0],[1,.5,.75,.25])):
        a = (t.eye(4,**dev)-t.outer(u,u*t.tensor(b,**dev)))*t.tensor(d,**dev)
        eig = t.linalg.eigvals(a)
        res.update(measures(**{name+"_det":t.linalg.det(a),name+"_rho":eig.abs().max()}))
    z = t.eye(128,**dev)
    u = had(128,t.float64)[:3]
    m = z + 999*u[:,:,None]*u[:,None,:]
    ref = z - (999/1000)*u[:,:,None]*u[:,None,:]
    inv = t.cholesky_inverse(t.linalg.cholesky(m.float()))
    alpha = t.linspace(.5,1,128,**dev)[:,None]
    w = had(128,t.float64)
    rel = lambda a,b: (a.double()-b).norm()/b.norm()
    res.update(measures(T=rel(alpha.float()*inv,alpha*ref),J=rel(w.float()@inv,w@ref)))
    y = t.eye(2,**dev).repeat(3,1,1)
    y[:,0,0] = t.tensor([1/1024,0,-1],**dev)
    res["pivots"] = t.linalg.cholesky_ex(y).info.tolist()
    rot = t.eye(4,**dev)
    rot[:2,:2] = t.tensor([[.6,-.8],[.8,.6]],**dev)
    perm = rot.new_tensor([[0,-1,0,0],[1,0,0,0],[0,0,1,0],[0,0,0,1]])
    state = had(4,t.float64)
    for name,Q,repeated in (("repeat",rot,True),("gate",rot,False),("swap",perm,False)):
        b = rot.new_tensor([.5,.5 if repeated else .25,1,0])
        d = rot.new_tensor([1,1 if repeated else .5,.75,.25])
        k = state[0]
        out = Q@step(state,k,b,d,k)
        err = (out-step(Q@state,Q@k,Q.abs()@b if name=="swap" else b,
                        Q.abs()@d if name=="swap" else d,k)).abs().max()
        res.update(measures(**{name:err}))
    for fmt in FORMATS:
        x = t.zeros(32,**dev)
        x[0],x[1] = 49,1
        q = quant(x,fmt,grids)[0]
        res.update(measures(**{fmt+"_spike":q@q-x@x}))
    return res


def experiment():
    grids = grid(8,D),grid(4,D)
    res = dict(probes=probes(grids), policies=[], states=[])
    for seed in SEEDS:
        res["policies"].extend(policies(seed,grids))
        for d in (64,128):
            res["states"].extend(drift(seed,d,grids))
        print("finished",seed,file=sys.stderr,flush=True)
    return res


def worker():
    global t
    import torch as t
    t.set_num_threads(2)
    require(t.cuda.get_device_capability()==(8,6),"architecture")
    t.cuda.set_per_process_memory_fraction(.38)
    t.backends.cuda.matmul.allow_tf32 = False
    t.cuda.reset_peak_memory_stats()
    start = time.monotonic_ns()
    with t.no_grad():
        result = experiment()
    t.cuda.synchronize()
    result.update(compute_ns=time.monotonic_ns()-start, hardware="SM_86",
                  device=t.cuda.get_device_name(), version=str(t.__version__),
                  peak=t.cuda.max_memory_allocated(), reserved=t.cuda.max_memory_reserved())
    gc.collect()
    t._C._cuda_clearCublasWorkspaces()
    t.cuda.empty_cache()
    t.cuda.synchronize()
    result["allocated"] = t.cuda.memory_allocated()
    require(result["allocated"]==0 and result["reserved"]<4<<30,"allocator")
    print(json.dumps(result,allow_nan=False))


class Memory(ct.Structure):
    _fields_ = [("version",ct.c_uint)] + [(name,ct.c_ulonglong) for name in ("total","reserved","free","used")]


def supervisor():
    output = Path("gpu_results.json")
    require(not output.exists(),"sealed file exists")
    nv = ct.CDLL("libnvidia-ml.so.1")
    handle = ct.c_void_p()
    require(nv.nvmlInit_v2()==0 and nv.nvmlDeviceGetHandleByIndex_v2(0,ct.byref(handle))==0,"NVML")
    def memory():
        m = Memory(ct.sizeof(Memory) | (2<<24))
        require(nv.nvmlDeviceGetMemoryInfo_v2(handle,ct.byref(m))==0,"memory")
        return m
    start = time.monotonic_ns()
    before = memory()
    require(before.used<50<<20 and before.total==8<<30,"idle")
    samples = []
    done = threading.Event()
    def monitor():
        while not done.wait(.02):
            samples.append(memory().used)
    thread = threading.Thread(target=monitor,daemon=True)
    thread.start()
    try:
        data = json.loads(subprocess.check_output(
            [sys.executable,"-I","-B",__file__,"worker"],text=True,timeout=280))
    finally:
        done.set()
        thread.join()
    for _ in range(200):
        post = memory().used
        if post<50<<20:
            break
        time.sleep(.025)
    nv.nvmlShutdown()
    data.update(nvml_peak=max(samples),samples=len(samples),before=before.used,after=post,
                capacity=before.total,wall_ns=time.monotonic_ns()-start,
                design=hashlib.sha256(Path("DESIGN.md").read_bytes()).hexdigest(),
                source=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
                seeds=list(SEEDS),shape=[128,256,256],chunk=64,values=32)
    require(post<50<<20 and data["nvml_peak"]<4<<30,"NVML limit")
    raw = json.dumps(data,sort_keys=True,indent=2,allow_nan=False)+"\n"
    with output.open("x") as stream:
        stream.write(raw)
    print({k:v for k,v in data.items() if k not in ("policies","states")})
    print("SHA256",hashlib.sha256(raw.encode()).hexdigest())


if __name__=="__main__":
    require(os.environ.get("ALETHEIA_RESOURCE_GUARD_ACTIVE")=="1","guard required")
    if sys.argv[1:]==["worker"]:
        worker()
    else:
        require(len(sys.argv)==1,"arguments")
        supervisor()
