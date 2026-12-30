"""Cold cached quantized model. Per-source spectral residual prediction on top of frozen M2."""
from pathlib import Path
import sys, hashlib, math, os
sys.path.insert(0,str(Path(__file__).resolve().parent))
from inputs import H,A6,read,need,digest,inputs,lineage
from nvml_meter import run,cleanup,torch
import runtime as rt
from transformers import AutoModelForCausalLM,AutoConfig
from transformers.initialization import no_init_weights
from safetensors import safe_open
from safetensors.torch import load_file

TEACH=Path(os.environ.get('TEACHER_DIR',str(H/'external/teacher')))
REL=Path(os.environ.get('QUANTIZED_DIR',str(H/'external/quantized-v2')))
RAW=Path(os.environ.get('RAW_WEIGHTS',str(H/'external/raw/A.safetensors')))
M2=REL/'model.safetensors'

def audit():
    slots=load_file(str(Path(os.environ.get('SCALE_SLOTS',str(H/'external/scales/M2.safetensors')))))
    count=0
    with safe_open(RAW,framework='pt') as a,safe_open(M2,framework='pt') as b:
        need(a.keys()==b.keys(),'layout')
        for k in a.keys():
            x,y=a.get_tensor(k),b.get_tensor(k)
            if k.endswith('.scales_f16'):
                need(torch.equal(slots[k],y) and not torch.equal(x,y),'scale slot')
                count+=1
            else:
                need(torch.equal(x,y),k)
    need(count==153,'M2 slots')
    return count

def load(path):
    with no_init_weights():
        m=rt.load_packed(AutoConfig.from_pretrained(REL,local_files_only=True),path)
    m=m.eval().requires_grad_(False).cuda()
    # The prior study uses a simultaneous codebook and packed index involution.
    t=torch.arange(16,device='cuda',dtype=torch.uint8)
    t[2]=13
    t[13]=2
    u=torch.arange(256,device='cuda')
    table=t[u&15] | (t[u>>4]<<4)
    count=0
    for layer in m.modules():
        if isinstance(layer,rt.Packed):
            layer.packed.copy_(table[layer.packed.long()])
            layer.lut.copy_(layer.lut[t.long()])
            count+=1
    need(count==153,'packed layers')
    with safe_open(TEACH/'model.safetensors',framework='pt') as f:
        need(torch.equal(m.lm_head.weight,f.get_tensor('model.embed_tokens.weight').cuda()),'tied head')
    return m

def hidden(m,y,cached=False,tap=False):
    x=y.roll(1,1)
    x[:,0]=124894
    z,aux=[],[]
    if tap:
        handle=m.model.layers[-4].feed_forward.w1.register_forward_pre_hook(
            lambda module,args:aux.append(args[0].clone()))
    chunks=[]
    try:
        for batch in x.split(4):
            aux.clear()
            if not cached:
                z.append(m.model(batch,use_cache=False).last_hidden_state)
            else:
                cache=None
                states=[]
                for tok in batch.split(1,1):
                    o=m.model(tok.contiguous(),cache=cache,use_cache=True)
                    cache=o.cache
                    states.append(o.last_hidden_state)
                z.append(torch.cat(states,1))
            if tap:
                chunks.append(torch.cat(aux,1))
    finally:
        if tap:
            handle.remove()
    return torch.cat(z),torch.cat(chunks) if tap else None

def blocks(h):
    return h.reshape(-1,64,32).transpose(0,1)

def fit(z,mid,teacher,seed):
    # Row observations, 64 disjoint groups. Learn a spectral estimator
    # of the M2 error, then attenuate unreliable predicted error modes.
    z,mid,t=[blocks(a.cpu()).double() for a in (z,mid,teacher)]
    x=torch.cat([z,mid],2)
    e=z-t
    n=x.size(1)
    need(n==3072,'calibration only')
    cov=x.mT@x/n
    eig,V=torch.linalg.eigh(cov)
    U=V[:,:,-16:]
    ridge=.01*cov.diagonal(dim1=-2,dim2=-1).mean(1)
    B=(U/(eig[:,None,-16:]+ridge[:,None,None]))@(U.mT@(x.mT@e/n))
    d=x@B
    res=e-d
    pred=d.mT@d/n
    noise=res.mT@res/n
    jitter=1.e-5*(pred+noise).diagonal(dim1=-2,dim2=-1).mean(1)
    gain=torch.linalg.solve(pred+noise+jitter[:,None,None]*torch.eye(32),pred)
    W=B@gain
    perm=torch.randperm(2048,generator=torch.Generator().manual_seed(seed))
    info=dict(n=n,rank=16,groups=64,permutation=digest(perm.tolist()),
              captured=float(eig[:,-16:].sum()/eig.sum()),noise_trace=float(noise.diagonal(dim1=-2,dim2=-1).sum()),
              pred_trace=float(pred.diagonal(dim1=-2,dim2=-1).sum()),mse=float(e.square().mean()),
              corrected_mse=float((e-x@W).square().mean()),norm=float(W.norm()))
    return (W.float().cuda(),perm.cuda(),perm.argsort().cuda()),info

def apply(z,mid,weights,null):
    W,p,inv=weights
    if null:
        z1,m1=z[...,p],mid[...,p]
    else:
        z1,m1=z,mid
    x=torch.cat([blocks(z1),blocks(m1)],2).float()
    corr=(x@W).transpose(0,1).reshape_as(z)
    return (z.float()-(corr[...,inv] if null else corr)).to(z.dtype)

def logits(model,h):
    return [model.lm_head(x) for x in h.flatten(0,1).split(64)]

def summary(model,target,pred,test,ref=None):
    rows=[]
    hasher=hashlib.sha256()
    for i,(v,u,y) in enumerate(zip(pred,target,test)):
        hasher.update(v.contiguous().view(torch.int16).cpu().numpy())
        p=model.lm_head(u).float().log_softmax(-1)
        q=v.float().log_softmax(-1)
        row=dict(kl=float((p.exp()*(p-q)).sum(-1,dtype=torch.float64).mean()),
                 nll=float(-q.gather(1,y[:,None]).double().mean()))
        if ref is not None:
            base=ref[i].double()
            d=v.double()-base
            prob=base.softmax(-1)
            pd=model.lm_head(u).double().softmax(-1)
            mu=(prob*d).sum(-1)
            row.update(log_partition=float((v.double().logsumexp(-1)-base.logsumexp(-1)).mean()),
                       teacher_shift=float((pd*d).sum(-1).mean()),
                       label_shift=float(d.gather(1,y[:,None]).mean()),
                       linear_kl=float((mu-(pd*d).sum(-1)).mean()),
                       fisher_half=float(.5*(prob*(d-mu[:,None])**2).sum(-1).mean()))
        rows.append(row)
    return dict(windows=rows,logits_sha256=hasher.hexdigest(),
                **{k:sum(r[k] for r in rows)/len(rows) for k in ('kl','nll')})

@torch.no_grad()
def study(board,pre):
    need(inputs()==pre['inputs'],'prior-study inputs')
    out=dict(slots=audit(),sources={})
    for name in ('wiki','python','arabic'):
        plan=lineage(name)
        torch.manual_seed(plan['seed'])
        y=torch.tensor([w['ids'] for w in plan['windows']],device='cuda')
        train,test=y[:48],y[56:]
        old=read(A6/'receipts'/(name+'_cold.json'))['result']['arms']
        arms={}
        data=dict(study=plan['study'],train=digest(train.tolist()),test=digest(test.tolist()),arms=arms)
        out['sources'][name]=data
        teacher=AutoModelForCausalLM.from_pretrained(TEACH,dtype=torch.bfloat16,local_files_only=True,
                trust_remote_code=False).eval().requires_grad_(False).cuda()
        teach_train=hidden(teacher,train)[0]
        def oracle():
            h=hidden(teacher,test,True)[0]
            return h,logits(teacher,h)
        (target,log),_=board.measure(name+'/Teacher',512,oracle)
        arms['Teacher']=summary(teacher,target,log,test)
        del teacher,log
        cleanup()
        calibration=load(M2)
        z,mid=hidden(calibration,train,tap=True)
        weights,data['fit']=fit(z,mid,teach_train,plan['seed'])
        del calibration,teach_train,z,mid
        cleanup()
        baseline=None
        for arm in ('Raw','M2','SpecDeconv','Permuted'):
            model=load(RAW if arm=='Raw' else M2)
            def infer():
                spec=arm in ('SpecDeconv','Permuted')
                h,aux=hidden(model,test,True,spec)
                if spec:
                    h=apply(h,aux,weights,arm=='Permuted')
                return logits(model,h)
            pred,m=board.measure(name+'/'+arm,512,infer)
            arms[arm]=summary(model,target,pred,test,baseline)
            if arm=='M2':
                baseline=pred
            print(name,arm,arms[arm]['kl'],arms[arm]['nll'],m['wall_s'],flush=True)
            del model,pred
            cleanup()
        for key,prior in [('Raw','raw_lut4'),('M2','m2_cov'),('Teacher','oracle_frame')]:
            need(arms[key]['logits_sha256']==old[prior]['logits']['sha256'],'prior-study cold mismatch '+name+' '+key)
        del weights,target,baseline
        cleanup()
    return out
if __name__=='__main__':
    run('E3',study)
