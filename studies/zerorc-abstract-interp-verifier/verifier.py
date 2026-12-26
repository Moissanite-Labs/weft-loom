#!/usr/bin/env python3
"""IR-agnostic exact-rational abstract-interpretation verifier, zero-search witness checker,
negative-dependency cache key, and 5-state epistemic evidence lattice.

Clean-room Python 3 standard-library implementation of verification mechanisms studied from
anomalyco/blood (MIT license, branch dev, commit 9c199f5):
  1. Mode.Infer -> Mode.Check separation with zero-search replay and zero `assume` ops
     (inspired by compiler/prove/kernel.blood, propagate.blood, witness_tests.blood).
  2. Exact rational interval arithmetic and exact IEEE-754 binary16/binary32 directed rounding
     (RNE, RU, RD) using pure int and fractions.Fraction (zero floating-point operations).
  3. Negative-dependency canonical CacheKey (Presence.Absent | Presence.Present) and sticky
     Gap join-semilattice (inspired by pkg/core/query.blood, pkg/core/cache.blood).
  4. Five-state non-escalating ProofState lattice and identity-pinned mutation verdict
     (inspired by pkg/verify/model.blood, pkg/verify/break_gate.blood).

Zero bare assert statements. Zero external dependencies. Deterministic across Python modes.
"""

from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from fractions import Fraction
import hashlib
from typing import Dict, List, Optional, Sequence, Tuple

MASK64 = (1 << 64) - 1
I64_MIN = -(1 << 63)
I64_MAX = (1 << 63) - 1


def require_invariant(cond: bool, msg: str) -> None:
    if not cond:
        raise RuntimeError(f"VERIFIER_INVARIANT_FAILED: {msg}")


# =============================================================================
# 1. Exact Pure-Rational Interval Arithmetic & Directed IEEE-754 Rounding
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


def qi_meet(a: QInterval, b: QInterval) -> Optional[QInterval]:
    lo = a.lo if a.lo >= b.lo else b.lo
    hi = a.hi if a.hi <= b.hi else b.hi
    return None if lo > hi else QInterval(lo, hi)


def qi_join(a: QInterval, b: QInterval) -> QInterval:
    return QInterval(a.lo if a.lo <= b.lo else b.lo, a.hi if a.hi >= b.hi else b.hi)


def qi_add(a: QInterval, b: QInterval) -> QInterval:
    return QInterval(a.lo + b.lo, a.hi + b.hi)


def qi_sub(a: QInterval, b: QInterval) -> QInterval:
    return QInterval(a.lo - b.hi, a.hi - b.lo)


def qi_mul(a: QInterval, b: QInterval) -> QInterval:
    corners = (a.lo * b.lo, a.lo * b.hi, a.hi * b.lo, a.hi * b.hi)
    return QInterval(min(corners), max(corners))


def qi_div_pos(a: QInterval, b: QInterval) -> QInterval:
    require_invariant(b.lo > 0, "qi_div_pos requires strictly positive denominator")
    corners = (a.lo / b.lo, a.lo / b.hi, a.hi / b.lo, a.hi / b.hi)
    return QInterval(min(corners), max(corners))


def qi_abs(a: QInterval) -> QInterval:
    if a.lo >= 0:
        return a
    if a.hi <= 0:
        return QInterval(-a.hi, -a.lo)
    return QInterval(Fraction(0), max(-a.lo, a.hi))


class RoundMode(Enum):
    RNE = "rne"  # Round to nearest, ties to even
    RU = "ru"    # Round toward +infinity
    RD = "rd"    # Round toward -infinity


@dataclass(frozen=True)
class IEEEFormat:
    name: str
    mant_bits: int
    e_min: int
    e_max: int

    @property
    def max_finite(self) -> Fraction:
        return (Fraction(2) - Fraction(1, 1 << self.mant_bits)) * Fraction(1 << self.e_max)


FP16 = IEEEFormat("binary16", mant_bits=10, e_min=-14, e_max=15)
FP32 = IEEEFormat("binary32", mant_bits=23, e_min=-126, e_max=127)


def _floor_log2_pos(q: Fraction) -> int:
    p, d = q.numerator, q.denominator
    e = p.bit_length() - d.bit_length()
    if e >= 0:
        if p < (d << e):
            e -= 1
        elif p >= (d << (e + 1)):
            e += 1
    else:
        if (p << (-e)) < d:
            e -= 1
        elif (p << (-e)) >= (d << 1):
            e += 1
    return e


def ieee_round_exact(q: Fraction, fmt: IEEEFormat, mode: RoundMode) -> Optional[Fraction]:
    """Exact pure-rational IEEE-754 rounding covering normals and subnormals (None on overflow)."""
    if q == 0:
        return Fraction(0)
    if q < 0:
        flipped = (
            RoundMode.RNE if mode is RoundMode.RNE
            else (RoundMode.RD if mode is RoundMode.RU else RoundMode.RU)
        )
        res = ieee_round_exact(-q, fmt, flipped)
        return None if res is None else -res

    e = _floor_log2_pos(q)
    k = max(e, fmt.e_min) - fmt.mant_bits
    if k >= 0:
        num = q.numerator
        den = q.denominator << k
    else:
        num = q.numerator << (-k)
        den = q.denominator
    n, rem = divmod(num, den)
    if mode is RoundMode.RD:
        n_out = n
    elif mode is RoundMode.RU:
        n_out = n + (1 if rem > 0 else 0)
    else:
        two_rem = rem << 1
        if two_rem > den or (two_rem == den and (n & 1) == 1):
            n_out = n + 1
        else:
            n_out = n
    out = Fraction(n_out << k, 1) if k >= 0 else Fraction(n_out, 1 << (-k))
    if out > fmt.max_finite:
        return fmt.max_finite if mode is RoundMode.RD else None
    return out


def ieee_round_interval(iv: QInterval, fmt: IEEEFormat, mode: RoundMode) -> Optional[QInterval]:
    """Monotone image of [lo, hi] under IEEE-754 rounding modes RNE, RU, or RD."""
    r_lo = ieee_round_exact(iv.lo, fmt, mode)
    r_hi = ieee_round_exact(iv.hi, fmt, mode)
    if r_lo is None or r_hi is None:
        return None
    return QInterval(r_lo, r_hi)


def qi_ceil_int(iv: QInterval) -> QInterval:
    """Exact monotone integer ceiling over [lo, hi]."""
    def _ceil_q(q: Fraction) -> int:
        return -((-q.numerator) // q.denominator)
    return QInterval(Fraction(_ceil_q(iv.lo)), Fraction(_ceil_q(iv.hi)))


# =============================================================================
# 2. Zero-Search Difference-Witness & Negative-Cycle Checker
# =============================================================================

@dataclass(frozen=True)
class DiffEdge:
    """Difference constraint a - b <= c over Z."""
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
    CYCLE_NOT_NEGATIVE = "CycleNotNegative"
    CYCLE_EMPTY = "CycleEmpty"
    CYCLE_NOT_CLOSED = "CycleNotClosed"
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


def witness_add_i64(a: int, b: int) -> Optional[int]:
    s = a + b
    if s < I64_MIN or s > I64_MAX:
        return None
    return s


def replay_diff_witness_scoped(
    edges: Sequence[DiffEdge],
    active_len: int,
    node_limit: int,
    src: int,
    dst: int,
    bound: int,
    witness: Sequence[int],
) -> CheckResult:
    """Linear-time zero-search replay checker for src - dst <= bound over edges[0..active_len]."""
    if active_len < 0 or active_len > len(edges):
        return CheckResult(False, WitnessErr.EDGE_OUT_OF_RANGE, "active_len > edges.len()", 0)
    k = len(witness)
    if k == 0:
        if src != dst:
            return CheckResult(False, WitnessErr.WRONG_DEST, "empty witness src != dst", 0)
        if 0 > bound:
            return CheckResult(False, WitnessErr.EMPTY_BOUND_EXCEEDED, "0 > bound", 0)
        return CheckResult(True, WitnessErr.VALID, "reflexive", 0, 0)
    if src < 0 or src >= node_limit or dst < 0 or dst >= node_limit:
        return CheckResult(False, WitnessErr.NODE_OUT_OF_RANGE, "endpoint >= node_limit", 0)
    cur = src
    acc = 0
    for i, ei in enumerate(witness):
        if ei < 0 or ei >= active_len:
            return CheckResult(False, WitnessErr.EDGE_OUT_OF_RANGE, f"edge {ei} >= {active_len}", i)
        e = edges[ei]
        if e.a < 0 or e.a >= node_limit or e.b < 0 or e.b >= node_limit:
            return CheckResult(False, WitnessErr.NODE_OUT_OF_RANGE, "edge endpoint >= node_limit", i)
        if e.a != cur:
            return CheckResult(False, WitnessErr.BROKEN_CHAIN, f"expected {cur}, got {e.a}", i)
        nxt = witness_add_i64(acc, e.c)
        if nxt is None:
            return CheckResult(False, WitnessErr.WEIGHT_OVERFLOW, "i64 weight overflow", i)
        acc = nxt
        cur = e.b
    if cur != dst:
        return CheckResult(False, WitnessErr.WRONG_DEST, f"ended at {cur}, expected {dst}", k)
    if acc > bound:
        return CheckResult(False, WitnessErr.BOUND_EXCEEDED, f"sum {acc} > {bound}", k)
    return CheckResult(True, WitnessErr.VALID, "path_verified", k, acc)


def replay_neg_cycle_i64(
    edges: Sequence[DiffEdge],
    active_len: int,
    node_limit: int,
    witness: Sequence[int],
) -> CheckResult:
    """Linear-time zero-search replay checker for a closed negative-weight cycle (sum <= -1)."""
    if active_len < 0 or active_len > len(edges):
        return CheckResult(False, WitnessErr.EDGE_OUT_OF_RANGE, "active_len > edges.len()", 0)
    if len(witness) == 0:
        return CheckResult(False, WitnessErr.CYCLE_EMPTY, "empty cycle", 0)
    first_i = witness[0]
    if first_i < 0 or first_i >= active_len:
        return CheckResult(False, WitnessErr.EDGE_OUT_OF_RANGE, "first edge out of range", 0)
    start = edges[first_i].a
    res = replay_diff_witness_scoped(edges, active_len, node_limit, start, start, -1, witness)
    if res.ok:
        return res
    if res.err is WitnessErr.WRONG_DEST:
        return CheckResult(False, WitnessErr.CYCLE_NOT_CLOSED, res.detail, res.at)
    if res.err is WitnessErr.BOUND_EXCEEDED:
        return CheckResult(False, WitnessErr.CYCLE_NOT_NEGATIVE, res.detail, res.at)
    return res


def bounded_relax(
    spans: List[QInterval],
    edges: Sequence[Tuple[int, int, Fraction]],
    max_passes: int,
) -> Tuple[str, List[QInterval]]:
    """Bounded interval relaxation: pass-budget cutoff returns BUDGET_PARTIAL_SOUND, never CONFLICT."""
    cur = list(spans)
    for _ in range(max_passes):
        moved = False
        for a, b, c in edges:
            hi_a = cur[b].hi + c
            if cur[a].lo > hi_a:
                return ("CONFLICT", cur)
            new_a = qi_meet(cur[a], QInterval(cur[a].lo, hi_a))
            if new_a is None:
                return ("CONFLICT", cur)
            lo_b = cur[a].lo - c
            if lo_b > cur[b].hi:
                return ("CONFLICT", cur)
            new_b = qi_meet(cur[b], QInterval(lo_b, cur[b].hi))
            if new_b is None:
                return ("CONFLICT", cur)
            if new_a != cur[a]:
                cur[a] = new_a
                moved = True
            if new_b != cur[b]:
                cur[b] = new_b
                moved = True
        if not moved:
            return ("SETTLED", cur)
    return ("BUDGET_PARTIAL_SOUND", cur)


# =============================================================================
# 3. Domain-Agnostic Numeric IR & Mode.Infer -> Mode.Check Kernel
# =============================================================================

@dataclass(frozen=True)
class IRNode:
    """Single SSA numeric IR instruction (grammar contains no `assume` op)."""
    dst: str
    op: str
    args: Tuple[str, ...] = ()
    const: Optional[QInterval] = None
    in_dead_branch: bool = False


@dataclass(frozen=True)
class LoopInvariantClaim:
    """Inductive invariant check for affine contraction x_{k+1} = rho * x_k + eps."""
    name: str
    init_iv: QInterval
    rho_iv: QInterval
    eps_iv: QInterval
    claimed_inv: QInterval


@dataclass(frozen=True)
class Obligation:
    """Target inequality checked against certified node intervals."""
    name: str
    kind: str  # "le_const" | "ge_const" | "diff_ge_zero" | "contained_in"
    lhs: str
    rhs: Optional[str] = None
    const: Optional[Fraction] = None
    target_iv: Optional[QInterval] = None
    in_dead_branch: bool = False


@dataclass(frozen=True)
class ProofCertificate:
    """Self-contained zero-search certificate emitted by mode_infer and checked by mode_check."""
    name: str
    nodes: Tuple[IRNode, ...]
    claimed_env: Dict[str, QInterval]
    loop_claims: Tuple[LoopInvariantClaim, ...] = ()
    obligations: Tuple[Obligation, ...] = ()


def eval_transfer(node: IRNode, env: Dict[str, QInterval]) -> Optional[QInterval]:
    """Deterministic sound exact-rational transfer function for one IRNode."""
    op = node.op
    if op == "input":
        return node.const
    if op == "add":
        return qi_add(env[node.args[0]], env[node.args[1]])
    if op == "sub":
        return qi_sub(env[node.args[0]], env[node.args[1]])
    if op == "mul":
        return qi_mul(env[node.args[0]], env[node.args[1]])
    if op == "div_pos":
        b = env[node.args[1]]
        return None if b.lo <= 0 else qi_div_pos(env[node.args[0]], b)
    if op == "abs":
        return qi_abs(env[node.args[0]])
    if op == "meet":
        return qi_meet(env[node.args[0]], env[node.args[1]])
    if op == "fp16_rne":
        return ieee_round_interval(env[node.args[0]], FP16, RoundMode.RNE)
    if op == "fp16_ru":
        return ieee_round_interval(env[node.args[0]], FP16, RoundMode.RU)
    if op == "fp32_rne":
        return ieee_round_interval(env[node.args[0]], FP32, RoundMode.RNE)
    if op == "ceil":
        return qi_ceil_int(env[node.args[0]])
    if op == "sin_maclaurin":
        # Monotone exact alternating-series bracket on [0, 1]:
        # x - x^3/6 <= sin(x) <= x - x^3/6 + x^5/120.
        x = env[node.args[0]]
        if x.lo < 0 or x.hi > 1:
            return None
        a, b = x.lo, x.hi
        lo_v = a - (a * a * a) / Fraction(6)
        hi_v = b - (b * b * b) / Fraction(6) + (b * b * b * b * b) / Fraction(120)
        return QInterval(lo_v, hi_v)
    return None


def mode_infer(
    name: str,
    nodes: Sequence[IRNode],
    loop_claims: Sequence[LoopInvariantClaim] = (),
    obligations: Sequence[Obligation] = (),
) -> ProofCertificate:
    """Forward abstract interpretation emitting a self-contained ProofCertificate."""
    env: Dict[str, QInterval] = {}
    for node in nodes:
        iv = eval_transfer(node, env)
        require_invariant(iv is not None, f"mode_infer transfer failed on {node.dst} ({node.op})")
        env[node.dst] = iv
    return ProofCertificate(
        name=name,
        nodes=tuple(nodes),
        claimed_env=env,
        loop_claims=tuple(loop_claims),
        obligations=tuple(obligations),
    )


def mode_check(cert: ProofCertificate) -> CheckResult:
    """Trusted zero-search linear-time checker (zero search, zero SMT, zero floats, zero assume).

    Checks every SSA transfer enclosure, loop initiation and consecution invariant, and every
    obligation, including claims placed inside infeasible/dead branches.
    """
    verified: Dict[str, QInterval] = {}
    for idx, node in enumerate(cert.nodes):
        if node.dst in verified:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"duplicate dst {node.dst}", idx)
        if node.dst not in cert.claimed_env:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"missing claim for {node.dst}", idx)
        missing_arg = next((arg for arg in node.args if arg not in verified), None)
        if missing_arg is not None:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"undefined arg {missing_arg} at {node.dst}", idx)
        claimed = cert.claimed_env[node.dst]
        exact_iv = eval_transfer(node, verified)
        if exact_iv is None:
            return CheckResult(False, WitnessErr.INTERVAL_UNSOUND, f"transfer undefined at {node.dst}", idx)
        if not qi_contains(claimed, exact_iv):
            err = WitnessErr.FORGED_CLAIM_IN_DEAD_BRANCH if node.in_dead_branch else WitnessErr.INTERVAL_UNSOUND
            return CheckResult(
                False,
                err,
                f"forged interval at {node.dst}: [{claimed.lo}, {claimed.hi}] misses [{exact_iv.lo}, {exact_iv.hi}]",
                idx,
            )
        verified[node.dst] = claimed

    for idx, lc in enumerate(cert.loop_claims):
        if not qi_contains(lc.claimed_inv, lc.init_iv):
            return CheckResult(False, WitnessErr.LOOP_INIT_FAILED, f"{lc.name}: init outside invariant", idx)
        step_iv = qi_add(qi_mul(lc.rho_iv, lc.claimed_inv), lc.eps_iv)
        if not qi_contains(lc.claimed_inv, step_iv):
            return CheckResult(
                False,
                WitnessErr.LOOP_CONSECUTION_FAILED,
                f"{lc.name}: step [{step_iv.lo}, {step_iv.hi}] escapes [{lc.claimed_inv.lo}, {lc.claimed_inv.hi}]",
                idx,
            )

    for idx, ob in enumerate(cert.obligations):
        if ob.lhs not in verified:
            return CheckResult(False, WitnessErr.OBLIGATION_FAILED, f"unknown node {ob.lhs}", idx)
        iv = verified[ob.lhs]
        ok = False
        if ob.kind == "le_const" and ob.const is not None:
            ok = iv.hi <= ob.const
        elif ob.kind == "ge_const" and ob.const is not None:
            ok = iv.lo >= ob.const
        elif ob.kind == "diff_ge_zero" and ob.rhs is not None and ob.rhs in verified:
            ok = qi_sub(iv, verified[ob.rhs]).lo >= 0
        elif ob.kind == "contained_in" and ob.target_iv is not None:
            ok = qi_contains(ob.target_iv, iv)
        if not ok:
            err = WitnessErr.FORGED_CLAIM_IN_DEAD_BRANCH if ob.in_dead_branch else WitnessErr.OBLIGATION_FAILED
            return CheckResult(False, err, f"obligation {ob.name} failed on [{iv.lo}, {iv.hi}]", idx)

    return CheckResult(True, WitnessErr.VALID, f"CERTIFIED:{cert.name}", len(cert.nodes))


# =============================================================================
# 4. Negative-Dependency Canonical CacheKey & Sticky Gap Semilattice
# =============================================================================

def encode_leb128_u64(x: int) -> bytes:
    require_invariant(0 <= x <= MASK64, "u64 out of range")
    out = bytearray()
    while x >= 128:
        out.append((x & 127) | 128)
        x >>= 7
    out.append(x)
    return bytes(out)


def cmp_varint_u64_ne(a: int, b: int) -> int:
    """Zero-allocation lexicographic comparison of LEB128-encoded u64 values (a != b)."""
    require_invariant(a != b and 0 <= a <= MASK64 and 0 <= b <= MASK64, "invalid varint operands")
    xor_val = a ^ b
    tz = (xor_val & -xor_val).bit_length() - 1
    shift = (((tz * 147) >> 10) * 7) & MASK64
    x = (a >> shift) & MASK64
    y = (b >> shift) & MASK64
    bx = x if x < 128 else ((x & 127) | 128)
    by = y if y < 128 else ((y & 127) | 128)
    return -1 if bx < by else 1


@dataclass(frozen=True)
class Presence:
    present: bool
    digest: str = ""


@dataclass(frozen=True)
class ReadObs:
    selector: str
    seen: Presence


class Gap(Enum):
    UNSEALED = "unsealed"
    UNKNOWN_REACH = "unknown_reach"


class EvidenceKind(Enum):
    TRACKED = "tracked"
    RUN_ONLY = "run_only"


@dataclass(frozen=True)
class Evidence:
    kind: EvidenceKind
    cache_key_digest: Optional[str] = None
    gap: Optional[Gap] = None


def evidence_join(a: Evidence, b: Evidence) -> Evidence:
    """Sticky commutative two-point semilattice: Tracked < RunOnly(Gap). Evidence can only downgrade."""
    if a.kind is EvidenceKind.RUN_ONLY and b.kind is EvidenceKind.RUN_ONLY:
        return a if (a.gap.value if a.gap else "") <= (b.gap.value if b.gap else "") else b
    if a.kind is EvidenceKind.RUN_ONLY:
        return a
    if b.kind is EvidenceKind.RUN_ONLY:
        return b
    return a if (a.cache_key_digest or "") <= (b.cache_key_digest or "") else b


def reads_canonical(reads: Sequence[ReadObs]) -> bool:
    if not reads:
        return False
    for i in range(1, len(reads)):
        if not (reads[i - 1].selector.encode("utf-8") < reads[i].selector.encode("utf-8")):
            return False
    return True


def canonicalize_reads(reads: Sequence[ReadObs]) -> Tuple[ReadObs, ...]:
    """Sort reads by UTF-8 selector bytes, collapse identical reads, reject contradictions."""
    if not reads:
        raise ValueError("ReadFault.Inconsistent: empty read set")
    ordered = sorted(reads, key=lambda r: r.selector.encode("utf-8"))
    out: List[ReadObs] = [ordered[0]]
    for r in ordered[1:]:
        if r.selector == out[-1].selector:
            if r.seen != out[-1].seen:
                raise ValueError(f"ReadFault.Inconsistent: conflicting observations for {r.selector}")
        else:
            out.append(r)
    return tuple(out)


def judgment_digest(probe: str, reads: Sequence[ReadObs]) -> str:
    """Hash a canonical CacheKey; refuse non-canonical wire inputs without silent repair."""
    if not reads_canonical(reads):
        raise ValueError("ReadFault.Inconsistent: non-canonical wire CacheKey")
    h = hashlib.sha256()
    h.update(b"weft.zerorc.judgment.v1\x00")
    h.update(probe.encode("utf-8") + b"\x00")
    for r in reads:
        sb = r.selector.encode("utf-8")
        h.update(encode_leb128_u64(len(sb)) + sb)
        if r.seen.present:
            db = r.seen.digest.encode("utf-8")
            h.update(b"\x01" + encode_leb128_u64(len(db)) + db)
        else:
            h.update(b"\x00")
    return h.hexdigest()


# =============================================================================
# 5. Five-State Non-Escalating ProofState Lattice & Mutation Pinning
# =============================================================================

class ProofState(Enum):
    VIOLATED = 0
    UNKNOWN = 1
    SAMPLED = 2
    BOUNDED = 3
    PROVED = 4


def proof_meet(a: ProofState, b: ProofState) -> ProofState:
    """Non-escalating epistemic meet: min by warranty strength, VIOLATED absorbing."""
    return a if a.value <= b.value else b


@dataclass(frozen=True)
class FailureId:
    op: str
    kind: str


@dataclass(frozen=True)
class ProofVerdict:
    state: ProofState
    failure: Optional[FailureId] = None


def evaluate_break_gate(
    mutant: str,
    verdict: ProofVerdict,
    want_op: Optional[str] = None,
    want_kind: Optional[str] = None,
) -> str:
    """Fail-first mutation gate distinguishing CAUGHT, WRONG_FAILURE, and SURVIVED."""
    if verdict.state is not ProofState.VIOLATED or verdict.failure is None:
        return "SURVIVED"
    op_ok = (want_op is None) or (verdict.failure.op == want_op)
    kind_ok = (want_kind is None) or (verdict.failure.kind == want_kind)
    return "CAUGHT" if (op_ok and kind_ok) else "WRONG_FAILURE"


def all_break_pass(verdicts: Sequence[str]) -> bool:
    """Fail closed on empty mutant list or any non-CAUGHT verdict."""
    return len(verdicts) > 0 and all(v == "CAUGHT" for v in verdicts)
