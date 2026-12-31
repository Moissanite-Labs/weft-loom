"""Integer stream generators, independent references, prefix router and exact lanes."""
import heapq
from graphlib import TopologicalSorter
from itertools import permutations
import math

import numpy as np


def group(n):
    ps = list(permutations(range(n)))
    states = [(p,b) for p in ps for b in range(2 if n == 4 else 1)]
    ranks = {s:i for i,s in enumerate(states)}
    tab = [[ranks[tuple(q[k] for k in p), b ^ d] for q,d in states] for p,b in states]
    return states, ranks, tab


GROUPS = [group(4), group(5)]
TABLES = [g[2] for g in GROUPS]
COMM = np.array(TABLES[1]) != np.array(TABLES[1]).T


def reference_product(seq, which):
    states, ranks, _ = GROUPS[which]
    # Prepend factors from right to left. No multiplication table.
    p, bit = states[0]
    for _,_,c,_ in reversed(seq):
        q, b = states[c % len(states)]
        p, bit = tuple(p[k] for k in q), bit ^ b
    return ranks[p,bit]


def product(seq, table):
    state = 0
    for _,_,c,_ in seq:
        state = table[state][c % len(table)]
    return state


def graph_reference(seq):
    # Enumerate paths independently, and take one smallest ready vertex at a time.
    edges, sorter = {}, TopologicalSorter()
    for u,v,_,w in seq:
        sorter.add(v,u)
        edges.setdefault(u,[]).append((v,w))
    sorter.prepare()
    pool, topo = [], []
    while sorter.is_active():
        for u in sorter.get_ready():
            heapq.heappush(pool,u)
        topo.append(heapq.heappop(pool))
        sorter.done(topo[-1])
    stack, costs = [(0,0)], {}
    while stack:
        u,d = stack.pop()
        if u in (1,3):
            costs[u] = min(costs.get(u,10**6),d)
        for v,w in edges.get(u,()):
            stack.append((v,d+w))
    if len(costs) != 1:
        raise ValueError("Unexpected path structure")
    return 17*int(1 in costs)+min(costs.values()), topo


def graph(seq):
    out, deg = {}, {}
    for u,v,_,w in seq:
        deg.setdefault(u,0)
        deg[v] = deg.get(v,0)+1
        out.setdefault(u,[]).append((v,w))
    ready = [v for v in deg if not deg[v]]
    heapq.heapify(ready)
    order,dist = [],{0:0}
    while ready:
        u = heapq.heappop(ready)
        order.append(u)
        for v,w in out.get(u,()):
            if u in dist:
                dist[v] = min(dist.get(v,10**6),dist[u]+w)
            deg[v] -= 1
            if not deg[v]:
                heapq.heappush(ready,v)
    if len(order) != len(deg) or not ({1,3} & dist.keys()):
        return -1, order
    return 17*int(1 in dist)+min(dist.get(1,10**6),dist.get(3,10**6)),order


def solve(seq,route):
    if route == 1:
        return graph(seq)[0]
    return product(seq,TABLES[route-2])


def features(seq):
    """Single pass, no lookahead. Only the prefix through the answer position is read."""
    flow,degree,seen,src = {},{},set(),set()
    joins = reverse = cycles = repeat = noncomm = 0
    trans = [0]*16
    prev = None
    for u,v,c,w in seq:
        flow[u] = flow.get(u,0)+1
        flow[v] = flow.get(v,0)-1
        degree[u] = degree.get(u,0)+1
        degree[v] = degree.get(v,0)+1
        repeat += int(u in src)
        src.add(u)
        cycles += int((v,u) in seen)
        seen.add((u,v))
        kind = 2*int(u<v)+int(w>0)
        if prev is not None:
            a,b,p,t = prev
            joins += int(b==u)
            reverse += int(a==v and b==u)
            noncomm += int(COMM[p%120,c%120])
            trans[4*t+kind] += 1
        prev = (u,v,c,kind)
    n = len(seq)
    m = max(1,n-1)
    entropy = -sum((k/m)*math.log(k/m) for k in trans if k)/math.log(16)
    asym = sum(abs(k-trans[4*(i%4)+i//4]) for i,k in enumerate(trans))/(2*m)
    return [int(any(flow.values())),joins/m,min(1,2*reverse/m),max(degree.values())/n,
            .1*cycles/n,.1*repeat/n,.1*entropy,.1*asym,.1*noncomm/m]


def nearest(x,centers):
    return ((x[:,None,:]-centers[None,:,:])**2).sum(2).argmin(1)


def fit(train):
    return np.array([[features(r) for bank in train.values() for r in bank[0][k,:128].tolist()]
                     for k in range(4)]).mean(1)


def paired(rng,L,positive):
    m = L//2
    middle = rng.choice(254,L-4,replace=False)+4
    paths = [[0]+middle[:m-2].tolist()+[1 if positive else 3],
             [2]+middle[m-2:].tolist()+[3 if positive else 1]]
    if rng.integers(2):
        paths.reverse()
    dag = []
    for path in paths:
        dag.extend(zip(path,path[1:]))
        i = rng.integers(m-2)
        dag.append((path[i],path[rng.integers(i+2,m)]))
    while True:
        perm = rng.permutation(L)
        copy = [dag[i] for i in perm]
        if 4*sum(a[1]==b[0] for a,b in zip(copy,copy[1:])) <= L-1:
            break
    c = rng.integers(0,240,L)
    for i,r in enumerate(rng.random(L-2),2):
        if r < .8:
            low = c[i-1]+1 if r<.5 else c[i-2]+3
            c[i] = c[i]//16*16 + low%16
    w = np.zeros(L,dtype=np.int64)
    w[rng.choice(L,4,replace=False)] = rng.integers(1,5,4)
    neural = [(u,v,a,b) for (u,v),a,b in zip(copy,c.tolist(),w.tolist())]
    ordered = [None]*L
    for i,j in enumerate(perm):
        ordered[j] = neural[i]
    hub,*leaves = rng.choice(258,m+1,replace=False).tolist()
    links = [pair for v in leaves for pair in ((hub,v),(v,hub))]
    c = rng.integers(0,240,L)
    w.fill(0)
    w[rng.choice(L,4,replace=False)] = rng.integers(1,5,4)
    local = [(u,v,a,b) for (u,v),a,b in zip(links,c.tolist(),w.tolist())]
    distant = local[::2]+[local[2*i+1] for i in rng.permutation(m)]
    return neural,ordered,local,distant


def bank(seed,L,n,test=False):
    rng = np.random.default_rng(seed+1000*L)
    x = np.empty((4,n,L,4),np.int64)
    y = np.empty((4,n),np.int64)
    positive = rng.permutation(n)<n//2
    topos = []
    for i in range(n):
        rows = paired(rng,L,positive[i])
        x[:,i] = rows
        y[0,i] = rows[0][-1][2]%16
        y[1,i],topo = graph_reference(rows[1])
        topos.append(topo)
        for j in (2,3):
            y[j,i] = reference_product(rows[j],j-2)
        if test and (sorted(rows[0])!=sorted(rows[1]) or sorted(rows[2])!=sorted(rows[3])):
            raise ValueError('Bag pairing failed')
    return x,y,topos if test else None


def audit(seed,bank,centers):
    """Run shadow solvers before looking at evaluation labels. Reuse outputs across arms."""
    x,y,topos = bank
    _,n,L,_ = x.shape
    rng = np.random.default_rng(seed+1000000+L)
    perm = rng.permutation(4*n)
    rows = x.reshape(-1,L,4)[perm].tolist()
    z = np.array([features(row) for row in rows])
    pred = nearest(z,centers)
    pooled = nearest(z[:,:1],centers[:,:1])
    inverse = perm.argsort()
    info = {}
    for name,route in [('typed',pred),('pooled',pooled)]:
        labels = np.array([solve(row,k) if k else -1 for row,k in zip(rows,route)])
        info[name+'_route'] = route[inverse].reshape(4,n)
        info[name+'_answers'] = labels[inverse].reshape(4,n)
    # Null labels are computed without access to uncorrupted answers.
    dag,topocount,goods,wrong = x[1].tolist(),0,[],[]
    switch = rng.integers(2,size=n)
    for i,row in enumerate(dag):
        label,order = graph(row)
        topocount += int(order==topos[i])
        goods.append(label)
        rewired = [(u,4-v if switch[i] and v in (1,3) else v,c,w) for u,v,c,w in row]
        wrong.append(graph(rewired)[0])
    reach = y[1]//17
    hits = np.array(wrong)//17==reach
    null = dict(reach_hits=int(hits.sum()),switches=int(switch.sum()),
                reach_by_label=[int(hits[reach==j].sum()) for j in (0,1)],
                topology_hits=topocount,dag_hits=int((goods==y[1]).sum()))
    for k,name in enumerate(('s4','s5')):
        table = TABLES[k]
        shuffle = rng.permutation(len(table))
        scrambled = np.array(table)[:,shuffle].tolist()
        seqs = x[k+2].tolist()
        for suffix,t in [('clean',table),('null',scrambled)]:
            got = [product(row,t) for row in seqs]
            null[name+'_'+suffix] = int((got==y[k+2]).sum())
        null[name+'_columns_changed'] = int((shuffle!=np.arange(len(table))).sum())
    info['null']=null
    return info


def dispatch(rows,centers):
    """Online inference path for D. No ground truth or true routes."""
    route = nearest(np.array([features(row) for row in rows]),centers)
    out = np.array([solve(row,k) if k else -1 for row,k in zip(rows,route)])
    return out, np.flatnonzero(route==0)
