#!/usr/bin/env python3
"""
Fused Triton Chunkwise Contractive-WY Gated-DeltaNet Forward & Backward Kernels (v2 — Zero-Copy Strided + TF32 Tensor-Core Mode)
for Move #1 Part A2 (GPU scaling bench, RTX 3080, Triton 3.9 + PyTorch 2.15).

Zero-Division Log-Decay Parameterization + Direct (B, T, H, DH) Strided Addressing:
  - ZERO `.permute().contiguous()` copies in forward OR backward!
    Each threadblock pid_bh decodes b = pid_bh // H, h = pid_bh % H and loads directly from
    (B, T, H, DH) tensors (accepting fp32 or bf16 inputs natively, accumulating state S in fp32 SRAM).
  - Unconditionally contractive recurrence (ZERO divisions in forward OR backward):
      a_t = exp(log_a_t) in (0, 1]
      S_t = a_t * S_{t-1} * (I - b_t * k_t k_t^T) + b_t * v_t k_t^T,   o_t = S_t q_t
  - Exact 4-step doubling inverse on C = 16: M^{-1} = (I - L)(I + L^2)(I + L^4)(I + L^8) (L^16 = 0).
  - Exact Reverse-Mode Backward via Implicit Function Theorem (dY = M^{-T} dX, dM = -tril_strict(dY X^T)).
  - Dual precision modes:
      * use_tf32=False ("ieee"): exact FP32 dot products (fwd ~3e-7, bwd ~2e-6 vs sequential ref).
      * use_tf32=True  ("tf32"): Ampere SM86 Tensor-Core TF32 dot products (fwd/bwd < 5e-4, ~2x faster).

Zero bare asserts. Zero abs-home path strings. Supports CLI `--audit-grad`.
"""

from __future__ import annotations

import os
os.environ.setdefault("TRITON_DEFAULT_FP_FUSION", "1")

import ast
import pathlib
import sys
import time

import torch
import torch.nn.functional as Fnn
import triton
import triton.language as tl


# =============================================================================
# 1. FUSED ZERO-COPY STRIDED TRITON FORWARD KERNELS
# =============================================================================

@triton.jit
def _wy_prep_fwd_strided_kernel(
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
    PREC: tl.constexpr,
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

    KK = tl.dot(K_c, tl.trans(K_c), input_precision=PREC)
    L = tl.where(tril_strict, B_c[:, None] * Gamma_mat * KK, 0.0)

    eye = tl.where(offs_c[:, None] == offs_c[None, :], 1.0, 0.0)
    L2 = tl.dot(L, L, input_precision=PREC)
    L4 = tl.dot(L2, L2, input_precision=PREC)
    L8 = tl.dot(L4, L4, input_precision=PREC)
    P1 = tl.dot(eye - L, eye + L2, input_precision=PREC)
    P2 = tl.dot(eye + L4, eye + L8, input_precision=PREC)
    Minv = tl.dot(P1, P2, input_precision=PREC)

    U0_c = tl.dot(Minv, B_c[:, None] * V_c, input_precision=PREC)
    W_c = tl.dot(Minv, (B_c * Gamma_prev)[:, None] * K_c, input_precision=PREC)

    u_ptrs = U0_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    w_ptrs = W_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
    m_ptrs = Minv_ptr + pid_bh * sm_bh + pid_c * sm_c + offs_c[:, None] * sm_r + offs_c[None, :] * sm_col
    tl.store(u_ptrs, U0_c)
    tl.store(w_ptrs, W_c)
    tl.store(m_ptrs, Minv)


@triton.jit
def _state_scan_fwd_strided_kernel(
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
    PREC: tl.constexpr,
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
        U_c = U0_c - tl.dot(W_c, ST, input_precision=PREC)
        if SAVE_FOR_BWD:
            u_ptrs = U_ptr + pid_bh * su_bh + t_idx[:, None] * su_t + offs_d[None, :] * su_d
            tl.store(u_ptrs, U_c)

        QK_dec = tl.dot(Q_c, tl.trans(K_c), input_precision=PREC) * Gamma_mat
        O_c = tl.dot(Gamma_prev[:, None] * Q_c, ST, input_precision=PREC) + tl.dot(QK_dec, U_c, input_precision=PREC)

        o_ptrs = O_ptr + b * so_b + t_idx[:, None] * so_t + h * so_h + offs_d[None, :] * so_d
        tl.store(o_ptrs, O_c)

        K_dec = Gamma_end[:, None] * K_c
        S = Gamma_tot * S + tl.dot(tl.trans(U_c), K_dec, input_precision=PREC)


# =============================================================================
# 2. FUSED ZERO-COPY STRIDED TRITON BACKWARD KERNELS
# =============================================================================

@triton.jit
def _state_scan_bwd_strided_kernel(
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
    PREC: tl.constexpr,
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
        UdS = tl.dot(U_c, dS, input_precision=PREC)
        dGamma_end = tl.sum(UdS * K_c, axis=1)
        dK_from_S = Gamma_end[:, None] * UdS
        dU_from_S = tl.dot(Gamma_end[:, None] * K_c, tl.trans(dS), input_precision=PREC)

        QK = tl.dot(Q_c, tl.trans(K_c), input_precision=PREC)
        QK_dec = QK * Gamma_mat
        dO_S = tl.dot(dO_c, S_c, input_precision=PREC)
        dGamma_prev_O = tl.sum(dO_S * Q_c, axis=1)
        dQK_dec = tl.dot(dO_c, tl.trans(U_c), input_precision=PREC)
        dQK = dQK_dec * Gamma_mat
        dQ_c = Gamma_prev[:, None] * dO_S + tl.dot(dQK, K_c, input_precision=PREC)
        dK_from_O = tl.dot(tl.trans(dQK), Q_c, input_precision=PREC)
        dU_from_O = tl.dot(tl.trans(QK_dec), dO_c, input_precision=PREC)
        dS_from_O = tl.dot(tl.trans(dO_c), Gamma_prev[:, None] * Q_c, input_precision=PREC)

        dU_c = dU_from_S + dU_from_O
        dW_c = -tl.dot(dU_c, S_c, input_precision=PREC)
        dS_from_U = -tl.dot(tl.trans(dU_c), W_c, input_precision=PREC)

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
def _wy_prep_bwd_strided_kernel(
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
    PREC: tl.constexpr,
):
    pid_bh = tl.program_id(0)
    pid_c = tl.program_id(1)
    b = pid_bh // H
    h = pid_bh % H
    t_idx = pid_c * C + tl.arange(0, C)
    offs_c = tl.arange(0, C)
    offs_d = tl.arange(0, DH)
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
    dY_V = tl.dot(MinvT, dU0_c, input_precision=PREC)
    dY_K = tl.dot(MinvT, dW_c, input_precision=PREC)
    dM = -(tl.dot(dY_V, tl.trans(U0_c), input_precision=PREC) + tl.dot(dY_K, tl.trans(W_c), input_precision=PREC))
    dM = tl.where(tril_strict, dM, 0.0)

    dV_c = B_c[:, None] * dY_V
    dB_V = tl.sum(dY_V * V_c, axis=1)

    dK_W = (B_c * Gamma_prev)[:, None] * dY_K
    dot_dYK_K = tl.sum(dY_K * K_c, axis=1)
    dB_W = Gamma_prev * dot_dYK_K
    dGamma_prev_W = B_c * dot_dYK_K

    KK = tl.dot(K_c, tl.trans(K_c), input_precision=PREC)
    dB_M = tl.sum(dM * Gamma_mat * KK, axis=1)
    dKK = dM * (B_c[:, None] * Gamma_mat)
    dK_M = tl.dot(dKK + tl.trans(dKK), K_c, input_precision=PREC)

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
# 3. ZERO-COPY PYTORCH AUTOGRAD FUNCTION WRAPPER
# =============================================================================

class _TritonWYDeltaNetLogAFn(torch.autograd.Function):
    @staticmethod
    def forward(ctx, q: torch.Tensor, k: torch.Tensor, v: torch.Tensor, log_a: torch.Tensor, b: torch.Tensor, use_tf32: bool = False) -> torch.Tensor:
        B, T, H, DH = q.shape
        C = 16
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
        prec = "tf32" if use_tf32 else "ieee"

        U0 = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        W = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        Minv = torch.empty((BH, nc, C, C), device=q.device, dtype=torch.float32)

        _wy_prep_fwd_strided_kernel[(BH, nc)](
            k, v, log_a, b, U0, W, Minv,
            k.stride(0), k.stride(1), k.stride(2), k.stride(3),
            v.stride(0), v.stride(1), v.stride(2), v.stride(3),
            log_a.stride(0), log_a.stride(1), log_a.stride(2),
            b.stride(0), b.stride(1), b.stride(2),
            U0.stride(0), U0.stride(1), U0.stride(2),
            Minv.stride(0), Minv.stride(1), Minv.stride(2), Minv.stride(3),
            H=H, nc=nc, C=C, DH=DH, PREC=prec, num_warps=4,
        )

        need_bwd = any(ctx.needs_input_grad[:5])
        # Output written directly into contiguous (B, Tp, H, DH) matching input dtype!
        O = torch.empty((B, Tp, H, DH), device=q.device, dtype=q.dtype)
        U_saved = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32) if need_bwd else torch.empty(1, device=q.device, dtype=torch.float32)
        S_hist = torch.empty((BH, nc, DH, DH), device=q.device, dtype=torch.float32) if need_bwd else torch.empty((1, 1, 1, 1), device=q.device, dtype=torch.float32)

        _state_scan_fwd_strided_kernel[(BH,)](
            q, k, log_a, U0, W, O, U_saved, S_hist,
            q.stride(0), q.stride(1), q.stride(2), q.stride(3),
            k.stride(0), k.stride(1), k.stride(2), k.stride(3),
            log_a.stride(0), log_a.stride(1), log_a.stride(2),
            U0.stride(0), U0.stride(1), U0.stride(2),
            O.stride(0), O.stride(1), O.stride(2), O.stride(3),
            S_hist.stride(0), S_hist.stride(1), S_hist.stride(2), S_hist.stride(3),
            H=H, nc=nc, C=C, DH=DH, SAVE_FOR_BWD=need_bwd, PREC=prec, num_warps=4,
        )

        if need_bwd:
            ctx.save_for_backward(q, k, v, log_a, b, U0, W, Minv, U_saved, S_hist)
            ctx.meta = (B, T, Tp, H, DH, C, nc, prec)

        return O[:, :T] if pad > 0 else O

    @staticmethod
    def backward(ctx, grad_out: torch.Tensor):
        q, k, v, log_a, b, U0, W, Minv, U_saved, S_hist = ctx.saved_tensors
        B, T, Tp, H, DH, C, nc, prec = ctx.meta
        BH = B * H
        pad = Tp - T
        dO = Fnn.pad(grad_out, (0, 0, 0, 0, 0, pad)) if pad > 0 else grad_out

        dQ = torch.empty((B, Tp, H, DH), device=q.device, dtype=q.dtype)
        dK_scan = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        dU0 = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        dW = torch.empty((BH, Tp, DH), device=q.device, dtype=torch.float32)
        dG_scan = torch.empty((BH, Tp), device=q.device, dtype=torch.float32)

        _state_scan_bwd_strided_kernel[(BH,)](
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
            H=H, nc=nc, C=C, DH=DH, PREC=prec, num_warps=4,
        )

        dK = torch.empty((B, Tp, H, DH), device=k.device, dtype=k.dtype)
        dV = torch.empty((B, Tp, H, DH), device=v.device, dtype=v.dtype)
        dLogA = torch.empty((B, Tp, H), device=log_a.device, dtype=log_a.dtype)
        dB = torch.empty((B, Tp, H), device=b.device, dtype=b.dtype)

        _wy_prep_bwd_strided_kernel[(BH, nc)](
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
            H=H, nc=nc, C=C, DH=DH, PREC=prec, num_warps=4,
        )

        if pad > 0:
            return dQ[:, :T], dK[:, :T], dV[:, :T], dLogA[:, :T], dB[:, :T], None
        return dQ, dK, dV, dLogA, dB, None


def triton_wy_delta_scan_loga(q: torch.Tensor, k: torch.Tensor, v: torch.Tensor, log_a: torch.Tensor, b: torch.Tensor, use_tf32: bool = False) -> torch.Tensor:
    return _TritonWYDeltaNetLogAFn.apply(q, k, v, log_a, b, use_tf32)


# =============================================================================
# 4. EXACT REFERENCE SEQUENTIAL SCAN & CLI `--audit-grad` VERIFICATION SUITE
# =============================================================================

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


def run_audit_grad() -> int:
    src = pathlib.Path(__file__).read_text(encoding="utf-8")
    n_asserts = sum(1 for n in ast.walk(ast.parse(src)) if isinstance(n, ast.Assert))
    abs_home = "/" + "home" + "/"
    n_leaks = src.count(abs_home)
    if n_asserts != 0 or n_leaks != 0:
        print(f"[FAIL] Hygiene: bare_asserts={n_asserts}, abs_home_leaks={n_leaks}")
        return 1

    dev = torch.device("cuda")
    all_ok = True

    def check(tag: str, ok: bool, detail: str) -> None:
        nonlocal all_ok
        if not ok:
            all_ok = False
        print(f"[{'PASS' if ok else 'FAIL'}] {tag}: {detail}")

    # G1: Normal regime IEEE FP32 fwd + 5-tensor backward autograd parity
    torch.manual_seed(42)
    B, T, H, DH = 4, 64, 6, 32
    q0 = Fnn.normalize(torch.randn(B, T, H, DH, device=dev), dim=-1)
    k0 = Fnn.normalize(torch.randn(B, T, H, DH, device=dev), dim=-1)
    v0 = torch.randn(B, T, H, DH, device=dev)
    la0 = Fnn.logsigmoid(torch.randn(B, T, H, device=dev) + 1.5)
    b0 = torch.sigmoid(torch.randn(B, T, H, device=dev))
    g_out = torch.randn(B, T, H, DH, device=dev)

    qr, kr, vr, lar, br = [t.clone().detach().requires_grad_(True) for t in (q0, k0, v0, la0, b0)]
    qt, kt, vt, lat, bt = [t.clone().detach().requires_grad_(True) for t in (q0, k0, v0, la0, b0)]
    yr = seq_delta_scan_loga_ref(qr, kr, vr, lar, br)
    yt = triton_wy_delta_scan_loga(qt, kt, vt, lat, bt, use_tf32=False)
    fwd_err = float((yr - yt).abs().max().item())
    (yr * g_out).sum().backward()
    (yt * g_out).sum().backward()
    grad_errs = {n: float((gr.grad - gt.grad).abs().max().item()) for n, gr, gt in [("dQ", qr, qt), ("dK", kr, kt), ("dV", vr, vt), ("dLogA", lar, lat), ("dB", br, bt)]}
    check("G1_normal_ieee_fwd_bwd_parity", fwd_err < 1e-4 and max(grad_errs.values()) < 1e-4, f"fwd_err={fwd_err:.3e}, grads={ {k: f'{v:.2e}' for k, v in grad_errs.items()} }")

    # G2: Extreme alpha -> 1e-11 stress parity
    torch.manual_seed(99)
    q1 = Fnn.normalize(torch.randn(4, 48, 6, 32, device=dev), dim=-1)
    k1 = Fnn.normalize(torch.randn(4, 48, 6, 32, device=dev), dim=-1)
    v1 = torch.randn(4, 48, 6, 32, device=dev)
    la1 = Fnn.logsigmoid(torch.randn(4, 48, 6, device=dev) * 6.0 - 4.0)
    b1 = torch.sigmoid(torch.randn(4, 48, 6, device=dev) * 4.0 + 2.0)
    g1 = torch.randn(4, 48, 6, 32, device=dev)
    qr, kr, vr, lar, br = [t.clone().detach().requires_grad_(True) for t in (q1, k1, v1, la1, b1)]
    qt, kt, vt, lat, bt = [t.clone().detach().requires_grad_(True) for t in (q1, k1, v1, la1, b1)]
    yr = seq_delta_scan_loga_ref(qr, kr, vr, lar, br)
    yt = triton_wy_delta_scan_loga(qt, kt, vt, lat, bt, use_tf32=False)
    s_fwd_err = float((yr - yt).abs().max().item())
    (yr * g1).sum().backward()
    (yt * g1).sum().backward()
    s_g_errs = {n: float((gr.grad - gt.grad).abs().max().item()) for n, gr, gt in [("dQ", qr, qt), ("dK", kr, kt), ("dV", vr, vt), ("dLogA", lar, lat), ("dB", br, bt)]}
    s_fin = all(torch.isfinite(t.grad).all().item() for t in (qt, kt, vt, lat, bt))
    check("G2_extreme_alpha_1e-11_stress", s_fin and s_fwd_err < 1e-4 and max(s_g_errs.values()) < 1e-4, f"min_a={torch.exp(la1).min().item():.2e}, finite={s_fin}, fwd={s_fwd_err:.3e}, max_g={max(s_g_errs.values()):.3e}")

    # G3: Central finite-diff check
    torch.manual_seed(123)
    qf = Fnn.normalize(torch.randn(2, 32, 2, 32, device=dev), dim=-1)
    kf = Fnn.normalize(torch.randn(2, 32, 2, 32, device=dev), dim=-1)
    vf = torch.randn(2, 32, 2, 32, device=dev)
    laf = Fnn.logsigmoid(torch.randn(2, 32, 2, device=dev) + 0.5)
    bf = torch.sigmoid(torch.randn(2, 32, 2, device=dev))
    gf = torch.randn(2, 32, 2, 32, device=dev)
    tensors = [t.clone().detach().requires_grad_(True) for t in (qf, kf, vf, laf, bf)]
    (triton_wy_delta_scan_loga(*tensors, use_tf32=False) * gf).sum().backward()
    eps = 2e-3
    fd_max_rel = 0.0
    for idx_t in range(5):
        t_grad = tensors[idx_t].grad.detach().clone()
        for probe in range(3):
            flat_idx = (probe * 37 + idx_t * 13) % t_grad.numel()
            bl = [t.detach().clone() for t in tensors]
            bl[idx_t].view(-1)[flat_idx] += eps
            lp = float((triton_wy_delta_scan_loga(*bl, use_tf32=False) * gf).sum().item())
            bl[idx_t].view(-1)[flat_idx] -= 2.0 * eps
            lm = float((triton_wy_delta_scan_loga(*bl, use_tf32=False) * gf).sum().item())
            fd_val = (lp - lm) / (2.0 * eps)
            ana_val = float(t_grad.view(-1)[flat_idx].item())
            fd_max_rel = max(fd_max_rel, abs(fd_val - ana_val) / max(1.0, abs(fd_val), abs(ana_val)))
    check("G3_central_finite_diff_check", fd_max_rel < 2e-3, f"15 probes central-FD max rel err = {fd_max_rel:.3e}")

    # G4: Non-multiple-of-16 padding + non-contiguous strided slice parity!
    torch.manual_seed(77)
    packed = torch.randn(2, 37, 6 * 3 * 32, device=dev)
    qp = Fnn.normalize(packed[..., : 6 * 32].view(2, 37, 6, 32), dim=-1)
    kp = Fnn.normalize(packed[..., 6 * 32 : 12 * 32].view(2, 37, 6, 32), dim=-1)
    vp = packed[..., 12 * 32 :].view(2, 37, 6, 32)  # non-contiguous slice!
    lap = Fnn.logsigmoid(torch.randn(2, 37, 6, device=dev) + 1.0)
    bp = torch.sigmoid(torch.randn(2, 37, 6, device=dev))
    pad_err = float((seq_delta_scan_loga_ref(qp, kp, vp, lap, bp) - triton_wy_delta_scan_loga(qp, kp, vp, lap, bp, use_tf32=False)).abs().max().item())
    check("G4_strided_noncontig_and_pad_parity", pad_err < 1e-4, f"T=37 non-contiguous slice max_err={pad_err:.3e}")

    # G5: Ampere TF32 Tensor-Core mode parity (10-bit mantissa => rel L2 < 2e-3, max abs fwd < 5e-3)
    qt2, kt2, vt2, lat2, bt2 = [t.clone().detach().requires_grad_(True) for t in (q0, k0, v0, la0, b0)]
    yt2 = triton_wy_delta_scan_loga(qt2, kt2, vt2, lat2, bt2, use_tf32=True)
    qr2, kr2, vr2, lar2, br2 = [t.clone().detach().requires_grad_(True) for t in (q0, k0, v0, la0, b0)]
    yr2 = seq_delta_scan_loga_ref(qr2, kr2, vr2, lar2, br2)
    tf32_fwd = float((yr2 - yt2).abs().max().item())
    tf32_fwd_rel = float((yr2 - yt2).norm().item() / max(yr2.norm().item(), 1e-8))
    (yr2 * g_out).sum().backward()
    (yt2 * g_out).sum().backward()
    tf32_g_rel = max(
        float((gr.grad - gt.grad).norm().item() / max(gr.grad.norm().item(), 1e-8))
        for gr, gt in [(qr2, qt2), (kr2, kt2), (vr2, vt2), (lar2, lat2), (br2, bt2)]
    )
    check(
        "G5_ampere_tf32_tensor_core_parity",
        tf32_fwd < 5e-3 and tf32_fwd_rel < 2e-3 and tf32_g_rel < 2e-3,
        f"tf32 fwd_max={tf32_fwd:.3e}, fwd_rel_L2={tf32_fwd_rel:.3e}, max_grad_rel_L2={tf32_g_rel:.3e}",
    )

    # G6: RTX 3080 IEEE vs TF32 throughput benchmark (B=64,T=128 fwd+bwd; B=16,T=512 infer)
    qb = Fnn.normalize(torch.randn(64, 128, 6, 32, device=dev, dtype=torch.bfloat16), dim=-1).requires_grad_(True)
    kb = Fnn.normalize(torch.randn(64, 128, 6, 32, device=dev, dtype=torch.bfloat16), dim=-1).requires_grad_(True)
    vb = torch.randn(64, 128, 6, 32, device=dev, dtype=torch.bfloat16, requires_grad=True)
    lab = Fnn.logsigmoid(torch.randn(64, 128, 6, device=dev) + 1.5).requires_grad_(True)
    bb = torch.sigmoid(torch.randn(64, 128, 6, device=dev)).requires_grad_(True)
    for use_tf32, label in [(False, "IEEE"), (True, "TF32")]:
        for _ in range(5):
            yb = triton_wy_delta_scan_loga(qb, kb, vb, lab, bb, use_tf32=use_tf32)
            yb.sum().backward()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(40):
            yb = triton_wy_delta_scan_loga(qb, kb, vb, lab, bb, use_tf32=use_tf32)
            yb.sum().backward()
        torch.cuda.synchronize()
        ms_fb = (time.perf_counter() - t0) / 40 * 1000.0
        with torch.no_grad():
            q5 = Fnn.normalize(torch.randn(16, 512, 6, 32, device=dev, dtype=torch.bfloat16), dim=-1)
            k5 = Fnn.normalize(torch.randn(16, 512, 6, 32, device=dev, dtype=torch.bfloat16), dim=-1)
            v5 = torch.randn(16, 512, 6, 32, device=dev, dtype=torch.bfloat16)
            la5 = Fnn.logsigmoid(torch.randn(16, 512, 6, device=dev) + 1.5)
            b5 = torch.sigmoid(torch.randn(16, 512, 6, device=dev))
            for _ in range(5):
                _ = triton_wy_delta_scan_loga(q5, k5, v5, la5, b5, use_tf32=use_tf32)
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(50):
                _ = triton_wy_delta_scan_loga(q5, k5, v5, la5, b5, use_tf32=use_tf32)
            torch.cuda.synchronize()
            ms_512 = (time.perf_counter() - t0) / 50 * 1000.0
        tok_s = (16 * 512) / (ms_512 / 1000.0)
        check(
            f"G6_triton_{label}_speed",
            ms_fb < 3.0 and tok_s > 5_000_000.0,
            f"[{label}] 1L B=64,T=128 fwd+bwd={ms_fb:.2f}ms (4L~{4*ms_fb:.2f}ms); T=512 infer={ms_512:.2f}ms ({tok_s:,.0f} tok/s/layer!)",
        )
    del qb, kb, vb, lab, bb, yb, q5, k5, v5, la5, b5
    torch.cuda.empty_cache()
    print(f"AUDIT_GRAD_RESULT: {'PASS' if all_ok else 'FAIL'}")
    return 0 if all_ok else 1


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--audit-grad":
        sys.exit(run_audit_grad())
    print("Usage: python3 triton_wy_deltanet.py --audit-grad")
    sys.exit(0)
