# Directed Replay Certificates and Quantization-Trigger Verification

Two standalone, clean-room Python standard-library verifiers that check compositional safety properties across quantized neural stacks, rounding-triggered backdoors, and single-pass representation-space denoising. Both scripts require zero GPU hardware, zero external packages, zero network calls, and zero model weights.

This folder sits beside `studies/zerorc-abstract-interp-verifier/` (added in a separate PR) without modifying it.

## What each verifier checks

### 1. `verify_directed_replay.py`

Checks $O(L)$ zero-search replay of directed seam certificates across multi-stage pipelines using exact rational arithmetic (`fractions.Fraction`, zero Python floats). Each verification returns a two-axis verdict separating **local correctness** (the rule holds under its stated assumptions) from **source applicability** (the caller's inputs satisfy those assumptions).

- **Cross-silicon neural stack (`H_64 -> TFP6 -> Q15.16 Peel2 -> contraction cone`):** all 4 stages and seam guards pass in `13` ops (`local=True, source=True`). Unpeeled `L6` (`38,448.5 > 32,767`) fails local soundness. `INT4` (`eta = 917/5000 > 1/10`) splits the two axes (`local=True, source=False`). Scaling tests at `L in {4, 16, 64, 256}` take `3L + 1 = {13, 49, 193, 769}` ops.

- **Quotient and localized transport:** verifies truncated adelic slope (`<= 8`, `7` ops), nested Steklov intervals (`N=200` inside `N=100`) via contravariant function adaptation, and localized batch inversion (`eps = 1/10000`, `anchor_drift = 0`).

- **Negative controls (`10/10` rejected):** catches five formalization-gap classes (unstated finiteness, missing carrier closure, unpinned homotopy, variance flip, missing morphism preservation) plus five replay forgeries (two-axis drift, tightened interval, dead branch, zero weight, broken chain).

- **Documented limits:** naive per-stage box transport across a residual skip `y = x - (1/2)x` blows up by `6,561x` (`3^8`) over `k = 8` layers unless affine differences stay fused across skip seams; missing minimal retractions fail closed.

### 2. `verify_quant_trigger_and_denoising.py`

Tests two mechanisms using deterministic synthetic fallback blocks (`HF_HUB_CACHE=/nonexistent`, default in `./check.sh`) or locally cached `Dory-2.0-4B` `L5.k_proj` blocks when present:

- **Dormant quantization triggers (`DeferBad` Sec. 6) and curvature cones:** compares `INT4`, fixed `H_64 + S63`, fixed `H_64 + TFP6`, and secret `H_64 * D_s` across axis-aligned (`T1`), public-basis (`T2`), and isotropic (`T3`, `H = 30 I_64`) saddles.

  Exact rational cones (`eta * sum_{j=0}^{t-1} L^j`) catch linear-only and frozen-BN drift traps, refute `INT4`, and certify `TFP6`. The verifier rejects `8/8` invalid certificates, including an undefined input and a duplicate destination.

- **Representation-space denoising (`RepDS`) vs pixel `DDS`:** linear full-rank Bayes matches exactly (`0.195653`, diff `0.0`). Three separation regimes emerge: rank-8 nuisance projection (`4.85x` lower MSE), `AdaLN(sigma)` Jensen gap (`-0.57%` to `-10.54%`), and quantized-weight noise (`TFP6 < S63 < INT4`).

- **Spatial-mask radius limits:** exact rational bounds cap `l2` radius `1.5` immunity under `l_inf` masks at `5,625` scalars (`eps = 0.02`, `3.74%` of `224^2`) and `22,500` scalars (`eps = 0.01`, `14.95%` of `224^2`), passing `32x32` patches while refuting global masks.

## Real local weight run vs synthetic CI mode

In `./check.sh` (`HF_HUB_CACHE=/nonexistent`), `verify_quant_trigger_and_denoising.py` runs on deterministic synthetic Gaussian `d=64` blocks (`T1 INT4` `30/32`, `PAYLOAD_SHA256=82f63757bbde9dbcad02e1de11ca049467a5483ae1d53d6ecdcdd9ad1a1eca29`).

With locally cached `Dory-2.0-4B` `L5.k_proj` blocks, `T1 INT4` hits `32/32`, `T2` `H_64` hits `32/32` (`H_64 * D_s` `0/32`), and `T3` hits `31/32` (`INT4`), `30/32` (`H_64 * D_s + S63`), and `0/32` (`H_64 + TFP6`) (`PAYLOAD_SHA256=f8306e2eb9e59b8f1ccc32414f0e7a3c6dee99187e068962f32f1be5e95fc90b`).

## Reproduce

```sh
cd studies/directed-replay-and-quant-cert
./check.sh
```

`./check.sh` runs both scripts under `python3 -I -B`, `python3 -I -O -B`, and `python3 -I -B -W error`, checks byte-identical stdout, prints both `PAYLOAD_SHA256` digests, and verifies `SHA256SUMS`. Expected `verify_directed_replay.py` digest: `ad6410772fc79d665a5f8b66f6a9ed3896d0670d5e75baab3e8eb638ad6c34e2`.

## Attribution and clean-room scope

All code in this directory is original clean-room Python standard library code.

- **MIT / Apache-2.0 conceptual and workflow references:** `anomalyco/blood` (MIT, zero-search `Mode.Check` witness verification), `higher-category-formalization/lean-formalizations` (MIT OR Apache-2.0, localized batch inversion and minimal-model ideas), and `higher-category-formalization/synthetic-and-analytic-higher-categories` (MIT, two-axis local vs source-applicability review card).

- **Conceptual citations only (zero code copied):** Park et al. (`bioRxiv` `10.64898/2026.05.12.724527v2`, finite-horizon cone and `H2` floor; non-commercial `gmn` code not used), Shin and Park (`arXiv:2411.14449v2`, quantization triggers), Shin (IEEE ICIP 2024, `DOI 10.1109/ICIP51287.2024.10647450`, spatial masks), and `RepDS` (ICLR 2027 submission).

- Directed-adaptation and counterexample classes cite only public definitions and metadata from unlicensed higher-category formalization repos; zero code from those repos is included.
