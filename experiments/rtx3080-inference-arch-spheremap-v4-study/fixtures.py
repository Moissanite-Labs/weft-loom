"""Small offline controls independent of GPU execution."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from verify import need,close
from weights import excess
import sphere
import spherical
from tasks import packet,GROUP,EDGES,ACTIONS
import numpy as np

def tasks():
    for L in [1,2,4,8,16,64,256,1024,2048,4096]:
        tokens,a,b=packet(41,11,0,3,L)
        for j in range(3):
            images=list(range(5))
            active={0}
            for i in range(L):
                f=GROUP[tokens[j,i]]
                images=[f[v] for v in images]
                graph=EDGES[tokens[3+j,i]-6]
                active={v for u in active for v in range(4) if graph[u,v]}
            need(images==a[j].tolist() and int(0 in active)==b[j],'sequential label')
            mat=np.eye(5)
            for symbol in tokens[3+j]:
                mat=mat@ACTIONS[symbol]
            close(mat[0,0]*2,b[j])

def codecs():
    rng=np.random.default_rng(16)
    raw=rng.integers(15000,16100,(64,512),dtype=np.uint16)
    raw[::2]|=32768
    w=(raw.astype('<u4')<<16).view('<f4').astype(float)
    x=w-w.mean()
    close(excess(raw),np.mean(x**4)/np.mean(x**2)**2-3)
    v=x.reshape(-1,4)
    best=spherical.W80[spherical.w80_direction(v)]
    need(np.allclose((v*best).sum(1),(v@spherical.W80.T).max(1)),'W80 exhaustive search')
    for mixed in (False,True):
        p=sphere.quantize(w[:8],mixed=mixed)
        q=sphere.dequantize(p)
        need(p.bpw==4.25 and np.linalg.norm(q-w[:8])<.12*np.linalg.norm(w[:8]),'codec')

def bounds():
    rng=np.random.default_rng(92)
    for k in [2,5]:
        shape=(8192,k)
        z=rng.normal(size=shape).astype('f')
        v=rng.normal(size=shape).astype('f')
        z[:128]=0
        v[:64]=0
        certificates=[]
        for _ in range(12):
            z=z+v
            v=.5*np.roll(v,1,-1)
            a=np.sort(z,axis=1)
            eps=1e-5*(1+abs(z).max(1)+abs(v).max(1))
            safe=a[:,-1]-a[:,-2]>4*abs(v).max(1)+eps
            certificates.append((safe,z.argmax(1)))
        for ok,preds in certificates:
            need(np.array_equal(preds[ok],z.argmax(1)[ok]),'margin bound')

if __name__=='__main__':
    tasks()
    codecs()
    bounds()
    print('PASS | sequential labels, spherical directions, moments, round trips and residual bounds')
