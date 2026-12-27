# Switching, damping and compute allocation in learning

This study tests when alternating updates improve tracking, game optimisation and compute allocation. It gives researchers 16 paired trials per setting, exact algebra and counterexamples to broader claims.

The diagonal filter won on both regression tasks. A rotating damper beat two game solvers, but noise and the way we counted evaluations changed the comparison with Hamiltonian descent. The claimed doubling of throughput needs a particular cost function.

## Read the results

| File | Contents |
|---|---|
| [Findings](FINDINGS.md) | Main effects, reversals and limits |
| [Report](FLOQUET_ML_TRANSFER_REPORT.md) | Equations, comparison boundaries, results by task and proof guide |
| [Registration](PREREGISTRATION.json) | Frozen seeds, budgets, candidate settings, stopping rules and sign tests |
| [Primary comparisons](primary.csv) | Both means, paired median differences, signs and exact adjusted probabilities |
| [Calibration](calibration.csv) | Every validation score and the chosen setting |

The raw results are in `regression.csv`, `games.csv`, `oscillator.csv`, `training.csv` and `allocation.csv`. Two later checks in `fixed_controls.csv` and `mixed_controls.csv` have no role in the primary tests. Each seed indexes a complete problem, including its random inputs.

## Reproduce the study

The `.py` files use only the standard library, tested with interpreter version 3.14.8. The proof toolchain is pinned to 4.37.1. The study runs on a CPU. All scripts resolve data relative to their own location. Use a copy if you want to keep the original timing log and file digests.

1. Check the file digests against `SHA256SUMS`. The separate `PREREGISTRATION.sha256` covers the design alone.

2. Run `verify_exact_oracle.py` for the algebra, budget checks and an independent enumeration of the sign tests. Run `check_modes.py` for a quick comparison across interpreter modes.

3. Run `replay.py` to regenerate all nine tables in temporary directories and compare their bytes. It writes `mode_checks.json` and `oracle_replay.txt`. Running `study.py` directly replaces the tables.

4. Run `lean/check.sh` to build the proofs, replay them in a fresh kernel and check the dependencies of every theorem. The captured output is in `lean_replay.txt`.

The scripts check the registration digest before using the design. A digest can detect edits. It cannot independently date a registration.
