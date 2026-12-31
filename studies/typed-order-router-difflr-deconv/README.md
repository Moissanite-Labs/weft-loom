# Typed-order routing, equal-clock expansion and blind deconvolution

This study reports three preregistered experiments on synthetic sequence tasks. A typed-order router dispatches each input row to an exact solver or a neural lane. An equal-clock race compares scratch, shared-LR and differential-LR training, plus a differential-LR arm with routed inference, on a laptop GPU.

A blind deconvolution test checks whether noise levels can be estimated from calibration data alone. All three recorded gates passed in this locally preregistered, bounded pilot, and each section states its limits next to the scores. The design seal has no external timestamp.

## Typed-order router

The router reads a single prefix of a row and assigns it to one of four classes: copy, graph reachability, and two group-product tasks. It scored 1.000 routing accuracy at every held-out length (L = 24, 64, 128, 256).

Mean pooling over the token bag scores 0.500, which is the ceiling for equally likely labels with identical ordered input laws. Hybrid algorithmic accuracy was 1.000 at every length against 0.018-0.038 for the neural lane at matched backbone compute. The hybrid dispatch uses hand-built features tailored to the generator and exact solvers for the generator-defined algorithmic classes; this is not learned untyped intent.

Null controls stayed at chance: 0.493 balanced agreement on rewired reachability, 0.021 on scrambled S4xZ2 tables and 0.008 on scrambled S5 tables, against reference probabilities 1/2, 1/48 and 1/120. These are designed chance sanity controls, not solver-performance evidence; the reach null is the unswitched count (512 minus switches per cell). The exact rational box-separation margins for the four centroids are 511/9680, 9/220, 3499/2420 and 309/220.

A post hoc counterfactual changes the serialization convention while keeping every answer identical. Routing accuracy drops to 0.000 across 18,432 algorithmic rows. The router detects the serialization convention rather than untyped intent, and the benchmark supplies no evidence of routing on arbitrary untyped data.

## Equal-clock expansion race

Four arms trained under a synchronized 45-second clock on an RTX 3080 Laptop GPU, three seeds each. Mean validation NLL in nats per symbol was 1.801105 for scratch (A), 1.745072 for shared-LR expansion (B), 1.744713 for differential LR (C) and 1.740870 for differential LR with routed inference (D). C and D have the same training update rule; D changes the live inference probe only. There is no separate braid in the implementation, and the small measured C/D NLL difference cannot be attributed to a distinct training or routing mechanism.

D routed inference reached 1.000 algorithmic accuracy at L = 128 and 256. The archived +98.18 percentage-point difference compares D routed inference against A neural-only inference at L = 256; A, B and C also reach 1.000 on all three algorithmic classes at both lengths on every seed when scored with the same router and exact solvers. It is an inference-policy difference, not a learned D-arm advantage. Maximum birth shock is 0 by the zero-initialized newborn readout.

Board energy measured through NVML gave A 8,130, B 11,113, C 10,914 and D 11,103 tokens per joule. All expansion arms were roughly 34–37% above A; B was slightly above D. A trains two branches for all 45 seconds, while B/C/D train one for the first 18 seconds. This warm-phase difference confounds attribution to any routed inference or coprocessor mechanism.

Scope note: these figures cover GPU board power only, including idle intervals. They exclude CPU solver energy, system power, cooling and evaluation, so they do not establish a whole-system energy advantage or faster standalone inference.

The predicted Trap 5 penalty did not materialize on this short schedule. B already beat A by -0.0560 nats, and C beat B by only -0.000359 nats with 2/3 paired seed wins. Three paired seeds support descriptive comparisons only.

## Blind deconvolution

The blind SURE and empirical-Bayes estimator fits one shrinkage gain from independent noise-only blanks and calibration rows, with no true SNR, test target or clean calibration signal. Across all 20 (channel, width, SNR) settings the worst blind/oracle MSE ratio was 1.001683 against a registered limit of 1.15.

The first scoring pass used the wrong numerator for the non-identity channel; it was corrected after scoring began. `results/posthoc_invalid_gain.json` preserves the invalid first-pass values (worst ratio about 1.141 versus 1.001683 after correction; both meet the registered 1.15 relative-MSE threshold).

The affine rule lambda' = 2*lambda + 1 scored at least 166x higher MSE than the blind estimator at SNR 1000, matching the exact rational analysis.

The result does not transfer to language-model loss. Blind shrinkage raised mean NLL in all 20 arm-by-SNR front-end combinations on the frozen sequence models. The deconvolution verdict is restricted to the registered MSE tests.

## Verification

Run from this directory. The verifiers use only the Python standard library and local files.

```bash
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B verify_exact_identities.py
python3 -I -B verify_results.py
python3 -I -B check_r4.py
```

verify_exact_identities.py proves the algebraic identities over exact rationals, with no floats and no bare asserts. check_r4.py reruns it under three interpreter modes and requires exit code 0, empty stderr and byte-identical stdout each time; R4.json records the flags and digests.

verify_results.py rechecks every receipt against the frozen preregistration, whose SHA-256 is bc764068d587c26bee249475b0dfb785817feeb78554fa8cc2efbf899523fe15. The preregistration was sealed locally before scoring and has no external timestamp.

The optional CPU numerical replays use NumPy: `python3 -I -B deconvolution.py` and `python3 -I -B posthoc_order.py`. GPU reproduction uses `bash run_guarded.sh` on the specified Linux RTX 3080 host with the guard, virtual environment and resource locks described by that script; the host-local guard is not included, so the GPU run cannot be reproduced from this package alone. The exact receipt checks do not rerun the GPU measurements.

## Status and disclosure

Locally preregistered pilot; design seal has no independent timestamp. AI-assisted research under human direction. The finite synthetic benchmark does not establish trained routing or general model performance.

## Files

| File | What it contains |
| --- | --- |
| PREREGISTRATION.json | Frozen protocol, seeds, gates and failure rules |
| race.py, streams.py, analysis.py | Guarded training race, stream generator and scoring |
| deconvolution.py | Blind estimator simulation on CPU |
| posthoc_order.py | Post hoc serialization counterfactual |
| verify_exact_identities.py | Exact rational certificates |
| verify_results.py | Receipt consistency checks |
| check_r4.py | Three-mode verifier receipt |
| run_guarded.sh | Resource-guarded launcher for the GPU race |
| results/ | Per-arm, router, deconvolution and verdict JSON receipts |
| R4.json | Three-mode stdout digests for the exact verifier |

No model weights or run logs are included. Every JSON receipt is below 35 KB.
