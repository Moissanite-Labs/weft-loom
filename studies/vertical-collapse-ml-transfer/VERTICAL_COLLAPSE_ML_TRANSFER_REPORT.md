# What survives a balanced cut?

Mirror pruning preserved both lateral outputs on all 16 seeds at matched scales. Ridge compensation preserved them too and gave lower task loss every time. For someone choosing how to compress a layer, the useful distinction is between cancelling a sideways change and replacing the signal that was cut.

The experiments use synthetic blocks with known symmetries. One block sums paired channels, another maps factors to weights, and a tied nonlinear block admits several states at the same compression level. Each gives a way to break a proposed transfer under controlled conditions.

## What was fixed before the trials

The [registration](PREREGISTRATION.json) and [digest](PREREGISTRATION.sha256) fix the seeds, budgets, outcomes and failure tests. Each seed supplies the same inputs and parameters to all applicable methods. A seed contributes one difference to each of 18 primary comparisons. Probes, edges and compression steps supply measurements within that seed.

The digest was saved before running the sweep. It is a local record, without an external timestamp. The first run stopped on an unresolved threshold comparison before writing tables. Changing the initial bisection interval on the regularised branch let the solver hit grid ties exactly. The threshold rule and tests stayed fixed.

### Reading the primary results

A positive sign means the first quantity exceeds the second. Ties stay in the table and drop out of the exact two-sided sign test. With no differing pairs, p is 1. The Holm correction orders all raw probabilities and takes the running maximum after multiplying each by the number of tests still under consideration, capped at 1. The family threshold is 1/20.

| First quantity minus second | Positive | Negative | Tied | Raw p | Holm p |
|---|---:|---:|---:|---:|---:|
| Pruning drift, greedy minus mirror | 6 | 0 | 10 | 1/32 | 1/4 |
| Pruning drift, ridge minus mirror | 0 | 0 | 16 | 1 | 1 |
| Pruning task loss, mirror minus ridge | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Rounding drift, greedy minus mirror | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Rounding drift, ridge minus mirror | 0 | 0 | 16 | 1 | 1 |
| Rounding task loss, mirror minus ridge | 1 | 2 | 13 | 1 | 1 |
| Variance, slanted minus orthogonal | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Mirror pruning drift, unequal minus level | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Conic errors, count minus rank | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Conic errors, magnitude minus rank | 12 | 0 | 4 | 1/2048 | 9/2048 |
| Perturbed conic errors, count minus rank | 0 | 0 | 16 | 1 | 1 |
| Collapsed product errors, magnitude minus rank | 0 | 0 | 16 | 1 | 1 |
| Gain, full reversal minus intact | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Growth indicator, chosen flip minus intact | 6 | 0 | 10 | 1/32 | 1/4 |
| Positive curvature indicator, protected minus nearest | 1 | 3 | 12 | 5/8 | 1 |
| State increase, left lower bound minus strong upper bound | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Accuracy drop, left minus strong | 16 | 0 | 0 | 1/32768 | 9/16384 |
| Curvature at step 16, two links minus three | 16 | 0 | 0 | 1/32768 | 9/16384 |

[Paired values](pairs.csv) and [test results](primary.csv) retain the registered order. The state comparison uses units of r. All other comparisons below are descriptive. A tied sample gives no superiority result. The sign test measures consistency of direction under a fair-sign null. It ignores how large a difference is.

Some differences follow algebraically. The variance probe repeats the same inputs, and the Euler comparison always uses the same load. Their small formal p-values give no independent replication of those identities. The family includes these entries as registered.

## Pruning and rounding

### Which outputs cancel?

Each of 4 pairs shares a linear feature z. The two channels have opposite signs s and a common effective weight w. A channel with activation gain g contributes through a raw gate w/g. The task output adds the input skip to all gated features. The two other output coordinates measure sideways change and a change in moment, the sum weighted by signed distance.

For an effective weight change e, D is an intermediate term. The three outputs are task, side and spin.

```text
task       e z
side       S = e z s l
moment     D = e z s d
spin       D - h S
```

Here l determines lateral strength, d is distance and h sets how strongly the side signal mixes into the last output. At common h, zero side and zero spin are equivalent to zero side and zero moment. A shared cut or rounding error cancels both signed terms within each pair. The task terms add. This identity holds for every input.

For an additive stack, both cumulative changes vanish at every depth exactly when the increments cancel in every layer. A final cancellation alone gives no such guarantee. These are the readout counterparts of `zero_drift_iff` and `symmetric_cuts`. The new proofs are `level_iff`, `every_prefix`, `paired_gate` and `smooth_gate` in [Transfer.lean](lean/Transfer.lean).

### Equal budgets

The study used 12 calibration and 24 held-out inputs per seed. Task loss is the mean squared change on the task output. Drift sums the mean squared changes on the two orthogonal outputs. Each arm compares against its own dense block. There is no penalty for using information about the known pairs.

| Rule | Pruning to 6 of 8 gates | Quantising 8 gates at 3 bits each |
|---|---|---|
| Greedy | Cut the smallest absolute raw weights | Round raw weights independently and clip outliers |
| Mirror | Remove the pair with smallest effective weight | Absorb the activation gains and round the shared weight |
| Ridge | Score all 28 masks and refit free weights | Absorb gains, freeze one rounded gate at a time and refit the rest |

The ridge method uses the Hessian, the matrix of second derivatives, to compensate for a forced weight change. It minimises calibration error across all outputs plus 1/64 times the sum of squared effective changes. This adapts the Optimal Brain Surgeon (OBS) compensation rule. The pruning search is exhaustive. Sequential rounding has no guarantee of finding the best grid point.

The grid has spacing 1/4 and endpoints at ±3/4. Ties go to the even integer code. The gates begin positive, so independent clipping acts on the upper tail. Of 128 gates, 24 raw weights and 54 folded weights exceeded 3/4. The fixed input and output maps are excluded throughout. Equal budgets here do not imply equal search cost or whole-network storage.

Greedy pruning had zero drift on 10 seeds. The other 6 favour mirror, with adjusted p of 1/4. Both mirror and ridge had zero drift for both budgets on all 16 seeds. The pruning loss comparison favours ridge. For rounding, mirror had lower task loss than ridge on 2 seeds, tied on 13 and lost on 1.

The gain adjustment and the pairing rule change together against raw rounding. Their separate effects cannot be identified from that comparison. Mirror had less drift than raw rounding throughout, yet higher task loss on 9 seeds. [Channel parameters](channels.csv), [inputs](inputs.csv) and [errors](residual.csv) expose the trade-off.

### Where balance fails

If heights differ, a pair with side terms S and −S and cancelling moments leaves (k − h)S in the last output. On seed 1101 the unequal mirror cut left side error 0 and spin error 127325/6291456. Its task loss was 127325/98304. Returning to equal heights removed the spin error.

Every method had nonzero drift on every seed under unequal heights and under the separate held-out gain change, for both budgets. Ridge had lower pruning drift than mirror on 15 seeds with unequal heights and 13 with changed gains. The former changes the readout. The latter breaks the feature match after calibration.

The original `symmetric_spread` example changes width from 2 to 4. [The variance test](spread.csv) uses independent balanced signs x and y. The slanted branches contribute (y − x)/2 plus or minus x on top of 2x. Removing them leaves 2x in place of x + y. The orthogonal control removes opposite terms on top of x + y.

Both remove 2 of 4 contributions. Both keep mean 0. The slanted variance rises from 2 to 4 while the control holds at 2. In the slanted case the mean cancels across inputs. Individual outputs can move. The orthogonal control keeps each output fixed.

### How much must the opposite cut remove?

For nonnegative contributions on one side, each at least d from the centre, the moment is at least M(g − a)d. In [the load check](cuts.csv), M is 1, g is the dense mass and a is the removed mass. These are bookkeeping quantities. The bound applies to the unmixed moment at unit feature value. The mixed output needs the side term accounted for as well.

The stronger bound Mgd fails at release. The source beam with weight 120 carries only 30 at release. For seed 1101 the remaining moment was 99/16 against a supported-load bound of 47/16. This test uses positive contributions. Signed activations need a separate argument.

After the outer negative channel goes, restoring the moment costs at least its mass if no arm reaches farther. Its full mirror attains the bound. Enumeration of binary masks agreed on all 16 seeds. At seed 1101 the cost was 5/16 on arm 4. An available arm at 8 could correct the same moment for 5/32. The latter is a fractional alternative with a longer lever.

`load_bound` and `mask_cost` use `asymmetric_cut_moment` and `mirror_cut_least`. Minimum removed mass alone says nothing about the task loss of a refitted layer.

## When parameter counts miss a direction

The Jacobian lists how each output changes when a weight moves. A flex is a direction that leaves every output unchanged to first order, after removing changes of coordinates that always cancel. A self-stress is a combination of output gradients that sums to zero. Write m and s for their respective dimensions.

If the Jacobian has rank R and there are g independent changes of coordinates, then

```text
m = parameters - g - R
s = outputs - R
```

If distinct rigid motions act differently on the frame, Maxwell-Calladine gives m − s = dV − E − d(d + 1)/2 for V joints and E edges in dimension d. The double banana has 8 joints and 18 edges in space. Its rank is 17. The count gives 0 although m and s are both 1. [Fixed examples](controls.csv) include its coordinates.

### Distance layer and plain product

The distance layer uses 3 planar embeddings on each side. Each squared distance is the sum of the squared embedding norms minus twice the inner product. Half of its derivative is the rigidity matrix of K(3,3). The norm terms matter. The plain product UVᵀ has different symmetries.

The distance layer removes 3 rigid motions. The 3 by 2 factors of the plain product allow 4 changes of basis because U has full column rank. Both layers have 12 parameters and 9 outputs. The baseline predicts no additional flex and the minimum redundancy allowed by the count.

The Bolker-Roth test checks whether the six points satisfy a common nonzero quadratic equation. The first three form a triangle. The aligned points lie on a parabola. The generic arm moves the last height by 1. The near case moves it by ±1/1000. The product reference checks whether the columns of the second factor are dependent.

The magnitude rule compares squared determinant to the sixth power of the Frobenius norm for distances. For the product it compares the sum of squared minors of order 2 to the fourth power of that norm. Each ratio measures how small a product of singular values is relative to matrix size. The flag threshold is 1/1000000.

| Layer and condition | Rank | m | s | Flat loss directions | Count errors | Magnitude errors | Rank errors |
|---|---:|---:|---:|---:|---:|---:|---:|
| Distance, generic | 9 | 0 | 0 | 3 | 0 | 5 | 0 |
| Distance, conic | 8 | 1 | 1 | 4 | 16 | 12 | 0 |
| Distance, perturbed | 9 | 0 | 0 | 3 | 0 | 4 | 0 |
| Distance, uniform shrinkage | 8 | 1 | 1 | 4 | 16 | 12 | 0 |
| Distance, ridge | 8 | 1 | 1 | 0 | 16 | 12 | 0 |
| Product, generic | 8 | 0 | 1 | 4 | 0 | 0 | 0 |
| Product, duplicated column | 7 | 1 | 2 | 5 | 16 | 0 | 0 |
| Product, perturbed duplicate | 8 | 0 | 1 | 4 | 0 | 16 | 0 |

Each row covers 16 seeds. Rank and dimensions were constant within each row. Errors count wrong predictions of an extra flex and stress. The flat loss column includes coordinate symmetries. It counts zero directions of the squared-error Hessian at a fit, using the half-distance Jacobian for the distance layer. The ridge row adds I/64.

Scaling all aligned coordinates by 3/4 scales the data Jacobian by the same factor. Its kernel survives. Adding positive curvature removes flat loss directions even though the geometric defect remains. The curvature check holds at the original weights. Reoptimising with decay could move the weights elsewhere.

On the collapsed product, magnitude tied rank. A perturbation of 1/1000 restored exact rank and fooled that magnitude threshold on every seed. A small singular value may still matter in finite precision. This experiment tests exact cancellation. It gives no tolerance for practical compression.

[The rank table](rank.csv) saves a nontrivial flex where one exists and a representative cancelling gradient where available. The oracle reconstructs each matrix from centred differences. `distance_change`, `factor_change`, `conic_defect` and `scale_kernel` connect the calculation to the structural results.

## Which sign change causes growth?

For the line with positions (0,1,2), transverse velocities (0,1,t) change no squared length at first order. The scalar block uses the curvature along this mode. Its coupling weights are c times (2,2,−1) on edges 01, 12 and 02. With c positive, the initial curvature is c(2 − t)².

```text
Q = w01 + w12 (1 - t)^2 + w02 t^2
next state = (1 - Q/16) times current state
```

The residual update starts at 1 and runs for 12 layers. Full reversal preserves force balance and sends Q to −Q. A negative Q makes the multiplier exceed 1, so gain grows geometrically. The original positive Q lies in the contracting range here. Positive curvature alone would not bound an arbitrarily large update.

| Change | Contract | Neutral | Grow | In force balance |
|---|---:|---:|---:|---:|
| Intact | 16 | 0 | 0 | 16 |
| Full reversal | 0 | 0 | 16 | 16 |
| One edge chosen before scoring | 10 | 0 | 6 | 0 |
| Edge 01 alone | 0 | 0 | 16 | 0 |
| Edge 12 alone | 13 | 0 | 3 | 0 |
| Edge 02 alone | 16 | 0 | 0 | 0 |
| Nearest grid | 14 | 1 | 1 | 7 |
| Nonzero grid with original sign | 12 | 1 | 3 | 6 |

The chosen edge is the primary trial for single flips. The individual edges reuse the same seeds. Every single flip breaks force balance, so the scalar growth cases no longer have the self-stress guarantee. The transfer of Connelly’s prestress criterion uses `destabilizes_neg_iff` and `second_order_rigid` through `skip_reversal`. The growth law comes from the specified residual update.

Both grids spend 3 bits per edge at spacing 1/2. Nearest rounding can erase a sign by mapping an edge to zero. It cannot directly reverse the sign. Requiring a nonzero result can make the negative edge too large. The protected rule gained positive curvature once and lost it 3 times against nearest rounding. The adjusted p was 1.

On seed 1109, t was 3/2 and c was 3/16. Nearest rounding gave (1/2,1/2,0) with Q of 5/8. Enforcing signs gave (1/2,1/2,−1/2) with Q of −1/2 and multiplier 33/32. [The edge records](sign.csv) include the squared force residual for each case.

## Continuous buckling and a discontinuous state change

### A common compression schedule

Each step removes one of 32 positive bias branches. The cumulative removed mass P increases from 0 to 4. Consecutive pairs sum to 1/4. The individual increments vary by seed, with the same sequence used across alternatives. This construction puts the wall at the same step for every seed. The path uses sparsity. No separate claim about progressive bit reduction follows.

With stiffness 3 and length 2, the discrete column has energy 3/8 times the sum of squared second differences minus P/4 times the sum of squared first differences. The ends stay fixed. On the softest shape, the inner positions are x for two links and (x,x) for three.

| Links | Critical load | Branches removed | Curvature at step 16 |
|---|---:|---:|---:|
| 2 | 3 | 24 | 1 |
| 3 | 3/2 | 12 | −1/2 |

The additional quartic cost x⁴/4 stabilises the soft mode. Its minimising squared amplitude is max(P − Pc, 0). The zero state loses stability at Pc and the amplitude grows continuously from zero. The comparison in [the column table](column.csv) detects the change of curvature. It supplies no jump guarantee.

### How the fold enters the loss

A shared scalar weight x produces x² through two layers. A skip supplies x. For positive scale r, removed bias b = r³P and L2 penalty strength λ, the block has the following loss.

```text
(x² - (1 + 3r²))²/4 + (x - b)²/2 + λx²/2
```

Subtract the value at zero. The remaining loss is x⁴/4 − ax²/2 − bx, with a = 3r² − λ. Its slope is x³ − ax − b. Two minima exist exactly when 4a³ > 27b², given roots of sign-changing cubics. The proof retains this assumption. The replay counts distinct real roots by polynomial remainders and encloses the selected root with rational bounds.

Without decay, the left branch reaches −r at P = 2. This is the limiting stationary state where the minimum disappears. At that load, moving to 2r releases 27r⁴/4. The wall distance is 3r. Just beyond the wall every equilibrium lies more than 3r from −r. The strict inequality applies after the fold.

At a = 3 and b = 4 the discriminant is −324. There is only one real equilibrium. The slope decreases from −4 at 0 to −6 at 1. A unique equilibrium therefore does not imply an increasing slope.

### State and accuracy

The [root bounds](cusp.csv) have width at most r/2³². From step 16 to 17 the smallest certified lower bound on the left branch increase in units of r was 12899780587/4294967296. The largest upper bound with strong decay was 56455027/1073741824. The bounds leave no ambiguity about which side of 3 the two changes occupy.

Each seed has 32 [fixed thresholds](thresholds.csv). A prediction is positive when x/r reaches or exceeds the threshold. Labels come from the uncompressed left branch without decay. All branches use those labels. The unpenalised left branch therefore starts with perfect accuracy by construction.

| State followed | Dense | Step 16 | Step 17 | Step 32 | Mean drop across the wall |
|---|---:|---:|---:|---:|---:|
| Left, λ = 0 | 1 | 221/256 | 71/256 | 15/64 | 75/128 |
| Right, λ = 0 | 171/512 | 71/256 | 71/256 | 15/64 | 0 |
| λ = 3r² | 169/256 | 55/128 | 55/128 | 23/64 | 0 |
| λ = 4r² | 169/256 | 123/256 | 123/256 | 205/512 | 0 |

The left branch lost accuracy on all 16 seeds, with drops from 15/32 to 11/16. Starting on the right branch avoided the cliff in the same unpenalised loss. Holding the task fixed exposes an initial cost for both decay strengths. Comparing only the step across the wall would hide that cost.

For λ ≥ 3r² the slope is strictly increasing. At equality the state can still be very sensitive near zero load. For λ = 4r², `strong_bound` bounds the state increase by the increase in b divided by r². Accuracy was nonincreasing along every recorded path. With discrete labels it changes in steps even when the state is smooth.

`tied_cusp`, `wall_loss` and `lost_label` explain the transfer. The calculation follows a chosen stationary branch up to its limit. It does not simulate a training algorithm selecting that branch. Neither the load schedule nor the labels estimate the frequency of cliffs in trained networks.

## Evidence and attribution

The proofs cover the algebra of the specified blocks. The numerical checks cover the generated cases. The [independent replay](oracle_replay.txt) checks the constrained fits, null vectors, edge gains, root counts, classification decisions and paired tests. The scripts themselves are outside the formal proof.

The structural balance laws, index, conic criterion, prestress and bifurcation mathematics are N0. The block constructions, transfer proofs and paired checks are N1. The [replay instructions](README.md) identify the files needed to repeat each check.
