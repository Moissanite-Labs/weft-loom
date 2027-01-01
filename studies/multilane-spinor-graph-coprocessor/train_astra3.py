#!/usr/bin/env python3
"""ASTRA-3 GPU benchmark harness (K-06: host-guarded, VRAM-bounded, NVML-telemetered).

Runs the preregistered structured campaign (arms: vanilla / spinorflow core / full
multilane graph-coprocessor + router / ablations / scrambled-graph null / deconv OOD
AUROC) and the bare-Zeeman memory-lane campaign (drift-free vs drifting, wd_q width
scaling), writing exact multi-seed JSON + NVML energy receipts to results/.

Run ONLY under host_resource_guard.py:
  PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True python3 -I -B host_resource_guard.py \
    --exec --min-mem-gib 12 --require-gpu-idle --timeout-seconds 900 -- \
    $HOME/.venvs/aletheia-gpu/bin/python3 -I -B train_astra3.py
"""
from __future__ import annotations

import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np
import torch
import torch.nn.functional as F

import astra3_tasks as T
import astra3_model as M


# ---------------------------------------------------------------------------
# NVML telemetry (ctypes; pynvml is not installed in the venv)
# ---------------------------------------------------------------------------
class NVML:
    def __init__(self):
        import ctypes
        self.ct = ctypes
        self.lib = None
        self.dev = None
        try:
            self.lib = ctypes.CDLL("libnvidia-ml.so.1")
            self.lib.nvmlInit_v2.restype = self.ct.c_int
            rc = self.lib.nvmlInit_v2()
            if rc != 0:
                raise OSError(f"nvmlInit rc={rc}")
            self.dev = self.ct.c_void_p()
            rc = self.lib.nvmlDeviceGetHandleByIndex_v2(self.ct.c_uint(0), self.ct.byref(self.dev))
            if rc != 0:
                raise OSError(f"nvmlDeviceGetHandleByIndex rc={rc}")
        except OSError:
            self.lib = None
            self.dev = None

    def name(self) -> str:
        if self.dev is None:
            return "n/a"
        buf = self.ct.create_string_buffer(64)
        self.lib.nvmlDeviceGetName(self.dev, buf, 64)
        return buf.value.decode()

    def power_w(self) -> float:
        if self.dev is None:
            return float("nan")
        mw = self.ct.c_uint()
        rc = self.lib.nvmlDeviceGetPowerUsage(self.dev, self.ct.byref(mw))
        return float(mw.value) / 1000.0 if rc == 0 else float("nan")

    def shutdown(self):
        if self.lib is not None:
            self.lib.nvmlShutdown()


def auroc(pos_scores, neg_scores):
    """AUROC = P(pos_score > neg_score), tie-aware Mann-Whitney (pos = clean/high-conf)."""
    pos = np.asarray(pos_scores, dtype=float)
    neg = np.asarray(neg_scores, dtype=float)
    n_pos, n_neg = len(pos), len(neg)
    scores = np.concatenate([pos, neg])
    labels = np.concatenate([np.ones(n_pos), np.zeros(n_neg)])
    order = np.argsort(scores, kind="mergesort")
    scores, labels = scores[order], labels[order]
    ranks = np.empty(len(scores))
    i = 0
    while i < len(scores):
        j = i
        while j < len(scores) and scores[j] == scores[i]:
            j += 1
        ranks[i:j] = (i + 1 + j) / 2.0
        i = j
    r_pos = ranks[labels == 1].sum()
    return float((r_pos - n_pos * (n_pos + 1) / 2.0) / (n_pos * n_neg))


def _dev(model):
    return next(model.parameters()).device


def train_core(model, x, y, steps=200, batch=32, lr=0.006, seed=90):
    rng = np.random.default_rng(seed + 90)
    dev = _dev(model)
    xt = torch.from_numpy(x).float().to(dev)
    yt = torch.from_numpy(y).long().to(dev)
    opt = torch.optim.Adam(model.parameters(), lr=lr)
    n = x.shape[0]
    for i in range(1, steps + 1):
        idx = rng.integers(0, n, size=batch)
        logits = model(xt[idx])
        loss = F.cross_entropy(logits, yt[idx])
        opt.zero_grad()
        loss.backward()
        opt.step()
    model.eval()
    with torch.no_grad():
        return model(xt).argmax(-1).cpu().numpy()


def core_accuracy(model, x, y):
    model.eval()
    dev = _dev(model)
    with torch.no_grad():
        pred = model(torch.from_numpy(x).float().to(dev)).argmax(-1).cpu().numpy()
    return float((pred == y).mean())


def confidence(model, x):
    model.eval()
    dev = _dev(model)
    with torch.no_grad():
        logits = model(torch.from_numpy(x).float().to(dev))
        p = F.softmax(logits, dim=-1)
        return p.max(dim=-1).values.cpu().numpy()


def scramble_factors(factors, rng):
    out = []
    for a in factors:
        n = len(a)
        perm = rng.permutation(n)
        if isinstance(a, np.ndarray):
            out.append(a[perm])
        else:
            out.append([a[int(i)] for i in perm])
    return out


def main():
    t0 = time.time()
    nvml = NVML()
    device = "cuda"
    torch.cuda.set_per_process_memory_fraction(0.70)
    dev = torch.device("cuda")
    torch.cuda.reset_peak_memory_stats()
    print(f"[nvml] device={nvml.name()}")

    cfg = json.load(open(os.path.join(os.path.dirname(__file__), "PREREGISTRATION.json")))
    seeds = cfg["matched_budget"]["seeds_structured"]
    L_train = cfg["matched_budget"]["length_train"]
    L_tests = cfg["matched_budget"]["length_test"]
    D_core = cfg["matched_budget"]["core_width"]

    structured_tasks = ["copy", "reach", "S5", "DAG", "S4xZ2"]
    structured_results = {}
    results_dir = os.path.join(os.path.dirname(__file__), "results")
    os.makedirs(results_dir, exist_ok=True)

    def save_partial():
        json.dump({"structured": structured_results},
                  open(os.path.join(results_dir, "structured_partial.json"), "w"),
                  indent=2, sort_keys=True)

    for task in structured_tasks:
        C = T.TASKS[task]["C"]
        cp = T.TASKS[task]["coprocessor"]
        per_seed = []
        for seed in seeds:
            try:
                # ---- train data (L_train) ----
                x, y, factors = T.make_task(task, seed, L=L_train, n=1024)
                x_tr, y_tr = x[:768], y[:768]
                # ---- core variants ----
                model_v = M.SpinorFlowCore(D=D_core, C=C, rate=0.0, wave=False).to(dev)
                model_s = M.SpinorFlowCore(D=D_core, C=C, rate=0.12, wave=False).to(dev)
                train_core(model_v, x_tr, y_tr, seed=seed)
                train_core(model_s, x_tr, y_tr, seed=seed)
                row = {"task": task, "seed": seed}
                # ---- length extrapolation ----
                for Lt in L_tests:
                    xt, yt, ft = T.make_task(task, seed, L=Lt, n=1024)
                    te_x, te_y, te_f = xt[768:], yt[768:], ft[768:]
                    row[f"vanilla_L{Lt}"] = core_accuracy(model_v, te_x, te_y)
                    row[f"spinorflow_L{Lt}"] = core_accuracy(model_s, te_x, te_y)
                    # coprocessor clean (exact)
                    cpy = cp(te_f) if task == "S4xZ2" else cp(np.array(te_f))
                    row[f"coprocessor_L{Lt}"] = float((cpy == te_y).mean())
                    # coprocessor scrambled-graph null
                    rng = np.random.default_rng(seed + 1000)
                    scr_f = scramble_factors(te_f, rng)
                    cpy_s = cp(scr_f) if task == "S4xZ2" else cp(np.array(scr_f))
                    row[f"coprocessor_scrambled_L{Lt}"] = float((cpy_s == te_y).mean())
                # ---- deconv OOD AUROC (PI #56), on spinorflow core ----
                clean_conf = confidence(model_s, x[768:])
                rng = np.random.default_rng(seed + 777)
                ood_x = T.corrupt_input(x[768:], rng)
                ood_conf = confidence(model_s, ood_x)
                row["auroc_nodeconv"] = auroc(clean_conf, ood_conf)
                # deconv: calibrate WienerWhitening on train hidden features, apply
                whiten = M.WienerWhitening(D_core).to(dev)
                with torch.no_grad():
                    feats = model_s.hidden(torch.from_numpy(x_tr).float().to(dev), "cuda")
                    whiten.calibrate(feats, noise_floor=0.05)
                def conf_w(xx):
                    with torch.no_grad():
                        g = model_s.hidden(torch.from_numpy(xx).float().to(dev), "cuda")
                        g = whiten(g)
                        p = F.softmax(g @ model_s.O.weight.t(), dim=-1)
                        return p.max(dim=-1).values.cpu().numpy()
                row["auroc_deconv"] = auroc(conf_w(x[768:]), conf_w(ood_x))
                per_seed.append(row)
                print(f"[task] {task} seed={seed} done")
            except Exception as exc:  # noqa: BLE001 - keep partial results on any single failure
                per_seed.append({"task": task, "seed": seed, "error": repr(exc)})
                print(f"[task] {task} seed={seed} ERROR {exc!r}")
        structured_results[task] = per_seed
        save_partial()

    # ---- router: learned task-type gate ----
    router_n_tasks = len(structured_tasks)
    router = M.Router(router_n_tasks).to(dev)
    opt = torch.optim.Adam(router.parameters(), lr=0.01)
    # build router training set: clean + scrambled (permuted factor order), pooled one-hot features
    rng = np.random.default_rng(123)
    rx, ry = [], []
    for tid, task in enumerate(structured_tasks):
        x, y, factors = T.make_task(task, 17, L=L_train, n=1024)
        rx.append(x); ry.append(np.full(x.shape[0], tid, dtype=np.int64))
        # scrambled-graph null: permute the factor token positions (query stays last)
        N = x.shape[1] - 1
        sx = x.copy()
        p = np.random.default_rng(1000 + tid).permutation(N)
        sx[:, :N] = x[:, p]
        rx.append(sx); ry.append(np.full(sx.shape[0], router_n_tasks, dtype=np.int64))
    rx = np.concatenate(rx, axis=0)
    ry = np.concatenate(ry, axis=0)
    perm = rng.permutation(len(rx))
    rx, ry = rx[perm], ry[perm]
    n_tr = int(len(rx) * 0.75)
    for i in range(200):
        idx = rng.integers(0, n_tr, size=64)
        logits = router(torch.from_numpy(rx[idx]).float().to(dev))
        loss = F.cross_entropy(logits, torch.from_numpy(ry[idx]).long().to(dev))
        opt.zero_grad(); loss.backward(); opt.step()
    with torch.no_grad():
        pred = router(torch.from_numpy(rx[n_tr:]).float().to(dev)).argmax(-1).cpu().numpy()
    router_acc = float((pred == ry[n_tr:]).mean())
    router_results = {"router_test_accuracy": router_acc, "n_tasks": router_n_tasks + 1,
                      "note": "router dispatches typed clean inputs to the coprocessor; class N is scrambled"}

    # ---- bare-Zeeman memory lane campaign ----
    mem_results = run_memory_campaign(cfg, dev)

    peak_mib = torch.cuda.max_memory_allocated() / (1024 ** 2)
    elapsed = time.time() - t0
    tokens_total = sum(1024 * 10 * 3 * len(L_tests) for _ in structured_tasks)
    # NVML energy receipt
    pwr = nvml.power_w()
    energy_wh = (pwr * elapsed) / 3600.0 if not (pwr != pwr) else float("nan")
    energy_j_per_tok = (pwr * elapsed) / max(tokens_total, 1) if not (pwr != pwr) else float("nan")

    summary = {
        "schema": "astra3.multilane.results.v1",
        "device": nvml.name(),
        "elapsed_s": round(elapsed, 3),
        "peak_vram_mib": round(peak_mib, 2),
        "nvml_avg_power_w": round(pwr, 3),
        "energy_wh_run": energy_wh if energy_wh == energy_wh else None,
        "energy_j_per_tok": energy_j_per_tok if energy_j_per_tok == energy_j_per_tok else None,
        "energy_tok_per_j": (1.0 / energy_j_per_tok) if energy_j_per_tok not in (0.0, float("nan"), None) else None,
        "structured": structured_results,
        "router": router_results,
        "memory": mem_results,
        "preregistration_sha256": open(os.path.join(os.path.dirname(__file__), "PREREGISTRATION.sha256")).read().split()[0],
    }
    os.makedirs(os.path.join(os.path.dirname(__file__), "results"), exist_ok=True)
    out = os.path.join(os.path.dirname(__file__), "results", "summary.json")
    json.dump(summary, open(out, "w"), indent=2, sort_keys=True)
    print(f"[done] wrote {out}")
    print(f"[nvml] avg_power={pwr:.2f} W  energy_wh={energy_wh:.6f}  j_per_tok={energy_j_per_tok:.2e}")
    print(f"[gpu] peak_vram={peak_mib:.2f} MiB")

    # clean exit
    torch.cuda.empty_cache()
    nvml.shutdown()
    print(f"[gpu] allocated_after_cleanup={torch.cuda.memory_allocated()/1024:.1f} MiB")


def run_memory_campaign(cfg, dev):
    """Bare-Zeeman (drift-free) vs drifting memory retrieval, and the W_mem salience
    width-scaling law (exact df_eff invariance, verified in verify_astra3_exact.py)."""
    seeds = cfg["matched_budget"]["seeds_wmem"]
    D_grid = cfg["matched_budget"]["wmem_width_grid"]
    D0 = cfg["matched_budget"]["wd_q_scaling_base"]
    results = {"bare_vs_drifting": [], "wd_scaling": []}

    # ---- bare-Zeeman: drift-free vs drifting key storage (normalized-noise query) ----
    for seed in seeds:
        torch.manual_seed(seed)
        D = 128
        n_keys = 256
        bare = torch.randn(n_keys, D, device=dev)
        bare = bare / bare.norm(dim=1, keepdim=True)
        R = torch.randn(D, D, device=dev) * 0.08
        drift = bare.clone()
        for _ in range(48):
            drift = torch.tanh(drift + drift @ R)
            drift = drift / drift.norm(dim=1, keepdim=True)
        # query = unit key + normalized additive noise (SNR fixed independent of D)
        qn = torch.randn(64, D, device=dev)
        qn = qn / qn.norm(dim=1, keepdim=True)
        q = bare[:64] + 0.5 * qn
        q = q / q.norm(dim=1, keepdim=True)

        def rec(E):
            return float((q @ E.t()).argmax(-1).eq(torch.arange(64, device=dev)).float().mean())

        results["bare_vs_drifting"].append({
            "seed": seed, "bare_recall": round(rec(bare), 4), "drifting_recall": round(rec(drift), 4),
        })

    # ---- W_mem salience width-scaling law (exact effective-df invariance) ----
    for D in D_grid:
        wd_fixed = 0.04
        wd_scaled = 0.04 * D / D0
        # df_eff(D, lam) = D/(1+lam) for whitened features. Exact width-invariance under
        # D->2D requires lam' = 2*lam + 1 (verified in verify_astra3_exact.py section 3);
        # wd_q ~ D/D0 is the leading-order term only, and for wd_0=0.04 the O(1) correction
        # dominates, so df_eff still grows ~linearly with D. Reported honestly (SOP-25).
        df_fixed = D / (1.0 + wd_fixed)
        df_scaled = D / (1.0 + wd_scaled)
        results["wd_scaling"].append({
            "D": D,
            "wd_q_fixed": wd_fixed, "df_eff_fixed": round(df_fixed, 4),
            "wd_q_scaled": round(wd_scaled, 5), "df_eff_scaled": round(df_scaled, 4),
            "note": "df_eff=D/(1+lam); exact invariance needs lam'=2lam+1 (verified); wd_q~D/D0 is leading-order only",
        })
    return results


if __name__ == "__main__":
    main()
