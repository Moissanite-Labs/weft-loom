"""Single-spacing-boundary classification on a declared integer lattice."""

import hashlib
import json
import math
import struct
from itertools import combinations, product


def patterns(letters):
    pos = {v for v in letters if v > 0}
    neg = {-v for v in letters if v < 0}

    def classes(values):
        return [sorted(v for v in values if v % 4 == i) for i in range(4)]

    z, u, e, d = classes(pos)
    odd, rest = u + d, u + d + e
    up = [
        len(z) >= 2,
        any((a - b) % m == 0 for m in z for a, b in combinations(rest, 2)),
        bool(z and odd and len({x % 4 for x in rest}) > 1),
        bool((len(u) > 1 and (d or e)) or (len(d) > 1 and (u or e))),
        any(2 * a in pos for a in odd),
        any(
            (c - 2 * a) % (a + b) == 0 or (c - 2 * b) % (a + b) == 0
            for a, b, c in product(u, d, e)
        ),
        any(
            (c - f) % (a + b) == 0
            for a, b in product(u, d)
            for c, f in combinations(e, 2)
        ),
        bool(d and pos.intersection({1, 2})),
        1 in pos and len(e) > 1,
        2 in pos and bool(u) and len(e) > 1,
    ]
    z, u, e, d = classes(neg)
    down = [
        len(z + e) > 1,
        any((a - b) % m == 0 for m in z + e for a, b in combinations(u + d, 2)),
        3 in neg and bool(z and u),
        3 in neg and bool(e),
        {1, 2} <= neg,
        3 in neg and len(u) > 1,
        3 in neg
        and any((a - b) % (m + 3) == 0 for m in u for a, b in combinations(d, 2)),
    ]
    return {
        f"{prefix}{i}": hit
        for prefix, values in [("F", up), ("N", down)]
        for i, hit in enumerate(values, 1)
    }


def lattice(book):
    levels = struct.unpack("<16e", struct.pack("<16e", *book))
    if not all(map(math.isfinite, levels)) or sorted(set(levels)) != list(levels):
        raise ValueError("invalid half table")
    scale = max(x.as_integer_ratio()[1] for x in levels)
    return scale, [int(x * scale) for x in levels]


def audit(root):
    raw = (root / "config.json").read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    if digest != "90c3845241ff3cbeeee0888bded6aae735b53e53e3814bae9eed420a1f3d5345":
        raise ValueError("wrong release")
    books = json.loads(raw)["lut4_config"]["books"]
    with (root / "model.safetensors").open("rb") as f:
        header = json.loads(f.read(int.from_bytes(f.read(8), "little")))
        start, end = header["lut4.digest"]["data_offsets"]
        f.seek(start, 1)
        if (
            f.read(end - start)
            != hashlib.sha256(
                json.dumps(books, sort_keys=True, separators=(",", ":")).encode()
            ).digest()
        ):
            raise ValueError("table digest mismatch")
    if set(books) != {
        k.removesuffix(".qindices_u4") for k in header if k.endswith(".qindices_u4")
    }:
        raise ValueError("unmatched projections")
    rows = {}
    for name, book in sorted(books.items()):
        scale, values = lattice(book)
        rows[name] = {
            "scale": scale,
            "mixed": min(values) < 0 < max(values),
            "zero": 0 in values,
            "patterns": patterns(values),
        }
    counts = {k: sum(r["patterns"][k] for r in rows.values()) for k in patterns([])}
    failed = sum(any(r["patterns"].values()) for r in rows.values())
    return {
        "config_sha256": digest,
        "total": len(rows),
        "patterns": counts,
        "failed": failed,
        "passed": len(rows) - failed,
        "mixed": sum(r["mixed"] for r in rows.values()),
        "free": sum(
            not (r["mixed"] or r["zero"] or any(r["patterns"].values()))
            for r in rows.values()
        ),
        "tables": rows,
    }
