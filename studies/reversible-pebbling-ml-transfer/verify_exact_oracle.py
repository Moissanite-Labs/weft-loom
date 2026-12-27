"""Independent small state spaces, recurrences, gradients, accounting and inference."""
import ast
import csv
import hashlib
import itertools
import json
import math
import runpy
import statistics
import sys
from collections import Counter, deque
from fractions import Fraction as F
from pathlib import Path

BASE = Path(__file__).resolve().parent
S = runpy.run_path(str(BASE/'study.py'))
PLAN = S['PLAN']
SEEDS = PLAN['seeds']
COUNTS = Counter()


def check(ok, tag):
    if not ok:
        raise ValueError(tag)
    COUNTS[tag] += 1


def data(folder, name):
    with (folder/(name+'.csv')).open(newline='', encoding='utf-8') as src:
        return list(csv.DictReader(src))


def path_search(slots, budget):
    # Explore every configuration, allowing dirty moves on any occupied vertex.
    # One position beyond the predicted ceiling is sufficient to detect its violation.
    end = 2**slots-1+budget*2**(slots-2)
    mask = (1 << (end+1))-1
    dist = {(0, 0): 0}
    todo = deque(dist)
    while todo:
        bits, used = todo.popleft()
        ready = (1 | (bits << 1)) & mask
        choices = bits if bits.bit_count() == slots else bits | ready
        while choices:
            bit = choices & -choices
            choices ^= bit
            nxt = (bits ^ bit, used + int(not (ready & bit)))
            if nxt[1] <= budget and nxt not in dist:
                dist[nxt] = dist[bits, used]+1
                todo.append(nxt)
    check(max(x.bit_length() for x, _ in dist) == end, 'dirty frontier BFS')
    for n in range(1, end+2):
        costs = [e for e in range(budget+1) if (1 << (n-1), e) in dist]
        predicted = S['erasures'](n, slots)
        check((min(costs) if costs else None) == (predicted if predicted <= budget else None),
              'minimum erasures BFS')
        if predicted == 0:
            check(dist[1 << (n-1), 0] == S['split'](n, slots)[0], 'clean optimum BFS')


def config_witness(n, s, path, last):
    bits = unsupported = 0
    for op in path:
        i = abs(op)
        bit = 1 << (i-1)
        support = i == 1 or bits & (bit >> 1)
        if not 1 <= i <= n or (op < 0) != (not support) or (op < 0 and not bits & bit):
            raise ValueError('illegal move')
        unsupported += op < 0
        bits ^= bit
        if bits.bit_count() > s:
            raise ValueError('path overflow')
    check(bits == last and unsupported == S['erasures'](n, s), 'trace certificates')


def schedules(folder):
    for slots in range(2, 5):
        for budget in range(3):
            path_search(slots, budget)
    # Bottom-up without capacity pruning. Missing entries are infinite.
    inf = math.inf
    clean, extra = {}, {}
    for s in range(1, 9):
        clean[1, s] = 1
        extra[1, s] = 0
        for n in range(2, 129):
            clean[n, s] = min(clean[m, s]+clean.get((m, s-1), inf)+clean.get((n-m, s-1), inf)
                              for m in range(1, n))
            extra[n, s] = n*(n-1)//2 if s == 1 else min(
                m+extra[m, s]+extra[n-m, s-1] for m in range(1, n))
        for n in range(1, 129):
            check((clean[n, s] < inf) == (n <= 2**(s-1)), 'clean capacity')
            if clean[n, s] != inf:
                check(clean[n, s] == S['split'](n, s)[0], 'clean cost DP')
            # Marginal price for additional step i is the smallest Pascal tier reaching i.
            tier = sum(math.comb(s+t, t) < n for t in range(n))
            check(extra[n, s] - extra.get((n-1, s), 0) == tier and
                  S['binomial'](n, s) == (tier, extra[n, s]), 'Pascal marginal vs DP')
    rows = data(folder, 'schedules')
    check(len(rows) == 30, 'grid size')
    for row in rows:
        n, s = int(row['depth']), int(row['slots'])
        f = clean[n, s]
        check(row['divide'] == (str(f) if f != inf else '') and
              int(row['revolve_extra']) == extra[n, s], 'grid prices')
        config_witness(n, s, S['dirty_trace'](n, s), 1 << (n-1))
        if f != inf:
            for half in (True, False):
                path = S['trace'](n, s, half)
                check(len(path) == (3**(n.bit_length()-1) if half else f), 'clean length')
                config_witness(n, s, path, 1 << (n-1))
        h, u = S['uniform_trace'](n)
        if h <= s:
            config_witness(n, s, u, 1 << (n-1))
            check(len(u) == int(row['uniform_clean']) >= f, 'uniform price')
        # A concrete reach witness first leaves one endpoint, then climbs with remaining slots.
        e = int(row['min_erasures'])
        base = (e+2)*2**(s-2)
        climb = list(S['dirty_trace'](base, s))
        end = 1 << (base-1)
        for free in range(s-1, 0, -1):
            length = 1 << (free-1)
            climb.extend(base+i for i in S['trace'](length, free))
            base += length
            end |= 1 << (base-1)
        check(base == int(row['dirty_reach_e']), 'dirty construction')
        # The dirty reach witness has fewer erasures than a clean endpoint at this depth.
        active = set()
        for x in climb:
            i = abs(x)
            if x < 0:
                if i == 1 or i-1 in active:
                    raise ValueError('invalid erasure')
                active.remove(i)
            else:
                if i != 1 and i-1 not in active:
                    raise ValueError('invalid toggle')
                active.symmetric_difference_update([i])
            if len(active) > s:
                raise ValueError('dirty slot overflow')
        check(sum(1 << (i-1) for i in active) == end and sum(i < 0 for i in climb) == e,
              'dirty reach trace')


def differentiation(folder):
    # Forward-mode directional derivative in every coordinate at depth eight,
    # plus dense independent directions at the other depths.
    for seed, n, rev in itertools.product(SEEDS, PLAN['activation']['depths'], (False, True)):
        base, w = S['chain'](seed, n, rev)
        tape = S['tape'](base, w, rev)
        g = S['reference'](tape, w, rev)
        for coord in range(2*n+2) if n == 8 else (-1, -2):
            v = [int(i == coord) if coord >= 0 else math.sin(i+coord) for i in range(2*n+2)]
            dx, dy = v[-2:]
            for i in range(1, n+1):
                x, y = tape[i-1]
                a, b = w[i]
                j = 2*(n-i)
                da, db = v[j], v[j+1]
                if rev:
                    dx += da*y+a*dy
                    dy += db*tape[i][0]+b*dx
                else:
                    dx, dy = (dx+(da*y+a*dy if y > 0 else 0),
                              dy+(db*x+b*dx if x > 0 else 0))
            check(math.isclose(dx-.75*dy, math.fsum(x*y for x, y in zip(v, g, strict=True)),
                               rel_tol=1e-11, abs_tol=1e-11), 'forward-mode derivatives')
    rows = data(folder, 'activation')
    check(len(rows) == 6240, 'activation rows')
    for r in rows:
        if r['feasible'] == '0':
            check(r['regime'] == 'clean' and r['error'] == '', 'infeasible clean paths')
            continue
        f = sum(int(r[k+'_flops']) for k in ('forward','recompute','uncompute','inverse','adjoint'))
        n = int(r['depth'])
        check(f == int(r['total_flops']) and int(r['peak']) <= int(r['slots'])
              and f == 4*(int(r['steps'])-int(r['erasures'])) + 2*n
              and (int(r['inverse_flops']) or float(r['error']) == 0), 'AD accounting')
    scans = {(int(r['seed']), int(r['depth']), int(r['resets'])): float(r['error'])
             for r in data(folder, 'drift_scan')}
    for r in data(folder, 'drift'):
        seed, n, s = map(int, (r['seed'], r['depth'], r['slots']))
        best = next((str(k) for k in range(n) if scans[seed, n, k] <= .001), '')
        check(best == r['first_passing_resets'] and
              scans[seed, n, S['erasures'](n, s)] == float(r['error_at_e']), 'drift search')


def attention_oracle(folder):
    # Independent scoring with a maximum-shifted batch softmax and unpacked codes.
    index = {(int(r['seed']),r['task'],r['method']):r for r in data(folder, 'kv')}
    for seed in SEEDS:
        states = S['kv_tape'](S['innovations'](seed, 512))
        rounded = [None]
        for row in states[1:]:
            result = []
            for part in (row[:12],row[12:]):
                scale = S['half'](max(abs(x) for x in part)/7)
                result.extend(scale*min(7,max(-7,round(x/scale))) for x in part)
            check(len(S['pack4'](row)) == 12 and tuple(result) == S['unpack4'](S['pack4'](row)),
                  'packed row equality')
            rounded.append(result)
        for task in ('soft','hard'):
            errs = {name:[] for name in ('int4','sink','lru')}
            for ids, target, query in S['queries'](seed, states, task):
                def evaluate(subset, values):
                    dots = {i:math.fsum(q*x for q,x in zip(query, values[i][:12], strict=True))
                            for i in subset}
                    if task == 'hard':
                        return max(dots,key=dots.get)
                    peak = max(dots.values())
                    weights = {i:math.exp((score-peak)/math.sqrt(12)) for i,score in dots.items()}
                    return [math.fsum(w*values[i][k] for i,w in weights.items())/
                            math.fsum(weights.values()) for k in range(12,16)]
                ref = evaluate(ids, states)
                for name, result in [('int4',evaluate(ids,rounded)),
                                     ('sink',evaluate([i for i in ids if i <= 16 or i > 432],states)),
                                     ('lru',evaluate(ids[-3:],states))]:
                    errs[name].append(int(result != ref) if task == 'hard' else math.dist(ref,result)**2/4)
            for name, series in errs.items():
                check(math.isclose(statistics.mean(series),float(index[seed,task,name]['error']),
                                   rel_tol=1e-12,abs_tol=1e-14), 'independent attention')


def pricing(folder):
    for a, b, t in itertools.product(range(1, 28), range(1, 8), range(1, 18)):
        cost = F(a, t)+b*t
        check(cost**2-4*a*b == (F(a, t)-b*t)**2, 'dual identity')
        if b*(t-1)*t <= a <= b*t*(t+1):
            check(cost == min(F(a, j)+b*j for j in range(1, 29)), 'adjacent test')
    for p, d in itertools.product(range(1, 20), range(1, 8)):
        u = F(p, d)
        k = int(u+F(1, 2))
        if k:
            check(4*k*(u*u/k+k-2*u) <= 1, 'rounding bound')
    for m in (6, 32, 128, 512):
        check((1000//m)*m <= 1000 < (1000//m+1)*m, 'bank bound')
    for durations in itertools.product(range(1, 6), repeat=4):
        loss = sum(F(18, t) for t in durations)
        check(loss*sum(durations) >= 18*16 and
              (loss*sum(durations) == 18*16) == (len(set(durations)) == 1), 'serial wall')
    curve = {}
    for r in data(folder, 'intervals'):
        t, b = int(r['t']), float(r['B'])
        observed = float(r['mse'])/b+25*math.ceil(64/t)/64
        check(observed == float(r['objective']) and float(r['A']) == b*25 and
              int(r['bank_cycles']) == 1000//int(r['bits']), 'interval charge')
        curve.setdefault((r['seed'], r['task']), {})[t] = observed
    for r in data(folder, 'optima'):
        c = curve[r['seed'], r['task']]
        check(len(c) == 64 and min(c, key=c.get) == int(r['best_t']) and
              all(c[t] == float(r[key]) for key, t in PLAN['interval']['policies'].items()),
              'interval minimizers')
    for r in data(folder, 'kv'):
        m = F(int(r['bytes']), 32768)
        check(int(r['peak_bytes']) <= int(r['cap']) and int(r['hits'])+int(r['misses']) == 512
              and int(r['minimum']) == int(r['erasures']) and r['broad_ok'] == '1'
              and int(r['work']) <= 2000000 and int(r['bytes']) <= 4000000 and
              (int(r['scratch_slots']) == 0 or float(r['error']) == 0), 'cache accounting')
        for k, t in [('loose', 10000000), ('tight', 16)]:
            check(float(m*m/t)+float(r['error']) == float(r[k]), 'KV price')


def inference(folder):
    scores = {}
    for r in data(folder, 'activation'):
        if r['chain'] == 'coupling' and r['feasible'] == '1':
            scores[r['seed'], 'gradient_'+r['depth']+'_'+r['slots'], r['method']] = float(r['error'])
    for r in data(folder, 'kv'):
        for key in ('loose', 'tight'):
            scores[r['seed'], r['task']+'_'+key, r['method']] = float(r[key])
    for r in data(folder, 'optima'):
        for key in PLAN['interval']['policies']:
            scores[r['seed'], r['task'], key] = float(r[key])
    pairs = data(folder, 'paired')
    rows = data(folder, 'primary')
    check(len(pairs) == 368 and len(rows) == 23, 'family size')
    ordered = []
    for r, spec in zip(rows, PLAN['statistics']['primary'], strict=True):
        key, task, a, b = spec
        check([r[x] for x in ('id', 'slice', 'method', 'baseline')] == spec, 'family membership')
        group = [p for p in pairs if p['id'] == key]
        check([int(p['seed']) for p in group] == SEEDS, 'pairing')
        diff = []
        for p in group:
            x, y = scores[p['seed'], task, a], scores[p['seed'], task, b]
            check([float(p[z]) for z in ('candidate_value', 'baseline_value', 'delta')] == [x,y,x-y],
                  'paired source')
            diff.append(x-y)
        w, l = sum(x < 0 for x in diff), sum(x > 0 for x in diff)
        n = w+l
        # Enumerate equiprobable sign assignments, including the all-ties singleton.
        extreme = sum(abs(2*i.bit_count()-n) >= abs(w-l) for i in range(1 << n))
        p = F(extreme, 1 << n)
        check([int(r[x]) for x in ('wins','losses','ties')] == [w,l,16-n] and
              float(r['median_delta']) == statistics.median(diff) and p == F(r['p']), 'exact signs')
        ordered.append((p, key, r))
    live = True
    for index, (p, key, row) in enumerate(sorted(ordered)):
        live = live and p <= F(1, 20*(23-index))
        adj = min(1, max(q*(23-j) for j, (q, _, _) in enumerate(sorted(ordered)) if j <= index))
        label = ('win' if int(row['wins']) > int(row['losses']) else 'loss') if live else (
            'tie' if int(row['ties']) == 16 else 'unresolved')
        check(row['outcome'] == label and int(row['reject']) == live and
              index+1 == int(row['rank']) and adj == F(row['holm']), 'Holm step down')
    print('Primary outcomes', json.dumps(Counter(r['outcome'] for r in rows), sort_keys=True))


def main(folder):
    for path in sorted(BASE.glob('*.py')):
        tree = ast.parse(path.read_text(encoding='utf-8'))
        check(not any(isinstance(node, ast.Assert) for node in ast.walk(tree)), 'source scans')
    print('Registration', hashlib.sha256((BASE/'PREREGISTRATION.json').read_bytes()).hexdigest())
    schedules(folder)
    differentiation(folder)
    attention_oracle(folder)
    pricing(folder)
    inference(folder)
    for tag, count in sorted(COUNTS.items()):
        print(tag, count)
    print('Passed', sum(COUNTS.values()))


if __name__ == '__main__':
    main(Path(sys.argv[1]) if len(sys.argv) == 2 else BASE)
