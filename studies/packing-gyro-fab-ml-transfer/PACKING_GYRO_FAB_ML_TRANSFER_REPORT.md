# Packing, rotation and the limits of sparse edits

An online phase codebook has to work every time a slot is added. A codebook with a known count can space all its slots evenly from the start. That change in information reversed the winner in all 16 runs.

This study asks which other geometric results survive a change of task. It tests mean and worst sampled quantization error, energy in a three-coordinate update and output error in a masked linear layer. The calculations use rational inputs throughout. An independent program checks the results against the definitions.

## What the comparisons count

Each contrast uses one score per side for each seed from 1 to 16. A batch, a sequence of prefixes or a trajectory contributes one pair. All members of a pair share a workload or a starting condition as specified below. The aggregation, signs and expected directions were fixed in `PREREGISTRATION.json` before computing outcomes. Its digest is a local commitment without an external timestamp.

For each pair the effect is the right score minus the left. A positive effect counts for the left. The table shows counts of lower scores and ties. For retention a lower score means a stronger reversal. For the radial floor it means more room between the claimed bound and the measured error. Those two rows test inequalities.

| ID | Left score | Right score | Forecast | Left wins | Right wins | Ties | Holm p |
|---|---|---|---|---:|---:|---:|---:|
| A1 | Golden online | Step 3/8 | Left | 16 | 0 | 0 | 5/8192 |
| A2 | Golden online | Root two online | Left | 16 | 0 | 0 | 5/8192 |
| A3 | Golden online | Fixed grid in order | Left | 16 | 0 | 0 | 5/8192 |
| A4 | Golden at final count | Equal grid for that count | Right | 0 | 16 | 0 | 5/8192 |
| A5 | Spread at nine | Spread at eight | Right | 0 | 16 | 0 | 5/8192 |
| B1 | Hexagonal | Square | Left | 14 | 2 | 0 | 411/32768 |
| B2 | Face-centred cubic | Body-centred cubic | Right | 12 | 4 | 0 | 2517/16384 |
| B3 | D4 lattice | Four scalar coordinates | Left | 16 | 0 | 0 | 5/8192 |
| B4 | Six-contact failures | Eight-contact failures | Left | 16 | 0 | 0 | 5/8192 |
| B5 | Lattices on sparse blocks | Scalar grids on sparse blocks | Right | 0 | 16 | 0 | 5/8192 |
| B6 | Predicted floor | Lower bound on radial error | Left | 16 | 0 | 0 | 5/8192 |
| C1 | Explicit energy drift | Midpoint drift | Right | 0 | 16 | 0 | 5/8192 |
| C2 | Middle retention | Mean extreme retention | Left | 16 | 0 | 0 | 5/8192 |
| C3 | Sustained damping | Free motion | Left | 16 | 0 | 0 | 5/8192 |
| C4 | Fading damping | Sustained damping | Right | 0 | 16 | 0 | 5/8192 |
| D1 | Vault growth | Vault pruning | Left | 16 | 0 | 0 | 5/8192 |
| D2 | Jack growth | Jack pruning | Right | 0 | 16 | 0 | 5/8192 |
| D3 | Combined edit | Better single edit | Left | 16 | 0 | 0 | 5/8192 |
| D4 | Walk and separate edits | Straight and joint edits | Left | 16 | 0 | 0 | 5/8192 |
| D5 | Second pass | First pass | Tie | 0 | 0 | 16 | 1 |

With `w` wins, `l` losses and `n = w+l`, the two-sided sign probability is twice the binomial mass through `min(w,l)` at probability 1/2, capped at 1. Ties remain in the record. An all-tie contrast has p equal to 1. The checker counts fair sign assignments directly.

Holm correction sorts the 20 raw probabilities from low to high. At rank `i` starting at one, multiply by `21-i`, cap at one and retain the largest value so far. At 1/20 the test rejects 18 nulls. The 17 unanimous nonzero rows have raw p of 1/32768. B1 and B2 have raw p of 137/32768 and 2517/32768 respectively.

There are 202 left wins, 102 right wins and 16 ties in `pairs.csv`. The scores, including the exact mean effect for each contrast, are in `contrasts.csv`. The effects have different units and cannot be averaged across tracks.

These probabilities describe independent fair signs conditional on a nonzero difference. The fixed seeds include variations of the same obstruction and several signs follow from the construction. Shared controls also link contrasts. Holm allows dependence between tests but cannot turn deterministic cases into a random sample of networks.

## A. Inserting phase anchors

For a rotary positional encoding, one feature pair uses a phase in turns. Store the phase of the nearest anchor. At prefix length `n` the anchors are `k t mod 1` for `0 ≤ k < n`. For a uniform query, each circular gap of width `g` contributes twice the integral of squared distance from zero to `g/2`. Thus mean squared error is `sum(g³)/12`. Repeated anchors leave zero gaps.

The score `n² sum(g³)` divides this error by that of the equal grid. Write `x = n g`. The identity `x³ - 1 - 3(x-1) = (x-1)²(x+2)` makes the cost of unequal gaps visible. The linear terms cancel because the mean of x is one. `Phase.grid_optimal` proves strict excess for any unequal list of nonnegative rescaled gaps.

With seed `s` the horizon is `H = 16+s`. Score every prefix from 2 through H with the same integer weights from 1 to 8 on both sides. The grid baseline fills a 32-slot grid in order. Other insertion orders could perform differently. Only the count-aware control uses `1/H`. The short step `3/8` is perfect at eight slots and repeats the first slot at nine.

The golden step is `F(14+s)/F(15+s)`, where F starts at 0 and 1. It approaches the fractional part of the golden ratio. The other convergent is `408/985` for the fractional part of the square root of two. At six slots the latter has minimum scaled return `338/985`, below `9/25`. The return is the minimum of `k` times the distance from `kt` to an integer over `1 ≤ k < n`.

The companion's `golden_versus_root_two` and `golden_floor` give `Phase.return_threshold` for the ideal irrationals. The finite golden steps also stayed above `9/25` over these horizons. Every rational step eventually repeats. `Phase.insertion_cost` and `Phase.eighth_slot_cost` connect the gap theorems to cubed error contributions.

The golden schedule won all weighted comparisons, yet it lost 133 of 376 individual prefixes to the root-two schedule, 32 to the short step and 3 to the fixed grid. Prefix counts here and below are descriptive checks outside the 20 tests.

At seed 1 the ratio of largest to smallest gap rose from `144/89` at eight to `144/55` at nine. Raw mean error still fell from `5681609/3846019212` to `4976729/3846019212`. The jump concerns uniformity. For the ideal rotation `golden_spread` gives the golden ratio at Fibonacci counts and that ratio plus one in between. `Phase.known_and_jump` checks the threshold 2 and the equal-grid exception.

## B. How far a vector moves under quantization

A code is an integer vector z. The Gram matrix G contains the dot products of the basis vectors, so `zᵀGz` is squared length. Divide the shortest squared length m by four to get the squared radius of a decoding ball. Points strictly inside decode uniquely by `Quantization.strict_decode`. This says nothing about the average displacement of a point outside that ball.

In dimension d the volume of one lattice cell is the square root of `det G`. The squared packing density relative to the cubic grid is `m^d / det G`. The common ball factor cancels. This also gives the threshold for `(4r²)^d` at unit cell volume. `packing.csv` uses `density2` for the squared density with the unit ball factor omitted and `vs_cubic` for the ratio.

| Lattice | d | m | Determinant | Contacts | Squared density relative to cubic |
|---|---:|---:|---:|---:|---:|
| Square | 2 | 1 | 1 | 4 | 1 |
| Hexagonal A2 | 2 | 2 | 3 | 6 | 4/3 |
| Cubic | 3 | 1 | 1 | 6 | 1 |
| Face-centred cubic (FCC) | 3 | 2 | 4 | 12 | 2 |
| Body-centred cubic (BCC) | 3 | 3 | 16 | 8 | 27/16 |
| Stretched FCC, called loose | 3 | 20 | 4598 | 6 | 4000/2299 |
| Four-dimensional cubic | 4 | 1 | 1 | 8 | 1 |
| D4 | 4 | 2 | 4 | 24 | 4 |

FCC has `32/27` times the squared density of BCC. The stretched lattice with six contacts also beats BCC. At a probe of `17/10` only the stretched lattice of this pair guarantees open balls do not overlap. Across 1,024 shared probes from `768/512` to `1024/512`, the six-contact guard failed 531 times and BCC failed 630 times.

`Quantization.guard_gains`, `six_contact_probe` and `planar_neighbours` separate these questions. The last theorem bounds the number of separated planar neighbours at the minimum distance. It supplies no rule for ranking three-dimensional packing by contacts.

### Matched input and scale

Each batch contains 256 white activation blocks and 64 sparse blocks per lattice. White means equal second moments in perpendicular directions and zero cross moments in the input law. A finite batch can deviate from these moments. The paired draws use the same seed, dimension, block and coordinate indices across lattices.

Write `G = Uᵀ D U` with unit upper triangular U and positive diagonal D. A vector y in this perpendicular frame has squared length `sum Dᵢ yᵢ²`. For `Dᵢ = a/b` in lowest terms, decompose `10⁸ ab` greedily into integer squares `sum fⱼ²`. Use `yᵢ = sum fⱼ zⱼ / (256 · 10000 a)` with draws from the integers from -1024 through 1024.

Under independent uniform draws, `Dᵢ Var(yᵢ) = Var(z)/256²`. The leading draw carries most of the variance and the smaller terms correct the length. This couples the inputs while keeping the metric rational. The physical points need not coincide across frames. The uniform law describes the intended sampler. Reduction of a digest modulo a range can give a one-count imbalance over all possible digests.

Sparse blocks use only the first direction and the leading coefficient. The input is near a positive integer from 1 to 5, with jitter of at most `8/256` before the frame conversion. This deliberately favours an aligned grid. The scalar grid won all 16 comparisons in each dimension, including the separate comparisons against BCC and the stretched lattice.

The scale c rounds `(det G)^(-1/(2d))` down to a multiple of `1/10000`. For each block minimise `sum Dᵢ (yᵢ - c (Uz)ᵢ)²`. Divide the mean minimum by d for per-coordinate mean squared error M. B1 to B3 use `M^d / (c^(2d) det G)`. Raising to d preserves order within dimension and avoids irrational volume roots. The small scale difference can still affect code selection.

B5 sums those powered scores across dimensions on each side. The individual reversals make the result insensitive to positive weights. The raw error and the powered score produced the same paired signs for the comparisons below. The peak column applies the same volume correction to the maximum sampled squared vector error. It measures empirical coverage of a batch.

| White blocks | Seeds with smaller mean on the left | Seeds with smaller peak on the left |
|---|---:|---:|
| A2 against square | 14 | 16 |
| FCC against cubic | 15 | 16 |
| BCC against cubic | 14 | 16 |
| FCC against BCC | 12 | 0 |
| Stretched FCC against BCC | 13 | 1 |
| D4 against scalar | 16 | 16 |

The forecast for B2 favoured BCC on the mean. FCC won 12 batches and the adjusted test did not reject. BCC had the smaller peak in all 16. These finite measurements do not establish the covering radius of an infinite lattice or a ranking for arbitrary distributions.

The decoder searches integer coordinates from the last triangular row upward. The independent check reconstructs each frame from a second specification and matches the archived Gram matrix. If the residual at a proposed code is p in unscaled lattice coordinates, a competitor v can improve it only when `vᵀGv ≤ 4 pᵀGp`. The parallelogram identity proves this in `Quantization.finite_decoder`.

The checker verifies `4 pᵀGp ≤ sum Dᵢ` per block. It enumerates competitor coordinates using `vᵢ² ≤ (sum Dᵢ)(G⁻¹)ᵢᵢ` and tests `2 pᵀGv ≤ vᵀGv`. Equal distances go to the lexicographically earlier code. This checked all 40,960 codes, including the 8,192 sparse ones.

### A curved lookup table

Joining neighbouring unit directions by a straight segment shortens a vector. The midpoint loses a quarter of the squared chord length in squared norm by `Quantization.midpoint_loss`. A separate quantity, the sagitta, is the radial height from the chord midpoint to the arc. The two errors have different units.

For a regular polygon start with two semicircles and unit relative height `t₀ = 1`. Bisect every arc. The new relative height is `1 - sqrt(1-t/2)`. The companion theorem `never_round` gives `R tₖ ≥ R/4^k`. `Quantization.table_budget` rules out any smaller uniform budget under that recurrence.

For `R = (16+s)/16` the computation encloses each square root between adjacent multiples of `2^(-64)` and propagates both endpoints. The checker squares the endpoint inequalities. All 72 lower endpoints exceeded the floor, including the 16 final endpoints used in B6. The true heights may be irrational.

The executable rational table also samples each quadrant at `u = i/2^k` using `R(1-u²,2u)/(1+u²)` and quarter turns. Its maximum midpoint deficit in squared norm is `R²/(4^k+1)`, attained on the first interval. This second table has uniform parameter spacing. Only the first construction bisects equal arcs.

## C. Rotation, drift and dissipation

A rotation of three features in a parameter update has a skew-symmetric generator. This benchmark evolves a vector with that generator and tracks its quadratic cost. It isolates an update rule that could be used within a larger optimisation method.

Take a three-coordinate parameter block L with unequal moments `I = (3,5,8)`. Set `ωᵢ = Lᵢ/Iᵢ` and `e(L) = L × ω`. The cross product generates a skew-symmetric update. The squared norm `P = L·L` is squared angular momentum. The quadratic objective `E = L·ω` is twice the kinetic energy. At fixed P the excess above the third-axis minimum is `G = E - P/8`.

An explicit step adds `h e(L)`. Its energy increment is `h² E(e(L))` because the linear term vanishes. The conservative step uses `M = (L+L')/2` and `L' - L = h e(M)`. With the spin frozen at M this is the Cayley equation. `Updates.cayley_step` and `drift_contrast` prove the conservation and strict comparison when the field has positive energy and the time is nonzero.

The middle-axis experiment samples the exact plate flip. Put `m = 8+s`, `B(t)=2t/(1+t²)` and `Z(t)=(1-t²)/(1+t²)`. Use `L(u)=(3B(u),-5Z(u),4B(u))` from `u=1/m` to 1 in steps of `1/m`, then follow the reciprocals in reverse order to m. The squared norm stays 25 and the objective stays 5. The initial perturbation shrinks as m grows.

The checker verifies the midpoint equation at every pair of adjacent states. The companion's `middle_axis_flips` and `plate_flip` also give opposite signs arbitrarily close to the two poles in `Updates.opposite_readouts`. This is the Dzhanibekov reversal on a particular path.

C1 compares one explicit trial from each conservative state with the matched midpoint transition at the same positive h. All 496 trials raised E. At the first transition of seed 1 the explicit increment was `5202000/47458321` and the midpoint increment was zero. These are local errors. Explicit trials do not feed into later trials.

C2 measures the product of initial and final axial coordinates divided by initial P. The other two runs start at `(5,1/m,1/m)` and `(1/m,1/m,5)`. Each step flips the transverse coordinate for which the midpoint time is positive. These special orbits repeat after four steps. They match the transition count and can have different elapsed times.

For seed 1 retention was `-1600/1681` on the middle axis and `2025/2027` for both controls. The transverse squared distances on the controls stayed constant. For any two states on the same free level, `Updates.control_bounds` bounds the later distance squared by `25/16` times the initial value near the first axis and `25/9` times it near the third.

### A fixed-norm form of internal damping

The Explorer 1 mechanism here dissipates energy while keeping P fixed. Use `L' - L = h e(M) + η M × e(M)` with `η = h κ`. Then `E(L) - E(L') = 2η ‖e(M)‖²`. Each strict loss increases `P/3 - E` and decreases G. This form of damping acts along the sphere. Ordinary scalar weight decay would also change the norm.

`Updates.damping_descent` proves this implication. The companion's three steps from `(6,3,2)` to `(2,3,-6)` keep P at 49 and reduce E by `20/3`. `Updates.three_step_gap` checks the change in both distances. A point exactly on a principal axis can remain there even with friction.

For C3 and C4 use the same unit starting vector on each side. Take `a=(4m²-1)/(4m²+1)` and `b=4m/(4m²+1)`, so `a²+b²=1`. Set `L(t)=(aB(t),-bB(t),Z(t))` at `t₀=1-1/m`, near the first axis. The free control keeps its first component and reverses one transverse component per step.

| Run | Parameter at step n | Excess after 12 steps on all 16 seeds |
|---|---|---|
| Free | Conservative transverse cycle | Above 1/5 |
| Sustained | `t₀/2^n` | Below 1/1000000 |
| Fading | `1/2+(t₀-1/2)/(n+1)` | Above 6/125 |

These are constructed solutions. Given two states, project their difference onto the perpendicular directions `e(M)` and `M × e(M)` to recover h and η. The checker verifies positive time, nonnegative damping and all components using the vector triple product. The study does not solve an initial value problem for a fixed step size or estimate how often random starts select an axis.

For this meridian let `A = 5a²/24 + 3b²/40`. Then `G(t) = A B(t)²` by `Updates.meridian_gap`. With sustained damping, `B(t/2)/B(t) = (1+t²)/(2+t²/2) ≤ 4/5` on this interval. Thus each step leaves at most `16/25` of the previous excess and the state approaches the third axis.

The fading schedule tends to `t=1/2`. For every finite n, `B(t)>4/5`. The excess stays above `6/125` by `Updates.stalled_meridian` and tends to `16A/25`. The companion's `loss_is_not_enough` gives a second example with decreasing energy. Its first 65 states and the three reference friction steps are separate checks.

To see why the damping budget is finite, take successive parameters `t > v > 1/2`. Write U and W for the averages of B and Z at these two points. The third component of `e(M)` is `(2/15)ab U²`. Hence its norm is at least `c = (2/15)ab(16/25) > 0` for a fixed seed.

The dot product of the displacement with `e(M)` is `(2/15)ab U [U(Z(v)-Z(t)) - W(B(v)-B(t))] > 0`. This gives positive time. The difference `B(t)-B(v)` is at most `2(t-v)`. The energy identity therefore gives `0 < η ≤ 2A(t-v)/c²`. Summing telescopes to at most `2A(t₀-1/2)/c²`. This last argument is analytic, separate from the kernel proof of the floor.

## D. Reachability of a masked layer

A cell `(x,y,z)` represents one connection from input z to output row `(x,y)`. Give it a nonzero signed weight w with magnitude between `1/16` and `31/16`. The target matrix keeps exactly the connections in the target set S. Feed each input basis vector through both matrices and sum the squared output differences. This loss equals the sum of squared weights on the symmetric difference of the supports.

The basis probes distinguish every change of support because every weight is nonzero. `Editing.rank_one_insert` proves the effect of adding the outer product `w e_(x,y) e_zᵀ` at an absent entry. `Editing.identifies` proves that equality on these probes forces equality of masks. Each insertion is a rank-one adapter of the form used in low-rank adaptation (LoRA). A sequence can have high total rank.

Growth starts empty. Choose a coordinate direction and a base layer. A new entry above the base needs a retained predecessor one layer below, displaced sideways by at most one step in total. The study grows the largest supported subset for each base and direction and picks the one with least loss. Extra support can only enable further insertions, so adding every eligible target entry is optimal for that choice.

Pruning starts with a full bounding box. A weight outside the target can be removed if at least one of six straight paths to the exterior misses every protected weight. A hybrid can first grow a larger supported mask and prune its excess. `Editing.cut_iff`, `hybrid_output` and `separated_outputs` transfer the companion's `processes_differ` to the output probes.

| Target | Growth alone | Pruning alone | Combined construction |
|---|---|---|---|
| Vault, 26 entries | Exact | Origin left inside | Grow the shell |
| Jack, 13 entries | Two entries missing | Exact | Grow the full box and cut |
| Armed vault, 38 entries | Six, eight or eleven missing | Origin left inside | Grow the radius-three box without its centre and cut |

The vault is a three by three by three box with its centre absent. The jack has two entries along each of six arms and one at the centre. The armed vault extends two entries beyond each face. D3 compares the combined edit to the lower loss of the two single edits on the same seed. Both single edits have positive error.

An open channel can block straight pruning. The elbow has a horizontal passage of length 3 to 5 followed by a vertical branch of height 2 or 3. A walk clears the passage. Axis rays leave the entire vertical branch. `Editing.elbow_error` uses `connected_but_unreachable` to certify the hidden endpoint even for rational lines of sight. `Editing.cavity_error` gives the corresponding error for an enclosed cell.

The lower two layers of the vault and its lid can each be pruned separately. Protecting them together traps the centre, as `Editing.coupled` shows using `joined_parts`. D4 sums the elbow and joint losses. Both separate controls achieved zero. For seed 1 the two straight pruning losses were `271/128` and `169/256`, totalling `711/256`. The joint mask reuses the vault obstruction from D1.

D5 uses a round pruning footprint in a corner between protected walls. At radius r a centre must have both coordinates at least r. For `0 ≤ x,y < r` the closest allowed centre is `(r,r)`. A weight remains when `(r-x)²+(r-y)² > r²`. The measured square contains every residual cell in that layer.

At radii 1 through 8 the residual counts are 1, 3, 5, 8, 10, 14, 19 and 23. The second pass recomputes admissible discs with the leftovers protected. It changes no entry. `Editing.corner_residual` derives the surviving weight and equality of output functions from `corner_remains` and `second_pass`. A tie here means both errors are positive.

These restrictions model local support dependencies and protected pruning paths. An unrestricted low-rank update can cancel weights. An arbitrary pruning mask can erase an interior entry directly. The separation needs the stated access rules and the specified starting stocks.

## Checks and scope

The 16 archived theory files match their source digests. The four files under `lean/Transfer/` add 7 phase, 8 quantization, 9 update and 11 editing theorems. The clean build has zero warnings. Fresh replay covers all 489 named theorems. Only `propext`, `Classical.choice` and `Quot.sound` appear in the axiom reports. Forty theorems use none.

The empirical checker reads the tables independently of the generator. It checks the locked recipe, headers, row counts, exact fractions, reconstructions, dynamics, masks, pairs and test statistics. The three runs compare bytes for every table and for the standard output of both programs. The proof transcript and the program checks are separate evidence. The kernel does not verify the programs.

| Table | Rows | Unit |
|---|---:|---|
| `phases.csv` | 1,520 | Schedule at one prefix |
| `packing.csv` | 8 | Lattice |
| `blocks.csv` | 40,960 | Winning code and error, indexed by seed, batch, lattice and block |
| `quantization.csv` | 256 | Batch summary |
| `guards.csv` | 32 | Failure fraction across 64 probes |
| `lookup.csv` | 72 | Doubling depth for one radius |
| `steps.csv` | 2,064 | Midpoint transition and local explicit trial |
| `edits.csv` | 240 | Target and editing method |
| `pairs.csv` | 320 | Paired scores |
| `contrasts.csv` | 20 | Sign test and Holm correction |

**Law-4 N0** covers the companion geometry, Euler dynamics, low-rank matrix operations and statistical methods. **N1** describes the combination of transfer proofs, exact workloads and independent checks. The labels claim no literature priority.

The experiments measure error and reachability in synthetic examples. They provide no evidence about training speed, task accuracy or generalisation on learned weights.
