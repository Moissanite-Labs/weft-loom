# Exact-Rational Rank-`r` Zonotope Verifier

Pure Python standard-library verifier (`fractions.Fraction`, zero floats, zero LP or SMT search, zero GPU) that tracks correlated affine bounds across deep neural network layers in linear `O(L * r)` operations. The same script also runs the companion weight-to-wire and bank-swizzle checks in Part A.

## Verified results (Part B)

- **Exact cancellation of wrapping blowup:** rank-`r` zonotopes (`ExactQZonotope`) cut repeated `y = x - (1/2)x` blowup from `3^8 = 6,561x` and `3^52 = 6.46e24x` to `1x` exact. At `r = 8`, ops scale linearly (`{79, 862, 2230, 4534}` for `L = {8, 52, 128, 256}`). Guarded difference-edge relaxation returns `CONFLICT` on infeasible edges and negative cycles.

- **52-layer `Dory 2.0 4B` certificate (`1,940` ops, `r = 8`):** jointly certifies bidirectional `Q15.16` bounds (`[-32768, +32767]`) with `K`-dependent rounding drift and spike peeling across `29` RMSNorm and `23` `down_proj` layers (max `10,758.82`), curvature margin `-0.004877 < 0` on all `52/52` `TFP6` layers, and `[0, 0]` pass-0 null-space leakage on the looped core (`L14..L37`).

- **Kill gates:** rejects `10/10` injected faults, including unpeeled `L1 = 64,364`, `INT4` and `S63` curvature breaches, ridge `L11` pass-0 leak (`0.2121`), rounding drift overflow, negative `-32768`, infeasible difference edges, tight intervals, dead branches, and duplicate destinations.

## Negative controls and obstructions

1. **Quadratic Chebyshev floor (`O-Z1`):** squaring `[-1, 2]` incurs irreducible width `(b-a)^2/8`, giving `[-5/4, 4]`.

2. **Rank cliff (`O-Z2`):** dropping rank below correlation dimension widens bounds (`r = {8, 4, 0}` gives width `{1, 2, 3}`).

3. **Merged 4-bit perturbation (`O-Z3`):** quantizing after merging breaks exact null-space zeroing (`[-1/4, 1/4]` vs unmerged `[0, 0]`).

## Reproduce

```sh
cd studies/exact-q-zonotope-verifier
./check.sh
```

`./check.sh` runs `verify_tfp6_s8_codesign.py` under `-I -B`, `-I -O -B`, and `-I -B -W error`, checks byte-identical stdout (`3f0826c1d4636d2fa2ddbec03259ffd2fee1a379de191557568f6bef87dfd1bd`, `PAYLOAD_SHA256=c1750b4358f541a9e4d51e1538db1fca6f20a88e26cb92d23058648c16a32e1c`), and verifies `SHA256SUMS`.
