"""Generate the frozen paired experiments with rational arithmetic."""
import csv
import hashlib
import json
import math
import sys
from fractions import Fraction as F
from itertools import combinations, product
from pathlib import Path
from random import Random

HERE = Path(__file__).resolve().parent
LOCK = "78ad492c29646b1da2c71288c2ffb75197c497e930b8937fbb6ed8a3d13deb83"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def protocol():
    payload = (HERE / "PREREGISTRATION.json").read_bytes()
    require(hashlib.sha256(payload).hexdigest() == LOCK, "changed protocol")
    require((HERE / "PREREGISTRATION.sha256").read_text() ==
            LOCK + "  PREREGISTRATION.json\n", "changed lock")
    return json.loads(payload)


def pack(row):
    return " ".join(map(str, row))


def dot(a, b):
    return sum((x*y for x, y in zip(a, b, strict=True)), F(0))


def trans(a):
    return list(zip(*a, strict=True))


def rref(matrix, width=None):
    a = [list(map(F, row)) for row in matrix]
    pivots = []
    for j in range(len(a[0]) if width is None else width):
        k = len(pivots)
        i = next((i for i in range(k, len(a)) if a[i][j]), None)
        if i is None:
            continue
        a[i], a[k] = a[k], a[i]
        a[k] = [e/a[k][j] for e in a[k]]
        for i, row in enumerate(a):
            if i != k and row[j]:
                a[i] = [x-row[j]*y for x, y in zip(row, a[k])]
        pivots.append(j)
    return a, pivots


def null(a):
    b, pivots = rref(a)
    basis = []
    for j in range(len(b[0])):
        if j not in pivots:
            v = [F(0)]*len(b[0])
            v[j] = F(1)
            for i, k in enumerate(pivots):
                v[k] = -b[i][j]
            require(all(dot(r, v) == 0 for r in a), "kernel")
            basis.append(v)
    return basis


def det(a):
    # Recursive expansion, independent of pivot selection.
    if len(a) == 1:
        return a[0][0]
    return sum((-1)**j*x*det([row[:j]+row[j+1:] for row in a[1:]])
               for j, x in enumerate(a[0]) if x)


def gram(rows, ridge=0):
    cols = trans(rows)
    return [[dot(x, y) + ridge*(i == j) for j, y in enumerate(cols)]
            for i, x in enumerate(cols)]


def fit(h, w, fixed):
    """Constrained Hessian solve in effective gate coordinates."""
    free = [i for i in range(len(w)) if i not in fixed]
    delta = {i: x-w[i] for i, x in fixed.items()}
    if free:
        a = [[h[i][j] for j in free] +
             [-sum(h[i][j]*x for j, x in delta.items())] for i in free]
        b, pivots = rref(a, len(free))
        require(len(pivots) == len(free), "ridge solve")
        delta.update({i: row[-1] for i, row in zip(free, b)})
    d = [delta[i] for i in range(len(w))]
    hd = [dot(row, d) for row in h]
    require(all(not hd[i] for i in free), "conditional optimum")
    return dot(d, hd), [x+y for x, y in zip(w, d)]


def grid(x, step, protect=False):
    k = min(3, max(-3, round(x/step)))
    if protect and not k and x:
        k = 1 if x > 0 else -1
    return k*step


def compress(h, w, gains):
    ids = range(8)
    small = sorted(ids, key=lambda i: abs(w[i]/gains[i]))[:2]
    yield "prune", "greedy", [0 if i in small else w[i] for i in ids]
    yield "prune", "mirror", [0, 0]+w[2:]
    opts = ((fit(h, w, {i: F(0) for i in cut}), cut)
            for cut in combinations(ids, 2))
    (_, best), _ = min(opts, key=lambda e: (e[0][0], e[1]))
    require(sum(x != 0 for x in best) == 6, "active count")
    yield "prune", "obs", best
    step = F(1, 4)
    yield "quant", "greedy", [grid(x/g, step)*g for x, g in zip(w, gains)]
    yield "quant", "mirror", [grid(x, step) for x in w]
    fixed = {}
    q = w
    for i in ids:
        fixed[i] = grid(q[i], step)
        _, q = fit(h, w, fixed)
    yield "quant", "obs", q


def residual(seed, data, pairs):
    rng = Random(100*seed+1)
    def draw(a, b, d=4):
        return F(rng.randint(a, b), d)
    ids = range(8)
    w = [F(k, 16) for k in sorted(rng.sample(range(3, 20), 4)) for _ in range(2)]
    g = [draw(2, 12) for _ in ids]
    u = [(1, draw(-4, 4), draw(-4, 4)) for _ in range(4)]
    l = [draw(1, 6) for _ in range(4)]
    height = [draw(1, 4) for _ in range(4)]
    shift = [draw(1, 4, 100) for _ in range(4)]
    probes = [[draw(-8, 8) for _ in range(3)] for _ in range(36)]
    for j, row in enumerate(probes):
        data["inputs"].append(dict(seed=seed, split="cal" if j < 12 else "test",
                                   index=j, x=pack(row)))
    for p in range(4):
        data["channels"].append(dict(seed=seed, pair=p, feature=pack(u[p]),
                                     gate=w[2*p], gains=pack(g[2*p:2*p+2]),
                                     arm=4-p, lateral=l[p], height_delta=height[p],
                                     gain_delta=shift[p]))

    def design(x, arm, test):
        cols = []
        for i in ids:
            p, side = divmod(i, 2)
            s = 1-2*side
            z = dot(x, u[p])
            if arm == "shift" and test and not side:
                z *= 1+shift[p]
            h = 1+(height[p] if arm == "unequal" and not side else 0)
            cols.append((z, s*l[p]*z, s*(4-p-h*l[p])*z))
        return trans(cols)

    scores = {}
    for arm in ("level", "unequal", "shift"):
        cal = [row for x in probes[:12] for row in design(x, arm, False)]
        h = [[v/12+(i == j)*F(1, 64) for j, v in enumerate(row)]
             for i, row in enumerate(gram(cal))]
        test = [design(x, arm, True) for x in probes[12:]]
        for budget, rule, q in compress(h, w, g):
            # Subtracting the same skip x0 from both maps cancels it.
            diff = [a-b for a, b in zip(q, w)]
            mse = [sum(dot(rows[k], diff)**2 for rows in test)/24 for k in range(3)]
            task, lateral, spin = mse
            drift = lateral+spin
            scores[arm, budget, rule] = (drift, task)
            data["residual"].append(dict(seed=seed, arm=arm, budget=budget, rule=rule,
                effective=pack(q), active=sum(x != 0 for x in q),
                task=task, side=lateral, spin=spin, drift=drift, total=task+drift,
                calibration_objective=dot(diff, [dot(row, diff) for row in h])))
    for b in ("prune", "quant"):
        greedy, mirror, obs = [scores["level", b, r] for r in ("greedy", "mirror", "obs")]
        pairs[b+"_balance"] = greedy[0], mirror[0]
        pairs[b+"_obs_drift"] = obs[0], mirror[0]
        pairs[b+"_obs_loss"] = mirror[1], obs[1]
    pairs["height"] = scores["unequal", "prune", "mirror"][0], scores["level", "prune", "mirror"][0]

    # All negative supports gone, then only the outer negative support gone.
    offsets = [(1-2*(i % 2))*(4-i//2) for i in ids]
    moment = dot(offsets[::2], w[::2])
    price = min(sum(w[i] for i in cut) for k in range(8)
                for cut in combinations([i for i in ids if i != 1], k)
                if sum(offsets[i]*w[i] for i in ids if i != 1 and i not in cut) == 0)
    data["cuts"].append(dict(seed=seed, mass=1, gravity=sum(w), acceleration=sum(w[1::2]),
         d=1, moment=moment, bound=sum(w[::2]), outer=w[0], binary_min=price,
         longer_lever=8, fractional_cut=w[0]/2))
    post = []
    for name in ("slanted", "orthogonal"):
        dense, cut = [], []
        for x, y in product((-1, 1), repeat=2):
            skip = 2*x if name == "slanted" else x+y
            slope = F(y-x, 2) if name == "slanted" else 0
            dense.append(skip+(slope+x)+(slope-x))
            cut.append(skip)
        def moments(values):
            mean = F(sum(values), 4)
            return mean, sum((v-mean)**2 for v in values)/4
        m, v = moments(dense)
        n, t = moments(cut)
        post.append(t)
        data["spread"].append(dict(seed=seed, arm=name, before=pack(dense), after=pack(cut),
            mean_before=m, mean_after=n, variance_before=v, variance_after=t))
    pairs["spread"] = tuple(post)


def distance(points, edges):
    d = len(points[0])
    jac = []
    for i, j in edges:
        jac.append([((k == i)-(k == j))*(points[i][c]-points[j][c])
                    for k in range(len(points)) for c in range(d)])
    gauge = [[int(a == c) for _ in points for c in range(d)] for a in range(d)]
    for a, b in combinations(range(d), 2):
        gauge.append([(c == a)*p[b]-(c == b)*p[a] for p in points for c in range(d)])
    return jac, gauge


def bilinear(u, v):
    jac = [[(i == k)*v[j][c] for k in range(3) for c in range(2)] +
           [(j == k)*u[i][c] for k in range(3) for c in range(2)]
           for i, j in product(range(3), repeat=2)]
    # U A, -V A^T for the four matrix units A.
    gauge = [[(c == b)*row[a] for row in u for c in range(2)] +
             [-(c == a)*row[b] for row in v for c in range(2)]
             for a, b in product(range(2), repeat=2)]
    return jac, gauge


def audit(seed, data, kind, arm, points, jac, gauge, truth, size, statistic, ridge=0):
    right, left = null(jac), null(trans(jac))
    g = len(gauge)
    require(len(rref(gauge)[1]) == g and
            all(not dot(r, v) for r in jac for v in gauge), "gauge")
    m, s = len(right)-g, len(left)
    index = len(jac[0])-g-len(jac)
    require(m-s == index, "index")
    extra = next((v for v in right if len(rref(gauge+[v])[1]) > g), [])
    h = gram(jac, ridge)
    flat = len(null(h))
    require(flat == (0 if ridge else len(right)), "curvature")
    flag = int(m > max(0, index) and s > max(0, -index))
    require(flag == truth, "independent reference")
    errors = (int(truth != 0), int(truth != size), int(truth != flag))
    data["rank"].append(dict(seed=seed, block=kind, arm=arm,
        coordinates=pack(x for row in points for x in row), parameters=len(jac[0]),
        outputs=len(jac), gauge=g, rank=len(jac)-s, index=index, m=m, s=s,
        ridge=ridge, hessian_nullity=flat, reference=int(truth),
        magnitude_ratio=statistic, magnitude_flag=int(size), auditor=flag,
        count_error=errors[0], size_error=errors[1], audit_error=errors[2],
        extra_flex=pack(extra), stress=pack(left[0]) if left else ""))
    return errors


def ranking(seed, data, pairs):
    rng = Random(100*seed+2)
    base = [(F(t), F(t*t, 5)) for t in rng.sample(range(-6, 7), 6)]
    noise = F(rng.choice((-1, 1)), 1000)
    edges = list(product(range(3), range(3, 6)))
    for arm, bump in (("conic", 0), ("generic", 1), ("noise", noise),
                      ("shrink", 0), ("ridge", 0)):
        scale = F(3, 4) if arm == "shrink" else F(1)
        p = [(scale*x, scale*y+(i == 5)*bump) for i, (x, y) in enumerate(base)]
        truth = not det([[x*x, x*y, y*y, x, y, 1] for x, y in p])
        w = [[sum((x-y)**2 for x, y in zip(a, b)) for b in p[3:]] for a in p[:3]]
        norm = sum(dot(row, row) for row in w)
        ratio = det(w)**2/norm**3
        e = audit(seed, data, "distance", arm, p, *distance(p, edges), truth,
                  ratio <= F(1, 10**6), ratio, F(1, 64) if arm == "ridge" else 0)
        if arm in ("conic", "noise"):
            pairs[arm+"_count"] = e[0], e[2]
        if arm == "conic":
            pairs["conic_size"] = e[1], e[2]

    def factor():
        a, b, c, d = [F(rng.randint(-4, 4), 4) for _ in range(4)]
        return [(F(1), a), (b, 1+a*b), (c, d)]
    u, v = factor(), factor()
    for arm in ("generic", "collapsed", "noise"):
        z = v if arm == "generic" else [
            (x, x+F(int(arm == "noise" and i == 2), 1000)) for i, (x, _) in enumerate(v)]
        w = [[dot(x, y) for y in z] for x in u]
        minor = sum((w[i][a]*w[j][b]-w[i][b]*w[j][a])**2
                    for i, j in combinations(range(3), 2)
                    for a, b in combinations(range(3), 2))
        ratio = minor/sum(dot(row, row) for row in w)**2
        truth = all(det([z[i], z[j]]) == 0 for i, j in combinations(range(3), 2))
        e = audit(seed, data, "product", arm, u+z, *bilinear(u, z), truth,
                  ratio <= F(1, 10**6), ratio)
        if arm == "collapsed":
            pairs["uv_size"] = e[1], e[2]


def banana(data):
    p = [(0, 0, 0), (0, 0, 3), (1, 0, 1), (0, 1, 1),
         (-1, -1, 2), (3, 1, 1), (2, 2, 1), (1, 3, 2)]
    edges = [(i, j) for group in ([0, 1, 2, 3, 4], [0, 1, 5, 6, 7])
             for i, j in combinations(group, 2) if (i, j) != (0, 1)]
    jac, gauge = distance(p, edges)
    m, s = len(null(jac))-len(gauge), len(null(trans(jac)))
    require((m, s) == (1, 1), "double banana")
    data["controls"].append(dict(case="double_banana", inputs=pack(x for r in p for x in r),
                                 result=pack([len(p), len(edges), len(jac)-s, m, s])))


def prestress(seed, data, pairs):
    rng = Random(100*seed+3)
    t, c, chosen = F(rng.randint(1, 12), 8), F(rng.randint(1, 12), 16), rng.randrange(3)
    w = [2*c, 2*c, -c]
    cases = {"intact": w, "reverse": [-x for x in w]}
    for i in range(3):
        cases["edge"+str(i)] = [-x if i == j else x for j, x in enumerate(w)]
    for name in ("nearest", "protected"):
        cases[name] = [grid(x, F(1, 2), name == "protected") for x in w]
    gains, positive = {}, {}
    for name, row in cases.items():
        a, b, d = row
        force = [-a-2*d, a-b, b+2*d]
        q = a+b*(1-t)**2+d*t*t
        step = 1-q/16
        x = 1
        for _ in range(12):
            x *= step
        gains[name] = abs(x)
        positive[name] = int(q > 0)
        data["sign"].append(dict(seed=seed, arm=name, t=t, scale=c, chosen=chosen,
            weights=pack(row), force_squared=dot(force, force), Q=q,
            multiplier=step, gain=abs(x), growing=int(abs(x) > 1)))
    pairs["all_reverse"] = gains["reverse"], gains["intact"]
    pairs["one_flip"] = int(gains["edge"+str(chosen)] > 1), int(gains["intact"] > 1)
    pairs["grid_sign"] = positive["protected"], positive["nearest"]


def isolate(a, b, lo, hi):
    """One increasing branch of the normalized cubic."""
    def f(x):
        return x**3-a*x-b
    lo, hi = F(lo), F(hi)
    require(f(lo) <= 0 <= f(hi), "root outside bracket")
    if not f(lo):
        return lo, lo
    if not f(hi):
        return hi, hi
    while hi-lo > F(1, 2**32):
        mid = (lo+hi)/2
        value = f(mid)
        if not value:
            return mid, mid
        if value < 0:
            lo = mid
        else:
            hi = mid
    return lo, hi


def classify(bracket, probes):
    lo, hi = bracket
    require(all(lo >= t or hi < t for t in probes), "unresolved classification")
    return [lo >= t for t in probes]


def path(seed, data, pairs):
    rng = Random(100*seed+4)
    r = F(rng.randint(4, 8), 4)
    increments = []
    for _ in range(16):
        u = F(rng.randint(1, 7), 32)
        increments.extend([u, F(1, 4)-u])
    probes = [F(rng.randint(-40, 40), 16) for _ in range(32)]
    labels = classify(isolate(3, 0, -2, -1), probes)
    data["thresholds"].append(dict(seed=seed, r=r, probes=pack(probes),
                                   labels=pack(map(int, labels))))
    speed, observations = {}, {}
    load = F(0)
    for j, step in enumerate([F(0)]+increments):
        load += step
        b = load*r**3
        for links in (2, 3):
            x = [0]+[1]*(links-1)+[0]
            bend = sum((x[i+1]-2*x[i]+x[i-1])**2 for i in range(1, links))
            slope = sum((a-z)**2 for a, z in zip(x, x[1:]))
            energy = F(3, 8)*bend-load*slope/4
            curvature = 2*energy
            amplitude2 = max(0, -curvature)
            speed[j, links] = curvature
            data["column"].append(dict(seed=seed, removed=j, increment=step, load=load,
                links=links, k=3, length=2, bending=bend, slope=slope, mode_energy=energy,
                curvature=curvature, state_squared=amplitude2))
        for arm, lam in (("left", 0), ("right", 0), ("boundary", 3), ("strong", 4)):
            a = (3-lam)*r**2
            disc = 4*a**3-27*b*b
            if lam:
                interval = (0, 4)
            elif arm == "left" and load <= 2:
                interval = (-2, -1)
            else:
                interval = (1, 3)
            bracket = isolate(3-lam, load, *interval)
            preds = classify(bracket, probes)
            accuracy = F(sum(p == q for p, q in zip(preds, labels)), len(probes))
            lo, hi = bracket
            observations[j, arm] = lo, hi, accuracy
            roots = 3 if disc > 0 else 2 if disc == 0 and a > 0 else 1
            def loss(y):
                return (y*y-(1+3*r*r))**2/4+(y-b)**2/2+lam*r*r*y*y/2
            release = loss(-r)-loss(2*r) if j == 16 and not lam else ""
            data["cusp"].append(dict(seed=seed, arm=arm, removed=j, r=r, load=load,
                penalty=lam*r*r, a=a, b=b, discriminant=disc, roots=roots,
                x_low=r*lo, x_high=r*hi, accuracy=accuracy, wall_release=release))
    pairs["euler"] = speed[16, 2], speed[16, 3]
    wall, past = observations[16, "left"], observations[17, "left"]
    cwall, cpast = observations[16, "strong"], observations[17, "strong"]
    pairs["fold_state"] = past[0]-wall[1], cpast[1]-cwall[0]
    pairs["fold_accuracy"] = wall[2]-past[2], cwall[2]-cpast[2]


def summarize(plan, data):
    out = []
    for name in plan:
        rows = [row for row in data["pairs"] if row["contrast"] == name]
        w = sum(row["difference"] > 0 for row in rows)
        l = sum(row["difference"] < 0 for row in rows)
        n = w+l
        p = min(F(1), F(2*sum(math.comb(n, j) for j in range(min(w, l)+1)), 2**n))
        out.append(dict(contrast=name, positive=w, negative=l, ties=len(rows)-n,
                        effective_n=n, p=p))
    high = F(0)
    for i, row in enumerate(sorted(out, key=lambda r: (r["p"], r["contrast"]))):
        high = max(high, min(F(1), row["p"]*(len(out)-i)))
        row["holm"] = high
        row["decision"] = ("positive" if row["positive"] > row["negative"]
                           else "reversal") if high <= F(1, 20) else "unresolved"
    data["primary"] = out


def generate(dest):
    spec = protocol()
    plan = spec["statistics"]["primary"]
    data = {key: [] for key in ("inputs", "channels", "residual", "cuts", "spread",
            "rank", "controls", "sign", "thresholds", "column", "cusp", "pairs")}
    banana(data)
    for case, inputs, result in (
        ("width", [-1, 1, -2, 2], [2, 4]),
        ("release", [120, 1], [30]),
        ("single", [3, 4], [4*3**3-27*4**2, -4, 1-3-4]),
        ("unit_fold", [3, 2], [-1, 2, 3, F(27, 4)]),
        ("line", [2, 2, -1], [-2, -2, 1])):
        data["controls"].append(dict(case=case, inputs=pack(inputs), result=pack(result)))
    for seed in spec["seeds"]:
        pairs = {}
        for experiment in (residual, ranking, prestress, path):
            experiment(seed, data, pairs)
        require(pairs.keys() == plan.keys(), "primary family")
        for name in plan:
            x, y = pairs[name]
            data["pairs"].append(dict(seed=seed, contrast=name, left=x, right=y, difference=x-y))
    summarize(plan, data)
    dest.mkdir(parents=True, exist_ok=True)
    for name, rows in data.items():
        with (dest/(name+".csv")).open("w", newline="", encoding="ascii") as stream:
            writer = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
    print("paired seeds", len(spec["seeds"]), "primary contrasts", len(plan),
          "tables", len(data))


if __name__ == "__main__":
    require(len(sys.argv) <= 2, "usage: study.py [output directory]")
    generate(Path(sys.argv[1]) if len(sys.argv) == 2 else HERE)
