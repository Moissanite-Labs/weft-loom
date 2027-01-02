# Exact-operator study: representation surgery, causal concept models, signed trees, Dyson RSB, and number-field discrete-log maps

This study packages a single pure-stdlib, zero-float Python oracle
(`verify_surgery_woodbury_clm_rsb_schirokauer.py`) that verifies exact rational
and integer claims across eight cross-domain findings. Every quantity is
computed with `int` and `Fraction` arithmetic only: no float literals, no
`float()` calls, no `math` import, no bare `assert`, and no third-party
dependencies. The verifier runs fully standalone from the repo root or from
this folder and rewrites `results.json` next to itself on every run.

## Findings

### 1. Bounded scoring law and exclusive-helper DAG cut (C01, trap T01)

An exact rational implementation of the FrontierRSI v1.2 scoring rule certifies
the cap structure: higher-is-better caps at `23/20 * ref` (raw 92 vs ref 80)
and lower-is-better caps at `11/14 * ref` (raw 11 vs ref 14), with a stronger
baseline shifting the cutoff exactly. An exact dependency-DAG cut isolates the
exclusive helpers of a target theorem (`lem_priv1`, `lem_priv2` cut;
`lem_shared`, `lem_base` preserved) and filters proofs to the standard axiom
set `{propext, Classical.choice, Quot.sound}`. Trap `T01` catches the
zero-window degeneracy (`base == ref` returns no score) and rejects an
unauthorized custom axiom.

### 2. Primal-dual Woodbury ridge identity for representation surgery (C02, trap T02)

On a wide activation matrix (`d = 6` features, `n_c = 4` calibration rows,
`n_p = 1` protected row), the primal ridge solve and the dual-Gram Woodbury
solve are exactly equal over `Q` for every protection weight
`alpha in {0, 4, 36}`, and the whitened-direction Woodbury identity
`(C_p + lam I)^{-1} mu == (mu - X_p^T (X_p X_p^T / n_p + lam I)^{-1} X_p mu / n_p) / lam`
holds exactly. Protected-direction leakage is suppressed by a factor of
exactly `1149807988681/781482025` (about `1471x`) from `alpha = 0` to
`alpha = 36`. Trap `T02` shows the adversarial failure modes: the unregularized
solve leaks over `100x` more than `alpha = 36`, and a token rotation with
`cos = 2/25` (about 85 degrees) destroys `621/625` of the squared alignment.

### 3. SVD Mahalanobis geometry and the orthogonal projection bridge (C03, trap T03)

For an exact orthonormal subspace `V` with covariance
`Sigma = V^T diag(eigs) V + lam I`, the direct Mahalanobis distance
`x^T Sigma^{-1} x = 272/9` equals the SVD-Woodbury formula
`sum_r (V x)_r^2 / (eigs_r + lam) + ||x_perp||^2 / lam` exactly, and the
unit-normalized distance is invariant under `4x` scaling. A sparse,
norm-matched orthogonal control (`v = (3,4,0,0)`, `u = (-4,3,0,0)`) is exactly
orthogonal with equal norm and identical support. The Stage-5A latch projection
`P_perp = I - V^T V` is exactly idempotent with `V P_perp = 0` (zero leakage
into the protected subspace), which is the same operator shape as exclusive
self-attention reflection `T_g = I - g Pi` at `g = 1`. Trap `T03` records that
the raw (unnormalized) distance inflates exactly `16x` under `4x` scaling and
that a non-orthogonal control has inner product `24 != 0`.

### 4. Causal latent concept modeling vs the unigram wall (C04, trap T04)

On a controlled 4-context bigram world, the optimal unigram token map has an
irreducible MSE floor of exactly `4`, while two causal prefix programs
(`p_AC`, `p_BC` reading only `x_{<= t}`) achieve MSE exactly `0` with strict
suffix invariance (the output at step `t` is identical for every continuation).
The Gemma-3 270M layer-3 SAE census accounts exactly
(`8434 + 7897 + 53 = 16384` latents) and shows pair-list programs cover
`8123/16384 = 49.58%` of all latents, bridging sparse feature dictionaries to
hashed n-gram memory tables. Trap `T04` catches a future-peeking program that
reads `seq[t+1]`: identical prefixes with different futures produce different
outputs, breaking causality.

### 5. Signed-tree combinatorics (C05, trap T05)

Over a suite of 8 finite signed trees, the signed-tree homomorphism relation is
exactly reflexive and transitive across all `512` triples, strictly
non-antisymmetric (`T_pm <= T_fork <= T_pm` with different node counts), and
contains a strict antichain: `(+ -> -)` and `(- -> +)` are mutually
incomparable. A strict chain `T_plus < T_pm < T_chain3` holds, and `T_chain3`
dominates both antichain elements. Trap `T05` shows that weakening strict
extension to weak extension collapses the height-3 chain into the root, and
that dropping sign checks merges the antichain.

### 6. Dyson hierarchical spin glass and replica-symmetry breaking (C06, trap T06)

The Walsh-Hadamard matrix `H_8` diagonalizes the exact `8x8` complete-tree
Dyson block covariance: strictly positive definite with `min_eig = 1` and
`max_eig = 175/64` at `r = 3/8` (non-mean-field) and `1695/512` at `r = 7/16`
(mean-field). The `1 < rho < 2` window (`1/4 < r < 1/2`) is exact: at
`r = 3/8` the per-spin variance sum converges to `3/2` while the block-interface
factor `4r = 3/2 > 1` diverges. An exact 256-state frustrated Dyson realization
shows overlap variance `Var(q^2) = 2.2607e-01` at zero and weak field versus
`2.0123e-10` under a strong symmetry-breaking field, a `1.1234e+09x`
suppression. Trap `T06` marks the phase boundaries: at `r = 1/2` (`rho = 1`)
the per-spin variance grows linearly (`5` at `L = 10`, `10` at `L = 20`), and
at `r = 1/8` (`rho = 3 > 2`) the interface factor decays (`(4r)^8 = 1/256`),
the short-range factorization regime.

### 7. Schirokauer maps on x^3 - 2 mod 11^2 (C07, trap T07)

The Schirokauer homomorphism is exact on `f(x) = x^3 - 2` with `q = 11 > d = 3`
and `eps = lcm(10, 120) = 120`: `lambda(g1 * g2) = lambda(g1) + lambda(g2)`
(mod 11) for all tested pairs, and the trace-norm law
`3 * lam_0 == (N(gamma)^eps - 1) / q (mod q)` holds for every tested element.
The fundamental unit `alpha - 1` has norm `+1`, `lam_0 = 0`, and a nonconstant
map `lam = [0, 1, 6]`. Trap `T07` proves the rank-loss obstruction at
`q = d = 3` on the unramified `x^3 - x + 1`: `Tr(1) = 3 == 0 (mod 3)` leaves
`lam_0` unconstrained, and `lambda(2) = [1, 0, 0]` becomes completely invisible
if `lam_0` is dropped, which is exactly why production NFS-DL code guards
`q > d`.

### 8. Montgomery REDC and Pollard-Rho discrete log (C08, trap T08)

Montgomery reduction is exact on `50/50` random pairs with `R = 2^16` and odd
modulus `N = 10007`, using zero division by `N` during multiplication. A
deterministic multi-walk Pollard-Rho with a distinguished-point table
(`x & 7 == 0`) recovers the discrete logarithm `x = 317` in the order-509
subgroup mod `p = 1019` in exactly `67` steps with `7` stored points. Trap `T08`
records the failure modes: an even modulus fails `gcd(N, R) == 1`
(`gcd(10008, 65536) = 8`), and a degenerate collision with `db = 0` has
`gcd(0, 509) = 509 != 1`, so it yields no inversion.

## Provenance

Public sources only; every fetch status was logged honestly:

- FrontierRSI scoring and TheoremSmith: `https://frontier-rsi.org`,
  `https://github.com/abundant-ai/frontier-rsi`,
  `https://github.com/abundant-ai/theoremsmith`
- Surgery / WSP linear algebra (`ridge.py`, `manifold_math.py`,
  `orthogonal.py`): `https://github.com/brianbell-x/surgery`,
  `https://github.com/abundant-ai/wsp`
- Cyborg Language Models (causal prefix programs, Gemma-3 SAE census):
  `https://miv.name/clm-website/`
- Signed trees and Fraisse reverse mathematics: arXiv:2612.47880v1
- Dyson hierarchical model RSB (`1 < rho < 2` window): arXiv:2612.47081v1
- NFS-DL Schirokauer / Montgomery / Pollard-Rho operators:
  `https://github.com/CassOnMars/dsarho`
- One additional record source returned HTTP 403 on both API and HTML
  endpoints; the block was logged as-is and not bypassed or guessed.

## Reproduction

From the repo root:

```
python3 -I -B studies/surgery-woodbury-clm-rsb-schirokauer/verify_surgery_woodbury_clm_rsb_schirokauer.py
python3 -I -O -B studies/surgery-woodbury-clm-rsb-schirokauer/verify_surgery_woodbury_clm_rsb_schirokauer.py
python3 -I -B -W error studies/surgery-woodbury-clm-rsb-schirokauer/verify_surgery_woodbury_clm_rsb_schirokauer.py
```

Or from inside this folder: `python3 -I -B verify_surgery_woodbury_clm_rsb_schirokauer.py`.
Each run rewrites `results.json` beside the script and prints the same JSON to
stdout. Expected outcome: exit code 0, empty stderr, `8/8` checks passed,
`8/8` traps caught, and byte-identical stdout across all three modes.

## Verification receipts

- 3-mode run (`-I -B`, `-I -O -B`, `-I -B -W error`): all exit 0, stderr
  `0 B` each, stdout byte-identical.
- stdout SHA-256 (all 3 modes, and when invoked from the repo root):
  `36e5916199743c13f4670bd735700a298dce704d05fc49e420dc955b73a1f6a6`
- Checks: `8/8 PASS` (`C01`..`C08`); traps: `8/8 CAUGHT` (`T01`..`T08`);
  `R_core = 1`, `R_trap = 1`.
- Payload SHA-256 (canonical JSON before the self-hash field):
  `7ebe0ab24cf51ec98d185b09e9272c4fb4895460cbd4b7f92782b3634ce8296c`.
- AST scan of the verifier: `0` `ast.Assert` nodes, `0` float literals,
  `0` `float()` calls; imports stdlib-only (`fractions`, `hashlib`, `json`,
  `os`, `sys`).
- Hygiene: no host paths, no internal identifiers, no binary weights, ASCII
  only (no em or en dashes) in all committed files.
