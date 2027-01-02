# Subspace-Trimmed V-EIG Multi-Stage Graft

Status: `complete`. CPU-only, pure Python stdlib, zero GPU, zero model weights.

## Question

Can a hull-membership active-learning gate (Hull-V-EIG) survive three production-scale
attacks simultaneously: (1) high-dimensional Donoho-Tanner convex-hull collapse at
`d = 6..384`, (2) `40%` contamination of the unlabeled validation pool, and (3) multi-stage
zero-replay sequential grafting `A -> B -> C -> D`?

## Answer

Yes — but only with all four repairs composed conjunctively:
**PCA-Subspace + Trimmed-Leverage + Dual-Woodbury + Disjoint-Router**.
Each individual repair fails at least one wall; the conjunctive `min` meta-rubric
(`R_HBoK = +1/1`) uniquely recovers the full stack as `top1`, while the frozen
single-stage rubric Goodharts to `R_HBoK = -1/1` on `FullDim-ConvHull-Graft`.

## Reproduce

```bash
python3 experiments/subspace_trimmed_veig_multistage/verify_subspace_trimmed_veig_multistage.py
```

Expected: `"all_passed": true`, `"checks_passed": 7`, `"traps_passed": 6`.
The script is fully self-contained (bank data inlined, no external file dependencies).

3-mode byte-identical stdout verified across `python3 -I -B`, `python3 -I -O -B`,
and `python3 -I -B -W error`.

## Walls & Repairs

### Wall 1 — Donoho-Tanner / Wendel High-Dimensional Convex-Hull Collapse (`d = 6..384`)

Exact Wendel thresholds: `d_crit(32) = 8`, `d_crit(64) = 21`. Full `conv(A)` suffers
`100%` false-positive Domain-A forgetting at `d = 16..384` (`T1 d=128 forget=100%`,
`T5 r=32 > 21 = 100%`). Dual-Gram PCA-Subspace Spectral Gate restores `0.0%` FP_A and
`100%` TP_B across all `d = 6..384` (Marchenko-Pastur `0.0324` vs `ev1 = 0.0321`).

### Wall 2 — Dual Woodbury `O(k^2 d)` & `40%` Contaminated `M_valB`

Dual Woodbury matches `O(d^3)` to `2.22e-16` (`veig 3.47e-18`), cutting FLOPs `235.9x`
at `d = 384, k = 25` (`T4`). At `40%` unlabeled pool contamination (`Q = 25`), Naive
`V-EIG` collapses to `65.8%` (`14.2` outlier queries, `T2`) vs Trimmed-Leverage `V-EIG`
`96.7%` (`1.0` outlier query = `14.2x` less).

### Wall 3 — Zero-Replay Sequential Grafting (`A -> B -> C -> D`, 2L GELU MLPs, `30%` noise)

Naive 1D-LDA collides `100%` `B -> C/D` (`B=60.2%`, `C=73.4%`, `D=39.1%`, `T3`).
Disjoint Margin-Indexed Router (`43` floats/domain) achieves
`100% / 100% / 99.2% / 100%` with `0.00%` forgetting across all prior domains `(A, B, C)`.

### Exact-`Q` Meta-Rubric (`6/6` Traps)

Frozen `R_HBoK = -1/1` (FullDim) -> Conjunctive `min` `R_HBoK = +1/1`
(`PCA-Subspace-TrimmedLev-DualWoodbury-Disjoint`).

## Files

| File | Role |
|---|---|
| `verify_subspace_trimmed_veig_multistage.py` | Self-contained oracle: 7 checks, 6 adversarial traps |
| `SUBSPACE_TRIMMED_VEIG_MULTISTAGE_REPORT.md` | Full numerical report with tables |
| `README.md` | This file |

## Limits

- Toy 2-layer GELU MLPs (`H = 24`), not production-scale transformers.
- Bank-A/B anchor is a frozen `10.9M`-param dual-stream representation (6D hull subspace),
  not end-to-end finetuning.
- Single machine, CPU-only, deterministic seeds throughout.
