# Can a fixed circuit use the same information?

A CPU pilot gave the same 512 new expressions to a controller that changes connections and to a fixed circuit that reads addresses. Both answered every expression correctly. Retrieving the meaning of each symbol from training examples reached the same result.

A left fold answered 241 correctly. A random reduction order answered 164. The useful distinction was which pair to combine next. A fixed tape can carry that decision in its state. These measurements give no reason to require a change in physical connections.

## N0. What was already known

The [proposal](https://github.com/Moissanite-Labs/weft-loom/issues/61) asks whether changing how existing weights connect can carry part of the computation. The following papers already cover much of that ground. This pilot makes no priority claim.

| Prior work | What it already does | What the pilot isolates |
|---|---|---|
| [Neural Module Networks](https://arxiv.org/abs/1511.02799) | Builds a network from the linguistic structure of a question and trains the modules jointly. | The modules here have specified integer weights. A fixed tape receives the same decisions. |
| [Routing Networks](https://arxiv.org/abs/1711.01239) | Recursively selects function blocks and trains the router and blocks together. | A classifier learns a symbol dictionary. An explicit precedence rule orders reductions. |
| [PathNet](https://arxiv.org/abs/1701.08734) | Evolves paths, fixes learned parameters and tests reuse on a later task. | A stored circuit and a fresh compilation have access to the same earlier lessons. |
| [Neural Execution of Graph Algorithms](https://arxiv.org/abs/1910.10593) and [CLRS](https://proceedings.mlr.press/v162/velickovic22a.html) | Learn algorithm steps and provide a benchmark for comparing algorithmic reasoning. | Here the execution semantics are exact. A separate judge can reject a correct number with a bad derivation. |
| [Transformers meet Neural Algorithmic Reasoners](https://arxiv.org/abs/2406.09308) | Lets text tokens attend to the node states of a trained graph reasoner. | The interventions here change operand dependencies or addresses. No text encoder is involved. |
| [IPA-GNN](https://arxiv.org/abs/2010.12621) | Learns program execution with control flow and a soft instruction pointer. | The sensor experiment commits to one discrete read and checks termination. |

These comparisons concern mechanisms. There was no head-to-head run against those papers' systems.

## A through C. Held-out arithmetic and rewriting

Each seed permutes the meanings of four symbols. A labelled example supplies one symbol or a pair of the same kind. Two nuisance signs accompany each symbol. Training contains 16 singletons and eight pairs. Each test expression has at least one adjacent pair of unlike operations. The allowed inputs contain no test parse.

The classifier has four outputs and six inputs. Four inputs indicate the symbol and two give the signs. On an error the perceptron adds the feature vector to the correct row and subtracts it from the predicted row. Four passes use 128 labelled tokens per seed. There were four to eight updates per fit.

The controller selects the highest scoring class at each token. The public grammar gives the class its priority. A higher class reduces first. Ties go left. Changing which values feed a unit changes the graph. A tape transition can instead take the gap and class as data, replace the pair with the result and shift the remaining values.

The operator bank uses four maxima of two integer linear forms and four rectified matrix blocks. The SHA-256 of the weight arrays was `44fa0e1ca84e6639620a5583bb90e6d4ca841bcdb0b8fd65d5c9033a5d2cce27` before and after all 104 seed and arm runs. The measurement hashes also cover the interpreter source. A digest checks equality at those boundaries.

### Outcomes at six calls

Each column counts correct cases across eight paired seeds. A certificate requires all steps and the intended derivation. The last column uses only earlier skills after the final lesson. The oracle receives the intended plan and sets the upper reference.

| Arm | Expressions /512 | Certified /512 | Cut /256 | Joint /768 | Retained /96 |
|---|---:|---:|---:|---:|---:|
| Fixed left fold | 241 | 202 | 224 | 656 | 43 |
| Random valid reductions | 164 | 70 | 224 | 656 | 52 |
| Oracle, feasibility only | 512 | 512 | 256 | 768 | 96 |
| Learned rewiring | 512 | 512 | 256 | 768 | 96 |
| Exact rule search | 512 | 512 | 256 | 768 | 96 |
| Neural policy with checker | 512 | 512 | 256 | 768 | 96 |
| Matched retrieval | 512 | 512 | 256 | 768 | 96 |
| Fixed tape with controller budget | 512 | 512 | 224 | 768 | 96 |
| Rewiring and adaptation | 512 | 512 | 256 | 768 | 73 |

The left fold solved 75 of 128 mixed pairs, all 128 descending chains, 11 of 128 branching terms and 27 of 128 terms with distractors. The learned controller solved each group. The chain group favours the left fold by construction. The false and irrelevant claims carry an explicit trust flag, so rejecting them requires no learned assessment of credibility.

The prefix runs used four, twelve and twenty-four examples. Every prefix already included all four symbols. Rewiring, retrieval and the fixed tape each reached 512 at the smallest prefix. This leaves no measured advantage in sample efficiency. The pilot tests composition after the dictionary is available.

### What search bought

Arm A tries candidate meanings against trusted facts. It then searches for a legal root of the expression. A candidate root may fail if a lower priority symbol, or one of equal priority farther right, should be the root. Both subexpressions of a legal root must succeed.

Arm B uses scores to order the first proposals. It also scans candidate roots from the opposite end. A check against the trusted dictionary must succeed before a class enters the proof. The independent judge rebuilds the tree from the lowest priority at each root and checks every call. A second stack evaluator checked every numerical answer in the saved traces.

A separate missing-premise case exhausted four candidates in each search arm. Saturating the finite rules yields a set containing the initial facts, closed under every rule and missing the goal. Induction on proof length excludes a derivation. On a reachable fixture the same procedure records a proof. These are certificates for this finite rule language.

Search without a policy averaged 10.75 class proposals and 11.08 failed branches per expression. Neural search averaged 4.25 and 1.61. Both certified 512. The policy alone uses the same path as learned rewiring and earned 512 certificates from the external judge. The changed root order prevents assigning the whole reduction in failures to the neural scores.

Each search arm checked and saved four composite rules per seed. A rule stores reductions on placeholders. Its proof compares the two possible symbol orders with the grammar. Inference instantiates the rule on fresh values under an outer operator. No probe writes back to training or to the rule set.

### Pareto curves and their limits

One point dominates another if it does at least as well on both rates, uses no more of any registered resource and improves at least one axis. The resources are calls, floating operations, class or lane proposals and verification checks. [The table](pareto.csv) gives 108 points and separate flags with and without access to the oracle.

| Expression budget | Mean calls | Left fold correct | Random correct | Learned correct | Fixed tape correct | Retrieval correct |
|---|---:|---:|---:|---:|---:|---:|
| 2 | 2 | 75 | 87 | 128 | 128 | 128 |
| 4 | 3.5 | 203 | 125 | 256 | 256 | 256 |
| 6 | 4.25 | 241 | 164 | 512 | 512 | 512 |

All ceilings pay for planning. A truncated execution uses its prefix calls and earns zero. At six calls each method spent 2,176 scalar calls across the 512 expressions. The learned graph, tape and retrieval each returned 4/17 correct answers per call. Counting the graph and tape as one arithmetic unit per reduction excludes tape data movement.

| Six-call expression means | Floating operations | Proposals | Checks | Graph bytes | State bytes | Median execution, µs | Median judge, µs |
|---|---:|---:|---:|---:|---:|---:|---:|
| Fixed left fold | 187 | 4.25 | 5.25 | 220.5 | 104.34 | 77.04 | 13.45 |
| Random | 187 | 4.25 | 5.25 | 220.5 | 104.38 | 82.88 | 14.38 |
| Oracle | 0 | 0 | 5.25 | 220.5 | 104.43 | 58.75 | 13.90 |
| Learned | 187 | 4.25 | 5.25 | 220.5 | 104.43 | 79.48 | 13.93 |
| Exact search | 0 | 10.75 | 24.83 | 220.5 | 104.43 | 70.19 | 14.09 |
| Neural search | 187 | 4.25 | 15.36 | 220.5 | 104.43 | 84.29 | 14.06 |
| Retrieval | 0 | 4.25 | 5.25 | 228 | 182.52 | 116.45 | 19.64 |
| Fixed tape | 187 | 4.25 | 5.25 | 228 | 182.52 | 89.09 | 19.67 |
| Rewire and adapt | 187 | 4.25 | 5.25 | 220.5 | 104.43 | 78.93 | 13.83 |

A scalar call costs four integer multiplies, two additions and one maximum. A vector block costs 16 multiplies, 12 additions and four maxima. Each neural score vector costs 44 floating operations. The call log records input and output values. A complete expression costs one judge check per step and one final check. Root trials and rule checks add to the search cost.

These are counts in the reference algorithm. They exclude interpreter instructions, indexing and allocation. Each method can propose up to four meanings per token and emit one circuit. Root tests are counted separately as verification work. All see the same examples. Exact search and lookup have no trained parameters. The neural controls each fit 24.

Retrieval scans 32 labelled tokens for each query token. It averages 408 routing integer operations and 540.25 lookup comparisons per expression. This explains why its zero floating operations can put it alone on the registered frontier without the oracle while its median execution takes longer. The lookup returns a primitive meaning. No held-out answer is in the store.

A [supplementary calculation](sensitivity.json) also counts memory, branch failures, integer work and comparisons. At six calls retrieval, exact search, rewiring, its adaptive variant and the left fold all survive on that frontier. This changes no registered decision. The [time medians](timing.csv) include planning, execution and trace construction. They exclude training and oracle plan generation.

### Paired uncertainty and decisions

The seed is the unit. The 36 pairs of nine arms, four endpoints and six measures give 864 comparisons. Six additional contrasts cover persistence, policy alone, the two weight effects, adaptation across topologies and their interaction. The requested full family includes oracle comparisons. They carry no learned-performance claim.

For each difference discard ties and count both tails of a fair sign distribution. With no signs left the probability is one. Sort the probabilities, multiply each by the number of remaining tests and take the running maximum capped at one. The first Holm threshold at 5% is 1/17400. Even eight equal signs give only 1/128. Every adjusted probability was one.

Under independent draws with a common median, the minimum and maximum of eight paired differences cover it with probability at least 254/256. These are marginal intervals. They carry no simultaneous coverage guarantee. The fixed seeds sample this generator only.

| Contrast on held-out accuracy | Mean gain | Paired median interval | Raw probability |
|---|---:|---:|---:|
| Learned over left fold | 271/512 | [7/16, 19/32] | 1/128 |
| Learned over random | 87/128 | [5/8, 3/4] | 1/128 |
| Learned over fixed tape | 0 | [0, 0] | 1 |
| Learned over retrieval | 0 | [0, 0] | 1 |

H1 failed the matched test and H2 failed the retrieval test. The two ties matter even apart from statistical power. H3 remains feasibility only. A future study would need at least 16 unanimous non-tied seeds even to reach this family's first threshold.

## The data-dependent cut

The first call adds two operands. Their sum modulo eight identifies the erased lane. Seven other lanes each carry the same hidden sign. A single observation must suffice. For any preselected lane there are two inputs with the same operands and opposite signs that give the same observation there. No decoder using that observation and the cue can be right on both.

Each fixed choice returned the correct sign at seven of eight addresses and scored zero at its worst address. Reading the next lane modulo eight succeeded at every address. Reading the erased lane failed at every address. Both selectors receive the same cue and use two calls. The loop's remaining steps fall from two to one to zero.

This selector is programmed. Its result proves the value and the risk of conditioning a one-read decision on the cue. A static circuit allowed to read all eight lanes could bypass the restriction. The worst-case result applies only to the stated observation budget.

## Skill retention

Each of four lessons names a pair of distinct operators. At every stage the run tests all seen skills on fresh values, once under each outer operator. The final comparison excludes the new skill. Each cell below has 96 probes over the first three skills. Acquisition and final evaluation use different operands.

| Topology and state | At acquisition | After lesson four | Final certified |
|---|---:|---:|---:|
| Left fold, frozen | 43 | 43 | 36 |
| Left fold, adapted | 43 | 28 | 20 |
| Rewired, frozen | 96 | 96 | 96 |
| Rewired, adapted | 96 | 73 | 68 |
| Recompile from lessons | 96 | 96 | 96 |
| Persist the circuit | 96 | 96 | 96 |

The extra training pass made zero classifier updates on all eight seeds. The stream changes a separate 8 by 5 weight matrix. Four skill indicators and a shared bias predict two classes. One update per lesson adds half the residual times the active features. Later updates to the shared bias can disturb earlier predictions.

The adapted arms infer the pair from weights. Frozen arms have the demonstrations available for lookup. The contrast therefore changes the way a lesson is read as well as the weights. The difference of the two adaptation effects was −1/12 with raw probability one. This comparison cannot identify the effect of a weight update at fixed memory access.

A supplementary check isolates later weight updates on the same 96 final probes. It reconstructs each adapter with fractions, checks its saved hash and keeps the read path fixed. For each probe it substitutes the weights immediately after that skill arrived. This gives a separate comparison with no change of operands or access to lessons.

| Same adapter read | Weights at acquisition | Final weights | Correct answers lost | Correct answers gained |
|---|---:|---:|---:|---:|
| Left fold | 43 | 28 | 16 | 1 |
| Rewired | 96 | 73 | 23 | 0 |

In each topology the decoded pair changed on 28 probes. The rewired graph still produced the right number on five of them. The comparison isolates interference after acquisition. It uses the logged probes and does not enter the registered family or support a separate significance claim.

The persisted circuit saved one priority comparison per query. After lesson four the encoded cache, book and adapter used 295 bytes against 224 without the cache. The paired retention difference was zero on every seed. H7 failed. A benefit under limited access to earlier lessons remains an open question.

## D. What a cut can certify

The [capacity note](https://github.com/Moissanite-Labs/weft-loom/blob/main/notes/closure-causal-capacity.md) already bounds rank by the number of units in a cut. Its one-skill demand was five. The first tested width within its score bar was eight after 1,120 steps. Two skills needed twelve to sixteen. Pruning lost the score bar while the cut still had eight units.

### How much signal passes

Fix a linear map or a Jacobian at one input. Suppose the signal factors through a cut of width $w$. Write the upstream rows as $a_j^T$ and the downstream columns as $b_j$. Then $J=\sum_j b_j a_j^T$. Charge channel $j$ the product $g_j=\|a_j\|_2\|b_j\|_2$. This includes both sides of the cut. An isolated small edge can be amplified downstream.

Take the leading $d$ pairs of orthonormal singular vectors $u_i,v_i$. If $\sigma_d(J)\ge t>0$, then

$$
dt \le \sum_{i=1}^d u_i^T Jv_i
\le \sum_j\sum_{i=1}^d |u_i^T b_j|\,|a_j^T v_i|
\le \sum_j g_j .
$$

The last step uses Cauchy-Schwarz in the direction index and the fact that orthogonal projection cannot increase length. Apply the inequality at every admissible cut. The number of singular values at least $t$ is bounded by the minimum over cuts of $w$ and $\lfloor\sum_j g_j/t\rfloor$.

If $g_j\le g$ with $g>0$, width must reach $\lceil dt/g\rceil$. A largest singular value at least $s$ and condition number at most $\kappa$ on the demanded subspace give a floor $s/\kappa$. For a target with $d$ singular values at least $t$, an operator norm error at most $\epsilon<t$ leaves a floor $t-\epsilon$ by the triangle inequality on that subspace.

At floor one and cap 5/8, five directions need eight channels. Take the first five columns of the eight by eight sign matrix with entry $(-1)^{\mathrm{popcount}(i\ \mathrm{AND}\ j)}$, starting at index zero. The encoder is that matrix and the decoder its transpose divided by eight. Their product is the identity. Every channel costs 5/8.

For pruning, start with eight independent lanes of gain one. The first four have one unit link each. The other four have a direct gain of 1/8 and fourteen parallel contributions of 1/16. Delete every contribution smaller than 1/8. Each lane still has a direct route. The eight inputs separate the graph and the eight surviving routes share no vertices.

The new diagonal has four ones and four eighths. Its rank is eight, its total gain is 9/2 and only four singular values reach one. On uniformly signed coordinate inputs against the identity, the squared error divided by centred target energy is 49/128. This exceeds 0.025. The example disproves H5 as a claim of rank sufficiency.

### What has to be shared

For $K$ target matrices on a common input space, suppose every target has the form $T_k=D_k E$. The same encoder $E$ serves every task, even if the readout can change. Every target row belongs to its row span. Stacking the targets vertically therefore requires width at least the rank of the stack. A basis of that span attains the bound with unrestricted linear readouts.

If a selector can change the encoder before the bottleneck, each task instead imposes its own rank bound. The largest individual rank is necessary. It suffices when the bank provides all the required basis rows and the selector can address them. A restricted bank need not attain it. Switching readouts alone leaves the shared bound intact.

Project ten coordinates onto the first five or the last five. A static encoder needs ten rows. A switch can route either half through five active slots with the same ten stored inputs. Identical tasks would need only five static rows. The saving concerns active width. It does not remove storage for the other choices.

For the stacked identity on ten coordinates a joint channel cap of 5/8 forces sixteen channels. Ten columns of the sixteen by sixteen sign matrix attain it. With cap 5/6 the bound is twelve. The supplementary check gives a twelve-row sign matrix and verifies all column products exactly. The stacked decoder shares one gain budget across tasks.

These are conditional explanations for excess width. The earlier hosts had nonlinear gates, a weak fifth direction and a score threshold on data. The record gives neither the required gain floors nor a common linear encoder across regions. Its shorter training runs required different widths. No theorem here derives the historical widths or pruning losses from those scores.

### When rank can select a useful edge

Let $U$ and $V$ be the row spans of two selections with $U\subseteq V$. Let $W$ be the span of the new block. The extra rank of stacking that block on $U$ equals $\dim W-\dim(W\cap U)$. The intersection can only grow on replacing $U$ by $V$. Thus $\Delta r(e\mid S)\ge\Delta r(e\mid T)$ whenever $S\subseteq T$.

The exact check tests 7,776 inclusions and blocks on five candidate rows. Greedy selection takes rows 0, 2 and 3. The determinant has magnitude one. Exhaustive selection and vertex removal both give three. H4 passed for this observation problem. A tied rank does not choose between two coordinate projections when only one carries the target bit.

### A third-order obstruction

Use a vector initially equal to $(1,0,0,0)$. Block A adds the first coordinate to the second. B adds the second to the third. C adds or subtracts the third at the fourth. Each block sets negative outputs to zero. The two versions differ only in the last sign.

All four linear matrices have rank four. Once one has been selected, stacking another adds zero rank. Each has squared Frobenius norm five, the sum of its squared entries. The six ordered pair products have squared norms 7, 6, 6, 7, 6, 6 in both versions. These energies concern the linear matrices before rectification.

In the executed circuits the two versions give identical full vectors on all seven proper subsets in canonical order. Write $f(S)$ for the last output after running the selected blocks. The third difference is

$$
f(ABC)-f(AB)-f(AC)-f(BC)+f(A)+f(B)+f(C)-f(\varnothing).
$$

Any sum of terms involving at most two inclusion bits cancels, because toggling a missing bit pairs equal terms with opposite signs. The measured contrasts were one and zero. Only A then B then positive C produced one across the six orders. H6 passed for this constructed interaction. The arithmetic triangle identity supplied a question. This calculation establishes no general transfer law.

Local derivative rank measures independent infinitesimal changes. Effective rank measures how the singular values spread their mass. Neither by itself counts distinguishable labels. On the two points $(\pm1,0)$, either coordinate projection has ordinary and entropy effective rank one. Only the first distinguishes the signs.

## Verification boundary

The [Lean file](lean/GraphCapacityObstructions.lean) proves the finite charge inequality, its factor version, width consequences, rank as minimum generator count, block submodularity and both switching bounds. It checks the coordinate gap, the rectified third difference, sensor collisions and the length of a decreasing run. All 38 named theorems printed no axiom dependencies.

The row proofs take decidable span membership, inclusion of generators, substitution and one-row exchange as explicit hypotheses. In a vector space, exchange follows by solving for the added row in a linear combination whose coefficient on that row must be nonzero. The real singular-vector argument is given above. Lean works on the resulting discrete inequalities in common units.

The [oracle](verify_exact_oracle.py) replays 33,344 traces, checks rational examples and recomputes the paired tests by enumerating signs. All three execution modes returned the same bytes. This checks the recorded experiment. It supplies no evidence about a deployed model.

Real Weft integration remains open. A useful next experiment would hold the read path for earlier lessons constant, learn the composition rule itself and measure channel gains before and after pruning on the original hosts. That would address the two assumptions this pilot supplied by construction.
