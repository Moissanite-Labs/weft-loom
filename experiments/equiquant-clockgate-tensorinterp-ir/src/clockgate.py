"""Exact clocks for a stationary attention loop on positive token distributions."""

from fractions import Fraction as Q
from math import log


def quotient(rows, *, allow_zero=False):
    """Remove independent positive scaling of each row."""
    out = []
    for row in rows:
        row = tuple(row)
        if any(type(x) not in (int, Q) for x in row):
            raise TypeError("use integers or fractions")
        mass = sum(row)
        if mass <= 0 or min(row) < 0 or (not allow_zero and min(row) == 0):
            raise ValueError("invalid row mass")
        out.append(tuple(Q(x, mass) for x in row))
    if not out or len({len(row) for row in out}) != 1:
        raise ValueError("expected a nonempty rectangular matrix")
    return tuple(out)


def _contract(q):
    if type(q) not in (int, Q) or not 0 <= q < 1:
        raise ValueError("expected an exact contraction in [0,1)")
    return Q(q)


def _shape(x, y, output):
    if (len(x) != len(y) or len(x[0]) != len(y[0]) or len(x[0]) < 2
            or not 0 <= output < len(x)):
        raise ValueError("incompatible token or class count")


def certificate(previous, current, q, clock="l1", output=0):
    """Give squared rational bounds for every margin.

    Use only when future increments of the corresponding L1 or contrast
    norm contract by q. Observing two states alone cannot establish that.
    """
    x, y, q = quotient(previous), quotient(current), _contract(q)
    _shape(x, y, output)
    delta = [tuple(b - a for a, b in zip(u, v)) for u, v in zip(x, y)]
    scores = y[output]
    winner = scores.index(max(scores))
    if clock == "l1":
        rate_sq = max(sum(map(abs, row)) for row in delta)**2
    elif clock == "fisher":
        speed_sq = [sum(d*d/p for d, p in zip(row, token))
                    for row, token in zip(delta, y)]
    else:
        raise ValueError("unknown clock")
    margins, tails = {}, {}
    for j, score in enumerate(scores):
        if j == winner:
            continue
        if clock == "fisher":
            rate_sq = max(f * (p[winner] + p[j] - (p[winner] - p[j])**2)
                          for f, p in zip(speed_sq, y))
        margins[j] = scores[winner] - score
        tails[j] = (q / (1 - q))**2 * rate_sq
    return dict(winner=winner, margins=margins, tail_squared=tails,
                halt=all(m*m > tails[j] for j, m in margins.items()))


def iterate(initial, anchor, attention, q, depth, clock="l1", output=0):
    """Return (top class, steps taken) under fixed normalised attention."""
    x, b, q = quotient(initial), quotient(anchor), _contract(q)
    a = quotient(attention, allow_zero=True)
    _shape(x, b, output)
    if len(a) != len(x) or len(a[0]) != len(x):
        raise ValueError("attention must be square over tokens")
    if type(depth) is not int or depth < 1 or clock not in ("full", "l1", "fisher"):
        raise ValueError("invalid depth or clock")
    for t in range(1, depth + 1):
        columns = tuple(zip(*x))
        y = tuple(tuple((1-q)*bias + q*sum(w*v for w, v in zip(weights, col))
                        for bias, col in zip(row, columns))
                  for row, weights in zip(b, a))
        if t < depth and clock != "full":
            cert = certificate(x, y, q, clock, output)
            if cert["halt"]:
                return cert["winner"], t
        x = y
    return x[output].index(max(x[output])), depth


def iterate_shared(initial, weights, bias, readout, depth, *, early=True):
    """Repeat a signed affine map with ReLU and classify the hidden state.

    The induced L1 norm of weights certifies contraction. Each pair of
    readout rows is compared after removing the common score shift. An
    expansive map or a tied output falls back to the original depth.
    """
    def exact(row):
        row = tuple(row)
        if any(type(v) not in (int, Q) for v in row):
            raise TypeError("use integers or fractions")
        return tuple(map(Q, row))

    def dot(row, state):
        return sum(a*b for a, b in zip(row, state))

    x, b = exact(initial), exact(bias)
    w, r = tuple(map(exact, weights)), tuple(map(exact, readout))
    n = len(x)
    if (n == 0 or len(w) != n or len(b) != n or len(r) < 2
            or any(len(row) != n for row in w + r)
            or type(depth) is not int or depth < 1):
        raise ValueError("invalid dimensions or depth")
    q = max(sum(map(abs, col)) for col in zip(*w))
    for step in range(1, depth + 1):
        y = tuple(max(0, dot(row, x) + v) for row, v in zip(w, b))
        if step == depth or (early and q < 1):
            scores = tuple(dot(row, y) for row in r)
            winner = scores.index(max(scores))
            if step == depth:
                return winner, step
            tail = sum(abs(u-v) for u, v in zip(y, x)) * q / (1-q)
            if all(scores[winner] - score > tail * max(
                    abs(a-b) for a, b in zip(r[winner], r[j]))
                   for j, score in enumerate(scores) if j != winner):
                return winner, step
        x = y


# The integer kernel stores (numerators, denominator). Each update multiplies
# the denominator by four. Two query vectors select rows of [[2,1],[1,2]].
MASS = 1 << 14
DEPTH = 22
METHODS = ("full", "l1", "fisher", "entropy", "delta")


def advance(p, anchor, keys, scale):
    """One exact integer update. The old denominator is MASS * scale."""
    a, b, c, d, e, f = p
    i, j = keys
    u, v, w, x, y, z = anchor
    return (scale*u + i*a + (3-i)*d, scale*v + i*b + (3-i)*e,
            scale*w + i*c + (3-i)*f, scale*x + j*a + (3-j)*d,
            scale*y + j*b + (3-j)*e, scale*z + j*c + (3-j)*f)


def _l1(p, old):
    top, second, _ = sorted(p[:3], reverse=True)
    change = [abs(a - 4*b) for a, b in zip(p, old)]
    return top - second > 3 * max(sum(change[:3]), sum(change[3:]))


def _fisher(p, old, mass):
    w = p.index(max(p[:3]))
    rivals = [(j, p[w] - p[j]) for j in range(3) if j != w]
    delta = [a - 4*b for a, b in zip(p, old)]
    for j, gap in rivals:
        if gap <= 3*max(abs(delta[w] - delta[j]), abs(delta[w+3] - delta[j+3])):
            return False
    for k in (0, 3):
        a, b, c = p[k:k+3]
        d = delta[k:k+3]
        # F = S/(mass*a*b*c). Eliminate both positive denominators.
        s = d[0]**2*b*c + d[1]**2*a*c + d[2]**2*a*b
        product = mass*a*b*c
        u = p[k+w]
        for j, gap in rivals:
            v = p[k+j]
            if gap*gap*product <= 9*s*((u+v)*mass - (u-v)**2):
                return False
    return True


def predict(case, method):
    """Fixed two-token benchmark kernel, including two uncertified baselines."""
    p, anchor, keys = case
    if (len(p) != 6 or len(anchor) != 6 or len(keys) != 2
            or any(type(v) is not int or v <= 0 for v in (*p, *anchor, *keys))
            or any(sum(row) != MASS for row in (p[:3], p[3:], anchor[:3], anchor[3:]))
            or max(keys) > 2 or method not in METHODS):
        raise ValueError("invalid attention example or method")
    for t in range(1, DEPTH + 1):
        old = p
        p = advance(old, anchor, keys, 1 << (2*t-2))
        if t == DEPTH or method == "full":
            continue
        if method == "l1":
            stop = _l1(p, old)
        elif method == "fisher":
            stop = _fisher(p, old, MASS << (2*t))
        elif method == "entropy":
            mass = MASS << (2*t)
            stop = -sum((v/mass) * log(v/mass) for v in p[:3]) < 0.49
        else:
            # |log p_new - log p_old| <= log(101/100) for every output class.
            stop = all(100*a <= 404*b and 400*b <= 101*a for a, b in zip(p[:3], old))
        if stop:
            break
    return p.index(max(p[:3])), t
