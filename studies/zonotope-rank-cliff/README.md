# The Sparse-Query Zonotope Rank Cliff

A zonotope is the set of points `G e`, where `G` is a fixed matrix and every entry of `e` lies between -1 and 1. Neural network verifiers use zonotopes to bound the values a layer can take. They get slow when `G` has many columns, so tools shrink `G` and pay with a looser bound.

This study answers one question. If you only ask about directions with at most `k` nonzero entries, how many columns must the shrunken matrix keep before the bound can be trusted at all, and how loose can it then be?

The theorems are proved in Lean 4.36.0 without external packages. A separate Python program checks finite examples with exact fractions. The study targets `Moissanite-Labs/weft-loom` and its rational verifier `ExactQZonotope`.

## Setup

`G` has `d` rows and `m` columns with rational entries. Its width in direction `u` is `h_G(u)`, the sum of the absolute values of the entries of `G^T u`.

A code is a pair `(H, rho)` with `rho >= 0`. It must enclose the zonotope: for every `u`, `h_G(u) <= h_H(u) + sum_i rho_i |u_i|`. Its distortion is the smallest `kappa >= 1` with

```text
h_H(u) + sum_i rho_i |u_i| <= kappa * h_G(u)
```

for every `u` with at most `k` nonzero entries. No division is involved. A direction where both sides are zero satisfies this for every `kappa`. The distortion is infinite when some such direction has `h_G(u) = 0` and a nonzero left side.

| Class | What it may do |
| --- | --- |
| Re-encoding | Use any `H` with `r` columns |
| Per-row subsets | Each row keeps at most `r` of its own entries and moves the rest into `rho` |
| Shared subset | All rows keep the same columns, at most `r` of them, and move the rest into `rho` |

A per-row subset code can still use more than `r` columns in total. This is why it sometimes works where a re-encoding of rank `r` cannot.

Throughout, `n = ceil(d/k)` and `R = d - n`. `I(G, k)` is the set of rows touched by some direction with at most `k` nonzero entries and zero width.

## Results

### 1. When a finite code exists

For a fixed `G`, a code with finite distortion exists exactly when a condition on the rows in `I(G, k)` holds.

| Class | Condition on the rows in `I(G, k)` |
| --- | --- |
| Re-encoding | They have rank at most `r` |
| Per-row subsets | Each has at most `r` nonzero entries |
| Shared subset | Together they have at most `r` nonzero columns |

Rank here means that the rows factor through `r` columns. Lean also proves that this is the same as linear dependence of any `r + 1` of the rows.

The Lean predicate `KernelSupport` does not itself say that the row index is below `d`. Every headline theorem that uses it adds that condition.

### 2. The cliff

Take `2 <= k` and `d >= 2`. Re-encodings of rank `r` serve every `G` if and only if `r >= min(m, R)`. Both subset classes need `r >= m`. Below these values one explicit matrix of zeros and ones defeats every code in the class. At `r >= m` every class has an exact code.

### 3. A bound at the cliff

At every rank `r >= R`, each `G` has a rational re-encoding with distortion at most

```text
R + (R + 1) * (2^n - 2^max(0, n - k))
```

The bound does not depend on `m` or on how close `G` is to a degenerate matrix. No claim is made that it is sharp. On nearly dependent matrices the codes built here come close to it. Two test cases have distortion `3 - 2/1000001` where the bound is 3, and `5 - 3/1001` where the bound is 5.

The proof picks `n` pivot rows, removes them by triangular elimination, and encloses the other rows with a basis of largest determinant. Every step is a finite search over rational numbers.

### 4. The plane

Take `d = k = 2` and `r = 1`. Every `G` has a rational code with distortion at most 2. The code comes from a rational threshold, computed from the breakpoints of `h_G(t, 1)`.

For every fixed `m >= 2` the constant 2 is the best possible in the worst case. The matrix with rows `(1, 1)` and `(1, -1)`, padded with zero columns, forces it. Many matrices do better. With one column (`m = 1`) every `G` has an exact code, so the constant there is 1. An example is `G = [[2], [5]]`.

### 5. One generator, and the matrix `J - I`

A code with one generator `h` encloses `G` if and only if one inequality holds for each row and one for each pair of rows with nonzero `h`. So rank-1 enclosure can be decided by checking at most `d + d^2` inequalities.

`J - I` has zeros on the diagonal and ones elsewhere. On the directions `e_i` and `e_i +- e_j`, the best distortion for `d >= 3` is:

| Class | Rank `r = 1` | Rank `2 <= r < d` |
| --- | --- | --- |
| Re-encoding | `1` | `1` |
| Per-row subsets | `d - 1` | `d - r` |
| Shared subset | `d - 1` | `d - r + 1` |

## A claim in the task file that is false

Part 5 of `TASK_SPEC.md` says every per-row code of rank `2 <= r < d` on `J - I` has distortion at least `d - r + 1`. The correct value is `d - r`.

The smallest counterexample is `d = 3`, `r = 2`. Each row has only two nonzero entries, so every row keeps everything and the code is exact. The claimed lower bound is 2.

In general, let row `i <= r` (counting from 0) keep columns `0..r` except `i`, and let the other rows keep columns `0..r-1`. This code reaches `d - r`. Lean proves the lower bound, this construction and the failure of the original claim for all `2 <= r < d`. The original bound is correct for shared subsets. The task file is unchanged, and row Z1A-G08 of the audit log records the correction.

## What the Lean library proves

The library is in `lean/`, with the 29 headline statements in `lean/ZonotopeRankCliff/Main.lean`. It covers all five parts for all sizes. The task file's hypotheses `m >= 1` and `k <= d` turned out not to be needed.

- `CheckSignatures.lean` restates the 29 theorems and 43 definitions and compares them with the library as kernel expressions.
- It also has 40 small theorems, 39 of them proved by `rfl`, that pin the recursive functions, the arithmetic of `Q` and every data field of its instances. The inverse of 0 is pinned to 0, a value the field laws leave open.
- A 64-bit fingerprint covers the type of every library constant and the value of every definition. It detects edits and is not cryptographic.
- The same file checks every one of the 1,594 constants. The only axioms used are `propext` and `Quot.sound`. 1,068 constants use none. The 251 public theorems without axioms are pinned by name.
- `VerifyAxioms.lean` prints the axioms of all 639 public declarations, which are 455 theorems and 184 definitions. `CheckSignatures.lean` pins the same 639 names in both directions. The output is stored in `data/z1a_lean_axioms_receipt.txt`.
- `leanchecker --fresh` replays the library and both audit files in the kernel.

The proofs use their own type `Q` of reduced fractions. Lean's built-in rational arithmetic depends on `Classical.choice`, which this study rules out. The theorems are proved for any ordered field with a decidable order and then stated for `Q`. The method for ring identities is adapted from the sibling study `f0b_choi_lam_phase_diagram`.

## What the Python checker covers

`src/verify_z1a_zonotope.py` shares no code with the generator. It uses integers and `Fraction` only. The witness file has 100 frames: 53 cases, 12 decoys, 27 transformed cases, 4 controls and 4 scope fixtures.

| Item | Coverage |
| --- | --- |
| Distortion and enclosure of a given code | Exact, by testing all extreme directions |
| Shared subsets | Every subset, `J - I` for `d = 3..10` |
| Per-row subsets on `J - I` | Every choice for `d = 3, 4`. Only the best code is evaluated for `d = 5..10` |
| Re-encodings below the cliff | Kernel and rank facts plus sample codes. Impossibility rests on Lean |
| Lower bound 2 in the plane | A rational grid. The general bound rests on Lean |

On the matrix with rows `(1, 1)` and `(1, 1 + 10^-6)` at rank 1, the best subset code has distortion 2,000,001. The re-encoding stays below 3.

The verdict is graded with `counterfactual-harness`. The score is `1.000000000000`, which means all four gates pass on these frames. It is a consistency check on the examples and says nothing about other matrices.

The gates can all pass while another check fails, for example a file digest. The report therefore has a field `grade_accepted`. The score counts only when that field is true.

The fault suite makes 111 separate edits to a copy of the study and requires the expected error for each. Seventeen of them change the mathematics of a scope fixture and leave its labels alone.

Some things are protected only by reviewed digests. The checker looks for a few fixed statements in this README, including the formula of Part 3, and for the exact fields of the router record. It does not understand the rest of either text. The scan for floating-point arithmetic is a check on reviewed code and not a sandbox.

## Prior work

These works are credited as known results (label `N0`). Identifiers come from the task file and its prior-art audit. They were not looked up again for this study, which was built offline.

| Work | What it already gives |
| --- | --- |
| P. Gopalan, C. Huang, H. Simitci, S. Yekhanin, "On the Locality of Codeword Symbols", IEEE Trans. Inf. Theory 58(11):6925-6934, 2012, DOI: 10.1109/tit.2012.2208937, arXiv:1106.3625 | The ceiling `d - ceil(d/k)` on the rank of the rows covered by sparse kernel relations, which is the dimension of the matching locally repairable code |
| S. Sadraddini, R. Tedrake, "Linear Encodings for Polytope Containment Problems", IEEE CDC 2019, arXiv:1903.05214 | Linear programs for polytope and zonotope containment, and order reduction |
| A. Kulmburg, M. Althoff, "On the co-NP-completeness of the zonotope containment problem", European Journal of Control 2021, DOI: 10.1016/j.ejcon.2021.06.028, arXiv:2101.07716 | General zonotope containment is co-NP-complete |
| C. Combastel (ECC 2003), A. Girard (HSCC 2005), A.-K. Kopetzki, B. Schürmann, M. Althoff (CDC 2017) | Practical zonotope order reduction |
| J. Bourgain, J. Lindenstrauss, V. Milman (Acta Math. 1989), S. Campi, D. Haas, W. Weil (DCG 1994) | Approximation of zonoids by zonotopes |
| H. Auerbach (1930, in Banach 1932) | Bases of largest determinant |
| J. Blatter, E. W. Cheney (Ann. Mat. Pura Appl. 1974), C. Franchetti (1990) | The projection constant `2 - 2/(d+1)` |
| J. Stolfi, L. H. de Figueiredo (1997) | Affine arithmetic |

The ceiling in the first row is not about the space that the sparse kernel vectors span. For `d = k = 2` and `G = 0` that space has dimension 2, while the ceiling is 1.

It is also classical (`N0`) that a centrally symmetric planar body fits in a parallelogram of at most twice its area. Part 4 is about the ratio of widths for one generator plus a box, which is a different quantity.

The prior-art audit supplied with the task found no earlier statement of the results above beyond these works. That is a limited search and not a proof of novelty.

Another model family audited the first version of this study twice. It confirmed the five theorem groups and reported eleven defects in the audit tools and the text. This version repairs them, and `AUDIT_LOG.md` lists each one. The repaired version has not been audited again yet.

## Limits

- The results concern linear directions with at most `k` nonzero entries. Nothing is claimed about nonlinear layers or about speed in `weft-loom`.
- The bound in Part 3 grows like `2^n`. Its best possible value is open here.
- The Lean construction proves that a code exists. It is not an efficient algorithm.
- The pairwise test in Part 5 is only for one generator. A scope fixture shows a rank-2 code that passes every pairwise test and still fails to enclose.

## Running the checks

```sh
./r4.sh
```

The script needs `python3`, `shasum` and the Lean 4.36.0 toolchain, and no network. It checks the directory list and all file digests first. It then builds the library from nothing, replays it with `leanchecker`, runs the Python checker in three modes and runs the 111 faults. It removes `lean/.lake` when it exits, and refuses to start if that directory already exists.

## License

The study files are offered under Apache-2.0. The files in `vendor/counterfactual_harness/` are unmodified copies distributed under the MIT License, with the full text in `vendor/counterfactual_harness/LICENSE`.
