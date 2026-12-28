"""Common subexpressions in a 4 by 4 bilinear matrix multiplication.

The outer product uses Strassen, the inner product its Winograd variant.
A wire reference is signed and one-based. Sign routing is free. Each binary
add or subtract costs one. Each of the 49 scalar products is compulsory.
"""
from __future__ import annotations

from functools import lru_cache
from random import Random
from typing import NamedTuple

from .engine import Genome, digest


# Left linear forms, right linear forms, and product recombination.
_STRASSEN = (
    ((1, 4), (3, 4), (1,), (4,), (1, 2), (3, -1), (2, -4)),
    ((1, 4), (1,), (2, -4), (3, -1), (4,), (1, 2), (3, 4)),
    ((1, 4, -5, 7), (3, 5), (2, 4), (1, -2, 3, 6)),
)
_WINOGRAD = (
    ((1,), (2,), (1, 2, -3, -4), (4,), (3, 4), (-1, 3, 4), (1, -3)),
    ((1,), (3,), (4,), (1, -2, -3, 4), (-1, 2), (1, -2, 4), (-2, 4)),
    ((1, 2), (1, 6, 5, 3), (1, 6, 7, -4), (1, 6, 7, 5)),
)
_NAMES = ("left", "right", "output")
_WIDTHS = (4, 4, 7)
_OFFSETS = (0, 9, 18)
_QUADRANTS = (0, 1, 4, 5, 2, 3, 6, 7, 8, 9, 12, 13, 10, 11, 14, 15)
_CAP = 102  # 7 copies of at most 10 additions plus 4 copies of at most 8.


class _Program(NamedTuple):
    gates: tuple[tuple[int, int], ...]
    outputs: tuple[int, ...]


def _read(values, index):
    return values[index - 1] if index > 0 else -values[-index - 1]


def _run(prog, inputs):
    wires = list(inputs)
    for a, b in prog.gates:
        wires.append(_read(wires, a) + _read(wires, b))
    return tuple(_read(wires, i) for i in prog.outputs)


def _linear(forms, inputs):
    return tuple(sum(_read(inputs, i) for i in row) for row in forms)


def _product(a, b, size):
    return tuple(sum(a[i * size + k] * b[k * size + j] for k in range(size))
                 for i in range(size) for j in range(size))


def _check_factors():
    # Bilinearity extends each identity on the 16 pairs of units to all
    # operands. Taking the tensor product gives the 4 by 4 identity.
    units = [tuple(int(i == j) for i in range(4)) for j in range(4)]
    for left, right, out in (_STRASSEN, _WINOGRAD):
        for a in units:
            for b in units:
                terms = tuple(x * y for x, y in zip(_linear(left, a), _linear(right, b)))
                if _linear(out, terms) != _product(a, b, 2):
                    raise ArithmeticError("incorrect multiplication tensor")


_check_factors()


def _schedule(phase, variant, order):
    """Fold each row in priority order. Intern partial sums up to sign."""
    forms = (_STRASSEN, _WINOGRAD)[variant][phase]
    gates, outputs, cache = [], [], {}
    for row in forms:
        terms = sorted(row, key=lambda i: order.index(abs(i) - 1))
        wire = terms[0]
        prefix = frozenset([wire])
        for term in terms[1:]:
            prefix = prefix.union([term])
            if prefix not in cache:
                gates.append((wire, term))
                cache[prefix] = len(order) + len(gates)
                cache[frozenset(-i for i in prefix)] = -cache[prefix]
            wire = cache[prefix]
        outputs.append(wire)
    return _Program(tuple(gates), tuple(outputs))


def _compose(n, inner_first, first, second):
    """Apply a local schedule to each row or column, then the other axis."""
    gates = []

    def lift(prog, refs):
        wires = list(refs)
        for a, b in prog.gates:
            gates.append((_read(wires, a), _read(wires, b)))
            wires.append(n * n + len(gates))
        return tuple(_read(wires, i) for i in prog.outputs)

    grid = [range(i + 1, i + n + 1) for i in range(0, n * n, n)]
    tmp = [lift(first, line) for line in (grid if inner_first else zip(*grid))]
    out = [lift(second, line) for line in zip(*tmp)]
    return _Program(tuple(gates), tuple(i for row in (zip(*out) if inner_first else out)
                                        for i in row))


def _execute(programs, a, b):
    left = _run(programs[0], (a[i] for i in _QUADRANTS))
    right = _run(programs[1], (b[i] for i in _QUADRANTS))
    out = _run(programs[2], (x * y for x, y in zip(left, right, strict=True)))
    return tuple(out[i] for i in _QUADRANTS)


# A coefficient after k gates has magnitude at most 2**k by induction.
# With this radix, every signed coefficient difference against the reference
# has magnitude < radix. Equality follows digit by digit, reducing mod radix.
_BASIS = {n: tuple(1 << ((_CAP + 2) * i) for i in range(n * n)) for n in (4, 7)}


def _reference(phase, n):
    return tuple(
        sum((1 if a * b > 0 else -1) * _BASIS[n][n * (abs(a) - 1) + abs(b) - 1]
            for a in outer for b in inner)
        for outer in _STRASSEN[phase] for inner in _WINOGRAD[phase]
    )


_TARGETS = tuple(_reference(p, n) for p, n in enumerate(_WIDTHS))


def _verify(programs):
    for phase, (prog, n) in enumerate(zip(programs, _WIDTHS, strict=True)):
        if len(prog.gates) > _CAP or len(prog.outputs) != len(_TARGETS[phase]):
            raise ValueError(f"bad dimensions in phase {phase}")
        count = n * n
        for g, pair in enumerate(prog.gates):
            if len(pair) != 2 or any(type(i) is not int or not 1 <= abs(i) <= count for i in pair):
                raise ValueError(f"bad reference in phase {phase}, gate {g}")
            count += 1
        if any(type(i) is not int or not 1 <= abs(i) <= count for i in prog.outputs):
            raise ValueError(f"bad output reference in phase {phase}")
        actual = _run(prog, _BASIS[n])
        for index, (x, y) in enumerate(zip(actual, _TARGETS[phase], strict=True)):
            if x != y:
                raise ValueError(f"coefficient mismatch in phase {phase}, row {index}")
    return sum(len(p.gates) for p in programs)


def verify_certificate(cert: dict) -> int:
    """Verify a decoded certificate independently of the schedule generator."""
    if (type(cert) is not dict or cert.keys() != {*_NAMES, "additions", "products"}
            or type(cert["products"]) is not int or cert["products"] != 49):
        raise ValueError("invalid circuit envelope")
    programs = []
    for key in _NAMES:
        part = cert[key]
        if (type(part) is not dict or part.keys() != {"gates", "outputs"}
                or type(part["gates"]) is not list or type(part["outputs"]) is not list
                or any(type(pair) is not list for pair in part["gates"])):
            raise ValueError(f"malformed {key} circuit")
        programs.append(_Program(part["gates"], part["outputs"]))
    count = _verify(programs)
    if type(cert["additions"]) is not int or count != cert["additions"]:
        raise ValueError("false addition count")
    return count


class Circuit:
    """An axis bit and two priority permutations for each of three phases."""

    widths = (1, 1, 1)

    def __init__(self, seed: int):
        rng = Random(f"matrix:{seed}")
        dense = tuple(rng.randrange(-8, 9) for _ in range(32))
        sparse = tuple(rng.choice((-1, 1)) * (1 << rng.randrange(31, 64))
                       if i % 3 else 0 for i in range(32))
        self.probes = tuple((x[:16], x[16:], _product(x[:16], x[16:], 4))
                            for x in (dense, sparse))
        self.identity = digest(("matrix-v1", _STRASSEN, _WINOGRAD, self.probes))
        self._local = lru_cache(maxsize=1024)(_schedule)
        self._compile = lru_cache(maxsize=1)(self._build)

    def sample(self, rng: Random) -> Genome:
        g = []
        for n in _WIDTHS:
            g.append(rng.randrange(2))
            for _ in range(2):
                g.extend(rng.sample(range(n), n))
        return tuple(g)

    def mutate(self, parent: Genome, feedback: dict, rng: Random) -> Genome:
        g = list(parent)
        conflicts = feedback.get("extra", [])
        mode = rng.randrange(10)
        phase = rng.randrange(3)
        if mode < 2:
            g[_OFFSETS[phase]] ^= 1
        else:
            if conflicts and mode < 8:
                phase, op, _, _ = rng.choice(conflicts)
            else:
                op = rng.randrange(2)
            n = _WIDTHS[phase]
            begin = _OFFSETS[phase] + 1 + n * op
            i, j = rng.sample(range(begin, begin + n), 2)
            g[i], g[j] = g[j], g[i]
        return tuple(g)

    def stage0(self, g):
        if len(g) != 33:
            return dict(ok=False, length=len(g))
        for offset, n in zip(_OFFSETS, _WIDTHS):
            if type(g[offset]) is not int or g[offset] not in (0, 1):
                return dict(ok=False, axis=offset)
            for start in (offset + 1, offset + 1 + n):
                part = g[start:start+n]
                if any(type(x) is not int for x in part) or sorted(part) != list(range(n)):
                    return dict(ok=False, permutation=start)
        return dict(ok=True)

    def _plans(self, g):
        for phase, (offset, n) in enumerate(zip(_OFFSETS, _WIDTHS)):
            first = g[offset]
            cut = offset + n + 1
            yield (self._local(phase, first, g[offset+1:cut]),
                   self._local(phase, 1-first, g[cut:cut+n]))

    def stage1(self, g):
        for p, pair in enumerate(self._plans(g)):
            probe = tuple(range(1, _WIDTHS[p]+1))
            for op, prog in enumerate(pair):
                forms = (_STRASSEN, _WINOGRAD)[g[_OFFSETS[p]] ^ op][p]
                if _run(prog, probe) != _linear(forms, probe):
                    return dict(ok=False, phase=p, operator=op, probe=list(probe))
        return dict(ok=True)

    def _build(self, g):
        return tuple(_compose(n, g[i], *pair)
                     for i, n, pair in zip(_OFFSETS, _WIDTHS, self._plans(g)))

    def stage2(self, g):
        programs = self._compile(g)
        for split, (a, b, expected) in enumerate(self.probes):
            for i, x in enumerate(_execute(programs, a, b)):
                if x != expected[i]:
                    return dict(ok=False, split=split, index=i, got=x, want=expected[i])
        # Every distinct nontrivial output needs a gate. A gate which is
        # not itself an output is a possible target for further reuse.
        # Some such gates are necessary in the recombination step.
        extra = []
        for phase, pair in enumerate(self._plans(g)):
            for op, prog in enumerate(pair):
                roots = {abs(i) for i in prog.outputs}
                unused = [i for i in range(1, len(prog.gates)+1)
                          if i + _WIDTHS[phase] not in roots]
                if unused:
                    copies = _WIDTHS[phase] if op == 0 else 11 - _WIDTHS[phase]
                    extra.append([phase, op, unused[0], copies * len(unused)])
        costs = [len(prog.gates) for prog in programs]
        return dict(ok=True, score=-sum(costs), secondary=-max(costs),
                    features=[g[i] for i in _OFFSETS], extra=extra, costs=costs)

    def stage3(self, g):
        try:
            count = _verify(self._compile(g))
        except ValueError as exc:
            return dict(ok=False, error=str(exc))
        costs = [len(p.gates) for p in self._compile(g)]
        return dict(ok=True, additions=count,
                    bind=dict(score=-count, secondary=-max(costs), costs=costs,
                              features=[g[i] for i in _OFFSETS]))

    def certificate(self, g):
        if not self.stage0(g)["ok"]:
            raise ValueError("malformed schedule")
        programs = self._compile(g)
        cert = dict(products=49, additions=_verify(programs))
        for key, prog in zip(_NAMES, programs):
            cert[key] = dict(gates=[list(pair) for pair in prog.gates], outputs=list(prog.outputs))
        return cert

    def test(self, g):
        return verify_certificate(self.certificate(g))
