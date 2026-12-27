# Reasoning cartridges and KV replay

This CPU toolkit lets inference engineers isolate shared and task-specific model readouts, shrink a key and value cache, and route a drifting trace to a checker.
It includes Python and C++17 implementations, reproducible synthetic experiments and 18 Lean theorems.

**Scope.** The experiments use a small model with a known decomposition. No checkpoint was downloaded, loaded or evaluated. The results establish conditional guarantees for recorded tensors. They leave the size and quality of a real reasoning core, model accuracy and inference speed open.

## Reproduce

Use Python 3.10 or later with NumPy, a C++17 compiler, Lean 4.37.1 and leanchecker. The commands below select the existing NumPy environment used for verification. Override PYTHON on another host. Run from this directory.

```bash
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 PYTHONDONTWRITEBYTECODE=1
export OPENBLAS_NUM_THREADS=2 MKL_NUM_THREADS=2
export PYTHON="${PYTHON:-python3}"
sha256sum -c SHA256SUMS
SANITIZE=1 ./check.sh
```

The script builds inside a temporary directory, checks both implementations, regenerates the measurements, replays the Lean module and audits theorem dependencies. It removes its build products. Omit SANITIZE to skip the second build. The recorded run used Python 3.14.8, NumPy 2.5.5 and GCC 16.2.1.

For a reusable example bank and an exact audit of one synthetic sequence, run the following commands. The demo creates files in a fresh directory and prints JSON.

```bash
example=$(mktemp -d "$PWD/example.XXXXXXXX")
"$PYTHON" pipeline.py demo "$example"
"$PYTHON" pipeline.py audit "$example/bank.npz" "$example/test.npz" --exact
```

See [the post-pause recipe](POST_PAUSE_QWEN4_DORY_RECIPE.md) for native tensor capture, fitting, loading a selected readout and paired evaluation. The recipe covers Qwen4, Dory, Nemotron Decision, Gemma 4 and Glimmer 1.5. A native runner must supply the traces and perform any checkpoint evaluation.

## What the experiments found

The synthetic model has two gated experts and one query head per group. Four groups share one KV head. The same block runs eight times. Three tasks share the core and each has one specialist group. The readouts were constructed with orthogonal ranges. The experiment fits 96 donor rows and evaluates a separate sequence of 141 rows per seed.

Across five seeds the relative reconstruction error of the core alone ranged from 52.0% to 71.5%. Loading the matching cartridge reduced that error below 6e-16. The packed version stayed below 7e-16. Random orthogonal bases of matching rank gave at least 83% error. Rotating specialist ownership performed as poorly as the core alone.

The original final linear readouts occupy 18,432 bytes. Core coefficients, basis and unit indices occupy 1,688 bytes. Adding one domain brings that to 2,960 bytes. All four groups occupy 5,504 bytes. These figures exclude the owner table, upstream weights, file headers and runtime overhead. The resident test invokes only the six selected units.

### Cache ablations

For the same final query at each visit, the table reports the worst probability L1 and output Euclidean error over five seeds and eight visits. The reference uses 288,768 bytes per KV head in float64. Every archive includes its box index. The synthetic keys and values live in eight dimensions embedded in sixteen.

| Archive | Bytes | Dense / stored | Max L1 | Max output error |
|---|---:|---:|---:|---:|
| Full rows plus index | 299,008 | 0.97× | 1.74e-18 | 1.48e-17 |
| Rank 8 at every visit | 174,080 | 1.66× | 1.97e-16 | 1.27e-16 |
| Last visit, full width | 51,712 | 5.58× | 2.06e-6 | 4.41e-6 |
| Two anchors, rank 8 | 55,808 | 5.17× | 8.80e-7 | 1.89e-6 |
| Last visit, rank 8 | 36,096 | 8.00× | 2.06e-6 | 4.41e-6 |
| Last visit, rank 4 | 26,240 | 11.00× | 0.0332 | 0.0528 |
| Rank 8, shuffled prefix values | 36,096 | 8.00× | 2.06e-6 | 0.0360 |
| Rank 8, faster state drift | 36,096 | 8.00× | 0.0281 | 0.0297 |

The slow recurrence uses a residual step of 0.00001. The faster control uses 0.08 on another draw from the same model. A separate replay recalculates the final token through all visits with a frozen prefix, one specialist and rank 8. Its largest relative final-state error was 6.08e-11. These rounded error entries are upper estimates. See [per-seed results](results/experiment.json).

### Exact examples

For a separate family of bounded traces the verifier checks 51,186 key and value rows at every integer depth from 4 through 16. The prefix length changes with depth. The payload ratio equals the depth by construction. The table shows three of the [thirteen certificates](results/exact.json). Bounds include room for a skipped probability mass of 0.00001. The listed example runs keep all rows.

| Visits | Tokens | Dense bytes | Stored bytes | L1 upper bound | Output upper bound |
|---:|---:|---:|---:|---:|---:|
| 4 | 75 | 76,800 | 19,200 | 0.000264140625 | 0.0001270703125 |
| 8 | 141 | 288,768 | 36,096 | 0.00050828125 | 0.000249140625 |
| 16 | 273 | 1,118,208 | 69,888 | 0.0009965625 | 0.00049328125 |

Depth 17 exceeds this particular L1 budget. With unrestricted keys, swapping two logits can already cause L1 above 4/3. The [derivation](MATHEMATICS.md) gives the assumptions, a general memory inequality and the precise scope of the proofs.

### Routing and verification

The sensor measures how much energy lies in the difference between consecutive integer traces. Fixed thresholds select keep, swap, one extra visit or deterministic verification. Each stream commits only a checked result. A wrong computation with the same sensor trace reached fallback through the independent checker.

The controlled injection repeated each of eight quantised queries sixteen times per seed and reversed signs on 31 of 127 transitions. With a clean reference restored after detection, the sensor caught 155 of 155 reversals, with zero alarms on the other 480 transitions. Shuffling the same alarms caught 39. This measures sensitivity to a large phase change. Factual accuracy requires independent evidence.

## Code and evidence

| Entry | Purpose |
|---|---|
| [engine.py](engine.py) | CartridgeExtractor, HKVCompressor, CoherenceRouter and the cache byte formula |
| [local43.hpp](local43.hpp), [replay.cpp](replay.cpp) | Header-only C++ kernels and a whitespace-delimited parity driver |
| [native.py](native.py), [pipeline.py](pipeline.py) | Host array adapters, readout loading, bank fitting and held-out audit |
| [score.py](score.py) | Paired native outcomes, latency, fallback and memory |
| [experiment.py](experiment.py), [test_engine.py](test_engine.py) | Synthetic model, ablations and 21 tests |
| [certificates.py](certificates.py) | Exact projections, leakage controls, rational row verification and block bounds |
| [Local43.lean](Local43.lean) | Init-only theorems, checked with a fresh replay |
| [Verification log](results/verification.txt) | Compiler versions, test results and axiom report |

The C++ driver accepts one request on standard input. Arrays are flattened in row-major order. The executable writes numeric results on standard output and exits with status 2 on malformed requests. Use the test helper for examples.

```bash
g++ -std=c++17 -Wall -Wextra -Werror -O2 -ffp-contract=off replay.cpp -o "$example/replay"
printf 'route 2 2 1 1 1 1 1 1 -1 -1\n' | "$example/replay"
```

The output is 0 and 3, meaning keep and verify. The C++ eigensolver uses Jacobi rotations on a Gram matrix for small CPU replays. NumPy uses a direct SVD. Near tied or tiny singular values can produce different frames and numerical ranks. Recheck the exported basis on the target implementation before deployment.

## Design inputs

The measured numbers above come from this package. The design choices below were informed by saved internal notes and the public proposal in Moissanite-Labs/weft-loom#61.

- Separate donor and test prompts. Track packed payload and actual unit support.
- Freeze the operator bank and vary wiring with matched controls.
- Use finalised history and charge local rows at every visit, following Cai and colleagues.

- Bound blocks with coordinate extrema and avoid inward rounding.
- Separate the number of stored weight sets from executed visits.
- Enforce prefix causality and bound omitted attention mass.

- Require independent verification when a norm-preserving change may still alter a decision.
- Compare with a shuffled trigger schedule at equal duty.
- Separate causal decode from bidirectional option scoring.

