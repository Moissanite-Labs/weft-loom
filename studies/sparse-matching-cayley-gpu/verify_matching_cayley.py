"""Finite exact certificates for sparse orthogonal transport."""
import argparse
from collections import Counter
from fractions import Fraction as F
from itertools import combinations, permutations
import json
from math import gcd, isqrt


class Rejected(Exception):
    pass


counts = Counter()
DIMENSIONS = tuple(range(2, 17))


def check(name, ok):
    if not ok:
        raise Rejected(name)
    counts[name] += 1


def canonical(d, shifts):
    return sorted({min(s % d, -s % d) for s in shifts if s % d})


def color(d, s):
    g = gcd(d, s)
    m = d//g
    k = 1 if m == 2 else 2 + m % 2
    batches = [[] for _ in range(k)]
    for r in range(g):
        for i in range(1 if m == 2 else m):
            c = 2 if m % 2 and i == m-1 else i % 2
            batches[c].append(((r+i*s) % d, (r+(i+1)*s) % d))
    return batches


def plane(u,v):
    return (min(u,v),max(u,v))


def bracket(e,f):
    """Commutator of two matrix units minus their transposes, sparse output."""
    a,b = e
    c,d = f
    out = Counter()
    for i,j,x in ((a,b,1),(b,a,-1)):
        for k,l,y in ((c,d,1),(d,c,-1)):
            if j == k:
                out[i,l] += x*y
            if i == l:
                out[k,j] -= x*y
    return {p:x for p,x in out.items() if x}


def closure(d,edges):
    # Bracketing by the original generators suffices by Jacobi.
    known = set(edges)
    stack = sorted(edges)
    near = [set() for _ in range(d)]
    for e in edges:
        for i in e:
            near[i].add(e)
    while stack:
        a,b = stack.pop()
        for f in near[a] | near[b]:
            if (a,b) == f:
                continue
            target = plane(*(set((a,b)) ^ set(f)))
            if target in known:
                continue
            result = bracket((a,b),f)
            i,j = target
            check("unit_bracket", set(result)=={(i,j),(j,i)} and
                  result[i,j]==-result[j,i] and abs(result[i,j])==1)
            known.add(target)
            stack.append(target)
    return known


def components(d,edges):
    parts = [{i} for i in range(d)]
    for a,b in edges:
        part = parts[a] | parts[b]
        for i in part:
            parts[i] = part
    return {frozenset(p) for p in parts}


def pooled(p,q):
    z = Counter()
    for e in p:
        for f in q:
            z.update(bracket(e,f))
    return {ij:t for ij,t in z.items() if t}


def graphs():
    before = counts.copy()
    dimensions = []
    check("canonical", canonical(12,[0,1,-1,13,6,8,12])==[1,4,6])
    check("bracket_sign",bracket((0,1),(1,2))=={(0,2):1,(2,0):-1})
    check("square_cancellation",not pooled([(0,1),(2,3)],[(1,2),(3,0)]))
    # [F01 + F23, F12] = F02 - F13.
    check("pooled_sign",pooled([(0,1),(2,3)],[(1,2)])==
          {(0,2):1,(2,0):-1,(1,3):-1,(3,1):1})
    for d in range(2,17):
        dimensions.append(d)
        shifts = list(range(1,d//2+1))
        for s in shifts:
            m = d//gcd(d,s)
            batches = color(d,s)
            check("pass_count",len(batches)==(1 if m==2 else 3 if m&1 else 2))
            for p in batches:
                check("matching",len(set(sum(p,())))==2*len(p) and bool(p))
            if m >= 3:
                e,f = batches[0][0],batches[1][0]
                check("adjacent",e[1]==f[0])
                check("holonomy",bracket(e,f).get((e[0],f[1]))==1)
                start = [F(i==e[0]) for i in range(d)]
                loop = [(*e,F(1)),(*f,F(1)),(*e,F(-1)),(*f,F(-1))]
                check("finite_loop",apply(start,loop)!=start)
                check("pooled_exception",bool(pooled(*batches[:2]))==(m!=4))
        for mask in range(1<<len(shifts)):
            ss = [s for s in shifts if mask & (1<<(s-1))]
            check("aliases",canonical(d,ss+[-s for s in ss]+[0,d])==ss)
            actual = [plane(*e) for s in ss for p in color(d,s) for e in p]
            reference = {(i,j) for i,j in combinations(range(d),2)
                         if j-i in ss or d-j+i in ss}
            check("partition",len(actual)==len(reference) and set(actual)==reference)
            g = gcd(d,*ss)
            parts = components(d,reference)
            check("cosets",parts=={frozenset(range(i,d,g)) for i in range(g)})
            span = closure(d,reference)
            check("closure",span=={pair for part in parts for pair in combinations(sorted(part),2)})
            check("dimension",len(span)==g*(d//g)*(d//g-1)//2)
    check("graph_coverage",tuple(dimensions)==DIMENSIONS and counts-before==dict(
        canonical=1,bracket_sign=1,square_cancellation=1,pooled_sign=1,
        pass_count=64,matching=155,adjacent=56,holonomy=56,finite_loop=56,
        pooled_exception=56,aliases=764,partition=764,cosets=764,closure=764,
        dimension=764,unit_bracket=31697))


def coeff(a):
    return (1-a*a)/(1+a*a), 2*a/(1+a*a)


def rotate(p,q,a):
    c,s = coeff(a)
    return c*p-s*q, s*p+c*q


def pull(p,q,a,r,t):
    # p and q are output coordinates
    c,s = coeff(a)
    return c*r+s*t, c*t-s*r, 2*(t*p-r*q)/(1+a*a)


def tangent(p,q,a,dp,dq,da):
    # Quotient rule on the original two numerators.
    h = 1+a*a
    dh = 2*a*da
    u,v = rotate(p,q,a)
    du = ((1-a*a)*dp-dh*p-2*da*q-2*a*dq-u*dh)/h
    dv = (2*da*p+2*a*dp+(1-a*a)*dq-dh*q-v*dh)/h
    return du,dv


def dot(x,y):
    return sum(i*j for i,j in zip(x,y))


def determinant(rows):
    a = [list(row) for row in rows]
    value = F(1)
    for i in range(len(a)):
        k = next((j for j in range(i,len(a)) if a[j][i]),None)
        if k is None:
            return F(0)
        if k!=i:
            a[i],a[k] = a[k],a[i]
            value = -value
        value *= a[i][i]
        for j in range(i+1,len(a)):
            ratio = a[j][i]/a[i][i]
            for col in range(i,len(a)):
                a[j][col] -= ratio*a[i][col]
    return value


def apply(x, ops):
    z = list(x)
    for u,v,a in ops:
        z[u],z[v] = rotate(z[u],z[v],a)
    return z


def algebra():
    before = counts.copy()
    check("turn",rotate(F(1),F(0),F(1))==(0,1))
    check("zero",rotate(F(2),F(3),F(0))==(2,3))
    xo,yo = rotate(F(1),F(0),F(1))
    wrong = -(F(0)+yo)/2
    check("midpoint_counterexample",pull(xo,yo,F(1),F(1),F(0))[2]==-1
          and wrong==F(-1,2))
    parameters = sorted({F(i,j) for i in range(-8,9) for j in range(1,8)})
    check("rational_coverage",len(parameters)==79)
    for a in parameters:
        c,s = coeff(a)
        check("unit",c*c+s*s==1)
        check("orientation",determinant([[c,-s],[s,c]])==1)
        p,q,r,t = F(2,3),F(-3,5),F(4,7),F(5,9)
        u,v = rotate(p,q,a)
        check("mid_u",u+a*v==p-a*q)
        check("mid_v",v-a*u==q+a*p)
        check("pair_inverse",rotate(u,v,-a)==(p,q))
        gp,gq,ga = pull(u,v,a,r,t)
        for i,tag in enumerate(["grad_u","grad_v","grad_a"]):
            du,dv = tangent(p,q,a,*(F(i==j) for j in range(3)))
            check(tag,(gp,gq,ga)[i]==r*du+t*dv)
    for d in DIMENSIONS:
        ops = [(i,j,F((7*i+3*j+5*s)%13-6,2+(i+j)%5))
               for s in range(1,d//2+1) for batch in color(d,s) for i,j in batch]
        cols = [apply([F(i==j) for j in range(d)],ops) for i in range(d)]
        for i in range(d):
            for j in range(i+1):
                check("orthogonal",dot(cols[i],cols[j])==int(i==j))
        check("determinant",determinant(cols)==1)
        x = [F(2*i-1,3+i) for i in range(d)]
        dx = [F(3*i+1,5) for i in range(d)]
        z,dz = x[:],dx[:]
        da = [F(k-2,7+k) for k in range(len(ops))]
        for k,(i,j,a) in enumerate(ops):
            dz[i],dz[j] = tangent(z[i],z[j],a,dz[i],dz[j],da[k])
            z[i],z[j] = rotate(z[i],z[j],a)
        check("length",dot(x,x)==dot(z,z))
        grad = [F(i+1,7) for i in range(d)]
        target = dot(grad,dz)
        work = F(0)
        for k in reversed(range(len(ops))):
            i,j,a = ops[k]
            grad[i],grad[j],ga = pull(z[i],z[j],a,grad[i],grad[j])
            work += ga*da[k]
            z[i],z[j] = rotate(z[i],z[j],-a)
        check("reverse",x==z)
        check("vjp",dot(grad,dx)+work==target)
    check("algebra_coverage",counts-before==dict(
        turn=1,zero=1,midpoint_counterexample=1,rational_coverage=1,
        unit=79,orientation=79,mid_u=79,mid_v=79,pair_inverse=79,
        grad_u=79,grad_v=79,grad_a=79,orthogonal=815,determinant=15,
        length=15,reverse=15,vjp=15))


def sign(p):
    return (-1)**sum(i>j for i,j in combinations(p,2))


def compose(p,q):
    return tuple(p[i] for i in q)


def partitions(xs):
    if not xs:
        yield frozenset()
        return
    i = min(xs)
    for j in xs-{i}:
        for tail in partitions(xs-{i,j}):
            yield tail | {frozenset((i,j))}


def representations():
    before = counts.copy()
    groups = []
    check("polyhedral",60%24!=0)
    for n in [5,6]:
        groups.append(n)
        group = [p for p in permutations(range(n)) if n==5 or sign(p)==1]
        order = len(group)
        check("order",order==(120 if n==5 else 360))
        inv = {p:tuple(p.index(i) for i in range(n)) for p in group}
        signs = {p:sign(p) for p in group}
        matrices = {p:tuple(signs[p]*(i+1) for i in p) for p in group}
        check("injective",len(set(matrices.values()))==order)
        left = set(group)
        sizes = []
        while left:
            p = min(left)
            cl = {compose(compose(q,p),inv[q]) for q in group}
            sizes.append(len(cl))
            left -= cl
        check("class_sizes",sorted(sizes)==([1,10,15,20,20,24,30] if n==5
                                             else [1,40,40,45,72,72,90]))
        possible = {1}
        for k in sizes[1:]:
            possible |= {i+k for i in possible}
        check("normal_bounds",{i for i in possible if order%i==0}==
              ({1,40,60,120} if n==5 else {1,360}))
        pairs = list(partitions(set(range(n)))) if n==6 else []
        chars = []
        for p in group:
            sg = signs[p]
            mat = matrices[p]
            check("signed_basis",sorted(map(abs,mat))==list(range(1,n+1)))
            check("special",(-1)**sum(i<0 for i in mat)*signs[p]==1)
            check("inverse_perm",compose(p,inv[p])==tuple(range(n)))
            for q in group:
                # Signed permutation product, represented by scalar and index tuple.
                pq = compose(p,q)
                product = tuple(mat[abs(i)-1]*(1 if i>0 else -1) for i in matrices[q])
                check("homomorphism",pq in matrices and product==matrices[pq])
            v = sum(i==j for i,j in enumerate(p))-1
            w = sum(p[j]==i for i,j in enumerate(p))-1
            sym = (v*v+w)//2-1-v
            alt = (v*v-w)//2
            if n==5:
                row = [1,sg,v,sg*v,sym,sg*sym,alt]
            else:
                fixed = sum(all(frozenset(p[i] for i in edge) in partition
                                for edge in partition) for partition in pairs)
                row = [1,v,sym,alt,fixed-1-sym]
            chars.append(row)
        columns = list(zip(*chars))
        for i,x in enumerate(columns):
            for j,y in enumerate(columns):
                check("character_gram",dot(x,y)==order*int(i==j))
        degrees = chars[0]
        check("degrees",degrees==([1,1,4,4,5,5,6] if n==5 else [1,5,9,10,5]))
        rem = order-dot(degrees,degrees)
        if n==6:
            missing = [(a,b) for a in range(1,isqrt(rem)+1)
                       for b in range(a,isqrt(rem)+1) if a*a+b*b==rem]
            check("remaining",missing==[(8,8)])
            degrees += list(missing[0])
        check("complete",len(degrees)==len(sizes) and dot(degrees,degrees)==order)
        block_cap = n - 2
        first = min(i for i in degrees if i > 1)
        check("obstruction", first == block_cap + 1)
        if n==6:
            # Coordinates in the basis e_i - e_5 of the rational standard module.
            for p in group:
                cols = [[int(p[i]==j)-int(p[5]==j) for j in range(5)] for i in range(5)]
                check("standard_gram",all(dot(x,y)+sum(x)*sum(y)==1+int(i==j)
                      for i,x in enumerate(cols) for j,y in enumerate(cols)))
                check("standard_det",determinant(cols)==1)
    check("representation_coverage",groups==[5,6] and counts-before==dict(
        polyhedral=1,order=2,injective=2,class_sizes=2,normal_bounds=2,
        signed_basis=480,special=480,inverse_perm=480,homomorphism=144000,
        character_gram=74,degrees=2,remaining=1,complete=2,obstruction=2,
        standard_gram=360,standard_det=360))


if __name__=="__main__":
    argparse.ArgumentParser(allow_abbrev=False).parse_args()
    graphs()
    algebra()
    representations()
    if sum(counts.values())!=183728:
        raise Rejected("check_total")
    print(json.dumps(dict(checks=sum(counts.values()),by_tag=counts),sort_keys=True))
