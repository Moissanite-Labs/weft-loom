"""Preregistered synthetic CPU experiment. Only the Python standard library is used."""
import csv
import hashlib
import json
import os
import sys
from bisect import bisect_left
from fractions import Fraction as F
from math import comb
from pathlib import Path
from random import Random
from statistics import median

ROOT = Path(__file__).resolve().parent
SEAL = "ce25f673b5722d2164f540be11e9f471b66da810c5459d1080302f86b8645441"
SLOTS = 10**12
BATCH = 2048


def require(ok, why):
    if not ok:
        raise ValueError(why)


def protocol():
    data = (ROOT / "PREREGISTRATION.json").read_bytes()
    require(hashlib.sha256(data).hexdigest() == SEAL, "preregistration digest")
    require((ROOT / "PREREGISTRATION.sha256").read_text() ==
            f"{SEAL}  PREREGISTRATION.json\n", "seal")
    plan = json.loads(data)
    os.environ.update(plan["resources"])
    return plan


def routing(seed, write):
    rng = Random(1000 + seed)
    j, amplitude, target = rng.randrange(10), F(rng.randint(1, 20), 20), rng.randrange(10)
    a = [10] + [1]*9
    hub = max(range(10), key=lambda i: a[i]**2)
    result = {}
    for arm, dense, hit, cap in [
        ("linear", False, None, None), ("hub", False, hub, None),
        ("uniform", False, -1, None), ("random", False, target, None),
        ("clip", False, None, F(909, 1000)), ("sat24", False, None, F(1, 4)),
        ("sat_hub", False, hub, F(1, 4)), ("sat_uniform", False, -1, F(1, 4)),
        ("dense_hub", True, hub, None), ("dense_uniform", True, -1, None)
    ]:
        x = [amplitude if i == j else F(0) for i in range(10)]
        keep = [F(909, 1000) if hit == -1 else F(9, 100) if hit == i else F(1)
                for i in range(10)]
        for t in range(1, 25):
            if dense:
                u, v = sum(x[:5]), sum(x[5:])
                z = [u/5 + v/100]*5 + [v/5 + u/100]*5
            else:
                value = sum(g*w for g, w in zip(a, x))/19
                z = [g*value for g in a]
            x = [k*y for k, y in zip(keep, z)]
            if cap is not None:
                x = [min(y, cap) for y in x]
            require(min(x) >= 0, "negative routing fault")
            if t in (6, 24):
                write([seed, j, amplitude, target, arm, t, *x, sum(x)])
                if arm == "sat24" and t == 6:
                    result["sat6"] = sum(x)
        result[arm] = sum(x)
    return result


def drift(seed, write):
    rng = Random(2000 + seed)
    delta, w = rng.randint(-500, 500), rng.randint(10, 90)
    noise = [1+6*rng.randrange(2) for _ in range(120)]
    result = {}

    def run(regime, arm, when=None):
        fast = regime == "fast"
        active = ((20000 if fast else 10000)+delta)*10**6
        i = [active*w//100, active*(100-w)//100]
        s = [SLOTS//2-v for v in i]
        g = F(2, 5) if fast else F(1, 4)
        path = []
        for t in range(121):
            path.append(sum(i))
            require(all(0 <= r <= r+v <= SLOTS//2 for r, v in zip(s, i)), "channel state")
            if t == 120:
                write([seed, regime, arm, t, *s, *i, "", g, 0])
                break
            b = F(4, 5) if fast else F(noise[t], 8) if regime == "noisy" else F(1, 2)
            if t >= 6 and (arm == "permanent" or (arm == "temporary" and t < 12)):
                b = F(0)
            write([seed, regime, arm, t, *s, *i, b, g, int(when == t)])
            if when == t:
                i = [v//4 for v in i]
            moved = [b.numerator*r*sum(i)//(b.denominator*SLOTS) for r in s]
            s = [r-m for r, m in zip(s, moved)]
            i = [v+m-g.numerator*v//g.denominator for v, m in zip(i, moved)]
        result[arm] = F(sum(s), SLOTS)
        return path

    for regime in ("normal", "noisy", "fast"):
        path = run(regime, regime+"_base")
        peak = path.index(max(path))
        require(1 <= peak <= 118, "timing outside update range")
        for name, offset in (("pre", -1), ("peak", 0), ("post", 1)):
            run(regime, regime+"_"+name, peak+offset)
    for arm in ("permanent", "temporary"):
        run("normal", arm)
    return result


def sequence(seed, write):
    rng = Random(3000+seed)
    # Sorting preserves paired uniforms at every cumulative probability cut.
    grid = 2**64
    draws = [sorted(rng.getrandbits(64) for _ in range(BATCH)) for _ in range(64)]
    result = {}
    arms = [("q95_40", 95, 40), ("q94_40", 94, 40), ("q95_50", 95, 50),
            ("q99_229", 99, 229), ("q99_230", 99, 230),
            ("salvage", 94, 40), ("noisy_verifier", 95, 40)]
    for arm, accuracy, length in arms:
        q = F(accuracy, 100)
        q0 = q**length
        q1 = length*(1-q)*q**(length-1) if arm == "salvage" else F(0)
        wrong = F(29, 20) if arm == "noisy_verifier" else F(1)
        exact, near = BATCH, 0
        for t in range(65):
            cloud = BATCH-exact-near
            require(min(exact, near, cloud) >= 0, "batch mass")
            write([seed, arm, t, exact, near, cloud])
            if t == 64:
                break
            total = 10*exact+3*near+wrong*cloud
            a = (10*exact*q0 + F(3*near, 2))/total
            b = a + 10*exact*q1/total
            require(0 <= a <= b <= 1, "invalid probability")
            exact = bisect_left(draws[t], a*grid)
            near = bisect_left(draws[t], b*grid)-exact
        result[arm] = F(exact, BATCH)
    return result


def groups(seed, write):
    rng = Random(4000+seed)
    p = F(rng.randint(35, 65), 100)
    result = {"pool_start": p, "half": F(1, 2)}

    def allocate(arm, ps, retention=F(1)):
        mean = sum(ps)/len(ps)
        var = sum((u-mean)**2 for u in ps)/len(ps)
        contrib = sum(retention*u*(1+u) for u in ps)
        shortcut = sum((1-u)*(1+2*u) for u in ps)
        ratio = contrib/(contrib+shortcut)
        require(0 < ratio < 1, "group mass")
        write([seed, arm, " ".join(map(str, ps)), mean, var, retention, ratio])
        return ratio

    for t in range(1, 9):
        p = allocate(f"pool{t}", [p])
    result["pool_end"] = p
    for name, base in (("high", 35), ("low", 5)):
        ds = [F(rng.randint(base, base+10), 100) for _ in range(8)]
        ps = [F(1, 2)+sign*d for d in ds for sign in (-1, 1)]
        result[name] = allocate(name, ps)
        if name == "high":
            result["mixed"] = allocate("mixed", [F(3, 8)+u/4 for u in ps])
            result["taxed"] = allocate("taxed", ps, F(3, 5))
    return result


def modules(seed, write):
    rng = Random(5000+seed)
    spec = [(0, 3), (0, 1), (0, 2)] + [(rng.randint(0, 9), rng.randint(0, 9)) for _ in range(5)]
    dropped = rng.randint(1, 8)
    def encode(values):
        return " ".join(map(str, sorted(values)))
    for remove in (0, dropped):
        active = set(range(1, 9)) - {remove}
        history = [encode(active)]
        while active:
            known = {0}
            while True:
                more = {j for j in active if spec[j-1][0] in known} - known
                if not more:
                    break
                known |= more
            good = {j for j in active if set(spec[j-1]) <= known}
            if good == active:
                break
            active = good
            history.append(encode(active))
        write([seed, remove, " ".join(f"{x}/{y}" for x, y in spec), "|".join(history), encode(active)])
    return {}


def inference(plan, scores, pairs, summary):
    rows = []
    for key, role, left, right, better, expected, _ in plan["contrasts"]:
        gains = []
        for seed in plan["seeds"]:
            x, y = scores[seed][left], scores[seed][right]
            d = (x-y) * (1 if better == "max" else -1)
            gains.append(d)
            pairs([key, seed, left, right, x, y, d])
        w = sum(d > 0 for d in gains)
        r = sum(d < 0 for d in gains)
        n = w+r
        p = min(F(1), F(2*sum(comb(n, i) for i in range(min(w, r)+1)), 2**n))
        rows.append([key, role, expected, w, len(gains)-n, r, median(gains), p])
    running = F(0)
    for pos, row in enumerate(sorted(rows, key=lambda a: (a[7], a[0]))):
        running = max(running, min(F(1), (len(rows)-pos)*row[7]))
        observed = "FAIL" if running > F(1, 20) else "WIN" if row[3] > row[5] else "REVERSE"
        row.extend([running, observed])
    for row in rows:
        summary(row)


def main(out):
    plan = protocol()
    out.mkdir(parents=True, exist_ok=True)
    scores = {seed: {} for seed in plan["seeds"]}
    for task, columns in [
        (routing, "seed fault amplitude random_target arm step x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 mass"),
        (drift, "seed regime arm step s0 s1 i0 i1 b g intervene"),
        (sequence, "seed arm round exact near cloud"),
        (groups, "seed arm proportions mean variance retention share"),
        (modules, "seed removed input_gate history core")
    ]:
        with (out / (task.__name__+".csv")).open("w", newline="") as f:
            write = csv.writer(f, lineterminator="\n").writerow
            write(columns.split())
            for seed, values in scores.items():
                values.update(task(seed, write))
    with (out / "pairs.csv").open("w", newline="") as fp, (out / "contrasts.csv").open("w", newline="") as fc:
        pairs = csv.writer(fp, lineterminator="\n").writerow
        summary = csv.writer(fc, lineterminator="\n").writerow
        pairs("id seed left right x y benefit".split())
        summary("id role expected wins ties reversals median p holm observed".split())
        inference(plan, scores, pairs, summary)


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT)
