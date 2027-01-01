# Dilated operator, adaptive gamma, and mixed graph routing

This study tests three ideas in sequence models. A dilated operator replaces a dense recurrent kernel with grounded delay lines. An adaptive gyroscopic preconditioner picks the skew coefficient that minimizes the Cayley modal contraction. A typed graph router reads structured queries from a shared batch without changing text results.

The original GPU runs were sealed under preregistration digest `860f36c7c41f94bae254f97582e08fcd73d7746d65be2ab0d9d02e14aee1e7d6` and passed 100 of 100 replay mutations on the host that executed them. This package ships the scrubbed datasets, the exact algebraic proof, a standalone typed graph router, and an offline CPU verifier. No host paths, internal identifiers, or vendor names appear anywhere in this directory.

[Report](REPORT.md) · [Verifier](verify_study.py) · [Checksums](SHA256SUMS)

## Results

| Question | Verdict | Decisive evidence |
|---|---|---|
| Where does the NLL gain come from? | Operator PASS, Inertia PARTIAL | At length 256, diffusion gained 0.33560 nats over the block baseline. Critical inertia added 0.01030 on average. |
| Does optimal skew deliver end-to-end gains? | FALSIFIED | All high-skew speed and energy gates passed. Test NLL drift exceeded 0.005. |
| Does pre-sync mixed routing work? | PASS | 4,608 of 4,608 verified answers, all text logits identical, worst pure-text overhead +2.94%. |

## Reproduce the verification

Run from this directory with Python 3.10 or later. Only the standard library is needed.

```sh
sha256sum -c SHA256SUMS
python3 -I -B verify_study.py
```

The verifier checks four things. First, it proves the optimal gyroscopic preconditioner formula and strict contraction across 160 exact rational cases (144 nonzero skew, 16 zero skew) using Fraction-pair arithmetic in Q(sqrt(D)). Second, it recomputes every summary metric and Law-4 verdict from the CSV tables.

Third, it executes the typed graph layer on CPU across all four serialization modes, verifying witnesses, contrast pairs, S4 word products, and the BagPool null bound. Fourth, it runs 93 adversarial mutations and confirms every one is rejected.

```sh
python3 -I -O -B verify_study.py
python3 -I -B -W error verify_study.py
```

All three interpreter modes must produce exit code zero, empty standard error, and byte-identical standard output.

## Files

| Path | Contents |
|---|---|
| `data/E1.csv` | Operator-matched wave experiment: 12 rows, 4 arms, 3 seeds |
| `data/E2.csv` | Adaptive gamma experiment: 24 rows, 4 arms, 2 regimes, 3 seeds |
| `data/E3.csv` | Mixed graph routing: 144 rows, 4 modes, 4 depths, 3 tasks, 3 seeds |
| `data/ENERGY.csv` | NVML energy telemetry: 126 metered intervals |
| `data/NVML_TELEMETRY.json` | Raw power traces and derived metrics |
| `src/equilibrium.py` | Exact Q(sqrt(D)) algebra for the optimal preconditioner |
| `src/law.py` | Sealed Law-4 decision rules |
| `src/typed_graph_router.py` | Standalone CPU typed graph layer with witness verification |
| `verify_study.py` | Offline verifier: algebra, CSV recomputation, graph replay, mutations |
| `REPORT.md` | Full methods, results, and limits |
| `SHA256SUMS` | SHA-256 checksums for every file in this directory |
