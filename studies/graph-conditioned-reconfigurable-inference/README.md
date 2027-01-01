# Graph-conditioned inference on a CPU

This package lets a reviewer replay the [Issue 61](https://github.com/Moissanite-Labs/weft-loom/issues/61) pilot. The learned graph, a fixed tape and retrieval each solved 512 of 512 new expressions. The experiment found no accuracy gain specific to changing the wiring.

Read the [findings](FINDINGS.md) for the decisions or the [report](GRAPH_CONDITIONED_INFERENCE_REPORT.md) for the comparisons and proofs. The [design](DESIGN_NOTE.md) and [registration](PREREGISTRATION.json) specify the tests. The [notes index](notes/index.md) locates the study within this standalone package.

## Replay

Run from this directory. The measurements used Python 3.14.8 with its standard library. The Lean toolchain is pinned to 4.37.1. The checksum check covers the supplied files. A fresh build creates a local cache.

```sh
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1
export OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=4 MKL_NUM_THREADS=4
sha256sum -c SHA256SUMS
python3 -I -B verify_exact_oracle.py
python3 -I -O -B verify_exact_oracle.py
python3 -I -B -W error verify_exact_oracle.py
(cd lean && lake build && lake env leanchecker --fresh GraphCapacityObstructions)
```

The verifier reruns the pilot in memory and compares each recorded execution byte. A separate stack evaluator checks the answers. The timing file records observations from the first run. Its digest, shape and positive durations are checked. A clock reading cannot be regenerated.

For a fresh measurement, `python3 -I -B run_pilot.py ../fresh-run` writes to a separate directory. Run it with the environment above. The raw traces should match. The timing digest in the new results will differ. The original measurements remain the target of the verifier.

## Reading the record

| File | Contents |
|---|---|
| `freeze.time`, `PREREGISTRATION.sha256`, `pilot_start.txt` | Local UTC order and input hashes. These give a local record without an external timestamp authority. |
| `graph_interpreter.py`, `exact_checker.py` | Typed operator calls, guarded steps and independent proof checking |
| `finite_tasks.py`, `controllers.py` | Split generation, neural scores, rule search, retrieval and skill updates |
| `run_pilot.py`, `analysis_plan.py` | CPU run, paired comparisons and decisions |
| `experiments/seed_*.jsonl` | First line contains cases and training facts. Each remaining line holds arm, example count, case index, trace, controller costs, scores and shorter prefixes. |
| `results.json` | Seed totals, fit records, hashes, four suites of cost curves, tests, witnesses and gates |
| `pareto.csv`, `timing.csv` | Exact rates and costs per case, then separate time medians from `experiments/latency.json`. `tables.py` rebuilds both. |
| `witnesses.py`, `sensitivity.py` | Exact examples and separate supplementary checks in `sensitivity.json` |
| `lean/GraphCapacityObstructions.lean` | Discrete bounds, rank proofs and counterexamples |
| `lean_replay.txt`, `oracle_replay.txt` | Kernel and Python transcripts |
| `measurement.sha256`, `SHA256SUMS` | Measurement hashes and the complete package manifest |

In `results.json`, `by_seed` follows `seeds`. Each arm has `caps` keyed by call ceiling. Divide a cell total by `n`. The `stage3_skill0` cell measures the first skill after the fourth lesson. Tests subtract the second named arm from the first. The factorial contrast subtracts a second difference.

Graph metadata counts the compact encoded edges and goal. State bytes count encoded port values, with the larger phase used for a sensor read. Context and skill memory have their own byte counts. These are sizes of data in the interpreter. They exclude the runtime's object overhead and the operating system's memory use.
