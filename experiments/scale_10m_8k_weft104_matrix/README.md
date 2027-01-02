# 10.8M-parameter 8K-context sweep and #104 architecture matrix

## Question

Can a chunked delta-rule hybrid beat fused-SDPA baselines at matched wallclock, and which #104 residual or dual-stream variants preserve quality at 4x context?

## Status and evidence

- Status: `exploratory`; **not preregistered**.
- Related to #104; builds on open #113 and #114.
- Evidence: `move1_parta4_12m_8k_results.json`, `MOVE1_PARTA4_12M_8K_WEFT104_REPORT.md`, and `domain_hull_audit.json`.
- Disclosure: AI-assisted experiment execution and documentation. No model weights are included.

## How to rerun

The original measurements used one RTX 3080 Laptop GPU workstation, Python 3.14 stdlib bytes, PyTorch 2.15, Triton 3.9, and CUDA 13.2 with bf16 and hybrid IEEE-WY/FP32 normalization. From this directory:

```bash
python3 scal_12m_8k_weft104.py
python3 triton_wy_deltanet_hybrid.py --audit-grad
```

Seeds: 2027; Part 1 model/data seeds 4000-4002 and 800-814; Part 2 model/data seeds 5000-5004 and 900-914; graft seed 960. These commands require a compatible CUDA GPU. They were **not executed during packaging**; packaging used CPU-only AST, syntax, hygiene, and index checks.

## Part 1 — 4-for-4 sweep over ALiBi-SDPA

`~10.8M` params, `6L d=384 h=12`, `T_train=2048 -> eval 4x=8192`, matched `28.0s` wallclock on Python 3.14 stdlib bytes.

**Table disclosure:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` — single-workstation RTX 3080 Laptop measurements.

| Model | Train tok/s | 8K eval tok/s | 1x / 2x / 4x (8K) BPB | 8K peak VRAM | KV at 8K |
|---|---:|---:|---:|---:|---:|
| `Triton-PureDelta-C32-Hybrid` | **112.5K** | **337.0K** | **2.456 / 2.477 / 2.279** | **315 MiB** | **175.5 KiB** |
| `ALiBi-SDPA` | 80.4K | 107.2K | 3.222 / 3.202 / 3.036 | 2,341 MiB | 72.0 MiB |
| `RoPE-SDPA` | 137.4K | 319.4K | 2.882 / 3.209 / 3.611 | 349 MiB | 72.0 MiB |

The hybrid achieves `1.40x` train throughput and `3.14x` 8K eval throughput over ALiBi, also beating RoPE eval throughput. BPB deltas at 1x/2x/4x are `-0.766 / -0.725 / -0.758` versus ALiBi; the 4x delta versus RoPE is `-1.333`. Peak VRAM is `7.43x` lower and KV is `420.1x` smaller than ALiBi; the original report records ALiBi hitting the 8 GiB allocator OOM ceiling.

## Part 2 — #104 architecture matrix

`~10.8M` params, `T_train=1024 -> 4x=4096`, matched `25.0s` wallclock.

**Table disclosure:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` — single-workstation RTX 3080 Laptop measurements.

| Variant | 4x tail BPB | 4K eval tok/s | 4K peak VRAM |
|---|---:|---:|---:|
| `Output-Only-Residual` | **2.298** | **360K** | **208 MiB** |
| `Adaptive-Residual-Access` | 2.372 | 296K | 357 MiB |
| `Dual-Stream-Semantic+Form` | 2.571 | 236K | 292 MiB |
| `ALiBi-SDPA` | 3.031 | 186K | 717 MiB |
| `Invariant-Only-Bottleneck` (order-blind control) | 3.493 | 401K | 295 MiB |

Output-only residual leads the quality ranking. The order-blind control collapses by `+1.194` BPB relative to output-only residual despite its faster eval throughput.

## Part 2B — zero-replay raw graft

**Disclosure:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` for the `3.90s` single-workstation wallclock.

The `10.9M` dual-stream core adds a `296K`-parameter zero-replay `Raw-Graft-2LayerMLP-HullGated` adapter. The original report records `--audit-hull PASS 16/16`, `min_margin=0.4237`; audit vectors are committed in `domain_hull_audit.json`.

- Domain B: `15.922 -> 3.677` BPB, a `+12.244` BPB gain.
- Domain A 128 forget: `+0.0284` BPB; gate `A=0.0041 / B=0.8517`.
- Domain A 4096 tail forget: `+0.0000` BPB, exactly zero in the recorded output.

## Part 3 — traps and honest calibration

- `AllTF32+bf16Norm` records `NaN` at 1x and 4x for the `10.8M` output-only model. This run supports IEEE-WY plus FP32 normalization as mandatory at 10M+ scale; the automatic comparison remains false because NaN ordering is unordered.
- The invariant-only order-collapse result is `+1.194` BPB; the script's separate `>2.0` trigger remains false.
- Cohort calibration is reported without retuning: Frozen `+0.4033 -> Additive +0.8594`, versus un-calibrated conjunctive `min +0.6672`. Cohort-quantile scaling is recommended before taking a conjunctive minimum.

## Limits

One workstation and one matched-wallclock run per arm provide no multi-seed uncertainty and do not control clock, allocator, or hardware variation. Wallclock matching permits different step counts, so these throughputs are not portable benchmarks. The hull-audit result is copied from the original report and was not rerun during packaging. All GPU tables carry `UNCONTROLLED_LAPTOP_NOT_CLAIMED`; no GPU execution occurred during this packaging run.
