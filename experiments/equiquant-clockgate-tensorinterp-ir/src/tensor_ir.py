"""Single-assignment vector programs with exact, replayable region certificates."""
from __future__ import annotations

import copy
import json
from dataclasses import dataclass
from fractions import Fraction as F
from pathlib import Path


class Rejected(ValueError):
    def __init__(self, reason, **witness):
        self.witness = {"reason": reason, **witness}
        super().__init__(json.dumps(self.witness, default=str, sort_keys=True))


def require(test, reason, **witness):
    if not test:
        raise Rejected(reason, **witness)


def load(path):
    def invalid(value):
        raise Rejected("noninteger JSON number", value=value)

    def unique(pairs):
        require(len(pairs) == len(dict(pairs)), "duplicate JSON key")
        return dict(pairs)

    return json.loads(Path(path).read_text(), object_pairs_hook=unique,
                      parse_float=invalid, parse_constant=invalid)


def rational(t):
    require(type(t) in (int, str, F), "expected rational", value=t)
    try:
        return F(t)
    except (ValueError, ZeroDivisionError) as exc:
        raise Rejected("invalid rational", value=t) from exc


def vector(v, size=None):
    require(type(v) is list and v and (size is None or len(v) == size),
            "vector dimension", expected=size)
    return tuple(map(rational, v))


def matrix(m, rows, cols):
    require(type(m) is list and len(m) == rows and rows > 0, "matrix row count")
    return tuple(vector(row, cols) for row in m)


def fields(obj, names):
    require(type(obj) is dict and set(obj) == set(names.split()), "schema", expected=names)


def norm(w):
    return max(sum(map(abs, row)) for row in w)


@dataclass(frozen=True)
class Form:
    center: F
    noise: dict[str, F]

    def interval(self):
        radius = sum(map(abs, self.noise.values()))
        return self.center - radius, self.center + radius

    def magnitude(self):
        return max(map(abs, self.interval()))

    def diff(self, other):
        return linear((1, -1), (self, other), F(0))

    def with_error(self, symbol, radius):
        require(radius >= 0 and symbol not in self.noise, "invalid fresh error")
        return Form(self.center, {**self.noise, symbol: radius}) if radius else self


def linear(row, forms, bias):
    """Keep shared noise symbols through arbitrary signed row operations."""
    c, a = bias, {}
    for weight, form in zip(row, forms, strict=True):
        if weight:
            c += weight * form.center
            for key, value in form.noise.items():
                a[key] = a.get(key, 0) + weight * value
    return Form(c, {key: val for key, val in a.items() if val})


def box_dot(row, bounds, bias):
    lo = hi = bias
    for w, (a, b) in zip(row, bounds, strict=True):
        lo += w * (a if w >= 0 else b)
        hi += w * (b if w >= 0 else a)
    return lo, hi


@dataclass(frozen=True)
class State:
    zone: tuple[Form, ...]
    box: tuple[tuple[F, F], ...]
    lip: F
    tail: F = F(0)
    contraction: F | None = None
    step: F | None = None
    injection: F = F(0)

    def record(self):
        result = dict(hull=[list(z.interval()) for z in self.zone],
                      box=[list(b) for b in self.box], lipschitz=self.lip,
                      noise_symbols=len({k for z in self.zone for k in z.noise}))
        if self.contraction is not None:
            result.update(contraction=self.contraction, last_step=self.step,
                          future_radius=self.tail,
                          equilibrium_lipschitz=self.injection / (1 - self.contraction))
        return result


def affine(x, w, b):
    return State(tuple(linear(r, x.zone, t) for r, t in zip(w, b, strict=True)),
                 tuple(box_dot(r, x.box, t) for r, t in zip(w, b, strict=True)),
                 norm(w) * x.lip)


def loxo(dim, decay, cosine, sine, lag):
    """Integer powers of a damped planar rotation, including negative lags."""
    require(dim % 2 == 0 and type(lag) is int, "expected interleaved planes and signed lag")
    d, c, s = map(rational, (decay, cosine, sine))
    require(0 < d <= 1 and c*c+s*s == 1, "invalid decay or rotation")
    a, b = F(1), F(0)
    if lag < 0:
        s = -s
    k = abs(lag)
    while k:
        if k & 1:
            a, b = a*c-b*s, a*s+b*c
        c, s = c*c-s*s, 2*c*s
        k //= 2
    w = [[F(0)] * dim for _ in range(dim)]
    a, b = a * d**lag, b * d**lag
    for i in range(0, dim, 2):
        w[i][i:i+2], w[i+1][i:i+2] = (a, -b), (b, a)
    return w


def lut_params(op, size):
    bits, group = op["bits"], op["group"]
    require(type(bits) is int and 2 <= bits <= 5, "bit width")
    require(type(group) is int and group > 0 and size % group == 0, "group size")
    levels = vector(op["lut"], 1 << bits)
    bias = vector(op["bias"])
    codes = op["codes"]
    require(type(codes) is list and len(codes) == len(bias), "code rows")
    for row in codes:
        require(type(row) is list and len(row) == size and
                all(type(j) is int and 0 <= j < len(levels) for j in row), "invalid index")
    gains, errors = (matrix(op[key], len(bias), size // group)
                     for key in ("scales", "tolerance"))
    for g, e in zip(gains, errors):
        require(all(0 <= r <= s for s, r in zip(g, e)), "negative scale or tolerance")
    return group, levels, bias, codes, gains, errors


def lookup(op, x):
    """Enclose the product of each uncertain gain and its group's dot product."""
    group, lut, bias, codes, gains, errors = lut_params(op, len(x.zone))
    zone, boxes, lips = [], [], []
    for i, (row, s, e, b) in enumerate(zip(codes, gains, errors, bias)):
        weights, radius, lip = [], F(0), F(0)
        lo = hi = b
        for j, (gain, tol) in enumerate(zip(s, e)):
            block = slice(j * group, (j + 1) * group)
            values = [lut[k] for k in row[block]]
            weights.extend(gain * v for v in values)
            if tol:
                radius += tol * linear(values, x.zone[block], F(0)).magnitude()
            a, h = box_dot(values, x.box[block], F(0))
            products = [t * z for t in (gain - tol, gain + tol) for z in (a, h)]
            lo, hi = lo + min(products), hi + max(products)
            lip += (gain + tol) * sum(map(abs, values))
        form = linear(weights, x.zone, b)
        zone.append(form.with_error(f"{op['id']}/{i}", radius))
        boxes.append((lo, hi))
        lips.append(lip)
    return State(tuple(zone), tuple(boxes), max(lips) * x.lip)


def loop(op, x):
    size, n = len(x.zone), op["steps"]
    require(type(n) is int and n >= 1, "positive loop count")
    w = matrix(op["weight"], size, size)
    q = norm(w)
    index = max(range(size), key=lambda i: sum(map(abs, w[i])))
    require(q < 1, "infinity norm fails contraction", row=index, norm=q,
            maximizing_input=[1 if v >= 0 else -1 for v in w[index]])
    z = State((Form(F(0), {}),) * size, ((F(0), F(0)),) * size, F(0))
    for _ in range(n):
        prev = z
        y = affine(z, w, [F(0)] * size)
        z = State(tuple(linear((1, 1), (a, b), F(0)) for a, b in zip(x.zone, y.zone)),
                  tuple((a+c, b+d) for (a, b), (c, d) in zip(x.box, y.box)), x.lip + y.lip)
    delta = max(a.diff(b).magnitude() for a, b in zip(z.zone, prev.zone))
    return State(z.zone, z.box, z.lip, q * delta / (1-q), q, delta, x.lip)


SCHEMA = {"input": "center radius", "affine": "src weight bias",
          "error": "src radius", "loxo": "src decay cos sin lag",
          "lut": "src bits group lut codes scales tolerance bias",
          "loop": "src steps weight", "clock": "src"}


def interpret(program):
    fields(program, "nodes outputs min_margin max_lipschitz")
    require(type(program["nodes"]) is list and program["nodes"], "empty program")
    states, kinds = {}, {}
    for op in program["nodes"]:
        require(type(op) is dict and type(op.get("op")) is str and op["op"] in SCHEMA,
                "unknown instruction")
        kind = op["op"]
        fields(op, "id op " + SCHEMA[kind])
        key = op["id"]
        require(type(key) is str and key.isascii() and key.isidentifier()
                and key not in states, "invalid or repeated name", name=key)
        if kind == "input":
            require(not states, "one input at start")
            c = vector(op["center"])
            points = tuple(Form(v, {}) for v in c)
            bounds = tuple((v, v) for v in c)
            x = State(points, bounds, F(1))
        else:
            name = op["src"]
            require(type(name) is str and name in states and kinds[name] != "clock",
                    "invalid source", source=name)
            x = states[name]
        dim = len(x.zone)
        if kind in ("input", "error"):
            r = vector(op["radius"], dim)
            z = State(tuple(f.with_error(f"{key}/{i}", t)
                            for i, (f, t) in enumerate(zip(x.zone, r))),
                      tuple((a-t, b+t) for (a, b), t in zip(x.box, r)), x.lip)
        elif kind == "affine":
            bias = vector(op["bias"])
            z = affine(x, matrix(op["weight"], len(bias), dim), bias)
        elif kind == "loxo":
            z = affine(x, loxo(dim, op["decay"], op["cos"], op["sin"], op["lag"]),
                       [F(0)] * dim)
        elif kind == "lut":
            z = lookup(op, x)
        elif kind == "loop":
            z = loop(op, x)
        else:
            require(kinds[name] == "loop", "clock must guard a loop")
            z = x
        states[key], kinds[key] = z, kind
    outputs = program["outputs"]
    require(type(outputs) is list and len(outputs) >= 2 and
            all(type(s) is str and s in states for s in outputs) and
            len(set(outputs)) == len(outputs), "expected reference and distinct alternatives")
    require({k for k in kinds if kinds[k] == "clock"} <= set(outputs),
            "unchecked clock")
    return states, kinds


def analyse(program):
    states, kinds = interpret(program)
    required, cap = map(rational, (program["min_margin"], program["max_lipschitz"]))
    require(required >= 0 and cap >= 0, "negative claim")
    ref = states[program["outputs"][0]]
    size = len(ref.zone)
    require(size > 1, "need at least two logits")
    winner = max(range(size), key=lambda i: ref.zone[i].center)
    guards = {}
    for key in program["outputs"]:
        x = states[key]
        require(len(x.zone) == size, "output width mismatch")
        is_clock = kinds[key] == "clock"
        lip = x.injection / (1 - x.contraction) if is_clock else x.lip
        require(lip <= cap, "Lipschitz budget exceeded", node=key, bound=lip, cap=cap)
        tail = 2*x.tail if is_clock else F(0)
        margins = {}
        for j in range(size):
            if j == winner:
                continue
            contrast = x.zone[winner].diff(x.zone[j])
            gap = contrast.interval()[0] - tail
            require(gap > required, "unproved strict margin", node=key,
                    winner=winner, rival=j, lower_bound=gap, threshold=required,
                    tail=tail, minimizing_noise={k: (-1 if a > 0 else 1)
                                                for k, a in contrast.noise.items()})
            margins[str(j)] = gap
        guards[key] = dict(margins=margins, certified_margin=min(margins.values()),
                           lipschitz=lip, future_pair_budget=tail)
    report = dict(winner=winner, guards=guards, nodes={k: s.record() for k, s in states.items()})
    return json.loads(json.dumps(report, default=str))


def certify(program):
    return dict(program=copy.deepcopy(program), proof=analyse(program))


def same(expected, actual, path=""):
    """Reject at the first unequal term, even when a modified bound remains true."""
    if type(expected) is type(actual):
        if type(expected) is dict and expected.keys() == actual.keys():
            for key in expected:
                same(expected[key], actual[key], f"{path}/{key}")
            return
        if type(expected) is list and len(expected) == len(actual):
            for index, (a, b) in enumerate(zip(expected, actual)):
                same(a, b, f"{path}/{index}")
            return
        if type(expected) in (str, int, F) and expected == actual:
            return
    raise Rejected("term mismatch", path=path, expected=expected, observed=actual)


def verify(trusted_program, certificate):
    fields(certificate, "program proof")
    same(trusted_program, certificate["program"], "/program")
    proof = analyse(trusted_program)
    same(proof, certificate["proof"], "/proof")
    return proof


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("program", type=Path)
    parser.add_argument("certificate", type=Path)
    parser.add_argument("--issue", action="store_true")
    args = parser.parse_args()
    model = load(args.program)
    if args.issue:
        with args.certificate.open("x") as stream:
            json.dump(certify(model), stream, indent=2)
            stream.write("\n")
    else:
        print(json.dumps(verify(model, load(args.certificate))["guards"], indent=2))
