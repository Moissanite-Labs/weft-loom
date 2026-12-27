# What an exact memory keeps

A sequence model can keep a running product beside a mixing layer. For a designer, the key question is whether the commands entering that memory are reliable.

| Test | Observed result |
|:--|:--|
| Clean commands at depth 128 | The parallel memory got 3072/3072 right. The mixing and series heads tied at 1051/3072 each. |
| One wrong command | The memory stayed wrong at all 6144 checked prefixes. Further errors can cancel. |
| Independent errors at rate 1/20, depth 32 | Trusting the first reading gave 1208/3072 correct. Voting gave 2529/3072 and Bayesian filtering gave 2543/3072. Both used all the readings. |
| Consistency of clean graphs | The trained scorer, greedy cycle test and exact audit tied at 1728/1728. The audit also supplied a proof for each answer. |
| Lower bound on violations | Fractional cycle weights reached the true minimum on 1591/1728 graphs. Greedy disjoint cycles did so on 1551/1728. |
| Recovery from noisy graphs | The audit answered 860/3072 queries and got 733/860 of those right. Expected accuracy with uniform guesses elsewhere was 4379/9216. Belief propagation got 2492/3072 right. |
| Zero error | For each of the deterministic and private random protocols, 0/432 narrower configurations and 144/144 full configurations passed. Connectivity used two fans. |
| Equality on 24 bits | With fresh shared randomness, 7 bits produced 525/65536 false matches and 10 bits produced 63/65536 on unequal inputs. Both met their targets. |

The experiments used small synthetic tasks and matched observations. Runtime and arithmetic precision differed. The group rules were supplied to the exact heads.

Across 16 paired seeds, 9 of 11 registered comparisons passed Holm correction at 1/20. The other comparisons tied on every seed. Some differences follow from the construction itself.

N0 covers the established laws. N1 covers the combined experiment, proofs and replay checks. The [report](HYBRID_GRAPH_TRANSFER_REPORT.md) separates the proofs from the measurements.
