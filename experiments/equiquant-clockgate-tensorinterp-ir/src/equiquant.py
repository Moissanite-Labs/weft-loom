"""Rational Poisson KL quantisation and a spectral margin certificate."""

from bisect import bisect_left
from dataclasses import dataclass
from fractions import Fraction as Q
from numbers import Rational


def _rational(value):
    if not isinstance(value, Rational):
        raise TypeError("use exact rational entries")
    return Q(int(value.numerator), int(value.denominator))


def _matrix(rows, columns=None):
    result = []
    for row in rows:
        values = tuple(_rational(v) for v in row)
        if columns is None:
            columns = len(values)
        if not values or len(values) != columns:
            raise ValueError("inconsistent matrix shape")
        result.append(values)
    if not result:
        raise ValueError("empty matrix")
    return tuple(result)


@dataclass(frozen=True)
class Quantized:
    bits: int
    codes: tuple
    levels: tuple
    scale: Q

    def decode(self):
        if (type(self.bits) is not int or not 2 <= self.bits <= 16 or
                len(self.levels) != 1 << self.bits or _rational(self.scale) <= 0 or
                any(abs(_rational(x)) > 1 for x in self.levels)):
            raise ValueError("invalid quantisation table")
        table = tuple(_rational(x)*_rational(self.scale) for x in self.levels)
        if any(type(c) is not int or not 0 <= c < len(table)
               for row in self.codes for c in row):
            raise ValueError("invalid code")
        return _matrix(tuple(tuple(table[c] for c in row) for row in self.codes))


def _series(z):
    """Successive rational bounds for log((1+z)/(1-z)), 0 <= z <= 1/3."""
    acc, term, k = Q(0), 2*z, 1
    while True:
        acc += term/k
        term *= z*z
        k += 2
        yield acc, acc + term/(k*(1-z*z))


def _upper_wins(x, lo, hi):
    """Compare two Poisson divergences by enclosing log(hi/lo)."""
    ratio = hi/lo
    power = ratio.numerator.bit_length() - ratio.denominator.bit_length()
    if ratio < 1 << power:
        power -= 1
    ratio /= 1 << power
    boundary = (hi-lo)/x
    for (a, b), (c, d) in zip(_series(Q(1, 3)), _series((ratio-1)/(ratio+1))):
        if power*a+c > boundary:
            return True
        if power*b+d < boundary:
            return False


def _assign(x, centres):
    j = bisect_left(centres, x)
    if j == 0 or j == len(centres):
        return max(0, j-1)
    if x == centres[j] or _upper_wins(x, centres[j-1], centres[j]):
        return j
    return j-1


def _flow(mass, n):
    """First optimise the common scale, then the active magnitudes."""
    values = sorted(mass)
    if n >= len(values):
        return values, {x: j for j, x in enumerate(values)}
    scale = values[-1]
    centres = [scale*j/n for j in range(1, n+1)]
    labels = [_assign(x, centres) for x in values]
    scale_ratio = (sum(mass[x]*x for x in values) /
                   sum(mass[x]*centres[j] for x, j in zip(values, labels)))
    centres = [scale_ratio*c for c in centres]
    while True:
        labels = [_assign(x, centres) for x in values]
        totals, counts = [Q(0)]*len(centres), [Q(0)]*len(centres)
        for x, j in zip(values, labels):
            totals[j] += mass[x]*x
            counts[j] += mass[x]
        means = [t/c for t, c in zip(totals, counts) if c]
        # Split vacant bins at observed magnitudes with largest weighted residual.
        if len(means) < n:
            def priority(x):
                residual = min(abs(x-y) for y in means)
                return mass[x]*residual*residual/x
            seeds = sorted(values, key=priority, reverse=True)[:n-len(means)]
            means = sorted(means + seeds)
            centres = means
            continue
        if centres == means:
            return means, dict(zip(values, labels))
        centres = means


def quantize(weights, bits, calibration=None):
    """Fit a signed 2**bits LUT to a row-major weight matrix."""
    if type(bits) is not int or not 2 <= bits <= 16:
        raise ValueError("expected a budget in [2, 16]")
    w = _matrix(weights)
    importance = [Q(1)]*len(w[0])
    if calibration is not None:
        for x in _matrix(calibration, len(importance)):
            for k, v in enumerate(x):
                importance[k] += v*v
    mass = {}
    for row in w:
        for x, factor in zip(row, importance):
            mass[abs(x)] = mass.get(abs(x), Q(0)) + factor
    reserve = 0 in mass
    mass.pop(0, None)
    n = 1 << (bits-1)
    if mass:
        means, labels = _flow(mass, n-reserve)
        scale = means[-1]
    else:
        means, labels, scale = [], {}, Q(1)
    pad = n-len(means)
    levels = (Q(0),)*pad + tuple(c/scale for c in means)

    def encode(x):
        if not x:
            return n
        index = pad + labels[abs(x)]
        return n+index if x > 0 else n-1-index
    codes = tuple(tuple(encode(x) for x in row) for row in w)
    return Quantized(bits, codes, tuple(-v for v in reversed(levels))+levels, scale)


def _dot(a, b):
    return sum((x*y for x, y in zip(a, b)), Q(0))


def _quadratic(a, x):
    return _dot(x, (_dot(row, x) for row in a))


def _psd(a, strict=False):
    """Symmetric elimination, retaining the exact singular pivot case."""
    a = [list(row) for row in a]
    for i in range(len(a)):
        pivot = a[i][i]
        if pivot < 0:
            return False
        if not pivot:
            if strict or any(a[i][i+1:]):
                return False
            continue
        for j in range(i+1, len(a)):
            if not a[i][j]:
                continue
            factor = a[i][j]/pivot
            for k in range(j, len(a)):
                a[j][k] -= factor*a[i][k]
    return True


def _inverse(a):
    n = len(a)
    aug = [list(row) + [Q(i == j) for j in range(n)] for i, row in enumerate(a)]
    for i in range(n):
        aug[i] = [x/aug[i][i] for x in aug[i]]
        for j in range(n):
            if i != j:
                aug[j] = [x-aug[j][i]*y for x, y in zip(aug[j], aug[i])]
    return [row[n:] for row in aug]


@dataclass(frozen=True)
class Certificate:
    accepted: bool
    reason: str
    witness: tuple = ()


def anti_flip(weights, candidate, inputs, metric, perturbation, rho):
    """Certify unchanged unique winners at every supplied input, or abstain."""
    w = _matrix(weights)
    d = len(w[0])
    q = _matrix(candidate.decode() if isinstance(candidate, Quantized) else candidate, d)
    xs, h, delta = (_matrix(m, d) for m in (inputs, metric, perturbation))
    if len(w) < 2 or len(q) != len(w) or len(h) != d or len(delta) != d:
        raise ValueError("invalid class count or metric shape")
    if any(m != tuple(zip(*m)) for m in (h, delta)):
        raise ValueError("expected symmetric metric and perturbation")
    if not isinstance(rho, Rational) or not 0 <= rho < 1:
        raise ValueError("expected rational rho in [0, 1)")
    rho = _rational(rho)
    if not _psd(h, strict=True):
        return Certificate(False, "metric")
    for sign in (1, -1):
        bound = [[rho*a+sign*b for a, b in zip(r, s)] for r, s in zip(h, delta)]
        if not _psd(bound):
            return Certificate(False, "spectrum", (sign,))
    inv = _inverse(h)
    shifted = [[a+b for a, b in zip(r, s)] for r, s in zip(h, delta)]
    errors = [[b-a for a, b in zip(r, s)] for r, s in zip(w, q)]
    energies = {}
    for i, x in enumerate(xs):
        scores = [_dot(row, x) for row in w]
        top = scores.index(max(scores))
        dual = _quadratic(inv, x)
        for j in range(len(scores)):
            if top == j:
                continue
            gap = scores[top]-scores[j]
            key = tuple(sorted((top, j)))
            if key not in energies:
                e = [u-v for u, v in zip(errors[top], errors[j])]
                energies[key] = _quadratic(shifted, e)
            lhs, rhs = dual*energies[key], (1-rho)*gap*gap
            if lhs >= rhs:
                return Certificate(False, "margin", (i, top, j, lhs, rhs))
    return Certificate(True, "certified")


def guarded_ladder(weights, inputs, metric, perturbation, rho,
                   budgets=(2, 3, 4, 5), calibration=None):
    """Return a certified payload per budget. None means no safe payload found."""
    weights, inputs, metric, perturbation = map(_matrix, (weights, inputs, metric, perturbation))
    if calibration is not None:
        calibration = _matrix(calibration)
    result = {}
    previous = None
    for bits in sorted(set(budgets)):
        candidate = quantize(weights, bits, calibration)
        cert = anti_flip(weights, candidate, inputs, metric, perturbation, rho)
        if cert.accepted:
            previous = candidate
        result[bits] = previous
    return result
