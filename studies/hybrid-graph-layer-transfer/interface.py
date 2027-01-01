"""Finite one-way protocols. Public randomness is independent of both inputs."""
from functools import lru_cache
from fractions import Fraction as F
from common import encode, require, rng, sigmoid


def reach(x, y, k):
    edges = [[] for _ in range(k+2)]
    for i in range(k):
        for value, root in ((x, k), (y, k+1)):
            if (value >> i) & 1:
                edges[root].append(i)
                edges[i].append(root)
    seen, stack = {k}, [k]
    while stack:
        u = stack.pop()
        for v in edges[u]:
            if v not in seen:
                seen.add(v)
                stack.append(v)
    return k+1 in seen


@lru_cache(None)
def truth_table(k, task):
    r = 1 << k
    def answer(x, y):
        if task == 'equality':
            return x == y
        if task == 'disjointness':
            return (x & y) == 0
        return reach(x, y, k)
    table = [bytes(answer(x,y) for y in range(r)) for x in range(r)]
    cols = [x if task == 'equality' else r-1-x for x in range(r)]
    b = task != 'fan_connectivity'
    require(len(set(table)) == r and all(table[i][cols[i]] == b for i in range(r)) and
            all(table[i][cols[j]] != b or table[j][cols[i]] != b
                for i in range(r) for j in range(i)), 'rows or fooling set')
    return table


def fit_bits(seed):
    stream = rng(seed, 'bits')
    data = [stream.choice((-2,-1,1,2)) for _ in range(256)]
    w, bias = stream.uniform(-1, 1), stream.uniform(-1, 1)
    for _ in range(4):
        for x in data:
            d = (int(x > 0)-sigmoid(w*x+bias))/10
            bias += d
            w += d*x
    codes = {x: int(sigmoid(w*x+bias) >= .5) for x in (-2,-1,1,2)}
    require(all(codes[x] == (x > 0) for x in codes), 'encoder')
    # A byte lookup applies the trained decision independently at each bit.
    lut = [sum(codes[(1+i%2)*(1 if x & (1 << i) else -1)] << i for i in range(8))
           for x in range(256)]
    def sender(x):
        return lut[x & 255] | (lut[(x >> 8) & 255] << 8) | (lut[x >> 16] << 16)
    return sender


def fingerprint(x, masks):
    return sum(((x & m).bit_count() & 1) << i for i, m in enumerate(masks))


def evaluate(table, messages, private):
    # Each row contributes two equally likely branches. Sum over every column.
    # Given a bucket of total branch mass t and one-mass h, the errors
    # in half-units are min(h,t-h) or 2*h*(t-h)/t for posterior sampling.
    r = len(table)
    buckets = {}
    for x, pair in enumerate(messages):
        for m in pair:
            buckets.setdefault(m, []).append(x)
    loss = F(0)
    witness = []
    for m, xs in buckets.items():
        t = len(xs)
        for y, bits in enumerate(zip(*(table[x] for x in xs))):
            h = sum(bits)
            if h == 0 or h == t:
                continue
            loss += F(2*h*(t-h), t) if private else min(h, t-h)
            if not witness:
                wrong = int(h*2 <= t)
                witness = [xs[bits.index(wrong)], y, m, h, t]
    return loss/(2*r*r), witness


def interfaces(seed, spec, tables):
    sender = fit_bits(seed)
    for k in spec['k']:
        r = 1 << k
        stream = rng(seed, k, 'rank')
        rank = list(range(r))
        stream.shuffle(rank)
        masks = [stream.getrandbits(k) for _ in range(3)]
        sent = [sender(x) for x in range(r)]
        transcripts = [format(x, '0%db' % k) for x in sent]
        require(len(set(transcripts)) == r and all(int(t, 2) == x for x, t in enumerate(transcripts)),
                'sender transcripts')
        for task in spec['tasks']:
            table = truth_table(k, task)
            cases = [(m, kind) for m in (1, r//2, r-1, r) for kind in ('deterministic', 'private')]
            if k == 7:
                cases.append((8, 'public_xor'))
            for m, kind in cases:
                messages = []
                for x in sent:
                    i = rank[x] if m < r else x
                    first, second = i % m, i % m
                    if kind == 'private' and i >= m:
                        second = (first+1) % m
                    if kind == 'public_xor':
                        first = second = fingerprint(x, masks)
                    messages.append((first, second))
                loss, witness = evaluate(table, messages, kind == 'private')
                require((loss == 0) == (m == r) and bool(witness) == bool(loss), 'cliff')
                tables['interface'].append(dict(seed=seed, k=k, task=task, kind=kind, M=m,
                    bits=(m-1).bit_length(), pairs=r*r, rows=len(set(table)), transcripts=len(set(transcripts)),
                    error=loss, accuracy=1-loss, failure=encode(witness), branches=encode(messages),
                    masks=encode(masks) if kind == 'public_xor' else ''))
    stress(seed, sender, tables)


def stress(seed, sender, tables):
    stream = rng(seed, 'stress')
    k, count = 24, 4096
    widths = (7, 10)
    losses = {(b, t, case): 0 for b in widths for t, cases in
              [('equality', ('equal','unequal')), ('disjointness', ('apart','one')),
               ('fan_connectivity', ('apart','one'))] for case in cases}
    for _ in range(count):
        x = stream.getrandbits(k)
        z = x ^ stream.randrange(1, 1 << k)
        masks = [stream.getrandbits(k) for _ in range(10)]
        same = [stream.getrandbits(k) for _ in range(10)]
        sent = sender(x)
        require(sent == x and sent != z, 'full equality')
        for b in widths:
            losses[b,'equality','unequal'] += fingerprint(sent, masks[:b]) == fingerprint(z, masks[:b])
            losses[b,'equality','equal'] += fingerprint(sent, same[:b]) != fingerprint(x, same[:b])
        for case in ('apart','one'):
            a = stream.getrandbits(k)
            c = stream.getrandbits(k) & ~a
            if case == 'one':
                bit = 1 << stream.randrange(k)
                a |= bit
                c |= bit
            cols = stream.sample(range(k), 10)
            full = sender(a)
            require(full == a and bool(full & c) == (case == 'one') == reach(a, c, k), 'fan')
            for b in widths:
                msg = sum(((full >> j) & 1) << i for i, j in enumerate(cols[:b]))
                local = sum(((c >> j) & 1) << i for i, j in enumerate(cols[:b]))
                for task in ('disjointness','fan_connectivity'):
                    losses[b,task,case] += bool(msg & local) != (case == 'one')
    for (b, task, case), errors in losses.items():
        eq = task == 'equality'
        delta = F(1, 100 if b == 7 else 1000)
        theory = F(1, 2**b) if case == 'unequal' else F(k-b, k) if case == 'one' else F(0)
        require(theory or errors == 0, 'one-sided error')
        tables['stress'].append(dict(seed=seed, task=task, case=case, k=k, method='xor' if eq else 'subset',
            bits=b, delta=delta, public_masks_bits=k*b if eq else '', shared_columns=0 if eq else b,
            trials=count, exact_errors=0, errors=errors, rate=F(errors,count), law=theory))
