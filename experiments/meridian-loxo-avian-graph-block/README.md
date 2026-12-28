# LOCAL42

This CPU research block moves token features along sparse edges and lets a learned gate read an exact graph program. ML engineers can run it in NumPy or C++17, check the gradients and replay the Lean proofs.

**Both executors matched every reference on 4,144 trials per task.** The test covers every integer length from 16 to 4,096. A decoder trained on short examples recovered the S₅ symbol map. The other tasks start with typed records. These scores measure program execution. They do not establish that a language model learned the algorithms.

## Reproduce

Run from this directory on Linux with Bash, Python and NumPy, a C++17 compiler, GMP development headers and libraries, Lean 4.37.1, Lake and `$HOME/.local/bin/leanchecker`. The recorded environment used Python 3.12.16, NumPy 2.5.5 and GCC 16.2.1. The package needs no networks, model weights, PyTorch or accelerator calls.

```bash
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 PYTHONDONTWRITEBYTECODE=1
sha256sum -c SHA256SUMS
python3 -I -B audit.py
bash run.sh
```

The audit uses the standard library. The runner uses `PYTHON` if provided, then `python3` with NumPy, then the existing local NumPy environment. It caps BLAS threads at two. All generated files go into `../work`. It compares the new per-length counts with the saved CSV. Timings vary by run. Use `bash build.sh` or `bash certify.sh` for just one build.

### A causal block in Python

After the C++ build, run this from the same directory using Python with NumPy. Set `native=None` in `block.run` for pure NumPy. The validated entry point accepts contiguous float64 rows, even width, int32 neighbor indices and one graph view per token.

```python
import numpy as np
import avian, block, graph
from native import Native

x = np.arange(24, dtype=np.float64).reshape(3, 8) / 24
word = graph.Word([[1,0,2,3,4], [0,2,1,3,4], [0,1,2,3,4]])
src = avian.neighbors(3, degree=2, mode="causal", stage=0)
p = block.initialize(8)
engine = Native()
y, trace = block.run(x, word, src, p, native=engine)
dx, dp, df = engine.backward(x, src, trace.features, trace.valid, p, 2*y)
print(trace.exact[-1].tolist(), y.shape, dp.shape)
# [2, 0, 1, 3, 4] (3, 8) (57,)
```

Use `graph.execute` for the discrete lane alone. Its validated inputs protect the low-level C ABI. The raw routines assume disjoint buffers, correct types, valid dimensions and in-range indices. Treat prepared arrays as immutable while reusing a native call. Prefix causality requires causal graph features and the causal schedule. The benchmark uses a bidirectional schedule.

## What passed

| Test | Observed result |
|---|---|
| Pointer jumping | 4,144 complete destination vectors, zero mismatches |
| S₅ composition | 4,144 complete prefix sequences, zero mismatches |
| Graph boundary | 4,144 original and 4,144 cycle-equivalent chains accepted, 4,144 single-edge errors rejected |
| Decimal carry | 4,144 complete sums including high carry, zero mismatches |
| Central differences | Largest absolute discrepancy $2.284\times10^{-9}$ rounded up, limit $10^{-6}$ |
| NumPy against C++ | Maximum discrepancy $4.45\times10^{-16}$ rounded up on the small forward and backward fixtures |
| Continuous training | Teacher fit mean squared error fell from 0.132918 to 0.00000924 in the 150-step test |
| Tied last-layer cache | 8,192 bytes instead of 16,384 on 128 rows of width eight |
| Lean 4.37.1 | 28 theorems, fresh replay passed, no custom axioms |

`reasoning.py` uses seed 424242, eight trials at each power of two and one at every other length. The 4,136 trials above 16 are length extrapolation for the decoder. It learned 600 symbol-state transitions from 60 length-16 sequences with labeled prefixes. A separate serial reference uses the original dictionary. The experiment supplies the group, alphabet size and state supervision.

Pointers follow random single cycles for $\lfloor L/2\rfloor+3$ hops. Tests also cover small non-bijective maps. For a random selected subset of a ring, complementing all selections adds a full cycle. Toggling one edge changes two boundary bits. Decimal references use Python integers. Every seventeenth length forces a carry through the whole string.

[Per-length counts](results/sweep.csv) and [control results](results/reasoning.csv) have different units. The order-blind control collides on two noncommuting words. A single softmax with first-token odds 30 gets both copy signs at 16 and only one at each larger tested power of two. These are restricted controls. No dense language model was trained.

`verify.py` differentiates a scalar pairing by central differences with step $2\times10^{-6}$ at every input and parameter coordinate of the small fixtures. It checks feature gradients, signed lags, three schedules, 156 small graph cases, prefix truncation and invalid packets. The teacher fit uses synthetic outputs from another block. [Numerical results](results/tests.txt) include both implementations.

## CPU profile

One integrated forward includes all S₅ prefix states, one degree-four global mixing round with relative transport and the graph gate. Width is 32 in float64. Backward differentiates the continuous block with features supplied. There is no backward pass through discrete symbols. All rates are tokens per second.

| Length | C++ forward | C++ backward | NumPy forward | NumPy backward | Native forward array bytes |
|---:|---:|---:|---:|---:|---:|
| 64 | 566,491 | 459,969 | 257,022 | 111,755 | 41,224 |
| 128 | 548,619 | 428,614 | 229,955 | 121,081 | 80,648 |
| 256 | 551,192 | 465,224 | 230,967 | 132,317 | 159,496 |
| 512 | 543,213 | 454,414 | 293,295 | 147,154 | 317,192 |
| 1,024 | 530,667 | 439,960 | 271,450 | 132,738 | 632,584 |
| 2,048 | 520,943 | 433,394 | 262,078 | 130,426 | 1,263,368 |
| 4,096 | 497,781 | 414,773 | 206,066 | 129,289 | 2,524,936 |
| 8,192 | 523,337 | 436,197 | 160,950 | 45,644 | 5,048,072 |

[Raw timings](results/scaling.csv) use a fresh process per engine and length on the [recorded CPU](results/runtime.json). Each median covers nine batches after two warm-ups. Divide batch nanoseconds by `batch_calls` for a single call. Preparation excludes neighbor construction and symbol validation. C++ reuses forward buffers and a serial scan. NumPy allocates intermediate arrays and uses a doubling scan.

The exact native payload is $(16d+4k+88)L+8(7d+1)$ bytes for input and output, indices, steps, validity, prefix states, features and parameters. It excludes allocator and runtime overhead. The CSV also reports extra traced forward allocations and process peak RSS across forward and backward. At 8,192 the peaks were 46,336 KiB for C++ through Python and 106,724 KiB for NumPy.

The dense column prices one materialized float64 score matrix. Streaming attention can avoid storing it. This benchmark makes no dense speed comparison. Full dependency reach takes multiple sparse rounds. Learned retrieval accuracy and accelerator throughput remain open.

## What is proved

[Geometry and communication](THEORY.md) derives the signed operator on three charts, rotary near-returns, the bounded two-way variant, the fan-in lower bound and a dyadic correlation law. RoPE already composes relatively. Sink formation is contingent. Nonzero dilation orders axis distance, while angular recurrence and far-field signal loss remain possible.

[Graph semantics and attention limits](GRAPH_AND_LIMITS.md) gives the derivative rules, cycle argument, an exact order-blind separation and the conditions for a fixed-margin separation with positions. The block has an unrestricted residual. The spectral bound applies to sparse transport.

[Lean source](lean/Local42.lean) imports only `Init`. It proves rational plane identities, signed composition for a flow satisfying the group law, concrete forward powers and decay, rational matrix energy contraction, ordered execution and GF(2) certificates. [Replay and axiom report](results/lean.txt) lists standard Lean dependencies for each theorem.

Real exponential and geometric arguments, graph diameter, the margin bound and the correspondence of compiled kernels to their formulas are outside the formalization. Experiments check finite cases. The [post-pause training plan](POST_PAUSE_PYTORCH_TRAINING_PLAN.md) specifies an eight-arm, 58,232,972-parameter PyTorch and MLX test with independent scores for neural predictions and exact answers.
