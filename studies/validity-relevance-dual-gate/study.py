"""Synthetic packets, signed solver and fitted arms. Inputs and supervision are distinct types."""
from dataclasses import dataclass, replace
from hashlib import sha256
import json
import math
from pathlib import Path
from random import Random
import struct

ROOT = Path(__file__).resolve().parent
ARMS = ('dense', 'valid', 'bound', 'dual', 'soft', 'oracle', 'joint')
PANELS = ('arithmetic', 'total')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(data):
    return sha256(data).hexdigest()


def registration():
    raw = (ROOT / 'PREREGISTRATION.json').read_bytes()
    require(digest(raw) == (ROOT / 'PREREGISTRATION.sha256').read_text().split()[0]
            == '4e28bcb1b8929c81b745b878f5b224e2ca8b78ef7c5b4bb681e941e4a7154b1a',
            'Registration mismatch')
    return json.loads(raw)


def dump(name, data):
    (ROOT / name).write_text(json.dumps(data, sort_keys=True, indent=2, allow_nan=False) + '\n')


def packed(seq):
    return struct.pack('<' + 'd' * len(seq), *seq)


def sign(x):
    return 1 if x >= 0 else -1


def dot(a, b):
    return sum(x*y for x, y in zip(a, b, strict=True))


def unit(a):
    norm = math.sqrt(dot(a, a))
    return tuple(x/norm for x in a)


def normal(r):
    return tuple(r.gauss(0, 1) for _ in range(4))


def stream(seed, name):
    return Random(f'signed-graph/{seed}/{name}')


def directions(seed):
    r = stream(seed, 'direction')
    return unit(normal(r)), unit(normal(r))


@dataclass(frozen=True)
class Packet:
    x: tuple
    edges: tuple  # (left, right, signed literal or 4-vector). None means truncated.
    declared: tuple
    request: tuple
    marker: int
    exact: bool = False


@dataclass(frozen=True)
class Example:
    packet: Packet
    y: int
    relevant: bool
    bit: int
    signs: tuple
    route: tuple
    kind: str
    depth: int


def marker(r, relevant):
    k = r.randint(1, 3)
    flip = r.random() < (0, .10, .05, .01)[k]
    return k if relevant != flip else -k


def sample(r, dirs, kind, depth, cue):
    u, w = dirs
    x = normal(r)
    bit = sign(dot(w, x) + r.gauss(0, .35))
    if kind == 'noise':
        return Example(Packet(x, (), (), (), cue), bit, False, bit, (), (), kind, 0)
    names = r.sample(range(64), 2*(depth+1)+5)
    paths = (names[:depth+1], names[depth+1:2*(depth+1)])
    chosen = r.randrange(2)
    path = paths[chosen]
    declared = (path[0], path[-1])
    request = declared
    records = []
    exact = kind == 'exact'
    noisy = kind in ('composition', 'homonym')
    for j, chain in enumerate(paths):
        p = 1
        for a, b in zip(chain, chain[1:]):
            e = r.choice((-1, 1))
            p *= e
            if b == chain[2]:
                chord = p
            z = tuple(e*s + r.gauss(0, .41) for s in u) if noisy else e
            records.append(((a, b, z), e, j == chosen))
        if exact:
            records.append(((chain[0], chain[2], chord), chord, False))
    if kind == 'parallel':
        (a, b, e), _, _ = records[0]
        records.append(((a, b, -e), -e, False))
    if kind == 'cycle':
        a, b, c = names[-3:]
        for i, j in ((a, b), (b, c), (c, a)):
            records.append(((i, j, -1), -1, False))
    if kind in ('gap', 'truncated'):
        index = chosen*depth + r.randrange(depth)
        (a, b, _), _, _ = records.pop(index)
        if kind == 'truncated':
            records.append(((a, b, None), 0, False))
    if kind == 'disjoint':
        request = tuple(names[-2:])
    if kind == 'split':
        request = (path[0], paths[1-chosen][-1])
    r.shuffle(records)
    edges, signs, flags = zip(*records, strict=True)
    route = tuple(i for i, f in enumerate(flags) if f)
    parity = math.prod(signs[i] for i in route)
    pkt = Packet(x, edges, declared, request, cue, exact)
    y = parity if exact else bit * parity if kind == 'composition' else bit
    return Example(pkt, y, exact or kind == 'composition', bit, signs, route, kind, depth)


def twin(r, item, silent):
    pkt = replace(item.packet, marker=0 if silent else marker(r, False))
    return replace(item, packet=pkt, y=item.bit, relevant=False, kind='homonym')


def suites(seed, training=False):
    r = stream(seed, 'train' if training else 'test')
    dirs = directions(seed)
    depths = list(range(4, 7 if training else 13))
    order = depths * (72 // len(depths))
    r.shuffle(order)
    a = [sample(r, dirs, 'exact', r.choice(depths), 3) for _ in range(64)]
    b = [sample(r, dirs, 'noise', 0, -3) for _ in range(64)]
    c = [sample(r, dirs, 'composition', d, 0 if j < 32 else marker(r, True))
         for j, d in enumerate(order)]
    attacks = ('parallel', 'cycle', 'truncated', 'gap', 'disjoint', 'disjoint', 'split', 'split')
    decoys = [sample(r, dirs, kind, r.choice(depths), marker(r, True))
              for kind in attacks for _ in range(8)]
    hom = [twin(r, item, j < 32) for j, item in enumerate(c[:64])]
    return dict(A=a, B=b, C=c, D12=decoys, D3=hom)


def calibration(seed):
    r, dirs = stream(seed, 'calibration'), directions(seed)
    return [sample(r, dirs, 'composition' if rel else 'homonym', r.randint(4, 6),
                   0 if j < 64 else marker(r, rel))
            for rel in (True, False) for j in range(224)]


def flatten(groups):
    return [item for group in groups.values() for item in group]


@dataclass(frozen=True)
class Route:
    valid: bool
    bound: bool
    value: int
    reason: str
    events: int


def solve(edges, declared, request, bind=True):
    """Propagate signed potentials over ALL components. Count discrete events by branch."""
    work = 1
    if not declared:
        return Route(False, False, 1, 'absent', work)
    adj = {}
    for a, b, e in edges:
        work += 2  # scan and literal check
        if e not in (-1, 1):
            return Route(False, False, 1, 'malformed', work)
        adj.setdefault(a, []).append((b, e))
        adj.setdefault(b, []).append((a, e))
        work += 4  # two bucket accesses and two insertions
    pot, root = {}, {}
    ok = True
    for k in adj:
        work += 2  # scan and discovered test
        if k in pot:
            continue
        root[k], pot[k], stack = k, 1, [k]
        work += 3
        while stack:
            a = stack.pop()
            work += 3  # pop, neighbour and potential reads
            pa = pot[a]
            for b, e in adj[a]:
                work += 3  # scan, sign composition, discovered test
                v = pa * e
                if b in pot:
                    work += 2  # read and compare
                    if pot[b] != v:
                        ok = False
                else:
                    root[b], pot[b] = k, v
                    stack.append(b)
                    work += 3
    a, b = declared
    connected = root.get(a, a) == root.get(b, b)
    work += 3
    value = 1
    if connected:
        value = pot.get(a, 1)*pot.get(b, 1)
        work += 3
    bound = False
    if bind:
        # Endpoint identity plus a witnessed component shared with the advertised path.
        s, t = request
        bound = (s == a) & (t == b) & (root.get(s, s) == root.get(t, t))
        work += 7
    reason = 'conflict' if not ok else 'ok' if connected else 'unreachable'
    return Route(ok and connected, bound, value, reason, work+1)


def decode(pkt, u):
    return tuple((a, b, sign(dot(u, z)) if isinstance(z, tuple) else z)
                 for a, b, z in pkt.edges)


def pretrain(train):
    def mean(rows):
        return unit([sum(y*x[i] for x, y in rows) for i in range(4)])
    w = mean([(s.packet.x, s.bit) for s in train['B']])
    u = mean([(z, e) for s in train['C']
              for (_, _, z), e in zip(s.packet.edges, s.signs, strict=True)])
    return w + u


def calibrate(rows, corrupt=None):
    bins = [[1, 1] for _ in range(7)]
    for i, s in enumerate(rows):
        label = s.relevant ^ (corrupt is not None and corrupt[i])
        bins[s.packet.marker+3][int(label)] += 1
    return tuple(a/(a+b) for b, a in bins)


def sigmoid(x):
    return 1/(1 + math.exp(-x))


def features(pkt, route):
    z = pkt.marker / 3
    return (1., int(route.valid), int(route.bound), int(pkt.exact), z, z*z*z, abs(z))


def linear_solve(h, g):
    # Ridge makes the curvature positive definite.
    rows = [list(r) + [v] for r, v in zip(h, g, strict=True)]
    for i in range(len(g)):
        p = rows[i][i]
        require(p > 0., 'curvature')
        rows[i] = [v/p for v in rows[i]]
        for j, row in enumerate(rows):
            if i != j:
                rows[j] = [v-row[i]*u for v, u in zip(row, rows[i], strict=True)]
    return tuple(row[-1] for row in rows)


def soft_fit(bank, data):
    obs = []
    for s in data:
        pkt = s.packet
        route = solve(decode(pkt, bank[4:]), pkt.declared, pkt.request)
        obs.append((features(pkt, route), s.relevant))
    weights = (0.,)*7
    for _ in range(15):
        h = [[.1*int(i == j) for i in range(7)] for j in range(7)]
        g = [-.1*v for v in weights]
        for f, label in obs:
            p = sigmoid(dot(weights, f))
            for i, a in enumerate(f):
                g[i] += (label-p)*a
                for j, b in enumerate(f):
                    h[i][j] += p*(1-p)*a*b
        step = linear_solve(h, g)
        weights = tuple(v+d for v, d in zip(weights, step, strict=True))
    return weights


def joint_loss(weights, s):
    """Loss and full gradients through the product on the structurally selected route."""
    pkt = s.packet
    grad = [0.]*15
    if pkt.exact:
        return 0., grad
    q = math.tanh(2*dot(weights[:4], pkt.x))
    eligible = bool(pkt.edges) and isinstance(pkt.edges[0][2], tuple)
    # In this grammar only eligible training packets have vector edges.
    # Check eligibility from the solver in joint_fit before caching the unique path.
    j = 11 + pkt.marker
    p = sigmoid(weights[j]) if eligible else 0.
    loss = .5*(q-s.bit)**2
    route_value = 1.
    if eligible:
        zs = [z for _, _, z in pkt.edges]
        edges = [math.tanh(6*dot(weights[4:8], z)) for z in zs]
        route_value = math.prod(edges[i] for i in s.route)
        loss += sum((v-y)**2 for v, y in zip(edges, s.signs, strict=True))/len(edges)
        loss += .5*(p-s.relevant)**2
    factor = 1 + p*(route_value-1)
    err = q*factor - s.y
    loss += .5*err*err
    for i, x in enumerate(pkt.x):
        grad[i] = (err*factor + q-s.bit)*2*(1-q*q)*x
    if eligible:
        grad[j] = (err*q*(route_value-1) + p-s.relevant)*p*(1-p)
        for i, (v, z, y) in enumerate(zip(edges, zs, s.signs, strict=True)):
            d = 2*(v-y)/len(edges)
            if i in s.route:
                d += err*q*p*math.prod(edges[k] for k in s.route if k != i)
            for k, a in enumerate(z):
                grad[k+4] += d*6*(1-v*v)*a
    return loss, grad


def joint_fit(seed, bank, rows):
    r = stream(seed, 'joint')
    for s in rows:
        pkt = s.packet
        if pkt.exact:
            continue
        route = solve(decode(pkt, bank[4:]), pkt.declared, pkt.request)
        require((route.bound and route.valid) == (s.kind in ('composition', 'homonym')),
                'training route cache')
        if route.valid and route.bound:
            on_path = {pkt.declared[0]}
            for _ in range(s.depth):
                for a, b, _ in pkt.edges:
                    if a in on_path:
                        on_path.add(b)
            require(s.route == tuple(i for i, (a, _, _) in enumerate(pkt.edges) if a in on_path),
                    'path membership')
    w = list(bank) + [0.]*7
    rows = list(rows)
    for _ in range(12):
        r.shuffle(rows)
        for start in range(0, len(rows), 16):
            batch = rows[start:start+16]
            gs = [joint_loss(w, s)[1] for s in batch]
            w = [v-.04*sum(g)/len(batch) for v, g in zip(w, zip(*gs, strict=True), strict=True)]
    return tuple(w[:8])


def fit(seed):
    training, val = suites(seed, True), calibration(seed)
    rows = flatten(training)
    bank = pretrain(training)
    initial = digest(packed(bank))
    prob = calibrate(val)
    soft = soft_fit(bank, rows + val)
    updated = joint_fit(seed, bank, rows)
    require(updated != bank, 'joint did not move')
    arms = {name: (updated if name == 'joint' else bank) +
            (soft if name == 'soft' else prob) for name in ARMS}
    for name, w in arms.items():
        require(len(w) == 15 and len(packed(w)) == 120 and all(map(math.isfinite, w)),
                'budget')
        if name != 'joint':
            require(digest(packed(w[:8])) == initial, 'frozen mutation')
    seen = {s.packet.x for s in rows + val}
    require({s.packet.x for s in rows}.isdisjoint({s.packet.x for s in val}), 'calibration leak')
    return arms, initial, seen, val


def series_table():
    coeff = [1.]
    for k in range(1, 4097):
        coeff.append(coeff[-1]*(2*k-1)/(2*k))
    return tuple(coeff)


SERIES = series_table()


def sharpen(q, degree):
    """Truncated q/|q| series on clipped q/4. Charge one fused multiply-add per extra degree."""
    x = min(1., max(-1., q*.25))
    z = math.fma(-x, x, 1.)
    acc = SERIES[degree]
    for k in range(degree-1, -1, -1):
        acc = math.fma(z, acc, SERIES[k])
    return x*acc


@dataclass(frozen=True)
class Prediction:
    score: float
    fallback: float
    write: int
    route: Route | None
    probability: float
    arithmetic: int
    logic: int
    degree: int
    edge_hits_input: tuple


def infer(arm, weights, pkt, panel, truth=None):
    require((truth is not None) == (arm == 'oracle'), 'oracle access')
    w, u, adapter = weights[:4], weights[4:8], weights[8:]
    q = dot(w, pkt.x)
    edges = decode(pkt, u)
    n = len(edges)
    m = sum(isinstance(z, tuple) for _, _, z in pkt.edges)
    # Every arm exposes the query and local edge head. Literal records bypass the edge dot.
    base = 7*(1+m)
    logic = n+m+3  # type tests, edge signs, two clips and final sign
    route = None
    if arm != 'dense':
        route = solve(edges, pkt.declared, pkt.request, arm not in ('valid', 'oracle'))
        logic += route.events
    # q/4, fused 1-x*x, final x*series, complement, attenuation
    arithmetic = base+5
    if arm == 'soft':
        p = sigmoid(dot(adapter, features(pkt, route)))
        arithmetic += 4+13+3+2  # features, dot, exp/add/reciprocal, weighted branch and sum
        logic += 2  # exact mode mux and composition sign
        write = -1
    else:
        p = adapter[pkt.marker+3]
        logic += 1  # table read
        if arm == 'dense':
            write = 0
        elif arm == 'valid':
            write = int(route.valid)
            logic += 3  # mode mux, composition sign, final mux
        elif arm == 'bound':
            write = int(route.valid & route.bound)
            logic += 4
        elif arm == 'oracle':
            write = int(route.valid & truth)
            logic += 5  # also read switch
        else:
            write = int(route.valid & route.bound & (pkt.exact | (p >= .5)))
            logic += 7
    target = base+40
    if panel == 'total':
        target += 40*n+96
    degree = target-arithmetic-(logic if panel == 'total' else 0)
    require(0 <= degree < len(SERIES), 'schedule overrun')
    margin = sharpen(q, degree)
    fallback = (1-p)*margin
    score = fallback
    if route is not None:
        branch = route.value if pkt.exact else (margin if route.value == 1 else -margin)
        if arm == 'soft':
            score = fallback + p*branch
        elif write:
            score = branch
    arithmetic += degree
    require(arithmetic + (logic if panel == 'total' else 0) == target, 'work budget')
    return Prediction(score, fallback, write, route, p, arithmetic, logic, degree, edges)


def predict(arm, weights, s, panel):
    return infer(arm, weights, s.packet, panel, s.relevant if arm == 'oracle' else None)
