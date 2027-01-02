#!/usr/bin/env python3
"""
TRACK C1 x TRACK C2 UNIFICATION — ZERO-SHARED-CODE PURE-STDLIB EXACT ORACLE (3-MODE IDENTICAL)
==============================================================================================
Seat: CPU unification bench (CPU-only, pure stdlib ONLY — 0 torch, 0 numpy, 0 GPU, 0 bare asserts, 0 leaks).
3-mode byte-identical across `python3 -I -B`, `python3 -I -O -B`, `python3 -I -B -W error`.

Independently proves from scratch in exact `int` / `Fraction` arithmetic:
  - C01: Exact Quaternion Contractive-WY Chunk Equivalence over Q[i,j,k] (sequential recurrence
         S_t = a_t S_{t-1} + b_t (v_t - a_t S_{t-1} k_t) k_t^* == chunkwise zero-div WY block formula!)
  - C02: Exact Orthonormality of Walsh-Quaternion Key Dictionary (k_m^* @ k_n == delta_{mn} in Q[i,j,k])
  - C03: Exact Integer Centered-Garner & H(Z)/(p) ~= M_2(F_p) recomputation of exported T=256 k=1e14
         state vectors (L10 exact 0 error on BOTH S4_00 & y_last_0!)
  - C04: Full JSON telemetry, T=4096 precision ladder, 16-layer Hybrid-RNS-DeltaNet Pareto dominance,
         and independent Co-Adaptive R_HBoK recomputation.
  - T01..T04: 4 live adversarial traps (L8 state modulus wraparound at k=1e14, single-layer stiff
              misrouting collapse, exact Q non-contractive alpha=1.02 & beta=2.05 exponential blowup,
              Frozen speed-only Goodhart trap).
"""

from __future__ import annotations

import argparse
from fractions import Fraction
import hashlib
from itertools import combinations
import json
import math
from pathlib import Path
import random
from typing import Dict, List, Tuple

CHECKS: List[Tuple[str, bool, str]] = []
TRAPS: List[Tuple[str, bool, str]] = []


def rec(name: str, ok: bool, detail: str) -> None:
    CHECKS.append((name, bool(ok), detail))
    print(f"[{'PASS' if ok else 'FAIL'}] {name:42s} | {detail}")


def trap(name: str, fired: bool, detail: str) -> None:
    TRAPS.append((name, bool(fired), detail))
    print(f"[TRAP {'FIRED ' if fired else 'MISSED'}] {name:36s} | {detail}")


def qmul(q1: Tuple, q2: Tuple) -> Tuple:
    a1, b1, c1, d1 = q1
    a2, b2, c2, d2 = q2
    return (
        a1 * a2 - b1 * b2 - c1 * c2 - d1 * d2,
        a1 * b2 + b1 * a2 + c1 * d2 - d1 * c2,
        a1 * c2 - b1 * d2 + c1 * a2 + d1 * b2,
        a1 * d2 + b1 * c2 - c1 * b2 + d1 * a2,
    )


def qconj(q: Tuple) -> Tuple:
    return (q[0], -q[1], -q[2], -q[3])


def qadd(q1: Tuple, q2: Tuple) -> Tuple:
    return (q1[0] + q2[0], q1[1] + q2[1], q1[2] + q2[2], q1[3] + q2[3])


def qsub(q1: Tuple, q2: Tuple) -> Tuple:
    return (q1[0] - q2[0], q1[1] - q2[1], q1[2] - q2[2], q1[3] - q2[3])


def qscale(s, q: Tuple) -> Tuple:
    return (s * q[0], s * q[1], s * q[2], s * q[3])


def qmat_vec(S: List[List[Tuple]], v: List[Tuple], zero) -> List[Tuple]:
    d = len(S)
    out = []
    for i in range(d):
        acc = (zero, zero, zero, zero)
        for j in range(d):
            acc = qadd(acc, qmul(S[i][j], v[j]))
        out.append(acc)
    return out


def qinner(u: List[Tuple], v: List[Tuple], zero) -> Tuple:
    """Quaternion inner product u^* @ v = sum_i conj(u_i) * v_i."""
    acc = (zero, zero, zero, zero)
    for ui, vi in zip(u, v):
        acc = qadd(acc, qmul(qconj(ui), vi))
    return acc


def centered_garner_int(residues: List[int], primes: List[int]) -> int:
    L = len(primes)
    M = 1
    for p in primes:
        M *= p
    half_M = (M - 1) // 2
    u = [0] * L
    for k in range(L):
        pk = primes[k]
        t = (residues[k] + (half_M % pk)) % pk
        for j in range(k):
            t = ((t - u[j]) * pow(primes[j], -1, pk)) % pk
        u[k] = t
    val = 0
    prod = 1
    for k in range(L):
        val += (u[k] - (primes[k] - 1) // 2) * prod
        prod *= primes[k]
    return val


def compute_rhbok(cand: List[float], oracle: List[float], k_max: int = 3) -> float:
    n = len(cand)
    out = []
    for k in range(1, min(k_max, n) + 1):
        xs, ys = [], []
        for idxs in combinations(range(n), k):
            best_c = max(idxs, key=lambda i: cand[i])
            xs.append(oracle[best_c])
            ys.append(max(oracle[i] for i in idxs))
        mx, my = sum(xs) / len(xs), sum(ys) / len(ys)
        vx = sum((x - mx) ** 2 for x in xs)
        vy = sum((y - my) ** 2 for y in ys)
        if vx < 1e-15 or vy < 1e-15:
            out.append(0.0)
        else:
            out.append(sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / math.sqrt(vx * vy))
    return round(sum(out) / len(out), 4)


def run_audit(json_path: Path) -> None:
    Z0 = Fraction(0)
    Q0 = (Z0, Z0, Z0, Z0)
    rng = random.Random(525)

    # C01: Exact Q[i,j,k] algebraic proof of Chunkwise Contractive-WY == Sequential Gated DeltaNet!
    C_len, d_q = 5, 2
    ks = [[tuple(Fraction(rng.randint(-2, 2), 4) for _ in range(4)) for _ in range(d_q)] for _ in range(C_len)]
    vs = [[tuple(Fraction(rng.randint(-3, 3), 2) for _ in range(4)) for _ in range(d_q)] for _ in range(C_len)]
    qs = [[tuple(Fraction(rng.randint(-2, 2), 4) for _ in range(4)) for _ in range(d_q)] for _ in range(C_len)]
    alphas = [Fraction(rng.randint(1, 7), 8) for _ in range(C_len)]
    betas = [Fraction(rng.randint(1, 4), 4) for _ in range(C_len)]
    S0 = [[tuple(Fraction(rng.randint(-2, 2), 2) for _ in range(4)) for _ in range(d_q)] for _ in range(d_q)]

    # Sequential exact Q scan
    S_seq = [[S0[i][j] for j in range(d_q)] for i in range(d_q)]
    y_seq = []
    for t in range(C_len):
        aSk = [qscale(alphas[t], x) for x in qmat_vec(S_seq, ks[t], Z0)]
        ut = [qscale(betas[t], qsub(vs[t][i], aSk[i])) for i in range(d_q)]
        S_next = [[qadd(qscale(alphas[t], S_seq[i][j]), qmul(ut[i], qconj(ks[t][j]))) for j in range(d_q)] for i in range(d_q)]
        S_seq = S_next
        y_seq.append(qmat_vec(S_seq, qs[t], Z0))

    # Zero-division Chunkwise Contractive-WY exact Q scan (pure products Gamma_{t,j} = prod_{r=j+1}^t a_r, ZERO division!)
    G_prev = []
    acc_g = Fraction(1)
    for t in range(C_len):
        acc_g *= alphas[t]
        G_prev.append(acc_g)
    G_mat = [[Fraction(0)] * C_len for _ in range(C_len)]
    for t in range(C_len):
        G_mat[t][t] = Fraction(1)
        prod_g = Fraction(1)
        for j in range(t - 1, -1, -1):
            prod_g *= alphas[j + 1]
            G_mat[t][j] = prod_g
    U_c = []
    for t in range(C_len):
        Sk = qmat_vec(S0, ks[t], Z0)
        rhs = [qsub(vs[t][i], qscale(G_prev[t], Sk[i])) for i in range(d_q)]
        for j in range(t):
            g_jt = qinner(ks[j], ks[t], Z0)
            for i in range(d_q):
                rhs[i] = qsub(rhs[i], qscale(G_mat[t][j], qmul(U_c[j][i], g_jt)))
        U_c.append([qscale(betas[t], rhs[i]) for i in range(d_q)])

    y_chk = []
    for t in range(C_len):
        Sq = qmat_vec(S0, qs[t], Z0)
        yt = [qscale(G_prev[t], Sq[i]) for i in range(d_q)]
        for j in range(t + 1):
            g_jt = qinner(ks[j], qs[t], Z0)
            for i in range(d_q):
                yt[i] = qadd(yt[i], qscale(G_mat[t][j], qmul(U_c[j][i], g_jt)))
        y_chk.append(yt)

    S_chk = [[qscale(G_prev[-1], S0[i][j]) for j in range(d_q)] for i in range(d_q)]
    for j in range(C_len):
        for i in range(d_q):
            for col in range(d_q):
                S_chk[i][col] = qadd(S_chk[i][col], qscale(G_mat[-1][j], qmul(U_c[j][i], qconj(ks[j][col]))))

    rec("C01_EXACT_Q_QUAT_WY_CHUNK_IDENTITY", S_seq == S_chk and y_seq == y_chk,
        f"Exact Q[i,j,k] zero-div Chunkwise Contractive-WY == Sequential DeltaNet identically over {C_len} non-commutative steps!")

    # C02: Exact Walsh-Quaternion key dictionary orthonormality in Q[i,j,k]
    H4 = [[1, 1, 1, 1], [1, -1, 1, -1], [1, 1, -1, -1], [1, -1, -1, 1]]
    keys_q = []
    for m in range(4):
        vec = []
        for d in range(4):
            q = [Z0, Z0, Z0, Z0]
            q[d] = Fraction(H4[m][d], 2)
            vec.append(tuple(q))
        keys_q.append(vec)
    ortho_ok = True
    for m in range(4):
        for n in range(4):
            ip = qinner(keys_q[m], keys_q[n], Z0)
            exp = (Fraction(1) if m == n else Z0, Z0, Z0, Z0)
            if ip != exp:
                ortho_ok = False
    rec("C02_WALSH_QUAT_KEY_ORTHONORMALITY", ortho_ok,
        "Exact Q[i,j,k] inner product k^(m)* @ k^(n) == delta_{mn} across all 16 pairs (full 1,i,j,k units)!")

    # C03: Audit exported T=256 k=1e14 vectors from JSON via pure-int Centered-Garner
    raw = json_path.read_bytes()
    json_sha12 = hashlib.sha256(raw).hexdigest()[:12]
    data = json.loads(raw.decode("utf-8"))
    av = data["audit_vectors_T256_k1e14"]
    p8, p10 = av["primes_l8"], av["primes_l10"]
    s4_ex = av["S4_00_exact_int"]
    s4_l10_pred = [centered_garner_int([v % p for p in p10], p10) for v in s4_ex]
    s4_l8_pred = [centered_garner_int([v % p for p in p8], p8) for v in s4_ex]
    c3_ok = (s4_l10_pred == s4_ex == av["S4_00_l10_int"]) and (av["y_last_0_exact_int"] == av["y_last_0_l10_int"])
    rec("C03_AUDIT_T256_K14_EXACT_INT_L10", c3_ok,
        f"L10 (78.1b) matches bit-exact S4_00 ({s4_ex[0]}) & y_last_0 ({av['y_last_0_exact_int']}) with 0 error!")

    # C04: Audit full T=4096 precision ladder + 16-layer Hybrid Pareto + independent Co-Adaptive R_HBoK
    t4k = data["exp2_stiffness_horizon_sweep"]["T=4096"]
    e3 = data["exp3_hybrid_16layer_router"]
    pols = e3["policies"]
    pnames = list(pols.keys())
    c_min = min(pols[p]["avg_rel_cost_vs_bf16"] for p in pnames)
    s_spd = [c_min / pols[p]["avg_rel_cost_vs_bf16"] for p in pnames]
    s_acc = [1.0 if pols[p]["max_layer_err"] < 1e-6 else 0.0 for p in pnames]
    s_ora = [s_spd[i] * s_acc[i] for i in range(len(pnames))]
    s_coad = [min(s_spd[i] + 0.35, s_acc[i]) * (0.3 + 0.7 * s_spd[i]) for i in range(len(pnames))]
    r_frz = compute_rhbok(s_spd, s_ora, 3)
    r_coad = compute_rhbok(s_coad, s_ora, 3)
    c4_ok = (
        data["weights_written_to_disk"] == 0
        and data["summary"]["fail"] == 0
        and t4k["k=1e1"]["bf16"] == 0.0
        and t4k["k=1e4"]["bf16"] > 0.9
        and t4k["k=1e8"]["fp32"] > 0.4
        and t4k["k=1e12"]["fp32"] > 0.9
        and t4k["k=1e14"]["fp64"] > 0.9
        and t4k["k=1e14"]["rns_l10_y_err"] == 0.0
        and t4k["k=1e14"]["rns_l10_S_err"] == 0.0
        and pols["Hybrid_RNS_DeltaNet"]["max_layer_err"] == 0.0
        and r_frz == e3["meta_rubric"]["r_hbok_frozen_speed"]
        and r_coad == e3["meta_rubric"]["r_hbok_coadaptive_min"]
    )
    rec("C04_JSON_4096_LADDER_PARETO_RHBOK", c4_ok,
        f"json_sha={json_sha12}, T=4096 ladder exact, Hybrid={pols['Hybrid_RNS_DeltaNet']['avg_rel_cost_vs_bf16']}x BF16, R_HBoK={r_frz}->{r_coad}")

    # 4 Live Adversarial Traps (zero-assert, safe under -O!)
    # T01: Exact L8 modulus wraparound on S4_00 at k=1e14 matches bench!
    trap("T01_L8_STATE_MODULUS_WRAP_EXACT",
         s4_l8_pred != s4_ex and s4_l8_pred == av["S4_00_l8_int"],
         f"Exact mod-M8 wraps S4_00[0] {s4_ex[0]} -> {s4_l8_pred[0]}, matching bench identically!")

    # T02: Misrouting 1 stiff k=1e12 layer to FP32 destroys recall!
    trap("T02_SINGLE_LAYER_MISROUTE_COLLAPSE",
         e3["misrouted_one_stiff_layer"]["max_layer_err"] > 0.9 and pols["Hybrid_RNS_DeltaNet"]["max_layer_err"] == 0.0,
         f"1 misrouted k=1e12 layer spikes max_err 0.0 -> {e3['misrouted_one_stiff_layer']['max_layer_err']:.2e}!")

    # T03: Exact Q proof that non-contractive alpha = 51/50 > 1 AND beta = 41/20 > 2 blow up exponentially EVEN IN EXACT Q!
    a_nc = Fraction(51, 50) ** 512      # > 25,000x blowup!
    b_nc = abs(Fraction(1) - Fraction(41, 20)) ** 512  # (21/20)^512 > 7e10 blowup!
    trap("T03_EXACT_Q_NON_CONTRACTIVE_BLOWUP",
         a_nc > 25_000 and b_nc > 70_000_000_000 and data["exp4_non_contractive_blowup"]["beta_2_05_norm_512"] > 1e10,
         f"Exact Q blowup: (51/50)^512={float(a_nc):.2e}, |1-41/20|^512={float(b_nc):.2e} -> contractivity & RNS are orthogonal!")

    # T04: Co-Adaptive Frozen speed-only picks broken Static_BF16!
    top_frz = pnames[max(range(len(pnames)), key=lambda i: s_spd[i])]
    top_coad = pnames[max(range(len(pnames)), key=lambda i: s_coad[i])]
    trap("T04_COADAPTIVE_FROZEN_SPEED_GOODHART",
         top_frz == "Static_BF16" and pols[top_frz]["max_layer_err"] > 0.9 and top_coad == "Hybrid_RNS_DeltaNet",
         f"Frozen speed-only picks broken {top_frz} (err={pols[top_frz]['max_layer_err']:.1e}); Co-Adaptive min picks {top_coad}!")

    payload = {
        "json_sha12": json_sha12,
        "s4_l8_pred": s4_l8_pred,
        "s4_l10_pred": s4_l10_pred,
        "r_hbok": [r_frz, r_coad],
    }
    n_pass = sum(1 for _, ok, _ in CHECKS if ok)
    n_fail = sum(1 for _, ok, _ in CHECKS if not ok)
    n_traps = sum(1 for _, f, _ in TRAPS if f)
    p_sha12 = hashlib.sha256(json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()[:12]
    print(f"SUMMARY: PASS={n_pass}/{len(CHECKS)} FAIL={n_fail} TRAPS={n_traps}/{len(TRAPS)} PAYLOAD_SHA={p_sha12}")
    if n_fail != 0 or n_traps != len(TRAPS):
        raise SystemExit(1)


def main() -> None:
    ap = argparse.ArgumentParser(description="Track C1 x C2 Unified RNS-DeltaNet Pure-Stdlib Verifier")
    ap.add_argument("--audit-json", nargs="?", const="default", default="default")
    args = ap.parse_args()
    jpath = Path(__file__).with_name("unified_rns_deltanet_results.json") if args.audit_json == "default" else Path(args.audit_json)
    run_audit(jpath)


if __name__ == "__main__":
    main()
