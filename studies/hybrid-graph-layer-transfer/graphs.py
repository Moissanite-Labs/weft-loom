"""Ordered graph products, fractional cycle packing and probabilistic recovery."""
from collections import deque
from fractions import Fraction as F
from functools import lru_cache
from itertools import combinations, permutations, product
from math import prod
from common import Group, encode, require, rng, sigmoid


@lru_cache(None)
def topology(shape):
    n = int(shape[1])
    edges = [(a, b) for a, b in combinations(range(n), 2)
             if shape[0] == 'K' or b-a in (1, n-1)]
    index = {pair: i for i, pair in enumerate(edges)}
    adj = [[] for _ in range(n)]
    for i, (a, b) in enumerate(edges):
        adj[a].append((b, i))
        adj[b].append((a, i))
    cycles = []
    for size in range(3, n+1):
        for path in permutations(range(n), size):
            if min(path) != path[0] or path[1] > path[-1]:
                continue
            walk = path+(path[0],)
            pairs = [tuple(sorted(pair)) for pair in zip(walk, walk[1:])]
            if all(pair in index for pair in pairs):
                cycles.append((walk, tuple(index[pair] for pair in pairs)))
    return edges, adj, cycles


def audit(g, adj, lab):
    phi = [None]*len(adj)
    phi[0] = 0
    paths = [[0]]+[None]*(len(adj)-1)
    todo = deque([0])
    while todo:
        a = todo.popleft()
        for b, i in adj[a]:
            step = lab[i] if a < b else g.inv[lab[i]]
            h = g.mul[phi[a]][step]
            if phi[b] is None:
                paths[b] = paths[a]+[b]
                phi[b] = h
                todo.append(b)
            elif h != phi[b]:
                x, y = paths[a], paths[b]
                j = 0
                while j < min(len(x), len(y))-1 and x[j+1] == y[j+1]:
                    j += 1
                return None, tuple(x[j:]+y[j:][::-1])
    return phi, ()


def frustrated(g, cycles, lab):
    bad = []
    for i, (walk, edge_ids) in enumerate(cycles):
        h = 0
        for a, b, e in zip(walk, walk[1:], edge_ids):
            h = g.mul[h][lab[e] if a < b else g.inv[lab[e]]]
        if h:
            bad.append(i)
    return bad


@lru_cache(None)
def packing(shape, bad):
    edges, _, cycles = topology(shape)
    used, greedy = set(), []
    for i in bad:
        if used.isdisjoint(cycles[i][1]):
            greedy.append(i)
            used.update(cycles[i][1])
    # Primal max 1'y, A y <= 1. Include slacks to recover a dual cover.
    m, n = len(edges), len(bad)
    basis = list(range(n, n+m))
    tab = [[F(e in cycles[j][1]) for j in bad]+[F(e == i) for i in range(m)]+[F(1)]
           for e in range(m)]
    tab.append([F(-1)]*n+[F(0)]*(m+1))
    while True:
        col = next((j for j, x in enumerate(tab[-1][:-1]) if x < 0), None)
        if col is None:
            break
        # Bland's rule for both entering and leaving variables.
        _, _, row = min((r[-1]/r[col], basis[i], i)
                        for i, r in enumerate(tab[:-1]) if r[col] > 0)
        pivot = tab[row][col]
        tab[row] = [x/pivot for x in tab[row]]
        for i, r in enumerate(tab):
            if i != row and r[col]:
                tab[i] = [a-r[col]*b for a, b in zip(r, tab[row])]
        basis[row] = col
    value = tab[-1][-1]
    y = {bad[c]: tab[i][-1] for i, c in enumerate(basis) if c < n and tab[i][-1]}
    z = tab[-1][n:-1]
    require(sum(y.values()) == sum(z) == value and min(z+list(y.values())) >= 0 and
            all(sum(w for j, w in y.items() if e in cycles[j][1]) <= 1 for e in range(m)) and
            all(sum(z[e] for e in cycles[i][1]) >= 1 for i in bad), 'LP certificate')
    return greedy, value, [[i, str(w)] for i, w in sorted(y.items())], list(map(str, z))


def bp(g, edges, adj, lab, conf):
    # m[a,b] is a law on vertex b in the absence of feedback from b.
    q, S = g.q, g.states
    messages = {(a, b): [1/q]*q for a, links in enumerate(adj) for b, i in links}

    def belief(a, exclude=None):
        if a == 0:
            return [1]+[0]*(q-1)
        vals = [prod(messages[b, a][s] for b, i in adj[a] if b != exclude) for s in S]
        total = sum(vals)
        return [v/total for v in vals]

    for _ in range(6):
        new = {}
        for a, links in enumerate(adj):
            for b, i in links:
                prev = belief(a, b)
                w = lab[i] if a < b else g.inv[lab[i]]
                c = conf[i]/20
                err = (1-c)/(q-1)
                new[a, b] = [err+(c-err)*prev[g.mul[t][g.inv[w]]] for t in S]
        messages = new
    marg = [belief(a) for a in range(len(adj))]
    disagreement = [1-sum(marg[a][s]*marg[b][g.mul[s][w]] for s in S)
                    for (a, b), w in zip(edges, lab)]
    features = [1, sum(disagreement)/len(edges), max(disagreement),
                sum(1-max(row) for row in marg)/len(adj)]
    return features, [max(S, key=row.__getitem__) for row in marg]


def generate(g, shape, mode, stream):
    edges, adj, _ = topology(shape)
    phi = [0]+[stream.randrange(g.q) for _ in adj[1:]]
    lab = [g.rel[phi[a]][phi[b]] for a, b in edges]
    conf = [19]*len(edges)
    if mode == 'single':
        i = stream.randrange(len(edges))
        lab[i] = g.wrong(lab[i], stream)
    if mode == 'random':
        lab = [stream.randrange(g.q) for _ in edges]
    if mode == 'odd':
        lab = [1]*len(edges)
    if mode == 'noisy':
        for i in range(len(edges)):
            conf[i] = stream.choice((12, 19))
            if stream.randrange(20) >= conf[i]:
                lab[i] = g.wrong(lab[i], stream)
    return phi, lab, conf


CLEAN = ('consistent', 'single', 'random')


def train(seed, g, shapes):
    stream = rng(seed, g.name, 'train')
    data = []
    for shape in shapes:
        edges, adj, _ = topology(shape)
        for mode in CLEAN:
            for _ in range(12):
                _, lab, conf = generate(g, shape, mode, stream)
                feat, _ = bp(g, edges, adj, lab, conf)
                data.append((feat, int(audit(g, adj, lab)[0] is None)))
    w = [0.0]*4
    for _ in range(24):
        stream.shuffle(data)
        for feat, y in data:
            d = (y-sigmoid(sum(a*b for a, b in zip(feat, w))))/10
            w = [b+d*a for a, b in zip(feat, w)]
    return w


@lru_cache(None)
def assignments(name, shape):
    g = Group(name)
    edges, adj, _ = topology(shape)
    return [(p, tuple(g.rel[p[a]][p[b]] for a, b in edges))
            for tail in product(g.states, repeat=len(adj)-1) for p in [(0,)+tail]]


def oracle(g, shape, lab, conf, noisy):
    items = assignments(g.name, shape)
    minimum = len(lab)+1
    counts = [[0]*g.q for _ in topology(shape)[1]]
    for p, pred in items:
        cost = sum(x != y for x, y in zip(pred, lab))
        if cost < minimum:
            minimum, best = cost, p
        if noisy:
            mass = prod(c*(g.q-1) if x == y else 20-c for c, x, y in zip(conf, pred, lab))
            for row, label in zip(counts, p):
                row[label] += mass
    return minimum, best, [max(g.states, key=row.__getitem__) for row in counts] if noisy else []


def graphs(seed, spec, tables):
    for name in spec['groups']:
        g = Group(name)
        weights = train(seed, g, spec['shapes'])
        for shape in spec['shapes']:
            edges, adj, cycles = topology(shape)
            modes = CLEAN+('noisy',)
            if name == 'Z2' and shape[0] == 'K':
                modes += ('odd',)
            for mode in modes:
                stream = rng(seed, name, shape, mode, 'test')
                for trial in range({'odd': 1, 'noisy': 8}.get(mode, 6)):
                    phi, lab, conf = generate(g, shape, mode, stream)
                    features, pred = bp(g, edges, adj, lab, conf)
                    score = sigmoid(sum(a*b for a, b in zip(features, weights)))
                    pot, walk = audit(g, adj, lab)
                    bad = frustrated(g, cycles, lab)
                    greedy, val, primal, dual = packing(shape, tuple(bad))
                    noisy = mode == 'noisy'
                    cost, best, post = oracle(g, shape, lab, conf, noisy)
                    require((pot is None) == bool(bad) == bool(cost) == bool(greedy)
                            and len(greedy) <= val <= cost, 'graph verdict')
                    if walk:
                        ids = [edges.index(tuple(sorted(pair))) for pair in zip(walk, walk[1:])]
                        require(len(ids) <= len(adj) and walk[0] == walk[-1] and
                                frustrated(g, [(walk, ids)], lab), 'invalid cycle')
                    else:
                        require(all(g.rel[pot[a]][pot[b]] == w for (a,b), w in zip(edges, lab)),
                                'invalid potential')
                    if mode == 'single' and shape == 'C6':
                        require(len(walk) == 7, 'tight length')
                    if mode == 'odd':
                        require((len(greedy), val, cost) == {'K4': (1, 2, 2), 'K5': (2, F(10,3), 4)}[shape],
                                'odd clique')
                    size = len(adj)-1
                    def hits(vec):
                        return sum(a == b for a, b in zip(vec[1:], phi[1:])) if vec else 0
                    tables['graphs'].append(dict(seed=seed, group=name, shape=shape, mode=mode, trial=trial,
                        labels=encode(lab), confidence_over20=encode(conf), truth=encode(phi) if noisy else '',
                        soft_score=format(score, '.17g'), soft_bad=int(score >= .5), bp=encode(pred),
                        audit_bad=int(pot is None), potential=encode(pot), walk=encode(walk), bad=encode(bad),
                        greedy_ids=encode(greedy), greedy=len(greedy), lp=val, weights=encode(primal),
                        cover=encode(dual), minimum=cost, optimizer=encode(best), posterior=encode(post),
                        queries=size if noisy else 0, covered=size if noisy and pot else 0,
                        bp_hits=hits(pred) if noisy else '', hard_hits=hits(pot) if noisy else '',
                        fallback=(hits(pot) if pot else F(size,g.q)) if noisy else '',
                        posterior_hits=hits(post) if noisy else ''))
