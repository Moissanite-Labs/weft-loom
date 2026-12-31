"""Priority 1. Paired batched linear solves with independent per-system cotangents."""
import sys, base64, zlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from common import T,np,plan,R,seal,sha,need,dump,median,execute,time

spec = plan['linear']
N, dt, horizon = spec['n'], spec['dt'], spec['ticks']
def gpu(x, dtype=T.float64):
    return T.as_tensor(np.ascontiguousarray(x),dtype=dtype,device='cuda')

def fixture(seed):
    rng = np.random.default_rng(seed)
    k = np.tile(np.array(spec['K'],dtype=np.float64),(N,1,1))
    k[:,2:,:2] += spec['jitter']*rng.standard_normal((N,2,2))
    r = rng.standard_normal((N,4,1))
    gold = np.concatenate([np.linalg.solve(a,r) for a in (k,k.transpose(0,2,1))])
    return k,r,gpu(gold)

def vjp(x,y):
    return T.cat((y.flatten(1), -(y@x.mT).flatten(1)),dim=1)

def rel(x,ref):
    return ((x-ref).norm(dim=1)/ref.norm(dim=1)).max().item()

def central(k,r):
    # Full Jacobian row of the scalar per-system objective, holding g fixed.
    out = []
    h = 1.e-5
    for i in range(20):
        dr, dk = T.zeros_like(r), T.zeros_like(k)
        (dr if i<4 else dk).view(N,-1)[:,i if i<4 else i-4] = h
        xp = T.linalg.solve(k+dk,r+dr)
        xm = T.linalg.solve(k-dk,r-dr)
        out.append((((xp-xm)*r).sum((1,2)))/(2*h))
    return T.stack(out,dim=1)

def setup(k,r,gamma,flipped=False,paired=True):
    # One LU with five RHS. Keep setup differentiable, including the resolvent.
    b = k.new_tensor([[1,-gamma,0,0],[gamma,1,0,0],[0,0,1,-gamma],[0,0,gamma,1]])
    a,f = b@k,b@r
    if paired:
        w = b if flipped else b.T
        a = T.cat((a,w@k.mT))
        f = T.cat((f,w@r))
    identity = T.eye(4,device=k.device,dtype=k.dtype)
    result = T.linalg.solve(identity+0.5*dt*a,T.cat((identity-0.5*dt*a,dt*f),-1))
    return result[:,:,:4].contiguous(),result[:,:,4:].contiguous(),T.zeros_like(f)

def explicit_setup(k,r,paired=True):
    if paired:
        k,r = T.cat((k,k.mT)),T.cat((r,r))
    return k,r,T.zeros_like(r)

def explicit(k,r,x):
    # Complex chart z=x/8, w=dt*(r-Kx)/8, sphere point (2z,1-|z|^2)/(1+|z|^2).
    # Lift, tangent Cayley(Dphi_z w), project back: z+w/(1-conj(z)w/(1+|z|^2)).
    z = x.reshape(-1,2)*0.125
    w = ((r-k@x)*(dt/8)).reshape(-1,2)
    a,b = z.unbind(1)
    c,d = w.unbind(1)
    p = 1+a*a+b*b
    re,im = 1-(a*c+b*d)/p,(b*c-a*d)/p
    scale = 8/(re*re+im*im)
    return x+T.stack(((c*re+d*im)*scale,(d*re-c*im)*scale),1).reshape_as(x)

def midpoint(m,f,x):
    return m@x+f

def bptt(k,r,gamma,chart):
    count = 64 if chart else N
    a = k[:count].detach().clone().requires_grad_()
    b = r[:count].detach().clone().requires_grad_()
    if chart:
        m,f,x = explicit_setup(a,b,False)
        for _ in range(512):
            x = explicit(m,f,x)
    else:
        m,f,x = setup(a,b,gamma,paired=False)
        for _ in range(2048):
            x = midpoint(m,f,x)
    dr,dk = T.autograd.grad((x*b.detach()).sum(),(b,a))
    return T.cat((dr.flatten(1),dk.flatten(1)),1).double()

def measure(board,k,r,kind,gamma,gold,tol):
    chart = kind=='chart'
    op = explicit if chart else midpoint
    def make():
        return explicit_setup(k,r) if chart else setup(k,r,gamma,kind=='printed')
    m,f,initial = make()
    x = initial
    history = []
    for _ in range(horizon):
        x = op(m,f,x)
        history.append(x)
    traj = T.stack(history).squeeze(-1).double()
    target = gold.squeeze(-1)
    scale = target.norm(dim=-1)
    errors = (traj-target).norm(dim=-1)/scale
    need(T.isfinite(errors).all().item(),'nonfinite linear trajectory')
    ticks = T.arange(1,horizon+1,device='cuda')[:,None]
    stops = 1+T.where(errors>tol,ticks,0).amax(dim=0)
    paths = stops.cpu().numpy().astype('<u2')
    worst = int(paths.max())
    work = min(horizon,worst)
    row = dict(kind=kind,gamma=gamma,tol=tol,forward=int(paths[:N].max()),adjoint=int(paths[N:].max()),
               stops_u16_zlib=base64.b64encode(zlib.compress(paths.tobytes())).decode(),
               worst=worst,censored=int((paths>horizon).sum()),
               censored_systems=int((paths.reshape(2,N)>horizon).any(axis=0).sum()),
               final_rel=errors[-1].max().item(),timed_rel=errors[work-1].max().item(),
               amplification=(traj.norm(dim=-1)/scale).max().item())
    solutions = traj[-1].unsqueeze(-1).clone()
    coeff,rhs = T.cat((k,k.mT)).double(),T.cat((r,r)).double()
    row['scaled_residual'] = ((coeff@solutions-rhs).norm(dim=(1,2))/rhs.norm(dim=(1,2))).max().item()
    del history,traj,target,errors,coeff,rhs
    def repeat(m,f,x):
        for _ in range(work):
            x = op(m,f,x)
        return x
    start,end = (T.cuda.Event(enable_timing=True) for _ in range(2))
    timing = []
    T.cuda.synchronize()
    for _ in range(9):
        start.record()
        repeat(m,f,initial)
        end.record()
        end.synchronize()
        timing.append(start.elapsed_time(end))
    row.update(cuda_ms=timing,median_cuda_ms=median(timing))
    del m,f,initial,x
    row['energy'] = board.measure(lambda: repeat(*make()))
    return row,vjp(*solutions.chunk(2))

def equal_budget(k,r,gamma,steps,ref):
    m,f,x = setup(k,r,gamma,True)
    for _ in range(steps):
        x = midpoint(m,f,x)
    return rel(vjp(*x.double().chunk(2)),ref)

def study(board,seed,idx):
    dtype = plan['dtypes'][idx]
    k0,r0,gold = fixture(seed)
    ref = vjp(*gold.chunk(2))
    fd = central(gpu(k0),gpu(r0))
    k,r = gpu(k0,getattr(T,dtype)),gpu(r0,getattr(T,dtype))
    arms = [('true',g) for g in spec['gamma']]+[('printed',g) for g in spec['flipped']]+[('chart',0)]
    order = np.random.default_rng(91000+10*seed+idx).permutation(len(arms))
    rows,grads = {},{}
    for pos in order:
        kind,g = arms[pos]
        row,grad = measure(board,k,r,kind,g,gold,spec['tol'][dtype])
        row.update(seed=seed,dtype=dtype,vs_direct=rel(grad,ref),vs_fd=rel(grad,fd),fd_direct=rel(fd,ref))
        rows[kind,g],grads[kind,g] = row,grad
        print(seed,dtype,kind,g,row['worst'],row['censored'],round(row['median_cuda_ms'],4),
              round(row['energy']['median_wall_ms'],4),row['vs_direct'])
    for kind,g in arms:
        if kind=='printed':
            continue
        bp = bptt(k,r,g,kind=='chart')
        count = len(bp)
        for key in ([(kind,g),('printed',g)] if g else [(kind,g)]):
            row = rows[key]
            row.update(bptt_n=count,vs_bptt=rel(grads[key][:count],bp),bptt_direct=rel(bp,ref[:count]))
        if g:
            tick = min(horizon,rows[kind,g]['worst'])
            pr = rows['printed',g]
            pr['matched_tick'] = tick
            pr['matched_grad'] = equal_budget(k,r,g,tick,ref)
            m,f,x = setup(k,r,g)
            for _ in range(tick):
                x = midpoint(m,f,x)
            pr['true_matched_grad'] = rel(vjp(*x.double().chunk(2)),ref)
    return list(rows.values())

def run(board):
    for phase in ['calibration','test']:
        rows = []
        if phase=='test':
            need(sha(R/'calibration.json')==(R/'calibration.sha256').read_text().split()[0],'locked choice')
            lock = sha(R/'calibration.json')
        started = time.time_ns()
        for seed in spec[phase]:
            for idx in [0,1]:
                rows.extend(study(board,seed,idx))
        if phase=='calibration':
            def score(g):
                candidates = [x for x in rows if x['kind']=='true' and x['gamma']==g]
                return (sum(x['censored'] for x in candidates),max(x['worst'] for x in candidates),
                        sum(x['worst'] for x in candidates),abs(g),g)
            chosen = min(spec['gamma'][1:],key=score)
        obj = dict(prereg=seal,start_ns=started,end_ns=time.time_ns(),selected=chosen,rows=rows)
        if phase=='test':
            obj.update(calibration_sha256=lock)
        path = R/(phase+'.json')
        dump(path,obj)
        if phase=='calibration':
            (R/'calibration.sha256').write_text(sha(path)+'  receipts/calibration.json\n')
            print('LOCK',chosen,sha(path))
        print('saved',phase,len(rows))

if __name__=='__main__':
    execute('linear',run)
