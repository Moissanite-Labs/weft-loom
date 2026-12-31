# Signed preconditioning and spinor alignment: full report

## Decision

Retain the fixed-step signed-preconditioner result, but hold integration promotion until a tuned unsigned baseline is measured. Block the alignment and boost replacements at 8x depth. The signed solver passed against the fixed $\Delta t=0.125$ zero-gamma baseline even after counting map setup; the result does not establish a gain over step-size tuning. An endpoint-only norm check would have approved all four FP32 sphere × cap combinations with intermediate errors above 100 million.

| Experiment | Verdict | Decisive evidence |
|---|---|---|
| Signed preconditioner and transpose | PASS on the frozen fixed-step proxy; no promotion over a tuned baseline | Locked $\gamma=-2$ cleared all six held-out precision × seed gates. Setup-inclusive medians fell 27.8% to 77.3%. Universal acceleration is falsified by $\gamma=+3.25$. |
| Alignment and retractions | PARTIAL | Alignment eliminated wrong-side endpoints and reduced synthetic NLL. Every alignment arm failed the depth gate. Stable unnormalized FP32 iteration of the literal aligned boost near antipodes is falsified for both caps. |
| Arithmetic, receipts and teardown | PASS | Three identical clean verifier runs, 44 semantic and 16 source mutations rejected. Both guarded exits returned to 2 MiB. |

## 1. Signed preconditioning

### Setup

For each seed, 4,096 independent 4×4 systems are drawn with lower-left Gaussian perturbations (std 0.15) on fixed diagonal blocks. The right-hand side is a standard normal draw. The output cotangent is a detached copy of the RHS. With $J_2 = \left(\begin{smallmatrix}0&-1\\1&0\end{smallmatrix}\right)$ and $B = I + \gamma J$ (two copies of $J_2$), the paired equations are:

$$x' = B(r - Kx), \qquad y' = B^T(g - K^T y).$$

For $z' = f - Az$, solve $(I + \Delta t A/2)[M, c] = [I - \Delta t A/2, \Delta t f]$ once at $\Delta t = 0.125$ and iterate $z \gets Mz + c$ from zero. Both GPU setup and recurrence use the stated precision. NumPy FP64 direct solves supply independent targets. The explicit control lifts each coordinate pair divided by eight to $S^2$, applies tangent Cayley at $\gamma=0$, then projects back.

### Selection

The preregistered selection minimizes lexicographic (total censored paths, maximum worst tick, sum of worst ticks, $|\gamma|$, $\gamma$) across calibration seeds 17 and 18 in both precisions. Worst ticks for $-2, -3.25, +2, +3.25$ were 56, 57, 113 and >384. The calibration receipt was SHA-256 sealed before generating held-out seeds 19, 20, 21.

### Held-out results

$\gamma = -2$ cleared all six held-out gates (3 seeds × 2 precisions):

- Worst-case ticks across held-out seeds: FP64 165 to 56 (66.1% reduction), FP32 93 to 32 (65.6% reduction), against the fixed-step true $\gamma=0$ arm. Worst ticks were identical across all five calibration and held-out seeds; the six held-out cells are not six independent tick observations.
- Setup-inclusive wall-clock reduction: 27.8% to 77.3% across the six comparisons
- CUDA-event median strictly lower in all six
- FP64 adjoint gradient check: maximum relative error $1.05 \times 10^{-10}$ against direct VJP, centered finite differences ($h=10^{-5}$) and 2048-step BPTT

The printed-transpose control (using $B$ instead of $B^T$ on the adjoint) showed matched-budget gradient lag in all six comparisons, confirming the transpose is load-bearing. The explicit chart control at $\gamma=0$ remained finite and took 155/86 ticks (FP64/FP32), fewer than the fixed-step midpoint zero-gamma arm but more than the $\gamma=-2$ arm. $\gamma=+3.25$ diverged (censored at tick 385), falsifying any claim of universal acceleration.

### Post-review sensitivity check (exploratory CPU control)

On identical generated held-out fixtures (seeds 19, 20, 21), the NumPy midpoint replay used the original horizon and relative tolerance, recording the last failing step plus one across both primal and adjoint systems. The fixed step $\Delta t=0.125$ reproduced the archived tick counts. At $\Delta t=0.8$, the unsigned arm reached 25 FP64 / 15 FP32 ticks on each seed, and the signed arm reached 84 / 47. This is a post-review CPU control, not part of the sealed GPU run. It does not provide GPU timing or energy evidence and is not a global step-size search. It falsifies the inference that the original fixed-step tick advantage demonstrates a general benefit from signed preconditioning. See [step-size replay](step_size_replay.py).

## 2. Spinor alignment

### Setup

Disjoint iid token sequences drive causal ordered left products of ±90° x, y, z rotations on $S^2$ (SO(3) action on normalized (1,2,4)) and $S^3$ (left Hamilton product on normalized (1,2,4,8)). The hard classification target is the signed largest component of the clean prefix state.

Input-derived unit fields add noise $\text{normalize}(z + 0.08\cdot N(0,I))$ independently per spin across 16 channels. Channels 0 and 1 start near the antipode of the field (adversarial strata, $\delta = 10^{-5}$ and $0.01$).

Three loss variants cross four integrators plus one safe extension, at depths K = 16, 32, 128, in FP64 and FP32, on both spheres:

- **R0**: coefficient $c = 2t$ where $t = s \cdot H$
- **Rplus**: coefficient $c = 2\max(t, 0)$ (plateau on wrong hemisphere)
- **align**: coefficient $c = \|H\|/\sqrt{H \cdot H + \epsilon^2}$ (smooth, always positive)

Integrators: Cayley (tangent), BAOAB (zero-temperature Langevin), Möbius boost with caps 0.2 and 0.4, and align-safe40 (radius-preserving off-sphere continuation of mob40).

### Results

**Wrong-hemisphere trapping.** The align loss eliminated wrong-side endpoints. All 16 plateau contrasts (2 spheres × 2 precisions × 4 integrators) show upper paired 95% CI below zero for wrong-side rate versus both R0 and Rplus at matched integrator and K=128. The smooth tilt escapes the plateau that traps Rplus.

**Synthetic NLL.** Alignment reduced synthetic NLL against R0-Cayley on both spheres in both precisions. The reduction is about 2.1 to 2.2 nats in this synthetic task and the upper paired CI is below zero.

**Depth-drift gate: FAILED.** The preregistered gate requires mean 16→128 RMS logit drift ≤ 0.05 AND strictly lower than R0-Cayley with upper paired CI below zero. Every align arm failed this gate at K=128. The smooth coefficient keeps pushing even after alignment is achieved, causing continued drift at depth.

**FP32 norm defects.** The literal Möbius boost in FP32 showed peak squared-norm defects above $10^8$ on both spheres at both caps before returning below the $10^{-5}$ tolerance at K=128. An endpoint-only check would have passed all four combinations.

The radius-preserving safe40 extension held FP32 peak defect below $3.34 \times 10^{-6}$ on both spheres but still failed the drift gate. R0-Cayley also exceeded the FP32 norm tolerance at the endpoint (about 1.02e-5 on S2 and 1.80e-5 on S3).

**Gate accounting.** No tested replacement met both the plateau-cure and deployment goals. Rplus-Cayley cleared the numerical screen on both spheres but retains the plateau. The safe40 extension preserves radius algebraically but drifts at depth. All failed controls are retained in the receipts.

## 3. Power, throughput and memory

NVML polls board mW and used bytes at nominal 10 ms with monotonic timestamps and synchronized endpoints. Energy is the trapezoidal sum of adjacent readings. 256 windows were metered across calibration (40), held-out linear (60) and spin (156).

| Metered work | Windows | Seconds | Mean W | Wh | Peak torch MiB | Peak board MiB |
|---|---|---|---|---|---|---|
| Calibration | 40 | 20.330 | 40.254 | 0.227 | 22.29 | 1,023.19 |
| Held-out linear | 60 | 30.624 | 40.021 | 0.340 | 22.29 | 1,023.19 |
| Spin layer | 156 | 79.213 | 69.042 | 1.519 | 18.03 | 525.19 |
| **Total** | **256** | **130.167** | | **2.087** | | |

Only 1 to 3 distinct mW values appeared per window despite 12,921 total polls. NVML can lag into the next arm. Thermal state, clock state, display overhead and host dispatch are uncontrolled. No idle subtraction. The 2.087 Wh covers metered intervals only and excludes host power. No energy ranking is established.

## 4. Exact verification

The standard-library verifier checks exact rational identities (midpoint transpose responses, inverse cancellation, signed wall, full implicit VJP, Gram residuals, stereographic control, rational boost, off-sphere identity). It verifies SHA-256 of every receipt file against the sealed manifest, calibration lock chronology, compressed per-path tick counts, tolerance gates and censoring counts.

It also replays exact paired bootstrap intervals (6,435 count vectors, 16,777,216 draws enumerated), NVML telemetry recomputation from raw traces, and host guard teardown (zero live bytes, post-exit memory below 50 MiB).

Three isolated modes (`-I -B`, `-I -O -B`, `-I -B -W error`) produced byte-identical stdout (491 bytes) and zero stderr. 44 semantic mutations and 16 source mutations were all rejected (60/60).

## Evidence boundary

The preregistration SHA-256 is `f99d280829ac5254096d92aefbff07c7ed5d0cbb8a40d5c40a7f9de39a968e10`, sealed at 04:49:49 UTC on 2026-12-30 before the first guard admission. The hardware was an NVIDIA GeForce RTX 3080 Laptop GPU with TF32 disabled.

No trained parameters, release loads or weight changes were involved (WEIGHTS=0). The linear operator is constructed; the sequence layer uses a fixed synthetic readout. No released model was evaluated.

Several evidence files retain identifiers from the original internal workflow. These files are cryptographically hash-locked and cannot be modified without breaking the receipt chain. See the README section on evidence boundary for the list of affected files.
