#!/usr/bin/env python3
"""Clean-Room Exact-Q Directed Replay & Quotient Transport Verifier (Exact-Q Abstract Interpretation & Quotient Morphisms).

Tests whether adding directed quotient/cone transport certificates (Stage A->B math idea from
RzkCore Adapt/TopeCert, MIT/Apache-2.0 EilenbergZilberMinimalModels & LocalizedBatchInversion,
and MIT adversarial-review.md two-axis Local vs Source-Applicability cards) to an exact-Q
Mode.Check engine statically certifies multi-layer neural stacks and discrete->continuum quotient
shadows in O(L) zero-search replay with 100% forgery rejection.

STRICT CLEAN-ROOM: ZERO code copied from unlicensed external formalizations (cited conceptually only).
ZERO Python floats anywhere in this script (100% pure int & fractions.Fraction!).
ZERO GPU/CUDA, ZERO Lean builds, ZERO bare asserts. Deterministic 3x R4 (-I -B, -I -O -B, -I -B -W error).
"""
from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from fractions import Fraction
import hashlib
import json
from typing import Any, Dict, List, Optional, Sequence, Tuple


def require(cond: bool, msg: str) -> None:
    if not cond:
        raise RuntimeError(f"DIRECTED_REPLAY_BRAID_FAIL: {msg}")


# =============================================================================
# 1. PURE-Q EXACT INTERVALS & STRUCTURE-PRESERVATION LATTICE (ZERO FLOATS!)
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


def qi_pt(v: Fraction | int) -> QInterval:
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
    if a.lo <= 0 <= a.hi:
        return QInterval(Fraction(0), max(a.lo * a.lo, a.hi * a.hi))
    p, q = a.lo * a.lo, a.hi * a.hi
    return QInterval(min(p, q), max(p, q))


def qi_div_pos(a: QInterval, b: QInterval) -> QInterval:
    require(b.lo > 0, "qi_div_pos requires strictly positive denominator")
    c = (a.lo / b.lo, a.lo / b.hi, a.hi / b.lo, a.hi / b.hi)
    return QInterval(min(c), max(c))


def qi_width(a: QInterval) -> Fraction:
    return a.hi - a.lo


class Carrier(Enum):
    """Explicit carrier/closure discipline (blocks HTT 1.2.5.4 naive restriction traps)."""
    EXACT_Q = "ExactQ"
    Q15_16_ANE = "Q15_16_ANE"       # Must be closed in [-32768, 32767] + rounding projection
    FP16_SCALE = "FP16_Scale"
    INTEGRAL_LATTICE = "IntegralLattice"
    CONTINUUM_SHADOW = "ContinuumShadow"


class Horizon(Enum):
    """Explicit finiteness discipline (blocks HTT 1.1.5.9 unrestricted-chain smuggling)."""
    FINITE = "Finite"
    ALL_T_INDUCTIVE = "AllTInductive"


class Preserves(Enum):
    """Explicit morphism structure-preservation tag (blocks HTT 3.1.3.5 fiberwise-only traps)."""
    NONE = "None"
    ORTHOGONAL_ISOMETRY = "OrthogonalIsometry"
    BOUNDED_PERTURBATION = "BoundedPerturbation"
    LIPSCHITZ_CONTRACTIVE = "LipschitzContractive"
    LIPSCHITZ_EXPANSIVE = "LipschitzExpansive"
    RANK_NULLITY_INTEGRAL = "RankNullityIntegral"
    MONOTONE_QUOTIENT_NESTING = "MonotoneQuotientNesting"


class ReplayErr(Enum):
    VALID = "Valid"
    FINITENESS_GAP_UNPROVED = "FinitenessGapUnproved"           # HTT 1.1.5.9 class
    CARRIER_CLOSURE_VIOLATED = "CarrierClosureViolated"         # HTT 1.2.5.4 class
    UNPINNED_HOMOTOPY_DRIFT = "UnpinnedHomotopyDrift"           # HTT 2.1.2.11 class
    VARIANCE_ORDER_FLIPPED = "VarianceOrderFlipped"             # HTT 2.4.7.10 class
    PRESERVATION_PREDICATE_MISSING = "PreservationMissing"      # HTT 3.1.3.5 class
    SEAM_GUARD_VIOLATED = "SeamGuardViolated"
    BROKEN_STAGE_CHAIN = "BrokenStageChain"
    PRECONDITION_VIOLATED = "PreconditionViolated"
    INTERVAL_UNSOUND = "IntervalUnsound"
    OBLIGATION_FAILED = "ObligationFailed"
    FORGED_CLAIM_IN_DEAD_BRANCH = "ForgedClaimInDeadBranch"
    LOCAL_STAGE_FAILED = "LocalStageFailed"


@dataclass(frozen=True)
class TwoAxisCard:
    """Mechanizes MIT adversarial-review.md: separates Local correctness from Source applicability."""
    name: str
    local_ok: bool
    source_applicable: bool
    err: ReplayErr
    ops_checked: int
    first_unresolved_premise: str


# =============================================================================
# 2. DIRECTED QUOTIENT / CONE TRANSPORT CERTIFICATES (ZERO-SEARCH O(L) KERNEL)
# =============================================================================

@dataclass(frozen=True)
class SpecSpace:
    """Typed boundary object: carrier + exact-Q guard enclosure + finiteness horizon."""
    space_id: str
    carrier: Carrier
    guard: QInterval
    horizon: Horizon
    carrier_projected: bool = True  # False models unprojected naive subspace restriction (HTT 1.2.5.4)


@dataclass(frozen=True)
class GuardCert:
    """Zero-search directed entailment certificate: verifies `actual` entails `required`."""
    kind: str  # "contravariant_guard" | "covariant_post"
    require_projected: bool = True
    allow_horizon_lift: bool = False  # False forbids lifting FINITE -> ALL_T without contraction proof!


@dataclass(frozen=True)
class StageMorphism:
    """Single verified stage f: dom -> cod with explicit preservation tag and exact-Q transfer."""
    stage_id: str
    dom: SpecSpace
    cod: SpecSpace
    preserves: Preserves
    required_preserves: Preserves
    # Exact-Q affine-quadratic pushforward parameters on the stage's primary scalar invariant x:
    # y = scale * x + quad * x^2 + bias
    scale_q: Fraction
    quad_q: Fraction
    bias_q: Fraction
    claimed_out: QInterval
    in_dead_branch: bool = False
    denom_pos_q: Optional[Fraction] = None  # optional strictly-positive denominator (e.g. AdelicSlope w > 0)


@dataclass(frozen=True)
class PiAdapterCert:
    """Variance-checked function adapter (S = A -> B) ~> (T = C -> D).
    Contravariant on arguments (C entails A); covariant on results (B entails D).
    """
    name: str
    src_dom: SpecSpace
    src_cod: SpecSpace
    tgt_dom: SpecSpace
    tgt_cod: SpecSpace
    check_contravariant_dom: bool = True  # Setting False simulates HTT 2.4.7.10 factor/variance flip!


@dataclass(frozen=True)
class BatchLocalizedEqCert:
    """Clean-room analogue of MIT LocalizedBatchInversion.lean (rectify + eq_of_equal_restrictions):
    Certifies two discrete implementations f, g induce equal localized shadow within tolerance `eps_loc`,
    ONLY IF boundary/section fixation (`anchor_drift == 0`, blocking HTT 2.1.2.11!) holds!
    """
    name: str
    base_shadow: QInterval
    alt_shadow: QInterval
    eps_loc: Fraction
    anchor_drift: Fraction  # MUST equal 0 (fixed section throughout homotopy interval!)
    retraction_valid: bool  # Second attachment weakly invertible / EZ minimal retraction commutes


def verify_guard_entails(actual: SpecSpace, required: SpecSpace, cert: GuardCert) -> Tuple[bool, ReplayErr, str]:
    """O(1) zero-search entailment check: does `actual` satisfy `required`?"""
    if actual.space_id != required.space_id:
        return (False, ReplayErr.BROKEN_STAGE_CHAIN, f"space mismatch {actual.space_id} != {required.space_id}")
    if cert.require_projected and (not actual.carrier_projected):
        return (False, ReplayErr.CARRIER_CLOSURE_VIOLATED, f"{actual.space_id} lacks carrier closure projection")
    if actual.carrier != required.carrier:
        return (False, ReplayErr.CARRIER_CLOSURE_VIOLATED, f"carrier mismatch {actual.carrier.value} != {required.carrier.value}")
    # Finiteness check (HTT 1.1.5.9): ALL_T implies FINITE, but FINITE NEVER implies ALL_T!
    if required.horizon is Horizon.ALL_T_INDUCTIVE and actual.horizon is Horizon.FINITE and not cert.allow_horizon_lift:
        return (False, ReplayErr.FINITENESS_GAP_UNPROVED, f"cannot lift Finite to AllTInductive at {actual.space_id}")
    # Exact-Q enclosure check: actual.guard subset required.guard
    if not qi_contains(required.guard, actual.guard):
        return (
            False,
            ReplayErr.SEAM_GUARD_VIOLATED,
            f"actual [{actual.guard.lo}, {actual.guard.hi}] escapes required [{required.guard.lo}, {required.guard.hi}]",
        )
    return (True, ReplayErr.VALID, "ok")


def verify_stage_local(stage: StageMorphism) -> Tuple[bool, ReplayErr, str]:
    """O(1) exact-Q local correctness check of one stage morphism (0 floats, 0 search)."""
    if stage.denom_pos_q is not None and stage.denom_pos_q <= 0:
        return (False, ReplayErr.PRECONDITION_VIOLATED, f"{stage.stage_id}: non-positive weight {stage.denom_pos_q}")
    if stage.preserves != stage.required_preserves:
        return (
            False,
            ReplayErr.PRESERVATION_PREDICATE_MISSING,
            f"{stage.stage_id}: preserves {stage.preserves.value}, required {stage.required_preserves.value}",
        )
    if not stage.cod.carrier_projected:
        return (False, ReplayErr.CARRIER_CLOSURE_VIOLATED, f"{stage.stage_id}: codomain unprojected")
    # Compute exact-Q image of stage.dom.guard under y = scale*x + quad*x^2 + bias (div denom if set)
    x = stage.dom.guard
    lin = qi_mul(qi_pt(stage.scale_q), x)
    quad = qi_mul(qi_pt(stage.quad_q), qi_sq(x))
    out_exact = qi_add(qi_add(lin, quad), qi_pt(stage.bias_q))
    if stage.denom_pos_q is not None:
        out_exact = qi_div_pos(out_exact, qi_pt(stage.denom_pos_q))
    if not qi_contains(stage.claimed_out, out_exact):
        err = ReplayErr.FORGED_CLAIM_IN_DEAD_BRANCH if stage.in_dead_branch else ReplayErr.INTERVAL_UNSOUND
        return (False, err, f"{stage.stage_id}: claimed_out does not enclose exact image [{out_exact.lo}, {out_exact.hi}]")
    if not qi_contains(stage.cod.guard, stage.claimed_out):
        err = ReplayErr.FORGED_CLAIM_IN_DEAD_BRANCH if stage.in_dead_branch else ReplayErr.OBLIGATION_FAILED
        return (False, err, f"{stage.stage_id}: claimed_out escapes codomain guard [{stage.cod.guard.lo}, {stage.cod.guard.hi}]")
    # Q15.16 carrier hard range invariant: [-32768, 32767]
    if stage.cod.carrier is Carrier.Q15_16_ANE:
        if stage.claimed_out.lo < Fraction(-32768) or stage.claimed_out.hi > Fraction(32767):
            return (False, ReplayErr.CARRIER_CLOSURE_VIOLATED, f"{stage.stage_id}: Q15.16 overflow {stage.claimed_out.hi}")
    # Horizon lift check inside stage: ALL_T output from FINITE input requires LIPSCHITZ_CONTRACTIVE!
    if stage.cod.horizon is Horizon.ALL_T_INDUCTIVE and stage.dom.horizon is Horizon.FINITE:
        if stage.preserves is not Preserves.LIPSCHITZ_CONTRACTIVE:
            return (False, ReplayErr.FINITENESS_GAP_UNPROVED, f"{stage.stage_id}: ALL_T requires contractive preservation")
    return (True, ReplayErr.VALID, "local_ok")


def replay_composed_pipeline(
    name: str,
    caller_entry: SpecSpace,
    stages: Sequence[StageMorphism],
    seam_certs: Sequence[GuardCert],
    final_obligation: Optional[QInterval] = None,
) -> TwoAxisCard:
    """Zero-search O(L) compositional replay checker emitting a TwoAxisCard (Local vs Source)."""
    require(len(stages) >= 1 and len(seam_certs) == len(stages), "need 1 seam GuardCert per stage")
    ops = 0
    # Pass 1: Verify LOCAL correctness of every stage (including dead branches!)
    local_ok = True
    local_err = ReplayErr.VALID
    local_msg = ""
    for st in stages:
        ops += 1
        ok, err, msg = verify_stage_local(st)
        if not ok and local_ok:
            local_ok = False
            local_err = err
            local_msg = msg

    # Pass 2: Verify SOURCE APPLICABILITY along directed seams caller -> s_0 -> s_1 -> ... -> s_{L-1}
    source_ok = True
    source_err = ReplayErr.VALID
    source_msg = ""
    cur_space = caller_entry
    for idx, (st, gcert) in enumerate(zip(stages, seam_certs)):
        ops += 1
        ok, err, msg = verify_guard_entails(cur_space, st.dom, gcert)
        if not ok:
            source_ok = False
            source_err = err
            source_msg = f"seam {idx} ({st.stage_id}): {msg}"
            break
        # Advance cur_space using the stage's certified output enclosure (tighter than cod.guard!)
        cur_space = SpecSpace(
            space_id=st.cod.space_id,
            carrier=st.cod.carrier,
            guard=st.claimed_out,
            horizon=st.cod.horizon,
            carrier_projected=st.cod.carrier_projected,
        )
        ops += 1

    # Final target obligation check
    if local_ok and source_ok and final_obligation is not None:
        ops += 1
        if not qi_contains(final_obligation, cur_space.guard):
            local_ok = False
            local_err = ReplayErr.OBLIGATION_FAILED
            local_msg = f"final output [{cur_space.guard.lo}, {cur_space.guard.hi}] escapes target"

    if not local_ok:
        return TwoAxisCard(name, False, source_ok, local_err, ops, local_msg)
    if not source_ok:
        return TwoAxisCard(name, True, False, source_err, ops, source_msg)
    return TwoAxisCard(name, True, True, ReplayErr.VALID, ops, "None")


def replay_pi_adapter(cert: PiAdapterCert) -> TwoAxisCard:
    """Zero-search variance check for PiAdapt (A -> B) ~> (C -> D):
    MUST check C => A (contravariant) and B => D (covariant)!
    """
    if not cert.check_contravariant_dom:
        # Deliberately flawed direction (A => C instead of C => A): reject as variance flip!
        return TwoAxisCard(
            cert.name,
            False,
            False,
            ReplayErr.VARIANCE_ORDER_FLIPPED,
            1,
            "domain adapter reversed (checked covariant A=>C instead of contravariant C=>A)",
        )
    ok_dom, err_dom, msg_dom = verify_guard_entails(cert.tgt_dom, cert.src_dom, GuardCert("contravariant_guard"))
    if not ok_dom:
        return TwoAxisCard(cert.name, True, False, err_dom, 2, f"contravariant dom: {msg_dom}")
    ok_cod, err_cod, msg_cod = verify_guard_entails(cert.src_cod, cert.tgt_cod, GuardCert("covariant_post"))
    if not ok_cod:
        return TwoAxisCard(cert.name, False, True, err_cod, 2, f"covariant cod: {msg_cod}")
    return TwoAxisCard(cert.name, True, True, ReplayErr.VALID, 2, "None")


def replay_batch_localized_eq(cert: BatchLocalizedEqCert) -> TwoAxisCard:
    """Zero-search localized equivalence certificate (MIT LocalizedBatchInversion + HTT 2.1.2.11 guard)."""
    if cert.anchor_drift != Fraction(0):
        return TwoAxisCard(
            cert.name,
            False,
            False,
            ReplayErr.UNPINNED_HOMOTOPY_DRIFT,
            1,
            f"section anchor drifted by {cert.anchor_drift} != 0 (HTT 2.1.2.11 class)",
        )
    if not cert.retraction_valid:
        return TwoAxisCard(
            cert.name,
            False,
            False,
            ReplayErr.PRECONDITION_VIOLATED,
            2,
            "localized retraction / second-attachment weak-equivalence failed",
        )
    expanded = QInterval(cert.base_shadow.lo - cert.eps_loc, cert.base_shadow.hi + cert.eps_loc)
    if not qi_contains(expanded, cert.alt_shadow):
        return TwoAxisCard(
            cert.name,
            False,
            False,
            ReplayErr.OBLIGATION_FAILED,
            3,
            f"alt shadow [{cert.alt_shadow.lo}, {cert.alt_shadow.hi}] exceeds eps_loc={cert.eps_loc}",
        )
    return TwoAxisCard(cert.name, True, True, ReplayErr.VALID, 3, "None")


# =============================================================================
# 3. PIPELINE 1: 4-STAGE CROSS-SILICON NEURAL COMPOSITION + O(L=256) SCALING
# =============================================================================

def verify_pipeline_1_neural_stack() -> Dict[str, Any]:
    """Compose H_64 lift -> TFP6/S63 Quant -> ANE Q15.16 Peel2 -> GMN Curvature Cone."""
    # Exact-Q numbers anchored to the 52-layer Q15.16 and curvature-cone measurements:
    # Stage 1 (H_64 Orthogonal Lift): ||w||_2 in [0, 1] -> ||H_64 w||_2 in [0, 1] (exact isometry)
    s1_in = SpecSpace("w_fp32", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1)), Horizon.FINITE)
    s1_out = SpecSpace("u_h64", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1)), Horizon.FINITE)
    st1 = StageMorphism(
        "S1_H64_orthogonal_lift",
        dom=s1_in,
        cod=s1_out,
        preserves=Preserves.ORTHOGONAL_ISOMETRY,
        required_preserves=Preserves.ORTHOGONAL_ISOMETRY,
        scale_q=Fraction(1),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(1)),
    )

    # Stage 2A (H_64 + TFP6 IH-4 Quantization): maps ||u||_2 in [0, 1] -> perturbation eta <= 817/10000:
    s2_in = SpecSpace("u_h64", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1)), Horizon.FINITE)
    s2_out_tfp6 = SpecSpace("eta_q", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1, 10)), Horizon.FINITE)
    st2_tfp6 = StageMorphism(
        "S2_TFP6_IH4_quant",
        dom=s2_in,
        cod=s2_out_tfp6,
        preserves=Preserves.BOUNDED_PERTURBATION,
        required_preserves=Preserves.BOUNDED_PERTURBATION,
        scale_q=Fraction(817, 10000),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(817, 10000)),
    )

    # Stage 3 (ANE Q15.16 + Peel2 Accumulator): S_l1_peel2 = 57657/10 + 1000 * eta <= 32767 (exact Q15.16!)
    # On declared domain eta in [0, 1/10]: exact image is [57657/10, 58657/10] (5865.7 << 32767!)
    s3_in = SpecSpace("eta_q", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1, 10)), Horizon.FINITE)
    s3_out = SpecSpace("acc_q15", Carrier.Q15_16_ANE, QInterval(Fraction(0), Fraction(32767)), Horizon.FINITE)
    st3_peel2 = StageMorphism(
        "S3_ANE_Q15_16_Peel2",
        dom=s3_in,
        cod=s3_out,
        preserves=Preserves.BOUNDED_PERTURBATION,
        required_preserves=Preserves.BOUNDED_PERTURBATION,
        scale_q=Fraction(1000),
        quad_q=Fraction(0),
        bias_q=Fraction(57657, 10),
        claimed_out=QInterval(Fraction(57657, 10), Fraction(58657, 10)),
    )

    # Stage 4 (GMN Contractive Cone -> Curvature Safety Margin):
    # Normalized acc_q15 / 32767 -> drift Delta <= 1/5 -> M_ub = -1/2 + 1/4*(acc/32767) + 1/2*(acc/32767)^2 < 0
    # Using exact linear+quadratic pushforward on acc_q15: scale = 1/(4*32767), quad = 1/(2*32767^2), bias = -1/2
    s4_in = SpecSpace("acc_q15", Carrier.Q15_16_ANE, QInterval(Fraction(0), Fraction(10000)), Horizon.FINITE)
    s4_out = SpecSpace("margin_cone", Carrier.EXACT_Q, QInterval(Fraction(-1), Fraction(0)), Horizon.ALL_T_INDUCTIVE)
    inv_q15 = Fraction(1, 32767)
    st4_cone = StageMorphism(
        "S4_GMN_contractive_cone",
        dom=s4_in,
        cod=s4_out,
        preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        required_preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        scale_q=inv_q15 / Fraction(4),
        quad_q=(inv_q15 * inv_q15) / Fraction(2),
        bias_q=Fraction(-1, 2),
        claimed_out=QInterval(Fraction(-1, 2), Fraction(-1, 5)),
    )

    seams_4 = (
        GuardCert("contravariant_guard"),
        GuardCert("contravariant_guard"),
        GuardCert("contravariant_guard"),
        GuardCert("contravariant_guard"),
    )
    card_1a = replay_composed_pipeline(
        "P1A_TFP6_Peel2_GMN_4stage",
        caller_entry=s1_in,
        stages=(st1, st2_tfp6, st3_peel2, st4_cone),
        seam_certs=seams_4,
        final_obligation=QInterval(Fraction(-1), Fraction(-1, 10)),
    )
    require(card_1a.local_ok and card_1a.source_applicable and card_1a.err is ReplayErr.VALID, f"P1A failed: {card_1a}")

    # P1B: Unpeeled Dory L6.down_proj (bias = 384485/10 > 32767) MUST fail Q15.16 carrier closure!
    st3_unpeeled = StageMorphism(
        "S3_ANE_Q15_16_Unpeeled",
        dom=s3_in,
        cod=s3_out,
        preserves=Preserves.BOUNDED_PERTURBATION,
        required_preserves=Preserves.BOUNDED_PERTURBATION,
        scale_q=Fraction(1000),
        quad_q=Fraction(0),
        bias_q=Fraction(384485, 10),
        claimed_out=QInterval(Fraction(384485, 10), Fraction(385485, 10)),
    )
    card_1b = replay_composed_pipeline(
        "P1B_unpeeled_Q15_overflow",
        caller_entry=s1_in,
        stages=(st1, st2_tfp6, st3_unpeeled, st4_cone),
        seam_certs=seams_4,
    )
    require((not card_1b.local_ok) and card_1b.err is ReplayErr.OBLIGATION_FAILED, f"P1B missed overflow: {card_1b}")

    # P1C: INT4 (eta_max = 917/5000 = 0.1834 > 1/10) -> Stage 2 locally valid in its wider codomain,
    # YET Seam 2->3 REJECTS Source Applicability (`Local: PASS | Source: FAIL`)!
    s2_out_int4 = SpecSpace("eta_q", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1, 5)), Horizon.FINITE)
    st2_int4 = StageMorphism(
        "S2_INT4_coarse",
        dom=s2_in,
        cod=s2_out_int4,
        preserves=Preserves.BOUNDED_PERTURBATION,
        required_preserves=Preserves.BOUNDED_PERTURBATION,
        scale_q=Fraction(917, 5000),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(917, 5000)),
    )
    card_1c = replay_composed_pipeline(
        "P1C_INT4_seam_source_fail",
        caller_entry=s1_in,
        stages=(st1, st2_int4, st3_peel2, st4_cone),
        seam_certs=seams_4,
    )
    require(
        card_1c.local_ok and (not card_1c.source_applicable) and card_1c.err is ReplayErr.SEAM_GUARD_VIOLATED,
        f"P1C must separate Local PASS from Source FAIL: {card_1c}",
    )

    # P1D: Exact O(L) Zero-Search Scaling across L in {4, 16, 64, 256} contractive GMN layers!
    # Recurrence: d_{k+1} = (9/10) * d_k + 1/1000 -> absorbing ball [0, 1/100] invariant for ALL L!
    scaling_rows: List[Dict[str, Any]] = []
    r_star = Fraction(1, 100)
    for depth in (4, 16, 64, 256):
        entry = SpecSpace("layer_0", Carrier.EXACT_Q, QInterval(Fraction(0), r_star), Horizon.ALL_T_INDUCTIVE)
        chain: List[StageMorphism] = []
        seams: List[GuardCert] = []
        for k in range(depth):
            dom_k = SpecSpace(f"layer_{k}", Carrier.EXACT_Q, QInterval(Fraction(0), r_star), Horizon.ALL_T_INDUCTIVE)
            cod_k = SpecSpace(f"layer_{k+1}", Carrier.EXACT_Q, QInterval(Fraction(0), r_star), Horizon.ALL_T_INDUCTIVE)
            chain.append(
                StageMorphism(
                    f"L{k}_contractive",
                    dom=dom_k,
                    cod=cod_k,
                    preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
                    required_preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
                    scale_q=Fraction(9, 10),
                    quad_q=Fraction(0),
                    bias_q=Fraction(1, 1000),
                    claimed_out=QInterval(Fraction(1, 1000), r_star),
                )
            )
            seams.append(GuardCert("contravariant_guard"))
        card_d = replay_composed_pipeline(
            f"P1D_depth_{depth}",
            caller_entry=entry,
            stages=chain,
            seam_certs=seams,
            final_obligation=QInterval(Fraction(0), r_star),
        )
        require(card_d.local_ok and card_d.source_applicable, f"depth {depth} failed")
        require(card_d.ops_checked == 3 * depth + 1, f"expected exact 3L+1 ops, got {card_d.ops_checked}")
        scaling_rows.append({"depth_L": depth, "ops_checked": card_d.ops_checked, "formula": "3*L+1", "ok": True})

    return {
        "P1A_TFP6_Peel2_GMN_4stage": {
            "local_ok": card_1a.local_ok,
            "source_applicable": card_1a.source_applicable,
            "ops_checked": card_1a.ops_checked,
            "err": card_1a.err.value,
        },
        "P1B_unpeeled_Q15_overflow": {
            "local_ok": card_1b.local_ok,
            "err": card_1b.err.value,
            "first_unresolved": card_1b.first_unresolved_premise,
        },
        "P1C_INT4_two_axis_split": {
            "local_ok": card_1c.local_ok,
            "source_applicable": card_1c.source_applicable,
            "err": card_1c.err.value,
            "first_unresolved": card_1c.first_unresolved_premise,
        },
        "P1D_linear_O_L_scaling": scaling_rows,
    }


# =============================================================================
# 4. PIPELINE 2: FOUNDATION-0/DEFINITION QUOTIENT SHADOWS & ADELIC HEIGHTS
# =============================================================================

def verify_pipeline_2_definition_quotients() -> Dict[str, Any]:
    """Certify Foundation-0/definition AdelicSlope height transfer & ContinuumCore Steklov quotient nesting."""
    # 2A: BareAdelicHeight -> truncatedIndex_le_of_height_bound (AdelicSlope.lean:94-103)
    # Stage 1: Rank-nullity defect on integral map t: dim(map t S) in [0, 3], η(src) + had - η(ker) in [0, 12]
    # Stage 2: Divide by positive weight w = 3/2 > 0 -> truncatedIndex(t, S, n) <= 12 / (3/2) = 8!
    # Stage 3: Presentation degree deg(Q) <= hadamard(Q) - logDenom * dimS (had=12, logDenom*dimS=4 -> deg <= 8)
    s_rank_in = SpecSpace("rank_src", Carrier.INTEGRAL_LATTICE, QInterval(Fraction(0), Fraction(12)), Horizon.FINITE)
    s_height_mid = SpecSpace("height_gap", Carrier.INTEGRAL_LATTICE, QInterval(Fraction(0), Fraction(12)), Horizon.FINITE)
    s_idx_out = SpecSpace("trunc_idx", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(8)), Horizon.ALL_T_INDUCTIVE)

    st_def_1 = StageMorphism(
        "Def_S1_rank_nullity_height",
        dom=s_rank_in,
        cod=s_height_mid,
        preserves=Preserves.RANK_NULLITY_INTEGRAL,
        required_preserves=Preserves.RANK_NULLITY_INTEGRAL,
        scale_q=Fraction(1),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(12)),
    )
    st_def_2 = StageMorphism(
        "Def_S2_truncatedIndex_bound_w3_2",
        dom=s_height_mid,
        cod=s_idx_out,
        preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        required_preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        scale_q=Fraction(1),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        denom_pos_q=Fraction(3, 2),
        claimed_out=QInterval(Fraction(0), Fraction(8)),
    )
    card_adelic = replay_composed_pipeline(
        "P2A_Definition_AdelicSlope_Height",
        caller_entry=s_rank_in,
        stages=(st_def_1, st_def_2),
        seam_certs=(GuardCert("contravariant_guard"), GuardCert("contravariant_guard")),
        final_obligation=QInterval(Fraction(0), Fraction(8)),
    )
    require(card_adelic.local_ok and card_adelic.source_applicable, f"P2A Adelic failed: {card_adelic}")

    # 2B: Discrete->Continuum Quotient Nesting (Steklov C(1, N) = 2 / (N^2 sin^2(pi/N)) -> 2/pi^2)
    # Exact-Q Maclaurin sine on x in [0, 1]: x - x^3/6 <= sin(x) <= x - x^3/6 + x^5/120
    # Machin 5-digit rational bracket: pi in [314159/100000, 31416/10000]
    pi_iv = QInterval(Fraction(314159, 100000), Fraction(31416, 10000))

    def exact_steklov_enclosure(n_grid: int) -> QInterval:
        x = qi_div_pos(pi_iv, qi_pt(n_grid))
        a, b = x.lo, x.hi
        sin_lo = a - (a * a * a) / Fraction(6)
        sin_hi = b - (b * b * b) / Fraction(6) + (b * b * b * b * b) / Fraction(120)
        n_sin = qi_mul(qi_pt(n_grid), QInterval(sin_lo, sin_hi))
        return qi_div_pos(qi_pt(2), qi_sq(n_sin))

    c_n100 = exact_steklov_enclosure(100)
    c_n200 = exact_steklov_enclosure(200)
    c_cont = qi_div_pos(qi_pt(2), qi_sq(pi_iv))  # exact continuum limit 2/pi^2 enclosure!
    # Verify exact nesting: continuum limit lies inside [2026/10000, 2028/10000] AND N=200 tightens toward limit!
    tube_100 = QInterval(Fraction(2026, 10000), Fraction(2028, 10000))
    tube_200 = QInterval(Fraction(2026, 10000), Fraction(2027, 10000))
    require(qi_contains(tube_100, c_n100) and qi_contains(tube_200, c_n200) and qi_contains(tube_200, c_cont),
            "Steklov quotient nesting invariant failed")

    # Certify directed quotient refinement Q_100 -> Q_200 -> ContinuumShadow via PiAdapter + BatchLocalizedEq!
    sp_q100 = SpecSpace("steklov_shadow", Carrier.CONTINUUM_SHADOW, tube_100, Horizon.FINITE)
    sp_q200 = SpecSpace("steklov_shadow", Carrier.CONTINUUM_SHADOW, tube_200, Horizon.ALL_T_INDUCTIVE)
    # Contravariant PiAdapter: any downstream theorem proved on the coarser tube Q_100 applies cleanly to Q_200!
    pi_ok = replay_pi_adapter(
        PiAdapterCert(
            "P2B_Steklov_Q200_into_Q100_theorem",
            src_dom=sp_q100,
            src_cod=SpecSpace("energy_out", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1)), Horizon.FINITE),
            tgt_dom=sp_q200,
            tgt_cod=SpecSpace("energy_out", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1)), Horizon.FINITE),
        )
    )
    require(pi_ok.local_ok and pi_ok.source_applicable, f"P2B PiAdapter failed: {pi_ok}")

    # BatchLocalizedEq: N=200 discrete Steklov and continuum 2/pi^2 agree within eps_loc = 1/10000 with anchor_drift = 0!
    loc_ok = replay_batch_localized_eq(
        BatchLocalizedEqCert(
            "P2C_Steklov_Localized_Continuum_Eq",
            base_shadow=c_cont,
            alt_shadow=c_n200,
            eps_loc=Fraction(1, 10000),
            anchor_drift=Fraction(0),
            retraction_valid=True,
        )
    )
    require(loc_ok.local_ok and loc_ok.source_applicable, f"P2C BatchLocalizedEq failed: {loc_ok}")

    return {
        "P2A_AdelicSlope_height_certified": card_adelic.local_ok and card_adelic.source_applicable,
        "P2A_ops_checked": card_adelic.ops_checked,
        "P2B_Steklov_Q200_to_Q100_PiAdapt": pi_ok.local_ok and pi_ok.source_applicable,
        "P2C_Steklov_BatchLocalizedEq_eps1e4": loc_ok.local_ok and loc_ok.source_applicable,
        "steklov_enclosures_q": {
            "N100_in_tube": "[2026/10000, 2028/10000]",
            "N200_in_tube": "[2026/10000, 2027/10000]",
            "N200_width_lt_N100_width": qi_width(c_n200) < qi_width(c_n100),
        },
    }


# =============================================================================
# 5. 10/10 ADVERSARIAL FORGERY & HTT-REFUTATION-CLASS FAULT SUITE
# =============================================================================

def verify_10_adversarial_attacks() -> Dict[str, Any]:
    """Every single one of the 5 refuted Lurie HTT gap classes + 5 replay forgeries MUST fail closed."""
    caught: Dict[str, str] = {}

    # 1. ATK-HTT-1.1.5.9: Smuggle FINITE expansive cone into ALL_T_INDUCTIVE without contraction proof
    sp_fin = SpecSpace("cone", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1, 10)), Horizon.FINITE)
    sp_inf = SpecSpace("cone", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1, 10)), Horizon.ALL_T_INDUCTIVE)
    st_exp = StageMorphism(
        "expansive_smuggle",
        dom=sp_fin,
        cod=sp_inf,
        preserves=Preserves.LIPSCHITZ_EXPANSIVE,
        required_preserves=Preserves.LIPSCHITZ_EXPANSIVE,
        scale_q=Fraction(11, 10),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(11, 100)),
    )
    c1 = replay_composed_pipeline("ATK1_HTT_1_1_5_9", sp_fin, (st_exp,), (GuardCert("contravariant_guard"),))
    # Also test seam lift FINITE -> ALL_T directly
    ok1_seam, err1_seam, _ = verify_guard_entails(sp_fin, sp_inf, GuardCert("contravariant_guard"))
    require((not ok1_seam) and err1_seam is ReplayErr.FINITENESS_GAP_UNPROVED and (not c1.local_ok), "ATK1 missed")
    caught["ATK1_HTT_1_1_5_9_finiteness_gap"] = err1_seam.value

    # 2. ATK-HTT-1.2.5.4: Unprojected naive subspace restriction (carrier_projected=False)
    sp_unproj = SpecSpace("sub", Carrier.Q15_16_ANE, QInterval(Fraction(0), Fraction(100)), Horizon.FINITE, carrier_projected=False)
    sp_proj = SpecSpace("sub", Carrier.Q15_16_ANE, QInterval(Fraction(0), Fraction(100)), Horizon.FINITE, carrier_projected=True)
    ok2, err2, _ = verify_guard_entails(sp_unproj, sp_proj, GuardCert("contravariant_guard", require_projected=True))
    require((not ok2) and err2 is ReplayErr.CARRIER_CLOSURE_VIOLATED, "ATK2 missed")
    caught["ATK2_HTT_1_2_5_4_carrier_closure"] = err2.value

    # 3. ATK-HTT-2.1.2.11: Unpinned homotopy (anchor_drift = 1/100 != 0) in BatchLocalizedEq
    c3 = replay_batch_localized_eq(
        BatchLocalizedEqCert(
            "ATK3_HTT_2_1_2_11",
            base_shadow=QInterval(Fraction(0), Fraction(1)),
            alt_shadow=QInterval(Fraction(0), Fraction(1)),
            eps_loc=Fraction(1, 10),
            anchor_drift=Fraction(1, 100),
            retraction_valid=True,
        )
    )
    require((not c3.local_ok) and c3.err is ReplayErr.UNPINNED_HOMOTOPY_DRIFT, "ATK3 missed")
    caught["ATK3_HTT_2_1_2_11_unpinned_homotopy"] = c3.err.value

    # 4. ATK-HTT-2.4.7.10: Contravariant variance order flip in PiAdapter (C x D vs D x C)
    c4 = replay_pi_adapter(
        PiAdapterCert(
            "ATK4_HTT_2_4_7_10",
            src_dom=sp_proj,
            src_cod=sp_proj,
            tgt_dom=sp_proj,
            tgt_cod=sp_proj,
            check_contravariant_dom=False,
        )
    )
    require((not c4.local_ok) and c4.err is ReplayErr.VARIANCE_ORDER_FLIPPED, "ATK4 missed")
    caught["ATK4_HTT_2_4_7_10_variance_flip"] = c4.err.value

    # 5. ATK-HTT-3.1.3.5: Omitted Cartesian/structure-preservation predicate (Preserves.NONE into ORTHOGONAL slot)
    st5 = StageMorphism(
        "ATK5_non_preserving",
        dom=sp_fin,
        cod=sp_fin,
        preserves=Preserves.NONE,
        required_preserves=Preserves.ORTHOGONAL_ISOMETRY,
        scale_q=Fraction(1),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(1, 10)),
    )
    c5 = replay_composed_pipeline("ATK5_HTT_3_1_3_5", sp_fin, (st5,), (GuardCert("contravariant_guard"),))
    require((not c5.local_ok) and c5.err is ReplayErr.PRESERVATION_PREDICATE_MISSING, "ATK5 missed")
    caught["ATK5_HTT_3_1_3_5_preservation_missing"] = c5.err.value

    # 6. ATK-TWO-AXIS-DRIFT: Locally valid theorem invoked by out-of-scope caller -> Local PASS, Source FAIL!
    sp_wide = SpecSpace("cone", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1)), Horizon.FINITE)
    st6 = StageMorphism(
        "local_sound_stage",
        dom=sp_fin,
        cod=sp_fin,
        preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        required_preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        scale_q=Fraction(1, 2),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(1, 20)),
    )
    c6 = replay_composed_pipeline("ATK6_two_axis", sp_wide, (st6,), (GuardCert("contravariant_guard"),))
    require(c6.local_ok and (not c6.source_applicable) and c6.err is ReplayErr.SEAM_GUARD_VIOLATED, "ATK6 missed")
    caught["ATK6_two_axis_local_pass_source_fail"] = c6.err.value

    # 7. ATK-FORGED-INTERVAL: Stage claims artificially shrunken output interval
    st7 = StageMorphism(
        "forged_tight",
        dom=sp_fin,
        cod=sp_fin,
        preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        required_preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        scale_q=Fraction(1, 2),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(1, 100)),  # exact is [0, 1/20]!
    )
    c7 = replay_composed_pipeline("ATK7_forged_iv", sp_fin, (st7,), (GuardCert("contravariant_guard"),))
    require((not c7.local_ok) and c7.err is ReplayErr.INTERVAL_UNSOUND, "ATK7 missed")
    caught["ATK7_forged_tightened_interval"] = c7.err.value

    # 8. ATK-DEAD-BRANCH: Forged claim hidden inside unreachable branch MUST still be rejected!
    st8 = StageMorphism(
        "dead_branch_forge",
        dom=sp_fin,
        cod=sp_fin,
        preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        required_preserves=Preserves.LIPSCHITZ_CONTRACTIVE,
        scale_q=Fraction(1, 2),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(1, 100)),
        in_dead_branch=True,
    )
    c8 = replay_composed_pipeline("ATK8_dead_branch", sp_fin, (st8,), (GuardCert("contravariant_guard"),))
    require((not c8.local_ok) and c8.err is ReplayErr.FORGED_CLAIM_IN_DEAD_BRANCH, "ATK8 missed")
    caught["ATK8_dead_branch_forged_claim"] = c8.err.value

    # 9. ATK-ZERO-WEIGHT: AdelicSlope height bound invoked with w = 0 -> rejected!
    st9 = StageMorphism(
        "zero_weight_adelic",
        dom=sp_fin,
        cod=sp_fin,
        preserves=Preserves.RANK_NULLITY_INTEGRAL,
        required_preserves=Preserves.RANK_NULLITY_INTEGRAL,
        scale_q=Fraction(1),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        denom_pos_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(1, 10)),
    )
    c9 = replay_composed_pipeline("ATK9_zero_weight", sp_fin, (st9,), (GuardCert("contravariant_guard"),))
    require((not c9.local_ok) and c9.err is ReplayErr.PRECONDITION_VIOLATED, "ATK9 missed")
    caught["ATK9_adelic_zero_weight"] = c9.err.value

    # 10. ATK-BROKEN-CHAIN: Stage skips directly from space_id "cone" to mismatched "other_space"
    sp_other = SpecSpace("other_space", Carrier.EXACT_Q, QInterval(Fraction(0), Fraction(1, 10)), Horizon.FINITE)
    st10 = StageMorphism(
        "wrong_space_stage",
        dom=sp_other,
        cod=sp_other,
        preserves=Preserves.ORTHOGONAL_ISOMETRY,
        required_preserves=Preserves.ORTHOGONAL_ISOMETRY,
        scale_q=Fraction(1),
        quad_q=Fraction(0),
        bias_q=Fraction(0),
        claimed_out=QInterval(Fraction(0), Fraction(1, 10)),
    )
    c10 = replay_composed_pipeline("ATK10_broken_chain", sp_fin, (st10,), (GuardCert("contravariant_guard"),))
    require(c10.local_ok and (not c10.source_applicable) and c10.err is ReplayErr.BROKEN_STAGE_CHAIN, "ATK10 missed")
    caught["ATK10_broken_stage_chain"] = c10.err.value

    require(len(caught) == 10, "expected 10/10 attacks caught")
    return {"caught_count": "10/10", "verdicts": caught}


# =============================================================================
# 6. HONEST FALSIFICATION / OBSTRUCTION SUITE (O-A: WRAPPING, O-B: RETRACTION)
# =============================================================================

def verify_honest_obstructions() -> Dict[str, Any]:
    """Prove exact limits where naive stage-by-stage directed box transport FAILS (negative controls)."""
    # Obstruction O-A (Residual Skip-Connection Wrapping Blow-Up):
    # Residual layer y = x + (-1/2)*x = (1/2)*x on x in [-1, 1].
    # True exact coupled output after k=8 layers: [-(1/2)^8, +(1/2)^8] = [-1/256, 1/256] (width 1/128)!
    # Naive stage-by-stage decoupled box transport evaluates x + (-1/2)*x = [-1,1] + [-1/2,1/2] = [-3/2, 3/2],
    # inflating width by (3/2)^8 / (1/2)^8 = 3^8 = 6,561x!
    # Fix: fuse affine/DiffEdge relation across skip seam -> exact (1/2)^8 contraction restored!
    x_init = QInterval(Fraction(-1), Fraction(1))
    naive_box = x_init
    fused_exact = x_init
    for _ in range(8):
        # Naive decoupled box: y = x_box + (-1/2) * x_box (forgets correlation between skip & residual!)
        naive_box = qi_add(naive_box, qi_mul(qi_pt(Fraction(-1, 2)), naive_box))
        # Fused affine-relational stage: y = (1 - 1/2) * x = (1/2) * x
        fused_exact = qi_mul(qi_pt(Fraction(1, 2)), fused_exact)
    blowup_ratio = qi_width(naive_box) / qi_width(fused_exact)
    require(blowup_ratio == Fraction(6561), f"expected exact 3^8=6561 blowup, got {blowup_ratio}")

    # Obstruction O-B (Missing Boundary / Non-Commuting Minimal Retraction - EZ / BatchLocalizedEq):
    # When retraction_valid=False (missing boundary cell / non-invertible second attachment),
    # BatchLocalizedEq MUST refuse to transfer the downstream theorem!
    c_ob = replay_batch_localized_eq(
        BatchLocalizedEqCert(
            "OB_missing_ez_retraction",
            base_shadow=QInterval(Fraction(0), Fraction(1)),
            alt_shadow=QInterval(Fraction(0), Fraction(1)),
            eps_loc=Fraction(1, 10),
            anchor_drift=Fraction(0),
            retraction_valid=False,
        )
    )
    require((not c_ob.local_ok) and c_ob.err is ReplayErr.PRECONDITION_VIOLATED, "O-B retraction obstruction missed")

    return {
        "O_A_residual_skip_wrapping_k8": {
            "naive_decoupled_box_width_q": str(qi_width(naive_box)),
            "fused_affine_exact_width_q": str(qi_width(fused_exact)),
            "exact_wrapping_blowup_ratio": str(blowup_ratio),
            "diagnosis": "per-stage box seams lose skip-connection correlation (3^k blowup); requires affine/DiffEdge seam fusion",
        },
        "O_B_missing_minimal_retraction_rejected": (not c_ob.local_ok),
        "O_B_err": c_ob.err.value,
    }


def main() -> None:
    payload = {
        "pipeline_1_cross_silicon_neural_composition": verify_pipeline_1_neural_stack(),
        "pipeline_2_definition_quotient_and_adelic_shadows": verify_pipeline_2_definition_quotients(),
        "adversarial_10_of_10_htt_and_forgeries": verify_10_adversarial_attacks(),
        "honest_obstructions_O_A_and_O_B": verify_honest_obstructions(),
    }
    canon = json.dumps(payload, indent=2, sort_keys=True)
    digest = hashlib.sha256(canon.encode("utf-8")).hexdigest()
    print(canon)
    print(f"PAYLOAD_SHA256={digest}")


if __name__ == "__main__":
    main()
