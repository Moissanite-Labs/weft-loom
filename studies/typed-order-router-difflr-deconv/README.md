# Typed-order routing, equal-clock expansion and blind deconvolution

This study reports three preregistered experiments on synthetic sequence tasks. A typed-order router dispatches each input row to an exact solver or a neural lane. An equal-clock race compares four capacity-expansion training rules on a laptop GPU.

A blind deconvolution test checks whether noise levels can be estimated from calibration data alone. All three registered gates passed, and each section states its limits next to the scores.

## Typed-order router

The router reads a single prefix of a row and assigns it to one of four classes: copy, graph reachability, and two group-product tasks. It scored 1.000 routing accuracy at every held-out length (L = 24, 64, 128, 256).

Mean pooling over the token bag scores 0.500, which is the ceiling for equally likely labels with identical ordered input laws. Hybrid algorithmic accuracy was 1.000 at every length against 0.018-0.038 for the neural lane at matched backbone compute.

Null controls stayed at chance: 0.493 balanced agreement on rewired reachability, 0.021 on scrambled S4xZ2 tables and 0.008 on scrambled S5 tables, against reference probabilities 1/2, 1/48 and 1/120. The exact rational box-separation margins for the four centroids are 511/9680, 9/220, 3499/2420 and 309/220.

A post hoc counterfactual changes the serialization convention while keeping every answer identical. Routing accuracy drops to 0.000 across 18,432 algorithmic rows. The router detects the serialization convention rather than untyped intent, and the benchmark supplies no evidence of routing on arbitrary untyped data.

## Equal-clock expansion race

Four arms trained under a synchronized 45-second clock on an RTX 3080 Laptop GPU, three seeds each. Mean validation NLL in nats per symbol was 1.801105 for scratch (A), 1.745072 for shared-LR expansion (B), 1.744713 for differential LR (C) and 1.740870 for the braided routed arm (D).

D reached 1.000 algorithmic accuracy at L = 128 and 256, a gain of +98.18 percentage points over A at L = 256, with 0 maximum birth shock.

Board energy measured through NVML gave D 11,103 tokens per joule against 8,130 for A, a +36.57% difference.

Scope note: these figures cover GPU board power only, including idle intervals. They exclude CPU solver energy, system power, cooling and evaluation, so they do not establish a whole-system energy advantage or faster standalone inference.

The predicted Trap 5 penalty did not materialize on this short schedule. B already beat A by -0.0560 nats, and C beat B by only -0.000358 nats with 2/3 paired seed wins. Three paired seeds support descriptive comparisons only.

## Blind deconvolution

The blind SURE and empirical-Bayes estimator fits one shrinkage gain from independent noise-only blanks and calibration rows, with no true SNR, test target or clean calibration signal. Across all 20 (channel, width, SNR) settings the worst blind/oracle MSE ratio was 1.001683 against a registered limit of 1.15.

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
