"""Rank-based sparse communication. Indices always name sources for each target."""
import numpy as np
from geometry import transport, adjoint


def neighbors(n, degree=2, mode="global", stage=0):
    if n < 1 or degree < 2 or stage < 0 or max(n, degree) >= 2**31:
        raise ValueError("invalid communication shape")
    i = np.arange(n)[:, None]
    r = np.arange(degree)[None, :]
    if mode == "global":
        src = (degree*i + r) % n
    elif mode == "local":
        # Nearest by circular rank, ties broken toward the predecessor. Includes self.
        src = (i + np.where(r % 2, -(r+1)//2, r//2)) % n
    elif mode == "causal":
        stride = min(n, degree**min(stage, n.bit_length()))
        src = np.maximum(i - stride*r, -1)
    else:
        raise ValueError("unknown schedule")
    return src.astype(np.int32)


def sync(x, src):
    """Pure consensus. Missing sources have value zero."""
    return (x[np.maximum(src, 0)] * (src >= 0)[..., None]).mean(1)


def gather(x, src, unit):
    if unit <= 0 or not np.isfinite(unit):
        raise ValueError("unit must be finite and positive")
    ok = src >= 0
    t = (np.arange(len(x))[:, None] - src) * ok / unit
    return x[np.maximum(0, src)] * ok[..., None], t


def mix(x, src, beta, omega, unit):
    u, t = gather(x, src, unit)
    return transport(u, t, beta, omega, two_way=True).mean(1)


def pullback(x, src, beta, omega, unit, grad):
    u, t = gather(x, src, unit)
    g = np.broadcast_to(grad[:, None, :] / src.shape[1], u.shape)
    du, _, db, dw = adjoint(u, t, beta, omega, g, two_way=True)
    dx = np.zeros_like(x)
    valid = src >= 0
    np.add.at(dx, src[valid], du[valid])
    return dx, db, dw


def multiscale(x, power=0.5):
    """Optional self-adjoint mixture of block means on a dyadic rank tree."""
    n = len(x)
    if n < 1 or n & (n-1) or power <= 0:
        raise ValueError("positive power and power-of-two length required")
    levels = [x]
    while len(levels[-1]) > 1:
        z = levels[-1]
        levels.append((z[::2]+z[1::2])*0.5)
    weights = np.exp2(-power*np.arange(len(levels)))
    weights /= weights.sum()
    y = weights[-1]*levels[-1]
    for j in range(len(levels)-2, -1, -1):
        y = np.repeat(y, 2, axis=0) + weights[j]*levels[j]
    return y

