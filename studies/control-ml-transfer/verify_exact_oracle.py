"""Check the archive independently by identities, trajectories and exact tests."""
import ast
import csv
import hashlib
import json
import os
import sys
from collections import Counter, deque
from fractions import Fraction as Q
from functools import cache
from pathlib import Path

os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="4", PYTHONDONTWRITEBYTECODE="1")
ROOT = Path(__file__).resolve().parent
DIGEST = "d372be54e8605bb4c34df3289eaf0a350ed6231d9de6015598b957187e7bb6ce"
SCHEMA = {
    "states": "seed t x y head reduced leak drift",
    "probes": "seed sensors r g00 g01 g11 determinant response estimate",
    "routes": "seed dwell t expert x y energy",
    "prediction": "seed regime t x y truth request held held_loss immediate_loss",
    "bands": "seed id gain t disturbance correction residual",
    "limits": "seed id d a gain target margin stable",
    "weights": "seed id d t weight mse",
    "ports": "seed run t p sign product w u v x y energy",
    "observer": "seed run policy t applied innovation x y est_x est_y energy",
    "pairs": "seed id left right effect",
    "contrasts": "id left right forecast wins losses ties mean_effect p holm reject"
}


def check(ok, *info):
    if not ok:
        raise ValueError(info)


def protocol():
    buf = (ROOT / "PREREGISTRATION.json").read_bytes()
    check(hashlib.sha256(buf).hexdigest() == DIGEST, "recipe")
    check((ROOT / "PREREGISTRATION.sha256").read_bytes() ==
          (DIGEST+"  PREREGISTRATION.json\n").encode(), "plan checksum")
    design = json.loads(buf)
    check(design["seeds"] == list(range(1, 17)) and len(design["contrasts"]) == 25, "plan")
    for file in sorted(ROOT.rglob("*.py")):
        tree = ast.parse(file.read_bytes(), filename=file.name)
        for node in ast.walk(tree):
            check(not isinstance(node, ast.Assert), file.name, "bare assertion")
            if isinstance(node, ast.Constant):
                check(not isinstance(node.value, (float, complex)), file.name, "inexact constant")
            if isinstance(node, (ast.Import, ast.ImportFrom)):
                names = [node.module] if isinstance(node, ast.ImportFrom) else [a.name for a in node.names]
                check(all(n.split(".")[0] in sys.stdlib_module_names for n in names), names)
    print("preregistration", DIGEST)
    return design["contrasts"]


class Ledger:
    def __init__(self, path):
        check({f.name for f in path.iterdir()} == {k+".csv" for k in SCHEMA}, "data inventory")
        self.lines = {}
        self.counts = {}
        for name, columns in SCHEMA.items():
            with (path / (name+".csv")).open(encoding="ascii", newline="") as f:
                stream = csv.reader(f, strict=True)
                check(next(stream) == columns.split(), name, "schema")
                self.lines[name] = deque(stream)
            self.counts[name] = len(self.lines[name])

    def take(self, name, *keys):
        check(self.lines[name], name, keys, "missing")
        row = self.lines[name].popleft()
        check(len(row) == len(SCHEMA[name].split()) and
              row[:len(keys)] == list(map(str, keys)), name, keys, row)
        result = [Q(v) for v in row[len(keys):]]
        check(list(map(str, result)) == row[len(keys):], name, keys, "fraction encoding")
        return result

    def match(self, name, *row):
        check(not self.take(name, *row), name, row)

    def finish(self):
        for name in sorted(self.lines):
            check(not self.lines[name], name, "unconsumed")
            print(name, self.counts[name])
        print("all", sum(self.counts.values()), "rows verified")


def draw(seed, label, n, *indices):
    key = ":".join(str(x) for x in [seed, label, *indices])
    return int(hashlib.sha256(key.encode("ascii")).hexdigest(), 16) % n


def state(s, tab):
    a = Q(draw(s, "amp", 32)+1, 8)
    n = 9 + draw(s, "time", 8)
    leak = Q((1-2*draw(s, "sign", 2))*(1+draw(s, "leak", 8)), 16384)
    for t in range(n+1):
        peak, loss = a*2**t, a/2**t
        tab.match("states", s, t, peak, 2*(peak-loss)/3, loss, loss, leak, loss+peak*leak)
    # O^T O for the head alone, then add diag(5,0) from the probe.
    r = Q(1+draw(s, "mode", 32), 16)
    tab.match("probes", s, 1, r, Q(5, 4), Q(-15, 8), Q(45, 16), 0, 0, 0)
    tab.match("probes", s, 2, r, Q(25, 4), Q(-15, 8), Q(45, 16), Q(225, 16), 45, r)
    return {"H1": (loss, peak), "H2": (loss, loss), "H3": (0, r*r),
            "H4": (a*abs(Q(1, 64)+64*leak), a/64)}


def routes(s, tab):
    energies = {}
    r = Q(draw(s, "scale", 16)+1, 8)
    for d in (1, 3, 4):
        a, b = 3*r, r
        for base in range(0, 24, d):
            transpose = (base//d) % 2 == 0
            for m in range(1, d+1):
                # Nilpotent part squares to zero. Compute a whole block from its start.
                coeff = Q(8*m, 3)
                x = (a if transpose else a+coeff*b)/2**m
                y = (b+coeff*a if transpose else b)/2**m
                tab.match("routes", s, d, base+m-1, int(transpose), x, y, x*x+y*y)
            a, b = x, y
        energies[d] = a*a+b*b
    check(energies[1] == 10*r*r*Q(81, 16)**12, s, "growth law")
    pairs = {"R1": (energies[4], energies[1]), "R2": (energies[4], energies[3])}
    for label, key in [("abrupt", "R3"), ("quiet", "R4")]:
        error = [Q(0), Q(0)]
        for t in range(24):
            x, y = [Q(draw(s, tag, 16, t)+1, 8) for tag in ("x", "y")]
            block, offset = divmod(t, 4)
            if key == "R3":
                held = block % 2
                req = truth = held ^ int(offset > draw(s, "switch", 3, block))
            else:
                truth = draw(s, "base", 2)
                req = truth ^ int(draw(s, "noise", 4, t) == 0)
                held = truth ^ int(draw(s, "noise", 4, t-offset) == 0)
            wrong = Q(16, 9)*(x*x+y*y)
            scores = [wrong*(expert != truth) for expert in (held, req)]
            tab.match("prediction", s, label, t, x, y, truth, req, held, *scores)
            error = [a+b for a, b in zip(error, scores)]
        pairs[key] = tuple(error)
    return pairs


def bands(s, tab):
    a, b = Q(1+draw(s, "level", 16), 4), Q(1+draw(s, "ripple", 8), 4)
    pairs = {}
    for tag, dc, ny, weaker in [("W1", a, 0, 0), ("W2", 0, b, 0),
                                 ("W3", a, b, Q(1, 2)), ("W4", 0, 0, 0)]:
        values = []
        for g in [1, weaker]:
            for t in range(16):
                d = dc + (-1)**t*ny
                res = (1-g)*dc + (1+g)*(-1)**t*ny
                if tag == "W4":
                    d = a*(t == 0)
                    res = d - g*a*(t == 1)
                tab.match("bands", s, tag, g, t, d, d-res, res)
            if tag == "W4":
                values.append((1+g*g)*a*a/16)
            else:
                values.append((1-g)**2*dc**2 + (1+g)**2*ny**2)
        pairs[tag] = tuple(values)
    check((pairs["W3"][0] < pairs["W3"][1]) == (a*a > 7*b*b), s, "crossover")
    return pairs


def schur(a, gain, delay):
    # Reduce z^(d+1) - a z^d + K by reflected polynomials.
    coeff = [1, -a] + [0]*delay
    coeff[-1] += gain
    while len(coeff) > 1:
        first, last = coeff[0], coeff[-1]
        if abs(last) >= abs(first):
            return 0
        coeff = [first*x-last*y for x, y in zip(coeff, reversed(coeff))][:-1]
    return 1


def updates(s, tab):
    target = Q(draw(s, "target", 32)+1, 8)
    e0 = Q(draw(s, "start", 12)+1, 4)
    low = Q(144, 233)
    cases = [
        ("D1", 2, 1, low, 60, Q(1, 54289)), ("D2", 2, 1, Q(89, 144), 60, Q(-1, 20736)),
        ("D3", 1, Q(-1, 2), Q(3, 4), 40, Q(1, 4)), ("D3", 0, Q(-1, 2), Q(3, 4), 40, Q(-1, 4)),
        ("D4", 1, 1, Q(5, 4), 40, Q(-1, 4)), ("D4", 0, 1, Q(5, 4), 40, Q(3, 4)),
        ("D5", 2, 1, low, 1, Q(1, 54289)), ("D5", 0, 1, low, 1, low)]
    result = {}
    for tag, d, a, k, n, margin in cases:
        stable = schur(a, k, d)
        check(stable == int(margin > 0), tag, d, "root condition")
        tab.match("limits", s, tag, d, a, k, target, margin, stable)
        e = {}
        for t in range(-2, n+1):
            weight, mse = tab.take("weights", s, tag, d, t)
            e[t] = weight-target
            check(mse == e[t]**2, s, tag, d, t, "loss")
            if t <= 0:
                initial = e0 if t == 0 or tag == "D5" else Q(draw(s, "hist", 17, t+2)-8, 4)
                check(e[t] == initial, s, tag, d, t, "history")
            else:
                check(a*e[t-1]-e[t] == k*e[t-d-1], s, tag, d, t, "gradient")
        losses = result.setdefault(tag, [])
        if n == 1:
            losses.append(((1-low)*e0)**2)
        else:
            for begin in ([41, 21] if n == 60 else [21]):
                losses.append(sum(q*q for t, q in e.items() if begin <= t < begin+20)/20)
    return result


def ports(s, tab):
    start = Q(draw(s, "common", 16)+1, 8)
    for label, p, sign in [("large", Q(2+draw(s, "gain", 9)), -1), ("small", Q(1, 5), -1),
                           ("skew", Q(1, 2), -1), ("positive", Q(1, 2), 1),
                           ("weak", Q(1, 5), 1), ("driven", Q(1, 5), 1)]:
        driven = label == "driven"
        x = y = Q(0) if driven else start
        sum_u = sum_w = Q(0)
        check(1-sign*p*p != 0, "unique solution")
        for t in range(16 if driven else 8):
            w = Q(draw(s, "drive", 17, t)-8, 4) if driven else 0
            u, v, xx, yy, energy = tab.take("ports", s, label, t, p, sign, (3*p)**2, w)
            check(v == p*(x+u) and u-w == sign*p*(y+v), s, label, t, "port law")
            check(2*(xx-u) == x and 2*(yy-v) == y, s, label, t, "state law")
            check(energy == xx*xx+yy*yy, s, label, t, "storage")
            if sign < 0:
                check(4*energy == x*x+y*y, s, label, t, "supply cancellation")
            elif not driven:
                factor = Q(3, 2) if label == "positive" else Q(3, 4)
                check(xx == yy == x*factor, s, label, t, "common mode")
            x, y = xx, yy
            sum_u += u*u
            sum_w += w*w
    check(256*sum_u <= 625*sum_w, s, "finite gain")
    initial = 2*start**2
    contracted = initial/4**8
    return {"P1": (contracted, contracted), "P2": (contracted, initial*Q(3, 2)**16),
            "P3": (initial*Q(3, 4)**16, initial), "P4": (Q(256, 625)*sum_u, sum_w)}


def observer(s, tab):
    start = draw(s, "phase", 2)+2*draw(s, "turn", 2)
    circle = [2, -4, -2, 4]
    last = {}
    for label, policies in [("cycle", ["clipped", "linear", "ternary"]),
                            ("tiny", ["ternary", "clipped"]), ("shock", ["clipped", "linear"])]:
        for mode in policies:
            cycle = label == "cycle"
            if cycle:
                x, y = Q(circle[start]), Q(circle[(start+1) % 4])
            else:
                x = Q(draw(s, "tiny", 17)-8, 32)
                y = Q(draw(s, "small", 8)+1, 32)
            # Evolve the estimation error autonomously, using A - L C.
            dx, dy = Q(0), -Q(9+draw(s, "shock", 16), 4) if label == "shock" else Q(0)
            for t in range(48 if cycle else 2 if label == "shock" else 1):
                request = 2*(dy-y)
                if mode == "linear":
                    applied = request
                elif mode == "clipped":
                    applied = -1 if request < -1 else 1 if request > 1 else request
                else:
                    applied = int(request > Q(1, 2))-int(request < Q(-1, 2))
                innovation = dx
                dx, dy = dy-Q(3, 10)*dx, Q(3, 10)*dy-Q(9, 100)*dx
                x, y = y, applied+Q(3, 10)*(y-3*x)
                tab.match("observer", s, label, mode, t, applied, innovation,
                          x, y, x-dx, y-dy, x*x+y*y)
                if cycle and mode != "linear":
                    check(x == circle[(start+t+1) % 4] and x*x+y*y == 20 and dx == dy == 0,
                          s, mode, t, "four phases")
                if label == "shock" and t == 1:
                    check(innovation != 0 and dx == dy == 0, s, mode, "two-step recovery")
                else:
                    last[label, mode] = x*x+y*y
    return {"Q1": (20, last["cycle", "linear"]), "Q2": (20, 20),
            "Q3": (last["tiny", "ternary"], last["tiny", "clipped"]),
            "Q4": (last["shock", "clipped"], last["shock", "linear"])}


@cache
def fair(n):
    # Enumerate the full null law, including its centre for even n.
    return Counter(abs(2*word.bit_count()-n) for word in range(1 << n))


def statistics(tab, contrasts, effects):
    raw, counts = {}, {}
    for key, sample in effects.items():
        wins = len([x for x in sample if x > 0])
        losses = len([x for x in sample if x < 0])
        n = wins+losses
        counts[key] = wins, losses, sample.count(0)
        extreme = sum(v for k, v in fair(n).items() if k >= abs(wins-losses))
        raw[key] = Q(extreme, 1 << n)
    print("id wins losses ties p holm reject")
    rejected = Counter()
    for key, left, right, forecast in contrasts:
        p = raw[key]
        # Each distinct threshold uses its full at-risk count, including ties.
        adj = min(Q(1), max(q*sum(v >= q for v in raw.values()) for q in set(raw.values()) if q <= p))
        reject = int(20*adj <= 1)
        w, l, t = counts[key]
        mean = sum(effects[key], Q(0))/16
        tab.match("contrasts", key, left, right, forecast, w, l, t, mean, p, adj, reject)
        print(key, w, l, t, p, adj, reject)
        if reject:
            rejected["left" if w > l else "right"] += 1
    print("paired signs", *(sum(values) for values in zip(*counts.values())))
    print("Holm rejections", sum(rejected.values()), "left", rejected["left"], "right", rejected["right"])


def verify(path):
    contrasts = protocol()
    tab = Ledger(path)
    effects = {key: [] for key, *_ in contrasts}
    for s in range(1, 17):
        scores = {}
        for test in (state, routes, bands, updates, ports, observer):
            scores.update(test(s, tab))
        check(list(scores) == list(effects), "contrast order")
        for key, (a, b) in scores.items():
            tab.match("pairs", s, key, a, b, b-a)
            effects[key].append(b-a)
    statistics(tab, contrasts, effects)
    tab.finish()


if __name__ == "__main__":
    check(len(sys.argv) <= 2, "expected an optional table directory")
    verify(Path(sys.argv[1]) if len(sys.argv) == 2 else ROOT / "data")
