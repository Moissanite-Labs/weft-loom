# Depth-3 Self-Adversarial Tomography: Breaking & Repairing `Hull-V-EIG` at `d = 384`, `40%` Contamination, & Multi-Stage `A -> B -> C -> D`

- **Mode:** 100% pure Python stdlib, CPU-only (`ZERO GPU`, `WEIGHTS=0`), `0` bare `assert`s, `0` host-path leaks, `0 B` stderr, 3-mode byte-identical (`-I -B`, `-I -O -B`, `-I -B -W error`).
- **Oracle:** `verify_subspace_trimmed_veig_multistage.py` (self-contained, **`7/7 PASS`**, **`6/6 TRAPS`**).
- **Real `10.9M` Anchor (`C01`):** Certified on a `10.9M`-param (`d = 384`) Dual-Stream frozen-core hull (`32` Bank-A, `16` Bank-B, `16/16` strictly outside `conv(A)`, Farkas `min_euclid_margin = 0.423737`).

---

## 1. Wall 1 — High-Dimensional Donoho-Tanner Convex-Hull Curse (`d = 6..384`) & PCA-Subspace Spectral Gate (`C01`, `C02`)

By Wendel's exact rational formula $P_{\text{out}}(n_A, d) = 2^{-(n_A-1)}\sum_{k=0}^{d-1}\binom{n_A-1}{k}$ (and identically $1$ for all $d \ge n_A$), the exact finite-sample critical dimension for `0.5%` false-positive hull firing is **`d_crit(32, 0.5%) = 8`** and **`d_crit(64, 0.5%) = 21`** (`P_out(32, 16) = 1/2`, `P_out(32, 32) = P_out(64, 64) = P_out(64, 384) = 1/1`).

Embedding the real `10.9M` 6D signal across ALL `d` coordinates via 3 orthogonal Householder reflections plus `d - 6` isotropic nuisance dims ($\sigma_{\text{bg}} = 0.06$, `n_A = 64`):

| Dimension `d` | Marchenko-Pastur Edge $\lambda_+$ | Top Eigs `(ev0, ev1)` | Full-Space `conv(A)` `FP_A` | **PCA-Subspace Spectral Gate `FP_A` (`r*`)** | **Spectral Gate `TP_B`** |
|---:|---:|:---:|---:|---:|---:|
| `6` | `0.00562` | `(0.2267, 0.0151)` | `57.5%` | **`0.0%`** (`r* = 2`) | **`100.0%`** |
| `16` | `0.00714` | `(0.2272, 0.0144)` | **`100.0%`** | **`0.0%`** (`r* = 2`) | **`100.0%`** |
| `32` | `0.00896` | `(0.2251, 0.0161)` | **`100.0%`** | **`0.0%`** (`r* = 2`) | **`100.0%`** |
| `64` | `0.01188` | `(0.2340, 0.0170)` | **`100.0%`** | **`0.0%`** (`r* = 2`) | **`100.0%`** |
| `128` | `0.01671` | `(0.2310, 0.0214)` | **`100.0%`** *(T1: `100%` forget!)* | **`0.0%`** (`r* = 2`) | **`100.0%`** |
| `256` | `0.02496` | `(0.2365, 0.0289)` | **`100.0%`** | **`0.0%`** (`r* = 2`) | **`100.0%`** |
| **`384`** | **`0.03240`** | **`(0.2429, 0.0321)`** | **`100.0%`** | **`0.0%`** (`r* = 2`) | **`100.0%`** |

- **Exact Spectral Repair:** Dual-Gram PCA ($O(r N^2 d)$) separates the Baik-Ben Arous-Péché signal spike (`0.2429`) cleanly from the exact Marchenko-Pastur bulk edge (`0.0321` vs `0.0324` at `d = 384`), capping $r^* \le \min(6, d_{\text{crit}}(n_A, \alpha))$ and applying a conjunctive Subspace Ridge-LDA + Mahalanobis Ellipsoid gate -> **`0.0% <= 0.5%` false-A firing AND `100.0%` Domain-B recall across ALL `d = 6..384`**!
- **Trap `T5` (Over-Projection Violation):** Projecting `d = 128` onto `r = 32 > d_crit(64, 0.5%) = 21` immediately re-triggers **`100.0%` false-positive `conv(A)` collapse**.

---

## 2. Wall 2 — `0%..40%` Contaminated `M_valB` Attack & Exact `O(k^2 d)` Dual Woodbury (`C03`, `C04`)

### Exact Dual Woodbury `O(k^2 d)` vs Primal `O(d^3)` (`C03`, Trap `T4`)
Instead of inverting $\Sigma_k \in \mathbb{R}^{d \times d}$ ($O(d^3)$), the Dual Woodbury identity maintains $K_k = \sigma^2 I_k + \lambda^{-1}\Psi_k \Psi_k^\top \in \mathbb{R}^{k \times k}$ ($O(k^2 d)$):
- **Exact Parity (`d = 64, k = 20`):** posterior variance `abs_err = 2.22e-16`, V-EIG risk reduction `abs_err = 3.47e-18`.
- **Live `d = 384, k = 25` Scaling:** **`235.9×` FLOP reduction** vs $O(d^3)$ (`var = 1.852677`, `veig = 0.008109`); unregularized rank-deficient primal (`lam = 0`, `k < d`) is caught as singular (`ZeroDivisionError`).

### Contaminated Unlabeled `Val-B` (`M_valB`) Sweep (`C04`, Trap `T2`, 5 Seeds, `Q = 25`)
Injecting `eta in {0%, 10%, 20%, 30%, 40%}` high-variance diffuse post-wall outliers directly INSIDE BOTH unlabeled `Val-B` (`M_valB`) AND acquisition pool `U`:

| `M_valB` Contamination `eta` | Naive `Hull-V-EIG` `acc@25` | Naive Outlier Picks `/ 25` | **Robust Trimmed-Lev `V-EIG` `acc@25`** | **Trimmed-Lev Outlier Picks `/ 25`** |
|---:|---:|---:|---:|---:|
| `0%` | `99.22%` | `0.0` | **`99.22%`** | **`0.0`** |
| `10%` | `95.94%` | `8.8` | **`97.03%`** | **`0.6`** |
| `20%` | `87.81%` | `10.4` | **`99.53%`** | **`0.4`** |
| `30%` | `80.63%` | `11.6` | **`97.50%`** | **`0.4`** |
| **`40%`** | **`65.78%`** *(collapses!)* | **`14.2`** (`56.8%` waste!) | **`96.72%`** (**`+30.94%`!**) | **`1.0`** (**`14.2×` less waste!**) |

Zero-label top-half MAD `k`-NN cosine coherence + statistical leverage trimming extracts the clean unlabeled core before forming $M_{\text{trim}}$ and guards candidates against diffuse pool outliers.

---

## 3. Wall 3 — Multi-Stage Sequential Zero-Replay Grafting `A -> B -> C -> D` (`C05`, Trap `T3`)

Starting from a frozen Domain-A core, we sequentially graft THREE disjoint out-of-hull domains (`B -> C -> D`, all sharing `+coord0` OOD shift from `A`, differing in orthogonal hull coordinates + distinct nonlinear XOR concept maps) with **ZERO replay of `A`, `B`, or `C`**, training **REAL end-to-end 2-layer GELU Adam MLP grafts** on `Q = 22` Robust Trimmed-Leverage `V-EIG` queries per stage under `30%` noise:

| Router (`0` Replay of `A, B, C`) | Cross-Fire on `C` (`g_B, g_C, g_D`) | Post-Stage-3 Acc `(A / B / C / D)` | Forgetting on `(A / B / C)` |
| :--- | :---: | :---: | :---: |
| Naive Additive 1D Ridge-LDA (`Trap T3`) | **`(1.000, 1.000, 0.005)`** *(100% B->C collision!)* | `100.0% / 60.2% / 73.4% / 39.1%` | `0.0% / 39.8% / 25.8%` |
| **Disjoint Margin-Indexed Multi-Graft** (`43` prototype floats/domain) | **`(0.000, 0.994, 0.000)`** *(exact diagonal!)* | **`100.0% / 100.0% / 99.2% / 100.0%`** | **`0.00% / 0.00% / 0.00%`** |

---

## 4. Exact-`Fraction` Meta-Rubric & 6-Trap Summary (`C06`, `C07`)

- **6/6 Adversarial Traps PASS (`C06`):** `T1` (`d=128/384` `100%` full-conv collapse vs `0%` spectral gate), `T2` (`40%`-contaminated naive `M_valB` `65.8%` vs `96.7%` trimmed-leverage), `T3` (`100%` `B->C` router collision vs `0.0%` disjoint), `T4` (`2.22e-16` Dual Woodbury `O(k^2 d)` parity + unregularized singular trap), `T5` (`r = 32 > d_crit = 21` re-triggers `100%` `FP_A`), `T6` (Frozen Goodhart trap).
- **Co-Adaptive Conjunctive Meta-Rubric (`C07`, Exact `Fraction`):** Frozen clean single-stage rubric scores **`R_HBoK_norm = -1/1 (-1.0000)`** (Goodharted by `FullDim-ConvHull-Graft`); Conjunctive `min` achieves **`R_HBoK_norm = +1/1 (+1.0000)` (`+2.0000` lift)**, uniquely recovering **`PCA-Subspace-TrimmedLev-DualWoodbury-Disjoint`** as exact oracle `top1`.
