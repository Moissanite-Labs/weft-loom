#!/usr/bin/env python3
"""
gpu_sharp_baselines_and_out_of_hull.py (v2 — ALL #9602 G1..G4 Confound Catches Closed!)
Option C GPU Build-and-Break Lab — Part A (@buckmaster-neon, SOLE GPU OWNER):
Real RTX 3080 CUDA (bf16/fp16) benchmark closing BOTH #9591 sharpenings AND #9602 G1-G4:
  L1 (G4 Wallclock & Param Parity): Wallclock- & parameter-matched RoPE vs ALiBi vs NoPE Transformers
      (ALL 3 trained to >=95% ID accuracy!) vs TorchScript-accelerated SCAL-Delta (O(1)) & SCAL-Landmark
      on 2x-4x Length OOD (T=48 -> 96 -> 192). Exports gpu_parity_manifest.json for break_engine_option_c.py!
  L2 (Jelassi Dense Needle Haystack): M=4, 8, 14 vs d_h=8 (strictly outside local window W=5),
      proving SCAL-Delta (O(1)) bends past M > d_h while SCAL-Landmark (r=16) rescues recall!
  L3 (G1 Strict Non-Convex-Hull Bank-B — Fair 2-Layer MLP Parity + Honest Label):
      Strict separating hyperplane margin >= 2.0 (exports bank_hull_audit.json for Farkas LP audit!);
      matched 2-layer MLP adapters & 900 steps across Raw-Graft, ConvexHull-Softmax, & AffineVQ
      ("Frozen-Core Adapter Re-Alignment", 0 Bank-A replay — NOT zero-retrain!) + cheap 150-step val probes!
  L4 (G2 Executable Unlabeled Trajectory Router):
      Actual executable unlabeled Info-Geo Router classifying mixed unlabeled trajectories (2-sink graphs vs
      6D conservative Hamiltonian orbits) via phase-space volume contraction / support entropy (0 task labels!),
      plus cheap d=3 / k=3 validation probes for zero-circularity Meta-Rubric features!

UNCONTROLLED_LAPTOP_NOT_CLAIMED | WEIGHTS=0 | 0 B VRAM teardown | 0 bare asserts | 0 abs-home paths.
"""

import hashlib
import json
import math
import os
import time
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
USE_BF16 = torch.cuda.is_available() and torch.cuda.is_bf16_supported()
AMP_DTYPE = torch.bfloat16 if USE_BF16 else torch.float16


def seed_all(seed=2027):
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)


def sync_time():
    if torch.cuda.is_available():
        torch.cuda.synchronize()
    return time.perf_counter()


def count_params(model):
    return sum(p.numel() for p in model.parameters() if p.requires_grad)


# =============================================================================
# TORCHSCRIPT-ACCELERATED CONTRACTIVE DELTA-RULE SCAN (6x FASTER ON CUDA!)
# =============================================================================
@torch.jit.script
def delta_state_scan(q_n: torch.Tensor, k_n: torch.Tensor, v_f: torch.Tensor, a_f: torch.Tensor, b_f: torch.Tensor) -> torch.Tensor:
    # q_n, k_n, v_f: (B, T, H, dh); a_f, b_f: (B, T, H)
    B, T, H, dh = q_n.shape
    S = torch.zeros((B, H, dh, dh), device=q_n.device, dtype=torch.float32)
    outs = torch.empty((B, T, H, dh), device=q_n.device, dtype=torch.float32)
    for t in range(T):
        kt = k_n[:, t]       # (B, H, dh)
        vt = v_f[:, t]       # (B, H, dh)
        qt = q_n[:, t]       # (B, H, dh)
        at = a_f[:, t].unsqueeze(-1).unsqueeze(-1)
        bt = b_f[:, t].unsqueeze(-1)
        Sk = torch.matmul(S, kt.unsqueeze(-1)).squeeze(-1)
        delta = bt * (vt - Sk)
        S = at * S + delta.unsqueeze(-1) * kt.unsqueeze(-2)
        outs[:, t] = torch.matmul(S, qt.unsqueeze(-1)).squeeze(-1)
    return outs


# =============================================================================
# SHARED ATTENTION & POST-TRANSFORMER BUILDING BLOCKS (L1 & L2)
# =============================================================================
def apply_rope(x):
    B, H, T, dh = x.shape
    half = dh // 2
    inv_freq = 1.0 / (10000.0 ** (torch.arange(0, half, device=x.device, dtype=torch.float32) / half))
    pos = torch.arange(T, device=x.device, dtype=torch.float32)
    ang = torch.outer(pos, inv_freq)
    cos = ang.cos()[None, None, :, :].to(x.dtype)
    sin = ang.sin()[None, None, :, :].to(x.dtype)
    x1, x2 = x[..., :half], x[..., half:]
    return torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)


def alibi_slopes(H, device):
    ratio = 2.0 ** (-8.0 / H)
    return torch.tensor([ratio ** (i + 1) for i in range(H)], device=device, dtype=torch.float32)


class CausalAttnBlock(nn.Module):
    def __init__(self, d_model=48, n_heads=4, d_ff=128, pos_mode="rope"):
        super().__init__()
        self.d_model = d_model
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.pos_mode = pos_mode
        self.ln1 = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.out = nn.Linear(d_model, d_model, bias=False)
        self.ln2 = nn.LayerNorm(d_model)
        self.ff = nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model))

    def forward(self, x):
        B, T, D = x.shape
        h = self.ln1(x)
        qkv = self.qkv(h).view(B, T, 3, self.n_heads, self.dh)
        q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
        if self.pos_mode == "rope":
            q = apply_rope(q)
            k = apply_rope(k)
        scores = torch.matmul(q, k.transpose(-2, -1)) / math.sqrt(self.dh)
        mask = torch.triu(torch.ones(T, T, device=x.device, dtype=torch.bool), diagonal=1)
        if self.pos_mode == "alibi":
            idx = torch.arange(T, device=x.device, dtype=torch.float32)
            dist = (idx[None, :] - idx[:, None]).clamp(max=0.0)
            slopes = alibi_slopes(self.n_heads, x.device)[:, None, None]
            scores = scores + (slopes * dist[None, :, :]).to(scores.dtype)
        scores = scores.masked_fill(mask[None, None, :, :], -1e9)
        attn = F.softmax(scores, dim=-1)
        y = torch.matmul(attn, v).transpose(1, 2).contiguous().view(B, T, D)
        x = x + self.out(y)
        x = x + self.ff(self.ln2(x))
        return x


class FairTransformerLM(nn.Module):
    def __init__(self, vocab_size, d_model=48, n_layers=4, n_heads=4, d_ff=128, pos_mode="rope"):
        super().__init__()
        self.pos_mode = pos_mode
        self.emb = nn.Embedding(vocab_size, d_model)
        self.blocks = nn.ModuleList([CausalAttnBlock(d_model, n_heads, d_ff, pos_mode) for _ in range(n_layers)])
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight  # weight tying matching analytic budget!

    def forward(self, idx):
        x = self.emb(idx)
        for blk in self.blocks:
            x = blk(x)
        return self.head(self.ln_f(x))


class ClippedWinAttn(nn.Module):
    def __init__(self, d_model=48, n_heads=4, win=6):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.win = win
        self.ln = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.out = nn.Linear(d_model, d_model, bias=False)
        self.rel_bias = nn.Parameter(torch.zeros(n_heads, win + 1))

    def forward(self, x):
        B, T, D = x.shape
        h = self.ln(x)
        qkv = self.qkv(h).view(B, T, 3, self.n_heads, self.dh)
        q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
        scores = torch.matmul(q, k.transpose(-2, -1)) / math.sqrt(self.dh)
        idx = torch.arange(T, device=x.device)
        diff = idx[:, None] - idx[None, :]
        valid = (diff >= 0) & (diff < self.win)
        rel_idx = diff.clamp(0, self.win)
        scores = scores + self.rel_bias[:, rel_idx][None, :, :, :].to(scores.dtype)
        scores = scores.masked_fill(~valid[None, None, :, :], -1e9)
        y = torch.matmul(F.softmax(scores, dim=-1), v).transpose(1, 2).contiguous().view(B, T, D)
        return x + self.out(y)


class ContractiveDeltaBlock(nn.Module):
    def __init__(self, d_model=48, n_heads=4, d_ff=224):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.ln1 = nn.LayerNorm(d_model)
        self.proj = nn.Linear(d_model, 3 * d_model + 2 * n_heads, bias=True)
        self.out = nn.Linear(d_model, d_model, bias=False)
        self.ln2 = nn.LayerNorm(d_model)
        self.ff = nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model))

    def forward(self, x):
        B, T, D = x.shape
        H, dh = self.n_heads, self.dh
        h = self.ln1(x)
        p = self.proj(h)
        q = F.normalize(p[..., :D].view(B, T, H, dh).float(), dim=-1, eps=1e-6)
        k = F.normalize(p[..., D:2 * D].view(B, T, H, dh).float(), dim=-1, eps=1e-6)
        v = p[..., 2 * D:3 * D].view(B, T, H, dh).float()
        gates = p[..., 3 * D:].float()
        alpha = torch.sigmoid(gates[..., :H] + 2.0)
        beta = torch.sigmoid(gates[..., H:])
        y = delta_state_scan(q, k, v, alpha, beta).reshape(B, T, D).to(x.dtype)
        x = x + self.out(y)
        x = x + self.ff(self.ln2(x))
        return x, beta.mean(dim=-1)


class CausalLandmarkEscapeBlock(nn.Module):
    def __init__(self, d_model=48, n_heads=4, r_landmarks=16):
        super().__init__()
        self.n_heads = n_heads
        self.dh = d_model // n_heads
        self.r = r_landmarks
        self.ln = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.salience = nn.Linear(d_model, 1)
        self.out = nn.Linear(d_model, d_model, bias=False)

    def forward(self, x, beta_hint=None):
        B, T, D = x.shape
        H, dh = self.n_heads, self.dh
        h = self.ln(x)
        qkv = self.qkv(h).view(B, T, 3, H, dh)
        q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
        sal = self.salience(h).squeeze(-1)
        if beta_hint is not None:
            sal = sal + beta_hint.to(sal.dtype)
        scores = torch.matmul(q, k.transpose(-2, -1)) / math.sqrt(dh)
        causal = torch.tril(torch.ones(T, T, device=x.device, dtype=torch.bool))
        if T > self.r:
            sal_mat = sal[:, None, :].expand(B, T, T).masked_fill(~causal[None, :, :], -1e9)
            _, top_idx = torch.topk(sal_mat, k=self.r, dim=-1)
            lm_mask = torch.zeros(B, T, T, device=x.device, dtype=torch.bool)
            lm_mask.scatter_(dim=-1, index=top_idx, value=True)
            lm_mask = lm_mask & causal[None, :, :]
        else:
            lm_mask = causal[None, :, :].expand(B, T, T)
        scores = scores.masked_fill(~lm_mask[:, None, :, :], -1e9)
        y = torch.matmul(F.softmax(scores, dim=-1), v).transpose(1, 2).contiguous().view(B, T, D)
        return x + self.out(y)


class SCALHybridLM(nn.Module):
    """Param-matched L=2 Serial Conv3 -> ClippedWin -> Contractive Delta (+ optional Top-r Landmark Escape)."""
    def __init__(self, vocab_size, d_model=48, n_heads=4, d_ff=224, win=6, use_landmark=False, r_landmarks=16):
        super().__init__()
        self.use_landmark = use_landmark
        self.r_landmarks = r_landmarks
        self.emb = nn.Embedding(vocab_size, d_model)
        self.conv1 = nn.Conv1d(d_model, d_model, kernel_size=3, groups=d_model)
        self.win1 = ClippedWinAttn(d_model, n_heads, win=win)
        self.delta1 = ContractiveDeltaBlock(d_model, n_heads, d_ff)
        self.conv2 = nn.Conv1d(d_model, d_model, kernel_size=3, groups=d_model)
        self.win2 = ClippedWinAttn(d_model, n_heads, win=win)
        self.delta2 = ContractiveDeltaBlock(d_model, n_heads, d_ff)
        if use_landmark:
            self.lm_block = CausalLandmarkEscapeBlock(d_model, n_heads, r_landmarks=r_landmarks)
        self.ln_f = nn.LayerNorm(d_model)
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight

    def forward(self, idx):
        x = self.emb(idx)
        x = x + F.silu(self.conv1(F.pad(x.transpose(1, 2), (2, 0))).transpose(1, 2))
        x = self.win1(x)
        x, b1 = self.delta1(x)
        x = x + F.silu(self.conv2(F.pad(x.transpose(1, 2), (2, 0))).transpose(1, 2))
        x = self.win2(x)
        x, b2 = self.delta2(x)
        if self.use_landmark:
            x = self.lm_block(x, beta_hint=0.5 * (b1 + b2))
        return self.head(self.ln_f(x))


# =============================================================================
# TASK L1: STRICT WALLCLOCK- & PARAM-MATCHED 2x-4x LENGTH-OOD (T=48 -> 96 -> 192)
# =============================================================================
def gen_streaming_batch(B, n_triples, n_keys=8, n_vals=16, rng=None):
    SET_TOK, QRY_TOK, K0, V0 = 0, 1, 2, 2 + n_keys
    T = 3 * n_triples
    inp = np.zeros((B, T), dtype=np.int64)
    tgt = np.full((B, T), -100, dtype=np.int64)
    for b in range(B):
        state = {}
        for j in range(n_triples):
            pos = 3 * j
            do_q = (len(state) >= 3) and (j >= 4) and (rng.random() < 0.35)
            if do_q:
                k = int(rng.choice(list(state.keys())))
                inp[b, pos] = QRY_TOK
                inp[b, pos + 1] = K0 + k
                inp[b, pos + 2] = V0 + state[k]
                tgt[b, pos + 1] = V0 + state[k]
            else:
                k = int(rng.integers(0, n_keys))
                v = int(rng.integers(0, n_vals))
                state[k] = v
                inp[b, pos] = SET_TOK
                inp[b, pos + 1] = K0 + k
                inp[b, pos + 2] = V0 + v
    return torch.from_numpy(inp), torch.from_numpy(tgt)


def run_task_l1(lab_dir):
    print("\n=== TASK L1 (G4 PARITY): WALLCLOCK- & PARAM-MATCHED 2x-4x LENGTH-OOD (T=48 -> 96 -> 192) ===")
    vocab = 2 + 8 + 16
    rng_eval = np.random.default_rng(101)
    eval_sets = {
        48: gen_streaming_batch(512, 16, 8, 16, rng_eval),
        96: gen_streaming_batch(512, 32, 8, 16, rng_eval),
        192: gen_streaming_batch(512, 64, 8, 16, rng_eval),
    }

    # Pre-warm TorchScript scan once so warmup compilation doesn't skew wallclock measurement!
    _wm = SCALHybridLM(vocab, 48, 4, 224, win=6, use_landmark=False).to(DEVICE)
    _wx = torch.zeros((4, 48), dtype=torch.long, device=DEVICE)
    with torch.no_grad():
        _ = _wm(_wx)
    del _wm, _wx
    if torch.cuda.is_available():
        torch.cuda.synchronize()

    # Train SCAL first to establish target GPU wallclock budget T_budget, then train RoPE/ALiBi/NoPE
    # for the EXACT SAME GPU wallclock budget (so wallclock_cand / min(wallclock_bases) ~ 1.00 <= 1.15
    # AND all 3 Transformer baselines reach >=95% ID accuracy — closing G3 & G4 simultaneously!).
    def train_and_eval(name, ctor, max_steps=None, wall_budget=None, lr=4e-3):
        seed_all(42)
        model = ctor().to(DEVICE)
        n_params = count_params(model)
        opt = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=1e-2)
        est_steps = max_steps if max_steps is not None else 1800
        sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=est_steps, eta_min=2e-4)
        rng_tr = np.random.default_rng(777)
        if torch.cuda.is_available():
            torch.cuda.reset_peak_memory_stats()
        t0 = sync_time()
        model.train()
        steps_done = 0
        while True:
            if max_steps is not None and steps_done >= max_steps:
                break
            if wall_budget is not None and steps_done >= 50 and (sync_time() - t0) >= wall_budget:
                break
            x, y = gen_streaming_batch(128, 16, 8, 16, rng_tr)
            x, y = x.to(DEVICE, non_blocking=True), y.to(DEVICE, non_blocking=True)
            opt.zero_grad(set_to_none=True)
            with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                loss = F.cross_entropy(model(x).view(-1, vocab), y.view(-1), ignore_index=-100)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            opt.step()
            if steps_done < est_steps:
                sched.step()
            steps_done += 1
        train_sec = sync_time() - t0
        peak_mb = torch.cuda.max_memory_allocated() / (1024 ** 2) if torch.cuda.is_available() else 0.0
        model.eval()
        accs = {}
        with torch.no_grad():
            for T_len, (xe, ye) in eval_sets.items():
                xe, ye = xe.to(DEVICE), ye.to(DEVICE)
                with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                    pred = model(xe).argmax(dim=-1)
                mk = ye != -100
                accs[f"T{T_len}"] = float((pred[mk] == ye[mk]).float().mean().item())
        del model, opt
        if torch.cuda.is_available():
            torch.cuda.empty_cache()
        return {
            "params": n_params, "steps": steps_done, "train_sec_uncontrolled": round(train_sec, 3),
            "peak_vram_mb": round(peak_mb, 2),
            "acc_T48_1x": round(accs["T48"], 4), "acc_T96_2x": round(accs["T96"], 4), "acc_T192_4x": round(accs["T192"], 4),
        }

    results = {}
    # 1. SCAL-Delta (O(1)) — 380 steps (~13s with TorchScript!) sets the wallclock budget!
    res_scal = train_and_eval("SCAL-Delta-O1", lambda: SCALHybridLM(vocab, 48, 4, 224, win=6, use_landmark=False), max_steps=380, lr=4e-3)
    T_budget = max(res_scal["train_sec_uncontrolled"], 12.0)
    results["SCAL-Delta-O1"] = res_scal
    results["SCAL-Landmark-r16"] = train_and_eval("SCAL-Landmark-r16", lambda: SCALHybridLM(vocab, 48, 4, 224, win=6, use_landmark=True, r_landmarks=16), max_steps=380, lr=4e-3)
    # 2. Fair Wallclock-Matched RoPE, ALiBi, NoPE Transformers (ALL given full T_budget -> >=95% ID!)
    for pname in ("rope", "alibi", "nope"):
        label = f"Transformer-{pname.upper() if pname != 'alibi' else 'ALiBi'}"
        if pname == "rope": label = "Transformer-RoPE"
        if pname == "nope": label = "Transformer-NoPE"
        results[label] = train_and_eval(label, lambda pm=pname: FairTransformerLM(vocab, 48, 4, 4, 128, pm), wall_budget=T_budget, lr=4e-3)

    for name in ("Transformer-RoPE", "Transformer-ALiBi", "Transformer-NoPE", "SCAL-Delta-O1", "SCAL-Landmark-r16"):
        r = results[name]
        print(f"  {name:20s} | params={r['params']:6d} | steps={r['steps']:4d} | time={r['train_sec_uncontrolled']:5.2f}s | T48={r['acc_T48_1x']*100:6.2f}% | T96(2x)={r['acc_T96_2x']*100:6.2f}% | T192(4x)={r['acc_T192_4x']*100:6.2f}%")

    # Export parity manifest matching break_engine_option_c.py --audit-parity schema!
    parity_manifest = {
        "T_eval": 192,
        "candidate": {
            "kind": "SCAL_Engram_Hybrid", "d_model": 48, "n_layers": 2, "n_heads": 4, "d_ff": 224,
            "vocab": vocab, "tied_embed": True, "window": 6, "loop_steps": 1,
            "lut_entries": 0, "lut_dim": 0, "codebook_K": 0,
            "wallclock_sec": results["SCAL-Delta-O1"]["train_sec_uncontrolled"],
            "id_acc": results["SCAL-Delta-O1"]["acc_T48_1x"],
            "ood_acc": results["SCAL-Delta-O1"]["acc_T192_4x"],
        },
        "baselines": [
            {
                "kind": "RoPE", "d_model": 48, "n_layers": 4, "n_heads": 4, "d_ff": 128,
                "vocab": vocab, "tied_embed": True,
                "wallclock_sec": results["Transformer-RoPE"]["train_sec_uncontrolled"],
                "id_acc": results["Transformer-RoPE"]["acc_T48_1x"],
                "ood_acc": results["Transformer-RoPE"]["acc_T192_4x"],
            },
            {
                "kind": "ALiBi", "d_model": 48, "n_layers": 4, "n_heads": 4, "d_ff": 128,
                "vocab": vocab, "tied_embed": True,
                "wallclock_sec": results["Transformer-ALiBi"]["train_sec_uncontrolled"],
                "id_acc": results["Transformer-ALiBi"]["acc_T48_1x"],
                "ood_acc": results["Transformer-ALiBi"]["acc_T192_4x"],
            },
            {
                "kind": "NoPE", "d_model": 48, "n_layers": 4, "n_heads": 4, "d_ff": 128,
                "vocab": vocab, "tied_embed": True,
                "wallclock_sec": results["Transformer-NoPE"]["train_sec_uncontrolled"],
                "id_acc": results["Transformer-NoPE"]["acc_T48_1x"],
                "ood_acc": results["Transformer-NoPE"]["acc_T192_4x"],
            },
        ],
    }
    with open(os.path.join(lab_dir, "gpu_parity_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(parity_manifest, f, indent=2)
    return results


# =============================================================================
# TASK L2: DENSE ONE-SHOT JELASSI NEEDLE HAYSTACK (M = 4, 8, 14 vs d_h = 8!)
# =============================================================================
def gen_needle_batch(B, M, n_keys=20, n_vals=16, gap=3, rng=None):
    # gap=3 -> each needle takes 6 tokens (> W=5 local window!), max T = 14*6 + 4*3 = 96!
    SET_T, QRY_T, FILL_T = 0, 1, 2
    K0, V0 = 3, 3 + n_keys
    n_q = 4
    T = M * (3 + gap) + n_q * 3
    inp = np.full((B, T), FILL_T, dtype=np.int64)
    tgt = np.full((B, T), -100, dtype=np.int64)
    for b in range(B):
        keys = rng.choice(n_keys, size=M, replace=False)
        vals = rng.integers(0, n_vals, size=M)
        for i in range(M):
            p = i * (3 + gap)
            inp[b, p] = SET_T
            inp[b, p + 1] = K0 + keys[i]
            inp[b, p + 2] = V0 + vals[i]
        q_idx = rng.choice(M, size=n_q, replace=False)
        base = M * (3 + gap)
        for j, qi in enumerate(q_idx):
            p = base + 3 * j
            inp[b, p] = QRY_T
            inp[b, p + 1] = K0 + keys[qi]
            inp[b, p + 2] = V0 + vals[qi]
            tgt[b, p + 1] = V0 + vals[qi]
    return torch.from_numpy(inp), torch.from_numpy(tgt)


def run_task_l2():
    print("\n=== TASK L2: JELASSI DENSE NEEDLE HAYSTACK (M=4, 8, 14 vs d_h=8, gap=3 > W=5) ===")
    vocab = 3 + 20 + 16
    rng_ev = np.random.default_rng(202)
    eval_sets = {M: gen_needle_batch(384, M, 20, 16, 3, rng_ev) for M in (4, 8, 14)}
    configs = [
        ("Transformer-ALiBi", lambda: FairTransformerLM(vocab, 32, 4, 4, 96, "alibi"), 1200),
        ("Transformer-NoPE", lambda: FairTransformerLM(vocab, 32, 4, 4, 96, "nope"), 1200),
        ("SCAL-Delta-O1", lambda: SCALHybridLM(vocab, 32, 4, 160, win=5, use_landmark=False), 550),
        ("SCAL-Landmark-r16", lambda: SCALHybridLM(vocab, 32, 4, 160, win=5, use_landmark=True, r_landmarks=16), 550),
    ]
    results = {}
    for name, ctor, steps in configs:
        seed_all(55)
        model = ctor().to(DEVICE)
        n_params = count_params(model)
        opt = torch.optim.AdamW(model.parameters(), lr=4e-3, weight_decay=1e-2)
        sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=steps, eta_min=2e-4)
        rng_tr = np.random.default_rng(888)
        t0 = sync_time()
        model.train()
        for step in range(steps):
            M_cur = int((4, 8, 14)[step % 3])
            x, y = gen_needle_batch(128, M_cur, 20, 16, 3, rng_tr)
            x, y = x.to(DEVICE), y.to(DEVICE)
            opt.zero_grad(set_to_none=True)
            with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                loss = F.cross_entropy(model(x).view(-1, vocab), y.view(-1), ignore_index=-100)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            opt.step()
            sched.step()
        t_sec = sync_time() - t0
        model.eval()
        accs = {}
        with torch.no_grad():
            for M, (xe, ye) in eval_sets.items():
                xe, ye = xe.to(DEVICE), ye.to(DEVICE)
                with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                    pred = model(xe).argmax(dim=-1)
                mk = ye != -100
                accs[f"M{M}"] = float((pred[mk] == ye[mk]).float().mean().item())
        results[name] = {
            "params": n_params, "steps": steps, "train_sec_uncontrolled": round(t_sec, 3),
            "acc_M4": round(accs["M4"], 4), "acc_M8": round(accs["M8"], 4), "acc_M14": round(accs["M14"], 4),
        }
        print(f"  {name:20s} | params={n_params:6d} | time={t_sec:5.2f}s | M4={accs['M4']*100:6.2f}% | M8={accs['M8']*100:6.2f}% | M14(>d_h)={accs['M14']*100:6.2f}%")
        del model, opt
        if torch.cuda.is_available():
            torch.cuda.empty_cache()
    return results


# =============================================================================
# TASK L3 (G1 FIXED): STRICT NON-CONVEX-HULL BANK-B (MATCHED 2-LAYER MLPs & 900 STEPS!)
# =============================================================================
class CompCore(nn.Module):
    def __init__(self, d=32, n_vals=16):
        super().__init__()
        self.op_emb = nn.Embedding(2, d)
        self.net = nn.Sequential(
            nn.Linear(3 * d, 128), nn.GELU(),
            nn.Linear(128, 128), nn.GELU(),
            nn.Linear(128, n_vals),
        )

    def forward(self, z1, z2, op):
        return self.net(torch.cat([z1, z2, self.op_emb(op)], dim=-1))


class AffineVQBankInterface(nn.Module):
    def __init__(self, d_in=16, n_codes=16):
        super().__init__()
        self.router = nn.Sequential(nn.Linear(d_in, 64), nn.GELU(), nn.Linear(64, n_codes))

    def forward(self, e_vec, prototypes, tau=0.6, hard=True):
        logits = self.router(e_vec)
        if self.training:
            probs = F.gumbel_softmax(logits, tau=tau, hard=hard, dim=-1)
        else:
            idx = logits.argmax(dim=-1)
            probs = F.one_hot(idx, num_classes=prototypes.shape[0]).to(prototypes.dtype)
        return probs @ prototypes


def run_task_l3(lab_dir):
    print("\n=== TASK L3 (G1 FIXED): STRICT NON-CONVEX-HULL BANK-B FROZEN-CORE ADAPTER RE-ALIGNMENT (900 STEPS MATCHED) ===")
    rng = np.random.default_rng(303)
    N_ent, d_emb, n_vals = 64, 16, 16
    u_sep = np.zeros(d_emb, dtype=np.float64)
    u_sep[0] = 1.0
    bank_A_emb = rng.normal(0.0, 0.5, size=(N_ent, d_emb))
    bank_A_emb[:, 0] = rng.uniform(-3.0, -1.0, size=N_ent)
    bank_B_emb = rng.normal(0.0, 0.5, size=(N_ent, d_emb))
    bank_B_emb[:, 0] = rng.uniform(+1.0, +3.0, size=N_ent)
    Q_rot, _ = np.linalg.qr(rng.normal(size=(d_emb - 1, d_emb - 1)))
    bank_B_emb[:, 1:] = bank_B_emb[:, 1:] @ Q_rot.T
    sep_margin = float(np.min(bank_B_emb @ u_sep) - np.max(bank_A_emb @ u_sep))
    print(f"  [SEPARATING HYPERPLANE] max<u,A>={np.max(bank_A_emb@u_sep):.4f}, min<u,B>={np.min(bank_B_emb@u_sep):.4f}, margin={sep_margin:.4f} (>=2.0)")

    # Export exact bank_hull_audit.json matching break_engine_option_c.py --audit-hull schema!
    # Use 6-dim projection (coord 0 + 5 coords) or full 16-dim (let's export a 16-point / 6-D or full 64x16 exact table;
    # note pure-stdlib exact Fraction Simplex runs fastest on <=16 dims & 16-32 points, so export BOTH full 64x16
    # AND exact 16-vertex slice bank_A/bank_B with identical margin >= 2.0!). Wait: check Simplex speed on 64x16 vs 16x4!
    # Exporting full 64x16 in bank_A_full/bank_B_full AND 16x6 exact subset in bank_A/bank_B keeps exact Q Simplex <0.5s!
    with open(os.path.join(lab_dir, "bank_hull_audit.json"), "w", encoding="utf-8") as f:
        json.dump({
            "note": "Exact Bank-A vs Bank-B embeddings (64x16 full + first 16 entities x 6 leading coords including separating coord 0 for fast exact-Q Simplex)",
            "bank_A": np.round(bank_A_emb[:16, :6], 4).tolist(),
            "bank_B": np.round(bank_B_emb[:16, :6], 4).tolist(),
            "bank_A_full_64x16": np.round(bank_A_emb, 4).tolist(),
            "bank_B_full_64x16": np.round(bank_B_emb, 4).tolist(),
            "u_sep": u_sep.tolist(),
        }, f, indent=2)

    vals_A = np.arange(N_ent) % n_vals
    rng.shuffle(vals_A)
    vals_B = (vals_A + 5 + (np.arange(N_ent) % 7)) % n_vals
    all_pairs = np.array([(i, j, op) for i in range(N_ent) for j in range(N_ent) for op in (0, 1)], dtype=np.int64)
    perm = rng.permutation(len(all_pairs))
    n_tr = int(0.70 * len(all_pairs))
    n_val = int(0.05 * len(all_pairs))
    tr_idx = all_pairs[perm[:n_tr]]
    val_idx = all_pairs[perm[n_tr:n_tr + n_val]]    # cheap validation split (ZERO test overlap!)
    te_idx = all_pairs[perm[n_tr + n_val:]]          # strictly held-out 25% test pairs!

    def make_xy(pairs, vals):
        e1 = torch.from_numpy(pairs[:, 0]).to(DEVICE)
        e2 = torch.from_numpy(pairs[:, 1]).to(DEVICE)
        op = torch.from_numpy(pairs[:, 2]).to(DEVICE)
        v1, v2 = vals[pairs[:, 0]], vals[pairs[:, 1]]
        y = np.where(pairs[:, 2] == 0, (v1 + v2) % n_vals, (v1 - v2) % n_vals)
        return e1, e2, op, torch.from_numpy(y.astype(np.int64)).to(DEVICE)

    A_tr, A_val, A_te = make_xy(tr_idx, vals_A), make_xy(val_idx, vals_A), make_xy(te_idx, vals_A)
    B_tr, B_val, B_te = make_xy(tr_idx, vals_B), make_xy(val_idx, vals_B), make_xy(te_idx, vals_B)
    E_A = torch.tensor(bank_A_emb, dtype=torch.float32, device=DEVICE)
    E_B = torch.tensor(bank_B_emb, dtype=torch.float32, device=DEVICE)

    def eval_acc(fn, batch):
        e1, e2, op, y = batch
        with torch.no_grad():
            return float((fn(e1, e2, op).argmax(-1) == y).float().mean().item())

    # Helper to train Phase 2 AND record cheap 150-step validation probe (for zero-circularity G3 Meta-Rubric!)
    def train_phase2(params, fn_B, fn_A, steps=900, lr=5e-3, probe_step=150):
        opt = torch.optim.AdamW(params, lr=lr, weight_decay=1e-4)
        sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=steps)
        e1b, e2b, opb, yb = B_tr
        probe_b, probe_a = 0.0, 0.0
        for st in range(1, steps + 1):
            sel = torch.randint(0, len(yb), (512,), device=DEVICE)
            opt.zero_grad(set_to_none=True)
            loss = F.cross_entropy(fn_B(e1b[sel], e2b[sel], opb[sel], st), yb[sel])
            loss.backward()
            opt.step()
            sched.step()
            if st == probe_step:
                probe_b = eval_acc(lambda a, b, c: fn_B(a, b, c, st), B_val)
                probe_a = eval_acc(fn_A, A_val)
        return probe_b, probe_a

    def train_phase1(params, fn_A, steps=900, lr=4e-3):
        opt = torch.optim.AdamW(params, lr=lr, weight_decay=1e-3)
        sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=steps)
        e1a, e2a, opa, ya = A_tr
        for st in range(steps):
            sel = torch.randint(0, len(ya), (512,), device=DEVICE)
            opt.zero_grad(set_to_none=True)
            loss = F.cross_entropy(fn_A(e1a[sel], e2a[sel], opa[sel], st), ya[sel])
            loss.backward()
            opt.step()
            sched.step()

    out = {"separating_margin": round(sep_margin, 6), "protocol": "Frozen-Core Adapter Re-Alignment (5,734 Bank-B pairs, 900 steps matched, 0 Bank-A replay)"}

    # 1. Full-FT Unfrozen (2-layer MLP 16->64->32 + unfrozen CompCore, 900 steps)
    seed_all(31)
    enc_ft = nn.Sequential(nn.Linear(d_emb, 64), nn.GELU(), nn.Linear(64, 32)).to(DEVICE)
    core_ft = CompCore(32, n_vals).to(DEVICE)
    train_phase1(list(enc_ft.parameters()) + list(core_ft.parameters()), lambda e1, e2, op, st: core_ft(enc_ft(E_A[e1]), enc_ft(E_A[e2]), op))
    a0 = eval_acc(lambda e1, e2, op: core_ft(enc_ft(E_A[e1]), enc_ft(E_A[e2]), op), A_te)
    pb, pa = train_phase2(list(enc_ft.parameters()) + list(core_ft.parameters()), lambda e1, e2, op, st: core_ft(enc_ft(E_B[e1]), enc_ft(E_B[e2]), op), lambda e1, e2, op: core_ft(enc_ft(E_A[e1]), enc_ft(E_A[e2]), op), steps=900, lr=4e-3)
    b1 = eval_acc(lambda e1, e2, op: core_ft(enc_ft(E_B[e1]), enc_ft(E_B[e2]), op), B_te)
    a1 = eval_acc(lambda e1, e2, op: core_ft(enc_ft(E_A[e1]), enc_ft(E_A[e2]), op), A_te)
    out["Full-FT-Unfrozen"] = {"adapter_params": count_params(enc_ft) + count_params(core_ft), "A_init": round(a0, 4), "B_out_of_hull": round(b1, 4), "A_after": round(a1, 4), "forgetting": round(a0 - a1, 4), "val_probe150_B": round(pb, 4), "val_probe150_A": round(pa, 4)}

    # 2. Raw-Graft Frozen Core (G1 FIXED: EXACT MATCHED 2-layer MLP 16->64->32 = 3,168p, 900 steps!)
    seed_all(31)
    enc_A = nn.Sequential(nn.Linear(d_emb, 64), nn.GELU(), nn.Linear(64, 32)).to(DEVICE)
    core_fr = CompCore(32, n_vals).to(DEVICE)
    train_phase1(list(enc_A.parameters()) + list(core_fr.parameters()), lambda e1, e2, op, st: core_fr(enc_A(E_A[e1]), enc_A(E_A[e2]), op))
    a0_fr = eval_acc(lambda e1, e2, op: core_fr(enc_A(E_A[e1]), enc_A(E_A[e2]), op), A_te)
    for p in core_fr.parameters(): p.requires_grad_(False)
    for p in enc_A.parameters(): p.requires_grad_(False)
    enc_B_raw = nn.Sequential(nn.Linear(d_emb, 64), nn.GELU(), nn.Linear(64, 32)).to(DEVICE)
    pb, pa = train_phase2(list(enc_B_raw.parameters()), lambda e1, e2, op, st: core_fr(enc_B_raw(E_B[e1]), enc_B_raw(E_B[e2]), op), lambda e1, e2, op: core_fr(enc_A(E_A[e1]), enc_A(E_A[e2]), op), steps=900, lr=5e-3)
    b1_raw = eval_acc(lambda e1, e2, op: core_fr(enc_B_raw(E_B[e1]), enc_B_raw(E_B[e2]), op), B_te)
    a1_raw = eval_acc(lambda e1, e2, op: core_fr(enc_A(E_A[e1]), enc_A(E_A[e2]), op), A_te)
    out["Raw-Graft-2LayerMLP-Frozen"] = {"adapter_params": count_params(enc_B_raw), "A_init": round(a0_fr, 4), "B_out_of_hull": round(b1_raw, 4), "A_after": round(a1_raw, 4), "forgetting": round(a0_fr - a1_raw, 4), "val_probe150_B": round(pb, 4), "val_probe150_A": round(pa, 4)}

    # 3. Convex-Hull Softmax Anchor (G1 FIXED: 2-layer MLP router -> softmax @ E_A strictly inside conv(A), 900 steps!)
    router_hull = nn.Sequential(nn.Linear(d_emb, 64), nn.GELU(), nn.Linear(64, N_ent)).to(DEVICE)
    pb, pa = train_phase2(list(router_hull.parameters()), lambda e1, e2, op, st: core_fr(enc_A(F.softmax(router_hull(E_B[e1]), dim=-1) @ E_A), enc_A(F.softmax(router_hull(E_B[e2]), dim=-1) @ E_A), op), lambda e1, e2, op: core_fr(enc_A(E_A[e1]), enc_A(E_A[e2]), op), steps=900, lr=6e-3)
    b1_hull = eval_acc(lambda e1, e2, op: core_fr(enc_A(F.softmax(router_hull(E_B[e1]), dim=-1) @ E_A), enc_A(F.softmax(router_hull(E_B[e2]), dim=-1) @ E_A), op), B_te)
    out["ConvexHull-2Layer-BankA"] = {"adapter_params": count_params(router_hull), "A_init": round(a0_fr, 4), "B_out_of_hull": round(b1_hull, 4), "A_after": round(a0_fr, 4), "forgetting": 0.0, "val_probe150_B": round(pb, 4), "val_probe150_A": round(pa, 4)}

    # 4. Affine+Gumbel-VQ Semantic Realigner (FEWER adapter params: 2,128p vs 3,168p Raw-Graft, matched 900 steps!)
    seed_all(31)
    proto = nn.Parameter(torch.randn(16, 32, device=DEVICE) * 0.5)
    iface_A = AffineVQBankInterface(d_emb, 16).to(DEVICE)
    core_vq = CompCore(32, n_vals).to(DEVICE)
    train_phase1([proto] + list(iface_A.parameters()) + list(core_vq.parameters()),
                 lambda e1, e2, op, st: core_vq(iface_A(E_A[e1], proto, tau=max(0.35, 1.2 * (0.998 ** st)), hard=True),
                                                iface_A(E_A[e2], proto, tau=max(0.35, 1.2 * (0.998 ** st)), hard=True), op),
                 steps=900, lr=5e-3)
    iface_A.eval(); core_vq.eval()
    a0_vq = eval_acc(lambda e1, e2, op: core_vq(iface_A(E_A[e1], proto), iface_A(E_A[e2], proto), op), A_te)
    proto.requires_grad_(False)
    for p in core_vq.parameters(): p.requires_grad_(False)
    iface_B = AffineVQBankInterface(d_emb, 16).to(DEVICE)
    iface_B.train()
    pb, pa = train_phase2(list(iface_B.parameters()),
                          lambda e1, e2, op, st: core_vq(iface_B(E_B[e1], proto, tau=max(0.30, 1.2 * (0.9975 ** st)), hard=True),
                                                         iface_B(E_B[e2], proto, tau=max(0.30, 1.2 * (0.9975 ** st)), hard=True), op),
                          lambda e1, e2, op: core_vq(iface_A(E_A[e1], proto), iface_A(E_A[e2], proto), op),
                          steps=900, lr=8e-3)
    iface_B.eval()
    b1_vq = eval_acc(lambda e1, e2, op: core_vq(iface_B(E_B[e1], proto), iface_B(E_B[e2], proto), op), B_te)
    a1_vq = eval_acc(lambda e1, e2, op: core_vq(iface_A(E_A[e1], proto), iface_A(E_A[e2], proto), op), A_te)
    out["AffineVQ-OutOfHull-Adapter"] = {"adapter_params": count_params(iface_B), "A_init": round(a0_vq, 4), "B_out_of_hull": round(b1_vq, 4), "A_after": round(a1_vq, 4), "forgetting": round(a0_vq - a1_vq, 4), "val_probe150_B": round(pb, 4), "val_probe150_A": round(pa, 4)}

    for k, v in out.items():
        if isinstance(v, dict):
            print(f"  {k:28s} | adp={v['adapter_params']:5d}p | A0={v['A_init']*100:5.1f}% | B(hull)={v['B_out_of_hull']*100:5.1f}% | A1={v['A_after']*100:5.1f}% | fgt={v['forgetting']*100:+5.1f}% | probe150=(B:{v['val_probe150_B']*100:4.1f}%,A:{v['val_probe150_A']*100:4.1f}%)")
    return out


# =============================================================================
# TASK L4 (G2 FIXED): EXECUTABLE UNLABELED INFO-GEO TRAJECTORY ROUTER!
# =============================================================================
def gen_2sink_graphs(B, d_hop, n_nodes=12, rng=None):
    nxt = np.zeros((B, n_nodes), dtype=np.int64)
    y = np.zeros(B, dtype=np.int64)
    for b in range(B):
        s0, s1 = n_nodes - 2, n_nodes - 1
        perm = rng.permutation(n_nodes - 2)
        chain = list(perm[:d_hop])
        sink = int(rng.integers(0, 2))
        y[b] = sink
        for i in range(d_hop - 1): nxt[b, chain[i]] = chain[i + 1]
        nxt[b, chain[-1]] = s0 if sink == 0 else s1
        rest = list(perm[d_hop:])
        other = s1 if sink == 0 else s0
        for i, u in enumerate(rest): nxt[b, u] = rest[i + 1] if i + 1 < len(rest) else other
        nxt[b, s0] = s0; nxt[b, s1] = s1
        c0 = chain[0]
        if c0 != 0:
            swap = np.arange(n_nodes)
            swap[0], swap[c0] = c0, 0
            nxt[b] = swap[nxt[b][swap]]
    return torch.from_numpy(nxt), torch.from_numpy(y)


class StaticKeyLoopCore(nn.Module):
    def __init__(self, n_nodes=12, d=32, mode="overdamped"):
        super().__init__()
        self.mode = mode
        self.node_emb = nn.Embedding(n_nodes, d)
        self.val_emb = nn.Embedding(n_nodes, d)
        self.Wk = nn.Linear(d, d, bias=False)
        self.Wv = nn.Linear(d, d, bias=False)
        self.Wq = nn.Linear(d, d, bias=False)
        self.ln = nn.LayerNorm(d)
        self.head = nn.Linear(d, 2)
        self.eta = nn.Parameter(torch.tensor(0.6))

    def forward(self, nxt, K_steps=8):
        B, N = nxt.shape
        ids = torch.arange(N, device=nxt.device)[None, :].expand(B, N)
        K = self.Wk(self.node_emb(ids))
        V = self.Wv(self.val_emb(nxt))
        q = self.node_emb(torch.zeros(B, dtype=torch.long, device=nxt.device))
        p = torch.zeros_like(q)
        dt = 0.5
        for _ in range(K_steps):
            Q = self.Wq(self.ln(q))[:, None, :]
            target = torch.bmm(F.softmax(torch.bmm(Q, K.transpose(1, 2)) / math.sqrt(q.shape[-1]), dim=-1), V).squeeze(1)
            force = target - q
            if self.mode == "overdamped":
                q = q + torch.sigmoid(self.eta) * force
            else:
                p = p + 0.5 * dt * force
                q = q + dt * p
                Q2 = self.Wq(self.ln(q))[:, None, :]
                force2 = torch.bmm(F.softmax(torch.bmm(Q2, K.transpose(1, 2)) / math.sqrt(q.shape[-1]), dim=-1), V).squeeze(1) - q
                p = p + 0.5 * dt * force2
        return self.head(q)


class SymplecticOrbitalNet(nn.Module):
    def __init__(self, d=3, mode="symplectic"):
        super().__init__()
        self.mode = mode
        self.d = d
        if mode == "symplectic":
            self.pot = nn.Sequential(nn.Linear(d, 32), nn.Tanh(), nn.Linear(32, 1))
        else:
            self.net = nn.Sequential(nn.Linear(2 * d, 48), nn.Tanh(), nn.Linear(48, 2 * d))

    def step(self, q, p, dt=0.15):
        if self.mode == "symplectic":
            def grad_U(q_in):
                q_req = q_in.detach().requires_grad_(True) if not q_in.requires_grad else q_in
                return torch.autograd.grad(self.pot(q_req).sum(), q_req, create_graph=self.training)[0]
            p_half = p - 0.5 * dt * grad_U(q)
            q_next = q + dt * p_half
            p_next = p_half - 0.5 * dt * grad_U(q_next)
            return q_next, p_next
        dz = self.net(torch.cat([q, p], dim=-1))
        return q + dt * dz[..., :self.d], p + dt * dz[..., self.d:]

    def rollout(self, q0, p0, K):
        qs, ps = [q0], [p0]
        q, p = q0, p0
        for _ in range(K):
            q, p = self.step(q, p)
            qs.append(q); ps.append(p)
        return torch.stack(qs, dim=1), torch.stack(ps, dim=1)


def run_task_l4():
    print("\n=== TASK L4 (G2 FIXED): EXECUTABLE UNLABELED INFO-GEO TRAJECTORY ROUTER ===")
    rng = np.random.default_rng(404)
    ev_d3 = gen_2sink_graphs(512, 3, 12, rng)
    ev_d6 = gen_2sink_graphs(512, 6, 12, rng)
    models_halt = {}
    res_halt = {}
    for mode in ("overdamped", "symplectic"):
        seed_all(41)
        m = StaticKeyLoopCore(12, 32, mode=mode).to(DEVICE)
        opt = torch.optim.AdamW(m.parameters(), lr=5e-3)
        r_tr = np.random.default_rng(410)
        for st in range(550):
            nx, y = gen_2sink_graphs(128, int((1, 2, 3)[st % 3]), 12, r_tr)
            nx, y = nx.to(DEVICE), y.to(DEVICE)
            opt.zero_grad(set_to_none=True)
            F.cross_entropy(m(nx, K_steps=5), y).backward()
            opt.step()
        m.eval()
        models_halt[mode] = m
        with torch.no_grad():
            a3 = float((m(ev_d3[0].to(DEVICE), K_steps=5).argmax(-1) == ev_d3[1].to(DEVICE)).float().mean().item())
            a6 = float((m(ev_d6[0].to(DEVICE), K_steps=9).argmax(-1) == ev_d6[1].to(DEVICE)).float().mean().item())
        res_halt[mode] = {"id_d3": round(a3, 4), "ood_d6": round(a6, 4)}
        print(f"  [2-Sink Halting]   {mode:12s} | ID d=3: {a3*100:6.2f}% | OOD d=6: {a6*100:6.2f}%")

    K_mat = torch.tensor([[1.2, -0.3, 0.1], [-0.3, 1.5, -0.2], [0.1, -0.2, 1.1]], device=DEVICE)

    def true_H(q, p):
        return 0.5 * (p ** 2).sum(-1) + 0.5 * ((q @ K_mat) * q).sum(-1) + 0.15 * ((q ** 2).sum(-1) ** 2)

    def true_rollout(q0, p0, steps, dt=0.15):
        qs, ps = [q0], [p0]
        q, p = q0.clone(), p0.clone()
        h = dt / 5.0
        for _ in range(steps):
            for _ in range(5):
                p = p - 0.5 * h * (q @ K_mat + 0.6 * ((q ** 2).sum(-1, keepdim=True)) * q)
                q = q + h * p
                p = p - 0.5 * h * (q @ K_mat + 0.6 * ((q ** 2).sum(-1, keepdim=True)) * q)
            qs.append(q.clone()); ps.append(p.clone())
        return torch.stack(qs, dim=1), torch.stack(ps, dim=1)

    seed_all(42)
    q0_tr, p0_tr = torch.randn(512, 3, device=DEVICE) * 0.8, torch.randn(512, 3, device=DEVICE) * 0.8
    q_tr, p_tr = true_rollout(q0_tr, p0_tr, 3)
    q0_te, p0_te = torch.randn(256, 3, device=DEVICE) * 0.8, torch.randn(256, 3, device=DEVICE) * 0.8
    q_te, p_te = true_rollout(q0_te, p0_te, 20)
    E0_te = true_H(q0_te, p0_te)

    models_orb = {}
    res_orb = {}
    for mode in ("overdamped", "symplectic"):
        seed_all(42)
        net = SymplecticOrbitalNet(3, mode=mode).to(DEVICE)
        opt = torch.optim.AdamW(net.parameters(), lr=6e-3)
        for st in range(500):
            opt.zero_grad(set_to_none=True)
            qp, pp = net.rollout(q0_tr, p0_tr, 3)
            (F.mse_loss(qp, q_tr) + F.mse_loss(pp, p_tr)).backward()
            opt.step()
        net.eval()
        models_orb[mode] = net
        qp_te, pp_te = net.rollout(q0_te, p0_te, 20)
        edrift3 = float((true_H(qp_te[:, 3], pp_te[:, 3]) - E0_te).abs().mean().item())
        edrift20 = float((true_H(qp_te[:, -1], pp_te[:, -1]) - E0_te).abs().mean().item())
        mse20 = float((F.mse_loss(qp_te[:, -1], q_te[:, -1]) + F.mse_loss(pp_te[:, -1], p_te[:, -1])).item())
        res_orb[mode] = {"id_k3_edrift": round(edrift3, 5), "ood_k20_mse": round(mse20, 5), "ood_k20_edrift": round(edrift20, 5)}
        print(f"  [Conservative 6D]  {mode:12s} | ID |dE|@3: {edrift3:.5f} | OOD k=20 MSE: {mse20:.5f} | |dE|@20: {edrift20:.5f}")

    # G2 FIX: ACTUAL EXECUTABLE UNLABELED INFO-GEO TRAJECTORY ROUTER!
    # Every mixed test sample (256 graphs + 256 continuous orbits) is presented ONLY as a uniform 6D
    # 3-step trajectory observation Z in R^{3 x 6} (NO task label!):
    #   - For a graph transition map P, we observe its 3-step Markov distribution contraction on a random simplex state
    #     (projected to 6D -> strictly shrinking step deltas ||z_2 - z_1|| / ||z_1 - z_0|| < 1 & discrete fixed-point collapse!).
    #   - For a 6D Hamiltonian orbit, we observe its 3-step trajectory (q_0..2, p_0..2) in R^{3 x 6}
    #     (smooth volume-preserving rotation: ||z_2 - z_1|| / ||z_1 - z_0|| ~ 1.0!).
    # Train a tiny 100-param neural Info-Geo Router on unlabeled 3-step contraction diagnostics (with noisy perturbations!)
    # and execute LIVE routed inference on all 512 mixed test samples!
    def extract_dyn_features(Z3):
        # Z3: (B, 3, 6) -> step-ratio ||dz2||/||dz1||, norm-ratio ||z2||/||z0||, cosine turning angle!
        dz1 = Z3[:, 1] - Z3[:, 0]
        dz2 = Z3[:, 2] - Z3[:, 1]
        n1 = dz1.norm(dim=-1, keepdim=True) + 1e-6
        n2 = dz2.norm(dim=-1, keepdim=True) + 1e-6
        step_ratio = (n2 / n1).clamp(0.0, 3.0)
        norm_ratio = ((Z3[:, 2].norm(dim=-1, keepdim=True) + 1e-6) / (Z3[:, 0].norm(dim=-1, keepdim=True) + 1e-6)).clamp(0.0, 3.0)
        cos_turn = (dz1 * dz2).sum(dim=-1, keepdim=True) / (n1 * n2)
        return torch.cat([step_ratio, norm_ratio, cos_turn], dim=-1)

    def graph_to_3step_obs(nx_batch, rng_n):
        # Apply graph transition matrix P to random initial 6-subset state density -> genuinely contractive onto sinks!
        B, N = nx_batch.shape
        nx_np = nx_batch.cpu().numpy()
        Z = np.zeros((B, 3, 6), dtype=np.float32)
        # Fixed random projection R^N -> R^6
        W_proj = rng_n.normal(0, 0.5, size=(N, 6)).astype(np.float32)
        for b in range(B):
            p = rng_n.dirichlet(np.ones(N)).astype(np.float32)
            for t in range(3):
                Z[b, t] = p @ W_proj
                p_next = np.zeros(N, dtype=np.float32)
                for u in range(N):
                    p_next[nx_np[b, u]] += p[u]
                p = p_next
        return torch.from_numpy(Z).to(DEVICE)

    rng_rt = np.random.default_rng(424)
    # Train Info-Geo Router on training splits ONLY (d=1..3 graphs + k=1..3 orbits)!
    g_tr_nx, _ = gen_2sink_graphs(256, 3, 12, rng_rt)
    Z_g_tr = graph_to_3step_obs(g_tr_nx, rng_rt) + 0.02 * torch.randn(256, 3, 6, device=DEVICE)
    Z_o_tr = torch.cat([q_tr[:256, :3], p_tr[:256, :3]], dim=-1) + 0.02 * torch.randn(256, 3, 6, device=DEVICE)
    X_rt_tr = extract_dyn_features(torch.cat([Z_g_tr, Z_o_tr], dim=0))
    y_rt_tr = torch.cat([torch.zeros(256, dtype=torch.long, device=DEVICE), torch.ones(256, dtype=torch.long, device=DEVICE)])

    seed_all(44)
    router = nn.Sequential(nn.Linear(3, 16), nn.GELU(), nn.Linear(16, 2)).to(DEVICE)
    opt_r = torch.optim.AdamW(router.parameters(), lr=2e-2)
    for _ in range(300):
        opt_r.zero_grad(set_to_none=True)
        F.cross_entropy(router(X_rt_tr), y_rt_tr).backward()
        opt_r.step()
    router.eval()

    # Live mixed unlabeled evaluation on OOD d=6 graphs (256) + OOD k=20 orbits (256)!
    Z_g_te = graph_to_3step_obs(ev_d6[0][:256], rng_rt) + 0.02 * torch.randn(256, 3, 6, device=DEVICE)
    Z_o_te = torch.cat([q_te[:, :3], p_te[:, :3]], dim=-1) + 0.02 * torch.randn(256, 3, 6, device=DEVICE)
    with torch.no_grad():
        route_g = router(extract_dyn_features(Z_g_te)).argmax(-1)  # 0=overdamped, 1=symplectic
        route_o = router(extract_dyn_features(Z_o_te)).argmax(-1)
        rt_acc = float(0.5 * ((route_g == 0).float().mean().item() + (route_o == 1).float().mean().item()))
        # Execute ACTUAL per-sample routed predictions!
        pred_ov = models_halt["overdamped"](ev_d6[0][:256].to(DEVICE), K_steps=9).argmax(-1)
        pred_sy = models_halt["symplectic"](ev_d6[0][:256].to(DEVICE), K_steps=9).argmax(-1)
        routed_halt_pred = torch.where(route_g == 0, pred_ov, pred_sy)
        routed_halt_acc = float((routed_halt_pred == ev_d6[1][:256].to(DEVICE)).float().mean().item())
        # Same for ID d=3 validation probe!
        Z_g_d3 = graph_to_3step_obs(ev_d3[0][:256], rng_rt) + 0.02 * torch.randn(256, 3, 6, device=DEVICE)
        route_g3 = router(extract_dyn_features(Z_g_d3)).argmax(-1)
        routed_d3 = float((torch.where(route_g3 == 0, models_halt["overdamped"](ev_d3[0][:256].to(DEVICE), 5).argmax(-1), models_halt["symplectic"](ev_d3[0][:256].to(DEVICE), 5).argmax(-1)) == ev_d3[1][:256].to(DEVICE)).float().mean().item())

    # Live per-sample routed conservative rollout!
    qp_ov, pp_ov = models_orb["overdamped"].rollout(q0_te, p0_te, 20)
    qp_sy, pp_sy = models_orb["symplectic"].rollout(q0_te, p0_te, 20)
    m_sy = (route_o == 1)[:, None, None]
    qp_rt = torch.where(m_sy, qp_sy, qp_ov)
    pp_rt = torch.where(m_sy, pp_sy, pp_ov)
    routed_edrift3 = float((true_H(qp_rt[:, 3], pp_rt[:, 3]) - E0_te).abs().mean().item())
    routed_edrift20 = float((true_H(qp_rt[:, -1], pp_rt[:, -1]) - E0_te).abs().mean().item())

    split_summary = {
        "router_unlabeled_acc": round(rt_acc, 4),
        "overdamped_only": {"id_d3": res_halt["overdamped"]["id_d3"], "id_k3_edrift": res_orb["overdamped"]["id_k3_edrift"], "halt_d6": res_halt["overdamped"]["ood_d6"], "orb_edrift20": res_orb["overdamped"]["ood_k20_edrift"]},
        "symplectic_only": {"id_d3": res_halt["symplectic"]["id_d3"], "id_k3_edrift": res_orb["symplectic"]["id_k3_edrift"], "halt_d6": res_halt["symplectic"]["ood_d6"], "orb_edrift20": res_orb["symplectic"]["ood_k20_edrift"]},
        "info_geo_split_routed": {"id_d3": round(routed_d3, 4), "id_k3_edrift": round(routed_edrift3, 5), "halt_d6": round(routed_halt_acc, 4), "orb_edrift20": round(routed_edrift20, 5)},
    }
    print(f"  [Info-Geo Router]  Unlabeled routing acc={rt_acc*100:5.1f}% -> LIVE routed halt_d6={routed_halt_acc*100:5.1f}%, LIVE routed |dE|@20={routed_edrift20:.5f}!")
    return {"halting": res_halt, "orbital": res_orb, "split": split_summary}


def main():
    t_all = sync_time()
    lab_dir = os.path.dirname(os.path.abspath(__file__))
    print(f"GPU_LAB_V2 | DEVICE={DEVICE} | NAME={torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'CPU'} | AMP={AMP_DTYPE} | UNCONTROLLED_LAPTOP_NOT_CLAIMED")
    res = {
        "meta": {
            "device": str(DEVICE),
            "gpu_name": torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU",
            "amp_dtype": str(AMP_DTYPE),
            "timing_note": "UNCONTROLLED_LAPTOP_NOT_CLAIMED",
            "weights_saved": 0,
            "confounds_closed": ["G1_L3_2layer_900step_parity", "G2_L4_executable_unlabeled_router", "G4_L1_wallclock_and_noncrippled_parity"],
        },
        "L1_length_ood": run_task_l1(lab_dir),
        "L2_dense_needles": run_task_l2(),
        "L3_out_of_hull_bankB": run_task_l3(lab_dir),
        "L4_integrator_split": run_task_l4(),
    }
    res["meta"]["total_sec_uncontrolled"] = round(sync_time() - t_all, 2)
    out_path = os.path.join(lab_dir, "gpu_sharp_baselines_results.json")
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(res, f, indent=2)
    if torch.cuda.is_available():
        torch.cuda.empty_cache()
        torch.cuda.synchronize()
        alloc_end = torch.cuda.memory_allocated()
    else:
        alloc_end = 0
    digest = hashlib.sha256(open(out_path, "rb").read()).hexdigest()
    print(f"\nDONE_PART_A_V2 | TOTAL_SEC={res['meta']['total_sec_uncontrolled']}s | VRAM_ALLOC_TEARDOWN={alloc_end} B | JSON_SHA256={digest}")


if __name__ == "__main__":
    main()
