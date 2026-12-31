"""Independent finite certificates. No inputs from the experiment."""
import argparse
import json
from fractions import Fraction as Q
from itertools import combinations, permutations, product


class Rejected(ValueError):
    pass


def require(ok, label):
    if not ok:
        raise Rejected(label)


def rank(rows):
    a = [list(map(Q, row)) for row in rows]
    r = 0
    for j in range(len(a[0])):
        p = next((i for i in range(r, len(a)) if a[i][j]), None)
        if p is None:
            continue
        a[p], a[r] = a[r], a[p]
        inv = Q(1, a[r][j])
        a[r] = [x * inv for x in a[r]]
        for i in range(len(a)):
            if i != r:
                a[i] = [v - a[i][j] * w for v, w in zip(a[i], a[r])]
        r += 1
    return r


def metrics(edges):
    nodes = sorted({i for e in edges for i in e})
    require(all(i < j for i, j in edges), 'ordered DAG')
    s, t = nodes[0], nodes[-1]
    parents = {v: {u for u, w in edges if w == v} for v in nodes}
    def walk(drop):
        dist = {s: 0}
        for v in nodes[1:]:
            alive = parents[v] & dist.keys()
            if alive and v not in drop:
                dist[v] = 1 + max(dist[i] for i in alive)
        return dist.get(t)
    sep = next(k for k in range(len(nodes)) if any(
        walk(c) is None for c in combinations(nodes[1:-1], k)))
    return [sep, max(map(len, parents.values())), walk(())]


def shapes(word):
    if len(word) == 1:
        yield word[0]
    for pos in range(1, len(word)):
        for l in shapes(word[:pos]):
            for r in shapes(word[pos:]):
                yield l, r


def fold(word):
    t = word[0]
    for i in word[1:]:
        t = t, i
    return t


def table(law, n, t):
    xs = list(product(range(5), repeat=n))
    def ev(tree):
        if type(tree) is int:
            return bytes(x[tree] for x in xs)
        return bytes(law(a, b) for a, b in zip(ev(tree[0]), ev(tree[1])))
    return ev(t)


def compare(law, n, t, word):
    target = table(law, n, t)
    wins, refutations = [], {}
    for w in sorted(set(permutations(word))):
        left = table(law, n, fold(w))
        if left == target:
            wins.append(w)
        else:
            i = next(i for i, a in enumerate(left) if a != target[i])
            refutations[''.join(map(str, w))] = [list(product(range(5), repeat=n))[i],
                                               target[i], left[i]]
    return wins, refutations


def theorem1():
    g = metrics([(0, 1), (0, 2), (1, 3), (2, 3)])
    require(g == [2, 2, 2], 'diamond geometry')
    w = (0, 1, 2, 3)
    terms = [t for order in permutations(w) for t in shapes(order)]
    require(len(set(terms)) == 120, 'term coverage')
    d = ((0, 1), (2, 3))
    result = {}
    census = {'sum':(1,1,24), 'first':(4,4,6), 'scaled_sum':(13,12,0),
              'asymmetric':(52,24,0), 'reducible':(42,12,2)}
    # Operations on the rational integers 0..4 with canonical residue reduction.
    for name, a, b, assoc, comm in [
            ('sum', 1, 1, True, True), ('first', 1, 0, True, False),
            ('scaled_sum', 2, 2, False, True), ('asymmetric', 2, 1, False, False),
            ('reducible', 2, 4, False, False)]:
        def op(x, y):
            return (a*x + b*y) % 5
        actual = [all(op(op(x, y), z) == op(x, op(y, z))
                      for x, y, z in product(range(5), repeat=3)),
                  all(op(x, y) == op(y, x) for x, y in product(range(5), repeat=2))]
        require(actual == [assoc, comm], 'law audit')
        all_t = {table(op, 4, t) for t in terms}
        folds = {table(op, 4, fold(p)) for p in permutations(w)}
        wins, cert = compare(op, 4, d, w)
        require(len(wins) + len(cert) == 24, 'schedule coverage')
        require(bool(wins) == (assoc or name == 'reducible'), 'diamond separation')
        require((len(all_t),len(folds),len(wins)) == census[name], 'class census')
        require(folds <= all_t and (not assoc or folds == all_t), 'associative collapse')
        require((len(all_t) == 1) == (name == 'sum'), 'quotient collapse')
        # Two source coordinates on ports 0 and 2. Rank over Q and also mod five.
        transfer = [[a*a, a*b], [a*b, a*a]]
        if name in ('asymmetric', 'reducible'):
            require(rank(transfer) == 2 and (a*a*(a*a-b*b)) % 5, 'rank two')
        # Rational rank of the split with literal inputs fixed to zero.
        # Columns are secants from (0,0) to each unit input. This avoids
        # treating residue reduction as a Q-linear operation.
        def pair(i, j):
            u, v = op(i,0), op(j,0)
            return [op(u,v), op(v,u)]
        cut = rank([[op(1,0),0],[0,op(1,0)]])
        secants = rank([pair(1,0),pair(0,1)])
        require(cut==2 and secants==2-int(comm), 'rational split')
        result[name] = dict(split_rank=cut, output_secant_rank=secants, coefficients=[a,b], laws=actual, classes=len(all_t),
                            fold_classes=len(folds), diamond_matches=wins,
                            input_refutations=cert)
    # Scalar shared source, expanded word x,y,x,z. Only one source direction.
    wins, cert = compare(lambda x,y: (x-y) % 5, 3, ((0,1),(0,2)), (0,1,0,2))
    require(not wins and len(cert) == 12, 'shared subtraction')
    result['shared_subtraction'] = cert
    wins, cert = compare(lambda x,y: (2*x+y) % 5, 3, (0,(1,2)), (0,1,2))
    require(not wins and len(cert) == 6, 'right comb')
    result['right_comb'] = cert
    result['separator_fanin_depth'] = g
    return result


# Each row acts on homogeneous coordinates (x,y,1). Absent ports deliver zero.
PORT = {'D': ((1,0,0),(0,1,0)), 'L': ((1,0,0),(0,0,1)),
        'R': ((0,0,1),(0,1,0)), 'G': ((0,0,1),(0,0,1))}


def transfer(selected, good):
    # Polynomial expansion proves linearity on ALL rational inputs.
    rows = []
    for j in range(2):
        poly = {(0,0): Q(1)}
        for port in good:
            row = PORT[port][j] if port in selected else (0,0,0)
            out = {}
            for (x,y), c in poly.items():
                for power, a in zip(((1,0),(0,1),(0,0)), row):
                    exp = (x + power[0], y + power[1])
                    out[exp] = out.get(exp, Q(0)) + a*c
            poly = out
        if 'D' in selected and j == 0:
            for power, a in zip(((1,0),(0,1),(0,0)), PORT['D'][j]):
                poly[power] += Q(a)
        require(all(not v or e in ((1,0),(0,1)) for e,v in poly.items()), 'linearity')
        rows.append([poly.get(e, Q(0)) for e in ((1,0),(0,1))])
    return rows


def theorem2():
    results = {}
    for good in ['LR', 'LRG']:
        ports = 'D' + good
        k = len(good)
        sub = [''.join(s) for n in range(k+1) for s in combinations(ports,n)]
        matrices = {s: transfer(s,good) for s in sub}
        ranks = {s: rank(m) for s,m in matrices.items()}
        losses = {s: sum((v-int(i == j))**2 for i,row in enumerate(m)
                         for j,v in enumerate(row)) for s,m in matrices.items()}
        require(ranks[good] == 2 and losses[good] == 0, 'full rank optimum')
        require(all(ranks[s] <= 1 and losses[s] >= 1 for s in sub if s != good),
                'strict optimum')
        local = {p:rank([r[:2] for r in PORT[p]]) for p in ports}
        energy = {p:sum(a*a for row in PORT[p] for a in row[:2]) for p in ports}
        policies = {}
        for title, scores in [('local_rank',local), ('edge_energy',energy),
                              ('marginal_rank', {p:ranks[p]-ranks[''] for p in ports}),
                              ('marginal_gain',{p:losses['']-losses[p] for p in ports})]:
            require(all(scores['D'] > scores[p] for p in good), 'unique greedy trap')
            completions = [s for s in sub if len(s)==k and 'D' in s]
            require(len(completions) == k and max(ranks[s] for s in completions)==1,
                    'all tie breaks')
            policies[title] = {p:str(v) for p,v in scores.items()}
        # With three slots, even the best initial pair must contain D.
        if k == 3:
            require(all(ranks[s] == int('D' in s) for s in sub if len(s)==2),
                    'pair trap')
        gap = Q(ranks[good] - sum(ranks[s] for s in sub if len(s)==k-1 and 'D' not in s))
        require(gap == 2, 'synergy')
        # L and R carry data. G is an external enable with no source dependence.
        edges = [(0,1),(0,2),(1,3),(2,3)]
        if k == 3:
            edges.extend([(3,5),(4,5)])
        require(len(edges)==len(set(edges)) and
                len({i for i,j in edges if j==max(max(e) for e in edges)})==2,
                'typed join ports')
        shape = metrics(edges)
        cut = rank([row[:2] for p in good for row in PORT[p]])
        require(shape == [2 if k == 2 else 1,2,k] and cut==2, 'port geometry')
        results[good] = dict(ranks=ranks, square_error={s:str(q) for s,q in losses.items()},
                             scores=policies,gap=str(gap),separator_fanin_depth=shape,
                             variable_cut_rank=cut)
    # Hidden enable triple. All single and pair responses agree across four worlds.
    triples = list(combinations(range(4),3))
    views = [tuple(int(set(t) <= set(s)) for n in range(3)
                   for s in combinations(range(4),n)) for t in triples]
    require(len(set(views)) == 1 and len(triples) == 4 and
            all(sum(set(t) <= set(choice) for t in triples)==1 for choice in triples),
            'indistinguishable triples')
    results['uniform_success_bound'] = str(Q(1,len(triples)))
    return results


def theorem3():
    edge = ('A','B','writes')
    worlds = []
    for revoked in (False,True):
        edges = [edge,('P','A','supports'),('Q','P','supports'),
                 ('R','Q','revokes' if revoked else 'supports')]
        local = tuple(e for e in edges if 'A' in e[:2] or 'B' in e[:2])
        bad = {v for u,v,r in edges if r=='revokes'}
        for _ in range(len(edges)):
            bad |= {v for u,v,r in edges if r=='supports' and u in bad}
        worlds.append((local, edge[0] not in bad))
    require(worlds[0][0] == worlds[1][0] and [w[1] for w in worlds]==[True,False],
            'closure collision')
    errors = [sum(c != label for _,label in worlds) for c in (False,True)]
    require(min(errors)==1,'collision bound')
    low, false, high = Q(1,4), Q(1,2), Q(3,4)
    thresholds = [low,false,high,Q(1)]
    masks = [[x >= t for x in (low,false,high)] for t in thresholds]
    require([True,False,True] not in masks, 'threshold obstruction')
    # Exact analogue with 52 weak valid singletons, 20 strong ones.
    def admit(eligible, separate):
        if separate and len(eligible)==1:
            return eligible
        return [v for v in eligible if v>=high]
    counts = []
    for split in (False,True):
        contests = successes = 0
        for i in range(72):
            singleton = low if i < 52 else high
            correct = admit([false,high],split)==[high]
            contests += correct
            successes += correct and admit([singleton],split)==[singleton]
        counts.append([contests,successes])
    after_closure = [admit([low] if valid else [],True) for _,valid in worlds]
    require(after_closure == [[low],[]], 'revoked singleton')
    require(counts == [[72,20],[72,72]] and admit([],True)==[], 'singleton separation')
    return dict(local_view=worlds[0][0], min_errors=min(errors),
                threshold_masks=masks, contest_and_complete=counts)


def verify():
    ledger = {'T1': theorem1(), 'T2': theorem2(), 'T3': theorem3()}
    require(set(ledger)=={'T1','T2','T3'} and
            [len(ledger[t]) for t in sorted(ledger)] == [8,3,4], 'complete ledger')
    return ledger


if __name__ == '__main__':
    argparse.ArgumentParser(allow_abbrev=False).parse_args()
    print(json.dumps(verify(), sort_keys=True, indent=2))
