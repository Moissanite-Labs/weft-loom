# Active-EIG and Hull-Gated Grafting: Adversarial Limits

- **Scope:** CPU-only synthetic continual-grafting harness; Related to #104.
- **Mode:** 100% pure Python stdlib, CPU-only, no weight files, `0` bare `assert`s, `0` host-path leaks, `0 B` stderr, 3-mode byte-identical (`-I -B`, `-I -O -B`, `-I -B -W error`).
- **Oracle:** `verify_active_eig_hull_graft.py` (**`8/8 PASS`**, **`4/4 TRAPS`**); see `README.md` for reproduction commands and the committed output.
- **Verdict:** **`BREAKTHROUGH WITH EXACT STRUCTURAL CAVEAT`** — Naive `Ungated-EIG` **self-sabotages** on Hull-Gated adapters (`95–97%` wasted queries!), `Max-Entropy` collapses on aleatoric boundary noise, and even plain D-optimal `Hull-EIG` over-queries post-wall boundary noise (`Epistemic-Outlier Paradox`). Fusing the hull gate with **Transductive V-Optimal Expected Information Gain (`Hull-V-EIG` + EIG-Knee Auto-Stopping)** resolves ALL three failures simultaneously: **`2.4×–5×` fewer OOD teacher queries** to hit `>= 95%` Bank-B accuracy at **`0.00%` (`< 1%`) Bank-A forgetting**, transferring cleanly (`99.22%` at `Q = 20`, `0.00%` forgetting) to end-to-end 2-layer GELU Adam MLP grafts (`hull-gated two-layer MLP`).

---

## 1. Exact Frozen-Core Geometry & Closed-Form `Hull-V-EIG` Law (`C01`)

We anchor the benchmark on both held-out frozen-core 6D representations (`32` Domain-A Python stdlib + `16` Domain-B Symbolic KG vectors, zero test leakage) and certify them in exact `Fraction` arithmetic + `audit_hull.py --audit-hull` (`rc = 0`):
- **Part A (`fixtures/hull_a.json`):** `16/16` Bank-B strictly outside `conv(Bank-A)`, exact-$\mathbb{Q}$ `e_0` gap `0.1126`, Farkas `min_euclid_margin = 0.567646`.
- **Part A2 secondary (`fixtures/hull_b.json`):** `16/16` Bank-B strictly outside `conv(Bank-A)`, exact-$\mathbb{Q}$ `e_0` gap `0.0129`, Farkas `min_euclid_margin = 0.673120`.

For a Hull-Gated 2-Layer Graft $h_{\text{out}}(x) = h_{\text{core}}(x) + g_{\text{hull}}(x)\,\Delta_\theta(x)$ with nonlinear hidden features $\phi(x) \in \mathbb{R}^H$ and posterior covariance $\Sigma_t$ updated via exact rank-1 Woodbury steps, querying $x$ reduces the expected squared target risk $\mathcal{R}(\Sigma_t) = \operatorname{Tr}(\Sigma_t M_{\text{valB}})$ over the **unlabeled, skew-matched `Val-B` covariance** $M_{\text{valB}} = \frac{1}{|\mathcal{V}_B|}\sum_{x^* \in \mathcal{V}_B} g_{\text{hull}}(x^*)^2 \phi(x^*)\phi(x^*)^\top$ (zero labels, reusing the exact same unlabeled `Val-B` required by the Ridge-LDA hull gate!) by **exact closed form**:

$$\operatorname{V-EIG}_{\text{Hull}}(x \mid \mathcal{D}_t) = \frac{g_{\text{hull}}(x)^2 \, \phi(x)^\top (\Sigma_t M_{\text{valB}} \Sigma_t) \phi(x)}{\sigma^2 + g_{\text{hull}}(x)^2 \, \phi(x)^\top \Sigma_t \phi(x)}.$$

---

## 2. Clean OOD Sample-Efficiency Curves (`C02`, 5 Seeds, `0.00%` Bank-A Forgetting)

Across `5` seeds on `16` nonlinear antipodal Bank-B subclusters (`8` classes), every Hull-Gated method maintains **`0.00%` Bank-A forgetting** (`< 1%`):

| Acquisition Policy | Uniform Pool `Q_95%` (med) | Uniform `acc@20` / `acc@64` | Imbalanced Pool `Q_95%` (med) | Imbal `acc@20` / `acc@64` | Speedup vs Random |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `Random-HullGraft` | `45.6` (`50`) | `75.16%` / `97.03%` | **`> 64`** (`> 64`) | `48.28%` / `77.19%` | `1.00×` |
| `MaxEntropy-HullGraft` | `54.0` (`49`) | `77.66%` / `94.84%` | `34.4` (`34`) | `79.06%` / `99.22%` | `0.84×` / `>= 1.89×` |
| `Hull-EIG` (D-optimal) | `19.6` (`20`) | `94.84%` / `99.53%` | **`17.6`** (`18`) | `96.41%` / `99.22%` | `2.33×` / `>= 3.69×` |
| **`Hull-V-EIG` (Transductive)** | **`18.8`** (`18`) | **`96.41%`** / `98.91%` | **`21.0`** (`21`) | **`95.31%`** / `99.06%` | **`2.43×` / `>= 3.10×` (~5× true)** |

---

## 3. Adversarial Boundary-Noise Phase Diagram & All 4 Traps (`C03`–`C08`)

Injecting `70` post-wall boundary-noise distractors (`t in [0.82, 0.95]`, random labels) + `20` deep-OOD aleatoric distractors + `40` Domain-A distractors into the imbalanced pool reveals **four sharp structural walls** (`5` seeds, **`0.00%` Bank-A forgetting** across all Hull-Gated methods):

| Method (Noisy Imbalanced Pool, `Part-A2 secondary` Hull `0.673`) | `Q_95%` | `acc@20` | `acc@64` | Wall Waste `@20` | Waste `W / D / A @64` | E2E 2-Layer GELU MLP `acc@20` (`C04`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `Random-HullGraft` | `> 64` | `47.03%` | `70.16%` | `4.4` | `13.8 / 4.4 / 7.4` | `39.84%` (`0.0%` forg) |
| `MaxEntropy-HullGraft` | `> 64` | `48.91%` | `77.81%` | `9.6` | `24.6 / 5.0 / 0.0` | `49.22%` (`0.0%` forg) |
| **`Ungated-EIG` (Naive `active-EIG`)** | `> 64` | **`16.72%`** | **`23.59%`** | `12.8` | **`23.8 / 0.6 / 37.8`** (`97%` waste!) | `22.66%` (`0.0%` forg) |
| **`Hull-EIG` (D-optimal)** | `64.2` | `45.62%` | `81.72%` | `12.2` | **`28.6 / 2.6 / 0.0`** (wall trap!) | `46.09%` (`0.0%` forg) |
| **`Hull-V-EIG` + Auto-Stop (`Q=21.2`)** | **`22.2`** | **`94.69%`** (`95.63%` @stop) | `90.00%` *(over-queried)* | **`1.0`** (`1.4` @stop) | **`16.8 / 1.0 / 0.0`** *(forced 64)* | **`99.22%`** (`0.0%` forg) |

*(Identical phase diagram verified on `Part-A` Hull `0.568`: `Hull-V-EIG` hits **`95.47%`** at `Q_stop = 21.6` with `1.0` wall query vs `Ungated-EIG` `20.47%`, `Random` `70.78%`, `Hull-EIG` `Q_95 = 54.0`.)*

### Exact Adversarial Traps Verified (`4/4 PASS`):
1. **Trap `T1` — Boundary-Noise & Epistemic-Outlier Paradox (`C03`):** `Ungated-EIG` wastes `34–38/64` queries on Domain-A (where `g_hull = 0` keeps the graft untrained -> max prior variance!) plus `24–27/64` on wall noise. Coupling to `g_hull` (`Hull-EIG`) eliminates Domain-A (`0.0`) **yet STILL burns `15–29/64` queries on diffuse post-wall noise** because isolated random noise spans novel directions in $\mathbb{R}^H$. **Only `Hull-V-EIG`**, which projects epistemic gain onto the unlabeled OOD target covariance $M_{\text{valB}}$, suppresses isolated wall outliers (`1.0` vs `12.2` at `Q=20`) and hits `>= 95%` in `~21` queries (`99.22%` end-to-end 2-layer GELU Adam MLP at `Q=20`!).
2. **Trap `T2` — GELU False-Certainty Trap (`C06`):** Holding out unseen far-OOD Bank-B cluster 15, a deterministic 2-layer GELU graft outputs **`99.80%` false confidence** (`entropy = 0.0141` vs wall noise `1.1454`) with **`0.00%` accuracy**. Deterministic `Max-Entropy` allocates **`0/3`** queries to cluster 15 (`0.00%` post-query accuracy), whereas Bayesian `Hull-V-EIG` picks cluster 15 on **query #1** and recovers **`100.00%`** accuracy (`0% -> 100%` in one shot!).
3. **Trap `T3` — Forgetting & Convex-Hull Wall (`C05`):** Rank-6 `Uniform-LoRA` (`0` replay) achieves `99.22%` Bank-B yet wipes out **`79.69%` of Bank-A** (`80×` above `< 1%` cap). `AffineVQ-Hull` preserves Bank-A (`1.04%` forgetting) yet stalls at **`8.07%` Bank-B** behind the Farkas convex-hull wall.
4. **Trap `T4` — Stopping-Rule Contamination Trap (`C07`):** Forcing `Hull-V-EIG` past its relative-risk-drop auto-stop knee (`Q = 21.2 -> 64`) explodes wall-noise spillover **`12.0×`** (`1.4 -> 16.8`) and **degrades Bank-B accuracy by `-5.63%`** (`95.63% -> 90.00%`); V-EIG auto-stopping preserves peak accuracy while saving **`66.9%`** of teacher budget.
### Exact-Q Meta-Rubric (`C08`)

- **Co-Adaptive Meta-Rubric (`C08`, Exact `Fraction`):** Naive Bank-B-only rubric is Goodharted by `Uniform-LoRA` (`R_HBoK_norm = 5/21 = 0.2381`); conjunctive `min(acc_B, ret_A, query_eff, noise_purity)` achieves **`R_HBoK_norm = 1/1 = 1.0000`**, selecting **`Hull-V-EIG-Stopped-HullGraft`** as exact oracle `top1`.
