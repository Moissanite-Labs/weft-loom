"""SM4A fixed LUT-4. One CTA per output, directly consume both planes."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from runtime import run, check, save, now, torch
from weights import prepare, sm, np
import triton
import triton.language as tl

@triton.jit
def packed(X,HX,W,M,T,G,Y,N:tl.constexpr,K:tl.constexpr,BLOCK:tl.constexpr):
    row=tl.program_id(0)
    batch=tl.program_id(1)
    acc=tl.full((BLOCK,),0.,tl.float32)
    for i in range(0,tl.cdiv(K//2,BLOCK)):
        p=i*BLOCK+tl.arange(0,BLOCK)
        valid=p<K//2
        digit=tl.load(W+row*(K//2)+p,valid,0).to(tl.int32)
        m=tl.load(M+row*(K//64)+p//32,valid,0).to(tl.int32)
        scale=tl.load(G+(m&16383))
        idx=digit+((m>>15)&1)*256
        a=tl.load(T+2*idx)
        b=tl.load(T+2*idx+1)
        off=batch*K+p*2
        rotated=(m&16384)!=0
        u=tl.where(rotated,tl.load(HX+off,valid,0.),tl.load(X+off,valid,0.))
        v=tl.where(rotated,tl.load(HX+off+1,valid,0.),tl.load(X+off+1,valid,0.))
        acc+=scale*(u*a+v*b)
    tl.store(Y+batch*N+row,tl.sum(acc,axis=0))

def gpu(a):
    return torch.tensor(a,device='cuda',dtype=torch.float32)

def setup(pack,n,k,b):
    # Repeat complete groups. The signed input transform repeats with the tile.
    repeat=lambda a: np.tile(a,(n//64,(k+511)//512))[:,:k*a.shape[1]//512].copy()
    codes=torch.from_numpy(repeat(pack.data.reshape(64,-1))).cuda()
    meta=torch.from_numpy(repeat(pack.meta)).cuda()
    h=gpu(sm.H)
    sign=gpu(repeat(sm.signs(512).reshape(1,-1))[0])
    ids=np.arange(256)
    table=gpu(np.vstack((sm.levels(4)[np.stack((ids%16,ids//16),1)],sm.panels(4))))
    gain=gpu(np.r_[sm.gain(np.arange(31*512),9),np.zeros(512)])
    x=torch.randn(b,k,device='cuda',dtype=torch.float16)
    xf=x.float()
    y=torch.empty(b,n,device='cuda')
    def launch():
        hx=((xf*sign).reshape(-1,64)@h).view_as(xf)
        packed[(n,b)](xf,hx,codes,meta,table,gain,y,n,k,256,num_warps=4)
        return y
    return launch,x

def errors(out,ref):
    diff=out.float()-ref
    return diff.abs().max().item(),(diff.norm()/ref.norm()).item()

def bench(meter,fn,b):
    sync=torch.cuda.synchronize
    sync()
    n=8
    for _ in range(3):
        t=now()
        for j in range(n):
            fn()
        sync()
        n=max(4,min(8192,round(n*.12/(now()-t))))
    start=now()
    times=[]
    for _ in range(12):
        t=now()
        for j in range(n):
            fn()
        sync()
        times.append((now()-t)*1e6/n)
    stop=now()
    result=meter.window(start,stop,n*len(times)*b)
    result.update(us=float(np.median(times)),mean_us=(stop-start)*1e6/(n*len(times)),
                  repeats=n,blocks_us=','.join(map(str,times)),j_per_matvec=result['energy_j_per_tok'])
    return result

def cell(meter,info,pack,w,n,k,b):
    torch.cuda.reset_peak_memory_stats()
    launch,x=setup(pack,n,k,b)
    ref=gpu(w).repeat(n//64,(k+511)//512)[:,:k].contiguous()
    fp16=ref.half()
    dense=lambda: torch.matmul(x,fp16.T)
    target=x.float()@ref.T
    out=launch()
    a,r=errors(out,target)
    ah,rh=errors(out,dense().float())
    check(r<1e-4 and a<.005,'packed numerical error')
    lut=bench(meter,launch,b)
    base=bench(meter,dense,b)
    bw=(n*k*34/64+4*(n+k)*b)/lut['us']/1000
    return dict(n=n,k=k,batch=b,max_abs_err=a,rel_frob_err=r,half_max_abs_err=ah,
                half_rel_frob_err=rh,**lut,**{'fp16_'+k:v for k,v in base.items()},
                speedup=base['us']/lut['us'],GB_s=bw,peak_pct=100*bw/info['peak_gbs'],
                peak_mib=torch.cuda.max_memory_allocated()/2**20)

def work(meter,info):
    info['triton']=triton.__version__
    scores=[]
    for j,(meta,w,dec,pack) in enumerate(data):
        x=torch.randn(512,64,device='cuda')
        original=gpu(w)
        ref=original@x
        launch,v=setup(pack,64,512,4)
        a,r=errors(launch(),v.float()@gpu(dec['LUT-4']).T)
        check(r<1e-4,'real tile error')
        for name,weights in dec.items():
            recon=gpu(weights)
            e,rel=errors(recon,original)
            y,yr=errors(recon@x,ref)
            bits={'Fold80':3.25+8*(20+4*80)/w.size,'VQ':3.5+8*(20+4*128)/w.size,
                  'RVQ':4.25+8*256/w.size}.get(name,4.25)
            scores.append(dict(index=j,model=meta['model'],key=meta['key'],kappa=meta['kappa'],
                 tile_kappa=meta['tile_kappa'],codec=name,bpw=bits,max_abs=e,rel_frob=rel,
                 output_max_abs=y,output_rel_frob=yr,packed_max_abs=a if name=='LUT-4' else '',
                 packed_rel_frob=r if name=='LUT-4' else ''))
    save('audit.csv',scores)
    _,_,dec,pack=data[1]
    rows=[]
    for n,k in [(4096,4096),(4096,11008),(11008,4096)]:
        for b in [1,4,16]:
            row=cell(meter,info,pack,dec['LUT-4'],n,k,b)
            rows.append(row)
            save('gemv.csv',rows)
            print(n,k,b,row['us'],row['speedup'],row['rel_frob_err'],flush=True)

if __name__=='__main__':
    data=list(prepare())
    print('CPU codecs complete',len(data),flush=True)
    run('B',300,work)
