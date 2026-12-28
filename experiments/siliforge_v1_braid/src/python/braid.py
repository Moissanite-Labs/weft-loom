"""Paired CPU inference. All score comparisons after the two sensors are integers.

The recurrence lives on the grid with denominator 2**8. A two-visit phase
returns to the same forcing term. This permits a finite tail certificate.
"""
from dataclasses import dataclass
from fractions import Fraction as F
from functools import lru_cache
from pathlib import Path
import struct
import zlib
import numpy as np

import codec
from runtime import CartridgeBank, HKV

A, B, C, D = 1, 2, 4, 8
DEPTH, GRID, BATCH, HOT, RANK = 8, 256, 32, 8, 8
LENGTHS = (64, 128, 256, 512, 1024, 2048)
NAMES = ("prediction", "destination", "owner", "visits", "retry",
         "observed", "gap", "tail", "bound", "eps_q", "eps_kv", "bad_edges")


def error_bound(depth, rho, eps_q, eps_kv, lq=1, lkv=2):
    """Per-coordinate bound in sensor units. Tolerances include rounding."""
    rho = F(rho)
    if type(depth) is not int or not 0 <= rho < 1 or min(depth, eps_q, eps_kv, lq, lkv) < 0:
        raise ValueError("bad error contract")
    return (1-rho**depth)/(1-rho) * (lq*F(eps_q) + lkv*F(eps_kv))


def require_margin(delta, tail, error, gamma, router_error):
    if min(delta, tail, error, gamma, router_error) < 0:
        raise ValueError("negative certificate")
    if delta <= 2*(tail+error) or gamma <= 2*router_error:
        raise ValueError("uncertified winner or edge")


@dataclass(frozen=True)
class Case:
    x: np.ndarray               # n by 64, one frozen sequence
    edges: np.ndarray           # two candidate destinations per node
    starts: np.ndarray
    truth: np.ndarray           # independent destinations from cycle coordinates
    router: np.ndarray          # exact and packed router (one scalar per edge pair)
    up: np.ndarray
    down: np.ndarray
    bank: np.ndarray            # core followed by four domain readouts
    sizes: tuple
    codecs: tuple
    panels: tuple

    def save(self, path):
        payload = b"".join(np.ascontiguousarray(a, dtype="<f8").tobytes() for a in
                           (self.x, self.edges, self.starts, self.router[0],
                            self.up[0], self.down[0], self.bank))
        payload += b"".join(self.panels)
        Path(path).write_bytes(struct.pack("<4sII", b"SFB1", len(self.x),
                                           zlib.crc32(payload)) + payload)


@lru_cache(maxsize=1)
def weights(seed):
    g = np.random.default_rng(71200 + seed)
    calibration = g.normal(size=(32, 64))
    router = g.normal(size=(1, 64))/8
    up = g.normal(size=(128, 64))/8
    down = g.normal(size=(64, 128))/128**.5
    # A sparse impulse puts the empirical fourth moment in the LUT band.
    down[0, 7] = 26/128**.5
    bank = g.normal(size=(5, 4, 64))/8
    samples = (calibration, calibration, np.tanh(calibration @ up.T))
    views, sizes, codecs, panels = [], [], [], []
    for w, bits, s in zip((router, up, down), (3, 4, 3+seed%2), samples, strict=True):
        raw = codec.encode(w, bits, samples=s)
        views.append(np.stack([w, codec.decode(raw)]))
        sizes.append(len(raw))
        panels.append(raw)
        codecs.append((codec.inspect_blob(raw)["route"], bits))
    if codecs[1:] != [("W80", 4), ("LUT", 3+seed%2)]:
        raise ArithmeticError("unexpected calibration regime")
    return (*views, bank, tuple(sizes), tuple(codecs), tuple(panels))


def generate(seed, length):
    if length not in LENGTHS:
        raise ValueError("length outside audit")
    g = np.random.default_rng([2222, seed, length])
    x = g.normal(size=(length, 64))
    x[:, 8:16] *= .3
    x[:, 24:32] *= .3
    w = weights(seed)
    # Every reference graph is a random cycle. Distractors lead elsewhere.
    order = g.permutation(length)
    successor = np.empty_like(order)
    successor[order] = np.roll(order, -1)
    decoy = (successor + g.integers(1, length, size=length)) % length
    side = (x @ w[0][0, 0]) > 0
    edges = np.column_stack([np.where(side, decoy, successor),
                             np.where(side, successor, decoy)])
    starts = g.choice(length, BATCH, replace=False)
    truth = order[(np.argsort(order)[starts]+length//2+3) % length]
    return Case(x, edges, starts, truth, *w)


def walk(successor, hops, accelerate):
    successor = np.asarray(successor)
    if (type(hops) is not int or not 0 <= hops < 2**64 or successor.ndim != 1
            or not successor.size or successor.dtype.kind not in "iu"
            or np.any(successor < 0) or np.any(successor >= len(successor))):
        raise ValueError("invalid pointer program")
    p = np.arange(len(successor))
    if not accelerate:
        for _ in range(hops):
            p = successor[p]
        return p
    while hops:
        if hops & 1:
            p = successor[p]
        hops >>= 1
        if hops:
            successor = successor[successor]
    return p


def graph(c, fast, corrupt):
    n = len(c.x)
    scores = c.x @ c.router[int(corrupt), 0]
    if not np.isfinite(scores).all() or np.any(scores == 0):
        raise ValueError("ambiguous edge")
    side = scores > 0
    bad = int(np.count_nonzero(side != (c.x @ c.router[0, 0] > 0)))
    nxt = c.edges[np.arange(n), side.astype(int)]
    dest = walk(nxt, n//2+3, fast)[c.starts]
    # Bounded two-way Loxo-Rel transport from the selected source.
    lag = (c.starts-dest)[:, None]/64
    freq = np.arange(1, 33)/32
    rot = np.exp(-abs(lag)*(freq/4)**2 + 1j*lag*freq)
    pair = c.x[dest].reshape(BATCH, 32, 2)
    z = (pair[:, :, 0]+1j*pair[:, :, 1])*rot
    transported = np.stack([z.real, z.imag], -1).reshape(BATCH, 64)
    graph_view = (dest[:, None] % 5 == np.arange(64) % 5)
    h = c.x[c.starts] + transported + .5*graph_view
    return dest, h, bad


def dense(c, h, owner, quant, resident, *, order=(0, 1, 2, 3)):
    j = int(quant)
    u = np.tanh(h @ c.up[j].T)
    y = np.tanh(u @ c.down[j].T)
    if resident:
        # Only the registered domain and the common unit are needed per row.
        logits = CartridgeBank.mount(c.bank, order).read(y, owner)
    else:
        complete = y @ c.bank[1:].reshape(16, 64).T
        specialist = complete.reshape(BATCH, 4, 4)[np.arange(BATCH), owner]
        logits = y @ c.bank[0].T + specialist
    return np.rint(1024*(logits + 1.7*h[:, :4])).astype(np.int64)


def cache(c, packed):
    """Two query phases read one tied KV head. Coordinate frame, no pruning."""
    x, n = c.x, len(c.x)
    k, v = x[:, :16], x[:, 16:32]
    if packed:
        # One tied anchor for all visits. Each suffix remains full precision.
        tied = lambda a: np.broadcast_to(a, (DEPTH, *a.shape))
        archive = HKV(tied(k), tied(v), hot=HOT, span=DEPTH, rank=RANK)
    rows = x[c.starts]
    phases = []
    for phase in (-1, 1):
        q = rows[:, 32:48] + phase*.3*rows[:, 48:]
        if packed:
            out = archive.read(0 if phase < 0 else 1, q)
        else:
            s = q @ k.T
            p = np.exp((s-s.max(axis=1, keepdims=True))/4)
            p /= p.sum(axis=1, keepdims=True)
            out = p @ v
        phases.append(np.rint(1024*np.sqrt(n)/6*(out[:, :4]+out[:, 8:12])))
    return np.asarray(phases, dtype=np.int64)


def settle(drive, adaptive, bound):
    """Return the provisional decision and certificate before any exact replay."""
    if drive.ndim != 3 or drive.shape[0] != 2 or drive.shape[2] < 2 or drive.dtype != np.int64:
        raise ValueError("expected two phases of signed integer logits")
    count = drive.shape[1]
    if (not count or bound.shape != (count,) or bound.dtype != np.int64
            or np.any(bound < 0) or np.any(bound > 2**55)
            or np.any(drive > 2**44) or np.any(drive < -(2**44))):
        raise ValueError("unsafe clock input")
    state = np.zeros(drive.shape[1:], dtype=np.int64)
    visits = np.full(count, DEPTH, dtype=int)
    running = np.ones(count, dtype=bool)
    tail = np.zeros(count, dtype=np.int64)
    for t in range(2, DEPTH+1, 2):
        old = state.copy()
        for phase in range(2):
            state[running] = state[running]//2 + GRID*drive[phase, running]
        # Remaining quotient visits are a geometric sum of differences.
        scale = 4**((DEPTH-t)//2)
        diff = np.max(abs(state-old), axis=1)
        tail[running] = (diff[running]*(scale-1))//(3*scale)
        ordered = np.sort(state, axis=1)
        gap = ordered[:, -1]-ordered[:, -2]
        if adaptive:
            accept = running & (gap > 2*(tail + bound))
            visits[accept] = t
            running[accept] = False
            if not running.any():
                break
    return state.argmax(axis=1), visits, gap, tail


def clock(drive, eps_q, eps_kv, *, adaptive, replay, guarded=True):
    """Commit only certified winners or full-depth exact replays.

    Inputs are integer phase scores [2,batch,classes] and certified upper
    bounds per query in MLP and cache units. The caller isolates the discrete
    router before forming these scores. replay(indices) returns exact drives.
    """
    if drive.ndim != 3:
        raise ValueError("bad phase count")
    for e in (eps_q, eps_kv):
        if (e.dtype != np.int64 or e.shape != (drive.shape[1],)
                or np.any(e < 0) or np.any(e > 2**43)):
            raise ValueError("sensor envelope")
    bound = int(GRID*error_bound(DEPTH, F(1, 2), 1, 0))*(eps_q+2*eps_kv)
    zero = np.zeros_like(bound)
    obs, visits, gap, tail = settle(drive, adaptive, bound if guarded else zero)
    # With no perturbation and all eight visits, the deterministic tie rule
    # already is the reference. A tie is never eligible for early stopping.
    retry = ((gap <= 2*(tail+bound)) & (bound != 0)) if guarded else zero.astype(bool)
    pred = obs.copy()
    if retry.any():
        ids = np.flatnonzero(retry)
        ref = replay(ids)
        if ref.shape != (2, len(ids), drive.shape[2]):
            raise ValueError("replay schema")
        pred[ids] = settle(ref, False, zero[ids])[0]
    return pred, visits, retry, obs, gap, tail, bound


def execute(c):
    """Run the full factorial trial, sharing immutable projections between arms."""
    exact_graph = graph(c, False, False)
    fast_graph = graph(c, True, False)
    broken_graph = graph(c, True, True)
    if not (np.array_equal(fast_graph[0], c.truth) and np.array_equal(exact_graph[0], c.truth)):
        raise ArithmeticError("walk mismatch")
    att = [cache(c, False), cache(c, True)]
    full = dense(c, exact_graph[1], exact_graph[0]%4, False, False)
    def exact_drive(ids):
        return full[None, ids, :]+2*att[0][:, ids]
    out = []
    for guarded in (False, True):
        for mask in range(16):
            a, b, fast, d = [bool(mask & flag) for flag in (A, B, C, D)]
            dest, h, bad = (broken_graph if a and fast and not guarded
                            else fast_graph if fast else exact_graph)
            owner = dest % 4
            if fast and d and not guarded:
                # Physical order after fusion. The missing inverse map is the fault.
                owner = np.array([1, 0, 2, 3])[owner]
            order = (1, 0, 2, 3) if fast else (0, 1, 2, 3)
            m = dense(c, h, owner, a, d, order=order)
            kv = att[int(d)]
            # Paired sensors. These bound the inputs of the integer recurrence,
            # not future prompts. The gate receives no reference class.
            eps_q = abs(m-full).max(axis=1)
            eps_k = abs(kv-att[0]).max(axis=(0, 2))
            pred, visits, retry, obs, gap, tail, bound = clock(
                m[None]+2*kv, eps_q, eps_k, adaptive=b, replay=exact_drive, guarded=guarded)
            out.append(np.column_stack((pred, dest, owner, visits, retry, obs,
                                        gap, tail, bound, eps_q, eps_k, np.full(BATCH, bad))))
    return np.array(out).reshape(2, 16, BATCH, len(NAMES))
