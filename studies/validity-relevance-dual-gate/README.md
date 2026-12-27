# When should a classifier trust a graph?

This study tests a rule for people adding an exact graph solver to a trained classifier. The rule checks the graph, matches its endpoints to the question and uses a learned context cue to decide whether the graph should change the answer.

The [findings](FINDINGS.md) give the scores. The [report](VALIDITY_RELEVANCE_DUAL_GATE_REPORT.md) explains why the rule helped on marked decoys and why it failed when two questions looked identical.

## Reproduce the study

Run the executable [replay script](reproduce.sh) in this directory. It checks the file digests, builds a temporary copy, trains all seven arms and runs the stress tests. It compares the new numerical files byte for byte with the saved ones. For the proofs it compares theorem dependencies, since build times vary.

The recorded run used a processor only, the standard library of Python 3.14.8 and the proof toolchain pinned at 4.37.1. The arithmetic uses fused multiply-add. Exact scores can depend on the runtime and system maths library. The script needs a shell with process substitution and the installed proof checker.

|Question|Evidence|
|---|---|
|What was fixed before sampling?|[Design](PREREGISTRATION.json) and [digest](PREREGISTRATION.sha256)|
|What did the predictors see?|[Generator and predictors](study.py), [training and scoring](benchmark.py)|
|What stayed frozen?|[Fitted values](weights.json) and [weight digests](parameters.csv)|
|Which answers changed?|[Individual scores](cases.csv), [seed counts](by_seed.csv) and [pooled counts](totals.csv)|
|Which comparisons passed?|[All primary tests](primary.csv) and [registered decisions](results.json)|
|Where did the rule fail?|[Shift experiments](stress.json) and [additional checks](diagnostics.json)|
|What was proved?|[Statements and proofs](lean/Highway.lean), [declaration list](lean/Audit.lean) and [kernel replay](lean_replay.txt)|
|What was checked by enumeration?|[Oracle output](oracle_replay.txt) and [three interpreter modes](mode_checks.json)|

Each row of the individual scores identifies a seed, panel, suite and index. Scores use hexadecimal binary64 notation. A write of 1 selects the graph, 0 selects the statistical output and -1 marks continuous mixing. The probability column belongs to the dual gate. Its bound and validity fields are separate.

The pooled rows overlap. The mixture adds C and D3, the marked and silent rows partition D3, and D12 combines D1 with D2. Each work panel scores the same packets. The independent units for the sign tests are the 16 seeds.
