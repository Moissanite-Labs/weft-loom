"""Plane rotations and signed product tables, with two exact loss oracles."""
import ctypes as ct
import os
from bisect import bisect_right
from itertools import accumulate
from random import Random

from .engine import digest

D = 65
ROTATIONS = ((65, 0), (63, 16), (60, 25), (56, 33), (52, 39),
             (39, 52), (33, 56), (25, 60), (16, 63))
START = {3: (4, 14, 37, 95), 4: (2, 6, 11, 18, 30, 49, 80, 142)}
I, L = ct.c_int, ct.c_int64


def library():
    lib = ct.CDLL(os.environ["CASCADE_QUANT"])
    lib.ce_loss.argtypes = [ct.POINTER(I), I, I, I, ct.POINTER(I), I, ct.POINTER(L), I]
    lib.ce_loss.restype = I
    lib.ce_repair.argtypes = [ct.POINTER(I), I, I, L, L]
    lib.ce_repair.restype = I
    return lib


def weights(seed, split):
    """Rows of 64. Truncated inverse-power tails with correlated column pairs."""
    rng = Random(f"pair-v1/{seed}/{split}")
    rows = {"train": 32, "guard": 16, "test": 128}[split]
    data = []
    for _ in range(rows * 32):
        x = min(180, (8 if split == "train" else 10)*65536 // rng.randint(1, 65536)) * rng.choice((-1, 1))
        y = min(60, 65536 // rng.randint(1, 65536)) * rng.choice((-1, 1))
        data.extend((x, y + x//2))
    return tuple(data)


class Moments:
    """Independent squared loss via sorted magnitudes and interval moments."""
    def __init__(self, data, a, b):
        z = []
        for x, y in zip(data[::2], data[1::2], strict=True):
            z.extend((abs(a*x+b*y), abs(a*y-b*x)))
        self.z = sorted(z)
        self.s = list(accumulate(self.z, initial=0))
        self.q = list(accumulate((v*v for v in self.z), initial=0))

    def loss(self, levels):
        return self.stats(levels)[0]

    def stats(self, levels):
        i = total = worst = 0
        for j, v in enumerate(levels):
            h = len(self.z) if j+1 == len(levels) else bisect_right(
                self.z, D*(v+levels[j+1])//2)
            total += self.q[h]-self.q[i] - 2*v*D*(self.s[h]-self.s[i]) + (h-i)*(v*D)**2
            if h > i:
                worst = max(worst, (self.z[i]-v*D)**2, (self.z[h-1]-v*D)**2)
            i = h
        return total, worst


class Quant:
    widths = (1, 32)

    def __init__(self, seed, bits, *, train=None, guard=None):
        self.seed, self.bits = seed, bits
        self.base = START[bits]
        self.m = len(self.base)
        self.lib = library()
        train = weights(seed, "train") if train is None else tuple(train)
        guard = weights(seed, "guard") if guard is None else tuple(guard)
        self.data = (train[:64], train, guard)
        for split in self.data:
            if not 0 < len(split) <= 2**20 or len(split) % 2 or any(
                    type(i) is not int or abs(i)>512 for i in split):
                raise ValueError("expected bounded integer pairs")
        if train == guard:
            raise ValueError("reused guard")
        self.arrays = [(I*len(s))(*s) for s in self.data]
        self.ref = [[Moments(s, a, b) for a, b in ROTATIONS] for s in self.data]
        self.limits = (3*self.ref[0][0].loss(self.base)//2,
                       3*self.ref[2][0].loss(self.base)//2)
        self.identity = digest(["product-v1", bits, self.data, self.limits, ROTATIONS])

    def sample(self, rng):
        levels = [max(1, v*rng.randint(45, 165)//100) for v in self.base]
        for j in range(1, self.m):
            levels[j] = max(levels[j], levels[j-1]+1)
        return (rng.randrange(len(ROTATIONS)), *levels)

    def stage0(self, g):
        if len(g) != 1+self.m or not 0 <= g[0] < len(ROTATIONS):
            return dict(ok=False, kind="shape_or_rotation", length=len(g))
        for j in range(1, len(g)):
            if not (g[j-1] if j>1 else 0) < g[j] <= 512:
                return dict(ok=False, kind="level", index=j, value=g[j])
        return dict(ok=True)

    def measure(self, g, split):
        xy = self.arrays[split]
        out = (L*(4+3*self.m))()
        rc = self.lib.ce_loss(xy, len(xy), *ROTATIONS[g[0]], (I*self.m)(*g[1:]),
                              self.m, out, len(out))
        if rc:
            raise ValueError("native domain error")
        return list(out)

    def _obstruction(self, out):
        j = max(range(self.m), key=lambda k: out[4+2*self.m+k])
        return dict(worst=out[2], residual=out[1], code=out[3], channel=j,
                    count=out[4+j], magnitude=out[4+self.m+j])

    def stage1(self, g):
        z = self.measure(g, 0)
        if z[0] > self.limits[0]:
            return dict(ok=False, kind="proxy", error=z[0], limit=self.limits[0],
                        **self._obstruction(z))
        return dict(ok=True, proxy=z[0])

    def stage2(self, g):
        fit, ood = self.measure(g, 1), self.measure(g, 2)
        if ood[0] > self.limits[1]:
            return dict(ok=False, kind="shift", error=ood[0], limit=self.limits[1],
                        **self._obstruction(ood))
        return dict(ok=True, score=-fit[0], secondary=-fit[1], features=[g[0], g[-1]],
                    guard=ood[0], sums=fit[4:4+2*self.m], **self._obstruction(fit))

    def stage3(self, g):
        stats = [group[g[0]].stats(g[1:]) for group in self.ref]
        losses = [pair[0] for pair in stats]
        binding = dict(score=-losses[1], secondary=-stats[1][1],
                       guard=losses[2], features=[g[0], g[-1]])
        return dict(ok=losses[0] <= self.limits[0] and losses[2] <= self.limits[1],
                    kind="moments", losses=losses, bind=binding,
                    seal=digest([self.identity, g, losses]))

    def mutate(self, parent, feedback, rng):
        g = list(parent)
        d = feedback.get("rejection", feedback)
        action = rng.randrange(100)
        if action < 22:
            g[0] = (g[0]+rng.choice((-1, 1))) % len(ROTATIONS)
        elif action < 45 and "sums" in d:
            for j, count in enumerate(d["sums"][:self.m]):
                if count:
                    g[j+1] = self.lib.ce_repair((I*self.m)(*parent[1:]), self.m, j,
                                                 count, d["sums"][j+self.m])
        elif action < 65 and d.get("count", 0):
            j = d["channel"]
            v = self.lib.ce_repair((I*self.m)(*g[1:]), self.m, j, d["count"], d["magnitude"])
            if v < 1:
                raise ValueError("bad centroid")
            g[j+1] = v
        if g == list(parent) or sorted(set(g[1:])) != g[1:]:
            g = list(parent)
            j = 1+(d["code"] if action < 75 and "code" in d else rng.randrange(self.m))
            lo = 1 if j == 1 else g[j-1]+1
            hi = 512 if j == self.m else g[j+1]-1
            delta = rng.choice((-1, 1))*rng.randint(1, max(1, g[j]//4))
            g[j] = min(hi, max(lo, g[j]+delta))
        return tuple(g)

    def test(self, g):
        data = weights(self.seed, "test")
        return Moments(data, *ROTATIONS[g[0]]).loss(g[1:])

    def certificate(self, g):
        if not self.stage0(g)["ok"] or not self.stage3(g)["ok"]:
            raise ValueError("uncertified table")
        return dict(rotation=ROTATIONS[g[0]], denominator=D, positive=g[1:],
                    limits=self.limits, **self.stage3(g))
