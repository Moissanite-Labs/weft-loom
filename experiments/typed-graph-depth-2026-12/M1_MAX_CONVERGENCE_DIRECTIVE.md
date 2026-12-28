# Five M1 Max comparisons for orda-aska

On the 8 GiB RTX 3080 Laptop GPU, a typed graph lifted three- and four-hop accuracy from 9/32 to 32/32. End-to-end speed fell from 6.86 to 6.17 tok/s. The graph also supplied the label, so please report the model's preferred label separately on Metal.

Uncontrolled laptop. Board only, excluding CPU and RAM. Energy readings are not guaranteed to be consistent due to uncontrollable variables (thermal state, ambient temperature, fan curve, and dynamic power limits).

1. **Graph residency.** Start with the 1,964 facts in `results/workload.json`. Our host indexes added 0.81 MiB RSS. Scale to 10 million edges. Return p50 and p95 closure and edit times by graph size, with resident bytes, CPU versus Metal and synchronous versus queued dispatch.

2. **Serial addition.** All 202 half-precision tables triggered F1 and N1 on their recorded integer grids. On Apple7, replay both operand positions over every table at offsets −6, −1, 0, 2 and 6 from 2²⁴. CUDA matched all 258,560 integer predictions. Return the mismatch count, first discrepancy and compiler flags.

3. **Sparse widths.** Rebuild J−I at dimensions 3, 4, 8, 12 and 16. Sweep every smaller positive rank. Record maximum width ratios on unit directions and signed pairs for re-encoding, per-row and shared subsets. Include the rank-one exception and report endpoint changes separately.

4. **Depth.** Four passes solved 17/512 swaps. Five solved 512/512 without the graph. Replay the two SU(3) operators in `probes.py` and the 512 swap histories from seed 74011. Return the largest absolute entry at each power through five, then four- and five-pass accuracy with the graph disabled. Report precision and the parameter digest.

5. **Sparse decode.** Port the [sparse attention fixtures](https://github.com/Moissanite-Labs/kernels/pull/56) to Metal. Run `onesided_skewed_128k`, `anisotropic_outlier_128k` and `isotropic_passkey_128K` against dense attention. Return per-query error, latency and pruning fraction with GPU clocks, plus a repeat with 128 bytes of row padding.

Please attach the fixture hashes and raw timing windows so the CUDA rerun can use the same inputs. The sparse decode comparison is a separate experiment.
