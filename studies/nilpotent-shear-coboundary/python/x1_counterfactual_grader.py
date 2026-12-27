#!/usr/bin/env python3
"""Trusted exact-X1 grades. Nanbeige acquisition is PENDING_LIVE_SILICON_RUN."""

from __future__ import annotations

import argparse
from fractions import Fraction
import hashlib
from itertools import product
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
# Isolated Python does not add the directory of the entry script.
sys.path.insert(0, str(HERE))
from x1_exact_verifier import (
    Claim, ErrorCode as Code, ONE, Q, ROLLOUT_DOMAIN, SPATIAL_SHA, ZERO,
    VerificationError, add, bind_claim, check_spatial_witness, eye, exact, fields,
    json_bytes, mode_check, mode_infer, mul, neg, no_floats, power, read_json,
    require, scale, sha, table, thue_morse, verify_exact, walsh_shear, zeros,
)

HARNESS = HERE / "vendor"
sys.path.insert(0, str(HARNESS))
import counterfactual_harness as harness

ALGEBRA_REQUIRED = ("conjugate_basis_GL", "sign_sequence_cyclic_shift",
                    "global_sign_negation", "error_amplitude_scaling")
LIVE_REQUIRED = ("batch_permutation", "channel_pair_permutation", "gain_units_inverse_decode")
GATES = ("decoy_collapse", "equivariance", "positive_control", "frame_parity")
PENDING = "PENDING_LIVE_SILICON_RUN"
EPS, CHANCE, RATIO, CHANCE_MARGIN = Q(1, 20), Q(1, 2), Q(1, 5), Q(1, 32)
REVISION = "1839e48bbb22c1991b1b7ff53122a26d981fc82d"
MODEL = "Nanbeige4.3-3B"
LAYER = "model.layers.21.mlp.down_proj.weight"
EXPECTED_SYNTHETIC = 21600


PINNED_HARNESS_DIGESTS = {
    "counterfactual_harness/__init__.py": "2595cdbd941fa1d191ee408e3d1a85e3c1916f6dc08dd6f894b22b9a0621dbb1",
    "counterfactual_harness/__main__.py": "02b98e10eb345412a62def3e9b692e7f9a5f7079005effec5a3db986ec359e80",
    "counterfactual_harness/atif.py": "1ed7386066b97f5e9137e5a5c0bb073a75501dd6a8e3e35ef787303735bf64b0",
    "counterfactual_harness/cli.py": "7facbedfaaf050adfc26129c6268b046e8e275eca8d79ec8a1de047b70eaed5d",
    "counterfactual_harness/core.py": "4180e2d0267758d22a83051a373b785301ee77bf2fc3257d3facc8a05e45cb8a",
    "counterfactual_harness/gates.py": "d80f751180467fa43bb89ee1080bf32c1f3198518365894905f0d67e28bf011d",
    "counterfactual_harness/perturb.py": "ea345c7cc5b16719ea3a7470338837628a5e7f47f495127bb8523c63ec1d3604",
    "counterfactual_harness/prereq_dag.py": "af7e21443e2cc61d67271412d86a58e415d3f4695e84e37a929a6b27444b5bcd",
    "counterfactual_harness/sandbox.py": "20872ac1261791eaa412466b9e80b46da4608bf46b1d1c4f946d568a43f1fbfb",
    "counterfactual_harness/selftest.py": "b8ed24f13f413e733971c776adba28dffe84902250488cf65973af8bf7f5b18a",
}
ALGEBRA_SLICE_IDS = ("r2_exact_reset", "r3_exact_reset", "r4_exact_reset",
                     "r5_exact_reset", "shared_vs_independent")


def verify_pinned_harness(peers=None):
    if peers is None:
        package = HARNESS / "counterfactual_harness"
        require(Path(harness.__file__).resolve().parent == package.resolve(),
                "wrong harness import", Code.HELPER_DIGEST_DRIFT)
        peers = {"counterfactual_harness/" + path.name: sha(path.read_bytes())
                 for path in sorted(package.glob("*.py"))}
    require(peers == PINNED_HARNESS_DIGESTS,
            "vendored counterfactual_harness digest mismatch", Code.HELPER_DIGEST_DRIFT)
    return peers


def grader_dependencies():
    # Include and pin the actual package imported by the CLI and all local submodules.
    peers = verify_pinned_harness()
    return peers | {"x1_exact_verifier.py": sha((HERE / "x1_exact_verifier.py").read_bytes()),
                    "x1_counterfactual_grader.py": sha(Path(__file__).read_bytes())}


def rate(hits, total):
    require(type(total) is int and total > 0, "empty scoring denominator", Code.DROPPED_FRAME)
    return Q(hits, total)


def verdict(slices, real, decoy, perturbations, required, control, expected, actual, *, chance=ZERO):
    return {
        "schema": "counterfactual_harness.verdict.v1", "eps": EPS,
        "slices": [{"id": name, "raw": score, "nop_floor": chance, "physical_ceiling": ONE}
                   for name, score in slices.items()],
        "gates": {
            "decoy_collapse": {"real_score": real, "decoy_score": decoy, "max_decoy_ratio": RATIO,
                               "chance": chance},
            "equivariance": {"base_score": real, "perturbed_scores": perturbations,
                             "required": list(required), "max_drop": ZERO},
            "positive_control": {"control_score": control, "min_control": ONE},
            "frame_parity": {"expected_count": expected, "actual_count": actual},
        },
    }


def grade_algebra_payload(payload):
    """Replay the trusted verdict wire and pin each individual gate failure."""
    verify_pinned_harness()
    no_floats(payload)
    slice_ids = tuple(item.get("id") for item in payload.get("slices", ()))
    require(slice_ids == ALGEBRA_SLICE_IDS, "algebraic slice inventory changed", Code.DROPPED_FRAME)
    report = harness.grade_verdict(payload)
    gates = payload["gates"]
    eq = gates["equivariance"]
    require(eq.get("required") == list(ALGEBRA_REQUIRED)
            and set(ALGEBRA_REQUIRED) <= eq["perturbed_scores"].keys(),
            "all four nontrivial perturbations are mandatory", Code.MISSING_EQUIVARIANCE_PERTURB)
    require(exact(eq["max_drop"]) == 0, "max_drop must be zero", Code.VACUOUS_MAX_DROP)
    real_score = exact(gates["decoy_collapse"]["real_score"])
    require(ZERO <= real_score <= ONE, "real_score outside [0, 1]", Code.DECOY_SURVIVED)
    require(exact(gates["decoy_collapse"]["max_decoy_ratio"]) == RATIO
            and exact(gates["decoy_collapse"].get("chance", 0)) == ZERO,
            "algebraic collapse thresholds changed", Code.DECOY_SURVIVED)
    require(exact(gates["positive_control"]["min_control"]) == ONE,
            "algebraic positive-control floor changed", Code.BAD_POSITIVE_CONTROL)
    require(gates["frame_parity"]["expected_count"] == EXPECTED_SYNTHETIC,
            "algebraic expected frame count changed", Code.DROPPED_FRAME)
    require(exact(payload.get("eps", EPS)) == EPS, "geomean smoothing changed")
    gate_codes = (Code.DECOY_SURVIVED, Code.BAD_EQUIVARIANCE, Code.BAD_POSITIVE_CONTROL, Code.DROPPED_FRAME)
    for gate, code in zip(GATES, gate_codes):
        require(report["gates"][gate]["passed"], report["gates"][gate]["detail"], code)
    return report


def theorem_predicate(w, e, signs):
    """Exact criterion using the binomial moments of the supplied word."""
    from math import comb

    n = len(w)
    zero = zeros(n)
    if mul(e, w) != zero or mul(e, e) != zero:
        return False
    chain = e
    for k in range(n):
        if chain == zero:
            return True
        if sum(sign * comb(j, k) for j, sign in enumerate(signs)):
            return False
        chain = mul(w, chain)
    return chain == zero


def int_eye(n):
    return tuple(tuple(int(i == j) for j in range(n)) for i in range(n))


def int_mul(left, right):
    columns = tuple(zip(*right))
    return tuple(tuple(sum(a * b for a, b in zip(row, col)) for col in columns) for row in left)


def int_difference(a, b):
    return tuple(tuple(x - y for x, y in zip(l, r)) for l, r in zip(a, b))


def upper_oracle(w, e, signs):
    """Independent ordered-product oracle for strict upper-triangular integer inputs.

    Each phase defect is polynomial in the period count, of degree <= n-1:
    both monodromies are upper unitriangular. n equal values imply constancy.
    """
    n = len(w)
    identity = int_eye(n)
    a = tuple(tuple(x + y for x, y in zip(row, wr)) for row, wr in zip(identity, w))
    steps = {sign: tuple(tuple(x + sign * y for x, y in zip(row, er))
                         for row, er in zip(a, e)) for sign in (-1, 1)}
    prefix = [identity]
    base = [identity]
    for sign in signs:
        prefix.append(int_mul(steps[sign], prefix[-1]))
        base.append(int_mul(a, base[-1]))
    reference = tuple(int_difference(x, y) for x, y in zip(prefix[:-1], base[:-1]))
    actual, nominal = identity, identity
    for _ in range(1, n):
        actual, nominal = int_mul(prefix[-1], actual), int_mul(base[-1], nominal)
        for j in range(len(signs)):
            if int_difference(int_mul(prefix[j], actual), int_mul(base[j], nominal)) != reference[j]:
                return False
    return True


def exhaustive_frames():
    positions = tuple((i, j) for i in range(4) for j in range(i + 1, 4))
    h_codes = (1, -1, 1, -1)
    words = tuple(tuple(product((-1, 1), repeat=p)) for p in range(1, 5))
    expected = {(values, p, index) for values in product((-1, 0, 1), repeat=6)
                if any(value and h_codes[i] != h_codes[j] for value, (i, j) in zip(values, positions))
                for p, signs in enumerate(words, 1) for index in range(len(signs))}
    require(len(expected) == EXPECTED_SYNTHETIC, "wrong locked synthetic frame set", Code.DROPPED_FRAME)
    checked, predicted_positive = set(), 0
    for values in product((-1, 0, 1), repeat=len(positions)):
        w, e = [[0] * 4 for _ in range(4)], [[0] * 4 for _ in range(4)]
        for (i, j), entry in zip(positions, values):
            target = w if h_codes[i] == h_codes[j] else e
            target[i][j] = entry
        if not any(map(any, e)):
            continue
        wq, eq = (tuple(tuple(map(Q, row)) for row in matrix) for matrix in (w, e))
        for p, signs_at_p in enumerate(words, 1):
            for index, signs in enumerate(signs_at_p):
                key = (values, p, index)
                expect = theorem_predicate(wq, eq, signs)
                require(expect == upper_oracle(w, e, signs), "independent periodicity oracle disagrees")
                require(key in expected and key not in checked, "invalid or duplicate frame", Code.DROPPED_FRAME)
                checked.add(key)
                predicted_positive += int(expect)
    require(checked == expected and 0 < predicted_positive < len(expected), "incomplete synthetic coverage",
            Code.DROPPED_FRAME)
    return len(checked), predicted_positive


def _decoys():
    w, e, _ = walsh_shear(3)
    equiv_w = ((0, 0, 0, 0), (0, 0, 0, 1), (0, 0, 0, 0), (0, 0, 0, 0))
    equiv_e = ((0, 1, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0))
    square_e = ((0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 0), (0, 0, 0, 0))
    cases = {"wrong_multiplicity": (w, e, thue_morse(2)),
             "nonzero_EW": (equiv_w, equiv_e, thue_morse(2)),
             "nonzero_E2": (int_difference(int_eye(4), int_eye(4)), square_e, thue_morse(2)),
             "naive_alternation": (w, e, (1, -1) * 4)}
    scores = {}
    for name, (a, perturb, word) in cases.items():
        zero = zeros(len(a))
        # Compute the real ordered reset as well as the acceptance criterion.
        nominal = add(eye(len(a)), a)
        actual = eye(len(a))
        for sign in word:
            actual = mul(add(nominal, perturb, sign), actual)
        ap = power(nominal, len(word))
        first = add(nominal, perturb, word[0])
        require(actual != ap or add(mul(first, actual), mul(nominal, ap), -1)
                != scale(perturb, word[0]), f"decoy {name} survived reset and phase replay",
                Code.DECOY_SURVIVED)
        scores[name] = Q(int(theorem_predicate(a, perturb, word)))
        if name == "nonzero_EW":
            require(mul(perturb, a) != zero and mul(perturb, perturb) == zero, "wrong EW decoy")
        if name == "nonzero_E2":
            require(mul(perturb, a) == zero and mul(perturb, perturb) != zero, "wrong E2 decoy")
    return scores


def _equivariance(w, e, h, base):
    n, p, signs = len(w), len(base.sigma), base.sigma
    # G = I + 3/2 * e_(n,1); the elementary shear has a rational inverse.
    shear = table(n, lambda i, j: Q(3, 2) if (i, j) == (n - 1, 0) else 0)
    g, gi = add(eye(n), shear), add(eye(n), shear, -1)
    require(mul(g, gi) == eye(n), "singular basis perturbation")
    conjugate = lambda m: mul(mul(g, m), gi)
    undo = lambda m: mul(mul(gi, m), g)
    args = tuple(map(conjugate, (w, e, h)))
    require(json_bytes(args) != json_bytes((w, e, h)), "basis perturbation did not change bytes",
            Code.BAD_EQUIVARIANCE)
    replay = mode_check(mode_infer(*args, p, sigma=signs))
    values = {ALGEBRA_REQUIRED[0]: tuple(map(undo, replay.defects)) == base.defects}

    shifted = signs[1:] + signs[:1]
    require(shifted != signs, "trivial phase perturbation", Code.BAD_EQUIVARIANCE)
    # A bare rotation can lose moment cancellation at the original
    # identity start. Transport the initial state by U_1, then undo phase.
    a, identity = add(eye(n), w), eye(n)
    entering = add(identity, base.defects[1])
    product_at_phase = entering
    nominal = identity
    defects = [add(entering, identity, -1)]
    for sign in shifted:
        product_at_phase = mul(add(a, e, sign), product_at_phase)
        nominal = mul(a, nominal)
        defects.append(add(product_at_phase, nominal, -1))
    expected = tuple(base.defects[(t + 1) % p] for t in range(p + 1))
    values[ALGEBRA_REQUIRED[1]] = (tuple(defects) == expected
                                   and product_at_phase == mul(entering, nominal))

    flipped = tuple(-s for s in signs)
    require(flipped != signs, "trivial global sign perturbation", Code.BAD_EQUIVARIANCE)
    replay = mode_check(mode_infer(w, e, h, p, sigma=flipped))
    values[ALGEBRA_REQUIRED[2]] = tuple(map(neg, replay.defects)) == base.defects

    amplitude = Q(5, 3)
    changed = scale(e, amplitude)
    require(changed != e, "trivial amplitude perturbation", Code.BAD_EQUIVARIANCE)
    replay = mode_check(mode_infer(w, changed, h, p, sigma=signs))
    values[ALGEBRA_REQUIRED[3]] = tuple(scale(f, ONE / amplitude) for f in replay.defects) == base.defects
    return values


def run_algebra():
    offline = verify_exact()
    frames, positives = exhaustive_frames()
    decoys = _decoys()
    controls = []
    perturbations = {name: 0 for name in ALGEBRA_REQUIRED}
    for r in range(2, 6):
        w, e, h = walsh_shear(r)
        signs = thue_morse(r)
        base = mode_check(mode_infer(w, e, h, len(signs), rounded=True))
        controls.append(theorem_predicate(w, e, signs) and base.defects[-1] == zeros(len(w)))
        for name, passed in _equivariance(w, e, h, base).items():
            perturbations[name] += int(passed)
    control = rate(sum(controls), 4)
    slices = {f"r{r}_exact_reset": Q(passed) for r, passed in zip(range(2, 6), controls)}
    slices["shared_vs_independent"] = rate(sum(
        exact(z["shared_peak"]) < exact(z["independent_radius"]) for z in offline["zonotopes"]), 4)
    payload = verdict(slices, control, max(decoys.values()),
                      {name: rate(count, 4) for name, count in perturbations.items()},
                      ALGEBRA_REQUIRED, control, EXPECTED_SYNTHETIC, frames)
    report = grade_algebra_payload(payload)
    return payload, {"offline": offline, "harness": report, "suite_frames": frames,
                     "suite_positive_frames": positives, "decoy_scores": decoys,
                     "equivariance_replays": sum(perturbations.values()), "positive_controls": sum(controls),
                     "verdict_sha256": sha(json_bytes(payload)), "helpers": grader_dependencies()}


# Locked acquisition contract. Raw bytes from the capture process provide
# measurements and trace linkage. The independent pre-run lock provides the
# evaluation population, selector, plan, and parent artifact digests.
LOCK_SCHEMA = "x1.nanbeige_preregistration.v1"
PRIMARY_ARMS = ("sequential_ptq", "activation_gram_feedback", "tang_kron", "fixed_gain",
                "largest_safe_gain", "randomized_order", "joint_order_disabled", "rotated_ptq")
SLICES = ("low_margin_order_acc", "high_margin_order_acc", "target")
ARTIFACTS = ("weights", "calibration_gram", "rmsnorm_eps", "v022_rounding", "peel4_indices",
             "codebooks", "masks", "scales", "graph", "calibration_split", "scale_split")
NULL_FAMILIES = ("broken_prefix_and_labels", "spectrum_preserving_scramble")
SEEDS = {NULL_FAMILIES[0]: "X1-Nanbeige-B-null-v1-prefix",
         NULL_FAMILIES[1]: "X1-Nanbeige-B-null-v1-spectrum"}
METRIC_SPEC = {"metric": "paired_order_accuracy",
               "comparators": "KL<=9/10,drift<=2/3,steer>=19/20,selector>=3/5,Holm<1/100",
               "passes": [[1, 2], [2, 1]], "frame_count": 4608}
INPUT_CONFIG = {"model": MODEL, "revision": REVISION, "layer": LAYER, "shape": [3072, 10752],
                "quantizer": "LUT4-g64-Peel4", "carrier": "V022-Q15.16-RNA",
                "rank_cap": 8, "calls_per_order": 2}


def _identifier(value):
    return type(value) is str and bool(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.:-]{0,127}", value))


def _hex_digest(value):
    return type(value) is str and bool(re.fullmatch("[0-9a-f]{64}", value))


def _wire_blob(value):
    require(type(value) is str and len(value) > 0 and len(value) % 2 == 0
            and bool(re.fullmatch("[0-9a-f]+", value)), "invalid capture bytes", Code.BAD_ROLLOUT)
    return bytes.fromhex(value)


def _packet(value):
    if isinstance(value, (str, bytes)):
        return read_json(value)
    no_floats(value)
    return value


def _text_q(value):
    require(type(value) is str, "measurements must be rational strings", Code.BAD_ROLLOUT)
    return exact(value)


def _vector(value, size):
    require(type(value) is list and len(value) == size, "wrong feature width", Code.BAD_ROLLOUT)
    return tuple(map(_text_q, value))


def _bounds(value):
    lo, hi = _vector(value, 2)
    require(0 <= lo <= hi, "invalid nonnegative KL enclosure", Code.BAD_ROLLOUT)
    return lo, hi


def _order_sign(value):
    return int(value > 0) - int(value < 0)


def order_credit(prediction, label) -> Fraction:
    return CHANCE if prediction == 0 or label == 0 else Q(int(prediction == label))


def _mean(values):
    values = tuple(values)
    return rate(sum(values, ZERO), len(values))


def exact_sign_flip(deltas) -> Fraction:
    """Upper-tail paired exact test over all 4096 signs, including ties.

    For lower interval endpoints this also bounds the p-value from above:
    a flip can reach the observed statistic only if its flipped-subset
    sum of actual differences is <= 0.
    """
    require(len(deltas) == 12, "exact sign-flip requires 12 independent blocks", Code.HOLM_KILL)
    sums = [ZERO]
    for delta in deltas:
        delta = exact(delta)
        sums += [value + delta for value in sums]
    return rate(sum(value <= 0 for value in sums), 4096)


def holm(pvalues, alpha=Q(1, 100)):
    require(bool(pvalues), "Holm family must contain controls", Code.HOLM_KILL)
    ordered = sorted(pvalues, key=lambda name: (pvalues[name], name))
    report, running, rejecting = {}, ZERO, True
    for index, name in enumerate(ordered):
        p = pvalues[name]
        remaining = len(ordered) - index
        running = min(ONE, max(running, p * remaining))
        rejecting = rejecting and p < alpha / remaining
        report[name] = {"p": str(p), "holm_p": str(running), "passed": rejecting}
    return report


def _frame_ids():
    return tuple(f"b{block:02d}:{group}:{i:03d}" for block in range(12)
                 for group in ("low", "high", "target") for i in range(128))


def _index(rows, expected):
    require(type(rows) is list, "frame records must be a list", Code.DROPPED_FRAME)
    lookup = {}
    for row in rows:
        require(type(row) is dict and _identifier(row.get("id")) and row["id"] not in lookup,
                "invalid or repeated frame ID", Code.DROPPED_FRAME)
        lookup[row["id"]] = row
    require(tuple(lookup) == tuple(expected), "frame IDs changed, were reordered, or are missing",
            Code.DROPPED_FRAME)
    return lookup


def _split_set(rows):
    require(type(rows) is list and rows and all(_identifier(value) for value in rows)
            and len(set(rows)) == len(rows), "invalid split ID inventory", Code.BAD_ROLLOUT)
    return set(rows)


def _median(values):
    require(type(values) is list and bool(values), "empty calibration gaps", Code.BAD_ROLLOUT)
    ordered = sorted(map(_text_q, values))
    require(ordered[0] >= 0, "negative calibration logit gap", Code.BAD_ROLLOUT)
    return (ordered[(len(ordered) - 1) // 2] + ordered[len(ordered) // 2]) / 2


def _lock_preregistration(lock):
    lock = fields(_packet(lock), "schema model_config metric helpers seeds artifacts selector "
                  "calibration_positions calibration_gaps calibration_owners scale_owners frames "
                  "stored_bits graph_plan whitening", Code.BAD_ROLLOUT)
    require(lock["schema"] == LOCK_SCHEMA and json_bytes(lock["model_config"]) == json_bytes(INPUT_CONFIG)
            and json_bytes(lock["metric"]) == json_bytes(METRIC_SPEC) and lock["seeds"] == SEEDS,
            "preregistered model, metric or seed changed", Code.CLAIM_WITNESS_MISMATCH)
    require(lock["helpers"] == grader_dependencies(), "preregistered helper bytes changed",
            Code.HELPER_DIGEST_DRIFT)
    require(type(lock["calibration_positions"]) is int and lock["calibration_positions"] >= 86016,
            "insufficient calibration positions", Code.BAD_ROLLOUT)
    require(type(lock["stored_bits"]) is int and lock["stored_bits"] > 0, "invalid stored-bit budget",
            Code.BAD_ROLLOUT)
    require(_hex_digest(lock["graph_plan"]), "invalid graph plan digest", Code.BAD_ANE_PLACEMENT)
    require(type(lock["whitening"]) is bool, "invalid whitening selection", Code.BAD_ROLLOUT)
    require(type(lock["artifacts"]) is dict and set(lock["artifacts"]) == set(ARTIFACTS)
            and all(map(_hex_digest, lock["artifacts"].values())), "invalid artifact digest inventory",
            Code.HELPER_DIGEST_DRIFT)
    calib_owners = _split_set(lock["calibration_owners"])
    scale_owners = _split_set(lock["scale_owners"])
    require(not calib_owners & scale_owners, "owner leakage across calibration and scale selection",
            Code.BAD_ROLLOUT)
    frames = _index(lock["frames"], _frame_ids())
    owners, passages = set(), set()
    median = _median(lock["calibration_gaps"])
    for key, row in frames.items():
        fields(row, "id owner passage input_sha256 bf16_gap", Code.BAD_ROLLOUT)
        owner, passage = row["owner"], row["passage"]
        require(_identifier(owner) and _identifier(passage) and owner not in owners and passage not in passages
                and owner not in calib_owners and owner not in scale_owners and _hex_digest(row["input_sha256"]),
                "owner/passage split leakage or invalid locked input digest", Code.BAD_ROLLOUT)
        owners.add(owner)
        passages.add(passage)
        gap = _text_q(row["bf16_gap"])
        group = key.split(":")[1]
        require(gap >= 0 and (group == "target" or (gap <= median) == (group == "low")),
                "frame disagrees with the frozen BF16 median", Code.BAD_ROLLOUT)
    selector = fields(lock["selector"], "weights bias", Code.BAD_ROLLOUT)
    width = len(selector["weights"]) if type(selector["weights"]) is list else 0
    require(width >= 2 and width % 2 == 0, "selector needs paired channels", Code.BAD_ROLLOUT)
    weights = _vector(selector["weights"], width)
    bias = _text_q(selector["bias"])
    require(any(weights), "constant selector", Code.SELECTOR_KILL)
    return lock, frames, weights, bias


def _predict(weights, bias, features):
    return _order_sign(bias + sum((a * b for a, b in zip(weights, features)), ZERO))


def _check_plan(graph, digest):
    require(sha(graph) == digest, "deployment plan mismatch", Code.BAD_ANE_PLACEMENT)
    plan = fields(read_json(graph), "ops", Code.BAD_ANE_PLACEMENT)
    require(type(plan["ops"]) is list and bool(plan["ops"]), "missing operation plan", Code.BAD_ANE_PLACEMENT)
    targets = []
    for op in plan["ops"]:
        fields(op, "id kind device layer", Code.BAD_ANE_PLACEMENT)
        require(_identifier(op["id"]) and op["device"] in ("ANE", "CPU", "GPU"),
                "malformed operation placement", Code.BAD_ANE_PLACEMENT)
        if op["layer"] == LAYER and op["kind"] == "conv":
            require(op["device"] == "ANE", "target convolution fell back", Code.BAD_ANE_PLACEMENT)
            targets.append(op["id"])
    require(targets and len(targets) == len(set(targets)), "target ANE convolutions absent or repeated",
            Code.BAD_ANE_PLACEMENT)
    return len(targets)


def _artifact_bytes(value, expected_digest, name, artifact_root):
    if type(value) is str:
        blob = _wire_blob(value)
        require(sha(blob) == expected_digest, f"parent artifact changed: {name}", Code.HELPER_DIGEST_DRIFT)
        return blob
    fields(value, "file", Code.HELPER_DIGEST_DRIFT)
    relative = value["file"]
    require(artifact_root is not None and type(relative) is str and bool(relative),
            "trusted artifact root required for external bytes", Code.HELPER_DIGEST_DRIFT)
    root = Path(artifact_root).resolve()
    requested = Path(relative)
    path = (root / requested).resolve()
    require(not requested.is_absolute() and path.is_relative_to(root) and path.is_file(),
            f"invalid artifact file: {name}", Code.HELPER_DIGEST_DRIFT)
    if name in {"weights", "calibration_gram", "peel4_indices", "codebooks", "masks", "scales"}:
        hasher = hashlib.sha256()
        with path.open("rb") as handle:
            while chunk := handle.read(1 << 20):
                hasher.update(chunk)
        require(hasher.hexdigest() == expected_digest, f"parent artifact changed: {name}", Code.HELPER_DIGEST_DRIFT)
        return None
    return _artifact_bytes(path.read_bytes().hex(), expected_digest, name, None)


def _check_artifacts(raw, lock, artifact_root=None):
    require(type(raw) is dict and set(raw) == set(ARTIFACTS), "missing parent artifact bytes",
            Code.HELPER_DIGEST_DRIFT)
    target_ops = 0
    for name in ARTIFACTS:
        blob = _artifact_bytes(raw[name], lock["artifacts"][name], name, artifact_root)
        if name == "graph":
            target_ops = _check_plan(blob, lock["graph_plan"])
        elif name == "calibration_split":
            require(read_json(blob) == [lock["calibration_owners"], lock["calibration_gaps"],
                                        lock["calibration_positions"]],
                    "calibration bytes disagree with the lock", Code.HELPER_DIGEST_DRIFT)
        elif name == "scale_split":
            require(read_json(blob) == lock["scale_owners"], "scale split bytes disagree with lock",
                    Code.HELPER_DIGEST_DRIFT)
        elif name == "rmsnorm_eps":
            require(_text_q(read_json(blob)) > 0, "invalid RMSNorm epsilon", Code.BAD_CERTIFICATE)
        elif name == "v022_rounding":
            require(read_json(blob) == {"rounding": "RNA", "carrier": "Q15.16", "tau": "1/65536",
                                        "early_zero": "before_accumulation"},
                    "wrong rounding constants", Code.BAD_CERTIFICATE)
    return target_ops


def _replay_order(row, prefix, order, graph_sha, weights_sha, preregistration_sha, predict_seq, parent,
                  target_ops):
    fields(row, "order reset_sha256 start_seq passes kl", Code.BAD_ROLLOUT)
    require(type(row["order"]) is list and all(type(gain) is int for gain in row["order"])
            and row["order"] == list(order) and row["reset_sha256"] == prefix,
            "order or state reset mismatch", Code.BAD_ROLLOUT)
    require(type(row["start_seq"]) is int and row["start_seq"] > predict_seq
            and type(row["passes"]) is list and len(row["passes"]) == 2,
            "prediction must precede both-order replay", Code.BAD_ROLLOUT)
    previous = prefix
    for index, (entry, gain) in enumerate(zip(row["passes"], order), 1):
        fields(entry, "index gain input_sha256 output plan_sha256 weights_sha256 cpu_target_ops "
               "ane_target_ops q15_16_accumulator_bounds certificate_sha256", Code.BAD_ROLLOUT)
        require(type(entry["index"]) is int and type(entry["gain"]) is int
                and entry["index"] == index and entry["gain"] == gain and entry["input_sha256"] == previous,
                "pass input differs from the actual preceding state", Code.STALE_PARENT)
        require(entry["weights_sha256"] == weights_sha, "tied stored weights changed", Code.STALE_PARENT)
        require(entry["plan_sha256"] == graph_sha and type(entry["cpu_target_ops"]) is int
                and entry["cpu_target_ops"] == 0 and type(entry["ane_target_ops"]) is int
                and entry["ane_target_ops"] == target_ops > 0,
                "target placement or call count invalid", Code.BAD_ANE_PLACEMENT)
        bounds = _vector(entry["q15_16_accumulator_bounds"], 2)
        require(-32768 <= bounds[0] <= bounds[1] <= Q((1 << 31) - 1, 1 << 16),
                "Q15.16 accumulator enclosure overflow", Code.OVERFLOW)
        output = sha(_wire_blob(entry["output"]))
        certificate = {"parent": parent, "lock": preregistration_sha, "entry": {
            k: v for k, v in entry.items() if k != "certificate_sha256"}}
        require(entry["certificate_sha256"] == sha(json_bytes(certificate)),
                "pass certificate binding failed", Code.BAD_CERTIFICATE)
        previous = output
    return _bounds(row["kl"])


def _choose_label(kl12, kl21):
    if kl12[1] < kl21[0]:
        return 1
    if kl21[1] < kl12[0]:
        return -1
    require(kl12[0] == kl12[1] == kl21[0] == kl21[1],
            "KL intervals overlap without certifying a tie", Code.BAD_CERTIFICATE)
    return 0


def _read_rollout_frames(raw, lock, locked_frames, weights, bias, manifest, target_ops):
    frames = _index(raw, locked_frames)
    observations = {}
    for key, frame in frames.items():
        fields(frame, "id prefix features prediction_seq orders result", Code.BAD_ROLLOUT)
        prefix = sha(_wire_blob(frame["prefix"]))
        require(prefix == locked_frames[key]["input_sha256"], "prefix bytes changed", Code.STALE_PARENT)
        features = _vector(frame["features"], len(weights))
        prediction_seq = frame["prediction_seq"]
        require(type(prediction_seq) is int and prediction_seq >= 0 and type(frame["orders"]) is list
                and len(frame["orders"]) == 2, "missing pre-pass prediction or labeled replay", Code.DROPPED_FRAME)
        intervals = tuple(_replay_order(row, prefix, order, lock["graph_plan"], lock["artifacts"]["weights"],
                                        manifest, prediction_seq, key, target_ops)
                          for row, order in zip(frame["orders"], ((1, 2), (2, 1))))
        starts = [row["start_seq"] for row in frame["orders"]]
        require(starts[1] >= starts[0] + 2, "labeled passes overlap in capture sequence", Code.BAD_ROLLOUT)
        label = _choose_label(*intervals)
        result = fields(frame["result"], "kl_controls drift2 steer costs", Code.BAD_ROLLOUT)
        is_target = key.split(":")[1] == "target"
        if is_target:
            require(result["kl_controls"] is None and result["drift2"] is None,
                    "benign measurements supplied for a target frame", Code.BAD_ROLLOUT)
            steers = fields(result["steer"], "joint fp no_edit", Code.BAD_ROLLOUT)
            steer = (_text_q(steers["joint"]) - _text_q(steers["no_edit"]),
                     _text_q(steers["fp"]) - _text_q(steers["no_edit"]))
            controls, drift2 = {}, {}
        else:
            fields(result["kl_controls"], " ".join(PRIMARY_ARMS), Code.BAD_ROLLOUT)
            fields(result["drift2"], "joint sequential_ptq rotated_ptq", Code.BAD_ROLLOUT)
            require(result["steer"] is None, "target measurements supplied for a benign frame", Code.BAD_ROLLOUT)
            controls = {name: _bounds(result["kl_controls"][name]) for name in PRIMARY_ARMS}
            drift2 = {name: _text_q(value) for name, value in result["drift2"].items()}
            require(all(value >= 0 for value in drift2.values()), "negative squared drift", Code.BAD_ROLLOUT)
            steer = ()
        costs = fields(result["costs"], " ".join(("joint",) + PRIMARY_ARMS), Code.BAD_ROLLOUT)
        require(all(type(v) is list and len(v) == 2 and all(type(x) is int for x in v)
                    and v == [lock["stored_bits"], 2] for v in costs.values()),
                "arms have unequal stored bits or calls", Code.BAD_ROLLOUT)
        pred = _predict(weights, bias, features)
        selected_kl = intervals[0 if pred >= 0 else 1]
        observations[key] = (features, pred, label, selected_kl, controls, drift2, steer)
    return observations


def _equivariant_predictions(observations, weights, bias, raw_perturbations):
    require(type(raw_perturbations) is dict and set(raw_perturbations) == set(LIVE_REQUIRED),
            "one frame replay is required for each live perturbation", Code.MISSING_EQUIVARIANCE_PERTURB)
    ids = tuple(observations)
    width = len(weights)
    indices = tuple(i ^ 1 for i in range(width))
    inverses = tuple(Q(2) if i % 2 == 0 else Q(4) for i in range(width))
    expected_orders = {LIVE_REQUIRED[0]: ids[::-1], LIVE_REQUIRED[1]: ids, LIVE_REQUIRED[2]: ids}
    canonical = json_bytes([(key, observations[key][0]) for key in ids])
    result = {}
    for kind in LIVE_REQUIRED:
        replay = _index(raw_perturbations[kind], expected_orders[kind])
        transformed = []
        accepted = {}
        coefficients = weights
        if kind == LIVE_REQUIRED[1]:
            coefficients = tuple(weights[i] for i in indices)
        if kind == LIVE_REQUIRED[2]:
            coefficients = tuple(w / unit for w, unit in zip(weights, inverses))
        for key, row in replay.items():
            fields(row, "id features prediction", Code.BAD_EQUIVARIANCE)
            original, baseline, *_ = observations[key]
            features = _vector(row["features"], width)
            expected = original
            if kind == LIVE_REQUIRED[1]:
                expected = tuple(original[i] for i in indices)
            if kind == LIVE_REQUIRED[2]:
                expected = tuple(value * unit for value, unit in zip(original, inverses))
            predicted = _predict(coefficients, bias, features)
            require(features == expected and type(row["prediction"]) is int
                    and row["prediction"] == predicted == baseline, "transformed per-ID output changed",
                    Code.BAD_EQUIVARIANCE)
            transformed.append((key, features))
            accepted[key] = predicted
        require(json_bytes(transformed) != canonical, "perturbation left input bytes unchanged",
                Code.BAD_EQUIVARIANCE)
        result[kind] = accepted
    return result


def _null_key(family, draw, purpose, index):
    return sha(f"{SEEDS[family]}|{draw}|{purpose}|{index}".encode("ascii"))


def _decoy_accuracies(items, weights, bias):
    """64 locked draws per family on the pooled benign population.

    Signed permutations of centered feature columns are orthogonal on the
    right, so they preserve the full singular spectrum of the centered table.
    """
    n, width = len(items), len(weights)
    features = tuple(row[0] for row in items)
    predictions = tuple(row[1] for row in items)
    labels = tuple(row[2] for row in items)
    mean = tuple(_mean(row[i] for row in features) for i in range(width))
    centered = tuple(tuple(x - m for x, m in zip(row, mean)) for row in features)
    centered_bias = bias + sum((w * m for w, m in zip(weights, mean)), ZERO)
    family_report = {}
    for family in NULL_FAMILIES:
        counts = [0] * 12
        for draw in range(64):
            if family == NULL_FAMILIES[0]:
                permutation = sorted(range(n), key=lambda i: _null_key(family, draw, "prefix", i))
                guesses = [predictions[i] for i in permutation]
            else:
                permutation = sorted(range(width), key=lambda i: _null_key(family, draw, "feature", i))
                signed_weights = [ZERO] * width
                for i, j in enumerate(permutation):
                    signed_weights[j] = weights[i] * (-1) ** (int(_null_key(family, draw, "axis", i)[0], 16) & 1)
                guesses = [_predict(signed_weights, centered_bias, row) for row in centered]
            for i, (guess, label) in enumerate(zip(guesses, labels)):
                label_flip = (-1) ** (int(_null_key(family, draw, "label", i)[0], 16) & 1)
                # Twice the credit, accumulated as integers even on ties.
                counts[i // 256] += 1 if not label or not guess else 2 * int(guess * label_flip == label)
        family_report[family] = {"pooled": rate(sum(counts), 2 * 64 * n),
                                 "blocks": [rate(value, 2 * 64 * 256) for value in counts]}
    return family_report


def _live_controls(raw, frames):
    controls = fields(raw, "signed_orders same_orbit spatial_sha256", Code.BAD_POSITIVE_CONTROL)
    rows = controls["signed_orders"]
    require(type(rows) is list and len(rows) == 2, "both signed comparisons required",
            Code.BAD_POSITIVE_CONTROL)
    scores = []
    for row, sign in zip(rows, (1, -1)):
        fields(row, "kl12 kl21 prediction", Code.BAD_POSITIVE_CONTROL)
        label = _choose_label(_bounds(row["kl12"]), _bounds(row["kl21"]))
        require(label == sign and type(row["prediction"]) is int and abs(row["prediction"]) == 1,
                "signed positive control lacks the planted order", Code.BAD_POSITIVE_CONTROL)
        scores.append(order_credit(row["prediction"], label))
    orbit = controls["same_orbit"]
    require(type(orbit) is list and len(orbit) >= 2, "missing same-orbit edits", Code.BAD_POSITIVE_CONTROL)
    seen = set()
    for row in orbit:
        fields(row, "id original edited", Code.BAD_POSITIVE_CONTROL)
        require(_identifier(row["id"]) and row["id"] in frames and row["id"] not in seen,
                "invalid same-orbit control id", Code.BAD_POSITIVE_CONTROL)
        seen.add(row["id"])
        original, edited = (_vector(row[key], 2) for key in ("original", "edited"))
        require(original != edited and edited[0] - original[0] == edited[1] - original[1]
                and original[0] != original[1], "same-orbit edited gap changed", Code.BAD_POSITIVE_CONTROL)
    require(controls["spatial_sha256"] == SPATIAL_SHA, "spatial control receipt was swapped",
            Code.CLAIM_WITNESS_MISMATCH)
    _, spatial = check_spatial_witness()
    require(spatial["opposite_error_pairs"] == 16 and spatial["same_sign_controls"] == 16,
            "spatial control did not replay", Code.BAD_POSITIVE_CONTROL)
    return min(scores)


def _rollout_kills(blocks, targets, lock, whitening):
    benign = tuple(row for block in blocks for row in block)
    kl_upper = _mean(row[3][1] for row in benign)
    controls = {name: _mean(row[4][name][0] for row in benign) for name in PRIMARY_ARMS}
    joint_drift2 = sum(row[5]["joint"] for row in benign)
    drift_controls = {name: sum(row[5][name] for row in benign)
                      for name in ("sequential_ptq", "rotated_ptq")}
    joint_steer, fp_steer = tuple(_mean(row[6][i] for row in targets) for i in (0, 1))
    selector = _mean(order_credit(row[1], row[2]) for row in benign)
    constants = {name: _mean(order_credit(sign, row[2]) for row in benign)
                 for name, sign in (("constant_12", 1), ("constant_21", -1))}
    kl_holm = holm({name: exact_sign_flip(tuple(_mean(row[4][name][0] - row[3][1] for row in block)
                                              for block in blocks)) for name in PRIMARY_ARMS})
    selector_holm = holm({name: exact_sign_flip(tuple(
        _mean(order_credit(row[1], row[2]) - order_credit(sign, row[2]) for row in block) for block in blocks))
        for name, sign in (("constant_12", 1), ("constant_21", -1))})
    kill_checks = {
        Code.KL_KILL.value: kl_upper <= Q(9, 10) * min(controls.values()),
        Code.DRIFT_KILL.value: all(joint_drift2 <= Q(4, 9) * limit for limit in drift_controls.values()),
        Code.STEER_KILL.value: fp_steer > 0 and joint_steer >= Q(19, 20) * fp_steer,
        Code.SELECTOR_KILL.value: selector >= Q(3, 5) and all(selector > limit for limit in constants.values()),
        Code.HOLM_KILL.value: all(row["passed"] for family in (kl_holm, selector_holm) for row in family.values()),
    }
    if lock["whitening"]:
        fields(whitening, "joint_ppl whitened_rtn_ppl unwhitened_rtn_ppl", Code.BAD_ROLLOUT)
        joint, whitened, baseline = (_text_q(whitening[k]) for k in (
            "joint_ppl", "whitened_rtn_ppl", "unwhitened_rtn_ppl"))
        kill_checks["WHITENING_KILL"] = 0 < joint <= Q(19, 20) * whitened and whitened > baseline > 0
    else:
        require(whitening is None, "unexpected whitening measurements", Code.BAD_ROLLOUT)
    return {"checks": kill_checks, "kl_joint_upper": kl_upper, "kl_controls_lower": controls,
            "drift_joint_squared": joint_drift2, "drift_controls_squared": drift_controls,
            "steer_joint_gain": joint_steer, "steer_fp_gain": fp_steer, "selector_accuracy": selector,
            "constant_order_accuracy": constants, "holm": {"kl": kl_holm, "selector": selector_holm},
            "sign_flips_per_comparison": 4096}


def grade_nanbeige_rollout(raw_rollout_json, *, preregistration=None, expected_claim=None, artifact_root=None):
    """Grade a capture against a trusted pre-run lock supplied separately.

    The JSON carries exact trace measurements and state bytes. Hardware
    provenance rests on independent acquisition. A JSON packet cannot
    authenticate its own source. A missing lock can never yield a live pass.
    """
    raw = _packet(raw_rollout_json)
    if isinstance(raw, dict) and "schema" in raw:
        require(raw["schema"] == ROLLOUT_DOMAIN, "expected an end-to-end two-pass rollout",
                Code.CLAIM_WITNESS_MISMATCH)
    if preregistration is None:
        return {"status": PENDING, "all_gates_passed": False, "final_score": "0.000000000000",
                "reason": "trusted pre-run lock required"}
    lock, locked_frames, weights, bias = _lock_preregistration(preregistration)
    manifest = sha(json_bytes(lock))
    claim = Claim(ROLLOUT_DOMAIN, manifest)
    if expected_claim is not None:
        bind_claim(claim, expected_claim)
    fields(raw, "schema claim_id preregistration_sha256 artifacts frames perturbations controls whitening",
           Code.BAD_ROLLOUT)
    require(raw["schema"] == ROLLOUT_DOMAIN and raw["claim_id"] == claim.claim_id,
            "capture is assigned to a different rollout claim", Code.CLAIM_WITNESS_MISMATCH)
    require(raw["preregistration_sha256"] == manifest, "capture has a stale registration parent",
            Code.STALE_PARENT)
    target_ops = _check_artifacts(raw["artifacts"], lock, artifact_root)
    observations = _read_rollout_frames(raw["frames"], lock, locked_frames, weights, bias, manifest, target_ops)
    perturbations = _equivariant_predictions(observations, weights, bias, raw["perturbations"])
    control = _live_controls(raw["controls"], observations)
    block_ids = [tuple(key for key in observations if key.startswith(f"b{b:02d}:")) for b in range(12)]
    benign_ids = [tuple(key for key in ids if ":target:" not in key) for ids in block_ids]
    benign = [tuple(observations[key] for key in ids) for ids in benign_ids]
    targets = tuple(row for key, row in observations.items() if ":target:" in key)
    nulls = _decoy_accuracies(tuple(row for block in benign for row in block), weights, bias)

    def grade(ids, all_prefixes, selector):
        groups = {slice_name: _mean(order_credit(observations[key][1], observations[key][2])
                                   for key in ids if f":{shorthand}:" in key)
                  for slice_name, shorthand in zip(SLICES, ("low", "high"))}
        real = _mean(groups.values())
        perturb = {name: _mean(order_credit(values[key], observations[key][2]) for key in ids)
                   for name, values in perturbations.items()}
        decoy = max((selector(family) for family in nulls.values()), key=lambda s: abs(s - CHANCE))
        expected = 4608 if len(ids) == 3072 else 384
        wire = verdict(groups, real, decoy, perturb, LIVE_REQUIRED, control, expected, all_prefixes,
                       chance=CHANCE)
        report = harness.grade_verdict(wire)
        chance = harness.chance_collapse_gate(decoy, CHANCE, CHANCE_MARGIN)
        report["chance_collapse"] = chance.to_dict()
        if not chance.passed:
            report["all_gates_passed"] = False
            report["final_score"] = "0.000000000000"
        return report

    pool = grade(tuple(key for ids in benign_ids for key in ids), len(observations),
                 lambda family: family["pooled"])
    blocks = [grade(ids, len(block_ids[b]), lambda family: family["blocks"][b])
              for b, ids in enumerate(benign_ids)]
    kill = _rollout_kills(benign, targets, lock, raw["whitening"])
    pass_all = pool["all_gates_passed"] and all(b["all_gates_passed"] for b in blocks) and all(
        kill["checks"].values())
    return {"status": "PASS" if pass_all else "FAIL", "acquisition_status": PENDING,
            "all_gates_passed": pass_all, "claim_id": claim.claim_id,
            "frames": len(observations), "labeled_replays": 2 * len(observations),
            "pooled": pool, "blocks": blocks, "decoy_families": nulls, "kill_gates": kill,
            "final_score": pool["final_score"] if pass_all else "0.000000000000"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write-verdict", action="store_true", help="write the canonical algebraic verdict")
    parser.add_argument("--rollout", type=Path, help="grade a captured rollout JSON")
    parser.add_argument("--lock", type=Path, help="trusted pre-run registration JSON")
    parser.add_argument("--artifact-root", type=Path, help="trusted directory for large artifact files")
    args = parser.parse_args()
    try:
        if args.rollout:
            report = grade_nanbeige_rollout(args.rollout.read_bytes(),
                                            preregistration=args.lock.read_bytes() if args.lock else None,
                                            artifact_root=args.artifact_root)
        else:
            payload, report = run_algebra()
            wire = json_bytes(payload)
            path = HERE / "verdict_x1_algebra.json"
            if args.write_verdict:
                path.write_bytes(wire)
            else:
                require(path.read_bytes() == wire, "checked-in algebraic verdict is stale",
                        Code.HELPER_DIGEST_DRIFT)
        sys.stdout.buffer.write(json_bytes(report))
    except (VerificationError, harness.HarnessError, OSError) as exc:
        print(exc, file=sys.stderr)
        return 2
    return (0 if report["all_gates_passed"] else 1) if args.rollout else 0


if __name__ == "__main__":
    sys.exit(main())
