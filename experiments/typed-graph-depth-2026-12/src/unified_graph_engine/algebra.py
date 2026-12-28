"""Integer reference operations for the finite sparse-direction and Walsh tests."""

from fractions import Fraction
from itertools import combinations

from .memory import WALSH, Edge, Memory


def determinant(a):
    if len(a) == 1:
        return a[0][0]
    return sum(
        (-1) ** j * v * determinant([r[:j] + r[j + 1 :] for r in a[1:]])
        for j, v in enumerate(a[0])
    )


def minors(rows=WALSH):
    counts = {}
    for cols in combinations(range(len(rows[0])), len(rows)):
        d = abs(determinant([[row[j] for j in cols] for row in rows]))
        counts[d] = counts.get(d, 0) + 1
    return counts


def mul(a, b):
    return [
        [
            sum(x * y for x, y in zip(row, col, strict=True))
            for col in zip(*b, strict=True)
        ]
        for row in a
    ]


def fixture(d):
    vertices = list(map(str, range(d)))
    graph = Memory(Edge(i, "link", j) for i in vertices for j in vertices if i != j)
    return graph.matrix("link", vertices)


def directions(d):
    unit = [[int(i == j) for j in range(d)] for i in range(d)]
    return unit + [
        [x + s * y for x, y in zip(a, b)]
        for a, b in combinations(unit, 2)
        for s in (1, -1)
    ]


def codes(g, r):
    d = len(g)
    # J-I is enclosed by a common length d-2 generator plus the unit box.
    # Splitting that one generator into r proportional copies changes no width.
    yield "reencode", [[d - 2] + [0] * (r - 1) for _ in g], [1] * d
    for name in ("per_row", "shared"):
        h = []
        for row in g:
            cols = (
                [j for j, x in enumerate(row) if x]
                if name == "per_row"
                else list(range(d))
            )
            h.append([x if j in cols[:r] else 0 for j, x in enumerate(row)])
        yield name, h, [sum(a) - sum(b) for a, b in zip(g, h)]


def cliff(d, multiply=mul):
    g, u = fixture(d), directions(d)
    ref = [sum(map(abs, v)) for v in multiply(u, g)]
    result = []
    for r in reversed(range(1, d)):
        row = {"d": d, "r": r, "directions": len(u)}
        for name, h, rho in codes(g, r):
            values = [
                sum(map(abs, v)) + sum(x * abs(y) for x, y in zip(rho, w))
                for v, w in zip(multiply(u, h), u)
            ]
            if any(a < b for a, b in zip(values, ref)):
                raise ValueError("failed enclosure")
            measured = max(Fraction(a, b) for a, b in zip(values, ref))
            bound = (
                1 if name == "reencode" else d - r + int(name == "shared" and r >= 2)
            )
            row[name] = {
                "measured": str(measured),
                "expected": bound,
                "match": measured == bound,
            }
        result.append(row)
    return result


def rne(y):
    if y <= 0 or y % 2 == 0:
        return y
    return y + 1 if y % 4 == 3 else y - 1
