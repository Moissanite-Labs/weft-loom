# Guided nanoGPT Spectral Dichotomy: Exact Lean 4 Core

This study packages a standalone Lean 4.37.1 proof file with 100 public
theorems (`import Init` only, no Mathlib, no Std) together with an exact
Python standard-library verifier.

Together they certify four units of exact algebra: an orthogonal
idempotent spectral dichotomy for 2x2 integer matrices, a
cleared-denominator uniform quantization grid, Newton-Schulz and
Polar-Express polynomial identities, and end-to-end cost accounting with
a guided-reasoning noise floor.

## Contents

- `lean/GuidedNanoGptSpectralDichotomyCore.lean`: 100 public theorems,
  Lean 4.37.1 `Init` prelude only, zero `sorry`, zero `admit`, zero custom
  axioms, zero `native_decide`, zero `set_option`.

- `lean/check_axioms.lean`: runs `#print axioms` on all 100 public theorems.

- `lean/lean-toolchain`: pins `leanprover/lean4:v4.37.1`.

- `verify_guided_nanogpt_spectral_dichotomy.py`: exact `int` and
  `fractions.Fraction` verifier, 60 checks including 12 mutation traps,
  zero floats, zero bare `assert` statements.

- `SHA256SUMS.txt`: SHA-256 checksums for the five files listed above.

## Unit 1: orthogonal idempotent spectral dichotomy

For all 2x2 integer matrices `A` and `S` with `A*A = A`, `S*S = S`,
`A*S = 0` and `S*A = 0`, the difference `T = A - S` satisfies
`T*T = A + S` and `T*T*T = T`.

For every natural `k` the powers collapse: `T^(2k+1) = T` and
`T^(2k+2) = A + S`. The sum `A + S` is idempotent, the complement
`1 - A - S` is idempotent, and the two annihilate each other.

Traces of odd and even powers are exactly `tr A - tr S` and
`tr A + tr S`, so the spectral radius stays bounded by 1.

Sharp counterexamples show orthogonality is necessary. Explicit
non-commuting idempotents violate the tripotent law. One non-commuting
pair drifts exponentially (`T^(k+1) = 2^k T`); another stays bounded
(`T^k = [[1,k],[0,1]]`).

A nilpotent matrix has nonzero kernel-image intersection, while every
idempotent splits `ker(P) cap im(P) = {0}` universally over all `P` and
all vectors.

## Unit 2: exact cleared-denominator quantization grid

The uniform `K`-level grid on `[-100, 100]` with step `200/(K-1)` is
cleared by `2*(K-1)` to the integer grid
`grid K j = 400*j - 200*(K-1)`.

Proved for all integers `K`, `j`, `a`: constant step 400, midpoint
reversal `grid K (K-1-j) = -grid K j`, and exact endpoints
`grid K 0 = -200*(K-1)`, `grid K (K-1) = 200*(K-1)`.

Grid membership is invariant under affine rescaling
`x ↦ a*x + 200*(a-1)*(K-1)` and under negation.

The rounding ceiling is sharp: every cleared value lies within 200 of
some grid point, and 199 does not suffice (witness at `K = 2`,
`y = -400`).

## Unit 3: Newton-Schulz and Polar-Express polynomials

The degree-3 Newton-Schulz polynomial `p_NS(x) = (3x - x^3)/2` is
formalized in cleared form `ns2(x) = 3x - x^3 = 2*p_NS(x)`.

Proved for all integers: fixed points at `0`, `1`, `-1`, odd symmetry,
and the quadratic convergence identity `2 - ns2(x) = (1-x)^2*(2+x)`
together with its cleared `D`-grid form.

On the cleared grid, monotone ascent `p_NS(x/D) >= x/D` holds for
`0 <= x <= D`, with the convergence bound
`0 <= 1 - p_NS <= (3/2)*(1-x/D)^2` and derivative nonnegativity on
`[-1,1]`.

The Polar-Express polynomial is formalized as `pe2000(x) = 2000*p_PE(x)`.
Its value at 1 is exactly `1402/2000`, the fixed-point defect is exactly
`-299/1000`, and `1` is not a fixed point, unlike Newton-Schulz.

## Unit 4: cost accounting and noise floor

With fixed encode/decode overheads `E`, `D` and per-unit costs `e`, `c`,
`d` against baseline `b` over `N` units, the savings identity
`base - guided = N*(b-c-e-d) - (E+D)` holds for all parameters.

This gives the break-even crossover `guided < base` iff
`E + D < N*(b-c-e-d)`, plus horizon monotonicity and existence of a
break-even horizon for any positive net saving.

A concrete witness shows omitting encode and decode costs flips the sign
of the speedup: full-cost accounting loses while compute-only accounting
wins.

The mean-field noise floor is formalized in cleared form. At full hint
fraction the overlap is 1, the coupling is 0, and the noise floor equals
`alpha` exactly (cross-multiplied form `Vnum*D = alpha*Vden`).

The noise floor stays strictly positive for `alpha > 0` and is monotone
in the hint fraction, so no amount of hinting achieves zero error.

## Verification

Compiled and checked with Lean 4.37.1 under `-DwarningAsError=true`
(exit 0, zero warnings), `leanchecker --fresh` (exit 0), and an uncached
transitive axiom audit reporting
`policy_violations=0 cache_underreports=0 kernel_closure_extras=0`.

All 100 public theorems passed `#print axioms`: 24 depend on no axioms,
14 depend only on `propext`, and 62 depend only on the standard axioms
`propext`, `Classical.choice`, `Quot.sound`.

```bash
lean -DwarningAsError=true -M 2048 -j 1 -o GuidedNanoGptSpectralDichotomyCore.olean GuidedNanoGptSpectralDichotomyCore.lean
LEAN_PATH=. leanchecker --fresh GuidedNanoGptSpectralDichotomyCore
LEAN_PATH=. lean -M 2048 -j 1 check_axioms.lean
```

The Python verifier was run in three isolated modes with byte-identical
stdout (4878 bytes, empty stderr):

```bash
python3 -I -B verify_guided_nanogpt_spectral_dichotomy.py
python3 -I -O -B verify_guided_nanogpt_spectral_dichotomy.py
python3 -I -B -W error verify_guided_nanogpt_spectral_dichotomy.py
```

Output SHA-256 across all three modes:
`1209a20c49155a52fb9cce5feaa31fff650a03bbc2b8786742ae2b73fd3e5968`.
All 60 checks passed, and all 12 mutation traps were refuted.

## Scope limits

The matrix laws are proved for 2x2 matrices over the integers; the
orthogonal idempotent dichotomy is stated for `Mat2` only, not for
general `n x n` matrices or other rings.

The quantization grid is cleared-denominator integer algebra; no
floating-point rounding is modeled.

The Newton-Schulz ascent and convergence bounds are proved on cleared
integer grids `x/D` with `0 <= x <= D`, which covers exactly the
rational points of `[0,1]` with denominator `D`.

The cost model is linear in the unit count `N` with fixed overheads; the
noise-floor laws are exact cleared-denominator identities of the
mean-field formulas, not a proof of the underlying statistical model.
