"""Checked front door for the C++17 kernels. Low-level graph methods take validated IDs."""
import ctypes as ct
from pathlib import Path
import numpy as np
from block import validate
from graph import indices

N, P, R = ct.c_size_t, ct.c_void_p, ct.c_double


def ptr(a, kind=np.float64):
    if a.dtype != kind or not a.flags.c_contiguous or not a.flags.aligned:
        raise TypeError("expected aligned C order array of " + str(kind))
    return a.ctypes.data


def ids(a):
    return ptr(a, np.int32)


class Native:
    def __init__(self):
        self.lib = ct.CDLL(str(Path(__file__).resolve().parent.parent / "work/block.so"))
        for name, args in dict(read_tied=[N,N]+[P]*4, lo=[N,N]+[P]*8, block=[N,N,N,R]+[P]*9,
                               word_block=[N,N,N,R]+[P]*8, scan=[N,N,P,P],
                               carry=[N,P,P], syndrome=[N,N,P,P,P],
                               pointers=[N,ct.c_uint64,P,P,P,P]).items():
            f = getattr(self.lib, name)
            f.argtypes, f.restype = args, None

    def loxo(self, x, t, p, g=None):
        n, d = x.shape
        if (not n or not d or d%2 or t.shape != (n,) or p.shape != (d,)
                or (g is not None and g.shape != (n,d))):
            raise ValueError("bad loxo inputs")
        y = np.empty_like(x)
        args = n, d, ptr(x), ptr(t), ptr(p), ptr(y)
        if g is None:
            self.lib.lo(*args, None, None, None, None)
            return y
        dx, dt, dp = map(np.empty_like, (x,t,p))
        self.lib.lo(*args, ptr(g), ptr(dx), ptr(dt), ptr(dp))
        return y, dx, dt, dp

    def forward(self, x, src, f, ok, p, unit=64.):
        validate(x, src, f, ok, p, unit)
        y = np.empty_like(x)
        self.lib.block(*x.shape, src.shape[1], unit, ids(src), ptr(x), ptr(f),
                       ptr(ok), ptr(p), ptr(y), None, None, None)
        return y

    def backward(self, x, src, f, ok, p, grad, unit=64.):
        validate(x, src, f, ok, p, unit, grad)
        dx, dp, df = map(np.empty_like, (x,p,f))
        self.lib.block(*x.shape, src.shape[1], unit, ids(src), ptr(x), ptr(f),
                       ptr(ok), ptr(p), ptr(dx), ptr(grad), ptr(dp), ptr(df))
        return dx, dp, df

    def prepare_word(self, x, src, steps, ok, p, unit=64.):
        """Validate once, return an allocation-free call and its live arrays.

        Keep inputs unmodified while the call is in use.
        """
        u = indices(steps, 5, 5)
        if len(u) != len(x) or not np.all(np.sort(u, axis=1) == np.arange(5)):
            raise ValueError("invalid permutation input")
        y, z, f = np.empty_like(x), np.empty_like(u), np.empty(u.shape)
        validate(x, src, f, ok, p, unit)
        args = (*x.shape, src.shape[1], unit, ids(src), ptr(x), ids(u),
                ptr(ok), ptr(p), ids(z), ptr(f), ptr(y))
        buffers = (x, src, u, ok, p, z, f, y)

        def call():
            self.lib.word_block(*args)
            return buffers[-1]
        return call, buffers

    def prefix(self, u):
        z = np.empty_like(u)
        self.lib.scan(*u.shape, ids(u), ids(z))
        return z

    def jump(self, u, h):
        y, a, b = (np.empty_like(u) for _ in range(3))
        self.lib.pointers(len(u), h, ids(u), ids(y), ids(a), ids(b))
        return y

    def add(self, u):
        y = np.empty(len(u)+1, np.int32)
        self.lib.carry(len(u), ids(u), ids(y))
        return y

    def boundary(self, e, x, n):
        y = np.empty(n, np.int32)
        self.lib.syndrome(len(e), n, ids(e), ids(x), ids(y))
        return y


    def read(self, keys, rows, query):
        y = np.empty_like(query)
        self.lib.read_tied(len(query),len(rows),ids(rows),ptr(keys),ptr(query),ptr(y))
        return y
