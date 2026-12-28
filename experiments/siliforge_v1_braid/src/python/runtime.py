"""Reusable CPU interfaces for local traces and sealed matrix stores."""
from dataclasses import dataclass
import numpy as np


def require(ok, message):
    if not ok:
        raise ValueError(message)


@dataclass(frozen=True)
class CartridgeBank:
    """Physical slot zero is shared. Other slots carry logical expert IDs."""
    shared: np.ndarray
    experts: np.ndarray
    slots: np.ndarray

    @classmethod
    def mount(cls, matrices, order):
        w, ids = np.asarray(matrices), np.asarray(order)
        require(w.ndim == 3 and len(w) >= 2 and w.dtype.kind == "f"
                and np.isfinite(w).all(), "readout matrices")
        require(ids.shape == (len(w)-1,) and ids.dtype.kind in "iu"
                and np.array_equal(np.sort(ids), np.arange(len(ids))), "ownership permutation")
        return cls(w[0], w[1:][ids], np.argsort(ids))

    def read(self, hidden, logical):
        ids = np.asarray(logical)
        require(ids.shape == (len(hidden),) and ids.dtype.kind in "iu"
                and np.all(ids >= 0) and np.all(ids < len(self.slots)), "unregistered expert")
        selected = self.experts[self.slots[ids]]
        return hidden @ self.shared.T + np.einsum("bi,bki->bk", hidden, selected)


class HKV:
    """One finalised KV head across visits with an exact suffix per visit.

    The supplied frame is the first rank coordinates. Pre-rotate queries,
    keys and values in the host for other orthogonal frames. No mass pruning.
    """
    def __init__(self, keys, values, *, hot, span, rank):
        k, v = np.asarray(keys), np.asarray(values)
        require(k.ndim == 3 and k.shape == v.shape and k.dtype == v.dtype and k.dtype.kind == "f"
                and np.isfinite(k).all() and np.isfinite(v).all(), "KV trace")
        depth, n, width = k.shape
        require(all(type(x) is int and x > 0 for x in (hot, rank, span))
                and depth and hot < n and rank <= width, "cache geometry")
        self.depth, self.n, self.width = depth, n, width
        self.rank, self.span, self.hot = rank, span, hot
        anchors = [min(i+span, depth)-1 for i in range(0, depth, span)]
        self.cold = np.stack([a[anchors, :-hot, :rank] for a in (k, v)])
        self.suffix = np.stack([a[:, -hot:] for a in (k, v)])
        self.nbytes = self.cold.nbytes + self.suffix.nbytes
        require(self.nbytes == 2*k.itemsize*(depth*hot*width+len(anchors)*(n-hot)*rank),
                "cache allocation")

    def read(self, visit, query):
        q = np.asarray(query, dtype=np.float64)
        require(type(visit) is int and 0 <= visit < self.depth and
                q.ndim == 2 and q.shape[1] == self.width and np.isfinite(q).all(), "query")
        ck, cv = self.cold[:, visit//self.span]
        k, v = self.suffix[:, visit]
        s = np.column_stack((q[:, :self.rank] @ ck.T, q @ k.T))
        p = np.exp((s-s.max(axis=1, keepdims=True))/np.sqrt(self.width))
        p /= p.sum(axis=1, keepdims=True)
        out = p[:, -self.hot:] @ v
        out[:, :self.rank] += p[:, :-self.hot] @ cv
        return out


def projected_drive(store, name, inputs, attention):
    """Attach a packed projection to a periodic trace at the post-sensor seam.

    Quantise projection logits on the same 1/1024 grid as braid.dense.
    The KV projection is already in sensor units. Use the same rounding on
    unmodified floating logits and pass both streams into commit().
    """
    projected = store.linear(name, inputs)
    require(np.isfinite(projected).all() and np.max(abs(projected)) < 2**30,
            "invalid projection range")
    return np.rint(projected*1024).astype(np.int64), attention


def commit(mlp, attention, ref_mlp, ref_attention, *, adaptive=True):
    """Online paired sensors and fail-closed quotient-clock decision.

    Only applicable to isolated routes and the two-phase, eight-visit
    recurrence. For a new router compare full and candidate routes first.
    """
    import braid
    m, k, m0, k0 = map(np.asarray, (mlp, attention, ref_mlp, ref_attention))
    require(m.ndim == 2 and m.shape == m0.shape and k.shape == k0.shape == (2, *m.shape),
            "incompatible phases")
    for a in (m, k, m0, k0):
        require(a.dtype == np.int64 and np.all(a < 2**40) and np.all(a > -(2**40)),
                "integer sensor input required")
    eq = abs(m-m0).max(axis=1)
    ek = abs(k-k0).max(axis=(0, 2))
    return braid.clock(m[None]+2*k, eq, ek, adaptive=adaptive,
                       replay=lambda ids: m0[None, ids]+2*k0[:, ids])
