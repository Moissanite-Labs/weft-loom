# Möbius transport, residency, and Poincaré-ball stability

This directory holds an independent clean-room convergence study of sequence-layer operators. Exact rational verifiers prove the transport, memory, and geometry claims, and a matched C++17 CPU ablation measures the retrieval effects. No code was copied from any audited project; every number replays from the scripts here.

## Transport and the directional mass gate

A 3x3 homogeneous lift with eigenvalues 1, z, z^2 puts the Möbius mass of a boost directly in the homogeneous coordinate and maps v/(1+u) onto the loxo-rel dilation chart used in #81.

Re-estimating the key radius as n^2 = ||k||^2 + 10^-12 breaks commutativity of repeated boosts even at collinear grid distances 1 and 2, and a d=0 diagonal bypass restores exact diagonal logits.

The matched CPU ablation gives the mass gate +7.0 pp at length 256 and +3.575 pp at length 512 on marked retrieval, winning 8/8 holdout seeds at each length, while ordered permutation tasks stay at chance without a non-Abelian state lane.

## Shared-memory peak and the L2 hot window

The schedule model prices five phases exactly and proves a two-sided loop-count window, 1 + floor(2W/s) <= K <= floor((C_L2 - W - 2A_8)/J), for strict gain above 2x. Boundary witnesses cross at F = 464 to 465 (safe shared memory) and N = 351 to 352 (the 2x hot-intensity line).

## Poincaré-ball gain and FP32 stability

A rational Bernstein certificate on the unit cube proves the sharp one-step frozen-field Euclidean gain 1.742068386... for the damped 3D ball update: 135/135 trace and 764/765 determinant coefficients positive, with the single exact corner zero at (16,8,0). Two steps reach 1.948x, and state feedback exceeds 1.81x in one step at 70775152/35613373, the regime probed by the operator audit in #91.

Rescaled field preprocessing keeps scalar FP32 stable over 100,000 steps up to 1e38 drives, with 6.86e-8 max error where the naive scaling overflows at 1e20. The repelling-antipode pole at -3.25 e_1 still ends with error 2, even in binary64.

## Reproduce

```sh
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1
python3 -I -B run_r4.py --check
sha256sum -c SHA256SUMS.txt
```

`run_r4.py --check` replays the exact verifier, all 105 mutations, and the CPU ablation in three isolated modes and compares stdout bytes. `--write` regenerates the receipts and the eight-file manifest. REPORT.md carries the full derivations, tables, and kill gates; R4_RECEIPT.json and CPU_RECEIPT.json pin every count.
