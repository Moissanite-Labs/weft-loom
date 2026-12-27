"""Paired CPU experiment. Each encoder receives only a task index and bytes."""
import os
for key in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS'):
    os.environ[key] = '4'
os.environ['CUDA_VISIBLE_DEVICES'] = ''
import hashlib
import json
import math
import random
from fractions import Fraction as F
from itertools import combinations
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
D, V, G = 8, 64, 64
GEN = (1, 2, 4, 8, 16, 32, 3, 60)
SEEDS = list(range(101,109))
FIT, TEST = 96, 96
ARMS = ('I_bpe_rope_tf','I_byte_rope_tf','II_qdag_kron_sheaf_exp','II_hodge_tropical_braid',
        'IIIa_tf_plus_egraph_mem','IIIb_tf_plus_sheaf_coproc','IIIc_frozen_tf_plus_graph_bridge',
        'IIIc_no_kron','IIIc_no_quotient','IIIc_no_faces','IIIc_no_kron_faces',
        'II_no_wave','II_no_faces','II_no_wave_faces','II_no_expander','II_no_hodge','II_no_tropical',
        'IIIc_no_kron_quotient','IIIc_no_quotient_faces','IIIc_interlayer_only','II_exp_internal','II_flow_internal','II_no_hodge_tropical')
TASKS = ('T1','T2','T3x2','T3x4','T4')
# One operation-matched curve and a separate strict arithmetic match.
PANELS = ('work_low','work_high','flop_low')
ALPH = 'abcdefghijklmnopqrstuvwxyz01234=;+*()? -:<>|'
CODE = {s:i+1 for i,s in enumerate(ALPH)}
START = len(CODE)+1
MERGES = V-START-1
PAD = 0
QUERY = V-1
A = 'abcdefghijklmnopqrstuvwxyz'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def generate(task, split, seed, count):
    rng = random.Random(seed*1000+10*TASKS.index(task)+split)
    ood = split == 2
    rows = []
    while len(rows) < count:
        label = len(rows) % 2
        if task == 'T1':
            a,b = rng.sample(A[6:16] if ood else A[:6],2)
            x,y = rng.choices(range(5),k=2)
            p,q,r = rng.choices('+*',k=3)
            block = f'({a}{p}{b})'
            z = x+y if p=='+' else x*y
            t = z+z if q=='+' else z*z
            expr = f'({block}{q}{block})'
            u = t+x if r=='+' else t*x
            expr = f'({expr}{r}{a})'
            if ood:
                expr = f'({block}+{expr})'
                u += z
            if int(u%5 in (1,4)) != label:
                continue
            s = f'{a}={x};{b}={y};{expr}'
            if ood:
                s = ' '+''.join(c+(' ' if rng.random()<0.28 else '') for c in s)
        elif task == 'T2':
            # One pair of examples differs by a swap, preserving signed column counts.
            n = 4 if ood else 2
            cycles = []
            for j in range(n):
                width = (5 if ood else 4) if j==n-1 else 3
                bits = rng.choices([0,1],k=width-1)
                cycles.append(bits+[sum(bits)%2])
            i,j = rng.sample(range(n),2)
            k = rng.randrange(3)
            if cycles[i][k] == cycles[j][k]:
                continue
            def serial():
                return ';'.join(''.join('+-'[b] for b in row) for row in cycles)
            rows.append((serial(),0))
            cycles[i][k],cycles[j][k] = cycles[j][k],cycles[i][k]
            rows.append((serial(),1))
            continue
        elif task.startswith('T3'):
            n = (12 if task.endswith('2') else 24) if ood else 6
            names = rng.sample(A,n)
            facts = []
            for j in range(0,n,3):
                a,b,c = names[j:j+3]
                y = label if j==0 else rng.randrange(2)
                facts += [a+b,b+c,c+str(y)]
            rng.shuffle(facts)
            s = ';'.join(facts)+'?'+names[0]
        else:
            n = 9 if ood else 5
            signs = lambda: rng.choices([-1,1],k=6)
            word = lambda xs: ''.join('+' if x==1 else '-' for x in xs)
            query = signs()
            pairs = [(signs(),rng.choice([-1,1])) for _ in range(n)]
            score = sum(v*sum(a*b for a,b in zip(key,query)) for key,v in pairs)
            if int(score+rng.gauss(0,2)>0) != label:
                continue
            s = ';'.join(word(k)+str((v+1)//2) for k,v in pairs)+'?'+word(query)
        rows.append((s,label))
    rng.shuffle(rows)
    return [r[0] for r in rows], np.array([2*y-1 for _,y in rows],dtype=float)


def replace(ids, pair, code):
    out, i, tests = [],0,0
    while i<len(ids):
        hit = False
        if i+1<len(ids):
            tests += 1
            hit = (ids[i],ids[i+1])==pair
        out.append(code if hit else ids[i])
        i += 2 if hit else 1
    return out, tests+len(out)


def lexicon(raw):
    rows = [[CODE[c] for c in s] for s in raw]
    work = sum(map(len,rows))
    table = []
    for j in range(MERGES):
        counts = {}
        for row in rows:
            for pair in zip(row,row[1:]):
                counts[pair] = counts.get(pair,0)+1
                work += 2
        best = max(counts,key=counts.get)
        work += len(counts)
        table.append(best)
        for i,row in enumerate(rows):
            rows[i],n = replace(row,best,START+j)
            work += n
    return table,work


def tokenize(raw,table,size):
    ids = np.zeros((len(raw),size),dtype=np.int64)
    work = 0
    longest = 0
    for i,s in enumerate(raw):
        row = [CODE[c] for c in s]
        work += len(row)
        for j,pair in enumerate(table):
            row,k = replace(row,pair,START+j)
            work += k
        longest = max(longest,len(row))
        ids[i,:len(row)] = row
        ids[i,-1] = QUERY
        work += len(row)+1
    return ids,work,longest+1


def weights(seed):
    rng = np.random.default_rng(seed)
    def normal(n,m):
        return rng.normal(0,n**(-0.5),(n,m))
    w = [rng.normal(0,.35,(V,D))]
    for _ in range(2):
        w.extend([normal(D,D) for _ in range(4)]+[normal(D,2*D),normal(2*D,D)])
    w.append(normal(D,1))
    return w


def bank_hash(w):
    return digest(b''.join(x.astype('<f8',copy=False).tobytes() for x in w))


def rotary(n):
    a = np.arange(n)[:,None] * np.array([1.,.1,.01,.001])
    return np.cos(a),np.sin(a)


def rotate(x,cs,back=False):
    u,v = x[...,::2],x[...,1::2]
    c,s = cs
    if back:
        return np.stack((c*u+s*v,c*v-s*u),axis=-1).reshape(x.shape)
    return np.stack((c*u-s*v,c*v+s*u),axis=-1).reshape(x.shape)


def normalise(x):
    g = 1/np.sqrt(np.mean(x*x,axis=-1,keepdims=True)+1e-5)
    return x*g,g


def norm_grad(y,g,dy):
    return g*(dy-y*np.mean(y*dy,axis=-1,keepdims=True))


def dense(w,ids,cs,bridge=None,train=False):
    # Pre-norm RoPE with two causal blocks. The last position reads the prefix.
    x = w[0][ids]
    cache = []
    n = ids.shape[1]
    mask = np.triu(np.ones((n,n),bool),1)[None] | (ids==0)[:,None,:]
    for j in (1,7):
        a,b,c,o,f,h = w[j:j+6]
        z,g = normalise(x)
        q,k,v = rotate(z@a,cs),rotate(z@b,cs),z@c
        scores = (q @ k.transpose(0,2,1)) * (D**-.5)
        scores[mask] = -np.inf
        p = np.exp(scores-scores.max(-1,keepdims=True))
        p /= p.sum(-1,keepdims=True)
        y = p@v
        t = x+y@o
        u,r = normalise(t)
        m = np.tanh(u@f)
        x = t+m@h
        if j==1 and bridge is not None:
            x[:,-1] += bridge
        if train:
            cache.append((z,g,q,k,v,p,y,u,r,m))
    return x,cache


def gram(x,y):
    return x.reshape(-1,x.shape[-1]).T @ y.reshape(-1,y.shape[-1])


def gradients(w,ids,cs,target):
    x,cache = dense(w,ids,cs,train=True)
    dl = (x[:,-1] @ w[-1]-target[:,None])/len(ids)
    grad = [None]*len(w)
    grad[-1] = x[:,-1].T@dl
    dx = np.zeros_like(x)
    dx[:,-1] = dl@w[-1].T
    for j in (7,1):
        a,b,c,o,f,h = w[j:j+6]
        z,g,q,k,v,p,y,u,r,m = cache.pop()
        dm = (dx@h.T)*(1-m*m)
        dt = dx+norm_grad(u,r,dm@f.T)
        dy = dt@o.T
        dp = dy @ v.transpose(0,2,1)
        dv = p.transpose(0,2,1)@dy
        ds = p*(dp-(p*dp).sum(-1,keepdims=True))*(D**-.5)
        dq = rotate(ds@k,cs,True)
        dk = rotate(ds.transpose(0,2,1)@q,cs,True)
        dz = dq@a.T+dk@b.T+dv@c.T
        grad[j:j+6] = [gram(z,dq),gram(z,dk),gram(z,dv),gram(y,dt),gram(u,dm),gram(m,dx)]
        dx = dt+norm_grad(z,g,dz)
    grad[0] = np.zeros_like(w[0])
    np.add.at(grad[0],ids,dx)
    return grad


def dense_cost(b,n):
    # Dot products cost 2k-1, reductions k-1, elementary functions one.
    d,m = D,b*n
    norm = 3*d+3
    layer = 2*norm + 4*d*(2*d-1) + 6*d + 2*d + 2*d*(2*d-1)+2*d+d*(4*d-1)
    att = n*(2*d-1)+n+4*n-1+d*(2*n-1)
    # mask lookup, OR, masked write, max comparison per entry. Base embedding lookup.
    return 2*m*(layer+att), m*(1+3*n+2*(n-1))


def pre_cost(b,n,params):
    d,m = D,b*n
    # Forward, score, squared-loss derivative, head gradient and pullback.
    f,ops = dense_cost(b,n)
    f += b*(2*d-1+2+d)+d*(2*b-1)
    # Six weight gradients per layer; two FF pullbacks plus tanh derivative,
    # two RMS pullbacks, residuals, output projection, attention and QKV.
    f += 2*(8*d*d*(2*m-1)+m*(
        2*d*(2*d-1)+6*d+d*(4*d-1)+2*(5*d+d)+d*(2*d-1)
        + n*(2*d-1)+d*(2*n-1)+5*n-1+2*d*(2*n-1)
        +6*d+3*d*(2*d-1)+2*d))
    return f+m*d+2*params,ops+m


def pretrain(seed):
    w = weights(seed)
    raw,labels = [],[]
    for task in TASKS:
        s,y = generate(task,0,seed,64)
        raw.extend(s)
        labels.extend(y)
    table,build = lexicon(raw)
    n = max(map(len,raw))+1
    byte,i,_ = tokenize(raw,[],n)
    bpe,j,_ = tokenize(raw,table,n)
    cs = rotary(n)
    p = sum(t.size for t in w)
    f,ops = pre_cost(16,n,p)
    rng = np.random.default_rng(seed+40)
    y = np.array(labels)
    initial = bank_hash(w)
    steps = 0
    for epoch in range(4):
        for idx in rng.permutation(len(raw)).reshape(-1,16):
            ids = (byte if (steps+epoch)%2 else bpe)[idx]
            grad = gradients(w,ids,cs,y[idx])
            for a,g in zip(w,grad):
                a -= .012*g
            steps += 1
    for a in w:
        a.flags.writeable = False
    return w,table,dict(initial=initial,before=bank_hash(w),steps=steps,params=p,
        flops=f*steps+3*n*(D//2),ops=ops*steps+build+i+j,merges=table)


class Workspace:
    """Stream typed records. One dictionary operation counts as one logical op."""
    def __init__(self,quot,kron,faces,tropical):
        self.q,self.k,self.h,self.t = quot,kron,faces,tropical
        self.ids,self.sign,self.interned = [],[],{}
        self.f = self.ops = 0
        self.msg = np.zeros(D)

    def emit(self,key,symbol,sign=1):
        self.ops += 1
        if self.q and key in self.interned:
            return self.interned[key]
        idx = len(self.ids)
        if self.q:
            self.interned[key] = idx
            self.ops += 1
        self.ids.append(CODE[symbol])
        self.sign.append(sign)
        self.ops += 2
        return idx

    def conduct(self,length):
        # Series of unit conductances. Each interior pivot is c+1.
        c = 1.
        for _ in range(length-1):
            c = c/(c+1.)
            self.f += 2
        return c

    def arithmetic(self,s):
        clean = s.replace(' ','')
        self.ops += len(s)
        left,right,expr = clean.split(';')
        env = {}
        for row in (left,right):
            env[row[0]] = (self.emit(('number',row[2]),row[2]),int(row[2]))
            self.ops += 2
        stack,values = [],{}
        for c in expr:
            self.ops += 1
            if c=='(':
                continue
            if c in '+*':
                stack.append(c)
            elif c==')':
                b,op,a = stack.pop(),stack.pop(),stack.pop()
                self.ops += 4
                node = self.emit((op,min(a[0],b[0]),max(a[0],b[0])),op)
                self.ops += 2
                v = 0
                if self.q:
                    self.ops += 1
                    if node not in values:
                        values[node] = ((a[1]+b[1]) if op=='+' else (a[1]*b[1]))%5
                        self.ops += 3
                    v = values[node]
                    self.ops += 1
                stack.append((node,v))
            else:
                stack.append(env[c])
                self.ops += 1
            self.ops += 1
        if self.q:
            self.msg[stack[-1][1]] = 3.
            self.ops += 1
        if self.k:
            # Dirichlet extension on the two binding branches at the root.
            x,y = env[left[0]][1],env[right[0]][1]
            u,v = self.conduct(expr.count(left[0])),self.conduct(expr.count(right[0]))
            self.msg[5] = (u*x+v*y)/(u+v)
            self.f += 5
            self.ops += 2*len(expr)+2

    def cycles(self,s):
        for j,cycle in enumerate(s.split(';')):
            transport = 1.
            dp = (0.,100.)
            for i,c in enumerate(cycle):
                e = 1 if c=='+' else -1
                self.emit(('edge',j,i),c,e)
                self.ops += 1
                if self.h:
                    transport *= e
                    self.f += 1
                if self.t:
                    x,y = dp if e==1 else dp[::-1]
                    dp = min(x,y+1.),min(y,x+1.)
                    self.f += 2
                    self.ops += 3
            if self.h:
                self.msg[6] += 1.-transport
                self.f += 2
            if self.t:
                self.msg[7] += dp[0]
                self.f += 1

    def recall(self,s):
        rows,query = s.split('?')
        nxt = {}
        for j,row in enumerate(rows.split(';')):
            a,b = row
            self.emit(('key',a),a)
            self.emit(('ref',b),b)
            if self.q:
                nxt[a] = b
                self.ops += 1
        self.emit(('key',query),query)
        if self.q:
            self.msg[5] = float(CODE[nxt[query]])/26.
            self.f += 1
            self.ops += 2
        if self.k:
            # Without alias resolution only the adjacent terminal is visible.
            if self.q:
                depth = 0
                while query in nxt:
                    query = nxt[query]
                    depth += 1
                    self.ops += 3
                self.ops += 1
            else:
                query = rows[-1]
                depth = 1
                self.ops += 1
            if query in '01':
                g = self.conduct(depth)
                self.msg[6] = (1. if query=='1' else -1.)*g/(g+.25)
                self.f += 3
            self.ops += 2
        if self.t:
            # Bellman updates over directed binding edges, from the two terminals.
            dist = {'0':(0.,99.),'1':(99.,0.)}
            for _ in range(3):
                new = {}
                for a,b in nxt.items():
                    x,y = dist.get(b,(99.,99.))
                    u,v = dist.get(a,(99.,99.))
                    new[a] = min(x+1.,u),min(y+1.,v)
                    self.f += 2
                    self.ops += 5
                dist.update(new)
                self.ops += len(new)
            u,v = dist[s[-1]]
            self.msg[7] = (u-v)/96.
            self.f += 2
            self.ops += 1

    def mixing(self,s):
        # No key matching. The paths summarise the marginals of each record.
        for j,row in enumerate(s.replace('?',';').split(';')):
            x = 0.
            for i,c in enumerate(row):
                sign = 1 if c in '+1' else -1
                self.emit(('sample',j,i),c,sign)
                x += sign
                self.f += 1
                self.ops += 1
            if self.k:
                self.msg[5] += self.conduct(len(row))*x
                self.f += 2
            if self.h:
                self.msg[6] += x*x
                self.f += 2

    def run(self,task,s):
        self.ops += len(s)
        if task=='T1':
            self.arithmetic(s)
        elif task=='T2':
            self.cycles(s)
        elif task=='T4':
            self.mixing(s)
        else:
            self.recall(s)
        return self


def config(i):
    q = i in (2,3,4,6,7,9,10,11,12,13,14,15,16,19,20,21,22)
    k = i in (2,3,4,6,8,9,11,12,13,14,15,16,18,19,20,21,22)
    h = i in (2,5,6,7,8,11,14,17,19,20)
    return q,k,h,i in (3,15,21)


def graphs(raw,task,i):
    rows = [Workspace(*config(i)).run(task,s) for s in raw]
    b = len(rows)
    ids = np.zeros((b,G),int)
    signs = np.ones((b,G,1))
    messages = np.stack([z.msg for z in rows])
    for r,z in enumerate(rows):
        # Sequential folding on overflow. Retain the last symbol at each site.
        for j,(idx,s) in enumerate(zip(z.ids,z.sign)):
            ids[r,j%G] = idx
            signs[r,j%G] = s
            z.ops += 3
    return ids,signs,messages,sum(z.f for z in rows),sum(z.ops for z in rows),sum(len(z.ids) for z in rows)


def sparse(w,ids,sign,msg,i):
    b,n = ids.shape
    m,d = b*n,D
    x = w[0][ids]
    prev = x
    f,ops = 0,m
    if i in (3,15,16,21,22):
        route = np.r_[np.roll(np.arange(63).reshape(-1,3),-1,axis=1).ravel(),63]
        ops += n
    elif i==14:
        route = np.stack(((np.arange(n)-1)%n,(np.arange(n)+1)%n))
        ops += 4*n
    else:
        route = np.arange(n)[None,:]^np.array(GEN)[:,None]
        ops += n*len(GEN)
    for j in (1,7):
        a,k,v,o,l,h = w[j:j+6]
        z,_ = normalise(x)
        u = z@a
        flow = z@k
        r = z@v
        if i in (3,15,16,21,22):
            # Oriented edge field, projected on the cycle space of disjoint triangles.
            e = flow[:,route]-flow+r
            ops += m
            f += 2*m*d
            if i not in (15,22):
                face = e[:,:63].reshape(b,21,3,d)
                curl = face.mean(2,keepdims=True)
                e[:,:63] = (face-curl).reshape(b,63,d)
                u[:,:63].reshape(b,21,3,d)[:] += .25*curl
                f += b*21*d*(3+3+1+3)
            y = e-e[:,route]+u
            ops += m
            f += 2*m*d
        else:
            # Signed vertex frames give inverse transports on reversed edges.
            neigh = (sign*flow)[:,route].mean(1)
            y = sign*neigh+u*r
            ops += m*len(route)
            f += m*d*(len(route)+4)
        t = x+y@o
        if i in (2,12,14,20):
            # Discrete damped velocity and a connection Laplacian on the state.
            t += .25*(sign*(sign*x)[:,route].mean(1)-x)
            f += m*d*(len(route)+5)
            ops += m*len(route)
            if j==7:
                t += .4*(x-prev)
                f += 3*m*d
        t[:,-1] += msg
        zz,_ = normalise(t)
        prev,x = x,t+np.tanh(zz@l)@h
        f += m*(2*(3*d+3)+4*d*(2*d-1)+2*d+2*d*(2*d-1)+2*d+d*(4*d-1))+b*d
    return x,f,ops


def cap(b,n,panel):
    # Common budgets fixed by the raw byte bucket, before inspecting an outcome.
    f,o = dense_cost(b,n)
    return (max(f+o, b*210000)+b*20000)*(2 if panel=='work_high' else 1)


def refine(x,w,available):
    # A recurrent token FFN. An activation is tanh or z*tanh(z).
    # A full dot, tanh, and outer update cost exactly 4d per hidden unit.
    # First 'extra' units use the additional multiplicative gate.
    b,n,d = x.shape
    units,extra = divmod(available,4*d)
    if units<extra:
        raise ValueError('Insufficient work for the tail')
    total = units
    flat = x.reshape(-1,d)
    r = 0
    while units:
        a,o = (w[5],w[6]) if r%2==0 else (w[11],w[12])
        cols = min(2*d, units//(b*n))
        rows = b*n
        if not cols:
            cols,rows = 1,units
        h = flat[:rows]@a[:,:cols]
        z = np.tanh(h)
        k = min(extra,z.size)
        z.ravel()[:k] *= h.ravel()[:k]
        extra -= k
        flat[:rows] += z@o[:cols]
        r += 1
        units -= rows*cols
    return total,available%(4*d),r


def encode(w,table,raw,task,i,panel):
    b,n = len(raw),max(map(len,raw))+1
    cost = {}
    nodes = 0
    s = np.zeros((b,D))
    if i>=2:
        ids,sign,s,gf,go,nodes = graphs(raw,task,i)
        cost['graph'] = [gf,go]
    if i in (2,3,11,12,13,14,15,16,20,21,22):
        x,f,ops = sparse(w,ids,sign,s,i)
        cost['sparse'] = [f,ops]
        # Largest explicitly routed tensor, or three hidden fields.
        scratch = 8*b*G*D*(8 if i in (2,11,12,13,20) else 3)
    else:
        code,work,width = tokenize(raw,[] if i==1 else table,n)
        code[:,width-1] = QUERY
        code = code[:,:width]
        work += b
        cost['lex'] = [0,work]
        f,ops = dense_cost(b,width)
        cost['dense'] = [f+3*width*(D//2),ops]
        bridge = None
        if i>=2:
            # Parallel signed transport of token features plus the typed readout.
            z = w[0][ids]
            if config(i)[2]:
                z = sign*z
            bridge = np.tanh(s+z.mean(1))
            cost['bridge'] = [b*D*(G*(1+int(config(i)[2]))+3),b*G]
        x,_ = dense(w,code,rotary(width),bridge)
        scratch = 8*b*max(width*width,3*width*D,G*D if i>=2 else 0)
    # Preserve the original final score before spending the remaining budget.
    logit = .25*(x[:,-1]@w[-1])
    aux = .05*np.tanh(x[:,-1])+(np.zeros_like(s) if i in (19,20,21) else s)
    cost['read'] = [b*(5*D+x.shape[1]*D),0]
    goal = cap(b,n,panel)
    used = sum(v[0]+(0 if panel.startswith('flop') else v[1]) for v in cost.values())
    units,gates,steps = refine(x,w,goal-used)
    cost['refine'] = [4*D*units+gates,0]
    features = np.column_stack((x.mean(1),aux,np.ones(b)))
    return features,logit,dict(cost=cost,n=n,b=b,nodes=nodes,cap=goal,width=x.shape[1],
                               units=units,gates=gates,steps=steps,scratch=scratch)


def fit_head(x,l,y):
    # Normal equations by fixed-order elimination with ridge on all coordinates.
    m,p = x.shape
    a = x.T@x
    a.flat[::p+1] += 1.
    rhs = x.T@(y[:,None]-l)
    f = (p*p+p)*(2*m-1)+p+m
    for j in range(p):
        rhs[j] /= a[j,j]
        a[j,j+1:] /= a[j,j]
        mul = a[:,j:j+1].copy()
        mul[j] = 0
        a[:,j+1:] -= mul*a[j,j+1:]
        rhs -= mul*rhs[j]
        f += (p-j)*(1+2*p)
    return rhs,f


def trial(w,table,task,i,panel,train,test):
    x,l,budget = encode(w,table,train[0],task,i,panel)
    coef,fit = fit_head(x,l,train[1])
    a,score,ev = encode(w,table,test[0],task,i,panel)
    prediction = ((a@coef+score).ravel()>=0)
    if not np.isfinite(coef).all():
        raise ValueError('Fit failed')
    return dict(train=budget,test=ev,fit=fit,apply=TEST*2*len(coef),
                bits=np.packbits(prediction).tobytes().hex(),
                hits=int(np.sum(prediction==(test[1]>0))))


def program_only(task,train,test):
    def design(raw):
        _,_,msg,f,o,_ = graphs(raw,task,6)
        return np.column_stack((msg,np.ones(len(raw)))),[f,o]
    x,train_cost = design(train[0])
    a,test_cost = design(test[0])
    coef,fit = fit_head(x,np.zeros((FIT,1)),train[1])
    pred = (a@coef).ravel()>=0
    return dict(train=train_cost,test=test_cost,fit=fit,apply=TEST*(2*len(coef)-1),
                bits=np.packbits(pred).tobytes().hex(),hits=int(np.sum(pred==(test[1]>0))))


def one_seed(seed):
    w,table,meta = pretrain(seed)
    rows = {}
    for task in TASKS:
        train = generate(task,1,seed,FIT)
        test = generate(task,2,seed,TEST)
        sets = digest(repr((train[0],test[0],train[1].tolist(),test[1].tolist())).encode())
        rows[task] = dict(data=sets,program=program_only(task,train,test),labels=np.packbits(test[1]>0).tobytes().hex())
        for panel in PANELS:
            rows[task][panel] = [trial(w,table,task,i,panel,train,test) for i in range(len(ARMS))]
            if bank_hash(w)!=meta['before']:
                raise ValueError('Base weights changed')
    meta['after'] = bank_hash(w)
    return dict(seed=seed,bank=meta,rows=rows)


def summaries(records):
    tests,curve = [],[]
    for task in TASKS:
        for panel in PANELS:
            groups = [[z['rows'][task][panel][i] for z in records] for i in range(len(ARMS))]
            points = []
            for i,rows in enumerate(groups):
                hot = sum(r['hits'] for r in rows)
                def total(key):
                    return sum(r['test'][key] for r in rows)
                f = sum(sum(v[0] for v in r['test']['cost'].values())+r['apply'] for r in rows)
                o = sum(sum(v[1] for v in r['test']['cost'].values())+TEST for r in rows)
                overhead = sum(sum(sum(v) for k,v in r['test']['cost'].items()
                                   if k in ('graph','bridge','sparse','lex')) for r in rows)
                # Serial stages proxy: two blocks, refinement calls, parsing and read.
                points.append([hot,f,o,total('scratch'),total('steps')+len(rows)*(4+int(i>=2)),overhead])
            for i,(hits,f,o,mem,steps,front) in enumerate(points):
                def beats(p):
                    return (p[0]>=hits and p[1]+p[2]<=f+o and p[3]<=mem and p[4]<=steps
                            and (p[0],p[1]+p[2],p[3],p[4])!=(hits,f+o,mem,steps))
                curve.append([task,panel,i,hits,f,o,mem,steps,front,not any(map(beats,points))])
            groups.append([z['rows'][task]['program'] for z in records])
            for i,j in combinations(range(len(groups)),2):
                delta = [a['hits']-b['hits'] for a,b in zip(groups[i],groups[j])]
                pos,neg = sum(x>0 for x in delta),sum(x<0 for x in delta)
                n = pos+neg
                p = min(F(1),F(2*sum(math.comb(n,k) for k in range(min(pos,neg)+1)),2**n))
                tests.append([task,panel,i,j,sum(delta),pos,neg,str(p)])
    bound = F(0)
    for rank,row in enumerate(sorted(tests,key=lambda r:F(r[-1]))):
        bound = max(bound,min(F(1),F(row[-1])*(len(tests)-rank)))
        row.append(str(bound))
    return curve,tests


def run():
    records = []
    for seed in SEEDS:
        records.append(one_seed(seed))
        print('completed',seed,flush=True)
    curve,tests = summaries(records)
    obj = dict(program_index=len(ARMS),arms=ARMS,tasks=TASKS,panels=PANELS,fit=FIT,test=TEST,records=records,
               params=records[0]['bank']['params']+2*D+1,curve=curve,tests=tests)
    (HERE/'results.json').write_text(json.dumps(obj,sort_keys=True,separators=(',',':'),allow_nan=False)+'\n')
    export_curves(obj)


def export_curves(obj):
    """Totals sum eight independent budgets. Each point pays for its own bank."""
    import csv
    rows = []
    for task,panel,i,hits,f,o,mem,depth,over,front in obj['curve']:
        ex = [z['rows'][task][panel][i] for z in obj['records']]
        pre_f = sum(z['bank']['flops'] for z in obj['records'])
        pre_o = sum(z['bank']['ops'] for z in obj['records'])
        adapt_f = sum(r['fit']+sum(c[0] for c in r['train']['cost'].values()) for r in ex)
        adapt_o = sum(sum(c[1] for c in r['train']['cost'].values()) for r in ex)
        totals = dict(task=task,panel=panel,arm=ARMS[i],hits=hits,queries=TEST*len(ex),
                      accuracy=round(hits/(TEST*len(ex)),8),params=obj['params'],fitted=2*D+1,
                      pre_f=pre_f,pre_o=pre_o,adapt_f=adapt_f,adapt_o=adapt_o,
                      infer_f=f,infer_o=o,all_f=pre_f+adapt_f+f,all_o=pre_o+adapt_o+o,
                      peak_proxy_max_bytes=max(r['test']['scratch'] for r in ex),
                      peak_proxy_sum_bytes=mem,serial_stages_sum=depth,front_panel=int(front))
        for key in ('lex','dense','graph','bridge','sparse','read','refine'):
            for j,name in enumerate(('f','o')):
                totals[key+'_'+name] = sum(r['test']['cost'].get(key,[0,0])[j] for r in ex)
        rows.append(totals)
    for a in rows:
        def metrics(v):
            return (-v['hits'],v['infer_f']+v['infer_o'],v['peak_proxy_sum_bytes'],v['serial_stages_sum'])
        def dominates(b):
            ab = list(zip(metrics(a),metrics(b)))
            return all(y<=x for x,y in ab) and any(y<x for x,y in ab)
        a['front_across_budgets'] = int(not any(dominates(b) for b in rows if b['task']==a['task']))
    with (HERE/'pareto.csv').open('w',newline='') as out:
        writer = csv.DictWriter(out,fieldnames=list(rows[0]),lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


if __name__=='__main__':
    run()
