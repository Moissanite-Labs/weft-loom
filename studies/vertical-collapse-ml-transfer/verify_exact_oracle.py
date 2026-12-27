"""Independent checks from raw tables. Does not import the sweep or its solvers."""
import csv
import hashlib
import json
import math
import sys
from fractions import Fraction as F
from itertools import combinations, product
from pathlib import Path

HOME = Path(__file__).resolve().parent
ROOT = Path(sys.argv[1]) if len(sys.argv) == 2 else HOME
PIN = "78ad492c29646b1da2c71288c2ffb75197c497e930b8937fbb6ed8a3d13deb83"


def check(ok, info):
    if not ok:
        raise ValueError(str(info))


def same(a, b):
    check(a == b, (a, b))


def vec(s):
    return list(map(F, s.split()))


def vals(row, keys):
    return tuple(F(row[k]) for k in keys.split())


def scalar(a, b):
    same(len(a), len(b))
    return sum(x*y for x, y in zip(a, b))


def columns(a):
    return list(zip(*a, strict=True))


def index(name, keys, n):
    rows = {}
    with (ROOT/(name+".csv")).open(encoding="ascii", newline="") as stream:
        for row in csv.DictReader(stream):
            key = tuple(int(row[k]) if row[k].isdigit() else row[k] for k in keys.split())
            key = key[0] if len(key) == 1 else key
            check(key not in rows and None not in row, (name, key))
            rows[key] = row
    same(len(rows), n)
    print(name, n, "unique rows")
    return rows


def nearest(x, step, protect=False):
    candidates = [k for k in range(-3, 4) if not protect or k*x > 0]
    k = min(candidates, key=lambda i: (abs(x-step*i), i % 2))
    return k*step


def conditional(H, fixed):
    # Complete a square for each free coordinate. Recover the minimizer in reverse.
    active = list(range(8))
    a = [r[:] for r in H]
    back = []
    for i in reversed(range(8)):
        if i in fixed:
            continue
        active.remove(i)
        check(a[i][i] > 0, "nonpositive pivot")
        z = {j: a[i][j]/a[i][i] for j in active}
        back.append((i, z))
        for j in active:
            for k in active:
                a[j][k] -= a[j][i]*z[k]
    d = fixed.copy()
    for i, z in reversed(back):
        d[i] = -sum(d[j]*v for j, v in z.items())
    return [d[i] for i in range(8)]


def cost(h, d):
    return sum(v*scalar(r, d) for v, r in zip(d, h))


def verify_residual(seed, contrasts):
    ch = [channels[seed, i] for i in range(4)]
    w = [F(r["gate"]) for r in ch for _ in range(2)]
    g = [v for row in ch for v in vec(row["gains"])]
    ids = range(8)
    offsets = [(1-2*(i % 2))*(4-i//2) for i in ids]
    same([F(row["arm"]) for row in ch], [4, 3, 2, 1])
    for arm in ("level", "unequal", "shift"):
        samples = []
        for j in range(36):
            row = inputs[seed, j]
            same(row["split"], "cal" if j < 12 else "test")
            x = vec(row["x"])
            a = []
            for i in ids:
                p, side = divmod(i, 2)
                l, height, shift = vals(ch[p], "lateral height_delta gain_delta")
                v = scalar(x, vec(ch[p]["feature"]))
                if arm == "shift" and not side and j >= 12:
                    v *= 1+shift
                lateral = v*l*(-1 if side else 1)
                h = 1+(height if arm == "unequal" and not side else 0)
                a.append([v, lateral, offsets[i]*v-h*lateral])
            samples.append(a)
        h = [[sum(scalar(a[i], a[j]) for a in samples[:12])/12+F(i == j, 64)
              for j in ids] for i in ids]
        best, masks = {}, {}
        for cut in combinations(ids, 2):
            d = conditional(h, {i: -w[i] for i in cut})
            masks[cut] = cost(h, d)
            best[cut] = [x+y for x, y in zip(w, d)]
        quant = {}
        for i in ids:
            q = conditional(h, quant)
            quant[i] = nearest(w[i]+q[i], F(1, 4))-w[i]
        for budget, rule in product(("prune", "quant"), ("greedy", "mirror", "obs")):
            r = residual[seed, arm, budget, rule]
            actual = vec(r["effective"])
            same(int(r["active"]), sum(bool(x) for x in actual))
            if budget == "prune":
                same(int(r["active"]), 6)
                if rule == "obs":
                    expected = best[min(masks, key=lambda z: (masks[z], z))]
                else:
                    cut = (0, 1) if rule == "mirror" else sorted(ids, key=lambda i: abs(w[i]/g[i]))[:2]
                    expected = [0 if i in cut else w[i] for i in ids]
            elif rule == "obs":
                expected = [w[i]+quant[i] for i in ids]
            else:
                scales = g if rule == "greedy" else [1]*8
                expected = [nearest(v/s, F(1, 4))*s for v, s in zip(w, scales)]
            same(actual, expected)
            delta = [x-y for x, y in zip(actual, w)]
            same(F(r["calibration_objective"]), cost(h, delta))
            scores = [sum((scalar(x, actual)-scalar(x, w))**2
                          for a in samples[12:] for x in [columns(a)[k]])/24 for k in range(3)]
            same(vals(r, "task side spin drift total"), (*scores, sum(scores[1:]), sum(scores)))
            if rule == "mirror" and arm == "level":
                same(sum(scores[1:]), 0)
    for b in ("prune", "quant"):
        a, m, h = [residual[seed, "level", b, rule] for rule in ("greedy", "mirror", "obs")]
        contrasts[b+"_balance"] = (F(a["drift"]), F(m["drift"]))
        contrasts[b+"_obs_drift"] = (F(h["drift"]), F(m["drift"]))
        contrasts[b+"_obs_loss"] = (F(m["task"]), F(h["task"]))
    contrasts["height"] = tuple(F(residual[seed, arm, "prune", "mirror"]["drift"])
                                for arm in ("unequal", "level"))
    load = cuts[seed]
    mass, grav, acc, d, moment, bound = vals(load, "mass gravity acceleration d moment bound")
    same((mass, grav, acc, d), (1, sum(w), sum(w)/2, 1))
    same(moment, scalar(offsets[::2], w[::2]))
    same(bound, mass*(grav-acc)*d)
    check(moment >= bound, "load")
    outer, minimum, lever, alternate = vals(load, "outer binary_min longer_lever fractional_cut")
    same((outer, minimum, lever, alternate), (w[0], w[0], 8, w[0]/2))
    same(lever*alternate, 4*outer)
    same(scalar(offsets[2:], w[2:]), 0)
    for arm, post in (("slanted", [-2, -2, 2, 2]), ("orthogonal", [-2, 0, 0, 2])):
        r = spread[seed, arm]
        same(vec(r["before"]), [-2, 0, 0, 2])
        same(vec(r["after"]), post)
        same(vals(r, "mean_before mean_after variance_before variance_after"),
             (0, 0, 2, F(scalar(post, post), 4)))
    contrasts["spread"] = tuple(F(spread[seed, arm]["variance_after"])
                                 for arm in ("slanted", "orthogonal"))


def rank(rows):
    """Integer elimination with common factors removed."""
    basis = {}
    for row in rows:
        m = math.lcm(*(x.denominator for x in row))
        z = [int(m*x) for x in row]
        for j in range(len(z)):
            if not z[j]:
                continue
            if j not in basis:
                basis[j] = z
                break
            b = basis[j]
            z = [b[j]*x-z[j]*y for x, y in zip(z, b)]
            d = math.gcd(*z)
            if d:
                z = [x//d for x in z]
    return len(basis)


def jacobian(f, a, divisor):
    # Centred differences are exact on polynomials of degree at most two.
    cols = []
    for j in range(len(a)):
        u, v = a[:], a[:]
        u[j] += 1
        v[j] -= 1
        cols.append([F(x-y, divisor) for x, y in zip(f(u), f(v))])
    return columns(cols)


def verify_rank(seed, contrasts):
    for kind, arms in (("distance", ["generic", "conic", "shrink", "ridge", "noise"]),
                       ("product", ["generic", "collapsed", "noise"])):
        is_distance = kind == "distance"
        def out(a):
            return [sum((a[i+k]-a[j+k])**2 if is_distance else a[i+k]*a[j+k]
                        for k in range(2)) for i in (0, 2, 4) for j in (6, 8, 10)]
        for arm in arms:
            row = rank_rows[seed, kind, arm]
            z = vec(row["coordinates"])
            jac = jacobian(out, z, 4 if is_distance else 2)
            r = rank(jac)
            w = out(z)
            norm = scalar(w, w)
            if is_distance:
                det = sum(w[j]*(w[3+(j+1)%3]*w[6+(j+2)%3]-
                                w[3+(j+2)%3]*w[6+(j+1)%3]) for j in range(3))
                ratio = det**2/norm**3
                hidden = rank([[1, x, y, x*x, x*y, y*y]
                               for x, y in zip(z[::2], z[1::2])]) < 6
                gauge = [[1, 0]*6, [0, 1]*6,
                         [(-1)**i*z[i ^ 1] for i in range(12)]]
            else:
                # Sum of squared minors from the second trace identity.
                rows = [w[j:j+3] for j in (0, 3, 6)]
                ratio = (norm**2-sum(scalar(x, y)**2 for x in rows for y in rows))/(2*norm**2)
                hidden = rank(rows) < 2
                gauge = [[z[i-i%2+k]*(i%2 == j) if i < 6 else
                          -z[i-i%2+j]*(i%2 == k) for i in range(12)]
                         for j, k in product(range(2), repeat=2)]
            g = len(gauge)
            same(rank(gauge), g)
            check(all(not scalar(b, v) for b in jac for v in gauge), "trivial directions")
            m, s = 12-g-r, 9-r
            same(vals(row, "parameters outputs gauge rank index m s"), (12, 9, g, r, m-s, m, s))
            ridge = F(1, 64) if arm == "ridge" else 0
            h = [[scalar(x, y)+ridge*(i == j) for j, y in enumerate(columns(jac))]
                 for i, x in enumerate(columns(jac))]
            same(vals(row, "ridge hessian_nullity"), (ridge, 12-rank(h)))
            flex, stress = vec(row["extra_flex"]), vec(row["stress"])
            same(bool(flex), bool(m))
            same(bool(stress), bool(s))
            if m:
                same(rank(gauge+[flex]), g+1)
                check(all(not scalar(x, flex) for x in jac), "right witness")
            if s:
                check(any(stress) and all(not scalar(x, stress) for x in columns(jac)), "left witness")
            size = int(ratio <= F(1, 10**6))
            same(vals(row, "reference magnitude_ratio magnitude_flag auditor"),
                 (int(hidden), ratio, size, int(m > 0 and s > 0)))
            errors = (int(hidden), int(hidden != size), 0)
            same(vals(row, "count_error size_error audit_error"), errors)
            same(hidden, m > 0)
            if is_distance and arm in ("conic", "noise"):
                contrasts[arm+"_count"] = (errors[0], 0)
                if arm == "conic":
                    contrasts["conic_size"] = (errors[1], 0)
            if arm == "collapsed":
                contrasts["uv_size"] = (errors[1], 0)


def verify_sign(seed, contrasts):
    t, c, choice = vals(sign[seed, "intact"], "t scale chosen")
    edges = [(0, 1), (1, 2), (0, 2)]
    v = (0, 1, t)
    q, gain = {}, {}
    for arm in ("intact", "reverse", "edge0", "edge1", "edge2", "protected", "nearest"):
        row = sign[seed, arm]
        same(vals(row, "t scale chosen"), (t, c, choice))
        w = vec(row["weights"])
        for i, val in enumerate((2*c, 2*c, -c)):
            if arm in ("nearest", "protected"):
                val = nearest(val, F(1, 2), arm == "protected")
            elif arm in ("edge"+str(i), "reverse"):
                val = -val
            same(w[i], val)
        lap = [[sum(x*((i == a)-(i == b))*((j == a)-(j == b))
                    for (a, b), x in zip(edges, w)) for j in range(3)] for i in range(3)]
        force = [scalar(x, (0, 1, 2)) for x in lap]
        q[arm] = scalar(v, [scalar(x, v) for x in lap])
        step = 1-q[arm]/16
        gain[arm] = step**12
        same(vals(row, "force_squared Q multiplier gain growing"),
             (scalar(force, force), q[arm], step, gain[arm], int(gain[arm] > 1)))
        same(gain[arm] > 1, q[arm] < 0)
    same(q["intact"], c*(2-t)**2)
    same(q["intact"], -q["reverse"])
    check(gain["intact"] < 1 < gain["reverse"], "sign law")
    contrasts["all_reverse"] = (gain["reverse"], gain["intact"])
    contrasts["one_flip"] = (int(gain["edge"+str(choice)] > 1), 0)
    contrasts["grid_sign"] = (int(q["protected"] > 0), int(q["nearest"] > 0))


def roots(a, b):
    """Sturm variations at the two infinities, with repeated roots counted once."""
    seq = [[-b, -a, F(0), F(1)], [-a, F(0), F(3)]]
    while True:
        x, y = seq[-2][:], seq[-1]
        while len(x) >= len(y):
            k = len(x)-len(y)
            z = x[-1]/y[-1]
            for i, c in enumerate(y):
                x[i+k] -= z*c
            while x and not x[-1]:
                x.pop()
        if not x:
            break
        seq.append([-v for v in x])
    def changes(s):
        signs = [p[-1]*s**(len(p)-1) > 0 for p in seq]
        return sum(x != y for x, y in zip(signs, signs[1:]))
    return changes(-1)-changes(1)


def verify_path(seed, contrasts):
    meta = thresholds[seed]
    r, t, labels = F(meta["r"]), vec(meta["probes"]), vec(meta["labels"])
    same(len(t), 32)
    same(labels, [int(x < 0 and x*x >= 3) for x in t])
    last, snapshots = {}, {}
    load = 0
    for j in range(33):
        col = column[seed, j, 2]
        inc = F(col["increment"])
        load += inc
        if j % 2 == 0:
            same(load, F(j, 8))
        if j:
            check(F(1, 32) <= inc <= F(7, 32), "branch size")
        for links, pc in ((2, F(3)), (3, F(3, 2))):
            row = column[seed, j, links]
            same(vals(row, "increment load k length bending slope mode_energy curvature state_squared"),
                 (inc, load, 3, 2, 4 if links == 2 else 2, 2, (pc-load)/2, pc-load, max(0, load-pc)))
        for arm, k in (("left", 0), ("right", 0), ("boundary", 3), ("strong", 4)):
            row = cusp[seed, arm, j]
            a, b = (3-k)*r*r, load*r**3
            same(vals(row, "r load penalty a b discriminant roots"),
                 (r, load, k*r*r, a, b, 4*a**3-27*b*b, roots(a, b)))
            lo, hi = vals(row, "x_low x_high")
            def derivative(x):
                return x*(x*x-1-3*r*r)+(x-b)+k*r*r*x
            check(derivative(lo) <= 0 <= derivative(hi) and
                  0 <= hi-lo <= r/2**32, "cubic enclosure")
            if arm == "left" and j <= 16:
                check(hi <= -r, "left branch")
            elif k == 0:
                check(lo >= r, "right branch")
            else:
                check(lo >= 0 and roots(a, b) == 1, "regularized state")
            if arm in last:
                prev, acc = last[arm]
                check(lo > prev, "increasing branch")
            check(all(lo >= x*r or hi < x*r for x in t), "threshold ambiguity")
            correct = sum((lo >= x*r) == y for x, y in zip(t, labels))
            accuracy = F(correct, 32)
            same(F(row["accuracy"]), accuracy)
            if arm in last:
                check(accuracy <= acc, "accuracy ordering")
            last[arm] = (hi, accuracy)
            snapshots[arm, j] = (lo/r, hi/r, accuracy)
            if j == 16 and not k:
                same(F(row["wall_release"]), 27*r**4/4)
                same(lo, -r if arm == "left" else 2*r)
                same(lo, hi)
            else:
                same(row["wall_release"], "")
            if j > 16 and not k:
                check(lo > 2*r, "jump")
    contrasts["euler"] = tuple(F(column[seed, 16, n]["curvature"]) for n in (2, 3))
    x, y, z, w = [snapshots[arm, j] for arm in ("left", "strong") for j in (16, 17)]
    contrasts["fold_state"] = (y[0]-x[1], w[1]-z[0])
    contrasts["fold_accuracy"] = (x[2]-y[2], z[2]-w[2])


def controls_check():
    row = controls["double_banana"]
    z = vec(row["inputs"])
    def out(x):
        return [sum((x[3*i+k]-x[3*j+k])**2 for k in range(3))
                for group in ((0, 1, 2, 3, 4), (0, 1, 5, 6, 7))
                for i, j in combinations(group, 2) if j > 1]
    r = rank(jacobian(out, z, 4))
    same(vec(row["result"]), [8, 18, r, 24-6-r, 18-r])
    same(r, 17)
    same(roots(F(3), F(4)), 1)
    same(roots(F(3), F(2)), 2)
    same(roots(F(3), F(1)), 3)
    def potential(x):
        return F(x**4, 4)-F(3*x*x, 2)-2*x
    for name, params, result in (
        ("width", [-1, 1, -2, 2], [1-(-1), 2-(-2)]),
        ("release", [120, 1], [F(120, 4)]),
        ("line", [2, 2, -1], [-2, -2, 1]),
        ("single", [3, 4], [4*27-27*16, -4, -6]),
        ("unit_fold", [3, 2], [-1, 2, 3, potential(-1)-potential(2)])):
        same(vec(controls[name]["inputs"]), params)
        same(vec(controls[name]["result"]), result)
    for name, row in controls.items():
        print(name, row["inputs"], "gives", row["result"])


def infer():
    ps = {}
    for name in family:
        diffs = [F(paired[s, name]["difference"]) for s in seeds]
        w, l = sum(x > 0 for x in diffs), sum(x < 0 for x in diffs)
        n = w+l
        # Sum all fair-coin outcomes at least as far from the centre as observed.
        p = F(sum(math.comb(n, k) for k in range(n+1) if abs(2*k-n) >= abs(w-l)), 2**n)
        ps[name] = p
        same(vals(primary[name], "positive negative ties effective_n p"), (w, l, 16-n, n, p))
    for name, p in ps.items():
        adj = min(F(1), max(v*sum(z >= v for z in ps.values()) for v in ps.values() if v <= p))
        row = primary[name]
        same(F(row["holm"]), adj)
        direction = "positive" if int(row["positive"]) > int(row["negative"]) else "reversal"
        same(row["decision"], direction if adj <= F(1, 20) else "unresolved")
        print(name, row["positive"], row["negative"], row["ties"], p, adj, row["decision"])


def report():
    print("Calibration 12 held out 24 gates 8 kept 6 masks 28 ridge 1/64 grid 3 bits step 1/4")
    for arm, b in product(("level", "unequal", "shift"), ("prune", "quant")):
        for rule in ("greedy", "mirror", "obs"):
            rows = [residual[s, arm, b, rule] for s in seeds]
            print(arm, b, rule, "zero drift", sum(F(row["drift"]) == 0 for row in rows))
        for other in ("greedy", "obs"):
            for metric in ("task", "total", "drift"):
                d = [F(residual[s, arm, b, "mirror"][metric])-F(residual[s, arm, b, other][metric])
                     for s in seeds]
                print(arm, b, metric, "mirror lower equal higher than", other,
                      sum(x < 0 for x in d), d.count(0), sum(x > 0 for x in d))
    gates = [(F(row["gate"]), gain) for row in channels.values() for gain in vec(row["gains"])]
    print("Gates over 3/4 among", len(gates), "raw", sum(w/g > F(3, 4) for w, g in gates),
          "folded", sum(w > F(3, 4) for w, g in gates))
    print("Seed 1101 unequal pruning mirror side spin task",
          *vals(residual[1101, "unequal", "prune", "mirror"], "side spin task"))
    print("Seed 1101 moment bound outer minimum longer cut",
          *vals(cuts[1101], "moment bound outer binary_min fractional_cut"))
    print("Spread mean 0 variance 2 to 4, orthogonal 2 to 2. Matched cut 2 of 4.")
    print("Cuts M=1 d=1 max arm 4. Arm 8 needs 1/2 mass.",
          "Binary minima equal mirror mass", sum(r["outer"] == r["binary_min"] for r in cuts.values()))
    print("Distance layer K(3,3), product layer 3 by 2, magnitude cutoff 1/1000000.")
    print("Noise 1/1000 uniform scale 3/4. Columns are rank m s Hessian nullity, errors count size audit.")
    for kind, arm in sorted(set(k[1:] for k in rank_rows)):
        rows = [rank_rows[s, kind, arm] for s in seeds]
        summary = sorted(set(vals(row, "rank m s hessian_nullity") for row in rows))
        print(kind, arm, " ".join(map(str, summary[0])) if len(summary) == 1 else summary,
              *(sum(int(row[x+"_error"]) for row in rows) for x in ("count", "size", "audit")))
    print("Sign grid 3 bits step 1/2, 12 updates of size 1/16, edges 01 12 02.")
    for arm in ("intact", "reverse", "chosen", "edge0", "edge1", "edge2", "nearest", "protected"):
        rows = [sign[s, arm if arm != "chosen" else "edge"+sign[s, "intact"]["chosen"]] for s in seeds]
        q = [F(row["Q"]) for row in rows]
        print(arm, "contract neutral grow balanced", sum(x > 0 for x in q), q.count(0),
              sum(x < 0 for x in q), sum(F(row["force_squared"]) == 0 for row in rows))
    for name in ("intact", "nearest", "protected"):
        row = sign[1109, name]
        print("Seed 1109", name, "t c weights Q multiplier", row["t"], row["scale"],
              row["weights"], row["Q"], row["multiplier"])
    print("k=3 L=2, 32 branches. State squared = max(P-Pc,0).")
    for n in (2, 3):
        zeros = {(j, column[s, j, n]["load"]) for s in seeds for j in range(33)
                 if not F(column[s, j, n]["curvature"])}
        print(n, "links critical (removed,load)", sorted(zeros))
    print("Step 16 curvatures", *(column[seeds[0], 16, n]["curvature"] for n in (2, 3)))
    print("r values", *sorted(set(r["r"] for r in thresholds.values())))
    print("a=3r^2-penalty, b=P*r^3, penalties/r^2 0 3 4. 4a^3-27b^2. 32 probes. Width <= r/2^32.")
    print("wall P=2 step 16, step 17 past wall. Release 27r^4/4. Strict distance > 3r.")
    for arm in ("left", "right", "boundary", "strong"):
        def acc(s, j):
            return F(cusp[s, arm, j]["accuracy"])
        avg = [sum(acc(s, j) for s in seeds)/16 for j in (0, 16, 17, 32)]
        drops = [acc(s, 16)-acc(s, 17) for s in seeds]
        print(arm, "mean accuracy steps 0 16 17 32", *avg, "mean drop", avg[1]-avg[2],
              "drop range", min(drops), max(drops), "positive drops", sum(x > 0 for x in drops))
    print("Per-seed threshold accuracy is nonincreasing on every recorded branch.")
    print("Normalized bounds at wall to next step, min left, max strong",
          min(F(paired[s, "fold_state"]["left"]) for s in seeds),
          max(F(paired[s, "fold_state"]["right"]) for s in seeds))


if __name__ == "__main__":
    text = (HOME/"PREREGISTRATION.json").read_bytes()
    same(hashlib.sha256(text).hexdigest(), PIN)
    spec = json.loads(text)
    seeds = spec["seeds"]
    family = spec["statistics"]["primary"]
    same(seeds, list(range(1101, 1117)))
    same(len(family), 18)
    print("Registered budgets and equations")
    for topic in ("residual", "rank", "sign", "path"):
        for desc in spec[topic].values():
            print(desc)
    print("SHA-256", PIN, "16 paired seeds, 18 contrasts, Holm alpha 1/20")
    paired = index("pairs", "seed contrast", 288)
    primary = index("primary", "contrast", 18)
    channels = index("channels", "seed pair", 64)
    inputs = index("inputs", "seed index", 576)
    residual = index("residual", "seed arm budget rule", 288)
    cuts = index("cuts", "seed", 16)
    spread = index("spread", "seed arm", 32)
    rank_rows = index("rank", "seed block arm", 128)
    sign = index("sign", "seed arm", 112)
    thresholds = index("thresholds", "seed", 16)
    column = index("column", "seed removed links", 1056)
    cusp = index("cusp", "seed arm removed", 2112)
    controls = index("controls", "case", 6)
    controls_check()
    for s in seeds:
        c = {}
        for verify in (verify_residual, verify_rank, verify_sign, verify_path):
            verify(s, c)
        same(set(c), set(family))
        for key, (u, v) in c.items():
            same(vals(paired[s, key], "left right difference"), (u, v, u-v))
    print("contrast positive negative tied raw adjusted decision")
    infer()
    report()
    print("All independent checks passed.")
