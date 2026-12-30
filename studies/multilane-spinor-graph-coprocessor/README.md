# Multi-lane spinor core with a deterministic graph coprocessor

This study benchmarks a small neural sequence core paired with an exact, deterministic graph coprocessor on five structured tasks: copy, graph reachability, permutation composition, rational DAG updates, and non-Abelian group composition.

The coprocessor solves every task exactly at 2x, 4x and 8x the training length, while matched neural baselines decay to near zero on the hard tasks. A drift-free external memory lane beats a drifting one on key recall.

The protocol was fixed before the run, an exact rational verifier checks the math, and all post-hoc tests live in a separate, clearly labeled file.

## Contents

- `PREREGISTRATION.json` and `PREREGISTRATION.sha256`: the protocol fixed before the run, with its hash.
- `astra3_tasks.py`: task generators and the exact coprocessor solvers.
- `astra3_model.py`: the neural core, the whitening layer, and the routing gate.

- `train_astra3.py`: the benchmark harness. Writes `results/summary.json`.
- `verify_astra3_exact.py`: stdlib-only exact verifier. Runs anywhere, no GPU needed.

- `posthoc_ablation.py`: post-hoc ablations. Not preregistered; labeled as such in its output.
- `results/summary.json`: preregistered results, verbatim.
- `results/posthoc_ablation.json`: post-hoc results, labeled POST-HOC ABLATION.
- `run_guarded.sh`: the host-guarded launch script used for the GPU run.
- `SHA256SUMS`: hashes of every file in this directory.

## Headline results (preregistered, seeds 17/18/19, RTX 3080 Laptop GPU)

Coprocessor accuracy at test lengths 20/40/80 (training length 10):

| Task | Coprocessor | Vanilla core | Spinor core | Scrambled-input null |
|---|---|---|---|---|
| DAG (rational updates) | 1.0 / 1.0 / 1.0 | 0.05 / 0.01 / 0.0 | 0.05 / 0.01 / 0.0 | 0.01 / 0.01 / 0.0 |
| S5 (permutations) | 1.0 / 1.0 / 1.0 | 0.01 / 0.01 / 0.01 | 0.01 / 0.00 / 0.00 | 0.02 / 0.03 / 0.02 |
| S4xZ2 (group composition) | 1.0 / 1.0 / 1.0 | 0.01 / 0.02 / 0.03 | 0.02 / 0.02 / 0.02 | 0.10 / 0.08 / 0.07 |
| copy | 1.0 / 1.0 / 1.0 | 1.0 / 1.0 / 1.0 | 1.0 / 1.0 / 1.0 | 0.49 / 0.51 / 0.52 |
| reach | 1.0 / 1.0 / 1.0 | 0.92 / 0.96 / 0.96 | 0.90 / 0.92 / 0.90 | 0.94 / 1.00 / 1.00 |

Memory lane (seeds 101/202/303): drift-free bare recall 1.0 on all seeds; drifting recall 0.0, 0.0156, 0.0.

Run cost: 44.0 s, 63.7 MiB peak VRAM, 20.9 W average board power, 0.255 Wh, about 502 tokens per joule.

## Honest limitations

The reachability task is label-saturated: at test lengths 40 and 80 almost every label is the majority class, so its accuracy numbers (including the 0.996 scrambled null) are majority-class artifacts.

A post-hoc null that rewires the actual return paths drops balanced accuracy to 0.50 (chance), which confirms the coprocessor reads real graph structure.

The routing gate scores 0.485 on 6 classes, but the achievable ceiling is 0.50: two tasks (copy and DAG) share byte-identical inputs with different labels, and the gate's mean pooling is exactly permutation-invariant, so the scrambled class is unlearnable from its features.

Order-sensitive features raise the ceiling to 0.80, but the same lightweight training protocol still reaches only 0.48-0.49. The fix is a task-design change (an explicit query or type token), not more router capacity.

The width-scaling rule for the memory lane keeps effective degrees of freedom exactly invariant (lambda' = 2*lambda + 1 under width doubling, verified in exact rational arithmetic and empirically), but it does not preserve generalization.

At high signal-to-noise ratio it is about 20x worse than fixed regularization because the required shrinkage adds bias. It helps only at low SNR and large width. Reported as an SNR-conditional effect, not a cure.

The whitening (deconvolution) lane improves out-of-distribution AUROC on copy (about +0.05 to +0.10) and is mixed on DAG; on the group tasks both arms sit near or below chance, and on reach both are inverted. No uniform gain is claimed.

Energy figures come from board-level power sampling on a laptop GPU during short runs. They are indicative, not calibrated metrology.

The preregistered long-context needle benchmarks (2K/8K/32K) and the multi-hop variant were not run. Zero-shock attachment is verified as exact rational identities, not measured on the trained model.

## Verify

```bash
python3 -I -B verify_astra3_exact.py
python3 -I -O -B verify_astra3_exact.py
python3 -I -B -W error verify_astra3_exact.py
sha256sum -c SHA256SUMS
```

All three verifier modes print byte-identical output (SHA-256 `d0c9f1ab761d764072a6282b2a92cf950ecb61ddb22e362352347e51f90188ab`) and exit 0.

The verifier uses no bare `assert` statements. No weight files are included; everything here is code, protocol, and JSON results.
