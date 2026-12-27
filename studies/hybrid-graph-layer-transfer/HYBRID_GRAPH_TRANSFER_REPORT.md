# What an exact memory keeps when a sequence model mixes states

A separate memory preserved every clean command in these small sequence models. It also preserved a wrong command through every later correct update. For a designer choosing where to enforce an exact rule, the reliability of the input matters as much as the rule itself.

On graphs, the trained scorer tied the exact test on clean decisions. The exact method supplied checkable explanations and stronger bounds on the number of broken relations. When the aim was to recover hidden labels from noisy reports, rejecting an entire graph lost useful information.

## What the experiment holds fixed

The protocol and its checksum preceded training and the sweeps. Each of 16 seeds supplies one paired block. Heads share examples within each block. The sequence experiment fixes the number of states and input steps. The graph experiment fixes the observations and training split. The communication experiment fixes the sender and receiver inputs and varies the message alphabet.

These are synthetic tasks. The trained components are a next-token network, a conditional action table, a graph classifier and a bit reader. The exact heads receive the group law. The noisy channels have known error rates. Training, solver time, numerical precision and the cost of drawing shared random bits differ across methods.

## Sequence memory

A command either adds a residue in Z2 or Z3, or permutes three points in S3. The target is the ordered product of the commands so far. The parallel memory, called the fiber, stores this element and multiplies on the right. In S3, applying the factors in reverse order can change the answer.

Each seed trains a network with 4 hidden units and a sigmoid output on 1024 transitions of a binary Markov source for 4 passes. Rounding its probabilities to a grid of 1/1000 gives a transition matrix P. The commands are independent of the token source. The mean squared error of the predicted token probability over the full sequences was 7514824029/65536000000.

### Where the noise enters

The memory has q possible states, one per group element. Write U for replacement by a uniform state and I for keeping the state. Each mixing operation uses Q = (4/5)I + (1/5)U. Each head has the same binary token channel and q memory states. The readout sees a sampled memory state. It cannot look back at the commands.

| Head | Operation for command a |
|:--|:--|
| Pure mixing | Fit a categorical row for each state and command from the full transition table. Uniform label smoothing gives the correct successor followed by Q. Apply Q again. |
| Series | Mix with Q, apply the exact permutation, then mix with Q. The intermediate discrete state has no separate route to the output. |
| Parallel | Apply the exact permutation to the fiber. P runs alongside it. A guard may override P and otherwise abstains. |

The categorical fit uses a separate active feature for each state and command pair. The smoothed empirical frequencies minimise cross entropy for those features. The pure head therefore has full supervision for the group action. The imposed smoothing and the sampled bottleneck cause the loss here. A model with access to the full prefix could recompute the product.

Uniform noise commutes with every permutation. The pure and series rows coincide, and the common random draws make their sampled paths coincide too. Moving an exact step inside this channel gives no gain. Both heads lose the same information.

### Distance and readout error

Total variation is half the sum of absolute probability differences. The Dobrushin coefficient α is its largest value between rows. For a fixed channel the distance between any two starting laws after L steps is at most α^L times its initial value. Different channels give the product of their coefficients.

For two distinct starts, add the probability of misreading the first to the probability of misreading the second. This sum is at least 1 − α^L. It is separate from the average error on uniformly weighted starts. A binary channel with flip rate 1/10 attains distance (4/5)^6 = 4096/15625 and minimum error sum 11529/15625 after 6 steps.

In the experiment, each command passes the mixing memory through Q twice. Its distance is (16/25)^L and its probability of the correct endpoint is (16/25)^L + (1 − (16/25)^L)/q. This law concerns a single sampled state. A decoder given probabilities to unlimited precision could exploit the small remaining differences.

The full token and memory transition also had coefficient below 1 for both mixing heads. The coefficient of the memory alone controls the reported distance because the two starts share the same token law. The exact trace checked each prefix of the first word in every seed and group. All 6144 prefixes showed strict loss in the mixing memory.

For a homogeneous chain on n states, some pair stays fully separated forever exactly when the coefficient at power n(n−1)/2 equals 1. In the three-state controls, the coefficients at powers 1, 2 and 3 were (1,1,1) for a permutation, (1,0,0) for a collapsing map and (1,1,1/2) for the late mixer. A single initial coefficient of 1 cannot decide the question.

For a fixed command the parallel product passes that boundary because different fiber states stay different. For changing commands the same conclusion follows directly from cancellation. With a quiet guard the token probabilities agreed entry by entry with the free chain.

The intervention uses a flag that is active at the start and then clears. Together with the initial fiber it forces the first token update to state 1. This flag can be included in the guard state. After m quiet updates the distance from the free chain stayed within α(P)^m. The washout bound concerns the token law. It cannot repair a corrupted product.

### Clean and corrupted commands

Each cell contains 64 trials per seed and group. The table gives correct endpoints over all groups. Depths share prefixes. The clean columns use the true command. In the noisy columns each command has three independent readings, each wrong with probability 1/20 and otherwise correct. A wrong reading is uniform over alternatives.

| Depth | Parallel clean | Pure clean | Series clean | First reading | Vote | Bayesian filter |
|--:|--:|--:|--:|--:|--:|--:|
| 1 | 3072/3072 | 2344/3072 | 2344/3072 | 2891/3072 | 3050/3072 | 3050/3072 |
| 6 | 3072/3072 | 1128/3072 | 1128/3072 | 2282/3072 | 2952/3072 | 2960/3072 |
| 32 | 3072/3072 | 1011/3072 | 1011/3072 | 1208/3072 | 2529/3072 | 2543/3072 |
| 128 | 3072/3072 | 1051/3072 | 1051/3072 | 1028/3072 | 1685/3072 | 1681/3072 |

A single substitution changes the product for every common suffix. All 6144 checked prefixes of the forced-error paths stayed wrong. Multiple errors can cancel. With independent binary flips of probability ε, the error is (1 − (1 − 2ε)^L)/2. At ε = 1/20 and L = 6 this gives 468559/2000000.

The rigid tracker takes the first reading. Voting feeds the most frequent label into the same exact memory. The filter uses all readings to infer the next command and propagates a probability for each possible product. Ties go to the lowest index. The filter carries a vector of weights and knows the observation law.

At depth 32 both methods using all readings beat the rigid tracker. The comparison combines the use of redundancy with the choice of update. At depth 128 voting edged out filtering in the pooled counts. Their difference was outside the primary family. Neither restored exactness.

## Graph consistency and recovery

A vertex has a hidden group element. An edge from u to v claims the relative value φ(u)⁻¹φ(v). A potential is an assignment φ that satisfies every claim. Holonomy means multiplying the claims along a closed walk in traversal order, inverting labels on backward edges. A nonidentity product rules out a potential.

This is the H¹ test for a trivial class of group labels. For S3 the order matters. Two different swaps followed by their inverses in the same order can give an even permutation that still moves points. The commutator control in the oracle transcript passes a parity test and fails the ordered test.

Starting at the identity, the audit assigns values along a spanning tree. A conflicting edge closes a walk with the tree path between its endpoints. Removing the common part of the root paths gives a witness of at most n steps on n vertices. If every edge agrees, the assigned values certify consistency.

### What was trained

The graphs are complete graphs K4 and K5 and the ring C6, with Z2 or S3 labels. Clean means the reported edges are the claims to judge. Generators supply consistent graphs, a single altered edge, or independent random labels. The clean training and test sets have 12 and 6 graphs respectively per generator, shape, group and seed.

The scorer passes probability distributions between neighbours for 6 rounds. Each outgoing message excludes the recipient's previous contribution. The root stays fixed. The clean scorer assigns the observed relation probability 19/20 and spreads the remaining mass uniformly. A logistic classifier fits mean and maximum edge disagreement and mean vertex uncertainty over 24 passes.

The tree audit labels the separate training set. A score of at least 1/2 predicts a contradiction. The scorer, the tree audit and the test for any greedy cycle each matched exhaustive search on 1728/1728 random clean graphs. All 192 single-fault rings required the full 6 steps. The audit gained a short explanation for a rejection. It gained no clean decision accuracy.

### How many claims must fail

Every frustrated cycle, meaning a cycle with nonidentity product, needs a broken edge. Greedy selection takes short cycles first and never reuses an edge. The linear program (LP) instead assigns nonnegative weights to all simple frustrated cycles. Each edge can carry total weight at most 1.

Each LP record includes a second certificate. Give each edge a nonnegative price so that every frustrated cycle costs at least 1. The price total bounds every feasible packing from above. Equality of price and weight totals proves the LP optimum. Exhaustive assignments with a fixed root give the true minimum number of violations.

| Random clean graphs | Mean bound or minimum | Matches to the minimum |
|:--|--:|--:|
| Greedy packing | 337/432 | 1551/1728 |
| Fractional packing | 4339/5184 | 1591/1728 |
| Exact minimum | 523/576 | 1728/1728 |

The all-odd controls sit outside the primary comparisons. Their fractional gaps persist even with the best disjoint choice.

| Control | Maximum disjoint | Weight per triangle | LP optimum | Minimum violations |
|:--|--:|--:|--:|--:|
| K4 | 1 | 1/2 | 2 | 2 |
| K5 | 2 | 1/3 | 10/3 | 4 |

The K5 bound rounds up to 4 because violations are integers. The reported LP scores use unrounded weights. The proof checks that each frustrated walk contains a listed triangle or pentagon edge set. No three such sets are pairwise disjoint. Pricing every edge at 1/3 gives the matching LP upper bound.

### Where hard rejection loses signal

The noisy generator emits a categorical claim for each true relation with confidence 3/5 or 19/20, equally likely. This is a simulated calibrated channel. The downstream task is to recover each nonroot vertex relative to the root. A rejected graph can still carry useful evidence about individual vertices.

For example, suppose two consecutive edges of a parity triangle report equality at confidence 19/20. The closing edge reports inequality at 3/5. The audit rejects. With a uniform prior and independent errors, the posterior probability that the first edge relates equal vertices is 779/838. Uniform guessing gives only 1/2.

| Noisy recovery | Z2 | S3 | Pooled |
|:--|--:|--:|--:|
| Hard audit, queries answered | 462/1536 | 398/1536 | 860/3072 |
| Hard audit, correct among answers | 375/462 | 358/398 | 733/860 |
| Hard audit, abstentions counted as misses | 375/1536 | 358/1536 | 733/3072 |
| Hard audit, expected accuracy with uniform fallback | 19/32 | 1643/4608 | 4379/9216 |
| Belief propagation | 1236/1536 | 1256/1536 | 2492/3072 |
| Exhaustive posterior modes | 1242/1536 | 1255/1536 | 2497/3072 |

The primary comparison credits an abstention with expected success 1/q. The denominator for selective accuracy includes only answered queries. The posterior mode maximises expected accuracy under the generator. A finite sample need not put it first, as the S3 counts show.

## How wide a message must be

The sender knows a k-bit string and the receiver knows another. A row lists the correct answers for one sender against every receiver. Two distinct rows sharing a message force an error in some column. Under zero error, even a message sent with positive probability must give the correct answer in every column.

Equality and disjointness each have 2^k distinct rows. For connectivity the sender connects a source to selected middle vertices and the receiver connects selected middle vertices to a sink. On these k+2 vertices, reachability means the two selections intersect. Sending the selection suffices. General graph splits can require more messages.

The learned front end reads the sign of a scalar with a sigmoid unit fitted on 256 examples over 4 passes. Every permitted emission decoded correctly. This isolates the message limit from reading errors. For k in {3,5,7} the study enumerates every input pair. A configuration is a seed, predicate, width and protocol.

Narrow alphabets have 1 message, half the row count or one fewer message than rows. Fixed encoders group permuted row indices by remainder. The receiver takes a column vote. At full width each row sends its own code.

With private randomness, overflow rows choose between neighbouring buckets. The receiver independently samples the posterior answer under uniform rows. With only one message, even the random sender has no choice.

| Protocol | Narrow configurations with zero error | Full configurations with zero error |
|:--|--:|--:|
| Deterministic | 0/432 | 144/144 |
| Private randomness | 0/432 | 144/144 |

At k = 7, 127 messages gave mean accuracy 49103/49152 with fixed codes and 32719/32768 with private randomness. With 128 messages accuracy was 1. Both alphabets need 7 bits in a fixed-length representation. This is a sharp change in the possibility of zero error, even where average accuracy barely changes.

Allowing conversation still requires at least 2^k distinct transcripts. Pair each sender with itself for equality and its complement for the set tasks. Swapping partners changes at least one answer. A deterministic transcript shared by two such pairs would also apply to the swapped pairs, a contradiction.

The registered sender protocol uses k bits. A supplemental check in the oracle also lets the receiver send a stopping bit after each sender bit. It counts distinct transcripts on the paired inputs and checks all outputs. This check was added after the sweep and carries no statistical test.

### Allowing a small error

For equality, each public random mask selects bits. The sender transmits their parity. For any unequal pair, toggling one mask position where the strings differ swaps matching and mismatching parity. Independent masks therefore give false match probability 2^(-b) for b transmitted bits. Equal strings always match.

The 24-bit test uses 4096 equal and 4096 unequal pairs per seed, with fresh shared masks. The table conditions false matches on unequal pairs. Full transmission made zero errors. The smaller payload has order log(1/δ) for error tolerance δ. Distributing the masks would cost extra if the parties lacked shared randomness.

| Payload bits | Shared mask bits | Target δ | Exact law | False matches | Missed equal pairs |
|--:|--:|--:|--:|--:|--:|
| 7 | 168 | 1/100 | 1/128 | 525/65536 | 0/65536 |
| 10 | 240 | 1/1000 | 1/1024 | 63/65536 | 0/65536 |

Both pooled error rates met their targets. The proof concerns fresh public coins for fixed inputs. A single fixed narrow map still merges rows. With 3 public parity bits at k = 7, 0/48 configurations passed the zero-error test even with the best uniform column vote for each bucket.

For disjointness and fan reachability, a separate sampler transmits the input bits at b shared positions without replacement. On a single overlap the miss probability is 1 − b/24. The same pairs produced 46521/65536 misses with 7 bits and 38303/65536 with 10 bits for each task. The sampler made 0/65536 errors on disjoint inputs. This failure concerns that sampler alone.

## Registered comparisons

The unit is the seed. Each row subtracts the second method's score from the first. Scores are accuracy except for the LP comparison, which uses the lower bound in edges. After dropping ties, the exact two-sided sign test counts equally or more extreme imbalances under fair independent signs. All ties give p = 1.

The Holm adjustment uses all 11 tests at family level 1/20. In increasing p order it multiplies each p by the number of tests left, takes the running maximum and caps at 1. The 9 rows with 16 wins had raw p = 1/32768. Each other row had 16 ties. No row had a loss in its stated direction.

| First minus second | Mean difference | Wins | Adjusted p |
|:--|--:|--:|--:|
| Parallel minus pure, depth 128 | 2021/3072 | 16 | 11/32768 |
| Parallel minus series, depth 128 | 2021/3072 | 16 | 11/32768 |
| Series minus pure, depth 128 | 0 | 0 | 1 |
| Filter minus first reading, depth 32 | 445/1024 | 16 | 11/32768 |
| Vote minus first reading, depth 32 | 1321/3072 | 16 | 11/32768 |
| Audit minus trained graph scorer | 0 | 0 | 1 |
| LP minus greedy | 295/5184 | 16 | 11/32768 |
| Belief propagation minus hard with fallback | 3097/9216 | 16 | 11/32768 |
| Full minus 127 fixed messages | 49/49152 | 16 | 11/32768 |
| Full minus 127 private messages | 49/32768 | 16 | 11/32768 |
| Full minus 7 public bits on unequal inputs | 525/65536 | 16 | 11/32768 |

Some signs are forced by the design. In particular, an exact method cannot score below another method on its own exact target. Its sign test is descriptive. The equality comparison measures an accuracy cost for reducing the payload. A small adjusted p gives no evidence that this cost is unacceptable.

## Proof and evidence boundaries

| Question | Proof anchors in the local modules | Numerical evidence |
|:--|:--|:--|
| What disappears under mixing? | Dobrushin, Boundary, SplitStream, Transfer.matched_heads | `boundary.csv`, `trace.csv` |
| What does a wrong command do? | Group, Transfer.parser_miss, Transfer.binary_drift, Transfer.product_boundary | `sequence.csv`, `trace.csv` |
| When is a graph contradictory? | Holonomy, Packing, Transfer.rejected_signal | `graphs.csv` |
| How tight is a certificate? | Transfer.lp4_optimal, Transfer.no_disjoint_triple, Transfer.lp5_upper, Transfer.k5_minimum | `graphs.csv` |
| What must cross the interface? | Interface, Transfer.private_coins, Transfer.fans_tight, Transfer.public_xor | `interface.csv`, `stress.csv` |

N0 covers the classical contraction, cycle, packing and communication arguments inherited from the source study, and the public parity argument. N1 covers their joint use here, the transfer proofs and the paired experiments. The modules under `lean/HybridAlgebra` retain the source definitions. New proofs are in `Transfer.lean`.

The exact checker reconstructs the sampled state paths and verifies graph certificates, posterior modes, protocol errors and statistical tables. The interpreter replay also reruns training. Neither establishes program equivalence for arbitrary inputs. The study gives no accuracy estimate for natural text, learned relation extraction or an unconstrained neural memory.
