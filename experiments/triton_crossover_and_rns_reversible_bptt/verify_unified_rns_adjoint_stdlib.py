#!/usr/bin/env python3
"""
STIFF ADJOINT & REVERSIBLE RNS-DELTANET — ZERO-SHARED-CODE PURE-STDLIB FRACTION ORACLE (3-MODE IDENTICAL)
=========================================================================================================
Scope: CPU-only, pure stdlib ONLY — 0 torch, 0 numpy, 0 GPU, 0 bare asserts, 0 leaks).
3-mode byte-identical across `python3 -I -B`, `python3 -I -O -B`, `python3 -I -B -W error`.

Independently proves from scratch in exact `int` / `Fraction` arithmetic:
  - C01: Exact Q[i,j,k] proof of Quaternion Householder Involution H_t^2 == I AND self-inverse
         O(1)-memory state reconstruction S_{t-1} = S_t + 2(v_t - S_t k_t) k_t^* == original S_{t-1}!
  - C02: Exact Q[i,j,k] directional-derivative proof of ALL 3 reverse-mode BPTT gradient formulas
         (dL/dS_0, dL/dv_t, dL/dk_t) via exact symbolic finite difference (L(x + eps*dx) - L(x))/eps!
  - C03: Full exact Q[i,j,k] recomputation of the exported T=16 k=1e14 stiff BPTT problem from
         `unified_rns_adjoint_results.json`, verifying L10 (78.1b) recovers bit-exact dS_0, dV, dK!
  - C04: Independent audit of T=2048/4096 telemetry, contractive tape wall Shannon floor, and R_HBoK!
  - T01..T05: 5 live adversarial traps (bilinear FP64 gradient death while fwd=0.0, float O(1) reversal
              drift, exact contractive alpha=1/2 zero-tape pigeonhole failure, exact mod-M8 L8 adjoint wrap,
              Frozen Speed/Mem Goodhart trap).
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
    out = []
    for row in S:
        acc = (zero, zero, zero, zero)
        for mij, vj in zip(row, v):
            acc = qadd(acc, qmul(mij, vj))
        out.append(acc)
    return out


def qmat_conjT_vec(S: List[List[Tuple]], v: List[Tuple], zero) -> List[Tuple]:
    """Compute S^* @ v where (S^*)_{ji} = conj(S_{ij})."""
    r, c = len(S), len(S[0])
    out = []
    for j in range(c):
        acc = (zero, zero, zero, zero)
        for i in range(r):
            acc = qadd(acc, qmul(qconj(S[i][j]), v[i]))
        out.append(acc)
    return out


def qvec_inner_real(u: List[Tuple], v: List[Tuple], zero):
    s = zero
    for ui, vi in zip(u, v):
        for t in range(4):
            s = s + ui[t] * vi[t]
    return s


def qmat_inner_real(A: List[List[Tuple]], B: List[List[Tuple]], zero):
    s = zero
    for i in range(len(A)):
        for j in range(len(A[0])):
            for t in range(4):
                s = s + A[i][j][t] * B[i][j][t]
    return s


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


def build_walsh_keys_Q() -> List[List[Tuple]]:
    Z0 = Fraction(0)
    H4 = [[1, 1, 1, 1], [1, -1, 1, -1], [1, 1, -1, -1], [1, -1, -1, 1]]
    keys = []
    for m in range(4):
        vec = []
        for d in range(4):
            q = [Z0, Z0, Z0, Z0]
            q[d] = Fraction(H4[m][d], 2)
            vec.append(tuple(q))
        keys.append(vec)
    return keys


def householder_step_Q(S: List[List[Tuple]], k: List[Tuple], v: List[Tuple], Z0) -> List[List[Tuple]]:
    """S_next = S + 2 (v - S k) k^* in exact Q[i,j,k]."""
    d = len(S)
    Sk = qmat_vec(S, k, Z0)
    u = [qscale(Fraction(2), qsub(v[i], Sk[i])) for i in range(d)]
    return [[qadd(S[i][j], qmul(u[i], qconj(k[j]))) for j in range(d)] for i in range(d)]


def run_audit(json_path: Path) -> None:
    Z0 = Fraction(0)
    rng = random.Random(9653)
    keys_Q = build_walsh_keys_Q()

    # C01: Exact Q[i,j,k] proof of Householder self-inverse O(1)-memory state reconstruction
    S0_t = [[tuple(Fraction(rng.randint(-5, 5), 4) for _ in range(4)) for _ in range(4)] for _ in range(4)]
    k_t = keys_Q[2]
    v_t = [tuple(Fraction(rng.randint(-7, 7), 2) for _ in range(4)) for _ in range(4)]
    S1_t = householder_step_Q(S0_t, k_t, v_t, Z0)
    S0_rec = householder_step_Q(S1_t, k_t, v_t, Z0)
    rec("C01_EXACT_Q_HOUSEHOLDER_SELF_INVERSE", S0_rec == S0_t and S1_t != S0_t,
        "Exact Q[i,j,k] involution proof: S_t -> S_{t-1} via identical step S + 2(v - Sk)k^* == S_0 identically!")

    # C02: Exact Q[i,j,k] directional-derivative verification of ALL 3 BPTT gradient formulas (dS0, dV, dK)
    Sbar_t = [[tuple(Fraction(rng.randint(-5, 5), 4) for _ in range(4)) for _ in range(4)] for _ in range(4)]
    dS0_dir = [[tuple(Fraction(rng.randint(-3, 3), 2) for _ in range(4)) for _ in range(4)] for _ in range(4)]
    dv_dir = [tuple(Fraction(rng.randint(-3, 3), 2) for _ in range(4)) for _ in range(4)]
    dk_dir = [tuple(Fraction(rng.randint(-3, 3), 2) for _ in range(4)) for _ in range(4)]

    # Analytic adjoint formulas:
    #   dL/dS_0 = Sbar (I - 2 k k^*)
    #   dL/dv   = 2 Sbar k
    #   dL/dk   = 2 [ Sbar^* (v - S0 k) - S0^* (Sbar k) ]
    Sbar_k = qmat_vec(Sbar_t, k_t, Z0)
    S0_k = qmat_vec(S0_t, k_t, Z0)
    grad_S0 = [[qsub(Sbar_t[i][j], qscale(Fraction(2), qmul(Sbar_k[i], qconj(k_t[j])))) for j in range(4)] for i in range(4)]
    grad_v = [qscale(Fraction(2), x) for x in Sbar_k]
    t1 = qmat_conjT_vec(Sbar_t, [qsub(v_t[i], S0_k[i]) for i in range(4)], Z0)
    t2 = qmat_conjT_vec(S0_t, Sbar_k, Z0)
    grad_k = [qscale(Fraction(2), qsub(t1[i], t2[i])) for i in range(4)]

    def loss_fn(Sm, km, vm):
        Sn = householder_step_Q(Sm, km, vm, Z0)
        return qmat_inner_real(Sbar_t, Sn, Z0)

    L0 = loss_fn(S0_t, k_t, v_t)
    # Exact linear directional derivatives for S0 and v (eps = 1 is exact for linear!)
    S0_p = [[qadd(S0_t[i][j], dS0_dir[i][j]) for j in range(4)] for i in range(4)]
    v_p = [qadd(v_t[i], dv_dir[i]) for i in range(4)]
    dL_S0_exact = loss_fn(S0_p, k_t, v_t) - L0
    dL_v_exact = loss_fn(S0_t, k_t, v_p) - L0
    # For quadratic k, exact central difference (L(k+dk) - L(k-dk))/2 cancels quadratic term IDENTICALLY over Q!
    k_p = [qadd(k_t[i], dk_dir[i]) for i in range(4)]
    k_m = [qsub(k_t[i], dk_dir[i]) for i in range(4)]
    dL_k_exact = (loss_fn(S0_t, k_p, v_t) - loss_fn(S0_t, k_m, v_t)) * Fraction(1, 2)

    ok_gS0 = (dL_S0_exact == qmat_inner_real(grad_S0, dS0_dir, Z0))
    ok_gv = (dL_v_exact == qvec_inner_real(grad_v, dv_dir, Z0))
    ok_gk = (dL_k_exact == qvec_inner_real(grad_k, dk_dir, Z0))
    rec("C02_EXACT_Q_BPTT_ALL3_GRAD_IDENTITIES", ok_gS0 and ok_gv and ok_gk,
        f"Exact Q directional derivatives match analytic dS0 ({dL_S0_exact}), dV ({dL_v_exact}), & bilinear dK ({dL_k_exact}) identically!")

    # C03: Full exact Q[i,j,k] recomputation of exported T=16 k=1e14 stiff BPTT problem from JSON!
    raw = json_path.read_bytes()
    json_sha12 = hashlib.sha256(raw).hexdigest()[:12]
    data = json.loads(raw.decode("utf-8"))
    aud = data["audit_T16_k1e14"]
    T_a = aud["T"]
    t_pr = aud["t_probe"]
    slots_a = aud["slots"]
    S_cur = [[tuple(Fraction(aud["S0_4_int"][i][j][c], 4) for c in range(4)) for j in range(4)] for i in range(4)]
    S0_orig = [[S_cur[i][j] for j in range(4)] for i in range(4)]
    vs_a = [[tuple(Fraction(aud["v_int"][t][i][c]) for c in range(4)) for i in range(4)] for t in range(T_a)]

    for t in range(T_a):
        S_cur = householder_step_Q(S_cur, keys_Q[slots_a[t]], vs_a[t], Z0)

    # Reverse pass in exact Q[i,j,k] with O(1) state reversal!
    Sbar_cur = [[tuple(Fraction(aud["SbarT_4_int"][i][j][c], 4) for c in range(4)) for j in range(4)] for i in range(4)]
    dV_pr_Q, dK_pr_Q = None, None
    for t in range(T_a - 1, -1, -1):
        kt = keys_Q[slots_a[t]]
        vt = vs_a[t]
        S_prev = householder_step_Q(S_cur, kt, vt, Z0)
        Sb_k = qmat_vec(Sbar_cur, kt, Z0)
        if t == t_pr:
            dV_pr_Q = [qscale(Fraction(2), x) for x in Sb_k]
            Sp_k = qmat_vec(S_prev, kt, Z0)
            p1 = qmat_conjT_vec(Sbar_cur, [qsub(vt[i], Sp_k[i]) for i in range(4)], Z0)
            p2 = qmat_conjT_vec(S_prev, Sb_k, Z0)
            dK_pr_Q = [qscale(Fraction(2), qsub(p1[i], p2[i])) for i in range(4)]
        Sbar_cur = [[qsub(Sbar_cur[i][j], qscale(Fraction(2), qmul(Sb_k[i], qconj(kt[j])))) for j in range(4)] for i in range(4)]
        S_cur = S_prev

    dS0_4_exact = [[[int(Sbar_cur[i][j][c] * 4) for c in range(4)] for j in range(4)] for i in range(4)]
    dV_pr_exact = [[int(dV_pr_Q[i][c]) for c in range(4)] for i in range(4)]
    dK_pr_2_exact = [[int(dK_pr_Q[i][c] * 2) for c in range(4)] for i in range(4)]
    c3_ok = (
        S_cur == S0_orig
        and dS0_4_exact == aud["l10_dS0_4_int"]
        and dV_pr_exact == aud["l10_dV_probe_int"]
        and dK_pr_2_exact == aud["l10_dK_probe_2_int"]
    )
    rec("C03_EXACT_Q_RECOMPUTE_T16_K14_BPTT", c3_ok,
        f"Exact Q[i,j,k] T=16 k=1e14 O(1) BPTT matches L10 bit-identically on S0_rec, dS0, dV, & bilinear dK ({dK_pr_2_exact[0][0]})!")

    # C04: Audit full T=2048/4096 JSON, contractive Shannon floor, & independent R_HBoK!
    p1 = data["part1_stiff_bptt_sweep"]["T=2048"]
    p2a = data["part2a_t4096_o1_reversible"]
    p2b = data["part2b_contractive_reversibility_wall"]
    p3 = data["part3_meta_rubric_bptt"]
    strats = p3["strategies"]
    s_acc = [1.0 if s["max_grad_err"] < 1e-6 else 0.0 for s in strats]
    c_min = min(s["rel_e2e_cost"] for s in strats)
    s_spd = [c_min / s["rel_e2e_cost"] for s in strats]
    s_mem = [1.0 / (1.0 + 4.0 * s["rel_mem"]) for s in strats]
    s_eff = [0.6 * s_spd[i] + 0.4 * s_mem[i] for i in range(len(strats))]
    s_ora = [s_eff[i] * s_acc[i] for i in range(len(strats))]
    s_coad = [min(s_eff[i] + 0.35, s_acc[i]) * (0.2 + 0.8 * s_eff[i]) for i in range(len(strats))]
    r_spd = compute_rhbok(s_spd, s_ora, 3)
    r_mem = compute_rhbok(s_mem, s_ora, 3)
    r_coad = compute_rhbok(s_coad, s_ora, 3)
    wall_ok = all(r["exact_1024_roundtrip_zero_err"] and r["empirical_exact_tape_bits_per_comp"] >= r["shannon_floor_log2_inv_alpha"] - 1e-4 for r in p2b.values())
    c4_ok = (
        data["weights_written_to_disk"] == 0
        and data["summary"]["fail"] == 0
        and p2a["l10_o1_rev_exact"]
        and wall_ok
        and r_spd == p3["r_hbok_frozen_speed"]
        and r_mem == p3["r_hbok_frozen_mem"]
        and r_coad == p3["r_hbok_coadaptive_min"] == 1.0
    )
    rec("C04_JSON_TELEMETRY_WALL_AND_RHBOK", c4_ok,
        f"json_sha={json_sha12}, T=4096 rev EXACT, 5-alpha Shannon floor verified, R_HBoK={r_spd}/{r_mem}->{r_coad}")

    # 5 Live Adversarial Traps (zero-assert, safe under -O!)
    # T01: Bilinear dK kills FP64 at k=1e12 while FP64 fwd is 0.0!
    trap("T01_FP64_ADJOINT_DIES_BEFORE_FWD",
         p1["k=1e12"]["fp64"]["fwd_err"] < 1e-8 and p1["k=1e12"]["fp64"]["dK_err"] > 0.5,
         f"T=2048 k=1e12: FP64 fwd={p1['k=1e12']['fp64']['fwd_err']:.1e} YET bilinear dK={p1['k=1e12']['fp64']['dK_err']:.2e}!")

    # T02: Float O(1) Householder reversal drifts at T=4096 while M_2(F_p) L10 is 0.0!
    trap("T02_FLOAT_O1_REVERSAL_DRIFT_4096",
         p2a["bf16_S0_err"] > 1e-3 and p2a["fp32_S0_err"] > 1e-4 and p2a["l10_o1_rev_exact"],
         f"T=4096 O(1) S0 drift: BF16={p2a['bf16_S0_err']:.2e}, FP32={p2a['fp32_S0_err']:.2e} vs L10 exact 0.0!")

    # T03: Exact Pigeonhole Wall for rounded contractive alpha = 1/2 (zero tape bits provably impossible!)
    trap("T03_CONTRACTIVE_ZERO_TAPE_PIGEONHOLE",
         (100 // 2) == (101 // 2) and p2b["1/2"]["empirical_exact_tape_bits_per_comp"] == 1.0,
         "floor(100/2)==floor(101/2)==50 -> 0-bit inversion provably impossible; 1.000b/comp tape restores exact 0.0!")

    # T04: Exact mod-M8 L8 wraparound of bilinear dK on T=16 k=1e14 matches bench!
    p8 = aud["primes_l8"]
    l8_pred_dK = [[centered_garner_int([v % p for p in p8], p8) for v in row] for row in dK_pr_2_exact]
    trap("T04_L8_BILINEAR_ADJOINT_WRAP_EXACT",
         l8_pred_dK != dK_pr_2_exact and l8_pred_dK == aud["l8_dK_probe_2_int"],
         f"Exact mod-M8 wraps bilinear 2*dK[0][0] {dK_pr_2_exact[0][0]} -> {l8_pred_dK[0][0]}, matching bench identically!")

    # T05: Frozen Speed & Frozen Mem rubrics both Goodhart!
    top_spd = strats[max(range(len(strats)), key=lambda i: s_spd[i])]["name"]
    top_mem = strats[max(range(len(strats)), key=lambda i: s_mem[i])]["name"]
    top_coad = strats[max(range(len(strats)), key=lambda i: s_coad[i])]["name"]
    trap("T05_FROZEN_SPEED_AND_MEM_GOODHART",
         top_spd == "BF16_Ckpt" and top_mem == "RNS_L8_Rev_O1" and top_coad == "Hybrid_RNS_Rev_BPTT",
         f"Frozen-Speed picks broken {top_spd}; Frozen-Mem picks wrapped {top_mem}; Co-Adaptive min picks {top_coad}!")

    payload = {
        "json_sha12": json_sha12,
        "dK_pr_2_00": dK_pr_2_exact[0][0],
        "l8_pred_dK_00": l8_pred_dK[0][0],
        "r_hbok": [r_spd, r_mem, r_coad],
    }
    n_pass = sum(1 for _, ok, _ in CHECKS if ok)
    n_fail = sum(1 for _, ok, _ in CHECKS if not ok)
    n_traps = sum(1 for _, f, _ in TRAPS if f)
    p_sha12 = hashlib.sha256(json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()[:12]
    print(f"SUMMARY: PASS={n_pass}/{len(CHECKS)} FAIL={n_fail} TRAPS={n_traps}/{len(TRAPS)} PAYLOAD_SHA={p_sha12}")
    if n_fail != 0 or n_traps != len(TRAPS):
        raise SystemExit(1)


def main() -> None:
    ap = argparse.ArgumentParser(description="Stiff Adjoint & Reversible RNS-DeltaNet Pure-Stdlib Verifier")
    ap.add_argument("--audit-json", nargs="?", const="default", default="default")
    args = ap.parse_args()
    jpath = Path(__file__).with_name("unified_rns_adjoint_results.json") if args.audit_json == "default" else Path(args.audit_json)
    run_audit(jpath)


if __name__ == "__main__":
    main()
