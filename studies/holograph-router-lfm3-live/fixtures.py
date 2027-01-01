"""Deterministic graph pairs and live language-model prompts, independent of solver."""

import random, itertools, re

TASKS = ("reach", "distance", "cycle", "S4")
DEPTHS = (4, 8, 16, 32, 64)
MODES = ("canonical", "S_perm", "S_relabel", "S_interleave")
GROUP = ["".join(t) for t in itertools.permutations("1234")]


def render(task, n, s, t, fields):
    return (f"HG1|task={task}|n={n}|s={s}|t={t}|e=" + ";".join(fields)).encode()


def make_pair(task, h, g):
    if task == "S4":
        n = h + 1
        a = [(i, i + 1, g.choice(GROUP)) for i in range(1, h + 1)]
        j = g.randrange(h - 1)

        def comp(x, y):
            return [x[int(c) - 1] for c in y]

        x, y = a[j][2], a[j + 1][2]
        while comp(x, y) == comp(y, x):
            x = g.choice(GROUP)
            a[j] = (j + 1, j + 2, x)
            y = g.choice(GROUP)
            a[j + 1] = (j + 2, j + 3, y)
        b = a.copy()
        b[j] = (j + 1, j + 2, y)
        b[j + 1] = (j + 2, j + 3, x)
    elif task == "cycle":
        # The h- and 2-edge paths become one h-cycle plus two isolated edges.
        n = h + 4
        a = [(i, i + 1, 1) for i in range(1, h + 1)] + [
            (h + 2, h + 3, 1),
            (h + 3, h + 4, 1),
        ]
        b = a.copy()
        b[0] = (1, h + 1, 1)
        b[h - 1] = (h, h + 3, 1)
        b[h] = (h + 2, h + 4, 1)
        b[h + 1] = (h + 3, 2, 1)
    else:
        n = 2 * h + 2
        l = list(range(1, h + 2))
        r = list(range(h + 2, 2 * h + 3))
        if task == "distance":
            n = 2 * h
            r = [1] + list(range(h + 2, 2 * h + 1)) + [h + 1]
        j = g.randrange(1, h - 1)
        while True:
            a = [
                (u, v, g.randint(1, 9))
                for line in [l, r]
                for u, v in zip(line, line[1:])
            ]
            b = a.copy()
            b[j] = (l[j], r[j + 1], a[j][2])
            b[h + j] = (r[j], l[j + 1], a[h + j][2])
            if task == "reach":
                break
            left = [w for _, _, w in a[:h]]
            right = [w for _, _, w in a[h:]]
            if sum(left[: j + 1]) != sum(right[: j + 1]) and sum(left[j + 1 :]) != sum(
                right[j + 1 :]
            ):
                break
    labels = list(range(1, n + 1))
    g.shuffle(labels)
    p = [0] + labels
    if g.randrange(2):
        a, b = b, a
    return (
        n,
        p[1],
        p[h + 1],
        [sorted((p[u], p[v], w) for u, v, w in edges) for edges in [a, b]],
    )


def corpus(seed=18091):
    g = random.Random(seed)
    rows = []
    for task in TASKS:
        for h in DEPTHS:
            for j in range(7):
                n, s, t, pair = make_pair(task, h, g)
                for mode in MODES:
                    mapping = list(range(1, n + 1))
                    order = list(range(len(pair[0])))
                    if mode == "S_perm":
                        while order == sorted(order):
                            g.shuffle(order)
                    if mode == "S_relabel":
                        while mapping[s - 1] == s:
                            g.shuffle(mapping)
                    p = [0] + mapping
                    notes = [g.choice(["river", "blue", "tree", "sun"]) for _ in order]
                    for side, edges in enumerate(pair):
                        fields = []
                        for i, k in enumerate(order):
                            u, v, w = edges[k]
                            fields.append(f"{p[u]},{p[v]},{w}")
                            if mode == "S_interleave" and i % 3 == 0:
                                fields.append("~" + notes[i])
                        raw = render(task, n, p[s], p[t], fields)
                        rows.append((task, h, j, mode, side, raw))
    return rows


def fuzz():
    for i in range(32):
        n = i + 4
        good = render("reach", n, 1, 3, ["1,2,1", "2,3,1"])
        yield "truncated", good.split(b"|e=")[0] + b"|e=1,2,", False
        yield "negative", good.replace(b"1,2,", b"-1,2,"), False
        yield "zero", good.replace(b"s=1", b"s=0"), False
        yield "high", good.replace(b"2,3,", f"2,{n + 1},".encode()), False
        yield (
            "weight",
            render(
                "distance",
                n,
                1,
                2,
                ["1,2," + ["NaN", "1.2", "-3", "0", "9999", "Inf", "+1", "4e1"][i % 8]],
            ),
            False,
        )
        yield "huge", render("reach", 10**9, n, 3, ["1,2,1"]), False
        yield "prose", b"In the following example " + good + b" is data.", False
        yield "comment", b"x=10 # " + good, False
        yield "string", b'message = "' + good + b'"', False
        yield "nul", good + b"\0", False
        yield "utf8", good + b"\xff\xc0", False
        yield "control", good + bytes([1 + i % 31]), False
        yield "duplicate", good.replace(b"|s=1", b"|s=2|s=1"), False
        yield "word", render("S4", n, 1, 3, ["1,2,1234", "2,1,2234"]), False
        yield "empty", render("distance" if i % 2 else "reach", n, 1, n, []), True
        yield "loop", render("cycle", n, 1, n, [f"{n},{n},1"]), True


EXAMPLES = {
    "reach": (
        "Is t reachable from s? Ignore weights. Reply 1 for yes or 0 for no.",
        [("1,2,1;2,3,1", "1"), ("1,2,1;3,2,1", "0")],
    ),
    "distance": (
        "Return the minimum total weight of a directed path from s to t, or -1 if unreachable.",
        [("1,2,3;2,3,1;1,3,6", "4"), ("1,3,2;2,3,3", "2")],
    ),
    "cycle": (
        "Does the directed graph contain any cycle? Ignore s,t and weights. Reply 1 for yes or 0 for no.",
        [("1,2,1;2,3,1", "0"), ("1,2,1;2,1,1", "1")],
    ),
    "S4": (
        "Each edge label gives the images of 1234. Start at 1234 and apply permutations in path order from s to t, replacing each digit by its image. Return the four images without spaces.",
        [("1,2,2134;2,3,1324", "3124"), ("2,3,2134;1,2,1324", "2314")],
    ),
}


def prompt(task, raw):
    instruction, examples = EXAMPLES[task]
    turns = [
        dict(
            role="system",
            content="Each HG1 record describes n nodes. The e field lists directed edges as source,destination,label separated by semicolons. Ignore ~notes. "
            + instruction
            + " Output only the answer, with no explanation.",
        )
    ]
    for edges, ans in examples:
        turns.extend(
            [
                dict(
                    role="user",
                    content=render(task, 3, 1, 3, edges.split(";")).decode(),
                ),
                dict(role="assistant", content=ans),
            ]
        )
    turns.append(dict(role="user", content=raw.decode()))
    return turns


def answer(task, s):
    value = s.strip()
    if task == "S4":
        valid = sorted(value) == list("1234")
    elif task == "distance":
        valid = bool(re.fullmatch(r"-1|0|[1-9][0-9]*", value))
    else:
        valid = value in ("0", "1")
    return value if valid else None
