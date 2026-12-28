"""SM 86 integer cross-checks and numerical SU(3) first-order gate replay."""

import ctypes as ct
import json
import math
from itertools import product

import torch

from .algebra import cliff, minors, mul, rne
from .alphabet import lattice
from .benchmark import ROOT, save
from .memory import WALSH, Memory
from .telemetry import require
from .workload import cases


def refresh():
    # Numerical centres from the higher-rank Barrington study, section 4.
    def mat(v):
        return torch.tensor(v, device="cuda", dtype=torch.complex128)

    identity = torch.eye(3, device="cuda", dtype=torch.complex128)

    def turn(v):
        return 2 * torch.outer(v, v) - identity

    def powers(a, b, p, q):
        def adj(m):
            return torch.kron(m.contiguous(), m.conj().resolve_conj().contiguous())

        s = adj(b @ a @ b.mH @ p) + adj(b @ a @ q) - adj(b @ a @ p) - adj(b @ q)
        g = a @ b @ a.mH @ b.mH
        residual = max(
            (p @ g @ p.mH - a).abs().max().item(), (q @ g @ q.mH - b).abs().max().item()
        )
        return {
            "closure_error": residual,
            "max_abs": [
                torch.linalg.matrix_power(s, i).abs().max().item() for i in range(1, 6)
            ],
        }

    co, si = math.cos(math.pi / 8), math.sin(math.pi / 8)
    r = mat([[si, -co, 0], [co, si, 0], [0, 0, 1]])
    axis = mat([0, 0, 1])

    def gauge(v):
        return torch.stack([axis, torch.linalg.cross(v, axis), v], dim=1) @ r

    u, v = mat([1, 0, 0]), mat([2**-0.5, 2**-0.5, 0])
    half = powers(turn(u), turn(v), gauge(u), gauge(v))
    theta, x, y, p, q = (
        1.6781655011384518,
        0.518945660583179,
        0.35039070979708354,
        -2.7513609798745304,
        -1.8380721387438915,
    )
    w = turn(mat([math.sqrt(z) for z in [x, y, 1 - x - y]]))
    lam = mat([theta, -theta, 0]).mul(1j).exp()
    a = torch.diag(lam)
    b = w @ a @ w
    g = a @ b @ a.mH @ b.mH
    frame = []
    for i in range(3):
        left, right = [g - identity * lam[j] for j in range(3) if i != j]
        col = (left @ right)[:, i]
        frame.append(col.conj() / torch.linalg.vector_norm(col))
    basis = torch.diag(mat([p, q, -p - q]).mul(1j).exp()) @ torch.stack(frame)
    swap = powers(a, b, basis, w @ basis)
    return {"half_turn": half, "swap": swap}


def replay(path):
    lib = ct.CDLL(path)
    ptr = ct.c_void_p
    stream = torch.cuda.current_stream().cuda_stream
    lib.serial.argtypes = [ptr, ptr, ct.c_int, ptr]
    lib.exact.argtypes = [ptr, ptr, ptr, ct.c_int, ct.c_int, ct.c_int, ptr]

    def tensor(values):
        return torch.tensor(values, device="cuda", dtype=torch.int32)

    def multiply(a, b):
        m, k, n = len(a), len(b), len(b[0])
        require(
            k == len(a[0])
            and k
            * max(abs(x) for r in a for x in r)
            * max(abs(x) for r in b for x in r)
            < 2**31,
            "integer bound",
        )
        x, y = tensor(a), tensor(b)
        out = x.new_empty((m, n))
        require(
            lib.exact(x.data_ptr(), y.data_ptr(), out.data_ptr(), m, k, n, stream) == 0,
            "integer CUDA",
        )
        actual = out.tolist()
        require(actual == mul(a, b), "integer mismatch")
        return actual

    books = json.loads((ROOT / "config.json").read_text())["lut4_config"]["books"]
    rows, expected = [], []
    base = 1 << 24
    for book in books.values():
        _, values = lattice(book)
        require(2 * max(map(abs, values)) + 16 < base // 2, "single boundary")
        for offset, a, b in product((-6, -1, 0, 2, 6), values, values):
            rows.append([base + offset, a, b])
            expected.append(base + rne(rne(offset + a) + b))
    inputs = tensor(rows)
    out = inputs.new_empty(len(rows))
    require(
        lib.serial(inputs.data_ptr(), out.data_ptr(), len(rows), stream) == 0,
        "serial CUDA",
    )
    mismatch = (out != tensor(expected)).sum().item()
    save(
        "serial",
        {
            "books": len(books),
            "pairs": len(rows),
            "mismatches": mismatch,
            "offsets": [-6, -1, 0, 2, 6],
        },
    )
    save("rank", [row for d in (3, 4, 8, 12, 16) for row in cliff(d, multiply)])
    blocks = [list(v) + [0] * 4 for v in product((0, 1), repeat=4)]
    codes = multiply(blocks, list(zip(*WALSH)))
    recovered = multiply(codes, WALSH)
    require(
        all(row[:4] == [4 * x for x in v[:4]] for row, v in zip(recovered, blocks)),
        "Walsh inverse",
    )
    counts = []
    for q in cases():
        if not q.relations:
            continue
        mem = Memory(q.edges)
        keys = sorted(mem.entities)
        vector = [[int(s == q.start) for s in keys]]
        for rel in q.relations:
            matrix = mem.matrix(rel, keys)
            vector = multiply(vector, matrix)
        endpoints = {v for v, n in zip(keys, vector[0]) if n}
        require(endpoints == set(mem.compose(q.start, q.relations)), "path mismatch")
        counts.append(len(q.relations))
    save(
        "walsh",
        {
            "maximal_minors": minors(),
            "blocks": len(blocks),
            "queries": len(counts),
            "matrix_steps": sum(counts),
            "endpoint_mismatches": 0,
        },
    )
    save("refresh", refresh())
