# Exact-operator convergence study: SNO-BodyWash complement identity, exact-DFT packing, SF-basis combinators, and descent/cap-game invariants

This study packages a single pure-stdlib, zero-float Python oracle
(`verify_sno_bodywash_dft_sfbasis_descent.py`) that verifies exact rational and
integer claims across six exact-operator findings. Every quantity is computed
with `int` and `Fraction` arithmetic only: no float literals, no `float()`
calls, no `math` import, no bare `assert`, and no third-party dependencies.
The verifier runs fully standalone from the repo root or from this folder and
writes `results.json` next to itself.

## Findings

### 1. SNO `LGDisc_v1` x BodyWash cross-Gram complement identity

Checks `C06`, `C07`; traps `T06`, `T08`.

On a disjoint calibration/evaluation split, the exact rational SNO formal
metrics v1 evaluate to `alpha_F = 2`, `PSE_v1 = 23/800`, `PS_v1 = 777/800`,
local geodesic distortion `LGD_v1(r = 4) = 1/40`, and multiplicative
`SO_v1 = 6993/10000`. The gradient-discordance metric obeys the exact variance
identity `LGDisc_v1 == (1/(2K^2)) * sum_{a,b} ||u_a - u_b||^2` (equivalently
`1 - ||u_bar||^2`), verified on aligned (`0`), orthogonal (`1/2`), opposing
(`1`), and `K = 3` (`296/585`) unit-vector configurations.

The headline result is the exact complement identity: for every conflicting
unit pair with `<u_1, u_2> = -c <= 0`,

```
LGDisc_v1(u_1, u_2) = (1 + c)/2,   w_BodyWash(kappa = 1/2) = (1 - c)/2
=>  w_BodyWash(1/2) == 1 - LGDisc_v1(u_1, u_2)   identically,
```

verified across 5/5 exact Pythagorean pairs (`c = 0, 3/5, 5/13, 8/17, 1`).
Trap `T08` pinpoints `kappa = 1/2` as unique: at `kappa = 1` the weight is
exactly `2x` off (`2/5` vs `1/5` at `c = 3/5`). Trap `T06` records the
failure modes the identity excludes: in-sample fit shrinkage
(`PSE = 1587/55960 < 23/800`), legacy additive score leak (`27/40` where the
multiplicative score correctly collapses to `0`), and PS clipping saturation
(`PSE = 3/2` and `PSE = 10` both clip to `0`).

### 2. Exact-DFT radix-4 Kronecker packing and prime-length Bluestein

Check `C04`; trap `T04`.

The 16-point Walsh-Hadamard transform factors exactly as a 2-stage radix-4
Kronecker product `H_16 = (H_4 x I_4)(I_4 x H_4)`, with `H_16^2 = 16 I_16`
and Parseval `||H_16 x||^2 = 16 ||x||^2` verified on an exact integer vector.
All four outputs of `H_4 v` are computed in a SINGLE big-integer multiply by
packing the input polynomial and the row-encoded kernel at safe base
`B = 8M + 1 = 41` (for `|v_i| <= M = 5`), yielding exactly `[-1, 17, 3, 1]`.
Trap `T04` shows the carry-aliasing boundary: at the under-sized base
`B = 4M = 20` the same packing corrupts the output to `[-1, -4, 3, 1]`.
Prime-length `N = 5` DFT over `F_11` is computed exactly two ways (direct and
Bluestein chirp convolution with `w = 4`, `w_half = 2`), both giving
`[6, 10, 9, 0, 2]`.

### 3. Intensional `{S, F}` combinator operational semantics

Check `C05`; traps `T05`, `T07`.

A pure-integer leftmost-outermost small-step reducer for the `{S, F}`
calculus certifies the SF-basis combinators exactly: `X2 = S*F` reduces
`eF2 -> F` in exactly 7 steps and `eS2 -> S` in exactly 23 steps;
`X3 = F*(F*S)` reduces `(X3*X3)*(X3*X3) -> S` in exactly 3 steps and
`((((X3*X3)*X3)*X3)*X3) -> F` in exactly 6 steps. The intensional
destructors `isCompoundSF`, `leftSF`, `rightSF` split the extensionally
identical terms `S*K*S` and `S*K*K` (both act as identity on every input,
trap `T07`): `rightSF (S*K*S) = S` but `rightSF (S*K*K) = K`. Trap `T05`
records the `OnlyFS` degeneracy: `F*S` behaves as `K`, and all 9 applicative
trees of `F*S` up to 4 leaves never generate the atom `S` or `F`.

### 4. Simultaneous elliptic descent for adjacent odd symmetric powers

Check `C01`; trap `T01`.

For `E: y^2 = x^3 - x^2 - 77x + 289`, exact Tate invariants give
`c4 = 3712` and `Delta = -340736 = -2^8 * 11^3`. Live `F_p` point counts
certify `p = 29` is supersingular (`#E(F_29) = 30`, `a_29 = 0`) while every
ordinary prime `p in {5, 7, 13, 17, 19, 23}` has `a_p != 0` (trap `T01`:
traces `-3, -2, -4, +6, -8, +3`), so the simultaneous `Sym^3`/`Sym^5`
descent relies strictly on supersingularity. The pole conditions at
`l = 11` hold (`v_11(j) = -3` with `29 nmid -3`, and `11^4 = 25 != 1 mod 29`),
the field degree is exactly `[F:Q] = (29+1) * 7 = 210`, and the paired
interpolation map (1.1) on `Sym^5(V) (+) Sym^3(V)` has full rank `10` over
`F_29` (exact 24 x 10 evaluation matrix). The Rosati involution determinant
at `p = 29` is `det = 4*29 - a_29^2 = 116`, hitting the maximal Hasse margin
`4p` (checked in `C07`).

### 5. Projective cap game parity barrier on `PG(2, q)`

Check `C02`; trap `T02`.

Exhaustive certification from the standard 4-point frame: `PG(2,2)` (7
points) and `PG(2,3)` (13 points) admit 0 legal moves after the frame, so
every complete arc has size 4 (even); `PG(2,5)` (31 points) has exactly 6
legal moves partitioning into 3 forced pairs, so every game ends on move 6;
`PG(2,7)` (57 points) has complete arc sizes strictly in `{6, 8}` (100%
even, Player II wins). Yet `PG(2,11)` (133 points) admits an explicit
complete ODD 7-arc (`(1,0,0), (0,1,0), (0,0,1), (1,1,1), (2,3,1), (3,7,1),
(8,10,1)`, verified arc with 0 extensions among all 133 points). Trap `T02`:
odd complete arcs are necessary but NOT sufficient for Player I to win; the
first odd prime Player I win occurs at `q = 31` (993 points).

### 6. Impagliazzo five worlds hypercube and smooth-order CRT

Check `C03`; trap `T03`.

The exact 16-state Boolean hypercube `{0,1}^4` over
`(P != NP, AvgHard, OWF, PKC)` with the implication chain
`PKC => OWF => AvgHard => (P != NP)` has exactly 5 valid monotonic states
(Impagliazzo's five worlds: Algorithmica, Heuristica, Pessiland, Minicrypt,
Cryptomania) and 11 forbidden states (trap `T03`). On the safe prime
`p = 227` (`p - 1 = 2 * 113`), finite-field Diffie-Hellman with the order-113
generator `g = 4` verifies exactly; on the smooth-order prime `p = 241`
(`p - 1 = 240 = 16 * 3 * 5`), Pohlig-Hellman CRT recovery in the tiny
subgroups mod 16, 3, 5 recombines to recover the secret `173` exactly,
demonstrating the smooth-order break.

## Reproduction

From the repo root:

```
python3 -I -B studies/sno_bodywash_identity_dft_sfbasis_descent/verify_sno_bodywash_dft_sfbasis_descent.py
python3 -I -O -B studies/sno_bodywash_identity_dft_sfbasis_descent/verify_sno_bodywash_dft_sfbasis_descent.py
python3 -I -B -W error studies/sno_bodywash_identity_dft_sfbasis_descent/verify_sno_bodywash_dft_sfbasis_descent.py
```

Or from inside this folder: `python3 -I -B verify_sno_bodywash_dft_sfbasis_descent.py`.
Each run rewrites `results.json` beside the script. Expected outcome:
exit code 0, empty stderr, `8/8 PASS`, `8/8 TRAPS`, and byte-identical
stdout across all three modes.

## Verification receipts

- 3-mode run (`-I -B`, `-I -O -B`, `-I -B -W error`): all exit 0, stderr
  `0 B` each, stdout byte-identical.
- stdout SHA-256 (all 3 modes, and when invoked from the repo root):
  `063bcfeb971e1433ce4eadd465fab264b4eeefad06769a40eb993644a66d3723`
- Checks: `8/8 PASS` (`C01`..`C08`); traps: `8/8 FIRED` (`T01`..`T08`).
- Payload SHA-256 (first 12 hex of canonical JSON): `959f44e595b6`.
- AST scan of the verifier: `0` `ast.Assert` nodes, `0` float literals,
  `0` `float()` calls; imports stdlib-only (`fractions`, `hashlib`, `json`,
  `os`, `sys`).
