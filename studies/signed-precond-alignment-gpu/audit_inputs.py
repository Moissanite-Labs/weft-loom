"""Supplementary CPU audit of sequence uniqueness, causal labels, pairing and arm order."""
import ast, os, math, hashlib, json
from pathlib import Path
os.environ.update(CUDA_VISIBLE_DEVICES='',OPENBLAS_NUM_THREADS='1',OMP_NUM_THREADS='1')
import numpy as np
os.chdir(Path(__file__).resolve().parent)
def need(ok):
    if not ok:
        raise ValueError('fixture audit')
def read(f):
    return json.loads(Path(f).read_text())
s = read('receipts/spin.json')
# Use just the three pure NumPy generator functions without importing CUDA code.
tree = ast.parse(Path('spin.py').read_text())
tree.body = [f for f in tree.body if isinstance(f,ast.FunctionDef) and f.name in ('fixture','unit','rotations')]
scope = dict(np=np,math=math,B=32,L=128,C=16,need=lambda b,_:need(b))
exec(compile(tree,'fixture','exec'),scope)
def qmul(q,p):
    w,v = q[:,:1],q[:,1:]
    a,b = p[:,:1],p[:,1:]
    return np.concatenate((w*a-(v*b).sum(1,keepdims=True),w*b+a*v+np.cross(v,b)),1)
def targets(ids,d):
    # Independent rotor product, then conjugation for S2 or left action for S3.
    q = np.tile([1.,0.,0.,0.],(32,1))
    base = np.tile([0.,1.,2.,4.] if d==3 else [1.,2.,4.,8.],(32,1))
    lbls = []
    for symbol in ids.T:
        u = np.eye(3)[symbol//2]*(1-2*(symbol%2))[:,None]
        q = qmul(np.concatenate((np.ones((32,1)),u),1)/math.sqrt(2),q)
        z = qmul(q,base)
        if d==3:
            z = qmul(z,q*[1,-1,-1,-1])[:,1:]
        lbls.append(np.concatenate((z,-z),1).argmax(1))
    return np.stack(lbls,1)
seen = set()
for row in s['inputs']:
    d,b = row['D'],row['batch']
    ids,H,start,lbl = scope['fixture'](d,b)
    need([hashlib.sha256(x.tobytes()).hexdigest() for x in (ids,H,start,lbl)]==row['sha'])
    need(np.array_equal(targets(ids,d),lbl))
    if d==3:
        seen.update(x.tobytes() for x in ids)
    for ch,delta in enumerate([1.e-5,.01]):
        near = np.linalg.norm((start+H)[:,:,ch],axis=-1)
        need(abs(near-math.sqrt(2-2/math.sqrt(1+delta**2))).max()<1.e-10)
need(len(seen)==256)
print('256 unique token sequences shared across spheres, 64/64 input hashes reproduced')
print('65536/65536 prefix labels match independent quaternion action, both adversarial strata verified')
p = read('PREREGISTRATION.json')
l = p['linear']
arms = [('true',g) for g in l['gamma']]+[('printed',g) for g in l['flipped']]+[('chart',0)]
for phase in ['calibration','test']:
    rows = read('receipts/'+phase+'.json')['rows']
    for seed in l[phase]:
        for i,dtype in enumerate(p['dtypes']):
            order = np.random.default_rng(91000+10*seed+i).permutation(len(arms))
            need([arms[j] for j in order]==[(r['kind'],r['gamma']) for r in rows if r['seed']==seed and r['dtype']==dtype])
a = p['spin']
ops = [loss+'-'+op for loss in a['loss'] for op in a['integrator']]+['align-safe40']
pairs = [(op,k) for op in ops for k in a['depths']]
for d in a['D']:
    for i,dtype in enumerate(p['dtypes']):
        order = np.random.default_rng(93000+100*d+i).permutation(len(pairs))
        need([pairs[j] for j in order]==[(r['arm'],r['K']) for r in s['bench'] if r['D']==d and r['dtype']==dtype])
print('100/100 linear and 156/156 spin timing positions match preregistered permutations')
