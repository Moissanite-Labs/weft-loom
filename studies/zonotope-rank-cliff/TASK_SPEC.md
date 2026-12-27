# Track Z1-A — The Sparse-Query Zonotope Rank Cliff (End-to-End Phase-2 Study Specification)

Build the complete, self-contained, R6-hardened, cold-verified breakthrough bundle inside:
`10_breakthroughs/z1a_zonotope_rank_cliff/`
targeting `Moissanite-Labs/weft-loom` (`studies/zonotope-rank-cliff/`), extending the exact-rational rank-`r` zonotope verifier (`ExactQZonotope`).

Do NOT touch any file outside `10_breakthroughs/z1a_zonotope_rank_cliff/`.
Do NOT access the network, GPU, Metal, ANE, or `.bench_lock`.
Do NOT invoke `codex` (Regular Codex `gpt-6.3-astra` and `gpt-6.2-sol` are strictly reserved clean-room for independent cross-family verification).

---

## 1. Exact Mathematical Theorem Suite (Theorem Z1-A — ALL FIVE PARTS Formalized in Pure-`Init` Lean `v4.36.0`)

Let $G \in \mathbb{Q}^{d \times m}$ ($2 \le k \le d$, $m \ge 1$) define the centrally symmetric zonotope $Z(G) = \{ G \varepsilon : \|\varepsilon\|_\infty \le 1 \}$ with support function $h_G(u) = \|G^\top u\|_1$.
A **rank-$r$ box-remainder code** is a pair $(H, \rho)$ with $H \in \mathbb{Q}^{d \times r}$ and $\rho \in \mathbb{Q}_{\ge 0}^d$ satisfying enclosure $Z(G) \subseteq Z(H) + B(\rho)$, meaning
$$h_G(u) \le h_H(u) + \sum_{i=0}^{d-1} \rho_i |u_i| \quad \forall u \in \mathbb{Q}^d.$$
We compare three compression classes:
- **`C_reenc`** (general rank-$r$ affine re-encoding): any $H \in \mathbb{Q}^{d \times r}$ and $\rho \ge 0$ with $Z(G) \subseteq Z(H) + B(\rho)$.
- **`C_coord`** (per-coordinate subset condensation, as in `ExactQZonotope`): each row $i$ keeps a column subset $S_i \subseteq [m]$ with $|S_i| \le r$ (zeroing columns outside $S_i$) and sets $\rho_i = \sum_{c \notin S_i} |G_{ic}|$.
- **`C_sub`** (global shared-subset condensation): one shared column subset $S \subseteq [m]$ with $|S| \le r$ is kept across all rows and $\rho_i = \sum_{c \notin S} |G_{ic}|$.

A query $u \in \mathbb{Q}^d$ is **$k$-sparse** if $|\operatorname{supp}(u)| \le k$ ($k = 2$ covers all pairwise differences, sums, and octagonal queries; $k = d$ covers all linear directions). The $k$-sparse distortion of $(H, \rho)$ is finite with bound $\kappa \ge 1$ iff
$$h_H(u) + \sum_{i=0}^{d-1} \rho_i |u_i| \le \kappa \cdot h_G(u) \quad \forall \text{ $k$-sparse } u \in \mathbb{Q}^d.$$
Put $n = \lceil d / k \rceil$ and $R = d - n$.

Prove **ALL FIVE PARTS** cleanly in Pure-`Init` Lean `v4.36.0` (zero Mathlib, zero external packages, zero `Classical.choice` — prefer literally `[]` or at most `[propext, Quot.sound]`, zero `sorry`/`admit`/`axiom`/`native_decide`/`unsafe`/`partial`/`opaque`/`set_option`/`#eval`, `warningAsError = true`):

### Part 1 — Single-Matrix Exact `iff` Tri-Dichotomy (`C_reenc` vs `C_coord` vs `C_sub`)
For any fixed $G \in \mathbb{Q}^{d \times m}$, let $I(G, k) \subseteq [d]$ be the union of supports of all $k$-sparse vectors $u$ with $G^\top u = 0$.
Prove BOTH directions (`iff`) for ALL THREE classes:
1. **`C_reenc`:** A rank-$r$ code $(H, \rho)$ with finite $k$-sparse distortion exists iff $\operatorname{rank}(G_I) \le r$ (where $G_I$ is the submatrix of $G$ on rows in $I(G, k)$ — formalize $\operatorname{rank}(G_I) \le r$ cleanly as existence of an $r$-column rational factorization $G_I = A B$ or row-space dimension $\le r$, and prove equivalence with linear-dependence witness / Gaussian rank!).
   - *Forward (`=>`):* Every $i \in I(G,k)$ lies in some $k$-sparse kernel vector $u$, forcing $\rho_i = 0$ and $H^\top u = 0$, and on rows $I$ enclosure $h_G(v) \le h_H(v)$ forces $\ker(H_I^\top) \subseteq \ker(G_I^\top)$, hence $\operatorname{rank}(G_I) \le \operatorname{rank}(H_I) \le r$!
   - *Backward (`<=`):* If $\operatorname{rank}(G_I) \le r$, choose a rational rank-$r$ enclosure of $Z(G_I)$ with $\rho_I = 0$ (e.g. exact rational Auerbach / maximal-determinant basis of $Z(G_I)$ on rows $I$ — zero remainder on $I$!), and set $H_i = 0$, $\rho_i = \|G_{i,\cdot}\|_1$ on $i \notin I$. Because $i \notin I$ implies $\tau_i = \inf \{ h_G(u) : |\operatorname{supp}(u)| \le k, u_i = 1 \} > 0$ (proved via exact rational finite-basis LP/vertex minimum!), finite $k$-sparse distortion follows!
2. **`C_coord`:** A rank-$r$ per-coordinate subset code with finite $k$-sparse distortion exists iff every row $i \in I(G, k)$ has at most $r$ nonzero entries in $G$.
3. **`C_sub`:** A rank-$r$ shared-subset code with finite $k$-sparse distortion exists iff $G_{I(G,k)}$ has at most $r$ nonzero columns.

### Part 2 — Uniform Worst-Case Rank Cliff across ALL $G \in \mathbb{Q}^{d \times m}$ (`2 <= k <= d`, `m >= 1`)
1. **`C_reenc` Obstruction (`r < min(m, d - ceil(d/k))`):** Explicit `0/1` matrix $G$ defeats EVERY rank-$r$ rational code $(H, \rho)$ (some $k$-sparse $u$ has $h_G(u) = 0 < h_H(u) + \operatorname{box}(\rho, u)$, so distortion is infinite). Note: an initial Pure-`Init` prototype of this obstruction already exists in the scratch directory (`RankCliff.lean`); remove its `set_option linter.deprecated false` and integrate/upgrade cleanly into the unified `ZonotopeRankCliff` Lean library!
2. **`C_coord` & `C_sub` Obstruction (`r < m`, `d >= 2`, `2 <= k <= d`):** Explicit matrix $G$ (e.g. row $0$ and row $1$ equal to $(1, 1, \dots, 1)$ of length $m$, with $2$-sparse kernel vector $e_0 - e_1$) defeats EVERY rank-$r$ `C_coord` code and EVERY rank-$r$ `C_sub` code whenever $r < m$! Conversely, $r \ge m$ trivially gives exact $\kappa = 1$ in all three classes.

### Part 3 — Uniform Condition-Number-Free Rational Upper Bound (`r >= R = d - ceil(d/k)`)
Prove constructively over $\mathbb{Q}$ (ZERO `Classical.choice`, ZERO reals!) that for ALL $d \ge 2$, $2 \le k \le d$, $m \ge 1$, $r \ge R = d - \lceil d/k \rceil$, and EVERY $G \in \mathbb{Q}^{d \times m}$:
There exists a rank-$R$ (hence rank-$r$) rational code $(H, \rho)$ satisfying BOTH:
- Exact enclosure: $h_G(u) \le h_H(u) + \sum_i \rho_i |u_i|$ for ALL $u \in \mathbb{Q}^d$, AND
- Uniform $k$-sparse distortion bound independent of $m$ and of near-degenerate entries in $G$:
  $$h_H(u) + \sum_{i=0}^{d-1} \rho_i |u_i| \le \Bigl(R + (R + 1)\bigl(2^n - 2^{\max(0, n - k)}\bigr)\Bigr) \cdot h_G(u) \quad \forall \text{ $k$-sparse } u \in \mathbb{Q}^d.$$
(Also include the clean corollary $\le R + (R+1)(2^n - 1)$ and the $r \ge m \implies \kappa = 1$ theorem!)
Key constructive ingredients (all elementary over $\mathbb{Q}$):
- Exact rational attainment of $\tau_i = \min \{ h_G(u) : |\operatorname{supp}(u)| \le k, u_i = 1 \}$ via finite basic-feasible-solution / Cramer-vertex minimization over finitely many subsets of size $\le k$ (no compactness or `Classical.choice`!).
- Greedy selection of $n = \lceil d/k \rceil$ pivots $p_1, \dots, p_n$ (each outside the earlier minimal-query supports $C_{p_1}, \dots, C_{p_{s-1}}$) and lower-triangular pivot elimination proving $E_s \le 2^{s-1} \tau_{p_s}$ (including the exact $\tau_{p_q} = 0 \implies E_q = 0$ degenerate case!).
- Constructive rational maximal-determinant (Auerbach) basis over the finite vertex set $\{G_J \varepsilon : \varepsilon \in \{-1, +1\}^m\}$ (handling rank-deficient $G_J$ cleanly by projecting onto a maximal linearly independent subset of rows of $G_J$ of size $r' \le R$!) enclosing $Z(G_J)$ with factor $\le r' \le R$ (via Cramer's rule: every vertex coefficient has $|\alpha_j| = |\det(\dots)| / |\det(V)| \le 1$!).
- Summing the pivot bounds over at most $\min(n, k)$ active pivots in any $k$-sparse query $u$, giving $\sum_{s \text{ active}} 2^{s-1} \le 2^n - 2^{\max(0, n - k)}$!

### Part 4 — Exact Sharp Planar Support-Function Distortion Constant `2` (`d = k = 2, r = 1, m >= 2`)
1. **Lower bound (Diamond):** For $G = \begin{pmatrix} 1 & 1 \\ 1 & -1 \end{pmatrix}$ (and padded to any $m \ge 2$ with zero columns), EVERY rank-1 rational enclosure $(h, \rho)$ has some query $u \in \{(1, 1), (1, -1)\}$ with $h_h(u) + \rho_0 |u_0| + \rho_1 |u_1| \ge 2 \cdot h_G(u)$.
2. **Upper bound (Universal Planar Constant `2`):** For EVERY $G \in \mathbb{Q}^{2 \times m}$ ($m \ge 1$), there exists a rational rank-1 code $(h, \rho)$ satisfying $h_G(u) \le h_h(u) + \rho_0 |u_0| + \rho_1 |u_1| \le 2 \cdot h_G(u)$ for ALL $u \in \mathbb{Q}^2$!
   - Handle $h_G(1, 0) = 0$ trivially ($h = (0, \|G_{1,\cdot}\|_1)$, $\rho = (0, 0)$ gives $\kappa = 1 \le 2$).
   - When $h_G(1, 0) > 0$, define $f(t) = h_G(t, 1) / h_G(1, 0)$ (piecewise-linear convex, 1-Lipschitz, $f(s) + f(t) \ge |s - t|$). Because $f$ is piecewise-linear with at most $m$ breakpoints $t_j = -G_{1,j}/G_{0,j}$, the exact rational threshold $\beta_U \in \mathbb{Q}$ where the up-ray $U = \{\beta : \forall t \ge \beta,\, t - \beta + f(\beta) \le 2 f(t)\}$ begins is **explicitly computable over $\mathbb{Q}$** from the finite list of breakpoints! Prove constructively over $\mathbb{Q}$ that $\beta_U \in U \cap D$, giving $|t - \beta_U| + f(\beta_U) \le 2 f(t)$ for ALL $t \in \mathbb{Q}$, hence $h = h_G(1, 0) \cdot (1, -\beta_U)$ and $\rho = (0, h_G(\beta_U, 1))$ achieves distortion $\le 2$ for ALL $u \in \mathbb{Q}^2$!

### Part 5 — Exact 1D Helly Rank-1 Containment `iff` Law & `J_d - I_d` 3-Way Octagonal Separation
1. **1D Helly Rank-1 Containment `iff` Law (ALL $d, m$, ALL $G \in \mathbb{Q}^{d \times m}$, $h \in \mathbb{Q}^d$, $\rho \in \mathbb{Q}_{\ge 0}^d$):**
   $$(\forall u \in \mathbb{Q}^d,\; h_G(u) \le |\langle h, u \rangle| + \sum_i \rho_i |u_i|) \iff \bigl(\forall i,\; \|G_{i,\cdot}\|_1 \le |h_i| + \rho_i\bigr) \land \bigl(\forall i, j,\; h_i \ne 0 \to h_j \ne 0 \to \|h_j G_{i,\cdot} - h_i G_{j,\cdot}\|_1 \le |h_j| \rho_i + |h_i| \rho_j\bigr).$$
2. **`J_d - I_d` 3-Way Octagonal Separation (`d >= 3`):**
   - For $G = J_d - I_d \in \mathbb{Q}^{d \times d}$ ($G_{ic} = 0$ if $i = c$ else $1$), the rank-1 re-encoding $h = (d - 2) \mathbf{1}_d$, $\rho = \mathbf{1}_d$ satisfies exact containment $Z(G) \subseteq Z(h) + B(\rho)$ AND achieves **exact $1\times$ distortion** on EVERY octagonal query $e_i$ and $e_i \pm e_j$ ($i \ne j$)!
   - Conversely, for EVERY $r$ with $1 \le r < d$, EVERY `C_coord` code (hence also every `C_sub` code) of rank $r$ on $J_d - I_d$ suffers distortion at least **$d - 1$** when $r = 1$ and at least **$d - r + 1$** when $2 \le r < d$ on an explicit octagonal difference query $e_i - e_j$ (where $h_G(e_i - e_j) = 2$ while the code gives $\ge 2(d - r + 1)$ for $r \ge 2$ and $\ge 2(d - 1)$ for $r = 1$)!

---

## 2. Mandatory Gate 9 `N0` Citations & Exact arXiv IDs (From `09_frontier_portals/gate9_prior_art_audit.md` §3G — DO NOT MANGLE!)

Every one of these prior works MUST be explicitly cited as `N0` in `README.md`, `AUDIT_LOG.md`, and `data/z1a_raw_witnesses.json`:
1. **P. Gopalan, C. Huang, H. Simitci, and S. Yekhanin**, *"On the Locality of Codeword Symbols"*, *IEEE Trans. Inf. Theory* 58(11):6925-6934, 2012, **`DOI: 10.1109/tit.2012.2208937`**, **`arXiv:1106.3625`** (CRITICAL: NEVER write `1201.3666`! Explicitly credit as `N0` for the pure linear-code kernel-support rate ceiling $d - \lceil d/k \rceil$!).
2. **S. Sadraddini and R. Tedrake**, *"Linear Encodings for Polytope Containment Problems"*, *IEEE CDC* 2019, `arXiv:1903.05214` (`N0` for general LP polytope/zonotope containment and order reduction).
3. **A. Kulmburg and M. Althoff**, *"On the co-NP-completeness of the zonotope containment problem"*, *European Journal of Control* 2021, `DOI: 10.1016/j.ejcon.2021.06.028`, `arXiv:2101.07716` (`N0` for general co-NP-completeness of zonotope containment).
4. **C. Combastel** (*ECC* 2003), **A. Girard** (*HSCC* 2005), **A.-K. Kopetzki, B. Schürmann, and M. Althoff** (*CDC* 2017): classical heuristic zonotope order reduction (`N0`).
5. **J. Bourgain, J. Lindenstrauss, and V. Milman** (*Acta Math.* 1989), **S. Campi, D. Haas, and W. Weil** (*DCG* 1994), **H. Auerbach** (1930 / Banach 1932): zonoid approximation and maximal-determinant bases (`N0`), plus classical area-ratio-2 circumscribed parallelograms for centrally symmetric planar bodies (`N0`, distinguished from Part 4's exact support-function distortion `2` for $Z(h) + B(\rho)$).
6. **J. Blatter and E. W. Cheney** (*Ann. Mat. Pura Appl.* 1974) and **C. Franchetti** (1990): classical $\ell_1$-hyperplane projection constant $2 - 2/(d+1)$ (`N0` — explicitly logged in `AUDIT_LOG.md` as killing the general rank-1 Sadraddini-Tedrake factor).
7. **J. Stolfi and L. H. de Figueiredo** (1997): classical affine arithmetic (`N0` — explicitly logged in `AUDIT_LOG.md`).

---

## 3. Universal R6 Pass-1 Hardening & Bundle Architecture Requirements (Zero Weaknesses on Pass 1!)

Directory layout inside `10_breakthroughs/z1a_zonotope_rank_cliff/`:
- `TASK_SPEC.md` (this exact file — DO NOT MODIFY!)
- `README.md` (clean-writing plain language, `< 400` chars per non-table line, `check-prose.py` & `--dupes` EXIT `0`, exact Apache-2.0 + MIT vendor license notice, zero overclaiming!)
- `AUDIT_LOG.md` (Law 2b graveyard: bilinear `xy` central symmetry FALSIFIED, affine-arithmetic ratio 4 N0, Sadraddini-Tedrake `2 - 2/(d+1)` Blatter-Cheney/Franchetti N0, `F8` symbol-collision N0, difference-edge incompleteness N0, `r = 0` rotation wrapping N0, Gopalan `1106.3625` N0 demarcation; `check-prose.py` & `--dupes` EXIT `0`, zero semicolons!)
- `lean/`:
  - `lean-toolchain` (`leanprover/lean4:v4.36.0`)
  - `lakefile.toml` (`warningAsError = true`, `pp.unicode.fun = true`, zero external dependencies!)
  - `lake-manifest.json` (zero external packages!)
  - `ZonotopeRankCliff.lean` + clean modular submodules in `lean/ZonotopeRankCliff/*.lean` covering ALL 5 Parts of Theorem Z1-A!
  - `CheckSignatures.lean`: structural **`eqExprExact`** (exact `Lean.Expr.equal` + `levelParams`, ZERO `partial`, ZERO `unsafe`) checking ALL headline theorems AND core definitions (`sup`, `box`, `Sparse`, `Encloses`, `HasFiniteDistortion`, `CReenc`, `CCoord`, `CSub`, `KernelSupport`, `HellyCondition`, `JdMinusId`), PLUS a **`Lean.collectAxioms` sweep across EVERY constant in `ZonotopeRankCliff`** proving `0` `Classical.choice`, `0` `sorryAx`, `0` `axiomInfo`/`opaqueInfo`, and exact two-way zero-axiom theorem set check!
  - `VerifyAxioms.lean`: `#print axioms` on all public theorems and audited definitions, with cold output saved byte-exact in `data/z1a_lean_axioms_receipt.txt`!
  - **Lean Purity:** ZERO `sorry`, `admit`, `axiom`, `native_decide`, `Float`, `unsafe`, `implemented_by`, `extern`, `partial`, `opaque`, `macro_rules`, `elab_rules`, `elab`, `macro`, `syntax`, `addDecl`, `set_option`, `#eval`, `#reduce`; ZERO `import Lean` outside `CheckSignatures.lean` and `VerifyAxioms.lean`!
  - Cold `LEAN_NUM_THREADS=1 lake build` (`0` warnings), `lake env lean -DwarningAsError=true CheckSignatures.lean`, `lake env lean -DwarningAsError=true VerifyAxioms.lean` (byte-identical to `data/z1a_lean_axioms_receipt.txt`), and `lake env leanchecker --fresh` on `ZonotopeRankCliff`, `CheckSignatures`, AND `VerifyAxioms` ALL EXIT `0`! (And delete `lean/.lake` before final sealing!)
- `vendor/counterfactual_harness/` (`12/12` files ALREADY pre-copied verbatim from `00_context_scout/counterfactual_harness/` INCLUDING MIT `LICENSE` — pin all `12/12` SHA-256 digests!)
- `src/generate_z1a_witnesses.py` & `data/z1a_raw_witnesses.json`:
  - Pure exact-`Fraction` / `int` stdlib Python (`0` binary floats, `0` `float()`, `0` numeric `ast.Div`, `0` `AugAssign(Div/Pow)`, `0` `pow()`, `0` `truediv`, `0` `math`/`numpy`, `0` bare `assert`, `0` producer-authored scores!).
  - Rich, balanced 4-slice benchmark covering ALL 5 Parts of Theorem Z1-A:
    1. `z1a_tri_dichotomy_and_cliff` (obstruction witness panel across `(d, m, k, r)` triples + single-matrix tri-dichotomy separating `C_reenc`, `C_coord`, `C_sub` + `C_coord`/`C_sub` `r < m` failure witnesses)
    2. `z1a_uniform_construction_bound` (constructive rational pivot elimination + maximal-determinant Auerbach basis across exact near-degenerate matrices `(d, k, m)`, verifying exact enclosure AND exact `k`-sparse distortion `<= R + (R+1)(2^n - 2^{max(0,n-k)})` AND unbounded separation vs `C_sub`/`C_coord`!)
    3. `z1a_planar_constant_two` (diamond `= 2` exact lower-bound proof witness + constructive exact rational `beta_U` on diverse near-degenerate planar matrices all achieving exact `<= 2` on ALL breakpoints & extreme rays!)
    4. `z1a_helly_and_jd_minus_id` (exact 1D Helly `iff` positive + negative containment witnesses AND `J_d - I_d` 3-way octagonal separation for `d = 3..10`, showing rank-1 `1x` vs `C_coord`/`C_sub` `d - 1` / `d - r + 1`!)
  - Genuine counterfactual controls (zero synthetic/tautological arms!):
    - **12 distinct decoys** with distinct `(kind, target_case_id)` pairs + exact invertible shifts recovering `12/12` on inverse!
    - **3 genuine equivariance arms** with exact per-arm `base_case_id` coverage sets (zero duplicate rows!):
      1. `column_sign_flip_and_perm` (permuting/negating columns of $G$ leaves $h_G$, rank cliff, Auerbach enclosure, planar $\beta_U$, and 1D Helly exact!)
      2. `row_signed_permutation` (permuting/negating rows of $G$ with matching permutation/sign on $(H, \rho)$ preserves exact enclosure and $k$-sparse distortion!)
      3. `rational_homothety_x64` (scaling $G \mapsto 64 G$ scales $(H, \rho) \mapsto (64 H, 64 \rho)$ with exact $64\times$ support values and **strictly invariant** distortion ratios $\kappa$!)
    - **4 distinct positive controls** (exact verified mathematical anchors across all parts, checked with strict `type(v) is int` on EVERY dimension!).
    - **4 exact-ID Aletheia #175 valid-witness slot fixtures** (e.g. `REENC_VS_SUBSET_SCOPE`, `SPARSE_VS_FULL_SCOPE`, `PLANAR_SUPPORT_VS_AREA_SCOPE`, `RANK1_HELLY_VS_GENERAL_SCOPE`).
- `src/verify_z1a_zonotope.py`:
  - Independent exact-`Fraction` / `int` verifier (zero shared code with generator!) implementing ALL Aletheia #171-#175 + R6 guards:
    - Exact top-level schema & key set check (`INVALID_WITNESS`), `_strict_int` (`type(v) is int`, zero uncaught `KeyError`!),
    - Complete AST zero-float & bare-assert scan on all non-vendor `.py` files (banning non-str-literal `ast.Div`, `ast.AugAssign(Div/Pow)`, non-nonneg-int-const `ast.Pow`, `pow()`, `truediv`, `float`, `complex`, float modules),
    - Raw-string & char-literal-aware Lean hygiene scan (banning all forbidden tokens + `#eval`/`#reduce` + `import Lean` outside `CheckSignatures`/`VerifyAxioms`),
    - `12/12` vendored `counterfactual-harness` SHA-256 lock + live `run_self_test()` + read-only byte-exact `data/z1a_verdict.json` parity + live hard-zero check + `--check-upstream-harness` parity,
    - `AUDIT_LOG.md` SHA-256 pin + mandatory `arXiv:1106.3625` & `FALSIFIED` row integrity + `FALSIFIED_REOPEN` check,
    - Exact canonical `README.md` raw-byte parity + `data/z1a_claims_lock.json` whole-object & transitive dependency digest lock + bidirectional `SHA256SUMS` check,
    - **`50`-case kind-pinned `--fault-test`** covering every single check & gate!
- `r4.sh` (FULL Universal R6 Pass-1 Hardening Standard):
  - **Stage 1 (BEFORE ANY Lean or Python runs):**
    - Reject `[ -e lean/.lake ] || [ -L lean/.lake ]` AND `[ -n "$(find . -type l)" ]` (bans pre-existing `lean/.lake` AND symlinks everywhere!),
    - Strict `SHA256SUMS` format, trailing-newline, forbidden-path, exact pinned manifest line count, bidirectional `find` diff, `shasum --strict -c`,
    - Pin ALL **`N-1`** non-`r4.sh` manifest lines (`grep -v '  r4\.sh$' SHA256SUMS | LC_ALL=C sort -k2 | shasum -a 256`) AND pin pre-run `data/z1a_verdict.json` SHA-256 BEFORE any Lean or Python runs!
  - Set `trap 'rm -rf "$TMPDIR_R4" "$ROOT/lean/.lake"' EXIT` AFTER Stage 1 so `lean/.lake` is ALWAYS auto-cleaned!
  - **Stage 2:** Cold `LEAN_NUM_THREADS=1` `lake build` (`0` warnings) + `lake env lean -DwarningAsError=true CheckSignatures.lean` + `lake env lean -DwarningAsError=true VerifyAxioms.lean` (byte-exact `cmp -s` against `data/z1a_lean_axioms_receipt.txt`) + `lake env leanchecker --fresh ZonotopeRankCliff` & `CheckSignatures` & `VerifyAxioms`, then `rm -rf lean/.lake`!
  - **Stage 3:** 3-mode isolated Python parity (`-I -B`, `-I -O -B`, `-I -B -W error`) + read-only verdict snapshot + CS33_NO_INPUT exit-2 check + `50/50` fault-injection suite!
  - **Stage 4:** Post-run `[ -e lean/.lake ]`, `[ -n "$(find . -type l)" ]`, bidirectional `find` diff, `shasum --strict -c SHA256SUMS`, AND post-run `N-1` `BUNDLE_TREE_SHA` match!
  - Must exit `0` with **`0` stderr bytes**!

---

## 4. Verification & Sealing Checklist Before Finishing

Before returning your final summary:
1. Run `python3 ~/.hermes/team-skills/scripts/check-prose.py` AND `--dupes` on BOTH `README.md` AND `AUDIT_LOG.md` — BOTH MUST EXIT `0` (and confirm `0` non-table lines `>= 400` chars).
2. Run cold `./r4.sh` and confirm EXIT `0`, **`STDERR_BYTES=0`**, `lean/.lake` absent, `__pycache__` absent, `0` symlinks, `0` host-path leaks (`/Users/`, `/home/`).
3. Run `/tmp` Stage-1 canary + mutation probes (resealed verdict, resealed README, pre-seeded `lean/.lake`, nested symlink, `/=`, `pow()`, `1 / name`, `R=true`, copied equiv rows, `#eval`, flipped `AUDIT_LOG.md`) and confirm 100% KILLED, then delete `/tmp` scratch dir!
4. Print a concise summary listing every key file SHA-256, Lean declaration & axiom counts, `CheckSignatures.lean` locked symbols, `counterfactual-harness` exact score & frame count, fault suite count, and cold `./r4.sh` stdout & stderr byte count!
