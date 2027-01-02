# Neural-Geometry x CriticalSteps x CRC-Quine x NSZ3 — Operator Collision Study

This package verifies a four-portal operator collision study with exact-`Fraction` proofs and float64 adversarial traps. Start with [the full report](REPORT.md).

## Key Results

- **`neural-geometry-mitnc` (SNO v1) x Dual-Gram Subspace:** exact-Q `LGDisc_v1` identities (`0` aligned, `1/2` orthogonal, `1` opposing); disjoint calibration exposes `PSE_v1 = 0.540478` on a `1.55x` scale shift while in-sample calibration hides it at `0.012744` (`42.41x` hidden error). Dual-Gram PCA (`SO_v1 = 0.8827`) beats random projection (`0.4224`) by `2.09x` on a `d=128, r=4` manifold. `LGDisc_v1` cleanly separates interior (`0.0023`) from overlapping boundary (`0.9768`) points as a parameter-free router sensor.
- **`Kimi-K2.5` `CriticalSteps` & `Toggle` RL:** exact-Q harmonic straggler law `E[max Exp(1)] = H_K` with speedup `0.625 -> 6.833` (`K=1 -> 128`) provably below the Amdahl ceiling `10/1`. Context sharding cuts quadratic attention `13.79x -> 56.14x`. Toggle RL (`lambda=0.80` + percentile `budget(x)`) achieves exact parity on Hard tasks (`0.9523`) at `2.39x` shorter Easy completions vs rigid-budget collapse (`0.3560`).
- **`go-up-and-down` scaling crossover:** exact-Q crossover theorem — small-proxy recipe with higher intercept but shallower slope inverts at `log10 C_cross = 20/1`. Forward-pass efficiency `F_eff` decays along `C^{-0.2941}`, evaporating at `~5.3e20` FLOPs; only the `S_eff = 37x..55x` search multiplier is scale-invariant (`105,600x` on 9x9 shrinks to `140x` on 19x19).
- **`turing-zip` `GF(2)/(P_CRC32)` x `NSZ3`:** machine-checked primitivity proof of the CRC-32 polynomial over `GF(2)`; live 32-byte self-checksumming quine (`crc32 == 0xc9f7eb1b` identically); live CRC-32 certificate forgery (bit-identical `crc32 = 0xb9298d03`) caught immediately by SHA-256. `NSZ3` `itotal+delta+shuffle` achieves `3.724x` compression on smooth FP64 interval data with bit-exact round-trip (including `-0.0` and `5e-324`), while random weights still expand past the Kraft bound.

## Reproduce

```sh
python3 -I -B verify_geom_criticalsteps_tzip.py
python3 -I -O -B verify_geom_criticalsteps_tzip.py
python3 -I -B -W error verify_geom_criticalsteps_tzip.py
```

All three modes exit `0` with zero stderr and byte-identical stdout (`PASS=6/6`, `TRAPS=7/7`, SHA-256 `3f461d5882bfa7576656e96214b425af25a2eeec799eef3142c9da45674f2f9a`). The verifier uses only the Python standard library, runs CPU-only with zero model weights, has `0` bare `assert`s and `0` host-path leaks.

## Files

| File | What it contains |
|---|---|
| `verify_geom_criticalsteps_tzip.py` | Pure-stdlib oracle: 6 checks (C01-C06) + 7 adversarial traps (T1-T7) across the four portal collisions |
| `REPORT.md` | Full collision report with exact-Q proofs, phase-boundary walls, trap ledger, and honest scope limits |

## Attribution

- `InvariantDynamics/neural-geometry-mitnc` (`formal_metrics.py`, `formal-framework.md`): claim-disciplined SNO v1 software contract — disjoint calibration scale `alpha_F`, `PSE_v1`, `PS_v1`, multiplicative `SO_v1`, `LGD_v1`, directional-variance `LGDisc_v1`.
- `MoonshotAI/Kimi-K2.5` & `arXiv:2602.02276v3`: PARL agent swarm with `CriticalSteps = sum_t(S_main + max_i S_sub,i)`, Proactive Context Sharding, and Toggle alternating budget-constrained RL with `lambda`-gate + problem-dependent percentile `budget(x)`.
- `wenhaochai.com/blogs/go-up-and-down.html`: compute reduction (`105,600x` on 9x9) vs compute multiplier (`140x` on 19x19) 3-factor decomposition (`D_eff * S_eff * F_eff`) and small-proxy scaling-slope crossover wall.
- `anar-bastanov/turing-zip` (`paper/paper.md`, `turingzip/`): Turing-complete self-reproducing DEFLATE/gzip automaton — gzip extra-field jump, LZ77 32 KiB window table selector, and `GF(2)[X]/(P_CRC32)` primitive-field fixed-point checksum solver.

Related: #104, Moissanite-Labs/kernels#103
