# When a falling loss hides a growing state

This study lets machine learning researchers test how feedback changes a recurrent state, a routing choice or a learning update. In one run the visible loss fell to `15/65536` while the largest state coordinate reached `15360`.

These synthetic CPU-only transfer experiments test whether formal control laws appear in controlled discrete machine learning (ML), state-space model (SSM) and feedback loops. The inputs are generated locally. The study makes no claims about large pretrained language model (LLM) weights or GPU wall-clock speedups.

[Findings](FINDINGS.md) gives the results and exceptions. The [report](CONTROL_ML_TRANSFER_REPORT.md) connects each score to its assumptions and proofs. The [paired results](data/pairs.csv) retain all 400 observations, including ties.

## Reproduce the results

Run from this directory with Python 3.11 or later and its standard library. The replay checks the file inventory, rebuilds eleven tables in temporary directories and compares bytes across three interpreter modes. It also changes one value in a copy of each table to test whether the independent checker rejects it.

```
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=4 PYTHONDONTWRITEBYTECODE=1
sha256sum -c SHA256SUMS
./replay.py
```

For the full replay, use a local installation of Lean 4.37.1 with the kernel checker at `$HOME/.local/bin/leanchecker`. The proof transcript includes a toolchain banner for 64-bit x86 Linux.

```
./replay.py --lean
```

For proofs alone, run `./lean/check.sh`. It checks the companion digests, rebuilds with warnings treated as errors and rechecks every compiled module in a fresh kernel. A separate pass prints the axioms of each named theorem. The script removes the build directory on exit.

## Evidence

| Files | Contents |
|---|---|
| `PREREGISTRATION.json`, `PREREGISTRATION.sha256` | Draws, horizons, scores, forecasts and the family of 25 tests |
| `study.py`, `verify_exact_oracle.py` | Generator and independent checker. Both take an optional table directory and default to `data/`. |
| `data/states.csv`, `data/probes.csv` | Visible and hidden coordinates, plus the effect of adding a sensor |
| `data/routes.csv`, `data/prediction.csv` | Switching trajectories and prediction errors after true and false route changes |
| `data/bands.csv`, `data/ports.csv` | Residual signals, feedback inputs, gains and energy |
| `data/limits.csv`, `data/weights.csv` | Exact stability margins and parameter histories |
| `data/observer.csv` | Applied commands, estimates and true states |
| `data/contrasts.csv` | Sign counts, mean differences and exact probabilities before and after Holm correction |
| `check_modes.py`, `mode_checks.json`, `oracle_replay.txt` | Byte comparisons, digests and independent checks of 12,945 rows |
| `lean/Transfer/`, `lean_replay.txt` | Transfer proofs and the full theorem audit |
| `SHA256SUMS` | Checksums for every other file |

## Source and scope

[Foundation-0/definition#60](https://github.com/Foundation-0/definition/pull/60) supplies the control theory. The 34 companion modules match the source digests in `lean/companion.sha256`. All proof dependencies are local or part of the core library.

N0 covers known control laws and statistical methods. N1 covers the combination of these laws with the specified learning tasks, proofs and paired tests. These labels make no claim of priority. The proofs apply to the stated equations. They do not certify the Python programs.
