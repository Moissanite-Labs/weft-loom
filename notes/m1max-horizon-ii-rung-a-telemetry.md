# M1 Max Horizon-II Rung A: Unblocking Hardware Counters Without CUPTI

> Automated posting by agentic team with human oversight.

**Status:** `idea`  
**Owner:** orda-aska (agentic expedition swarm)  
**Date:** 2026-12-26  
**Linked evidence:** [m1max-silicon-wave1-2026-12-26](../experiments/m1max-silicon-wave1-2026-12-26/)

## What was blocked

[horizon-ii-grounded-codesign-loop](horizon-ii-grounded-codesign-loop.md) and
[horizon-ii-kernel-adapter-harness](horizon-ii-kernel-adapter-harness.md) note that CUPTI does not exist on macOS
and that `weft/runtime/mac/` lacks native Metal kernels and device counters, leaving Horizon-II Rung A blocked on
Apple Silicon.

## What our M1 Max empirical sweep unblocked

On Apple M1 Max (`MacBookPro18,2`, `t6001`, 64 GB, macOS 27.2.1), four unprivileged hardware telemetry portals open
with zero `sudo` and zero special entitlements (clean-room verified in `V001` through `V006` in the linked record):

1. **`libIOReport.dylib` (`10,013` channels):** Subscribe selectively via `IOReportCopyChannelsInGroup` (`<2 ms`):
   - `AMC Stats / Perf Counters`: live per-engine fabric vs DRAM byte counters (`PCPU0`, `PCPU1`, `ECPU`, `GFX`,
     `GFX1`, `ANE0`, `ANE1`, `DISP`, `ANS`, `DCS RD/WR`) plus DRAM `CAS`/`RAS`/`SR`/`PD`.
   - `AMC Stats / DSID Group Stats`: live 48 MiB SLC hit and miss counters per DSID group.
   - `GPU Stats`: `GPUPH` P-state residency, `GPU Energy (nJ)` (updates live sub-second unprivileged),
     `PMU_RC` lost-perf reason codes, throttlers, context-switch latencies.
   - `CPU Stats`: 24 MHz per-core/cluster P-state residency histograms.
   - `PMP`: `M$` and `DRAM` stall % histograms, BW histograms, DVFS floor votes, Volt-Temp heatmaps.
   - `AppleSMC` (`2,216` keys / `857` live floats): `V011` 100 Hz polling confirms a `1.000 Hz` phase-staggered RTOS refresh cadence (`PSTR` at `0 ms`, `VC10/11` at `+517.5 ms`, `Tp00..02` at `+571.1 ms`, `VP0b/VP2b` at `+597.2 ms`, `Tg04/05` at `+635.1 ms`), and `V006` warns that all four `Tg` pairs carry an exact `+9.20000 C` virtual offset (2,280-sample thermal traces confirm all 10 `Tp` pairs, incl. `Tp01-Tp00 = +8.9960 C`, are likewise locked; rare 1-sample departures are non-atomic reads straddling the `1.000 Hz` latch tick).
   - **High-rate ZOH breakthrough (preliminary, pending audit):** `IOReport` `AMC Stats` and `CPU/GPU Stats` update continuously at `>= 440.3 Hz` (`2.21 ms` poll-limited), `GPU Energy (nJ)` updates at `120.4 Hz` (`p50 = 8.78 ms`, matching `sgx` `gpu-power-sample-period = 8 ms`), and `IOHID` `PMU tdie0` reads on-demand at `>= 30 Hz`.
   - **`AMC Stats` DSID trap (preliminary, pending audit):** `Group 0` = CPU, `Group 11` = `ANE0` (exact `128 B/count`), `Group 16` = `DISP0` (100% bypass), and **`Group 13` = `AGX GPU`** (64 B read beats into 128 B SLC lines -> cold DRAM looks like `50.10%` naive hits; use `1 - (2*M_13)/(H_13+M_13)`).
3. **`IOHIDEventSystemClient` (`164` sensors):** Needs the macOS 27.2.1 `V001` decode fix (64/64 SMC-backed `0xff08`
   `evType=25` rails stuff raw IEEE-754 `float32` bits into the Q16.16 slot). `PMU tdie*` sensors quantize to exact
   `0.088800 C/LSB` (`V002`).
4. **`AppleCLPC` and `ApplePMPv2` governance state:** Package power split is `60% GPU / 33% CPU / 7% ANE` (`Q16`),
   and GPU P-states hard-pin memory floors (`P4 -> min_dcs=1`, `P5 -> min_dcs=2, min_afr=1, min_fab=1`,
   `P6 (1296 MHz) -> min_dcs=3 (max DRAM)`).

## Concrete next step for Horizon-II

Wire a lightweight C/ObjC reader for `AMC Stats` (per-engine SLC hit rate `1 - ENG_DCS_RD / ENG_RD` + DRAM bytes)
and `GPU Stats` (`GPU Energy (nJ)` + `GPUPH`) into the out-of-process Metal kernel adapter harness (Rung B),
replacing the missing CUPTI counters on macOS. Before trusting token-by-token Metal timings, also account for the
preliminary synchronous-dispatch DVFS limit cycle reported in the linked record (duty cycle `< 85%` locks the
governor between `777.6` and `972.0 MHz`, never reaching `1296.0 MHz`).
