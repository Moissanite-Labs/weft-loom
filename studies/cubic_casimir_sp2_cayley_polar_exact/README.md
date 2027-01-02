# Exact Gaussian-Rational Cubic-Casimir Cayley Determinant Law and the `Sp(2) = U(2, H) ~= SO(5) subset SU(4)` Study

Status: exact finite certificate study. Every claim below is verified by `verify_cubic_casimir_sp2_cayley.py`, a pure-stdlib Python program that computes over the Gaussian rationals `Q(i)` using `Fraction`/`int` arithmetic only: zero float literals, zero `float()` calls, zero bare `assert` statements, zero third-party imports. All 8 core checks (`C01..C08`) pass and all 8 adversarial traps (`T01..T08`) fire.

## 1. Universal Cubic-Casimir Cayley Determinant Law and the Sharp `n = 5` Quintic Wall (`C01`, `C07`, `T01`, `T06`, `T07`)

For a traceless Hermitian matrix `H` of size `n`, define the Cayley maps
`Cayley_+(iH/2) = (I + iH/2)(I - iH/2)^{-1}` and `Cayley_-(iH/2) = (I - iH/2)(I + iH/2)^{-1} = Cayley_+^dag`.
With elementary symmetric polynomials `e_k` of `H` and `P = 1 - e_2/4 + e_4/16`, the exact identity

```
det(Cayley_+(iH/2)) = (P - i*e_3/8) / (P + i*e_3/8)
```

holds for `n = 2, 3, 4` over exact `Q(i)` test matrices:

- `n = 2`: `det = 1` identically (verified on 4/4 exact `SU(2)` samples).
- `n = 3, 4`: `det = 1` if and only if `e_3 = tr(H^3)/3 = 0` (verified on 5/5 `SU(3)` and 6/6 `SU(4)` samples, including the exact double-angle phase law `Im(det)/Re(det) = -2t/(1 - t^2)` with `t = e_3/(8P)`).
- Sign duality: `det(Cayley_-) = conj(det(Cayley_+))`, strictly distinct when `e_3 != 0` (`T07`).

Sharp `n = 5` breakdown (`T01`): the witness `H_5 = diag(8, 7, -1, -5, -9)` has `tr = 0` and `e_3 = 0`, yet `e_5 = -2520 != 0`, and the determinant law fails exactly:

```
det(Cayley_+(iH_5/2)) = 317185/444193 - (310968/444193) i  !=  1
```

so the cubic-Casimir law is walled at `n = 5` by the quintic invariant.

Three-way unification (`C07`): the `SU(3)` Gell-Mann symmetric tensor `d_{abc}` (rationalized `lambda_8`), the `SU(4)` Cayley phase, and the `Sp(2)` vanishing locus are one law: `e_3 = (2/3) sum d_{abc} h_a h_b h_c = tr(H^3)/3`, the `SU(4)` determinant is the double-angle phase of `t = e_3/(8P)`, and `Sp(2)` is exactly the `e_3 = 0` locus.

Invertibility (`C07`, `T06`): for Hermitian `H`, `||(I +/- iH/2) v||^2 = ||v||^2 + ||H v||^2/4 >= ||v||^2 > 0`, so the Cayley denominator is always invertible (exact Pythagorean identity verified). The non-Hermitian trap `H_bad = 2i*I_4` makes `I + i*H_bad/2 = 0` singular and the Cayley map undefined, confirming Hermiticity is load-bearing.

## 2. 10-Generator `Sp(2)` + 5D Clifford Coset and the Cartan Isomorphism `sp(2) ~= so(5)` (`C02`, `C03`, `T02`, `T03`)

Explicit Gaussian-integer basis: 10 Hermitian generators `T_a` of `i*sp(2)` (satisfying `T^T J + J T = 0`) plus 5 Hermitian coset generators `S_a` of `i*m` (satisfying `S^T J - J S = 0`), with exact orthogonality `tr(E_a E_b) = 4 delta_ab` over all 15 elements.

- Every `H in i*sp(2)` tested (8/8 dense integer combinations) has symmetric spectrum, `e_1 = e_3 = 0`, exact `det(Cayley_+(iH/2)) = det(Cayley_-(iH/2)) = 1`, `U^dag U = I_4`, and `U^T J U = J`, all with zero `matrix_exp` and zero renormalization.
- The 5D coset `i*m` forms an exact Clifford algebra: `{S_a, S_b} = 2 delta_ab I_4` (25/25 anticommutators exact).
- Clifford-Symplectic Cubic Collapse: for every `A in i*sp(2)`, `B in i*m`, `B^2 = (tr(B^2)/4) I_4`, `e_3(A) = e_3(B) = tr(A B^2) = 0`, and exactly `e_3(A + B) = tr(A^2 B)`. Witness: `T_1 + T_4 + S_3 = diag(3, -1, -1, -1)` gives `e_3 = 8` and `det = 1113/1625 - (1184/1625) i != 1` (`T02`). Pure `S_1` preserves `det = 1` yet violates `U^T J U = J` and its bracket exits `m` into `sp(2)` (`T03`).
- Cartan symmetric-space closure: `[sp(2), sp(2)] subset sp(2)` (100/100), `[sp(2), m] subset m` (50/50), `[m, m] subset sp(2)` (25/25).
- Cartan isomorphism `sp(2) ~= so(5)`: the representation `rho(X)(W) = X W + W X^T` on `Lambda^2_0(C^4)` with basis `E_a = J S_a` maps all 10 generators to real skew-symmetric `5x5` matrices, image rank exactly 10, and all 100/100 Lie brackets satisfy `[M(X_a), M(X_b)] = M([X_a, X_b])`.

## 3. Parameter Budget, Multiplicative Polar `Q*P`, Butterfly Mixing, and Quaternionic `U(2, H) <= SO(8)` (`C04..C06`, `C08`, `T04`, `T05`, `T08`)

- Parameter budget (`C04`): a `d = 512` `Sp(2)` Cayley layer (64 blocks of 8 real = 4 complex dims) uses 640 Lie + 64 scale = 704 params = 2.75 KiB FP32, an exact 1/3 Lie-parameter cut vs `SU(4)` (1024 params, 4.00 KiB) and `747.6x` smaller than the SwiGLU baseline (526,336 params, 2056 KiB; exact ratio 8224/11).
- Multiplicative polar (`C05`, `T04`): for exact `Q in Sp(2)` and SPD `P = I_4 + V V^H` (rank 1 and rank 2 cases), `M = Q*P` satisfies `M^dag M = P^2` exactly, the Sylvester determinant law `det(QP) = det(P) = det(I_r + V^dag V) > 1` (exact values 8 and 28), and norm monotonicity `||M x||^2 = ||P x||^2 >= ||x||^2`. The additive variant collapses: `det(-I_4 + V V^H) = 0` exactly (`T04`).
- Butterfly mixing (`C06`, `T05`): stacking 10 unpermuted block-diagonal 8D layers traps every coordinate in its own 8-coordinate block (reach `[8]`, 64 disconnected components). A radix-8 stride-8 butterfly permutation reaches `[8, 64, 512]` coordinates in 3 layers (2 hops, full all-pairs mixing of all 512 coords), and a binary hypercube permutation reaches `[1, 2, 4, 8, 16, 32, 64]` blocks in exactly 6 hops.
- Quaternionic embedding (`C08`, `T08`): the real `8x8` embedding `a + bi -> [[a, -b], [b, a]]` maps `Sp(2) = U(2, H)` into `SO(8)`; all 5 dense `Sp(2)` Cayley probes are orthogonal with `det = 1` and preserve all three complex structures `Omega_I, Omega_J, Omega_K` (exact Hamilton algebra `Omega_I^2 = Omega_J^2 = Omega_K^2 = Omega_I Omega_J Omega_K = -I_8`, plus an exact mod-263 residue-number-system check, 5/5). Coset elements preserve `Omega_I` yet break `Omega_J` and `Omega_K` (`T08`).

## Reproduction

```bash
cd studies/cubic_casimir_sp2_cayley_polar_exact
python3 -I -B verify_cubic_casimir_sp2_cayley.py
python3 -I -O -B verify_cubic_casimir_sp2_cayley.py
python3 -I -B -W error verify_cubic_casimir_sp2_cayley.py
```

Each mode exits 0 with empty stderr, prints `CHECKS: 8/8 PASS | TRAPS: 8/8 FIRED`, regenerates `results.json` in place, and produces byte-identical stdout across all three modes.

3-mode stdout SHA-256 (identical for all three modes):

```
e316972bd129fa5ddfd48adad721f983a62dc6eec5c01c2b42a3466a51650c14
```

Artifact SHA-256:

```
0ddba20a8abcaf4baf16783f5b9969c860b7fd7f15ed3f421c61d9c4fa61f7a8  verify_cubic_casimir_sp2_cayley.py
130ccf9ef3cd23a3ad9ba61df6b6d8b1d2d86e8eaf68dd5b36e1f9b8e920384a  results.json
```

## Contents

- `verify_cubic_casimir_sp2_cayley.py`: pure-stdlib exact `Q(i)` verifier, checks `C01..C08` and traps `T01..T08`
- `results.json`: canonical exact-rational results payload generated by the verifier
- `README.md`: this summary

## Limits

All certificates are finite exact computations over `Q(i)` on the stated witnesses; they verify the identities on those instances and the stated structural closures (basis orthogonality, bracket tables, Clifford anticommutators) exhaustively over the given finite generator sets. The `n = 2, 3, 4` determinant law is verified on the exact test families listed, and the `n = 5` counterexample is a single sharp witness, not a classification of all `n >= 5` failures. Parameter and mixing counts are exact combinatorial accounts for the stated `d = 512` block template, not trained-model measurements.

## Disclosure

This record was drafted and run with AI assistance under human direction. Posted via an automated research workflow on behalf of ahrazzle.
