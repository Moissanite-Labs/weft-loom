"""Run the exact layer experiments and check all fits against the C++ API."""

import csv
import json
import random
import subprocess
import sys
from collections import Counter
from dataclasses import dataclass
from fractions import Fraction as Q
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from equiquant import anti_flip, guarded_ladder, quantize


@dataclass(frozen=True)
class Case:
    name: str
    weights: tuple
    inputs: tuple
    metric: tuple
    delta: tuple
    rho: Q
    calibration: tuple = ()
    labels: tuple = ()


def predict(weights, x):
    scores = [sum(a*b for a, b in zip(row, x)) for row in weights]
    return scores.index(max(scores))


def correct(weights, xs, labels):
    return sum(predict(weights, x) == label for x, label in zip(xs, labels))


def uniform_round(weights, bits, optimise=False):
    """Globally minimise uniform rounding MSE by testing every scale interval."""
    m = (1 << (bits-1))-1
    counts = Counter(abs(Q(w)) for row in weights for w in row if w)
    if not counts:
        return weights, Q(1)

    def code(x, scale):
        return min(m, round(abs(x)/scale))

    scale = max(counts)/m
    if optimise:
        breaks = sorted({2*x/(2*j-1) for x in counts for j in range(1, m+1)})
        best = None
        left = Q(0)
        for right in breaks:
            codes = {x: code(x, (left+right)/2) for x in counts}
            numerator = sum(n*x*codes[x] for x, n in counts.items())
            denominator = sum(n*codes[x]**2 for x, n in counts.items())
            trial = min(right, max(left, numerator/denominator))
            error = sum(n*(x-trial*codes[x])**2 for x, n in counts.items())
            best = min(best, (error, trial)) if best else (error, trial)
            left = right
        scale = best[1]

    def dequant(x):
        return (-1 if x < 0 else 1)*scale*code(x, scale)

    return tuple(tuple(dequant(x) for x in row) for row in weights), scale


def traps():
    # Each paired input has an opposite label. No decision relies on a tie.
    x = tuple((s*i, -1000*s) for i in range(698, 714) for s in (1, -1))
    h, d = ((2, 1), (1, 2)), ((0, Q(1, 4)), (Q(1, 4), 0))
    yield Case("scale_trap", ((200, 139), (-200, -139)), x, h, d, Q(1, 4),
               labels=(0, 1)*16)
    x = tuple((s*i, s*1700, 0) for i in range(1400, 1491) for s in (1, -1))
    h = ((2, 1, 0), (1, 2, 0), (0, 0, 2))
    d = ((0, Q(1, 4), 0), (Q(1, 4), 0, 0), (0, 0, 0))
    yield Case("flow_trap", ((-15, 9, 1), (6, -11, 1)), x, h, d, Q(1, 4),
               ((100, 100, 0),), (0, 1)*91)


def structured(name, weights, inputs, labels):
    """Use the Hessian of regularised least squares and reweight one example."""
    d = len(weights[0])
    cal = tuple(tuple((i*7+j*13+i*j) % 5-2 for j in range(d)) for i in range(7))
    h = tuple(tuple(12*(j == k)+sum(x[j]*x[k] for x in cal) for j in range(d))
              for k in range(d))
    delta = tuple(tuple(Q(cal[0][j]*cal[0][k], 8) for j in range(d)) for k in range(d))
    return Case(name, weights, inputs, h, delta, Q(1, 8), cal, labels)


def layers():
    # A linear classifier with four labelled coordinate clusters.
    linear = tuple(tuple(28+i if i == j else (i+2*j) % 7-3 for j in range(6))
                   for i in range(4))
    xs = tuple(tuple(32*(i == j)+(t//(5**j)) % 5-2 for j in range(6))
               for t in range(64) for i in range(4))
    yield structured("linear", linear, xs, tuple(range(4))*64)

    # Score fixed keys against queries, then retrieve the value at the winning row.
    keys = tuple(tuple((-1)**((i & j).bit_count())*(14+(i+5*j) % 9)
                       for j in range(8)) for i in range(4))
    queries = tuple(tuple(keys[i][j]+(t//(7**j)) % 7-3 for j in range(8))
                    for t in range(64) for i in range(4))
    yield structured("hard_attention", keys, queries, tuple(range(4))*64)

    # A top-1 router selects one of two linear experts on disjoint input clusters.
    gate = ((23, -1, 1, -2, 1), (-25, 1, -2, 1, -1))
    xs = tuple((s*28,) + tuple(30*(i == j)+(t//(5**j)) % 5-2 for j in range(4))
               for t in range(48) for i in range(3) for s in (1, -1))
    yield structured("router", gate, xs, (0, 1)*144)
    for r in range(2):
        w = tuple(tuple(31+i if (i+r) % 3+1 == j else (i+2*j+r) % 7-3
                        for j in range(5)) for i in range(3))
        yield structured("expert_"+str(r), w, xs[r::2],
                         tuple((i-r) % 3 for i in range(3))*48)


def cumulant_witness():
    """Same first three cumulants of the variable score error, opposite safety."""
    result = {}
    for name, xs in (("A", (-1, 1)), ("B", (-2, 2)+(0,)*6)):
        features = tuple((1, x) for x in xs)
        # Ordinary per-row rounding at five bits is exact. Two bits lose
        # only the second component of row zero, changing 3 to 3-2*x.
        w = ((5, 2), (2, 2))
        q = tuple(uniform_round((row,), 2)[0][0] for row in w)
        assert all(uniform_round((row,), 5)[0][0] == row for row in w)
        assert q == ((5, 0), (2, 2))
        cert = anti_flip(w, q, features, ((2, 0), (0, 2)), ((0, 0), (0, 0)), 0)
        moments = [Q(sum((-2*x)**k for x in xs), len(xs)) for k in (1, 2, 3)]
        result[name] = dict(support=xs, error_moments=list(map(str, moments)),
                            flips=sum(predict(w, x) != predict(q, x) for x in features),
                            accepted=cert.accepted)
    assert result["A"]["error_moments"] == result["B"]["error_moments"]
    assert result["A"]["accepted"] and not result["B"]["accepted"]
    return result


def flatten(matrix):
    return [v for row in matrix for v in row]


def serial(values):
    return " ".join(map(str, values))


def run(binary, folder):
    rows, requests, expected = [], [], []
    fits, ladders, problems = {}, {}, {}

    def compare(case, q, cert):
        w, x = case.weights, case.inputs
        fields = [len(w), len(w[0]), len(x), q.bits, len(case.calibration), case.rho]
        for m in (w, x, case.calibration, case.metric, case.delta):
            fields.extend(flatten(m))
        requests.append(serial(fields))
        expected.append(serial([cert.reason, q.scale, *q.levels, *flatten(q.codes),
                                *cert.witness]))
    for case in (*traps(), *layers()):
        w, x = case.weights, case.inputs
        problems[case.name] = case
        ref = case.labels
        assert len(ref) == len(x) and correct(w, x, ref) == len(x)
        cal = case.calibration or None
        guard = guarded_ladder(w, x, case.metric, case.delta, case.rho, calibration=cal)
        ladders[case.name] = guard
        for bits in (5, 4, 3, 2):
            raw, scale = uniform_round(w, bits)
            best, optimum = uniform_round(w, bits, True)
            q = quantize(w, bits, cal)
            cert = anti_flip(w, q, x, case.metric, case.delta, case.rho)
            if cert.accepted:
                assert correct(q.decode(), x, ref) == len(x)
            selected = guard[bits]
            if selected:
                assert selected.bits <= bits and correct(selected.decode(), x, ref) == len(x)
            rows.append(dict(task=case.name, bits=bits, samples=len(x),
                             reference_correct=correct(w, x, ref),
                             nearest_correct=correct(raw, x, ref), nearest_scale=str(scale),
                             calibrated_correct=correct(best, x, ref), mse_scale=str(optimum),
                             equiquant_correct=correct(q.decode(), x, ref), eq_scale=str(q.scale),
                             certificate=cert.reason, guarded_bits=selected.bits if selected else None,
                             guarded_correct=correct(selected.decode(), x, ref) if selected else None))
            fits[case.name, bits] = q.decode()
            compare(case, q, cert)

    # Differential checks stress rational scales, ties and singular PSD boundaries.
    rng = random.Random(7306)
    for trial in range(128):
        def matrix(n):
            return tuple(tuple(Q(rng.randint(-23, 23), rng.randint(1, 9))
                               for _ in range(5)) for _ in range(n))
        w, xs, cal = matrix(4), matrix(3), matrix(2)
        h = tuple(tuple(2 if j == k else 1 for j in range(5)) for k in range(5))
        delta = tuple(tuple(Q((j == k)*(-1)**k, 4) for j in range(5)) for k in range(5))
        case = Case("rational", w, xs, h, delta, Q(1, 4), cal)
        q = quantize(w, 2+trial % 4, cal)
        cert = anti_flip(w, q, xs, h, delta, case.rho)
        if cert.accepted:
            assert all(predict(w, x) == predict(q.decode(), x) for x in xs)
        compare(case, q, cert)
    executed = subprocess.run([str(binary)], input="\n".join(requests)+"\n", text=True,
                              capture_output=True, check=True)
    if executed.stdout.splitlines() != expected:
        raise ValueError("fit or certificate mismatch between languages")

    # Exercise actual routing, including the possibility of a changed choice.
    moe = []
    names = ("router", "expert_0", "expert_1")
    inputs = problems["router"].inputs
    def routed(bank, x):
        return predict(bank[1 + predict(bank[0], x)], x)
    reference = [problems[name].weights for name in names]
    for bits in (5, 4, 3, 2):
        raw = [fits[name, bits] for name in names]
        selected = [ladders[name][bits] for name in names]
        def matches(bank):
            return sum(routed(bank, x) == routed(reference, x) for x in inputs)
        guarded = matches([q.decode() for q in selected]) if all(selected) else None
        assert guarded is None or guarded == len(inputs)
        moe.append(dict(bits=bits, samples=len(inputs), raw_correct=matches(raw),
                        guarded_correct=guarded))

    for method in ("nearest_correct", "calibrated_correct"):
        assert [row[method] for row in rows[:4]] == [32, 0, 32, 0]
    assert [row["equiquant_correct"] for row in rows[4:8]] == [182, 182, 0, 182]
    assert all(row["guarded_correct"] == row["samples"] for row in rows[:8])
    result = dict(layers=rows, routed_experts=moe, local_witness=cumulant_witness(),
                  cross_language_checks=len(requests), random_rational_cases=128)
    folder.mkdir(parents=True, exist_ok=True)
    (folder/"quant.json").write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    with (folder/"quant.csv").open("w", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=rows[0].keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    run(Path(sys.argv[1]).resolve(), Path(sys.argv[2]))
