#!/usr/bin/env python3
"""Kind-pinned planted faults, adverse audit parsing, and claim-swap checks."""

from __future__ import annotations

import argparse
import ast
from copy import deepcopy
from dataclasses import dataclass
from pathlib import Path
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import x1_exact_verifier as x
import x1_counterfactual_grader as g
from x1_exact_verifier import ErrorCode as Code, VerificationError, require


def check_python_source(source: str) -> None:
    tree = ast.parse(source)
    for node in ast.walk(tree):
        require(not isinstance(node, ast.Assert), f"bare assertion on line {getattr(node, 'lineno', '?')}",
                Code.BARE_ASSERT_DETECTED)
        require(not (isinstance(node, ast.Constant) and type(node.value) is float),
                "binary float literal in trusted source", Code.FLOAT_FORBIDDEN)
        require(not (isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "float"),
                "binary float() constructor in trusted source", Code.FLOAT_FORBIDDEN)


README_REQUIRED_MARKERS = (
    "7,624,512",
    "35,960",
    "`1,080` positive",
    "`48/48` faults killed, `48/48` clean twins accepted",
    "`37` distinct error codes",
    "`48/48` kind-pinned planted-fault tests across `37` error codes",
    "runs `48/48` kind-pinned planted faults",
    "0.660851",
    "0.660868",
    "0.630177",
    "0.008892",
    "74.32x",
    "139.34x",
    "0.00256%",
    "0.00063%",
    "PENDING_LIVE_SILICON_RUN",
    "remains contingent on the pending live `Nanbeige4.3-3B` rollout",
    "2008/2011",
    "F_{t+1} = B_t F_t + sigma_t E A^t",
)
README_FORBIDDEN_MARKERS = (
    "LIVE_SILICON_RUN_COMPLETE",
    "\u2028",
    "\u2029",
    "\r",
)


def check_readme_bytes(raw: bytes) -> None:
    require(raw.endswith(b"\n"), "README missing trailing newline", Code.README_INTEGRITY_FAILED)
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise VerificationError(Code.README_INTEGRITY_FAILED, f"invalid utf-8: {exc}") from exc
    for bad in README_FORBIDDEN_MARKERS:
        require(bad not in text, f"forbidden token in README: {bad!r}", Code.README_INTEGRITY_FAILED)
    for marker in README_REQUIRED_MARKERS:
        require(marker in text, f"missing required README marker: {marker}", Code.README_INTEGRITY_FAILED)


def check_harness_hard_zero(payload, broken_score: str | None = None) -> None:
    eq_bad = gate_mutant(payload, "equivariance", "perturbed_scores",
                         {k: ("0" if k == g.ALGEBRA_REQUIRED[0] else "1") for k in g.ALGEBRA_REQUIRED})
    rep = g.harness.grade_verdict(eq_bad)
    final_val = broken_score if broken_score is not None else rep["final_score"]
    require(not rep["all_gates_passed"] and final_val == "0.000000000000",
            f"failed gate did not hard-zero final_score ({final_val})", Code.HARNESS_HARD_ZERO_BROKEN)


def check_repository_sources():
    paths = sorted(HERE.glob("*.py"))
    for path in paths:
        raw = path.read_bytes()
        require(b"\r" not in raw and raw.endswith(b"\n"), "expected LF-only source")
        text = raw.decode("utf-8")
        require(not re.search(r"/" r"Users/|[A-Za-z]:\\+" r"Users\\+", text),
                "hardcoded host path")
        check_python_source(text)
    return len(paths)


def markdown_cells(line: str):
    """Split Markdown cells while preserving escapes and backtick spans."""
    text = line.strip()
    if not text.startswith("|"):
        return ()
    cells, field = [], []
    code_width = 0
    for token in re.findall(r"\\.|\x60+|.", text[1:]):
        if token.startswith("\\") and len(token) == 2:
            field.append(token[1])
        elif token.startswith("`"):
            if not code_width:
                code_width = len(token)
            elif code_width == len(token):
                code_width = 0
            field.append(token)
        elif token == "|" and code_width == 0:
            cells.append("".join(field).strip())
            field = []
        else:
            field.append(token)
    if field or not text.endswith("|"):
        cells.append("".join(field).strip())
    return tuple(cells)


ADVERSE = re.compile(r"(?<![A-Z0-9_])(?:FALSIFIED|FAIL(?:ED)?|REFUTED|NOT_SHOWN|PARTIAL|FRAGILE|"
                     r"VIOLATED|UNKNOWN|PENDING|REJECTED)(?![A-Z0-9_])", re.IGNORECASE)
AUDIT_CODE = Code.COMPOUND_FALSIFIED_AUDIT_PARSE


def audit_rows(text: str):
    """Retain adverse tokens across all cells, including rows with empty IDs."""
    records = []
    for number, line in enumerate(text.splitlines(), 1):
        cells = markdown_cells(line)
        if not cells or all(re.fullmatch(r":?-+:?", cell) for cell in cells):
            continue
        if cells[0].casefold() in {"id", "audit id", "claim id", "audit"}:
            if not any(ADVERSE.search(cell) for cell in cells):
                continue
        tokens = tuple(match.group().upper() for cell in cells for match in ADVERSE.finditer(cell))
        records.append({"line": number, "id": cells[0].strip("` "), "cells": cells, "adverse": tokens})
    require(records, "no audit records", Code.CS33_NO_INPUT)
    return records


def accept_audit(text: str):
    records = audit_rows(text)
    require(not any(row["adverse"] for row in records), "audit retains an adverse cell", AUDIT_CODE)
    require(all(row["id"] and any(re.search(r"\b(?:VERIFIED|PASS(?:ED)?)\b", cell, re.I)
                                  for cell in row["cells"][1:]) for row in records),
            "audit is missing an ID or explicit successful verdict", AUDIT_CODE)
    return records


def edit_certificate(cert, edit):
    data = x.read_json(cert.wire)
    edit(data)
    return x.ProofCertificate(x.json_bytes(data))


def changed_matrix(cert, key, row, column, value, **patch):
    def edit(data):
        data[key][row][column] = value
        data.update(patch)
    return edit_certificate(cert, edit)


def changed_field(cert, key, value):
    return edit_certificate(cert, lambda data: data.update({key: value}))


def gate_mutant(payload, gate, field, value):
    mutant = deepcopy(payload)
    mutant["gates"][gate][field] = value
    return mutant


@dataclass(frozen=True)
class Fault:
    name: str
    expected: Code
    mutated: object
    clean: object


def live_fixture():
    """Synthetic capture for offline grader tests. Its bytes carry no silicon evidence."""
    ids = g._frame_ids()
    graph = x.json_bytes({"ops": [{"id": "synthetic-conv", "kind": "conv",
                                   "device": "ANE", "layer": g.LAYER}]})
    artifacts = {name: ("synthetic:" + name).encode("ascii") for name in g.ARTIFACTS}
    artifacts["graph"] = graph
    artifacts["v022_rounding"] = x.json_bytes({"carrier": "Q15.16", "rounding": "RNA",
                                             "tau": "1/65536", "early_zero": "before_accumulation"})
    artifacts["rmsnorm_eps"] = x.json_bytes("1/100000")
    artifacts["calibration_split"] = x.json_bytes([["synthetic-calibration"], ["1", "3"], 86016])
    artifacts["scale_split"] = x.json_bytes(["synthetic-scale"])
    lock = {
        "schema": g.LOCK_SCHEMA, "model_config": g.INPUT_CONFIG, "metric": g.METRIC_SPEC,
        "helpers": g.grader_dependencies(), "seeds": g.SEEDS, "selector": {"weights": ["1", "0"], "bias": "0"},
        "artifacts": {name: x.sha(value) for name, value in artifacts.items()},
        "calibration_positions": 86016, "calibration_gaps": ["1", "3"],
        "calibration_owners": ["synthetic-calibration"], "scale_owners": ["synthetic-scale"],
        "stored_bits": 1000, "graph_plan": x.sha(graph), "whitening": False, "frames": [],
    }
    for index, key in enumerate(ids):
        group = key.split(":")[1]
        lock["frames"].append({"id": key, "owner": f"owner-{index}", "passage": f"passage-{index}",
                               "input_sha256": x.sha(key.encode("ascii")),
                               "bf16_gap": "1" if group == "low" else "3"})
    manifest = x.sha(x.json_bytes(lock))
    claim = x.Claim(x.ROLLOUT_DOMAIN, manifest)
    frames, perturbations = [], {name: [] for name in g.LIVE_REQUIRED}
    for i, key in enumerate(ids):
        prefix = key.encode("ascii")
        pred = (-1) ** i
        inputs = [str(2 * pred), str(pred)]
        target = ":target:" in key
        orders = []
        for j, order in enumerate(((1, 2), (2, 1))):
            previous = x.sha(prefix)
            steps = []
            for index, gain in enumerate(order, 1):
                output = f"{key}/{j}/{index}".encode("ascii")
                entry = {"index": index, "gain": gain, "input_sha256": previous, "output": output.hex(),
                         "plan_sha256": x.sha(graph), "weights_sha256": lock["artifacts"]["weights"],
                         "cpu_target_ops": 0, "ane_target_ops": 1, "q15_16_accumulator_bounds": ["-1", "1"]}
                entry["certificate_sha256"] = x.sha(x.json_bytes({"parent": key, "lock": manifest, "entry": entry}))
                steps.append(entry)
                previous = x.sha(output)
            kl = "1/10" if pred == (-1) ** j else "1/5"
            orders.append({"order": list(order), "reset_sha256": x.sha(prefix),
                           "start_seq": 1 + 2 * j, "passes": steps, "kl": [kl, kl]})
        frames.append({"id": key, "prefix": prefix.hex(), "features": inputs, "prediction_seq": 0,
                       "orders": orders, "result": {
                           "kl_controls": None if target else {name: ["1/4", "1/4"] for name in g.PRIMARY_ARMS},
                           "drift2": None if target else {"joint": "1", "sequential_ptq": "4", "rotated_ptq": "4"},
                           "steer": {"joint": "19", "fp": "20", "no_edit": "0"} if target else None,
                           "costs": {name: [1000, 2] for name in ("joint",) + g.PRIMARY_ARMS}}})
        for name, representation in zip(g.LIVE_REQUIRED, (inputs, inputs[::-1], [str(4 * pred)] * 2)):
            perturbations[name].append({"id": key, "features": representation, "prediction": pred})
    perturbations[g.LIVE_REQUIRED[0]].reverse()
    raw = {
        "schema": x.ROLLOUT_DOMAIN, "claim_id": claim.claim_id, "preregistration_sha256": manifest,
        "artifacts": {name: value.hex() for name, value in artifacts.items()}, "frames": frames,
        "perturbations": perturbations, "whitening": None,
        "controls": {"signed_orders": [
            {"kl12": ["0", "0"], "kl21": ["1", "1"], "prediction": 1},
            {"kl12": ["1", "1"], "kl21": ["0", "0"], "prediction": -1}],
            "same_orbit": [{"id": key, "original": ["1", "2"], "edited": ["4", "5"]} for key in ids[:2]],
            "spatial_sha256": x.SPATIAL_SHA},
    }
    return lock, raw


def _grade_clean_live(grade):
    require(grade["all_gates_passed"] and grade["frames"] == 4608 and grade["labeled_replays"] == 9216
            and grade["final_score"] == "1.000000000000" and grade["acquisition_status"] == g.PENDING
            and all(row["p"] == "1/4096" for family in grade["kill_gates"]["holm"].values()
                    for row in family.values()), "clean synthetic rollout did not pass")
    return grade


def _rollout_inputs(raw, lock):
    registered, frames, coefficients, bias = g._lock_preregistration(lock)
    manifest = x.sha(x.json_bytes(registered))
    first = raw["frames"][0]
    p = x.sha(bytes.fromhex(first["prefix"]))
    return first, p, registered["graph_plan"], registered["artifacts"]["weights"], manifest


def _pass_replay(args, change=None, recertify=False):
    frame, prefix, plan, weights, manifest = args
    order = deepcopy(frame["orders"][0])
    if change is not None:
        key, value, index = change
        order["passes"][index][key] = value
        if recertify:
            entry = {k: v for k, v in order["passes"][index].items() if k != "certificate_sha256"}
            order["passes"][index]["certificate_sha256"] = x.sha(x.json_bytes(
                {"parent": frame["id"], "lock": manifest, "entry": entry}))
    return g._replay_order(order, prefix, (1, 2), plan, weights, manifest, frame["prediction_seq"], frame["id"], 1)


def _audit_exit(text, code, label):
    result = subprocess.run([sys.executable, "-I", "-B", str(Path(__file__).resolve()), "--audit"],
                            input=text.encode("ascii"), capture_output=True, check=False)
    require(result.returncode == code and (not label or label.encode("ascii") in result.stderr)
            and (bool(result.stdout) == (code == 0)) and (bool(result.stderr) == (code != 0)),
            "audit command returned an unexpected exit code or output")


def _audit_no_input(text):
    _audit_exit(text, 2, Code.CS33_NO_INPUT.value)
    return audit_rows(text)


def _valid_spatial(expected):
    return x.check_spatial_witness(expected_claim=expected)


def _valid_additive(expected):
    claim = x.cex_additive_vs_multiplicative()
    x.bind_claim(claim, expected)
    return claim


def _noise_claim(ids, count, *, shared, expected=None):
    x.check_noise_ids(ids, count, shared=shared)
    claim = x.Claim("x1.zonotope_shared" if shared else "x1.zonotope_independent",
                    x.sha(x.json_bytes({"noise_ids": ids, "timeline": list(range(count)),
                                        "origin": "offline-walsh-shear"})))
    if expected is not None:
        x.bind_claim(claim, expected)
    return claim


def _quality_kill_check(code, *, mutated=False):
    """Drive each live kill threshold with paired block measurements."""
    controls = {name: (x.Q(1, 4), x.Q(1, 4)) for name in g.PRIMARY_ARMS}
    blocks = []
    for b in range(12):
        block = []
        for i in range(20):
            label = (-1) ** i
            prediction, kl, drift2 = label, x.Q(1, 10), x.ONE
            if mutated:
                if code is Code.KL_KILL:
                    kl = x.Q(23, 100)
                elif code is Code.DRIFT_KILL:
                    drift2 = x.Q(2)
                elif code is Code.SELECTOR_KILL and i < 9:
                    prediction = -label
                elif code is Code.HOLM_KILL and b >= 8:
                    kl = x.Q(1, 4)
            block.append(((), prediction, label, (kl, kl), controls,
                          {"joint": drift2, "sequential_ptq": 4, "rotated_ptq": 4}, ()))
        blocks.append(block)
    steer = x.Q(18) if mutated and code is Code.STEER_KILL else x.Q(19)
    targets = [((), 1, 1, (), {}, {}, (steer, x.Q(20)))]
    report = g._rollout_kills(blocks, targets, {"whitening": False}, None)
    checks = report["checks"]
    require(all(passed for key, passed in checks.items() if key != code.value),
            "a different live kill threshold failed")
    require(checks[code.value], "live kill threshold failed", code)


def run_faults(payload, live_report, lock, raw):
    w2, e2, h2 = x.walsh_shear(2)
    cert = x.mode_infer(w2, e2, h2, 4, rounded=True)
    check = x.mode_check
    good = lambda: check(cert)
    source_twin = '"""A diagnostic example contains "assert False"."""\nvalue = 0\n'
    clean_audit = "| ID | Verdict | Notes |\n| --- | --- | --- |\n| X1 | VERIFIED | replayed |\n"
    compound = "| ID | Verdict | Notes |\n| --- | --- | --- |\n| | VERIFIED\\| ``FALSIFIED|PARTIAL`` | left \\| right |\n"
    parsed = audit_rows(compound)
    require(parsed[0]["id"] == "" and parsed[0]["adverse"] == ("FALSIFIED", "PARTIAL")
            and parsed[0]["cells"][-1] == "left | right", "compound adverse audit cell was lost", AUDIT_CODE)
    sh_claim, _ = x.check_spatial_witness()
    rollout_claim = x.Claim(x.ROLLOUT_DOMAIN, x.sha(x.json_bytes(lock)))
    r3_claim = x.algebra_claim(*x.walsh_shear(3), 3, True)
    r3_cert = x.mode_infer(*x.walsh_shear(3), 8, rounded=True)
    r2_claim = x.algebra_claim(w2, e2, h2, 2, True)
    add_claim = x.cex_additive_vs_multiplicative()
    e3_claim = x.Claim(x.E3_DOMAIN, add_claim.subject_sha256)
    shared_claim = _noise_claim([1] * 8, 8, shared=True)
    independent_claim = _noise_claim(list(range(1, 9)), 8, shared=False)
    require(shared_claim != independent_claim, "noise claims did not separate")
    replay_args = _rollout_inputs(raw, lock)
    ew_clean, ew_bad = _ew_pair()
    e2_clean, e2_bad = _e2_pair()
    ordinary = _pass_replay(replay_args)
    require(ordinary == (x.Q(1, 10), x.Q(1, 10)), "clean pass receipt changed")

    cases = [
        Fault("WRONG_SIGMA_SIGN", Code.WRONG_SIGMA_SIGN,
              lambda: check(changed_field(cert, "sigma", [1, -1, 0, 1])), good),
        Fault("BROKEN_INVOLUTION", Code.BROKEN_INVOLUTION,
              lambda: check(changed_matrix(cert, "H", 0, 0, "0")), good),
        Fault("NONZERO_EW", Code.NONZERO_EW,
              lambda: check(ew_bad), lambda: check(ew_clean)),
        Fault("NONZERO_E2", Code.NONZERO_E2,
              lambda: check(e2_bad), lambda: check(e2_clean)),
        Fault("INSUFFICIENT_ROOT_MULT", Code.INSUFFICIENT_ROOT_MULT,
              lambda: check(changed_field(cert, "sigma", [1, -1, 1, -1])), good),
        Fault("FORGED_QUOTIENT_POLY", Code.FORGED_QUOTIENT_POLY,
              lambda: check(changed_field(cert, "q", ["1", "2"])), good),
        Fault("FAILED_PERIOD_RESET", Code.FAILED_PERIOD_RESET,
              lambda: check(changed_matrix(cert, "period_product", 0, 0, "99")), good),
        Fault("BROKEN_COBOUNDARY_INV", Code.BROKEN_COBOUNDARY_INV,
              lambda: check(edit_certificate(cert, lambda d: d["inverse"][1][0].__setitem__(0, "99"))), good),
        Fault("BROKEN_AFFINE_EMBEDDING", Code.BROKEN_AFFINE_EMBEDDING,
              lambda: check(edit_certificate(cert, lambda d: d["affine"][1][0].__setitem__(-1, "99"))), good),
        Fault("DECORRELATED_NOISE_FRAUD", Code.DECORRELATED_NOISE_FRAUD,
              lambda: _noise_claim([1] * 8, 8, shared=False),
              lambda: _noise_claim(list(range(1, 9)), 8, shared=False, expected=independent_claim)),
        Fault("DECOY_SURVIVED", Code.DECOY_SURVIVED,
              lambda: g.grade_algebra_payload(gate_mutant(payload, "decoy_collapse", "decoy_score", "1")),
              lambda: g.grade_algebra_payload(payload)),
        Fault("MISSING_EQUIVARIANCE_PERTURB", Code.MISSING_EQUIVARIANCE_PERTURB,
              lambda: g.grade_algebra_payload(gate_mutant(payload, "equivariance", "perturbed_scores",
                                                         {g.ALGEBRA_REQUIRED[0]: "1"})),
              lambda: g.grade_algebra_payload(payload)),
        Fault("VACUOUS_MAX_DROP", Code.VACUOUS_MAX_DROP,
              lambda: g.grade_algebra_payload(gate_mutant(payload, "equivariance", "max_drop", "1")),
              lambda: g.grade_algebra_payload(payload)),
        Fault("BAD_POSITIVE_CONTROL", Code.BAD_POSITIVE_CONTROL,
              lambda: g.grade_algebra_payload(gate_mutant(payload, "positive_control", "control_score", "0")),
              lambda: g.grade_algebra_payload(payload)),
        Fault("DROPPED_FRAME", Code.DROPPED_FRAME,
              lambda: g.grade_algebra_payload(gate_mutant(payload, "frame_parity", "actual_count", 21599)),
              lambda: g.grade_algebra_payload(payload)),
        Fault("FLOAT_INJECTION_REFUSED", Code.FLOAT_FORBIDDEN,
              lambda: check(cert.wire.replace(b'"r":2,', b'"r":2.0,')),
              lambda: check(cert.wire)),
        Fault("HELPER_DIGEST_DRIFT", Code.HELPER_DIGEST_DRIFT,
              lambda: check(edit_certificate(cert, lambda d: d["dependencies"]["helpers"].update(
                  {"x1_exact_verifier.py": "0" * 64}))), good),
        Fault("NEGATIVE_DEPENDENCY_CHANGED", Code.HELPER_DIGEST_DRIFT,
              lambda: check(changed_field(cert, "rounded", False)), good),
        Fault("BARE_ASSERT_DETECTED", Code.BARE_ASSERT_DETECTED,
              lambda: check_python_source(source_twin + "\nassert False\n"),
              lambda: check_python_source(source_twin)),
        Fault("COMPOUND_FALSIFIED_AUDIT_PARSE", AUDIT_CODE, lambda: accept_audit(compound),
              lambda: accept_audit(clean_audit)),
        Fault("CS33_NO_INPUT", Code.CS33_NO_INPUT,
              lambda: _audit_no_input("| ID | Verdict |\n| --- | --- |\n"),
              lambda: _audit_exit(clean_audit, 0, "")),
        Fault("SPATIAL_INTO_ROLLOUT", Code.CLAIM_WITNESS_MISMATCH,
              lambda: _valid_spatial(rollout_claim), lambda: _valid_spatial(sh_claim)),
        Fault("R2_INTO_R3", Code.CLAIM_WITNESS_MISMATCH,
              lambda: check(cert, expected_claim=r3_claim), lambda: check(r3_cert, expected_claim=r3_claim)),
        Fault("ADDITIVE_INTO_MULTIPLICATIVE_E3", Code.CLAIM_WITNESS_MISMATCH,
              lambda: _valid_additive(e3_claim), lambda: _valid_additive(add_claim)),
        Fault("SHARED_INTO_INDEPENDENT_NOISE", Code.CLAIM_WITNESS_MISMATCH,
              lambda: _noise_claim([1] * 8, 8, shared=True, expected=independent_claim),
              lambda: _noise_claim(list(range(1, 9)), 8, shared=False, expected=independent_claim)),
        Fault("ROLLOUT_DISPATCH_REJECTS_SPATIAL", Code.CLAIM_WITNESS_MISMATCH,
              lambda: g.grade_nanbeige_rollout({"schema": sh_claim.domain}, preregistration=lock),
              lambda: _grade_clean_live(live_report)),
        Fault("ALTERED_SPATIAL_HEX", Code.BAD_SPATIAL_RECEIPT,
              lambda: x.check_spatial_witness(x.SPATIAL_SOURCE.read_bytes().replace(b"0100 70e2", b"0200 70e2", 1)),
              lambda: _valid_spatial(sh_claim)),
        Fault("STALE_PASS_PARENT", Code.STALE_PARENT,
              lambda: _pass_replay(replay_args, ("input_sha256", "0" * 64, 1), recertify=True),
              lambda: _pass_replay(replay_args)),
        Fault("FAKE_ANE_PLACEMENT", Code.BAD_ANE_PLACEMENT,
              lambda: _pass_replay(replay_args, ("cpu_target_ops", 1, 0), recertify=True),
              lambda: _pass_replay(replay_args)),
        Fault("PASS_OVERFLOW", Code.OVERFLOW,
              lambda: _pass_replay(replay_args, ("q15_16_accumulator_bounds", ["-1", "32768"], 0), recertify=True),
              lambda: _pass_replay(replay_args)),
        Fault("BAD_PASS_CERTIFICATE", Code.BAD_CERTIFICATE,
              lambda: _pass_replay(replay_args, ("certificate_sha256", "0" * 64, 0)),
              lambda: _pass_replay(replay_args)),
        Fault("DROPPED_LIVE_FRAME", Code.DROPPED_FRAME,
              lambda: g._index(raw["frames"][:-1], g._frame_ids()),
              lambda: g._index(raw["frames"], g._frame_ids())),
        Fault("BAD_EQUIVARIANCE", Code.BAD_EQUIVARIANCE,
              lambda: g.grade_algebra_payload(gate_mutant(
                  payload, "equivariance", "perturbed_scores",
                  {k: ("0" if k == g.ALGEBRA_REQUIRED[0] else "1") for k in g.ALGEBRA_REQUIRED})),
              lambda: g.grade_algebra_payload(payload)),
        Fault("HARNESS_HARD_ZERO_ENFORCED", Code.HARNESS_HARD_ZERO_BROKEN,
              lambda: check_harness_hard_zero(payload, broken_score="1.000000000000"),
              lambda: check_harness_hard_zero(payload)),
        Fault("HARNESS_DIGEST_TAMPERED", Code.HELPER_DIGEST_DRIFT,
              lambda: g.verify_pinned_harness(dict(g.PINNED_HARNESS_DIGESTS,
                                                   **{"counterfactual_harness/gates.py": "0" * 64})),
              lambda: g.verify_pinned_harness()),
        Fault("BAD_ROUNDING_INFER", Code.BAD_ROUNDING,
              lambda: x.mode_infer(w2, x.scale(e2, 2), h2, 4, rounded=True),
              lambda: x.mode_infer(w2, e2, h2, 4, rounded=True)),
        Fault("BAD_ROUNDING_CHECK", Code.BAD_ROUNDING,
              lambda: check(edit_certificate(cert, lambda d: d.update(
                  {"E": [[str(v) for v in row] for row in x.scale(e2, 2)]}))), good),
        Fault("BAD_NILPOTENCE_POWER", Code.BAD_NILPOTENCE,
              lambda: check(changed_field(cert, "nW", 1)), good),
        Fault("BAD_EXACT_KRYLOV_ORDER", Code.BAD_NILPOTENCE,
              lambda: check(changed_field(cert, "r", 3)), good),
        Fault("FORGED_UNIFORM_BOUND", Code.BROKEN_COBOUNDARY,
              lambda: check(changed_field(cert, "bound", "99")), good),
        Fault("FORGED_CLAIM_ID", Code.CLAIM_WITNESS_MISMATCH,
              lambda: check(changed_field(cert, "claim_id", "0" * 64)), good),
        Fault("FLOAT_CALL_DETECTED", Code.FLOAT_FORBIDDEN,
              lambda: check_python_source(source_twin + '\nbad = float("0.5")\n'),
              lambda: check_python_source(source_twin)),
        Fault("README_CORRUPTION", Code.README_INTEGRITY_FAILED,
              lambda: check_readme_bytes((HERE.parent / "README.md").read_bytes().replace(
                  b"PENDING_LIVE_SILICON_RUN", b"LIVE_SILICON_RUN_COMPLETE", 1)),
              lambda: check_readme_bytes((HERE.parent / "README.md").read_bytes())),
    ]
    for code in (Code.KL_KILL, Code.DRIFT_KILL, Code.STEER_KILL, Code.SELECTOR_KILL, Code.HOLM_KILL):
        cases.append(Fault(code.value, code, lambda code=code: _quality_kill_check(code, mutated=True),
                           lambda code=code: _quality_kill_check(code)))
    # Standalone acceptance before every scope swap and independent replay of
    # the correct r=2 subject, even though its swapped mutant must fail.
    check(cert, expected_claim=r2_claim)
    _valid_spatial(sh_claim)
    _valid_additive(add_claim)
    _noise_claim([1] * 8, 8, shared=True, expected=shared_claim)
    killed = {}
    for case in cases:
        case.clean()
        try:
            case.mutated()
        except VerificationError as exc:
            require(exc.code is case.expected,
                    f"WRONG_FAILURE {case.name}: expected {case.expected.value}, got {exc.code.value}")
            killed[case.name] = exc.code.value
        else:
            require(False, f"SURVIVING_MUTANT {case.name}")
    return {"planted_faults": len(cases), "clean_twins": len(cases), "killed": killed,
            "distinct_error_codes": len(set(killed.values())), "status": "PASS"}


def _ew_pair():
    # H fixes W=E24 and flips E=E34+E12. Plant E12 to make EW=E14.
    signs = (1, -1, 1, -1)
    w = x.table(4, lambda i, j: int((i, j) == (1, 3)))
    e = x.table(4, lambda i, j: int((i, j) == (2, 3)))
    h = x.table(4, lambda i, j: signs[i] * int(i == j))
    cert = x.mode_infer(w, e, h, 2)
    return cert, changed_matrix(cert, "E", 0, 1, "1")


def _e2_pair():
    # Plant E23 next to E12. H flips both terms and W=0.
    signs = (1, -1, 1)
    e = x.table(3, lambda i, j: int((i, j) == (0, 1)))
    h = x.table(3, lambda i, j: signs[i] * int(i == j))
    cert = x.mode_infer(x.zeros(3), e, h, 2)
    return cert, changed_matrix(cert, "E", 1, 2, "1")


def edge_checks():
    from unittest.mock import patch

    w, e, h = x.walsh_shear(2)
    cert = x.mode_infer(w, e, h, 4)
    sentinel = VerificationError(Code.INVALID_INPUT, "inference reached from replay")
    with patch.object(x, "schedule", side_effect=sentinel), patch.object(x, "first_zero", side_effect=sentinel), \
            patch.object(x, "quotient", side_effect=sentinel), patch.object(x, "mode_infer", side_effect=sentinel):
        x.mode_check(cert)
    require(g.order_credit(1, 0) == x.Q(1, 2) and g.order_credit(0, -1) == x.Q(1, 2), "tie scoring changed")
    require(g.exact_sign_flip((x.ONE,) * 12) == x.Q(1, 4096)
            and g.exact_sign_flip((x.ZERO,) * 12) == 1, "exact sign-flip endpoints changed")
    strict_holm = g.holm({"boundary": x.Q(1, 100)})
    require(strict_holm["boundary"]["passed"] is False, "Holm equality must fail")
    rotated = (-1, -1, 1, 1)
    require(not g.theorem_predicate(w, e, rotated),
            "raw cyclic rotation should lose multiplicity at the original gauge")
    require(g.grade_nanbeige_rollout(None)["status"] == g.PENDING, "missing live lock must remain pending")
    require(x.proof_meet(x.ProofState.PROVED, x.ProofState.SAMPLED, x.ProofState.BOUNDED)
            is x.ProofState.SAMPLED, "composed evidence must not promote a sample")
    require(x.mode_check(_e2_pair()[0]).r == 1, "W=0 must allow order one")
    require(g.harness.decoy_collapse_gate(1, "9/16", "1/5", "1/2").passed
            and not g.harness.chance_collapse_gate("9/16", "1/2", "1/32").passed,
            "chance margin must catch decoys that pass the ratio")
    local_source = HERE / "README.md"
    require(g._artifact_bytes({"file": local_source.name}, x.sha(local_source.read_bytes()),
                              "weights", HERE) is None,
            "external artifact hashing did not stream the pinned bytes")
    return 10


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audit", action="store_true", help="check Markdown audit rows from stdin")
    parser.add_argument("--verify-all", action="store_true", help="regenerate the complete algebraic grade")
    args = parser.parse_args()
    try:
        if args.audit:
            report = {"records": accept_audit(sys.stdin.read()), "status": "PASS"}
        else:
            before = (HERE / "verdict_x1_algebra.json").read_bytes()
            payload = x.read_json(before)
            if args.verify_all:
                computed, algebra = g.run_algebra()
                require(x.json_bytes(computed) == before, "stored algebra verdict differs from its replay")
            else:
                algebra = g.grade_algebra_payload(payload)
            source_count = check_repository_sources()
            check_readme_bytes((HERE.parent / "README.md").read_bytes())
            lock, raw = live_fixture()
            live = _grade_clean_live(g.grade_nanbeige_rollout(x.json_bytes(raw), preregistration=x.json_bytes(lock)))
            faults = run_faults(payload, live, lock, raw)
            report = {"algebra": algebra, "faults": faults, "edge_checks": edge_checks(),
                      "source_files_ast_checked": source_count, "syntax": "PASS",
                      "nanbeige": {"acquisition_status": g.PENDING, "synthetic_rollout_grader": "PASS",
                                   "synthetic_prefixes": live["frames"], "synthetic_replays": live["labeled_replays"],
                                   "synthetic_block_grades": len(live["blocks"]),
                                   "null_draws_per_family": 64,
                                   "sign_flips_per_comparison": live["kill_gates"]["sign_flips_per_comparison"],
                                   "holm_comparisons": sum(len(family) for family in live["kill_gates"]["holm"].values())}}
        sys.stdout.buffer.write(x.json_bytes(report))
    except (VerificationError, g.harness.HarnessError, OSError) as exc:
        print(exc, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
