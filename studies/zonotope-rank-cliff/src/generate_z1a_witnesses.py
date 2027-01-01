#!/usr/bin/env python3
"""Witness generator for Theorem Z1-A (sparse-query zonotope rank cliff).

Pure stdlib, exact Fraction and int arithmetic only. The output holds claims and
certificates, never scores. The verifier shares no code with this file.

Usage: python3 -I -B src/generate_z1a_witnesses.py [--out PATH]
"""
from __future__ import annotations

import argparse
from fractions import Fraction
from itertools import combinations, product
import json
from pathlib import Path

ZERO = Fraction(0)
ONE = Fraction(1)


def txt(value):
    value = Fraction(value)
    if value.denominator == 1:
        return str(value.numerator)
    return f"{value.numerator}/{value.denominator}"


def tm(matrix):
    return [[txt(x) for x in row] for row in matrix]


def tv(vector):
    return [txt(x) for x in vector]


def mat(rows):
    return [[Fraction(x) for x in row] for row in rows]


def ceil_div(a, b):
    return -(-a // b)


def wrap(a, n):
    return a - a // n * n


def dot(a, b):
    return sum((x * y for x, y in zip(a, b)), ZERO)


def columns(matrix, width):
    return [[row[c] for row in matrix] for c in range(width)]


def support_value(matrix, u):
    width = len(matrix[0]) if matrix else 0
    return sum((abs(dot(u, col)) for col in columns(matrix, width)), ZERO)


def code_value(h, rho, u):
    return support_value(h, u) + sum((r * abs(x) for r, x in zip(rho, u)), ZERO)


def reduce_rows(rows, width):
    work = [list(r) for r in rows]
    pivots = []
    top = 0
    for col in range(width):
        found = None
        for i in range(top, len(work)):
            if work[i][col] != 0:
                found = i
                break
        if found is None:
            continue
        work[top], work[found] = work[found], work[top]
        lead = work[top][col]
        work[top] = [x * Fraction(lead.denominator, lead.numerator) for x in work[top]]
        for i in range(len(work)):
            if i != top and work[i][col] != 0:
                factor = work[i][col]
                work[i] = [x - factor * y for x, y in zip(work[i], work[top])]
        pivots.append(col)
        top += 1
    return work, pivots


def solve_square(rows, rhs):
    n = len(rows)
    work, pivots = reduce_rows([list(r) + [b] for r, b in zip(rows, rhs)], n)
    if len(pivots) != n:
        return None
    return [work[i][n] for i in range(n)]


def rank_of(rows):
    if not rows:
        return 0
    return len(reduce_rows(rows, len(rows[0]))[1])


def independent_rows(matrix, rows):
    chosen = []
    for i in rows:
        if rank_of([matrix[j] for j in chosen + [i]]) == len(chosen) + 1:
            chosen.append(i)
    return chosen


def determinant(rows):
    work = [list(r) for r in rows]
    n = len(work)
    out = ONE
    for col in range(n):
        found = next((i for i in range(col, n) if work[i][col] != 0), None)
        if found is None:
            return ZERO
        if found != col:
            work[col], work[found] = work[found], work[col]
            out = -out
        lead = work[col][col]
        out *= lead
        for i in range(col + 1, n):
            factor = work[i][col] * Fraction(lead.denominator, lead.numerator)
            work[i] = [x - factor * y for x, y in zip(work[i], work[col])]
    return out


def ratio(a, b):
    a = Fraction(a)
    b = Fraction(b)
    return Fraction(a.numerator * b.denominator, a.denominator * b.numerator)


def minimal_query(g, k, i):
    """Exact tau_i and a smallest-support minimiser, over vertex candidates."""
    d = len(g)
    m = len(g[0])
    best = None
    for size in range(1, k + 1):
        for support in combinations(range(d), size):
            if i not in support:
                continue
            anchor = [ONE if j == i else ZERO for j in support]
            normals = [[g[j][c] for j in support] for c in range(m)]
            normals += [[ONE if a == b else ZERO for b in range(size)] for a in range(size) if support[a] != i]
            for picked in combinations(range(len(normals)), size - 1):
                sol = solve_square([anchor] + [normals[p] for p in picked], [ONE] + [ZERO] * (size - 1))
                if sol is None:
                    continue
                u = [ZERO] * d
                for j, x in zip(support, sol):
                    u[j] = x
                key = (support_value(g, u), sum(1 for x in u if x != 0), tuple(u))
                if best is None or key < best:
                    best = key
    return best[0], list(best[2])


def construct_code(g, k):
    d = len(g)
    m = len(g[0])
    n = ceil_div(d, k)
    size_r = d - n
    queries = {i: minimal_query(g, k, i) for i in range(d)}
    pivots = []
    used = set()
    for _ in range(n):
        free = [i for i in range(d) if i not in used and i not in pivots]
        pick = free[0]
        pivots.append(pick)
        used.update(j for j, x in enumerate(queries[pick][1]) if x != 0)
    rest = [i for i in range(d) if i not in pivots]
    combo = {}
    for s, p in enumerate(pivots):
        u = queries[p][1]
        coeff = [-u[j] for j in rest]
        for q in pivots[:s]:
            coeff = [a - u[q] * b for a, b in zip(coeff, combo[q])]
        combo[p] = coeff
    basis_rows = independent_rows(g, rest)
    rank = len(basis_rows)
    signs = [(1,) + tail for tail in product((1, -1), repeat=m - 1)]
    images = [[dot(g[i], v) for i in basis_rows] for v in signs]
    best = None
    for picked in combinations(range(len(signs)), rank):
        value = abs(determinant([[images[c][a] for c in picked] for a in range(rank)])) if rank else ONE
        if best is None or value > best[0]:
            best = (value, picked)
    basis = [signs[c] for c in best[1]]
    h = [[ZERO] * size_r for _ in range(d)]
    for i in rest:
        for col, v in enumerate(basis):
            h[i][col] = dot(g[i], v)
    rho = [ZERO] * d
    for p in pivots:
        for col in range(size_r):
            h[p][col] = sum((c * h[j][col] for c, j in zip(combo[p], rest)), ZERO)
        residual = [g[p][c] - sum((a * g[j][c] for a, j in zip(combo[p], rest)), ZERO) for c in range(m)]
        rho[p] = sum((abs(x) for x in residual), ZERO)
    sign_basis = [[basis[col][c] for col in range(rank)] for c in range(m)]
    return {
        "H": h,
        "rho": rho,
        "sign_basis": sign_basis,
        "pivots": pivots,
        "queries": [queries[p][1] for p in pivots],
        "taus": [queries[p][0] for p in pivots],
    }


def rays(g, h, k):
    """Extreme rays of the linearity cells on every k-support."""
    d = len(g)
    seen = set()
    for support in combinations(range(d), k):
        normals = []
        for matrix in (g, h):
            width = len(matrix[0])
            normals += [[matrix[j][c] for j in support] for c in range(width)]
        normals += [[ONE if a == b else ZERO for b in range(k)] for a in range(k)]
        for picked in combinations(range(len(normals)), k - 1):
            work, piv = reduce_rows([normals[p] for p in picked], k)
            if len(piv) != k - 1:
                continue
            free = next(c for c in range(k) if c not in piv)
            sol = [ZERO] * k
            sol[free] = ONE
            for row, col in enumerate(piv):
                sol[col] = -work[row][free]
            u = [ZERO] * d
            for j, x in zip(support, sol):
                u[j] = x
            lead = next(x for x in u if x != 0)
            u = tuple(ratio(x, lead) for x in u)
            if u not in seen:
                seen.add(u)
                yield list(u)


def distortion(g, h, rho, k):
    """Smallest admissible kappa >= 1. It is 1 when g vanishes on every query and so does the code."""
    worst = ONE
    for u in rays(g, h, k):
        top = code_value(h, rho, u)
        low = support_value(g, u)
        if low == 0:
            if top != 0:
                return None
            continue
        worst = max(worst, ratio(top, low))
    return worst


def encloses(g, h, rho):
    d = len(g)
    if d == 1:
        return support_value(g, [ONE]) <= code_value(h, rho, [ONE])
    return all(support_value(g, u) <= code_value(h, rho, u) for u in rays(g, h, d))


def keep_code(g, keeps):
    h = [[g[i][c] if c in keeps[i] else ZERO for c in range(len(g[0]))] for i in range(len(g))]
    rho = [sum((abs(g[i][c]) for c in range(len(g[0])) if c not in keeps[i]), ZERO) for i in range(len(g))]
    return h, rho


def best_subset_kappa(g, k, r, shared):
    m = len(g[0])
    subsets = [s for size in range(0, min(r, m) + 1) for s in combinations(range(m), size)]
    if shared:
        choices = [[s] * len(g) for s in subsets]
    else:
        choices = product(subsets, repeat=len(g))
    best = None
    for keeps in choices:
        h, rho = keep_code(g, keeps)
        value = distortion(g, h, rho, k)
        if value is not None and (best is None or value < best):
            best = value
    return best


# ---------------------------------------------------------------------------
# Slice 1: tri-dichotomy and rank cliff
# ---------------------------------------------------------------------------

def obstruction_case(d, m, k, r):
    g = [[ZERO] * m for _ in range(d)]
    for i in range(r + 1):
        g[i][i] = ONE
    for b in range(d - r - 1):
        for c in range(r + 1):
            if c // (k - 1) == b:
                g[r + 1 + b][c] = ONE
    queries = []
    for i in range(r + 1):
        b = i // (k - 1)
        u = [ZERO] * d
        u[r + 1 + b] = ONE
        for c in range(r + 1):
            if c // (k - 1) == b:
                u[c] = -ONE
        queries.append(u)
    first = [[g[i][c] for c in range(r)] for i in range(d)]
    ones = [[ONE] * r for _ in range(d)]
    codes = [
        {"H": tm(first), "rho": tv([ZERO] * d)},
        {"H": tm(ones), "rho": tv([ONE] * d)},
        {"H": tm([[ZERO] * r for _ in range(d)]), "rho": tv([Fraction(m)] * d)},
    ]
    return {
        "case_id": f"s1_obstruction_d{d}_m{m}_k{k}_r{r}", "slice_id": "z1a_tri_dichotomy_and_cliff",
        "type": "obstruction", "d": d, "m": m, "k": k, "r": r, "G": tm(g),
        "kernel_queries": [tv(u) for u in queries], "sample_codes": codes,
    }


def tri_case(name, rows, k, r, reenc_h, flags):
    g = mat(rows)
    case = {
        "case_id": f"s1_tri_{name}", "slice_id": "z1a_tri_dichotomy_and_cliff", "type": "tri",
        "d": len(g), "m": len(g[0]), "k": k, "r": r, "G": tm(g),
        "reenc": flags[0], "coord": flags[1], "sub": flags[2],
    }
    if flags[0]:
        h = mat(reenc_h)
        case["reenc_code"] = {"H": tm(h), "rho": tv([ZERO] * len(g))}
    else:
        case["sample_codes"] = [
            {"H": tm([[g[i][c] for c in range(r)] for i in range(len(g))]), "rho": tv([ZERO] * len(g))},
            {"H": tm([[ONE] * r for _ in range(len(g))]), "rho": tv([Fraction(len(g[0]))] * len(g))},
        ]
    return case


def subset_case(d, m, k, r):
    g = [[ZERO] * m for _ in range(d)]
    g[0] = [ONE] * m
    g[1] = [ONE] * m
    for i in range(2, d):
        g[i][wrap(i - 2, m)] = Fraction(i)
    return {
        "case_id": f"s1_subset_d{d}_m{m}_k{k}_r{r}", "slice_id": "z1a_tri_dichotomy_and_cliff",
        "type": "subset_obstruction", "d": d, "m": m, "k": k, "r": r, "G": tm(g),
        "finite_subset_code_exists": 1 if r >= m else 0,
    }


def slice_one():
    cases = [obstruction_case(d, m, k, r) for d, m, k, r in ((3, 2, 2, 0), (4, 3, 2, 1), (5, 4, 3, 2), (6, 5, 3, 3), (6, 4, 4, 2), (5, 3, 2, 1))]
    cases += [
        tri_case("reenc_only", [[1, 1], [1, 1]], 2, 1, [[2], [2]], (1, 0, 0)),
        tri_case("coord_only", [[1, 0], [1, 0], [0, 1], [0, 1]], 2, 1, None, (0, 1, 0)),
        tri_case("all_three", [[1, 0], [2, 0], [0, 0]], 2, 1, [[1], [2], [0]], (1, 1, 1)),
        tri_case("none", [[1, 1], [1, 1], [1, -1], [1, -1]], 2, 1, None, (0, 0, 0)),
    ]
    cases += [subset_case(3, 3, 2, 1), subset_case(3, 3, 2, 2), subset_case(4, 2, 4, 2)]
    return cases


# ---------------------------------------------------------------------------
# Slice 2: uniform construction
# ---------------------------------------------------------------------------

def construction_case(name, rows, k, separation=False):
    g = mat(rows)
    d = len(g)
    n = ceil_div(d, k)
    size_r = d - n
    built = construct_code(g, k)
    kappa = distortion(g, built["H"], built["rho"], k)
    case = {
        "case_id": f"s2_{name}", "slice_id": "z1a_uniform_construction_bound", "type": "construction",
        "d": d, "m": len(g[0]), "k": k, "r": size_r, "G": tm(g),
        "H": tm(built["H"]), "rho": tv(built["rho"]), "sign_basis": built["sign_basis"],
        "pivots": built["pivots"], "queries": [tv(u) for u in built["queries"]], "taus": tv(built["taus"]),
        "kappa": txt(kappa), "bound": size_r + (size_r + 1) * ((1 << n) - (1 << max(0, n - k))),
    }
    if separation:
        case["subset_kappa"] = txt(best_subset_kappa(g, k, size_r, True))
        case["coord_kappa"] = txt(best_subset_kappa(g, k, size_r, False))
    return case


def slice_two():
    e3 = Fraction(1001, 1000)
    e6 = Fraction(1000001, 1000000)
    return [
        construction_case("near_dep_d2_eps3", [[1, 1], [1, e3]], 2, True),
        construction_case("near_dep_d2_eps6", [[1, 1], [1, e6]], 2, True),
        construction_case("near_dep_d3k3", [[1, 0, 1], [0, 1, 1], [1, 1, Fraction(2001, 1000)]], 3, True),
        construction_case("d3k2", [[1, 0, 1], [0, 1, 1], [1, 1, Fraction(2001, 1000)]], 2),
        construction_case("d4k2", [[1, 0, 2, 1], [0, 1, 1, -1], [1, 1, 3, Fraction(1, 1000)], [2, -1, 3, 3]], 2),
        construction_case("d4k4", [[3, 1, 0, 1], [1, 2, 1, 0], [0, 1, 1, Fraction(1, 100)], [4, 3, 1, 1]], 4),
        construction_case("d5k2", [[1, 0, 0, 1], [0, 1, 0, 1], [0, 0, 1, 1], [1, 1, 0, Fraction(2001, 1000)], [1, -1, 2, 0]], 2),
        construction_case("d6k3", [[1, 0, 0, 1], [0, 1, 0, 1], [0, 0, 1, -1], [1, 1, 1, 1], [2, 1, 0, Fraction(3001, 1000)], [1, -1, 1, 0]], 3),
        construction_case("d6k2", [[1, 0, 1], [0, 1, 1], [1, 1, 0], [1, -1, 1], [2, 1, Fraction(1, 500)], [1, 2, -1]], 2),
        construction_case("rank_deficient_d4k2", [[1, 2, -1], [2, 4, -2], [-1, -2, 1], [3, 6, -3]], 2),
        construction_case("tau_zero_d3k2", [[1, 2], [1, 2], [0, 1]], 2),
    ]


# ---------------------------------------------------------------------------
# Slice 3: planar constant two
# ---------------------------------------------------------------------------

def planar_case(name, rows):
    g = mat(rows)
    m = len(g[0])
    norm = sum((abs(x) for x in g[0]), ZERO)
    case = {
        "case_id": f"s3_{name}", "slice_id": "z1a_planar_constant_two", "type": "planar",
        "d": 2, "m": m, "k": 2, "r": 1, "G": tm(g),
    }
    if norm == 0:
        h = [[ZERO], [sum((abs(x) for x in g[1]), ZERO)]]
        rho = [ZERO, ZERO]
    else:
        def f(t):
            return ratio(sum((abs(t * a + b) for a, b in zip(g[0], g[1])), ZERO), norm)

        points = sorted({ratio(-b, a) for a, b in zip(g[0], g[1]) if a != 0})
        floor = min(2 * f(t) - t for t in points)

        def drop(t):
            return f(t) - t

        if drop(points[0]) <= floor:
            beta = points[0] - (floor - drop(points[0])) * Fraction(1, 2)
        else:
            beta = None
            for lo, hi in zip(points, points[1:]):
                if drop(hi) <= floor:
                    beta = lo + ratio((drop(lo) - floor) * (hi - lo), drop(lo) - drop(hi))
                    break
            if beta is None:
                raise ValueError("no threshold found: planar lemma violated for " + name)
        h = [[norm], [-norm * beta]]
        rho = [ZERO, norm * f(beta)]
        case["beta"] = txt(beta)
    case["H"] = tm(h)
    case["rho"] = tv(rho)
    case["kappa"] = txt(distortion(g, h, rho, 2))
    return case


def slice_three():
    cases = [
        planar_case("trivial_row0_zero", [[0, 0], [3, -2]]),
        planar_case("single_column", [[2], [5]]),
        planar_case("square", [[1, 0], [0, 1]]),
        planar_case("near_degenerate", [[1, 1], [1, Fraction(1000001, 1000000)]]),
        planar_case("tiny_row0", [[Fraction(1, 1000000), 0], [1, 1]]),
        planar_case("hexagon", [[1, 0, 1], [0, 1, 1]]),
        planar_case("skew_m4", [[1, 2, -3, 0], [5, -1, 1, 2]]),
        planar_case("rational_m5", [[Fraction(1, 3), Fraction(-2, 7), 1, 4, 0], [2, 1, Fraction(-5, 4), 1, 3]]),
        planar_case("wide_spread", [[100, 1, -1], [-1, 100, 100]]),
    ]
    for m in (2, 5):
        g = [[1, 1] + [0] * (m - 2), [1, -1] + [0] * (m - 2)]
        cases.append({
            "case_id": f"s3_diamond_m{m}", "slice_id": "z1a_planar_constant_two", "type": "diamond",
            "d": 2, "m": m, "k": 2, "r": 1, "G": tm(mat(g)), "H": [["2"], ["0"]], "rho": ["0", "2"],
            "lower_bound": "2", "kappa": "2",
        })
    return cases


# ---------------------------------------------------------------------------
# Slice 4: Helly law and J_d - I_d
# ---------------------------------------------------------------------------

def helly_truth(g, h, rho):
    m = len(g[0])
    for eps in product((1, -1), repeat=m):
        x = [dot(row, eps) for row in g]
        low, high = -ONE, ONE
        for xi, hi, ri in zip(x, h, rho):
            if hi == 0:
                if abs(xi) > ri:
                    return 0
                continue
            ends = sorted((ratio(xi - ri, hi), ratio(xi + ri, hi)))
            low, high = max(low, ends[0]), min(high, ends[1])
        if low > high:
            return 0
    return 1


def helly_case(name, rows, h, rho):
    g = mat(rows)
    h = [Fraction(x) for x in h]
    rho = [Fraction(x) for x in rho]
    return {
        "case_id": f"s4_helly_{name}", "slice_id": "z1a_helly_and_jd_minus_id", "type": "helly",
        "d": len(g), "m": len(g[0]), "k": len(g), "r": 1, "G": tm(g),
        "H": [[txt(x)] for x in h], "rho": tv(rho), "contained": helly_truth(g, h, rho),
    }


def jd_matrix(d):
    return [[ZERO if i == c else ONE for c in range(d)] for i in range(d)]


def jd_case(d):
    table = []
    for r in range(1, d):
        keeps = []
        for i in range(d):
            if i <= r:
                keeps.append([c for c in range(r + 1) if c != i])
            else:
                keeps.append(list(range(r)))
        table.append({
            "r": r, "coord_lower": d - r, "coord_keeps": keeps,
            "sub_lower": d - 1 if r == 1 else d - r + 1, "sub_set": list(range(r)),
        })
    return {
        "case_id": f"s4_jd_d{d}", "slice_id": "z1a_helly_and_jd_minus_id", "type": "jd",
        "d": d, "m": d, "k": 2, "r": 1, "G": tm(jd_matrix(d)),
        "H": [[txt(d - 2)] for _ in range(d)], "rho": tv([ONE] * d), "octagonal_kappa": "1", "table": table,
    }


def slice_four():
    half = Fraction(1, 2)
    cases = [
        helly_case("pos_tight", [[1, 1], [1, -1]], [2, 0], [0, 2]),
        helly_case("neg_pair", [[1, 1], [1, -1]], [2, 2], [0, 0]),
        helly_case("neg_single", [[1, 1], [1, 1]], [1, 2], [half, 0]),
        helly_case("pos_three", [[1, 2], [2, 1], [1, 1]], [2, 2, 1], [1, 1, 1]),
        helly_case("neg_three", [[1, 2], [2, 1], [1, -1]], [2, 2, 1], [1, 1, 1]),
        helly_case("pos_signed", [[2, -1, 1], [-2, 1, 0]], [3, -3], [1, half]),
        helly_case("neg_signed", [[2, -1, 1], [-2, 1, 0]], [3, 3], [1, half]),
        helly_case("pos_zero_h", [[1, 0, 1, 0], [0, 1, 0, 1], [1, 1, 1, 1]], [0, 0, 4], [2, 2, 0]),
        helly_case("pos_d4m5", [[1, 1, 0, 0, 1], [1, 1, 1, 0, 0], [0, 1, 1, 1, 0], [1, 0, 0, 1, 1]], [2, 2, 2, 2], [2, 2, 2, 2]),
        helly_case("neg_d4m5", [[1, -1, 0, 0, 1], [1, 1, -1, 0, 0], [0, 1, 1, -1, 0], [1, 0, 0, 1, 1]], [2, 2, 2, 2], [1, 1, 1, 1]),
    ]
    cases += [jd_case(d) for d in range(3, 11)]
    return cases


# ---------------------------------------------------------------------------
# Controls, decoys, equivariance, fixtures
# ---------------------------------------------------------------------------

def decoys():
    rows = (
        ("obstruction_rank_raise", "s1_obstruction_d4_m3_k2_r1", ["r"], 1),
        ("obstruction_kernel_query_shift", "s1_obstruction_d5_m4_k3_r2", ["kernel_queries", 0, 0], "1/2"),
        ("tri_truth_flip", "s1_tri_reenc_only", ["coord"], 1),
        ("construction_residual_shrink", "s2_d3k2", ["rho", 0], "-1/1000000"),
        ("construction_distortion_understate", "s2_d4k2", ["kappa"], "-1/97"),
        ("construction_tau_shift", "s2_near_dep_d2_eps3", ["taus", 0], "1/1000000"),
        ("planar_threshold_shift", "s3_hexagon", ["beta"], "1/7"),
        ("planar_distortion_understate", "s3_skew_m4", ["kappa"], "-1/13"),
        ("diamond_below_two", "s3_diamond_m2", ["lower_bound"], "-1/100"),
        ("helly_slack_removed", "s4_helly_pos_tight", ["rho", 1], "-1/5"),
        ("jd_refuted_coord_d_minus_r_plus_1", "s4_jd_d4", ["table", 1, "coord_lower"], 1),
        ("jd_shared_subset_overstate", "s4_jd_d6", ["table", 2, "sub_lower"], 1),
    )
    out = []
    for index, (kind, target, path, delta) in enumerate(rows, 1):
        inverse = -delta if type(delta) is int else txt(-Fraction(delta))
        out.append({
            "decoy_id": f"dc{'0' if index < 10 else ''}{index}", "kind": kind, "target_case_id": target,
            "path": path, "shift": delta, "inverse_shift": inverse,
        })
    return out


EQUIV_BASES = {
    "column_sign_flip_and_perm": ("s2_near_dep_d2_eps3", "s2_d3k2", "s2_d4k2", "s2_rank_deficient_d4k2", "s3_hexagon",
                                  "s3_skew_m4", "s3_near_degenerate", "s4_helly_pos_three", "s4_helly_neg_signed"),
    "row_signed_permutation": ("s2_near_dep_d2_eps6", "s2_d3k2", "s2_d4k4", "s2_tau_zero_d3k2", "s3_rational_m5",
                               "s3_wide_spread", "s4_helly_pos_signed", "s4_helly_neg_three", "s4_jd_d4"),
    "rational_homothety_x64": ("s2_near_dep_d3k3", "s2_d4k2", "s2_d5k2", "s3_tiny_row0", "s3_rational_m5",
                               "s4_helly_pos_d4m5", "s4_helly_neg_pair", "s4_jd_d3", "s4_jd_d5"),
}


def equivariance(cases):
    by_id = {c["case_id"]: c for c in cases}
    out = {}
    for arm, bases in EQUIV_BASES.items():
        rows = []
        for base in bases:
            case = by_id[base]
            g = mat(case["G"])
            h = mat(case["H"])
            rho = [Fraction(x) for x in case["rho"]]
            d, m = len(g), len(g[0])
            row = {"base_case_id": base}
            if arm == "column_sign_flip_and_perm":
                perm = [wrap(c + 1, m) for c in range(m)]
                signs = [-1 if wrap(c, 2) == 0 else 1 for c in range(m)]
                row["column_perm"] = perm
                row["column_signs"] = signs
                g = [[signs[c] * line[perm[c]] for c in range(m)] for line in g]
            elif arm == "row_signed_permutation":
                perm = [wrap(i + 1, d) for i in range(d)]
                signs = [-1 if wrap(i, 2) == 0 else 1 for i in range(d)]
                row["row_perm"] = perm
                row["row_signs"] = signs
                g = [[signs[i] * x for x in g[perm[i]]] for i in range(d)]
                h = [[signs[i] * x for x in h[perm[i]]] for i in range(d)]
                rho = [rho[perm[i]] for i in range(d)]
            else:
                row["factor"] = 64
                g = [[64 * x for x in line] for line in g]
                h = [[64 * x for x in line] for line in h]
                rho = [64 * x for x in rho]
            row["G"], row["H"], row["rho"] = tm(g), tm(h), tv(rho)
            rows.append(row)
        out[arm] = rows
    return out


def positive_controls():
    return [
        {"control_id": "ctrl_obstruction_rank_two", "d": 4, "k": 2, "m": 3, "r": 1,
         "G": [["1", "0", "0"], ["0", "1", "0"], ["1", "0", "0"], ["0", "1", "0"]], "rank_on_kernel_rows": 2},
        {"control_id": "ctrl_diamond_exact_two", "d": 2, "k": 2, "m": 2, "r": 1,
         "G": [["1", "1"], ["1", "-1"]], "H": [["2"], ["0"]], "rho": ["0", "2"], "kappa": "2"},
        {"control_id": "ctrl_identical_rows_exact_one", "d": 2, "k": 2, "m": 3, "r": 1,
         "G": [["1", "1", "1"], ["1", "1", "1"]], "H": [["3"], ["3"]], "rho": ["0", "0"], "kappa": "1"},
        {"control_id": "ctrl_jd3_octagonal_one", "d": 3, "k": 2, "m": 3, "r": 1,
         "G": tm(jd_matrix(3)), "H": [["1"], ["1"], ["1"]], "rho": ["1", "1", "1"], "kappa": "1"},
    ]


def find_general_rank_refuter():
    """A rank-2 code that passes every 2-sparse query but not all queries."""
    state = 12345
    for _ in range(20000):
        draws = []
        for _ in range(3 * 2 + 3 * 2 + 3):
            state = wrap(state * 1103515245 + 12345, 2147483648)
            draws.append(wrap(state // 65536, 5))
        g = [[Fraction(draws[2 * i + j] - 2) for j in range(2)] + [Fraction(1)] for i in range(3)]
        h = [[Fraction(draws[6 + 2 * i + j] - 2) for j in range(2)] for i in range(3)]
        rho = [Fraction(draws[12 + i], 2) for i in range(3)]
        two = all(support_value(g, u) <= code_value(h, rho, u) for u in rays(g, h, 2))
        if two and rank_of(h) == 2 and not encloses(g, h, rho):
            return {"G": tm(g), "H": tm(h), "rho": tv(rho)}
    raise ValueError("no rank-2 refuter found")


def fixtures():
    sparse_g = tm(jd_matrix(3))
    return [
        {"fixture_id": "REENC_VS_SUBSET_SCOPE", "valid_claim_slot": "reencoding_exists_at_rank_one",
         "stronger_forbidden_slot": "shared_subset_exists_at_rank_one",
         "witness": {"G": [["1", "1"], ["1", "1"]], "H": [["2"], ["2"]], "rho": ["0", "0"], "k": 2}},
        {"fixture_id": "SPARSE_VS_FULL_SCOPE", "valid_claim_slot": "two_sparse_distortion_one",
         "stronger_forbidden_slot": "all_query_distortion_one",
         "witness": {"G": sparse_g, "H": [["1"], ["1"], ["1"]], "rho": ["1", "1", "1"], "k": 2}},
        {"fixture_id": "PLANAR_SUPPORT_VS_AREA_SCOPE", "valid_claim_slot": "planar_support_distortion",
         "stronger_forbidden_slot": "planar_area_ratio",
         "witness": {key: value for key, value in planar_case("fixture", [[1, 0, 1], [0, 1, 1]]).items()
                     if key in ("G", "H", "rho", "kappa")}},
        {"fixture_id": "RANK1_HELLY_VS_GENERAL_SCOPE", "valid_claim_slot": "pairwise_test_decides_rank_one",
         "stronger_forbidden_slot": "pairwise_test_decides_every_rank",
         "witness": {"G": [["1", "2"], ["2", "1"], ["1", "1"]], "H": [["2"], ["2"], ["1"]], "rho": ["1", "1", "1"],
                     "refuter": find_general_rank_refuter()}},
    ]


CITATIONS = (
    ("gopalan_2012", "P. Gopalan, C. Huang, H. Simitci, S. Yekhanin", "On the Locality of Codeword Symbols, IEEE Trans. Inf. Theory 58(11):6925-6934, 2012",
     ["DOI: 10.1109/tit.2012.2208937", "arXiv:1106.3625"]),
    ("sadraddini_tedrake_2019", "S. Sadraddini, R. Tedrake", "Linear Encodings for Polytope Containment Problems, IEEE CDC 2019", ["arXiv:1903.05214"]),
    ("kulmburg_althoff_2021", "A. Kulmburg, M. Althoff", "On the co-NP-completeness of the zonotope containment problem, European Journal of Control 2021",
     ["DOI: 10.1016/j.ejcon.2021.06.028", "arXiv:2101.07716"]),
    ("order_reduction", "C. Combastel; A. Girard; A.-K. Kopetzki, B. Schuermann, M. Althoff", "ECC 2003; HSCC 2005; CDC 2017 zonotope order reduction", []),
    ("zonoid_and_auerbach", "J. Bourgain, J. Lindenstrauss, V. Milman; S. Campi, D. Haas, W. Weil; H. Auerbach", "Acta Math. 1989; DCG 1994; Auerbach 1930 and Banach 1932", []),
    ("projection_constant", "J. Blatter, E. W. Cheney; C. Franchetti", "Ann. Mat. Pura Appl. 1974; 1990 hyperplane projection constant", []),
    ("affine_arithmetic", "J. Stolfi, L. H. de Figueiredo", "Classical affine arithmetic, 1997", []),
    ("planar_area_ratio", "Classical, the task file names no single source",
     "A centrally symmetric planar body fits in a parallelogram of at most twice its area. This is a ratio of areas and not the width distortion of Part 4", []),
)


def no_float(token):
    raise ValueError(f"binary float literal {token[:40]}")


def build(root):
    base = slice_one() + slice_two() + slice_three() + slice_four()
    router = json.loads(root.joinpath("data", "z1a_ant_router_log.json").read_text(encoding="utf-8"),
                        parse_float=no_float, parse_constant=no_float)
    arms = equivariance(base)
    controls = positive_controls()
    slots = fixtures()
    shifts = decoys()
    manifest = {
        "base_count": len(base), "decoy_count": len(shifts),
        "equivariance_count": sum(len(rows) for rows in arms.values()),
        "positive_control_count": len(controls), "fixture_count": len(slots),
    }
    manifest["expected_total_frames"] = sum(manifest.values())
    return {
        "schema": "z1a_zonotope_rank_cliff_raw_witnesses.v1",
        "study": "z1a_sparse_query_zonotope_rank_cliff",
        "target_repo": "Moissanite-Labs/weft-loom",
        "ant_router_provenance": router,
        "citations": [{"id": i, "authors": a, "venue": v, "identifiers": ids, "label": "N0"} for i, a, v, ids in CITATIONS],
        "frame_manifest": manifest,
        "base_cases": base,
        "decoy_cases": shifts,
        "equivariance_cases": arms,
        "positive_controls": controls,
        "valid_witness_slot_fixtures": slots,
    }


def main():
    root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=root.joinpath("data", "z1a_raw_witnesses.json"))
    args = parser.parse_args()
    payload = json.dumps(build(root), sort_keys=True, indent=1, ensure_ascii=True, allow_nan=False) + "\n"
    args.out.write_text(payload, encoding="utf-8")
    print(f"wrote {len(payload)} bytes")


if __name__ == "__main__":
    main()
