# When should a learning system recompute a state?

A better split cuts the work of undoing a calculation. A system allowed to overwrite old states can often do less work still. This study tests those choices on small residual networks and a synthetic key and value cache under explicit memory limits.

At eight layers and four slots, the best clean split saved four block evaluations over Bennett halving on the round trip. Allowing one-way checkpointing saved another 32. In the cache experiment, periodic checkpoints reproduced the same answers as the divide tree with 61.5% less traffic.

The experiments use generated inputs, scalar arithmetic and counted operations. They do not measure training throughput, physical heat or behaviour on a trained transformer. The timing estimates depend on the stated compute and bandwidth rates.

## What was fixed before the sweeps

The registration covers 16 seeds, 23 comparisons, two-sided tests and conditions for rejecting each transfer. Its SHA-256 digest is `227e3d4d4a77846bab7b2d0f530e8bb535a274128c2a241e9833dc241ae04ef3`. The local digest checks that the protocol is unchanged. It provides no independent timestamp.

Each comparison uses one difference per seed, candidate minus baseline. Lower is better. With wins w, losses l and n = w + l, the exact probability is twice the lower tail through min(w,l) of a fair binomial with n trials, capped at one. The test excludes exact ties from n. All ties give probability one.

Holm correction sorts by probability and then test ID. At rank r, multiply by 24 minus r and take the running maximum, capped at one. The threshold is 0.05 across all three experiments. No tests were dropped. The hypotheses concern paired signs under the specified generator. The 32 queries in a batch do not supply 32 separate trials.

**Seven comparisons favoured the candidate and nine favoured the baseline after correction.** Two tied on every seed. Five were unresolved. The signs below cover all primary tests. Each pair of counts gives wins followed by losses. A zero on both sides means 16 ties.

| ID | Candidate and comparator | Wins / losses | Outcome |
|---|---|---:|---|
| A1 | Divide against Bennett, gradient error at 8 layers and 4 slots | 0 / 0 | Tie |
| A2 | Divide against revolve, same error | 0 / 0 | Tie |
| A3 | Six inverse resets against none at 64 layers and 5 slots | 16 / 0 | Win |
| A4 | Six resets against seven | 9 / 7 | Unresolved |
| K1 | Divide against last window, hard retrieval, ample time | 16 / 0 | Win |
| K2 | Divide against sink window, hard, ample | 16 / 0 | Win |
| K3 | Divide against four bits, hard, ample | 4 / 12 | Unresolved |
| K4 | Divide against periodic, hard, ample | 0 / 16 | Loss |
| K5 | Divide against same anchors with linear replay, hard, ample | 0 / 16 | Loss |
| K6 | Divide against four bits, hard, short | 0 / 16 | Loss |
| K7 | Divide against last window, hard, short | 0 / 16 | Loss |
| K8 | Divide against four bits, soft attention, ample | 16 / 0 | Win |
| K9 | Divide against sink window, soft, short | 0 / 16 | Loss |
| K10 | Divide against four bits, soft, short | 0 / 16 | Loss |
| D1 | Five steps against one, activation | 16 / 0 | Win |
| D2 | Five against eight, activation | 1 / 15 | Loss |
| D3 | Five against 64, activation | 6 / 10 | Unresolved |
| D4 | Five against one, cache | 16 / 0 | Win |
| D5 | Five against eight, cache | 0 / 16 | Loss |
| D6 | Five against 64, cache | 0 / 16 | Loss |
| D7 | Five against one, inverse | 15 / 1 | Win |
| D8 | Five against eight, inverse | 9 / 7 | Unresolved |
| D9 | Five against 64, inverse | 12 / 4 | Unresolved |

The 14 unanimous decisions have adjusted probability 23/32768. The two 15 to 1 decisions have 153/32768. The two 12 to 4 splits have 17619/32768. All remaining adjusted probabilities are one. The full effects and individual observations are in `primary.csv` and `paired.csv`.

In K4 and K5 every seed gave identical raw answers and the same traffic difference. Those two formal rejections follow mechanically from the registered score. Their evidence is a count for this layout. Repeating that count gives no information about other layouts. The activation schedule comparisons below also use direct counts.

## 1. Backpropagation

A slot holds one complete layer state. The immutable input is free. The working output counts against the cap. We exclude weights, derivatives, a fixed set of scalar registers for one layer and the reference calculation. The cap covers logical live states. It does not describe the host interpreter's memory use.

The grid crosses depths 8, 16, 32, 64 and 128 with slot caps 2, 3, 4, 5, 6 and 8. Each cell uses the same registered set of seeds. The ordinary residual chain tests one-way schedules. The coupling chain also tests clean paths and direct inversion.

### One-way checkpoints

[Griewank and Walther's revolve](https://doi.org/10.1145/347837.347846) chooses which layer inputs to retain. It can overwrite an old state. A saved checkpoint holds the layer input alone. Replaying the layer supplies the intermediate values required by its derivative. [Zhang and Constantinescu](https://www.iccs-meeting.org/archive/iccs2021/papers/127420433.pdf) explain this convention.

With s slots, up to s minus one noninitial starts can be saved beside the working output. Counting the immutable input among the starts gives s in the binomial formula. If t is the first integer with C(s+t,s) at least L, then the number of additional forward steps is

```text
p(L,s) = t L - C(s+t,t-1)
p(1,s) = 0
p(L,1) = L(L-1)/2
p(L,s) = min over 0 < k < L of k + p(k,s) + p(L-k,s-1)
```

The implementation executes the minimising splits, with smaller k breaking ties, and checks the closed count. This reproduces the classical cost under the stated storage rule. It does not call the original implementation. Saving the layer's internal values can change the optimum.

The uniform baseline adapts the [square-root checkpoint idea](https://arxiv.org/abs/1604.06174). Its width is the larger of the ceilings of sqrt(L) and L/s. It pins block starts, then uses local revolve as slots become free. Naive replay restarts from the input for every turn. Revolve beat uniform in 25 cells and tied in five. It beat naive in all 30.

### Clean paths and erasures

A pebble means a stored result. Placing it requires the preceding result. Clearing it with that same support re-evaluates the layer and cancels the stored value. Clearing without support costs an erasure. A clean endpoint keeps only the final output. A dirty endpoint may retain earlier results.

| Quantity | Rule for s at least 2 |
|---|---|
| Clean reach without erasure | 2^(s−1) |
| Dirty reach with e erasures | 2^s − 1 + e 2^(s−2) |
| Minimum erasures to finish cleanly | max(0, ceil(L / 2^(s−2)) − 2) |

For L = 64 and s = 5 the two reaches without erasures are 16 and 31. Six erasures permit a clean end at 64 or a dirty reach of 79. The clean endpoint construction runs the longest permitted initial prefix, adds chunks of eight and discards each old boundary. It takes 227 moves. Only its erasure count is certified minimal.

Without erasure, the [path recurrence analysed by Knill](https://arxiv.org/abs/math/9508218) minimises the cost of creating a boundary, completing the suffix and removing the boundary. Write F for the least move count. Infeasible subproblems have infinite cost.

```text
F(1,s) = 1 for s >= 1
F(L,s) = min over 0 < m < L of F(m,s) + F(L-m,s-1) + F(m,s-1)
```

Bennett halves all three subproblems. At depth 2^k this costs 3^k. The reversible uniform policy uses chunks of width 2^ceil(k/2), runs Bennett inside each, then clears the earlier boundaries in reverse. With q chunks of width 2^j it uses q+j slots and (2q−1)3^j moves.

The table gives every feasible clean cell. A blank uniform count means the uniform policy needed more slots. The final column includes the first forward pass. For clean backpropagation double the endpoint count to include the return trip.

| Depth | Slots | Divide | Bennett | Saving | Uniform | Revolve evaluations |
|---:|---:|---:|---:|---:|---:|---:|
| 8 | 4 | 25 | 27 | 2 | 27 | 18 |
| 8 | 5 | 21 | 27 | 6 | 27 | 17 |
| 8 | 6 | 19 | 27 | 8 | 27 | 16 |
| 8 | 8 | 15 | 27 | 12 | 27 | 15 |
| 16 | 5 | 71 | 81 | 10 | | 41 |
| 16 | 6 | 51 | 81 | 30 | 63 | 40 |
| 16 | 8 | 47 | 81 | 34 | 63 | 38 |
| 32 | 6 | 193 | 243 | 50 | | 92 |
| 32 | 8 | 117 | 243 | 126 | 189 | 86 |
| 64 | 8 | 369 | 729 | 360 | | 201 |
| 128 | 8 | 1,431 | 2,187 | 756 | | 457 |

The remaining 19 cells fail the clean reach test. Divide beat Bennett in all 11 feasible cells and uniform in all seven shared cells. The claim that it also beats ordinary revolve failed in every shared cell. Only the clean protocol requires reversing the entire trace.

### Layers, gradients and timing

The ordinary residual layer sends (x,y) to (x + a max(0,y), y + b max(0,x)) in binary64. The [RevNet coupling rule](https://arxiv.org/abs/1707.04585) here uses u = x + ay and v = y + bu, rounding each output to binary16. The inverse takes y = v − bu and then x = u − ay with the same rounding. Other arithmetic uses binary64.

Each layer has two independent weights uniform on [−0.18,0.18]. Initial coordinates are uniform on [−1,1]. Each depth uses a prefix of the same seed's chain. The terminal loss is the first coordinate minus 0.75 times the second. Gradients cover the input and every weight. The error is Euclidean distance divided by the stored gradient's Euclidean norm.

We differentiate rounding as the identity and take the derivative of the positive part at zero to be zero. The reference stores the same rounded forward states. Clean replay runs the path backwards and takes the next derivative as soon as its layer is cleared with support. All 3,344 feasible clean and one-way cases reproduced the reference exactly under these conventions.

Each placement, supported removal or inverse uses four arithmetic operations. A layer derivative uses six, counting a multiply and an add separately. Comparisons, masking and casts are excluded. A placement or inverse transfers two state widths, a supported removal three, a destructive clear one. Layer registers feed the derivative directly. Only activation traffic is priced.

One step is a placement, removal, inverse or derivative. Modelled elapsed ticks are the larger of operations divided by compute rate and bytes divided by bandwidth. The two rate pairs are (1,64) and (64,1). The table uses the coupling chain at eight layers with four slots. The last two columns are elapsed ticks.

| Policy | Peak slots | Steps | Forward FLOPs | Extra forward FLOPs | Clear FLOPs | Inverse FLOPs | Derivative FLOPs | Compute limited | Bandwidth limited |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Naive | 1 | 44 | 32 | 112 | 0 | 0 | 48 | 192 | 288 |
| Uniform one-way | 4 | 27 | 32 | 44 | 0 | 0 | 48 | 124 | 152 |
| Revolve | 4 | 26 | 32 | 40 | 0 | 0 | 48 | 120 | 144 |
| Divide | 4 | 58 | 32 | 68 | 100 | 0 | 48 | 248 | 500 |
| Bennett or uniform clean | 4 | 62 | 32 | 76 | 108 | 0 | 48 | 264 | 540 |
| Direct inverse | 1 | 24 | 32 | 0 | 0 | 32 | 48 | 112 | 128 |

### Does inverse drift require the path erasure count?

Direct inversion overwrites the working pair and needs one live state. It can accumulate numerical error. In the reset controls, r interior boundaries split the chain at floor(jL/(r+1)). Each needed boundary is regenerated from the input. The hybrid control uses the minimum-erasure endpoint followed by ordinary inversion without intermediate refreshes.

A bound of d layers per segment permits at most (r+1)d layers with r interior resets. The path game instead allows (e+2)d for d = 2^(s−2). Even a deterministic span limit needs a convention about the first and last spans. A measured gradient tolerance supplies neither convention.

We scanned every balanced reset count from zero to L−1 at tolerance 0.001. Of 80 depth and seed pairs, 66 needed zero resets, 11 needed one, two needed two and one needed three. The scan checks balanced placements only. It does not optimise arbitrary boundary locations.

Across six budgets per pair, the path count agreed 162 times, overshot 304 times and fell short 14 times. At seed 101 and depth 128, error fell from 0.00102103 to 0.00067385 after one reset. The structural count was zero at eight slots and 126 at two. This falsifies the numerical identity in both directions.

At depth 64 and five slots, six resets lowered median error from 0.00033193 to 0.00018653 and raised arithmetic work from 896 to 1,652 operations. Seven resets gave 0.00021735 and 1,792 operations. The 9 to 7 split offers no reliable preference between six and seven. Ordinary revolve gave zero replay error in 1,328 operations.

## 2. Replaying keys and values

Each 512-token context generates 16 binary32 coordinates per token. The first 12 are a key and the last four are a value. Starting at zero, the next state is one quarter of its predecessor plus independent standard normal input, rounded to binary32. The input stream is available for rereading and each reread costs 64 bytes.

There is one query per group across 32 groups. Group i contains the 16 positions spaced 32 apart starting at i. A query adds Gaussian noise of standard deviation 0.15 to a chosen key. Hard retrieval samples from the first 12 members. Soft attention samples from the last three. Age and scoring rule therefore change together. The comparison cannot isolate the effect of age.

Hard error is the fraction of winners differing from full precision, with lower indices winning ties. Soft error is mean squared difference per value coordinate after exponential weighting of dot products divided by sqrt(12). A missing prediction gives a miss or a zero vector. The reference itself picked the intended hard target on 497 of 512 queries.

### Equal storage and service ceilings

Every policy has 6,144 cache bytes. Scratch for replay counts against that limit. A read-only input stream, fixed scoring registers, one streaming prefill register and schedule indices are outside it. The oracle has separate access to reference rows. No policy can use the oracle to supply a missing row.

The static least-recently-used window holds the last 96 rows after a sequential fill. The [attention sink strategy](https://arxiv.org/abs/2309.17453) here keeps the first 16 and last 80. Four-bit storage packs each row into eight bytes plus two binary16 scales, one each for keys and values. Symmetric codes use the range −7 to 7. All 512 rows fit.

Periodic replay keeps 95 starts at floor(512i/96), i from 1 to 95, and one scratch state. The tree splits the longest interval, earliest first, using the smallest optimal cut at ceil(log2(length)) + 2 slots. This rule selects anchors. The cut is optimal for its local path problem. There is no proof that the anchor set minimises query cost.

Divide keeps 90 anchors and uses up to six scratch states for clean replay from the nearest earlier anchor. Linear replay uses the same anchors and one working state. The dirty variant keeps 93 anchors and three scratch states. For each miss it meets the erasure minimum to leave one endpoint. All 221 such erasures per batch are internal to those replays. Eviction itself has no such minimum.

Prefill pays 32 operations and 64 input bytes per position plus all retained writes. Packing adds 96 scalar operations per row and decoding adds 16. A replay evaluation charges 32 operations and a read each for the input and nonconstant predecessor, plus a write. Clearing also reads the old cell. Each destructive clear writes one cell. Scoring reads the resulting row.

The dot product costs 24 scalar operations. Hard selection adds one comparison after the first candidate. Soft attention adds 12 operations per candidate and four divisions per nonempty group. A fixed shift of 12 before scaling cancels in the normalised weights. Conversion, bit packing, address calculations and schedule planning are excluded.

The final scorer decodes one candidate at a time. It replaced a buffered check during implementation. A separate calculation using the largest score as the shift agrees within numerical tolerance. Relative to the buffered check, one primary median changed by about 10^−18. No signs or decisions changed.

| Policy | Peak bytes | Replay evaluations | Traffic bytes | Hard work | Soft work | Mean hard error | Mean soft error |
|---|---:|---:|---:|---:|---:|---:|---:|
| Last window | 6,144 | 0 | 45,056 | 18,752 | 19,968 | 0.99805 | 0.17473 |
| Sink window | 6,144 | 0 | 45,056 | 18,752 | 19,968 | 0.95117 | 0.28509 |
| Four bits | 6,144 | 0 | 45,056 | 86,496 | 92,288 | 0.00781 | 0.00174 |
| Periodic | 6,144 | 1,126 | 287,552 | 65,184 | 70,976 | 0 | 0 |
| Same tree, linear replay | 5,824 | 1,639 | 385,536 | 81,600 | 87,392 | 0 | 0 |
| Divide | 6,144 | 3,078 | 746,432 | 127,648 | 133,440 | 0 | 0 |
| Dirty | 6,144 | 2,830 | 697,984 | 119,712 | 125,504 | 0 | 0 |

All 224 batches fit the primary limits of 2,000,000 operations and 4,000,000 traffic bytes. The limits are shared ceilings. Actual work differs. Under 90,000 operations and 150,000 bytes, only the windows fit both tasks. Four bits also fits hard retrieval. No exact policy fits that tighter budget.

Of the 3,078 divide evaluations, 1,328 clear supported states. With the same anchors, removing this clean endpoint requirement cuts traffic to 385,536 bytes. Periodic replay costs still less. These comparisons reject a unique efficiency advantage for the tree.

### When the time charge changes the answer

With serial transfers carrying equal charge Q through resistance R, the least loss for M transfers in time T is R Q² M²/T. Equal durations attain it. We set R and Q to one and normalise traffic to M = total bytes / (64 × 512). The primary score adds M²/T to task error. Treating traffic as charge and choosing equal weights are assumptions.

Here T takes the values 16 and 10,000,000. It prices time separately from the work and byte ceilings. There is no calibrated conversion to seconds or joules. Parallel transfers, leakage or a different weight on answer quality could reverse a ranking.

For divide against a cheaper policy with positive error E, the exact policy wins when T exceeds the difference of squared traffic counts divided by E. For four-bit storage, the numerator is 517.006. With one wrong winner in 32 queries the crossover is about 16,544. If both methods give the same answer, the cheaper method wins for every finite T.

Four-bit storage changed four hard winners in 512 queries, one in each of four batches. Divide won only those four pairs at the longer duration. The hard retrieval reversal criterion failed. Against either eviction window, recovering old keys paid for the extra work at the longer duration.

On soft attention, the median crossover against four bits was about 293,405 time units. Divide won all pairs at the longer duration and lost all at the shorter duration. That meets the registered reversal criterion. The effect comes from pricing a small but nonzero error against more traffic. Periodic replay already produced zero error for less work.

## 3. Choosing a refresh interval

For positive A, B and t, the continuous law has the exact identities

```text
D(t) = A/t + B t
D(t)^2 - 4 A B = (A/t - B t)^2
t (D(t) - 2 B u) = B (t-u)^2   when A = B u^2
```

The unique positive optimum is u = sqrt(A/B), with cost 2Bu per step and at least 2BuL over L steps. A positive integer k within half a step of u loses at most B/(4k) per step. An exact integer minimiser satisfies Bk(k−1) ≤ A ≤ Bk(k+1). Adjacent integers can tie.

### What the empirical objective charges

Each 64-step run starts a segment by reading one exact boundary from a separate bank. It pays for ceil(64/t) reads including the first. Inside a segment the state remains approximate. The measured error is mean squared state deviation over every coordinate and step. A separate chain with seed offset 100,000 supplies B from one-step error. All calibrations exceeded the numerical floor of 10^−20.

The study sets A = 25B before evaluation. This makes the predicted interval five by design. It tests the shape of the error law. It does not estimate a universal price for a read. In units of B the measured objective is

```text
J(t) = measured mean squared error / B + 25 ceil(64/t) / 64
```

A bank read stands in for refresh work here. Section 1 separately counts recomputation from the input. A real deployment may need an increasing amount of work to recover a distant boundary. The primary interval scores assume the bank service is available.

Activation updates use the residual layer with signed eight-bit spacing 1/64. The cache recurrence uses signed four-bit spacing 1/3. Each update rounds to the nearest code and clips to its representable range. Inverse runs start at the rounded endpoint of the coupling chain and compare with its stored binary16 states.

The spike control adds four to the first activation coordinate at step 33 on both evaluation and calibration chains. The ideal control sets error to Bt exactly. It checks the interval search and partial last segment. Neither control enters the primary family.

| Workload | Median J(1) | J(5) | J(8) | J(64) | Five minimised J | Median excess at five |
|---|---:|---:|---:|---:|---:|---:|
| Activation | 26.117 | 6.924 | 4.838 | 3.734 | 0/16 | 4.427 |
| Cache | 25.994 | 6.128 | 4.182 | 1.451 | 0/16 | 4.676 |
| Inverse | 25.501 | 6.968 | 7.148 | 27.766 | 2/16 | 3.340 |
| Spike | 25.795 | 5.907 | 3.981 | 1.235 | 0/16 | 4.648 |
| Ideal linear error | 26.000 | 10.078 | 11.125 | 64.391 | 16/16 | 0 |

All four score columns are medians. Excess is computed against each seed's best integer before taking the median. Five beat one in each primary workload. It lost to eight on activations and cache states, and to 64 on cache states. Neither longer comparison resolved on the inverse chain. No workload passed the requirement to beat all three heuristics.

At interval five the median absolute relative deviations from Bt were 63.1% for activations, 79.0% for cache states and 87.9% for inverses. Each already exceeded the 25% rejection threshold. The inverse deviation at one step was 80.7%, so calibration differences between chains also matter. These discrepancies cannot all be assigned to curvature.

The cache retains only a quarter of the previous state per update. Its median error in units of B moved from 0.994 at one step to 1.060 at 64. All 16 cache runs preferred 64. With the clipping spike, all 16 also preferred 64. Rounding errors can cancel or saturate. Neither effect has to grow in proportion to segment length.

### Finite storage

A fresh bank of K bits spending m positive bits per cycle lasts floor(K/m) cycles without reuse. At 1,000 bits and six bits per cycle it lasts 166 cycles. A 128-bit activation allows seven loads, a 512-bit cache state one and a 32-bit inverse state 31.

Five steps require 13 loads. The example bank would run out for activations and cache states. The `bank_overflow` column records that fact separately from the registered score. The no-reuse bound assumes each cycle needs fresh space. Overwriting a buffer, compressing the record or regenerating a boundary changes that premise.

## 4. Proofs, checks and scope

N0 covers [Bennett pebbling](https://doi.org/10.1137/0218053), the classical path recursion, Griewank and Walther's revolve, RevNet and the arithmetic-geometric mean bound. N1 is the paired transfer suite with its Init-only proofs. No N2 claim is made.

The archive includes selected original lemmas in `lean/PathCore.lean`. The registration records the digest of the complete source before extraction. The new file `lean/Transfer.lean` uses those lemmas directly. No external proof package is required.

| Claims | Main proof names |
|---|---|
| Path reach, erasure minimum and least moves | `reversible_iff`, `erasure_reach`, `reach_sharp`, `erasures_exact`, `least_moves` |
| Pascal capacity and exact one-way cost in the split model | `binomial_bound`, `binomial_sharp`, `plan_floor`, `plan_attains`, `revolve_exact` |
| One-way controls and the eight-layer witness | `serial_plan`, `revolve_uniform`, `revolve_eight` |
| Clean optimality and uniform chunk cost | `round_trip`, `divide_strict_bennett`, `chunk_cost`, `divide_uniform`, `exact_eight` |
| Drift assumptions and exact path resets | `bounded_drift`, `interior_envelope`, `endpoint_resets`, `dirty_limit` |
| Coupling arithmetic and the gradient rule | `coupling_inverse`, `coupling_adjoint` |
| Time and exposure | `pareto_wall`, `traffic_bound`, `analytic_optimum`, `rounding_bound`, `discrete_optimum`, `total_interval_floor`, `fault_tolerant_wall` |
| Fresh memory | `bank_exhausted`, `bank_lifetime_met`, `buffer_exact` |

Both modules passed fresh kernel replay. The 124 source theorems and 38 transfer theorems use at most `propext`, `Classical.choice` and `Quot.sound`. The proof of coupling inversion assumes exact arithmetic. The cost proofs establish statements about admissible plans. They do not verify the experiment program, the floating arithmetic or the empirical price of an error.

Independent checks include exhaustive small path searches, a second cost table, 1,024 binomial comparisons, 832 forward derivative checks, 8,192 packed row checks, 96 attention comparisons and enumeration of the sign assignments for each test. All nine tables and the check output agreed byte for byte in the three recorded interpreter modes.
