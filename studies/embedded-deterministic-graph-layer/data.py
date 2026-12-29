"""The scorer sees only Packet. Auxiliary and latent labels live in Trial."""
from collections import namedtuple
from math import sqrt, sumprod
from random import Random

Packet = namedtuple("Packet", "raw cues")
Trial = namedtuple("Trial", "packet y t edges route kind depth")
ADD, LOOP, BIND, ASK = range(32, 36)
POS, NEG, SOFT, LINK, ZERO, ONE, OPEN, WORD0, WORD1 = range(36, 45)
PLUS = 26
EMPTY = (0.,) * 4
SUITES = "ABCD"
SEEDS = tuple(range(731, 747))


def sign(x):
    return 1 if x >= 0 else -1


def unit(r):
    v = [r.gauss(0, 1) for _ in range(4)]
    d = sqrt(sumprod(v, v))
    return tuple(x / d for x in v)


def generate(seed, split):
    r = Random(seed)
    axis, mix = unit(r), unit(r)
    r = Random(10000 * seed + split)
    test = split == 3
    groups = {s: [] for s in SUITES}

    def bit():
        return r.choice((-1, 1))

    def noise():
        return tuple(r.gauss(0, 1) for _ in axis)

    for suite in (SUITES if test else "C" if split == 1 else "ABC"):
        for i in range(72 if suite == "C" else 64):
            records = []
            query = noise()
            t = sign(sumprod(mix, query) + r.gauss(0, .35))
            names = r.sample(range(26), 26)
            first, last = names[:2]
            tag, label, route, k, kind = ASK, t, 1, 0, suite

            def push(a, b, op, cue=EMPTY, edge=0):
                records.append(((a, b, op), cue, edge))

            if suite == "A":
                query, t = EMPTY, 0
                family = i % 4
                if family < 2:
                    tag = (ADD, LOOP)[family]
                    kind = ("sum", "loop")[family]
                    k = r.randint(4, 12) if test else r.randint(3, 5)
                    path = names[:k+1]
                    last = path[-1] if tag == ADD else first
                    total = 0
                    for a, b in zip(path, path[1:]):
                        if tag == ADD:
                            d = r.randrange(5)
                            total += d
                            push(a, b, PLUS + d)
                        else:
                            e = bit()
                            route *= e
                            push(a, b, POS if e > 0 else NEG)
                    if tag == ADD:
                        label = 1 if total % 5 in (1, 4) else -1
                    else:
                        e = bit()
                        push(path[-1], first, POS if e > 0 else NEG)
                        label = e * route
                else:
                    tag, k = BIND, 3
                    chains = (4, 8)[family-2] if test else 2
                    kind = ("bind2", "bind4")[family-2]
                    last = first
                    for j in range(chains):
                        a, b, c = names[3*j:3*j+3]
                        push(a, b, LINK)
                        push(b, c, LINK)
                        v = bit()
                        push(c, c, ONE if v > 0 else ZERO)
                        if j == 0:
                            label = v
            elif suite == "B":
                for _ in range(2 * r.randint(4, 12)):
                    a, b = r.sample(names, 2)
                    push(a, b, r.choice((WORD0, WORD1, 31, 45, 46, 47)), noise())
            elif suite == "C":
                k = 4 + i % 9 if test else 4 + i % 3
                last = names[k]
                for j in (0, k+1):
                    path = names[j:j+k+1]
                    for a, b in zip(path, path[1:]):
                        e = bit()
                        cue = tuple(e*x + r.gauss(0, .41) for x in axis)
                        push(a, b, SOFT, cue, e)
                        if not j:
                            route *= e
                label = t * route
            else:
                k = 4 + i % 9
                last = names[k]
                kind = ("parallel", "triangle", "partial", "remote")[i % 4]
                path = names[:k+1]
                for j, (a, b) in enumerate(zip(path, path[1:])):
                    e = bit()
                    if j == 0:
                        start = e
                    if j == 1:
                        pair = e * start
                    op = OPEN if j == k-1 and kind == "partial" else POS if e > 0 else NEG
                    push(a, b, op)
                if kind == "parallel":
                    push(first, names[1], NEG if start > 0 else POS)
                elif kind == "triangle":
                    push(first, names[2], NEG if pair > 0 else POS)
                elif kind == "remote":
                    a, b, c = names[-3:]
                    push(a, b, NEG)
                    push(b, c, NEG)
                    push(c, a, NEG)
            r.shuffle(records)
            raw = bytes((first, last, tag)) + b"".join(bytes(z[0]) for z in records)
            cues = (query,) + tuple(z[1] for z in records)
            edges = tuple(z[2] for z in records)
            groups[suite].append(Trial(Packet(raw, cues), label, t, edges, route, kind, k))
    return groups
