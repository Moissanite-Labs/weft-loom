"""CPU reference implementation. All arrays are real, row-major in the file format."""
from dataclasses import dataclass
from fractions import Fraction as F
from math import isqrt
from numbers import Integral
from typing import Callable

import numpy as np


def array(x, ndim):
    a = np.asarray(x)
    if a.ndim != ndim or not a.size or a.dtype.kind not in "fiu":
        raise ValueError(f"expected nonempty real {ndim}-tensor")
    a = a.astype(np.float64, copy=False)
    if not np.all(np.isfinite(a)):
        raise ValueError("nonfinite input")
    return a


def positive(n):
    if isinstance(n, bool) or not isinstance(n, Integral) or n < 1:
        raise ValueError("expected positive integer")
    return int(n)


def basis(x, rank, locked):
    """Columns of a constrained, uncentred PCA, in priority order."""
    rank = min(positive(rank), x.shape[1] - locked.shape[1])
    if not rank:
        return locked[:, :0]
    y = x - (x @ locked) @ locked.T
    _, s, vt = np.linalg.svd(y, full_matrices=False)
    tol = np.finfo(float).eps * max(x.shape) * np.linalg.norm(x) * 8
    k = min(rank, int(np.sum(s > tol)))
    u = vt[:k].T
    # Keep even tiny selected axes orthogonal to the preceding spaces.
    q, _ = np.linalg.qr(u - locked @ (locked.T @ u), mode="reduced")
    if np.linalg.norm(locked.T @ q) > 1e-9:
        raise ArithmeticError("unstable deflation")
    return q


class CartridgeExtractor:
    """Labels 1..m identify tasks. 0 is shared and -1 is unobserved."""

    @staticmethod
    def assign(tasks, routes):
        y = np.asarray(tasks)
        g = array(routes, 2)
        if y.shape != (len(g),) or y.dtype.kind not in "iu" or np.any(g < 0):
            raise ValueError("task or routing schema")
        ids = np.unique(y)
        if len(ids) < 2 or not np.array_equal(ids, np.arange(1, len(ids)+1)):
            raise ValueError("need consecutive task IDs from 1")
        use = np.stack([np.any(g[y == j] > 0, axis=0) for j in ids])
        count = use.sum(axis=0)
        return np.where(count == 0, -1, np.where(count == 1, use.argmax(0)+1, 0))

    def fit(self, tasks, routes, activations, ranks):
        g = array(routes, 2)
        x = array(activations, 3)
        if x.shape[:2] != g.shape:
            raise ValueError("routes and unit contributions differ")
        owner = self.assign(tasks, g)
        if len(ranks) != len(np.unique(tasks)) + 1:
            raise ValueError("one rank per owner, including core")
        locked = np.empty((x.shape[-1], 0))
        bases = []
        for j, rank in enumerate(ranks):
            mask = owner == j
            z = np.einsum("nu,nud->nd", g[:, mask], x[:, mask])
            u = basis(z, rank, locked)
            locked = np.column_stack((locked, u))
            bases.append(u)
        self.owner, self.bases = owner, tuple(bases)
        return self

    def compose(self, routes, activations, domains=(), project=True):
        g, x = array(routes, 2), array(activations, 3)
        if (x.shape[:2] != g.shape or len(self.owner) != g.shape[1]
                or x.shape[-1] != len(self.bases[0]) or np.any(g < 0)):
            raise ValueError("incompatible bank")
        if np.any(g[:, self.owner < 0]):
            raise ValueError("unknown route, replay dense")
        ids = [0] + [positive(i) for i in domains]
        if len(set(ids)) != len(ids) or max(ids) >= len(self.bases):
            raise ValueError("duplicate or unknown domain")
        out = np.zeros((len(g), x.shape[-1]))
        for i in sorted(ids):
            m = self.owner == i
            z = np.einsum("nu,nud->nd", g[:, m], x[:, m])
            u = self.bases[i]
            out += (z @ u) @ u.T if project else z
        return out

    def leakage(self):
        return np.array([[np.linalg.norm(u.T @ v, 2) if u.size and v.size else 0.
                          for u in self.bases] for v in self.bases])

    def pack_linear(self, weights, group):
        """Fold a fixed readout [unit,hidden,d] into selected coefficients."""
        w = array(weights, 3)
        if (len(w) != len(self.owner) or w.shape[2] != len(self.bases[0])
                or group not in range(len(self.bases))):
            raise ValueError("invalid linear readout")
        idx = np.flatnonzero(self.owner == group)
        u = self.bases[group]
        return idx, w[idx] @ u, u


def softmax(scores):
    p = np.exp(scores - np.max(scores))
    return p / p.sum()


def attention(q, k, v):
    p = softmax(k @ q / np.sqrt(len(q)))
    return p @ v, p


def rational_dot(x, y):
    return sum((F(float(a))*F(float(b)) for a, b in zip(x, y, strict=True)), F(0))


def memory(depth, tokens, width, span, hot, rank, block, itemsize=8):
    """Count dense and packed payload bytes per KV head, with boxes and bases."""
    l, t, d, s, c, r, b, w = map(positive, (
        depth, tokens, width, span, hot, rank, block, itemsize))
    h = t - c
    if h < 1 or r > min(d, h) and r != d:
        raise ValueError("invalid hot length or rank")
    groups = (l+s-1)//s
    overhead = (d if r < d else 0) + (h+b-1)//b
    return 2*w*l*t*d, 2*w*(l*c*d + groups*r*(h + overhead))


@dataclass(frozen=True)
class Read:
    out: np.ndarray
    prob: np.ndarray
    mass_cap: F
    skipped: int


class HKVCompressor:
    """Finalized prefix, exact hot suffix. Each depth is an executed visit."""

    def __init__(self, span, hot, rank, block=32):
        self.span, self.hot, self.rank, self.block = map(positive, (span, hot, rank, block))

    def fit(self, keys, values):
        k, v = array(keys, 3), array(values, 3)
        if k.shape != v.shape:
            raise ValueError("KV shape mismatch")
        l, t, d = k.shape
        dense, packed = memory(l, t, d, self.span, self.hot, self.rank, self.block)
        h, b = t-self.hot, self.block
        anchors = [min(a+self.span, l)-1 for a in range(0, l, self.span)]
        suffix = np.stack([k[:, h:], v[:, h:]])
        cold = np.stack([k[anchors, :h], v[anchors, :h]])
        maps = None
        if self.rank < d:
            _, _, vt = np.linalg.svd(cold, full_matrices=False)
            maps = vt[:, :, :self.rank, :].copy()
            cold = cold @ maps.swapaxes(-1, -2)
        chunks = [cold[0, :, i:i+b] for i in range(0, h, b)]
        boxes = np.stack([np.stack([x.min(1), x.max(1)]) for x in chunks], axis=2)
        actual = sum(x.nbytes for x in (suffix, cold, boxes, maps) if x is not None)
        if packed != actual:
            raise ArithmeticError("cache layout differs from accounting")
        self.shape = k.shape
        self.suffix, self.codes, self.maps, self.boxes = suffix, cold, maps, boxes
        self.bytes = dense, actual
        return self

    def _group(self, layer):
        if not isinstance(layer, Integral) or not 0 <= layer < self.shape[0]:
            raise ValueError("invalid depth")
        return int(layer)//self.span

    def restore(self, layer):
        j = self._group(layer)
        x = self.codes[:, j]
        if self.maps is not None:
            x = x @ self.maps[:, j]
        return np.concatenate([x, self.suffix[:, layer]], axis=1)

    def _screen(self, q, layer, budget):
        # Exact over binary inputs. No inward rounding of a bound or dot.
        j = self._group(layer)
        zq = list(map(F, map(float, q))) if self.maps is None else [
            rational_dot(row, q) for row in self.maps[0, j]]
        best = max(rational_dot(row, q) for row in self.suffix[0, layer])
        h, d = self.codes.shape[2], self.shape[2]
        keep = np.ones(h, bool)
        cap = F(0)
        for a in range(0, h, self.block):
            lo, hi = self.boxes[:, j, a//self.block]
            ub = sum(z*F(float(u if z >= 0 else l)) for z, l, u in zip(zq, lo, hi))
            if ub >= best:
                continue
            gap = (best-ub)/(isqrt(d-1)+1)
            n = min(self.block, h-a)
            cost = n / (1+gap/64)**64
            if cap + cost <= budget:
                keep[a:a+n] = False
                cap += cost
        return keep, cap

    def read(self, layer, query, budget=0, current=None):
        j = self._group(layer)
        q = array(query, 1)
        budget = F(budget)
        if len(q) != self.shape[2] or not 0 <= budget < 1:
            raise ValueError("query width or drop budget")
        h = self.codes.shape[2]
        if current is not None and budget:
            raise ValueError("screening needs the committed suffix")
        if budget:
            keep, cap = self._screen(q, layer, budget)
        else:
            keep, cap = np.ones(h, bool), F(0)
        qz = self.maps[0, j] @ q if self.maps is not None else q
        ks, vs = self.suffix[:, layer]
        if current is not None:
            last = array(current, 2)
            if last.shape != (2, len(q)):
                raise ValueError("current KV shape")
            ks, vs = ks.copy(), vs.copy()
            ks[-1], vs[-1] = last
        score = np.full(self.shape[1], -np.inf)
        score[:h][keep] = self.codes[0, j, keep] @ qz
        score[h:] = ks @ q
        p = softmax(score / np.sqrt(len(q)))
        out = p[:h][keep] @ self.codes[1, j, keep]
        if self.maps is not None:
            out = out @ self.maps[1, j]
        out += p[h:] @ vs
        if not np.isfinite(out).all():
            raise ArithmeticError("attention overflow")
        return Read(out, p, cap, int((~keep).sum()))

    def audit(self, k, v, queries, budget=0):
        """Floating diagnostics on matched traces. Query index is the final token."""
        k, v, queries = array(k, 3), array(v, 3), array(queries, 2)
        l, _, d = self.shape
        if k.shape != self.shape or v.shape != self.shape or queries.shape != (l, d):
            raise ValueError("audit alignment")
        rows = []
        for i, q in enumerate(queries):
            y, p = attention(q, k[i], v[i])
            a = self.read(i, q, budget)
            kr, vr = self.restore(i)
            err = np.linalg.norm(k[i]-kr, axis=1).max() * np.linalg.norm(q)/np.sqrt(d)
            value_err = np.linalg.norm(v[i]-vr, axis=1).max()
            l1_cap = err + 2*float(a.mass_cap)
            out_cap = value_err + np.linalg.norm(v[i], axis=1).max()*l1_cap
            rows.append(dict(l1=float(abs(p-a.prob).sum()), l1_cap=float(l1_cap),
                             output=float(np.linalg.norm(y-a.out)), output_cap=float(out_cap),
                             skipped=a.skipped))
        return rows


class CoherenceRouter:
    """Exact two-sample high-frequency energy on integer traces."""
    actions = ("keep", "swap", "loop", "verify")

    @staticmethod
    def measure(x, y):
        x, y = tuple(x), tuple(y)
        if not x or len(x) != len(y) or any(not isinstance(a, Integral) for a in x+y):
            raise ValueError("need equal nonempty integer traces")
        e, n = 0, 0
        for a, b in zip(map(int, x), map(int, y)):
            e += a*a+b*b
            n += (a-b)**2
        return F(n, 2*e) if e else F(1)

    @classmethod
    def decide(cls, x, y):
        drift = cls.measure(x, y)
        return cls.actions[sum(drift >= t for t in (F(1, 8), F(1, 3), F(3, 4)))]

    @classmethod
    def dispatch(cls, x, y, *, keep: Callable, swap: Callable,
                 loop: Callable, verify: Callable, check: Callable):
        """Speculative callbacks must not mutate committed state. At most one retry."""
        action = cls.decide(x, y)
        if action != "verify":
            candidate = dict(keep=keep, swap=swap, loop=loop)[action]()
            if check(candidate):
                return action, candidate
        result = verify()
        if not check(result):
            raise ArithmeticError("deterministic verification failed")
        return "verify", result


    def __init__(self, reference, active):
        self.reference = tuple(reference)
        self.measure(self.reference, self.reference)
        self.active = positive(active)

    def step(self, signal, proposed, *, run, verify, check):
        """One stream per sequence. Candidate returns (result, accepted_signal).
        Decisions use only the previous committed signal and the current probe.
        A verifier supplies its own replacement signal on rollback.
        """
        proposed = positive(proposed)
        def valid(pair):
            self.measure(self.reference, pair[1])
            return check(pair[0])
        action, (result, accepted) = self.dispatch(
            self.reference, signal, keep=lambda: run(self.active, 0),
            swap=lambda: run(proposed, 0), loop=lambda: run(self.active, 1),
            verify=verify, check=valid)
        self.reference = tuple(accepted)
        if action == "swap":
            self.active = proposed
        return action, result
