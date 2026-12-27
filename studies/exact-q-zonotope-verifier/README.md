# Exact rational bounds for a 52-layer profile

Part B checks how rounding and shared inputs affect a sequence of layer bounds. It uses Python fractions and a zonotope, an affine expression that keeps shared sources of uncertainty under the same symbol. The inputs are supplied bounds and coefficients. This replay loads no weights and measures no hardware.

## What the checker accepts

The Dory 2.0 4B profile requires layers 0 through 51 in order, the expected layer types, and the recurrent region L14 through L37. All 52 pass under the assumptions below. The checker rejects any nonzero pass-0 leak, including a fault injected at L11 alone. The leakage test checks supplied coefficients. It cannot establish that a trained adapter produced them.

- The 23 down projections use K = 12,288. The unpeeled profile exceeds the Q15.16 limit on all 23. Routing two spikes separately (Peel2) leaves 12,286 products at bulk amplitude at most 24. All 23 then fit the conservative interval [-32,768, 32,767].

- The 29 attention layers use K = 3,072 with input amplitude bound |x| <= 24 per product term. The earlier RMSNorm example of 1,240.402 misses the output projections. We assume bounds of 6,401.44 for linear attention and 5,388.98 for full attention before rounding drift. These allow one extra cent above the peer audit's 6,401.43 and 5,388.97.

- The recurrent stream update uses step scale -1/32: each layer computes h_{l+1} = h_l + (-1/32) * h_l + quant_eps * eps_{100+l}. The claimed per-step difference bound is 1/8 and the claimed stream interval is [-2, 2].

- With noise magnitude 0.0817, curvature 30 and threshold 0.105, the curvature margin rounds to -0.004877. The fixture rejects all ten original fault cases plus the input and graph regressions in `verify_checker_regressions`.

### Rounding the accumulator once

The raw BF16 source profile (revision `d6a003a0790b`) reports the unpeeled sum at amplitude 160 to two decimals, including rounding drift. For a reported value R we use the upper end of its rounding bin. The bound keeps the full row norm even after removing two terms.

```text
pre_drift = (R + 0.005 - 12288/2^17) * 24/160
peeled   = pre_drift + 12286/2^17
```

| Layer | R | Peeled upper bound, displayed to cents |
|---|---:|---:|
| L3, largest | 71,724.36 | 10,758.73 |
| L36 | 53,229.97 | 7,984.58 |

The exact L3 bound used for comparison is `88135552387/8192000`. The former 10,758.82 added drift again to an already rounded result. This replay bounds the rounded source data. It does not reconstruct the exact original row from the published cents.

## Arithmetic and limits

- Reusing the symbol in `x - x/2` keeps the exact width. Treating the two inputs as independent inflates width by `3^8 = 6,561` or `3^52` at the tested depths.

- At rank 8 the operation counters read 88, 880, 2,248 and 4,552 at depths 8, 52, 128 and 256. The separate profile counter reads 1,940. Counts exclude sort comparisons and rational bit costs. Folding smaller terms into a remainder can cost a sort per step.

- A square on [a,b] needs a Chebyshev error **radius** of `(b-a)^2/8`. On [-1,2] the enclosure is [-5/4,4]. In the cancellation example ranks 8, 4 and 0 yield widths 1, 2 and 3. The merged 4-bit example leaks [-1/4,1/4] versus [0,0] before merging.

The difference checker snapshots edges and runs Bellman-Ford with the interval endpoints before bounded tightening. Bad edges and negative cycles return `CONFLICT`. A feasible unfinished pass returns `BUDGET_EXHAUSTED_SOUND_OUTER`. The separate feasibility check costs O(VE) for the augmented graph. Coefficients and edge bounds must be fractions.

## CPU replay

Run `./check.sh` in this directory. It compares stdout under `-I -B`, `-I -O -B` and `-I -B -W error`, then checks `SHA256SUMS`. Part A also tests the companion wire and bank models, including trace order, neighbour coupling and base offsets.
