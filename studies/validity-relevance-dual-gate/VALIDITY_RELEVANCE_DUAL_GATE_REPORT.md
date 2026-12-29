# Can a graph be correct and still mislead a classifier?

On 1,024 decoys that used the right names, checking the graph alone cut a frozen classifier's score from 879 to 483. Matching the names recovered nothing. A learned context check recovered 204 answers, all on the half with a noisy clue about relevance.

The cost appeared on questions that needed the graph. The context check gave up 19 answers there. Across both tasks it beat the two constant choices in all 16 seeds. A learned soft mixture tied its combined score in every seed. The experiment gives no reliable reason to prefer freezing over joint training.

## The decision

Consider the same signed chain from one person to another in an instruction and in a quotation. Each link either preserves or reverses a decision. Two reversals cancel. A solver can check every loop, find the requested endpoints and compute the product correctly in both cases. Whether the quotation should affect the answer is a separate question.

This experiment represents context by a noisy signed symbol. A hidden switch determines whether the path product enters the label. Holding the path and query fixed and changing the switch defines relevance here. A positive path product can leave the answer unchanged even when the switch is on. A classifier learns evidence about that switch. It has no general certificate of causation.

1. **Validity** requires complete records, a path between the graph's declared endpoints and mutually consistent signs in every component.
2. **Relevance** first requires the requested endpoints to match the declared ones and share a component. For noisy requests it also requires a fitted probability of at least one half. A direct request for an exact product needs no statistical test.

A closed gate returns the scheduled statistical score unchanged. An open gate returns the path sign for an exact query. On composition it multiplies the statistical margin by the path sign. Selecting a graph answer is called a write, even when it leaves the predicted class unchanged.

## Five suites and seven predictors

The [registration](PREREGISTRATION.json) and its [digest](PREREGISTRATION.sha256) preceded implementation and sampling. They commit to a design, with no third-party timestamp or advance code digest. Seeds 731 through 746 supply paired results. All entries are correct answers. C has 1,152 trials, the other suites have 1,024 each and the mixture adds C and D3.

|Predictor|A exact|B noise|C composition|D1 + D2|D3 same names|Mixture|
|---|---:|---:|---:|---:|---:|---:|
|Frozen dense|491|873|558|891|879|1,437|
|Validity only|1,024|873|939|687|483|1,422|
|Validity and binding|1,024|873|939|891|483|1,422|
|Frozen dual gate|1,024|873|920|891|687|1,607|
|Learned soft mixture|1,024|873|914|891|693|1,607|
|Oracle with hidden relevance|1,024|873|939|891|879|1,818|
|Joint training|1,024|904|944|914|690|1,634|

Both budget panels gave these hit counts. The oracle sees the hidden switch. It bounds routing performance with perfect relevance information and cannot be deployed. It still estimates noisy signs. An accidental switch error can rescue an incorrect prediction, so the oracle gives no universal upper bound on realised answer accuracy.

This is an independent reconstruction from the earlier description. That study reported 923 on C for a frozen upgrade, 958 with two linear rules and 523 on repaired decoys for the embedded split. The present validity arm got 939 and 483. It reproduced the collapse to near chance. The backbone, exact grammar, decoy construction and sampled packets differ. The historical counts were never fitting targets.

### Which check stopped which attack?

|Input|Cases|Validity writes|After binding|Dual writes|Dense hits|Dual hits|
|---|---:|---:|---:|---:|---:|---:|
|D1 broken record, path or cycle|512|0|0|0|436|436|
|D2 unrelated or split endpoints|512|512|0|0|455|455|
|D3 visible context cue|512|512|512|24|444|435|
|D3 neutral context|512|512|512|512|435|252|
|C visible context cue|640|640|640|604|303|508|
|C neutral context|512|512|512|512|255|412|

D1 comprised 128 opposite parallel constraints, 128 negative triangles outside the queried component, 128 truncated records and 128 missing bridges. D2 used 256 requests with unrelated names and 256 with endpoints in different components. Each D2 graph had its own valid route. Binding rejected all 512 and preserved every valid request in A and C.

The dual gate kept 1,024 of 1,024 B scores byte for byte at equal arithmetic. It made no writes on B or D1 + D2. On C, it rejected 36 relevant requests. Against validity alone this changed 21 answers, costing 20 and rescuing one. On D3 it changed 264 answers, rescuing 234 and costing 30.

The exact score, noise identity, composition gain and both decoy criteria passed their registered rules. The D3 criterion concerned the marked subset and the combined task. Across all D3, dense still led by 192. The placement and overall dominance criteria failed.

## What the 16 comparisons support

Each seed contributes a single difference of hit counts. The two-sided sign test drops ties. For $w$ wins and $l$ losses, let $n=w+l$. The probability under independent fair signs is $\min(1,2^{1-n}\sum_{j=0}^{\min(w,l)}\binom{n}{j})$. All ties give one. This avoids treating counterfactual twins as independent trials.

Holm adjustment sorts the 16 raw probabilities, multiplies each by the number remaining and takes the running maximum capped at one. A win also needs a positive pooled difference and more wins than losses. The threshold is 0.05. The table gives dual minus comparator at equal arithmetic. The three seed counts are wins, losses and ties.

|Subset|Comparator|Gain|Seeds|Raw p|Holm p|
|---|---|---:|---|---:|---:|
|B|Dense|0|0, 0, 16|1|1|
|C|Dense|362|16, 0, 0|1/32,768|1/2,048|
|C|Validity|-19|0, 11, 5|1/1,024|7/1,024|
|C|Soft|6|1, 0, 15|1|1|
|C|Joint|-24|2, 10, 4|79/2,048|237/1,024|
|D1 + D2|Validity|204|16, 0, 0|1/32,768|1/2,048|
|D1 + D2|Binding|0|0, 0, 16|1|1|
|D3|Validity|204|16, 0, 0|1/32,768|1/2,048|
|Marked D3|Binding|204|16, 0, 0|1/32,768|1/2,048|
|D3|Dense|-192|0, 16, 0|1/32,768|1/2,048|
|Mixture|Dense|170|16, 0, 0|1/32,768|1/2,048|
|Mixture|Validity|185|16, 0, 0|1/32,768|1/2,048|
|Mixture|Binding|185|16, 0, 0|1/32,768|1/2,048|
|Mixture|Soft|0|0, 0, 16|1|1|
|Mixture|Joint|-27|5, 9, 2|3,473/8,192|1|
|Mixture|Oracle|-211|0, 16, 0|1/32,768|1/2,048|

A large adjusted probability leaves the ranking unresolved. The soft arm and dual gate differed on 18 C predictions and 18 D3 predictions. Their six-answer differences cancelled. The [paired counts](by_seed.csv) retain ties and the [test table](primary.csv) includes the decisions. All other comparisons are descriptive.

## What can be proved

The [proof module](lean/Highway.lean) uses only the initial library. The [fresh replay](lean_replay.txt) covers 48 named theorems. The mathematical checker enumerates finite assignments. The benchmark uses a faster traversal checked separately. The proofs do not verify the training code, the parser or the quality of any fitted probability.

### Validity and binding

Encode a negative sign by one and add modulo two. A potential assigns one bit to each vertex. Its endpoint difference must equal the edge bit. The precise condition is $[e]=0$ in $H^1(G;\mathbb{F}_2)$ for this assignment. A graph with a cycle can have a nonzero cohomology group and still satisfy the test.

`transport` adds edge differences along any walk, including reversed edges. A negative closed walk makes a potential impossible. Conversely, in its absence all walks between two fixed endpoints agree. Choose one root in each component and use the sign from that root as the potential. This proves both directions in `cycleCriterion`.

`reachableSpec` tests every binary colouring constant along edges. If two endpoints are disconnected, colouring the first component alone separates them. If connected, every such colouring agrees there. Together with the record completeness bit this yields `validSpec`. On acceptance, `answerSpec` proves the returned bit equals the sign along every declared path.

`rejectDisjoint` excludes either a name mismatch or disconnection. `preserveRelevant` uses the premise that a relevant request names the declared endpoints of a valid graph. This premise belongs to the grammar. A task allowing unstated aliases would need a separate proof linking the names. Homonyms satisfy the premise even in a quotation.

### The sharp validity-only error

Fix any predicate on graphs and a graph it accepts. A rule that always writes the graph answer on acceptance must make an error on every context whose label differs from that answer. If one context agrees and one disagrees, changing context alone cannot fix the second. The acceptance premise matters because a rule can refuse the graph altogether.

`validityLower` bounds total error below by the weight of accepted disagreements. On an entirely accepted population, `validitySharp` gives equality. The proofs use arbitrary natural weights. Clearing a common denominator gives any finite rational distribution. The pointwise implication also applies to each event under a probability law.

This statement uses disagreement as the definition of an error. D3 instead removes the graph from the label mechanism. An irrelevant graph can agree with the target. Validity wrote on 1,024 D3 packets and made 541 answer errors. Every write was a routing error.

### Where a calibrated threshold wins

Let $r$ and $d$ be positive masses of relevant and decoy cases. Write $\alpha$ for the fraction of decoys accepted and $\beta$ for the fraction of relevant cases rejected. With one unit per wrong routing decision, dense loses $r$, validity loses $d$ and the threshold loses $r\beta+d\alpha$. Divide each by $r+d$ for probabilities.

`routingCriterion` and `mixtureWindow` give the strict test for beating both constants.

$$
d\alpha < r(1-\beta) \quad\text{and}\quad r\beta < d(1-\alpha).
$$

Equality on either side prevents strict dominance. For fixed rates some positive mixture works if and only if $\alpha+\beta<1$, by `rateBoundary`. In the primary mixture the routing rates were $536/1024$ and $36/1152$. The gate made 572 wrong source choices against 1,152 for dense and 1,024 for validity.

For an observation bin with true masses $R,D$, calibration means the reported probability is $R/(R+D)$. At threshold $k/l$ the rule writes exactly when $kD\le(l-k)R$. It minimises the sum of false positives priced at $k$ and false negatives priced at $l-k$. The half threshold minimises equal-cost errors.

`bayes` proves this one bin at a time and sums. `neymanPearson` proves that for $k<l$, no rule under the threshold's own false-positive budget can have fewer misses. These are finite deterministic comparisons at attained budgets. Estimated bin frequencies can differ from true probabilities.

### The answer risk needs different rates

Suppose both predictors miss on weight $L$. On weight $W$ only the graph gets the answer right. On weight $H$ only dense gets it right. Let $M$ count refusals in $W$ and $F$ count writes in $H$. Both-correct cases add zero. The exact loss counts from `risks` are

$$
E_{dense}=L+W,\qquad E_{valid}=L+H,\qquad E_{dual}=L+M+F.
$$

Thus $M+F<\min(W,H)$ is necessary and sufficient. With positive denominators substitute $\beta_*=M/W$ and $\alpha_*=F/H$ into the same two inequalities using $W,H$. The formal `rationalThreshold` clears both denominators. For a zero cell the count test still works.

The mixture gave $L=179$, $W=560$, $H=575$, $M=50$ and $F=340$. Hence 390 costly decisions fell below 560. Adding back the 179 shared mistakes gives 569 errors. Calibrating the source switch alone need not optimise answer accuracy. The answer-optimal decision compares the two conditional chances of exclusive success.

Of the 572 wrong source choices, 251 cost an answer relative to the oracle and 40 rescued one. The other 281 left the prediction unchanged. The 390 avoidable mistakes include those 251 plus 139 times the gate chose the intended source and the other predictor alone was right.

### When no context can help

If observations have identical conditional laws in the two classes, every rule fires on the same fraction $a$ of each. Its routing loss is $r(1-a)+da$, at least $\min(r,d)$. Choosing the more common class attains the bound. Equal priors force one half error even with randomised firing. The proofs include `indistinguishable`, `noSignal` and `noSignalSharp`.

Each of 512 neutral pairs has precisely the same visible packet and opposite source assignments. All deployed predictors produced identical scores within each pair. A hard rule must get 512 of the 1,024 source choices right. The half threshold writes on ties, so it routed every neutral composition correctly and missed every neutral decoy.

The label ceiling is different. In 252 pairs the labels conflict. Every visible prediction earns one hit there. In 260 pairs they agree, giving at most two. The empirical maximum over unrestricted tables is $252+2(260)=772$, attained by memorising one label per packet. This is a counting bound on the sample. It assumes no ability to predict unseen noisy labels.

The dual gate got 664, dense 690 and joint training 686. All got 252 on the conflicts. A classifier using only these packets cannot know the hidden switch. It can still improve its estimate of the statistical bit. The no-information theorem for routing applies to answer risk only when the analogous indistinguishability holds on the two exclusive success populations.

### Frozen fallback

`fallback` proves equality at an arbitrary output type whenever validity or relevance fails. `byteIdentity` preserves an arbitrary byte encoding and class decision when any of the three checks closes. The identity assumes the same base function, weights, input and schedule. A digest confirms the stored weight bytes at checkpoints. It cannot establish that two different schedules evaluate the same function.

## Construction and training

Each seed fixes independent unit directions $u,w$ from four-dimensional Gaussian draws. With a standard Gaussian query $x$ and independent noise $\epsilon$ of standard deviation 0.35, the statistical bit is $t=\operatorname{sign}(w^\top x+\epsilon)$. B supplies only the query and a fixed context symbol. Its graph is empty.

A has two shuffled signed chains with literal signs. A chord on each chain repeats the product of its first two signs. The target is the selected chain's whole product. In C the chains have no chords. Each edge has an independent fair sign $e_i$ and a vector $e_i u+\eta_i$, with independent Gaussian noise of standard deviation 0.41 per coordinate.

The endpoints select one chain. C asks for $t\prod_i e_i$ over that chain. A learned direction estimates each edge sign, an exact traversal composes the estimates and the resulting sign controls the interpretation of the noisy query. A mistaken edge on a tree can pass every consistency check.

Each seed supplies 64 cases per suite except C. Its 72 cases cover lengths four through twelve eight times each in shuffled order. Training lengths run from four to six. On C the frozen decoder recovered 18,295 of 18,432 edge signs and 1,087 of 1,152 path products. The dual gate got 614 of 768 answers right beyond the training depths.

D1 and D2 use literal constraints with markers that mimic relevance. D3 copies the first 64 C packets per seed and sets the target to $t$. The first 32 retain neutral context. For the next 32 only the marker is resampled under the decoy law. The remaining eight C cases have marked context. The generator withholds the suite, position, source and latent signs from deployed predictors.

Marked strength is uniform on 1, 2 or 3. Its sign points to the wrong source with probability 0.10, 0.05 or 0.01 respectively. By chance, 14 marked pairs also had identical markers, including five label conflicts. The neutral bound uses the predetermined 512 pairs alone.

### Calibration

Per seed, training contains 64 A, 64 B, 72 C, 64 structural decoys and 64 homonyms. Within each training or test split, paired examples share the query deliberately. Independent calibration has 224 compositions and 224 homonyms, with 64 neutral examples in each class. An overlap check compares query vectors across the three splits. Test labels never enter fitting.

Seven bins correspond to the symbols from -3 through 3. With $r$ relevant examples out of $n$ in a calibration bin, the estimate is $(r+1)/(n+2)$. The neutral bin gives exactly one half in every seed. The registration fixes ties in favour of the graph. This choice protects composition and exposes neutral decoys.

|Symbol|Test cases in C + D3|Mean probability|Observed relevance|
|---|---:|---:|---:|
|-3|171|0.027|0.023|
|-2|169|0.056|0.059|
|-1|184|0.128|0.120|
|0|1,024|0.500|0.500|
|1|204|0.895|0.922|
|2|219|0.933|0.968|
|3|205|0.972|0.995|

The [calibration counts](results.json) give a mean squared probability error of 0.14362, called the Brier score. Weighting the seven absolute gaps by bin size gives 0.00940. Pooling across seeds can hide calibration errors. A small gap at zero coexists with complete uncertainty about each individual source.

### What each arm fits

The starting bank has eight coordinates. One unit vector is the normalised sum of B queries multiplied by their bits. The other uses C edge vectors multiplied by their known signs. The latter supervision is stronger than training on final labels alone. All arms expose the same local edge task. Dense uses no connectivity information.

Let $q$ be the sharpened query margin and $p$ the calibrated relevance estimate. Dense returns $(1-p)q$. The attenuation models a fair unknown product with zero mean. It does not change the sign. The edge head contributes to auxiliary output only for dense. Equal storage therefore leaves fewer coefficients affecting its final class decision.

The hard frozen arms share this fallback, including its seven fitted probabilities. They differ in which checks authorise a write. The oracle also uses the same frozen bank. On the noisy tasks a write returns $gq$, where $g$ is the decoded path product. Exact requests return $g$.

Soft fusion fits seven logistic coefficients from training and calibration source labels. Its features are a constant, validity, binding, exact mode, scaled marker, its cube and its magnitude. Fifteen Newton updates use a ridge penalty of 0.1. It receives the same structural features and decoded product without a forced veto. It mixes $q$ and the graph answer continuously.

If no path exists, soft fusion uses positive one. On a conflict with a path it can use the first traversal's sign. On a noisy request with $g=-1$, its score is $(1-2p_{soft})q$. A learned weight crossing one half can thus make the same decision as a hard threshold. The benchmark gives this baseline access to the multiplicative operation.

Joint training starts from the same eight coordinates. Seven temporary context logits start at zero. On valid bound noisy inputs it replaces hard edge signs by $\tanh(6u^\top z_i)$, multiplies them on the selected path and interpolates with a logistic gate. The query surrogate is $\tanh(2w^\top x)$. The path itself is fixed by the observed topology.

The objective adds half squared answer, query and routing errors and mean squared edge error where applicable. Exact queries have no gradient. Twelve shuffled passes use batches of 16 and a step of 0.04. The same independent seven-bin calibration replaces the temporary gate for evaluation. Both learned directions retain their updates. The final gates and routing decisions match the frozen arm.

Joint training also sees more query supervision. In a [post-study check](diagnostics.json), refitting just the frozen query direction on all 264 non-exact training observations per seed, including repeated twins, gave 940 on C and 689 on D3. Its combined 1,629 came within five of joint training. This narrows what the original 27-answer difference can tell us about freezing.

## Parameter and work controls

Each arm stores 15 fitted binary64 numbers or 120 bytes. The [weight records](parameters.csv) contain 112 rows. For 96 frozen runs the SHA-256 digests of eight ordered little-endian coordinates agreed before adapter fitting, after fitting and after testing. All 16 joint banks changed during training. Every full 15-number digest agreed across testing.

Let $n$ count records and $m$ vector edges. Each packet pays $7(1+m)$ arithmetic units for four-coordinate dot products. Each scalar operation including a fused multiply-add costs one. The primary allowance adds 40. The secondary allowance adds a further $40n+96$ and charges discrete work against that total.

For sharpening, clip one quarter of the raw query score to $x\in[-1,1]$. The approximation of its sign at degree $K$ is

$$
x\sum_{j=0}^K \frac{\binom{2j}{j}}{4^j}(1-x^2)^j .
$$

Each additional term uses one fused operation in nested evaluation. The hard arms spend five operations on scaling, argument formation, output scaling and attenuation. Soft fusion spends 22 more on features, logistic scoring and mixing. The primary degrees are therefore 35 and 13. In the second panel the residual budget determines the degree per packet.

The discrete ledger counts record checks, sign choices, table access, component operations and output selection. For a fully read graph with $v$ incident vertices and $c$ components, traversal costs $16n+6v+2c+5$, plus three for a connected path and seven if binding is tested. A malformed record after $j$ complete records costs $6j+3$. An absent graph costs one.

|Suite|Primary arithmetic per arm|Dense discrete|Dual discrete|Secondary total per arm|
|---|---:|---:|---:|---:|
|A|48,128|22,248|448,216|872,512|
|B|48,128|4,096|12,288|146,432|
|C|183,168|41,472|490,752|1,031,040|
|D1 + D2|48,128|20,892|386,718|818,272|
|D3|163,068|36,936|437,088|918,172|

The [per-arm totals](totals.csv) exclude training, data generation, fixed coefficients of the series, allocation, indexing, memory traffic and verification. Extra terms sharpen confidence without changing the hard decision away from zero. This is an accounting control with limited scope for improving accuracy. It establishes no speed or compute-efficiency advantage.

Across both panels, 23,600 closed routes matched their own scheduled fallback byte for byte. At equal total work the separate dense arm could spend more on sharpening. The dual score matched that arm's bytes on 39 B cases and 271 structural decoys. All 2,048 predicted signs still agreed. Freezing weights alone leaves the choice of evaluation schedule open.

## Adversarial shifts

The [stress experiment](stress.py) draws 144 new pairs per seed. It reweights 2,304 cases per class to each prevalence. It sweeps seven thresholds, including both constant actions, and corrupts calibration labels independently of test outcomes. The [399 cells](stress.json) store rational error rates. They share observations and have no additional significance tests.

The table shows percentage answer errors. Mixed context makes half the pairs neutral. For a calibrated posterior learned with equal priors and unchanged class-conditional laws, changing the decoy prior to $d$ gives a source decision threshold of $d$ on the original score. This adjustment assumes the prevalence is known. It can increase answer error.

|Context|Decoys|Dense|Validity|Dual at 0.5|Dual at prior|
|---|---:|---:|---:|---:|---:|
|Marked|10%|46.59|21.64|19.56|20.07|
|Marked|50%|32.25|34.24|18.27|18.27|
|Marked|90%|17.91|46.85|16.99|16.65|
|Mixed|10%|46.59|21.64|20.60|20.82|
|Mixed|50%|32.25|34.24|26.09|26.09|
|Mixed|90%|17.91|46.85|31.57|17.21|
|Neutral|50%|32.25|34.24|34.24|34.24|
|Reversed cue|50%|32.25|34.24|48.22|48.22|

At fixed threshold, the mixed gate accepted 52.60% of decoys and missed 3.08% of compositions. With 90% decoys, the prior adjustment brought these rates to 1.52% and 63.67%. Reversing the marker at equal priors made the wrong source win 94.34% of the time. With only neutral markers, routing error equalled one half at equal priors in every calibration condition.

For the clean, fixed threshold the observed class errors give exact intervals by linear interpolation in the decoy fraction. Strict improvement in answer accuracy over both constants held on $(1/25,349/376)$ with markers and $(17/410,713/1142)$ with mixed context. The intervals were empty for neutral and reversed cues. These are descriptive sample boundaries.

|Noise rate|Mixed answer error with corrupted calibration|Mixed answer error with corrupted outcomes|
|---|---:|---:|
|0%|26.09%|26.09%|
|10%|25.87%|31.79%|
|25%|25.65%|37.43%|
|50%|32.27%|50.15%|

Each column changes one label source at equal priors and threshold 0.5. Small calibration perturbations can switch entire neutral bins across the tie. The small gains at intermediate noise give no basis for injecting noise. With 50% independent outcome flips, dense and validity also approached chance at 49.67% and 49.85% error.

## Verification and scope

The [independent oracle](verify_exact_oracle.py) compared propagation with all assignments and separating cuts on 8,192 signed graphs and 102,400 endpoint queries. It also checked 4,094 loops, five malformed or missing inputs, 4,224 renamed packets with reversed edges and 1,152 sign interventions.

An isolated vertex has a path of length zero to itself. Exhaustive checks exposed a missing case for that query. The corrected solver passed, and replay reproduced the registered outputs byte for byte.

Central differences checked 525 joint gradient coordinates with a maximum absolute discrepancy of $3.01\times10^{-10}$. The [oracle log](oracle_replay.txt) includes 2,916 rate tables and 5,000 threshold comparisons. The [audit](mode_checks.json) replayed 73,472 outputs, checked costs independently and recomputed the sign tests. Both checks gave identical output and empty error streams in three modes.

**N0, established results.** [Signed graph balance](https://arxiv.org/abs/1303.2770) connects cycle signs to vertex assignments. [Learning to defer](https://proceedings.mlr.press/v119/mozannar20b.html) studies choosing between predictors. The [Neyman-Pearson lemma](https://online.stat.psu.edu/stat415/lesson/26/26.1) relates likelihood thresholds to power at a given false-alarm budget. These ideas predate this study.

**N1, contribution here.** The paired experiment holds the graph and entity names fixed while changing the source of the label. It separates the cost of choosing the wrong source from the cost of getting the answer wrong. The evidence covers a synthetic grammar, supervised signs, a scalar cue and two linear heads. It leaves open how to recognise quotations in ordinary language.
