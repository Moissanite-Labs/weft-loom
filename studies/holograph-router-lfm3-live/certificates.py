"""Independent CPU oracle. No imports from the production router."""

from collections import Counter


def need(condition, message):
    if not condition:
        raise ValueError(str(message))


def unpack(raw):
    head, task, n, s, t, body = raw.decode("ascii").split("|")

    def take(k, value):
        key, content = value.split("=")
        need(key == k, "field name")
        return content

    task = take("task", task)
    n, s, t = (int(take(k, v)) for k, v in zip("nst", [n, s, t]))
    fields = take("e", body)
    need(
        head == "HG1"
        and task in ("cycle", "reach", "distance", "S4")
        and 1 <= min(s, t) <= max(s, t) <= n <= 256,
        "header",
    )
    edges = []
    for record in fields.split(";") if fields else ():
        if record.startswith("~"):
            need(
                1 <= len(record[1:]) <= 12
                and record[1:].islower()
                and record[1:].isalpha(),
                "note",
            )
            continue
        u, v, w = map(int, record.split(","))
        need(
            1 <= min(u, v) <= max(u, v) <= n
            and (sorted(str(w)) == list("1234") if task == "S4" else 1 <= w <= 999),
            "edge",
        )
        edges.append((u, v, w))
    need(len(set((u, v) for u, v, w in edges)) == len(edges) <= 768, "duplicate")
    return task, n, s, t, edges


def oracle(raw, witness):
    """Replay by Bellman-Ford, source elimination and independent image tracing."""
    task, n, s, t, edges = unpack(raw)
    weights = {(u, v): w for u, v, w in edges}
    vertices = set(range(1, n + 1))
    w = witness
    if task == "S4":
        path = [s]
        while len(path) < n:
            targets = [v for u, v, _ in edges if u == path[-1]]
            need(len(targets) == 1, "unique step")
            path.extend(targets)
        need(
            len(edges) == n - 1
            and set(path) == vertices
            and path[-1] == t
            and path == w["path"],
            "word traversal",
        )
        products = [[] for _ in path]
        for y in range(1, 5):
            products[0].append(str(y))
            for j, edge in enumerate(zip(path, path[1:]), 1):
                y = weights[edge] // 10 ** (4 - y) % 10
                products[j].append(str(y))
        result = ["".join(r) for r in products]
        need(
            result == w["products"] and set(w) == {"path", "answer", "products"},
            "word trace",
        )
        gold = result[-1]
    elif task == "cycle":
        deg = Counter(v for _, v, _ in edges)
        queue = [i for i in vertices if not deg[i]]
        for z in queue:
            for u, v, _ in edges:
                if u == z:
                    deg[v] -= 1
                    if not deg[v]:
                        queue.append(v)
        gold = str(int(len(queue) < n))
        if gold == "1":
            path = w["cycle"]
            need(
                set(w) == {"cycle", "answer"}
                and len(path) > 1
                and path[0] == path[-1]
                and len(set(path)) == len(path) - 1
                and all(e in weights for e in zip(path, path[1:])),
                "cycle witness",
            )
        else:
            topo = w["topo"]
            need(
                set(w) == {"topo", "answer"}
                and len(topo) == n
                and set(topo) == vertices
                and all(topo.index(u) < topo.index(v) for u, v in weights),
                "topo",
            )
    else:
        dist = {s: 0}
        for _ in range(n - 1):
            prev = dist.copy()
            for u, v, cost in edges:
                if u in prev:
                    dist[v] = min(dist.get(v, 10**10), prev[u] + cost)
            if dist == prev:
                break
        gold = str(int(t in dist)) if task == "reach" else str(dist.get(t, -1))
        if t not in dist:
            need(
                set(w) == {"cut", "answer"}
                and w["cut"] == sorted(dist)
                and all(u not in dist or v in dist for u, v in weights),
                "closed set",
            )
        else:
            path = w["path"]
            need(
                path[0] == s
                and path[-1] == t
                and len(path) == len(set(path))
                and all(e in weights for e in zip(path, path[1:])),
                "path",
            )
            if task == "distance":
                need(
                    set(w) == {"answer", "path", "potentials"}
                    and [dist.get(j) for j in range(1, n + 1)] == w["potentials"]
                    and sum(weights[e] for e in zip(path, path[1:])) == dist[t],
                    "distance proof",
                )
            else:
                need(set(w) == {"answer", "path"}, "reach proof")
    need(gold == w["answer"], "wrong witnessed answer")
    return gold


def contrast(left, right):
    a, b = (unpack(r["raw"].encode()) for r in [left, right])
    need(
        a[:4] == b[:4] and left["witness"]["answer"] != right["witness"]["answer"],
        "contrast answer or endpoints",
    )
    need(
        all(
            Counter(col) == Counter(other) for col, other in zip(zip(*a[4]), zip(*b[4]))
        ),
        "degree or weights",
    )
    if a[0] == "S4":
        p = left["witness"]["path"]

        def word(q):
            w = {(u, v): str(x) for u, v, x in q[4]}
            return [w[e] for e in zip(p, p[1:])]

        f, g = word(a), word(b)
        i, j = [i for i in range(len(f)) if f[i] != g[i]]
        need(
            j == i + 1
            and f[i] == g[j]
            and f[j] == g[i]
            and any(f[i][int(v) - 1] != f[j][int(u) - 1] for u, v in zip(f[i], f[j])),
            "commuting swap",
        )
    else:
        need(len(set(a[4]) ^ set(b[4])) == (8 if a[0] == "cycle" else 4), "rewiring")
