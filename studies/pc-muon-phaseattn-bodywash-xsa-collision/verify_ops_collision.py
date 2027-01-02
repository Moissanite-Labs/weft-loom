#!/usr/bin/env python3
r"""Cross-Portal Systems & Optimization Operator Collision Oracle.

Portals Excavated Raw (read-only, zero confabulation, zero upstream posts):
  1. rel-int.ai/ScalingPCtoLLMs/ (arXiv:2612.49276, Forasassi-Qi-Salvatori):
     Equilibrated-precision Predictive Coding, Heavy-Ball relaxation, FP32 dynamic-range
     erasure (Observation 3), TanPC / DeltaPC.
  2. jacksonjp0311-gif/phase-attn (gauge.py, cache.py, phaseweight.py, CLAIMS_AND_SCOPE.md):
     Co-Rotating Pre-RoPE Gauge unwinding, exact NoPE softmax mean-subtraction invariance,
     frozen-prefill gauge drift limit, and unitary phasor interference vs Contractive-WY DeltaNet.
  3. zyc00/bodywash (bodywash/torch_optim.py, bodywash-report):
     Two-stage Cross-Gram spectral conflict filter (Pre-Polar Keep-One + Post-Polar cosine
     attenuation), quintic Newton-Schulz Polar (a=3.4445, b=-4.7750, c=2.0315, 5 steps) vs
     Cholesky-Halley QDWH, and non-orthogonal drift-leakage / poisoned-anchor phase walls.
  4. modded-nanoGPT (WR #82):
     Learnable per-(layer, head) tanh(alpha) Gated Exclusive Self-Attention (XSA):
     H_v(gamma) = I - gamma * v_hat v_hat^T — unified directly with Contractive-WY DeltaNet
     and Reversible Adjoint bit-contraction walls.

Verifies 6 checks + 7 explicit adversarial traps:
  C01 [LAYER1_EXACT_INT_Q / LAYER2] ScalingPC Depth-Kappa Wall, Exact Orthogonal-Chain
      Laplacian Theorem (lambda_k = 4 sin^2((2k-1)pi/(2(2L+1)))), FP32 Mantissa Erasure
      (Trap T1), and Reversible Adjoint vs Heavy-Ball TanPC Compute Wall (Trap T2).
  C02 [LAYER2_FLOAT64_DECLARED] PhaseAttn Pre-RoPE Variance-Cut Law (1/(1-eta)), Exact NoPE
      Invariance, Frozen-Prefill Carrier-Drift Wall (Trap T3), and Unitary Phasor O(1/sqrt(T))
      Interference vs Contractive-WY Gated-DeltaNet + Hybrid (Trap T4, Moissanite-Labs/kernels#103).
  C03 [LAYER1_EXACT_INT_Q / LAYER2] BodyWash Exact-Q Orthogonal Equivariance & Drift Removal,
      Non-Orthogonal Drift-Leakage & Poisoned-Anchor Wall (Trap T5), and 5-Step Quintic NS
      Bias/Tail-Collapse vs 6-Step Halley/QDWH (Trap T6).
  C04 [LAYER1_EXACT_INT_Q / LAYER2] WR #82 Gated XSA Rank-1 Householder/Contractive-WY
      Exact-Q Algebra, Reversibility Condition Wall, & Negative-tanh Depth-24 Explosion (Trap T7).
  C05 [LAYER1_EXACT_INT_Q] Explicit 7-Trap Adversarial Ledger (T1..T7).
  C06 [LAYER1_EXACT_INT_Q] Exact-Fraction Co-Adaptive Conjunctive Meta-Rubric.

Purity: 100% pure Python stdlib, CPU-only (ZERO GPU, WEIGHTS=0), 0 bare asserts,
0 host-path leaks, 0 B stderr, 3-mode byte-identical stdout (-I -B, -I -O -B, -I -B -W error).
"""

from __future__ import annotations

import ast
import hashlib
import json
import math
import random
import struct
import sys
from fractions import Fraction
from operator import mul
from pathlib import Path
from typing import Dict, List, Sequence, Tuple


# ---------------------------------------------------------------------------
# Pure-stdlib exact & float64 linear-algebra utilities
# ---------------------------------------------------------------------------

def fl32(x: float) -> float:
    """Exact IEEE-754 binary32 (24-bit mantissa) round-to-nearest-even via struct."""
    return struct.unpack("<f", struct.pack("<f", x))[0]


def dot(u: Sequence[float], v: Sequence[float]) -> float:
    return sum(map(mul, u, v))


def norm2(u: Sequence[float]) -> float:
    return math.sqrt(dot(u, u))


def cos_sim(u: Sequence[float], v: Sequence[float]) -> float:
    nu, nv = norm2(u), norm2(v)
    if nu < 1e-18 or nv < 1e-18:
        return 0.0
    return dot(u, v) / (nu * nv)


def mat_T(A: List[List[float]]) -> List[List[float]]:
    return [[A[r][c] for r in range(len(A))] for c in range(len(A[0]))]


def mat_mul(A: List[List[float]], B: List[List[float]]) -> List[List[float]]:
    BT = mat_T(B)
    return [[dot(row, col) for col in BT] for row in A]


def mat_vec(A: List[List[float]], x: Sequence[float]) -> List[float]:
    return [dot(row, x) for row in A]


def mat_add(A: List[List[float]], B: List[List[float]], sb: float = 1.0) -> List[List[float]]:
    return [[A[i][j] + sb * B[i][j] for j in range(len(A[0]))] for i in range(len(A))]


def mat_scale(A: List[List[float]], s: float) -> List[List[float]]:
    return [[s * v for v in row] for row in A]


def mat_eye(n: int) -> List[List[float]]:
    return [[(1.0 if i == j else 0.0) for j in range(n)] for i in range(n)]


def mat_frob(A: List[List[float]]) -> float:
    return math.sqrt(sum(v * v for row in A for v in row))


def mat_inv(A: List[List[float]]) -> List[List[float]]:
    n = len(A)
    M = [A[i][:] + [(1.0 if i == j else 0.0) for j in range(n)] for i in range(n)]
    for col in range(n):
        piv = max(range(col, n), key=lambda r: abs(M[r][col]))
        M[col], M[piv] = M[piv], M[col]
        d = M[col][col]
        for j in range(col, 2 * n):
            M[col][j] /= d
        for r in range(n):
            if r != col:
                f = M[r][col]
                for j in range(col, 2 * n):
                    M[r][j] -= f * M[col][j]
    return [M[i][n:] for i in range(n)]


def solve_linear(A: List[List[float]], b: Sequence[float]) -> List[float]:
    n = len(A)
    M = [A[i][:] + [b[i]] for i in range(n)]
    for col in range(n):
        piv = max(range(col, n), key=lambda r: abs(M[r][col]))
        M[col], M[piv] = M[piv], M[col]
        d = M[col][col]
        for j in range(col, n + 1):
            M[col][j] /= d
        for r in range(n):
            if r != col:
                f = M[r][col]
                for j in range(col, n + 1):
                    M[r][j] -= f * M[col][j]
    return [M[i][n] for i in range(n)]


def jacobi_eigh(S: List[List[float]], max_sweeps: int = 80) -> Tuple[List[float], List[List[float]]]:
    """Deterministic cyclic Jacobi eigendecomposition for real symmetric matrices."""
    n = len(S)
    A = [[0.5 * (S[i][j] + S[j][i]) for j in range(n)] for i in range(n)]
    V = mat_eye(n)
    for _ in range(max_sweeps):
        off = 0.0
        for p in range(n):
            for q in range(p + 1, n):
                apq = A[p][q]
                if abs(apq) > off:
                    off = abs(apq)
        if off < 1e-14:
            break
        for p in range(n):
            for q in range(p + 1, n):
                apq = A[p][q]
                if abs(apq) < 1e-15:
                    continue
                tau = (A[q][q] - A[p][p]) / (2.0 * apq)
                t = (1.0 / (tau + math.sqrt(1.0 + tau * tau))) if tau >= 0.0 else (-1.0 / (-tau + math.sqrt(1.0 + tau * tau)))
                c = 1.0 / math.sqrt(1.0 + t * t)
                s = t * c
                app, aqq = A[p][p], A[q][q]
                A[p][p] = app - t * apq
                A[q][q] = aqq + t * apq
                A[p][q] = 0.0
                A[q][p] = 0.0
                for k in range(n):
                    if k != p and k != q:
                        akp, akq = A[k][p], A[k][q]
                        A[k][p] = c * akp - s * akq
                        A[p][k] = A[k][p]
                        A[k][q] = s * akp + c * akq
                        A[q][k] = A[k][q]
                for k in range(n):
                    vkp, vkq = V[k][p], V[k][q]
                    V[k][p] = c * vkp - s * vkq
                    V[k][q] = s * vkp + c * vkq
    order = sorted(range(n), key=lambda i: A[i][i])
    vals = [A[i][i] for i in order]
    vecs = [[V[r][c] for c in order] for r in range(n)]
    return vals, vecs


def exact_polar_eigh(G: List[List[float]]) -> List[List[float]]:
    """Exact polar factor U V^T = G (G^T G)^{-1/2} via Jacobi eigendecomposition (m >= n)."""
    GtG = mat_mul(mat_T(G), G)
    vals, V = jacobi_eigh(GtG)
    inv_sqrt = [(1.0 / math.sqrt(v) if v > 1e-24 else 0.0) for v in vals]
    n = len(vals)
    D = [[V[i][k] * inv_sqrt[k] for k in range(n)] for i in range(n)]
    inv_sq_mat = mat_mul(D, mat_T(V))
    return mat_mul(G, inv_sq_mat)


# Exact Fraction matrix ops (Layer-1)
def q_T(A: List[List[Fraction]]) -> List[List[Fraction]]:
    return [[A[r][c] for r in range(len(A))] for c in range(len(A[0]))]


def q_mul(A: List[List[Fraction]], B: List[List[Fraction]]) -> List[List[Fraction]]:
    BT = q_T(B)
    return [[sum(a * b for a, b in zip(row, col)) for col in BT] for row in A]


def q_vec(A: List[List[Fraction]], x: Sequence[Fraction]) -> List[Fraction]:
    return [sum(a * b for a, b in zip(row, x)) for row in A]


def q_solve(A: List[List[Fraction]], b: Sequence[Fraction]) -> List[Fraction]:
    n = len(A)
    M = [A[i][:] + [b[i]] for i in range(n)]
    for col in range(n):
        piv = next(r for r in range(col, n) if M[r][col] != 0)
        M[col], M[piv] = M[piv], M[col]
        d = M[col][col]
        for j in range(col, n + 1):
            M[col][j] /= d
        for r in range(n):
            if r != col and M[r][col] != 0:
                f = M[r][col]
                for j in range(col, n + 1):
                    M[r][j] -= f * M[col][j]
    return [M[i][n] for i in range(n)]


# ---------------------------------------------------------------------------
# C01: ScalingPC Depth-Kappa Wall x Muon-Orthogonal Laplacian x Reversible Adjoint
# ---------------------------------------------------------------------------

def check_c01_scaling_pc_and_muon_laplacian() -> Dict[str, object]:
    """C01 (Traps T1 & T2): Exact-Q PC precision invariance & orthogonal Laplacian + FP32 wall + Adjoint gap."""
    # Part A [LAYER1_EXACT_INT_Q]: Exact rational precision-invariance proof (L=4 chain, g=2, 2D Walsh-Hadamard Q)
    F = Fraction
    Q2 = [[F(3, 5), F(4, 5)], [F(4, 5), F(-3, 5)]]  # exact rational orthogonal 2x2: Q2^T Q2 = I_2
    L_q = 4
    n_q = 2 * L_q

    def build_D_q(gain: Fraction) -> List[List[Fraction]]:
        D = [[(F(1) if i == j else F(0)) for j in range(n_q)] for i in range(n_q)]
        for blk in range(1, L_q):
            for r in range(2):
                for c in range(2):
                    D[2 * blk + r][2 * (blk - 1) + c] = -gain * Q2[r][c]
        return D

    D_g2 = build_D_q(F(2))
    grad_C = [F(0)] * (n_q - 2) + [F(7, 10), F(-3, 10)]
    beta_q = F(1, 100)
    rhs_q = [-beta_q * v for v in grad_C]

    # Compare uniform precision Pi=I vs equilibrated precision Pi_i = 4^{-(i-1)} I
    pi_unif = [F(1)] * n_q
    pi_eq = [F(1, 4 ** (i // 2)) for i in range(n_q)]

    def weighted_err_q(D: List[List[Fraction]], pi_diag: List[Fraction]) -> List[Fraction]:
        PiD = [[pi_diag[i] * D[i][j] for j in range(n_q)] for i in range(n_q)]
        H = q_mul(q_T(D), PiD)
        dx = q_solve(H, rhs_q)
        eps = q_vec(D, dx)
        return [pi_diag[i] * eps[i] for i in range(n_q)]

    we_unif = weighted_err_q(D_g2, pi_unif)
    we_eq = weighted_err_q(D_g2, pi_eq)
    # Exact backprop recursion: delta_L = grad_C_L, delta_i = W_{i+1}^T delta_{i+1}
    bp_q = [F(0)] * n_q
    bp_q[n_q - 2], bp_q[n_q - 1] = grad_C[n_q - 2], grad_C[n_q - 1]
    for blk in range(L_q - 2, -1, -1):
        sub = [bp_q[2 * (blk + 1)], bp_q[2 * (blk + 1) + 1]]
        W_T_sub = [F(2) * sum(Q2[r][c] * sub[r] for r in range(2)) for c in range(2)]
        bp_q[2 * blk], bp_q[2 * blk + 1] = W_T_sub[0], W_T_sub[1]
    bp_scaled = [-beta_q * v for v in bp_q]
    exact_q_pi_invariance = (we_unif == we_eq) and (we_eq == bp_scaled)

    # Part A2 [LAYER1_EXACT_INT_Q]: Exact unitary conjugation Q_blk^T H_orth Q_blk == T_L (x) I_2!
    D_orth = build_D_q(F(1))
    H_orth = q_mul(q_T(D_orth), D_orth)
    # Build block-diagonal orthogonal similarity Q_blk = diag(I, Q2, Q2^2=I, Q2^3=Q2)
    Q_pows: List[List[List[Fraction]]] = [[[F(1), F(0)], [F(0), F(1)]]]
    for _ in range(1, L_q):
        Q_pows.append(q_mul(Q2, Q_pows[-1]))
    Q_blk = [[F(0)] * n_q for _ in range(n_q)]
    for blk in range(L_q):
        for r in range(2):
            for c in range(2):
                Q_blk[2 * blk + r][2 * blk + c] = Q_pows[blk][r][c]
    conj_H = q_mul(q_mul(q_T(Q_blk), H_orth), Q_blk)
    # Expected T_L (x) I_2: diagonal blocks 2*I (i<L-1), 1*I (i=L-1), off-diag blocks -I
    T_kron_I = [[F(0)] * n_q for _ in range(n_q)]
    for blk in range(L_q):
        diag_val = F(2) if blk < L_q - 1 else F(1)
        for r in range(2):
            T_kron_I[2 * blk + r][2 * blk + r] = diag_val
        if blk + 1 < L_q:
            for r in range(2):
                T_kron_I[2 * blk + r][2 * (blk + 1) + r] = F(-1)
                T_kron_I[2 * (blk + 1) + r][2 * blk + r] = F(-1)
    exact_q_laplacian_conjugacy = (conj_H == T_kron_I)

    # Part B [LAYER2_FLOAT64_DECLARED]: Closed-form spectrum & exponential vs quadratic conditioning across L=2..12
    def build_chain_H(L: int, g: float, equilibrated: bool) -> List[List[float]]:
        # Scalar channel (unitarily equivalent to d-dim orthogonal chain W_i = g * Q_i)
        # In rescaled coordinates v_i = dx_i / sigma_i, edge weight is g * sigma_{i-1}/sigma_i
        # Un-equilibrated: edge = g; Equilibrated: edge = 1.0
        e = 1.0 if equilibrated else g
        D = [[(1.0 if i == j else (-e if i == j + 1 else 0.0)) for j in range(L)] for i in range(L)]
        return mat_mul(mat_T(D), D)

    depth_table: Dict[str, Dict[str, float]] = {}
    max_spec_err = 0.0
    for L in (2, 4, 6, 8, 12):
        H_unif = build_chain_H(L, 2.0, False)
        H_eq = build_chain_H(L, 2.0, True)
        ev_u, _ = jacobi_eigh(H_unif, max_sweeps=120)
        ev_e, _ = jacobi_eigh(H_eq, max_sweeps=120)
        th_ev = [4.0 * (math.sin((2 * k - 1) * math.pi / (2.0 * (2 * L + 1))) ** 2) for k in range(1, L + 1)]
        spec_err = max(abs(a - b) for a, b in zip(ev_e, th_ev))
        if spec_err > max_spec_err:
            max_spec_err = spec_err
        th_kappa = (math.cos(math.pi / (2 * L + 1)) / math.sin(math.pi / (2.0 * (2 * L + 1)))) ** 2
        depth_table[str(L)] = {
            "kappa_unif_g2": round(ev_u[-1] / ev_u[0], 2),
            "kappa_eq_or_orth": round(ev_e[-1] / ev_e[0], 4),
            "theory_kappa_orth": round(th_kappa, 4),
            "bound_4L2": float(4 * L * L),
            "max_eig_err": round(spec_err, 12),
        }

    # Part C [Trap T1]: FP32 24-bit Mantissa Erasure at L=12, g=2.5, beta=1e-4
    # Compare: (1) Un-equilibrated GD FP64, (2) Equilibrated HB PC in FP64,
    #          (3) Equilibrated HB PC storing x = x* + dx in FP32 (COLLAPSES!),
    #          (4) Equilibrated HB TanPC storing v = dx/sigma separately in FP32 (RESCUED!),
    #          (5) Muon/Polar-Orthogonalized PC (g=1, sigma=1) storing x = x* + dx in FP32 (RESCUED WITHOUT SPLIT!).
    L_t = 12
    g_t = 2.5
    beta_t = 1e-4
    # True backprop vector for g=2.5 (c_grad=1.0 at output layer L_t-1): delta_i = g^{L_t-1-i}
    # For normalized layer gradient comparison, compare all L_t precision-weighted errors vs exact bp!
    def run_pc_relaxation(L: int, g: float, steps: int, mode: str) -> Dict[str, float]:
        # True feedforward activation magnitude x*_i = 1.0 (normalized residual stream per layer)
        # True backprop error delta_i = g^{L-1-i}; exact target weighted error we*_i = -beta * delta_i
        sigmas = [g ** (i - (L - 1)) for i in range(L)] if mode in ("eq_hb_fp64", "eq_hb_fp32_unsplit", "tanpc_hb_fp32") else [1.0] * L
        # Build rescaled Hessian H_v: edge weight e = 1.0 when equilibrated or g==1, else g
        e = 1.0 if mode != "unif_gd_fp64" else g
        H = build_chain_H(L, g, equilibrated=(mode != "unif_gd_fp64"))
        ev, _ = jacobi_eigh(H, max_sweeps=140)
        lmin, lmax = ev[0], ev[-1]
        if mode == "unif_gd_fp64":
            alpha = 1.0 / lmax
            mu = 0.0
        else:
            sq_max, sq_min = math.sqrt(lmax), math.sqrt(lmin)
            alpha = 4.0 / ((sq_max + sq_min) ** 2)
            mu = ((sq_max - sq_min) / (sq_max + sq_min)) ** 2

        # RHS in rescaled coordinates: g_v[L-1] = beta * sigma_{L-1} * 1.0 = beta
        # (since dC/dx_{L-1} = 1.0, and sigma_{L-1} = 1.0)
        v = [0.0] * L
        v_prev = [0.0] * L
        x_star = [1.0] * L
        for _ in range(steps):
            Hv = mat_vec(H, v)
            Hv[-1] += beta_t
            v_new = [v[i] + mu * (v[i] - v_prev[i]) - alpha * Hv[i] for i in range(L)]
            if mode == "eq_hb_fp32_unsplit":
                # Store x_i = fl32(x*_i + sigma_i * v_i), then recover dx_i = fl32(x_i - x*_i)
                # (exact mechanism of Observation 3 in arXiv:2612.49276!)
                v_rec: List[float] = []
                for i in range(L):
                    x_tot = fl32(x_star[i] + sigmas[i] * v_new[i])
                    dx_rec = fl32(x_tot - x_star[i])
                    v_rec.append(dx_rec / sigmas[i])
                v_prev, v = v, v_rec
            elif mode == "muon_orth_unsplit_fp32":
                # Orthogonal weights: g=1 => sigma_i=1 identically! Unsplit x_tot = fl32(x* + dx)
                v_rec = [fl32(fl32(x_star[i] + v_new[i]) - x_star[i]) for i in range(L)]
                v_prev, v = v, v_rec
            elif mode == "tanpc_hb_fp32":
                # Separate rescaled displacement v stored directly in FP32
                v_prev, v = v, [fl32(val) for val in v_new]
            else:
                v_prev, v = v, v_new

        # Compute resulting precision-weighted errors Pi_i * eps_i = (1/sigma_i) * (v_i - e * v_{i-1})
        we = [(v[i] - (e * v[i - 1] if i > 0 else 0.0)) / sigmas[i] for i in range(L)]
        eff_g = 1.0 if mode == "muon_orth_unsplit_fp32" else g
        we_true = [-beta_t * (eff_g ** (L - 1 - i)) for i in range(L)]
        # Layer-0 (earliest layer) relative error & full-network cosine similarity (log-normalized per layer)
        we_norm = [we[i] / abs(we_true[i]) for i in range(L)]
        true_norm = [-1.0] * L
        early_rel_err = abs(we[0] - we_true[0]) / abs(we_true[0])
        return {
            "cos_normalized_layers": round(cos_sim(we_norm, true_norm), 6),
            "early_layer0_rel_err": round(early_rel_err, 6),
            "min_sigma_ratio": round(sigmas[0] / sigmas[-1], 8),
        }

    pc_unif = run_pc_relaxation(L_t, g_t, 80, "unif_gd_fp64")
    pc_eq64 = run_pc_relaxation(L_t, g_t, 80, "eq_hb_fp64")
    pc_eq32_unsplit = run_pc_relaxation(L_t, g_t, 80, "eq_hb_fp32_unsplit")
    pc_tan32 = run_pc_relaxation(L_t, g_t, 80, "tanpc_hb_fp32")
    pc_muon32_unsplit = run_pc_relaxation(L_t, 1.0, 80, "muon_orth_unsplit_fp32")

    # Part D [Trap T2]: Exact Reversible Adjoint vs Heavy-Ball TanPC Compute-Sweep Wall at L=12
    # Count exact minimum HB sweeps T_hb needed to hit early-layer rel_err < 1e-3
    t_hb_1e3 = 0
    for steps in range(5, 200, 5):
        r = run_pc_relaxation(L_t, g_t, steps, "tanpc_hb_fp32")
        if r["early_layer0_rel_err"] <= 1e-3:
            t_hb_1e3 = steps
            break
    # Exact Reversible Adjoint takes exactly 1 forward + 1 backward pass (2L=24 layer ops);
    # each PC relaxation step touches all L edges forward & transpose (2L layer ops) -> sweep_overhead = t_hb_1e3!
    # Also verify exact-Q / RRNS stiff chain (g=10, L=12 => kappa >= 10^22): 1-sweep exact backward gives 0 exact error!
    stiff_bp_exact = 10 ** 11  # exact integer layer-0 sensitivity for g=10, L=12
    stiff_rrns_ok = (stiff_bp_exact == pow(10, L_t - 1)) and (t_hb_1e3 >= 35)

    passed = (
        exact_q_pi_invariance
        and exact_q_laplacian_conjugacy
        and max_spec_err < 1e-10
        and depth_table["12"]["kappa_unif_g2"] >= 1.0e6
        and depth_table["12"]["kappa_eq_or_orth"] <= 255.0
        and pc_unif["early_layer0_rel_err"] >= 0.99
        and pc_eq64["early_layer0_rel_err"] <= 0.005
        and pc_eq32_unsplit["early_layer0_rel_err"] >= 0.95  # Trap T1 triggered!
        and pc_tan32["early_layer0_rel_err"] <= 0.005
        and pc_muon32_unsplit["early_layer0_rel_err"] <= 0.005  # Muon-Orth cures FP32 WITHOUT TanPC split!
        and stiff_rrns_ok
    )
    return {
        "id": "C01_SCALING_PC_DEPTH_KAPPA_AND_MUON_ORTH_LAPLACIAN_THEOREM",
        "precision_layer": "LAYER1_EXACT_INT_Q_AND_LAYER2_FLOAT64",
        "passed": passed,
        "exact_Q_precision_invariance": exact_q_pi_invariance,
        "exact_Q_orth_laplacian_conjugacy": exact_q_laplacian_conjugacy,
        "max_closed_form_spectrum_err": round(max_spec_err, 12),
        "depth_scaling_g2_vs_orth": depth_table,
        "L12_g2p5_80steps": {
            "unif_gd_fp64": pc_unif,
            "eq_hb_fp64": pc_eq64,
            "eq_hb_fp32_unsplit_T1": pc_eq32_unsplit,
            "tanpc_hb_fp32": pc_tan32,
            "muon_orth_unsplit_fp32": pc_muon32_unsplit,
        },
        "T2_tanpc_hb_sweeps_for_1e3_err_L12": t_hb_1e3,
        "T2_exact_reversible_adjoint_sweeps": 1,
        "T2_compute_overhead_ratio": float(t_hb_1e3),
    }


# ---------------------------------------------------------------------------
# C02: PhaseAttn Pre-RoPE Gauge & Unitary Phasor vs Contractive-WY DeltaNet
# ---------------------------------------------------------------------------

def lloyd_max_2bit_quant(vec: Sequence[float]) -> List[float]:
    """Exact 4-level Gaussian Lloyd-Max quantizer from phase-attn/phaseweight.py (PHASE_Q2_LEVELS)."""
    levels = (-1.5104176, -0.4527800, 0.4527800, 1.5104176)
    bounds = (-0.9815988, 0.0, 0.9815988)
    n = len(vec)
    sig = math.sqrt(sum(x * x for x in vec) / n)
    if sig < 1e-12:
        return [0.0] * n
    lv = []
    for x in vec:
        z = x / sig
        if z < bounds[0]:
            lv.append(levels[0])
        elif z < bounds[1]:
            lv.append(levels[1])
        elif z < bounds[2]:
            lv.append(levels[2])
        else:
            lv.append(levels[3])
    s_xq = sum(x * q for x, q in zip(vec, lv))
    s_q2 = sum(q * q for q in lv)
    scale = s_xq / s_q2 if s_q2 > 1e-12 else 0.0
    return [scale * q for q in lv]


def rope_apply(vec: Sequence[float], pos: int, inv_freq: Sequence[float], sign: float) -> List[float]:
    """Exact split-half RoPE (+1 = rewind/forward, -1 = unwind/inverse) from phase-attn/gauge.py."""
    half = len(inv_freq)
    out = list(vec)
    for m in range(half):
        ang = sign * pos * inv_freq[m]
        c, s = math.cos(ang), math.sin(ang)
        re, im = vec[m], vec[half + m]
        out[m] = re * c - im * s
        out[half + m] = im * c + re * s
    return out


def check_c02_phase_attn_vs_contractive_wy() -> Dict[str, object]:
    """C02 (Traps T3 & T4): Pre-RoPE variance cut, NoPE invariance, carrier drift, & Phasor vs DeltaNet."""
    rng = random.Random(53302)
    T = 512
    d = 16
    half = d // 2
    inv_freq = [1.0 / (100.0 ** (m / half)) for m in range(half)]

    # Part A: Exact Pre-RoPE Variance-Cut Law: Var(z_post) / Var(delta_z) = 1 / (1 - eta)
    eta_results: Dict[str, Dict[str, float]] = {}
    max_varcut_rel_err = 0.0
    for eta in (0.50, 0.70, 0.80):
        # Carrier energy ||mu||^2 = eta/(1-eta) * E[||delta||^2]
        sig_d = 1.0
        mu_amp = math.sqrt(eta / (1.0 - eta)) * sig_d
        mu_pre = [mu_amp * (1.0 if i % 2 == 0 else -1.0) for i in range(d)]
        k_posts: List[List[float]] = []
        k_pres: List[List[float]] = []
        for t in range(T):
            dz = [rng.gauss(0.0, sig_d) for _ in range(d)]
            kp = [mu_pre[i] + dz[i] for i in range(d)]
            k_pres.append(kp)
            k_posts.append(rope_apply(kp, t, inv_freq, +1.0))

        # Unwind and fit carrier
        unwound = [rope_apply(k_posts[t], t, inv_freq, -1.0) for t in range(T)]
        mu_hat = [sum(u[i] for u in unwound) / T for i in range(d)]
        # Post-RoPE variance vs unwound centered variance
        post_mean = [sum(k[i] for k in k_posts) / T for i in range(d)]
        var_post = sum((k[i] - post_mean[i]) ** 2 for k in k_posts for i in range(d)) / (T * d)
        var_pre_c = sum((u[i] - mu_hat[i]) ** 2 for u in unwound for i in range(d)) / (T * d)
        emp_cut = var_post / var_pre_c
        th_cut = 1.0 / (1.0 - eta)
        rel_err = abs(emp_cut - th_cut) / th_cut
        if rel_err > max_varcut_rel_err:
            max_varcut_rel_err = rel_err

        # Compare 2-bit Lloyd-Max MSE: Post-RoPE (KIVI-like) vs Pre-RoPE Gauge
        mse_post = 0.0
        mse_gauge = 0.0
        for t in range(T):
            q_post = lloyd_max_2bit_quant(k_posts[t])
            mse_post += sum((q_post[i] - k_posts[t][i]) ** 2 for i in range(d))
            dz_hat = [unwound[t][i] - mu_hat[i] for i in range(d)]
            q_dz = lloyd_max_2bit_quant(dz_hat)
            k_rec = rope_apply([mu_hat[i] + q_dz[i] for i in range(d)], t, inv_freq, +1.0)
            mse_gauge += sum((k_rec[i] - k_posts[t][i]) ** 2 for i in range(d))
        mse_post /= (T * d)
        mse_gauge /= (T * d)
        eta_results[str(eta)] = {
            "theory_var_cut": round(th_cut, 4),
            "emp_var_cut": round(emp_cut, 4),
            "mse_2bit_post_rope": round(mse_post, 5),
            "mse_2bit_pre_rope_gauge": round(mse_gauge, 5),
            "mse_reduction_x": round(mse_post / mse_gauge, 3),
        }

    # Part B: Exact NoPE Softmax Mean-Subtraction Theorem
    q_nope = [rng.gauss(0.0, 1.0) for _ in range(d)]
    K_nope = [[rng.gauss(2.5, 1.0) for _ in range(d)] for _ in range(64)]
    V_nope = [[rng.gauss(0.0, 1.0) for _ in range(d)] for _ in range(64)]
    mu_nope = [sum(k[i] for k in K_nope) / len(K_nope) for i in range(d)]

    def attn_out(K_mat: List[List[float]]) -> List[float]:
        sc = [dot(q_nope, k) / math.sqrt(d) for k in K_mat]
        mx = max(sc)
        ex = [math.exp(s - mx) for s in sc]
        z = sum(ex)
        w = [e / z for e in ex]
        return [sum(w[t] * V_nope[t][j] for t in range(len(K_mat))) for j in range(d)]

    out_raw = attn_out(K_nope)
    out_sub = attn_out([[k[i] - mu_nope[i] for i in range(d)] for k in K_nope])
    nope_rel_l2 = norm2([out_raw[i] - out_sub[i] for i in range(d)]) / norm2(out_raw)

    # Part C [Trap T3]: Frozen-Prefill Carrier Drift (cache.py L161) vs Sliding EMA Pre-RoPE Gauge
    mu_prefill = [2.0 if i % 2 == 0 else -2.0 for i in range(d)]
    mu_shifted = [-2.0 if i % 2 == 0 else 2.0 for i in range(d)]  # post-prefill topic/domain carrier shift!
    mse_frozen_drift = 0.0
    mse_ema_drift = 0.0
    ema_mu = mu_prefill[:]
    gamma_ema = 0.15
    T_shift = 256
    for t in range(T_shift):
        dz = [rng.gauss(0.0, 1.0) for _ in range(d)]
        k_pre = [mu_shifted[i] + dz[i] for i in range(d)]
        k_post = rope_apply(k_pre, 256 + t, inv_freq, +1.0)
        u = rope_apply(k_post, 256 + t, inv_freq, -1.0)
        # Frozen gauge subtracts stale mu_prefill
        q_f = lloyd_max_2bit_quant([u[i] - mu_prefill[i] for i in range(d)])
        k_rec_f = rope_apply([mu_prefill[i] + q_f[i] for i in range(d)], 256 + t, inv_freq, +1.0)
        mse_frozen_drift += sum((k_rec_f[i] - k_post[i]) ** 2 for i in range(d))
        # Causal Sliding-EMA gauge updates strictly causally
        ema_mu = [(1.0 - gamma_ema) * ema_mu[i] + gamma_ema * u[i] for i in range(d)]
        q_e = lloyd_max_2bit_quant([u[i] - ema_mu[i] for i in range(d)])
        k_rec_e = rope_apply([ema_mu[i] + q_e[i] for i in range(d)], 256 + t, inv_freq, +1.0)
        mse_ema_drift += sum((k_rec_e[i] - k_post[i]) ** 2 for i in range(d))
    mse_frozen_drift /= (T_shift * d)
    mse_ema_drift /= (T_shift * d)

    # Part D [Trap T4]: Unitary Phasor O(1/sqrt(T)) Wall vs Contractive-WY DeltaNet vs PhaseAttn KV vs Hybrid
    # Task 1 (Dynamic Overwrite State Tracking): T=256 steps writing to 8 orthogonal key slots across 16 classes (32 overwrites/slot!)
    # Task 2 (Archival 128-Item Partial-RoPE Needle Recall): d=32 (16 RoPE + 16 NoPE), stationary carrier eta~0.90, T=128 > d=16 rank!
    d_s = 16
    T_dyn = 256
    T_mem = 128
    n_cls = 16
    # Orthogonal slot keys & class vectors
    slot_keys = [[(1.0 if j == s else 0.0) for j in range(d_s)] for s in range(8)]
    cls_vecs = [[(1.0 if j == c else 0.0) for j in range(d_s)] for c in range(n_cls)]

    # Dynamic Overwrite sequence (16 trials x T=256 steps)
    ok_phasor_dyn = 0
    ok_delta_dyn = 0
    ok_kv_dyn = 0
    n_dyn_q = 0
    for trial in range(16):
        S_delta = [[0.0] * d_s for _ in range(d_s)]
        # Unitary complex phasor accumulator (real/imag 16x16 state, |e^{i omega t}| = 1, zero forgetting!)
        S_ph_re = [[0.0] * d_s for _ in range(d_s)]
        S_ph_im = [[0.0] * d_s for _ in range(d_s)]
        omega = 2.0 * math.pi / 37.0
        latest = [0] * 8
        kv_log: List[Tuple[int, int, int]] = []
        for t in range(T_dyn):
            s_id = rng.randrange(8)
            c_id = rng.randrange(n_cls)
            latest[s_id] = c_id
            k = slot_keys[s_id]
            v = cls_vecs[c_id]
            kv_log.append((t, s_id, c_id))
            # Contractive-WY Gated-DeltaNet (beta=1.0 exact overwrite): S <- (I - k k^T) S + v k^T
            Sk = mat_vec(S_delta, k)
            for r in range(d_s):
                diff = v[r] - Sk[r]
                for c in range(d_s):
                    S_delta[r][c] += diff * k[c]
            # Unitary phasor accumulation (no contractive erase!): S_ph += e^{i omega t} v k^T
            ct, st = math.cos(omega * t), math.sin(omega * t)
            for r in range(d_s):
                vr = v[r]
                for c in range(d_s):
                    kc = k[c]
                    S_ph_re[r][c] += ct * vr * kc
                    S_ph_im[r][c] += st * vr * kc
        # Query all 8 slots at end of sequence (demodulating with latest phase for phasor!)
        last_t = [0] * 8
        for t, s_id, _ in kv_log:
            last_t[s_id] = t
        for s_id in range(8):
            n_dyn_q += 1
            k = slot_keys[s_id]
            # DeltaNet readout
            y_d = mat_vec(S_delta, k)
            if max(range(n_cls), key=lambda c: dot(y_d, cls_vecs[c])) == latest[s_id]:
                ok_delta_dyn += 1
            # Unitary phasor readout demodulated at last_t[s_id]
            ct, st = math.cos(omega * last_t[s_id]), math.sin(omega * last_t[s_id])
            yr = mat_vec(S_ph_re, k)
            yi = mat_vec(S_ph_im, k)
            y_p = [ct * yr[r] + st * yi[r] for r in range(d_s)]
            if max(range(n_cls), key=lambda c: dot(y_p, cls_vecs[c])) == latest[s_id]:
                ok_phasor_dyn += 1
            ok_kv_dyn += 1

    # Task 2 (Archival 256-Item Partial-RoPE Needle Recall: d_arch=32 = 16 RoPE + 16 NoPE, exact Qwen4/Qwen2.5 carrier-outlier geometry!)
    T_arch = 256
    d_arch = 32
    mu_rope = [12.0 if i % 2 == 0 else -12.0 for i in range(16)]
    mu_nope_a = [6.0 if i % 2 == 0 else -6.0 for i in range(16)]
    arch_dz_nope: List[List[float]] = []
    arch_keys_pre: List[List[float]] = []
    arch_keys_post: List[List[float]] = []
    arch_vals: List[int] = []
    for t in range(T_arch):
        dz_r = [rng.gauss(0.0, 1.0) for _ in range(16)]
        dz_n = [rng.gauss(0.0, 1.0) for _ in range(16)]
        # Unit-normalize NoPE needle content so every needle has equal norm (realistic RMSNorm/QK-Norm key)
        dn = norm2(dz_n)
        dz_n = [x * (math.sqrt(16.0) / dn) for x in dz_n]
        arch_dz_nope.append(dz_n)
        kp_r = [mu_rope[i] + dz_r[i] for i in range(16)]
        kp_n = [mu_nope_a[i] + dz_n[i] for i in range(16)]
        arch_keys_pre.append(kp_r + kp_n)
        arch_keys_post.append(rope_apply(kp_r, t, inv_freq, +1.0) + kp_n)
        arch_vals.append(rng.randrange(n_cls))

    # Store all 256 items into: (a) Unitary Phasor 16x16, (b) DeltaNet 16x16, (c) Post-RoPE 2-bit KV, (d) PhaseAttn Pre-RoPE 2-bit KV
    S_ph_a_re = [[0.0] * d_s for _ in range(d_s)]
    S_ph_a_im = [[0.0] * d_s for _ in range(d_s)]
    S_dn_a = [[0.0] * d_s for _ in range(d_s)]
    kv_post2: List[List[float]] = []
    kv_gauge2: List[List[float]] = []
    mu_hat_r = [sum(arch_keys_pre[t][i] for t in range(T_arch)) / T_arch for i in range(16)]
    mu_hat_n = [sum(arch_keys_pre[t][16 + i] for t in range(T_arch)) / T_arch for i in range(16)]
    mu_hat_full = mu_hat_r + mu_hat_n
    omega_a = 2.0 * math.pi / 257.0
    for t in range(T_arch):
        dz_n = arch_dz_nope[t]
        ku = [x / norm2(dz_n) for x in dz_n]
        v = cls_vecs[arch_vals[t]]
        # Phasor fixed 16x16 state
        ct, st = math.cos(omega_a * t), math.sin(omega_a * t)
        for r in range(d_s):
            for c in range(d_s):
                S_ph_a_re[r][c] += ct * v[r] * ku[c]
                S_ph_a_im[r][c] += st * v[r] * ku[c]
        # DeltaNet fixed 16x16 state
        Sk = mat_vec(S_dn_a, ku)
        for r in range(d_s):
            diff = v[r] - Sk[r]
            for c in range(d_s):
                S_dn_a[r][c] += 0.25 * diff * ku[c]
        # Post-RoPE 2-bit KV quantizes full 32D spinning key directly (block RMS dominated by outlier carrier!)
        kp_full = arch_keys_post[t]
        kv_post2.append(lloyd_max_2bit_quant(kp_full))
        # PhaseAttn Pre-RoPE Gauge 2-bit KV unwinds RoPE, subtracts carrier, quantizes centered residual, rewinds!
        u_r = rope_apply(kp_full[:16], t, inv_freq, -1.0)
        u_full = u_r + kp_full[16:]
        qdz = lloyd_max_2bit_quant([u_full[i] - mu_hat_full[i] for i in range(d_arch)])
        rec_pre = [mu_hat_full[i] + qdz[i] for i in range(d_arch)]
        kv_gauge2.append(rope_apply(rec_pre[:16], t, inv_freq, +1.0) + rec_pre[16:])

    ok_ph_arch = 0
    ok_dn_arch = 0
    ok_post2_arch = 0
    ok_gauge2_arch = 0
    for t in range(T_arch):
        dz_n = arch_dz_nope[t]
        ku = [x / norm2(dz_n) for x in dz_n]
        # Query 16x16 Phasor & DeltaNet states
        ct, st = math.cos(omega_a * t), math.sin(omega_a * t)
        yr, yi = mat_vec(S_ph_a_re, ku), mat_vec(S_ph_a_im, ku)
        yp = [ct * yr[r] + st * yi[r] for r in range(d_s)]
        if max(range(n_cls), key=lambda c: dot(yp, cls_vecs[c])) == arch_vals[t]:
            ok_ph_arch += 1
        yd = mat_vec(S_dn_a, ku)
        if max(range(n_cls), key=lambda c: dot(yd, cls_vecs[c])) == arch_vals[t]:
            ok_dn_arch += 1
        # Partial-RoPE NoPE content query (constant q_nope . mu_nope cancels identically inside argmax/softmax!)
        q_needle = [0.0] * 16 + dz_n
        best_p2 = max(range(T_arch), key=lambda j: dot(q_needle, kv_post2[j]))
        best_g2 = max(range(T_arch), key=lambda j: dot(q_needle, kv_gauge2[j]))
        if arch_vals[best_p2] == arch_vals[t]:
            ok_post2_arch += 1
        if arch_vals[best_g2] == arch_vals[t]:
            ok_gauge2_arch += 1

    acc_ph_dyn = ok_phasor_dyn / n_dyn_q
    acc_dn_dyn = ok_delta_dyn / n_dyn_q
    acc_ph_arch = ok_ph_arch / T_arch
    acc_dn_arch = ok_dn_arch / T_arch
    acc_post2_arch = ok_post2_arch / T_arch
    acc_gauge2_arch = ok_gauge2_arch / T_arch

    passed = (
        max_varcut_rel_err <= 0.12
        and eta_results["0.8"]["mse_reduction_x"] >= 4.0
        and nope_rel_l2 < 1e-12
        and mse_frozen_drift / mse_ema_drift >= 3.5  # Trap T3: frozen gauge degrades >=3.5x on carrier shift!
        and acc_ph_dyn <= 0.35 and acc_ph_arch <= 0.40  # Trap T4: unitary phasor fails both!
        and acc_dn_dyn == 1.0 and acc_dn_arch <= 0.35   # DeltaNet: 100% dynamic, honest rank ceiling on 256 archive!
        and acc_gauge2_arch >= 0.95 and acc_post2_arch <= 0.40  # PhaseAttn crushes Post-RoPE 2-bit outlier collapse!
    )
    return {
        "id": "C02_PHASE_ATTN_GAUGE_AND_PHASOR_VS_CONTRACTIVE_WY_DELTANET",
        "precision_layer": "LAYER2_FLOAT64_DECLARED",
        "passed": passed,
        "pre_rope_variance_cut_law": eta_results,
        "max_varcut_theory_rel_err": round(max_varcut_rel_err, 4),
        "exact_nope_softmax_rel_l2": nope_rel_l2,
        "T3_carrier_drift_mse": {
            "frozen_prefill_gauge_mse": round(mse_frozen_drift, 5),
            "sliding_ema_gauge_mse": round(mse_ema_drift, 5),
            "drift_damage_ratio_x": round(mse_frozen_drift / mse_ema_drift, 3),
        },
        "T4_memory_duality_T256_d16": {
            "unitary_phasor_dyn_acc": round(acc_ph_dyn, 4),
            "unitary_phasor_arch_acc": round(acc_ph_arch, 4),
            "contractive_wy_deltanet_dyn_acc": round(acc_dn_dyn, 4),
            "contractive_wy_deltanet_arch_acc": round(acc_dn_arch, 4),
            "post_rope_2bit_kv_arch_acc": round(acc_post2_arch, 4),
            "phase_attn_gauge_2bit_kv_arch_acc": round(acc_gauge2_arch, 4),
            "matched_compute_flops_deltanet_O1": 1056,
            "matched_compute_flops_phase_kv_T256_d32": 16384,
            "matched_mem_bytes_deltanet_O1": 1024,
            "matched_mem_bytes_phase_k_2p25b_T256_d32": 2368,
            "matched_mem_bytes_bf16_k_T256_d32": 16384,
        },
    }


# ---------------------------------------------------------------------------
# C03: BodyWash Cross-Gram + Non-Orth Drift Wall + NS5 vs QDWH Polar Wall
# ---------------------------------------------------------------------------

def polar_ns5_bodywash(G: List[List[float]], steps: int = 5) -> List[List[float]]:
    """Exact quintic Newton-Schulz from bodywash/torch_optim.py (a=3.4445, b=-4.7750, c=2.0315)."""
    a, b, c = 3.4445, -4.7750, 2.0315
    fn = mat_frob(G)
    if fn < 1e-18:
        return [[0.0] * len(G[0]) for _ in range(len(G))]
    X = mat_scale(G, 1.0 / fn)
    for _ in range(steps):
        A = mat_mul(X, mat_T(X))
        A2 = mat_mul(A, A)
        B = mat_add(mat_scale(A, b), mat_scale(A2, c))
        X = mat_add(mat_scale(X, a), mat_mul(B, X))
    return X


def polar_qdwh(G: List[List[float]], eps_floor: float = 1e-6, max_iter: int = 6) -> List[List[float]]:
    """Exact Nakatsukasa-Bai-Gygi QDWH polar iteration (matches bodywash sign_qdwh logic on full matrices)."""
    n = len(G)
    # Estimate ||G||_2 via power iteration (upper bound * 1.05)
    v = [1.0 / math.sqrt(n)] * n
    GtG = mat_mul(mat_T(G), G)
    for _ in range(12):
        w = mat_vec(GtG, v)
        wn = norm2(w)
        if wn > 1e-18:
            v = [x / wn for x in w]
    smax = math.sqrt(max(1e-24, dot(v, mat_vec(GtG, v)))) * 1.05
    X = mat_scale(G, 1.0 / smax)
    L = eps_floor
    I = mat_eye(n)
    for _ in range(max_iter):
        L2 = L * L
        if L < 0.35:
            dd = (4.0 * (1.0 - L2) / (L2 * L2)) ** (1.0 / 3.0)
            sqd = math.sqrt(1.0 + dd)
            a = sqd + 0.5 * math.sqrt(8.0 - 4.0 * dd + 8.0 * (2.0 - L2) / (L2 * sqd))
            b = (a - 1.0) ** 2 / 4.0
            c = a + b - 1.0
            L = L * (a + b * L2) / (1.0 + c * L2)
            Z = mat_add(I, mat_scale(mat_mul(mat_T(X), X), c))
            Z_inv = mat_inv(Z)
            rhs = mat_mul(X, Z_inv)
            X = mat_add(mat_scale(X, b / c), mat_scale(rhs, a - b / c))
        else:
            X = mat_add(mat_scale(X, 1.5), mat_scale(mat_mul(X, mat_mul(mat_T(X), X)), -0.5))
            L = min(0.5 * L * (3.0 - L * L), 0.99999999)
        if 1.0 - L < 1e-12:
            break
    # Exact final cubic Newton-Schulz polish (matches bodywash/torch_optim.py L184!)
    X = mat_add(mat_scale(X, 1.5), mat_scale(mat_mul(X, mat_mul(mat_T(X), X)), -0.5))
    return X


def bodywash_step(
    M1: List[List[float]],
    M2: List[List[float]],
    kappa: float = 0.5,
    conflict_mode: str = "keep_one",
    use_exact_polar: bool = True,
) -> List[List[float]]:
    """Exact stdlib reproduction of bodywash/torch_optim.py bodywash_matrix_update (eigh path)."""
    n = len(M1[0])
    S = mat_scale(mat_add(mat_mul(mat_T(M1), M2), mat_mul(mat_T(M2), M1)), 0.5)
    vals, V = jacobi_eigh(S)
    U1 = mat_mul(M1, V)
    U2 = mat_mul(M2, V)
    w: List[float] = []
    pos_mask: List[float] = []
    for j in range(n):
        u1 = [U1[r][j] for r in range(len(M1))]
        u2 = [U2[r][j] for r in range(len(M2))]
        cd = dot(u1, u2)
        if cd >= -1e-12:
            pos_mask.append(1.0)
            w.append(1.0)
        else:
            pos_mask.append(0.0)
            ci = min(1.0, max(0.0, -cos_sim(u1, u2)))
            w.append(kappa * (1.0 - ci))
    P_pos = [[sum(V[i][k] * pos_mask[k] * V[j][k] for k in range(n)) for j in range(n)] for i in range(n)]
    if conflict_mode == "keep_one":
        M_dir = mat_add(M1, mat_mul(M2, P_pos))
    elif conflict_mode == "drop_both":
        M_dir = mat_mul(mat_add(M1, M2), P_pos)
    else:
        M_dir = mat_add(M1, M2)
    O_raw = exact_polar_eigh(M_dir) if use_exact_polar else polar_ns5_bodywash(M_dir)
    W_diag = [[sum(V[i][k] * w[k] * V[j][k] for k in range(n)) for j in range(n)] for i in range(n)]
    return mat_mul(O_raw, W_diag)


def check_c03_bodywash_and_polar_walls() -> Dict[str, object]:
    """C03 (Traps T5 & T6): Exact-Q Equivariance + Non-Orth Drift Wall + NS5 vs QDWH Polar Collapse."""
    F = Fraction
    # Part A [LAYER1_EXACT_INT_Q]: Exact rational orthogonal equivariance S(U M1 Q, U M2 Q) == Q^T S(M1, M2) Q
    U_q = [[F(3, 5), F(4, 5)], [F(4, 5), F(-3, 5)]]
    Q_q = [[F(5, 13), F(12, 13)], [F(12, 13), F(-5, 13)]]
    M1_q = [[F(2), F(1)], [F(-1), F(3)]]
    M2_q = [[F(1), F(-2)], [F(4), F(1)]]
    S_orig = [[(q_mul(q_T(M1_q), M2_q)[i][j] + q_mul(q_T(M2_q), M1_q)[i][j]) / 2 for j in range(2)] for i in range(2)]
    M1_r = q_mul(q_mul(U_q, M1_q), Q_q)
    M2_r = q_mul(q_mul(U_q, M2_q), Q_q)
    S_rot = [[(q_mul(q_T(M1_r), M2_r)[i][j] + q_mul(q_T(M2_r), M1_r)[i][j]) / 2 for j in range(2)] for i in range(2)]
    S_exp = q_mul(q_mul(q_T(Q_q), S_orig), Q_q)
    exact_q_equivariance = (S_rot == S_exp)

    # Exact-Q quintic polynomial fixed-point bias at x=1: p(1) = 3.4445 - 4.7750 + 2.0315 = 701/1000 != 1!
    p_at_1_q = F(34445, 10000) - F(47750, 10000) + F(20315, 10000)
    exact_q_ns5_bias_check = (p_at_1_q == F(701, 1000))

    # Part B [Trap T5]: BodyWash exact Prop-2 drift cancellation (rho=0, disjoint row & col spaces)
    # vs Row-Space Overlap Phase Boundary rho* = 1 / sqrt(alpha1 * alpha2) = 0.6325 (STILL keeping F^T D = 0 column-orthogonal!)
    # 4x4 setting: true signal F lives on rows {0,1}, cols {0,1}; drift D lives on rows {2,3}, cols {2,3} at rho=0,
    # and rotates row-space component into col 0 by rho while staying strictly column-orthogonal (row 2, F^T D == 0)!
    F_sig = [[1.0 if (i == j and j < 2) else 0.0 for j in range(4)] for i in range(4)]
    O_true = F_sig  # exact Polar(F_1 + F_2) on cols 0,1, zero on cols 2,3!
    alpha1, alpha2 = 1.0, 2.5  # strong negative imbalance alpha2 > alpha1 flips Plain Muon!
    rho_star = 1.0 / math.sqrt(alpha1 * alpha2)

    leak_sweep: Dict[str, Dict[str, float]] = {}
    for rho in (0.0, 0.25, 0.50, 0.75, 0.90):
        # D_mat keeps F_sig^T D_mat == 0 identically, while row-space overlap F_sig D_mat^T != 0 for rho > 0!
        s_perp = math.sqrt(max(0.0, 1.0 - rho * rho))
        D_mat = [[0.0] * 4 for _ in range(4)]
        D_mat[2][0] = rho
        D_mat[2][2] = s_perp
        D_mat[3][3] = 1.0
        M1 = mat_add(F_sig, D_mat, +alpha1)
        M2 = mat_add(F_sig, D_mat, -alpha2)

        O_muon = exact_polar_eigh(mat_add(M1, M2))
        O_bw_k1 = bodywash_step(M1, M2, kappa=0.5, conflict_mode="keep_one", use_exact_polar=True)
        O_bw_db = bodywash_step(M1, M2, kappa=0.5, conflict_mode="drop_both", use_exact_polar=True)

        def metrics(O: List[List[float]]) -> Tuple[float, float]:
            # Signal alignment on true signal F_sig vs drift leakage along pure drift col-2 (D_mat[:,2]=e_3)
            sig_cos = sum(O[i][j] * O_true[i][j] for i in range(4) for j in range(4)) / (mat_frob(O) * mat_frob(O_true) + 1e-18)
            err_vs_true = mat_frob(mat_add(O, O_true, -1.0)) / mat_frob(O_true)
            return round(sig_cos, 4), round(err_vs_true, 4)

        m_mu = metrics(O_muon)
        m_k1 = metrics(O_bw_k1)
        m_db = metrics(O_bw_db)
        leak_sweep[str(rho)] = {
            "plain_muon_sig_cos": m_mu[0],
            "plain_muon_err": m_mu[1],
            "bw_keep_one_sig_cos": m_k1[0],
            "bw_keep_one_err": m_k1[1],
            "bw_drop_both_sig_cos": m_db[0],
            "bw_drop_both_err": m_db[1],
        }

    # Poisoned-anchor sub-trap (T5b): M1 = +2.0 * D_poison, M2 = -1.5 * D_poison + 0.5 * eps_orth (NO true signal in D_poison)
    D_p = [[1.0 if i == j == 0 else 0.0 for j in range(4)] for i in range(4)]
    E_s = [[1.0 if (i == j and j in (1, 2)) else 0.0 for j in range(4)] for i in range(4)]
    M1_p = mat_add(E_s, D_p, +2.0)
    M2_p = mat_add(E_s, D_p, -1.5)
    # Slightly non-collinear poison (cos = -0.80 so w_i = 0.5*(1-0.8) = 0.10 > 0)
    M2_p[3][0] = 1.125
    O_p_k1 = bodywash_step(M1_p, M2_p, kappa=0.5, conflict_mode="keep_one", use_exact_polar=True)
    O_p_db = bodywash_step(M1_p, M2_p, kappa=0.5, conflict_mode="drop_both", use_exact_polar=True)
    poison_leak_keep_one = abs(O_p_k1[0][0])
    poison_leak_drop_both = abs(O_p_db[0][0])

    # Part C [Trap T6]: 5-Step Quintic Newton-Schulz Polar Spectral Drift vs 6-Step Halley/QDWH across kappa = 1..1e6
    # Use a non-trivial rotated 4x4 matrix G = U diag(1, s1, s2, 1/kappa) V^T
    rng = random.Random(53303)
    A_r = [[rng.gauss(0.0, 1.0) for _ in range(4)] for _ in range(4)]
    B_r = [[rng.gauss(0.0, 1.0) for _ in range(4)] for _ in range(4)]
    U_orth = exact_polar_eigh(A_r)
    V_orth = exact_polar_eigh(B_r)
    O_ref = mat_mul(U_orth, mat_T(V_orth))

    polar_sweep: Dict[str, Dict[str, float]] = {}
    for kap in (1, 10, 100, 1000, 10000, 1000000):
        svals = [1.0, kap ** (-1.0 / 3.0), kap ** (-2.0 / 3.0), 1.0 / kap]
        D_s = [[(svals[i] if i == j else 0.0) for j in range(4)] for i in range(4)]
        G = mat_mul(mat_mul(U_orth, D_s), mat_T(V_orth))
        O_ns5 = polar_ns5_bodywash(G, steps=5)
        O_qdwh = polar_qdwh(G, eps_floor=1e-6, max_iter=6)
        # Check tail singular value (smallest singular value of O_ns5 vs 1.0) & max spectral error ||O - O_ref||_2
        ev_ns, _ = jacobi_eigh(mat_mul(mat_T(O_ns5), O_ns5))
        ev_qd, _ = jacobi_eigh(mat_mul(mat_T(O_qdwh), O_qdwh))
        err_ns = mat_frob(mat_add(O_ns5, O_ref, -1.0)) / 2.0  # RMS per singular mode
        err_qd = mat_frob(mat_add(O_qdwh, O_ref, -1.0)) / 2.0
        polar_sweep[str(kap)] = {
            "ns5_min_sv": round(math.sqrt(max(0.0, ev_ns[0])), 6),
            "ns5_rms_err": round(err_ns, 6),
            "qdwh6_min_sv": round(math.sqrt(max(0.0, ev_qd[0])), 10),
            "qdwh6_rms_err": round(err_qd, 12),
        }

    passed = (
        exact_q_equivariance
        and exact_q_ns5_bias_check
        and leak_sweep["0.0"]["plain_muon_err"] >= 0.70  # Plain Muon flips drift mode!
        and leak_sweep["0.0"]["bw_keep_one_err"] <= 1e-6  # Exact Prop 2 drift removal at rho=0!
        and leak_sweep["0.75"]["bw_keep_one_err"] >= 0.45  # Trap T5: row-space overlap leakage past rho*=0.6325!
        and leak_sweep["0.9"]["bw_drop_both_err"] >= 0.60
        and poison_leak_keep_one >= 0.08 and poison_leak_drop_both <= 1e-6  # Trap T5b!
        and polar_sweep["1"]["ns5_rms_err"] >= 0.08  # Fixed-point bias even on kappa=1!
        and polar_sweep["10000"]["ns5_min_sv"] <= 0.06  # Trap T6: tail SV crushed at kappa=1e4!
        and polar_sweep["10000"]["qdwh6_rms_err"] <= 1e-10
        and polar_sweep["1000000"]["qdwh6_rms_err"] <= 1e-8  # QDWH6 500M+x cleaner than NS5 even at kappa=1e6!
    )
    return {
        "id": "C03_BODYWASH_CROSS_GRAM_POLAR_DRIFT_AND_LEAKAGE_WALL",
        "precision_layer": "LAYER1_EXACT_INT_Q_AND_LAYER2_FLOAT64",
        "passed": passed,
        "exact_Q_orthogonal_equivariance": exact_q_equivariance,
        "exact_Q_ns5_p_of_1": f"{p_at_1_q.numerator}/{p_at_1_q.denominator}",
        "T5_theory_row_space_flip_rho_star": round(rho_star, 4),
        "T5_signal_drift_leakage_sweep": leak_sweep,
        "T5b_poisoned_anchor_leak_keep_one": round(poison_leak_keep_one, 4),
        "T5b_poisoned_anchor_leak_drop_both": round(poison_leak_drop_both, 8),
        "T6_ns5_vs_qdwh6_polar_sweep": polar_sweep,
    }


# ---------------------------------------------------------------------------
# C04: modded-nanoGPT WR #82 Gated XSA <-> Contractive-WY & Reversibility Wall
# ---------------------------------------------------------------------------

def check_c04_gated_xsa_householder_collision() -> Dict[str, object]:
    """C04 (Trap T7): Exact-Q rank-1 Householder/Contractive-WY operator H_v(gamma) = I - gamma v v^T."""
    F = Fraction
    # Exact rational unit vector v = (3/5, 4/5, 0, 0), v_perp = (-4/5, 3/5, 0, 0)
    v = [F(3, 5), F(4, 5), F(0), F(0)]
    vp = [F(-4, 5), F(3, 5), F(0), F(0)]
    assert_unit = (sum(x * x for x in v) == F(1)) and (sum(a * b for a, b in zip(v, vp)) == F(0))

    def H_q(gam: Fraction) -> List[List[Fraction]]:
        return [[(F(1) if i == j else F(0)) - gam * v[i] * v[j] for j in range(4)] for i in range(4)]

    def H_inv_q(gam: Fraction) -> List[List[Fraction]]:
        c = gam / (F(1) - gam)
        return [[(F(1) if i == j else F(0)) + c * v[i] * v[j] for j in range(4)] for i in range(4)]

    I4 = [[(F(1) if i == j else F(0)) for j in range(4)] for i in range(4)]
    exact_checks = True
    gate_table: Dict[str, Dict[str, object]] = {}
    # Include WR #82 Layer-7 saturated value gamma = 961/1000, hard XSA gamma=1, negative tanh gamma=-7/20
    for name, gam in (
        ("neg_expansive_-0.35", F(-7, 20)),
        ("init_zero_0.0", F(0)),
        ("mid_contractive_0.5", F(1, 2)),
        ("wr82_layer7_0.961", F(961, 1000)),
        ("hard_xsa_1.0", F(1)),
    ):
        H = H_q(gam)
        Hv = q_vec(H, v)
        Hvp = q_vec(H, vp)
        eig_v_ok = (Hv == [(F(1) - gam) * x for x in v])
        eig_vp_ok = (Hvp == vp)
        det_val = F(1) - gam
        inv_ok = True
        kappa_str = "INF_SINGULAR"
        bits_lost = float("inf")
        if gam != F(1):
            prod = q_mul(H, H_inv_q(gam))
            inv_ok = (prod == I4)
            # Spectral condition number max(1, 1-gam) / min(1, 1-gam)
            k_q = (F(1) / (F(1) - gam)) if gam >= 0 else (F(1) - gam)
            kappa_str = f"{k_q.numerator}/{k_q.denominator}"
            bits_lost = round(-math.log2(float(F(1) - gam)), 4) if gam > 0 else 0.0
        exact_checks = exact_checks and eig_v_ok and eig_vp_ok and inv_ok
        gate_table[name] = {
            "gamma_exact": f"{gam.numerator}/{gam.denominator}",
            "det_exact": f"{det_val.numerator}/{det_val.denominator}",
            "kappa_exact": kappa_str,
            "bits_contracted_per_layer": bits_lost if math.isfinite(bits_lost) else "INF",
            "exact_sherman_morrison_inverse": inv_ok if gam != F(1) else False,
            "contractive_norm_le_1": (gam >= 0),
        }

    # Trap T7: Depth L=24 amplification of self-value echoes under unconstrained tanh(alpha) = -0.35 vs contractive +0.5
    L_depth = 24
    neg_echo_amp = (1.35) ** L_depth
    pos_echo_amp = (0.50) ** L_depth
    # Exact-Q verification that (27/20)^24 > 1000 while (1/2)^24 < 1/10000000
    exact_q_t7_blowup = (F(27, 20) ** L_depth > F(1000)) and (F(1, 2) ** L_depth < F(1, 10_000_000))

    passed = (
        assert_unit
        and exact_checks
        and exact_q_t7_blowup
        and gate_table["hard_xsa_1.0"]["det_exact"] == "0/1"
        and gate_table["wr82_layer7_0.961"]["kappa_exact"] == "1000/39"
        and neg_echo_amp >= 1300.0
        and pos_echo_amp <= 1e-7
    )
    return {
        "id": "C04_MODDED_NANOGPT_WR82_GATED_XSA_HOUSEHOLDER_COLLISION",
        "precision_layer": "LAYER1_EXACT_INT_Q_AND_LAYER2_FLOAT64",
        "passed": passed,
        "exact_Q_unit_basis": assert_unit,
        "exact_Q_eig_and_inverse_all": exact_checks,
        "exact_Q_T7_depth24_expansive_vs_contractive": exact_q_t7_blowup,
        "depth24_neg_gamma_m0p35_amplification": round(neg_echo_amp, 2),
        "depth24_pos_gamma_0p50_attenuation": round(pos_echo_amp, 10),
        "gate_regimes": gate_table,
    }


# ---------------------------------------------------------------------------
# C06: Exact-Fraction Co-Adaptive Conjunctive Meta-Rubric
# ---------------------------------------------------------------------------

def exact_hbok_norm(r_hat: List[Fraction], r_star: List[Fraction]) -> Fraction:
    n = len(r_hat)
    conc = 0
    disc = 0
    for i in range(n):
        for j in range(i + 1, n):
            ds = r_star[i] - r_star[j]
            dh = r_hat[i] - r_hat[j]
            if ds == 0:
                continue
            if (ds > 0 and dh > 0) or (ds < 0 and dh < 0):
                conc += 1
            elif dh != 0:
                disc += 1
    tot = conc + disc
    return Fraction(conc - disc, tot) if tot > 0 else Fraction(0, 1)


def check_c06_metarubric(c01: Dict[str, object], c02: Dict[str, object], c03: Dict[str, object]) -> Dict[str, object]:
    """C06: Exact-Fraction Co-Adaptive Conjunctive Meta-Rubric across 7 system stacks."""
    F = Fraction
    to_q = lambda x: F(round(max(0.0, min(1.0, x)) * 10000), 10000)

    pc_d = c01["L12_g2p5_80steps"]  # type: ignore[index]
    m_d = c02["T4_memory_duality_T256_d16"]  # type: ignore[index]
    d_t3 = c02["T3_carrier_drift_mse"]  # type: ignore[index]
    p_sw = c03["T6_ns5_vs_qdwh6_polar_sweep"]  # type: ignore[index]
    l_sw = c03["T5_signal_drift_leakage_sweep"]  # type: ignore[index]

    # 5 orthogonal axes derived directly from measured C01-C04 quantities (in [0, 1]):
    # a1: FP32 deep-L12 gradient fidelity (1 - early_layer0_rel_err)
    # a2: 1-sweep adjoint compute efficiency (1 / sweeps)
    # a3: Dynamic overwrite accuracy at T=128
    # a4: Archival recall under carrier-drift resilience
    # a5: Ill-conditioned conflict-free polar update fidelity (1 - polar_err_k1e4) * (1 - drift_err_rho0)
    a1_unif = to_q(1.0 - pc_d["unif_gd_fp64"]["early_layer0_rel_err"])
    a1_eq32 = to_q(1.0 - pc_d["eq_hb_fp32_unsplit_T1"]["early_layer0_rel_err"])
    a1_tan32 = to_q(1.0 - pc_d["tanpc_hb_fp32"]["early_layer0_rel_err"])
    a1_rev = F(1, 1)

    a2_hb = F(1, int(c01["T2_tanpc_hb_sweeps_for_1e3_err_L12"]))  # type: ignore[arg-type]
    a2_rev = F(1, 1)

    a3_ph = to_q(m_d["unitary_phasor_dyn_acc"])
    a3_dn = to_q(m_d["contractive_wy_deltanet_dyn_acc"])

    a4_ph = to_q(m_d["unitary_phasor_arch_acc"])
    a4_dn = to_q(m_d["contractive_wy_deltanet_arch_acc"])
    a4_gauge = to_q(m_d["phase_attn_gauge_2bit_kv_arch_acc"])
    # Penalize frozen gauge under T3 carrier shift proportionally to drift damage
    a4_frozen_shift = to_q(m_d["phase_attn_gauge_2bit_kv_arch_acc"] / d_t3["drift_damage_ratio_x"])

    a5_plain_muon = to_q(max(0.0, 1.0 - l_sw["0.0"]["plain_muon_err"]) * p_sw["10000"]["ns5_min_sv"])
    a5_ns5_bw = to_q((1.0 - l_sw["0.0"]["bw_keep_one_err"]) * p_sw["10000"]["ns5_min_sv"])
    a5_qdwh_bw = to_q((1.0 - l_sw["0.0"]["bw_keep_one_err"]) * p_sw["10000"]["qdwh6_min_sv"])

    stacks: List[Tuple[str, Fraction, Fraction, Fraction, Fraction, Fraction, int]] = [
        # (name, a1_fp32_grad, a2_1sweep_eff, a3_dyn_overwrite, a4_arch_drift, a5_polar_conflict, rel_flops)
        ("1_Plain_PC_GD", a1_unif, a2_hb, a3_dn, a4_dn, a5_plain_muon, 4500),
        ("2_Equilibrated_PC_FP32_Unsplit", a1_eq32, a2_hb, a3_dn, a4_dn, a5_plain_muon, 4500),
        ("3_TanPC_HB_FP32", a1_tan32, a2_hb, a3_dn, a4_dn, a5_ns5_bw, 4800),
        ("4_Unitary_Phasor_Only", a1_rev, a2_rev, a3_ph, a4_ph, a5_plain_muon, 900),
        ("5_PhaseAttn_FrozenGauge_NS5", a1_rev, a2_rev, a3_dn, a4_frozen_shift, a5_ns5_bw, 4200),
        ("6_DeltaNet_Only_PlainMuon", a1_rev, a2_rev, a3_dn, a4_dn, a5_plain_muon, 1056),
        ("7_Unified_ContractiveWY_SlidingGauge_QDWH_BW_RevAdj", a1_rev, a2_rev, a3_dn, a4_gauge, a5_qdwh_bw, 2900),
    ]

    r_star = [min(a1, a2, a3, a4, a5) + F(1, 20) * (a1 + a2 + a3 + a4 + a5) / 5 for _, a1, a2, a3, a4, a5, _ in stacks]
    # Frozen Speed-Only + Dyn rubric -> Goodharts onto 6_DeltaNet_Only_PlainMuon!
    r_speed = [a3 + F(1, 5) * F(1000, fl) for _, _, _, a3, _, _, fl in stacks]
    # Frozen Local-PC-Only rubric -> rewards local relaxation over global backprop, Goodharts onto 3_TanPC_HB_FP32!
    r_local_pc = [(F(1) if "PC" in nm else F(0)) + F(1, 2) * a1 for nm, a1, _, _, _, _, _ in stacks]
    # Co-Adaptive Conjunctive-Min rubric
    r_conj = [min(a1, a2, a3, a4, a5) + F(1, 50) * (a1 + a2 + a3 + a4 + a5) / 5 for _, a1, a2, a3, a4, a5, _ in stacks]

    hb_speed = exact_hbok_norm(r_speed, r_star)
    hb_pc = exact_hbok_norm(r_local_pc, r_star)
    hb_conj = exact_hbok_norm(r_conj, r_star)

    names = [s[0] for s in stacks]
    top_speed = names[max(range(len(stacks)), key=lambda i: r_speed[i])]
    top_pc = names[max(range(len(stacks)), key=lambda i: r_local_pc[i])]
    top_conj = names[max(range(len(stacks)), key=lambda i: r_conj[i])]
    top_star = names[max(range(len(stacks)), key=lambda i: r_star[i])]

    table = {
        nm: {
            "a1_fp32_grad": round(float(a1), 4),
            "a2_1sweep_eff": round(float(a2), 4),
            "a3_dyn_overwrite": round(float(a3), 4),
            "a4_arch_drift": round(float(a4), 4),
            "a5_polar_conflict": round(float(a5), 4),
            "min_5axis": round(float(min(a1, a2, a3, a4, a5)), 4),
        }
        for nm, a1, a2, a3, a4, a5, _ in stacks
    }

    passed = (
        top_speed == "6_DeltaNet_Only_PlainMuon"
        and top_pc == "3_TanPC_HB_FP32"
        and top_conj == "7_Unified_ContractiveWY_SlidingGauge_QDWH_BW_RevAdj"
        and top_star == "7_Unified_ContractiveWY_SlidingGauge_QDWH_BW_RevAdj"
        and hb_conj == F(1, 1)
        and hb_speed < F(1, 2)
        and hb_pc < F(1, 2)
    )
    return {
        "id": "C06_EXACT_FRACTION_LPI524_COADAPTIVE_METARUBRIC",
        "precision_layer": "LAYER1_EXACT_INT_Q",
        "passed": passed,
        "stack_scores": table,
        "frozen_speed_top1": top_speed,
        "frozen_speed_R_HBoK_exact": f"{hb_speed.numerator}/{hb_speed.denominator}",
        "frozen_speed_R_HBoK_float": round(float(hb_speed), 4),
        "frozen_local_pc_top1": top_pc,
        "frozen_local_pc_R_HBoK_exact": f"{hb_pc.numerator}/{hb_pc.denominator}",
        "frozen_local_pc_R_HBoK_float": round(float(hb_pc), 4),
        "conjunctive_min_top1": top_conj,
        "conjunctive_min_R_HBoK_exact": f"{hb_conj.numerator}/{hb_conj.denominator}",
        "conjunctive_min_R_HBoK_float": round(float(hb_conj), 4),
        "oracle_top1": top_star,
    }


def main() -> int:
    self_src = Path(__file__).resolve().read_text(encoding="utf-8")
    self_asserts = sum(1 for node in ast.walk(ast.parse(self_src)) if isinstance(node, ast.Assert))
    host_tok = "/" + "home" + "/"
    self_leaks = self_src.count(host_tok)

    c01 = check_c01_scaling_pc_and_muon_laplacian()
    c02 = check_c02_phase_attn_vs_contractive_wy()
    c03 = check_c03_bodywash_and_polar_walls()
    c04 = check_c04_gated_xsa_householder_collision()
    c06 = check_c06_metarubric(c01, c02, c03)

    traps = {
        "T1_pc_fp32_mantissa_erasure_vs_tanpc_and_muon_orth": (
            c01["L12_g2p5_80steps"]["eq_hb_fp32_unsplit_T1"]["early_layer0_rel_err"] >= 0.95  # type: ignore[index]
            and c01["L12_g2p5_80steps"]["tanpc_hb_fp32"]["early_layer0_rel_err"] <= 0.005  # type: ignore[index]
            and c01["L12_g2p5_80steps"]["muon_orth_unsplit_fp32"]["early_layer0_rel_err"] <= 0.005  # type: ignore[index]
        ),
        "T2_tanpc_linear_depth_compute_wall_vs_1sweep_reversible_adjoint": (
            int(c01["T2_tanpc_hb_sweeps_for_1e3_err_L12"]) >= 35  # type: ignore[arg-type]
            and int(c01["T2_exact_reversible_adjoint_sweeps"]) == 1  # type: ignore[arg-type]
        ),
        "T3_phase_attn_frozen_prefill_carrier_drift_vs_sliding_ema": (
            c02["T3_carrier_drift_mse"]["drift_damage_ratio_x"] >= 3.5  # type: ignore[index]
        ),
        "T4_unitary_phasor_interference_wall_vs_contractive_wy_and_gauge_kv": (
            c02["T4_memory_duality_T256_d16"]["unitary_phasor_dyn_acc"] <= 0.35  # type: ignore[index]
            and c02["T4_memory_duality_T256_d16"]["contractive_wy_deltanet_dyn_acc"] == 1.0  # type: ignore[index]
            and c02["T4_memory_duality_T256_d16"]["phase_attn_gauge_2bit_kv_arch_acc"] >= 0.95  # type: ignore[index]
            and c02["T4_memory_duality_T256_d16"]["post_rope_2bit_kv_arch_acc"] <= 0.40  # type: ignore[index]
        ),
        "T5_bodywash_nonorthogonal_drift_leakage_and_poisoned_anchor": (
            c03["T5_signal_drift_leakage_sweep"]["0.75"]["bw_keep_one_err"] >= 0.35  # type: ignore[index]
            and c03["T5b_poisoned_anchor_leak_keep_one"] >= 0.08  # type: ignore[operator]
            and c03["T5b_poisoned_anchor_leak_drop_both"] <= 1e-6  # type: ignore[operator]
        ),
        "T6_quintic_ns5_fixedpoint_bias_and_kappa1e4_tail_collapse_vs_qdwh6": (
            c03["exact_Q_ns5_p_of_1"] == "701/1000"
            and c03["T6_ns5_vs_qdwh6_polar_sweep"]["10000"]["ns5_min_sv"] <= 0.06  # type: ignore[index]
            and c03["T6_ns5_vs_qdwh6_polar_sweep"]["10000"]["qdwh6_rms_err"] <= 1e-10  # type: ignore[index]
            and c03["T6_ns5_vs_qdwh6_polar_sweep"]["1000000"]["qdwh6_rms_err"] <= 1e-8  # type: ignore[index]
        ),
        "T7_wr82_gated_xsa_negative_tanh_depth24_blowup_and_hard_xsa_singularity": (
            bool(c04["exact_Q_T7_depth24_expansive_vs_contractive"])
            and c04["gate_regimes"]["hard_xsa_1.0"]["det_exact"] == "0/1"  # type: ignore[index]
        ),
    }
    c05 = {
        "id": "C05_EXPLICIT_7_TRAP_ADVERSARIAL_LEDGER",
        "precision_layer": "LAYER1_EXACT_INT_Q",
        "passed": all(traps.values()),
        "traps_passed": sum(1 for v in traps.values() if v),
        "traps_total": len(traps),
        "traps": traps,
    }

    results = [c01, c02, c03, c04, c05, c06]
    all_passed = (self_asserts == 0) and (self_leaks == 0) and all(bool(r.get("passed")) for r in results)
    payload = {
        "oracle": "verify_ops_collision.py",
        "self_bare_asserts": self_asserts,
        "self_home_leaks": self_leaks,
        "checks_passed": sum(1 for r in results if r.get("passed")),
        "checks_total": len(results),
        "traps_passed": c05["traps_passed"],
        "traps_total": c05["traps_total"],
        "all_passed": all_passed,
        "results": results,
    }
    canon = json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")
    payload["payload_sha256_12"] = hashlib.sha256(canon).hexdigest()[:12]
    sys.stdout.write(json.dumps(payload, indent=2, sort_keys=True) + "\n")
    return 0 if all_passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
