"""Reproduce exact per-example checks and median wall times for both kernels."""

import argparse
import csv
from fractions import Fraction
import json
from pathlib import Path
from random import Random
from statistics import median
import subprocess
import sys
from time import perf_counter_ns

sys.path.insert(0, str(Path(__file__).resolve().parent))
from clockgate import DEPTH, MASS, METHODS, advance, iterate, predict

SIZES = {"ordinary": 1200, "near_tie": 128, "kurtosis": 128, "delayed": 128}
SEEDS = range(10)


def examples(seed, family):
    rng = Random(seed * 17 + list(SIZES).index(family))

    def peaked():
        r = rng.randint(MASS // 12, MASS // 3)
        s = rng.randint(1, r-1)
        return MASS-r, s, r-s

    def random_row():
        a, b = sorted(rng.sample(range(1, MASS), 2))
        return a, b-a, MASS-b

    def balanced(half_gap, rare):
        u = (MASS - rare)//2
        return u+half_gap, u-half_gap, rare

    for index in range(SIZES[family]):
        if family == "ordinary":
            x, y = random_row(), random_row()
            b, c = peaked(), peaked()
        elif family == "delayed":
            # Initial confidence masks a small fixed bias towards the other class.
            s = rng.randint(4, 32)
            x = y = (MASS-2*s, s, s)
            b = c = balanced(-rng.randint(400, 950), 80)
        else:
            rare = 2*rng.randint(4, 1200)
            gap = rng.randint(6, 18)
            x = balanced(gap, rare)
            y = balanced(gap + 1, rare)
            if family == "near_tie":
                h = -rng.randint(1, 5)
            else:
                # Exactly one anchor in 32 injects an extreme margin.
                h = rng.randint(1400, 2000) if index % 32 == 0 else rng.randint(1, 24)
                h *= rng.choice((-1, 1))
            b = c = balanced(h, rare)
        order = rng.sample(range(3), 3)
        def pair(left, right):
            return tuple(row[i] for row in (left, right) for i in order)
        yield (pair(x, y), pair(b, c), (rng.randint(1, 2), rng.randint(1, 2)))


def trajectory(case):
    p, anchor, keys = case
    out = []
    for step in range(DEPTH):
        p = advance(p, anchor, keys, 1 << (2*step))
        out.append(p.index(max(p[:3])))
    return out


def kurtosis(values):
    """Pearson's fourth central moment divided by the squared variance."""
    n, total = len(values), sum(values)
    centered = [n*x - total for x in values]
    return Fraction(n * sum(x**4 for x in centered), sum(x*x for x in centered)**2)


def kernels(binary, cases):
    data = [str(len(cases))]
    data.extend(" ".join(map(str, (*p, *b, *k))) for p, b, k in cases)
    proc = subprocess.run([binary], input="\n".join(data)+"\n", text=True,
                          capture_output=True, check=True)
    lines = iter(proc.stdout.splitlines())
    for method in METHODS:
        elapsed = []
        for _ in range(3):
            start = perf_counter_ns()
            result = [predict(case, method) for case in cases]
            elapsed.append(perf_counter_ns() - start)
        yield "python", method, elapsed, result

        encoded = [steps*3 + label for label, steps in result]
        elapsed = []
        for _ in range(7):
            ns, *actual = map(int, next(lines).split())
            if actual != encoded:
                raise AssertionError(f"kernel disagreement in {method}")
            elapsed.append(ns)
        yield "cpp", method, elapsed, result
    if next(lines, None) is not None:
        raise AssertionError("unexpected output")


def measure(binary, seed, family, cases):
    paths = [trajectory(case) for case in cases]
    for kernel, method, times, result in kernels(binary, cases):
        flips = sum(label != path[-1] for path, (label, _) in zip(paths, result))
        early = sum(t < DEPTH for _, t in result)
        unstable = sum(any(label != later for later in path[t-1:])
                       for path, (label, t) in zip(paths, result))
        if method in ("l1", "fisher", "full") and unstable:
            raise AssertionError(f"violated margin certificate in {method}")
        if family == "near_tie" and method == "delta" and not flips:
            raise AssertionError("missing small change witness")
        if family == "delayed" and method == "entropy" and not flips:
            raise AssertionError("missing entropy witness")
        yield dict(kernel=kernel, seed=seed, family=family, method=method,
                   sequences=len(cases), steps=sum(t for _, t in result), early=early,
                   flips=flips, unstable=unstable, median_ns=median(times),
                   trials_ns=" ".join(map(str, times)))


def totals(rows):
    summary = {}
    for kernel in ("python", "cpp"):
        summary[kernel] = {}
        for method in METHODS:
            group = [r for r in rows if r["kernel"] == kernel and r["method"] == method]
            data = {k: sum(r[k] for r in group) for k in
                    ("sequences", "steps", "early", "flips", "unstable", "median_ns")}
            summary[kernel][method] = data
            full = summary[kernel]["full"]
            saved = Fraction(full["steps"] - data["steps"], full["steps"])
            data["reduction"] = str(saved)
            data["saved_percent"] = round(100 * float(saved), 6)
            data["flip_rate"] = str(Fraction(data["flips"], data["sequences"]))
            data["speedup"] = round(full["median_ns"] / data["median_ns"], 6)
    return summary


def boundaries(binary):
    """Extra cases outside all timing and aggregate counts."""
    pairs = {
        "fixed_tie": ((8000, 8000, 384), (8000, 8000, 384)),
        "asymptotic_tie": ((8001, 7999, 384), (8000, 8000, 384)),
        "post_horizon_change": ((16382, 1, 1), (8180, 8203, 1)),
        "penultimate_certificate": ((12892, 3491, 1), (8168, 8215, 1)),
    }
    cases = [(x*2, b*2, (1, 2)) for x, b in pairs.values()]
    evidence = {name: dict(initial=x, anchor=b) for name, (x, b) in pairs.items()}
    for kernel, method, _, results in kernels(binary, cases):
        if kernel == "cpp" or method not in ("l1", "fisher", "full"):
            continue
        for (name, (x, b)), result in zip(pairs.items(), results):
            args = ([x], [b], [[1]], Fraction(3, 4))
            if iterate(*args, DEPTH, method) != result:
                raise AssertionError(f"fraction disagreement in {name}")
            evidence[name][method] = result
            evidence[name]["full_30"] = iterate(*args, 30, "full")
    for name, record in evidence.items():
        required = DEPTH - (name == "penultimate_certificate")
        if any(record[m][1] != required for m in ("l1", "fisher")):
            raise AssertionError(f"missed {name} boundary")
    late = evidence["post_horizon_change"]
    if late["full"][0] == late["full_30"][0]:
        raise AssertionError("expected a change beyond the full depth")
    return evidence


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary", type=Path)
    parser.add_argument("results", type=Path)
    args = parser.parse_args()
    rows, gaps = [], []
    for seed in SEEDS:
        for family in SIZES:
            cases = list(examples(seed, family))
            if family == "kurtosis":
                for _, b, _ in cases:
                    u, v, _ = sorted(b[:3], reverse=True)
                    gaps.append(u-v)
            rows.extend(measure(args.binary.resolve(), seed, family, cases))

    tail = kurtosis(gaps)
    if tail < 20:
        raise AssertionError("stress distribution lost its heavy tail")
    report = dict(depth=DEPTH, initial_denominator=MASS, seeds=list(SEEDS),
                  per_seed=SIZES, q="3/4", entropy_nats="49/100", delta="log(101/100)",
                  kurtosis_of_absolute_anchor_margin=str(tail),
                  untimed_boundaries=boundaries(args.binary.resolve()),
                  totals=totals(rows),
                  by_family={f: totals([r for r in rows if r["family"] == f]) for f in SIZES})
    args.results.mkdir(exist_ok=True, parents=True)
    with (args.results / "clock.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0].keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    (args.results / "clock.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report["totals"], indent=2))


if __name__ == "__main__":
    main()
