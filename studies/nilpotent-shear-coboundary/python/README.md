# Track X1 offline verifier

Run `./verify_all.sh` from this directory. It replays the exact certificates, grades the canonical algebraic verdict through the local counterfactual harness, and runs the Aletheia faults and their clean twins. The printed SHA-256 covers the identical stdout of the three isolated Python runs.

## Exact claims

- `x1_exact_verifier.py infer input.json` reads `W`, `E`, `H`, `max_period`, and `rounded`. Use integers or exact rational strings for matrix entries. It writes an immutable certificate as JSON on stdout. `x1_exact_verifier.py check certificate.json` verifies that certificate. The Python API also accepts an independently chosen `expected_claim`. Use it when checking evidence for a named claim.
- Replay checks the nilpotence exponents and root witness supplied in the certificate. It derives the signed product, verifies the gauge and its inverse over the entire period, and checks the affine translation on the specified input column `e_1`. The algebraic theorem applies to nonzero `E`. With `W=0` and nonzero square-zero `E`, the order is one.
- Inference uses Thue–Morse through order five. At order six it uses a length-48 word, below the Thue–Morse length of 64 as noted by Berend and Golan. It extends that word by concatenating its sign negation at each subsequent order. The period budget is checked against these constructions.
- The cyclic-shift gate transports the initial condition by the orbit's gauge at the new phase. A raw rotation can lose root multiplicity at the identity start. An `EW != 0` decoy can also reset its period product while its interior phase drifts. The exhaustive oracle independently checks every phase.
- The untouched weft-loom #57 helper propagates both shared and independent symbols. The shared peaks are the last-coordinate radii over two periods. The independent radius grows as `C(T,r)` and survives rank-eight condensation of that scalar envelope. Noise allocation comes from the declared experiment, so a witness cannot change it by renaming generators.
- The recorded ANE trace verifies the Q15.16 spatial-slot rounding mechanism. It contains 16 opposite-error pairs and 16 same-sign controls across 64 slots. Its claim ID is distinct from the end-to-end rollout claim.

## Nanbeige preregistration

Acquisition status is `PENDING_LIVE_SILICON_RUN`. After independent acquisition, the offline command is:

```sh
python3 -I -B x1_counterfactual_grader.py --rollout capture.json --lock preregistration.json --artifact-root capture-artifacts
```

The API is `grade_nanbeige_rollout(raw_rollout_json, preregistration=trusted_lock, artifact_root=trusted_root)`. The lock comes from the grader before acquisition. The capture supplies the measurements, recorded placement, and state links. The grader evaluates the gates and rejects changed parents. Independent acquisition establishes the origin of hardware evidence and supplies outward rational KL enclosures and certified accumulator bounds.

The following Python definitions are the wire reference for the capture producer. `live_fixture()` in `x1_fault_suite.py` builds a complete synthetic packet for integration tests.

| Wire object | Contract |
| --- | --- |
| Preregistration | `LOCK_SCHEMA`, locked model configuration, all helper and artifact digests, fixed null seeds, calibrated selector, graph digest, split inventories and canonical frame IDs. |
| Artifacts | Hex bytes or a `{"file":"relative/path"}` reference under the independently supplied artifact root. The grader streams large artifact files into SHA-256. |
| Capture | `ROLLOUT_DOMAIN`, claim ID derived from the canonical lock, lock digest, raw artifacts, frames, perturbation replays, positive controls and optional whitening measurements. |
| Frame | Locked prefix bytes, pre-pass selector features and sequence counter, two labeled order replays, per-arm cost and measurement observations. Each replay starts from the locked prefix and links pass two to the actual recorded pass-one output digest. |
| Measurements | Rational strings. KL uses two endpoints per enclosure. Drift uses squared Frobenius contributions. Steering uses the joint, full-precision and no-edit margins. Ties need equal exact KL endpoints. The sign-flip comparison uses lower bounds on paired gains for a conservative exact test. |
| Perturbations | Full ID-indexed feature and prediction replays. Channel-pair permutations carry the selector weights with the features. Gain-unit changes alter representation and apply the inverse decode to weights while keeping physical operands fixed. |

The synthetic receipt exercises both null families, 12 block grades and the pooled grade, the physical and quality prerequisites, and all 4,096 flips in each Holm comparison. It establishes local grader composition. The recorded spatial receipt remains a separate hardware control.
