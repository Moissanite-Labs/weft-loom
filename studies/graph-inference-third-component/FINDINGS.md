# What did the graph add?

A frozen two-layer Transformer with a graph attachment answered every structured case correctly. A nine-parameter readout of the graph program alone did too. The experiment supports attaching a solver. It gives no evidence that the two systems needed each other.

## Equal floating-point budgets

Each entry counts correct answers out of 768 across eight paired seeds. The two binding columns double and quadruple the number of records.

|Arm|Arithmetic|Cycles|Binding 2×|Binding 4×|Noisy mixing|
|---|---:|---:|---:|---:|---:|
|Greedy merges|375|450|375|393|385|
|Bytes|395|392|388|392|399|
|Cayley and transport|768|768|768|768|390|
|Edge flow and minimum cost|768|768|768|768|384|
|Relational memory|768|444|768|768|386|
|Cycle attachment|380|768|372|392|371|
|Frozen combined bridge|768|768|768|768|375|
|Frozen bridge through hidden state only|395|436|390|403|378|
|Program alone, unmatched|768|768|768|768|356|

The matched arms each used 1,561 parameters. The original 1,544 weights kept the same SHA-256 digest in all eight seeds. Fitting the 17 new coefficients required labelled examples. The program already computed residues, cycle products and terminal values.

Spacing moved greedy merge boundaries in 677 of 768 expressions. Renaming alone moved none. Both edits preserved the quotient. Removing the wave update or the edge projection preserved perfect structured accuracy in the respective replacements.

On noisy mixing the frozen attachment lost 24 answers to bytes and added 1,969 logical work units per query in graph construction and coupling. Every Holm probability was one across 4,140 two-sided comparisons. Eight unanimous signs give only 1/128 before correction.

The 61 checked theorems separate bounded dictionary width, rank one and edge norms from stronger representations. A stochastic matrix can increase fixed-path energy. A nonidentity loop can fix a vector. The proofs give the missing hypotheses.

[Report and prior work](GRAPH_INFERENCE_ARCHITECTURE_REPORT.md) · [Pareto curves](pareto.html) · [Reproduction](README.md)
