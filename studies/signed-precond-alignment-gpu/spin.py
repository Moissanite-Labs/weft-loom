"""Frozen-field sphere layer. Causal sequence probe, paired descent and integrator tests."""
import sys, math, hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from common import T,np,plan,R,seal,need,dump,execute,time

spec = plan['spin']
B,L,C = spec['shape']
h,eps = spec['h'],spec['epsilon']
depths = spec['depths']
arms = [a+'-'+b for a in spec['loss'] for b in spec['integrator']]+['align-safe40']

def unit(x):
    return x/np.linalg.norm(x,axis=-1,keepdims=True)

def rotations(d):
    # Tokens 2*i and 2*i+1 give right-handed +/- quarter turns about axis i.
    out = []
    for axis in np.eye(3):
        for a in (axis,-axis):
            x,y,z = a
            cross = np.array([[0,-z,y],[z,0,-x],[-y,x,0]])
            if d==3:
                out.append(np.outer(a,a)+cross)
            else:
                m = np.eye(4)
                m[1:,0],m[0,1:] = a,-a
                m[1:,1:] += cross
                out.append(m/math.sqrt(2))
    need(not np.allclose(out[0]@out[2],out[2]@out[0]),'noncommutativity')
    return np.stack(out)

def fixture(d,batch):
    ids = np.random.default_rng(90000+batch).integers(0,6,(B,L))
    rng = np.random.default_rng(92000+100*d+batch)
    mats = rotations(d)
    clean = np.empty((B,L,d))
    state = np.tile(unit(2.**np.arange(d)),(B,1))
    for t in range(L):
        state = (mats[ids[:,t]]@state[:,:,None])[:,:,0]
        clean[:,t] = state
    labels = np.concatenate((clean,-clean),-1).argmax(-1)
    field = unit(clean[:,:,None,:]+.08*rng.standard_normal((B,L,C,d)))
    start = unit(rng.standard_normal(field.shape))
    for ch,delta in enumerate((1.e-5,.01)):
        u,v = field[:,:,ch],start[:,:,ch]
        start[:,:,ch] = unit(-u+delta*unit(v-u*(v*u).sum(-1,keepdims=True)))
    return ids,field,start,labels

def dot(s,v):
    return (s*v).sum(-1,keepdim=True)

def coefficient(loss,t,align):
    if loss=='R0':
        return 2*t
    if loss=='Rplus':
        return 2*t.clamp_min(0)
    return align

def force(s,H,loss,align):
    t = dot(s,H)
    return coefficient(loss,t,align)*(H-(t/dot(s,s))*s)

def drift(s,v):
    speed = v.norm(dim=-1,keepdim=True)
    angle = (h/2)*speed
    c = T.cos(angle)
    return c*s+((h/2)*T.sinc(angle/math.pi))*v, c*v-(speed*T.sin(angle))*s

def boost(s,u,safe):
    t = dot(s,u)
    if safe:
        ss = dot(s,s)
        v = 2*(ss*u-t*s)/(1+t)
        a = dot(v,v)/(4*ss)
        return s+(v-2*a*s)/(1+a)
    q = dot(u,u)
    return ((1-q)*s+2*(1+t)*u)/(1+2*t+q)

def cap_coord(H,c,cap):
    a = (h/2)*c*H
    return a*(cap/a.norm(dim=-1,keepdim=True).clamp_min(cap))

def align_factor(H):
    q = dot(H,H)
    return q.sqrt()/(q+eps**2).sqrt()

def layer(s,H,arm,K,save=False):
    loss,op = arm.split('-')
    align = align_factor(H) if loss=='align' else None
    if op=='baoab':
        p = T.zeros_like(s)
    if op.startswith(('mob','safe')):
        cap = int(op[-2:])/100
        if loss=='align':
            u = cap_coord(H,align,cap)
    if save:
        cache,defects = {},[]
    for tick in range(1,K+1):
        if op=='baoab':
            p = p+(h/2)*force(s,H,loss,align)
            s,p = drift(s,p)
            p = p*math.exp(-h)
            s,p = drift(s,p)
            p = p+(h/2)*force(s,H,loss,align)
        elif op=='cayley':
            v = h*force(s,H,loss,align)
            a = dot(v,v)/4
            s = ((1-a)*s+v)/(1+a)
        else:
            if loss!='align':
                u = cap_coord(H,coefficient(loss,dot(s,H),align),cap)
            s = boost(s,u,op=='safe40')
        if save:
            defects.append((s.double().square().sum(-1)-1).abs().amax())
            if tick in depths:
                cache[tick] = s.double()
    if save:
        return cache,T.stack(defects)
    return s

def score(start,H,labels,arm):
    cache,defects = layer(start,H,arm,128,True)
    H = H.double()
    records = []
    for k in depths:
        s = cache[k]
        t = (s*H).sum(-1)
        wrong = (t<0).double()
        q = H.square().sum(-1)
        rp = s.square().sum(-1)*q-t.square()+t.clamp_max(0).square()
        stop = (rp<=1.e-8)&(t>0)&(q>1.e-12)
        z = 4*s.mean(dim=2)
        logits = T.cat((z,-z),-1)
        if k==16:
            ref = logits
        nll = T.nn.functional.cross_entropy(logits.flatten(0,1),labels.flatten())
        records.append(T.stack([wrong.mean(),wrong[:,:,0].mean(),wrong[:,:,1].mean(),
                                wrong[:,:,2:].mean(),stop.double().mean(),nll,
                                ((logits-ref)**2).mean().sqrt(),defects[k-1],defects[:k].max()]))
    metrics = ['wrong','near5','near2','ordinary','stop','nll','drift','defect','peak_defect']
    data = T.stack(records).cpu().tolist()
    return [dict(K=k,finite=all(map(math.isfinite,vals)),
                 **{key:(v if math.isfinite(v) else None) for key,v in zip(metrics,vals)})
            for k,vals in zip(depths,data)]

def micro(d):
    # Independent sphere formula via inversion. JVP perturbs both spin and field.
    e = np.eye(d)
    v = unit(np.arange(1.,d+1))
    points = np.stack([e[0],-e[0],v,v,e[-1]])
    fields = np.stack([e[0],e[0],np.zeros(d),1.4*e[1],.27*v])
    s,H = [T.tensor(a,device='cuda',dtype=T.float64) for a in (points,fields)]
    rows = []
    for cap in spec['caps']:
        for safe in ([False,True] if cap==.4 else [False]):
            def step(s,H):
                return boost(s,cap_coord(H,align_factor(H),cap),safe)
            q = (fields**2).sum(-1,keepdims=True)
            w = (h/2)*fields*np.sqrt(q)/np.sqrt(q+eps**2)
            u = w*(cap/np.maximum(np.linalg.norm(w,axis=-1,keepdims=True),cap))
            expected = u+(1-(u*u).sum(-1,keepdims=True))*(points+u)/((points+u)**2).sum(-1,keepdims=True)
            actual = step(s,H).cpu().numpy()
            a,b = s[3:],H[3:]
            da = T.roll(a,1,-1)
            da = da-dot(da,a)*a
            db = T.roll(b,1,-1)
            _,jac = T.autograd.functional.jvp(step,(a,b),(da,db))
            delta = 1.e-5
            fd = (step(a+delta*da,b+delta*db)-step(a-delta*da,b-delta*db))/(2*delta)
            rows.append(dict(D=d,cap=cap,safe=safe,max_abs=float(abs(actual-expected).max()),
                             poles_zero=float(abs(actual[:3]-points[:3]).max()),jvp=(fd-jac).abs().max().item()))
    return rows

def tensors(fix,dtype):
    return tuple(T.as_tensor(x,device='cuda',dtype=dtype if i<2 else T.long)
                 for i,x in enumerate(fix[1:]))

def run(board):
    obj = dict(prereg=seal,micro=[],eval=[],inputs=[],bench=[],start_ns=time.time_ns())
    for d in spec['D']:
        obj['micro'].extend(micro(d))
        for batch in spec['batches']:
            fix = fixture(d,batch)
            digests = [hashlib.sha256(a.tobytes()).hexdigest() for a in fix]
            obj['inputs'].append(dict(D=d,batch=batch,sha=digests))
            for dtype in plan['dtypes']:
                field,start,labels = tensors(fix,getattr(T,dtype))
                for arm in arms:
                    obj['eval'].append(dict(D=d,batch=batch,dtype=dtype,arm=arm,
                                            metrics=score(start,field,labels,arm)))
                del field,start,labels
            print('evaluated',d,batch)
        for idx,dtype in enumerate(plan['dtypes']):
            field,start,labels = tensors(fixture(d,0),getattr(T,dtype))
            runs = [(a,k) for a in arms for k in depths]
            for pos in np.random.default_rng(93000+100*d+idx).permutation(len(runs)):
                arm,k = runs[pos]
                perf = board.measure(lambda:layer(start,field,arm,k),k)
                obj['bench'].append(dict(D=d,dtype=dtype,arm=arm,K=k,energy=perf))
                print('timed',d,dtype,arm,k,round(perf['tok_s']),round(perf['nvml_avg_power_w'],2))
            del field,start,labels
    obj['end_ns'] = time.time_ns()
    dump(R/'spin.json',obj)

if __name__=='__main__':
    execute('spin',run)
