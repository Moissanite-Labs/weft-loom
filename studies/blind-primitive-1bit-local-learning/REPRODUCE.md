# Reproducing the measurements

Run the commands from the directory containing this file. The tested environment used x86-64 Linux, Python 3.14.8, g++ 16.2.1 with C++17 and Lean 4.37.1. There are no third-party Python packages, external training data or additional Lean libraries. The project pins the proof toolchain. The experiments need a writable temporary directory.

## Full replay

```sh
export CUDA_VISIBLE_DEVICES=""
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1
export LEAN_NUM_THREADS=2
sha256sum -c SHA256SUMS
python3 -I -B run_all.py
python3 -I -O -B run_all.py
python3 -I -B -W error run_all.py
```

Each invocation compiles the two programs in temporary storage and reruns synthesis, shortlisting, rate selection, all paired tests, the exact oracle and a separate baseline audit. The search is serial. The benchmark controller uses three single-threaded workers and collects results in a deterministic order. Run the modes sequentially.

The harness compares every byte of the regenerated results against the published file before invoking the two independent checks. No reference file is overwritten. A mismatch raises an error even under optimization. All three modes produced this output on the tested host.

```text
Exact checks passed for 91520 scalar transitions and 176 binary trajectories.
Python baseline trajectories checked: 56
24 seeds, T1/center D4/center
64 seeds, Q1/SGD Q1/CHL Q1/Adam Q1/FA
OUTCOME_A 966332e15dd1ebd532d0c1adbf0f2f4daf336f3dc08866c9ad7b00c1c1c5f297
```

## Independent checks

```sh
python3 -I -B -W error verify_exact_q.py
python3 -I -B -W error check_lean.py
```

The integer and fraction oracle needs only the published observations. It imports no benchmark module. The baseline audit in the full replay independently implements the reference proposals and compares hits, accepted writes and effective changes on the first seed of each condition. There are 50 original and six follow-up reference runs.

The proof check builds the library, lists the transitive axiom dependencies of each of its 25 theorems and replays the module in a fresh kernel. The audit admits only propositional extensionality and quotient soundness. To run the build and kernel replay directly, use the pinned toolchain from the project directory.

```sh
cd lean
lake build
lake env leanchecker --fresh AntiPriorMLRule
```

The package and module names agree, so omitting the final module argument also works. Build products belong under the generated cache directory. The manifest covers the distributed source, documentation, project configuration and measurements. It excludes generated caches and the checksum file itself.

## Reading the observations

- The top level of results.json records the 24-seed suite. The confirmation object records the separate one-bit experiment. The schema object specifies shared array formats.
- For either panel, hits maps each method and condition to a vector in test_seeds order. Divide by 256 for each seed. Totals sum the counts. The follow-up has only Q1 and stores a scalar total per method.
- The diagnostics prefix gives accepted writes and effective live-weight changes. Each subsequent pair gives active proposals and strictly positive products with the synchronous gradient proposal in method_codes order. These counts include proposed writes before masking.
- The archive stores each surviving cell's development counts. Selection contains all shortlisted programs and rate scores. Calibration records the rate grid totals for each method and condition. The e field is the chosen base-two exponent.
- The selection digests identify the ranking, panel and tuned rates in the first experiment and the panel and tuned rates in the follow-up. They are consistency checks computed before scoring. They do not constitute independent preregistration.
- Tests stores paired wins, losses, ties, exact mean differences, raw probabilities, corrected probabilities and pass flags. The top-level outcome refers to the original family. The follow-up supplies its own test records.
