# When lower routing cost still loses tokens

A shortcut reduced mean cost and still raised the 99th percentile on every central batch that used marginal prices. This study tests what engineers can infer from four network calculations when they route tokens, replace a failed link, couple attention heads or update a parameter after a sudden shift.

The experiments use small synthetic systems. The routing gate learns three biases at most. Workers carry one divisible net stream. Consensus uses signed scalar weights. The optimiser learns one scalar. No result measures hardware latency, quality on a language task or the reliability of a deployed service.

## Design and decisions

The design was hashed before the sweeps. The SHA-256 of `PREREGISTRATION.json` is `66229f2dd4ab9b9f93e64b5cfd7a2937dcfce7f4803752d991c48977a5c8037f`. This is a local commitment with no external timestamp. The simulation checks it before generating data.

Each of the 16 seeds contributes one left-minus-right difference to each of 16 tests. Arms share the batch, initial features or shock stream. Repeated loads and all outages of one mesh remain inside the seed. The results estimate signs under these chosen sampling rules. The tests cannot establish how often these systems occur in practice.

With w positive and l negative differences, the exact two-sided probability is twice the lower binomial tail through min(w,l) for w+l fair signs, capped at one. Ties leave the denominator. All ties give one. Holm correction sorts by probability and identifier, multiplies by the number of hypotheses remaining and keeps the running maximum, capped at one.

### Primary family

The table gives the means of the two operands. Percentages are means of seed rates. Signs count positive, negative and tied seeds in that order. The direction required for support was positive. All comparisons with a common sign have raw p = 1/32768 and adjusted p = 1/2048. Both all-tie comparisons have p = 1 before and after correction.

| ID | Left versus right | Left | Right | Signs | Result at 5% |
|---|---|---:|---:|---:|---|
| A01 | Selfish 99th percentile, open versus closed | 1.7958 | 1.4498 | 16/0/0 | Supported |
| A02 | Selfish drops, open versus closed | 16.43% | 0% | 16/0/0 | Supported |
| A03 | Open drops, auxiliary versus priced | 16.43% | 0% | 16/0/0 | Supported |
| A04 | Open drops, hot softmax versus priced | 0% | 0% | 0/0/16 | Tie |
| A05 | Thermal drops, open versus closed | 8.28% | 0% | 16/0/0 | Supported |
| B01 | Full service fraction, guided versus uniform | 100% | 75.12% | 16/0/0 | Supported |
| B02 | Full service fraction, guided versus naive | 100% | 68.99% | 16/0/0 | Supported |
| B03 | Tight service fraction, shedding versus guided | 89.61% | 65.63% | 16/0/0 | Supported |
| B04 | Full blackout rate, uniform versus guided | 24.88% | 0% | 16/0/0 | Supported |
| C01 | Decision errors, spectral versus resistance | 18.49% | 0% | 16/0/0 | Supported |
| C02 | Decision errors, Frobenius versus resistance | 20.31% | 0% | 16/0/0 | Supported |
| D01 | Clean Heavy Ball passes versus predicted passes | 15.63% | 35.63% | 0/16/0 | Reversed |
| D02 | Noisy passes, clipped versus ordinary Heavy Ball | 35.63% | 15.31% | 16/0/0 | Supported |
| D03 | Noisy passes, Adam versus Heavy Ball | 39.38% | 15.31% | 16/0/0 | Supported |
| D04 | Noisy passes, RMSProp versus Heavy Ball | 0% | 15.31% | 0/16/0 | Reversed |
| D05 | Undamped passes, midpoint versus explicit | 50% | 50% | 0/0/16 | Tie |

Holm rejected 14 hypotheses. Twelve went in the registered direction. B01 and B04 encode the same comparison because those arms either serve the entire batch or lose it. A02 and A03 also happened to have equal differences. All 16 remain in the correction. The count of rejections overstates the number of distinct effects.

The short D01 label mentions shuffling. The detailed registration explicitly specifies the same grid without permutation. That formula determines the comparison. A permutation of its 20 predicted indicators would preserve their mean. Neither a tie nor a failure to reject establishes equivalence.

## 1. Routing through composite experts

A mixture of experts gate sends each token to one of three paths through two stages. Number the edges 0 to 4 in the order 01, 02, 13, 23, 12, where 01 joins nodes 0 and 1. The paths use edges (0,2), (1,3) and (0,4,3). Closing the bridge masks the last path and keeps its reserved slots idle. Every arm gets the same slots and tokens. Solver time is unrestricted.

One unit is 300 tokens. Each batch has route counts x, y, z, so the five workers see x+z, y, x, y+z, z. A common random token order determines admission. A token takes all its slots together or drops once. The 99th percentile uses nearest rank at attempted loads. It measures exposure before rejection. A dropped token has no measured completion time.

### Two different predictions

In the first game, delays are (f,1,1,f,0) at local flow f. Slot counts are (225,330,330,225,330). With slope al, fixed cost be and skip cost ga, a continuous selfish equilibrium costs more after opening exactly when `2(be-ga) < 3 al d` and `al d < 2(be-ga)`. A used path must be fastest. The normalised window is 200 < N < 600 tokens for demand d = N/300.

At d = 1 the continuous delay rises from 3/2 to 2, a ratio of 4/3. Atomic tokens can tie. The selected 300-token split (1,1,298) costs 89701/45000 per token, slightly below 2. At N = 200 and 600 the mean ties. At 210 the mean rises from 1.35 to 1.40 with no drops. At 150 it falls from 1.25 to 1.00. At 630 the selfish mean ties at 2.05.

The second game uses proportional delays (f/2,f,f,f/2,f/2) with 330 slots per edge. At demand d the outer congestible loads change from d/2 to 3d/5. The other two outer edges carry 2d/5 and the bridge carries d/5. Rayleigh monotonicity concerns minimum total loss, the sum of flow times delay.

At N = 600, total loss falls from 3 to 14/5. Per-token cost falls from 1.5 to 1.4. The busiest worker moves from 300 to 360 requests against 330 slots. Safe transfer shrinks from 11/5 to 11/6, or 660 to 550 tokens under the unconstrained split. The capacity of a scheduler free to change that split remains 660.

### How the routers choose

The selfish rule minimises the sum of successive private delays. A single token changing paths cannot improve its cost there. This selects an equilibrium using a global solver. A greedy arrival process need not reach that equilibrium. At a fixed z, symmetry and convex costs allow a split of the other tokens within one of equal. Ties favour smaller z.

For an affine delay af+c, the continuous private potential is af²/2+cf. Total physical cost is af²+cf, so its marginal price is 2af+c. A token of mass h joining f pays a(f+h)+c plus af per unit. Summing finite increments gives total cost exactly. The capped oracle first maximises admissions and then minimises cost. The balanced outer split can fill both limiting workers.

The auxiliary loss for top-1 balancing is αE times the dot product of hard route fractions and mean routing probabilities, with E active routes. The [auxiliary objective, equations 4 to 6](https://www.jmlr.org/papers/volume23/21-0998/21-0998.pdf) holds the hard fractions fixed during differentiation. Here the balanced objects are whole paths. A path can share a worker with another path.

The primary auxiliary response adds the probability gradient αE times the post-choice fraction to private cost, with α = 0.01. This is a finite game approximation. A separate check trains softmax biases for 48 updates using the hard counts and private costs held fixed at each update. Both variants put every central token on the shortcut at that coefficient.

### Matched central loads

Central demand is 270 plus an integer from −12 to 12. The closed selfish mean was 1.4490. Pricing cut it to 1.4428, with no increase on any seed. The auxiliary and selfish rules each dropped 710 of 4,310 tokens. The mean of the 16 dropped shares was 16.43%. The registered rescue criterion for **mean and drops** passed. The stronger claim about the tail failed on all seeds.

| Open rule | Mean | 99th percentile | Dropped share |
|---|---:|---:|---:|
| Selfish or auxiliary at 0.01 | 1.7958 | 1.7958 | 16.43% |
| Auxiliary at 1, equilibrium | 1.4835 | 1.6352 | 0% |
| Priced or capped oracle | 1.4428 | 1.5000 | 0% |
| Softmax at 0.03 | 1.7626 | 1.8852 | 15.03% |
| Softmax at 2 | 1.4749 | 1.6323 | 0% |
| Even route quotas | 1.4646 | 1.5981 | 0% |

At 270 tokens the priced plan puts 120 on each outer route and 30 on the skip. Each variable edge carries 150. The 240 outer tokens now take 1.5, above 1.45 before opening, and the other 30 take 1. This accounts for the lower mean and higher tail. A larger auxiliary coefficient helped the equilibrium, but its trained gate still dropped 11.34% on average.

Softmax draws use the fixed point of expected route fractions and negative delays divided by temperature. Shared uniforms sample one path per token. At 210 tokens the hotter rule removed the mean penalty but raised the tail. At 630 it increased drops from 28.57% to 44.06%, outside the selfish window. With burst demand, selfish drops rose on 12 seeds and hot softmax drops rose on four.

Thermal central demand was 600 plus an integer from −15 to 15. Pricing and selfish routing each lost 797 of 9,611 tokens. Their mean dropped share was 8.28%. The capped oracle dropped zero, at mean cost 1.4279 against 1.4016 before rejection under pricing. The trained auxiliary gate already dropped 42.62% with the bridge closed and 30.89% open. Its poor baseline reversed the apparent effect.

## 2. N-1 outages in a serving mesh

Each bidirectional edge has its own worker and a hard allocation of key and value cache slots. A worker carries the absolute net flow between endpoints. The default rule makes flow equal to the difference in neighbouring potentials, with total flow conserved at every endpoint. This assumes divisible, cancellable traffic and full settling between failures.

The five-node mesh uses 01, 02, 04, 12, 13, 23, 24, 34 with injections (4,1,−1,−1,−3). The eight-node mesh adds 25, 56, 67, 74, 57 and injections (1,−1,0). Each unit represents 1,000 slots. Each seed perturbs every entry except the last by up to 60 slots and balances the last. Both topologies have alternate paths around each single loss.

For link l, send a unit between its ends and record edge shares s. The line outage distribution factor (LODF) is `s_e/(1-s_l)`. The new load before taking absolute values is `f_e + LODF f_l`. All 336 disturbed cases agreed with a direct solve. A pendant edge gave self-share one. Its loss was feasible only for a balanced island.

Each floor is the greater of 250 and the rounded-up value of 1.5 times absolute intact flow. The full budget adds the sum of all positive deficits to the worst rounded-up surviving loads. Guidance fills these deficits. Uniform allocation splits the extra slots equally. Naive allocation splits them in proportion to the floors. The tight budget uses two fifths of the extra slots rounded down.

All policies share the exact integer budget within a cell. Leftovers follow largest remainders then edge index. Full budgets ranged from 13,445 to 13,936 slots for five nodes and 16,755 to 17,361 for eight. Tight budgets ranged from 11,553 to 11,977 and 14,368 to 14,913. Intact flow used at most two thirds. The maximum after rounding each occupied load up was 66.73%.

After a loss, all overloaded workers trip together. A cut that cannot balance aborts the synchronous batch. The greedy control keeps the naive slots and sends failed traffic down shortest surviving paths in edge order. Admission control uses uniform slots and chooses the largest feasible fraction in thousandths before the first trip. It needs the new flow estimate.

| Policy | Full, five | Full, eight | Full mean | Tight mean | Full blackouts out of 336 |
|---|---:|---:|---:|---:|---:|
| Naive | 62.50% | 75.48% | 68.99% | 64.42% | 99 |
| Greedy detour | 62.50% | 69.23% | 65.87% | 65.87% | 112 |
| Uniform | 78.13% | 72.12% | 75.12% | 65.87% | 86 |
| Guided | 100% | 100% | 100% | 65.63% | 0 |
| Admission control | 96.90% | 95.45% | 96.17% | 89.61% | 0 |

Service percentages first average the outages of each mesh and then weight the two sizes equally. Blackout counts pool individual outages. Full guidance had the predicted advantage. It used the exact intact demand and a budget constructed to cover every loss. At the tight budget its proportional allocation even trailed uniform by 0.24 percentage points. Shedding prevented every tight blackout.

The unperturbed witness uses separate limits (1,2,3,1,3/2,1,1,1). Losing 13 trips 12 at 26/21, then 02 at 9/4, then 04 at 5. Nodes 0 and 1 have net injection 5 and no exit. Greedy detours instead lose 12 and 23 together, then 02 and 24. They black out in two rounds. No perturbed budgeted run had three further rounds.

The exact three rounds depend on the routing law and original limits. A worker loss here removes a single edge. Losing a host with several incident edges, independent traffic in both directions, asynchronous retries and lagged flow estimates all fall outside the certificate.

## 3. Inhibitory coupling and phase locking

A consensus layer moves each head towards its neighbours by a weighted sum of feature differences. A negative weight pushes two heads apart. For a positive connected graph, let R be the potential difference needed to send one unit between those two heads before adding their inhibitory weight k.

The signed Laplacian is the matrix of restoring forces. Its quadratic form sums weighted squared feature differences. One new connection adds k times the squared difference of its endpoints. The least old energy for a unit difference is 1/R. Strict restoration in every nonconstant direction therefore requires and, for one such head pair, follows from `1 + kR > 0`. Equality leaves a neutral direction.

Three heads form a path. Six form a cycle with chord 14. Excitatory weights vary from 0.20 to 1.40. Inhibition joins 02 or 03. Nine fixed magnitudes and three at 95%, 100% and 105% of the boundary give 384 cells. Exact elimination on the matrix with one head grounded supplies the labels. A separate unit-flow solve supplies R.

The spectral norm measures the largest amplification of any unit vector. The Frobenius norm is the square root of the sum of squared entries. On the symmetric inhibitory block these are |k| and √2 |k|. The two caps are 0.3 and 0.5. They inspect only this block. The resistance rule leaves safe weights unchanged and clips the rest to magnitude 0.99/R.

| Rule | Unsafe accepted | Safe clipped | Errors | Still outside strict stability after clipping |
|---|---:|---:|---:|---:|
| Resistance | 0 | 0 | 0 | 0 |
| Spectral | 22 | 49 | 71 | 53 |
| Frobenius | 31 | 47 | 78 | 81 |

A clip can detect excess and still leave too much inhibition. That explains why the last column exceeds unsafe acceptances. Among the five alternative thresholds the smallest error counts were 73 spectral and 77 Frobenius. These comparisons cover fixed block limits only. They do not compare against checking the full signed matrix directly.

A weight of −7/25 is safe at R = 10/3 and unstable at R = 5 despite passing both caps. A weight of −2/5 is safe at R = 2 and both caps shrink it. Scaling a head block without the surrounding network loses the information that distinguishes these cases.

The residual update used step 0.1 for 256 iterations from shared centred features. All 175 strictly stable cells shrank in norm. Only 166 of 177 unstable cells grew by the final step. The 32 neutral cells also shrank from their initial norm. Decay of other modes can hide a weakly excited growing or neutral direction. The exact classification concerns the quadratic form.

### Can the phases lock at all?

On the triangle with unit sine coupling, 9/5 passes every cut with at least 10% spare. Loop consistency rules out a locked state. Equal path sines imply equal or opposite cosines. Opposite cosines would require a sine of 9/5. For equal cosines q the squared transfer must be `(1-q²)(1+2q)²`. Its shortfall from 81/25 is `(2q²+q-6/5)² + (4/5)(q-1)²`, strictly positive.

At 44/25 a lock exists with direct cosine −7/25 and two other cosines 3/5. Its margin 1+kR is 1/15. The finite phase test declared **zero locks at both inputs** after 2,000 steps of 0.05. At 44/25 the largest residual per run was 1.266 to 1.269 times 10⁻⁵, above the registered 10⁻⁵ cutoff. At 9/5 it exceeded 0.052. The stopping rule missed the known lock.

## 4. What the shock bounds measure

The online loss after the shift is `−p x + D x²/2`. A seed draws P from 0.80 to 1.20 in hundredths. The clean stream uses p = P and the noisy stream adds uniform noise from −0.15 to 0.15. The pre-shift gradient and all buffers start at zero. Each method takes 512 steps with nominal step size 1/M, crossing M in {4,6,8,10,16} with D in {1,2,3,4}.

The spike is the largest absolute parameter change. Drift is the absolute mean parameter over the last 64 steps. Limits are R = 1/8 and W = 1/2 with numerical tolerance 10⁻⁹. Raw gradients are recorded separately. Changing M does not change the initial raw gradient P. D is a coupled quadratic penalty in this experiment.

For plain descent, `M(x_next-x) = P-Dx`. When 0 < D ≤ M, the parameter moves monotonically towards P/D and the largest update is P/M. The two bounds `P ≤ MR` and `P ≤ DW` are independently necessary and jointly sufficient for the infinite clean trajectory. In 320 clean cells the finite test matched that prediction throughout.

Of these cells, 96 had enough decay but insufficient M and 54 had enough M but insufficient decay. Another 56 lacked both. The 114 remaining cells passed. Adding unit curvature to the loss moved the fixed point to P/(D+1) and gave 156 clean passes, including 42 outside the original region.

### Momentum and adaptive controls

Heavy Ball adds 0.8 times the preceding update. The first update and the fixed point stay the same. The peak can come later. At P = 1, M = 8 and D = 2 the first step is 1/8 and the second is 31/160. Both nominal inequalities hold. Heavy Ball missed 64 of 114 clean predicted passes and had no clean passes outside.

Clipping limits the total gradient to magnitude 0.4 before adding momentum. [Adam, algorithm 1](https://arxiv.org/pdf/1412.6980) uses corrected first and second moments with coefficients 0.9 and 0.999. RMSProp uses an uncorrected second moment with coefficient 0.99. Both add 10⁻⁸ to the denominator. These methods share the sample budget and nominal step size. Their actual update scales differ.

| Noisy linear loss | Passes of 320 | Passes outside prediction | Failures inside prediction | Mean final excess loss |
|---|---:|---:|---:|---:|
| Plain descent | 111 | 2 | 5 | 0.000354 |
| Heavy Ball | 49 | 0 | 65 | 0.001247 |
| Clipped Heavy Ball | 114 | 11 | 11 | 0.001250 |
| Adam | 126 | 12 | 0 | 0.001600 |
| RMSProp | 0 | 0 | 114 | 0.009781 |

Excess loss is the clean regularised objective at the last parameter minus its minimum. Adam improved pass counts over Heavy Ball and had higher average excess loss. All 12 extra Adam passes violated the nominal rate condition. None bypassed inadequate decay. The first RMSProp step was about 10/M, above 1/8 throughout this grid. This comparison cannot rank separately tuned optimisers.

### Integral feedback and the choice of output

For this test the equations are `x' = v` and `M v' = P-kx-Dv`. Here x integrates v, D damps velocity and k = 1/2 sets curvature. The output constrained by W is now velocity, and R bounds acceleration. In kick then drift integration the new velocity is `(1-D/M)v + (P-kx)/M`. Thus D sets the momentum coefficient in this representation.

For zero damping the continuous requirement is `M ≥ max(P/R, P²/(kW²))`. The first term comes from the initial acceleration. The second comes from the energy bound `(M v')² + kM v² ≤ P²`, sharp without damping. Nonnegative damping keeps the bound sufficient. The proof assumes a solution of the equations over a complete ordered field.

The midpoint simulation measures the initial and sampled right-hand-side rates. The explicit one measures successive velocity differences and the initial rate. Both use unit steps. At zero damping both passed the same 40 of 80 cells. Each passed 42 at D = 1 and 42 at D = 2. Two cases below the undamped wall thus passed at each positive damping level.

The direct parameter variant adds another momentum term of 0.8 to the feedback update. It passed none of its 240 cells. Its largest undamped magnitude exceeded 10³⁶. Extra momentum changes the recurrence and invalidates an inference from the continuous velocity bound to that parameter.

**Post-sweep counterexample.** No registered seed drew P = 1. At P = 1 and M = 8 the continuous bound holds with equality. Starting from rest, explicit integration reaches 4218015/8388608 on step six, above 1/2. This exact calculation refutes universal discrete sufficiency. It contributes no sign to D05. The original midpoint example at M = 6 reaches 3033568/5764801 on step four.

## Evidence and scope of the proofs

The local mathematical library contains the relevant original sources. The examples import the synchronisation module directly and the inertia file omits unrelated sections. The new file `lean/Transfer.lean` has 24 named theorems. The full verification covers 206 named theorems with only standard logical dependencies. The Python simulation stays outside that proof boundary.

| Claim | New results | Underlying results in the local library |
|---|---|---|
| Delay, pricing and throughput | `token_charge`, `marginal_optimal`, `priced_no_braess`, `expert_gap`, `central_rescue`, `slot_shrink` | `braess_window`, `braess_ceiling`, `capacity_falls`, `thermal_braess` |
| Reserve and trips | `reserve_all`, `intact_two_thirds`, `worker_cascade` | `lodf_unique`, `bridge_iff_share_one`, `cascade_deterministic` |
| Signed heads | `signed_head`, `spectral_block`, `frobenius_block`, `norm_counterexamples` | `negative_line_iff`, `mesh_gap`, `mesh_near_limit` |
| Step and shock bounds | `gradient_wall`, `heavy_ball_observables`, `second_kick`, `kick_identity`, `pi_sizing`, `pi_damped`, `six_kicks` | `sizing_iff`, `governor_sizing_iff`, `gov_energy_step` |

The mathematical examples use rational arithmetic. A separate enumeration checked 217,757 possible splits across two batches for each of five objectives. The three execution modes produced identical bytes for all ten tables and the oracle transcript. The independent table audit reconstructed all 256 contrasts and the exact sign tails.

N0 includes Braess and Wardrop routing, Pigouvian pricing, Rayleigh monotonicity, the balancing loss, outage factors, resistance tests, feedback bounds, Heavy Ball, clipping, RMSProp and Adam. N1 covers assembling the registered comparisons and the Init-only transfer proofs. There is no N2 or priority claim.
