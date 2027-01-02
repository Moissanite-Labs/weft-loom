# Cross-Portal Neural-Geometry, Frontier Inference & Algorithmic Compression Report

- **Scope:** Four-portal operator collision study: `neural-geometry-mitnc` x `Kimi-K2.5` / `arXiv:2602.02276v3` x `go-up-and-down` x `turing-zip` / `NSZ3`
- **Regime:** CPU-only, zero GPU, zero model weights, pure Python stdlib
- **Verifier:** `verify_geom_criticalsteps_tzip.py` (pure stdlib, `0` bare `assert`s, `0` host-path leaks)
- **Verification Status:** `6/6 PASS`, `7/7 TRAPS`, `0 B` stderr, 3-mode byte-identical stdout (`-I -B`, `-I -O -B`, `-I -B -W error`)

---

## 1. Honest Primary-Source Strip (Anti-Confabulation & Zero-Dup Audit)

| Portal | Primary-Source Reality (Read-Only) | Bare Mathematical Operator Extracted |
|---|---|---|
| `InvariantDynamics/neural-geometry-mitnc` (`formal_metrics.py`, `formal-framework.md`) | Claim-disciplined software contract (`PSE_v1`, `PS_v1`, multiplicative `SO_v1`, `LGD_v1`, `LGDisc_v1`); explicitly disclaims scientific validity on open weights. | Disjoint calibration scale $\alpha_F = \frac{\sum_{C_F} d_M d_F}{\sum_{C_F} d_F^2}$; `SO_v1 = MetricFidelity * Coverage * Stability * Topo`; directional variance $\text{LGDisc}_{\text{v1}}(x) = 1 - \|\frac{1}{K}\sum_k u_k(x)\|_2^2$. |
| `MoonshotAI/Kimi-K2.5` + `arXiv:2602.02276v3` | Recent commit modifies ONLY binary `tech_report.pdf` (`"fix false interpolation"`, YaRN §4.3) — zero code in commit. Paper introduces `PARL` Agent Swarm & `Toggle` RL. | $\text{CriticalSteps} = \sum_t(S_{\text{main}}^{(t)} + \max_i S_{\text{sub},i}^{(t)})$; Proactive Context Sharding; `Toggle` alternating budget RL with $\bar{r}(x) \ge \lambda$ gate + problem-dependent correct-response percentile $\text{budget}(x)$. |
| `wenhaochai.com/blogs/go-up-and-down.html` (Jan 1, 2027) | Distinguishes fixed-Elo **compute reduction** (`105,600x` on 9x9) from scale-invariant **compute multiplier** (`140x` on 19x19). | 3-factor compute law $C_{\text{red}} = D_{\text{eff}} \cdot S_{\text{eff}} \cdot F_{\text{eff}}$ + small-proxy scaling-slope crossover inversion. |
| `anar-bastanov/turing-zip` (`paper/paper.md`, `turingzip/`) | **NOT** a general data compressor! It is a Turing-complete self-reproducing `.gz`/`.zip`/DEFLATE automaton ("Computing by Extraction"). | Gzip extra-field jump (`<=65,535 B`), LZ77 `32 KiB` window table selector, and exact $\mathbb{F}_2[X]/(P_{\text{CRC32}})$ primitive-field fixed-point checksum solver. |

---

## 2. Exact Proofs, Phase Walls & Cross-Portal Collisions (`C01`–`C04`)

### 2.1 `C01`: `neural-geometry-mitnc` SNO v1 x Dual-Gram Subspace Gate & Overlap Sensor (`T1a`, `T1b`)
- **Exact-`Fraction` Identities (`LAYER1_EXACT_INT_Q`):** Verified exact `LGDisc_v1` values (`0` aligned, `1/2` orthogonal & Pythagorean `(3/5,4/5) vs (-4/5,3/5)`, `1` opposing) and exact scale invariance ($\alpha_F = 2/3 \implies \text{PSE}_{\text{v1}} = 0$).
- **Trap `T1a` (Circular In-Sample Calibration Bias):** On a `1.55x` eval-support scale shift, disjoint calibration exposes `PSE_v1 = 0.540478` while forbidden in-sample calibration hides it at `0.012744` (**`42.41x` hidden error**).
- **Trap `T1b` (High-Dim Ambient Noise vs Dual-Gram PCA Frame, $d=128, r=4$):**
  - `ambient_R128`: `SO_v1 = 0.6026`, `LGD_v1 = 0.7233` (orthogonal noise wrecks local geodesics).
  - `random_proj_R4`: `SO_v1 = 0.4224`, `MetricFidelity = 0.6609` (destroys intrinsic manifold observability).
  - **`dual_gram_pca_R4`:** **`SO_v1 = 0.8827` (`2.09x` > random proj), `LGD_v1 = 0.1428` (`5.07x` cleaner than ambient), `MetricFidelity = 0.9809`**.
- **Direct Transfer to Router (`LGDisc_v1` Overlap Sensor):** Computing `LGDisc_v1` over prototype pull vectors `mu_A - y` and `mu_B - y` cleanly separates clean interior points (**`0.0023`**) from overlapping `A_mix` boundary mixtures (**`0.9768`**, separation gap **`0.9745`**), providing a parameter-free abstention trigger!

### 2.2 `C02`: `Kimi K2.5` `PARL` CriticalSteps & `Toggle` RL Phase Boundaries (`T2`, `T3`)
- **Trap `T2` (Exact-`Fraction` Harmonic Straggler & Amdahl Ceiling):** For $K$ parallel IID $\text{Exp}(1)$ subagents with orchestrator overhead $S_{\text{main}}(K) = \frac{1}{2} + \frac{1}{10} K$, expected critical steps equal $S_{\text{main}}(K) + H_K$ (exact rational harmonic sum): speedup rises `0.625 (K=1) -> 1.991 (K=8) -> 4.125 (K=32) -> 6.833 (K=128)` while provably staying below the exact Amdahl asymptote **`10/1`** for all $K$. Context sharding (`B=100, s=10`) cuts quadratic attention by **`13.79x (K=16) -> 56.14x (K=128)`**. Un-annealed **spurious parallelism** (`K=32` empty workers on a 4-subtask problem, Trap `T2b`) degrades critical latency by **`2.601x`**.
- **Trap `T3` (`Toggle` Conditional Budget RL vs Rigid Length-Overfitting & Global-Cap Failure):**

| RL Regime (`Easy` opt `L=4`, `Hard` shortcut `35%@L=4` vs `96%@L=16`) | `easy_acc` | `hard_acc` | `easy_avg_tok` | `hard_avg_tok` | `overall_avg_tok` |
|---|---:|---:|---:|---:|---:|
| `unconstrained_rl` | `0.9800` | `0.9523` | `9.75` (wasteful) | `15.87` | `12.81` |
| `rigid_budget_T3a_overfit` (`cap=6` always) | `0.9800` | **`0.3560` (COLLAPSE)** | `4.04` | `4.14` | `4.09` |
| `naive_global_toggle_T3b` (fixed cap, no `budget(x)`) | `0.9800` | **`0.3757` (COLLAPSE)** | `4.05` | `4.56` | `4.30` |
| **`kimi_toggle_lam0p80` ($\lambda$-gate + percentile `budget(x)`)** | **`0.9800`** | **`0.9523` (EXACT PARITY)** | **`4.08` (`2.39x` shorter)** | `15.87` | **`9.97`** |

### 2.3 `C03`: Wenhao Chai `go-up-and-down` Scaling Asymmetry & Crossover Wall (`T4`)
- **Exact-`Fraction` Crossover Theorem (`LAYER1_EXACT_INT_Q`):** When a small-proxy recipe has higher intercept $a_1 > a_0$ (`+1600` Elo ahead at $10^{16}$ FLOPs) but shallower slope $b_1 = 1600 < b_0 = 2000$, compute reduction is NOT scale-invariant and **inverts** at exact crossover $\log_{10} C_{\text{cross}} = \frac{a_1 - a_0}{b_0 - b_1} = 20/1$ (`Elo = 14000/1`), losing by `-400` Elo at $10^{21}$.
- **Chai `19x19` Power-Law Fit:** Total reduction shrinks **`754.3x`** (`105,600x` on `9x9` -> `140x` on `19x19` at `1e19`). Forward-pass efficiency `F_eff` (`23x -> 7x -> 3x`) decays along **`C^{-0.2941}`** (`max_log10_fit_residual = 0.0444`), reaching `1.0x` evaporation at **`10^20.722` (`~5.3e20`) FLOPs**, proving only the **`S_eff = 37x..55x`** `N=6` completed-Q search multiplier is scale-invariant!

### 2.4 `C04`: `turing-zip` $\mathbb{F}_2[X]/(P_{\text{CRC32}})$ Field Proof, Live Forgery, Kraft Wall & `NSZ3` Transfer (`T5`, `T6`)
- **Machine-Checked Primitivity Proof (`LAYER1_EXACT_INT_Q`):** Verified $X^{2^{32}-1} \equiv 1$ and $X^{(2^{32}-1)/q} \not\equiv 1 \pmod{P_{\text{CRC32}}}$ (`0x104C11DB7`) for all 5 prime divisors $q \in \{3, 5, 17, 257, 65537\}$.
- **Live Self-Checksumming Byte Quine (`turing-zip §4.5`):** Exact $\mathbb{F}_2$ Gauss–Jordan solves $(L \oplus I)c = b_0$, producing a live 32-byte payload containing `c_quine = 0xc9f7eb1b` whose real `zlib.crc32` equals **`0xc9f7eb1b`** identically!
- **Trap `T5b` (Live CRC-32 Forgery -> Why `NSZ3` Requires SHA-256 Merkle):** Solving $M\Delta = \text{crc}_{\text{good}} \oplus \text{crc}_{\text{evil}}$ forges a tampered certificate (`CERT_BOUND=9.999999_FAKE__RIGOR_`) with **BIT-IDENTICAL `zlib.crc32 = 0xb9298d03`** while `SHA-256` rejects it immediately!
- **Trap `T5a` (Kolmogorov–Kraft & RFC-1951 `32 KiB` Window Wall):** Exact Kraft check (`1` valid vs `5/4 > 1` invalid) & pigeonhole bound (`<= 4095/65536` of 16-bit strings compress by $\ge 4$ bits). Real `zlib` expands 4096 random bytes to **`4,107 B` (`+11 B`)**, and repeating a 2048B block costs **`66 B`** inside `32 KiB` vs **`2,048 B`** outside `32 KiB` (**`31.0x` window cliff** — explaining both `turing-zip`'s rule-table limit and why `NSZ3` needed a `256 KiB` LZMA2 dictionary!).
- **Trap `T6` (True `NSZ3` `totalOrder` + Sequential/Width Delta + Byte-Transpose Transfer):** On `511` full-64-bit smooth outward-rounded `(lo, hi)` interval pairs + `[-0.0, 5e-324]` (`8,192 B`), raw `zlib` yields `4,024 B` (`2.04x`) while **`NSZ3` `itotal_delta_shuffle` yields `2,200 B` (`3.724x` compression, `1.829x` over raw DEFLATE, 100% bit-exact round-trip incl. `-0.0` & `5e-324`)**, while random 64-bit floats STILL expand (`8,203 B > 8,192 B`).

---

## 3. Exact-`Fraction` Co-Adaptive Meta-Rubric (`C06`) & 7/7 Trap Ledger (`C05`)
- **Frozen Token-Savings Rubric:** Goodharts onto `1_RandProj_RigidBudget_CRC32` (`min_4axis = 0.0000`), `R_HBoK_norm = -5/13 (-0.3846)`.
- **Frozen Hard-Acc Rubric:** Goodharts onto `2_Ambient128_UnconRL_RawSHA` (`min_4axis = 0.4103`), `R_HBoK_norm = 3/7 (+0.4286)`.
- **Co-Adaptive Conjunctive-Min Rubric:** Selects **`6_Unified_DualGramLGDisc_ToggleRL_NSZ3SHA`** (`a1=0.8827, a2=0.9523, a3=0.9804, a4=1.0000`, `min_4axis = 0.8827`, `2.09x` > all partial stacks), **`R_HBoK_norm = 1/1 (+1.0000)`**.

---

## 4. Honest Scope Limits
1. `LGDisc_v1` prototype-pull separation (`0.0023 vs 0.9768`) assumes linearly convex domain basins inside the top-$r$ Dual-Gram PCA subspace; multi-modal or nested ring-shaped domain supports require local $k$-NN tangent probes rather than single-prototype pull vectors.
2. `Toggle` RL verification uses an exact contextual tabular policy-gradient bandit; full LLM PPO/GRPO trajectories add reward-model variance and non-stationary length distributions where `m` and $\rho$ require empirical tuning.
3. `NSZ3` `itotal_delta_shuffle` compression gains (`3.724x`) apply strictly to structured/smooth/interval-paired numerical data; incompressible high-entropy weights obey Kraft's counting bound (`8,203 B > 8,192 B`).
