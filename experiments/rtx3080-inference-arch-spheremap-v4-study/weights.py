"""Read only BF16 safetensor payloads. Histogram gives exact rational moments."""
from fractions import Fraction
import hashlib, json, sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT))
import sphere as sm
import spherical as sp

HUB = Path.home()/'.cache/huggingface/hub'
SOURCES = {
    'Qwen2.5-1.5B':'models--Qwen--Qwen2.5-1.5B/snapshots/8faed761d45a263340a0528343f099c05c9a4323',
    'Qwen2.5-0.5B':'models--Qwen--Qwen2.5-0.5B/snapshots/060db6499f32faf8b98477b0a26969ef7d8b9987',
    'Dory2.0-4B':'models--nvidia--NVIDIA-Nemotron-Labs-Dory2.0-4B-BF16/snapshots/d6a003a0790b0bf3b9b03a3b3f9e452b4b50d5be'}
NF4 = np.array([-1., -.6961928009986877, -.5250730514526367, -.39491748809814453,
 -.28444138169288635, -.18477343022823334, -.09105003625154495, 0.,
 .07958029955625534, .16093020141124725, .24611230194568634,
 .33791524171829224, .44070982933044434, .5626170039176941, .7229568362236023, 1.])

def tensors():
    for model, directory in SOURCES.items():
        inventory={}
        for file in sorted((HUB/directory).glob('model*.safetensors')):
            with file.open('rb') as handle:
                length=int.from_bytes(handle.read(8),'little')
                if not 1 <= length < 100000000:
                    raise ValueError(file.name)
                for key,meta in json.loads(handle.read(length)).items():
                    inventory[key]=(file,8+length,meta)
        qwen=model.startswith('Qwen')
        stress=model=="Qwen2.5-1.5B"
        for layer,mlp in ([(15,15)] if stress else [(0,0),(12,12),(23,23)] if qwen else [(0,1),(26,27),(50,51)]):
            for role in ('q','k','v','o','gate','up','down'):
                if stress and role!='q': continue
                att=role in ('q','k','v','o')
                if not qwen and role=='gate':
                    continue
                name=('self_attn' if att else 'mlp') if qwen else 'mixer'
                proj='out' if role=='o' and not qwen and layer!=26 else role
                key=f'model.layers.{layer if att else mlp}.{name}.{proj}_proj.weight'
                file,base,meta=inventory[key]
                shape=tuple(meta['shape'])
                a,b=meta['data_offsets']
                if meta['dtype']!='BF16' or len(shape)!=2 or b-a!=2*np.prod(shape) or base+b>file.stat().st_size:
                    raise ValueError(key)
                yield dict(model=model,key=key,role=role,shape=list(shape),file=file.name), np.memmap(
                    file,mode='r',offset=base+a,shape=shape,dtype='<u2')

def excess(raw):
    hist=np.zeros(65536,dtype=np.int64)
    for chunk in np.array_split(raw.ravel(),1+raw.size//524288):
        hist+=np.bincount(chunk,minlength=65536)
    p=[0]*4
    for i in np.flatnonzero(hist).tolist():
        e=i>>7 & 255
        if e==255:
            raise ValueError('nonfinite BF16')
        x=((i & 127)+128*bool(e)) << max(0,e-1)
        if i>=32768:
            x=-x
        for j in range(4):
            p[j]+=int(hist[i])*x**(j+1)
    n=raw.size
    a,b,c,d=p
    return Fraction(n**3*d-4*n*n*c*a+6*n*b*a*a-3*a**4,(n*b-a*a)**2)-3

def tile(raw):
    r,c=raw.shape
    rows=np.linspace(0,r-1,64,dtype=int)
    blocks=np.linspace(0,c//128-1,4,dtype=int)
    if raw.shape==(1536,1536):
        i,j=np.unravel_index((raw & 32767).argmax(),raw.shape)
        rows[np.abs(rows-i).argmin()]=i
        blocks[np.abs(blocks-j//128).argmin()]=j//128
    return raw[np.ix_(rows,(128*blocks[:,None]+np.arange(128)).ravel())]

def inventory():
    result=[]
    for meta,raw in tensors():
        small=tile(raw)
        full,part=excess(raw),excess(small)
        print(meta['key'],float(full),flush=True)
        result.append(dict(**meta,kappa=float(full),exact=str(full),tile_kappa=float(part),
                           tile_exact=str(part),tile_sha256=hashlib.sha256(small).hexdigest()))
    (ROOT/'inventory.json').write_text(json.dumps(result,indent=2)+'\n')

def baseline(w,name):
    a=w.reshape(-1,64)
    signs=np.tile(sm.signs(w.shape[1]),(len(w),1))
    if name=='v3':
        z=(a*signs)@sm.H
        lut=sm.levels(4)
        scale=np.sqrt(np.mean(z*z,axis=1))
    else:
        z=a
        lut=NF4 if name=='NF4' else np.arange(-7.,8.)
        scale=np.max(abs(z),axis=1)/lut[-1]
    for step in range(4 if name=='v3' else 1):
        s=scale.astype(np.float16).astype(float)[:,None]
        code=lut[np.searchsorted((lut[1:]+lut[:-1])/2,z/np.maximum(s,1.e-8))]
        if step<3 and name=='v3':
            scale=(z*code).sum(1)/(code*code).sum(1)
    q=s*code
    return (((q@sm.H)*signs) if name=='v3' else q).reshape(w.shape)

def codecs(w):
    g=w.reshape(-1,64)
    signs=np.tile(sm.signs(w.shape[1]),(len(w),1))
    tab=sp._dictionary(w,4,np.ones(w.shape[1]))
    out={n:baseline(w,n) for n in ('v3','NF4','RTN-INT4')}
    out.update(Fold80=pairbook(w,True),VQ=pairbook(w,False))
    for name,args in [('W80',sp._w80_fit(g,4,signs)),('RVQ',sp._rvq_fit(g,4,tab))]:
        out[name]=sp._read(*args,name,4,signs,tab).reshape(w.shape)
    lut=sm.quantize(w)
    out['LUT-4']=sm.dequantize(lut)
    out['Mixed-4']=sm.dequantize(sm.quantize(w,mixed=True))
    return out,lut

def prepare():
    for row,(meta,raw) in zip(json.loads((ROOT/'inventory.json').read_text()),tensors(),strict=True):
        a=tile(raw)
        if any(row[k]!=v for k,v in meta.items()) or hashlib.sha256(a).hexdigest()!=row['tile_sha256']:
            raise ValueError(meta)
        w=(a.astype('<u4')<<16).view('<f4').astype(float)
        yield row,w,*codecs(w)

if __name__=='__main__':
    inventory()

def pairbook(w,fold):
    """Meridian pair sharing control versus learned signed pair VQ."""
    x=w.reshape(-1,2)
    if fold:
        order=np.argsort(-np.abs(x),axis=1)
        x=np.take_along_axis(abs(x),order,axis=1).reshape(-1,2,2).mean(1)
    k=80 if fold else 128
    rng=np.random.default_rng(42)
    centers=[x[rng.integers(len(x))]]
    d=np.full(len(x),np.inf)
    for _ in range(k-1):
        d=np.minimum(d,((x-centers[-1])**2).sum(1))
        centers.append(x[rng.choice(len(x),p=d/d.sum())])
    centers=np.array(centers)
    def assign():
        return (np.sum(centers**2,1)-2*x@centers.T).argmin(1)
    for _ in range(10):
        idx=assign()
        count=np.bincount(idx,minlength=k)
        for j in range(2):
            tot=np.bincount(idx,weights=x[:,j],minlength=k)
            np.divide(tot,count,out=centers[:,j],where=count>0)
    centers=centers.astype(np.float16).astype(float)
    q=centers[assign()]
    if fold:
        q=np.take_along_axis(q.repeat(2,axis=0),order,axis=1)*np.where(w.reshape(-1,2)<0,-1.,1.)
    return q.reshape(w.shape)
