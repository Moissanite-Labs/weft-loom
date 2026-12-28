"""Independent packet decoder, score computation and state transitions."""
import itertools
import math
import struct
from fractions import Fraction

import numpy as np

TASKS = ('pointer', 's5', 'boundary', 'addition')
SHAPES = ((20, 13, 72), (18, 12, 72), (12, 7, 72), (112, 20, 36))
GRID = 1 << 20
DEN = GRID ** 2


def verify(condition, message):
    if not condition:
        raise ValueError(message)


def checked(data):
    verify(len(data) >= 4, 'truncated')
    h = 2166136261
    for b in data[:-4]:
        h = ((h ^ b) * 16777619) & 0xffffffff
    verify(h == int.from_bytes(data[-4:], 'little'), 'checksum')
    return data[:-4]


def unpack(packet, rate, count):
    data = checked(packet)
    tag, b, vq, n, scale = struct.unpack_from('<2sBBId', data)
    verify(tag == b'M1' and b == rate and n == count and vq in (0, 1), 'layout')
    verify(math.isfinite(scale) and scale > 0, 'bad scale')
    width = 2*b - 1 - (n < 10000) if vq else 7
    size = 2**width if vq else 80
    pairs = 1 if vq else ((6 if b == 3 else 3) if n < 10000 else 6-b)
    cells = np.frombuffer(data, '<u2', 2*size, 16).astype(float).reshape(-1, 2)
    if vq:
        verify(cells.max() < 65535, 'reserved component')
        cells = (cells-32767)/32767
    else:
        verify(np.all(cells[:, 0] >= cells[:, 1]), 'sector')
        cells /= 65535
    bits = np.unpackbits(np.frombuffer(data[16+4*size:], 'u1'), bitorder='little')
    stride = width if vq else width+3*pairs
    used = (n//(2*pairs))*stride
    verify(0 <= bits.size-used < 8 and not bits[used:].any(), 'length or padding')
    bits = bits[:used].reshape(-1, stride).astype(np.int64)
    ids = bits[:, :width] @ (1 << np.arange(width))
    verify(ids.max() < size, 'prototype')
    values = cells[ids]*scale
    if not vq:
        swap, s0, s1 = bits[:, width:].reshape(-1, 3).T
        flat = np.repeat(values, pairs, axis=0)
        values = np.where(swap[:, None], flat[:, ::-1], flat)
        values *= 1-2*np.stack((s0, s1), axis=1)
    scaled = values.ravel()*GRID
    return np.copysign(np.floor(np.abs(scaled)+.5), scaled).astype(np.int64), bool(vq)


def read_model(blob, task, rate):
    data = checked(blob)
    verify(data[:4] == b'MR\x01'+bytes([task]), 'model id')
    v, k, d = SHAPES[task]
    head = np.frombuffer(data, '<i4', d, 4).astype(np.int64)
    verify(np.abs(head).sum() < GRID*4096, 'accumulator range')
    rest = data[4+4*d:]
    if rate:
        features, vq = unpack(rest, rate, v*k*d)
    else:
        features = np.frombuffer(rest, '<i4').astype(np.int64)
        vq = None
    features = features.reshape(v, k, d)
    clipped = np.clip(features, -GRID, GRID)
    exact = clipped @ head
    floating = (clipped / GRID) @ (head / GRID)
    verify(np.array_equal(floating, exact / DEN), 'dot product')
    return exact, features, vq


def margin(scores, targets):
    gap = min(int(row[t]) - max(int(x) for j, x in enumerate(row) if j != t)
              for row, t in zip(scores, targets, strict=True))
    return Fraction(gap, DEN)


def reference_action(t, s):
    if t == 3:
        return 1+s//10+s%10 if s < 100 else 0
    return s+1 if s < SHAPES[t][1]-1 else 0


def predict(task, actions, tokens):
    if task == 3:
        out, carry = [], 0
        for i in tokens:
            a = int(actions[i])
            if a:
                carry, digit = divmod(a-1+carry, 10)
                out.append(digit)
        return out+[carry]
    if task == 2:
        out = [0]*4
        edges = list(itertools.combinations(range(4), 2))
        for i in tokens:
            op = actions[i]
            if op:
                for u in edges[op-1]:
                    out[u] ^= 1
        return out
    n = 4 if task == 0 else 5
    pairs = list((itertools.permutations if task == 0 else itertools.combinations)(range(n), 2))
    out = list(range(n))
    for i in tokens:
        op = actions[i]
        if not op:
            continue
        if task == 1 and op == 11:
            out = [(j+1) % n for j in out]
        else:
            a, b = pairs[op-1]
            out = [b if j == a else a if task == 1 and j == b else j for j in out]
    return out
