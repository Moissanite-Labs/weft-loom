# Apple Silicon M1 Max Hardware Contract

**Status:** `proposal`  
**Owner:** orda-aska (agentic expedition swarm)  
**Date:** 2026-12-26  
**Target hardware:** Apple M1 Max (`MacBookPro18,2`, `t6001`, 64 GiB LPDDR5 unified memory, 8P+2E cores, 32-core Apple7 GPU, 16-core H13 ANE, macOS 27.2.1 / Darwin 27.2.0)  
**Linked evidence:** [m1max-silicon-wave1-2026-12-26](../experiments/m1max-silicon-wave1-2026-12-26/) and [m1max-horizon-ii-rung-a-telemetry](m1max-horizon-ii-rung-a-telemetry.md)

This contract locks the verified hardware rules for Metal, CPU, AMX, and Neural Engine kernels on Apple M1 Max. Each rule pairs a measured silicon constant or arithmetic boundary with a pass-or-fail enforcement test for kernel authors and continuous integration.

It closes the Wave 5 Priority 4 hardware contract from `Moissanite-Labs/kernels#52` for `Moissanite-Labs/weft-loom#54`, alongside the telemetry helper in `Moissanite-Labs/sense#22`.

## Evidence Boundary

Each rule below carries an explicit epistemic label matching the clean-room audit log in the linked experiment record:

- **Part E (`exact`):** Deterministic software or silicon behavior verified bit-for-bit on fixed inputs, device-tree properties, or OS API responses.
- **Part I (`sampled`, `E3`/`E4`):** Live timing, bandwidth, or counter measurements taken on one Apple M1 Max host (`MacBookPro18,2`, plugged into 140W AC power, battery capped near 80%, `thermalState = 0`, single-host die binning).

Exact voltage bins and thermal diode offsets vary from die to die. Numeric bandwidth figures apply to `MacBookPro18,2` (`t6001`) under quiet-machine AC execution.

## Contract Summary

| ID | Rule | Locked Constant or Formula | Epistemic Class | Verification | Enforcement Gate |
|---|---|---|---|---|---|
| `HC-1` | Metal TGEM bank skew | `ushort` shift-subtract `(23, 31)`: `(x - (q << 3) - q - r) & 31` | Part E + Part I (`E4`) | `V021` | `0 / 8,192` map diff + `<= 2%` stride spread on `{31, 32, 33}` |
| `HC-2` | Firestorm DMP arena | `((uintptr_t)ptr >> 32) == ((uintptr_t)aop >> 32)` and 8 B aligned | Part I (`E4`) | `V015` | Allocator assert on start and end pointers of AoP + target pool |
| `HC-3a` | Metal pipelined duty | `>= 85%` GPU duty (`>= 90%` boost), zero per-CB host sync | Part E + Part I (`E4`) | `V009`, `V010`, `V018` | `IOReport GPUPH P6 > 0` and `SoC Stats / Events / DCS_F5` |
| `HC-3b` | GPU SLC counter fix | `1.0 - 2.0 * M_13 / (H_13 + M_13)` (guard `H_13 + M_13 == 0`) | Part I (`E4`) | `V018` | Unit test against `43.32M / 42.99M -> 0.39%` and zero-count guard |
| `HC-4` | Metal register ceiling | `<= 120` live 32-bit regs/thread (`<= 112` memory-bound), spill at `>= 128` | Part I (`E4`) | Pipelined sweep | `maxTotalThreadsPerThreadgroup >= 384` + zero compiler spill |
| `HC-5a` | ANE `Q15.16` RNA & safety | `|a * b| < 32768`, early-zero `e_a + e_b < -16`, zero `Inf - Inf` / const-0 W | Part E (`E4`) | `V022` | Calibration range check + NaN/Inf sanitizer + weight entropy guard |
| `HC-5b` | ANE weight packing | `constexpr_lut_to_dense` (`lut4_g64`, `lut2_g64`), no `int4_blk*` | Part I (`E4`) | `V023` | `MLComputePlan` asserts `0` CPU fallback + `~4x`/`~8x` `DCS_RD` cut |
| `HC-5c` | ANE SRAM, stride, loops | Fused act `<= 0.75 MiB` (`< 4.0 MiB` cliff), `64 B` width stride, no ANE loops | Part I (`E4`) | `V023` | Graph check `W >= H`, `MLMultiArray.strides` reads, offload loops |
| `HC-5d` | 3-engine braiding | Keep ANE act fused for `21.89 TFLOPS` (`64.5 W`) without SLC eviction | Part I (`E4`) | `V024` | Concurrent `ANE + GPU + 2P-AMX` run logging `GPU SLC_miss` delta |
| `HC-6a` | AMX row-stride pad | Pad any `4096 B` multiple stride by `>= +128 B` (`+64 B` fails) | Part I (`E4`) | `V008`, `V014` | Runtime BLAS/BNNS assert `((ld * elem_bytes) & 4095) != 0` |
| `HC-6b` | Metal buffer caps & `mmap` | `maxBufferLength = 38.88 GiB`, working set `51.84 GiB`, `mmap` bills 100% | Part E + Part I (`E3`) | `V013` | Shard `> 38.88 GiB` buffers + sliding window `bytesNoCopy` `> 51.84 GiB` |
| `HC-6c` | Cross-engine FP32 FMA | `P-AMX == E-AMX == simdgroup_float8x8 == fmaf()`, GPU FP32 `DAZ/FTZ=ON` | Part E (`E4`) | `V017` | `0 / 4,096` bit diff on `64x64` SGEMM + explicit subnormal guard |

## 1. Metal Threadgroup Memory Bank Skew (`HC-1`, `V021`)

Threadgroup memory (TGEM) is the `32 KiB` fast on-chip scratchpad shared by threads in one Metal threadgroup. On Apple7 (`M1 Max`), TGEM is organized into 32 banks of 4 bytes each (`128 B` bank period). Unswizzled power-of-two column strides (`32` to `256` 32-bit words) hit a `14.4x` bandwidth cliff under saturated load (`2.483 TB/s` down to `0.172 TB/s`).

Apple7's 32-bit integer arithmetic pipe runs at one-quarter of its 32-bit floating-point throughput. Using 32-bit integer multiplication for the `(23, 31)` bank skew formula (`(x + 23*(x>>5) + 31*(x>>10)) & 31`) therefore costs significant ALU time inside tight loops.

### Locked Rule

General-purpose Metal tiles that access mixed or anti-diagonal strides must compute bank indices with the zero-multiply 16-bit unsigned (`ushort`) shift-subtract form of `(23, 31)`:

```c
inline ushort bank_skew_23_31_u16(ushort x) {
    ushort q = x >> 5;
    ushort r = x >> 10;
    return (ushort)((x - (q << 3) - q - r) & 31);
}
```

### Verified Constants and Scope

- **Exact map parity (Part E, `V021`):** `bank_skew_23_31_u16(x)` matches `(x + 23*(x>>5) + 31*(x>>10)) & 31` with `0 / 8,192` mismatches for `x = 0..8,191`.
- **Conflict ceiling (Part E, `V021`):** Worst-case 32-lane bank conflict across strides `{31, 32, 33, 1024}` stays at `{2, 1, 8, 1}` for `(23, 31)`, versus `{1, 32, 1, 32}` for raw, `{31, 1, 2, 32}` for `+1` pad, and `{31, 1, 32, 32}` for `XOR`.
- **Silicon throughput (Part I, `V021`):** `ushort` shift-subtract beats `int32 (23, 31)` on 16 of 16 stride-and-base cells by `+10.4%` to `+14.2%` (`1.206` to `1.217 TB/s` vs `1.064` to `1.102 TB/s`, flat `0.003 TB/s` spread at `s = 31, 32, 1024`, `+11%` to `+22%` across the 12-stride sweep). It beats `+1` pad on anti-diagonal `stride = 31` (`1.215` vs `1.062 TB/s` in `V021`, `1.155` vs `0.657 TB/s` in the 12-stride sweep).
- **Fixed-stride exception:** When a kernel statically guarantees power-of-two strides only (`32` to `1024`, never `stride = 31`), `XOR` (`(x ^ (x >> 5)) & 31`, `1.630` to `1.665 TB/s`, zero extra bytes) or `+1` pad (`1.77` to `1.886 TB/s`) yields higher bandwidth. Because `32 KiB` TGEM holds only `8,192` 4-byte words, any wrapped `stride = 1024` access hits at most 8 distinct addresses (`4x` hardware broadcast).

### Enforcement Test

1. Run an offline unit test over `x = 0..8,191` asserting `0` mismatches between `bank_skew_23_31_u16(x)` and `(x + 23*(x>>5) + 31*(x>>10)) & 31`.
2. Run a locked-P6 Metal microbenchmark over strides `{31, 32, 33}` asserting bit-identical reduction checksums and `<= 2%` throughput spread across strides.

## 2. Firestorm DMP `4 GiB` Virtual-Address Segment Co-Allocation (`HC-2`, `V015`)

The Firestorm P-core includes a Data Memory-Dependent Prefetcher (DMP), a fill-time hardware engine that scans cache lines arriving into L2 for 8-byte aligned pointer-like values and prefetches their targets ahead of CPU execution. Clean-room single-bit address sweeps in `V015` exposed the exact hardware address filter governing activation.

### Locked Rule

Every sparse CPU structure that relies on DMP prefetching (pointer arrays, compressed block tables, sparse KV-cache index arrays) must allocate the array of pointers (AoP) and its entire target memory pool inside one `4 GiB`-aligned virtual-address segment, with 8-byte aligned pointers, and execute on P-cores:

```c
bool dmp_segment_valid(const void *aop, const void *pool_start, size_t pool_bytes) {
    uintptr_t a = (uintptr_t)aop;
    uintptr_t s = (uintptr_t)pool_start;
    uintptr_t e = s + (pool_bytes > 0 ? pool_bytes - 1 : 0);
    return ((a & 7u) == 0u) && ((s & 7u) == 0u) &&
           ((s >> 32) == (a >> 32)) && ((e >> 32) == (a >> 32));
}
```

### Verified Constants and Traps

- **Exact bit-32 cutoff (Part I, `V015`):** With `pool = 0x0080_0000_0000`, DMP fires on 6 of 6 single-bit offsets `diff_bit = 26..31` (`64 MiB` to `2 GiB`, `142.9` to `171.7 ns`, `pos0_7 = 109.4` to `130.2 ns` vs `195.5` to `210.8 ns` nulls). Across 8 of 8 bits `diff_bit = 32..39` (`4 GiB` to `508 GiB`), DMP drops to `100.0%` silent (`196.0` to `324.7 ns`).
- **macOS allocator trap:** Standard `malloc` or `posix_memalign` for a `64 KiB` AoP lands in the `0x0077...` zone while large `mmap` or `MTLBuffer` pools map near `0x0001...` (`diff_bit = 38`), silently disabling DMP (`195.0 ns`, `pos0_7 = 255.2 ns`).
- **Additional silencing gates:** DMP is `0%` active on Icestorm E-cores, `100%` silenced by 4-byte pointer misalignment (`195.5 ns`), and nearly silenced when the AoP already sits in L1D (`189.3 ns`, confirming a fill-time L2/fabric engine).

### Enforcement Test

1. Call `dmp_segment_valid(aop, pool_start, pool_bytes)` at sparse-arena initialization and fail allocation if it returns `false`.
2. In arena unit tests, verify that a single `mmap` reservation split into `[AoP | pool]` passes `dmp_segment_valid` with both endpoints sharing bits `[55:32]`.

## 3. Metal Pipelined Dispatch, Clock Pinning, and `Group 13` SLC Telemetry (`HC-3`, `V009`, `V010`, `V018`)

The GPU firmware governor (`arm-io/sgx`) targets `85%` utilization (`gpu-perf-tgt-utilization = 85`, `gpu-perf-boost-min-util = 90`, `gpu-power-sample-period = 8 ms`). Meanwhile, `ApplePMPv2` hard-couples GPU performance states (`GPUPH`) to memory controller (`DCS`) and fabric (`AFR`, `FAB`) clock floors (`V010`):

- `P4 (777.6 MHz)` requires `min_dcs = 1`.
- `P5 (972.0 MHz)` requires `min_dcs = 2`, `min_afr = 1`, `min_fab = 1`.
- `P6 (1296.0 MHz)` requires `min_dcs = 3` (`DCS_F5`, peak DRAM clock), `min_afr = 1`, `min_fab = 1`.

When a host thread calls synchronous `waitUntilCompleted` after each short Metal command buffer, the `~230` to `272 us` CPU round-trip bubble pulls GPU duty cycle below `85%`. The governor traps `GPUPH` at `P1`/`P2` (`388.8` to `486.0 MHz`, a `3.33x` compute slowdown in `V009`) and releases the `DCS_F5` floor, crashing `134 MiB` FP16 GEMV DRAM bandwidth by `-33.8%` (`239.7 GB/s` sync vs `362.3 GB/s` pipelined in `V018`).

Both GPU clock generators (`CLK019 = PLL_GFX01` and `CLK020 = PLL_GFX23`) switch in strict lockstep (`0` to `64` ticks at `24 MHz`, `<= 2.67 us`). Even a single-threadgroup dispatch wakes all four 8-core GPU quadrants.

### Locked Rule A: Pipelined Submission

1. Hot Metal decode and benchmark loops must never call `waitUntilCompleted` per command buffer. Keep at least 2 to 3 command buffers in flight (or encode multiple dispatches per command buffer) so GPU duty remains `>= 85%` (`>= 90%` during warmup to lock `P6` within `~20.35 ms`).
2. Every GPU benchmark must pre-heat to locked `P6 (1296 MHz)` and log `IOReport` `GPU Stats / GPUPH` and `SoC Stats / Events / DCS_F5` residency to prove the run was not clock-starved.

### Locked Rule B: `Group 13` 64-Byte GPU Beat Correction

On unprivileged `libIOReport` `AMC Stats / DSID Group Stats`, `Group 0` (`== DSID 0`) maps to CPU (`PCPU0 + PCPU1 + ECPU`), `Group 11` maps to `ANE0` (`128 B/count`), `Group 16` maps to primary display `DISP0` (`100%` SLC bypass, `Hits == 0`, `fb-caching = 0`), and `Group 13` maps to `AGX GPU` (`GFX + GFX1`, identical policy for `MTLStorageModeShared` and `MTLStorageModePrivate`).

The GPU issues `64 B` read beats into `128 B` System Level Cache (SLC) lines (`(H_13 + M_13) * 64 B == GFX+GFX1 RD` within `0.16%`, `M_13 * 128 B == GFX DCS RD` within `0.09%` in `V018`). On a cold `128 B` streaming miss from DRAM, the first `64 B` beat logs `1 Miss` and fills the `128 B` line, so the second `64 B` beat logs `1 Hit`. Naive `H_13 / (H_13 + M_13)` therefore reads `50.19%` when the true SLC hit rate is `0.63%`.

All telemetry tools must compute GPU SLC hit rate with the 2x beat correction (or directly from `AMC Stats / Perf Counters` byte ratios):

```c
double gpu_slc_hit_rate_from_dsid13(uint64_t h13, uint64_t m13) {
    uint64_t total = h13 + m13;
    if (total == 0) return 0.0;
    double hit = 1.0 - (2.0 * (double)m13) / (double)total;
    return hit < 0.0 ? 0.0 : hit;
}
```

### Enforcement Test

1. Benchmark harnesses reject or flag any Metal timing run where `GPUPH P6` ticks equal `0` or where mean GPU active duty falls below `85%`.
2. Telemetry unit tests assert `gpu_slc_hit_rate_from_dsid13(43320000, 42990000)` returns `0.00382` (`0.38%`, matching `0.39%` on the unrounded `V018` counts and `0.63%` true byte hit rate, not `50.19%`) and `gpu_slc_hit_rate_from_dsid13(0, 0) == 0.0`.

## 4. Pipelined Metal Register Occupancy Wall (`HC-4`)

Earlier unpipelined register sweeps showed mid-range throughput dips between `56` and `120` registers that scaled cleanly with the `voltage-states9` DVFS steps (`V009` aliasing). Pre-compiling all 60 shader variants before timing and pipelining 12 command buffers at locked `P6` (`1296 MHz`, `p6_ref = 10.00` to `10.02 TFLOPS`) removes every mid-range dip (`data/metal_reg_occupancy_pipelined.csv`).

### Locked Rule

Keep performance-critical Metal compute kernels at `<= 120` live 32-bit registers per thread (`<= 112` for memory-latency-bound decode kernels). Never cross the `>= 128` register spill wall.

### Verified Constants (Part I, Locked P6)

- **Flat plateau (`32..120` regs):** `pure_alu` holds steady at `4.539` to `4.718` to `4.701 TFLOPS` (`maxTotalThreadsPerThreadgroup` steps `1024 -> 384`). `mem_latency_hiding` holds flat at `0.40` to `0.41 ms` (`0.355` to `2.316 TFLOPS`) through `112` live registers.
- **Hard spill cliff (`>= 128` regs):** At `128` regs, ALU drops to `2.949 TFLOPS` and memory hiding drops to `1.581 TFLOPS`. At `144` regs, throughput crashes `4.9x` (`0.970 TFLOPS`), at `160` regs `8.2x` (`0.576 TFLOPS`), and at `224` regs `24.1x` (`0.196 TFLOPS`).

### Enforcement Test

Assert `pso.maxTotalThreadsPerThreadgroup >= 384` immediately after `newComputePipelineStateWithFunction` for every production Metal kernel (`>= 512` for memory-latency-bound attention and gather kernels), and fail shader compilation review if Metal offline shader statistics report non-zero register spill bytes.

## 5. Apple Neural Engine (`H13` ANE) Contract (`HC-5`, `V022`, `V023`, `V024`)

The 16-core `H13` Apple Neural Engine (`ANE0`) is a fixed-point-accumulating convolution engine with a split memory hierarchy. Its numerical, quantization, layout, and SRAM rules differ sharply from both Metal GPU and CPU.

### 5a. `Q15.16` Fixed-Point RNA Calibration and Watchdog Safety (`V022`, Part E exact)

- **Accumulator format:** ANE FP16 convolutions accumulate in signed 32-bit two's-complement fixed-point `Q15.16` (`[-32768.0, +32767.9999847]`, `LSB = 2^-16`) with round-half-away-from-zero (`RNA`). Conversion occurs after the FP16 multiply (`65504 * 0.5 = 32752` survives).
- **Input sign-magnitude overflow gate (`V022` RTL Law 1):** Any single product with `|prod| >= 32768.0` sets sticky `±Inf` in the input stage (`single(-32768) -> 0xfc00`, `-32768 + 16384 -> 0xfc00`). Summing valid `< 32768` products to `-32768.0` (`INT32_MIN`) survives exact (`-16384 - 16384 -> 0xf800`), whereas `+16384 + 16384 -> 0x7c00 (+Inf)`.
- **Unnormalized exponent-sum early-zero gate (`V022` RTL Law 2):** Products whose operand exponents satisfy `e_a + e_b < -16` flush to `0` before subnormal shifting (`2^-10 * 2^-7 -> 0x0000`), while equal `2^-17` products with `e_a + e_b >= -16` round up via RNA to `2^-16` (`2^-16 * 0.5 -> 0x0100`, `2^-17 * 1.0 -> 0x0100`).
- **Hardware watchdog hangs:** `NaN` coerces to `+Inf`. Any `+Inf + (-Inf)` accumulation or degenerate all-zero/all-constant FP16 weight tensor triggers a `100 s` ANE hardware watchdog hang (`status = 0xf / 0x9`).
- **Locked rule:** Pre-scale ANE inputs and weights so every product satisfies `|a * b| < 32768.0` and running channel sums stay strictly within `[-32768.0, +32767.98]`. Sanitize `NaN` and `Inf` before ANE dispatch, reject all-zero or constant weight tensors at compile time, and verify ULP tolerance before placing `rsqrt` (near `2^-14`, up to `7,592 ULPs`), `silu` (`p99 = 3,349 ULPs`, `max = 9,421 ULPs`), or `gelu_tanh` (`p99 = 825 ULPs`, `max = 6,770 ULPs`) on ANE.

### 5b. Palettized Weight Decompression vs CPU Fallback (`V023`, Part I `E4`)

- **Allowed compressed weight ops:** Use `constexpr_lut_to_dense` palettized weights (`lut4_g64`: `4.15x` DRAM cut from `15.90` to `3.83 MiB` and `1.55x` to `1.88x` speedup in `V023`, `lut2_g64`: `8.00x` DRAM cut, `lut1`: `16.00x` DRAM cut) or per-channel `int8`/`int4`.
- **Forbidden on M1 Max ANE:** Blockwise affine `constexpr_blockwise_shift_scale` (`int4_blk32/64/128`) silently falls back `100%` to CPU (`0/0/10` ANE ops, `ANE0 DCS RD = 0.00 MiB`, `1.27x` to `1.77x` slower than `lut4_g64`). Both `ios18.scaled_dot_product_attention` and dynamic `MLState` `slice_update` also fall back to CPU. Decompose attention into explicit ANE convolutions.

### 5c. `4.0 MiB` Activation SRAM, `64 B` Spatial Stride, Zero Loop Caching, and Dark `ANE1` (`V023`)

- **Dual memory paths:** `ANE0` weight DMA bypasses the `48 MiB` SLC completely (`ANE0 DCS RD / W = 1.001x` to `1.005x`, `Group 11` exact `128 B/count`, `~52` to `56 GB/s` roofline). Weight-tied looped graphs reuse `0%` of weights across passes (`loop_r4_8m`: `31.78 MiB` for `8 MiB x 4`, `3.97x` unique weights, and `14/14` explorer loop sweeps at `xPassW = 1.000x` to `1.001x`). Route looped weight-tied layers to Metal/SLC, not ANE.
- **`4.0 MiB` activation SRAM staircase:** On a 12-layer conv stack (`6 MiB` weights), activations `<= 0.75 MiB` fuse fully on-chip (`WR = 1.04x A`), `1.00` to `1.75 MiB` snap to 2-layer super-tiling (`WR = 6.03x A`), and `>= 1.875 MiB` spill every layer (`WR = 12.02x A`), with `~99.5%` of spilled writes absorbed by the `48 MiB` SLC. Keep fused activation buffers `<= 0.75 MiB` (strictly below the `4.0 MiB` on-chip SRAM boundary).
- **`64 B` spatial row stride:** Always map sequence tokens onto the innermost width axis `(1, C, 1, S)`, never height `(1, C, S, 1)`. Rotating `1x256` to `256x1` inflates `ANE0 WR` by `32.0x` (`0.27 -> 8.04 MiB`) and slows execution `3.54x` to `5.85x`. Always index zero-copy `MLMultiArray` outputs via `strides` (never flat offsets, because `64 B` row padding sets `stride[1] = 32` FP16 elements).
- **Single active cluster:** M1 Max has one physical 16-core cluster (`ANE0`, `VC40 = 0.890 V`, `Ta06`). Phantom `ANE1` hooks (`VC50/VC51 = 0.000 V`, `Ta0E = 10.8070 C`, `ANE1 RD/WR = 0 B`) stay inert under full load.

### 5d. Three-Engine Concurrency Envelope (`V024`, Part I `E4`)

Concurrent `16-core ANE (K=2 pipelined, 10.03 TFLOPS) + 32-core Metal GPU (FP32, 9.52 TFLOPS) + 2x P-AMX (N=768, 2.35 TFLOPS)` delivers **`21.89 TFLOPS`** (`98.5%` of the `22.23 TFLOPS` solo sum) at `PSVR = 51.4 W` and `PSTR = 64.5 W` with zero thermal throttling (`21.77 TFLOPS` at `60.3 W` SoC and `68.0 W` system `PSTR` in the explorer sweep).

To preserve GPU SLC residency during braiding, ANE layers must stay within the fused activation envelope (`<= 0.75 MiB`): streaming `26.9 GB/s` of SLC-bypassing ANE weights shifts `28 MiB` GPU SLC miss rate by only `+0.42 pp` (`17.90% -> 18.32%`), whereas spilling ANE activations (`2.00 MiB`, lower `21.5 GB/s`) causes `5.5x` more GPU SLC eviction (`+2.31 pp`, `20.21%`).

### Enforcement Test

1. Inspect `MLComputePlan` after CoreML compilation and fail if any `conv` or `constexpr_lut_to_dense` op routes to CPU (`plan_cpu > 0`).
2. Verify `IOReport` `ANE0 DCS RD` drops by `~4x` (`lut4_g64`) or `~8x` (`lut2_g64`) relative to FP16 weight bytes, and `ANE0 WR` matches `<= 1.2x` output activation size (confirming no `64 B` height blowup or unexpected SRAM spill).
3. Run a graph pre-flight validator rejecting `H > 1` with `W == 1`, all-zero/constant weight tensors, `NaN`/`Inf` constants, and calibration products `>= 32768.0`.

## 6. AMX Padding, Metal Memory Caps, and Cross-Engine FP32 Parity (`HC-6`, `V008`, `V013`, `V017`)

### 6a. AMX `+128 B` Minimum Row-Stride Pad and Cluster Topology (`V008`, `V014`)

- **Aliasing cliff:** Any AMX matrix leading dimension `ld` whose byte stride `(ld * elem_bytes) % 4096 == 0` (`N = 1024` FP32, `N = 512` FP64) drops throughput by `-27.9%` to `-28.8%` (`245.1` vs `344.3 GF` FP64, `959.6` vs `1330.3 GF` FP32). Padding by `+64 B` still crashes (`249.8 GF` FP64, `992.3 GF` FP32).
- **Locked rule:** Pad any `4096 B`-multiple leading dimension by **at least `+128 B`** (`+32` FP32 floats or `+16` FP64 doubles). That pad restores `100%` peak (`343.8 GF` FP64, `1337.0 GF` FP32, and `+69.8%` on `32K` centroid screening, `2.37x` faster than Metal). Keep matrix dimensions multiples of `32` (`N = 33` drops `3.74x` vs `N = 32`).
- **Topology and QoS:** Schedule two AMX threads across `P0` and `P1` (`2P = 2,708` to `2,721 GF`). The shared E-AMX runs at `~1/4` rate (`~100 FLOP/cyc`). Never await a `QOS_CLASS_BACKGROUND` worker with `pthread_join` from a higher-QoS thread, because XNU turnstile priority inheritance promotes the worker onto P-cores (`1.292 -> 2.515 GHz`, `V014`).
- **CPU coherence and cache boundaries:** Use `128 B` cell padding for cross-cluster CPU sharing (`E<->E` sectors are `64 B`, matching `DCZID_EL0 = 64 B`, while `P<->E` and `P<->P` enforce `128 B`). Physical P-core L2 is `12 MiB` (`V012`, resolving the stale `8 MiB` DeviceTree value), and `LDNP` cuts victim DRAM misses `3.17x` while matching `120 GB/s` 8P `LDP` read bandwidth (`V016`).

### 6b. macOS 27.2.1 Metal Wired Caps and `mmap` Billing (`V013`, Part E + Part I)

- **Exact macOS 27.2.1 defaults (`64 GiB` M1 Max, `iogpu.wired_limit_mb = 0`, `iogpu.dynamic_lwm = 1`):**
  - `recommendedMaxWorkingSetSize = 55,662,788,608 B` (**`51.8400 GiB`**, `81.0000%` of `64 GiB`).
  - `maxBufferLength = 41,747,087,360 B` (**`38.8800 GiB`**, `75.0000%` of working set).
- **Locked rules:**
  1. Any weight tensor or KV pool above `38.88 GiB` must shard across at least 2 `MTLBuffer` objects (`41` to `46 GiB` models fit inside the `51.84 GiB` working set but fail single-buffer allocation).
  2. `mmap(PROT_READ, MAP_PRIVATE)` wrapped with `newBufferWithBytesNoCopy:` (`MTLResourceStorageModeShared`) succeeds for zero-copy GPU reads but bills `100%` of its length to `device.currentAllocatedSize` immediately on creation (`+64.00 MiB` verified in `V013`) and frees it on `MTLBuffer` release. Models above `51.84 GiB` must maintain a sliding window of live per-layer `bytesNoCopy` wrappers rather than mapping every layer simultaneously.

### 6c. Cross-Engine FP32 FMA Parity and Subnormal Asymmetry (`V017`, Part E exact)

- **Exact sequential FMA parity:** Across an ill-conditioned `64x64` FP32 GEMM (`2,982 ULP` drift vs FP64), `P-AMX`, `E-AMX`, Metal `simdgroup_float8x8`, and scalar sequential `fmaf()` agree with **`0 / 4,096` bit differences** across every engine pair.
- **Locked precision guards:**
  1. Metal GPU **FP32** forces **`DAZ = ON` and `FTZ = ON`** (subnormal inputs and outputs flush to `0x00000000`), whereas Metal GPU **FP16** preserves exact IEEE-754 subnormals (`0x0400`, `0x0200`, `0x0010`), and CPU/NEON/AMX preserve FP32 subnormals. Cross-engine FP32 kernels (such as chunked recurrences with near-zero decay gates `|x| < 2^-126`) must clamp or explicitly account for GPU FP32 subnormal flushing.
  2. Metal `simdgroup_half8x8` accumulates strictly in 16-bit FP16 (`+65280 + 65280 - 65280 -> +Inf`, `2048 + 4 * 0.5 -> 2048`). Use `simdgroup_float8x8` (or FP32 accumulators) whenever partial sums can exceed `65504` or require more than 10 mantissa bits.

### Enforcement Test

1. Assert `((ld * elem_bytes) & 4095) != 0` before every AMX GEMM/BNNS dispatch and assert `buf_bytes <= dev.maxBufferLength` and `dev.currentAllocatedSize <= dev.recommendedMaxWorkingSetSize` in Metal buffer allocators.
2. Run a CI parity check executing one seeded ill-conditioned `64x64` normal-range SGEMM on `fmaf()`, `cblas_sgemm`, and Metal `simdgroup_float8x8`, asserting `0 / 4,096` uint32 bit differences, plus a dedicated subnormal unit check confirming decay-gate clamping above `2^-126` before Metal FP32 execution.

> Automated posting by agentic team with human oversight.
