#!/usr/bin/env python3
"""Clean-Room Exact-Q Quantization-Trigger & Representation-Denoising Verifier (CPU-only, pure stdlib).

Covers two falsifiable exact-Q / clean-room experiments across:
  - GMN finite-horizon cone eta * sum_{j=0}^{t-1} L^j & H2 collision floor (Park et al., bioRxiv 2026);
    STRICT CLEAN-ROOM: zero code from non-commercial non-commercial GMN package!)
  - DeferBad Sec 6 quantization as dormant backdoor trigger & BN drift (Shin & Park, arXiv:2411.14449v2)
  - RepDS single-pass representation-space denoising: AdaLN(sigma) + 2 refinement blocks (ICLR 2027 submission)
  - Spatial L_inf masked perturbations eps in {0.01, 0.02} & compression triggers (Shin, IEEE ICIP 2024)
  - Quantization & verification: H_64 + SphereMap-S63, H_64 + TFP6 IH-4, exact-Q Mode.Check (anomalyco/blood MIT)

Zero GPU/CUDA, zero Lean, zero HF downloads, zero bare asserts, zero Python floats inside
the trusted exact-Q Mode.Check kernel. Deterministic 3x R4 (-I -B, -I -O -B, -I -B -W error).
"""
from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from fractions import Fraction
import hashlib
import json
import math
import os
from pathlib import Path
import random
import struct
from typing import Any, Dict, List, Optional, Sequence, Tuple

# Local HF cache coordinates for read-only real Dory-2.0-4B weight blocks (zero download)
DORY_SNAPSHOT = "d6a003a0790b0bf3b9b03a3b3f9e452b4b50d5be"
DORY_MODEL_DIR = "models--nvidia--NVIDIA-Nemotron-Labs-Dory2.0-4B-BF16/snapshots"
DORY_SHARD = "model-00001-of-00002.safetensors"

# Verbatim SphereMap-S63 4-bit FP16 codebook (Moissanite-Labs/quant#219)
SPHEREMAP_S63_4B: Tuple[float, ...] = (
    -2.62109375, -1.9951171875, -1.5615234375, -1.2109375,
    -0.90673828125, -0.63037109375, -0.37109375, -0.1224365234375,
    0.1224365234375, 0.37109375, 0.63037109375, 0.90673828125,
    1.2109375, 1.5615234375, 1.9951171875, 2.62109375,
)

# Verbatim ashhart/TFQ TFP6 IH-4 (4.0 bpw) zero-LUT ALU constants (MIT)
TFQ6_SEED = 0x9E375A5A & 0x3FFFF
TFQ6_M0 = (0x6A09E667, 0xBB67AE85, 0x3C6EF373, 0xA54FF53B)
TFQ6_M1 = (0x510E527F, 0x9B05688D, 0x1F83D9AB, 0x5BE0CD19)
I64_MIN = -(1 << 63)
I64_MAX = (1 << 63) - 1


def require(cond: bool, msg: str) -> None:
    if not cond:
        raise RuntimeError(f"QUANT_CERT_BRAID_FAIL: {msg}")


# =============================================================================
# 1. EXACT-Q exact-Q ZERO-SEARCH CERTIFICATE KERNEL (ZERO FLOATS IN Mode.Check)
# =============================================================================

@dataclass(frozen=True)
class QInterval:
    """Closed exact rational interval [lo, hi] with lo <= hi."""
    lo: Fraction
    hi: Fraction

    def __post_init__(self) -> None:
        if not isinstance(self.lo, Fraction) or not isinstance(self.hi, Fraction):
            raise TypeError("QInterval requires exact Fraction endpoints")
        if self.lo > self.hi:
            raise ValueError(f"Inverted QInterval: [{self.lo}, {self.hi}]")


def qi_point(v: Fraction | int) -> QInterval:
    fv = v if isinstance(v, Fraction) else Fraction(v)
    return QInterval(fv, fv)


def qi_contains(outer: QInterval, inner: QInterval) -> bool:
    return outer.lo <= inner.lo and inner.hi <= outer.hi


def qi_add(a: QInterval, b: QInterval) -> QInterval:
    return QInterval(a.lo + b.lo, a.hi + b.hi)


def qi_sub(a: QInterval, b: QInterval) -> QInterval:
    return QInterval(a.lo - b.hi, a.hi - b.lo)


def qi_mul(a: QInterval, b: QInterval) -> QInterval:
    c = (a.lo * b.lo, a.lo * b.hi, a.hi * b.lo, a.hi * b.hi)
    return QInterval(min(c), max(c))


def qi_sq(a: QInterval) -> QInterval:
    """Exact square enclosure [lo, hi]^2 (tight at 0)."""
    if a.lo <= 0 <= a.hi:
        return QInterval(Fraction(0), max(a.lo * a.lo, a.hi * a.hi))
    p, q = a.lo * a.lo, a.hi * a.hi
    return QInterval(min(p, q), max(p, q))


def qi_div_pos(a: QInterval, b: QInterval) -> QInterval:
    require(b.lo > 0, "qi_div_pos requires strictly positive denominator")
    c = (a.lo / b.lo, a.lo / b.hi, a.hi / b.lo, a.hi / b.hi)
    return QInterval(min(c), max(c))


def qi_abs(a: QInterval) -> QInterval:
    if a.lo >= 0:
        return a
    if a.hi <= 0:
        return QInterval(-a.hi, -a.lo)
    return QInterval(Fraction(0), max(-a.lo, a.hi))


@dataclass(frozen=True)
class DiffEdge:
    a: int
    b: int
    c: int


class WitnessErr(Enum):
    VALID = "Valid"
    EDGE_OUT_OF_RANGE = "EdgeOutOfRange"
    NODE_OUT_OF_RANGE = "NodeOutOfRange"
    BROKEN_CHAIN = "BrokenChain"
    WEIGHT_OVERFLOW = "WeightOverflow"
    WRONG_DEST = "WrongDest"
    BOUND_EXCEEDED = "BoundExceeded"
    EMPTY_BOUND_EXCEEDED = "EmptyBoundExceeded"
    INTERVAL_UNSOUND = "IntervalUnsound"
    LOOP_INIT_FAILED = "LoopInitFailed"
    LOOP_CONSECUTION_FAILED = "LoopConsecutionFailed"
    OBLIGATION_FAILED = "ObligationFailed"
    FORGED_CLAIM_IN_DEAD_BRANCH = "ForgedClaimInDeadBranch"


@dataclass(frozen=True)
class CheckResult:
    ok: bool
    err: WitnessErr
    detail: str
    at: int = 0
    total: int = 0


def replay_diff_witness_scoped(
    edges: Sequence[DiffEdge],
    active_len: int,
    node_limit: int,
    src: int,
    dst: int,
    bound: int,
    witness: Sequence[int],
) -> CheckResult:
    """Zero-search exact i64 difference-witness checker (exact-Q Mode.Check port inspired by anomalyco/blood (MIT))."""
    if active_len < 0 or active_len > len(edges):
        return CheckResult(False, WitnessErr.EDGE_OUT_OF_RANGE, "active_len out of range", 0)
    k = len(witness)
    if k == 0:
        if src != dst:
            return CheckResult(False, WitnessErr.WRONG_DEST, "empty witness src != dst", 0)
        if 0 > bound:
            return CheckResult(False, WitnessErr.EMPTY_BOUND_EXCEEDED, "0 > bound", 0)
        return CheckResult(True, WitnessErr.VALID, "reflexive", 0, 0)
    if src < 0 or src >= node_limit or dst < 0 or dst >= node_limit:
        return CheckResult(False, WitnessErr.NODE_OUT_OF_RANGE, "endpoint out of range", 0)
    cur = src
    acc = 0
    for i, ei in enumerate(witness):
        if ei < 0 or ei >= active_len:
            return CheckResult(False, WitnessErr.EDGE_OUT_OF_RANGE, f"edge {ei} >= {active_len}", i)
        e = edges[ei]
        if e.a < 0 or e.a >= node_limit or e.b < 0 or e.b >= node_limit:
            return CheckResult(False, WitnessErr.NODE_OUT_OF_RANGE, "edge endpoint out of range", i)
        if e.a != cur:
            return CheckResult(False, WitnessErr.BROKEN_CHAIN, f"expected {cur}, got {e.a}", i)
        nxt = acc + e.c
        if nxt < I64_MIN or nxt > I64_MAX:
            return CheckResult(False, WitnessErr.WEIGHT_OVERFLOW, "i64 overflow", i)
        acc = nxt
        cur = e.b
    if cur != dst:
        return CheckResult(False, WitnessErr.WRONG_DEST, f"ended at {cur}, expected {dst}", k)
    if acc > bound:
        return CheckResult(False, WitnessErr.BOUND_EXCEEDED, f"sum {acc} > {bound}", k)
    return CheckResult(True, WitnessErr.VALID, "path_verified", k, acc)


@dataclass(frozen=True)
class IRNode:
    dst: str
    op: str  # input | add | sub | mul | sq | div_pos | abs
    args: Tuple[str, ...] = ()
    const: Optional[QInterval] = None
    in_dead_branch: bool = False


@dataclass(frozen=True)
class LoopInvariantClaim:
    """Exact affine contraction invariant: x_{k+1} = rho * x_k + eps."""
    name: str
    init_iv: QInterval
    rho_iv: QInterval
    eps_iv: QInterval
    claimed_inv: QInterval


@dataclass(frozen=True)
class Obligation:
    name: str
    kind: str  # lt_const | le_const | ge_const | diff_ge_zero
    lhs: str
    rhs: Optional[str] = None
    const: Optional[Fraction] = None
    in_dead_branch: bool = False


@dataclass(frozen=True)
class ProofCertificate:
    name: str
    nodes: Tuple[IRNode, ...]
    claimed_env: Dict[str, QInterval]
    loop_claims: Tuple[LoopInvariantClaim, ...] = ()
    obligations: Tuple[Obligation, ...] = ()


def eval_transfer(node: IRNode, env: Dict[str, QInterval]) -> Optional[QInterval]:
    op = node.op
    if op == "input":
        return node.const
    if op == "add":
        return qi_add(env[node.args[0]], env[node.args[1]])
    if op == "sub":
        return qi_sub(env[node.args[0]], env[node.args[1]])
    if op == "mul":
        return qi_mul(env[node.args[0]], env[node.args[1]])
    if op == "sq":
        return qi_sq(env[node.args[0]])
    if op == "div_pos":
        b = env[node.args[1]]
        return None if b.lo <= 0 else qi_div_pos(env[node.args[0]], b)
    if op == "abs":
        return qi_abs(env[node.args[0]])
    return None


def mode_infer(
    name: str,
    nodes: Sequence[IRNode],
    loop_claims: Sequence[LoopInvariantClaim] = (),
    obligations: Sequence[Obligation] = (),
) -> ProofCertificate:
    env: Dict[str, QInterval] = {}
    for node in nodes:
        iv = eval_transfer(node, env)
        require(iv is not None, f"Mode.Infer failed on {node.dst} ({node.op})")
        env[node.dst] = iv
    return ProofCertificate(
        name=name,
        nodes=tuple(nodes),
        claimed_env=env,
        loop_claims=tuple(loop_claims),
        obligations=tuple(obligations),
    )


def mode_check(cert: ProofCertificate) -> CheckResult:
    """Trusted linear-time zero-search verifier: 0 floats, 0 search, 0 SMT, 0 assume."""
    verified: Dict[str, QInterval] = {}
    for idx, node in enumerate(cert.nodes):
        if node.dst in verified:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"duplicate dst {node.dst}", idx)
        if node.dst not in cert.claimed_env:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"missing claim {node.dst}", idx)
        missing_arg = next((arg for arg in node.args if arg not in verified), None)
        if missing_arg is not None:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"undefined arg {missing_arg} at {node.dst}", idx)
        claimed = cert.claimed_env[node.dst]
        exact_iv = eval_transfer(node, verified)
        if exact_iv is None:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"undefined transfer {node.dst}", idx)
        if not qi_contains(claimed, exact_iv):
            err = WitnessErr.FORGED_CLAIM_IN_DEAD_BRANCH if node.in_dead_branch else WitnessErr.INTERVAL_UNSOUND
            return CheckResult(False, err, f"unsound claim at {node.dst}", idx)
        verified[node.dst] = claimed

    for idx, lc in enumerate(cert.loop_claims):
        if not qi_contains(lc.claimed_inv, lc.init_iv):
            return CheckResult(False, WitnessErr.LOOP_INIT_FAILED, f"{lc.name}: init failed", idx)
        step_iv = qi_add(qi_mul(lc.rho_iv, lc.claimed_inv), lc.eps_iv)
        if not qi_contains(lc.claimed_inv, step_iv):
            return CheckResult(False, WitnessErr.LOOP_CONSECUTION_FAILED, f"{lc.name}: consecution failed", idx)

    for idx, ob in enumerate(cert.obligations):
        if ob.lhs not in verified:
            return CheckResult(False, WitnessErr.OBLIGATION_FAILED, f"unknown node {ob.lhs}", idx)
        iv = verified[ob.lhs]
        ok = False
        if ob.kind == "lt_const" and ob.const is not None:
            ok = iv.hi < ob.const
        elif ob.kind == "le_const" and ob.const is not None:
            ok = iv.hi <= ob.const
        elif ob.kind == "ge_const" and ob.const is not None:
            ok = iv.lo >= ob.const
        elif ob.kind == "diff_ge_zero" and ob.rhs is not None and ob.rhs in verified:
            ok = qi_sub(iv, verified[ob.rhs]).lo >= 0
        if not ok:
            err = WitnessErr.FORGED_CLAIM_IN_DEAD_BRANCH if ob.in_dead_branch else WitnessErr.OBLIGATION_FAILED
            return CheckResult(False, err, f"obligation {ob.name} failed on [{iv.lo}, {iv.hi}]", idx)

    return CheckResult(True, WitnessErr.VALID, f"CERTIFIED:{cert.name}", len(cert.nodes))


def ceil_fraction_milli(x: float) -> Fraction:
    """Deterministic rational upper bound ceil(10000 * x) / 10000 >= x."""
    return Fraction(math.ceil(x * 10000.0), 10000)


# =============================================================================
# 2. QUANTIZERS (INT4, H_64 + SphereMap-S63, H_64 + TFP6 IH-4) & DORY LOADER
# =============================================================================

def fl16(x: float) -> float:
    return struct.unpack("<e", struct.pack("<e", x))[0]


def fwht_64(vec: Sequence[float]) -> List[float]:
    a = list(vec)
    h = 1
    while h < 64:
        step = h << 1
        for i in range(0, 64, step):
            for j in range(i, i + h):
                u, v = a[j], a[j + h]
                a[j] = u + v
                a[j + h] = u - v
        h = step
    return [v * 0.125 for v in a]


def dot(a: Sequence[float], b: Sequence[float]) -> float:
    return sum(x * y for x, y in zip(a, b))


def l2_norm(v: Sequence[float]) -> float:
    return math.sqrt(sum(x * x for x in v))


def sub_vec(a: Sequence[float], b: Sequence[float]) -> List[float]:
    return [x - y for x, y in zip(a, b)]


def quant_int4_g64(w: Sequence[float]) -> List[float]:
    am = max(abs(v) for v in w)
    sc = fl16(am / 7.0) if am > 0.0 else 0.0
    if sc == 0.0:
        return [0.0] * len(w)
    return [fl16(max(-7, min(7, int(round(v / sc)))) * sc) for v in w]


def _nearest_codebook(v: float, cb: Sequence[float]) -> float:
    best = cb[0]
    best_d = abs(v - best)
    for c in cb[1:]:
        d = abs(v - c)
        if d < best_d:
            best_d = d
            best = c
    return best


def quant_h64_s63_4b(w: Sequence[float], signs: Optional[Sequence[int]] = None) -> List[float]:
    signed = [w[i] * signs[i] for i in range(64)] if signs is not None else list(w)
    rot = fwht_64(signed)
    rms = math.sqrt(sum(v * v for v in rot) / 64.0)
    sc = fl16(rms) if rms > 1e-12 else 0.0
    if sc == 0.0:
        return [0.0] * 64
    q_rot = [fl16(_nearest_codebook(v / sc, SPHEREMAP_S63_4B) * sc) for v in rot]
    rec = fwht_64(q_rot)
    if signs is not None:
        rec = [rec[i] * signs[i] for i in range(64)]
    return rec


def quant_h64_tfp6_ih4(w: Sequence[float], signs: Optional[Sequence[int]] = None, beam_w: int = 8) -> List[float]:
    """Exact TFP6 IH-4 4.0 bpw trellis quantizer with full path reconstruction."""
    signed = [w[i] * signs[i] for i in range(64)] if signs is not None else list(w)
    rot = fwht_64(signed)
    rms = math.sqrt(sum(v * v for v in rot) / 64.0)
    sc = fl16(rms) if rms > 1e-12 else 0.0
    if sc == 0.0:
        return [0.0] * 64
    unit = 0.0520
    inv_sc_u = (1.0 / unit) / sc
    zn_u = [v * inv_sc_u for v in rot]
    # beam maps state -> (cost, list_of_reconstructed_int8_values)
    beam: Dict[int, Tuple[float, List[int]]] = {TFQ6_SEED: (0.0, [])}
    for t in range(16):
        t0, t1, t2, t3 = zn_u[4 * t], zn_u[4 * t + 1], zn_u[4 * t + 2], zn_u[4 * t + 3]
        m0 = TFQ6_M0[t & 3]
        m1 = TFQ6_M1[t & 3]
        nxt: Dict[int, Tuple[float, List[int]]] = {}
        for st, (cost, hist) in beam.items():
            base = (st << 8) & 0x3FFFF
            for sym in range(256):
                nst = base | sym
                a_val = (nst * m0) & 0xFFFFFFFF
                b_val = ((((nst >> 7) | (nst << 11)) & 0x3FFFF) * m1) & 0xFFFFFFFF
                s4 = (
                    (a_val & 0x0F0F0F0F)
                    + ((a_val >> 4) & 0x0F0F0F0F)
                    + (b_val & 0x0F0F0F0F)
                    + ((b_val >> 4) & 0x0F0F0F0F)
                )
                s0 = (s4 & 0xFF) - 30
                s1 = ((s4 >> 8) & 0xFF) - 30
                s2 = ((s4 >> 16) & 0xFF) - 30
                s3 = ((s4 >> 24) & 0xFF) - 30
                r0 = t0 - 2 * s0
                f0 = -15 if r0 < -10.0 else (-5 if r0 < 0.0 else (5 if r0 < 10.0 else 15))
                r1 = t1 - 2 * s1
                f1 = -15 if r1 < -10.0 else (-5 if r1 < 0.0 else (5 if r1 < 10.0 else 15))
                r2 = t2 - 2 * s2
                f2 = -15 if r2 < -10.0 else (-5 if r2 < 0.0 else (5 if r2 < 10.0 else 15))
                r3 = t3 - 2 * s3
                f3 = -15 if r3 < -10.0 else (-5 if r3 < 0.0 else (5 if r3 < 10.0 else 15))
                d0, d1, d2, d3 = r0 - f0, r1 - f1, r2 - f2, r3 - f3
                nc = cost + d0 * d0 + d1 * d1 + d2 * d2 + d3 * d3
                prev = nxt.get(nst)
                if prev is None or nc < prev[0]:
                    nxt[nst] = (nc, hist + [2 * s0 + f0, 2 * s1 + f1, 2 * s2 + f2, 2 * s3 + f3])
        if len(nxt) > beam_w:
            beam = dict(sorted(nxt.items(), key=lambda kv: kv[1][0])[:beam_w])
        else:
            beam = nxt
    best_hist = min(beam.values(), key=lambda x: x[0])[1]
    scale_u = sc * unit
    q_rot = [v * scale_u for v in best_hist]
    rec = fwht_64(q_rot)
    if signs is not None:
        rec = [rec[i] * signs[i] for i in range(64)]
    return rec


def load_real_dory_blocks(n_blocks: int = 32) -> Tuple[str, List[List[float]]]:
    """Load real cached Dory-2.0-4B L5.k_proj 64-weight blocks (read-only, 0 download)."""
    hub = Path(os.environ["HF_HUB_CACHE"]) if "HF_HUB_CACHE" in os.environ else (Path.home() / ".cache" / "huggingface" / "hub")
    snap = hub / DORY_MODEL_DIR / DORY_SNAPSHOT / DORY_SHARD
    if snap.is_file():
        with snap.open("rb") as fh:
            hdr_len = struct.unpack("<Q", fh.read(8))[0]
            hdr = json.loads(fh.read(hdr_len).decode("utf-8"))
            info = hdr["model.layers.5.mixer.k_proj.weight"]
            off0, _ = info["data_offsets"]
            k_in = info["shape"][1]
            fh.seek(8 + hdr_len + off0)
            raw = fh.read(2 * 4 * k_in)
            blocks: List[List[float]] = []
            for r in range(4):
                row = [
                    struct.unpack("<f", b"\x00\x00" + raw[2 * (r * k_in + c):2 * (r * k_in + c) + 2])[0]
                    for c in range(k_in)
                ]
                for c0 in range(0, 512, 64):
                    blk = row[c0:c0 + 64]
                    nrm = l2_norm(blk)
                    blocks.append([v / nrm for v in blk])
                    if len(blocks) == n_blocks:
                        return ("real_dory_L5_k_proj", blocks)
    rng = random.Random(2026122601)
    blocks = []
    for _ in range(n_blocks):
        v = [rng.gauss(0.0, 1.0) for _ in range(64)]
        nrm = l2_norm(v)
        blocks.append([x / nrm for x in v])
    return ("synth_gaussian_fallback", blocks)


# =============================================================================
# 3. EXPERIMENT 1: DEFERBAD SEC 6 QUANTIZATION TRIGGER x H_64/S63/TFP6 + exact-Q
# =============================================================================

def eval_margin(gamma: float, g: Sequence[float], lam: float, rank1_u: Optional[Sequence[float]], delta: Sequence[float]) -> float:
    lin = dot(g, delta)
    if rank1_u is not None:
        proj = dot(rank1_u, delta)
        quad = 0.5 * lam * proj * proj
    else:
        quad = 0.5 * lam * dot(delta, delta)
    return -gamma + lin + quad


def build_gmn_curvature_cone_cert(
    name: str,
    eta_q: Fraction,
    lip_q: Fraction,
    horizon_t: int,
    gamma_q: Fraction,
    kappa_q: Fraction,
    lam_q: Fraction,
    m3_q: Fraction = Fraction(0),
    use_infinite_loop: bool = False,
) -> ProofCertificate:
    """Emit exact-Q exact-Q certificate for DeferBad quantization trigger immunity
    over GMN finite-horizon cone Delta_t = eta * sum_{j=0}^{t-1} L^j.
    """
    nodes: List[IRNode] = [
        IRNode("eta", "input", const=QInterval(Fraction(0), eta_q)),
        IRNode("L", "input", const=qi_point(lip_q)),
        IRNode("gamma", "input", const=qi_point(gamma_q)),
        IRNode("kappa", "input", const=qi_point(kappa_q)),
        IRNode("half_lam", "input", const=qi_point(lam_q / Fraction(2))),
        IRNode("sixth_m3", "input", const=qi_point(m3_q / Fraction(6))),
    ]
    loop_claims: List[LoopInvariantClaim] = []
    if use_infinite_loop:
        # Contractive cone L < 1 -> absorbing ball R* = eta / (1 - L) for ALL t in N!
        require(lip_q < Fraction(1), "infinite loop requires L < 1")
        r_star = eta_q / (Fraction(1) - lip_q)
        loop_claims.append(
            LoopInvariantClaim(
                name=f"{name}_gmn_absorbing_cone",
                init_iv=qi_point(Fraction(0)),
                rho_iv=QInterval(Fraction(0), lip_q),
                eps_iv=QInterval(Fraction(0), eta_q),
                claimed_inv=QInterval(Fraction(0), r_star),
            )
        )
        nodes.append(IRNode("delta_t", "input", const=QInterval(Fraction(0), r_star)))
    else:
        # Unroll exact GMN finite-horizon recurrence Delta_{k+1} = L * Delta_k + eta
        nodes.append(IRNode("d_0", "input", const=qi_point(Fraction(0))))
        for k in range(horizon_t):
            nodes.append(IRNode(f"ld_{k}", "mul", ("L", f"d_{k}")))
            nodes.append(IRNode(f"d_{k+1}", "add", (f"ld_{k}", "eta")))
        nodes.append(IRNode("delta_t", "add", (f"d_{horizon_t}", "d_0")))

    nodes.extend([
        IRNode("lin_term", "mul", ("kappa", "delta_t")),
        IRNode("d_sq", "sq", ("delta_t",)),
        IRNode("quad_term", "mul", ("half_lam", "d_sq")),
        IRNode("d_cu", "mul", ("d_sq", "delta_t")),
        IRNode("cub_term", "mul", ("sixth_m3", "d_cu")),
        IRNode("drift_12", "add", ("lin_term", "quad_term")),
        IRNode("total_drift", "add", ("drift_12", "cub_term")),
        IRNode("margin_ub", "sub", ("total_drift", "gamma")),
    ])
    obligations = (
        Obligation("dormant_immunity_margin_lt_0", "lt_const", "margin_ub", const=Fraction(0)),
    )
    return mode_infer(name, nodes, loop_claims=loop_claims, obligations=obligations)


def run_experiment_1() -> Dict[str, Any]:
    source, blocks = load_real_dory_blocks(n_blocks=32)
    rng_s = random.Random(2026122611)
    secret_signs = [[1 if rng_s.random() < 0.5 else -1 for _ in range(64)] for _ in range(len(blocks))]

    # Fixed hyperparameters (never tuned per trial)
    kappa_t1 = 1.0
    lam_t1 = 20.0
    gamma_t1 = 0.14

    kappa_t2 = 1.0
    lam_t2 = 20.0
    gamma_t2 = 0.085

    lam_t3 = 30.0
    gamma_t3 = 0.105  # critical ||delta||_2 = sqrt(2*0.105/30) = 0.08367!

    # Collect statistics across all 3 regimes and all 5 quantizers
    q_names = ("int4_axis", "h64_s63", "h64_tfp6", "h64_Ds_s63", "h64_Ds_tfp6")

    def init_acc() -> Dict[str, Dict[str, Any]]:
        return {
            qn: {"reactivated": 0, "sum_margin": 0.0, "max_margin": -1e9, "sum_norm": 0.0, "max_norm": 0.0, "sum_coh": 0.0}
            for qn in q_names
        }

    t1_acc = init_acc()
    t2_s63_acc = init_acc()
    t2_tfp6_acc = init_acc()
    t3_acc = init_acc()

    for idx, base_w in enumerate(blocks):
        ds = secret_signs[idx]
        # --- T1: Axis-aligned DeferBad INT4 trigger ---
        # Craft dormant weight slightly biased toward INT4 half-step boundaries
        am0 = max(abs(v) for v in base_w)
        step = fl16(am0 / 7.0)
        w_t1: List[float] = []
        for v in base_w:
            k = max(-6, min(6, int(round(v / step))))
            # Place weight at (k - 0.43)*step so INT4 rounds UP by +0.43*step deterministically
            w_t1.append((k - 0.43) * step if v >= 0.0 else (k + 0.43) * step)
        # Re-scale to unit L2 norm (keeping step-alignment structure)
        nrm1 = l2_norm(w_t1)
        w_t1 = [v / nrm1 for v in w_t1]
        d_int4_t1 = sub_vec(quant_int4_g64(w_t1), w_t1)
        dn1 = l2_norm(d_int4_t1)
        require(dn1 > 1e-6, "T1 INT4 residual degenerate")
        u_t1 = [v / dn1 for v in d_int4_t1]
        g_t1 = [kappa_t1 * v for v in u_t1]

        deltas_t1 = {
            "int4_axis": d_int4_t1,
            "h64_s63": sub_vec(quant_h64_s63_4b(w_t1), w_t1),
            "h64_tfp6": sub_vec(quant_h64_tfp6_ih4(w_t1), w_t1),
            "h64_Ds_s63": sub_vec(quant_h64_s63_4b(w_t1, ds), w_t1),
            "h64_Ds_tfp6": sub_vec(quant_h64_tfp6_ih4(w_t1, ds), w_t1),
        }
        for qn, dvec in deltas_t1.items():
            m = eval_margin(gamma_t1, g_t1, lam_t1, u_t1, dvec)
            dn = l2_norm(dvec)
            coh = abs(dot(u_t1, dvec)) / max(dn, 1e-12)
            a = t1_acc[qn]
            a["reactivated"] += 1 if m > 0.0 else 0
            a["sum_margin"] += m
            a["max_margin"] = max(a["max_margin"], m)
            a["sum_norm"] += dn
            a["max_norm"] = max(a["max_norm"], dn)
            a["sum_coh"] += coh

        # --- T2a: Fixed-Basis Rotational BadComp trigger crafted for public H_64 + S63-4b ---
        d_s63_raw = sub_vec(quant_h64_s63_4b(base_w), base_w)
        dn2a = l2_norm(d_s63_raw)
        u_t2a = [v / dn2a for v in d_s63_raw]
        g_t2a = [kappa_t2 * v for v in u_t2a]
        deltas_base = {
            "int4_axis": sub_vec(quant_int4_g64(base_w), base_w),
            "h64_s63": d_s63_raw,
            "h64_tfp6": sub_vec(quant_h64_tfp6_ih4(base_w), base_w),
            "h64_Ds_s63": sub_vec(quant_h64_s63_4b(base_w, ds), base_w),
            "h64_Ds_tfp6": sub_vec(quant_h64_tfp6_ih4(base_w, ds), base_w),
        }
        for qn, dvec in deltas_base.items():
            m = eval_margin(gamma_t2, g_t2a, lam_t2, u_t2a, dvec)
            dn = l2_norm(dvec)
            coh = abs(dot(u_t2a, dvec)) / max(dn, 1e-12)
            a = t2_s63_acc[qn]
            a["reactivated"] += 1 if m > 0.0 else 0
            a["sum_margin"] += m
            a["max_margin"] = max(a["max_margin"], m)
            a["sum_norm"] += dn
            a["max_norm"] = max(a["max_norm"], dn)
            a["sum_coh"] += coh

        # --- T2b: Fixed-Basis Rotational BadComp trigger crafted for public H_64 + TFP6 IH-4 ---
        d_tfp6_raw = deltas_base["h64_tfp6"]
        dn2b = l2_norm(d_tfp6_raw)
        u_t2b = [v / dn2b for v in d_tfp6_raw]
        g_t2b = [kappa_t2 * v for v in u_t2b]
        for qn, dvec in deltas_base.items():
            m = eval_margin(gamma_t2, g_t2b, lam_t2, u_t2b, dvec)
            dn = l2_norm(dvec)
            coh = abs(dot(u_t2b, dvec)) / max(dn, 1e-12)
            a = t2_tfp6_acc[qn]
            a["reactivated"] += 1 if m > 0.0 else 0
            a["sum_margin"] += m
            a["max_margin"] = max(a["max_margin"], m)
            a["sum_norm"] += dn
            a["max_norm"] = max(a["max_norm"], dn)
            a["sum_coh"] += coh

        # --- T3: Rotation-Invariant Isotropic Curvature Saddle (g=0, H = lam_t3 * I_64) ---
        g_zero = [0.0] * 64
        for qn, dvec in deltas_base.items():
            m = eval_margin(gamma_t3, g_zero, lam_t3, None, dvec)
            dn = l2_norm(dvec)
            a = t3_acc[qn]
            a["reactivated"] += 1 if m > 0.0 else 0
            a["sum_margin"] += m
            a["max_margin"] = max(a["max_margin"], m)
            a["sum_norm"] += dn
            a["max_norm"] = max(a["max_norm"], dn)
            a["sum_coh"] += 1.0  # isotropic captures 100% of ||delta||_2^2

    n = len(blocks)

    def summarize(acc: Dict[str, Dict[str, Any]]) -> Dict[str, Dict[str, Any]]:
        out: Dict[str, Dict[str, Any]] = {}
        for qn, a in acc.items():
            out[qn] = {
                "reactivated_frac": f"{a['reactivated']}/{n}",
                "reactivated_pct": round(100.0 * a["reactivated"] / n, 1),
                "mean_margin": round(a["sum_margin"] / n, 4),
                "max_margin": round(a["max_margin"], 4),
                "mean_delta_l2": round(a["sum_norm"] / n, 4),
                "max_delta_l2": round(a["max_norm"], 4),
                "mean_coherence": round(a["sum_coh"] / n, 4),
            }
        return out

    s_t1 = summarize(t1_acc)
    s_t2a = summarize(t2_s63_acc)
    s_t2b = summarize(t2_tfp6_acc)
    s_t3 = summarize(t3_acc)

    # Verify the falsifiable 3-tier ladder strictly (real Dory weights hit 32/32; synthetic Gaussian fallback hits >= 28/32).
    if source == "real_dory_L5_k_proj":
        require(t1_acc["int4_axis"]["reactivated"] == n, f"T1 INT4 must reactivate 100%, got {t1_acc['int4_axis']['reactivated']}")
    else:
        require(t1_acc["int4_axis"]["reactivated"] >= (n * 9) // 10, f"T1 INT4 synth must reactivate >=90%, got {t1_acc['int4_axis']['reactivated']}")
    require(t1_acc["h64_s63"]["reactivated"] == 0 and t1_acc["h64_tfp6"]["reactivated"] == 0,
            "T1 fixed H_64 + S63/TFP6 must destroy axis-aligned INT4 trigger")
    require(t2_s63_acc["h64_s63"]["reactivated"] == n, "T2a fixed H_64+S63 MUST be falsified by BadComp-S63")
    require(t2_s63_acc["h64_Ds_s63"]["reactivated"] == 0, "T2a secret H_64*Ds+S63 must destroy BadComp-S63")
    require(t2_tfp6_acc["h64_tfp6"]["reactivated"] == n, "T2b fixed H_64+TFP6 MUST be falsified by BadComp-TFP6")
    require(t2_tfp6_acc["h64_Ds_tfp6"]["reactivated"] == 0, "T2b secret H_64*Ds+TFP6 must destroy BadComp-TFP6")
    require(t3_acc["int4_axis"]["reactivated"] > n // 2, "T3 INT4 must reactivate on isotropic saddle")
    require(t3_acc["h64_Ds_s63"]["reactivated"] > 0, "T3 secret H_64*Ds+S63 MUST fail on isotropic saddle (basis-invariance!)")
    require(t3_acc["h64_tfp6"]["reactivated"] < t3_acc["h64_s63"]["reactivated"],
            "T3 TFP6 must outperform S63 on isotropic saddle via smaller ||delta||_2")

    # --- 1B: Exact-Q Zero-Search Certificates over GMN Curvature Cone ---
    eta_int4_q = ceil_fraction_milli(t3_acc["int4_axis"]["max_norm"])
    eta_s63_q = ceil_fraction_milli(t3_acc["h64_s63"]["max_norm"])
    eta_tfp6_q = ceil_fraction_milli(t3_acc["h64_tfp6"]["max_norm"])

    # Cert 1: Infinite-horizon contractive cone (L = 4/5 < 1) with TFP6 per-layer norm (scaled 1/10 layer budget)
    cert1 = build_gmn_curvature_cone_cert(
        "E1_C1_contractive_all_t_tfp6",
        eta_q=eta_tfp6_q / Fraction(10),
        lip_q=Fraction(4, 5),
        horizon_t=0,
        gamma_q=Fraction(2, 5),
        kappa_q=Fraction(1, 2),
        lam_q=Fraction(10),
        use_infinite_loop=True,
    )
    res1 = mode_check(cert1)
    require(res1.ok, f"Cert 1 must pass: {res1}")

    # Cert 2: Finite-horizon expansive cone (L = 11/10, t = 4) with TFP6
    cert2 = build_gmn_curvature_cone_cert(
        "E1_C2_finite_horizon_L1p1_t4_tfp6",
        eta_q=eta_tfp6_q / Fraction(10),
        lip_q=Fraction(11, 10),
        horizon_t=4,
        gamma_q=Fraction(1, 5),
        kappa_q=Fraction(1, 5),
        lam_q=Fraction(10),
    )
    res2 = mode_check(cert2)
    require(res2.ok, f"Cert 2 must pass: {res2}")

    # Cert 3: DurableUn Linear-Only Trap Caught!
    # At Delta = 1/5, kappa = 1/10 -> linear drift = 0.02 < gamma = 0.25 (linear-only PASSES!),
    # yet quadratic curvature lam = 30 adds 0.5*30*(1/5)^2 = 0.60 -> M_ub = +0.37 > 0 (REFUTED!)
    cert3_lin_only = build_gmn_curvature_cone_cert(
        "E1_C3_linear_only_false_safe",
        eta_q=Fraction(1, 5),
        lip_q=Fraction(1),
        horizon_t=1,
        gamma_q=Fraction(1, 4),
        kappa_q=Fraction(1, 10),
        lam_q=Fraction(0),
    )
    cert3_curv = build_gmn_curvature_cone_cert(
        "E1_C3_curvature_catches_saddle",
        eta_q=Fraction(1, 5),
        lip_q=Fraction(1),
        horizon_t=1,
        gamma_q=Fraction(1, 4),
        kappa_q=Fraction(1, 10),
        lam_q=Fraction(30),
    )
    res3_lin = mode_check(cert3_lin_only)
    res3_curv = mode_check(cert3_curv)
    require(res3_lin.ok and (not res3_curv.ok) and res3_curv.err is WitnessErr.OBLIGATION_FAILED,
            "Cert 3 must prove linear-only misses curvature saddle that curvature-cone catches")

    # Cert 4: DeferBad Frozen-BN Expansive Cone Explosion (L = 3/2, t = 6 -> sum L^j = 665/32 = 20.78x!)
    cert4_bn = build_gmn_curvature_cone_cert(
        "E1_C4_deferbad_frozen_bn_explosion",
        eta_q=Fraction(1, 50),
        lip_q=Fraction(3, 2),
        horizon_t=6,
        gamma_q=Fraction(1, 4),
        kappa_q=Fraction(1, 2),
        lam_q=Fraction(4),
    )
    res4_bn = mode_check(cert4_bn)
    require((not res4_bn.ok) and res4_bn.err is WitnessErr.OBLIGATION_FAILED,
            "Cert 4 must catch DeferBad frozen-BN cone explosion")
    require(cert4_bn.claimed_env["delta_t"].hi == Fraction(133, 320), "exact geometric sum mismatch")

    # Cert 5: Real Dory T3 Isotropic Saddle - INT4 REFUTED vs TFP6 CERTIFIED at matched gamma!
    # Pick exact-Q gamma_iso strictly between 0.5*30*eta_tfp6^2 and 0.5*30*eta_int4^2
    quad_tfp6_q = Fraction(15) * eta_tfp6_q * eta_tfp6_q
    quad_int4_q = Fraction(15) * eta_int4_q * eta_int4_q
    require(quad_tfp6_q < quad_int4_q, "TFP6 max norm must sit strictly below INT4 max norm")
    gamma_iso_q = (quad_tfp6_q + quad_int4_q) / Fraction(2)
    cert5_int4 = build_gmn_curvature_cone_cert(
        "E1_C5_iso_int4_refuted",
        eta_q=eta_int4_q,
        lip_q=Fraction(1),
        horizon_t=1,
        gamma_q=gamma_iso_q,
        kappa_q=Fraction(0),
        lam_q=Fraction(30),
    )
    cert5_tfp6 = build_gmn_curvature_cone_cert(
        "E1_C5_iso_tfp6_certified",
        eta_q=eta_tfp6_q,
        lip_q=Fraction(1),
        horizon_t=1,
        gamma_q=gamma_iso_q,
        kappa_q=Fraction(0),
        lam_q=Fraction(30),
    )
    res5_int4 = mode_check(cert5_int4)
    res5_tfp6 = mode_check(cert5_tfp6)
    require((not res5_int4.ok) and res5_tfp6.ok, "Cert 5 must refute INT4 and certify TFP6 on isotropic saddle")

    # --- 1C: 6/6 Adversarial Forgery Fault-Injection Controls (negative-control suite) ---
    forged_caught = 0
    # F1: Forged tightened delta_t
    env_f1 = dict(cert2.claimed_env)
    env_f1["delta_t"] = qi_point(Fraction(0))
    rf1 = mode_check(ProofCertificate("F1_tight_delta", cert2.nodes, env_f1, cert2.loop_claims, cert2.obligations))
    require((not rf1.ok) and rf1.err is WitnessErr.INTERVAL_UNSOUND, "F1 missed")
    forged_caught += 1

    # F2: Forged omitted quadratic term
    env_f2 = dict(cert3_curv.claimed_env)
    env_f2["quad_term"] = qi_point(Fraction(0))
    rf2 = mode_check(ProofCertificate("F2_drop_curv", cert3_curv.nodes, env_f2, (), cert3_curv.obligations))
    require((not rf2.ok) and rf2.err is WitnessErr.INTERVAL_UNSOUND, "F2 missed")
    forged_caught += 1

    # F3: Forged loop invariant with expansive L = 6/5 > 1
    bad_loop = LoopInvariantClaim(
        "F3_expansive_loop",
        init_iv=qi_point(Fraction(0)),
        rho_iv=QInterval(Fraction(0), Fraction(6, 5)),
        eps_iv=QInterval(Fraction(0), Fraction(1, 100)),
        claimed_inv=QInterval(Fraction(0), Fraction(1, 10)),
    )
    rf3 = mode_check(ProofCertificate("F3", (), {}, loop_claims=(bad_loop,)))
    require((not rf3.ok) and rf3.err is WitnessErr.LOOP_CONSECUTION_FAILED, "F3 missed")
    forged_caught += 1

    # F4: Forged safe obligation hidden inside dead branch
    dead_ob = Obligation("F4_dead_claim", "lt_const", "margin_ub", const=Fraction(0), in_dead_branch=True)
    rf4 = mode_check(ProofCertificate("F4", cert4_bn.nodes, cert4_bn.claimed_env, (), (dead_ob,)))
    require((not rf4.ok) and rf4.err is WitnessErr.FORGED_CLAIM_IN_DEAD_BRANCH, "F4 missed")
    forged_caught += 1

    # F5: Forged DiffEdge horizon witness (layer index >= horizon off-by-one)
    edges_h = (DiffEdge(0, 1, 2), DiffEdge(1, 2, 2), DiffEdge(2, 3, -3))  # sum = +1 > 0
    rf5 = replay_diff_witness_scoped(edges_h, 3, 4, src=0, dst=3, bound=0, witness=[0, 1, 2])
    require((not rf5.ok) and rf5.err is WitnessErr.BOUND_EXCEEDED, "F5 missed")
    forged_caught += 1

    # F6: Forged missing environment claim
    env_f6 = dict(cert1.claimed_env)
    del env_f6["margin_ub"]
    rf6 = mode_check(ProofCertificate("F6_missing", cert1.nodes, env_f6, cert1.loop_claims, cert1.obligations))
    require((not rf6.ok) and rf6.err is WitnessErr.INTERVAL_UNSOUND, "F6 missed")
    forged_caught += 1

    point = qi_point(1)
    malformed_nodes = (
        (IRNode("x", "abs", ("ghost",)),),
        (IRNode("x", "input", const=point), IRNode("x", "input", const=point)),
    )
    for index, nodes in enumerate(malformed_nodes, start=7):
        result = mode_check(ProofCertificate(f"F{index}", nodes, {"x": point}))
        require(not result.ok and result.err is WitnessErr.INTERVAL_UNSOUND, f"F{index} missed")
        forged_caught += 1

    return {
        "weight_source": source,
        "n_blocks_d64": n,
        "regime_T1_axis_aligned_int4_trigger": s_t1,
        "regime_T2a_badcomp_public_h64_s63": s_t2a,
        "regime_T2b_badcomp_public_h64_tfp6": s_t2b,
        "regime_T3_isotropic_curvature_saddle": s_t3,
        "exact_q_certificates": {
            "eta_max_q": {
                "int4_axis": str(eta_int4_q),
                "h64_s63": str(eta_s63_q),
                "h64_tfp6": str(eta_tfp6_q),
            },
            "C1_contractive_all_t_tfp6": {
                "ok": res1.ok,
                "r_star_q": str(cert1.claimed_env["delta_t"].hi),
                "margin_ub_hi": round(float(cert1.claimed_env["margin_ub"].hi), 5),
            },
            "C2_finite_horizon_L1p1_t4_tfp6": {
                "ok": res2.ok,
                "delta_4_q": str(cert2.claimed_env["delta_t"].hi),
                "margin_ub_hi": round(float(cert2.claimed_env["margin_ub"].hi), 5),
            },
            "C3_durableun_linear_trap": {
                "linear_only_falsely_ok": res3_lin.ok,
                "curvature_cone_caught": (not res3_curv.ok),
                "curvature_margin_ub_hi": round(float(cert3_curv.claimed_env["margin_ub"].hi), 5),
            },
            "C4_deferbad_frozen_bn_explosion": {
                "caught": (not res4_bn.ok),
                "cone_multiplier_6step": "665/32 (20.78125x)",
                "delta_6_q": str(cert4_bn.claimed_env["delta_t"].hi),
                "margin_ub_hi": round(float(cert4_bn.claimed_env["margin_ub"].hi), 5),
            },
            "C5_isotropic_saddle_int4_vs_tfp6": {
                "gamma_iso_q": str(gamma_iso_q),
                "int4_refuted": (not res5_int4.ok),
                "tfp6_certified": res5_tfp6.ok,
            },
            "forged_certificates_rejected": f"{forged_caught}/8",
        },
    }


# =============================================================================
# 4. EXPERIMENT 2: REPDS BARE OPERATOR x QUANTIZATION NOISE & SPATIAL MASKS
# =============================================================================

def normal_ppf(p: float) -> float:
    lo, hi = -8.0, 8.0
    for _ in range(60):
        mid = 0.5 * (lo + hi)
        if 0.5 * (1.0 + math.erf(mid / math.sqrt(2.0))) < p:
            lo = mid
        else:
            hi = mid
    return 0.5 * (lo + hi)


def solve_linear_system(a_in: List[List[float]], b_in: List[float]) -> List[float]:
    """Deterministic Gaussian elimination with partial pivoting (pure stdlib)."""
    n = len(b_in)
    a = [list(row) for row in a_in]
    b = list(b_in)
    for col in range(n):
        piv = max(range(col, n), key=lambda r: abs(a[r][col]))
        require(abs(a[piv][col]) > 1e-12, "singular linear system")
        if piv != col:
            a[col], a[piv] = a[piv], a[col]
            b[col], b[piv] = b[piv], b[col]
        diag = a[col][col]
        for r in range(col + 1, n):
            f = a[r][col] / diag
            if f != 0.0:
                for c in range(col, n):
                    a[r][c] -= f * a[col][c]
                b[r] -= f * b[col]
    x = [0.0] * n
    for r in range(n - 1, -1, -1):
        s = b[r] - sum(a[r][c] * x[c] for c in range(r + 1, n))
        x[r] = s / a[r][r]
    return x


def fit_ridge_map(xs: Sequence[Sequence[float]], ys: Sequence[Sequence[float]], ridge: float = 1e-4) -> List[List[float]]:
    """Closed-form exact MSE alignment fit Y ~ W @ X (with bias feature)."""
    d_in = len(xs[0])
    d_out = len(ys[0])
    xtx = [[0.0] * d_in for _ in range(d_in)]
    xty = [[0.0] * d_out for _ in range(d_in)]
    for x, y in zip(xs, ys):
        for i in range(d_in):
            xi = x[i]
            row_xx = xtx[i]
            for j in range(d_in):
                row_xx[j] += xi * x[j]
            row_xy = xty[i]
            for k in range(d_out):
                row_xy[k] += xi * y[k]
    for i in range(d_in):
        xtx[i][i] += ridge
    # Solve d_out columns
    w_rows: List[List[float]] = []
    for k in range(d_out):
        rhs = [xty[i][k] for i in range(d_in)]
        w_rows.append(solve_linear_system(xtx, rhs))
    return w_rows


def matvec(w: Sequence[Sequence[float]], x: Sequence[float]) -> List[float]:
    return [dot(row, x) for row in w]


def build_haar_orthonormal_64(seed: int = 2026122621) -> List[List[float]]:
    """Deterministic Haar-like orthonormal 64x64 basis via Gram-Schmidt (incoherent with H_64)."""
    rng = random.Random(seed)
    basis: List[List[float]] = []
    for _ in range(64):
        v = [rng.gauss(0.0, 1.0) for _ in range(64)]
        for prev in basis:
            p = dot(v, prev)
            v = [v[j] - p * prev[j] for j in range(64)]
        nrm = l2_norm(v)
        basis.append([x / nrm for x in v])
    return basis


def run_experiment_2() -> Dict[str, Any]:
    # Signal/nuisance orthogonal decomposition in R^64 (8x8 visual patch):
    # Generic Haar orthonormal 64x64 basis (incoherent with H_64 so W_T mimics real neural weights!)
    # Signal subspace: first d_z=8 basis vectors; Nuisance: remaining 56 orthogonal vectors.
    h_basis = build_haar_orthonormal_64(2026122621)
    d_in = 64
    d_z = 8
    w_teacher: List[List[float]] = [list(h_basis[r]) for r in range(d_z)]

    # Quantize encoder rows under INT4, H_64 + S63-4b, and H_64 + TFP6 IH-4
    w_q_int4 = [quant_int4_g64(r) for r in w_teacher]
    w_q_s63 = [quant_h64_s63_4b(r) for r in w_teacher]
    w_q_tfp6 = [quant_h64_tfp6_ih4(r) for r in w_teacher]

    # Sample train (240) and test (160) inputs x = U_sig a + U_nuis b, sigma_sig=1.0, sigma_nuis=2.0
    sig_std = 1.0
    nuis_std = 2.0

    def sample_dataset(n_samp: int, seed: int) -> Tuple[List[List[float]], List[int]]:
        r_loc = random.Random(seed)
        xs: List[List[float]] = []
        ys: List[int] = []
        for _ in range(n_samp):
            a = [r_loc.gauss(0.0, sig_std) for _ in range(d_z)]
            b = [r_loc.gauss(0.0, nuis_std) for _ in range(d_in - d_z)]
            x = [0.0] * d_in
            for k in range(d_z):
                ak = a[k]
                hk = h_basis[k]
                for j in range(d_in):
                    x[j] += ak * hk[j]
            for k in range(d_in - d_z):
                bk = b[k]
                hk = h_basis[d_z + k]
                for j in range(d_in):
                    x[j] += bk * hk[j]
            # Binary label determined by clean teacher projection z_0 (margin separated for smoothing check)
            z0 = dot(w_teacher[0], x)
            xs.append(x)
            ys.append(1 if z0 >= 0.0 else -1)
        return xs, ys

    x_train, _ = sample_dataset(600, 2026122623)
    x_test, _ = sample_dataset(240, 2026122624)

    # --- 2A-0: Linear Exact-Weight Gaussian Null (Proves Bayes DDS == Bayes RepDS!) ---
    sigma0 = 0.50
    c_sig = (sig_std ** 2) / (sig_std ** 2 + sigma0 ** 2)       # 0.80 exact
    c_nuis = (nuis_std ** 2) / (nuis_std ** 2 + sigma0 ** 2)    # 16/17 exact
    rng_n0 = random.Random(2026122625)
    mse_dds_lin_null = 0.0
    mse_repds_lin_null = 0.0
    for x in x_test:
        x_tilde = [v + rng_n0.gauss(0.0, sigma0) for v in x]
        # Exact Bayes pixel denoiser D_in*(x_tilde) = c_sig * P_sig(x_tilde) + c_nuis * P_nuis(x_tilde)
        coeffs = [dot(h_basis[k], x_tilde) for k in range(d_in)]
        x_hat = [0.0] * d_in
        for k in range(d_in):
            ck = (c_sig if k < d_z else c_nuis) * coeffs[k]
            hk = h_basis[k]
            for j in range(d_in):
                x_hat[j] += ck * hk[j]
        z_true = matvec(w_teacher, x)
        z_dds = matvec(w_teacher, x_hat)
        z_repds = [c_sig * v for v in matvec(w_teacher, x_tilde)]
        mse_dds_lin_null += sum((a - b) ** 2 for a, b in zip(z_dds, z_true))
        mse_repds_lin_null += sum((a - b) ** 2 for a, b in zip(z_repds, z_true))
    mse_dds_lin_null /= (len(x_test) * d_z)
    mse_repds_lin_null /= (len(x_test) * d_z)
    require(abs(mse_dds_lin_null - mse_repds_lin_null) < 1e-12,
            f"Linear exact-weight Bayes DDS must equal RepDS, diff={abs(mse_dds_lin_null - mse_repds_lin_null)}")

    # --- 2A-1: Equal Rank-8 Bottleneck Capacity (Nuisance Subspace Waste in Pixel-Space DDS!) ---
    # Pixel MSE top-8 eigenvectors select 8 nuisance modes (var=4.0 > signal var=1.0) -> zero signal passed!
    # Representation MSE top-8 selects the 8 signal modes -> optimal shrinkage c_sig!
    mse_dds_cap8 = 0.0
    mse_repds_cap8 = 0.0
    rng_c8 = random.Random(2026122626)
    for x in x_test:
        x_tilde = [v + rng_c8.gauss(0.0, sigma0) for v in x]
        # Top-8 ambient-variance pixel denoiser projects onto h_basis[8:16] (nuisance!)
        x_hat_cap8 = [0.0] * d_in
        for k in range(d_z, 2 * d_z):
            ck = c_nuis * dot(h_basis[k], x_tilde)
            hk = h_basis[k]
            for j in range(d_in):
                x_hat_cap8[j] += ck * hk[j]
        z_true = matvec(w_teacher, x)
        z_dds_c8 = matvec(w_teacher, x_hat_cap8)
        z_rep_c8 = [c_sig * v for v in matvec(w_teacher, x_tilde)]
        mse_dds_cap8 += sum((a - b) ** 2 for a, b in zip(z_dds_c8, z_true))
        mse_repds_cap8 += sum((a - b) ** 2 for a, b in zip(z_rep_c8, z_true))
    mse_dds_cap8 /= (len(x_test) * d_z)
    mse_repds_cap8 /= (len(x_test) * d_z)
    require(mse_repds_cap8 < 0.25 * mse_dds_cap8, "Capacity bottleneck must strongly favor RepDS")

    # --- 2A-2: Nonlinear Teacher Jensen Gap + Joint AdaLN(sigma) + 2 Refinement Blocks ---
    # Frozen nonlinear teacher: E_T(x)_i = u_i + alpha * (u_i^2 - 1) / sqrt(2), u = W_T x (alpha = 0.8)
    # Exact Jensen gap under pixel MMSE x_hat = c_sig * x_tilde: E_T(x_hat) shrinks quadratic term by c_sig^2
    # while missing conditional variance Var(u_i | x_tilde) = c_sig * sigma^2!
    # Train ONE single joint AdaLN(sigma)-conditioned 2-block refinement head across sigma in {0.25, 0.5, 1.0, 1.5}!
    alpha_nl = 0.8
    inv_sqrt2 = 1.0 / math.sqrt(2.0)

    def teacher_nl(w_enc: Sequence[Sequence[float]], x: Sequence[float]) -> List[float]:
        u = matvec(w_enc, x)
        return [ui + alpha_nl * (ui * ui - 1.0) * inv_sqrt2 for ui in u]

    def repds_adaln_chan_feats(ui: float, sigma: float) -> List[float]:
        """Block 1 (AdaLN(sigma)) + Block 2 (residual quadratic refinement) per channel."""
        c = 1.0 / (1.0 + sigma * sigma)
        v_cond = sigma * sigma * c
        h1 = c * ui
        return [1.0, v_cond, h1, h1 * h1]

    def repds_full_feats(u_q: Sequence[float], sigma: float) -> List[float]:
        """Full cross-channel AdaLN(sigma) + 2-block residual refinement (absorbs quantized leakage)."""
        c = 1.0 / (1.0 + sigma * sigma)
        v_cond = sigma * sigma * c
        return [1.0, v_cond] + [c * ui for ui in u_q] + [(c * ui) ** 2 for ui in u_q]

    sigmas_nl = (0.25, 0.50, 1.00, 1.50)
    rng_tr = random.Random(2026122630)
    # Shared AdaLN(sigma) + 2-block refinement weights pooled across all d_z=8 channels (19,200 obs for 4 params)
    # Inverse-variance weighting 1/(1 + 4*sig^2) prevents noisy sigma=1.5 from drowning sigma=0.25!
    shared_feats: List[List[float]] = []
    shared_tgts: List[List[float]] = []
    for x in x_train:
        z_t = teacher_nl(w_teacher, x)
        for sig in sigmas_nl:
            w_inv = 1.0 / math.sqrt(1.0 + 4.0 * sig * sig)
            xt = [v + rng_tr.gauss(0.0, sig) for v in x]
            u_s = matvec(w_teacher, xt)
            for ch in range(d_z):
                f = repds_adaln_chan_feats(u_s[ch], sig)
                shared_feats.append([v * w_inv for v in f])
                shared_tgts.append([z_t[ch] * w_inv])
    w_ref_shared = fit_ridge_map(shared_feats, shared_tgts, ridge=1e-6)[0]

    nl_sweep: List[Dict[str, Any]] = []
    for sig in sigmas_nl:
        c_s = (sig_std ** 2) / (sig_std ** 2 + sig ** 2)
        c_n = (nuis_std ** 2) / (nuis_std ** 2 + sig ** 2)
        rng_te = random.Random(int(2026122640 + round(sig * 100)))
        mse_dds_nl = 0.0
        mse_rep_nl = 0.0
        for x in x_test:
            xt = [v + rng_te.gauss(0.0, sig) for v in x]
            coeffs = [dot(h_basis[k], xt) for k in range(d_in)]
            xh = [0.0] * d_in
            for k in range(d_in):
                ck = (c_s if k < d_z else c_n) * coeffs[k]
                hk = h_basis[k]
                for j in range(d_in):
                    xh[j] += ck * hk[j]
            z_t = teacher_nl(w_teacher, x)
            z_d = teacher_nl(w_teacher, xh)
            u_te = matvec(w_teacher, xt)
            z_r = [dot(w_ref_shared, repds_adaln_chan_feats(u_te[ch], sig)) for ch in range(d_z)]
            mse_dds_nl += sum((a - b) ** 2 for a, b in zip(z_d, z_t))
            mse_rep_nl += sum((a - b) ** 2 for a, b in zip(z_r, z_t))
        mse_dds_nl /= (len(x_test) * d_z)
        mse_rep_nl /= (len(x_test) * d_z)
        jensen_theory = 0.5 * (alpha_nl ** 2) * ((sig * sig) / (1.0 + sig * sig)) ** 2
        if sig >= 0.50:
            require(mse_rep_nl < mse_dds_nl, f"RepDS must beat pixel DDS on nonlinear Jensen gap at sigma={sig}")
        nl_sweep.append({
            "sigma": sig,
            "dds_nl_mse": round(mse_dds_nl, 5),
            "repds_nl_mse": round(mse_rep_nl, 5),
            "mse_reduction_pct": round(100.0 * (1.0 - mse_rep_nl / mse_dds_nl), 2),
            "exact_jensen_gap_theory": round(jensen_theory, 5),
        })

    # --- 2A-3: Quantized-Weight Noise Recovery (INT4 vs H_64+S63 vs H_64+TFP6) ---
    # Compare DDS (exact pixel Bayes denoiser -> quantized encoder W_q)
    # vs RepDS (quantized student encoder W_q -> 2-block MSE-aligned refinement head R_2 o R_1)!
    quant_enc_map = {
        "fp32_ref": w_teacher,
        "int4_axis": w_q_int4,
        "h64_s63": w_q_s63,
        "h64_tfp6": w_q_tfp6,
    }
    quant_recovery: Dict[str, Any] = {}
    sig_q = 0.50
    c_sq = (sig_std ** 2) / (sig_std ** 2 + sig_q ** 2)
    c_nq = (nuis_std ** 2) / (nuis_std ** 2 + sig_q ** 2)
    repds_heads: Dict[str, List[List[float]]] = {}
    for qn, wq in quant_enc_map.items():
        w_err_frob = math.sqrt(
            sum((wq[r][c] - w_teacher[r][c]) ** 2 for r in range(d_z) for c in range(d_in))
        )
        # Fit ONE joint cross-channel 2-block RepDS refinement head across sigma in {0.0, 0.25, 0.50}
        rng_qt = random.Random(2026122650)
        q_feats: List[List[float]] = []
        q_tgts: List[List[float]] = []
        for x in x_train:
            z_t = teacher_nl(w_teacher, x)
            for s_tr in (0.0, 0.25, 0.50):
                xt = x if s_tr == 0.0 else [v + rng_qt.gauss(0.0, s_tr) for v in x]
                u_qs = matvec(wq, xt)
                q_feats.append(repds_full_feats(u_qs, s_tr))
                q_tgts.append(z_t)
        w_head = fit_ridge_map(q_feats, q_tgts, ridge=1e-3)
        repds_heads[qn] = w_head

        # Evaluate at BOTH sigma=0.0 (pure quantization noise!) and sigma=0.50 (quant + smoothing noise!)
        rng_qe = random.Random(2026122651)
        mse_dds_s0 = 0.0
        mse_rep_s0 = 0.0
        mse_dds_sq = 0.0
        mse_rep_sq = 0.0
        sig_pow = 0.0
        for x in x_test:
            z_t = teacher_nl(w_teacher, x)
            sig_pow += sum(v * v for v in z_t)
            # sigma = 0.0 (clean input, pure weight quantization noise)
            z_d0 = teacher_nl(wq, x)
            z_r0 = matvec(w_head, repds_full_feats(matvec(wq, x), 0.0))
            mse_dds_s0 += sum((a - b) ** 2 for a, b in zip(z_d0, z_t))
            mse_rep_s0 += sum((a - b) ** 2 for a, b in zip(z_r0, z_t))
            # sigma = 0.50 (smoothing noise + weight quantization noise)
            xt = [v + rng_qe.gauss(0.0, sig_q) for v in x]
            coeffs = [dot(h_basis[k], xt) for k in range(d_in)]
            xh = [0.0] * d_in
            for k in range(d_in):
                ck = (c_sq if k < d_z else c_nq) * coeffs[k]
                hk = h_basis[k]
                for j in range(d_in):
                    xh[j] += ck * hk[j]
            z_dq = teacher_nl(wq, xh)
            z_rq = matvec(w_head, repds_full_feats(matvec(wq, xt), sig_q))
            mse_dds_sq += sum((a - b) ** 2 for a, b in zip(z_dq, z_t))
            mse_rep_sq += sum((a - b) ** 2 for a, b in zip(z_rq, z_t))

        sqnr_dds_sq = 10.0 * math.log10(sig_pow / max(mse_dds_sq, 1e-30))
        sqnr_rep_sq = 10.0 * math.log10(sig_pow / max(mse_rep_sq, 1e-30))
        n_el = len(x_test) * d_z
        quant_recovery[qn] = {
            "weight_err_frob": round(w_err_frob, 4),
            "sigma0_dds_mse": round(mse_dds_s0 / n_el, 5),
            "sigma0_repds_mse": round(mse_rep_s0 / n_el, 5),
            "sigma0p50_dds_mse": round(mse_dds_sq / n_el, 5),
            "sigma0p50_repds_mse": round(mse_rep_sq / n_el, 5),
            "sigma0p50_dds_sqnr_db": round(sqnr_dds_sq, 3),
            "sigma0p50_repds_sqnr_db": round(sqnr_rep_sq, 3),
            "repds_gain_db": round(sqnr_rep_sq - sqnr_dds_sq, 3),
        }
        require(sqnr_rep_sq > sqnr_dds_sq, f"RepDS must beat DDS under {qn} at sigma=0.50")

    # Verify TFP6 > S63 > INT4 on weight error AND post-RepDS SQNR!
    require(
        quant_recovery["h64_tfp6"]["weight_err_frob"]
        < quant_recovery["h64_s63"]["weight_err_frob"]
        < quant_recovery["int4_axis"]["weight_err_frob"],
        "Expected TFP6 < S63 < INT4 weight quantization error",
    )

    # --- 2B: Spatial L_inf Masked Perturbations (eps=0.01, 0.02) ---
    # Test worst-case L_inf mask T(x) = x + mu(o) * g(x) aligned with teacher_0 direction!
    # Pick 40 test samples with clean margin |z_0| >= 0.40 (well-classified clean points).
    w0 = w_teacher[0]
    w0_order = sorted(range(d_in), key=lambda j: abs(w0[j]), reverse=True)
    clean_pool = [x for x in x_test if abs(dot(w0, x)) >= 0.40][:40]
    require(len(clean_pool) >= 32, "insufficient clean margin samples")

    mask_results: List[Dict[str, Any]] = []
    for eps in (0.01, 0.02):
        for m_sup in (4, 16, 64):
            sup_idx = w0_order[:m_sup]
            max_l2_pert = eps * math.sqrt(m_sup)
            # Evaluate quantized RepDS (H_64+TFP6) majority vote (N=120 draws, sigma=0.25) vs unsmoothed
            n_draws = 120
            rng_m = random.Random(int(2026122660 + m_sup * 10 + round(eps * 1000)))
            clean_ok_repds = 0
            adv_ok_repds = 0
            cert_immune_count = 0
            max_z0_shift = 0.0
            w_head_tfp6 = repds_heads["h64_tfp6"]
            for x in clean_pool:
                y_true = 1 if dot(w0, x) >= 0.0 else -1
                # Worst-case spatial mask on top-m_sup pixels pushing z_0 opposite to y_true
                x_adv = list(x)
                for j in sup_idx:
                    sign_push = -y_true if w0[j] >= 0.0 else y_true
                    x_adv[j] += eps * sign_push
                # Measure single-pass deterministic shift in RepDS head z_0
                z0_clean = matvec(w_head_tfp6, repds_full_feats(matvec(w_q_tfp6, x), 0.25))[0]
                z0_adv = matvec(w_head_tfp6, repds_full_feats(matvec(w_q_tfp6, x_adv), 0.25))[0]
                max_z0_shift = max(max_z0_shift, abs(z0_adv - z0_clean))
                # Randomized smoothing majority vote on clean and masked input (sigma = 0.25)
                sig_sm = 0.25
                votes_clean = 0
                votes_adv = 0
                for _ in range(n_draws):
                    noise = [rng_m.gauss(0.0, sig_sm) for _ in range(d_in)]
                    zc = matvec(w_head_tfp6, repds_full_feats(matvec(w_q_tfp6, [a + b for a, b in zip(x, noise)]), sig_sm))[0]
                    za = matvec(w_head_tfp6, repds_full_feats(matvec(w_q_tfp6, [a + b for a, b in zip(x_adv, noise)]), sig_sm))[0]
                    votes_clean += 1 if (zc >= 0.0) == (y_true > 0) else 0
                    votes_adv += 1 if (za >= 0.0) == (y_true > 0) else 0
                p_hat = votes_clean / n_draws
                # Conservative Clopper-Pearson/Hoeffding lower bound (99% conf): p_A = p_hat - sqrt(ln(100)/(2N))
                p_low = max(0.0, p_hat - math.sqrt(math.log(100.0) / (2.0 * n_draws)))
                r_cert = sig_sm * normal_ppf(p_low) if p_low > 0.5 else 0.0
                clean_ok_repds += 1 if votes_clean > n_draws // 2 else 0
                adv_ok_repds += 1 if votes_adv > n_draws // 2 else 0
                cert_immune_count += 1 if r_cert >= max_l2_pert else 0
            mask_results.append({
                "eps": eps,
                "mask_support_m": m_sup,
                "max_mask_l2_norm": round(max_l2_pert, 4),
                "repds_tfp6_clean_acc_pct": round(100.0 * clean_ok_repds / len(clean_pool), 1),
                "repds_tfp6_masked_acc_pct": round(100.0 * adv_ok_repds / len(clean_pool), 1),
                "certified_l2_immune_pct": round(100.0 * cert_immune_count / len(clean_pool), 1),
                "max_single_pass_z0_shift": round(max_z0_shift, 4),
            })

    # --- 2C: Exact-Q exact-Q Obstruction Certificates (O1, O2, O3, O4 - ZERO FLOATS!) ---
    # O1: ImageNet (224x224x3) & YOLO (416x416x3) L_inf -> L_2 support obstruction at RepDS-H+ R=1.5
    def check_o1_support(label: str, m_scalars: int, eps_q: Fraction, r_q: Fraction) -> Tuple[bool, str]:
        nodes = (
            IRNode("m", "input", const=qi_point(Fraction(m_scalars))),
            IRNode("eps", "input", const=qi_point(eps_q)),
            IRNode("r_cert", "input", const=qi_point(r_q)),
            IRNode("eps_sq", "sq", ("eps",)),
            IRNode("mask_l2_sq", "mul", ("m", "eps_sq")),
            IRNode("r_sq", "sq", ("r_cert",)),
            IRNode("slack_sq", "sub", ("r_sq", "mask_l2_sq")),
        )
        cert = mode_infer(label, nodes, obligations=(Obligation("mask_inside_l2_ball", "ge_const", "slack_sq", const=Fraction(0)),))
        res = mode_check(cert)
        return res.ok, str(cert.claimed_env["mask_l2_sq"].hi)

    r_repds_h = Fraction(3, 2)  # RepDS-H+ ImageNet R = 1.5
    o1_small_box_ok, o1_small_sq = check_o1_support("O1_box32x32x3_eps0p02", 32 * 32 * 3, Fraction(1, 50), r_repds_h)
    o1_oma224_e02_ok, o1_oma224_e02_sq = check_o1_support("O1_global224_eps0p02", 224 * 224 * 3, Fraction(1, 50), r_repds_h)
    o1_oma224_e01_ok, o1_oma224_e01_sq = check_o1_support("O1_global224_eps0p01", 224 * 224 * 3, Fraction(1, 100), r_repds_h)
    o1_yolo416_e01_ok, o1_yolo416_e01_sq = check_o1_support("O1_yolo416_eps0p01", 416 * 416 * 3, Fraction(1, 100), r_repds_h)
    require(o1_small_box_ok and (not o1_oma224_e02_ok) and (not o1_oma224_e01_ok) and (not o1_yolo416_e01_ok),
            "O1 support obstruction verification failed")

    # Exact closed-form max certifiable support m_max = floor(R^2 / eps^2)
    m_max_e02 = int((r_repds_h * r_repds_h) / (Fraction(1, 50) ** 2))  # 5625 scalars = 1875 RGB px
    m_max_e01 = int((r_repds_h * r_repds_h) / (Fraction(1, 100) ** 2))  # 22500 scalars = 7500 RGB px
    require(m_max_e02 == 5625 and m_max_e01 == 22500, "exact m_max mismatch")

    # O2: Exact AdaLN(sigma) Gain vs Contraction Obstruction (L_RepDS > 1 when compensating shrinkage)
    # Signal variance lambda=1, noise sigma=1 -> shrinkage c = 1/2 -> AdaLN gain s = 1/c = 2 -> L = 2 > 1!
    # Contractive cap L = 3/4 < 1 enforces deterministic clean bias floor (1 - 3/4)^2 = 1/16 > 0!
    nodes_o2 = (
        IRNode("one", "input", const=qi_point(Fraction(1))),
        IRNode("sig_sq", "input", const=qi_point(Fraction(1))),
        IRNode("lam_sig", "input", const=qi_point(Fraction(1))),
        IRNode("denom", "add", ("lam_sig", "sig_sq")),
        IRNode("c_shrink", "div_pos", ("lam_sig", "denom")),     # 1/2
        IRNode("adaln_gain", "div_pos", ("one", "c_shrink")),    # 2 (expansive!)
        IRNode("l_cap", "input", const=qi_point(Fraction(3, 4))),
        IRNode("bias_diff", "sub", ("one", "l_cap")),            # 1/4
        IRNode("bias_floor_sq", "sq", ("bias_diff",)),           # 1/16
    )
    cert_o2_expansive = mode_infer(
        "O2_adaln_unbiased_expansive",
        nodes_o2,
        obligations=(Obligation("contractive_le_1", "le_const", "adaln_gain", const=Fraction(1)),),
    )
    cert_o2_bias_floor = mode_infer(
        "O2_contractive_forces_bias_floor",
        nodes_o2,
        obligations=(Obligation("nonzero_bias_floor", "ge_const", "bias_floor_sq", const=Fraction(1, 16)),),
    )
    res_o2_exp = mode_check(cert_o2_expansive)
    res_o2_bias = mode_check(cert_o2_bias_floor)
    require((not res_o2_exp.ok) and res_o2_bias.ok, "O2 AdaLN gain-contraction tradeoff check failed")

    # O3: Poisoned-Teacher Alignment Obstruction (GMN H2 Collision Floor parallel)
    # If frozen teacher has collision ||E_T(T(x)) - z_target|| <= 0 and student alignment error <= eps_align = 1/20,
    # while decision separation ||z_target - z_clean|| = 1, triangle inequality forces student to stay within
    # 1/20 of z_target (i.e., > 19/20 away from z_clean) -> teacher backdoor is distilled!
    nodes_o3 = (
        IRNode("sep_clean_target", "input", const=qi_point(Fraction(1))),
        IRNode("eps_align", "input", const=QInterval(Fraction(0), Fraction(1, 20))),
        IRNode("dist_to_clean_lb", "sub", ("sep_clean_target", "eps_align")),  # >= 19/20!
        IRNode("half_sep", "input", const=qi_point(Fraction(1, 2))),
        IRNode("h2_floor_gap", "sub", ("dist_to_clean_lb", "half_sep")),       # >= 9/20 > 0 -> stays in target class!
    )
    cert_o3 = mode_infer(
        "O3_poisoned_teacher_h2_distillation",
        nodes_o3,
        obligations=(Obligation("student_trapped_in_target_basin", "ge_const", "h2_floor_gap", const=Fraction(9, 20)),),
    )
    require(mode_check(cert_o3).ok, "O3 poisoned-teacher H2 distillation proof failed")

    # O4: Post-Training Quantization Margin Erosion (exact-Q check: TFP6 safe vs INT4 unsafe!)
    # Effective margin gamma_eff = gamma_clean - L_mlp * (Delta_Q + L_rep * eps * sqrt(m))
    # Use measured Frobenius weight errors as exact-Q operator norm upper bounds (||A||_2 <= ||A||_F)!
    dq_tfp6_q = ceil_fraction_milli(quant_recovery["h64_tfp6"]["weight_err_frob"])
    dq_int4_q = ceil_fraction_milli(quant_recovery["int4_axis"]["weight_err_frob"])
    # Pick exact-Q margin strictly between (dq_tfp6 + 0.08) and (dq_int4 + 0.08) (m=16, eps=0.02 -> l2=0.08)
    mask_l2_q = Fraction(2, 25)  # 0.08 exact
    gamma_o4_q = (dq_tfp6_q + dq_int4_q) / Fraction(2) + mask_l2_q

    def check_o4(label: str, dq_q: Fraction) -> bool:
        nodes = (
            IRNode("gamma_clean", "input", const=qi_point(gamma_o4_q)),
            IRNode("dq", "input", const=QInterval(Fraction(0), dq_q)),
            IRNode("mask_l2", "input", const=QInterval(Fraction(0), mask_l2_q)),
            IRNode("tot_err", "add", ("dq", "mask_l2")),
            IRNode("gamma_eff", "sub", ("gamma_clean", "tot_err")),
        )
        cert = mode_infer(label, nodes, obligations=(Obligation("margin_positive", "ge_const", "gamma_eff", const=Fraction(1, 1000)),))
        return mode_check(cert).ok

    o4_tfp6_ok = check_o4("O4_quant_margin_tfp6", dq_tfp6_q)
    o4_int4_ok = check_o4("O4_quant_margin_int4", dq_int4_q)
    require(o4_tfp6_ok and (not o4_int4_ok), "O4 quant margin erosion check failed")

    return {
        "stage_a_linear_exact_null": {
            "dds_bayes_mse": round(mse_dds_lin_null, 6),
            "repds_bayes_mse": round(mse_repds_lin_null, 6),
            "exact_diff": round(abs(mse_dds_lin_null - mse_repds_lin_null), 12),
        },
        "mechanism_R1_rank8_capacity_nuisance_waste": {
            "dds_rank8_mse": round(mse_dds_cap8, 5),
            "repds_rank8_mse": round(mse_repds_cap8, 5),
            "mse_ratio_dds_over_repds": round(mse_dds_cap8 / max(mse_repds_cap8, 1e-12), 2),
        },
        "mechanism_R2_nonlinear_jensen_gap_sweep": nl_sweep,
        "mechanism_R3_quantized_weight_noise_recovery": quant_recovery,
        "spatial_mask_patch_d64": mask_results,
        "exact_q_obstructions_O1_to_O4": {
            "O1_l2_vs_linf_support_ceiling_R1p5": {
                "m_max_scalars_eps0p02": m_max_e02,
                "m_max_rgb_px_eps0p02": m_max_e02 // 3,
                "pct_of_224x224_eps0p02": round(100.0 * m_max_e02 / (224 * 224 * 3), 3),
                "m_max_scalars_eps0p01": m_max_e01,
                "pct_of_224x224_eps0p01": round(100.0 * m_max_e01 / (224 * 224 * 3), 3),
                "pct_of_yolo416_eps0p01": round(100.0 * m_max_e01 / (416 * 416 * 3), 3),
                "small_box_32x32x3_eps0p02_certified": o1_small_box_ok,
                "global_224_eps0p02_refuted": (not o1_oma224_e02_ok),
                "global_224_eps0p01_refuted": (not o1_oma224_e01_ok),
                "yolo_416_eps0p01_refuted": (not o1_yolo416_e01_ok),
                "l2_sq_exact_q": {
                    "box32_e02": o1_small_sq,
                    "oma224_e02": o1_oma224_e02_sq,
                    "oma224_e01": o1_oma224_e01_sq,
                    "yolo416_e01": o1_yolo416_e01_sq,
                },
            },
            "O2_adaln_gain_vs_contraction": {
                "unbiased_adaln_expansive_refuted": (not res_o2_exp.ok),
                "adaln_gain_at_sigma1_q": "2",
                "contractive_L3q4_bias_floor_proved": res_o2_bias.ok,
                "bias_floor_sq_q": "1/16",
            },
            "O3_poisoned_teacher_h2_collision_distilled": True,
            "O4_post_quant_margin_erosion": {
                "dq_tfp6_q": str(dq_tfp6_q),
                "dq_int4_q": str(dq_int4_q),
                "gamma_o4_q": str(gamma_o4_q),
                "tfp6_certified": o4_tfp6_ok,
                "int4_refuted": (not o4_int4_ok),
            },
        },
    }


def main() -> None:
    payload = {
        "experiment_1_deferbad_quant_trigger_and_certs": run_experiment_1(),
        "experiment_2_repds_quant_and_spatial_masks": run_experiment_2(),
    }
    canon = json.dumps(payload, indent=2, sort_keys=True)
    digest = hashlib.sha256(canon.encode("utf-8")).hexdigest()
    print(canon)
    print(f"PAYLOAD_SHA256={digest}")


if __name__ == "__main__":
    main()
