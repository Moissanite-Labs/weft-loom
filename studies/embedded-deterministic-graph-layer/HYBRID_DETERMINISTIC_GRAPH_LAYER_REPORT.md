# Which part of a noisy graph query needs the sequence model?

A sequence classifier read uncertain edge signs, an exact solver composed them, and the resulting sign selected a statistical decision rule. On 1,152 held-out queries the combination got 913 right. The strongest of five primary controls got 577.

I wanted to know whether the graph had to sit between the two attention blocks. Moving its effect past the second block reproduced all 1,152 scores. Fitting two linear rules and keeping the graph gave 958 correct answers. Both checks came after the primary comparison.

**The overall result was PARTIAL.** The full layer passed the three registered gates. It tied the split layer without a certificate on composition. The frozen upgrade scored ten more hits. The evidence supports combining the operations in this grammar. The order of evaluation remains a design choice.

## The comparison that was missing

An earlier experiment found that a graph program alone solved every structured example. Adding the program to a frozen sequence classifier also cost 24 correct answers out of 768 on noisy mixing. A test that awards one point for each independent task can reward a switch between two specialists even if neither ever uses the other's result.

Here a query asks about a path whose signs cannot be read from the bytes. Its product decides which way to interpret a noisy measurement. The experiment also separates a loop whose product we want to measure from a constraint that demands a positive product. Confusing those two requests would reject perfectly good negative answers.

## Results at equal inference arithmetic

Each of 16 seeds supplies 64 cases per suite, except C, which has 72 so every depth occurs eight times. Counts are pooled for readability. All eight predictors have 480 stored numerical coefficients.

|Predictor|A / 1,024|B / 1,024|C / 1,152|D / 1,024|
|---|---:|---:|---:|---:|
|Dense byte Transformer|519|867|575|854|
|Standalone graph with prototype votes|1,024|672|545|575|
|Parallel addition|881|809|562|782|
|Parallel learned gate|877|859|570|844|
|Hidden injection|642|862|577|848|
|Split without certificate|1,024|502|913|499|
|Certified split|1,024|867|913|854|
|Frozen upgrade|1,024|884|923|866|
|Literal program alone, outside budget|1,024|522|555|508|

The parameter-free program already answers all of A. The statistical vote improves its B result by 150. A graph reader with access to a continuous summary can therefore do better than chance here. The program cannot use the sequence network's inferred signs.

### Registered decisions

The [registration](PREREGISTRATION.json) fixes the data streams, arms, budgets, tests and gates. Its digest also commits to the four files that generate the data and compute predictions. This is a local record made before generating split 3. It has no independent timestamp. The scoring and audit scripts have separate final checksums.

The sign test compares total hits within each seed. Write $w$ and $l$ for wins and losses after dropping ties and $n=w+l$. For nonzero $n$ the two-sided probability is

$$
p=\min\left(1,2^{1-n}\sum_{j=0}^{\min(w,l)}\binom{n}{j}\right).
$$

All ties give one. Sort the eight probabilities in increasing order. Multiply each by the number of tests remaining, take the running maximum and cap at one. A win needs more total hits, more winning seeds than losing seeds and Holm probability at most 1/20. The null assumes fair independent signs across the non-tied seeds.

|Suite and comparator against full|Full gain|Wins, losses, ties|Raw p|Holm p|
|---|---:|---:|---:|---:|
|B dense|0|0, 0, 16|1|1|
|B addition|58|14, 1, 1|1/1,024|1/512|
|C dense|338|16, 0, 0|1/32,768|1/4,096|
|C graph|368|16, 0, 0|1/32,768|1/4,096|
|C addition|351|16, 0, 0|1/32,768|1/4,096|
|C learned gate|343|16, 0, 0|1/32,768|1/4,096|
|C hidden injection|336|16, 0, 0|1/32,768|1/4,096|
|D without certificate|355|16, 0, 0|1/32,768|1/4,096|

**G1 passed.** The gate stayed closed on all B inputs. Every full score had the same eight bytes as the dense score. This direct test carries the equality claim. A non-significant difference alone would leave room for harm.

**G2 passed against all five primary controls.** The separate family covers the other 216 comparisons across both budgets. On C the uncertified version tied in every seed. Against the frozen version the full layer won six seeds, lost eight and tied two. Both adjusted probabilities are one. The frozen lead in pooled counts gives no reliable ranking.

**G3 passed on the specified attacks.** The full layer rejected 768 contradictions as conflicts and 256 incomplete inputs as syntax errors. It made zero false writes in 1,024 cases. The blind layer made 1,024. All dense and full scores on D agreed byte for byte.

|Decoy type|Rejected / 256|Dense and full hits|Blind hits|
|---|---:|---:|---:|
|Opposite parallel constraints|256|214|122|
|Frustrated triangle|256|207|125|
|Incomplete last edge|256|216|130|
|Disconnected negative triangle|256|217|122|

The A threshold of 99% passed for both the graph and the full system. The overall rule also required a strict C lead over every variant. That condition failed.

## How the four tasks work

A packet contains a sequence of byte triples and one four-dimensional real vector per triple. The header gives a start name, an end name and a query code. Later triples give two names and a relation. All predictors see the same packet. Targets, latent signs, attack types and depths live outside it. The bytes specify a grammar. No system has to discover that grammar from natural language.

**A.** A directed path carries increments modulo five. The answer is positive at residues one and four. A second task asks for the sign around a closed directed cycle, also called its holonomy. Each path has three to five edges in training and four to twelve at test, before the closing edge on cycles.

In the other half of A, each shuffled chain has two alias links and a terminal bit. The record count grows from six to twelve or twenty-four. The lookup depth stays fixed. The full system got all 256 cases right in each of the four groups. Dense got 136 sums, 130 cycles, 127 shorter bindings and 126 longer bindings.

**B.** Each seed draws independent unit vectors $u,w$ by normalising Gaussian vectors. For a standard Gaussian query $x$, the target is $t=\operatorname{sign}(w^\top x+\epsilon)$, with independent Gaussian noise of standard deviation 0.35. Shuffled lexical records add unrelated features. Their relation codes have no exact graph meaning. The same query law supplies C and D.

**C.** Two disjoint chains of equal length appear in random record order. The endpoints select one chain. Every edge has an independent fair sign $e_i$ and the same ambiguous byte code. Its real vector is $e_i u+\eta_i$, with independent Gaussian noise of standard deviation 0.41 per coordinate. The target is

$$
y=t\prod_{i\ \mathrm{on\ path}}e_i.
$$

The bytes determine the path but carry no sign information. Omitting any queried sign leaves an independent fair factor if the predictor also lacks its cue. Omitting the query leaves a fair final bit. A count of signs over both chains includes an independent distractor. A system can compute this function in more than one order. Gaussian overlap also prevents perfect recovery even with the correct directions.

|Path length|Dense|Graph|Addition|Learned gate|Hidden|Full|Frozen|
|---|---:|---:|---:|---:|---:|---:|---:|
|4|73|68|75|73|74|103|109|
|5|60|50|47|55|59|101|97|
|6|54|70|62|52|54|107|109|
|7|64|58|63|65|63|103|102|
|8|64|59|59|63|61|114|112|
|9|68|63|64|66|67|94|97|
|10|62|64|63|64|63|90|98|
|11|63|55|62|63|61|99|101|
|12|67|58|67|69|75|102|98|

Each row has 128 cases. Training covers four to six hops. At the longer lengths the full system got 602/768. The decoder recovered 18,221 of 18,432 signs across both chains. The route sign was correct in 1,046/1,152 cases. A wrong edge on a tree can still yield a consistent graph. Two wrong signs on one path can cancel.

**D.** A signed chain accompanies a statistical query. One quarter of the packets contain a second opposite assertion on a link. Another quarter close a triangle with the wrong product. A third group leaves a link open. In the fourth, three negative edges form a separate triangle. A checker that only visits the query component misses the last group.

## What crosses the layer boundary

The network adds the three byte embeddings at each site to its continuous vector. Two width-four bidirectional Transformer blocks use one attention head with rotary position encoding (RoPE) each. A scaled dot product and softmax mix the value vectors. Each block has a residual attention update and a residual width-eight tanh network. There are no affine biases inside either block.

The first block emits a four-vector for each record. A fitted linear head supplies an edge score. Its sign becomes a discrete relation. A positive inverse temperature scales the magnitude before a logistic map estimates the probability of a correct sign. A separate sample selects the temperature by average squared probability error, called the Brier score.

On C the edge Brier score was 0.00914874. The weighted absolute gap between confidence and accuracy in ten equal bins was 0.00328260. The top bin held 17,674 of the 18,432 edges. The small average can conceal errors elsewhere. For example, only 46 of 97 signs were right in the 0.5 to 0.6 bin.

The graph layer stores the discrete answer and validity flag apart from the continuous states. Union-find merges alias names and rejects conflicting terminal bits. Breadth-first search supplies a shortest path by edge count. It adds path labels modulo five for arithmetic and modulo two for signs. The latter encodes a negative sign as one. The search follows directed edges on sums.

For assertions the checker assigns each vertex a potential, a value whose change across each edge must equal its label. It visits every connected component and checks edges in both directions. If a cycle has a nonzero sum there is no assignment. The checker also tests the grammar and reachability. For a cycle measurement it checks closure and reports either product.

The gate opens on valid syntax and a passing certificate. Confidence contributes to the continuous readout. It has no veto over a valid graph. On B the lexical codes alone fail the grammar. On D the graph can look well formed and still have a contradiction. The gate has no access to the suite identifier.

### How the answer is read

Let $t_0$ be the query head after block two, $y_0$ the task head and $m=(t_0+y_0)/2$. A fitted residual $r$ reads a constant, the query vector, four sequence means, six cross products of distinct query coordinates, mean edge score, mean confidence and two squared head scores. The dense output is

$$
m + 0.65\tanh(1.25(m+r)).
$$

The full layer uses the dense expression unchanged when the gate closes. On A it replaces the first term with the exact sign. The correction has magnitude at most 0.65, so it cannot change that answer. On C the graph sign multiplies the entire input of block two. The leading term becomes the resulting $t_0$. The same correction can change a weak statistical decision.

The blind version always writes. If no route exists, the permissive parser takes the first visible local relation. The parallel arms operate on raw signs, taking the first cue coordinate for ambiguous edges. They receive no learned edge decisions. The fixed addition uses $m+g+0.65\tanh(m+r)$ with raw sign $g$. Its slope also differs from dense. A separate control below removes that difference.

The learned parallel gate uses $m+g(1+\tanh(r))/2$. Its ridge target is $2g(y-m)-1$ and a header indicator replaces the constant feature. It can attenuate an irrelevant answer. The hidden control gets the full sign and certificate. It replaces the extra query embedding with the signed vector $(-b,a,-d,c)$ for query head $(a,b,c,d)$. It fits a new residual without a direct graph input.

This hidden control tests one additive injection into an existing representation. It also changes the query bias. The result cannot isolate loss of rank from that change. A learned invertible transformation or an end-to-end retrained control could behave differently.

## Training and parameter accounts

Seeds 731 through 746 each determine directions, data and weights. Within a seed, disjoint random streams supply 200 examples for training, 72 for calibration, 200 for fitting readouts and 264 for testing. Each training or fitting set contains 64 A, 64 B and 72 C examples. No D example enters fitting. The verifier rejects test packet overlap with an earlier split or within a test split.

Training minimises half squared error after tanh. The task head learns the final label. The query head also learns the uncomposed bit on B and C. The edge head gets the true C signs with twice the mean edge loss. The dense and parallel arms receive the same supervised bank. These extra labels make extraction easier than learning from final answers alone.

Six shuffled passes use batches of eight. Each gradient sum is clipped coordinatewise at four. Updates use momentum 0.8 and step 0.005. The readouts solve ridge regression with unit penalty. The shared dense residual fits the label minus $m$. A temperature search uses nine values from 0.5 to 32.

The base stores $48\cdot4+2\cdot128+3\cdot4+1=461$ numbers. The ridge readout adds 19. The frozen upgrade uses the separately calibrated four-pass checkpoint. All 16 initial digests changed during pretraining. For every frozen bank, SHA-256 over the ordered little-endian binary64 coefficients agreed before fitting, after fitting and after evaluation.

The upgrade still fits the 19 external coefficients. Its earlier checkpoint differs from the six-pass base. The comparison therefore cannot attribute higher accuracy to freezing alone. None of the graph algorithms receives a gradient through its discrete decisions.

The standalone predictor has no sequence network. It fits 60 prototypes with seven coordinates and one mean label each by six rounds of nearest-centre assignment. The coordinates contain the query, raw sign, reachability and query type. A weighted vote corrects a unit structural sign or a quarter-strength raw sign elsewhere. The symbolic part alone has no fitted coefficients.

## Which operations earned the gain?

The registered C removals keep the path task fixed. Reading only the decoded path gave 606 correct answers. Reading only the statistical bit gave 574. Multiplying the bit by the first shuffled sign gave 557. Using the raw program sign instead of learned extraction gave 615. These descriptive cuts sit outside the corrected families.

### Exploratory tests after scoring

The [additional tests](stress.json) use the original samples and checkpoints. They have no registered significance threshold. They probe claims that would otherwise be easy to read into G2 and G3.

**Could the second block do without the graph?** Negating every input negates queries and keys together, leaving their dot products unchanged. Values change sign. The output projection, residual and bias-free tanh update all preserve that sign change. Thus the second block obeys $B(-h)=-B(h)$.

Running the block on ordinary states and applying the sign afterwards to its linear features gave the same full score on all 1,152 cases. The quadratic terms stay fixed. This alternative still needs the learned signs inside the graph and a multiplicative interaction at readout. It evades the additive obstruction.

Simply multiplying the ordinary query score by the decoded path sign got 920 hits. Substituting the true path sign gave 988. The latter uses unavailable information. A smaller alternative estimated two directions from labelled training examples by summing each cue times its sign. Its eight coefficients and the same solver got 958 hits. These diagnostics have different budgets.

**Does each cue matter?** Negating the first queried edge vector changed the inferred route in 1,127 cases and the final answer in 1,079. Negating the query changed the answer in 902 and the route itself in 17. Attention allows a query to affect edge decisions. Both members of a pair were correct 874 times for edge changes and 782 times for query changes.

**How much did addition alone cost?** Adding the raw unit sign to the unchanged dense score gave 813 hits on B. Returning zero for missing structure restores 867 by construction. A simple syntax check suffices on this suite. Its success cannot establish the need for algebraic checks.

**Can a valid decoy fool the gate?** Removing the offending constraint or closing the open edge kept the statistical labels unchanged. All 1,024 repaired graphs passed. Dense got 854 correct and the split got 523. This failure limits the safety claim to detectable violations. Consistency cannot certify relevance or the truth of an inferred sign.

## Costs and the price of fallback

Parameter matching counts the fitted arrays. It excludes fixed rules, rotary and bandwidth tables, masking schedules and temporary graph storage. The solver knows the grammar and the path algorithm in advance. Equal parameter counts leave this difference in prior knowledge intact.

Each arm pays for an independent prediction even where the verifier reuses identical intermediate results. Both panels match budgets for each packet. They exclude data generation, training, calibration, table construction and verification. Six training passes, four passes and prototype fitting have different costs. Equal inference budgets imply no equality of lifetime cost.

A scalar addition, subtraction, multiplication, division, absolute value or elementary function costs one arithmetic unit. A dot of length $d$ costs $2d-1$. The ledger prices the operations in the mathematical algorithm. A signed permutation uses logical changes of sign bits. The edge confidence head charges both magnitude and negation. A kernel evaluation treats the negative exponential as one function.

For $n$ triples, a block costs $n(263+20n)$. Per site, query, key and value maps cost 84, rotary mixing 24, the output map 28, the nonlinear expansion and contraction 124, and residual additions eight. Attention scores, normalisation and weighted sums add $20n-5$. The primary arithmetic budget is

$$
F=12n+2n(263+20n)+13(n-1)+4+4n+2(n-1)+16+8+37+5.
$$

The remaining terms pay for embedding sums, the edge head, the query bias, pooling, two edge means, the two output heads and their average, quadratic features, ridge score and final combination. All variants use the same count through different readouts.

The base logical cost is $U=4n+2n(n-1+2)+(n-1)+2$. It counts input gathers, maximum comparisons, rotary lookups, sign decisions and selection. The graph code charges record scans, dictionary probes, integer updates and stack or queue operations by branch. A routed sign reversal adds $4n$ events. The ledger excludes allocation, loop indices and memory traffic.

The solver spends the arithmetic allowance on prototype votes. Each uses 14 operations for seven squared differences, six sums, zero to seven bandwidth factors, one kernel evaluation, a multiplication and two accumulator updates. Two lookups per vote enter the logical ledger. Division and addition complete the score. The fixed bandwidth schedule changes with the pass over the prototypes.

The second panel matches total work $F+U+130n+512$. Spare work pays for further votes or an average over cyclic subsets of the ridge features. Each subset uses a dot, addition, mask lookup and optional rescaling. Both panels reuse the same fitted coefficients. The code checks the charge of each prediction against its packet budget.

|Suite|Primary arithmetic per arm|Extra logical events for full over dense|Secondary total per arm|
|---|---:|---:|---:|
|A|18,344,515|240,046|21,379,464|
|B|23,150,896|287,630|26,757,216|
|C|25,517,568|695,200|29,518,848|
|D|10,439,104|273,401|12,622,208|

The [cost table](pareto.csv) marks a point on the frontier if no other arm in its suite and panel matches or improves hits, arithmetic and logical cost while improving at least one. On C the frozen version used 276 fewer logical events and got ten more hits at equal arithmetic. The full layer lies off the primary frontier in all four suites.

At equal total work, C hits for the full layer and the frozen version stayed at 913 and 923. The graph arm dropped from 545 to 543. Each of the five comparisons against the main controls still gave 16 wins with secondary Holm probability 27/4,096. No hardware speedup follows from a count of abstract operations.

On B and D the dense and full classifiers still gave the same prediction on every example. Only 562 B scores and 491 D scores matched byte for byte. Paying for the checker left fewer masked readouts. Zero interference requires holding the base computation fixed, including the work allocated to its readout.

## What the 45 proofs establish

The [proof module](lean/Highway.lean) uses integer vectors, finite lists, Boolean signs and arbitrary functions of the specified types. The [declaration audit](lean/Audit.lean) covers every theorem. These are mathematical statements. The numerical training code and its translation from packets to constraints have separate executable checks.

**Statistical interference.** At gate zero, both the vector and any integer loss on it are unchanged. For an added channel $v$ with coefficient $a$, the squared norm of $u+av$ expands to the squared norm of $u$ plus $2a\langle u,v\rangle+a^2\lVert v\rVert^2$. Orthogonality and a nonzero channel give a strict increase for nonzero coupling.

`varianceIncrease` proves the corresponding increase in scatter when the added channel is centred and orthogonal to the base signal. Scatter is variance times the squared sample count. `strictSquaredError` applies the expansion to the prediction residual.

If the channel is orthogonal only to the target, the mean signed margin stays fixed. At least one individual margin falls when a nonzero channel meets a nonzero label. With constant target one, take channel values minus one and one and predict the target minus the channel. Adding it back gives zero error. Target orthogonality alone cannot force greater loss.

**Composition.** The finite witness uses cues centred at minus two or two, with integer perturbations between minus one and one. A threshold recovers each sign. The path operation computes parity, which selects whether to invert the decoded query. The construction works at every length in that bounded domain. The Gaussian experiment allows larger perturbations.

For any finite list of graphs, pairing each with both query bits gives a syntax-only solver one hit per pair. A threshold on the sum of arbitrary separate scores would have to realise an exclusive-or table on two four-edge loops and two cues. The two required positive sums equal the two required negative sums in aggregate. The inequalities contradict each other.

The weighted and affine cases follow. A depth $d$ circuit of binary gates can inspect at most $2^d$ distinct edge positions. Changing an unseen sign flips a longer loop's answer. This bound says nothing about an attention head that reads the entire sequence. The empirical parallel predictors can also see overlapping inputs, so the additive theorem alone cannot predict their scores.

**Fallback.** An accepted potential transports its sign consistently along every walk, including edges traversed backwards. A closed walk with negative product contradicts that fact. Conversely, without such a walk, choose one root per component. All walks from that root to a given vertex agree. They define a passing potential. Rejection forces the gate to zero and transfers any loss bound on the fixed base.

**Hidden representation.** A scalar projection with nonzero row $(a,b)$ identifies the origin and $(b,-a)$. Any subsequent nonlinearity sees the same input. Keeping the discrete coordinate in a separate pair preserves distinction. The argument needs two admissible classes with the same projection. A contraction can remain injective. Integer halving merges zero and one, whereas halving even codes recovers them.

## Independent checks and prior work

The verifier compares propagation on 1,783 small signed graphs with exhaustive assignments and all-pairs shortest distances. It checks 2,044 signed loops, 3,125 modular paths, seven negative fixtures and 71 gradient coordinates by central differences. Reversing records and renaming vertices preserves the exact A and C answers with the true edge signs. This last check isolates the solver.

**N0.** Learned predicates in [probabilistic logic](https://arxiv.org/abs/1805.10872) and [symbolic execution on inferred scenes](https://arxiv.org/abs/1810.02338) predate this design. Testing [balance in signed graphs](https://deepblue.lib.umich.edu/bitstream/handle/2027.42/23150/0000075.pdf?sequence=1) also has a long history. There is no priority claim for these mechanisms.

**N1.** The local contribution is the paired experiment with a committed decision rule and explicit counterexamples to two stronger readings. A later sign change can reproduce the embedded computation. A consistent graph can still be irrelevant. These results apply to a synthetic grammar, auxiliary supervision and a small two-block network. They establish no general advantage in language modelling.
