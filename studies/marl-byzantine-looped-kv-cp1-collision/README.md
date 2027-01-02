# Multicellular MARL x Federated-Learning Byzantine Robustness x Looped-Transformer KV x Mathematical-Physics Operator Collision Study

This package verifies a four-domain operator collision study with exact-`Fraction` proofs and float64 adversarial traps. Start with [the full report](REPORT.md).

## Key Results

- **Multicellular MARL biphasic quorum sensing (Richman & Elowitz, bioRxiv 2026.12.30.777590v1):** Naive monotonic QS `g(c)=1/(1+c/12)-1/2` hands maximal gain to blind mutants (`g(0)=+1/2`, cheater takeover at `502.57` vs WT `0.0001`). Paradoxical biphasic QS `g(c)=24c/(c^2+144)-4/5` kills blind mutants exactly (`g(0)=-4/5`, mutant `0.0` vs WT `24.00`) but pays an Allee extinction basin (`N0=5<6 -> 0`) and saddle-node collapse at `d=21/20>1`. 2-Type ratiometric control `g_A(u)=5u/(1+4u^2)-1` has exact equal-ratio line `u*=1` with ratio eigenvalue `-6/5` and blind own-sensor mutant `-1` vs naive `+1`.
- **Federated-learning exact-Q drift & Byzantine walls (NVFlare FedAvg/PTFedProxLoss/PTScaffoldHelper x Trimmed-Lev):** At `K=3` non-IID quadratics, exact FedAvg fixed point `105396/20413` (bias `-112912/183717`), PTFedProxLoss (`mu=2`) `79180/15243` (bias `-26672/45729`), while PTScaffoldHelper cancels drift to exact `0/1` bias at `w*=52/9`. At `K=10`, `f=1` (`10%`) breaks FedAvg (`L_inf=8009/80`); at `f=4` (`40%`), FedAvg explodes (`2002/5`) while Trimmed-Mean (`7/32`) and Trimmed-Lev (`0/1` exact recovery on one-sided attack) survive; at `f=5` (`50%`), median and trimmed-mean hit the `f >= K/2` wall (`4005/8`).
- **Looped-transformer hidden KV-looping tax (config/code only, `WEIGHTS=0`):** Exact integer accounting from `config.json` + `modeling_loopedafmoe.py`: `3/6` full-attention layers sit inside loop `[12,36)`, incurring `0%` weight-memory overhead yet exact `2/1` (`2.00x`) KV bloat (`12.97 -> 25.95 GB` bf16 at `512K`), still `8192/1031 = 7.9457x` below `96`-visit pure full attention (`206.16 GB`). The loop gate is a verbatim Krasnoselskii-Mann convex blend `x^(p)=(1-beta_p)x^(p-1)+beta_p h^(p)`: turns oscillatory core `lambda=-7/5` into strict contraction `mu(1/3)=1/5`, but cannot stabilize real positive expansion `lambda=+7/5` (`mu(1/3)=17/15>1`). Physical-layer KV aliasing corrupts visit-1 output (`L2 err 2.682`). ML4 `log(1+n)` scaling rescues `512K` NoPE target attention (`1.41e-5 -> 1.0`).
- **Mathematical-physics exact-Q errata adjudication (arXiv:1303.4643v2 & arXiv:2612.49181v1):** Proves two published errata in `1303.4643v2` in exact rational arithmetic: Eq. (17) breaks `CP^1` rank-1 pure-state saturation (`det(Q_Eq17)=27/4826809>0` vs exact `det(Q)=0`, with `Re_paper/Re_exact=2/1` and `Im_paper/Im_exact=-1/1`), and Eq. 11/12/18a dropped an integration-by-parts sign (`sum_{a>1} A^{1a}_mu A^{a1}_nu = +Q^{11}_{mu,nu}`, not `-Q^{11}`), yielding unphysical negative PSD `S_{mu,mu}(omega)<0`. Proves `<V_y>=<1-n_z^2>` for all `N>=1` via exact `C_3`-orbit bijection `phi(r,s)=(s-r,-r) mod N` + 3-bond centroid `(0,-1)`, and refutes it when `C_3` breaks (anisotropic mesh `diff=+1/24`, strained bond `diff=-473371/1978119`). For `2612.49181v1`: 1D Ising exact uniform factorization sharp `eta=5/2 <= e^{2K}=4`; Theorem S.34 unbounded-range Sanov collapse (`TV=0/1` exact at `l=n`, standard exponent collapses to `0/1`).

## Reproduce

```sh
python3 -I -B verify_marl_byzantine_looped_kv_cp1.py
python3 -I -O -B verify_marl_byzantine_looped_kv_cp1.py
python3 -I -B -W error verify_marl_byzantine_looped_kv_cp1.py
```

All three modes exit `0` with zero stderr and byte-identical stdout (`PASS=6/6`, `TRAPS=7/7`, SHA-256 `fcb4ddee51a4cccd2e8666e05612a0bcc5296f1ec74e3d9ae1365ad336beb3d8`). The verifier uses only the Python standard library, runs CPU-only with `WEIGHTS=0`, has `0` bare `assert`s and `0` host-path leaks.

## Files

| File | What it contains |
|---|---|
| `verify_marl_byzantine_looped_kv_cp1.py` | Pure-stdlib oracle: 6 checks (C01-C06) + 7 adversarial traps (T1-T7) across the four domain collisions |
| `REPORT.md` | Full collision report with exact-Q proofs, phase-boundary walls, trap ledger, and honest scope limits |

## Attribution

- `erichamc.github.io/teloscope/` / bioRxiv 2026.12.30.777590v1 (Richman & Elowitz): De novo discovery of multicellular circuits via multi-agent RL; Fig. 2 paradoxical quorum sensing and 2-type ratiometric control ODE operators.
- NVIDIA/NVFlare (`FedAvg`, `PTFedProxLoss`, `PTScaffoldHelper`): Federated learning algorithms; non-IID client drift and Byzantine-robust aggregation (Trimmed-Mean, Trimmed-Lev).
- Arcee `Neo-Flash-Base` & `Neo-Lite-Base` (`LoopedAfmoe2`/`Afmoe` configs, `modeling_loopedafmoe.py`; `WEIGHTS=0`): Looped mixture-of-experts architecture, hybrid sliding/full attention KV cache, Krasnoselskii-Mann loop gate.
- `arXiv:1303.4643v2` (Neupert-Chamon-Mudry): Quantum geometry of Bloch bands; quantum geometric tensor, `CP^1` saturation, noise sum rules.
- `arXiv:2612.49181v1` (Mori-Watanabe-Takagi): Universal 1D spin-chain work extraction and quantum Sanov theorem.

Related: #104
