# Tree resolvents, latent-concept gauge breaking, spectral surgery, and SwiGLU fan-in bounds

This study holds a standalone Lean 4.37.1 module with zero external imports (`TreeResolventLcmSurgerySwigluCore.lean`, 65 public theorems), an axiom checker (`check_axioms.lean`), and an independent zero-float Python verifier (`verify_tree_resolvent_lcm_surgery_swiglu.py`).

It proves exact algebraic identities, rational counterexamples, and discrete order bounds across four representation and editing operators: tree-metric correlation resolvents, latent-concept shear-gauge selection, spectral gradient writes and ridge surgery, and probability-simplex principal component error.

## Scope and proven results

**Tree-metric resolvents, Hankel defect, and spectral counterexamples.** On any finite tree `T` with edge parameter `t`, the correlation matrix `M(u, v) = t^{dist(u, v)}` has exact local graph inverse `(1 - t^2) M^{-1} = I + t^2 (D_T - I) - t A_T`. This is proved symbolically for all trees and verified on an irregular 7-node tree.

On a regular `s`-ary tree of depth `h` with any distance profile `f(d)`, changing into the tree-Haar basis splits the full correlation block `A^{sc}` from the zero-mean subtree block `A^{(h)}` by a universal Hankel shift `D_s H_f^{(h)} D_s`, where `(H_f)_{l, m} = f(l + m)`.

For exponential decay `f(d) = t^d`, the conjugated `s`-ary block has exact tridiagonal inverse and determinant `(1 - t^2)^h`. This is proved symbolically for all integers `s` and `t` at depths `h = 1, 2` and verified over `h = 1..4` and `s = 2..5`. The critical transition satisfies `s t^2 = q^2`.

On the star graph `K_{1, s}` with `f(0) = 1`, `f(1) = a`, `f(2) = b`, positivity requires `1 + (s - 1) b - s a^2 >= 0`. This fails at `s = 2, f = [1, 4/5, 1/5]` with determinant `-2/25`, and for every Gaussian ternary kernel `f(d) = r^{d^2}` with `1/2 < r^2 < 1` (`r = 4/5` gives `-63/625`).

A strictly positive-definite profile `f = [1, 7/10, 12/25, 13/100, 1/10]` breaks single-index eigenvalue interlacing between `A^{sc}` and `A^{(2)}` (`lambda_3^{sc} > 1/10 > lambda_2^{(2)}`), driven by a `2x2` Hankel minor of `-1/100`.

**Latent-concept shear-gauge breaking, unique PMI selection, and Haar diagonalization.** Uncompressed probability-table factorization `W C^T = L` is invariant under every invertible shear `B` and every rank-one column shift `delta`. Compressing to a rank-`d` subspace `M` breaks shift invariance by the exact orthogonal leak `<p_w, (I - Pi_M) delta>`.

A universal Pythagorean identity shows that over any finite set of projected context vectors, the sample mean (zero-centered pointwise mutual information) uniquely minimizes squared compression error. An exact witness records squared error `66` under shear and lowers distortion from `58` (unshifted) or `88` (shifted) to `10` at the mean.

On a depth-3 binary concept tree with arbitrary nonnegative branch weights `(w_0, w_1, w_2, w_3)`, the 8 orthogonal tree-Haar vectors diagonalize the covariance matrix symbolically with monotone eigenvalues. At `(2, 3, 5, 7)` the spectrum is `[45, 29, 17, 17, 7, 7, 7, 7]`.

Every orthogonal matrix in `O(2)` incurs at least `(a - 1/a)^2 / 2` squared error against `diag(a, 1/a)`, yielding exact floor `5/4` at `a = 2`.

**Spectral writes, ridge surgery, and SwiGLU fan-in ceiling.** The symmetrized rank-two causal update `A(g, h) = (g h^T + h g^T) / 2` has determinant `-(g_1 h_2 - g_2 h_1)^2 <= 0`, so every linearly independent pair `(g, h)` yields one positive and one negative eigenvalue. Adding a signed penalty to an orthogonal Procrustes objective drives its global minimum to a negative residual (`d* = -3/10`, loss `-27/400`).

Two non-commuting symmetric matrices cannot be jointly diagonalized by `O(2)`, leaving a Frobenius floor of `1/2`, whereas `GL(2)` whitening resolves the commutator to zero (`diag(20, 5)` and `diag(120, 5)`). For ridge-protected edits, the primal and dual Woodbury updates agree identically on a universal `2x2` law and a 4D witness.

In the large-penalty Tikhonov limit, ridge surgery recovers exact orthogonal projection onto the protected nullspace. In a two-layer edit where layer 1 commutes cleanly (`leak = 0`), a non-commuting layer 2 still incurs `leak = 1` unless key-lock annihilation holds.

For a SwiGLU unit-step gate `phi_delta(z) = SiLU(z) - SiLU(z - delta)`, exact point symmetry `phi_delta(z) + phi_delta(delta - z) = delta` holds everywhere. A zero-float 16-term alternating Taylor bracket certifies `10959/10000 < phi_1(29/10) < 10960/10000`.

That bound proves an `m`-input AND gate built from SwiGLU step blocks has exact fan-in ceiling `m_max = 6`: it avoids false positives for all `1 <= m <= 6` and fires falsely on `m - 1` active inputs for every `m >= 7`. By contrast, ReLU step blocks stay in `[0, delta]` for every fan-in, and a literal threshold `-3/2` fails at step width `delta = 2`.

**Probability-simplex PCA support singularity.** For probability distributions `p = ((N - k)/N, k/N, 0)` and `q = ((N - k)/N, 0, k/N)` on the 3-simplex, `p` places mass `k/N` where `q` has zero support, causing infinite Kullback-Leibler divergence. Meanwhile squared `L2` error `2 k^2 / N^2` falls below `1 / (2 M^2)` for `N > 2 k M`, and the ratio `L1 / L2^2 = N / k` grows without bound.

## Limits

All formalized results are finite algebraic identities, integer and rational witnesses, or discrete order bounds proved in Lean 4.37.1 (`Init` only). Continuous stochastic optimization, empirical language-model training, and floating-point GPU kernels remain outside this formalization.

## Verification

Run from this directory with Lean 4.37.1 and Python 3:

```bash
sha256sum -c SHA256SUMS.txt
lean -DwarningAsError=true -M 2048 -j 1 -o /tmp/TreeResolventLcmSurgerySwigluCore.olean TreeResolventLcmSurgerySwigluCore.lean
LEAN_PATH=/tmp leanchecker --fresh TreeResolventLcmSurgerySwigluCore
LEAN_PATH=/tmp lean -DwarningAsError=true -M 2048 -j 1 check_axioms.lean
python3 -I -B verify_tree_resolvent_lcm_surgery_swiglu.py
python3 -I -O -B verify_tree_resolvent_lcm_surgery_swiglu.py
python3 -I -B -W error verify_tree_resolvent_lcm_surgery_swiglu.py
```

The Lean module compiles with zero warnings, passes `leanchecker --fresh`, and places all `65/65` public theorems inside standard axioms (`8` zero-axiom, `8` `[propext]`, `4` `[propext, Classical.choice]`, `45` `[propext, Classical.choice, Quot.sound]`, zero `sorryAx`/`ofReduceBool`/`native_decide`).

Uncached transitive axiom auditing checks `426` roots (`2,722` exact nodes, `2,814` hardened nodes) with `0` policy violations, `0` cache underreports, and `0` kernel closure extras.

The zero-float, zero-assert Python verifier produces identical stdout across all three invocation modes (`stdout_sha256=7e93f16b5630ba88289e2e8ceb6647474417f8cb8d2d237dadb74944283dd3d2`, `payload_sha256=ab45e78b57bc186a5721af14e3c82ba8bd85a7bdc3b988ba00e4e1ad837dcd00`).
