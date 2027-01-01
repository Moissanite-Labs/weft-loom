#!/usr/bin/env python3
"""Self-contained exact stdlib (int + fractions.Fraction) R4 verifier for:
  studies/tree-resolvent-lcm-surgery-swiglu/

Zero floating-point arithmetic, zero bare assert statements, deterministic canonical JSON output.
"""
from __future__ import annotations

from fractions import Fraction
import hashlib
import json
import sys


def frac_str(x: Fraction) -> str:
    return f"{x.numerator}/{x.denominator}" if x.denominator != 1 else str(x.numerator)


def mat_mul(A: list[list[Fraction]], B: list[list[Fraction]]) -> list[list[Fraction]]:
    m, k, n = len(A), len(B), len(B[0])
    return [[sum((A[i][r] * B[r][j] for r in range(k)), Fraction(0)) for j in range(n)] for i in range(m)]


def mat_T(A: list[list[Fraction]]) -> list[list[Fraction]]:
    return [[A[i][j] for i in range(len(A))] for j in range(len(A[0]))]


def mat_add(A: list[list[Fraction]], B: list[list[Fraction]], scale_b: Fraction = Fraction(1)) -> list[list[Fraction]]:
    return [[A[i][j] + scale_b * B[i][j] for j in range(len(A[0]))] for i in range(len(A))]


def mat_eye(n: int) -> list[list[Fraction]]:
    return [[Fraction(1 if i == j else 0) for j in range(n)] for i in range(n)]


def mat_inv_and_det(A: list[list[Fraction]]) -> tuple[list[list[Fraction]] | None, Fraction]:
    n = len(A)
    M = [row[:] + [Fraction(1 if i == j else 0) for j in range(n)] for i, row in enumerate(A)]
    det = Fraction(1)
    for col in range(n):
        piv = None
        for r in range(col, n):
            if M[r][col] != 0:
                piv = r
                break
        if piv is None:
            return None, Fraction(0)
        if piv != col:
            M[col], M[piv] = M[piv], M[col]
            det = -det
        pv = M[col][col]
        det *= pv
        M[col] = [x / pv for x in M[col]]
        for r in range(n):
            if r != col and M[r][col] != 0:
                fac = M[r][col]
                M[r] = [M[r][c] - fac * M[col][c] for c in range(2 * n)]
    return [row[n:] for row in M], det


def mat_det(A: list[list[Fraction]]) -> Fraction:
    _, d = mat_inv_and_det(A)
    return d


def sylvester_minors(A: list[list[Fraction]]) -> list[Fraction]:
    return [mat_det([row[:k] for row in A[:k]]) for k in range(1, len(A) + 1)]


def mat_frob_sq(A: list[list[Fraction]]) -> Fraction:
    return sum((x * x for row in A for x in row), Fraction(0))


def build_tree_blocks_conjugated(L: int, f_fn, s: int) -> tuple[list[list[Fraction]], list[list[Fraction]]]:
    """Build exact similarity-conjugated rational matrices B_sc = D_sc A_sc D_sc^(-1) and B_sp = D_sp A_sp D_sp^(-1)."""
    B_sc: list[list[Fraction]] = []
    for l in range(L + 1):
        row: list[Fraction] = []
        for m in range(L + 1):
            val = Fraction(0)
            for a in range(min(l, m)):
                val += Fraction((s - 1) * (s ** (l - a - 1))) * f_fn(l + m - 2 * a)
            val += Fraction(s ** (max(l, m) - m)) * f_fn(abs(l - m))
            row.append(val)
        B_sc.append(row)

    B_sp: list[list[Fraction]] = []
    for r in range(1, L + 1):
        row = []
        for c in range(1, L + 1):
            val = -Fraction(s ** (r - 1)) * f_fn(r + c)
            for a in range(1, min(r, c)):
                val += Fraction((s - 1) * (s ** (r - a - 1))) * f_fn(r + c - 2 * a)
            val += Fraction(s ** (max(r, c) - c)) * f_fn(abs(r - c))
            row.append(val)
        B_sp.append(row)
    return B_sc, B_sp


def exp_neg_bracket(x: Fraction, n_even: int = 24) -> tuple[Fraction, Fraction]:
    """Exact alternating Taylor bracket lo < exp(-x) < hi for x > 0 (n_even >= 2x + 2)."""
    s = Fraction(0)
    term = Fraction(1)
    lo = Fraction(0)
    hi = Fraction(1)
    for k in range(n_even + 1):
        if k > 0:
            term = -term * x / Fraction(k)
        s += term
        if k == n_even - 1:
            lo = s
        elif k == n_even:
            hi = s
    return lo, hi


def run_all() -> dict:
    failures: list[str] = []

    def check(cond: bool, msg: str) -> None:
        if not cond:
            failures.append(msg)

    # ------------------------------------------------------------------
    # Pillar 1: Nava-Wyart Tree Resolvent, Hankel Defect & PD Interlacing Break
    # ------------------------------------------------------------------
    s_ary_checked = 0
    for s in (2, 3, 4, 5, 7):
        for t in (Fraction(1, 2), Fraction(1, 3), Fraction(2, 5), Fraction(3, 7)):
            for h in (1, 2, 3, 4, 5):
                B_sc, B_sp = build_tree_blocks_conjugated(h, lambda d, t=t: t ** d, s)
                inv_sp, det_sp = mat_inv_and_det(B_sp)
                inv_sc, det_sc = mat_inv_and_det(B_sc)
                check(inv_sp is not None and inv_sc is not None, f"singular at s={s},t={t},h={h}")
                check(det_sp == (1 - t * t) ** h, f"det_sp mismatch s={s},t={t},h={h}")
                check(det_sc == (1 - t * t) ** h, f"det_sc mismatch s={s},t={t},h={h}")
                if inv_sp is not None and inv_sc is not None:
                    for i in range(h):
                        for j in range(h):
                            if abs(i - j) > 1:
                                check(inv_sp[i][j] == 0, f"sp non-tridiag {s},{t},{h}")
                        diag_w = (1 + s * t * t) if i < h - 1 else Fraction(1)
                        check(inv_sp[i][i] * (1 - t * t) == diag_w, f"sp diag {s},{t},{h},{i}")
                        if i + 1 < h:
                            check(inv_sp[i][i + 1] * (1 - t * t) == -t, f"sp sup {s},{t},{h},{i}")
                            check(inv_sp[i + 1][i] * (1 - t * t) == -s * t, f"sp sub {s},{t},{h},{i}")
                    for i in range(h + 1):
                        for j in range(h + 1):
                            if abs(i - j) > 1:
                                check(inv_sc[i][j] == 0, f"sc non-tridiag {s},{t},{h}")
                        diag_w = (1 + (s - 1) * t * t) if i == 0 else ((1 + s * t * t) if i < h else Fraction(1))
                        check(inv_sc[i][i] * (1 - t * t) == diag_w, f"sc diag {s},{t},{h},{i}")
                        if i + 1 < h + 1:
                            check(inv_sc[i][i + 1] * (1 - t * t) == -t, f"sc sup {s},{t},{h},{i}")
                            check(inv_sc[i + 1][i] * (1 - t * t) == -s * t, f"sc sub {s},{t},{h},{i}")
                s_ary_checked += 1

    # Arbitrary irregular 7-node tree resolvent: edges (0,1),(0,2),(0,3),(1,4),(1,5),(4,6)
    edges_irr = [(0, 1), (0, 2), (0, 3), (1, 4), (1, 5), (4, 6)]
    n_v = 7
    adj = [[0] * n_v for _ in range(n_v)]
    deg = [0] * n_v
    for u, v in edges_irr:
        adj[u][v] = adj[v][u] = 1
        deg[u] += 1
        deg[v] += 1
    dist = [[0 if i == j else 99 for j in range(n_v)] for i in range(n_v)]
    for u, v in edges_irr:
        dist[u][v] = dist[v][u] = 1
    for k in range(n_v):
        for i in range(n_v):
            for j in range(n_v):
                if dist[i][k] + dist[k][j] < dist[i][j]:
                    dist[i][j] = dist[i][k] + dist[k][j]
    for t_irr in (Fraction(1, 2), Fraction(2, 5), Fraction(3, 7)):
        M_irr = [[t_irr ** dist[i][j] for j in range(n_v)] for i in range(n_v)]
        inv_irr, det_irr = mat_inv_and_det(M_irr)
        check(det_irr == (1 - t_irr * t_irr) ** (n_v - 1), f"irr det mismatch t={t_irr}")
        check(inv_irr is not None, "irr inv None")
        if inv_irr is not None:
            for i in range(n_v):
                for j in range(n_v):
                    want = (Fraction(1) + Fraction(deg[i] - 1) * t_irr * t_irr) if i == j else (-t_irr if adj[i][j] else Fraction(0))
                    check(inv_irr[i][j] * (1 - t_irr * t_irr) == want, f"irr inv ({i},{j})")

    # Universal Hankel Defect Identity on arbitrary non-exp f
    f_arb = [Fraction(1), Fraction(7, 10), Fraction(12, 25), Fraction(13, 100), Fraction(1, 10),
             Fraction(1, 20), Fraction(1, 40), Fraction(1, 80), Fraction(1, 160)]
    hankel_checks = 0
    for s_h in (2, 3, 5):
        for h_h in (1, 2, 3, 4):
            B_sc_a, B_sp_a = build_tree_blocks_conjugated(h_h, lambda d, f_arb=f_arb: f_arb[d], s_h)
            for l in range(h_h + 1):
                for m in range(h_h + 1):
                    sp_e = B_sp_a[l - 1][m - 1] if (l >= 1 and m >= 1) else Fraction(0)
                    check(B_sc_a[l][m] - sp_e == Fraction(s_h ** l) * f_arb[l + m], f"hankel {s_h},{h_h},{l},{m}")
                    hankel_checks += 1

    # Assumption 3.2 PSD falsifications
    B_sc_bad, _ = build_tree_blocks_conjugated(1, lambda d: [Fraction(1), Fraction(4, 5), Fraction(1, 5)][d], 2)
    det_bad_s2 = mat_det(B_sc_bad)
    check(det_bad_s2 == Fraction(-2, 25), "s2 PSD falsification det")

    B_sc_gauss, _ = build_tree_blocks_conjugated(1, lambda d: Fraction(4, 5) ** (d * d), 3)
    det_gauss_s3 = mat_det(B_sc_gauss)
    check(det_gauss_s3 == Fraction(-63, 625), "s3 Gaussian PSD falsification det")

    # Strictly-PD counterexample to Prop 8 interlacing
    f_cex = [Fraction(1), Fraction(7, 10), Fraction(12, 25), Fraction(13, 100), Fraction(1, 10)]
    B_sc_c, B_sp_c = build_tree_blocks_conjugated(2, lambda d: f_cex[d], 2)
    min_sc_pos = sylvester_minors(B_sc_c)
    min_sp_pos = sylvester_minors(B_sp_c)
    a1_val = f_cex[0] - f_cex[2]
    hankel_2x2 = f_cex[0] * f_cex[2] - f_cex[1] * f_cex[1]
    check(all(m > 0 for m in min_sc_pos) and all(m > 0 for m in min_sp_pos) and a1_val == Fraction(13, 25), "cex PD")
    check(hankel_2x2 == Fraction(-1, 100), "cex Hankel < 0")
    mu = Fraction(1, 10)
    B_sc_mu = [[B_sc_c[i][j] - (mu if i == j else Fraction(0)) for j in range(3)] for i in range(3)]
    B_sp_mu = [[B_sp_c[i][j] - (mu if i == j else Fraction(0)) for j in range(2)] for i in range(2)]
    min_sc_mu = sylvester_minors(B_sc_mu)
    det_sp_mu = mat_det(B_sp_mu)
    tr_sp_mu = B_sp_mu[0][0] + B_sp_mu[1][1]
    check(all(m > 0 for m in min_sc_mu) and det_sp_mu == Fraction(-771, 5000) and tr_sp_mu > 0, "cex Prop 8 break")

    # ------------------------------------------------------------------
    # Pillar 2: Carl Allen LCM Spontaneous Shear Breaking, Unique PMI & Haar Bridge
    # ------------------------------------------------------------------
    P = [[Fraction(x) for x in row] for row in [
        [1, 1, 1, 0, 0],
        [1, 0, 0, 1, 0],
        [0, 1, 0, 1, 1],
        [0, 0, 1, 0, 1],
    ]]
    V, K, N = 5, 4, 3
    H_V = [[Fraction(1 if i == j else 0) - Fraction(1, V) for j in range(V)] for i in range(V)]
    P_c = mat_mul(P, H_V)
    M = [[Fraction(1), Fraction(1), Fraction(0), Fraction(0)],
         [Fraction(0), Fraction(0), Fraction(1), Fraction(1)]]
    MMt_inv, _ = mat_inv_and_det(mat_mul(M, mat_T(M)))
    check(MMt_inv is not None, "MMt invertible")
    M_pinv_T = mat_mul(MMt_inv, M) if MMt_inv is not None else []
    Pi_M = mat_mul(mat_T(M), M_pinv_T)
    Q_perp = mat_add(mat_eye(K), Pi_M, Fraction(-1))
    L = [[Fraction(x) for x in row] for row in [
        [4, 1, 2],
        [-2, 0, -3],
        [1, 2, 4],
        [-1, -3, -1],
    ]]
    b = [[Fraction(x)] for x in [1, 0, -1, 2, 0]]
    ones_N_T = [[Fraction(1)] * N]
    b_c = mat_mul(H_V, b)
    delta = [[Fraction(3)], [Fraction(-3)], [Fraction(2)], [Fraction(-2)]]
    check(mat_mul(M, delta) == [[Fraction(0)], [Fraction(0)]], "delta in ker(M)")

    L_p = mat_add(L, mat_mul(delta, ones_N_T), Fraction(-1))
    b_p_c = mat_mul(H_V, mat_add(b, mat_mul(mat_T(P), delta)))
    logits_uncomp = mat_add(mat_mul(mat_T(P_c), L), mat_mul(b_c, ones_N_T))
    logits_uncomp_p = mat_add(mat_mul(mat_T(P_c), L_p), mat_mul(b_p_c, ones_N_T))
    check(logits_uncomp == logits_uncomp_p, "uncompressed shear invariance")

    W_c = mat_mul(M, P_c)
    C = mat_mul(M_pinv_T, L)
    C_p = mat_mul(M_pinv_T, L_p)
    err_mat = mat_add(
        mat_add(mat_mul(mat_T(W_c), C_p), mat_mul(b_p_c, ones_N_T)),
        mat_add(mat_mul(mat_T(W_c), C), mat_mul(b_c, ones_N_T)),
        Fraction(-1),
    )
    want_err = mat_mul(mat_mul(mat_T(P_c), mat_mul(Q_perp, delta)), ones_N_T)
    err_frob_sq = mat_frob_sq(err_mat)
    check(err_mat == want_err and err_frob_sq == Fraction(66), "compressed shear breaking")

    L_bar = [[sum(L[i], Fraction(0)) / Fraction(N)] for i in range(K)]
    e_zero = mat_frob_sq(mat_mul(Q_perp, L))
    e_pmi = mat_frob_sq(mat_mul(Q_perp, mat_add(L, mat_mul(L_bar, ones_N_T), Fraction(-1))))
    d_shifted = mat_add(L_bar, delta)
    e_shifted = mat_frob_sq(mat_mul(Q_perp, mat_add(L, mat_mul(d_shifted, ones_N_T), Fraction(-1))))
    pyth_rhs = e_pmi + Fraction(N) * mat_frob_sq(mat_mul(Q_perp, mat_add(L_bar, d_shifted, Fraction(-1))))
    check(e_zero == Fraction(58) and e_pmi == Fraction(10) and e_shifted == Fraction(88) and e_shifted == pyth_rhs, "PMI Pythagorean")

    # LCM-Tree <-> Nava-Wyart Haar diagonalization
    w_vals = [Fraction(2), Fraction(3), Fraction(5), Fraction(7)]
    nodes = [(d, idx) for d in range(4) for idx in range(2 ** d)]
    P_tree = [[Fraction(1 if (leaf >> (3 - d)) == idx else 0) for leaf in range(8)] for (d, idx) in nodes]
    W_diag = [[w_vals[d] if i == j else Fraction(0) for j in range(len(nodes))] for i, (d, _) in enumerate(nodes)]
    G_lcm = mat_mul(mat_T(P_tree), mat_mul(W_diag, P_tree))
    H_haar = [[Fraction(x) for x in row] for row in [
        [1, 1, 1, 1, 1, 1, 1, 1],
        [1, 1, 1, 1, -1, -1, -1, -1],
        [1, 1, -1, -1, 0, 0, 0, 0],
        [0, 0, 0, 0, 1, 1, -1, -1],
        [1, -1, 0, 0, 0, 0, 0, 0],
        [0, 0, 1, -1, 0, 0, 0, 0],
        [0, 0, 0, 0, 1, -1, 0, 0],
        [0, 0, 0, 0, 0, 0, 1, -1],
    ]]
    HGHt = mat_mul(H_haar, mat_mul(G_lcm, mat_T(H_haar)))
    for i in range(8):
        for j in range(8):
            if i != j:
                check(HGHt[i][j] == 0, f"Haar offdiag ({i},{j})")
    haar_eigs = [HGHt[i][i] / sum((x * x for x in H_haar[i]), Fraction(0)) for i in range(8)]
    check(haar_eigs == [Fraction(x) for x in [45, 29, 17, 17, 7, 7, 7, 7]], "Haar spectrum")

    procrustes_floor = (Fraction(2) - 1) ** 2 + (Fraction(1, 2) - 1) ** 2
    check(procrustes_floor == Fraction(5, 4), "Procrustes floor")

    # ------------------------------------------------------------------
    # Pillar 3: HMSW x Surgery (Indefinite A, O(2) vs GL(2), Woodbury, SwiGLU m_max=6)
    # ------------------------------------------------------------------
    for g, h_v in [([Fraction(3), Fraction(1)], [Fraction(1), Fraction(2)]),
                   ([Fraction(1), Fraction(0)], [Fraction(0), Fraction(1)])]:
        A_gh = [[Fraction(1, 2) * (g[i] * h_v[j] + h_v[i] * g[j]) for j in range(2)] for i in range(2)]
        cross = g[0] * h_v[1] - g[1] * h_v[0]
        check(mat_det(A_gh) == -Fraction(1, 4) * cross * cross, "A(g,h) det identity")

    # fit_rigid_rotation off-diagonal penalty minimum d* = -3/10
    d_star = Fraction(-3, 10)
    loss_star = Fraction(45, 100) * d_star + Fraction(75, 100) * d_star * d_star
    check(loss_star == Fraction(-27, 400), "fit_rigid_rotation min value")

    # O(2) commutator floor vs GL(2) whitening
    S1 = [[Fraction(2), Fraction(0)], [Fraction(0), Fraction(1)]]
    S2 = [[Fraction(2), Fraction(1)], [Fraction(1), Fraction(2)]]
    comm_frob2 = mat_frob_sq(mat_add(mat_mul(S1, S2), mat_mul(S2, S1), Fraction(-1)))
    check(comm_frob2 == Fraction(2), "comm_frob2")
    for num in range(-10, 11):
        u = Fraction(num, 3)
        c_u = (1 - u * u) / (1 + u * u)
        s_u = (2 * u) / (1 + u * u)
        R_u = [[c_u, -s_u], [s_u, c_u]]
        M1 = mat_mul(mat_T(R_u), mat_mul(S1, R_u))
        M2 = mat_mul(mat_T(R_u), mat_mul(S2, R_u))
        off_sq = 2 * M1[0][1] ** 2 + 2 * M2[0][1] ** 2
        c2 = c_u * c_u - s_u * s_u
        check(off_sq == Fraction(1, 2) + Fraction(3, 2) * c2 * c2 and off_sq >= Fraction(1, 2), f"O(2) floor u={u}")

    S1_r = [[Fraction(1), Fraction(0)], [Fraction(0), Fraction(4)]]
    S2_r = [[Fraction(5), Fraction(4)], [Fraction(4), Fraction(8)]]
    T_r = [[Fraction(4), Fraction(-1)], [Fraction(1), Fraction(1)]]
    D1 = mat_mul(mat_T(T_r), mat_mul(S1_r, T_r))
    D2 = mat_mul(mat_T(T_r), mat_mul(S2_r, T_r))
    check(D1 == [[Fraction(20), Fraction(0)], [Fraction(0), Fraction(5)]], "GL(2) D1")
    check(D2 == [[Fraction(120), Fraction(0)], [Fraction(0), Fraction(5)]], "GL(2) D2")

    # Bell dual-Gram Woodbury & whitened Woodbury
    Xc1 = [[Fraction(1), Fraction(2), Fraction(-1), Fraction(0)]]
    Xp1 = [[Fraction(2), Fraction(0), Fraction(1), Fraction(-1)]]
    yc1 = [[Fraction(1)]]
    lam_r = Fraction(3, 2)
    M_prim = mat_add(mat_add(mat_mul(mat_T(Xc1), Xc1), mat_mul(mat_T(Xp1), Xp1), Fraction(4)), mat_eye(4), lam_r)
    inv_Mp, _ = mat_inv_and_det(M_prim)
    A_dual = Xc1 + [[2 * x for x in Xp1[0]]]
    inv_Gd, _ = mat_inv_and_det(mat_add(mat_mul(A_dual, mat_T(A_dual)), mat_eye(2), lam_r))
    check(inv_Mp is not None and inv_Gd is not None, "Woodbury invertible")
    if inv_Mp is not None and inv_Gd is not None:
        w_prim = mat_mul(inv_Mp, mat_mul(mat_T(Xc1), yc1))
        w_dual = mat_mul(mat_T(A_dual), mat_mul(inv_Gd, [[Fraction(1)], [Fraction(0)]]))
        check(w_prim == w_dual, "Bell protected ridge Woodbury")

    Xp = [[Fraction(x) for x in r] for r in [[2, 0, 1, -1], [1, 1, 0, 2]]]
    mu_diff = [[Fraction(1)], [Fraction(-2)], [Fraction(3)], [Fraction(1)]]
    xp_mean = [(Xp[0][j] + Xp[1][j]) / 2 for j in range(4)]
    Xp_c = [[Xp[i][j] - xp_mean[j] for j in range(4)] for i in range(2)]
    Cp = [[x / 2 for x in row] for row in mat_mul(mat_T(Xp_c), Xp_c)]
    lam_w = Fraction(50)
    inv_Cpw, _ = mat_inv_and_det(mat_add(Cp, mat_eye(4), lam_w))
    inv_Gw, _ = mat_inv_and_det(mat_add([[x / 2 for x in row] for row in mat_mul(Xp_c, mat_T(Xp_c))], mat_eye(2), lam_w))
    if inv_Cpw is not None and inv_Gw is not None:
        w_wp = mat_mul(inv_Cpw, mu_diff)
        corr = mat_mul(mat_T(Xp_c), mat_mul(inv_Gw, mat_mul(Xp_c, mu_diff)))
        w_wd = [[(mu_diff[i][0] - corr[i][0] / 2) / lam_w] for i in range(4)]
        check(w_wp == w_wd, "Bell whitened Woodbury")

    # 2-layer commutator leakage witness
    P_prot = [[Fraction(1)], [Fraction(0)]]
    dW1 = [[Fraction(0), Fraction(0)], [Fraction(0), Fraction(1)]]
    J2 = [[Fraction(0), Fraction(1)], [Fraction(1), Fraction(0)]]
    k1 = [[Fraction(0)], [Fraction(1)]]
    dh1 = mat_mul(dW1, k1)
    dh2 = mat_add(dh1, mat_mul(J2, dh1))
    check(mat_mul(mat_T(P_prot), dW1) == [[Fraction(0), Fraction(0)]], "L1 weight drift 0")
    check(mat_mul(mat_T(P_prot), dh1)[0][0] == 0 and mat_mul(mat_T(P_prot), dh2)[0][0] == 1, "L2 leak 1")

    # Zero-float SwiGLU step-gate symmetry, overshoot & fan-in ceiling m_max = 6
    z1, z2 = Fraction(29, 10), Fraction(19, 10)
    e1_lo, e1_hi = exp_neg_bracket(z1, 24)
    e2_lo, e2_hi = exp_neg_bracket(z2, 24)
    phi1_lo = z1 / (1 + e1_hi) - z2 / (1 + e2_lo)
    phi1_hi = z1 / (1 + e1_lo) - z2 / (1 + e2_hi)
    dip_hi = z1 * (e1_hi / (1 + e1_hi)) - z2 * (e2_lo / (1 + e2_lo))
    dip_lo = z1 * (e1_lo / (1 + e1_lo)) - z2 * (e2_hi / (1 + e2_hi))
    check(Fraction(10959, 10000) < phi1_lo and phi1_hi < Fraction(10960, 10000), "SwiGLU overshoot bracket")
    check(Fraction(-960, 10000) < dip_lo and dip_hi < Fraction(-959, 10000), "SwiGLU dip bracket")
    check(phi1_lo + dip_hi == Fraction(1) and phi1_hi + dip_lo == Fraction(1), "SwiGLU exact point symmetry")
    m6_hi = 5 * phi1_hi - Fraction(11, 2)
    m7_lo = 6 * phi1_lo - Fraction(13, 2)
    check(m6_hi < 0 and m7_lo > 0, "SwiGLU fan-in ceiling m_max=6")

    # ------------------------------------------------------------------
    # Pillar 4: Attention-Motifs v2 Simplex PCA vs KL Divergence Obstruction
    # ------------------------------------------------------------------
    simplex_checks = 0
    for n_den in (10, 100, 1000):
        p = [Fraction(n_den - 1, n_den), Fraction(1, n_den), Fraction(0)]
        q = [Fraction(n_den - 1, n_den), Fraction(0), Fraction(1, n_den)]
        check(sum(p, Fraction(0)) == 1 and sum(q, Fraction(0)) == 1, "simplex sum")
        l2_sq = sum(((a - b_x) ** 2 for a, b_x in zip(p, q)), Fraction(0))
        l1 = sum((abs(a - b_x) for a, b_x in zip(p, q)), Fraction(0))
        check(l2_sq == Fraction(2, n_den * n_den) and l1 == Fraction(2, n_den), "simplex L2/L1")
        check(p[1] > 0 and q[1] == 0, "KL support singularity")
        check(l1 / l2_sq == Fraction(n_den), "L1/L2^2 blowup")
        simplex_checks += 1

    payload = {
        "pillar1_tree_resolvent_hankel": {
            "s_ary_configs_verified": s_ary_checked,
            "irregular_7node_tree_verified": True,
            "hankel_defect_entries_verified": hankel_checks,
            "assump32_s2_psd_det": frac_str(det_bad_s2),
            "gaussian_s3_psd_det": frac_str(det_gauss_s3),
            "prop8_pd_cex_minors_sc": [frac_str(x) for x in min_sc_pos],
            "prop8_pd_cex_minors_sp": [frac_str(x) for x in min_sp_pos],
            "prop8_pd_cex_hankel_2x2": frac_str(hankel_2x2),
            "prop8_pd_cex_mu_minors_sc": [frac_str(x) for x in min_sc_mu],
            "prop8_pd_cex_mu_det_sp": frac_str(det_sp_mu),
        },
        "pillar2_lcm_gauge_haar": {
            "compressed_shear_err_frob_sq": frac_str(err_frob_sq),
            "pmi_distortion_zero": frac_str(e_zero),
            "pmi_distortion_optimal": frac_str(e_pmi),
            "pmi_distortion_shifted": frac_str(e_shifted),
            "lcm_tree_haar_spectrum": [frac_str(x) for x in haar_eigs],
            "procrustes_o2_floor": frac_str(procrustes_floor),
        },
        "pillar3_hmsw_surgery_swiglu": {
            "fit_rigid_rotation_min_d_star": frac_str(d_star),
            "fit_rigid_rotation_min_loss": frac_str(loss_star),
            "o2_commutator_frob_sq": frac_str(comm_frob2),
            "o2_offdiag_floor": "1/2",
            "gl2_simultaneous_diag_1": ["20", "5"],
            "gl2_simultaneous_diag_2": ["120", "5"],
            "woodbury_primal_dual_exact": True,
            "two_layer_leak_l1_l2": [0, 1],
            "swiglu_phi1_29_10_gt": "10959/10000",
            "swiglu_phi1_29_10_lt": "10960/10000",
            "swiglu_dip_neg19_10_lt": "-959/10000",
            "swiglu_m6_safe_upper_neg": m6_hi < 0,
            "swiglu_m7_break_lower_pos": m7_lo > 0,
            "swiglu_fanin_ceiling": 6,
        },
        "pillar4_attention_motifs_simplex": {
            "simplex_scales_verified": simplex_checks,
            "kl_support_singularity_certified": True,
        },
    }
    payload_bytes = json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")
    payload_sha = hashlib.sha256(payload_bytes).hexdigest()
    return {
        "all_passed": len(failures) == 0,
        "failures": failures,
        "payload_sha256": payload_sha,
        "payload": payload,
    }


def main() -> int:
    result = run_all()
    print(json.dumps(result, indent=2, sort_keys=True))
    return 0 if result["all_passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
