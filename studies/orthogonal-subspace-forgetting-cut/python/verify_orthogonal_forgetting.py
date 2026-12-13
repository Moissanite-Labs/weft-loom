#!/usr/bin/env python3
"""Exact integer and rational verifier for the orthogonal subspace forgetting cut.

Read-only by default: verifies all exact integer/rational projection, interference,
dimension-pigeonhole, three-task capacity, and binary64 ill-conditioning witnesses
without writing files. Pass --write to emit certificate.json, --check <path> to
verify an existing certificate file byte-for-byte, or --mutate to run the 80-mutant
adversarial rejection suite.
"""

from __future__ import annotations

import argparse
import copy
import json
import math
import struct
import sys
from fractions import Fraction
from pathlib import Path
from typing import Any

STUDY_DIR = Path(__file__).resolve().parents[1]
DEFAULT_CERT_PATH = STUDY_DIR / "certificate.json"

SCHEMA_VERSION = "orthogonal-subspace-forgetting-cut/v1"
STUDY_NAME = "orthogonal-subspace-forgetting-cut"
LEAN_MODULE = "OrthogonalForgettingCert"
LEAN_TOOLCHAIN = "leanprover/lean4:v4.29.0"
LEAN_THEOREM_COUNT = 72
LEAN_AXIOM_COUNT = 0
C_SWEEP_VALUES = [-2, 0, 1, 3]
LAUCHLI_EXPONENT = 27
LAUCHLI_S = 1 << LAUCHLI_EXPONENT


class VerificationError(RuntimeError):
    """Raised when any exact algebraic invariant, control, or schema check fails."""


def require(condition: bool, message: str) -> None:
    if not isinstance(condition, bool) or not condition:
        raise VerificationError(message)


def mat_rows(mat: list[list[int]]) -> int:
    return len(mat)


def mat_cols(mat: list[list[int]]) -> int:
    return len(mat[0]) if mat else 0


def mat_transpose(mat: list[list[int]]) -> list[list[int]]:
    rows = len(mat)
    cols = len(mat[0])
    return [[mat[i][j] for i in range(rows)] for j in range(cols)]


def mat_mul(a: list[list[int]], b: list[list[int]]) -> list[list[int]]:
    rows = len(a)
    inner = len(a[0])
    require(len(b) == inner, "matrix dimension mismatch in mat_mul")
    cols = len(b[0])
    return [
        [sum(a[i][k] * b[k][j] for k in range(inner)) for j in range(cols)]
        for i in range(rows)
    ]


def mat_vec(mat: list[list[int]], vec: list[int]) -> list[int]:
    require(len(mat[0]) == len(vec), "dimension mismatch in mat_vec")
    return [sum(mat[i][k] * vec[k] for k in range(len(vec))) for i in range(len(mat))]


def mat_add(a: list[list[int]], b: list[list[int]]) -> list[list[int]]:
    return [[a[i][j] + b[i][j] for j in range(len(a[0]))] for i in range(len(a))]


def mat_scale(scalar: int, a: list[list[int]]) -> list[list[int]]:
    return [[scalar * a[i][j] for j in range(len(a[0]))] for i in range(len(a))]


def mat_identity(n: int, scale: int = 1) -> list[list[int]]:
    return [[scale if i == j else 0 for j in range(n)] for i in range(n)]


def mat_sub(a: list[list[int]], b: list[list[int]]) -> list[list[int]]:
    return [[a[i][j] - b[i][j] for j in range(len(a[0]))] for i in range(len(a))]


def mat_trace(a: list[list[int]]) -> int:
    return sum(a[i][i] for i in range(len(a)))


def mat_frob_inner(a: list[list[int]], b: list[list[int]]) -> int:
    return sum(a[i][j] * b[i][j] for i in range(len(a)) for j in range(len(a[0])))


def mat_frob_sq(a: list[list[int]]) -> int:
    return mat_frob_inner(a, a)


def mat_is_symmetric(a: list[list[int]]) -> bool:
    n = len(a)
    for i in range(n):
        if len(a[i]) != n:
            return False
        for j in range(i + 1, n):
            if a[i][j] != a[j][i]:
                return False
    return True


def mat_is_zero(a: list[list[int]]) -> bool:
    return all(val == 0 for row in a for val in row)


def vec_is_zero(v: list[int]) -> bool:
    return all(val == 0 for val in v)


def outer_product(n: list[int]) -> list[list[int]]:
    return [[n[i] * n[j] for j in range(len(n))] for i in range(len(n))]


def exact_det(mat: list[list[int]]) -> int:
    """Exact recursive cofactor determinant for small integer matrices (r <= 5)."""
    n = len(mat)
    if n == 0:
        return 1
    if n == 1:
        return mat[0][0]
    if n == 2:
        return mat[0][0] * mat[1][1] - mat[0][1] * mat[1][0]
    if n == 3:
        return (
            mat[0][0] * (mat[1][1] * mat[2][2] - mat[1][2] * mat[2][1])
            - mat[0][1] * (mat[1][0] * mat[2][2] - mat[1][2] * mat[2][0])
            + mat[0][2] * (mat[1][0] * mat[2][1] - mat[1][1] * mat[2][0])
        )
    total = 0
    for col in range(n):
        minor = [
            [mat[r][c] for c in range(n) if c != col]
            for r in range(1, n)
        ]
        sign = -1 if (col & 1) else 1
        total += sign * mat[0][col] * exact_det(minor)
    return total


def exact_adjugate(mat: list[list[int]]) -> list[list[int]]:
    """Exact classical adjugate matrix satisfying mat @ adj(mat) == det(mat) * I."""
    n = len(mat)
    if n == 1:
        return [[1]]
    adj = [[0 for _ in range(n)] for _ in range(n)]
    for i in range(n):
        for j in range(n):
            minor = [
                [mat[r][c] for c in range(n) if c != j]
                for r in range(n)
                if r != i
            ]
            sign = -1 if ((i + j) & 1) else 1
            adj[j][i] = sign * exact_det(minor)
    return adj


def cols_to_matrix(cols: list[list[int]]) -> list[list[int]]:
    """Convert a list of r column vectors in Z^d into a d x r matrix."""
    d = len(cols[0])
    r = len(cols)
    return [[cols[j][i] for j in range(r)] for i in range(d)]


def build_projector_objects(
    u_cols: list[list[int]],
) -> tuple[list[list[int]], list[list[int]], list[list[int]], int, list[list[int]], list[list[int]]]:
    u = cols_to_matrix(u_cols)
    d = len(u)
    ut = mat_transpose(u)
    g = mat_mul(ut, u)
    det_g = exact_det(g)
    adj_g = exact_adjugate(g)
    p_u = mat_mul(mat_mul(u, adj_g), ut)
    p_perp = mat_sub(mat_identity(d, det_g), p_u)
    return u, g, adj_g, det_g, p_u, p_perp


def build_rational_matrix(mat: list[list[int]], scale: int) -> list[list[Fraction]]:
    return [[Fraction(val, scale) for val in row] for row in mat]


def rat_mat_mul(a: list[list[Fraction]], b: list[list[Fraction]]) -> list[list[Fraction]]:
    rows = len(a)
    inner = len(a[0])
    cols = len(b[0])
    return [
        [sum((a[i][k] * b[k][j] for k in range(inner)), Fraction(0)) for j in range(cols)]
        for i in range(rows)
    ]


def rat_mat_trace(a: list[list[Fraction]]) -> Fraction:
    return sum((a[i][i] for i in range(len(a))), Fraction(0))


def rat_mat_frob_sq(a: list[list[Fraction]]) -> Fraction:
    return sum((val * val for row in a for val in row), Fraction(0))


def rat_mat_add(a: list[list[Fraction]], b: list[list[Fraction]]) -> list[list[Fraction]]:
    return [[a[i][j] + b[i][j] for j in range(len(a[0]))] for i in range(len(a))]


def rat_mat_sub(a: list[list[Fraction]], b: list[list[Fraction]]) -> list[list[Fraction]]:
    return [[a[i][j] - b[i][j] for j in range(len(a[0]))] for i in range(len(a))]


def rat_mat_scale(c: Fraction, a: list[list[Fraction]]) -> list[list[Fraction]]:
    return [[c * val for val in row] for row in a]


def rat_mat_identity(d: int) -> list[list[Fraction]]:
    return [[Fraction(1) if i == j else Fraction(0) for j in range(d)] for i in range(d)]


def f64_to_hex(x: float) -> str:
    bits = struct.unpack(">Q", struct.pack(">d", float(x)))[0]
    return f"0x{bits:016x}"


def f64_to_sci(x: float) -> str:
    return f"{float(x):.12e}"


def canonical_projection_specs() -> list[dict[str, Any]]:
    s = LAUCHLI_S
    return [
        {
            "name": "d2_r1_oblique",
            "u_cols": [[3, 2]],
            "dw1": [[2, -1], [1, 3]],
            "dw2": [[-1, 2], [3, -2]],
            "alpha": [5],
            "duality_normal": [-2, 3],
        },
        {
            "name": "d3_r1_general",
            "u_cols": [[2, -1, 3]],
            "dw1": [[1, 2, -1], [3, -1, 2]],
            "dw2": [[-2, 1, 1], [0, 2, -3]],
            "alpha": [-4],
            "duality_normal": None,
        },
        {
            "name": "d3_r2_gram_adjugate",
            "u_cols": [[1, 2, 1], [2, -1, 3]],
            "dw1": [[1, -2, 1], [0, 3, -1], [2, 1, -2]],
            "dw2": [[-1, 1, 2], [2, -1, 0], [1, -3, 1]],
            "alpha": [3, -2],
            "duality_normal": [7, -1, -5],
        },
        {
            "name": "d3_r2_lauchli_2p27",
            "u_cols": [[s, 1, 0], [s, 0, 1]],
            "dw1": [[1, -2, 1], [0, 1, -1], [2, 0, 1]],
            "dw2": [[-1, 1, 2], [1, -2, 1], [0, 1, -1]],
            "alpha": [2, -3],
            "duality_normal": [1, -s, -s],
        },
        {
            "name": "d4_r3_lauchli_2p27",
            "u_cols": [[s, 1, 0, 0], [s, 0, 1, 0], [s, 0, 0, 1]],
            "dw1": [[1, -2, 1, 0], [0, 1, -1, 2], [2, 0, 1, -1], [-1, 1, 2, 1]],
            "dw2": [[-1, 1, 0, 2], [2, -1, 1, 0], [0, 2, -1, 1], [1, 0, -2, 1]],
            "alpha": [2, -3, 5],
            "duality_normal": [1, -s, -s, -s],
        },
        {
            "name": "d5_r2_nonorth_general",
            "u_cols": [[1, -1, 2, 0, 1], [2, 1, 1, 3, 1]],
            "dw1": [[1, 0, -1, 2, 1], [-2, 1, 1, 0, -1], [0, 2, -1, 1, 2]],
            "dw2": [[2, -1, 0, 1, -1], [1, 1, -2, 1, 0], [-1, 0, 2, -1, 1]],
            "alpha": [3, -2],
            "duality_normal": None,
        },
    ]


def canonical_interference_specs() -> list[dict[str, Any]]:
    return [
        {
            "name": "d4_orth_r2_r2",
            "u_a_cols": [[1, 1, 0, 0], [2, 0, 1, -1]],
            "u_b_cols": [[1, -1, 0, 2], [1, -1, 1, 3]],
        },
        {
            "name": "d3_partial_r1_r1",
            "u_a_cols": [[1, 1, 0]],
            "u_b_cols": [[1, 0, 1]],
        },
        {
            "name": "d4_oblique_r2_r2_nonorth",
            "u_a_cols": [[1, 1, 0, 0], [0, 1, 1, 0]],
            "u_b_cols": [[1, 0, 1, 0], [0, 1, 0, 1]],
        },
        {
            "name": "d3_pigeonhole_r2_r2",
            "u_a_cols": [[1, 1, 0], [0, 1, 1]],
            "u_b_cols": [[1, 0, 1], [1, -1, 1]],
        },
        {
            "name": "d4_pigeonhole_r3_r2",
            "u_a_cols": [[1, 1, 0, 0], [0, 1, 1, 0], [0, 0, 1, 1]],
            "u_b_cols": [[1, 0, -1, 1], [1, 2, 0, -1]],
        },
        {
            "name": "d4_pigeonhole_r3_r3",
            "u_a_cols": [[1, 1, 0, 0], [0, 1, 1, 0], [1, 0, 1, 2]],
            "u_b_cols": [[1, 0, 1, 0], [0, 1, 0, 1], [1, -1, 2, 1]],
        },
        {
            "name": "d5_pigeonhole_r3_r4",
            "u_a_cols": [[1, 1, 0, 0, 0], [0, 1, 1, 0, 0], [0, 0, 1, 1, 1]],
            "u_b_cols": [
                [1, 0, 1, 0, 0],
                [0, 1, 0, 1, 0],
                [0, 0, 1, 0, 1],
                [1, -1, 0, 1, -1],
            ],
        },
    ]


def canonical_three_task_spec() -> dict[str, Any]:
    return {
        "name": "d5_three_task_r2_r1_r2",
        "d": 5,
        "u1_cols": [[1, 1, 1, 1, 0], [2, 0, 2, 0, 0]],
        "u2_cols": [[1, 1, -1, -1, 0]],
        "u3_cols": [[1, -1, -1, 1, 2], [1, -1, -1, 1, 6]],
    }


def make_projection_witness(spec: dict[str, Any]) -> dict[str, Any]:
    u, g, adj_g, det_g, p_u, p_perp = build_projector_objects(spec["u_cols"])
    d = len(u)
    r = len(u[0])
    m = len(spec["dw1"])
    dw1_pu = mat_mul(spec["dw1"], p_u)
    dw1_pperp = mat_mul(spec["dw1"], p_perp)
    dw1_frob_sq = mat_frob_sq(spec["dw1"])
    return {
        "name": spec["name"],
        "d": d,
        "r": r,
        "m": m,
        "u_cols": copy.deepcopy(spec["u_cols"]),
        "dw1": copy.deepcopy(spec["dw1"]),
        "dw2": copy.deepcopy(spec["dw2"]),
        "alpha": list(spec["alpha"]),
        "duality_normal": list(spec["duality_normal"]) if spec["duality_normal"] is not None else None,
        "g": g,
        "adj_g": adj_g,
        "det_g": det_g,
        "p_u": p_u,
        "p_perp": p_perp,
        "frobenius_cross_inner": mat_frob_inner(dw1_pu, dw1_pperp),
        "frobenius_dw_sq": dw1_frob_sq,
        "frobenius_scaled_total_sq": det_g * det_g * dw1_frob_sq,
        "frobenius_pu_sq": mat_frob_sq(dw1_pu),
        "frobenius_pperp_sq": mat_frob_sq(dw1_pperp),
        "test_step1_proj": copy.deepcopy(p_perp),
        "test_step2_proj": copy.deepcopy(p_perp),
    }


def verify_projection_witness(w: dict[str, Any]) -> dict[str, Any]:
    name = w["name"]
    u = cols_to_matrix(w["u_cols"])
    d = len(u)
    r = len(u[0])
    require(w["d"] == d, f"{name}: claimed d mismatch")
    require(w["r"] == r, f"{name}: claimed r mismatch")
    require(0 < r < d, f"{name}: invalid rank bounds")

    dw1 = w["dw1"]
    dw2 = w["dw2"]
    alpha = w["alpha"]
    m = len(dw1)
    require(w["m"] == m and len(dw2) == m, f"{name}: dW row mismatch")
    require(all(len(row) == d for row in dw1), f"{name}: dW1 column mismatch")
    require(all(len(row) == d for row in dw2), f"{name}: dW2 column mismatch")
    require(len(alpha) == r, f"{name}: alpha length mismatch")

    ut = mat_transpose(u)
    g_expected = mat_mul(ut, u)
    g = w["g"]
    adj_g = w["adj_g"]
    det_g = w["det_g"]
    p_u = w["p_u"]
    p_perp = w["p_perp"]

    require(g == g_expected, f"{name}: Gram matrix does not match U^T U")
    gram_symmetric = mat_is_symmetric(g)
    require(gram_symmetric, f"{name}: Gram matrix is not symmetric")
    require(det_g > 0, f"{name}: Gram determinant must be strictly positive")
    require(det_g == exact_det(g), f"{name}: Gram determinant mismatch")

    ga = mat_mul(g, adj_g)
    ag = mat_mul(adj_g, g)
    scaled_id_r = mat_identity(r, det_g)
    gram_adjugate_exact = (ga == scaled_id_r) and (ag == scaled_id_r)
    require(gram_adjugate_exact, f"{name}: G * adj(G) != det(G) * I_r")

    expected_pu = mat_mul(mat_mul(u, adj_g), ut)
    require(p_u == expected_pu, f"{name}: P_U != U adj(G) U^T")
    require(
        mat_add(p_u, p_perp) == mat_identity(d, det_g),
        f"{name}: P_U + P_perp != det(G) * I_d",
    )

    pu_symmetric = mat_is_symmetric(p_u)
    pperp_symmetric = mat_is_symmetric(p_perp)
    require(pu_symmetric, f"{name}: P_U not symmetric")
    require(pperp_symmetric, f"{name}: P_perp not symmetric")

    pu_scaled_idempotent = mat_mul(p_u, p_u) == mat_scale(det_g, p_u)
    pperp_scaled_idempotent = mat_mul(p_perp, p_perp) == mat_scale(det_g, p_perp)
    require(pu_scaled_idempotent, f"{name}: P_U^2 != det(G) P_U")
    require(pperp_scaled_idempotent, f"{name}: P_perp^2 != det(G) P_perp")

    cross_orthogonality_zero = mat_is_zero(mat_mul(p_u, p_perp)) and mat_is_zero(mat_mul(p_perp, p_u))
    require(cross_orthogonality_zero, f"{name}: P_U and P_perp are not orthogonal")

    trace_pu = mat_trace(p_u)
    trace_pperp = mat_trace(p_perp)
    trace_rank_exact = trace_pu == r * det_g
    trace_codim_exact = trace_pperp == (d - r) * det_g
    require(trace_rank_exact, f"{name}: tr(P_U) != r * det(G)")
    require(trace_codim_exact, f"{name}: tr(P_perp) != (d - r) * det(G)")

    # Exact single-step and two-step Task-A activation invariance on x = U * alpha
    x_a = mat_vec(u, alpha)
    proj1 = w["test_step1_proj"]
    proj2 = w["test_step2_proj"]
    drift_step1_a = mat_vec(mat_mul(dw1, proj1), x_a)
    drift_step1_b = mat_vec(dw1, mat_vec(proj1, x_a))
    drift_step2 = mat_vec(mat_add(mat_mul(dw1, proj1), mat_mul(dw2, proj2)), x_a)
    task_a_drift_step1_zero = vec_is_zero(drift_step1_a) and vec_is_zero(drift_step1_b)
    task_a_drift_step2_zero = vec_is_zero(drift_step2)
    require(task_a_drift_step1_zero, f"{name}: nonzero Task-A drift at step 1")
    require(task_a_drift_step2_zero, f"{name}: nonzero Task-A drift at step 2")

    # Also verify exact rational P_perp * U == 0 via Fraction
    rat_pu = build_rational_matrix(p_u, det_g)
    rat_pperp = build_rational_matrix(p_perp, det_g)
    rat_u = [[Fraction(val, 1) for val in row] for row in u]
    rat_leak = rat_mat_mul(rat_pperp, rat_u)
    require(all(val == 0 for row in rat_leak for val in row), f"{name}: rational P_perp U != 0")
    require(rat_mat_trace(rat_pu) == Fraction(r, 1), f"{name}: rational tr(P_U) != r")
    require(rat_mat_trace(rat_pperp) == Fraction(d - r, 1), f"{name}: rational tr(P_perp) != d-r")

    # Frobenius orthogonality and Pythagorean balance
    dw1_pu = mat_mul(dw1, p_u)
    dw1_pperp = mat_mul(dw1, p_perp)
    cross_inner = mat_frob_inner(dw1_pu, dw1_pperp)
    require(cross_inner == 0 and w["frobenius_cross_inner"] == 0, f"{name}: nonzero Frobenius cross inner")

    dw_sq = mat_frob_sq(dw1)
    scaled_total_sq = det_g * det_g * dw_sq
    pu_sq = mat_frob_sq(dw1_pu)
    pperp_sq = mat_frob_sq(dw1_pperp)
    require(w["frobenius_dw_sq"] == dw_sq, f"{name}: frobenius_dw_sq mismatch")
    require(w["frobenius_scaled_total_sq"] == scaled_total_sq, f"{name}: frobenius_scaled_total_sq mismatch")
    require(w["frobenius_pu_sq"] == pu_sq, f"{name}: frobenius_pu_sq mismatch")
    require(w["frobenius_pperp_sq"] == pperp_sq, f"{name}: frobenius_pperp_sq mismatch")
    pythagorean_exact = scaled_total_sq == pu_sq + pperp_sq
    require(pythagorean_exact, f"{name}: Pythagorean Frobenius balance failed")

    # Rational cross-check of Pythagorean balance
    rat_dw1 = [[Fraction(val, 1) for val in row] for row in dw1]
    rat_dw1_pu = rat_mat_mul(rat_dw1, rat_pu)
    rat_dw1_pperp = rat_mat_mul(rat_dw1, rat_pperp)
    require(
        rat_mat_frob_sq(rat_dw1) == rat_mat_frob_sq(rat_dw1_pu) + rat_mat_frob_sq(rat_dw1_pperp),
        f"{name}: rational Pythagorean Frobenius balance failed",
    )

    # Codimension-1 exact normal duality check
    duality_normal = w["duality_normal"]
    duality_checked = duality_normal is not None
    duality_exact = False
    duality_norm_sq = 0
    if duality_checked:
        require(r == d - 1, f"{name}: duality normal supplied for non-codim-1 case")
        require(len(duality_normal) == d, f"{name}: duality normal length mismatch")
        duality_norm_sq = sum(val * val for val in duality_normal)
        outer_n = outer_product(duality_normal)
        un_zero = vec_is_zero(mat_vec(ut, duality_normal))
        duality_exact = (duality_norm_sq == det_g) and (outer_n == p_perp) and un_zero
        require(duality_exact, f"{name}: codim-1 duality P_perp == n n^T failed")

    return {
        "name": name,
        "d": d,
        "r": r,
        "m": m,
        "gram_det": str(det_g),
        "trace_pu": str(trace_pu),
        "trace_pperp": str(trace_pperp),
        "gram_symmetric": gram_symmetric,
        "gram_adjugate_exact": gram_adjugate_exact,
        "pu_symmetric": pu_symmetric,
        "pperp_symmetric": pperp_symmetric,
        "pu_scaled_idempotent": pu_scaled_idempotent,
        "pperp_scaled_idempotent": pperp_scaled_idempotent,
        "cross_orthogonality_zero": cross_orthogonality_zero,
        "trace_rank_exact": trace_rank_exact,
        "trace_codim_exact": trace_codim_exact,
        "task_a_drift_step1_zero": task_a_drift_step1_zero,
        "task_a_drift_step2_zero": task_a_drift_step2_zero,
        "frobenius_cross_inner": str(cross_inner),
        "frobenius_dw_sq": str(dw_sq),
        "frobenius_scaled_total_sq": str(scaled_total_sq),
        "frobenius_pu_sq": str(pu_sq),
        "frobenius_pperp_sq": str(pperp_sq),
        "pythagorean_exact": pythagorean_exact,
        "duality_normal_checked": duality_checked,
        "duality_normal_exact": duality_exact,
        "duality_normal_norm_sq": str(duality_norm_sq),
    }


def make_interference_witness(spec: dict[str, Any]) -> dict[str, Any]:
    u_a, _, _, g_a, p_a, p_a_perp = build_projector_objects(spec["u_a_cols"])
    u_b, _, _, g_b, p_b, p_b_perp = build_projector_objects(spec["u_b_cols"])
    d = len(u_a)
    r_a = len(u_a[0])
    r_b = len(u_b[0])
    pq = mat_mul(p_a, p_b)
    tr_pq_scaled = mat_trace(pq)
    tr_pq_frac = Fraction(tr_pq_scaled, g_a * g_b)
    pq_frob_sq_scaled = mat_frob_sq(pq)
    comp_prod = mat_mul(p_a_perp, p_b_perp)
    comp_frob_sq_scaled = mat_frob_sq(comp_prod)
    pigeonhole_floor = max(0, r_a + r_b - d)
    scale_sq = (g_a * g_b) ** 2

    c_sweep = []
    for c in C_SWEEP_VALUES:
        # Cleared-denominator scale is (g_a * g_b)^2:
        # 2 tr(P) + 2c tr(Q) - ||P + Q||_F^2 = (r_A + (2c - 1) r_B) - 2 ||PQ||_F^2
        s_mat = mat_add(mat_scale(g_b, p_a), mat_scale(g_a, p_b))
        lhs_scaled = (
            2 * g_a * g_b * g_b * mat_trace(p_a)
            + 2 * c * g_a * g_a * g_b * mat_trace(p_b)
            - mat_frob_sq(s_mat)
        )
        upper_bound_scaled = (r_a + (2 * c - 1) * r_b) * scale_sq
        rhs_scaled = upper_bound_scaled - 2 * pq_frob_sq_scaled
        capacity_ceiling_scaled = (2 * d - r_a + (2 * c - 3) * r_b) * scale_sq
        c_sweep.append(
            {
                "c": c,
                "lhs_scaled": lhs_scaled,
                "rhs_scaled": rhs_scaled,
                "upper_bound_scaled": upper_bound_scaled,
                "capacity_ceiling_scaled": capacity_ceiling_scaled,
                "upper_bound_tight": pq_frob_sq_scaled == 0,
            }
        )

    return {
        "name": spec["name"],
        "d": d,
        "r_a": r_a,
        "r_b": r_b,
        "u_a_cols": copy.deepcopy(spec["u_a_cols"]),
        "u_b_cols": copy.deepcopy(spec["u_b_cols"]),
        "g_a": g_a,
        "g_b": g_b,
        "p_a": p_a,
        "p_b": p_b,
        "tr_pq_num": tr_pq_frac.numerator,
        "tr_pq_den": tr_pq_frac.denominator,
        "pq_frob_sq_scaled": pq_frob_sq_scaled,
        "comp_frob_sq_scaled": comp_frob_sq_scaled,
        "pigeonhole_floor": pigeonhole_floor,
        "orthogonality_exact": pq_frob_sq_scaled == 0,
        "c_sweep": c_sweep,
    }


def verify_interference_witness(w: dict[str, Any]) -> dict[str, Any]:
    name = w["name"]
    u_a, _, _, exp_ga, exp_pa, exp_pa_perp = build_projector_objects(w["u_a_cols"])
    u_b, _, _, exp_gb, exp_pb, exp_pb_perp = build_projector_objects(w["u_b_cols"])
    d = len(u_a)
    require(len(u_b) == d, f"{name}: ambient dimension mismatch between U_A and U_B")
    r_a = len(u_a[0])
    r_b = len(u_b[0])
    require(w["d"] == d and w["r_a"] == r_a and w["r_b"] == r_b, f"{name}: rank/dim metadata mismatch")
    require(exp_ga > 0 and exp_gb > 0, f"{name}: singular basis matrix")
    require(w["g_a"] == exp_ga and w["g_b"] == exp_gb, f"{name}: Gram determinant mismatch")
    require(w["p_a"] == exp_pa and w["p_b"] == exp_pb, f"{name}: projector mismatch")

    p_a = w["p_a"]
    p_b = w["p_b"]
    g_a = w["g_a"]
    g_b = w["g_b"]
    require(mat_is_symmetric(p_a) and mat_mul(p_a, p_a) == mat_scale(g_a, p_a), f"{name}: P_A invalid")
    require(mat_is_symmetric(p_b) and mat_mul(p_b, p_b) == mat_scale(g_b, p_b), f"{name}: P_B invalid")
    require(mat_trace(p_a) == r_a * g_a and mat_trace(p_b) == r_b * g_b, f"{name}: projector trace mismatch")

    pq = mat_mul(p_a, p_b)
    tr_pq_scaled = mat_trace(pq)
    pq_frob_sq_scaled = mat_frob_sq(pq)
    require(pq_frob_sq_scaled == g_a * g_b * tr_pq_scaled, f"{name}: ||PQ||_F^2 != g_a g_b tr(PQ)")
    require(w["pq_frob_sq_scaled"] == pq_frob_sq_scaled, f"{name}: claimed pq_frob_sq_scaled mismatch")

    tr_pq_frac = Fraction(tr_pq_scaled, g_a * g_b)
    require(
        w["tr_pq_num"] == tr_pq_frac.numerator and w["tr_pq_den"] == tr_pq_frac.denominator,
        f"{name}: tr(PQ) reduced fraction mismatch",
    )

    comp_prod = mat_mul(exp_pa_perp, exp_pb_perp)
    comp_frob_sq_scaled = mat_frob_sq(comp_prod)
    require(comp_frob_sq_scaled >= 0, f"{name}: negative complement slack")
    require(w["comp_frob_sq_scaled"] == comp_frob_sq_scaled, f"{name}: complement slack mismatch")

    scale_sq = (g_a * g_b) ** 2

    # Exact complement identity: ||PQ||_F^2 == (r_A + r_B - d) (g_A g_B)^2 + ||(I-P)(I-Q)||_F^2
    complement_identity_holds = (
        pq_frob_sq_scaled == (r_a + r_b - d) * scale_sq + comp_frob_sq_scaled
    )
    require(complement_identity_holds, f"{name}: complement identity failed")

    # Dimension pigeonhole floor
    expected_floor = max(0, r_a + r_b - d)
    require(w["pigeonhole_floor"] == expected_floor, f"{name}: pigeonhole_floor metadata mismatch")
    pigeonhole_active = (r_a + r_b) > d
    pigeonhole_floor_holds = pq_frob_sq_scaled >= expected_floor * scale_sq
    require(pigeonhole_floor_holds, f"{name}: pigeonhole overlap floor violated")
    if pigeonhole_active:
        require(pq_frob_sq_scaled > 0, f"{name}: forged zero overlap under pigeonhole pressure")

    # Exact orthogonality flag check
    orthogonality_exact = pq_frob_sq_scaled == 0
    require(w["orthogonality_exact"] == orthogonality_exact, f"{name}: orthogonality_exact flag mismatch")
    if orthogonality_exact:
        require(mat_is_zero(pq), f"{name}: tr(PQ)=0 but PQ != 0")
        require(r_a + r_b <= d, f"{name}: orthogonal subspaces violate r_A + r_B <= d")

    # Frobenius Cauchy-Schwarz: tr(PQ)^2 <= r_A * r_B
    cauchy_schwarz_holds = (tr_pq_frac * tr_pq_frac) <= Fraction(r_a * r_b, 1)
    require(cauchy_schwarz_holds, f"{name}: Cauchy-Schwarz tr(PQ)^2 <= r_A r_B violated")

    # Independent rational verification via Fraction
    rat_p = build_rational_matrix(p_a, g_a)
    rat_q = build_rational_matrix(p_b, g_b)
    rat_pq = rat_mat_mul(rat_p, rat_q)
    rat_tr_pq = rat_mat_trace(rat_pq)
    rat_pq_frob_sq = rat_mat_frob_sq(rat_pq)
    require(rat_tr_pq == tr_pq_frac, f"{name}: rational tr(PQ) mismatch")
    require(rat_pq_frob_sq == tr_pq_frac, f"{name}: rational ||PQ||_F^2 != tr(PQ)")

    rat_id = rat_mat_identity(d)
    rat_comp = rat_mat_mul(rat_mat_sub(rat_id, rat_p), rat_mat_sub(rat_id, rat_q))
    require(
        rat_tr_pq == Fraction(r_a + r_b - d, 1) + rat_mat_frob_sq(rat_comp),
        f"{name}: rational complement identity failed",
    )

    # Verify c sweep
    c_entries = w["c_sweep"]
    require(len(c_entries) == len(C_SWEEP_VALUES), f"{name}: c_sweep length mismatch")
    out_c_sweep = []
    s_mat = mat_add(mat_scale(g_b, p_a), mat_scale(g_a, p_b))
    s_frob_sq = mat_frob_sq(s_mat)
    rat_s = rat_mat_add(rat_p, rat_q)
    rat_s_frob_sq = rat_mat_frob_sq(rat_s)

    for entry, expected_c in zip(c_entries, C_SWEEP_VALUES):
        c = entry["c"]
        require(c == expected_c, f"{name}: unexpected c value in sweep")
        lhs_scaled = (
            2 * g_a * g_b * g_b * mat_trace(p_a)
            + 2 * c * g_a * g_a * g_b * mat_trace(p_b)
            - s_frob_sq
        )
        upper_bound_scaled = (r_a + (2 * c - 1) * r_b) * scale_sq
        rhs_scaled = upper_bound_scaled - 2 * pq_frob_sq_scaled
        capacity_ceiling_scaled = (2 * d - r_a + (2 * c - 3) * r_b) * scale_sq

        require(entry["lhs_scaled"] == lhs_scaled, f"{name} c={c}: lhs_scaled mismatch")
        require(entry["rhs_scaled"] == rhs_scaled, f"{name} c={c}: rhs_scaled mismatch")
        require(
            entry["upper_bound_scaled"] == upper_bound_scaled,
            f"{name} c={c}: upper_bound_scaled mismatch",
        )
        require(
            entry["capacity_ceiling_scaled"] == capacity_ceiling_scaled,
            f"{name} c={c}: capacity_ceiling_scaled mismatch",
        )

        identity_exact = lhs_scaled == rhs_scaled
        upper_bound_holds = lhs_scaled <= upper_bound_scaled
        upper_bound_tight = lhs_scaled == upper_bound_scaled
        capacity_ceiling_holds = lhs_scaled <= capacity_ceiling_scaled
        require(identity_exact, f"{name} c={c}: interference identity failed")
        require(upper_bound_holds, f"{name} c={c}: interference exceeded upper bound")
        require(entry["upper_bound_tight"] == upper_bound_tight, f"{name} c={c}: tightness flag mismatch")
        require(upper_bound_tight == orthogonality_exact, f"{name} c={c}: tightness iff PQ=0 violated")
        require(capacity_ceiling_holds, f"{name} c={c}: capacity ceiling violated")

        # Rational cross-check
        rat_lhs = Fraction(2 * r_a + 2 * c * r_b, 1) - rat_s_frob_sq
        rat_rhs = Fraction(r_a + (2 * c - 1) * r_b, 1) - 2 * rat_tr_pq
        require(rat_lhs == rat_rhs, f"{name} c={c}: rational interference identity failed")
        require(rat_lhs == Fraction(lhs_scaled, scale_sq), f"{name} c={c}: integer/rational scale mismatch")

        out_c_sweep.append(
            {
                "c": c,
                "lhs_scaled": str(lhs_scaled),
                "rhs_scaled": str(rhs_scaled),
                "upper_bound_scaled": str(upper_bound_scaled),
                "capacity_ceiling_scaled": str(capacity_ceiling_scaled),
                "identity_exact": identity_exact,
                "upper_bound_holds": upper_bound_holds,
                "upper_bound_tight": upper_bound_tight,
                "capacity_ceiling_holds": capacity_ceiling_holds,
            }
        )

    return {
        "name": name,
        "d": d,
        "r_a": r_a,
        "r_b": r_b,
        "g_a": str(g_a),
        "g_b": str(g_b),
        "tr_pq_num": str(tr_pq_frac.numerator),
        "tr_pq_den": str(tr_pq_frac.denominator),
        "tr_pq_reduced": f"{tr_pq_frac.numerator}/{tr_pq_frac.denominator}",
        "pq_frob_sq_scaled": str(pq_frob_sq_scaled),
        "comp_frob_sq_scaled": str(comp_frob_sq_scaled),
        "pigeonhole_floor": expected_floor,
        "pigeonhole_active": pigeonhole_active,
        "orthogonality_exact": orthogonality_exact,
        "cauchy_schwarz_holds": cauchy_schwarz_holds,
        "complement_identity_holds": complement_identity_holds,
        "pigeonhole_floor_holds": pigeonhole_floor_holds,
        "c_sweep": out_c_sweep,
    }


def make_three_task_witness(spec: dict[str, Any]) -> dict[str, Any]:
    _, _, _, g1, p1, _ = build_projector_objects(spec["u1_cols"])
    _, _, _, g2, p2, _ = build_projector_objects(spec["u2_cols"])
    _, _, _, g3, p3, _ = build_projector_objects(spec["u3_cols"])
    p12 = mat_add(mat_scale(g2, p1), mat_scale(g1, p2))
    ranks = [len(spec["u1_cols"]), len(spec["u2_cols"]), len(spec["u3_cols"])]
    return {
        "name": spec["name"],
        "d": spec["d"],
        "u1_cols": copy.deepcopy(spec["u1_cols"]),
        "u2_cols": copy.deepcopy(spec["u2_cols"]),
        "u3_cols": copy.deepcopy(spec["u3_cols"]),
        "ranks": ranks,
        "rank_sum": sum(ranks),
        "g1": g1,
        "g2": g2,
        "g3": g3,
        "p1": p1,
        "p2": p2,
        "p3": p3,
        "p12": p12,
    }


def verify_three_task_witness(w: dict[str, Any]) -> dict[str, Any]:
    name = w["name"]
    d = w["d"]
    u1, _, _, g1, p1, _ = build_projector_objects(w["u1_cols"])
    u2, _, _, g2, p2, _ = build_projector_objects(w["u2_cols"])
    u3, _, _, g3, p3, _ = build_projector_objects(w["u3_cols"])
    require(len(u1) == d and len(u2) == d and len(u3) == d, f"{name}: ambient dim mismatch")
    require(g1 > 0 and g2 > 0 and g3 > 0, f"{name}: singular task subspace basis")
    require(w["g1"] == g1 and w["g2"] == g2 and w["g3"] == g3, f"{name}: Gram det mismatch")
    require(w["p1"] == p1 and w["p2"] == p2 and w["p3"] == p3, f"{name}: projector mismatch")

    ranks = [len(u1[0]), len(u2[0]), len(u3[0])]
    rank_sum = sum(ranks)
    require(w["ranks"] == ranks and w["rank_sum"] == rank_sum, f"{name}: rank metadata mismatch")

    pairwise_orthogonal = (
        mat_is_zero(mat_mul(p1, p2))
        and mat_is_zero(mat_mul(p2, p3))
        and mat_is_zero(mat_mul(p1, p3))
    )
    require(pairwise_orthogonal, f"{name}: three task subspaces are not pairwise orthogonal")

    p12 = w["p12"]
    g12 = g1 * g2
    require(p12 == mat_add(mat_scale(g2, p1), mat_scale(g1, p2)), f"{name}: P12 mismatch")
    combined_p12_symmetric = mat_is_symmetric(p12)
    combined_p12_scaled_idempotent = mat_mul(p12, p12) == mat_scale(g12, p12)
    combined_p12_orth_p3 = mat_is_zero(mat_mul(p12, p3))
    require(combined_p12_symmetric, f"{name}: P12 not symmetric")
    require(combined_p12_scaled_idempotent, f"{name}: P12 not scaled-idempotent")
    require(combined_p12_orth_p3, f"{name}: P12 not orthogonal to P3")
    require(mat_trace(p12) == (ranks[0] + ranks[1]) * g12, f"{name}: tr(P12) mismatch")

    capacity_holds = rank_sum <= d
    require(capacity_holds, f"{name}: rank_sum exceeds ambient dimension d")

    return {
        "name": name,
        "d": d,
        "ranks": ranks,
        "rank_sum": rank_sum,
        "gram_dets": [str(g1), str(g2), str(g3)],
        "pairwise_orthogonal": pairwise_orthogonal,
        "combined_p12_symmetric": combined_p12_symmetric,
        "combined_p12_scaled_idempotent": combined_p12_scaled_idempotent,
        "combined_p12_orth_p3": combined_p12_orth_p3,
        "capacity_holds": capacity_holds,
    }


def _f64_dot(a: list[float], b: list[float]) -> float:
    acc = 0.0
    for ai, bi in zip(a, b):
        acc = acc + (ai * bi)
    return acc


def _f64_norm(a: list[float]) -> float:
    return math.sqrt(_f64_dot(a, a))


def _f64_cgs(cols: list[list[float]]) -> list[list[float]]:
    d = len(cols[0])
    q_list: list[list[float]] = []
    for col in cols:
        v = [float(val) for val in col]
        dots = [_f64_dot(q, col) for q in q_list]
        for q, dot in zip(q_list, dots):
            for i in range(d):
                v[i] = v[i] - (dot * q[i])
        nrm = _f64_norm(v)
        q_list.append([val / nrm for val in v])
    return q_list


def _f64_mgs(cols: list[list[float]]) -> list[list[float]]:
    d = len(cols[0])
    q_list: list[list[float]] = []
    for col in cols:
        v = [float(val) for val in col]
        for q in q_list:
            dot = _f64_dot(q, v)
            for i in range(d):
                v[i] = v[i] - (dot * q[i])
        nrm = _f64_norm(v)
        q_list.append([val / nrm for val in v])
    return q_list


def _f64_project_perp(q_list: list[list[float]], x: list[float]) -> list[float]:
    d = len(x)
    res = [float(val) for val in x]
    # Standard projector form P_perp x = x - Q (Q^T x)
    coeffs = [_f64_dot(q, x) for q in q_list]
    for q, coeff in zip(q_list, coeffs):
        for i in range(d):
            res[i] = res[i] - (coeff * q[i])
    return res


def _f64_mat_vec(mat: list[list[int]], vec: list[float]) -> list[float]:
    out: list[float] = []
    for row in mat:
        acc = 0.0
        for a, b in zip(row, vec):
            acc = acc + (float(a) * b)
        out.append(acc)
    return out


def compute_binary64_lauchli_controls(s_exp: int = LAUCHLI_EXPONENT) -> dict[str, Any]:
    s_int = 1 << s_exp
    s_f64 = float(s_int)

    # 3x2 Lauchli normal equations in binary64 vs exact integer
    exact_det_3 = 2 * s_int * s_int + 1
    g00 = (s_f64 * s_f64) + 1.0
    g01 = s_f64 * s_f64
    det_f64_3 = (g00 * g00) - (g01 * g01)

    # Exact 3x2 drift check
    u3_cols = [[s_int, 1, 0], [s_int, 0, 1]]
    dw3 = [[1, -2, 1], [0, 1, -1], [2, 0, 1]]
    alpha3 = [2, -3]
    u3, _, _, _, _, p_perp_3 = build_projector_objects(u3_cols)
    exact_drift_3_vec = mat_vec(mat_mul(dw3, p_perp_3), mat_vec(u3, alpha3))
    exact_drift_3_sq = sum(val * val for val in exact_drift_3_vec)

    # 4x3 Lauchli CGS and MGS forgetting leak in binary64 vs exact integer
    exact_det_4 = 3 * s_int * s_int + 1
    u4_cols_int = [[s_int, 1, 0, 0], [s_int, 0, 1, 0], [s_int, 0, 0, 1]]
    dw4 = [[1, -2, 1, 0], [0, 1, -1, 2], [2, 0, 1, -1], [-1, 1, 2, 1]]
    alpha4 = [2, -3, 5]
    u4, _, _, _, _, p_perp_4 = build_projector_objects(u4_cols_int)
    x4_int = mat_vec(u4, alpha4)
    exact_drift_4_vec = mat_vec(mat_mul(dw4, p_perp_4), x4_int)
    exact_drift_4_sq = sum(val * val for val in exact_drift_4_vec)

    u4_cols_f64 = [[float(val) for val in col] for col in u4_cols_int]
    x4_f64 = [float(val) for val in x4_int]

    q_cgs = _f64_cgs(u4_cols_f64)
    cgs_q0_q1_abs = abs(_f64_dot(q_cgs[0], q_cgs[1]))
    cgs_q1_q2_abs = abs(_f64_dot(q_cgs[1], q_cgs[2]))
    cgs_proj_x = _f64_project_perp(q_cgs, x4_f64)
    cgs_proj_x_l2 = _f64_norm(cgs_proj_x)
    cgs_drift_l2 = _f64_norm(_f64_mat_vec(dw4, cgs_proj_x))

    q_mgs = _f64_mgs(u4_cols_f64)
    mgs_q1_q2_abs = abs(_f64_dot(q_mgs[1], q_mgs[2]))
    mgs_proj_x = _f64_project_perp(q_mgs, x4_f64)
    mgs_proj_x_l2 = _f64_norm(mgs_proj_x)
    mgs_drift_l2 = _f64_norm(_f64_mat_vec(dw4, mgs_proj_x))

    return {
        "s_exponent": s_exp,
        "s_value": str(s_int),
        "lauchli_3x2": {
            "exact_gram_det": str(exact_det_3),
            "binary64_g00_hex": f64_to_hex(g00),
            "binary64_g01_hex": f64_to_hex(g01),
            "binary64_det_hex": f64_to_hex(det_f64_3),
            "binary64_det_sci": f64_to_sci(det_f64_3),
            "binary64_normal_eq_collapsed": det_f64_3 == 0.0,
            "exact_task_a_drift": str(exact_drift_3_sq),
        },
        "lauchli_4x3": {
            "exact_gram_det": str(exact_det_4),
            "exact_task_a_drift": str(exact_drift_4_sq),
            "cgs_q0_dot_q1_abs_sci": f64_to_sci(cgs_q0_q1_abs),
            "cgs_q0_dot_q1_abs_hex": f64_to_hex(cgs_q0_q1_abs),
            "cgs_q1_dot_q2_abs_sci": f64_to_sci(cgs_q1_q2_abs),
            "cgs_q1_dot_q2_abs_hex": f64_to_hex(cgs_q1_q2_abs),
            "cgs_proj_x_l2_sci": f64_to_sci(cgs_proj_x_l2),
            "cgs_proj_x_l2_hex": f64_to_hex(cgs_proj_x_l2),
            "cgs_task_a_drift_l2_sci": f64_to_sci(cgs_drift_l2),
            "cgs_task_a_drift_l2_hex": f64_to_hex(cgs_drift_l2),
            "mgs_q1_dot_q2_abs_sci": f64_to_sci(mgs_q1_q2_abs),
            "mgs_q1_dot_q2_abs_hex": f64_to_hex(mgs_q1_q2_abs),
            "mgs_proj_x_l2_sci": f64_to_sci(mgs_proj_x_l2),
            "mgs_proj_x_l2_hex": f64_to_hex(mgs_proj_x_l2),
            "mgs_task_a_drift_l2_sci": f64_to_sci(mgs_drift_l2),
            "mgs_task_a_drift_l2_hex": f64_to_hex(mgs_drift_l2),
            "cgs_orthogonality_lost": cgs_q1_q2_abs > 0.49,
            "cgs_forgetting_leaked": cgs_drift_l2 > 8.0,
            "mgs_forgetting_leaked": mgs_drift_l2 > 6.0,
        },
    }


def verify_binary64_lauchli_controls(ctrl: dict[str, Any]) -> None:
    require(ctrl["s_exponent"] == LAUCHLI_EXPONENT, "Lauchli exponent must equal 27")
    s_int = 1 << LAUCHLI_EXPONENT
    require(ctrl["s_value"] == str(s_int), "Lauchli s_value mismatch")

    c3 = ctrl["lauchli_3x2"]
    require(c3["exact_gram_det"] == str(2 * s_int * s_int + 1), "3x2 exact det mismatch")
    require(c3["binary64_det_hex"] == "0x0000000000000000", "3x2 binary64 det did not collapse to 0")
    require(c3["binary64_normal_eq_collapsed"] is True, "3x2 normal_eq_collapsed flag false")
    require(c3["exact_task_a_drift"] == "0", "3x2 exact Task-A drift must be 0")

    c4 = ctrl["lauchli_4x3"]
    require(c4["exact_gram_det"] == str(3 * s_int * s_int + 1), "4x3 exact det mismatch")
    require(c4["exact_task_a_drift"] == "0", "4x3 exact Task-A drift must be 0")
    require(float(c4["cgs_q1_dot_q2_abs_sci"]) > 0.49, "4x3 CGS orthogonality collapse not observed")
    require(float(c4["cgs_task_a_drift_l2_sci"]) > 8.0, "4x3 CGS forgetting leak not observed")
    require(float(c4["mgs_task_a_drift_l2_sci"]) > 6.0, "4x3 MGS forgetting leak not observed")
    require(c4["cgs_orthogonality_lost"] is True, "4x3 cgs_orthogonality_lost flag false")
    require(c4["cgs_forgetting_leaked"] is True, "4x3 cgs_forgetting_leaked flag false")
    require(c4["mgs_forgetting_leaked"] is True, "4x3 mgs_forgetting_leaked flag false")


def generate_certificate() -> dict[str, Any]:
    proj_results = [
        verify_projection_witness(make_projection_witness(spec))
        for spec in canonical_projection_specs()
    ]
    interf_results = [
        verify_interference_witness(make_interference_witness(spec))
        for spec in canonical_interference_specs()
    ]
    three_task_result = verify_three_task_witness(
        make_three_task_witness(canonical_three_task_spec())
    )
    lauchli_controls = compute_binary64_lauchli_controls(LAUCHLI_EXPONENT)
    verify_binary64_lauchli_controls(lauchli_controls)

    cert = {
        "schema_version": SCHEMA_VERSION,
        "study": STUDY_NAME,
        "lean_certificate": {
            "module": LEAN_MODULE,
            "toolchain": LEAN_TOOLCHAIN,
            "theorem_count": LEAN_THEOREM_COUNT,
            "axiom_count": LEAN_AXIOM_COUNT,
        },
        "projection_cases": proj_results,
        "interference_cases": interf_results,
        "three_task_capacity": three_task_result,
        "binary64_lauchli_controls": lauchli_controls,
        "summary": {
            "projection_case_count": len(proj_results),
            "interference_case_count": len(interf_results),
            "c_sweep_values": list(C_SWEEP_VALUES),
            "three_task_verified": True,
            "binary64_leak_reproduced": True,
            "all_exact_checks_pass": True,
        },
    }
    verify_certificate_object(cert, cert)
    return cert


def serialize_certificate(cert: dict[str, Any]) -> str:
    return json.dumps(cert, indent=2) + "\n"


def _strict_tree_equal(actual: Any, expected: Any, path: str = "root") -> None:
    if type(actual) is not type(expected):
        raise VerificationError(
            f"{path}: type mismatch ({type(actual).__name__} != {type(expected).__name__})"
        )
    if isinstance(expected, dict):
        if set(actual.keys()) != set(expected.keys()):
            missing = sorted(set(expected.keys()) - set(actual.keys()))
            extra = sorted(set(actual.keys()) - set(expected.keys()))
            raise VerificationError(f"{path}: key mismatch (missing={missing}, extra={extra})")
        if list(actual.keys()) != list(expected.keys()):
            raise VerificationError(f"{path}: key ordering mismatch")
        for key in expected:
            _strict_tree_equal(actual[key], expected[key], f"{path}.{key}")
    elif isinstance(expected, list):
        if len(actual) != len(expected):
            raise VerificationError(f"{path}: list length mismatch ({len(actual)} != {len(expected)})")
        for idx, (a_item, e_item) in enumerate(zip(actual, expected)):
            _strict_tree_equal(a_item, e_item, f"{path}[{idx}]")
    else:
        if actual != expected:
            raise VerificationError(f"{path}: value mismatch ({actual!r} != {expected!r})")


def verify_certificate_object(cert: Any, expected: dict[str, Any]) -> None:
    require(isinstance(cert, dict), "certificate root must be a JSON object")
    _strict_tree_equal(cert, expected, "certificate")
    require(cert["schema_version"] == SCHEMA_VERSION, "invalid schema_version")
    require(cert["lean_certificate"]["axiom_count"] == 0, "nonzero Lean axiom count")
    require(cert["lean_certificate"]["theorem_count"] == LEAN_THEOREM_COUNT, "wrong theorem count")
    require(cert["summary"]["all_exact_checks_pass"] is True, "summary.all_exact_checks_pass is false")


def run_mutation_suite() -> tuple[int, int]:
    """Run 80 adversarial mutants across algebraic, pigeonhole, control, and schema classes."""
    proj_specs = {spec["name"]: spec for spec in canonical_projection_specs()}
    interf_specs = {spec["name"]: spec for spec in canonical_interference_specs()}
    three_spec = canonical_three_task_spec()
    golden_cert = generate_certificate()

    mutants: list[tuple[str, Any]] = []

    def add_proj_mutant(label: str, case_name: str, mutator: Any) -> None:
        def _run() -> None:
            w = make_projection_witness(proj_specs[case_name])
            mutator(w)
            verify_projection_witness(w)
        mutants.append((label, _run))

    def add_interf_mutant(label: str, case_name: str, mutator: Any) -> None:
        def _run() -> None:
            w = make_interference_witness(interf_specs[case_name])
            mutator(w)
            verify_interference_witness(w)
        mutants.append((label, _run))

    def add_three_mutant(label: str, mutator: Any) -> None:
        def _run() -> None:
            w = make_three_task_witness(three_spec)
            mutator(w)
            verify_three_task_witness(w)
        mutants.append((label, _run))

    def add_ctrl_mutant(label: str, mutator: Any) -> None:
        def _run() -> None:
            ctrl = compute_binary64_lauchli_controls(LAUCHLI_EXPONENT)
            mutator(ctrl)
            verify_binary64_lauchli_controls(ctrl)
        mutants.append((label, _run))

    def add_cert_mutant(label: str, mutator: Any) -> None:
        def _run() -> None:
            cert = copy.deepcopy(golden_cert)
            mutator(cert)
            verify_certificate_object(cert, golden_cert)
        mutants.append((label, _run))

    # --- Class 1: Projection witness algebra & forgetting mutants (28) ---
    add_proj_mutant("proj_01_d2_corrupt_gram", "d2_r1_oblique", lambda w: w["g"][0].__setitem__(0, w["g"][0][0] + 1))
    add_proj_mutant("proj_02_d3r2_break_gram_sym", "d3_r2_gram_adjugate", lambda w: w["g"][0].__setitem__(1, w["g"][0][1] + 1))
    add_proj_mutant("proj_03_d3r2_wrong_det", "d3_r2_gram_adjugate", lambda w: w.__setitem__("det_g", w["det_g"] + 1))
    add_proj_mutant("proj_04_d3r2_zero_det", "d3_r2_gram_adjugate", lambda w: w.__setitem__("det_g", 0))
    add_proj_mutant("proj_05_d3r2_neg_det", "d3_r2_gram_adjugate", lambda w: w.__setitem__("det_g", -w["det_g"]))
    add_proj_mutant("proj_06_d3r2_wrong_adjugate", "d3_r2_gram_adjugate", lambda w: w["adj_g"][0].__setitem__(0, w["adj_g"][0][0] + 1))
    add_proj_mutant("proj_07_d3r2_break_pu_sym", "d3_r2_gram_adjugate", lambda w: w["p_u"][0].__setitem__(1, w["p_u"][0][1] + 1))
    add_proj_mutant("proj_08_d3r2_break_pperp_sym", "d3_r2_gram_adjugate", lambda w: w["p_perp"][1].__setitem__(2, w["p_perp"][1][2] + 1))
    add_proj_mutant("proj_09_d3r2_scale_pu_idemp", "d3_r2_gram_adjugate", lambda w: w.__setitem__("p_u", mat_scale(2, w["p_u"])))
    add_proj_mutant("proj_10_d3r2_scale_pperp_idemp", "d3_r2_gram_adjugate", lambda w: w.__setitem__("p_perp", mat_scale(2, w["p_perp"])))
    def _swap_pu_pperp(w: dict[str, Any]) -> None:
        w["p_u"], w["p_perp"] = w["p_perp"], w["p_u"]

    add_proj_mutant("proj_11_d3r2_swap_pu_pperp", "d3_r2_gram_adjugate", _swap_pu_pperp)
    add_proj_mutant(
        "proj_12_d3r2_corrupt_partition_of_id",
        "d3_r2_gram_adjugate",
        lambda w: w.__setitem__("p_perp", mat_add(w["p_perp"], mat_identity(3, 1))),
    )
    add_proj_mutant(
        "proj_13_d3r2_nonorth_cross_product",
        "d3_r2_gram_adjugate",
        lambda w: w.__setitem__("p_perp", mat_add(w["p_perp"], w["p_u"])),
    )
    add_proj_mutant(
        "proj_14_d3r2_unprojected_step1_drift",
        "d3_r2_gram_adjugate",
        lambda w: w.__setitem__("test_step1_proj", mat_identity(3, w["det_g"])),
    )
    add_proj_mutant(
        "proj_15_d3r2_unprojected_step2_drift",
        "d3_r2_gram_adjugate",
        lambda w: w.__setitem__("test_step2_proj", mat_identity(3, w["det_g"])),
    )
    add_proj_mutant(
        "proj_16_d3r2_partial_leak_step1",
        "d3_r2_gram_adjugate",
        lambda w: w.__setitem__("test_step1_proj", mat_add(w["p_perp"], w["p_u"])),
    )
    add_proj_mutant("proj_17_d3r2_wrong_trace_rank", "d3_r2_gram_adjugate", lambda w: w.__setitem__("r", w["r"] + 1))
    add_proj_mutant("proj_18_d3r2_nonzero_frob_cross", "d3_r2_gram_adjugate", lambda w: w.__setitem__("frobenius_cross_inner", 1))
    add_proj_mutant("proj_19_d3r2_wrong_pythagorean", "d3_r2_gram_adjugate", lambda w: w.__setitem__("frobenius_pu_sq", w["frobenius_pu_sq"] + 1))
    add_proj_mutant("proj_20_d3r2_corrupt_cross_normal", "d3_r2_gram_adjugate", lambda w: w["duality_normal"].__setitem__(0, w["duality_normal"][0] + 1))
    add_proj_mutant("proj_21_d2_corrupt_normal", "d2_r1_oblique", lambda w: w["duality_normal"].__setitem__(1, w["duality_normal"][1] + 1))
    add_proj_mutant("proj_22_lauchli3_wrong_det", "d3_r2_lauchli_2p27", lambda w: w.__setitem__("det_g", w["det_g"] - 1))
    add_proj_mutant("proj_23_lauchli3_corrupt_normal", "d3_r2_lauchli_2p27", lambda w: w["duality_normal"].__setitem__(0, 0))
    add_proj_mutant("proj_24_lauchli4_wrong_det", "d4_r3_lauchli_2p27", lambda w: w.__setitem__("det_g", w["det_g"] - 1))
    add_proj_mutant("proj_25_lauchli4_corrupt_normal", "d4_r3_lauchli_2p27", lambda w: w["duality_normal"].__setitem__(0, 2))
    add_proj_mutant("proj_26_lauchli4_corrupt_pperp", "d4_r3_lauchli_2p27", lambda w: w["p_perp"][0].__setitem__(0, w["p_perp"][0][0] + 1))
    add_proj_mutant("proj_27_d5r2_corrupt_pu_diag", "d5_r2_nonorth_general", lambda w: w["p_u"][4].__setitem__(4, w["p_u"][4][4] - 1))
    add_proj_mutant(
        "proj_28_d5r2_rank_deficient_u",
        "d5_r2_nonorth_general",
        lambda w: w["u_cols"].__setitem__(1, [2 * x for x in w["u_cols"][0]]),
    )

    # --- Class 2: Two-subspace interference & pigeonhole mutants (24) ---
    add_interf_mutant("interf_29_orth_corrupt_pb", "d4_orth_r2_r2", lambda w: w["p_b"][0].__setitem__(0, w["p_b"][0][0] + 1))
    add_interf_mutant("interf_30_orth_wrong_tr_pq", "d4_orth_r2_r2", lambda w: w.__setitem__("tr_pq_num", 1))
    add_interf_mutant("interf_31_partial_forged_zero_overlap", "d3_partial_r1_r1", lambda w: w.__setitem__("tr_pq_num", 0))
    add_interf_mutant("interf_32_partial_wrong_rhs_c_neg2", "d3_partial_r1_r1", lambda w: w["c_sweep"][0].__setitem__("rhs_scaled", w["c_sweep"][0]["rhs_scaled"] + 1))
    add_interf_mutant("interf_33_partial_wrong_lhs_c_0", "d3_partial_r1_r1", lambda w: w["c_sweep"][1].__setitem__("lhs_scaled", w["c_sweep"][1]["lhs_scaled"] + 1))
    add_interf_mutant("interf_34_partial_wrong_rhs_c_1", "d3_partial_r1_r1", lambda w: w["c_sweep"][2].__setitem__("rhs_scaled", w["c_sweep"][2]["rhs_scaled"] - 1))
    add_interf_mutant("interf_35_partial_wrong_lhs_c_3", "d3_partial_r1_r1", lambda w: w["c_sweep"][3].__setitem__("lhs_scaled", w["c_sweep"][3]["lhs_scaled"] + 2))
    add_interf_mutant(
        "interf_36_partial_exceed_upper_bound",
        "d3_partial_r1_r1",
        lambda w: w["c_sweep"][2].__setitem__("lhs_scaled", w["c_sweep"][2]["upper_bound_scaled"] + 1),
    )
    add_interf_mutant(
        "interf_37_partial_claim_tight",
        "d3_partial_r1_r1",
        lambda w: w["c_sweep"][2].__setitem__("upper_bound_tight", True),
    )
    add_interf_mutant(
        "interf_38_oblique_corrupt_comp_slack",
        "d4_oblique_r2_r2_nonorth",
        lambda w: w.__setitem__("comp_frob_sq_scaled", w["comp_frob_sq_scaled"] + 1),
    )
    add_interf_mutant(
        "interf_39_oblique_corrupt_pq_frob",
        "d4_oblique_r2_r2_nonorth",
        lambda w: w.__setitem__("pq_frob_sq_scaled", w["pq_frob_sq_scaled"] - 1),
    )
    add_interf_mutant("interf_40_oblique_wrong_ga", "d4_oblique_r2_r2_nonorth", lambda w: w.__setitem__("g_a", w["g_a"] + 1))
    add_interf_mutant("interf_41_pigeon3_forged_zero_overlap", "d3_pigeonhole_r2_r2", lambda w: w.__setitem__("pq_frob_sq_scaled", 0))
    add_interf_mutant(
        "interf_42_pigeon3_subfloor_overlap",
        "d3_pigeonhole_r2_r2",
        lambda w: (w.__setitem__("tr_pq_num", 1), w.__setitem__("tr_pq_den", 2)),
    )
    add_interf_mutant(
        "interf_43_pigeon3_exceed_cap_ceiling",
        "d3_pigeonhole_r2_r2",
        lambda w: w["c_sweep"][2].__setitem__("capacity_ceiling_scaled", w["c_sweep"][2]["capacity_ceiling_scaled"] + 1),
    )
    add_interf_mutant("interf_44_pigeon3_claim_orth", "d3_pigeonhole_r2_r2", lambda w: w.__setitem__("orthogonality_exact", True))
    add_interf_mutant("interf_45_pigeon432_subfloor", "d4_pigeonhole_r3_r2", lambda w: w.__setitem__("tr_pq_num", 0))
    add_interf_mutant("interf_46_pigeon432_wrong_floor", "d4_pigeonhole_r3_r2", lambda w: w.__setitem__("pigeonhole_floor", 0))
    add_interf_mutant(
        "interf_47_pigeon433_subfloor",
        "d4_pigeonhole_r3_r3",
        lambda w: (w.__setitem__("tr_pq_num", 1), w.__setitem__("tr_pq_den", 1)),
    )
    add_interf_mutant("interf_48_pigeon433_wrong_floor", "d4_pigeonhole_r3_r3", lambda w: w.__setitem__("pigeonhole_floor", 1))
    add_interf_mutant(
        "interf_49_pigeon534_subfloor",
        "d5_pigeonhole_r3_r4",
        lambda w: (w.__setitem__("tr_pq_num", 1), w.__setitem__("tr_pq_den", 1)),
    )
    add_interf_mutant("interf_50_pigeon534_violate_cs", "d5_pigeonhole_r3_r4", lambda w: w.__setitem__("tr_pq_num", 999))
    add_interf_mutant("interf_51_pigeon534_neg_comp_slack", "d5_pigeonhole_r3_r4", lambda w: w.__setitem__("comp_frob_sq_scaled", -1))
    add_interf_mutant(
        "interf_52_pigeon534_singular_ub",
        "d5_pigeonhole_r3_r4",
        lambda w: w["u_b_cols"].__setitem__(3, [a + b for a, b in zip(w["u_b_cols"][0], w["u_b_cols"][1])]),
    )

    # --- Class 3: Three-task capacity mutants (8) ---
    add_three_mutant("three_53_break_p1_p2_orth", lambda w: w["u2_cols"].__setitem__(0, [1, 1, 1, 1, 0]))
    add_three_mutant("three_54_break_p2_p3_orth", lambda w: w["u3_cols"].__setitem__(0, [1, 1, -1, -1, 2]))
    add_three_mutant("three_55_break_p1_p3_orth", lambda w: w["u3_cols"].__setitem__(1, [1, 1, 1, 1, 6]))
    add_three_mutant("three_56_exceed_dim_cap", lambda w: w["u3_cols"].append([0, 0, 0, 0, 1]))
    add_three_mutant("three_57_corrupt_p12_idemp", lambda w: w["p12"][0].__setitem__(0, w["p12"][0][0] + 1))
    add_three_mutant("three_58_corrupt_p12_sym", lambda w: w["p12"][0].__setitem__(1, w["p12"][0][1] + 1))
    add_three_mutant("three_59_wrong_rank_sum", lambda w: w.__setitem__("rank_sum", 4))
    add_three_mutant("three_60_singular_u1", lambda w: w["u1_cols"].__setitem__(1, [2 * x for x in w["u1_cols"][0]]))

    # --- Class 4: binary64 Lauchli leak control mutants (8) ---
    add_ctrl_mutant("ctrl_61_wrong_s_exp", lambda c: c.__setitem__("s_exponent", 10))
    add_ctrl_mutant("ctrl_62_3x2_forged_nonzero_f64_det", lambda c: c["lauchli_3x2"].__setitem__("binary64_det_hex", "0x3ff0000000000000"))
    add_ctrl_mutant("ctrl_63_3x2_wrong_exact_det", lambda c: c["lauchli_3x2"].__setitem__("exact_gram_det", str(2 * LAUCHLI_S * LAUCHLI_S)))
    add_ctrl_mutant("ctrl_64_4x3_forged_zero_cgs_drift", lambda c: c["lauchli_4x3"].__setitem__("cgs_task_a_drift_l2_sci", "0.000000000000e+00"))
    add_ctrl_mutant("ctrl_65_4x3_forged_zero_mgs_drift", lambda c: c["lauchli_4x3"].__setitem__("mgs_task_a_drift_l2_sci", "0.000000000000e+00"))
    add_ctrl_mutant("ctrl_66_4x3_forged_orth_cgs", lambda c: c["lauchli_4x3"].__setitem__("cgs_q1_dot_q2_abs_sci", "0.000000000000e+00"))
    add_ctrl_mutant("ctrl_67_4x3_forged_nonzero_exact_drift", lambda c: c["lauchli_4x3"].__setitem__("exact_task_a_drift", "1"))
    add_ctrl_mutant("ctrl_68_4x3_flip_mgs_flag", lambda c: c["lauchli_4x3"].__setitem__("mgs_forgetting_leaked", False))

    # --- Class 5: Certificate JSON schema, type & trap mutants (12) ---
    add_cert_mutant("cert_69_wrong_schema_version", lambda c: c.__setitem__("schema_version", "wrong/v0"))
    add_cert_mutant("cert_70_missing_top_key", lambda c: c.pop("binary64_lauchli_controls"))
    add_cert_mutant("cert_71_extra_top_key", lambda c: c.__setitem__("unexpected_trap", True))
    add_cert_mutant("cert_72_lean_nonzero_axioms", lambda c: c["lean_certificate"].__setitem__("axiom_count", 1))
    add_cert_mutant("cert_73_lean_wrong_theorem_count", lambda c: c["lean_certificate"].__setitem__("theorem_count", LEAN_THEOREM_COUNT - 1))
    add_cert_mutant("cert_74_bool_as_int_trap", lambda c: c["projection_cases"][0].__setitem__("pythagorean_exact", 1))
    add_cert_mutant("cert_75_int_as_str_trap", lambda c: c["projection_cases"][0].__setitem__("d", "2"))
    add_cert_mutant(
        "cert_76_lauchli4_det_lsb_tamper",
        lambda c: c["projection_cases"][4].__setitem__(
            "gram_det", str(int(c["projection_cases"][4]["gram_det"]) - 1)
        ),
    )
    def _flip_hex_lsb(c: dict[str, Any]) -> None:
        cur = c["binary64_lauchli_controls"]["lauchli_4x3"]["cgs_task_a_drift_l2_hex"]
        c["binary64_lauchli_controls"]["lauchli_4x3"]["cgs_task_a_drift_l2_hex"] = (
            f"0x{(int(cur, 16) ^ 1):016x}"
        )

    add_cert_mutant("cert_77_hex_bit_flip", _flip_hex_lsb)
    add_cert_mutant("cert_78_drop_projection_case", lambda c: c["projection_cases"].pop())
    add_cert_mutant("cert_79_drop_c_sweep_point", lambda c: c["interference_cases"][0]["c_sweep"].pop())
    add_cert_mutant("cert_80_summary_flag_false", lambda c: c["summary"].__setitem__("all_exact_checks_pass", False))

    rejected = 0
    false_accepts: list[str] = []
    for label, fn in mutants:
        try:
            fn()
        except VerificationError:
            rejected += 1
        else:
            false_accepts.append(label)

    if false_accepts:
        raise VerificationError(f"mutants falsely accepted ({len(false_accepts)}): {false_accepts}")
    return rejected, len(mutants)


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Exact verifier for the orthogonal subspace forgetting cut study."
    )
    parser.add_argument(
        "--write",
        nargs="?",
        const=str(DEFAULT_CERT_PATH),
        default=None,
        help="Write canonical certificate.json to the given path (default: ../certificate.json).",
    )
    parser.add_argument(
        "--check",
        type=str,
        default=None,
        help="Verify an existing certificate.json file semantically and byte-for-byte.",
    )
    parser.add_argument(
        "--emit-json",
        action="store_true",
        help="Emit canonical certificate JSON to stdout without writing any file.",
    )
    parser.add_argument(
        "--mutate",
        action="store_true",
        help="Run the 80-mutant adversarial rejection suite.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    cert = generate_certificate()
    canonical_text = serialize_certificate(cert)

    if args.write is not None:
        out_path = Path(args.write)
        out_path.write_text(canonical_text, encoding="utf-8")

    check_path: Path | None = None
    if args.check is not None:
        check_path = Path(args.check)
    elif args.write is None and not args.emit_json and DEFAULT_CERT_PATH.is_file():
        check_path = DEFAULT_CERT_PATH

    if check_path is not None:
        raw_text = check_path.read_text(encoding="utf-8")
        loaded = json.loads(raw_text)
        verify_certificate_object(loaded, cert)
        require(
            raw_text == canonical_text,
            f"byte-for-byte mismatch against {check_path}",
        )

    if args.mutate:
        rejected, total = run_mutation_suite()
        require(rejected == total and total >= 72, f"mutation suite incomplete: {rejected}/{total}")
        print(f"MUTATION_SUITE_PASS={rejected}/{total} false_accepts=0")

    if args.emit_json:
        sys.stdout.write(canonical_text)
        return 0

    ctrl4 = cert["binary64_lauchli_controls"]["lauchli_4x3"]
    print(
        "EXACT_VERIFIER_PASS=1 "
        f"projections={cert['summary']['projection_case_count']} "
        f"interferences={cert['summary']['interference_case_count']} "
        f"three_task=1 "
        f"lauchli4_cgs_drift={ctrl4['cgs_task_a_drift_l2_sci']} "
        f"lauchli4_mgs_drift={ctrl4['mgs_task_a_drift_l2_sci']} "
        f"exact_drift={ctrl4['exact_task_a_drift']}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
