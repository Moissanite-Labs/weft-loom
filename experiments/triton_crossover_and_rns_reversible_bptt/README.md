# Crossing the Quadratic Crossover Wall and Bit-Exact O(1)-Memory Quaternion-RNS Reversible BPTT

Two complementary DeltaNet scaling studies: (1) mixed-precision hybrid Triton kernel and byte-LM length-extrapolation races that cross the quadratic crossover wall against fused-SDPA `ALiBi`, and (2) CPU-only exact-arithmetic analysis of the bilinear stiff-adjoint precision wall and bit-exact low-memory backpropagation through time (BPTT).

Related to #104. Not preregistered (`exploratory`); GPU wallclock and throughput numbers carry `UNCONTROLLED_LAPTOP_NOT_CLAIMED`. All result bundles have `WEIGHTS=0` (no model weights or checkpoints saved). Packaging verification was CPU-only.

## Part 1 — Hybrid Triton WY-DeltaNet crossover and precision surgery

**Question.** With chunk-32 WY representation (`C=32`), can keeping the norm and WY matrix inverse in FP32/IEEE while running the state-scan GEMMs in Ampere TF32 (`IEEE-WY / TF32-GEMM`) cross both the kernel-time and length-generalization crossover walls against fused PyTorch SDPA `ALiBi`?

- **Precision surgery:** `AllTF32+BF16Norm` (`PureDelta-AllTF32-BF16Trap`) blows up the `4x` evaluation tail by `+1.163 BPB` (`2.1369 -> 3.3002` vs hybrid at matched `15.0s` budget), whereas `FP32 norm + IEEE WY-inverse + TF32 scan GEMM` removes the cliff and improves training throughput over pure IEEE (`380K vs 361K tok/s`).
- **Kernel crossover:** 1-layer forward+backward crossover against `ALiBi` SDPA is measured at `T*_kernel ~ 445` (`1.15x` at `T=512`, `2.01x` at `T=1024`, `2.84x` at `T=2048`).
- **`T_train=512` race (`B=16`, `22.0s`, eval `4x=2048`):** `Triton-PureDelta-C32-Hybrid` reaches `1.9306` 4x-tail BPB vs `1.7843` for `ALiBi`, but wins 4x eval throughput (`1.27x`) and uses `105x` smaller KV (`58.5 KiB`) and `2.65x` less 4x VRAM (`79 vs 209 MiB`).
- **`T_train=1024` race (`B=8`, `22.0s`, eval `4x=4096`):** `Triton-PureDelta-C32-Hybrid` outright beats `ALiBi` on BPB at every horizon (`1x 2.0335 vs 2.2546`, `2x 2.0764 vs 2.3265`, `4x 2.0515 vs 2.2899` = `-0.238 BPB`), runs 4x eval `2.22x` faster (`930K vs 419K tok/s`), uses `9.25x` less 4x VRAM (`79 vs 731 MiB`), and `210x` smaller KV (`58.5 KiB vs 12 MiB`). Training throughput alone is still slightly behind at `T_train=1024` (`377K vs 392K tok/s`); measured crossovers are `T*_BPB ~ 850` and `T*_train ~ 1075` (`Triton-Delta-C32-Hybrid` with sliding-window mixing also beats `ALiBi` at `T_train=1024`, `4x 2.2128` at `1.94x` eval speed).
- **Co-Adaptive selection:** the conjunctive `min` meta-rubric lifts normalized `R_HBoK` from `+0.0477` (frozen ID-only) to `+0.9325` across 10 real GPU models and matches the held-out top-1 (`T_train_512:Triton-PureDelta-C32-Hybrid`).

### GPU benchmark tables (`UNCONTROLLED_LAPTOP_NOT_CLAIMED`)

Single-workstation RTX 3080 Laptop measurements, `22.0s` training wallclock budgets (plus `15.0s` precision-surgery budgets). These are uncontrolled single-laptop measurements, not hardware-independent throughput guarantees.

| Horizon / metric (`T_train=1024`, `22.0s` budgets) | `Triton-PureDelta-C32-Hybrid` | Fused SDPA `ALiBi` | Ratio / delta |
| :--- | ---: | ---: | ---: |
| `1x` BPB (`1024`) | `2.0335` | `2.2546` | `-0.221 BPB` |
| `2x` tail BPB (`2048`) | `2.0764` | `2.3265` | `-0.250 BPB` |
| `4x` tail BPB (`4096`) | `2.0515` | `2.2899` | `-0.238 BPB` |
| `4x` eval throughput | `930,482 tok/s` | `419,091 tok/s` | `2.22x` |
| `4x` peak VRAM | `79 MiB` | `731 MiB` | `9.25x` less |
| KV state @ `4096` | `58.5 KiB` | `12,288 KiB` | `210x` smaller |

## Part 2 — Exact stiff adjoint and reversible BPTT (`CPU-only`, pure stdlib oracle)

**Question.** Does reverse-mode BPTT through stiff Quaternion-DeltaNet recurrences fail earlier than the forward pass, and which exact finite-field representation keeps both gradients and `O(1)`-memory state reversal bit-exact?

- **Bilinear stiff-adjoint death:** because `dL/dk` is bilinear in forward state and adjoint state, intermediate magnitudes scale with twice the forward bit-width. `FP32` `dK` suffers `100%` gradient death at `k=1e8` and `FP64` at `k=1e12` even while forward error remains `0.0`. At `k=1e14` the 62.2-bit `L8` modulus wraps (`89.3%` error), whereas the 78.1-bit `L10` basis stays `0.0` bit-exact on `dS_0`, `dV`, and `dK` inside `M_2(F_p)` via the `2x2` adjugate for quaternion conjugate-transpose (no decode).
- **`O(1)`-memory Householder reversibility (`alpha=1, beta=2`):** the update `S_t = S_{t-1} + 2(v_t - S_{t-1} k_t) k_t*` is its own inverse over exact residues; `L10` reverses `S_4096 -> S_0` and recovers `dS_0/dV/dK` with `0.0` error (`4,096x` activation-memory reduction vs `O(T)` checkpointing), while `BF16`/`FP32` reverse state drift and `FP64` `dK` drifts to `1.0`.
- **Contractive wall (`alpha < 1`):** rounded decay `floor(a*x / 2^r)` is non-injective, so Pigeonhole forbids zero-bit exact reversal. A deterministic Bijective Collision-Tape (emitting a raw bit only where the preimage size is 2, with collision locations known from `y` alone) restores `0.0` exact `T=1024` reversibility from `0.0303 bits/entry` (`alpha=63/64`, `2,111x` below FP64 checkpoint size vs Shannon floor `0.0227 bits`) up to `1.0000 bit/entry` (`alpha=1/2`, `64x` below FP64, exact Shannon saturation).
- **Co-Adaptive `min` meta-rubric:** selects `Hybrid_RNS_Rev_BPTT` (`R_HBoK = 1.0000`, `2.17x` relative compute cost, `0.012x` peak activation memory, `0.0` max `dK` error), whereas frozen-speed and frozen-memory rubrics Goodhart onto broken `BF16_Ckpt` and modulus-wrapped `RNS_L8_Rev_O1`.

## Files

| File | Role |
| :--- | :--- |
| `triton_wy_deltanet_hybrid.py` | Triton hybrid (`IEEE` WY + `TF32` scan) kernel definitions and gradient audit (`--audit-grad`, GPU required to run). |
| `scal_triton_crossover_race.py` | Crossover kernel sweep, mixed-precision surgery, `T_train=512/1024` races, and `R_HBoK` analysis (GPU benchmark script). |
| `triton_crossover_results.json` | Recorded crossover, surgery, length-race, and meta-rubric telemetry (`WEIGHTS=0`). |
| `MOVE1_PARTA3_TRITON_CROSSOVER_REPORT.md` | Full report for Part 1 (`UNCONTROLLED_LAPTOP_NOT_CLAIMED`). |
| `unified_rns_deltanet_adjoint_bench.py` | CPU stiff-adjoint, `T=4096` reversible BPTT, contractive collision-tape, and meta-rubric benchmark (CPU-only NumPy + PyTorch tensors, `CUDA_VISIBLE_DEVICES=""` enforced in-script; not rerun during CPU-only packaging). |
| `verify_unified_rns_adjoint_stdlib.py` | Pure-stdlib `Fraction`/`int` independent verifier (`C01`-`C04`, `T01`-`T05`) auditing the committed JSON. |
| `unified_rns_adjoint_results.json` | Recorded CPU adjoint and reversibility telemetry (`WEIGHTS=0`). |
| `UNIFIED_RNS_ADJOINT_REPORT.md` | Full report for Part 2 with updated SHA-256 receipts for the bundled files. |

## CPU-only reproduction of the exact verifier

Run inside this directory; no GPU is used and no weights are written:

```bash
python3 -I -B verify_unified_rns_adjoint_stdlib.py
python3 -I -O -B verify_unified_rns_adjoint_stdlib.py
python3 -I -B -W error verify_unified_rns_adjoint_stdlib.py
```

Expected summary in all three modes (`stdout` byte-identical): `PASS=4/4 FAIL=0 TRAPS=5/5`.

## Limits

- GPU results are exploratory (not preregistered), run on a single uncontrolled RTX 3080 Laptop at fixed short wallclock budgets; `UNCONTROLLED_LAPTOP_NOT_CLAIMED` applies to every GPU timing and throughput figure above and in the reports.
- Exact RNS guarantees hold modulo the composite product of the limb primes (`78.1` bits for `L10`); exceeding the signed dynamic range wraps by design (demonstrated by `L8` at `k=1e14`), and contractive exact inversion below `1.0` bit/entry requires the collision tape.
