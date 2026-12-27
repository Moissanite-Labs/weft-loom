# When geometry changes a learning rule

This study lets researchers test how a geometric constraint changes a codebook, a quantizer, a rotation update or a sparse network edit.
A golden step won all 16 comparisons with a fixed online grid. Giving the grid the final slot count reversed all 16 results.

[Findings](FINDINGS.md) gives the counts and exceptions. The [report](PACKING_GYRO_FAB_ML_TRANSFER_REPORT.md) gives the equations, experiments, proofs and limits. All inputs are synthetic. The study uses integers and fractions on the CPU.

## Replay

Run from this directory with Python 3.11 or later and its standard library. The first command checks every file, rebuilds the ten tables in temporary directories and compares the results and independent checks byte for byte in three interpreter modes.

```
./replay.py
```

For the full replay, install Lean 4.37.1 with the kernel checker in `$HOME/.local/bin`. The next command also builds the proofs from scratch, checks every declaration in a fresh kernel and compares the proof transcript. The script removes the generated build directory on exit. The recorded toolchain banner is for 64-bit x86 Linux.

```
./replay.py --lean
```

For proofs alone, run `./lean/check.sh`. It verifies the source digests, treats build warnings as errors and prints the axioms for each named theorem. The temporary audit reads compiler metadata. The proofs themselves use only the core library and local imports.

## Evidence

| Files | What to check |
|---|---|
| `PREREGISTRATION.json`, `PREREGISTRATION.sha256` | The locked draws, scores, forecasts, tie rule and family of 20 tests |
| `study.py`, `verify_exact_oracle.py` | Generate results and check them independently. Both accept an optional table directory. The default is this directory. |
| `phases.csv` | Circular gaps, repeated slots, near returns and error for each prefix |
| `packing.csv`, `guards.csv` | Minimum distance, contact count, density, scale and failed separation probes |
| `blocks.csv`, `quantization.csv`, `lookup.csv` | Winning integer codes, reconstruction errors and bounds for curved tables |
| `steps.csv`, `edits.csv` | State transitions, step sizes, energy, support errors and their coordinates |
| `pairs.csv`, `contrasts.csv` | All 320 pairs and the 20 sign tests with adjusted probabilities |
| `lean/Transfer/`, `lean_replay.txt` | The 35 transfer theorems and audit of all 489 named theorems |
| `check_modes.py`, `mode_checks.json`, `oracle_replay.txt` | Mode comparisons, digests and independent verification counts |
| `SHA256SUMS` | Digests of all other files, including the recorded results |

Each pair uses one seed on both sides. Lower scores win. A positive effect means the left side scored lower. The forecast column records the expected side before the run. Some scores measure a failure, a threshold or a change of sign. The report explains how to read them.

## Source

The [Foundation-0/definition#59](https://github.com/Foundation-0/definition/pull/59) study `studies/packing-gyro-fabrication/` supplies the mathematics. The 16 files under `lean/PackingGyroFab/` match that study's source manifest byte for byte. The extracted digests are in `lean/companion.sha256`. The certificate suite is unnecessary for these proofs. No sibling checkout or external data is needed.
