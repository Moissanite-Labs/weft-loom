"""Functional, batched-over-time Local42 block. No framework dependencies."""
import numpy as np
import avian
from graph import execute


def initialize(d, seed=42):
    if d < 2 or d % 2:
        raise ValueError("even width required")
    rng = np.random.default_rng(seed)
    return np.r_[np.arange(d//2)/(2*d), np.geomspace(.25, 12., d//2),
                 rng.normal(size=d)/np.sqrt(d), 0., rng.normal(size=5*d)/np.sqrt(5)]


def fields(p, d):
    return p[:d//2], p[d//2:d], p[d:2*d], p[2*d], p[2*d+1:].reshape(5, d)


def validate(x, src, f, ok, p, unit, grad=None):
    n, d = x.shape
    if (not n or not d or d % 2 or src.ndim != 2 or src.shape[0] != n
            or not src.shape[1] or f.shape != (n, 5) or ok.shape != (n,)
            or p.shape != (7*d+1,) or not np.isfinite(unit) or unit <= 0
            or np.any(src < -1) or np.any(src >= n)
            or (grad is not None and grad.shape != x.shape)):
        raise ValueError("invalid block shape, edge, or unit")


def gates(x, f, w, bias, projection):
    return .5+.5*np.tanh(.5*(x @ w + bias)), np.tanh(f @ projection)


def forward(x, src, f, ok, p, unit=64.):
    validate(x, src, f, ok, p, unit)
    beta, omega, w, bias, projection = fields(p, x.shape[1])
    s, v = gates(x, f, w, bias, projection)
    return x + avian.mix(x, src, beta, omega, unit) + (s*ok)[:, None]*v


def backward(x, src, f, ok, p, grad, unit=64.):
    validate(x, src, f, ok, p, unit, grad)
    beta, omega, w, bias, projection = fields(p, x.shape[1])
    s, v = gates(x, f, w, bias, projection)
    ds = ok*s*(1-s)*(grad*v).sum(1)
    dv = (ok*s)[:, None]*grad*(1-v*v)
    dx, db, dw = avian.pullback(x, src, beta, omega, unit, grad)
    dp = np.r_[db, dw, x.T @ ds, ds.sum(), (f.T @ dv).ravel()]
    return dx + grad + ds[:, None]*w, dp, dv @ projection.T


def run(x, program, src, p, unit=64., native=None):
    """Returns hidden rows and the certificate-bearing discrete trace."""
    trace = execute(program, native)
    engine = forward if native is None else native.forward
    return engine(x, src, trace.features, trace.valid, p, unit), trace



class LastLayer:
    """Optional inference cache for a new architecture with V tied to J K."""
    def __init__(self, hidden, projection):
        self.keys = np.ascontiguousarray(hidden @ projection, dtype=np.float64)
        if self.keys.ndim != 2 or not self.keys.size or self.keys.shape[1] % 2:
            raise ValueError("expected nonempty even-width keys")

    def read(self, query, rows, native=None):
        from graph import indices
        rows = indices(rows, 0, len(self.keys))
        q = np.ascontiguousarray(query, dtype=np.float64)
        if q.shape != (self.keys.shape[1],):
            raise ValueError("bad query width")
        if native is not None:
            return native.read(self.keys, rows, q)
        k = self.keys[rows]
        logits = k @ q / np.sqrt(len(q))
        w = np.exp(logits-logits.max())
        v = (w @ k)/w.sum()
        return np.column_stack((-v[1::2], v[::2])).ravel()
