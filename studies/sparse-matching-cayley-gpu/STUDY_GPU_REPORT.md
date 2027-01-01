# Sparse matching transport | executive receipt

Exact suite passed 183,728 checks and 56/56 targeted mutations. Survivors, wrong tags and exception-only kills were all zero. Three modes agreed and nine bad-option trials passed.
The exact angle derivative uses the output. Full closure assumes independent edge controls. Equal-weight four-cycle sums can commute.
No dense-linear crossover through d = 1,024. Matching beat cycle and eager from d = 64 in both modes. At d = 1,024 forward medians were 2,633 / 2,685 / 1,439 µs for matching / cycle / linear.
Worst 256-layer relative squared-norm error over widths 16–1024, fp32 / bf16, was 2.41e-06 / 0.282 for matching and 88.2 / 87.6 for Euler.

**Novelty.** `N0` covers established rotation, Lie algebra and character identities. `N1_prov` covers the combined certificates, implementation and controlled comparisons provisionally. We claim zero `N2_prov` results. Nothing in this study has been refereed.

## Final-position accuracy in percent, three-seed means

Connected and disconnected mean g = 1 and g = 4. Training used length 8, seeds 42–44, 3,000 updates and 5,808 / 13,504 parameters for S5 / A6. All-prefix scores and seed-level records accompany the study.

| Task and arm | 8 | 16 | 32 | 64 | 128 | 256 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| S5 Connected | 88.973 | 52.450 | 18.473 | 9.204 | 4.484 | 1.733 |
| S5 Disconnected | 68.555 | 20.264 | 2.791 | 1.400 | 1.131 | 0.993 |
| S5 Raw Euler | 14.575 | 0.757 | 0.757 | 0.863 | 0.749 | 0.749 |
| S5 Normalized Euler | 12.948 | 1.945 | 0.871 | 0.928 | 0.911 | 0.830 |
| S5 Diagonal | 13.135 | 2.401 | 1.204 | 0.928 | 0.814 | 0.789 |
| S5 Attention | 19.686 | 1.921 | 0.798 | 0.854 | 0.863 | 0.822 |
| A6 Connected | 89.624 | 37.183 | 3.280 | 0.521 | 0.212 | 0.252 |
| A6 Disconnected | 81.958 | 25.854 | 1.994 | 0.415 | 0.269 | 0.244 |
| A6 Raw Euler | 13.843 | 1.229 | 0.293 | 0.382 | 0.334 | 0.293 |
| A6 Normalized Euler | 30.900 | 1.628 | 0.260 | 0.334 | 0.309 | 0.244 |
| A6 Diagonal | 22.990 | 4.663 | 0.244 | 0.260 | 0.212 | 0.317 |
| A6 Attention | 31.510 | 1.473 | 0.399 | 0.309 | 0.260 | 0.342 |

## Byte prediction, two-seed means

Seeds 42–43, 120 training seconds each, 3,146,752 parameters. Perplexity and BPB use validation bytes. Power is sampled laptop board draw only.

| Arm | BPB 256 | PPL 256 | BPB 512 | BPB 1024 | Tokens/s | J/token |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Attention | 1.8213 | 3.534 | 3.3024 | 5.2304 | 434290 | 0.0001836 |
| Euler | 1.8097 | 3.506 | 3.1764 | 4.9209 | 363326 | 0.0002196 |
| Connected | 1.8088 | 3.503 | 3.2020 | 5.0277 | 422734 | 0.0001887 |
| Disconnected | 1.7999 | 3.482 | 3.1457 | 4.9186 | 386183 | 0.0002064 |

**K1 FAIL** Numerics passed. Dense linear won both timing modes at every width.

**K2 FAIL** Connected won the long S5 means but lost on A6 at both 128 and 256. No robust 32-fold extrapolation.

**K3 FAIL** Disconnected matching had lower validation BPB at all three contexts. Fixed rotations can be absorbed by the neighboring projections.

SHA256SUMS.txt verified for all listed deliverables. No bytecode caches. The run harness logged 2 MiB of device memory in use after the final job.
