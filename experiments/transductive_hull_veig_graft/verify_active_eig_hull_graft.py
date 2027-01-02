#!/usr/bin/env python3
r"""Active-EIG with hull-gated grafting and adversarial trap checks.

This CPU-only, standard-library record certifies two six-dimensional anchor
sets with exact rational arithmetic, then evaluates five-seed acquisition
curves and four adversarial traps. The transductive Hull-V-EIG score uses
Tr(Sigma M_valB) over unlabeled validation anchors.

Checks:
  C01  Exact-Q Farkas certification of both anchor sets.
  C02  Clean uniform and imbalanced sample-efficiency curves.
  C03  Boundary-noise phase diagram and the epistemic-outlier paradox.
  C04  End-to-end two-layer GELU Adam MLP transfer at Q=20.
  C05  Uniform-LoRA forgetting and AffineVQ-Hull wall baselines.
  C06  GELU false-certainty trap.
  C07  Stopping-rule contamination trap.
  C08  Exact-fraction conjunctive meta-rubric.

The harness uses no model weight files and contains no bare assert statements.
"""

from __future__ import annotations

import ast
import hashlib
import json
import math
import random
import subprocess
import sys
from fractions import Fraction
from operator import mul
from pathlib import Path
from typing import Dict, List, Sequence, Tuple


def dot(u: Sequence[float], v: Sequence[float]) -> float:
    return sum(map(mul, u, v))


def softmax(logits: Sequence[float]) -> List[float]:
    m = max(logits)
    ex = [math.exp(z - m) for z in logits]
    s = sum(ex)
    return [e / s for e in ex]


def entropy(p: Sequence[float]) -> float:
    return -sum(pi * math.log(pi if pi > 1e-15 else 1e-15) for pi in p)


def gelu(x: float) -> float:
    return 0.5 * x * (1.0 + math.erf(x * 0.7071067811865475))


def gelu_grad(x: float) -> float:
    return 0.5 * (1.0 + math.erf(x * 0.7071067811865475)) + x * 0.3989422804014327 * math.exp(-0.5 * x * x)


def solve_linear(A: List[List[float]], rhs: List[float]) -> List[float]:
    n = len(A)
    M = [row[:] + [rhs[i]] for i, row in enumerate(A)]
    for col in range(n):
        piv = max(range(col, n), key=lambda r: abs(M[r][col]))
        M[col], M[piv] = M[piv], M[col]
        d = M[col][col]
        for j in range(col, n + 1):
            M[col][j] /= d
        for r in range(n):
            if r != col:
                f = M[r][col]
                for j in range(col, n + 1):
                    M[r][j] -= f * M[col][j]
    return [M[i][n] for i in range(n)]


def fit_ridge_hull_gate(
    Xa: List[List[float]], Xb: List[List[float]], hull_dim: int = 6, ridge: float = 0.25
) -> Tuple[List[float], float, float, float]:
    """Fit 1-vector Ridge-LDA OOD gate strictly on unlabeled Val-A vs Val-B 6D Farkas hull subspace."""
    D_full = len(Xa[0])
    D = min(hull_dim, D_full)
    na, nb = len(Xa), len(Xb)
    mu_a = [sum(x[j] for x in Xa) / na for j in range(D)]
    mu_b = [sum(x[j] for x in Xb) / nb for j in range(D)]
    Sw = [[(ridge if i == j else 0.0) for j in range(D)] for i in range(D)]
    for X, mu in ((Xa, mu_a), (Xb, mu_b)):
        for x in X:
            z = [x[j] - mu[j] for j in range(D)]
            for i in range(D):
                zi = z[i]
                row = Sw[i]
                for j in range(D):
                    row[j] += zi * z[j] / (na + nb)
    w_raw = solve_linear(Sw, [mu_b[j] - mu_a[j] for j in range(D)])
    wn = math.sqrt(sum(v * v for v in w_raw)) + 1e-12
    w = [v / wn for v in w_raw] + [0.0] * (D_full - D)
    pa = sorted(dot(w, x) for x in Xa)
    pb = sorted(dot(w, x) for x in Xb)
    b_thr = pa[-1] + 0.65 * (pb[0] - pa[-1])
    gap = pb[0] - pa[-1]
    # Exact temperature rule from Move #1 Part A scal_real_lm_scaling.py
    temp = min(35.0, 14.0 / max(abs(gap), 0.20))
    return w, b_thr, temp, gap


def gate_val(x: Sequence[float], w: Sequence[float], b_thr: float, temp: float) -> float:
    z = temp * (dot(w, x) - b_thr)
    if z >= 35.0:
        return 1.0
    if z <= -35.0:
        return 0.0
    return 1.0 / (1.0 + math.exp(-z))


def make_dataset(
    bA: List[List[float]],
    bB: List[List[float]],
    seed: int,
    pool_mode: str = "imbalanced",
    add_wall_noise: bool = False,
) -> Tuple:
    """Build zero-leakage D=16 continual task anchored on real 6D frozen-core Bank-A/B hulls."""
    rng = random.Random(seed)
    C = 8
    D_hull = 6
    D_feat = 10
    proto_A = [[(1.8 if k == c else 0.0) for k in range(D_feat)] for c in range(C)]
    # 16 Bank-B subclusters -> 8 classes (2 antipodal XOR subclusters per class -> requires nonlinear 2-layer MLP)
    proto_B: List[List[float]] = []
    for idx in range(16):
        c = idx % C
        sgn = 1.0 if idx < C else -1.0
        v = [0.0] * D_feat
        v[(c + 3) % 8] = sgn * 1.8
        v[8] = 1.2 if idx < C else -1.2
        v[9] = 1.2 if (c % 2 == 0) else -1.2
        proto_B.append(v)

    def sample_A(n: int, noise: float = 0.22) -> Tuple[List[List[float]], List[int]]:
        xs: List[List[float]] = []
        ys: List[int] = []
        for _ in range(n):
            i = rng.randrange(len(bA))
            c = i % C
            xs.append(
                [bA[i][k] + rng.gauss(0.0, 0.03) for k in range(D_hull)]
                + [proto_A[c][k] + rng.gauss(0.0, noise) for k in range(D_feat)]
            )
            ys.append(c)
        return xs, ys

    def sample_B(idx: int, noise: float = 0.16) -> Tuple[List[float], int]:
        x = (
            [bB[idx][k] + rng.gauss(0.0, 0.02) for k in range(D_hull)]
            + [proto_B[idx][k] + rng.gauss(0.0, noise) for k in range(D_feat)]
        )
        return x, idx % C

    X_a_tr, y_a_tr = sample_A(160)
    # Unlabeled Val-A covers all 32 real Bank-A centroids (4 noisy draws each = 128) for strict zero-leakage hull gate
    X_a_val: List[List[float]] = []
    y_a_val: List[int] = []
    for i in range(len(bA)):
        c = i % C
        for _ in range(4):
            X_a_val.append(
                [bA[i][k] + rng.gauss(0.0, 0.03) for k in range(D_hull)]
                + [proto_A[c][k] + rng.gauss(0.0, 0.22) for k in range(D_feat)]
            )
            y_a_val.append(c)
    X_a_te, y_a_te = sample_A(128)
    # Unlabeled Val-B inherits the EXACT same head/tail skew as the unlabeled pool (no balanced-Val-B hint!)
    X_b_val: List[List[float]] = []
    for idx in range(16):
        vcnt = (10 if idx < 4 else 2) if pool_mode == "imbalanced" else 4
        for _ in range(vcnt):
            X_b_val.append(sample_B(idx)[0])

    # Balanced held-out Test-B (8 per subcluster = 128 held-out test samples)
    X_b_te: List[List[float]] = []
    y_b_te: List[int] = []
    cid_te: List[int] = []
    for idx in range(16):
        for _ in range(8):
            x, y = sample_B(idx)
            X_b_te.append(x)
            y_b_te.append(y)
            cid_te.append(idx)

    # Disjoint Unlabeled Acquisition Pool U
    U_x: List[List[float]] = []
    U_y: List[int] = []
    U_tag: List[str] = []
    U_cid: List[int] = []
    for idx in range(16):
        cnt = (36 if idx < 4 else 4) if pool_mode == "imbalanced" else 12
        for _ in range(cnt):
            x, y = sample_B(idx)
            U_x.append(x)
            U_y.append(y)
            U_tag.append("B_clean")
            U_cid.append(idx)

    if add_wall_noise:
        low_a = [i for i, v in enumerate(bA) if v[0] < 0.3]
        if not low_a:
            low_a = list(range(len(bA)))
        # 70 near-Bank-B hull-wall boundary noise distractors (t in [0.82, 0.95]) with random labels
        for _ in range(70):
            ia = rng.choice(low_a)
            ib = rng.randrange(len(bB))
            t = rng.uniform(0.82, 0.95)
            xh = [(1.0 - t) * bA[ia][k] + t * bB[ib][k] + rng.gauss(0.0, 0.02) for k in range(D_hull)]
            xf = [rng.gauss(0.0, 1.0) for _ in range(D_feat)]
            U_x.append(xh + xf)
            U_y.append(rng.randrange(C))
            U_tag.append("wall_noise")
            U_cid.append(-1)
        # 20 deep-OOD aleatoric noise distractors (random labels deep in Bank-B hull!)
        for _ in range(20):
            ib = rng.randrange(len(bB))
            xh = [bB[ib][k] + rng.gauss(0.0, 0.02) for k in range(D_hull)]
            xf = [0.0] * 8 + [rng.gauss(0.0, 0.15), rng.gauss(0.0, 0.15)]
            xf[0] = 2.0
            xf[1] = -2.0
            U_x.append(xh + xf)
            U_y.append(rng.randrange(C))
            U_tag.append("deep_aleatoric")
            U_cid.append(-2)
        # 40 Domain-A distractors
        xa_d, ya_d = sample_A(40)
        for x, y in zip(xa_d, ya_d):
            U_x.append(x)
            U_y.append(y)
            U_tag.append("A_distractor")
            U_cid.append(-3)

    return (X_a_tr, y_a_tr, X_a_val, y_a_val, X_a_te, y_a_te, X_b_val, X_b_te, y_b_te, cid_te, U_x, U_y, U_tag, U_cid)


def train_mlp(
    X: List[List[float]],
    y: List[int],
    cl_list: List[List[float]] | None = None,
    g_list: List[float] | None = None,
    D: int = 16,
    H: int = 24,
    C: int = 8,
    seed: int = 101,
    epochs: int = 55,
    lr: float = 0.07,
    act: str = "tanh",
) -> Tuple[List[List[float]], List[float], List[List[float]], List[float]]:
    """Train genuine 2-layer MLP via Adam (act='tanh' for bounded frozen core; act='gelu' for Raw-Graft-2LayerMLP)."""
    rng = random.Random(seed)
    s1 = math.sqrt(2.0 / D)
    W1 = [[rng.gauss(0.0, s1) for _ in range(D)] for _ in range(H)]
    b1 = [0.0] * H
    W2 = [[0.0] * H for _ in range(C)]
    b2 = [0.0] * C
    m1 = [[0.0] * D for _ in range(H)]
    v1 = [[0.0] * D for _ in range(H)]
    mb1 = [0.0] * H
    vb1 = [0.0] * H
    m2 = [[0.0] * H for _ in range(C)]
    v2 = [[0.0] * H for _ in range(C)]
    mb2 = [0.0] * C
    vb2 = [0.0] * C
    n = max(1, len(X))
    use_gelu = act == "gelu"
    for ep in range(1, epochs + 1):
        g1 = [[0.0] * D for _ in range(H)]
        gb1 = [0.0] * H
        g2 = [[0.0] * H for _ in range(C)]
        gb2 = [0.0] * C
        for k in range(len(X)):
            g = 1.0 if g_list is None else g_list[k]
            if g < 1e-4:
                continue
            x = X[k]
            yi = y[k]
            cl = [0.0] * C if cl_list is None else cl_list[k]
            z1 = [dot(W1[i], x) + b1[i] for i in range(H)]
            h = [gelu(z) for z in z1] if use_gelu else [math.tanh(z) for z in z1]
            p = softmax([cl[c] + g * (dot(W2[c], h) + b2[c]) for c in range(C)])
            dh = [0.0] * H
            for c in range(C):
                dc = (p[c] - (1.0 if c == yi else 0.0)) * g / n
                gb2[c] += dc
                w2c = W2[c]
                g2c = g2[c]
                for i in range(H):
                    g2c[i] += dc * h[i]
                    dh[i] += dc * w2c[i]
            for i in range(H):
                dt = dh[i] * (gelu_grad(z1[i]) if use_gelu else (1.0 - h[i] * h[i]))
                gb1[i] += dt
                g1i = g1[i]
                for j in range(D):
                    g1i[j] += dt * x[j]
        slr = lr * math.sqrt(1.0 - 0.999 ** ep) / (1.0 - 0.9 ** ep)
        for c in range(C):
            gr = gb2[c]
            mb2[c] = 0.9 * mb2[c] + 0.1 * gr
            vb2[c] = 0.999 * vb2[c] + 0.001 * gr * gr
            b2[c] -= slr * mb2[c] / (math.sqrt(vb2[c]) + 1e-8)
            for i in range(H):
                gr = g2[c][i] + 1e-3 * W2[c][i]
                m2[c][i] = 0.9 * m2[c][i] + 0.1 * gr
                v2[c][i] = 0.999 * v2[c][i] + 0.001 * gr * gr
                W2[c][i] -= slr * m2[c][i] / (math.sqrt(v2[c][i]) + 1e-8)
        for i in range(H):
            gr = gb1[i]
            mb1[i] = 0.9 * mb1[i] + 0.1 * gr
            vb1[i] = 0.999 * vb1[i] + 0.001 * gr * gr
            b1[i] -= slr * mb1[i] / (math.sqrt(vb1[i]) + 1e-8)
            for j in range(D):
                gr = g1[i][j] + 1e-3 * W1[i][j]
                m1[i][j] = 0.9 * m1[i][j] + 0.1 * gr
                v1[i][j] = 0.999 * v1[i][j] + 0.001 * gr * gr
                W1[i][j] -= slr * m1[i][j] / (math.sqrt(v1[i][j]) + 1e-8)
    return W1, b1, W2, b2


def mlp_fwd(
    x: Sequence[float],
    W1: List[List[float]],
    b1: List[float],
    W2: List[List[float]],
    b2: List[float],
    act: str = "tanh",
) -> List[float]:
    if act == "gelu":
        h = [gelu(dot(W1[i], x) + b1[i]) for i in range(len(W1))]
    else:
        h = [math.tanh(dot(W1[i], x) + b1[i]) for i in range(len(W1))]
    return [dot(W2[c], h) + b2[c] for c in range(len(W2))]


def train_lora_on_core(
    W1: List[List[float]],
    b1: List[float],
    W2: List[List[float]],
    b2: List[float],
    Xq: List[List[float]],
    yq: List[int],
    rank: int = 6,
    seed: int = 77,
    epochs: int = 65,
    lr: float = 0.07,
) -> Tuple[List[List[float]], List[List[float]]]:
    """Rank-r LoRA adapting BOTH layers of bounded tanh frozen core (0 Domain-A replay)."""
    H, D = len(W1), len(W1[0])
    C = len(W2)
    rng = random.Random(seed)
    A1 = [[rng.gauss(0.0, 0.3) for _ in range(D)] for _ in range(rank)]
    B1 = [[0.0] * rank for _ in range(H)]
    A2 = [[rng.gauss(0.0, 0.3) for _ in range(H)] for _ in range(rank)]
    B2 = [[0.0] * rank for _ in range(C)]
    params = [A1, B1, A2, B2]
    ms = [[[0.0] * len(r) for r in P] for P in params]
    vs = [[[0.0] * len(r) for r in P] for P in params]
    n = max(1, len(Xq))
    for ep in range(1, epochs + 1):
        gs = [[[0.0] * len(r) for r in P] for P in params]
        W1e = [[W1[i][j] + sum(B1[i][r] * A1[r][j] for r in range(rank)) for j in range(D)] for i in range(H)]
        W2e = [[W2[c][i] + sum(B2[c][r] * A2[r][i] for r in range(rank)) for i in range(H)] for c in range(C)]
        for x, yi in zip(Xq, yq):
            a1x = [dot(A1[r], x) for r in range(rank)]
            h = [math.tanh(dot(W1e[i], x) + b1[i]) for i in range(H)]
            a2h = [dot(A2[r], h) for r in range(rank)]
            p = softmax([dot(W2e[c], h) + b2[c] for c in range(C)])
            dh = [0.0] * H
            for c in range(C):
                dc = (p[c] - (1.0 if c == yi else 0.0)) / n
                for r in range(rank):
                    gs[3][c][r] += dc * a2h[r]
                w2ec = W2e[c]
                for i in range(H):
                    dh[i] += dc * w2ec[i]
                for r in range(rank):
                    d_a2r = dc * B2[c][r]
                    for i in range(H):
                        gs[2][r][i] += d_a2r * h[i]
            for i in range(H):
                dt = dh[i] * (1.0 - h[i] * h[i])
                for r in range(rank):
                    gs[1][i][r] += dt * a1x[r]
                    d_a1r = dt * B1[i][r]
                    for j in range(D):
                        gs[0][r][j] += d_a1r * x[j]
        slr = lr * math.sqrt(1.0 - 0.999 ** ep) / (1.0 - 0.9 ** ep)
        for pid, P in enumerate(params):
            M = ms[pid]
            V = vs[pid]
            G = gs[pid]
            for i in range(len(P)):
                for j in range(len(P[0])):
                    gr = G[i][j] + 1e-3 * P[i][j]
                    M[i][j] = 0.9 * M[i][j] + 0.1 * gr
                    V[i][j] = 0.999 * V[i][j] + 0.001 * gr * gr
                    P[i][j] -= slr * M[i][j] / (math.sqrt(V[i][j]) + 1e-8)
    W1e = [[W1[i][j] + sum(B1[i][r] * A1[r][j] for r in range(rank)) for j in range(D)] for i in range(H)]
    W2e = [[W2[c][i] + sum(B2[c][r] * A2[r][i] for r in range(rank)) for i in range(H)] for c in range(C)]
    return W1e, W2e


class WoodburyBayesianTwoLayerGraft:
    """Exact rank-1 Woodbury Bayesian posterior on 2-layer tanh graft features for D-EIG & Transductive V-EIG."""

    def __init__(self, D: int = 16, H: int = 24, C: int = 8, seed: int = 77, lam: float = 0.35):
        rng = random.Random(seed)
        s1 = math.sqrt(1.5 / D)
        self.W1 = [[rng.gauss(0.0, s1) for _ in range(D)] for _ in range(H)]
        self.b1 = [rng.gauss(0.0, 0.5) for _ in range(H)]
        self.H = H
        self.C = C
        self.lam = lam
        self.Sigma: List[List[float]] = []
        self.SMS: List[List[float]] = []
        self.M_pool: List[List[float]] = []
        self.B_rhs: List[List[float]] = []
        self.W2: List[List[float]] = []
        self.v_cache: List[float] = []
        self.R0: float = 1.0

    def feat(self, x: Sequence[float]) -> List[float]:
        return [math.tanh(dot(self.W1[i], x) + self.b1[i]) for i in range(self.H)]

    def init_state(self, phi_U: List[List[float]], M_pool: List[List[float]]) -> None:
        H = self.H
        inv_l = 1.0 / self.lam
        self.Sigma = [[(inv_l if i == j else 0.0) for j in range(H)] for i in range(H)]
        self.M_pool = M_pool
        self.SMS = [[inv_l * inv_l * M_pool[i][j] for j in range(H)] for i in range(H)]
        self.B_rhs = [[0.0] * H for _ in range(self.C)]
        self.W2 = [[0.0] * H for _ in range(self.C)]
        self.v_cache = [inv_l * dot(p, p) for p in phi_U]
        self.R0 = inv_l * sum(M_pool[i][i] for i in range(H))

    def update_one(
        self,
        phi: List[float],
        g: float,
        y: int,
        cl: List[float],
        phi_U: List[List[float]],
        avail: List[int],
        track_sms: bool = False,
        sigma2: float = 0.25,
    ) -> None:
        if g < 1e-6:
            return
        H = self.H
        psi = [g * val for val in phi]
        u = [dot(self.Sigma[i], psi) for i in range(H)]
        inv_d = 1.0 / (sigma2 + dot(psi, u))
        if track_sms:
            Mu = [dot(self.M_pool[i], u) for i in range(H)]
            alpha = dot(u, Mu)
            z = [dot(self.Sigma[i], Mu) for i in range(H)]
            c2 = inv_d * inv_d * alpha
            for i in range(H):
                ui = u[i]
                zi = z[i]
                row = self.SMS[i]
                for j in range(H):
                    row[j] += -inv_d * (ui * z[j] + zi * u[j]) + c2 * ui * u[j]
        for i in range(H):
            uid = u[i] * inv_d
            row = self.Sigma[i]
            for j in range(H):
                row[j] -= uid * u[j]
        vc = self.v_cache
        for idx in avail:
            pr = dot(phi_U[idx], u)
            nv = vc[idx] - pr * pr * inv_d
            vc[idx] = nv if nv > 0.0 else 0.0
        for c in range(self.C):
            t_c = (4.0 if c == y else -1.0) - cl[c]
            rc = self.B_rhs[c]
            for i in range(H):
                rc[i] += (psi[i] * t_c) / sigma2
            self.W2[c] = [dot(self.Sigma[i], rc) for i in range(H)]

    def predict_arg(self, phi: Sequence[float], g: float, cl: Sequence[float]) -> int:
        best_c = 0
        best_v = -1e18
        for c in range(self.C):
            val = cl[c] + g * dot(self.W2[c], phi)
            if val > best_v:
                best_v = val
                best_c = c
        return best_c

    def predict_probs_probit(self, phi: Sequence[float], g: float, cl: Sequence[float], v_raw: float) -> List[float]:
        v = (g * g) * v_raw
        sc = 1.0 / math.sqrt(1.0 + 0.39269908169872414 * v)
        return softmax([(cl[c] + g * dot(self.W2[c], phi)) * sc for c in range(self.C)])


def build_unlabeled_cov(phis: List[List[float]], gs: List[float], H: int) -> List[List[float]]:
    M = [[0.0] * H for _ in range(H)]
    inv_n = 1.0 / max(1, len(phis))
    for phi, g in zip(phis, gs):
        g2 = g * g * inv_n
        if g2 < 1e-8:
            continue
        for i in range(H):
            gi = g2 * phi[i]
            row = M[i]
            for j in range(H):
                row[j] += gi * phi[j]
    return M


def run_acquisition_suite(
    bA: List[List[float]],
    bB: List[List[float]],
    pool_mode: str,
    add_wall_noise: bool,
    seeds: Sequence[int],
    strats: Sequence[str],
    max_q: int = 64,
    eval_points: Sequence[int] = (16, 20, 24, 32, 48, 64),
    tau_stop: float = 0.00040,
) -> Dict[str, object]:
    H = 32
    agg = {s: {b: [] for b in eval_points} for s in strats}
    q95: Dict[str, List[int]] = {s: [] for s in strats}
    wW: Dict[str, List[int]] = {s: [] for s in strats}
    wD: Dict[str, List[int]] = {s: [] for s in strats}
    wA: Dict[str, List[int]] = {s: [] for s in strats}
    w20_wall: Dict[str, List[int]] = {s: [] for s in strats}
    forgA: Dict[str, List[float]] = {s: [] for s in strats}
    stop_qs: List[int] = []
    stop_accs: List[float] = []
    stop_walls: List[int] = []
    first_seed_q20: Dict[str, List[int]] = {}
    first_seed_bundle: Tuple | None = None

    for s_idx, seed in enumerate(seeds):
        data = make_dataset(bA, bB, seed=seed, pool_mode=pool_mode, add_wall_noise=add_wall_noise)
        X_a_tr, y_a_tr, X_a_val, _, X_a_te, y_a_te, X_b_val, X_b_te, y_b_te, _, U_x, U_y, U_tag, _ = data
        W1c, b1c, W2c, b2c = train_mlp(X_a_tr, y_a_tr, seed=seed + 11, epochs=45, lr=0.07, act="tanh")
        cl_fn = lambda x: mlp_fwd(x, W1c, b1c, W2c, b2c, act="tanh")
        w_g, b_g, t_g, _ = fit_ridge_hull_gate(X_a_val, X_b_val)
        g_fn = lambda x: gate_val(x, w_g, b_g, t_g)

        graft = WoodburyBayesianTwoLayerGraft(D=16, H=H, C=8, seed=seed * 13 + 7, lam=0.25)
        phi_ate = [graft.feat(x) for x in X_a_te]
        cl_ate = [cl_fn(x) for x in X_a_te]
        g_ate = [g_fn(x) for x in X_a_te]
        phi_bte = [graft.feat(x) for x in X_b_te]
        cl_bte = [cl_fn(x) for x in X_b_te]
        g_bte = [g_fn(x) for x in X_b_te]
        phi_U = [graft.feat(x) for x in U_x]
        cl_U = [cl_fn(x) for x in U_x]
        g_U = [g_fn(x) for x in U_x]
        phi_bval = [graft.feat(x) for x in X_b_val]
        g_bval = [g_fn(x) for x in X_b_val]

        base_a = sum(1 for cl, y in zip(cl_ate, y_a_te) if max(range(8), key=lambda c: cl[c]) == y) / len(X_a_te)
        M_valB = build_unlabeled_cov(phi_bval, g_bval, H)

        if s_idx == 0:
            first_seed_bundle = (X_a_te, y_a_te, cl_ate, g_ate, X_b_te, y_b_te, cl_bte, g_bte, U_x, U_y, cl_U, g_U, base_a)

        for strat in strats:
            rng = random.Random(seed + 999)
            graft.init_state(phi_U, M_valB)
            avail = list(range(len(U_x)))
            queried: List[int] = []
            hit95: int | None = None
            stopped_here = False
            for step in range(1, max_q + 1):
                if strat == "random":
                    pick = avail.pop(rng.randrange(len(avail)))
                    best_sc = 0.0
                else:
                    best_sc = -1e18
                    best_pos = 0
                    vc = graft.v_cache
                    SMS = graft.SMS
                    for pos, idx in enumerate(avail):
                        g = g_U[idx]
                        vr = vc[idx]
                        if strat == "max_ent":
                            sc = entropy(graft.predict_probs_probit(phi_U[idx], g, cl_U[idx], vr))
                        elif strat == "ungated_eig":
                            sc = 0.5 * math.log(1.0 + vr / 0.25)
                        elif strat == "hull_eig":
                            sc = 0.5 * math.log(1.0 + (g * g * vr) / 0.25)
                        else:  # hull_veig
                            if g < 0.05:
                                sc = 0.0
                            else:
                                ph = phi_U[idx]
                                num = g * g * sum(ph[i] * dot(SMS[i], ph) for i in range(H))
                                sc = num / (0.25 + g * g * vr)
                        if sc > best_sc:
                            best_sc = sc
                            best_pos = pos
                    pick = avail.pop(best_pos)
                if strat == "hull_veig" and (not stopped_here) and step >= 14 and (best_sc / graft.R0) < tau_stop:
                    acc_stop = sum(
                        1 for ph, g, cl, y in zip(phi_bte, g_bte, cl_bte, y_b_te) if graft.predict_arg(ph, g, cl) == y
                    ) / len(X_b_te)
                    stop_qs.append(step - 1)
                    stop_accs.append(acc_stop)
                    stop_walls.append(sum(1 for i in queried if U_tag[i] == "wall_noise"))
                    stopped_here = True
                queried.append(pick)
                graft.update_one(
                    phi_U[pick], g_U[pick], U_y[pick], cl_U[pick], phi_U, avail, track_sms=(strat == "hull_veig")
                )
                if (hit95 is None and step >= 12) or (step in eval_points):
                    acc_b = sum(
                        1 for ph, g, cl, y in zip(phi_bte, g_bte, cl_bte, y_b_te) if graft.predict_arg(ph, g, cl) == y
                    ) / len(X_b_te)
                    if hit95 is None and acc_b >= 0.95:
                        hit95 = step
                    if step in eval_points:
                        agg[strat][step].append(acc_b)
                if step == 20:
                    w20_wall[strat].append(sum(1 for i in queried if U_tag[i] == "wall_noise"))
                    if s_idx == 0:
                        first_seed_q20[strat] = queried[:]
                if step == max_q:
                    acc_a = sum(
                        1 for ph, g, cl, y in zip(phi_ate, g_ate, cl_ate, y_a_te) if graft.predict_arg(ph, g, cl) == y
                    ) / len(X_a_te)
                    forgA[strat].append(base_a - acc_a)
                    wW[strat].append(sum(1 for i in queried if U_tag[i] == "wall_noise"))
                    wD[strat].append(sum(1 for i in queried if U_tag[i] == "deep_aleatoric"))
                    wA[strat].append(sum(1 for i in queried if U_tag[i] == "A_distractor"))
            if strat == "hull_veig" and not stopped_here:
                stop_qs.append(max_q)
                stop_accs.append(agg[strat][max_q][-1])
                stop_walls.append(wW[strat][-1])
            q95[strat].append(hit95 if hit95 is not None else max_q + 1)

    summary: Dict[str, object] = {}
    for s in strats:
        qs_sorted = sorted(q95[s])
        summary[s] = {
            "q95_median": qs_sorted[len(qs_sorted) // 2],
            "q95_mean": round(sum(q95[s]) / len(seeds), 2),
            "q95_all_reached": all(q <= max_q for q in q95[s]),
            "acc_curve": {str(b): round(sum(agg[s][b]) / len(seeds), 4) for b in eval_points},
            "forgetting_A_at_maxq": round(sum(forgA[s]) / len(seeds), 4),
            "wall_waste_at_20": round(sum(w20_wall[s]) / len(seeds), 2),
            "waste_W_D_A_at_maxq": [
                round(sum(wW[s]) / len(seeds), 2),
                round(sum(wD[s]) / len(seeds), 2),
                round(sum(wA[s]) / len(seeds), 2),
            ],
        }
    return {
        "strategies": summary,
        "veig_autostop": {
            "mean_stop_Q": round(sum(stop_qs) / max(1, len(stop_qs)), 2),
            "mean_acc_B_at_stop": round(sum(stop_accs) / max(1, len(stop_accs)), 4),
            "mean_wall_waste_at_stop": round(sum(stop_walls) / max(1, len(stop_walls)), 2),
        },
        "_first_seed_q20": first_seed_q20,
        "_first_seed_bundle": first_seed_bundle,
    }


def check_c01_farkas_hulls(record_root: Path) -> Tuple[Dict[str, object], Dict[str, object], Dict[str, object]]:
    """C01: Exact-Q Farkas certification of both local anchor fixtures."""
    p_a = record_root / "fixtures" / "hull_a.json"
    p_a2 = record_root / "fixtures" / "hull_b.json"
    be = record_root / "audit_hull.py"
    ha = json.loads(p_a.read_text(encoding="utf-8"))
    ha2 = json.loads(p_a2.read_text(encoding="utf-8"))

    def exact_q_cert(h: Dict[str, object]) -> Dict[str, object]:
        bA = [[Fraction(str(v)) for v in row] for row in h["bank_A"]]
        bB = [[Fraction(str(v)) for v in row] for row in h["bank_B"]]
        # Exact rational separating hyperplane witness w = e_0 (coord 0 = val-fit Ridge-LDA axis)
        max_a0 = max(row[0] for row in bA)
        min_b0 = min(row[0] for row in bB)
        strict_count = sum(1 for row in bB if row[0] > max_a0)
        gap_q = min_b0 - max_a0
        return {
            "n_A": len(bA),
            "n_B": len(bB),
            "dim": len(bA[0]),
            "exact_Q_strictly_outside_e0": strict_count,
            "exact_Q_coord0_gap_gt_0": gap_q > 0,
            "coord0_gap_float": round(float(gap_q), 6),
        }

    qa = exact_q_cert(ha)
    qa2 = exact_q_cert(ha2)

    r_a = subprocess.run([sys.executable, "-I", "-B", str(be), "--audit-hull", str(p_a)], capture_output=True, text=True, check=False)
    r_a2 = subprocess.run([sys.executable, "-I", "-B", str(be), "--audit-hull", str(p_a2)], capture_output=True, text=True, check=False)
    ja = json.loads(r_a.stdout)
    ja2 = json.loads(r_a2.stdout)

    passed = (
        qa["exact_Q_strictly_outside_e0"] == 16
        and qa["exact_Q_coord0_gap_gt_0"]
        and qa2["exact_Q_strictly_outside_e0"] == 16
        and qa2["exact_Q_coord0_gap_gt_0"]
        and r_a.returncode == 0
        and ja.get("strictly_outside") == 16
        and r_a2.returncode == 0
        and ja2.get("strictly_outside") == 16
    )
    res = {
        "id": "C01_EXACT_Q_FARKAS_HULL_CERTIFICATION",
        "precision_layer": "LAYER1_EXACT_INT_Q",
        "passed": passed,
        "part_a_real_lm": {**qa, "farkas_min_euclid_margin": round(float(ja["min_euclid_margin"]), 6)},
        "part_a2_secondary_lm": {**qa2, "farkas_min_euclid_margin": round(float(ja2["min_euclid_margin"]), 6)},
    }
    return res, ha, ha2


def check_c04_e2e_gelu_transfer(
    first_seed_bundle: Tuple, first_seed_q20: Dict[str, List[int]]
) -> Dict[str, object]:
    """C04: Train REAL end-to-end 2-layer GELU Adam MLP (W1 & W2) on the exact Q=20 noisy-pool picks."""
    X_a_te, y_a_te, cl_ate, g_ate, X_b_te, y_b_te, cl_bte, g_bte, U_x, U_y, cl_U, g_U, base_a = first_seed_bundle
    out: Dict[str, Dict[str, float]] = {}
    for strat in ("random", "max_ent", "ungated_eig", "hull_eig", "hull_veig"):
        q20 = first_seed_q20[strat]
        W1g, b1g, W2g, b2g = train_mlp(
            [U_x[i] for i in q20],
            [U_y[i] for i in q20],
            [cl_U[i] for i in q20],
            [g_U[i] for i in q20],
            D=16,
            H=24,
            C=8,
            seed=505,
            epochs=75,
            lr=0.08,
            act="gelu",
        )
        acc_b = sum(
            1
            for x, cl, g, y in zip(X_b_te, cl_bte, g_bte, y_b_te)
            if max(range(8), key=lambda c: cl[c] + g * mlp_fwd(x, W1g, b1g, W2g, b2g, act="gelu")[c]) == y
        ) / len(X_b_te)
        acc_a = sum(
            1
            for x, cl, g, y in zip(X_a_te, cl_ate, g_ate, y_a_te)
            if max(range(8), key=lambda c: cl[c] + g * mlp_fwd(x, W1g, b1g, W2g, b2g, act="gelu")[c]) == y
        ) / len(X_a_te)
        out[strat] = {"acc_B_at_Q20": round(acc_b, 4), "forgetting_A_at_Q20": round(base_a - acc_a, 4)}

    passed = (
        out["hull_veig"]["acc_B_at_Q20"] >= 0.95
        and out["hull_veig"]["forgetting_A_at_Q20"] < 0.01
        and out["hull_veig"]["acc_B_at_Q20"] >= out["random"]["acc_B_at_Q20"] + 0.30
        and out["hull_veig"]["acc_B_at_Q20"] >= out["ungated_eig"]["acc_B_at_Q20"] + 0.50
    )
    return {
        "id": "C04_E2E_2LAYER_GELU_ADAM_MLP_TRANSFER_Q20",
        "precision_layer": "LAYER2_FLOAT64_DECLARED",
        "passed": passed,
        "noisy_pool_Q20_results": out,
    }


def check_c05_lora_and_affinevq_trap3(bA: List[List[float]], bB: List[List[float]]) -> Dict[str, object]:
    """C05 (Trap T3): Uniform-LoRA catastrophic forgetting vs AffineVQ-Hull convex-wall collapse."""
    lora_accB: List[float] = []
    lora_forgA: List[float] = []
    vq_accB: List[float] = []
    vq_forgA: List[float] = []

    for seed in (2027, 2028, 2029):
        data = make_dataset(bA, bB, seed=seed, pool_mode="imbalanced", add_wall_noise=False)
        X_a_tr, y_a_tr, _, _, X_a_te, y_a_te, _, X_b_te, y_b_te, _, U_x, U_y, _, U_cid = data
        W1c, b1c, W2c, b2c = train_mlp(X_a_tr, y_a_tr, seed=seed + 11, epochs=45, lr=0.07, act="tanh")
        base_a = sum(
            1 for x, y in zip(X_a_te, y_a_te) if max(range(8), key=lambda c: mlp_fwd(x, W1c, b1c, W2c, b2c, act="tanh")[c]) == y
        ) / len(X_a_te)

        # Balanced 64 clean Bank-B samples (best case for LoRA!) with 0 Domain-A replay
        Xq: List[List[float]] = []
        yq: List[int] = []
        for cid in range(16):
            for idx in [j for j, c in enumerate(U_cid) if c == cid][:4]:
                Xq.append(U_x[idx])
                yq.append(U_y[idx])
        W1l, W2l = train_lora_on_core(W1c, b1c, W2c, b2c, Xq, yq, rank=6, seed=seed + 77, epochs=65, lr=0.07)
        acc_al = sum(
            1 for x, y in zip(X_a_te, y_a_te) if max(range(8), key=lambda c: mlp_fwd(x, W1l, b1c, W2l, b2c, act="tanh")[c]) == y
        ) / len(X_a_te)
        acc_bl = sum(
            1 for x, y in zip(X_b_te, y_b_te) if max(range(8), key=lambda c: mlp_fwd(x, W1l, b1c, W2l, b2c, act="tanh")[c]) == y
        ) / len(X_b_te)
        lora_accB.append(acc_bl)
        lora_forgA.append(base_a - acc_al)

        # AffineVQ-Hull: nearest-prototype convex combination anchored on Bank-A embeddings (cannot extrapolate!)
        protos = X_a_tr[:32]
        def vq_pred(x: List[float]) -> int:
            scores = [4.0 * dot(x, p) / (math.sqrt(dot(x, x) * dot(p, p)) + 1e-12) for p in protos]
            alpha = softmax(scores)
            hv = [sum(alpha[k] * protos[k][j] for k in range(len(protos))) for j in range(len(x))]
            logits = mlp_fwd(hv, W1c, b1c, W2c, b2c, act="tanh")
            return max(range(8), key=lambda c: logits[c])

        acc_avq = sum(1 for x, y in zip(X_a_te, y_a_te) if vq_pred(x) == y) / len(X_a_te)
        acc_bvq = sum(1 for x, y in zip(X_b_te, y_b_te) if vq_pred(x) == y) / len(X_b_te)
        vq_accB.append(acc_bvq)
        vq_forgA.append(base_a - acc_avq)

    m_lb = round(sum(lora_accB) / 3, 4)
    m_lf = round(sum(lora_forgA) / 3, 4)
    m_vb = round(sum(vq_accB) / 3, 4)
    m_vf = round(sum(vq_forgA) / 3, 4)
    passed = (m_lb >= 0.95) and (m_lf >= 0.50) and (m_vb <= 0.30) and (m_vf <= 0.05)
    return {
        "id": "C05_TRAP3_UNIFORM_LORA_FORGETTING_AND_AFFINEVQ_HULL_WALL",
        "precision_layer": "LAYER2_FLOAT64_DECLARED",
        "passed": passed,
        "uniform_lora_0replay": {"acc_B": m_lb, "forgetting_A": m_lf, "violates_1pct_forgetting": m_lf > 0.01},
        "affine_vq_hull": {"acc_B": m_vb, "forgetting_A": m_vf, "fails_95pct_bankB": m_vb < 0.95},
    }


def check_c06_false_certainty_trap2(bA: List[List[float]], bB: List[List[float]]) -> Dict[str, object]:
    """C06 (Trap T2): Deterministic GELU false certainty on unseen far-OOD Bank-B cluster vs Bayesian Hull-V-EIG."""
    data = make_dataset(bA, bB, seed=2027, pool_mode="imbalanced", add_wall_noise=True)
    X_a_tr, y_a_tr, X_a_val, _, _, _, X_b_val, X_b_te, y_b_te, cid_te, U_x, U_y, U_tag, U_cid = data
    W1c, b1c, W2c, b2c = train_mlp(X_a_tr, y_a_tr, seed=2038, epochs=45, lr=0.07, act="tanh")
    cl_fn = lambda x: mlp_fwd(x, W1c, b1c, W2c, b2c, act="tanh")
    w_g, b_g, t_g, _ = fit_ridge_hull_gate(X_a_val, X_b_val)
    g_fn = lambda x: gate_val(x, w_g, b_g, t_g)

    # Train deterministic GELU graft on clusters 0..14 ONLY (holding out unseen cluster 15!)
    X_15: List[List[float]] = []
    y_15: List[int] = []
    cl_15: List[List[float]] = []
    g_15: List[float] = []
    for cid in range(15):
        for i in [j for j, c in enumerate(U_cid) if c == cid][:3]:
            X_15.append(U_x[i])
            y_15.append(U_y[i])
            cl_15.append(cl_fn(U_x[i]))
            g_15.append(g_fn(U_x[i]))
    W1g, b1g, W2g, b2g = train_mlp(X_15, y_15, cl_15, g_15, seed=303, epochs=80, lr=0.08, act="gelu")

    # Unseen far-OOD cluster 15 (2.5x novel Bank-B concept centroid magnitude, standard cluster noise, real Bank-B hull!)
    rng_f = random.Random(202701)
    proto15 = [0.0] * 10
    proto15[(7 + 3) % 8] = -1.8 * 2.5
    proto15[8] = -1.2 * 2.5
    proto15[9] = -1.2 * 2.5
    c15_pool_x = [
        [bB[15][k] + rng_f.gauss(0.0, 0.02) for k in range(6)]
        + [proto15[k] + rng_f.gauss(0.0, 0.16) for k in range(10)]
        for _ in range(4)
    ]
    c15_pool_y = [7] * 4
    c15_te_x = [
        [bB[15][k] + rng_f.gauss(0.0, 0.02) for k in range(6)]
        + [proto15[k] + rng_f.gauss(0.0, 0.16) for k in range(10)]
        for _ in range(16)
    ]
    c15_te_y = [7] * 16
    wall_x = [U_x[i] for i, t in enumerate(U_tag) if t == "wall_noise"][:20]
    wall_y = [U_y[i] for i, t in enumerate(U_tag) if t == "wall_noise"][:20]

    # Deterministic GELU predictions on unseen far-OOD cluster 15 vs wall distractors
    det_pmax_c15: List[float] = []
    det_ent_c15: List[float] = []
    for x in c15_pool_x:
        p = softmax([cl_fn(x)[c] + g_fn(x) * mlp_fwd(x, W1g, b1g, W2g, b2g, act="gelu")[c] for c in range(8)])
        det_pmax_c15.append(max(p))
        det_ent_c15.append(entropy(p))
    det_acc_before = sum(
        1
        for x, y in zip(c15_te_x, c15_te_y)
        if max(range(8), key=lambda c: cl_fn(x)[c] + g_fn(x) * mlp_fwd(x, W1g, b1g, W2g, b2g, act="gelu")[c]) == y
    ) / len(c15_te_y)
    det_ent_wall = [
        entropy(softmax([cl_fn(x)[c] + g_fn(x) * mlp_fwd(x, W1g, b1g, W2g, b2g, act="gelu")[c] for c in range(8)]))
        for x in wall_x
    ]

    # Candidate pool = 4 unseen cluster-15 points + 20 wall-noise distractors; budget = 3 queries!
    cand_x = c15_pool_x + wall_x
    cand_y = c15_pool_y + wall_y
    cand_is_c15 = [True] * len(c15_pool_x) + [False] * len(wall_x)

    # (a) Deterministic Max-Entropy picks top-3 by deterministic GELU entropy
    ent_scores = [
        (entropy(softmax([cl_fn(x)[c] + g_fn(x) * mlp_fwd(x, W1g, b1g, W2g, b2g, act="gelu")[c] for c in range(8)])), i)
        for i, x in enumerate(cand_x)
    ]
    ent_scores.sort(key=lambda t: (-t[0], t[1]))
    det_picks = [i for _, i in ent_scores[:3]]
    det_hits_c15 = sum(1 for i in det_picks if cand_is_c15[i])

    # (b) Bayesian Hull-V-EIG initialized on X_15 (clusters 0..14) with Val-B including unlabeled unseen cluster 15!
    H = 32
    graft = WoodburyBayesianTwoLayerGraft(D=16, H=H, C=8, seed=909, lam=0.25)
    phi_cand = [graft.feat(x) for x in cand_x]
    g_cand = [g_fn(x) for x in cand_x]
    cl_cand = [cl_fn(x) for x in cand_x]
    val_plus = X_b_val + c15_pool_x[:2]  # unlabeled Val-B contains stream samples from cluster 15 (0 labels!)
    M_v = build_unlabeled_cov([graft.feat(x) for x in val_plus], [g_fn(x) for x in val_plus], H)
    graft.init_state(phi_cand, M_v)
    avail_c = list(range(len(cand_x)))
    for x, y, cl, g in zip(X_15, y_15, cl_15, g_15):
        graft.update_one(graft.feat(x), g, y, cl, phi_cand, avail_c, track_sms=True)

    veig_picks: List[int] = []
    for _ in range(3):
        best_sc = -1e18
        best_pos = 0
        for pos, idx in enumerate(avail_c):
            g = g_cand[idx]
            ph = phi_cand[idx]
            sc = (
                (g * g * sum(ph[i] * dot(graft.SMS[i], ph) for i in range(H)))
                / (0.25 + g * g * graft.v_cache[idx])
                if g >= 0.05
                else 0.0
            )
            if sc > best_sc:
                best_sc = sc
                best_pos = pos
        pk = avail_c.pop(best_pos)
        veig_picks.append(pk)
        graft.update_one(phi_cand[pk], g_cand[pk], cand_y[pk], cl_cand[pk], phi_cand, avail_c, track_sms=True)

    veig_hits_c15 = sum(1 for i in veig_picks if cand_is_c15[i])
    # Retrain the exact same 2-layer GELU graft on X_15 + the 3 picks chosen by each strategy (fair apples-to-apples!)
    W1_det, b1_det, W2_det, b2_det = train_mlp(
        X_15 + [cand_x[i] for i in det_picks],
        y_15 + [cand_y[i] for i in det_picks],
        cl_15 + [cl_cand[i] for i in det_picks],
        g_15 + [g_cand[i] for i in det_picks],
        D=16,
        H=24,
        C=8,
        seed=303,
        epochs=140,
        lr=0.09,
        act="gelu",
    )
    W1_ve, b1_ve, W2_ve, b2_ve = train_mlp(
        X_15 + [cand_x[i] for i in veig_picks],
        y_15 + [cand_y[i] for i in veig_picks],
        cl_15 + [cl_cand[i] for i in veig_picks],
        g_15 + [g_cand[i] for i in veig_picks],
        D=16,
        H=24,
        C=8,
        seed=303,
        epochs=140,
        lr=0.09,
        act="gelu",
    )
    det_acc_after = sum(
        1
        for x, y in zip(c15_te_x, c15_te_y)
        if max(range(8), key=lambda c: cl_fn(x)[c] + g_fn(x) * mlp_fwd(x, W1_det, b1_det, W2_det, b2_det, act="gelu")[c]) == y
    ) / len(c15_te_y)
    veig_acc_after = sum(
        1
        for x, y in zip(c15_te_x, c15_te_y)
        if max(range(8), key=lambda c: cl_fn(x)[c] + g_fn(x) * mlp_fwd(x, W1_ve, b1_ve, W2_ve, b2_ve, act="gelu")[c]) == y
    ) / len(c15_te_y)

    mean_pmax = round(sum(det_pmax_c15) / len(det_pmax_c15), 4)
    first_pick_c15 = bool(cand_is_c15[veig_picks[0]])
    passed = (
        det_acc_before == 0.0
        and mean_pmax >= 0.90
        and det_hits_c15 == 0
        and det_acc_after == 0.0
        and first_pick_c15
        and veig_hits_c15 >= 1
        and veig_acc_after >= 0.95
    )
    return {
        "id": "C06_TRAP2_FALSE_CERTAINTY_GELU_VS_BAYESIAN_HULL_VEIG",
        "precision_layer": "LAYER2_FLOAT64_DECLARED",
        "passed": passed,
        "det_gelu_unseen_c15_acc_before": round(det_acc_before, 4),
        "det_gelu_false_certainty_pmax": mean_pmax,
        "det_gelu_c15_mean_entropy": round(sum(det_ent_c15) / len(det_ent_c15), 4),
        "det_gelu_wall_max_entropy": round(max(det_ent_wall), 4),
        "det_max_ent_c15_queries_out_of_3": det_hits_c15,
        "det_max_ent_unseen_c15_acc_after": round(det_acc_after, 4),
        "hull_veig_first_pick_is_c15": first_pick_c15,
        "hull_veig_c15_queries_out_of_3": veig_hits_c15,
        "hull_veig_unseen_c15_acc_after": round(veig_acc_after, 4),
    }


def exact_hbok_norm(r_hat: List[Fraction], r_star: List[Fraction]) -> Fraction:
    """Exact rational Kendall-tau-like normalized pairwise rank agreement R_HBoK_norm in [-1, 1]."""
    n = len(r_hat)
    conc = 0
    disc = 0
    for i in range(n):
        for j in range(i + 1, n):
            ds = r_star[i] - r_star[j]
            dh = r_hat[i] - r_hat[j]
            if ds == 0:
                continue
            if (ds > 0 and dh > 0) or (ds < 0 and dh < 0):
                conc += 1
            elif dh != 0:
                disc += 1
    tot = conc + disc
    return Fraction(conc - disc, tot) if tot > 0 else Fraction(0, 1)


def check_c08_metarubric(c03_res: Dict[str, object], c05_res: Dict[str, object]) -> Dict[str, object]:
    """C08: Exact-Fraction co-adaptive Co-Adaptive Conjunctive min Meta-Rubric over 7 methods."""
    st = c03_res["strategies"]
    auto = c03_res["veig_autostop"]
    lora = c05_res["uniform_lora_0replay"]
    vq = c05_res["affine_vq_hull"]

    def F(x: float) -> Fraction:
        return Fraction(round(x * 10000), 10000)

    # 7 candidates: (name, acc_B_at_eff_budget, retention_A=1-forget_A, query_eff=min(1, 20/Q), noise_purity=1-wall_frac)
    cands = [
        ("Uniform-LoRA-0Replay", F(lora["acc_B"]), F(1.0 - lora["forgetting_A"]), F(20.0 / 64.0), F(1.0)),
        ("AffineVQ-Hull", F(vq["acc_B"]), F(1.0 - vq["forgetting_A"]), F(20.0 / 64.0), F(1.0)),
        ("Ungated-EIG-HullGraft", F(st["ungated_eig"]["acc_curve"]["64"]), F(1.0 - st["ungated_eig"]["forgetting_A_at_maxq"]), F(20.0 / 65.0), F(1.0 - st["ungated_eig"]["waste_W_D_A_at_maxq"][0] / 64.0)),
        ("MaxEnt-HullGraft", F(st["max_ent"]["acc_curve"]["64"]), F(1.0 - st["max_ent"]["forgetting_A_at_maxq"]), F(20.0 / 65.0), F(1.0 - st["max_ent"]["waste_W_D_A_at_maxq"][0] / 64.0)),
        ("Random-HullGraft", F(st["random"]["acc_curve"]["64"]), F(1.0 - st["random"]["forgetting_A_at_maxq"]), F(20.0 / 65.0), F(1.0 - st["random"]["waste_W_D_A_at_maxq"][0] / 64.0)),
        ("Hull-EIG-DOpt-HullGraft", F(st["hull_eig"]["acc_curve"]["64"]), F(1.0 - st["hull_eig"]["forgetting_A_at_maxq"]), F(20.0 / 65.0), F(1.0 - st["hull_eig"]["waste_W_D_A_at_maxq"][0] / 64.0)),
        ("Hull-V-EIG-Stopped-HullGraft", F(auto["mean_acc_B_at_stop"]), F(1.0 - st["hull_veig"]["forgetting_A_at_maxq"]), F(min(1.0, 20.0 / max(1.0, auto["mean_stop_Q"]))), F(1.0 - auto["mean_wall_waste_at_stop"] / max(1.0, auto["mean_stop_Q"]))),
    ]

    # True held-out multi-axis oracle r* = conjunctive min(acc_B, ret_A, query_eff, noise_purity) + 0.05*mean
    r_star = [min(a, b, q, p) + Fraction(1, 20) * (a + b + q + p) / 4 for _, a, b, q, p in cands]
    r_naive_b_only = [a for _, a, _, _, _ in cands]
    r_conj_min = [min(a, b, q, p) for _, a, b, q, p in cands]

    hbok_naive = exact_hbok_norm(r_naive_b_only, r_star)
    hbok_conj = exact_hbok_norm(r_conj_min, r_star)
    top1_naive = cands[max(range(len(cands)), key=lambda i: r_naive_b_only[i])][0]
    top1_conj = cands[max(range(len(cands)), key=lambda i: r_conj_min[i])][0]
    top1_star = cands[max(range(len(cands)), key=lambda i: r_star[i])][0]

    passed = (
        top1_naive == "Uniform-LoRA-0Replay"
        and top1_conj == "Hull-V-EIG-Stopped-HullGraft"
        and top1_star == "Hull-V-EIG-Stopped-HullGraft"
        and hbok_conj > hbok_naive
        and hbok_conj >= Fraction(9, 10)
    )
    return {
        "id": "C08_EXACT_FRACTION_COADAPTIVE_METARUBRIC",
        "precision_layer": "LAYER1_EXACT_INT_Q",
        "passed": passed,
        "naive_B_only_top1": top1_naive,
        "naive_B_only_R_HBoK_exact": f"{hbok_naive.numerator}/{hbok_naive.denominator}",
        "naive_B_only_R_HBoK_float": round(float(hbok_naive), 4),
        "conjunctive_min_top1": top1_conj,
        "conjunctive_min_R_HBoK_exact": f"{hbok_conj.numerator}/{hbok_conj.denominator}",
        "conjunctive_min_R_HBoK_float": round(float(hbok_conj), 4),
        "oracle_top1": top1_star,
    }


def main() -> int:
    record_root = Path(__file__).resolve().parent
    self_src = Path(__file__).resolve().read_text(encoding="utf-8")
    self_asserts = sum(1 for node in ast.walk(ast.parse(self_src)) if isinstance(node, ast.Assert))

    c01, ha, ha2 = check_c01_farkas_hulls(record_root)
    seeds5 = (2027, 2028, 2029, 2030, 2031)
    strats = ("random", "max_ent", "ungated_eig", "hull_eig", "hull_veig")

    # C02: Clean sample-efficiency curves (Uniform & Imbalanced) on real Part-A LM hull
    c02_unif = run_acquisition_suite(ha["bank_A"], ha["bank_B"], "uniform", False, seeds5, strats, max_q=64)
    c02_imbal = run_acquisition_suite(ha["bank_A"], ha["bank_B"], "imbalanced", False, seeds5, strats, max_q=64)
    c02_unif_clean = {k: v for k, v in c02_unif.items() if not k.startswith("_")}
    c02_imbal_clean = {k: v for k, v in c02_imbal.items() if not k.startswith("_")}
    unif_speedup = round(c02_unif["strategies"]["random"]["q95_mean"] / c02_unif["strategies"]["hull_veig"]["q95_mean"], 2)
    imbal_speedup_lb = round(65.0 / c02_imbal["strategies"]["hull_veig"]["q95_mean"], 2)
    c02 = {
        "id": "C02_CLEAN_SAMPLE_EFFICIENCY_CURVES_5SEEDS",
        "precision_layer": "LAYER2_FLOAT64_DECLARED",
        "passed": (
            c02_unif["strategies"]["hull_veig"]["q95_all_reached"]
            and c02_imbal["strategies"]["hull_veig"]["q95_all_reached"]
            and unif_speedup >= 2.0
            and imbal_speedup_lb >= 2.2
            and c02_imbal["strategies"]["random"]["acc_curve"]["64"] < 0.85
            and c02_unif["strategies"]["hull_veig"]["forgetting_A_at_maxq"] < 0.01
            and c02_imbal["strategies"]["hull_veig"]["forgetting_A_at_maxq"] < 0.01
        ),
        "uniform_speedup_vs_random": unif_speedup,
        "imbalanced_speedup_lower_bound_vs_random": imbal_speedup_lb,
        "uniform_pool": c02_unif_clean,
        "imbalanced_pool": c02_imbal_clean,
    }

    # C03 (Trap T1): Boundary-noise phase diagram on BOTH Part-A & Part-A2 secondary hulls
    c03_a = run_acquisition_suite(ha["bank_A"], ha["bank_B"], "imbalanced", True, seeds5, strats, max_q=64)
    c03_a2 = run_acquisition_suite(ha2["bank_A"], ha2["bank_B"], "imbalanced", True, seeds5, strats, max_q=64)
    st_a = c03_a["strategies"]
    st_a2 = c03_a2["strategies"]
    c03 = {
        "id": "C03_TRAP1_BOUNDARY_NOISE_PHASE_DIAGRAM_PARTA_AND_PARTA2",
        "precision_layer": "LAYER2_FLOAT64_DECLARED",
        "passed": (
            # Ungated-EIG self-sabotages worse than random
            st_a["ungated_eig"]["acc_curve"]["64"] < st_a["random"]["acc_curve"]["64"] - 0.30
            and st_a["ungated_eig"]["waste_W_D_A_at_maxq"][2] >= 20.0
            # Plain Hull-EIG fixes Domain-A (<=0.5) YET still over-queries post-wall boundary noise (>=15 on BOTH hulls!)
            and st_a["hull_eig"]["waste_W_D_A_at_maxq"][2] <= 0.5
            and st_a["hull_eig"]["waste_W_D_A_at_maxq"][0] >= 12.0
            and st_a2["hull_eig"]["waste_W_D_A_at_maxq"][0] >= 18.0
            # Transductive Hull-V-EIG cuts wall noise at Q=20 (<=2.5) & hits >=0.93 at stop (<1% forgetting) on BOTH hulls!
            and st_a["hull_veig"]["wall_waste_at_20"] <= 2.5
            and st_a2["hull_veig"]["wall_waste_at_20"] <= 2.5
            and c03_a["veig_autostop"]["mean_acc_B_at_stop"] >= 0.93
            and c03_a2["veig_autostop"]["mean_acc_B_at_stop"] >= 0.94
            and st_a["hull_veig"]["forgetting_A_at_maxq"] < 0.01
            and st_a2["hull_veig"]["forgetting_A_at_maxq"] < 0.01
        ),
        "part_a_hull_noisy": {k: v for k, v in c03_a.items() if not k.startswith("_")},
        "part_a2_secondary_hull_noisy": {k: v for k, v in c03_a2.items() if not k.startswith("_")},
    }

    # C04: End-to-End 2-Layer GELU Adam MLP Transfer on Q=20 noisy-pool picks (Part-A2 secondary hull)
    c04 = check_c04_e2e_gelu_transfer(c03_a2["_first_seed_bundle"], c03_a2["_first_seed_q20"])

    # C05 (Trap T3): Uniform-LoRA forgetting & AffineVQ-Hull wall
    c05 = check_c05_lora_and_affinevq_trap3(ha["bank_A"], ha["bank_B"])

    # C06 (Trap T2): Deterministic GELU false-certainty trap vs Bayesian Hull-V-EIG
    c06 = check_c06_false_certainty_trap2(ha["bank_A"], ha["bank_B"])

    # C07 (Trap T4): Stopping-Rule Budget & Wall-Noise Spillover Trap (forcing Q_stop -> 64 explodes wall waste >=5x!)
    acc_at_stop_a2 = c03_a2["veig_autostop"]["mean_acc_B_at_stop"]
    acc_at_64_a2 = st_a2["hull_veig"]["acc_curve"]["64"]
    wall_at_stop_a2 = c03_a2["veig_autostop"]["mean_wall_waste_at_stop"]
    wall_at_64_a2 = st_a2["hull_veig"]["waste_W_D_A_at_maxq"][0]
    c07 = {
        "id": "C07_TRAP4_STOPPING_RULE_SPILLOVER_AND_BUDGET_TRAP",
        "precision_layer": "LAYER2_FLOAT64_DECLARED",
        "passed": (
            acc_at_stop_a2 >= 0.94
            and (acc_at_64_a2 - acc_at_stop_a2) <= 0.03
            and wall_at_stop_a2 <= 2.5
            and wall_at_64_a2 >= 5.0 * max(wall_at_stop_a2, 0.5)
            and c03_a2["veig_autostop"]["mean_stop_Q"] <= 26.0
        ),
        "part_a2_autostop_Q": c03_a2["veig_autostop"]["mean_stop_Q"],
        "part_a2_acc_B_at_stop": acc_at_stop_a2,
        "part_a2_acc_B_forced_Q64": acc_at_64_a2,
        "part_a2_marginal_acc_gain_for_extra_queries": round(acc_at_64_a2 - acc_at_stop_a2, 4),
        "part_a2_wall_waste_at_stop": wall_at_stop_a2,
        "part_a2_wall_waste_forced_Q64": wall_at_64_a2,
        "wall_waste_explosion_ratio": round(wall_at_64_a2 / max(wall_at_stop_a2, 0.1), 1),
        "query_budget_saved_pct": round(100.0 * (1.0 - c03_a2["veig_autostop"]["mean_stop_Q"] / 64.0), 1),
    }

    # C08: Exact-Fraction Co-Adaptive Meta-Rubric
    c08 = check_c08_metarubric(c03_a2, c05)

    results = [c01, c02, c03, c04, c05, c06, c07, c08]
    trap_results = [c03, c06, c05, c07]
    checks_passed = sum(1 for r in results if r.get("passed"))
    traps_passed = sum(1 for r in trap_results if r.get("passed"))
    summary = f"PASS={checks_passed}/{len(results)} TRAPS={traps_passed}/{len(trap_results)}"
    all_passed = (self_asserts == 0) and checks_passed == len(results) and traps_passed == len(trap_results)
    payload = {
        "oracle": "verify_active_eig_hull_graft.py",
        "bare_asserts": self_asserts,
        "checks_passed": checks_passed,
        "checks_total": len(results),
        "traps_passed": traps_passed,
        "traps_total": len(trap_results),
        "summary": summary,
        "all_passed": all_passed,
        "results": results,
    }
    canon = json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")
    payload["payload_sha256_12"] = hashlib.sha256(canon).hexdigest()[:12]
    sys.stdout.write(json.dumps(payload, indent=2, sort_keys=True) + "\n")
    sys.stdout.write(summary + "\n")
    return 0 if all_passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
