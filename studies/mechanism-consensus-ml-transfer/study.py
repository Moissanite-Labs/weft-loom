"""Generate the registered finite study. No model calls or floating point."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
import csv
import hashlib
import json
import sys
from fractions import Fraction as F
from functools import cache
from itertools import combinations, permutations, product
from math import comb
from pathlib import Path
from random import Random

ROOT = Path(__file__).resolve().parent
LOCK = "76357e739f7c2518c0f6dd74933255596003a2c95da4ad0a48cf2b690f3c3d5e"


def require(ok, context):
    if not ok:
        raise ValueError(context)


def plan():
    data = (ROOT / "PREREGISTRATION.json").read_bytes()
    require(hashlib.sha256(data).hexdigest() == LOCK and
            (ROOT / "PREREGISTRATION.sha256").read_text() == LOCK+"  PREREGISTRATION.json\n",
            "registration changed")
    return json.loads(data)


def write(folder, name, rows):
    with (folder / (name+".csv")).open("w", newline="", encoding="utf8") as fp:
        writer = csv.DictWriter(fp, fieldnames=list(rows[0]), lineterminator="\n")
        writer.writeheader()
        for row in rows:
            require(row.keys() == rows[0].keys(), name)
            writer.writerow(row)


def vec(xs):
    return "|".join(map(str, xs))


def replace(xs, i, v):
    return xs[:i]+(v,)+xs[i+1:]


RANKS = tuple(permutations(range(3)))
PEAKS = tuple(r for r in RANKS if r[-1] != 1)
RULES = ("plurality", "borda", "runoff", "condorcet", "median")


def beats(p, a, b):
    return 2*sum(r.index(a) < r.index(b) for r in p) > len(p)


def winner(p):
    return next((x for x in p[0] if all(x == y or beats(p, x, y) for y in p[0])), -1)


@cache
def choices(p):
    def high(tally):
        w = tally.index(max(tally))
        return w, int(tally.count(tally[w]) > 1)
    tops = sorted(r[0] for r in p)
    plurality, ptie = high([tops.count(i) for i in range(3)])
    borda, btie = high([sum(2-r.index(i) for r in p) for i in range(3)])
    active = [0, 1, 2]
    rtie = 0
    while len(active) > 1:
        tallies = [0, 0, 0]
        for r in p:
            tallies[next(x for x in r if x in active)] += 1
        low = min(tallies[i] for i in active)
        last = [i for i in active if tallies[i] == low]
        rtie |= int(len(last) > 1)
        active.remove(max(last))
    cw = winner(p)
    return ((plurality, borda, active[0], cw if cw >= 0 else plurality, tops[len(tops)//2]),
            (ptie, btie, rtie, int(cw < 0)))


def profile(p, domain):
    chosen, ties = choices(p)
    masks = [0]*5
    restricted = [0]*5
    for i, truth in enumerate(p):
        for lie in RANKS:
            new, uncertain = choices(replace(p, i, lie))
            for j, (a, b) in enumerate(zip(chosen, new)):
                if truth.index(b) < truth.index(a):
                    masks[j] |= 1 << i
                    if lie in PEAKS:
                        restricted[j] |= 1 << i
                    if j == 3:
                        require(ties[3] or uncertain[3], "two strict winners")
    row = {domain+"_picks": vec(chosen), domain+"_unresolved": vec(ties),
           domain+"_masks": vec(masks)}
    row.update({domain+"_"+name: int(mask > 0) for name, mask in zip(RULES, masks)})
    if domain == "peak":
        require(not ties[3] and chosen[3] == chosen[4] and not masks[4] and not restricted[3],
                "median, majority or restricted deviation")
        require(all(not (beats(p, x, y) and beats(p, y, z)) or beats(p, x, z)
                    for x, y, z in RANKS), "majority order")
        row.update(peak_restricted=vec(restricted), odd_missing=ties[3],
                   even_missing=int(winner(p[:-1]) < 0))
    return row


def binary(p):
    def verdict(v):
        return int(sum(v) > 0)-int(sum(v) < 0)
    return sum(1 << i for i, t in enumerate(p)
               if any(t*(verdict(replace(p, i, r))-verdict(p)) > 0 for r in (-1, 0, 1)))


def judges(rng, _):
    draws = tuple(rng.randrange(12) for _ in range(5))
    votes = tuple(u % 3 - 1 for u in draws)
    mask = binary(votes)
    require(mask == 0, "binary gain")
    return dict(draws=vec(draws), **profile(tuple(RANKS[u % 6] for u in draws), "free"),
                **profile(tuple(PEAKS[u % 4] for u in draws), "peak"), binary_gain=int(mask > 0))


# Clarke's operator is evaluated on whole outcome tables, including the exclusive slot.
@cache
def pivot(table):
    welfare = tuple(map(sum, zip(*table)))
    pick = welfare.index(max(welfare))
    payments = []
    for row in table:
        rivals = [total-own for total, own in zip(welfare, row)]
        payments.append(max(rivals)-rivals[pick])
    require(min(payments) >= 0, "negative pivot charge")
    return pick, tuple(payments)


@cache
def invoices(bids):
    n = len(bids)
    w, p = pivot(tuple(tuple(v if i == x else 0 for x in range(n)) for i, v in enumerate(bids)))
    first = tuple(v if i == w else 0 for i, v in enumerate(bids))
    equal = tuple(x-F(sum(p), n) for x in p)
    weighted = tuple(x-F((i+1)*sum(p), sum(range(1, n+1))) for i, x in enumerate(p))
    require(sum(equal) == sum(weighted) == 0, "unreturned charge")
    return w, (p, first, equal, weighted)


def slots(rng, _):
    b = tuple(rng.randrange(9) for _ in range(3))
    w, charges = invoices(b)
    gains = [[0]*3 for _ in charges]
    for i, v in enumerate(b):
        for lie in range(9):
            after, fees = invoices(replace(b, i, lie))
            for j, bill in enumerate(fees):
                delta = v*((i == after)-(i == w)) + charges[j][i]-bill[i]
                gains[j][i] = max(delta, gains[j][i])
    require(max(gains[0]) == 0, "pivot gain")
    a, y, z = b
    shared = ((a, 0), (0, y), (0, z))
    row = dict(values=vec(b), winner=w, shared_two=sum(pivot(shared[:2])[1]),
               shared_three=sum(pivot(shared)[1]))
    for name, bill, gain in zip(("pivot", "first", "equal", "weighted"), charges, gains):
        row[name+"_payments"] = vec(bill)
        row[name+"_gains"] = vec(gain)
        row[name+"_gain"] = int(max(gain) > 0)
        row[name+"_net"] = sum(bill)
        row[name+"_deficit"] = int(sum(bill) < 0)
    return row


def rank(order, x):
    return order.index(x) if x in order else len(order)


def inverse(mu):
    return tuple(mu.index(i) if i in mu else -1 for i in range(len(mu)))


def accept(left, right):
    """Synchronous proposals, holding the best acceptable proposer each round."""
    n = len(left)
    pos = [0]*n
    for _ in range(n*n+1):
        offers = tuple(a[k] if k < len(a) else -1 for a, k in zip(left, pos))
        rejected = [i for i, w in enumerate(offers) if w >= 0 and
                    (i not in right[w] or any(v == w and rank(right[w], j) < rank(right[w], i)
                                              for j, v in enumerate(offers)))]
        if not rejected:
            return offers
        for i in rejected:
            pos[i] += 1
    raise ValueError("round bound")


def greedy(left, right):
    mu = [-1]*len(left)
    for _, i, w in sorted((k, i, w) for i, order in enumerate(left)
                          for k, w in enumerate(order) if i in right[w]):
        if mu[i] < 0 and w not in mu:
            mu[i] = w
    return tuple(mu)


def blocks(left, right, mu):
    back = inverse(mu)
    return sum(rank(order, w) < rank(order, mu[i]) and rank(right[w], i) < rank(right[w], back[w])
               for i, order in enumerate(left) for w in order)


def stable_set(left, right):
    for mu in product(*[(-1,)+a for a in left]):
        used = [x for x in mu if x >= 0]
        if len(set(used)) == len(used) and all(w < 0 or i in right[w] for i, w in enumerate(mu)):
            if not blocks(left, right, mu):
                yield mu


def market(left, right):
    n = len(left)
    a = accept(left, right)
    b = inverse(accept(right, left))
    g = greedy(left, right)
    stable = list(stable_set(left, right))
    require(a in stable and b in stable, "unstable deferred acceptance")
    for side, best, worst, family in ((left, a, b, stable),
                                       (right, inverse(b), inverse(a), list(map(inverse, stable)))):
        for i, order in enumerate(side):
            for mu in family:
                require((mu[i] < 0) == (best[i] < 0), "matched set")
                require(rank(order, best[i]) <= rank(order, mu[i]) <= rank(order, worst[i]), "extrema")
    reports = [r for k in range(n+1) for r in permutations(range(n), k)]
    any_mask = full_mask = prop = swap = 0
    partners = []
    for i in range(n):
        old = inverse(a)[i]
        choices_i = {inverse(mu)[i] for mu in stable} - {-1}
        partners.append(len(choices_i))
        for r in reports:
            if rank(left[i], accept(replace(left, i, r), right)[i]) < rank(left[i], a[i]):
                prop |= 1 << i
            if rank(right[i], accept(replace(right, i, r), left)[i]) < rank(right[i], inverse(b)[i]):
                swap |= 1 << i
            new = inverse(accept(left, replace(right, i, r)))[i]
            if rank(right[i], new) < rank(right[i], old):
                any_mask |= 1 << i
                if len(r) == n:
                    full_mask |= 1 << i
        require(bool(any_mask & (1 << i)) == (len(choices_i) >= 2) == (old != inverse(b)[i]),
                "receiver equivalence")
    require(not (prop or swap), "profitable proposer")
    return dict(lists="|".join("".join(map(str, r)) or "-" for r in left+right),
                task=vec(a), worker=vec(b), greedy=vec(g), stable=len(stable), occupied=n-a.count(-1),
                partner_counts=vec(partners), receiver_mask=any_mask, full_mask=full_mask,
                task_blocks=blocks(left, right, a), worker_blocks=blocks(left, right, b),
                greedy_blocks=blocks(left, right, g), receiver_gain=F(any_mask.bit_count(), n),
                proposer_gain=F(prop.bit_count(), n), worker_proposer_gain=F(swap.bit_count(), n))


def dispatch(rng, case):
    lists = tuple(RANKS[rng.randrange(6)] for _ in range(6))
    if case % 2:
        lists = tuple(r[:rng.randrange(4)] for r in lists)
    d = market(lists[:3], lists[3:])
    d["complete_gain"] = "" if case % 2 else F(d["full_mask"].bit_count(), 3)
    d["any_gain_full_market"] = "" if case % 2 else d["receiver_gain"]
    return d


MODES = ("byz", "locked", "crash")


def subsets(n, q):
    return [sum(1 << i for i in group) for group in combinations(range(n), q)]


def grid():
    rows, feasible = [], {}
    for n in range(2, 13):
        for q in range(1, n+1):
            groups = subsets(n, q)
            # By permutation symmetry each first set has the same overlap histogram.
            overlaps = [(groups[0] & g).bit_count() for g in groups]
            for f in range(min(n, 3)+1):
                survivors = min(n-mask.bit_count() for k in range(f+1) for mask in subsets(n, k))
                live = int(q <= survivors)
                for mode in MODES:
                    e = f if mode == "byz" else 0
                    bad = len(groups)*sum(x <= e for x in overlaps)
                    safe = int(bad == 0)
                    require(safe == (2*q > n+e) and live == (q+f <= n), "quorum cliff")
                    if q == 2*f+1 and n >= 3*f+1 and mode == "byz":
                        require(safe == (n == 3*f+1), "fixed quorum")
                    rows.append(dict(n=n, f=f, q=q, mode=mode, pairs=len(groups)**2, conflicting=bad,
                                     safe=safe, live=live, capacity=F(1, q)))
                    key = (n, f, mode)
                    feasible[key] = max(feasible.get(key, 0), live*safe)
    for (n, f, mode), ok in feasible.items():
        require(ok == (n >= (3 if mode == "byz" else 2)*f+1), "population threshold")
    return rows, feasible


def tallies(n, f, h, mode):
    # One decision. Each ID has a single shared cell in locked mode.
    cells = {}
    votes = [set(), set()]
    for i in range(n):
        attempts = ((0, 1) if mode != "crash" else ()) if i < f else (int(i >= f+h),)
        for value in attempts:
            digest = hashlib.sha256(b"decision/0/"+bytes([value])).digest()
            if mode == "locked" and cells.setdefault(i, digest) != digest:
                continue
            votes[value].add(i)
    return tuple(map(len, votes))


def verifiers(rng, _, feasible):
    f = 1+rng.randrange(3)
    n = 3*f+1+rng.randrange(3)
    h = rng.randrange(n-f+1)
    m = 2*f+1+rng.randrange(2*f+1)
    fixed, safe = 2*f+1, (n+f)//2+1
    row = dict(n=n, f=f, h=h, m=m, fixed=fixed, safe=safe,
               fixed_capacity=F(1, fixed), safe_capacity=F(1, safe))
    for mode in MODES:
        votes = tallies(n, f, h, mode)
        row[mode+"_votes"] = vec(votes)
        # The sample includes m=13, outside the registered exhaustive grid.
        e = f if mode == "byz" else 0
        ok = int(any(2*q > m+e and q+f <= m for q in range(1, m+1)))
        require(feasible.get((m, f, mode), ok) == ok, "sample vs grid")
        row[mode+"_feasible"] = ok
        row[("fixed" if mode == "byz" else mode)+"_conflict"] = int(min(votes) >= fixed)
        if mode == "byz":
            row["safe_conflict"] = int(min(votes) >= safe)
        require(min(votes) < safe, "adapted double commit")
    return row


def finance_checks():
    # Enumerate every incentive and participation constraint on the small grid.
    x, y = (1, 3), (2, 4)
    t = ((-2, -2), (0, -2))
    def utility(i, j, a, b):
        return (x[i]*int(x[a] > y[b])-t[a][b], y[j]*int(y[b] > x[a])+t[a][b])
    slack = []
    for i, j in product(range(2), repeat=2):
        first, second = utility(i, j, i, j)
        slack.extend((first, second))
        for k in range(2):
            slack.extend((first-utility(i, j, k, j)[0], second-utility(i, j, i, k)[1]))
    require(min(slack) >= 0, "small domain")
    # Add the six incentive inequalities in largerAuction. Every transfer cancels.
    x, y = (0, 2, 4), (1, 3, 5)
    coeff = [0]*9
    rhs = []
    for side, a, b, c in ((0,1,0,0), (1,0,2,0), (0,0,2,2), (1,2,1,2), (1,2,0,1), (0,2,1,0)):
        if side == 0:
            plus, minus = (b,c), (a,c)
            rhs.append(x[a]*((x[a] > y[c])-(x[b] > y[c])))
        else:
            plus, minus = (a,b), (a,c)
            rhs.append(y[b]*((y[b] > x[a])-(y[c] > x[a])))
        coeff[3*plus[0]+plus[1]] += 1
        coeff[3*minus[0]+minus[1]] -= 1
    require(not any(coeff) and sum(rhs) < 0, "uncancelled certificate")
    values, costs = (F(1,2), F(1)), (F(1,4), F(2,3))
    def trade(i, j):
        return (int(i or not j), costs[1] if j and i else (0 if j else values[0]),
                costs[1] if i else (0 if j else values[0]))
    for i, j in product(range(2), repeat=2):
        deal, pays, gets = trade(i, j)
        u, v = deal*values[i]-pays, gets-deal*costs[j]
        require(deal == (values[i] > costs[j]) and min(u,v) >= 0, "trade participation")
        d, p, _ = trade(1-i, j)
        alt, _, g = trade(i, 1-j)
        require(u >= d*values[i]-p and v >= g-alt*costs[j], "trade incentive")
        require(gets-pays == (costs[1]-values[0])*i*(1-j), "trade gap")
    return dict(small_slacks=len(slack), small_min=min(slack), larger_constants=vec(rhs),
                larger_coefficients=vec(coeff), larger_sum=sum(rhs), trade_subsidy=trade(1,0)[2]-trade(1,0)[1])


def boundaries(grid_rows):
    cycle = ((3,0,1,2), (3,1,2,0), (3,2,0,1))
    require(winner(cycle) == 3 and all(beats(cycle, x, (x+1)%3) for x in range(3)), "cycle")
    even = winner(((0,1),(1,0)))
    masks = [binary(p) for p in product((-1,0,1), repeat=5)]
    require(even == -1 and not any(masks), "binary boundary")
    got = dict(even_winner=even, cycle_winner=winner(cycle), cycle_support=vec(
        sum(r.index(x) < r.index((x+1)%3) for r in cycle) for x in range(3)),
        binary_profiles=len(masks), binary_profitable=sum(bool(v) for v in masks))
    pre, post = (4,2), (4,3)
    got["equal_loser_gain"] = invoices(pre)[1][2][1]-invoices(post)[1][2][1]
    base = ((0,5), (2,0), (2,0))
    def net(table, i):
        w, bills = pivot(table)
        return base[i][w]-bills[i]
    gains = [net(((0,5),(6,0),(6,0)), i)-net(base, i) for i in (1,2)]
    solo = [net(replace(base, i, (6,0)), i)-net(base, i) for i in (1,2)]
    shared = ((5,0), (0,6), (0,6))
    rev = [sum(pivot(shared[:k])[1]) for k in (2,3)]
    require(got["equal_loser_gain"] == F(1,2) and gains == [2,2] and max(solo) <= 0 and rev == [5,0],
            "payment witnesses")
    got.update(joint_gain=vec(gains), solo_gain=vec(solo), entry_revenue=vec(rev), **finance_checks())
    pairs = list(permutations(range(2)))
    tiny = [market(p[:2], p[2:]) for p in product(pairs, repeat=4)]
    got.update(pair_markets=len(tiny), full_pair_gainers=sum(z["full_mask"].bit_count() for z in tiny),
               any_pair_gainers=sum(z["receiver_mask"].bit_count() for z in tiny))
    for label, a, b, lie, expected in (
            ("crossed", tuple(pairs), tuple(reversed(pairs)), (1,), (0,1)),
            ("complete", ((0,1,2),(0,1,2),(1,0,2)), ((2,0,1),(0,2,1),(0,1,2)), (2,1,0), (0,2))):
        result = (inverse(accept(a, b))[0], inverse(accept(a, replace(b, 0, lie)))[0])
        require(result == expected and rank(b[0], result[1]) < rank(b[0], result[0]), label)
        got[label+"_partners"] = vec(result)
    require(not got["full_pair_gainers"], "complete pair")
    congested = ((0,1),(0,1)), ((1,0),(1,0))
    got["greedy_blocks"] = blocks(*congested, greedy(*congested))
    got["split_votes"] = vec(tallies(5,1,2,"byz"))
    got["locked_votes"] = vec(tallies(5,1,2,"locked"))
    for f in (1,2,3):
        minimum = [min(z["n"] for z in grid_rows if z["safe"] and z["live"]
                       and z["mode"] == mode and z["f"] == f) for mode in MODES]
        require(minimum[0]-minimum[1] == f and minimum[1] == minimum[2], "tax")
        got["minima_f"+str(f)] = vec(minimum)
    return [dict(check=k, result=v) for k, v in got.items()]


def average(values):
    xs = [F(x) for x in values if x != ""]
    return sum(xs, F(0))/len(xs)


def inference(seeds, contrasts):
    tests = []
    for name, left, right, role in contrasts:
        a, b = ([s[key] for s in seeds] for key in (left,right))
        wins = sum(x > y for x,y in zip(a,b))
        rev = sum(x < y for x,y in zip(a,b))
        k = wins+rev
        p = min(F(1), F(2*sum(comb(k,i) for i in range(min(wins,rev)+1)), 2**k))
        tests.append(dict(name=name, role=role, left=average(a), right=average(b),
                          delta=average(a)-average(b), wins=wins, ties=len(a)-k, reversals=rev, p=p))
    high = F(0)
    for i, t in enumerate(sorted(tests, key=lambda x:x["p"])):
        high = min(F(1), max(high, (len(tests)-i)*t["p"]))
        t.update(holm=high, reject=int(high <= F(1,20)))
    return tests


def main(folder):
    spec = plan()
    folder.mkdir(exist_ok=True, parents=True)
    grid_rows, feasible = grid()
    write(folder, "quorums", grid_rows)
    write(folder, "boundaries", boundaries(grid_rows))
    sources = {"judges":judges, "slots":slots, "dispatch":dispatch,
               "verifiers":lambda rng, j: verifiers(rng, j, feasible)}
    logs = {key: [] for key in sources}
    metrics = sorted({s for _,a,b,_ in spec["contrasts"] for s in (a,b)})
    seeds = []
    for seed in spec["seeds"]:
        combined = []
        for pillar, (key, fn) in enumerate(sources.items(), 1):
            rng = Random(seed*10+pillar)
            for j in range(spec["cases_per_seed_per_pillar"]):
                row = dict(seed=seed, case=j, **fn(rng, j))
                logs[key].append(row)
                combined.append(row)
        seeds.append(dict(seed=seed, **{key: average(r[key] for r in combined if key in r)
                                        for key in metrics}))
    for key, rows in logs.items():
        write(folder, key, rows)
    write(folder, "seed_metrics", seeds)
    write(folder, "contrasts", inference(seeds, spec["contrasts"]))


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT)
