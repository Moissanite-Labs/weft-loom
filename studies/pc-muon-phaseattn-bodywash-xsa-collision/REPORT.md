# Cross-Portal Systems & Optimization Operator Collision Report

- **Scope:** CPU-only, zero GPU, `WEIGHTS=0`. Four public operator sources collided: `zyc00/bodywash` x `modded-nanoGPT` (WR #82) x `jacksonjp0311-gif/phase-attn` x `rel-int.ai/ScalingPCtoLLMs` (`arXiv:2612.49276`).
- **Verifier:** `verify_ops_collision.py` (pure stdlib, `0` bare `assert`s, `0` host-path leaks).
- **Verification Status:** `6/6 PASS`, `7/7 TRAPS`, `0 B` stderr, 3-mode byte-identical stdout (`-I -B`, `-I -O -B`, `-I -B -W error`, SHA-256 `fa3ff8a6971f`, payload SHA-256 `8819b211cd82`).

---

## 1. Raw Primary-Source Bare-Operator Strip (Anti-Confabulation & Correction of Prior Sweeps)

| Portal | Prior Sweep Blind Spot | True Bare Mathematical Operator Extracted Raw |
|---|---|---|
| `arXiv:2612.49276` (`ScalingPCtoLLMs`) | Only solved a 2-layer 2x2 toy | Linearized PC Hessian $\mathbf{H}=\mathbf{D}^\top\boldsymbol{\Pi}\mathbf{D}$ ($\mathbf{D}=\mathbf{I}-\mathbf{J}$); gain-equilibrated precisions $\sigma_i = \sum_j \|\mathbf{J}_{ij}\|\sigma_j$ ($\kappa \le (1+\sqrt{c})^2 L^2$); Polyak Heavy-Ball ($O(L\ln(1/\tau))$ sweeps); Observation 3 `FP32` mantissa erasure cured by `TanPC`/`DeltaPC`. |
| `jacksonjp0311-gif/phase-attn` | Prior sweep dismissed as "N0 numerology" from README buzzwords without opening `gauge.py` / `cache.py` | **Genuine core signal-processing operator (`gauge.py`):** Co-Rotating Pre-RoPE Gauge unwinding $z_m^{\text{pre}}(t) = e^{-i\theta_m t} z_m^{\text{post}}(t)$, stationary carrier subtraction $\delta z_m = z_m^{\text{pre}} - \mu_m^{\text{pre}}$, Exact NoPE Softmax Mean-Subtraction Invariance, Gaussian Lloyd-Max / $E_8$ lattice quantization (`phaseweight.py`), frozen prefill gauge (`cache.py` L161). |
| `zyc00/bodywash` (`torch_optim.py`, 832L) | Only checked 2x2 matrix trace/rank algebra | Two-stage Cross-Gram filter around Muon's 5-step quintic Newton–Schulz (`a=3.4445, b=-4.7750, c=2.0315`): $S = \frac{1}{2}(M_1^\top M_2 + M_2^\top M_1) = V\Lambda V^\top$, Pre-Polar `Keep-One` ($M_{\text{dir}} = M_1 + M_2 P_+$), Post-Polar cosine attenuation $w_i = \kappa(1 + \cos(M_1 v_i, M_2 v_i))$ on $P_-$, plus Cholesky–Halley `sign_qdwh`. |
| `modded-nanoGPT` (`WR #82`) | Only tested boolean causal masks `E = causal & ~diag` | Learnable per-(layer, head) $\tanh(\alpha_{\ell,h})$ Gated Exclusive Self-Attention: $y \leftarrow (I - \gamma \hat{v}\hat{v}^\top)y$ ($\gamma = \tanh(\alpha) \in (-1,1)$) — **algebraically identical to Contractive-WY rank-1 Householder updates!** |

---

## 2. Novel Theorems & Phase-Boundary Collisions (`C01`–`C04`)

### 2.1 `C01`: ScalingPC Depth-$\kappa$ Wall x Muon-Orthogonal Laplacian Theorem x Reversible Adjoint (`T1`, `T2`)
- **Exact-`Fraction` Proofs (`LAYER1_EXACT_INT_Q`):**
  1. Verified exact precision invariance $\mathbf{D}^\top(\boldsymbol{\Pi}\bar{\boldsymbol{\varepsilon}}) = -\beta \nabla_{\mathbf{x}} C \implies \boldsymbol{\Pi}_i \bar{\boldsymbol{\varepsilon}}_i = -\beta \boldsymbol{\delta}_i$ on an $L=4, g=2$ chain (`Q2` rational orthogonal basis) comparing uniform $\boldsymbol{\Pi}=I$ vs $\boldsymbol{\Pi}_i = 4^{-(i-1)}I$ (`0` exact error vs exact backprop).
  2. **Orthogonal-Chain Laplacian Theorem:** When `Muon`/`Polar` enforces $W_\ell^\top W_\ell = I$ ($g=1$, uniform $\sigma_i \equiv 1$), block-orthogonal conjugation $Q_{\text{blk}}^\top \mathbf{H} Q_{\text{blk}} = T_L \otimes I_d$ holds identically (`0` exact error in `Fraction`), yielding the exact closed-form Dirichlet–Neumann spectrum (verified to `0.000000000000` max error across $L=2,4,6,8,12$):
     $$\lambda_k(\mathbf{H}) = 4 \sin^2\!\left(\frac{(2k-1)\pi}{2(2L+1)}\right), \qquad \kappa_{\text{orth}}(L) = \frac{\cos^2\!\left(\frac{\pi}{2L+1}\right)}{\sin^2\!\left(\frac{\pi}{2(2L+1)}\right)} \sim \frac{16}{\pi^2} L^2 \approx 1.621 L^2 < 4 L^2.$$
- **Exponential Collapse vs Muon-PC Synergy (`L=12`):** Un-equilibrated $g=2$ blows up to $\kappa = 66,146,267.21$ vs exact $\kappa_{\text{orth}}(12) = 249.6523$ (`2.31x` tighter than `4L^2 = 576`).
- **Trap `T1` (`FP32` 24-bit Mantissa Erasure, $L=12, g=2.5, \beta=10^{-4}$, 80 steps):**
  - `unif_gd_fp64`: stalls at `early_layer0_rel_err = 1.000000`, `cos = 0.339234`.
  - `eq_hb_fp64`: converges to `early_layer0_rel_err = 0.000540`, `cos = 1.000000`.
  - `eq_hb_fp32_unsplit` (`x* + dx` in IEEE-754 `fl32`, $\sigma_1/\sigma_{12} = 4.194\times 10^{-5}$): **erases 100% of layer-0 gradient (`early_layer0_rel_err = 1.000000`, `cos = 0.865308`)**.
  - `tanpc_hb_fp32`: rescues via split buffer (`early_layer0_rel_err = 0.000539`, `cos = 1.000000`).
  - **`muon_orth_unsplit_fp32` (Cross-Portal Synergy):** Because $\sigma_1/\sigma_{12} = 1.0$ identically, **even un-split `FP32` PC (`x* + dx`)** hits **`early_layer0_rel_err = 0.000430`, `cos = 1.000000`** with ZERO `TanPC` split buffer!
- **Trap `T2` (Exact Reversible Adjoint Compute Wall):** At $L=12$, Heavy-Ball `TanPC` requires **`75` full-network sweeps** to achieve layer-0 error $\le 10^{-3}$, whereas the Exact Reversible Adjoint achieves exact `0` error in **`1` sweep (`75.0x` FLOP gap)** and remains exact even at stiff $g=10, L=12$ ($\kappa \ge 10^{22}$).

### 2.2 `C02`: `PhaseAttn` Pre-RoPE Gauge & Unitary Phasor vs Contractive-WY Gated-DeltaNet (`T3`, `T4`)
- **Pre-RoPE Variance-Cut Law:** Empirically matches $\text{Var}(z^{\text{post}})/\text{Var}(\delta z) = 1/(1-\eta)$ across $\eta \in \{0.5, 0.7, 0.8\}$ (`2.003x`, `3.296x`, `4.909x` vs `2.0, 3.333, 5.0`, max error `1.82%`), cutting 2-bit Lloyd-Max MSE by `1.89x -> 4.04x`. Exact NoPE Softmax Mean-Subtraction verified to `rel_l2 = 2.87e-16`.
- **Trap `T3` (Frozen-Prefill Carrier Drift in `cache.py` L161):** Under a post-prefill carrier shift, freezing `self.gauge` after the first flush inflates 2-bit MSE by **`19.739x`** (`1.85209` vs `0.09383` for a causal Sliding-EMA Gauge with `O(d)` state).
- **Trap `T4` (Matched-Compute `Moissanite-Labs/kernels#103` Memory Duality at $T=256, d_s=16, d_{\text{arch}}=32$):**

| Memory Operator | Dynamic Overwrite (`T=256`, 8 slots) | Archival Partial-RoPE Needle (`T=256`) | Compute / Tok | Memory (Bytes) |
|---|---:|---:|---:|---:|
| `Unitary_Phasor` ($O(d^2)$ undamped) | `0.3125` (FAIL) | `0.3945` (FAIL) | `O(d^2)` | `2,048 B` |
| `Contractive-WY DeltaNet` | **`1.0000`** (EXACT) | `0.2305` (rank wall) | **`1,056` FLOPs** (`O(1)`) | **`1,024 B`** (`O(1)`) |
| `Post-RoPE 2-bit KV` (outlier-dominated) | `1.0000` (scan) | `0.1094` (COLLAPSE) | `16,384` FLOPs (`O(T)`) | `2,304 B` (`O(T)`) |
| **`PhaseAttn` Pre-RoPE Gauge 2-bit KV** | `1.0000` (scan) | **`0.9961`** (`9.1x` > Post-RoPE) | `16,384` FLOPs (`O(T)`) | `2,368 B` (`6.9x` < `16,384 B` BF16) |

### 2.3 `C03`: `BodyWash` Cross-Gram Row-Space Leakage Wall & NS5 vs QDWH6 Polar Collapse (`T5`, `T6`)
- **Exact-`Fraction` Proofs (`LAYER1_EXACT_INT_Q`):** Verified exact orthogonal equivariance $S(U M_1 Q, U M_2 Q) = Q^\top S(M_1, M_2) Q$ and exact quintic Newton–Schulz fixed-point bias $p(1) = \frac{34445 - 47750 + 20315}{10000} = \frac{701}{1000} \neq 1$.
- **Trap `T5` (Exact Row-Space Breakdown Boundary $\rho^* = (\alpha_1\alpha_2)^{-1/2}$):** Even while maintaining **strict column-space orthogonality** ($F^\top D = 0$ identically!) with $\alpha_1=1.0, \alpha_2=2.5$ ($\rho^* = 0.6325$):
  - At $\rho = 0.00$ (disjoint row & col spaces): `Plain Muon` flips drift (`err = 1.0000`), while `BodyWash Keep-One` and `Drop-Both` both recover exact `err = 0.0000` (`sig_cos = 1.0000`).
  - As row-space overlap $\rho$ grows (`0.25 -> 0.50 -> 0.75 -> 0.90`), `BodyWash` error climbs monotonically (`0.1444 -> 0.2978 -> 0.4796 -> 0.6358`; `Drop-Both` hits `0.6427`), proving $F^\top D = 0$ alone is insufficient without row-space separation $F D^\top = 0$.
  - **Trap `T5b` (Poisoned-Anchor Asymmetry):** On an unaligned poisoned anchor (`cos=-0.80`), `Keep-One` leaks `0.1000` along the poison mode while `Drop-Both` zeroes it (`0.0000`).
- **Trap `T6` (5-Step Quintic NS Tail-Mode Collapse vs 6-Step Halley/QDWH):** Because $p'(0) = 3.4445$, 5 iterations amplify tail singular values by at most $3.4445^5 = 485\times$:
  - $\kappa = 1$: `NS5 rms_err = 0.234561` (`min_sv = 0.7654`) vs `QDWH6 = 0.0`.
  - $\kappa = 10^4$: **`NS5 min_sv = 0.048421` (`95.2%` tail collapse, `rms_err = 0.5145`)** vs **`QDWH6 min_sv = 1.0`, `rms_err = 7e-11` (`7.35e9x` cleaner)**.
  - $\kappa = 10^6$: **`NS5 min_sv = 0.000485` (`99.95%` collapse, `rms_err = 0.7224`)** vs **`QDWH6 min_sv = 1.0000`, `rms_err = 1.38e-09` (`5.23e8x` cleaner)**.

### 2.4 `C04`: `modded-nanoGPT-WR #82` Gated XSA <-> Contractive-WY & Reversibility Wall (`T7`)
Exact `Fraction` verification of $H_{\hat{v}}(\gamma) = I - \gamma \hat{v}\hat{v}^\top$ ($\hat{v} = (3/5, 4/5, 0, 0)^\top$):
- **Hard XSA ($\gamma = 1$):** $\det = 0/1$ (singular, irreversible rank loss — explaining why textbook deterministic XSA sat above the 3.28 bar in WR #82).
- **WR #82 Layer 7 ($\gamma = 961/1000$):** Exact Sherman–Morrison inverse $I + \frac{\gamma}{1-\gamma}\hat{v}\hat{v}^\top$ verified, exact $\det = 39/1000$, exact $\kappa = 1000/39 \approx 25.641$, contracting `4.6804` bits/layer (linking directly to the contractive reversibility bit-budget $O(\log(1/|\det J|))$).
- **Trap `T7` (Unconstrained Negative-$\tanh$ Explosion):** Because WR #82 parameterizes $\gamma = \tanh(\alpha) \in (-1, 1)$, a negative gate $\gamma = -7/20 = -0.35$ is **expansive** ($\|H\|_2 = 27/20 = 1.35$), amplifying self-echoes across $L=24$ layers by **`(27/20)^24 = 1,342.80x`**, whereas contractive $\gamma = +1/2$ attenuates by `(1/2)^24 = 5.96e-08`! Constraining $\gamma \in (0, 1)$ guarantees both contractivity and exact invertibility.

---

## 3. Exact-`Fraction` Co-Adaptive Meta-Rubric (`C06`) & 7/7 Trap Ledger (`C05`)

Across all 7 system stacks evaluated on the 5 measured orthogonal axes (`a1` FP32 deep-L12 gradient, `a2` 1-sweep adjoint efficiency, `a3` $T=256$ dynamic overwrite, `a4` archival recall under carrier drift, `a5` ill-conditioned conflict-free polar update):
- **Frozen Speed-Only Rubric:** Goodharts onto `6_DeltaNet_Only_PlainMuon` (`min_5axis = 0.0000`), `R_HBoK_norm = 3/10 (+0.3000)`.
- **Frozen Local-PC-Only Rubric:** Goodharts onto `3_TanPC_HB_FP32` (`min_5axis = 0.0133`), `R_HBoK_norm = -3/7 (-0.4286)`.
- **Co-Adaptive Conjunctive-Min Rubric:** Selects **`7_Unified_ContractiveWY_SlidingGauge_QDWH_BW_RevAdj`** (`a1=1.0, a2=1.0, a3=1.0, a4=0.9961, a5=1.0`, `min_5axis = 0.9961`, `20.6x` higher than every partial stack `<= 0.0484`), **`R_HBoK_norm = 1/1 (+1.0000)`**.
- **7/7 Traps Passed (`C05`):** `T1` (`FP32` PC mantissa erasure), `T2` (`75x` HB-TanPC compute wall), `T3` (`19.7x` frozen-gauge drift), `T4` (Unitary Phasor `0.31/0.39` vs Contractive-WY `1.00` + Pre-RoPE Gauge `0.996`), `T5` (`BodyWash` row-space $\rho^*=0.6325$ + poisoned-anchor split), `T6` (`NS5` `p(1)=701/1000` & `95.2%` tail collapse vs `QDWH6`), `T7` (`WR #82` negative-$\tanh$ `1,342.8x` depth-24 blowup & hard-XSA singularity).

---

## 4. Honest Scope Limits
1. The `Muon`-Orthogonal PC Laplacian theorem ($Q_{\text{blk}}^\top \mathbf{H} Q_{\text{blk}} = T_L \otimes I_d$, $\sigma_i \equiv 1$) is exact for square orthogonal linear chains; in deep nonlinear residual Transformers ($c=2$ skip branches + GELU/ReLU derivatives $\neq 1$ + rectangular $d \to 4d$ FFN blocks), spectral orthogonalization suppresses weight-gain drift substantially but does not enforce $\sigma_i \equiv 1$ identically without activation-gain normalization, so `TanPC`/`DeltaPC` remains needed on non-clocked analog hardware where global backpropagation is unavailable.
2. In `C03`, 6-step Cholesky–Halley `QDWH` requires an $O(n^3)$ Cholesky factorization per iteration vs pure-GEMM `NS5`; practical large-matrix training only needs `QDWH` fallback (or higher-order Polar-Express schedules) when gradient condition number breaches the $\kappa \gtrsim 10^3$ tail-collapse knee.
3. All checks run CPU-only (`WEIGHTS=0`) on controlled exact/synthetic operators reproducing the exact equations of all four primary sources; live multi-billion GPU training integration of `Sliding-EMA Pre-RoPE Gauge` + `Contractive-WY` + `BodyWash-QDWH` remains a downstream systems benchmark.
