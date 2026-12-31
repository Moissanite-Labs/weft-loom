"""Finite witnesses over integers and rationals. No external inputs."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from fractions import Fraction as Q
from itertools import combinations, product
import json
from math import gcd
import sys


class Mismatch(Exception):
    pass


def require(truth, label):
    if not truth:
        raise Mismatch(label)


def transpose(a):
    return [list(row) for row in zip(*a, strict=True)]


def dot(x, y):
    return sum(a*b for a, b in zip(x, y, strict=True))


def mul(a, b):
    cols = transpose(b)
    return [[dot(x, y) for y in cols] for x in a]


def identity(d):
    return [[int(i == j) for i in range(d)] for j in range(d)]


def add(a, b, scale=1):
    return [[x + scale*y for x, y in zip(s, t, strict=True)]
            for s, t in zip(a, b, strict=True)]


def solve(a, b):
    d = len(a)
    rows = [list(map(Q, x+y)) for x, y in zip(a, b, strict=True)]
    for j in range(d):
        pivot = next(i for i in range(j, d) if rows[i][j])
        rows[pivot], rows[j] = rows[j], rows[pivot]
        rows[j] = [Q(v, rows[j][j]) for v in rows[j]]
        for i in range(d):
            if i != j and rows[i][j]:
                rows[i] = [u-rows[i][j]*v for u, v in zip(rows[i], rows[j], strict=True)]
    return [r[d:] for r in rows]


def wedge(x, y, shifts):
    d = len(x)
    return [x[i]*y[j] - x[j]*y[i] for s in shifts
            for i in range(d) for j in [(i+s) % d]]


def rank(rows):
    pivots = {}
    for v in rows:
        for i, p in enumerate(v):
            if not p:
                continue
            if i not in pivots:
                pivots[i] = [Q(a, p) for a in v]
                break
            for j, a in enumerate(pivots[i]):
                v[j] -= p*a
    return len(pivots)


def bracket(e, f):
    # Sparse matrix units. Each nonzero bracket is one signed plane.
    terms = {}
    for (a, b), sign in ((e, 1), (f, -1)):
        c, d = f if sign == 1 else e
        for i, j, p in ((a,b,1), (b,a,-1)):
            for k, l, q in ((c,d,1), (d,c,-1)):
                if j == k:
                    terms[i,l] = terms.get((i,l), 0) + sign*p*q
    return {k:v for k,v in terms.items() if v}


def lie(edges):
    reached = set(edges)
    todo = list(edges)
    while todo:
        e = todo.pop()
        for f in edges:
            if not set(e).intersection(f):
                continue
            m = bracket(e, f)
            if m:
                i, j = min(m)
                require(i < j and len(m) == 2 and m[j,i] == -m[i,j], 'skew bracket')
                if (i,j) not in reached:
                    reached.add((i,j))
                    todo.append((i,j))
    return reached


def graph():
    cases = 0
    for d in range(2, 10):
        unit = identity(d)
        pairs = list(combinations(range(d), 2))
        for mask in range(1 << (d//2)):
            raw = [s for s in range(1,d//2+1) if mask >> (s-1) & 1]
            shifts = raw + [0, d] + [-s for s in raw] + raw
            rows = [wedge(unit[i], unit[j], shifts) for i,j in pairs]
            edges = {e for e,r in zip(pairs, rows, strict=True) if any(r)}
            h = {min(s%d, (-s)%d) for s in shifts} - {0}
            expected = d*len(h) - (d//2 if d%2 == 0 and d//2 in h else 0)
            require(rank(rows) == expected == len(edges), 'wedge rank')
            g = gcd(d, *shifts)
            closure = lie(edges)
            require(closure == {(i,j) for i,j in pairs if (i-j)%g == 0}, 'lie support')
            require(len(closure) == g*(d//g)*(d//g-1)//2 and
                    (len(closure) == len(pairs)) == (g == 1), 'connectivity')
            cases += 1
    require(wedge([1,0,0],[0,0,1],[1]) == [0,0,-1], 'wrapped sign')
    require(bracket((0,1),(1,2)) == {(0,2):1,(2,0):-1}, 'plane sign')
    return cases


def cayley(b, step):
    eye = identity(len(b))
    t = step*Q(1,2)
    return solve(add(eye,b,-t), add(eye,b,t))


def ring(w):
    d = len(w)
    b = [[0]*d for _ in w]
    for i, v in enumerate(w):
        j = (i+1)%d
        b[i][j] += v
        b[j][i] -= v
    return b


def bordered(w, x, step):
    # Eliminate the open chain, then its scalar complement.
    t = step*Q(1,2)
    n = len(w)-1
    r = [v+t*(w[i]*x[(i+1)%len(w)]-w[i-1]*x[i-1]) for i,v in enumerate(x)]
    upper = [-t*v for v in w[:n-1]]
    piv = [Q(1)]
    low = []
    for a in upper:
        low.append(Q(-a,piv[-1]))
        piv.append(1-low[-1]*a)

    def chain(z):
        out = z[:]
        for i in range(1,n):
            out[i] -= low[i-1]*out[i-1]
        out[-1] = Q(out[-1],piv[-1])
        for i in reversed(range(n-1)):
            out[i] = Q(out[i]-upper[i]*out[i+1],piv[i])
        return out

    u = [t*w[-1]]+[0]*(n-2)+[-t*w[-2]]
    a, b = chain(r[:-1]), chain(u)
    last = Q(r[-1]+dot(u,a),1+dot(u,b))
    return [a[i]-last*b[i] for i in range(n)] + [last]


def dynamics():
    cases = 0
    for d in range(3,10):
        for style in range(3):
            x = [Q((i*3+1)%7-2, i+1) for i in range(d)]
            y = [i*i-2 for i in range(d)]
            w = [1]*d if style == 0 else wedge(x,y,[1])
            b = ring(w)
            if style == 2:
                b = add(b,mul(ring([1]*d), mul(ring([1]*d),ring([1]*d))))
            require(add(b,transpose(b)) == [[0]*d for _ in range(d)], 'skew')
            for step in [Q(0), Q(2,3), Q(-1,4)]:
                v = [dot(row,x) for row in b]
                e = [a+step*u for a,u in zip(x,v)]
                require(dot(e,e) == dot(x,x)+step**2*dot(v,v), 'drift')
                q = cayley(b, step)
                require(mul(transpose(q),q) == identity(d), 'orthogonal')
                z = [dot(row,x) for row in q]
                require(dot(z,z) == dot(x,x), 'norm')
                require([2*(z[i]-x[i]) for i in range(d)] ==
                        [step*dot(row,[a+c for a,c in zip(x,z)]) for row in b], 'midpoint')
                require([dot(row,z) for row in cayley(b,-step)] == x, 'reversal')
                cases += 1
    require([dot(row,[1]*5) for row in ring([1]*5)] == [0]*5, 'kernel')
    return cases


def layer(x, y, s, step):
    # The full directed offset sum uses both contributions on a two-cycle.
    d = len(x)
    out = x[:]
    weights = [dot([x[i],-y[i]], [y[(i+s)%d],x[(i+s)%d]]) for i in range(d)]
    seen = set()
    for start in range(d):
        if start in seen:
            continue
        path = []
        j = start
        while j not in seen:
            path.append(j)
            seen.add(j)
            j = (j+s)%d
        w = [weights[j] for j in path]
        u = [x[j] for j in path]
        if len(path) == 1:
            continue
        if len(path) == 2:
            t = (w[0]-w[1])*step*Q(1,2)
            v = [Q((1-t*t)*u[0]+2*t*u[1],1+t*t),
                 Q((1-t*t)*u[1]-2*t*u[0],1+t*t)]
        else:
            v = bordered(w,u,step)
        for j,a in zip(path,v,strict=True):
            out[j] = a
    return out


def cycles():
    cases = 0
    for d in range(2,12):
        x = [Q(j-2,3) for j in range(d)]
        y = [j%3-1 for j in range(d)]
        for s in range(d):
            m = [[0]*d for _ in x]
            for i in range(d):
                j = (i+s)%d
                v = x[i]*y[j]-y[i]*x[j]
                m[i][j] += v
                m[j][i] -= v
            z = layer(x,y,s,Q(1,4))
            require([8*(a-b) for a,b in zip(z,x)] ==
                    [dot(row,[a+b for a,b in zip(x,z)]) for row in m], 'cycle solve')
            require(dot(x,x) == dot(z,z), 'cycle norm')
            cases += 1
    left, right = ring([1,0,0]),ring([0,1,0])
    split = mul(cayley(left,1),cayley(right,1))
    require(split != cayley(add(left,right),1) and
            mul(split,transpose(split)) == identity(3), 'split')
    return cases+1


def order():
    i = identity(3)
    a, b = i[1::-1]+[i[2]], [i[0],i[2],i[1]]
    r, s = cayley(ring([1,0,0]),2), cayley(ring([0,1,0]),2)
    for j,(u,v) in enumerate(((a,b),(r,s))):
        loop = mul(mul(u,v),mul(transpose(u),transpose(v)))
        require(mul(u,v) != mul(v,u) and loop != i, 'order')
        require(mul(loop,mul(loop,loop)) == i, 'loop order')
        require(mul(u,transpose(u)) == i, 'inverse')
        if j:
            require(mul(r,s) == [[0,0,1],[-1,0,0],[0,-1,0]], 'rotation')
            require(loop == [[0,1,0],[0,0,-1],[-1,0,0]], 'commutator')
    p = ring([1]*5)
    z = mul(mul(p,p),p)
    require(mul(p,z) == mul(z,p) and mul(p,p) != z, 'tied')
    return 3


def ceildiv(n, d):
    return (n+d-1)//d


def floor_row(height, batch, width, rounds, k):
    groups = ceildiv(batch,width)
    laps, tail = divmod(rounds,height+1)
    hits = k*laps + min(k,tail)
    cold = rounds-hits
    nexts = rounds-1-(rounds-1)//(height+1)
    nodes = (1<<k)-1
    mux = groups*sum((laps+int(j<tail))*((1<<j)-1) for j in range(k))
    loads = groups + nodes + batch*cold
    fixed = nodes + groups*(3*rounds+nexts)
    shared = groups*(10*rounds+nexts)
    addr = batch*cold
    # x vector operations move to scalar slots, expanded by width.
    x = max(0,min(shared,(12*(fixed+shared)-6*addr)//(12+6*width)))
    def row(moved):
        ops = (loads,addr+width*moved,fixed+shared-moved,groups,mux)
        cuts = tuple(ceildiv(n,d) for n,d in zip(ops,(2,12,6,2,1)))
        return max(cuts), moved, ops, cuts
    return row(x)


def event_row(h,b,v,r,k):
    # Independent round ledger and first feasible integer issue horizon.
    g = len(range(0,b,v))
    memory, scalar, vector, movable, selects, depth = g,0,0,0,0,0
    for level in range(k):
        memory += 2**level
        vector += 2**level
    for time in range(r):
        if depth < k:
            selects += g*(2**depth-1)
        else:
            memory += b
            scalar += b
        movable += g*10
        vector += g*3
        if time+1 < r and depth < h:
            vector += g
            movable += g
        depth = depth+1 if depth<h else 0
    t = max(selects, (memory+1)//2, (g+1)//2)
    while 12*t < scalar or 6*t < vector or (12*t-scalar)//v+6*t-vector < movable:
        t += 1
    return t, memory, scalar, vector+movable, g, selects


def optimum(rows):
    return min(range(len(rows)), key=lambda k:(rows[k][0],k))


def schedule():
    cases = 0
    for h,b,v,r in list(product(range(5), (1,7,16), (1,3,8), (1,4,13)))+[(10,256,8,16)]:
        rows = []
        oracle = []
        for k in range(h+2):
            row = floor_row(h,b,v,r,k)
            t,x,(l,a,z,s,f),cuts = row
            ref = event_row(h,b,v,r,k)
            require((l,a-v*x,z+x,s,f) == ref[1:], 'ledger')
            require(t == ref[0] and max(cuts) == t, 'roof')
            rows.append(row)
            oracle.append(t)
            cases += 1
        require(optimum(rows) == oracle.index(min(oracle)), 'threshold')
    require(optimum(rows) == 4, 'anchor')
    require(rows[4] == (1048,1308,(2095,12512,6259,32,704),
                        (1048,1043,1044,16,704)), 'profile')
    require(13*16*256-854*60 == 2008, 'capacity')
    return cases


def partial():
    floors = []
    for m in range(65):
        memory = 2111-8*m
        mux = 704+15*m
        pooled = 62712-8*m
        bound = max((memory+1)//2,mux,(pooled+59)//60)
        # Independently optimize the integer lane allocation for this mixed policy.
        base, stores, flow = 32+15+8*256, 32, 2*32*(1+3+7)
        v = (3+10)*16*32 + 2*14*32 + 31
        a = (256*8)-m*8
        best = min(max((base+16-8*m+1)//2,flow+15*m,(stores+1)//2,
                       (a+8*j+11)//12,(v-j+5)//6) for j in range(174*32+1))
        require(best == bound, 'mixed floor')
        floors.append(bound)
    require(min(floors) == 1043 and
            [i for i,n in enumerate(floors) if n == 1043] == list(range(17,23)),
            'mixed threshold')
    return len(floors)


def ridge(h,y,lam):
    ht = transpose(h)
    gram = add(mul(ht,h),identity(len(ht)),lam)
    return solve(gram,mul(ht,y))


def memory():
    cases = 0
    for a,b in product(range(-2,3), repeat=2):
        h = [[a,b],[1,2],[b,a]]
        y = [[1,0],[0,1],[1,0]]
        ht = transpose(h)
        for lam in (Q(1,3), 10):
            w = ridge(h,y,lam)
            residual = add(y,mul(h,w),-1)
            require(mul(ht,residual) == [[lam*z for z in r] for r in w], 'normal')
            dual = solve(add(mul(h,ht),identity(3),lam),y)
            require(w == mul(ht,dual), 'dual')
            hat = mul(h,ridge(h,identity(3),lam))
            require(hat == transpose(hat) and mul(hat,hat) != hat, 'shrinkage')
            cases += 1
    require(ridge([[1],[2]],[[1],[1]],10) == [[Q(1,5)]], 'prototype')
    return cases


def symmetry():
    def shift(x):
        return x[-1:]+x[:-1]

    def conv(x):
        return [2*x[i]-x[i-1] for i in range(len(x))]

    def features(x):
        return [max(0,dot(x,w)) for w in ([1,0,-1],[2,1,0])]

    cases = 0
    for v in product(range(-2,3), repeat=3):
        x = list(v)
        require(conv(shift(x)) == shift(conv(x)), 'equivariance')
        require(sum(conv(shift(x))) == sum(conv(x)), 'pool')
        cases += 1
    e = [1,0,0]
    u, v = features(e), features(shift(e))
    require(dot(u,u) != dot(v,v) and sum(u) != sum(v), 'feature defect')
    w = mul(transpose([u]), [[Q(1,dot(u,u)+10)]])
    require(mul([u,v],w) == [[Q(1,3)],[Q(2,15)]], 'readout defect')
    return cases


GROUPS = (graph,dynamics,cycles,order,schedule,partial,memory,symmetry)


def evaluate(jobs):
    def check(fn):
        try:
            return fn.__name__, fn()
        except Mismatch as exc:
            return fn.__name__, str(exc)
    if jobs == 1:
        return dict(map(check,GROUPS))
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        return dict(pool.map(check,GROUPS))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(allow_abbrev=False)
    parser.add_argument('--jobs', choices=list('1234'), default='1')
    result = evaluate(int(parser.parse_args().jobs))
    failures = {k:v for k,v in result.items() if type(v) is not int or v <= 0}
    if failures:
        print(json.dumps(failures,sort_keys=True))
        sys.exit(1)
    print(json.dumps(dict(groups=result,total=sum(result.values())),sort_keys=True))
