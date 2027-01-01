"""Model boundary adapters for resident selected readouts and exported native traces."""
from hashlib import sha256
from pathlib import Path

import numpy as np

from engine import array, positive
from pipeline import export, head_contributions, require, sha256_file


def routed(ids, gates, outputs, units):
    """Expand one small top-k trace shard. Scatter repeated routes additively."""
    idx, g, x = np.asarray(ids), array(gates, 2), array(outputs, 3)
    units = positive(units)
    require(idx.shape == g.shape == x.shape[:2] and idx.dtype.kind in "iu"
            and idx.min() >= 0 and idx.max() < units and g.min() >= 0, "invalid top-k")
    rows = np.arange(len(g))[:, None]
    routes = np.zeros((len(g), units))
    contributions = np.zeros((len(g), units, x.shape[-1]))
    np.add.at(routes, (rows, idx), g)
    np.add.at(contributions, (rows, idx), x*g[:, :, None])
    np.divide(contributions, routes[:, :, None], where=routes[:, :, None] > 0,
              out=contributions)
    return routes, contributions


def heads(head_values, out_weight):
    x = head_contributions(head_values, out_weight)
    return np.ones(x.shape[:2]), x


def record(path, *, tokens, tasks, bank_input, dense, family, revision, site, **extra):
    """Store token digests, not text. Every row carries its parent prompt ID."""
    ids = []
    for prompt in tokens:
        a = np.asarray(prompt)
        require(a.ndim == 1 and len(a) and a.dtype.kind in "iu" and a.min() >= 0,
                "expected a complete prompt token vector")
        ids.append(sha256(a.astype("<u8").tobytes()).hexdigest())
    g, x = bank_input
    export(path, family=family, revision=revision, site=site, sample_ids=ids,
           tasks=tasks, routes=g, activations=x, dense=dense, **extra)


class ReadoutBank:
    """Load selected NPZ members only. Build a new view before switching readers."""

    def __init__(self, path, domains=(), *, expected):
        self.path = Path(path)
        groups = (0,)+tuple(sorted(positive(j) for j in domains))
        require(len(set(groups)) == len(groups), "duplicate cartridge")
        self.groups = groups
        self.parts = []
        with open(path, "rb") as fh:
            require(sha256_file(fh) == expected, "bank digest mismatch")
            fh.seek(0)
            with np.load(fh, allow_pickle=False) as f:
                self.owner = f["owner"]
                count = len(f["ranks"])
                require(self.owner.ndim == 1 and self.owner.dtype.kind == "i" and
                        self.owner.min() >= -1 and self.owner.max() < count, "owner")
                for i in groups:
                    require(i < count and f"coeff{i}" in f, "missing readout")
                    idx, coeff, u = (f[name+str(i)] for name in ("units", "coeff", "basis"))
                    require(np.array_equal(idx, np.flatnonzero(self.owner == i)) and
                            idx.dtype.kind in "iu" and coeff.ndim == 3 and u.ndim == 2
                            and (len(idx), u.shape[1]) == (len(coeff), coeff.shape[2])
                            and np.isfinite(coeff).all() and np.isfinite(u).all(), "bad pack")
                    self.parts.append((idx, coeff, u))
        basis = np.column_stack([p[2] for p in self.parts])
        require(np.allclose(basis.T@basis, np.eye(basis.shape[1]), rtol=0, atol=1e-9),
                "bank leakage")
        self.payload = sum(x.nbytes for part in self.parts for x in part)

    def apply(self, gates, features):
        """features(unit_id, active_rows) runs the original upstream unit on demand."""
        g = array(gates, 2)
        require(g.shape[1] == len(self.owner) and g.min() >= 0, "gate alignment")
        require(not np.any(g[:, self.owner < 0]), "unseen unit, replay dense")
        out = np.zeros((len(g), len(self.parts[0][2])))
        for idx, coeff, u in self.parts:
            if not u.size:
                continue
            code = np.zeros((len(g), u.shape[1]))
            for unit, w in zip(idx, coeff, strict=True):
                rows = np.flatnonzero(g[:, unit])
                if len(rows):
                    h = array(features(int(unit), rows), 2)
                    require(h.shape == (len(rows), len(w)), "feature mismatch")
                    code[rows] += g[rows, unit, None]*(h@w)
            out += code@u.T
        require(np.isfinite(out).all(), "readout overflow")
        return out
