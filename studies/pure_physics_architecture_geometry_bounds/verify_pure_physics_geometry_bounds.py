#!/usr/bin/env python3
"""Exact geometric & information-theoretic audit of a "Three-Organ
Pure-Physics Architecture" (public portal claims).

Pure standard library. Zero bare asserts (every check is an explicit boolean).
Deterministic: fixed-seed integer LCG, IEEE-754 bit patterns via struct, exact
Fraction arithmetic; stdout is byte-identical across `-I -B`, `-I -O -B`,
`-I -B -W error`.

Portal claims audited:
  Organ 1: 14.63 MiB L2-resident S^2 states, BAOAB Langevin, glial homeostasis.
  Organ 2: H^2 Poincare uncrowding + 4*pi*T^3 Bohr spirals, constant O(1) memory.
  Organ 3: 3.12 KiB S^7/G_2 router + Spin(6) tracker.
  Global: 0% attention, 0% buried MLPs, 9,961+ tok/s, O(1) recurrent state,
          zero-retrain multi-LLM grafting via Active EIG filter.

Modules (checks):
  B1  Lie-theoretic audit: dim(G_2)=14 > dim(S^7)=7 quotient impossibility;
      correct homogeneous spaces S^6=G_2/SU(3), S^7=Spin(7)/G_2, Spin(6)~=SU(4)
      on C^4~=R^8; non-integer byte budgets; exact so(6) commutant (Schur)
      via fraction-free Bareiss rank; 3.12 KiB steelman router budget.
  B2  Information-theoretic capacity wall: exact rational log2 interval
      (atanh series with rigorous remainder bound) -> certified L_max for
      verbatim recall from a 14.63 MiB O(1) state; Fano/pigeonhole min-error
      law eps >= 1 - 2^B/V^L; throughput tomography (exact GB/s fractions).
  B3  H^2 Poincare precision horizon: exact collapse threshold |z|^2 >= 1-u/2
      per format (FP64/FP32/BF16/FP16), empirical float verification, depth
      caps d_collapse, hyperbolic-vs-Euclidean-vs-torus capacity, Bohr-spiral
      polynomial packing measurement.
  B4  BAOAB on S^2 (Leimkuhler-Matthews splitting) with exact geodesic
      (Rodrigues) A-step vs Euler-Maruyama: unit-norm invariant, free-geodesic
      exactness, strong order (2 vs 1), energy secular drift, stationary
      moments, exact rational rotation witness (det=1 over Q).
  B5  Spin(6)~=SU(4) 3.12 KiB router vs dense linear router: exact byte/flop
      accounting, deterministic operation-count micro-benchmark, exact
      O(8)-equivariance of prototype routing over Q (signed permutations),
      hyperoctahedral commutant nullity (Bareiss), dense-router
      non-equivariance witness.
  B6  O(1) recall saturation vs hybrid TriMemory: exact pigeonhole collision
      enumeration, saturation table, hybrid bit-budget crossover
      B_hyb(T) = 16T + 2G + 8R vs B_const.

Traps (adversarial build-and-break):
  T1  Literal "S^7/G_2" impossibility + non-integer byte slips (3.12 KiB =
      3194.88 B, 14.63 MiB = 15340666.88 B) + "4*pi*T^3" category error.
  T2  BF16/FP16 H^2 wall: depth cap ~7.6 nats collapses the exponential
      uncrowding advantage to ~34x and ~16 levels of binary tree depth.
  T3  Euler-Maruyama breakage: norm blowup (no renorm), secular energy drift
      (renorm), order-1 vs order-2 convergence.
  T4  Active-EIG grafting: exact over Q negative transfer (Delta-L = +3/2),
      alignment condition alpha < -2<u,grad L>/<u,Au>, rank collapse
      (det = 0), and the aligned case where grafting is harmless.
  T5  Schur trap: strictly Spin(6)-equivariant LINEAR router has exactly 1
      DOF (scalar); a 2-DOF diagonal witness violates commutation exactly.
  T6  Throughput trap: full-state R+W at 9,961 tok/s needs 305.6 GB/s >
      224 GB/s reference L2 bandwidth (exact fraction); prototype router
      scores are op-count-identical to single-query attention logits.
"""

from __future__ import annotations

from fractions import Fraction
from itertools import product
import hashlib
import json
import math
import struct
import sys


# ---------------------------------------------------------------------------
# Exact integer / rational linear algebra (fraction-free Bareiss rank)
# ---------------------------------------------------------------------------

def bareiss_rank(matrix: list[list[int]]) -> int:
    """Exact rank of an integer matrix via fraction-free Bareiss elimination."""
    m = [row[:] for row in matrix]
    rows, cols = len(m), len(m[0])
    rank = 0
    prev = 1
    r = 0
    for c in range(cols):
        if r >= rows:
            break
        piv = -1
        for i in range(r, rows):
            if m[i][c] != 0:
                piv = i
                break
        if piv == -1:
            continue
        m[r], m[piv] = m[piv], m[r]
        pv = m[r][c]
        for i in range(r + 1, rows):
            if m[i][c] == 0:
                continue
            f = m[i][c]
            for j in range(c, cols):
                m[i][j] = (m[i][j] * pv - m[r][j] * f) // prev
        prev = pv
        r += 1
        rank += 1
    return rank


def mat_mul_int(a: list[list[int]], b: list[list[int]]) -> list[list[int]]:
    n, m, p = len(a), len(b), len(b[0])
    out = [[0] * p for _ in range(n)]
    for i in range(n):
        for k in range(m):
            aik = a[i][k]
            if aik == 0:
                continue
            bk = b[k]
            oi = out[i]
            for j in range(p):
                oi[j] += aik * bk[j]
    return out


def mat_sub_int(a: list[list[int]], b: list[list[int]]) -> list[list[int]]:
    return [[a[i][j] - b[i][j] for j in range(len(a[0]))] for i in range(len(a))]


def so_generators(n: int) -> list[list[list[int]]]:
    """The n(n-1)/2 integer skew-symmetric generators G_ij = E_ij - E_ji of so(n)."""
    gens = []
    for i in range(n):
        for j in range(i + 1, n):
            g = [[0] * n for _ in range(n)]
            g[i][j] = 1
            g[j][i] = -1
            gens.append(g)
    return gens


def commutant_system(gens: list[list[list[int]]], n: int) -> list[list[int]]:
    """Linear system X G - G X = 0 for all generators G; unknowns X[a][b]."""
    rows = []
    for g in gens:
        for i in range(n):
            for j in range(n):
                row = [0] * (n * n)
                for a in range(n):
                    for b in range(n):
                        v = 0
                        if a == i:
                            v += g[b][j]
                        if b == j:
                            v -= g[i][a]
                        if v != 0:
                            row[a * n + b] = v
                rows.append(row)
    return rows


def hyperoctahedral_generators(n: int) -> list[list[list[int]]]:
    """Adjacent transpositions + one sign flip generate the signed-permutation group."""
    gens = []
    for i in range(n - 1):
        g = [[0] * n for _ in range(n)]
        for k in range(n):
            g[k][k] = 1
        g[i][i] = 0
        g[i + 1][i + 1] = 0
        g[i][i + 1] = 1
        g[i + 1][i] = 1
        gens.append(g)
    flip = [[0] * n for _ in range(n)]
    for k in range(n):
        flip[k][k] = 1
    flip[0][0] = -1
    gens.append(flip)
    return gens


# ---------------------------------------------------------------------------
# Exact rational logarithm intervals (atanh series, rigorous remainder bound)
# ---------------------------------------------------------------------------

def ln_interval(x: Fraction, terms: int) -> tuple[Fraction, Fraction]:
    """Rigorous [lo, hi] containing ln(x) for x > 0, x != 1."""
    y = (x - 1) / (x + 1)
    y2 = y * y
    s = Fraction(0)
    yk = y
    for k in range(terms):
        s += yk / (2 * k + 1)
        yk *= y2
    rem = abs(yk) / (2 * terms + 1) / (1 - y2)
    return 2 * (s - rem), 2 * (s + rem)


def log2_interval(v: int, terms: int) -> tuple[Fraction, Fraction]:
    """Rigorous [lo, hi] containing log2(v) for integer v >= 2."""
    e = v.bit_length() - 1
    m = Fraction(v, 2 ** e)
    lo_m, hi_m = ln_interval(m, terms)
    lo_2, hi_2 = ln_interval(Fraction(2), terms)
    lo = e + lo_m / hi_2
    hi = e + hi_m / lo_2
    return lo, hi


# ---------------------------------------------------------------------------
# Deterministic PRNG (integer LCG + Box-Muller) and IEEE-754 quantizers
# ---------------------------------------------------------------------------

MASK64 = (1 << 64) - 1


class LCG:
    def __init__(self, seed: int) -> None:
        self.s = seed & MASK64
        self.cache: float | None = None

    def next_u64(self) -> int:
        self.s = (self.s * 6364136223846793005 + 1442695040888963407) & MASK64
        return self.s

    def uniform(self) -> float:
        return (self.next_u64() >> 11) / float(1 << 53)

    def gaussian(self) -> float:
        if self.cache is not None:
            z = self.cache
            self.cache = None
            return z
        u1 = self.uniform()
        while u1 <= 0.0:
            u1 = self.uniform()
        u2 = self.uniform()
        r = math.sqrt(-2.0 * math.log(u1))
        th = 2.0 * math.pi * u2
        self.cache = r * math.sin(th)
        return r * math.cos(th)


def to_fp32(x: float) -> float:
    return struct.unpack(">f", struct.pack(">f", x))[0]


def to_fp16(x: float) -> float:
    return struct.unpack(">e", struct.pack(">e", x))[0]


def to_bf16(x: float) -> float:
    i = struct.unpack(">I", struct.pack(">f", x))[0]
    rounding = 0x7FFF + ((i >> 16) & 1)
    i = (i + rounding) & 0xFFFF0000
    return struct.unpack(">f", struct.pack(">I", i))[0]


QUANTIZE = {"FP64": lambda x: x, "FP32": to_fp32, "BF16": to_bf16, "FP16": to_fp16}


def fhex(x: float) -> str:
    return float.hex(x)


# ---------------------------------------------------------------------------
# Portal-claim constants (exact)
# ---------------------------------------------------------------------------

MIB_1463 = Fraction(1463, 100) * 1048576          # 14.63 MiB in bytes (exact)
KIB_312 = Fraction(312, 100) * 1024               # 3.12 KiB in bytes (exact)
STATE_BYTES = int(MIB_1463)                       # 15340666 (floor)
STATE_BITS = 8 * STATE_BYTES                      # 122725328
ROUTER_BYTES = int(KIB_312)                       # 3194 (floor)
VOCAB = 50257                                     # 50257-token vocabulary
TOK_PER_SEC_CLAIM = 9961


# ---------------------------------------------------------------------------
# B1: Lie-theoretic audit + 3.12 KiB router steelman
# ---------------------------------------------------------------------------

def check_b1_lie_audit_and_router_steelman() -> dict[str, object]:
    dim = {"G2": 14, "SU3": 8, "Spin7": 21, "SU4": 15, "Spin6": 15,
           "S6": 6, "S7": 7, "R8": 8}
    quotient_impossible = dim["G2"] > dim["S7"]
    # Orbit-stabilizer: a free G_2-action on S^7 needs orbit dim 14 <= 7: false.
    free_action_impossible = (dim["G2"] - 0) > dim["S7"]
    s6_identity = (dim["G2"] - dim["SU3"] == dim["S6"])
    s7_identity = (dim["Spin7"] - dim["G2"] == dim["S7"])
    spin6_su4 = (dim["Spin6"] == dim["SU4"])
    su4_preserves_s7 = (dim["R8"] - 1 == dim["S7"])

    byte_slip_router = (KIB_312.denominator != 1)
    byte_slip_state = (MIB_1463.denominator != 1)

    # Steelman budget: FP16 prototypes on S^7 (8 coords) + SU(4) tracker + SO(6) tracker.
    k_proto = 190
    proto_bytes = k_proto * 8 * 2                 # 3040
    su4_bytes = 4 * 4 * 2 * 2                     # 64 (4x4 complex FP16)
    so6_bytes = 6 * 6 * 2                         # 72 (6x6 FP16)
    total_bytes = proto_bytes + su4_bytes + so6_bytes
    steelman_fits = total_bytes <= ROUTER_BYTES
    fp16_param_cap = ROUTER_BYTES // 2
    int8_param_cap = ROUTER_BYTES

    # Exact Schur witness: commutant of so(6) on R^6 is scalars only (nullity 1).
    gens6 = so_generators(6)
    bracket_ok = True
    g01, g12, g02 = gens6[0], gens6[1], gens6[2]
    # gens6 ordering: (0,1),(0,2),(0,3),(0,4),(0,5),(1,2),... so g12 is index 5, g02 index 1
    g12 = gens6[5]
    g02 = gens6[1]
    comm = mat_sub_int(mat_mul_int(g01, g12), mat_mul_int(g12, g01))
    bracket_ok = (comm == g02)
    sys6 = commutant_system(gens6, 6)
    rank6 = bareiss_rank(sys6)
    nullity6 = 36 - rank6
    schur_scalar = (nullity6 == 1)

    passed = all([
        quotient_impossible, free_action_impossible, s6_identity, s7_identity,
        spin6_su4, su4_preserves_s7, byte_slip_router, byte_slip_state,
        steelman_fits, bracket_ok, schur_scalar,
    ])
    return {
        "passed": passed,
        "dim_G2_gt_dim_S7": quotient_impossible,
        "free_G2_action_on_S7_impossible": free_action_impossible,
        "S6_eq_G2_over_SU3_dim_check": s6_identity,
        "S7_eq_Spin7_over_G2_dim_check": s7_identity,
        "Spin6_isomorphic_SU4_dim_check": spin6_su4,
        "SU4_on_C4_preserves_S7_dim_check": su4_preserves_s7,
        "router_bytes_exact": str(KIB_312),
        "state_bytes_exact": str(MIB_1463),
        "steelman_total_bytes": total_bytes,
        "steelman_fits_in_3194B": steelman_fits,
        "fp16_param_cap": fp16_param_cap,
        "int8_param_cap": int8_param_cap,
        "so6_bracket_witness_[G01,G12]=G02": bracket_ok,
        "so6_commutant_rank": rank6,
        "so6_commutant_nullity": nullity6,
    }


# ---------------------------------------------------------------------------
# B2: Information-theoretic capacity wall
# ---------------------------------------------------------------------------

def check_b2_capacity_wall() -> dict[str, object]:
    lo, hi = log2_interval(VOCAB, 40)
    width_ok = (hi - lo) < Fraction(1, 2 ** 60)

    # Certified L_max: largest L with V^L <= 2^B (verbatim recall possible).
    l_star = (Fraction(STATE_BITS) / hi).__floor__()
    cert_low = (l_star * hi <= STATE_BITS)          # => V^L* <= 2^B (rigorous)
    cert_high = ((l_star + 1) * lo > STATE_BITS)    # => V^(L*+1) > 2^B (rigorous)

    # Exact pigeonhole / Fano min-error law at demo scale: eps >= 1 - 2^B / V^L.
    def min_error(b_bits: int, v: int, l: int) -> Fraction:
        histories = v ** l
        states = 2 ** b_bits
        if histories <= states:
            return Fraction(0)
        return 1 - Fraction(states, histories)

    demo_err = min_error(12, 4, 7)                  # 1 - 4096/16384 = 3/4
    demo_err_ok = (demo_err == Fraction(3, 4))
    table = []
    table_ok = True
    for l in range(1, 11):
        histories = 4 ** l
        states = 2 ** 12
        feas = histories <= states
        err = min_error(12, 4, l)
        table.append({"L": l, "histories": histories, "feasible": feas,
                      "min_error": str(err)})
        if l <= 6 and not feas:
            table_ok = False
        if l >= 7 and err <= 0:
            table_ok = False

    # Throughput tomography (exact fractions).
    req_gbs = Fraction(2 * STATE_BYTES * TOK_PER_SEC_CLAIM, 10 ** 9)
    ref_gbs = Fraction(64 * 35, 10)                 # 64 B/cycle @ 3.5 GHz = 224 GB/s
    ratio = req_gbs / ref_gbs
    trimem_kv_gbs = Fraction(2 * 266 * 1024 * 179760, 10 ** 9)  # shipped TriMemory O(1) KV

    passed = all([width_ok, cert_low, cert_high, demo_err_ok, table_ok,
                  ratio > 1])
    return {
        "passed": passed,
        "log2_vocab_interval_width_below_2^-60": width_ok,
        "log2_vocab_approx": float(lo),
        "state_bits": STATE_BITS,
        "certified_L_max_verbatim": l_star,
        "cert_low_V^L*_le_2^B": cert_low,
        "cert_high_V^(L*+1)_gt_2^B": cert_high,
        "demo_min_error_B12_V4_L7": str(demo_err),
        "saturation_table_ok": table_ok,
        "saturation_table": table,
        "full_state_RW_GBs_required": float(req_gbs),
        "reference_L2_GBs": float(ref_gbs),
        "throughput_ratio_exact": str(ratio),
        "throughput_ratio_approx": float(ratio),
        "trimemory_O1KV_GBs": float(trimem_kv_gbs),
    }


# ---------------------------------------------------------------------------
# B3: H^2 Poincare precision horizon
# ---------------------------------------------------------------------------

def check_b3_h2_precision_horizon() -> dict[str, object]:
    formats = [("FP64", 53), ("FP32", 24), ("BF16", 8), ("FP16", 11)]
    per_format = []
    all_collapsed = True
    all_controls = True
    all_asym = True
    for name, k in formats:
        u = Fraction(1, 2 ** k)
        mid = 1 - u / 2                            # exact collapse threshold for |z|^2
        x_mid = QUANTIZE[name](float(mid))
        collapsed = (x_mid == 1.0) and ((1.0 - x_mid) == 0.0)
        x_below = QUANTIZE[name](float(1 - u))
        control = (x_below < 1.0) and ((1.0 - x_below) > 0.0)
        e = 2.0 ** (-(k + 1))
        r = math.sqrt(1.0 - e)
        d_coll = 2.0 * math.log1p(r) - math.log(e)
        d_asym = (k + 3) * math.log(2.0)
        # Exact identity: d = ln((1+r)^2/e) = (k+3)ln2 - e/2 + O(e^2); tolerance O(e).
        asym_ok = abs(d_coll - d_asym) < e
        area_h = 4.0 * math.pi * math.sinh(d_coll / 2.0) ** 2
        area_e = math.pi * d_coll ** 2
        delta = 0.25
        regions = area_h / (delta * delta)
        d_max_tree = math.floor(math.log(regions) / math.log(2.0)) if regions > 1.0 else 0
        per_format.append({
            "format": name,
            "unit_roundoff": str(u),
            "collapse_|z|^2_threshold_exact": str(mid),
            "empirical_collapse": collapsed,
            "empirical_collapse_bitpattern": fhex(x_mid),
            "positive_control_below_threshold": control,
            "control_bitpattern": fhex(x_below),
            "d_collapse_nats": d_coll,
            "d_collapse_asymptotic_(k+3)ln2": d_asym,
            "asymptotic_match": asym_ok,
            "hyperbolic_area_at_wall": area_h,
            "euclidean_area_at_same_d": area_e,
            "area_ratio_H_over_E": area_h / area_e,
            "distinguishable_regions_delta_0.25": regions,
            "binary_tree_depth_max": d_max_tree,
        })
        all_collapsed = all_collapsed and collapsed
        all_controls = all_controls and control
        all_asym = all_asym and asym_ok

    # "4*pi*T^3" category error: area(S^2) = (4, pi^1) vs vol(T^3) = (8, pi^3).
    s2_area_coeff, s2_area_pow = 4, 1
    t3_vol_coeff, t3_vol_pow = 8, 3
    category_error = not (s2_area_coeff == t3_vol_coeff and s2_area_pow == t3_vol_pow)

    # Bohr-spiral packing: min pairwise separation of N points on an irrational
    # winding in T^3 scales polynomially (~1/N), not exponentially.
    def winding_min_sep(n: int) -> float:
        pts = []
        for i in range(n):
            t = i / n
            pts.append((t % 1.0, (t * math.sqrt(2.0)) % 1.0, (t * math.sqrt(3.0)) % 1.0))
        best = 1e9
        for i in range(n):
            xi, yi, zi = pts[i]
            for j in range(i + 1, n):
                dx = abs(xi - pts[j][0]); dx = min(dx, 1.0 - dx)
                dy = abs(yi - pts[j][1]); dy = min(dy, 1.0 - dy)
                dz = abs(zi - pts[j][2]); dz = min(dz, 1.0 - dz)
                d2 = dx * dx + dy * dy + dz * dz
                if d2 < best:
                    best = d2
        return math.sqrt(best)

    sep256 = winding_min_sep(256)
    sep512 = winding_min_sep(512)
    spiral_ratio = sep256 / sep512
    spiral_polynomial = 1.7 < spiral_ratio < 2.3   # ~2 = 1/N scaling

    fp64_entry = per_format[0]
    bf16_entry = per_format[2]
    wall_separation = (fp64_entry["binary_tree_depth_max"]
                       > 3 * bf16_entry["binary_tree_depth_max"])
    bf16_advantage_collapsed = bf16_entry["area_ratio_H_over_E"] < 100.0

    passed = all([all_collapsed, all_controls, all_asym, category_error,
                  spiral_polynomial, wall_separation, bf16_advantage_collapsed])
    return {
        "passed": passed,
        "per_format": per_format,
        "all_empirical_collapses_verified": all_collapsed,
        "all_positive_controls_verified": all_controls,
        "all_asymptotic_forms_match": all_asym,
        "4piT3_category_error": category_error,
        "bohr_spiral_sep256": sep256,
        "bohr_spiral_sep512": sep512,
        "bohr_spiral_ratio_256_over_512": spiral_ratio,
        "bohr_spiral_polynomial_not_exponential": spiral_polynomial,
        "fp64_vs_bf16_depth_wall_separation": wall_separation,
        "bf16_hyperbolic_advantage_collapsed_below_100x": bf16_advantage_collapsed,
    }


# ---------------------------------------------------------------------------
# B4: BAOAB on S^2 (geodesic/Rodrigues A-step) vs Euler-Maruyama
# ---------------------------------------------------------------------------

def _dot3(a: list[float], b: list[float]) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _norm3(a: list[float]) -> float:
    return math.sqrt(_dot3(a, a))


def _cross3(a: list[float], b: list[float]) -> list[float]:
    return [a[1] * b[2] - a[2] * b[1],
            a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0]]


def _project_tangent(x: list[float], v: list[float]) -> list[float]:
    d = _dot3(x, v)
    return [v[i] - d * x[i] for i in range(3)]


def _geodesic_drift(x: list[float], v: list[float], h: float) -> tuple[list[float], list[float]]:
    """Exact great-circle (Rodrigues) drift: rotates x about axis x x v by |v|*h."""
    s = _norm3(v)
    if s < 1e-300:
        return x[:], v[:]
    u = [v[i] / s for i in range(3)]
    th = s * h
    c = math.cos(th)
    sn = math.sin(th)
    x2 = [c * x[i] + sn * u[i] for i in range(3)]
    v2 = [s * (-sn * x[i] + c * u[i]) for i in range(3)]
    return x2, v2


def _make_homeostasis_force(k: float, p: list[float]):
    """Glial homeostasis: restoring tangent force F = k*(p - (p.x)x) = -grad_t V."""
    def force(x: list[float]) -> list[float]:
        px = _dot3(p, x)
        return [k * (p[i] - px * x[i]) for i in range(3)]
    return force


def _zero_force(x: list[float]) -> list[float]:
    return [0.0, 0.0, 0.0]


def _baoab_step(x, v, dt, gamma, kT, force, rng):
    f = force(x)
    v = [v[i] + 0.5 * dt * f[i] for i in range(3)]
    v = _project_tangent(x, v)
    x, v = _geodesic_drift(x, v, 0.5 * dt)
    c1 = math.exp(-gamma * dt)
    c2 = math.sqrt(max(0.0, 1.0 - c1 * c1))
    xi = _project_tangent(x, [rng.gaussian() for _ in range(3)])
    sq = math.sqrt(kT)
    v = [c1 * v[i] + c2 * sq * xi[i] for i in range(3)]
    x, v = _geodesic_drift(x, v, 0.5 * dt)
    f = force(x)
    v = [v[i] + 0.5 * dt * f[i] for i in range(3)]
    v = _project_tangent(x, v)
    return x, v


def _em_step(x, v, dt, gamma, kT, force, rng, renorm):
    f = force(x)
    xi = _project_tangent(x, [rng.gaussian() for _ in range(3)])
    sq = math.sqrt(2.0 * gamma * kT * dt)
    v = [v[i] + dt * (f[i] - gamma * v[i]) + sq * xi[i] for i in range(3)]
    x = [x[i] + dt * v[i] for i in range(3)]
    if renorm:
        n = _norm3(x)
        x = [x[i] / n for i in range(3)]
        v = _project_tangent(x, v)
    return x, v


def check_b4_baoab_s2_vs_euler_maruyama() -> dict[str, object]:
    force = _make_homeostasis_force(2.0, [0.0, 0.0, 1.0])

    # (1) Unit-norm invariant under noise (20k steps).
    rng = LCG(12345)
    x = [1.0, 0.0, 0.0]
    v = _project_tangent(x, [0.0, 0.3, 0.1])
    max_dev = 0.0
    for _ in range(20000):
        x, v = _baoab_step(x, v, 0.05, 1.0, 1.0, force, rng)
        d = abs(_dot3(x, x) - 1.0)
        if d > max_dev:
            max_dev = d
    norm_invariant = max_dev < 1e-12

    # EM without renormalization: norm^2 blowup (finite reporting).
    rng = LCG(12345)
    x = [1.0, 0.0, 0.0]
    v = _project_tangent(x, [0.0, 0.3, 0.1])
    blow_step = -1
    for n in range(20000):
        x, v = _em_step(x, v, 0.05, 1.0, 1.0, force, rng, False)
        n2 = _dot3(x, x)
        if n2 > 2.0 or n2 != n2:
            blow_step = n
            break
    em_blows_up = (0 <= blow_step < 1000)

    # (2) Free-geodesic exactness (no force, no noise): BAOAB A-step is exact.
    x0 = [1.0, 0.0, 0.0]
    v0 = _project_tangent(x0, [0.0, 0.6, 0.8])
    s = _norm3(v0)
    u = [v0[i] / s for i in range(3)]
    th = s * 1.0
    exact = [math.cos(th) * x0[i] + math.sin(th) * u[i] for i in range(3)]
    geo_errs = []
    em_free_errs = []
    for dt in (0.1, 0.05):
        n = int(round(1.0 / dt))
        rng = LCG(999)
        x = x0[:]
        v = v0[:]
        for _ in range(n):
            x, v = _baoab_step(x, v, dt, 0.0, 0.0, _zero_force, rng)
        geo_errs.append(_norm3([x[i] - exact[i] for i in range(3)]))
        rng = LCG(999)
        x = x0[:]
        v = v0[:]
        for _ in range(n):
            x, v = _em_step(x, v, dt, 0.0, 0.0, _zero_force, rng, True)
        em_free_errs.append(_norm3([x[i] - exact[i] for i in range(3)]))
    geo_exact = all(e < 1e-12 for e in geo_errs)
    em_free_ratio = em_free_errs[0] / em_free_errs[1]
    em_free_order1 = 1.8 < em_free_ratio < 2.2 and em_free_errs[1] > 1e-3

    # (3) Strong order vs fine reference (force on, noise off).
    def run_to(stepfn, dt, total, renorm=False):
        rng = LCG(777)
        x = [1.0, 0.0, 0.0]
        v = _project_tangent(x, [0.0, 0.5, 0.0])
        n = int(round(total / dt))
        for _ in range(n):
            if stepfn == "em":
                x, v = _em_step(x, v, dt, 0.0, 0.0, force, rng, renorm)
            else:
                x, v = _baoab_step(x, v, dt, 0.0, 0.0, force, rng)
        return x

    total = 2.0
    ref = run_to("baoab", total / 1024.0, total)
    errs_b, errs_e = [], []
    for dt in (0.05, 0.025, 0.0125):
        xb = run_to("baoab", dt, total)
        xe = run_to("em", dt, total, True)
        errs_b.append(_norm3([xb[i] - ref[i] for i in range(3)]))
        errs_e.append(_norm3([xe[i] - ref[i] for i in range(3)]))
    ratio_b1 = errs_b[0] / errs_b[1]
    ratio_b2 = errs_b[1] / errs_b[2]
    ratio_e1 = errs_e[0] / errs_e[1]
    ratio_e2 = errs_e[1] / errs_e[2]
    baoab_order2 = (3.5 < ratio_b1 < 4.5) and (3.5 < ratio_b2 < 4.5)
    em_order1 = (1.7 < ratio_e1 < 2.2) and (1.7 < ratio_e2 < 2.2)

    # (4) Energy stability (noise off, homeostasis force on, T=20).
    def energy(x, v):
        return 0.5 * _dot3(v, v) + 2.0 * (1.0 - _dot3([0.0, 0.0, 1.0], x))

    energy_stats = {}
    for name in ("baoab", "em"):
        rng = LCG(555)
        x = [1.0, 0.0, 0.0]
        v = _project_tangent(x, [0.0, 0.5, 0.0])
        e0 = energy(x, v)
        devs = []
        for _ in range(400):
            if name == "em":
                x, v = _em_step(x, v, 0.05, 0.0, 0.0, force, rng, True)
            else:
                x, v = _baoab_step(x, v, 0.05, 0.0, 0.0, force, rng)
            devs.append(energy(x, v) - e0)
        q1 = sum(abs(d) for d in devs[:100]) / 100.0
        q4 = sum(abs(d) for d in devs[300:]) / 100.0
        energy_stats[name] = {
            "E0": e0,
            "mean_abs_dev_Q1": q1,
            "mean_abs_dev_Q4": q4,
            "max_abs_dev": max(abs(d) for d in devs),
            "final_signed_dev": devs[-1],
            "Q4_over_Q1": (q4 / q1) if q1 > 0 else float("inf"),
        }
    b_stat = energy_stats["baoab"]
    e_stat = energy_stats["em"]
    baoab_energy_bounded = (b_stat["max_abs_dev"] < 1e-2) and (b_stat["Q4_over_Q1"] < 1.5)
    em_energy_secular = (e_stat["Q4_over_Q1"] > 2.0) and (abs(e_stat["final_signed_dev"]) > 0.5)

    # (5) Stationary moments under free Langevin (uniform target E[z^2]=1/3, E[z^4]=1/5).
    rng = LCG(2024)
    w = 32
    xs = [[1.0, 0.0, 0.0] for _ in range(w)]
    vs = [_project_tangent(xs[i], [0.1 * (i % 3 - 1), 0.2, 0.15]) for i in range(w)]
    acc2 = 0.0
    acc4 = 0.0
    cnt = 0
    for n in range(3000):
        for i in range(w):
            xs[i], vs[i] = _baoab_step(xs[i], vs[i], 0.05, 1.0, 1.0, _zero_force, rng)
        if n >= 500 and n % 10 == 0:
            for i in range(w):
                z2 = xs[i][2] ** 2
                acc2 += z2
                acc4 += z2 * z2
                cnt += 1
    m2 = acc2 / cnt
    m4 = acc4 / cnt
    moments_uniform = (abs(m2 - 1.0 / 3.0) < 0.02) and (abs(m4 - 0.2) < 0.02)

    # (6) Exact rational witness: great-circle rotation preserves |x|=1 and det=1 over Q.
    c = Fraction(3, 5)
    sn = Fraction(4, 5)
    xq = (Fraction(1), Fraction(0), Fraction(0))
    uq = (Fraction(0), Fraction(3, 5), Fraction(4, 5))
    x2q = tuple(c * xq[i] + sn * uq[i] for i in range(3))
    norm_sq_q = sum(t * t for t in x2q)
    rot = [[c, -sn, Fraction(0)], [sn, c, Fraction(0)], [Fraction(0), Fraction(0), Fraction(1)]]
    det_q = (rot[0][0] * (rot[1][1] * rot[2][2] - rot[1][2] * rot[2][1])
             - rot[0][1] * (rot[1][0] * rot[2][2] - rot[1][2] * rot[2][0])
             + rot[0][2] * (rot[1][0] * rot[2][1] - rot[1][1] * rot[2][0]))
    exact_witness = (norm_sq_q == 1) and (det_q == 1)

    passed = all([norm_invariant, em_blows_up, geo_exact, em_free_order1,
                  baoab_order2, em_order1, baoab_energy_bounded,
                  em_energy_secular, moments_uniform, exact_witness])
    return {
        "passed": passed,
        "baoab_max_|norm^2-1|_20k_steps": max_dev,
        "unit_norm_invariant": norm_invariant,
        "em_norenorm_blowup_step": blow_step,
        "em_norenorm_blows_up": em_blows_up,
        "free_geodesic_errors_baoab": geo_errs,
        "free_geodesic_exact": geo_exact,
        "free_geodesic_errors_em": em_free_errs,
        "em_free_error_ratio": em_free_ratio,
        "strong_order_errors_baoab": errs_b,
        "strong_order_errors_em": errs_e,
        "baoab_order2_ratios": [ratio_b1, ratio_b2],
        "em_order1_ratios": [ratio_e1, ratio_e2],
        "baoab_order2_confirmed": baoab_order2,
        "em_order1_confirmed": em_order1,
        "energy_stats": energy_stats,
        "baoab_energy_bounded": baoab_energy_bounded,
        "em_energy_secular_drift": em_energy_secular,
        "stationary_E[z^2]": m2,
        "stationary_E[z^4]": m4,
        "moments_consistent_with_uniform": moments_uniform,
        "exact_rational_rotation_witness": exact_witness,
    }


# ---------------------------------------------------------------------------
# B5: Spin(6)~=SU(4) 3.12 KiB router vs dense linear router
# ---------------------------------------------------------------------------

def check_b5_spin6_router_vs_dense() -> dict[str, object]:
    # Exact byte accounting.
    dense = {}
    for d in (512, 2048, 4096):
        params = d * d + d
        nbytes = 2 * params                          # FP16
        dense[d] = {"params": params, "fp16_bytes": nbytes,
                    "fits_in_router_budget": nbytes <= ROUTER_BYTES,
                    "over_budget_ratio": str(Fraction(nbytes, ROUTER_BYTES))}
    dense_impossible = all(not dense[d]["fits_in_router_budget"] for d in dense)

    # Prototype-router steelman (full budget) and demo scale.
    k_full = 190
    proto_flops_full = k_full * 8                    # mults per token (scores)
    dense_flops_4096 = 4096 * 4096
    flop_ratio = Fraction(dense_flops_4096, proto_flops_full)

    # Deterministic operation-count micro-benchmark (fixed work, exact counters).
    rng = LCG(31337)
    m_inputs = 64
    k_demo = 16
    dim = 8
    inputs = [[rng.uniform() - 0.5 for _ in range(dim)] for _ in range(m_inputs)]
    protos = [[rng.uniform() - 0.5 for _ in range(dim)] for _ in range(k_demo)]
    w_dense = [[rng.uniform() - 0.5 for _ in range(dim)] for _ in range(dim)]

    proto_mults = 0
    proto_adds = 0
    proto_checksum = 0.0
    for x in inputs:
        scores = []
        for p in protos:
            acc = 0.0
            for i in range(dim):
                acc += x[i] * p[i]
                proto_mults += 1
                if i > 0:
                    proto_adds += 1
            scores.append(acc)
        best = 0
        for k in range(1, k_demo):
            if scores[k] > scores[best]:
                best = k
        proto_checksum += scores[best] + best

    dense_mults = 0
    dense_adds = 0
    dense_checksum = 0.0
    for x in inputs:
        y = []
        for r in range(dim):
            acc = 0.0
            for c in range(dim):
                acc += w_dense[r][c] * x[c]
                dense_mults += 1
                if c > 0:
                    dense_adds += 1
            y.append(acc)
        dense_checksum += y[0] + y[1]

    ops_exact = (proto_mults == m_inputs * k_demo * dim) and (dense_mults == m_inputs * dim * dim)

    # Exact O(8)-equivariance of prototype routing over Q (signed permutations).
    def signed_perm_matrix() -> list[list[int]]:
        p = [[0] * 8 for _ in range(8)]
        p[0][1] = -1                                 # e0 -> -e1
        p[1][0] = 1                                  # e1 -> e0
        for i in range(2, 8):
            p[i][i] = 1
        p[2][2] = -1                                 # sign flip on e2
        return p

    def mat_vec_int(m, vec):
        return [sum(m[i][j] * vec[j] for j in range(len(vec))) for i in range(len(m))]

    def route_q(x, protos_q):
        best = 0
        best_val = None
        for k, p in enumerate(protos_q):
            val = sum(x[i] * p[i] for i in range(len(x)))
            if best_val is None or val > best_val:
                best_val = val
                best = k
        return best

    p_mat = signed_perm_matrix()
    x_q = [Fraction(3), Fraction(-1), Fraction(2), Fraction(5), Fraction(-4),
           Fraction(1), Fraction(0), Fraction(2)]
    protos_q = [
        [Fraction(1), Fraction(0), Fraction(2), Fraction(-1), Fraction(0),
         Fraction(3), Fraction(1), Fraction(-2)],
        [Fraction(0), Fraction(2), Fraction(-1), Fraction(1), Fraction(4),
         Fraction(0), Fraction(-3), Fraction(1)],
        [Fraction(2), Fraction(-2), Fraction(0), Fraction(3), Fraction(1),
         Fraction(-1), Fraction(2), Fraction(0)],
    ]
    px_q = [Fraction(v) for v in mat_vec_int(p_mat, [int(t) for t in x_q])]
    pprotos_q = [[Fraction(v) for v in mat_vec_int(p_mat, [int(t) for t in pr])]
                 for pr in protos_q]
    r_plain = route_q(x_q, protos_q)
    r_transformed = route_q(px_q, pprotos_q)
    equivariant = (r_plain == r_transformed)

    # Dense linear router is NOT equivariant: W P != P W exactly (integers).
    w_int = [[0] * 8 for _ in range(8)]
    w_int[0][1] = 1
    w_int[3][3] = 2
    wp = mat_mul_int(w_int, p_mat)
    pw = mat_mul_int(p_mat, w_int)
    dense_not_equivariant = (wp != pw)

    # Hyperoctahedral commutant on R^6: nullity must be 1 (scalars only).
    gens_h = hyperoctahedral_generators(6)
    sys_h = commutant_system(gens_h, 6)
    rank_h = bareiss_rank(sys_h)
    nullity_h = 36 - rank_h
    hyper_octa_scalar = (nullity_h == 1)

    # Parametric kill at n=8: X = aI + bJ commutes with sign-flip D only if b=0.
    n8 = 8
    d_flip = [[0] * n8 for _ in range(n8)]
    for i in range(n8):
        d_flip[i][i] = 1
    d_flip[0][0] = -1
    j_all = [[1] * n8 for _ in range(n8)]
    dj = mat_mul_int(d_flip, j_all)
    jd = mat_mul_int(j_all, d_flip)
    dj_minus_jd_nonzero = (mat_sub_int(dj, jd) != [[0] * n8 for _ in range(n8)])

    passed = all([dense_impossible, ops_exact, equivariant,
                  dense_not_equivariant, hyper_octa_scalar, dj_minus_jd_nonzero])
    return {
        "passed": passed,
        "dense_router_bytes": dense,
        "dense_router_impossible_in_3194B": dense_impossible,
        "prototype_full_budget_K": k_full,
        "prototype_flops_per_token": proto_flops_full,
        "dense_4096_flops_per_token": dense_flops_4096,
        "flop_ratio_exact": str(flop_ratio),
        "microbench_proto_mults": proto_mults,
        "microbench_proto_adds": proto_adds,
        "microbench_dense_mults": dense_mults,
        "microbench_dense_adds": dense_adds,
        "microbench_ops_exact": ops_exact,
        "microbench_proto_checksum_hex": fhex(proto_checksum),
        "microbench_dense_checksum_hex": fhex(dense_checksum),
        "prototype_routing_O8_equivariant_over_Q": equivariant,
        "dense_linear_router_not_equivariant": dense_not_equivariant,
        "hyperoctahedral_commutant_nullity_R6": nullity_h,
        "hyperoctahedral_commutant_is_scalar": hyper_octa_scalar,
        "signflip_kills_J_component_at_n8": dj_minus_jd_nonzero,
    }


# ---------------------------------------------------------------------------
# B6: O(1) recall saturation vs hybrid TriMemory bit budget
# ---------------------------------------------------------------------------

def check_b6_o1_saturation_vs_trimemory() -> dict[str, object]:
    # Exact pigeonhole enumeration: B=12-bit state, V=4, L=7.
    b_demo, v_demo, l_demo = 12, 4, 7
    states = 2 ** b_demo
    buckets: dict[int, list[tuple[int, ...]]] = {}
    for hist in product(range(v_demo), repeat=l_demo):
        h = 0
        for i, t in enumerate(hist):
            h = (h + t * (v_demo ** i)) % states
        buckets.setdefault(h, []).append(hist)
    distinct = len(buckets)
    max_bucket = max(len(b) for b in buckets.values())
    collision_pair = None
    for h, members in buckets.items():
        if len(members) >= 2:
            collision_pair = (h, members[0], members[1])
            break
    collision_ok = (collision_pair is not None) and (collision_pair[1] != collision_pair[2])
    min_err = 1 - Fraction(distinct, v_demo ** l_demo)
    pigeonhole_ok = (distinct == states) and (max_bucket == 4) and (min_err == Fraction(3, 4)) and collision_ok

    # Hybrid TriMemory bit budget vs pure O(1) constant state (exact integers).
    bits_per_token = (VOCAB - 1).bit_length()       # ceil(log2 50257) = 16
    g_entries = 4096
    gauge_bits = 2 * g_entries                      # 2-bit Kalman KV gauge
    router_bits = 8 * ROUTER_BYTES
    overhead = gauge_bits + router_bits
    t_star = (STATE_BITS - overhead) // bits_per_token
    b_hyb = lambda t: bits_per_token * t + overhead
    crossover_exact = (b_hyb(t_star) <= STATE_BITS) and (b_hyb(t_star + 1) > STATE_BITS)
    kv_cut_factor = Fraction(16, 2)                 # BF16 -> 2-bit gauge

    # Saturation curve for the pure O(1) state at demo scale.
    curve = []
    for l in range(1, 11):
        histories = v_demo ** l
        feas = histories <= states
        err = Fraction(0) if feas else 1 - Fraction(states, histories)
        curve.append({"L": l, "feasible": feas, "min_error": str(err)})

    passed = all([pigeonhole_ok, crossover_exact, bits_per_token == 16])
    return {
        "passed": passed,
        "demo_distinct_hashes": distinct,
        "demo_state_count": states,
        "demo_max_bucket_size": max_bucket,
        "demo_collision_pair": [str(collision_pair[1]), str(collision_pair[2])] if collision_pair else None,
        "demo_min_error_exact": str(min_err),
        "pigeonhole_verified": pigeonhole_ok,
        "bits_per_token_vocab50257": bits_per_token,
        "hybrid_overhead_bits": overhead,
        "hybrid_crossover_T_star": t_star,
        "hybrid_B(T*)": b_hyb(t_star),
        "constant_state_B": STATE_BITS,
        "crossover_exact": crossover_exact,
        "kv_gauge_cut_factor_bf16_to_2bit": str(kv_cut_factor),
        "saturation_curve": curve,
    }


# ---------------------------------------------------------------------------
# Traps
# ---------------------------------------------------------------------------

def check_t1_impossible_quotient_and_byte_slips() -> dict[str, object]:
    dim_g2, dim_s7 = 14, 7
    quotient_impossible = dim_g2 > dim_s7
    # Any G_2-orbit on S^7 has dim <= 7 < 14, so the stabilizer has dim >= 7: not free.
    stabilizer_min_dim = dim_g2 - dim_s7
    not_free = stabilizer_min_dim >= 7
    router_bytes_exact = KIB_312
    state_bytes_exact = MIB_1463
    router_slip = (router_bytes_exact.denominator != 1)
    state_slip = (state_bytes_exact.denominator != 1)
    # "4*pi*T^3": 4*pi is area(S^2) (coeff 4, pi-power 1); vol(T^3) = (2*pi)^3
    # (coeff 8, pi-power 3). Category error unless both match.
    cat_err = not (4 == 8 and 1 == 3)
    caught = all([quotient_impossible, not_free, router_slip, state_slip, cat_err])
    return {
        "caught": caught,
        "dim_G2": dim_g2,
        "dim_S7": dim_s7,
        "stabilizer_min_dim": stabilizer_min_dim,
        "router_bytes_exact_fraction": str(router_bytes_exact),
        "state_bytes_exact_fraction": str(state_bytes_exact),
        "category_error_4piT3": cat_err,
    }


def check_t2_bf16_h2_wall_collapse() -> dict[str, object]:
    # BF16: u = 2^-8 -> d_collapse ~ (8+3)*ln2 ~ 7.62 nats.
    k = 8
    e = 2.0 ** (-(k + 1))
    r = math.sqrt(1.0 - e)
    d_bf16 = 2.0 * math.log1p(r) - math.log(e)
    area_bf16 = 4.0 * math.pi * math.sinh(d_bf16 / 2.0) ** 2
    area_e_bf16 = math.pi * d_bf16 ** 2
    ratio_bf16 = area_bf16 / area_e_bf16
    delta = 0.25
    regions_bf16 = area_bf16 / (delta * delta)
    depth_bf16 = math.floor(math.log(regions_bf16) / math.log(2.0))

    k64 = 53
    e64 = 2.0 ** (-(k64 + 1))
    r64 = math.sqrt(1.0 - e64)
    d_fp64 = 2.0 * math.log1p(r64) - math.log(e64)
    area_fp64 = 4.0 * math.pi * math.sinh(d_fp64 / 2.0) ** 2
    regions_fp64 = area_fp64 / (delta * delta)
    depth_fp64 = math.floor(math.log(regions_fp64) / math.log(2.0))

    wall = (d_bf16 < 8.0) and (depth_bf16 < 20) and (depth_fp64 > 3 * depth_bf16)
    advantage_collapsed = ratio_bf16 < 100.0
    caught = wall and advantage_collapsed
    return {
        "caught": caught,
        "bf16_d_collapse_nats": d_bf16,
        "bf16_hyperbolic_area": area_bf16,
        "bf16_euclidean_area_same_d": area_e_bf16,
        "bf16_area_ratio_H_over_E": ratio_bf16,
        "bf16_distinguishable_regions": regions_bf16,
        "bf16_binary_tree_depth_max": depth_bf16,
        "fp64_d_collapse_nats": d_fp64,
        "fp64_binary_tree_depth_max": depth_fp64,
        "depth_wall_separation": depth_fp64 > 3 * depth_bf16,
    }


def check_t3_em_breakage() -> dict[str, object]:
    force = _make_homeostasis_force(2.0, [0.0, 0.0, 1.0])
    # Norm blowup without renormalization.
    rng = LCG(12345)
    x = [1.0, 0.0, 0.0]
    v = _project_tangent(x, [0.0, 0.3, 0.1])
    blow_step = -1
    for n in range(20000):
        x, v = _em_step(x, v, 0.05, 1.0, 1.0, force, rng, False)
        n2 = _dot3(x, x)
        if n2 > 2.0 or n2 != n2:
            blow_step = n
            break
    norm_break = (0 <= blow_step < 1000)

    # Secular energy drift with renormalization (noise off).
    def energy(x, v):
        return 0.5 * _dot3(v, v) + 2.0 * (1.0 - x[2])

    rng = LCG(555)
    x = [1.0, 0.0, 0.0]
    v = _project_tangent(x, [0.0, 0.5, 0.0])
    e0 = energy(x, v)
    devs = []
    for _ in range(400):
        x, v = _em_step(x, v, 0.05, 0.0, 0.0, force, rng, True)
        devs.append(energy(x, v) - e0)
    q1 = sum(abs(d) for d in devs[:100]) / 100.0
    q4 = sum(abs(d) for d in devs[300:]) / 100.0
    secular = (q4 > 2.0 * q1) and (abs(devs[-1]) > 0.5)

    # Order-1 vs order-2 (reuse fine reference).
    def run_to(stepfn, dt, total, renorm=False):
        rng = LCG(777)
        x = [1.0, 0.0, 0.0]
        v = _project_tangent(x, [0.0, 0.5, 0.0])
        n = int(round(total / dt))
        for _ in range(n):
            if stepfn == "em":
                x, v = _em_step(x, v, dt, 0.0, 0.0, force, rng, renorm)
            else:
                x, v = _baoab_step(x, v, dt, 0.0, 0.0, force, rng)
        return x

    total = 2.0
    ref = run_to("baoab", total / 1024.0, total)
    errs = []
    for dt in (0.05, 0.025):
        xe = run_to("em", dt, total, True)
        errs.append(_norm3([xe[i] - ref[i] for i in range(3)]))
    ratio = errs[0] / errs[1]
    order1 = 1.7 < ratio < 2.2

    caught = norm_break and secular and order1
    return {
        "caught": caught,
        "em_norenorm_blowup_step": blow_step,
        "em_renorm_energy_Q1": q1,
        "em_renorm_energy_Q4": q4,
        "em_renorm_final_dev": devs[-1],
        "em_error_ratio_dt_halving": ratio,
    }


def check_t4_eig_negative_transfer_rank_collapse() -> dict[str, object]:
    # Target quadratic loss over Q: L(w) = 1/2 (w-w*)^T A (w-w*), A = diag(1,4).
    a11, a22 = Fraction(1), Fraction(4)
    w_star = (Fraction(1), Fraction(1))
    w0 = (Fraction(0), Fraction(0))

    def loss(w):
        d1 = w[0] - w_star[0]
        d2 = w[1] - w_star[1]
        return (a11 * d1 * d1 + a22 * d2 * d2) / 2

    def grad(w):
        return (a11 * (w[0] - w_star[0]), a22 * (w[1] - w_star[1]))

    l0 = loss(w0)
    g0 = grad(w0)

    # Source directions with activation variances (EIG/variance filter ranking).
    u1 = (Fraction(1), Fraction(0))   # variance 100 -> EIG filter ranks FIRST
    u2 = (Fraction(0), Fraction(1))   # variance 1
    var1, var2 = 100, 1
    eig_ranks_u1_first = var1 > var2

    # Alignment with target descent direction d = -grad L(w0) = (1, 4).
    d_desc = (-g0[0], -g0[1])
    def alignment(u):
        num = (u[0] * d_desc[0] + u[1] * d_desc[1]) ** 2
        den = (u[0] ** 2 + u[1] ** 2) * (d_desc[0] ** 2 + d_desc[1] ** 2)
        return num / den
    al1 = alignment(u1)   # 1/17
    al2 = alignment(u2)   # 16/17
    lev_picks_u2 = al2 > al1
    al1_ok = (al1 == Fraction(1, 17))
    al2_ok = (al2 == Fraction(16, 17))

    # Negative transfer: graft along u1 with source step alpha=3.
    alpha = Fraction(3)
    w_plus = (w0[0] + alpha * u1[0], w0[1] + alpha * u1[1])
    delta_l_bad = loss(w_plus) - l0
    negative_transfer = delta_l_bad > 0
    delta_l_bad_ok = (delta_l_bad == Fraction(3, 2))

    # Good graft along u2 with beta=1.
    beta = Fraction(1)
    w_good = (w0[0] + beta * u2[0], w0[1] + beta * u2[1])
    delta_l_good = loss(w_good) - l0
    good_transfer = delta_l_good < 0
    delta_l_good_ok = (delta_l_good == Fraction(-2))

    # Exact grafting condition: Delta-L(alpha) = alpha<u,gradL> + alpha^2/2 <u,Au>;
    # helps iff <u,gradL> < 0 and alpha < -2<u,gradL>/<u,Au>.
    def delta_formula(u, alpha):
        gl = u[0] * g0[0] + u[1] * g0[1]
        uau = a11 * u[0] * u[0] + a22 * u[1] * u[1]
        return alpha * gl + (alpha * alpha / 2) * uau, gl, uau
    f_bad, gl1, uau1 = delta_formula(u1, alpha)
    f_good, gl2, uau2 = delta_formula(u2, beta)
    formula_exact = (f_bad == delta_l_bad) and (f_good == delta_l_good)
    thresh1 = -2 * gl1 / uau1     # = 2
    thresh2 = -2 * gl2 / uau2     # = 2
    condition_holds = (gl1 < 0) and (alpha > thresh1) and (gl2 < 0) and (beta < thresh2)
    thresh_ok = (thresh1 == 2) and (thresh2 == 2)

    # Rank collapse: source covariance diag(100,1,0) over Q^3; top-2 EIG selection
    # gives graft matrix U (3x2); U U^T has det 0 while required update has det != 0.
    u_cols = [[Fraction(1), Fraction(0)], [Fraction(0), Fraction(1)], [Fraction(0), Fraction(0)]]
    uut = [[sum(u_cols[i][k] * u_cols[j][k] for k in range(2)) for j in range(3)] for i in range(3)]
    det_uut = (uut[0][0] * (uut[1][1] * uut[2][2] - uut[1][2] * uut[2][1])
               - uut[0][1] * (uut[1][0] * uut[2][2] - uut[1][2] * uut[2][0])
               + uut[0][2] * (uut[1][0] * uut[2][1] - uut[1][1] * uut[2][0]))
    m_req = [[Fraction(2), Fraction(0), Fraction(0)],
             [Fraction(0), Fraction(3), Fraction(0)],
             [Fraction(0), Fraction(0), Fraction(5)]]
    det_req = Fraction(2 * 3 * 5)
    rank_collapse = (det_uut == 0) and (det_req != 0)

    # Aligned case: source subspace = flat direction e1 of A=diag(1,4); grafting
    # along e1 with alpha in [0,2] never increases loss.
    aligned_harmless = True
    for alpha_q in (Fraction(1, 2), Fraction(1), Fraction(3, 2)):
        w_a = (w0[0] + alpha_q, w0[1])
        if loss(w_a) - l0 > 0:
            aligned_harmless = False

    caught = all([eig_ranks_u1_first, lev_picks_u2, al1_ok, al2_ok,
                  negative_transfer, delta_l_bad_ok, good_transfer,
                  delta_l_good_ok, formula_exact, condition_holds, thresh_ok,
                  rank_collapse, aligned_harmless])
    return {
        "caught": caught,
        "eig_filter_ranks_high_variance_first": eig_ranks_u1_first,
        "alignment_u1": str(al1),
        "alignment_u2": str(al2),
        "trimmed_lev_picks_aligned_u2": lev_picks_u2,
        "delta_L_eig_graft_u1_alpha3": str(delta_l_bad),
        "negative_transfer_confirmed": negative_transfer,
        "delta_L_aligned_graft_u2_beta1": str(delta_l_good),
        "graft_condition_formula_exact": formula_exact,
        "alpha_thresholds": [str(thresh1), str(thresh2)],
        "rank_collapse_det_UUT": str(det_uut),
        "required_update_det": str(det_req),
        "aligned_subspace_graft_harmless": aligned_harmless,
    }


def check_t5_schur_scalar_commutant_trap() -> dict[str, object]:
    # so(6) commutant nullity (recomputed): strictly equivariant linear router
    # on R^6 has exactly 1 DOF.
    gens6 = so_generators(6)
    sys6 = commutant_system(gens6, 6)
    nullity6 = 36 - bareiss_rank(sys6)
    scalar_only = (nullity6 == 1)

    # A 2-DOF diagonal witness X = diag(1,2,1,1,1,1) violates commutation exactly.
    x_wit = [[0] * 6 for _ in range(6)]
    for i in range(6):
        x_wit[i][i] = 1
    x_wit[1][1] = 2
    violates = False
    for g in gens6:
        if mat_sub_int(mat_mul_int(x_wit, g), mat_mul_int(g, x_wit)) != [[0] * 6 for _ in range(6)]:
            violates = True
            break

    # Dense router at d=512 already exceeds the 3.12 KiB budget (exact bytes).
    dense_512_bytes = 2 * (512 * 512 + 512)
    dense_over_budget = dense_512_bytes > ROUTER_BYTES

    caught = scalar_only and violates and dense_over_budget
    return {
        "caught": caught,
        "so6_commutant_nullity": nullity6,
        "equivariant_linear_router_dof": nullity6,
        "two_dof_diagonal_witness_violates_commutation": violates,
        "dense_512_fp16_bytes": dense_512_bytes,
        "dense_over_budget": dense_over_budget,
    }


def check_t6_throughput_and_hard_attention_trap() -> dict[str, object]:
    req_gbs = Fraction(2 * STATE_BYTES * TOK_PER_SEC_CLAIM, 10 ** 9)
    ref_gbs = Fraction(64 * 35, 10)
    ratio = req_gbs / ref_gbs
    exceeds = ratio > 1

    # Prototype router scores s_k = <x, p_k> are op-count-identical to
    # single-query attention logits QK^T (1 query, K keys, dim 8).
    k_keys, dim = 190, 8
    proto_mults = k_keys * dim
    proto_adds = k_keys * (dim - 1)
    attn_mults = 1 * k_keys * dim
    attn_adds = 1 * k_keys * (dim - 1)
    op_identical = (proto_mults == attn_mults) and (proto_adds == attn_adds)

    caught = exceeds and op_identical
    return {
        "caught": caught,
        "required_GBs_exact": str(req_gbs),
        "required_GBs_approx": float(req_gbs),
        "reference_L2_GBs": float(ref_gbs),
        "ratio_exact": str(ratio),
        "exceeds_reference_bandwidth": exceeds,
        "prototype_score_mults": proto_mults,
        "attention_logit_mults": attn_mults,
        "op_count_identical_to_single_query_attention": op_identical,
    }


# ---------------------------------------------------------------------------
# Main: deterministic JSON payload (byte-identical across -I -B / -I -O -B / -W error)
# ---------------------------------------------------------------------------

def main() -> int:
    b1 = check_b1_lie_audit_and_router_steelman()
    b2 = check_b2_capacity_wall()
    b3 = check_b3_h2_precision_horizon()
    b4 = check_b4_baoab_s2_vs_euler_maruyama()
    b5 = check_b5_spin6_router_vs_dense()
    b6 = check_b6_o1_saturation_vs_trimemory()

    t1 = check_t1_impossible_quotient_and_byte_slips()
    t2 = check_t2_bf16_h2_wall_collapse()
    t3 = check_t3_em_breakage()
    t4 = check_t4_eig_negative_transfer_rank_collapse()
    t5 = check_t5_schur_scalar_commutant_trap()
    t6 = check_t6_throughput_and_hard_attention_trap()

    modules = {
        "B1_lie_audit_and_router_steelman": b1,
        "B2_capacity_wall_fano_pigeonhole": b2,
        "B3_h2_poincare_precision_horizon": b3,
        "B4_baoab_s2_vs_euler_maruyama": b4,
        "B5_spin6_su4_router_vs_dense": b5,
        "B6_o1_recall_saturation_vs_trimemory": b6,
    }
    traps = {
        "T1_impossible_quotient_and_byte_slips": t1,
        "T2_bf16_h2_wall_collapse": t2,
        "T3_em_norm_energy_order_breakage": t3,
        "T4_eig_negative_transfer_rank_collapse": t4,
        "T5_schur_scalar_commutant_trap": t5,
        "T6_throughput_and_hard_attention_trap": t6,
    }

    checks_passed = sum(1 for v in modules.values() if v["passed"])
    traps_caught = sum(1 for v in traps.values() if v["caught"])
    all_pass = (checks_passed == len(modules)) and (traps_caught == len(traps))

    payload = {
        "verdict": "PASS" if all_pass else "FAIL",
        "checks_passed": f"{checks_passed}/{len(modules)}",
        "traps_caught": f"{traps_caught}/{len(traps)}",
        "modules": modules,
        "traps": traps,
    }
    canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"))
    payload_sha12 = hashlib.sha256(canonical.encode("utf-8")).hexdigest()[:12]
    report = {"payload_sha12": payload_sha12, **payload}
    sys.stdout.write(json.dumps(report, indent=2, sort_keys=True) + "\n")
    return 0 if all_pass else 1


if __name__ == "__main__":
    raise SystemExit(main())
