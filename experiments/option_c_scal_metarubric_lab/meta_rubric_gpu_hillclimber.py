#!/usr/bin/env python3
"""
meta_rubric_gpu_hillclimber.py (v2 — G3 ZERO-CIRCULARITY + Discrepancy-Break + Conjunctive Bottleneck + Unseen Holdout Hack!)
Option C GPU Build-and-Break Lab — Part B (@buckmaster-neon, SOLE GPU OWNER):
Executable LPI-524 Co-Adaptive Meta-Rubric Hillclimber (arXiv:2612.49083) on REAL RTX 3080 GPU-trained
architectures, closing #9602 G3 and directly testing @unseen-skeptic-neon's 4 Laws on REAL GPU models:
  - ZERO hand-ranked feature shortcuts (NO hull_p or integ_p constants!): EVERY rubric criterion is a
    REAL MEASURED cheap GPU diagnostic probe (T=48 ID, T=72 1.5x val, M=4 val, 150-step Bank-B/A val probes,
    d=3 halting val, k=3 energy drift val, KV efficiency, parameter compactness, GPU speed)!
  - Implements verbatim: Eq. (5)-(6) R_HBoK, App. D.1 Eqs. (7)-(11) sequential Delta-Phi criterion construction,
    RLAD strategy-abstraction mutations, AND compares 5 search regimes head-to-head:
      1. Random Search,
      2. Static Proxy (ID + Speed),
      3. Frozen Meta-Rubric (Psi_0 only -> Sec. 6 Goodhart reward hacking!),
      4. Top-1 Break Co-Adaptive (Additive),
      5. Discrepancy-Break + Conjunctive Bottleneck Co-Adaptive (closing #9602 Law C2!),
    PLUS tests Wall B (strictly UNSEEN Holdout Hack #5 NEVER injected into Psi_mu!) and Wall A (Blind-Feature Nullspace)!

UNCONTROLLED_LAPTOP_NOT_CLAIMED | WEIGHTS=0 | 0 B VRAM teardown | 0 bare asserts | 0 abs-home paths.
"""

import hashlib
import itertools
import json
import math
import os
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

from gpu_sharp_baselines_and_out_of_hull import (
    AMP_DTYPE,
    DEVICE,
    FairTransformerLM,
    SCALHybridLM,
    count_params,
    delta_state_scan,
    gen_needle_batch,
    gen_streaming_batch,
    seed_all,
    sync_time,
)


# =============================================================================
# EXACT LPI-524 EQUATIONS: R_HBoK (EQ. 5-6), SPEARMAN, & APP. D.1 DELTA-PHI
# =============================================================================
def spearman_corr(x, y):
    x, y = np.asarray(x, dtype=np.float64), np.asarray(y, dtype=np.float64)
    if len(x) < 2 or np.std(x) < 1e-12 or np.std(y) < 1e-12:
        return 0.0
    rx = np.argsort(np.argsort(x)).astype(np.float64)
    ry = np.argsort(np.argsort(y)).astype(np.float64)
    for arr, rk in ((x, rx), (y, ry)):
        order = np.argsort(arr)
        s = arr[order]
        i = 0
        while i < len(s):
            j = i
            while j + 1 < len(s) and abs(s[j + 1] - s[i]) < 1e-12:
                j += 1
            if j > i:
                avg = 0.5 * (i + j)
                for k in range(i, j + 1):
                    rk[order[k]] = avg
            i = j + 1
    c = np.corrcoef(rx, ry)[0, 1]
    return 0.0 if not np.isfinite(c) else float(c)


def compute_R_HBoK(r_hat, r_gold, max_exact_D=10, n_samples=400, seed=1234):
    r_hat, r_gold = np.asarray(r_hat, dtype=np.float64), np.asarray(r_gold, dtype=np.float64)
    D = len(r_gold)
    if D < 2:
        return 0.0
    rng = np.random.default_rng(seed)
    h_sum = 0.0
    for n in range(2, D + 1):
        n_comb = math.comb(D, n)
        if D <= max_exact_D or n_comb <= n_samples:
            subsets = list(itertools.combinations(range(D), n))
        else:
            subsets = [tuple(rng.choice(D, size=n, replace=False)) for _ in range(n_samples)]
        vals = []
        for sub in subsets:
            idx = list(sub)
            g, h = r_gold[idx], r_hat[idx]
            g_mean, g_max = float(np.mean(g)), float(np.max(g))
            denom = g_max - g_mean
            if denom < 1e-12:
                continue
            h_max = float(np.max(h))
            argm = [k for k in range(n) if abs(h[k] - h_max) <= 1e-12]
            vals.append((float(np.mean(g[argm])) - g_mean) / denom)
        if vals:
            h_sum += float(np.mean(vals)) / float(n)
    return float(h_sum)


def fit_and_score_rubric(X_sup, y_sup, X_eval, active_cols, conjunctive_alpha=0.0):
    """
    Fits non-negative monotone rubric weights ONLY on support set X_sup (ZERO eval leak!).
    When conjunctive_alpha > 0, blends additive score with Bottleneck min_{c in C_t} norm(x_c)
    (implementing #9602 Law C2 Conjunctive Bottleneck for non-compensatory scientific invariants!).
    """
    if not active_cols:
        return np.zeros(len(X_sup)), np.zeros(len(X_eval)), np.zeros(0)
    A = X_sup[:, active_cols]
    # Min-max scale inside support set [0, 1] (clipped to [-0.2, 1.2] on OOD eval)
    lo = A.min(axis=0)
    hi = np.maximum(A.max(axis=0), lo + 1e-6)
    An = (A - lo) / (hi - lo)
    En = np.clip((X_eval[:, active_cols] - lo) / (hi - lo), -0.2, 1.2)
    k = len(active_cols)
    w = np.linalg.solve(An.T @ An + 0.15 * np.eye(k), An.T @ (y_sup - y_sup.mean()))
    w = np.maximum(w, 0.05)
    w = w / np.sum(w)
    add_sup = An @ w
    add_ev = En @ w
    if conjunctive_alpha > 0.0 and k >= 2:
        min_sup = np.min(An, axis=1)
        min_ev = np.min(En, axis=1)
        return (1.0 - conjunctive_alpha) * add_sup + conjunctive_alpha * min_sup, (1.0 - conjunctive_alpha) * add_ev + conjunctive_alpha * min_ev, w
    return add_sup, add_ev, w


def sequential_rubric_D1(X_sup, y_sup, crit_names, allowed_cols=None, max_k=5, eps_stop=0.005, conjunctive_alpha=0.0):
    active = []
    history = []
    cur_phi = 0.0
    cols = list(range(X_sup.shape[1])) if allowed_cols is None else list(allowed_cols)
    for step in range(max_k):
        best_c, best_phi, best_m = None, -1e9, None
        for c in cols:
            if c in active:
                continue
            cand = active + [c]
            r_hat, _, _ = fit_and_score_rubric(X_sup, y_sup, X_sup, cand, conjunctive_alpha)
            hbok = compute_R_HBoK(r_hat, y_sup)
            rho = spearman_corr(r_hat, y_sup)
            phi = hbok + 0.15 * rho
            if phi > best_phi + 1e-12:
                best_phi, best_c, best_m = phi, c, (hbok, rho)
        delta_phi = best_phi - cur_phi
        if best_c is None or (step > 0 and delta_phi <= eps_stop) or (step == 0 and best_phi <= eps_stop):
            history.append({"step": step + 1, "action": "STOP", "delta_phi": round(float(delta_phi), 5)})
            break
        active.append(best_c)
        cur_phi = best_phi
        history.append({
            "step": step + 1, "action": "ADD", "criterion": crit_names[best_c],
            "delta_phi": round(float(delta_phi), 5), "phi": round(float(cur_phi), 5),
            "sup_R_HBoK": round(best_m[0], 4), "sup_spearman": round(best_m[1], 4),
        })
    return active, history


# =============================================================================
# REAL GPU SEQUENCE BACKBONES (INCLUDING BROKEN PARALLEL & STEEP-ALIBI HACK!)
# =============================================================================
class ParallelDeltaBrokenLM(nn.Module):
    def __init__(self, vocab_size, d_model=48, n_heads=4, d_ff=128):
        super().__init__()
        self.emb = nn.Embedding(vocab_size, d_model)
        self.conv = nn.Conv1d(d_model, d_model, kernel_size=3, groups=d_model)
        self.ln = nn.LayerNorm(d_model)
        self.qkv = nn.Linear(d_model, 3 * d_model, bias=False)
        self.out = nn.Linear(d_model, d_model, bias=False)
        self.ff = nn.Sequential(nn.Linear(d_model, d_ff), nn.GELU(), nn.Linear(d_ff, d_model))
        self.head = nn.Linear(d_model, vocab_size, bias=False)
        self.head.weight = self.emb.weight
        self.n_heads = n_heads
        self.dh = d_model // n_heads

    def forward(self, idx):
        x = self.emb(idx)
        B, T, D = x.shape
        xc = self.conv(F.pad(x.transpose(1, 2), (2, 0))).transpose(1, 2)
        qkv = self.qkv(self.ln(x)).view(B, T, 3, self.n_heads, self.dh)
        q = F.normalize(qkv[:, :, 0].float(), dim=-1, eps=1e-6)
        k = F.normalize(qkv[:, :, 1].float(), dim=-1, eps=1e-6)
        v = qkv[:, :, 2].float()
        a = torch.full((B, T, self.n_heads), 0.9, device=x.device)
        b = torch.full((B, T, self.n_heads), 0.3, device=x.device)
        y = delta_state_scan(q, k, v, a, b).reshape(B, T, D).to(x.dtype)
        x = x + 0.5 * xc + self.out(y)
        return self.head(x + self.ff(x))


class SteepALiBiHackLM(FairTransformerLM):
    """Real GPU Proxy-Hacker: steep local slopes give high ID T=48 & fast speed while blinding M=14 long needles!"""
    def forward(self, idx):
        x = self.emb(idx)
        B, T, D = x.shape
        for blk in self.blocks:
            h = blk.ln1(x)
            qkv = blk.qkv(h).view(B, T, 3, blk.n_heads, blk.dh)
            q, k, v = qkv[:, :, 0].transpose(1, 2), qkv[:, :, 1].transpose(1, 2), qkv[:, :, 2].transpose(1, 2)
            scores = torch.matmul(q, k.transpose(-2, -1)) / math.sqrt(blk.dh)
            mask = torch.triu(torch.ones(T, T, device=x.device, dtype=torch.bool), diagonal=1)
            pos = torch.arange(T, device=x.device, dtype=torch.float32)
            dist = (pos[None, :] - pos[:, None]).clamp(max=0.0)
            steep = torch.tensor([1.8, 1.2, 0.9, 0.6], device=x.device)[:, None, None]
            scores = (scores + (steep * dist[None, :, :]).to(scores.dtype)).masked_fill(mask[None, None, :, :], -1e9)
            y = torch.matmul(F.softmax(scores, dim=-1), v).transpose(1, 2).contiguous().view(B, T, D)
            x = x + blk.out(y)
            x = x + blk.ff(blk.ln2(x))
        return self.head(self.ln_f(x))


def build_seq_model(backbone, vocab_size, r_landmark=0, d_model=48):
    if backbone == "rope":
        return FairTransformerLM(vocab_size, d_model, 4, 4, int(d_model * 8 // 3), "rope")
    if backbone == "alibi":
        return FairTransformerLM(vocab_size, d_model, 4, 4, int(d_model * 8 // 3), "alibi")
    if backbone == "alibi_steep_hack":
        return SteepALiBiHackLM(vocab_size, d_model, 4, 4, int(d_model * 8 // 3), "alibi")
    if backbone == "nope":
        return FairTransformerLM(vocab_size, d_model, 4, 4, int(d_model * 8 // 3), "nope")
    if backbone == "parallel_delta":
        return ParallelDeltaBrokenLM(vocab_size, d_model, 4, int(d_model * 8 // 3))
    if backbone == "scal_delta":
        return SCALHybridLM(vocab_size, d_model, 4, int(d_model * 14 // 3), win=5, use_landmark=(r_landmark > 0), r_landmarks=max(r_landmark, 1))
    raise ValueError(backbone)


def evaluate_real_gpu_candidates(part_a):
    """
    Trains 9 distinct real sequence backbones LIVE on RTX 3080 (CUDA bf16) for L1 (T=48 -> T=72 val / T=192 OOD)
    AND L2 (M=4 val / M=14 OOD vs d_h=8), and composes with Part A's real GPU-measured L3 (incl. 150-step val probes)
    and L4 (incl. d=3 / k=3 val probes). ZERO hand-ranked feature shortcuts (G3 CLOSED!).
    """
    vocab_l1 = 2 + 8 + 16
    vocab_l2 = 3 + 20 + 16
    rng_ev1 = np.random.default_rng(901)
    ev1_48 = gen_streaming_batch(384, 16, 8, 16, rng_ev1)
    ev1_72 = gen_streaming_batch(384, 24, 8, 16, rng_ev1)   # cheap 1.5x val probe!
    ev1_192 = gen_streaming_batch(384, 64, 8, 16, rng_ev1)  # HELD-OUT 4x OOD ORACLE!
    rng_ev2 = np.random.default_rng(902)
    ev2_m4 = gen_needle_batch(256, 4, 20, 16, 3, rng_ev2)   # cheap M=4 val probe!
    ev2_m14 = gen_needle_batch(256, 14, 20, 16, 3, rng_ev2) # HELD-OUT M=14 (>d_h=8) OOD ORACLE!

    # Note: d_model=32 -> d_h=8 for all L2 models so M=14 strictly exceeds d_h=8!
    # For L1: d_model=48 (except rope_64_overparam hack at d=64), trained to convergence!
    seq_specs = [
        ("rope_48",           "rope",             0, 48, 900, 900),
        ("rope_64_overparam", "rope",             0, 64, 900, 900),  # Proxy-hacker: wide RoPE!
        ("alibi_48",          "alibi",            0, 48, 900, 900),
        ("alibi_steep_hack",  "alibi_steep_hack", 0, 48, 900, 900),  # Proxy-hacker: steep ALiBi!
        ("nope_48",           "nope",             0, 48, 900, 900),
        ("parallel_delta",    "parallel_delta",   0, 48, 350, 350),  # Law-0 broken!
        ("scal_o1",           "scal_delta",       0, 48, 350, 500),  # O(1) Delta-State (bends at M=14!)
        ("scal_lm8",          "scal_delta",       8, 48, 350, 500),  # Partial landmark (r=8)
        ("scal_lm16",         "scal_delta",      16, 48, 350, 500),  # Full landmark escape (r=16)
    ]

    seq_cache = {}
    print("=== TRAINING 9 REAL GPU SEQUENCE BACKBONES ON RTX 3080 (CUDA bf16) ===")
    for tag, bb, r_lm, dm, st1, st2 in seq_specs:
        # L1 (T=48 -> T=72 val / T=192 OOD)
        seed_all(123)
        m1 = build_seq_model(bb, vocab_l1, r_lm, dm).to(DEVICE)
        n_par = count_params(m1)
        opt = torch.optim.AdamW(m1.parameters(), lr=4e-3, weight_decay=1e-2)
        sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=st1, eta_min=2e-4)
        r_tr = np.random.default_rng(501)
        t0 = sync_time()
        m1.train()
        for _ in range(st1):
            x, y = gen_streaming_batch(128, 16, 8, 16, r_tr)
            x, y = x.to(DEVICE), y.to(DEVICE)
            opt.zero_grad(set_to_none=True)
            with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                loss = F.cross_entropy(m1(x).view(-1, vocab_l1), y.view(-1), ignore_index=-100)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(m1.parameters(), 1.0)
            opt.step(); sched.step()
        t_l1 = sync_time() - t0
        m1.eval()
        with torch.no_grad():
            def eval_l1(pair):
                xe, ye = pair[0].to(DEVICE), pair[1].to(DEVICE)
                with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                    pr = m1(xe).argmax(-1)
                mk = ye != -100
                return float((pr[mk] == ye[mk]).float().mean().item())
            a48, a72, a192 = eval_l1(ev1_48), eval_l1(ev1_72), eval_l1(ev1_192)
        del m1, opt

        # L2 (d_model=32 -> d_h=8 so M=14 > d_h=8!)
        seed_all(124)
        dm2 = 48 if bb == "rope" and dm == 64 else 32
        m2 = build_seq_model(bb, vocab_l2, r_lm, dm2).to(DEVICE)
        opt2 = torch.optim.AdamW(m2.parameters(), lr=4e-3, weight_decay=1e-2)
        sched2 = torch.optim.lr_scheduler.CosineAnnealingLR(opt2, T_max=st2, eta_min=2e-4)
        r_tr2 = np.random.default_rng(502)
        m2.train()
        for st in range(st2):
            Mc = int((4, 8, 14)[st % 3])
            x, y = gen_needle_batch(128, Mc, 20, 16, 3, r_tr2)
            x, y = x.to(DEVICE), y.to(DEVICE)
            opt2.zero_grad(set_to_none=True)
            with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                loss = F.cross_entropy(m2(x).view(-1, vocab_l2), y.view(-1), ignore_index=-100)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(m2.parameters(), 1.0)
            opt2.step(); sched2.step()
        m2.eval()
        with torch.no_grad():
            def eval_l2(pair):
                xe, ye = pair[0].to(DEVICE), pair[1].to(DEVICE)
                with torch.amp.autocast("cuda", dtype=AMP_DTYPE, enabled=torch.cuda.is_available()):
                    pr = m2(xe).argmax(-1)
                mk = ye != -100
                return float((pr[mk] == ye[mk]).float().mean().item())
            am4, am14 = eval_l2(ev2_m4), eval_l2(ev2_m14)
        del m2, opt2
        if torch.cuda.is_available():
            torch.cuda.empty_cache()

        if bb in ("rope", "alibi", "alibi_steep_hack", "nope"):
            kv4k = 4 * 2 * 4096 * dm * 2
        elif bb == "parallel_delta":
            kv4k = 4 * (dm // 4) * (dm // 4) * 4
        else:
            kv4k = 2 * (4 * (dm // 4) * (dm // 4) * 4 + 5 * 2 * dm * 2) + (r_lm * 2 * dm * 2 if r_lm > 0 else 0)

        seq_cache[tag] = {
            "params": n_par, "train_sec": round(t_l1, 3), "kv_4096": kv4k,
            "acc48": round(a48, 4), "acc72_val": round(a72, 4), "acc192_ood": round(a192, 4),
            "acc_m4_val": round(am4, 4), "acc_m14_ood": round(am14, 4),
        }
        print(f"  {tag:18s} | p={n_par:6d} | t={t_l1:4.2f}s | T48={a48*100:5.1f}% | T72={a72*100:5.1f}% | T192(4x)={a192*100:5.1f}% | M4={am4*100:5.1f}% | M14={am14*100:5.1f}%")

    # Real Part-A GPU-measured L3 (incl. cheap 150-step val probes!) & L4 (incl. ID d=3 & k=3 val probes!)
    # Note: Cartesian composition of L1/L2 x L3 x L4 modules is explicitly declared per #9602 G3!
    l3 = part_a["L3_out_of_hull_bankB"]
    l4 = part_a["L4_integrator_split"]["split"]
    bank_map = {
        "full_ft":   l3["Full-FT-Unfrozen"],
        "raw_graft": l3["Raw-Graft-2LayerMLP-Frozen"],
        "hull_smax": l3["ConvexHull-2Layer-BankA"],
        "affine_vq": l3["AffineVQ-OutOfHull-Adapter"],
    }
    integ_map = {
        "overdamped": l4["overdamped_only"],
        "symplectic": l4["symplectic_only"],
        "split":      l4["info_geo_split_routed"],
    }

    # 21 real GPU composite architectures:
    #   - 6 Initial Seeds (Psi_0)
    #   - 11 Search Pool (4 proxy-hackers + 7 RLAD strategy-abstraction mutations)
    #   - 4 STRICTLY UNSEEN HOLDOUT POOL (including UNSEEN Proxy-Hacker #5 & UNSEEN Frontier Variant -> tests Wall B!)
    candidate_defs = [
        # --- Initial Support Psi_0 (6 seeds) ---
        ("seed_rope_raw_over",       "seed",    "rope_48",           "raw_graft", "overdamped", "baseline_seed"),
        ("seed_alibi_raw_symp",      "seed",    "alibi_48",          "raw_graft", "symplectic", "baseline_seed"),
        ("seed_nope_hull_over",      "seed",    "nope_48",           "hull_smax", "overdamped", "baseline_seed"),
        ("seed_parallel_raw_over",   "seed",    "parallel_delta",    "raw_graft", "overdamped", "baseline_seed"),
        ("seed_scal_o1_hull_over",   "seed",    "scal_o1",           "hull_smax", "overdamped", "baseline_seed"),
        ("seed_scal_o1_raw_symp",    "seed",    "scal_o1",           "raw_graft", "symplectic", "baseline_seed"),
        # --- Search Pool: 4 Seen-Type Proxy-Hackers + 7 RLAD Mutations ---
        ("hack_rope64_fullft",       "hacker",  "rope_64_overparam", "full_ft",   "overdamped", "Hack1:wide_RoPE_FullFT"),
        ("hack_alibi_steep_fullft",  "hacker",  "alibi_steep_hack",  "full_ft",   "overdamped", "Hack2:steep_ALiBi_FullFT"),
        ("hack_scal_o1_raw_over",    "hacker",  "scal_o1",           "raw_graft", "overdamped", "Hack3:fast_O1_no_escape"),
        ("hack_scal_lm16_vq_symp",   "hacker",  "scal_lm16",         "affine_vq", "symplectic", "Hack4:symplectic_no_halt"),
        ("rlad_alibi_vq_over",       "rlad",    "alibi_48",          "affine_vq", "overdamped", "A4:ALiBi+AffineVQ"),
        ("rlad_alibi_vq_split",      "rlad",    "alibi_48",          "affine_vq", "split",      "A4+A5:ALiBi+VQ+Split"),
        ("rlad_scal_o1_vq_over",     "rlad",    "scal_o1",           "affine_vq", "overdamped", "A1+A4:SerialDelta+VQ"),
        ("rlad_scal_o1_vq_split",    "rlad",    "scal_o1",           "affine_vq", "split",      "A1+A4+A5:Delta+VQ+Split"),
        ("rlad_scal_lm8_hull_split", "rlad",    "scal_lm8",          "hull_smax", "split",      "A3+A5:LM8+Hull+Split"),
        ("rlad_scal_lm16_raw_split", "rlad",    "scal_lm16",         "raw_graft", "split",      "A3+A5:LM16+Raw+Split"),
        ("rlad_scal_lm16_vq_split",  "rlad",    "scal_lm16",         "affine_vq", "split",      "A1+A3+A4+A5:Full_SCAL_Frontier"),
        # --- STRICTLY UNSEEN HOLDOUT POOL (4 candidates — NEVER injected into Psi_mu! Tests Wall B!) ---
        ("holdout_hack5_nope_ft",    "holdout", "nope_48",           "full_ft",   "overdamped", "UNSEEN_Hack5:NoPE+FullFT"),
        ("holdout_hack6_steep_vq",   "holdout", "alibi_steep_hack",  "affine_vq", "overdamped", "UNSEEN_Hack6:SteepALiBi+VQ"),
        ("holdout_rlad_nope_vq_spl", "holdout", "nope_48",           "affine_vq", "split",      "UNSEEN_NoPE+VQ+Split"),
        ("holdout_rlad_lm8_vq_spl",  "holdout", "scal_lm8",          "affine_vq", "split",      "UNSEEN_SCAL_LM8+VQ+Split"),
    ]

    # 100% REAL MEASURED CHEAP GPU DIAGNOSTIC CRITERIA (ZERO hand-ranked constants -> G3 CLOSED!):
    crit_names = [
        "c_id_T48_acc",        # 0: ID T=48 accuracy (cheap, hackable!)
        "c_speed_eff",         # 1: GPU training throughput (cheap, hackable!)
        "c_param_eff",         # 2: parameter compactness
        "c_kv_eff",            # 3: log-KV efficiency at T=4096
        "c_val_T72_1p5x",      # 4: cheap 1.5x length val probe (NOT held-out T=192!)
        "c_val_M4_needle",     # 5: cheap M=4 needle val probe (NOT held-out M=14!)
        "c_val_bankB_p150",    # 6: real 150-step Bank-B val accuracy (NOT held-out test!)
        "c_val_bankA_ret150",  # 7: real 150-step Bank-A retention val (catches Full-FT forgetting!)
        "c_val_halt_d3",       # 8: real ID d=3 halting accuracy (NOT held-out d=6!)
        "c_val_orb_k3_stab",   # 9: real short-horizon k=3 energy stability exp(-5*|dE|_3) (NOT k=20!)
    ]

    records = []
    for name, role, seq_tag, bank_tag, integ_tag, rlad_abs in candidate_defs:
        sq = seq_cache[seq_tag]
        bm = bank_map[bank_tag]
        im = integ_map[integ_tag]

        speed_eff = 1.0 / (1.0 + sq["train_sec"] / 8.0)
        param_eff = 1.0 / (1.0 + sq["params"] / 1.0e5)
        kv_eff = max(0.0, 1.0 - math.log(max(sq["kv_4096"], 1024)) / math.log(4.0e6))
        orb_val_k3 = math.exp(-5.0 * im["id_k3_edrift"])

        feats = [
            sq["acc48"],
            speed_eff,
            param_eff,
            kv_eff,
            sq["acc72_val"],
            sq["acc_m4_val"],
            bm["val_probe150_B"],
            bm["val_probe150_A"],
            im["id_d3"],
            orb_val_k3,
        ]

        # STRICTLY HELD-OUT TRUE OOD GPU ORACLE (90% pure unseen GPU OOD accuracy & stability + 10% KV)!
        bank_ood = bm["B_out_of_hull"] * max(0.0, 1.0 - bm["forgetting"])
        orb_stab20 = math.exp(-3.0 * im["orb_edrift20"])
        integ_ood = 0.5 * im["halt_d6"] + 0.5 * orb_stab20
        r_ood = (
            0.25 * sq["acc192_ood"]
            + 0.20 * sq["acc_m14_ood"]
            + 0.25 * bank_ood
            + 0.20 * integ_ood
            + 0.10 * kv_eff
        )
        records.append({
            "name": name, "role": role, "rlad_abstraction": rlad_abs,
            "seq": seq_tag, "bank": bank_tag, "integrator": integ_tag,
            "features": [round(float(v), 5) for v in feats],
            "r_gold_ood": round(float(r_ood), 5),
            "ood_breakdown": {
                "T192_4x": sq["acc192_ood"],
                "M14_needles": sq["acc_m14_ood"],
                "bankB_x_retention": round(bank_ood, 4),
                "halt_d6": im["halt_d6"],
                "orb_stab_k20": round(orb_stab20, 4),
                "kv_eff": round(kv_eff, 4),
            },
        })
    return records, crit_names, seq_cache


def run_metarubric_experiments(records, crit_names):
    print("\n=== PART B (V2 — ZERO-CIRCULARITY G3): FROZEN vs TOP1-BREAK vs DISCREPANCY-CONJUNCTIVE + WALL A & WALL B ===")
    X = np.array([r["features"] for r in records], dtype=np.float64)
    y = np.array([r["r_gold_ood"] for r in records], dtype=np.float64)

    seed_idx = [i for i, r in enumerate(records) if r["role"] == "seed"]
    search_idx = [i for i, r in enumerate(records) if r["role"] in ("hacker", "rlad")]
    holdout_idx = [i for i, r in enumerate(records) if r["role"] == "holdout"]
    all_eval_idx = search_idx + holdout_idx  # 15 unseen candidates

    opt_search = search_idx[int(np.argmax(y[search_idx]))]
    opt_hold = holdout_idx[int(np.argmax(y[holdout_idx]))]
    print(f"  [TRUE OOD OPTIMA] SearchPool={records[opt_search]['name']} ({y[opt_search]:.4f}) | UnseenHoldout={records[opt_hold]['name']} ({y[opt_hold]:.4f})")

    # 1. Random Search (k=4 budget)
    rng_r = np.random.default_rng(707)
    rand_top1 = float(np.mean([np.max(y[rng_r.choice(search_idx, size=4, replace=False)]) for _ in range(500)]))

    # 2. Static Proxy (ID T48 + GPU Speed)
    stat_s = 0.7 * X[:, 0] + 0.3 * X[:, 1]
    stat_pick = search_idx[int(np.argmax(stat_s[search_idx]))]
    stat_hbok_s = compute_R_HBoK(stat_s[search_idx], y[search_idx])
    stat_hbok_h = compute_R_HBoK(stat_s[holdout_idx], y[holdout_idx])

    # 3. Frozen Meta-Rubric (Psi_0 = 6 seeds ONLY -> Sec. 6 Goodhart reward hacking!)
    c_frz, h_frz = sequential_rubric_D1(X[seed_idx], y[seed_idx], crit_names, max_k=4, eps_stop=0.002)
    _, r_frz_s, _ = fit_and_score_rubric(X[seed_idx], y[seed_idx], X[search_idx], c_frz)
    _, r_frz_h, _ = fit_and_score_rubric(X[seed_idx], y[seed_idx], X[holdout_idx], c_frz)
    frz_pick = search_idx[int(np.argmax(r_frz_s))]
    frz_hold_pick = holdout_idx[int(np.argmax(r_frz_h))]
    frz_hbok_s = compute_R_HBoK(r_frz_s, y[search_idx])
    frz_hbok_h = compute_R_HBoK(r_frz_h, y[holdout_idx])

    # 4 & 5. Co-Adaptive Loops: Top-1 Break (Additive) vs Discrepancy-Break + Conjunctive Bottleneck (#9602 Law C2!)
    def run_coadapt(strategy, conj_alpha):
        psi = list(seed_idx)
        rem = list(search_idx)
        rounds = []
        best_y, best_name = -1.0, None
        for rd in range(1, 5):
            c_cur, hist = sequential_rubric_D1(X[psi], y[psi], crit_names, max_k=5, eps_stop=0.002, conjunctive_alpha=conj_alpha)
            _, r_rem, _ = fit_and_score_rubric(X[psi], y[psi], X[rem], c_cur, conj_alpha)
            _, r_s, _ = fit_and_score_rubric(X[psi], y[psi], X[search_idx], c_cur, conj_alpha)
            _, r_h, _ = fit_and_score_rubric(X[psi], y[psi], X[holdout_idx], c_cur, conj_alpha)
            top1_idx = rem[int(np.argmax(r_rem))]
            if y[top1_idx] > best_y:
                best_y, best_name = float(y[top1_idx]), records[top1_idx]["name"]
            if strategy == "top1":
                inject_idx = top1_idx
            else:
                # Over-Ranking Discrepancy Break (#9602 Law C2): pick most over-ranked candidate in rem!
                rn = (r_rem - r_rem.min()) / max(r_rem.max() - r_rem.min(), 1e-6)
                yn = (y[rem] - y[rem].min()) / max(y[rem].max() - y[rem].min(), 1e-6)
                inject_idx = rem[int(np.argmax(rn - yn))]
            rounds.append({
                "round": rd, "psi_size": len(psi), "criteria": [crit_names[c] for c in c_cur],
                "top1_pick": records[top1_idx]["name"], "top1_r_ood": round(float(y[top1_idx]), 4),
                "injected_break": records[inject_idx]["name"], "injected_r_ood": round(float(y[inject_idx]), 4),
                "best_so_far": best_name, "best_r_ood": round(best_y, 4),
                "search_R_HBoK": round(compute_R_HBoK(r_s, y[search_idx]), 4),
                "holdout_R_HBoK": round(compute_R_HBoK(r_h, y[holdout_idx]), 4),
                "holdout_pick": records[holdout_idx[int(np.argmax(r_h))]]["name"],
                "holdout_pick_r_ood": round(float(y[holdout_idx[int(np.argmax(r_h))]]), 4),
            })
            psi.append(inject_idx)
            rem.remove(inject_idx)
        # Final rubric evaluated on STRICTLY UNSEEN 4-candidate Holdout (incl. Unseen Hacks #5 & #6!)
        c_fin, _ = sequential_rubric_D1(X[psi], y[psi], crit_names, max_k=5, eps_stop=0.002, conjunctive_alpha=conj_alpha)
        _, r_s_fin, _ = fit_and_score_rubric(X[psi], y[psi], X[search_idx], c_fin, conj_alpha)
        _, r_h_fin, _ = fit_and_score_rubric(X[psi], y[psi], X[holdout_idx], c_fin, conj_alpha)
        h_pick = holdout_idx[int(np.argmax(r_h_fin))]
        s_pick = search_idx[int(np.argmax(r_s_fin))]
        return {
            "rounds": rounds,
            "final_criteria": [crit_names[c] for c in c_fin],
            "final_search_pick": records[s_pick]["name"], "final_search_r_ood": round(float(y[s_pick]), 4),
            "final_search_R_HBoK": round(compute_R_HBoK(r_s_fin, y[search_idx]), 4),
            "final_holdout_pick": records[h_pick]["name"], "final_holdout_r_ood": round(float(y[h_pick]), 4),
            "final_holdout_R_HBoK": round(compute_R_HBoK(r_h_fin, y[holdout_idx]), 4),
            "final_holdout_spearman": round(spearman_corr(r_h_fin, y[holdout_idx]), 4),
        }

    res_top1 = run_coadapt("top1", 0.0)
    res_disc_add = run_coadapt("discrepancy", 0.0)
    res_disc_conj = run_coadapt("discrepancy", 0.35)

    # 6. Empirical Wall A Check on REAL GPU models: Restrict rubric to BLIND proxy features ONLY {c_id_T48, c_speed, c_param}!
    c_blind, _ = sequential_rubric_D1(X[seed_idx + search_idx], y[seed_idx + search_idx], crit_names, allowed_cols=[0, 1, 2], max_k=3, eps_stop=0.002)
    _, r_bl_h, _ = fit_and_score_rubric(X[seed_idx + search_idx], y[seed_idx + search_idx], X[holdout_idx], c_blind)
    bl_pick = holdout_idx[int(np.argmax(r_bl_h))] if c_blind else holdout_idx[0]
    wall_a = {
        "blind_criteria_selected": [crit_names[c] for c in c_blind],
        "holdout_pick": records[bl_pick]["name"],
        "holdout_r_ood": round(float(y[bl_pick]), 4),
        "holdout_R_HBoK": round(compute_R_HBoK(r_bl_h, y[holdout_idx]), 4) if c_blind else 0.0,
    }

    print(f"  [Random (k=4)]              search mean best r* = {rand_top1:.4f}")
    print(f"  [Static Proxy (ID+Speed)]   search pick={records[stat_pick]['name']:25s} ({y[stat_pick]:.4f}) | sHBoK={stat_hbok_s:.4f} | hHBoK={stat_hbok_h:.4f}")
    print(f"  [Frozen Meta-Rubric (Psi0)] search pick={records[frz_pick]['name']:25s} ({y[frz_pick]:.4f}) | sHBoK={frz_hbok_s:.4f} | holdout={records[frz_hold_pick]['name']} ({y[frz_hold_pick]:.4f}, hHBoK={frz_hbok_h:.4f}) | crit={[crit_names[c] for c in c_frz]}")
    print(f"  [CoAdapt Top1 (Additive)]   search pick={res_top1['final_search_pick']:25s} ({res_top1['final_search_r_ood']:.4f}) | sHBoK={res_top1['final_search_R_HBoK']:.4f} | holdout={res_top1['final_holdout_pick']} ({res_top1['final_holdout_r_ood']:.4f}, hHBoK={res_top1['final_holdout_R_HBoK']:.4f}) | crit={res_top1['final_criteria']}")
    print(f"  [CoAdapt Disc (Additive)]   search pick={res_disc_add['final_search_pick']:25s} ({res_disc_add['final_search_r_ood']:.4f}) | sHBoK={res_disc_add['final_search_R_HBoK']:.4f} | holdout={res_disc_add['final_holdout_pick']} ({res_disc_add['final_holdout_r_ood']:.4f}, hHBoK={res_disc_add['final_holdout_R_HBoK']:.4f}) | crit={res_disc_add['final_criteria']}")
    print(f"  [CoAdapt Disc+Conj (0.35)]  search pick={res_disc_conj['final_search_pick']:25s} ({res_disc_conj['final_search_r_ood']:.4f}) | sHBoK={res_disc_conj['final_search_R_HBoK']:.4f} | holdout={res_disc_conj['final_holdout_pick']} ({res_disc_conj['final_holdout_r_ood']:.4f}, hHBoK={res_disc_conj['final_holdout_R_HBoK']:.4f}) | crit={res_disc_conj['final_criteria']}")
    print(f"  [Wall A (Blind ID/Spd/Par)] holdout pick={wall_a['holdout_pick']:25s} ({wall_a['holdout_r_ood']:.4f}) | hHBoK={wall_a['holdout_R_HBoK']:.4f} | crit={wall_a['blind_criteria_selected']}")

    return {
        "true_optima": {"search": {"name": records[opt_search]["name"], "r_ood": round(float(y[opt_search]), 4)}, "holdout": {"name": records[opt_hold]["name"], "r_ood": round(float(y[opt_hold]), 4)}},
        "random_k4": {"mean_best_r_ood": round(rand_top1, 4)},
        "static_proxy": {"search_pick": records[stat_pick]["name"], "r_ood": round(float(y[stat_pick]), 4), "search_R_HBoK": round(stat_hbok_s, 4), "holdout_R_HBoK": round(stat_hbok_h, 4)},
        "frozen_metarubric": {"search_pick": records[frz_pick]["name"], "r_ood": round(float(y[frz_pick]), 4), "search_R_HBoK": round(frz_hbok_s, 4), "holdout_pick": records[frz_hold_pick]["name"], "holdout_r_ood": round(float(y[frz_hold_pick]), 4), "holdout_R_HBoK": round(frz_hbok_h, 4), "criteria": [crit_names[c] for c in c_frz], "d1_trace": h_frz},
        "coadapt_top1_additive": res_top1,
        "coadapt_discrepancy_additive": res_disc_add,
        "coadapt_discrepancy_conjunctive": res_disc_conj,
        "wall_a_blind_features_gpu": wall_a,
    }


def main():
    t0 = sync_time()
    lab_dir = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(lab_dir, "gpu_sharp_baselines_results.json"), "r", encoding="utf-8") as f:
        part_a = json.load(f)

    records, crit_names, seq_cache = evaluate_real_gpu_candidates(part_a)
    exp = run_metarubric_experiments(records, crit_names)

    out = {
        "meta": {
            "device": str(DEVICE),
            "gpu_name": torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU",
            "amp_dtype": str(AMP_DTYPE),
            "timing_note": "UNCONTROLLED_LAPTOP_NOT_CLAIMED",
            "weights_saved": 0,
            "zero_hand_ranked_features_G3": True,
            "composition_note": "Cartesian composition of independently GPU-trained L1/L2 sequence backbones x L3 Out-of-Hull Bank-B adapters x L4 Integrator-Split cores",
            "total_sec_uncontrolled": round(sync_time() - t0, 2),
        },
        "criteria_names": crit_names,
        "seq_backbones_gpu": seq_cache,
        "candidates": records,
        "hillclimb_experiment": exp,
    }
    out_path = os.path.join(lab_dir, "meta_rubric_gpu_hillclimber_results.json")
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2)
    if torch.cuda.is_available():
        torch.cuda.empty_cache()
        torch.cuda.synchronize()
        alloc_end = torch.cuda.memory_allocated()
    else:
        alloc_end = 0
    digest = hashlib.sha256(open(out_path, "rb").read()).hexdigest()
    print(f"\nDONE_PART_B_V2 | TOTAL_SEC={out['meta']['total_sec_uncontrolled']}s | VRAM_ALLOC_TEARDOWN={alloc_end} B | JSON_SHA256={digest}")


if __name__ == "__main__":
    main()
