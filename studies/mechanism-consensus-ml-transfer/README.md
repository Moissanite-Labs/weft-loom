# Replaying the agent study

This package lets researchers check when a judge, bidder, worker or verifier can change a group decision. It contains synthetic inputs, exact results and Lean proofs. Everything runs locally on CPU.

[Findings](FINDINGS.md) summarises the results. The [report](MECHANISM_CONSENSUS_ML_TRANSFER_REPORT.md) gives each comparison, its assumptions and the theorem used. N0 denotes established results. N1 denotes this combination of proofs and experiments. Neither label claims research priority.

The companion pure-mathematics formalisation is at [Foundation-0/definition#58](https://github.com/Foundation-0/definition/pull/58).

## Check the package

Run from the directory containing this file. The recorded run used Python 3.14.8 with its standard library, Bash, GNU utilities, Lake and Lean 4.37.1. The toolchain must be installed and the Lean checker must be available at the path used in `lean/check.sh`.

```bash
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2
export PYTHONDONTWRITEBYTECODE=1
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B verify_exact_oracle.py
python3 -I -B check_modes.py
bash lean/check.sh
```

The oracle reconstructs the eight CSVs from the registered inputs and compares every byte. The mode check runs the study and oracle in separate temporary directories, compares each run with the packaged files and writes `mode_checks.json`. The receipt includes the Python version. Using another version can change its checksum.

To regenerate the CSVs and `oracle_replay.txt` in a new directory, run the following commands. Omitting the directory replaces the packaged copies.

```bash
out="$(mktemp -d)"
python3 -I -B replay.py "$out"
cmp "$out/oracle_replay.txt" oracle_replay.txt
```

The Lean check removes `lean/.lake/build`, checks source identity, builds with warnings fatal and rechecks the kernel environment from scratch. It prints axiom dependencies for every named theorem. The recorded output is in `lean_replay.txt`. The checksum list excludes itself, build caches and Python bytecode caches.

## Reading the data

The seed and zero-based case number identify a case within each experiment. The four experiments draw separate random streams. Each row keeps the paired rules together. Fractions use reduced numerator and denominator. A vertical bar separates vector entries.

| File | Contents |
|---|---|
| `PREREGISTRATION.json` | Draw order, rule completions, report spaces, comparison directions and tests |
| `judges.csv` | Five draws, response IDs, unresolved results and bit masks of judges who can gain |
| `slots.csv` | Three values, payments, best unilateral gains, total charges and shared-outcome revenues |
| `dispatch.csv` | Task lists then worker lists, assignments by task, stable partners and blocking pairs |
| `verifiers.csv` | Votes for zero and one, conflicts and a separate population m for quorum feasibility |
| `quorums.csv` | All ordered quorum pair counts, safety, availability and certificates per vote check |
| `boundaries.csv` | Fixed examples, small exhaustive checks and arithmetic certificates |
| `seed_metrics.csv` | Exact means for each paired seed |
| `contrasts.csv` | Left and right means, differences, sign counts and raw and corrected probabilities |

In each mask, bit i marks participant i. The voting columns follow plurality, Borda, runoff, Condorcet with fallback and median. Only the first four can be unresolved. The restricted mask allows only reports with a single peak on the axis. Binary gain is a separate indicator.

In dispatch, a dash denotes an empty list and `-1` an unmatched agent. A blank gain field excludes an odd case from the complete-market comparison by design. The two verifier modes labelled `locked` and `crash` differ in whether a faulty verifier casts one vote or stays silent.

## Proofs and measurements

The library starts at `lean/Transfer.lean`. The four files directly inside `lean/Transfer/` prove the application results. The source library lives in `lean/Transfer/Source.lean` and its matching directory. Reversing the import prefix restores the hashes recorded in `lean/source_manifest.txt`.

The Python implementation has an independent executable check. The Lean proofs apply to the mathematical operators. They do not certify the Python interpreter, a deployed voting service or the quality of any model response.
