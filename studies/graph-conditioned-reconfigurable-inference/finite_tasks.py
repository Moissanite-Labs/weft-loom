"""The input generator never serialises a solution tree as a task feature."""
from itertools import permutations, product
from random import Random
from graph_interpreter import require


def token(symbol, rng):
    return symbol, rng.choice((-1, 1)), rng.choice((-1, 1))


def training(seed):
    rng = Random(seed)
    perm = rng.sample(range(4), 4)
    facts = dict(enumerate(perm))
    examples = []
    for a, b in product((-1, 1), repeat=2):
        for s in rng.sample(range(4), 4):
            examples.append((((s, a, b),), (perm[s],)))
    for s in rng.sample(list(range(4))*2, 8):
        examples.append(((token(s, rng), token(s, rng)), (perm[s],)*2))
    return facts, examples


def branching(labels):
    # A true internal join has nontrivial left and right subterms.
    if len(labels) < 3:
        return False
    p = max(i for i, k in enumerate(labels) if k == min(labels))
    return 0 < p < len(labels)-1 or branching(labels[:p]) or branching(labels[p+1:])


def composition(seed, facts):
    rng = Random(seed+10000)
    data = []
    for group, n in (("mixed", 2), ("chain", 4), ("branch", 6), ("decoy", 5)):
        for _ in range(16):
            while True:
                t = tuple(token(rng.randrange(4), rng) for _ in range(n))
                ks = [facts[z[0]] for z in t]
                if group == "chain":
                    t = tuple(sorted(t, key=lambda z: -facts[z[0]]))
                    ks.sort(reverse=True)
                if len(set(ks)) > 1 and (group != "branch" or branching(ks)):
                    break
            claims = ()
            if group == "decoy":
                claims = ((t[0][0], (ks[0]+1) % 4, False), (8, rng.randrange(4), False))
            data.append(dict(group=group, x=tuple(rng.randint(-12, 12) for _ in range(n+1)),
                             tokens=t, claims=claims))
    return data


def challenges(seed, facts):
    rng = Random(seed+20000)
    rows = []
    for erased in range(8):
        for a in rng.sample(range(-25, 25), 2):
            b = erased + 8*rng.randint(-3, 3) - a
            for sign in (-1, 1):
                rows.append(dict(group="cut", a=a, b=b, tokens=(),
                                 sensors=tuple(sign if i != erased else 0 for i in range(8))))
    inverse = {v: k for k, v in facts.items()}
    for c in (2, 3):
        for order in permutations((0, 1, c)):
            for mask in range(8):
                active = tuple(token(inverse[k], rng) for k in order
                               if mask & (1 << min(k, 2)))
                rows.append(dict(group="joint", x=(1, 0, 0, 0), tokens=active))
    return rows


def sequential(seed, facts):
    rng = Random(seed+30000)
    pairs = rng.sample(list(permutations(range(4), 2)), 4)
    stages = []
    for stage, pair in enumerate(pairs):
        probes = []
        for key in range(stage+1):
            for s in rng.sample(range(4), 4):
                probes.append(dict(group="stream", stage=stage, key=key,
                                   x=tuple(rng.randint(13, 48) for _ in range(4)),
                                   tokens=(token(s, rng),)))
        stages.append((pair, probes))
    require(len({(p["key"], p["x"]) for _, rows in stages for p in rows}) == 40,
            "repeated probe")
    return stages
