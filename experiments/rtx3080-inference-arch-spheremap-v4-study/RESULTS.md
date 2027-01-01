# RTX 3080 Laptop GPU measurements

**Meridian transferred S5 composition through its bridge.** The neural paths rarely produced a correct permutation. Dense attention led the timing comparison. LUT-4 reduced weight error on every primary tile against v3, but its packed GPU kernel lost to FP16 at all three shapes and batches.

## Exact answers on held-out packets

Every cell shows correct permutations followed by correct graph answers. Each count is out of 192, with 64 from each seed. Rows labeled soft or hard use the supplied transition library. All other rows show neural accuracy alone. Lengths above 16 are outside the training range.

| Path | 16 | 64 | 256 | 1024 | 2048 | 4096 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Dense | 0 / 89 | 1 / 97 | 0 / 110 | 0 / 94 | 0 / 99 | 0 / 93 |
| Loxo | 0 / 102 | 0 / 88 | 0 / 105 | 0 / 86 | 0 / 97 | 1 / 99 |
| Meridian neural | 0 / 88 | 0 / 91 | 0 / 107 | 0 / 96 | 0 / 97 | 1 / 94 |
| Age | 2 / 92 | 0 / 90 | 1 / 104 | 1 / 98 | 0 / 108 | 0 / 98 |
| Global | 0 / 117 | 0 / 92 | 0 / 92 | 0 / 89 | 0 / 91 | 0 / 98 |
| Freeze | 0 / 118 | 0 / 90 | 0 / 96 | 0 / 107 | 0 / 94 | 0 / 84 |
| Meridian soft executor | 192 / 116 | 192 / 89 | 192 / 88 | 192 / 83 | 192 / 80 | 192 / 92 |
| Meridian soft assisted | 192 / 88 | 192 / 91 | 192 / 107 | 192 / 96 | 192 / 97 | 192 / 94 |
| Meridian hard executor | 192 / 105 | 192 / 96 | 192 / 96 | 192 / 80 | 192 / 80 | 192 / 94 |
| Meridian hard assisted | 192 / 96 | 192 / 91 | 192 / 107 | 192 / 96 | 192 / 97 | 192 / 94 |

Meridian solved every S5 packet with either executor. The neural pass solved one of 1152. At lengths above 16, both assisted graph paths matched the neural count in every column. No architecture reliably solved this graph family.

## Expansion controls

All growth runs went from 1,011,072 to 3,988,224 parameters. Age and Global had matching pre-expansion objectives and first outgoing gradients. Their fresh learning-rate sums were 0.019500 and 0.00195808. Freeze kept the incoming and outgoing blocks at zero. Weight decay can still change unused phase parameters.

The next counts pool both tasks at the five longer lengths. Each seed has 640 packets. The last two columns show mean outgoing head gradient norm at birth after clipping and mean final outgoing head weight norm.

| Schedule | 42 | 43 | 44 | Birth gradient | Final norm |
| --- | ---: | ---: | ---: | ---: | ---: |
| Age | 188 | 146 | 166 | 0.506274 | 0.530535 |
| Global | 155 | 149 | 158 | 0.506274 | 0.084539 |
| Freeze | 149 | 148 | 174 | 0.000000 | 0.000000 |

All nine corrected expansions gave zero measured loss change in FP32 and BF16. The age clock increased fresh learning-rate mass by 9.96 times. It scored 500 of 1920 against 462 for Global and 471 for Freeze on the longer lengths. Paired differences against Global were +33, -3 and +8. Most of the pooled lead came from one seed. The experiment supports a larger update, with uncertain generalization.

## ClockGate decisions

Each line compares the adaptive readout with its own full-depth counterpart across all lengths, tasks and seeds. The saved fraction applies only to the 12-step loop. The measured token rates below include all 12 iterations for these paths.

| Path | Steps used | Steps saved | Saved % | Flips |
| --- | ---: | ---: | ---: | ---: |
| Meridian | 40936 | 42008 | 50.646 | 0 |
| Age | 41435 | 41509 | 50.045 | 0 |
| Global | 45761 | 37183 | 44.829 | 0 |
| Freeze | 47129 | 35815 | 43.180 | 0 |
| Meridian soft assisted | 11015 | 71929 | 86.720 | 0 |
| Meridian hard assisted | 10915 | 72029 | 86.841 | 0 |

ClockGate saved 300,473 of 497,664 iterations across the six paths with zero prediction changes in 41,472 decisions. One input may appear on multiple paths. This comparison isolates stopping from cache arithmetic. Savings in this readout give no direct estimate of end-to-end speedup.

## Training cost

Each row sums three training windows of 204,288 input records each. Power is weighted by time. MiB is the maximum PyTorch allocation across training and evaluation for that arm. The growth models spend their first 192 updates at half width. All runs share final width, with different total training compute.

| Arm | Final parameters | Seconds | MiB | W | mJ/record | Records/J | Wh |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Dense | 3945216 | 11.810 | 180.76 | 42.143 | 0.81209 | 1231.38 | 0.138251 |
| Loxo | 3946752 | 13.099 | 310.52 | 48.836 | 1.04377 | 958.06 | 0.177692 |
| Meridian | 3989057 | 17.741 | 310.88 | 45.105 | 1.30565 | 765.90 | 0.222274 |
| Age | 3988224 | 16.928 | 310.85 | 36.111 | 0.99743 | 1002.57 | 0.169803 |
| Global | 3988224 | 16.583 | 310.85 | 36.190 | 0.97927 | 1021.17 | 0.166711 |
| Freeze | 3988224 | 16.375 | 310.85 | 36.296 | 0.96981 | 1031.13 | 0.165101 |

## Inference at batch one

The first three columns pair prefill and cached decode rates in records per second. The last column pairs their millijoules per record at 4096. Each statistic is the median across three seeds. Meridian includes hard bridge execution. These are synthetic classifier timings with a five-image query, without vocabulary projection or sampling.

| Arm | 256 | 1024 | 4096 | 4096 mJ |
| --- | ---: | ---: | ---: | ---: |
| Dense | 65333.3 / 284.30 | 270454.6 / 277.34 | 469823.4 / 280.13 | 0.16962 / 277.451 |
| Loxo | 60914.4 / 253.34 | 248157.3 / 258.62 | 401638.8 / 260.80 | 0.19867 / 289.331 |
| Meridian | 48669.4 / 225.45 | 212173.1 / 227.26 | 393421.7 / 219.49 | 0.20156 / 357.289 |
| Age | 30348.1 / 139.57 | 127188.1 / 142.25 | 278130.8 / 134.77 | 0.28681 / 566.931 |
| Global | 29500.3 / 135.68 | 119795.8 / 143.34 | 278424.4 / 134.76 | 0.28636 / 581.021 |
| Freeze | 29379.0 / 135.51 | 123491.6 / 140.11 | 282625.4 / 137.26 | 0.28199 / 559.065 |

Dense led at all three lengths in this implementation. Separate projections at birth preserve arithmetic but add launches in the expanded arms. The sparse implementation materializes gathers. These timings describe the tested code and hardware.

Full-depth cached decode differed from full prefill on one of 270 component predictions, in Global at length 256 for seed 43. Maximum absolute logit difference across cache checks was 0.009780884. This discrepancy occurred with the same iteration count. It is separate from the zero flips observed when varying depth.

## Real projection weights

The study covers 39 stratified tiles and one selected extreme. Errors in the first two columns average per-tile relative Frobenius errors across the 39. The third column shows weight error on the extreme. Lower is better. Each primary tile contributes equally regardless of parent matrix size.

| Codec | Weights | Outputs | Stress | Bits per weight |
|---|---:|---:|---:|---:|
| Mixed-4 | 0.079198 | 0.079453 | 0.077076 | 4.25 |
| LUT-4 | 0.079396 | 0.079658 | 0.080074 | 4.25 |
| v3 | 0.090441 | 0.090671 | 0.090632 | 4.25 |
| NF4 | 0.093937 | 0.094268 | 0.118670 | 4.25 |
| RTN-INT4 | 0.114163 | 0.114471 | 0.180150 | 4.25 |
| W80 | 0.120122 | 0.120462 | 0.114243 | 4.25 |
| RVQ | 0.130067 | 0.130257 | 0.138603 | 4.3125 |
| VQ | 0.132858 | 0.133319 | 0.134911 | 3.6299 |
| Fold80 | 0.371262 | 0.372045 | 0.450460 | 3.3330 |

LUT-4 improved weight error on all 39 primary tiles against v3. Mixed-4 shaved about 0.25% off the LUT-4 mean but won only 19 of those 39 comparisons. The small mean benefit comes with variable-width decoding, which the fixed-width timing study does not measure.

Spherical W80 beat RVQ on 36 primary tiles. Its three losses were Dory K, up and V projections at audit indices 23, 26 and 36. It beat signed VQ on all 39 at a higher storage rate. Meridian's folded pair codec lost every comparison with signed VQ at a lower storage rate.

The primary full matrices span excess kurtosis 0.135 to 39.560. Meridian's proposed Pearson threshold of 50 corresponds to excess 47. The extra query matrix has excess 155.675 and its targeted tile has excess 1369.493. W80 still beat RVQ there. A single selected point above the threshold cannot locate a crossover. Full rational moments and all errors are in `inventory.json` and `audit.csv`.

## Packed LUT-4 projection

The SM 86 kernel lost to FP16 in all nine cells. At batch one it reached 0.768 to 0.969 times FP16 throughput. The kernel decodes weights separately for each batch member. This repeated work is a likely cause of the larger losses at batches four and sixteen. Reuse across vectors is a priority before deployment.

| Rows × columns | Batch | Packed µs | FP16 µs | Ratio | GB/s | Peak % | W | mJ/vector | MiB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 4096 × 4096 | 1 | 109.012 | 98.933 | 0.9075 | 82.06 | 21.37 | 50.42 | 5.5364 | 113.31 |
| 4096 × 4096 | 4 | 410.954 | 107.189 | 0.2608 | 22.01 | 5.73 | 79.70 | 8.2237 | 113.57 |
| 4096 × 4096 | 16 | 1637.419 | 124.625 | 0.0761 | 5.76 | 1.50 | 79.86 | 8.1427 | 114.60 |
| 4096 × 11008 | 1 | 330.239 | 253.591 | 0.7679 | 72.72 | 18.93 | 76.51 | 25.4271 | 371.55 |
| 4096 × 11008 | 4 | 1316.407 | 282.253 | 0.2144 | 18.38 | 4.79 | 79.71 | 26.2235 | 371.79 |
| 4096 × 11008 | 16 | 5187.790 | 290.405 | 0.0560 | 4.80 | 1.25 | 79.14 | 25.8876 | 372.73 |
| 11008 × 4096 | 1 | 284.127 | 275.255 | 0.9688 | 84.52 | 22.01 | 77.60 | 22.1618 | 289.71 |
| 11008 × 4096 | 4 | 1115.602 | 270.630 | 0.2426 | 21.69 | 5.65 | 79.81 | 22.2180 | 290.12 |
| 11008 × 4096 | 16 | 4397.839 | 275.932 | 0.0627 | 5.67 | 1.48 | 79.79 | 22.1116 | 291.79 |

The denominator is 384.064 GB/s from 6001 MHz and 256 bus bits. The largest absolute and relative errors against dequantized FP32 were 1.33515e-5 and 3.90364e-7. Against FP16 they were 0.019055 and 0.000380. The packed implementation also passed the relative error check on all 40 individual tiles. Large-shape timings use tiled weights as described in the README.

The GPU audit and timing run took 33.353 seconds excluding offline CPU preparation. Across 827 board samples it averaged 73.377 W and consumed 0.679813 Wh. Sampled device memory peaked at 597 MiB. The table reports peak PyTorch allocations per cell. `gemv.csv` includes both paths' raw latency blocks, errors and energy windows. The first power window may reflect a clock ramp.

## Resource and failure accounting

The completed training and evaluation run lasted 193.462 seconds. Board power averaged 51.252 W, with 2.754241 Wh used and 775 MiB peak sampled memory. Including the three interrupted attempts, the architecture experiment took 270.271 seconds of device sessions and used 3.801329 Wh. The admission wait is excluded. All energy values describe the laptop GPU board alone.

The first attempts stopped on an autocast binary loss and a prefix matrix dtype mismatch. Moving both operations into FP32 resolved them. During exception handling, allocation checks still saw 30,800,384 and 32,708,608 bytes. Both failed the in-process zero-allocation check. The subsequent error handler clears traceback references before collecting memory.

A third run exposed a birth loss change of +0.000394583 under BF16 despite a change of only -0.000000238 in FP32. The correction preserves the original multiplication shape, computes the fresh contribution separately and normalizes each half independently. The combined change resolved the failure. The data cannot attribute it to just one of those operations.

The third interruption and both completed runs reported zero live tensor bytes after cleanup. All five process exits returned 2 MiB in the device check. Historical telemetry is preserved under the admission filenames. Only the completed runs contribute to comparisons.
