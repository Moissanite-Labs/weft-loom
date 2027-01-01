#!/usr/bin/env python3
"""ASTRA-3 deterministic task generators + exact graph-coprocessor solvers.

Pure NumPy/int (no floats in the exact solvers). Each structured task produces:
  x      : [n, L, IN_DIM] one-hot/entry encoding (IN_DIM=26, matching the verified C17 form)
  y      : [n] integer label in 0..C-1
  factors: list of per-example raw structured factors (for the deterministic coprocessor)

Tasks: copy, reach (multi-hop layered reachability), S5 (permutation composition),
DAG (rational affine update, label 3y+233), S4xZ2 (non-Abelian group composition).
"""
from __future__ import annotations

import numpy as np
from itertools import permutations

IN_DIM = 26
_S5 = list(permutations(range(5)))
_S4 = list(permutations(range(4)))


def _enc(x: np.ndarray, nfeat: int) -> np.ndarray:
    """Build the fixed 26-dim token encoding; factor entries in the first `nfeat` slots,
    query flag in slot 25."""
    n, L = x.shape[0], x.shape[1]
    out = np.zeros((n, L, IN_DIM), dtype=np.float32)
    out[:, :, :nfeat] = x.reshape(n, L, nfeat)
    out[:, -1, 25] = 1.0
    return out


# ---------------------------------------------------------------------------
# Exact coprocessor solvers (integer/rational, deterministic)
# ---------------------------------------------------------------------------
def coprocessor_copy(factors):
    return np.array([int(a[-1, 0, 1] > 0) for a in factors], dtype=np.int64)


def coprocessor_reach(factors):
    out = []
    for a in factors:
        r = {0}
        for m in a:
            r = {j for i in r for j in range(3) if m[i, j]}
        out.append(int(0 in r))
    return np.array(out, dtype=np.int64)


def coprocessor_s5(factors):
    out = []
    for a in factors:
        p = list(range(5))
        for m in a:
            p = [int(m[i].argmax()) for i in p]
        out.append(_S5.index(tuple(p)))
    return np.array(out, dtype=np.int64)


def coprocessor_dag(factors):
    from fractions import Fraction as Q
    out = []
    for a in factors:
        x, y = Q(1, 3), Q(2, 3)
        for m in a:
            x, y = y, y + int(m[0, 1]) * x
        out.append(3 * y + 233)
    return np.array(out, dtype=np.int64)


def coprocessor_s4z2(factors):
    # factors: list of (perm[4] int array, bit int) per step; compose in order.
    out = []
    for seq in factors:
        p = list(range(4))
        b = 0
        for perm, bit in seq:
            p = [perm[i] for i in p]
            b ^= int(bit)
        out.append(_S4.index(tuple(p)) * 2 + b)
    return np.array(out, dtype=np.int64)


# ---------------------------------------------------------------------------
# Structured task generators
# ---------------------------------------------------------------------------
def _unique_factor_rows(rng, gen, n_total):
    rows, seen = [], set()
    while len(rows) < n_total:
        a = gen(rng)
        key = a.tobytes()
        if key in seen:
            continue
        seen.add(key)
        rows.append(a)
    return rows


def make_copy(seed, L=10, n=1024):
    rng = np.random.default_rng(seed)

    def gen(r):
        s = r.choice([-1, 1], L)
        return np.array([[[0, s[i]], [1, 1]] for i in range(L)], dtype=np.int64)

    rows = _unique_factor_rows(rng, gen, n)
    y = coprocessor_copy(np.array(rows))
    x = _enc(np.array(rows, dtype=np.float32), 4)
    return x, y, rows


def make_reach(seed, L=10, n=1024):
    rng = np.random.default_rng(seed)

    def gen(r):
        return (r.random((L, 3, 3)) < 0.36).astype(np.int64)

    rows = _unique_factor_rows(rng, gen, n)
    y = coprocessor_reach(np.array(rows))
    x = _enc(np.array(rows, dtype=np.float32), 9)
    return x, y, rows


def make_s5(seed, L=10, n=1024):
    rng = np.random.default_rng(seed)

    def gen(r):
        return np.array([np.eye(5, dtype=np.int64)[r.permutation(5)] for _ in range(L)])

    rows = _unique_factor_rows(rng, gen, n)
    y = coprocessor_s5(np.array(rows))
    x = _enc(np.array(rows, dtype=np.float32), 25)
    return x, y, rows


def make_dag(seed, L=10, n=1024):
    rng = np.random.default_rng(seed)

    def gen(r):
        s = r.choice([-1, 1], L)
        return np.array([[[0, s[i]], [1, 1]] for i in range(L)], dtype=np.int64)

    rows = _unique_factor_rows(rng, gen, n)
    y = coprocessor_dag(np.array(rows))
    x = _enc(np.array(rows, dtype=np.float32), 4)
    return x, y, rows


def make_s4z2(seed, K=6, n=1024):
    rng = np.random.default_rng(seed)
    rows = []
    seen = set()
    while len(rows) < n:
        seq = []
        key = b""
        for _ in range(K):
            perm = rng.permutation(4)
            bit = int(rng.integers(0, 2))
            seq.append((perm, bit))
            key += perm.tobytes() + bytes([bit])
        if key in seen:
            continue
        seen.add(key)
        rows.append(seq)
    y = coprocessor_s4z2(rows)
    mat = np.zeros((n, K, 17), dtype=np.float32)
    for i, seq in enumerate(rows):
        for t, (perm, bit) in enumerate(seq):
            mat[i, t, :16] = np.eye(4, dtype=np.float32)[perm].reshape(-1)
            mat[i, t, 16] = bit
    x = _enc(mat, 17)
    return x, y, rows


TASKS = {
    "copy": {"C": 2, "make": make_copy, "coprocessor": coprocessor_copy, "d": 2},
    "reach": {"C": 2, "make": make_reach, "coprocessor": coprocessor_reach, "d": 3},
    "S5": {"C": 120, "make": make_s5, "coprocessor": coprocessor_s5, "d": 5},
    "DAG": {"C": 467, "make": make_dag, "coprocessor": coprocessor_dag, "d": 2},
    "S4xZ2": {"C": 48, "make": make_s4z2, "coprocessor": coprocessor_s4z2, "d": 5},
}


def make_task(task, seed, L=10, n=1024, **kw):
    spec = TASKS[task]
    if task == "S4xZ2":
        return spec["make"](seed, K=L, n=n, **kw)
    return spec["make"](seed, L=L, n=n, **kw)


def split(x, y, n_train=768):
    return x[:n_train], y[:n_train], x[n_train:], y[n_train:]


# ---------------------------------------------------------------------------
# OOD / contradiction corruption for AUROC
# ---------------------------------------------------------------------------
def corrupt_input(x, rng, frac=0.5):
    """Scramble `frac` of the factor entries in a copy of x -> OOD/contradiction input."""
    z = x.copy()
    n, L, D = z.shape
    mask = rng.random((n, L)) < frac
    # zero out the query flag column from scrambling scope
    for i in range(n):
        for t in range(L):
            if mask[i, t]:
                z[i, t, : D - 1] = rng.random(D - 1).astype(np.float32) * 2.0 - 1.0
    z[:, -1, 25] = 1.0
    return z
