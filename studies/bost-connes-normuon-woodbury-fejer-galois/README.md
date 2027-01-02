# Bost-Connes x NorMuon x Dual-Gram Woodbury x Fejer x Galois Operator Collision Study

This package verifies a five-domain operator collision study with exact-`Fraction` proofs, directed integer interval arithmetic (`D=10^30`), and adversarial traps. Start with [the full report](REPORT.md).

## Key Results

- **Bost-Connes nilpotent shift semigroup & Rump CAP (`contanpe/poincare-ecog`, 88/88 Lean 4, + `contanpe/PSCI` causal-filter audit):** All `144/144` shift pairs satisfy `V_a^(N) V_b^(N) = V_{ab}^(N)` at `N=12` with exact zero-truncation; the Dirichlet ring homomorphism `A_N(f)A_N(g)=A_N(f*g)` holds exactly; finite Mobius resolvent `A_N(1)^{-1}=A_N(mu)` and Kalmar resolvent `(2I-A_N(1))^{-1}=A_N(f_Kalmar)` with `f(p^k)=2^{k-1}` verified exactly; prime log-derivative identity for `p=2,3,5`; Markov MVT bound `|P_k'(t)| <= k(k+1)/2` sharp at `t=±1` on a 21-point grid for `k<=10`; Rump matrix-inversion certificate at `theta=3/100` gives true error `8/2225 <= 9/2425` bound.
- **Schatten-4 chain, CERT6 interval certification, FP8 dyadic split, NorMuon (`GrigoryEvko/mockingbird`):** Rank-16 isotropic `I_16` gives the exact fourth-power ratio `||I_16||_F^4 / ||I_16||_{S4}^4 = 16 = 2^4` (exact `2x` tighter `S_4` scaling than Frobenius). Directed integer interval arithmetic at `D=10^30` (zero floats) certifies the live `CERT6_ROBUST` odd-quintic composition lift edge `P_6(118/10^5) >= 0.990389` (`990389` ppm) and maximum band error `<= 955` ppm on `[0.004, 80/81]`. The dyadic `2^-6` FP8 residual split cuts worst-case error exactly `64x` and continuum MSE exactly `4096x`. Non-uniform `4:2:2:1` NorMuon row preconditioning preserves `||F||_F^2 = 144` exactly (scales `8/5, 4/5, 4/5, 2/5`), and cautious sign-masked decay preserves anti-aligned weights.
- **Dual-Gram Woodbury ridge & co-occurrence reranker (`trinkle23897/beating-neural-nets`):** Exact entrywise Primal == Dual-Gram identity `(X^TX+lam I_d)^{-1}X^TY = X^T(XX^T+lam I_n)^{-1}Y` at `d=12, n=4` (`27x` cubic solve reduction). Masked-context ridge separates Persian cat (`1410/2141`) from Angora rabbit (`-19310/23551`); the quadratic `2*s1*s2 - s1 - s2 + 1/2` separates XOR parity with exact margin `1/2`.
- **PSD Fejer energy crowding & Pisano period (`koriyoshi2041/heuristic-learning-applications`):** Exact boundary-free PSD factorization `K = B^T B` (`25x25`) for the triangular Fejer kernel `K_ij = max(0, 6-|i-j|)`; the greedy crowding term equals exact `-2*Delta_E` for every open-bin move, with an exact `-4` new-bin barrier. On the deterministic 80-item stream, `local_full = 33 = OPT_lb`, strictly beating `local_blind = 34`, `best_fit = 34`, `first_fit = 34`, `next_fit = 41`. Exact Pisano period `pi(4) = 6` on all `16/16` pairs of `(Z/4Z)^2` (`1` fixed, `3` period-3, `12` period-6).
- **Balanced Kronecker packing & cyclotomic Galois trace (`arxiv:2612.31314v1` Appendix B):** Theorem B.4 exactly recovers the paper's `Pal_1..3` coefficients (`a_{3,3}=85`) at `M=2^27` plus the signed sharp boundary `|a_j| = 7 = M/2 - 1` at `M=16`. Theorem B.6's exact polynomial `xgcd` + companion-matrix trace over `Q[x]/(Phi_d(x))` certifies the balanced-remainder Galois identity on `150/150` pairs across even `R in {2,4,6,8,12,16}`, including all `18` halfway boundaries `r = R/2 (mod R)`.

## Reproduce

```sh
python3 -I -B verify_bost_connes_normuon_fejer.py
python3 -I -O -B verify_bost_connes_normuon_fejer.py
python3 -I -B -W error verify_bost_connes_normuon_fejer.py
```

All three modes exit `0` with zero stderr and byte-identical stdout (`PASS=6/6`, `TRAPS=6/6`, SHA-256 `d0cd599b38464d6116e41d2e6db590830a259ca4a8d191b4ff85cb754c6084ee`). The verifier uses only the Python standard library, runs CPU-only with `WEIGHTS=0` (no binary weights), has `0` bare `assert`s, `0` float literals, `0` `float()` calls, and `0` host-path leaks.

## Files

| File | What it contains |
|---|---|
| `verify_bost_connes_normuon_fejer.py` | Pure-stdlib oracle: 6 check modules + 6 adversarial traps across the five domain collisions |
| `REPORT.md` | Full collision report with exact-Q proofs, interval certificates, trap ledger, and honest scope limits |

## Attribution

- `contanpe/poincare-ecog` (88/88 Lean 4 theorems, 0 sorry): Bost-Connes nilpotent shift semigroup, zero-truncation Dirichlet ring, Mobius/Kalmar resolvents, Markov MVT, Rump matrix-inversion CAP. `contanpe/PSCI`: causal 2-pole filter audit (deferred portal, see REPORT).
- `GrigoryEvko/mockingbird` (`schedules.py`, `functional.py`): Schatten-4 norm chain, `CERT6_ROBUST` directed-interval proof, dyadic FP8 residual split, NorMuon norm-preserving row preconditioning, cautious sign-masked decay.
- `trinkle23897/beating-neural-nets`: Dual-Gram Woodbury ridge regression and Top-25 co-occurrence context reranker.
- `koriyoshi2041/heuristic-learning-applications` (`priority.py`, `orbium-fibonacci`): Fejer-kernel bin-packing greedy descent and `GL_2(Z/4Z)` Pisano period.
- `arxiv:2612.31314v1` Appendix B (Thm B.4 & Thm B.6, Eq. 259): balanced Kronecker packing and exact Galois cyclotomic balance trace (unconditional algebra, verified independently of the paper's physical headline).

Related: #104
