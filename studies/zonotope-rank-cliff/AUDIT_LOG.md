# Audit log: the sparse-query zonotope rank cliff

This log keeps the ideas that were rejected or found to be known, and the errors found on the way. `N0` means the idea is prior work or routine and is not claimed here. `FALSIFIED` means a stated claim is wrong. Rows Z1A-G01 to Z1A-G07 come from the discovery notes supplied with the task. Row Z1A-G08 was found while building this study.

Findings of the first outside audit are in their own section.

| ID | Claim | Verdict | Reason |
| --- | --- | --- | --- |
| Z1A-G01 | The best affine bound of the product `xy` on a zonotope changes abruptly as the zonotope changes | FALSIFIED | After shifting the centre to zero the set is symmetric and `(-x)(-y) = xy`, so an optimal affine approximation of the shifted product has slope zero. Its best constant is the midpoint `(max + min)/2`, with error `(max - min)/2`, so there is no transition. The tangent plane alone is in general not optimal. See the next section |
| Z1A-G02 | The ratio between the affine arithmetic bound for a product and the best zonotope bound reaches 4 | N0 | The ratio lies between 1 and 4 and is 4 on the diamond. This is classical affine arithmetic (J. Stolfi and L. H. de Figueiredo, 1997) |
| Z1A-G03 | The Sadraddini-Tedrake containment test loses a factor `2 - 2/(d+1)` in one lifted case | N0 | By duality this is the projection constant of a hyperplane in l1 (J. Blatter and E. W. Cheney, 1974, and C. Franchetti, 1990) |
| Z1A-G04 | Noise symbols can collide across expressions (the `F8` finding) | N0 | This is a software defect in how symbol numbers are handed out. It is not a mathematical limit |
| Z1A-G05 | Tightening bounds with difference constraints can miss an infeasible system | N0 | An example is `x1 = x3 = e1 + e2 + e3`, `x2 = 0`, `x1 - x2 >= 1/2`, `x3 - x2 <= -1/2`. It is the known incompleteness of interval propagation |
| Z1A-G06 | Reducing to `r = 0` after every rotation makes the bound grow without limit | N0 | A 3-4-5 rotation grows like `(7/5)^L`. This is the classical wrapping effect of interval arithmetic |
| Z1A-G07 | The ceiling `d - ceil(d/k)` on the rank of rows covered by sparse kernel relations is new | N0 | P. Gopalan, C. Huang, H. Simitci and S. Yekhanin proved the rate bound for locally repairable codes (arXiv:1106.3625). The rank of the covered rows is the dimension of the matching code. The ceiling does not bound the span of the sparse kernel vectors, since `d = k = 2` and `G = 0` give a span of dimension 2 and a ceiling of 1. This study claims only the zonotope distortion results built on it |
| Z1A-G08 | Every per-row subset code of rank `2 <= r < d` on `J - I` has distortion at least `d - r + 1` on some `e_i - e_j` | FALSIFIED | The exact value is `d - r`. See the section on Z1A-G08 |

## Z1A-G01 in detail

Take `x = a + b/2` and `y = a - b/2` with `a` and `b` between -1 and 1. The centre is zero and `xy = a^2 - b^2/4`, which ranges over `[-1/4, 1]`.

- The tangent plane at the origin is the constant 0. Its worst error is 1.
- The midpoint constant is `(1 - 1/4)/2 = 3/8`. Its worst error is `(1 + 1/4)/2 = 5/8`, and no affine function does better.

The first version of this log credited the smaller error to the tangent plane. The rejection of the original claim is unchanged.

## Z1A-G08 in detail

The claim is in Part 5 of `TASK_SPEC.md`. That file is frozen and was not edited.

The bound `d - r + 1` holds when all rows keep the same columns. If that shared set contains `i` and `j`, only `r - 2` kept columns help on `e_i - e_j`. Per-row codes escape this, because row `i` has a zero in column `i` and can spend all `r` choices elsewhere.

- Smallest counterexample: `d = 3`, `r = 2`. Each row has two nonzero entries, keeps both, and the code is exact. The claim says the distortion is at least 2.
- Repaired lower bound: every per-row code of rank `1 <= r < d` has distortion at least `d - r` on some `e_i - e_j`. The Lean name is `part5_jd_coord_lower`.
- The repaired bound is attained: `part5_jd_coord_sharp` gives a code with distortion at most `d - r` on all directions `e_i` and `e_i +- e_j`.
- The original claim fails for every `2 <= r < d`: `part5_coord_claim_refuted`.
- The part that survives: shared subsets do satisfy the original bound, and it is attained. The names are `part5_jd_sub_lower_one`, `part5_jd_sub_lower` and `part5_jd_sub_sharp`.

A separate exhaustive search over all per-row codes for `d = 3, 4, 5` found the same optimum before the Lean proof was written. The shipped Python checker repeats it for `d = 3` and `d = 4`. The main conclusion of Part 5 stands, since a rank-1 re-encoding is exact where subset codes are not. The gap is smaller by one for per-row codes of rank at least 2.

## First outside audit

Two audits by another model family examined the first version. The Lean audit ended with the verdict PARTIAL / CONFOUNDED and the Python audit with FALSIFIED. Neither found an error in the theorems or in the shipped numbers. All eleven blocking findings are listed here.

| Finding | Defect in the first version | Repair |
| --- | --- | --- |
| A-B1 | Changing the inverse of 0 or `Q.frac` at denominator 1 passed both Lean audits | 40 lock theorems for `Q` and its instances, a structural lock on `ip`, and a fingerprint of the whole library |
| A-B2 | The axiom receipt covered 547 of 639 public declarations | The receipt covers all 639, and `CheckSignatures.lean` pins the names in both directions |
| A-B3 | The README said a code reaches 2 for every planar matrix | At most 2 for every matrix, and optimal in the worst case for each fixed `m >= 2` |
| A-B4 | Row Z1A-G01 called the tangent plane optimal | The midpoint constant is optimal |
| A-B5 | The Gopalan ceiling was tied to the span of sparse kernel vectors | It bounds the rank of the covered rows |
| S-B1 | A scope fixture about two-sparse queries accepted a witness with `k = 1` | `k = 2` and `d >= 3` are required |
| S-B2 | A decoy could change a different field and still count | Kind, target, field and resulting error are pinned for each decoy |
| S-B3 | The Python scan missed `sys.getswitchinterval()` and a `no_float` that does not raise | Exact import and attribute lists, and a check that `no_float` always raises |
| S-B4 | `r4.sh` accepted an empty `__pycache__` directory | The directory list is pinned in stages 1 and 4 |
| S-B5 | Invalid UTF-8 in `SHA256SUMS` crashed the checker | It returns the error `INVALID_UTF8` |
| S-B6 | An unused Lean file, an extra receipt line, `#guard` and a second `run_cmd` passed | Exact file list, full parsing of the receipt, a ban on such commands, and a pinned digest of the audit code |

The Python audit also showed that the four scope faults changed labels only. Nine faults now change the mathematics, and at least one of them fails if the check of a claimed or a forbidden slot is switched off.

The smaller remarks of both audits were handled as well. They concern the zero over zero case, the phrase "at most `r` columns", test cases close to the bound of Part 3, the planar area fact, one shared helper function, and clearer error reports.

## Evidence labels

| Statement | Label | Scope |
| --- | --- | --- |
| Parts 1 to 5 as stated in `lean/ZonotopeRankCliff/Main.lean` | exact | All sizes, all rational matrices, Lean kernel |
| Distortion and enclosure values in the witness file | exact | The listed matrices only |
| No re-encoding works below the cliff, as tested in Python | sampled | Sample codes. The general statement is in Lean |
| Lower bound 2 in the plane, as tested in Python | sampled | A rational grid. The general statement is in Lean |
| Prior work beyond this list | not established | One supplied audit, not repeated here |
| Outside audit of the first version | done, defects found | See the section above |
| Outside audit of this repaired version | pending | Not run yet |

## Prior work kept as N0

The identifiers below are copied from the task file and were not looked up again.

| Work | Identifier |
| --- | --- |
| P. Gopalan, C. Huang, H. Simitci, S. Yekhanin, "On the Locality of Codeword Symbols", IEEE Trans. Inf. Theory 58(11):6925-6934, 2012 | DOI: 10.1109/tit.2012.2208937 |
| S. Sadraddini, R. Tedrake, "Linear Encodings for Polytope Containment Problems", IEEE CDC 2019 | arXiv:1903.05214 |
| A. Kulmburg, M. Althoff, "On the co-NP-completeness of the zonotope containment problem", European Journal of Control 2021 | DOI: 10.1016/j.ejcon.2021.06.028, arXiv:2101.07716 |
| C. Combastel (ECC 2003), A. Girard (HSCC 2005), A.-K. Kopetzki, B. Schürmann, M. Althoff (CDC 2017) | Zonotope order reduction |
| J. Bourgain, J. Lindenstrauss, V. Milman (Acta Math. 1989), S. Campi, D. Haas, W. Weil (DCG 1994) | Zonoid approximation |
| H. Auerbach (1930, in Banach 1932) | Bases of largest determinant |
| J. Blatter, E. W. Cheney (Ann. Mat. Pura Appl. 1974), C. Franchetti (1990) | Projection constants |
| J. Stolfi, L. H. de Figueiredo (1997) | Affine arithmetic |
| Classical, no single source named in the task file | A centrally symmetric planar body fits in a parallelogram of at most twice its area. This is a ratio of areas and differs from the width distortion of Part 4 |

The discovery notes gave a wrong arXiv number for the Gopalan paper. The number used here is the one corrected in the task file.
