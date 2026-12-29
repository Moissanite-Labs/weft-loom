"""Generate the locked synthetic experiment with rational arithmetic."""
import csv
import hashlib
import json
import math
import os
import sys
from fractions import Fraction as F
from pathlib import Path

os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="4", PYTHONDONTWRITEBYTECODE="1")
ROOT = Path(__file__).resolve().parent
LOCK = "d372be54e8605bb4c34df3289eaf0a350ed6231d9de6015598b957187e7bb6ce"
HALF = F(1, 2)
SHEAR = F(4, 3)


def require(condition, label):
    if not condition:
        raise ValueError(label)


def design():
    raw = (ROOT / "PREREGISTRATION.json").read_bytes()
    require(hashlib.sha256(raw).hexdigest() == LOCK, "plan changed")
    require((ROOT / "PREREGISTRATION.sha256").read_bytes() ==
            (LOCK + "  PREREGISTRATION.json\n").encode(), "plan digest")
    return json.loads(raw)


class Tables:
    def __init__(self):
        self.rows = {}

    def add(self, name, **fields):
        header, rows = self.rows.setdefault(name, (list(fields), []))
        require(header == list(fields), name)
        values = tuple(fields.values())
        require(all(type(x) in (str, int, F) for x in values), (name, values))
        rows.append(values)

    def save(self, path):
        path.mkdir(exist_ok=True, parents=True)
        for name, (columns, rows) in sorted(self.rows.items()):
            with (path / (name + ".csv")).open("w", encoding="ascii", newline="") as stream:
                writer = csv.writer(stream, lineterminator="\n")
                writer.writerow(columns)
                writer.writerows(rows)
            print(name, len(rows))


class Case:
    def __init__(self, seed, tables):
        self.seed = seed
        self.tables = tables

    def draw(self, tag, *indices):
        key = ":".join(map(str, (self.seed, tag, *indices))).encode("ascii")
        return int.from_bytes(hashlib.sha256(key).digest(), "big")

    def u(self, tag, m, *indices):
        return 1 + self.draw(tag, *indices) % m

    def bit(self, tag):
        return self.draw(tag) % 2

    def record(self, table, **fields):
        self.tables.add(table, seed=self.seed, **fields)


def hidden(c):
    a, horizon = F(c.u("amp", 32), 8), 8 + c.u("time", 8)
    leak = F((-1)**c.bit("sign") * c.u("leak", 8), 16384)
    x, y, z = a, F(0), a
    for t in range(horizon + 1):
        head = x - 3*y/2
        drift = head + leak*x
        c.record("states", t=t, x=x, y=y, head=head, reduced=z, leak=leak, drift=drift)
        if t == 6:
            early = abs(drift), abs(head)
        if t < horizon:
            x, y, z = 2*x, x + y/2, z/2

    r = F(c.u("mode", 32), 16)
    errors = {}
    for sensors in (1, 2):
        # Rows of C and CA, with an optional measurement of coordinate one.
        rows = [(1, F(-3, 2)), (HALF, F(-3, 4))]
        if sensors == 2:
            rows.extend([(1, 0), (2, 0)])
        g00 = sum(i*i for i, j in rows)
        g01 = sum(i*j for i, j in rows)
        g11 = sum(j*j for i, j in rows)
        template = [3*i + 2*j for i, j in rows]
        measured = [i*(3*r) + j*(2*r) for i, j in rows]
        denom = sum(v*v for v in template)
        estimate = sum(v*w for v, w in zip(template, measured)) / denom if denom else F(0)
        errors[sensors] = (estimate-r)**2
        c.record("probes", sensors=sensors, r=r, g00=g00, g01=g01, g11=g11,
                 determinant=g00*g11-g01*g01, response=denom, estimate=estimate)
    return {"H1": (abs(head), max(abs(x), abs(y))), "H2": (abs(head), abs(z)),
            "H3": (errors[2], errors[1]), "H4": early}


def expert(i, x, y):
    if i:
        return x/2, SHEAR*x+y/2
    return x/2+SHEAR*y, y/2


def routing(c):
    end = {}
    for dwell in (1, 3, 4):
        r = F(c.u("scale", 16), 8)
        x, y = 3*r, r
        for t in range(24):
            i = 1 - (t//dwell) % 2
            x, y = expert(i, x, y)
            c.record("routes", dwell=dwell, t=t, expert=i, x=x, y=y, energy=x*x+y*y)
        end[dwell] = x*x+y*y
    totals = {}
    for regime in ("abrupt", "quiet"):
        slow, fast = F(0), F(0)
        for t in range(24):
            x, y = F(c.u("x", 16, t), 8), F(c.u("y", 16, t), 8)
            if regime == "abrupt":
                truth = (t//4 + int(t % 4 >= c.u("switch", 3, t//4))) % 2
                request = truth
            else:
                truth = c.bit("base")
                request = truth ^ int(c.u("noise", 4, t) == 1)
            if t % 4 == 0:
                held = request
            target = expert(truth, x, y)
            losses = [sum((a-b)**2 for a, b in zip(expert(i, x, y), target))
                      for i in (held, request)]
            slow += losses[0]
            fast += losses[1]
            c.record("prediction", regime=regime, t=t, x=x, y=y, truth=truth,
                     request=request, held=held, held_loss=losses[0], immediate_loss=losses[1])
        totals[regime] = slow, fast
    return {"R1": (end[4], end[1]), "R2": (end[4], end[3]),
            "R3": totals["abrupt"], "R4": totals["quiet"]}


def waterbed(c):
    level, ripple = F(c.u("level", 16), 4), F(c.u("ripple", 8), 4)
    series = {"W1": [level]*16, "W2": [ripple, -ripple]*8,
              "W3": [level+ripple, level-ripple]*8, "W4": [level]+[F(0)]*15}
    scores = {}
    for label, signal in series.items():
        values = []
        for gain in (F(1), HALF if label == "W3" else F(0)):
            prev = signal[-1]
            total = F(0)
            for t, d in enumerate(signal):
                correction = gain*prev
                residual = d-correction
                total += residual**2
                c.record("bands", id=label, gain=gain, t=t, disturbance=d,
                         correction=correction, residual=residual)
                prev = d
            values.append(total/16)
        scores[label] = tuple(values)
    return scores


def delay(c):
    target = F(c.u("target", 32), 8)
    hist = [target + F(c.u("hist", 17, j)-9, 4) for j in range(2)]
    start = target + F(c.u("start", 12), 4)
    low, high = F(144, 233), F(89, 144)

    def train(label, a, gain, d, steps):
        w = ([start]*2 if label == "D5" else hist) + [start]
        for t in range(steps):
            w.append(target + a*(w[-1]-target) - gain*(w[-1-d]-target))
        # Strict conditions for the first, second and third degree polynomials.
        margins = [(1+a-gain, gain+1-a), (1+gain-a, 1+gain+a, 1-gain),
                   (1-a+gain, 1+a-gain, 1-gain*gain-a*gain)][d]
        c.record("limits", id=label, d=d, a=a, gain=gain, target=target,
                 margin=min(margins), stable=int(min(margins) > 0))
        loss = {}
        for t, weight in enumerate(w, -2):
            loss[t] = (weight-target)**2
            c.record("weights", id=label, d=d, t=t, weight=weight, mse=loss[t])
        return loss

    def window(loss, last):
        return sum(loss[t] for t in range(last-19, last+1))/20

    pairs = {}
    for label, gain in (("D1", low), ("D2", high)):
        loss = train(label, 1, gain, 2, 60)
        pairs[label] = window(loss, 60), window(loss, 40)
    for label, a, gain in (("D3", -HALF, F(3, 4)), ("D4", 1, F(5, 4))):
        pairs[label] = tuple(window(train(label, a, gain, d, 40), 40) for d in (1, 0))
    pairs["D5"] = tuple(train("D5", 1, low, d, 1)[1] for d in (2, 0))
    return pairs


def coupling(c):
    common = F(c.u("common", 16), 8)
    small = F(1, 5)

    def run(name, p, sign, driven=False):
        x = y = F(0) if driven else common
        err = drive = F(0)
        for t in range(16 if driven else 8):
            w = F(c.u("drive", 17, t)-9, 4) if driven else F(0)
            u = (w + sign*p*(y+p*x))/(1-sign*p*p)
            v = p*(x+u)
            x, y = x/2+u, y/2+v
            err += u*u
            drive += w*w
            c.record("ports", run=name, t=t, p=p, sign=sign, product=9*p*p,
                     w=w, u=u, v=v, x=x, y=y, energy=x*x+y*y)
        return x*x+y*y, ((1-9*p*p)**2*err, drive)

    return {"P1": (run("large", F(1+c.u("gain", 9)), -1)[0], run("small", small, -1)[0]),
            "P2": (run("skew", HALF, -1)[0], run("positive", HALF, 1)[0]),
            "P3": (run("weak", small, 1)[0], 2*common**2),
            "P4": run("driven", small, 1, True)[1]}


def quantized(c):
    phase = c.bit("phase") + 2*c.bit("turn")
    orbit = [(2, -4), (-4, -2), (-2, 4), (4, 2)]
    tiny = (F(c.u("tiny", 17)-9, 32), F(c.u("small", 8), 32))

    def run(name, kind):
        x, y = map(F, orbit[phase] if name == "cycle" else tiny)
        a, b = x, y
        if name == "shock":
            b += F(c.u("shock", 16), 4)+2
        # The extra shock step diagnoses estimation error after the scored step.
        horizon = 48 if name == "cycle" else 1
        for t in range(horizon + int(name == "shock")):
            u = -2*b
            if kind != "linear":
                u = max(F(-1), min(F(1), u))
            if kind == "ternary":
                u = F(round(u))
            innovation = x-a
            x, y = y, (-9*x+3*y)/10 + u
            a, b = b + 3*innovation/10, (-9*a+3*b)/10 + u - 81*innovation/100
            c.record("observer", run=name, policy=kind, t=t, applied=u, innovation=innovation,
                     x=x, y=y, est_x=a, est_y=b, energy=x*x+y*y)
            if t+1 == horizon:
                score = x*x+y*y
        return score

    clip = run("cycle", "clipped")
    return {"Q1": (clip, run("cycle", "linear")), "Q2": (run("cycle", "ternary"), clip),
            "Q3": (run("tiny", "ternary"), run("tiny", "clipped")),
            "Q4": (run("shock", "clipped"), run("shock", "linear"))}


def sign_test(wins, losses):
    n = wins + losses
    tail = sum(math.comb(n, j) for j in range(min(wins, losses)+1))
    return min(F(1), F(2*tail, 2**n))


def generate(path):
    out = Tables()
    plan = design()
    effects = {key: [] for key, *_ in plan["contrasts"]}
    require(len(effects) == len(plan["contrasts"]), "duplicate tests")
    for seed in plan["seeds"]:
        case = Case(seed, out)
        scores = {}
        for experiment in (hidden, routing, waterbed, delay, coupling, quantized):
            pairs = experiment(case)
            require(not scores.keys() & pairs.keys(), "duplicate scores")
            scores.update(pairs)
        require(scores.keys() == effects.keys(), "test coverage")
        for key, (left, right) in scores.items():
            effects[key].append(right-left)
            out.add("pairs", seed=seed, id=key, left=left, right=right, effect=right-left)

    tests = {}
    for key, series in effects.items():
        w, l = sum(x > 0 for x in series), sum(x < 0 for x in series)
        tests[key] = (w, l, len(series)-w-l, sum(series, F(0))/len(series), sign_test(w, l))
    adjusted = {}
    running = F(0)
    for index, key in enumerate(sorted(tests, key=lambda k: (tests[k][-1], k))):
        running = max(running, min(F(1), (len(tests)-index)*tests[key][-1]))
        adjusted[key] = running
    for key, left, right, forecast in plan["contrasts"]:
        w, l, t, mean, p = tests[key]
        out.add("contrasts", id=key, left=left, right=right, forecast=forecast,
                wins=w, losses=l, ties=t, mean_effect=mean, p=p, holm=adjusted[key],
                reject=int(adjusted[key] <= F(1, 20)))
    out.save(path)


if __name__ == "__main__":
    require(len(sys.argv) <= 2, "expected an optional output directory")
    generate(Path(sys.argv[1]) if len(sys.argv) == 2 else ROOT / "data")
