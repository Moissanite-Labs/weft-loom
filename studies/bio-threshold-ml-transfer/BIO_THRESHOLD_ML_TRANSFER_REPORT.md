# When does a local error take over?

A single routing cut drove every nonnegative fault towards zero in a synthetic attention head. On two linked blocks the same cut left a whole block able to sustain error. For researchers designing error controls, the difference is whether every route capable of amplifying error passes through the cut.

This Stage 2 study takes the operators in `Foundation-0/definition#56`, under `studies/epidemic-error-threshold/`, into four synthetic ML systems. The source supplies the mathematical conditions. The experiments ask what those conditions predict in finite runs and what happens when a mechanism changes.

All 12 primary comparisons passed the registered test. Five stress comparisons reversed, two failed to separate the alternatives and one favoured the stated direction. That last result missed the forecast. A bounded signal can rise at every measured step.

## What counts as evidence

**N0** covers the existing mathematical laws. **N1** covers their joint use in these four constructions, the additional proofs and the paired tests. These tags distinguish reuse from synthesis. They make no claim of priority. No literature review, training corpus or deployed system enters the study.

The [registration](PREREGISTRATION.json) fixed 20 directions, forecasts, kill rules and seeds 0 through 15 before the paired run. Its SHA-256 digest starts with `ce25f673b572`. The local seal detects edits against the recorded digest. It supplies no independent timestamp.

Each seed contributes one paired result to each comparison. Within a domain all alternatives share the fault, initial state, noise or sampling tickets. Python's random generator starts at 1,000 times the domain number plus the seed. The five streams cover routing, drift, copying, pools and module deletion. No seeds were replaced or excluded.

A win means the left alternative did better on that seed. Benefit is left minus right for larger scores, right minus left for smaller scores. Exact zeros are ties. For each comparison let n count nonzero signs and k count the less frequent sign. The two-sided sign probability is

$$
p=\min\left(1,\frac{2}{2^n}\sum_{j=0}^{k}\binom nj\right).
$$

The null assumes independent fair signs across seeds conditional on non-ties. With no signs, p is 1. Holm correction sorts all 20 probabilities, breaking ties by comparison ID. At rank r starting from 1, the adjusted value is the running maximum of `min(1,(21-r)p)`. All calculations use fractions.

A majority of nonzero signs with adjusted p at most 1/20 earns W or R according to direction. F means insufficient evidence either way. A primary claim requires W. A missed primary blocks a claim of success for its whole domain. The forecasts for stress tests use the same decision rule. A reverse counts against the stated direction even if predicted.

These probabilities describe the specified draws. Several signs follow from the algebra throughout the sampled range. Repeating them across seeds checks the implementation and parameter range. It gives no estimate of how often the same assumptions hold in a trained network.

## All registered comparisons

P marks a primary comparison and S a stress test. Counts give wins, ties and reversals in that order. Median benefits are rounded for display. [Exact results](contrasts.csv) retain every fraction. Lower final error is better in R1 to R3 and R5. R4 asks whether mass grew. All other rows favour the larger share.

| ID | Role | Left versus right | Counts | Median benefit | Raw p | Holm p | Forecast | Result |
|---|---|---|---:|---:|---:|---:|---|---|
| R1 | P | Hub vs uniform | 16/0/0 | 1.28299e16 | 1/32768 | 5/8192 | W | W |
| R2 | P | Hub vs random | 15/1/0 | 9.39308e16 | 1/16384 | 5/8192 | W | W |
| R3 | P | Hub vs clipping | 16/0/0 | 9.02239 | 1/32768 | 5/8192 | W | W |
| R4 | S | Capped step 24 vs 6 | 15/1/0 | 0.0517115 | 1/16384 | 5/8192 | F | W |
| R5 | S | Dense hub vs uniform | 0/0/16 | -0.288237 | 1/32768 | 5/8192 | R | R |
| T1 | P | Permanent vs temporary | 16/0/0 | 0.729160 | 1/32768 | 5/8192 | W | W |
| T2 | P | Step 18 vs 19 | 16/0/0 | 0.000944663 | 1/32768 | 5/8192 | W | W |
| T3 | P | Step 18 vs 20 | 16/0/0 | 0.00672241 | 1/32768 | 5/8192 | W | W |
| T4 | S | Noisy early vs peak | 7/0/9 | -0.00884734 | 26333/32768 | 1 | F | F |
| T5 | S | Fast early vs peak | 0/0/16 | -0.00126845 | 1/32768 | 5/8192 | R | R |
| A1 | P | 95% vs 94% at 40 | 16/0/0 | 0.0322266 | 1/32768 | 5/8192 | W | W |
| A2 | P | 40 vs 50 at 95% | 16/0/0 | 0.0322266 | 1/32768 | 5/8192 | W | W |
| A3 | S | 229 vs 230 at 99% | 1/15/0 | 0 | 1 | 1 | F | F |
| A4 | S | Sharp vs repair at 94% | 0/0/16 | -0.118164 | 1/32768 | 5/8192 | R | R |
| A5 | P | Clean vs noisy verifier | 16/0/0 | 0.0322266 | 1/32768 | 5/8192 | W | W |
| G1 | P | Shared start vs round 8 | 16/0/0 | 0.359548 | 1/32768 | 5/8192 | W | W |
| G2 | P | High variance vs 1/2 | 16/0/0 | 0.0726238 | 1/32768 | 5/8192 | W | W |
| G3 | P | 1/2 vs low variance | 16/0/0 | 0.0625160 | 1/32768 | 5/8192 | W | W |
| G4 | S | After mixing vs 1/2 | 0/0/16 | -0.0632029 | 1/32768 | 5/8192 | R | R |
| G5 | S | After overhead vs 1/2 | 0/0/16 | -0.0543497 | 1/32768 | 5/8192 | R | R |

The [paired observations](pairs.csv) share controls. In A1, A2 and A5 the three right arms all ended at zero. The same clean batch therefore accounts for all three differences. Adding up signs does not create 320 independent experiments.

## 1. Which routes have to shrink?

The four domain files sit in `lean/Transfer/`. Their theorems use the `Transfer` namespace. The library root is `lean/Transfer.lean`.

Let K map a vector of nonnegative activation errors to the next vector. For a positive diagonal scale D and nonnegative weights A, use $K=D^{-1}A$. The spectral radius is the largest magnitude of any eigenvalue. Every initial error tends to zero iff $\rho(K)<1$.

The rational test in `Source/Spectral.lean` uses a positive row vector v with every entry of vK strictly below its counterpart in v. This weights the channels so each step reduces the total. Without such a vector, some nonzero profile reproduces itself or grows. See `subcritical_iff_extinct` and `dichotomy`. The equality case does not guarantee decay.

The synthetic head reads one weighted average with weights a/19, where a has one 10 and nine ones. Output i multiplies that average by its own gain aᵢ. Thus K is aaᵀ/19. Summing the nine ordinary channels gives the two source coordinates and their update matrix.

$$
K_{\rm grouped}=\frac1{19}
\begin{pmatrix}100&10\\90&9\end{pmatrix}.
$$

For this rank-one map the cost is the sum of the cuts. Damping row i by fraction dᵢ removes dᵢaᵢ²/19 from the sole nonzero eigenvalue, initially 109/19. The largest reduction per unit cost is at the hub. A cut of 91/100 there leaves 18/19. Uniform fraction p works iff 10p exceeds 900/109. Its cost is therefore more than 90000/9919 times this hub cut.

The separate nine-leaf star has no self loops. Control requires a hub cut above 8/9 or a uniform cost above 20/3 for those respective policies. The ten-channel results are `Routing.lean` theorems `head_stable`, `uniform_budget` and `cost_ratio`.

**Faults.** One channel receives a pulse from 1/20 to 1. All runs use 24 updates. Uniform decay removes 91/1000 per row. Random damping applies the hub budget to a random row, hitting the hub once. Clipping limits each output to 909/1000. That matches the nominal cost on ten unit preactivations only. Realised clipping depends on the input.

Median final error mass was 0.06761 under the hub cut and 9.09000 under clipping. Uniform decay left about 1.28 times 10¹⁶. The latter figure comes from repeated gain without normalisation. It has no units of model loss.

**The forecast that missed.** Capping undamped outputs at 1/4 bounds mass by 5/2. R4 tested for a rise between two steps. The median rose from 2.448288 to 2.49999993. The sign test detected that rise even though the uncapped growth factor no longer described the trajectory.

The following explanation came after the run. By step 6 the hub was at its cap in every seed, with nine equal remaining gaps d. One update replaces d by 9d/19. The oracle checked the resulting eighteenth power against step 24. `cap_gap` proves the formula from that state. A gap of zero explains the tie. `cap_decay` proves that clipping still preserves decay when the linear map contracts.

**Dense stress.** Two blocks of five have weights 1/5 within each block and 1/100 across. Every channel has the same centrality. Cutting index zero leaves the other block able to sustain itself. Uniform decay leaves row sums 0.95445. `dense_counterexample` and `Transfer.lean`'s `routing_reversal` prove the switch. The failure concerns concentrating the budget under a tie. The linear criterion still applies.

## 2. How much capacity remains after a spike?

Each recurrent channel partitions its slots into available S, active error I and frozen F. The common signal is the sum of both active shares. In one update channel j moves b Sⱼ I available slots into error and freezes g Iⱼ active slots. All flows use the same prior state. Without rounding the totals follow

$$
S'=S-bSI,\qquad I'=I(1-g+bS),\qquad F'=F+gI.
$$

`Drift.lean` proves this reduction for one step, any run with fixed rates and a simultaneous freeze in `read_step`, `read_run` and `read_freeze`. The score is the share that never entered error. Frozen slots cannot return. A training process that reuses them would need a different operator.

For positive initial error and S above h = g/b, the peak occurs at the first crossing of h. If its height is J, remaining capacity eventually falls below $h^2/(h+J)$. The overshoot is a shortfall below h greater than hJ/(h+J). See `Source/SIR.lean`'s `overshoot`. At step 120 the normal grid runs had median S of 0.184803 against h of 1/2. All 16 met the bound by then.

**Release.** A zero coupling clamp keeps S unchanged and multiplies I by (1-g) each step. For g below one, a finite clamp leaves positive error from a positive start. That error grows immediately on release if S still exceeds h.

Under restored constant rates, positive residual error suffices for eventual S below h. `release_gap` makes the stronger condition for immediate rebound explicit alongside the source's `temporary_policy_wall`.

**Finite test.** Each channel starts with half of 10¹² slots. The initial active fraction is 1% plus a perturbation of at most 0.0005, split 10% to 90% into the first channel. Normal b and g are 1/2 and 1/4. Integer transfers round down. Starting at step 6, the temporary clamp lasts six updates. The permanent clamp lasts through the observation window.

Every temporary run rebounded on the first restored update. Median final S was 0.207856 under release and 0.937016 with the clamp maintained. The latter suspends all coupling. The score charges no cost for lost useful work.

**Timing.** A single intervention keeps one quarter of active slots, rounded down. Its time is relative to the first untreated global maximum, known in hindsight. The normal peak was always 19. Moving one step earlier saved a median 0.0945 percentage points. At b = 4/5, g = 2/5 and an initial share near 2%, peak 10 beat step 9 every time.

At the unperturbed starts, `Source/Examples.lean`'s `timing_before_peak_claim` and `timing_at_peak_claim` certify the long-run rankings against every other step. `pre_beats_peak` gives the direct comparison. These are separate from the 120-step grid measurements.

Drawing b anew from 1/8 and 7/8 moved the untreated peaks between 10 and 38. Median final S was 0.32003 early, 0.32796 at peak and 0.32497 late. The noisy early contrast failed. The late score here is descriptive. No online peak detector was tested.

## 3. How long can a correct trace sustain itself?

A trace is exact only when every autoregressive step is correct. With constant probability q of continuing correctly given a correct prefix, the chance of finishing exactly is $Q=q^L$. In the sharp model an exact trace has reward A and every other trace has reward a, with A > a > 0. Errors cannot return to the exact class.

With x the current exact share, reward determines which traces are copied. In an infinite population the next share is

$$
x'=\frac{QA x}{A x+a(1-x)}.
$$

For positive initial x and q, every start tends to zero iff QA is at most a. Above the threshold the positive limiting share is (QA-a)/(A-a). For q strictly between zero and one, the ceiling $L_{\max}$ is the last integer with $q^L>a/A$. Equality belongs to loss. See `Source/Quasispecies.lean`'s `eigen_threshold`, `eigen_persists` and `length_ceiling`.

**Verifier.** With A = 10 and a = 1, assigning the high reward to a fraction f of errors gives expected wrong reward 1+9f. Selectivity falls to 10/(1+9f). This model weights by expected reward. It does not sample a separate verifier verdict for each trace.

| Fidelity q | False positives f | Selectivity | Last viable length |
|---|---:|---:|---:|
| 99/100 | 0 | 10 | 229 |
| 19/20 | 0 | 10 | 44 |
| 19/20 | 1/20 | 200/29 | 37 |
| 47/50 | 0 | 10 | 37 |

`Sequence.lean` proves the strict fall in `verifier_degrades`. Its `horizon` lifts adjacent rational inequalities to a statement for every length. `exact_lengths` certifies the first three rows and `Transfer.lean`'s `verifier_flip` proves the loss of length 40. The oracle computes all four ceilings by multiplication.

**Finite replacement.** Each batch starts with 2,048 exact traces. For 64 rounds the simulator draws a fresh batch from the reward-weighted offspring probabilities. It uses the same 2,048 uniform 64-bit tickets for all alternatives at each round. Comparisons to cumulative probability cutoffs use exact fractions. Ticket discretisation changes each cumulative probability by less than 2⁻⁶⁴.

At length 40 the final median count was 66 at 95% and zero at 94%. Adding verifier noise at 95% also gave zero in every run. At 99%, only one batch kept any exact traces at length 229, with 12 left. All 16 lost them at 230. Once a finite sharp batch hits zero it cannot recover. The asymptotic distinction was too small for this comparison.

**Repair.** At length 40 and 94% fidelity, the repair arm assigns weight 3 to a trace with one mistake. Half its descendants are exact. The rest join the absorbing error class. For this arm independent step errors give $H=L(1-q)q^{L-1}$ as the probability of one mistake from an exact parent.

Before normalisation the exact and repairable coordinates evolve under the matrix below. Other errors have unit weight.

$$
\begin{pmatrix}10Q&3/2\\10H&0\end{pmatrix}.
$$

`repair_bypass` proves that starting this block at (1,1) gives both coordinates at least (3/2)ᵗ at step t, even though the sharp model loses the exact class. This is a growth witness for the unnormalised block. The sampled repair arm ended with a median 242 exact traces. It changes both credit and the return path, so A4 cannot identify their separate effects.

**Where the factor above 40,000 comes from.** The source allows independent bit flips back to the exact sequence. `Source/Examples.lean`'s `collapse_forty_claim` bounds the long-run share from below at 19/20 by about 0.03168017 given a positive start, and from above at 47/50 by 721439/10¹². The ratio of these asymptotic bounds exceeds 40,000.

The oracle counts all ways to fix old mistakes and introduce new ones, grouping strings by their number of wrong bits. It verifies the six bounds for zero through five errors using worst inflow from all remaining groups. A1 used an absorbing error class. Its zero count cannot estimate this ratio.

## 4. Can groups retain experts that provide a shared feature?

A mixture of experts (MoE) routes work among modules. In this pool model contributors supply a common feature in proportion to their share p. Shortcuts consume the feature without producing it. Contributor mass grows by a factor 1+ap, shortcut mass by 1+bp. The shortcut's lower cost is encoded entirely as b > a. The simulation measures allocation share, with no hardware cost data.

**Shared pool.** At a = 1 and b = 2 let z be the initial shortcut mass per contributor. After t rounds the ratio is at least z + tz/(2+z). The contributor share tends to zero by `Experts.lean`'s `shortcut_takeover`. The initial share was drawn from a grid spanning 35% to 65%. The median went from 0.525 to 0.16545 in eight rounds.

**Group selection.** Let P be mean contributor share weighted by group size, and v its variance. Pool the output masses after local growth. The Price identity splits the global gain into a covariance with group growth minus loss within groups. Contributors lose locally whenever both types are present. Their global share rises iff

$$
v>\frac{(b-a)P^2(1-P)}{a(1-P)+bP}.
$$

`Source/Hypercycle.lean` proves `price`, `rescue_iff` and `variance_threshold`. At P = 1/2, a = 1 and b = 2, the line is 1/12. The next share equals (3/4+v)/(7/4-v). Two equally sized groups at 1/10 and 9/10 have v = 4/25 and yield 91/159. At 2/5 and 3/5 they have v = 1/100 and yield 38/87. See `rescue`, `moments` and `witnesses`.

In the experiment eight symmetric pairs made 16 groups per seed. Every pair started equally far above and below 1/2. The table gives the observed variance ranges and median final shares.

| One growth round | Minimum v | Maximum v | Median contributor share |
|---|---:|---:|---:|
| High spread | 0.146925 | 0.17305 | 0.572624 |
| Low spread | 0.007775 | 0.0139875 | 0.437484 |
| High, then mixing | 0.0091828125 | 0.010815625 | 0.436797 |
| High, then overhead | 0.146925 | 0.17305 | 0.445650 |

**Two ways to lose the gain.** Replacing fraction m of each group by the common composition multiplies v by (1-m)². At m = 3/4 the variance falls sixteenfold. Alternatively retaining fraction r of contributor output alone changes the test to (2+r)v > 1-3r/4. At r = 3/5 it requires v > 11/52, beyond the largest sampled value.

`mixing_variance`, `mixing_loss`, `overhead_threshold` and `costly_groups` give the algebra. The overhead is deliberately asymmetric. A common multiplier on both outputs cancels. One round of rescue establishes no long-run coexistence guarantee.

**Random founders.** With N independent founders sampled at share P, pooling expected output masses gives rescue iff (N-1)(b-a)P < a. The oracle enumerated 180 binomial cases against `founder_rescue_iff`. At P = 1/2 three founders give equality and 20 give 61/139. At P = 1/10 three give 7/58. Finite groups sampled around the expectation can differ.

**Module support.** Each module requires inputs and a gate, and produces a feature. Starting from feature zero, close the available set under input-ready modules, ignoring gates during closure. Drop modules whose inputs or all their gates are unreachable. Repeat to stability. This is the source's reflexively autocatalytic and food-generated set (RAF) expressed as feature dependencies.

`Source/RAF.lean`'s `maxRaf_unique` identifies the largest nonempty supported set when one exists. `core_monotone` proves that adding available inputs and modules preserves every old core member. A supported cycle need not start with gates already live. Membership says nothing about an expert's reward.

Each seed added five modules to a ring of three and removed one random module in a paired copy. Across 32 graphs the oracle traced dependencies backwards and checked 6,144 subsets. Their supported unions agreed with pruning. Deletion shrank nine cores and emptied six of those. These checks were descriptive.

## Verification and limits

Lean 4.37.1 checked 31 new theorems and 330 source theorems. The proof modules use only Init and local imports. A clean Lake build emitted no warnings. Fresh kernel replay and an independent `#print axioms` check covered the library. The only permitted core dependencies were `propext`, `Classical.choice` and `Quot.sound`. The [audit](lean_replay.txt) found no custom axioms.

The [independent oracle](verify_exact_oracle.py) imports no simulator code. It multiplies full routing matrices, reconstructs frozen mass, scans integer tickets and uses group moments. It enumerates sign assignments and recomputes Holm values by probability blocks.

All seven tables and the [receipt](oracle_replay.txt) matched byte for byte across three CPU runs. Seven deliberate field changes were rejected under optimisation.

Lean proves statements about the specified maps. The Python implementations share a random generator and remain outside the proof. Sampling, rounding and a finite horizon can change the outcome even with the same threshold. A transfer to a trained system would require evidence for its gain matrix, state update, conditional copying probabilities or sharing rules.
