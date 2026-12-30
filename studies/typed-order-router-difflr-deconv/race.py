"""ASTRA-4. Run only through run_guarded.sh. No serialization of model state."""
import ctypes as ct
import gc
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import threading
from time import perf_counter as clock, sleep

import numpy as np
import torch
from torch import nn
import torch.nn.functional as F

ROOT = Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT))
import streams as st
from analysis import gpu_verdict, write_json, seal, eb

PLAN, DIGEST = seal()
DEV = 'cuda:0'
TRAIN = PLAN['streams']['train_lengths']
TEST = PLAN['streams']['test_lengths']
BIRTH = PLAN['protocol']['birth_s']
TIME = PLAN['protocol']['budget_s_each']
PEAK = .002
OUT = ROOT/'results'


def check_lean():
    for name in ('lake','leanchecker'):
        if subprocess.run(['pgrep','-x',name],stdout=subprocess.DEVNULL).returncode != 1:
            raise RuntimeError('Lean process active')


class Board:
    """NVML C API. Never replace unavailable samples with a TDP estimate."""
    def call(self,name,*args):
        rc=getattr(self.lib,'nvml'+name)(*args)
        if rc:
            raise RuntimeError((name,rc))

    def __init__(self):
        self.lib=ct.CDLL('libnvidia-ml.so.1')
        self.call('Init_v2')
        self.handle=ct.c_void_p()
        self.call('DeviceGetHandleByIndex_v2',0,ct.byref(self.handle))

    def sample(self):
        w,t=ct.c_uint(),ct.c_uint()
        self.call('DeviceGetPowerUsage',self.handle,ct.byref(w))
        self.call('DeviceGetTemperature',self.handle,0,ct.byref(t))
        return clock(),w.value/1000,t.value

    def start(self):
        self.trace=[self.sample()]
        self.stop=threading.Event()
        def monitor():
            while not self.stop.wait(.1):
                self.trace.append(self.sample())
        self.worker=threading.Thread(target=monitor,daemon=True)
        self.worker.start()
        return clock()

    def finish(self,start,end,tokens):
        self.stop.set()
        self.worker.join()
        self.trace.append(self.sample())
        ts,w,t=np.array(self.trace).T
        if np.diff(ts).max()>1.0 or min(w)<=0:
            raise RuntimeError('NVML measurement gap')
        time=np.clip(ts,start,end)
        joules=float(np.trapezoid(w,time))
        return dict(nvml_avg_power_w=joules/(end-start),energy_j_per_tok=joules/tokens,
                    energy_tok_per_j=tokens/joules,energy_wh_run=joules/3600,
                    sample_count=len(ts),max_gap_s=float(np.diff(ts).max()),
                    temperature_C=[int(t[0]),int(t.max()),int(t[-1])],
                    trace_ms_mW_C=[[round((a-start)*1000),round(b*1000),int(c)] for a,b,c in self.trace])


class Branch(nn.Module):
    def __init__(self):
        super().__init__()
        self.emb=nn.ModuleList(nn.Embedding(k,64) for k in (258,258,240,5,16))
        t=torch.arange(256)[:,None]
        ang=t*torch.exp(-math.log(10000)*torch.arange(32)/32)
        self.register_buffer('pos',torch.stack((ang.sin(),ang.cos()),-1).reshape(256,64))
        self.qkv=nn.Linear(64,192)
        self.proj=nn.Linear(64,64)
        self.ff=nn.Sequential(nn.Linear(64,128),nn.GELU(),nn.Linear(128,64))
        self.ln=nn.ModuleList(nn.LayerNorm(64) for _ in range(3))
        self.out=nn.Linear(64,136,bias=False)

    def embed(self,x):
        cols=x.unbind(-1)
        return sum(e(i) for e,i in zip(self.emb,(*cols,cols[2]%16)))/math.sqrt(5)

    def update(self,x,h):
        b,l,_=h.shape
        q,k,v=self.qkv(self.ln[0](h)).view(b,l,3,2,32).permute(2,0,3,1,4).unbind()
        a=F.scaled_dot_product_attention(q,k,v,is_causal=True)
        a=self.proj(a.transpose(1,2).reshape(b,l,64))
        return x+.5*(a+self.ff(self.ln[1](h+a)))

    def state(self,x,h):
        return self.update(x,self.update(x,h))

    def decode(self,e):
        x=e+self.pos[:e.shape[1]]
        h=self.ln[2](self.state(x,x))
        return F.linear(h,self.out.weight[:16]),F.linear(h[:,-1],self.out.weight[16:])

    def forward(self,tok):
        return self.decode(self.embed(tok))

    def stability(self,tok):
        x=self.embed(tok)+self.pos[:tok.shape[1]]
        kick=(torch.arange(64,device=x.device)%2*2-1).expand_as(x)*.001
        h=self.state(x,x)
        return torch.stack(((self.update(x,h)-h).norm()/h.norm(),
                           (self.state(x,x+kick)-h).norm()/kick.norm()))


def predict(model,x):
    return tuple(map(sum,zip(*(branch(x) for branch in model))))


def lm_loss(lm,x):
    return F.cross_entropy(lm[:,:-1].reshape(-1,16),x[:,1:,2].reshape(-1)%16)


def loss(model,x,y):
    lm,out=predict(model,x)
    return F.cross_entropy(out,y)+lm_loss(lm[:64],x[:64])


def optimizer(branch):
    return torch.optim.AdamW(branch.parameters(),lr=PEAK,weight_decay=.01,fused=True)


def make_batch(train,rng):
    length=TRAIN[int(rng.integers(len(TRAIN)))]
    x,y=train[length]
    idx=rng.integers(1024,size=(4,64))+np.arange(4)[:,None]*1024
    select=torch.as_tensor(idx.reshape(-1),device=DEV)
    return x.index_select(0,select),y.index_select(0,select)


def cosine(p):
    return .5*(1+math.cos(math.pi*min(1,max(0,p))))


@torch.no_grad()
def live_probe(model,x,arm,centers):
    chunk=x.view(4,64,x.shape[1],4)[:,:16].reshape(-1,x.shape[1],4)
    if arm=='D':
        out,ids=st.dispatch(chunk.tolist(),centers)
        if len(ids):
            neural=chunk.index_select(0,torch.as_tensor(ids,device=DEV))
            out[ids]=predict(model,neural)[1].argmax(-1).cpu().numpy()
    else:
        out=predict(model,chunk)[1].argmax(-1).cpu().numpy()
    return int(out.sum())


def warmup(train,seed):
    torch.manual_seed(seed)
    model=[Branch().to(DEV) for _ in range(2)]
    opts=[optimizer(b) for b in model]
    rng=np.random.default_rng(seed+2000000)
    for _ in range(8):
        for o in opts:
            o.zero_grad(set_to_none=True)
        loss(model,*make_batch(train,rng)).backward()
        for o in opts:
            o.step()
    torch.cuda.synchronize()


def expand(model,opts,x,y):
    with torch.no_grad():
        old=loss(model,x,y)
        energy=100*sum(p.grad.square().sum() for p in model[0].parameters())
        stiffness=(torch.special.i1e(energy)/torch.special.i0e(energy)).item()
        new=Branch().to(DEV)
        new.out.weight.zero_()
        model.append(new)
        opts.append(optimizer(new))
    after=loss(model,x,y)
    g,=torch.autograd.grad(after,new.out.weight)
    return dict(shock=abs(after.item()-old.item()),old_loss=old.item(),new_loss=after.item(),
                E=energy.item(),stiffness=stiffness,readout_grad=g.norm().item())


def race(train,centers,seed,arm,board):
    torch.manual_seed(seed)
    rng=np.random.default_rng(seed+2000000)
    model=[Branch().to(DEV) for _ in range(2 if arm=='A' else 1)]
    opts=[optimizer(b) for b in model]
    exposures=[0.,0.]
    checksum=steps=tokens=0
    birth=None
    torch.cuda.synchronize()
    start=board.start()
    for phase,end in enumerate((BIRTH,TIME)):
        if phase:
            event=clock()-start
            if arm!='A':
                birth=expand(model,opts,x,y)
                birth.update(start_s=event,finish_s=clock()-start)
        while (now:=clock()-start)<end-.050:
            x,y=make_batch(train,rng)
            rates=[PEAK*cosine(now/TIME)]*len(opts)
            if phase and arm in 'CD':
                fresh=PEAK*cosine((now-BIRTH)/(TIME-BIRTH))
                rates=[.35*fresh/(1+.35*birth['stiffness']),fresh]
            for i,(o,rate) in enumerate(zip(opts,rates)):
                o.zero_grad(set_to_none=True)
                o.param_groups[0]['lr']=rate
                if phase:
                    exposures[i]+=rate
            l=loss(model,x,y)
            l.backward()
            for o in opts:
                o.step()
            steps+=1
            tokens+=x.shape[0]*x.shape[1]
            if steps%32==0:
                checksum+=live_probe(model,x,arm,centers)
            torch.cuda.synchronize()
        if not phase:
            presteps=steps
            pretokens=tokens
        delay=start+end-clock()
        if delay>0:
            sleep(delay)
    stop=clock()
    energy=board.finish(start,stop,tokens)
    result=dict(seed=seed,arm=arm,elapsed_s=stop-start,birth=birth,phase_boundary_s=event,
                steps=steps,tokens=tokens,pre_steps=presteps,pre_tokens=pretokens,
                post_lr_sum=exposures,probes=steps//32,probe_checksum=checksum,
                params=sum(p.numel() for b in model for p in b.parameters()),**energy)
    return model,result


@torch.no_grad()
def statistical(model,bank,calibration,seed):
    x=torch.as_tensor(bank[0][0],device=DEV)
    parts=[b(x)[0] for b in model]
    val=lm_loss(sum(parts),x).item()
    old=lm_loss(parts[0],x).item()
    fp,gain=torch.stack([b.stability(x[:64]) for b in model]).mean(0).tolist()
    gen=torch.Generator(device=DEV).manual_seed(seed+3000000)
    def noise(a):
        return torch.randn(a.shape,generator=gen,device=DEV,dtype=a.dtype)
    def power(a):
        return a.square().mean().item()
    curves={}
    for r in PLAN['deconvolution']['snr_power']:
        raw,clean,gains=[],[],[]
        for b in model:
            e=b.embed(x)
            ref=b.embed(calibration)
            blank=noise(ref)/math.sqrt(r)
            cal=ref+noise(ref)/math.sqrt(r)
            noisy=e+noise(e)/math.sqrt(r)
            g=1/(1+eb(power(cal),power(blank)))
            gains.append(g)
            raw.append(b.decode(noisy)[0])
            clean.append(b.decode(noisy*g)[0])
        curves[str(r)]=dict(raw=lm_loss(sum(raw),x).item(),blind=lm_loss(sum(clean),x).item(),gains=gains)
    return dict(nll=val,old_only=old,second_increment=val-old,fp_residual=fp,
                kick_gain=gain,sequence_noise=curves)


@torch.no_grad()
def evaluate(model,bank,audit):
    x,y,_=bank
    l=x.shape[2]
    guesses=[]
    for batch in torch.as_tensor(x.reshape(-1,l,4),device=DEV).split(64):
        guesses.append(predict(model,batch)[1].argmax(1).cpu().numpy())
    neural=np.concatenate(guesses).reshape(y.shape)
    result={'neural':(neural==y).mean(1).tolist()}
    for mode in ('typed','pooled'):
        route=audit[mode+'_route']
        answers=np.where(route==0,neural,audit[mode+'_answers'])
        result[mode]=(answers==y).mean(1).tolist()
    return result


def run_seed(seed,order,board):
    print(f'Building banks, seed {seed}',flush=True)
    train={l:st.bank(seed,l,1024) for l in TRAIN}
    centers=st.fit(train)
    train={l:(torch.as_tensor(a.reshape(-1,l,4),device=DEV),
              torch.as_tensor(b.ravel(),device=DEV)) for l,(a,b,_) in train.items()}
    # Independent unlabeled calibration set. Disjoint RNG stream from evaluation.
    cal=st.bank(seed+3000000,24,512)[0][0]
    calibration=torch.as_tensor(cal,device=DEV)
    tests={l:st.bank(seed,l,512,True) for l in TEST}
    audits={l:st.audit(seed,b,centers) for l,b in tests.items()}
    data=dict(centers=centers.tolist(),seed=seed,prereg_sha256=DIGEST,lengths={})
    for l,a in audits.items():
        d={'null':a['null']}
        for k in ('typed','pooled'):
            d[k+'_confusion']=[np.bincount(row,minlength=4).tolist() for row in a[k+'_route']]
        data['lengths'][str(l)]=d
    write_json(OUT/f'router_{seed}.json',data)
    warmup(train,seed)
    for arm in order:
        path=OUT/f'{arm}_{seed}.json'
        if path.exists():
            prior=json.loads(path.read_text())
            if prior['prereg_sha256']!=DIGEST or prior['race_sha256']!=source_hash():
                raise RuntimeError('Mismatched previous run')
            continue
        check_lean()
        gc.collect()
        print(f'Start {arm} {seed}',flush=True)
        model,result=race(train,centers,seed,arm,board)
        result.update(statistical(model,tests[24],calibration,seed))
        result.update(lengths={str(l):evaluate(model,b,audits[l]) for l,b in tests.items()},
                      prereg_sha256=DIGEST,race_sha256=source_hash())
        write_json(path,result)
        print(f"Complete {arm} {seed}, steps={result['steps']}, NLL={result['nll']:.6f}",flush=True)
        del model,result


def source_hash():
    return hashlib.sha256(b''.join((ROOT/f).read_bytes() for f in
                                   ('race.py','streams.py','analysis.py'))).hexdigest()


def main():
    if os.environ.get('ALETHEIA_RESOURCE_GUARD_ACTIVE')!='1' or os.environ.get('ASTRA_LOCKS')!='held':
        raise RuntimeError('Must use run_guarded.sh')
    check_lean()
    OUT.mkdir(exist_ok=True)
    torch.set_num_threads(1)
    torch.cuda.set_device(0)
    torch.cuda.init()
    torch.empty(1,device=DEV)
    torch.cuda.synchronize()
    torch.cuda.reset_peak_memory_stats(0)
    torch.backends.cuda.matmul.allow_tf32=True
    board=Board()
    meta=dict(device=torch.cuda.get_device_name(0),torch=torch.__version__,cuda=torch.version.cuda,
              numpy=np.__version__,python=sys.version.split()[0],prereg_sha256=DIGEST,race_sha256=source_hash())
    print(meta,flush=True)
    if '3080 Laptop' not in meta['device']:
        raise RuntimeError('Unexpected device')
    try:
        for seed,order in zip(PLAN['protocol']['seeds'],PLAN['protocol']['arm_order']):
            run_seed(seed,order,board)
            gc.collect()
            torch.cuda.empty_cache()
        meta.update(gpu_verdict(OUT))
        write_json(OUT/'gpu_verdict.json',meta)
    finally:
        gc.collect()
        torch.cuda.synchronize()
        torch.cuda.empty_cache()
        update=dict(peak_allocated=torch.cuda.max_memory_allocated(),
                    peak_reserved=torch.cuda.max_memory_reserved(),
                    allocated_on_exit=torch.cuda.memory_allocated())
        write_json(OUT/'cuda_exit.json',update)
        print(update,flush=True)
        board.call('Shutdown')
        if update['allocated_on_exit']!=0:
            raise RuntimeError('Live CUDA allocations')


if __name__=='__main__':
    main()
