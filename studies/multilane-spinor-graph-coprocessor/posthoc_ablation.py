#!/usr/bin/env python3
"""POST-HOC ABLATION for the ASTRA-3 multi-lane spinor + graph coprocessor run.

NOT preregistered. This script NEVER writes results/summary.json; it writes only
results/posthoc_ablation.json. Preregistered numbers remain verbatim in
results/summary.json.

Run ONLY under the host resource guard (K-06: no GPU+Lean overlap):
  PYTONDONTWRITEBYTECODE=1 $HOME/.venvs/aletheia-gpu/bin/python3 -I -B \
    $HOME/.gemini/config/plugins/aletheia-research/scripts/host_resource_guard.py \
    --exec --min-mem-gib 12 --require-gpu-idle --timeout-seconds 300 -- \
    $HOME/.venvs/aletheia-gpu/bin/python3 -I -B posthoc_ablation.py
with `pgrep -x lake; pgrep -x leanchecker` empty first.

Parts:
  A. Width-scaling lambda rules for the regularized linear readout probe.
     df_eff(D, lam) = D/(1+lam) is exact for whitened features with ridge
     penalty alpha = lam*n. Width doubling D -> 2D keeps df_eff invariant only
     under the exact affine rule lam' = 2*lam + 1 (verified in
     verify_astra3_exact.py section 3). This part measures held-out
     generalization (test MSE / R^2) for exact-affine vs naive (2*lam) vs
     fixed (lam) at doublings from bases D0 in {256, 480, 960} with
     lam0 = 0.04, on held-out seeds {7001, 7002, 7003} x SNR {high, low},
     with shuffled-label matched nulls. Signal lives in a fixed 128-dim
     subspace; extra width is pure-noise capacity (stated construction).
  B. reach null ladder: clean coprocessor / order-permutation null /
     distribution-preserving edge-rewiring null (same per-layer edge count) /
     return-path-targeted rewiring (structure-breaking: breaks or creates the
     causal return path while preserving per-layer edge counts), with
     majority-baseline and balanced-subset accounting.
  C. Router diagnosis: copy/DAG input identity, mean-pool permutation
     invariance, measured Bayes ceiling of the preregistered router protocol,
     and a typed-grammar (order-sensitive) feature probe.

All randomness is seeded. GPU linear algebra is float32; the whitening
residual is measured and reported. NVML power is sampled every 0.25 s by a
background thread for the whole run (laptop GPU; board-level power; short
run -> noisy average; not a calibrated energy meter).
"""
from __future__ import annotations

import json
import math
import os
import sys
import threading
import time
from fractions import Fraction as Q

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np
import torch

import astra3_tasks as T
import astra3_model as M

HERE = os.path.dirname(os.path.abspath(__file__))
RESULTS_DIR = os.path.join(HERE, "results")

CHECKS = []


def check(cond, label):
    CHECKS.append({"check": label, "pass": bool(cond)})
    return bool(cond)


# ---------------------------------------------------------------------------
# NVML telemetry (ctypes; pynvml not installed in the venv)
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

    def name(self):
        if self.dev is None:
            return "n/a"
        buf = self.ct.create_string_buffer(64)
        self.lib.nvmlDeviceGetName(self.dev, buf, 64)
        return buf.value.decode()

    def power_w(self):
        if self.dev is None:
            return float("nan")
        mw = self.ct.c_uint()
        rc = self.lib.nvmlDeviceGetPowerUsage(self.dev, self.ct.byref(mw))
        return float(mw.value) / 1000.0 if rc == 0 else float("nan")

    def mem_mib(self):
        if self.dev is None:
            return float("nan")
        ct = self.ct
        class Mem(ct.Structure):
            _fields_ = [("total", ct.c_ulonglong), ("free", ct.c_ulonglong), ("used", ct.c_ulonglong)]
        m = Mem()
        rc = self.lib.nvmlDeviceGetMemoryInfo(self.dev, ct.byref(m))
        return float(m.used) / (1024.0 * 1024.0) if rc == 0 else float("nan")

    def shutdown(self):
        if self.lib is not None:
            self.lib.nvmlShutdown()


class PowerSampler(threading.Thread):
    def __init__(self, nvml, interval=0.25):
        super().__init__(daemon=True)
        self.nvml = nvml
        self.interval = interval
        self.samples = []
        self._stop_event = threading.Event()

    def run(self):
        while not self._stop_event.is_set():
            self.samples.append(self.nvml.power_w())
            self._stop_event.wait(self.interval)

    def stop(self):
        self._stop_event.set()
        self.join(timeout=2.0)


# ---------------------------------------------------------------------------
# Part A: width-scaling lambda rules (regularized readout generalization)
# ---------------------------------------------------------------------------
def part_A(dev, counter):
    n_tr, n_te = 2048, 1024
    D_S = 128                      # fixed signal subspace; extra width = noise capacity
    lam0 = Q(4, 100)               # 0.04 (preregistered wd_0)
    bases = [256, 480, 960]
    rules = [("exact_affine", 2 * lam0 + 1), ("naive_double", 2 * lam0), ("fixed", lam0)]
    snrs = [("high", 0.01), ("low", 1.0)]
    seeds = [7001, 7002, 7003]
    widths = sorted({d for b in bases for d in (b, 2 * b)})

    out = {
        "construction": (
            "Ridge readout probe operationalizing df_eff=D/(1+lam): train features whitened "
            "exactly (X^T X = n*I via QR), ridge penalty alpha=lam*n, signal w* in a fixed "
            "128-dim subspace (||w*||^2~1), extra width dims are pure noise, test features "
            "iid N(0,I). Width doubling D->2D from base D0 with lam0=0.04; rules: exact "
            "affine lam'=2*lam0+1, naive 2*lam0, fixed lam0. float32 GPU; whitening "
            "residual reported per fit."
        ),
        "n_train": n_tr, "n_test": n_te, "signal_dims": D_S,
        "lam0": float(lam0), "bases": bases, "seeds": seeds,
        "snr_noise_var": {k: v for k, v in snrs},
        "fits": [], "shuffled_label_nulls": [],
    }

    eye_cache = {}
    for seed in seeds:
        rng = np.random.default_rng(seed)
        w_star = rng.standard_normal(D_S) / math.sqrt(D_S)
        eps_tr = {k: rng.standard_normal(n_tr) * math.sqrt(v) for k, v in snrs}
        eps_te = {k: rng.standard_normal(n_te) * math.sqrt(v) for k, v in snrs}
        for D in widths:
            Z = torch.from_numpy(rng.standard_normal((n_tr, D))).float().to(dev)
            Qm, _ = torch.linalg.qr(Z, mode="reduced")
            Xtr = Qm * math.sqrt(n_tr)           # Xtr^T Xtr = n*I (up to float32)
            del Z, Qm
            if D not in eye_cache:
                eye_cache[D] = torch.eye(D, device=dev)
            eye = eye_cache[D]
            G = (Xtr.T @ Xtr) / n_tr
            resid = float((G - eye).abs().max())
            Xte = torch.from_numpy(rng.standard_normal((n_te, D))).float().to(dev)
            w_pad = torch.zeros(D, device=dev)
            w_pad[:D_S] = torch.from_numpy(w_star).float().to(dev)

            fit_specs = []
            if D in bases:
                fit_specs.append(("reference", lam0))
            for b in bases:
                if D == 2 * b:
                    fit_specs.extend(rules)

            for snr, s2 in snrs:
                etr = torch.from_numpy(eps_tr[snr]).float().to(dev)
                ete = torch.from_numpy(eps_te[snr]).float().to(dev)
                ytr = Xtr @ w_pad + etr
                yte = Xte @ w_pad + ete
                var_y = float(yte.var())
                XtX = Xtr.T @ Xtr
                Xty = Xtr.T @ ytr
                perm = torch.from_numpy(rng.permutation(n_tr)).to(dev)
                Xtys = Xtr.T @ ytr[perm]
                for rname, lam in fit_specs:
                    lamf = float(lam)
                    A = XtX + (lamf * n_tr) * eye
                    W = torch.linalg.solve(A, Xty)
                    pred = Xte @ W
                    mse = float(((pred - yte) ** 2).mean())
                    df_emp = float(torch.linalg.solve(A, XtX).diagonal().sum())
                    df_exact = Q(D) / (Q(1) + lam)
                    out["fits"].append({
                        "seed": seed, "D": D, "snr": snr, "rule": rname,
                        "lambda": lamf, "lambda_exact": str(lam),
                        "test_mse": mse, "test_r2": 1.0 - mse / var_y,
                        "df_eff_empirical": df_emp,
                        "df_eff_exact_fraction": f"{df_exact.numerator}/{df_exact.denominator}",
                        "df_eff_exact_float": float(df_exact),
                        "whitening_residual": resid,
                    })
                    # matched null: shuffled train labels (destroys X->y mapping)
                    Wn = torch.linalg.solve(A, Xtys)
                    mse_n = float(((Xte @ Wn - yte) ** 2).mean())
                    out["shuffled_label_nulls"].append({
                        "seed": seed, "D": D, "snr": snr, "rule": rname,
                        "lambda": lamf, "test_mse": mse_n,
                        "test_r2": 1.0 - mse_n / var_y,
                    })
                    counter["tokens"] += (n_tr + n_te) * 2  # fit + null pass
            del Xtr, Xte, w_pad, XtX, Xty, Xtys
            torch.cuda.empty_cache()
    return out


# ---------------------------------------------------------------------------
# Part B: reach null ladder
# ---------------------------------------------------------------------------
def _reach_fwd_bwd(mats):
    """mats: [L,3,3] int array. Returns (label, fwd, bwd, bridges)."""
    L = len(mats)
    fwd = [set() for _ in range(L + 1)]
    fwd[0] = {0}
    for t in range(L):
        nxt = set()
        for i in fwd[t]:
            row = mats[t][i]
            for j in range(3):
                if row[j]:
                    nxt.add(j)
        fwd[t + 1] = nxt
    bwd = [set() for _ in range(L + 1)]
    bwd[L] = {0}
    for t in range(L - 1, -1, -1):
        prv = set()
        for j in bwd[t + 1]:
            col = mats[t][:, j]
            for i in range(3):
                if col[i]:
                    prv.add(i)
        bwd[t] = prv
    label = int(0 in fwd[L])
    bridges = [(t, i, j) for t in range(L) for i in fwd[t] for j in bwd[t + 1] if mats[t][i][j]]
    return label, fwd, bwd, bridges


def _break_rewire(a, rng, rounds=12):
    """Structure-breaking null: move bridge (return-path) edges to random empty
    slots in the same layer, preserving per-layer edge counts, until the return
    path is destroyed or rounds are exhausted. Negatives (no bridge) unchanged."""
    mats = np.array(a, copy=True)
    label0, _, _, _ = _reach_fwd_bwd(mats)
    if label0 == 0:
        return mats, 0
    for _ in range(rounds):
        label, _, _, bridges = _reach_fwd_bwd(mats)
        if label == 0:
            return mats, 1
        moved = False
        for (t, i, j) in bridges:
            layer = mats[t]
            empty = [(x, y) for x in range(3) for y in range(3) if layer[x][y] == 0]
            if not empty:
                continue
            x, y = empty[rng.integers(len(empty))]
            layer[i][j] = 0
            layer[x][y] = 1
            moved = True
            break
        if not moved:
            return mats, 0
    label, _, _, _ = _reach_fwd_bwd(mats)
    return mats, int(label != label0)


def _create_rewire(a, rng, rounds=12):
    """Structure-breaking null (reverse direction): move a non-bridge edge onto a
    missing bridge slot (i in fwd[t], j in bwd[t+1]) to CREATE a return path,
    preserving per-layer edge counts. Positives stay positive (donor is chosen
    among non-bridge edges when possible)."""
    mats = np.array(a, copy=True)
    label0, _, _, _ = _reach_fwd_bwd(mats)
    if label0 == 1:
        return mats, 0
    for _ in range(rounds):
        label, fwd, bwd, bridges = _reach_fwd_bwd(mats)
        if label == 1:
            return mats, 1
        bridge_set = set(bridges)
        cands = [(t, i, j) for t in range(len(mats)) for i in fwd[t] for j in bwd[t + 1]
                 if mats[t][i][j] == 0]
        rng.shuffle(cands)
        moved = False
        for (t, i, j) in cands:
            layer = mats[t]
            donors = [(x, y) for x in range(3) for y in range(3)
                      if layer[x][y] == 1 and (t, x, y) not in bridge_set]
            if not donors:
                donors = [(x, y) for x in range(3) for y in range(3) if layer[x][y] == 1]
            if not donors:
                continue
            x, y = donors[rng.integers(len(donors))]
            layer[x][y] = 0
            layer[i][j] = 1
            moved = True
            break
        if not moved:
            return mats, 0
    label, _, _, _ = _reach_fwd_bwd(mats)
    return mats, int(label != label0)


def part_B(counter):
    out = {"prereg_length_ladder": [], "balanced_structure_breaking": []}
    # --- ladder at the preregistered test lengths (comparability with summary.json)
    for seed in (17, 18, 19):
        for L in (20, 40, 80):
            x, y, factors = T.make_task("reach", seed, L=L, n=1024)
            te_f, te_y = factors[768:], y[768:]
            n = len(te_y)
            p1 = float(te_y.mean())
            maj = max(p1, 1.0 - p1)
            clean = T.coprocessor_reach(np.array(te_f))
            rng = np.random.default_rng(seed + 1000)
            scr = np.array([a[rng.permutation(len(a))] for a in te_f])
            y_op = T.coprocessor_reach(scr)
            rew = []
            for a in te_f:
                layers = []
                for m in a:
                    k = int(m.sum())
                    flat = np.zeros(9, dtype=np.int64)
                    if k:
                        flat[rng.choice(9, size=k, replace=False)] = 1
                    layers.append(flat.reshape(3, 3))
                rew.append(np.array(layers))
            y_dp = T.coprocessor_reach(np.array(rew))
            out["prereg_length_ladder"].append({
                "seed": seed, "L": L, "n_test": n,
                "p_label1": p1, "majority_baseline_acc": maj,
                "clean_coprocessor_acc": float((clean == te_y).mean()),
                "order_permutation_agreement": float((y_op == te_y).mean()),
                "order_permutation_flip_rate": float((y_op != te_y).mean()),
                "dist_preserving_rewire_agreement": float((y_dp == te_y).mean()),
                "dist_preserving_rewire_flip_rate": float((y_dp != te_y).mean()),
            })
            counter["tokens"] += n * L * 3
            check(float((clean == te_y).mean()) == 1.0,
                  f"clean coprocessor exact on reach seed={seed} L={L}")

    # --- balanced structure-breaking evaluation (positives exist only at small L)
    for L in (10, 20):
        for seed in (17, 18, 19):
            x, y, factors = T.make_task("reach", seed, L=L, n=4096)
            rng = np.random.default_rng(seed + 5000)
            pos = [i for i in range(len(y)) if y[i] == 1]
            neg = [i for i in range(len(y)) if y[i] == 0]
            if not pos:
                out["balanced_structure_breaking"].append({
                    "seed": seed, "L": L, "error": "no positive examples generated"})
                continue
            cap = min(len(pos), 256)
            pos = list(rng.choice(pos, size=cap, replace=False))
            neg = list(rng.choice(neg, size=cap, replace=False))
            idx = np.array(pos + neg)
            bal_f = [factors[i] for i in idx]
            bal_y = y[idx]
            n_pos = int(bal_y.sum())
            clean = T.coprocessor_reach(np.array(bal_f))
            brk, brk_flip = [], []
            crt, crt_flip = [], []
            for a in bal_f:
                m1, f1 = _break_rewire(a, rng)
                brk.append(m1)
                brk_flip.append(f1)
                m2, f2 = _create_rewire(a, rng)
                crt.append(m2)
                crt_flip.append(f2)
            y_brk = T.coprocessor_reach(np.array(brk))
            y_crt = T.coprocessor_reach(np.array(crt))
            both = [(_break_rewire(a, rng)[0]) for a in crt]
            y_both = T.coprocessor_reach(np.array(both))
            pos_mask = bal_y == 1
            neg_mask = bal_y == 0
            out["balanced_structure_breaking"].append({
                "seed": seed, "L": L, "n_balanced": int(len(idx)),
                "n_pos": n_pos, "n_neg": int((~pos_mask).sum()),
                "clean_coprocessor_acc": float((clean == bal_y).mean()),
                "break_null_flip_rate_on_positives": float(np.mean(np.array(brk_flip)[pos_mask])),
                "break_null_flip_rate_on_negatives": float(np.mean(np.array(brk_flip)[neg_mask])),
                "break_null_balanced_agreement": float((y_brk == bal_y).mean()),
                "create_null_flip_rate_on_negatives": float(np.mean(np.array(crt_flip)[neg_mask])),
                "create_null_flip_rate_on_positives": float(np.mean(np.array(crt_flip)[pos_mask])),
                "create_null_balanced_agreement": float((y_crt == bal_y).mean()),
                "break_then_create_balanced_agreement": float((y_both == bal_y).mean()),
                "chance_level": 0.5,
            })
            counter["tokens"] += len(idx) * L * 4
    return out


# ---------------------------------------------------------------------------
# Part C: router diagnosis
# ---------------------------------------------------------------------------
class TypedRouter(torch.nn.Module):
    def __init__(self, in_dim, n_classes, hid=32):
        super().__init__()
        self.pool = torch.nn.Linear(in_dim, hid, bias=False)
        self.head = torch.nn.Linear(hid, n_classes, bias=False)

    def forward(self, feat):
        return self.head(torch.tanh(self.pool(feat)))


def _typed_features(x):
    """Order-sensitive typed-grammar features: mean pool + first token + last
    (query) token + per-slot activity signature."""
    act = (x != 0).any(dim=1).float()
    return torch.cat([x.mean(dim=1), x[:, 0, :], x[:, -1, :], act], dim=1)


def _oracle_ceiling(feats, labels, ndigits=5):
    """Majority-label-per-identical-feature-vector ceiling on given arrays."""
    keys = {}
    for f, l in zip(feats, labels):
        k = tuple(np.round(f, ndigits))
        keys.setdefault(k, []).append(int(l))
    correct = 0
    for k, ls in keys.items():
        counts = {}
        for l in ls:
            counts[l] = counts.get(l, 0) + 1
        correct += max(counts.values())
    return correct / len(labels)


def _train_router_protocol(model, feats, labels, dev, seed=123, steps=200, batch=64, lr=0.01):
    """Same protocol as train_astra3.py's router block."""
    rng = np.random.default_rng(seed)
    n = len(feats)
    perm = rng.permutation(n)
    feats, labels = feats[perm], labels[perm]
    n_tr = int(n * 0.75)
    opt = torch.optim.Adam(model.parameters(), lr=lr)
    ft = torch.from_numpy(feats).float().to(dev)
    lt = torch.from_numpy(labels).long().to(dev)
    for _ in range(steps):
        idx = rng.integers(0, n_tr, size=batch)
        logits = model(ft[idx])
        loss = torch.nn.functional.cross_entropy(logits, lt[idx])
        opt.zero_grad()
        loss.backward()
        opt.step()
    model.eval()
    with torch.no_grad():
        pred = model(ft[n_tr:]).argmax(-1).cpu().numpy()
    return float((pred == labels[n_tr:]).mean()), feats[n_tr:], labels[n_tr:]


def part_C(dev, counter):
    tasks = ["copy", "reach", "S5", "DAG", "S4xZ2"]
    out = {}
    # C1: copy vs DAG input identity
    xc, yc, fc = T.make_task("copy", 17, L=10, n=1024)
    xd, yd, fd = T.make_task("DAG", 17, L=10, n=1024)
    out["copy_dag_input_identity"] = {
        "x_byte_identical": bool(np.array_equal(xc, xd)),
        "factors_identical": bool(all(np.array_equal(a, b) for a, b in zip(fc, fd))),
        "x_max_abs_diff": float(np.abs(xc - xd).max()),
        "label_agreement": float((yc == yd).mean()),
        "note": ("make_copy and make_dag share one generator; inputs are byte-identical "
                 "while label maps differ (copy: last sign; DAG: rational recurrence). "
                 "No input feature can separate them; routing needs an explicit query/type token."),
    }
    check(np.array_equal(xc, xd), "copy/DAG inputs byte-identical (router label noise confirmed)")

    # C2: build the preregistered router training set (same construction as train_astra3.py)
    rng = np.random.default_rng(123)
    rxs, rys = [], []
    for tid, task in enumerate(tasks):
        x, y, factors = T.make_task(task, 17, L=10, n=1024)
        rxs.append(x)
        rys.append(np.full(x.shape[0], tid, dtype=np.int64))
        N = x.shape[1] - 1
        sx = x.copy()
        p = np.random.default_rng(1000 + tid).permutation(N)
        sx[:, :N] = x[:, p]
        rxs.append(sx)
        rys.append(np.full(sx.shape[0], len(tasks), dtype=np.int64))
    rx = np.concatenate(rxs, axis=0)
    ry = np.concatenate(rys, axis=0)
    counter["tokens"] += len(rx) * rx.shape[1] * 4

    # C2a: pooled-mean permutation invariance
    N = rx.shape[1] - 1
    p = np.random.default_rng(0).permutation(N)
    sx = rx.copy()
    sx[:, :N] = rx[:, p]
    pool_diff = float(np.abs(rx.mean(axis=1) - sx.mean(axis=1)).max())
    out["pooled_mean_permutation_invariance"] = {
        "max_abs_diff_clean_vs_scrambled": pool_diff,
        "note": "router input x.mean(dim=1) is exactly permutation-invariant; the scrambled class is unlearnable from pooled features",
    }
    check(pool_diff == 0.0, "pooled mean exactly permutation-invariant")

    # C2b: reproduce the preregistered router (pooled features) + oracle ceiling
    router = M.Router(len(tasks)).to(dev)
    acc_pooled, te_f, te_l = _train_router_protocol(router, rx, ry, dev)
    pooled_feats = rx.mean(axis=1)
    ceil_pooled = _oracle_ceiling(pooled_feats, ry)
    out["pooled_router"] = {
        "test_accuracy_reproduced": acc_pooled,
        "oracle_ceiling_on_pooled_features": ceil_pooled,
        "preregistered_value": 0.48515625,
        "note": "observed accuracy sits at the Bayes ceiling implied by (a) permutation-invariant pooling and (b) copy/DAG input identity",
    }

    # C3: typed-grammar (order-sensitive) feature probe, same protocol
    typed = _typed_features(torch.from_numpy(rx)).numpy()
    trouter = TypedRouter(typed.shape[1], len(tasks) + 1).to(dev)
    acc_typed, _, _ = _train_router_protocol(trouter, typed, ry, dev)
    ceil_typed = _oracle_ceiling(typed, ry)
    # extended-training probe: same features, 10x steps, to separate
    # "information absent" from "lightweight protocol underfits"
    trouter2 = TypedRouter(typed.shape[1], len(tasks) + 1).to(dev)
    acc_typed_ext, _, _ = _train_router_protocol(trouter2, typed, ry, dev, steps=2000)
    out["typed_feature_router"] = {
        "feature_dim": int(typed.shape[1]),
        "features": "mean pool + first token + last(query) token + per-slot activity",
        "test_accuracy_same_protocol_200_steps": acc_typed,
        "test_accuracy_extended_2000_steps": acc_typed_ext,
        "oracle_ceiling_on_typed_features": ceil_typed,
        "note": ("order-sensitive features raise the achievable ceiling (scrambled class becomes "
                 "learnable); the residual ceiling gap is the copy/DAG input identity, which no "
                 "input feature can fix (needs an explicit query/type token in the task design). "
                 "The gap between same-protocol accuracy and the ceiling measures how much the "
                 "lightweight 200-step protocol underfits the richer features."),
    }
    return out


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
def main():
    t0 = time.time()
    nvml = NVML()
    sampler = PowerSampler(nvml)
    sampler.start()

    dev = torch.device("cuda")
    torch.cuda.set_per_process_memory_fraction(0.0625)  # hard cap: 512 MiB of 8 GiB
    torch.cuda.reset_peak_memory_stats()
    counter = {"tokens": 0}

    summary_path = os.path.join(RESULTS_DIR, "summary.json")
    summary_sha_before = None
    if os.path.exists(summary_path):
        import hashlib
        summary_sha_before = hashlib.sha256(open(summary_path, "rb").read()).hexdigest()

    prereg_sha = open(os.path.join(HERE, "PREREGISTRATION.sha256")).read().split()[0]
    import hashlib
    prereg_actual = hashlib.sha256(open(os.path.join(HERE, "PREREGISTRATION.json"), "rb").read()).hexdigest()
    check(prereg_sha == prereg_actual, "PREREGISTRATION.json matches preregistered SHA-256")

    print(f"[nvml] device={nvml.name()}", flush=True)
    print("[part A] width-scaling lambda rules ...", flush=True)
    part_a = part_A(dev, counter)
    print(f"[part A] done t={time.time()-t0:.1f}s", flush=True)
    print("[part B] reach null ladder ...", flush=True)
    part_b = part_B(counter)
    print(f"[part B] done t={time.time()-t0:.1f}s", flush=True)
    print("[part C] router diagnosis ...", flush=True)
    part_c = part_C(dev, counter)
    print(f"[part C] done t={time.time()-t0:.1f}s", flush=True)

    elapsed = time.time() - t0
    sampler.stop()
    pw = [s for s in sampler.samples if s == s]
    avg_power = float(sum(pw) / len(pw)) if pw else float("nan")
    joules = avg_power * elapsed if pw else float("nan")
    tokens = counter["tokens"]
    peak_mib = torch.cuda.max_memory_allocated() / (1024 ** 2)
    peak_reserved_mib = torch.cuda.max_memory_reserved() / (1024 ** 2)
    nvml_mem_mib = nvml.mem_mib()

    summary_sha_after = None
    if os.path.exists(summary_path):
        summary_sha_after = hashlib.sha256(open(summary_path, "rb").read()).hexdigest()
    check(summary_sha_before == summary_sha_after, "results/summary.json untouched by post-hoc run")

    torch.cuda.empty_cache()
    nvml_mem_after_cleanup = nvml.mem_mib()

    nulls = part_a["shuffled_label_nulls"]
    max_null_r2 = max(n["test_r2"] for n in nulls) if nulls else float("nan")
    min_null_r2 = min(n["test_r2"] for n in nulls) if nulls else float("nan")
    check(max_null_r2 < 0.05,
          f"shuffled-label nulls show no positive skill (max R2 {max_null_r2:.4f}; "
          f"min R2 {min_null_r2:.4f}; negative R2 = anti-skill growing with df_eff/n)")
    worst_resid = max(f["whitening_residual"] for f in part_a["fits"])
    check(worst_resid < 1e-3, f"whitening residual small (max {worst_resid:.2e})")

    result = {
        "schema": "astra3.multilane.posthoc_ablation.v1",
        "label": "POST-HOC ABLATION - NOT PREREGISTERED. Preregistered results live verbatim in results/summary.json (untouched; sha256 verified before/after).",
        "preregistration_sha256": prereg_sha,
        "device": nvml.name(),
        "elapsed_s": round(elapsed, 3),
        "peak_vram_mib_torch_allocated": round(peak_mib, 2),
        "peak_vram_mib_torch_reserved": round(peak_reserved_mib, 2),
        "nvml_memory_used_mib_at_exit": round(nvml_mem_mib, 2) if nvml_mem_mib == nvml_mem_mib else None,
        "nvml_memory_used_mib_after_cleanup": (round(nvml_mem_after_cleanup, 2)
                                               if nvml_mem_after_cleanup == nvml_mem_after_cleanup else None),
        "vram_note": ("torch peak allocated/reserved are this process only; the NVML device-wide "
                      "reading includes any co-tenant process and the CUDA context. GPU total is "
                      "8192 MiB; per-process fraction cap 0.0625 = 512 MiB."),
        "nvml_power_samples": {
            "n_samples": len(pw), "interval_s": 0.25,
            "avg_w": round(avg_power, 3) if pw else None,
            "min_w": round(min(pw), 3) if pw else None,
            "max_w": round(max(pw), 3) if pw else None,
        },
        "nvml_avg_power_w": round(avg_power, 3) if pw else None,
        "energy_wh_run": (joules / 3600.0) if pw else None,
        "energy_j_per_tok": (joules / tokens) if pw and tokens else None,
        "energy_tok_per_j": (tokens / joules) if pw and joules else None,
        "energy_methodology": (
            "NVML board-level power sampled every 0.25 s on an RTX 3080 Laptop GPU during a "
            "short run; includes non-compute board power; not a calibrated energy meter. "
            "token = one input row (feature vector) processed in a fit/eval/training pass; "
            "counted per part in code. Laptop GPU clocks/thermals make short-run energy noisy."
        ),
        "tokens_processed": tokens,
        "integrity_checks": CHECKS,
        "part_A_width_scaling_lambda_rules": part_a,
        "part_B_reach_null_ladder": part_b,
        "part_C_router_diagnosis": part_c,
    }

    os.makedirs(RESULTS_DIR, exist_ok=True)
    out_path = os.path.join(RESULTS_DIR, "posthoc_ablation.json")
    with open(out_path, "w") as f:
        json.dump(result, f, indent=2, sort_keys=True)
    print(f"[done] wrote {out_path}", flush=True)
    print(f"[nvml] avg_power={avg_power:.2f} W over {len(pw)} samples; energy_wh={joules/3600.0:.6f}", flush=True)
    print(f"[gpu] peak_allocated={peak_mib:.2f} MiB; nvml_used_at_exit={nvml_mem_mib:.1f} MiB", flush=True)
    print(f"[time] elapsed={elapsed:.1f}s", flush=True)

    nvml.shutdown()
    print(f"[gpu] allocated_after_cleanup={torch.cuda.memory_allocated()/1024:.1f} KiB; "
          f"nvml_used_after_cleanup={nvml_mem_after_cleanup:.1f} MiB", flush=True)


if __name__ == "__main__":
    main()
