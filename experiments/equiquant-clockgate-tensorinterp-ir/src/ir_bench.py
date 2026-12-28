"""Build a shared classifier, emit certificates and try to falsify them."""
import copy
import csv
from fractions import Fraction as F
import json
from pathlib import Path
from random import Random
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import equiquant
import forge
import tensor_ir as ir


def network():
    # A damped rotation at a negative relative position, followed by a tied block.
    x = [3, -1, 1, 1] * 16
    w = [[r[k % 4]*(8 + (5*k) % 13) for k in range(64)]
         for r in ((2, -3, 1, 1), (-2, 3, -1, -1), (1, -1, 1, 1))]
    nodes = [dict(op="input", id="x", center=x, radius=["1/8"]*64),
             dict(op="loxo", id="pair", src="x", decay="4/5", cos="3/5", sin="4/5", lag=-1),
             dict(op="affine", id="dense", src="pair", weight=w, bias=[0]*3)]
    outputs = []
    for bits in (None, 5, 4, 3, 2):
        tag = str(bits or "ref")
        source = "dense"
        if bits:
            payload = equiquant.quantize(w, bits)
            key = "lut"+tag
            if bits in (3, 4):
                blob = forge.project(payload.decode(), bits)
                op = forge.sm4_decode(blob, key, "pair", "1/32")
                ir.require(forge.sm4_encode(op) == blob, "wire round trip")
            else:
                op = forge.to_ir(payload, key, "pair")
                ir.require(forge.weights(op) == payload.decode(), "learned LUT round trip")
                op["tolerance"] = [[str(payload.scale/32)] for _ in range(3)]
            source = "noisy"+tag
            nodes.extend([op, dict(op="error", id=source, src=key, radius=["1/8"]*3)])
        weights = [["1/4", "1/8", 0], [0, "1/4", "-1/8"], ["1/8", 0, "1/4"]]
        nodes.append(dict(op="loop", id="iter"+tag, src=source, steps=4, weight=weights))
        nodes.append(dict(op="clock", id="out"+tag, src="iter"+tag))
        outputs.append("out"+tag)
    return dict(nodes=nodes, outputs=outputs, max_lipschitz=8000, min_margin=100)


def concrete(program, rng, extra=0):
    """Independent point semantics. Use the same noise for all loop steps."""
    def sample():
        return rng.choice((F(-1), F(1), F(rng.randint(-9, 9), 10)))

    def mv(a, v):
        return [sum(F(c)*u for c, u in zip(row, v, strict=True)) for row in a]

    points = {}
    for op in program["nodes"]:
        kind = op["op"]
        x = points.get(op.get("src"))
        if kind in ("input", "error"):
            base = op["center"] if kind == "input" else x
            y = [F(c) + F(r)*sample() for c, r in zip(base, op["radius"])]
        elif kind == "affine":
            y = [a + F(b) for a, b in zip(mv(op["weight"], x), op["bias"])]
        elif kind == "loxo":
            y = list(x)
            c, s, d = (F(op[k]) for k in ("cos", "sin", "decay"))
            if op["lag"] < 0:
                d, s = 1/d, -s
            for _ in range(abs(op["lag"])):
                for j in range(0, len(y), 2):
                    u, v = y[j:j+2]
                    y[j:j+2] = d*(c*u-s*v), d*(s*u+c*v)
        elif kind == "lut":
            y = []
            for i, row in enumerate(op["codes"]):
                gains = [F(g) + sample()*F(t)
                         for g, t in zip(op["scales"][i], op["tolerance"][i])]
                y.append(F(op["bias"][i]) + sum(v*gains[j//op["group"]]*F(op["lut"][idx])
                                                  for j, (v, idx) in enumerate(zip(x, row))))
        elif kind == "loop":
            y = [0]*len(x)
            for _ in range(op["steps"]+extra):
                y = [u+v for u, v in zip(x, mv(op["weight"], y))]
        elif kind == "clock":
            y = x
        else:
            raise ValueError(kind)
        points[op["id"]] = y
    return points


def stress(program, trials):
    states, _ = ir.interpret(program)
    report = ir.analyse(program)
    checked = 0
    for seed in range(trials):
        points = concrete(program, Random(seed))
        future = concrete(program, Random(seed), 20)
        for name, x in states.items():
            for v, form, (lo, hi) in zip(points[name], x.zone, x.box, strict=True):
                a, b = form.interval()
                ir.require(lo <= v <= hi and a <= v <= b, "point escaped", node=name)
                checked += 1
        for name in program["outputs"]:
            y = future[name]
            for v, u in zip(points[name], y):
                ir.require(abs(v-u) <= states[name].tail, "tail violated")
            ir.require(y.index(max(y)) == report["winner"], "future winner changed")
    return checked


def scalars(data, path=()):
    if type(data) in (list, dict):
        for i in (range(len(data)) if type(data) is list else data):
            yield from scalars(data[i], path+(i,))
    else:
        yield path, data


def local_probe(group, path, expected, observed, program):
    """A local parameter probe need not induce a global change of class."""
    if group == "weight":
        i, j = path[-2:]
        return f"row {i} on basis {j} minus bias", expected, observed
    if group == "scales":
        i, j = path[-2:]
        lut = list(map(F, program["nodes"][path[2]]["lut"]))
        k = next(k for k, x in enumerate(lut) if x != 0)
        return f"row {i} group {j} lookup {k}", F(expected)*lut[k], F(observed)*lut[k]
    if group == "lut":
        return f"lookup {path[-1]} at unit gain", expected, observed
    if group in {"min_margin", "margins", "certified_margin"}:
        return "exact margin term", expected, observed
    return "stored term", expected, observed


def corruptions(program, certificate):
    """Exercise every parameter, including unused entries, plus every margin field."""
    bad = copy.deepcopy(certificate)
    for path, value in scalars(certificate):
        if path[0] == "proof" and "guards" not in path:
            continue
        group = next((k for k in path if k in {"weight", "scales", "codes", "lut",
                     "bias", "radius", "tolerance", "min_margin", "certified_margin",
                     "margins", "future_pair_budget", "lipschitz"}), "other")
        parent = bad
        for k in path[:-1]:
            parent = parent[k]
        try:
            altered = value+1 if type(value) is int else str(F(value)+F(1, 65537))
        except ValueError:
            altered = value + "_"
        parent[path[-1]] = altered
        location = "/" + "/".join(map(str, path))
        try:
            ir.verify(program, bad)
        except ir.Rejected as exc:
            w = exc.witness
            ir.require(w.get("path") == location and w["expected"] == value and
                       w["observed"] == altered, "incorrect mismatch witness", path=location)
            probe, a, b = local_probe(group, path, value, altered, program)
            ir.require(a != b, "failed local probe", path=location)
            yield dict(field=group, path=location, expected=value, observed=altered,
                       probe=probe, original_result=a, altered_result=b)
        else:
            raise AssertionError(f"accepted corruption at {location}")
        finally:
            parent[path[-1]] = value


def falsifiers(program):
    # These are fresh analyses, independent of the equality check against a pinned program.
    def modify(name):
        p = copy.deepcopy(program)
        return p, next(op for op in p["nodes"] if op["id"] == name)

    def reject(p, reason):
        try:
            ir.analyse(p)
        except ir.Rejected as exc:
            ir.require(exc.witness["reason"] == reason, "unexpected failure")
            return exc.witness
        raise AssertionError("false claim accepted")

    p, loop = modify("iterref")
    loop["weight"][0][0] = "7/8"
    q, op = modify("lut3")
    op["scales"][2][0] = 18
    before = concrete(program, Random(0))
    actual = concrete(q, Random(0))
    ref, altered = (actual[k] for k in ("outref", "out3"))
    ir.require(ref.index(max(ref)) != altered.index(max(altered)), "missing concrete flip")
    return dict(contraction=reject(p, "infinity norm fails contraction"),
                lipschitz=reject(dict(program, max_lipschitz=0), "Lipschitz budget exceeded"),
                margin=reject(dict(program, min_margin=100000), "unproved strict margin"),
                flip=reject(q, "unproved strict margin"),
                flip_scores=dict(seed=0, node="lut3", row=2, group=0, new_gain=18,
                                 input=actual["x"], reference=ref, original=before["out3"],
                                 altered=altered))


def main(folder):
    folder.mkdir(exist_ok=True, parents=True)
    program = network()
    cert = ir.certify(program)
    for name, value in (("program", program), ("certificate", cert)):
        (folder / (name+".json")).write_text(json.dumps(value, indent=2)+"\n")
    ir.verify(ir.load(folder/"program.json"), ir.load(folder/"certificate.json"))
    counts = {}
    with (folder/"tamper.csv").open("w", newline="") as file:
        writer = csv.DictWriter(file, ["field", "path", "expected", "observed",
                                       "probe", "original_result", "altered_result"], lineterminator="\n")
        writer.writeheader()
        for record in corruptions(program, cert):
            writer.writerow(record)
            key = record["field"]
            counts[key] = counts.get(key, 0)+1
    report = dict(tamper_rejected=sum(counts.values()), by_field=counts,
                  trials=32, point_enclosures=stress(program, 32), negative=falsifiers(program))
    (folder/"ir.json").write_text(json.dumps(report, default=str, indent=2)+"\n")
    print("IR", report["tamper_rejected"], "term changes rejected", counts)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
