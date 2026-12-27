# Sequence operators under time, delay and memory limits

This package tests five ways to carry information through a sequence or a decode pipeline. It gives researchers a small CPU benchmark, exact checks and 37 proofs about the update rules. The workloads are synthetic.

A centred step stayed stable where one-sided friction failed. The diagonal filter still made fewer tracking errors. A table of the last values answered every retrieval query with 14 slots. The scheduler saved time on simulated traces, with a large penalty for setting the buffer limit too low.

## Reading the results

- [Findings](FINDINGS.md) gives exact counts and the decisions on each claim.

- [Report](AVIAN_ML_SYNTHESIS_REPORT.md) connects the mathematical hypotheses to the code. It gives the task definitions, cost assumptions, limits and comparisons.

- [Registration](preregistration.json) fixes the experimental family. [Results](results.json) stores the seed scores, fitted weights, resource counts, schedule traces and all 1,988 contrasts.

- [Formal results](lean/SequenceTransfer.lean) use only the core library. The [proof log](lean_replay.txt) and [numerical replay](oracle_replay.txt) record separate checks.

## Reproduction

Run from this directory with Python 3.12 or later and Lean 4.37.1. The recorded run used Python 3.14.8. The scripts use the standard library. The first command checks the untouched files. The benchmark replaces the result file.

```sh
sha256sum -c SHA256SUMS
python3 -I -B run_benchmarks.py
python3 -I -B verify_exact_oracle.py
./lean/check.sh
```

For all three interpreter modes, `./check_replay.sh` works in a temporary directory and compares each run against the saved results. It also checks exit status, empty error output and identical standard output. The floating point calculations can vary across platforms.

## Looking up a comparison

In `results.json`, each entry in `cells` names a task, setting and metric. Its `scores` arrays follow seed order. Each entry in `tests` points to a zero-based cell index. Differences are first arm minus second arm. The three counts in `wtl` give wins, ties and losses. Rational strings preserve exact differences and probabilities.

The 16 seeds are the units of inference. Even unanimous signs cannot reach 5% after the registered correction. The performance tables describe these samples.
