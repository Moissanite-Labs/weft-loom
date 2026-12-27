# Exact thresholds in synthetic ML systems

This study lets ML researchers replay four tests of when error grows, a correct trace disappears or a shortcut expert takes over. It includes Lean proofs, a CPU simulator and a separate checker for every recorded result.

[Findings](FINDINGS.md) gives the outcomes. The [technical report](BIO_THRESHOLD_ML_TRANSFER_REPORT.md) gives the equations, evidence limits and exact probabilities for all 20 comparisons. The operators come from `Foundation-0/definition#56`. N0 denotes the source laws and N1 their combination here. No trained model was evaluated.

## Reproduce the study

Run from this directory. The recorded environment used Python 3.14.8 with only its standard library, Lean 4.37.1, Bash and GNU core utilities. The proof audit expects the matching leanchecker in `$HOME/.local/bin`. No network or accelerator is needed with the toolchain installed.

```bash
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2
export PYTHONDONTWRITEBYTECODE=1 LEAN_NUM_THREADS=2
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B replay.py
python3 -I -B verify_exact_oracle.py
python3 -I -B check_modes.py
bash lean/check.sh
```

`replay.py` regenerates the seven CSVs and oracle receipt in a temporary directory and compares their bytes with this copy. To keep another run, use `python3 -I -B replay.py --output ../new_run` with a directory outside this package. The simulator alone accepts an output directory as its first argument.

`check_modes.py` runs isolated Python normally, with optimisation and with warnings as errors. It refreshes `mode_checks.json`, including seven rejection tests on altered copies. Run the checksum check first because Python versions can change the environment record.

`lean/check.sh` rebuilds from an empty build directory, runs the kernel checker with `--fresh` and generates an independent axiom query for every named theorem. The proof library imports only local modules and Lean's Init. The audit uses Lean's inspection tools separately.

## Read the evidence

| File | Content |
|---|---|
| `PREREGISTRATION.json` and its digest | Seeds, paired inputs, endpoints, forecasts and rejection rules |
| `study.py` | Integer and rational simulation, sign tests and Holm correction |
| `routing.csv` | Injected faults and ten outputs at steps 6 and 24 |
| `drift.csv` | Two channels before each update, the rates and intervention flag, then the final state |
| `sequence.csv` | Counts of exact, repairable and other traces, including round zero |
| `groups.csv` | Local shares, variance, retention and pooled result |
| `modules.csv` | Input and gate per module, removal, pruning history and final core |
| `pairs.csv` | Both scores and signed benefit for every seed and comparison |
| `contrasts.csv` | Exact medians, signs, probabilities, forecasts and decisions |
| `oracle_replay.txt` | Independent checks of the ledgers and source examples |
| `lean_replay.txt` | Build, kernel and axiom records |

The [library root](lean/Transfer.lean) proves the routing reversal and verifier example. The four files directly under `lean/Transfer/` contain the domain proofs. `Source/` carries the upstream theory with local import paths and three selected certificates in `Examples.lean`. The manifest excludes build and Python caches.
