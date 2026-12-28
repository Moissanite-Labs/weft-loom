"""Measure the native residual loop including the foreign function call."""
import json
from random import Random
from time import process_time_ns

from cascade_elites.engine import digest
from cascade_elites.quant import Quant, ROTATIONS, D


def reference(data, g):
    levels = g[1:]
    a, b = ROTATIONS[g[0]]
    m = len(levels)
    mids = [D*(x+y) for x,y in zip(levels, levels[1:])]
    out = [0]*(4+3*m)
    for i in range(0, len(data), 2):
        x, y = data[i:i+2]
        for k, z in enumerate((abs(a*x+b*y), abs(a*y-b*x))):
            j = 0
            while j+1 < m and 2*z > mids[j]:
                j += 1
            error = (z-D*levels[j])**2
            if error > out[1]:
                out[1:4] = [error, i+k, j]
            out[0] += error
            out[4+j] += 1
            out[4+m+j] += z
            out[4+2*m+j] += error
    return out


def compare(bits):
    domain = Quant(400, bits)
    rng = Random(401)
    tables = [domain.sample(rng) for _ in range(128)]
    domain.measure(tables[0], 1)
    start = process_time_ns()
    expected = [reference(domain.data[1], g) for g in tables]
    python_ns = process_time_ns()-start
    start = process_time_ns()
    actual = [domain.measure(g, 1) for g in tables]
    cpp_ns = process_time_ns()-start
    if expected != actual:
        raise ArithmeticError("mismatched native statistics")
    return dict(bits=bits, coordinates=len(domain.data[1])*len(tables), digest=digest(actual),
                python_ns=python_ns, cpp_ns=cpp_ns, ratio=round(python_ns/cpp_ns, 3))


if __name__ == "__main__":
    print(json.dumps([compare(bits) for bits in (3,4)], indent=2))
