# Conditioning, Hadamard parity, and metric obstructions in residual and attention operators

This study holds a standalone Lean 4.37.1 module with zero external imports (`PcCesaroAttnResPhaseCore.lean`, 125 public theorems), an axiom checker (`check_axioms.lean`), and an independent zero-float Python verifier (`verify_pc_cesaro_attnres_phase.py`).

It proves exact algebraic identities and rational order inequalities covering predictive-coding residual graphs, Sylvester Hadamard parity and multipole cumulants, binary32 rotary phase drift, and clean-room metric calibration and dispersion bounds.

## Scope and proven results

**Predictive-coding conservation and skip-graph lower bounds.** Let `D` be a unit lower-triangular depth-`L` layer-incidence operator with inverse `D^{-1}`, gain `G = D^{-1}(L - 1, 0)`, and whitened Hessian `H_tilde = D_tilde^T D_tilde` under any positive diagonal precision gauge `sigma`.

Diagonal gauge conjugation preserves matrix inversion and leaves `(H_tilde)_{L-1, L-1} = 1`, forcing `kappa(H_tilde) * (sigma_{L-1} / sigma_0)^2 >= G^2` for every depth `L >= 1` and every positive gauge. On a uniform serial chain with edge gain `g`, the closed-form inverse `D^{-1}(i, j) = g^{i - j}` yields `kappa(H_tilde) * (sigma_{L-1} / sigma_0)^2 >= (g^{L - 1})^2`.

For every positive unit-row-sum equilibrated directed acyclic graph (`D * 1 = e_0`), the all-ones vector gives `||D * 1||_2^2 / ||1||_2^2 = 1 / L` while `H_{0,0} >= 1`. That proves `kappa(H) >= H_{0,0} * L >= L` universally across all equilibrated skip topologies, so no positive equilibrated skip graph can lower heavy-ball iteration complexity below `Omega(sqrt(L))`.

On the equilibrated serial chain, the linear ramp `v_i = i + 1` satisfies `||D v||_2^2 = L` and `6 * ||v||_2^2 = L * (L + 1) * (2L + 1)`. This forces `lambda_min <= 6 / ((L + 1) * (2L + 1))` and `kappa >= (L + 1) * (2L + 1) / 6`, with exact bounds `15/2`, `51/2`, `187/2`, and `715/2` at `L = 4, 8, 16, 32`.

**Exact Cesaro inverse, discrete Hardy bound, and golden-ratio cliff.** For the equilibrated complete averaging (discrete Cesaro) graph `D(i, j) = delta_{ij} - (1 / i) * 1_{j < i}`, the exact two-sided inverse has entries `D^{-1}(i, i) = 1`, `D^{-1}(i, 0) = 1`, and `D^{-1}(i, j) = 1 / (j + 1)` for `1 <= j < i`, proved for every depth `L`.

An elementary proof of discrete Hardy's inequality gives `||C x||_2^2 <= 4 * ||x||_2^2` and `||D x||_2^2 <= 9 * ||x||_2^2` for all `L` and all rational vectors `x`, bounding `lambda_max <= 9` independent of `L`. Combined with the inverse Frobenius bound `||D^{-1}||_F^2 < (97 / 36) * L`, the condition number satisfies `L <= kappa(H_Cesaro(L)) < (97 / 4) * L = 24.25 * L`.

On two-path residual blocks with gain `rho + rho^2`, contractivity holds if and only if `(2 * rho + 1)^2 < 5` (below the reciprocal golden ratio). Rational witnesses `rho = 3/5` (`24/25 < 1`) and `rho = 31/50` (`2511/2500 > 1`) bracket the transition, and `rho = 1` gives 28-block amplification `(1 + 1)^28 = 268435456`.

**Sylvester `H_64` parity subgroups, multipole collapse, and binary32 phase drift.** Plain Sylvester `H_64 = H_8 tensor H_8` matches 6-bit popcount parity on all 4,096 entries and places all 512 length-8 column chunks in the even-parity `E_8` shell.

Right sign multiplication `H_64 * S` preserves all 512 even chunks for every sign assignment (`2^64` vectors). Left multiplication `S * H_64` preserves all 512 chunks if and only if `S` lies in the even-8-block subgroup `(Z_2^7)^8` of order `2^56` (index `256`); any single odd-parity block breaks all 64 columns in that block (`512` to `448`).

On an antipodal key-value block `{(+u, +w), (-u, -w)}` in `R^D` with `||u||_2^2 = D` and `s^2 = 1 / D`, both block means vanish (`k_bar = v_bar = 0`) while the first-order key-value covariance recovers `w`. For aligned query `q = u`, the exact second cumulant is `D / 2` while the isotropic trace surrogate gives `1 / 2`, an exact `D`-fold underestimation (`64x` to `512x`).

For any orthogonal query `q_perp` with `q_perp . u = 0` and `||q_perp||_2^2 = D`, the exact second cumulant is `0` while the isotropic surrogate injects a `+1/2` phantom log-weight boost.

In IEEE-754 binary32 arithmetic (24 significand bits), indexing rotary phase by token count at `tok = 1,000,000` (`2^19 <= 1,000,000 < 2^20`) consumes 20 integer bits. That leaves 4 fractional bits and an exact angle step of `1/16` radian (`0.0625` rad), doubling with each power-of-two context octave.

**Clean-room relative-error cliffs, calibration mismatch, and spherical dispersion.** When a mean relative distance error keeps zero-distance pairs (`d_0 = 0`) with denominator floor `eps > 0`, a single perturbation `delta >= n * eps` on one zero-distance pair drives mean error to at least `1` and collapses clipped preservation `max(0, 1 - RD)` to `0` (`n = 1000`, `eps = 10^{-12}`, `delta = 10^{-9}`).

Fitting a scalar distance gauge by unweighted `L2` least squares while scoring relative `L1` distortion creates unbounded separation. On calibration `[(100, 100), 4*(1, 10)]` evaluated on `[(100, 100), 9*(1, 10)]`, `alpha_L2 = 251/260` yields error `20259/2600 > 7` (preservation `0`), while `alpha_rel = 1/10` yields error `9/100` (preservation `91/100`).

For the parametric family `[(M^2, M^2), 4*(1, M)]` (`M >= 5`), `alpha_rel = 1/M` stays below `1/10` while `alpha_L2` drives relative error above `9*(M - 2)/20 > 1` without bound.

Spherical resultant dispersion `1 - ||(1 / K) * sum u_k||_2^2` gives `K` mutually orthogonal unit vectors the floor `(K - 1) / K` (`1/2 < 2/3 < 3/4 < 7/8`), making scores incomparable across differing `K`. Every zero-centroid configuration saturates at `1`, leaving a 1D antipodal pair (cosine `-1`) indistinguishable from a 3D regular tetrahedron (cosine `-1/3`).

## Limits

All formalized statements are finite algebraic or exact rational order theorems proved in Lean 4.37.1 (`Init` only). Continuous differential equations, floating-point GPU shader execution, and empirical neural training runs remain outside the formalization.

## Verification

Run from this directory with Lean 4.37.1 and Python 3:

```bash
sha256sum -c SHA256SUMS.txt
lean -DwarningAsError=true -M 2048 -j 1 -o /tmp/PcCesaroAttnResPhaseCore.olean PcCesaroAttnResPhaseCore.lean
LEAN_PATH=/tmp leanchecker --fresh PcCesaroAttnResPhaseCore
LEAN_PATH=/tmp lean -DwarningAsError=true -M 2048 -j 1 check_axioms.lean
python3 -I -B verify_pc_cesaro_attnres_phase.py
python3 -I -O -B verify_pc_cesaro_attnres_phase.py
python3 -I -B -W error verify_pc_cesaro_attnres_phase.py
```

The Lean module compiles with zero warnings, passes `leanchecker --fresh`, and places all `125/125` theorems inside standard axioms (`5` zero-axiom, `15` `[propext]`, `7` `[propext, Classical.choice]`, `98` `[propext, Classical.choice, Quot.sound]`, zero `sorryAx`/`ofReduceBool`/`native_decide`).

Uncached transitive axiom auditing checks `625` roots (`3,110` exact nodes, `3,216` hardened nodes) with `0` policy violations, `0` cache underreports, and `0` kernel closure extras. The zero-float, zero-assert Python verifier produces identical stdout across all three invocation modes (`REPORT_SHA256=9c7b2a166704397dd75fc7adcac950afdd4ccde64d67c1151cd99c6844dd4d40`).
