# What stability buys in a sequence layer

An unstable sequence layer can still predict the right sign. At 512 tokens and a step of 15/8, the largest one-sided state on the tracking task reached $7.26×10^{113}$. Its fitted decoder got 825 signs right out of 1,024. Looking only at those predictions would hide the instability.

With seven stages, a rotating bottleneck cost a barrier 1,440 extra ticks. On stochastic loads two slots per link recovered part of the lost time. One slot made the pipeline slower than the barrier.

## Evidence and scope

The operator map for collective synchronisation contains 160 verified statements. The names below identify the equations used here. The earlier studies *When does a fast signal help inference?* and *Loxo-Rel versus RoPE on retrieval* supply the damped wave recurrence, rotary score convention and rank obstruction for the unclipped spinor amplitudes.

**N0** covers those results, the time integrators, sparse routing, expansion of the inverse distance, credit limits and the statistical tests. **N1** is a provisional description of the specific pairing of a recurrent local head with streaming inverse-distance summaries and these tests. Priority is unassessed. No evidence here establishes a new general architecture.

The registration fixes all pairs within each setting and metric. Seeds 4100 through 4115 share inputs across arms. Development data use separate seeds. There are 45 state cells, 16 routing cells, eight feedback cells, 12 retrieval cells and three schedule cells. A cell holds all arms for one task, metric and setting.

The corresponding numbers of contrasts are 945, 240, 80, 660 and 63. Each difference is paired by seed. For $w$ wins and $l$ losses, drop ties, set $n=w+l$ and use $\min(1,2^{1-n}\sum_{j=0}^{\min(w,l)} {n\choose j})$. Sort all 1,988 probabilities together. Multiply each by the number still under consideration, take the running maximum and cap at one.

The five percent rule requires a positive mean and a corrected rejection against every required control. The smallest attainable adjusted value is $1988/32768=497/8192$. This design has no power to declare superiority at that level. None of the descriptions of higher scores below establishes a population advantage. A tie with a simpler method also vetoes a win.

The experiments use fixed operators and synthetic data. Only the state study fits supervised labels. The retrieval study fits positional filters to known offsets. Operation counts use scalar arithmetic, with a multiply and an addition counting separately. They exclude memory traffic, indexing, comparisons and fitting. All times below are integer simulation ticks.

## Operator map and rejection rules

Each implementation lives in `run_benchmarks.py`. The mathematical tests concern the stated hypotheses. The predictive tests use the separate statistical rule above.

|Transfer|Implementation|What rules out the proposed benefit|
|---|---|---|
|`AvianSync.leapfrog_damped_iff` and `AvianSync.explicit_friction_iff`|The centred inertial spin layer (CSL) uses `coeff` and `recurrent`|A nondecaying centred gap mode breaks the stability claim. Matching diagonal, undamped or rotary predictions defeat the general accuracy claim.|
|`AvianSync.complex_mode_stable_iff` and `AvianSync.union_knn_restores_spin`|The five-site routes in `routing_study`|Growth on the protected nonconstant modes defeats calibration. Require higher accuracy and accuracy per operation than the directed, union, dense and mean controls.|
|`AvianSync.delay_threshold` and `AvianSync.tauCrit_lower_bound`|The stale restoring value in `feedback`|Any error against synchronous output defeats strict fidelity. Compare against stale, undamped, fresh damped and replayed updates.|
|`AvianSync.green1_is_loxodromic` and `AvianSync.cluster_multipole_error`|The local state in `update_local` and far keys in `hierarchy` and `evaluate_blocks`|A tail violation defeats the approximation claim. Dominance by a dense head, window or table defeats the resource claim.|
|`AvianSync.rotating_delay_gap` and `AvianSync.wave_le_barrier`|The job times in `barrier` and `schedule`|Reject a bound violation, overflow or deadlock. Compare throughput at equal capacity, including the adaptive rule against fixed four.|

## 1. Centred inertial spin layer

### Transfer and control

`AvianSync.hamField_is_ism` and `AvianSync.planar_graph_reduction` give the planar heading and spin equations. The linear modal reduction in `AvianSync.telegrapher_mode` pairs angular displacement with its momentum. With unit inertia the reversible update has generator $S\,\mathrm{diag}(K,1)$ with $S=[[0,1],[-1,0]]$. It exchanges kinetic and potential energy.

This is the linear tangent dynamics of the Lie-Poisson system. It drops the finite-angle sine interaction. The code eliminates the staggered spin $s$ using $v-u=hs$, where $u,v$ are successive displacements and $h$ is the step. With $b=ηh$, $x=h²K$ and normalised input $U$, the update is

$$
w=A v + B u+U,\qquad (A,B)=((2-x)/(1+b/2),(b/2-1)/(1+b/2)).
$$

`Transfer.spin_elimination` derives it with $U=h²f/(1+b/2)$. The benchmark holds $U$ fixed across filters. `AvianSync.leapfrog_damped_iff` and `AvianSync.explicit_friction_iff` give strict decay for $0<x<4$ and $0<x<4-2b$ respectively at positive friction. The second pair of coefficients is $(2-b-x,b-1)$.

Forward Euler applied to both first-order equations gives the distinct companion coefficients $(2-b,b-1-x)$. The benchmark includes that recurrence separately. The undamped and weak controls use centred updates with $η=0$ and $0.025$. At zero friction the upper endpoint can grow even with unit root modulus, as in `AvianSync.leapfrog_endpoint_growth`.

The six frequencies are $1/8,1/4,3/8,1/2,3/4,1$ with $K$ their squares. `AvianSync.optimal_damping_attained` sets $η=2\sqrt{K_{min}}=1/4$ for the continuous worst-case rate. The accuracy tests separately probe that choice. At $b=1,x=7/2$ the one-sided root $-5/2$ and the centred margins give the rational witness.

Each recurrence stores twelve scalars and twelve fixed transition coefficients and fits twelve readout weights. Every pair costs two multiplies and two adds per token. The diagonal control updates two independent states as $A v+U,B u+U$. Every arm pays 24 arithmetic operations per token plus 23 for the final dot product. This counts the undamped multiplication by minus one.

Diagonal poles come from three grids including signed poles and the two tracking rates. The external rotary control has twelve softmax averages with scores $4\cos((d-r)f)$ for $r=0,5,17$ and $f=0.025,0.1,0.41,1$. It uses the same readout with a full history. It sits outside the matched recurrent budget.

### Tasks and decisions

At each length and step, ridge regression fits signs on 160 streams. Another 80 select the penalty and diagonal grid by squared loss. Columns are scaled by their training norms. Each test seed supplies 64 fresh streams. Lengths are 32, 128 and 512. Steps are 0.5, 1.25 and 1.875. Fitting repeats at each length.

Phase asks for the clean sign four steps ahead from three noisy sinusoidal components with varying frequencies and phases. Independent Gaussian inputs supply the signs five and seventeen steps back. Tracking asks for the sign of the fast sum minus 0.35 times the slow sum, with retention 0.6 and 0.97. Last write asks for the most recent nonzero sign in a sparse stream.

At $h=15/8$ the fastest mode has $x=225/64$ and $4-2b=49/16$. The one-sided polynomial is negative at minus one, hence has a root below minus one. Starting from 0 and 1, after 512 unforced updates the exact magnitude exceeds $10^{112}$ while the centred magnitude is below $10^{-45}$. The maximum root moduli across modes are about 1.6654 and 0.8101.

Each cell below counts correct signs out of 1,024 at that step. The final five rows use 512 tokens.

|Length and task|Centred|One-sided|Diagonal|Undamped|Weak|Forward|RoPE|
|---|---:|---:|---:|---:|---:|---:|---:|
|32, offset 5|932|833|890|687|765|663|746|
|128, offset 5|941|845|864|544|687|670|623|
|512, offset 5|929|820|888|566|720|638|553|
|512, offset 17|636|600|597|564|648|479|530|
|512, phase|673|696|711|612|694|575|584|
|512, tracking|857|825|968|532|627|780|676|
|512, last write|1005|865|929|480|596|777|650|

The stability separation holds. The accuracy claim fails. Phase favoured the one-sided update even in the gap. At step 1.25 and length 512, centred scored 761 on offset 5 against 782 one-sided and 888 diagonal. The last-write counts there were 998, 996 and 929. Norm scaling can downweight explosive modes. It cannot make those modes safe to run indefinitely.

## 2. Frozen directed routes over a prefix

`AvianSync.flock5_table` supplies five points and two nearest neighbours per site. The operator applies the graph Laplacian to five scalar values already available at query time. Directed prefix mixing may look both ways within the prefix. A strictly lower triangular route has a triangular Laplacian with real eigenvalues and cannot supply this complex pair.

`AvianSync.directed_knn_complex_eigenvalue` gives the pair through $r(r+1)^2=1$ with $0<r<1$. Its real part is $P=3+r/2$ and the squared imaginary part is $Q²=(3r²+4r)/4$. The remaining Laplacian eigenvalues are $0,2,2-r$. The constant mode is neutral.

For unit stiffness and inertia, `AvianSync.complex_mode_stable_iff` requires $Q²<η²P$. The continuous critical value lies in $(0.44079,0.44080)$. In the centred update set $p=h²P,q=h²Q,a=ηh/2$. The polynomial is $(1+a)z²-(2-p-iq)z+1-a$. On the unit circle, $2-p=2\cos θ$ and $-q=2a\sin θ$.

The sufficient discrete condition is $q²<a²p(4-p)$. At $h=1/2$ the corresponding threshold lies in $(0.49345,0.49346)$. A continuous margin of 1% leaves the sampled mode unstable. The calibrated arm uses 1.25 times the discrete threshold, about 0.616824. The oracle brackets both values rationally and tests root signs around equality.

`AvianSync.spin_conservation_iff_symmetric` and `AvianSync.union_knn_restores_spin` motivate using unnormalised union edges. They cancel pair torque for unit headings. The discrete energy identity in `Transfer.mode_energy_drift` isolates the skew work and the negative damping term. Connectivity and decay of the constant mode require separate checks.

Each seed supplies 256 independent Gaussian prefixes. Displacement starts at the input with zero initial velocity. The query reads the last site after each depth. The targets are the sign of the mean and the sign of the first site. Dense causal attention repeatedly applies a lower triangular row softmax of negative squared point distance divided by eight.

The table lists consensus and source hits, each out of 4,096. The mean control directly computes one of the targets.

|Depth|Directed|Calibrated|Union|Dense|Mean|Continuous plus 1%|
|---|---:|---:|---:|---:|---:|---:|
|8|2536 / 2429|3320 / 2621|2845 / 2822|2663 / 3992|4096 / 2601|3115 / 2570|
|16|2206 / 2873|3267 / 3002|3023 / 2352|2610 / 4083|4096 / 2601|2956 / 3057|
|32|2047 / 1772|3768 / 2907|3051 / 2816|2601 / 4096|4096 / 2601|3160 / 2615|
|64|1969 / 2866|3638 / 2927|2800 / 2237|2601 / 4096|4096 / 2601|2681 / 3368|

With fixed coefficients, a sparse row costs degree plus four operations. Directed depth costs 30, union 34 and dense 25 per layer. The mean costs five once. At depth 64 calibrated consensus accuracy per operation was $3638/(4096·1920)$ versus $2601/(4096·1600)$ dense. For source retrieval dense reached $1/1600$. The joint accuracy and efficiency gate fails.

## 3. Delayed feedback

`AvianSync.delay_threshold`, `AvianSync.delay_crossing` and `AvianSync.tauCrit_lower_bound` apply when delay affects the entire restoring force. For $χ=1$, $ω_c^4+η²ω_c²=K²$ and $τ_c=\arctan(η/ω_c)/ω_c$. A delay below $η/K$ suffices. At $η=0$ every positive delay destabilises the mode by `AvianSync.undamped_delay_unstable`.

At $K=15,η=4$, the imaginary root is $3i$ at $\arctan(4/3)/3$. The sine and cosine there are $4/5$ and $3/5$ at the crossing phase. For the experimental $K=4/25,η=1/10$, bisection and alternating arctangent bounds place $τ_c$ between 0.631488627830684 and 0.631488627830685. Numerical root continuation checks the crossing at factors 0.99, 1 and 1.01.

The sampled cache supplies $x_{t-d}$ in
$$
(1+η/2)x_{t+1}=2x_t-(1-η/2)x_{t-1}-Kx_{t-d}+u_t.
$$

The characteristic polynomial is $(1+η/2)z^{d+1}-2z^d+(1-η/2)z^{d-1}+K$ for $d≥1$. Exact Schur recursion tests the sampled roots separately. Lag one crosses at $η=K$ here. All four stale and undamped cases fail strict stability. All four choices $η=Kd+0.1$ pass. These sampled results apply to the tested parameters.

The synchronous reference uses $d=0,η=0.1$. Each of 16 sequences has 512 steps of sinusoidal drive plus Gaussian noise. Agreement counts cover the last 256 signs. Fresh safe uses the higher damping with no delay. The predictor advances a delayed checkpoint through the known intervening drives to recover the current restoring value.

|Lag|Stale|Safe|Replay|Undamped|Fresh safe|Safe mean squared error|Extra replay steps per sequence|
|---|---:|---:|---:|---:|---:|---:|---:|
|1|2157|3845|4096|1965|3533|0.01112|511|
|2|1929|3370|4096|2168|3277|0.08734|1021|
|4|2060|2962|4096|2098|3005|0.21899|2038|
|8|1596|2131|4096|2257|2745|0.41020|4060|

Strict fidelity fails for the calibrated stale update at every lag. Replay gives zero error at the expense of repeated work. This experiment assumes known inputs and a deterministic transition. It measures a scalar delayed feedback channel. It gives no guarantee for speculative token acceptance or for a cache containing unknown future inputs.

## 4. Local transport and far-field summaries

### Which kernel travels

`AvianSync.green1_ratio`, `AvianSync.transfer_add` and `AvianSync.green1_is_loxodromic` give $z^d$ on an ordered ray with $z=\exp(-κ+ik)$. With a one-hot value $V_t$, the query state advances by $S_{t+1}=z(S_t+V_t)$. Each complex coordinate uses two real scalars. This recurrence carries the linear kernel exactly in exact arithmetic. Softmax of its individual scores still needs separate treatment.

`AvianSync.green3_full_rank` rules out exact fixed-dimensional linear transport for the spherical kernel at arbitrary size. The earlier spinor study gives a separate unbounded Hankel rank obstruction for the unclipped Hopf amplitudes. Both restrict exact linear states. Neither rules out a finite table for a finite task.

The long head uses the unscreened $1/d$ interaction. For a block starting at $s$ with width $m$, query position $n$ and $R=n-s$, store $M_i=\sum_{j=0}^{m-1} V_{s+j}j^i$ separately for each key. The score vector for that block is $\sum_{i=0}^p M_i/R^{i+1}$. The first token has its own marker key.

A new token enters as a singleton. On a third block of the same width, merge the older two. Shift the right moments by $\sum_{j=0}^i {i\choose j}m^{i-j}M_j$ and add them to the left. The lower levels contain at least $m-1$ newer tokens, hence $R≥2m-1$ and $ρ=(m-1)/R<1/2$. The oracle checks the partitions and moment translations directly.

`AvianSync.cluster_multipole_error` bounds each coordinate error by $(\sum |V|/R)ρ^{p+1}/(1-ρ)$. The sum of block bounds covers the full additive score. The aligned endpoint attains the geometric factor. The factor does not bound error relative to a cancelling signed output. It gives no classification guarantee and does not cover the screened spherical kernel or the spinor kernel.

There are at most two live blocks per binary level. With $B$ blocks the reserved cache is $128+B(2+72(p+1))$ scalars. The 128 come from two heads, four frequencies, eight values and two real coordinates. A block has two indices and nine keys times eight values per degree. This gives $O(p\log L)$ space for fixed channels and positive order.

### Tests and controls

Each of 16 seeds supplies 128 examples per length. The last position asks for offset 2 or 5 and the marked first value. Joint success requires both. A separate query asks for the most recent value of a key sampled from the interior tokens. Keys and values each have eight ordinary classes. Repeated keys make simple averaging unreliable.

The four-head controls keep the prior rotary score rules with a simpler decoder. Here the four angular frequencies are $1,0.1,0.01,0.001$. The two local heads fit unit impulses by ridge regression on lags 1 through 23. A score uses the sine and cosine coordinates at the relative lag, scaled by 14. Changing the sign of the sine coefficient converts between the two rotation conventions.

The two content heads use a key match times $14\cos(0.001d)$. Each softmax head votes for values. Pure loxo-rel multiplies scores by $\exp(-κd)$ at rates $1/4,1/8,1/16,1/32$. Hybrid loxo-rel sets the last two rates to zero. RoPE uses zero rates throughout. RoPE with ALiBi subtracts lag times $1/4,1/16,1/64,1/256$ respectively.

The window keeps the first token and the last eight. The recurrent operator uses the damped local filters as linear votes and the two inverse-distance queries as separate outputs. Direct sums isolate truncation error. Order zero keeps only total mass. A five-value ring and a last-value entry for each of nine keys form the task-specific table.

Each entry below counts exact hits out of 2,048. All four tasks at a length share the same contexts. P denotes the expansion order.

|Length|Task|RoPE|ALiBi|Pure|Hybrid|Window|P0|P1|P2|P4|Direct|Table|
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
|24|offset|1051|1078|2048|2048|1083|1675|1675|1675|1675|1675|2048|
|24|first|2048|2048|2048|2048|2048|2048|2048|2048|2048|2048|2048|
|24|joint|1051|1078|2048|2048|1083|1675|1675|1675|1675|1675|2048|
|24|recall|1587|1603|2041|1587|1626|1816|1938|1941|1946|1946|2048|
|144|offset|253|255|2048|2048|262|1580|1580|1580|1580|1580|2048|
|144|first|2048|2048|384|2048|2048|2048|2048|2048|2048|2048|2048|
|144|joint|253|255|384|2048|262|1580|1580|1580|1580|1580|2048|
|144|recall|579|634|2033|579|1442|1703|1765|1772|1774|1776|2048|
|256|offset|264|244|2048|2048|246|1587|1587|1587|1587|1587|2048|
|256|first|2048|2048|350|2048|2048|2048|2048|2048|2048|2048|2048|
|256|joint|264|244|350|2048|246|1587|1587|1587|1587|1587|2048|
|256|recall|512|635|2036|512|1434|1725|1786|1788|1785|1781|2048|

### Resource frontier

The table reports peak persistent slots and mean arithmetic operations per context, rounded to the nearest operation. The prefix length is $n=L-1$. Dense and window caches store integer key and value codes. All arms use fixed positional coefficients. Shared coefficient tables and transient workspace are excluded. The budgets describe logical storage. Interpreter memory varies.

|Method|24 slots / ops|144 slots / ops|256 slots / ops|
|---|---:|---:|---:|
|Each dense control|46 / 648|286 / 4008|510 / 7144|
|Window with sink|18 / 256|18 / 256|18 / 256|
|Order 0|646 / 9453|1016 / 56896|1164 / 101167|
|Order 1|1150 / 9699|1880 / 58158|2172 / 103533|
|Order 2|1654 / 10003|2744 / 60092|3180 / 107305|
|Order 4|2662 / 10782|4472 / 65972|5196 / 119068|
|Direct inverse distance|174 / 9273|414 / 56343|638 / 100275|
|Last-value table|14 / 0|14 / 0|14 / 0|

These counts include every head for a single final query. The accounting charges each exponential or division as one operation. A dense query over $m$ codes costs $4(7m-1)+8$ including the sum of the local votes. The table performs indexed reads and writes with zero floating arithmetic. Comparing these counts cannot establish wall time.

The recurrent cost is $392n+248$ for the local part. Add $(p+1)^2$ per occupied right column translated and $16B(2p+2)$ for two queries over the final blocks. The implementation shares lower moments across orders. Counts price each order on its own with fixed shifts. They mix integer moment arithmetic with floating operations at unit cost.

A method is on the frontier if no other method matches or improves every coordinate with at least one strict improvement. The table alone survives across all tasks and lengths. Excluding that specialised solution, the window survives everywhere. Pure and hybrid join it on offset, pure joins on recall, and hybrid joins on joint retrieval with pure also present at 24.

No tested hierarchy reaches the frontier. At 256, order two got seven more recall hits than direct sums. A smaller kernel error can change the winning class in either direction. The storage and arithmetic penalties remain even when recall beats the undamped rotary control. Logarithmic growth alone does not imply a saving at these lengths.

## 5. Decode pipeline

`AvianSync.wave_le_barrier` uses the recurrence $W(i,k)=T(i,k)+\max(W(i-1,k),W(i,k-1))$, with missing predecessors at zero. The barrier instead pays the largest duration on each diagonal $i+k$. Each job processes one microbatch at one stage. All batches are ready at the input. This is a flow shop with no inter-batch sampling dependency.

For `AvianSync.rotating_delay_gap`, the slow stage on batch $k$ is $k\bmod M$. Each slow diagonal is $k+(k\bmod M)$. For odd $M$ these are distinct. On a finite rectangle the barrier therefore pays $Mq$ premiums of $b-a$. The path bound allows at most $M-1+q$ premiums. This finite count even leaves one extra premium beyond the requested floor.

At $q=16,a=3,b=19$, the following are exact ticks. The floor $(b-a)((M-1)q-M)$ applies to the unrestricted column.

|Stages|Barrier|Unrestricted|Saving|Floor|Credit 1|Credit 2|Credit 4|Credit 8|
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
|3|918|438|480|464|819|678|438|438|
|5|1532|572|960|944|1289|812|722|572|
|7|2146|706|1440|1424|1759|1186|856|706|

At four stages the saving is 240 ticks, below the odd formula's 704. With constant durations a barrier that always budgets the slowest stage can have a fixed fill and drain difference. A uniform job time gives zero difference.

### Credit and backpressure

Reserve a link slot at producer start and release it on consumer completion. Credit $c$ adds a dependency on $(i+1,k-c)$ when that job exists. The rank $kM+i$ strictly decreases along every dependency. Thus every nonempty set of pending jobs has a runnable member once earlier jobs finish. The oldest required release caps the active count at $c$ on admission.

`Transfer.two_credits` proves that at two or more credits the barrier is a feasible schedule because the release dependency lies on an earlier diagonal. With one credit it can lie on the same diagonal. The adaptive policy uses two credits after a local job of at least 20 ticks and four otherwise. It can pause admissions until the smaller limit is met. Existing reservations remain valid.

For each stage and batch, 32 tokens route to four experts. With probability 0.2 the hot expert is redrawn. The probability of starting a burst is 0.09 and of continuing it is 0.65. The routing probability assigned directly to the hot expert is 0.12 or 0.65, with remaining draws uniform. Duration is four plus maximum load plus 24 ticks for an independent miss of probability 0.035.

The following totals pool the same 16 traces per stage count. Each trace has $16M$ batches. Fixed capacity costs $c(M-1)$ slots. Throughput for a row is $256M$ divided by the entry. Every credit from one through eight is on this pooled frontier. Larger limits give the same makespan as eight.

|Stages|Barrier|1|2|3|4|5|6|7|8 and free|Adaptive|
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
|3|19771|32401|19389|17958|17519|17302|17191|17162|17159|18324|
|5|36585|59112|34604|31048|29971|29525|29446|29415|29409|32233|
|7|55522|86015|49965|44560|42703|41961|41648|41537|41506|46610|

The unrestricted speedups were 1.1522, 1.2440 and 1.3377 times the barrier rate. At two credits they were 1.0197, 1.0572 and 1.1112. The adaptive rule lost to fixed four at the same capacity. Its performance claim fails. The exact bound and absence of deadlock survive. The stochastic comparison supplies no hardware timing or general throughput guarantee.

## Paired comparisons

Each difference below is a mean of 16 paired differences. Positive values favour the first arm. The columns count wins, ties and losses. The ledger preserves the differences for every individual seed and the exact probabilities for every pair.

|Setting and pair|Difference|W / T / L|Raw probability|Holm|
|---|---:|---:|---:|---:|
|512, gap, offset 5, centred against one-sided|109/1024|16 / 0 / 0|1/32768|497/8192|
|Same query, centred against diagonal|41/1024|11 / 4 / 1|13/2048|1|
|Same length and step, tracking, centred against diagonal|−111/1024|1 / 0 / 15|17/32768|7871/16384|
|Depth 64, consensus per operation, calibrated against dense|323/4915200|16 / 0 / 0|1/32768|497/8192|
|Lag 8, safe against replay|−1965/4096|0 / 0 / 16|1/32768|497/8192|
|Length 256, recall, order 2 against direct|7/2048|8 / 4 / 4|397/1024|1|

## Verification boundaries

The 37 proofs in `SequenceTransfer.lean` use rational coordinates and integer ticks. The stability margins reduce homogeneous Jury inequalities. The complex result bounds the norm of any rational root satisfying the two component equations. The broader complex and continuous statements come from the original map. The delay proof here covers the rational safe budget.

The local convolution proof handles an arbitrary rational complex multiplier. The cluster proof handles signed rational weights with a magnitude budget. Cache capacity assumes at most two blocks per level. The proofs do not certify the interpreter, real-valued transcendental evaluation, fitted weights or classification rates.

The oracle checks rational inequalities, sampled polynomials and finite examples. It also compares numerical roots and convolution values at stated tolerances, replays events in time order and enumerates possible sign strings. It recomputes all paired contrasts and adjustments from saved seed scores. The two replay logs record separate proof and experiment checks.
