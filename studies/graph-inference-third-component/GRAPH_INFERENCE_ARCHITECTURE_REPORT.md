# What does the third component compute?

A graph program beside a frozen Transformer solved the structured tests. Removing the Transformer left every one of those answers intact. Removing the graph's direct route to the answer brought the frozen system back towards chance.

I wanted to know whether a third component could supply a missing operation. It can in this experiment. The stronger claim requires evidence that the Transformer uses the supplied operation to solve something neither part solves alone. The nine-coefficient program control rules out that interpretation here.

[Explore the costs](pareto.html) or inspect [all 345 points](pareto.csv). Each plotted arm has 1,561 parameters. The independent program is outside that budget. These are binary synthetic tasks with known grammars. No sentence generation or large pretrained checkpoint enters the experiment.

## What survived

The following gates are retrospective engineering decisions. They describe these trials. The sign tests below give no statistically confirmed ranking.

A structured column passes at 90% or higher in each of the three budget panels. A general replacement or attachment also has to stay within two percentage points of the better dense control on noisy mixing in every panel. SURVIVED means all conditions hold. PARTIAL means at least one structured column passes. FALSIFIED means none passes. The dense controls face the same generalisation test.

|Paradigm and arm|Verdict|What sets the limit|
|---|---|---|
|I, greedy merges|FALSIFIED|Best structured result was 450/768.|
|I, bytes|FALSIFIED|Changing the input units did not solve the tasks.|
|II, quotient and signed Cayley routing|PARTIAL|Perfect on structure. It lost 19 answers to bytes on the lower work budget.|
|II, edge flow and minimum cost|SURVIVED|Perfect on structure. Its largest control deficit was 15/768, just under two points.|
|IIIa, relational memory|PARTIAL|Arithmetic and both recall lengths passed. Edge records alone missed frustration.|
|IIIb, cycle processor|PARTIAL|Only signed cycles passed.|
|IIIc, frozen combined bridge|PARTIAL|All structured tests passed. Its largest control deficit was 24/768.|
|IIIc, hidden state alone|FALSIFIED|No structured result reached 60%.|

At the paradigm level I is FALSIFIED for this training regime. II SURVIVED through one arm. III is PARTIAL. Frozen compatibility SURVIVED the narrower requirement of unchanged weights and a gain on the structured tasks. The claim that the combination beats the graph program on those tasks is FALSIFIED. A universal replacement claim remains untested.

The two-point tolerance matters. With a one-point tolerance the surviving replacement also drops to PARTIAL. The original proposals about perplexity, speed at 4,096 sites and a separate frozen operator study need different experiments. None earns a pass from this race.

## The comparison

A seed selects the tasks, the training order and one initial bank of weights. Seeds 101 through 108 each supply 96 held-out examples per column. Every arm gets identical strings and labels within each seed. The encoders receive only a task identifier and strings. The identifier selects a handwritten parser for graph arms. All arms get a separate fitted output for each task and length condition.

The table gives exact hits out of 768 at equal floating-point cost. The program is a diagnostic. The last row shows how far a purpose-built algorithm gets with no neural backbone.

|Index and arm|T1|T2|T3 ×2|T3 ×4|T4|
|---|---:|---:|---:|---:|---:|
|0 `I_bpe_rope_tf`|375|450|375|393|385|
|1 `I_byte_rope_tf`|395|392|388|392|399|
|2 `II_qdag_kron_sheaf_exp`|768|768|768|768|390|
|3 `II_hodge_tropical_braid`|768|768|768|768|384|
|4 `IIIa_tf_plus_egraph_mem`|768|444|768|768|386|
|5 `IIIb_tf_plus_sheaf_coproc`|380|768|372|392|371|
|6 `IIIc_frozen_tf_plus_graph_bridge`|768|768|768|768|375|
|19 IIIc through the hidden state only|395|436|390|403|378|
|20 II Cayley through the graph states only|384|416|516|399|378|
|21 II flow through the graph states only|398|644|723|394|385|
|23 Program alone, unmatched|768|768|768|768|356|

The flow engine without the direct output still got 723 cases right at twice the training record count. At four times the count it got 394. That loss matters more for a memory architecture than its short-range result. The two length conditions use distinct samples and separately fitted heads.

### Data and what the program knows

**T1.** Two names bind digits from 0 through 4. Let $B=(a\ p\ b)$ with $p$ sampled from addition and multiplication. The training expression is $((B\ q\ B)\ r\ a)$ with independently drawn operators. Testing adds $B$ to the entire expression, changes the name alphabet and inserts spaces. The label asks if the final residue modulo five is one or four. This is a predicate on evaluation.

The parser interns equal constants and operator nodes with sorted child identifiers. It evaluates each distinct node once modulo five, then supplies a scaled one-hot residue. The fitted head learns the accepting set. This is a small quotient by equality and commutation. It has no general equality saturation or search over rewrites.

The 768 test expressions used 4,450 distinct nodes summed over examples, against 6,144 emitted records without sharing. The fixed compute array still has 64 slots. Fewer distinct records give no automatic runtime saving.

Removing spaces changed the greedy cut set in 677 strings after projecting cuts back to nonspace positions. Renaming the compact forms to two training names changed zero cut sets. Both edits preserved every interned key, emitted identifier and readout. The original test bundles edits with extra arithmetic, so it cannot isolate the effect of spacing on accuracy.

**T2.** A semicolon separates signed cycles. Training has one triangle and one four-cycle. Testing has three triangles and a five-cycle. A balanced example has positive product on each cycle. Swapping opposite signs in one column between two cycles makes both frustrated. All 384 held-out pairs preserve signed column counts and every edge magnitude. The raw strings expose the signs.

Each signed edge transports a scalar by $+1$ or $-1$. The face channel sums one minus the product around each loop. The product on a triangle is the three-way term. The longer loop uses the same composition rule. A separate minimum-cost implementation tracks how many sign flips would return the running product to positive. Both supply a sufficient statistic for the label.

**T3.** Each shuffled chain contains two variable links and one digit binding. Given the start name, return its terminal bit. The number of records grows from six to twelve or twenty-four. Including separators and the query, raw input lengths are 19, 37 and 73 bytes. The exact factors apply to records. The lookup depth stays at three.

The workspace updates a name table. The first link supplies a scalar identifier. The coarse channel traces the bindings, eliminates the unit edges in series and connects the terminal sign to the query against a shunt of conductance $1/4$. With three edges it returns $\pm4/7$. Identifying the terminal already does the lookup. A direct terminal read could replace the electrical calculation.

**T4.** Each key and query has six independent signs. Values are random signs. Training has five records and testing has nine. The target is the sign of $\sum_i v_i k_i^\top q+\epsilon$ with Gaussian noise of standard deviation two. Sampling balances the two labels for every task. There were 78 zero clean margins among 768 test cases.

The graph receives local sums and, depending on the arm, conductance or squared sums. It has no routine for the query-key products. This tests interference on a signal outside the supplied rules. It supplies no proof of large treewidth. The six-dimensional statistic itself permits a compact linear implementation. Neither dense baseline learnt it reliably.

No test string occurs in its seed's pretraining or fitting split for that task. Sampling permits repeats within splits and between the two training stages. The paired cycle construction also induces dependence within a seed.

## Where the operations live

### The shared bank

The byte vocabulary assigns one code to each used ASCII symbol. Eighteen extra codes hold successively learned pair merges. Each pass counts adjacent pairs over the pretraining strings and greedily replaces the most frequent pair from left to right. First occurrence breaks ties. Both dense arms use the same vocabulary capacity.

The bank contains a $64\times8$ embedding, two causal Transformer blocks and a scalar readout. Each block has one rotary attention head, root mean square normalisation, four square maps and a width-16 tanh feedforward network. The final position reads the prefix. Padding is masked as a key. Its query states still enter the final mean, so batch width can affect accuracy.

Each seed pretrains on 64 examples per column, 320 in total, for four epochs of 16-example batches. The two encodings alternate. All weights receive gradients from half mean squared error with learning rate .012. This is supervised pretraining on the same task families. It is a considerably easier transfer setting than attaching to an unrelated language model.

The bank has $64(8)+2(8\cdot8^2)+8=1544$ coefficients. Each arm freezes them and fits 17 residual coefficients on 96 fresh examples by ridge regression with unit penalty, including the intercept. Equal budgets count stored numerical parameters. Conditional code, fixed generators and merge rules are separate algorithmic knowledge. Each matched trial pays the same pretraining bill even when it reuses the bank.

The SHA-256 input concatenates all bank arrays in fixed list order as little-endian binary64 values. Writes are disabled after training. The initial and trained digests differ in all seeds. The trained and final digests agree in all seeds, with a comparison after each task and panel. The oracle regenerates the weights. Freezing here permits a newly fitted bridge readout.

### Two replacements

**II, Cayley.** A stream of typed records populates the quotient. Each block reuses four square maps for local and routed fields and two rectangular maps for the feedforward step. It has no dense attention or pair merges at inference. The graph input reuses the learned embedding. The last vertex receives the workspace vector in each block.

The routing group is $\mathbb F_2^6$. The eight neighbours of $x$ are $x$ xor each of $1,2,4,8,16,32,3,60$. The six basis vectors ensure connectivity. The character indexed by $u$ has eigenvalue $\sum_s(-1)^{u\cdot s}$. Enumeration gives 8 on constants and only $-4,0,4$ otherwise. Since $4^2<4(8-1)$ this graph meets the Ramanujan bound. It certifies one graph size.

A signed neighbourhood mean uses transport $s_i s_j I_8$. That connection is flat by construction. Frustration comes from the separate signed input cycles. The discrete wave update adds $.25(P_s-I)x$ and, after the first block, $.4(x-x_{\rm prev})$ to the learned residual. The second term retains velocity. Neither stability over arbitrary depth nor a physical propagation speed follows.

**II, flow.** The other engine routes a projected field on 21 disjoint oriented triangles and a spare site. For three edge vectors $e$, their mean $c$ is the circulation component. The differences $e-c$ sum to zero and form a gradient on the triangle. The model differences neighbouring gradient edges and sends $.25c$ into a separate vertex channel.

The minimum-cost channel relaxes the two possible cycle parities on T2. On T3 it propagates distances to terminals 0 and 1 for three synchronous rounds. Both replacements reuse the quotient arithmetic and series reduction. On T1 the additional coarse signal is a weighted average of the two source digits along branches whose lengths count name occurrences.

For both replacements, the arrays retain the most recent record modulo 64 on overflow. T4 emits 69 records, so five are overwritten. The aggregate statistics still use all 69. The routing graph and the edge triangles are fixed compute layouts. They need not coincide with the data graph.

### Attachments

IIIa maintains constants, operator keys, reference records and name updates. IIIb carries the sign transports and loop products. IIIc combines the two paths. Each parses a full supplied prefix and adds an eight-coordinate vector to the query after the first block. Its components are the hyperbolic tangent of the workspace plus the mean of the auxiliary embeddings, signed where enabled.

This workspace can sit beside the stored keys and values because the first block's prefix is unchanged. The implementation evaluates batches of complete prefixes. It does not benchmark incremental cache updates, unbounded streaming, a general parser or concurrent execution.

Let $s$ be the workspace vector, zero for the baselines. The final score takes a quarter of the original last-position logit plus a fitted linear function of the refined mean, $s+.05\tanh(x_{\rm last})$ and a constant. The second input lets the solver speak directly. Arms 19 through 21 remove $s$ there and retain the internal injections. The program control fits only $s$ and an intercept.


## What earned the computation?

Each removal reallocates the saved cost within the same envelope. The following cells are exact hits at the lower total work level. The verdict column uses all three panels and the same gates as the main table. Index 9 reproduces IIIa. Index 17 reproduces IIIb. They are intentional overlaps and stay in the correction family.

|Index and intervention|T1|T2|2×|4×|T4|Verdict|
|---|---:|---:|---:|---:|---:|---|
|2 Full Cayley|768|768|768|768|388|PARTIAL|
|11 Remove wave|768|768|768|768|379|PARTIAL|
|12 Remove faces|768|382|768|768|376|PARTIAL|
|13 Remove wave and faces|768|372|768|768|384|PARTIAL|
|14 Use a ring|768|768|768|758|398|PARTIAL|
|20 Remove direct read|384|417|511|388|378|FALSIFIED|
|3 Full flow|768|768|768|768|396|SURVIVED|
|15 Remove edge projection|768|768|768|768|391|PARTIAL|
|16 Remove minimum cost|768|507|768|768|396|PARTIAL|
|22 Remove both|768|515|768|768|391|PARTIAL|
|21 Remove direct read|398|659|730|405|392|PARTIAL|
|6 Full frozen bridge|768|768|768|768|387|PARTIAL|
|7 Remove series reduction|768|768|386|392|398|PARTIAL|
|8 Remove quotient|395|768|430|405|394|PARTIAL|
|9 Remove signed channel|768|437|768|768|390|PARTIAL|
|10 Remove series and signs|768|437|385|395|400|PARTIAL|
|17 Remove series and quotient|374|768|376|399|394|PARTIAL|
|18 Remove quotient and signs|395|437|441|406|386|FALSIFIED|
|19 Remove direct read|412|440|395|411|402|FALSIFIED|

Here a signed-channel removal in III deletes both the signed embedding weights and the loop statistic. In II the Cayley transport still operates without the explicit face term. The ring control changes degree and route length. These interventions cannot identify the causal effect of spectral expansion alone.

For a pair of components, define the interaction in hits as full minus each single removal plus the double removal. The quotient and series channels give $768-386-430+376=328$ on twice-length binding and $768-392-405+399=370$ at four times. This interaction is built into the algorithm. Without alias resolution, the coarse channel sees only the final adjacent token.

On signed cycles the wave and face interaction is $768-768-382+372=-10$. The flow and minimum-cost interaction is $768-768-507+515=8$. The flow projection reduced hits from 515 to 507 without minimum cost. Removing series reduction improved the frozen bridge on T4 from 387 to 398 while destroying long recall. These are descriptive differences, including possible interference from the reallocated budget.

I would keep the typed store and cycle check for these grammars. Neither the wave nor the flow projection earned a structured gain on top of the direct read. The program alone also makes a simpler test than further tuning the route. To establish complementarity, withhold some information needed for the answer from each channel and test the combination against both channels separately.

## Budgets, latency and storage

An arithmetic operation is one scalar add, subtract, multiply, divide, square root, exponential, hyperbolic tangent, sine or cosine. A length-$k$ dot costs $2k-1$. A mean costs $k$. The figures count the stated algorithms, including operations on padded and masked positions. They do not describe hardware instructions, fused operations or the internal implementation of elementary functions.

Other operations use a logical ledger. It prices byte conversion, adjacent pair tests and emissions, dictionary accesses, stack actions, finite-state operations, mask work, comparisons, route generation and indexed gathers. Each charged event costs one. For instance a pair comparison and a vector gather each cost one regardless of the number of machine instructions.

The graph counters in `Workspace` specify the event convention per branch. A character scan costs one per character. An interned node can take a probe, insertion and two field writes. Folding a record costs three events. An integer residue calculation charges the arithmetic and table write. This ledger abstracts string splitting, allocation, interpreter control, address calculations, bulk copies and loop indexing.

A dense block at $b$ examples, $n$ positions, width $d$ charges $bn$ times the expression below. Rotary tables add $3nd/2$ across both blocks. A signed route charges each neighbour gather and each coordinate of its mean and sign operations. The graph's domain calculations, including series pivots, enter the same ledgers.

$$
2(3d+3)+4d(2d-1)+6d+2d+2d(2d-1)+2d+d(4d-1)
+n(2d-1)+n+4n-1+d(2n-1).
$$

The common bank costs 982,028,724 arithmetic operations per seed plus logical work recorded under `bank.ops`. This includes forward propagation, hand-coded reverse derivatives, weight updates and merge learning. It excludes random sampling, initialisation, measurement, verification and metric computation. Central differences check a high-gradient coordinate in each of the 14 arrays.

For each fitting or test batch, let $C$ be the sum of dense arithmetic and logical work at the raw byte width including the query. The lower encoder allowance is $\max(C,210000b)+20000b$. The higher one doubles it. The work panels charge both ledgers. The arithmetic panel uses the lower allowance for floating-point work alone and still records all other operations.

A common recurrent feedforward step spends the remainder. A hidden coordinate costs $4d$ including the projection, tanh and residual update. A multiplicative gate costs one more. The remainder modulo $4d$ sets the number of gated units. The code cycles through the trained feedforward weights and shortens the final application by columns or positions. Every update feeds the final pooled features.

This rule matches each batch exactly. Individual examples can receive unequal tail work. The order of the examples and padding can matter. The gap between the basic encoders is sometimes large, especially for short strings. Repeating a tied feedforward layer can hurt a representation. These results compare a particular allocation of spare compute. They do not establish the best use of a fixed budget.

The additional head costs 63,914 arithmetic operations to fit, then 34 and one threshold comparison per query. Each point below sums eight independently charged trials, with the common training bill included once per seed in the last column. Other operations differ in the arithmetic panel. The two work columns match arithmetic plus other operations exactly among all arms.

|Task|Equal test FLOPs|Lower test work|Higher test work|Equal FLOPs including training|
|---|---:|---:|---:|---:|
|T1|254,795,712|254,796,480|509,566,080|8,288,176,816|
|T2|176,666,112|176,666,880|353,306,880|8,210,047,216|
|T3 ×2|176,666,112|176,666,880|353,306,880|8,210,047,216|
|T3 ×4|463,392,768|463,393,536|926,760,192|8,496,773,872|
|T4|517,022,208|517,022,976|1,034,019,072|8,598,624,496|

On T4 the frozen attachment incurred 1,512,192 units of graph and coupling work, or 1,969 per example. Under equal FLOPs its other operations rose from 7,491,649 for greedy merges to 8,024,641. Its accuracy fell from 385/768 to 375/768. The byte arm reached 399/768. No graph result on this control justifies a general advantage.

The latency proxy counts a front end, two blocks, readout, each recurrent step and an extra stage for graph preparation. The storage proxy counts binary64 bytes for the larger of an attention score array and three token fields, also allowing for bridge state. Graphs use eight routed fields on Cayley layouts and three fields otherwise. Neither proxy includes all simultaneous allocations.

|Lower work on T3 ×4|Accuracy|Stages per batch|Storage proxy per example|
|---|---:|---:|---:|
|Greedy merges|51.82%|9|34.03 KiB|
|Bytes|48.57%|6|42.78 KiB|
|Cayley|100%|20|32 KiB|
|Flow|100%|20|12 KiB|
|Frozen bridge|100%|10|34.03 KiB|

The frontier maximises hits and minimises total inference work, storage and serial stages for each task. A dominating point must improve at least one axis while matching or improving all the others. The table file gives within-panel and cross-budget flags. Parameters are constant. There is no weighted score. No wall-clock acceleration follows from the stage count.

### Statistical limits

For each task and budget, every unordered pair among 23 matched arms and the program enters the family. That gives $5\cdot3\cdot\binom{24}{2}=4140$ tests. Each test counts positive and negative seed differences after dropping ties. With $w$ wins, $\ell$ losses and $n=w+\ell$, the probability is

$$
p=\min\left(1,2^{1-n}\sum_{j=0}^{\min(w,\ell)}\binom nj\right).
$$

All ties give one. Holm adjustment takes the running maximum of the remaining family size times the sorted raw probability, capped at one. The smallest possible probability is $1/128$. The first adjusted value already reaches one. No sign pattern could have passed the family at .05. No example-level test substitutes for a seed.

At equal FLOPs the frozen bridge beat greedy merges in all eight seeds on each structured column. Against the program it tied in all eight. Against bytes on T4 it won twice and lost six times, giving $37/128$ before correction. The raw counts support an engineering diagnosis. The experiment lacks the resolution to confirm any of these differences after correction.


## Which statements the proofs support

The Lean file has 61 named theorems. The witnesses use integers, fractions or finite enumeration. They exercise instances of the theorems. The general proofs are in the kernel replay. Where a conclusion also uses a classical result about real matrices, I distinguish that step below.

### Sharing depends on the parse

Write $t_0=a$ and $t_{k+1}=(t_k,t_k)$. Induction gives $2^k$ leaves. Its distinct subtrees are exactly $t_0,\ldots,t_k$, with different yields. The table therefore needs $k+1$ productions including the leaf. The proof counts nodes, without estimating the bit length of pointers.

Any partition into dictionary entries of positive width at most $w$ needs at least $\lceil 2^k/w\rceil$ entries. Prefix freeness is unnecessary. A dictionary whose width grows with the example escapes the bound. Repeated pair merges can themselves construct doubling rules. A grammar represented as a DAG and a list of occurrences answer different storage questions.

`offsetInvariant` and `embedded` erase absolute offsets from a fixed subtree traversal. A prefix that changes the parse need not preserve the quotient. In the all-$a$ greedy merge, the starts of complete pairs occur at $p+2j$. Starting one position later makes the sets disjoint. The example uses a fixed leftmost pair rule. A variable-length merge vocabulary need not be a prefix code.

Starting from a single colour, a vertex with two neighbours sees the same previous colour three times at every round. `regularBlind` allows even an ordered update. Equal vertex counts make the colour histograms identical on $C_6$ and two disjoint triangles. `triangleDistinguishes` and `noIsomorphism` certify the difference. Distinct labels or explicit triangle features change the input to refinement.

### What survives elimination

Write a grounded symmetric network as $L=\left(\begin{smallmatrix}A&B\\ C&D\end{smallmatrix}\right)$ with $D$ invertible. For boundary data $x$ the unique harmonic interior is $y_*=-D^{-1}Cx$. The block shear on $(x,v)$ sends it to $(x,y_*+v)$. Multiplication by $L$ then yields $(Sx+Bv,Dv)$ where $S=A-BD^{-1}C$.

`schurSolve`, `blockTriangular` and `schurSubtract` use arbitrary additive block maps. For compatible pairings `completeSquare` gives

$$
(x,y_*+v)^\top L(x,y_*+v)=x^\top Sx+v^\top Dv.
$$

Positive definite $D$ makes the harmonic extension the unique minimum. This last inference uses positivity. Block elimination alone gives the identity. For right-hand side $(b,0)$ the boundary solution is $S^{-1}b$ when the indicated inverses exist. `greenBlock` proves this by left inversion. Applying the voltage difference for a unit dipole gives effective resistance.

Grounding removes the constant nullspace. There is no inverse claim for an ungrounded singular Laplacian. The oracle compares an exact four-by-four grounded matrix, its reduced inverse and successive eliminations at three rational conductances.

The shear has determinant one. The ordinary block triangular determinant rule gives $\det L=\det D\det S$. Lean proves the shear identity, scalar pivot formulas in dimensions two and three and the product telescope for any list of certified ratios. The arbitrary-dimensional determinant rule is an external linear algebra step. The series formula $ab/(a+b)$ is the scalar case used in the code.

### What a stochastic matrix contracts

Write $f_e$ for the difference across oriented edge $e$. Let the new differences be $Kf$ for a nonnegative row-stochastic edge coupling $K$. Suppose the nonnegative edge mass $\mu$ satisfies $\mu K=\mu$. Expanding the weighted square around each row mean proves Jensen's inequality. Summing against $\mu$ gives

$$
\sum_e\mu_e(Kf)_e^2\leq\sum_e\mu_e(K(f^2))_e=\sum_e\mu_e f_e^2 .
$$

This is `dirichletContraction`. A vertex kernel can induce such a coupling when its endpoint marginals agree with the two vertex rows. On two sites the difference simply scales by $p-q$ for row first entries $p,q$. An arbitrary vertex kernel on an unrelated graph need not satisfy the hypotheses.

On the path of three vertices, permuting $(0,1,2)$ to $(0,2,1)$ raises the Dirichlet sum from two to five. Even strictly positive weights can do this. Mixing nine tenths of that permutation with one tenth uniform averaging gives energy $81/20$. The output coordinates remain in the input range. Range contraction and fixed-graph energy contraction are different claims.

### A flat connection and a section that survives

An edge carries an orthogonal map $U_{ij}$ between vertex vector spaces. For a connected graph choose a root and spanning tree. Write $F_i$ for transport along the tree to $i$. A section of zero energy obeys $s_j=U_{ij}s_i$, hence $s_i=F_i x$ with $x$ its root value. Each remaining edge imposes

$$
H_{ij}x=x,\qquad H_{ij}=F_j^{-1}U_{ij}F_i .
$$

The kernel of the connection Laplacian is the common fixed space of these loops, evaluated at the root. In `commonFixed` the tree propagation property is a hypothesis. `laplacianKernel` assumes the Gram identity and that the operator kills parallel sections, as it does for $B^\top B$ with $B$ the edge residual map. It proves the converse through the nonnegative sum.

Trivial holonomy means every root vector extends. A nonzero kernel only needs one common nonzero fixed vector. The reflection $\operatorname{diag}(1,-1)$ fixes $(1,0)$ and moves $(0,1)$. In dimension one a single negative loop excludes every nonzero fixed vector. This is why the equivalence in `signedFlat` holds for the signed experiment.

Suppose every cyclic base point has squared loop displacement at least $g\|x\|^2$ with $g>0$. The squared triangle inequality and transport isometry bound displacement on an $n$-edge walk by $2^n E$, where $E$ is total squared edge residual. Summing gives $g\sum_i\|s_i\|^2\le n2^n E$. The walk theorem formalises this with a loop witness for each listed value.

For a finite-dimensional real orthogonal cycle with no fixed direction, compactness of the unit sphere gives such a $g$. Orthogonal conjugacy transports it to every base point. This compactness argument and the real spectral interpretation are outside Lean. For a triangle `triangleGap` improves the right side to $12E$. For one negative sign `sharpFrustration` gives the sharp lower bound directly,

$$
(x-y)^2+(y-z)^2+(z+x)^2=x^2+y^2+z^2+(x-y+z)^2 .
$$

The smallest eigenvalue is one, attained for example at $(1,1,0)$. A balanced triangle has a constant zero mode in a suitable frame. The oracle also checks signed cycle matrices through length six.

### A quantity edge norms cannot see

Let $A$ carry $u$ to $v$, $B$ carry $v$ to $w$ and $D$ carry $w$ back to $u$. Under vertex frames $G$, replace $A$ by $G_v A G_u^{-1}$ and transform the other two similarly. The new product is $G_u DBA G_u^{-1}$. Its real trace is unchanged by cyclicity. Summing over a list of oriented faces preserves the same equality.

`triangleGauge` and `surfaceGauge` work with associative composition, inverses and a cyclic trace. In the adjoint notation $D$ is the adjoint of the forward $u$ to $w$ transport. The verifier uses rational rotations and reflections including noncommuting pairs. For signs, $(1,1,1)$ and $(1,1,-1)$ have the same three squared norms and opposite loop products.

A labelled one-skeleton contains enough information to calculate this product. Supplying an oriented face specifies which composition to read. The impossibility is for a predictor that sees only the edge invariants. A general Transformer reading signs can in principle distinguish the two strings.

### What the additional wire buys

Any map through a cut identifying two inputs must give them the same output. A rank-one linear map has vanishing two-by-two minor. It cannot deliver both independent coordinates of the identity. Adding a writable second slot supplies the missing rank by summing the two coordinate projections. `keyedUpdate` checks that a write leaves a distinct key untouched.

Likewise the loop product separates the norm collision. A residual can correct the frozen output if it can read enough information to compute the correction. The theorem grants it that information. It proves neither learnability nor a universal bound on softmax, residual networks, nonlinear attention or a growing key-value cache.

For the opposite case, duplicate every unstructured input with both labels. Every deterministic classifier has one hit in each pair, including a classifier with the extra workspace. That exact zero advantage in `noAdvantage` concerns independent balanced labels. T4 retains a learnable signal. Its observed deficits are empirical.

## Prior work and scope

**Law 4, N0.** No priority claim. A search returning no matches would not establish a literature gap.

[BLT](https://arxiv.org/abs/2412.09871) groups bytes into variable patches. [MEGABYTE](https://arxiv.org/abs/2305.07185) uses a hierarchy of local and global processing. Both precede this comparison of sequence units and compute. [Equality saturation](https://arxiv.org/abs/2004.03082) develops a much richer representation of equivalent expressions than the small term table here.

[Exphormer](https://arxiv.org/abs/2303.06147) uses expander connections for sparse graph attention. [Graphormer](https://arxiv.org/abs/2106.05234) encodes graph structure in a Transformer. [Neural Sheaf Diffusion](https://arxiv.org/abs/2202.04579) studies learned local maps and diffusion. [MPSN](https://arxiv.org/abs/2103.03212) passes messages over higher-dimensional simplices.

[Kron reduction](https://arxiv.org/abs/1102.2950) supplies the electrical interpretation. The [connection Laplacian inequality](https://arxiv.org/abs/1204.3873) relates orthogonal synchronisation and spectral bounds. The small exact checks here make narrower claims.

A useful next test would hide the binding structure in unfamiliar text and charge for extracting it. The current parser receives the syntax for free as prior knowledge and pays only for executing it.

