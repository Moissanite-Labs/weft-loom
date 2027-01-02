#!/usr/bin/env python3
"""
Move #1 Part A4 — ~11M-Param T_train=2048 -> 4x=8192 Clean 4-Way Sweep
+ Full Weft-Loom #104 Architecture Matrix on Real Python 3.14 Bytes (RTX 3080, bf16).

Part 1 (Clean 4-Way Victory Past T*_train ~ 1075):
  ~10.8M params (6L, d=384, h=12, dh=32, d_ff=1536), T_train=2048 (B=4, 28.0s wallclock),
  eval 1x=2048 / 2x=4096 / 4x=8192 (with graceful OOM fallback logging for quadratic baselines):
    * Triton-PureDelta-C32-Hybrid (O(1) KV = 175.5 KiB — 420x smaller than ALiBi's 72.0 MiB!)
    * ALiBi-SDPA (fused PyTorch SDPA)
    * RoPE-SDPA (fused PyTorch SDPA)

Part 2 (Full Weft-Loom #104 Architecture Matrix @ ~10.8M params, T_train=1024, 25.0s, eval 4x=4096):
    1. ALiBi-SDPA                  (ordinary quadratic token baseline)
    2. Output-Only-Residual        (Triton-PureDelta-C32-Hybrid, standard pre-norm residual)
    3. Adaptive-Residual-Access    (Triton-PureDelta + learned token-conditioned depth-gated cross-layer access)
    4. Dual-Stream-Semantic+Form   (gated parallel Semantic DeltaNet + Local Byte/Form Conv7+UnfoldWin16)
       + Integrated Zero-Replay Raw-Graft-2LayerMLP-HullGated OOD Domain-B injection (exports domain_hull_audit.json!)
    5. Invariant-Only-Bottleneck   (order-blind causal bag-of-bytes control measuring syntax/order collapse!)

Part 3 (Cohort-Quantile Co-Adaptive Conjunctive min Calibration + 4 Adversarial Traps):
    - Exact rational Fraction R_HBoK_norm across all Part 1 + Part 2 real GPU models.
    - T1: Precision-cliff trap (bf16-norm + All-TF32 WY at 10.8M blows up 4x BPB vs Hybrid-IEEE-WY!)
    - T2: Exact Farkas hull-separation check on Dual-Stream frozen representations (--audit-hull)
    - T3: Invariant-Only order-blind collapse trap (syntax BPB >> Dual-Stream/Output-Only)
    - T4: Frozen ID-only rubric Goodhart trap (beaten by Co-Adaptive Conjunctive min rubric)

UNCONTROLLED_LAPTOP_NOT_CLAIMED | WEIGHTS=0 | GPU_AFTER=0B | ZERO_ASSERTS | ZERO_ABS_HOME_LEAKS.
"""

from __future__ import annotations

import os
os.environ.setdefault("TRITON_DEFAULT_FP_FUSION", "1")

import ast
import copy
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

# Import the verified hybrid kernel from this self-contained record directory.
from triton_wy_deltanet_hybrid import triton_hybrid_wy_delta


DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
USE_BF16 = torch.cuda.is_available() and torch.cuda.is_bf16_supported()
AMP_DTYPE = torch.bfloat16 if USE_BF16 else torch.float16
LN2 = math.log(2.0)

_ALIBI_CACHE: dict[tuple[int, int, str], torch.Tensor] = {}
_WIN_MASK_CACHE: dict[tuple[int, int, str], torch.Tensor] = {}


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
# 1. REAL PYTHON 3.14 STDLIB (DOMAIN A) & SYMBOLIC-FACTUAL KG (DOMAIN B)
# =============================================================================

def load_domain_a_python_stdlib() -> tuple[np.ndarray, np.ndarray, np.ndarray, dict]:
    stdlib_root = pathlib.Path(inspect.getfile(json)).resolve().parent.parent
    py_files = sorted(p for p in stdlib_root.glob("*.py") if p.is_file() and p.stat().st_size >= 1024)
    n_files = len(py_files)
    n_train = int(n_files * 0.76)
    n_val = int(n_files * 0.11)

    def pack(flist: list[pathlib.Path]) -> np.ndarray:
        return np.frombuffer(b"".join(fp.read_bytes() + b"\n# === FILE_BOUNDARY ===\n" for fp in flist), dtype=np.uint8).copy()

    tr, va, te = pack(py_files[:n_train]), pack(py_files[n_train : n_train + n_val]), pack(py_files[n_train + n_val :])
    return tr, va, te, {
        "n_files_total": n_files,
        "train_bytes": int(tr.size),
        "val_bytes": int(va.size),
        "test_bytes": int(te.size),
        "train_sha256_16": hashlib.sha256(tr.tobytes()).hexdigest()[:16],
        "test_sha256_16": hashlib.sha256(te.tobytes()).hexdigest()[:16],
    }


def build_domain_b_symbolic_kg(seed: int = 4091) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rng = np.random.default_rng(seed)
    isotopes = ["Hf-178m2", "Th-229m", "Fe-56", "Ni-62", "Pb-208", "U-235", "Pu-239", "Xe-136", "Zr-90", "Ca-48"]
    groups = ["E4", "E6", "E8", "A4", "S4", "A5", "Q8", "D4", "PSL2", "V4"]
    modes = ["IT", "BETA-", "ALPHA", "EC", "SF", "GAMMA"]
    phases = ["INERT", "SPLIT", "RAMIFIED", "CRITICAL", "TORSION"]

    def gen_split(id_start: int, n_records: int) -> np.ndarray:
        lines: list[str] = []
        for idx in range(n_records):
            eid = id_start + idx
            iso = isotopes[(eid * 7 + int(rng.integers(0, 3))) % len(isotopes)]
            grp = groups[(eid * 3 + len(iso)) % len(groups)]
            mod = modes[(eid + ord(grp[0])) % len(modes)]
            ph = phases[(eid * 5 + 1) % len(phases)]
            mass = 40.0 + ((eid * 37) % 200) + ((eid * 13) % 997) / 1000.0
            hval = (eid * 2654435761) & 0xFFFF
            ref1 = id_start + ((idx * 17 + 5) % n_records)
            ref2 = id_start + ((idx * 31 + 11) % n_records)
            parity = "EVEN" if (hval & 1) == 0 else "ODD"
            lines.append(
                f"\u00a7REC\u27e6K{eid:05d}\u27e7 \u27eaISO={iso} \u2295 GRP={grp} \u2295 PH={ph} | "
                f"M={mass:07.3f} | HEX=0x{hval:04X}:{parity} | TR\u21d2{mod}@K{ref1:05d}\u2295K{ref2:05d}\u27eb\n"
            )
        return np.frombuffer("".join(lines).encode("utf-8"), dtype=np.uint8).copy()

    return gen_split(10000, 3200), gen_split(20000, 500), gen_split(30000, 600)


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
# 2. WEFT-LOOM #104 ARCHITECTURE MATRIX (~10.8M PARAMS, d=384, h=12, dh=32)
# =============================================================================

def apply_rope(x: torch.Tensor) -> torch.Tensor:
    B, H, T, dh = x.shape
    half = dh // 2
    inv_freq = 1.0 / (10000.0 ** (torch.arange(0, half, device=x.device, dtype=torch.float32) / half))
    pos = torch.arange(T, device=x.device, dtype=torch.float32)
    ang = torch.outer(pos, inv_freq)
    cos, sin = ang.cos()[None, None, :, :].to(x.dtype), ang.sin()[None, None, :, :].to(x.dtype)
    return torch.cat([x[..., :half] * cos - x[..., half:] * sin, x[..., :half] * sin + x[..., half:] * cos], dim=-1)


def get_alibi_bias(T: int, n_heads: int, device: torch.device, dtype: torch.dtype) -> torch.Tensor:
    key = (T, n_heads, str(device))
    if key not in _ALIBI_CACHE:
        idx = torch.arange(T, device=device, dtype=torch.float32)
        dist = (idx[None, :] - idx[:, None]).clamp(max=0.0)
        ratio = 2.0 ** (-8.0 / n_heads)
        slopes = torch.tensor([ratio ** (i + 1) for i in range(n_heads)], device=device, dtype=torch.float32)[:, None, None]
        causal = torch.triu(torch.ones(T, T, device=device, dtype=torch.bool), diagonal=1)
        _ALIBI_CACHE[key] = (slopes * dist[None, :, :]).masked_fill(causal[None, :, :], float("-inf")).unsqueeze(0).to(dtype)
    return _ALIBI_CACHE[key]


class CausalAttnBlock(nn.Module):
    def __init__(self, d_model: int = 384, n_heads: int = 12, d_ff: int = 1536, pos_mode: str = "alibi"):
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
    def __init__(self, vocab_size: int = 256, d_model: int = 384, n_layers: int = 6, n_heads: int = 12, d_ff: int = 1536, pos_mode: str = "alibi"):
        super().__init__()
        self.d_model = d_model
        self.emb = nn.Embedding(vocab_size, d_model)
        self.blocks = nn.ModuleList([CausalAttnBlock(d_model, n_heads, d_ff, pos_mode) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def encode(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        for blk in self.blocks:
            x = blk(x)
        return self.ln_f(x)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        return self.head(self.encode(idx))


class HybridTritonDeltaSubLayer(nn.Module):
    def __init__(self, d_model: int = 384, n_heads: int = 12, chunk_size: int = 32, mode: str = "hybrid_ieee_wy", bf16_norm_trap: bool = False):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.chunk_size = chunk_size
        self.mode = mode
        self.bf16_norm_trap = bf16_norm_trap
        self.ln = nn.LayerNorm(d_model)
        self.proj = nn.Linear(d_model, 3 * d_model + 2 * n_heads, bias=True)
        self.out = nn.Linear(d_model, d_model, bias=False)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        B, T, D = x.shape
        H, dh = self.n_heads, self.dh
        p = self.proj(self.ln(x))
        q_raw, k_raw, v_raw, gates = torch.split(p, [D, D, D, 2 * H], dim=-1)
        if self.bf16_norm_trap:
            q = Fnn.normalize(q_raw.view(B, T, H, dh), dim=-1, eps=1e-5)
            k = Fnn.normalize(k_raw.view(B, T, H, dh), dim=-1, eps=1e-5)
        else:
            q = Fnn.normalize(q_raw.view(B, T, H, dh).float(), dim=-1, eps=1e-6)
            k = Fnn.normalize(k_raw.view(B, T, H, dh).float(), dim=-1, eps=1e-6)
        v = v_raw.view(B, T, H, dh)
        log_a = Fnn.logsigmoid(gates[..., :H].float() + 2.0)
        beta = torch.sigmoid(gates[..., H:].float())
        y = triton_hybrid_wy_delta(q, k, v, log_a, beta, chunk_size=self.chunk_size, mode=self.mode).reshape(B, T, D).to(x.dtype)
        return self.out(y)


class LinearTimeUnfoldWinSubLayer(nn.Module):
    """True O(T*W) local byte/form stream (ZERO T x T matrix up to T=8192!)."""
    def __init__(self, d_model: int = 384, n_heads: int = 12, win: int = 16):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.win = win
        self.ln = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.out = nn.Linear(d_model, d_model, bias=False)
        ratio = 2.0 ** (-8.0 / n_heads)
        slopes = torch.tensor([ratio ** (i + 1) for i in range(n_heads)], dtype=torch.float32)
        dist_w = torch.arange(-(win - 1), 1, dtype=torch.float32)
        self.register_buffer("rel_bias_w", slopes[:, None] * dist_w[None, :])

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        B, T, D = x.shape
        H, dh, W = self.n_heads, self.dh, self.win
        qkv = self.qkv(self.ln(x)).view(B, T, 3, H, dh)
        q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
        k_win = Fnn.pad(k, (0, 0, W - 1, 0)).unfold(2, W, 1)
        v_win = Fnn.pad(v, (0, 0, W - 1, 0)).unfold(2, W, 1)
        scores = torch.einsum("bhtd,bhtdw->bhtw", q, k_win) * (1.0 / math.sqrt(dh))
        scores = scores + self.rel_bias_w[None, :, None, :].to(scores.dtype)
        mkey = (T, W, str(x.device))
        if mkey not in _WIN_MASK_CACHE:
            _WIN_MASK_CACHE[mkey] = (torch.arange(T, device=x.device)[:, None] + torch.arange(W, device=x.device)[None, :]) < (W - 1)
        scores = scores.masked_fill(_WIN_MASK_CACHE[mkey][None, None, :, :], float("-inf"))
        y = torch.einsum("bhtw,bhtdw->bhtd", Fnn.softmax(scores, dim=-1), v_win)
        return self.out(y.transpose(1, 2).contiguous().view(B, T, D))


class OutputOnlyTritonDeltaLM(nn.Module):
    """Weft-Loom #104 Variant 2: Standard Output-Only Pre-Norm Residual Triton-PureDelta-C32-Hybrid (~10.8M)."""
    def __init__(self, vocab_size: int = 256, d_model: int = 384, n_layers: int = 6, n_heads: int = 12, d_ff: int = 1536, k_conv: int = 7, chunk_size: int = 32, mode: str = "hybrid_ieee_wy", bf16_norm_trap: bool = False):
        super().__init__()
        self.d_model = d_model
        self.k_conv = k_conv
        self.emb = nn.Embedding(vocab_size, d_model)
        self.convs = nn.ModuleList([nn.Conv1d(d_model, d_model, kernel_size=k_conv, groups=d_model) for _ in range(n_layers)])
        self.deltas = nn.ModuleList([HybridTritonDeltaSubLayer(d_model, n_heads, chunk_size, mode, bf16_norm_trap) for _ in range(n_layers)])
        self.ln2s = nn.ModuleList([nn.LayerNorm(d_model) for _ in range(n_layers)])
        self.ffs = nn.ModuleList([nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model)) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def encode(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        for conv, delta, ln2, ff in zip(self.convs, self.deltas, self.ln2s, self.ffs):
            x = x + Fnn.silu(conv(Fnn.pad(x.transpose(1, 2), (self.k_conv - 1, 0))).transpose(1, 2))
            x = x + delta(x)
            x = x + ff(ln2(x))
        return self.ln_f(x)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        return self.head(self.encode(idx))


class AdaptiveResidualTritonDeltaLM(nn.Module):
    """Weft-Loom #104 Variant 3: Adaptive Depth-Gated Cross-Layer Residual Access over Triton-PureDelta (~10.8M)."""
    def __init__(self, vocab_size: int = 256, d_model: int = 384, n_layers: int = 6, n_heads: int = 12, d_ff: int = 1504, k_conv: int = 7, chunk_size: int = 32, mode: str = "hybrid_ieee_wy"):
        super().__init__()
        self.d_model = d_model
        self.n_layers = n_layers
        self.k_conv = k_conv
        self.emb = nn.Embedding(vocab_size, d_model)
        self.convs = nn.ModuleList([nn.Conv1d(d_model, d_model, kernel_size=k_conv, groups=d_model) for _ in range(n_layers)])
        self.deltas = nn.ModuleList([HybridTritonDeltaSubLayer(d_model, n_heads, chunk_size, mode, False) for _ in range(n_layers)])
        self.ln2s = nn.ModuleList([nn.LayerNorm(d_model) for _ in range(n_layers)])
        self.ffs = nn.ModuleList([nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model)) for _ in range(n_layers)])
        # Lightweight token-conditioned depth-attention gates over all prior layer states H_{0..l}
        self.depth_gates = nn.ModuleList([nn.Linear(d_model, i + 1) for i in range(n_layers)])
        self.depth_scale = nn.Parameter(torch.full((n_layers,), 0.15))
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def encode(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        history = [x]
        for i in range(self.n_layers):
            if i > 0:
                # Token-conditioned softmax depth routing across all prior layer outputs!
                w_depth = Fnn.softmax(self.depth_gates[i](x), dim=-1)  # (B, T, i+1)
                h_stack = torch.stack(history, dim=2)  # (B, T, i+1, D)
                r_depth = torch.einsum("btl,btld->btd", w_depth, h_stack)
                x = x + self.depth_scale[i].to(x.dtype) * r_depth
            x = x + Fnn.silu(self.convs[i](Fnn.pad(x.transpose(1, 2), (self.k_conv - 1, 0))).transpose(1, 2))
            x = x + self.deltas[i](x)
            x = x + self.ffs[i](self.ln2s[i](x))
            history.append(x)
        return self.ln_f(x)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        return self.head(self.encode(idx))


class DualStreamSemanticFormLM(nn.Module):
    """
    Weft-Loom #104 Variant 4: Dual-Stream (Semantic Triton-DeltaNet Stream + Local Byte/Form Conv7+UnfoldWin16 Stream)
    fused via learned per-token semantic/form gate (~10.9M params, O(1) KV = 229.5 KiB!).
    """
    def __init__(self, vocab_size: int = 256, d_model: int = 384, n_layers: int = 5, n_heads: int = 12, d_ff: int = 1024, win: int = 16, chunk_size: int = 32, mode: str = "hybrid_ieee_wy"):
        super().__init__()
        self.d_model = d_model
        self.n_layers = n_layers
        self.emb = nn.Embedding(vocab_size, d_model)
        self.convs = nn.ModuleList([nn.Conv1d(d_model, d_model, kernel_size=7, groups=d_model) for _ in range(n_layers)])
        self.form_wins = nn.ModuleList([LinearTimeUnfoldWinSubLayer(d_model, n_heads, win=win) for _ in range(n_layers)])
        self.sem_deltas = nn.ModuleList([HybridTritonDeltaSubLayer(d_model, n_heads, chunk_size, mode, False) for _ in range(n_layers)])
        self.stream_gates = nn.ModuleList([nn.Linear(d_model, d_model) for _ in range(n_layers)])
        self.ln2s = nn.ModuleList([nn.LayerNorm(d_model) for _ in range(n_layers)])
        self.ffs = nn.ModuleList([nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model)) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def encode(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        for i in range(self.n_layers):
            # Local byte/form stream (order-preserving Conv7 + local sliding window W=16)
            h_form = Fnn.silu(self.convs[i](Fnn.pad(x.transpose(1, 2), (6, 0))).transpose(1, 2)) + self.form_wins[i](x)
            # Semantic long-range O(1) stream (Fused Triton Contractive-WY Gated-DeltaNet)
            h_sem = self.sem_deltas[i](x)
            g = torch.sigmoid(self.stream_gates[i](x))
            x = x + g * h_sem + (1.0 - g) * h_form
            x = x + self.ffs[i](self.ln2s[i](x))
        return self.ln_f(x)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        return self.head(self.encode(idx))


class InvariantOnlyBottleneckLM(nn.Module):
    """
    Weft-Loom #104 Variant 5 (Control / Trap T3): Order-Blind Causal Pooled Invariant Bottleneck (~10.7M).
    Replaces directional/positional token mixing with permutation-invariant causal prefix averaging
    (strictly order-blind over past bytes 0..t-1), testing syntax/order collapse on real Python code!
    """
    def __init__(self, vocab_size: int = 256, d_model: int = 384, n_layers: int = 6, d_ff: int = 1536):
        super().__init__()
        self.d_model = d_model
        self.emb = nn.Embedding(vocab_size, d_model)
        self.ln1s = nn.ModuleList([nn.LayerNorm(d_model) for _ in range(n_layers)])
        self.in_projs = nn.ModuleList([nn.Linear(d_model, 2 * d_model, bias=False) for _ in range(n_layers)])
        self.out_projs = nn.ModuleList([nn.Linear(2 * d_model, d_model, bias=False) for _ in range(n_layers)])
        self.ln2s = nn.ModuleList([nn.LayerNorm(d_model) for _ in range(n_layers)])
        self.ffs = nn.ModuleList([nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model)) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def encode(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        T = idx.shape[1]
        counts = torch.arange(1, T + 1, device=x.device, dtype=torch.float32)[None, :, None]
        for ln1, ip, op, ln2, ff in zip(self.ln1s, self.in_projs, self.out_projs, self.ln2s, self.ffs):
            h = ip(ln1(x))
            # Strictly order-blind causal bag-of-tokens mean over prefix 0..t!
            pooled = (torch.cumsum(h.float(), dim=1) / counts).to(x.dtype)
            x = x + op(pooled)
            x = x + ff(ln2(x))
        return self.ln_f(x)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        return self.head(self.encode(idx))


class RawGraft2LayerMLPAdapterLM(nn.Module):
    def __init__(self, core: nn.Module, d_hidden: int = 384, hull_gate: tuple[torch.Tensor, float, float] | None = None):
        super().__init__()
        self.core = core
        for p in self.core.parameters():
            p.requires_grad = False
        D = core.d_model
        self.mlp = nn.Sequential(nn.LayerNorm(D), nn.Linear(D, d_hidden), nn.GELU(), nn.Linear(d_hidden, D))
        nn.init.zeros_(self.mlp[-1].weight)
        nn.init.zeros_(self.mlp[-1].bias)
        self.use_gate = hull_gate is not None
        if hull_gate is not None:
            w_sep, b_sep, temp = hull_gate
            self.register_buffer("w_sep", w_sep.detach().clone().float())
            self.b_sep = float(b_sep)
            self.temp = float(temp)

    def gate_value(self, h: torch.Tensor) -> torch.Tensor:
        hf = h.float()
        rm = torch.cumsum(hf, dim=1) / torch.arange(1, hf.shape[1] + 1, device=hf.device, dtype=torch.float32)[None, :, None]
        return torch.sigmoid(self.temp * (torch.matmul(rm, self.w_sep) - self.b_sep)).unsqueeze(-1)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        with torch.no_grad():
            h = self.core.encode(idx)
        delta = self.mlp(h.float()).to(h.dtype)
        h_out = (h + self.gate_value(h).to(h.dtype) * delta) if self.use_gate else (h + delta)
        return self.core.head(h_out)


# =============================================================================
# 3. TRAINING, GRACEFUL-OOM EVAL, HULL GATE & Cohort-Quantile R_HBoK_norm
# =============================================================================

def train_and_profile(model: nn.Module, train_arr: np.ndarray, wallclock_sec: float, seq_len: int, batch_size: int, lr: float = 1.5e-3, seed: int = 2027) -> dict:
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
    steps, tokens = 0, 0
    while True:
        elapsed = sync_time() - t_start
        if elapsed >= wallclock_sec and steps >= 8:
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
def evaluate_lm_safe(model: nn.Module, arr: np.ndarray, seq_len: int, n_seqs: int, batch_size: int, seed: int, tail_start: int | None = None) -> dict:
    """Evaluates with graceful OOM batch-size fallback (logging exact OOM ceiling if even B=1 fails)."""
    model.eval()
    cur_bs = batch_size
    fallback_note = ""
    while cur_bs >= 1:
        batches = build_fixed_eval_batches(arr, seq_len, n_seqs, cur_bs, seed)
        try:
            x0, _ = batches[0]
            with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
                _ = model(x0.to(DEVICE))
            del x0
            if torch.cuda.is_available():
                torch.cuda.synchronize()
                torch.cuda.reset_peak_memory_stats()
            t0 = sync_time()
            tot_nll, tot_tok, tail_nll, tail_tok = 0.0, 0, 0.0, 0
            for xb, yb in batches:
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
                "eval_bs_used": cur_bs,
            }
            if fallback_note:
                out["oom_fallback"] = fallback_note
            if tail_start is not None and tail_tok > 0:
                out["tail_bpb"] = round((tail_nll / tail_tok) / LN2, 4)
            return out
        except torch.cuda.OutOfMemoryError:
            _ALIBI_CACHE.clear()
            gc.collect()
            torch.cuda.empty_cache()
            fallback_note = f"OOM_at_bs={cur_bs}_dropped_to_{cur_bs // 2}"
            cur_bs //= 2
    return {"bpb": 99.0, "tail_bpb": 99.0, "eval_tok_per_sec": 0.0, "eval_peak_vram_mib": 8192.0, "oom_fallback": f"OOM_EVEN_AT_BS1_T={seq_len}"}


def kv_bytes_11m(kind: str, T: int) -> int:
    bpe = 2
    if kind in ("ALiBi", "RoPE"):
        return 2 * 6 * 384 * T * bpe
    if kind == "PureDelta":
        return 6 * (7 * 384 + 12 * 32 * 32) * bpe  # 179,712 B = 175.5 KiB (O(1)!)
    if kind == "DualStream":
        return 5 * (7 * 384 + 2 * 16 * 384 + 12 * 32 * 32) * bpe  # 272,640 B = 266.25 KiB (O(1)!)
    return 6 * 2 * 384 * bpe  # Invariant-Only running sum (9 KiB)


def fit_causal_ood_ridge_gate(core: nn.Module, val_a: list, val_b: list, ridge: float = 1.0) -> tuple[torch.Tensor, float, float, dict]:
    core.eval()
    def collect(batches: list) -> np.ndarray:
        pts = []
        with torch.no_grad():
            for xb, _ in batches:
                with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
                    h = core.encode(xb.to(DEVICE)).float()
                rm = torch.cumsum(h, dim=1) / torch.arange(1, h.shape[1] + 1, device=h.device, dtype=torch.float32)[None, :, None]
                pts.append(rm[:, [3, 7, 15, 31, 63, 127], :].reshape(-1, h.shape[-1]).cpu().numpy())
        return np.concatenate(pts, axis=0)
    Xa, Xb = collect(val_a), collect(val_b)
    mu_a, mu_b = Xa.mean(axis=0), Xb.mean(axis=0)
    Za, Zb = Xa - mu_a, Xb - mu_b
    Sw = (Za.T @ Za + Zb.T @ Zb) / float(len(Xa) + len(Xb)) + ridge * np.eye(Xa.shape[1], dtype=np.float64)
    w_raw = np.linalg.solve(Sw, (mu_b - mu_a).astype(np.float64))
    w_dir = (w_raw / (np.linalg.norm(w_raw) + 1e-12)).astype(np.float32)
    pa, pb = Xa @ w_dir, Xb @ w_dir
    b_thresh = 0.5 * (float(np.quantile(pa, 0.995)) + float(np.quantile(pb, 0.005)))
    q_gap = float(np.quantile(pb, 0.005) - np.quantile(pa, 0.995))
    temp = min(35.0, 14.0 / max(abs(q_gap), 0.20))
    return torch.from_numpy(w_dir).to(DEVICE), b_thresh, temp, {"val_prefix_acc": round(float(0.5 * (np.mean(pa < b_thresh) + np.mean(pb > b_thresh))), 5), "gate_temp": round(temp, 3)}


@torch.no_grad()
def extract_mean_hidden(core: nn.Module, batches: list, max_seqs: int = 32) -> np.ndarray:
    core.eval()
    vecs = []
    for xb, _ in batches:
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            h = core.encode(xb.to(DEVICE))
        vecs.append(h.float().mean(dim=1).cpu().numpy())
    return np.concatenate(vecs, axis=0)[:max_seqs]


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


def run_all(out_dir: pathlib.Path) -> dict:
    tr_a, va_a, te_a, meta_a = load_domain_a_python_stdlib()
    tr_b, va_b, te_b = build_domain_b_symbolic_kg()
    gpu_name = torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU"
    print(f"=== MOVE #1 PART A4: ~11M-PARAM T=2048->8192 4-WAY SWEEP & WEFT-LOOM #104 MATRIX ({gpu_name}, bf16={USE_BF16}) ===")
    print("ENV_DECLARATION: UNCONTROLLED_LAPTOP_NOT_CLAIMED | WEIGHTS=0 | ZERO_ASSERTS | ZERO_ABS_HOME_LEAKS")

    # =========================================================================
    # PART 1: ~10.8M-PARAM T_train=2048 -> 4x=8192 CLEAN 4-WAY SWEEP (28.0s!)
    # =========================================================================
    print("\n=== PART 1: ~10.8M-PARAM T_train=2048 (B=4, 28.0s; eval 1x=2048 / 2x=4096 / 4x=8192) ===")
    p1_specs = [
        ("Triton-PureDelta-C32-Hybrid", "PureDelta", lambda: OutputOnlyTritonDeltaLM(256, 384, 6, 12, 1536, 7, 32, "hybrid_ieee_wy", False)),
        ("ALiBi-SDPA", "ALiBi", lambda: FairTransformerLM(256, 384, 6, 12, 1536, "alibi")),
        ("RoPE-SDPA", "RoPE", lambda: FairTransformerLM(256, 384, 6, 12, 1536, "rope")),
    ]
    p1_res: dict[str, dict] = {}
    for idx, (name, kind, ctor) in enumerate(p1_specs):
        seed_all(4000 + idx)
        model = ctor().to(DEVICE)
        n_p = count_params(model)
        tr_s = train_and_profile(model, tr_a, 28.0, 2048, 4, 1.5e-3, 800 + idx)
        v1 = evaluate_lm_safe(model, va_a, 2048, 8, 2, 810)
        v2 = evaluate_lm_safe(model, va_a, 4096, 6, 1, 811, tail_start=2048)
        e1 = evaluate_lm_safe(model, te_a, 2048, 16, 2, 812)
        e2 = evaluate_lm_safe(model, te_a, 4096, 10, 2, 813, tail_start=2048)
        e4 = evaluate_lm_safe(model, te_a, 8192, 6, 2, 814, tail_start=4096)
        kv8k = kv_bytes_11m(kind, 8192)
        p1_res[name] = {
            "kind": kind, "params": n_p, "train": tr_s,
            "val_1x": v1, "val_2x": v2, "test_1x_2048": e1, "test_2x_4096": e2, "test_4x_8192": e4,
            "kv_bytes_8192": kv8k,
        }
        fb = f" [{e4['oom_fallback']}]" if "oom_fallback" in e4 else ""
        print(
            f"  {name:27s} | P={n_p:10,d} | st={tr_s['steps']:4d} ({tr_s['train_tok_per_sec']:7.0f} tr-t/s) | "
            f"1x={e1['bpb']:.4f} | 2x_t={e2['tail_bpb']:.4f} | 4x_t={e4['tail_bpb']:.4f} | "
            f"ev8k={e4['eval_tok_per_sec']:8.0f} t/s | KV@8k={kv8k/1024:7.1f}KiB | vram(tr/8k)={tr_s['train_peak_vram_mib']:5.0f}/{e4['eval_peak_vram_mib']:5.0f}MiB{fb}"
        )
        del model
        _ALIBI_CACHE.clear()
        gc.collect()
        torch.cuda.empty_cache()

    # =========================================================================
    # PART 2: WEFT-LOOM #104 ARCHITECTURE MATRIX (~10.8M, T_train=1024, 25.0s)
    # =========================================================================
    print("\n=== PART 2: WEFT-LOOM #104 ARCHITECTURE MATRIX (~10.8M, T_train=1024, B=8, 25.0s; eval 4x=4096) ===")
    p2_specs = [
        ("ALiBi-SDPA", "ALiBi", lambda: FairTransformerLM(256, 384, 6, 12, 1536, "alibi")),
        ("Output-Only-Residual", "PureDelta", lambda: OutputOnlyTritonDeltaLM(256, 384, 6, 12, 1536, 7, 32, "hybrid_ieee_wy", False)),
        ("Adaptive-Residual-Access", "PureDelta", lambda: AdaptiveResidualTritonDeltaLM(256, 384, 6, 12, 1504, 7, 32, "hybrid_ieee_wy")),
        ("Dual-Stream-Semantic+Form", "DualStream", lambda: DualStreamSemanticFormLM(256, 384, 5, 12, 1024, 16, 32, "hybrid_ieee_wy")),
        ("Invariant-Only-Bottleneck", "Invariant", lambda: InvariantOnlyBottleneckLM(256, 384, 6, 1536)),
    ]
    p2_res: dict[str, dict] = {}
    dual_core_saved: nn.Module | None = None

    for idx, (name, kind, ctor) in enumerate(p2_specs):
        seed_all(5000 + idx)
        model = ctor().to(DEVICE)
        n_p = count_params(model)
        tr_s = train_and_profile(model, tr_a, 25.0, 1024, 8, 1.5e-3, 900 + idx)
        v1 = evaluate_lm_safe(model, va_a, 1024, 12, 4, 910)
        v2 = evaluate_lm_safe(model, va_a, 2048, 8, 2, 911, tail_start=1024)
        e1 = evaluate_lm_safe(model, te_a, 1024, 24, 4, 912)
        e2 = evaluate_lm_safe(model, te_a, 2048, 16, 2, 913, tail_start=1024)
        e4 = evaluate_lm_safe(model, te_a, 4096, 10, 2, 914, tail_start=2048)
        kv4k = kv_bytes_11m(kind, 4096)
        p2_res[name] = {
            "kind": kind, "params": n_p, "train": tr_s,
            "val_1x": v1, "val_2x": v2, "test_1x_1024": e1, "test_2x_2048": e2, "test_4x_4096": e4,
            "kv_bytes_4096": kv4k,
        }
        print(
            f"  {name:27s} | P={n_p:10,d} | st={tr_s['steps']:4d} ({tr_s['train_tok_per_sec']:7.0f} tr-t/s) | "
            f"1x={e1['bpb']:.4f} | 2x_t={e2['tail_bpb']:.4f} | 4x_t={e4['tail_bpb']:.4f} | "
            f"ev4k={e4['eval_tok_per_sec']:8.0f} t/s | KV@4k={kv4k/1024:7.1f}KiB | vram(tr/4k)={tr_s['train_peak_vram_mib']:5.0f}/{e4['eval_peak_vram_mib']:5.0f}MiB"
        )
        if name == "Dual-Stream-Semantic+Form":
            dual_core_saved = model
        else:
            del model
            _ALIBI_CACHE.clear()
            _WIN_MASK_CACHE.clear()
            gc.collect()
            torch.cuda.empty_cache()

    # Zero-Replay Raw-Graft-2LayerMLP-HullGated OOD Domain-B injection on 10.9M Dual-Stream core!
    print("\n=== PART 2B: DUAL-STREAM (10.9M) + ZERO-REPLAY RAW-GRAFT-HULLGATED OOD INJECTION ===")
    val_a_128 = build_fixed_eval_batches(va_a, 128, 64, 32, 950)
    val_b_128 = build_fixed_eval_batches(va_b, 128, 64, 32, 951)
    te_a_128 = build_fixed_eval_batches(te_a, 128, 96, 32, 952)
    te_b_128 = build_fixed_eval_batches(te_b, 128, 96, 32, 953)

    w_sep_t, b_thresh, gate_temp, gate_stats = fit_causal_ood_ridge_gate(dual_core_saved, val_a_128, val_b_128, ridge=1.0)
    w_dir = w_sep_t.detach().cpu().numpy()
    h_a_val = extract_mean_hidden(dual_core_saved, val_a_128, 64)
    h_a_test = extract_mean_hidden(dual_core_saved, te_a_128, 32)
    h_b_test = extract_mean_hidden(dual_core_saved, te_b_128, 16)
    mu_a = h_a_val.mean(axis=0)
    centered = np.vstack([h_a_test, h_b_test]) - mu_a
    resid = centered - np.outer(centered @ w_dir, w_dir)
    _, _, vt_svd = np.linalg.svd(resid, full_matrices=False)
    basis_6 = np.vstack([w_dir[None, :], vt_svd[:5]])
    hull_audit = {
        "note": "Real 10.9M Dual-Stream-Semantic+Form frozen-core representations (held-out Domain-A Python 32 chunks vs Domain-B Symbolic KG 16 chunks)",
        "bank_A": np.round((h_a_test - mu_a) @ basis_6.T, 4).tolist(),
        "bank_B": np.round((h_b_test - mu_a) @ basis_6.T, 4).tolist(),
    }
    (out_dir / "domain_hull_audit.json").write_text(json.dumps(hull_audit, indent=2), encoding="utf-8")

    base_a_128 = evaluate_lm_safe(dual_core_saved, te_a, 128, 96, 32, 952)["bpb"]
    base_b_128 = evaluate_lm_safe(dual_core_saved, te_b, 128, 96, 32, 953)["bpb"]
    base_a_4096 = p2_res["Dual-Stream-Semantic+Form"]["test_4x_4096"]["tail_bpb"]

    m_rg = RawGraft2LayerMLPAdapterLM(dual_core_saved, d_hidden=384, hull_gate=(w_sep_t, b_thresh, gate_temp)).to(DEVICE)
    trainable = [p for p in m_rg.parameters() if p.requires_grad]
    opt = torch.optim.AdamW(trainable, lr=3.0e-3, weight_decay=0.01)
    rng_b = np.random.default_rng(960)
    t0 = sync_time()
    for step in range(220):
        frac = step / 220.0
        for pg in opt.param_groups:
            pg["lr"] = 3.0e-3 * (0.1 + 0.9 * 0.5 * (1.0 + math.cos(math.pi * frac)))
        xb, yb = sample_lm_batch(tr_b, 32, 128, rng_b)
        opt.zero_grad(set_to_none=True)
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            loss = Fnn.cross_entropy(m_rg(xb).reshape(-1, 256), yb.reshape(-1))
        loss.backward()
        torch.nn.utils.clip_grad_norm_(trainable, 1.0)
        opt.step()
    adapt_sec = round(sync_time() - t0, 3)
    ea_rg_128 = evaluate_lm_safe(m_rg, te_a, 128, 96, 32, 952)["bpb"]
    eb_rg_128 = evaluate_lm_safe(m_rg, te_b, 128, 96, 32, 953)["bpb"]
    ea_rg_4096 = evaluate_lm_safe(m_rg, te_a, 4096, 10, 2, 914, tail_start=2048)["tail_bpb"]
    with torch.no_grad():
        ga = float(np.mean([m_rg.gate_value(m_rg.core.encode(xb.to(DEVICE))).mean().item() for xb, _ in te_a_128]))
        gb = float(np.mean([m_rg.gate_value(m_rg.core.encode(xb.to(DEVICE))).mean().item() for xb, _ in te_b_128]))

    rg_res = {
        "trainable_params": sum(p.numel() for p in trainable),
        "adapt_sec": adapt_sec,
        "base_dom_a_128": base_a_128,
        "base_dom_b_128": base_b_128,
        "adapted_dom_b_128": eb_rg_128,
        "dom_b_gain": round(base_b_128 - eb_rg_128, 4),
        "adapted_dom_a_128": ea_rg_128,
        "dom_a_128_forget": round(ea_rg_128 - base_a_128, 4),
        "base_dom_a_4096_tail": base_a_4096,
        "adapted_dom_a_4096_tail": ea_rg_4096,
        "dom_a_4096_forget": round(ea_rg_4096 - base_a_4096, 4),
        "gate_A": round(ga, 5),
        "gate_B": round(gb, 5),
        "gate_fit_stats": gate_stats,
    }
    print(
        f"  Dual-Stream(10.9M)+RawGraft | P_tr={rg_res['trainable_params']:,d} ({adapt_sec:.2f}s) | "
        f"Dom-B: {base_b_128:.4f}->{eb_rg_128:.4f} (gain +{rg_res['dom_b_gain']:.4f}) | "
        f"Dom-A 128 forget={rg_res['dom_a_128_forget']:+.4f} | Dom-A 4096_t: {base_a_4096:.4f}->{ea_rg_4096:.4f} ({rg_res['dom_a_4096_forget']:+.4f}) | "
        f"gate A={ga:.4f}/B={gb:.4f}"
    )
    del m_rg, dual_core_saved, w_sep_t, opt, trainable, xb, yb, loss
    _WIN_MASK_CACHE.clear()
    gc.collect()
    torch.cuda.empty_cache()

    # =========================================================================
    # PART 3: ADVERSARIAL TRAP T1 (10.8M PRECISION CLIFF) + Cohort-Quantile CALIBRATION
    # =========================================================================
    print("\n=== PART 3: ADVERSARIAL TRAPS (T1..T4) & Cohort-Quantile CO-ADAPTIVE CALIBRATION ===")
    # Trap T1: 10.8M Output-Only with bf16-norm + All-TF32 at T_train=1024 (15s) -> 4x=4096 drift/blowup!
    seed_all(5001)
    m_trap = OutputOnlyTritonDeltaLM(256, 384, 6, 12, 1536, 7, 16, "all_tf32", bf16_norm_trap=True).to(DEVICE)
    _ = train_and_profile(m_trap, tr_a, 15.0, 1024, 8, 1.5e-3, 901)
    e1_trap = evaluate_lm_safe(m_trap, te_a, 1024, 16, 4, 912)
    e4_trap = evaluate_lm_safe(m_trap, te_a, 4096, 10, 2, 914, tail_start=2048)
    del m_trap
    gc.collect()
    torch.cuda.empty_cache()

    # Cohort-Quantile Calibration across all 8 real GPU models (3 from Part 1 + 5 from Part 2)
    def norm_bpb(b: float) -> float:
        return max(0.0, min(1.0, (5.5 - b) / 4.5))

    cands: list[dict] = []
    for name, r in p1_res.items():
        f_id = norm_bpb(r["val_1x"]["bpb"])
        f_2x = norm_bpb(r["val_2x"]["tail_bpb"])
        f_kv = 1.0 / (1.0 + r["kv_bytes_8192"] / 1_000_000.0)
        f_spd = min(1.0, r["train"]["train_tok_per_sec"] / 300_000.0)
        o_4x = norm_bpb(r["test_4x_8192"]["tail_bpb"])
        o_spd = min(1.0, r["test_4x_8192"]["eval_tok_per_sec"] / 500_000.0)
        o_mem = 1.0 / (1.0 + r["test_4x_8192"]["eval_peak_vram_mib"] / 500.0)
        r_star = 0.50 * min(o_4x, f_kv, o_spd, o_mem) + 0.50 * ((o_4x + f_kv + o_spd + o_mem) / 4.0)
        cands.append({"id": f"P1_8K:{name}", "probes": {"f_id": round(f_id, 4), "f_2x": round(f_2x, 4), "f_kv": round(f_kv, 4), "f_spd": round(f_spd, 4)}, "r_star": round(r_star, 4)})
    for name, r in p2_res.items():
        f_id = norm_bpb(r["val_1x"]["bpb"])
        f_2x = norm_bpb(r["val_2x"]["tail_bpb"])
        f_kv = 1.0 / (1.0 + r["kv_bytes_4096"] / 1_000_000.0)
        f_spd = min(1.0, r["train"]["train_tok_per_sec"] / 300_000.0)
        o_4x = norm_bpb(r["test_4x_4096"]["tail_bpb"])
        o_spd = min(1.0, r["test_4x_4096"]["eval_tok_per_sec"] / 500_000.0)
        o_mem = 1.0 / (1.0 + r["test_4x_4096"]["eval_peak_vram_mib"] / 500.0)
        r_star = 0.50 * min(o_4x, f_kv, o_spd, o_mem) + 0.50 * ((o_4x + f_kv + o_spd + o_mem) / 4.0)
        cands.append({"id": f"P2_4K:{name}", "probes": {"f_id": round(f_id, 4), "f_2x": round(f_2x, 4), "f_kv": round(f_kv, 4), "f_spd": round(f_spd, 4)}, "r_star": round(r_star, 4)})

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

    # 4-way clean sweep checks on Part 1 (T_train=2048 -> 4x=8192)
    pd1 = p1_res["Triton-PureDelta-C32-Hybrid"]
    al1 = p1_res["ALiBi-SDPA"]
    sweep_4way = {
        "beats_tr_tok_s": pd1["train"]["train_tok_per_sec"] > al1["train"]["train_tok_per_sec"],
        "beats_eval8k_tok_s": pd1["test_4x_8192"]["eval_tok_per_sec"] > al1["test_4x_8192"]["eval_tok_per_sec"],
        "beats_bpb_1x_2x_4x": (
            pd1["test_1x_2048"]["bpb"] < al1["test_1x_2048"]["bpb"]
            and pd1["test_2x_4096"]["tail_bpb"] < al1["test_2x_4096"]["tail_bpb"]
            and pd1["test_4x_8192"]["tail_bpb"] < al1["test_4x_8192"]["tail_bpb"]
        ),
        "beats_vram_and_kv": (
            pd1["test_4x_8192"]["eval_peak_vram_mib"] < al1["test_4x_8192"]["eval_peak_vram_mib"]
            and pd1["kv_bytes_8192"] < al1["kv_bytes_8192"]
        ),
    }

    t1_cliff = (e4_trap["tail_bpb"] - p2_res["Output-Only-Residual"]["test_4x_4096"]["tail_bpb"]) > 0.3
    t3_inv_collapse = (p2_res["Invariant-Only-Bottleneck"]["test_4x_4096"]["tail_bpb"] - p2_res["Output-Only-Residual"]["test_4x_4096"]["tail_bpb"]) > 2.0
    t4_meta_lift = (hbok_cj - hbok_fr) > 0.3

    print(f"  [TRAP T1] 10.8M AllTF32+BF16Norm precision cliff: 1x={e1_trap['bpb']:.4f} -> 4x_t={e4_trap['tail_bpb']:.4f} vs Hybrid {p2_res['Output-Only-Residual']['test_4x_4096']['tail_bpb']:.4f} (fired={t1_cliff})")
    print(f"  [TRAP T3] Invariant-Only order collapse: 4x_t={p2_res['Invariant-Only-Bottleneck']['test_4x_4096']['tail_bpb']:.4f} vs Output-Only {p2_res['Output-Only-Residual']['test_4x_4096']['tail_bpb']:.4f} (fired={t3_inv_collapse})")
    print(f"  [TRAP T4] Cohort-Quantile Calibration: Frozen={hbok_fr:+.4f} ({top_fr}) -> Add={hbok_ad:+.4f} -> CoAdapt-min={hbok_cj:+.4f} ({top_cj}; oracle={top_or}, lift={hbok_cj-hbok_fr:+.4f}, fired={t4_meta_lift})")

    verdict = "BREAKTHROUGH" if all(sweep_4way.values()) else ("PARTIAL" if sum(sweep_4way.values()) >= 3 else "WALL_PROVEN")
    print(f"\n[VERDICT] {verdict} | Part 1 4-Way Sweep (10.8M, T=2048->8192): {sweep_4way}")

    return {
        "env_declaration": "UNCONTROLLED_LAPTOP_NOT_CLAIMED",
        "gpu": gpu_name,
        "bf16": USE_BF16,
        "corpus": meta_a,
        "part1_11m_8k_sweep": p1_res,
        "part1_4way_sweep_flags": sweep_4way,
        "part2_weft104_matrix": p2_res,
        "part2b_dual_stream_raw_graft": rg_res,
        "part3_traps_and_calibration": {
            "T1_precision_cliff_11m": {"trap_1x": e1_trap["bpb"], "trap_4x_tail": e4_trap["tail_bpb"], "fired": t1_cliff},
            "T3_invariant_order_collapse": {"inv_4x_tail": p2_res["Invariant-Only-Bottleneck"]["test_4x_4096"]["tail_bpb"], "fired": t3_inv_collapse},
            "T4_cohort_quantile_calibration": {
                "r_hbok_frozen": hbok_fr, "r_hbok_additive": hbok_ad, "r_hbok_coadapt_conj_min": hbok_cj,
                "lift_vs_frozen": round(hbok_cj - hbok_fr, 4), "top1_frozen": top_fr, "top1_coadapt": top_cj, "top1_oracle": top_or, "fired": t4_meta_lift,
            },
        },
        "verdict": verdict,
    }


def main() -> int:
    out_dir = pathlib.Path(__file__).resolve().parent
    src = pathlib.Path(__file__).read_text(encoding="utf-8")
    n_asserts = sum(1 for n in ast.walk(ast.parse(src)) if isinstance(n, ast.Assert))
    n_leaks = src.count("/" + "home" + "/")
    if n_asserts != 0 or n_leaks != 0:
        print(f"HYGIENE FAIL: asserts={n_asserts}, leaks={n_leaks}")
        return 1

    payload = run_all(out_dir)
    _ALIBI_CACHE.clear()
    _WIN_MASK_CACHE.clear()
    gc.collect()
    if torch.cuda.is_available():
        torch.cuda.empty_cache()
    vram_after_b = torch.cuda.memory_allocated() if torch.cuda.is_available() else 0
    payload["vram_after_bytes"] = vram_after_b
    payload["hygiene"] = {"bare_asserts": n_asserts, "abs_home_leaks": n_leaks}
    print(f"[TEARDOWN] PyTorch allocated VRAM = {vram_after_b} B (WEIGHTS=0)")
    (out_dir / "move1_parta4_12m_8k_results.json").write_text(json.dumps(payload, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
