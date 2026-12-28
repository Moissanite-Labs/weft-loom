"""Held-out handwritten digits with exact nearest-centroid scores."""
import csv
from fractions import Fraction as F
import hashlib
import json
from math import lcm
from pathlib import Path
from random import Random
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/"src"))
import equiquant
import forge
from tensor_ir import analyse, require

PER_CLASS = 120
SEED = 1701


def load_digits():
    data = (ROOT/"data/optdigits.tes").read_bytes()
    require(hashlib.sha256(data).hexdigest() ==
            "6ebb3d2fee246a4e99363262ddf8a00a3c41bee6014c373ed9d9216ba7f651b8",
            "unexpected data")
    rows = [tuple(map(int, line.split(b","))) for line in data.splitlines()]
    require(len(rows) == 1797 and all(len(row) == 65 and 0 <= row[-1] < 10 and
            0 <= min(row[:-1]) <= max(row[:-1]) <= 16 for row in rows), "data shape")
    order = list(range(len(rows)))
    Random(SEED).shuffle(order)
    train, test = [[] for _ in range(10)], []
    for i in order:
        x, y = rows[i][:-1], rows[i][-1]
        if len(train[y]) < PER_CLASS:
            train[y].append(x)
        else:
            test.append((i, x, y))
    return train, test


def fit(train, test):
    sums = [[sum(column) for column in zip(*group)] for group in train]
    origin = [sum(column)//10 for column in zip(*sums)]
    w = [[total-u for total, u in zip(row, origin)] for row in sums]
    b = [-sum(t*t for t in row) for row in w]

    def center(row):
        return [2*(PER_CLASS*x-u) for x, u in zip(row, origin)]

    cal = [center(x) for group in train for x in group]
    held = [(i, center(x), label) for i, x, label in test]
    return w, b, cal, held


def dot(a, b):
    return sum(v*u for v, u in zip(a, b, strict=True))


def scores(w, b, x):
    return [t + dot(r, x) for r, t in zip(w, b, strict=True)]


def integer_weights(candidate):
    d = lcm(*(F(x).denominator for row in candidate for x in row))
    return [[int(v*d) for v in row] for row in candidate], d


def region_bounds(a, b, radius, varying):
    """Specialise the IR to one linear layer with a shared input box.

    Rows and biases already have the same integer denominator. The code
    factors out another 32 to represent a relative gain radius of 1/32.
    """
    radii = [[radius*sum(abs(x-y) for x, y in zip(r, s)) for s in a] for r in a]
    row_radii = [radius*sum(map(abs, r)) for r in a]

    def minimum(y, top):
        errors = [varying*(abs(value-t) + row)
                  for value, t, row in zip(y, b, row_radii)]
        return min(32*(y[top]-score-radii[top][j]) - errors[top]-errors[j]
                   for j, score in enumerate(y) if j != top)

    return minimum


def evaluate(w, b, cal, held, banks):
    # Hessian of a coordinate-wise least-squares calibration with unit ridge.
    # Remove one observation to obtain the perturbed metric.
    h = [1 + sum(t*t for t in col) for col in zip(*cal)]
    perturbed = [t-v*v for t, v in zip(h, cal[0])]
    rho = max(F(v*v, t) for t, v in zip(h, cal[0]))
    dual = [sum(F(v*v, t) for v, t in zip(x, h)) for _, x, _ in held]
    reference = [scores(w, b, x) for _, x, _ in held]
    details, rows = [], []
    # One eighth of a raw pixel changes a centred coordinate by 30.
    radius = 2*PER_CLASS//8
    dense_bound = region_bounds(w, b, radius, 0)
    dense_gaps = [dense_bound(v, v.index(max(v))) for v in reference]
    common = {idx for idx, *_ in held}
    for name, bits, candidate in banks:
        a, d = integer_weights(candidate)
        bq = [d*t for t in b]
        errors = [[v-d*u for u, v in zip(r, s)] for r, s in zip(w, a)]
        energy = [[sum((u-v)**2*t for u, v, t in zip(r, s, perturbed))
                   for s in errors] for r in errors]
        bound = region_bounds(a, bq, radius, int(name != "dense"))
        regions = set()
        correct = flips = covered = 0
        for (i, x, label), base, norm, base_gap in zip(held, reference, dual, dense_gaps):
            y = scores(a, bq, x)
            pred = y.index(max(y))
            top = base.index(max(base))
            # Bias remains fixed, so only the linear part contributes error.
            safe = all(norm*e < (1-rho)*((base[top]-base[j])*d)**2
                       for j, e in enumerate(energy[top]) if j != top)
            require(not safe or pred == top, "false spectral certificate", index=i)
            gap = min(F(base_gap, 32), F(bound(y, top), 32*d))
            if gap > 0:
                require(pred == top, "false region certificate", index=i)
                regions.add(i)
            correct += pred == label
            flips += pred != top
            covered += safe
            details.append((i, label, name, bits, top, pred, int(safe), str(gap)))
        if name in ("equiquant", "projected"):
            common.intersection_update(regions)
        rows.append(dict(method=name, bits=bits, correct=correct, flips=flips,
                         certified=covered, abstentions=len(held)-covered, boxes=len(regions),
                         accuracy=str(F(correct, len(held)))))
    return rows, details, rho, sorted(common)


def check_cpp(binary, blob, expected):
    with TemporaryDirectory() as folder:
        path = Path(folder)/"sample.sm4"
        path.write_bytes(blob)
        proc = subprocess.run([binary, path], check=True, capture_output=True, text=True)
        observed = tuple(tuple(map(F, line.split())) for line in proc.stdout.splitlines())
        require(expected == observed, "C++ decode mismatch")
        path.write_bytes(blob[:-1]+bytes([blob[-1] ^ 1]))
        bad = subprocess.run([binary, path], capture_output=True)
        require(bad.returncode > 0, "bad checksum accepted")


def replay_region(w, b, held, nodes, common, details):
    """Recheck the tightest joint success with the generic interpreter."""
    accepted = set(common)
    margins = {(i, name+str(bits)): F(gap) for i, _, name, bits, *_, gap in details
               if i in accepted and name != "nearest"}
    idx = min(margins, key=margins.get)[0]
    x = next(x for i, x, _ in held if i == idx)
    inputs = dict(op="input", id="x", center=x, radius=[2*PER_CLASS//8]*64)
    dense = dict(op="affine", id="dense0", src="x", weight=w, bias=b)
    for op in nodes:
        op["bias"] = b
        op["tolerance"] = [[str(F(s)/32) for s in row] for row in op["scales"]]
    outputs = [op["id"] for op in [dense]+nodes]
    graph = dict(nodes=[inputs, dense]+nodes, outputs=outputs, min_margin=0,
                 max_lipschitz=1000000)
    result = analyse(graph)
    gaps = {k: F(v["certified_margin"]) for k, v in result["guards"].items()}
    for k, gap in gaps.items():
        require(min(gaps["dense0"], gap) == margins[idx, k], "IR margin mismatch", arm=k)
    return dict(index=idx, winner=result["winner"], margins={k: str(v) for k, v in gaps.items()})


def benchmark(folder, binary):
    folder.mkdir(exist_ok=True, parents=True)
    w, b, cal, held = fit(*load_digits())
    banks = [("dense", 0, w)]
    payloads, nodes = [], []
    for bits in (5, 4, 3, 2):
        m = (1 << (bits-1))-1
        unit = F(max(abs(t) for r in w for t in r), m)
        nearest = [[round(t/unit)*unit for t in row] for row in w]
        q = equiquant.quantize(w, bits, cal)
        nodes.append(forge.to_ir(q, "equiquant"+str(bits)))
        banks.extend([("nearest", bits, nearest), ("equiquant", bits, q.decode())])
        if bits in (3, 4):
            blob = forge.project(q.decode(), bits)
            op = forge.sm4_decode(blob, "projected"+str(bits))
            nodes.append(op)
            payload = forge.weights(op)
            require(forge.sm4_encode(op) == blob, "noncanonical encoding")
            check_cpp(binary, blob, payload)
            payloads.append(dict(bits=bits, bytes=len(blob), shape=[10, 64],
                                 sha256=hashlib.sha256(blob).hexdigest()))
            banks.append(("projected", bits, payload))
    rows, details, rho, common = evaluate(w, b, cal, held, banks)
    report = dict(seed=SEED, training_per_class=PER_CLASS, held_out=len(held),
                  spectral_radius=str(rho), methods=rows, wire=payloads,
                  region=dict(pixel_radius="1/8", relative_gain_radius="1/32",
                              common_count=len(common), common_indices=common,
                              replay=replay_region(w, b, held, nodes, common, details)))
    (folder/"digits.json").write_text(json.dumps(report, indent=2)+"\n")
    with (folder/"digits.csv").open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(("index", "label", "method", "bits", "reference", "prediction", "certified", "box_margin"))
        writer.writerows(details)
    print("Digits", [(r["method"], r["bits"], r["correct"], r["certified"]) for r in rows])


if __name__ == "__main__":
    benchmark(Path(sys.argv[2]), Path(sys.argv[1]).resolve())
