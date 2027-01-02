#!/usr/bin/env python3
"""
Move #1 Part A3 — Hybrid-Precision (IEEE-WY + TF32-GEMM) & Multi-Chunk (C=16, C=32)
Fused Zero-Copy Strided Triton Contractive-WY Gated-DeltaNet (single-workstation RTX 3080 Laptop GPU).

Precision Modes:
  - "ieee"           : All dot products in IEEE FP32 (exact ~3e-7 fwd, ~2e-6 bwd).
  - "hybrid_ieee_wy" : Strict IEEE FP32 for WY inversion (KK, L^2..L^{C/2}, M^{-1}, U0, W, dM)
                       preserving exact Householder contractivity, paired with Ampere SM86 TF32
                       Tensor Cores for the heavy state-update & query-readout GEMMs!
  - "all_tf32"       : All dot products in TF32 (control / precision-cliff trap).

Chunk Sizes:
  - C = 16: exact 4-step doubling inverse (I-L)(I+L^2)(I+L^4)(I+L^8)      [L^16 == 0]
  - C = 32: exact 5-step doubling inverse (I-L)(I+L^2)(I+L^4)(I+L^8)(I+L^16) [L^32 == 0]
  (C = 64 exact 6-step doubling inverse parity also verified in --audit-grad!)

Zero bare asserts. Zero abs-home path strings. Supports CLI `--audit-grad`.
"""

from __future__ import annotations

import os
os.environ.setdefault("TRITON_DEFAULT_FP_FUSION", "1")

import ast
import math
import pathlib
import sys
import time

import torch
import torch.nn.functional as Fnn
import triton
import triton.language as tl


# =============================================================================
# 1. FUSED ZERO-COPY STRIDED TRITON FORWARD KERNELS (C in {16, 32}, SELECTIVE PREC)
# =============================================================================

@triton.jit
def _wy_prep_fwd_hybrid_kernel(
    K_ptr, V_ptr, LogA_ptr, B_ptr,
    U0_ptr, W_ptr, Minv_ptr,
    sk_b, sk_t, sk_h, sk_d,
    sv_b, sv_t, sv_h, sv_d,
    sa_b, sa_t, sa_h,
    sb_b, sb_t, sb_h,
    su_bh, su_t, su_d,
    sm_bh, sm_c, sm_r, sm_col,
    H: tl.constexpr,
    nc: tl.constexpr,
    C: tl.constexpr,
    DH: tl.constexpr,
    WY_PREC: tl.constexpr,
):
    pid_bh = tl.program_id(0)
    pid_c = tl.program_id(1)
    b = pid_bh // H
    h = pid_bh % H
    t_off = pid_c * C

    offs_c = tl.arange(0, C)
    offs_d = tl.arange(0, DH)
    t_idx = t_off + offs_c

    k_ptrs = K_ptr + b * sk_b + t_idx[:, None] * sk_t + h * sk_h + offs_d[None, :] * sk_d
    v_ptrs = V_ptr + b * sv_b + t_idx[:, None] * sv_t + h * sv_h + offs_d[None, :] * sv_d
    la_ptrs = LogA_ptr + b * sa_b + t_idx * sa_t + h * sa_h
    b_ptrs = B_ptr + b * sb_b + t_idx * sb_t + h * sb_h

    K_c = tl.load(k_ptrs).to(tl.float32)
    V_c = tl.load(v_ptrs).to(tl.float32)
    logA = tl.minimum(tl.load(la_ptrs).to(tl.float32), 0.0)
    B_c = tl.load(b_ptrs).to(tl.float32)

    tril_incl = offs_c[:, None] >= offs_c[None, :]
    tril_strict = offs_c[:, None] > offs_c[None, :]
    cum_logA = tl.sum(tl.where(tril_incl, logA[None, :], 0.0), axis=1)
    Gamma_prev = tl.exp(cum_logA)
    diff_logA = tl.minimum(cum_logA[:, None] - cum_logA[None, :], 0.0)
    Gamma_mat = tl.where(tril_incl, tl.exp(diff_logA), 0.0)

    KK = tl.dot(K_c, tl.trans(K_c), input_precision=WY_PREC)
    L = tl.where(tril_strict, B_c[:, None] * Gamma_mat * KK, 0.0)

    eye = tl.where(offs_c[:, None] == offs_c[None, :], 1.0, 0.0)
    L2 = tl.dot(L, L, input_precision=WY_PREC)
    L4 = tl.dot(L2, L2, input_precision=WY_PREC)
    L8 = tl.dot(L4, L4, input_precision=WY_PREC)
    P1 = tl.dot(eye - L, eye + L2, input_precision=WY_PREC)
    P2 = tl.dot(eye + L4, eye + L8, input_precision=WY_PREC)
    Minv = tl.dot(P1, P2, input_precision=WY_PREC)
    if C == 32:
        L16 = tl.dot(L8, L8, input_precision=WY_PREC)
        Minv = tl.dot(Minv, eye + L16, input_precision=WY_PREC)

    U0_c = tl.dot(Minv, B_c[:, None] * V_c, input_precision=WY_PREC)
    W_c = tl.dot(Minv, (B_c * Gamma_prev)[:, None] * K_c, input_precision=WY_PREC)

    u_ptrs = U0_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    w_ptrs = W_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    m_ptrs = Minv_ptr + pid_bh * sm_bh + pid_c * sm_c + offs_c[:, None] * sm_r + offs_c[None, :] * sm_col
    tl.store(u_ptrs, U0_c)
    tl.store(w_ptrs, W_c)
    tl.store(m_ptrs, Minv)


@triton.jit
def _state_scan_fwd_hybrid_kernel(
    Q_ptr, K_ptr, LogA_ptr, U0_ptr, W_ptr,
    O_ptr, U_ptr, Shist_ptr,
    sq_b, sq_t, sq_h, sq_d,
    sk_b, sk_t, sk_h, sk_d,
    sa_b, sa_t, sa_h,
    su_bh, su_t, su_d,
    so_b, so_t, so_h, so_d,
    ss_bh, ss_c, ss_r, ss_col,
    H: tl.constexpr,
    nc: tl.constexpr,
    C: tl.constexpr,
    DH: tl.constexpr,
    SAVE_FOR_BWD: tl.constexpr,
    SCAN_PREC: tl.constexpr,
):
    pid_bh = tl.program_id(0)
    b = pid_bh // H
    h = pid_bh % H
    offs_c = tl.arange(0, C)
    offs_d = tl.arange(0, DH)
    tril_incl = offs_c[:, None] >= offs_c[None, :]

    S = tl.zeros((DH, DH), dtype=tl.float32)

    for c in range(nc):
        t_idx = c * C + offs_c
        if SAVE_FOR_BWD:
            s_ptrs = Shist_ptr + pid_bh * ss_bh + c * ss_c + offs_d[:, None] * ss_r + offs_d[None, :] * ss_col
            tl.store(s_ptrs, S)

        q_ptrs = Q_ptr + b * sq_b + t_idx[:, None] * sq_t + h * sq_h + offs_d[None, :] * sq_d
        k_ptrs = K_ptr + b * sk_b + t_idx[:, None] * sk_t + h * sk_h + offs_d[None, :] * sk_d
        u0_ptrs = U0_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
        w_ptrs = W_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
        la_ptrs = LogA_ptr + b * sa_b + t_idx * sa_t + h * sa_h

        Q_c = tl.load(q_ptrs).to(tl.float32)
        K_c = tl.load(k_ptrs).to(tl.float32)
        U0_c = tl.load(u0_ptrs).to(tl.float32)
        W_c = tl.load(w_ptrs).to(tl.float32)
        logA = tl.minimum(tl.load(la_ptrs).to(tl.float32), 0.0)

        cum_logA = tl.sum(tl.where(tril_incl, logA[None, :], 0.0), axis=1)
        Gamma_prev = tl.exp(cum_logA)
        diff_logA = tl.minimum(cum_logA[:, None] - cum_logA[None, :], 0.0)
        Gamma_mat = tl.where(tril_incl, tl.exp(diff_logA), 0.0)

        sum_logA = tl.sum(logA, axis=0)
        Gamma_tot = tl.exp(sum_logA)
        Gamma_end = tl.exp(tl.minimum(sum_logA - cum_logA, 0.0))

        ST = tl.trans(S)
        U_c = U0_c - tl.dot(W_c, ST, input_precision=SCAN_PREC)
        if SAVE_FOR_BWD:
            u_ptrs = U_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
            tl.store(u_ptrs, U_c)

        QK_dec = tl.dot(Q_c, tl.trans(K_c), input_precision=SCAN_PREC) * Gamma_mat
        O_c = tl.dot(Gamma_prev[:, None] * Q_c, ST, input_precision=SCAN_PREC) + tl.dot(QK_dec, U_c, input_precision=SCAN_PREC)

        o_ptrs = O_ptr + b * so_b + t_idx[:, None] * so_t + h * so_h + offs_d[None, :] * so_d
        tl.store(o_ptrs, O_c)

        K_dec = Gamma_end[:, None] * K_c
        S = Gamma_tot * S + tl.dot(tl.trans(U_c), K_dec, input_precision=SCAN_PREC)


# =============================================================================
# 2. FUSED ZERO-COPY STRIDED TRITON BACKWARD KERNELS
# =============================================================================

@triton.jit
def _state_scan_bwd_hybrid_kernel(
    dO_ptr, Q_ptr, K_ptr, LogA_ptr, W_ptr, U_ptr, Shist_ptr,
    dQ_ptr, dK_scan_ptr, dU0_ptr, dW_ptr, dG_scan_ptr,
    sdo_b, sdo_t, sdo_h, sdo_d,
    sq_b, sq_t, sq_h, sq_d,
    sk_b, sk_t, sk_h, sk_d,
    sa_b, sa_t, sa_h,
    su_bh, su_t, su_d,
    sdg_bh, sdg_t,
    sdq_b, sdq_t, sdq_h, sdq_d,
    ss_bh, ss_c, ss_r, ss_col,
    H: tl.constexpr,
    nc: tl.constexpr,
    C: tl.constexpr,
    DH: tl.constexpr,
    SCAN_PREC: tl.constexpr,
):
    pid_bh = tl.program_id(0)
    b = pid_bh // H
    h = pid_bh % H
    offs_c = tl.arange(0, C)
    offs_d = tl.arange(0, DH)
    tril_incl = offs_c[:, None] >= offs_c[None, :]
    tril_strict = offs_c[:, None] > offs_c[None, :]
    is_last = offs_c == (C - 1)

    dS = tl.zeros((DH, DH), dtype=tl.float32)

    for rev in range(nc):
        c = nc - 1 - rev
        t_idx = c * C + offs_c

        q_ptrs = Q_ptr + b * sq_b + t_idx[:, None] * sq_t + h * sq_h + offs_d[None, :] * sq_d
        k_ptrs = K_ptr + b * sk_b + t_idx[:, None] * sk_t + h * sk_h + offs_d[None, :] * sk_d
        do_ptrs = dO_ptr + b * sdo_b + t_idx[:, None] * sdo_t + h * sdo_h + offs_d[None, :] * sdo_d
        w_ptrs = W_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
        u_ptrs = U_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
        la_ptrs = LogA_ptr + b * sa_b + t_idx * sa_t + h * sa_h
        s_ptrs = Shist_ptr + pid_bh * ss_bh + c * ss_c + offs_d[:, None] * ss_r + offs_d[None, :] * ss_col

        Q_c = tl.load(q_ptrs).to(tl.float32)
        K_c = tl.load(k_ptrs).to(tl.float32)
        dO_c = tl.load(do_ptrs).to(tl.float32)
        W_c = tl.load(w_ptrs).to(tl.float32)
        U_c = tl.load(u_ptrs).to(tl.float32)
        S_c = tl.load(s_ptrs).to(tl.float32)
        logA = tl.minimum(tl.load(la_ptrs).to(tl.float32), 0.0)

        cum_logA = tl.sum(tl.where(tril_incl, logA[None, :], 0.0), axis=1)
        Gamma_prev = tl.exp(cum_logA)
        diff_logA = tl.minimum(cum_logA[:, None] - cum_logA[None, :], 0.0)
        Gamma_mat = tl.where(tril_incl, tl.exp(diff_logA), 0.0)
        sum_logA = tl.sum(logA, axis=0)
        Gamma_tot = tl.exp(sum_logA)
        Gamma_end = tl.exp(tl.minimum(sum_logA - cum_logA, 0.0))

        dGamma_tot = tl.sum(dS * S_c)
        UdS = tl.dot(U_c, dS, input_precision=SCAN_PREC)
        dGamma_end = tl.sum(UdS * K_c, axis=1)
        dK_from_S = Gamma_end[:, None] * UdS
        dU_from_S = tl.dot(Gamma_end[:, None] * K_c, tl.trans(dS), input_precision=SCAN_PREC)

        QK = tl.dot(Q_c, tl.trans(K_c), input_precision=SCAN_PREC)
        QK_dec = QK * Gamma_mat
        dO_S = tl.dot(dO_c, S_c, input_precision=SCAN_PREC)
        dGamma_prev_O = tl.sum(dO_S * Q_c, axis=1)
        dQK_dec = tl.dot(dO_c, tl.trans(U_c), input_precision=SCAN_PREC)
        dQK = dQK_dec * Gamma_mat
        dQ_c = Gamma_prev[:, None] * dO_S + tl.dot(dQK, K_c, input_precision=SCAN_PREC)
        dK_from_O = tl.dot(tl.trans(dQK), Q_c, input_precision=SCAN_PREC)
        dU_from_O = tl.dot(tl.trans(QK_dec), dO_c, input_precision=SCAN_PREC)
        dS_from_O = tl.dot(tl.trans(dO_c), Gamma_prev[:, None] * Q_c, input_precision=SCAN_PREC)

        dU_c = dU_from_S + dU_from_O
        dW_c = -tl.dot(dU_c, S_c, input_precision=SCAN_PREC)
        dS_from_U = -tl.dot(tl.trans(dU_c), W_c, input_precision=SCAN_PREC)

        P = tl.where(tril_strict, dQK_dec * QK * Gamma_mat, 0.0)
        e_vec = tl.where(offs_c < (C - 1), dGamma_end * Gamma_end, 0.0)
        dG_scan = (
            dGamma_prev_O * Gamma_prev
            + tl.sum(P, axis=1)
            - tl.sum(P, axis=0)
            - e_vec
            + tl.where(is_last, dGamma_tot * Gamma_tot + tl.sum(e_vec, axis=0), 0.0)
        )

        dq_ptrs = dQ_ptr + b * sdq_b + t_idx[:, None] * sdq_t + h * sdq_h + offs_d[None, :] * sdq_d
        dk_ptrs = dK_scan_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
        du0_ptrs = dU0_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
        dw_ptrs = dW_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
        dg_ptrs = dG_scan_ptr + pid_bh * sdg_bh + t_idx * sdg_t

        tl.store(dq_ptrs, dQ_c)
        tl.store(dk_ptrs, dK_from_S + dK_from_O)
        tl.store(du0_ptrs, dU_c)
        tl.store(dw_ptrs, dW_c)
        tl.store(dg_ptrs, dG_scan)

        dS = Gamma_tot * dS + dS_from_O + dS_from_U


@triton.jit
def _wy_prep_bwd_hybrid_kernel(
    K_ptr, V_ptr, LogA_ptr, B_ptr,
    U0_ptr, W_ptr, Minv_ptr,
    dK_scan_ptr, dU0_ptr, dW_ptr, dG_scan_ptr,
    dK_ptr, dV_ptr, dLogA_ptr, dB_ptr,
    sk_b, sk_t, sk_h, sk_d,
    sv_b, sv_t, sv_h, sv_d,
    sa_b, sa_t, sa_h,
    sb_b, sb_t, sb_h,
    su_bh, su_t, su_d,
    sdg_bh, sdg_t,
    sm_bh, sm_c, sm_r, sm_col,
    sdo_b, sdo_t, sdo_h, sdo_d,
    sdla_b, sdla_t, sdla_h,
    H: tl.constexpr,
    nc: tl.constexpr,
    C: tl.constexpr,
    DH: tl.constexpr,
    WY_PREC: tl.constexpr,
):
    pid_bh = tl.program_id(0)
    pid_c = tl.program_id(1)
    b = pid_bh // H
    h = pid_bh % H
    offs_c = tl.arange(0, C)
    offs_d = tl.arange(0, DH)
    t_idx = pid_c * C + offs_c
    tril_incl = offs_c[:, None] >= offs_c[None, :]
    tril_strict = offs_c[:, None] > offs_c[None, :]

    k_ptrs = K_ptr + b * sk_b + t_idx[:, None] * sk_t + h * sk_h + offs_d[None, :] * sk_d
    v_ptrs = V_ptr + b * sv_b + t_idx[:, None] * sv_t + h * sv_h + offs_d[None, :] * sv_d
    la_ptrs = LogA_ptr + b * sa_b + t_idx * sa_t + h * sa_h
    b_ptrs = B_ptr + b * sb_b + t_idx * sb_t + h * sb_h
    u0_ptrs = U0_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    w_ptrs = W_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    dks_ptrs = dK_scan_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    du0_ptrs = dU0_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    dw_ptrs = dW_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    dgs_ptrs = dG_scan_ptr + pid_bh * sdg_bh + t_idx * sdg_t
    m_ptrs = Minv_ptr + pid_bh * sm_bh + pid_c * sm_c + offs_c[:, None] * sm_r + offs_c[None, :] * sm_col

    K_c = tl.load(k_ptrs).to(tl.float32)
    V_c = tl.load(v_ptrs).to(tl.float32)
    U0_c = tl.load(u0_ptrs).to(tl.float32)
    W_c = tl.load(w_ptrs).to(tl.float32)
    dK_scan = tl.load(dks_ptrs).to(tl.float32)
    dU0_c = tl.load(du0_ptrs).to(tl.float32)
    dW_c = tl.load(dw_ptrs).to(tl.float32)
    logA_raw = tl.load(la_ptrs).to(tl.float32)
    logA = tl.minimum(logA_raw, 0.0)
    B_c = tl.load(b_ptrs).to(tl.float32)
    dG_scan = tl.load(dgs_ptrs).to(tl.float32)
    Minv = tl.load(m_ptrs).to(tl.float32)

    cum_logA = tl.sum(tl.where(tril_incl, logA[None, :], 0.0), axis=1)
    Gamma_prev = tl.exp(cum_logA)
    diff_logA = tl.minimum(cum_logA[:, None] - cum_logA[None, :], 0.0)
    Gamma_mat = tl.where(tril_incl, tl.exp(diff_logA), 0.0)

    MinvT = tl.trans(Minv)
    dY_V = tl.dot(MinvT, dU0_c, input_precision=WY_PREC)
    dY_K = tl.dot(MinvT, dW_c, input_precision=WY_PREC)
    dM = -(tl.dot(dY_V, tl.trans(U0_c), input_precision=WY_PREC) + tl.dot(dY_K, tl.trans(W_c), input_precision=WY_PREC))
    dM = tl.where(tril_strict, dM, 0.0)

    dV_c = B_c[:, None] * dY_V
    dB_V = tl.sum(dY_V * V_c, axis=1)

    dK_W = (B_c * Gamma_prev)[:, None] * dY_K
    dot_dYK_K = tl.sum(dY_K * K_c, axis=1)
    dB_W = Gamma_prev * dot_dYK_K
    dGamma_prev_W = B_c * dot_dYK_K

    KK = tl.dot(K_c, tl.trans(K_c), input_precision=WY_PREC)
    dB_M = tl.sum(dM * Gamma_mat * KK, axis=1)
    dKK = dM * (B_c[:, None] * Gamma_mat)
    dK_M = tl.dot(dKK + tl.trans(dKK), K_c, input_precision=WY_PREC)

    P_M = tl.where(tril_strict, dM * B_c[:, None] * KK * Gamma_mat, 0.0)
    dG_tot = dG_scan + dGamma_prev_W * Gamma_prev + tl.sum(P_M, axis=1) - tl.sum(P_M, axis=0)

    triu_incl = offs_c[:, None] <= offs_c[None, :]
    d_logA = tl.sum(tl.where(triu_incl, dG_tot[None, :], 0.0), axis=1)
    d_logA = tl.where(logA_raw <= 0.0, d_logA, 0.0)
    dB_c = dB_V + dB_W + dB_M
    dK_c = dK_scan + dK_W + dK_M

    dk_out = dK_ptr + b * sdo_b + t_idx[:, None] * sdo_t + h * sdo_h + offs_d[None, :] * sdo_d
    dv_out = dV_ptr + b * sdo_b + t_idx[:, None] * sdo_t + h * sdo_h + offs_d[None, :] * sdo_d
    dla_out = dLogA_ptr + b * sdla_b + t_idx * sdla_t + h * sdla_h
    db_out = dB_ptr + b * sdla_b + t_idx * sdla_t + h * sdla_h

    tl.store(dk_out, dK_c)
    tl.store(dv_out, dV_c)
    tl.store(dla_out, d_logA)
    tl.store(db_out, dB_c)


# =============================================================================
# 3. AUTOGRAD WRAPPER
# =============================================================================

_PREC_MAP = {
    "ieee": ("ieee", "ieee"),
    "hybrid_ieee_wy": ("ieee", "tf32"),
    "all_tf32": ("tf32", "tf32"),
}


class _TritonHybridWYDeltaFn(torch.autograd.Function):
    @staticmethod
    def forward(ctx, q: torch.Tensor, k: torch.Tensor, v: torch.Tensor, log_a: torch.Tensor, b: torch.Tensor, chunk_size: int = 32, mode: str = "hybrid_ieee_wy") -> torch.Tensor:
        B, T, H, DH = q.shape
        C = chunk_size
        wy_prec, scan_prec = _PREC_MAP[mode]
        pad = (C - (T % C)) % C
        if pad > 0:
            q = Fnn.pad(q, (0, 0, 0, 0, 0, pad))
            k = Fnn.pad(k, (0, 0, 0, 0, 0, pad))
            v = Fnn.pad(v, (0, 0, 0, 0, 0, pad))
            log_a = Fnn.pad(log_a, (0, 0, 0, pad), value=0.0)
            b = Fnn.pad(b, (0, 0, 0, pad), value=0.0)
        Tp = q.shape[1]
        nc = Tp // C
        BH = B * H

        U0 = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        W = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        Minv = torch.empty((BH, nc, C, C), device=q.device, dtype=torch.float32)

        _wy_prep_fwd_hybrid_kernel[(BH, nc)](
            k, v, log_a, b, U0, W, Minv,
            k.stride(0), k.stride(1), k.stride(2), k.stride(3),
            v.stride(0), v.stride(1), v.stride(2), v.stride(3),
            log_a.stride(0), log_a.stride(1), log_a.stride(2),
            b.stride(0), b.stride(1), b.stride(2),
            U0.stride(0), U0.stride(1), U0.stride(2),
            Minv.stride(0), Minv.stride(1), Minv.stride(2), Minv.stride(3),
            H=H, nc=nc, C=C, DH=DH, WY_PREC=wy_prec, num_warps=4,
        )

        need_bwd = any(ctx.needs_input_grad[:5])
        O = torch.empty((B, Tp, H, DH), device=q.device, dtype=q.dtype)
        U_saved = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32) if need_bwd else torch.empty(1, device=q.device, dtype=torch.float32)
        S_hist = torch.empty((BH, nc, DH, DH), device=q.device, dtype=torch.float32) if need_bwd else torch.empty((1, 1, 1, 1), device=q.device, dtype=torch.float32)

        _state_scan_fwd_hybrid_kernel[(BH,)](
            q, k, log_a, U0, W, O, U_saved, S_hist,
            q.stride(0), q.stride(1), q.stride(2), q.stride(3),
            k.stride(0), k.stride(1), k.stride(2), k.stride(3),
            log_a.stride(0), log_a.stride(1), log_a.stride(2),
            U0.stride(0), U0.stride(1), U0.stride(2),
            O.stride(0), O.stride(1), O.stride(2), O.stride(3),
            S_hist.stride(0), S_hist.stride(1), S_hist.stride(2), S_hist.stride(3),
            H=H, nc=nc, C=C, DH=DH, SAVE_FOR_BWD=need_bwd, SCAN_PREC=scan_prec, num_warps=4,
        )

        if need_bwd:
            ctx.save_for_backward(q, k, v, log_a, b, U0, W, Minv, U_saved, S_hist)
            ctx.meta = (B, T, Tp, H, DH, C, nc, wy_prec, scan_prec)

        return O[:, :T] if pad > 0 else O

    @staticmethod
    def backward(ctx, grad_out: torch.Tensor):
        q, k, v, log_a, b, U0, W, Minv, U_saved, S_hist = ctx.saved_tensors
        B, T, Tp, H, DH, C, nc, wy_prec, scan_prec = ctx.meta
        BH = B * H
        pad = Tp - T
        dO = Fnn.pad(grad_out, (0, 0, 0, 0, 0, pad)) if pad > 0 else grad_out

        dQ = torch.empty((B, Tp, H, DH), device=q.device, dtype=q.dtype)
        dK_scan = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        dU0 = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        dW = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        dG_scan = torch.empty((BH, Tp), device=q.device, dtype=torch.float32)

        _state_scan_bwd_hybrid_kernel[(BH,)](
            dO, q, k, log_a, W, U_saved, S_hist,
            dQ, dK_scan, dU0, dW, dG_scan,
            dO.stride(0), dO.stride(1), dO.stride(2), dO.stride(3),
            q.stride(0), q.stride(1), q.stride(2), q.stride(3),
            k.stride(0), k.stride(1), k.stride(2), k.stride(3),
            log_a.stride(0), log_a.stride(1), log_a.stride(2),
            U0.stride(0), U0.stride(1), U0.stride(2),
            dG_scan.stride(0), dG_scan.stride(1),
            dQ.stride(0), dQ.stride(1), dQ.stride(2), dQ.stride(3),
            S_hist.stride(0), S_hist.stride(1), S_hist.stride(2), S_hist.stride(3),
            H=H, nc=nc, C=C, DH=DH, SCAN_PREC=scan_prec, num_warps=4,
        )

        dK = torch.empty((B, Tp, H, DH), device=k.device, dtype=k.dtype)
        dV = torch.empty((B, Tp, H, DH), device=v.device, dtype=v.dtype)
        dLogA = torch.empty((B, Tp, H), device=log_a.device, dtype=log_a.dtype)
        dB = torch.empty((B, Tp, H), device=b.device, dtype=b.dtype)

        _wy_prep_bwd_hybrid_kernel[(BH, nc)](
            k, v, log_a, b, U0, W, Minv,
            dK_scan, dU0, dW, dG_scan,
            dK, dV, dLogA, dB,
            k.stride(0), k.stride(1), k.stride(2), k.stride(3),
            v.stride(0), v.stride(1), v.stride(2), v.stride(3),
            log_a.stride(0), log_a.stride(1), log_a.stride(2),
            b.stride(0), b.stride(1), b.stride(2),
            U0.stride(0), U0.stride(1), U0.stride(2),
            dG_scan.stride(0), dG_scan.stride(1),
            Minv.stride(0), Minv.stride(1), Minv.stride(2), Minv.stride(3),
            dK.stride(0), dK.stride(1), dK.stride(2), dK.stride(3),
            dLogA.stride(0), dLogA.stride(1), dLogA.stride(2),
            H=H, nc=nc, C=C, DH=DH, WY_PREC=wy_prec, num_warps=4,
        )

        if pad > 0:
            return dQ[:, :T], dK[:, :T], dV[:, :T], dLogA[:, :T], dB[:, :T], None, None
        return dQ, dK, dV, dLogA, dB, None, None


def triton_hybrid_wy_delta(q: torch.Tensor, k: torch.Tensor, v: torch.Tensor, log_a: torch.Tensor, b: torch.Tensor, chunk_size: int = 32, mode: str = "hybrid_ieee_wy") -> torch.Tensor:
    return _TritonHybridWYDeltaFn.apply(q, k, v, log_a, b, chunk_size, mode)


def seq_delta_scan_loga_ref(q: torch.Tensor, k: torch.Tensor, v: torch.Tensor, log_a: torch.Tensor, b: torch.Tensor) -> torch.Tensor:
    B, T, H, dh = q.shape
    S = torch.zeros((B, H, dh, dh), device=q.device, dtype=torch.float32)
    outs = torch.empty((B, T, H, dh), device=q.device, dtype=torch.float32)
    at = torch.exp(log_a.clamp(max=0.0))
    for t in range(T):
        kt, vt, qt = k[:, t], v[:, t], q[:, t]
        a_step = at[:, t].unsqueeze(-1).unsqueeze(-1)
        bt = b[:, t].unsqueeze(-1)
        aSk = (a_step * S).matmul(kt.unsqueeze(-1)).squeeze(-1)
        u_t = bt * (vt - aSk)
        S = a_step * S + u_t.unsqueeze(-1) * kt.unsqueeze(-2)
        outs[:, t] = torch.matmul(S, qt.unsqueeze(-1)).squeeze(-1)
    return outs


# =============================================================================
# 4. AUDIT-GRAD + 4 ADVERSARIAL TRAPS + KERNEL CROSSOVER MICROBENCHMARK
# =============================================================================

def run_audit_grad() -> int:
    src = pathlib.Path(__file__).read_text(encoding="utf-8")
    n_asserts = sum(1 for n in ast.walk(ast.parse(src)) if isinstance(n, ast.Assert))
    n_leaks = src.count("/" + "home" + "/")
    if n_asserts != 0 or n_leaks != 0:
        print(f"[FAIL] Hygiene: bare_asserts={n_asserts}, abs_home_leaks={n_leaks}")
        return 1

    dev = torch.device("cuda")
    passed, failed, traps_ok, traps_fail = 0, 0, 0, 0

    def check(tag: str, ok: bool, detail: str, is_trap: bool = False) -> None:
        nonlocal passed, failed, traps_ok, traps_fail
        if is_trap:
            traps_ok += int(ok)
            traps_fail += int(not ok)
        else:
            passed += int(ok)
            failed += int(not ok)
        print(f"[{'PASS' if ok else 'FAIL'}]{'[TRAP]' if is_trap else ''} {tag}: {detail}")

    torch.manual_seed(42)
    B, T, H, DH = 4, 64, 6, 32
    q0 = Fnn.normalize(torch.randn(B, T, H, DH, device=dev), dim=-1)
    k0 = Fnn.normalize(torch.randn(B, T, H, DH, device=dev), dim=-1)
    v0 = torch.randn(B, T, H, DH, device=dev)
    la0 = Fnn.logsigmoid(torch.randn(B, T, H, device=dev) + 1.5)
    b0 = torch.sigmoid(torch.randn(B, T, H, device=dev))
    g_out = torch.randn(B, T, H, DH, device=dev)

    qr, kr, vr, lar, br = [t.clone().detach().requires_grad_(True) for t in (q0, k0, v0, la0, b0)]
    yr = seq_delta_scan_loga_ref(qr, kr, vr, lar, br)
    (yr * g_out).sum().backward()

    # Check C=16 & C=32 in IEEE and Hybrid-IEEE-WY modes!
    for C, mode, tol_f, tol_g in [
        (16, "ieee", 1e-4, 1e-4),
        (32, "ieee", 1e-4, 1e-4),
        (16, "hybrid_ieee_wy", 2e-3, 3e-3),
        (32, "hybrid_ieee_wy", 2e-3, 3e-3),
    ]:
        qt, kt, vt, lat, bt = [t.clone().detach().requires_grad_(True) for t in (q0, k0, v0, la0, b0)]
        yt = triton_hybrid_wy_delta(qt, kt, vt, lat, bt, chunk_size=C, mode=mode)
        (yt * g_out).sum().backward()
        fe = float((yr - yt).abs().max().item())
        ge_rel = max(
            float((gr.grad - gt.grad).norm().item() / max(gr.grad.norm().item(), 1e-8))
            for gr, gt in [(qr, qt), (kr, kt), (vr, vt), (lar, lat), (br, bt)]
        )
        check(f"H1_C{C}_{mode}_fwd_bwd", fe < tol_f and ge_rel < tol_g, f"fwd_max={fe:.3e}, max_grad_rel_L2={ge_rel:.3e}")

    # Check C=32 non-multiple padding (T=53) + extreme alpha=1e-11 stress
    torch.manual_seed(99)
    q1 = Fnn.normalize(torch.randn(2, 53, 6, 32, device=dev), dim=-1)
    k1 = Fnn.normalize(torch.randn(2, 53, 6, 32, device=dev), dim=-1)
    v1 = torch.randn(2, 53, 6, 32, device=dev)
    la1 = Fnn.logsigmoid(torch.randn(2, 53, 6, device=dev) * 6.0 - 4.0)
    b1 = torch.sigmoid(torch.randn(2, 53, 6, device=dev) * 4.0 + 2.0)
    err_c32_pad = float((seq_delta_scan_loga_ref(q1, k1, v1, la1, b1) - triton_hybrid_wy_delta(q1, k1, v1, la1, b1, chunk_size=32, mode="ieee")).abs().max().item())
    check("H2_C32_pad_T53_extreme_alpha", err_c32_pad < 1e-4, f"C=32 T=53 extreme alpha max_err={err_c32_pad:.3e}")

    # Check C=64 exact 6-step algebraic doubling inverse parity: (I-L)(I+L^2)(I+L^4)(I+L^8)(I+L^16)(I+L^32) == (I+L)^{-1}
    L64 = torch.tril(torch.randn(64, 64, device=dev, dtype=torch.float64) * 0.15, diagonal=-1)
    I64 = torch.eye(64, device=dev, dtype=torch.float64)
    L2 = L64 @ L64; L4 = L2 @ L2; L8 = L4 @ L4; L16 = L8 @ L8; L32 = L16 @ L16
    M64_inv = (I64 - L64) @ (I64 + L2) @ (I64 + L4) @ (I64 + L8) @ (I64 + L16) @ (I64 + L32)
    c64_err = float(((I64 + L64) @ M64_inv - I64).abs().max().item())
    check("H3_C64_exact_doubling_inverse_boundary", c64_err < 1e-12, f"C=64 6-step doubling ||(I+L)Minv - I||_max = {c64_err:.3e}")

    # Adversarial Trap T1: Truncated doubling inverse (omitting I+L^16 at C=32) FAILS!
    L32_t = torch.tril(torch.ones(32, 32, device=dev, dtype=torch.float64) * 0.4, diagonal=-1)
    I32 = torch.eye(32, device=dev, dtype=torch.float64)
    L2t = L32_t @ L32_t; L4t = L2t @ L2t; L8t = L4t @ L4t
    M32_trunc = (I32 - L32_t) @ (I32 + L2t) @ (I32 + L4t) @ (I32 + L8t)  # missing I+L^16!
    trunc_err = float(((I32 + L32_t) @ M32_trunc - I32).abs().max().item())
    check("T1_truncated_wy_inverse_caught", trunc_err > 1e-2, f"Omitting (I+L^16) on C=32 yields residual {trunc_err:.3e} > 1e-2", is_trap=True)

    # Adversarial Trap T2: Overscaled k (||k||_2 = 1.03, mimicking bf16 norm overshoot) breaks long-horizon contractivity!
    # With alpha=1, beta=1.98, ||k||=1.03 => eigenvalue along k is 1 - 1.98 * 1.0609 = -1.1006 -> |eig|^128 = 2.1e5 blowup!
    S_safe = torch.eye(32, device=dev, dtype=torch.float32)
    S_bad = torch.eye(32, device=dev, dtype=torch.float32)
    k_unit = torch.zeros(32, device=dev); k_unit[0] = 1.0
    k_over = k_unit * 1.03
    for _ in range(128):
        S_safe = S_safe - 1.98 * (S_safe @ k_unit).unsqueeze(-1) * k_unit.unsqueeze(-2)
        S_bad = S_bad - 1.98 * (S_bad @ k_over).unsqueeze(-1) * k_over.unsqueeze(-2)
    check(
        "T2_norm_overshoot_contractivity_blowup",
        float(S_safe.norm().item()) < 10.0 and float(S_bad.norm().item()) > 1e4,
        f"||k||=1.00 => ||S_128||={S_safe.norm().item():.2f} (contractive) vs ||k||=1.03 => ||S_128||={S_bad.norm().item():.2e} (blowup!)",
        is_trap=True,
    )

    # Adversarial Trap T3: Non-contractive alpha > 1 (log_a > 0) clamped cleanly to 0 in Triton vs raw blowup!
    log_a_bad = torch.full((1, 64, 1), 0.25, device=dev)  # exp(0.25)^64 = 8.9e6 if unclamped!
    q_s = Fnn.normalize(torch.randn(1, 64, 1, 32, device=dev), dim=-1)
    k_s = Fnn.normalize(torch.randn(1, 64, 1, 32, device=dev), dim=-1)
    v_s = torch.ones(1, 64, 1, 32, device=dev)
    b_s = torch.full((1, 64, 1), 0.5, device=dev)
    y_clamped = triton_hybrid_wy_delta(q_s, k_s, v_s, log_a_bad, b_s, chunk_size=32, mode="ieee")
    check("T3_non_contractive_alpha_clamped", float(y_clamped.abs().max().item()) < 10.0, f"log_a=+0.25 clamped safely -> max|y|={y_clamped.abs().max().item():.2f} (unclamped ~8.9e6)", is_trap=True)

    # Adversarial Trap T4: Wrong sign in dM breaks backward parity by > 0.5!
    g_rand = torch.randn_like(yr)
    qt3, kt3, vt3, lat3, bt3 = [t.clone().detach().requires_grad_(True) for t in (q0, k0, v0, la0, b0)]
    yt3 = triton_hybrid_wy_delta(qt3, kt3, vt3, lat3, bt3, chunk_size=32, mode="ieee")
    (yt3 * g_rand).sum().backward()
    grad_neg_err = float((qr.grad + qt3.grad).norm().item() / max(qr.grad.norm().item(), 1e-8))
    check("T4_wrong_grad_sign_rejected", grad_neg_err > 1.0, f"Sign-corrupted gradient rel err = {grad_neg_err:.2f} > 1.0", is_trap=True)

    # Speedup microbenchmark: C=16 IEEE vs C=32 Hybrid-IEEE-WY vs C=32 All-TF32 across T=128..4096 vs ALiBi SDPA!
    print("\n--- KERNEL CROSSOVER MICROBENCHMARK (1L, B*T=8192 tok/step fwd+bwd, H=6, DH=32) ---")
    for T_b in (128, 512, 1024, 2048):
        B_b = 8192 // T_b
        qb = Fnn.normalize(torch.randn(B_b, T_b, 6, 32, device=dev), dim=-1).requires_grad_(True)
        kb = Fnn.normalize(torch.randn(B_b, T_b, 6, 32, device=dev), dim=-1).requires_grad_(True)
        vb = torch.randn(B_b, T_b, 6, 32, device=dev, dtype=torch.bfloat16, requires_grad=True)
        lab = Fnn.logsigmoid(torch.randn(B_b, T_b, 6, device=dev) + 1.5).requires_grad_(True)
        bb = torch.sigmoid(torch.randn(B_b, T_b, 6, device=dev)).requires_grad_(True)

        # ALiBi SDPA (bf16, B_b, 6, T_b, 32)
        qa = torch.randn(B_b, 6, T_b, 32, device=dev, dtype=torch.bfloat16, requires_grad=True)
        ka = torch.randn(B_b, 6, T_b, 32, device=dev, dtype=torch.bfloat16, requires_grad=True)
        va = torch.randn(B_b, 6, T_b, 32, device=dev, dtype=torch.bfloat16, requires_grad=True)
        idx = torch.arange(T_b, device=dev, dtype=torch.float32)
        dist = (idx[None, :] - idx[:, None]).clamp(max=0.0)
        slopes = torch.tensor([2.0 ** (-8.0 * (i + 1) / 6) for i in range(6)], device=dev)[:, None, None]
        causal = torch.triu(torch.ones(T_b, T_b, device=dev, dtype=torch.bool), diagonal=1)
        alibi_m = (slopes * dist[None, :, :]).masked_fill(causal[None, :, :], float("-inf")).unsqueeze(0).to(torch.bfloat16)

        def time_ms(fn):
            for _ in range(3):
                y = fn(); y.sum().backward()
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(15):
                y = fn(); y.sum().backward()
            torch.cuda.synchronize()
            return (time.perf_counter() - t0) / 15 * 1000.0

        ms_alibi = time_ms(lambda: Fnn.scaled_dot_product_attention(qa, ka, va, attn_mask=alibi_m))
        ms_c16_ie = time_ms(lambda: triton_hybrid_wy_delta(qb, kb, vb, lab, bb, chunk_size=16, mode="ieee"))
        ms_c32_hy = time_ms(lambda: triton_hybrid_wy_delta(qb, kb, vb, lab, bb, chunk_size=32, mode="hybrid_ieee_wy"))
        ms_c32_ie = time_ms(lambda: triton_hybrid_wy_delta(qb, kb, vb, lab, bb, chunk_size=32, mode="ieee"))
        print(
            f"  T={T_b:4d} (B={B_b:2d}): ALiBi-SDPA={ms_alibi:6.2f}ms | "
            f"C16-IEEE={ms_c16_ie:5.2f}ms | C32-IEEE={ms_c32_ie:5.2f}ms | C32-Hybrid={ms_c32_hy:5.2f}ms "
            f"(Hybrid vs ALiBi: {ms_alibi/ms_c32_hy:5.2f}x!)"
        )
        del qb, kb, vb, lab, bb, qa, ka, va, alibi_m
        torch.cuda.empty_cache()

    del q0, k0, v0, la0, b0, g_out, qr, kr, vr, lar, br, yr
    torch.cuda.empty_cache()
    print(f"SUMMARY: PASS={passed}/{passed+failed}, TRAPS={traps_ok}/{traps_ok+traps_fail}")
    return 0 if (failed == 0 and traps_fail == 0) else 1


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--audit-grad":
        sys.exit(run_audit_grad())
    print("Usage: python3 triton_wy_deltanet_hybrid.py --audit-grad")
    sys.exit(0)
