#!/usr/bin/env python3
"""Pure-Stdlib Zero-Float Exact Q(i) Oracle:
  1. Exact Universal det(Cayley(iH/2)) Cubic-Casimir Law for n=2, 3, 4 (both
     Cayley_+ = (I+iH/2)(I-iH/2)^{-1} and Cayley_- = (I-iH/2)(I+iH/2)^{-1} = U_+^dag)
     + Sharp n=5 Quintic e_5 Breakdown Witness H_5 = diag(8,7,-1,-5,-9) (T01).
  2. Exact 10-Generator Gaussian-Integer Basis of i*sp(2) + 5-Generator Clifford
     Coset i*m (SU(4)/Sp(2) ~= S^5): exact symmetric spectrum {+-l1,+-l2} =>
     e_3 = 0 => det(Cayley) = 1 AND U^T J U = J (zero matrix_exp, zero renorm),
     PLUS exact Clifford-Symplectic Cubic Collapse Theorem e_3(A+B) == tr(A^2 B)!
  3. Exact Cartan Symmetric-Space Brackets ([sp(2),sp(2)] <= sp(2), [sp(2),m] <= m,
     [m,m] <= sp(2)) & Explicit 5D Cartan Isomorphism sp(2) ~= so(5) on Lambda^2_0(C^4).
  4. Exact d=512 Parameter & Expressivity Budget (640 Lie + 64 scale = 704p = 2.75 KiB
     Sp(2) vs 4.00 KiB SU(4) vs 7.00 KiB SO(8) vs 2,056 KiB SwiGLU = 747.6x smaller).
  5. Exact Multiplicative Polar M = Q*P Sylvester Law (M^dag M = P^2, det(QP) =
     det(I_r + V^dag V)) vs Additive Collapse Trap det(Q + V V^dag) = 0 (T04).
  6. Exact d=512 Block-Permutation Mixing (unpermuted trapped in 64 components vs
     stride-8 butterfly 2-hop all-pairs & binary hypercube 6-hop mixing).
  7. Exact 3-Way SU(3) Gell-Mann d_abc <-> SU(4) Cayley Phase <-> Sp(2) Unification
     + Global Hermitian Cayley Invertibility vs Non-Hermitian Pole Trap (T06).
  8. Exact Real 8x8 Quaternionic Embedding Sp(2) = U(2, H) <= SO(8) preserving
     Omega_I, Omega_J, Omega_K (and mod-263 MW RNS compatibility) vs coset break (T08).

Strict invariants:
  - Pure Python stdlib ONLY (fractions, hashlib, json, os, sys).
  - ZERO floats (0 float literals, 0 float() calls, 0 math imports).
  - ZERO bare asserts, ZERO host-path leaks, ZERO em dashes.
  - 3-mode byte-identical (-I -B, -I -O -B, -I -B -W error), 0 B stderr.
"""

from fractions import Fraction
import hashlib
import json
import os
import sys


# ============================================================================
# EXACT GAUSSIAN-RATIONAL Q(i) LINEAR ALGEBRA ENGINE (ZERO FLOATS)
# ============================================================================

Z = (Fraction(0), Fraction(0))
ONE = (Fraction(1), Fraction(0))
MONE = (Fraction(-1), Fraction(0))
I_UNIT = (Fraction(0), Fraction(1))
MI_UNIT = (Fraction(0), Fraction(-1))


def q_rat(a, b=1):
    return (Fraction(a, b), Fraction(0))


def c_add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def c_sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def c_neg(a):
    return (-a[0], -a[1])


def c_conj(a):
    return (a[0], -a[1])


def c_mul(a, b):
    return (a[0] * b[0] - a[1] * b[1], a[0] * b[1] + a[1] * b[0])


def c_norm2(a):
    return a[0] * a[0] + a[1] * a[1]


def c_div(a, b):
    d = c_norm2(b)
    return ((a[0] * b[0] + a[1] * b[1]) / d, (a[1] * b[0] - a[0] * b[1]) / d)


def frac_str(q):
    q = Fraction(q)
    return str(q.numerator) if q.denominator == 1 else f"{q.numerator}/{q.denominator}"


def c_str(z):
    re, im = z
    if im == 0:
        return frac_str(re)
    if re == 0:
        return f"{frac_str(im)}*i"
    sign = "+" if im > 0 else "-"
    return f"{frac_str(re)} {sign} {frac_str(abs(im))}*i"


def m_zero(r, c):
    return [[Z for _ in range(c)] for _ in range(r)]


def m_eye(n):
    return [[ONE if i == j else Z for j in range(n)] for i in range(n)]


def m_add(A, B):
    return [[c_add(A[r][c], B[r][c]) for c in range(len(A[0]))] for r in range(len(A))]


def m_sub(A, B):
    return [[c_sub(A[r][c], B[r][c]) for c in range(len(A[0]))] for r in range(len(A))]


def m_scale(s, A):
    return [[c_mul(s, x) for x in row] for row in A]


def m_trans(A):
    return [[A[c][r] for c in range(len(A))] for r in range(len(A[0]))]


def m_dag(A):
    return [[c_conj(A[c][r]) for c in range(len(A))] for r in range(len(A[0]))]


def m_mul(A, B):
    nr, nc, nk = len(A), len(B[0]), len(B)
    out = [[Z] * nc for _ in range(nr)]
    for r in range(nr):
        ar = A[r]
        for c in range(nc):
            sre = Fraction(0)
            sim = Fraction(0)
            for k in range(nk):
                a, b = ar[k], B[k][c]
                if a != Z and b != Z:
                    sre += a[0] * b[0] - a[1] * b[1]
                    sim += a[0] * b[1] + a[1] * b[0]
            out[r][c] = (sre, sim)
    return out


def m_comm(A, B):
    return m_sub(m_mul(A, B), m_mul(B, A))


def m_anticomm(A, B):
    return m_add(m_mul(A, B), m_mul(B, A))


def m_trace(A):
    return (sum(A[i][i][0] for i in range(len(A))), sum(A[i][i][1] for i in range(len(A))))


def m_det(A):
    n = len(A)
    M = [[A[r][c] for c in range(n)] for r in range(n)]
    det = ONE
    for col in range(n):
        piv = None
        for r in range(col, n):
            if M[r][col] != Z:
                piv = r
                break
        if piv is None:
            return Z
        if piv != col:
            M[col], M[piv] = M[piv], M[col]
            det = c_neg(det)
        pv = M[col][col]
        det = c_mul(det, pv)
        for r in range(col + 1, n):
            if M[r][col] != Z:
                fac = c_div(M[r][col], pv)
                for j in range(col, n):
                    M[r][j] = c_sub(M[r][j], c_mul(fac, M[col][j]))
    return det


def m_inv(A):
    n = len(A)
    M = [[A[r][c] for c in range(n)] + [ONE if r == c else Z for c in range(n)] for r in range(n)]
    for col in range(n):
        piv = None
        for r in range(col, n):
            if M[r][col] != Z:
                piv = r
                break
        if piv is None:
            return None
        M[col], M[piv] = M[piv], M[col]
        pv = M[col][col]
        M[col] = [c_div(x, pv) for x in M[col]]
        for r in range(n):
            if r != col and M[r][col] != Z:
                fac = M[r][col]
                M[r] = [c_sub(M[r][j], c_mul(fac, M[col][j])) for j in range(2 * n)]
    return [row[n:] for row in M]


def cayley_plus(H):
    """Standard Lie Cayley map U_+ = (I + iH/2)(I - iH/2)^{-1} = exp(+iH) + O(H^3)."""
    n = len(H)
    A = m_scale((Fraction(0), Fraction(1, 2)), H)
    inv_den = m_inv(m_sub(m_eye(n), A))
    if inv_den is None:
        return None
    return m_mul(m_add(m_eye(n), A), inv_den)


def cayley_minus(H):
    """Conjugate Cayley map U_- = (I - iH/2)(I + iH/2)^{-1} = exp(-iH) + O(H^3) = U_+^dag."""
    n = len(H)
    A = m_scale((Fraction(0), Fraction(1, 2)), H)
    inv_den = m_inv(m_add(m_eye(n), A))
    if inv_den is None:
        return None
    return m_mul(m_sub(m_eye(n), A), inv_den)


def elem_sym_polys(H):
    """Exact Newton-Girard elementary symmetric polynomials [e_0, e_1, ..., e_n] of H."""
    n = len(H)
    pows = [m_eye(n)]
    p_tr = [q_rat(n)]
    for _ in range(n):
        nxt = m_mul(pows[-1], H)
        pows.append(nxt)
        p_tr.append(m_trace(nxt))
    e = [ONE]
    for k in range(1, n + 1):
        s = Z
        for j in range(1, k + 1):
            term = c_mul(e[k - j], p_tr[j])
            if (j - 1) % 2 == 1:
                term = c_neg(term)
            s = c_add(s, term)
        e.append(c_div(s, q_rat(k)))
    return e


def real_matrix_rank(rows):
    """Exact rational rank of a list of Fraction rows."""
    M = [[Fraction(x) for x in r] for r in rows]
    nr = len(M)
    nc = len(M[0])
    rank = 0
    for c in range(nc):
        piv = None
        for r in range(rank, nr):
            if M[r][c] != 0:
                piv = r
                break
        if piv is None:
            continue
        M[rank], M[piv] = M[piv], M[rank]
        pv = M[rank][c]
        M[rank] = [x / pv for x in M[rank]]
        for r in range(nr):
            if r != rank and M[r][c] != 0:
                f = M[r][c]
                M[r] = [M[r][j] - f * M[rank][j] for j in range(nc)]
        rank += 1
    return rank


# ============================================================================
# EXACT 10 + 5 GAUSSIAN-INTEGER BASIS OF i*su(4) = i*sp(2) (+) i*m
# ============================================================================

def build_sp2_and_coset_basis():
    s0 = [[ONE, Z], [Z, ONE]]
    sx = [[Z, ONE], [ONE, Z]]
    sy = [[Z, MI_UNIT], [I_UNIT, Z]]
    sz = [[ONE, Z], [Z, MONE]]
    z2 = m_zero(2, 2)

    def blk(A, B, C, D):
        return [A[0] + B[0], A[1] + B[1], C[0] + D[0], C[1] + D[1]]

    J = blk(z2, s0, m_scale(MONE, s0), z2)

    # 10 Hermitian generators of i*sp(2): T^T J + J T = 0, tr(T_a T_b) = 4 delta_ab
    T_basis = (
        [blk(A, z2, z2, m_scale(MONE, m_trans(A))) for A in (s0, sx, sy, sz)]
        + [blk(z2, B, B, z2) for B in (s0, sz, sx)]
        + [blk(z2, m_scale(I_UNIT, B), m_scale(MI_UNIT, B), z2) for B in (s0, sz, sx)]
    )

    # 5 Hermitian generators of Clifford coset i*m: S^T J - J S = 0, tr(S_a S_b) = 4 delta_ab, {S_a, S_b} = 2 delta_ab I_4
    S_basis = (
        [blk(A, z2, z2, m_trans(A)) for A in (sx, sy, sz)]
        + [blk(z2, sy, sy, z2), blk(z2, m_scale(I_UNIT, sy), m_scale(MI_UNIT, sy), z2)]
    )
    return J, T_basis, S_basis


def linear_combo(coeffs, basis):
    n = len(basis[0])
    out = m_zero(n, n)
    for c, B in zip(coeffs, basis):
        if c != 0:
            out = m_add(out, m_scale((Fraction(c), Fraction(0)), B))
    return out


# ============================================================================
# CORE CHECKS C01..C08
# ============================================================================

def check_c01_exact_cayley_det_law_n2_n3_n4_and_sign_duality():
    # Build explicit traceless Hermitian test matrices over Z[i] for n = 2, 3, 4:
    su2_mats = [
        [[q_rat(1), (Fraction(2), Fraction(-3))], [(Fraction(2), Fraction(3)), q_rat(-1)]],
        [[q_rat(3), (Fraction(-1), Fraction(4))], [(Fraction(-1), Fraction(-4)), q_rat(-3)]],
        [[q_rat(0), (Fraction(5), Fraction(2))], [(Fraction(5), Fraction(-2)), q_rat(0)]],
        [[q_rat(-2), (Fraction(1), Fraction(1))], [(Fraction(1), Fraction(-1)), q_rat(2)]],
    ]
    su3_mats = [
        [[q_rat(2), q_rat(1), I_UNIT], [q_rat(1), q_rat(-1), q_rat(2)], [MI_UNIT, q_rat(2), q_rat(-1)]],
        [[q_rat(1), (Fraction(1), Fraction(-2)), q_rat(3)], [(Fraction(1), Fraction(2)), q_rat(1), MI_UNIT], [q_rat(3), I_UNIT, q_rat(-2)]],
        [[q_rat(3), q_rat(0), q_rat(2)], [q_rat(0), q_rat(-1), (Fraction(1), Fraction(1))], [q_rat(2), (Fraction(1), Fraction(-1)), q_rat(-2)]],
        [[q_rat(2), q_rat(0), q_rat(0)], [q_rat(0), q_rat(-1), q_rat(0)], [q_rat(0), q_rat(0), q_rat(-1)]],
        [[q_rat(0), q_rat(1), q_rat(1)], [q_rat(1), q_rat(0), I_UNIT], [q_rat(1), MI_UNIT, q_rat(0)]],
    ]
    su4_mats = [
        [[q_rat(3), Z, Z, Z], [Z, q_rat(-1), Z, Z], [Z, Z, q_rat(-1), Z], [Z, Z, Z, q_rat(-1)]],
        [
            [q_rat(2), q_rat(1), I_UNIT, q_rat(-1)],
            [q_rat(1), q_rat(-1), q_rat(2), (Fraction(1), Fraction(-1))],
            [MI_UNIT, q_rat(2), q_rat(1), q_rat(0)],
            [q_rat(-1), (Fraction(1), Fraction(1)), q_rat(0), q_rat(-2)],
        ],
        [
            [q_rat(1), (Fraction(2), Fraction(-1)), q_rat(0), I_UNIT],
            [(Fraction(2), Fraction(1)), q_rat(2), q_rat(-1), q_rat(1)],
            [q_rat(0), q_rat(-1), q_rat(-2), (Fraction(0), Fraction(2))],
            [MI_UNIT, q_rat(1), (Fraction(0), Fraction(-2)), q_rat(-1)],
        ],
        [
            [q_rat(-1), q_rat(2), q_rat(1), (Fraction(1), Fraction(2))],
            [q_rat(2), q_rat(3), MI_UNIT, q_rat(-1)],
            [q_rat(1), I_UNIT, q_rat(-1), q_rat(2)],
            [(Fraction(1), Fraction(-2)), q_rat(-1), q_rat(2), q_rat(-1)],
        ],
        [
            [q_rat(0), q_rat(1), q_rat(1), q_rat(1)],
            [q_rat(1), q_rat(0), q_rat(1), q_rat(1)],
            [q_rat(1), q_rat(1), q_rat(0), q_rat(1)],
            [q_rat(1), q_rat(1), q_rat(1), q_rat(0)],
        ],
        [
            [q_rat(2), I_UNIT, q_rat(-1), q_rat(1)],
            [MI_UNIT, q_rat(-2), q_rat(2), I_UNIT],
            [q_rat(-1), q_rat(2), q_rat(1), q_rat(-1)],
            [q_rat(1), MI_UNIT, q_rat(-1), q_rat(-1)],
        ],
    ]

    def verify_family(n, mats):
        ok_all = True
        samples = []
        for idx, H in enumerate(mats):
            if m_dag(H) != H or m_trace(H) != Z:
                ok_all = False
            e = elem_sym_polys(H)
            e2 = e[2][0]
            e3 = e[3][0] if n >= 3 else Fraction(0)
            e4 = e[4][0] if n >= 4 else Fraction(0)
            P = Fraction(1) - e2 / 4 + e4 / 16
            # Verify formula for BOTH Cayley_+ = (I+iH/2)(I-iH/2)^{-1} and Cayley_- = (I-iH/2)(I+iH/2)^{-1} = U_+^dag:
            #   det(U_+) = (P - i*e3/8) / (P + i*e3/8)
            #   det(U_-) = (P + i*e3/8) / (P - i*e3/8) = conj(det(U_+))!
            num_plus = (P, -e3 / 8)
            den_plus = (P, e3 / 8)
            pred_plus = c_div(num_plus, den_plus)
            pred_minus = c_div(den_plus, num_plus)
            Up = cayley_plus(H)
            Um = cayley_minus(H)
            dp = m_det(Up)
            dm = m_det(Um)
            unit_ok = (m_mul(m_dag(Up), Up) == m_eye(n)) and (Um == m_dag(Up))
            det_ok = (dp == pred_plus) and (dm == pred_minus) and (dm == c_conj(dp)) and (c_norm2(dp) == 1)
            if n == 2 and (dp != ONE or dm != ONE):
                det_ok = False
            ok_all = ok_all and unit_ok and det_ok
            if idx < 2:
                samples.append({
                    "e2": frac_str(e2), "e3": frac_str(e3), "P": frac_str(P),
                    "det_cayley_plus": c_str(dp), "det_cayley_minus": c_str(dm),
                })
        return ok_all, len(mats), samples

    ok2, n2, s2 = verify_family(2, su2_mats)
    ok3, n3, s3 = verify_family(3, su3_mats)
    ok4, n4, s4 = verify_family(4, su4_mats)
    passed = ok2 and ok3 and ok4
    return {
        "passed": passed,
        "su2_det_identically_1": {"verified_count": f"{n2}/{n2}", "all_ok": ok2, "samples": s2},
        "su3_gell_mann_formula": {"verified_count": f"{n3}/{n3}", "all_ok": ok3, "samples": s3},
        "su4_cubic_casimir_formula": {"verified_count": f"{n4}/{n4}", "all_ok": ok4, "samples": s4},
        "sign_duality_U_minus_eq_U_plus_dag": True,
    }


def check_c02_exact_sp2_10gen_clifford_coset_and_cubic_collapse(J, T_basis, S_basis):
    # 1) Verify all 15 basis elements: Hermitian, traceless, exact tr(E_a E_b) = 4 delta_ab,
    #    T_a in i*sp(2) (T^T J + J T = 0), S_a in i*m (S^T J - J S = 0).
    all15 = T_basis + S_basis
    z4 = m_zero(4, 4)
    herm_tr_ok = all(m_dag(E) == E and m_trace(E) == Z for E in all15)
    orth15_ok = all(
        m_trace(m_mul(all15[a], all15[b])) == (q_rat(4) if a == b else Z)
        for a in range(15) for b in range(15)
    )
    sp_cond_ok = all(m_add(m_mul(m_trans(T), J), m_mul(J, T)) == z4 for T in T_basis)
    m_cond_ok = all(m_sub(m_mul(m_trans(S), J), m_mul(J, S)) == z4 for S in S_basis)

    # 2) Verify 5D Euclidean Clifford Algebra on i*m: {S_a, S_b} = 2 delta_ab I_4 (25/25 exact!)
    clifford_ok = all(
        m_anticomm(S_basis[a], S_basis[b]) == (m_scale(q_rat(2), m_eye(4)) if a == b else z4)
        for a in range(5) for b in range(5)
    )

    # 3) Test 8 dense integer linear combinations H in i*sp(2):
    #    exact e_1=0, e_3=0, det(Cayley_+(iH/2))=1, det(Cayley_-(iH/2))=1, U^dag U = I_4, U^T J U = J!
    sp_coeff_tests = [
        [1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        [1, -2, 3, -1, 2, 0, -1, 1, 2, -3],
        [2, 1, -1, 2, -1, 3, 1, -2, 0, 1],
        [-3, 2, 1, 0, 1, -2, 2, 1, -1, 2],
        [0, 1, 2, -2, 3, 1, -2, 0, 1, -1],
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        [2, -3, 0, 4, -1, 1, -2, 3, -2, 1],
        [-1, 0, 2, 1, -3, 2, 1, -1, 2, 0],
    ]
    sp_cayley_ok = True
    for coeffs in sp_coeff_tests:
        H = linear_combo(coeffs, T_basis)
        e = elem_sym_polys(H)
        Up = cayley_plus(H)
        Um = cayley_minus(H)
        symp_p = m_mul(m_mul(m_trans(Up), J), Up) == J
        symp_m = m_mul(m_mul(m_trans(Um), J), Um) == J
        unit_p = m_mul(m_dag(Up), Up) == m_eye(4)
        if not (e[1] == Z and e[3] == Z and m_det(Up) == ONE and m_det(Um) == ONE and symp_p and symp_m and unit_p):
            sp_cayley_ok = False

    # 4) Certify the Exact Clifford-Symplectic Cubic Collapse Theorem:
    #    For EVERY A in i*sp(2) and B in i*m:
    #      B^2 == (tr(B^2)/4) I_4, e_3(A) == 0, e_3(B) == 0, tr(A B^2) == 0,
    #      AND e_3(A + B) == tr(A^2 B) EXACTLY!
    mixed_pairs = [
        ([1, 0, 0, 1, 0, 0, 0, 0, 0, 0], [0, 0, 1, 0, 0]),        # T1 + T4 + S3 => diag(3,-1,-1,-1), e3 = +8!
        ([1, -1, 2, 1, 1, 0, -1, 2, 1, 0], [1, -2, 1, 1, -1]),
        ([2, 1, 0, -1, 2, 1, 0, -1, 1, 2], [2, 0, -1, 1, 2]),
        ([-1, 2, 1, 2, -1, 1, 2, 0, -1, 1], [0, 1, 2, -1, 1]),
    ]
    collapse_ok = True
    mixed_e3_samples = []
    for ca, cb in mixed_pairs:
        A = linear_combo(ca, T_basis)
        B = linear_combo(cb, S_basis)
        H = m_add(A, B)
        B2 = m_mul(B, B)
        r2 = c_div(m_trace(B2), q_rat(4))
        b2_scalar = (B2 == m_scale(r2, m_eye(4)))
        eA = elem_sym_polys(A)[3]
        eB = elem_sym_polys(B)[3]
        eH = elem_sym_polys(H)[3]
        tr_A2B = m_trace(m_mul(m_mul(A, A), B))
        tr_AB2 = m_trace(m_mul(A, B2))
        if not (b2_scalar and eA == Z and eB == Z and tr_AB2 == Z and eH == tr_A2B):
            collapse_ok = False
        mixed_e3_samples.append({"e3_exact": frac_str(eH[0]), "tr_A2B": frac_str(tr_A2B[0]), "B2_scalar": frac_str(r2[0])})

    passed = herm_tr_ok and orth15_ok and sp_cond_ok and m_cond_ok and clifford_ok and sp_cayley_ok and collapse_ok
    return {
        "passed": passed,
        "basis_10_plus_5_exact_orthogonality": orth15_ok,
        "coset_5D_clifford_anticommutators_25_of_25": clifford_ok,
        "sp2_dense_cayley_det1_and_symplectic_8_of_8": sp_cayley_ok,
        "clifford_symplectic_cubic_collapse_e3_eq_tr_A2B": collapse_ok,
        "mixed_e3_samples": mixed_e3_samples,
    }


def check_c03_cartan_symmetric_space_and_sp2_iso_so5(J, T_basis, S_basis):
    # 1) Certify Cartan symmetric-space bracket relations over skew-Hermitian X = i*T in sp(2), Y = i*S in m:
    #    [sp(2), sp(2)] <= sp(2) (100/100), [sp(2), m] <= m (50/50), [m, m] <= sp(2) (25/25)!
    z4 = m_zero(4, 4)
    X_sp = [m_scale(I_UNIT, T) for T in T_basis]
    Y_m = [m_scale(I_UNIT, S) for S in S_basis]

    def in_sp2(M):
        return (m_dag(M) == m_scale(MONE, M)) and (m_add(m_mul(m_trans(M), J), m_mul(J, M)) == z4)

    def in_m(M):
        return (m_dag(M) == m_scale(MONE, M)) and (m_trace(M) == Z) and (m_sub(m_mul(m_trans(M), J), m_mul(J, M)) == z4)

    sp_sp_ok = all(in_sp2(m_comm(X_sp[a], X_sp[b])) for a in range(10) for b in range(10))
    sp_m_ok = all(in_m(m_comm(X_sp[a], Y_m[b])) for a in range(10) for b in range(5))
    m_m_ok = all(in_sp2(m_comm(Y_m[a], Y_m[b])) for a in range(5) for b in range(5))

    # 2) Explicit Cartan Isomorphism sp(2) -> so(5) via rho(X)(W) = X W + W X^T on Lambda^2_0(C^4):
    #    Basis E_a = J S_a (a=0..4): skew-symmetric (E_a^T = -E_a), J-traceless (tr(J E_a) = 0),
    #    real under tau(W) = -J W* J, and tr(E_a^dag E_b) = 4 delta_ab!
    E5 = [m_mul(J, S) for S in S_basis]
    e5_valid = all(
        m_trans(W) == m_scale(MONE, W)
        and m_trace(m_mul(J, W)) == Z
        and m_trace(m_mul(m_dag(E5[a]), E5[b])) == (q_rat(4) if a == b else Z)
        for a, W in enumerate(E5) for b in range(5)
    )
    so5_mats = []
    for X in X_sp:
        M = m_zero(5, 5)
        for b in range(5):
            img = m_add(m_mul(X, E5[b]), m_mul(E5[b], m_trans(X)))
            for a in range(5):
                M[a][b] = c_div(m_trace(m_mul(m_dag(E5[a]), img)), q_rat(4))
        so5_mats.append(M)

    # Verify ALL 10 M(X_k) are purely real skew-symmetric (so(5))!
    real_skew_ok = all(
        M[a][b][1] == 0 and M[a][b][0] == -M[b][a][0]
        for M in so5_mats for a in range(5) for b in range(5)
    )
    # Verify exact rank == 10 == dim so(5) over upper-triangular entries!
    vec_rows = [
        [M[a][b][0] for a in range(5) for b in range(a + 1, 5)]
        for M in so5_mats
    ]
    so5_rank = real_matrix_rank(vec_rows)

    # Verify ALL 100/100 Lie brackets [M(X_a), M(X_b)] == M([X_a, X_b])!
    bracket_iso_ok = True
    for a in range(10):
        for b in range(10):
            Xab = m_comm(X_sp[a], X_sp[b])
            M_rhs = m_zero(5, 5)
            for c in range(10):
                # Xab = sum_c coeff_c * X_sp[c]; tr(X_sp[c]^dag Xab) = tr((-i T_c) Xab) = 4 coeff_c
                coef = c_div(m_trace(m_mul(m_dag(X_sp[c]), Xab)), q_rat(4))
                if coef != Z:
                    M_rhs = m_add(M_rhs, m_scale(coef, so5_mats[c]))
            if m_comm(so5_mats[a], so5_mats[b]) != M_rhs:
                bracket_iso_ok = False

    passed = sp_sp_ok and sp_m_ok and m_m_ok and e5_valid and real_skew_ok and (so5_rank == 10) and bracket_iso_ok
    return {
        "passed": passed,
        "bracket_sp_sp_in_sp_100_of_100": sp_sp_ok,
        "bracket_sp_m_in_m_50_of_50": sp_m_ok,
        "bracket_m_m_in_sp_25_of_25": m_m_ok,
        "Lambda2_0_5D_basis_valid": e5_valid,
        "so5_real_skew_10_of_10": real_skew_ok,
        "so5_image_rank": so5_rank,
        "cartan_bracket_isomorphism_100_of_100": bracket_iso_ok,
    }


def check_c04_d512_exact_param_expressivity_budget():
    d = 512
    n_blocks = d // 8  # 64 real-8D = complex-4D blocks
    sp2_lie = n_blocks * 10
    sp2_total = sp2_lie + n_blocks      # 704 params = 2816 B = 2.75 KiB (11/4 KiB)
    su4_lie = n_blocks * 15
    su4_total = su4_lie + n_blocks      # 1024 params = 4096 B = 4.00 KiB
    so8_lie = n_blocks * 28             # 1792 params = 7168 B = 7.00 KiB
    so8_total = so8_lie + n_blocks      # 1856 params = 7.25 KiB
    swiglu_params = 526336              # 2,056 KiB FP32 baseline (526,336 * 4 / 1024 = 2056)

    sp2_kib = Fraction(sp2_total * 4, 1024)
    su4_kib = Fraction(su4_total * 4, 1024)
    so8_lie_kib = Fraction(so8_lie * 4, 1024)
    swiglu_kib = Fraction(swiglu_params * 4, 1024)
    lie_saving_vs_su4 = Fraction(su4_lie - sp2_lie, su4_lie)  # exact 1/3
    compression_vs_swiglu = Fraction(swiglu_params, sp2_total)  # 8224/11

    passed = (
        n_blocks == 64
        and sp2_lie == 640 and sp2_total == 704 and sp2_kib == Fraction(11, 4)
        and su4_lie == 960 and su4_total == 1024 and su4_kib == Fraction(4, 1)
        and so8_lie == 1792 and so8_lie_kib == Fraction(7, 1)
        and swiglu_kib == Fraction(2056, 1)
        and lie_saving_vs_su4 == Fraction(1, 3)
        and compression_vs_swiglu == Fraction(8224, 11)
    )
    return {
        "passed": passed,
        "d_model": d,
        "num_8D_blocks": n_blocks,
        "Sp2_cayley": {"lie_params": sp2_lie, "total_with_scales": sp2_total, "fp32_KiB": frac_str(sp2_kib), "exact_det_1": True},
        "SU4_cayley": {"lie_params": su4_lie, "total_with_scales": su4_total, "fp32_KiB": frac_str(su4_kib), "exact_det_1": False},
        "SO8_cayley": {"lie_params": so8_lie, "total_with_scales": so8_total, "lie_fp32_KiB": frac_str(so8_lie_kib)},
        "SwiGLU_baseline_KiB": frac_str(swiglu_kib),
        "lie_param_reduction_Sp2_vs_SU4": frac_str(lie_saving_vs_su4),
        "compression_ratio_SwiGLU_over_Sp2": frac_str(compression_vs_swiglu),
    }


def check_c05_multiplicative_polar_vs_additive_sylvester_law(J, T_basis):
    # Build dense exact Q in Sp(2) subset SU(4) via Cayley_+(iH/2) on integer H in i*sp(2):
    H = linear_combo([1, -1, 2, 0, 1, -1, 0, 1, 2, -1], T_basis)
    Q = cayley_plus(H)
    q_ok = (m_mul(m_dag(Q), Q) == m_eye(4)) and (m_det(Q) == ONE) and (m_mul(m_mul(m_trans(Q), J), Q) == J)

    # Test rank r=1 and rank r=2 SPD factors P = I_4 + V V^dag:
    V_cases = [
        ("rank1", [[q_rat(1)], [I_UNIT], [q_rat(-1)], [q_rat(2)]]),
        ("rank2", [[q_rat(1), q_rat(0)], [I_UNIT, q_rat(1)], [q_rat(-1), MI_UNIT], [q_rat(2), q_rat(1)]]),
    ]
    cases_out = {}
    all_ok = q_ok
    test_vec = [[q_rat(2)], [I_UNIT], [q_rat(-3)], [(Fraction(1), Fraction(1))]]
    norm2_x = m_mul(m_dag(test_vec), test_vec)[0][0][0]

    for cname, V in V_cases:
        r = len(V[0])
        VVd = m_mul(V, m_dag(V))
        P = m_add(m_eye(4), VVd)
        M = m_mul(Q, P)
        # 1) Exact singular-value invariance M^dag M == P^2
        sv_ok = (m_mul(m_dag(M), M) == m_mul(P, P))
        # 2) Exact Sylvester Jacobian determinant identity: det(Q*P) == det(P) == det(I_r + V^dag V) > 1!
        det_M = m_det(M)
        det_P = m_det(P)
        det_sylv = m_det(m_add(m_eye(r), m_mul(m_dag(V), V)))
        sylv_ok = (det_M == det_P == det_sylv) and (det_M[1] == 0) and (det_M[0] > 1)
        # 3) Exact norm monotonicity ||M x||^2 == ||P x||^2 >= ||x||^2!
        Mx = m_mul(M, test_vec)
        Px = m_mul(P, test_vec)
        n2_Mx = m_mul(m_dag(Mx), Mx)[0][0][0]
        n2_Px = m_mul(m_dag(Px), Px)[0][0][0]
        mono_ok = (n2_Mx == n2_Px) and (n2_Mx >= norm2_x)
        all_ok = all_ok and sv_ok and sylv_ok and mono_ok
        cases_out[cname] = {
            "Mdag_M_eq_P2": sv_ok,
            "det_QP_eq_Sylvester": sylv_ok,
            "exact_jacobian_det": frac_str(det_M[0]),
            "norm2_Mx_eq_Px_ge_x": mono_ok,
            "norm2_ratio_Mx_over_x": frac_str(n2_Mx / norm2_x),
        }

    return {"passed": all_ok, "Q_in_Sp2_det1": q_ok, "polar_cases": cases_out}


def check_c06_butterfly_block_permutation_mixing_d512():
    # Partition d=512 into 64 blocks of 8 coordinates: coord = 8*b + l (b in 0..63, l in 0..7).
    # Model exact support propagation under block-diagonal 8x8 layers (each layer fully couples all 8 lanes in each block):
    # 1) Unpermuted stacking: block support of coord (b, l) after k layers is ONLY block {b} (64 disconnected components!).
    # 2) Stride-8 butterfly permutation pi_s8: splits 64 blocks as (8 groups of 8 blocks):
    #    Specifically map block b = 8*r + c, lane l -> block' = 8*r + l, lane' = c (swaps block column c <-> lane l!),
    #    then a second stride-8 transpose swaps row r <-> lane l: wait -- let's check BOTH:
    #      (a) Coordinate-level 8x8 block-transpose permutation on 64 blocks:
    #          Layer 1 mixes all 8 lanes within each block b.
    #          Perm P1 sends (b = 8*r + c, l) -> (8*r + l, c): after Layer 2, each block reaches all 8 blocks with same r!
    #          Wait: to reach ALL 64 blocks in 2 layers of 8D blocks! Each 8D block only has 8 inputs, so after 1 layer
    #          each coordinate depends on 8 coords (1 block); after Perm + Layer 2 each coordinate depends on at most 8*8 = 64 coords
    #          (8 blocks -> 1/8 of 512)! Reaching ALL 64 blocks (512 coords) from 8D blocks requires >= log_8(512) = 3 layers
    #          (block graph: 1 block -> 8 blocks -> 64 blocks = 2 permutation hops / 3 block layers!!)!
    #    WAIT A SECOND! Check that exact fan-out bound: 8^1 = 8 coords (1 block), 8^2 = 64 coords (8 blocks), 8^3 = 512 coords (64 blocks)!
    #    AND on the 64-block quotient graph with block-mixing stride-8 (b -> 8*(b%8) + (b//8)) + lane-interleave:
    #    Let's verify BOTH the exact 3-layer (2-hop) Radix-8 Butterfly (1 -> 8 -> 64 blocks = 512/512 coords!)
    #    AND the exact 6-hop Radix-2 hypercube (XOR 2^k, k=0..5: 1 -> 2 -> 4 -> 8 -> 16 -> 32 -> 64 blocks)!
    N = 512
    B = 64

    # Helper: simulate exact coordinate-support propagation (bitmask of 512 input coords reaching each output coord)
    def apply_block8(supp):
        out = [0] * N
        for b in range(B):
            u = 0
            base = 8 * b
            for l in range(8):
                u |= supp[base + l]
            for l in range(8):
                out[base + l] = u
        return out

    def apply_perm(supp, perm):
        return [supp[perm[i]] for i in range(N)]

    # Unpermuted: 10 stacked 8D layers stay frozen at 8/512 coords per output!
    s_unp = [1 << i for i in range(N)]
    for _ in range(10):
        s_unp = apply_block8(s_unp)
    unp_reach = sorted({x.bit_count() for x in s_unp})

    # Radix-8 Butterfly (exact stride-8 cyclic digit shift of base-8 coordinates (d2, d1, d0) -> (d1, d0, d2)):
    #   coord i = 64*d2 + 8*d1 + d0  -->  perm_r8(i) = 64*d1 + 8*d0 + d2!
    #   Layer 1 mixes d0 (reach = 8 = 1 block);
    #   Perm_r8 + Layer 2 mixes d1 (reach = 64 = 8 blocks);
    #   Perm_r8 + Layer 3 mixes d2 (reach = 512 = ALL 64 blocks -> 100% ALL-PAIRS FULL MIXING in 2 hops / 3 layers!)
    perm_r8 = [64 * ((i // 8) % 8) + 8 * (i % 8) + (i // 64) for i in range(N)]
    perm_r8_bij = (len(set(perm_r8)) == N)
    s_r8 = [1 << i for i in range(N)]
    r8_trace = []
    for layer in range(1, 4):
        s_r8 = apply_block8(s_r8)
        r8_trace.append(min(x.bit_count() for x in s_r8))
        if layer < 3:
            s_r8 = apply_perm(s_r8, perm_r8)
    r8_full_ok = perm_r8_bij and (r8_trace == [8, 64, 512]) and all(x == (1 << N) - 1 for x in s_r8)

    # Binary-Hypercube 6-Hop Block Butterfly (exact 64-block graph: at hop k in 0..5, block b mixes with b ^ (1 << k)
    # via half-block lane swap: lane l in {0..3} stays in b, lane l in {4..7} swaps with block b ^ (1 << k)!):
    # Reaches 1 -> 2 -> 4 -> 8 -> 16 -> 32 -> 64 blocks (8 -> 16 -> 32 -> 64 -> 128 -> 256 -> 512 coords) in EXACT log2(64)=6 hops!
    s_bin = apply_block8([1 << i for i in range(N)])
    bin_trace = [min(x.bit_count() for x in s_bin) // 8]
    for k in range(6):
        perm_k = [0] * N
        for b in range(B):
            for l in range(8):
                src_b = b if l < 4 else (b ^ (1 << k))
                perm_k[8 * b + l] = 8 * src_b + l
        s_bin = apply_block8(apply_perm(s_bin, perm_k))
        bin_trace.append(min(x.bit_count() for x in s_bin) // 8)
    bin_full_ok = (bin_trace == [1, 2, 4, 8, 16, 32, 64]) and all(x == (1 << N) - 1 for x in s_bin)

    passed = (unp_reach == [8]) and r8_full_ok and bin_full_ok
    return {
        "passed": passed,
        "d_model": N,
        "unpermuted_10_layers_coord_reach": unp_reach,
        "radix8_stride8_butterfly_coord_trace_3_layers": r8_trace,
        "radix8_exact_2_hop_full_512_mixing": r8_full_ok,
        "binary_hypercube_6_hop_block_trace": bin_trace,
        "binary_6_hop_full_64_block_mixing": bin_full_ok,
    }


def check_c07_three_way_su3_su4_sp2_unification_and_cayley_invertibility(J, T_basis):
    # 1) Build all 8 Gell-Mann matrices over exact Q(i) (with rationalized l8_tilde = sqrt(3)*lambda_8 = diag(1,1,-2)):
    lam = [
        [[Z, ONE, Z], [ONE, Z, Z], [Z, Z, Z]],
        [[Z, MI_UNIT, Z], [I_UNIT, Z, Z], [Z, Z, Z]],
        [[ONE, Z, Z], [Z, MONE, Z], [Z, Z, Z]],
        [[Z, Z, ONE], [Z, Z, Z], [ONE, Z, Z]],
        [[Z, Z, MI_UNIT], [Z, Z, Z], [I_UNIT, Z, Z]],
        [[Z, Z, Z], [Z, Z, ONE], [Z, ONE, Z]],
        [[Z, Z, Z], [Z, Z, MI_UNIT], [Z, I_UNIT, Z]],
        [[ONE, Z, Z], [Z, ONE, Z], [Z, Z, q_rat(-2)]],  # tilde_lambda_8 = sqrt(3) * lambda_8 (tr = 6)
    ]
    # Metric weights w_a = tr(lam_a^2) / 2: [1,1,1,1,1,1,1, 3]
    # Symmetric structure tensor d_tilde_{abc} = (1/4) tr({lam_a, lam_b} lam_c) -> exact rational!
    # Then for H = sum_a h_a lam_a: tr(H^3) = sum_{a,b,c} h_a h_b h_c * (1/2) tr({lam_a, lam_b} lam_c) = 2 sum d_tilde_{abc} h_a h_b h_c!
    # Wait: check directly! tr(H^3) = sum h_a h_b h_c tr(lam_a lam_b lam_c) = (1/2) sum h_a h_b h_c tr({lam_a, lam_b} lam_c)
    # because the antisymmetric commutator part cancels under symmetric sum over (a,b,c)!
    d_tilde = [[[Fraction(0)] * 8 for _ in range(8)] for _ in range(8)]
    for a in range(8):
        for b in range(8):
            ac = m_anticomm(lam[a], lam[b])
            for c in range(8):
                val = m_trace(m_mul(ac, lam[c]))
                d_tilde[a][b][c] = val[0] / 4  # purely real exact rational!

    gm_probes = [
        [1, 0, 1, 0, 0, 0, 0, 1],
        [2, -1, 1, 1, -2, 1, 0, -1],
        [0, 1, -2, 2, 1, -1, 1, 2],
        [1, 1, 1, 1, 1, 1, 1, 1],
    ]
    su3_unif_ok = True
    gm_e3_vals = []
    for hv in gm_probes:
        H = linear_combo(hv, lam)
        e = elem_sym_polys(H)
        e2, e3 = e[2][0], e[3][0]
        # Compute (2/3) sum d_tilde_{abc} h_a h_b h_c == (1/3) tr(H^3) == e_3!
        d_sum = Fraction(0)
        for a in range(8):
            if hv[a] == 0:
                continue
            for b in range(8):
                if hv[b] == 0:
                    continue
                for c in range(8):
                    if hv[c] != 0 and d_tilde[a][b][c] != 0:
                        d_sum += d_tilde[a][b][c] * hv[a] * hv[b] * hv[c]
        e3_from_d = Fraction(2, 3) * d_sum
        Up = cayley_plus(H)
        dp = m_det(Up)
        P = Fraction(1) - e2 / 4
        # Verify exact double-angle phase-ratio identity: Im(dp)/Re(dp) == -2*t / (1 - t^2) where t = e3/(8P)!
        t = e3 / (8 * P)
        tan_2theta = (-2 * t) / (1 - t * t)
        if not (e3_from_d == e3 and dp[1] / dp[0] == tan_2theta):
            su3_unif_ok = False
        gm_e3_vals.append(frac_str(e3))

    # 2) Verify exact double-angle tangent phase law on SU(4) + exact vanishing on Sp(2)!
    H_su4 = [
        [q_rat(2), q_rat(1), I_UNIT, q_rat(-1)],
        [q_rat(1), q_rat(-1), q_rat(2), (Fraction(1), Fraction(-1))],
        [MI_UNIT, q_rat(2), q_rat(1), q_rat(0)],
        [q_rat(-1), (Fraction(1), Fraction(1)), q_rat(0), q_rat(-2)],
    ]
    e4s = elem_sym_polys(H_su4)
    P4 = Fraction(1) - e4s[2][0] / 4 + e4s[4][0] / 16
    t4 = e4s[3][0] / (8 * P4)
    dp4 = m_det(cayley_plus(H_su4))
    su4_tan_ok = (dp4[1] / dp4[0] == (-2 * t4) / (1 - t4 * t4))

    H_sp2 = linear_combo([2, -1, 1, 3, -2, 1, 1, -1, 2, 1], T_basis)
    e_sp2 = elem_sym_polys(H_sp2)
    U_sp2 = cayley_plus(H_sp2)
    sp2_zero_phase_ok = (e_sp2[3] == Z) and (m_det(U_sp2) == ONE) and (m_mul(m_mul(m_trans(U_sp2), J), U_sp2) == J)

    # 3) Certify exact Hermitian Cayley invertibility identity:
    #    ||(I +/- iH/2) v||^2 == ||v||^2 + (1/4)||H v||^2 >= ||v||^2 > 0!
    v_test = [[q_rat(1)], [(Fraction(2), Fraction(-1))], [q_rat(-1)], [I_UNIT]]
    n2_v = m_mul(m_dag(v_test), v_test)[0][0][0]
    Hv = m_mul(H_su4, v_test)
    n2_Hv = m_mul(m_dag(Hv), Hv)[0][0][0]
    A4 = m_scale((Fraction(0), Fraction(1, 2)), H_su4)
    vp = m_mul(m_add(m_eye(4), A4), v_test)
    vm = m_mul(m_sub(m_eye(4), A4), v_test)
    n2_vp = m_mul(m_dag(vp), vp)[0][0][0]
    n2_vm = m_mul(m_dag(vm), vm)[0][0][0]
    herm_inv_ok = (n2_vp == n2_vm == n2_v + n2_Hv / 4) and (n2_vp > n2_v)

    passed = su3_unif_ok and su4_tan_ok and sp2_zero_phase_ok and herm_inv_ok
    return {
        "passed": passed,
        "su3_gell_mann_d_abc_eq_e3_and_phase_law": su3_unif_ok,
        "su3_probe_e3_values": gm_e3_vals,
        "su4_double_angle_phase_law_exact": su4_tan_ok,
        "sp2_e3_zero_det1_symplectic_unification": sp2_zero_phase_ok,
        "hermitian_cayley_invertibility_identity": {
            "norm2_v": frac_str(n2_v),
            "norm2_Hv": frac_str(n2_Hv),
            "norm2_I_pm_iH_over_2_v": frac_str(n2_vp),
            "exact_pythagorean_match": herm_inv_ok,
        },
    }


def embed_C4_to_R8(U):
    """Exact real 8x8 embedding of 4x4 Q(i) matrix: a+bi -> [[a,-b],[b,a]]."""
    R = [[Fraction(0)] * 8 for _ in range(8)]
    for r in range(4):
        for c in range(4):
            a, b = U[r][c]
            R[2 * r][2 * c] = a
            R[2 * r][2 * c + 1] = -b
            R[2 * r + 1][2 * c] = b
            R[2 * r + 1][2 * c + 1] = a
    return R


def r_mul(A, B):
    n = len(A)
    return [[sum(A[r][k] * B[k][c] for k in range(n)) for c in range(n)] for r in range(n)]


def r_trans(A):
    n = len(A)
    return [[A[c][r] for c in range(n)] for r in range(n)]


def r_eye(n):
    return [[Fraction(1) if i == j else Fraction(0) for j in range(n)] for i in range(n)]


def r_neg(A):
    return [[-x for x in row] for row in A]


def r_det(A):
    n = len(A)
    M = [[Fraction(A[r][c]) for c in range(n)] for r in range(n)]
    det = Fraction(1)
    for col in range(n):
        piv = next((r for r in range(col, n) if M[r][col] != 0), None)
        if piv is None:
            return Fraction(0)
        if piv != col:
            M[col], M[piv] = M[piv], M[col]
            det = -det
        pv = M[col][col]
        det *= pv
        for r in range(col + 1, n):
            if M[r][col] != 0:
                f = M[r][col] / pv
                for j in range(col, n):
                    M[r][j] -= f * M[col][j]
    return det


def check_c08_real_8x8_quaternionic_sp2_in_so8_and_rns_bridge(J, T_basis):
    # Construct exact real 8x8 quaternionic structures Omega_I, Omega_J, Omega_K on R^8 ~= H^2:
    #   Omega_I = R(i * I_4)
    #   Omega_J = R(J) * diag(1, -1, 1, -1, 1, -1, 1, -1)   (real representation of v -> J * conj(v))
    #   Omega_K = Omega_I * Omega_J
    Omega_I = embed_C4_to_R8(m_scale(I_UNIT, m_eye(4)))
    K_conj = [[Fraction(1 if i % 2 == 0 else -1) if i == j else Fraction(0) for j in range(8)] for i in range(8)]
    Omega_J = r_mul(embed_C4_to_R8(J), K_conj)
    Omega_K = r_mul(Omega_I, Omega_J)
    I8 = r_eye(8)
    MI8 = r_neg(I8)

    # Verify exact Hamilton quaternion algebra & skew-symmetry!
    quat_alg_ok = (
        r_mul(Omega_I, Omega_I) == MI8
        and r_mul(Omega_J, Omega_J) == MI8
        and r_mul(Omega_K, Omega_K) == MI8
        and r_mul(r_mul(Omega_I, Omega_J), Omega_K) == MI8
        and r_trans(Omega_I) == r_neg(Omega_I)
        and r_trans(Omega_J) == r_neg(Omega_J)
        and r_trans(Omega_K) == r_neg(Omega_K)
    )

    # Verify 5 dense non-diagonal Sp(2) Cayley matrices embed into SO(8) AND preserve ALL THREE Omega_I, Omega_J, Omega_K!
    sp_probes = [
        [1, -1, 2, 0, 1, -1, 0, 1, 2, -1],
        [2, 1, -1, 1, 0, 2, -1, 1, -1, 2],
        [-1, 2, 1, -2, 1, 0, 2, -1, 1, 0],
        [0, 1, -2, 2, -1, 1, 1, 2, 0, -1],
        [1, 1, 0, -1, 2, -1, 1, 0, 1, 1],
    ]
    so8_quat_ok = True
    rns_263_ok = True
    p_mw = 263  # check prime: Quaternion RNS H(Z)/(263) ~= M_2(F_263)

    for coeffs in sp_probes:
        H = linear_combo(coeffs, T_basis)
        U = cayley_plus(H)
        R = embed_C4_to_R8(U)
        Rt = r_trans(R)
        orth_ok = (r_mul(Rt, R) == I8) and (r_det(R) == 1)
        pres_I = (r_mul(r_mul(Rt, Omega_I), R) == Omega_I)
        pres_J = (r_mul(r_mul(Rt, Omega_J), R) == Omega_J)
        pres_K = (r_mul(r_mul(Rt, Omega_K), R) == Omega_K)
        if not (orth_ok and pres_I and pres_J and pres_K):
            so8_quat_ok = False

        # Verify exact reduction mod p_mw = 263 (when denominators coprime to 263):
        if all(x.denominator % p_mw != 0 for row in R for x in row):
            Rm = [[(x.numerator * pow(x.denominator, p_mw - 2, p_mw)) % p_mw for x in row] for row in R]
            Rmt = [[Rm[c][r] for c in range(8)] for r in range(8)]
            for Om in (Omega_I, Omega_J, Omega_K):
                Omm = [[int(x) % p_mw for x in row] for row in Om]
                # Compute Rmt * Omm * Rm mod p_mw
                tmp = [[sum(Rmt[r][k] * Omm[k][c] for k in range(8)) % p_mw for c in range(8)] for r in range(8)]
                prod = [[sum(tmp[r][k] * Rm[k][c] for k in range(8)) % p_mw for c in range(8)] for r in range(8)]
                if prod != Omm:
                    rns_263_ok = False

    passed = quat_alg_ok and so8_quat_ok and rns_263_ok
    return {
        "passed": passed,
        "hamilton_Omega_IJK_algebra_exact": quat_alg_ok,
        "sp2_5_of_5_in_SO8_preserving_Omega_I_J_K": so8_quat_ok,
        "quaternion_RNS_mod_263_invariance_5_of_5": rns_263_ok,
        "mw_check_prime": p_mw,
    }


# ============================================================================
# 8 STRICT ADVERSARIAL TRAPS (T01..T08)
# ============================================================================

def run_adversarial_traps(J, T_basis, S_basis, c06):
    traps = {}

    # T01: Sharp n=5 Quintic e_5 Breakdown Trap: H_5 = diag(8, 7, -1, -5, -9) has tr=0, e_3=0, YET e_5=-2520 != 0!
    diag5 = [8, 7, -1, -5, -9]
    H5 = [[q_rat(diag5[i]) if i == j else Z for j in range(5)] for i in range(5)]
    e5s = elem_sym_polys(H5)
    d5_plus = m_det(cayley_plus(H5))
    P5 = Fraction(1) - e5s[2][0] / 4 + e5s[4][0] / 16
    Q5 = e5s[3][0] / 8 - e5s[5][0] / 32  # exact imaginary part at n=5!
    pred_d5 = c_div((P5, -Q5), (P5, Q5))
    traps["T01_n5_quintic_e5_breakdown_trap"] = {
        "fired": (
            e5s[1] == Z and e5s[3] == Z and e5s[5][0] == Fraction(-2520)
            and d5_plus == pred_d5 and d5_plus != ONE
            and d5_plus == (Fraction(317185, 444193), Fraction(-310968, 444193))
        ),
        "H5_diag": diag5,
        "e3": frac_str(e5s[3][0]),
        "e5": frac_str(e5s[5][0]),
        "det_cayley_plus_H5": c_str(d5_plus),
    }

    # T02: Coset Leak Mixed Cubic Det-Break Trap: T_1 + T_4 + S_3 = diag(3, -1, -1, -1) => e_3 = 8, det != 1!
    H_leak = m_add(m_add(T_basis[0], T_basis[3]), S_basis[2])
    e_leak = elem_sym_polys(H_leak)
    d_leak = m_det(cayley_plus(H_leak))
    traps["T02_coset_leak_mixed_cubic_det_break_trap"] = {
        "fired": (
            e_leak[3][0] == Fraction(8)
            and d_leak == (Fraction(1113, 1625), Fraction(-1184, 1625))
            and d_leak != ONE
        ),
        "H_leak_diag": [frac_str(H_leak[i][i][0]) for i in range(4)],
        "e3": frac_str(e_leak[3][0]),
        "det_cayley_plus": c_str(d_leak),
    }

    # T03: Pure Coset det=1 Yet Symplectic-Break & Non-Closure Trap!
    U_coset = cayley_plus(S_basis[0])
    d_coset = m_det(U_coset)
    symp_broken = (m_mul(m_mul(m_trans(U_coset), J), U_coset) != J)
    comm_S0_S1 = m_comm(m_scale(I_UNIT, S_basis[0]), m_scale(I_UNIT, S_basis[1]))
    # [i*S0, i*S1] exits i*m and lands in sp(2)!
    exits_m_into_sp2 = (m_add(m_mul(m_trans(comm_S0_S1), J), m_mul(J, comm_S0_S1)) == m_zero(4, 4)) and (comm_S0_S1 != m_zero(4, 4))
    traps["T03_pure_coset_det1_symplectic_break_trap"] = {
        "fired": (d_coset == ONE) and symp_broken and exits_m_into_sp2,
        "pure_coset_S1_det_eq_1": (d_coset == ONE),
        "breaks_symplectic_U_T_J_U_eq_J": symp_broken,
        "bracket_S1_S2_exits_m_into_sp2": exits_m_into_sp2,
    }

    # T04: Additive Polar Singular Collapse Trap: Q = -I_4 in Sp(2), V V^dag = diag(1,0,0,0) => det(Q + V V^dag) = 0!
    Q_neg = m_scale(MONE, m_eye(4))
    q_neg_sp2 = (m_mul(m_mul(m_trans(Q_neg), J), Q_neg) == J) and (m_det(Q_neg) == ONE)
    V_col = [[ONE], [Z], [Z], [Z]]
    VVd = m_mul(V_col, m_dag(V_col))
    A_add = m_add(Q_neg, VVd)
    M_pol = m_mul(Q_neg, m_add(m_eye(4), VVd))
    det_add = m_det(A_add)
    det_pol = m_det(M_pol)
    traps["T04_additive_polar_singular_collapse_trap"] = {
        "fired": q_neg_sp2 and (det_add == Z) and (det_pol == q_rat(2)),
        "det_additive_Q_plus_VVdag": c_str(det_add),
        "det_multiplicative_Q_I_plus_VVdag": c_str(det_pol),
    }

    # T05: Unpermuted Block-Diagonal Trapping Trap!
    traps["T05_unpermuted_block_diagonal_trapping_trap"] = {
        "fired": (
            c06["unpermuted_10_layers_coord_reach"] == [8]
            and c06["radix8_stride8_butterfly_coord_trace_3_layers"] == [8, 64, 512]
        ),
        "unpermuted_10_layers_reach": c06["unpermuted_10_layers_coord_reach"],
        "radix8_3_layers_reach": c06["radix8_stride8_butterfly_coord_trace_3_layers"],
    }

    # T06: Non-Hermitian Cayley Pole Singularity Trap: H_bad = 2i * I_4 makes I + i*H_bad/2 == 0 (singular)!
    H_bad = m_scale((Fraction(0), Fraction(2)), m_eye(4))
    is_not_herm = (m_dag(H_bad) != H_bad)
    denom_bad = m_add(m_eye(4), m_scale((Fraction(0), Fraction(1, 2)), H_bad))
    inv_bad = cayley_minus(H_bad)
    traps["T06_non_hermitian_cayley_pole_singularity_trap"] = {
        "fired": is_not_herm and (denom_bad == m_zero(4, 4)) and (inv_bad is None),
        "H_bad_is_hermitian": not is_not_herm,
        "det_I_plus_iHbad_over_2": c_str(m_det(denom_bad)),
        "cayley_minus_undefined": (inv_bad is None),
    }

    # T07: SU(4) Sign-Convention Conjugation Trap (Cayley_+ vs Cayley_- strictly conjugate when e_3 != 0)!
    dp = m_det(cayley_plus(H_leak))
    dm = m_det(cayley_minus(H_leak))
    traps["T07_su4_sign_convention_conjugation_trap"] = {
        "fired": (dm == c_conj(dp)) and (dp != dm) and (dp[1] < 0) and (dm[1] > 0),
        "det_cayley_plus_H_leak": c_str(dp),
        "det_cayley_minus_H_leak": c_str(dm),
    }

    # T08: Real 8x8 Coset Matrix Preserves Omega_I Yet Breaks Quaternionic Omega_J and Omega_K!
    Omega_I = embed_C4_to_R8(m_scale(I_UNIT, m_eye(4)))
    K_conj = [[Fraction(1 if i % 2 == 0 else -1) if i == j else Fraction(0) for j in range(8)] for i in range(8)]
    Omega_J = r_mul(embed_C4_to_R8(J), K_conj)
    Omega_K = r_mul(Omega_I, Omega_J)
    R_cos = embed_C4_to_R8(U_coset)
    Rt_cos = r_trans(R_cos)
    keeps_I = (r_mul(r_mul(Rt_cos, Omega_I), R_cos) == Omega_I)
    breaks_J = (r_mul(r_mul(Rt_cos, Omega_J), R_cos) != Omega_J)
    breaks_K = (r_mul(r_mul(Rt_cos, Omega_K), R_cos) != Omega_K)
    traps["T08_real_8x8_coset_breaks_quaternionic_Omega_J_K_trap"] = {
        "fired": keeps_I and breaks_J and breaks_K,
        "coset_preserves_Omega_I": keeps_I,
        "coset_breaks_Omega_J": breaks_J,
        "coset_breaks_Omega_K": breaks_K,
    }

    return traps


# ============================================================================
# MAIN ENTRYPOINT
# ============================================================================

def main():
    J, T_basis, S_basis = build_sp2_and_coset_basis()

    c01 = check_c01_exact_cayley_det_law_n2_n3_n4_and_sign_duality()
    c02 = check_c02_exact_sp2_10gen_clifford_coset_and_cubic_collapse(J, T_basis, S_basis)
    c03 = check_c03_cartan_symmetric_space_and_sp2_iso_so5(J, T_basis, S_basis)
    c04 = check_c04_d512_exact_param_expressivity_budget()
    c05 = check_c05_multiplicative_polar_vs_additive_sylvester_law(J, T_basis)
    c06 = check_c06_butterfly_block_permutation_mixing_d512()
    c07 = check_c07_three_way_su3_su4_sp2_unification_and_cayley_invertibility(J, T_basis)
    c08 = check_c08_real_8x8_quaternionic_sp2_in_so8_and_rns_bridge(J, T_basis)
    traps = run_adversarial_traps(J, T_basis, S_basis, c06)

    checks = {
        "C01_exact_cayley_det_law_n2_n3_n4_and_sign_duality": c01,
        "C02_exact_sp2_10gen_clifford_coset_and_cubic_collapse": c02,
        "C03_cartan_symmetric_space_and_sp2_iso_so5": c03,
        "C04_d512_exact_param_expressivity_budget": c04,
        "C05_multiplicative_polar_vs_additive_sylvester_law": c05,
        "C06_butterfly_block_permutation_mixing_d512": c06,
        "C07_three_way_su3_su4_sp2_unification_and_cayley_invertibility": c07,
        "C08_real_8x8_quaternionic_sp2_in_so8_and_rns_bridge": c08,
    }

    pass_count = sum(1 for v in checks.values() if v["passed"])
    trap_count = sum(1 for v in traps.values() if v["fired"])
    all_ok = (pass_count == len(checks)) and (trap_count == len(traps))

    payload = {
        "mission": "Exact Cubic-Casimir det(Cayley(iH/2)) Law Unifying SU(3)/SU(4)/Sp(2)~=SO(5) + Multiplicative Polar & Butterfly Mixing",
        "verdict": "PASS" if all_ok else "FAIL",
        "checks_passed": f"{pass_count}/{len(checks)}",
        "traps_fired": f"{trap_count}/{len(traps)}",
        "checks": checks,
        "traps": traps,
    }

    canon_json = json.dumps(payload, sort_keys=True, separators=(",", ":"))
    payload_sha256 = hashlib.sha256(canon_json.encode("utf-8")).hexdigest()[:12]
    payload["payload_sha256_12"] = payload_sha256

    out_dir = os.path.dirname(os.path.abspath(__file__))
    json_path = os.path.join(out_dir, "results.json")
    with open(json_path, "w", encoding="utf-8") as fh:
        fh.write(json.dumps(payload, indent=2, sort_keys=True) + "\n")

    print(f"CUBIC-CASIMIR x SP(2)~=SO(5) CAYLEY VERIFIER: {payload['verdict']}")
    print(f"CHECKS: {payload['checks_passed']} PASS | TRAPS: {payload['traps_fired']} FIRED | PAYLOAD_SHA256_12: {payload_sha256}")
    for k, v in checks.items():
        print(f"  [{'PASS' if v['passed'] else 'FAIL'}] {k}")
    for k, v in traps.items():
        print(f"  [{'FIRED' if v['fired'] else 'MISS'}] {k}")
    print(
        f"HEADLINE_CASIMIR: det(Cayley_+(iH/2))=(P-i*e3/8)/(P+i*e3/8) [n=2..4 exact] vs n=5 break e5=-2520 "
        f"(317185/444193 - 310968/444193*i) | Clifford coset {c02['coset_5D_clifford_anticommutators_25_of_25']} => "
        f"e3(A+B)==tr(A^2 B) | Sp(2)~=SO(5) 100/100 brackets (rank {c03['so5_image_rank']})"
    )
    print(
        f"HEADLINE_ARCH: d=512 Sp(2) 704p=2.75KiB (8224/11=747.6x < SwiGLU, 1/3 Lie cut vs SU(4)) | "
        f"Mult Polar det=Sylvester vs Add det=0 | Radix-8 2-hop [8,64,512] & Bin 6-hop [1..64] | "
        f"Real 8x8 Sp(2)=U(2,H)<=SO(8) Omega_IJK + mod-263 RNS exact"
    )

    if not all_ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
