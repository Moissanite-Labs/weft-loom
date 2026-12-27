"""Generate the precommitted finite instances and exact paired statistics."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
import csv
import hashlib
import itertools
import json
import math
import sys
from fractions import Fraction as Q
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LOCK = "639afb2fe44bf1c9b6b2c3af4ae7cee22f49567eec55a00f04d16c4cf75a0ce3"


def check(ok, msg):
    if not ok:
        raise ValueError(msg)


def registration():
    data = (ROOT / "PREREGISTRATION.json").read_bytes()
    check(hashlib.sha256(data).hexdigest() == LOCK, "design changed")
    check((ROOT / "PREREGISTRATION.sha256").read_text() ==
          LOCK + "  PREREGISTRATION.json\n", "digest file changed")
    return json.loads(data)


def draw(seed, key, n):
    return int.from_bytes(hashlib.sha256(f"{seed}/{key}".encode("ascii")).digest(), "big") % n


def vec(xs):
    return "|".join(map(str, xs))


def flat(rows):
    return vec(x for row in rows for x in row)


def mean(xs):
    return Q(sum(xs), len(xs))


def dot(x, y):
    return sum(a*b for a, b in zip(x, y, strict=True))


def eye(i, j):
    return Q(i == j)


def solve(matrix, rhs):
    """Gauss-Jordan elimination over the rationals."""
    rows = [list(map(Q, a)) + [Q(b)] for a, b in zip(matrix, rhs, strict=True)]
    for j in range(len(rows)):
        k = next(i for i in range(j, len(rows)) if rows[i][j])
        rows[j], rows[k] = rows[k], rows[j]
        rows[j] = [x / rows[j][j] for x in rows[j]]
        for i, row in enumerate(rows):
            if i != j:
                rows[i] = [x - row[j]*y for x, y in zip(row, rows[j], strict=True)]
    return [a[-1] for a in rows]


class Tables:
    def __init__(self):
        self.rows = {}

    def put(self, name, **values):
        self.rows.setdefault(name, []).append(values)

    def save(self, out):
        out.mkdir(parents=True, exist_ok=True)
        for name, records in self.rows.items():
            with (out / (name + ".csv")).open("w", newline="", encoding="ascii") as f:
                writer = csv.DictWriter(f, list(records[0]), lineterminator="\n")
                writer.writeheader()
                writer.writerows(records)


def assignment(tables, seed, case, c):
    idx = range(len(c))

    def cost(p):
        return sum(c[i][p[i]] for i in idx)

    chosen = []
    for row in c:
        chosen.append(min((j for j in idx if j not in chosen), key=row.__getitem__))
    greedy = tuple(chosen)
    local = greedy
    moves = 0
    while True:
        swaps = []
        for i, j in itertools.combinations(idx, 2):
            p = list(local)
            p[i], p[j] = p[j], p[i]
            swaps.append((cost(p), tuple(p)))
        best, new = min(swaps)
        if best >= cost(local):
            break
        local = new
        moves += 1
    opt = min(itertools.permutations(idx), key=cost)
    # Relax expert price differences along residual arcs out of matched columns.
    v = [Q(0) for i in idx]
    for _ in idx:
        for i, j in itertools.product(idx, repeat=2):
            v[j] = min(v[j], v[opt[i]] + c[i][j] - c[i][opt[i]])
    u = [c[i][opt[i]] - v[opt[i]] for i in idx]
    check(all(u[i]+v[j] <= c[i][j] for i in idx for j in idx)
          and sum(u)+sum(v) == cost(opt), "invalid assignment prices")
    gaps = [x-cost(local) for x, _ in swaps]
    if case != "batch":
        start = tuple(idx)
        gaps = [c[i][j]+c[j][i]-c[i][i]-c[j][j] for i, j in itertools.combinations(idx, 2)]
        check(min(gaps) > 0 and opt == (1, 2, 0), "three-cycle")
        if case == "cycle":
            check(greedy == local == start, "serial trap")
    tables.put("routing", seed=seed, case=case, costs=flat(c), greedy=vec(greedy),
               local=vec(local), moves=moves, optimal=vec(opt), greedy_cost=cost(greedy),
               local_cost=cost(local), optimum=cost(opt), swap_gaps=vec(gaps),
               row_prices=vec(u), column_prices=vec(v))
    return cost(opt), cost(greedy), cost(local)


def routing(tables, seed, d):
    scores = {}
    batch = [[Q(d(f"b{i}{j}", 31), 7) for j in range(4)] for i in range(4)]
    scores["batch"] = assignment(tables, seed, "batch", batch)[:2]
    k = Q(1+d("scale", 7), 3)
    trap = [[k*(d(f"r{i}", 5) + 2*j + [1, 0, 3+d(f"p{i}", 3)][(j-i) % 3])
             for j in range(3)] for i in range(3)]
    opt, _, local = assignment(tables, seed, "cycle", trap)
    scores["cycle"] = opt, local
    a, b = 1+d("a", 5), 1+d("b", 5)
    for power, label in enumerate(("distance", "squared"), 1):
        coords = (0, a, a+b)
        costs = [[abs(i-j)**power for j in coords] for i in coords]
        # Distances to vertex 2 on the directed complete cost graph.
        paths = [row[:] for row in costs]
        for m, i, j in itertools.product(range(3), repeat=3):
            paths[i][j] = min(paths[i][j], paths[i][m]+paths[m][j])
        f = [row[2] for row in paths]
        v = costs[0]
        u = [min(x-y for x, y in zip(row, v, strict=True)) for row in costs]
        check(all(f[i]-f[j] <= costs[i][j] and u[i]+v[j] <= costs[i][j]
                  for i, j in itertools.product(range(3), repeat=2)), "critic feasibility")
        check(u[0]+v[2] == costs[0][2] and f[0]-f[2] == a**power+b**power, "critic values")
        scores[label] = u[0]+v[2], f[0]-f[2]
        tables.put("critics", seed=seed, cost=label, a=a, b=b, primal=costs[0][2],
                   row_prices=vec(u), column_prices=vec(v), potential=vec(f),
                   dual=u[0]+v[2], single=f[0]-f[2])
    u, v = (Q(1+d(key, 5), 7) for key in ("u", "v"))
    def deficit(x):
        return max(0, u-x) + max(0, v-(u+v-x))
    scores["forced"] = deficit(u), min(deficit(0), deficit(u+v))
    costs = [Q(d(f"e{i}{j}", 17), 3) for i in range(2) for j in range(2)]
    def lp(x):
        return dot(costs, [x, u-x, u-x, x])
    pairing = min(u*(costs[0]+costs[3]), u*(costs[1]+costs[2]))
    scores["equal"] = min(lp(0), lp(u)), pairing
    tables.put("capacities", seed=seed, u=u, v=v, hard_left=deficit(u+v), hard_right=deficit(0),
               split=deficit(u), equal_costs=vec(costs), endpoint0=lp(0), midpoint=lp(u/2),
               endpoint1=lp(u), best_pair=pairing)
    return scores


GRAPHS = {"ring": ["01234"], "loops": ["012", "034"], "square": ["0123"], "tree": []}


def metrics(p, pi):
    idx = range(len(pi))
    f = [i-dot(pi, idx) for i in idx]
    var = dot(pi, [x*x for x in f])
    wf = [x*y for x, y in zip(pi, f, strict=True)]
    lag = dot(wf, [dot(row, f) for row in p]) / var
    g = solve([[eye(i, j)-p[i][j]+pi[j] for j in idx] for i in idx], f)
    check(dot(pi, g) == 0 and all(g[i]-dot(p[i], g) == f[i] for i in idx), "Poisson")
    avar = 2*dot(wf, g) - var
    power = [[eye(i, j) for j in idx] for i in idx]
    columns = list(zip(*p))
    prev = None
    for t in range(501):
        tv = max(sum(abs(row[i]-pi[i]) for i in idx)/2 for row in power)
        if tv <= Q(1, 4):
            check(prev is not None and prev > Q(1, 4), "TV crossing")
            return dict(lag=lag, feature_var=var, solution=vec(g), avar=avar,
                        normalised=avar/var, mixing=t, tv_prev=prev, tv=tv)
        prev = tv
        power = [[dot(row, col) for col in columns] for row in power]
    raise ValueError("mixing horizon exceeded")


def sampling(tables, seed, d):
    results = {key: [[], []] for key in ("normalised", "mixing", "lag")}
    for graph, paths in GRAPHS.items():
        idx = range(4 if graph == "square" else 5)
        h = [7+d(f"{graph}h{i}", 4) for i in idx]
        pi = [Q(x, sum(h)) for x in h]
        loops = [[(int(i), int(j)) for i, j in zip(path, path[1:]+path[0], strict=True)]
                 for path in paths]
        edges = sum(loops, []) if paths else [(0,1), (1,2), (1,3), (3,4)]
        cond = [Q(3+d(f"{graph}c{e}", 4), 4) for e in range(len(edges))]
        rows = []
        for arm, method in enumerate(("driven", "balanced")):
            delta = [Q(1+d(f"{graph}d{l}", 2), 4) if arm == 0 else Q(0)
                     for l, cycle in enumerate(loops) for _ in cycle] or [Q(0)]*len(edges)
            p = [[Q(0) for j in idx] for i in idx]
            for (i, j), c, bias in zip(edges, cond, delta, strict=True):
                p[i][j], p[j][i] = (c+bias)/h[i], (c-bias)/h[j]
                if arm == 1:
                    # Thin the raw symmetric c/7 proposal before the Metropolis test.
                    keep = Q(7, min(h[i], h[j]))
                    proposal = c/7 * keep
                    check(0 < keep <= 1 and p[i][j] == proposal * min(1, pi[j]/pi[i]) and
                          p[j][i] == proposal * min(1, pi[i]/pi[j]), "Metropolis")
            for i in idx:
                p[i][i] = 1-sum(p[i])
            check(all(min(p[i]) >= 0 and p[i][i] > 0 and sum(p[i]) == 1 and
                      sum(pi[j]*p[j][i] for j in idx) == pi[i] for i in idx), "stationarity")
            currents, traffic, odds = [], [], []
            loss = lo = hi = Q(0)
            for e, (i, j) in enumerate(edges):
                x, y = pi[i]*p[i][j], pi[j]*p[j][i]
                J, A, ratio = x-y, x+y, x/y
                check(J == 2*delta[e]/sum(h) and A == 2*cond[e]/sum(h), "flow")
                currents.append(J)
                traffic.append(A)
                odds.append(ratio)
                loss += 2*J**2/A
                for z in ((ratio+1)/2, 2*ratio/(ratio+1)):
                    lo += J*2*(z-1)/(z+1)
                    hi += J*(z-1)
            products = [math.prod(p[i][j]/p[j][i] for i, j in cycle) for cycle in loops]
            triangles = sum(bool(p[i][j] and p[j][k] and p[k][i])
                            for i, j, k in itertools.combinations(idx, 3))
            active = bool(paths) and arm == 0
            check(all((q > 1 if active else q == 1) for q in products), "cycle ratios")
            check((0 < loss < lo <= hi) if active else loss == lo == hi == 0, "entropy")
            check(triangles == (2 if graph == "loops" else 0), "triangle count")
            m = metrics(p, pi)
            rows.append(m)
            tables.put("samplers", seed=seed, graph=graph, method=method, pi=vec(pi),
                       kernel=flat(p), J=vec(currents), A=vec(traffic), odds=vec(odds),
                       cycle_ratios=vec(products), triangles=triangles, S=loss,
                       sigma_lower=lo, sigma_upper=hi, **m)
            if paths:
                for name, vals in results.items():
                    vals[arm].append(m[name])
        check(rows[0]["lag"] == rows[1]["lag"], "lag mismatch")
        if not paths:
            check(rows[0] == rows[1], "tree mismatch")
            tree = tuple(row["normalised"] for row in rows)
    return {**{label: tuple(map(mean, results[name])) for label, name in
               zip(("variance", "mixing", "lag"), results, strict=True)}, "tree": tree}


def axis(tables, seed, direction, L, lam, x, t):
    e = y = x
    for k in range(4):
        e = e - t*lam*e
        old, y = y, y/(1+t*lam)
        check((y-old)/t + lam*y == 0, "implicit residual")
        if k == 0:
            first_e, first_y = e, y
    def energy(z):
        return lam*z*z/2
    residual = energy(x)-energy(first_y)-(first_y-x)**2/(2*t)
    check(residual >= 0 if lam > 0 else residual < 0, "proximal comparison")
    tables.put("curvature", seed=seed, axis=direction, L=L, curvature=lam, t=t, x=x,
               start=energy(x), explicit=first_e, implicit=first_y,
               explicit_energy=energy(first_e), implicit_energy=energy(first_y),
               explicit4=e, implicit4=y, margin=residual)
    return energy(first_y), energy(first_e) if lam > 0 else energy(x)


def field(a, b, z):
    x, y = z
    return a*x-b*y, b*x+a*y


def hodge(tables, seed, name, a, b, r, s):
    points = [(0,0), (r,0), (r,s), (0,s)]
    work = []
    for x, y in zip(points, points[1:]+points[:1], strict=True):
        mid = [Q(i+j, 2) for i, j in zip(x, y, strict=True)]
        work.append(dot(field(a, b, mid), [y[0]-x[0], y[1]-x[1]]))
    # Gauge q_0 = 0. Solve the anchored graph Laplacian on vertices 1,2,3.
    q = [Q(0)] + solve([[2,-1,0], [-1,2,-1], [0,-1,2]],
                       [work[i-1]-work[i] for i in (1,2,3)])
    grad = [q[(i+1) % 4]-q[i] for i in range(4)]
    curl = [work[i]-grad[i] for i in range(4)]
    check(len(set(curl)) == 1 and dot(grad, curl) == 0 and sum(work) == 2*b*r*s
          and dot(work, work) == dot(grad, grad)+dot(curl, curl), "Hodge")
    tables.put("work", seed=seed, game=name, r=r, s=s, edges=vec(work), potential=vec(q),
               gradient=vec(grad), circulation=vec(curl), loop=sum(work),
               total_sq=2*dot(work, work), grad_sq=2*dot(grad, grad),
               curl_sq=2*dot(curl, curl), cross=2*dot(grad, curl))


def play(tables, seed, name, a, b, r, s, t, label):
    def update(z, evaluation):
        return tuple(x-t*v for x, v in zip(z, field(a, b, evaluation), strict=True))
    start = (r, s)
    gd = eg = prox = turn = start
    for _ in range(4):
        gd = update(gd, gd)
        eg = update(eg, update(eg, eg))
        old = prox
        prox = tuple(solve([[1+t*a, -t*b], [t*b, 1+t*a]], old))
        check(prox == update(old, prox), "resolvent")
        if not b:
            move = sum((prox[i]-old[i])**2 for i in (0,1))
            check(dot(prox, prox)+move/t < dot(old, old), "potential descent")
        turn = field(0, 1, turn)
    check(turn == start, "quarter turn")
    tables.put("games", seed=seed, game=name, test=label, t=t, start=vec(start), gd=vec(gd),
               eg=vec(eg), implicit=vec(prox), turn4=vec(turn), gd_sq=dot(gd, gd),
               eg_sq=dot(eg, eg), implicit_sq=dot(prox, prox))
    return dot(eg, eg), dot(gd, gd)


def steps(tables, seed, d):
    L, r, s = 2+d("L", 7), 1+d("r", 5), 1+d("s", 5)
    scores = {}
    for i, label in enumerate(("below", "wall", "above"), 1):
        scores[label] = axis(tables, seed, "top", L, Q(L), r, Q(i, L))
        lower = axis(tables, seed, "lower", L, Q(L, 2), r, Q(i, L))
        if i == 2:
            scores["orthogonal"] = lower
    scores["concave"] = axis(tables, seed, "concave", 0, Q(-1), 2*r, Q(3))
    for name, a, b in [("rotation",0,1), ("potential",1,0), ("mixed",1,1)]:
        hodge(tables, seed, name, a, b, r, s)
        for t in [Q(1, 2), Q(1), Q(3, 2)]:
            play(tables, seed, name, a, b, r, s, t, "grid")
        if a*b == 0:
            t = Q(1+d("rot", 3), 4) if b else Q(1+d("pot", 3), 2)
            scores[name] = play(tables, seed, name, a, b, r, s, t, "paired")
    return scores


def counts(tables, seed, backward, drive):
    J = [Q(drive, 3)]*3
    A = [Q(2*b+drive, 3) for b in backward]
    loss = sum(2*j*j/x for j, x in zip(J, A, strict=True))
    scores = []
    for name, w in [("optimal", [J[i]/A[i] for i in range(3)]),
                    ("unit", [1,1,1]), ("edge", [1,0,0]), ("blind", [1,-1,0])]:
        m, V = dot(w, J), dot([x*x for x in w], A)
        score = V*loss/m**2 if m else "undefined"
        check(V > 0 and loss > 0 and ((not m and name == "blind") or
              (m and score >= 2 and (score == 2) == (len(set(A)) == 1 and name == "unit"
                                                    or name == "optimal"))), "precision")
        scores.append(score)
        tables.put("counts", seed=seed, estimator=name, reverse=vec(backward), drive=drive,
                   J=vec(J), A=vec(A), weights=vec(w), mean=m, variance=V, S=loss, product=score)
    return tuple(scores[:2])


def discrete(tables, seed, k):
    p, q = Q(k*k, 1+k*k), Q(1, 1+k*k)
    m = p-q
    V = p*(1-m)**2+q*(-1-m)**2
    S = 2*m*m/(p+q)
    upper = m*2*(k-1)
    ratio = V/m**2
    check(ratio*S < ratio*upper <= Q(9, 5) < 2, "step upper")
    tables.put("discrete", seed=seed, k=k, ahead=p, back=q, mean=m, variance=V, S=S,
               sigma_upper=upper, algebraic=ratio*S, entropy_upper=ratio*upper)
    return ratio*upper, Q(2)


def response(tables, seed, a, b):
    idx = range(3)
    gaps = []
    for mode, cw, ccw in [("driven", a, b), ("balanced", Q(a+b, 2), Q(a+b, 2))]:
        f = [[[Q(0), Q(cw, 3), Q(ccw, 3)][(j-i) % 3] for j in idx] for i in idx]
        def current(x):
            return [sum(f[i][j]*x[i]-f[j][i]*x[j] for j in idx) for i in idx]
        for n in (3, 2):
            columns = []
            for j in range(n):
                x = [eye(i, j) for i in idx]
                if n == 2:
                    x[2] = solve([[sum(f[2])]], [-current(x)[2]])[0]
                    check(current(x)[2] == 0, "hidden response")
                columns.append(current(x)[:n])
            M = list(zip(*columns))
            gap = abs(M[0][1]-M[1][0])
            check(all(sum(row) == 0 and sum(col) == 0 for row, col in zip(M, columns, strict=True))
                  and gap == (Q(cw-ccw, 3) if n == 3 else 0), "response")
            tables.put("response", seed=seed, mode=mode, ports=n, forward=cw, reverse=ccw,
                       matrix=flat(M), cross01=M[0][1], cross10=M[1][0], gap=gap)
            if mode == "driven":
                gaps.append(gap)
    return tuple(gaps)


def precision(tables, seed, d):
    return dict(weight=counts(tables, seed, [1+i+d(f"noise{i}", 2) for i in range(3)],
                              1+d("drive", 3)),
                step=discrete(tables, seed, 3+d("odds", 4)),
                terminals=response(tables, seed, (b := 1+d("back", 3))+1+d("push", 3), b))


def analyse(tables, reg):
    family = reg["contrasts"]
    stats = []
    for name, _, _, _, _ in family:
        scores = [row["score"] for row in tables.rows["pairs"] if row["contrast"] == name]
        wins, losses = sum(x > 0 for x in scores), sum(x < 0 for x in scores)
        n = wins+losses
        check(len(scores) == 16, "pair count")
        p = min(Q(1), Q(2*sum(math.comb(n, k) for k in range(1+min(wins, losses))), 2**n))
        stats.append(dict(contrast=name, wins=wins, ties=16-n, losses=losses,
                          mean_score=mean(scores), p=p))
    running = Q(0)
    for i, row in enumerate(sorted(stats, key=lambda x: x["p"])):
        running = min(Q(1), max(running, (len(family)-i)*row["p"]))
        row.update(rank=i+1, holm=running, reject=int(running <= Q(1, 20)))
    for row in stats:
        tables.put("summary", **row)


def main(out):
    reg = registration()
    tables = Tables()
    # Unpaired fixtures never enter the sign tests.
    assignment(tables, "fixed", "base", [[1,0,3], [3,1,0], [0,3,1]])
    axis(tables, "fixed", "concave", 0, Q(-1), 2, Q(3))
    counts(tables, "fixed", [1]*3, 1)
    discrete(tables, "fixed", 3)
    response(tables, "fixed", 2, 1)
    for seed in reg["seeds"]:
        def d(key, n):
            return draw(seed, key, n)
        scores = {}
        for block in [routing, sampling, steps, precision]:
            scores.update(block(tables, seed, d))
        check(len(scores) == len(reg["contrasts"]) == 20, "contrast count")
        for name, _, _, direction, _ in reg["contrasts"]:
            x, y = scores[name]
            tables.put("pairs", seed=seed, contrast=name, first=x, second=y,
                       score=x-y if direction == "max" else y-x)
    analyse(tables, reg)
    tables.save(out)


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT)
