# WeftLoom104: Cyclotomic SSM Fiber Bounds

A pure-`Init` Lean 4 formalization of four universal bound families arising in the
analysis of state-space models with cyclotomic transition structure and fiber-collision
capacity limits. The development uses zero Mathlib, zero Std, and zero
`sorry`/`admit`/`axiom`/`native_decide`. Only `import Init` is used.

## Contents

- `lean/WeftLoom104CyclotomicSsmFiberCore.lean`: 41 public theorems across four units
- `lean/check_axioms.lean`: `#print axioms` audit for all 41 public theorems
- `verify_weftloom104_cyclotomic_ssm_fiber.py`: independent exact-arithmetic Python verifier
- `lean-toolchain`: pins `leanprover/lean4:v4.37.1`
- `SHA256SUMS.txt`: checksums for all files

## U1: Cyclotomic Companion-Matrix Order Identities

Exact integer 2x2 companion matrices of orders 3, 4, and 6 are formalized with their
characteristic properties. Universal theorems cover matrix multiplication associativity,
identity laws, trace linearity, and trace scaling for all integer 2x2 matrices.

Concrete results include: the Phi3 matrix `[[0,-1],[1,-1]]` has exact order 3; the Phi4
matrix `[[0,-1],[1,0]]` has exact order 4; the Phi6 matrix `[[0,-1],[1,1]]` has exact
order 6 with `phi6^3 = -I`. All concrete power identities are verified by `decide`.

## U2: Commuting-SSM Abelianization Wall

A universal theorem states that any map preserving multiplication into a commutative
target satisfies `phi(a*b) = phi(b*a)`. The symmetric group S3 is faithfully realized
in `GL(2,Z)` via matrices `R = [[0,-1],[1,-1]]` (order 3) and `S = [[0,1],[1,0]]`
(order 2), with `RS != SR` and `SRS = R^2`. The six group elements are verified distinct.

## U3: Fiber-Collision Capacity

For any map `f : X -> Y` and decoder `g : Y -> X`, if all elements of a nodup list `S`
map to the same `y0` under `f`, then at most one element of `S` can satisfy
`g(f(x)) = x`. The cleared-denominator accuracy bound `m * correct <= m` follows
directly, giving exact fraction at most `1/m`.

## U4: 1D Affine Recurrence

Affine maps `(a, c) : x -> a*x + c` over `Int` are formalized with composition
`(a2,c2) o (a1,c1) = (a2*a1, a2*c1 + c2)`. Universal associativity, identity laws, and
the exact closed form `(a-1)*x_n = (a-1)*a^n*x0 + (a^n-1)*c` are proved for all
`n : Nat` and all `a, c, x0 : Int`.

## Verification

Build the Lean file:

```bash
lean -DwarningAsError=true -M 2048 -j 1 -o Build/WeftLoom104CyclotomicSsmFiberCore.olean \
  lean/WeftLoom104CyclotomicSsmFiberCore.lean
```

Audit the axioms of all 41 public theorems (only standard kernel axioms
`propext`, `Classical.choice`, `Quot.sound` appear, or none):

```bash
lean -M 2048 -j 1 lean/check_axioms.lean
```

Run the independent Python verifier (exact `int`/`Fraction`, zero floats, zero bare
asserts, passes under `-I -B`, `-I -O -B`, and `-I -B -W error` with byte-identical
output):

```bash
python3 -I -B verify_weftloom104_cyclotomic_ssm_fiber.py
```

## Theorem Count

41 public theorems (counted by `grep -cE '^\s*(theorem|lemma)\b'` on the Lean source).
