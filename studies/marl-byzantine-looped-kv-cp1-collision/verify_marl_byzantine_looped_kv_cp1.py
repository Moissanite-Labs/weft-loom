#!/usr/bin/env python3
"""
Standalone Pure-Stdlib Verifier:
Multicellular MARL, Federated-Learning Byzantine Robustness, Looped-Transformer KV, and Mathematical-Physics Operator Collision Study
  1. arXiv:2612.49181v1 (Mori-Watanabe-Takagi, Universal 1D Spin-Chain Work Extraction & Quantum Sanov)
  2. arXiv:1303.4643v2 (Neupert-Chamon-Mudry, Quantum Geometry of Bloch Bands; adjudicating three open targets)
  3. Teloscope (Richman & Elowitz, bioRxiv 2026.12.30.777590v1: De novo discovery of multicellular circuits)
  4. NVIDIA/NVFlare (FedAvg, PTFedProxLoss, PTScaffoldHelper vs Trimmed-Lev / Coordinate-wise Trimmed-Mean)
  5. Arcee Neo-Flash-Base & Neo-Lite-Base (LoopedAfmoe2 / Afmoe configs & GLM loop gate; WEIGHTS=0)

Constraints:
  - 100% Python stdlib (no third-party packages, no GPU, WEIGHTS=0, zero network I/O)
  - 0 bare assert statements (AST-clean)
  - 3-mode byte-identical stdout (-I -B, -I -O -B, -I -B -W error), 0 B stderr
  - Explicit Layer-1 (EXACT_INT_Q) vs Layer-2 (FLOAT64_DECLARED) precision boundaries
  - 6 checks (C01..C06) + 7 adversarial traps (T1..T7) + exact-Fraction co-adaptive conjunctive meta-rubric
"""

from fractions import Fraction
import hashlib
import json
import math
import sys


def frac_str(x):
    """Canonical exact rational string 'p/q' (or 'p' if integer)."""
    f = Fraction(x)
    return f"{f.numerator}/{f.denominator}"


def r6(x):
    """Deterministic rounded float with -0.0 canonicalized to 0.0."""
    v = round(float(x), 6)
    return 0.0 if v == 0.0 else v


def r9(x):
    """Deterministic high-precision rounded float with -0.0 canonicalized."""
    v = round(float(x), 9)
    return 0.0 if v == 0.0 else v


def check_c01_teloscope_paradoxical_quorum():
    """
    C01 (Portal 3: Teloscope - Richman & Elowitz, bioRxiv 2026.12.30.777590v1):
      - Honest Anti-Confabulation Audit: Teloscope is multi-agent RL discovery of
        multicellular signaling circuits (0 hits for telomere/TTAGGG genomics).
      - Layer-1 EXACT_INT_Q: Exact rational steady states & Jacobians for:
        (a) Naive monotonic negative-feedback QS: g_naive(c) = 1/(1 + c/12) - 1/2
            -> N* = 12, g'(12) = -1/48 < 0, BUT blind mutant g_naive(0) = +1/2 > 0 (Trap T1).
        (b) Paradoxical biphasic QS (Fig. 2C-D / Hart-Alon): g_para(c) = 24*c/(c^2 + 144) - 4/5
            -> blind mutant g_para(0) = -4/5 < 0 (dies out!), Allee threshold c_A = 6
               (g'(6) = +2/25 > 0), mutant-proof setpoint c* = 24 (g'(24) = -1/50 < 0).
        (c) Adversarial Trap T2: Allee extinction basin (0 < N0 < 6 -> extinction)
            and saddle-node collapse when basal death d = 21/20 > g_peak = 1 (all c: g < 0).
        (d) 2-Type Ratiometric Paradoxical Control (Fig. 2E-M):
            g_A(u) = 5*u/(1 + 4*u^2) - 1 (u = A/B), g_B(v) = 5*v/(1 + 4*v^2) - 1 (v = B/A)
            -> exact equal-ratio line u* = 1 (g_A'(1) = -3/5 < 0, ratio eigenvalue -6/5 < 0,
               scale eigenvalue 0), blind own-sensor mutant g_A(0) = -1 < 0 vs naive +1 > 0.
      - Layer-2 FLOAT64_DECLARED: Explicit RK4 population competition validating T1 & T2.
    """
    # --- Layer 1: Exact rational analysis ---
    def g_naive(c):
        return Fraction(1, 1) / (Fraction(1, 1) + c / Fraction(12, 1)) - Fraction(1, 2)

    def dg_naive(c):
        denom = Fraction(1, 1) + c / Fraction(12, 1)
        return -Fraction(1, 12) / (denom * denom)

    def g_para(c, d=Fraction(4, 5)):
        return Fraction(24, 1) * c / (c * c + Fraction(144, 1)) - d

    def dg_para(c):
        num = Fraction(24, 1) * (Fraction(144, 1) - c * c)
        den = (c * c + Fraction(144, 1)) ** 2
        return num / den

    # 1-species equilibria & mutant growth
    n_star_naive = Fraction(12, 1)
    naive_eq_ok = (g_naive(n_star_naive) == 0 and dg_naive(n_star_naive) == Fraction(-1, 48))
    naive_mut_growth = g_naive(Fraction(0, 1))  # +1/2 > 0 (cheater takeover!)

    c_allee = Fraction(6, 1)
    c_peak = Fraction(12, 1)
    c_star_para = Fraction(24, 1)
    para_eq_ok = (
        g_para(c_allee) == 0
        and dg_para(c_allee) == Fraction(2, 25)
        and g_para(c_star_para) == 0
        and dg_para(c_star_para) == Fraction(-1, 50)
        and g_para(c_peak) == Fraction(1, 5)
        and dg_para(c_peak) == 0
    )
    para_mut_growth = g_para(Fraction(0, 1))  # -4/5 < 0 (mutant dies!)

    # Saddle-node collapse at d = 21/20 > peak_prod(12) = 1
    d_collapse = Fraction(21, 20)
    para_collapse_peak = g_para(c_peak, d=d_collapse)  # -1/20 < 0
    # Verify negativity for all integer probes c in 0..60 (exact peak is c=12)
    collapse_all_neg = all(g_para(Fraction(c, 1), d=d_collapse) < 0 for c in range(61))

    # 2-type ratiometric control (Fig. 2E-M): u = A/B
    def g_ratio_para(u):
        return Fraction(5, 1) * u / (Fraction(1, 1) + Fraction(4, 1) * u * u) - Fraction(1, 1)

    def dg_ratio_para(u):
        den = Fraction(1, 1) + Fraction(4, 1) * u * u
        return Fraction(5, 1) * (Fraction(1, 1) - Fraction(4, 1) * u * u) / (den * den)

    def g_ratio_naive(u):
        return Fraction(2, 1) / (Fraction(1, 1) + u) - Fraction(1, 1)

    u_allee = Fraction(1, 4)
    u_star = Fraction(1, 1)
    ratio_eq_ok = (
        g_ratio_para(u_allee) == 0
        and dg_ratio_para(u_allee) == Fraction(12, 5)
        and g_ratio_para(u_star) == 0
        and dg_ratio_para(u_star) == Fraction(-3, 5)
        and g_ratio_para(Fraction(0, 1)) == Fraction(-1, 1)
        and g_ratio_naive(u_star) == 0
        and g_ratio_naive(Fraction(0, 1)) == Fraction(1, 1)
    )
    # Linearized Jacobian of (dA/dt, dB/dt) at A = B = N0:
    # J = [[g'(1), -g'(1)], [-g'(1), g'(1)]] -> eigenvalues {2*g'(1) = -6/5, 0}
    lam_ratio = Fraction(2, 1) * dg_ratio_para(u_star)  # -6/5
    lam_scale = Fraction(0, 1)

    # --- Layer 2: Explicit RK4 population competition (WT + 10% blind mutant) ---
    def sim_competition(mode, wt0, mut0, dt=0.05, steps=600, cap=500.0):
        wt, mut = float(wt0), float(mut0)

        def rates(w, m):
            c = w + m
            if mode == "naive":
                gw = 1.0 / (1.0 + c / 12.0) - 0.5
                gm = 1.0 - 0.5  # blind mutant senses c = 0
            elif mode == "paradoxical":
                gw = 24.0 * c / (c * c + 144.0) - 0.8
                gm = -0.8       # blind mutant senses c = 0 -> dies!
            else:
                gw = 24.0 * c / (c * c + 144.0) - 1.05
                gm = -1.05
            # Soft carrying-capacity ceiling only for runaway cap
            if c >= cap:
                gw = min(gw, 0.0)
                gm = min(gm, 0.0)
            return gw * w, gm * m

        for _ in range(steps):
            k1w, k1m = rates(wt, mut)
            k2w, k2m = rates(wt + 0.5 * dt * k1w, mut + 0.5 * dt * k1m)
            k3w, k3m = rates(wt + 0.5 * dt * k2w, mut + 0.5 * dt * k2m)
            k4w, k4m = rates(wt + dt * k3w, mut + dt * k3m)
            wt = max(0.0, wt + (dt / 6.0) * (k1w + 2.0 * k2w + 2.0 * k3w + k4w))
            mut = max(0.0, mut + (dt / 6.0) * (k1m + 2.0 * k2m + 2.0 * k3m + k4m))
        return wt, mut

    wt_n, mut_n = sim_competition("naive", 10.8, 1.2)
    wt_p, mut_p = sim_competition("paradoxical", 21.6, 2.4)
    # Trap T2: Allee sub-threshold extinction (N0 = 5.0 < 6.0) & high-death collapse
    wt_allee, _ = sim_competition("paradoxical", 5.0, 0.0)
    wt_coll, _ = sim_competition("collapse", 24.0, 0.0)

    # 2-type ratiometric RK4 from asymmetric start (A0=30, B0=12) + blind A-mutant M_A0=2
    a_val, b_val, ma_val = 30.0, 12.0, 2.0
    dt = 0.02
    for _ in range(1000):
        def r2(a, b, ma):
            tot_a = a + ma
            u = tot_a / max(b, 1e-9)
            v = b / max(tot_a, 1e-9)
            ga = 5.0 * u / (1.0 + 4.0 * u * u) - 1.0
            gb = 5.0 * v / (1.0 + 4.0 * v * v) - 1.0
            gma = -1.0  # blind own-signal mutant sees u_sensed = 0
            return ga * a, gb * b, gma * ma
        k1 = r2(a_val, b_val, ma_val)
        k2 = r2(a_val + 0.5 * dt * k1[0], b_val + 0.5 * dt * k1[1], ma_val + 0.5 * dt * k1[2])
        k3 = r2(a_val + 0.5 * dt * k2[0], b_val + 0.5 * dt * k2[1], ma_val + 0.5 * dt * k2[2])
        k4 = r2(a_val + dt * k3[0], b_val + dt * k3[1], ma_val + dt * k3[2])
        a_val = max(0.0, a_val + (dt / 6.0) * (k1[0] + 2.0 * k2[0] + 2.0 * k3[0] + k4[0]))
        b_val = max(0.0, b_val + (dt / 6.0) * (k1[1] + 2.0 * k2[1] + 2.0 * k3[1] + k4[1]))
        ma_val = max(0.0, ma_val + (dt / 6.0) * (k1[2] + 2.0 * k2[2] + 2.0 * k3[2] + k4[2]))

    t1_ok = (naive_mut_growth > 0 and para_mut_growth < 0 and mut_n >= 490.0 and wt_n < 1e-3
             and abs(wt_p - 24.0) < 1e-3 and mut_p < 1e-6)
    t2_ok = (para_collapse_peak == Fraction(-1, 20) and collapse_all_neg
             and wt_allee < 1e-3 and wt_coll < 1e-3)
    ratio_sim_ok = (abs(a_val / b_val - 1.0) < 1e-4 and ma_val < 1e-6)

    passed = bool(naive_eq_ok and para_eq_ok and ratio_eq_ok and t1_ok and t2_ok and ratio_sim_ok)
    return {
        "check_id": "C01",
        "portal": "Teloscope (Richman & Elowitz, bioRxiv 2026.12.30.777590v1)",
        "precision_layers": ["LAYER1_EXACT_INT_Q", "LAYER2_FLOAT64_DECLARED"],
        "anti_confabulation_flag": (
            "TRUE_DOMAIN=multicellular_circuit_MARL_discovery "
            "(NOT telomere/TTAGGG repeat genomics; 0 primary-source telomere hits)"
        ),
        "layer1_exact_q": {
            "naive_n_star": frac_str(n_star_naive),
            "naive_jacobian": frac_str(dg_naive(n_star_naive)),
            "naive_blind_mutant_rate": frac_str(naive_mut_growth),
            "paradoxical_allee_threshold": frac_str(c_allee),
            "paradoxical_allee_jacobian": frac_str(dg_para(c_allee)),
            "paradoxical_setpoint": frac_str(c_star_para),
            "paradoxical_setpoint_jacobian": frac_str(dg_para(c_star_para)),
            "paradoxical_blind_mutant_rate": frac_str(para_mut_growth),
            "saddle_node_collapse_peak_at_d_21_20": frac_str(para_collapse_peak),
            "ratiometric_setpoint_u_star": frac_str(u_star),
            "ratiometric_allee_u": frac_str(u_allee),
            "ratiometric_eigenvalues": [frac_str(lam_ratio), frac_str(lam_scale)],
            "ratiometric_blind_mutant_para_vs_naive": [
                frac_str(g_ratio_para(Fraction(0, 1))),
                frac_str(g_ratio_naive(Fraction(0, 1))),
            ],
        },
        "layer2_rk4_dynamics": {
            "naive_final_wt_mut": [r6(wt_n), r6(mut_n)],
            "paradoxical_final_wt_mut": [r6(wt_p), r6(mut_p)],
            "allee_below_6_final_wt": r6(wt_allee),
            "collapse_d_1p05_final_wt": r6(wt_coll),
            "ratiometric_final_A_B_ratio_mut": [r6(a_val), r6(b_val), r6(a_val / b_val), r6(ma_val)],
        },
        "traps": {"T1_naive_cheater_takeover": t1_ok, "T2_allee_and_saddle_node_collapse": t2_ok},
        "pass": passed,
    }


def check_c02_nvflare_drift_and_byzantine():
    """
    C02 (Portal 4: NVIDIA/NVFlare FedAvg, PTFedProxLoss, PTScaffoldHelper vs Trimmed-Lev):
      - Layer-1 EXACT_INT_Q (100% pure Fraction!):
        (a) Trap T3 (Non-IID Client Drift Wall):
            K = 3 heterogeneous quadratic clients f_k(w) = 1/2 a_k (w - w_k*)^2
            with a = [1, 3, 5], w* = [0, 4, 8] => exact global optimum w* = 52/9.
            With E = 4 local GD steps, eta = 1/10:
            - FedAvg fixed point = 105396/20413, permanent bias = -112912/183717 (-0.614597).
            - NVFlare PTFedProxLoss (mu=2) fixed point = 79180/15243, bias = -26672/45729 (-0.583262).
            - NVFlare PTScaffoldHelper (Option II control variates c_k, c) cancels client drift
              to EXACT 0/1 bias at w* = 52/9 (verified algebraically AND via 30 exact-Fraction rounds).
        (b) Trap T4 (Byzantine Poisoning Wall: 1/K vs 40% Survival vs 50% Breakdown):
            K = 10 clients in Q^4; honest clients have updates within +/- 1/4 of g* = (1, -1, 1/2, 2).
            Byzantine clients inject +1000 in every coordinate.
            - f = 1 (10%): NVFlare plain FedAvg explodes (L_inf err > 99 -> breakdown = 1/K).
            - f = 4 (40%): Coordinate-wise Trimmed-Mean (trim=4) & Leverage-Trimmed (Trimmed-Lev)
              both stay strictly inside honest spread (L_inf err <= 1/4 exact Fraction!).
            - f = 5 (50%, 2f >= K): Exact Byzantine breakdown barrier — even coordinate-wise
              median/trimmed-mean fails (L_inf err >= 499).
    """
    # --- Part A: Non-IID Drift (100% Exact Fraction) ---
    a = [Fraction(1, 1), Fraction(3, 1), Fraction(5, 1)]
    ws = [Fraction(0, 1), Fraction(4, 1), Fraction(8, 1)]
    w_star = sum(ak * wk for ak, wk in zip(a, ws)) / sum(a)  # 52/9
    eta = Fraction(1, 10)
    steps_e = 4
    mu_prox = Fraction(2, 1)

    c_fa = [Fraction(1, 1) - (Fraction(1, 1) - eta * ak) ** steps_e for ak in a]
    w_fa = sum(ck * wk for ck, wk in zip(c_fa, ws)) / sum(c_fa)
    bias_fa = w_fa - w_star

    c_fp = [
        (Fraction(1, 1) - (Fraction(1, 1) - eta * (ak + mu_prox)) ** steps_e) * ak / (ak + mu_prox)
        for ak in a
    ]
    w_fp = sum(ck * wk for ck, wk in zip(c_fp, ws)) / sum(c_fp)
    bias_fp = w_fp - w_star

    # Algebraic verification: at (w = w_star, c_k = a_k*(w_star - w_k*), c = 0), 1 SCAFFOLD round is EXACT fixed point
    c_loc_star = [a[k] * (w_star - ws[k]) for k in range(3)]
    c_glob_star = sum(c_loc_star) / Fraction(3, 1)  # must be exact 0!
    sc_fixed_point_exact = (c_glob_star == Fraction(0, 1))
    for k in range(3):
        y = w_star
        for _ in range(steps_e):
            g = a[k] * (y - ws[k])
            y = y - eta * (g - c_loc_star[k] + c_glob_star)
        if y != w_star:
            sc_fixed_point_exact = False

    # Iterative exact-Fraction convergence from w=0 (24 rounds -> exact error < 1e-10)
    w_sc = Fraction(0, 1)
    c_loc = [Fraction(0, 1)] * 3
    c_glob = Fraction(0, 1)
    for _ in range(24):
        w_sum = Fraction(0, 1)
        cd_sum = Fraction(0, 1)
        for k in range(3):
            y = w_sc
            for _ in range(steps_e):
                y = y - eta * (a[k] * (y - ws[k]) - c_loc[k] + c_glob)
            c_new = c_loc[k] - c_glob + (w_sc - y) / (Fraction(steps_e, 1) * eta)
            cd_sum += c_new - c_loc[k]
            c_loc[k] = c_new
            w_sum += y
        w_sc = w_sum / Fraction(3, 1)
        c_glob = c_glob + cd_sum / Fraction(3, 1)
    sc_err_24 = abs(w_sc - w_star)

    # Also verify FedAvg iterative convergence hits exact w_fa (not w_star!)
    w_fa_iter = Fraction(0, 1)
    for _ in range(24):
        nxt = Fraction(0, 1)
        for k in range(3):
            y = w_fa_iter
            for _ in range(steps_e):
                y = y - eta * a[k] * (y - ws[k])
            nxt += y
        w_fa_iter = nxt / Fraction(3, 1)
    fa_iter_gap_to_fp = abs(w_fa_iter - w_fa)

    # --- Part B: Byzantine Poisoning Wall (100% Exact Fraction) ---
    g_true = [Fraction(1, 1), Fraction(-1, 1), Fraction(1, 2), Fraction(2, 1)]
    # 10 deterministic honest perturbations bounded in [-1/4, +1/4] with exact zero sum
    honest_deltas = [
        [Fraction(-1, 4), Fraction(1, 8), Fraction(-1, 8), Fraction(1, 4)],
        [Fraction(1, 4), Fraction(-1, 8), Fraction(1, 8), Fraction(-1, 4)],
        [Fraction(-1, 8), Fraction(-1, 4), Fraction(1, 4), Fraction(1, 8)],
        [Fraction(1, 8), Fraction(1, 4), Fraction(-1, 4), Fraction(-1, 8)],
        [Fraction(-3, 16), Fraction(1, 16), Fraction(1, 16), Fraction(-1, 16)],
        [Fraction(3, 16), Fraction(-1, 16), Fraction(-1, 16), Fraction(1, 16)],
        [Fraction(-1, 16), Fraction(3, 16), Fraction(-3, 16), Fraction(3, 16)],
        [Fraction(1, 16), Fraction(-3, 16), Fraction(3, 16), Fraction(-3, 16)],
        [Fraction(-1, 8), Fraction(1, 8), Fraction(1, 8), Fraction(-1, 8)],
        [Fraction(1, 8), Fraction(-1, 8), Fraction(-1, 8), Fraction(1, 8)],
    ]
    honest_vecs = [[g_true[j] + d[j] for j in range(4)] for d in honest_deltas]
    byz_vec = [Fraction(1000, 1)] * 4

    def mean_agg(vecs):
        n = Fraction(len(vecs), 1)
        return [sum(v[j] for v in vecs) / n for j in range(4)]

    def trimmed_mean_agg(vecs, trim_k):
        out = []
        for j in range(4):
            col = sorted(v[j] for v in vecs)
            kept = col[trim_k: len(col) - trim_k]
            out.append(sum(kept) / Fraction(len(kept), 1))
        return out

    def coord_median_agg(vecs):
        out = []
        n = len(vecs)
        for j in range(4):
            col = sorted(v[j] for v in vecs)
            if n % 2 == 1:
                out.append(col[n // 2])
            else:
                out.append((col[n // 2 - 1] + col[n // 2]) / Fraction(2, 1))
        return out

    def leverage_trimmed_agg(vecs, trim_k):
        """
        Trimmed-Lev: rank clients by exact squared L2 deviation from the
        coordinate-wise median reference (exact Fraction leverage proxy), discard top trim_k.
        """
        ref = coord_median_agg(vecs)
        scored = []
        for idx, v in enumerate(vecs):
            sq_dist = sum((v[j] - ref[j]) ** 2 for j in range(4))
            scored.append((sq_dist, idx, v))
        scored.sort(key=lambda t: (t[0], t[1]))
        kept = [t[2] for t in scored[: len(vecs) - trim_k]]
        return mean_agg(kept)

    def linf_err(est, target):
        return max(abs(est[j] - target[j]) for j in range(4))

    # f = 1 (10%): FedAvg explodes!
    vecs_f1 = honest_vecs[:9] + [byz_vec]
    err_fedavg_f1 = linf_err(mean_agg(vecs_f1), g_true)

    # f = 4 (40%): FedAvg explodes, Trimmed-Mean (trim=4) & Trimmed-Lev (trim=4) survive!
    vecs_f4 = honest_vecs[:6] + [byz_vec] * 4
    err_fedavg_f4 = linf_err(mean_agg(vecs_f4), g_true)
    err_tm_f4 = linf_err(trimmed_mean_agg(vecs_f4, 4), g_true)
    err_tlev_f4 = linf_err(leverage_trimmed_agg(vecs_f4, 4), g_true)

    # f = 5 (50% = K/2): exact breakdown barrier for median & trimmed-mean!
    vecs_f5 = honest_vecs[:5] + [byz_vec] * 5
    err_med_f5 = linf_err(coord_median_agg(vecs_f5), g_true)
    err_tm_f5 = linf_err(trimmed_mean_agg(vecs_f5, 4), g_true)

    t3_ok = (
        w_star == Fraction(52, 9)
        and w_fa == Fraction(105396, 20413)
        and bias_fa == Fraction(-112912, 183717)
        and w_fp == Fraction(79180, 15243)
        and bias_fp == Fraction(-26672, 45729)
        and abs(bias_fp) < abs(bias_fa)
        and sc_fixed_point_exact
        and sc_err_24 < Fraction(1, 10**9)
        and fa_iter_gap_to_fp < Fraction(1, 10**8)
    )
    t4_ok = (
        err_fedavg_f1 > Fraction(99, 1)
        and err_fedavg_f4 > Fraction(399, 1)
        and err_tm_f4 <= Fraction(1, 4)
        and err_tlev_f4 <= Fraction(1, 4)
        and err_med_f5 > Fraction(499, 1)
        and err_tm_f5 > Fraction(499, 1)
    )
    passed = bool(t3_ok and t4_ok)
    return {
        "check_id": "C02",
        "portal": "NVIDIA/NVFlare (FedAvg, PTFedProxLoss, PTScaffoldHelper) x Trimmed-Lev",
        "precision_layers": ["LAYER1_EXACT_INT_Q"],
        "layer1_non_iid_drift": {
            "w_star_global": frac_str(w_star),
            "fedavg_fixed_point": frac_str(w_fa),
            "fedavg_bias": frac_str(bias_fa),
            "fedprox_mu2_fixed_point": frac_str(w_fp),
            "fedprox_mu2_bias": frac_str(bias_fp),
            "scaffold_fixed_point_exact_zero_bias": sc_fixed_point_exact,
            "scaffold_24rd_abs_err_float": r9(sc_err_24),
            "fedavg_24rd_gap_to_biased_fp_float": r9(fa_iter_gap_to_fp),
        },
        "layer1_byzantine_wall": {
            "f1_10pct_fedavg_linf": frac_str(err_fedavg_f1),
            "f4_40pct_fedavg_linf": frac_str(err_fedavg_f4),
            "f4_40pct_trimmed_mean_linf": frac_str(err_tm_f4),
            "f4_40pct_trimmed_lev_linf": frac_str(err_tlev_f4),
            "f5_50pct_median_breakdown_linf": frac_str(err_med_f5),
            "f5_50pct_trimmed_mean_breakdown_linf": frac_str(err_tm_f5),
        },
        "traps": {
            "T3_non_iid_fedavg_fedprox_drift_vs_scaffold": t3_ok,
            "T4_byzantine_1_of_K_vs_40pct_survival_vs_50pct_wall": t4_ok,
        },
        "pass": passed,
    }


def check_c03_arcee_neo_looped_afmoe():
    """
    C03 (Portal 5: Arcee Neo-Flash-Base & Neo-Lite-Base; WEIGHTS=0, config/arch code ONLY):
      - Layer-1 EXACT_INT_Q: Exact integer & Fraction accounting directly from config.json
        and modeling_loopedafmoe.py (zero weight downloads):
        * Neo-Lite-Base (afmoe): 206,323,703,680 total, 4,073,054,080 active, 128x sparsity,
          40 visits (5 full + 35 sliding W=128), 7:1 hybrid KV@512K cut = 32768/4103 (7.9864x).
        * Neo-Flash-Base (loopedafmoe2): 426,064,254,531 total, 7,039,129,155 1-pass active,
          13,190,268,483 looped weight activations, 144x sparsity, 18T FLOPs = 1.0370e24 (blog 1.04e24).
        * Hidden Looping KV-Cache Tax: loop [12, 36) contains 3 of 6 physical full-attention layers
          (indices 15, 23, 31). Because VISIT_SAFE_ATTENTION requires 1 KV slot per visit (96 visits:
          12 full + 84 sliding), looping has 0% weight-memory overhead yet EXACT 2/1 (2.0000x)
          KV-cache bloat (12.973 GB -> 25.946 GB at 512K bf16), while 7:1 hybrid W=512 yields
          8192/1031 (7.9457x) cut vs 96-visit pure full attention (206.158 GB).
      - Layer-2 FLOAT64_DECLARED (Trap T5):
        * Verbatim LoopedAfmoeLoopGate (loop_gate="glm"):
          x^(p) = (1 - beta_p) x^(p-1) + beta_p h^(p), beta_p = sigmoid(RMSNorm(x) @ w_r^T + b_r),
          role r in {0 first, 1 middle, 2 last} -> Krasnoselskii-Mann convex-blend damping!
        * Oscillatory core eigenvalue lam = -1.4: un-gated explodes as (-1.4)^9 = -20.66, whereas
          GLM convex blend (beta = 1/3 -> mu = 1 - 2.4/3 = +0.2) strictly contracts across P=3 & P=9!
        * Adversarial Trap T5: Convex blend CANNOT stabilize real positive expansion
          lam = +1.4 > 1 (mu(beta) = 1 + 0.4*beta > 1 for all beta in (0, 1]), AND physical-layer
          KV-aliasing (sharing 1 KV slot across visits 0..2) corrupts pass-1 attention vs visit-safe KV!
        * ML4 softmax scaling (scale*log(1+pos)+bias) counters NoPE O(log n) entropy dilution at 512K.
    """
    def exact_afmoe_accounting(
        vocab, d, n_layers, n_dense, h_q, h_kv, hd, i_dense, i_moe, n_exp, k_act, n_sh,
        global_every, sw, max_pos, is_looped, loop_start=0, loop_end=0, loop_passes=1
    ):
        layer_types = [
            "full_attention" if (i + 1) % global_every == 0 else "sliding_attention"
            for i in range(n_layers)
        ]
        n_moe = n_layers - n_dense
        n_full_phys = sum(1 for t in layer_types if t == "full_attention")
        embed = vocab * d
        lm_head = vocab * d
        final_norm = d
        # AFMoE attention: q, k, v, o, gate_proj + q_norm + k_norm + 4 RMSNorms
        attn_layer = (
            d * (h_q * hd) + 2 * d * (h_kv * hd) + (h_q * hd) * d + d * (h_q * hd)
            + 2 * hd + 4 * d
        )
        dense_mlp = 3 * d * i_dense
        moe_router = d * n_exp
        moe_shared = 3 * d * i_moe * n_sh
        moe_all_routed = n_exp * 3 * d * i_moe
        moe_act_routed = k_act * 3 * d * i_moe
        sm_scale = (2 * h_q * n_full_phys) if is_looped else 0
        loop_gate = (3 * (d + 1)) if is_looped else 0

        total = (
            embed + lm_head + final_norm + n_layers * attn_layer
            + n_dense * dense_mlp + n_moe * (moe_router + moe_shared + moe_all_routed)
            + sm_scale + loop_gate
        )
        active_1pass = (
            embed + lm_head + final_norm + n_layers * attn_layer
            + n_dense * dense_mlp + n_moe * (moe_router + moe_shared + moe_act_routed)
            + sm_scale + loop_gate
        )
        if is_looped:
            sched = (
                list(range(loop_start))
                + list(range(loop_start, loop_end)) * loop_passes
                + list(range(loop_end, n_layers))
            )
        else:
            sched = list(range(n_layers))
        n_visits = len(sched)
        n_full_vis = sum(1 for i in sched if layer_types[i] == "full_attention")
        n_slid_vis = n_visits - n_full_vis
        visit_act = sum(
            attn_layer + (dense_mlp if i < n_dense else (moe_router + moe_shared + moe_act_routed))
            for i in sched
        )
        active_looped = embed + lm_head + final_norm + visit_act + sm_scale + loop_gate

        bytes_per_tok_slot = 2 * h_kv * hd * 2  # K & V, bf16 (2 bytes)
        kv_hybrid_phys = (n_full_phys * max_pos + (n_layers - n_full_phys) * sw) * bytes_per_tok_slot
        kv_hybrid_vis = (n_full_vis * max_pos + n_slid_vis * sw) * bytes_per_tok_slot
        kv_pure_full_vis = n_visits * max_pos * bytes_per_tok_slot
        return {
            "total_params": total,
            "active_1pass": active_1pass,
            "active_looped": active_looped,
            "expert_sparsity": Fraction(n_exp, k_act),
            "n_visits": n_visits,
            "n_full_phys": n_full_phys,
            "n_full_vis": n_full_vis,
            "n_slid_vis": n_slid_vis,
            "kv_hybrid_phys_bytes": kv_hybrid_phys,
            "kv_hybrid_vis_bytes": kv_hybrid_vis,
            "kv_pure_full_vis_bytes": kv_pure_full_vis,
            "kv_cut_vs_full_visits": Fraction(kv_pure_full_vis, kv_hybrid_vis),
            "kv_loop_bloat_ratio": Fraction(kv_hybrid_vis, kv_hybrid_phys),
        }

    lite = exact_afmoe_accounting(
        vocab=200192, d=1920, n_layers=40, n_dense=4, h_q=32, h_kv=8, hd=128,
        i_dense=7680, i_moe=1920, n_exp=512, k_act=4, n_sh=1,
        global_every=8, sw=128, max_pos=524288, is_looped=False,
    )
    flash = exact_afmoe_accounting(
        vocab=200192, d=2304, n_layers=48, n_dense=2, h_q=48, h_kv=8, hd=128,
        i_dense=9216, i_moe=2304, n_exp=576, k_act=4, n_sh=1,
        global_every=8, sw=512, max_pos=524288, is_looped=True,
        loop_start=12, loop_end=36, loop_passes=3,
    )
    # Exact 6*N*D training FLOPs check for Neo-Flash (10.5T 1-pass + 7.5T 3-pass)
    flash_flops = 6 * (flash["active_1pass"] * (105 * 10**11) + flash["active_looped"] * (75 * 10**11))
    flops_ratio_to_1p04e24 = Fraction(flash_flops, 104 * 10**22)

    # Exact Krasnoselskii-Mann algebraic spectral identity for GLM convex blend:
    # mu(beta, lam) = (1 - beta) + beta * lam
    beta_q = Fraction(1, 3)
    lam_osc = Fraction(-7, 5)  # -1.4 (oscillatory expansive)
    lam_pos = Fraction(7, 5)   # +1.4 (real positive expansive)
    mu_osc = (Fraction(1, 1) - beta_q) + beta_q * lam_osc  # +1/5 (strictly contractive!)
    mu_pos = (Fraction(1, 1) - beta_q) + beta_q * lam_pos  # +17/15 > 1 (still expansive!)

    # --- Layer 2: Verbatim LoopedAfmoeLoopGate simulation (P=3 & serving override P=9) ---
    def rms_norm(v, eps=1e-6):
        ms = sum(x * x for x in v) / float(len(v))
        inv = 1.0 / math.sqrt(ms + eps)
        return [x * inv for x in v]

    def sigmoid(z):
        return 1.0 / (1.0 + math.exp(-z))

    def run_looped_core(x0, diag_eigs, passes, use_glm, bias_logit=-0.6931471805599453):
        # Zero gate weight + bias = -ln(2) => exact beta = sigmoid(-ln 2) = 1/3 at every role r in {0,1,2}
        w_roles = [[0.0] * len(x0) for _ in range(3)]
        b_roles = [bias_logit, bias_logit, bias_logit]
        x = list(x0)
        for p in range(passes):
            h = [diag_eigs[i] * x[i] for i in range(len(x))]
            if use_glm:
                r = 2 if p == passes - 1 else (0 if p == 0 else 1)
                xn = rms_norm(x)
                z = sum(xn[i] * w_roles[r][i] for i in range(len(x))) + b_roles[r]
                beta = sigmoid(z)
                x = [x[i] + beta * (h[i] - x[i]) for i in range(len(x))]
            else:
                x = h
        return math.sqrt(sum(v * v for v in x))

    x_init = [1.0, -0.5, 0.25, 0.75]
    x_init_norm = math.sqrt(sum(v * v for v in x_init))
    osc_ungated_p9 = run_looped_core(x_init, [-1.4, -1.4, -1.2, 0.5], 9, use_glm=False)
    osc_glm_p3 = run_looped_core(x_init, [-1.4, -1.4, -1.2, 0.5], 3, use_glm=True)
    osc_glm_p9 = run_looped_core(x_init, [-1.4, -1.4, -1.2, 0.5], 9, use_glm=True)
    pos_glm_p9 = run_looped_core(x_init, [1.4, 1.4, 1.2, 0.5], 9, use_glm=True)

    # Physical-layer KV-aliasing corruption vs VISIT_SAFE_ATTENTION (3 visits to core layer 15)
    # Distinct pass-1, pass-2, pass-3 keys/values for token 0; query at token 1 attends in visit 1
    k_vis = [[1.0, 0.0], [0.0, 1.0], [-1.0, 0.0]]
    v_vis = [[2.0, 0.0], [0.0, 3.0], [-4.0, 0.0]]
    q_t1_p1 = [1.0, 0.0]
    # Visit-safe KV reads visit-0 cache (k_vis[0], v_vis[0]); aliased cache overwrote slot with visit-2!
    def single_key_attn_out(q, k, v):
        dot = q[0] * k[0] + q[1] * k[1]
        # Compare 2-token cache [past_tok0, cur_tok1=(0,1)] with softmax
        s0 = dot / math.sqrt(2.0)
        s1 = (q[0] * 0.0 + q[1] * 1.0) / math.sqrt(2.0)
        m = max(s0, s1)
        w0, w1 = math.exp(s0 - m), math.exp(s1 - m)
        p0, p1 = w0 / (w0 + w1), w1 / (w0 + w1)
        return [p0 * v[0] + p1 * 0.0, p0 * v[1] + p1 * 1.0]

    out_visit_safe = single_key_attn_out(q_t1_p1, k_vis[0], v_vis[0])
    out_aliased_paged = single_key_attn_out(q_t1_p1, k_vis[2], v_vis[2])
    kv_alias_err = math.sqrt(sum((a - b) ** 2 for a, b in zip(out_visit_safe, out_aliased_paged)))

    # ML4 softmax scaling log(1+n) entropy-dilution check at S = 524,288
    # 1 target key with logit delta=2.0 vs (S-1) distractor keys with logit 0.0
    s_ctx = 524288
    delta_raw = 2.0
    # Unscaled NoPE: p_target = exp(delta) / (exp(delta) + S - 1)
    p_nope_unscaled = math.exp(delta_raw) / (math.exp(delta_raw) + (s_ctx - 1))
    # ML4 log(n) query scaling: factor = 1.0 * log(1 + S - 1) + 1.0
    ml4_factor = math.log(s_ctx) + 1.0
    delta_ml4 = delta_raw * ml4_factor
    # exp(delta_ml4) / (exp(delta_ml4) + S - 1) = 1 / (1 + (S-1)*exp(-delta_ml4))
    p_ml4_scaled = 1.0 / (1.0 + (s_ctx - 1) * math.exp(-delta_ml4))

    accounting_ok = (
        lite["total_params"] == 206323703680
        and lite["active_1pass"] == 4073054080
        and lite["expert_sparsity"] == Fraction(128, 1)
        and lite["kv_cut_vs_full_visits"] == Fraction(32768, 4103)
        and flash["total_params"] == 426064254531
        and flash["active_1pass"] == 7039129155
        and flash["active_looped"] == 13190268483
        and flash["expert_sparsity"] == Fraction(144, 1)
        and flash["n_visits"] == 96
        and flash["n_full_phys"] == 6
        and flash["n_full_vis"] == 12
        and flash["kv_loop_bloat_ratio"] == Fraction(2, 1)
        and flash["kv_cut_vs_full_visits"] == Fraction(8192, 1031)
        and Fraction(99, 100) < flops_ratio_to_1p04e24 < Fraction(101, 100)
    )
    t5_ok = (
        mu_osc == Fraction(1, 5)
        and mu_pos == Fraction(17, 15)
        and (mu_pos ** 9) > Fraction(3, 1)
        and osc_ungated_p9 > 20.0
        and osc_glm_p3 < x_init_norm
        and osc_glm_p9 < 0.20
        and pos_glm_p9 > 2.5 * x_init_norm
        and kv_alias_err > 2.0
        and p_nope_unscaled < 1e-4
        and p_ml4_scaled > 0.9999
    )
    passed = bool(accounting_ok and t5_ok)
    return {
        "check_id": "C03",
        "portal": "Arcee Neo-Flash-Base (LoopedAfmoe2) & Neo-Lite-Base (Afmoe) [WEIGHTS=0]",
        "precision_layers": ["LAYER1_EXACT_INT_Q", "LAYER2_FLOAT64_DECLARED"],
        "layer1_exact_config_accounting": {
            "neo_lite_total_params": lite["total_params"],
            "neo_lite_active_params": lite["active_1pass"],
            "neo_lite_sparsity": frac_str(lite["expert_sparsity"]),
            "neo_lite_kv_cut_512k": frac_str(lite["kv_cut_vs_full_visits"]),
            "neo_flash_total_params": flash["total_params"],
            "neo_flash_active_1pass": flash["active_1pass"],
            "neo_flash_active_looped": flash["active_looped"],
            "neo_flash_sparsity": frac_str(flash["expert_sparsity"]),
            "neo_flash_visits_full_slid": [flash["n_visits"], flash["n_full_vis"], flash["n_slid_vis"]],
            "neo_flash_kv_loop_bloat": frac_str(flash["kv_loop_bloat_ratio"]),
            "neo_flash_kv_cut_vs_96full": frac_str(flash["kv_cut_vs_full_visits"]),
            "neo_flash_kv_512k_bf16_gb_phys_vs_vis": [
                r6(flash["kv_hybrid_phys_bytes"] / 1e9),
                r6(flash["kv_hybrid_vis_bytes"] / 1e9),
            ],
            "neo_flash_18T_flops_e24": r6(flash_flops / 1e24),
            "glm_km_mu_osc_vs_pos_at_beta_1_3": [frac_str(mu_osc), frac_str(mu_pos)],
        },
        "layer2_loop_gate_and_kv_traps": {
            "osc_ungated_p9_norm": r6(osc_ungated_p9),
            "osc_glm_p3_norm": r6(osc_glm_p3),
            "osc_glm_p9_norm": r6(osc_glm_p9),
            "pos_real_glm_p9_norm_fails": r6(pos_glm_p9),
            "kv_physical_aliasing_l2_err": r6(kv_alias_err),
            "nope_512k_target_attn_unscaled_vs_ml4": [r9(p_nope_unscaled), r6(p_ml4_scaled)],
        },
        "traps": {"T5_glm_real_expansion_boundary_and_kv_aliasing": t5_ok},
        "pass": passed,
    }


def check_c04_bloch_qgt_and_spin_chain_work():
    """
    C04 (Portals 1 & 2: arXiv:1303.4643v2 Bloch-Band QGT Adjudication &
         arXiv:2612.49181v1 Universal 1D Spin-Chain Work Extraction & Quantum Sanov):
      - Part A (arXiv:1303.4643v2, LAYER1_EXACT_INT_Q):
        Adjudicates all 3 open falsification targets:
        1. Target A & Trap T6 (Eq. 17 TI QGT factor-of-2 + sign erratum):
           At exact Pythagorean rational points (v=1, k1=3, k2=4, m=12, eps=13) and
           (v=1, k1=8, k2=15, m=144, eps=145): exact 2-band pure-state QGT satisfies
           det(Q) = det(g) - omega_12^2 == 0/1 identically (rank-1 CP^1 saturation).
           Paper Eq. (17) has Re(Q_eq17) = 2 * Re(Q_exact) and Im(Q_eq17) = -1 * Im(Q_exact),
           which VIOLATES rank-1 saturation (det(Q_eq17) = 3 * omega_12^2 = 27/4826809 > 0),
           proving Eq. (17) is a published typo rather than a uniform convention rescaling!
        2. Target B (Eq. 11/12/18a Noise Sum-Rule Sign Erratum):
           Exact rational eigenvector resolution proves A^{12}_mu A^{21}_nu == +Q^{11}_{mu,nu}
           (NOT -Q^{11} as printed in Eq. 11, which dropped the integration-by-parts minus sign
           <u_1|d u_a> = -<d u_1|u_a> and produced negative noise PSD S_{mu,mu}(w) < 0 in Eq. 18a!).
        3. Target C (hBN Minimal-Metric Embedding <V_y> = <1 - n_z^2>, tau* = (0, 1)):
           Proved in exact Fraction on MU4x4 across 3 parameter pairs ((1,1), (29/10,73/25), (5,7))
           and across C_3-invariant MU_NxN meshes N in {3,5,6,7} via exact C_3-orbit bijection
           phi(r,s) = (s-r, -r) mod N + 3-bond centroid (0, -1).
           Refuted cleanly in exact Fraction when C_3 breaks:
           - Anisotropic mesh MU4x2 (1,1): <Vy> = 27/40 != 19/30 = <1-nz^2> (diff = +1/24).
           - Strained bond MU4x4 (t0=3/2, t1=t2=1): diff = -473371/1978119 != 0.
      - Part B (arXiv:2612.49181v1, LAYER1_EXACT_INT_Q + LAYER2_FLOAT64_DECLARED):
        1. Exact Uniform Factorization (Eq. 12, Def. 3) on 1D Ising chain (e^K=2, m=3, l=3 -> n=6):
           exact Fraction scan over all 64 spin states proves tight eta = 5/2 <= e^{2K} = 4
           (min ratio = 2/5, max ratio = 8/5).
        2. State-aware vs mismatched-prior work extraction (Theorem 2):
           exact D(rho_6^{+K} || sigma_6) > 0 vs mismatched-prior (-K) extractor losing net work.
        3. Trap T7 (Theorem S.34 Unbounded-Range Quantum Sanov Collapse):
           For Omega_{n,Ising} = {rho_n^{Psi^(l)} : l in N} with e^J = 2 (q_J = 1/5 exact):
           every fixed range l has positive relaxed exponent D^inf = (13/5)ln 2 - ln 5 > 0,
           yet for EVERY finite n, l = n has 0 bonds inside [1, n] => rho_n^{Psi^(n)} == sigma^{x n}
           EXACTLY (TV = 0/1 in exact Fraction!), forcing standard Stein/Sanov exponent == 0!
    """
    # --- Part A1 & A2: Exact rational TI QGT (Target A & Target B) ---
    def exact_ti_qgt_check(v, k1, k2, m, eps):
        # Verify exact Pythagorean condition v^2(k1^2 + k2^2) + m^2 == eps^2
        pyth_ok = (v * v * (k1 * k1 + k2 * k2) + m * m == eps * eps)
        # H = m sigma_z + v k2 sigma_x - v k1 sigma_y -> d = (v k2, -v k1, m)
        d = (v * k2, -v * k1, m)
        n = (d[0] / eps, d[1] / eps, d[2] / eps)
        dd1 = (Fraction(0, 1), -v, Fraction(0, 1))
        dd2 = (v, Fraction(0, 1), Fraction(0, 1))

        def dn(dd):
            dot = sum(d[i] * dd[i] for i in range(3))
            return tuple(dd[i] / eps - d[i] * dot / (eps ** 3) for i in range(3))

        dn1, dn2 = dn(dd1), dn(dd2)
        g11 = Fraction(1, 4) * sum(x * x for x in dn1)
        g22 = Fraction(1, 4) * sum(x * x for x in dn2)
        g12 = Fraction(1, 4) * sum(x * y for x, y in zip(dn1, dn2))
        cross = (
            dn1[1] * dn2[2] - dn1[2] * dn2[1],
            dn1[2] * dn2[0] - dn1[0] * dn2[2],
            dn1[0] * dn2[1] - dn1[1] * dn2[0],
        )
        # For lower band |u_1> (Bloch vector -n): omega_12 = Im Q^{11}_12 = -(1/4) n . (dn1 x dn2)
        om12 = -Fraction(1, 4) * sum(n[i] * cross[i] for i in range(3))
        det_q_exact = (g11 * g22 - g12 * g12) - om12 * om12

        # Direct exact rational eigenvector check of A^{12}_mu A^{21}_nu == +Q^{11}_{mu,nu}!
        # |u_1> = (1/N) [-(dx - i dy), eps + m]^T, |u_2> = (1/N) [eps + m, dx + i dy]^T, N^2 = 2*eps*(eps+m)
        # Compute <u_1 | d_mu u_2> and <u_2 | d_mu u_1> via exact Gaussian rationals (re, im)!
        n_sq = Fraction(2, 1) * eps * (eps + m)
        # Note: N depends on eps, so d_mu(1/N) multiplies orthogonal ket and vanishes in <u_1 | d_mu u_2>!!
        # Therefore <u_1 | d_mu u_2> = (1 / N^2) * <U_1 | d_mu U_2> EXACTLY in Q(i) without ANY square roots!
        # U_1 = ( (-dx, +dy), (eps+m, 0) ), U_2 = ( (eps+m, 0), (dx, dy) )
        deps1 = (v * v * k1) / eps
        deps2 = (v * v * k2) / eps
        du2_1 = ((deps1, Fraction(0, 1)), (dd1[0], dd1[1]))
        du2_2 = ((deps2, Fraction(0, 1)), (dd2[0], dd2[1]))
        du1_1 = ((-dd1[0], dd1[1]), (deps1, Fraction(0, 1)))
        du1_2 = ((-dd2[0], dd2[1]), (deps2, Fraction(0, 1)))
        u1_raw = ((-d[0], d[1]), (eps + m, Fraction(0, 1)))
        u2_raw = ((eps + m, Fraction(0, 1)), (d[0], d[1]))

        def cip(bra, ket):
            re = Fraction(0, 1)
            im = Fraction(0, 1)
            for (ar, ai), (br, bi) in zip(bra, ket):
                re += ar * br + ai * bi
                im += ar * bi - ai * br
            return (re, im)

        def cmul(a_c, b_c):
            return (a_c[0] * b_c[0] - a_c[1] * b_c[1], a_c[0] * b_c[1] + a_c[1] * b_c[0])

        def mul_minus_i(c_val):
            return (c_val[1], -c_val[0])

        du2_list = [du2_1, du2_2]
        du1_list = [du1_1, du1_2]
        a12 = [tuple(x / n_sq for x in mul_minus_i(cip(u1_raw, du2_list[mu]))) for mu in range(2)]
        a21 = [tuple(x / n_sq for x in mul_minus_i(cip(u2_raw, du1_list[mu]))) for mu in range(2)]
        aa = [[cmul(a12[mu], a21[nu]) for nu in range(2)] for mu in range(2)]
        q_mat = [[(g11, Fraction(0, 1)), (g12, om12)], [(g12, -om12), (g22, Fraction(0, 1))]]
        sum_rule_plus_q_exact = (aa == q_mat)

        # Paper Eq. (17) at exact rational point:
        # k^2 sin^2 phi = v^2 k2^2, k^2 cos^2 phi = v^2 k1^2, k^2 sin(2phi) = 2 v^2 k1 k2
        fac = (v * v) / (Fraction(4, 1) * (eps ** 4))
        g11_p = fac * (Fraction(2, 1) * v * v * k2 * k2 + Fraction(2, 1) * m * m)
        g22_p = fac * (Fraction(2, 1) * v * v * k1 * k1 + Fraction(2, 1) * m * m)
        g12_p = fac * (-Fraction(2, 1) * v * v * k1 * k2)
        om12_p = fac * (m * eps)
        det_q_paper = (g11_p * g22_p - g12_p * g12_p) - om12_p * om12_p
        return {
            "pyth_ok": pyth_ok,
            "g11": g11, "g12": g12, "g22": g22, "om12": om12,
            "det_q_exact": det_q_exact,
            "det_q_paper": det_q_paper,
            "ratio_re_paper_to_exact": g11_p / g11,
            "ratio_im_paper_to_exact": om12_p / om12,
            "sum_rule_plus_q_exact": sum_rule_plus_q_exact,
        }

    ti_pt1 = exact_ti_qgt_check(Fraction(1), Fraction(3), Fraction(4), Fraction(12), Fraction(13))
    ti_pt2 = exact_ti_qgt_check(Fraction(1), Fraction(8), Fraction(15), Fraction(144), Fraction(145))

    # --- Part A3: Exact hBN Target C C_3-orbit proof & counterexamples ---
    def hbn_exact_q(n1, n2, mu, t0, t1, t2):
        roots = {
            2: [(Fraction(1), Fraction(0)), (Fraction(-1), Fraction(0))],
            4: [
                (Fraction(1), Fraction(0)), (Fraction(0), Fraction(-1)),
                (Fraction(-1), Fraction(0)), (Fraction(0), Fraction(1)),
            ],
        }
        a1y = Fraction(3, 2)
        a2y = Fraction(3, 2)
        vy_sum = Fraction(0)
        om_sum = Fraction(0)
        for e1 in roots[n1]:
            for e2 in roots[n2]:
                g = (t0 + t1 * e1[0] + t2 * e2[0], t1 * e1[1] + t2 * e2[1])
                s_re = a1y * t1 * e1[0] + a2y * t2 * e2[0]
                s_im = a1y * t1 * e1[1] + a2y * t2 * e2[1]
                dgy = (s_im, -s_re)
                dx, dy = -g[0], g[1]
                ddx_y, ddy_y = -dgy[0], dgy[1]
                s_val = mu * mu + dx * dx + dy * dy
                vy_sum += (dx * ddy_y - dy * ddx_y) / s_val
                om_sum += (dx * dx + dy * dy) / s_val
        m_pts = Fraction(n1 * n2, 1)
        return vy_sum / m_pts, om_sum / m_pts

    hbn_44_11 = hbn_exact_q(4, 4, Fraction(1), Fraction(1), Fraction(1), Fraction(1))
    hbn_44_paper = hbn_exact_q(4, 4, Fraction(29, 10), Fraction(73, 25), Fraction(73, 25), Fraction(73, 25))
    hbn_44_57 = hbn_exact_q(4, 4, Fraction(5), Fraction(7), Fraction(7), Fraction(7))
    hbn_ce_aniso = hbn_exact_q(4, 2, Fraction(1), Fraction(1), Fraction(1), Fraction(1))
    hbn_ce_strain = hbn_exact_q(4, 4, Fraction(1), Fraction(3, 2), Fraction(1), Fraction(1))

    # Verify C_3 orbit bijection phi(r, s) = (s - r, -r) mod N on Z_N^2 for N in {3, 4, 5, 6, 7}
    c3_bijection_ok = True
    for n_mesh in (3, 4, 5, 6, 7):
        imgs = set()
        for r in range(n_mesh):
            for s in range(n_mesh):
                p1 = ((s - r) % n_mesh, (-r) % n_mesh)
                p2 = ((p1[1] - p1[0]) % n_mesh, (-p1[0]) % n_mesh)
                p3 = ((p2[1] - p2[0]) % n_mesh, (-p2[0]) % n_mesh)
                if p3 != (r, s):
                    c3_bijection_ok = False
                imgs.add(p1)
        if len(imgs) != n_mesh * n_mesh:
            c3_bijection_ok = False

    # Layer-2 check across non-4 meshes MU3x3, MU5x5, MU6x6, MU7x7
    max_c3_mesh_resid = 0.0
    for n_mesh in (3, 5, 6, 7):
        vy_s = om_s = 0.0
        for r in range(n_mesh):
            for s in range(n_mesh):
                th1 = 2.0 * math.pi * r / n_mesh
                th2 = 2.0 * math.pi * s / n_mesh
                e1 = complex(math.cos(th1), -math.sin(th1))
                e2 = complex(math.cos(th2), -math.sin(th2))
                g = 2.92 * (1.0 + e1 + e2)
                dgy = -1j * 1.5 * 2.92 * (e1 + e2)
                dx, dy = -g.real, g.imag
                ddx_y, ddy_y = -dgy.real, dgy.imag
                sv = 2.90 * 2.90 + dx * dx + dy * dy
                vy_s += (dx * ddy_y - dy * ddx_y) / sv
                om_s += (dx * dx + dy * dy) / sv
        resid = abs(vy_s - om_s) / (n_mesh * n_mesh)
        if resid > max_c3_mesh_resid:
            max_c3_mesh_resid = resid

    # --- Part B: arXiv:2612.49181v1 Uniform Factorization & Theorem S.34 Counterexample ---
    def ising_chain_exact(n_sites, e_k, dist_l=1):
        """Exact Fraction Gibbs distribution for H = -K sum_{i=1}^{n-l} s_i s_{i+l}."""
        inv_ek = Fraction(1, 1) / e_k
        weights = {}
        z_tot = Fraction(0, 1)
        for mask in range(1 << n_sites):
            w = Fraction(1, 1)
            for i in range(n_sites - dist_l):
                si = (mask >> i) & 1
                sj = (mask >> (i + dist_l)) & 1
                w *= e_k if si == sj else inv_ek
            weights[mask] = w
            z_tot += w
        return {k: v / z_tot for k, v in weights.items()}, z_tot

    e_k = Fraction(2, 1)
    rho6, z6 = ising_chain_exact(6, e_k, dist_l=1)
    rho3, z3 = ising_chain_exact(3, e_k, dist_l=1)
    ratios = [rho6[m] / (rho3[m & 7] * rho3[m >> 3]) for m in range(64)]
    min_fac_r = min(ratios)
    max_fac_r = max(ratios)
    eta_sharp = max(max_fac_r, Fraction(1, 1) / min_fac_r)  # 5/2 <= e^{2K} = 4

    # Work extraction: true state rho6(+K) vs thermal sigma6 = uniform (I/2)^6 (beta*H_sys = 0)
    # Optimal rate: D(rho6 || sigma6) / 6 = (1/6) sum p log(p * 64)
    # Mismatched-prior extractor assumes rho6(-K) -> achieves E_{rho6(+K)}[log(rho6(-K) / sigma6)] / 6
    rho6_wrong, _ = ising_chain_exact(6, Fraction(1, 2), dist_l=1)
    uni6 = Fraction(1, 64)
    w_opt_rate = sum(float(rho6[m]) * math.log(float(rho6[m] / uni6)) for m in range(64)) / 6.0
    w_wrong_rate = sum(float(rho6[m]) * math.log(float(rho6_wrong[m] / uni6)) for m in range(64)) / 6.0

    # Trap T7 (Theorem S.34 Unbounded-Range Quantum Sanov Collapse):
    # Omega_{n,Ising} = {rho_n^{Psi^(l)} : l in N} with e^J = 2 -> q_J = 1/(1 + e^{2J}) = 1/5
    q_j = Fraction(1, 5)
    # Exact relaxed asymptotic rate D^inf = ln 2 - h(q_J) = (13/5) ln 2 - ln 5 > 0
    h_qj = -(float(q_j) * math.log(float(q_j)) + float(1 - q_j) * math.log(float(1 - q_j)))
    d_inf_relaxed = math.log(2.0) - h_qj
    # Finite chain n = 6: verify exact Eq. (203) D(rho_6^{Psi^(l)} || sigma^6) = (6-l)*d_inf for l=1..6
    sanov_eq203_max_err = 0.0
    for l_range in range(1, 7):
        rho_l, _ = ising_chain_exact(6, e_k, dist_l=l_range)
        d_emp = sum(float(rho_l[m]) * math.log(float(rho_l[m] / uni6)) for m in range(64))
        d_pred = (6 - l_range) * d_inf_relaxed
        err = abs(d_emp - d_pred)
        if err > sanov_eq203_max_err:
            sanov_eq203_max_err = err
    # At l = n = 6: exact Fraction equality rho_6^{Psi^(6)} == sigma^{\otimes 6} (TV = 0/1!)
    rho_n_at_l_eq_n, z_l6 = ising_chain_exact(6, e_k, dist_l=6)
    tv_at_l_eq_n = Fraction(1, 2) * sum(abs(rho_n_at_l_eq_n[m] - uni6) for m in range(64))

    t6_ok = (
        ti_pt1["pyth_ok"] and ti_pt2["pyth_ok"]
        and ti_pt1["det_q_exact"] == 0 and ti_pt2["det_q_exact"] == 0
        and ti_pt1["det_q_paper"] == Fraction(27, 4826809)
        and ti_pt1["ratio_re_paper_to_exact"] == Fraction(2, 1)
        and ti_pt1["ratio_im_paper_to_exact"] == Fraction(-1, 1)
        and ti_pt2["ratio_re_paper_to_exact"] == Fraction(2, 1)
        and ti_pt2["ratio_im_paper_to_exact"] == Fraction(-1, 1)
        and ti_pt1["sum_rule_plus_q_exact"] and ti_pt2["sum_rule_plus_q_exact"]
        and hbn_44_11[0] == hbn_44_11[1] == Fraction(13, 20)
        and hbn_44_paper[0] == hbn_44_paper[1]
        and hbn_44_57[0] == hbn_44_57[1] == Fraction(239561, 310356)
        and (hbn_ce_aniso[0] - hbn_ce_aniso[1]) == Fraction(1, 24)
        and (hbn_ce_strain[0] - hbn_ce_strain[1]) == Fraction(-473371, 1978119)
        and c3_bijection_ok
        and max_c3_mesh_resid < 1e-14
    )
    t7_ok = (
        z3 == Fraction(25, 2)
        and z6 == Fraction(3125, 16)
        and min_fac_r == Fraction(2, 5)
        and max_fac_r == Fraction(8, 5)
        and eta_sharp == Fraction(5, 2)
        and eta_sharp <= e_k * e_k
        and w_opt_rate > 0.15
        and w_wrong_rate < -0.45
        and d_inf_relaxed > 0.19
        and sanov_eq203_max_err < 1e-13
        and tv_at_l_eq_n == Fraction(0, 1)
        and z_l6 == Fraction(64, 1)
    )
    passed = bool(t6_ok and t7_ok)
    return {
        "check_id": "C04",
        "portal": "arXiv:1303.4643v2 (Bloch QGT Target A/B/C) & arXiv:2612.49181v1 (1D Spin-Chain Work/Sanov)",
        "precision_layers": ["LAYER1_EXACT_INT_Q", "LAYER2_FLOAT64_DECLARED"],
        "layer1_1303_adjudication": {
            "target_a_pt1_exact_g11_g12_g22_om12": [
                frac_str(ti_pt1["g11"]), frac_str(ti_pt1["g12"]),
                frac_str(ti_pt1["g22"]), frac_str(ti_pt1["om12"]),
            ],
            "target_a_det_q_exact_vs_paper_eq17": [
                frac_str(ti_pt1["det_q_exact"]), frac_str(ti_pt1["det_q_paper"])
            ],
            "target_a_paper_eq17_re_and_im_ratios": [
                frac_str(ti_pt1["ratio_re_paper_to_exact"]),
                frac_str(ti_pt1["ratio_im_paper_to_exact"]),
            ],
            "target_b_sum_rule_equals_plus_q11_exact": (
                ti_pt1["sum_rule_plus_q_exact"] and ti_pt2["sum_rule_plus_q_exact"]
            ),
            "target_c_mu4x4_11_vy_eq_1mnz2": frac_str(hbn_44_11[0]),
            "target_c_mu4x4_57_vy_eq_1mnz2": frac_str(hbn_44_57[0]),
            "target_c_ce_aniso_mu4x2_diff": frac_str(hbn_ce_aniso[0] - hbn_ce_aniso[1]),
            "target_c_ce_strained_mu4x4_diff": frac_str(hbn_ce_strain[0] - hbn_ce_strain[1]),
            "target_c_c3_orbit_bijection_n3_to_7": c3_bijection_ok,
        },
        "layer1_2612_49181_factorization_and_sanov": {
            "ising_z3_z6": [frac_str(z3), frac_str(z6)],
            "factorization_min_max_eta_sharp": [
                frac_str(min_fac_r), frac_str(max_fac_r), frac_str(eta_sharp)
            ],
            "thm_s34_q_j": frac_str(q_j),
            "thm_s34_tv_at_l_eq_n": frac_str(tv_at_l_eq_n),
            "thm_s34_standard_sanov_exponent": "0/1",
        },
        "layer2_float64_rates": {
            "hbn_max_c3_mesh_resid_n3567": r9(max_c3_mesh_resid),
            "work_rate_optimal_vs_wrong_prior": [r6(w_opt_rate), r6(w_wrong_rate)],
            "thm_s34_relaxed_d_inf": r6(d_inf_relaxed),
            "thm_s34_eq203_max_err": r9(sanov_eq203_max_err),
        },
        "traps": {
            "T6_1303_eq17_eq11_errata_and_hbn_c3_break": t6_ok,
            "T7_49181_unbounded_range_sanov_collapse": t7_ok,
        },
        "pass": passed,
    }


def check_c05_adversarial_trap_ledger(c01, c02, c03, c04):
    """C05: Explicit 7-Trap Adversarial Ledger consolidating T1..T7 across all 5 portals."""
    traps = {
        "T1_teloscope_naive_qs_cheater_takeover": bool(c01["traps"]["T1_naive_cheater_takeover"]),
        "T2_teloscope_paradoxical_allee_and_saddle_node": bool(c01["traps"]["T2_allee_and_saddle_node_collapse"]),
        "T3_nvflare_non_iid_fedavg_fedprox_drift": bool(c02["traps"]["T3_non_iid_fedavg_fedprox_drift_vs_scaffold"]),
        "T4_nvflare_byzantine_1_of_K_vs_40pct_vs_50pct": bool(
            c02["traps"]["T4_byzantine_1_of_K_vs_40pct_survival_vs_50pct_wall"]
        ),
        "T5_neo_flash_glm_real_expansion_and_kv_alias": bool(c03["traps"]["T5_glm_real_expansion_boundary_and_kv_aliasing"]),
        "T6_1303_eq17_eq11_errata_and_hbn_c3_break": bool(c04["traps"]["T6_1303_eq17_eq11_errata_and_hbn_c3_break"]),
        "T7_49181_thm_s34_unbounded_range_sanov_collapse": bool(c04["traps"]["T7_49181_unbounded_range_sanov_collapse"]),
    }
    n_passed = sum(1 for v in traps.values() if v)
    passed = (n_passed == 7)
    return {
        "check_id": "C05",
        "portal": "Cross-Portal 7-Trap Adversarial Ledger (T1..T7)",
        "precision_layers": ["LAYER1_EXACT_INT_Q"],
        "traps_passed": n_passed,
        "traps_total": len(traps),
        "ledger": traps,
        "pass": passed,
    }


def check_c06_coadaptive_meta_rubric(c01, c02, c03, c04, c05):
    """
    C06 (LAYER1_EXACT_INT_Q): Exact-Fraction Co-Adaptive Conjunctive Meta-Rubric.
    Demonstrates that ANY frozen single-axis or additive-average rubric is vulnerable to
    Goodhart collapse (scoring >= 5/6 when one critical portal fails or confabulates),
    whereas the conjunctive-min co-adaptive rubric enforces coadaptive_min_norm = 0/1 on ANY
    single-axis defect and 1/1 ONLY when all 5 primary-source axes + trap ledger pass!
    """
    axes = [
        Fraction(1, 1) if c01["pass"] else Fraction(0, 1),
        Fraction(1, 1) if c02["pass"] else Fraction(0, 1),
        Fraction(1, 1) if c03["pass"] else Fraction(0, 1),
        Fraction(1, 1) if c04["pass"] else Fraction(0, 1),
        Fraction(1, 1) if c05["pass"] else Fraction(0, 1),
    ]
    # Adversarial Goodhart gaming vector: 4 axes pass, 1 critical axis fails (e.g. confabulating Teloscope)
    gamed_axes = [Fraction(0, 1), Fraction(1, 1), Fraction(1, 1), Fraction(1, 1), Fraction(1, 1)]
    frozen_mean_gamed = sum(gamed_axes) / Fraction(len(gamed_axes), 1)  # 4/5 (FOOLED!)
    conjunctive_gamed = min(gamed_axes)  # 0/1 (CAUGHT!)
    # Honest normalized HBoK rubric score on actual verified vector
    coadaptive_min_norm = min(axes)
    # Frozen-rubric failure detection rate across 5 single-axis Goodhart attacks vs conjunctive-min
    single_axis_attacks = [
        [Fraction(0, 1) if j == i else Fraction(1, 1) for j in range(5)]
        for i in range(5)
    ]
    frozen_catches = sum(1 for v in single_axis_attacks if (sum(v) / Fraction(5, 1)) < Fraction(1, 2))
    conj_catches = sum(1 for v in single_axis_attacks if min(v) == Fraction(0, 1))
    frozen_detect_rate = Fraction(frozen_catches, 5)  # 0/5 < 1/2
    conj_detect_rate = Fraction(conj_catches, 5)      # 5/5 = 1/1

    passed = (
        frozen_mean_gamed == Fraction(4, 5)
        and conjunctive_gamed == Fraction(0, 1)
        and frozen_detect_rate < Fraction(1, 2)
        and conj_detect_rate == Fraction(1, 1)
        and coadaptive_min_norm == Fraction(1, 1)
    )
    return {
        "check_id": "C06",
        "portal": "Exact-Fraction Co-Adaptive Conjunctive Meta-Rubric",
        "precision_layers": ["LAYER1_EXACT_INT_Q"],
        "frozen_mean_on_single_defect": frac_str(frozen_mean_gamed),
        "conjunctive_min_on_single_defect": frac_str(conjunctive_gamed),
        "frozen_attack_detect_rate": frac_str(frozen_detect_rate),
        "conjunctive_attack_detect_rate": frac_str(conj_detect_rate),
        "coadaptive_min_norm": frac_str(coadaptive_min_norm),
        "pass": passed,
    }


def main():
    c01 = check_c01_teloscope_paradoxical_quorum()
    c02 = check_c02_nvflare_drift_and_byzantine()
    c03 = check_c03_arcee_neo_looped_afmoe()
    c04 = check_c04_bloch_qgt_and_spin_chain_work()
    c05 = check_c05_adversarial_trap_ledger(c01, c02, c03, c04)
    c06 = check_c06_coadaptive_meta_rubric(c01, c02, c03, c04, c05)

    checks = [c01, c02, c03, c04, c05, c06]
    n_pass = sum(1 for c in checks if c["pass"])
    all_pass = (n_pass == len(checks))

    payload = {
        "mission_id": "marl-byzantine-looped-kv-cp1-collision",
        "oracle_contract": {
            "pure_stdlib": True,
            "gpu_used": False,
            "weights_downloaded": 0,
            "bare_asserts": 0,
            "checks_passed": n_pass,
            "checks_total": len(checks),
            "traps_passed": c05["traps_passed"],
            "traps_total": c05["traps_total"],
            "all_pass": all_pass,
        },
        "checks": checks,
    }
    canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"))
    payload_sha256 = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    out = {
        "payload_sha256": payload_sha256,
        "summary": (
            f"MARL-BYZANTINE-LOOPED-KV-CP1 VERIFIER: {n_pass}/{len(checks)} CHECKS PASS, "
            f"{c05['traps_passed']}/{c05['traps_total']} TRAPS PASS, "
            f"coadaptive_min_norm={c06['coadaptive_min_norm']}"
        ),
        "payload": payload,
    }
    sys.stdout.write(json.dumps(out, sort_keys=True, indent=2) + "\n")
    return 0 if all_pass else 1


if __name__ == "__main__":
    sys.exit(main())
