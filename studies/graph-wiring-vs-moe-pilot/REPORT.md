# Does learned wiring beat a fixed interconnect?

**No promotion.** The inferred graph and the matched fixed-interconnect mixture of experts (MoE) both solved **512/512** unseen programs. Both also equalled the oracle. The graph beat the modal tape, answer retrieval, plan retrieval and rank-matched random routing on every seed. A learned choice of operations was useful here. The MoE tie is an identity under the specified fixed-bus implementation, rather than an empirical comparison against an independently fitted MoE. The experiment tests a supervised four-entry cue-to-route table, not graph induction from raw language.

[Sealed design](PREREGISTRATION.json) · [Per-seed results](PILOT_RESULTS.json) · [Split audit](DISJOINTNESS_AUDIT.json) · [Exact certificates](THEORY_LEDGER.json) · [Mutation assignments](MUTATIONS.json) · [Replay receipt](R4_RECEIPT.json)

| Gate | Verdict | Deciding observation |
|---|---|---|
| Integrity gate | PASS | Zero overlap in seven checks, negative tie, matched machine budgets, three batch sizes, 70/70 assigned kills, three identical replays |
| OOD generalization gate | PARTIAL | Four confirmed wins out of five. All eight MoE differences are zero |
| Attribution gate | PARTIAL | Inferred-to-oracle gap 0/512. The same evidence supports an equally accurate MoE |
| Adaptation gate | PARTIAL | Routing updates won the cue shift and lost the operator shift. Each winning refit lost all 128 source cases |

The OOD gate requires a strict win over every control, yet the MoE exactly emulates the learned routes by construction. Its PASS condition is unreachable in this design, and attribution PASS depends on OOD PASS. Adaptation PASS requires a significant routing-only win on both shifts, but the routing-only arm freezes the old operator bank and cannot recover the new coefficients under operator relabelling. That joint PASS condition is also unreachable for this design. The archived gate decisions and counts are retained; these three PARTIALs should not be interpreted as independent experimental failures or findings about an unconstrained architecture.

## What was tested

The [plan](PREREGISTRATION.json) was sealed locally before evaluation with SHA-256 `57fe364c72a6ffa45b0623e35603051f59f5c681323281d6e3565388b716b6cd`. The runner pins that digest. The seal records the design, without an external timestamp or a frozen implementation. An initial run stopped at the transfer budget guard because its expected count multiplied 16 by the mode number. The corrected check counts 16 installed scores in either mode. All results below come from fresh complete runs under the original design.

### Negative control

| Population | Learned wiring | Fixed tape | Nearest answer | Left fold | Random |
|---|---:|---:|---:|---:|---:|
| [Historical #65](https://github.com/Moissanite-Labs/weft-loom/pull/65) | 512 | 512 | 512 | 241 | 164 |
| A, this study | 512 | 512 | 512 | 512 | 512 |

Each denominator is 512. A adds four pairs modulo 17 along a path. Each seed supplies 64 training bags and 64 held-out orders with the same bags. Nearest-answer lookup has a unique zero-distance neighbor. The straight path is the left fold. Random routing has only that legal path. All 14 arms tied on every seed. This reproduces the three-way tie pattern. The historical left-fold misses preclude inferring universal associative-commutative collapse from the historical scores alone.

### Held-out programs and inference

B has two live registers. A stage uses two operators from the learned bank, each of form `f_a(x,y) = ax + y mod 17`, with `a ∈ {2,3,4,5}`. Each cue describes whether to exchange the registers and whether to use literals or the other register as second operands. The final join applies one operator to both orders. Each stage has two conflicting proposals, each with a keyed path to a live or revoked terminal. The model gets the shuffled integer records. Only the oracle receives the correct proposal and route at test time.

* Support has two or three stages, at most one internal binary stage, two provenance hops and unordered operator identifiers 01 or 23. Test has four or five stages with consecutive binary stages, two or three hops, and pairs 02, 03, 12 or 13. Each depth-by-hop cell contains 128 tests. The [pooled audit](DISJOINTNESS_AUDIT.json) also checks the underlying coefficient pairs, all programs after removing names and literals, and both transfer shifts.
* Including the readout, execution depth rises from 3–4 to 5–6. Each binary layer has fan-in and fan-out two. Two disjoint register paths cross every layer and deleting both registers at a layer separates input from output. With an optional permutation, layer determinants are ±ab or ±(ab−1) modulo 17. All are nonzero for the allowed coefficients. The final determinant is a²−1. The audit propagates both basis vectors. Random routing keeps the same width, depth, separator and rank, with independently sampled legal modes.
* Training uses local trace supervision. Integer votes fit a four-class route for each cue and a coefficient for each operator by modular prediction agreement. The fixed tape uses positional modes with pooled fallback. Retrieval minimizes squared distance on literal histograms, cue and operator counts and length. It returns the neighbor's answer. Plan retrieval cycles the neighbor's route with current operands. All ties take the first maximum or minimum.
* The three bits are **T** for contracting the first foreign-key link into a span, **H** for adding a transitive terminal mask to two dense hard-attention lookups, and **W** for learned wiring in place of a straight literal path. Unresolved votes tie and take the first proposal. Either contraction or closure suffices for the three-hop chains. The grammar, foreign-key matcher and closure rule are engineered. Learning covers the cue policy and operators. These are symbolic records with explicit references, so the result does not establish graph induction from natural language.
* The MoE uses contracted records, dense attention and the same learned top-1 gate. Its experts see a fixed bus carrying both registers and a literal. For one lane, coefficient vectors `(a,0,1)`, `(0,a,1)`, `(a,1,0)` and `(1,a,0)` realize all four routings. The opposite lane exchanges the first two coefficients. This exact emulation explains the tie.

### B scores and errors

Counts out of 512, except the two depth columns with 256 each. The last column partitions **misses** in order of answer retrieval, provenance, routing and bank/readout. An incorrect plan can still return the right pair.

| Arm | Correct | Depth 5 | Depth 6 | After reversal | Answers changed | 16-shot | Miss partition |
|---|---:|---:|---:|---:|---:|---:|---|
| 000 | 2 | 1 | 1 | 1 | 256 | 2 | 0 / 244 / 266 / 0 |
| 001 | 266 | 135 | 131 | 265 | 253 | 266 | 0 / 246 / 0 / 0 |
| 010 | 0 | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 512 / 0 |
| 011 | 512 | 256 | 256 | 512 | 0 | 512 | 0 / 0 / 0 / 0 |
| 100 | 0 | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 512 / 0 |
| 101 | 512 | 256 | 256 | 512 | 0 | 512 | 0 / 0 / 0 / 0 |
| 110 | 0 | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 512 / 0 |
| **111** | **512** | **256** | **256** | **512** | **0** | **512** | 0 / 0 / 0 / 0 |
| Fixed | 0 | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 512 / 0 |
| Retrieval | 0 | 0 | 0 | 0 | 0 | 0 | 512 / 0 / 0 / 0 |
| Plan | 2 | 0 | 2 | 2 | 0 | 5 | 0 / 0 / 510 / 0 |
| Random | 1 | 0 | 1 | 1 | 0 | 1 | 0 / 0 / 511 / 0 |
| MoE | 512 | 256 | 256 | 512 | 0 | 512 | 0 / 0 / 0 / 0 |
| Oracle | 512 | 256 | 256 | 512 | 0 | 512 | 0 / 0 / 0 / 0 |

Arm 001 solved 256/256 two-hop cases and 10/256 three-hop cases. Reversing proposal order exposed its first-proposal fallback. All calibration figures use unit confidence, so the reported error is simply the miss fraction. For A the 16-example retrieval score was 128/512.

### Paired comparisons and transfer

Each entry counts correct answers out of 64. F/W columns give fast wiring and weight-only adaptation. The [full table](PILOT_RESULTS.json) includes every factorial arm.

| Seed | 111 | Fixed | Retrieval | Plan | Random | MoE | Oracle | Cue F/W | Operator F/W |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 101 | 64 | 0 | 0 | 0 | 0 | 64 | 64 | 64/0 | 0/64 |
| 211 | 64 | 0 | 0 | 0 | 0 | 64 | 64 | 64/0 | 0/64 |
| 307 | 64 | 0 | 0 | 1 | 0 | 64 | 64 | 64/1 | 0/64 |
| 401 | 64 | 0 | 0 | 1 | 1 | 64 | 64 | 64/0 | 0/64 |
| 503 | 64 | 0 | 0 | 0 | 0 | 64 | 64 | 64/0 | 0/64 |
| 601 | 64 | 0 | 0 | 0 | 0 | 64 | 64 | 64/0 | 0/64 |
| 701 | 64 | 0 | 0 | 0 | 0 | 64 | 64 | 64/0 | 2/64 |
| 809 | 64 | 0 | 0 | 0 | 0 | 64 | 64 | 64/1 | 0/64 |

The experimental unit is the seed. The two-sided exact sign test drops ties and assigns 1 for an all-tie comparison. Against fixed, retrieval, plan, random and MoE, the paired gains are **1, 1, 255/256, 511/512 and 0**. Per-seed count gains range over 64–64, 64–64, 63–64, 63–64 and 0–0. The four wins each give raw p = 1/128 and Holm p = 5/128. MoE gives 1 for both. Only arm 111 was confirmatory.

| Regime | T | H | W | TH | TW | HW | THW |
|---|---:|---:|---:|---:|---:|---:|---:|
| A | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| B | 61/512 | 61/512 | 225/256 | −61/256 | 31/128 | 31/128 | −31/64 |

These are on-minus-off accuracy differences, repeated for each named axis and averaged over the others. T and H substitute for one another. W has a large contrast against a straight path. The MoE tie limits its interpretation.

For each transfer, pretrain on 48 examples, then use 16 new support traces after flipping the low bit of either cue or operator IDs. Refit only one 4×4 table, freezing the other and the memory. On unseen compositions the fast-minus-weight accuracy difference was **+255/256** for cues and **−255/256** for operators. Both two-sided p values are 1/128, Holm 1/64 in the separate two-test family. On 128 fresh original-distribution cases the fast/weight retention counts were 0/128 and 128/0 respectively. Overwriting the affected table solves the new codebook and destroys the old one. This offers no evidence of consolidation.

### Budget and reproducibility

Each arm trains the same 56 scores (16 cue, 16 bank, 24 positional/pooled) plus a 64-entry table of 50 integers per example. The model occupies 13,024 bytes. Its arena including scratch, support estimates and counters occupies 13,928 bytes. Each model input is 420 bytes, with 192 bytes of supervision in training or 60 bytes of routing hints and 100 output bytes at inference. Oracle-only fields are zero for other arms. The setup uses 32-bit integer data and no floating-point model operations.

| Per seed, per arm | Train steps / input tokens | Train gate votes / coefficient trials | Span constructions | Attention / path cells | Distance terms | Execution calls / products |
|---|---:|---:|---:|---:|---:|---:|
| A | 64 / 6720 | 1024 / 2560 | 512 | 16384 / 8192 | 176128 | 640 / 1920 |
| B | 64 / 6720 | 640 / 1792 | 576 | 20992 / 10496 | 176128 | 704 / 2112 |

The last four columns cover one 64-case evaluation, also 6720 input tokens. All arms execute every proposal head and one program, even for answer lookup. Matching applies to allocated parameters, memory and executed model operations **within a regime**. The parameters influencing each answer differ. The common work includes unused computations, so no latency or efficient standalone implementation claim follows. Counters are checked against independent shape formulas. Python replays the training scores, nearest neighbor, selected routes and outputs. Batches of 1, 7 and 64 give identical result bytes.

Host resource use varies and is outside the deterministic artifacts. No independently auditable timing or RSS receipt is included, so no measured timing or memory claim is made here.

## Exact results

### 1. The quotient and the schedule model

**The conjunction of two independent register directions across the cut, ordered/noncommutative composition and a genuinely branching graph is neither a necessary nor a sufficient test for single-accumulator separation.** A straight-line machine with enough registers evaluates any finite DAG by topological order, storing each result until its last use. The separating comparison below is a single accumulator, binary updates, no extra constants or register copies, and exactly the leaf occurrences of the unfolded DAG, in any fixed order.

Let T be the truth tables of all terms of that multiset and L those of all left folds. A DAG separates exactly when its table lies in T ∖ L. Equivalently, for each candidate permutation there must be some input on which its fold disagrees. This gives a finite decision procedure and a per-permutation certificate. Compute tables from leaves up by pointwise composition. Induction gives the exact semantics of each node, including shared leaves. Equality of tables is equality on the full finite domain. For several typed operators enumerate the allowed operator orders as well.

For a single law, associativity reduces every term to its ordered fold by induction. Commutativity then removes order. Conversely, collapse for **all** multisets and arities forces commutativity at arity two and associativity at three. With associativity alone there are at most n! classes on n distinct leaves. Extra identities can identify permutations. The nonassociative cases are magmas. There is no law-independent Catalan count. Sharing that changes multiplicities can change even a commutative sum.

| Law ax+by mod 5 | Associative | Commutative | Classes among 120 terms | Fold classes | Matching orders out of 24 |
|---|---|---|---:|---:|---:|
| (1,1) | yes | yes | 1 | 1 | 24 |
| (1,0) | yes | no | 4 | 4 | 6 |
| (2,2) | no | yes | 13 | 12 | 0 |
| (2,1) | no | no | 52 | 24 | 0 |
| (2,4) | no | no | 42 | 12 | 2 |

Each law is a five-element integer table, equivalently a rational bilinear map on basis vectors with `e_i * e_j = e_((ai+bj) mod 5)`. The verifier compares all 625 assignments. The diamond source carries (x₀,x₂), its two branches compute x₀∗x₁ and x₂∗x₃ with local literals, and the sink combines them in order. Two internal vertices are necessary for a separator of two, so the four-vertex diamond is minimal. Fan-in and depth are two. With zero literals, independent unit inputs give split rank two over the rationals. For both asymmetric laws the two-order readout also has rational secant rank two. Secants compare output differences at unit inputs, without assuming modular reduction is rational-linear.

For (2,1) the balanced coefficients modulo five are (4,2,2,1), while every fold permutes (3,4,2,1). The differing coefficient gives a unit-vector witness. For (2,4), orders 1320 and 2310 work despite the two-direction, asymmetric and branching construction. Commutative (2,2) still separates. The three-leaf right comb for (2,1) defeats six folds using a single intermediate edge of width one. For the original shared-source subtraction motif the verifier rejects all 12 distinct orders of x,y,x,z. Its scalar source carries only one independent direction. A diamond itself is series-parallel.

### 2. Greedy rank and pairwise information

On homogeneous coordinates (x,y,1), choose two of **D** = (x,y), **L** = (x,1), **R** = (1,y). Absent ports are zero. Return the first-coordinate projection of D as (x,0) when selected, plus the componentwise product L⊙R. Target the identity. This is a two-input bilinear join. Two slots and three candidates are minimal for a two-port synergy and an alternative. For the three-slot version add **G** = (1,1) and use (L⊙R)⊙G.

| Good set | Separator / fan-in / depth | Variable cut rank | Optimal rank / squared error | Any full selection with D | Synergy |
|---|---|---:|---:|---:|---:|
| LR | 2 / 2 / 2 | 2 | 2 / 0 | 1 / 1 | 2 |
| LRG | 1 / 2 / 3 | 2 | 2 / 0 | 1 / 1 | 2 |

The error is squared Frobenius distance to the identity. The extra enable is external. Its preceding join is a single width-two vertex, illustrating why vertex count and rank differ. Polynomial expansion over the rationals proves the transfer matrices for every legal selection. Variable-column rank and squared edge energy score D at 2, L and R at 1, G at 0. Singleton output rank and error reduction score D at 1 and every good port at 0. Each greedy rule commits to D regardless of later ties. With three slots every top-ranked pair also includes D. Joint rank gain minus the sum of the good singleton gains for LR, or the three good pair gains for LRG, equals **2** in each case.

A single graph cannot defeat a rule hard-coded to pick its optimum. The universal statement holds over a family. Give four identical candidate switches a hidden required triple. Pass the two-vector unchanged exactly when all three are on, otherwise return zero. All four worlds have identical local descriptions and identical outputs for every probe of size at most two. A selector with only those observations and three slots succeeds in at most one world, or with probability at most 1/4 under a uniform hidden triple, also after averaging randomized choices.

### 3. Global closure and singleton admission

Consider A writing B, with Q supporting P and P supporting A. Change only a remote R→Q edge from support to revocation. Propagating invalidity through the support edges flips the write's status. Both its endpoint features and incident edges stay identical. Either binary classification of that local view makes at least one error across the two worlds.

For a closure-valid singleton scored 1/4, an invalid competitor scored 1/2 and the true winner scored 3/4, no threshold accepting scores at or above it gives the exact desired admission set. Rejecting the competitor drops the singleton. First remove revoked or unsupported records. Admit a remaining verified singleton and threshold only competing candidates. In a constructed 72-case analogue with 52 weak and 20 strong singletons, threshold 3/4 gets 72 choices and 20 complete chains. Splitting the decisions gets 72 of each while still rejecting revoked singletons. This assumes reliable eligibility, and makes no accuracy prediction for ambiguous real singletons.

## Scope, prior work and verification

[Weft-Loom #96](https://github.com/Moissanite-Labs/weft-loom/issues/96) motivated the bounded study. [Kernels #103](https://github.com/Moissanite-Labs/kernels/issues/103) retains the live 512K graph-memory work. The companion 512K context-calibration work is not reproduced in this package; its measurements are not used as evidence here. This study uses synthetic CPU records and integer replay. It never loaded that model.

[TokenGT](https://arxiv.org/abs/2207.02505) already tokenizes nodes and edges. [Graphormer](https://arxiv.org/abs/2106.05234) encodes graph structure in attention, and [Longformer](https://arxiv.org/abs/2004.05150) combines local and global attention. [Neural Module Networks](https://arxiv.org/abs/1511.02799) compose learned modules, [sparse MoE](https://arxiv.org/abs/1701.06538) learns conditional expert selection, and [Neural Programmer-Interpreters](https://arxiv.org/abs/1511.06279) learn program execution. [Neural algorithmic reasoning](https://arxiv.org/abs/2105.02761) frames the generalization objective. The contribution here is the bounded comparison and its finite witnesses. No architectural priority claim follows.

Run with Python 3.14 and a C11 compiler named `cc`. The isolated modes use normal execution, optimization and warnings as errors. The checker compares raw stdout and JSON bytes, requires empty stderr on success and tests invalid CLI exit 2 separately. The manifest covers the package and receipt, excluding itself and pre-existing workspace files.

```sh
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1
python3 -I -B run_r4.py --check
sha256sum -c SHA256SUMS.txt
```

Use `python3 -I -B run_r4.py --write` to regenerate the ledgers, results, receipt and manifest. The independent verifier and mutation suite also run directly without writing files.
