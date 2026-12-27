"""Finite witnesses. Every matrix calculation is over integers or fractions."""
from fractions import Fraction as Q
from itertools import combinations, permutations, product
from graph_interpreter import BANK, blocks, require, sense
from exact_checker import vector


def transpose(a):
    return list(zip(*a, strict=True))


def matmul(a, b):
    return [[sum(x*y for x, y in zip(r, c, strict=True)) for c in transpose(b)] for r in a]


def unit(i, d):
    return tuple(int(i == j) for j in range(d))


def eye(d):
    return [list(unit(i, d)) for i in range(d)]


def rank(rows):
    a = [list(map(Q, r)) for r in rows]
    pivot = 0
    for j in range(len(a[0]) if a else 0):
        i = next((i for i in range(pivot, len(a)) if a[i][j]), None)
        if i is None:
            continue
        a[i], a[pivot] = a[pivot], a[i]
        u = [x/a[pivot][j] for x in a[pivot]]
        for i in range(pivot+1, len(a)):
            a[i] = [x-a[i][j]*v for x, v in zip(a[i], u)]
        pivot += 1
    return pivot


def energy(a):
    return sum(x*x for row in a for x in row)


def attainment():
    # Input rows, then one measurement slot per selected row, then the outputs.
    rows = [(1, 0, 0), (2, 0, 0), (1, 1, 0), (0, 0, 1), (0, 1, 1)]
    subsets = [s for n in range(6) for s in combinations(range(5), n)]
    ranks = {s: rank([rows[i] for i in s]) for s in subsets}
    def delta(s, e):
        return ranks[tuple(sorted(set(s) | set(e)))]-ranks[s]
    count = 0
    for s in subsets:
        for t in subsets:
            if set(s) <= set(t):
                for e in subsets:
                    require(delta(s, e) >= delta(t, e), "block submodularity")
                    count += 1
    greedy = []
    for _ in range(3):
        greedy.append(max(range(5), key=lambda i: delta(tuple(sorted(greedy)), (i,))))
    optimum = max(v for s, v in ranks.items() if len(s) <= 3)
    # Enumerate all vertex removals on the induced bipartite graph.
    paths = [(i, 3+j) for j, k in enumerate(greedy) for i in range(3) if rows[k][i]]
    cut = min(len(s) for n in range(7) for s in combinations(range(6), n)
              if all(set(s).intersection(p) for p in paths))
    require(rank([rows[i] for i in greedy]) == optimum == cut == 3, "cut equality")
    return dict(rows=rows, greedy=greedy, optimum=optimum, cut=cut,
                comparisons=count, attained=True)


def gain():
    # Eight channel frame, five orthogonal columns. Each channel pays 5/8.
    h = [[(-1)**((i & j).bit_count()) for j in range(5)] for i in range(8)]
    b = [[Q(v, 8) for v in r] for r in transpose(h)]
    require(matmul(b, h) == eye(5), "frame does not attain target")
    for i in range(8):
        require(sum(x*x for x in h[i])*sum(x*x for x in transpose(b)[i]) == Q(25, 64),
                "frame channel")
    # Eight separate components, each with a direct surviving route.
    # On the last four, fourteen smaller parallel branches are pruned.
    paths = [[Q(1)] for _ in range(4)] + [[Q(1, 8)]+[Q(1, 16)]*14 for _ in range(4)]
    before = [sum(p) for p in paths]
    after = [sum(v for v in p if v >= Q(1, 8)) for p in paths]
    matrix = [[v*x for x in unit(i, 8)] for i, v in enumerate(after)]
    # Every subgraph retaining the direct route for each lane has eight
    # disjoint paths. Removing the eight input vertices disconnects the graph.
    require(before == [1]*8 and all(p[0] >= Q(1, 8) for p in paths), "path packing")
    count = sum(v >= 1 for v in after)
    bound = sum(after)//1
    loss = sum((1-x)**2 for x in after)/8
    require(7*5 < 8*5 and count == bound == 4 and rank(matrix) == 8
            and loss > Q(1, 40), "threshold witness")
    return dict(min_width=8, channel_gain="5/8", demand=5, cut=8, raw_rank=rank(matrix),
                pre=list(map(str, before)), post=list(map(str, after)), threshold=1,
                threshold_capacity=count, weighted_mass=str(sum(after)),
                r2_drop_on_signed_basis=str(loss), rank_sufficient=False, strict=True)


def switching():
    maps = [eye(10)[:5], eye(10)[5:]]
    individual = [rank(a) for a in maps]
    static = rank(maps[0]+maps[1])
    bank = eye(10)
    for k, target in enumerate(maps):
        selected = [bank[5*k+j] for j in range(5)]
        require(matmul(eye(5), selected) == target and
                matmul(target, bank) == target, "multiplexer")
    # Both demands can also share exactly the same five directions.
    require(static == 10 and individual == [5, 5] and rank(maps[0]*2) == 5,
            "shared rank")
    # Restricted per-channel budgets on a common stacked map.
    h = [[(-1)**((i & j).bit_count()) for j in range(10)] for i in range(16)]
    require(matmul([[Q(x, 16) for x in r] for r in transpose(h)], h) == eye(10),
            "two-skill frame")
    require(all(sum(x*x for x in row) == 10 for row in h), "joint gain")
    return dict(static=static, switched=max(individual), stacked_gain_cap="5/8",
                static_at_cap=16, identical_tasks=5, strict=True)


def joint():
    energies, responses, orders, differences = [], [], [], []
    for c in (2, 3):
        ids = (0, 1, c)
        mats = [BANK[1][j] for j in ids]
        energies.append([energy(m) for m in mats] + [
            energy(matmul(mats[j], mats[i])) for i, j in permutations(range(3), 2)])
        x = (1, 0, 0, 0)
        outputs = []
        for mask in range(8):
            ks = [k for i, k in enumerate(ids) if mask & (1 << i)]
            value = x
            for k in ks:
                value = vector(k, value)
            require(blocks(x, ks)["answer"] == value, "block replay")
            outputs.append(value)
        responses.append(outputs)
        differences.append(sum((-1)**(3-i.bit_count())*v[3] for i, v in enumerate(outputs)))
        orders.append([blocks(x, perm)["answer"][3] for perm in permutations(ids)])
    require(energies[0] == energies[1] and responses[0][:7] == responses[1][:7]
            and differences == [1, 0] and len(set(orders[0])) > 1, "joint interaction")
    require(all(rank(m) == 4 for m in BANK[1]) and
            all(rank(list(a)+list(b)) == 4 for a, b in product(BANK[1], repeat=2)),
            "marginal tie")
    # A linear observation with rank one distinguishes every pair in this
    # two-element support. An equally ranked projection can erase the label.
    support = [(-1, 0), (1, 0)]
    require(len({v[0] for v in support}) == 2 and len({v[1] for v in support}) == 1,
            "support separation")
    return dict(energies=energies, outputs=responses, order_final=orders,
                third=differences, rank_tie=True, interaction=True)


def adversary():
    report = []
    for route in range(10):
        cells = []
        for erased in range(8):
            results = []
            for sign in (-1, 1):
                s = tuple(sign if j != erased else 0 for j in range(8))
                def select(v):
                    return route if route < 8 else (v+int(route == 8)) % 8
                results.append(sense(erased-3, 3, s, select)["answer"])
            cells.append(int(results == [-1, 1]))
            if route == erased or route == 9:
                require(results == [0, 0], "missing collision")
        report.append(sum(cells))
    require(report == [7]*8+[8, 0], "bad cut")
    return dict(static_hits=report[:8], safe_hits=report[8], destructive_hits=report[9],
                addresses=8)


def witnesses():
    return dict(rank=attainment(), gain=gain(), switch=switching(),
                joint=joint(), cut=adversary())
