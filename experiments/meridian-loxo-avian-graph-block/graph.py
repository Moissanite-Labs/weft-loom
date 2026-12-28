"""Discrete inputs are validated at the boundary. No derivative crosses this API."""
from dataclasses import dataclass
from fractions import Fraction
from typing import Callable, Generic, TypeVar
import numpy as np

T = TypeVar("T")


@dataclass(frozen=True)
class Semiring(Generic[T]):
    zero: T
    plus: Callable[[T, T], T]
    times: Callable[[T, T], T]


Q = Semiring(Fraction(0), Fraction.__add__, Fraction.__mul__)
GF2 = Semiring(0, int.__xor__, int.__and__)


@dataclass(frozen=True)
class Sparse(Generic[T]):
    size: int
    edges: tuple[tuple[int, int, T], ...]  # source, target, weight
    ring: Semiring[T]

    def step(self, x):
        if len(x) != self.size:
            raise ValueError("wrong vertex count")
        y = [self.ring.zero]*self.size
        for i, j, weight in self.edges:
            if not 0 <= i < self.size or not 0 <= j < self.size:
                raise IndexError("unknown vertex")
            if self.ring is GF2 and (weight not in (0, 1) or x[i] not in (0, 1)):
                raise ValueError("expected bits")
            if self.ring is Q and not (isinstance(weight, Fraction) and isinstance(x[i], Fraction)):
                raise TypeError("rational update requires Fraction")
            y[j] = self.ring.plus(y[j], self.ring.times(weight, x[i]))
        return y


@dataclass(frozen=True)
class Word:
    steps: np.ndarray  # L permutations, each of 0..4


@dataclass(frozen=True)
class Pointers:
    successor: np.ndarray
    hops: int


@dataclass(frozen=True)
class Chain:
    endpoints: np.ndarray  # E pairs, parallel edges and loops allowed
    selected: np.ndarray
    demand: np.ndarray     # one bit per vertex


@dataclass(frozen=True)
class Digits:
    ab: np.ndarray  # little-endian pairs of decimal digits


@dataclass(frozen=True)
class Trace:
    exact: np.ndarray
    features: np.ndarray   # L x 5 continuous input to the gate
    valid: np.ndarray      # structural validity, separate from relevance


def indices(x, width, upper):
    a = np.asarray(x)
    dims = (len(a), width) if width else (len(a),)
    if (a.shape != dims or not len(a) or a.dtype.kind not in "iub"
            or len(a) >= 2**31 or np.any(a < 0) or np.any(a >= upper)):
        raise ValueError("invalid discrete field")
    return np.ascontiguousarray(a, np.int32)


def prefix(steps):
    """Inclusive composition, right operand acts last. Handles arbitrary lengths."""
    z = steps.copy()
    stride = 1
    while stride < len(z):
        z[stride:] = np.take_along_axis(z[stride:], z[:-stride], axis=1)
        stride *= 2
    return z


def jump(succ, hops):
    y = np.arange(len(succ), dtype=np.int32)
    while hops:
        if hops & 1:
            y = succ[y]
        hops >>= 1
        if hops:
            succ = succ[succ]
    return y


def boundary(edges, bits, n):
    y = np.zeros(n, dtype=np.int32)
    for side in edges.T:
        np.bitwise_xor.at(y, side, bits)
    return y


def add(ab):
    sums = ab.sum(1, dtype=np.int32)
    transfer = ((sums[:, None] + np.arange(2)) >= 10).astype(np.int32)
    carries = prefix(transfer)[:, 0]
    out = np.empty(len(ab)+1, np.int32)
    out[:-1] = (sums + np.r_[0, carries[:-1]]) % 10
    out[-1] = carries[-1]
    return out


def execute(program, native=None):
    """Each operation produces an exact answer and a lossy neural view."""
    nlib = native
    if isinstance(program, Word):
        u = indices(program.steps, 5, 5)
        if not np.all(np.sort(u, axis=1) == np.arange(5)):
            raise ValueError("expected S5 elements")
        y = prefix(u) if nlib is None else nlib.prefix(u)
        return Trace(y, (y-2)*0.5, np.ones(len(y)))
    if isinstance(program, Pointers):
        u = indices(program.successor, 0, len(program.successor))
        h = program.hops
        if not isinstance(h, int) or not 0 <= h < 2**64:
            raise ValueError("bad hop count")
        y = jump(u, h) if nlib is None else nlib.jump(u, h)
    elif isinstance(program, Chain):
        n = len(program.demand)
        e = indices(program.endpoints, 2, n)
        x = indices(program.selected, 0, 2)
        b = indices(program.demand, 0, 2)
        if len(e) != len(x):
            raise ValueError("one bit per edge required")
        y = boundary(e, x, n) if nlib is None else nlib.boundary(e, x, n)
        # One packet-level certificate. All vertices abstain on any bad syndrome.
        return Trace(y, np.eye(5)[y], np.full(n, float(np.array_equal(y, b))))
    elif isinstance(program, Digits):
        u = indices(program.ab, 2, 10)
        y = add(u) if nlib is None else nlib.add(u)
        feat = np.eye(5)[y[:-1] % 5] * np.where(y[:-1, None] < 5, 1., -1.)
        return Trace(y, feat, np.ones(len(u)))
    else:
        raise TypeError("unknown program")
    return Trace(y, np.eye(5)[y % 5], np.ones(len(y)))

