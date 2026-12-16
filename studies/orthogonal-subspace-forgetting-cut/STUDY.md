# Orthogonal Subspace Forgetting Cut: Exact Algebraic Geometry, Capacity Floors, and Conditioning Failure

Restricting a linear weight update to the orthogonal complement of a prior task subspace preserves every activation on that subspace with zero drift, not merely small drift, because the update kernel annihilates $\operatorname{span}(U)$ identically; the same cleared-denominator projector algebra fixes the exact trade-off between two tasks, forces a strict overlap floor whenever task ranks outgrow the ambient dimension, and exposes where `binary64` orthogonalisation silently leaks forgetting on ill-conditioned bases.

This study formalises and cross-checks that geometry across three independent implementations—a zero-axiom Lean 4 development built strictly on `Init`, an exact `int`/`Fraction` Python verifier with an 80-mutant adversarial rejection suite, and an overflow-checked 128-bit C11 certifier—bound together by byte-identical parity on [`certificate.json`](./certificate.json) (SHA-256 `fdaea3bb1022d2adbd4493fdd7dd6c8b4cdf98c1d1913dc19bcb34d7eb973107`).

## Exact Algebraic Cut

Let $U \in \mathbb{Z}^{d \times r}$ span a rank-$r$ task subspace inside $\mathbb{R}^d$, with symmetric Gram matrix $G = U^\top U$, determinant $\Delta = \det(G) > 0$, and classical adjugate $A = \operatorname{adj}(G)$ satisfying $GA = AG = \Delta I_r$. Working without division via the cleared-denominator projectors
$$P_U = U A U^\top, \qquad P_\perp = \Delta I_d - P_U$$
yields exact integer laws for arbitrary ambient dimension $d$ and arbitrary rank $r$:

- **Scaled projector algebra:** $P_U$ and $P_\perp$ are symmetric, scaled-idempotent ($P_U^2 = \Delta P_U$, $P_\perp^2 = \Delta P_\perp$), mutually orthogonal ($P_U P_\perp = P_\perp P_U = 0$), and satisfy $\operatorname{tr}(P_U) = r\Delta$ and $\operatorname{tr}(P_\perp) = (d - r)\Delta$.
- **Exact zero-forgetting preservation:** For any weight update $\Delta W$ and any prior-task activation $x = U\alpha$, projecting the update to $\Delta W P_\perp$ gives $(\Delta W P_\perp) x = 0$ identically across one or arbitrarily many sequential steps, while decomposing the update energy cleanly into orthogonal channels:
  $$\langle \Delta W P_U, \Delta W P_\perp \rangle_F = 0, \qquad \Delta^2 \|\Delta W\|_F^2 = \|\Delta W P_U\|_F^2 + \|\Delta W P_\perp\|_F^2.$$
- **Two-subspace interference identity and sharpness:** For any two scaled orthogonal projectors $(P, g_P)$ and $(Q, g_Q)$ of ranks $r_A, r_B$ and any scalar weight $c \in \mathbb{Z}$, the quadratic interference objective satisfies the exact cleared-denominator identity (written in normalised form for readability; proved over $\mathbb{Z}$ with denominator $(g_P g_Q)^2$)
  $$2\operatorname{tr}(P) + 2c\operatorname{tr}(Q) - \|P + Q\|_F^2 \;=\; r_A + (2c - 1) r_B - 2\|PQ\|_F^2 \;\le\; r_A + (2c - 1) r_B,$$
  where $\operatorname{tr}(PQ) = \|PQ\|_F^2 \ge 0$ and equality holds if and only if $PQ = 0$. Any non-zero subspace overlap therefore imposes a strict quadratic penalty equal to $2\|PQ\|_F^2$.
- **Dimension pigeonhole capacity floor:** Expanding the complementary projectors gives the exact identity
  $$\|PQ\|_F^2 = (r_A + r_B - d) + \|(I - P)(I - Q)\|_F^2.$$
  Because $\|(I - P)(I - Q)\|_F^2 \ge 0$, overlap is strictly forced whenever $r_A + r_B > d$: no basis choice can make $PQ = 0$, the overlap obeys $\|PQ\|_F^2 \ge r_A + r_B - d$, and the interference objective cannot exceed the capacity ceiling $2d - r_A + (2c - 3) r_B$. Pairwise orthogonal tasks in $\mathbb{R}^d$ must satisfy $\sum_i r_i \le d$, and their projectors sum cleanly into larger orthogonal projectors up to that ceiling.
- **Codimension-1 duality and parametric Läuchli stability:** When $r = d - 1$, $P_\perp$ collapses to the exact rank-1 outer product $n n^\top$ with $\|n\|^2 = \Delta$ (the perpendicular in $\mathbb{R}^2$, the cross product $u_0 \times u_1$ in $\mathbb{R}^3$, and $n_4 = (1, -s, -s, -s)$ on the $4\times 3$ Läuchli family). On the parametric $3\times 2$ and $4\times 3$ Läuchli bases, $\det(G_3) = 2s^2 + 1 > 0$ and $\det(G_4) = 3s^2 + 1 > 0$ for every integer $s$, so exact zero-forgetting holds unconditionally regardless of how large $s$ becomes.

## Where `binary64` Leaks Forgetting

Ill-conditioned task subspaces break floating-point projection well before exact linear independence is lost. At $s = 2^{27} = 134{,}217{,}728$ (where $s^2 = 2^{54}$ exceeds the 53-bit significand of IEEE-754 `binary64`), comparing standard floating-point orthogonalisation against the exact Gram-adjugate projector yields a sharp failure split:

| Basis & Method ($s = 2^{27}$) | Exact $\det(G)$ | Basis / Normal-Eq Diagnostic | Task-A Drift $\|\Delta W P_\perp x\|_2$ |
|---|---:|---|---:|
| $3\times 2$ Läuchli, `binary64` normal eqs | `36028797018963969` | $\operatorname{fl}(g_{00}) = \operatorname{fl}(g_{01}) = 2^{54}$, $\operatorname{fl}(\det G) = 0.0$ (`0x0000000000000000`) | Singular normal equations |
| $3\times 2$ Läuchli, exact Gram-adjugate | `36028797018963969` | $P_\perp = n_3 n_3^\top$, $\|n_3\|^2 = 2s^2 + 1$ | Exact `0` |
| $4\times 3$ Läuchli, `binary64` CGS | `54043195528445953` | $|q_1 \cdot q_2| = 5.000000000000 \times 10^{-1}$ (`0x3fdffffffffffffe`) | `8.170067319184e+00` (`0x40205713104c0736`) |
| $4\times 3$ Läuchli, `binary64` MGS | `54043195528445953` | $|q_1 \cdot q_2| = 1.110223024625 \times 10^{-16}$ (`0x3ca0000000000000`) | `6.928203230276e+00` (`0x401bb67ae8584ca7`) |
| $4\times 3$ Läuchli, exact Gram-adjugate | `54043195528445953` | $P_\perp = n_4 n_4^\top$, $\|n_4\|^2 = 3s^2 + 1$ | Exact `0` |

The Modified Gram–Schmidt row is the subtle part of the control: its computed basis vectors appear nearly orthonormal ($|q_1 \cdot q_2| \approx 1.11 \times 10^{-16}$), yet applying $x - Q(Q^\top x)$ to $x = U\alpha$ still loses the $O(1)$ components against the $O(s)$ leading coordinate and leaks $6.928$ of activation drift onto Task A. Checking basis orthogonality alone therefore misses catastrophic forgetting under severe conditioning unless the projector is evaluated cleanly or stabilised with exact / higher-precision arithmetic.

## Verification Stack

1. **Lean 4 formal kernel ([`lean/OrthogonalForgettingCert.lean`](./lean/OrthogonalForgettingCert.lean)):**
   - Pure `Init` (`prelude` plus six targeted `Init.*` modules; zero `Mathlib`, zero `sorry`/`admit`/`axiom`/`native_decide`, zero warnings) on `leanprover/lean4:v4.36.0`.
   - **72 universally quantified public theorems** grouped across arbitrary-$d$ projector algebra (14), arbitrary-$(d, r)$ Gram-adjugate laws (10), two-subspace interference identities and sharpness bounds (15), dimension pigeonhole floors and impossibility certificates (11), and explicit $d = 2, 3$ duality plus all-$s$ Läuchli stability (22).
   - Verified with `lake build`, `leanchecker --fresh OrthogonalForgettingCert` (peak RSS `139.3 MiB`), and `#print axioms` confirming `0` axiom dependencies across all 72 theorems (`[]`).
2. **Python exact verifier ([`python/verify_orthogonal_forgetting.py`](./python/verify_orthogonal_forgetting.py)):**
   - Pure Python 3 standard library (`int` and `fractions.Fraction`), zero bare `assert` statements, read-only by default (only writes `certificate.json` when `--write` is passed).
   - Independently checks 6 exact projection witnesses (including $s = 2^{27}$ Läuchli $3\times 2$ and $4\times 3$ with 35-digit Pythagorean Frobenius squares), 7 two-subspace interference and pigeonhole witnesses across $c \in \{-2, 0, 1, 3\}$ (covering orthogonal tightness, partial overlap, exact floor attainment at `tr(PQ) = 1` and `2`, and strictly positive complement slack at `tr(PQ) = 23/12` and `46/21`), a non-block-diagonal 3-task orthogonal decomposition of $\mathbb{R}^5$ ($2 + 1 + 2 = 5$), and the `binary64` Läuchli controls.
   - Passes isolated parity across `python3 -I -B`, `python3 -I -O -B`, and `python3 -I -B -W error`, and rejects **80/80 adversarial mutants** (`0` false accepts) spanning projector corruption, Task-A drift leaks, forged sub-floor overlap, singular bases, control tampering, and JSON schema/type traps.
3. **C11 exact certifier and benchmark ([`src/orthogonal_forgetting_cert.c`](./src/orthogonal_forgetting_cert.c)):**
   - Strict `-std=c11 -Wall -Wextra -Werror -pedantic` using overflow-checked 128-bit integer arithmetic (`__extension__ typedef __int128`) and standard IEEE-754 `binary64`.
   - Compiles cleanly and reproduces [`certificate.json`](./certificate.json) **byte-for-byte** (`21,030` bytes) under both `-O3` and `-O1 -g -fsanitize=address,undefined`.
   - Includes an un-hoistable `timespec_get` throughput benchmark (`--bench`) guarded by a `volatile` input barrier and rolling FNV-1a checksum across every iteration (~26,150 full verification sweeps/sec, ~38.2 µs/sweep at `-O3` over 5,000 sweeps).

## Reproducing All Checks

From this directory:

```bash
CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 ./check.sh
```

`check.sh` runs the pure-`Init` token check, `lake build`, `leanchecker --fresh`, `#print axioms` across all 72 theorems, Python AST zero-assert check, 3-mode `-I` parity plus the 80-mutant suite, C11 `-O3` and ASan/UBSan builds, byte-identical `cmp` parity against `certificate.json`, and the C11 throughput benchmark, cleaning temporary build directories on exit and printing `ALL_CHECKS_PASS=1`.

## Scope and Limits

Every theorem here governs exact linear maps $x \mapsto Wx$ and first-order linearised tangent updates on fixed subspaces. In multi-layer nonlinear networks, updating an upstream layer shifts the input distribution seen by downstream layers even when the upstream weight change sits strictly inside its own input nullspace; likewise, finite-rank empirical subspace estimates taken from finite mini-batches incur approximation error outside the captured span. Those nonlinear and statistical drift channels sit outside what exact single-layer projector algebra can eliminate on its own.
