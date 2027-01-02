# Bost-Connes, NorMuon/FP8, Dual-Gram Woodbury, PSD Fejer, and Cyclotomic Galois Operator Collision Report

**Mode:** CPU-ONLY, ZERO GPU, `WEIGHTS=0` (config/code-level audit, no binary weights), ZERO upstream posts
**Verifier:** `verify_bost_connes_normuon_fejer.py` (100% Python stdlib, `0` bare asserts, `0` float literals, `0` host-path leaks, 3-mode byte-identical stdout, `6/6 CHECKS PASS`, `6/6 TRAPS PASS`, stdout SHA-256 `d0cd599b38464d6116e41d2e6db590830a259ca4a8d191b4ff85cb754c6084ee`)

## 1. Scope and Method

Five public source portals were audited and reduced to bare, coordinate-free operators, then re-verified in exact rational arithmetic (`int`/`Fraction` only, zero floats) plus directed integer interval arithmetic at `D=10^30`. Every claim below is machine-checked by the shipped verifier; every negative claim is an adversarial trap that must be *caught* for the module to pass.

## 2. Module Results (Stage A: exact in-domain findings)

### 2.1 Bost-Connes / Dirichlet / Markov / Rump (`contanpe/poincare-ecog` + `contanpe/PSCI`)

| # | Exact finding | Value |
|---|---|---|
| 1 | Nilpotent shift semigroup `V_a V_b = V_{ab}` (zero-truncated at `N`) | `144/144` pairs at `N=12` |
| 2 | Dirichlet ring homomorphism `A_N(f)A_N(g) = A_N(f*g)` | exact |
| 3 | Mobius resolvent `A_N(1)^{-1} = A_N(mu)` | exact |
| 4 | Kalmar resolvent `(2I - A_N(1))^{-1} = A_N(f_K)`, `f(p^k)=2^{k-1}` | exact (`f(6)=3`, `f(16)=8`) |
| 5 | Prime log-derivative `A_N(1)^{-1} A_N(nu_p) = sum_k V_{p^k}` | exact for `p=2,3,5` |
| 6 | Markov MVT `\|P_k'\|_inf = k(k+1)/2` on `[-1,1]` | sharp at `t=±1`, 21-point grid, `k<=10` |
| 7 | Rump CAP `\|A^{-1} - R\| <= theta/(1-theta) * \|R\|` | `theta=3/100`, true err `8/2225 <= 9/2425` |
| 8 | Flat-cap integral `int_0^{1/L} 1 dw + int_{1/L}^inf (Lw)^{-2} dw = 2/L` | exact for `L in {1/10, 1, 7/3}` |
| 9 | `contanpe/PSCI` causal 2-pole filter stability bracket | `1618/1000 < phi < 1619/1000 < 163/60 < e` (deferred portal) |

**Traps (all caught):** Kalmar `f` is not multiplicative (`f(6)=3 != 1=f(2)f(3)`); `I - A_N(1)` is singular (the factor `2` in the Kalmar resolvent is load-bearing); Rump contraction fails at `theta >= 1` (`R=0` gives `\|I\|_inf = 1`); sub-quadratic Markov bound `k^2/2` fails at `t=1` for every `k in 1..6`; pre-fix `PSCI` filter diverges at `tau=3` (`phi^3 > 512/125 > 109/40 > e`).

### 2.2 Schatten-4 / CERT6 / FP8 / NorMuon (`GrigoryEvko/mockingbird`)

| # | Exact finding | Value |
|---|---|---|
| 1 | `S_4` fourth-power chain `sigma_max^4 <= \|N\|_{S4}^4 <= \|N\|_F^4 <= r\|N\|_{S4}^4` | exact on rank-16 `I_16` (ratio `16 = 2^4`) and a non-diagonal rank-4 rational matrix |
| 2 | `CERT6_ROBUST` lift edge via `D=10^30` directed integer intervals | `P_6(118/10^5) >= 0.990389` (`990389` ppm) |
| 3 | Max band error on `[0.004, 80/81]` (12 points) | `<= 955` ppm, interval width `< 10^-20` |
| 4 | Dyadic `2^-6` FP8 residual split on 128-point grid | worst error `1/16 -> 1/1024` (exact `64x`), continuum MSE exact `4096x`, grid MSE ratio `> 2500` |
| 5 | NorMuon non-uniform `4:2:2:1` row preconditioning | `\|F\|_F^2 = 144` preserved exactly; exact rational rsqrt `[1/3, 1/6, 1/6, 1/12]`, final scales `[8/5, 4/5, 4/5, 2/5]` |
| 6 | Cautious sign-masked decay | anti-aligned coordinates preserved exactly (`37/10, 41/10, -37/10, -41/10`) |

**Traps (all caught):** dropping the `81/80` `S_4` safety margin at `sigma=11/10` explodes `CERT6_ROBUST` past `10^1000` (>= `1117` digits); uncautious decoupled decay shrinks anti-aligned weights by an exact gap of `1/5`.

### 2.3 Dual-Gram Woodbury ridge & co-occurrence reranker (`trinkle23897/beating-neural-nets`)

| # | Exact finding | Value |
|---|---|---|
| 1 | Primal == Dual-Gram entrywise identity at `d=12, n=4`, `lam=3/2` | exact; cubic solve ratio `12^3/4^3 = 27x` |
| 2 | Masked-context ridge (Persian cat vs Angora rabbit) | `1410/2141 > 1/2` vs `-19310/23551 < -1/2` |
| 3 | Quadratic reranker `2*s1*s2 - s1 - s2 + 1/2` on XOR | margins `+1/2` on `{(1,1),(0,0)}`, `-1/2` on `{(1,0),(0,1)}` |

**Trap (caught):** Farkas convex-hull midpoint `(1/2,1/2)` is shared by both parity classes, so every affine functional satisfies `L(1,1)+L(0,0)-L(1,0)-L(0,1) = 0`; exact linear ridge on XOR collapses to identically `0` predictions on all 4 corners.

### 2.4 PSD Fejer energy crowding & Pisano (`koriyoshi2041/heuristic-learning-applications`)

| # | Exact finding | Value |
|---|---|---|
| 1 | Boundary-free PSD factorization `K = B^T B` (`25x25`, `K_ij = max(0, 6-\|i-j\|)`) | exact, all boundaries included |
| 2 | Crowding term `= -2*Delta_E` for every open-bin move `b -> g` (`x >= 6`) | exact on 5 moves |
| 3 | New-bin barrier: priority `= -2*Delta_E - 4` | exact on 3 item sizes |
| 4 | Deterministic 80-item stream (cap 150) | `local_full = 33 = OPT_lb < local_blind = 34 = best_fit = first_fit < next_fit = 41` |
| 5 | Pisano period `pi(4)` on all of `(Z/4Z)^2` | `6`; orbit counts `{1: 1, 3: 3, 6: 12}` (16/16 return at step 6) |

**Traps (all caught):** Johnson-style alternating stream `[75,1] x 20` blows Next-Fit to `20` bins vs Best-Fit `11`; changing the Fibonacci modulus from 4 to 5 breaks the 6-step recurrence (`pi(5) = 20 != 6`).

### 2.5 Balanced Kronecker packing & cyclotomic Galois trace (`arxiv:2612.31314v1` App B)

| # | Exact finding | Value |
|---|---|---|
| 1 | Theorem B.4 recovery of `Pal_1..3` at `M = 2^27`, `R_n = 2^{9n}` | exact, `a_{3,3} = 85` |
| 2 | Signed sharp carry-free boundary `\|a_j\| = M/2 - 1` at `M = R = 16` | exact recovery of `[-7, 7, -6, 7, -7]` |
| 3 | Theorem B.6 Galois balance identity via `Q[x]/(Phi_d)` xgcd + companion trace | `150/150` pairs over even `R in {2,4,6,8,12,16}`, incl. all `18` halfway boundaries |

**Traps (all caught):** boundary coefficient `a_0 = M/2 = 4` at `M=R=8` causes silent carry-bleed sign flip (`[4,3] -> [-4,-4]`); at odd `R=5` the identity shifts by exactly `-1/2` into `Z + 1/2` (even `R` is load-bearing).

## 3. Stage B — Cross-Portal Unification (certified finite-horizon budget)

One exact budget unifies all five operator families:

- **Contraction & spectral margin:** Rump amplification `theta/(1-theta) = 1/9` at `theta = 1/10`; `S_4` basin cap `80/81 < 1`.
- **Two-tier exact splitting/packing:** FP8 `2^-6` residual gain `= 64`; balanced Kronecker carry headroom `1/2 - 7/15 = 1/30 > 0` at `M=16`.
- **Structure-preserving compression:** Dual-Gram `27x` cubic solve reduction; Fejer PSD `K = B^T B`; shift-ring zero-truncation.

## 4. Honest Scope Limits (deferred portals)

1. **`contanpe/PSCI`** reduces after its upstream fix to a standard 2-pole LTI filter; its numerology claims are unverified and out of scope here. Only the exact stability bracket (Section 2.1 #9) and the pre-fix divergence trap are certified.
2. **`arxiv:2612.31314v1` 3D Ising thermodynamic-limit headline** is unverified and out of scope; Appendix B's balanced Kronecker packing (Thm B.4) and Galois cyclotomic trace (Thm B.6) are unconditional exact algebra and were verified independently.
3. **One external record** returned HTTP 403; it was respected with zero bypass, and the public source repository was audited directly instead.
4. **Do not conflate `contanpe/PSCI` with `contanpe/poincare-ecog`:** the latter is a genuine Lean-4-checked (88/88, 0 sorry) Dirichlet-operator / Rump-CAP codebase; the former is the deferred LTI-filter portal above.
