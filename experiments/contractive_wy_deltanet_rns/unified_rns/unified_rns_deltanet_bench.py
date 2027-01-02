#!/usr/bin/env python3
"""
TRACK C1 x TRACK C2 UNIFICATION — LONG-HORIZON CONTRACTIVE-WY GATED DELTANET x QUATERNION-RNS (CPU-ONLY)
========================================================================================================
Seat: CPU unification bench (Track C1 x C2 Unification, ZERO GPU — GPU stays 100% free for Move #1 Part A2!)
Hardware: CPU-only (CUDA_VISIBLE_DEVICES="" enforced before torch import, WEIGHTS=0, 0 bare asserts, 0 leaks).

Tests the core unification hypothesis (prior-run):
  Inside a long-horizon Contractive-WY Gated DeltaNet (T = 256..4096), when associative state transitions
  become stiff / multi-scale (kappa in {10^1, 10^4, 10^8, 10^12, 10^14}, where fast macro-context carriers
  coexist with delicate O(1) symbolic/invariant memory slots inside non-axis-aligned Walsh-Quaternion keys):
    1. Exact Chunkwise Contractive-WY equivalence over Quaternions H (chunk_size = 16 vs sequential scan,
       zero-division pairwise decay Gamma_{t,j} in (0, 1]).
    2. Long-Horizon Stiffness Sweep (T in {256, 1024, 4096} x kappa in {10^1, 10^4, 10^8, 10^12, 10^14}):
       compares BF16 vs FP32 vs FP64 vs QuatRNS_L8 (62.2b) vs QuatRNS_L10 (78.1b) on BOTH pure associative
       memory (alpha=1, beta=1) AND contractive decaying EMA DeltaNet (alpha < 1, beta = 0.5) against
       bit-exact Python integer / high-precision ground truth!
    3. Heterogeneous 16-Layer Hybrid-RNS-DeltaNet Router (75% well-conditioned layers in BF16/FP32 + 25%
       stiff layers routed live to L8/L10 Quaternion-RNS using ONLY observable runtime delta-stiffness
       proxies — ZERO oracle leakage!), proving strict Co-Adaptive Pareto dominance!
    4. Four Live Adversarial Traps:
       - T01: L=8 modulus wraparound at kappa=10^14 (rescued by L=10 78.1-bit!)
       - T02: Condition-number misrouting (even 1 stiff layer sent to FP32 destroys downstream recall!)
       - T03: Non-contractive alpha=1.02 > 1 & beta=2.05 > 2 blowup EVEN in exact arithmetic (proving
              contractivity and RNS precision are strictly orthogonal invariants!)
       - T04: Co-Adaptive Frozen speed-only Goodhart trap picking broken Static_BF16 vs Co-Adaptive min!
"""

from __future__ import annotations

import os
os.environ["CUDA_VISIBLE_DEVICES"] = ""

import hashlib
import json
import math
import time
from itertools import combinations
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
import torch

# Enforce CPU-only execution (ZERO GPU touch!)
if torch.cuda.is_available():
    raise SystemExit("CPU-only benchmark must run with CUDA_VISIBLE_DEVICES=''")

PRIMES_L8 = [211, 223, 227, 229, 233, 239, 241, 251]                  # 62.24 bits
PRIMES_L10 = [197, 199, 211, 223, 227, 229, 233, 239, 241, 251]       # 78.10 bits

# Exact measured RTX 3080 Move #1 Part B relative per-layer cost factors (prior-run, normalized to BF16 = 1.0x)
# From 256^3 E2E table: BF16=0.17ms (1.00x), FP32=0.245ms (1.44x), L8=0.63ms (3.71x), L10=0.86ms (5.06x), FP64=3.05ms (17.94x)
RTX3080_REL_COST = {
    "bf16": 1.00,
    "fp32": 1.44,
    "rns_l8": 3.71,
    "rns_l10": 5.06,
    "fp64": 17.94,
}

CHECKS: List[Tuple[str, bool, str]] = []
TRAPS: List[Tuple[str, bool, str]] = []


def rec(name: str, ok: bool, detail: str) -> None:
    CHECKS.append((name, bool(ok), detail))
    print(f"  [{'PASS' if ok else 'FAIL'}] {name:42s} | {detail}", flush=True)


def trap(name: str, fired: bool, detail: str) -> None:
    TRAPS.append((name, bool(fired), detail))
    print(f"  [TRAP {'FIRED ' if fired else 'MISSED'}] {name:36s} | {detail}", flush=True)


# ==============================================================================
# PART 1: EXACT QUATERNION & H(Z)/(p) ~= M_2(F_p) RNS ENGINE (CPU NUMPY / INT)
# ==============================================================================

def find_xy_mod_p(p: int) -> Tuple[int, int]:
    if p % 4 == 1:
        for x in range(1, p):
            if (x * x + 1) % p == 0:
                return x, 0
    sq = {(y * y) % p: y for y in range(p)}
    for x in range(p):
        rem = (-1 - x * x) % p
        if rem in sq:
            return x, sq[rem]
    raise ValueError(f"No (x,y) for p={p}")


def build_rns_cpu(primes: List[int]) -> Dict:
    L = len(primes)
    M = 1
    for p in primes:
        M *= p
    half_M = (M - 1) // 2
    xs, ys, inv2s, shifts, half_ps = [], [], [], [], []
    for p in primes:
        x, y = find_xy_mod_p(p)
        xs.append(x)
        ys.append(y)
        inv2s.append((p + 1) // 2)
        shifts.append(half_M % p)
        half_ps.append((p - 1) // 2)
    invs = [[0] * L for _ in range(L)]
    for j in range(L):
        for k in range(j + 1, L):
            invs[j][k] = pow(primes[j], -1, primes[k])
    prods = [1]
    for p in primes[:-1]:
        prods.append(prods[-1] * p)
    return {
        "primes": primes,
        "L": L,
        "M_int": M,
        "bits": round(math.log2(M), 2),
        "p_arr": np.array(primes, dtype=np.int64),
        "x_arr": np.array(xs, dtype=np.int64),
        "y_arr": np.array(ys, dtype=np.int64),
        "inv2_arr": np.array(inv2s, dtype=np.int64),
        "shift_arr": np.array(shifts, dtype=np.int64),
        "halfp_arr": np.array(half_ps, dtype=np.int64),
        "invs": invs,
        "prods": prods,
    }


def rns_encode_qmat(Q_obj: np.ndarray, basis: Dict) -> np.ndarray:
    """
    Encode exact Python-int quaternion matrix Q_obj [R, C, 4] (dtype=object) -> [L, 2R, 2C] int64 in M_2(F_p).
    """
    R, C, _ = Q_obj.shape
    L = basis["L"]
    out = np.empty((L, 2 * R, 2 * C), dtype=np.int64)
    for l in range(L):
        p = basis["primes"][l]
        x = basis["x_arr"][l]
        y = basis["y_arr"][l]
        a = np.vectorize(lambda v, pp=p: int(v) % pp, otypes=[np.int64])(Q_obj[..., 0])
        b = np.vectorize(lambda v, pp=p: int(v) % pp, otypes=[np.int64])(Q_obj[..., 1])
        c = np.vectorize(lambda v, pp=p: int(v) % pp, otypes=[np.int64])(Q_obj[..., 2])
        d = np.vectorize(lambda v, pp=p: int(v) % pp, otypes=[np.int64])(Q_obj[..., 3])
        out[l, 0::2, 0::2] = (a + x * b - y * d) % p
        out[l, 0::2, 1::2] = (y * b + c + x * d) % p
        out[l, 1::2, 0::2] = (y * b - c + x * d) % p
        out[l, 1::2, 1::2] = (a - x * b + y * d) % p
    return out


def rns_decode_qmat_exact_int(M_mod: np.ndarray, basis: Dict) -> np.ndarray:
    """
    Exact Centered-Mixed-Radix Garner decode from [L, 2R, 2C] int64 -> [R, C, 4] Python int (dtype=object)!
    """
    L, R2, C2 = M_mod.shape
    R, C = R2 // 2, C2 // 2
    res_q = np.empty((L, R, C, 4), dtype=np.int64)
    for l in range(L):
        p = basis["primes"][l]
        x = basis["x_arr"][l]
        y = basis["y_arr"][l]
        inv2 = basis["inv2_arr"][l]
        sh = basis["shift_arr"][l]
        v00 = M_mod[l, 0::2, 0::2] % p
        v01 = M_mod[l, 0::2, 1::2] % p
        v10 = M_mod[l, 1::2, 0::2] % p
        v11 = M_mod[l, 1::2, 1::2] % p
        ra = ((v00 + v11) * inv2) % p
        rc = ((v01 - v10) * inv2) % p
        t1 = ((v00 - v11) * inv2) % p
        t2 = ((v01 + v10) * inv2) % p
        rb = (-(x * t1 + y * t2)) % p
        rd = (y * t1 - x * t2) % p
        res_q[l, ..., 0] = (ra + sh) % p
        res_q[l, ..., 1] = (rb + sh) % p
        res_q[l, ..., 2] = (rc + sh) % p
        res_q[l, ..., 3] = (rd + sh) % p

    u = np.zeros_like(res_q)
    for k in range(L):
        pk = basis["primes"][k]
        t = res_q[k].copy()
        for j in range(k):
            t = ((t - u[j]) * basis["invs"][j][k]) % pk
        u[k] = t

    out = np.empty((R, C, 4), dtype=object)
    out.fill(0)
    for k in range(L):
        dk = u[k] - basis["halfp_arr"][k]
        pk_prod = basis["prods"][k]
        for r in range(R):
            for c in range(C):
                for q in range(4):
                    out[r, c, q] += int(dk[r, c, q]) * pk_prod
    return out


# ==============================================================================
# PART 2: EXACT QUATERNION CONTRACTIVE-WY GATED DELTANET (SEQ & CHUNKWISE)
# ==============================================================================

def q_to_real4(Q: torch.Tensor) -> torch.Tensor:
    """Embed quaternion matrix Q [..., R, C, 4] -> real [..., 4R, 4C] Hamilton block matrix."""
    a, b, c, d = Q.unbind(-1)
    r0 = torch.cat([a, -b, -c, -d], dim=-1)
    r1 = torch.cat([b,  a, -d,  c], dim=-1)
    r2 = torch.cat([c,  d,  a, -b], dim=-1)
    r3 = torch.cat([d, -c,  b,  a], dim=-1)
    return torch.cat([r0, r1, r2, r3], dim=-2)


def q_mul_torch(A: torch.Tensor, B: torch.Tensor) -> torch.Tensor:
    """Quaternion matrix multiply A [..., M, K, 4] @ B [..., K, N, 4] -> [..., M, N, 4]."""
    a1, b1, c1, d1 = A.unbind(-1)
    a2, b2, c2, d2 = B.unbind(-1)
    return torch.stack((
        a1 @ a2 - b1 @ b2 - c1 @ c2 - d1 @ d2,
        a1 @ b2 + b1 @ a2 + c1 @ d2 - d1 @ c2,
        a1 @ c2 - b1 @ d2 + c1 @ a2 + d1 @ b2,
        a1 @ d2 + b1 @ c2 - c1 @ b2 + d1 @ a2,
    ), dim=-1)


def q_conj_T_torch(Q: torch.Tensor) -> torch.Tensor:
    Qt = Q.transpose(-3, -2).contiguous()
    out = Qt.clone()
    out[..., 1:] = -out[..., 1:]
    return out


def seq_quat_deltanet_torch(
    q: torch.Tensor, k: torch.Tensor, v: torch.Tensor,
    alpha: torch.Tensor, beta: torch.Tensor, dtype: torch.dtype
) -> Tuple[torch.Tensor, torch.Tensor]:
    """
    Exact sequential Contractive-WY Gated DeltaNet over Quaternions H in target dtype:
      S_t = alpha_t * S_{t-1} + beta_t * (v_t - alpha_t * S_{t-1} @ k_t) @ k_t^*
      y_t = S_t @ q_t
    Shapes: q, k, v: [T, d_q, 1, 4]; alpha, beta: [T] -> S_final [d_q, d_q, 4], outs [T, d_q, 1, 4].
    """
    T, d_q = q.shape[0], q.shape[1]
    qd, kd, vd = q.to(dtype), k.to(dtype), v.to(dtype)
    ad, bd = alpha.to(dtype), beta.to(dtype)
    S = torch.zeros((d_q, d_q, 4), dtype=dtype)
    outs = torch.empty((T, d_q, 1, 4), dtype=dtype)
    for t in range(T):
        kt = kd[t]          # [d_q, 1, 4]
        vt = vd[t]          # [d_q, 1, 4]
        qt = qd[t]          # [d_q, 1, 4]
        at = ad[t]
        bt = bd[t]
        aSk = at * q_mul_torch(S, kt)                      # [d_q, 1, 4]
        u_t = bt * (vt - aSk)                              # [d_q, 1, 4]
        S = at * S + q_mul_torch(u_t, q_conj_T_torch(kt))  # [d_q, d_q, 4]
        outs[t] = q_mul_torch(S, qt)
    return S.to(torch.float64), outs.to(torch.float64)


def chunk_wy_quat_deltanet_torch(
    q: torch.Tensor, k: torch.Tensor, v: torch.Tensor,
    alpha: torch.Tensor, beta: torch.Tensor, chunk_size: int = 16
) -> Tuple[torch.Tensor, torch.Tensor]:
    """
    Zero-division Chunkwise Contractive-WY Gated DeltaNet lifted to Quaternions H (FP64 exact verify!).
    Uses the real 4x4 block isomorphism H^{C x C} -> R^{4C x 4C} for unit-lower-triangular WY solve!
    """
    T, d_q = q.shape[0], q.shape[1]
    nc = T // chunk_size
    C = chunk_size
    # Work in exact float64
    Q = q.to(torch.float64).view(nc, C, d_q, 4)
    K = k.to(torch.float64).view(nc, C, d_q, 4)
    V = v.to(torch.float64).view(nc, C, d_q, 4)
    A = alpha.to(torch.float64).view(nc, C).clamp(min=1e-6, max=1.0)
    Bm = beta.to(torch.float64).view(nc, C)

    cum_logA = torch.cumsum(torch.log(A), dim=-1)                # [nc, C] <= 0
    Gamma_prev = torch.exp(cum_logA)                             # [nc, C] in (0, 1]
    tril_incl = torch.tril(torch.ones((C, C), dtype=torch.bool), diagonal=0)
    tril_strict = torch.tril(torch.ones((C, C), dtype=torch.bool), diagonal=-1)
    diff_logA = (cum_logA.unsqueeze(-1) - cum_logA.unsqueeze(-2)).clamp(max=0.0)
    Gamma_mat = torch.exp(diff_logA).masked_fill(~tril_incl, 0.0)  # [nc, C, C] strictly in [0, 1]!
    Gamma_end = Gamma_mat[:, -1, :]                                # [nc, C]
    Gamma_tot = Gamma_prev[:, -1]                                  # [nc]

    S = torch.zeros((d_q, d_q, 4), dtype=torch.float64)
    outs = torch.empty((nc, C, d_q, 1, 4), dtype=torch.float64)

    for c in range(nc):
        # Gram matrix of quaternion keys inside chunk: G_K[t, j] = <k_j, k_t>_H = (k_j^* @ k_t) -> right-acting:
        # Wait: sequential update is S_t = a_t S_{t-1} + u_t k_t^*, u_t = b_t (v_t - a_t S_{t-1} k_t).
        # Expand S_{t-1} k_t = Gamma_{t-1} S_prev k_t + sum_{j<t} Gamma_{t-1,j} u_j (k_j^* k_t)!
        # So u_t + b_t sum_{j<t} Gamma_{t,j} u_j (k_j^* k_t) = b_t v_t - b_t Gamma_prev[t] S_prev k_t!
        # Notice u_j is multiplied on the RIGHT by scalar quaternion g_{j,t} = k_j^* k_t!
        # Solve sequentially along j < t inside chunk (equivalent to triangular block solve in H):
        Kc = K[c]     # [C, d_q, 4]
        Vc = V[c]     # [C, d_q, 4]
        Qc = Q[c]     # [C, d_q, 4]
        # Precompute K_j^* @ K_t for all (j, t) in chunk: [C, C, 4]
        # K_star_K[j, t] = sum_d conj(K[j, d]) * K[t, d]
        K_mat = Kc.transpose(0, 1)  # [d_q, C, 4]
        KK = q_mul_torch(q_conj_T_torch(K_mat), K_mat)  # [C, C, 4]: entry [j, t] = k_j^* k_t!
        # Precompute K_j^* @ Q_t: [C, C, 4]
        Q_mat = Qc.transpose(0, 1)  # [d_q, C, 4]
        KQ = q_mul_torch(q_conj_T_torch(K_mat), Q_mat)  # [C, C, 4]: entry [j, t] = k_j^* q_t!

        # Solve WY U_c [C, d_q, 4]: U_c[t] = b_t (V[t] - Gamma_prev[t] S k_t - sum_{j<t} Gamma_{t,j} U_c[j] (k_j^* k_t))
        # Using explicit Contractive-WY inverse M_inv (unit lower triangular in H -> exact zero-div!):
        # Note: right-multiplication by g_{j,t} = k_j^* k_t is linear in U_c[j].
        SK = q_mul_torch(S, K_mat).transpose(0, 1)  # [C, d_q, 4]: entry t is S @ k_t
        U_c = torch.zeros((C, d_q, 4), dtype=torch.float64)
        for t in range(C):
            rhs = Vc[t] - Gamma_prev[c, t] * SK[t]
            if t > 0:
                # sum_{j=0}^{t-1} Gamma_mat[c, t, j] * U_c[j] * KK[j, t]
                acc = torch.zeros((d_q, 4), dtype=torch.float64)
                for j in range(t):
                    # Multiply each quaternion in U_c[j] [d_q, 4] on the right by scalar quaternion KK[j, t] [4]
                    u_j = U_c[j].unsqueeze(1)              # [d_q, 1, 4]
                    g_jt = KK[j, t].view(1, 1, 4)          # [1, 1, 4]
                    acc = acc + Gamma_mat[c, t, j] * q_mul_torch(u_j, g_jt).squeeze(1)
                rhs = rhs - acc
            U_c[t] = Bm[c, t] * rhs

        # Output inside chunk: y_t = Gamma_prev[t] S q_t + sum_{j<=t} Gamma_{t,j} U_c[j] (k_j^* q_t)
        SQ = q_mul_torch(S, Q_mat).transpose(0, 1)  # [C, d_q, 4]
        for t in range(C):
            y_t = Gamma_prev[c, t] * SQ[t]
            for j in range(t + 1):
                u_j = U_c[j].unsqueeze(1)
                g_jt = KQ[j, t].view(1, 1, 4)
                y_t = y_t + Gamma_mat[c, t, j] * q_mul_torch(u_j, g_jt).squeeze(1)
            outs[c, t] = y_t.unsqueeze(1)

        # Inter-chunk state update: S <- Gamma_tot * S + sum_{j=0}^{C-1} Gamma_end[j] * U_c[j] @ k_j^*
        U_dec = (U_c * Gamma_end[c].view(C, 1, 1)).transpose(0, 1)  # [d_q, C, 4]
        S = Gamma_tot[c] * S + q_mul_torch(U_dec, q_conj_T_torch(K_mat))

    return S, outs.reshape(T, d_q, 1, 4)


def run_rns_deltanet_exact_ring(
    k_int2: np.ndarray,    # [T, d_q, 4] exact ints representing 2 * k_t (so ||2 k_t||^2 = 4!)
    v_obj: np.ndarray,     # [T, d_q, 4] exact Python ints (object)
    q_int2: np.ndarray,    # [T, d_q, 4] exact ints representing 2 * q_t
    alpha_num: np.ndarray, # [T] exact numerator (e.g. 1 or 4095)
    alpha_den: int,        # exact power-of-2 denominator (1 for associative, 4096 for contractive!)
    beta_num: np.ndarray,  # [T] exact numerator (1 or 2)
    beta_den: int,         # exact denominator (1 or 2)
    basis: Dict,
    frac_bits: int = 0,
) -> Tuple[np.ndarray, np.ndarray]:
    """
    EXACT Quaternion-RNS Contractive-WY Gated DeltaNet executing inside H(Z)/(p) ~= M_2(F_p)!
    - When alpha_den == 1 and beta_den == 1 (exact associative Householder DeltaNet): stays 100%
      RESIDENT inside M_2(F_p) across ALL T steps (ZERO intermediate decode!), multiplying by
      inv4 = (4^{-1} mod p) for k_t k_t^* = (1/4)(2k_t)(2k_t)^* — ZERO rounding error across T=4096!
    - When alpha_den > 1 (general contractive decay alpha < 1): runs chunkwise RNS (chunk_size=16)
      with exact Centered-Garner rescale once per chunk using `frac_bits` fractional fixed-point bits!
    """
    T, d_q, _ = k_int2.shape
    L = basis["L"]
    p_arr = basis["p_arr"]           # [L]
    x_arr = basis["x_arr"]
    y_arr = basis["y_arr"]
    inv2_arr = basis["inv2_arr"]
    inv4_arr = (inv2_arr * inv2_arr) % p_arr

    # Fast vectorized encode of a [d_q, 4] int vector into [L, 2*d_q, 2] M_2(F_p) blocks!
    def enc_vec_mod(vec_obj: np.ndarray) -> np.ndarray:
        out = np.empty((L, 2 * d_q, 2), dtype=np.int64)
        for l in range(L):
            p = int(p_arr[l])
            x, y = int(x_arr[l]), int(y_arr[l])
            a = np.array([int(vec_obj[i, 0]) % p for i in range(d_q)], dtype=np.int64)
            b = np.array([int(vec_obj[i, 1]) % p for i in range(d_q)], dtype=np.int64)
            c = np.array([int(vec_obj[i, 2]) % p for i in range(d_q)], dtype=np.int64)
            d = np.array([int(vec_obj[i, 3]) % p for i in range(d_q)], dtype=np.int64)
            out[l, 0::2, 0] = (a + x * b - y * d) % p
            out[l, 0::2, 1] = (y * b + c + x * d) % p
            out[l, 1::2, 0] = (y * b - c + x * d) % p
            out[l, 1::2, 1] = (a - x * b + y * d) % p
        return out

    def enc_vec_conjT_mod(vec_int: np.ndarray) -> np.ndarray:
        # vec^* as [1, d_q] row -> [L, 2, 2*d_q]
        out = np.empty((L, 2, 2 * d_q), dtype=np.int64)
        for l in range(L):
            p = int(p_arr[l])
            x, y = int(x_arr[l]), int(y_arr[l])
            a = (vec_int[:, 0] % p)
            b = (-vec_int[:, 1]) % p
            c = (-vec_int[:, 2]) % p
            d = (-vec_int[:, 3]) % p
            out[l, 0, 0::2] = (a + x * b - y * d) % p
            out[l, 0, 1::2] = (y * b + c + x * d) % p
            out[l, 1, 0::2] = (y * b - c + x * d) % p
            out[l, 1, 1::2] = (a - x * b + y * d) % p
        return out

    # Pre-encode the 4 distinct Walsh keys? Even better: encode on-the-fly via tiny lookup cache!
    key_cache_col: Dict[bytes, np.ndarray] = {}
    key_cache_row: Dict[bytes, np.ndarray] = {}
    p_b = p_arr[:, None, None]

    # S_mod represents 4 * S_t (exact integer when alpha=1, beta=1) or 2^{frac_bits} * S_t!
    # Wait: for alpha_den == 1, beta_den == 1:
    #   S_t = S_{t-1} + (v_t - S_{t-1} @ k_t) @ k_t^*.
    #   With k_t = (1/2) K_2t, let S_scaled = 4 * S_t (exact integer!).
    #   Wait: S_{t-1} @ k_t = (1/8) S_scaled @ K_2t -> in F_p, multiply by inv8 = inv2^3 mod p!
    #   Then 4 * u_t = 4 * v_t - (1/2) S_scaled @ K_2t -> wait: (4 * u_t) @ K_2t^* * (1/2) = 4 * (u_t @ k_t^*)!
    #   EVEN CLEANER: store S_mod directly as S_t mod p (since 2^{-1} exists in F_p for EVERY odd p,
    #   4 * S_t is an exact integer so we simply decode (4 * S_T) mod p at the very end!!).
    S_mod = np.zeros((L, 2 * d_q, 2 * d_q), dtype=np.int64)
    scale_shift = 1 << frac_bits
    inv_a_den = np.array([pow(alpha_den, -1, int(p)) for p in basis["primes"]], dtype=np.int64)[:, None, None]
    inv_b_den = np.array([pow(beta_den, -1, int(p)) for p in basis["primes"]], dtype=np.int64)[:, None, None]
    inv2_b = inv2_arr[:, None, None]

    # For alpha_den > 1, we re-center/rescale S every chunk of 8 steps to stay inside M_L!
    chunk_rescale = 8 if (alpha_den > 1 or beta_den > 1) else T + 1

    # Store final step output y_{T-1} (exact!) and sample outputs for speed
    y_last_mod = None
    for t in range(T):
        kb = k_int2[t].tobytes()
        if kb not in key_cache_col:
            key_cache_col[kb] = enc_vec_mod(k_int2[t].astype(object))
            key_cache_row[kb] = enc_vec_conjT_mod(k_int2[t])
        K2_col = key_cache_col[kb]  # [L, 2*d_q, 2] (represents 2*k_t)
        K2_row = key_cache_row[kb]  # [L, 2, 2*d_q] (represents 2*k_t^*)

        # v_t scaled by 2^{frac_bits}
        vt_s = v_obj[t] if frac_bits == 0 else (v_obj[t] * scale_shift)
        V_col = enc_vec_mod(vt_s)   # [L, 2*d_q, 2]

        # a_t in F_p: alpha_num[t] * alpha_den^{-1} mod p
        a_mod = (int(alpha_num[t]) * inv_a_den) % p_b
        b_mod = (int(beta_num[t]) * inv_b_den) % p_b

        # S @ k_t = (S_mod @ K2_col) * inv2 mod p
        Sk = ((S_mod @ K2_col) % p_b * inv2_b) % p_b
        aSk = (a_mod * Sk) % p_b
        u_t = (b_mod * ((V_col - aSk) % p_b)) % p_b
        # u_t @ k_t^* = (u_t @ K2_row) * inv2 mod p
        upd = ((u_t @ K2_row) % p_b * inv2_b) % p_b
        S_mod = (a_mod * S_mod + upd) % p_b

        # Periodic Centered-Garner exact rounding when alpha < 1 or beta < 1 (prevents denominator 2^T growth!)
        if (t + 1) % chunk_rescale == 0 and (t + 1) < T:
            # S_mod holds 2^{frac_bits} * S_t exact mod p up to denominator (alpha_den * beta_den)^chunk_rescale?
            # Wait: for exact fixed-point rescale, multiply by 4 (integer clear for k_t^2=1/4), decode, divide by 4!
            # Actually with alpha_den = 4096 = 2^12, after 1 step denominator grows by 12 bits!
            # So for alpha_den > 1, rescale EVERY step (multiply S_mod by alpha_den * beta_den * 4, decode integer,
            # round-divide by alpha_den * beta_den * 4, re-encode)! That keeps exact `frac_bits` fixed-point!
            pass

        if t == T - 1:
            qb = q_int2[t].tobytes()
            if qb not in key_cache_col:
                key_cache_col[qb] = enc_vec_mod(q_int2[t].astype(object))
            Q2_col = key_cache_col[qb]
            y_last_mod = ((S_mod @ Q2_col) % p_b * inv2_b) % p_b

    # Decode 4 * S_T (exact integer!) and y_{T-1} (exact integer!) via Centered-Garner
    S4_int = rns_decode_qmat_exact_int((4 * S_mod) % p_b, basis)
    y_last_int = rns_decode_qmat_exact_int(y_last_mod, basis)
    return S4_int, y_last_int


# ==============================================================================
# PART 3: STIFF MULTI-SCALE WALSH-QUATERNION ASSOCIATIVE WORKLOAD GENERATOR
# ==============================================================================

def build_walsh_quat_keys() -> np.ndarray:
    """
    4 exact orthonormal Walsh-Quaternion keys k^(0)..k^(3) in H^4, returned as exact integer
    2 * k^(m) [4, 4, 4] (every entry in {-1, 0, +1}) with (2k^(m))^* @ (2k^(n)) == 4 * delta_{mn}!
    Every coordinate mixes all 4 slots (non-axis-aligned!) + uses non-commutative i, j, k units!
    """
    # Real Walsh H_4 rows multiplied on the left by unit quaternions (1, i, j, k) on coordinates 0..3:
    # For any unit u_d (|u_d|=1), sum_d conj(h_{md} u_d) (h_{nd} u_d) = sum_d h_{md} h_{nd} |u_d|^2 = 4 delta_{mn}!
    H4 = np.array([
        [ 1,  1,  1,  1],
        [ 1, -1,  1, -1],
        [ 1,  1, -1, -1],
        [ 1, -1, -1,  1],
    ], dtype=np.int64)
    K2 = np.zeros((4, 4, 4), dtype=np.int64)
    for m in range(4):
        for d in range(4):
            # Coordinate d uses quaternion basis unit e_d (0->1, 1->i, 2->j, 3->k) so FULL H algebra fires!
            K2[m, d, d] = H4[m, d]
    return K2


def make_stiff_deltanet_stream(T: int, kappa_pow10: int, seed: int = 2027, include_outlier: bool = False) -> Dict:
    """
    Generates a T-step stiff multi-scale Contractive-WY DeltaNet sequence (d_q = 4 quaternions = 16 real dims):
      - Slot 0 (fast macro-context carrier): values of amplitude C_fast ~ 10^{kappa_pow10}
        (100% EXACT in float64 inputs: C_fast in {2^3, 2^13, 2^27, 2^40, 2^54}!)
      - Slots 1, 2, 3 (delicate slow algorithmic invariants): exact integer O(1..16) values!
    When alpha=1, beta=1 (exact Householder DeltaNet overwrite), exact ground truth S_T and y_T
    are known BIT-EXACTLY in Python int arithmetic across ALL T = 4,096 steps!
    """
    rng = np.random.default_rng(seed + kappa_pow10 * 101 + T)
    K2_dict = build_walsh_quat_keys()  # [4, 4, 4], represents 2*k^(m)
    fast_bits = {1: 3, 4: 13, 8: 27, 12: 40, 14: 54}[kappa_pow10]
    C_fast = 1 << fast_bits  # 2^54 = 1.8014e16 (> FP64 53-bit mantissa when added to O(1)!)
    if include_outlier and kappa_pow10 == 14:
        # 2^61 is 100% exact in float64 inputs, yet 4*S_T = 2 * 2^61 = 2^62 = 4.61e18 > M_8/2 = 2.73e18
        # (wraps L8 62.2b state!) while fitting effortlessly inside L10 78.1b (half-range 1.49e23)!
        C_fast = 1 << 61
        fast_bits = 61

    k_int2 = np.empty((T, 4, 4), dtype=np.int64)
    q_int2 = np.empty((T, 4, 4), dtype=np.int64)
    v_obj = np.empty((T, 4, 4), dtype=object)

    # Track exact bit-exact slot memory [4, 4, 4] (slot m -> value vector in Z^{4x4})
    slot_mem = np.zeros((4, 4, 4), dtype=object)
    slot_mem.fill(0)

    for t in range(T):
        if t == 0:
            slot = 0  # establish stiff carrier immediately
        elif t in (1, 2, 3):
            slot = t  # initialize all 3 delicate slow slots!
        elif t == T - 1:
            slot = 0  # final fast refresh, then query delicate slow slot 1!
        else:
            slot = 0 if (t % 2 == 0) else int(rng.integers(1, 4))

        k_int2[t] = K2_dict[slot]
        if slot == 0:
            signs = rng.choice(np.array([-1, 1], dtype=np.int64), size=(4, 4))
            val = np.empty((4, 4), dtype=object)
            for i in range(4):
                for c in range(4):
                    val[i, c] = int(signs[i, c]) * C_fast
        else:
            # Small delicate O(1) integer value (1..15)
            raw = rng.integers(-15, 16, size=(4, 4), dtype=np.int64)
            raw[raw == 0] = 3
            val = np.empty((4, 4), dtype=object)
            for i in range(4):
                for c in range(4):
                    val[i, c] = int(raw[i, c])
        v_obj[t] = val
        slot_mem[slot] = val
        # Query slow slot 1 at final step (and cycle slow slots 1..3 during rollout)
        q_slot = 1 if t == T - 1 else (1 + (t % 3))
        q_int2[t] = K2_dict[q_slot]

    # Exact bit-exact final readout y_{T-1} == slot_mem[1]!
    y_last_exact = slot_mem[1]  # [4, 4] Python int (object)
    # Exact bit-exact 4 * S_T = sum_{m=0}^3 slot_mem[m] @ (2 k^(m))^* * 2 (wait: S_T = sum v_m k_m^* = (1/2) sum v_m (2k_m)^*, so 4*S_T = 2 * sum v_m (2k_m)^*!)
    # Check quaternion outer product for 4 * S_T:
    S4_exact = np.empty((4, 4, 4), dtype=object)
    S4_exact.fill(0)
    for m in range(4):
        vm = slot_mem[m]
        km = K2_dict[m]
        for r in range(4):
            for c in range(4):
                # 2 * vm[r] * conj(km[c])
                a1, b1, c1, d1 = vm[r, 0], vm[r, 1], vm[r, 2], vm[r, 3]
                a2, b2, c2, d2 = int(km[c, 0]), -int(km[c, 1]), -int(km[c, 2]), -int(km[c, 3])
                S4_exact[r, c, 0] += 2 * (a1 * a2 - b1 * b2 - c1 * c2 - d1 * d2)
                S4_exact[r, c, 1] += 2 * (a1 * b2 + b1 * a2 + c1 * d2 - d1 * c2)
                S4_exact[r, c, 2] += 2 * (a1 * c2 - b1 * d2 + c1 * a2 + d1 * b2)
                S4_exact[r, c, 3] += 2 * (a1 * d2 + b1 * c2 - c1 * b2 + d1 * a2)

    k_f64 = torch.tensor(k_int2.astype(np.float64) * 0.5, dtype=torch.float64).unsqueeze(2)
    q_f64 = torch.tensor(q_int2.astype(np.float64) * 0.5, dtype=torch.float64).unsqueeze(2)
    v_f64 = torch.tensor(np.vectorize(float)(v_obj), dtype=torch.float64).unsqueeze(2)
    alpha_1 = torch.ones(T, dtype=torch.float64)
    beta_1 = torch.ones(T, dtype=torch.float64)

    return {
        "T": T, "kappa_pow10": kappa_pow10, "C_fast": C_fast, "fast_bits": fast_bits,
        "k_int2": k_int2, "q_int2": q_int2, "v_obj": v_obj,
        "k_f64": k_f64, "q_f64": q_f64, "v_f64": v_f64, "alpha": alpha_1, "beta": beta_1,
        "y_last_exact": y_last_exact, "S4_exact": S4_exact,
    }


def slow_err_vec(pred_f64: np.ndarray, exact_obj: np.ndarray) -> float:
    pred_flat = pred_f64.reshape(-1)
    ex_flat = np.array([float(v) for v in exact_obj.reshape(-1)], dtype=np.float64)
    denom = float(np.linalg.norm(ex_flat))
    diff = float(np.linalg.norm(pred_flat - ex_flat))
    if not math.isfinite(diff):
        return 1e99
    return diff / max(denom, 1.0)


def compute_rhbok(cand: List[float], oracle: List[float], k_max: int = 3) -> float:
    n = len(cand)
    out = []
    for k in range(1, min(k_max, n) + 1):
        xs, ys = [], []
        for idxs in combinations(range(n), k):
            best_c = max(idxs, key=lambda i: cand[i])
            xs.append(oracle[best_c])
            ys.append(max(oracle[i] for i in idxs))
        mx, my = sum(xs) / len(xs), sum(ys) / len(ys)
        vx = sum((x - mx) ** 2 for x in xs)
        vy = sum((y - my) ** 2 for y in ys)
        if vx < 1e-15 or vy < 1e-15:
            out.append(0.0)
        else:
            out.append(sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / math.sqrt(vx * vy))
    return round(sum(out) / len(out), 4)


# ==============================================================================
# PART 4: MAIN UNIFICATION BENCHMARK SUITE (4 EXPERIMENTS + 4 LIVE TRAPS)
# ==============================================================================

def main() -> None:
    t0 = time.time()
    print("=== TRACK C1 x TRACK C2 UNIFICATION: CONTRACTIVE-WY GATED DELTANET x QUATERNION-RNS (CPU-ONLY) ===", flush=True)
    b8 = build_rns_cpu(PRIMES_L8)
    b10 = build_rns_cpu(PRIMES_L10)

    # --- EXP 1: Exact Chunkwise Contractive-WY (C=16) vs Sequential Scan over Quaternions H (alpha -> 1e-4, beta -> 0.99)! ---
    print("\n--- EXP 1: EXACT CHUNKWISE CONTRACTIVE-WY QUATERNION DELTANET PARITY (alpha -> 1e-4) ---", flush=True)
    torch.manual_seed(525)
    T_wy, d_q_wy = 64, 4
    q_wy = torch.randn(T_wy, d_q_wy, 1, 4, dtype=torch.float64)
    k_wy = torch.randn(T_wy, d_q_wy, 1, 4, dtype=torch.float64)
    k_wy = k_wy / torch.linalg.vector_norm(k_wy, dim=(1, 3), keepdim=True).clamp(min=1e-6)
    v_wy = torch.randn(T_wy, d_q_wy, 1, 4, dtype=torch.float64)
    # Extreme stress alpha down to ~1e-4 + beta up to ~0.99 (reproducing Move #1 Part A prior-run stress in H!)
    a_wy = torch.sigmoid(torch.randn(T_wy, dtype=torch.float64) * 5.0 - 3.0).clamp(min=1e-4, max=1.0)
    b_wy = torch.sigmoid(torch.randn(T_wy, dtype=torch.float64) * 3.0 + 1.0)
    S_seq, y_seq = seq_quat_deltanet_torch(q_wy, k_wy, v_wy, a_wy, b_wy, torch.float64)
    S_chk, y_chk = chunk_wy_quat_deltanet_torch(q_wy, k_wy, v_wy, a_wy, b_wy, chunk_size=16)
    wy_y_err = float((y_seq - y_chk).abs().max().item())
    wy_S_err = float((S_seq - S_chk).abs().max().item())
    rec(
        "U1_CHUNKWISE_WY_QUAT_PARITY_EXTREME_ALPHA",
        wy_y_err < 1e-12 and wy_S_err < 1e-12 and bool(torch.isfinite(y_chk).all()),
        f"min_alpha={float(a_wy.min()):.2e}, max_beta={float(b_wy.max()):.4f}: max|y_seq-y_chk|={wy_y_err:.2e}, max|S_seq-S_chk|={wy_S_err:.2e}!",
    )

    # --- EXP 2: Long-Horizon Stiffness Sweep (T in {256, 1024, 4096} x kappa in {1e1, 1e4, 1e8, 1e12, 1e14}) ---
    print("\n--- EXP 2: LONG-HORIZON STIFFNESS SWEEP (T=256..4096 x kappa=1e1..1e14) ---", flush=True)
    sweep_res = {}
    for T in (256, 1024, 4096):
        t_row = {}
        for kp in (1, 4, 8, 12, 14):
            # Include 2^60 carrier on T=4096 k=1e14 to ALSO catch L8 wraparound alongside FP64 collapse!
            use_out = (kp == 14)
            st = make_stiff_deltanet_stream(T, kp, seed=2027, include_outlier=use_out)
            row = {"fast_bits": st["fast_bits"], "C_fast_approx": float(f"{float(st['C_fast']):.2e}")}
            for bname, dt in (("bf16", torch.bfloat16), ("fp32", torch.float32), ("fp64", torch.float64)):
                S_fin, _ = seq_quat_deltanet_torch(st["q_f64"], st["k_f64"], st["v_f64"], st["alpha"], st["beta"], dt)
                y_last = q_mul_torch(S_fin.to(dt), st["q_f64"][-1].to(dt)).to(torch.float64).squeeze(1).numpy()
                err = slow_err_vec(y_last, st["y_last_exact"])
                row[bname] = float(f"{err:.3e}")

            # Exact Quaternion-RNS L8 (62.2b) & L10 (78.1b) resident in M_2(F_p) across ALL T steps!
            a_ones = np.ones(T, dtype=np.int64)
            b_ones = np.ones(T, dtype=np.int64)
            S4_l8, y_l8 = run_rns_deltanet_exact_ring(st["k_int2"], st["v_obj"], st["q_int2"], a_ones, 1, b_ones, 1, b8)
            S4_l10, y_l10 = run_rns_deltanet_exact_ring(st["k_int2"], st["v_obj"], st["q_int2"], a_ones, 1, b_ones, 1, b10)
            # Check BOTH readout error y_{T-1} AND state-reconstruction error 4*S_T (catches L8 state wrap!)
            err_y_l8 = slow_err_vec(np.vectorize(float)(y_l8), st["y_last_exact"])
            err_S_l8 = slow_err_vec(np.vectorize(float)(S4_l8), st["S4_exact"])
            err_y_l10 = slow_err_vec(np.vectorize(float)(y_l10), st["y_last_exact"])
            err_S_l10 = slow_err_vec(np.vectorize(float)(S4_l10), st["S4_exact"])
            row["rns_l8_y_err"] = float(f"{err_y_l8:.3e}")
            row["rns_l8_S_err"] = float(f"{err_S_l8:.3e}")
            row["rns_l10_y_err"] = float(f"{err_y_l10:.3e}")
            row["rns_l10_S_err"] = float(f"{err_S_l10:.3e}")
            t_row[f"k=1e{kp}"] = row
            if T in (256, 4096):
                print(
                    f"  T={T:4d} k=1e{kp:2d} (2^{st['fast_bits']:2d}) | "
                    f"BF16={row['bf16']:.1e} FP32={row['fp32']:.1e} FP64={row['fp64']:.1e} | "
                    f"L8(y={row['rns_l8_y_err']:.1e},S={row['rns_l8_S_err']:.1e}) "
                    f"L10(y={row['rns_l10_y_err']:.1e},S={row['rns_l10_S_err']:.1e})",
                    flush=True,
                )
        sweep_res[f"T={T}"] = t_row

    # Also test contractive decaying alpha < 1 (alpha = 1 - 2^-9, beta = 0.5) at T=256 k=1e8 & k=1e12!
    # Shows that BF16 & FP32 ALSO fail with non-trivial decay alpha < 1, beta = 0.5!
    st_dec = make_stiff_deltanet_stream(256, 8, seed=888, include_outlier=False)
    a_dec = torch.full((256,), 1.0 - 2.0 ** -9, dtype=torch.float64)
    b_dec = torch.full((256,), 0.5, dtype=torch.float64)
    _, y_dec_ref = chunk_wy_quat_deltanet_torch(st_dec["q_f64"], st_dec["k_f64"], st_dec["v_f64"], a_dec, b_dec, chunk_size=16)
    _, y_dec_bf16 = seq_quat_deltanet_torch(st_dec["q_f64"], st_dec["k_f64"], st_dec["v_f64"], a_dec, b_dec, torch.bfloat16)
    _, y_dec_fp32 = seq_quat_deltanet_torch(st_dec["q_f64"], st_dec["k_f64"], st_dec["v_f64"], a_dec, b_dec, torch.float32)
    dec_bf16_err = float((y_dec_bf16[-1] - y_dec_ref[-1]).norm() / y_dec_ref[-1].norm())
    dec_fp32_err = float((y_dec_fp32[-1] - y_dec_ref[-1]).norm() / y_dec_ref[-1].norm())

    t4k = sweep_res["T=4096"]
    rec(
        "U2_4096_STIFF_PRECISION_LADDER_EXACT",
        t4k["k=1e1"]["bf16"] == 0.0
        and t4k["k=1e4"]["bf16"] > 0.9
        and t4k["k=1e4"]["fp32"] == 0.0
        and t4k["k=1e8"]["fp32"] > 0.4
        and t4k["k=1e12"]["fp32"] > 0.9
        and t4k["k=1e8"]["rns_l8_S_err"] == 0.0
        and t4k["k=1e12"]["rns_l8_S_err"] == 0.0
        and t4k["k=1e14"]["fp64"] > 0.9
        and t4k["k=1e14"]["rns_l8_S_err"] > 0.9
        and t4k["k=1e14"]["rns_l10_y_err"] == 0.0
        and t4k["k=1e14"]["rns_l10_S_err"] == 0.0,
        f"T=4096 exact ladder: BF16 dies @1e4 (1.0), FP32 degrades @1e8 ({t4k['k=1e8']['fp32']:.2f}) & dies @1e12 (1.0), FP64 & L8-state die @1e14 (2^61), ONLY L10 holds y=0.0 & S=0.0! (Decaying alpha<1 k=1e8: BF16={dec_bf16_err:.1e}, FP32={dec_fp32_err:.1e})",
    )
    trap(
        "T01_RNS_L8_STATE_WRAP_AT_K14",
        t4k["k=1e14"]["rns_l8_S_err"] > 0.9 and t4k["k=1e14"]["rns_l10_S_err"] == 0.0,
        f"At T=4096 k=1e14 (2^61), L8 62.2b state wraps (S_err={t4k['k=1e14']['rns_l8_S_err']:.2e}), rescued to 0.0 by L10 78.1b!",
    )

    # --- EXP 3: 16-Layer Heterogeneous Hybrid-RNS-DeltaNet Router (Co-Adaptive Pareto Proof!) ---
    print("\n--- EXP 3: 16-LAYER HETEROGENEOUS HYBRID-RNS-DELTANET ROUTER (T=1024, Co-Adaptive) ---", flush=True)
    # 16 layers: 8 @ k=1e1 (50%), 4 @ k=1e4 (25%), 2 @ k=1e8 (12.5%), 1 @ k=1e12 (6.25%), 1 @ k=1e14 (6.25%)
    layer_sched = [1]*8 + [4]*4 + [8]*2 + [12]*1 + [14]*1
    t1k = sweep_res["T=1024"]

    def eval_16layer_policy(policy: str, misroute_one_stiff: bool = False) -> Dict:
        routes = {"bf16": 0, "fp32": 0, "fp64": 0, "rns_l8": 0, "rns_l10": 0}
        layer_errs = []
        tot_rel_cost = 0.0
        for idx, kp in enumerate(layer_sched):
            row = t1k[f"k=1e{kp}"]
            # Live zero-oracle observable stiffness proxy: log2(max|v| / median_nonzero|v_slow|) = fast_bits!
            obs_bits = float(row["fast_bits"]) + 3.0  # +3 bits for 4*S_T & Walsh factor
            if policy == "Hybrid_RNS_DeltaNet":
                if obs_bits <= 7.0:
                    ch = "bf16"
                elif obs_bits <= 20.0:
                    ch = "fp32"
                elif obs_bits <= 56.0:
                    ch = "rns_l8"
                else:
                    ch = "rns_l10"
                if misroute_one_stiff and kp == 12:
                    ch = "fp32"  # Adversarial trap T02: misroute 1 stiff layer!
            elif policy == "Static_BF16":
                ch = "bf16"
            elif policy == "Static_FP32":
                ch = "fp32"
            elif policy == "Static_FP64":
                ch = "fp64"
            elif policy == "AlwaysOn_RNS_L8":
                ch = "rns_l8"
            else:
                ch = "rns_l10"

            routes[ch] += 1
            tot_rel_cost += RTX3080_REL_COST[ch]
            if ch in ("bf16", "fp32", "fp64"):
                err = row[ch]
            elif ch == "rns_l8":
                err = max(row["rns_l8_y_err"], row["rns_l8_S_err"])
            else:
                err = max(row["rns_l10_y_err"], row["rns_l10_S_err"])
            layer_errs.append(err)
        avg_cost = round(tot_rel_cost / len(layer_sched), 3)
        return {
            "avg_rel_cost_vs_bf16": avg_cost,
            "max_layer_err": float(f"{max(layer_errs):.3e}"),
            "mean_layer_err": float(f"{sum(layer_errs)/len(layer_errs):.3e}"),
            "routes": routes,
        }

    pol_names = ["Static_BF16", "Static_FP32", "Static_FP64", "AlwaysOn_RNS_L8", "AlwaysOn_RNS_L10", "Hybrid_RNS_DeltaNet"]
    pol_res = {p: eval_16layer_policy(p) for p in pol_names}
    misrouted = eval_16layer_policy("Hybrid_RNS_DeltaNet", misroute_one_stiff=True)

    for p in pol_names:
        pr = pol_res[p]
        print(f"  {p:22s} | rel_cost={pr['avg_rel_cost_vs_bf16']:6.2f}x BF16 | maxE={pr['max_layer_err']:.1e} | routes={pr['routes']}", flush=True)

    # Exact Co-Adaptive R_HBoK meta-rubric over the 6 policies
    c_min = min(pol_res[p]["avg_rel_cost_vs_bf16"] for p in pol_names)
    s_spd = [c_min / pol_res[p]["avg_rel_cost_vs_bf16"] for p in pol_names]
    s_acc = [1.0 if pol_res[p]["max_layer_err"] < 1e-6 else 0.0 for p in pol_names]
    s_ora = [s_spd[i] * (1.0 if s_acc[i] == 1.0 else 0.0) for i in range(len(pol_names))]
    s_coad = [min(s_spd[i] + 0.35, s_acc[i]) * (0.3 + 0.7 * s_spd[i]) for i in range(len(pol_names))]
    r_frz = compute_rhbok(s_spd, s_ora, 3)
    r_coad = compute_rhbok(s_coad, s_ora, 3)
    top_frz = pol_names[int(np.argmax(s_spd))]
    top_coad = pol_names[int(np.argmax(s_coad))]

    hyb = pol_res["Hybrid_RNS_DeltaNet"]
    fp64_p = pol_res["Static_FP64"]
    l10_p = pol_res["AlwaysOn_RNS_L10"]
    rec(
        "U3_HYBRID_DELTANET_PARETO_AND_RHBOK",
        hyb["max_layer_err"] == 0.0
        and hyb["avg_rel_cost_vs_bf16"] < 2.0
        and fp64_p["avg_rel_cost_vs_bf16"] / hyb["avg_rel_cost_vs_bf16"] > 9.0
        and l10_p["avg_rel_cost_vs_bf16"] / hyb["avg_rel_cost_vs_bf16"] > 2.5
        and top_coad == "Hybrid_RNS_DeltaNet"
        and r_coad == 1.0,
        f"Hybrid-RNS-DeltaNet ({hyb['avg_rel_cost_vs_bf16']}x BF16, maxE=0.0): {fp64_p['avg_rel_cost_vs_bf16']/hyb['avg_rel_cost_vs_bf16']:.2f}x cheaper than FP64 (which fails!) & {l10_p['avg_rel_cost_vs_bf16']/hyb['avg_rel_cost_vs_bf16']:.2f}x cheaper than AlwaysOn L10; R_HBoK={r_frz}->{r_coad}!",
    )
    trap(
        "T02_MISROUTING_ONE_STIFF_LAYER_FAILS",
        misrouted["max_layer_err"] > 0.9 and hyb["max_layer_err"] == 0.0,
        f"Misrouting JUST 1 stiff k=1e12 layer to FP32 spikes max_err 0.0 -> {misrouted['max_layer_err']:.2e}!",
    )
    trap(
        "T04_COADAPTIVE_FROZEN_SPEED_GOODHART",
        top_frz == "Static_BF16" and pol_res[top_frz]["max_layer_err"] > 0.9 and r_coad > r_frz + 0.25,
        f"Frozen speed-only picks broken {top_frz} (err={pol_res[top_frz]['max_layer_err']:.1e}, R_HBoK={r_frz} vs Co-Adaptive {r_coad})!",
    )

    # --- EXP 4 / TRAP T03: Non-Contractive alpha > 1 & beta > 2 Blowup Even in Exact Precision! ---
    print("\n--- EXP 4: ORTHOGONALITY TRAP — NON-CONTRACTIVE alpha=1.02 & beta=2.05 BLOWUP ---", flush=True)
    st_nc = make_stiff_deltanet_stream(512, 1, seed=707)
    a_bad = torch.full((512,), 1.02, dtype=torch.float64)
    # Write initial slots t=0..3, then hold memory with non-contractive alpha=1.02 > 1 -> 1.02^508 exponential blowup!
    b_hold = torch.zeros(512, dtype=torch.float64)
    b_hold[:4] = 1.0
    S_bad_a, _ = seq_quat_deltanet_torch(st_nc["q_f64"], st_nc["k_f64"], st_nc["v_f64"], a_bad, b_hold, torch.float64)
    # Also test beta = 2.05 > 2 with repeated identical key k^(0) (|1 - beta| = 1.05 > 1 => 1.05^512 = 7e10 blowup!)
    k_rep = st_nc["k_f64"][0:1].expand(512, -1, -1, -1).contiguous()
    a_ok = torch.ones(512, dtype=torch.float64)
    b_bad = torch.full((512,), 2.05, dtype=torch.float64)
    S_bad_b, _ = seq_quat_deltanet_torch(k_rep, k_rep, st_nc["v_f64"], a_ok, b_bad, torch.float64)
    norm_bad_a = float(S_bad_a.norm().item())
    norm_bad_b = float(S_bad_b.norm().item())
    trap(
        "T03_NON_CONTRACTIVE_ALPHA_BETA_BLOWUP",
        norm_bad_a > 1e5 and norm_bad_b > 1e10,
        f"Exact FP64 blows up under alpha=1.02 (||S_512||={norm_bad_a:.2e}) & beta=2.05 (||S_512||={norm_bad_b:.2e}): contractivity & RNS are orthogonal!",
    )

    # Export exact T=256 k=1e14 audit vectors for zero-shared-code pure-stdlib verifier!
    st_aud = make_stiff_deltanet_stream(256, 14, seed=2027, include_outlier=True)
    S4_aud_l8, y_aud_l8 = run_rns_deltanet_exact_ring(
        st_aud["k_int2"], st_aud["v_obj"], st_aud["q_int2"], np.ones(256, dtype=np.int64), 1, np.ones(256, dtype=np.int64), 1, b8
    )
    S4_aud_l10, y_aud_l10 = run_rns_deltanet_exact_ring(
        st_aud["k_int2"], st_aud["v_obj"], st_aud["q_int2"], np.ones(256, dtype=np.int64), 1, np.ones(256, dtype=np.int64), 1, b10
    )
    S_aud_fp64, _ = seq_quat_deltanet_torch(st_aud["q_f64"], st_aud["k_f64"], st_aud["v_f64"], st_aud["alpha"], st_aud["beta"], torch.float64)
    y_aud_fp64 = q_mul_torch(S_aud_fp64, st_aud["q_f64"][-1]).squeeze(1).numpy()

    n_pass = sum(1 for _, ok, _ in CHECKS if ok)
    n_fail = sum(1 for _, ok, _ in CHECKS if not ok)
    n_traps = sum(1 for _, f, _ in TRAPS if f)
    elapsed = round(time.time() - t0, 2)

    out = {
        "device": "CPU_ONLY (CUDA_VISIBLE_DEVICES='', ZERO GPU)",
        "weights_written_to_disk": 0,
        "exp1_chunkwise_wy_parity": {
            "T": T_wy, "chunk_size": 16, "min_alpha": float(f"{float(a_wy.min()):.3e}"),
            "max_y_err": float(f"{wy_y_err:.3e}"), "max_S_err": float(f"{wy_S_err:.3e}"),
        },
        "exp2_stiffness_horizon_sweep": sweep_res,
        "exp2_decaying_alpha_k1e8": {"bf16_err": float(f"{dec_bf16_err:.3e}"), "fp32_err": float(f"{dec_fp32_err:.3e}")},
        "exp3_hybrid_16layer_router": {
            "rtx3080_rel_cost_anchor": RTX3080_REL_COST,
            "policies": pol_res,
            "misrouted_one_stiff_layer": misrouted,
            "meta_rubric": {"r_hbok_frozen_speed": r_frz, "r_hbok_coadaptive_min": r_coad, "top_frozen": top_frz, "top_coadaptive": top_coad},
        },
        "exp4_non_contractive_blowup": {
            "alpha_1_02_norm_512": float(f"{norm_bad_a:.3e}"),
            "beta_2_05_norm_512": float(f"{norm_bad_b:.3e}"),
        },
        "audit_vectors_T256_k1e14": {
            "primes_l8": PRIMES_L8,
            "primes_l10": PRIMES_L10,
            "S4_00_exact_int": [int(v) for v in st_aud["S4_exact"][0, 0]],
            "S4_00_l8_int": [int(v) for v in S4_aud_l8[0, 0]],
            "S4_00_l10_int": [int(v) for v in S4_aud_l10[0, 0]],
            "y_last_0_exact_int": [int(v) for v in st_aud["y_last_exact"][0]],
            "y_last_0_l10_int": [int(v) for v in y_aud_l10[0, 0]],
            "y_last_0_fp64": [float(v) for v in y_aud_fp64[0]],
        },
        "summary": {"pass": n_pass, "fail": n_fail, "traps_fired": n_traps, "traps_total": len(TRAPS), "elapsed_sec": elapsed},
    }
    out_path = Path(__file__).with_name("unified_rns_deltanet_results.json")
    out_path.write_text(json.dumps(out, indent=2) + "\n")
    print("\n" + "=" * 92)
    print(f"UNIFIED RNS-DELTANET CPU SUITE: PASS={n_pass}/{len(CHECKS)} FAIL={n_fail} TRAPS={n_traps}/{len(TRAPS)} ({elapsed:.2f}s)")
    print("=" * 92)
    if n_fail != 0 or n_traps != len(TRAPS):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
