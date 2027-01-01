"""SiliForge fixed-rate weights. All integer moment sums use Python integers
or bounded limbs with proven capacity. Fitting uses binary64, except the
residual dictionaries (binary32). All on-disk numeric fields are little endian.
"""
from fractions import Fraction
from hashlib import sha256
import math
import struct
import numpy as np

import sphere as sm
from sphere import G, numeric, require

# Version, width, code family, flags, group size, rows, cols, payload, padding.
_PREFIX = struct.Struct('<4sBBBBIIQ8s')
_HEADER = _PREFIX.size + 32
_TABLE = 256
_ROUTES = ('W80', 'LUT', 'RVQ')
_GAUGE = 1
_TRANSITION = 2


def _moments32(a):
    """Sums of powers 1..4 in units of 2^-149. No floating reductions.

    A normal binary32 value has the form m*2^(exponent-1)*2^-149.
    Split m² into radix 2^24. Each bin sums at most 32768 signed terms
    below 2^48 in magnitude. Recombine limbs only after widening to int.
    """
    totals = [0]*4
    words = a.astype('<f4', copy=False).view('<u4')
    for start in range(0, words.size, 32768):
        u = words[start:start+32768]
        exp = ((u >> 23) & 255).astype(np.uint8)
        idx = np.argsort(exp, kind='stable')
        exp, u = exp[idx], u[idx]
        m = ((u & 0x7fffff) | ((exp != 0).astype(np.uint32) << 23)).astype(np.int64)
        m[u >> 31 != 0] *= -1
        s = m*m
        lo, hi = s & 0xffffff, s >> 24
        bins = np.r_[0, np.flatnonzero(exp[:-1] != exp[1:]) + 1]
        sums = (np.add.reduceat(x, bins).tolist() for x in
                (m, s, m*lo, m*hi, lo*lo, lo*hi, hi*hi))
        for e, p, q, r, t, v, w, z in zip(exp[bins].tolist(), *sums, strict=True):
            shift = max(0, e-1)
            totals[0] += p << shift
            totals[1] += q << (2*shift)
            totals[2] += (r+(t << 24)) << (3*shift)
            totals[3] += (v+(w << 25)+(z << 48)) << (4*shift)
    return totals


def _moments64(a):
    # Work in units of 2^-1074, shifting once per exponent after summing
    # narrow integer powers. This avoids a 4,000-bit product per sample.
    words = a.astype('<f8', copy=False).view('<u8')
    exp = ((words >> 52) & 2047).astype(np.int32)
    order = np.argsort(exp, kind='stable')
    exp, u = exp[order], words[order]
    mag = (u & ((1 << 52)-1)) | ((exp != 0).astype(np.uint64) << 52)
    m = mag.astype(np.int64)
    m[u >> 63 != 0] *= -1
    bins = np.r_[0, np.flatnonzero(exp[:-1] != exp[1:])+1, len(m)]
    a1 = a2 = a3 = a4 = 0
    for start, end in zip(bins[:-1], bins[1:], strict=True):
        shift = max(0, int(exp[start])-1)
        p = q = r = s = 0
        for x in m[start:end].tolist():
            xx = x*x
            p += x
            q += xx
            r += xx*x
            s += xx*xx
        a1 += p << shift
        a2 += q << (2*shift)
        a3 += r << (3*shift)
        a4 += s << (4*shift)
    return a1, a2, a3, a4


def kurtosis(w):
    """Exact centred Pearson fourth moment of finite integer or IEEE samples.

    For a constant matrix return 0 by convention (no outliers). Common
    factors in the raw moments cancel in the dimensionless ratio.
    """
    w = np.asarray(w)
    require(w.size and w.dtype.kind in 'iuf' and w.dtype.itemsize <= 8, 'weight dtype')
    n = int(w.size)
    a = b = c = d = 0
    # Buffered iteration also bounds copies for non-contiguous inputs.
    it = np.nditer(w, flags=['external_loop', 'buffered'], order='C', buffersize=65536)
    for block in it:
        require(np.isfinite(block).all(), 'non-finite moment')
        if w.dtype.kind == 'f':
            p, q, r, s = (_moments32 if w.itemsize <= 4 else _moments64)(block)
            a, b, c, d = a+p, b+q, c+r, d+s
        else:
            for x in block.tolist():
                xx = x*x
                a += x
                b += xx
                c += xx*x
                d += xx*xx
    v = n*b-a*a
    return Fraction(n**3*d-4*n*n*c*a+6*n*b*a*a-3*a**4, v*v) if v else Fraction(0)


def route(kappa):
    k = Fraction(kappa)
    require(k >= 0, 'negative kurtosis')
    return 'W80' if k <= 40 else 'RVQ' if k >= 80 else 'LUT'


def ssm_guard(transition):
    """Sufficient stability condition for a discrete transition: ||A||∞ < 1.

    A vector or single row denotes a diagonal. For a full matrix the
    absolute row sums give an upper bound on its spectral radius.
    """
    a = numeric(transition)
    require(a.ndim == 1 or (a.ndim == 2 and len(a) in (1, a.shape[1])),
            'expected a diagonal or square transition')
    if a.ndim == 1 or len(a) == 1:
        bound = Fraction(float(np.abs(a).max()))
    else:
        bound = max(sum(map(Fraction, np.abs(row).tolist())) for row in a)
    require(bound < 1, 'uncertified transition radius')
    return bound


# W80 directions are all nonzero ternary vectors divided by their lengths.
# For fixed support size k, align signs and take the k largest magnitudes.
# Maximising the four prefix sums divided by sqrt(k) is equivalent to
# exhaustive search over all 80 directions for the inner product objective.
_POWERS = 3**np.arange(4)
_TERNARY = np.delete(np.arange(81), 40)[:, None] // _POWERS % 3 - 1
W80 = _TERNARY/np.linalg.norm(_TERNARY, axis=1, keepdims=True)
W80.flags.writeable = False
_RADII = np.array([.83, 1.72, 2.68])
_RESIDUAL = (np.array([0.]), np.array([-.255, .255]),
             np.array([-.492, -.151, .151, .492]))


def w80_direction(v):
    """Return direction indices, favouring small supports and low coordinates."""
    v = numeric(v)
    require(v.shape[-1:] == (4,), 'expected four coordinates')
    order = np.argsort(-np.abs(v), axis=-1, kind='stable')
    mags = np.take_along_axis(np.abs(v), order, axis=-1)
    scores = np.cumsum(mags, axis=-1)/np.sqrt(np.arange(1, 5))
    cut = scores.argmax(axis=-1, keepdims=True)
    active = np.argsort(order, axis=-1) <= cut
    ternary = np.where(active, np.where(v < 0, -1, 1), 0)
    raw = np.sum((ternary+1)*_POWERS, axis=-1)
    return raw-(raw > 40)


def _w80_fit(groups, bits, signs):
    # Signed Walsh rotation spreads isolated spikes within each group.
    v = ((groups*signs) @ sm.H).reshape(-1, G//4, 4)
    direction = w80_direction(v)
    unit = W80[direction]
    projection = np.sum(v*unit, axis=-1)
    rms = np.sqrt(np.mean(groups*groups, axis=1))
    levels = _RESIDUAL[bits-2]
    meta = sm.gain_code(rms, 9)
    for step in range(3):
        scale = np.maximum(sm.gain(meta, 9), 1.e-30)[:, None]
        shell = np.searchsorted((_RADII[1:]+_RADII[:-1])*.5, projection/scale)
        c = unit*_RADII[shell, None]
        residual = v/scale[..., None]-c
        digits = np.searchsorted((levels[1:]+levels[:-1])*.5, residual)
        c += levels[digits]
        if step < 2:
            optimum = np.sum(v*c, axis=(1, 2))/np.sum(c*c, axis=(1, 2))
            meta = sm.gain_code(np.maximum(0, optimum), 9)
    # One byte codes 80 directions × 3 shells. Remaining bits are
    # low-first residual digits, one per coordinate.
    code = (direction+80*shell).astype('u1')
    if bits == 3:
        tail = np.packbits(digits.reshape(-1, G), axis=1, bitorder='little')
        code = np.column_stack((code, tail))
    elif bits == 4:
        code = np.column_stack((code, sm.pack(digits.reshape(-1, G), 2)))
    return meta, code


def _w80_read(code, bits):
    base, tail = code[:, :16], code[:, 16:]
    require(np.all(base < 240), 'reserved spherical direction')
    c = W80[base % 80]*_RADII[base // 80, None]
    c = c.reshape(-1, G)
    if bits == 3:
        c += _RESIDUAL[1][np.unpackbits(tail, axis=1, bitorder='little')]
    elif bits == 4:
        c += _RESIDUAL[2][sm.unpack(tail, 2)]
    return c


def _nearest(x, table):
    cost = ((x[:, 0, None]-table[:, 0])**2 + (x[:, 1, None]-table[:, 1])**2)
    return cost.argmin(axis=1)


def _dictionary(w, bits, d):
    """Deterministic residual K-means on evenly spaced complete groups."""
    n, k = w.shape
    groups = n*k//G
    idx = np.linspace(0, groups-1, min(512, groups), dtype=np.int64)
    r, col = divmod(idx, k//G)
    c = col[:, None]*G+np.arange(G)
    x = w[r[:, None], c]/d[c]
    scale = np.sqrt(np.mean(x*x, axis=1))
    x = (x/np.maximum(scale[:, None], 1.e-30)).reshape(-1, 2)
    table = np.zeros((2, 1 << bits, 2), dtype='<f4')
    for centers in table:
        # Fix code zero, so a residual stage can always abstain.
        error = np.sum(x*x, axis=1)
        for j in range(1, len(centers)):
            centers[j] = x[error.argmax()]
            error = np.minimum(error, np.sum((x-centers[j])**2, axis=1))
        for _ in range(6):
            labels = _nearest(x, centers)
            for j in range(1, len(centers)):
                subset = x[labels == j]
                if len(subset):
                    centers[j] = subset.mean(axis=0)
        x = x-centers[_nearest(x, centers)]
    return table


def _rvq_fit(groups, bits, table):
    scale = np.sqrt(np.mean(groups*groups, axis=1))
    meta = sm.gain_code(scale, 9)
    x = (groups/np.maximum(sm.gain(meta, 9)[:, None], 1.e-30)).reshape(-1, 2)
    ids = []
    for centers in table:
        i = _nearest(x, centers)
        ids.append(i)
        x -= centers[i]
    return meta, sm.pack(np.column_stack(ids).reshape(-1, G), bits)


def _fit(groups, route_id, bits, signs, table):
    if route_id == 'W80':
        return _w80_fit(groups, bits, signs)
    if route_id == 'RVQ':
        return _rvq_fit(groups, bits, table)
    _, meta, ids = sm.fit(groups, bits, signs, 9, range(4), None, (1.,))
    return meta, sm.pack(ids, bits)


def _read(meta, code, route_id, bits, signs, table):
    if route_id == 'LUT':
        return sm.decode(meta, code, bits, 9, signs)
    scales = sm.gain(meta, 9)
    if route_id == 'W80':
        c = (_w80_read(code, bits) @ sm.H)*signs
    else:
        digits = sm.unpack(code, bits).reshape(-1, 2)
        c = (table[0, digits[:, 0]].astype(float)+table[1, digits[:, 1]]).reshape(-1, G)
    return c*scales[:, None]


def equiquant(w, samples):
    """Choose a bounded dyadic input gauge from activation and column peaks."""
    scale = np.zeros(w.shape[1], dtype=float)
    for pos in range(0, len(w), 256):
        block = np.asarray(w[pos:pos+256], dtype=float)
        np.maximum(scale, np.max(np.abs(block), axis=0), out=scale)
    rms = np.ones_like(scale) if samples is None else np.sqrt(np.mean(samples**2, axis=0))
    # Normalise each side by its own peak before balancing their exponents.
    p = scale/max(1.e-30, float(scale.max()))
    q = rms/max(1.e-30, float(rms.max()))
    exponents = .5*np.log2(np.maximum(p, 1.e-30)/np.maximum(q, 1.e-30))
    valid = (scale > 0) & (rms > 0)
    return np.where(valid, np.clip(np.floor(exponents+.5), -6, 6), 0).astype('i1')


def schur_feedback(samples, d, ridge=1.e-4):
    """Diffusion maps B C^-1 from 128-column principal covariance blocks.

    In the transported coordinates minimise ||[e,f]||_H² over f.
    The minimiser is -e B C^-1. Add e B C^-1 to the second target.
    Keeping only disjoint neighbouring pairs bounds storage linearly.
    """
    x, d = numeric(samples), numeric(d)
    require(x.ndim == 2 and d.shape == (x.shape[1],) and np.all(d > 0)
            and np.isfinite(ridge) and ridge > 0, 'Schur parameters')
    transforms = []
    for start in range(0, len(d)-2*G+1, 2*G):
        sl = slice(start, start+2*G)
        z = x[:, sl]*d[sl]
        h = (z.T @ z)/len(x)+ridge*np.eye(2*G)
        transforms.append(np.linalg.solve(h[G:, G:], h[G:, :G]).T)
    return np.asarray(transforms).reshape(-1, G, G)


def anti_flip(base_loss, new_loss, reference, baseline, proposal):
    """Calibration guard. Require strict descent and no new wrong winners."""
    require(math.isfinite(base_loss) and math.isfinite(new_loss)
            and base_loss >= 0 and new_loss >= 0, 'invalid loss')
    ref, old, new = (np.asarray(x) for x in (reference, baseline, proposal))
    require(ref.shape == old.shape == new.shape, 'label shape')
    return new_loss < base_loss and bool(np.all((old != ref) | (new == ref)))


def _chunk_fit(target, route_id, bits, signs, table, transforms):
    n, k = target.shape
    # Flatten rows, with one metadata word and 8b bytes per group.
    shape = (n, k//G)
    groups = target.reshape(-1, G)
    frames = np.tile(signs, (n, 1))
    if transforms is None or not len(transforms):
        m, c = _fit(groups, route_id, bits, frames, table)
    else:
        m = np.empty(len(groups), dtype='<u2')
        c = np.empty((len(groups), 8*bits), dtype='u1')
        ids = np.arange(len(groups)).reshape(shape)
        first, second = ids[:, ::2].ravel(), ids[:, 1::2].ravel()
        m[first], c[first] = _fit(groups[first], route_id, bits, frames[first], table)
        u = _read(m[first], c[first], route_id, bits, frames[first], table)
        residual = (groups[first]-u).reshape(n, -1, G)[:, :len(transforms)]
        delta = np.einsum('npi,pij->npj', residual, transforms)
        corrected = groups[second]+delta.reshape(-1, G)
        m[second], c[second] = _fit(corrected, route_id, bits, frames[second], table)
    reconstructed = _read(m, c, route_id, bits, frames, table).reshape(n, k)
    return m.reshape(shape), c.reshape(*shape, -1), reconstructed


def _winners(x, w, start, best, winners):
    scores = x @ w.T
    idx = scores.argmax(axis=1)
    value = scores[np.arange(len(x)), idx]
    retain = value > best
    best[retain] = value[retain]
    winners[retain] = start+idx[retain]


def _window(k, chunk_rows):
    if chunk_rows is None:
        return max(1, 65536//k)
    require(type(chunk_rows) is int and chunk_rows > 0, 'chunk rows')
    return chunk_rows


def encode(w, bits=4, *, samples=None, guarded=True, kappa=None, ssm=False,
           chunk_rows=None):
    """Pack a floating matrix. A supplied kappa is a calibration override.

    Each complete candidate is scored in the original coordinates.
    Without samples compare Frobenius errors under identity covariance.
    With samples compare projection errors and preserve calibration winners
    already correct under the ungauged code. This local check cannot
    certify unseen examples. Use the inference margin guard independently.
    """
    w = np.asarray(w)
    require(w.ndim == 2 and w.dtype.kind == 'f' and w.itemsize <= 8 and w.size
            and max(w.shape) < 2**32 and w.shape[1] % G == 0, 'matrix shape or dtype')
    require(type(bits) is int and bits in (2, 3, 4) and type(guarded) is bool
            and type(ssm) is bool, 'codec parameters')
    n, k = w.shape
    chunk = _window(k, chunk_rows)
    for start in range(0, n, chunk):
        require(np.max(np.abs(w[start:start+chunk])) <= 65504, 'weight range')
    if ssm:
        ssm_guard(w)
    family = route(kurtosis(w) if kappa is None else kappa)
    x = None if samples is None else numeric(samples)
    require(x is None or (x.ndim == 2 and x.shape[1] == k), 'calibration shape')
    scales = [np.zeros(k, dtype='i1')]
    if guarded:
        exps = equiquant(w, x)
        if np.any(exps) or (x is not None and k >= 2*G):
            scales.append(exps)
    signs = sm.signs(k)
    points = 0 if x is None else len(x)
    reference = np.zeros(points, dtype=np.int64)
    ref_scores = np.full(points, -np.inf)
    selected = None
    for candidate, exponents in enumerate(scales):
        d = np.exp2(exponents.astype(float))
        table = _dictionary(w, bits, d) if family == 'RVQ' else None
        transforms = schur_feedback(x, d) if x is not None and candidate else None
        meta = np.empty((n, k//G), dtype='<u2')
        code = np.empty((n, k//G, 8*bits), dtype='u1')
        winners = np.zeros(points, dtype=np.int64)
        scores = np.full(points, -np.inf)
        losses = []
        stable = True
        for start in range(0, n, chunk):
            sl = slice(start, start+chunk)
            weight = np.asarray(w[sl], dtype=float)
            meta[sl], code[sl], restored = _chunk_fit(weight/d, family, bits, signs,
                                                       table, transforms)
            restored *= d
            if ssm:
                if n == 1:
                    stable = bool(np.max(np.abs(restored)) < 1)
                else:
                    stable = stable and all(sum(map(Fraction, np.abs(row).tolist())) < 1
                                             for row in restored)
            error = weight-restored
            if x is not None:
                error = x @ error.T
                if not candidate:
                    _winners(x, weight, start, ref_scores, reference)
                _winners(x, restored, start, scores, winners)
            losses.append(float(np.sum(error*error)))
        loss = math.fsum(losses)
        require(math.isfinite(loss), 'non-finite loss')
        if candidate == 0:
            baseline_loss, baseline_winners = loss, winners
        if stable and (not candidate or
                       anti_flip(baseline_loss, loss, reference, baseline_winners, winners)):
            selected = (candidate, exponents, table, meta, code)
    require(selected is not None, 'no stable quantized transition')
    candidate, exponents, table, meta, code = selected
    flags = candidate*_GAUGE + int(ssm)*_TRANSITION
    size = _TABLE+k+meta.nbytes+code.nbytes
    header = _PREFIX.pack(b'SFG1', bits, _ROUTES.index(family), flags, G, n, k, size, b'')
    tables = (b'' if table is None else table.tobytes()).ljust(_TABLE, b'\0')
    parts = (tables, exponents.tobytes(), memoryview(meta), memoryview(code))
    digest = sha256(header)
    for part in parts:
        digest.update(part)
    return b''.join((header, digest.digest(), *parts))


def _parse(blob):
    require(isinstance(blob, bytes) and len(blob) >= _HEADER, 'short or mutable blob')
    magic, b, fam, flags, g, n, k, size, pad = _PREFIX.unpack_from(blob)
    require(magic == b'SFG1' and b in (2, 3, 4) and fam < len(_ROUTES) and flags < 4
            and g == G and n and k and k % G == 0 and not any(pad), 'bad header')
    groups = n*k//G
    require(len(blob)-_HEADER == size == _TABLE+k+(2+8*b)*groups, 'bad byte count')
    digest = sha256(blob[:_PREFIX.size])
    body = memoryview(blob)[_HEADER:]
    digest.update(body)
    require(digest.digest() == blob[_PREFIX.size:_HEADER], 'digest mismatch')
    family = _ROUTES[fam]
    table = None
    if family == 'RVQ':
        table = np.frombuffer(body, '<f4', count=4 << b).reshape(2, 1 << b, 2)
        require(np.isfinite(table).all() and np.all(table[:, 0] == 0), 'bad VQ table')
    used = table.nbytes if table is not None else 0
    require(not any(body[used:_TABLE]), 'nonzero padding')
    exponents = np.frombuffer(body, 'i1', count=k, offset=_TABLE)
    require(np.all((exponents >= -6) & (exponents <= 6))
            and (flags & _GAUGE or not exponents.any()), 'bad exponents')
    meta = np.frombuffer(body, '<u2', count=groups, offset=_TABLE+k).reshape(n, -1)
    code = np.frombuffer(body, 'u1', offset=_TABLE+k+2*groups).reshape(n, k//G, 8*b)
    info = dict(shape=(n, k), bits=b, route=family, smoothed=bool(flags & _GAUGE),
                ssm=bool(flags & _TRANSITION))
    require(not info['ssm'] or n in (1, k), 'transition shape')
    return info, exponents, table, meta, code


def inspect_blob(blob):
    """Check header, length, metadata and integrity. Decode validates codes."""
    return _parse(blob)[0]


def iter_decode(blob, chunk_rows=None):
    info, exponents, table, meta, code = _parse(blob)
    n, k = info['shape']
    chunk = _window(k, chunk_rows)
    d = np.exp2(exponents.astype(float))
    signs = sm.signs(k)
    for start in range(0, n, chunk):
        sl = slice(start, start+chunk)
        frames = np.tile(signs, (len(meta[sl]), 1))
        data = code[sl].reshape(-1, 8*info['bits'])
        out = _read(meta[sl].ravel(), data, info['route'], info['bits'], frames, table)
        out = out.reshape(-1, k)*d
        if info['ssm']:
            if n == 1:
                ssm_guard(out)
            else:
                require(all(sum(map(Fraction, np.abs(row).tolist())) < 1 for row in out),
                        'unstable decoded transition')
        yield out


def decode(blob):
    return np.concatenate(list(iter_decode(blob)), axis=0)
