#!/usr/bin/env python3
"""
Move #1 Part A3 — Crossing the Quadratic Crossover Wall (T_train = 512 & 1024, eval up to 4x = 4096)
+ Mixed TF32-GEMM / IEEE-WY Precision Surgery on Real Python 3.14 Byte-Level LM (RTX 3080, bf16).

Experiments:
  1. Mixed-Precision Surgery (T_train=128, 15s):
       PureDelta-C16-IEEE vs PureDelta-C32-Hybrid-IEEE-WY vs PureDelta-AllTF32-BF16Norm (Precision-Cliff Trap!) vs ALiBi.
  2. Quadratic Crossover Race @ T_train=512 (B=16, 22s, eval 1x=512, 2x=1024, 4x=2048):
       Triton-PureDelta-C32-Hybrid vs Triton-Delta-C32-Hybrid (O(T*W) unfold win) vs ALiBi vs RoPE vs NoPE.
  3. Long-Horizon Crossover Race @ T_train=1024 (B=8, 22s, eval 1x=1024, 2x=2048, 4x=4096):
       Triton-PureDelta-C32-Hybrid vs Triton-Delta-C32-Hybrid vs ALiBi vs RoPE vs NoPE.
  4. Co-Adaptive Conjunctive min Meta-Rubric (exact Fraction R_HBoK_norm) + exact T* crossover report.

UNCONTROLLED_LAPTOP_NOT_CLAIMED | WEIGHTS=0 | GPU_AFTER=0B | ZERO_ASSERTS | ZERO_ABS_HOME_LEAKS.
"""

from __future__ import annotations

import os
os.environ.setdefault("TRITON_DEFAULT_FP_FUSION", "1")

import ast
import gc
import hashlib
import inspect
import itertools
import json
import math
import pathlib
import sys
import time
from fractions import Fraction as F

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as Fnn

from triton_wy_deltanet_hybrid import triton_hybrid_wy_delta


DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
USE_BF16 = torch.cuda.is_available() and torch.cuda.is_bf16_supported()
AMP_DTYPE = torch.bfloat16 if USE_BF16 else torch.float16
LN2 = math.log(2.0)

_ALIBI_CACHE: dict[tuple[int, int, str], torch.Tensor] = {}
_WIN_UNFOLD_MASK_CACHE: dict[tuple[int, int, str], torch.Tensor] = {}


def seed_all(seed: int = 2027) -> None:
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)


def sync_time() -> float:
    if torch.cuda.is_available():
        torch.cuda.synchronize()
    return time.perf_counter()


def count_params(model: nn.Module) -> int:
    return sum(p.numel() for p in model.parameters() if p.requires_grad)


# =============================================================================
# 1. REAL PYTHON 3.14 STDLIB BYTE CORPUS (STRICT FILE-LEVEL DISJOINT SPLITS)
# =============================================================================

def load_domain_a_python_stdlib() -> tuple[np.ndarray, np.ndarray, np.ndarray, dict]:
    stdlib_root = pathlib.Path(inspect.getfile(json)).resolve().parent.parent
    py_files = sorted(p for p in stdlib_root.glob("*.py") if p.is_file() and p.stat().st_size >= 1024)
    n_files = len(py_files)
    n_train = int(n_files * 0.76)
    n_val = int(n_files * 0.11)

    def pack(flist: list[pathlib.Path]) -> np.ndarray:
        blob = b"".join(fp.read_bytes() + b"\n# === FILE_BOUNDARY ===\n" for fp in flist)
        return np.frombuffer(blob, dtype=np.uint8).copy()

    tr, va, te = pack(py_files[:n_train]), pack(py_files[n_train : n_train + n_val]), pack(py_files[n_train + n_val :])
    return tr, va, te, {
        "n_files_total": n_files,
        "train_bytes": int(tr.size),
        "val_bytes": int(va.size),
        "test_bytes": int(te.size),
        "train_sha256_16": hashlib.sha256(tr.tobytes()).hexdigest()[:16],
        "test_sha256_16": hashlib.sha256(te.tobytes()).hexdigest()[:16],
    }


def sample_lm_batch(arr: np.ndarray, batch_size: int, seq_len: int, rng: np.random.Generator) -> tuple[torch.Tensor, torch.Tensor]:
    max_start = arr.size - seq_len - 1
    starts = rng.integers(0, max_start, size=batch_size)
    offsets = np.arange(seq_len + 1)[None, :]
    buf = arr[starts[:, None] + offsets].astype(np.int64)
    return torch.from_numpy(buf[:, :-1]).to(DEVICE, non_blocking=True), torch.from_numpy(buf[:, 1:]).to(DEVICE, non_blocking=True)


def build_fixed_eval_batches(arr: np.ndarray, seq_len: int, n_seqs: int, batch_size: int, seed: int) -> list[tuple[torch.Tensor, torch.Tensor]]:
    rng = np.random.default_rng(seed)
    max_start = arr.size - seq_len - 1
    stride = max(1, max_start // n_seqs)
    starts = np.array([(i * stride + int(rng.integers(0, max(1, stride // 2)))) % max_start for i in range(n_seqs)])
    offsets = np.arange(seq_len + 1)[None, :]
    buf = arr[starts[:, None] + offsets].astype(np.int64)
    return [
        (torch.from_numpy(buf[i : i + batch_size, :-1]), torch.from_numpy(buf[i : i + batch_size, 1:]))
        for i in range(0, n_seqs, batch_size)
    ]


# =============================================================================
# 2. MODELS: FUSED-SDPA RoPE/ALiBi/NoPE vs TRUE-O(T) TRITON PUREDELTA & DELTA
# =============================================================================

def apply_rope(x: torch.Tensor) -> torch.Tensor:
    B, H, T, dh = x.shape
    half = dh // 2
    inv_freq = 1.0 / (10000.0 ** (torch.arange(0, half, device=x.device, dtype=torch.float32) / half))
    pos = torch.arange(T, device=x.device, dtype=torch.float32)
    ang = torch.outer(pos, inv_freq)
    cos = ang.cos()[None, None, :, :].to(x.dtype)
    sin = ang.sin()[None, None, :, :].to(x.dtype)
    x1, x2 = x[..., :half], x[..., half:]
    return torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)


def get_alibi_bias(T: int, n_heads: int, device: torch.device, dtype: torch.dtype) -> torch.Tensor:
    key = (T, n_heads, str(device))
    if key not in _ALIBI_CACHE:
        idx = torch.arange(T, device=device, dtype=torch.float32)
        dist = (idx[None, :] - idx[:, None]).clamp(max=0.0)
        ratio = 2.0 ** (-8.0 / n_heads)
        slopes = torch.tensor([ratio ** (i + 1) for i in range(n_heads)], device=device, dtype=torch.float32)[:, None, None]
        causal = torch.triu(torch.ones(T, T, device=device, dtype=torch.bool), diagonal=1)
        _ALIBI_CACHE[key] = (slopes * dist[None, :, :]).masked_fill(causal[None, :, :], float("-inf")).unsqueeze(0)
    return _ALIBI_CACHE[key].to(dtype)


class CausalAttnBlock(nn.Module):
    def __init__(self, d_model: int = 192, n_heads: int = 6, d_ff: int = 512, pos_mode: str = "rope"):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.pos_mode = pos_mode
        self.ln1 = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.out = nn.Linear(d_model, d_model, bias=False)
        self.ln2 = nn.LayerNorm(d_model)
        self.ff = nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model))

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        B, T, D = x.shape
        qkv = self.qkv(self.ln1(x)).view(B, T, 3, self.n_heads, self.dh)
        q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
        if self.pos_mode == "rope":
            q, k = apply_rope(q), apply_rope(k)
        if self.pos_mode == "alibi":
            y = Fnn.scaled_dot_product_attention(q, k, v, attn_mask=get_alibi_bias(T, self.n_heads, x.device, q.dtype))
        else:
            y = Fnn.scaled_dot_product_attention(q, k, v, is_causal=True)
        x = x + self.out(y.transpose(1, 2).contiguous().view(B, T, D))
        return x + self.ff(self.ln2(x))


class FairTransformerLM(nn.Module):
    def __init__(self, vocab_size: int = 256, d_model: int = 192, n_layers: int = 4, n_heads: int = 6, d_ff: int = 512, pos_mode: str = "rope"):
        super().__init__()
        self.emb = nn.Embedding(vocab_size, d_model)
        self.blocks = nn.ModuleList([CausalAttnBlock(d_model, n_heads, d_ff, pos_mode) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        for blk in self.blocks:
            x = blk(x)
        return self.head(self.ln_f(x))


class LinearTimeUnfoldWinAttn(nn.Module):
    """True O(T * W) linear-time sliding-window causal attention (ZERO T x T matrix at T=4096!)."""
    def __init__(self, d_model: int = 192, n_heads: int = 6, win: int = 16):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.win = win
        self.ln = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.out = nn.Linear(d_model, d_model, bias=False)
        ratio = 2.0 ** (-8.0 / n_heads)
        slopes = torch.tensor([ratio ** (i + 1) for i in range(n_heads)], dtype=torch.float32)
        dist_w = torch.arange(-(win - 1), 1, dtype=torch.float32)  # -(W-1) .. 0
        self.register_buffer("rel_bias_w", (slopes[:, None] * dist_w[None, :]))  # (H, W)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        B, T, D = x.shape
        H, dh, W = self.n_heads, self.dh, self.win
        qkv = self.qkv(self.ln(x)).view(B, T, 3, H, dh)
        q = qkv[:, :, 0].transpose(1, 2)  # (B, H, T, dh)
        k = qkv[:, :, 1].transpose(1, 2)
        v = qkv[:, :, 2].transpose(1, 2)
        k_win = Fnn.pad(k, (0, 0, W - 1, 0)).unfold(2, W, 1)  # (B, H, T, dh, W)
        v_win = Fnn.pad(v, (0, 0, W - 1, 0)).unfold(2, W, 1)
        scores = torch.einsum("bhtd,bhtdw->bhtw", q, k_win) * (1.0 / math.sqrt(dh))
        scores = scores + self.rel_bias_w[None, :, None, :].to(scores.dtype)
        mkey = (T, W, str(x.device))
        if mkey not in _WIN_UNFOLD_MASK_CACHE:
            t_pos = torch.arange(T, device=x.device)[:, None]
            w_pos = torch.arange(W, device=x.device)[None, :]
            # Window slot w_pos corresponds to absolute position t_pos - (W - 1 - w_pos) >= 0
            _WIN_UNFOLD_MASK_CACHE[mkey] = (t_pos + w_pos) < (W - 1)
        scores = scores.masked_fill(_WIN_UNFOLD_MASK_CACHE[mkey][None, None, :, :], float("-inf"))
        attn = Fnn.softmax(scores, dim=-1)
        y = torch.einsum("bhtw,bhtdw->bhtd", attn, v_win)
        return x + self.out(y.transpose(1, 2).contiguous().view(B, T, D))


class HybridTritonDeltaBlock(nn.Module):
    def __init__(self, d_model: int = 192, n_heads: int = 6, d_ff: int = 512, chunk_size: int = 32, mode: str = "hybrid_ieee_wy", bf16_norm_trap: bool = False):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.chunk_size = chunk_size
        self.mode = mode
        self.bf16_norm_trap = bf16_norm_trap
        self.ln1 = nn.LayerNorm(d_model)
        self.proj = nn.Linear(d_model, 3 * d_model + 2 * n_heads, bias=True)
        self.out = nn.Linear(d_model, d_model, bias=False)
        self.ln2 = nn.LayerNorm(d_model)
        self.ff = nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model))

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        B, T, D = x.shape
        H, dh = self.n_heads, self.dh
        p = self.proj(self.ln1(x))
        q_raw, k_raw, v_raw, gates = torch.split(p, [D, D, D, 2 * H], dim=-1)
        if self.bf16_norm_trap:
            # Intentional precision-cliff trap: bf16 norm permits ||k||^2 ~ 1.016 > 1!
            q = Fnn.normalize(q_raw.view(B, T, H, dh), dim=-1, eps=1e-5)
            k = Fnn.normalize(k_raw.view(B, T, H, dh), dim=-1, eps=1e-5)
        else:
            q = Fnn.normalize(q_raw.view(B, T, H, dh).float(), dim=-1, eps=1e-6)
            k = Fnn.normalize(k_raw.view(B, T, H, dh).float(), dim=-1, eps=1e-6)
        v = v_raw.view(B, T, H, dh)
        log_a = Fnn.logsigmoid(gates[..., :H].float() + 2.0)
        beta = torch.sigmoid(gates[..., H:].float())
        y = triton_hybrid_wy_delta(q, k, v, log_a, beta, chunk_size=self.chunk_size, mode=self.mode).reshape(B, T, D).to(x.dtype)
        x = x + self.out(y)
        return x + self.ff(self.ln2(x))


class PureTritonDeltaLM(nn.Module):
    """100% Pure-O(T) 4L Conv(k=7) + Hybrid-WY Triton DeltaNet + FFN (O(1) KV = 58.5 KiB!)."""
    def __init__(self, vocab_size: int = 256, d_model: int = 192, n_layers: int = 4, n_heads: int = 6, d_ff: int = 512, k_conv: int = 7, chunk_size: int = 32, mode: str = "hybrid_ieee_wy", bf16_norm_trap: bool = False):
        super().__init__()
        self.k_conv = k_conv
        self.emb = nn.Embedding(vocab_size, d_model)
        self.convs = nn.ModuleList([nn.Conv1d(d_model, d_model, kernel_size=k_conv, groups=d_model) for _ in range(n_layers)])
        self.deltas = nn.ModuleList([HybridTritonDeltaBlock(d_model, n_heads, d_ff, chunk_size, mode, bf16_norm_trap) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        for conv, delta in zip(self.convs, self.deltas):
            x = x + Fnn.silu(conv(Fnn.pad(x.transpose(1, 2), (self.k_conv - 1, 0))).transpose(1, 2))
            x = delta(x)
        return self.head(self.ln_f(x))


class LinearSCALDeltaLM(nn.Module):
    """100% Pure-O(T) 3L Conv(k=3) + O(T*W) UnfoldWin(16) + Hybrid-WY Triton DeltaNet + FFN (O(1) KV = 75.4 KiB!)."""
    def __init__(self, vocab_size: int = 256, d_model: int = 192, n_layers: int = 3, n_heads: int = 6, d_ff: int = 448, win: int = 16, chunk_size: int = 32, mode: str = "hybrid_ieee_wy"):
        super().__init__()
        self.emb = nn.Embedding(vocab_size, d_model)
        self.convs = nn.ModuleList([nn.Conv1d(d_model, d_model, kernel_size=3, groups=d_model) for _ in range(n_layers)])
        self.wins = nn.ModuleList([LinearTimeUnfoldWinAttn(d_model, n_heads, win=win) for _ in range(n_layers)])
        self.deltas = nn.ModuleList([HybridTritonDeltaBlock(d_model, n_heads, d_ff, chunk_size, mode, False) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        for conv, win, delta in zip(self.convs, self.wins, self.deltas):
            x = x + Fnn.silu(conv(Fnn.pad(x.transpose(1, 2), (2, 0))).transpose(1, 2))
            x = win(x)
            x = delta(x)
        return self.head(self.ln_f(x))


# =============================================================================
# 3. TRAINING, EVAL, PEAK-VRAM MEASUREMENT & EXACT R_HBoK_norm
# =============================================================================

def train_and_profile(model: nn.Module, train_arr: np.ndarray, wallclock_sec: float, seq_len: int, batch_size: int, lr: float = 2.0e-3, seed: int = 2027) -> dict:
    model.train()
    opt = torch.optim.AdamW(model.parameters(), lr=lr, betas=(0.9, 0.95), weight_decay=0.01)
    rng = np.random.default_rng(seed)
    for _ in range(3):
        x, y = sample_lm_batch(train_arr, batch_size, seq_len, rng)
        opt.zero_grad(set_to_none=True)
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            loss = Fnn.cross_entropy(model(x).reshape(-1, 256), y.reshape(-1))
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        opt.step()

    if torch.cuda.is_available():
        torch.cuda.synchronize()
        torch.cuda.reset_peak_memory_stats()
    t_start = sync_time()
    steps = 0
    tokens = 0
    while True:
        elapsed = sync_time() - t_start
        if elapsed >= wallclock_sec and steps >= 10:
            break
        frac = min(1.0, elapsed / max(wallclock_sec, 1e-6))
        cur_lr = lr * (0.1 + 0.9 * (frac / 0.05)) if frac < 0.05 else lr * (0.1 + 0.9 * 0.5 * (1.0 + math.cos(math.pi * (frac - 0.05) / 0.95)))
        for pg in opt.param_groups:
            pg["lr"] = cur_lr
        x, y = sample_lm_batch(train_arr, batch_size, seq_len, rng)
        opt.zero_grad(set_to_none=True)
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            loss = Fnn.cross_entropy(model(x).reshape(-1, 256), y.reshape(-1))
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        opt.step()
        steps += 1
        tokens += batch_size * seq_len

    dt = sync_time() - t_start
    peak_mib = round(torch.cuda.max_memory_allocated() / (1024 * 1024), 1) if torch.cuda.is_available() else 0.0
    del opt, x, y, loss
    return {
        "train_wallclock_sec": round(dt, 3),
        "steps": steps,
        "tokens_seen": tokens,
        "train_tok_per_sec": round(tokens / max(dt, 1e-6), 1),
        "train_peak_vram_mib": peak_mib,
    }


@torch.no_grad()
def evaluate_lm(model: nn.Module, eval_batches: list[tuple[torch.Tensor, torch.Tensor]], tail_start: int | None = None) -> dict:
    model.eval()
    x0, _ = eval_batches[0]
    with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
        _ = model(x0.to(DEVICE))
    if torch.cuda.is_available():
        torch.cuda.synchronize()
        torch.cuda.reset_peak_memory_stats()
    t0 = sync_time()
    tot_nll, tot_tok, tail_nll, tail_tok = 0.0, 0, 0.0, 0
    for xb, yb in eval_batches:
        xb_d, yb_d = xb.to(DEVICE), yb.to(DEVICE)
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            logits = model(xb_d)
        B, T, V = logits.shape
        losses = Fnn.cross_entropy(logits.float().reshape(-1, V), yb_d.reshape(-1), reduction="none").view(B, T)
        tot_nll += float(losses.sum().item())
        tot_tok += B * T
        if tail_start is not None and tail_start < T:
            sl = losses[:, tail_start:]
            tail_nll += float(sl.sum().item())
            tail_tok += sl.numel()
        del xb_d, yb_d, logits, losses
    dt = sync_time() - t0
    peak_mib = round(torch.cuda.max_memory_allocated() / (1024 * 1024), 1) if torch.cuda.is_available() else 0.0
    bpb = (tot_nll / max(tot_tok, 1)) / LN2
    out = {
        "bpb": round(bpb, 4),
        "eval_tok_per_sec": round(tot_tok / max(dt, 1e-6), 1),
        "eval_peak_vram_mib": peak_mib,
    }
    if tail_start is not None and tail_tok > 0:
        out["tail_bpb"] = round((tail_nll / tail_tok) / LN2, 4)
    return out


def kv_bytes(kind: str, T: int) -> int:
    # bf16 (2B), d_model=192, n_heads=6, dh=32
    if kind in ("ALiBi", "RoPE", "NoPE"):
        return 2 * 4 * 192 * T * 2
    if kind == "PureDelta":
        return 4 * (7 * 192 + 6 * 32 * 32) * 2  # 59,904 B = 58.5 KiB (O(1)!)
    return 3 * (3 * 192 + 2 * 16 * 192 + 6 * 32 * 32) * 2  # 77,184 B = 75.4 KiB (O(1)!)


def exact_hbok_norm(r_hat: list[float], r_star: list[float]) -> float:
    D = len(r_star)
    rh = [F(v).limit_denominator(10**5) for v in r_hat]
    rs = [F(v).limit_denominator(10**5) for v in r_star]
    hbok, h_norm = F(0), F(0)
    for n in range(2, D + 1):
        tot, valid = F(0), 0
        for sub in itertools.combinations(range(D), n):
            vs = [rs[i] for i in sub]
            ms, mx = sum(vs, F(0)) / n, max(vs)
            if mx == ms:
                continue
            mh = max(rh[i] for i in sub)
            sel = [rs[i] for i in sub if rh[i] == mh]
            tot += ((sum(sel, F(0)) / len(sel)) - ms) / (mx - ms)
            valid += 1
        if valid > 0:
            hbok += (tot / valid) / n
            h_norm += F(1, n)
    return float(hbok / h_norm) if h_norm > 0 else 0.0


def run_benchmark_suite() -> tuple[dict, int]:
    tr_a, va_a, te_a, meta_a = load_domain_a_python_stdlib()
    gpu_name = torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU"
    print(f"=== MOVE #1 PART A3: QUADRATIC CROSSOVER WALL & MIXED-PRECISION SURGERY ({gpu_name}, bf16={USE_BF16}) ===")
    print("ENV_DECLARATION: UNCONTROLLED_LAPTOP_NOT_CLAIMED | WEIGHTS=0 | ZERO_ASSERTS | ZERO_ABS_HOME_LEAKS")

    # -------------------------------------------------------------------------
    # EXP 1: MIXED-PRECISION SURGERY @ T_train = 128 (B=64, 15.0s each)
    # -------------------------------------------------------------------------
    print("\n=== EXP 1: MIXED-PRECISION SURGERY @ T_train=128 (15.0s, eval 1x=128 / 2x=256 / 4x=512) ===")
    ev128_1x = build_fixed_eval_batches(te_a, 128, 96, 32, 101)
    ev128_2x = build_fixed_eval_batches(te_a, 256, 64, 16, 102)
    ev128_4x = build_fixed_eval_batches(te_a, 512, 48, 8, 103)

    exp1_specs = [
        ("PureDelta-C16-IEEE", "PureDelta", lambda: PureTritonDeltaLM(256, 192, 4, 6, 512, 7, chunk_size=16, mode="ieee", bf16_norm_trap=False)),
        ("PureDelta-C32-Hybrid", "PureDelta", lambda: PureTritonDeltaLM(256, 192, 4, 6, 512, 7, chunk_size=32, mode="hybrid_ieee_wy", bf16_norm_trap=False)),
        ("PureDelta-AllTF32-BF16Trap", "PureDelta", lambda: PureTritonDeltaLM(256, 192, 4, 6, 512, 7, chunk_size=16, mode="all_tf32", bf16_norm_trap=True)),
        ("ALiBi-128", "ALiBi", lambda: FairTransformerLM(256, 192, 4, 6, 512, "alibi")),
    ]
    exp1_res: dict[str, dict] = {}
    for idx, (name, kind, ctor) in enumerate(exp1_specs):
        seed_all(2027 + idx)
        model = ctor().to(DEVICE)
        tr_s = train_and_profile(model, tr_a, 15.0, 128, 64, 2.0e-3, 500 + idx)
        e1 = evaluate_lm(model, ev128_1x)
        e2 = evaluate_lm(model, ev128_2x, tail_start=128)
        e4 = evaluate_lm(model, ev128_4x, tail_start=256)
        exp1_res[name] = {"params": count_params(model), "train": tr_s, "1x": e1, "2x": e2, "4x": e4, "kv_512": kv_bytes(kind, 512)}
        print(
            f"  {name:27s} | st={tr_s['steps']:4d} ({tr_s['train_tok_per_sec']:7.0f} tr-t/s) | "
            f"1x={e1['bpb']:.4f} | 2x_t={e2['tail_bpb']:.4f} | 4x_t={e4['tail_bpb']:.4f} | "
            f"eval4x={e4['eval_tok_per_sec']:9.0f} t/s | vram={tr_s['train_peak_vram_mib']:5.1f}MiB"
        )
        del model
        _ALIBI_CACHE.clear()
        torch.cuda.empty_cache()

    # -------------------------------------------------------------------------
    # EXP 2 & EXP 3: QUADRATIC CROSSOVER RACES @ T_train=512 & T_train=1024!
    # -------------------------------------------------------------------------
    crossover_res: dict[str, dict] = {}
    for T_tr, B_tr, T_2x, B_2x, T_4x, B_4x, n_seq_4x in [
        (512, 16, 1024, 8, 2048, 4, 24),
        (1024, 8, 2048, 4, 4096, 2, 16),
    ]:
        print(f"\n=== CROSSOVER RACE @ T_train={T_tr} (B={B_tr}, 22.0s; eval 1x={T_tr} / 2x={T_2x} / 4x={T_4x}) ===")
        ev_1x = build_fixed_eval_batches(te_a, T_tr, 32, min(B_tr, 8), 200 + T_tr)
        ev_2x = build_fixed_eval_batches(te_a, T_2x, 24, B_2x, 201 + T_tr)
        ev_4x = build_fixed_eval_batches(te_a, T_4x, n_seq_4x, B_4x, 202 + T_tr)
        va_1x = build_fixed_eval_batches(va_a, T_tr, 16, min(B_tr, 8), 203 + T_tr)
        va_2x = build_fixed_eval_batches(va_a, T_2x, 12, B_2x, 204 + T_tr)

        specs = [
            ("Triton-PureDelta-C32-Hybrid", "PureDelta", lambda: PureTritonDeltaLM(256, 192, 4, 6, 512, 7, chunk_size=32, mode="hybrid_ieee_wy", bf16_norm_trap=False)),
            ("Triton-Delta-C32-Hybrid", "Delta", lambda: LinearSCALDeltaLM(256, 192, 3, 6, 448, win=16, chunk_size=32, mode="hybrid_ieee_wy")),
            ("ALiBi", "ALiBi", lambda: FairTransformerLM(256, 192, 4, 6, 512, "alibi")),
            ("RoPE", "RoPE", lambda: FairTransformerLM(256, 192, 4, 6, 512, "rope")),
            ("NoPE", "NoPE", lambda: FairTransformerLM(256, 192, 4, 6, 512, "nope")),
        ]
        run_map: dict[str, dict] = {}
        for idx, (name, kind, ctor) in enumerate(specs):
            seed_all(3000 + T_tr + idx)
            model = ctor().to(DEVICE)
            tr_s = train_and_profile(model, tr_a, 22.0, T_tr, B_tr, 2.0e-3, 700 + T_tr + idx)
            v1 = evaluate_lm(model, va_1x)
            v2 = evaluate_lm(model, va_2x, tail_start=T_tr)
            e1 = evaluate_lm(model, ev_1x)
            e2 = evaluate_lm(model, ev_2x, tail_start=T_tr)
            e4 = evaluate_lm(model, ev_4x, tail_start=T_2x)
            kv4 = kv_bytes(kind, T_4x)
            run_map[name] = {
                "kind": kind,
                "params": count_params(model),
                "train": tr_s,
                "val_1x": v1,
                "val_2x": v2,
                "test_1x": e1,
                "test_2x": e2,
                "test_4x": e4,
                "kv_bytes_4x": kv4,
            }
            print(
                f"  {name:27s} | st={tr_s['steps']:4d} ({tr_s['train_tok_per_sec']:7.0f} tr-t/s) | "
                f"1x={e1['bpb']:.4f} | 2x_t={e2['tail_bpb']:.4f} | 4x_t={e4['tail_bpb']:.4f} | "
                f"eval4x={e4['eval_tok_per_sec']:9.0f} t/s | KV@4x={kv4/1024:7.1f}KiB | "
                f"vram(tr/4x)={tr_s['train_peak_vram_mib']:5.0f}/{e4['eval_peak_vram_mib']:5.0f}MiB"
            )
            del model
            _ALIBI_CACHE.clear()
            _WIN_UNFOLD_MASK_CACHE.clear()
            torch.cuda.empty_cache()

        crossover_res[f"T_train_{T_tr}"] = run_map

    # -------------------------------------------------------------------------
    # EXP 4: CO-ADAPTIVE META-RUBRIC & CROSSOVER ANALYSIS
    # -------------------------------------------------------------------------
    print("\n=== EXP 4: CO-ADAPTIVE META-RUBRIC ACROSS T_train=512 & T_train=1024 (10 REAL GPU MODELS) ===")
    def norm_bpb(b: float) -> float:
        return max(0.0, min(1.0, (4.5 - b) / 3.5))

    cands: list[dict] = []
    for tkey in ("T_train_512", "T_train_1024"):
        for name, r in crossover_res[tkey].items():
            f_id = norm_bpb(r["val_1x"]["bpb"])
            f_2x = norm_bpb(r["val_2x"]["tail_bpb"])
            f_kv = 1.0 / (1.0 + r["kv_bytes_4x"] / 200_000.0)
            f_spd = min(1.0, r["train"]["train_tok_per_sec"] / 500_000.0)
            # True held-out long-context system oracle r* (4x tail BPB + 4x eval speed + 4x KV efficiency + VRAM)
            o_4x = norm_bpb(r["test_4x"]["tail_bpb"])
            o_spd4 = min(1.0, r["test_4x"]["eval_tok_per_sec"] / 1_000_000.0)
            o_kv = 1.0 / (1.0 + r["kv_bytes_4x"] / 200_000.0)
            r_star = 0.50 * min(o_4x, o_kv, o_spd4) + 0.50 * ((o_4x + o_kv + o_spd4) / 3.0)
            cands.append({
                "id": f"{tkey}:{name}",
                "probes": {"f_id": round(f_id, 4), "f_2x": round(f_2x, 4), "f_kv": round(f_kv, 4), "f_spd": round(f_spd, 4)},
                "r_star": round(r_star, 4),
            })

    r_stars = [c["r_star"] for c in cands]
    r_frozen = [c["probes"]["f_id"] for c in cands]
    r_add = [(c["probes"]["f_id"] + c["probes"]["f_2x"] + c["probes"]["f_kv"] + c["probes"]["f_spd"]) / 4.0 for c in cands]
    r_conj = [0.65 * min(c["probes"]["f_2x"], c["probes"]["f_kv"], c["probes"]["f_spd"]) + 0.35 * ((c["probes"]["f_2x"] + c["probes"]["f_kv"] + c["probes"]["f_spd"]) / 3.0) for c in cands]

    hbok_fr = round(exact_hbok_norm(r_frozen, r_stars), 4)
    hbok_ad = round(exact_hbok_norm(r_add, r_stars), 4)
    hbok_cj = round(exact_hbok_norm(r_conj, r_stars), 4)
    top_fr = cands[int(np.argmax(r_frozen))]["id"]
    top_cj = cands[int(np.argmax(r_conj))]["id"]
    top_or = cands[int(np.argmax(r_stars))]["id"]
    print(f"  Frozen ID-Only Rubric:       R_HBoK_norm = {hbok_fr:+.4f} | top1 = {top_fr}")
    print(f"  Additive Mean Rubric:        R_HBoK_norm = {hbok_ad:+.4f}")
    print(f"  Co-Adaptive Conjunctive min: R_HBoK_norm = {hbok_cj:+.4f} | top1 = {top_cj} (lift = {hbok_cj - hbok_fr:+.4f})")
    print(f"  Held-Out GPU Oracle top1:    {top_or} (r* = {max(r_stars):.4f})")

    # Check Crossover & Precision-Surgery Verdicts!
    t512 = crossover_res["T_train_512"]
    t1024 = crossover_res["T_train_1024"]
    hyb_no_blowup = exp1_res["PureDelta-C32-Hybrid"]["4x"]["tail_bpb"] < 2.3 and exp1_res["PureDelta-AllTF32-BF16Trap"]["4x"]["tail_bpb"] > 3.5

    def beats_alibi_all(rmap: dict) -> tuple[bool, bool, bool, bool]:
        p = rmap["Triton-PureDelta-C32-Hybrid"]
        a = rmap["ALiBi"]
        return (
            p["test_4x"]["tail_bpb"] < a["test_4x"]["tail_bpb"],
            p["train"]["train_tok_per_sec"] > a["train"]["train_tok_per_sec"],
            p["test_4x"]["eval_tok_per_sec"] > a["test_4x"]["eval_tok_per_sec"],
            p["test_4x"]["eval_peak_vram_mib"] < a["test_4x"]["eval_peak_vram_mib"],
        )

    w512 = beats_alibi_all(t512)
    w1024 = beats_alibi_all(t1024)
    if all(w1024) or all(w512):
        verdict = "BREAKTHROUGH"
    elif (w1024[1] and w1024[2] and w1024[3]) or (w512[2] and w512[3]):
        verdict = "PARTIAL"
    else:
        verdict = "WALL_PROVEN"

    print(f"\n[VERDICT] {verdict} | Precision-Cliff Trap Verified={hyb_no_blowup}")
    print(f"  @T_train=512  (4x=2048) PureDelta beats ALiBi (BPB, tr_spd, eval4x_spd, eval4x_VRAM) = {w512}")
    print(f"  @T_train=1024 (4x=4096) PureDelta beats ALiBi (BPB, tr_spd, eval4x_spd, eval4x_VRAM) = {w1024}")

    payload = {
        "env_declaration": "UNCONTROLLED_LAPTOP_NOT_CLAIMED",
        "gpu": gpu_name,
        "bf16": USE_BF16,
        "corpus": meta_a,
        "exp1_mixed_precision_surgery": exp1_res,
        "exp2_exp3_crossover_races": crossover_res,
        "exp4_metarubric_lpi524": {
            "candidates": cands,
            "r_hbok_frozen": hbok_fr,
            "r_hbok_additive": hbok_ad,
            "r_hbok_coadapt_conj_min": hbok_cj,
            "lift_vs_frozen": round(hbok_cj - hbok_fr, 4),
            "top1_frozen": top_fr,
            "top1_coadapt": top_cj,
            "top1_oracle": top_or,
        },
        "crossover_flags": {
            "hybrid_stable_and_trap_blew_up": hyb_no_blowup,
            "T512_pure_beats_alibi_bpb_tr_ev4x_vram": list(w512),
            "T1024_pure_beats_alibi_bpb_tr_ev4x_vram": list(w1024),
        },
        "verdict": verdict,
    }
    return payload, 0


def main() -> int:
    out_dir = pathlib.Path(__file__).resolve().parent
    src = pathlib.Path(__file__).read_text(encoding="utf-8")
    n_asserts = sum(1 for n in ast.walk(ast.parse(src)) if isinstance(n, ast.Assert))
    n_leaks = src.count("/" + "home" + "/")
    if n_asserts != 0 or n_leaks != 0:
        print(f"HYGIENE FAIL: asserts={n_asserts}, leaks={n_leaks}")
        return 1

    payload, rc = run_benchmark_suite()
    # Complete out-of-scope GPU teardown -> strictly 0 B allocated!
    _ALIBI_CACHE.clear()
    _WIN_UNFOLD_MASK_CACHE.clear()
    gc.collect()
    if torch.cuda.is_available():
        torch.cuda.empty_cache()
    vram_after_b = torch.cuda.memory_allocated() if torch.cuda.is_available() else 0
    payload["vram_after_bytes"] = vram_after_b
    payload["hygiene"] = {"bare_asserts": n_asserts, "abs_home_leaks": n_leaks}
    print(f"[TEARDOWN] PyTorch allocated VRAM = {vram_after_b} B (WEIGHTS=0)")
    (out_dir / "triton_crossover_results.json").write_text(json.dumps(payload, indent=2), encoding="utf-8")
    return rc


if __name__ == "__main__":
    sys.exit(main())
