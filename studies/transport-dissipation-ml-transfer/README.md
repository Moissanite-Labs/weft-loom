# Exact transport, sampling and optimisation

This study lets researchers replay 20 paired comparisons on finite routing problems, samplers, games and current estimators. Rational arithmetic keeps every cost, transition, update and test statistic reproducible.

[Findings](FINDINGS.md) summarises the wins, ties and reversals. The [report](TRANSPORT_DISSIPATION_ML_TRANSFER_REPORT.md) gives the operators, proofs and statistical limits. On the cyclic graphs, variance fell every time while average mixing time rose.

## Replay

Run the commands from this directory in Bash. The numerical work uses the Python standard library. The recorded run used Python 3.14.8 on CPU. Lean uses the pinned 4.37.1 toolchain with Lake and the matching leanchecker executable at `$HOME/.local/bin/leanchecker`.

```bash
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2
export PYTHONDONTWRITEBYTECODE=1 LEAN_NUM_THREADS=2
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B replay.py
python3 -I -B verify_exact_oracle.py
python3 -I -B test_oracle.py
python3 -I -B check_modes.py
bash lean/check.sh
```

`replay.py` regenerates every table and the oracle log in a temporary directory. It compares the bytes against the archive. To keep a separate copy, run `python3 -I -B replay.py --out ../reproduction` with a new or empty output directory.

`study.py` takes an optional output directory and otherwise writes the tables here. `verify_exact_oracle.py` reads a table directory and writes its verdict to standard output. It imports no study code. The negative tests change one cell in each temporary copy and require rejection at that row under optimisation.

`check_modes.py` runs the generator and oracle under each flag set below. It compares all 13 outputs directly and records hashes and the interpreter version in `mode_checks.json`. A different Python version can change that receipt. Verify the archive before regenerating it.

```text
python3 -I -B
python3 -I -O -B
python3 -I -B -W error
```

The Lean script clears the local build cache, runs `lake build --wfail` and calls `leanchecker --fresh Transfer` through Lake. It audits the project declarations and issues a separate `#print axioms` for each named theorem. The library relies only on Init. The temporary audit uses Lean's own inspection tools.

## Reading the evidence

The registration and its digest bind seeds 101 through 116, the draw keys and the scoring rules. The local hash supplies no external timestamp. The first run stopped on a proposal check. The report documents the symmetric thinning needed to realise the registered Metropolis probabilities.

| File | Contents |
|---|---|
| `pairs.csv`, `summary.csv` | Both measurements, signed differences, exact means, ranks and corrected probabilities |
| `routing.csv` | Costs, three assignments, swap increments and dual prices |
| `critics.csv`, `capacities.csv` | One and two price certificates, unmet demands and feasible plan costs |
| `samplers.csv` | Target, kernel, currents, traffic, cycle ratios, entropy bounds, Poisson solution and mixing threshold |
| `curvature.csv`, `games.csv`, `work.csv` | Axis updates, game endpoints and the orthogonal split of edge work |
| `counts.csv`, `discrete.csv`, `response.csv` | Jump estimators, single-step products and complete terminal matrices |

Vectors use a vertical bar between entries. Matrices list rows in order starting at index 0. The graph edges follow the oriented paths in `PREREGISTRATION.json`. An empty cycle field marks the tree. The tree row labelled `driven` records an attempted drive with zero admissible current. An undefined ratio marks zero mean.

Rows labelled `fixed` reproduce examples outside the paired tests. The base routing example reports swap increments from the diagonal. Batch increments start from the local solution. In the constructed trap these starts coincide. Only game rows marked `paired` contribute to the tests.

The archive includes `oracle_replay.txt`, `oracle_challenges.txt` and `lean_replay.txt`. Source hashes in `source_provenance.json` identify the 17 reused modules in `lean/Transfer/Source`. The new proofs are in the four modules beside that directory and in `lean/Transfer.lean`.

N0 refers to the established mathematical results. N1 refers to their combination in this package. The numerical checks concern finite models. No performance on trained networks is inferred.
