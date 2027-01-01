"""Independent certificate checks. No imports from the experiment."""
import ast
import csv
import hashlib
import itertools
import json
import math
import sys
from fractions import Fraction as Q
from pathlib import Path

ROOT = Path(__file__).resolve().parent
KEY = "52f24835b3de8a39310162b348b9e73ae9a9434e5914cfdd9d8f8202709d0343"
SEEDS = range(1,17)
COUNTS = {"phases":1520, "blocks":40960, "quantization":256, "packing":8,
          "guards":32, "lookup":72, "steps":2064, "edits":240, "pairs":320, "contrasts":20}


SCHEMA = {
    "blocks": "seed kind lattice block code squared",
    "contrasts": "id left right forecast wins losses ties mean_effect p holm reject",
    "edits": "seed target method size missing excess loss residual",
    "guards": "seed lattice threshold failure_rate",
    "lookup": "seed k radius floor lower upper table_defect",
    "packing": "lattice dim determinant m contacts density2 vs_cubic scale volume2",
    "pairs": "seed id left right effect",
    "phases": "seed method n step weight low high kinds collisions min_return mse score",
    "quantization": "seed kind lattice count mse normalized peak peak_normalized",
    "steps": "seed run step x y z next_x next_y next_z h eta kappa momentum energy excess euler_drift",
}


def check(ok, *detail):
    if not ok:
        raise ValueError(detail)


def exact(x):
    v = Q(x)
    check(str(v)==x, "noncanonical fraction", x)
    return v


def natural(x):
    v = int(x)
    check(str(v)==x and v>=0, "noncanonical count", x)
    return v


def protocol():
    buf = (ROOT/"PREREGISTRATION.json").read_bytes()
    check(hashlib.sha256(buf).hexdigest()==KEY, "recipe")
    check((ROOT/"PREREGISTRATION.sha256").read_text()==KEY+"  PREREGISTRATION.json\n", "seal")
    p = json.loads(buf)
    check(p["seeds"]==list(SEEDS) and len(p["contrasts"])==20, "design")
    for script in sorted(ROOT.glob("*.py")):
        for node in ast.walk(ast.parse(script.read_bytes())):
            check(not isinstance(node,ast.Assert), script.name, "assertion")
            if isinstance(node,ast.Constant):
                check(isinstance(node.value,(int,str,bytes,type(None))), script.name, node.lineno)
    return p["contrasts"]


def residue(modulus, *keys):
    digest = hashlib.sha256(":".join(str(key) for key in keys).encode()).hexdigest()
    return int(digest,16)%modulus


class Ledger:
    def __init__(self, folder):
        self.rows = {}
        self.pairs = {}
        for table, count in COUNTS.items():
            with (folder/(table+".csv")).open(newline="", encoding="ascii") as f:
                reader = csv.reader(f, strict=True)
                columns = next(reader)
                check(columns==SCHEMA[table].split(),table,"schema")
                rows = list(reader)
            check(len(rows)==count and all(len(r)==len(columns) for r in rows),table,count)
            self.rows[table] = iter(rows)

    def take(self, table, *prefix):
        row = next(self.rows[table])
        check(row[:len(prefix)]==list(map(str,prefix)),table,row,prefix)
        return row[len(prefix):]

    def match(self, table, *values):
        check(not self.take(table,*values), table, values)

    def add(self, s, key, left, right):
        check((s,key) not in self.pairs,"repeated comparison")
        self.pairs[s,key] = Q(left), Q(right)

    def end(self):
        for table, rows in self.rows.items():
            check(next(rows,None) is None,"unexamined",table)


def phases(log):
    for s in SEEDS:
        H = s+16
        gold = Q(1)
        for _ in range(s+13):
            gold = 1/(1+gold)
        means, terminal, spreads = {}, {}, {}
        for name, step in (("gold",gold),("short",Q(3,8)),("root",Q(408,985)),
                           ("fixed",Q(1,32)),("known",Q(1,H))):
            point, mass, total = Q(0), 0, Q(0)
            anchors = {point}
            miss = Q(1)
            for n in range(2,H+1):
                point = (point+step)%1
                anchors.add(point)
                miss = min(miss,(n-1)*min(point,1-point))
                if name=="known" and n!=H:
                    continue
                ordered = sorted(anchors)
                gaps = [(ordered[(j+1)%len(ordered)]-p)%1 for j,p in enumerate(ordered)]
                gaps.extend([Q(0)]*(n-len(ordered)))
                check(sum(gaps)==1 and len(set(gaps))<=3,"arcs",s,name,n)
                # Two half-intervals per distinct gap.
                mse = sum(2*(g/2)**3/3 for g in gaps)
                w = residue(8,s,"phase",n)+1
                score = mse*12*n*n
                check(score>=1 and (score==1)==(len(set(gaps))==1),"equal grid")
                log.match("phases",s,name,n,step,w,min(gaps),max(gaps),len(set(gaps)),
                          n-len(anchors),miss,mse,score)
                total += w*score
                mass += w
                if name=="gold":
                    spreads[n] = max(gaps)/min(gaps)
                    check(miss>Q(9,25), "golden return",s,n)
                if name=="root" and n>=6:
                    check(miss<Q(9,25), "root return",s,n)
                if name=="short" and n==9:
                    check(miss==0, "return")
            means[name],terminal[name] = total/mass,score
        check(spreads[8]<2<spreads[9] and terminal["known"]==1, "spread",s)
        for i,name in enumerate(("short","root","fixed"),1):
            log.add(s,"A"+str(i),means["gold"],means[name])
        log.add(s,"A4",terminal["gold"],terminal["known"])
        log.add(s,"A5",spreads[9],spreads[8])


# Independent orthogonal frames. Store the diagonal and upper entries by row.
FRAMES = {
 "Z2":([1,1],[0]), "A2":([2,Q(3,2)],[Q(1,2)]),
 "Z3":([1]*3,[0]*3), "FCC":([2,Q(3,2),Q(4,3)],[Q(1,2),Q(1,2),Q(1,3)]),
 "BCC":([3,Q(8,3),2],[-Q(1,3),-Q(1,3),-Q(1,2)]),
 "loose":([20,Q(319,20),Q(418,29)],[Q(9,20),Q(9,20),Q(9,29)]),
 "Z4":([1]*4,[0]*6),
 "D4":([2,Q(3,2),Q(4,3),1],[-Q(1,2),0,0,-Q(2,3),-Q(2,3),-Q(1,2)])
}


def minor(g,i):
    return [row[:i]+row[i+1:] for row in g[:i]+g[i+1:]]


def determinant(g):
    if not g:
        return 1
    return sum((-1)**j*x*determinant([r[:j]+r[j+1:] for r in g[1:]])
               for j,x in enumerate(g[0]))


def form(g,v):
    return sum(v[i]*g[i][j]*v[j] for i,j in itertools.product(range(len(g)),repeat=2))


def loadings(v):
    # Verify the norm and the defining greedy inequalities for each digit.
    a,b = v.numerator,v.denominator
    left, digits = a*b*10**8,[]
    while left:
        t = math.isqrt(left)
        check(t*t<=left<(t+1)**2,"integer root")
        digits.append(Q(t,a*10000))
        left -= t*t
    check(v*sum(x*x for x in digits)==1,"white variance")
    return digits


class Certificate:
    def __init__(self,name,log):
        diag, upper = FRAMES[name]
        n = len(diag)
        entries = iter(upper)
        u = [[next(entries) if j>i else int(j==i) for j in range(n)] for i in range(n)]
        g = [[sum(diag[t]*u[t][i]*u[t][j] for t in range(n))
              for j in range(n)] for i in range(n)]
        check(all(x.denominator==1 for row in g for x in row), "integer Gram")
        g = [list(map(int,row)) for row in g]
        # Compare directly to the matrix literals in the archived definitions.
        source = (ROOT/"lean/PackingGyroFab/Lattice.lean").read_text()
        line = next(line for line in source.splitlines() if line.startswith("def "+name.lower()+" : Gram "))
        check(ast.literal_eval(line.split("mkGram "+str(n)+" ")[1])==g,name,"source")
        det = determinant(g)
        check(det==math.prod(diag) and min(diag)>0,"positive definite")
        # If v^T G v <= B then v_i^2 <= B (G^-1)_ii, by Cauchy-Schwarz.
        B = sum(diag)
        radii = [math.isqrt(int(B*determinant(minor(g,i))//det)) for i in range(n)]
        short = [(form(g,v),v) for v in itertools.product(*(range(-r,r+1) for r in radii))
                 if any(v) and form(g,v)<=B]
        short.sort()
        m = short[0][0]
        contacts = sum(q==m for q,v in short)
        self.guard = Q(m**n,det)
        d0,m0,k0,rho,power,size,volume = log.take("packing",name,n)
        c = exact(size)
        check(c>0 and (10000*c).denominator==1 and
              det*c**(2*n)<=1<det*(c+Q(1,10000))**(2*n),"scale",name)
        self.volume = c**(2*n)*det
        check(list(map(exact,(d0,m0,k0,rho,power,volume)))==
              [det,m,contacts,self.guard/4**n,self.guard,self.volume], "packing",name)
        self.name,self.n = name,n
        # Express r = y/c - U z in a common integer unit.
        coefficients = [[x/(256*c) for x in loadings(d)] for d in diag]
        t = math.lcm(*(v.denominator for row in coefficients+u for v in row))
        a = math.lcm(*(d.denominator for d in diag))
        self.noise = [[int(t*x) for x in row] for row in coefficients]
        self.basis = [[int(t*x) for x in row] for row in u]
        self.mass = [int(a*d) for d in diag]
        self.factor = c*c/(a*t*t)
        self.limit = int(B*a*t*t)
        self.planes = []
        for length,v in short:
            normal = [2*h*sum(x*y for x,y in zip(row,v))
                      for h,row in zip(self.mass,self.basis)]
            self.planes.append((length*a*t*t,normal,v<tuple([0]*n)))

    def certify(self,log,s,kind,k):
        code,squared = log.take("blocks",s,kind,self.name,k)
        z = list(map(int,code.split()))
        check(len(z)==self.n and code==" ".join(map(str,z)),"code")
        r = []
        for i,coeff in enumerate(self.noise):
            if kind=="sparse":
                value = 0 if i else coeff[0]*(256*(1+residue(5,s,"axis",self.n,k))+
                                               residue(17,s,"jitter",self.n,k)-8)
            else:
                value = sum(c*(residue(2049,s,"white",self.n,k,i,j)-1024)
                            for j,c in enumerate(coeff))
            r.append(value-sum(x*y for x,y in zip(self.basis[i],z)))
        err = sum(d*x*x for d,x in zip(self.mass,r))
        check(err*self.factor==exact(squared) and 4*err<=self.limit,"residual",s,kind,k)
        # Transfer.Quantization.finite_decoder. Resolve equal distances by code order.
        for bound,normal,earlier in self.planes:
            if bound>4*err:
                break
            cut = sum(x*y for x,y in zip(r,normal))
            check(cut<bound or (cut==bound and not earlier),"closer code",s,self.name,kind,k)
        return err*self.factor


def lookup(log,s):
    radius = Q(16+s,16)
    lo = hi = Q(1)
    tick = Q(1,2**64)
    for depth in range(1,2+(s-1)%8):
        n = 2**depth
        low, high, defect = map(exact,log.take("lookup",s,depth,radius,radius/n**2))
        a,b = low/radius,high/radius
        check((a/tick).denominator==(b/tick).denominator==1 and
              0<a<=b<1 and b-a<=2*tick,"bounds")
        check((1-a-tick)**2<1-lo/2<=(1-a)**2 and
              (1-b)**2<=1-hi/2<(1-b+tick)**2,"outward rounding")
        check(low>radius/n**2,"sagitta")
        # Stereographic chord loss on interval i is R^2 n^2 /
        # ((n^2+i^2)(n^2+(i+1)^2)), maximal at i=0.
        check(defect==radius**2/(n*n+1) and defect>=radius**2/(2*n*n),"lookup")
        lo,hi = a,b
    log.add(s,"B6",radius/n**2,low)


def quantization(log):
    certs = {key:Certificate(key,log) for key in FRAMES}
    check([c.guard for c in certs.values()]==
          [1,Q(4,3),1,2,Q(27,16),Q(4000,2299),1,4],"guard values")
    check(certs["FCC"].guard/certs["BCC"].guard==Q(32,27),"density ratio")
    for s in SEEDS:
        scores = {}
        for key,cert in certs.items():
            for kind,count in (("white",256),("sparse",64)):
                losses = [cert.certify(log,s,kind,i) for i in range(count)]
                mse = sum(losses)/(count*cert.n)
                score = mse**cert.n/cert.volume
                peak = max(losses)
                scores[kind,key] = score
                log.match("quantization",s,kind,key,count,mse,score,peak,peak**cert.n/cert.volume)
        for key,a,b in [("B1","A2","Z2"),("B2","FCC","BCC"),("B3","D4","Z4")]:
            log.add(s,key,scores["white",a],scores["white",b])
        failures = []
        for key in ("loose","BCC"):
            guard = certs[key].guard
            count = sum(768+residue(257,s,"guard",j)>512*guard for j in range(64))
            log.match("guards",s,key,guard,Q(count,64))
            failures.append(Q(count,64))
        log.add(s,"B4",*failures)
        log.add(s,"B5",scores["sparse","A2"]+scores["sparse","FCC"]+scores["sparse","D4"],
                sum(scores["sparse","Z"+str(d)] for d in range(2,5)))
        lookup(log,s)


def norm(x):
    return sum(t*t for t in x)


def kinetic(v):
    x,y,z = v
    return Q(40*x*x+24*y*y+15*z*z,120)


def tangent(v):
    x,y,z = v
    return -Q(3,40)*y*z,Q(5,24)*x*z,-Q(2,15)*x*y


def validate_step(x,y,h,eta):
    m = tuple(Q(a+b,2) for a,b in zip(x,y))
    u = tangent(m)
    check(h>0 and eta>=0 and norm(x)==norm(y),"momentum or step")
    for i,I in enumerate((3,5,8)):
        # Double cross product via the vector triple product identity.
        drag = m[i]*(kinetic(m)-Q(norm(m),I))
        check(y[i]-x[i]==h*u[i]+eta*drag,"field",i)
    check(kinetic(y)==kinetic(x)-2*eta*norm(u),"energy balance")


def point(p,q):
    return Q(2*p*q,p*p+q*q),Q(q*q-p*p,p*p+q*q)


def reference_examples():
    xs = [(6,3,2),(3,6,-2),(2,6,-3),(2,3,-6)]
    for i,(h,k) in enumerate(((Q(40,27),Q(1,6)),(Q(8064,64153),Q(25,42)),
                              (Q(26240,20657),Q(9,82)))):
        validate_step(xs[i],xs[i+1],h,h*k)
    check(kinetic(xs[0])-kinetic(xs[-1])==Q(20,3),"three steps")
    previous = Q(1)
    for j in range(65):
        y,z = point(j+3,2*j+4)
        x = (0,y,z)
        check(norm(x)==1 and Q(6,125)<kinetic(x)-Q(1,8) and kinetic(x)<previous,
              "slow loss",j)
        previous = kinetic(x)


def dynamics(log):
    reference_examples()
    for s in SEEDS:
        m = 8+s
        a,b = point(1,2*m)[::-1]
        def meridian(p,q):
            t,z = point(p,q)
            return a*t,-b*t,z

        def state(run,j):
            if run=="middle":
                p,q = (j+1,m) if j<m else (m,2*m-j-1)
                t,z = point(p,q)
                return 3*t,-5*z,4*t
            if run=="persistent":
                return meridian(m-1,m*2**j)
            if run=="fading":
                return meridian(m*j+2*m-2,2*m*(j+1))
            if run=="free":
                return meridian(m-1,m)
            return (5,Q(1,m),Q(1,m)) if run=="minor" else (Q(1,m),Q(1,m),5)

        retain, end = {}, {}
        for run in ("middle","minor","major","free","persistent","fading"):
            count = 2*m-2 if run in ("middle","minor","major") else 12
            first = last = state(run,0)
            if run=="middle":
                drifts = []
            for j in range(1,count+1):
                row = list(map(exact,log.take("steps",s,run,j)))
                x,y = tuple(row[:3]),tuple(row[3:6])
                h,eta,k,p,e,g,drift = row[6:]
                check(x==last and eta==h*k,"continuity",run,j)
                validate_step(x,y,h,eta)
                check(p==norm(y) and e==kinetic(y) and g==e-p/8,"state")
                check(drift==h*h*kinetic(tangent(x)) and drift>0,"Euler drift")
                check((eta>0)==(run in ("persistent","fading")),"damping")
                if run in ("persistent","fading","middle"):
                    check(y==state(run,j),"parametrisation",run,j)
                else:
                    axis = 2 if run=="major" else 0
                    check(y[axis]==first[axis] and tuple(map(abs,y))==tuple(map(abs,first))
                          and sum(v!=w for v,w in zip(x,y))==1,"control",j)
                if run=="middle":
                    check(e==5 and p==25,"middle level")
                    drifts.append(drift)
                if run=="fading":
                    check(g>Q(6,125) and e<kinetic(x),"stall")
                if run=="persistent":
                    check(25*g<=16*(kinetic(x)-p/8) and e<kinetic(x),"descent")
                last = y
            if run in ("minor","middle","major"):
                axis = ("minor","middle","major").index(run)
                retain[run] = first[axis]*last[axis]/p
            end[run] = g
        check(retain["middle"]<0<min(retain["major"],retain["minor"]),"flip")
        log.add(s,"C1",sum(drifts)/len(drifts),0)
        log.add(s,"C2",retain["middle"],(retain["major"]+retain["minor"])/2)
        log.add(s,"C3",end["persistent"],end["free"])
        log.add(s,"C4",end["fading"],end["persistent"])


def cube(n):
    return set(itertools.product(range(-n,n+1),repeat=3))


def unreachable(support):
    # Intersect the interiors of occupied lines along each axis.
    result = None
    for i in range(3):
        lines = {}
        for c in support:
            lines.setdefault(c[:i]+c[i+1:],[]).append(c[i])
        hidden = {key[:i]+(v,)+key[i:] for key,values in lines.items()
                  for v in range(min(values)+1,max(values))}
        result = hidden if result is None else result & hidden
    return result-support


def misses(support):
    # For each cell propagate all possible plate heights by predecessor recursion.
    for i,sign in itertools.product(range(3),(-1,1)):
        heights = {v:sign*v[i] for v in support}
        active = {}
        for p in sorted(support,key=heights.get):
            bases = {heights[p]}
            for q in active:
                if heights[q]+1==heights[p] and sum(abs(a-b) for a,b in zip(p,q))<=2:
                    bases.update(active[q])
            active[p] = bases
        for h in sorted(set(heights.values())):
            yield {p for p in support if h not in active[p]}


def editing(log):
    center = {(0,0,0)}
    vault = cube(1)-center
    jack = {x for x in cube(2) if sum(map(abs,x))==max(map(abs,x))}
    armed = vault | {x for x in cube(3) if 2<=sum(map(abs,x))==max(map(abs,x))}
    check(tuple(map(len,(vault,jack,armed)))==(26,13,38),"masks")
    shapes = [("vault",vault,vault),("jack",jack,cube(2)),("armed",armed,cube(3)-center)]
    feasible = {}
    for name,target,stock in shapes:
        feasible[name] = list(misses(target))
        # Reconstruct the registered upward scaffold plate by plate.
        support = set()
        for z in sorted({c[2] for c in stock}):
            layer = {(x,y) for x,y,k in stock if k==z}
            if support:
                check(all(any(abs(x-i)+abs(y-j)<=1 for i,j in support)
                          for x,y in layer),"unsupported scaffold")
            support = layer
        check(not (unreachable(target)&stock) and target<=stock,"hybrid",name)
    for s in SEEDS:
        def cost(cells):
            return Q(sum((1+residue(31,s,"size",*p))**2 for p in cells),256)

        def test(name,mode,size,lost,extra):
            value = cost(lost|extra)
            cells = " ".join("%d,%d,%d"%p for p in sorted(lost|extra))
            log.match("edits",s,name,mode,size,len(lost),len(extra),value,cells)
            return value

        empty = set()
        for key,(name,target,stock) in zip(("D1","D2","D3"),shapes):
            lost = min(feasible[name],key=cost)
            extra = unreachable(target)
            added = test(name,"grow",len(target),lost,empty)
            cut = test(name,"prune",len(target),empty,extra)
            both = test(name,"hybrid",len(target),empty,empty)
            if key=="D3":
                log.add(s,key,both,min(added,cut))
            else:
                log.add(s,key,added,cut)
        length,height = 3+s%3,2+s%2
        walk = [(0,0,z) for z in range(height,0,-1)]+[(x,0,0) for x in range(length+1)]
        check(all(sum(abs(a-b) for a,b in zip(v,w))==1 for v,w in itertools.pairwise(walk)),
              "bent path")
        solid = set(itertools.product(range(-1,length),range(-1,2),range(-1,height+2)))-set(walk)
        hidden = unreachable(solid)
        check(hidden==set(walk[:height]),"hidden elbow")
        flood = test("elbow","walk",len(solid),empty,empty)
        straight = test("elbow","prune",len(solid),empty,hidden)
        pot = {v for v in vault if v[2]<1}
        check(not unreachable(pot) and not unreachable(vault-pot),"split")
        split = test("coupled","split",26,empty,empty)
        joined = test("coupled","joint",26,empty,center)
        log.add(s,"D4",flood+split,straight+joined)
        r = (s-1)%8+1
        rest = {(a,b,0) for a,b in itertools.product(range(r),repeat=2)
                if (r-a)**2+(r-b)**2>r*r}
        check(len(rest)==(1,3,5,8,10,14,19,23)[r-1],"corner counts")
        once = test("corner","first",0,empty,rest)
        twice = test("corner","second",0,empty,rest)
        log.add(s,"D5",twice,once)


def statistics(log,specs):
    check(len(log.pairs)==320,"pair count")
    signs = {}
    for s in SEEDS:
        for key,*_ in specs:
            u,v = log.pairs[s,key]
            log.match("pairs",s,key,u,v,v-u)
            signs.setdefault(key,[]).append(v-u)
    results, tails = {}, {}
    for key,values in signs.items():
        left,right,tied = (sum(v>0 for v in values),sum(v<0 for v in values),values.count(0))
        # Direct enumeration of all fair assignments, including the degenerate case.
        n = left+right
        tails[key] = Q(sum(abs(2*w.bit_count()-n)>=abs(left-right) for w in range(1<<n)),1<<n)
        results[key] = (left,right,tied,sum(values)/len(values))
    rejected = left_count = right_count = tie_count = 0
    for key,left,right,forecast in specs:
        p = tails[key]
        # At a tie the first rank is the most restrictive one.
        adj = min(Q(1),max(t*sum(u>=t for u in tails.values()) for t in tails.values() if t<=p))
        flag = int(adj<=Q(1,20))
        log.match("contrasts",key,left,right,forecast,*results[key],p,adj,flag)
        rejected += flag
        w,l,t,_ = results[key]
        left_count += w
        right_count += l
        tie_count += t
        print(key,w,l,t,p,adj,flag)
    print("paired signs",left_count,right_count,tie_count,"Holm rejections",rejected)


def main(folder):
    specs = protocol()
    log = Ledger(folder)
    print("preregistration",KEY)
    phases(log)
    print("phase prefixes verified",COUNTS["phases"])
    quantization(log)
    print("nearest code certificates",COUNTS["blocks"],"radial bounds",COUNTS["lookup"])
    dynamics(log)
    print("midpoint transitions",COUNTS["steps"],"reference steps 3 slow loss states 65")
    editing(log)
    print("output residuals",COUNTS["edits"])
    print("id wins losses ties p holm reject")
    statistics(log,specs)
    log.end()
    print("all",sum(COUNTS.values()),"rows verified")


if __name__=="__main__":
    main(Path(sys.argv[1]) if len(sys.argv)>1 else ROOT)
