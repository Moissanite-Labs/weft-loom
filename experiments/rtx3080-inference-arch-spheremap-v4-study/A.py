"""Seed-paired joint training, abstention-free scoring and cached batch-one timing."""
import math, sys, gc
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from runtime import run, check, save, now, torch
from model import ARMS,GROW,DEPTH,Model,outputs,split,stop,refine,F
from tasks import packet

STEPS=256
BIRTH=192
LENGTHS=(16,64,256,1024,2048,4096)
SYNC=torch.cuda.synchronize

def load(*args):
    return tuple(torch.from_numpy(x).cuda() for x in packet(*args))

def objective(m,batch,amp=True):
    tokens,a,b=batch
    def ce(pair):
        return .5*(F.cross_entropy(pair[0],a.flatten())+F.cross_entropy(pair[1],b))
    with torch.autocast('cuda',dtype=torch.bfloat16,enabled=amp):
        h=m.trunk(tokens)
        z,v,reg=m.logits(h)
        neural=ce(outputs(z,v))
        loss=neural
        if m.arm=='Meridian':
            tr=m.route(tokens)
            z2,v2,_=m.logits(h,tr)
            p=(tr[len(b):,0,0]*2).clamp(1e-6,1-1e-6)
            direct=-tr[:len(b)].reshape(-1,5).gather(1,a.reshape(-1,1)).clamp_min(1e-8).log().mean()
            with torch.autocast('cuda',enabled=False):
                binary=F.binary_cross_entropy(p.float(),b.float())
            loss=loss+ce(outputs(z2,v2))+direct+binary
        return loss+.01*reg,neural,reg

def lr(i,total=STEPS):
    return .0006*.5*(1+math.cos(math.pi*i/total))

def size(m):
    return sum(p.numel() for p in m.parameters())

def train(m,seed,meter,history):
    old=[p for name,p in m.named_parameters() if name!='router']
    opt=torch.optim.AdamW(old,lr=lr(0),betas=(.9,.95),weight_decay=.01,fused=True)
    if m.arm=='Meridian':
        opt.add_param_group(dict(params=[m.router],lr=.15,weight_decay=0.))
    row=dict(arm=m.arm,seed=seed,initial=size(m),shock_fp32=None,shock_bf16=None,
             old_tail_lr=0.,new_lr=0.,birth_out_grad=None,birth_in_grad=None,out_norm=None,
             new_update_norm=None)
    count=0
    born=[]
    SYNC()
    t0=now()
    for i in range(STEPS):
        length=1 if i<24 else 2 if i<40 else 4 if i<56 else 8 if i<72 else 16
        batch=load(seed,0,i,32,length)
        count+=batch[0].numel()
        opt.zero_grad(set_to_none=True)
        if i==BIRTH and m.arm in GROW:
            with torch.no_grad():
                before=[objective(m,batch,amp)[0].item() for amp in (False,True)]
                m.expand(m.arm!='Freeze')
                for j,key in enumerate(('shock_fp32','shock_bf16')):
                    row[key]=objective(m,batch,bool(j))[0].item()-before[j]
                    check(abs(row[key])<1e-4,'birth shock '+str(row))
                born=[p for p in m.parameters() if all(p is not q for q in old)]
                initial=[p.clone() for p in born]
                opt.add_param_group(dict(params=born))
        opt.param_groups[0]['lr']=lr(i)
        if born:
            rate=lr(i) if m.arm=='Global' else lr(i-BIRTH,STEPS-BIRTH)
            opt.param_groups[-1]['lr']=rate
            row['new_lr']+=rate
            row['old_tail_lr']+=lr(i)
        loss,neural,reg=objective(m,batch)
        loss.backward()
        gn=torch.nn.utils.clip_grad_norm_(m.parameters(),1.,error_if_nonfinite=True)
        if i==BIRTH and born:
            row.update(birth_out_grad=m.head.outgoing.grad.norm().item(),
                       birth_in_grad=m.blocks[0].v.incoming.grad.norm().item())
        opt.step()
        if i%16==0 or i in (BIRTH-1,STEPS-1):
            history.append(dict(arm=m.arm,seed=seed,step=i,L=length,lr=lr(i),
                         fresh=rate if born else '',objective=loss.item(),neural_ce=neural.item(),
                         torque_sq=reg.item(),grad=gn.item()))
    SYNC()
    t1=now()
    if born:
        row.update(out_norm=m.head.outgoing.norm().item(),
            new_update_norm=torch.stack([(p.detach()-x).square().sum() for p,x in zip(born,initial)]).sum().sqrt().item())
    row.update(final=size(m),steps=STEPS,peak_mib=torch.cuda.max_memory_allocated()/2**20,
               **meter.window(t0,t1,count))
    print(m.arm,seed,'train',row['seconds'],'peak',row['peak_mib'],'shock',row['shock_bf16'],flush=True)
    return row

def accuracy(m,seed,L):
    # Compute all readout scores first. Batch the independent adaptive loop across packets.
    result=[]
    hs=[]
    hard=[]
    soft=[]
    aa=[]
    bb=[]
    step=32 if L<=256 else (8 if L<=1024 else 2)
    for i in range(0,64,step):
        x,a,b=load(seed,2,i,step,L)
        aa.append(a)
        bb.append(b)
        hs.append(m.trunk(x).chunk(2))
        if m.arm=='Meridian':
            hard.append(m.route(x,True).chunk(2))
            soft.append(m.route(x).chunk(2))
    def merge(items):
        return torch.cat([item[j] for j in (0,1) for item in items])
    h=merge(hs)
    y=[torch.cat(aa),torch.cat(bb)[:,None]]
    def tally(mode,task,pred,used=None,flips=None):
        ref=y[task]
        correct=(pred.view_as(ref)==ref)
        result.append(dict(arm=m.arm,seed=seed,L=L,mode=mode,task=('S5','Graph')[task],
            correct=int(correct.all(1).sum()),n=len(ref),component_correct=int(correct.sum()),
            decisions=ref.numel(),steps=int(used.sum()) if used is not None else 0,
            full=DEPTH*ref.numel() if used is not None else 0,
            flips=int(flips) if flips is not None else 0))
    def score(mode,tr=None):
        z,v,_=m.logits(h,tr)
        for task,logits in enumerate(outputs(z,v)):
            full=logits.argmax(1)
            if v is None:
                tally(mode,task,full)
            else:
                early,used=stop(split(z)[task],split(v)[task])
                flips=(full!=early).sum()
                tally(mode,task,full,used,flips)
                check(int(flips)==0,'exit flip')
    score('neural')
    if hard:
        for mode,tr in [('soft',merge(soft)),('hard',merge(hard))]:
            tally(mode+'_executor',0,tr[:64].argmax(2))
            tally(mode+'_executor',1,(tr[64:,0,0]>.25).long())
            score(mode+'_assisted',tr)
    return result

def measure(fn,meter,tokens):
    for _ in range(3):
        fn()
    SYNC()
    samples=[]
    t0=now()
    while len(samples)<5 or now()-t0<.4:
        start=now()
        for j in range(5):
            fn()
        SYNC()
        samples.append((now()-start)/5)
    return sorted(samples)[len(samples)//2],','.join(map(str,samples)),meter.window(t0,now(),5*len(samples)*tokens)

def timing(m,seed,L,meter):
    # Fixed prefix and final candidate, single S5 packet, full-depth head.
    x=load(seed,3,0,1,L)[0][:1]
    assisted=m.arm=='Meridian'
    def final(h,tr):
        z,v,_=m.logits(h,tr)
        g=z[:,:25].reshape(5,5)
        return g if v is None else refine(g,v[:,:25].reshape(5,5))
    def prefill():
        return final(m.trunk(x,cache=[]),m.route(x,True) if assisted else None)
    cache=[]
    m.trunk(x[:,:-1],cache=cache)
    if assisted:
        # Combine binary subtrees in order for the non-power-of-two prefix.
        state=None
        offset=0
        length=L//2
        while length:
            p=m.route(x[:,offset:offset+length],True)
            with torch.autocast('cuda',enabled=False):
                state=p if state is None else state@p
            offset+=length
            length//=2
    def decode():
        token=x[:,-1:]
        return final(m.trunk(token,cache,[]),m.route(token,True,state) if assisted else None)
    full,dec=prefill(),decode()
    diff=(full-dec).abs().max().item()
    flips=int((full.argmax(1)!=dec.argmax(1)).sum())
    t,tp,pe=measure(prefill,meter,L)
    u,up,de=measure(decode,meter,1)
    return dict(arm=m.arm,seed=seed,L=L,prefill_tps=L/t,decode_tps=1/u,prefill_s=tp,decode_s=up,
                cache_max_abs=diff,cache_flips=flips,**{'pre_'+k:v for k,v in pe.items()},
                **{'dec_'+k:v for k,v in de.items()})

def trial(arm,seed,meter,history,accuracy_rows,times):
    torch.manual_seed(seed)
    torch.cuda.reset_peak_memory_stats()
    m=Model(arm).cuda()
    stat=train(m,seed,meter,history)
    m.eval()
    with torch.inference_mode(),torch.autocast('cuda',dtype=torch.bfloat16):
        for L in LENGTHS:
            accuracy_rows.extend(accuracy(m,seed,L))
            if L in (256,1024,4096):
                times.append(timing(m,seed,L,meter))
    SYNC()
    stat['all_peak_mib']=torch.cuda.max_memory_allocated()/2**20
    return stat

def work(meter,info):
    history,stats,accuracy_rows,times=[],[],[],[]
    for seed in [42,43,44]:
        for arm in ARMS:
            stats.append(trial(arm,seed,meter,history,accuracy_rows,times))
            gc.collect()
            torch.cuda.empty_cache()
            for file,rows in [('training',stats),('history',history),('accuracy',accuracy_rows),('throughput',times)]:
                save(file+'.csv',rows)
            print('complete',len(stats),now()-info['start'],flush=True)

if __name__=='__main__':
    run('A',515,work)
