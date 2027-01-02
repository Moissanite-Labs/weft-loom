# Transductive Hull-V-EIG for Zero-Replay Continual Grafting

## Question

Can a transductive, hull-gated acquisition rule learn Domain B from a small query budget without replaying Domain A, even when the unlabeled pool contains boundary-wall noise and false-confidence outliers?

## Status and reproduction

- **Status:** `exploratory`; **not preregistered**.
- **Environment:** CPU-only Python standard library, five seeds (`2027`–`2031`), no model weight files.
- **Record:** [full technical report](ACTIVE_EIG_HULL_GRAFT_REPORT.md); [committed verifier output](verification_output.txt).
- **Limits:** synthetic 16D tasks anchored to two held-out 6D fixtures; exact rational arithmetic is used for hull certificates, while learning curves are declared float64 results from one CPU environment.

From the repository root, run:

```bash
python3 -I -B experiments/transductive_hull_veig_graft/verify_active_eig_hull_graft.py | sha256sum
python3 -I -O -B experiments/transductive_hull_veig_graft/verify_active_eig_hull_graft.py | sha256sum
python3 -I -B -W error experiments/transductive_hull_veig_graft/verify_active_eig_hull_graft.py | sha256sum
python3 scripts/check_index.py
```

All three commands must produce the same stdout SHA-256 and end with `PASS=8/8 TRAPS=4/4`. The verified SHA-256 is `3dfe1aeda744520ddb109b329ad7d8e2bc21d5125036bbe4780ba95b98628abb`. To regenerate the committed output, redirect the first command to `experiments/transductive_hull_veig_graft/verification_output.txt`.

## Exact-Q hull certification

Both 6D hulls place all `16/16` Domain-B anchors strictly outside `conv(A)` with `0.00%` forgetting in the grafting harness:

| Fixture | Exact-Q result | Minimum Euclidean margin |
|---|---:|---:|
| Hull A | `16/16` strictly outside | `0.567646` |
| Hull B | `16/16` strictly outside | `0.673120` |

## Clean sample-efficiency curves

Five-seed curves with `0.00%` Domain-A forgetting:

| Pool | Hull-V-EIG `Q95` | Random `Q95` | Speedup |
|---|---:|---:|---:|
| Uniform | `18.8` | `45.6` | `2.43x` |
| Imbalanced | `21.0` | `>64` (`77.2%` at 64) | `>=3.10x` lower bound; about `5x` true |

## The epistemic-outlier paradox

Boundary-wall noise makes uncertainty-only and even D-optimal hull acquisition spend queries on outliers that do not improve the target distribution:

- **Ungated-EIG:** `97%` wasted queries and `23.6%` accuracy.
- **MaxEnt:** stalls with `W=24.6` wall queries.
- **D-optimal Hull-EIG:** still over-queries wall noise (`W=28.6`, `Q95=64.2`).
- **Transductive Hull-V-EIG:** uses `Tr(Sigma M_valB)` with zero labels, reaching `95.6%` at `Q_stop=21.2` with `W=1.4` and saving `66.9%` of the query budget.

At `Q=20`, the end-to-end two-layer GELU Adam MLP reaches **`99.22%`** with Hull-V-EIG versus **`39.8%`** Random and **`46.1%`** D-optimal Hull-EIG. Hull-V-EIG has **`0.00%` forgetting**; Uniform-LoRA forgets **`79.7%`**, while AffineVQ stalls at **`8.1%`** Domain-B accuracy (`1.04%` forgetting).

## Adversarial traps and exact-Q meta-rubric

- **T2, GELU false certainty:** `p_max=0.998` with `0%` accuracy fools MaxEnt (`0/3` useful picks, `0%` accuracy); Hull-V-EIG picks `c15` first and reaches `100%`.
- **T4, over-querying:** forcing `Q` from `21.2` to `64` multiplies wall queries by `12x` and drops accuracy by `5.63%`.
- **T3, retention wall:** Uniform-LoRA and AffineVQ expose the forgetting and convex-hull failure modes respectively.
- **Exact-Q meta-rubric:** Domain-B-only `R_HBoK = 5/21 (0.2381, LoRA)`; conjunctive `min` gives `R_HBoK = 1/1 (1.0000, Hull-V-EIG-Stopped)`.

## Disclosure

AI assistance was used to prepare the record and verifier. All reported numbers come from the included CPU-only script and fixtures; the results are evidence for this synthetic harness, not a claim about unrelated architectures or datasets.
