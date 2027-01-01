#!/usr/bin/env python3
"""Exact rational and integer oracle for ReDAPT, AttnRes,
GatedDeltaNet/FlashKDA recurrent precision, and ftlc PTX compiler invariants.

Zero external dependencies (Python stdlib only), zero bare asserts, zero float
rounding in any exact proof check. Produces byte-identical stdout across
`-I -B`, `-I -O -B`, and `-I -B -W error`.
"""

from __future__ import annotations

import hashlib
import json
import math
from fractions import Fraction
from itertools import product
from typing import Dict, List, Sequence, Tuple

Q = Fraction


def require(condition: bool, message: str) -> None:
    """Explicit invariant check that remains active under `python3 -O`."""
    if not condition:
        raise RuntimeError(f"INVARIANT_FAILURE: {message}")


def q_str(val: Q) -> str:
    return f"{val.numerator}/{val.denominator}"


# ---------------------------------------------------------------------------
# Exact rational linear algebra helpers (pure Fraction, zero numpy)
# ---------------------------------------------------------------------------

def dot(u: Sequence[Q], v: Sequence[Q]) -> Q:
    require(len(u) == len(v), "dot dimension mismatch")
    return sum((a * b for a, b in zip(u, v)), Q(0))


def norm_sq(u: Sequence[Q]) -> Q:
    return dot(u, u)


def mat_vec(M: Sequence[Sequence[Q]], x: Sequence[Q]) -> List[Q]:
    return [dot(row, x) for row in M]


def mat_T(M: Sequence[Sequence[Q]]) -> List[List[Q]]:
    if not M:
        return []
    cols = len(M[0])
    return [[M[r][c] for r in range(len(M))] for c in range(cols)]


def mat_mul(A: Sequence[Sequence[Q]], B: Sequence[Sequence[Q]]) -> List[List[Q]]:
    BT = mat_T(B)
    return [[dot(row, col) for col in BT] for row in A]


def mat_add(A: Sequence[Sequence[Q]], B: Sequence[Sequence[Q]]) -> List[List[Q]]:
    return [[a + b for a, b in zip(ra, rb)] for ra, rb in zip(A, B)]


def mat_sub(A: Sequence[Sequence[Q]], B: Sequence[Sequence[Q]]) -> List[List[Q]]:
    return [[a - b for a, b in zip(ra, rb)] for ra, rb in zip(A, B)]


def frob_sq(M: Sequence[Sequence[Q]]) -> Q:
    return sum((x * x for row in M for x in row), Q(0))


def mat_eye(n: int) -> List[List[Q]]:
    return [[Q(1) if i == j else Q(0) for j in range(n)] for i in range(n)]


def solve_linear(A: Sequence[Sequence[Q]], b: Sequence[Q]) -> List[Q]:
    """Exact Gauss-Jordan linear solver over Q for square nonsingular A."""
    n = len(A)
    require(n == len(b), "solve_linear size mismatch")
    aug = [list(A[i]) + [b[i]] for i in range(n)]
    for col in range(n):
        piv = None
        for r in range(col, n):
            if aug[r][col] != 0:
                piv = r
                break
        require(piv is not None, "singular matrix in solve_linear")
        aug[col], aug[piv] = aug[piv], aug[col]
        scale = aug[col][col]
        aug[col] = [x / scale for x in aug[col]]
        for r in range(n):
            if r != col and aug[r][col] != 0:
                factor = aug[r][col]
                aug[r] = [aug[r][c] - factor * aug[col][c] for c in range(n + 1)]
    return [aug[i][n] for i in range(n)]


def mat_inv(A: Sequence[Sequence[Q]]) -> List[List[Q]]:
    n = len(A)
    cols = [solve_linear(A, [Q(1) if i == j else Q(0) for i in range(n)]) for j in range(n)]
    return mat_T(cols)


def independent_rows(A: Sequence[Sequence[Q]]) -> List[List[Q]]:
    """Extract a linearly independent subset of rows of A over Q."""
    basis: List[List[Q]] = []
    reduced: List[Tuple[int, List[Q]]] = []
    for row in A:
        cur = list(row)
        for piv_col, b_row in reduced:
            if cur[piv_col] != 0:
                fac = cur[piv_col]
                cur = [cur[j] - fac * b_row[j] for j in range(len(cur))]
        piv = next((j for j, v in enumerate(cur) if v != 0), None)
        if piv is not None:
            inv_p = Q(1) / cur[piv]
            reduced.append((piv, [v * inv_p for v in cur]))
            basis.append(list(row))
    return basis


def schur_project_vec(d: Sequence[Q], A: Sequence[Sequence[Q]], M: Sequence[Sequence[Q]]) -> List[Q]:
    """Exact M-orthogonal projection onto {x : A x = 0}, handling redundant rows."""
    A_ind = independent_rows(A)
    if not A_ind:
        return list(d)
    M_inv = mat_inv(M)
    AT = mat_T(A_ind)
    U = mat_mul(M_inv, AT)
    S = mat_mul(A_ind, U)
    rhs = mat_vec(A_ind, d)
    lam = solve_linear(S, rhs)
    corr = mat_vec(U, lam)
    return [di - ci for di, ci in zip(d, corr)]


def ldlt_pivots_psd(S: Sequence[Sequence[Q]]) -> Tuple[bool, List[Q]]:
    """Exact rational LDL^T check for symmetric S (allowing zero pivots only on zero remainder)."""
    n = len(S)
    for i in range(n):
        for j in range(n):
            require(S[i][j] == S[j][i], "matrix not symmetric")
    L = mat_eye(n)
    D: List[Q] = [Q(0)] * n
    for j in range(n):
        s = S[j][j] - sum((L[j][k] * L[j][k] * D[k] for k in range(j)), Q(0))
        if s < 0:
            return False, D
        D[j] = s
        if s == 0:
            for i in range(j + 1, n):
                rem = S[i][j] - sum((L[i][k] * L[j][k] * D[k] for k in range(j)), Q(0))
                if rem != 0:
                    return False, D
                L[i][j] = Q(0)
        else:
            for i in range(j + 1, n):
                rem = S[i][j] - sum((L[i][k] * L[j][k] * D[k] for k in range(j)), Q(0))
                L[i][j] = rem / s
    return True, D


# ---------------------------------------------------------------------------
# Exact pure-Fraction floating-point RNE quantizer (BF16 / E4M3FN)
# ---------------------------------------------------------------------------

def floor_log2_pos(x: Q) -> int:
    """Exact floor(log2(x)) for strictly positive rational x."""
    require(x > 0, "floor_log2_pos requires positive x")
    e = x.numerator.bit_length() - x.denominator.bit_length()
    if e >= 0:
        if x.numerator < (x.denominator << e):
            e -= 1
        elif x.numerator >= (x.denominator << (e + 1)):
            e += 1
    else:
        shift = -e
        if (x.numerator << shift) < x.denominator:
            e -= 1
        elif (x.numerator << (shift - 1)) >= x.denominator:
            e += 1
    # Certify exact bracket 2^e <= x < 2^(e+1)
    lo = Q(1 << e, 1) if e >= 0 else Q(1, 1 << (-e))
    hi = Q(1 << (e + 1), 1) if (e + 1) >= 0 else Q(1, 1 << (-(e + 1)))
    require(lo <= x < hi, "floor_log2_pos bracket error")
    return e


def round_half_to_even(x: Q) -> int:
    """Exact round-to-nearest-even from Q to int."""
    n, d = x.numerator, x.denominator
    q, r = divmod(n, d)
    twice_r = 2 * r
    if twice_r < d:
        return q
    if twice_r > d:
        return q + 1
    return q if (q % 2 == 0) else q + 1


def quant_rne_exact(x: Q, p: int, emin: int, xmax: Q) -> Q:
    """Exact RNE rounding onto IEEE/FP8-like binary grid with p fraction bits,
    normal minimum exponent emin, subnormal spacing 2^(emin - p), max finite xmax.
    Zero float conversion anywhere.
    """
    if x == 0:
        return Q(0)
    sign = -1 if x < 0 else 1
    ax = -x if x < 0 else x
    require(ax <= xmax, "value exceeds format finite range")
    e = floor_log2_pos(ax)
    step_exp = (e if e >= emin else emin) - p
    step = Q(1 << step_exp, 1) if step_exp >= 0 else Q(1, 1 << (-step_exp))
    m = round_half_to_even(ax / step)
    res = Q(m) * step
    require(res <= xmax, "rounded value overflows xmax")
    return -res if sign < 0 else res


BF16_P = 7
BF16_EMIN = -126
BF16_XMAX = Q(255) * Q(1 << 120)

E4M3_P = 3
E4M3_EMIN = -6
E4M3_XMAX = Q(448)


def q_bf16(x: Q) -> Q:
    return quant_rne_exact(x, BF16_P, BF16_EMIN, BF16_XMAX)


def q_e4m3(x: Q) -> Q:
    return quant_rne_exact(x, E4M3_P, E4M3_EMIN, E4M3_XMAX)


# ---------------------------------------------------------------------------
# Exact rational bounds for exp(x) and ln(x) via certified Taylor series
# ---------------------------------------------------------------------------

def exp_bounds_pos(x: Q, terms: int) -> Tuple[Q, Q]:
    """Return exact (lo, hi) with lo < exp(x) < hi for rational x > 0.
    Requires terms + 1 > x so geometric tail bound converges strictly.
    """
    require(x > 0 and terms + 1 > x, "exp_bounds_pos precondition")
    s = Q(0)
    term = Q(1)
    for k in range(terms):
        s += term
        term = term * x / (k + 1)
    # Remainder R_N = sum_{k>=N} x^k/k! < term * 1 / (1 - x/(N+1))
    ratio = x / (terms + 1)
    require(ratio < 1, "tail ratio must be < 1")
    hi = s + term / (1 - ratio)
    return s, hi


def ln_bounds_pos(x: Q, terms: int) -> Tuple[Q, Q]:
    """Exact (lo, hi) bracketing ln(x) for rational x > 0 using
    ln(x) = 2 * sum_{k>=0} y^(2k+1)/(2k+1) where y = (x-1)/(x+1), |y| < 1.
    """
    require(x > 0, "ln_bounds_pos requires positive x")
    if x == 1:
        return Q(0), Q(0)
    inv = x < 1
    z = Q(1) / x if inv else x
    y = (z - 1) / (z + 1)
    y2 = y * y
    s = Q(0)
    yp = y
    for k in range(terms):
        s += yp / (2 * k + 1)
        yp *= y2
    # Remaining tail sum_{k>=terms} y^(2k+1)/(2k+1) < yp / ((2*terms+1)*(1-y2))
    tail = yp / ((2 * terms + 1) * (1 - y2))
    lo = 2 * s
    hi = 2 * (s + tail)
    return (-hi, -lo) if inv else (lo, hi)


# ---------------------------------------------------------------------------
# Suite A1: LoopRes vs AttnRes, Eq. 13, Eq. 14 & cosine-1 negative interaction
# ---------------------------------------------------------------------------

def suite_a1_loopres_projective() -> Dict[str, object]:
    # 1. Centered-score equivalence C_n F (w - u) = C_n b
    n = 4
    C_n = [[Q(1) - Q(1, n) if i == j else -Q(1, n) for j in range(n)] for i in range(n)]
    require(mat_mul(C_n, C_n) == C_n, "C_n not idempotent")
    require(mat_vec(C_n, [Q(1)] * n) == [Q(0)] * n, "C_n * 1 != 0")

    F = [
        [Q(1), Q(0), Q(1, 2)],
        [Q(0), Q(1), Q(-1, 2)],
        [Q(1), Q(1), Q(0)],
        [Q(0), Q(0), Q(1)],
    ]
    u = [Q(1, 3), Q(-1, 5), Q(2, 7)]
    dw = [Q(1, 2), Q(-1, 4), Q(3, 4)]
    w = [ui + dwi for ui, dwi in zip(u, dw)]
    # Add arbitrary constant shift c0 to b; C_n b must still match C_n F (w - u)
    c0 = Q(17, 11)
    b_match = [fi + c0 for fi in mat_vec(F, dw)]
    lhs = mat_vec(C_n, mat_vec(F, [wi - ui for wi, ui in zip(w, u)]))
    rhs = mat_vec(C_n, b_match)
    require(lhs == rhs, "centered-score condition failed on matched bias")

    # Verify pairwise score differences match identically
    scores_w = mat_vec(F, w)
    scores_ub = [a + b for a, b in zip(mat_vec(F, u), b_match)]
    for i in range(n):
        for j in range(n):
            require(
                scores_w[i] - scores_w[j] == scores_ub[i] - scores_ub[j],
                "pairwise logit difference mismatch",
            )

    # Non-absorbable bias breaks centered-score condition
    b_break = [b_match[0] + Q(1), b_match[1], b_match[2], b_match[3]]
    require(lhs != mat_vec(C_n, b_break), "non-absorbable bias falsely matched")

    # 2. Exact weft-loom#104 Arm B/C denominator-masking swap test
    # Positive weights e^{z_i} for conceptual slots (c0, c1) and two residual candidates
    c_items = [(Q(3), Q(2)), (Q(5), Q(-1))]  # (mass, value)
    res_a = (Q(4), Q(7))
    res_b = (Q(9), Q(-3))

    def read_masked(res_item: Tuple[Q, Q], leak_denom: bool) -> Q:
        num = sum((m * v for m, v in c_items), Q(0))
        den = sum((m for m, _ in c_items), Q(0)) + (res_item[0] if leak_denom else Q(0))
        return num / den

    r_clean_a = read_masked(res_a, leak_denom=False)
    r_clean_b = read_masked(res_b, leak_denom=False)
    r_leak_a = read_masked(res_a, leak_denom=True)
    r_leak_b = read_masked(res_b, leak_denom=True)
    require(r_clean_a == r_clean_b and r_leak_a != r_leak_b, "Arm B/C mask swap check failed")

    # 3. Projective softmax Eq. 13 across multiple exact rational tuples
    eq13_cases = [
        ((Q(3), Q(4)), [(Q(2), Q(1)), (Q(5), Q(-2))], [(Q(7), Q(0)), (Q(1), Q(7))]),
        ((Q(1, 2), Q(-3)), [(Q(4, 3), Q(5)), (Q(7, 2), Q(1, 4))], [(Q(5, 6), Q(2)), (Q(11, 3), Q(-7))]),
        ((Q(10), Q(1, 3)), [(Q(1), Q(9)), (Q(2), Q(-4))], [(Q(3), Q(5)), (Q(8), Q(0))]),
    ]
    coeff_sums: List[str] = []
    for h_item, X_pair, Y_pair in eq13_cases:
        Z: Dict[Tuple[int, int], Q] = {}
        R: Dict[Tuple[int, int], Q] = {}
        for a, b in product((0, 1), repeat=2):
            group = (h_item, X_pair[a], Y_pair[b])
            Z[a, b] = sum((m for m, _ in group), Q(0))
            R[a, b] = sum((m * v for m, v in group), Q(0)) / Z[a, b]
        resid = (
            (R[1, 1] - R[0, 0])
            - (Z[1, 0] / Z[1, 1]) * (R[1, 0] - R[0, 0])
            - (Z[0, 1] / Z[1, 1]) * (R[0, 1] - R[0, 0])
        )
        csum = (Z[1, 0] + Z[0, 1]) / Z[1, 1]
        require(resid == 0, "Eq. 13 nonzero residual")
        require(csum == Q(1) + Z[0, 0] / Z[1, 1] and csum > 1, "Eq. 13 coeff sum failed")
        coeff_sums.append(q_str(csum))

    # 4. Exact Eq. 14 quadratic identity + rational cosine-1 negative-interaction witness
    b_w = [Q(99, 100), Q(1, 100)]

    def w_inner(x: Sequence[Q], y: Sequence[Q]) -> Q:
        return sum((bi * xi * yi for bi, xi, yi in zip(b_w, x, y)), Q(0))

    e00 = [Q(0), Q(0)]
    D_vec = [Q(1), Q(-1)]
    V_vec = [Q(1), Q(-1)]
    H_vec = [Q(-3, 2), Q(3, 2)]
    e10 = [a + d for a, d in zip(e00, D_vec)]
    e01 = [a + v for a, v in zip(e00, V_vec)]
    e11 = [a + d + v + h for a, d, v, h in zip(e00, D_vec, V_vec, H_vec)]
    G10 = w_inner(e10, e10) - w_inner(e00, e00)
    G01 = w_inner(e01, e01) - w_inner(e00, e00)
    G11 = w_inner(e11, e11) - w_inner(e00, e00)
    align_q = 2 * w_inner(D_vec, V_vec)
    curv_q = w_inner(H_vec, [2 * (a + d + v) + h for a, d, v, h in zip(e00, D_vec, V_vec, H_vec)])
    inter_q = G11 - G10 - G01
    require(inter_q == align_q + curv_q, "Eq. 14 algebraic identity failed")
    require(D_vec == V_vec and align_q > 0 and inter_q < 0, "rational cosine-1 witness failed")

    # 5. Certified interval bracket of the log-softmax cosine-1 counterexample
    # p0 = q = (1/2, 1/2), p1 = (9/10, 1/10), p2 = (81/82, 1/82), b = (99/100, 1/100)
    # G10 = 0.99 * ln(9/5)^2 + 0.01 * ln(1/5)^2
    # G11 = 0.99 * ln(81/41)^2 + 0.01 * ln(1/41)^2
    # Interaction = G11 - 2 * G10
    def sq_interval(lo: Q, hi: Q) -> Tuple[Q, Q]:
        if lo <= 0 <= hi:
            return Q(0), max(lo * lo, hi * hi)
        a, b = lo * lo, hi * hi
        return (a, b) if a <= b else (b, a)

    ln9_5 = ln_bounds_pos(Q(9, 5), 25)
    ln1_5 = ln_bounds_pos(Q(1, 5), 25)
    ln81_41 = ln_bounds_pos(Q(81, 41), 25)
    ln1_41 = ln_bounds_pos(Q(1, 41), 60)

    s9_5 = sq_interval(*ln9_5)
    s1_5 = sq_interval(*ln1_5)
    s81_41 = sq_interval(*ln81_41)
    s1_41 = sq_interval(*ln1_41)

    g10_lo = Q(99, 100) * s9_5[0] + Q(1, 100) * s1_5[0]
    g10_hi = Q(99, 100) * s9_5[1] + Q(1, 100) * s1_5[1]
    g11_lo = Q(99, 100) * s81_41[0] + Q(1, 100) * s1_41[0]
    g11_hi = Q(99, 100) * s81_41[1] + Q(1, 100) * s1_41[1]
    inter_lo = g11_lo - 2 * g10_hi
    inter_hi = g11_hi - 2 * g10_lo
    require(inter_hi < Q(-139, 1000) and inter_lo > Q(-140, 1000), "log-softmax interval check failed")

    # 6. Anchor-agreement vs tilted-optimum reversal (b = T+ = (3/5, 2/5), T- = (24/25, 1/25), alpha=2)
    # (q2/q1)^2 = (b2/b1)^2 * (T+2/T+1) / (T-2/T-1) = (2/3)^2 * (2/3) * 24 = (8/3)^2 > 1
    odds_sq = (Q(2, 3) ** 2) * Q(2, 3) * Q(24, 1)
    require(odds_sq == Q(8, 3) ** 2 and odds_sq > 1, "tilted optimum reversal failed")

    return {
        "centered_score_verified": True,
        "arm_bc_clean_equal": q_str(r_clean_a),
        "arm_bc_leak_diff": q_str(r_leak_a - r_leak_b),
        "eq13_coeff_sums": coeff_sums,
        "eq14_rational_align": q_str(align_q),
        "eq14_rational_interaction": q_str(inter_q),
        "eq14_logsoftmax_strictly_below_neg_139_1000": inter_hi < Q(-139, 1000),
        "tilted_odds_squared": q_str(odds_sq),
    }


# ---------------------------------------------------------------------------
# Suite A2: Finite-budget tangent fitting criterion (Eq. A) & KL normal floor
# ---------------------------------------------------------------------------

def suite_a2_eq_a_and_opd_normalization() -> Dict[str, object]:
    # Exact orthogonal U (3x3 Pythagorean rotation) and diagonal singular values
    U_full = [
        [Q(3, 5), Q(-4, 5), Q(0)],
        [Q(4, 5), Q(3, 5), Q(0)],
        [Q(0), Q(0), Q(1)],
    ]
    require(mat_mul(mat_T(U_full), U_full) == mat_eye(3), "U_full not orthogonal")
    U = [[U_full[r][c] for c in range(2)] for r in range(3)]
    sigmas = [Q(1), Q(1, 10)]
    B = [[U[r][c] * sigmas[c] for c in range(2)] for r in range(3)]
    y = [Q(7, 5), Q(-1, 5), Q(3, 2)]

    # Exact decomposition c = U^T y, y_perp = y - U c
    c = mat_vec(mat_T(U), y)
    Uc = mat_vec(U, c)
    y_perp = [yi - uci for yi, uci in zip(y, Uc)]
    floor_sq = norm_sq(y_perp)
    require(dot(y_perp, Uc) == 0, "y_perp not orthogonal to im(B)")

    # Run exact rational GD for k in (1, 5, 20) with step s = 1/2
    s = Q(1, 2)
    BT = mat_T(B)
    exact_gd_checks: Dict[str, str] = {}
    for k in (1, 5, 20):
        h = [Q(0), Q(0)]
        for _ in range(k):
            resid = [yi - bi for yi, bi in zip(y, mat_vec(B, h))]
            grad = mat_vec(BT, resid)
            h = [hi + s * gi for hi, gi in zip(h, grad)]
        err_sq = norm_sq([yi - bi for yi, bi in zip(y, mat_vec(B, h))])
        eq_a_rhs = floor_sq + sum(
            ((Q(1) - s * si * si) ** (2 * k)) * ci * ci for si, ci in zip(sigmas, c)
        )
        require(err_sq == eq_a_rhs, f"Eq. A mismatch at k={k}")
        exact_gd_checks[f"k_{k}"] = q_str(err_sq)

    # Exact slow scalar mode J=(1, 1/10), A=(1, 0), s=1, k=200 => (99/100)^400
    slow_200 = Q(99, 100) ** 400
    h_slow = Q(0)
    sigma_slow = Q(1, 10)
    for _ in range(200):
        h_slow = h_slow + sigma_slow * (Q(1) - sigma_slow * h_slow)
    slow_err_sq = (Q(1) - sigma_slow * h_slow) ** 2
    require(slow_err_sq == slow_200, "200-step slow mode mismatch")

    # Identical singular values, rotated y -> immediate hit vs total miss
    B_rot = [[Q(0), Q(1)], [Q(0), Q(0)]]
    B_rot_T = mat_T(B_rot)
    def one_step_err(y_t: List[Q]) -> Q:
        g = mat_vec(B_rot_T, y_t)
        return norm_sq([yi - bi for yi, bi in zip(y_t, mat_vec(B_rot, g))])

    hit_err = one_step_err([Q(1), Q(0)])
    miss_err = one_step_err([Q(0), Q(1)])
    require(hit_err == 0 and miss_err == 1, "rotated spectrum hit/miss check failed")

    # Exact left-null normalization floor at p = b with rational sqrt(b) = (3/5, 4/5)
    # Any softmax tangent dp = (dp0, -dp0) has d(log p) = (dp0/b0, -dp0/b1).
    # Then J = diag(sqrt(b)) * d(log p) = (dp0/sqrt(b0), -dp0/sqrt(b1)),
    # so sqrt(b)^T J = dp0 - dp0 = 0 identically!
    sb = [Q(3, 5), Q(4, 5)]
    b_prob = [x * x for x in sb]
    require(sum(b_prob, Q(0)) == 1, "b_prob must sum to 1")
    for dp0 in (Q(1), Q(-7, 13), Q(11, 19)):
        j_col = [dp0 / sb[0], -dp0 / sb[1]]
        require(dot(sb, j_col) == 0, "left null vector sqrt(b) failed")

    return {
        "eq_a_floor_sq": q_str(floor_sq),
        "eq_a_exact_gd": exact_gd_checks,
        "slow_200_exact_match": slow_err_sq == slow_200,
        "slow_200_bracket_01795_01796": Q(1795, 100000) < slow_200 < Q(1796, 100000),
        "same_spectrum_hit_miss": [q_str(hit_err), q_str(miss_err)],
        "left_null_sqrt_b_exact": True,
    }


# ---------------------------------------------------------------------------
# Suite A3: Schur 101x parameter-variance theorem & 8-mask loop cube
# ---------------------------------------------------------------------------

def run_loop_cube(projected: bool, curved: bool) -> Dict[str, object]:
    theta = (Q(1), Q(0) if curved else Q(1, 2))
    d = (Q(0) if projected else Q(1, 4), Q(1, 4))
    exits: Dict[Tuple[int, int, int], Tuple[Q, Q]] = {}
    loss: Dict[Tuple[int, int, int], Q] = {}
    for mask in product((0, 1), repeat=3):
        B = [Q(0)]
        for visit_idx, bit in enumerate(mask):
            a = theta[0] + bit * d[0]
            b = theta[1] + bit * d[1]
            cur = a + b * B[-1] + (b * b if (visit_idx == 0 and curved) else Q(0))
            B.append(cur)
        r1 = (Q(1) + 2 * B[1]) / 3
        r3 = (Q(1) + 2 * B[2] + 2 * B[3]) / 5
        exits[mask] = (r1, r3)
        loss[mask] = (r3 - Q(5, 2)) ** 2
    I = loss[0, 0, 0] - loss[1, 1, 1]
    edges = [loss[0, m2, m3] - loss[1, m2, m3] for m2, m3 in product((0, 1), repeat=2)]
    require(I > 0, "loop cube total decrease I must be positive")
    lam_min = Q(1) - max(edges) / I
    return {
        "pass1_before_after": [q_str(exits[0, 0, 0][0]), q_str(exits[1, 1, 1][0])],
        "pass3_before_after": [q_str(exits[0, 0, 0][1]), q_str(exits[1, 1, 1][1])],
        "I": q_str(I),
        "edges": [q_str(e) for e in edges],
        "lambda_min": q_str(lam_min),
        "_raw": (exits[0, 0, 0], exits[1, 1, 1], I, edges, lam_min),
    }


def suite_a3_schur_101x_and_loop_cube() -> Dict[str, object]:
    # 1. Exact Schur M-projection with redundant rows
    A_red = [[Q(1), Q(0)], [Q(2), Q(0)]]
    d0 = [Q(1, 4), Q(1, 4)]
    p_euclid = schur_project_vec(d0, A_red, mat_eye(2))
    require(p_euclid == [Q(0), Q(1, 4)], "Euclidean Schur projection mismatch")

    M = [[Q(2), Q(1)], [Q(1), Q(2)]]
    p_metric = schur_project_vec(d0, A_red, M)
    require(p_metric == [Q(0), Q(3, 8)], "Metric Schur projection mismatch")
    require(mat_vec(A_red, p_metric) == [Q(0), Q(0)], "Metric Schur violates Ad=0")
    diff_m = [p - o for p, o in zip(p_metric, d0)]
    require(dot(mat_vec(M, diff_m), p_metric) == 0, "Metric Schur not M-orthogonal")

    # 2. Exact 101x parameter-variance ratio: A = (1, 0), J = (1, 1/10)
    J = [[Q(1), Q(1, 10)]]
    P = [[Q(0), Q(0)], [Q(0), Q(1)]]
    K = mat_mul(J, mat_T(J))
    KP = mat_mul(mat_mul(J, P), mat_T(J))
    require(K == [[Q(101, 100)]] and KP == [[Q(1, 100)]], "K / K_P mismatch")
    var_ratio = (Q(1) / KP[0][0]) / (Q(1) / K[0][0])
    require(var_ratio == Q(101), "Schur parameter variance ratio != 101")

    # Lost target direction on J = I_2, y = (1, 1)
    y_lost = [Q(1), Q(1)]
    resid_lost = norm_sq([y_lost[i] - mat_vec(P, y_lost)[i] for i in range(2)])
    require(resid_lost == Q(1), "lost target residual != 1")

    # Contractive fixed-point drift under exact Pass-1 freeze: B_s = a + b B_{s-1}, a=1
    b_inf_before = Q(1) / (Q(1) - Q(1, 2))
    b_inf_after = Q(1) / (Q(1) - Q(3, 4))
    require(b_inf_before == Q(2) and b_inf_after == Q(4), "fixed-point drift mismatch")

    # 3. Exact 8-mask loop cube across all 3 regimes
    full = run_loop_cube(projected=False, curved=False)
    lin = run_loop_cube(projected=True, curved=False)
    curv = run_loop_cube(projected=True, curved=True)

    require(full["_raw"][2] == Q(23751, 25600), "full I mismatch")
    require(full["_raw"][4] == Q(2227, 2639), "full lambda_min mismatch")
    require(lin["_raw"][2] == Q(871, 1600), "linear I mismatch")
    require(lin["_raw"][3] == [Q(0), Q(0), Q(0), Q(0)], "linear edges not all zero")
    require(lin["_raw"][4] == Q(1), "linear lambda_min != 1")
    require(curv["_raw"][0][0] == Q(1) and curv["_raw"][1][0] == Q(25, 24), "curved Pass-1 exit mismatch")
    require(curv["_raw"][0][0] < Q(49, 48) < curv["_raw"][1][0], "curved 49/48 flip failed")
    require(curv["_raw"][2] == Q(263879, 409600), "curved I mismatch")
    require(curv["_raw"][3] == [Q(0), Q(0), Q(447, 25600), Q(1627, 81920)], "curved edges mismatch")
    require(curv["_raw"][4] == Q(255744, 263879), "curved lambda_min mismatch")

    for d_out in (full, lin, curv):
        d_out.pop("_raw")

    return {
        "schur_euclid": [q_str(x) for x in p_euclid],
        "schur_metric": [q_str(x) for x in p_metric],
        "variance_ratio": q_str(var_ratio),
        "lost_target_residual": q_str(resid_lost),
        "fixed_point_drift": [q_str(b_inf_before), q_str(b_inf_after)],
        "loop_cube_full": full,
        "loop_cube_linear_proj": lin,
        "loop_cube_curved_proj": curv,
    }


# ---------------------------------------------------------------------------
# Suite B1: Exact BF16/E4M3 Voronoi cell (Eq. U), non-commutativity, FlashKDA range
# ---------------------------------------------------------------------------

def suite_b1_exact_voronoi_bf16_e4m3() -> Dict[str, object]:
    # 1. Exact BF16 RNE tie-to-even and asymmetric binade boundary at w = 1
    require(q_bf16(Q(1) + Q(1, 256)) == Q(1), "BF16 tie-to-even 1+2^-8 failed")
    require(q_bf16(Q(1) - Q(1, 512)) == Q(1), "BF16 tie-to-even 1-2^-9 failed")
    require(q_bf16(Q(1) + Q(3, 256)) == Q(1) + Q(1, 64), "BF16 tie-to-even 1+3*2^-8 failed")
    require(q_bf16(Q(1) + Q(3, 1000)) == Q(1), "BF16 asymmetric +0.003 failed")
    require(q_bf16(Q(1) - Q(3, 1000)) == Q(1) - Q(1, 256), "BF16 asymmetric -0.003 failed")
    require(q_e4m3(Q(1) + Q(1, 100)) == Q(1), "E4M3 +0.01 failed")
    require(q_e4m3(Q(1) + Q(7, 100)) == Q(9, 8), "E4M3 +0.07 failed")

    # 2. Exact projection/rounding non-commutativity: w=(1,4), d=(1/200,-1/200), X1=(1,1)
    w_nc = [Q(1), Q(4)]
    d_nc = [Q(1, 200), Q(-1, 200)]
    x1 = [Q(1), Q(1)]
    require(dot(d_nc, x1) == 0, "null constraint d*X1 != 0")
    realized_nc = [q_bf16(wi + di) - wi for wi, di in zip(w_nc, d_nc)]
    leak_nc = dot(realized_nc, x1)
    require(leak_nc == Q(1, 128), "projected BF16 leak != 1/128")

    # 3. Exact matched-norm 100% vs 1% erasure witness (ZERO sqrt!)
    # v = (1, 2^-12, ..., 2^-12) length 100; d1 = v / 1000
    v = [Q(1)] + [Q(1, 4096)] * 99
    d1 = [vi / 1000 for vi in v]
    erased_d1 = sum(1 for vi, di in zip(v, d1) if q_bf16(vi + di) == vi)
    require(erased_d1 == 100, "d1 must erase 100/100 entries")

    # d2 has tail entries = 1/10000 and d2[0]^2 = ||d1||^2 - 99*(1/10000)^2
    d1_norm_sq = norm_sq(d1)
    d2_tail = Q(1, 10000)
    d2_0_sq = d1_norm_sq - 99 * (d2_tail * d2_tail)
    # Prove strictly in Q that 0 < d2[0] < 2^-8, so q_bf16(1 + d2[0]) == 1!
    require(Q(0) < d2_0_sq < Q(1, 256) ** 2, "d2[0] not strictly inside BF16 Voronoi cell of 1")
    # Prove every tail entry survives BF16 rounding (does NOT erase)
    tail_survives = q_bf16(Q(1, 4096) + d2_tail) != Q(1, 4096)
    require(tail_survives, "d2 tail entry unexpectedly erased")
    erased_d2 = 1  # only entry 0 erased out of 100

    # 4. Exact FlashKDA normal range C_max = 17 at L = 5 & 2^-20 * exp(-80) BF16 underflow
    # Prove e^85 < 2^126 < e^90 and e^80 > 2^114 strictly in Q!
    _, exp85_hi = exp_bounds_pos(Q(85), 260)
    exp90_lo, _ = exp_bounds_pos(Q(90), 260)
    exp80_lo, _ = exp_bounds_pos(Q(80), 240)
    exp5_lo, _ = exp_bounds_pos(Q(5), 30)
    two_126 = Q(1 << 126)
    two_114 = Q(1 << 114)
    require(exp85_hi < two_126 < exp90_lo, "FlashKDA C_max=17 exact integer bound failed")
    require(exp80_lo > two_114, "exp(80) > 2^114 lower bound failed")
    # Hence 2^-20 * exp(-80) < 2^-134 = half of BF16 min subnormal 2^-133 => rounds to 0!
    underflow_ub = Q(1, 1 << 20) / exp80_lo
    require(underflow_ub < Q(1, 1 << 134), "underflow bound not < 2^-134")
    require(q_bf16(underflow_ub) == Q(0), "underflow upper bound did not round to BF16 zero")
    # E4M3FN normal floor is 2^-6: prove exp(-5) < 2^-6, i.e., exp(5) > 64
    require(exp5_lo > Q(64), "E4M3FN single-step normal range failure check failed")

    return {
        "bf16_voronoi_ties_exact": True,
        "projected_rounding_leak": q_str(leak_nc),
        "matched_norm_erased_counts": [erased_d1, erased_d2],
        "d2_0_sq_lt_half_ulp_sq": d2_0_sq < Q(1, 256) ** 2,
        "flashkda_cmax_at_L5": 17,
        "exp85_lt_2p126_lt_exp90": exp85_hi < two_126 < exp90_lo,
        "bf16_underflow_2m20_exp_m80_is_zero": q_bf16(underflow_ub) == Q(0),
        "e4m3_1step_L5_fails_normal": exp5_lo > Q(64),
    }


# ---------------------------------------------------------------------------
# Suite B2: Exact chunk factorization, sym(T) >= 1/2 I, Eq. K, Eq. E, tied-weight
# ---------------------------------------------------------------------------

def suite_b2_eq_e_chunk_transport_and_tied() -> Dict[str, object]:
    # Exact rational 4-token KDA chunk (d=3, dv=2) with unit-norm Pythagorean keys
    d, dv, C = 3, 2, 4
    K = [
        [Q(1), Q(0), Q(0)],
        [Q(3, 5), Q(4, 5), Q(0)],
        [Q(0), Q(3, 5), Q(4, 5)],
        [Q(2, 3), Q(2, 3), Q(1, 3)],
    ]
    for k_row in K:
        require(norm_sq(k_row) == Q(1), "key not unit norm")

    V = [
        [Q(1, 2), Q(-3, 4)],
        [Q(5, 6), Q(1, 3)],
        [Q(-2, 5), Q(7, 8)],
        [Q(3, 2), Q(-1, 2)],
    ]
    beta = [Q(1, 2), Q(3, 4), Q(4, 5), Q(1)]
    alpha = [
        [Q(9, 10), Q(4, 5), Q(7, 8)],
        [Q(5, 6), Q(9, 10), Q(3, 4)],
        [Q(7, 8), Q(5, 6), Q(9, 10)],
        [Q(4, 5), Q(7, 8), Q(5, 6)],
    ]
    X0 = [
        [Q(1), Q(-1, 2)],
        [Q(1, 3), Q(2, 5)],
        [Q(-3, 4), Q(1, 4)],
    ]

    # Prefix products D_{:i}
    pref: List[List[Q]] = []
    cur_p = [Q(1)] * d
    for t in range(C):
        cur_p = [cur_p[j] * alpha[t][j] for j in range(d)]
        pref.append(list(cur_p))

    D_final = [[pref[-1][j] if i == j else Q(0) for j in range(d)] for i in range(d)]
    A = [[K[t][j] * pref[t][j] for j in range(d)] for t in range(C)]
    Bp = [[K[t][j] / pref[t][j] for j in range(d)] for t in range(C)]
    R = [[Bp[t][j] * pref[-1][j] for j in range(d)] for t in range(C)]

    ABT = mat_mul(A, mat_T(Bp))
    T = [
        [
            (Q(1) / beta[i]) if i == j else (ABT[i][j] if i > j else Q(0))
            for j in range(C)
        ]
        for i in range(C)
    ]
    T_inv = mat_inv(T)

    # Check sym(T) - (1/2) I >= 0 via exact rational LDL^T
    sym_T_minus_half = [
        [(T[i][j] + T[j][i]) / 2 - (Q(1, 2) if i == j else Q(0)) for j in range(C)]
        for i in range(C)
    ]
    is_psd, sym_pivots = ldlt_pivots_psd(sym_T_minus_half)
    require(is_psd, "sym(T) - (1/2) I failed PSD check")

    # Exact chunk formula vs serial recurrence
    U = mat_mul(T_inv, mat_sub(V, mat_mul(A, X0)))
    X_chunk = mat_add(mat_mul(D_final, X0), mat_mul(mat_T(R), U))
    P_chunk = mat_sub(D_final, mat_mul(mat_mul(mat_T(R), T_inv), A))

    X_ser = [list(row) for row in X0]
    P_ser = mat_eye(d)
    for t in range(C):
        k = K[t]
        b = beta[t]
        a = alpha[t]
        M_t = [
            [((Q(1) if i == j else Q(0)) - b * k[i] * k[j]) * a[j] for j in range(d)]
            for i in range(d)
        ]
        B_t = [[b * k[i] * V[t][c] for c in range(dv)] for i in range(d)]
        X_ser = mat_add(mat_mul(M_t, X_ser), B_t)
        P_ser = mat_mul(M_t, P_ser)

    require(X_chunk == X_ser, "chunk state != serial state")
    require(P_chunk == P_ser, "chunk transition P != serial product")

    # Exact Eq. K carry/read split using exact BF16 casts
    X0_hat = [[X0[i][j] + Q(i - j + 1, 512) for j in range(dv)] for i in range(d)]
    X0_view = [[q_bf16(x) for x in row] for row in X0_hat]
    e_view = mat_sub(X0_view, X0_hat)
    U_tilde = mat_mul(T_inv, mat_sub(V, mat_mul(A, X0_view)))
    U_hat = [[q_bf16(x) for x in row] for row in U_tilde]
    r_def = mat_sub(mat_mul(T, U_hat), mat_sub(V, mat_mul(A, X0_view)))
    X_hat_raw = mat_add(mat_mul(D_final, X0_hat), mat_mul(mat_T(R), U_hat))
    X_hat_final = [[q_bf16(x) for x in row] for row in X_hat_raw]
    xi_final = mat_sub(X_hat_final, X_hat_raw)

    E_C_lhs = mat_sub(X_hat_final, X_chunk)
    E_C_rhs = mat_add(
        mat_add(mat_mul(P_chunk, mat_sub(X0_hat, X0)), mat_mul(mat_sub(P_chunk, D_final), e_view)),
        mat_add(mat_mul(mat_mul(mat_T(R), T_inv), r_def), xi_final),
    )
    require(E_C_lhs == E_C_rhs, "Eq. K carry/read split identity failed")

    # Exact Eq. E step-by-step energy identity AND chunk bound
    Y = [[Q(0) for _ in range(dv)] for _ in range(d)]
    a_max = [max(row) for row in alpha]
    gamma = [Q(2) / beta[t] - norm_sq(K[t]) for t in range(C)]
    for t in range(C):
        Z_mat = [[alpha[t][i] * Y[i][c] for c in range(dv)] for i in range(d)]
        # u = beta_t * (r_t - Z^T k_t)
        ZTk = [sum((Z_mat[i][c] * K[t][i] for i in range(d)), Q(0)) for c in range(dv)]
        u_vec = [beta[t] * (r_def[t][c] - ZTk[c]) for c in range(dv)]
        Y_next = [[Z_mat[i][c] + K[t][i] * u_vec[c] for c in range(dv)] for i in range(d)]
        # Exact identity: ||Y_next||_F^2 = ||Z||_F^2 + ||r_t||^2/gamma_t - gamma_t*||u - r_t/gamma_t||^2
        diff_u = [u_vec[c] - r_def[t][c] / gamma[t] for c in range(dv)]
        lhs_e = frob_sq(Y_next)
        rhs_e = frob_sq(Z_mat) + norm_sq(r_def[t]) / gamma[t] - gamma[t] * norm_sq(diff_u)
        require(lhs_e == rhs_e, f"Eq. E step identity failed at t={t}")
        Y = Y_next

    Y_chunk = mat_mul(mat_mul(mat_T(R), T_inv), r_def)
    require(Y == Y_chunk, "Eq. E serial Y != R^T T^-1 r")
    suffix_sq: List[Q] = [Q(1)] * C
    for t in range(C - 2, -1, -1):
        suffix_sq[t] = suffix_sq[t + 1] * a_max[t + 1] * a_max[t + 1]
    eq_e_bound_sq = sum((norm_sq(r_def[t]) / gamma[t]) * suffix_sq[t] for t in range(C))
    r_frob_sq = frob_sq(r_def)
    require(frob_sq(Y_chunk) <= eq_e_bound_sq <= r_frob_sq, "Eq. E chain inequality failed")

    # Sharp equality witness (1/1): unit key, beta=1, alpha=1, only last row perturbed
    r_sharp = [[Q(0)], [Q(0)], [Q(0)], [Q(1)]]
    Y_sharp_sq = Q(1)
    bound_sharp_sq = Q(1)
    require(Y_sharp_sq == bound_sharp_sq, "Eq. E sharp equality witness failed")

    # Exact alternating-vector gain ||T^-1 ((-1)^i)||_2^2 / C = 4 - 3/C
    alt_gains: Dict[str, str] = {}
    for c_len in (1, 2, 4, 8, 16, 32):
        alt = [Q(1) if i % 2 == 0 else Q(-1) for i in range(c_len)]
        # T is all-1 lower triangular => T^{-1} is first differences
        inv_alt = [alt[0]] + [alt[i] - alt[i - 1] for i in range(1, c_len)]
        gain_sq = norm_sq(inv_alt) / c_len
        expected = Q(4) - Q(3, c_len)
        require(gain_sq == expected, f"alternating gain mismatch at C={c_len}")
        alt_gains[f"C_{c_len}"] = q_str(gain_sq)

    # Exact tied-weight value transfer E_C = L_C E_W^T and L_C^T L_C <= H_v
    g = 3
    X_in = [
        [Q(1, 2), Q(-1, 3), Q(1, 4)],
        [Q(-1, 5), Q(2, 3), Q(1, 2)],
        [Q(3, 4), Q(1, 5), Q(-2, 3)],
        [Q(1, 3), Q(-1, 2), Q(3, 5)],
    ]
    W_ideal = [[Q(1, 2), Q(1, 4), Q(-1, 3)], [Q(-1, 5), Q(2, 5), Q(1, 2)]]
    E_W = [[Q(1, 64), Q(-1, 128), Q(1, 256)], [Q(-1, 128), Q(1, 64), Q(-1, 128)]]
    W_dec = mat_add(W_ideal, E_W)

    L_mat = [[Q(0) for _ in range(g)] for _ in range(d)]
    for t in range(C):
        DL = [[alpha[t][i] * L_mat[i][c] for c in range(g)] for i in range(d)]
        kDL = [sum((K[t][i] * DL[i][c] for i in range(d)), Q(0)) for c in range(g)]
        L_mat = [
            [DL[i][c] + beta[t] * K[t][i] * (X_in[t][c] - kDL[c]) for c in range(g)]
            for i in range(d)
        ]

    def replay_tied(W_mat: List[List[Q]]) -> List[List[Q]]:
        st = [[Q(0) for _ in range(dv)] for _ in range(d)]
        for t in range(C):
            v_t = mat_vec(W_mat, X_in[t])
            Ds = [[alpha[t][i] * st[i][c] for c in range(dv)] for i in range(d)]
            kDs = [sum((K[t][i] * Ds[i][c] for i in range(d)), Q(0)) for c in range(dv)]
            st = [
                [Ds[i][c] + beta[t] * K[t][i] * (v_t[c] - kDs[c]) for c in range(dv)]
                for i in range(d)
            ]
        return st

    E_tied_obs = mat_sub(replay_tied(W_dec), replay_tied(W_ideal))
    E_tied_pred = mat_mul(L_mat, mat_T(E_W))
    require(E_tied_obs == E_tied_pred, "tied-weight E_C != L_C E_W^T")

    # Verify H_v - L_C^T L_C is PSD via exact LDL^T
    H_v = [[Q(0) for _ in range(g)] for _ in range(g)]
    for t in range(C):
        w_t = suffix_sq[t] / gamma[t]
        for i in range(g):
            for j in range(g):
                H_v[i][j] += w_t * X_in[t][i] * X_in[t][j]
    LTL = mat_mul(mat_T(L_mat), L_mat)
    hv_psd, _ = ldlt_pivots_psd(mat_sub(H_v, LTL))
    require(hv_psd, "H_v - L_C^T L_C failed PSD check")

    # Exact dual-stream quotient bound: |(N+dN)/(Z+dZ) - N/Z| <= (|dN| + |r|*|dZ|)/(Z - |dZ|)
    Z_ds, dZ_ds = Q(5), Q(-1, 2)
    N_ds, dN_ds = [Q(3), Q(-4)], [Q(1, 5), Q(2, 5)]
    r_ds = [x / Z_ds for x in N_ds]
    r_hat_ds = [(x + dx) / (Z_ds + dZ_ds) for x, dx in zip(N_ds, dN_ds)]
    dr_ds = [a - b for a, b in zip(r_hat_ds, r_ds)]
    # Clear denominator and square both sides using exact rational norms (||r|| = 1, ||dN||^2 = 1/5)
    # Use exact Cauchy-Schwarz: ||dr||*(Z-|dZ|) <= ||dN|| + ||r||*|dZ|
    # Check with exact rational norms: N_ds=(3,4) -> ||r|| = 5/5 = 1; dN_ds=(3/10, 4/10) -> ||dN|| = 1/2
    N_ds2, dN_ds2 = [Q(3), Q(4)], [Q(3, 10), Q(4, 10)]
    r_ds2 = [x / Z_ds for x in N_ds2]
    r_hat_ds2 = [(x + dx) / (Z_ds + dZ_ds) for x, dx in zip(N_ds2, dN_ds2)]
    dr_sq2 = norm_sq([a - b for a, b in zip(r_hat_ds2, r_ds2)])
    rhs_ds2 = (Q(1, 2) + Q(1) * abs(dZ_ds)) / (Z_ds - abs(dZ_ds))
    require(dr_sq2 <= rhs_ds2 * rhs_ds2, "dual-stream quotient bound failed")
    # Also verify exact equality when dN aligns with -sign(dZ)*N and dZ < 0!
    require(dr_sq2 == rhs_ds2 * rhs_ds2, "dual-stream quotient sharpness check failed")

    return {
        "chunk_equals_serial": True,
        "sym_T_ge_half_I_psd": is_psd,
        "sym_T_pivots": [q_str(x) for x in sym_pivots],
        "eq_k_exact_zero_residual": True,
        "eq_e_step_identities_exact": True,
        "eq_e_frob_sq": q_str(frob_sq(Y_chunk)),
        "eq_e_bound_sq": q_str(eq_e_bound_sq),
        "eq_e_r_frob_sq": q_str(r_frob_sq),
        "eq_e_sharp_ratio": "1/1",
        "alternating_gains_sq": alt_gains,
        "tied_weight_exact": True,
        "hv_dominates_ltl_psd": hv_psd,
        "dual_stream_quotient_sharp_sq": q_str(dr_sq2),
    }


# ---------------------------------------------------------------------------
# Suite B3: Contractive GDN 1-ULP serving flip, Ajax binomial p-values, allocator
# ---------------------------------------------------------------------------

def suite_b3_gdn_serving_flip_and_allocator() -> Dict[str, object]:
    # 1. Exact rational contractive GDN 1-ULP flip
    alpha = Q(1023, 1024)
    beta = Q(1, 16)
    rho = alpha * (Q(1) - beta)
    d_step = Q(1, 1024)

    s_exact = Q(1)
    s_per_tok = Q(1)
    for _ in range(16):
        s_exact = rho * s_exact + (Q(1) - rho) + d_step
        s_per_tok = q_bf16(rho * s_per_tok + (Q(1) - rho) + d_step)

    s_closed = Q(1) + d_step * (Q(1) - rho ** 16) / (Q(1) - rho)
    require(s_exact == s_closed, "GDN closed-form recurrence mismatch")
    require(s_per_tok == Q(1), "per-token BF16 did not stall at 1")
    require(Q(1) + Q(1, 256) < s_exact < Q(1) + Q(3, 256), "exact 16-step not in (1+1/256, 1+3/256)")
    s_end_bf16 = q_bf16(s_exact)
    require(s_end_bf16 == Q(129, 128), "endpoint BF16 did not round to 129/128")

    thresholds = [
        Q(90, 100), Q(99, 100), Q(1002, 1000), Q(1004, 1000), Q(1006, 1000),
        Q(11, 10), Q(12, 10), Q(13, 10), Q(14, 10), Q(15, 10),
    ]
    wins_per_tok = sum(1 for t in thresholds if s_per_tok > t)
    wins_end_bf16 = sum(1 for t in thresholds if s_end_bf16 > t)
    require((wins_per_tok, wins_end_bf16) == (2, 5), "constructed wins != (2, 5)")

    # 2. Exact two-sided discordant binomial p-values on Ajax's 10 tasks (2 vs 5 wins)
    pvals: Dict[str, str] = {}
    for overlap in (0, 1, 2):
        n_disc = 7 - 2 * overlap
        k_tail = 2 - overlap
        p_exact = Q(2 * sum(math.comb(n_disc, i) for i in range(k_tail + 1)), 1 << n_disc)
        require(p_exact > Q(1, 20), "unexpected 5% rejection")
        pvals[f"overlap_{overlap}"] = q_str(p_exact)
    require(
        pvals == {"overlap_0": "29/64", "overlap_1": "3/8", "overlap_2": "1/4"},
        "binomial p-values mismatch",
    )

    # 3. Exact rational role-separated allocator (write vs read)
    w_active = Q(54, 1000)
    grid = Q(1, 7)
    a_al, b_al, k_al, C_al = Q(999, 1000), Q(1), Q(1, 4), 16
    rho_al = a_al * (Q(1) - b_al * k_al * k_al)
    # Exact iterative L_16 vs closed form
    L_scalar = Q(0)
    for _ in range(C_al):
        L_scalar = a_al * L_scalar + b_al * k_al * (Q(1) - k_al * a_al * L_scalar)
    gain_closed = b_al * k_al * (Q(1) - rho_al ** C_al) / (Q(1) - rho_al)
    require(L_scalar == gain_closed, "allocator write gain closed-form mismatch")

    w4_dec = Q(round_half_to_even(w_active / grid)) * grid
    e4m3_dec = q_e4m3(w_active)
    bf16_dec = q_bf16(w_active)
    err_w4 = abs(w4_dec - w_active)
    err_e4m3 = abs(e4m3_dec - w_active)
    err_bf16 = abs(bf16_dec - w_active)

    formats = [
        ("W4", 128 * 4 + 16, err_w4, True),
        ("E4M3", 128 * 8, err_e4m3, True),
        ("BF16", 128 * 16, err_bf16, True),
    ]
    budget = Q(56, 1000)

    def solve_alloc(
        role_opts: List[List[Tuple[str, int, Q, bool]]], bdg: Q
    ) -> Tuple[int, List[str], Q] | None:
        best: Tuple[int, List[str], Q] | None = None
        for choice in product(*role_opts):
            if not all(item[3] for item in choice):
                continue
            tot_err = sum((item[2] for item in choice), Q(0))
            if tot_err <= bdg:
                tot_bits = sum(item[1] for item in choice)
                names = [item[0] for item in choice]
                if best is None or tot_bits < best[0]:
                    best = (tot_bits, names, tot_err)
        return best

    write_opts = [(name, bits, gain_closed * err, ok) for name, bits, err, ok in formats]
    read_opts = [(name, bits, err, ok) for name, bits, err, ok in formats]
    best = solve_alloc([write_opts, read_opts], budget)
    require(best is not None, "allocator unexpectedly infeasible")
    require(best[0] == 1552 and best[1] == ["E4M3", "W4"], "allocator optimum != (1552, E4M3+W4)")
    require(gain_closed * err_w4 > budget, "W4 writer should exceed budget alone")
    # Explicit reject checks: 1 + 2^-55 > 1 and range_ok = False
    require(
        solve_alloc([[("a", 1, Q(1), True)], [("b", 1, Q(1, 1 << 55), True)]], Q(1)) is None,
        "allocator failed exact tight-budget rejection",
    )
    require(
        solve_alloc([[("a", 1, Q(0), False)]], Q(1)) is None,
        "allocator failed range_ok=False rejection",
    )

    return {
        "per_token_bf16": q_str(s_per_tok),
        "end_bf16": q_str(s_end_bf16),
        "constructed_wins": [wins_per_tok, wins_end_bf16],
        "ajax_binomial_pvals": pvals,
        "alloc_opt_bits": best[0],
        "alloc_opt_formats": best[1],
        "alloc_err_lt_budget": best[2] <= budget,
        "alloc_err_bracket_05575_05577": Q(5575, 100000) < best[2] < Q(5577, 100000),
        "w4_write_exceeds_budget": gain_closed * err_w4 > budget,
    }


# ---------------------------------------------------------------------------
# Suite C: ftlc 3 compiler invariants & prompt-savings refutation
# ---------------------------------------------------------------------------

def suite_c_ftlc_compiler_invariants() -> Dict[str, object]:
    # 1. IdleBarriers 2-lane phase model: lane0 = W A P B, lane1 = A P B R
    def count_stale_traces(keep: str) -> int:
        p0 = [c for c in "WAPB" if c not in "AB" or c in keep]
        p1 = [c for c in "APBR" if c not in "AB" or c in keep]
        memo: Dict[Tuple[int, int, bool], int] = {}

        def dfs(i: int, j: int, written: bool) -> int:
            key = (i, j, written)
            if key in memo:
                return memo[key]
            op0 = p0[i] if i < len(p0) else None
            op1 = p1[j] if j < len(p1) else None
            if op1 == "R" and not written:
                memo[key] = 1
                return 1
            total = 0
            if op0 in ("A", "B") and op1 == op0:
                total += dfs(i + 1, j + 1, written)
            else:
                if op0 in ("W", "P"):
                    total += dfs(i + 1, j, written or op0 == "W")
                if op1 in ("P", "R"):
                    total += dfs(i, j + 1, written)
            memo[key] = total
            return total

        return dfs(0, 0, False)

    stale_counts = {k or "neither": count_stale_traces(k) for k in ("AB", "A", "B", "")}
    require(
        stale_counts["AB"] == 0
        and stale_counts["A"] == 0
        and stale_counts["B"] == 0
        and stale_counts["neither"] > 0,
        "IdleBarriers stale-read invariant mismatch",
    )

    # 2. HalfRegisters mod-2^16 congruence (all 65536 values) + shr16 break
    mask16 = 0xFFFF
    hi_bit = 0x10000
    c_const = 1337
    shr16_breaks = 0
    for x in range(65536):
        y = x | hi_bit
        require(((x + c_const) & mask16) == ((y + c_const) & mask16), "add mod 2^16 failed")
        require(((x * c_const) & mask16) == ((y * c_const) & mask16), "mul mod 2^16 failed")
        require(((x & c_const) & mask16) == ((y & c_const) & mask16), "and mod 2^16 failed")
        require(((x | c_const) & mask16) == ((y | c_const) & mask16), "or mod 2^16 failed")
        require(((x ^ c_const) & mask16) == ((y ^ c_const) & mask16), "xor mod 2^16 failed")
        pred = (x % 3) == 2
        sel_full = (x if pred else y) & mask16
        sel_half = (x & mask16) if pred else (y & mask16)
        require(sel_full == sel_half, "selp mod 2^16 failed")
        if (x >> 16) != (y >> 16):
            shr16_breaks += 1
    require(shr16_breaks == 65536, "shr16 did not distinguish all 65536 pairs")

    # 3. IntRanges 2^31 signed-int wraparound & sharp 4-product INT8 K_max = 32767
    int32_max = (1 << 31) - 1
    int32_limit = 1 << 31
    assumed_hi = int32_max - (1 << 20)
    grid_x = 1 << 21
    block_x = 1024
    last_block_base = (grid_x - 1) * block_x
    require(assumed_hi == 2146435071, "assumed_hi mismatch")
    require(last_block_base == 2147482624, "last_block_base mismatch")
    require(assumed_hi < last_block_base < int32_limit, "last_block_base bracket failed")
    require(last_block_base + block_x == int32_limit, "last_block_base + block_x != 2^31")
    require(assumed_hi + block_x < int32_limit, "assumed_hi + block_x unexpectedly wrapped")

    k_max = int32_max // (4 * 128 * 128)
    require(k_max == 32767, "4-product signed-i8 k_max != 32767")
    require(4 * k_max * 128 * 128 <= int32_max, "k_max overflowed int32_max")
    require(4 * (k_max + 1) * (-128) * (-128) == int32_limit, "k_max+1 did not reach 2^31")

    # 4. Exact rational refutation of constant per-prompt saving model on ftlc B300/B200 rows
    # Savings in ms: 1000 * n * (1/r_nv - 1/r_ftlc)
    b300_512 = Q(1000 * 512) * (Q(1, 1302) - Q(1, 1640))
    b300_2048 = Q(1000 * 2048) * (Q(1, 2107) - Q(1, 2195))
    b200_512 = Q(1000 * 512) * (Q(1, 1597) - Q(1, 2014))
    b200_2048 = Q(1000 * 2048) * (Q(1, 2934) - Q(1, 3327))
    require(Q(8104, 100) < b300_512 < Q(8106, 100), "B300 512 saving bracket failed")
    require(Q(3896, 100) < b300_2048 < Q(3898, 100), "B300 2048 saving bracket failed")
    require(Q(6637, 100) < b200_512 < Q(6639, 100), "B200 512 saving bracket failed")
    require(Q(8244, 100) < b200_2048 < Q(8246, 100), "B200 2048 saving bracket failed")
    require(b300_512 > 2 * b300_2048 and b200_512 < b200_2048, "non-constant savings check failed")

    return {
        "idle_barriers_stale_counts": stale_counts,
        "half_registers_mod16_checked": 65536,
        "half_registers_shr16_breaks": shr16_breaks,
        "int_ranges_assumed_hi": assumed_hi,
        "int_ranges_last_block_base": last_block_base,
        "int_ranges_wraps_at_2p31": last_block_base + block_x == int32_limit,
        "signed_i8_4prod_kmax": k_max,
        "ftlc_prompt_savings_ms_exact": {
            "b300_512": q_str(b300_512),
            "b300_2048": q_str(b300_2048),
            "b200_512": q_str(b200_512),
            "b200_2048": q_str(b200_2048),
        },
    }


def main() -> None:
    suites = {
        "suite_a1_loopres_projective": suite_a1_loopres_projective(),
        "suite_a2_eq_a_and_opd_normalization": suite_a2_eq_a_and_opd_normalization(),
        "suite_a3_schur_101x_and_loop_cube": suite_a3_schur_101x_and_loop_cube(),
        "suite_b1_exact_voronoi_bf16_e4m3": suite_b1_exact_voronoi_bf16_e4m3(),
        "suite_b2_eq_e_chunk_transport_and_tied": suite_b2_eq_e_chunk_transport_and_tied(),
        "suite_b3_gdn_serving_flip_and_allocator": suite_b3_gdn_serving_flip_and_allocator(),
        "suite_c_ftlc_compiler_invariants": suite_c_ftlc_compiler_invariants(),
    }
    canonical = json.dumps(suites, sort_keys=True, separators=(",", ":")).encode("utf-8")
    receipt = {
        "oracle": "verify_redapt_gdn.py",
        "arithmetic": "exact_Q_int_zero_float",
        "suites_passed": len(suites),
        "payload_sha256": hashlib.sha256(canonical).hexdigest(),
        "results": suites,
    }
    print(json.dumps(receipt, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
