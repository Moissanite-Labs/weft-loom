# CascadeElites

CascadeElites searches for low-bit weight tables and shorter arithmetic circuits on a CPU. Engineers can replace either task with their own exact checks. A candidate enters the archive only after all four checks pass.

Across 32 paired seeds, the search cut held-out squared error by **10.73% at 3 bits** and **7.09% at 4 bits** against a single climbing chain. It also saved three additions per matrix product on average. The chain tried the same local edits and received the same kind of feedback.

| Task | Proposals per seed | CascadeElites | One chain | Random |
| --- | ---: | ---: | ---: | ---: |
| 3-bit weight error | 768 | 2.8979% | 3.2463% | 4.1045% |
| 4-bit weight error | 768 | 0.9965% | 1.0725% | 1.5071% |
| Additions for a 4 by 4 product | 1,024 | 178.59 | 181.59 | 181.38 |

Lower is better. Weight error divides total squared reconstruction error by total squared weight magnitude on unseen synthetic matrices. Every circuit uses 49 scalar products. The archive retained all eight circuit layouts in every run.

The chain processed more proposals per CPU second in all three tasks. The archive still won each aggregate comparison when every method got the same CPU time. The [benchmark report](BENCHMARK.md) gives the budgets, losing seeds, exact paired tests and cost of the early screen.

## Status

Exploratory pilot, not preregistered. Development used separate seeds, and the experimental design was changed after an early pilot, as disclosed in [BENCHMARK.md](BENCHMARK.md). The reported paired results are exploratory rather than a confirmatory preregistered test.

## Limits

The matrices are synthetic, with truncated heavy tails. The fixed 49-product circuit family is not every possible matrix-multiplication circuit. Equal-clock results replay fixed observed proposal counts rather than predicting current host timing. The single-chain baseline does not receive the archive's 5% restarts or island migration; the combined search procedure is evaluated, not an isolated archive effect. The chain handles more proposals per CPU second. No production-weight or general speed claim follows.

This record was drafted and run with AI assistance under human direction.

## What survives a failed check

The first check validates the candidate. The second runs a small exact test. The third measures the full task and checks different inputs. The fourth independently checks the result. A failure stops the remaining work and leaves a record of the offending coordinate, wire or constraint.

MAP-Elites keeps a winner in each group of similar candidates. Four islands maintain separate groups. Each periodically copies its best candidate and the evidence for it to the next island. A separate Pareto set keeps trade-offs where improving one objective would cost the other.

An edit can use the worst error channel or a repeated intermediate sum from the last evaluation. Every event includes a digest of the previous event. Checkpoints preserve the random stream, and replay checks the evaluations again. Keep the expected digest separately from the file it protects.

## Reproduce on CPU

Run the following from the package root on a 64-bit Linux host with Python 3.14, a C++17 compiler with address and undefined behaviour sanitizers, and the standard Lean 4.37.1 installation with its checker. The search uses only the standard library and the included native code. No network connection, accelerator or trained weights are needed.

```sh
./reproduce.sh
```

The script checks the manifest, builds in a temporary directory, runs the native checks and 25 tests, and replays all paired searches. It compares the resulting winners, certificates, event digests and statistics byte for byte. To reproduce the time comparison on a different machine, it stops each search at its recorded proposal count.

[The proofs](lean/CascadeProofs.lean) use only `Init`. All 19 theorems have empty axiom reports. They cover cell and Pareto improvement, migration, the four checks, a finite case of overfitting and one concrete quantiser screen. The code that proposes and compiles candidates is tested separately.

## Integration and evidence

| Starting point | What it contains |
| --- | --- |
| [Integration guide](FOLD_INTO_SYSTEM_GUIDE.md) | CPU codec adapter, exact search interface, external edits and checkpoint recovery |
| [OpenEvolve analysis](OPENEVOLVE_ANALYSIS.md) | Source locations, branch differences and proposed changes |
| [Search engine](src/python/cascade_elites/engine.py) | Exact ranking, rejection records, migration, saved state and replay |
| [Native oracle](src/cpp/quant.cpp) | Integer rotation, nearest levels, error summaries and centroid repair |
| [Evidence](results/) | Per-seed witnesses, event streams for seed zero, timings and proof checks |
