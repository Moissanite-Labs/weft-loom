"""Run the locked, integer and rational, paired experiment."""
import csv
import hashlib
import itertools as it
import json
import math
import sys
from fractions import Fraction as F
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LOCK = "52f24835b3de8a39310162b348b9e73ae9a9434e5914cfdd9d8f8202709d0343"


def require(ok, context):
    if not ok:
        raise ValueError(context)


def plan():
    raw = (ROOT / "PREREGISTRATION.json").read_bytes()
    require(hashlib.sha256(raw).hexdigest() == LOCK, "plan changed")
    require((ROOT / "PREREGISTRATION.sha256").read_bytes() ==
            (LOCK + "  PREREGISTRATION.json\n").encode(), "plan checksum")
    return json.loads(raw)


def draw(s, tag, *indices):
    key = ":".join(map(str, (s, tag, *indices))).encode("ascii")
    return int.from_bytes(hashlib.sha256(key).digest(), "big")


class Tables:
    def __init__(self):
        self.data = {}

    def add(self, name, **fields):
        columns, rows = self.data.setdefault(name, (tuple(fields), []))
        require(columns == tuple(fields), name)
        rows.append(tuple(fields.values()))

    def save(self, folder):
        folder.mkdir(parents=True, exist_ok=True)
        for name, (columns, rows) in sorted(self.data.items()):
            with (folder / (name + ".csv")).open("w", newline="", encoding="ascii") as f:
                writer = csv.writer(f, lineterminator="\n")
                writer.writerow(columns)
                writer.writerows(rows)
            print(name, len(rows))


def phase(s, out):
    a, b = 0, 1
    for _ in range(14 + s):
        a, b = b, a + b
    horizon = s + 16
    online = {}
    jump = {}
    for method, (p, q) in dict(gold=(a, b), short=(3, 8), root=(408, 985),
                                fixed=(1, 32), known=(1, horizon)).items():
        total = mass = 0
        for n in range(2, horizon + 1):
            if method == "known" and n != horizon:
                continue
            pts = sorted(k * p % q for k in range(n))
            gaps = [y - x for x, y in zip(pts, pts[1:] + [q])]
            lo, hi = min(gaps), max(gaps)
            mse = F(sum(g**3 for g in gaps), 12 * q**3)
            loss = 12 * n**2 * mse
            w = 1 + draw(s, "phase", n) % 8
            total += w * loss
            mass += w
            miss = min(F(k * min(k*p % q, -k*p % q), q) for k in range(1, n))
            out.add("phases", seed=s, method=method, n=n, step=F(p, q), weight=w,
                    low=F(lo, q), high=F(hi, q), kinds=len(set(gaps)),
                    collisions=gaps.count(0), min_return=miss, mse=mse, score=loss)
            if method == "gold" and n in (8, 9):
                jump[n] = F(hi, lo)
        online[method] = total / mass
        if method == "gold":
            final = loss
    return [(online["gold"], online[x]) for x in ("short", "root", "fixed")] + [
        (final, online["known"]), (jump[9], jump[8])]


def constant(d, diag, other):
    return tuple(tuple(diag if i == j else other for j in range(d)) for i in range(d))


GRAM = dict(Z2=constant(2, 1, 0), A2=constant(2, 2, 1),
            Z3=constant(3, 1, 0), FCC=constant(3, 2, 1),
            BCC=constant(3, 3, -1), loose=constant(3, 20, 9),
            Z4=constant(4, 1, 0),
            D4=((2,-1,0,0),(-1,2,-1,-1),(0,-1,2,0),(0,-1,0,2)))


def dot(x, y):
    return sum(a*b for a, b in zip(x, y, strict=True))


def decompose(g):
    d = len(g)
    u = [[F(0)] * d for _ in g]
    diag = []
    for i in range(d):
        for j in range(i, d):
            v = g[i][j] - sum(diag[k]*u[k][i]*u[k][j] for k in range(i))
            if i == j:
                require(v > 0, "positive pivot")
                diag.append(F(v))
            u[i][j] = v / diag[i]
    return diag, u


def scale(det, d):
    lo, hi = 0, 10001
    while lo + 1 < hi:
        m = (lo + hi) // 2
        if m**(2*d) * det <= 10000**(2*d):
            lo = m
        else:
            hi = m
    return F(lo, 10000)


def whitening(v):
    # Sum of squared coefficients equals 1/v, including the small remainder.
    n = 10000**2 * v.numerator * v.denominator
    f = []
    while n:
        a = math.isqrt(n)
        f.append(F(a, 256*10000*v.numerator))
        n -= a*a
    return f


class Lattice:
    def __init__(self, name, g, out):
        self.name = name
        self.d = d = len(g)
        diag, u = decompose(g)
        self.det = math.prod(diag)
        self.c = scale(self.det, d)
        self.volume2 = self.det * self.c**(2*d)
        # Compute in a single integer frame for all blocks.
        f = list(map(whitening, diag))
        basis = [[self.c*x for x in row] for row in u]
        self.unit = t = math.lcm(*(x.denominator for row in f+basis for x in row))
        self.f = [[int(t*x) for x in row] for row in f]
        self.b = [[int(t*x) for x in row] for row in basis]
        den = math.lcm(*(v.denominator for v in diag))
        self.w = [int(v*den) for v in diag]
        self.den = t*t*den
        lengths = [sum(a*dot(row, x) for a, row in zip(x, g))
                   for x in it.product(range(-2, 3), repeat=d) if any(x)]
        m = min(lengths)
        self.guard = F(m**d, self.det)
        out.add("packing", lattice=name, dim=d, determinant=self.det, m=m,
                contacts=lengths.count(m), density2=self.guard / 4**d,
                vs_cubic=self.guard, scale=self.c, volume2=self.volume2)

    def nearest(self, y):
        # Descend the triangular basis. A partial sum bounds all descendants.
        d, b, w = self.d, self.b, self.w
        z = [0]*d
        best = sum(a*v*v for a, v in zip(w, y))
        winner = tuple(z)

        def search(i, cost):
            nonlocal best, winner
            if i < 0:
                best, winner = min((best, winner), (cost, tuple(z)))
                return
            r = y[i] - sum(b[i][j]*z[j] for j in range(i+1, d))
            h = b[i][i]
            for start, direction in ((r//h, -1), (r//h+1, 1)):
                v = start
                while (next_cost := cost + w[i]*(r-h*v)**2) <= best:
                    z[i] = v
                    search(i-1, next_cost)
                    v += direction
        search(d-1, 0)
        return winner, best

    def run(self, s, kind, noise, out):
        errors = []
        for k, sample in enumerate(noise):
            y = [sum(a*z for a, z in zip(row, draws)) for row, draws in zip(self.f, sample)]
            winner, error = self.nearest(y)
            errors.append(error)
            out.add("blocks", seed=s, kind=kind, lattice=self.name, block=k,
                    code=" ".join(map(str, winner)), squared=F(error, self.den))
        mse = F(sum(errors), len(errors)*self.d*self.den)
        peak = F(max(errors), self.den)
        score = mse**self.d / self.volume2
        out.add("quantization", seed=s, kind=kind, lattice=self.name, count=len(errors),
                mse=mse, normalized=score, peak=peak, peak_normalized=peak**self.d / self.volume2)
        return score


def lookup(s, out):
    radius = F(16+s, 16)
    unit = 2**64
    low = high = unit
    for depth in range(1, 2+(s-1)%8):
        # 1 - sqrt(1-t/2) is increasing.
        lo_sq, hi_sq = (2*unit-high)*unit//2, (2*unit-low)*unit//2
        low, high = unit-1-math.isqrt(hi_sq-1), unit-math.isqrt(lo_sq)
        n = 2**depth
        pts = [(F(n*n-i*i, n*n+i*i), F(2*i*n, n*n+i*i)) for i in range(n+1)]
        defect = max(1-((x+u)**2+(y+v)**2)/4 for (x,y),(u,v) in it.pairwise(pts))
        floor = radius / n**2
        lower, upper = radius * low / unit, radius * high / unit
        out.add("lookup", seed=s, k=depth, radius=radius, floor=floor,
                lower=lower, upper=upper, table_defect=radius**2*defect)
    return floor, lower


def quantization(s, books, out):
    scores = {}
    for d in (2, 3, 4):
        group = [book for book in books.values() if book.d == d]
        width = [max(len(book.f[i]) for book in group) for i in range(d)]
        white = [[[draw(s, "white", d, k, i, j) % 2049 - 1024 for j in range(width[i])]
                  for i in range(d)] for k in range(256)]
        sparse = [[[(1+draw(s,"axis",d,k)%5)*256+draw(s,"jitter",d,k)%17-8]] +
                  [[0]]*(d-1) for k in range(64)]
        for book in group:
            for kind, data in (("white", white), ("sparse", sparse)):
                scores[kind, book.name] = book.run(s, kind, data, out)
    q = [F(768+draw(s, "guard", i)%257, 512) for i in range(64)]
    failures = {}
    for key in ("loose", "BCC"):
        rate = F(sum(probe > books[key].guard for probe in q), len(q))
        failures[key] = rate
        out.add("guards", seed=s, lattice=key, threshold=books[key].guard, failure_rate=rate)
    return [(scores["white", a], scores["white", b])
            for a,b in (("A2","Z2"), ("FCC","BCC"), ("D4","Z4"))] + [
                (failures["loose"], failures["BCC"]),
                tuple(sum(scores["sparse", key] for key in names)
                      for names in (("A2","FCC","D4"), ("Z2","Z3","Z4"))), lookup(s, out)]


def cross(x, y):
    a,b,c = x
    u,v,w = y
    return b*w-c*v, c*u-a*w, a*v-b*u


def spin(x):
    return tuple(F(a, i) for a,i in zip(x, (3,5,8)))


def energy(x):
    return dot(x, spin(x))


def gap(x):
    return energy(x)-F(dot(x,x), 8)


def transition(x, y):
    mid = tuple(F(a+b,2) for a,b in zip(x,y))
    delta = tuple(b-a for a,b in zip(x,y))
    e = cross(mid, spin(mid))
    drag = cross(mid, e)
    h = dot(delta,e)/dot(e,e)
    eta = dot(delta,drag)/dot(drag,drag)
    require(h > 0 and eta >= 0, ("time or damping", x, y))
    require(all(v == h*a + eta*b for v,a,b in zip(delta,e,drag)), "midpoint equation")
    require(dot(x,x) == dot(y,y) and energy(x)-energy(y) == 2*eta*dot(e,e), "balance")
    return h, eta


def control(x, axis, steps):
    path = [x]
    for _ in range(steps):
        for j in range(3):
            if j == axis:
                continue
            y = tuple(-a if i == j else a for i,a in enumerate(x))
            mid = tuple(F(a+b,2) for a,b in zip(x,y))
            if cross(mid,spin(mid))[j] * (y[j]-x[j]) > 0:
                path.append(y)
                x = y
                break
        else:
            raise ValueError("no forward transverse step")
    return path


def circle(t):
    return 2*t/(1+t*t), (t*t-1)/(1+t*t)


def dynamics(s, out):
    m = 8+s
    times = [F(j,m) for j in range(1,m+1)]+[F(m,j) for j in range(m-1,0,-1)]
    flip = [(3*b,5*t,4*b) for b,t in map(circle,times)]
    count = len(flip)-1
    e = F(1,m)
    a, b = F(4*m*m-1,4*m*m+1), F(4*m,4*m*m+1)
    start = 1-e

    def damp(t):
        u,v = circle(t)
        return a*u,-b*u,-v

    paths = dict(middle=flip, minor=control((5,e,e),0,count),
                 major=control((e,e,5),2,count), free=control(damp(start),0,12),
                 persistent=[damp(start/2**j) for j in range(13)],
                 fading=[damp(F(1,2)+(start-F(1,2))/(j+1)) for j in range(13)])
    retention = {}
    explicit = midpoint = 0
    for name, path in paths.items():
        if name in ("minor","middle","major"):
            i = ("minor","middle","major").index(name)
            retention[name] = F(path[0][i]*path[-1][i], dot(path[0],path[0]))
        for j,(x,y) in enumerate(it.pairwise(path)):
            h, eta = transition(x,y)
            require((eta > 0) == (name in ("persistent","fading")), name)
            trial = tuple(v+h*w for v,w in zip(x,cross(x, spin(x))))
            drift = energy(trial)-energy(x)
            if name == "middle":
                explicit += drift
                midpoint += energy(y)-energy(x)
            out.add("steps", seed=s, run=name, step=j+1, x=x[0], y=x[1], z=x[2],
                    next_x=y[0], next_y=y[1], next_z=y[2], h=h, eta=eta, kappa=eta/h,
                    momentum=dot(y,y), energy=energy(y), excess=gap(y), euler_drift=drift)
    p = gap(paths["persistent"][-1])
    return [(explicit/count, midpoint/count),
            (retention["middle"], (retention["minor"]+retention["major"])/2),
            (p, gap(paths["free"][-1])), (gap(paths["fading"][-1]), p)]


DIRS = tuple(it.product(range(3), (-1,1)))


def step(c, i, sign):
    return tuple(x + (sign if j == i else 0) for j,x in enumerate(c))


def grow(target, i, sign, base):
    # The largest supported subset for this direction and base.
    made = set()
    for c in sorted(target, key=lambda p: sign*p[i]):
        if sign*c[i] == base:
            made.add(c)
        elif sign*c[i] > base:
            below = step(c,i,-sign)
            if below in made or any(step(below,j,r) in made for j,r in DIRS if j != i):
                made.add(c)
    return made


def prune(stock, target):
    extra = set()
    for c in stock-target:
        for i,sign in DIRS:
            p = step(c,i,sign)
            while p in stock and p not in target:
                p = step(p,i,sign)
            if p not in target:
                break
        else:
            extra.add(c)
    return target | extra


def flood(stock, target):
    todo = [p for p in stock-target if any(step(p,*d) not in stock for d in DIRS)]
    left = stock.copy()
    while todo:
        p = todo.pop()
        if p in left and p not in target:
            left.remove(p)
            todo.extend(step(p,*d) for d in DIRS)
    return left


def corner_pass(r, protected):
    # The measured window is [0,r)^2. More distant centres cannot touch it.
    disc = [(i,j) for i,j in it.product(range(-r,r+1), repeat=2) if i*i+j*j <= r*r]
    left = set(it.product(range(r), repeat=2))
    for x,y in it.product(range(r,2*r), repeat=2):
        cut = {(x+i,y+j) for i,j in disc}
        if cut.isdisjoint(protected):
            left.difference_update(cut)
    return left


def editing(s, out):
    def weight(p):
        return (-1)**(draw(s,"weight",*p)%2) * (1+draw(s,"size",*p)%31)

    box = lambda r: set(it.product(range(-r,r+1),repeat=3))
    origin = {(0,0,0)}
    vault = box(1)-origin
    jack = {p for p in box(2) if p.count(0) >= 2}
    armed = vault | {p for p in box(3)-box(1) if p.count(0) >= 2}
    cache = {p:weight(p) for p in box(3)}

    def score(name, method, target, result):
        # Each insertion adds w e_(x,y) e_z^T. Probe the matrix with every e_z.
        diff = {}
        for sign, support in ((1,result),(-1,target)):
            for x,y,z in support:
                p = x,y,z
                if p not in cache:
                    cache[p] = weight(p)
                col = diff.setdefault(z,{})
                col[x,y] = col.get((x,y),0)+sign*cache[p]
        loss = F(sum(v*v for col in diff.values() for v in col.values()),256)
        out.add("edits", seed=s, target=name, method=method, size=len(target),
                missing=len(target-result), excess=len(result-target), loss=loss,
                residual=" ".join(",".join(map(str,p)) for p in sorted(target ^ result)))
        return loss

    pairs = []
    for name,target,r in (("vault",vault,1),("jack",jack,2),("armed",armed,3)):
        stock = box(r)
        choices = [grow(target,i,sign,h) for i,sign in DIRS for h in range(-r,r+1)]
        best = max(choices, key=lambda mask: sum(cache[p]**2 for p in mask))
        add = score(name,"grow",target,best)
        cut = score(name,"prune",target,prune(stock,target))
        scaffold = dict(vault=vault,jack=stock,armed=stock-origin)[name]
        require(grow(scaffold,2,1,-r) == scaffold, "unsupported scaffold")
        # Test clearance through the bounding box, including the pre-existing void.
        hybrid = score(name,"hybrid",target,prune(stock,target) & scaffold)
        pairs.append((hybrid,min(add,cut)) if name=="armed" else (add,cut))

    l,h = 3+s%3,2+s%2
    stock = set(it.product(range(-1,l),range(-1,2),range(-1,h+2)))
    elbow = stock - {(x,0,0) for x in range(l)} - {(0,0,z) for z in range(h+1)}
    bent = score("elbow","walk",elbow,flood(stock,elbow))
    straight = score("elbow","prune",elbow,prune(stock,elbow))
    pot,lid = ({p for p in vault if p[2]<=0}, {p for p in vault if p[2]==1})
    split = score("coupled","split",vault,prune(box(1),pot) | prune(box(1),lid))
    joint = score("coupled","joint",vault,prune(box(1),vault))
    pairs.append((bent+split,straight+joint))

    r = 1+(s-1)%8
    left = set()
    losses = []
    for method in ("first","second"):
        left = corner_pass(r,left)
        losses.append(score("corner",method,set(),{(x,y,0) for x,y in left}))
    return pairs + [tuple(reversed(losses))]


def analyse(observations, specs, out):
    tests = []
    for key, left, right, forecast in specs:
        diffs = observations[key]
        w = sum(x>0 for x in diffs)
        l = sum(x<0 for x in diffs)
        n = w+l
        p = min(F(1), F(2*sum(math.comb(n,j) for j in range(min(w,l)+1)),2**n))
        tests.append(dict(id=key,left=left,right=right,forecast=forecast,wins=w,losses=l,
                          ties=len(diffs)-n,mean_effect=sum(diffs,F(0))/len(diffs),p=p))
    adj = F(0)
    for i,row in enumerate(sorted(tests,key=lambda r:(r["p"],r["id"]))):
        adj = max(adj,min(F(1),(len(tests)-i)*row["p"]))
        row.update(holm=adj,reject=int(adj<=F(1,20)))
    for row in tests:
        out.add("contrasts",**row)


def main(folder):
    protocol = plan()
    out = Tables()
    books = {name:Lattice(name,g,out) for name,g in GRAM.items()}
    specs = protocol["contrasts"]
    observations = {key:[] for key,*_ in specs}
    for seed in protocol["seeds"]:
        pairs = (phase(seed,out)+quantization(seed,books,out)+
                 dynamics(seed,out)+editing(seed,out))
        for (key,*_), (a,b) in zip(specs,pairs,strict=True):
            out.add("pairs",seed=seed,id=key,left=a,right=b,effect=b-a)
            observations[key].append(b-a)
    analyse(observations,specs,out)
    out.save(folder)


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv)>1 else ROOT)
