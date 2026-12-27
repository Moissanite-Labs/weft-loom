"""Paired checkpoint experiments. Output is deterministic and independent of elapsed host time."""
import bisect
import csv
import hashlib
import json
import math
import random
import statistics
import struct
import sys
from fractions import Fraction
from functools import cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def registration():
    content = (ROOT / 'PREREGISTRATION.json').read_bytes()
    digest = hashlib.sha256(content).hexdigest()
    require(digest == '227e3d4d4a77846bab7b2d0f530e8bb535a274128c2a241e9833dc241ae04ef3'
            and (ROOT / 'PREREGISTRATION.sha256').read_text().split() ==
            [digest, 'PREREGISTRATION.json'], 'registration mismatch')
    return json.loads(content)


PLAN = registration()
SEEDS = PLAN['seeds']
GRID = PLAN['activation']


def write(dest, name, rows):
    require(rows and all(r.keys() == rows[0].keys() for r in rows), name)
    with (dest / (name + '.csv')).open('w', newline='', encoding='utf-8') as file:
        writer = csv.DictWriter(file, rows[0], lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


def ceildiv(n, d):
    return (n + d - 1) // d


def root(n):
    return 1 + math.isqrt(n - 1)


def erasures(n, s):
    return max(0, ceildiv(n, 1 << (s - 2)) - 2)


@cache
def split(n, s):
    """Exact clean cost and smallest minimizing cut. Only feasible subproblems."""
    require(1 <= n <= 1 << (s - 1), ('split', n, s))
    if n == 1:
        return 1, 0
    cap = 1 << (s - 2)
    return min((split(m, s)[0] + split(m, s-1)[0] + split(n-m, s-1)[0], m)
               for m in range(max(1, n-cap), min(cap, n-1)+1))


@cache
def trace(n, s, half=False):
    """Unsigned indices toggle, in chronological order."""
    if n == 1:
        return (1,)
    m = n // 2 if half else split(n, s)[1]
    return (trace(m, s, half) + tuple(m+i for i in trace(n-m, s-1, half))
            + trace(m, s-1, half)[::-1])


def uniform_trace(n):
    width = 1 << ((n.bit_length()) // 2)
    wslots = width.bit_length()
    chunk = trace(width, wslots, True)
    path = tuple(i+j for j in range(0, n, width) for i in chunk)
    return n // width - 1 + wslots, path + path[:-len(chunk)][::-1]


@cache
def dirty_trace(n, s):
    """Negative indices explicitly discard unsupported states."""
    d = 1 << (s-2)
    first = n - erasures(n, s)*d
    moves = list(trace(first, s))
    for start in range(first, n, d):
        moves.extend(start+i for i in trace(d, s-1))
        moves.append(-start)
    return tuple(moves)


def toggle(states, base, step, op, slots):
    i = abs(op)
    if op < 0:
        require(i > 1 and i-1 not in states, 'supported deletion')
        del states[i]
        return 'erase', None
    prev = base if i == 1 else states[i-1]
    value = step(i, prev)
    if i in states:
        require(states.pop(i) == value, 'inconsistent uncompute')
        return 'clear', prev
    require(len(states) < slots, 'cap exceeded')
    states[i] = value
    return 'put', prev


@cache
def binomial(n, s):
    t = 0
    while math.comb(s+t, s) < n:
        t += 1
    return t, t*n - (math.comb(s+t, t-1) if t else 0)


@cache
def revolve_split(n, s):
    # Each left edge costs k extra forwards. The right child has one fewer start.
    if n == 1:
        return 0, 0
    if s == 1:
        return n*(n-1)//2, 0
    pair = min((k + revolve_split(k, s)[0] + revolve_split(n-k, s-1)[0], k)
               for k in range(1, n))
    require(pair[0] == binomial(n, s)[1], 'binomial formula')
    return pair


def oneway(n, s, policy):
    """Stream runs (saved start, number of forwards, save or turn, peak).
    Start zero is free. Each run ends by pinning its result or taking one adjoint.
    """
    def rec(base, size, free, width):
        if free == 1 or size == 1:
            for length in range(size, 0, -1):
                yield base, length, False, s-free+1
            return
        k = width if width and size > width else revolve_split(size, free)[1]
        yield base, k, True, s-free+1
        yield from rec(base+k, size-k, free-1, width)
        yield from rec(base, k, free, 0)
    if policy == 'naive':
        for size in range(n, 0, -1):
            yield 0, size, False, 1
    else:
        yield from rec(0, n, s, max(root(n), ceildiv(n, s)) if policy == 'uniform' else 0)


def half(x):
    return struct.unpack('e', struct.pack('e', x))[0]


def single(x):
    return struct.unpack('f', struct.pack('f', x))[0]


def chain(seed, n, coupling):
    rng = random.Random(seed)
    x = (rng.uniform(-1, 1), rng.uniform(-1, 1))
    weights = [None] + [(rng.uniform(-.18, .18), rng.uniform(-.18, .18))
                        for _ in range(n)]
    return tuple(map(half, x)) if coupling else x, weights


def forward(z, w, coupling):
    x, y = z
    a, b = w
    if coupling:
        u = half(x+a*y)
        return u, half(y+b*u)
    return x+a*max(0., y), y+b*max(0., x)


def inverse(z, w):
    u, v = z
    a, b = w
    y = half(v-b*u)
    return half(u-a*y), y


class Adjoint:
    """Analytic vector-Jacobian products, derivatives of rounding set to one."""
    def __init__(self, weights, coupling):
        self.w, self.coupling = weights, coupling
        self.left = len(weights)-1
        self.g = (1., -.75)
        self.params = []

    def turn(self, i, prev, out):
        require(self.left == i, 'reverse order')
        self.left -= 1
        x, y = prev
        a, b = self.w[i]
        p, q = self.g
        if self.coupling:
            u = out[0]
            r = p+b*q
            self.params.extend((r*y, q*u))
            self.g = (r, q+a*r)
        else:
            self.params.extend((p*max(0., y), q*max(0., x)))
            self.g = (p+(b*q if x > 0 else 0.), q+(a*p if y > 0 else 0.))

    def result(self):
        require(self.left == 0, 'incomplete adjoint')
        return self.params + list(self.g)


def tape(base, weights, coupling):
    states = [base]
    for w in weights[1:]:
        states.append(forward(states[-1], w, coupling))
    return states


def reference(states, weights, coupling):
    adj = Adjoint(weights, coupling)
    for i in range(len(weights)-1, 0, -1):
        adj.turn(i, states[i-1], states[i])
    return adj.result()


def relative(g, expected):
    return math.dist(g, expected)/math.hypot(*expected)


def ordinary(base, weights, coupling, slots, method):
    n = len(weights)-1
    adj = Adjoint(weights, coupling)
    saved = {0: base}
    calls = peak = 0
    for start, count, pin, live in oneway(n, slots, method):
        for key in list(saved):
            if key > start:
                del saved[key]
        require(len(saved) == live <= slots, 'live working state')
        peak = max(peak, live)
        z = saved[start]
        for i in range(start+1, start+count+1):
            prev, z = z, forward(z, weights[i], coupling)
        calls += count
        if pin:
            saved[start+count] = z
        else:
            adj.turn(start+count, prev, z)
    if method == 'revolve':
        require(calls-n == binomial(n, slots)[1], 'revolve execution')
    return adj.result(), calls, peak


def replay_path(base, weights, slots, path, clean):
    n = len(weights)-1
    states = {}
    adj = Adjoint(weights, True)
    peak = put = clear = erased = 0
    def step(i, z):
        return forward(z, weights[i], True)
    for back in range(1 + int(clean)):
        for i in reversed(path) if back else path:
            out = states.get(i)
            kind, prev = toggle(states, base, step, i, slots)
            peak = max(peak, len(states))
            put += kind == 'put'
            clear += kind == 'clear'
            erased += kind == 'erase'
            if back and kind == 'clear' and adj.left == i:
                adj.turn(i, prev, out)
        require(set(states) == (set() if back else {n}), 'unclean boundary')
    if clean:
        require(put == clear == len(path) and erased == 0, 'trace length')
        return adj.result(), peak, put, clear, erased
    require(erased == erasures(n, slots), 'wrong erasure count')
    return states[n], peak, put, clear, erased


def reconstruct(base, weights, resets, endpoint=None, oracle=None):
    """Stream one inverse segment at a time. Search may look up reference endpoints."""
    n = len(weights)-1
    adj = Adjoint(weights, True)
    extra = 0
    for j in range(resets+1, 0, -1):
        end, start = (n*j)//(resets+1), (n*(j-1))//(resets+1)
        if oracle is not None:
            z = oracle[end]
        elif end == n and endpoint is not None:
            z = endpoint
        else:
            z = base
            for i in range(1, end+1):
                z = forward(z, weights[i], True)
            if end < n:
                extra += end
        for i in range(end, start, -1):
            prev = inverse(z, weights[i])
            adj.turn(i, prev, z)
            z = prev
    return adj.result(), extra


def schedule_grid():
    out = []
    for n in GRID['depths']:
        for s in GRID['slots']:
            e = erasures(n, s)
            h, uniform = uniform_trace(n)
            f = None if e else split(n, s)[0]
            b = None if e else 3**(n.bit_length()-1)
            u = len(uniform) if s >= h else None
            t, p = binomial(n, s)
            costs = {k: sum(c for _, c, _, _ in oneway(n, s, k))-n
                     for k in ('uniform', 'naive')}
            out.append(dict(depth=n, slots=s, clean_reach=2**(s-1),
                            dirty_reach_0=2**s-1, min_erasures=e,
                            dirty_reach_e=2**s-1+e*2**(s-2),
                            dirty_end_moves=len(dirty_trace(n, s)),
                            divide=f, bennett=b, bennett_minus_divide=None if e else b-f,
                            uniform_clean_slots=h, uniform_clean=u,
                            uniform_minus_divide=u-f if u else None,
                            revolve_t=t, binomial_reach=math.comb(s+t, s),
                            revolve_extra=p, uniform_extra=costs['uniform'],
                            naive_extra=costs['naive'],
                            divide_ad_calls=2*f if f else None, revolve_ad_calls=n+p))
    return out


def activation():
    rows, drift, scan = [], [], []
    for seed in SEEDS:
        for n in GRID['depths']:
            for coupling in (False, True):
                base, w = chain(seed, n, coupling)
                states = tape(base, w, coupling)
                ref = reference(states, w, coupling)
                if coupling:
                    errors = [relative(reconstruct(base, w, k, oracle=states)[0], ref)
                              for k in range(n)]
                    scan.extend(dict(seed=seed, depth=n, resets=k, error=err,
                                     tolerance=.001, passed=int(err <= .001))
                                for k, err in enumerate(errors))
                    first = next((i for i, v in enumerate(errors) if v <= .001), None)
                for s in GRID['slots']:
                    e = erasures(n, s)
                    def record(regime, method, grad=None, live=None, put=0, clear=0,
                               inv=0, drops=0, resets=0, moves=None):
                        present = grad is not None
                        # Two multiplies and two adds per forward, inverse or supported clear.
                        # Two parameter multiplies, two cotangent multiplies and two adds.
                        size = 4 if coupling else 16
                        traffic = size * (2*(put+inv)+3*clear+drops)
                        flop = 4*(put+clear+inv)+6*n
                        err = relative(grad, ref) if present else None
                        if present:
                            require(1 <= live <= s and math.isfinite(err), 'cap or error')
                            if not inv:
                                require(err == 0, 'unexpected gradient error')
                        def value(x):
                            return x if present else None
                        rows.append(dict(seed=seed, depth=n, slots=s,
                                         chain='coupling' if coupling else 'residual',
                                         regime=regime, method=method, feasible=int(present),
                                         peak=live, min_erasures=e, endpoint_moves=moves,
                                         erasures=value(drops), resets=value(resets),
                                         forward_flops=value(4*n), recompute_flops=value(4*(put-n)),
                                         uncompute_flops=value(4*clear), inverse_flops=value(4*inv),
                                         adjoint_flops=value(6*n), total_flops=value(flop),
                                         steps=value(put+clear+inv+drops+n), bytes=value(traffic),
                                         compute_ticks=value(max(flop, traffic/64)),
                                         bandwidth_ticks=value(max(flop/64, traffic)), error=err))
                    for name in ('naive', 'uniform', 'revolve'):
                        g, calls, peak = ordinary(base, w, coupling, s, name)
                        record('one_way', name, g, peak, calls)
                    if not coupling:
                        continue
                    required, uniform = uniform_trace(n)
                    for name, path in [('divide', trace(n, s) if not e else None),
                                       ('bennett', trace(n, s, True) if not e else None),
                                       ('uniform_clean', uniform if required <= s else None)]:
                        if path is None:
                            record('clean', name)
                            continue
                        g, peak, put, clear, drops = replay_path(base, w, s, path, True)
                        record('clean', name, g, peak, put, clear, moves=len(path))
                    path = dirty_trace(n, s)
                    endpoint, peak, put, clear, drops = replay_path(base, w, s, path, False)
                    g, _ = reconstruct(base, w, 0, endpoint)
                    record('hybrid', 'dirty_endpoint', g, peak, put, clear, n, drops, moves=len(path))
                    for name, k in [('inverse', 0), ('reset_e', e),
                                    ('reset_sqrt', ceildiv(n, root(n))-1)]:
                        g, extra = reconstruct(base, w, k)
                        require(relative(g, ref) == errors[k], 'reset replay')
                        record('inverse', name, g, 1, n+extra, inv=n, resets=k)
                    drift.append(dict(seed=seed, depth=n, slots=s, min_erasures=e,
                                      first_passing_resets=first, tolerance=.001, no_reset=errors[0],
                                      error_at_e=errors[e], best_error=min(errors),
                                      passed_at_e=int(errors[e] <= .001),
                                      matches=int(first == e), pass_count=sum(v <= .001 for v in errors)))
    return rows, drift, scan


def innovations(seed, n):
    rng = random.Random(seed+20000)
    return [None]+[tuple(single(rng.gauss(0, 1)) for _ in range(16)) for _ in range(n)]


def kv_step(state, token):
    return tuple(single(.25*x+y) for x, y in zip(state, token, strict=True))


ZERO = (0.,)*16


def kv_tape(tokens):
    states = [ZERO]
    for token in tokens[1:]:
        states.append(kv_step(states[-1], token))
    return states


def pack4(z):
    scales = [half(max(map(abs, a))/7) for a in (z[:12], z[12:])]
    codes = [max(-7, min(7, round(x/scales[int(i >= 12)]))) & 15 for i, x in enumerate(z)]
    return struct.pack('<ee', *scales)+bytes(codes[i]+16*codes[i+1] for i in range(0, 16, 2))


def unpack4(packed):
    scales = struct.unpack('<ee', packed[:4])
    return tuple(((v+8) % 16-8)*scales[int(i >= 6)]
                 for i, byte in enumerate(packed[4:]) for v in (byte & 15, byte >> 4))


@cache
def anchors(n, count):
    cuts = [0, n]
    for _ in range(count):
        start, end = min(zip(cuts, cuts[1:]), key=lambda x: x[0]-x[1])
        length = end-start
        cut = split(length, (length-1).bit_length()+2)[1]
        bisect.insort(cuts, start+cut)
    return tuple(cuts[1:-1])


class KVCache:
    """Only retained rows and declared scratch are accessible to fetch."""
    def __init__(self, method, tokens):
        self.method = method
        self.tokens = tokens
        n = len(tokens)-1
        self.idx = {'lru': range(n-95, n+1),
                    'sink': list(range(1, 17))+list(range(n-79, n+1)),
                    'periodic': tuple(i*n//96 for i in range(1, 96)),
                    'int4': range(1, n+1), 'divide': anchors(n, 90),
                    'tree_linear': anchors(n, 90), 'dirty': anchors(n, 93)}[method]
        self.slots = {'divide': 6, 'dirty': 3, 'periodic': 1, 'tree_linear': 1}.get(method, 0)
        self.data = {}
        current = ZERO
        for i in range(1, n+1):
            current = kv_step(current, tokens[i])
            if i in self.idx:
                self.data[i] = pack4(current) if method == 'int4' else current
        self.row_size = 12 if method == 'int4' else 64
        self.retained = len(self.data)*self.row_size
        require(self.retained + self.slots*64 <= PLAN['kv']['cache_bytes'], 'allocation')
        self.fill_bytes = 64*n + self.retained
        # Per int4 row: 16 absolute values, 14 maxima, 2 scale divisions,
        # 16 divisions, 16 rounds, 32 clamps. Bit packing itself is excluded.
        self.fill_work = 32*n + (96*n if method == 'int4' else 0)
        self.traffic = self.fill_bytes
        self.work = self.fill_work
        self.max_live = self.calls = self.clears = self.drops = self.hits = self.misses = 0
        self.min_drops = 0

    def fetch(self, idx):
        if idx in self.data:
            self.hits += 1
            self.traffic += self.row_size
            if self.method == 'int4':
                self.work += 16
                return unpack4(self.data[idx])
            return self.data[idx]
        self.misses += 1
        if not self.slots:
            return None
        j = bisect.bisect_left(self.idx, idx)
        start = self.idx[j-1] if j else 0
        base = self.data[start] if start else ZERO
        length = idx-start

        def local(i, prev):
            self.work += 32
            self.calls += 1
            # Token, predecessor if nonconstant, and output slot.
            self.traffic += 128 + 64*int(start+i > 1)
            return kv_step(prev, self.tokens[start+i])

        self.traffic += 64  # result read into scoring registers
        if self.slots == 1:
            self.max_live = 1
            z = base
            for i in range(1, length+1):
                z = local(i, z)
            return z
        expected = erasures(length, self.slots)
        self.min_drops += expected
        require(self.method != 'divide' or expected == 0, 'infeasible clean replay')
        tmp = {}
        for op in dirty_trace(length, self.slots):
            kind, _ = toggle(tmp, base, local, op, self.slots)
            self.max_live = max(self.max_live, len(tmp))
            if kind == 'clear':
                self.clears += 1
                self.traffic += 64  # old cell read for supported clear
            elif kind == 'erase':
                self.drops += 1
                self.traffic += 64
        require(set(tmp) == {length}, 'dirty scratch')
        return tmp[length]


def attend(query, candidates, hard):
    """One pass, one decoded candidate at a time, four scalar accumulators."""
    best, peak = None, -math.inf
    denom = 0.
    numer = [0.]*4
    for i, z in candidates:
        score = sum(x*y for x, y in zip(query, z[:12], strict=True))
        if hard:
            if score > peak:
                best, peak = i, score
        else:
            # A fixed common shift cancels in the ratio. Finite for these queries.
            weight = math.exp((score-12.)/math.sqrt(12))
            denom += weight
            for j in range(4):
                numer[j] += weight*z[12+j]
    if hard:
        return best
    return tuple(v/denom for v in numer) if denom else (0.,)*4


def available(c, ids, truth):
    for i in ids:
        z = c.fetch(i)
        if c.slots:
            require(z == truth[i], 'KV mismatch')
        if z is not None:
            yield i, z


def queries(seed, states, task):
    rng = random.Random(seed+(30000 if task == 'hard' else 40000))
    for i in range(1, 33):
        ids = list(range(i, 513, 32))
        target = rng.choice(ids[:12] if task == 'hard' else ids[-3:])
        query = [x+rng.gauss(0., .15) for x in states[target][:12]]
        yield ids, target, query


def kv():
    rows = []
    for seed in SEEDS:
        tokens = innovations(seed, 512)
        truth = kv_tape(tokens)
        for task in ('hard', 'soft'):
            hard = task == 'hard'
            for name in ('lru', 'sink', 'periodic', 'divide', 'tree_linear', 'dirty', 'int4'):
                c = KVCache(name, tokens)
                losses = []
                target_hits = ref_hits = 0
                for ids, target, q in queries(seed, truth, task):
                    gold = attend(q, ((i, truth[i]) for i in ids), hard)
                    before = c.hits
                    pred = attend(q, available(c, ids, truth), hard)
                    k = len(ids) if c.slots else c.hits-before
                    # Dot product, then winner scan or weighted sum.
                    c.work += 24*k + (max(0, k-1) if hard else (12*k+4 if k else 0))
                    losses.append(int(gold != pred) if hard else math.dist(gold, pred)**2/4)
                    target_hits += hard and pred == target
                    ref_hits += hard and gold == target
                error = statistics.fmean(losses)
                broad = c.work <= 2000000 and c.traffic <= 4000000
                strict = c.work <= 90000 and c.traffic <= 150000
                require(broad and c.hits+c.misses == 512 and c.min_drops == c.drops, 'KV gates')
                if c.slots:
                    require(error == 0, 'wrong attention output')
                m = c.traffic / (64*512)
                rows.append(dict(seed=seed, task=task, method=name, context=512, queries=32,
                                 cap=6144, retained=c.retained, scratch_slots=c.slots,
                                 peak_bytes=c.retained+64*c.max_live, hits=c.hits, misses=c.misses,
                                 replay_steps=c.calls, uncomputes=c.clears, erasures=c.drops,
                                 minimum=c.min_drops, fill_work=c.fill_work, fill_bytes=c.fill_bytes,
                                 work=c.work, bytes=c.traffic, broad_ok=int(broad), strict_ok=int(strict),
                                 target_hits=target_hits if hard else None, full_hits=ref_hits if hard else None,
                                 error=error, M=m, floor_loose=m*m/10000000, floor_tight=m*m/16,
                                 loose=error+m*m/10000000, tight=error+m*m/16))
    return rows


def quant(x, scale, high):
    return max(-high-1, min(high, round(x*scale)))/scale


def interval_source(seed, kind):
    if kind == 'kv':
        tokens = innovations(seed, 64)
        def advance(i, z):
            return tuple(quant(x, 3, 7) for x in kv_step(z, tokens[i]))
        return kv_tape(tokens), advance
    reverse = kind == 'revnet'
    base, weights = chain(seed, 64, reverse)
    if reverse:
        return tape(base, weights, True)[::-1], lambda i, z: inverse(z, weights[65-i])
    def full(i, z):
        x, y = forward(z, weights[i], False)
        return (x+4 if kind == 'spike' and i == 33 else x), y
    states = [base]
    for j in range(1, 65):
        states.append(full(j, states[-1]))
    return states, lambda i, z: tuple(quant(x, 64, 127) for x in full(i, z))


def interval_error(source, t):
    states, advance = source
    sq = []
    for j in range(64):
        if j % t == 0:
            z = states[j]
        z = advance(j+1, z)
        sq.append(math.dist(z, states[j+1])**2/len(z))
    return statistics.fmean(sq)


def intervals():
    rows, summary = [], []
    for seed in SEEDS:
        for kind in ('activation', 'kv', 'revnet', 'spike', 'ideal'):
            control = kind == 'ideal'
            if not control:
                source = interval_source(seed, kind)
            b = 1. if control else max(1e-20, interval_error(interval_source(seed+100000, kind), 1))
            bits = {'activation': 128, 'spike': 128, 'kv': 512, 'revnet': 32, 'ideal': 6}[kind]
            curve = []
            for t in range(1, 65):
                mse = b*t if control else interval_error(source, t)
                loads = ceildiv(64, t)
                observed = mse/b+25*loads/64
                curve.append(observed)
                rows.append(dict(seed=seed, task=kind, t=t, B=b, A=25*b, loads=loads, bits=bits,
                                 bank_cycles=1000//bits, bank_overflow=int(loads > 1000//bits),
                                 mse=mse, predicted_mse=b*t, abs_relative_deviation=abs(mse/(b*t)-1),
                                 model=25/t+t, service=25*loads/64, objective=observed))
            policies = PLAN['interval']['policies']
            scores = {k: curve[t-1] for k, t in policies.items()}
            summary.append(dict(seed=seed, task=kind, **scores, best_t=curve.index(min(curve))+1,
                                minimum=min(curve), regret=scores['analytic']-min(curve)))
    return rows, summary


def sign(wins, losses):
    n = wins+losses
    return min(Fraction(1), Fraction(2*sum(math.comb(n, j) for j in range(min(wins, losses)+1)), 2**n))


def primary(activations, retrievals, summaries):
    obs = {}
    for r in activations:
        if r['chain'] == 'coupling' and r['feasible']:
            obs[r['seed'], f"gradient_{r['depth']}_{r['slots']}", r['method']] = r['error']
    for r in retrievals:
        for duration in ('loose', 'tight'):
            obs[r['seed'], r['task']+'_'+duration, r['method']] = r[duration]
    for r in summaries:
        for method in PLAN['interval']['policies']:
            obs[r['seed'], r['task'], method] = r[method]
    tests, pairs = [], []
    for key, subset, method, baseline in PLAN['statistics']['primary']:
        diffs = []
        for seed in SEEDS:
            x, y = obs[seed, subset, method], obs[seed, subset, baseline]
            require(math.isfinite(x-y), 'invalid pair')
            diffs.append(x-y)
            pairs.append(dict(id=key, seed=seed, slice=subset, method=method,
                              baseline=baseline, candidate_value=x, baseline_value=y, delta=x-y))
        w, l = sum(d < 0 for d in diffs), sum(d > 0 for d in diffs)
        tests.append(dict(id=key, slice=subset, method=method, baseline=baseline, wins=w, losses=l,
                          ties=16-w-l, median_delta=statistics.median(diffs), p=sign(w, l)))
    level = Fraction(PLAN['statistics']['alpha'])
    high = Fraction()
    for index, row in enumerate(sorted(tests, key=lambda r: (r['p'], r['id']))):
        high = max(high, min(Fraction(1), row['p']*(len(tests)-index)))
        row.update(rank=index+1, holm=high, reject=int(high <= level),
                   outcome=('win' if row['wins'] > row['losses'] else 'loss') if high <= level
                   else ('tie' if row['ties'] == 16 else 'unresolved'))
    return tests, pairs


def run(dest):
    dest.mkdir(parents=True, exist_ok=True)
    write(dest, 'schedules', schedule_grid())
    a, d, scan = activation()
    write(dest, 'activation', a)
    write(dest, 'drift', d)
    write(dest, 'drift_scan', scan)
    k = kv()
    write(dest, 'kv', k)
    curves, summary = intervals()
    write(dest, 'intervals', curves)
    write(dest, 'optima', summary)
    tests, pairs = primary(a, k, summary)
    write(dest, 'paired', pairs)
    write(dest, 'primary', tests)


if __name__ == '__main__':
    run(Path(sys.argv[1]) if len(sys.argv) == 2 else ROOT)
