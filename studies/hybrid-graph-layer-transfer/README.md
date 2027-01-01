# Testing an exact memory beside a sequence model

This study lets sequence model designers check what a separate memory preserves, which graph claims contradict each other and how many messages an exact answer needs. The [findings](FINDINGS.md) give the counts. The [report](HYBRID_GRAPH_TRANSFER_REPORT.md) explains the assumptions and failures.

## Reproduce the study

Run `./run_checks.sh` from this directory. It verifies both manifests, builds the proofs in a temporary copy, replays the kernel and regenerates all tables under each interpreter mode. It checks the original manifest again before exiting. A successful run leaves the sealed directory unchanged.

The scripts use only the standard library. The recorded interpreter version is in `mode_checks.json`. The formal project uses the toolchain pinned in `lean/lean-toolchain` and the core library. The runner sets the CPU environment. No datasets or third-party packages are needed.

| To inspect | Open |
|:--|:--|
| Frozen sampling plan, primary family, budgets and failure rules | `PREREGISTRATION.json` and `PREREGISTRATION.sha256` |
| Trial generation and scoring | `study.py`, `common.py`, `sequence.py`, `graphs.py`, `interface.py` |
| All paired contrasts, corrected tests and descriptive totals | `pairs.csv`, `primary.csv`, `summary.csv` |
| Predicted states at checkpoints, exact laws by prefix, homogeneous examples | `sequence.csv`, `trace.csv`, `boundary.csv` |
| Reported labels, walks, cycle weights, edge covers and exhaustive solutions | `graphs.csv` |
| Encodings, exact error mass and fresh public randomness tests | `interface.csv`, `stress.csv` |
| Independent arithmetic and certificate checks | `verify_exact_oracle.py`, `oracle_replay.txt` |
| Regeneration and byte comparison | `replay.py`, `check_modes.py`, `mode_checks.json` |
| Transfer proofs, theorem queries and kernel transcript | `lean/HybridAlgebra/Transfer.lean`, `lean/Check.lean`, `lean_replay.txt` |

## Read a record

The common seed pairs the heads. Trials restart inside each cell. Group index zero is the identity. The permutation indices follow lexicographic order of the images. Products apply the left factor first. Scores in `pairs.csv` subtract the right column from the left.

In `graphs.csv`, edge order is lexicographic on increasing vertex pairs. The ring keeps neighbouring pairs and the closing edge. Each walk lists vertices, including the repeated start. To reconstruct the cycle indices, start at the smallest vertex, take the orientation with smaller second vertex and sort by length then lexicographically.

The `bad` field lists frustrated cycle indices. Each pair in `weights` gives a cycle index and its weight. The `cover` vector prices the edges in order. Matching weight and price totals certify the optimum. Confidence entries have denominator 20. Blank recovery fields mean the record has no noisy target.

In `interface.csv`, the two entries per sender row are equiprobable message choices. Identical entries encode a fixed choice. The failure tuple gives sender row, receiver column, message, number of true answers in the bucket and total branches in the bucket. Full width has an empty tuple.

The replay checks 280 named theorems, including those with attributes. The temporary inspection program reads compiled declarations through the compiler API. The proof modules themselves import only local modules and the core library.

N0 denotes existing mathematics. N1 denotes its assembly and evaluation here. The proofs establish statements about finite operators. The separate replay tests check the implementations on the recorded inputs.
