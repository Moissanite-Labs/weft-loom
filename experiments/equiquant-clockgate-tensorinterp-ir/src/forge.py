"""Scalar group-64 interchange and exact score guards for row-major layers."""
import struct
import zlib
from fractions import Fraction as F

from tensor_ir import rational, require, lut_params

# Dyadic values of the scalar reference tables, before multiplying by gain.
_POS = {
    3: ("4415224230874709/18014398509481984", "6809490194596255/9007199254740992",
        "756553666578469/562949953421312", "4845750926320771/2251799813685248"),
    4: ("263/2048", "1589/4096", "1345/2048", "965/1024",
        "643/512", "1657/1024", "1059/512", "1399/512"),
}
HEADER = struct.Struct("<4sBBHIIII")


def levels(bits):
    require(type(bits) is int and bits in _POS, "expected scalar LUT3 or LUT4")
    positive = tuple(map(F, _POS[bits]))
    return tuple(-v for v in reversed(positive)) + positive


def gain(u):
    require(type(u) is int and 0 <= u < 31*512, "unsupported mode or gain")
    exponent, low = divmod(u, 512)
    return (low + (512 if exponent else 0)) * F(2)**(max(1, exponent) - 24)


def gain_code(value):
    """Nearest nonnegative finite E5M9, ties upwards, saturating at both ends."""
    value = rational(value)
    left, right = 0, 31*512 - 1
    while left < right:
        mid = (left + right) // 2
        if 2*value < gain(mid) + gain(mid+1):
            right = mid
        else:
            left = mid+1
    return left


def pack(ids, bits):
    require(type(bits) is int and 2 <= bits <= 5 and len(ids) == 64 and
            all(type(c) is int and 0 <= c < (1 << bits) for c in ids), "invalid group")
    return sum(c << (i*bits) for i, c in enumerate(ids)).to_bytes(8*bits, "little")


def unpack(raw, bits):
    require(type(bits) is int and 2 <= bits <= 5 and len(raw) == 8*bits, "invalid byte span")
    u = int.from_bytes(raw, "little")
    return [(u >> (i*bits)) & ((1 << bits)-1) for i in range(64)]


def sm4_decode(blob, key="packed", src="x", relative_error=0):
    """Read the fixed-rate scalar subset. Return an IR instruction."""
    require(len(blob) >= HEADER.size, "short header")
    magic, bits, mixed, size, rows, cols, _, crc = HEADER.unpack_from(blob)
    table = levels(bits)
    require(magic == b"SM4A" and not mixed and size == 64 and rows and cols
            and cols % 64 == 0, "unsupported header")
    body, groups = blob[HEADER.size:], rows*cols//64
    require(len(body) == (2 + 8*bits)*groups and
            zlib.crc32(body, zlib.crc32(blob[:20])) == crc, "length or checksum")
    tol = rational(relative_error)
    require(0 <= tol <= 1, "invalid relative error")
    codes, scales, errors = [], [], []
    for i in range(rows):
        row, s, e = [], [], []
        for j in range(cols//64):
            block = i*(cols//64)+j
            g = gain(struct.unpack_from("<H", body, block*2)[0])
            start = 2*groups + 8*bits*block
            row.extend(unpack(body[start:start+8*bits], bits))
            s.append(str(g))
            e.append(str(tol*g))
        codes.append(row)
        scales.append(s)
        errors.append(e)
    return dict(op="lut", id=key, src=src, bits=bits, group=64, lut=list(map(str, table)),
                codes=codes, scales=scales, tolerance=errors, bias=[0]*rows)


def sm4_encode(op, seed=20261227):
    """Serialise the nominal matrix. Bias and uncertainty are separate IR fields."""
    cols = len(op["codes"][0])
    size, table, bias, codes, gains, _ = lut_params(op, cols)
    bits = op["bits"]
    require(size == 64 and cols and table == levels(bits) and not any(bias),
            "expected unbiased scalar group-64 projection")
    header = HEADER.pack(b"SM4A", bits, 0, size, len(codes), cols, seed, 0)[:20]
    meta, data = bytearray(), bytearray()
    for row, scales in zip(codes, gains):
        for j, value in enumerate(scales):
            u = gain_code(value)
            require(gain(u) == value, "inexact gain")
            meta.extend(struct.pack("<H", u))
            data.extend(pack(row[j*64:(j+1)*64], bits))
    body = meta+data
    return header + struct.pack("<I", zlib.crc32(body, zlib.crc32(header))) + body


def project(weights, bits, seed=20261227):
    """Refit a dense matrix to the fixed table. Recheck the decoded payload."""
    table = levels(bits)
    codes, scales = [], []
    for row in weights:
        require(len(row) and len(row) % 64 == 0, "expected full groups")
        ids, gains = [], []
        for start in range(0, len(row), 64):
            block = tuple(map(rational, row[start:start+64]))
            s = gain(gain_code(max(map(abs, block))/table[-1]))
            for step in range(4):
                levels_at_scale = tuple(a*s for a in table)
                indices = [min(range(1 << bits), key=lambda i: abs(levels_at_scale[i]-v))
                           for v in block]
                if step < 3:
                    values = [table[i] for i in indices]
                    s = gain(gain_code(sum(x*y for x, y in zip(block, values)) /
                                       sum(y*y for y in values)))
            ids.extend(indices)
            gains.append(str(s))
        codes.append(ids)
        scales.append(gains)
    require(codes, "no rows")
    return sm4_encode(dict(group=64, bits=bits, codes=codes, scales=scales,
                           tolerance=[[0]*len(s) for s in scales], lut=list(table),
                           bias=[0]*len(codes)), seed)


def to_ir(candidate, key="fitted", src="x"):
    """Lossless general LUT interchange for an EquiQuant payload."""
    candidate.decode()
    require(candidate.bits <= 5, "IR supports widths 2 to 5")
    rows = len(candidate.codes)
    return dict(op="lut", id=key, src=src, bits=candidate.bits, group=len(candidate.codes[0]),
                lut=list(map(str, candidate.levels)), codes=list(map(list, candidate.codes)),
                scales=[[str(candidate.scale)] for _ in range(rows)],
                tolerance=[[0] for _ in range(rows)], bias=[0]*rows)


def weights(op):
    size, table, _, codes, gains, _ = lut_params(op, len(op["codes"][0]))
    return tuple(tuple(s[i//size]*table[c] for i, c in enumerate(row))
                 for row, s in zip(codes, gains))


def logit_margin_uncertainty_box(x, delta_i, delta_j):
    """SiliQuant exact guard signature, with independent row error budgets."""
    require(len(x) and len(x) == len(delta_i) == len(delta_j), "dimension")
    total = F(0)
    for u, i, j in zip(x, delta_i, delta_j):
        a, b = rational(i), rational(j)
        require(min(a, b) >= 0, "negative radius")
        total += abs(rational(u))*(a+b)
    return total


def margin_sign_safe(margin, x, delta_i, delta_j):
    return rational(margin) > logit_margin_uncertainty_box(x, delta_i, delta_j)
