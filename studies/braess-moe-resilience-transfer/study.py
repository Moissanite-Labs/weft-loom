#!/usr/bin/env -S python3 -I -B
"""Preregistered synthetic transfer experiments. All discrete tests use exact arithmetic."""
import argparse
import csv
import hashlib
import json
import math
import random
from collections import Counter, deque
from fractions import Fraction as Q
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DIGEST = "66229f2dd4ab9b9f93e64b5cfd7a2937dcfce7f4803752d991c48977a5c8037f"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def registration():
    data = (ROOT / "PREREGISTRATION.json").read_bytes()
    require(hashlib.sha256(data).hexdigest() == DIGEST, "protocol digest")
    require((ROOT / "PREREGISTRATION.sha256").read_text() ==
            DIGEST + "  PREREGISTRATION.json\n", "protocol sidecar")
    return json.loads(data)


def mean(items):
    items = list(items)
    return sum(items, Q(0)) / len(items)


def rng(seed, *keys):
    return random.Random("|".join(map(str, (seed, *keys))))


def packed(values):
    return " ".join(map(str, values))


def dump(path, rows):
    with path.open("w", newline="", encoding="utf-8") as f:
        out = csv.DictWriter(f, list(rows[0]), lineterminator="\n")
        out.writeheader()
        for row in rows:
            require(row.keys() == rows[0].keys(), str(path))
            out.writerow({k: format(v, ".12g") if isinstance(v, float) else v
                          for k, v in row.items()})


# Affine delays in units of 1/600. A unit of normalised flow is 300 tokens.
ROUTES = ((0, 2), (1, 3), (0, 4, 3))
GAMES = {
    "wardrop": ((2, 0, 0, 2, 0), (0, 600, 600, 0, 0), (225, 330, 330, 225, 330)),
    "thermal": ((1, 2, 2, 1, 1), (0,)*5, (330,)*5),
}


def loads(x, y, z):
    return (x+z, y, x, y+z, z)


def delays(game, counts):
    a, b, _ = GAMES[game]
    times = [i*f+j for i, j, f in zip(a, b, loads(*counts))]
    return [sum(times[i] for i in path) for path in ROUTES]


def potential(game, counts, n, experts, rule):
    a, b, _ = GAMES[game]
    f = loads(*counts)
    if rule in ("priced", "oracle"):
        return sum((i*v+j)*v for i, j, v in zip(a, b, f))
    # Private marginal cost at occupancy j is a*j+b. Add the post-choice
    # probability gradient alpha*E*j/n. Multiply by 2*100*n to keep integers.
    hundred_alpha = {"top1": 0, "aux": 1, "strong": 100}[rule]
    return (100*n*sum((i*(v+1)+2*j)*v for i, j, v in zip(a, b, f))
            + 600*hundred_alpha*experts*sum(v*(v+1) for v in counts))


@lru_cache(None)
def plan(game, n, opened, rule):
    # Symmetry and convexity: at fixed z the two outer counts differ by at most one.
    # A feasible unbraced split saturates the two congestible workers, so no LP library is needed.
    caps = GAMES[game][2]
    m = min(n, 2*caps[0]) if rule == "oracle" else n
    options = []
    for z in range(m+1 if opened else 1):
        x = (m-z)//2
        c = (x, m-z-x, z)
        if rule == "oracle" and any(v > cap for v, cap in zip(loads(*c), caps)):
            continue
        options.append((potential(game, c, n, 2+opened, rule), z, c))
    return min(options)[2]


def logit(game, n, opened, temperature, uniforms):
    # Symmetry reduces the logit fixed point to one strictly monotone equation.
    lo, hi = 0., 1.
    if opened:
        for _ in range(64):
            z = (lo+hi)/2
            x = (1-z)/2
            a, _, b = delays(game, (n*x, n*x, n*z))
            p = 1/(1+2*math.exp((b-a)/(600*temperature)))
            if z > p:
                hi = z
            else:
                lo = z
    z = (lo+hi)/2 if opened else 0.
    return [0 if u < (1-z)/2 else 1 if u < 1-z else 2 for u in uniforms]


def train_gate(game, opened, inputs, alpha):
    """Shared route biases, exact softmax gradient. Hard dispatch statistics detached."""
    n, e = len(inputs), 2+opened
    bias = [0.]*3
    for step in range(49):
        scales = [math.exp(b) for b in bias]
        probs, chosen = [], []
        for a, b, c in inputs:
            x, y, z = a*scales[0], b*scales[1], c*scales[2] if opened else 0.
            s = x+y+z
            probs.append((x/s, y/s, z/s))
            chosen.append(0 if x >= y and x >= z else 1 if y >= z else 2)
        if step == 48:
            return chosen
        freq = [chosen.count(i) for i in range(3)]
        u, v, w = [cost/600+alpha*e*f/n for cost, f in zip(delays(game, freq), freq)]
        g0 = g1 = g2 = 0.
        for x, y, z in probs:
            avg = x*u+y*v+z*w
            g0 += x*(u-avg)
            g1 += y*(v-avg)
            g2 += z*(w-avg)
        bias = [b-.5*g/n for b, g in zip(bias, (g0, g1, g2))]
    raise RuntimeError("gate")


def dispatch(seed, game, case, n, opened, rule, choices, order):
    cap = GAMES[game][2]
    counts = tuple(choices.count(i) for i in range(3))
    times = delays(game, counts)
    used, served = [0]*5, 0
    for index in order:
        r = choices[index]
        if r < 0:
            continue
        if all(used[e] < cap[e] for e in ROUTES[r]):
            served += 1
            for e in ROUTES[r]:
                used[e] += 1
    require(all(v <= c for v, c in zip(used, cap)), "dispatch slots")
    if rule == "oracle":
        require(served == min(n, 2*cap[0]), "oracle cut")
    total = sum(v*t for v, t in zip(counts, times))
    attempted = sum(counts)
    tail = sorted(times[r] for r in choices if r >= 0)[(99*attempted-1)//100]
    return dict(seed=seed, game=game, case=case, tokens=n, open=opened, rule=rule,
                x=counts[0], y=counts[1], z=counts[2], slots=packed(cap),
                offered=packed(loads(*counts)), used=packed(used), attempted=attempted,
                served=served, drops=n-served, drop=Q(n-served, n),
                mean=Q(total, 600*attempted), loss=Q(total, 600*300), p99=Q(tail, 600))


def routing(seed):
    rows = []
    for game, base, jitter, fixed in (("wardrop", 270, 12, [150,200,210,300,360,450,600,630]),
                                     ("thermal", 600, 15, [540,550,600,660,680])):
        g = rng(seed, game)
        cases = [("central", base+g.randint(-jitter, jitter))]
        if game == "wardrop":
            cases.append(("burst", base+g.randint(-135, 135)))
        for case, n in cases + [("fixed", i) for i in fixed]:
            g = rng(seed, game, case, n)
            order = list(range(n))
            g.shuffle(order)
            uniforms = [g.random() for _ in order]
            inputs = [tuple(math.exp(g.uniform(-.1, .1)) for _ in range(3)) for _ in order]
            for opened in (0, 1):
                arms = {}
                for rule in ("top1", "aux", "strong", "priced", "oracle"):
                    x, y, z = plan(game, n, opened, rule)
                    arms[rule] = [0]*x+[1]*y+[2]*z+[-1]*(n-x-y-z)
                for label, t in (("cold", .03), ("hot", 2.)):
                    arms[label] = logit(game, n, opened, t, uniforms)
                arms["balanced"] = [i % (2+opened) for i in range(n)]
                if case == "central":
                    for rule, alpha in (("trained", 0.), ("trained_aux", .01), ("trained_strong", 1.)):
                        arms[rule] = train_gate(game, opened, inputs, alpha)
                rows.extend(dispatch(seed, game, case, n, opened, rule, choices, order)
                            for rule, choices in arms.items())
    return rows


# Common exact grounded Laplacian solves for passive workers and consensus.
def laplacian(n, edges, weights):
    a = [[Q(0)]*n for _ in range(n)]
    for (i, j), w in zip(edges, weights, strict=True):
        a[i][i] += w
        a[j][j] += w
        a[i][j] -= w
        a[j][i] -= w
    return a


def solve(a, b):
    m = [row[:] + [Q(t)] for row, t in zip(a, b, strict=True)]
    for i in range(len(m)):
        p = m[i][i]
        require(p > 0, "nonpositive passive pivot")
        m[i] = [x/p for x in m[i]]
        for j in range(len(m)):
            if i != j and m[j][i]:
                m[j] = [x-m[j][i]*y for x, y in zip(m[j], m[i])]
    return [row[-1] for row in m]


def path(edges, dead, s, t):
    todo, seen = deque([(s, [])]), {s}
    while todo:
        v, prefix = todo.popleft()
        if v == t:
            return prefix
        for e, (i, j) in enumerate(edges):
            if e in dead or v not in (i, j):
                continue
            w = j if v == i else i
            if w not in seen:
                seen.add(w)
                todo.append((w, prefix+[(e, 1 if v == i else -1)]))
    return None


def divergence(n, edges, f):
    b = [Q(0)]*n
    for (i, j), x in zip(edges, f, strict=True):
        b[i] += x
        b[j] -= x
    return tuple(b)


@lru_cache(None)
def response(n, edges, dead):
    # Components are grounded separately. A nonzero component sum has no solution.
    weights = [int(i not in dead) for i in range(len(edges))]
    a = laplacian(n, edges, weights)
    groups, keep = [], []
    for i in range(n):
        if not any(i in group for group in groups):
            group = [j for j in range(n) if path(edges, dead, i, j) is not None]
            groups.append(group)
            keep.extend(group[1:])
    sub = [[a[i][j] for j in keep] for i in keep]
    columns = []
    for j in keep:
        v = [Q(0)]*n
        for i, y in zip(keep, solve(sub, [int(i == j) for i in keep])):
            v[i] = y
        columns.append([(v[s]-v[t])*w for (s, t), w in zip(edges, weights)])
    return groups, keep, columns


def flow(edges, b, dead=()):
    groups, keep, columns = response(len(b), edges, tuple(sorted(dead)))
    if any(sum(b[i] for i in group) for group in groups):
        return None
    f = tuple(sum((col[e]*b[i] for col, i in zip(columns, keep)), Q(0))
              for e in range(len(edges)))
    require(divergence(len(b), edges, f) == tuple(b), "conservation")
    return f


def mesh(n):
    pairs = ["01","02","04","12","13","23","24","34"]
    b = [4,1,-1,-1,-3]
    if n == 8:
        pairs += ["25","56","67","74","57"]
        b += [1,-1,0]
    return tuple((int(i), int(j)) for i, j in pairs), b


def predict(edges, b, f, l):
    s, t = edges[l]
    unit = [int(i == s)-int(i == t) for i in range(len(b))]
    h = flow(edges, unit)
    bridge = path(edges, {l}, s, t) is None
    require((h[l] == 1) == bridge, "bridge equivalence")
    if bridge:
        return None
    post = tuple(Q(0) if e == l else v+h[e]*f[l]/(1-h[l]) for e, v in enumerate(f))
    require(post == flow(edges, b, (l,)), "outage factor")
    return post


def cascade(edges, b, cap, first, greedy=False):
    pending, dead, trace = [first], set(), []
    f = list(flow(edges, b))
    peaks = []
    while pending:
        dead.update(pending)
        if greedy:
            for l in pending:
                amount, f[l] = f[l], Q(0)
                if not amount:
                    continue
                route = path(edges, dead, *edges[l])
                if route is None:
                    # No local detour. A synchronous batch cannot wait for a global solve.
                    return 0, trace, peaks
                for e, sign in route:
                    f[e] += sign*amount
            require(divergence(len(b), edges, f) == tuple(b), "detour conservation")
        else:
            f = flow(edges, b, dead)
            if f is None:
                return 0, trace, peaks
        pending = [i for i, v in enumerate(f) if abs(v) > cap[i]]
        if pending:
            peaks.append(tuple(abs(f[i]) for i in pending))
            trace.append(tuple(pending))
    return 1, trace, peaks


def allocate(floor, extra, weights):
    if not extra:
        return tuple(floor)
    total = sum(weights)
    shares = [w*extra//total for w in weights]
    indices = sorted(range(len(weights)), key=lambda i: (-(weights[i]*extra % total), i))
    for i in indices[:extra-sum(shares)]:
        shares[i] += 1
    return tuple(x+y for x, y in zip(floor, shares))


def outages(seed):
    rows, reserves = [], []
    for n in (5, 8):
        edges, b = mesh(n)
        g = rng(seed, "outages", n)
        b = [x*1000+g.randint(-60,60) for x in b[:-1]]
        b.append(-sum(b))
        f = flow(edges, b)
        post = [predict(edges, b, f, l) for l in range(len(edges))]
        require(None not in post, "mesh contains a bridge")
        floors = [max(250, math.ceil(3*abs(x)/2)) for x in f]
        worst = [max(abs(y[e]) for y in post) for e in range(len(edges))]
        need = [max(0, math.ceil(y)-x) for x, y in zip(floors, worst)]
        for tier, extra in (("full", sum(need)), ("tight", 2*sum(need)//5)):
            for arm, weights in (("naive", floors), ("uniform", [1]*len(edges)),
                                 ("guided", need), ("shed", [1]*len(edges)), ("greedy", floors)):
                cap = allocate(floors, extra, weights)
                util = max(abs(x)/c for x, c in zip(f, cap))
                require(sum(cap) == sum(floors)+extra and util <= Q(2,3), "capacity protocol")
                reserves.append(dict(seed=seed, nodes=n, tier=tier, rule=arm, injections=packed(b),
                                     intact=packed(f), floor=packed(floors), worst=packed(worst),
                                     need=packed(need), extra=extra, capacity=packed(cap),
                                     total=sum(cap), pre_util=util))
                for l, after in enumerate(post):
                    if arm == "shed":
                        served = min([1000]+[int(1000*c/abs(v)) for c, v in zip(cap, after) if v])
                        share, trace, peaks = Q(served, 1000), [], []
                        require(all(abs(x)*share <= c for x, c in zip(after, cap)), "admission")
                    else:
                        share, trace, peaks = cascade(edges, b, cap, l, arm == "greedy")
                    rows.append(dict(seed=seed,nodes=n,tier=tier,rule=arm,failed=l,
                                     served=share,blackout=int(share == 0),rounds=len(trace),
                                     trips="/".join(map(packed, trace)),trip_loads="/".join(map(packed, peaks)),
                                     budget=sum(cap),pre_util=util))
    return rows, reserves


def grounded(a):
    return [r[:-1] for r in a[:-1]]


def positive(a):
    # Eliminate by congruence. A zero pivot is not strictly positive.
    m = grounded(a)
    for i in range(len(m)):
        if m[i][i] <= 0:
            return False
        for j in range(i+1, len(m)):
            ratio = m[j][i]/m[i][i]
            for l in range(i+1, len(m)):
                m[j][l] -= ratio*m[i][l]
    return True


def resistance(n, edges, weights, pair):
    i, j = pair
    b = [int(v == i)-int(v == j) for v in range(n)]
    v = solve(grounded(laplacian(n, edges, weights)), b[:-1])+[Q(0)]
    return v[i]-v[j]


def consensus(features, edges, weights, pair, mag):
    # Residual head updates. Measure centred norm so the common mode cannot mask decay.
    links = [(i, j, .1*float(w)) for (i, j), w in zip(edges, weights)]
    links.append((*pair, -.1*float(mag)))
    x = features[:]
    for _ in range(256):
        y = x[:]
        for i, j, w in links:
            t = w*(x[i]-x[j])
            y[i] -= t
            y[j] += t
        x = y
    centre = sum(x)/len(x)
    return math.sqrt(sum((u-centre)**2 for u in x)/sum(u*u for u in features))


def decisions(rule, mag, r, cap):
    if rule == "spectral":
        return mag <= cap, min(mag, cap)
    if rule == "frobenius":
        if 2*mag**2 <= cap**2:
            return True, mag
        return False, float(cap)/math.sqrt(2)
    ok = 1-mag*r > 0
    return ok, mag if ok else Q(99,100)/r


def heads(seed):
    rows, calibrations = [], []
    for n in (3, 6):
        g = rng(seed, "heads", n)
        edges = [(0,1),(1,2)] if n == 3 else [(i,(i+1)%6) for i in range(6)]+[(1,4)]
        pair = (0,2) if n == 3 else (0,3)
        weights = [Q(g.randint(20,140),100) for _ in edges]
        r = resistance(n, edges, weights, pair)
        initial = [g.uniform(-1,1) for _ in range(n)]
        initial = [v-sum(initial)/n for v in initial]
        grid = [("fixed", Q(i,100)) for i in (10,20,28,30,40,60,80,100,140)]
        grid += [("relative", Q(i,100)/r) for i in (95,100,105)]
        for index, (kind, mag) in enumerate(grid):
            truth = positive(laplacian(n, edges+[pair], weights+[-mag]))
            gain = consensus(initial, edges, weights, pair, mag)
            for rule, cap in (("resistance", None), ("spectral", Q(3,10)), ("frobenius", Q(1,2))):
                accept, kept = decisions(rule, mag, r, cap)
                if isinstance(kept, Q):
                    after = positive(laplacian(n, edges+[pair], weights+[-kept]))
                else:
                    # A clipped Frobenius block has magnitude cap/sqrt(2).
                    after = cap**2*r**2 < 2
                new_gain = gain if accept else consensus(initial, edges, weights, pair, kept)
                rows.append(dict(seed=seed, heads=n, cell=index, grid=kind, weights=packed(weights),
                                 R=r, k=-mag, margin=1-mag*r, stable=int(truth), gain=gain,
                                 rule=rule, accept=int(accept), mistake=int(truth != accept),
                                 false_safe=int(not truth and accept), overclip=int(truth and not accept),
                                 retained=kept, safe_loss=float(mag-kept) if truth else 0.,
                                 post_stable=int(after), post_gain=new_gain))
                if rule != "resistance":
                    for level in (10,20,40,60,100):
                        threshold = Q(level,100)
                        ok, _ = decisions(rule, mag, r, threshold)
                        calibrations.append(dict(seed=seed, heads=n, cell=index, rule=rule,
                                                 cap=threshold, mistake=int(ok != truth)))
    return rows, calibrations


def phase(seed):
    g = rng(seed, "phases")
    initial = [g.uniform(-.05,.05) for _ in range(3)]
    rows = []
    for p in (Q(44,25), Q(9,5)):
        x = initial[:]
        for i in range(2001):
            residual = [b-sum(math.sin(a-y) for y in x) for a, b in zip(x, (float(p), -float(p), 0.))]
            if i < 2000:
                x = [a+.05*d for a, d in zip(x, residual)]
        err = max(map(abs, residual))
        rows.append(dict(seed=seed, input=p, cut_margin=2-p, residual=err, locked=int(err < 1e-5),
                         cosine=math.cos(x[0]-x[1])))
    return rows


MASS = (4, 6, 8, 10, 16)
RATE, BAND, TOL = .125, .5, 1e-9


def drift_run(samples, p, m, d, rule, curvature):
    x = velocity = moment = square = 0.
    trajectory = []
    peak = raw = first = 0.
    for i, observation in enumerate(samples, 1):
        grad = (d+curvature)*x-observation
        raw = max(raw, abs(grad))
        if rule == "clip":
            grad = max(-.4, min(.4, grad))
        if rule in ("hb", "clip"):
            velocity = .8*velocity+grad
            step = -velocity/m
        elif rule == "adam":
            moment = .9*moment+.1*grad
            square = .999*square+.001*grad*grad
            step = -(moment/(1-.9**i))/(math.sqrt(square/(1-.999**i))+1e-8)/m
        elif rule == "rms":
            square = .99*square+.01*grad*grad
            step = -grad/(math.sqrt(square)+1e-8)/m
        else:
            require(rule == "gd", rule)
            step = -grad/m
        if i == 1:
            first = abs(step)
        x += step
        trajectory.append(x)
        peak = max(peak, abs(step))
    offset = abs(sum(trajectory[-64:])/64)
    excess = .5*(d+curvature)*(x-p/(d+curvature))**2
    return dict(first=first, peak=peak, raw_grad=raw, offset=offset, excess=excess,
                rate_ok=int(peak <= RATE+TOL), band_ok=int(offset <= BAND+TOL),
                passed=int(peak <= RATE+TOL and offset <= BAND+TOL))


def integral_run(p, m, d, rule):
    k = .5
    x = w = last = amplitude = 0.
    rate = p/m
    for _ in range(512):
        if rule == "midpoint":
            mid = (4*m*w+2*(p-k*x))/(4*m+2*d+k)
            w, x = 2*mid-w, x+mid
            rate = max(rate, abs((p-k*x-d*w)/m))
        else:
            diff = (p-k*x-d*w)/m + (.8*last if rule == "pi_hb" else 0.)
            w += diff
            x += w
            last = diff
            rate = max(rate, abs(diff))
        amplitude = max(amplitude, abs(w))
    require(math.isfinite(amplitude) and math.isfinite(rate), "integral divergence")
    return dict(peak=rate, amplitude=amplitude, passed=int(rate <= RATE+TOL and amplitude <= BAND+TOL))


def shock(seed):
    g = rng(seed, "shock")
    p = Q(g.randint(80,120),100)
    samples = {"clean": [float(p)]*512, "noisy": [float(p)+g.uniform(-.15,.15) for _ in range(512)]}
    rows, integral = [], []
    for m in MASS:
        for d in (1,2,3,4):
            inside = int(p <= Q(m,8) and p <= Q(d,2))
            for name, stream in samples.items():
                for curvature in (0,1):
                    for rule in ("gd","hb","clip","adam","rms"):
                        values = drift_run(stream, float(p), m, d, rule, curvature)
                        rows.append(dict(seed=seed, P=p, M=m, D=d, stream=name, curvature=curvature,
                                         rule=rule, inside=inside, **values))
        for d in (0,1,2):
            for rule in ("midpoint","kick","pi_hb"):
                values = integral_run(float(p), m, d, rule)
                bound = max(8*p, 8*p*p)
                integral.append(dict(seed=seed, P=p, M=m, D=d, k="1/2", rule=rule, wall=bound,
                                     inside=int(m >= bound), **values))
    return rows, integral


def endpoints(route, out, head, drift, integral):
    cells = {(r["game"], r["rule"], r["open"]): r for r in route if r["case"] == "central"}
    def a(rule="top1", opened=1, game="wardrop", key="drop"):
        return cells[game, rule, opened][key]
    def b(rule, tier="full", key="served"):
        return mean(mean(r[key] for r in out if r["nodes"] == n and
                         r["rule"] == rule and r["tier"] == tier) for n in (5,8))
    def c(rule):
        return mean(r["mistake"] for r in head if r["rule"] == rule)
    def d(rule, stream="noisy", key="passed"):
        return mean(r[key] for r in drift if r["rule"] == rule and
                    not r["curvature"] and r["stream"] == stream)
    def i(rule):
        return mean(r["passed"] for r in integral if r["rule"] == rule and r["D"] == 0)
    return {
        "A01": (a(key="p99"), a(opened=0,key="p99")),
        "A02": (a(), a(opened=0)),
        "A03": (a("aux"), a("priced")),
        "A04": (a("hot"), a("priced")),
        "A05": (a(game="thermal"), a(game="thermal",opened=0)),
        "B01": (b("guided"), b("uniform")),
        "B02": (b("guided"), b("naive")),
        "B03": (b("shed","tight"), b("guided","tight")),
        "B04": (b("uniform",key="blackout"), b("guided",key="blackout")),
        "C01": (c("spectral"), c("resistance")),
        "C02": (c("frobenius"), c("resistance")),
        "D01": (d("hb","clean"), d("hb","clean","inside")),
        "D02": (d("clip"), d("hb")),
        "D03": (d("adam"), d("hb")),
        "D04": (d("rms"), d("hb")),
        "D05": (i("midpoint"), i("kick")),
    }


def sign(pos, neg):
    n = pos+neg
    return min(Q(1), Q(2*sum(math.comb(n,j) for j in range(min(pos, neg)+1)), 2**n))


def primary(pairs, spec):
    seeds = spec["seeds"]
    rows = []
    for name in spec["analysis"]["primary"]:
        sub = [p for p in pairs if p["id"] == name]
        require([p["seed"] for p in sub] == seeds, "unpaired "+name)
        pos = sum(p["diff"] > 0 for p in sub)
        neg = sum(p["diff"] < 0 for p in sub)
        rows.append(dict(id=name, left=mean(p["left"] for p in sub), right=mean(p["right"] for p in sub),
                         delta=mean(p["diff"] for p in sub), positive=pos, negative=neg,
                         ties=len(seeds)-pos-neg, p=sign(pos,neg)))
    adjusted = Q(0)
    for k, row in enumerate(sorted(rows, key=lambda r: (r["p"],r["id"]))):
        adjusted = max(adjusted, min(Q(1), row["p"]*(len(rows)-k)))
        reject = adjusted <= Q(1,20)
        row.update(rank=k+1, holm=adjusted, reject=int(reject),
                   outcome="null" if not reject else "support" if row["positive"] > row["negative"] else "reverse")
    return rows


def study(dest):
    spec = registration()
    require(len(set(spec["seeds"])) == len(spec["seeds"]) == 16, "seeds")
    tables = {k: [] for k in ("routing","outages","reserves","heads","thresholds","phase","drift","integral","pairs")}
    for seed in spec["seeds"]:
        route = routing(seed)
        out, reserves = outages(seed)
        head, thresholds = heads(seed)
        drift, integral = shock(seed)
        points = endpoints(route, out, head, drift, integral)
        require(points.keys() == spec["analysis"]["primary"].keys(), "family changed")
        pairs = [dict(seed=seed, id=name, left=l, right=r, diff=l-r) for name,(l,r) in points.items()]
        for name, data, count in zip(tables, (route,out,reserves,head,thresholds,phase(seed),drift,integral,pairs),
                                     (268,210,20,72,240,2,400,45,16), strict=True):
            require(len(data) == count, f"{seed} {name} incomplete")
            tables[name].extend(data)
    tables["primary"] = primary(tables["pairs"], spec)
    dest.mkdir(parents=True, exist_ok=True)
    for name, rows in tables.items():
        dump(dest / (name+".csv"), rows)
    print("protocol", DIGEST)
    print("paired seeds", len(spec["seeds"]), "outcomes", dict(Counter(r["outcome"] for r in tables["primary"])))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT)
    study(parser.parse_args().out)
