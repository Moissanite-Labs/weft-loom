"""Standalone exact checker. Only the registration and CSVs are read as inputs."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
from fractions import Fraction as F
from functools import lru_cache
from hashlib import sha256
from itertools import combinations, permutations
from pathlib import Path
from math import prod, lcm
import csv
import json
import sys

ROOT = Path(__file__).resolve().parent
LOCK = "639afb2fe44bf1c9b6b2c3af4ae7cee22f49567eec55a00f04d16c4cf75a0ce3"
NAMES = "routing critics capacities samplers curvature work games counts discrete response pairs summary".split()


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def serial(x):
    if isinstance(x, (list, tuple)):
        return "|".join(serial(y) for y in x)
    require(type(x) in (str, int, F), type(x))
    return str(x)


class Evidence:
    """Use every field exactly once, including the unpaired examples."""
    def __init__(self, folder):
        require(sorted(f.stem for f in folder.glob("*.csv")) == sorted(NAMES), "file set")
        self.data = {}
        self.counts = {}
        self.cells = 0
        for name in NAMES:
            with (folder / (name + ".csv")).open(encoding="ascii", newline="") as stream:
                reader = csv.reader(stream, strict=True)
                self.data[name] = next(reader), list(reader)
                self.counts[name] = 0

    def row(self, name, **fields):
        header, rows = self.data[name]
        k = self.counts[name]
        require(header == list(fields), f"{name} header")
        require(k < len(rows) and len(rows[k]) == len(header), f"{name} row {k}")
        for column, actual in zip(header, rows[k], strict=True):
            want = serial(fields[column])
            require(actual == want, f"{name} row {k+1} {column} expected {want}, found {actual}")
            self.cells += 1
        self.counts[name] += 1

    def finish(self):
        for name, (_, rows) in self.data.items():
            require(len(rows) == self.counts[name], f"{name} trailing records")
            print(f"{name}.csv {len(rows)} rows verified")
        print(f"{sum(self.counts.values())} records, {self.cells} fields, 0 disagreements")


def choices(seed):
    def get(label, mod):
        key = str(seed) + "/" + label
        return int(sha256(key.encode()).hexdigest(), 16) % mod
    return get


def matching(out, seed, label, c):
    n = len(c)
    indices = tuple(range(n))

    @lru_cache(None)
    def assign(columns):
        if not columns:
            return F(0), ()
        i = n-len(columns)
        options = []
        for j in columns:
            price, rest = assign(tuple(k for k in columns if k != j))
            options.append((price+c[i][j], (j,)+rest))
        return min(options)

    optimum, best = assign(indices)
    free = set(indices)
    g = []
    for i in indices:
        _, j = min((c[i][x], x) for x in free)
        free.remove(j)
        g.append(j)
    value = sum(c[i][j] for i, j in enumerate(g))
    local, local_cost, moves = tuple(g), value, 0
    def gaps(p):
        return {(i,j): c[i][p[j]]-c[i][p[i]]+c[j][p[i]]-c[j][p[j]]
                for i, j in combinations(indices, 2)}
    while min(gaps(local).values()) < 0:
        change, local = min((delta, tuple(local[j if x == i else i if x == j else x]
                                          for x in indices))
                            for (i,j), delta in gaps(local).items())
        local_cost += change
        moves += 1
    # Minimum simple paths certify the chosen normalisation of the price vector.
    price = [F(0)]*n
    for length in range(2, n+1):
        for path in permutations(indices, length):
            dist = sum(c[i][best[j]]-c[i][best[i]] for i, j in zip(path[:-1], path[1:], strict=True))
            last = best[path[-1]]
            price[last] = min(price[last], dist)
    u = [min(c[i][j]-price[j] for j in indices) for i in indices]
    require(sum(u)+sum(price) == optimum, "duality")
    for size in range(2, n+1):
        for path in permutations(indices, size):
            delta = sum(c[i][best[path[(k+1) % size]]]-c[i][best[i]] for k, i in enumerate(path))
            require(delta >= 0, "negative rerouting cycle")
    ds = list(gaps(local if label == "batch" else indices).values())
    if label != "batch":
        require(min(ds) > 0 and best == (1,2,0) and optimum < sum(c[i][i] for i in indices), "trap")
    if label == "cycle":
        require(tuple(g) == indices == local, "serial assignment")
    out.row("routing", seed=seed, case=label, costs=c, greedy=g, local=local, moves=moves,
            optimal=best, greedy_cost=value, local_cost=local_cost, optimum=optimum,
            swap_gaps=ds, row_prices=u, column_prices=price)
    return optimum, value if label == "batch" else local_cost


def transport(out, seed, pick, results):
    costs = [[F(pick("b"+str(i)+str(j), 31), 7) for j in range(4)] for i in range(4)]
    results["batch"] = matching(out, seed, "batch", costs)
    trap = []
    for i in range(3):
        row = [0]*3
        row[i], row[i-1] = 1, 3+pick("p"+str(i), 3)
        trap.append([F(1+pick("scale", 7), 3)*(x+2*j+pick("r"+str(i), 5))
                     for j, x in enumerate(row)])
    results["cycle"] = matching(out, seed, "cycle", trap)
    a, b = pick("a", 5)+1, pick("b", 5)+1
    for label, x, y, z in [("distance", a, b, a+b), ("squared", a*a, b*b, (a+b)**2)]:
        two, one = z, x+y
        u, v, f = [0,y-z,-z], [0,x,z], [one,y,0]
        c = [[0,x,z],[x,0,y],[z,y,0]]
        require(all(u[i]+v[j] <= c[i][j] and f[i]-f[j] <= c[i][j]
                    for i in range(3) for j in range(3)), "critic")
        require(z-one == (2*a*b if label == "squared" else 0), "gap")
        results[label] = two, one
        out.row("critics", seed=seed, cost=label, a=a, b=b, primal=z,
                row_prices=u, column_prices=v, potential=f, dual=two, single=one)
    u, v = F(pick("u", 5)+1, 7), F(pick("v", 5)+1, 7)
    costs = [F(pick("e"+str(i//2)+str(i%2), 17), 3) for i in range(4)]
    lo, hi = u*(costs[1]+costs[2]), u*(costs[0]+costs[3])
    out.row("capacities", seed=seed, u=u, v=v, hard_left=v, hard_right=u, split=0,
            equal_costs=costs, endpoint0=lo, midpoint=(lo+hi)/2, endpoint1=hi, best_pair=min(lo, hi))
    results["forced"], results["equal"] = (0, min(u,v)), (min(lo, hi), min(lo, hi))


def det(m):
    if len(m) == 1:
        return m[0][0]
    return sum((-1)**j * x * det([r[:j]+r[j+1:] for r in m[1:]])
               for j, x in enumerate(m[0]) if x)


def walk(kernel, weights):
    """Integer matrix powers, plus a different gauge and Cramer's rule for Poisson."""
    ix = range(len(weights))
    H = sum(weights)
    den = lcm(*(x.denominator for row in kernel for x in row))
    K = [[int(x*den) for x in row] for row in kernel]
    require(all(sum(K[i]) == den and min(K[i]) >= 0 and
                sum(weights[j]*K[j][i] for j in ix) == den*weights[i] for i in ix), "target")
    a = sum(weights[i]*i for i in ix)
    f = [i*H-a for i in ix]
    mat = [[den*int(i == j)-K[i][j] for j in ix] for i in ix]
    mat[0] = weights
    rhs = [0]+[den*x for x in f[1:]]
    divisor = det(mat)
    g = [F(det([r[:j]+[y]+r[j+1:] for r, y in zip(mat, rhs, strict=True)]), H*divisor) for j in ix]
    var = F(sum(weights[i]*f[i]**2 for i in ix), H**3)
    # Lag via squared one-step differences, asymptotic variance via martingale increments.
    jump = F(sum(weights[i]*K[i][j]*(i-j)**2 for i in ix for j in ix), H*den)
    lag = 1-jump/(2*var)
    avar = sum(weights[i]*K[i][j]*(g[j]-g[i]+F(f[i], H))**2 for i in ix for j in ix)/(H*den)
    rows = [[int(i == j) for j in ix] for i in ix]
    scale, before = 1, None
    for step in range(501):
        # Total variation is the sum of the positive parts.
        tv = F(max(sum(max(0, H*r[j]-scale*weights[j]) for j in ix) for r in rows), scale*H)
        if tv <= F(1, 4):
            require(before is not None and before > F(1,4), "time")
            return lag, var, g, avar, avar/var, step, before, tv
        before = tv
        rows = [[sum(x*K[i][j] for i, x in enumerate(row)) for j in ix] for row in rows]
        scale *= den
    raise ValueError("time")


def samplers(out, seed, pick, results):
    graphs = {"ring": ("01 12 23 34 40", [5]), "loops": ("01 12 20 03 34 40", [3,3]),
              "square": ("01 12 23 30", [4]), "tree": ("01 12 13 34", [])}
    accum = {"variance": [F(0),F(0)], "mixing": [F(0),F(0)], "lag": [F(0),F(0)]}
    for graph, (arcs, sizes) in graphs.items():
        edges = [tuple(map(int, s)) for s in arcs.split()]
        ix = range(max(max(e) for e in edges)+1)
        h = [pick(graph+"h"+str(i),4)+7 for i in ix]
        H = sum(h)
        pi = [F(x, H) for x in h]
        c = [3+pick(graph+"c"+str(e),4) for e in range(len(edges))]
        require(all(sum(c[k] for k, e in enumerate(edges) if i in e) <= 28 for i in ix), "proposal")
        arms = []
        for arm, method in enumerate(("driven","balanced")):
            # Entries are stored here in units of 1/(4H) of stationary mass.
            flow = [[0]*len(ix) for _ in ix]
            odds, J, A = [], [], []
            S = low = high = F(0)
            for e, (i,j) in enumerate(edges):
                l = int(graph == "loops" and e >= 3)
                b = 0 if arm or not sizes else 1+pick(graph+"d"+str(l), 2)
                x, y = c[e]+b, c[e]-b
                require(y > 0, "reverse jump")
                flow[i][j], flow[j][i] = x, y
                J.append(F(b, 2*H))
                A.append(F(c[e], 2*H))
                odds.append(F(x, y))
                S += F(b*b, H*c[e])
                # The two log factors are c/y and x/c.
                low += J[-1]*(F(2*b, c[e]+y)+F(2*b, x+c[e]))
                high += J[-1]*(F(b, y)+F(b, c[e]))
            for i in ix:
                flow[i][i] = 4*h[i]-sum(flow[i])
            p = [[F(x, 4*h[i]) for x in flow[i]] for i in ix]
            require(all(sum(row) == 1 and row[i] > 0 for i, row in enumerate(p)), "holding")
            ratios = []
            start = 0
            for size in sizes:
                ratios.append(prod(odds[start:start+size]))
                start += size
            if sizes and not arm:
                require(0 < S < low <= high and min(ratios) > 1, "entropy")
            else:
                require(S == low == high == 0, "balance")
            lag, var, g, av, norm, tm, prev, tv = walk(p, h)
            arms.append((norm, tm, lag))
            out.row("samplers", seed=seed, graph=graph, method=method, pi=pi, kernel=p, J=J, A=A,
                    odds=odds, cycle_ratios=ratios, triangles=2 if graph=="loops" else 0, S=S,
                    sigma_lower=low, sigma_upper=high, lag=lag, feature_var=var, solution=g,
                    avar=av, normalised=norm, mixing=tm, tv_prev=prev, tv=tv)
            if sizes:
                for metric, x in zip(accum, arms[-1], strict=True):
                    accum[metric][arm] += F(x,3)
        require(arms[0][2] == arms[1][2], "lag changed")
        if not sizes:
            require(arms[0] == arms[1], "tree")
            results["tree"] = arms[0][0], arms[1][0]
    results.update(accum)


def curvature(out, seed, label, L, q, x, t):
    a, b = 1-q*t, 1/(1+q*t)
    start = F(q*x*x, 2)
    e, y = start*a*a, start*b*b
    # The exact change in energy plus the movement penalty at a stationary root.
    margin = (q+1/t)*(x*(1-b))**2/2
    require((margin < 0) == (q < 0), "margin")
    out.row("curvature", seed=seed, axis=label, L=L, curvature=q, t=t, x=x,
            start=start, explicit=a*x, implicit=b*x, explicit_energy=e, implicit_energy=y,
            explicit4=x*a**4, implicit4=x*b**4, margin=margin)
    return y, e if q > 0 else start


def evolution(out, seed, pick, results):
    L, r, s = pick("L", 7)+2, pick("r",5)+1, pick("s",5)+1
    for i, name in enumerate(["below","wall","above"], 1):
        results[name] = curvature(out, seed, "top", L, L, r, F(i,L))
        low = curvature(out, seed, "lower", L, F(L,2), r, F(i,L))
        if i == 2:
            results["orthogonal"] = low
    results["concave"] = curvature(out, seed, "concave", 0, -1, 2*r, F(3))
    for game in ("rotation", "potential", "mixed"):
        a, b = int(game != "rotation"), int(game != "potential")
        u, v, area = F(a*r*r,2), F(a*s*s,2), b*r*s
        edges = [u, v+area, area-u, -v]
        curl = F(area,2)
        grad = [x-curl for x in edges]
        require(sum(grad) == 0, "gradient loop")
        out.row("work", seed=seed, game=game, r=r, s=s, edges=edges,
                potential=[0,grad[0],u+v,v+curl], gradient=grad, circulation=[curl]*4,
                loop=2*area, total_sq=2*sum(x*x for x in edges), grad_sq=2*sum(x*x for x in grad),
                curl_sq=8*curl**2, cross=0)
        cases = [("grid", F(i,2)) for i in range(1,4)]
        if game != "mixed":
            cases.append(("paired", F(pick("rot" if b else "pot", 3)+1, 4 if b else 2)))
        for kind, t in cases:
            # Identify the plane with complex numbers, compute fourth powers in closed form.
            def endpoint(x, y):
                real, imag = x**4-6*x*x*y*y+y**4, 4*x*y*(x*x-y*y)
                return (r*real-s*imag, r*imag+s*real), (r*r+s*s)*(x*x+y*y)**4
            x, y = a*t, b*t
            gd, g2 = endpoint(1-x, -y)
            eg, e2 = endpoint(1-x+x*x-y*y, 2*x*y-y)
            den = (1+x)**2+y*y
            prox, p2 = endpoint((1+x)/den, -y/den)
            out.row("games", seed=seed, game=game, test=kind, t=t, start=(r,s), gd=gd,
                    eg=eg, implicit=prox, turn4=(r,s), gd_sq=g2, eg_sq=e2, implicit_sq=p2)
            if kind == "paired":
                results[game] = e2, g2


def precision(out, seed, rates, d, k, a, b, results):
    # For a directed jump count take raw first and second moments from both rates.
    totals = [2*z+d for z in rates]
    A = [F(t,3) for t in totals]
    weights = [F(d,t) for t in totals]
    S = F(2*d,3)*sum(weights)
    scores = []
    for name, w in zip(["optimal","unit","edge","blind"],
                       [weights,[1,1,1],[1,0,0],[1,-1,0]], strict=True):
        m = sum(F((z+d)*x-z*x, 3) for z, x in zip(rates, w, strict=True))
        V = sum(F((z+d)*x*x+z*x*x, 3) for z, x in zip(rates, w, strict=True))
        score = V*S/(m*m) if m else "undefined"
        require(V > 0 and S > 0 and (m == 0) == (name == "blind"), "blind count")
        scores.append(score)
        out.row("counts", seed=seed, estimator=name, reverse=rates, drive=d, J=[F(d,3)]*3,
                A=A, weights=w, mean=m, variance=V, S=S, product=score)
    require(scores[0] == 2 and scores[2] > 2 and
            (scores[1] == 2 if seed == "fixed" else scores[1] > 2), "weight ordering")
    results["weight"] = scores[:2]
    back = F(1, 1+k*k)
    m, V = 1-2*back, 4*(1-back)*back
    limit = F(8*k*k, (k*k+1)*(k+1))
    require(2*V < limit <= F(9,5), "step")
    out.row("discrete", seed=seed, k=k, ahead=1-back, back=back, mean=m, variance=V, S=2*m*m,
            sigma_upper=2*m*(k-1), algebraic=2*V, entropy_upper=limit)
    results["step"] = limit, 2
    for mode in ("driven","balanced"):
        x, y = (F(a,3),F(b,3)) if mode == "driven" else (F(a+b,6),)*2
        total = x+y
        mat = [[total,-y,-x],[-x,total,-y],[-y,-x,total]]
        # Schur complement after eliminating the third terminal.
        red = [[mat[i][j]-mat[i][2]*mat[2][j]/total for j in range(2)] for i in range(2)]
        require(red[0][1] == red[1][0] and red[0][0] == red[1][1], "two-port symmetry")
        if seed == "fixed" and mode == "driven":
            require(red[0][1] == F(-7,9), "fixed cross")
        for M in (mat, red):
            out.row("response", seed=seed, mode=mode, ports=len(M), forward=3*x, reverse=3*y,
                    matrix=M, cross01=M[0][1], cross10=M[1][0], gap=abs(M[0][1]-M[1][0]))
    results["terminals"] = F(a-b,3), 0


@lru_cache(None)
def null_counts(n):
    # Number of fair sign strings producing each possible net difference.
    if n == 0:
        return {0: 1}
    old = null_counts(n-1)
    return {x: old.get(x+1, 0)+old.get(x-1, 0) for x in range(-n, n+1, 2)}


def inference(out, scores):
    details = {}
    for key, observations in scores.items():
        win = sum(x > 0 for x in observations)
        loss = sum(x < 0 for x in observations)
        counts = null_counts(win+loss)
        tail = sum(count for gap, count in counts.items() if abs(gap) >= abs(win-loss))
        details[key] = win, loss, F(tail, sum(counts.values()))
    order = sorted(scores, key=lambda key: details[key][-1])
    for key, (w, l, p) in details.items():
        r = 1+order.index(key)
        adjusted = min(F(1), max(details[order[i]][-1]*(20-i) for i in range(r)))
        out.row("summary", contrast=key, wins=w, ties=16-w-l, losses=l,
                mean_score=F(sum(scores[key]),16), p=p, rank=r, holm=adjusted,
                reject=int(adjusted <= F(1,20)))


def main(folder):
    file = ROOT / "PREREGISTRATION.json"
    require(sha256(file.read_bytes()).hexdigest() == LOCK, "design digest")
    require((ROOT / "PREREGISTRATION.sha256").read_text() == LOCK+"  "+file.name+"\n", "lock")
    reg = json.loads(file.read_bytes())
    require(reg["seeds"] == list(range(101,117)), "seeds")
    out = Evidence(folder)
    matching(out, "fixed", "base", [[1,0,3],[3,1,0],[0,3,1]])
    curvature(out, "fixed", "concave", 0, -1, 2, F(3))
    precision(out, "fixed", [1]*3, 1, 3, 2, 1, {})
    scores = {row[0]: [] for row in reg["contrasts"]}
    require(len(scores) == 20, "family size")
    for seed in reg["seeds"]:
        results = {}
        pick = choices(seed)
        transport(out, seed, pick, results)
        samplers(out, seed, pick, results)
        evolution(out, seed, pick, results)
        b = 1+pick("back",3)
        precision(out, seed, [i+1+pick("noise"+str(i), 2) for i in range(3)], 1+pick("drive",3),
                  3+pick("odds",4), b+1+pick("push",3), b, results)
        require(results.keys() == scores.keys(), "contrast names")
        for name, _, _, direction, _ in reg["contrasts"]:
            x, y = results[name]
            z = {"max":1, "min":-1}[direction] * (x-y)
            scores[name].append(z)
            out.row("pairs", seed=seed, contrast=name, first=x, second=y, score=z)
    inference(out, scores)
    print("Independent rational replay")
    print("Registration SHA256", LOCK)
    out.finish()
    print("16 paired seeds, 20 contrasts, exact conditional signs and Holm correction verified")


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT)
