# Why does the one-bit rule work?

The experimental result concerns a signed majority task with one hidden layer. The proofs concern the actual binary update at the selected rate, on one repeated example and on a particular pair. They answer different questions.

## Test 1. Empirical surprise

The winning search score went to a product of the two nudged states. With the notation in [Methods](METHODS.md), rank one computes

    H = Q(u + s sign(V) (t-o))
    ΔW = η s H xᵀ
    ΔV = η s t Hᵀ.

Only the non-bias entries of V participate in the return. This positive-phase correlation can move even on a correct binary prediction. On parity, suppressing the nudge dropped rank one from 79.38% to 49.10%. The original 24-seed test favored this rule over centered CHL on parity and direct four-bit training. Standard SGD and Adam both did better on those conditions. Commutation made the second code an exact duplicate.

Trial 1980 used neither nudged state in its final expression. It found a clipped product of the forcing port and the **free** presynaptic signal. It ranked third overall and performed well on the original one-bit slice. That observation selected the follow-up question. The evidence for the follow-up comes solely from 64 new seeds.

| Q1 comparison | Rank three minus reference, percentage points | Paired wins out of non-ties |
|---|---:|---:|
| Gated SGD | +4.64 | 47/64 |
| Adam | +2.76 | 42/63 |
| CHL | +3.42 | 46/64 |
| FA | +2.87 | 41/63 |
| Centered CHL | +0.16 | 32/63 |
| Ungated SGD | -0.72 | 34/62 |

The first four pass the six-comparison test. On this same panel the candidate beat the zero-return control on all 64 seeds. The advantage over its own gated ablation was only 1.06 points, with 36 wins, two ties and 26 losses. These controls distinguish a need for useful feedback in this experiment from a claim that a specific gate explains the full gain.

## Test 2. Hidden basis and prior assumptions

**Does successful hidden credit require a transported derivative?** In rank three, each unit uses a fixed random sign bⱼ=-Bⱼ independent of its outgoing weight. The only target-bearing message returned to the unit is s bⱼ(t-o). With the common scaling and clipping, the program is

    ΔWⱼᵢ = η s C(s bⱼ (t-o) xᵢ)
    ΔVⱼ  = η s C((t-o) hⱼ).

The bias edges use the same formulas with presynaptic value 1. Under one-bit activation a correct answer gives zero. On a mistake t-o=2t. At s=1/4 and η=1/2 the hidden product has magnitude 1/2 before clipping, while the output product has magnitude 2. Therefore

    ΔWⱼᵢ = bⱼ t xᵢ / 16
    ΔVⱼ  = t hⱼ / 8.

The code is close to feedback alignment with a changed gate and relative layer gain. The sign of the random wire assigns each unit a desired binary polarity on this example. Repeated mistakes drive the incoming row toward that code. The readout can learn to undo the arbitrary sign. Neither a backward pass through W nor the derivative of the hard threshold appears here.

**Does this remove global supervision or synchrony?** The scalar output residual is supplied by the experiment. With one output it carries the entire mistake signal. The program receives it through a local wire, and all proposals use a common snapshot. The grammar already offers a return path, clipping, state and a target clamp. Rank three ignores the delayed ports. Its result cannot establish that equilibrium settling, general asynchronous operation or purely unsupervised credit assignment was discovered.

**Could an ordinary surrogate account for the effect?** The usual clipped estimator sets hidden credit to zero where |u| ≥ 1. Passing the derivative everywhere gave 92.16% with synchronous descent, slightly above rank three's 91.44%. Tying rank three's return to the live weight gave 91.98%. At one bit the latter and ungated descent have the same incoming direction but differ in relative layer gains. Rate calibration also changes magnitudes. No comparison here isolates a unique causal account of the aggregate accuracy difference.

## Test 3. Boundary counterexamples

### A two-input obstruction for a hard saturation gate

Take two inputs with labels +1 and -1. All ten coordinates including the bias are +1 except that the negative example flips coordinate zero. Give all twelve hidden units the same row of master weights

    (1/4, 1/32, 1/32, 1/32, 1/32, 1/4, 1/4, 1/4, 1/4, -1/4).

Initialize every readout weight and its bias to 1/4. Use bⱼ=+1. Before scaling the signed input sums are 8 and 6. Both scaled fields exceed one. Every hidden output equals +1 on both inputs. If incoming writes vanish in saturation, starting with zero optimizer state and training only on these two examples leaves the rows unchanged by induction. Every deterministic function of this common hidden code gets at most one of the two labels right at any fixed evaluation time. Two examples are minimal for this collision, and they differ in only one coordinate.

Present the negative example once to rank three. The weak positive weights each subtract 1/16 and cross zero. The first coordinate increases and all other signs persist. Every positive readout master decreases to 1/8. The new unscaled hidden sums are 0 and -2. The upward tie at zero gives opposite codes and the readout classifies both correctly. If k common positive signs switch, separation in this orientation requires

    8 - 2k ≥ 0    and    6 - 2k < 0    iff    k = 4.

For a uniform attenuation g in [0,1] on these hidden updates, the weak value becomes 1/32-g/16. The crossing occurs exactly at g>1/2. Equality still ties upward. This threshold belongs to this witness and the four common weak edges per row. Other architectures or other incoming changes can evade it. This also explains why a nonzero straight-through update can repair the collision.

### Why accumulating matters

Let a live binary weight start at p in {-1,1} and let z be the proposed change. The projected sign stays at p for **both** initial signs precisely when -1 ≤ z < 1. At +1 a negative starting weight reaches zero and changes sign. At -1 a positive starting weight reaches zero and retains its sign. For the r-bit odd grid the corresponding common interval is [-1/M,1/M) with M=2^r-1, by spacing 2/M and the same tie convention.

On direct one-bit writes every increment of either selected program lies strictly inside that interval throughout the rate grid. Training leaves the live network unchanged. Both scored 51.95% on that split, equal to initialization. On the master grid, repeated 1/16 movements from -1 toward +1 reach the sign boundary after 16 mistakes. Moving from +1 toward -1 takes 17 because the tie retains +1. Thus storage below the visible quantization step has a measurable role. This distinguishes binary inference from training with only one bit of weight state.

## Test 4. Certified stopping point

Fix a single binary example, its label and the return signs. Consider the confirmed rate, clipped master registers, no drops and the actual synchronous update. The integer unit is 2^-24. Let R=2^24 be the box radius, p a desired sign and D=R-pw. A write of size d≥0 toward p has exactly

    w' = max(-R,min(R,w+pd))
    D' = max(0,D-d).

For d>0 the only fixed weight of this directed move is pR. This is finite descent with saturation. It need not be a strict multiplicative contraction away from the boundary. The full network can stop much sooner.

1. Condition on repeated errors. Every hidden edge moves toward bⱼ t xᵢ by R/16 on each error. Initially D≤2R. After 17 errors D<R, so every live weight has its desired sign even in the adverse tie convention. All ten products within row j vote bⱼ t. Further errors preserve this code.
2. Each readout edge now moves toward t hⱼ=bⱼ by R/8 and the bias toward t. Nine additional errors suffice from any bounded readout. Every output vote then equals t.
3. If an earlier prediction was correct, its update is zero and all further predictions on the same input are correct. Otherwise the trajectory agrees with the hypothetical all-error trajectory up to that point. The actual network reaches a correct fixed point in at most **26 presentations**. For this single-example map, being fixed is equivalent to predicting correctly. The bound is sufficient and no optimality is claimed.

A different example can undo progress. For instance, take all incoming masters 1/2, all readout masters 1/16, bias 1/4 and bⱼ=+1. Two examples have all nine non-bias coordinates positive or all negative and both labels +1. The negative vector is initially wrong. Correcting it flips all readout signs while leaving incoming signs fixed. The positive vector is now wrong. The oracle checks this interference example. The single-example potential therefore gives no monotonic dataset guarantee.

### Proof and oracle map

| Statement | Lean declarations in AntiPriorMLRule.lean | Independent check |
|---|---|---|
| Clipped gate on binary events | quiet, hidden_mistake, read_mistake | scalar_audit evaluates fractions |
| Bounded projection and descent | move_valid, facing_valid, facing_move, gap_step, move_fixed | 91,520 scalar transitions |
| Sharp direct projection | bit_box, projection_iff, direct_frozen | nearest-level minimization at 1, 2 and 4 bits |
| Finite alignment | eventual_bit, unanimity, push_valid, cancel_sign, hidden_aligned, forced_correct | signed step counts in both directions |
| Actual trajectory | correct_fixed, path_until_hit, convergence, fixed_iff_correct | integer replay of measured binary runs checks the implementation separately |
| Saturated collision | saturated_pair, blocked, restored, minimum_crossings | obstruction checks fields, readouts, crossings and interference |

The formal statements use Boolean signs and bounded integer master registers. They establish no probability statement about learned accuracy. The independent replay reconstructs data and training from seed numbers using integer registers and bit counts. It compares final hits and cumulative live sign changes for both distinct programs on all 88 one-bit master seeds. Its agreement checks observables rather than every hidden state.
