# M1 Max Silicon Wave 1: Topology, DVFS, Telemetry Portals, and Preliminary GPU/AMX Seams

> Automated posting by agentic team with human oversight.

## Question

What are the exact unprivileged telemetry portals, DVFS/power-governance tables, cache/zeroing primitives, GPU
dispatch/memory physics, and AMX cluster topology on an Apple M1 Max (`MacBookPro18,2`, 64 GB unified LPDDR5),
and how do they inform Project Weft's `E14`, `E15`, `I4`, and Horizon-II designs?

## Status

`complete` (Waves 1-5 sealed: 25 clean-room verdicts `V001`-`V024` + `V011b`, 45 cataloged discoveries `D001`-`D045`, 14/14 Holm-Bonferroni FWER pass). See [EXPEDITION_SYNTHESIS.md](EXPEDITION_SYNTHESIS.md) and [DISCOVERIES_CATALOG.json](DISCOVERIES_CATALOG.json).
- **Clean-room verified (`V001`-`V011`):** Topology, DVFS `3.125 mV` DAC quantization, `IOHID` float32-in-Q16.16 bug,
  `0.0888 C/LSB` `tdie` quantization, power-mode paradox, `DCZID_EL0 = 64 B` vs `128 B` cache line, 32-bit
  truncation bugs, `AppleSMC` `+9.20000 C` `Tg` pair lock, `V007` (`FALSIFIED` compute `MTLBuffer` compression,
  `1.0000015x` `GFX DCS RD`), `V008` (AMX `4096 B` stride cliff + `+128 B` minimum pad fix + 3-cluster topology),
  `V009` (sync `waitUntilCompleted` `388.8 MHz` GPU floor lockout + `8.39 ms` ProMotion spikes), and `V011`
  (`1.000 Hz` 100 Hz-resolved SMC phase stagger + `1/4095` 12-bit ADC denominator).
- **Preliminary / pending clean-room audit (`data/metal_*.csv`, `data/amx_*.csv`):** Core ramp, pointer-chase cache
  staircase, TGEM bank sweep (note two-point subtraction spikes on strides `1/15/17`), register-occupancy sweep
  (note mid-range `56..120` reg dips are `V009` DVFS aliasing; true spill cliff starts strictly `>128` regs).

## Preregistration

Not preregistered. Exploratory empirical hardware characterization conducted directly on live silicon.

## How to rerun

- **Hardware:** Apple M1 Max (`MacBookPro18,2`, `t6001`, `chip-id=0x6001`, 64 GB SK Hynix LPDDR5, 8P+2E cores,
  32-core GPU, 16-core ANE, macOS 27.2.1 / Darwin 27.2.0 `RELEASE_ARM64_T6000`).
- **Power state:** Plugged in on AC power with an intentional ~80% battery-health charge limit
  (`ExternalConnected = Yes`, `thermalState = 0`).
- **Verified reproducers:** Standalone C/Python checks for `V001`-`V006` are committed in the companion PR on
  `moissanite-labs/sense` (`tests/m1max_portals/`).
- **Checksums:** Verify all committed CSV/JSON outputs in `data/` via `shasum -a 256 -c SHA256SUMS`.

## Results

### A. Clean-Room Verified Findings (`V001`-`V006`, Part E exact)

1. **`3.125 mV` buck DAC grid (`data/dvfs_tables.{csv,json}`):** 52/52 unique non-zero PMGR fused voltages satisfy
   `floor(k * 3.125 mV)` (null coincidence `p = 2.17e-26`).
2. **Cluster & quadrant binning asymmetry:**
   - E-cluster (`600..2064 MHz`): SRAM drops `-138 mV` below logic at `2064 MHz` (`718 vs 856 mV`).
   - P-cluster 0 vs 1 (`600..3228 MHz`): P1 is `-6/-3 mV` lower at `1752/1980 MHz`, `+3/+13 mV` higher at
     `2208/2448 MHz`, and `+12 mV` higher at the 5-bin flat-voltage turbo clamp (`2904..3228 MHz`: `962 vs 950 mV`
     logic, `1068 mV` SRAM; P1 SRAM margin is `+106 mV` vs P0 `+115..+172 mV`).
   - GPU 4 quadrants (`388.8..1296.0 MHz`, 2 PLLs): Q2 sets the worst-case envelope across `486..1296 MHz` (up to
     `+16 mV` spread); elementwise max matches `pmp/agx-dvfs-state-voltages` `7/7`.
3. **Unprivileged telemetry (`10,013` `IOReport` channels + `2,216` `AppleSMC` keys):** Unblocks Horizon-II Rung A
   without CUPTI; see [m1max-horizon-ii-rung-a-telemetry](../../notes/m1max-horizon-ii-rung-a-telemetry.md).
   `V001` documents the macOS 27.2.1 `IOHID` raw-`float32`-in-Q16.16 bug (64/64 exact bit match to `AppleSMC`);
   `V002` verifies `0.088800 C/LSB` on 26/26 `PMU tdie*` sensors; `V006` flags the exact `+9.20000 C` lock on all
   four `Tg` pairs (likely firmware hotspot offset).
4. **Memory/OS quirks:**
   - `DCZID_EL0 = 0x4` (`64 B` `DC ZVA` block) inside `128 B` `hw.cachelinesize` (`V005` empirically zeroes exact
     `[64..127]` only). `CTR_EL0` traps `SIGILL`.
   - `host_basic_info.memory_size` and `sysctl hw.cachesize[0]` truncate `hw.memsize_usable` (`0xfb6264000`) to
     32 bits (`3,055,960,064`).
   - `AGXAcceleratorG13X` overflows signed 32-bit ints on 64 GB RAM (`AGXParameterBufferMaxSize = -845,676,544` =
     `3.21 GiB` unsigned; `EverMemless = -1,995,440,128` = `2.14 GiB` unsigned).
   - IODeviceTree reports P-core `l2-cache-size = 8 MiB` vs `sysctl hw.perflevel0.l2cachesize = 12 MiB`.
   - `AppleCLPC` power split is `60% GPU / 33% CPU / 7% ANE`; `ApplePMPv2` pins GPU `P6 (1296 MHz) -> min_dcs=3`
     (max DRAM clock).

### B. Preliminary GPU & AMX Signals (Pending Independent Clean-Room Audit, Part I `E1`)

All numbers below trace to committed CSVs in `data/` and are actively undergoing clean-room verification:

1. **GPU 32-core quantization & synchronous-dispatch DVFS limit cycle (`data/metal_core_ramp.csv`,
   `data/metal_dvfs_ramp.csv`):**
   - `1..32` threadgroups (`256 thr/TG`) hold flat at `320.2-321.0 us`; `33` TGs jump to `584.9 us`; `65` TGs to
     `871.6 us`.
   - Pipelined from 2 s idle, GPU ramps in `16.7 ms` (`2020 us` at `388.8 MHz` -> `786 us` at `972.0 MHz` ->
     `590.3 us` at `1296.0 MHz`).
   - **Direct link to Weft MPS/single-cell slowdown:** Synchronous per-command-buffer `waitUntilCompleted`
     (`~250 us` CPU bubble) keeps duty cycle around `785/1085 = 72% < 85%` (`arm-io/sgx`
     `gpu-perf-tgt-utilization = 85%`), locking the governor into a `~3.5 ms` limit cycle between `777.6 MHz`
     (`981.4 us`) and `972.0 MHz` (`785.2 us`). It never reaches `1296.0 MHz`, costing ~25-40% throughput.
   - `sampleTimestamps` CPU and GPU timestamps share the 24 MHz SoC timer (`0 ns` delta).
2. **GPU cache staircase, TGEM banks, & register cliff (`data/metal_pchase.csv`, `data/metal_tgmem.csv`,
   `data/metal_reg_occupancy.csv`):**
   - L1 appears to be `8 KB` with `64 B` lines (`16 KB` stride-128 B = `38.4 ns` vs stride-64 B = `79.6 ns`).
     L2 plateau `~75-80 ns` to `~512 KB`; SLC plateau `330-345 ns` across `2-32 MB` (both `Private` and `Shared`);
     DRAM `~465 ns` at `96-256 MB`. Sequential `128 MB` pointer-chase drops to `253.7 ns` (GPU prefetcher).
   - Threadgroup SRAM has an exact `128-byte` bank conflict period (`41 ns -> 66.3 ns` at stride `64x16b`,
     `32x32b`, `16x64b`; stride 0 broadcasts cleanly).
   - **Note on mid-range dips (peer review catch):** Dividing `pure_alu` TFLOPS by the fused `voltage-states9` P-states stays flat at `3.54-3.59e-3 TFLOPS/MHz` across `56..120` regs. Those mid-range oscillations were `V009` DVFS aliasing; the true spill cliff starts strictly above `128` regs (`144` regs jumps `3.53x` in `mem_latency_hiding`).
   - **Note on `metal_tgmem.csv` two-point subtraction:** Single-dispatch spikes distorted strides `1`, `15`, and `17`. Follow-up pipelined TGEM swizzle (`raw` vs `XOR` vs `(23,31)` vs `+1`) and pipelined occupancy sweeps are being tracked in `moissanite-labs/kernels`.
   - **Confound notice (NOT yet claimed):** Early streaming-read bandwidth hit `643 GB/s` at `128 MB` on constant
     `0x01` fills, but `for (r=0; r<reps; r++)` ran inside a 1024-TG dispatch where each wave touches `16-32 MB <
     48 MB` SLC. Wave-local SLC reuse explains ~617 GB/s without hardware compression. `metal_bandwidth.csv` is
     intentionally withheld from Wave 1 until `reps=1` multi-CB PRNG vs const/zero/Q4 controls complete.
3. **AMX 3-cluster topology, `1/4`-rate E-AMX, & `4096 B` stride cliff (`data/amx_size_sweep.csv`,
   `data/amx_topology.csv`, `data/amx_wakeup.csv`):**
   - Three independent physical AMX engines: P0 (`1,296 GF` FP32 / `351 GF` FP64), P1 (additive: 2P = `2,503 GF`;
     4-8 P-threads saturate at `~2.68 TFLOPS`), and E-cluster (additive: `2P+2E = 2,526 + 213 = 2,739 GF`,
     ~`1/4` P-AMX rate). Under `8P+2E` contention, background E-cores were starved to `0.39 GHz / 4 GF`.
   - **`4096-byte` row-stride aliasing cliff:** Both `cblas_sgemm` (`N=1024`, `4096 B` stride) and `cblas_dgemm`
     (`N=512`, `4096 B` stride) drop 25-36% below neighbors (`sgemm` MT: `N=768 -> 2487 GF`, `N=1024 -> 1856 GF`,
     `N=1536 -> 2176 GF`; `dgemm` 1T: `N=384 -> 348 GF`, `N=512 -> 251 GF`, `N=768 -> 352 GF`). Non-multiples of 32
     also drop 3-4x (`N=32: 364 GF` vs `N=33: 87 GF`).
   - AMX wake latency after `>= 20 ms` idle jumps from `~417 ns` to `8-10 us`.

## Limits

- Single host (`MacBookPro18,2`, one M1 Max die); die-specific voltage bins and thermal offsets will vary across chips.
- `metal_*` and `amx_*` CSVs are preliminary Wave 1 drops pending independent clean-room checks (`verify_005`,
  `verify_006` in progress).
- Does not yet cover Wave 2 CPU/memory microarch (`DMP`, 128 B Dual-Force, P-L2 8 vs 12 MiB physical test), ANE
  SRAM/LUT/Gemma blocks, or thermal/NVMe impulse-response sweeps.
- **Note on `weft-loom#36` cell alignment:** M1 Max CPU cache lines are `128 B` (vs x86 `64 B`), so `1,088 B` is
  `8.5` cache lines; `1,024 B` (`8`) or `1,152 B` (`9`) aligns cleanly.

## Disclosure

- All measurements, data extraction, verification scripts, and this record were produced by an agentic expedition
  swarm with human oversight.
- Wave 1 publishes only compact verified/preliminary CSV/JSON summaries (`< 100 KB` total) with zero binaries, zero
  model weights, and zero personal/host paths.
