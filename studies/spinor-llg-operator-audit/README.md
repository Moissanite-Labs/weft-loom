# Exact operator audit of spinor-loop LLG claims

This record audits operator claims made about spinor-loop LLG integrators and the released HexODE S7 chiral model. A Python standard-library verifier checks each claim with exact rational arithmetic and FP64 experiments, and a CPU replay tests the released champion on 16 validation boards.

Four claims fail with direct counterexamples. The remaining claims are proved exactly, sharpened, or proved only under stronger hypotheses than stated. Not preregistered: this is an audit of existing claims, not a preregistered experiment.

## Verdicts

| Claim | Verdict | What the evidence shows |
|---|---|---|
| Hopf stability wall at LLG equilibria | `SHARPENED` | Exact signed linear crossing on an invariant plane, plus a sharp robust bound: `norm(gamma A) < alpha (lambda_1 + lambda_2)/2` makes `-BK` Hurwitz on products `(S^2)^C` for any finite spin count, including non-normal K. A nonlinear Hopf bifurcation needs more. |
| Equilibrium cancellation integral | `PROVED_WITH_STRONGER_HYPOTHESIS` | The integral equals the inverse transpose iff the specified generator is positive stable. The true adjoint flips the precession sign; the written integral in the external feedback had it reversed. |
| Universal precession acceleration | `FALSIFIED_COUNTEREXAMPLE` | On one non-normal S7-proxy example, forward settling moves from 17.75 at g=0 to 7.375 at g=+2 and 5.375 at g=-3.25, but degrades to 42.50 at g=+3.25. The sign of g decides. |
| Antipode-safe residual `R_+` as a trapping cure | `FALSIFIED_COUNTEREXAMPLE` | `R_+` is identically `norm(H)^2` with zero tangent gradient across the whole negative hemisphere. Wrong stops drop 9 to 0, yet descent traps 51 of 105 starts on S^2 and 56 of 105 on S^3, identical to naive `R_0`. The alignment tilt `1 - s.H_hat` traps only the exact antipode. |
| Conformal `Spin+(D,1)` Möbius integrator | `PROVED_EXACT` | Exact rational norm preservation on `S^(D-1)` verified in Q for D in {2, 3, 4, 8, 16, 64}, with exact boost inverse. |
| Causal block-triangular spectrum | `PROVED_EXACT` | `det(zI + BK)` factors over the diagonal blocks when diagonal blocks are fixed. Transient gain and nonlinear contraction do not follow. |
| Released S7 champion contraction below 0.82 | `PARTIAL` (Stage A), `FALSIFIED_COUNTEREXAMPLE` (Stage B, Euclidean) | CPU replay: Stage A 16/16 below 0.82, Stage B 15/16. On validation board 14 a Stage 2B input pair separates by 1.81x in one tick despite directional gain 0.709. |
| Peel-to-PRNG as physical identification | `FALSIFIED_COUNTEREXAMPLE` | Intervention sensitivity is measurable, but physical uniqueness fails without identifiability and excitation. |

## Counterexamples

### Settling times refute universal acceleration

FP64 settling times on a constructed non-normal 4x4 proxy built from the champion's Stage 2A QK minor (decoded values in `s7_weights.txt`). Settling is one tick after the last relative Frobenius error above 1e-8, horizon 150, dt = 0.125.

| g | forward | true adjoint | written integral |
|---|---|---|---|
| +0.00 | 17.750 | 18.375 | 18.375 |
| +2.00 | 7.375 | 7.000 | 5.500 |
| -2.00 | 5.625 | 5.500 | 7.000 |
| +3.25 | 42.500 | 39.750 | 5.375 |
| -3.25 | 5.375 | 5.375 | 39.750 |

The written integral predicts fast settling exactly where the true adjoint is slow (5.375 predicted against 39.750 actual at g=+3.25) and slow where it is fast. With `K = I + J` and `alpha = gamma = 1`, the forward product `BK = 2J` sits at the wall while `K^T B = 2I` decays, so the two signs cannot share one conclusion.

### The antipodal plateau traps gradient descent

For unit s, Lagrange's identity gives `R_+(s,H) = norm(H)^2 - [max(0, s.H)]^2`. On the entire negative hemisphere `s.H < 0` this is constant at `norm(H)^2` and its tangent gradient vanishes, so every antipodal spin is stationary. Wrong-pole stops improve (9 to 0), but stopping is not descent.

Each sphere gets 96 isotropic starts, 8 near-antipodes at 1e-5 and the exact antipode, with fixed field `H = e_D` and 128 tangent Cayley steps of size 0.2.

| Sphere | wrong stops `R_0` to `R_+` | descent wrong `R_0` | descent wrong `R_+` | descent wrong `1 - s.H_hat` |
|---|---|---|---|---|
| S^2 | 9 to 0 | 51/105 | 51/105 | 1/105 |
| S^3 | 9 to 0 | 56/105 | 56/105 | 1/105 |

Of the trapped starts, 42 of the 96 isotropic starts on S^2 and 47 of 96 on S^3 stay wrong, and all 9 antipodal points stay trapped under both residuals. The alignment tilt frees every isotropic and near-antipode start; only the measure-zero exact antipode remains.

### Stage B of the released champion is not Euclidean-contractive

CPU replay of the unmodified released AVX2 evaluator, spin held fixed, 16 validation boards in file order.

| Stage | max gain, 25 power steps at 0.001 | boards below 0.82 | max tested secant |
|---|---|---|---|
| A | 0.7899 | 16/16 | 0.9141 |
| B | 0.8319 | 15/16 | 1.8101 |

On board 14 Stage B, secant gains are 1.810066, 1.809345 and 1.809334 at perturbation radii 0.01, 0.03 and 0.1, while the paper-style directional gain reads 0.709. Board 7 Stage B misses the 0.82 bound with Ritz modulus 0.831063. These are finite differences on the deployed map; Ritz values carry no rigorous spectral enclosure.

### Peeling measures sensitivity, not identity

In a two-row readout example a row swap costs 16 and an independent norm-matched replacement costs 6 in expectation, so a tolerance of 8 separates the interventions. Identification still fails in general: iid noise on the observed dictionary gives coefficient error 0.01353, while the same noise projected orthogonal to the dictionary gives 5.47e-16.

A rank-one last-column perturbation is invisible to a column-masking readout, and orthogonal plus paired-Gaussian controls show zero MP99 outliers yet order-one swap costs. Physical uniqueness needs full column rank of the observation operator plus excitation; a shared discrete tick alone does not identify a unique continuum equation.

## Reproduce the results

Run from this directory with Python 3.14.8 and its standard library, CPU only.

```bash
export CUDA_VISIBLE_DEVICES=""
ulimit -v 2600000
sha256sum -c SHA256SUMS
python3 -I -B verify_spinor_llg_operators.py
python3 -I -O -B verify_spinor_llg_operators.py
python3 -I -B -W error verify_spinor_llg_operators.py
python3 -I -B run_r4.py
```

The three verifier modes must exit 0 with empty stderr and byte-identical stdout (SHA-256 `b7038b52e380ca99667807607fe3a7d4a6862e55dfccc43f55240d4c8d132d03`, 2295 bytes, ending `PASS rejected 36 mutations/counterclaims (21 distinct)`). `run_r4.py` re-checks the three modes, rejects five in-memory source mutations and fails closed on any mismatch; `R4.txt` records one passing run.

`replay_hex.sh` documents the CPU replay procedure for the released model. It takes an external HexODE checkout as its argument and expects two helper scripts from the audit workspace that are not committed here. It compiles CPU C++ only and needs x86 AVX2, F16C, FMA and BMI2.

Changes on the way in: the verifier was renamed and its docstring no longer carries an internal campaign tag, `run_r4.py` was updated to the new filename, and `replay_hex.sh` had two machine-specific default paths replaced by a required argument and a plain interpreter default.

No mathematical content changed; the verifier stdout is byte-identical to the original audit run.

## Evidence

| Files | Contents |
|---|---|
| `verify_spinor_llg_operators.py` | Exact rational and FP64 verifier, standard library only |
| `run_r4.py`, `R4.txt`, `r4_mode*.stdout`, `r4_mode*.stderr` | Three-mode parity driver, receipt and per-mode captures |
| `stage2_pilot.py` | Batched forward and true-adjoint solver screen, CPU default |
| `s7_cpu.cpp`, `replay_hex.sh` | Read-only adapter to the released AVX2 evaluator and the replay procedure |
| `s7_probe.txt` | Per-board gain, Ritz and secant measurements for both S7 checkpoints |
| `s7_weights.txt` | Decoded champion and supervised checkpoint values |
| `cpu_ref.txt` | Upstream CPU reference output: symmetry, AVX2 parity and solver checks |
| `INPUT_SHA256SUMS` | SHA-256 of the third-party inputs, which are not committed |
| `SHA256SUMS` | Checksums for every other file in this record |

## Proposed signed-preconditioning pilot

`stage2_pilot.py` screens signed preconditioning on a frozen equilibrium branch. It advances the forward system and the effective adjoint `y' = B^T(g - K^T y)` side by side under an implicit midpoint rule, with signed preconditioner `B = alpha I + gamma J` on paired planes, g in {0, +2, -2, +3.25, -3.25}, dt = 0.125, FP64 tolerance 1e-9 and FP32 tolerance 1e-5, censoring beyond 384 ticks.

The CPU default runs 32 systems on seed 17 as a correctness check. The gated GPU path targets 4096 systems per seed over seeds 17 to 21 with a median of 9 synchronized recurrent timings. No GPU run was made or scheduled for this record.

Promotion gate: a fixed sign chosen on seeds 17 and 18 must show zero censored cases, at least 20% fewer worst-case ticks and lower median time on seeds 19 to 21 versus g=0, in both precisions. Setup-inclusive cost gets rechecked before any speed claim.

Related open work in this org: [kernels#91](https://github.com/Moissanite-Labs/kernels/pull/91) carries a verified fused-decode buffer fix with the same standard-library verifier pattern.

[holosphere#37](https://github.com/Moissanite-Labs/holosphere/pull/37) reports the frozen-LFM3 covariance and paired-birth study; its U7 quaternion observer and M2 baseline are the public counterparts of the observer numbers used as baselines here.

## Scope and limits

CPU only throughout: `CUDA_VISIBLE_DEVICES=""`, one numerical thread, address-space limit 2,600,000 KiB per process. No GPU calls, no CUDA builds, no Lean builds. Raw third-party checkouts are unchanged and not committed.

The settling proxy is constructed from the first 2x2 input minor of head 0 of the champion's Stage 2A QK product; the full catcher has a different Jacobian. CPU replay numbers are finite differences on the deployed map, and CUDA training diagnostics can differ in arithmetic, quantization and trajectories; the cause of the Stage A 16/16 against Stage B 15/16 discrepancy is unresolved.

Verdicts apply to the stated equations and the tested instances. Nothing here certifies training outcomes, wall-clock speedups, other checkpoints or all warm leaves. Empirical task scores quoted in the external feedback remain unverified.

## Disclosure

AI assistance drafted and ran this record. Every exact-arithmetic claim reruns from the committed scripts with the Python standard library only.
