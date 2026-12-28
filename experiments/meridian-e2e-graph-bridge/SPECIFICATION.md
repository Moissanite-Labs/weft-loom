# Learning a finite set of operations

This specification defines the four sequence problems, the training loss and the checks on stored weights. It separates the question of learning the right action from the question of preserving that action as inputs grow.

## Inputs and answers

A separate fit uses each task and seed. A random permutation assigns raw integer IDs to symbols. This assignment changes with the seed. All symbols, including noise, have trainable features. Only the data generator and the evaluation code have the assignment. Prediction receives a checkpoint and raw IDs. It takes the task from the checkpoint header.

| Task | IDs | Actions including skip | Feature width | Trainable parameters | Protected weights |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pointer | 20 | 13 | 72 | 18,792 | 72 |
| Permutation | 18 | 12 | 72 | 15,624 | 72 |
| Boundary | 12 | 7 | 72 | 6,120 | 72 |
| Addition | 112 | 20 | 36 | 80,676 | 36 |

Action zero leaves the state unchanged and emits nothing. The orderings below describe the hidden data and the available operations. A raw ID has no fixed relation to these orderings.

* **Pointers.** Follow a sequence of directed edges on four vertices. Each of the 12 ordered pairs of distinct vertices maps its source to its destination and fixes all other vertices. An edge out of another vertex distracts that walk. Return the endpoints from all four starts. The remaining eight symbols are noise.

* **Permutations in S₅.** Apply one of ten swaps of distinct points or the cycle taking each point to its successor modulo five. Compose in input order and return all five images. Seven symbols are noise. Swaps of adjacent points alone can generate the whole group.

* **Boundary over F₂.** Start with four zero bits. Each of six undirected edges flips both endpoint bits. A closed cycle therefore contributes zero. Return all four bits in vertex order. Six symbols are noise.

* **Addition.** Read the least significant column first. Symbols 0 through 99 hide the ordered pair given by their tens and units digits. Twelve symbols are noise. A column selects one of 19 sums. Add the carry, emit the units digit and retain the tens digit. Emit one last carry even if it is zero. Skip symbols produce no placeholder.

Edges and swaps use lexicographic order, with the smaller vertex first for undirected pairs. The permutation cycle comes last. The addition vocabulary can express any two aligned decimal strings, with leading zeroes for unequal widths. Parsing two unaligned strings would require another input representation.

## What the gradients see

The training interface in `src/learn.hpp` receives the task dimensions and operation library, the raw words and the final answers. The teacher in `src/data.hpp` computes answers separately. There is no lookup of the shuffled vocabulary inside the learner or decoder. The fixed task library supplies a strong assumption about the problem.

For vocabulary size V, action count K and width D, the backbone stores a vector E[u,a] of D features per token and possible action. All candidates share one trainable scoring vector h. The score and the action probability at temperature T are

```
z[u,a] = sum_j h[j] clip(E[u,a,j], -1, 1)
p[u,a] = exp(z[u,a]/T) / sum_b exp(z[u,b]/T)
```

A transition matrix for an action has a one in each allowed destination and zero elsewhere. The learner averages these matrices with weights p. A forward pass moves a distribution through the resulting matrices. A backward pass sends the loss gradient through the same transitions in reverse order.

For pointers and permutations the loss averages the negative log probability of each observed endpoint across all starts. These are marginal probabilities. For the boundary it uses the probability of the entire observed four-bit mask. For addition, a state is the number of emitted digits and a carry bit. Only transitions consistent with the next observed digit or a skip are allowed.

The addition loss takes the negative logarithm of the total probability of every alignment that consumes the full answer and ends with its final carry. In particular, the position of a skip is latent.

For a row vector of forward masses α and a column of backward derivatives β, an occurrence of action a contributes α M[a] β to the derivative with respect to its probability. Repeated tokens accumulate these terms.

The feature initialisation uses a Student distribution with 1.5 degrees of freedom scaled by 0.025. Its rare large values create a stress test for uniform rounding. The head starts with normal draws of standard deviation 0.16. These choices limit the conclusions about other weight distributions.

Training uses 110 full batches with adaptive first and second moments, decay factors 0.9 and 0.999 and rates 0.014 for E and 0.004 for h. The temperature starts at one. After epoch 60 it falls by 0.01 per epoch to 0.6. After epoch 65 the loss adds 0.03 times the vocabulary mean of the squared positive part of six minus the current top-two gap. The learner itself chooses those two scores.

The saved reference weights use a fixed grid of spacing 2⁻²⁰. The deployment scores are integer multiples of 2⁻⁴⁰. The decoder chooses the earliest maximum. Because the router has no dependence on the current state, the engine can score each raw ID once on loading the weights. The resulting route cache contains only learned predictions.

## Controls and sampling

Every method sees the same 200 examples for each of seeds 0 through 9 in each task. The first 140 graph examples have length two or three. The other 60 have length four through 16. Addition always uses four through 16 tokens. The first 112 examples each end with a different raw ID, which ensures coverage without marking any symbol as noise.

Each test word is a fresh draw from the raw vocabulary. The sampler rejects duplicates and training words within that fit. Length counts raw tokens, including noise. Length 16 tests the training range. The six longer lengths test extrapolation. Each length has 200 trials per task and seed. Paired methods reuse identical words.

The soft control uses the same initialisation, updates and parameter count, with constant temperature one and no gap penalty. It propagates distributions until readout. For addition it predicts each digit or skip from the current carry distribution and propagates the unrounded carry distribution. The final carry is its most probable value.

The attention control pools past values using learned token scores, a learned bias at the current position and fixed rates of decay with distance. The multilayer perceptron uses recent one-hot positions, a normalised histogram of the older inputs and one nonlinear hidden layer. Each control matches the parameter count in the first table exactly. These two controls learn the output directly.

Both controls train for 25 epochs in batches of 32 with adaptive moments. Their rates are 0.009 and 0.018 respectively. They use cross entropy for final outputs. For addition they sum over blank placements and predict the final carry separately.

The parameter match leaves differences in structure and optimisation. On 8,000 training examples attention solved 5,822 and the perceptron solved 7,582. Both bridge variants solved all 8,000.

## Complete answers by length

Each entry counts successes out of 8,000. The first column of results covers four settings with identical counts at every length. RTN means rounding to the nearest uniform grid point with a separate scale for each tensor.

| Tokens | Discrete, soft and both guarded rates | Attention | Perceptron | RTN 3 | RTN 4 |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 16 | 8,000 | 333 | 268 | 517 | 1,495 |
| 32 | 8,000 | 329 | 285 | 625 | 1,651 |
| 64 | 8,000 | 312 | 256 | 653 | 1,764 |
| 128 | 8,000 | 309 | 296 | 680 | 1,771 |
| 512 | 8,000 | 327 | 295 | 647 | 1,765 |
| 1,024 | 8,000 | 339 | 272 | 667 | 1,797 |
| 2,048 | 8,000 | 344 | 276 | 691 | 1,747 |

Random pointer maps can merge different starts. The number of actual hops can also be much smaller than the raw length. Separate checks force 8,192 successive hops and a carry that propagates through 8,192 columns. Other checks cover noncommuting swaps, a triangle, pure noise, empty input and lengths just below powers of two.

## Compression and isolation

Uniform rounding uses the absolute maximum divided by 3 or 7 as the step. A single large feature can round almost every ordinary feature to zero. Clipping before rounding is an important control since the scoring function already clips each feature.

The gate measures population kurtosis, the fourth central moment divided by squared variance. It uses W80 up to 50 and vector quantisation (VQ) above 50. Ten of the 40 fits use W80 and 30 use VQ. The threshold is a design choice. The run does not establish its optimality.

W80 folds a pair into the sector x ≥ y ≥ 0 by taking magnitudes and ordering them. The code stores two signs and a swap for each pair. A learned dictionary of 80 pairs represents direction and radius together. Restoring swaps and signs preserves the radius. A nonzero reconstructed block divided by its norm gives its spherical direction.

All 640 possible labels for one independent pair would cost more than four bits per weight. This version shares a seven-bit centre index across consecutive folded pairs. For a group of folded pairs the best shared centre is the one nearest their mean, since the sum of squared distances differs from the squared distance to the mean times group size by a constant.

VQ instead learns centres for signed pairs directly. Both methods seed centres in proportion to the squared distance to the nearest existing centre, then repeat assignment and averaging ten times. They round the centres to 16-bit coordinates and assign the codes again.

| Backbone size | W80 pairs per index at 3 / 4 bits | VQ index bits per pair at 3 / 4 bits |
| --- | ---: | ---: |
| Below 10,000 | 6 / 3 | 4 / 6 |
| At least 10,000 | 3 / 2 | 5 / 7 |

Each packed backbone includes 20 bytes of framing and four bytes per dictionary entry. The outer file adds eight bytes and four bytes per protected head weight. All counts include padding. The size check divides actual file bits by all learned parameters. Each file fits its own budget. The protected share ranges from 0.0446% to 1.1765%.

| Quantity | 3 bits | 4 bits |
| --- | ---: | ---: |
| Pooled bits per parameter | 2.600033 | 3.633970 |
| Largest file rate | 2.980031 | 3.907834 |
| Smallest signed gap after compression | 5.889950 | 6.290868 |
| Largest absolute score change | 2.230062 | 0.881060 |
| Fits passing the margin check | 40 of 40 | 40 of 40 |

The isolated head retains its reference weights. A second check rejects a packed image if twice the largest change in any score reaches the original minimum gap. The check uses the original winners and requires no answer labels. The separate audit tests the winners against the reference actions.

## What caused a failure

A positive signed gap means the intended action beats every rival. At zero an earlier rival can win the tie. Below zero some rival has overtaken the intended action. The failure table counts each wrong token once, distinguishing the last two cases. A wrong action need not change the final answer. For example, later flips can cancel a parity error.

| Rounding | Fits with wrong routes | Tokens lost on a tie | Tokens outscored | Fits with all routes intact |
| --- | ---: | ---: | ---: | --- |
| 3 bits | 39 | 1,122 | 191 | Boundary seed 3 |
| 4 bits | 35 | 896 | 383 | Boundary seeds 2, 3, 5, 7 and pointer seed 6 |

For pointer seed 0 at three bits, 18,713 of 18,720 features rounded to zero. Nine tokens lost a tie and five were outscored. The signed gap fell to −44397/262144. Of the 200 words at length 2,048, 41 still produced the right endpoints.

| Control at length 2,048 | 3 bits | 4 bits |
| --- | ---: | ---: |
| Uniform backbone, preserved head | 723 | 1,751 |
| Gated backbone, head rounded on the joint maximum | 267 | 1,558 |
| Gated backbone, head rounded on its own maximum | 8,000 | 8,000 |
| Gated backbone, preserved head | 8,000 | 8,000 |
| W80 alone or VQ alone, head rounded separately | 8,000 | 8,000 |
| Clipped uniform rounding | 8,000 | 8,000 |

Holding the compressed backbone fixed, using the joint maximum can erase the entire scoring vector. Restoring its precision or giving it an independent scale fixes that failure. Preserving the head alone does little for a backbone whose useful features already vanished. Only the guarded files are used for the reported storage rates.

## Numerical and formal checks

The largest absolute discrepancy in the central finite differences was 2.558 × 10⁻⁹. The bridge test perturbs 12 coordinates with large gradients in each weight block, with and without the gap term. It uses four training words per fit. Attention and the perceptron use directional differences in each active block. The step size is 10⁻⁵.

For seed zero in each task, an independent dense matrix implementation repeats two updates over all 200 examples. The second update exercises the temperature and gap term. Maximum differences were 7.11 × 10⁻¹⁵ for loss, 5.28 × 10⁻¹⁶ for gradients and 8.37 × 10⁻¹⁴ for updated weights. The comparison covers the first two test updates. It does not compare every later optimiser step.

An independent packet reader reconstructs every score in 120 files. It checks the integer dot products against array arithmetic and checks margins as exact fractions. The two decoders agreed on all scores. The independent executor also agreed on all 360 probe words at each stored precision. The probes include lengths 4,096 and 8,192.

The proof file imports only the base definitions. Its 23 general theorems and 120 concrete checks each report no axiom dependencies. The concrete tables add 2⁵² to each scaled score, preserving all differences. The tests reconstruct the source of these checks from the saved weights and reject a stale table.

* `router_margin_sound` compares scores at the same state and token. If each changes by at most ε, a competitor can gain at most 2ε on the leader. A strict reference lead above that amount rules out a changed maximum. Induction preserves every emitted value and the final state for any finite input.

* `Table.sound` turns a successful check of the finite table into trace agreement for any word of valid token indices. Each concrete theorem checks one complete table against its reference indices. This direct check also works when a conservative perturbation bound would be inconclusive.

* `Scan.all_prefixes` proves equality with sequential execution at every prefix. The composition law keeps encounter order. The examples cover pointer maps, permutations with inverses on five points, four-bit boundaries and carry maps. `Scan.routed_prefix` combines score stability and the ordered scan for a router independent of state.

* `Scan.parallel_depth` counts two tree traversals and a final update. With independent branches and constant cost per table operation the depth is 2d + 1, where d is the least natural number with 2ᵈ ≥ L. The measured implementation uses serial loops across each level. The bound concerns the dependency graph.

* `Witness.divergence` gives a two-action counterexample with ε equal to one. Scores (0, 2) become (1, 1), losing on a tie. Scores (0, 1) become (1, 0), losing strictly. A single incorrect parity flip followed by any number of unchanged identity steps reverses every emitted bit. A small gap permits failure without forcing it.

The proofs begin at the supplied scores and operation semantics. The optimiser, byte decoder, floating point arithmetic and compiled executable remain outside the proof. The margin bound is on score errors. An entrywise bound on weights requires a conversion to score units.

For this head, a bound follows by adding and subtracting the dot product of the original head with the new clipped features. The absolute change is at most the sum of absolute head changes plus the original head’s absolute sum times the largest change in a clipped feature. Direct score differences give a tighter test for these finite vocabularies.

## CPU measurements

Each entry gives the median across tasks of the median of five runs in millions of raw tokens per second. Each run processes 1,048,576 tokens by repeating a word from seed zero. All modes read the same word and include output checksums. These single-thread measurements depend on the host and its load.

| Tokens | Score and stream | Cached stream | Cached batch | Peak MB in the same order |
| ---: | ---: | ---: | ---: | --- |
| 1,024 | 36.750 | 331.351 | 66.314 | 0.668032 / 0.008824 / 0.025256 |
| 4,096 | 90.686 | 255.092 | 60.022 | 0.680320 / 0.033400 / 0.098984 |
| 8,192 | 107.549 | 192.224 | 90.883 | 0.711576 / 0.066168 / 0.197288 |

The first mode starts with the unpacked three-bit checkpoint and recomputes all token scores once per word. The cached modes start with the selected actions. File reads and dictionary expansion are outside all timings. The stream updates a fixed state. Batch uses an array of transition maps padded to a power of two and an exclusive prefix scan to recover each incoming carry.

Peak MB gives the largest live numeric array budget over the four tasks, divided by one million. Counts include the inputs, reserved outputs, route cache and transition tables. Batch adds padded maps and temporary maps. The first mode includes expanded weights and the larger of score and output storage. The figures exclude allocator bookkeeping, object headers, unused experiment data and runtime memory.

## Reading the package

The recorded run used a 64-bit x86 CPU, compiler version 16.2.1, Python 3.14.8 and NumPy 2.5.4. Sampling uses the C++ standard library. Compiler contraction of floating point expressions is disabled.

The file name in `results/models` gives the task, seed and rate. Zero denotes the uncompressed reference. Files store a task byte and weights, with checksums to detect damage. A reference symbol table is unnecessary for prediction. The suite rejects damaged or truncated files, invalid rates, invalid tokens, excess training lengths and score ties.

| File in `results` | Contents |
| --- | --- |
| `training.csv` | Parameter budgets, training counts, losses and difference checks |
| `accuracy.csv` | One paired count per setting, length, task and seed |
| `routing.csv` | Kurtosis, codec, score bounds and each mistaken token as ID / intended action / selected action |
| `failures.csv` | Uniform rounding errors by seed, including zero counts and exact gaps |
| `scores.csv` | Integer score numerators with denominator 2⁴⁰ and reference indices |
| `probes.csv` | Raw inputs with reference, streaming and batch answers |
| `summary.json` | Totals by length and exact margin fractions for each stored file |
| `gradient_parity.json` | Maximum differences for the two independent update checks |
| `throughput.csv` | Timings, repetition counts, array bytes and output checksums by task |

The reproduction script checks file digests, rebuilds in a temporary directory, retrains the models and checks the saved results. It runs the address and undefined behaviour checks on seed zero across all tasks and lengths, with two trials per main length. A clean build treats warnings as errors and replays the proof module from scratch.
