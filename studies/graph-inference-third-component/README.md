# Does a graph help a frozen Transformer?

This CPU experiment lets researchers compare a dense sequence model, two graph replacements and three graph attachments. A small program alone matched every structured answer. The [report](GRAPH_INFERENCE_ARCHITECTURE_REPORT.md) explains what the attachment contributed.

Open [the interactive curves](pareto.html) locally. Select a task, a cost axis and a budget. Select a row to follow an arm. The page embeds [the numerical table](pareto.csv) and works offline. [Findings](FINDINGS.md) gives the short version.

## Reproduce the run

Use Python 3.12 with NumPy 2.5.5 and the toolchain in `lean/lean-toolchain`. The recorded interpreter was 3.12.16 on x86-64. The programs need no data downloads. Exact weight hashes can depend on the numerical library and processor. Run these commands from this directory.

```sh
set -eu
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1
export OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=4 MKL_NUM_THREADS=4
sha256sum -c SHA256SUMS
(
  cd lean
  lake build
  lake env leanchecker --fresh --verbose
  lake env lean CheckAxioms.lean
)
python3 -I -B run_experiments.py
python3 -I -B inspect_inputs.py | cmp - input_checks.txt
tmp=$(mktemp -d)
python3 -I -B verify_exact_oracle.py > "$tmp/base"
python3 -I -O -B verify_exact_oracle.py > "$tmp/opt"
python3 -I -B -W error verify_exact_oracle.py > "$tmp/warn"
cmp "$tmp/base" "$tmp/opt"
cmp "$tmp/base" "$tmp/warn"
cmp "$tmp/base" oracle_replay.txt
sha256sum -c SHA256SUMS
```

The experiment rewrites `results.json` and `pareto.csv`. The page is a snapshot of the sealed table. Each oracle run independently checks the rational examples, gradients, paired tests and budgets, then runs the numerical experiment again. It rejects a changed digest. The fresh kernel check rebuilds the imported foundations in memory. The build cache is disposable.

## Read the evidence

* `lean/GraphInferenceFoundations.lean` imports only `Init`. The separate print file queries every named theorem. `lean_replay.txt` records the build, fresh replay, dependencies and source hashes.

* `results.json` stores arm names in index order. A record contains one seed, the bank hashes and one row per task. Each row holds the data digest, labels, program control and lists of paired trials by budget. Prediction and label bits run most significant first.

* Each split stores the raw width `n`, compute width `width`, batch size `b`, node count, memory estimate and cost ledger. Every cost pair lists floating-point operations first and logical operations second. Head fitting and application sit outside the encoder ledger.

* A `curve` row holds task, budget, arm, hits, arithmetic, other operations, storage, stages, front-end work and within-panel frontier status. A `tests` row holds task, budget, left index, right index, left minus right hits, wins, losses, raw and adjusted probabilities. Index 23 is the unmatched program.

* `inspect_inputs.py` checks held-out strings and perturbations. `verify_exact_oracle.py` compares every seed with a fresh training and inference run. `oracle_replay.txt` contains the common output of all three modes.
