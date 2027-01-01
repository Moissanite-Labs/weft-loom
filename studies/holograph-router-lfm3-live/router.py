"""Bounded whole-message grammar, certifying executors, and pre-sync dispatch."""

import heapq, re
from dataclasses import dataclass


@dataclass(frozen=True)
class Query:
    kind: str
    n: int
    s: int
    t: int
    edges: tuple


HEADER = re.compile(
    r"HG1\|task=(reach|distance|cycle|S4)\|n=([1-9][0-9]{0,2})\|s=([1-9][0-9]{0,2})\|t=([1-9][0-9]{0,2})\|e=([!-~]*)"
)
EDGE = re.compile(r"([1-9][0-9]{0,2}),([1-9][0-9]{0,2}),([1-9][0-9]{0,3})")


def parse(raw):
    if not isinstance(raw, bytes) or len(raw) > 16384 or not raw.startswith(b"HG1|"):
        return None
    try:
        text = raw.decode("ascii")
    except UnicodeError:
        return None
    m = HEADER.fullmatch(text)
    if not m:
        return None
    kind, n, s, t, body = m.groups()
    n, s, t = map(int, (n, s, t))
    if max(s, t) > n or n > 256:
        return None
    edges = []
    seen = set()
    for field in body.split(";") if body else []:
        if re.fullmatch("~[a-z]{1,12}", field):
            continue
        m = EDGE.fullmatch(field)
        if not m:
            return None
        u, v, w = map(int, m.groups())
        if max(u, v) > n or (u, v) in seen or len(edges) >= 768:
            return None
        if kind == "S4":
            if sorted(str(w)) != list("1234"):
                return None
        elif w > 999:
            return None
        edges.append((u, v, w))
        seen.add((u, v))
    if kind == "S4":
        links = {u: v for u, v, _ in edges}
        if len(links) != len(edges) or len(edges) != n - 1:
            return None
        x = s
        used = {s}
        for _ in edges:
            x = links.get(x)
            if x is None or x in used:
                return None
            used.add(x)
        if x != t:
            return None
    return Query(kind, n, s, t, tuple(edges))


def execute(q):
    adj = [[] for _ in range(q.n + 1)]
    for u, v, w in q.edges:
        adj[u].append((v, w))
    if q.kind == "S4":
        path = [q.s]
        products = ["1234"]
        while path[-1] != q.t:
            v, w = adj[path[-1]][0]
            path.append(v)
            products.append("".join(str(w)[int(i) - 1] for i in products[-1]))
        return dict(answer=products[-1], path=path, products=products)
    if q.kind == "cycle":
        color = [0] * (q.n + 1)
        stack = []
        order = []

        def visit(u):
            color[u] = 1
            stack.append(u)
            for v, _ in adj[u]:
                if color[v] == 1:
                    return stack[stack.index(v) :] + [v]
                if not color[v]:
                    cycle = visit(v)
                    if cycle:
                        return cycle
            stack.pop()
            color[u] = 2
            order.append(u)

        for u in range(1, q.n + 1):
            if color[u] == 0:
                cycle = visit(u)
                if cycle:
                    return dict(answer="1", cycle=cycle)
        return dict(answer="0", topo=order[::-1])
    ds = [None] * (q.n + 1)
    ds[q.s] = 0
    prev = {}
    heap = [(0, q.s)]
    while heap:
        d, u = heapq.heappop(heap)
        if ds[u] != d:
            continue
        for v, w in adj[u]:
            if ds[v] is None or d + w < ds[v]:
                ds[v] = d + w
                prev[v] = u
                heapq.heappush(heap, (d + w, v))
    if ds[q.t] is None:
        return dict(
            answer="0" if q.kind == "reach" else "-1",
            cut=[i for i, d in enumerate(ds) if d is not None],
        )
    path = [q.t]
    while path[-1] != q.s:
        path.append(prev[path[-1]])
    if q.kind == "reach":
        return dict(answer="1", path=path[::-1])
    return dict(answer=str(ds[q.t]), path=path[::-1], potentials=ds[1:])


def certify(q, r):
    """Verify by certificates only. No search."""
    a = r["answer"]
    edges = {(u, v): w for u, v, w in q.edges}
    if q.kind == "cycle":
        if a == "1":
            c = r["cycle"]
            return (
                len(c) > 1 and c[0] == c[-1] and all(e in edges for e in zip(c, c[1:]))
            )
        order = {u: i for i, u in enumerate(r["topo"])}
        return (
            a == "0"
            and set(order) == set(range(1, q.n + 1))
            and all(order[u] < order[v] for u, v in edges)
        )
    if "cut" in r:
        nodes = set(r["cut"])
        return (
            a == ("0" if q.kind == "reach" else "-1")
            and q.s in nodes
            and q.t not in nodes
            and all(u not in nodes or v in nodes for u, v in edges)
        )
    path = r["path"]
    if path[0] != q.s or path[-1] != q.t:
        return False
    weights = [edges[e] for e in zip(path, path[1:])]
    if q.kind == "reach":
        return a == "1"
    if q.kind == "distance":
        p = [None] + r["potentials"]
        return (
            p[q.s] == 0
            and p[q.t] == sum(weights)
            and str(p[q.t]) == a
            and all(
                p[u] is None or (p[v] is not None and p[v] <= p[u] + w)
                for (u, v), w in edges.items()
            )
        )
    current = a
    for i in range(len(weights) - 1, -1, -1):
        if r["products"][i + 1] != current:
            return False
        current = "".join(str(1 + str(weights[i]).index(c)) for c in current)
    return current == r["products"][0] == "1234"


class HoloGraphRouter:
    def __init__(self, backbone):
        self.backbone = backbone

    def __call__(self, raw, resident=None):
        q = parse(raw)
        if q is None:
            return self.backbone([raw], resident)
        result = execute(q)
        if not certify(q, result):
            raise ValueError("certificate failure")
        return result

    def text_batch(self, raw, resident):
        # All branching uses original host bytes, including when GPU ids exist.
        if any(parse(s) is not None for s in raw):
            raise ValueError("typed input in text batch")
        return self.backbone(raw, resident)
