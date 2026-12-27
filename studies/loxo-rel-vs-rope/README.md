# Reproducing the Loxo-Rel and RoPE comparison

This package tests when damping rotary attention helps retrieval. Read [the findings](FINDINGS.md) for the main results and [the report](LOXO_REL_VS_ROPE_REPORT.md) for the equations, prior work, full comparison and limits. The saved experiment supports verification without training.

## Check the package

Run the commands from the directory containing this file in one shell. The original CPU runs used Python 3.12.16 with `numpy==2.5.5` and `torch==2.15.0+cu132`. Use an environment with both packages installed. No accelerator or external data is needed.

```bash
set -eu
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=4 MKL_NUM_THREADS=4
export OPENBLAS_NUM_THREADS=4 NUMEXPR_NUM_THREADS=4 LEAN_NUM_THREADS=4
sha256sum -c SHA256SUMS
out=$(mktemp -d)
```

## Verify the saved experiment

```bash
python3 -I -B verify_exact_oracle.py > "$out/normal.txt"
python3 -I -O -B verify_exact_oracle.py > "$out/optimised.txt"
python3 -I -B -W error verify_exact_oracle.py > "$out/strict.txt"
cmp "$out/normal.txt" "$out/optimised.txt"
cmp "$out/normal.txt" "$out/strict.txt"
cat "$out/normal.txt"
```

The three modes produced identical output in the recorded environment. [The saved output](oracle_replay.txt) includes the floating-point examples, which can vary by platform. Expect 289 position pairs, 25 recurrent reads, 34,944 coefficient blocks and seven comparisons of logits and gradients. The final line reports 252 contrasts and 106 rejections at family level 0.05.

The verifier also checks both scripts for bare assertions. It reads `results.json` next to the scripts and recomputes the statistical tests from the recorded counts. It does not run the optimiser.

## Replay the proofs

Use the toolchain pinned in `lean/lean-toolchain` and a shell with `lake` on its search path. The first run needs network access for the pinned dependencies and their compiled files. The following commands build a temporary copy, leaving the sealed directory unchanged.

```bash
cp -R lean "$out/lean"
(
  cd "$out/lean"
  export MATHLIB_NO_CACHE_ON_UPDATE=1
  lake exe cache get $(awk '/^public import / {print $3}' LoxoRelVsRope.lean)
  lake build
  lake env leanchecker --fresh --verbose
  lake env lean CheckAxioms.lean
)
```

[The replay log](lean_replay.txt) records the build and the fresh kernel check. `lean/CheckAxioms.lean` runs `#print axioms` on every theorem in the compiled module, including generated declarations. It rejects local axioms and dependencies outside `propext`, `Classical.choice` and `Quot.sound`. Expect 67 named theorems and 55 generated ones.

## Read the data

In `results.json`, `config` gives the design and seed order. Each array under `records` follows that order. Within each seed, select the condition and then the length factor `1`, `2`, `4` or `6`. For example, `records.joint[0]["Loxo-Rel-Hybrid"]["6"]` holds the first seed at length 144. A joint hit requires both answers. Component counts list the local answer first.

The `comparisons` array stores the first condition minus the second. It includes per-seed count, accuracy and loss differences, the mean accuracy difference and the exact raw and Holm-adjusted probabilities. The fractions for loss differences refer to the recorded floating-point means.

## Optional full training run

Training all 336 decoders takes longer than checking the data. Use a separate output file because the default destination is `results.json`. The final comparison checks byte equality with the saved experiment. Different numerical libraries or hardware can change the trained weights.

```bash
python3 -I -B run_benchmark.py --output "$out/results.json"
cmp results.json "$out/results.json"
```
