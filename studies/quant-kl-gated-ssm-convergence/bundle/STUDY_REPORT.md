# Study report

E4 R4, E4 R16 and E2 R16 lowered both spike errors. E4 R4, E4 R16 and E2 R16 increased both errors on the matched inverse.

The reverse KL penalty and the squared log penalty beat the free step in every cell. Neither penalty restored zero divergence within tolerance. The chunk parity results were PASS for single precision and FAIL for brain floating point. No arm kept drift below 0.1 at every checkpoint.

## Exact checks

E4 uses 32 entries per scale and E2 uses 16. Full sup fixes each peak at the format maximum with unit scale. Spike sup fixes a shared peak 49 with background at most 3/8192 or 27/4 respectively. Signed errors use the self product of (49, 1, 0, ...).

| Grid | Levels incl zero | Radius | Full sup | Spike sup | Raw error | H4 error | H16 error |
| --- | --- | --- | --- | --- | --- | --- | --- |
| E4 | 127 | 16 | 436736 | 6509560025/67108864 | -97 | -98 | -98 |
| E2 | 8 | 1 | 166 | 16745/16 | 514 | 514 | 514 |

| Result | Exact witness |
| --- | --- |
| Crest gain and inverse gain | 2 and 4 at widths 4 and 16 |
| Ratio variance at likelihood range factor 2 | 1/8 |
| First bad row count at stride 8192 | 262145 |
| First unsafe flat element count | 2147483649 |
| Mixed determinant | 3/64 |
| Triangular Gram determinant | 1 |
| Final state with a zero decay | (71/128, 467/64) |
| Rotation discrepancy with distinct gates | 209/1000 |
| Equal scores and opposite unit values | deletion error 1 |

## Spike and matched inverse tests

Each cell averages 3 seeds except Max abs, the maximum across seeds, rows and actions. Mean abs weights all log errors uniformly. Forward and reverse are distributional KL in natural units. Var is rollout variance of the ratio. The Free, KL step and Proxy step columns give reverse KL after an unpenalized, reverse penalized or squared log penalized update. H is fixed and R is signed. The number gives the rotation width. The paper includes the normal and heavy tail controls.

| Grid | Input | Map | Mean abs | Max abs | Forward | Reverse | Var | Free | KL step | Proxy step |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| E4 | spike | plain | 0.03120934 | 0.256166 | 0.0008162786 | 0.0008195387 | 0.001647486 | 0.0008507095 | 0.0008253845 | 0.0008260587 |
| E4 | spike | H4 | 0.0286557 | 0.1933667 | 0.0006706156 | 0.0006704777 | 0.001341705 | 0.0007016066 | 0.0006863795 | 0.00068642 |
| E4 | spike | H16 | 0.02909661 | 0.180553 | 0.0006657721 | 0.0006656362 | 0.00133193 | 0.0007003845 | 0.0006859732 | 0.0006859957 |
| E4 | spike | R4 | 0.02837871 | 0.1990355 | 0.000652151 | 0.0006520694 | 0.001304938 | 0.0006951258 | 0.000680219 | 0.0006802334 |
| E4 | spike | R16 | 0.02921127 | 0.1738391 | 0.0006732005 | 0.0006732259 | 0.001347454 | 0.00070952 | 0.0006953776 | 0.0006953883 |
| E4 | inverse4 | plain | 0.0286557 | 0.1933667 | 0.0006706156 | 0.0006704777 | 0.001341705 | 0.0007016066 | 0.0006863795 | 0.00068642 |
| E4 | inverse4 | R4 | 0.03120934 | 0.256166 | 0.0008162786 | 0.0008195387 | 0.001647486 | 0.0008507095 | 0.0008253845 | 0.0008260587 |
| E4 | inverse16 | plain | 0.02909661 | 0.180553 | 0.0006657721 | 0.0006656362 | 0.00133193 | 0.0007003845 | 0.0006859732 | 0.0006859957 |
| E4 | inverse16 | R16 | 0.03120934 | 0.256166 | 0.0008162786 | 0.0008195387 | 0.001647486 | 0.0008507095 | 0.0008253845 | 0.0008260587 |
| E2 | spike | plain | 0.1246099 | 1.10155 | 0.0127696 | 0.01270216 | 0.02563251 | 0.01272987 | 0.01239662 | 0.01236364 |
| E2 | spike | H4 | 0.1403226 | 0.9312746 | 0.01386924 | 0.01379271 | 0.02786149 | 0.01381882 | 0.0134414 | 0.01337088 |
| E2 | spike | H16 | 0.1209212 | 0.7921783 | 0.01116927 | 0.01116456 | 0.0225806 | 0.01118054 | 0.01095521 | 0.01095122 |
| E2 | spike | R4 | 0.1396082 | 0.8735347 | 0.01379884 | 0.0137087 | 0.02765365 | 0.01373786 | 0.01338732 | 0.01332771 |
| E2 | spike | R16 | 0.1204038 | 0.7592893 | 0.01102173 | 0.01102124 | 0.02229552 | 0.01104716 | 0.01082726 | 0.01082509 |
| E2 | inverse4 | plain | 0.1403226 | 0.9312746 | 0.01386924 | 0.01379271 | 0.02786149 | 0.01381882 | 0.0134414 | 0.01337088 |
| E2 | inverse4 | R4 | 0.1246099 | 1.10155 | 0.0127696 | 0.01270216 | 0.02563251 | 0.01272987 | 0.01239662 | 0.01236364 |
| E2 | inverse16 | plain | 0.1209212 | 0.7921783 | 0.01116927 | 0.01116456 | 0.0225806 | 0.01118054 | 0.01095521 | 0.01095122 |
| E2 | inverse16 | R16 | 0.1246099 | 1.10155 | 0.0127696 | 0.01270216 | 0.02563251 | 0.01272987 | 0.01239662 | 0.01236364 |

The table gives the worst ratios of upper estimate to observation across spike seeds and maps. Log uses the maximum absolute log error. KL uses mean forward divergence. The largest combined positive excess or reconstruction or normalization defect was 7.771561e-15 against a tolerance of 1e-10.

| Grid | Residual log | Residual KL | Scale log | Scale KL |
| --- | --- | --- | --- | --- |
| E4 | 1.014101 | 1.312338 | 40.82109 | 7236.158 |
| E2 | 1.499013 | 2.766976 | 24.73249 | 2896.874 |

The scale estimate uses rounding radii and the rounded activation. The residual estimate uses signed errors of both operands and the rollout distribution. Its tightness cannot establish the accuracy of prediction from scales alone.

At a factor of 2, the grids meeting both error criteria were E4 for residuals and none for scales. At a factor of 10, the grids meeting both error criteria were E4 and E2 for residuals and none for scales.

## State and inverse checks

Entries are the largest relative Frobenius errors across 3 seeds. Single and Brain compare chunk to step within precision. Brain vs single compares step results. Scalar and Channel compare rotated runs to the rotated original state.

All drift comparisons use the same single precision step reference. E4 and nearest E2 use single precision updates. Upward E2 uses double precision (float64) updates to keep the trajectory finite and observable after a CPU pilot overflowed single precision. This precision difference limits attribution.

| Width | Length | Single | Brain | Brain vs single | Scalar | Channel | E4 | E2 | E2 nearest |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 64 | 1024 | 3.383734e-07 | 0.04404998 | 0.03433108 | 3.922995e-07 | 0.3464308 | 0.1982197 | 1.565565e+11 | 1.558995 |
| 64 | 2048 | 3.305504e-07 | 0.04565901 | 0.03585178 | 3.7565e-07 | 0.3411335 | 0.2008246 | 1.010081e+24 | 1.560826 |
| 64 | 4096 | 3.31409e-07 | 0.04490064 | 0.03493098 | 3.771659e-07 | 0.339195 | 0.2059516 | 2.886622e+41 | 1.660514 |
| 64 | 8192 | 3.358359e-07 | 0.04265331 | 0.03356791 | 3.77539e-07 | 0.3357129 | 0.2046526 | 3.076414e+41 | 1.788596 |
| 128 | 1024 | 3.701771e-07 | 0.0576619 | 0.04345763 | 4.2733e-07 | 0.2817893 | 0.2746809 | 4.180417e+11 | 3.292089 |
| 128 | 2048 | 3.683088e-07 | 0.05848205 | 0.04476286 | 4.310577e-07 | 0.2821808 | 0.2799265 | 1.506287e+25 | 5.993541 |
| 128 | 4096 | 3.792863e-07 | 0.06086777 | 0.04707608 | 4.411724e-07 | 0.2837721 | 0.2943262 | 3.00748e+41 | 12.37329 |
| 128 | 8192 | 3.7069e-07 | 0.05942586 | 0.04504275 | 4.286596e-07 | 0.2825748 | 0.2790036 | 3.822977e+41 | 213.3262 |

Worst attention logit error was 1.192093e-07. Scalar state error peaked at 4.411724e-07. Channel error was at least 0.2689358. In a 4-coordinate probe the mixed rotation error was 0.209, falling to 2.220446e-16 for a repeated pair and 0 with transported permutation gates. The mixed determinant and spectral radius were 0.046875 and 0.8921823. The shifted inverse products T and J had relative errors 9.197006e-07 and 1.117953e-06 against 1e-6 (PASS and FAIL). Removing the final token changed the output by 1 at equal scores and 1.9999997749296758e+00 for a score gap of 16.

## Decisions

| Test | Decision | Test | Decision |
| --- | --- | --- | --- |
| E4 R4 benefit | PASS | E4 R4 reversal | PASS |
| E4 R16 benefit | PASS | E4 R16 reversal | PASS |
| E4 residual within 2 | PASS | E4 scale within 2 | FAIL |
| E4 residual within 10 | PASS | E4 scale within 10 | FAIL |
| E2 R4 benefit | FAIL | E2 R4 reversal | FAIL |
| E2 R16 benefit | PASS | E2 R16 reversal | PASS |
| E2 residual within 2 | FAIL | E2 scale within 2 | FAIL |
| E2 residual within 10 | PASS | E2 scale within 10 | FAIL |
| Pointwise bounds | PASS | penalized beats free | PASS |
| penalized restores zero | FAIL | proxy beats free | PASS |
| proxy restores zero | FAIL | fp32 | PASS |
| attention | PASS | scalar | PASS |
| bf16 | FAIL | channel obstruction | PASS |
| E4 drift | FAIL | E2 drift | FAIL |
| E2 nearest drift | FAIL | Product T | PASS |
| Product J | FAIL |  |  |

## Reproduction

Run the standalone CPU verification from the study directory with `CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 python3 -I -B run_r4.py --check --jobs 2`. This checks the archived measurements without executing device code.

The archived GPU script is unmodified to preserve its exact SHA-256 custody hash in `gpu_results.json`. A new device run requires a separate directory with the archived script and `DESIGN.md` and no existing results file. Launch the supervisor under a host resource guard that reserves an idle SM_86 device and 10 GiB of available host memory, enforces a 300 second timeout and sets `ALETHEIA_RESOURCE_GUARD_ACTIVE=1` for the supervisor and worker. The supervisor requires idle use below 50 MiB and peak use below 4 GiB. Keep new measurements separate from this archive.

Seeds 1729, 2718 and 3141 use 128 rows, width 256 and 256 actions. Compare the 5 maps on normalized normal, heavy tail, spike and matched inverse inputs. Recur for 8192 steps with 32 value channels and 64 step chunks at widths 64 and 128.

The SM_86 GPU with 8 GiB ran for 80.64682 seconds including worker startup and teardown. The synchronized experiment took 78.63322 seconds. Peak allocated and reserved bytes were 60804096 and 73400320. Across 3992 device memory samples the observed peak was 309329920 bytes. Live allocations ended at 0 bytes. Device usage went from 1114112 to 1114112 bytes across context creation and release. Sampling can miss short peaks.

The evidence covers synthetic operators only. No deployment failure or training outcome is inferred.
