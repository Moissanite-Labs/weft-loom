"""Finite witnesses for the algebra and rational interval arguments."""
from fractions import Fraction as F
from itertools import product
from math import lcm, prod
from bisect import bisect_left


def check(test, label):
    if not test:
        raise ValueError(label)


def dot(x,y):
    return sum(a*b for a,b in zip(x,y,strict=True))


def tr(a):
    return list(zip(*a,strict=True))


def mv(a,x):
    return [dot(row,x) for row in a]


def mm(a,b):
    return [mv(tr(b),row) for row in a]


def eye(n):
    return [[F(i==j) for j in range(n)] for i in range(n)]


def diag(x):
    return [[v*a for a in row] for v,row in zip(x,eye(len(x)),strict=True)]


def det(a):
    if not a:
        return 1
    return sum((-1)**i*x*det([r[:i]+r[i+1:] for r in a[1:]]) for i,x in enumerate(a[0]))


def had(n):
    return [[F((-1)**((i&j).bit_count()),{4:2,16:4}[n]) for i in range(n)] for j in range(n)]


def peak(x):
    return max(map(abs,x))


def crest():
    result = {}
    for n,r in ((4,2),(16,4)):
        h = had(n)
        e = eye(n)[0]
        check(mm(h,tr(h))==eye(n) and mv(h,h[0])==e,"orthogonal")
        signs = [1]+[-1]*(n-1)
        aligned = [a*b for a,b in zip(signs,h[0])]
        q = mm(h,diag(signs))
        check(mv(q,aligned)==e and peak(mv(q,e))==F(1,r),"matched")
        # Every sign pattern hitting a column of H up to sign.
        bad = {tuple(s*r*x for x in row) for row in h for s in (-1,1)}
        check(len(bad)==2*n,"sign count")
        tail = [F(1)]+[F(r-1,n-1)]*(n-1)
        check(peak(mv(h,tail))==1,"strict threshold")
        result[str(n)] = dict(axis=peak(mv(h,e)), aligned=peak(mv(h,h[0])),
                              matched=peak(mv(q,aligned)), bad_probability=F(len(bad),2**n),
                              boundary=tail, attention=dot(mv(q,tail),mv(q,aligned)))
        check(result[str(n)]["attention"]==dot(tail,aligned),"attention")
    return result


SUBDIVISIONS = 8
EMIN, EMAX = -6, 8
CLAMPS = {"MX":[-127,127],"NV":[-126,127]}
G8 = ([F(i,SUBDIVISIONS)*F(2)**EMIN for i in range(SUBDIVISIONS)] +
      [F(SUBDIVISIONS+i,SUBDIVISIONS)*F(2)**e for e in range(EMIN,EMAX+1)
       for i in range(SUBDIVISIONS)][:-1])
G4 = list(map(F,[0,F(1,2),1,F(3,2),2,3,4,6]))


def rounding(g,x):
    if x<0:
        return -rounding(g,-x)
    i = min(max(1,bisect_left(g,x)),len(g)-1)
    return g[min(
        (i-1,i),key=lambda j:(abs(g[j]-x),j%2))]


def tensor_factor(m,fmt):
    v = F(m)/(G8[-1] if fmt=="MX" else G8[-1]*G4[-1])
    low,high = CLAMPS[fmt]
    a = F(1)
    if not m:
        return F(2)**low
    while a<v:
        a *= 2
    while a/2>=v:
        a /= 2
    return min(F(2)**high,max(F(2)**low,a))


def scale(m,fmt):
    a = tensor_factor(m,fmt)
    if fmt=="MX":
        return a
    return a*G8[min(126,max(1,bisect_left(G8,m/(6*a))))]


def quant_witness():
    data = {}
    for fmt,g,n in (("MX",G8,32),("NV",G4,16)):
        gap = max(b-a for a,b in zip(g,g[1:]))/2
        for i,(a,b) in enumerate(zip(g,g[1:])):
            mid = (a+b)/2
            check(rounding(g,mid)==g[i+i%2] and abs(rounding(g,-mid)+mid)<=gap,"even")
        check(gap==(16 if fmt=="MX" else 1),"grid radius")
        cases = {}
        spike = [F(49),F(1),F(0)]
        for r in (1,4,16):
            x = spike+[F(0)]*(n-len(spike))
            if r>1:
                x = mv(had(r),x[:r])+x[r:]
            s = scale(peak(x),fmt)
            y = [rounding(g,a/s)*s for a in x]
            delta = dot(y,y)-dot(x,x)
            bound = s*gap*sum(map(abs,x+y))
            check(dot(x,x)==2402 and abs(delta)<=bound,"spike")
            cases[str(r)] = dict(scale=s,delta=delta,box=bound,peak=peak(x))
        # Exact extrema given one fixed peak and independently bounded background.
        # Background spans two rounding cells on either side of zero.
        m = spike[0]
        s = scale(m,fmt)
        a = g[2]*s
        limit = (g[1]+g[2])*s/2
        cells = []
        for j in range(3):
            lo = (g[j]+g[max(0,j-1)])*s/2
            hi = min(limit,(g[j]+g[j+1])*s/2)
            for sign in (-1,1):
                cells.extend((sign*z,sign*g[j]*s) for z in (lo,hi))
        vals = [qx*qw-x*w for (x,qx),(w,qw) in product(cells,repeat=2)]
        ext = a*a-limit*limit
        check(max(vals)==ext==-min(vals) and rounding(g,limit/s)*s==a,"cell optimum")
        anchor = abs((rounding(g,m/s)*s)**2-m*m)
        # Full dynamic range, both maxima fixed at the largest grid point.
        cap = g[-1]
        corners = [(v,q) for l,h in zip(g,g[1:]) for q in (l,h)
                   for v in (q,(l+h)/2)]
        # Clear denominators once for the exhaustive Cartesian product.
        unit = lcm(*(v.denominator for pair in corners for v in pair))
        scaled = [(int(x*unit),int(q*unit)) for x,q in corners]
        full = F(max(abs(q*r-x*y) for x,q in scaled for y,r in scaled),unit**2)
        same = (n-1)*full
        peak_positions = 2
        separate = (n-peak_positions)*full+2*cap*gap
        check(scale(cap,fmt)==1 and full==cap**2-(cap-gap)**2,"full supremum")
        check(separate>same,"separate maxima")
        data[fmt] = dict(spike=spike,block=n,cap=cap,grid=g,clamp=CLAMPS[fmt],
                         peak_positions=peak_positions,full_coordinate=full,full_same=same,full_sup=separate,levels=len(g),radius=gap,cases=cases,limit=limit,
                         anchor=anchor,tail_extreme=ext,sharp=anchor+(n-1)*ext)
    data["MX"].update(subdivisions=SUBDIVISIONS,exponents=[EMIN,EMAX])
    return data


def logs(q,n=18):
    u = (q-1)/(q+1)
    check(0<=u<1,"log domain")
    lo = sum(2*u**(2*i+1)/(2*i+1) for i in range(n))
    return lo,lo+2*u**(2*n+1)/((2*n+1)*(1-u*u))


SCORE_DIVISOR = 1024
EXP_ORDER = 64
ENCLOSURE_DIGITS = 16
MIDPOINT_DENOM = 2**2
KL_DENOM = 2*MIDPOINT_DENOM


def policies():
    # A two-action endpoint tilt with weights 1 and 2 and high mass 1/3.
    p = [F(2,3),F(1,3)]
    q = [F(1,2)]*2
    rho = [b/a for a,b in zip(p,q)]
    var = dot(p,[(v-1)**2 for v in rho])
    check(dot(p,rho)==1 and var==F(1,8),"variance equality")
    a,b = logs(F(2))
    c,d = logs(F(4,3))
    forward = [c-b/3,d-a/3]
    reverse = [a/2-d,b/2-c]
    for l,h in (forward,reverse):
        check(0<l<h<a*a/KL_DENOM and h-l<F(1,10**ENCLOSURE_DIGITS),"KL enclosure")
    # A rational bracket for the sharp range-only KL at R=log(2).
    u,v = logs(1/b,12)[0],logs(1/a,12)[1]
    sharp = [a-1+u,b-1+v]
    check(max(forward+reverse)<sharp[0]<sharp[1]<a*a/KL_DENOM,"KL optimum")
    return dict(score_divisor=SCORE_DIVISOR,exp_order=EXP_ORDER,enclosure_digits=ENCLOSURE_DIGITS,
                midpoint_denom=MIDPOINT_DENOM,kl_denom=KL_DENOM,p=p,q=q,ratio=rho,variance=var,span=[a,b],log_max=[a-d,b-c],
                forward=forward,reverse=reverse,sharp=sharp,quadratic=b*b/KL_DENOM,
                zero_shift=[F(7,4)]*2)


def transition(k,b,d):
    return [[(a-x*y*v)*z for a,y,v,z in zip(row,k,b,d)]
            for row,x in zip(eye(len(k)),k)]


def spectrum():
    data = {}
    for name,k,b,d in [
        ("uniform",[F(1,2)]*4,[1]*4,[1]*4),
        ("mixed",[F(1,2)]*4,[1,0,1,0],[1,F(1,2),F(3,4),F(1,4)]),
        ("reflection",[1,1],[1,1],[1,1]),
        ("oblique",[1,2],[1,0],[1,1]),
        ("edge",[1,1],[1,1],[1,0]),
        ("unstable",[2,1],[1,1],[1,1])]:
        a = transition(k,b,d)
        mass = dot(b,[x*x for x in k])
        determinant = prod(d)*(1-mass)
        check(det(a)==determinant,"det")
        values = []
        for r in range(len(k)+1):
            poly = prod(r-v for v in d)+sum(x*x*f*y*prod(r-z for j,z in enumerate(d) if j!=i)
                                            for i,(x,f,y) in enumerate(zip(k,b,d)))
            check(poly==det([[r*(i==j)-v for j,v in enumerate(row)]
                             for i,row in enumerate(a)]),"characteristic")
            values.append(poly)
        threshold = sum(F(x*x*f*y,1+y) for x,f,y in zip(k,b,d))
        data[name] = dict(key=k,erase=b,decay=d,matrix=a,mass=mass,det=determinant,poly=values,
                          threshold=threshold,stable=int(threshold<=1))
    check(mm(data["reflection"]["matrix"],data["reflection"]["matrix"])==eye(2),"reflection")
    check(dot(mv(data["oblique"]["matrix"],[1,0]),[0,1])==-2,"transient")
    check(data["unstable"]["stable"]==0,"instability")
    return data


def add(x,y,c=1):
    return [a+c*b for a,b in zip(x,y,strict=True)]


def wy():
    k = [[1,0],[1,1],[0,1],[F(1,2),1]]
    b = [[1,F(1,3)],[F(1,4),F(3,4)],[0,1],[1,F(1,2)]]
    d = [[1,F(1,2)],[0,1],[F(3,4),F(2,3)],[1,1]]
    v = [2,-1,3,5]
    init = [2,3]
    def carry(i,j,x):
        return [u*prod(d[l][h] for l in range(j+1,i+1)) for h,u in enumerate(x)]
    s = init
    sol, lower, states = [],[],[]
    for i in range(4):
        s = add(mv(transition(k[i],b[i],d[i]),s),k[i],v[i])
        dual = mv(diag(b[i]),k[i])
        base = carry(i,-1,init)
        row = [dot(dual,carry(i,j,k[j])) for j in range(i)]
        sol.append(v[i]-dot(dual,base)-dot(row,sol))
        lower.append(row+[1]+[0]*(3-i))
        for j,c in enumerate(sol):
            base = add(base,carry(i,j,k[j]),c)
        check(s==base,"prefix")
        states.append(s)
    gram = mm(tr(lower),lower)
    check(all(det([r[:i] for r in gram[:i]])>0 for i in range(1,5)),"normal SPD")
    return dict(triangular=lower,solution=sol,states=states,gram=gram,det=det(gram))


def spd():
    out = {}
    u = [F(3,5),F(4,5)]
    for c in (F(-999),F(1023,1024),F(1),F(2)):
        a = transition(u,[c]*2,[1,1])
        check(det(a)==1-c and mv(a,u)==[x*(1-c) for x in u],"pivot")
        if c<1:
            inv = transition(u,[c/(c-1)]*2,[1,1])
            check(mm(a,inv)==eye(2),"inverse")
            cond = max(1-c,1/(1-c))
            out[str(c)] = dict(matrix=a,condition=cond,inv=inv,
                               T=mm(diag([1,F(1,2)]),inv),J=mm([[1,2]],inv))
        else:
            out[str(c)] = dict(matrix=a,pivot=det(a))
    return out


def symmetry():
    rot = eye(4)
    rot[0][:2],rot[1][:2] = [F(3,5),F(-4,5)],[F(4,5),F(3,5)]
    swap = eye(4)
    swap[:2] = [[0,-1,0,0],[1,0,0,0]]
    k = had(4)[0]
    data = dict(plane=rot[0][:1]+rot[1][:1])
    for name,q in (("gate",rot),("repeat",rot),("swap",swap),("fixed_swap",swap),
                   ("scalar",had(4)),("erase_only",rot),("decay_only",rot)):
        b = [F(1,2),F(1,4),1,0]
        d = [1,F(1,2),F(3,4),F(1,4)]
        if name=="repeat":
            b[1],d[1] = b[0],d[0]
        if name in ("scalar","erase_only"):
            d = [1]*4
        if name in ("scalar","decay_only"):
            b = [F(1,2)]*4
        perm = [[abs(v) for v in r] for r in q] if name=="swap" else eye(4)
        left = mm(q,transition(k,b,d))
        right = mm(transition(mv(q,k),mv(perm,b),mv(perm,d)),q)
        err = mm([add(x,y,-1) for x,y in zip(left,right)],had(4))
        e = max(map(peak,err))
        check((e==0)==(name in ("repeat","swap","scalar")),"equivariance")
        data[name] = e
    return data


def boundaries():
    m = 2**31
    data = {}
    for s in (1,16,32,8192,8193):
        i,j = divmod(m,s)
        r = (m+s-1)//s
        check((r-1)*s<m<=r*s and i*s+j==m,"offset")
        data[str(s)] = dict(base_row=r,base_count=r+1,base_elements=(r+1)*s,
                            first_row=i,column=j,first_count=i+1,first_element=m+1)
    for t in (1,3,2**20):
        a = F(t,1+t)
        out = dot([1-a,a],[-1,1])
        check(out+1==2*a,"deletion")
        data["drop"+str(t)] = dict(mass=a,distortion=out+1,bound=2*a)
    return data


def encode(x):
    if isinstance(x,F):
        return str(x)
    if isinstance(x,list):
        return [encode(y) for y in x]
    if isinstance(x,dict):
        return {k:encode(v) for k,v in x.items()}
    check(type(x) is int,"integer")
    return x


def witnesses():
    grids = quant_witness()
    return encode(dict(crest=crest(),quant=grids,policy=policies(),spectrum=spectrum(),
                       spike_tilt=spike_tilt(grids),recurrence=recurrence_checks(),
                       wy=wy(),spd=spd(),symmetry=symmetry(),boundaries=boundaries()))


def exp_bounds(x,n=16):
    x = F(x)
    check(0<=x<n+2,"series domain")
    lo = term = F(1)
    for j in range(1,n+1):
        term *= x/j
        lo += term
    return lo,lo+term*x/(n+1)/(1-x/(n+2))


def spike_tilt(errors):
    # Opposing score errors divided by 1024, common biases equalize generation.
    # Round exponential endpoints out to a rational mesh before log expansion.
    mesh = 10**18
    data = {}
    for f,grid in errors.items():
        rows = {}
        for arm,example in grid["cases"].items():
            r = 2*abs(F(example["delta"]))/SCORE_DIVISOR
            lo,hi = exp_bounds(r,24)
            l,h = F(lo*mesh//1,mesh),F(-(-hi*mesh//1),mesh)
            a,b = logs((1+l)/2,12)[0],logs((1+h)/2,12)[1]
            intervals = dict(log_max=[a,b],forward=[a-r/2,b-r/2],
                             reverse=[r*l/(1+l)-b,r*h/(1+h)-a],
                             variance=[((l-1)/(l+1))**2,((h-1)/(h+1))**2])
            cap = (1-r/EXP_ORDER)**-EXP_ORDER
            check(h<=cap and b<=r/2+r*r/KL_DENOM,"residual log")
            check(max(intervals["forward"]+intervals["reverse"])<=r*r/KL_DENOM,"spike KL")
            check(intervals["variance"][1]<=(cap-1)**2/(MIDPOINT_DENOM*cap),"spike ratio")
            for low,high in intervals.values():
                check(0<low<=high and high-low<F(1,10**10),"spike enclosure")
            rows[arm] = dict(span=r,**intervals)
        data[f] = rows
    return data


def recurrence_checks():
    # Conditioning and a scale-induced drift with no writes.
    a = [[1,0],[F(3,2),1]]
    gram = mm(tr(a),a)
    check(det(gram)==1 and gram[0][0]+gram[1][1]==F(17,4),"shear")
    check(mv(gram,[2,1])==[8,4],"Gram eigenvector")
    # Exact contraction onto a persistent quantized fixed point.
    d = F(999,1000)
    x = F(49)
    tensor = tensor_factor(x,"NV")
    scale_steps = [scale(t,"NV") for t in (48,49,55)]
    for _ in range(2):
        m = d*x
        s = scale(m,"NV")
        x = s*rounding(G4,m/s)
        check(x==54,"quantized fixed point")
    # At p=q the two penalty gradients are zero, IS need not be.
    p,r = [F(1,2)]*2,[-1,1]
    grad = [x*(v-dot(p,r)) for x,v in zip(p,r)]
    check(grad[1]-grad[0]==1,"nonconstant move")
    return dict(gram=gram,condition=16,shear=a[1][0],fixed=x,decay=d,tensor=tensor,reward=r,
                scales=scale_steps,unrounded=49*d**2,
                advantage_step=grad,zero_penalty_gradient=[0,0])
