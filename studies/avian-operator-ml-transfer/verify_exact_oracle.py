"""Independent algebraic checks, event replay and exact reanalysis of the result ledger."""
import ast
import cmath
from fractions import Fraction as F
from itertools import combinations, permutations, product
import json
import math
from pathlib import Path
import runpy
from random import Random
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
B = SimpleNamespace(**runpy.run_path(str(HERE / "run_benchmarks.py")))
DATA = json.loads((HERE / "results.json").read_text())
DETAIL = DATA["details"]
count = 0


def check(ok, label):
    global count
    if not ok:
        raise ValueError(label)
    count += 1


def schur(coeff):
    """Strict real Schur recursion in primitive integer coefficients, leading first."""
    scale = math.lcm(*(x.denominator for x in coeff))
    c = [int(x*scale) for x in coeff]
    while len(c)>1:
        if abs(c[-1])>=abs(c[0]):
            return False
        d = [c[0]*x-c[-1]*y for x,y in zip(c[:-1],c[:0:-1])]
        g = math.gcd(*d)
        c = [x//g for x in d]
    return c[0]!=0


def state():
    for i,j in product(range(-1,23),range(-2,36)):
        b,x = F(i,8),F(j,8)
        check(schur([2+b,2*x-4,2-b])==(0<b and 0<x<4),"centred")
        check(schur([1,x+b-2,1-b])==(0<b and 0<x<4-2*b),"one sided")
    x,b = F(225,64),F(15,32)
    check(4-2*b<x<4 and b==F(15,8)*2*F(1,8),"gap")
    check(1+(2-b-x)+(1-b)<0,"real root below minus one")
    u,v = F(0),F(1)
    y,z = u,v
    for _ in range(512):
        u,v = v,((2-x)*v-(1-b/2)*u)/(1+b/2)
        y,z = z,(2-x-b)*z-(1-b)*y
    check(abs(v)<F(1,10**45) and abs(z)>10**112,"exact unforced separation")
    check((F(-5,2)**2 - (1-F(7,2))*F(-5,2))==0,"witness")
    # Compare all online recurrences with the independently applied impulse filters.
    seq = [math.sin(i*.2)+i%3 for i in range(37)]
    for h,name in product(B.PLAN["state"]["steps"],B.ARMS["state"][:-1]):
        for g in range(3 if name=="diagonal" else 1):
            pairs = B.coeff(name,h,g)
            vals = B.recurrent(seq,pairs,name=="diagonal")
            rows = B.filters(name,h,len(seq),g)
            check(len(vals)==12 and all(math.isclose(t,math.sumprod(row,seq[::-1]),
                  rel_tol=1e-10,abs_tol=1e-9) for row,t in zip(rows,vals,strict=True)), "online")
    for key,row in DETAIL["state"].items():
        for task,arm in row.items():
            check(all(len(z["weights"])==12 for z in arm.values()),"budget")
            check(arm["centred"]["radius"]<1 and arm["diagonal"]["radius"]<1,"stable")
            check((arm["one_sided"]["radius"]>1)==key.endswith("/1.875"),"measured gap")
    print("State: rational Jury grid, impulse checks and 512-step gap passed")


def determinant(A):
    total = 0
    for s in permutations(range(len(A))):
        inv = sum(a>b for i,a in enumerate(s) for b in s[i+1:])
        total += (-1)**inv*math.prod(A[i][j] for i,j in enumerate(s))
    return total


def routing():
    edges = [{3,4},{0,2},{1,3},{0,1},{0,1}]
    check(list(map(set,B.EDGES))==edges, "graph")
    # Polynomial identity from six distinct evaluations, degree at most five.
    for x in range(6):
        mat = [[x*(i==j)-(j in js) for j in range(5)] for i,js in enumerate(edges)]
        check(determinant(mat)==x*(x-2)*(x*(x+1)**2-1),"spectrum")
    lo,hi = F(0),F(1)
    for _ in range(65):
        r=(lo+hi)/2
        if r*(r+1)**2<1:
            lo=r
        else:
            hi=r
    # Enclose continuous and centred squared thresholds for the nonreal pair.
    p0,p1 = 3+lo/2,3+hi/2
    v0,v1 = (3*lo**2+4*lo)/4,(3*hi**2+4*hi)/4
    c0,c1 = v0/p1,v1/p0
    d0,d1 = c0/(1-p0/16), c1/(1-p1/16)
    data = DETAIL["routing"]
    small,big = (F(data["eta"][k])**2 for k in ("continuous_only","calibrated"))
    check(c1<small<d0<d1<big,"discrete vs continuum")
    check(F(44079,100000)**2<c0<c1<F(44080,100000)**2 and
          F(49345,100000)**2<d0<d1<F(49346,100000)**2,"phase brackets")
    # Construct rational roots on both sides of both boundaries.
    for j,h in product(range(1,17),(-1,0,1)):
        a,u = F(j,8), F(h,100)
        b,v = 2*a, F(-1)
        p,q = v*v-u*u-b*u,-(2*u+b)*v
        check(u*u-v*v+b*u+p==0 and 2*u*v+b*v+q==0 and -b-u<0,"continuous roots")
        check((q*q>b*b*p)-(q*q<b*b*p)==h,"continuous side")
        v = -(1+u)
        p,q = F(2), (1-a)/v-(1+a)*v
        check(-(1+a)*v*v-q*v+1-a==0 and abs((1-a)/((1+a)*v))<1,"discrete roots")
        check((q*q>a*a*p*(4-p))-(q*q<a*a*p*(4-p))==h,"discrete side")
    for M in (B.UNION,B.EDGES):
        sym = M==B.UNION
        # Rational unit headings on the circle.
        headings = [(F(1-i*i,1+i*i), F(2*i,1+i*i)) for i in range(5)]
        total = sum(headings[i][0]*headings[j][1]-headings[i][1]*headings[j][0]
                    for i,js in enumerate(M) for j in js)
        check((total==0)==sym,"torque witness")
    for a,p,q in product((F(0),F(1,3)),(1,2,3),(-1,0,1)):
        x,y,u,v = map(F,(1,3,-1,2))
        X,Y = ((2-p)*x+q*y-(1-a)*u)/(1+a),((2-p)*y-q*x-(1-a)*v)/(1+a)
        def energy(t,s):
            return (t-s)**2+p*t*s
        check(energy(X,x)+energy(Y,y)-energy(x,u)-energy(y,v)==
              q*((X-u)*y-(Y-v)*x)-a*((X-u)**2+(Y-v)**2),"energy balance")
    p,q,c,d = B.spectrum()
    for ratio in (.99,1.,1.01):
        e = c*ratio
        growth = max(z.real for z in B.roots(-e,-complex(p,q)))
        e = d*ratio
        a = .25*e
        rad = max(map(abs,B.roots((2-.25*complex(p,q))/(1+a),(a-1)/(1+a))))
        if ratio==1:
            check(abs(growth)+abs(rad-1)<1e-12,"neutral")
        else:
            check((growth>0)==(ratio<1) and (rad>1)==(ratio<1),"transition")
    print("Routing: exact spectrum brackets, torque and boundary roots passed")
    print("Numerical spectral checks passed at 0.99, 1 and 1.01 times each threshold")


def delay_poly(k,e,d):
    c = [1+e/2,-2,1-e/2]+[0]*(d-1)
    c[-1]+=k
    return c


def atan_series(x,n):
    return sum((-1)**j*x**(2*j+1)/(2*j+1) for j in range(n))


def delay():
    # atan(4/3) has cosine 3/5 and sine 4/5. chi=1, eta=4, K=15.
    check(3**4+4**2*3**2==15**2 and 15*F(3,5)==9 and 15*F(4,5)==12,
          "symbolic delay crossing")
    e,k=F(1,10),F(4,25)
    lo,hi=F(1,4),F(1,2)
    for _ in range(70):
        w=(lo+hi)/2
        if w**4+e**2*w**2<k**2:
            lo=w
        else:
            hi=w
    # Even number of terms ends negative. The upper endpoint ends positive.
    lower = atan_series(e/hi,18)/hi
    upper = atan_series(e/lo,19)/lo
    check(e/k<lower<upper<1 and upper-lower<F(1,10**18),"critical interval")
    print("Delay: certified floor of 10^15 times critical lag",int(lower*10**15))
    check(int(lower*10**15)==int(upper*10**15),"floor")
    for d in B.PLAN["feedback"]["lags"]:
        safe = e+k*d
        check(k*d<safe and schur(delay_poly(k,safe,d)),"safe discrete")
        for u in (e,0):
            check(not schur(delay_poly(k,F(u),d)),"unsafe discrete")
        h=F(DETAIL["feedback"][str(d)]["eta"])
        check(h>k*d and schur(delay_poly(F(.16),h,d)),"binary input stability")
    for u in [k-F(1,1000),k,k+F(1,1000)]:
        check(schur(delay_poly(k,u,1))==(u>k),"sampled delay one")
    # Numerical continuation of the crossing pair, not a root count.
    omega,tau=float(lo),float(lower)
    for scale in (.99,1,1.01):
        t=tau*scale
        z=1j*omega
        for _ in range(10):
            y=.16*cmath.exp(-t*z)
            z -= (z*z+.1*z+y)/(2*z+.1-t*y)
        check(abs(z*z+.1*z+.16*cmath.exp(-t*z))<1e-13,"root residual")
        check(abs(z.real)<1e-13 if scale==1 else (z.real>0)==(scale>1),"crossing")
    print("Delay: exact Schur tests passed. Numerical crossing residual below 1e-13")


def multipoles():
    worst = F(0)
    for n in (1,2,3,7,14,23,31,64,143,255,512,1025):
        r = Random(n)
        pairs = [(r.randrange(9),r.randrange(8)) for _ in range(n)]
        blocks,peak,_ = B.hierarchy(pairs)
        check(peak<=2*n.bit_length() and len(blocks)<=peak,"space")
        check(sorted(i for s,m,_ in blocks for i in range(s,s+m))==list(range(n)),"partition")
        vals = B.local_state([v for _,v in pairs])
        for v in range(8):
            for j,z in enumerate(B.Z):
                ref = sum(z**(n-i) for i,(_,w) in enumerate(pairs) if w==v)
                check(abs(ref-complex(*vals[v][2*j:2*j+2]))<1e-11,"local convolution")
        expected = [[F(0)]*8 for _ in range(5)]
        for s,m,mom in blocks:
            R = n-s
            rho = F(m-1,R)
            worst = max(worst,rho)
            check(2*(m-1)<=R,"separation")
            direct = {}
            for j,(k,v) in enumerate(pairs[s:s+m]):
                column = direct.setdefault(8*k+v,[0]*5)
                for i in range(5):
                    column[i] += j**i
            check(direct=={k:list(v) for k,v in mom.items()},"moment translation")
            weights = [(j%7)-3 for j in range(m)]
            exact = sum(F(x,R-j) for j,x in enumerate(weights))
            for p in (0,1,2,4):
                tail = rho**(p+1)/(1-rho)
                approx = sum(F(x*j**i,R**(i+1)) for j,x in enumerate(weights) for i in range(p+1))
                check(abs(exact-approx)<=F(sum(map(abs,weights)),R)*tail,"signed mass")
                check(1/(1-rho)-sum(rho**i for i in range(p+1))==tail,"sharpness")
                for j,(k,v) in enumerate(pairs[s:s+m]):
                    if k==1:
                        expected[p][v] += sum(F(j**i,R**(i+1)) for i in range(p+1))
        got = B.evaluate_blocks(blocks,n,1)
        for p,v in product((0,1,2,4),range(8)):
            check(abs(got[p][v]-float(expected[p][v]))<1e-13,"query")
    print("Hierarchy: signed tail, equality, moments and local sums passed. Largest ratio",worst)


def event_replay(T,cap):
    # Independent time-ordered simulation. Complete every simultaneous job first.
    m,n = len(T),len(T[0])
    finished, busy, peaks = [0]*m,[None]*m,[0]*(m-1)
    t = 0
    while finished[-1]<n:
        for i,k in enumerate(finished):
            if busy[i] is not None or k==n or (i and finished[i-1]<=k):
                continue
            if i+1<m:
                c = (2 if k and T[i][k-1]>=20 else 4) if cap=="adaptive" else cap
                occupied = k-finished[i+1]
                if occupied>=c:
                    continue
                peaks[i] = max(peaks[i],occupied+1)
            busy[i] = t+T[i][k]
        t = min(x for x in busy if x is not None)
        for i,x in enumerate(busy):
            if x==t:
                finished[i]+=1
                busy[i]=None
    return t,peaks


def schedules():
    for m,q,a,b in product(range(1,10,2),range(1,10),(0,3),(3,19)):
        T=B.rotating(m,q,a,b)
        N=m*q
        btime,wtime=B.barrier(T),B.schedule(T)["ticks"]
        check(btime==a*(N+m-1)+(b-a)*N,"finite barrier")
        check(btime-wtime>=(b-a)*((m-1)*q-m),"gap")
        if a:
            check(event_replay(T,N)[0]==wtime,"rotating events")
    even=B.rotating(4,16)
    check(B.barrier(even)-B.schedule(even)["ticks"]<16*(3*16-4),"even failure")
    for m in (3,5,7):
        n=m*16
        rec=DETAIL["schedule"][str(m)]
        for seed,z in zip(B.SEEDS,rec["traces"],strict=True):
            T=B.experts(seed,m,n)
            check(z["barrier"]==B.barrier(T),"barrier")
            for c,ticks in enumerate(z["credit_ticks"],1):
                t,p=event_replay(T,c)
                check(t==ticks and max(p)<=c,"event time")
                if c in (1,2,4,8,n):
                    run=z["runs"]["free" if c==n else f"credit{c}"]
                    check((t,p)==(run["ticks"],run["peak"]),"event peak")
            run=z["runs"]["adaptive"]
            check(event_replay(T,"adaptive")== (run["ticks"],run["peak"]),"dynamic")
        times=list(map(sum,zip(*(z["credit_ticks"] for z in rec["traces"]))))
        check(times==rec["total_ticks"],"ticks")
        check([i+1 for i,v in enumerate(times) if not i or v<min(times[:i])]==rec["frontier"],
              "credit frontier")
    print("Scheduling: 180 odd rotating cases, even counterexample and all credit curves passed")


def ledger():
    plan=DATA["plan"]
    check(plan==B.PLAN and len(set(B.SEEDS))==len(B.SEEDS)==16,"registration")
    cells=DATA["cells"]
    tests=DATA["tests"]
    design=set()
    for fam,params in plan.items():
        if fam not in B.ARMS:
            continue
        if fam=="state":
            levels=[f"{n}/{h}" for n,h in product(params["lengths"],params["steps"])]
        else:
            levels=next(params[k] for k in ("depths","lags","lengths","stages") if k in params)
        design.update(product([fam],levels,params["tasks"],params["metrics"]))
    check(len(cells)==len(design)==84,"cell count")
    # Enumerate every possible sign string, including the empty string.
    tails={}
    for n in range(17):
        hist=[0]*(n+1)
        for bits in range(1<<n):
            hist[abs(2*bits.bit_count()-n)]+=1
        tails[n]=[F(sum(hist[j:]),1<<n) for j in range(n+1)]
    expected={}
    for i,z in enumerate(cells):
        fam,k,t,m=z["family"],z["cell"],z["task"],z["metric"]
        design.remove((fam,k,t,m))
        S={a:list(map(F,u)) for a,u in z["scores"].items()}
        check(set(S)==set(B.ARMS[fam]) and all(len(v)==16 for v in S.values()),"seeds")
        if m=="accuracy":
            size={"state":64,"routing":256,"feedback":256,"retrieval":128}[fam]
            check(all(0<=x<=1 and (size*x).denominator==1 for col in S.values() for x in col),"hits")
        if m=="negative_mse":
            check(all(v==0 for v in S["predict"]) and all(v<0 for v in S["safe"]),"fidelity")
        if m=="throughput":
            for j,trace in enumerate(DETAIL["schedule"][str(k)]["traces"]):
                for a,u in S.items():
                    cycles=trace["barrier"] if a=="barrier" else trace["runs"][a]["ticks"]
                    check(u[j]==F(16*k,cycles),"throughput")
        if m=="accuracy_per_op":
            for a,v in S.items():
                cost=DETAIL["routing"]["ops"][a]*(1 if a=="mean" else k)
                match=next(w for w in cells if w["family"]==fam and w["task"]==t and
                           w["cell"]==k and w["metric"]=="accuracy")
                check([x*cost for x in v]==list(map(F,match["scores"][a])),"work")
        if fam=="retrieval":
            rec=DETAIL[fam][str(k)]
            for tag,skip in (("attention",{"table"}),("all",set())):
                pts={a:(sum(v),-F(rec["ops"][a]),-rec["slots"][a]) for a,v in S.items() if a not in skip}
                winners={a for a,v in pts.items() if not any(w!=v and all(x>=y for x,y in zip(w,v))
                                                             for w in pts.values())}
                check(winners==set(rec["pareto"][t][tag]),"retrieval frontier")
        for a,b in combinations(B.ARMS[fam],2):
            expected[i,a,b]=[x-y for x,y in zip(S[a],S[b])]
    check(not design and len(expected)==len(tests)==1988,"family")
    raw={}
    for j,z in enumerate(tests):
        ds=expected.pop((z["cell"],z["a"],z["b"]))
        check(list(map(F,z["differences"]))==ds and F(z["delta"])*16==sum(ds),"differences")
        w,t,l=(sum((x>0)-(x<0)==sign for x in ds) for sign in (1,0,-1))
        p=tails[16-t][abs(w-l)]
        check(z["wtl"]==[w,t,l] and F(z["p"])==p,"sign")
        raw[j]=p
    check(not expected,"coverage")
    adjusted={p:min(F(1),max(v*sum(x>=v for x in raw.values()) for v in set(raw.values()) if v<=p))
              for p in set(raw.values())}
    check(all(F(t["holm"])==adjusted[raw[j]] for j,t in enumerate(tests)),"adjustment")
    print("Holm: all 1988 contrasts rederived. Minimum adjusted probability",min(adjusted.values()))


def main():
    for path in HERE.rglob("*.py"):
        check(not any(isinstance(n,ast.Assert) for n in ast.walk(ast.parse(path.read_text()))),"syntax")
    state()
    routing()
    delay()
    multipoles()
    schedules()
    ledger()
    print("Checks passed",count)


if __name__=="__main__":
    main()
