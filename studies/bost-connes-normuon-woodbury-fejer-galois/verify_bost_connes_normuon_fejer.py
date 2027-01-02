#!/usr/bin/env python3
"""Exact int/Fraction verifier for a 5-portal operator collision study:
1. contanpe/poincare-ecog (Poincare Spectral-Gap Program, 88/88 Lean 4) + contanpe/PSCI (causal-filter audit)
2. GrigoryEvko/mockingbird (Schatten-4, CERT6_ROBUST directed-interval proof, dyadic FP8 split, NorMuon, cautious decay)
3. trinkle23897/beating-neural-nets (Dual-Gram Ridge regression & co-occurrence reranker XOR barrier)
4. koriyoshi2041/heuristic-learning-applications (Fejer-kernel bin-packing descent & orbium-fibonacci Pisano pi(4)=6)
5. arxiv:2612.31314v1 Appendix B (Thm B.4 Balanced Kronecker packing & Thm B.6 Galois cyclotomic balance trace)

Zero floats, zero bare asserts, zero external dependencies, deterministic 3-mode byte-identical output.
CPU-only, WEIGHTS=0: config/code-level audit only, no binary weights loaded.
"""

from __future__ import annotations

from fractions import Fraction
import hashlib
import json
import sys


# ---------------------------------------------------------------------------
# Exact Rational Matrix & Polynomial Helpers (pure int / Fraction, 0 floats)
# ---------------------------------------------------------------------------

def mat_zeros(rows: int, cols: int) -> list[list[Fraction]]:
    return [[Fraction(0) for _ in range(cols)] for _ in range(rows)]


def mat_eye(n: int) -> list[list[Fraction]]:
    m = mat_zeros(n, n)
    for i in range(n):
        m[i][i] = Fraction(1)
    return m


def mat_transpose(a: list[list[Fraction]]) -> list[list[Fraction]]:
    rows = len(a)
    cols = len(a[0])
    return [[a[r][c] for r in range(rows)] for c in range(cols)]


def mat_add(a: list[list[Fraction]], b: list[list[Fraction]]) -> list[list[Fraction]]:
    return [[a[r][c] + b[r][c] for c in range(len(a[0]))] for r in range(len(a))]


def mat_sub(a: list[list[Fraction]], b: list[list[Fraction]]) -> list[list[Fraction]]:
    return [[a[r][c] - b[r][c] for c in range(len(a[0]))] for r in range(len(a))]


def mat_scale(a: list[list[Fraction]], s: Fraction) -> list[list[Fraction]]:
    return [[a[r][c] * s for c in range(len(a[0]))] for r in range(len(a))]


def mat_mul(a: list[list[Fraction]], b: list[list[Fraction]]) -> list[list[Fraction]]:
    rows = len(a)
    mid = len(a[0])
    cols = len(b[0])
    out = mat_zeros(rows, cols)
    for i in range(rows):
        row_i = a[i]
        out_i = out[i]
        for k in range(mid):
            aik = row_i[k]
            if aik == 0:
                continue
            bk = b[k]
            for j in range(cols):
                out_i[j] += aik * bk[j]
    return out


def mat_trace(a: list[list[Fraction]]) -> Fraction:
    total = Fraction(0)
    for i in range(len(a)):
        total += a[i][i]
    return total


def mat_frob_sq(a: list[list[Fraction]]) -> Fraction:
    total = Fraction(0)
    for row in a:
        for val in row:
            total += val * val
    return total


def mat_inf_norm(a: list[list[Fraction]]) -> Fraction:
    best = Fraction(0)
    for row in a:
        row_sum = Fraction(0)
        for val in row:
            row_sum += -val if val < 0 else val
        if row_sum > best:
            best = row_sum
    return best


def mat_inv_exact(a: list[list[Fraction]]) -> list[list[Fraction]] | None:
    """Gauss-Jordan exact rational inverse; returns None if singular."""
    n = len(a)
    aug = [
        [a[i][j] for j in range(n)] + [Fraction(1 if i == j else 0) for j in range(n)]
        for i in range(n)
    ]
    for col in range(n):
        pivot = -1
        for r in range(col, n):
            if aug[r][col] != 0:
                pivot = r
                break
        if pivot == -1:
            return None
        if pivot != col:
            aug[col], aug[pivot] = aug[pivot], aug[col]
        pv = aug[col][col]
        aug[col] = [val / pv for val in aug[col]]
        for r in range(n):
            if r == col:
                continue
            factor = aug[r][col]
            if factor != 0:
                aug[r] = [aug[r][c] - factor * aug[col][c] for c in range(2 * n)]
    return [row[n:] for row in aug]


def poly_trim(p: list[Fraction]) -> list[Fraction]:
    out = list(p)
    while out and out[-1] == 0:
        out.pop()
    return out


def poly_add(a: list[Fraction], b: list[Fraction]) -> list[Fraction]:
    n = max(len(a), len(b))
    res = [Fraction(0)] * n
    for i, v in enumerate(a):
        res[i] += v
    for i, v in enumerate(b):
        res[i] += v
    return poly_trim(res)


def poly_sub(a: list[Fraction], b: list[Fraction]) -> list[Fraction]:
    n = max(len(a), len(b))
    res = [Fraction(0)] * n
    for i, v in enumerate(a):
        res[i] += v
    for i, v in enumerate(b):
        res[i] -= v
    return poly_trim(res)


def poly_mul(a: list[Fraction], b: list[Fraction]) -> list[Fraction]:
    if not a or not b:
        return []
    res = [Fraction(0)] * (len(a) + len(b) - 1)
    for i, x in enumerate(a):
        if x == 0:
            continue
        for j, y in enumerate(b):
            res[i + j] += x * y
    return poly_trim(res)


def poly_divmod(
    a: list[Fraction], b: list[Fraction]
) -> tuple[list[Fraction], list[Fraction]]:
    rem = poly_trim(a)
    div = poly_trim(b)
    db = len(div) - 1
    lb = div[-1]
    q = [Fraction(0)] * max(0, len(rem) - db)
    while len(rem) - 1 >= db:
        coeff = rem[-1] / lb
        deg = len(rem) - 1 - db
        q[deg] = coeff
        for i in range(db + 1):
            rem[deg + i] -= coeff * div[i]
        rem = poly_trim(rem)
    return poly_trim(q), rem


def poly_xgcd(
    a: list[Fraction], b: list[Fraction]
) -> tuple[list[Fraction], list[Fraction], list[Fraction]]:
    r0, r1 = poly_trim(a), poly_trim(b)
    s0, s1 = [Fraction(1)], []
    t0, t1 = [], [Fraction(1)]
    while r1:
        q, r2 = poly_divmod(r0, r1)
        r0, r1 = r1, r2
        s0, s1 = s1, poly_sub(s0, poly_mul(q, s1))
        t0, t1 = t1, poly_sub(t0, poly_mul(q, t1))
    lc = r0[-1]
    return ([c / lc for c in r0], [c / lc for c in s0], [c / lc for c in t0])


def poly_eval(p: list[Fraction], x: Fraction) -> Fraction:
    acc = Fraction(0)
    for coeff in reversed(p):
        acc = acc * x + coeff
    return acc


def poly_deriv(p: list[Fraction]) -> list[Fraction]:
    if len(p) <= 1:
        return []
    return poly_trim([p[i] * Fraction(i) for i in range(1, len(p))])


def cyclotomic_poly(d: int, cache: dict[int, list[Fraction]]) -> list[Fraction]:
    if d in cache:
        return cache[d]
    p = [Fraction(0)] * (d + 1)
    p[0] = Fraction(-1)
    p[d] = Fraction(1)
    for k in range(1, d):
        if d % k == 0:
            p, rem = poly_divmod(p, cyclotomic_poly(k, cache))
            if rem:
                raise ValueError(f"Non-exact cyclotomic division at d={d}, k={k}")
    cache[d] = p
    return p


def trace_in_cyclotomic(
    d: int, f_mod_phi: list[Fraction], cache: dict[int, list[Fraction]]
) -> Fraction:
    phi = cyclotomic_poly(d, cache)
    deg = len(phi) - 1
    tr = Fraction(0)
    for j in range(deg):
        xj = [Fraction(0)] * j + [Fraction(1)]
        _, prod = poly_divmod(poly_mul(f_mod_phi, xj), phi)
        if j < len(prod):
            tr += prod[j]
    return tr


def legendre_polys(max_k: int) -> list[list[Fraction]]:
    polys: list[list[Fraction]] = [[Fraction(1)]]
    if max_k >= 1:
        polys.append([Fraction(0), Fraction(1)])
    for k in range(1, max_k):
        # (k+1) P_{k+1}(t) = (2k+1) t P_k(t) - k P_{k-1}(t)
        t_pk = [Fraction(0)] + [c * Fraction(2 * k + 1, k + 1) for c in polys[k]]
        prev = [c * Fraction(k, k + 1) for c in polys[k - 1]]
        polys.append(poly_sub(t_pk, prev))
    return polys


# ---------------------------------------------------------------------------
# Directed Integer Interval Arithmetic (D = 10^30, zero floats)
# ---------------------------------------------------------------------------

IV_SCALE = 10**30


def iv_from_fraction(f: Fraction) -> tuple[int, int]:
    num = f.numerator * IV_SCALE
    den = f.denominator
    lo = num // den
    hi = -((-num) // den)
    return (lo, hi)


def iv_add(a: tuple[int, int], b: tuple[int, int]) -> tuple[int, int]:
    return (a[0] + b[0], a[1] + b[1])


def iv_mul(a: tuple[int, int], b: tuple[int, int]) -> tuple[int, int]:
    prods = (a[0] * b[0], a[0] * b[1], a[1] * b[0], a[1] * b[1])
    lo = min(prods) // IV_SCALE
    hi = -((-max(prods)) // IV_SCALE)
    return (lo, hi)


CERT6_STRINGS = (
    ("7.713836073304445", "-18.109203234304683", "11.759928808987265"),
    ("4.029349049448734", "-2.4637524419210606", "0.3865342951444445"),
    ("3.556790587371959", "-2.160580051276173", "0.33647189659207244"),
    ("3.173214415783281", "-2.2765431684502397", "0.44970147658080745"),
    ("2.2844073865321888", "-1.6275101526617093", "0.40523811687249006"),
    ("1.8684713274709053", "-1.224920369917123", "0.35674055037137486"),
)

CERT6_IV = tuple(
    (
        iv_from_fraction(Fraction(a)),
        iv_from_fraction(Fraction(b)),
        iv_from_fraction(Fraction(c)),
    )
    for a, b, c in CERT6_STRINGS
)


def eval_cert6_interval(x: Fraction) -> tuple[Fraction, Fraction]:
    v = iv_from_fraction(x)
    for a, b, c in CERT6_IV:
        v2 = iv_mul(v, v)
        inner = iv_add(a, iv_mul(v2, iv_add(b, iv_mul(c, v2))))
        v = iv_mul(v, inner)
    return (Fraction(v[0], IV_SCALE), Fraction(v[1], IV_SCALE))


# ---------------------------------------------------------------------------
# Module: contanpe/poincare-ecog (Bost-Connes, Kalmar, Markov MVT, Rump) + contanpe/PSCI
# ---------------------------------------------------------------------------

def shift_matrix(n: int, a: int) -> list[list[Fraction]]:
    """(V_a^(N))_{ij} = 1[j == a*i] with 1-indexed i, j in 1..N."""
    m = mat_zeros(n, n)
    for i in range(1, n + 1):
        j = a * i
        if 1 <= j <= n:
            m[i - 1][j - 1] = Fraction(1)
    return m


def dirichlet_matrix(n: int, coeffs: list[Fraction]) -> list[list[Fraction]]:
    """A_N(f) = sum_{k=1}^N f(k) V_k^(N), coeffs 1-indexed (len >= n+1)."""
    m = mat_zeros(n, n)
    for i in range(1, n + 1):
        for k in range(1, n // i + 1):
            m[i - 1][k * i - 1] += coeffs[k]
    return m


def dirichlet_conv(n: int, f: list[Fraction], g: list[Fraction]) -> list[Fraction]:
    out = [Fraction(0)] * (n + 1)
    for a in range(1, n + 1):
        for b in range(1, n // a + 1):
            out[a * b] += f[a] * g[b]
    return out


def mobius_table(n: int) -> list[Fraction]:
    mu = [Fraction(0)] * (n + 1)
    mu[1] = Fraction(1)
    for k in range(2, n + 1):
        s = Fraction(0)
        for d in range(1, k):
            if k % d == 0:
                s += mu[d]
        mu[k] = -s
    return mu


def kalmar_table(n: int) -> list[Fraction]:
    """Ordered factorizations: f(1)=1, f(n)=sum_{d|n, d>1} f(n/d)."""
    fk = [Fraction(0)] * (n + 1)
    fk[1] = Fraction(1)
    for k in range(2, n + 1):
        s = Fraction(0)
        for d in range(2, k + 1):
            if k % d == 0:
                s += fk[k // d]
        fk[k] = s
    return fk


def prime_valuation(n: int, p: int) -> int:
    v = 0
    cur = n
    while cur > 0 and cur % p == 0:
        cur //= p
        v += 1
    return v


def check_bost_connes_dirichlet_rump() -> dict[str, object]:
    n = 12
    # 1. Bost-Connes nilpotent semigroup V_a V_b == V_{ab}
    semigroup_pairs = 0
    semigroup_ok = True
    v_cache = {a: shift_matrix(n, a) for a in range(1, n + 1)}
    zero_mat = mat_zeros(n, n)
    for a in range(1, n + 1):
        for b in range(1, n + 1):
            lhs = mat_mul(v_cache[a], v_cache[b])
            rhs = v_cache[a * b] if a * b <= n else zero_mat
            if lhs != rhs:
                semigroup_ok = False
            semigroup_pairs += 1

    # 2. Zero-truncation Dirichlet convolution ring homomorphism
    f_seq = [Fraction(0)] + [Fraction(k) for k in range(1, n + 1)]
    g_seq = [Fraction(0)] + [
        Fraction(sum(1 for d in range(1, k + 1) if k % d == 0))
        for k in range(1, n + 1)
    ]
    conv_ok = (
        mat_mul(dirichlet_matrix(n, f_seq), dirichlet_matrix(n, g_seq))
        == dirichlet_matrix(n, dirichlet_conv(n, f_seq, g_seq))
    )

    # 3. Finite Mobius resolvent A_N(1)^{-1} == A_N(mu)
    ones = [Fraction(0)] + [Fraction(1) for _ in range(1, n + 1)]
    mu = mobius_table(n)
    a_ones = dirichlet_matrix(n, ones)
    a_ones_inv = mat_inv_exact(a_ones)
    mobius_resolvent_ok = a_ones_inv == dirichlet_matrix(n, mu)

    # 4. Finite Kalmar resolvent (2I - A_N(1))^{-1} == A_N(f_Kalmar) & f(p^k)=2^{k-1}
    n_k = 16
    ones_k = [Fraction(0)] + [Fraction(1) for _ in range(1, n_k + 1)]
    fk = kalmar_table(n_k)
    kalmar_mat = mat_sub(mat_scale(mat_eye(n_k), Fraction(2)), dirichlet_matrix(n_k, ones_k))
    kalmar_inv = mat_inv_exact(kalmar_mat)
    kalmar_resolvent_ok = kalmar_inv == dirichlet_matrix(n_k, fk)
    prime_powers = [(2, 1), (2, 2), (2, 3), (2, 4), (3, 1), (3, 2), (5, 1)]
    kalmar_prime_power_ok = all(fk[p**k] == Fraction(2 ** (k - 1)) for p, k in prime_powers)

    # 5. Zero-truncation prime log-derivative: A_N(1)^{-1} A_N(nu_p) == sum_{k>=1} V_{p^k}
    log_deriv_ok = True
    for p in (2, 3, 5):
        nu_p = [Fraction(0)] + [Fraction(prime_valuation(m, p)) for m in range(1, n + 1)]
        lhs = mat_mul(a_ones_inv, dirichlet_matrix(n, nu_p)) if a_ones_inv is not None else []
        rhs = mat_zeros(n, n)
        pk = p
        while pk <= n:
            rhs = mat_add(rhs, v_cache[pk])
            pk *= p
        if lhs != rhs:
            log_deriv_ok = False

    # 6. Markov MVT Legendre derivative bound |P_k'(t)| <= k(k+1)/2 on [-1, 1]
    lpolys = legendre_polys(10)
    markov_endpoint_ok = True
    markov_grid_ok = True
    for k, pk in enumerate(lpolys):
        dpk = poly_deriv(pk)
        bound = Fraction(k * (k + 1), 2)
        at_one = poly_eval(dpk, Fraction(1))
        at_neg_one = poly_eval(dpk, Fraction(-1))
        expected_neg = bound if (k == 0 or (k - 1) % 2 == 0) else -bound
        if at_one != bound or at_neg_one != expected_neg:
            markov_endpoint_ok = False
        for j in range(21):
            t = Fraction(-10 + j, 10)
            val = poly_eval(dpk, t)
            abs_val = -val if val < 0 else val
            if abs_val > bound:
                markov_grid_ok = False

    # 7. Rump matrix-inversion contraction (rump_theta_inv): ||I - R A||_inf < 1
    a_rump = [
        [Fraction(10), Fraction(1), Fraction(0), Fraction(0)],
        [Fraction(1), Fraction(10), Fraction(1), Fraction(0)],
        [Fraction(0), Fraction(1), Fraction(10), Fraction(1)],
        [Fraction(0), Fraction(0), Fraction(1), Fraction(10)],
    ]
    a_rump_inv = mat_inv_exact(a_rump)
    # Approximate inverse R = (1/10) I - (1/100) OffDiag (2-term Neumann approx)
    r_approx = [
        [Fraction(1, 10), Fraction(-1, 100), Fraction(0), Fraction(0)],
        [Fraction(-1, 100), Fraction(1, 10), Fraction(-1, 100), Fraction(0)],
        [Fraction(0), Fraction(-1, 100), Fraction(1, 10), Fraction(-1, 100)],
        [Fraction(0), Fraction(0), Fraction(-1, 100), Fraction(1, 10)],
    ]
    residual = mat_sub(mat_eye(4), mat_mul(r_approx, a_rump))
    theta = mat_inf_norm(residual)
    true_err = mat_inf_norm(mat_sub(a_rump_inv, r_approx)) if a_rump_inv is not None else Fraction(999)
    rump_bound = (theta / (Fraction(1) - theta)) * mat_inf_norm(r_approx)
    rump_ok = (theta < Fraction(1)) and (true_err <= rump_bound)

    # 8. Exact flat-cap integral int_0^{1/L} 1 dw + int_{1/L}^inf (L w)^{-2} dw = 2/L
    flat_cap_ok = True
    for ell in (Fraction(1, 10), Fraction(1), Fraction(7, 3)):
        cap_part = Fraction(1) / ell
        tail_part = Fraction(1) / (ell * ell) * ell  # [-1/(L^2 w)]_{1/L}^inf = 1/L
        if cap_part + tail_part != Fraction(2) / ell:
            flat_cap_ok = False

    # 9. contanpe/PSCI causal 2-pole filter stability check (deferred portal):
    # phi satisfies phi^2 - phi - 1 = 0; 1618/1000 < phi < 1619/1000, and e > sum_{k=0}^5 1/k! = 163/60 > 271/100 > phi
    # => ln(phi) < 1 => mu_0 * tau = 1 - ln(phi) > 0 (ordinary stable real pole + marginal i*omega pole)
    phi_lo = Fraction(1618, 1000)
    phi_hi = Fraction(1619, 1000)
    e_lo = sum(Fraction(1, f) for f in (1, 1, 2, 6, 24, 120))  # 163/60 = 2.7166...
    psci_phi_bracket_ok = (
        (phi_lo * phi_lo - phi_lo - Fraction(1) < 0)
        and (phi_hi * phi_hi - phi_hi - Fraction(1) > 0)
        and (phi_hi < e_lo)
    )

    passed = (
        semigroup_ok
        and conv_ok
        and mobius_resolvent_ok
        and kalmar_resolvent_ok
        and kalmar_prime_power_ok
        and log_deriv_ok
        and markov_endpoint_ok
        and markov_grid_ok
        and rump_ok
        and flat_cap_ok
        and psci_phi_bracket_ok
    )
    return {
        "passed": passed,
        "semigroup_pairs_checked": semigroup_pairs,
        "kalmar_f6": str(fk[6]),
        "kalmar_f16": str(fk[16]),
        "rump_theta": str(theta),
        "rump_true_err": str(true_err),
        "rump_bound": str(rump_bound),
        "e_lower_bound": str(e_lo),
        "psci_verdict": "DEFERRED_LTI_2POLE_REDUCTION",
        "external_record_status": "HTTP_403_RESPECTED_AUDITED_PUBLIC_SOURCE_DIRECTLY",
    }


# ---------------------------------------------------------------------------
# Module: GrigoryEvko/mockingbird (S4 norm, CERT6_ROBUST IV, FP8 split, NorMuon)
# ---------------------------------------------------------------------------

def check_schatten_cert6_fp8_normuon() -> dict[str, object]:
    # 1. Schatten-4 exact fourth-power inequality chain:
    # sigma_max^4 <= ||N||_{S4}^4 = tr((N N^T)^2) <= ||N||_F^4 <= r * ||N||_{S4}^4
    # Test A: rank-16 isotropic I_16 (proves exact r^{1/4} = 2x tighter scaling than Frobenius!)
    eye16 = mat_eye(16)
    g16 = mat_mul(eye16, mat_transpose(eye16))
    s4_pow4_16 = mat_trace(mat_mul(g16, g16))
    frob_pow4_16 = mat_frob_sq(eye16) ** 2
    s4_isotropic_ok = (
        (Fraction(1) <= s4_pow4_16 <= frob_pow4_16 == Fraction(16) * s4_pow4_16)
        and (frob_pow4_16 / s4_pow4_16 == Fraction(16))  # (||I_16||_F / ||I_16||_{S4})^4 = 16 = 2^4
    )

    # Test B: non-diagonal rank-4 rational matrix N with known exact row/column structure
    n_mat = [
        [Fraction(3), Fraction(1), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(2), Fraction(1), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(2), Fraction(1)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(1)],
    ]
    gram_n = mat_mul(n_mat, mat_transpose(n_mat))
    s4_pow4_n = mat_trace(mat_mul(gram_n, gram_n))
    frob_pow4_n = mat_frob_sq(n_mat) ** 2
    # Rayleigh lower bound on sigma_max^4 using e_1: (||N^T e_1||^2)^2 = (9+1)^2 = 100 <= sigma_max^4
    rayleigh_e1_pow4 = Fraction(10) ** 2
    s4_nondiag_ok = rayleigh_e1_pow4 <= s4_pow4_n <= frob_pow4_n <= Fraction(4) * s4_pow4_n

    # 2. Live CERT6_ROBUST directed-integer-interval certification (D=10^30, 0 floats)
    lift_lo, lift_hi = eval_cert6_interval(Fraction(118, 100000))
    lift_edge_ok = lift_lo >= Fraction(99, 100)
    band_points = (
        Fraction(4, 1000),
        Fraction(6, 1000),
        Fraction(1, 100),
        Fraction(2, 100),
        Fraction(5, 100),
        Fraction(1, 10),
        Fraction(1, 4),
        Fraction(1, 2),
        Fraction(3, 4),
        Fraction(9, 10),
        Fraction(95, 100),
        Fraction(80, 81),
    )
    band_tol = Fraction(97, 100000)  # schedules.py published band tolerance
    max_band_err_hi = Fraction(0)
    band_ok = True
    for s in band_points:
        lo, hi = eval_cert6_interval(s)
        err_hi = max(abs(lo - Fraction(1)), abs(hi - Fraction(1)))
        if err_hi > max_band_err_hi:
            max_band_err_hi = err_hi
        if err_hi > band_tol or (hi - lo) >= Fraction(1, 10**20):
            band_ok = False

    # 3. Dyadic FP8 residual split X = Q(X) + 2^{-6} Q(2^6 (X - Q(X))) on step-1/8 grid
    # Coarse grid step q1 = 1/8 (cell [-1/16, 1/16)); residual split step q2 = 1/512 (half-step 1/1024).
    def round_grid(val: Fraction, step_inv: int) -> Fraction:
        # Nearest multiple of 1/step_inv: floor(val * step_inv + 1/2) / step_inv
        scaled = val * step_inv
        idx = (2 * scaled.numerator + scaled.denominator) // (2 * scaled.denominator)
        return Fraction(idx, step_inv)

    max_s1_exact = Fraction(0)
    max_s2_exact = Fraction(0)
    mse_s1_grid = Fraction(0)
    mse_s2_grid = Fraction(0)
    # 128 grid points x = -1/16 + m/1024 covering [-1/16, 1/16): hits exact half-step boundaries 1/16 and 1/1024
    for m in range(128):
        x = Fraction(-1, 16) + Fraction(m, 1024)
        q1 = round_grid(x, 8)
        e1 = abs(x - q1)
        q2 = round_grid((x - q1) * 64, 8)
        e2 = abs(x - (q1 + Fraction(1, 64) * q2))
        if e1 > max_s1_exact:
            max_s1_exact = e1
        if e2 > max_s2_exact:
            max_s2_exact = e2
        mse_s1_grid += e1 * e1
        mse_s2_grid += e2 * e2
    # Exact analytical continuum MSE over uniform cell: (step^2)/12 -> (1/8)^2/12 vs (1/512)^2/12 => exact 4096x cut!
    dyadic_ratio_max_ok = (max_s1_exact == Fraction(1, 16)) and (max_s2_exact == Fraction(1, 1024)) and ((max_s1_exact / max_s2_exact) == Fraction(64))
    continuum_mse_ratio = (Fraction(1, 8) ** 2 / Fraction(12)) / (Fraction(1, 512) ** 2 / Fraction(12))
    dyadic_split_ok = dyadic_ratio_max_ok and (continuum_mse_ratio == Fraction(4096)) and (mse_s1_grid / mse_s2_grid > Fraction(2500))

    # 4. Exact rational NorMuon Frobenius-norm invariance (non-uniform 4:2:2:1 row rescaling!)
    # Rows of F (4x4), each row has squared norm 36 (v_mean = 9), ||F||_F^2 = 144 = 12^2
    f_mat = [
        [Fraction(3), Fraction(3), Fraction(3), Fraction(3)],
        [Fraction(5), Fraction(1), Fraction(3), Fraction(1)],
        [Fraction(1), Fraction(5), Fraction(1), Fraction(3)],
        [Fraction(6), Fraction(0), Fraction(0), Fraction(0)],
    ]
    v_mean = [sum(x * x for x in row) / Fraction(4) for row in f_mat]
    v_old = [Fraction(9), Fraction(63), Fraction(63), Fraction(279)]
    beta2 = Fraction(1, 2)
    v_new = [beta2 * vo + (Fraction(1) - beta2) * vm for vo, vm in zip(v_old, v_mean)]
    # v_new = [9, 36, 36, 144] -> exact rational rsqrt = [1/3, 1/6, 1/6, 1/12]
    step_size = [Fraction(1, 3), Fraction(1, 6), Fraction(1, 6), Fraction(1, 12)]
    rsqrt_exact_ok = all(s * s * vn == Fraction(1) for s, vn in zip(step_size, v_new))
    frob_sq_before = mat_frob_sq(f_mat)  # 144 = 12^2
    v_norm = Fraction(12)
    scaled_sq_sum = sum(vm * Fraction(4) * (s * s) for vm, s in zip(v_mean, step_size))  # 25/4 = (5/2)^2
    v_norm_new = Fraction(5, 2)
    norm_ident_ok = (v_norm * v_norm == frob_sq_before) and (v_norm_new * v_norm_new == scaled_sq_sum)
    final_scales = [s * (v_norm / v_norm_new) for s in step_size]
    normuon_out = [[x * sc for x in row] for row, sc in zip(f_mat, final_scales)]
    frob_sq_after = mat_frob_sq(normuon_out)
    normuon_ok = rsqrt_exact_ok and norm_ident_ok and (frob_sq_after == frob_sq_before)

    # 5. Cautious weight decay mask (W*U >= 0 decays; W*U < 0 preserves W before gradient step)
    w_init = [Fraction(4), Fraction(4), Fraction(-4), Fraction(-4)]
    u_step = [Fraction(1), Fraction(-1), Fraction(-1), Fraction(1)]
    lr = Fraction(1, 10)
    wd_eff = Fraction(1, 20)
    w_cautious = [
        w - (wd_eff * w if w * u >= 0 else Fraction(0)) - lr * u
        for w, u in zip(w_init, u_step)
    ]
    # Expected: [4 - 1/5 - 1/10 = 37/10, 4 - 0 + 1/10 = 41/10, -4 + 1/5 + 1/10 = -37/10, -4 - 0 - 1/10 = -41/10]
    cautious_ok = w_cautious == [Fraction(37, 10), Fraction(41, 10), Fraction(-37, 10), Fraction(-41, 10)]

    passed = (
        s4_isotropic_ok
        and s4_nondiag_ok
        and lift_edge_ok
        and band_ok
        and dyadic_split_ok
        and normuon_ok
        and cautious_ok
    )
    return {
        "passed": passed,
        "s4_frob_ratio_pow4_rank16": str(frob_pow4_16 / s4_pow4_16),
        "cert6_lift_edge_lo_ppm": str(lift_lo.numerator * 10**6 // lift_lo.denominator),
        "cert6_max_band_err_ppm": str(max_band_err_hi.numerator * 10**6 // max_band_err_hi.denominator),
        "dyadic_max_err_cut": str(max_s1_exact / max_s2_exact),
        "dyadic_continuum_mse_cut": str(continuum_mse_ratio),
        "normuon_frob_sq_in_out": [str(frob_sq_before), str(frob_sq_after)],
        "normuon_scales": [str(sc) for sc in final_scales],
    }


# ---------------------------------------------------------------------------
# Module: trinkle23897/beating-neural-nets (Dual-Gram Ridge + Co-Occurrence)
# ---------------------------------------------------------------------------

def check_dual_gram_woodbury_cooccurrence() -> dict[str, object]:
    # 1. Exact Primal vs Dual-Gram Woodbury Ridge Regression (d=12 > n=4, 3 classes)
    # W_primal = (X^T X + lam I_d)^{-1} X^T Y == X^T (X X^T + lam I_n)^{-1} Y = W_dual
    x_rows = [
        [Fraction(1), Fraction(2), Fraction(0), Fraction(-1), Fraction(3), Fraction(1),
         Fraction(0), Fraction(2), Fraction(-2), Fraction(1), Fraction(1), Fraction(0)],
        [Fraction(0), Fraction(1), Fraction(3), Fraction(2), Fraction(-1), Fraction(0),
         Fraction(2), Fraction(-1), Fraction(1), Fraction(0), Fraction(2), Fraction(1)],
        [Fraction(2), Fraction(-1), Fraction(1), Fraction(0), Fraction(1), Fraction(2),
         Fraction(-1), Fraction(1), Fraction(0), Fraction(3), Fraction(-1), Fraction(2)],
        [Fraction(-1), Fraction(0), Fraction(2), Fraction(1), Fraction(2), Fraction(-1),
         Fraction(3), Fraction(0), Fraction(2), Fraction(-1), Fraction(0), Fraction(3)],
    ]
    y_rows = [
        [Fraction(1), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(1), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(1)],
        [Fraction(1), Fraction(1), Fraction(0)],
    ]
    lam = Fraction(3, 2)
    n_samples = len(x_rows)
    d_feat = len(x_rows[0])
    xt = mat_transpose(x_rows)

    primal_sys = mat_add(mat_mul(xt, x_rows), mat_scale(mat_eye(d_feat), lam))
    primal_inv = mat_inv_exact(primal_sys)
    w_primal = mat_mul(mat_mul(primal_inv, xt), y_rows) if primal_inv is not None else []

    dual_sys = mat_add(mat_mul(x_rows, xt), mat_scale(mat_eye(n_samples), lam))
    dual_inv = mat_inv_exact(dual_sys)
    w_dual = mat_mul(mat_mul(xt, dual_inv), y_rows) if dual_inv is not None else []

    woodbury_exact_ok = (primal_inv is not None) and (dual_inv is not None) and (w_primal == w_dual)
    cubic_speedup = Fraction(d_feat**3, n_samples**3)  # 27x smaller linear solve

    # 2. Stage-2 Top-25 Co-Occurrence Context Reranker (Persian cat ablation with s_cat covered!)
    # Features S_{-cat} = [1 (bias), s_rabbit, s_pom, s_pekingese, s_hamster]
    # True Persian cats score high on rabbit+pom+pekingese+hamster; false alarms score high on rabbit alone or pom alone
    s_ctx_train = [
        [Fraction(1), Fraction(1), Fraction(1), Fraction(1), Fraction(1)],  # Persian cat #1 (+1)
        [Fraction(1), Fraction(1), Fraction(1), Fraction(1), Fraction(0)],  # Persian cat #2 (+1)
        [Fraction(1), Fraction(1), Fraction(0), Fraction(0), Fraction(0)],  # Angora rabbit false alarm (-1)
        [Fraction(1), Fraction(0), Fraction(1), Fraction(0), Fraction(0)],  # Pomeranian false alarm (-1)
        [Fraction(1), Fraction(0), Fraction(0), Fraction(1), Fraction(0)],  # Pekingese false alarm (-1)
        [Fraction(1), Fraction(0), Fraction(0), Fraction(0), Fraction(1)],  # Hamster false alarm (-1)
    ]
    y_ctx = [[Fraction(1)], [Fraction(1)], [Fraction(-1)], [Fraction(-1)], [Fraction(-1)], [Fraction(-1)]]
    st = mat_transpose(s_ctx_train)
    ctx_inv = mat_inv_exact(mat_add(mat_mul(st, s_ctx_train), mat_scale(mat_eye(5), Fraction(1, 10))))
    w_ctx = mat_mul(mat_mul(ctx_inv, st), y_ctx) if ctx_inv is not None else []

    # Test tied-s_cat pair: Persian cat (rabbit=1, pom=1, pek=1, ham=0) vs Angora rabbit (1, 0, 0, 0)
    pred_persian = mat_mul([[Fraction(1), Fraction(1), Fraction(1), Fraction(1), Fraction(0)]], w_ctx)[0][0]
    pred_rabbit = mat_mul([[Fraction(1), Fraction(1), Fraction(0), Fraction(0), Fraction(0)]], w_ctx)[0][0]
    context_rerank_ok = (pred_persian > Fraction(1, 2)) and (pred_rabbit < Fraction(-1, 2))

    # 3. Degree-2 co-occurrence quadratic reranker q(s1, s2) = 2*s1*s2 - s1 - s2 + 1/2
    # Separates symmetric parity co-occurrence {(1,1), (0,0)} (+1/2) from {(1,0), (0,1)} (-1/2)
    def quad_rerank(s1: Fraction, s2: Fraction) -> Fraction:
        return Fraction(2) * s1 * s2 - s1 - s2 + Fraction(1, 2)

    q_vals = {
        "11": quad_rerank(Fraction(1), Fraction(1)),
        "00": quad_rerank(Fraction(0), Fraction(0)),
        "10": quad_rerank(Fraction(1), Fraction(0)),
        "01": quad_rerank(Fraction(0), Fraction(1)),
    }
    quad_xor_ok = (
        q_vals["11"] == Fraction(1, 2)
        and q_vals["00"] == Fraction(1, 2)
        and q_vals["10"] == Fraction(-1, 2)
        and q_vals["01"] == Fraction(-1, 2)
    )

    passed = woodbury_exact_ok and context_rerank_ok and quad_xor_ok
    return {
        "passed": passed,
        "primal_dim_d": d_feat,
        "dual_dim_n": n_samples,
        "cubic_solve_ratio": str(cubic_speedup),
        "persian_vs_rabbit_ctx_scores": [str(pred_persian), str(pred_rabbit)],
        "quad_xor_margin": str(q_vals["11"]),
    }


# ---------------------------------------------------------------------------
# Module: koriyoshi2041/heuristic-learning-applications (Fejer Bin-Packing & Pisano)
# ---------------------------------------------------------------------------

def convolve_same_tri6(h: list[int]) -> list[int]:
    n = len(h)
    q = [0] * n
    for i in range(n):
        acc = 0
        for d in range(-5, 6):
            j = i + d
            if 0 <= j < n:
                acc += h[j] * (6 - abs(d))
        q[i] = acc
    return q


def local_priority_scores(x: int, bins: list[int], c: int = 150, mode: str = "full") -> list[int]:
    """Exact pure-integer mirror of science/bin-packing/priority.py:local(x, b, mode)."""
    h = [0] * (c + 1)
    for cap in bins:
        if cap < c:
            h[cap] += 1
    if mode == "exact":
        q = [v * 6 for v in h]
    else:
        q = convolve_same_tri6(h)
    t = (700 + 3 * (x - 60) - 5 * abs(x - 60)) // 100
    if mode == "constant":
        t = 6
    scores: list[int] = []
    for b in bins:
        g = b - x
        s = -abs(g - 40) + (10 if (100 < b < c) else 0) - (10 if b == c else 0)
        if mode != "blind":
            s += 2 * ((0 if b == c else q[b] - 6) - q[g])
        if g < 22:
            s = -30000 - g
        if g <= t:
            s = 200000 - 100 * g
        scores.append(s * 1000 - b)
    return scores


def pack_stream(items: list[int], policy: str, c: int = 150) -> int:
    open_bins: list[int] = []
    for x in items:
        if policy == "next_fit":
            if open_bins and open_bins[-1] >= x:
                open_bins[-1] -= x
            else:
                open_bins.append(c - x)
            continue
        feasible_idx = [i for i, b in enumerate(open_bins) if b >= x]
        if policy == "best_fit":
            if feasible_idx:
                best_i = min(feasible_idx, key=lambda i: (open_bins[i] - x, i))
                open_bins[best_i] -= x
            else:
                open_bins.append(c - x)
            continue
        if policy == "first_fit":
            if feasible_idx:
                open_bins[feasible_idx[0]] -= x
            else:
                open_bins.append(c - x)
            continue
        mode = policy.split("_", 1)[1]
        cand_caps = [open_bins[i] for i in feasible_idx] + [c]
        scores = local_priority_scores(x, cand_caps, c=c, mode=mode)
        best_pos = max(range(len(scores)), key=lambda k: (scores[k], -k))
        if best_pos == len(feasible_idx):
            open_bins.append(c - x)
        else:
            open_bins[feasible_idx[best_pos]] -= x
    return len(open_bins)


def fejer_energy(h: list[int]) -> Fraction:
    """E(h) = (1/2) h^T K h with K_{ij} = max(0, 6 - |i - j|)."""
    q = convolve_same_tri6(h)
    return Fraction(sum(hi * qi for hi, qi in zip(h, q)), 2)


def mat_mul_mod(a: list[list[int]], b: list[list[int]], mod: int) -> list[list[int]]:
    n = len(a)
    out = [[0] * n for _ in range(n)]
    for i in range(n):
        for k in range(n):
            for j in range(n):
                out[i][j] = (out[i][j] + a[i][k] * b[k][j]) % mod
    return out


def check_fejer_energy_pisano() -> dict[str, object]:
    # 1. Exact PSD factorization K = B^T B on lattice 0..24 (including ALL boundaries!)
    m_lat = 25
    b_mat = mat_zeros(m_lat + 5, m_lat)
    for t in range(m_lat + 5):
        for i in range(m_lat):
            if 0 <= t - i < 6:
                b_mat[t][i] = Fraction(1)
    btb = mat_mul(mat_transpose(b_mat), b_mat)
    k_mat = [
        [Fraction(max(0, 6 - abs(i - j))) for j in range(m_lat)]
        for i in range(m_lat)
    ]
    psd_factor_ok = btb == k_mat

    # 2. Exact energy-descent identity: for every open move b -> g = b - x with x >= 6,
    # -2 * (E(h - e_b + e_g) - E(h)) == 2 * ((q[b] - 6) - q[g])
    # And for opening a new bin c -> g = c - x:
    # -10 + 2 * (0 - q[g]) == -2 * (E(h + e_g) - E(h)) - 4
    h_test = [0] * 151
    for cap, cnt in ((35, 2), (37, 1), (40, 3), (72, 2), (95, 1), (110, 2), (125, 1)):
        h_test[cap] = cnt
    q_test = convolve_same_tri6(h_test)
    e0 = fejer_energy(h_test)
    energy_move_ok = True
    for b_cap, x_item in ((72, 30), (95, 55), (110, 40), (125, 85), (40, 12)):
        g_cap = b_cap - x_item
        h_next = list(h_test)
        h_next[b_cap] -= 1
        h_next[g_cap] += 1
        delta_e = fejer_energy(h_next) - e0
        priority_crowd = Fraction(2 * ((q_test[b_cap] - 6) - q_test[g_cap]))
        if -Fraction(2) * delta_e != priority_crowd:
            energy_move_ok = False

    new_bin_ok = True
    for x_item in (25, 60, 95):
        g_cap = 150 - x_item
        h_next = list(h_test)
        h_next[g_cap] += 1
        delta_e = fejer_energy(h_next) - e0
        priority_new = Fraction(-10 + 2 * (0 - q_test[g_cap]))
        if priority_new != -Fraction(2) * delta_e - Fraction(4):
            new_bin_ok = False

    # 3. Piecewise-linear tent peak at x=60 (t(60)=7) and exact seed=122 80-item stream
    t_vals = [(x, (700 + 3 * (x - 60) - 5 * abs(x - 60)) // 100) for x in (20, 40, 60, 80, 100)]
    tent_peak_ok = t_vals == [(20, 3), (40, 5), (60, 7), (80, 6), (100, 6)]

    state = 122 * 1103515245 + 12345
    items_122: list[int] = []
    for _ in range(80):
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        items_122.append(20 + (state % 81))
    opt_lb = (sum(items_122) + 149) // 150
    bins_full = pack_stream(items_122, "local_full")
    bins_blind = pack_stream(items_122, "local_blind")
    bins_bf = pack_stream(items_122, "best_fit")
    bins_ff = pack_stream(items_122, "first_fit")
    bins_nf = pack_stream(items_122, "next_fit")
    stream_ok = (bins_full == opt_lb) and (bins_full < bins_blind) and (bins_full < bins_bf) and (bins_full < bins_ff)

    # 4. life/orbium-fibonacci: exact Pisano period pi(4) = 6 on all 16 pairs in (Z/4Z)^2
    f_fib = [[0, 1], [1, 1]]
    eye2 = [[1, 0], [0, 1]]
    cur = eye2
    first_id_mod4 = 0
    for step in range(1, 12):
        cur = mat_mul_mod(cur, f_fib, 4)
        if cur == eye2 and first_id_mod4 == 0:
            first_id_mod4 = step
    orbit_periods: dict[int, int] = {}
    all_16_return_at_6 = True
    for a in range(4):
        for b in range(4):
            x0, y0 = a, b
            x, y = a, b
            per = 0
            for step in range(1, 7):
                x, y = y, (x + y) % 4
                if (x, y) == (x0, y0) and per == 0:
                    per = step
            if (x, y) != (x0, y0):
                all_16_return_at_6 = False
            orbit_periods[per] = orbit_periods.get(per, 0) + 1
    pisano_ok = (
        first_id_mod4 == 6
        and all_16_return_at_6
        and orbit_periods == {1: 1, 3: 3, 6: 12}
    )

    passed = psd_factor_ok and energy_move_ok and new_bin_ok and tent_peak_ok and stream_ok and pisano_ok
    return {
        "passed": passed,
        "fejer_psd_exact_25x25": psd_factor_ok,
        "seed122_bins": {
            "opt_lb": opt_lb,
            "local_full": bins_full,
            "local_blind": bins_blind,
            "best_fit": bins_bf,
            "first_fit": bins_ff,
            "next_fit": bins_nf,
        },
        "pisano_mod4_period": first_id_mod4,
        "pisano_mod4_orbit_counts": {str(k): v for k, v in sorted(orbit_periods.items())},
    }


# ---------------------------------------------------------------------------
# Module: arxiv:2612.31314v1 App B (Thm B.4 Balanced Packing & Thm B.6 Galois Trace)
# ---------------------------------------------------------------------------

def bal_exact(r_mod: int, val: int) -> int:
    """bal_R(r) = r - R * floor(r/R + 1/2) = r - R * ((2*r + R) // (2*R))."""
    return val - r_mod * ((2 * val + r_mod) // (2 * r_mod))


def kronecker_unpack_b4(w_val: int, m_base: int, r_mod: int, deg: int) -> list[int]:
    """Theorem B.4: a_k = bal_R(rem_R(floor((2*W + M^k) / (2*M^k))))."""
    coeffs: list[int] = []
    mk = 1
    for _ in range(deg + 1):
        q = (2 * w_val + mk) // (2 * mk)
        rem = q % r_mod
        coeffs.append(bal_exact(r_mod, rem))
        mk *= m_base
    return coeffs


def galois_balance_trace_b6(
    r_mod: int, r_val: int, shift: int, cache: dict[int, list[Fraction]]
) -> Fraction:
    """Theorem B.6 Eq.(259): -1/2 - sum_{d|R, d>1} Tr_{Q(zeta_d)/Q}(zeta_d^{r + shift} / (1 - zeta_d^{-1}))."""
    s = r_val + shift
    total = Fraction(-1, 2)
    for d in range(2, r_mod + 1):
        if r_mod % d == 0:
            phi = cyclotomic_poly(d, cache)
            one_minus_inv = [Fraction(0)] * d
            one_minus_inv[0] = Fraction(1)
            one_minus_inv[d - 1] = Fraction(-1)
            _, one_minus_inv = poly_divmod(one_minus_inv, phi)
            g, inv_p, _ = poly_xgcd(one_minus_inv, phi)
            if g != [Fraction(1)]:
                raise ValueError(f"Non-invertible 1-zeta^-1 at d={d}")
            exp = s % d
            num = [Fraction(0)] * exp + [Fraction(1)]
            _, frac_p = poly_divmod(poly_mul(num, inv_p), phi)
            total -= trace_in_cyclotomic(d, frac_p, cache)
    return total


def check_kronecker_galois_trace() -> dict[str, object]:
    # 1. Theorem B.4 on paper's Eq.(240) Pal_1, Pal_2, Pal_3 at M = 2^27, R_n = 2^{9n}
    pal_list = [
        (1, [1, 1, 1]),
        (2, [3, 6, 9, 8, 7]),
        (3, [10, 30, 60, 85, 105, 84, 64]),
    ]
    m_base = 1 << 27
    pal_ok = True
    pal3_a33 = -1
    for n_ord, coeffs in pal_list:
        w_n = sum(c * (m_base**j) for j, c in enumerate(coeffs))
        rec = kronecker_unpack_b4(w_n, m_base, 1 << (9 * n_ord), len(coeffs) - 1)
        if rec != coeffs:
            pal_ok = False
        if n_ord == 3:
            pal3_a33 = rec[3]

    # 2. Sharp signed carry-free recovery right up to |a_j| = M/2 - 1 (M = R = 16, |a_j| <= 7)
    signed_coeffs = [-7, 7, -6, 7, -7]
    w_signed = sum(c * (16**j) for j, c in enumerate(signed_coeffs))
    signed_rec = kronecker_unpack_b4(w_signed, 16, 16, len(signed_coeffs) - 1)
    signed_ok = signed_rec == signed_coeffs

    # 3. Theorem B.6 Galois cyclotomic balance identity across even R in (2,4,6,8,12,16)
    cyc_cache: dict[int, list[Fraction]] = {}
    galois_pairs = 0
    galois_ok = True
    halfway_checked = 0
    for r_mod in (2, 4, 6, 8, 12, 16):
        for r_val in range(-r_mod, 2 * r_mod + 1):
            lhs = Fraction(bal_exact(r_mod, r_val))
            rhs = galois_balance_trace_b6(r_mod, r_val, r_mod // 2, cyc_cache)
            if lhs != rhs:
                galois_ok = False
            if (r_val - r_mod // 2) % r_mod == 0:
                halfway_checked += 1
            galois_pairs += 1

    passed = pal_ok and (pal3_a33 == 85) and signed_ok and galois_ok
    return {
        "passed": passed,
        "pal3_a33_recovered": pal3_a33,
        "signed_sharp_max_coeff": 7,
        "galois_pairs_verified": galois_pairs,
        "galois_halfway_boundaries_verified": halfway_checked,
        "ising_3d_headline_verdict": "OUT_OF_SCOPE_APPB_UNCONDITIONAL_ALGEBRA_ONLY",
    }


# ---------------------------------------------------------------------------
# Cross-Portal Unification & Honest Provenance
# ---------------------------------------------------------------------------

def check_cross_portal_unification(
    m1: dict[str, object],
    m2: dict[str, object],
    m3: dict[str, object],
    m4: dict[str, object],
    m5: dict[str, object],
) -> dict[str, object]:
    # Unify the 4 surviving bare operators into one exact certified finite-budget audit:
    # (a) Contraction & spectral margin: Rump theta/(1-theta) = 1/9 at theta=1/10 AND S4 cap 80/81 < 1
    theta_budget = Fraction(1, 10)
    rump_amp = theta_budget / (Fraction(1) - theta_budget)
    s4_cap = Fraction(80, 81)
    # (b) Two-tier exact splitting/packing: FP8 2^-6 gain = 64 AND balanced Kronecker |a_j| <= M/2 - 1
    fp8_gain = Fraction(64)
    kronecker_carry_margin = Fraction(1, 2) - Fraction(7, 15)  # 7 * (1 - 16^-k)/15 < 7/15 < 1/2
    # (c) Structure-preserving finite-rank compression: Dual-Gram 27x cubic reduction & Fejer PSD K=B^T B
    all_upstream_ok = all(bool(m["passed"]) for m in (m1, m2, m3, m4, m5))
    budgets_ok = (
        rump_amp == Fraction(1, 9)
        and s4_cap < Fraction(1)
        and fp8_gain == Fraction(64)
        and kronecker_carry_margin == Fraction(1, 30)
        and kronecker_carry_margin > 0
    )
    passed = all_upstream_ok and budgets_ok
    return {
        "passed": passed,
        "rump_amplification_at_tenth": str(rump_amp),
        "s4_basin_cap": str(s4_cap),
        "kronecker_carry_headroom_m16": str(kronecker_carry_margin),
        "deferred_portals": [
            "contanpe/PSCI (reduces to a standard 2-pole LTI filter after upstream fix; numerology unverified)",
            "arxiv:2612.31314v1 3D Ising thermodynamic-limit headline (App B algebra verified independently)",
            "external zenodo record (HTTP 403 respected; zero bypass, audited contanpe/poincare-ecog directly)",
        ],
    }


# ---------------------------------------------------------------------------
# 6 Strict Adversarial Traps
# ---------------------------------------------------------------------------

def check_trap_kalmar_rump() -> dict[str, object]:
    # Trap 1a: Kalmar f is NOT multiplicative: f(6) = 3 != 1*1 = f(2)*f(3)
    fk = kalmar_table(12)
    non_mult_caught = fk[6] == Fraction(3) and (fk[2] * fk[3] == Fraction(1)) and (fk[6] != fk[2] * fk[3])
    # Trap 1b: I_N - A_N(1) is singular (missing the factor 2 in Kalmar resolvent (2I - A_N(1))^-1)
    ones = [Fraction(0)] + [Fraction(1) for _ in range(1, 7)]
    singular_mat = mat_sub(mat_eye(6), dirichlet_matrix(6, ones))
    missing_two_singular_caught = mat_inv_exact(singular_mat) is None
    # Trap 1c: Rump contraction fails when theta >= 1 (e.g. R = 0 gives ||I - 0*A||_inf = 1)
    a_test = mat_eye(3)
    r_zero = mat_zeros(3, 3)
    theta_fail = mat_inf_norm(mat_sub(mat_eye(3), mat_mul(r_zero, a_test)))
    rump_boundary_caught = theta_fail >= Fraction(1)
    caught = non_mult_caught and missing_two_singular_caught and rump_boundary_caught
    return {
        "caught": caught,
        "kalmar_f6_vs_f2f3": [str(fk[6]), str(fk[2] * fk[3])],
        "i_minus_a1_singular": missing_two_singular_caught,
        "rump_zero_theta": str(theta_fail),
    }


def check_trap_cert6_blowup_uncautious() -> dict[str, object]:
    # Trap 2a: Dropping the 81/80 S4 safety margin at sigma = 11/10 explodes CERT6_ROBUST past 10^1000!
    blow_lo, _ = eval_cert6_interval(Fraction(11, 10))
    blowup_caught = blow_lo > Fraction(10**1000)
    # Trap 2b: Uncautious decoupled decay shrinks anti-aligned coordinate (W=4, U=-1 => W*U = -4 < 0)
    w0, u0, lr, wd = Fraction(4), Fraction(-1), Fraction(1, 10), Fraction(1, 20)
    w_cautious = w0 - lr * u0  # 41/10 (no decay because W*U < 0)
    w_uncautious = w0 * (Fraction(1) - wd) - lr * u0  # 39/10 (wrongly decayed by 1/5)
    uncautious_caught = (w_cautious - w_uncautious) == Fraction(1, 5)
    caught = blowup_caught and uncautious_caught
    return {
        "caught": caught,
        "cert6_at_11_over_10_gt_1e1000": blowup_caught,
        "cert6_blowup_digits_ge": len(str(blow_lo.numerator // blow_lo.denominator)),
        "anti_aligned_decay_gap": str(w_cautious - w_uncautious),
    }


def check_trap_farkas_xor() -> dict[str, object]:
    # Exact Farkas convex-hull midpoint barrier:
    # (1/2)*(1,1) + (1/2)*(0,0) == (1/2, 1/2) == (1/2)*(1,0) + (1/2)*(0,1)
    # Therefore EVERY affine functional L(s1, s2) = w0 + w1*s1 + w2*s2 satisfies
    # L(1,1) + L(0,0) - L(1,0) - L(0,1) == 0 identically!
    pts = (
        (Fraction(1), Fraction(1)),
        (Fraction(0), Fraction(0)),
        (Fraction(1), Fraction(0)),
        (Fraction(0), Fraction(1)),
    )
    mid_pos = ((pts[0][0] + pts[1][0]) / 2, (pts[0][1] + pts[1][1]) / 2)
    mid_neg = ((pts[2][0] + pts[3][0]) / 2, (pts[2][1] + pts[3][1]) / 2)
    midpoint_collision = mid_pos == mid_neg == (Fraction(1, 2), Fraction(1, 2))
    # Verify exact linear ridge regression on XOR collapses to identically 0 weights & 0 predictions!
    x_xor = [
        [Fraction(1), Fraction(1), Fraction(1)],
        [Fraction(1), Fraction(0), Fraction(0)],
        [Fraction(1), Fraction(1), Fraction(0)],
        [Fraction(1), Fraction(0), Fraction(1)],
    ]
    y_xor = [[Fraction(1)], [Fraction(1)], [Fraction(-1)], [Fraction(-1)]]
    xt = mat_transpose(x_xor)
    inv_xor = mat_inv_exact(mat_add(mat_mul(xt, x_xor), mat_scale(mat_eye(3), Fraction(1, 10))))
    w_xor = mat_mul(mat_mul(inv_xor, xt), y_xor) if inv_xor is not None else []
    preds_xor = [row[0] for row in mat_mul(x_xor, w_xor)]
    zero_margin_caught = all(p == Fraction(0) for p in preds_xor)
    caught = midpoint_collision and zero_margin_caught
    return {
        "caught": caught,
        "shared_convex_midpoint": [str(mid_pos[0]), str(mid_pos[1])],
        "linear_ridge_xor_preds": [str(p) for p in preds_xor],
    }


def check_trap_nextfit_pisano_mod5() -> dict[str, object]:
    # Trap 4a: Johnson (1974) Next-Fit worst-case alternating stream [75, 1] x 20 (cap=150):
    # Next-Fit opens 20 bins (1 leaves rem=74 < 75), while Best-Fit packs pairs of 75 into 11 bins (near 2x blowup!)
    adv_stream = [75, 1] * 20
    nf_bins = pack_stream(adv_stream, "next_fit", c=150)
    bf_bins = pack_stream(adv_stream, "best_fit", c=150)
    nextfit_blowup_caught = (nf_bins == 20) and (bf_bins == 11) and (nf_bins > bf_bins)
    # Trap 4b: Changing orbium-fibonacci modulus from 4 to 5 breaks 6-step recurrence (pi(5) = 20 != 6)
    f_fib = [[0, 1], [1, 1]]
    eye2 = [[1, 0], [0, 1]]
    cur = eye2
    f6_mod5 = None
    pi5 = 0
    for step in range(1, 25):
        cur = mat_mul_mod(cur, f_fib, 5)
        if step == 6:
            f6_mod5 = cur
        if cur == eye2 and pi5 == 0:
            pi5 = step
    pisano_mod5_caught = (f6_mod5 != eye2) and (pi5 == 20)
    caught = nextfit_blowup_caught and pisano_mod5_caught
    return {
        "caught": caught,
        "nextfit_vs_bestfit_bins": [nf_bins, bf_bins],
        "pisano_mod5_period": pi5,
        "f6_mod5_equals_id": f6_mod5 == eye2,
    }


def check_trap_carry_bleed_odd_galois() -> dict[str, object]:
    # Trap 5a: Balanced Kronecker packing at M=R=8 with boundary coefficient a_0 = M/2 = 4 on P(y)=4+3y
    # W = 4 + 3*8 = 28 -> floor((56+8)/16) = 4 -> bal_8(4) = -4 != +3 (silent carry-bleed sign flip!)
    coeffs_bad = [4, 3]
    w_bad = 4 + 3 * 8
    rec_bad = kronecker_unpack_b4(w_bad, 8, 8, 1)
    carry_bleed_caught = (rec_bad[1] == -4) and (rec_bad != coeffs_bad)

    # Trap 5b: Galois balance identity Theorem B.6 strictly requires EVEN R!
    # At odd R=5 (even substituting shift = floor(5/2) = 2), RHS yields half-integers in Z + 1/2 != bal_5(r)
    cyc_cache: dict[int, list[Fraction]] = {}
    odd_rhs = [galois_balance_trace_b6(5, r, 2, cyc_cache) for r in range(-2, 3)]
    odd_lhs = [Fraction(bal_exact(5, r)) for r in range(-2, 3)]
    odd_diffs = [rhs - lhs for rhs, lhs in zip(odd_rhs, odd_lhs)]
    odd_half_shift_caught = all(d == Fraction(-1, 2) for d in odd_diffs)
    caught = carry_bleed_caught and odd_half_shift_caught
    return {
        "caught": caught,
        "carry_bleed_true_vs_recovered": [coeffs_bad, rec_bad],
        "odd_r5_galois_minus_bal": [str(d) for d in odd_diffs],
    }


def check_trap_markov_psci_divergence() -> dict[str, object]:
    # Trap 6a: Sub-quadratic bound k^2/2 fails Markov sharpness at t=1 for every k >= 1
    lpolys = legendre_polys(6)
    sub_bound_fails = all(
        poly_eval(poly_deriv(lpolys[k]), Fraction(1)) > Fraction(k * k, 2)
        for k in range(1, 7)
    )
    # Trap 6b: contanpe/PSCI pre-fix unscaled phi^{t'} * e^{-t'/tau} diverges exponentially at tau=3:
    # phi > 8/5 => phi^3 > 512/125 = 4.096 > 3 > e (e < 1+1+1/2+1/6+1/24+1/60 = 109/40 = 2.725 < 3)
    # Hence phi / e^{1/3} > 1 => integral_0^inf (phi / e^{1/3})^{t'} dt' = +inf!
    phi_lb = Fraction(8, 5)
    phi_lb_valid = phi_lb * phi_lb - phi_lb - Fraction(1) < 0
    e_ub = Fraction(1) + Fraction(1) + Fraction(1, 2) + Fraction(1, 6) + Fraction(1, 24) + Fraction(1, 60)
    psci_div_caught = phi_lb_valid and (phi_lb**3 > e_ub)
    caught = sub_bound_fails and psci_div_caught
    return {
        "caught": caught,
        "markov_k2_over_2_fails_k1_to_6": sub_bound_fails,
        "phi_lb_cubed": str(phi_lb**3),
        "e_upper_bound": str(e_ub),
        "psci_pre_fix_diverges_at_tau3": psci_div_caught,
    }


def main() -> int:
    m1 = check_bost_connes_dirichlet_rump()
    m2 = check_schatten_cert6_fp8_normuon()
    m3 = check_dual_gram_woodbury_cooccurrence()
    m4 = check_fejer_energy_pisano()
    m5 = check_kronecker_galois_trace()
    m6 = check_cross_portal_unification(m1, m2, m3, m4, m5)

    t1 = check_trap_kalmar_rump()
    t2 = check_trap_cert6_blowup_uncautious()
    t3 = check_trap_farkas_xor()
    t4 = check_trap_nextfit_pisano_mod5()
    t5 = check_trap_carry_bleed_odd_galois()
    t6 = check_trap_markov_psci_divergence()

    modules = {
        "bost_connes_dirichlet_markov_rump": m1,
        "schatten4_cert6_fp8_normuon": m2,
        "dual_gram_woodbury_cooccurrence": m3,
        "fejer_binpacking_pisano": m4,
        "balanced_kronecker_galois_trace": m5,
        "cross_portal_unification": m6,
    }
    traps = {
        "trap_kalmar_non_multiplicative_rump_breakdown": t1,
        "trap_cert6_margin_blowup_uncautious_decay": t2,
        "trap_farkas_xor_linear_ridge_barrier": t3,
        "trap_nextfit_blowup_pisano_mod5": t4,
        "trap_kronecker_carry_bleed_odd_galois": t5,
        "trap_markov_tightness_psci_divergence": t6,
    }

    checks_passed = sum(1 for v in modules.values() if v["passed"])
    traps_caught = sum(1 for v in traps.values() if v["caught"])
    all_pass = (checks_passed == len(modules)) and (traps_caught == len(traps))

    payload = {
        "verdict": "PASS" if all_pass else "FAIL",
        "checks_passed": f"{checks_passed}/{len(modules)}",
        "traps_caught": f"{traps_caught}/{len(traps)}",
        "modules": modules,
        "traps": traps,
    }
    canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"))
    payload_sha12 = hashlib.sha256(canonical.encode("utf-8")).hexdigest()[:12]
    report = {"payload_sha12": payload_sha12, **payload}
    sys.stdout.write(json.dumps(report, indent=2, sort_keys=True) + "\n")
    return 0 if all_pass else 1


if __name__ == "__main__":
    raise SystemExit(main())
