# Replaying the checkpoint experiments

This archive tests when recomputing a discarded state saves work or preserves accuracy. It gives researchers the schedules, paired observations and proofs needed to check the comparisons.

[FINDINGS.md](FINDINGS.md) summarises the results. The [study report](PEBBLING_ML_TRANSFER_REPORT.md) defines the slot rules, workloads, costs and limits of the conclusions.

## Reproduce the results

Run these commands from the archive root. The recorded environment used Python 3.14.8 with its standard library and Lean 4.37.1 with Init. The proof build needs the pinned toolchain installed. The numerical study uses no external packages.

```sh
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B replay.py
python3 -I -B check_modes.py
./lean/check.sh
```

The first replay rebuilds all nine tables in a temporary directory. It checks their bytes against the archive and compares the independent checks with `oracle_replay.txt`. A discrepancy stops the run. Numerical byte identity was tested on one host. Different math libraries may change the last digits.

The mode check starts isolated processes with normal settings, optimisation and warnings treated as errors. It writes `mode_checks.json` if the receipt changes. The proof check creates a local build directory. Use a working copy to keep the archive unchanged.

To produce new tables in a separate directory and check them directly, run

```sh
python3 -I -B study.py results
python3 -I -B verify_exact_oracle.py results
```

## Data guide

| File | Unit of observation |
|---|---|
| `PREREGISTRATION.json` | Frozen seeds, hypotheses, costs, tests and rejection rules |
| `schedules.csv` | One depth and slot budget, including both reach limits and exact move gaps |
| `activation.csv` | One seed, chain, budget and policy, with work, peak slots, timing estimates and gradient error |
| `drift_scan.csv` | One balanced reset count at one seed and depth |
| `drift.csv` | First passing count compared with the path rule for each slot budget |
| `kv.csv` | One 32-query batch per seed, task and cache policy, including prefill |
| `intervals.csv` | One interval per seed and task with calibration, error, service cost and storage demand |
| `optima.csv` | Four fixed choices and the lowest observed cost among 64 intervals |
| `paired.csv` | Both observations and their signed difference for each primary pair |
| `primary.csv` | One registered test with exact probabilities, adjusted probability and verdict |

Empty numerical cells indicate an infeasible or inapplicable measurement. Lower scores are better. Differences subtract the baseline from the candidate. The arithmetic in `p` and `holm` uses exact fractions.

## Proofs and credit

`lean/PathCore.lean` contains selected source proofs. `lean/Transfer.lean` proves the schedule comparisons, layer identities and interval bounds. `lean/Check.lean` lists every named theorem. The build and fresh kernel checks are recorded in `lean_replay.txt`.

N0 denotes prior work, including Bennett pebbling, Griewank and Walther's `revolve`, RevNet and the arithmetic-geometric mean inequality. N1 denotes the combined paired experiments and Init-only proofs. There is no N2 claim.
