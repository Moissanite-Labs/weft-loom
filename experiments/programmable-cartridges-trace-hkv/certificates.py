"""Exact rational witnesses and counterexamples. Never infer a guarantee from depth alone."""
from fractions import Fraction as F
import json
from math import isqrt
from itertools import product

import numpy as np

from engine import HKVCompressor, memory, rational_dot

EPS = F(1, 1000)
BUDGET = F(1, 100000)


def ensure(ok, message):
    if not ok:
        raise ArithmeticError(message)


def dot(x, y):
    return sum((a*b for a, b in zip(x, y, strict=True)), F(0))


def multiply(a, b):
    return [[dot(x, y) for y in zip(*b)] for x in a]


def projection():
    # Three mutually perpendicular rational lines. A fourth direction is omitted.
    frames = [[F(3, 5), F(4, 5), 0, 0], [F(-4, 5), F(3, 5), 0, 0], [0, 0, 1, 0]]
    matrices = [[[a*b for b in u] for a in u] for u in frames]
    for i, p in enumerate(matrices):
        for j, q in enumerate(matrices):
            ensure(multiply(p, q) == (p if i == j else [[0]*4]*4), "projector product")
    for x in product(range(-2, 3), repeat=4):
        images = [[dot(a, x) for a in p] for p in matrices]
        y = list(map(sum, zip(*images)))
        ensure(y == [*x[:3], 0], "sum")
        for u in frames:
            z = dot(x, u)
            for t in range(-2, 3):
                ensure(sum((a-t*b)**2 for a, b in zip(x, u)) ==
                       dot(x, x)-z*z+(t-z)**2, "least squares")
    ensure(dot(frames[0], [1, 0, 0, 0]) == F(3, 5), "oblique control")
    return dict(vectors=625, line_comparisons=9375, oblique_norm="3/5")


def regimes(depth, gap=F(1, 16384), tail=F(1, 16384), budget=BUDGET):
    # Exact ratio depth for this choice of prefix length and r/d=1/2.
    h = (16*depth*32 + 30)//31
    dense, packed = memory(depth, h+8, 16, depth, 8, 8, 32)
    key = gap*(depth-1)+tail
    prob = key+2*budget
    output = key/4+prob/4
    return h, F(dense, packed), prob, output


def fixture(depth):
    h, _, _, _ = regimes(depth)
    t = h+8
    anchor = np.zeros((t, 16))
    for i in range(t):
        axis = i % 16
        anchor[i, axis] = (1 if i//16 % 2 else -1)*(0.5 if axis < 8 else 1/16384)
    k = np.repeat(anchor[None], depth, axis=0)
    for i in range(depth):
        k[i, :, 0] += (depth-1-i)/16384
    q = np.ones((depth, 16))
    q[:, 1::2] = -1
    return k, k/4, q


def frow(v):
    return tuple(F(float(x)) for x in v)


def exact_rows(cache, layer, side):
    """Reconstruct over Q, interpreting each stored binary64 word exactly."""
    j = layer//cache.span
    rows = map(frow, cache.codes[side, j])
    if cache.maps is not None:
        cols = list(zip(*map(frow, cache.maps[side, j])))
        for row in rows:
            yield tuple(dot(row, col) for col in cols)
    else:
        yield from rows
    yield from map(frow, cache.suffix[side, layer])


def verify_binary(k, v, q, archive, key_cap):
    """Certify the premises for every layer and row including SVD roundoff."""
    def sqdiff(a, b):
        return sum((x-y)**2 for x, y in zip(a, b, strict=True))

    for i, query in enumerate(q):
        ensure(rational_dot(query, query) <= len(query), "query norm")
        for side, data in enumerate((k, v)):
            bound = (key_cap/(4 if side else 1))**2
            rows = exact_rows(archive, i, side)
            for row, reconstructed in zip(data[i], rows, strict=True):
                x = frow(row)
                ensure(sqdiff(x, reconstructed) <= bound, "row bound")
                if side:
                    ensure(dot(x, x) <= F(1, 16), "value norm")


def root_upper(x, bits=64):
    """Enclose a nonnegative rational square root on a fixed dyadic grid."""
    scale = 1 << bits
    a = x.numerator*scale*scale
    b = x.denominator
    s = isqrt(a//b)
    return F(s+int(s*s*b < a), scale)


def certify(k, v, q, archive, budget=0):
    """One-query mathematical error certificate over the stored binary arrays."""
    from engine import array
    k, v, q = array(k, 3), array(v, 3), array(q, 2)
    l, _, d = archive.shape
    ensure(k.shape == v.shape == archive.shape and q.shape == (l, d), "cache shape")
    bounds = []
    for i in range(l):
        maxima = []
        value_norm = F(0)
        for side, dense in enumerate((k, v)):
            restored = exact_rows(archive, i, side)
            worst = F(0)
            for row, z in zip(dense[i], restored, strict=True):
                x = frow(row)
                worst = max(worst, sum((a-b)**2 for a, b in zip(x, z, strict=True)))
                if side:
                    value_norm = max(value_norm, dot(x, x))
            maxima.append(worst)
        beta = archive.read(i, q[i], budget).mass_cap if budget else F(0)
        prob = min(F(2), root_upper(rational_dot(q[i], q[i])*maxima[0]/d)+2*beta)
        out = root_upper(maxima[1])+root_upper(value_norm)*prob
        bounds.append((prob, out))
    prob, out = map(max, zip(*bounds))
    return dict(l1_cap=str(prob), output_cap=str(out), passes=max(prob, out)<EPS,
                kv_rows=2*k.shape[0]*k.shape[1])


def run():
    result = dict(projection=projection(), layouts=[])
    for depth in range(4, 17):
        h, ratio, prob, output = regimes(depth)
        k, v, q = fixture(depth)
        archive = HKVCompressor(depth, 8, 8, 32).fit(k, v)
        ensure(F(*archive.bytes) == ratio == depth, "exact payload size")
        verify_binary(k, v, q, archive, F(depth, 16384))
        ensure(max(prob, output) < EPS, "error envelope")
        result["layouts"].append(dict(depth=depth, tokens=h+8, ratio=str(ratio),
                                      dense_bytes=archive.bytes[0], packed_bytes=archive.bytes[1],
                                      l1_cap=str(prob), output_cap=str(output),
                                      verified_rows=2*depth*(h+8)))
    # Finite boundary and a two-key softmax counterexample. e^2 > 1+2+2 = 5.
    ensure(regimes(16)[2] < EPS <= regimes(17)[2], "depth boundary")
    result["first_uncertified_depth"] = 17
    result["swapped_logits_l1_lower"] = str(2*F(5-1, 5+1))
    # Directed box test, strict nonzero tail on a shortened last block.
    k = np.array([[[-40., 0., 0., 0.]]*5 + [[0., 0., 0., 0.]]])
    a = HKVCompressor(1, 1, 4, 3).fit(k, k)
    read = a.read(0, [1, 0, 0, 0], BUDGET)
    ensure(read.skipped == 5 and read.mass_cap == 5*(F(64, 84)**64) < BUDGET,
           "omitted mass")
    result["pruned_mass_cap"] = str(read.mass_cap)
    return result


if __name__ == "__main__":
    print(json.dumps(run(), indent=2, sort_keys=True))

