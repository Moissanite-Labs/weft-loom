# Decision certificates for loops and quantised layers

A certificate names a winner and proves it stays ahead of every rival. This specification gives the assumptions that an inference engineer must check before using each rule. The implementations use integers or rational numbers for all certificate decisions.

## ClockGate

### The stopping rule

Let $m_j(t)$ be the score of the current winner minus the score of rival $j$ at step $t$. Fix the identity of the winner when looking ahead. A nonnegative rate $d_j$ must bound the loss of margin and contract with a known $0\le q<1$.

$$
m_j(t)-m_j(t+1)\le d_j(t+1),\qquad d_j(t+1)\le q\,d_j(t).
$$

Stop only if $(1-q)m_j(t)>q\,d_j(t)$ for every rival. The largest future loss is at most $q\,d_j(t)/(1-q)$. The same strict inequality holds at the next step, so induction also proves the claim without an infinite sum. Equality leaves room for a tie. The first class in index order wins a tie at full depth.

The rule has no fitted threshold. The update supplies $q$. Two consecutive observations cannot establish a bound on all future steps. A caller of `clockgate.certificate` must establish that bound separately. The return value records the winner, each margin, its squared tail bound and the stopping decision.

### Two rates for stationary attention

`iterate(initial, anchor, attention, q, depth, clock, output)` accepts matrices with one row per token. It divides each row by its sum, so multiplying a row by any positive constant has no effect. This removes the arbitrary scale. The resulting probabilities are the observable state on which the clock runs.

Let $P$ and $B$ be the positive state and anchor distributions. The fixed attention matrix $A$ is nonnegative and each row sums to one. The update $P'=(1-q)B+qAP$ gives $\Delta'=qA\Delta$ for consecutive increments. Each new row is a scaled average. This proves contraction for both of the following quantities.

* L1 uses $d=\max_i\sum_k|\Delta_{ik}|$. A change in any pair of scores is bounded by this sum.
* For winner $w$ and rival $j$, the contrast rate is $d_j=\max_i|\Delta_{iw}-\Delta_{ij}|$. Fisher–Rao geometry supplies an upper bound on this rate at the current step.

For one row $p$ define its squared Fisher speed $F$ and the variance $V$ of the class contrast.

$$
F=\sum_k \Delta_k^2/p_k,\qquad V=p_w+p_j-(p_w-p_j)^2.
$$

The contrast takes values $1,-1,0$ on the winner, rival and other classes. Subtract its mean. The pairing with $\Delta$ stays the same because the increments sum to zero. Weighted Cauchy–Schwarz then bounds the squared pairing by $FV$. The Fisher rule checks $q^2\max_i F_i V_i < (1-q)^2 m_j^2$ for every rival with positive margin.

The contracting quantity here is the contrast. Fisher speed itself can rise near a rare class. Both clocks require the same attention and anchor at every future step. Recomputing attention from the evolving state needs a new contraction argument.

### Shared blocks and measurement

`iterate_shared(initial, weights, bias, readout, depth)` repeats $x'=\max(0,Wx+b)$. Clipping at zero cannot increase L1 distance. The largest absolute column sum of $W$ therefore bounds $q$. Multiply the L1 tail by the largest absolute entry in the difference of the two readout rows. A common score shift cancels. When $q\ge1$, the routine uses full depth.

The timed workload uses two tokens, three classes, $q=3/4$, 22 steps and initial row mass $2^{14}$. Each attention row is $(k,3-k)/3$ with $k$ equal to one or two. The integer kernel multiplies the denominator by four at each step. Its maximum is $2^{58}$. The specialised C++ Fisher comparison first rounds bounds outwards, then uses six 64-bit words if necessary.

Seeds 0 through 9 each supply 1,200 ordinary sequences and 128 each of near ties, rare extreme gaps and delayed changes. One in 32 extreme-gap trials receives an unusually large gap. Across that family the fourth central moment divided by squared variance is 31.58 for the absolute anchor gap.

Entropy below 0.49 nats triggers one baseline. The other stops when every output log probability changes by at most $\log(101/100)$. The first uses floating point. The second compares integer ratios. Entropy missed all 1,280 delayed changes. The log rule missed all 1,280 near ties, 616 heavy-tail cases and one ordinary example.

`results/clock.csv` records three Python and seven C++ elapsed times per method, seed and family. Times include input checks and gate arithmetic. Generation, file transfers and reference trajectories are outside the timed region. Speedup divides the sum of full-depth medians by the corresponding sum for a method. Each implementation checks the same sequences.

`results/clock.json` gives totals and separate boundary cases. In one boundary case the winner at step 22 changes by step 30. Neither gate issued an early certificate. The proof applies to an accepted exit. A return at the requested limit can remain undecided.

## EquiQuant

### What the optimiser fits

`equiquant.quantize(weights, bits, calibration=None)` accepts a rectangular matrix with output rows. Its result contains the bit width, integer codes, a signed table of $2^b$ entries and a common scale. `decode()` reconstructs the matrix. The C++ header exposes the same operations in `equiquant` with canonical rational entries.

For magnitude $x_i=|w_i|$ in column $k$, let $a_i=1+\sum_t X_{tk}^2$ for calibration inputs $X$. Without calibration $a_i=1$. Keep the sign and approximate the magnitude by $y_i=s\ell_{c_i}$. The objective is a sum of Kullback–Leibler divergences between Poisson distributions with these two rates.

$$
L=\sum_i a_i\,[x_i\log(x_i/y_i)+y_i-x_i].
$$

This objective measures distortion of weight magnitudes. Classification accuracy has its own test. Positive and negative entries share magnitudes. If zero occurs it gets an exact zero code in each half of the table. Unused entries are zero. A zero matrix uses scale one.

### Flow and assignments

At fixed assignments let $A=\sum_i a_i\ell_{c_i}$ and $B=\sum_i a_i x_i$ over positive rates. Then $\partial_s L=A-B/s$ and the Fisher metric is $A/s$. Dividing the negative derivative by the metric gives $\dot s=B/A-s$. Its solution is $s(t)=B/A+(s(0)-B/A)e^{-t}$.

An exact unit step in that direction reaches the fixed point $B/A$. At a fixed scale the corresponding step for a reconstructed level gives the weighted mean of its assigned magnitudes. Between assignments the loss decreases along either flow. These updates fit a stationary table. Different initial partitions can yield different tables.

The optimiser starts with equally spaced positive magnitudes up to the largest weight. It takes a scale step, reassigns entries, updates active means and repeats until the means stop changing. Empty bins receive distinct observed magnitudes ranked by $a(x)(x-y)^2/x$, where $y$ is the closest active mean and $a(x)$ is the combined weight of observations of $x$.

Each changed assignment strictly improves the objective. Filling an empty bin can only lower the best attainable loss, since the old active means remain available. With a fixed finite input there are finitely many partitions and corresponding fitted means. The final scale is the largest fitted magnitude and the table stores the ratios to that scale.

For adjacent positive levels $l<h$, choose $h$ iff $\log(h/l)>(h-l)/x$. Split the ratio into a power of two and a factor $r$ in $[1,2)$. For each logarithm use $z=(r-1)/(r+1)$, allowing $r=2$ for the power term. After terms of degree below $k$ in $2\sum_{j\ge0}z^{2j+1}/(2j+1)$, the tail is at most $2z^k/(k(1-z^2))$ for odd $k$.

The intervals shrink until they separate the two sides. A nonzero logarithm of a positive rational cannot be a nonzero rational. Exact matches and endpoints bypass the comparison. Tests include adjacent rational inputs separated by $10^{-50}$.

## Anti-Flip

### A sufficient spectral test

`anti_flip(weights, candidate, inputs, metric, perturbation, rho)` checks all supplied inputs. The metric $H$ is symmetric positive definite and $D$ is a symmetric change in the Hessian, the matrix of second derivatives. Choose $0\le\rho<1$. Exact symmetric elimination checks that both $\rho H+D$ and $\rho H-D$ are positive semidefinite.

These tests bound every generalised eigenvalue of $Dv=\lambda Hv$ in $[-\rho,\rho]$. Equivalently, the perturbed energy of any direction lies between $1-\rho$ and $1+\rho$ times its original energy. A zero pivot is admissible in a semidefinite check only if its remaining row vanishes.

For reference margin $m>0$, let $e$ be the difference of the winner and rival weight errors. Cauchy–Schwarz in the metric $H$ gives the bound below. Accept only when the final strict inequality holds for every pair.

$$
(e^\top x)^2 \le (x^\top H^{-1}x)(e^\top H e)
\le \frac{(x^\top H^{-1}x)(e^\top(H+D)e)}{1-\rho} < m^2 .
$$

A failure records the metric, the sign of the failed spectral test or a sample, pair and two sides of the margin comparison. Failure means the test cannot certify that fit. `guarded_ladder` tries budgets in increasing order and keeps the last certified payload. An empty result at a budget means the layer needs a fallback. Every accepted payload has the original predictions on the stated inputs.

### Counterexamples

The scale trap uses rows $\pm(200,139)$ and inputs $\pm(i,-1000)$ for $698\le i\le713$. The reference margin is positive for each positive input. Both nearest rounding and uniform rounding with the best squared error reverse every label at four and two bits. The calibration search partitions positive scales at all code changes and minimises the quadratic on each interval.

A second trap uses rows $(-15,9,1)$ and $(6,-11,1)$ and inputs $\pm(i,1700,0)$ for $1400\le i\le1490$. The three-bit learned table reverses all labels. Anti-Flip declines it and reuses a two-bit fit. The reported budget counts code bits per weight. Exact tables, scales and biases take additional space.

Even a detector given the first three cumulants of the score error can miss a reversal. Round rows $(5,2)$ and $(2,2)$ separately. Five bits preserve both. Two bits replace the first row by $(5,0)$. On inputs $(1,x)$ the lead changes from $3$ to $3-2x$.

Let $x$ be equally likely to be $-1$ or $1$. Alternatively give $-2$ and $2$ probability $1/8$ each and zero probability $6/8$. In both cases the error $-2x$ has mean zero, variance four and third central moment zero. The first distribution never flips. The second flips with probability $1/8$. A decision based solely on those statistics cannot always be correct. It may still abstain.

## TensorInterp-IR

### Input and operations

`tensor_ir.load` reads a JSON object with `nodes` in evaluation order, `outputs` in reference-first order, `min_margin` and `max_lipschitz`. Use whole numbers or rational strings such as `"3/8"`. A node has an `op` and a unique ASCII identifier `id`. Every node after the input takes one earlier `src`. A clock is terminal. The first output chooses the reference winner at the centre of the region.

| Operation | Other fields | Meaning |
|---|---|---|
| `input` | `center, radius` | Independent closed intervals for each coordinate |
| `affine` | `weight, bias` | Matrix times vector plus bias |
| `lut` | `bits, group, lut, codes, scales, tolerance, bias` | A table lookup and a gain per output row and input group |
| `error` | `radius` | A fresh bounded additive error per coordinate |
| `loxo` | `lag, decay, cos, sin` | Signed relative transport of adjacent coordinate pairs |
| `loop` | `steps, weight` | Repeat an affine update with fixed input |
| `clock` | none | Check the winner through every future step |

The table has $2^b$ levels for $2\le b\le5$. Codes have one entry per weight. The gain and tolerance arrays each have one entry per row and group. Tolerance is an absolute radius. The lower gain must be nonnegative. The verifier treats the gains as independently variable over their entire intervals.

### Propagation

A zonotope represents a vector as $c+\sum_i g_i u_i$, with $|u_i|\le1$. Reusing a symbol preserves its effect across all outputs. For example, the scores $x+1/2$ and $x$ have a fixed gap even when their individual intervals overlap. A separate interval calculation keeps only the coordinate bounds.

For an affine map, transform the centre and each generator by the weight matrix and add the bias only to the centre. A coordinate's radius is the sum of the absolute generator coefficients there. The interval calculation uses the sign of each weight to choose endpoints. The largest absolute row sum bounds the Lipschitz constant, the maximum amplification of an input change in the infinity norm.

For a table group, let $v$ be the unscaled dot product and let its gain be $s+\delta$ with $|\delta|\le r$. The nominal part $sv$ retains its symbols. Enclose $\delta v$ with a new error of radius $r\max|v|$. Sum these radii within a row. Interval propagation tests all four endpoint products. The Lipschitz bound uses the maximum possible gain for each group.

Lipschitz constants compose by multiplication. They compare two inputs under the same gains and additive errors. A bounded error can be discontinuous if it is chosen anew for every input. The enclosure still holds in that case, but the Lipschitz claim requires fixed errors.

Loxo-Rel applies $d^t R^t$ to each planar pair, where $0<d\le1$, $t$ is a signed integer and the rotation has rational cosine and sine with $c^2+s^2=1$. Negative time inverts the rotation and gain. Signed transport can amplify its input. The rule uses the actual row norm of the composed transform.

The shared loop starts at $z_0=0$ and repeats $z_{n+1}=Wz_n+x$ with the same injection $x$. Require $q=\|W\|_\infty<1$. A failing row comes with a sign vector attaining its absolute sum. At step $n$, the future radius is $q\|z_n-z_{n-1}\|_\infty/(1-q)$, using the upper bound from the correlated difference. The equilibrium Lipschitz bound is that of $x$ divided by $1-q$.

For a clock, subtract twice the future radius from each pair's lower margin. Every output must exceed the requested margin and stay within the Lipschitz cap. A common winner then persists for every declared variant, input and gain. The result covers changes among those variants. Reassigning codes outside the graph needs a new check.

### Replay and tampering

`certify(program)` returns a copy of the program and recomputed bounds. `verify(trusted_program, certificate)` first requires exact agreement with the trusted program. It recomputes all bounds and compares them with the supplied proof. A new program and a matching new proof cannot establish what the old network did unless the verifier retains an independent reference.

The supplied graph shares 64 input coordinates across a dense branch and four bit widths. It uses lag $-1$, decay $4/5$, rotation $(3/5,4/5)$, input and additive error radii $1/8$, relative gain radius $1/32$ and four iterations with $q=3/8$. Even after reserving the tail, the smallest certified margin is $1275397031/2621440$. All five winners are class zero.

`ir_bench.py` changes each scalar in the program and each field of the output guards, one at a time. For a changed weight, the corresponding basis vector isolates it. A table lookup or gain probe isolates a changed decoder term. A stale margin has two different exact values. These local witnesses apply even to parameters unused by any reachable input.

A fresh analysis can also reject an unsafe claim. Increasing the third row's three-bit gain from $425/64$ to $18$ makes class two win on the saved input. An abstract lower bound alone can be conservative. The example includes concrete scores to demonstrate the flip. Independent point evaluation also checks 5,920 coordinate enclosures over 32 trials and the tail after 20 more steps.

## Layer interfaces and data

### Packed matrices

`forge.to_ir` preserves the fitted table and scale. `forge.project` fits a dense matrix to a fixed SphereMap scalar table with 64 weights per group. The projection starts from the peak magnitude divided by the largest table entry. It alternates nearest codes with three least-squares gain updates, rounding each gain to the nearest representable value. Recheck the projected weights before using them.

`sm4_encode` and `sm4_decode` exchange the fixed-rate scalar SM4A subset at three and four bits. The 24-byte little-endian header carries the magic, width, mixing flag, group size, row and column counts, seed and checksum. The checksum covers the first 20 bytes and body. Two-byte gains precede packed codes. Index zero occupies the low bits of the first byte.

Gains have five exponent bits and nine fraction bits. Exponent 31, mixed widths, rotations and polar tables are rejected. The scalar levels are the exact dyadic values of the reference entries. The check concerns rational products before any further rounding by a deployment kernel. It excludes the effects of arithmetic overflow or a different accumulator.

The Python adapter exposes the SiliQuant signatures `logit_margin_uncertainty_box(x, delta_i, delta_j)` and `margin_sign_safe(margin, x, delta_i, delta_j)`. For independent absolute row errors the sharp radius is $\sum_k |x_k|(\delta_{ik}+\delta_{jk})$. Supply exact entries. The C++ adapter reads the scalar payload into a rational row matrix and packs or unpacks groups at widths two through five.

### Experiment design

`results/quant.csv` records the scale tests and deterministic layers. The attention task retrieves the value at the largest key score. A router selects one of two linear experts. At three through five bits the certified classifier, attention and routed composition retained all 256, 256 and 288 respective labels. At two bits only attention passed for these three tasks.

The digit split shuffles row indices with seed 1701 and selects the first 120 of each class for training. For each class, sum its 64 pixel coordinates and subtract a common integer origin $o$, the floor of the mean of those sums. Call the resulting row $w$. At image $p$, evaluate $w^\top x-\|w\|^2$ with $x=2(120p-o)$. This chooses the nearest class centroid.

All fits use the training rows. The bias stays fixed. The spectral test uses diagonal entries $1+\sum_t x_{tk}^2$ and removes the contribution of the first calibration row to form the perturbed metric. The largest relative change is $5943844/2419240321$. Each held-out input gets a separate decision. A positive test certifies agreement with the dense classifier.

The region test lets each centred coordinate vary by 30. For a comparison of rows $a,b$ it subtracts $30\|a-b\|_1$ from the nominal lead. For each quantised row $a$ it also subtracts $(|a^\top x|+30\|a\|_1)/32$ to cover gain drift. It checks the reference and candidate. The smallest joint success, row 1459, is replayed through the general interpreter.

`results/digits.csv` separates prediction, spectral acceptance and the lower bound on the box margin. Positive margins certify the region. The common set in `results/digits.json` intersects the four learned fits and the two scalar projections. It excludes the nearest-rounding controls. The two packed matrices occupy 364 and 284 bytes respectively at four and three bits, including headers.

## Proof boundary

`DecisionBounds` imports only `Init`. A rational is represented by $(p-n)/d$ with natural numbers and $d>0$. Cross multiplication compares values without requiring a canonical denominator. `results/proofs.json` lists every theorem checked for axiom dependencies and the digest of the source.

| Theorems | What follows from the assumptions |
|---|---|
| `clock_budget`, `clock_zero_flip`, `clock_fisher` | Contracting rates and strict margins preserve the winner at every later step. The squared Fisher test uses the two-vector Gram inequality. |
| `no_cycle` | An autonomous update that strictly decreases energy at every nonfixed state has only constant periodic orbits. A gradient step must satisfy that descent premise. |
| `IR.zonotope_sound`, `IR.collected_hull` | Shared errors witness joint membership after affine and bounded-error operations. Collecting coefficients preserves enclosure. |
| `IR.uncertain_gain` | A bounded gain error times a bounded dot product fits the stated fresh error interval. |
| `AntiFlip.gram_det`, `AntiFlip.anti_flip_from_gram`, `AntiFlip.ladder` | Relative quadratic-form bounds and strict energy tests preserve the winning margin at each accepted width. |
| `AntiFlip.local_collision`, `AntiFlip.no_local_detector` | Equal counts and the first three moment sums can give different flip counts. |

The proofs establish these implications. The parser, machine arithmetic, derivations of matrix and probability bounds, numerical timings and benchmark data are outside the proof kernel. Tests compare 156 quantisation and guard cases across languages, compare every timed exit and decode the two digit matrices in both implementations.
