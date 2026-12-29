"""Independent checks of the seven ledgers. Does not load the simulator or its statistics."""
import csv
import hashlib
import json
import os
import sys
from collections import Counter
from fractions import Fraction as Q
from functools import lru_cache
from math import ceil, comb, floor
from pathlib import Path
from random import Random

HERE = Path(__file__).resolve().parent
LOCK = "ce25f673b5722d2164f540be11e9f471b66da810c5459d1080302f86b8645441"
COUNTS = Counter()


def check(condition, label):
    if not condition:
        raise ValueError(f"Oracle mismatch in {label}")
    COUNTS[label] += 1


class Ledger:
    """Look up rows by natural key. Every row must be requested exactly once."""
    def __init__(self, root, name, header, indices):
        self.name = name
        self.rows = {}
        self.indices = indices
        with (root / (name+".csv")).open(newline="") as source:
            items = csv.reader(source, strict=True)
            fields = header.split()
            check(next(items) == fields, "schema")
            for row in items:
                key = tuple(row[j] for j in indices)
                if len(row) != len(fields) or key in self.rows:
                    raise ValueError(f"{name} malformed or duplicate key {key}")
                self.rows[key] = row

    def match(self, *values):
        row = list(map(str, values))
        key = tuple(row[j] for j in self.indices)
        got = self.rows.pop(key)
        if got != row:
            raise ValueError(f"{self.name} {key}: expected {row}, received {got}")
        COUNTS[self.name+" rows"] += 1


def matrix_check(seed, data, scores):
    rng = Random(1000+seed)
    location, size, random_row = rng.randint(0, 9), Q(rng.randrange(1, 21), 20), rng.randint(0, 9)
    for arm in "linear hub uniform random clip sat24 sat_hub sat_uniform dense_hub dense_uniform".split():
        weights = []
        for i in range(10):
            row = []
            for j in range(10):
                if arm.startswith("dense"):
                    value = Q(20 if i//5 == j//5 else 1, 100)
                else:
                    value = Q(10**(int(i == 0)+int(j == 0)), 19)
                if arm.endswith("uniform"):
                    value *= Q(909, 1000)
                elif (arm.endswith("hub") and i == 0) or (arm == "random" and i == random_row):
                    value *= Q(9, 100)
                row.append(value)
            weights.append(row)
        x = [Q(0)]*10
        x[location] = size
        for n in range(1, 25):
            x = [sum(map(Q.__mul__, row, x)) for row in weights]
            if arm.startswith("sat") or arm == "clip":
                cap = Q(909, 1000) if arm == "clip" else Q(1, 4)
                x = [min(y, cap) for y in x]
            if n == 6 or n == 24:
                data.match(seed, location, size, random_row, arm, n, *x, sum(x))
                if arm == "sat24" and n == 6:
                    scores["sat6"] = sum(x)
                    gap = Q(1, 4) - x[1]
                    check(x == [Q(1, 4)] + [x[1]]*9, "cap state at step six")
        if arm == "sat24":
            check(Q(5, 2)-sum(x) == 9*gap*Q(9, 19)**18, "cap gap at step 24")
        scores[arm] = sum(x)
    initial = size*(10 if location == 0 else 1)
    check(scores["linear"] == initial*Q(109, 19)**23, "linear projection")
    check(scores["hub"] == initial*Q(99, 190)*Q(18, 19)**23, "hub projection")
    check(scores["sat24"] <= Q(5, 2) and scores["sat_hub"] <= scores["hub"], "caps")


def recurrent_check(seed, data, scores):
    rng = Random(2000+seed)
    jitter, split = rng.randrange(-500, 501), rng.randrange(10, 91)
    rates = [Q(rng.choice([1, 7]), 8) for _ in range(120)]
    unit = 10**12
    for mode in ("normal", "fast", "noisy"):
        level = (10000*(1+(mode == "fast"))+jitter)*10**6
        g = Q(2, 5) if mode == "fast" else Q(1, 4)
        peak = None
        names = ["base", "pre", "peak", "post"]
        if mode == "normal":
            names.extend(["permanent", "temporary"])
        for kind in names:
            arm = kind if kind in ("permanent", "temporary") else mode+"_"+kind
            intervention = {"pre": -1, "peak": 0, "post": 1}.get(kind)
            pulse = peak+intervention if intervention is not None else None
            active = [level*r//100 for r in (split, 100-split)]
            frozen = [0, 0]
            trace = []
            for t in range(121):
                available = [unit//2-a-z for a, z in zip(active, frozen)]
                trace.append(sum(active))
                b = Q(1, 2) if mode == "normal" else Q(4, 5) if mode == "fast" else (rates[t] if t < 120 else None)
                if kind == "permanent" and t > 5 or kind == "temporary" and 6 <= t < 12:
                    b = Q(0)
                data.match(seed, mode, arm, t, *available, *active, b if t < 120 else "", g, int(t == pulse))
                check(min(available+active+frozen) >= 0, "channel bounds")
                if t == 120:
                    break
                if pulse == t:
                    for j, a in enumerate(active):
                        frozen[j] += ceil(Q(3*a, 4))
                        active[j] = a//4
                hazard = b*Q(sum(active), unit)
                for j in (0, 1):
                    cleared = floor(g*active[j])
                    frozen[j] += cleared
                    active[j] += floor(hazard*available[j])-cleared
            scores[arm] = Q(sum(available), unit)
            if kind == "base":
                peak = max(range(121), key=trace.__getitem__)
                check(0 < peak < 119, "interior peaks")
                if mode == "normal":
                    h = Q(1, 2)
                    check(scores[arm] < h*h/(h+Q(max(trace), unit)), "normal overshoot")
                COUNTS[f"{mode} peak {peak}"] += 1
            if kind == "temporary":
                check(trace[13] > trace[12] > 0, "rebound on release")


def batch_check(seed, data, scores):
    # Integer offspring numerators on a common 100^L denominator.
    # Count uniform integers below the ceiling by a scan, without sorting.
    rng = Random(3000+seed)
    arms = {"q95_40": (95, 40), "q95_50": (95, 50), "q94_40": (94, 40),
            "noisy_verifier": (95, 40), "salvage": (94, 40),
            "q99_229": (99, 229), "q99_230": (99, 230)}
    state = dict.fromkeys(arms, (2048, 0, 0))
    for t in range(65):
        if t < 64:
            tickets = [rng.getrandbits(64) for _ in range(2048)]
        for arm, (q, length) in arms.items():
            m, e, c = state[arm]
            data.match(seed, arm, t, m, e, c)
            check(min(m, e, c) >= 0 and m+e+c == 2048, "batch conservation")
            if t == 64:
                scores[arm] = Q(m, 2048)
                continue
            base = 100**length
            denom = (200*m + 60*e + (29 if arm == "noisy_verifier" else 20)*c)*base
            exact = 200*m*q**length + 30*e*base
            near = 200*m*length*(100-q)*q**(length-1) if arm == "salvage" else 0
            lower = ((exact << 64) + denom - 1)//denom
            upper = (((exact+near) << 64) + denom - 1)//denom
            good = sum(z < lower for z in tickets)
            bad = sum(z >= upper for z in tickets)
            state[arm] = (good, 2048-good-bad, bad)


def allocation_check(seed, data, scores):
    rng = Random(4000+seed)
    p = Q(rng.randrange(35, 66), 100)
    scores.update(pool_start=p, half=Q(1, 2))
    for t in range(8):
        following = (p+p*p)/(1+2*p-p*p)
        data.match(seed, "pool"+str(t+1), p, p, 0, 1, following)
        check(following < p, "shortcut gain")
        p = following
    scores["pool_end"] = p
    for kind, low in (("high", 35), ("low", 5)):
        offsets = [rng.randrange(low, low+11) for _ in range(8)]
        for arm in (["high", "taxed", "mixed"] if kind == "high" else ["low"]):
            r = Q(3, 5) if arm == "taxed" else Q(1)
            div = 400 if arm == "mixed" else 100
            ps = [Q(div//2+u, div) for a in offsets for u in (-a, a)]
            v = Q(sum(x*x for x in offsets), 8*div**2)
            mean = Q(1, 2)
            contribution = r*(Q(3, 4)+v)
            share = contribution/(contribution+1-2*v)
            data.match(seed, arm, " ".join(map(str, ps)), mean, v, r, share)
            scores[arm] = share
            check((share > mean) == ((2+r)*v > 1-3*r/4), "retention threshold")
            growth = [r*u*(1+u)+(1-u)*(1+2*u) for u in ps]
            between = sum((u-mean)*g for u, g in zip(ps, growth))
            within = sum(g*u-r*u*(1+u) for u, g in zip(ps, growth))
            check((share-mean)*sum(growth) == between-within, "Price identity")
            if r == 1:
                check((share > mean) == (v > Q(1, 12)), "variance threshold")


def core_check(seed, data):
    rng = Random(5000+seed)
    spec = {1: (0, 3), 2: (0, 1), 3: (0, 2)}
    for j in range(4, 9):
        spec[j] = rng.randrange(10), rng.randrange(10)
    removed = rng.randrange(1, 9)

    def supported(subset):
        # Unique producer per feature. Trace each input backwards to feature 0.
        def reachable(j):
            seen = set()
            while j in subset and j not in seen:
                seen.add(j)
                j = spec[j][0]
            return j == 0
        return {j for j in subset if all(map(reachable, spec[j]))}

    def show(xs):
        return " ".join(str(j) for j in sorted(xs))
    full = set()
    for missing in (0, removed):
        candidates = sorted(set(spec)-{missing})
        union = set()
        for bits in range(1 << len(candidates)):
            group = {x for k, x in enumerate(candidates) if bits >> k & 1}
            if supported(group) == group:
                union |= group
            COUNTS["enumerated subsets"] += 1
        check(supported(union) == union, "maximum supported set")
        if missing:
            check(union <= full, "core monotonicity")
            COUNTS["strict core reductions"] += int(union < full)
            COUNTS["empty reduced cores"] += int(not union)
        else:
            full = union
        path = [set(candidates)]
        while path[-1] != union:
            step = supported(path[-1])
            check(step < path[-1] and union <= step, "pruning steps")
            path.append(step)
        data.match(seed, missing, " ".join(f"{a}/{b}" for a, b in spec.values()),
                   "|".join(map(show, path)), show(union))


@lru_cache(None)
def sign_probability(n, imbalance):
    # Enumerate signs. This also covers ties in every pair.
    tail = sum(abs(2*bits.bit_count()-n) >= imbalance for bits in range(1 << n))
    return Q(tail, 1 << n)


def statistics_check(plan, scores, pairs, contrasts):
    raw = {}
    for name, role, forecast_left, forecast_right, goal, forecast, _ in plan["contrasts"]:
        gains = []
        for seed, measures in enumerate(scores):
            a, b = measures[forecast_left], measures[forecast_right]
            benefit = b-a if goal == "min" else a-b
            pairs.match(name, seed, forecast_left, forecast_right, a, b, benefit)
            gains.append(benefit)
        gains.sort()
        med = (gains[7]+gains[8])/2
        losses = len([x for x in gains if x < 0])
        ties = gains.count(0)
        wins = 16-ties-losses
        p = sign_probability(wins+losses, abs(wins-losses))
        raw[name] = role, forecast, wins, ties, losses, med, p
    # At distinct p-values, use multiplicity including the entire tie block.
    pvals = [row[-1] for row in raw.values()]
    for key, row in raw.items():
        p = row[-1]
        adjusted = min(Q(1), max(v*sum(u >= v for u in pvals) for v in pvals if v <= p))
        outcome = "FAIL"
        if 20*adjusted <= 1:
            outcome = "WIN" if row[2] > row[4] else "REVERSE"
        contrasts.match(key, *row, adjusted, outcome)
        COUNTS[row[0]+" "+outcome] += 1
        if row[1] != outcome:
            COUNTS["missed forecast "+key] += 1


def timing_certificate(b, init, peak, best, horizon, last, level):
    scale = 10**12
    h = Q(1, 2)

    def advance(br):
        l, u, a, z = br
        return (Q(floor(scale*l*(1-b*z)), scale), Q(ceil(scale*u*(1-b*a)), scale),
                Q(floor(scale*a*(1-b/2+b*l)), scale), Q(ceil(scale*z*(1-b/2+b*u)), scale))

    base = (1-init, 1-init, init, init)
    for t in range(last+1):
        l, u, a, z = base
        if t == peak-1:
            check(l > h, "crossing left")
        if t == peak:
            check(u <= h, "crossing right")
        bracket = (l, u, a/4, z/4)
        for _ in range(horizon):
            bracket = advance(bracket)
        sl, su, _, iu = bracket
        if t == best:
            check(su+iu < h and sl*(1-iu/(h-su)) >= level, "optimal tail")
        else:
            check(su < level, "excluded timings")
        base = advance(base)
    check(base[1] < level, "later timings")


def shell_certificate():
    # Enumerate changes among the s wrong and 40-s correct bits independently.
    q = Q(47, 50)
    def entry(k, s):
        prob = Q(0)
        for fixes in range(s+1):
            new = k-s+fixes
            if 0 <= new <= 40-s:
                flips = fixes+new
                prob += comb(s, fixes)*comb(40-s, new)*q**(40-flips)*(1-q)**flips
        return prob
    bound = [Q(n, 10**12) for n in (721439, 6280714, 91893684, 1128639956, 9763685975, 55778719453)]
    for k, ceiling in enumerate(bound):
        inflow = max(entry(k, s) for s in range(6, 41))
        low = sum(entry(k, s)*value*(10 if s == 0 else 1) for s, value in enumerate(bound))
        check(inflow > 0 and low+inflow <= ceiling, "return envelope")
    floor_high = (10*Q(19, 20)**40-1)/9
    check(floor_high > 40000*bound[0], "return model fold")
    print("40-step return model. Lower bound", floor_high, "upper bound", bound[0], "ratio > 40000")


def analytical_checks():
    check(Q(109, 19)*(1-Q(90, 109)) == 1 and Q(100, 19)*(1-Q(91, 100))+Q(9, 19) == Q(18, 19),
          "head thresholds")
    check(Q(900, 109)/Q(91, 100) == Q(90000, 9919), "budget ratio")
    check(9*(1-Q(8, 9)) == 9*(1-Q(2, 3))**2 == 1, "star thresholds")
    timing_certificate(Q(1, 2), Q(1, 100), 19, 18, 90, 23, Q(3189, 10000))
    timing_certificate(Q(4, 5), Q(1, 50), 10, 10, 60, 12, Q(1553, 5000))
    for q, f, length in ((99, 0, 229), (95, 0, 44), (95, Q(1, 20), 37), (94, 0, 37)):
        reward = 1+9*f
        k, copies = 0, Q(10)
        while copies*Q(q, 100) > reward:
            k += 1
            copies *= Q(q, 100)
        check(length == k, "ceilings")
        print("Accuracy", Q(q, 100), "false positives", f, "last viable length", k)
    check(Q(1, 2)**2*4 == 1, "critical copy rate")
    shell_certificate()
    for d, expected in ((Q(2, 5), Q(91, 159)), (Q(1, 10), Q(38, 87))):
        check((Q(3, 4)+d*d)/(Q(7, 4)-d*d) == expected, "group witnesses")
    for n in range(1, 21):
        for tenth in range(1, 10):
            p = Q(tenth, 10)
            c = s = Q(0)
            for k in range(n+1):
                mass = comb(n, k)*p**k*(1-p)**(n-k)
                c += mass*k*(n+k)
                s += mass*(n-k)*(n+2*k)
            share = c/(c+s)
            check((share > p) == ((n-1)*p < 1) and (share == p) == ((n-1)*p == 1),
                  "founder binomial sums")
            if (n, tenth) in ((3, 1), (3, 5), (20, 5)):
                print("Founders", n, "from", p, "to", share)


def main(folder):
    blob = (HERE/"PREREGISTRATION.json").read_bytes()
    check(hashlib.sha256(blob).hexdigest() == LOCK, "lock")
    check((HERE/"PREREGISTRATION.sha256").read_bytes() == (LOCK+"  PREREGISTRATION.json\n").encode(), "lock")
    plan = json.loads(blob)
    os.environ.update(plan["resources"])
    check(plan["seeds"] == list(range(16)) and len(plan["contrasts"]) == 20, "design")
    print("Independent rational replay", LOCK)
    analytical_checks()
    schema = {
        "routing": ("seed fault amplitude random_target arm step x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 mass", (0, 4, 5)),
        "drift": ("seed regime arm step s0 s1 i0 i1 b g intervene", (0, 2, 3)),
        "sequence": ("seed arm round exact near cloud", (0, 1, 2)),
        "groups": ("seed arm proportions mean variance retention share", (0, 1)),
        "modules": ("seed removed input_gate history core", (0, 1)),
        "pairs": ("id seed left right x y benefit", (0, 1)),
        "contrasts": ("id role expected wins ties reversals median p holm observed", (0,))
    }
    check({p.stem for p in folder.glob("*.csv")} == set(schema), "file list")
    files = {k: Ledger(folder, k, *v) for k, v in schema.items()}
    outcomes = []
    for seed in range(16):
        scores = {}
        matrix_check(seed, files["routing"], scores)
        recurrent_check(seed, files["drift"], scores)
        batch_check(seed, files["sequence"], scores)
        allocation_check(seed, files["groups"], scores)
        core_check(seed, files["modules"])
        outcomes.append(scores)
    statistics_check(plan, outcomes, files["pairs"], files["contrasts"])
    for table in files.values():
        check(not table.rows, "complete ledgers")
    for label, count in sorted(COUNTS.items()):
        print(label, count)
    print("All exact checks passed")


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else HERE)
