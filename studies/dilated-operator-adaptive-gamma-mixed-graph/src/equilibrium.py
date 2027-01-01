"""Exact gyroscopic preconditioner algebra in Q(sqrt(D)) over Fraction pairs.

A pair (x, y) of Fractions represents the real number x + y*sqrt(D) for a
fixed rational D. All arithmetic is exact. No floats, no external dependencies.
"""

from fractions import Fraction as F

C = F(325, 1000)  # 0.325, the sealed midpoint step size


def need(condition, message):
    if not condition:
        raise ValueError(str(message))


def optimum_gamma(a, b):
    """Return gamma* = -b*u / (a + sqrt(a^2 + b^2*u)) as a float.

    u = (1+q)/q with q = c^2*(a^2+b^2). This is the unique minimizer of the
    squared Cayley modulus rho_gamma^2 over real gamma when a > 0.
    """
    af, bf = float(a), float(b)
    cf = float(C)
    q = cf * cf * (af * af + bf * bf)
    u = (1.0 + q) / q
    import math

    return -bf * u / (af + math.sqrt(af * af + bf * bf * u))


def fraction_law():
    """Prove the optimal gamma* and strict contraction across 160 cases.

    Returns dict(nonzero=144, zero=16). The 144 nonzero-skew cases each verify:
      1. gamma* = (a - sqrt(D))/b = -b*u/(a + sqrt(D))  (rationalization)
      2. A_* = a - b*gamma* = sqrt(D) > 0               (root sign)
      3. stationarity: d rho^2/d gamma = 0 at gamma*
      4. strict improvement: rho_*^2 < rho_0^2
      5. global optimality: U(z)*A_* - A(z)*U_* = q*A_**(z-gamma*)^2 >= 0
      6. Cayley denominator identity at four probe points z
    The 16 zero-skew cases (b=0) verify the smooth limit gamma* -> 0.
    """
    count = 0
    zero_count = 0
    for a in map(F, ("0.95", "1", "1.05", "7/3")):
        for c in map(F, ("1/10", "13/40", "1", "9/4")):
            for b in map(
                F,
                (
                    "-5/2",
                    "-1",
                    "-19/100",
                    "-1/1000000",
                    "0",
                    "1/1000000",
                    "19/100",
                    "3/5",
                    "1",
                    "5/2",
                ),
            ):
                q = c * c * (a * a + b * b)
                D = a * a + b * b * (1 + q) / q
                if b == 0:
                    need(q > 0 and D == a * a, "zero limit")
                    zero_count += 1
                    continue

                def add(u, v):
                    return (u[0] + v[0], u[1] + v[1])

                def mul(u, v):
                    return (
                        u[0] * v[0] + D * u[1] * v[1],
                        u[0] * v[1] + u[1] * v[0],
                    )

                def scale(t, u):
                    return (t * u[0], t * u[1])

                def pos(u):
                    x, y = u
                    if y >= 0:
                        return x > 0 or (x <= 0 and D * y * y > x * x)
                    return x > 0 and x * x > D * y * y

                # gamma* = (a - sqrt(D))/b, represented as a pair (a/b, -1/b)
                g = (a / b, -1 / b)
                g2 = mul(g, g)
                U = add((1 + q, 0), scale(q, g2))
                A = add((a, 0), scale(-b, g))
                need(A == (0, 1) and pos(A) and pos(scale(-b, g)), "root sign")
                need(
                    mul(g, (a, 1)) == (-b * (1 + q) / q, 0), "rationalization"
                )
                need(
                    add(scale(2 * q, mul(g, A)), scale(b, U)) == (0, 0),
                    "stationarity",
                )
                gap = add(scale(1 + q, A), scale(-a, U))
                need(
                    gap == scale(q, mul(A, g2)) and pos(gap),
                    "strict improvement",
                )
                for z in map(F, ("-2", "-1/3", "0", "2")):
                    delta = add((z, 0), scale(-1, g))
                    left = add(
                        scale(1 + q + q * z * z, A), scale(b * z - a, U)
                    )
                    need(
                        left == scale(q, mul(A, mul(delta, delta))),
                        "global optimum",
                    )
                    need(
                        (1 + c * (a - b * z)) ** 2
                        + c * c * (b + a * z) ** 2
                        == 1 + 2 * c * (a - b * z) + (1 + z * z) * q,
                        "Cayley",
                    )
                count += 1
    need(count == 144 and zero_count == 16, "case count")
    return dict(nonzero=count, zero=zero_count)


def rho_squared(a, b, gamma, c):
    """Squared Cayley modulus rho_gamma^2 = (U - 2cA)/(U + 2cA).

    U = 1 + q + q*gamma^2, A = a - b*gamma, q = c^2*(a^2+b^2).
    Returns a float. Used for numeric spot-checks alongside the exact proof.
    """
    af, bf, gf, cf = float(a), float(b), float(gamma), float(c)
    q = cf * cf * (af * af + bf * bf)
    U = 1.0 + q + q * gf * gf
    A = af - bf * gf
    return (U - 2.0 * cf * A) / (U + 2.0 * cf * A)
