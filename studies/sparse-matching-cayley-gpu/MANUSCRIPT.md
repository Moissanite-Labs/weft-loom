# Edge-colored Cayley transport on cyclic channel graphs

## Abstract

Coloring each shift cycle into at most three matchings gives a special orthogonal transport with constant parallel depth per matching. We derive its adjoint, characterize the generated Lie algebra for independent edge controls, and prove block-size obstructions for two non-solvable groups. In a laptop accelerator sweep, matching beat the serial bordered solver and eager matching at all five widths. Dense linear multiplication remained faster. Connected rotations reached 88.97% and 89.62% final-product accuracy on held-out length-eight words for $S_5$ and $A_6$. At 32 times training length these fell to 1.73% and 0.25%. In eight fixed-clock language runs, the disconnected hybrid obtained the lowest mean validation bits per byte at each context. We show why the group obstruction has no direct counterpart for a fixed channel rotation between unrestricted projections. All three prespecified empirical gates failed.

![Latency, byte loss and length extrapolation](curves.svg)

*Figure 1. The five widths and six word lengths are discrete measurements. Lines connect observed values. Panels A, C and D use logarithmic vertical scales.*

**Novelty and review status.** We classify the plane rotations, Lie bracket identities and character theory as `N0` (established results). We assign `N1_prov` to the combination of exact certificates, the implementation and the controlled comparisons in this study. This assessment is provisional. We claim zero `N2_prov` results and no priority. None of this study has been refereed.

## 1. Questions and decision rules

A skew channel mixer is cheap to apply. Its additive update satisfies
$\|x+\alpha Bx\|^2=\|x\|^2+\alpha^2\|Bx\|^2$, with equality to the input norm exactly when $\alpha Bx=0$. A rational midpoint step preserves length but can involve a long linear solve. We study a change of operator that retains independent plane controls while removing within-cycle dependencies from a single matching.

We fixed three conjunctive decisions before the timed experiments. They are study criteria, with no significance threshold implied.

* **K1.** Require the numerical bounds in §4 and at least one common tested width with faster forward and forward-plus-backward medians than both a dense linear layer and the bordered solver.
* **K2.** Require the connected transport to exceed each competing seed-mean final-position accuracy at lengths 128 and 256 on both groups.
* **K3.** Require the connected hybrid to achieve strictly lower mean validation bits per byte than every other language arm at each of the three contexts. The external corpus is a secondary test.

Grid minima describe this experiment only. Neither an interpolated hardware threshold nor an asymptotic ordering follows from five widths. We retain losing arms, numerical failures and individual seed outcomes.

## 2. Local rotations and global controllability

### Theorem 1. Factorization, reversibility and differentiation

Reduce each shift modulo $d$, discard zero, identify $s$ with $d-s$ by retaining the smaller residue, then deduplicate. A shift has $g_s=\gcd(d,s)$ cycles of length $m=d/g_s$. List vertices as $r+js\bmod d$, $0\le r<g_s$. If $m=2$, take just the first edge. For larger cycles color consecutive edges alternately, reserving the last edge of an odd cycle for a third color. Different cycles are disjoint. Two unordered edges coincide only if their displacements agree up to sign, and the antipodal duplication was removed. This proves exact coverage. A nontrivial cycle needs two colors at each vertex and an odd cycle cannot close a two-color alternation. These color counts are optimal **per shift**.

Orient each pair $u,v$ in traversal order. Write $J(p,q)=(-q,p)$, $M=aJ$ on that pair and $M=0$ on untouched coordinates. Since $J^2=-I$ on the plane,
$$
 (I-M)z=(I+M)x,\qquad Q(a)=(I-M)^{-1}(I+M)
 =\frac{(1-a^2)I+2aJ}{1+a^2}.
$$
The numerator has Gram matrix $(1+a^2)^2 I$ and determinant $(1+a^2)^2$. Thus each block is special orthogonal with inverse $Q(-a)$. A matching is a direct sum with identities. Products preserve these properties, with inversion by negation **and order reversal**. The midpoint equation holds for each pass. The ordered map generally differs from a single Cayley solve on the sum. For two small blocks the quadratic difference between $Q(B)Q(A)$ and $Q(A+B)$ is $2[B,A]$, by multiplying $I+2A+2A^2+O(\|A\|^3)$ and its counterpart.

Differentiate the midpoint equation with the input fixed. Then $(I-aJ)\partial_a z=J(x+z)$. Substituting $x=Q(-a)z$ gives $\partial_a z=2Jz/(1+a^2)$. For an upstream covector represented as a column $r$,
$$
 g_x=Q(-a)r,\qquad
 g_a=\frac{2(r_v z_u-r_u z_v)}{1+a^2}
     =\tfrac12(r+g_x)^\top J(x+z).
$$
The second form uses the adjoint solve $(I-aJ)^{-T}r=(r+g_x)/2$. Replacing $z$ by $(x+z)/2$ in the first form with unchanged $r$ fails. At $a=1$, $x=r=(1,0)$, $z=(0,1)$, it gives $-1/2$ instead of $-1$. Sum the local derivative over inputs sharing an angle. For learned input-dependent angles the conditioning network contributes its own chain-rule term. A pointwise norm identity alone gives no isometry of that nonlinear Jacobian.

### Theorem 2. Lie algebra and holonomy

Let each edge coefficient be independently variable, including zero. The infinitesimal generators span the edge planes $F_{ij}=e_i e_j^\top-e_j e_i^\top$ because a single angle can be isolated. With $g=\gcd(d,S)$ the generated Lie algebra is
$$
 \bigoplus_{r=1}^{g}\mathfrak{so}(d/g),\qquad
 \dim=g\binom{d/g}{2}.
$$
Indeed, reachable differences are the subgroup of multiples of $g$ by Bézout. Matrix multiplication gives $[F_{ij},F_{jk}]=F_{ik}$ on distinct indices. Shorten simple paths to generate every plane inside each component. Block support is preserved under brackets, giving the reverse inclusion. Arbitrary plane rotations follow by adding half-angle parameters in angle coordinates $2\arctan a$, with two quarter turns covering the omitted half turn. Signed swaps along paths conjugate edge rotations to arbitrary component planes. Plane elimination then generates the full product of special orthogonal groups at unrestricted depth.

For $m\ge3$ the first two adjacent edges are in distinct colors. Their bracket is nonzero. The four rotations with parameters $1,1,-1,-1$ on those two edges alternately move the first basis vector, giving a finite commutator witness. Consequently the polynomial bracket for independently weighted color sums is generically nonzero. **Universal noncommutation is false.** On a directed four-cycle $[F_{01}+F_{23},F_{12}+F_{30}]=0$ by cancellation. Tying or zeroing coefficients can destroy both noncommutation and full closure. Two fixed sums need not even separate identical components. A single pooled generator always commutes with itself. The conclusions concern families of controls and unrestricted compositions. A learned fixed-budget word need not implement an arbitrary reachable matrix.

### Theorem 3. A block-size obstruction

For every positive $k$, there is no faithful homomorphism $S_5\to\mathrm{SO}(3)^k$ or $A_6\to\mathrm{SO}(4)^k$. This sharp change in *availability* of an embedding makes no direct claim about prediction accuracy.

**Finite rotation orders.** For a nontrivial finite rotation group of order $h$, each nonidentity element fixes exactly two poles of the unit sphere. Count incidences by pole orbit, writing $n_i\ge2$ for the cyclic stabilizer orders. This gives $\sum_i(1-1/n_i)=2-2/h$. Two orbits force $n_1=n_2=h$ and a common axis. Otherwise there are three, with $\sum_i1/n_i>1$. Sorting gives $(2,2,n)$ or $(2,3,j)$ for $j=3,4,5$. The first has order $2n$ and an axis-preserving cyclic subgroup of index two, with a reversing half turn acting by inversion (at $n=2$ the group is the four group). The other orders are 12, 24 and 60. In particular the cube rotation group acts faithfully on four body diagonals as $S_4$ and **24 does not divide 60**. Ruling out one faithful projection would be insufficient for a product.

**Character proof for all projections.** Work over the complex numbers by complexifying real representations. We use the finite-group character inner product, the equality between class count and irreducible count, and the sum-of-squared-degrees formula. All character calculations here use integers. For the permutation module with the constants removed write $v(p)=\#\mathrm{Fix}(p)-1$, $w=v(p^2)$. The symmetric and alternating square traces are $(v^2+w)/2$ and $(v^2-w)/2$ by summing products of eigenvalues. Let $b=(v^2+w)/2-1-v$, $c=(v^2-w)/2$. These are virtual characters. Positive degree and norm one imply irreducibility because integral multiplicities have squared sum one.

| Group | Class sizes | Verified mutually orthonormal characters | Degrees |
|---|---|---|---|
| $S_5$ | 1, 10, 15, 20, 20, 24, 30 | $1,\epsilon,v,\epsilon v,b,\epsilon b,c$ | 1, 1, 4, 4, 5, 5, 6 |
| $A_6$ | 1, 40, 40, 45, 72, 72, 90 | $1,v,b,c,f-1-b$ | 1, 5, 9, 10, 5 |

Here $\epsilon$ is sign and $f$ counts invariant partitions of six letters into three unordered pairs. The oracle enumerates permutations and conjugacy classes and checks the unnormalized character Gram matrices against $|G|I$. The first row exhausts the irreducibles. The second leaves two degrees with squared sum 128, forcing 8 and 8. No proper nontrivial union of classes containing the identity in $A_6$ has size dividing 360, proving simplicity. The same size test alone leaves a candidate size 40 for $S_5$ and is unnecessary there.

Every three-dimensional projection of $S_5$ decomposes into sign and trivial summands. Its kernel contains $A_5$, which survives intersection over any number of blocks. Every four-dimensional projection of $A_6$ is trivial. In the other direction, $p\mapsto\epsilon(p)P_p$ is faithful in dimension five for $S_5$, with determinant $\epsilon(p)^6=1$. For $A_6$, the rational six-dimensional permutation representation already lies in $\mathrm{SO}(6)$. Its sum-zero subspace is faithful of real dimension five. In the rational basis $e_i-e_6$ its invariant Gram form is $I+\mathbf1\mathbf1^\top$, and a real orthonormal basis gives the claimed real orthogonal degree. Padding by identities gives the connected embeddings in dimensions 12 and 16. The disconnected cases have respective algebra dimensions 12 and 24, versus 66 and 120. The obstruction assumes fixed blocks, with no permutation of whole blocks between updates.

### Exact evidence and scope

The CPU suite exhausts all 764 canonical shift subsets for $2\le d\le16$, including empty sets, and compares graph components against exact sparse matrix-unit brackets. It tests all 64 individual shifts and 56 nondegenerate commutator loops. It checks 79 distinct rational parameters, full all-shift products in each dimension, rational elimination determinants, and independent quotient-rule directional derivatives paired with the reverse pass. The general identities above supply the universal quantifiers beyond the finite cases. The signed permutation certificate checks all 144,000 multiplication pairs across the groups.

The completed suite records 183,728 tagged checks, including 56 explicit finite loops. The verifier checks the per-section counts, the signed identity $[F_{01}+F_{23},F_{12}]=F_{02}-F_{13}$ and the block boundary one dimension below the smallest irreducible degree greater than one. All 56 source mutations were killed at the predicted first invariant, with zero survivors, misattributions or exception-only kills. The isolated, optimized and warning-strict runs give identical output for the oracle and campaign. Nine invalid-option trials require usage text and exit status two. No bytecode directory is permitted.

## 3. Parallel implementation and resource model

The arithmetic graph for an edge has fixed depth. A matching reads each active pair once, forms $k=2a/(1+a^2)$ and writes
$$
 z_u=x_u-k(x_v+a x_u),\qquad z_v=x_v+k(x_u-a x_v).
$$
The Triton kernel assigns a rectangular tile of rows and edges to each program. Endpoint indices and parameters are reused over rows. The reverse program accumulates $g_a$ over its tile, reconstructs the preceding state and pulls back the covector using the two inverse rotations. A final reduction sums partial gradients across tiles. Two alternating state buffers and two adjoint buffers suffice, with one saved output, the schedule and the parameters. The partial-gradient array costs $O(Pd\lceil N/B\rceil)$ for $P$ passes and $B$ rows per tile. Rounding errors in inverse reconstruction accumulate. The implementation provides first-order derivatives.

For $N$ rows, work and logical traffic are $O(Nd|S|)$ with precomputed schedules. Forward depth is $O(1)$ per matching with sufficient processors and $O(|S|)$ for all shifts. A shared-parameter gradient reduction has additional logarithmic parallel depth in $N$ under bounded fan-in. Finite bandwidth and occupancy preclude constant elapsed time guarantees. The optimized kernel handles perfect matchings from even cycles, including antipodal pairs. Odd cycles use partial matchings in the general oracle and the small-state experiment. The timed implementation fuses each pass separately and materializes intermediate buffers in device memory.

For cycles of length $m\ge 3$ in the cycle comparator, let $B_{j+1,j}=a_j=-B_{j,j+1}$ in traversal order and solve $(I-B)(x+z)=2x$. For $m=2$ the two edges contribute to the same pair of entries, so the upper and lower contacts in $I-B$ are $a_0-a_1$ and $a_1-a_0$. Retain the last vertex as border. At interior pivot $p$ with border column $t$ and row $b$, elimination updates the border diagonal by $-bt/p$, the next diagonal to $1+a_j^2/p$, and the next border column and row by $a_j t/p,-a_j b/p$ plus their original contacts. The symmetric part of $I-B$ is positive definite, so every leading principal block is nonsingular. Factor once per cycle per call, stream right hand sides in parallel, then substitute backward. This implementation has linear serial depth along each cycle. Other parallel solvers could trade extra work or storage for a shorter dependency chain. The backward solve negates the coefficients and uses the adjoint midpoint formula from Theorem 1. We cross-check the bordered result and both gradients against separate dense double-precision solves at every timed width.

## 4. Numerical and hardware tests

The tests used one 8 GiB laptop device with compute capability SM_86 and Triton 3.9.0. The environment log lists torch 2.15.0. The host harness required an idle device and at least 10 GiB of available host memory before each job, with a 900-second timeout. The three GPU JSON files omit the torch version and these guard settings. We sampled board power approximately every 0.2 seconds in the training experiments and integrated the nearest timestamp over each interval, extending endpoint readings. These laptop board readings include other board loads and exclude host power, the display panel and conversion losses outside the reported board. They have no idle subtraction. Short evaluation intervals have sparse telemetry. The microbenchmark uses device events for latency.

The forward test samples 64 rows uniformly in $[-1,1]$, angles in $[-0.3,0.3]$ and normal upstream gradients. The reference uses explicit double-precision rational expressions with automatic differentiation. We compare global relative Euclidean gradient errors separately for input and parameters. A fourth-order central directional difference with step $0.0005$ and unit infinity-norm directions checks each double-precision reference gradient. The numerical gate requires maximum single-precision (fp32) absolute forward error below $10^{-6}$, both relative gradient errors below $10^{-4}$ and double-precision comparisons below $10^{-10}$. For drift we reuse one set of uniform $[-0.025,0.025]$ parameters for 256 layers, with identical physical edges for Euler at first-order scale $2a$. Norms are accumulated in double precision. The reduced-precision (bf16) matching state rounds after every pass, the Euler state after each layer.

| Width | Single forward max | Single input rel. | Single angle rel. | Double forward max | Double input rel. | Double angle rel. | FD input | FD angle |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 16 | 2.06e-07 | 9.06e-08 | 1.53e-07 | 5.55e-16 | 2.59e-16 | 4.32e-16 | 4.89e-12 | 2.16e-12 |
| 64 | 2.58e-07 | 8.41e-08 | 1.42e-07 | 1.11e-15 | 3e-16 | 4e-16 | 7.71e-14 | 2.7e-13 |
| 128 | 2.46e-07 | 9.04e-08 | 1.4e-07 | 9.99e-16 | 3.05e-16 | 4.22e-16 | 1.12e-14 | 3.72e-13 |
| 256 | 2.88e-07 | 8.79e-08 | 1.36e-07 | 1.11e-15 | 3.01e-16 | 3.99e-16 | 1.01e-12 | 4.18e-13 |
| 512 | 3.12e-07 | 8.74e-08 | 1.37e-07 | 1.44e-15 | 3e-16 | 3.9e-16 | 1.55e-12 | 3.01e-14 |
| 1024 | 3.52e-07 | 8.76e-08 | 1.36e-07 | 1.33e-15 | 3.04e-16 | 4e-16 | 1.33e-12 | 4.58e-12 |

Maximum absolute relative squared-norm error over 64 rows at layer 256 follows.

| Width | Matching single | Matching reduced | Euler single | Euler reduced |
| --- | ---: | ---: | ---: | ---: |
| 16 | 2.41e-06 | 0.282 | 88.2 | 87.6 |
| 64 | 1.1e-06 | 0.172 | 72.8 | 72.6 |
| 128 | 9.35e-07 | 0.103 | 51.5 | 50.6 |
| 256 | 5.87e-07 | 0.0671 | 57 | 57 |
| 512 | 5.09e-07 | 0.0607 | 35.6 | 35.9 |
| 1024 | 2.61e-07 | 0.0336 | 40.5 | 40.8 |

The largest single-precision forward discrepancy was $3.52\times10^{-7}$. Both gradients stayed below $1.53\times10^{-7}$ relative error. The largest directional difference discrepancy was $4.89\times10^{-12}$. All numerical bounds passed. Repeated rounding of reduced-precision state produced up to 28.2% squared-norm error at width 16. The exact algebra does not justify low-precision reversibility. The largest single-precision matching drift was $2.41\times10^{-6}$, compared with 88.23 for Euler on the same edge fields.

The width sweep uses 4,096 rows and shifts 1, 2, 3, 4. All recorded GPU microbenchmark timings used $d\ge 64$, hence $m\ge 16$ for every shift. Width 16 was used only for correctness and drift in this sweep. The two-vertex solver correction and the check that each packed pass visits every channel exactly once were added after timing. The reported latencies exclude these changes. Data and trainable weights are single precision with reduced-precision matrix multiply disabled. Each number is a median over seven timed batches after five warmups. Training measures a fresh forward and gradients for inputs and trainable weights, excluding optimizer updates. Batches contain three calls for eager matching and both solves, twelve for other operators. The dense solve acts on one full skew matrix. The linear layer has no bias. Only eager matching and its custom implementation compute the same ordered transport. The operator comparisons include their distinct arithmetic and layouts, including transposes for the bordered solver.

Median microseconds, forward / training. The dense solve stops at the prespecified cutoff.

| Width | Matching | Eager | Cycle | Linear | Dense solve | Euler |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 64 | 182.62 / 827.73 | 1383.08 / 6620.11 | 215.72 / 1045.46 | 14.51 / 144.81 | 324.11 / 741.66 | 173.23 / 983.55 |
| 128 | 192.77 / 722.35 | 1308.59 / 7144.51 | 215.38 / 1323.65 | 27.39 / 110.51 | 574.77 / 1033.94 | 318.12 / 1036.20 |
| 256 | 317.01 / 1188.60 | 1678.34 / 11827.57 | 632.49 / 2315.58 | 76.71 / 209.85 | 1473.93 / 2500.61 | 837.97 / 2217.39 |
| 512 | 1240.41 / 4009.04 | 3063.13 / 23189.15 | 1328.13 / 4725.42 | 230.66 / 1045.93 | 3516.76 / 6193.45 | 1606.50 / 4251.21 |
| 1024 | 2632.81 / 8403.88 | 5929.98 / 45244.07 | 2685.27 / 9577.47 | 1439.23 / 3633.24 | Cutoff | 3110.65 / 8220.82 |

Useful GB/s, forward / training. The numerator is two or four single-precision activation arrays, respectively. This normalization omits weights, temporaries and internal passes. Copy is a measured same-size device copy counting both read and write.

| Width | Copy | Matching | Eager | Cycle | Linear | Dense solve | Euler |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 64 | 261.4 | 11.48 / 5.07 | 1.52 / 0.63 | 9.72 / 4.01 | 144.56 / 28.97 | 6.47 / 5.66 | 12.11 / 4.26 |
| 128 | 702.2 | 21.76 / 11.61 | 3.21 / 1.17 | 19.47 / 6.34 | 153.12 / 75.91 | 7.30 / 8.11 | 13.18 / 8.10 |
| 256 | 322.3 | 26.46 / 14.12 | 5.00 / 1.42 | 13.26 / 7.25 | 109.36 / 79.95 | 5.69 / 6.71 | 10.01 / 7.57 |
| 512 | 337.5 | 13.53 / 8.37 | 5.48 / 1.45 | 12.63 / 7.10 | 72.74 / 32.08 | 4.77 / 5.42 | 10.44 / 7.89 |
| 1024 | 346.1 | 12.74 / 7.99 | 5.66 / 1.48 | 12.50 / 7.01 | 23.31 / 18.47 | Cutoff | 10.79 / 8.16 |

For eight matching passes, state reads and writes alone imply 64 bytes per scalar forward and 192 bytes per scalar for forward plus reverse, excluding index and parameter traffic and reductions. A first-order bandwidth estimate divides that traffic by the measured copy rate. Cache reuse, launch costs and access order can move measured latency to either side of this estimate. The logical rates do not measure physical memory transactions.

**No dense-linear crossover was observed through width 1,024.** Matching beat eager matching by 2.25× to 7.57× forward and 5.38× to 9.95× including gradients. It also beat the bordered medians from the first tested width, 64, by 1.02× to 2.00× and 1.14× to 1.95× respectively. At width 128 the forward sample ranges overlap. At width 1,024 the cycle forward margin is just 2%. The cycle double-reference check gives worst absolute error $3.72\times10^{-6}$ on normal inputs and both relative gradient errors below $3\times10^{-7}$.

At width 1,024 the matching forward moves at least 268.4 MB of logical state. Dividing by the 346.1 GB/s copy measurement gives 0.776 ms, versus 2.633 ms observed. This is about 102 GB/s of logical state traffic. Even ignoring all metadata, the eight rotations per pair of channels perform roughly eight scalar operations per pair per pass if the shared scale is precomputed, for about half an operation per state byte. In contrast, the width-1,024 linear multiply performs 8.59 billion floating-point operations counting each multiply-add twice in 1.439 ms, about 5.97 trillion operations per second. Weight reuse, repeated activation transfers, dispatch and noncontiguous access offer a cost explanation for the inversion. The experiment does not separate these effects with performance counters. A 702 GB/s copy result at width 128 also illustrates why small-copy rates are not a sustained memory specification.

## 5. Generator words and length extrapolation

### Protocol

The vocabulary is four group generators. For $S_5$ take $(12345)$ and its inverse, $(12)$ and $(23)$. For $A_6$ take the same five-cycle and its inverse, $(126)$ and its inverse. Breadth-first enumeration under right multiplication produces 120 and 360 classes, with maximum shortest word lengths 8 and 10. Store one shortest word per class and the exact four-column multiplication table. Targets at every position are the cumulative products, starting at the identity. A column-state update composes in reverse matrix order, so a faithful solution can use a representation of the inverse product.

Permute all $4^8$ words once with seed 831. Reserve the first 4,096 for testing and sample the other 61,440 with replacement. Prefixes may coincide by design. After the last update, draw 4,096 fresh uniform words per longer length from a common evaluation stream with seed 417. This protocol tests words over a generating alphabet, without assuming uniform group elements as input tokens. We report both final-position accuracy and the fraction of correct targets over all positions. The latter includes the easy early prefixes even at long lengths. Uniform-guess final accuracy is $1/120$ or $1/360$. Word distributions need not be uniform.

**Class coverage.** Across prefixes of all $4^8$ words, the structural maxima are 120/120 classes for $S_5$ and 355/360 for $A_6$. Four elements of $A_6$ first appear at length 9 and one at length 10. No length-eight split can provide positive supervision for those five classes. Counting prefix labels in the 61,440-word training pool after the seed-831 split gives 120/120 and 355/360 as well. These pool counts depend on the split and were checked separately on CPU. The group JSON does not record which labels occurred in the minibatches sampled during each fit.

Each arm has a four-row embedding and a bias-free linear class head. The input to a recurrent arm is a learned token embedding passed through two bias-free matrices with a sigmoid-weighted linear activation between them. Their widths are $d,6d,4d$ or $d,20d,d/2$ for the diagonal complex arm. A token produces one transition shared across all of its occurrences. We form the four small transition matrices once per update from row rotations and apply them by batched multiplication. This training implementation tests the algebra separately from the large-width throughput experiment. Initial state is the all-ones vector.

* Connected matching makes four sweeps with shifts 1, 2, 3, 4. Disconnected matching makes four independently parameterized sweeps with shift 4. Both use $4d$ rotations per token with the same initial parameter draws. At width 12 we balance each sweep into three passes of four edges, subdividing some even-cycle matchings. At width 16 there are two passes of eight. The two arms therefore have identical rotation counts, tensor shapes, pass counts and arithmetic. Repeated edges in the disconnected case can reduce effective freedom. Fixed-depth geometry changes together with closure, so the experiment cannot isolate abstract Lie dimension alone.
* Euler uses the connected edge set and $I+2B$, with or without root-mean-square normalization after each update. The raw evaluation uses double precision to extend the exponent range. The complex arm rotates fixed coordinate pairs with unit modulus. Its terminal state in exact arithmetic depends only on the token histogram.
* The two-block attention control uses one head, causal rotary positions, pre-layer normalization without learned affine terms, and a Gaussian error linear feedforward of hidden width $11d/2$. It receives the same number of trainable scalars. Training steps are matched. Computational costs per step differ across architectures.

All counts equal $4d+30d^2+d|G|$, giving 5,808 and 13,504. Three seeds 42, 43, 44 use identical training batches between arms within each seed. Each fit uses 3,000 updates of 256 eight-token words, mean cross entropy over every prefix, adaptive moments with decoupled weight decay 0.001, gradient clipping at one, and cosine learning rate from 0.003 to 0.0002. Five ordinary updates precede captured device-graph replay. No length-based early stopping or checkpoint choice is used. Wall time includes evaluation and relation diagnostics. For recurrent models norm drift is $|\|h_{256}\|/\|h_0\|-1|$. For attention we compare the final residual to the last input embedding, a different diagnostic.

For learned orthogonal matrices $T_a$, let $U_p$ be transport along the stored representative of $p$. The relation diagnostic
$$
 D=\left(\frac{1}{4d|G|}\sum_{p,a}\|T_a U_p-U_{pa}\|_F^2\right)^{1/2}
$$
checks path independence on every generator edge. Exact zero implies consistent composition by induction on words. Even a trivial representation achieves zero, so this diagnostic must be paired with class separation.

**Final-position accuracy (%)**. Arithmetic means over three seeds, with no length weighting.

| Task and arm | 8 | 16 | 32 | 64 | 128 | 256 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| S5 Connected | 88.973 | 52.450 | 18.473 | 9.204 | 4.484 | 1.733 |
| S5 Disconnected | 68.555 | 20.264 | 2.791 | 1.400 | 1.131 | 0.993 |
| S5 Raw Euler | 14.575 | 0.757 | 0.757 | 0.863 | 0.749 | 0.749 |
| S5 Normalized Euler | 12.948 | 1.945 | 0.871 | 0.928 | 0.911 | 0.830 |
| S5 Diagonal | 13.135 | 2.401 | 1.204 | 0.928 | 0.814 | 0.789 |
| S5 Attention | 19.686 | 1.921 | 0.798 | 0.854 | 0.863 | 0.822 |
| A6 Connected | 89.624 | 37.183 | 3.280 | 0.521 | 0.212 | 0.252 |
| A6 Disconnected | 81.958 | 25.854 | 1.994 | 0.415 | 0.269 | 0.244 |
| A6 Raw Euler | 13.843 | 1.229 | 0.293 | 0.382 | 0.334 | 0.293 |
| A6 Normalized Euler | 30.900 | 1.628 | 0.260 | 0.334 | 0.309 | 0.244 |
| A6 Diagonal | 22.990 | 4.663 | 0.244 | 0.260 | 0.212 | 0.317 |
| A6 Attention | 31.510 | 1.473 | 0.399 | 0.309 | 0.260 | 0.342 |

**All-prefix accuracy (%)**, using the same runs.

| Task and arm | 8 | 16 | 32 | 64 | 128 | 256 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| S5 Connected | 97.185 | 82.289 | 56.055 | 34.302 | 20.323 | 11.405 |
| S5 Disconnected | 89.196 | 62.888 | 35.140 | 18.373 | 9.647 | 5.390 |
| S5 Raw Euler | 29.565 | 16.053 | 8.362 | 4.635 | 2.736 | 1.755 |
| S5 Normalized Euler | 32.943 | 18.678 | 9.838 | 5.357 | 3.079 | 1.937 |
| S5 Diagonal | 42.383 | 23.170 | 12.272 | 6.738 | 3.765 | 2.272 |
| S5 Attention | 56.403 | 30.372 | 15.747 | 8.259 | 4.585 | 2.705 |
| A6 Connected | 97.897 | 78.893 | 45.755 | 23.438 | 11.864 | 6.045 |
| A6 Disconnected | 95.467 | 71.972 | 39.858 | 20.412 | 10.360 | 5.314 |
| A6 Raw Euler | 35.393 | 19.742 | 9.939 | 5.179 | 2.716 | 1.497 |
| A6 Normalized Euler | 73.332 | 40.453 | 20.400 | 10.421 | 5.364 | 2.814 |
| A6 Diagonal | 51.096 | 31.642 | 16.193 | 8.371 | 4.300 | 2.298 |
| A6 Attention | 70.863 | 38.731 | 19.696 | 10.019 | 5.169 | 2.708 |

The next table gives worst relative norm drift over examples and seeds, mean relation residual for the orthogonal recurrent arms, mean elapsed time per seed and maximum allocated memory. Individual 256-step accuracies give a check on seed sensitivity.

| Task and arm | Max drift | Relation RMS | Seconds | Peak MiB | Final % at 256, seeds 42 / 43 / 44 |
| --- | ---: | ---: | ---: | ---: | ---: |
| S5 Connected | 1.37e-05 | 0.722 | 4.95 | 68.0 | 0.854 / 3.516 / 0.830 |
| S5 Disconnected | 1.22e-05 | 0.787 | 4.14 | 68.0 | 1.587 / 0.586 / 0.806 |
| S5 Raw Euler | 1.55e+35 | N/A | 1.63 | 102.5 | 0.854 / 0.659 / 0.732 |
| S5 Normalized Euler | 5.64e-07 | N/A | 2.00 | 68.0 | 1.123 / 0.732 / 0.635 |
| S5 Diagonal | 1.7e-06 | 0.901 | 1.71 | 68.0 | 0.757 / 0.732 / 0.879 |
| S5 Attention | 3.23 | N/A | 3.76 | 73.2 | 0.757 / 0.928 / 0.781 |
| A6 Connected | 8.7e-06 | 0.834 | 3.76 | 129.5 | 0.195 / 0.293 / 0.269 |
| A6 Disconnected | 8.44e-06 | 0.793 | 3.72 | 129.5 | 0.098 / 0.366 / 0.269 |
| A6 Raw Euler | 3.36e+37 | N/A | 1.74 | 225.6 | 0.317 / 0.171 / 0.391 |
| A6 Normalized Euler | 4.51e-07 | N/A | 2.08 | 129.5 | 0.293 / 0.195 / 0.244 |
| A6 Diagonal | 3.39e-06 | 0.728 | 1.77 | 129.5 | 0.317 / 0.220 / 0.415 |
| A6 Attention | 21 | N/A | 3.45 | 131.5 | 0.293 / 0.317 / 0.415 |

At length eight the connected arm led disconnected by 20.42 percentage points on $S_5$ and 7.67 points on $A_6$. At length 16 it led by 32.19 and 11.33 points. Yet at 256 its $S_5$ mean was only 1.733%, largely driven by one seed at 3.516%. The other two seeds were within 0.03 percentage points of uniform guessing. On $A_6$ the connected mean fell below disconnected at 128, then reached 0.252% at 256 against a uniform-guess rate of 0.278% and 0.342% for attention. At 256 each $A_6$ seed represents only 8 to 12 correct final predictions out of 4,096 for the connected model. Tiny differences here should not be interpreted as reliable superiority.

The exact obstruction coexists with 81.96% disconnected short-word accuracy on $A_6$. Word prediction on a finite horizon permits a path-dependent code followed by a classifier. The learned connected transitions also violate generator relations substantially. For a replacement of one path by another, subsequent orthogonal updates preserve the Euclidean discrepancy if the suffix is identical. They cannot contract that error. Repeated composition may introduce further relation errors, with cancellation possible. This explains why near-constant state norms provide no bound ensuring correct class recovery. The observed collapse supports no claim of a learned faithful representation or an empirical phase transition at long lengths.

## 6. Fixed-clock byte prediction

### Corpus and controls

The corpus inspection log counts 12,490 rows of nested message histories across the 255 local parquet shards, with 11,436 training rows and 1,054 validation rows. The language JSON records the shard count and processed corpus statistics but omits the original row count. We kept only trimmed, nonempty visible user and assistant text, excluding reasoning, system and tool fields. There are 2,179 training and 201 validation trajectories with disjoint source hashes. After set deduplication we removed 34 cross-split message matches from validation. We also removed validation messages containing any 128-byte training anchor aligned at multiples of 128 within its message. Any contiguous 256-byte match inside two messages contains such an anchor. This check does not rule out shorter shared phrases, paraphrases or cross-boundary coincidences.

The remaining 7,219 and 619 messages are each sorted within split by content digest and joined by two newlines, yielding 5,011,000 and 363,502 bytes. This is a mixed conversation and technical corpus. We also evaluate the separate local WikiText-2 test stream of 1,290,546 bytes as supplied. Stream hashes are in the machine-readable record. The vocabulary is exactly 256 bytes with no fitted segmentation. At each context $L$ we partition the same held-out stream into nonoverlapping input blocks and score all next-byte labels, including the byte immediately after each block. Each context scores the same 362,496 validation and 1,290,240 external targets. These are longer-context tests on the same text. Context length changes both the available history and the points where positions restart. Perplexity is per byte, $2^{\mathrm{BPB}}$ for each run.

All arms use width 256, four blocks, four rotary causal heads per block, a gated feedforward of hidden width 640, separate input and output embeddings, and non-affine root-mean-square pre-normalization. The intervention acts on the residual after attention and before the feedforward sublayer, with 256 learned scalars per block. The control uses identity-initialized channel gains. Euler uses one rolling skew shift followed by root-mean-square normalization. The two orthogonal interventions use two fused matching passes with shift 1 or 4, zero initial angles, and no normalization inside the rotation path. Each arm has 3,146,752 trainable scalars. In particular these hybrids retain attention and rotary positions. A transport path preserves its input norm exactly in real arithmetic, while other residual layers can change it.

Each arm trains from a fresh initialization after six discarded warmup steps. The clock covers 120 seconds of synchronized updates with random slices of 32 sequences of 256 bytes. The final step may cross the deadline. Adaptive moments with decoupled weight decay 0.01 use gradient clipping at one, a 100-step linear ramp and a clock-based cosine multiplier declining from one to 0.1 on a peak rate of 0.001. Mixed precision uses bf16 for eligible operations, with single-precision residuals. Seed 42 uses control, Euler, connected, disconnected order and seed 43 reverses it. The fixed stream of random offsets matches the common prefix of training steps per seed. Faster arms get more data exposure. The validation pass starts after training. No validation-based selection was applied.

### A structural limit specific to the hybrid

The learned rotations in this language experiment are fixed across positions and examples once weights are fixed. This permits an exact change of coordinates. If physical residual $x=R y$ for orthogonal $R$, non-affine normalization obeys $n(R y)=R n(y)$ including its scalar stabilizer. Replace input projections $W$ by $W R$ and output projections $V$ by $R^\top V$. The internal query, key, value and gated activations agree, including positional rotations, and the residual sum remains in the same coordinates. At a transport $Q$ simply change the running frame to $Q R$. Absorb the final frame into the output head. Induction removes all fixed rotations without changing the real-arithmetic logits. Conversely zero angles recover the identity path.

Thus both matching topologies have the same function class here with unrestricted surrounding projections. The gain control contains the identity path too. A difference between matching arms can reflect optimization, rounding or the number of updates. A block obstruction for token-dependent recurrent transitions cannot force a text advantage under this parameterization. The additional normalization in the Euler arm and freely scaled baseline gains are separate interventions. The experiment cannot assign an observed loss gap uniquely to any one of them.

Mean bits per byte over the two seeds. Perplexity is the arithmetic mean of the two per-run perplexities at 256 on validation.

| Arm | Val 256 | Val 512 | Val 1024 | PPL 256 | External 256 | External 512 | External 1024 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Attention | 1.8213 | 3.3024 | 5.2304 | 3.534 | 4.0508 | 4.8494 | 5.9326 |
| Euler | 1.8097 | 3.1764 | 4.9209 | 3.506 | 3.8908 | 4.6318 | 5.6047 |
| Connected | 1.8088 | 3.2020 | 5.0277 | 3.503 | 4.0026 | 4.7265 | 5.6860 |
| Disconnected | 1.7999 | 3.1457 | 4.9186 | 3.482 | 3.9332 | 4.6606 | 5.6012 |

Per-run costs. One byte is one token. Power and energy efficiency refer to training. Evaluation energy includes both streams and all contexts.

| Arm | Seed | Steps | Train s | Bytes/s | Peak MiB | Val 256 | W | µJ/byte | Bytes/J | Wh train | Wh eval |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Attention | 42 | 6364 | 120.001 | 434445 | 481.4 | 1.8187 | 79.62 | 183.3 | 5457 | 2.654 | 0.086 |
| Attention | 43 | 6360 | 120.011 | 434135 | 481.4 | 1.8239 | 79.82 | 183.9 | 5439 | 2.661 | 0.086 |
| Euler | 42 | 5346 | 120.015 | 364907 | 545.5 | 1.8020 | 79.79 | 218.7 | 4573 | 2.660 | 0.105 |
| Euler | 43 | 5299 | 120.000 | 361744 | 545.5 | 1.8175 | 79.76 | 220.5 | 4535 | 2.659 | 0.105 |
| Connected | 42 | 6189 | 120.009 | 422469 | 449.4 | 1.8062 | 79.70 | 188.6 | 5301 | 2.657 | 0.088 |
| Connected | 43 | 6197 | 120.014 | 422998 | 449.4 | 1.8114 | 79.82 | 188.7 | 5299 | 2.661 | 0.088 |
| Disconnected | 42 | 5677 | 120.002 | 387543 | 449.4 | 1.7971 | 79.83 | 206.0 | 4855 | 2.661 | 0.096 |
| Disconnected | 43 | 5638 | 120.020 | 384823 | 449.4 | 1.8027 | 79.61 | 206.9 | 4834 | 2.654 | 0.096 |

Mean residual-to-embedding Frobenius norm ratio on the first 8,192 validation positions at context 256, after each full block.

| Arm | Block 1 | Block 2 | Block 3 | Block 4 |
| --- | ---: | ---: | ---: | ---: |
| Attention | 1.291 | 1.729 | 2.157 | 4.105 |
| Euler | 1.368 | 1.510 | 1.464 | 2.295 |
| Connected | 1.247 | 1.838 | 2.583 | 5.034 |
| Disconnected | 1.214 | 1.774 | 2.483 | 4.828 |

The connected hybrid improved validation BPB over attention by 0.0125, 0.1004 and 0.2028 at increasing contexts. It also used 2.8% more board energy per training byte and processed 2.7% fewer bytes per second. The disconnected arm achieved the best validation means at every length, beating connected by 0.0089, 0.0563 and 0.1090 BPB despite 8.6% fewer training bytes per second. At context 256 this ordering held in both seeds. On external prose, Euler had the lowest mean BPB at 256 and 512. The disconnected hybrid narrowly led at 1,024. All arms degraded substantially with longer contexts. The experiment does not establish robust extrapolation on prose.

Board draw clustered near 80 W, making energy per byte closely track inverse throughput. The final hidden-to-input ratio reached 5.03 for connected transport despite orthogonality inside the intervention. Large changes across whole residual blocks are compatible with local norm preservation. The paired seeds are too few for a precise population ranking. For instance the Euler runs differ by 0.4015 validation BPB at context 1,024, far exceeding the mean gap of 0.0022 between Euler and disconnected matching there.

## 7. Decisions, scope and reproducibility

| Gate | Result | Decisive observation |
|---|---|---|
| K1 · numerics and hardware | **Fail** | Numerical bounds passed. There was no width with a dense-linear win for matching. |
| K2 · both groups at both long lengths | **Fail** | Connected won the $S_5$ means but lost both $A_6$ comparisons. |
| K3 · all validation contexts | **Fail** | Disconnected matching scored lower BPB at all three lengths. |

The mathematical discontinuity at the block-size threshold is real. The training experiment shows strong short-word performance with a large loss of accuracy by 32-fold extrapolation. Parallelizing the solve helped against this serial implementation. The repeated activation transfers still cost more than a dense multiply on this device. In text, the structural change can be absorbed into a basis change, and the measured advantage over the attention control came with lower throughput. These results support a use for reversible, norm-preserving sparse maps where that invariant is required. They provide no general speed or language-quality advantage.

Peak allocated device memory across the recorded runs was 545.5 MiB. Each completed arm or benchmark block released all tracked allocations. The run harness logged 2 MiB of device memory in use after the final job. This device-wide reading is absent from the three GPU JSON files. Their memory figures measure peak live allocations and exclude context and driver reservations.

The exact suite, accelerator implementation, three experiment drivers and raw records accompany this text. The manifest covers the source, records, manuscript and executive receipt. Reproduction requires the same isolated CPU checks, an idle device with the stated capability, the guarded device environment, and the documented local shards and external stream. Run the language driver once per seed and the word driver for both groups. Training drivers preserve completed arm and seed records on resumption. Use a fresh output directory for a new replicate. Device timings, power and the number of updates in a fixed clock need not reproduce byte for byte.
