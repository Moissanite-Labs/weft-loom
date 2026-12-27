# Avian continuum latency and compute study

This directory studies how far a turn signal travels through a flock-inspired
update rule before it fades, and what the candidate operators cost to run. It
combines analytic derivations, a Lean 4 proof file and CPU measurements on
eight seeds. It makes no claim that flocks minimise latency.

## Files

* `AVIAN_CONTINUUM_REPORT.md`: derivations, sources, definitions T1 to T4, failure criteria.
* `FINDINGS.md`: the results in brief.
* `run_benchmarks.py`: the experiment driver.
* `results.json`: per-seed records.
* `verify_exact_oracle.py`: independent algebra, counterexample and integrity checks.
* `lean/AvianContinuumLatency.lean`: 29 theorems, no sorry, Lean 4.37.1.
* `SHA256SUMS`: checksums except itself.

## Headline results

* On a path of diameter 128 the inertial update crossed half the uniform level in 105 steps; the heat update needed 4,359.
* Calibrated accuracy was .7537 for the best method versus .5007 for the baseline across graphs and sizes.
* All six paired tests give p=.0078125, Holm-adjusted p=.046875.
* The Lean file builds with 29 theorems and zero sorry.

## Reproduction

Set `PY` to a Python 3 interpreter with NumPy, SciPy and PyTorch installed, then run from this directory:

```bash
sha256sum -c SHA256SUMS
"$PY" -I -B verify_exact_oracle.py
"$PY" -I -O -B verify_exact_oracle.py
"$PY" -I -B -W error verify_exact_oracle.py
(cd lean && lake build)
```

The oracle prints one PASS line and exits 0 in all three modes. The reference
stack used NumPy 2.5.5, SciPy 1.18.1 and PyTorch 2.15.0 with CUDA hidden.
