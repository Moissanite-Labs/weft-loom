# ScalingPC x Muon, PhaseAttn x Contractive-WY, BodyWash, and modded-nanoGPT XSA — Operator Collision Study

This package verifies a four-portal operator collision study (`ScalingPC` x `Muon`, `PhaseAttn` x `Contractive-WY`, `BodyWash`, and `modded-nanoGPT` `XSA`) with exact-`Fraction` proofs and float64 adversarial traps. Start with [the full report](REPORT.md).

## Key Results

- **`ScalingPC` x `Muon`:** exact-Q orthogonal Laplacian `Q^T H Q = T_L(x) I_d` with closed-form spectrum `lam_k = 4 sin^2((2k-1)pi/(2(2L+1)))`; at `L=12` the orthogonal condition number `k(12)=249.65` vs `6.61e7` un-equilibrated. Cures `fp32` `100%` L0 gradient erasure via `TanPC` (`5.4e-4`) and `Muon-Orth` unsplit (`4.3e-4`, `0` extra buffer), vs `75` sweeps for `HB-TanPC` against `1` exact reversible adjoint.
- **`PhaseAttn` x `Contractive-WY`:** exact `gauge.py` variance reduction `1/(1-eta)` (`<=1.82%` error, `4.04x` MSE); frozen-gauge `19.74x` drift degradation vs Sliding-EMA; and Pre-RoPE 2-bit gauge (`0.9961`) vs Post-RoPE (`0.1094`).
- **`BodyWash` & `XSA`:** exact-Q equivalence; `NS5` `p(1)=701/1000`; row-overlap threshold `rho*=0.6325` breaking `BodyWash` (`0 -> 0.64`) at `F^T D=0`; `QDWH6` (`7e-11` at `k=1e4`, `1.38e-9` at `k=1e6`) vs `NS5` (`0.0484`); and exact algebraic equivalence `XSA (I - g v v^T) == Contractive-WY` Householder operator.

## Reproduce

```sh
python3 -I -B verify_ops_collision.py
python3 -I -O -B verify_ops_collision.py
python3 -I -B -W error verify_ops_collision.py
```

All three modes exit `0` with zero stderr and byte-identical stdout (`PASS=6/6`, `TRAPS=7/7`, SHA-256 `fa3ff8a6971f37a1e85e90b13562e49925e47956ed818afa22c7df364ceb1c64`). The verifier uses only the Python standard library, runs CPU-only with `WEIGHTS=0`, has `0` bare `assert`s and `0` host-path leaks.

## Files

| File | What it contains |
|---|---|
| `verify_ops_collision.py` | Pure-stdlib oracle: 6 checks (C01-C06) + 7 adversarial traps (T1-T7) across the four portal collisions |
| `REPORT.md` | Full collision report with exact-Q proofs, phase-boundary walls, trap ledger, and honest scope limits |

## Attribution

- `rel-int.ai/ScalingPCtoLLMs` / `arXiv:2612.49276` (Forasassi-Qi-Salvatori): equilibrated-precision Predictive Coding, Heavy-Ball relaxation, FP32 dynamic-range erasure (Observation 3), `TanPC` / `DeltaPC`.
- `jacksonjp0311-gif/phase-attn` (`gauge.py`, `cache.py`, `phaseweight.py`): Co-Rotating Pre-RoPE Gauge unwinding, exact NoPE softmax mean-subtraction invariance, frozen-prefill gauge drift limit, Lloyd-Max 2-bit quantization.
- `zyc00/bodywash` (`torch_optim.py`): two-stage Cross-Gram spectral conflict filter (Pre-Polar Keep-One + Post-Polar cosine attenuation), quintic Newton-Schulz polar vs Cholesky-Halley QDWH.
- `modded-nanoGPT` (WR #82): learnable per-(layer, head) `tanh(alpha)` Gated Exclusive Self-Attention (XSA), `H_v(gamma) = I - gamma * v_hat v_hat^T`.

Related: #104, Moissanite-Labs/kernels#103
