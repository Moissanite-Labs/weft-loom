# Control laws in discrete learning and feedback loops

A scalar learner can take two very close step sizes and give almost the same error for dozens of updates. At one size every initial history converges. At the other some histories fail to converge. This study gives researchers the exact boundary and the trajectories on both sides.

These synthetic CPU-only transfer experiments test whether formal control laws appear in controlled discrete machine learning (ML), state-space model (SSM) and feedback loops. All parameters come from the equations or the seed rule. The study makes no claims about large pretrained language model (LLM) weights or GPU wall-clock speedups.

## How to read the evidence

A state is the information a recurrence carries between steps. A readout is the part it shows to a loss function or a controller. Stability here means that the unforced state or the error from a specified target tends to zero for every allowed start. In a linear system this is Schur stability, which requires every eigenvalue to have magnitude below one.

A proof can establish a limit over arbitrarily many steps. A paired experiment asks what a particular score detects in a fixed window. The distinction matters even for the sign of an effect. Changing a route less often can reduce state energy while increasing prediction error.

The local design in `PREREGISTRATION.json` fixed the contrasts, forecasts, scores and draws before the benchmark ran. Its digest has no external timestamp. The additional observer reading after the scored shock was added as a diagnostic. It changes no pair, forecast or test.

Each seed from 1 to 16 supplies one pair per contrast. A draw uses the SHA-256 digest of the colon-separated seed, tag and optional indices as an unsigned integer. Reducing it modulo the stated range selects an input. Both sides share the specified inputs. The arithmetic uses integers and exact fractions throughout.

## All 25 comparisons

Lower scores win. The effect is the right score minus the left. A positive sign counts for the left even where the score tests an inequality, as in H1 and P4. The forecast column records the expected lower side or allows mixed signs. The last column gives the adjusted two-sided probability.

| ID | Left score | Right score | Forecast | Left wins | Right wins | Ties | Holm p |
|---|---|---|---|---:|---:|---:|---:|
| H1 | Absolute readout | Largest state magnitude | Left | 16 | 0 | 0 | 25/32768 |
| H2 | Absolute readout | Reduced loss | Tie | 0 | 0 | 16 | 1 |
| H3 | Two sensors | Readout alone | Left | 16 | 0 | 0 | 25/32768 |
| H4 | Perturbed readout | Exact readout | Mixed | 6 | 9 | 1 | 1 |
| R1 | Four steps per block | Alternation | Left | 16 | 0 | 0 | 25/32768 |
| R2 | Four steps per block | Three steps per block | Left | 16 | 0 | 0 | 25/32768 |
| R3 | Hold through change | Follow change | Right | 0 | 16 | 0 | 25/32768 |
| R4 | Hold noisy request | Follow noisy request | Mixed | 11 | 5 | 0 | 1 |
| W1 | Filtered constant | Raw constant | Left | 16 | 0 | 0 | 25/32768 |
| W2 | Filtered alternation | Raw alternation | Right | 0 | 16 | 0 | 25/32768 |
| W3 | Full subtraction | Half subtraction | Mixed | 2 | 14 | 0 | 137/4096 |
| W4 | Filtered pulse | Raw pulse | Right | 0 | 16 | 0 | 25/32768 |
| D1 | Lower gain, late | Lower gain, early | Left | 16 | 0 | 0 | 25/32768 |
| D2 | Upper gain, late | Upper gain, early | Right | 0 | 16 | 0 | 25/32768 |
| D3 | Oscillating, delayed | Oscillating, current | Left | 16 | 0 | 0 | 25/32768 |
| D4 | Integrator, delayed | Integrator, current | Right | 0 | 16 | 0 | 25/32768 |
| D5 | Flat history, delayed | Flat history, current | Tie | 0 | 0 | 16 | 1 |
| P1 | Large passive gain | Small passive gain | Tie | 0 | 0 | 16 | 1 |
| P2 | Opposing signs | Matching signs | Left | 16 | 0 | 0 | 25/32768 |
| P3 | Weak positive loop, final | Same loop, initial | Left | 16 | 0 | 0 | 25/32768 |
| P4 | Scaled error energy | Drive energy | Left | 16 | 0 | 0 | 25/32768 |
| Q1 | Clipped | Linear | Right | 0 | 16 | 0 | 25/32768 |
| Q2 | Three command levels | Clipped | Tie | 0 | 0 | 16 | 1 |
| Q3 | Rounded near zero | Clipped near zero | Mixed | 10 | 6 | 0 | 1 |
| Q4 | Clipped after shock | Linear after shock | Left | 16 | 0 | 0 | 25/32768 |

The [paired scores](data/pairs.csv) give 205 left wins, 130 right wins and 65 ties. The [test results](data/contrasts.csv) include the exact mean effect for each row. Scores have different units across questions. Pooling their magnitudes would mix state norms, prediction errors and energy bounds.

### Exact sign tests

For `w` wins and `l` losses, let `n = w+l`. The reference law gives each of the `2^n` nonzero sign strings equal probability. Retain ties in the tables and means. Exclude them only from the sign test. Its two-sided p is twice the sum of `binomial(n,j)/2^n` from zero through `min(w,l)`, capped at one. With no nonzero signs p is one.

The Holm-Bonferroni adjustment orders all 25 tests by raw p, breaking ties by identifier. At rank `i` starting at one, multiply p by `26-i`, cap at one and take the largest adjusted value through that rank. At `1/20` there are 18 rejections, 11 favouring the left and seven the right.

Seventeen contrasts had 16 identical nonzero signs. Each had raw p `1/32768`. W3 had raw p `137/32768` and ranked eighteenth. Multiplication by eight gave `137/4096`. The other seven adjusted probabilities were one.

Many signs follow from algebra. Some seeds change only scale or the starting phase of the same orbit, and several rows share a control. Holm permits dependence across tests. It cannot make these constructed signs into independent draws from a population of networks. The probabilities describe the fair-sign reference law.

## A readout can miss an entire mode

Start a two-coordinate recurrence at `(a,0)` just after an input pulse. The transition and readout are

```
A = [[2, 0], [1, 1/2]]
C = [1, -3/2]
x[k] = A^k (a, 0)
loss[k] = abs(C x[k])
```

The input excites a growing component. In the transfer function the plant pole at 2 cancels the filter zero at 2. In the state equations the same cancellation follows from `C A = C/2`. The first coordinate doubles, while the absolute error against a zero target halves. The second coordinate is `2a(2^k - 2^(-k))/3`.

For a unit pulse, `State.norm_and_loss` proves that the largest absolute coordinate is `2^k` and its product with the loss is one. It uses `bounded_output_hides_growth`. Positive scaling by a multiplies both quantities by a. H1 and H2 use horizons from 9 through 16. The scalar comparison starts at a and halves at every step.

Seed 1 starts at `15/8`. At step 13 the readout is `15/65536` and the first coordinate is `15360`. H4 adds a small signed coefficient to the first entry of C. For this seed the change is `-1/4096`. At step 6 it cancels the remaining output. The perturbed loss then grows to `245745/65536` at step 13. H4 scores only step 6.

### What a second sensor identifies

Stack C above CA to form the two-step measurement matrix O. The observability Gramian `Oᵀ O` measures the total squared signal a starting state produces. The direction `v = (3,2)` doubles under A and gives zero output. `State.silent_mode` proves that any number of observations through C alone leaves this direction invisible.

H3 fits the size r of an injected change `r v` by least squares along v. It reports squared error on r. With no signal the fit returns zero by convention. Adding a sensor for coordinate one gives responses 3 and 6 to v over two steps. The energy is 45 and the Gramian determinant is `225/16`. The noiseless fit recovers every r.

`State.probe_separates` and `State.perturbation_energy` give the exact tests. The [state history](data/states.csv) and [probe measurements](data/probes.csv) separate cancellation in the ordinary output from detection with access to the internal state.

## Holding a route changes two different errors

The router chooses between `A = [[1/2,4/3],[0,1/2]]` and its transpose. Each is stable in isolation. Starting from `r(3,1)`, applying the transpose and then A multiplies the state by `9/4`. After k such pairs its squared norm is `10r²(81/16)^k`. This is the unforced recurrence in `Routing.alternating_features` and `Routing.alternating_energy`.

Dwell time means the number of consecutive steps with one route. R1 and R2 compare squared norms after 24 steps, starting with the transpose. Holding for four steps gave the smallest final norm at every scale. `Routing.paired_blocks` proves that the product of two runs of length three is unstable, while the product for length four is stable.

The stronger guarantee asks about every sequence with a given minimum stay. `Routing.exact_minimum` uses `shortest_stay` to prove convergence at the ends of completed runs exactly when that minimum is at least four. A minimum of three allows a bad schedule. Individual schedules with short runs can still be stable.

### Following real and false changes

R3 and R4 give both predictors the same fresh feature vector x at each of 24 steps. The target is the correct expert's output on x. Sum the squared prediction errors. One predictor follows each request. The other reads the first request of every four-step block and holds it. No prediction feeds the next input in these two rows.

Choosing the wrong expert costs `16/9` times the squared norm of x. In R3 the true route changes one to three steps into each block and requests are correct. Immediate routing makes zero errors. In R4 the correct route stays fixed and a request flips when its draw falls in one of four residue classes.

Holding ignores some false alarms and prolongs others. It won 11 seeds and lost five. `Routing.mismatch` and `Routing.lag_reversal` give the single-step cost for either event. The [switching paths](data/routes.csv) and [prediction losses](data/prediction.csv) record the two tasks separately.

## Which disturbances get louder

Take disturbance d, subtract a fraction a of the preceding sample and measure the remaining error against zero. The residual operator S and the correction T satisfy

```
S d[t] = d[t] - a d[t-1]
T d[t] = a d[t-1]
S + T = I
```

On a scalar frequency component this reads `S + T = 1`. The split alone permits many filters. Here S has taps `[1,-a]`. Its corresponding causal feedback loop has zero initial tap and then `a^j` at lag j. `Waterbed.causal_inverse` proves the convolution identity and `Waterbed.filter_step` gives the sample update.

For nonzero a, `Waterbed.finite_gain_cost` uses `loop_amplifies` to show that any uniform upper bound on the ratio of output energy to input energy exceeds one. On a general four-frequency grid with at most four taps and first tap one, suppressing the constant component forces amplification elsewhere. `Waterbed.outside_dc` gives that weaker location guarantee.

For this two-tap family the location is explicit. Constant inputs have amplitude factor `1-a`, alternating inputs `1+a`. `Waterbed.high_from_low` proves that reducing the first squared factor below one raises the second above one. This displacement of error across frequencies is the waterbed effect.

W1 to W3 average squared residuals over 16 samples with periodic prehistory. W4 uses one pulse preceded by zero. Full subtraction removes a constant, multiplies alternating energy by four and doubles pulse energy. The [signal table](data/bands.csv) stores the correction and residual of every sample.

For `d[t] = L + (-1)^t H`, the mean squared residual is `(1-a)² L² + (1+a)² H²`. Full subtraction beats half subtraction exactly when `L² > 7 H²`. Only seeds 7 and 16 met that condition. Seed 7 had `L = 2`, `H = 1/4` and scores `1/4` and `73/64`. The equivalence is `Waterbed.crossover`.

## A learning rate with an irrational boundary

The learner fits a scalar parameter w to a target b. The gradient of half the squared error is `w-b`. Let d be its age in steps, K the gain and a the multiplier on the current error before the update.

```
w[t+1] = b + a (w[t]-b) - K (w[t-d]-b)
e[t]   = w[t]-b
e[t+1] = a e[t] - K e[t-d]
```

`Updates.learns_iff` proves that convergence to b for every history is equivalent to stability of the centred error loop. At `a = 1` this is gradient descent on the scalar quadratic. Other a values add separate dynamics. The history starts at indices `-2,-1,0`, so shifting the origin supplies the initial values in the proof.

At `a = 1` the stable positive gains satisfy `K < 2` for a current gradient, `K < 1` for age one and `K² + K < 1` for age two. For positive K the last condition is equivalent to `K < (√5 - 1)/2 = 1/φ`, where φ is the golden ratio. The polynomial comes from the stability test for `z³ - z² + K`.

| Two-step gain | Exact margin `1 - K - K²` | All histories converge | Change in mean squared error |
|---|---:|---|---|
| 144/233 | 1/54289 | Yes | Fell by 0.015% to 0.016% |
| 89/144 | -1/20736 | No | Rose by 0.040% to 0.041% |

The two successive Fibonacci ratios differ by `1/33552`. `Updates.golden_cut` and `Updates.adjacent_gains` compare fractions directly. `Updates.irrational_boundary` transfers `no_rational_ceiling`. No rational cutoff classifies every rational gain. The square root describes the real boundary. The proof never rounds it.

D1 and D2 compare steps 41 through 60 with steps 21 through 40 on the same trajectory. The displayed percentage ranges enclose the 16 changes relative to the earlier mean. These are small finite differences. The universal stability verdict comes from the polynomial conditions. An unstable recurrence may still have particular starts that decay.

### When a stale gradient helps

D3 sets `a = -1/2` and `K = 3/4`. Using the current error gives multiplier `-5/4`. Delaying one step gives a stable second-order recurrence. D4 sets `a = 1` and `K = 5/4`. Now the current multiplier is `-1/4` and one step of delay is unstable. Both rows score mean squared error on steps 21 through 40.

`Updates.delay_reversal` combines the companion's `delay_can_help` with the positive integrator bounds. D5 uses a flat history with gain `144/233`. Its first delayed gradient equals the current gradient, giving 16 ties as in `Updates.first_step_tie`. The [stability margins](data/limits.csv) and [parameter histories](data/weights.csv) keep the two kinds of evidence separate.

## Feedback signs matter at large gain

Two scalar blocks carry states x and y. The first sees input u and the second sees v. A drive w enters the first port. The two port equations are solved together at every step.

```
x' = x/2 + u             y' = y/2 + v
v  = p (x + u)           u  = w + sign p (y + v)
```

For sign `-1` and zero drive, the two blocks exchange energy through a skew-symmetric connection. Each block is passive for positive p. Its stored energy `p x²` after a step equals one quarter of its previous value plus the product of its input and output. The two input-output products sum to zero.

The exact signal gain of one block is `3p` for positive p. The small-gain test guarantees a feedback bound when the product `9p²` is below one. Above that threshold the test is inconclusive. A growing upper bound on distances cannot establish that the distances grow.

`Residual.solve_ports` gives the simultaneous solution. `Residual.distance_drop` proves that every squared distance between two states falls to a quarter in one step. `Residual.any_product` uses `passive_with_any_gain` to cover arbitrarily large products of squared gain bounds. The [port table](data/ports.csv) lists the ordinary gain product `9p²`.

P1 compares products from 36 to 900 with `9/25`. Both sides retain `1/65536` of the initial squared norm after eight steps. The tie concerns energy. The coordinates can differ.

### Reversing the second output

Sign `+1` is equivalent to negating the second block's output in the original connection. With state 2 and input 1 that block stays at 2 while supplying a negative input-output product. `Residual.not_passive` rules out every nonnegative storage function with nonnegative loss rate for this sign change and positive p.

At `p = 1/2`, equal starting coordinates grow by `3/2` per step under positive feedback. P2 compares this with the contracting sign after eight steps. At `p = 1/5`, equal coordinates shrink by `3/4` under positive feedback. P3 compares their squared norm after eight steps with its initial value.

P4 starts at zero and applies 16 signed drives at `p = 1/5`. The product is `9/25`. Every run satisfies `(16/25)² sum(u²) ≤ sum(w²)`. The theorem `Residual.broken_passivity_bound` proves the corresponding small-gain inequality for every horizon when `0 < 3p < 1`.

## Clipping can preserve a cycle

A controller estimates a two-coordinate state x from its first coordinate. It requests minus twice the second coordinate of its estimate h. Apply the command directly, clip it to the interval from -1 to 1 or round the clipped value to the nearest of `-1,0,1`. Halfway cases round to zero.

```
A = [[0,1],[-9/10,3/10]]       B = (0,1)ᵀ
C = [1,0]                      L = (3/10,-81/100)ᵀ
K = [0,2]                      request = -K h
x' = A x + B u
h' = A h + B u + L (C x - C h)
```

Both equations use the applied command u. The plant A, the linear controller loop `A-BK` and the estimation error matrix `A-LC` are Schur stable. The companion's `stable_parts_cycle` also proves stability for each fixed multiplier between zero and one on the controller gain. Clipping changes the effective multiplier with the state.

Start with a perfect estimate on the orbit

```
(2,-4) → (-4,-2) → (-2,4) → (4,2) → (2,-4)
```

Starting at `(2,-4)`, the applied commands are `1,1,-1,-1`. Rounding leaves them unchanged. `Quantized.quantized_agrees`, `Quantized.all_phases` and `Quantized.persistent_cost` prove the sequence has four distinct phases, squared norm 20 and zero estimation error indefinitely. This is a periodic orbit. No attraction from nearby states is assumed.

Q1 and Q2 compare final squared norm after 48 updates. The seeds select the starting phase of this single orbit. Every linear run ended below 20. The clipped and rounded runs tied at 20. With small initial states in Q3 the rounded command was zero. It gave the lower one-step cost in ten cases and the higher cost in six.

For initial coordinates `(x,y)` with a perfect estimate and `0 < y ≤ 1/4`, the clipped cost minus the rounded cost after one update is `4y(7y+9x)/10`. The sign can change even inside the region where rounding always returns zero. `Quantized.dead_zone` gives the exact rounding interval.

Q4 adds a positive shock to the second estimated coordinate. Clipping reduced the first squared norm in every pair. In the [observer table](data/observer.csv) row `t = 0` records that first update. The extra row `t = 1` checks the next measurement. It carries no weight in Q4.

The first measurement misses this shock. The next one sees it. The estimation error evolves by `A-LC`, whose square is zero. Both policies recovered the exact state after two measurements on all seeds. `Quantized.two_measurements` proves recovery for any starting pair in the clipped system. Accurate estimation alone still permits the cycle.

## What was verified

The 34 unchanged companion modules contain 516 theory theorems and 280 certificate verdicts. The six files in `lean/Transfer/` add 44 named theorems. Names above omit the common `Transfer.` prefix. The package uses Lean 4.37.1 and core definitions from `Init`. Only the temporary audit program imports compiler tools.

| File under `lean/Transfer/` | Named theorems | Main check |
|---|---:|---|
| `TransferState.lean` | 6 | Loss, peak state and Gramian |
| `TransferRouting.lean` | 6 | Alternation, dwell and tracking loss |
| `TransferWaterbed.lean` | 8 | Causal response and mixed inputs |
| `TransferUpdates.lean` | 7 | Centred learning rule and gain limits |
| `TransferResidual.lean` | 10 | Coupled updates, contraction and gain bounds |
| `TransferQuantized.lean` | 7 | Rounding, periodicity and estimation error |

The [proof transcript](lean_replay.txt) records a clean build treating warnings as errors. The fresh kernel replay covered all 41 compiled modules including both import roots. The audit compared the built inventory with the imported modules and checked 4,601 constants. It identified 34 additional compiler copies outside the logic.

The separate `#print axioms` pass covered all 840 named theorems. Eighteen reused proofs depend on no axiom. Only `propext`, `Classical.choice` and `Quot.sound` occur in the remaining 822 reports.

The [independent checker](verify_exact_oracle.py) reads the plan and tables without importing the generator. It checks closed forms for hidden states and powers of each routed block, verifies every feedback equation and follows the estimation error separately. A polynomial reduction tests stability by successively eliminating the constant coefficient after checking its magnitude against the leading coefficient.

For each sign test it counts all fair sign assignments. It recalculates Holm values from the number of probabilities at or above each distinct threshold. The [verification record](oracle_replay.txt) covers 12,945 data rows including all 400 pairs and 25 summaries. The [mode record](mode_checks.json) gives matching digests for the tables and program outputs.

N0 covers the established control results, least squares and sign tests. N1 covers their combination in this study and the proofs for the specified learning rules. Neither label implies priority. The proofs cover exact operators. The independent checks test the implementation on the recorded cases. They do not establish numerical robustness under rounding beyond the explicit command quantizer.
