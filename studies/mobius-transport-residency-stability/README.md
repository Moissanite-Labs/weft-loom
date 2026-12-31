# Möbius transport, residency, and Poincaré-ball stability

This directory holds an independent clean-room convergence study of sequence-layer operators. Exact rational verifiers prove the transport, memory, and geometry claims, and a matched C++17 CPU ablation measures the retrieval effects. No code was copied from any audited project; the exact certificates and discrete CPU counts are replayable from the scripts here. Bitwise floating-point receipt replay targets the original compiler and math library.

**Status:** exploratory. **Preregistration:** not preregistered as a complete study. A fresh holdout gate was fixed after seeing the first marker result and before those new runs, with no external timestamp. **Disclosure:** AI-assisted derivations, implementation, experiments and write-up, with AI-assisted review corrections.

## Transport and the directional mass gate

A 3x3 homogeneous lift with eigenvalues 1, z, z^2 puts the Möbius mass of a boost directly in the homogeneous coordinate and maps v/(1+u) onto the loxo-rel dilation chart used in #81.

Re-estimating the key radius as n^2 = ||k||^2 + 10^-12 breaks commutativity of repeated boosts even at collinear grid distances 1 and 2, and a d=0 diagonal bypass restores exact diagonal logits.

The matched CPU ablation gives the mass gate +7.0 pp at length 256 and +3.575 pp at length 512 on marked retrieval, winning 8/8 holdout seeds at each length, on the fresh holdout gate. The marker query is zero, so A, B and D are identical key-blind distance-prior arms, and the gain isolates key-dependent mass versus that comparator. The S5 task stays near chance; the binary AB-vs-BA order task is above chance at length 16 (C 79.85%, D 86.80%, E 89.20%) but C, D and E fall to chance at longer lengths (B and B0 remain at 60.75% and 59.85% at length 64). These results do not prove that a non-Abelian state lane is necessary for arbitrary models.

## Shared-memory peak and the L2 hot window

The schedule model prices five phases exactly and proves a two-sided loop-count window, 1 + floor(2W/s) <= K <= floor((C_L2 - W - 2A_8)/J), for strict gain above 2x. Boundary witnesses cross at F = 464 to 465 (safe shared memory) and N = 351 to 352 (the 2x hot-intensity line).

## Poincaré-ball gain and FP32 stability

A rational Bernstein certificate on the unit cube proves the sharp one-step frozen-field Euclidean gain 1.742068386... for the damped 3D ball update: 135/135 trace and 764/765 determinant coefficients positive, with the single exact corner zero at (16,8,0). Two steps reach 1.948x, and state feedback exceeds 1.81x in one step at 70775152/35613373, a different map from the earlier 1.810066 measured in the #91 Stage 2B operator audit.

Rescaled field preprocessing avoids overflow on the tested drives up to 1e38. The 6.86e-8 maximum error is over single-step extreme probes, where naive scaling overflows at 1e20. In the alternating 1e38 sphere run, the 100,000-step maximum error is 6.45e-5 (final 5.89e-5 without projection); scaled Cayley on the constant drive ends at 2.92e-5 without projection. The repelling-antipode pole at -3.25 e_1 still ends with error 2, even in binary64.

## Limits

CPU-only synthetic retrieval at lengths 16, 64, 256, 512, with five primary seeds and eight marker holdout seeds at the two long lengths. No GPU behavior or timings, model-level generalization, or external input hash replay are established here. The exact gain concerns a single frozen-field map; multi-step and feedback witnesses exceed it. Floating-point trajectory checks are numerical, not exact proofs. The sphere uses the float overload of tanh (tanhf); its drift depends on libm, not just IEEE binary32. The archived libm version was not recorded. An independent review on g++ 13.3.0 / glibc 2.39 found materially different unprojected norm defects (constant 1.91e-7 → 3.45e-7, reverse 4.83e-8 → 4.77e-7, repeller 0.515 → 0.868). These are toolchain-specific measurements, not universal binary32 bounds.

## Reproduce

```sh
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1
python3 -I -B run_r4.py --check
sha256sum -c SHA256SUMS.txt
sha256sum -c REVIEW_SHA256SUMS.txt
```

The original strict R4 replay requires the archived compiler string `g++ (GCC) 16.2.1 20260810` and compatible math library; the archived libm version is unknown. Other toolchains can produce substantially different sphere drift and raw hashes. `run_r4.py --check` replays the exact verifier, all 105 mutations, and the CPU ablation in three isolated modes and compares stdout bytes. `--write` regenerates the receipts and the eight-file manifest. REPORT.md carries the full derivations, tables, and kill gates; R4_RECEIPT.json and CPU_RECEIPT.json pin every count.

For a limited cross-toolchain comparison, use `python3 -I -B portable_replay.py`. It does not rewrite receipts, checks their SHA-256 manifest, runs the exact verifier and assigned mutation suite, and compares every structured CPU receipt field except compiler identity, raw stdout digest, and narrowly bounded floating-point differences in drift rows (discrete projection counts must match exactly). It is not byte-identical archival replay. The tight comparison passed on g++ (Debian 14.2.0-19) 14.2.0 / glibc 2.41. Independent testing on g++ 13.3.0 / glibc 2.39 failed the drift tolerance check (44 values outside tolerance, 20/164 drift rows differ); exact and discrete CPU fields matched. This is expected to be a hard failure, not a portable numerical guarantee. The reviewer isolated the difference to the float tanh implementation by testing a double-tanh variant in a copy; that variant is not part of the sealed source.

The review annotation to REPORT.md updates its bound hash in R4_RECEIPT.json and SHA256SUMS.txt without regenerating the original numerical receipt or claiming a fresh strict R4 pass. Original report, R4 receipt and manifest are retained in archive/ for audit.
