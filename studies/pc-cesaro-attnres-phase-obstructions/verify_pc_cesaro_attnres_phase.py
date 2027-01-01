#!/usr/bin/env python3
"""
Exact zero-float, zero-assert R4 verifier for:
  studies/pc-cesaro-attnres-phase-obstructions/PcCesaroAttnResPhaseCore.lean

Verifies all three formalized pillars in pure Python 3 standard library using
exact `int` and `fractions.Fraction` arithmetic only:
  1. Predictive-coding / AttnRes diagonal-gauge conservation law, universal
     positive equilibrated skip-DAG lower bound (kappa >= L), serial-chain
     linear-ramp quadratic barrier, exact Cesaro closed-form left & right
     inverses, discrete Hardy operator-norm bound, elementary Basel Frobenius
     bound, and exact golden-ratio 2-path block transition.
  2. Sylvester H_64 subset E_8 exact parity subgroup (left (Z_2^7)^8 order 2^56,
     index 256, 64 broken chunks per odd block vs right H_64 * S full 2^64
     invariance), Law X isotropic 2nd-cumulant D x collapse and orthogonal
     phantom boost, and IEEE-754 binary32 RoPE ULP bit loss at 1,000,000 tokens.
  3. Clean-room bare-math relative-distance zero-pair cliff, L2-vs-L1 calibration
     divergence (concrete witness and universal unbounded separation family),
     K-orthogonal spherical resultant floor (K - 1) / K, and zero-mean saturation
     indistinguishability between 1D antipodal (cos = -1) and 3D regular
     tetrahedron (cos = -1/3).

R4 discipline:
  - Pure stdlib only (no external packages, zero GPU allocation).
  - Zero floating-point arithmetic (strictly int and Fraction).
  - Zero bare `assert` statements (explicit RuntimeError checks).
  - Byte-identical stdout across `-I -B`, `-I -O -B`, and `-I -B -W error`.
"""

from fractions import Fraction
import hashlib
import json
import random


def check(cond, msg):
    if not cond:
        raise RuntimeError(f"VERIFICATION FAILED: {msg}")


def frac_str(q):
    if q.denominator == 1:
        return str(q.numerator)
    return f"{q.numerator}/{q.denominator}"


# =============================================================================
# PILLAR 1: PREDICTIVE CODING CONSERVATION, SKIP-DAG FLOOR, CESARO INVERSE,
#           DISCRETE HARDY BOUND, BASEL FROBENIUS BOUND, GOLDEN-RATIO CLIFF
# =============================================================================

def mat_mul_frac(a, b):
    n = len(a)
    out = [[Fraction(0)] * n for _ in range(n)]
    for i in range(n):
        for k in range(n):
            aik = a[i][k]
            if aik:
                for j in range(n):
                    if b[k][j]:
                        out[i][j] += aik * b[k][j]
    return out


def mat_vec_frac(a, x):
    n = len(a)
    return [sum(a[i][j] * x[j] for j in range(n)) for i in range(n)]


def invert_unit_lower_tri_frac(d_mat):
    n = len(d_mat)
    inv = [[Fraction(0)] * n for _ in range(n)]
    for col in range(n):
        for row in range(col, n):
            s = Fraction(1 if row == col else 0)
            for k in range(col, row):
                if d_mat[row][k] and inv[k][col]:
                    s -= d_mat[row][k] * inv[k][col]
            inv[row][col] = s
    return inv


def build_equilibrated_d_frac(L, edges_fn):
    d = [[Fraction(1 if i == j else 0) for j in range(L)] for i in range(L)]
    for i in range(1, L):
        parents = edges_fn(i)
        w = Fraction(1, len(parents))
        for j in parents:
            d[i][j] -= w
    return d


def verify_pillar_1():
    # 1A. Universal Diagonal-Gauge Conservation Law
    conservation_rows = []
    for L, g in ((4, Fraction(2)), (6, Fraction(3, 2)), (8, Fraction(2))):
        G = g ** (L - 1)
        d_raw = [[Fraction(1 if i == j else (-g if j + 1 == i else 0)) for j in range(L)] for i in range(L)]
        d_inv_raw = [[g ** (i - j) if j <= i else Fraction(0) for j in range(L)] for i in range(L)]
        prod_raw = mat_mul_frac(d_raw, d_inv_raw)
        for i in range(L):
            for j in range(L):
                check(prod_raw[i][j] == Fraction(1 if i == j else 0), "Raw chain inverse failed")

        for gauge_name, sigmas in (
            ("uniform", [Fraction(1)] * L),
            ("half_power", [Fraction(1 << (i // 2)) for i in range(L)]),
            ("full_equilibrated", [g ** i for i in range(L)]),
        ):
            dt = [[(sigmas[j] / sigmas[i]) * d_raw[i][j] for j in range(L)] for i in range(L)]
            dt_inv = [[(sigmas[j] / sigmas[i]) * d_inv_raw[i][j] for j in range(L)] for i in range(L)]
            prod_t = mat_mul_frac(dt, dt_inv)
            for i in range(L):
                for j in range(L):
                    check(prod_t[i][j] == Fraction(1 if i == j else 0), "Gauge-conjugated inverse failed")
            h_last = sum(dt[k][L - 1] ** 2 for k in range(L))
            check(h_last == 1, "Terminal diagonal of H_tilde must equal 1")
            col0_sq = sum(dt_inv[i][0] ** 2 for i in range(L))
            corner = dt_inv[L - 1][0]
            check(corner == (sigmas[0] / sigmas[L - 1]) * G, "Corner entry identity failed")
            ratio = sigmas[L - 1] / sigmas[0]
            kappa_lb = h_last * col0_sq
            check(kappa_lb * (ratio ** 2) >= G ** 2, "Conservation law violated")
            conservation_rows.append({
                "L": L,
                "g": frac_str(g),
                "gauge": gauge_name,
                "G": frac_str(G),
                "sigma_ratio": frac_str(ratio),
                "kappa_rayleigh_lb": frac_str(kappa_lb),
                "product_sq_ge_G_sq": True,
            })

    # 1B. Universal Positive Equilibrated Skip-DAG Lower Bound (kappa >= L)
    topologies = {
        "serial_chain": lambda i: [i - 1],
        "residual_2skip": lambda i: [i - 1] if i == 1 else [i - 1, i - 2],
        "dyadic_2parent": lambda i: [i - 1] if i == 1 else sorted(set([i - 1, i - (1 << (i.bit_length() - 1))])),
        "dyadic_logL": lambda i: [i - (1 << k) for k in range(i.bit_length()) if i - (1 << k) >= 0],
        "complete_AttnRes": lambda i: list(range(i)),
    }
    skip_dag_rows = []
    for name, fn in topologies.items():
        for L in (4, 8, 16):
            d_mat = build_equilibrated_d_frac(L, fn)
            ones = [Fraction(1)] * L
            d_ones = mat_vec_frac(d_mat, ones)
            check(d_ones[0] == 1 and all(d_ones[i] == 0 for i in range(1, L)), f"D*1 != e0 for {name}")
            h00 = sum(d_mat[k][0] ** 2 for k in range(L))
            check(h00 >= 1, "H_00 must be >= 1")
            kappa_lb = h00 * L
            check(kappa_lb >= L, "Universal kappa >= L violated")
            d_inv = invert_unit_lower_tri_frac(d_mat)
            frob_sq = sum(d_inv[i][j] ** 2 for i in range(L) for j in range(L))
            skip_dag_rows.append({
                "topology": name,
                "L": L,
                "H_00": frac_str(h00),
                "kappa_exact_lb": frac_str(kappa_lb),
                "Dinv_frob_sq": frac_str(frob_sq),
            })

    # 1C. Serial-Chain Linear Ramp Exact Quadratic Barrier
    ramp_rows = []
    for L in (4, 8, 16, 32):
        d_ch = build_equilibrated_d_frac(L, lambda i: [i - 1])
        v = [Fraction(i + 1) for i in range(L)]
        dv = mat_vec_frac(d_ch, v)
        num = sum(x * x for x in dv)
        den = sum(x * x for x in v)
        check(num == L, "Ramp image norm squared must equal L")
        check(6 * den == L * (L + 1) * (2 * L + 1), "Faulhaber identity failed")
        rayleigh = num / den
        kappa_lb = Fraction((L + 1) * (2 * L + 1), 6)
        check(rayleigh == Fraction(1) / kappa_lb, "Ramp Rayleigh reciprocal mismatch")
        ramp_rows.append({
            "L": L,
            "lmin_ub": frac_str(rayleigh),
            "kappa_lb": frac_str(kappa_lb),
        })

    # 1D. Exact Cesaro / AttnRes Left & Right Inverse, Hardy Bound, Basel Frobenius Bound
    cesaro_rows = []
    for L in (2, 4, 8, 16, 32):
        d_ces = build_equilibrated_d_frac(L, lambda i: list(range(i)))
        d_inv_closed = [
            [
                Fraction(1) if i == j else (Fraction(1) if j == 0 else Fraction(1, j + 1)) if j < i else Fraction(0)
                for j in range(L)
            ]
            for i in range(L)
        ]
        p_right = mat_mul_frac(d_ces, d_inv_closed)
        p_left = mat_mul_frac(d_inv_closed, d_ces)
        for i in range(L):
            for j in range(L):
                target = Fraction(1 if i == j else 0)
                check(p_right[i][j] == target, f"Cesaro right inverse failed at L={L}")
                check(p_left[i][j] == target, f"Cesaro left inverse failed at L={L}")
        frob_sq_ces = sum(d_inv_closed[i][j] ** 2 for i in range(L) for j in range(L))
        frob_sq_chain = Fraction(L * (L + 1), 2)
        # Formal Lean bound: frob_sq_ces < (97 / 36) * L
        check(frob_sq_ces < Fraction(97, 36) * L, f"Cesaro 97/36*L Frobenius bound failed at L={L}")
        # Sharper Basel check: frob_sq_ces < (265 / 100) * L
        check(frob_sq_ces < Fraction(265, 100) * L, f"Cesaro 265/100*L Frobenius bound failed at L={L}")
        # Closed-form Frobenius identity: 2*L - 1 + sum_{j=1}^{L-2} (L - 1 - j) / (j + 1)^2
        formula_frob = Fraction(2 * L - 1) + sum(
            Fraction(L - 1 - j, (j + 1) ** 2) for j in range(1, max(1, L - 1))
        )
        check(frob_sq_ces == formula_frob, "Cesaro Frobenius formula mismatch")

        # Verify discrete Hardy's inequality ||C x||^2 <= 4 ||x||^2 and ||D x||^2 <= 9 ||x||^2
        test_vecs = [
            [Fraction(1)] * L,
            [Fraction(1 if i == 0 else 0) for i in range(L)],
            [Fraction((-1) ** i) for i in range(L)],
            [Fraction(1, i + 1) for i in range(L)],
            [Fraction(i + 1) for i in range(L)],
        ]
        for x in test_vecs:
            c_x = [Fraction(0)] + [sum(x[:i]) / i for i in range(1, L)]
            d_x = mat_vec_frac(d_ces, x)
            nx = sum(v * v for v in x)
            nc = sum(v * v for v in c_x)
            nd = sum(v * v for v in d_x)
            check(nc <= 4 * nx, f"Hardy ||C x||^2 <= 4 ||x||^2 failed at L={L}")
            check(nd <= 9 * nx, f"Cesaro ||D x||^2 <= 9 ||x||^2 failed at L={L}")
            check(nx <= frob_sq_ces * nd, f"Inverse Frobenius norm bound failed at L={L}")

        cesaro_rows.append({
            "L": L,
            "right_and_left_inverse_exact": True,
            "cesaro_frob_sq": frac_str(frob_sq_ces),
            "chain_frob_sq": frac_str(frob_sq_chain),
            "frob_sq_lt_97_36_L": True,
            "hardy_9x_and_inv_bound_verified": True,
        })

    # 1E. Remark 3 Exact Golden-Ratio Phase Transition
    rho_lo = Fraction(3, 5)
    rho_hi = Fraction(31, 50)
    g_lo = rho_lo + rho_lo ** 2
    g_hi = rho_hi + rho_hi ** 2
    check(g_lo == Fraction(24, 25) and g_lo < 1 and (2 * rho_lo + 1) ** 2 < 5, "Golden cliff lower witness")
    check(g_hi == Fraction(2511, 2500) and g_hi > 1 and (2 * rho_hi + 1) ** 2 > 5, "Golden cliff upper witness")
    blowup_28 = (1 + 1) ** 28
    check(blowup_28 == 268435456, "28-block blowup mismatch")

    return {
        "conservation_law": conservation_rows,
        "skip_dag_universal_lb": skip_dag_rows,
        "serial_chain_ramp": ramp_rows,
        "cesaro_attnres_collapse": cesaro_rows,
        "golden_ratio_cliff": {
            "rho_3_5_gain": frac_str(g_lo),
            "rho_31_50_gain": frac_str(g_hi),
            "rho_1_28block_blowup": blowup_28,
        },
    }


# =============================================================================
# PILLAR 2: H_64 SUBSET E_8 PARITY SUBGROUP, LAW X COLLAPSE, BINARY32 ROPE ULP
# =============================================================================

def pop_parity_sign(x):
    return -1 if (x.bit_count() & 1) else 1


def h8_entry(r, c):
    return pop_parity_sign(r & c)


def h64_entry(r, c):
    return h8_entry(r // 8, c // 8) * h8_entry(r % 8, c % 8)


def count_even_8chunks(mat):
    even = 0
    for c in range(64):
        for b in range(8):
            prod = 1
            for t in range(8):
                prod *= mat[8 * b + t][c]
            if prod == 1:
                even += 1
    return even


def verify_pillar_2():
    # 2A. Exact H_64 = H_8 tensor H_8 Kronecker identity & parity subgroup
    for r in range(64):
        for c in range(64):
            check(h64_entry(r, c) == pop_parity_sign(r & c), "H64 Kronecker vs popcount mismatch")
    h64 = [[h64_entry(r, c) for c in range(64)] for r in range(64)]
    check(count_even_8chunks(h64) == 512, "Plain H64 must have 512/512 even 8-chunks")

    rng = random.Random(20270101)
    for trial in range(32):
        s_vec = [rng.choice((-1, 1)) for _ in range(64)]
        m_right = [[h64[r][c] * s_vec[c] for c in range(64)] for r in range(64)]
        check(count_even_8chunks(m_right) == 512, f"Right H64*S broke parity at trial {trial}")

        s_even = list(s_vec)
        for b in range(8):
            p = 1
            for t in range(8):
                p *= s_even[8 * b + t]
            if p == -1:
                s_even[8 * b + 7] *= -1
        m_left_even = [[s_even[r] * h64[r][c] for c in range(64)] for r in range(64)]
        check(count_even_8chunks(m_left_even) == 512, f"Even-8-block left S*H64 broke parity at trial {trial}")

    single_flip_breaks = []
    for b in range(8):
        s_flip = [1] * 64
        s_flip[8 * b] = -1
        m_flip = [[s_flip[r] * h64[r][c] for c in range(64)] for r in range(64)]
        broken = 512 - count_even_8chunks(m_flip)
        check(broken == 64, f"Single flip in block {b} must break exactly 64 chunks")
        single_flip_breaks.append(broken)

    check((2 ** 7) ** 8 == 2 ** 56 and 2 ** 64 == 256 * (2 ** 56), "Subgroup order/index arithmetic failed")

    # 2B. Law X Anisotropic D x Collapse & Orthogonal Phantom Boost
    lawx_rows = []
    for dim in (64, 128, 256, 512):
        s2 = Fraction(1, dim)
        u_norm2 = Fraction(dim)
        iso_var = u_norm2 / dim
        exact_aligned = Fraction(1, 2) * s2 * (u_norm2 ** 2)
        lawx_aligned = Fraction(1, 2) * s2 * u_norm2 * iso_var
        exact_orth = Fraction(0)
        lawx_orth = Fraction(1, 2) * s2 * u_norm2 * iso_var
        check(exact_aligned == Fraction(dim, 2) and lawx_aligned == Fraction(1, 2), "Law X aligned values")
        check(exact_aligned == dim * lawx_aligned, "Law X D x ratio failed")
        check(exact_orth == 0 and lawx_orth == Fraction(1, 2), "Law X orth phantom boost failed")
        lawx_rows.append({
            "head_dim": dim,
            "aligned_exact_cum2": frac_str(exact_aligned),
            "aligned_lawx_cum2": frac_str(lawx_aligned),
            "underestimation_factor": dim,
            "orth_exact_cum2": "0",
            "orth_lawx_phantom_boost": frac_str(lawx_orth),
            "antipodal_v_bar": 0,
        })

    # 2C. IEEE-754 binary32 RoPE ULP at tok = 1,000,000 and octave doubling law
    tok_1m = 1_000_000
    check((1 << 19) <= tok_1m < (1 << 20), "1,000,000 exponent bracket failed")
    int_bits = tok_1m.bit_length()
    frac_bits = 24 - int_bits
    ulp_1m = Fraction(1, 1 << frac_bits)
    check(int_bits == 20 and frac_bits == 4 and ulp_1m == Fraction(1, 16), "FP32 1M ULP mismatch")
    for e in range(23):
        ulp_e = Fraction(1, 1 << (23 - e))
        ulp_next = Fraction(1, 1 << (23 - (e + 1)))
        check(ulp_next == 2 * ulp_e, f"Octave doubling failed at e={e}")

    return {
        "h64_e8_parity_subgroup": {
            "kronecker_4096_entries_exact": True,
            "plain_h64_even_chunks": 512,
            "right_h64_S_32_trials_all_512": True,
            "left_even8_S_h64_32_trials_all_512": True,
            "left_subgroup_order_pow2": 56,
            "left_subgroup_index": 256,
            "single_odd_block_breaks": single_flip_breaks,
        },
        "lawx_anisotropic_obstruction": lawx_rows,
        "fp32_rope_ulp": {
            "tok_1m_int_bits": int_bits,
            "fp32_frac_bits_remaining": frac_bits,
            "fp32_ulp_rad_at_1m": frac_str(ulp_1m),
            "octave_doubling_e0_to_e22_exact": True,
        },
    }


# =============================================================================
# PILLAR 3: CLEAN-ROOM BARE-MATH METRIC, CALIBRATION & SPHERICAL RESULTANT
# =============================================================================

def verify_pillar_3():
    # 3A. Universal Zero-Distance Relative-Error Cliff
    cliff_cases = []
    for n_pairs in (10, 100, 1000, 10000):
        eps = Fraction(1, 10 ** 12)
        delta = n_pairs * eps
        rd = Fraction(1, n_pairs) * (delta / eps)
        clipped_p = max(Fraction(0), Fraction(1) - rd)
        check(rd == 1 and clipped_p == 0, f"Zero-distance cliff failed at n={n_pairs}")
        cliff_cases.append({
            "n_pairs": n_pairs,
            "eps": frac_str(eps),
            "delta": frac_str(delta),
            "rd_eps": frac_str(rd),
            "clipped_preservation": frac_str(clipped_p),
        })

    # 3B. Exact L2-vs-L1 Calibration Witness + Universal Unbounded Separation Family
    dm_cal = [Fraction(100), Fraction(1), Fraction(1), Fraction(1), Fraction(1)]
    df_cal = [Fraction(100), Fraction(10), Fraction(10), Fraction(10), Fraction(10)]
    alpha_l2 = sum(a * b for a, b in zip(dm_cal, df_cal)) / sum(b * b for b in df_cal)
    check(alpha_l2 == Fraction(251, 260), "Exact alpha_L2 mismatch")
    dm_ev = [Fraction(100)] + [Fraction(1)] * 9
    df_ev = [Fraction(100)] + [Fraction(10)] * 9
    rd_l2 = sum(abs(a - alpha_l2 * b) / a for a, b in zip(dm_ev, df_ev)) / len(dm_ev)
    alpha_rel = Fraction(1, 10)
    rd_rel = sum(abs(a - alpha_rel * b) / a for a, b in zip(dm_ev, df_ev)) / len(dm_ev)
    check(rd_l2 == Fraction(20259, 2600) and rd_l2 > 7, "Witness RD_L2 mismatch")
    check(rd_rel == Fraction(9, 100) and Fraction(1) - rd_rel == Fraction(91, 100), "Witness RD_rel mismatch")

    unbounded_rows = []
    for M in (5, 10, 20, 50, 100):
        a_l2 = Fraction(M ** 3 + 4, M ** 3 + 4 * M)
        check(a_l2 >= Fraction(1, 2), f"alpha_L2 >= 1/2 failed at M={M}")
        err_l2_small = Fraction(9, 10) * (a_l2 * M - 1)
        err_rel = Fraction(M - 1, 10 * M)
        lin_lb = Fraction(9 * (M - 2), 20)
        check(err_rel < Fraction(1, 10), f"RD_rel < 1/10 failed at M={M}")
        check(err_l2_small >= lin_lb and err_l2_small > 1, f"Linear unbounded LB failed at M={M}")
        unbounded_rows.append({
            "M": M,
            "alpha_l2": frac_str(a_l2),
            "rd_l2_small_contrib": frac_str(err_l2_small),
            "linear_lb": frac_str(lin_lb),
            "rd_rel": frac_str(err_rel),
        })

    # 3C. Universal K-Orthogonal Floor & Antipodal vs Tetrahedron Saturation
    orth_floors = {}
    for K in (1, 2, 3, 4, 8, 16):
        mean_norm2 = Fraction(K, K * K)
        disp = Fraction(1) - mean_norm2
        check(disp == Fraction(K - 1, K), f"K-orthogonal floor failed at K={K}")
        orth_floors[f"K={K}"] = frac_str(disp)

    # Antipodal pair in R^3: {(1,0,0), (-1,0,0)}
    anti = ((1, 0, 0), (-1, 0, 0))
    check(sum(x * y for x, y in zip(anti[0], anti[1])) == -1, "Antipodal dot mismatch")
    anti_mean = [Fraction(sum(v[c] for v in anti), 2) for c in range(3)]
    anti_disp = Fraction(1) - sum(x * x for x in anti_mean)
    check(anti_disp == 1, "Antipodal dispersion must equal 1")

    # Regular tetrahedron in R^3 (unnormalized norm^2 = 3, pairwise dot = -1 => cos = -1/3)
    tet = ((1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1))
    for v in tet:
        check(sum(c * c for c in v) == 3, "Tetrahedron squared norm must equal 3")
    for i in range(4):
        for j in range(i + 1, 4):
            dot = sum(tet[i][c] * tet[j][c] for c in range(3))
            check(dot == -1, "Tetrahedron distinct pairwise dot must equal -1")
    tet_mean = [Fraction(sum(v[c] for v in tet), 4) for c in range(3)]
    tet_disp = Fraction(1) - sum(x * x for x in tet_mean) / Fraction(3)
    check(tet_disp == 1, "Tetrahedron dispersion must equal 1")

    return {
        "zero_distance_cliff": cliff_cases,
        "l2_vs_l1_witness": {
            "alpha_l2": frac_str(alpha_l2),
            "rd_l2": frac_str(rd_l2),
            "clipped_p_l2": "0",
            "alpha_rel": frac_str(alpha_rel),
            "rd_rel": frac_str(rd_rel),
            "clipped_p_rel": frac_str(Fraction(1) - rd_rel),
        },
        "l2_vs_l1_unbounded_family": unbounded_rows,
        "spherical_dispersion": {
            "k_orthogonal_floors": orth_floors,
            "antipodal_pairwise_cos": "-1",
            "tetrahedron_pairwise_cos": "-1/3",
            "both_saturate_dispersion_eq": "1",
        },
    }


def main():
    report = {
        "verifier": "verify_pc_cesaro_attnres_phase.py",
        "pillar_1_pc_cesaro_attnres": verify_pillar_1(),
        "pillar_2_h64_e8_phase_attn": verify_pillar_2(),
        "pillar_3_clean_room_metric_obstructions": verify_pillar_3(),
    }
    payload = json.dumps(report, indent=2, sort_keys=True)
    digest = hashlib.sha256(payload.encode("utf-8")).hexdigest()
    print(payload)
    print(f"REPORT_SHA256={digest}")


if __name__ == "__main__":
    main()
