# Contractive-WY Triton Gated-DeltaNet, bf16 Contractivity Cliff, and 78.1-bit Quaternion-RNS Unification

Related to #104. Extends the option-C post-transformer byte-LM line from eager Contractive-WY scans to a fused
Triton kernel and connects its empirical precision failure to an exact quaternion-RNS stiffness analysis.

## Question

Can a fused, zero-division Contractive-WY Triton Gated-DeltaNet close the wallclock throughput gap to fused-SDPA
attention on byte-level language modeling while preserving out-of-hull continual injection, and which numerical
precisions keep stiff contractive recurrences exact at horizons up to `T = 4,096`?

## Status

`exploratory`

## Preregistration

Not preregistered. The runs were exploratory benchmarks; numbers below come from the committed JSON outputs.

## Layout and contents

- `real_lm/` — Eager byte-LM benchmark (`scal_real_lm_scaling.py`) on Python 3.14 standard-library bytes
  (Domain A) and a symbolic-factual UTF-8 knowledge graph (Domain B): `SCAL-Landmark-r16`, `SCAL-Delta-O1`,
  `Raw-Graft-2LayerMLP-HullGated` continual injection, and the Co-Adaptive conjunctive `min` meta-rubric. Includes
  `real_lm_scaling_results.json`, `domain_hull_audit.json`, `gpu_parity_manifest.json`, and the run report.
- `triton_deltanet/` — Four-kernel fused zero-copy strided Triton WY implementation (`triton_wy_deltanet.py`),
  real-LM race (`scal_triton_real_lm_race.py`), `triton_real_lm_results.json`, hull/parity manifests, and report.
- `unified_rns/` — Track C1 x C2 CPU unification (`unified_rns_deltanet_bench.py`), pure-stdlib exact oracle
  (`verify_unified_rns_deltanet_stdlib.py`), `unified_rns_deltanet_results.json`, and report.

## How to rerun

CPU-only packaging check (pure stdlib, no GPU, no network, `WEIGHTS=0`):

```bash
cd experiments/contractive_wy_deltanet_rns/unified_rns
python3 -I -B verify_unified_rns_deltanet_stdlib.py
python3 -I -O -B verify_unified_rns_deltanet_stdlib.py
python3 -I -B -W error verify_unified_rns_deltanet_stdlib.py
```

Expected: `PASS=4/4 FAIL=0 TRAPS=4/4`, exit code `0`, empty stderr, and byte-identical stdout (SHA-256
`1ad9a4259c2f47db0b66a8b517e28da82e8dbfd4d8336a5f6dc9bb46b95c0a79`) across all three modes.

GPU scripts (not executed during packaging; documented for reproduction on the original machine — a single
RTX 3080 Laptop GPU, Python with PyTorch 2.15, Triton 3.9, CUDA 13.2, NumPy):

- `cd real_lm && python3 scal_real_lm_scaling.py` (`25.0s` wallclock-matched arms, seeds fixed in script).
- `cd triton_deltanet && python3 triton_wy_deltanet.py --audit-grad` (kernel/gradient audit, GPU required).
- `cd triton_deltanet && python3 scal_triton_real_lm_race.py` (fused kernel byte-LM race and graft injection).
- `cd unified_rns && CUDA_VISIBLE_DEVICES="" python3 unified_rns_deltanet_bench.py` (CPU-only PyTorch bench).

## Results

1. Eager byte-LM (`real_lm/real_lm_scaling_results.json`): at equal tokens (`509` steps), `SCAL-Delta-O1` and
   `SCAL-Landmark-r16` reach `2.2894` / `2.2505` 4x-tail BPB vs `ALiBi-TokenMatch` `2.7770` (`-0.488` to `-0.527`
   BPB) with `20.4x` / `17.6x` smaller KV at `T=512`. Under equal `25.0s` wallclock, fused-SDPA `ALiBi` runs
   `4.20x` more steps and wins (`1.8084` vs `2.2505` 4x BPB). Out-of-hull hull certification shows `16/16` Domain-B
   vectors strictly outside `conv(Domain-A)` (`min_euclid_margin = 0.5676`); `Raw-Graft-2LayerMLP-HullGated` gains
   `+10.0115` BPB on Domain B with `+0.1472` BPB Domain-A forgetting. Co-Adaptive `min` lifts `R_HBoK_norm` from
   `-0.0417` to `+0.9645` and recovers the oracle Top-1.

*GPU timing/throughput measurements below: UNCONTROLLED_LAPTOP_NOT_CLAIMED (single-workstation RTX 3080 Laptop).*

2. Fused Triton kernel (`triton_deltanet/triton_real_lm_results.json`): end-to-end 4x evaluation throughput reaches
   `1,090,911 tok/s` (`7.41x` over the eager `SCAL-Delta-O1` reference) and `1,154` training steps in `25s` (`2.27x`
   eager), cutting 4x-tail BPB from `2.2894` to `1.9625` and narrowing the gap to fused-SDPA `ALiBi` (`1.8033`) from
   `0.481` to `0.159` BPB. Precision cliff: `bf16` key L2-normalization (`||k||^2` up to `~1.016 > 1`) plus `TF32` WY
   inverse causes 4x-horizon blowup to `8.1486 BPB`; strict FP32 normalization plus IEEE FP32 WY restores `1.9655`
   (`-6.183 BPB`). Integrated `Raw-Graft-2LayerMLP-HullGated` injection yields `+10.6833` BPB Domain-B gain with
   `-0.0001` BPB Domain-A 4x-tail change (`1.9624` vs `1.9625`). `--audit-grad` passed 6/6 checks in the GPU run.

3. Precision ladder and RNS unification (`unified_rns/unified_rns_deltanet_results.json`): exact `Q[i,j,k]`
   sequential and zero-division chunkwise WY updates are proved equal in pure `Fraction` arithmetic. Across
   `T = 256..4096`, `BF16` fails at stiffness `k=1e4` (`100%` error), `FP32` drifts `36% / 47% / 51%` at `k=1e8`
   and `100%` at `k=1e12`, and both `FP64` (`100%`) and `62.2`-bit `L8` RNS (`179%` state wrap) fail at `k=1e14`.
   Only `78.1`-bit `L10` quaternion-RNS inside `M_2(F_p)` holds exact `0.0` error over `4,096` steps. A 16-layer
   zero-oracle `Hybrid_RNS_DeltaNet` routes `8 BF16 + 4 FP32 + 3 L8 + 1 L10` layers.

*GPU-anchored relative layer-cost ratios below: UNCONTROLLED_LAPTOP_NOT_CLAIMED (single-workstation RTX 3080 Laptop).*

   The Hybrid policy reaches `1.87x` BF16 relative cost (`1.872x`), `9.58x` lower than static `FP64` (`17.94x`) and
   `2.70x` lower than Always-On `L10` (`5.06x`), with max layer error `0.0` and Co-Adaptive `R_HBoK` `1.0000` vs
   `0.6854` for the frozen speed-only rubric. Trap `T03` gives the exact algebraic counterpart to the GPU contractivity
   cliff: non-contractive gates (`alpha = 1.02 = 51/50`, `beta = 2.05`) blow up exponentially (`(51/50)^512 ~ 2.53e4`,
   `|1 - 41/20|^512 ~ 7.06e10`) even in exact rational arithmetic — RNS precision cannot substitute for contractivity.

## Limits

- All GPU wallclock and throughput numbers are single-workstation RTX 3080 Laptop measurements (`UNCONTROLLED_LAPTOP_NOT_CLAIMED`)
  with short training context `T_train = 128` and `25.0s` budgets; fused-SDPA `ALiBi` still leads the 4x-tail BPB by
  `0.159` at that horizon. Long-context crossover at `T >= 1024` was not measured here.
- `NoPE` fails the parity gate on intrinsic byte-syntax BPB and is reported un-inflated. Continual injection uses a
  causal val-prefix gate fitted on Domain A/B with zero Domain-A replay; multi-domain scaling beyond two domains is untested.
- The `Hybrid_RNS_DeltaNet` cost model is anchored to per-layer relative latency ratios from a separate GPU benchmark,
  not an end-to-end wallclock measurement of a mixed-precision RNS GPU kernel. The quaternion-RNS bench uses fixed
  synthetic stiffness spectra; `L8` modulus wrap at `k=1e14` makes RNS depth selection itself workload-dependent.

## Disclosure and hygiene

Scripts, benchmarks, and reports were produced with AI coding assistance prior to packaging; packaging here only
sanitized text (removing internal tracking labels and workstation identifiers), bundled artifacts, and re-ran the
pure-stdlib CPU verifier. `WEIGHTS=0`: no model weights or checkpoints are included, and no GPU was used during
packaging verification. All added Python files contain zero bare `assert` statements.
