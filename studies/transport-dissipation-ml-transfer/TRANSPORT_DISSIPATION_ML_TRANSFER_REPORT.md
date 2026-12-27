# Exact transport, sampling and optimisation on finite problems

A current can make a sample mean more precise while delaying the first time the sampler is close to its target. On the 48 cyclic graphs here, the variance fell every time. Mixing took longer on 23 graphs, the same time on 24 and less time on one. Measuring correlation one step apart would have missed every change.

The same question arises in routing and in games. Which changes can the measurement see? Swapping two experts misses a cheaper assignment of three. A single price misses part of a squared transport cost. A driven network can have the same response as an equilibrium network at every input available through two terminals.

These are finite instances of the operators in the source proofs. The inputs are costs, jump rates, quadratic losses and linear fields. No learned gate, critic, optimiser or neural layer was trained.

## Design and inference

The local registration fixed 20 comparisons on seeds 101 through 116 before paired evaluation. Its digest in `PREREGISTRATION.sha256` binds the generators, outcomes, stress cases and tests. Each draw uses a separate key within the seed. Both arms see the same instance. Fixed examples and secondary measurements stay outside the tests.

A win means the first arm did better on the named measure. A reversal means the second did better, even where that was predicted. Scores subtract the second value from the first for a maximum and reverse the subtraction for a minimum. The first 6 comparisons concern transport, the next 4 sampling, the next 7 steps and the last 3 counting and response.

| Key | First arm against second | Better | Wins | Ties | Reversals | Two-sided p | Holm p |
|---|---|---|---|---|---|---|---|
| batch | Optimal cost against serial top-1 | Lower | 9 | 7 | 0 | 1/256 | 5/256 |
| cycle | Optimal cost against swaps after top-1 | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| distance | Two prices against one critic on distance | Higher | 0 | 16 | 0 | 1 | 1 |
| squared | Two prices against one critic on squared distance | Higher | 16 | 0 | 0 | 1/32768 | 5/8192 |
| forced | Unmet demand with splitting against one expert | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| equal | Fractional cost against equal-mass pairing | Lower | 0 | 16 | 0 | 1 | 1 |
| variance | Driven against balanced, normalised variance | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| mixing | Driven against balanced, steps to mix | Lower | 1 | 2 | 13 | 15/8192 | 45/4096 |
| lag | Driven against balanced, lag-one correlation | Lower | 0 | 16 | 0 | 1 | 1 |
| tree | Attempted drive against balance, normalised variance | Lower | 0 | 16 | 0 | 1 | 1 |
| below | Implicit against explicit energy, steep axis at 1/L | Lower | 0 | 0 | 16 | 1/32768 | 5/8192 |
| wall | Implicit against explicit energy, steep axis at 2/L | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| above | Implicit against explicit energy, steep axis at 3/L | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| orthogonal | Implicit against explicit energy, other axis at 2/L | Lower | 0 | 0 | 16 | 1/32768 | 5/8192 |
| concave | Implicit root against initial energy | Lower | 0 | 0 | 16 | 1/32768 | 5/8192 |
| rotation | Extragradient against simultaneous steps, squared norm | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| potential | Extragradient against gradient steps, squared norm | Lower | 0 | 0 | 16 | 1/32768 | 5/8192 |
| weight | Current over traffic against unit weights, uncertainty product | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| step | Upper bound for step product against 2 | Lower | 16 | 0 | 0 | 1/32768 | 5/8192 |
| terminals | Absolute response gap with three terminals against two | Higher | 16 | 0 | 0 | 1/32768 | 5/8192 |

Each test conditions on the number n of nonzero signs. Under independent fair signs, sum the binomial coefficients from 0 through the smaller sign count, double and divide by 2^n. Cap at 1 and assign 1 to an empty test. For mixing, dropping two ties gives 2(1+14)/2^14 = 15/8192.

Holm correction uses all 20 tests. Sort by raw p, break ties in registration order, multiply the value at rank i by 21−i and take the running maximum capped at 1. Sixteen adjusted values are at most 1/20. The 320 pairs include 170 wins, 73 ties and 77 reversals. The scores and exact means are in `pairs.csv` and `summary.csv`.

The sign null has limited scientific meaning here. For example, a certified optimum cannot cost more than a feasible assignment. Several signs follow from the construction and some seeds repeat parameter values. Counting those signs measures consistency on this design. It gives no sampling basis for claims about how often a deployed system benefits.

## Tokens, experts and critics

In a mixture of experts (MoE), use the negative routing score as cost. A token supplies a row of mass and an expert requires a column load. A feasible matrix P is nonnegative with exactly these row and column sums. The loss is the sum of CᵢⱼPᵢⱼ.

Prices u and v obey uᵢ+vⱼ ≤ Cᵢⱼ. Equality on every used pair certifies the cost against fractional competitors too. This criterion applies to a gate that minimises a linear score under exact loads. Dropping tokens, adding a penalty for imbalance or learning the scores would change the objective.

On four tokens with one slot per expert, top-1 gives each token the cheapest expert still free. Repeated swaps take the best strict improvement. Enumeration finds the optimum. The checker solves a separate subset problem and checks every simple rotation of the chosen assignments. Prices from residual cost differences certify each optimum.

The mean saving over top-1 was 27/28. Swaps reached the optimum on 15 batches. On seed 104 they cut cost from 8 to 45/7. Every further swap cost at least 1/7, yet rotating the first three entries of (1,0,2,3) to obtain (0,2,1,3) cut cost to 41/7.

The original three-token matrix has diagonal cost 3, each swap costs 4 and a rotation costs 0. Greedy already finds that rotation. Adding column charges 0, 2, 4 leaves every permutation difference unchanged and makes greedy choose the diagonal. Its cost is now 9, each swap costs 10 and the optimum costs 6. The registered variants vary the scale, row charges and penalties. The mean saving is 71/16.

For a unit sent directly from 0 to a+b on the three points 0, a and a+b, a single critic has fᵢ−fⱼ ≤ Cᵢⱼ. The intermediate point bounds its value even though no mass stops there. At distance cost it certifies W₁ = a+b.

At squared cost, summing the two adjacent constraints gives a²+b². The potential (a²+b²,b²,0) attains that value. Two prices certify W₂² = (a+b)². The gap 2ab, averaging 61/4, comes from imposing the single Lipschitz critic even though squared distance violates the triangle inequality.

One token of mass u+v can meet positive demands u and v by splitting. Even the better of two hard routes leaves min(u,v) unmet. The mean deficit was 27/112. This comparison scores feasibility. With two equal masses on each side, every plan lies on the segment joining the two pairings. A linear objective attains its minimum at an endpoint, so splitting saves zero.

Source anchors are `weak_duality`, `optimal_iff_monotone`, `exchanges_are_not_enough`, `kantorovich_rubinstein`, `one_potential_needs_triangle`, `split_forced` and `pairing_suffices`. The new proofs in `Routing.lean` are `serial_trap`, `squared_deficit`, `same_critic` and `one_token`.

## Stationarity, variance and mixing

Each Markov chain Monte Carlo (MCMC) update draws the next state from one row of P. Detailed balance says that each directed jump carries as much stationary mass as its reverse. Stationarity alone asks that total incoming mass match total outgoing mass at each state.

Let H be the sum of positive vertex weights hᵢ. Both kernels have target πᵢ = hᵢ/H. For edge conductance c, the reversible jump is c/hᵢ. On each oriented loop replace c by c+d forward and c−d backward. Complete the row with a holding probability. The current entering each vertex equals the current leaving it, including at the shared vertex of two loops.

**Implementation correction.** The first run stopped at the Metropolis check before any CSV was written. The registration names a symmetric proposal c/7. Ordinary Metropolis acceptance alone on that proposal does not give the specified kernel.

Keep a proposed edge with probability 7/min(hᵢ,hⱼ), then accept with min(1,hⱼ/hᵢ). The effective proposal is symmetric and yields c/hᵢ. No kernel, seed or score changed.

Write Fᵢⱼ = πᵢPᵢⱼ. Each edge carries current J = Fᵢⱼ−Fⱼᵢ = 2d/H and traffic A = Fᵢⱼ+Fⱼᵢ = 2c/H. A change of current at fixed traffic is antisymmetric. The terms it adds to the mean of f(X₀)f(X₁) cancel in pairs. Lag one therefore ties for every scalar feature with nonzero variance.

The feature here is state index minus its stationary mean. Solve (I−P)g = f with πg = 0. The long-run variance per observation is 2〈f,g〉π−〈f,f〉π. Indeed the centred sum differs from a sum of increments g(Xₖ₊₁)−Pg(Xₖ) by a bounded endpoint term. The increments have conditional mean zero. Their mean square is 〈g,g〉π−〈Pg,Pg〉π, giving the formula above.

Divide by stationary variance for the registered measure. Mixing time is the first integer t at which every starting row of P^t lies within total variation 1/4 of π. Total variation is half the sum of absolute differences. The recorded distances at t−1 and t bracket the first crossing because a stochastic step cannot increase this distance.

| Graph | Lower variance out of 16 | Mean steps, driven | Mean steps, balanced | Faster / tied / slower |
|---|---|---|---|---|
| Five-state ring | 16 | 109/16 | 25/4 | 0 / 7 / 9 |
| Two triangles sharing a vertex | 16 | 55/8 | 13/2 | 1 / 9 / 6 |
| Chordless square | 16 | 79/16 | 71/16 | 0 / 8 / 8 |
| Tree | 0 | 135/8 | 135/8 | 0 / 16 / 0 |

These graph counts are descriptive. The registered unit averages the three cyclic graphs within a seed. The mean decrease in normalised variance lies between 1127/1000 and 1128/1000. Mean mixing time rose from 275/48 to 149/24 steps. The only faster graph was the coupled pair on seed 113, from 8 steps to 7.

The square on seed 101 contains no triangles. Its forward cycle product is 40 times the reverse product. The two kernels both give lag 4727/7280. The normalised variance falls from 19601/3367 to 659857/131313 while mixing takes 5 steps instead of 4. On a tree every stationary current vanishes. For fixed π and A this fixes the kernel, including holding. Changing traffic or adding states changes the question.

For the jump rates given by the off-diagonal entries, S sums 2J²/A once per edge. Entropy production σ sums J log x with x the forward to reverse flux ratio in the direction of current. Exact rational bounds replace a decimal logarithm. Split x into factors (x+1)/2 and 2x/(x+1). For each factor z, bound log z between 2(z−1)/(z+1) and z−1.

All 48 driven cases satisfy S below the lower bound for σ. On that same square, 10/111 < 249/2590 ≤ σ ≤ 31/222. Balanced chains and both tree arms give zero. Dissipation alone gives no sign for the change in mixing time.

The source supplies `kolmogorov`, `cycle_decomposition`, `dissipation_zero_iff`, `entropy_gt_dissipation`, `always_balanced_iff_acyclic` and `triangles_are_not_enough`. In `Sampling.lean`, `same_lag` proves cancellation and `tree_kernel_unique` proves equality of kernels. The separate `square_poisson` example certifies the linear systems and factors 3 and 11/5. The variance interpretation uses the argument above.

## Curvature and rotational work

For a quadratic with Hessian diag(L,L/2), a coordinate of curvature λ has energy λx²/2. Explicit descent multiplies x by 1−tλ. The implicit equation y+tλy=x divides x by 1+tλ. The table gives signed multipliers before squaring for energy. Four updates raise each multiplier to the fourth power.

| t | Explicit, steep | Implicit, steep | Explicit, other | Implicit, other |
|---|---|---|---|---|
| 1/L | 0 | 1/2 | 1/2 | 2/3 |
| 2/L | -1 | 1/3 | 0 | 1/2 |
| 3/L | -2 | 1/4 | -1/2 | 2/5 |

The steep coordinate settles for 0 < t < 2/L, alternates at the threshold and diverges above it for a nonzero start. At that same threshold the other coordinate lands on zero. Even on the steep axis the implicit method loses at 1/L because one explicit step solves the problem.

On −x²/2 at t = 3, the implicit root sends 2 to −1. Energy rises from −2 to −1/2. Adding the movement penalty (y−x)²/(2t) leaves the objective unbounded below. The root is a maximum. Any genuine minimiser would beat or match the starting point even after paying the penalty.

The sources are `prox_descent`, `implicit_needs_convexity`, `euler_threshold` and `wall_needs_its_direction`. The proofs `directional_cliff` and `uphill_root` in `Optimisation.lean` put the axes in one Hessian and exclude minimisation at the uphill root.

### Two agents

Take a minimising player x and a maximising player y with payoff a(x²−y²)/2−bxy. Their joint descent field is F(x,y) = (ax−by, ay+bx). Its change dotted with displacement is a times squared displacement. Even for a = 0 it is monotone. For b ≠ 0 its work around the rectangle with corners (0,0), (r,0), (r,s), (0,s) is 2brs.

The integral on each edge is the midpoint field dotted with the displacement because F is linear. Project these four signed values onto differences of vertex potentials. The remainder sums to zero at each vertex when treated as outgoing flow. On a single cycle it is constant in the forward direction, equal to one quarter of the loop work.

This is the graph Hodge decomposition. Reversing an edge negates its work, so the source inner product counts each orientation and doubles each squared norm. On seed 101 the mixed game gives 3750 = 2500 + 1250 with cross term zero. Even a purely rotational field can have a nonzero gradient projection on this offset rectangle. The projection concerns the sampled edges.

On the potential game (a,b) = (1,0), the joint field is the gradient of (x²+y²)/2. Implicit steps minimise this energy plus the movement penalty. A return would force every intervening move to vanish. Explicit descent at its stability threshold can alternate, so the minimisation hypothesis matters.

On the bilinear game (0,1), the midpoint update y = z−2F((z+y)/2) gives a clockwise quarter turn and returns after four updates. The recorded counterclockwise quarter turn also returns. Simultaneous descent and ascent instead multiply squared radius by 1+t². They spiral out for every positive step from a nonzero point.

Extragradient evaluates the field again at the tentative point and takes the corrected step from the original point. On rotation its squared multiplier is 1−t²+t⁴. It contracts below 1, preserves radius at 1 and expands above 1. The implicit multiplier for squared radius is 1/(1+t²). All primary rotation steps are below 1.

On the potential game the extragradient coordinate multiplier is 1−t+t². At 1/2 it gives 3/4 against 1/2 for descent. At 1 it stalls, and at 3/2 it grows by 7/4 per step. These cases occurred 11, 3 and 2 times respectively. We compare squared norms after four updates. Extragradient uses two field evaluations per update. The test does not equalise computation time.

The source results are `hodge`, `no_periodic_orbit` and `monotone_is_not_gradient`. New proofs are `rectangle_work`, `square_projection`, `potential_no_return`, `rotation_factors`, `midpoint_and_simultaneous` and `potential_stall`.

## Which jumps carry the signal?

A signed count pays weight w on a clockwise jump and −w on its reverse. For short intervals in continuous time the mean rate m sums wJ and the variance rate V sums w²A. The thermodynamic uncertainty relation (TUR) gives VS/m² ≥ 2 when m is nonzero. Equality requires weights proportional to J/A on active edges.

On the uniform three-state target the clockwise and reverse rates are bₑ+d and bₑ. Each edge has J = d/3 and A = (2bₑ+d)/3. For the 16 heterogeneous cases, optimal weighting gives 2 every time. Counting every clockwise jump equally gives 1150/567 through 442/189. Counting just the first edge gives 26/7 through 50/9.

Weights (1,−1,0) cancel the signal. Both V and S stay positive, so the ratio is undefined. With uniform rates 2 and 1 the unit weights themselves are optimal, the single edge gives 6 and the blind count still sees zero. These rates describe an infinitesimal count. The long-run state average in the sampling experiment is a different observable.

In a discrete loop each update is +1 or −1 with odds k². Its variance is 1−m². With probabilities 9/10 and 1/10, m = 4/5 and V = 9/25. Substituting S = 2m² gives 18/25. Even substituting entropy m log 9 gives at most 9/5 because log 9 = 2 log 3 ≤ 4. The exact entropy product is (9/20) log 9.

For k from 3 through 6 the entropy product is at most 8k²/((k²+1)(k+1)), always at most 9/5. A step guarantees one jump, whereas in a short interval the random occurrence of a jump contributes to the variance. The continuous theorem retains its stated domain.

The source anchors are `uncertainty_bound`, `precision_tight_iff`, `dissipation_does_not_buy_precision` and `steps_beat_the_bound`. In `Precision.lean`, `estimator_separation` checks one heterogeneous instance including the undefined ratio, and `step_separation` checks both discrete products.

## What the layer exposes

The layer maps relative changes x in populations to net current changes. At output i it sums Fᵢⱼxᵢ−Fⱼᵢxⱼ over j, with F the stationary flux. This map is linear, so its response to basis inputs is its Jacobian. With every terminal visible the difference of entries ij and ji is exactly Jᵢⱼ. Onsager reciprocity gives a symmetric response at balance.

Hiding vertex 2 means solving for its input so that its current response is zero. This elimination changes the other entries. Simply slicing the full matrix would leave its asymmetry intact. All 16 drives were visible with three terminals and all disappeared from the symmetry test with two. Both equilibrium measurements were symmetric on every seed.

With clockwise rate 2 and reverse rate 1 the entries are −1/3 and −2/3. Elimination gives −7/9 both ways. The matched control with rates 3/2 gives −3/4 both ways. A different balanced layer with rates 14/9 reproduces the entire two-terminal matrix of the driven layer. Symmetry alone cannot identify the drive, and even the magnitudes can coincide.

The source proves `reciprocity`, `driven_not_reciprocal`, `driven_but_reciprocal` and `two_terminals`. The transfer adds `read_current` and `indistinguishable_layers`. In `Transfer.lean`, `visible_and_hidden` proves that a current visible in the full response can leave every scalar lag-one moment unchanged at fixed traffic.

## Evidence boundary

N0 denotes known transport, balance, gradient, uncertainty and response results. N1 denotes the combination of these operators, proofs and paired checks here. Neither label asserts priority. No literature survey or external dataset enters the study.

Of the 616 source theorems, this library reuses the 372 theory results and omits the 244 suite results. The import prefix is the only change in the 17 copied files. Lean checked 20 further theorems. The kernel and axiom audit cover all 392. Only `propext`, `Quot.sound` and `Classical.choice` occur.

The separate oracle checked 11,241 fields in 1,039 CSV records and rejected one altered field per file. It uses integer matrix powers, determinants for the Poisson solve, martingale variance, closed formulas for four game steps and a recurrence for sign probabilities. Three Python modes agree byte for byte. Python and the statistical interpretation lie outside the Lean proofs.
