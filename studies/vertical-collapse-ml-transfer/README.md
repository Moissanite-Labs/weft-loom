# Replaying the compression study

This package tests when pruning and rounding preserve selected outputs in small neural blocks. Readers can reproduce the paired trials, check the exact fractions and replay the proofs.

Start with [the findings](FINDINGS.md) or [the full report](VERTICAL_COLLAPSE_ML_TRANSFER_REPORT.md). The report separates rules that follow from the construction from comparisons that could have gone either way.

## Reproduce the results

Run these commands from this directory with the system interpreter and the proof toolchain pinned in `lean/lean-toolchain`. The scripts use only the standard library. The build uses the core library and local sources.

```sh
export PYTHONDONTWRITEBYTECODE=1 CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=4 MKL_NUM_THREADS=4 NUMEXPR_NUM_THREADS=4
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B replay.py
python3 -I -B check_modes.py
python3 -I -B -W error verify_exact_oracle.py
bash lean/check.sh
```

The replay uses a temporary directory. It compares all generated tables and the independent check transcript byte for byte. The mode check repeats this under isolation, optimisation and warnings treated as errors. The proof check recreates `lean/.lake/`. Its build timings can vary.

For a separate copy of the tables, give `study.py` a destination outside this directory. With no argument it writes beside the script. The saved transcript comes from `verify_exact_oracle.py`, which reads the tables without importing the experiment.

## Trace a result

| File | What it contains |
|---|---|
| `PREREGISTRATION.json`, `PREREGISTRATION.sha256` | Frozen seeds, budgets, comparison directions, test family and failure criteria |
| `pairs.csv`, `primary.csv` | Left and right values per seed, then signs, ties and adjusted probabilities per contrast |
| `channels.csv`, `inputs.csv`, `residual.csv` | Channel parameters, calibration and test inputs, effective gates and squared errors |
| `cuts.csv`, `spread.csv` | Load and counter-cut checks, plus the separate variance experiment |
| `rank.csv`, `controls.csv` | Flattened coordinates, ranks, witnesses and fixed examples |
| `sign.csv` | Stresses, equilibrium residuals, curvatures and gains |
| `thresholds.csv`, `column.csv`, `cusp.csv` | Labels, removal schedules, curvature, root bounds and accuracy |
| `mode_checks.json`, `oracle_replay.txt` | Per-mode status, table hashes, independent checks and descriptive counts |
| `lean/Transfer.lean`, `lean/Check.lean`, `lean_replay.txt` | New proofs, dependency queries and full build and replay output |

Integers and fractions are exact. Vector entries are space separated. Matrices run across rows first. An empty witness means the corresponding space has no such direction. The release field applies only at the unpenalised fold.

The mathematics is N0. The transfer and its checks are N1. The source manifest digest is recorded in the registration. The reused proof files are unchanged copies.
