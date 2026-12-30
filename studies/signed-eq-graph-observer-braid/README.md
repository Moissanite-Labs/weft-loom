# Signed equilibrium, typed graph layer and spectral observer

This study reports three sealed experiments on one RTX 3080 Laptop GPU, run offline under a preregistered protocol with held-out seeds. The folder holds the code, the exact result tables, the power telemetry and the receipts, so researchers can replay every checkable claim from a fresh clone with the Python standard library alone.

The overall verdict is **no promotion**. The signed solver hypothesis was falsified. The graph layer and the spectral observer passed their core gates but missed secondary ones, and two failed early attempts block an all-attempts compliance claim.

| Experiment | Law-4 verdict | Decisive result |
|---|---|---|
| Signed equilibrium solver | FALSIFIED | +9.30% train time and −12.36% train tokens/J vs Base; zero seeds cleared both 15% thresholds |
| Serialization-invariant typed graph layer | PARTIAL | 100% on every stressed query, but one seed missed the 15.0% text-latency gate at 15.378% |
| Cross-layer spectral observer on frozen quantized LFM3-1.7B | PARTIAL | Pooled KL and NLL improved, but 14/24 joint windows against an 18/24 gate |

## Reproduce the checks

Run from this directory. No GPU, network, package or cache is needed.

```sh
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B run_r4.py
```

`run_r4.py` repeats `verify_standalone.py` under `-I -B`, `-I -O -B` and `-I -B -W error`, requiring exit code zero, empty stderr and byte-identical stdout in all three modes. The verifier checks the preregistration seal and the pinned script hashes.

It replays the exact modal contraction law and its crossover rule against the recorded E1 diagnostics, and the KL/NLL split identity on all 48 decomposed E3 windows.

It recomputes every preregistered gate: the decisions must equal [STAGE1_VERDICT.json](STAGE1_VERDICT.json) and all four CSV tables must regenerate byte for byte. It also checks the NVML meter arithmetic and energy totals, the E2 answer counts, the windows.json split disjointness and the historical [R4.json](R4.json) receipt, then applies 65 mutations (47 semantic, 18 source) and fails if any survives.

This is a CPU replay of recorded evidence. It does not retrain models or repeat GPU energy measurements.

## 1. Signed equilibrium solver: FALSIFIED

Four implicit blocks learned a skew operator K = aI + bJ beside causal attention. The preregistered bet was that the signed adjoint (gamma = −2) would cut train and decode cost by 15% per seed. It did the opposite: +9.30% train time and −12.36% train tokens/J against Base (2,098 vs 2,394 tokens/J), with zero seeds clearing both efficiency thresholds.

Quality held (largest test NLL increase 0.0000077 against a 0.01 limit) and Signed beat the wrong-sign control on ticks and wall time for every seed, so the failure is efficiency, not stability.

The exact modal contraction for midpoint step c = 0.325 and q = c²(a² + b²) is

```
rho_gamma^2 = (1 − 2c(a − gamma·b) + (1 + gamma²)q) / (1 + 2c(a − gamma·b) + (1 + gamma²)q)
rho_−2 < rho_0   iff   b/a > 2q/(1 + q)
```

At the design point a = 1, b = 0.19 the crossover sits at b/a = 0.19729, while the learned mean was b/a = 0.19136, below the crossover, so the signed drift contracts more slowly than Base. The wrong-sign arm (gamma = +2) degraded 2.9× to 62,987 training ticks, which confirms the sign matters while −2 does not accelerate this model at this step size.

The inertial-wave arm (BAOAB integration, causal delays d = 1, 2, 4, 8) tells a different story: test NLL fell to 2.3476 / 2.3308 / 2.3107 from 2.4972 / 2.4994 / 2.4922 at T = 64 / 128 / 256, a reduction of 0.150 to 0.182 nats. That arm changes the equilibrium operator itself, so the gain needs an operator-matched control before any claim about inertia.

## 2. Serialization-invariant typed graph layer: PARTIAL

A typed graph layer lifted edge triples into sparse indices, ran a verified executor and wrote the answer into the residual. It answered 3,456/3,456 stressed queries correctly (100% on permuted, relabeled and interleaved serializations, and 100% on canonical too, 4,608/4,608 in total).

That includes 1,152/1,152 degree-preserving path-targeted rewiring pairs where both answers must be right. Controls stayed low: Neural 18.8%, SurfaceRouter 18.8% under stress (100% canonical), BagPool 18.6% with a 50% cell ceiling by construction.

The miss is latency. Pooled text overhead was 14.933%, under the 15.0% gate, but one seed reached 15.378%, and the gate is per seed. The core invariance and contrast gates passed on every seed; the controls gate failed on that one seed, hence PARTIAL.

## 3. Cross-layer spectral observer on frozen quantized LFM3-1.7B: PARTIAL

On the frozen quantized model, a spectral residual observer fitted on hidden states cut forward KL a further 2.17% beyond scale-only calibration (0.14678 → 0.14359) and NLL by 0.00854 nats (4.05812 → 4.04958). It won 8/8 Arabic windows and 2/3 lineages outright, but only 14/24 joint windows against the 18/24 gate, and the matched null retained part of the NLL gain, so a general anisotropy advantage remains unproven.

The bookkeeping identity holds on all 48 decomposed windows: with log-partition shift A, teacher shift pᵀd and label shift d_y,

```
deltaKL = A − pᵀd,   deltaNLL = A − d_y,   deltaNLL − deltaKL = pᵀd − d_y
```

A correction can therefore lower KL while raising NLL on confident correct tokens, which is what the Python lineage shows.

## Energy and operational record

All energy numbers come from direct libnvidia-ml polling every 10 ms with synchronized endpoints and trapezoidal integration: `nvml_avg_power_w`, `energy_j_per_tok`, `energy_tok_per_j` and `energy_wh_run` per interval, 99 metered intervals in [NVML_TELEMETRY.json](NVML_TELEMETRY.json) and [ENERGY.csv](ENERGY.csv).

Completed traces total 2.27625 Wh; including the two failed early graph attempts the total is 2.42401 Wh.

These are gross board draw with no idle subtraction; host, display and mains energy are excluded. Hardware power updates can lag and repeat, especially in the shortest graph intervals, and clocks, thermals and run order limit efficiency comparisons.

Two early E2 attempts stopped when a BagPool graph interval lacked an interior sample. Exception frames retained 47,755,264 allocated bytes through each cleanup check; both exited nonzero and then returned to 2 MiB. Both retries ran identical sealed code. The failures are recorded in [STAGE1_VERDICT.json](STAGE1_VERDICT.json), which blocks the all-attempts cleanup claim and, with the missed gates, blocks promotion.

## Release notes

Internal system, host path and vendor identifiers in the preregistration and scripts were generalized for public release; every numeric threshold, seed, gate and result file is byte-exact from the sealed run.

The published preregistration pins the released scripts and carries its own seal in `PREREGISTRATION.sha256`; the original seal, quoted in [REPORT.md](REPORT.md) and recorded in the receipts, belongs to the withheld identified original. Raw power traces, session logs and the failed-attempt logs are excluded; the integrated telemetry is complete.

The GPU runner scripts (`exp1_signed_eq.py`, `exp2_invariant_graph.py`, `exp3_lfm3_deconv.py`, `runtime.py`, `nvml_meter.py`, `guard.sh`, `register.py`) are the sealed experiment code. They need the original CUDA environment and local model caches.

Those caches are now read from environment variables instead of literal host paths: `TEACHER_DIR`, `QUANTIZED_DIR`, `RAW_WEIGHTS`, `SCALE_SLOTS`, `PRIOR_STUDY_DIR`, `RESOURCE_GUARD_SCRIPT`.

`verify_original_audit.py` is the original environment-bound audit, kept for reference; `verify_standalone.py` is the fresh-clone replay.

## Files

| File | What it holds |
|---|---|
| [REPORT.md](REPORT.md) | Full technical report with derivations |
| [PREREGISTRATION.json](PREREGISTRATION.json) | Sealed plan: seeds, gates, pins (de-identified re-issue) |
| [STAGE1_VERDICT.json](STAGE1_VERDICT.json) | Run receipts, gate decisions, excluded attempts |
| [R4.json](R4.json) | Historical three-mode audit receipt (86 mutations) |
| E1/E2/E3 .json and .csv | Exact per-seed and per-window results |
| [ENERGY.csv](ENERGY.csv), [NVML_TELEMETRY.json](NVML_TELEMETRY.json) | Per-interval power and energy |
| [windows.json](windows.json) | 2,768 disjoint byte windows |
| `verify_standalone.py`, `run_r4.py` | Fresh-clone verifier and three-mode driver |
| `SHA256SUMS` | Artifact manifest |
