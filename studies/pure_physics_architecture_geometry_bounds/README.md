# Pure-Physics Architecture: Exact Geometry and Capacity Bounds Study

**Question.** Can a claimed "three-organ pure-physics" recurrent architecture (geodesic Langevin state on S^2, hyperbolic H^2 Poincare memory, compact Lie-group router, zero-retrain grafting) actually deliver its portal claims — and which parts are genuine gold versus falsified? This package answers claim-by-claim with exact rational arithmetic, IEEE-754 bit-pattern verification, and adversarial traps.

**Status.** `complete` (CPU-only tomography; not preregistered).

Every number below is machine-checked by the committed verifier. Start with [the full report](REPORT.md).

## Key Results

- **Lie-theoretic audit (Organ 3 router):** `dim(G_2)=14 > dim(S^7)=7`, so no free G_2-action on S^7 exists and the claimed `S^7/G_2` quotient is not a manifold (orbit dim <= 7 forces stabilizer dim >= 7). Correct identities: `S^6 = G_2/SU(3)` (14-8=6), `S^7 = Spin(7)/G_2` (21-14=7), `Spin(6) ~= SU(4)` (15=15) acting on `C^4 ~= R^8` preserving S^7. Byte slips are exact: 3.12 KiB = 79872/25 = **3194.88 bytes** and 14.63 MiB = 383516672/25 = **15340666.88 bytes** (both non-integer). The so(6) commutant on R^6 (540x36 integer system, fraction-free Bareiss rank) has **nullity exactly 1** — any strictly Spin(6)-equivariant *linear* router is a scalar. Steelman repair: nonlinear prototype routing (argmax_k <x, p_k>), provably O(8)-equivariant over Q, budget-fits at **190 prototypes x 8 FP16 (3040 B) + SU(4) tracker 4x4 complex FP16 (64 B) + SO(6) tracker 6x6 FP16 (72 B) = 3176 B <= 3194 B**.
- **Information-theoretic capacity wall (Organ 1 state):** with V=50257, log2 V lies in a rigorous rational interval of width < 2^-60 (atanh series + exact remainder bound), giving certified verbatim-recall horizon **L_max = 7,858,425 tokens** from the 14.63 MiB O(1) state (122725328 bits), with two-sided certificates (L*hi <= B < (L+1)*lo). Beyond L_max verbatim recall is provably impossible for any O(1) state; Fano/pigeonhole min-error eps >= 1 - 2^B/V^L verified exactly at demo scale (B=12, V=4, L=7 gives eps = 3/4, buckets exactly size 4). Throughput tomography: full-state read+write per token at 9,961 tok/s needs **305.62 GB/s** (exact fraction) vs 224 GB/s reference L2 — ratio **1.3644 > 1** (exact).
- **H^2 Poincare precision horizon (Organ 2):** fl(|z|^2) rounds to 1.0 iff |z|^2 >= 1 - u/2 (round-half-even), so the conformal factor 2/(1-|z|^2) divides by zero at r_max = sqrt(1-u/2) — verified empirically per format via IEEE bit patterns. Depth caps d_collapse = ln((1+r)^2/e) ~ (k+3)*ln2: **FP64 38.82 / FP32 18.72 / FP16 9.70 / BF16 7.62 nats**. Hyperbolic area 4*pi*sinh^2(d/2) beats Euclidean pi*d^2 by 4.8x10^13 at the FP64 wall but only **35.2x at BF16** (binary-tree depth 61 vs 16). The "4*pi*T^3 Bohr spirals" claim is a category error (area(S^2) has coeff 4, pi-power 1; vol(T^3) = (2*pi)^3 has coeff 8, pi-power 3), and Bohr windings scale polynomially: measured min-separation ratio sep(256)/sep(512) = **2.0000000000000266** (exact 1/N scaling, zero exponential uncrowding).
- **Geodesic Rodrigues S^2 BAOAB benchmark (Organ 1, hidden gold):** geodesic (Rodrigues) A-step BAOAB vs Euler-Maruyama, fixed-seed deterministic: unit-norm invariant max |||x|^2-1|| = **5.2x10^-15 over 20,000 noisy steps** (EM without renorm blows past |x|^2=2 at **step 18**); free-geodesic exactness ~10^-15 (EM: 2.5x10^-2, order-1 ratio 1.98); strong order vs fine reference: **BAOAB ratios 4.02/4.08 (order 2) vs EM 1.90/1.95 (order 1)**; noise-free energy: BAOAB bounded (max dev 2.1x10^-3, Q4/Q1 = 0.97) vs EM-renorm **secular drift** (Q1 0.31 -> Q4 1.19, final -1.27); stationary moments consistent with uniform (E[z^2]=0.3293 vs 1/3); exact rational witness: Pythagorean rotation (cos=3/5, sin=4/5) preserves |x|^2=1 and det=1 **exactly over Q**.
- **Alignment-gated EIG vs negative-transfer EIG proof (grafting):** exact over Q (A = diag(1,4), w* = (1,1)): graft Delta-L(alpha) = alpha<u,grad L> + (alpha^2/2)<u,Au> helps iff <u,grad L> < 0 and alpha < -2<u,grad L>/<u,Au> (formula verified exactly). A variance-ranked EIG filter ranks source direction u1 (var 100) first, but alignment scores are 1/17 (u1) vs 16/17 (u2) — grafting along u1 with source step alpha=3 gives **Delta-L = +3/2 (negative transfer, exact)** while the alignment-aware pick u2 with beta=1 gives **Delta-L = -2**. Rank collapse: top-2 EIG selection from cov diag(100,1,0) gives det(UU^T) = 0 exactly vs required det = 30. Aligned case (source subspace = flat direction): grafting harmless for all alpha in [0,2] (exact).
- **O(1) saturation vs hybrid store:** enumerated pigeonhole (4096 distinct hashes, buckets of 4, eps = 3/4, explicit collision pair); exact hybrid bit-budget crossover B_hyb(T) = 16T + 2*4096 (2-bit Kalman KV gauge) + 8*3194 (router) equals the pure O(1) state's 122725328 bits at **T\* = 7,668,224 exactly**; KV gauge cut 8x exact (BF16 -> 2-bit).
- **Coverage:** **6/6 checks PASS, 6/6 traps caught** (modules B1-B6, adversarial traps T1-T6).

## Reproduce

```sh
python3 -I -B verify_pure_physics_geometry_bounds.py
python3 -I -O -B verify_pure_physics_geometry_bounds.py
python3 -I -B -W error verify_pure_physics_geometry_bounds.py
```

All three modes exit `0` with zero stderr and byte-identical stdout: **`6/6 PASS, 6/6 TRAPS`**, stdout SHA-256 `67c2e2016ca561b6b6aa48433c58a96a3d9a0f2dfeca0d0c3178d3a807ff9bae` (payload `dd51d4882379`). The verifier uses only the Python standard library, runs CPU-only with `WEIGHTS=0` (no binary weights), has `0` bare `assert` statements (AST-verified), and `0` host-path leaks.

## Files

| File | What it contains |
|---|---|
| `verify_pure_physics_geometry_bounds.py` | Pure-stdlib oracle: 6 check modules (B1-B6) + 6 adversarial traps (T1-T6) covering the Lie audit, capacity wall, H^2 precision horizon, S^2 BAOAB benchmark, router equivariance, O(1) saturation, and EIG grafting |
| `REPORT.md` | Full tomography report: claim-by-claim verdicts, hidden-gold rescue, trap ledger, and honest scope limits |

## Limits

- Stationary-moment tests **cannot** separate geodesic-BAOAB from EM-renorm (both E[z^2] within 4x10^-3 of 1/3); the decisive separators are norm invariance, energy secular drift, and convergence order.
- Raw Shannon capacity of 14.63 MiB (~7.86M tokens verbatim) does not by itself refute practical context windows; the refutation is the O(1)-vs-growth contradiction plus associative-recall degradation plus the bandwidth tension.
- "0% attention" survives only as "0% softmax attention": prototype router scores are op-count-identical to single-query attention logits (K*8 mults + K*7 adds).
- All benchmarks are fixed-seed deterministic CPU measurements; floating-point results can vary across platforms.

## Disclosure

This record was packaged and verified with AI assistance. Every exact result is machine-checked by the committed verifier; no binary weights, credentials, or personal data are included.
