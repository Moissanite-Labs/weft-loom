"""Independent rational witnesses and polynomial certificates. No numerical back end."""
from fractions import Fraction as Q
from math import comb, lcm
from itertools import product
import sys


class Failure(Exception):
    pass


def need(ok, name):
    if not ok:
        raise Failure(name)


R = Q(19161, 20000)
BMAX = Q(3, 5)
DAMP = Q(3, 20)
LIP = Q((1-BMAX**2)*(1-DAMP*R**2),(1+DAMP*R**2-R*BMAX)**2)


class Poly(dict):
    """Small polynomials in three variables with exact coefficients."""
    @staticmethod
    def lift(other):
        return other if isinstance(other, Poly) else Poly({(0, 0, 0): other})

    def __add__(self, other):
        result = Poly(self)
        for ijk, v in self.lift(other).items():
            result[ijk] = result.get(ijk, 0) + v
        return result

    __radd__ = __add__

    def __neg__(self):
        return Poly({k: -v for k, v in self.items()})

    def __sub__(self, other):
        return self + (-other)

    def __rsub__(self, other):
        return (-self) + other

    def __mul__(self, other):
        result = Poly()
        for p, a in self.items():
            for q, b in self.lift(other).items():
                idx = tuple(i+j for i, j in zip(p, q))
                result[idx] = result.get(idx, 0) + a*b
        return result

    __rmul__ = __mul__

    def __pow__(self, k):
        need(type(k) is int and k >= 0, 'poly.power')
        result = self.lift(1)
        for _ in range(k):
            result = result*self
        return result

    def at(self, point):
        return sum(a*point[0]**i*point[1]**j*point[2]**k
                   for (i,j,k), a in self.items())


def index_box(deg):
    return product(*(range(n+1) for n in deg))


def bernstein(p):
    # Transform to a tensor Bernstein basis, scaled by ONE positive integer.
    deg = tuple(max(idx[d] for idx in p) for d in range(3))
    den = lcm(*(c.denominator for c in p.values()))
    table = {k: int(v*den) for k, v in p.items()}
    for d, n in enumerate(deg):
        scale = lcm(*(comb(n,i) for i in range(n+1)))
        den *= scale
        new = {}
        for idx, value in table.items():
            i = idx[d]
            for j in range(i,n+1):
                key = idx[:d]+(j,)+idx[d+1:]
                new[key] = new.get(key,0) + value*comb(j,i)*(scale//comb(n,i))
        table = new
    table = {k: table.get(k,0) for k in index_box(deg)}
    for corner in product((0,1), repeat=3):
        need(table[tuple(i*j for i,j in zip(corner,deg))] == den*p.at(corner),
             'poly.corner')
    need(sum(table.values()) == den*sum(Q(c,(i+1)*(j+1)*(k+1))
         for (i,j,k),c in p.items())*len(table), 'poly.integral')
    return table, deg


def jacobian_squared(r,bb,w):
    ell = 1+DAMP*r*r
    m = 2-ell
    E = ell**2+2*r*ell*w+r*r*bb
    T = (m*m*((1+bb)**2-4*w*w) + ell**2*((1-bb)**2+4*w*w)
         +4*ell*r*w*(1+bb)+4*r*r*bb)
    U = m*(1-bb)*(ell*(1+bb)+2*r*w)
    return E,T,U


def spectral_cover():
    x,y,z = (Poly({k:1}) for k in ((1,0,0),(0,1,0),(0,0,1)))
    r,b = R*x, BMAX*y
    E,T,U = jacobian_squared(r,b*b,b*(2*z-1))
    trace_slack = 2*LIP**2*E**2-T
    det_slack = LIP**4*E**4-LIP**2*T*E**2+U**2
    first, n = bernstein(trace_slack)
    second, m = bernstein(det_slack)
    need(n == (8,4,2) and m == (16,8,4), 'ball.degrees')
    need(min(first.values()) > 0, 'ball.trace')
    need(min(second.values()) == 0 and
         [k for k,c in second.items() if not c] == [(16,8,0)], 'ball.bernstein')
    normal = (1+DAMP*r*r)*(1+b*b)+2*r*b*(2*z-1)
    counts=0
    for direction in (-1,1):
        table,deg=bernstein(LIP*E+direction*normal)
        need(deg==(4,2,1) and min(table.values())>0, 'ball.normal')
        counts+=len(table)
    return len(first),len(second),counts


# Braid 1. Multipliers are rational points after analytic parameterization.
def cmul(a,b):
    x,y = a
    u,v = b
    return x*u-y*v, x*v+y*u


def norm2(x):
    return sum(t*t for t in x)


def dot(x,y):
    return sum(a*b for a,b in zip(x,y))


def scale(a,x):
    return tuple(a*b for b in x)


def add(x,y):
    return tuple(a+b for a,b in zip(x,y))


def boost(x,z):
    u,v = x
    t = Q(1-z*z,1+z*z)
    s = Q(2*z,1+z*z)
    g = 1+u*t
    mass = Q(g*(1+z*z),2)
    return (Q(u+t,g),Q(s*v,g)),mass


def axial(k,n,z,diagonal):
    clipped = min(Q(999999,1000000),max(-Q(999999,1000000),Q(k,n)))
    return k if diagonal else n*boost((clipped,Q(0)),z)[0][0]


def renorm_second(a,b,n):
    return Q(a+b*n,1+Q(a*b,n))


def homogeneous(z):
    a=Q(1,2)*(1+z*z)
    b=Q(1,2)*(1-z*z)
    return ((a,0,b),(0,z,0),(b,0,a))


def position_checks():
    j,k=(Poly({idx:1}) for idx in ((1,0,0),(0,1,0)))
    lhs=matmul(homogeneous(j),homogeneous(k))
    rhs=homogeneous(j*k)
    need(all(iszero(Poly.lift(a-b)) for u,v in zip(lhs,rhs) for a,b in zip(u,v)),
         'board.symbolic')
    rot = Q(3,5),Q(4,5)
    inv = rot[0],-rot[1]
    need(cmul(rot,inv)==(1,0), 'phase.inverse')
    gain = Q(2,3)
    g = scale(gain,rot)
    need(cmul(g,scale(Q(1,gain),inv))==(1,0), 'loxo.signed')
    need(cmul(g,scale(gain,inv))==(Q(4,9),0), 'loxo.reversal')
    need(cmul(g,g)==scale(gain**2,cmul(rot,rot)), 'loxo.monotone')
    a,b = (1,0,2,3,4),(0,2,1,3,4)
    need((b[a[0]],a[b[0]])==(2,1), 'graph.order')
    z,w = Q(1,2),Q(1,3)
    for x in [(Q(0),Q(1)),rot,(-rot[0],rot[1])]:
        y,m = boost(x,z)
        h,l = boost(y,w)
        need(norm2(y)==1 and y[1]*(1+x[0])==z*x[1]*(1+y[0]), 'board.chart')
        need(h==boost(x,z*w)[0] and boost(boost(x,w)[0],z)[0]==h, 'board.path')
        need(m*l==boost(x,z*w)[1], 'board.mass')
        need(boost(y,Q(1,z))==(x,Q(1,m)), 'board.inverse')
    x = Q(0),Q(1)
    need(boost(boost(x,z)[0],z)[0]!=(x) and boost(x,z*z)[0]!=boost(x,z)[0],
         'board.loop')
    need(boost(rot,z)[1]-boost((-rot[0],rot[1]),z)[1]==Q(9,20)
         and boost(rot,Q(1))[1]==1, 'board.gate')
    eps = Q(1,10**12)
    k,n = Q(1-eps,2),Q(1+eps,2)
    need(n*n-k*k==eps and axial(k,n,Q(1),True)==k and
         k-axial(k,n,Q(1),False)==Q(999998000001,2*10**18), 'board.diagonal')
    # Zero initial key, dimensionless units of sqrt(eps). Monotone in n.
    t,u = Q(3,5),Q(15,17)
    need((t,u)==tuple(boost(x,z**i)[0][0] for i in (1,2)), 'board.grid')
    for a,b,lo,hi,left,right in [(t,u,1166,1167,1120,1122),(u,t,1333,1334,1203,1205)]:
        lower,upper=Q(lo,1000),Q(hi,1000)
        need(lower**2<1+a*a<upper**2, 'board.bracket')
        need(Q(left,1000)<renorm_second(a,b,lower)<renorm_second(a,b,upper)<Q(right,1000),
             'board.noncommute')
    need(Q(t+u,1+t*u)==Q(63,65)==boost(x,z**3)[0][0], 'board.direct')


def matmul(a,b):
    return tuple(tuple(dot(row,col) for col in zip(*b)) for row in a)


def matadd(a,b):
    return tuple(add(x,y) for x,y in zip(a,b))


def times(c,a):
    return tuple(scale(c,row) for row in a)


def det(m):
    return m[0][0]*m[1][1]-m[1][0]*m[0][1]


I = ((1,0),(0,1))
X = ((0,1),(1,0))
Z = ((1,0),(0,-1))


def spectral_pair(hi,lo):
    # Rational orthonormal basis with first vector (35,12)/37.
    proj = times(Q(1,1369),((1225,420),(420,144)))
    return matadd(times(lo,I),times(hi-lo,proj))


def hermitian_checks():
    # A <= B, but exp(A) is not <= exp(B). Logs are in units of log(2).
    diff = matadd(spectral_pair(4,1),((-3,0),(0,0)))
    exp_diff = matadd(spectral_pair(16,2),((-8,0),(0,-1)))
    need(diff[0][0]>0 and det(diff)==Q(73,1369), 'head.logorder')
    need(det(exp_diff)==Q(-3160,1369), 'head.exporder')
    # Whitening a fixed effect after an increase of the other weight.
    w = ((Q(1,2),0),(0,Q(1,8)))
    s = times(Q(1,4),((3,-1),(-1,3)))
    total = times(Q(1,2),((5,3),(3,5)))
    need(matmul(matmul(s,total),s)==I, 'head.whiten')
    need(det(matadd(w,times(-1,matmul(matmul(s,w),s))))<0, 'head.redistribute')
    # Three PD weights summing to 4I. Two normalized effects always commute.
    a = matadd(I,times(Q(1,2),X))
    b = matadd(I,times(Q(1,2),Z))
    c = matadd(times(4,I),times(-1,matadd(a,b)))
    need(all(t[0][0]>0 and det(t)>0 for t in (a,b,c)) and
         times(Q(1,4),matadd(matadd(a,b),c))==I, 'head.partition')
    need(matadd(matmul(a,b),times(-1,matmul(b,a)))==
         ((0,Q(-1,2)),(Q(1,2),0)), 'head.commutator')
    # Equal diagonal masses and a complex off-diagonal, then proportional copies.
    p = Q(1,4),Q(-1,3)
    need(norm2(p)==Q(25,144) and cmul(p,scale(2,p))==cmul(scale(2,p),p),
         'head.parallel')
    # Pauli vector of W for complex coupling c and unequal diagonal scales.
    axis=(p[0],-p[1],Q(0))
    need(cross(axis,scale(2,axis))==(0,0,0) and
         cross(axis,(p[0],p[1],Q(0)))==(0,0,Q(-1,6)), 'head.pauli')
    # A tiny determinant and a near-rank-one condition are distinct.
    gap=Q(1,10**12)
    ill=((1,1-gap),(1-gap,1))
    need(det(ill)==gap*(2-gap) and Q(2-gap,gap)==2*10**12-1,'head.gap')
    lam,r = Q(5),Q(4)
    need(Q(lam+r,lam-r)==9 and lam*lam-r*r==9, 'head.condition')
    tiny = Q(1,10**24)
    need(0<det(times(tiny,I))<Q(1,10**40) and (Q(tiny,tiny))==1, 'head.floor')
    # S = adj(T + sqrt(det T) I) / sqrt(det T * (tr T + 2 sqrt(det T))).
    amp = Q(8,9)
    for x,y in product((-1,1),repeat=2):
        w1=matadd(I,times(x*amp,X))
        w2=matadd(I,times(y*amp,Z))
        t=matadd(w1,w2)
        root=Q(14,9)
        need(det(t)==root**2 and det(w1)==det(w2)>0, 'head.xorspd')
        adj=matadd(times(4+root,I),times(-1,t))
        d=det(t)*(4+2*root)
        def effect(v):
            return times(Q(1,d),matmul(matmul(adj,v),adj))
        e1,e2=effect(w1),effect(w2)
        need(matadd(e1,e2)==I and matmul(e1,e2)==matmul(e2,e1), 'head.two')
        need(x*e1[0][1]+y*e2[0][1]==(0 if x==y else Q(4,7)), 'head.xor')


# Braid 2. Arithmetic capacity model, not an occupancy or timing oracle.
SAFE, OPT, L2, VRAM = 99840,101376,32*2**20,8*2**30


def up(x,g):
    return (x+g-1)//g


def align(x):
    return 16*up(x,16)


def arena(*items):
    return sum(align(x) for x in items)


def layout(n,d,f,h,bits,*,channels=4,squeeze=16,readout=16,macro=0,sphere=0,gate=1):
    need(all(type(i) is int and i>0 for i in (n,d,f,h,channels,readout))
         and d%h==0 and bits in (4,8), 'layout.input')
    need(all(type(i) is int and i>=0 for i in (squeeze,macro,sphere,gate))
         and sphere<=1 and gate<=1, 'layout.options')
    p = align(d)
    active = 4 if h>=8 and h%4==0 else h
    a = active*(d//h)
    o = 2*(align(a)+8)
    u = 2*n*(p+8)
    # Keep all optional auxiliaries pinned, with one packed 64-wide MAC stage.
    stage = arena(8*bits,2,64,2)
    base = arena(4*n*d,2*n*d*sphere,4*macro*d,u,4*channels)+stage
    phases = dict(
        spatial=align(2*n*p)+max(align(u),arena(6*n*a,8*n*active*gate,
                    n*o if h>active else 0),align(16*d+4*squeeze)),
        ff=align(2*n*(align(f)+8)),
        stem=align(n*channels),
        readout=align(12*d+4*readout),
        coarse=arena(2*macro*p,6*macro*a,macro*o))
    return base,phases,base+max(phases.values())


def group_matrix(rows,cols,bits):
    # Byte-tight rows. Payload and row-group FP16 scales are separate arrays.
    return align(rows*up(cols*bits,8)),align(2*rows*up(cols,64))


def storage(n,d,f,h,bits):
    need(all(type(i) is int and i>0 for i in (n,d,f,h,bits)) and
         d%h==0 and bits in (4,8),'bytes.shape')
    weights = [(4,d,d),(2,f,d),(1,d,f)]
    w,s = (sum(m*group_matrix(a,b,bits)[i] for m,a,b in weights) for i in (0,1))
    act = sum(group_matrix(n,d,8))
    kv = 2*h*sum(group_matrix(n,d//h,8))
    return w,s,act,kv


def plan(n,d,f,h,k,bits):
    need(type(k) is int and k>0, 'plan.loops')
    peak = layout(n,d,f,h,bits)[2]
    data,metadata,a,j = storage(n,d,f,h,bits)
    w = data+metadata
    x = 2*k*(a+j)
    live = w+2*a+k*j
    untied = live+(k-1)*w
    gain = Q(k*w+x,w+x)
    return dict(peak=peak,w=w,scales=metadata,act=a,kv=j,x=x,live=live,untied=untied,
                gain=gain,safe=peak<=SAFE,cta=peak<=OPT,hot=live<=L2,fit=live<=VRAM,
                twice=(k-2)*w>x,full=peak+w+k*j<=OPT)


def cut_bound(bytes_per_pair,capacity,latency):
    # Directed all-to-all with equal shortest-path splitting, fixed traffic class.
    return (Q(Q(1551,2)*bytes_per_pair,capacity),
            Q(431*bytes_per_pair,3*capacity),6*latency)


def capacity_checks():
    need(align(0)==0 and arena(1,15,17)==64, 'arena.padding')
    need(group_matrix(7,65,4)==(240,32) and group_matrix(32,65,4)==(1056,128), 'pack.tail')
    need(layout(64,96,464,8,4)[1]['spatial']==39936, 'arena.heads')
    base,phases,peak = layout(19,72,31,6,8,channels=7,squeeze=17,readout=5,macro=9,sphere=1)
    need((base,peak)==(14336,26496) and tuple(phases.values())==
         (12160,1520,144,896,6912), 'arena.extended')
    need(layout(1,16,16,1,4,channels=256,squeeze=192,readout=900,macro=16,sphere=1)[2]
         ==6112, 'arena.readout')
    for bits in (4,8):
        ps=[plan(64,96,f,8,4,bits) for f in (464,465,480,481)]
        need([p['peak'] for p in ps]==[v+8*(bits-4) for v in
             (98448,100496,100496,102544)], 'arena.peak')
        need([p['safe'] for p in ps]==[True,False,False,False], 'arena.safe')
        need([p['cta'] for p in ps]==[True,True,True,False], 'arena.opt')
    rows = [plan(48,48,f,4,4,4) for f in (335,336,337)]
    need([p['peak']+p['w']+4*p['kv'] for p in rows]==[100336,100368,102048]
         and [p['full'] for p in rows]==[True,True,False], 'arena.strict')
    need([p['gain'] for p in rows]==[Q(5828,2915),2,Q(1300,649)]
         and [p['twice'] for p in rows]==[False,False,True], 'traffic.equal')
    need(storage(48,48,337,4,4)==(28912,2336,2400,5376), 'pack.metadata')
    for bits,n,g1,g2 in [(4,351,Q(104383,52159),Q(3265,1633)),
                          (8,682,Q(11261,5629),Q(202795,101419))]:
        pair=[plan(i,512,2048,8,4,bits) for i in (n,n+1)]
        need(all(p['hot'] and not p['cta'] for p in pair) and
             [p['gain'] for p in pair]==[g1,g2] and g1>2>g2, 'traffic.ratio')
    for bits,n,l1,l2 in [(4,2333,33550144,33560448),(8,1538,33544320,33554624)]:
        pair=[plan(i,1024,4096,16,4,bits) for i in (n,n+1)]
        need([p['live'] for p in pair]==[l1,l2] and pair[0]['hot'] and
             not pair[1]['hot'] and pair[1]['fit'], 'traffic.cache')
    for bits,n,l1,l2 in [(4,94927,8589860352,8589942784),(8,88572,8589867008,8589949440)]:
        pair=[plan(i,8192,32768,128,4,bits) for i in (n,n+1)]
        need([p['live'] for p in pair]==[l1,l2] and pair[0]['fit'] and
             not pair[1]['fit'] and pair[0]['untied']>VRAM, 'traffic.vram')
    for bits,n,k in [(4,1094,9),(8,1365,4)]:
        for offset in (0,1):
            p = plan(n+offset,1024,4096,16,k,bits)
            need(k_window(p)==(k+offset,k), 'traffic.window')
            need(k_window(p,Q(1)) is None, 'traffic.sm')
            need(p['hot'] and p['twice']==(offset==0), 'traffic.intersect')
    for bits,n,ratios in [(4,140,[Q(104375,52151),Q(417985,209089)]),
                          (8,272,[Q(1535,767),Q(811045,405541)])]:
        for offset,gain in enumerate(ratios):
            p=plan(n+offset,512,2048,8,4,bits)
            w,x=p['w'],p['x']
            traffic=4*w+x
            need(p['hot'] and Q(5*traffic,4*(w+x)+traffic)==gain and
                 (gain>2)==(offset==0) and k_window(p,Q(1,4))[0]==4+offset,
                 'traffic.price')
    need(cut_bound(128,32,100)==(3102,Q(1724,3),600), 'fabric.directed')
    need(max(cut_bound(128,32,600))==3600, 'fabric.critical')


def k_window(p,price=Q(0)):
    # Charge price per additional byte on the L2-to-SM link, relative to cold traffic.
    w,a,j=p['w'],p['act'],p['kv']
    slack=(1-price)*w-2*(1+price)*(a+j)
    if slack<=0:
        return None
    return 1+(2*w)//slack,(L2-w-2*a)//j


# Fail-closed policy for an independently authenticated, typed build transcript.
IDENTITIES = ('binary','plan','dataset','reference','toolchain','results','workload')
RESOURCE = ('registers','static','dynamic','stack','stores','loads')
QUALITY = ('examples','fp32_hits','matched_hits','latency_ns','resident_bytes')


def digest(value):
    return (type(value) is str and len(value)==64 and
            all(c in '0123456789abcdef' for c in value))


def qualify(trust,record):
    need(type(trust) is dict and set(trust)==set(IDENTITIES+('logs','examples','limit','evidence')),
         'gate.policy')
    need(type(record) is dict and set(record)==set(IDENTITIES+QUALITY+('kernels',)),
         'gate.fields')
    for key in IDENTITIES:
        need(digest(record[key]) and record[key]==trust[key], 'gate.'+key)
    need(type(trust['limit']) is int and trust['limit'] in (SAFE,OPT)
         and type(trust['examples']) is int and trust['examples']>0, 'gate.contract')
    logs=trust['logs']
    need(type(logs) is dict and logs and type(record['kernels']) is list and
         len(record['kernels'])==len(logs), 'gate.coverage')
    seen=set()
    for item in record['kernels']:
        need(type(item) is dict and set(item)==set(RESOURCE+('symbol','log')), 'gate.kernel')
        name=item['symbol']
        need(type(name) is str and name.strip() and name in logs and name not in seen,
             'gate.symbol')
        seen.add(name)
        need(digest(item['log']) and logs[name]==item['log'], 'gate.log')
        need(all(type(item[k]) is int and item[k]>=0 for k in RESOURCE), 'gate.resource')
        need(item['registers']>0 and item['static']+item['dynamic']<=trust['limit'],
             'gate.budget')
        need(item['stack']==item['stores']==item['loads']==0, 'gate.spill')
    need(all(type(record[k]) is int and record[k]>=0 for k in QUALITY), 'gate.quality')
    n=record['examples']
    need(n==trust['examples'] and record['latency_ns']>0 and
         0<record['resident_bytes']<=VRAM, 'gate.sample')
    for k in ('fp32_hits','matched_hits'):
        need(98*n<=100*record[k]<=100*n, 'gate.'+k)
    # Independent trusted extraction must agree, including the numeric fields.
    need(evidence(record)==trust['evidence'], 'gate.binding')
    return record['latency_ns'],record['resident_bytes'],-record['fp32_hits'],-record['matched_hits']


def evidence(row):
    return (tuple(row[name] for name in QUALITY),
            tuple(sorted((r['symbol'],*(r[k] for k in RESOURCE)) for r in row['kernels'])))


def pareto(points):
    return [i for i,p in enumerate(points) if not any(
        q!=p and all(a<=b for a,b in zip(q,p)) for q in points)]


def certified_frontier(pairs):
    # Fail the sweep if any candidate lacks evidence or changes the comparison.
    need(type(pairs) is list and pairs,'gate.empty')
    points=[qualify(t,r) for t,r in pairs]
    matched=('workload','dataset','reference','examples','limit')
    need(len({tuple(t[k] for k in matched) for t,r in pairs})==1, 'gate.cohort')
    return pareto(points)


def fixture():
    ids={name: str(j)*64 for j,name in enumerate(IDENTITIES,1)}
    logs={'base':'a'*64,'split1':'b'*64}
    trust=dict(ids,logs=logs,examples=100,limit=SAFE)
    row=dict(ids,examples=100,fp32_hits=98,matched_hits=100,latency_ns=101,
             resident_bytes=1024,kernels=[dict(symbol=k,log=v,registers=48,static=16,
             dynamic=99824,stack=0,stores=0,loads=0) for k,v in logs.items()])
    trust['evidence']=evidence(row)
    return trust,row


def policy_checks():
    trust,row=fixture()
    point=qualify(trust,row)
    need(point==(101,1024,-98,-100), 'gate.valid')
    need(pareto([point,(102,1024,-98,-100),(99,2048,-99,-100)])==[0,2], 'gate.pareto')
    slower=dict(row,latency_ns=102,binary='d'*64,results='e'*64)
    other=dict(trust,binary='d'*64,results='e'*64,evidence=evidence(slower))
    need(certified_frontier([(trust,row),(other,slower)])==[0], 'gate.rank')
    try:
        certified_frontier([(trust,row),(dict(other,workload='c'*64),
                                        dict(slower,workload='c'*64))])
    except Failure as error:
        need(str(error)=='gate.cohort','gate.wrongcohort')
    else:
        raise Failure('gate.unmatched')
    for key,bad in [('fp32_hits',97),('matched_hits',97)]:
        try:
            invalid=dict(row,**{key:bad})
            qualify(dict(trust,evidence=evidence(invalid)),invalid)
        except Failure as error:
            need(str(error)=='gate.'+key, 'gate.reason')
        else:
            raise Failure('gate.open')


# Braid 3. Scaled coordinates x=sqrt(c)*state and v=sqrt(c)*effective field.
def cross(a,b):
    x,y,z=a
    u,v,w=b
    return y*w-z*v,z*u-x*w,x*v-y*u


def cayley(x,b,unit):
    t=cross(b,x)
    return add(x,scale(Q(Q(2),unit*unit+norm2(b)),add(scale(unit,t),cross(b,t))))


def sphere(x,p):
    a=1+Q(norm2(p),4)
    s=dot(x,p)
    d=a*a+norm2(p)+2*a*s
    c=a*a-norm2(p)
    return scale(Q(1,d),add(scale(c,x),scale(2*(a+s),p))),d,c


def damp(r):
    return Q(r,1+DAMP*r*r)


def axial_ball(r,b):
    u=damp(r)
    return Q(u+b,1+u*b)


def ball(x,v):
    u=scale(Q(1,1+DAMP*norm2(x)),x)
    a,b,s=norm2(u),norm2(v),dot(u,v)
    d=1+2*s+a*b
    return scale(Q(1,d),add(scale(1+2*s+b,u),scale(1-a,v))),d


def iszero(p):
    return all(v==0 for v in p.values())


def defect_identities():
    a,b,s=(Poly({k:1}) for k in ((1,0,0),(0,1,0),(0,0,1)))
    def length(m,n):
        return m*m*a+n*n*b+2*m*n*s
    # Inversion distance after clearing denominators for any two shifted points.
    need(iszero(a*b*b+b*a*a-2*s*a*b-(a+b-2*s)*a*b), 'sphere.inversion')
    d=1+2*s+a*b
    need(iszero(d*d-length(1+2*s+b,1-a)-(1-a)*(1-b)*d), 'ball.identity')
    w=1+Q(1,4)*b
    c=w*w-b
    den=w*w+b+2*w*s
    need(iszero(length(c,2*(w+s))-den*den-c*c*(a-1)), 'sphere.identity')
    # Matrix numerators in the radial / angular frame, v = w + i h.
    r,w,h=a,b,s
    ell=1+DAMP*r*r
    m=2-ell
    bb=w*w+h*h
    er=(ell+r*w)**2+r*r*h*h
    r0=m*(1-w*w+h*h)
    r1=-2*m*w*h
    t0=-2*h*(r+ell*w)
    t1=ell*(1+w*w-h*h)+2*r*w
    # Use the same polynomial formula as the cover, with b^2 = w^2+h^2.
    E,T,U=jacobian_squared(r,bb,w)
    need(iszero(E-er) and iszero(T-(r0*r0+r1*r1+t0*t0+t1*t1)) and
         iszero(U-(r0*t1-r1*t0)), 'ball.jacobian')


def geometry_checks():
    ex,ey,ez=tuple(tuple(Q(i==j) for i in range(3)) for j in range(3))
    for b in [scale(Q(1,3),(1,2,-2)),scale(Q(10**38),(1,-1,1)),scale(Q(1,7),ey)]:
        cols=[cayley(x,b,Q(1)) for x in (ex,ey,ez)]
        need(matmul(cols,tuple(zip(*cols)))==((1,0,0),(0,1,0),(0,0,1)) and
             dot(cols[0],cross(cols[1],cols[2]))==1, 'rotation.proper')
        m=max(Q(1),*map(abs,b))
        w=scale(Q(1,m),b)
        need(norm2(w)<=3 and all(cayley(x,w,Q(1,m))==y for x,y in zip((ex,ey,ez),cols)),
             'rotation.scaled')
        need(Q(Q(1,4)**2*norm2(w),Q(1,m**2)+Q(25,144)*norm2(w))==
             Q(norm2(b),16+Q(25,9)*norm2(b))<BMAX**2, 'field.scaled')
    need(2*2**25<2**64, 'field.saturation')
    need(3*10**76>(2**24-1)*2**104>10**38, 'field.range')
    x=(Q(3,5),Q(4,5),Q(0))
    for t in (Q(3,5),Q(99,100),Q(1)):
        p=scale(t,ex)
        anti=scale(-1,ex)
        y,d,c=sphere(anti,p)
        need(y==anti and d==(1-Q(t,2))**4>=Q(1,16), 'sphere.pole')
        h,dh,_=sphere(x,p)
        need(norm2(h)==1 and sphere(h,scale(-1,p))[0]==x, 'sphere.inverse')
        need(norm2(add(h,ex))*d*dh==c*c*norm2(add(x,ex)), 'sphere.chord')
        need(Q(c,d)==(Q(1+Q(t,2),1-Q(t,2)))**2<=9 and (t<1 or Q(c,d)==9),'sphere.lip')
    need(sphere(scale(-1,ex),scale(Q(3,5),ex))[1]==Q(2401,10000)<Q(1,4),
         'sphere.counter')
    u = damp(R)
    peak = axial_ball(R,BMAX)
    need(DAMP==Q(3,20) and 0<1-DAMP*R*R and 0<u<1, 'ball.radial')
    need(peak==Q(65626295289,68500358815) and
         peak**2<R**2<Q(91786,100000), 'ball.trap')
    need(Q(1,(1-u*BMAX)**2)==Q(82836060136545288169,20275133660940648169)
         <Q(409,100), 'ball.reverse')
    for t in (-BMAX,Q(0),BMAX):
        for y in (ex,ey,x):
            res,d=ball(scale(R,ex),scale(t,y))
            need(norm2(res)<=peak**2 and d>Q(100,409) and
                 (1-norm2(res))*d==(1-u*u)*(1-t*t), 'ball.stress')
    need(Q(1,damp(R)**2)-Q(1,R**2)==2*DAMP+DAMP**2*R**2>Q(3,10), 'ball.energy')
    need(Q(1742068,10**6)<LIP<Q(1742069,10**6)<Q(181,100), 'ball.sharp')
    e,t,d=jacobian_squared(R,BMAX**2,-BMAX)
    need((LIP**4*e**4-LIP**2*t*e**2+d*d)==0, 'ball.attain')
    z=Q(999,1000)
    b=Q(2*BMAX*z,1+z*z)
    x,y=Q(95804,100000),Q(95704,100000)
    den=x-y
    x,y=axial_ball(x,-b),axial_ball(y,-b)
    need(Q(1741,1000)<Q(x-y,den)<LIP, 'ball.onestep')
    need(Q(1948,1000)<Q(axial_ball(x,-b)-axial_ball(y,-b),den)<Q(1949,1000),
         'ball.twostep')
    need(0<Q(axial_ball(x,b)-axial_ball(y,b),den)<1, 'ball.flip')
    x,b=Q(8,133),Q(24,401)
    need(b*b==Q(x*x,1+Q(25,9)*x*x) and Q(axial_ball(x,b),x)==
         Q(70775152,35613373)>Q(181,100), 'ball.feedback')
    defect_identities()
    return spectral_cover()


def verify():
    position_checks()
    hermitian_checks()
    capacity_checks()
    policy_checks()
    return geometry_checks()


def main(args):
    if args:
        print('usage: verify_spinorflow_convergence.py',file=sys.stderr)
        return 2
    try:
        a,b,c=verify()
    except Failure as error:
        print('FAIL',error,file=sys.stderr)
        return 1
    print('OK transport, whitening, XOR, capacity, policy, rotation, sphere, ball')
    print('Bernstein coefficients',a,b,c,'sharp gain',LIP)
    return 0


if __name__=='__main__':
    sys.exit(main(sys.argv[1:]))
