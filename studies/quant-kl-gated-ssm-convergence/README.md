# Quantization-Step Non-Commutativity and KL-Gated Recurrent Updates

Status: exploratory study. One sealed run of exact rational checks and archived device measurements for a quantized recurrent state-space update, plus a CPU-only replay that rechecks every archived number without executing device code.

## Question

Does a quantized recurrent update keep its error bounds when the rounding step and the diagonal gate do not commute, and do KL-penalized policy updates converge where the free update does not?

## Preregistration

`bundle/DESIGN.md` fixed the decision rules, seeds and tolerances before device execution. Its SHA-256 is pinned inside the archived results file, so the rules in force at run time are the rules in this record.

## Key results

- The rounding step and the diagonal gate do not commute. A rational plane rotation with cosine 3/5 and sine 4/5 gives a combined erase and decay discrepancy of 209/1000 on a 4-dimensional test. A repeated gate pair allows the same rotation exactly, and transported permutation gates give zero discrepancy.
- On spike inputs, E4 R4, E4 R16 and E2 R16 lowered both error measures; the same arms raised both on the matched inverse input. E2 R4 failed in both directions.
- The reverse KL penalty and the squared log penalty beat the free step in every cell. Neither restored zero divergence within the 1e-12 tolerance.
- Upward E2 rounding ratchets: a coordinate at 49 with zero writes, no erase and decay 999/1000 rounds to 54 on the first step and stays there while the exact state tends to zero. Upward E2 uses float64 updates after a CPU pilot overflowed single precision, which limits attribution for that arm.
- Chunk parity passed for single precision and failed for brain floating point. No arm kept drift below 0.1 at every checkpoint.
- The exact suite covers rank-1 state updates in compact WY form and symmetric positive definite pivot and inverse checks, all in rational arithmetic. The mutation matrix killed 212 of 212 mutants (176 input and 36 source) across 3 interpreter modes with 8 usage probes and no cache files.
- Device custody: one 8 GiB SM_86 run of 80.64682 seconds is archived in `bundle/gpu_results.json`. The device supervisor is archived unmodified and the replay never executes it.

## Replay

```bash
cd studies/quant-kl-gated-ssm-convergence/bundle
CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 python3 -I -B run_r4.py --check --jobs 2
sha256sum -c SHA256SUMS.txt
```

Expected: `R4 CHECK PASS modes=3 usage=8 mutants=212 killed=212 survivors=0 misattributions=0 exception_only=0 inputs=176 sources=36 asserts=0 exact_floats=0 clean=PASS PYCACHE=0` and 14/14 OK from the manifest check. The replay rechecks the archived measurements on CPU and runs no device code.

## Contents

All sealed files sit in `bundle/` so the replay inventory check sees exactly the manifested set.

- `MANUSCRIPT.md`: derivations, exact witnesses and the experiment record
- `STUDY_REPORT.md`: results tables and per-test decisions
- `DESIGN.md`: decision rules fixed before device execution
- `exact.py` and `independent_checks.py`: rational witnesses and independent recomputation
- `report.py` and `assemble.py`: report rendering and certificate assembly
- `verify_nvidia_convergence.py`: certificate and custody verification
- `mutate_nvidia_convergence.py`: the 212-mutant matrix
- `run_r4.py`: mode parity, usage trials and manifest seal
- `gpu_validate_nvidia_convergence.py`: archived device supervisor, not executed by the replay
- `gpu_results.json`: archived device measurements
- `nvidia_convergence_certificates.json`: sealed certificate
- `R4_RECEIPT.json` and `SHA256SUMS.txt`: replay receipt and manifest

## Limits

The evidence covers synthetic operators only. No deployment failure or training outcome is inferred. The scale estimates cannot establish prediction accuracy from scales alone. Device memory sampling can miss short peaks. The float64 updates in the upward E2 arm limit attribution for that arm. Nothing here has been refereed and no priority is claimed.

## Disclosure

This record was drafted and run with AI assistance under human direction. Posted via an automated research workflow on behalf of ahrazzle.
