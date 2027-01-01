"""Finite typed facts. A witness is a tuple of original clauses, in path order."""

from collections import Counter, defaultdict, deque
from typing import NamedTuple


class Edge(NamedTuple):
    head: str
    relation: str
    tail: str
    polarity: int = 1
    epoch: int = 0


class Certificate(NamedTuple):
    reason: str
    path: tuple

    @property
    def C(self):
        return int(bool(self.reason))


OK = Certificate("", ())
WALSH = tuple(tuple((-1) ** ((i & j).bit_count()) for j in range(8)) for i in range(4))


def transform(block):
    return tuple(sum(a * b for a, b in zip(row, block, strict=True)) for row in WALSH)


def restore(code):
    out = [sum(a * b for a, b in zip(col, code, strict=True)) for col in zip(*WALSH)]
    if any(x % 4 for x in out):
        raise ValueError("nonintegral Walsh block")
    return tuple(x // 4 for x in out[:4])


class Memory:
    def __init__(
        self,
        edges=(),
        functional=("owns", "next", "parent"),
        ordered=("before",),
        exclusions=(("allows", "denies"),),
    ):
        self.functional = frozenset(functional)
        self.ordered = frozenset(ordered)
        self.exclusions = frozenset(frozenset(pair) for pair in exclusions)
        self.entities = {}
        self.rows = defaultdict(set)
        self.clauses = {}
        self.epoch = 0
        for edge in edges:
            self._insert(edge)
        self.cert = self._verify(self.clauses.values())

    def _insert(self, e):
        if (
            e.polarity not in (-1, 1)
            or type(e.epoch) is not int
            or e.epoch < 0
            or not all(isinstance(x, str) and x for x in e[:3])
        ):
            raise ValueError("invalid fact")
        key = e[:4]
        if key in self.clauses:
            raise ValueError("duplicate active clause")
        for v in (e.head, e.tail):
            self.entities.setdefault(v, len(self.entities))
        self.clauses[key] = e
        self.rows[e.head].add(e)
        self.epoch = max(e.epoch, self.epoch)

    def shortest(self, start, goal, relation=None, limit=None):
        todo = deque([(start, ())])
        seen = {start}
        while todo:
            v, path = todo.popleft()
            if v == goal:
                return path
            if limit is not None and len(path) >= limit:
                continue
            for e in sorted(self.rows.get(v, ())):
                if (
                    e.polarity == 1
                    and (relation is None or e.relation == relation)
                    and e.tail not in seen
                ):
                    seen.add(e.tail)
                    todo.append((e.tail, path + (e,)))
        return None

    def compose(self, start, relations):
        if not 1 <= len(relations) <= 6:
            raise ValueError("expected one to six hops")
        layer = {start: ()}
        for r in relations:
            after = {}
            for v, path in layer.items():
                for e in sorted(self.rows.get(v, ())):
                    if e.polarity == 1 and e.relation == r:
                        after.setdefault(e.tail, path + (e,))
            layer = after
        return layer

    def _verify(self, touched):
        def failures():
            for e in touched:
                h, r, t, p, _ = e
                opposite = self.clauses.get((h, r, t, -p))
                if opposite:
                    yield Certificate("polarity", (e, opposite))
                if p < 0:
                    continue
                for other in self.rows[h]:
                    if other.polarity < 0 or other == e:
                        continue
                    if r in self.functional and r == other.relation and t != other.tail:
                        yield Certificate("function", (e, other))
                    if (
                        t == other.tail
                        and frozenset((r, other.relation)) in self.exclusions
                    ):
                        yield Certificate("exclusion", (e, other))
                if r in self.ordered:
                    back = self.shortest(t, h, r)
                    if back is not None:
                        yield Certificate("cycle", (e,) + back)

        return min(failures(), key=lambda c: (len(c.path), c), default=OK)

    def edit(self, changes, h):
        """Atomic (old or None, new or None) changes at the next epoch.

        Local width describes overlap. Every cycle search sees the whole batch.
        Deletions alone cannot create conflicts on a consistent starting graph.
        """
        if type(h) is not int or h < 1 or not changes:
            raise ValueError("invalid corridor")
        old = [a for a, _ in changes if a is not None]
        new = [b for _, b in changes if b is not None]
        if any(self.clauses.get(a[:4]) != a for a in old) or any(
            b.epoch != self.epoch + 1 for b in new
        ):
            raise ValueError("stale edit")
        if len(set(old)) != len(old) or len({e[:4] for e in new}) != len(new):
            raise ValueError("duplicate edit")
        if any(e[:4] in self.clauses and self.clauses[e[:4]] not in old for e in new):
            raise ValueError("existing clause")
        if any(
            e.polarity not in (-1, 1)
            or type(e.epoch) is not int
            or not all(isinstance(x, str) and x for x in e[:3])
            for e in new
        ):
            raise ValueError("bad update")
        overlap = Counter(
            key for pair in changes for key in {e[:2] for e in pair if e is not None}
        )
        b = max(overlap.values())
        for e in old:
            del self.clauses[e[:4]]
            self.rows[e.head].remove(e)
        self.epoch += 1
        for e in new:
            self._insert(e)
        touched = list(self.clauses.values()) if self.cert.C else new
        self.cert = self._verify(touched)
        return {
            "b": b,
            "h": h,
            "width": min(b, h),
            "verified": len(touched),
            "certificate": self.cert,
        }

    def matrix(self, relation, vertices):
        """Materialise the positive adjacency as lossless Walsh blocks."""
        out = []
        for v in vertices:
            bits = [int((v, relation, w, 1) in self.clauses) for w in vertices]
            bits.extend([0] * (-len(bits) % 4))
            row = []
            for j in range(0, len(bits), 4):
                row.extend(restore(transform(bits[j : j + 4] + [0] * 4)))
            out.append(row[: len(vertices)])
        return out


def route(order=0, *, ood=False, check=False, support=None, margin=None):
    if not order and not check:
        return False
    base = 1 << order
    gap = support is not None and base < support and 4 * support < 5 * base
    return check or ood or order >= 2 or gap or (margin is not None and margin < 0.25)
