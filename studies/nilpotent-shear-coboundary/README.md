# Complete Periodic-Cancellation Coboundary for Quantized Nilpotent Shears (`X1`)

We prove a sharp necessary and sufficient condition for periodic-sign quantized nilpotent matrix shears to maintain uniformly bounded operator discrepancy despite unbounded nominal polynomial growth.

The bundle contains a pure-`Init` Lean `v4.36.0` formalization (`190` public theorems, `23` audited explicitly in `X1Coboundary.lean`, zero Mathlib, zero `sorry`, verified by `lake env leanchecker --fresh`), a self-contained exact-`Fraction` Python certificate engine with separated `mode_infer` and `mode_check`, a 4-gate `counterfactual-harness` exact-rational grader (`1.000000000000`), and `48/48` kind-pinned planted-fault tests across `37` error codes.

---

## 1. Main Theorem & Four Machine-Checked Pillars

Let `W, E, H` be rational `d x d` matrices with `W` and `E` nilpotent, `E != 0`, and involution `H^2 = I`, `H W H = W`, `H E H = -E`. For period `p > 0` and periodic signs `sigma_j in {-1, +1}`, set `A = I + W`, `B_j = A + sigma_j E`, `P_0 = I`, `P_{t+1} = B_t P_t`, and `F_t = P_t - A^t`. Let `r = min{a : W^a E = 0}` and `f(z) = sum_{j=0}^{p-1} sigma_j z^{p-1-j}`.

```text
Theorem (periodic_cancellation_iff):
  sup_{t >= 0} ||F_t||_inf < infinity
    <==>  (E W = 0)  AND  (E^2 = 0)  AND  ((z - 1)^r | f(z))
    <==>  F_{t + p} = F_t   for all t >= 0.
```

Under these equivalent conditions, `U_t = I + F_t` has exact inverse `U_t^{-1} = I - F_t` and forms a uniformly bounded periodic discrete gauge coboundary `B_t = U_{t+1} A U_t^{-1}`. Replacing `E` by `u E` multiplies every `F_t` by `u`, killing all degree `>= 2` ordered chord defects (`chord_linear`).

### Exact Additive-vs-Multiplicative Boundary

For any fixed potential sequence `u_t`, the additive transport identity `d_t = u_{t+1} - A_t u_t` holds if and only if the `(d+1) x (d+1)` affine block matrix `[[A_t, d_t], [0, 1]]` satisfies the multiplicative coboundary `[[I, u_{t+1}], [0, 1]] [[A_t, 0], [0, 1]] [[I, -u_t], [0, 1]]`, telescoping `e_T = u_T + Phi_{T,0}(e_0 - u_0)` (`affine_coboundary_iff`, `affine_telescope_iff`). Restricting both sides to a bounded potential sequence `u_t` gives bounded affine coboundary equivalence.

For general multiplicative shears, the exact defect recurrence is `F_{t+1} = B_t F_t + sigma_t E A^t` (`Coboundary.lean:43-48`). Adding `E W = 0` simplifies `E A^t` to `E`, and adding `E^2 = 0` collapses `B_t F_t` to `A F_t`, yielding the additive form `F_{t+1} = A F_t + sigma_t E`. Dropping `E^2 = 0` breaks this collapse: for `W = 0` and `E = E_{21} + E_{32}` (`E^3 = 0 != E^2`), alternating signs reset the additive sum every 2 steps while the multiplicative product `(I - E^2)^k = I - k E^2` grows without bound (`cex_additive_vs_multiplicative`).

### Lean `v4.36.0` Module & Axiom Inventory (`leanchecker --fresh` Exit `0`)

| File | Core Theorems Proved (`0` Mathlib, `0` `sorry`, `0` `native_decide`, `0` `Float`) |
| --- | --- |
| `X1Coboundary/Matrix.lean` | Rational matrix ring laws, `newton_pow`, `newton_bounded` (bounded Newton-binomial polynomials are constant) |
| `X1Coboundary/Poly.lean` | `polyDiv_iff_shift`, `polyEvalMat_fPoly`, `polyEvalMat_shift`, `nilScalar` |
| `X1Coboundary/Coboundary.lean` | `necessity`, `periodic_cancellation_iff`, `periodic_cancellation_iff_shift`, `exists_nilpotence_index`, `shearF_eq_sum`, `gauge_inverse`, `gauge_coboundary`, `chord_linear`, `periodic_gauge_coboundary`, `affMat_mul`, `affine_coboundary_iff`, `affine_telescope_iff`, `affine_block_coboundary` |
| `X1Coboundary/Counterexamples.lean` | `cex_drop_involution` (plus proof no valid `H` exists), `cex_drop_nilpotent_E` (plus non-periodicity), `cex_additive_vs_multiplicative`, `walshE_eq` (exact rational nearest-integer rounding `Q(W) - W = E`), `witness_walsh_r2`, `walsh_bounded_iff` |

All `23/23` audited public declarations in `X1Coboundary.lean` (and all `190` public theorems across the four modules) depend on at most `[propext, Classical.choice, Quot.sound]`.

---

## 2. Exact-`Q` Verifier, Zonotope Separation & Counterfactual Grading

The self-contained Python suite under `python/` verifies the algebraic theorem, replays exact certificates with separated `mode_infer` and `mode_check`, evaluates the untouched vendored exact-`Q` zonotope implementation (`python/vendor/verify_tfp6_s8_codesign.py`, SHA-256 `86171df4...`), pins and grades through the vendored MIT `counterfactual_harness`, and runs `48/48` kind-pinned planted faults with matching clean twins.

### Rounded Walsh-Shear Exact-`Q` Zonotope Separation (`r = 2..6`)

Extending the 4-D Walsh shear (`m = (-1,1,1,1)`, `u = (1,-1,3,-1)/4`, `v = (1,1,0,0)`) to `W = [[u v^T, 0], [e_1 m^T, J]]` and `H = H_4 oplus (-I_{r-1})` yields exact nearest-integer rounding error `E = (m v^T / 4) oplus 0` with `E W = E^2 = 0`, `W^{r-1} E != 0`, and `W^r E = 0`.

| Order `r` | Certified Schedule Period `p` | Shared-ID Zonotope Peak (`T = 2p`) | Independent-Use Radius `C(T, r)` | Ratio |
| ---: | ---: | ---: | ---: | ---: |
| 2 | `4` (Thue-Morse `+--+`) | `1` | `28` | `28x` |
| 3 | `8` (Thue-Morse) | `2` | `560` | `280x` |
| 4 | `16` (Thue-Morse) | `8` | `35,960` | `4,495x` |
| 5 | `32` (Thue-Morse) | `64` | `7,624,512` | `119,133x` |
| 6 | `48` (Berend-Golan `< 64`) | Exact period reset certified | Non-optimal Thue-Morse length `64` beaten | Exact |

### Counterfactual-Harness & Integrity Receipts (`python/verify_all.sh`)

| Check | Measured Result (3-Mode `-I` Byte-Identical Parity, Zero Stderr) |
| --- | --- |
| Exhaustive periodic matrix/sign suite | `21,600` frames (`1,080` positive), `0` discrepancies |
| Separated `mode_infer` / `mode_check` | `5` exact certificates (`r = 2..6`), `108` coboundary steps, `120` zonotope steps, `3` sharpness counterexamples |
| `counterfactual-harness` (`verdict_x1_algebra.json`, `eps = 1/20`) | **4/4 gates PASS**, exact `final_score = 1.000000000000` (`decoy_collapse = 0 <= 1/5`, `equivariance = 0 <= 0` over 4 perturbations, `positive_control = 1 >= 1`, `frame_parity == 21600`) |
| Kind-pinned planted faults & clean twins | **`48/48` faults killed, `48/48` clean twins accepted**, `37` distinct error codes (incl. `BAD_EQUIVARIANCE`, `HARNESS_HARD_ZERO_BROKEN`, `BAD_ROUNDING`, `BAD_NILPOTENCE`, `BROKEN_COBOUNDARY`, `README_INTEGRITY_FAILED`, `CLAIM_WITNESS_MISMATCH` on 6 swaps, `FLOAT_FORBIDDEN`, `BARE_ASSERT_DETECTED`, `CS33_NO_INPUT`, `HELPER_DIGEST_DRIFT`) |
| Synthetic rollout grader integration | `4,608` prefixes, `9,216` replays, `12` block grades, `4,096` exact sign flips per Holm test (`acquisition_status = PENDING_LIVE_SILICON_RUN`) |

---

## 3. Hardware Arithmetic Witness & Single-Pass `LUT4` Scale Comparison

### Verified Physical Mechanism (`data/ane_q15_16_spatial_witness.txt`)

On live Apple M1 Max 16-core H13 ANE (`Q15.16` accumulator tick `tau = 2^{-16}`), a single stored weight `w = 2^{-6}` acts on signed inputs `x = s (4n+1) 2^{-12}` with `s in {-1, +1}` and `n = 1..8`.

The exact product `s (n + 1/4) tau` produces oppositely signed decoded errors `-s tau/4` at input gain `g = 1` and `+s tau/4` at gain `g = 2` on **`16/16` signed pairs**, alongside **`16/16` matched `n + 3/4` same-sign controls** (`5/5` ANE convolutions, `39,911,424` DCS read bytes, SHA-256 `dbad358f...`). This witness uses distinct spatial slots and is strictly separated by claim ID from end-to-end recurrent rollout claims.

### Single-Pass `LUT4` Scale Comparison (`Nanbeige4.3-3B` `L21.down_proj`)

Prior live H13 ANE measurements on `Nanbeige4.3-3B` `L21.down_proj` (`3072 x 10752`, `H_512 + D_512 + LUT4 g64 + Peel4`) compare fixed single-pass input gain `g = 1` (`p = 0`) against `g = 2` (`p = 1`). They record `rmse_vs_orig_w = 0.660851` (Pass 1) and `0.630177` (Pass 2) at `g = 1`, versus `0.660868` (Pass 1) and `0.630181` (Pass 2) at `g = 2`.

Total ANE arithmetic error `rmse_vs_w_hat` is `0.008892` (Pass 1, `74.32x` smaller than `rmse_vs_orig_w`) and `0.004522` (Pass 2, `139.34x` smaller). Single-pass gain switching between `g = 1` and `g = 2` changes layer RMSE by `0.00256%` on Pass 1 and `0.00063%` on Pass 2.

These single-pass RMSE numbers do not measure paired `(1, 2)` versus `(2, 1)` recurrent rollouts, downstream KL, or end-to-end drift. The coupled 2-pass rollout therefore remains strictly `PENDING_LIVE_SILICON_RUN`, while the observed `74.32x` to `139.34x` gap motivates testing input-gain cancellation in FP16 or low-amplitude regimes alongside weight-space gauge alternation.

---

## 4. Prior Art & Novelty Boundary (Gate 9)

- **Classical `N0` baselines (explicitly excluded from our novelty claim):** Higher-order moment cancellation via Thue-Morse and Walsh sign schedules `(z - 1)^r | f(z)` is classical in dynamical decoupling (Hayes et al., `arXiv:1109.6002`) and Littlewood polynomials (Berend and Golan, 2008/2020, including the length-48 `r = 6` word verified here).
- **Dynamic quantizer `N0` baselines:** Dynamic feedback quantizers (Azuma and Sugie, 2008/2011) and Sigma-Delta quantized networks (O'Connor and Welling, `arXiv:1611.02024`) are classical for scalar and vector feedback loops.
- **Targeted `N2`-eligible contribution:** The full necessity direction of `periodic_cancellation_iff` under involution `H` for unbounded noncommuting nilpotent shears (`sup_t ||P_t - A^t|| < inf => E W = 0, E^2 = 0, (z - 1)^r | f(z)`), its three sharpness counterexamples (`H`, nilpotent `E`, and the `E^2 = 0` additive-vs-multiplicative boundary), and its pure-`Init` Lean `v4.36.0` formalization. Any hardware-level `N2` claim for recurrent ANE error cancellation remains contingent on the pending live `Nanbeige4.3-3B` rollout.

---

## 5. Tri-Family Routing Provenance & Reproducibility

Every component was routed unmodified through `ant-router` with zero self-verification:

| Slice | `ant-router` Domain & Route | `task_sha256` (prefix) | Authoring Family |
| --- | --- | --- | --- |
| Lean `v4.36.0` Library (`X1Coboundary/`) | `lean` / `ROUTE_GREEN` | `c02f40337011bac6` | Claude Code `claude-opus-5-6` (`--effort high`) |
| Exact-`Q` Verifier, Grader & Fault Suite (`python/`) | `systems` / `ROUTE_GREEN` | `7bbcee7ff1cf39ae` | Regular Codex `gpt-6.2-sol` (`high`, normal speed) |

Reproduce every check from this directory with `./r4.sh`.
