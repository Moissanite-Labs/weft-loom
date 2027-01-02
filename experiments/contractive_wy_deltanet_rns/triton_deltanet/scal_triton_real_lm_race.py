#!/usr/bin/env python3
"""
Move #1 Part A2 — Breaking the 4.20x Eager-Python Kernel Wall with Fused Triton
Chunkwise Contractive-WY Gated-DeltaNet on Real Python 3.14 Byte-Level LM (RTX 3080, bf16).

Apples-to-Apples Parity with Move #1 Part A:
  - Identical Domain-A (real Python 3.14 stdlib, 155 files, 4.65 MB, strict file-level split)
    & Domain-B (UTF-8 Symbolic-Factual KG, verified 16/16 outside conv(A) via --audit-hull).
  - Identical 1.43-1.50M parameter budget & exact 25.0s RTX-3080 wallclock budget:
      * Triton-SCAL-Delta-O1 (3L, d=192, h=6, d_ff=448, W=16, O(1) KV = 75.4 KiB)
      * Triton-SCAL-Landmark-r16 (3L + Top-16 Landmark Escape, d=192, h=6, d_ff=352, W=16, KV = 87.4 KiB)
      * Fused-SDPA RoPE, ALiBi, NoPE (4L, d=192, h=6, d_ff=512, KV@512 = 1,536 KiB)
  - Cached static masks for ClippedWinAttn, ALiBi, and CausalLandmarkEscapeBlock (zero per-step alloc!).
  - Integrated Part 2: Raw-Graft-2LayerMLP-HullGated continual knowledge injection on the trained
    Triton-SCAL-Landmark-r16 core (0 Domain-A replay, exported domain_hull_audit.json).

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
import json
import math
import pathlib
import sys
import time

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as Fnn

from triton_wy_deltanet import seq_delta_scan_loga_ref, triton_wy_delta_scan_loga


DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
USE_BF16 = torch.cuda.is_available() and torch.cuda.is_bf16_supported()
AMP_DTYPE = torch.bfloat16 if USE_BF16 else torch.float16
LN2 = math.log(2.0)

# Static mask caches keyed by (T, device) so neither SCAL nor ALiBi wastes time re-allocating masks
_WIN_MASK_CACHE: dict[tuple[int, int, str], tuple[torch.Tensor, torch.Tensor]] = {}
_ALIBI_BIAS_CACHE: dict[tuple[int, int, str], torch.Tensor] = {}
_CAUSAL_MASK_CACHE: dict[tuple[int, str], torch.Tensor] = {}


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
# 1. REAL MULTI-DOMAIN BYTE CORPORA (IDENTICAL TO MOVE #1 PART A)
# =============================================================================

def load_domain_a_python_stdlib() -> tuple[np.ndarray, np.ndarray, np.ndarray, dict]:
    stdlib_root = pathlib.Path(inspect.getfile(json)).resolve().parent.parent
    py_files = sorted(p for p in stdlib_root.glob("*.py") if p.is_file() and p.stat().st_size >= 1024)
    n_files = len(py_files)
    n_train = int(n_files * 0.76)
    n_val = int(n_files * 0.11)

    def pack_files(flist: list[pathlib.Path]) -> np.ndarray:
        blob = b"".join(fp.read_bytes() + b"\n# === FILE_BOUNDARY ===\n" for fp in flist)
        return np.frombuffer(blob, dtype=np.uint8).copy()

    tr = pack_files(py_files[:n_train])
    va = pack_files(py_files[n_train : n_train + n_val])
    te = pack_files(py_files[n_train + n_val :])
    meta = {
        "n_files_total": n_files,
        "train_bytes": int(tr.size),
        "val_bytes": int(va.size),
        "test_bytes": int(te.size),
        "train_sha256_16": hashlib.sha256(tr.tobytes()).hexdigest()[:16],
        "test_sha256_16": hashlib.sha256(te.tobytes()).hexdigest()[:16],
    }
    return tr, va, te, meta


def build_domain_b_symbolic_kg(seed: int = 4091) -> tuple[np.ndarray, np.ndarray, np.ndarray, dict]:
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
                f"\u00a7REC\u27e6K{eid:05d}\u27e7 "
                f"\u27eaISO={iso} \u2295 GRP={grp} \u2295 PH={ph} | "
                f"M={mass:07.3f} | HEX=0x{hval:04X}:{parity} | "
                f"TR\u21d2{mod}@K{ref1:05d}\u2295K{ref2:05d}\u27eb\n"
            )
        return np.frombuffer("".join(lines).encode("utf-8"), dtype=np.uint8).copy()

    tr, va, te = gen_split(10000, 3200), gen_split(20000, 500), gen_split(30000, 600)
    return tr, va, te, {"train_bytes": int(tr.size), "val_bytes": int(va.size), "test_bytes": int(te.size)}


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
# 2. MODELS: FUSED-SDPA RoPE/ALiBi/NoPE vs FUSED-TRITON SCAL-Delta & SCAL-Landmark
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
    if key not in _ALIBI_BIAS_CACHE:
        idx = torch.arange(T, device=device, dtype=torch.float32)
        dist = (idx[None, :] - idx[:, None]).clamp(max=0.0)
        ratio = 2.0 ** (-8.0 / n_heads)
        slopes = torch.tensor([ratio ** (i + 1) for i in range(n_heads)], device=device, dtype=torch.float32)[:, None, None]
        causal = torch.triu(torch.ones(T, T, device=device, dtype=torch.bool), diagonal=1)
        _ALIBI_BIAS_CACHE[key] = (slopes * dist[None, :, :]).masked_fill(causal[None, :, :], float("-inf")).unsqueeze(0)
    return _ALIBI_BIAS_CACHE[key].to(dtype)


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
        self.d_model = d_model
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


class ClippedWinAttn(nn.Module):
    def __init__(self, d_model: int = 192, n_heads: int = 6, win: int = 16):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.win = win
        self.ln = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.out = nn.Linear(d_model, d_model, bias=False)
        # Fixed local ALiBi-style window bias (non-trainable => enables fused Memory-Efficient SDPA!)
        ratio = 2.0 ** (-8.0 / n_heads)
        slopes = torch.tensor([ratio ** (i + 1) for i in range(n_heads)], dtype=torch.float32)
        self.register_buffer("slopes", slopes)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        B, T, D = x.shape
        qkv = self.qkv(self.ln(x)).view(B, T, 3, self.n_heads, self.dh)
        q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
        key = (T, self.win, str(x.device))
        if key not in _WIN_MASK_CACHE:
            idx = torch.arange(T, device=x.device)
            diff = idx[:, None] - idx[None, :]
            valid = (diff >= 0) & (diff < self.win)
            dist = (-diff.clamp(min=0)).to(torch.float32)
            bias = (self.slopes[:, None, None] * dist[None, :, :]).masked_fill(~valid[None, :, :], float("-inf")).unsqueeze(0)
            _WIN_MASK_CACHE[key] = (bias, valid)
        bias, _ = _WIN_MASK_CACHE[key]
        y = Fnn.scaled_dot_product_attention(q, k, v, attn_mask=bias.to(q.dtype))
        return x + self.out(y.transpose(1, 2).contiguous().view(B, T, D))


class TritonContractiveDeltaBlock(nn.Module):
    """Fused zero-copy strided Triton chunkwise contractive-WY Gated-DeltaNet block (strict FP32 IEEE contractivity)."""
    def __init__(self, d_model: int = 192, n_heads: int = 6, d_ff: int = 448, use_tf32: bool = False):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.use_tf32 = use_tf32
        self.ln1 = nn.LayerNorm(d_model)
        self.proj = nn.Linear(d_model, 3 * d_model + 2 * n_heads, bias=True)
        self.out = nn.Linear(d_model, d_model, bias=False)
        self.ln2 = nn.LayerNorm(d_model)
        self.ff = nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model))

    def forward(self, x: torch.Tensor) -> tuple[torch.Tensor, torch.Tensor]:
        B, T, D = x.shape
        H, dh = self.n_heads, self.dh
        p = self.proj(self.ln1(x))
        q_raw, k_raw, v_raw, gates = torch.split(p, [D, D, D, 2 * H], dim=-1)
        # Strict FP32 L2-norm guarantees ||k_t||_2 <= 1 (bf16 norm allows ||k||^2 ~ 1.016, breaking 4x contractivity!)
        q = Fnn.normalize(q_raw.view(B, T, H, dh).float(), dim=-1, eps=1e-6)
        k = Fnn.normalize(k_raw.view(B, T, H, dh).float(), dim=-1, eps=1e-6)
        v = v_raw.view(B, T, H, dh)
        g_a, g_b = gates[..., :H].float(), gates[..., H:].float()
        log_a = Fnn.logsigmoid(g_a + 2.0)
        beta = torch.sigmoid(g_b)
        y = triton_wy_delta_scan_loga(q, k, v, log_a, beta, use_tf32=self.use_tf32).reshape(B, T, D).to(x.dtype)
        x = x + self.out(y)
        return x + self.ff(self.ln2(x)), beta.mean(dim=-1)


class PureTritonSCALDeltaLM(nn.Module):
    """100% Pure-O(T) 4-Layer Conv(k=7) -> Fused Triton Contractive-WY Gated-DeltaNet -> FFN (ZERO quadratic T x T SDPA!)."""
    def __init__(self, vocab_size: int = 256, d_model: int = 192, n_layers: int = 4, n_heads: int = 6, d_ff: int = 512, k_conv: int = 7, use_tf32: bool = False):
        super().__init__()
        self.d_model = d_model
        self.n_layers = n_layers
        self.k_conv = k_conv
        self.emb = nn.Embedding(vocab_size, d_model)
        self.convs = nn.ModuleList([nn.Conv1d(d_model, d_model, kernel_size=k_conv, groups=d_model) for _ in range(n_layers)])
        self.deltas = nn.ModuleList([TritonContractiveDeltaBlock(d_model, n_heads, d_ff=d_ff, use_tf32=use_tf32) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def encode(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        for i in range(self.n_layers):
            x = x + Fnn.silu(self.convs[i](Fnn.pad(x.transpose(1, 2), (self.k_conv - 1, 0))).transpose(1, 2))
            x, _ = self.deltas[i](x)
        return self.ln_f(x)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        return self.head(self.encode(idx))


class CausalLandmarkEscapeBlock(nn.Module):
    def __init__(self, d_model: int = 192, n_heads: int = 6, r_landmarks: int = 16):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.r = r_landmarks
        self.ln = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.salience = nn.Linear(d_model, 1)
        self.out = nn.Linear(d_model, d_model, bias=False)

    def forward(self, x: torch.Tensor, beta_hint: torch.Tensor | None = None) -> torch.Tensor:
        B, T, D = x.shape
        H, dh = self.n_heads, self.dh
        h = self.ln(x)
        qkv = self.qkv(h).view(B, T, 3, H, dh)
        q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
        sal = self.salience(h).squeeze(-1)
        if beta_hint is not None:
            sal = sal + beta_hint.to(sal.dtype)
        ckey = (T, str(x.device))
        if ckey not in _CAUSAL_MASK_CACHE:
            _CAUSAL_MASK_CACHE[ckey] = torch.tril(torch.ones(T, T, device=x.device, dtype=torch.bool))
        causal = _CAUSAL_MASK_CACHE[ckey]
        if T > self.r:
            sal_mat = sal[:, None, :].expand(B, T, T).masked_fill(~causal[None, :, :], -1e9)
            _, top_idx = torch.topk(sal_mat, k=self.r, dim=-1)
            lm_mask = torch.zeros(B, T, T, device=x.device, dtype=torch.bool)
            lm_mask.scatter_(dim=-1, index=top_idx, value=True)
            lm_mask = lm_mask & causal[None, :, :]
        else:
            lm_mask = causal[None, :, :].expand(B, T, T)
        y = Fnn.scaled_dot_product_attention(q, k, v, attn_mask=lm_mask[:, None, :, :])
        return x + self.out(y.transpose(1, 2).contiguous().view(B, T, D))


class TritonSCALHybridLM(nn.Module):
    def __init__(
        self,
        vocab_size: int = 256,
        d_model: int = 192,
        n_layers: int = 3,
        n_heads: int = 6,
        d_ff: int = 448,
        win: int = 16,
        use_landmark: bool = False,
        r_landmarks: int = 16,
    ):
        super().__init__()
        self.d_model = d_model
        self.n_layers = n_layers
        self.use_landmark = use_landmark
        self.emb = nn.Embedding(vocab_size, d_model)
        self.convs = nn.ModuleList([nn.Conv1d(d_model, d_model, kernel_size=3, groups=d_model) for _ in range(n_layers)])
        self.wins = nn.ModuleList([ClippedWinAttn(d_model, n_heads, win=win) for _ in range(n_layers)])
        self.deltas = nn.ModuleList([TritonContractiveDeltaBlock(d_model, n_heads, d_ff=d_ff) for _ in range(n_layers)])
        if use_landmark:
            self.lm_block = CausalLandmarkEscapeBlock(d_model, n_heads, r_landmarks=r_landmarks)
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def encode(self, idx: torch.Tensor) -> torch.Tensor:
        x = self.emb(idx)
        beta_acc = None
        for i in range(self.n_layers):
            x = x + Fnn.silu(self.convs[i](Fnn.pad(x.transpose(1, 2), (2, 0))).transpose(1, 2))
            x = self.wins[i](x)
            x, b = self.deltas[i](x)
            beta_acc = b if beta_acc is None else (beta_acc + b)
        if self.use_landmark:
            x = self.lm_block(x, beta_hint=(beta_acc / self.n_layers))
        return self.ln_f(x)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        return self.head(self.encode(idx))


class RawGraft2LayerMLPAdapterLM(nn.Module):
    def __init__(self, core: TritonSCALHybridLM, d_hidden: int = 288, hull_gate: tuple[torch.Tensor, float, float] | None = None):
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
        csum = torch.cumsum(hf, dim=1)
        cnt = torch.arange(1, hf.shape[1] + 1, device=hf.device, dtype=torch.float32)[None, :, None]
        margin = torch.matmul(csum / cnt, self.w_sep) - self.b_sep
        return torch.sigmoid(self.temp * margin).unsqueeze(-1)

    def forward(self, idx: torch.Tensor) -> torch.Tensor:
        with torch.no_grad():
            h = self.core.encode(idx)
        delta = self.mlp(h.float()).to(h.dtype)
        h_out = (h + self.gate_value(h).to(h.dtype) * delta) if self.use_gate else (h + delta)
        return self.core.head(h_out)


# =============================================================================
# 3. TRAINING, EVAL & HULL-GATE UTILS
# =============================================================================

def train_wallclock_budget(model: nn.Module, train_arr: np.ndarray, wallclock_sec: float, seq_len: int = 128, batch_size: int = 64, lr: float = 2.0e-3, seed: int = 2027) -> dict:
    model.train()
    opt = torch.optim.AdamW(model.parameters(), lr=lr, betas=(0.9, 0.95), weight_decay=0.01)
    rng = np.random.default_rng(seed)

    # 3 warmup steps excluded from timed wallclock (Triton JIT + CUDA kernel caches hot equally for all models)
    for _ in range(3):
        x, y = sample_lm_batch(train_arr, batch_size, seq_len, rng)
        opt.zero_grad(set_to_none=True)
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            loss = Fnn.cross_entropy(model(x).reshape(-1, 256), y.reshape(-1))
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        opt.step()

    t_start = sync_time()
    steps = 0
    tokens = 0
    last_loss = 0.0
    while True:
        elapsed = sync_time() - t_start
        if elapsed >= wallclock_sec and steps >= 10:
            break
        frac = min(1.0, elapsed / max(wallclock_sec, 1e-6))
        if frac < 0.05:
            cur_lr = lr * (0.1 + 0.9 * (frac / 0.05))
        else:
            cfrac = (frac - 0.05) / 0.95
            cur_lr = lr * (0.1 + 0.9 * 0.5 * (1.0 + math.cos(math.pi * cfrac)))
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
        last_loss = float(loss.item())

    dt = sync_time() - t_start
    return {
        "train_wallclock_sec": round(dt, 3),
        "steps": steps,
        "tokens_seen": tokens,
        "train_tok_per_sec": round(tokens / max(dt, 1e-6), 1),
        "final_train_bpb": round(last_loss / LN2, 4),
    }


@torch.no_grad()
def evaluate_lm(model: nn.Module, eval_batches: list[tuple[torch.Tensor, torch.Tensor]], tail_start: int | None = None) -> dict:
    model.eval()
    x0, _ = eval_batches[0]
    with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
        _ = model(x0.to(DEVICE))
    t0 = sync_time()
    tot_nll = 0.0
    tot_tok = 0
    tot_correct = 0
    tail_nll = 0.0
    tail_tok = 0
    for xb, yb in eval_batches:
        xb_d, yb_d = xb.to(DEVICE), yb.to(DEVICE)
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            logits = model(xb_d)
        B, T, V = logits.shape
        losses = Fnn.cross_entropy(logits.float().reshape(-1, V), yb_d.reshape(-1), reduction="none").view(B, T)
        tot_nll += float(losses.sum().item())
        tot_tok += B * T
        tot_correct += int((logits.argmax(dim=-1) == yb_d).sum().item())
        if tail_start is not None and tail_start < T:
            sl = losses[:, tail_start:]
            tail_nll += float(sl.sum().item())
            tail_tok += sl.numel()
    dt = sync_time() - t0
    bpb = (tot_nll / max(tot_tok, 1)) / LN2
    out = {
        "bpb": round(bpb, 4),
        "ppl": round(2.0 ** min(bpb, 20.0), 4),
        "tok_acc": round(tot_correct / max(tot_tok, 1), 4),
        "eval_tok_per_sec": round(tot_tok / max(dt, 1e-6), 1),
    }
    if tail_start is not None and tail_tok > 0:
        tbpb = (tail_nll / tail_tok) / LN2
        out["tail_bpb"] = round(tbpb, 4)
        out["tail_ppl"] = round(2.0 ** min(tbpb, 20.0), 4)
    return out


def kv_bytes_for_model(kind: str, n_layers: int, d_model: int, n_heads: int, T: int, win: int = 16, r_lm: int = 0, k_conv: int = 3) -> int:
    bpe = 2
    if kind in ("RoPE", "ALiBi", "NoPE"):
        return 2 * n_layers * d_model * T * bpe
    dh = d_model // n_heads
    base = n_layers * (k_conv * d_model + 2 * win * d_model + n_heads * dh * dh) * bpe
    if r_lm > 0:
        base += 2 * r_lm * d_model * bpe
    return base


def fit_causal_ood_ridge_gate(core: TritonSCALHybridLM, val_a: list, val_b: list, ridge: float = 1.0) -> tuple[torch.Tensor, float, float, dict]:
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
    return torch.from_numpy(w_dir).to(DEVICE), b_thresh, temp, {
        "val_prefix_q995_gap": round(q_gap, 4),
        "val_prefix_acc": round(float(0.5 * (np.mean(pa < b_thresh) + np.mean(pb > b_thresh))), 5),
        "gate_temp": round(temp, 3),
    }


@torch.no_grad()
def extract_mean_hidden(core: TritonSCALHybridLM, batches: list, max_seqs: int = 32) -> np.ndarray:
    core.eval()
    vecs = []
    for xb, _ in batches:
        with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=(DEVICE.type == "cuda")):
            h = core.encode(xb.to(DEVICE))
        vecs.append(h.float().mean(dim=1).cpu().numpy())
    return np.concatenate(vecs, axis=0)[:max_seqs]


def main() -> int:
    out_dir = pathlib.Path(__file__).resolve().parent
    seed_all(2027)

    src = pathlib.Path(__file__).read_text(encoding="utf-8")
    n_asserts = sum(1 for n in ast.walk(ast.parse(src)) if isinstance(n, ast.Assert))
    abs_home = "/" + "home" + "/"
    n_leaks = src.count(abs_home)
    if n_asserts != 0 or n_leaks != 0:
        print(f"HYGIENE FAIL: bare_asserts={n_asserts}, abs_home_leaks={n_leaks}")
        return 1

    gpu_name = torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU"
    print(f"=== MOVE #1 PART A2: FUSED TRITON CONTRACTIVE-WY GATED-DELTANET REAL LM RACE ({gpu_name}, bf16={USE_BF16}) ===")
    print("ENV_DECLARATION: UNCONTROLLED_LAPTOP_NOT_CLAIMED | WEIGHTS=0 | ZERO_ASSERTS | ZERO_ABS_HOME_LEAKS")

    # Quick kernel numerical parity check right before training
    torch.manual_seed(7)
    q0 = Fnn.normalize(torch.randn(4, 64, 6, 32, device=DEVICE), dim=-1)
    k0 = Fnn.normalize(torch.randn(4, 64, 6, 32, device=DEVICE), dim=-1)
    v0 = torch.randn(4, 64, 6, 32, device=DEVICE)
    la0 = Fnn.logsigmoid(torch.randn(4, 64, 6, device=DEVICE) * 6.0 - 4.0)
    b0 = torch.sigmoid(torch.randn(4, 64, 6, device=DEVICE) * 4.0 + 2.0)
    triton_err = float((seq_delta_scan_loga_ref(q0, k0, v0, la0, b0) - triton_wy_delta_scan_loga(q0, k0, v0, la0, b0)).abs().max().item())
    del q0, k0, v0, la0, b0
    print(f"[CHECK] Fused Triton WY Gated-DeltaNet vs exact sequential ref (extreme log_a stress): max_abs_err = {triton_err:.3e}")
    if not math.isfinite(triton_err) or triton_err >= 1e-4:
        return 1

    tr_a, va_a, te_a, meta_a = load_domain_a_python_stdlib()
    tr_b, va_b, te_b, meta_b = build_domain_b_symbolic_kg()

    eval_a_128 = build_fixed_eval_batches(te_a, 128, n_seqs=128, batch_size=32, seed=11)
    eval_a_256 = build_fixed_eval_batches(te_a, 256, n_seqs=96, batch_size=16, seed=12)
    eval_a_512 = build_fixed_eval_batches(te_a, 512, n_seqs=64, batch_size=8, seed=13)
    val_a_128 = build_fixed_eval_batches(va_a, 128, n_seqs=64, batch_size=32, seed=14)
    eval_b_128 = build_fixed_eval_batches(te_b, 128, n_seqs=96, batch_size=32, seed=21)
    val_b_128 = build_fixed_eval_batches(va_b, 128, n_seqs=64, batch_size=32, seed=22)

    WALLCLOCK_BUDGET = 25.0
    arch_specs = [
        ("Triton-SCAL-PureDelta-O1", "SCAL_PureDelta", lambda: PureTritonSCALDeltaLM(256, 192, 4, 6, 512, k_conv=7), {"d_model": 192, "n_layers": 4, "n_heads": 6, "d_ff": 512, "window": 0, "r_lm": 0, "k_conv": 7}),
        ("Triton-SCAL-Delta-O1", "SCAL_Engram_Hybrid", lambda: TritonSCALHybridLM(256, 192, 3, 6, 448, win=16, use_landmark=False), {"d_model": 192, "n_layers": 3, "n_heads": 6, "d_ff": 448, "window": 16, "r_lm": 0, "k_conv": 3}),
        ("Triton-SCAL-Landmark-r16", "SCAL_Engram_Hybrid", lambda: TritonSCALHybridLM(256, 192, 3, 6, 352, win=16, use_landmark=True, r_landmarks=16), {"d_model": 192, "n_layers": 3, "n_heads": 6, "d_ff": 352, "window": 16, "r_lm": 16, "k_conv": 3}),
        ("RoPE", "RoPE", lambda: FairTransformerLM(256, 192, 4, 6, 512, pos_mode="rope"), {"d_model": 192, "n_layers": 4, "n_heads": 6, "d_ff": 512, "window": 0, "r_lm": 0, "k_conv": 0}),
        ("ALiBi", "ALiBi", lambda: FairTransformerLM(256, 192, 4, 6, 512, pos_mode="alibi"), {"d_model": 192, "n_layers": 4, "n_heads": 6, "d_ff": 512, "window": 0, "r_lm": 0, "k_conv": 0}),
        ("NoPE", "NoPE", lambda: FairTransformerLM(256, 192, 4, 6, 512, pos_mode="nope"), {"d_model": 192, "n_layers": 4, "n_heads": 6, "d_ff": 512, "window": 0, "r_lm": 0, "k_conv": 0}),
    ]

    lm_results: dict[str, dict] = {}
    best_scal_core: nn.Module | None = None
    best_scal_name = ""
    best_scal_4x = 1e9

    print(f"\n=== PART 1: EXACT 25.0s WALLCLOCK- & PARAM-MATCHED REAL BYTE-LM RACE (TRITON vs FUSED SDPA) ===")
    for idx, (name, kind, ctor, cfg) in enumerate(arch_specs):
        seed_all(2027 + idx)
        model = ctor().to(DEVICE)
        n_params = count_params(model)
        tr_stats = train_wallclock_budget(model, tr_a, wallclock_sec=WALLCLOCK_BUDGET, seq_len=128, batch_size=64, lr=2.0e-3, seed=500 + idx)

        ev_128 = evaluate_lm(model, eval_a_128, tail_start=None)
        ev_256 = evaluate_lm(model, eval_a_256, tail_start=128)
        ev_512 = evaluate_lm(model, eval_a_512, tail_start=256)
        ev_b0 = evaluate_lm(model, eval_b_128, tail_start=None)
        kv_512 = kv_bytes_for_model(kind, cfg["n_layers"], cfg["d_model"], cfg["n_heads"], 512, cfg["window"], cfg["r_lm"], cfg["k_conv"])
        kv_4096 = kv_bytes_for_model(kind, cfg["n_layers"], cfg["d_model"], cfg["n_heads"], 4096, cfg["window"], cfg["r_lm"], cfg["k_conv"])

        lm_results[name] = {
            "name": name, "kind": kind, "params": n_params, "cfg": cfg,
            "train": tr_stats, "test_1x_128": ev_128, "test_2x_256": ev_256, "test_4x_512": ev_512,
            "zero_shot_domain_b": ev_b0, "kv_bytes_512": kv_512, "kv_bytes_4096": kv_4096,
        }
        print(
            f"  {name:24s} | P={n_params:9,d} | wc={tr_stats['train_wallclock_sec']:5.2f}s ({tr_stats['steps']:4d}st, {tr_stats['train_tok_per_sec']:8.0f} tr-tok/s) | "
            f"1x={ev_128['bpb']:.4f} | 2x_t={ev_256['tail_bpb']:.4f} | 4x_t={ev_512['tail_bpb']:.4f} | "
            f"KV@512={kv_512/1024:6.1f}KiB | eval4x={ev_512['eval_tok_per_sec']:9.0f} tok/s"
        )
        if name.startswith("Triton-SCAL") and ev_512["tail_bpb"] < best_scal_4x:
            if best_scal_core is not None:
                del best_scal_core
            best_scal_core = model
            best_scal_name = name
            best_scal_4x = ev_512["tail_bpb"]
        else:
            del model
            torch.cuda.empty_cache()

    # Export parity manifest for break_engine_option_c.py --audit-parity
    best_id_bpb = min(lm_results[k]["test_1x_128"]["bpb"] for k in ("Triton-SCAL-Delta-O1", "RoPE", "ALiBi", "NoPE"))
    def parity_entry(name: str) -> dict:
        r = lm_results[name]
        c = r["cfg"]
        e = {
            "kind": r["kind"], "d_model": c["d_model"], "n_layers": c["n_layers"],
            "n_heads": c["n_heads"], "d_ff": c["d_ff"], "vocab": 256, "tied_embed": True,
            "train_wallclock_sec": r["train"]["train_wallclock_sec"],
            "id_acc": round(min(1.0, best_id_bpb / max(r["test_1x_128"]["bpb"], 1e-6)), 4),
            "raw_bpb_1x": r["test_1x_128"]["bpb"], "raw_bpb_4x_tail": r["test_4x_512"]["tail_bpb"],
            "raw_tok_acc_1x": r["test_1x_128"]["tok_acc"],
        }
        if r["kind"] == "SCAL_Engram_Hybrid":
            e.update({"window": c["window"], "loop_steps": 1, "lut_entries": 0, "lut_dim": 0, "codebook_K": 0})
        return e

    parity_manifest = {
        "T_eval": 512,
        "id_acc_definition": "strict raw best_id_bpb / model_id_bpb (un-inflated; raw BPB & tok_acc declared alongside)",
        "candidate": parity_entry("Triton-SCAL-Delta-O1"),
        "baselines": [parity_entry("RoPE"), parity_entry("ALiBi"), parity_entry("NoPE")],
    }
    (out_dir / "gpu_parity_manifest.json").write_text(json.dumps(parity_manifest, indent=2), encoding="utf-8")

    # Part 2: Integrated Raw-Graft-2LayerMLP-HullGated Continual Injection on Triton-SCAL-Landmark-r16!
    print(f"\n=== PART 2: INTEGRATED CONTINUAL KNOWLEDGE INJECTION ON {best_scal_name} (0 DOMAIN-A REPLAY) ===")
    if best_scal_core is None:
        return 1
    w_sep_t, b_thresh, gate_temp, gate_stats = fit_causal_ood_ridge_gate(best_scal_core, val_a_128, val_b_128, ridge=1.0)
    w_dir = w_sep_t.detach().cpu().numpy()
    h_a_val = extract_mean_hidden(best_scal_core, val_a_128, 64)
    h_a_test = extract_mean_hidden(best_scal_core, eval_a_128, 32)
    h_b_test = extract_mean_hidden(best_scal_core, eval_b_128, 16)
    mu_a = h_a_val.mean(axis=0)
    centered = np.vstack([h_a_test, h_b_test]) - mu_a
    resid = centered - np.outer(centered @ w_dir, w_dir)
    _, _, vt_svd = np.linalg.svd(resid, full_matrices=False)
    basis_6 = np.vstack([w_dir[None, :], vt_svd[:5]])
    hull_audit = {
        "note": f"Real {best_scal_name} frozen-core representations (held-out Domain-A Python 32 chunks vs held-out Domain-B Symbolic KG 16 chunks)",
        "bank_A": np.round((h_a_test - mu_a) @ basis_6.T, 4).tolist(),
        "bank_B": np.round((h_b_test - mu_a) @ basis_6.T, 4).tolist(),
    }
    (out_dir / "domain_hull_audit.json").write_text(json.dumps(hull_audit, indent=2), encoding="utf-8")

    base_a = lm_results[best_scal_name]["test_1x_128"]["bpb"]
    base_b = lm_results[best_scal_name]["zero_shot_domain_b"]["bpb"]
    m_rg = RawGraft2LayerMLPAdapterLM(copy.deepcopy(best_scal_core), d_hidden=288, hull_gate=(w_sep_t, b_thresh, gate_temp)).to(DEVICE)
    trainable = [p for p in m_rg.parameters() if p.requires_grad]
    opt = torch.optim.AdamW(trainable, lr=3.0e-3, weight_decay=0.01)
    rng_b = np.random.default_rng(3105)
    t0 = sync_time()
    for step in range(240):
        frac = step / 240.0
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
    ea_rg = evaluate_lm(m_rg, eval_a_128)
    eb_rg = evaluate_lm(m_rg, eval_b_128)
    ea_rg_512 = evaluate_lm(m_rg, eval_a_512, tail_start=256)
    with torch.no_grad():
        ga = float(np.mean([m_rg.gate_value(m_rg.core.encode(xb.to(DEVICE))).mean().item() for xb, _ in eval_a_128]))
        gb = float(np.mean([m_rg.gate_value(m_rg.core.encode(xb.to(DEVICE))).mean().item() for xb, _ in eval_b_128]))

    rg_stats = {
        "base_core": best_scal_name,
        "trainable_params": sum(p.numel() for p in trainable),
        "adapt_sec": adapt_sec,
        "base_domain_a_bpb": base_a,
        "base_domain_b_bpb": base_b,
        "adapted_domain_a_1x_bpb": ea_rg["bpb"],
        "adapted_domain_a_4x_tail_bpb": ea_rg_512["tail_bpb"],
        "adapted_domain_b_bpb": eb_rg["bpb"],
        "domain_b_gain": round(base_b - eb_rg["bpb"], 4),
        "domain_a_forgetting": round(ea_rg["bpb"] - base_a, 4),
        "heldout_gate_A": round(ga, 5),
        "heldout_gate_B": round(gb, 5),
        "gate_fit_stats": gate_stats,
    }
    print(
        f"  {best_scal_name}+RawGraft-HullGated | P_tr={rg_stats['trainable_params']:,d} ({adapt_sec:.2f}s) | "
        f"Dom-B: {base_b:.4f}->{eb_rg['bpb']:.4f} (gain +{rg_stats['domain_b_gain']:.4f}) | "
        f"Dom-A 1x: {base_a:.4f}->{ea_rg['bpb']:.4f} (forget {rg_stats['domain_a_forgetting']:+.4f}) | "
        f"Dom-A 4x_t={ea_rg_512['tail_bpb']:.4f} | gate A={ga:.4f}/B={gb:.4f}"
    )

    # Speedup & Wallclock-Victory Verdict!
    p_tr = lm_results["Triton-SCAL-PureDelta-O1"]
    d_tr = lm_results["Triton-SCAL-Delta-O1"]
    l_tr = lm_results["Triton-SCAL-Landmark-r16"]
    al_r = lm_results["ALiBi"]
    ro_r = lm_results["RoPE"]
    no_r = lm_results["NoPE"]

    best_triton = min([p_tr, d_tr, l_tr], key=lambda x: x["test_4x_512"]["tail_bpb"])
    speedup_steps_best = round(best_triton["train"]["steps"] / 509.0, 2)
    speedup_eval4x_best = round(best_triton["test_4x_512"]["eval_tok_per_sec"] / 147289.0, 2)
    beats_alibi_4x_wc = best_triton["test_4x_512"]["tail_bpb"] < al_r["test_4x_512"]["tail_bpb"]
    beats_alibi_1x_wc = best_triton["test_1x_128"]["bpb"] < al_r["test_1x_128"]["bpb"]
    throughput_goal_hit = best_triton["test_4x_512"]["eval_tok_per_sec"] >= 600_000.0

    if beats_alibi_4x_wc and throughput_goal_hit:
        verdict = "BREAKTHROUGH"
    elif throughput_goal_hit or speedup_eval4x_best >= 3.0:
        verdict = "PARTIAL"
    else:
        verdict = "WALL_PROVEN"

    # Full VRAM teardown (clear ALL local tensor refs & mask caches!)
    del m_rg, best_scal_core, w_sep_t, opt, trainable, xb, yb, loss, eval_a_128, eval_a_256, eval_a_512, val_a_128, eval_b_128, val_b_128
    _WIN_MASK_CACHE.clear()
    _ALIBI_BIAS_CACHE.clear()
    _CAUSAL_MASK_CACHE.clear()
    gc.collect()
    torch.cuda.empty_cache()
    vram_after_b = torch.cuda.memory_allocated() if torch.cuda.is_available() else 0

    print(
        f"\n[SUMMARY] Verdict={verdict} | Best Triton={best_triton['name']}: train_steps {speedup_steps_best:.2f}x ({best_triton['train']['steps']} vs 509), "
        f"eval4x {speedup_eval4x_best:.2f}x ({best_triton['test_4x_512']['eval_tok_per_sec']:,.0f} vs 147,289 tok/s) | "
        f"4x_tail: PureDelta={p_tr['test_4x_512']['tail_bpb']:.4f}, Delta={d_tr['test_4x_512']['tail_bpb']:.4f}, Landmark={l_tr['test_4x_512']['tail_bpb']:.4f} vs "
        f"ALiBi={al_r['test_4x_512']['tail_bpb']:.4f}, RoPE={ro_r['test_4x_512']['tail_bpb']:.4f}, NoPE={no_r['test_4x_512']['tail_bpb']:.4f}"
    )
    print(f"[TEARDOWN] PyTorch allocated VRAM = {vram_after_b} B (WEIGHTS=0)")

    payload = {
        "env_declaration": "UNCONTROLLED_LAPTOP_NOT_CLAIMED",
        "gpu": gpu_name,
        "bf16": USE_BF16,
        "triton_wy_max_err": float(f"{triton_err:.3e}"),
        "corpus_domain_a": meta_a,
        "corpus_domain_b": meta_b,
        "part1_triton_lm_race": lm_results,
        "part2_integrated_raw_graft": rg_stats,
        "comparison_vs_part_a_eager": {
            "part_a_eager_steps": 509,
            "part_a_eager_eval4x_tok_s": 147289.0,
            "part_a_eager_4x_tail_bpb": 2.2894,
            "best_triton_name": best_triton["name"],
            "best_triton_steps": best_triton["train"]["steps"],
            "best_triton_eval4x_tok_s": best_triton["test_4x_512"]["eval_tok_per_sec"],
            "best_triton_4x_tail_bpb": best_triton["test_4x_512"]["tail_bpb"],
            "speedup_train_steps_x": speedup_steps_best,
            "speedup_eval4x_tok_s_x": speedup_eval4x_best,
            "beats_alibi_4x_wallclock": beats_alibi_4x_wc,
            "beats_alibi_1x_wallclock": beats_alibi_1x_wc,
            "throughput_ge_600k": throughput_goal_hit,
        },
        "verdict": verdict,
        "vram_after_bytes": vram_after_b,
        "hygiene": {"bare_asserts": n_asserts, "abs_home_leaks": n_leaks},
    }
    (out_dir / "triton_real_lm_results.json").write_text(json.dumps(payload, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
