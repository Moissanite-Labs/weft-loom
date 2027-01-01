"""Standalone CPU typed graph router with serialization-invariant witnesses.

Pure Python standard library only. Implements the S4 permutation group, a
Dijkstra oracle for reachability and shortest distance, an S4 word executor,
deterministic contrast-pair generation, four serialization modes (S_perm,
S_relabel, S_interleave, S_mixed_batch), a BagPool 1-NN histogram classifier,
and independent witness verification.

Token layout for structured rows:
  [cue, s+260, t+260, (u+260, v+260, w+340 [, noise])* , 600]
cue 256=reach, 257=distance, 258=S4, 259=text, 600=terminator.
"""

import heapq
import itertools
import random
from collections import Counter

GROUP = list(itertools.permutations(range(4)))
PRODUCT = [
    [GROUP.index(tuple(b[i] for i in a)) for b in GROUP] for a in GROUP
]
INVERSE = [GROUP.index(tuple(a.index(i) for i in range(4))) for a in GROUP]
TASKS = ("reach", "distance", "S4")
SERIAL = ("canonical", "S_perm", "S_relabel", "S_interleave", "S_mixed_batch")
DEPTHS = (4, 8, 16, 32)
INF = 1000000


def need(condition, message):
    if not condition:
        raise ValueError(str(message))


def oracle(task, edges, s, t, n):
    """Ground-truth answer for one structured query."""
    if task == "S4":
        links = {u: (v, w) for u, v, w in edges}
        p = tuple(range(4))
        for _ in range(n):
            if s == t:
                return GROUP.index(p)
            s, w = links[s]
            p = tuple(GROUP[w][i] for i in p)
        raise ValueError("word path")
    dist = [INF] * n
    dist[s] = 0
    todo = [(0, s)]
    while todo:
        cost, x = heapq.heappop(todo)
        if cost != dist[x]:
            continue
        for u, v, w in edges:
            if u == x and cost + w < dist[v]:
                dist[v] = cost + w
                heapq.heappush(todo, (dist[v], v))
    return int(dist[t] < INF) if task == "reach" else dist[t]


def make_pair(r, h, task):
    """Generate one degree-preserving contrast pair with differing answers."""
    while True:
        if task == "S4":
            n = h + 1
            a = [(i, i + 1, r.randrange(24)) for i in range(h)]
            i = r.randrange(h - 1)
            b = a.copy()
            b[i] = (i, i + 1, a[i + 1][2])
            b[i + 1] = (i + 1, i + 2, a[i][2])
        else:
            n = 2 * h + 2 if task == "reach" else 2 * h + 1
            lanes = [
                list(range(h + 1)),
                [n - h - 1 if task == "reach" else 0]
                + list(range(n - h, n)),
            ]
            a = [
                (u, v, r.randint(1, 7))
                for lane in lanes
                for u, v in zip(lane, lane[1:])
            ]
            if task == "distance":
                a.append((0, h, 255))
            i = r.randrange(1, h)
            b = a.copy()
            u, v, w = a[i]
            x, y, z = a[h + i]
            b[i] = (u, y, w)
            b[h + i] = (x, v, z)
            need(
                len({u, v, x, y}) == 4 and len(set(a) ^ set(b)) == 4,
                "critical switch",
            )
        a.sort()
        b.sort()
        gold = [oracle(task, e, 0, h, n) for e in (a, b)]
        if gold[0] == gold[1] or (
            task == "distance" and gold[0] % 2 == gold[1] % 2
        ):
            continue
        need(
            len(a) == len(b)
            and all(
                Counter(p) == Counter(q) for p, q in zip(zip(*a), zip(*b))
            ),
            "degree or weight",
        )
        need(
            set(sum(([u, v] for u, v, w in a), [])) == set(range(n)),
            "node count",
        )
        return n, [a, b], gold


def serialize_rows(graphs, gold, perm, order, noise, task, h):
    """Serialize a pair of graphs under one serialization mode."""
    n = len(perm)
    rows = []
    for edges, y in zip(graphs, gold):
        e = [
            (perm[edges[j][0]], perm[edges[j][1]], edges[j][2]) for j in order
        ]
        s, t = perm[0], perm[h]
        need(oracle(task, e, s, t, n) == y, "serialization")
        tok = [256 + TASKS.index(task), 260 + s, 260 + t]
        for j, (u, v, w) in enumerate(e):
            tok.extend([260 + u, 260 + v, 340 + w])
            if noise:
                tok.append(noise[j])
        rows.append(tok + [600])
    need(Counter(rows[0]) == Counter(rows[1]), "token histogram")
    return rows


def corpus(seed, h, task, text_pool):
    """Generate 64 training rows and 32 test rows per serialization mode."""
    r = random.Random(f"16-{seed}-{task}-{h}")
    seen = set()
    plans = {k: [] for k in ("train",) + SERIAL}
    labels = []
    while len(labels) < 96:
        n, graphs, gold = make_pair(r, h, task)
        if any(tuple(g) in seen for g in graphs):
            continue
        seen.update(map(tuple, graphs))
        if r.randrange(2):
            graphs.reverse()
            gold.reverse()
        cases = ("train",) if len(labels) < 64 else SERIAL
        labels += gold
        for mode in cases:
            perm = list(range(n))
            order = list(range(len(graphs[0])))
            noise = []
            if mode in ("S_relabel", "S_mixed_batch"):
                while perm[0] == 0:
                    r.shuffle(perm)
            if mode in ("S_perm", "S_mixed_batch"):
                while order == sorted(order):
                    r.shuffle(order)
            if mode in ("S_interleave", "S_mixed_batch"):
                noise = r.choice(text_pool) + r.choice(text_pool)
            rows = serialize_rows(graphs, gold, perm, order, noise, task, h)
            plans[mode].extend(rows)
    return plans, labels[:64], labels[64:]


def bag_classify(train_rows, train_labels, test_rows):
    """BagPool: 1-nearest training token histogram by intersection size.

    Ties use the first canonical row. Identical bags force equal predictions,
    so paired contrast rows with equal histograms cannot both be correct when
    their gold labels differ. This bounds BagPool accuracy at 50% on pairs.
    """
    bank = list(map(Counter, train_rows))
    out = []
    for tokens in test_rows:
        c = Counter(tokens)

        def score(i):
            return sum(min(n, bank[i].get(k, 0)) for k, n in c.items())

        best = max(range(len(bank)), key=score)
        out.append(train_labels[best])
    return out


def parse_graph(task, tokens, h, mode):
    """Parse a serialized row back into (s, t, n, edges)."""
    need(
        tokens[0] == 256 + TASKS.index(task) and tokens[-1] == 600,
        "typed query",
    )
    s, t = tokens[1] - 260, tokens[2] - 260
    raw = [x for x in tokens[3:-1] if x >= 260]
    edges = [
        (u - 260, v - 260, w - 340)
        for u, v, w in zip(raw[::3], raw[1::3], raw[2::3])
    ]
    n = h + 1 if task == "S4" else 2 * h + int(task == "reach") + 1
    need(
        len(edges) == (h if task == "S4" else 2 * h + int(task == "distance"))
        and len(raw) == 3 * len(edges),
        "edges",
    )
    need(
        {z for u, v, w in edges for z in (u, v)} == set(range(n)),
        "vertex set",
    )
    need(
        (s != 0) == (mode in ("S_relabel", "S_mixed_batch")), "relabel"
    )
    need(
        len(tokens)
        == 4
        + len(edges) * (4 if mode in ("S_interleave", "S_mixed_batch") else 3),
        "payload count",
    )
    if mode == "S_perm":
        need(edges != sorted(edges), "identity permutation")
    return s, t, n, edges


def execute_cpu(task, parsed):
    """CPU execution of one structured query. Returns (answer, witness)."""
    s, t, n, edges = parsed
    if task == "S4":
        links = {u: (v, w) for u, v, w in edges}
        cur = s
        path = []
        visited = set()
        p = tuple(range(4))
        while cur != t:
            need(cur not in visited and cur in links, "invalid word")
            visited.add(cur)
            cur, w = links[cur]
            path.append(w)
            p = tuple(GROUP[w][i] for i in p)
        need(len(path) == len(edges), "word length")
        witness = path + [-1] * (66 - len(path))
        return GROUP.index(p), witness
    # Dijkstra with tight-edge witness (distance potential array).
    dist = [INF] * n
    dist[s] = 0
    todo = [(0, s)]
    while todo:
        cost, x = heapq.heappop(todo)
        if cost != dist[x]:
            continue
        for u, v, w in edges:
            weight = 1 if task == "reach" else w
            if u == x and cost + weight < dist[v]:
                dist[v] = cost + weight
                heapq.heappush(todo, (dist[v], v))
    witness = dist + [INF] * (66 - n)
    answer = int(dist[t] < INF) if task == "reach" else dist[t]
    return answer, witness


def verify_witness(task, parsed, pred, witness):
    """Independently verify an answer and its witness certificate."""
    s, t, n, edges = parsed
    need(
        len(witness) == 66 and all(type(w) is int for w in witness),
        "witness type",
    )
    gold = oracle(task, edges, s, t, n)
    need(type(pred) is int and pred == gold, "CPU oracle")
    if task == "S4":
        cur = s
        path = []
        visited = set()
        links = {u: (v, w) for u, v, w in edges}
        while cur != t:
            need(cur not in visited and cur in links, "invalid word")
            visited.add(cur)
            cur, w = links[cur]
            path.append(w)
        need(
            len(path) == len(edges)
            and witness == path + [-1] * (66 - len(path)),
            "word witness",
        )
        p = GROUP[pred]
        for w in reversed(path):
            p = tuple(GROUP[INVERSE[w]][i] for i in p)
        need(p == GROUP[0], "word inverse")
    else:
        need(
            witness[s] == 0 and witness[n:] == [INF] * (66 - n),
            "source potential",
        )
        incoming = set()
        for u, v, w in edges:
            weight = 1 if task == "reach" else w
            need(
                weight > 0 and witness[v] <= witness[u] + weight,
                "dual inequality",
            )
            if witness[v] == witness[u] + weight:
                incoming.add(v)
        need(
            all(
                v == s
                or cost == INF
                or (0 < cost < INF and v in incoming)
                for v, cost in enumerate(witness)
            ),
            "tight descent",
        )
        need(
            pred
            == (int(witness[t] < INF) if task == "reach" else witness[t]),
            "readout",
        )


def verify_pair(task, tokens_a, tokens_b, parsed_a, parsed_b, gold_a, gold_b):
    """Verify a contrast pair: same histogram, same degrees, different answers."""
    need(gold_a != gold_b, "paired answers differ")
    need(Counter(tokens_a) == Counter(tokens_b), "paired token histogram")
    need(parsed_a[:3] == parsed_b[:3], "paired endpoints")
    e1, e2 = parsed_a[3], parsed_b[3]
    need(
        all(Counter(a) == Counter(b) for a, b in zip(zip(*e1), zip(*e2))),
        "in/out degrees or weights",
    )
    if task != "S4":
        u, v = sorted(set(e1) - set(e2))
        need(len({u[0], u[1], v[0], v[1]}) == 4, "degenerate switch")
        need(
            set(e2) - set(e1) == {(u[0], v[1], u[2]), (v[0], u[1], v[2])},
            "targeted two-switch",
        )
        if task == "distance":
            need(gold_a % 2 != gold_b % 2, "distance contrast")
    else:
        need(
            {(a, b) for a, b, _ in e1} == {(a, b) for a, b, _ in e2}
            and len(set(e1) - set(e2)) == 2,
            "factor swap",
        )


def run_cell(seed, h, task, mode, text_pool):
    """Generate and fully verify one (seed, depth, task, mode) cell.

    Returns dict with correct, total, both, pairs, verified, bag_correct counts.
    """
    plans, train_labels, gold = corpus(seed, h, task, text_pool)
    test_rows = plans[mode]
    need(len(test_rows) == 32, "cell size")
    # CPU execution + witness verification on all 32 test rows.
    preds = []
    verified = 0
    parsed_all = []
    for row in test_rows:
        parsed = parse_graph(task, row, h, mode)
        answer, witness = execute_cpu(task, parsed)
        verify_witness(task, parsed, answer, witness)
        preds.append(answer)
        parsed_all.append(parsed)
        verified += 1
    # Contrast pair verification on adjacent row pairs.
    both = 0
    for i in range(0, 32, 2):
        verify_pair(
            task,
            test_rows[i],
            test_rows[i + 1],
            parsed_all[i],
            parsed_all[i + 1],
            gold[i],
            gold[i + 1],
        )
        ok_a = preds[i] == gold[i]
        ok_b = preds[i + 1] == gold[i + 1]
        both += int(ok_a and ok_b)
    correct = sum(p == g for p, g in zip(preds, gold))
    # BagPool null bound.
    bag_preds = bag_classify(plans["train"], train_labels, test_rows)
    bag_correct = sum(p == g for p, g in zip(bag_preds, gold))
    # Paired rows share token histograms, so BagPool gives equal predictions.
    for i in range(0, 32, 2):
        need(bag_preds[i] == bag_preds[i + 1], "non-quotient null")
    return dict(
        task=task,
        correct=correct,
        total=32,
        both=both,
        pairs=16,
        verified=verified,
        bag_correct=bag_correct,
    )


def text_pool_stub():
    """Deterministic synthetic text-byte stand-in for interleave noise.

    The original study interleaved real WikiText-2 and MBPP byte windows.
    This standalone package uses a fixed deterministic byte pool so the
    verifier needs no external data files. The serialization invariance
    property being tested (noise tokens do not change structured answers)
    is independent of the specific noise bytes chosen.
    """
    rng = random.Random("text-pool-stub")
    pool = []
    for _ in range(64):
        pool.append([rng.randrange(256) for _ in range(256)])
    return pool
