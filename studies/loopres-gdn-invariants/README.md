# Looped Depth, Recurrent Precision Allocation, and Compiler Invariants

**Question.** Which algebraic rules govern masked depth readers (`LoopRes` and `Block AttnRes`), Pass-1 Schur projection, delta-rule recurrent precision (`GatedDeltaNet` and `FlashKDA`), and static PTX passes (`ftlc`), and where do naive surrogates break?

**Status.** `complete` (exact algebraic and operational-semantics certificates). **Preregistration.** Not preregistered; every claim below is a deductive identity, counterexample, or finite state-space theorem with an executable checker.

This study contributes verifiable contracts for `Moissanite-Labs/weft-loom#104` alongside recurrent precision and compiler soundness rules linked to `Moissanite-Labs/kernels#103` and `Moissanite-Labs/kernels#128`.

## Contents

- `RedaptGdnInvariants.lean`: standalone `import Init` Lean 4.37.1 proof file containing 31 theorems (zero Mathlib, zero `sorry`, zero `admit`, zero `native_decide`, zero `maxHeartbeats`).

- `verify_redapt_gdn.py`: standard-library Python exact rational (`fractions.Fraction`) and integer oracle covering 7 suites with zero floating-point rounding and zero bare `assert` statements.

- `SHA256SUMS.txt`: SHA-256 manifest sealing the three study files.

## How to Rerun

Exact Python oracle (all three interpreter modes must exit 0 and emit byte-identical JSON with payload hash `a762760214d20f9548600ca80b28a51029af3d5a1b4c2c6c25a4bd5120e319fb`):

```bash
python3 -I -B verify_redapt_gdn.py > out_ib.json
python3 -I -O -B verify_redapt_gdn.py > out_iob.json
python3 -I -B -W error verify_redapt_gdn.py > out_ibwe.json
sha256sum out_ib.json out_iob.json out_ibwe.json
```

Standalone Lean 4.37.1 compilation and fresh kernel check (pure `Init`, no Mathlib build required):

```bash
lean -o /tmp/RedaptGdnInvariants.olean RedaptGdnInvariants.lean
LEAN_PATH="/tmp:$(lean --print-libdir)" leanchecker --fresh RedaptGdnInvariants
sha256sum -c SHA256SUMS.txt
```

## Results

### 1. Masked depth readers and residual isolation

Both `Block AttnRes` and `ReDAPT LoopRes` normalize keys via RMSNorm (`f_eps(x) = x / sqrt(mean(x^2) + eps)`) and mix raw values. On identical ordered slots with the same `eps`, a content-only direction `w` matches biased logits `u^T f_eps(x_i) + b_i` iff `C_n F(w - u) = C_n b`, where `C_n = I - 11^T / n`.

For arbitrary independent source vectors (`n >= 2`), functional equality requires constant `b` and `w = u`. Shared implementations of biased reads need an explicit source mask and augmented keys `(f_eps(x_i), k_i)` paired with `(u, q)` without re-normalizing the concatenation.

In projective coordinates `(Z, N) = sum_{i in S} exp(z_i) (1, x_i)`, swapping two disjoint source groups obeys `r_11 - r_00 = (Z_10 / Z_11)(r_10 - r_00) + (Z_01 / Z_11)(r_01 - r_00)` with coefficient sum `1 + Z_00 / Z_11 > 1`. Dropping a residual from the numerator while keeping its mass in the denominator changes the output by `5/168` in the exact swap witness.

For conceptual-only and output-only residual arms (Arms B and C), residual values must be excluded from normalization mass, queries, routing, sequence length, caches, and dynamic compute before the decoder. Swapping the residual stream at fixed conceptual state must leave pre-decoder traces identical.

### 2. Frozen tangent fitting and Pass-1 Schur protection

For a frozen on-policy distillation cache with `J = W^{1/2} d(log p)`, `y = W^{1/2} (log q - log p)`, subspace basis `N_1`, and thin SVD `B = J N_1 = U Sigma V^T`, `k` plain gradient steps of size `s` from zero reach squared error `<= 2 * delta` iff `||y_perp||^2 + sum_i (1 - s * sigma_i^2)^{2k} c_i^2 <= 2 * delta`.

At `p = b`, `sqrt(b)` lies in the left null space of `J`, producing a local normalization floor proportional to `KL(b || q)^2` that must be subtracted before blaming representation rank.

Unconditional Pass-1 protection via tangent Schur projection `P_M = I - M^{-1} A^T (A M^{-1} A^T)^+ A` breaks in three exact cases:

| Failure mode | Exact verified witness | Consequence |
|---|---|---|
| Refit parameter variance blowup | `A = (1, 0)`, `J = (1, 1/10)` | Prediction rank survives, while minimum-norm parameter variance trace increases `101x` (`K = 101/100`, `K_P = 1/100`). |
| Curvature breaks tangent freeze | 8-mask loop cube, `B_1 = a + b^2`, start `(1, 0)`, step `(0, 1/4)` | Initial Pass-1 Jacobian is `(1, 0)`, yet finite step moves Pass-1 exit `1 -> 25/24`, flipping a `49/48` decision and dropping `lambda_min` from `1` to `255744/263879`. |
| Projection and BF16 rounding do not commute | `w = (1, 4)`, `d = (1/200, -1/200)`, `X_1 = (1, 1)^T` | `d * X_1 = 0`, yet `[Q_BF16(w + d) - w] * X_1 = 1/128`. |

Positive path alignment (`cos(D, V) = 1`) does not guarantee super-additive interaction in `G_11 - G_10 - G_01 = 2 <D, V>_b + <H, 2(e_00 + D + V) + H>_b`. An exact rational witness (`b = (99/100, 1/100)`, `D = V = (1, -1)`, `H = (-3/2, 3/2)`) gives alignment `2` and interaction `-7/4`; the log-softmax witness gives interaction strictly below `-0.139`.

### 3. Recurrent energy law, serving attribution, and allocator

For a delta-rule chunk `X_t = (I - beta_t k_t k_t^T) D_t X_{t-1} + beta_t k_t v_t^T` with `0 < alpha_{tj} <= 1`, `0 < beta_t <= 1`, `||k_t|| <= 1`, exact chunk factorization yields `X_C = D X_0 + R^T U` with `T = diag(beta_i^{-1}) + tril(A B'^T, -1)`. Because `sym(T) >= (1/2) I`, `||T^{-1}||_2 <= 2` uniformly in `C`, sharp in the alternating-vector limit (`4 - 3/C`).

Separating carry error `E_0`, state-view cast error `e`, solve residual `r`, and final cast `xi` yields `E_C = P E_0 + (P - D) e + R^T T^{-1} r + xi`. Value and solve residuals obey the sharp energy law:

```text
||R^T T^{-1} r||_F^2 <= sum_{i=1}^C (||r_i||^2 / gamma_i) * prod_{j>i} a_j^2 <= ||r||_F^2
where gamma_i = 2 / beta_i - ||k_i||^2 >= 1 and a_j = max_m alpha_{jm}.
```

Equality (`1/1`) holds for unit key, `beta = 1`, `alpha = 1`, and a last-row perturbation. For a tied value projection `v_i = W x_i` with error `E_W`, endpoint state error factors as `E_C = L_C E_W^T` with `L_C^T L_C <= H_v`. For dual-stream reads `r = N / Z` with `|dZ| < Z`, error obeys `||dr|| <= (||dN|| + ||r|| * |dZ|) / (Z - |dZ|)`.

Format range, rounding, and serving attribution receipts:

- FlashKDA chunk length `C = 16` at log-decay bound `L = 5` satisfies `exp(85) < 2^126 < exp(90)`, giving `C_max = 17` normal tokens in BF16 and step-1 failure in E4M3FN (`exp(5) > 64`), while `2^{-20} exp(-80) < 2^{-134}` rounds to BF16 zero.

- BF16 update erasure depends on Voronoi cells `Q(w + eta * d) = w`: on fixed `v = (1, 2^{-12}, ..., 2^{-12})` (`len = 100`), two nonzero updates of equal L2 norm (`10^{-3} ||v||`) erase `100%` and `1%` of entries respectively.

- A contractive GatedDeltaNet channel (`s_0 = 1`, `k = 1`, `alpha = 1023/1024`, `beta = 1/16`, drive `+1/1024`) stalls at `1` under per-token BF16 rounding, whereas 16 exact steps plus one endpoint store reach `129/128`, flipping three placed margins (`1.002, 1.004, 1.006`) from `2/10` to `5/10` wins.

- Across all three valid overlap counts (`0, 1, 2` joint wins) for ten binary tasks comparing `2/10` vs `5/10`, exact two-sided discordant binomial p-values are `29/64`, `3/8`, and `1/4`; aggregate scores alone do not identify a backend cause.

- On the two-group benchmark (`128` weights each, `C = 16`, budget `0.056`), role-separated allocation picks `E4M3` for the writer and `W4` for the single-use read (`1,552` bits, bound `0.05576 <= 0.056`), beating uniform `BF16` (`4,096` bits) while rejecting `W4` on the writer (`0.13824 > 0.056`).

### 4. Three compiler verification rules (`ftlc` PTX pipeline)

| Pass class | Required invariant | Verified counterexample when violated |
|---|---|---|
| Barrier elimination (`IdleBarriers`) | Certify consecutive full-CTA barriers with matching scope, dominating/postdominating order, and terminating thread-private intervening code; delete one barrier, recompute, and recheck. | Deleting both barriers on a stale analysis admits a stale peer read in `W -> A -> P -> B -> R` (proven in 2-lane operational semantics; keeping `AB`, `A`, or `B` allows `0` stale traces). |
| Low-half register packing (`HalfRegisters`) | Prove `pi(f(x)) = f_16(pi(x))` (`pi(x) = x mod 2^16`) across the whole def-use class and reject high-half consumers, full comparisons, and wide carries. | `add`, `mul`, bitwise ops, and `selp` preserve mod-`2^16` equivalence on all `65,536` values, whereas `shr 16` separates `0` from `65536`. |
| Address and accumulator range checks (`IntRanges`) | Widen address operands before multiplication and prove `|s_0| + sum_i |a_i b_i| <= 2^31 - 1` independently for signed-i32 accumulators. | At `grid.x = 2^21, block.x = 1024`, last block base `2,147,482,624` exceeds `IntRanges`'s assumed ceiling `2,146,435,071`, and `+ 1024` wraps to `-2^31`. For four unrestricted signed-INT8 products per step, `K_max = 32767` is sharp (`4 * 32768 * (-128)^2 = 2^31`). |

A fixed per-prompt overhead model does not explain the printed `ftlc` prefill rates: `512` vs `2048` tokens imply `81.05` vs `38.97 ms` saved on B300 and `66.38` vs `82.45 ms` saved on B200. Exact kernel benchmarks must separate clean build time, fresh-cache driver JIT load time, first correct answer, and warm steady-state latency (`T_build + T_cold + n * T_warm`).

## Limits

- The Lean theorems and exact Python checks certify the stated algebraic identities, inequalities, operational-semantics models, and finite counterexamples. They do not substitute for live checkpoint Jacobians or Pass-1 Agree/Disagree evaluations on trained looped models.

- Paired teacher-forced serving traces across vLLM releases, GPU GPTQ throughput measurements for role-separated allocation, and locked-clock SASS profiles for `IdleBarriers` and `HalfRegisters` are not included here and remain open experimental checks.

## Disclosure

Drafted and verified with automated agent assistance under human direction. Every theorem and numeric check is independently replayable from the committed Lean and Python source files.
