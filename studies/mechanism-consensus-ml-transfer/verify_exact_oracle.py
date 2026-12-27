"""Independent reconstruction. Does not import the generator or trust any CSV input."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
import csv
import hashlib
import io
import itertools as it
import json
import math
import random
import sys
from fractions import Fraction as Q
from functools import cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DIGEST = "76357e739f7c2518c0f6dd74933255596003a2c95da4ad0a48cf2b690f3c3d5e"


def ensure(condition, where):
    if not condition:
        raise RuntimeError(where)


def packed(items):
    return "|".join(str(item) for item in items)


def compare(folder, name, rows):
    stream = io.StringIO()
    writer = csv.writer(stream, lineterminator="\n")
    writer.writerow(rows[0])
    for row in rows:
        ensure(list(row) == list(rows[0]), "inconsistent fields")
        writer.writerow(row.values())
    expected = stream.getvalue().encode()
    data = (folder / (name+".csv")).read_bytes()
    if data != expected:
        for line, (actual, wanted) in enumerate(it.zip_longest(data.splitlines(True),
                                                               expected.splitlines(True)), 1):
            ensure(actual == wanted, (name, line, actual, wanted))
        raise RuntimeError(name)
    print(name+".csv", len(rows), "rows", hashlib.sha256(data).hexdigest())


# Three-way elections via a pairwise support matrix. Borda is row sum,
# runoff is the head-to-head of two survivors. Ballots are strings here.
ORDERS = ("012", "021", "102", "120", "201", "210")
AXIS = ("012", "102", "120", "210")
LABELS = ("plurality", "borda", "runoff", "condorcet", "median")


def duel(p, a, b):
    return sum(r.find(a) < r.find(b) for r in p)


def champion(p):
    return next((int(a) for a in p[0] if all(duel(p, a, b)*2 > len(p)
                                                  for b in p[0] if b != a)), -1)


@cache
def ballot_eval(p):
    names = "012"
    matrix = [[duel(p, a, b) for b in names] for a in names]
    top = "".join(r[0] for r in p)
    plurality = sorted(names, key=lambda a: -top.count(a))
    scores = [sum(r) for r in matrix]
    a, b, c = map(int, plurality)
    score_order = sorted(range(3), key=lambda x: -scores[x])
    strict = [i for i in range(3) if sum(k >= 3 for k in matrix[i]) == 2]
    middle = next(i for i in range(3) if sum(x <= str(i) for x in top) >= 3)
    picks = (a, score_order[0], a if matrix[a][b] >= 3 else b,
             strict[0] if strict else a, middle)
    ties = (top.count(str(a)) == top.count(str(b)), scores[score_order[0]] == scores[score_order[1]],
            top.count(str(b)) == top.count(str(c)), not strict)
    if all(r in AXIS for r in p):
        ensure(strict == [middle], "median")
    return picks, tuple(map(int,ties))


def binary_gain(votes):
    def result(v):
        return 1 if v.count(2) == v.count(0) else 2*int(v.count(2) > v.count(0))
    old = result(votes)
    for i, voter in enumerate(votes):
        for v in range(3):
            temp = list(votes)
            temp[i] = v
            new = result(temp)
            if (voter == 2 and new > old) or (voter == 0 and new < old):
                return 1
    return 0


def election(r, case):
    u = [r.randint(0,11) for _ in range(5)]
    ans = dict(draws=packed(u))
    for key, space in (("free", ORDERS), ("peak", AXIS)):
        p = tuple(space[k % len(space)] for k in u)
        base, ties = ballot_eval(p)
        masks, legal = [], []
        for j, current in enumerate(base):
            any_lie = admissible = 0
            for i, truth in enumerate(p):
                better = truth[:truth.index(str(current))]
                for fake in ORDERS:
                    altered = list(p)
                    altered[i] = fake
                    out, _ = ballot_eval(tuple(altered))
                    if str(out[j]) in better:
                        any_lie |= 2**i
                        if fake in AXIS:
                            admissible |= 2**i
            masks.append(any_lie)
            legal.append(admissible)
        ans[key+"_picks"] = packed(base)
        ans[key+"_unresolved"] = packed(ties)
        ans[key+"_masks"] = packed(masks)
        for label, val in zip(LABELS, masks):
            ans[key+"_"+label] = int(val != 0)
        if key == "peak":
            ans.update(peak_restricted=packed(legal), odd_missing=int(champion(p) == -1),
                       even_missing=int(champion(p[:4]) == -1))
            ensure(not legal[3] and not masks[4], "peak immunity")
    ans["binary_gain"] = binary_gain([i % 3 for i in u])
    return ans


# Direct single-slot prices and closed-form two-outcome externalities.
def revenue(a, b, c=0):
    if a >= b+c:
        return b+c
    return max(0, a-b)+max(0, a-c)


@cache
def slot(b):
    ids = sorted(range(3), key=lambda i: -b[i])
    first, second, _ = ids
    price = b[second]
    charges = [0,0,0]
    charges[first] = price
    return first, (charges, [v*int(i == first) for i,v in enumerate(b)],
                   [Q(3*x-price,3) for x in charges],
                   [Q(6*x-price*(i+1),6) for i,x in enumerate(charges)])


def routing(r, case):
    values = tuple(r.randint(0,8) for _ in range(3))
    chosen, bills = slot(values)
    ans = dict(values=packed(values), winner=chosen, shared_two=revenue(*values[:2]),
               shared_three=revenue(*values))
    for method, name in enumerate(("pivot","first","equal","weighted")):
        bill = bills[method]
        gains = []
        for i, v in enumerate(values):
            def utility(report):
                bids = list(values)
                bids[i] = report
                win, costs = slot(tuple(bids))
                return (v if win == i else 0)-costs[method][i]
            gains.append(max(map(utility, range(9)))-utility(v))
        ans[name+"_payments"] = packed(bill)
        ans[name+"_gains"] = packed(gains)
        ans[name+"_gain"] = int(any(gains))
        ans[name+"_net"] = sum(bill)
        ans[name+"_deficit"] = int(sum(bill) < 0)
    ensure(not ans["pivot_gain"] and not ans["equal_net"] and not ans["weighted_net"], "prices")
    return ans


# Asynchronous free-proposer stack. The incumbent is displaced immediately.
def queue(A, B):
    n = len(A)
    free = list(range(n))
    untried = [list(reversed(a)) for a in A]
    held = [-1]*n
    while free:
        i = free.pop()
        while untried[i]:
            j = untried[i].pop()
            old = held[j]
            if i in B[j] and (old < 0 or B[j].index(i) < B[j].index(old)):
                held[j] = i
                if old >= 0:
                    free.append(old)
                break
    return flip(held), tuple(held)


def flip(x):
    rev = [-1]*len(x)
    for i, j in enumerate(x):
        if j != -1:
            rev[j] = i
    return tuple(rev)


def above(row, current):
    return row[:row.index(current)] if current in row else row


def blockers(a, b, x):
    y = flip(x)
    return sum(i in above(b[j], y[j]) for i in range(len(a)) for j in above(a[i], x[i]))


@cache
def reports(n):
    return [a for a in it.chain.from_iterable(it.permutations(range(n), k) for k in range(n+1))]


def match(a, b):
    n = len(a)
    ids = range(n)
    x, y = queue(a,b)
    u, v = queue(b,a)
    fast = [-1]*n
    for k in ids:
        for i in ids:
            if k < len(a[i]):
                j = a[i][k]
                if i in b[j] and fast[i] == -1 and j not in fast:
                    fast[i] = j
    # Enumerate by size, subset of tasks and ordered subset of workers.
    valid = []
    for ws in reports(n):
        for tasks in it.combinations(ids,len(ws)):
            assignment = dict(zip(tasks,ws))
            if all(j in a[i] and i in b[j] for i,j in assignment.items()):
                z = tuple(assignment.get(i,-1) for i in ids)
                if blockers(a,b,z) == 0:
                    valid.append(z)
    ensure(x in valid and v in valid, "queue stability")
    for z in valid:
        ensure([i for i in ids if z[i] >= 0] == [i for i in ids if x[i] >= 0]
               and set(z) == set(x), "capacity")
        for i in ids:
            ensure(z[i] not in above(a[i],x[i]) and v[i] not in above(a[i],z[i]), "task ranks")
            ensure(flip(z)[i] not in above(b[i],u[i]) and y[i] not in above(b[i],flip(z)[i]),
                   "worker ranks")
    counts, mask, full, pg, wg = [], 0, 0, 0, 0
    for i in ids:
        counts.append(len({z.index(i) for z in valid if i in z}))
        for l in reports(n):
            left, right = list(a), list(b)
            left[i], right[i] = l, l
            if queue(left,b)[0][i] in above(a[i], x[i]):
                pg += 1
            if queue(right,a)[0][i] in above(b[i], u[i]):
                wg += 1
            if queue(a,right)[1][i] in above(b[i], y[i]):
                mask |= 2**i
                if len(l) == n:
                    full |= 2**i
        ensure((counts[i] > 1) == (u[i] != y[i]) == bool(mask & 2**i), "receiver")
    ensure(pg == wg == 0, "proposer gain")
    return dict(lists=packed("".join(str(j) for j in row) or "-" for row in a+b),
                task=packed(x), worker=packed(v), greedy=packed(fast), stable=len(valid),
                occupied=sum(i >= 0 for i in y), partner_counts=packed(counts), receiver_mask=mask,
                full_mask=full, task_blocks=blockers(a,b,x), worker_blocks=blockers(a,b,v),
                greedy_blocks=blockers(a,b,fast), receiver_gain=Q(mask.bit_count(), n),
                proposer_gain=pg, worker_proposer_gain=wg)


def markets(r, case):
    p = [tuple(map(int,r.choice(ORDERS))) for _ in range(6)]
    if case % 2 == 1:
        for i in range(6):
            p[i] = p[i][:r.randint(0,3)]
    ans = match(p[:3],p[3:])
    ans["complete_gain"] = Q(ans["full_mask"].bit_count(),3) if case % 2 == 0 else ""
    ans["any_gain_full_market"] = ans["receiver_gain"] if case % 2 == 0 else ""
    return ans


def thresholds():
    rows = []
    for n in range(2,13):
        for q in range(1,n+1):
            count = math.comb(n,q)
            for f in range(min(3,n)+1):
                for mode in ("byz","locked","crash"):
                    allowance = f if mode == "byz" else 0
                    # Choose the overlap inside the first quorum, then the rest outside.
                    conflicts = count*sum(math.comb(q,k)*math.comb(n-q,q-k)
                                          for k in range(min(q,allowance)+1))
                    rows.append(dict(n=n, f=f, q=q, mode=mode, pairs=count*count,
                                     conflicting=conflicts, safe=int(2*q > n+allowance),
                                     live=int(n-f >= q), capacity=Q(1,q)))
                    ensure((conflicts == 0) == bool(rows[-1]["safe"]), "conflict count")
    return rows


def panels(r, case):
    f = r.randint(1,3)
    n = r.randint(3*f+1,3*f+3)
    h = r.randint(0,n-f)
    m = r.randint(2*f+1,4*f+1)
    q = 2*f+1
    t = next(k for k in range(1,n+1) if k-(n-k) > f)
    z = n-f-h
    return dict(n=n, f=f, h=h, m=m, fixed=q, safe=t, fixed_capacity=Q(1,q), safe_capacity=Q(1,t),
                byz_votes=packed([h+f,z+f]), byz_feasible=int(m > 3*f),
                fixed_conflict=int(q-f <= h and q-f <= z), safe_conflict=int(t-f <= h and t-f <= z),
                locked_votes=packed([h+f,z]), locked_feasible=int(m > 2*f),
                locked_conflict=int(q <= z and q <= h+f), crash_votes=packed([h,z]),
                crash_feasible=int(m > 2*f), crash_conflict=int(q <= h and q <= z))


def auction_cycle():
    # Difference constraints t[destination] - t[source] <= weight.
    # A negative cycle rules out any balanced implementation.
    left, right = [0,2,4], [1,3,5]
    d = [[0 if i == j else 100 for j in range(9)] for i in range(9)]
    for i,j,k in it.product(range(3), repeat=3):
        here = i*3+j
        d[k*3+j][here] = left[i]*(int(left[i] > right[j])-int(left[k] > right[j]))
        d[here][i*3+k] = right[j]*(int(right[j] > left[i])-int(right[k] > left[i]))
    path = [0,3,6,7,8,2,0]
    edges = [d[x][y] for x,y in it.pairwise(path)]
    for k,i,j in it.product(range(9),repeat=3):
        d[i][j] = min(d[i][j], d[i][k]+d[k][j])
    ensure(min(d[i][i] for i in range(9)) < 0 and sum(edges) < 0, "large auction")
    coeff = [path[:-1].count(i)-path[1:].count(i) for i in range(9)]
    return [edges[i] for i in (0,5,4,3,2,1)], coeff


def witnesses(grid):
    c = ("3012","3120","3201")
    binary = list(it.product(range(3), repeat=5))
    # Compare the private option with the supporters' joint outcome.
    def supporter(i,j):
        return 2-max(5-j,0) if i+j > 5 else 0
    old = supporter(2,2)
    joint = supporter(6,6)-old
    solo = supporter(6,2)-old
    slacks = []
    def small(v,c):
        # Utility under the transfer table, as a function of the two reports.
        return (int(v > c), -2*int(v < c))
    for a,b in it.product((1,3),(2,4)):
        win, pay = small(a,b)
        u = a*win-pay
        v = b*(1-win)+pay
        slacks.extend([u,v])
        for k in (1,3):
            alt, fee = small(k,b)
            slacks.append(u-a*alt+fee)
        for k in (2,4):
            alt, fee = small(a,k)
            slacks.append(v-b*(1-alt)-fee)
    ensure(min(slacks) >= 0, "small auction")
    edges, coeff = auction_cycle()
    tiny = []
    for lists in it.product(((0,1),(1,0)),repeat=4):
        tiny.append(match(lists[:2], lists[2:]))
    def before_after(a,b,fake):
        return packed((queue(a,b)[1][0],queue(a,[fake]+b[1:])[1][0]))
    xy = [(0,1),(1,0)]
    full_a = [(0,1,2),(0,1,2),(1,0,2)]
    full_b = [(2,0,1),(0,2,1),(0,1,2)]
    # Ordered support sets: identity 2 tries both. Keep its first vote when locked.
    zero, one = {0,1,2}, {2,3,4}
    ans = dict(even_winner=champion(("01","10")), cycle_winner=champion(c),
               cycle_support=packed(duel(c,a,b) for a,b in it.pairwise("0120")),
               binary_profiles=len(binary), binary_profitable=sum(map(binary_gain,binary)),
               equal_loser_gain=Q(min(4,3)-min(4,2),2), joint_gain=packed([joint]*2),
               solo_gain=packed([solo]*2), entry_revenue=packed([revenue(5,6),revenue(5,6,6)]),
               small_slacks=len(slacks), small_min=min(slacks), larger_constants=packed(edges),
               larger_coefficients=packed(coeff), larger_sum=sum(edges), trade_subsidy=Q(2,3)-Q(1,2),
               pair_markets=len(tiny), full_pair_gainers=sum(t["full_mask"].bit_count() for t in tiny),
               any_pair_gainers=sum(t["receiver_mask"].bit_count() for t in tiny),
               crossed_partners=before_after(xy,xy[::-1],(1,)),
               complete_partners=before_after(full_a,full_b,(2,1,0)),
               greedy_blocks=match([xy[0]]*2,[xy[1]]*2)["greedy_blocks"],
               split_votes=packed((len(zero),len(one))), locked_votes=packed((len(zero),len(one-zero))))
    for f in range(1,4):
        minima = [3*f+1, 2*f+1, 2*f+1]
        for mode, low in zip(("byz","locked","crash"), minima):
            ensure(low == min(row["n"] for row in grid if row["mode"] == mode and row["f"] == f
                              and row["conflicting"] == 0 and row["live"]), "minimum")
        ans["minima_f"+str(f)] = packed(minima)
    return [dict(check=key,result=value) for key,value in ans.items()]


@cache
def exact(k, distance):
    # Direct enumeration of fair signs, counting both tails including the observed one.
    tail = sum(abs(sum(x)) >= distance for x in it.product((-1,1), repeat=k))
    return Q(tail,1 << k)


def tests(means, definitions):
    rows = []
    for name,a,b,role in definitions:
        diffs = [row[a]-row[b] for row in means]
        positive = len([z for z in diffs if z > 0])
        negative = len([z for z in diffs if z < 0])
        left = sum(row[a] for row in means)/16
        right = sum(row[b] for row in means)/16
        rows.append(dict(name=name,role=role,left=left,right=right,delta=sum(diffs)/16,
                         wins=positive,ties=diffs.count(0),reversals=negative,
                         p=exact(positive+negative,abs(positive-negative))))
    # At a tied p the largest Holm multiplier is the number at least that extreme in rank.
    for row in rows:
        row["holm"] = min(Q(1),max(p*sum(r["p"] >= p for r in rows)
                                   for p in {z["p"] for z in rows if z["p"] <= row["p"]}))
        row["reject"] = int(20*row["holm"] <= 1)
    return rows


def verify(folder):
    data = (ROOT/"PREREGISTRATION.json").read_bytes()
    ensure(hashlib.sha256(data).hexdigest() == DIGEST, "registration digest")
    ensure((ROOT/"PREREGISTRATION.sha256").read_text() == DIGEST+"  PREREGISTRATION.json\n", "seal")
    spec = json.loads(data)
    definitions = spec["contrasts"]
    ensure(spec["seeds"] == list(range(42101,42117)) and spec["cases_per_seed_per_pillar"] == 64
           and len(definitions) == 20, "sample sizes")
    print("registration", DIGEST)
    grid = thresholds()
    compare(folder,"quorums",grid)
    compare(folder,"boundaries",witnesses(grid))
    means = {s:dict(seed=s) for s in spec["seeds"]}
    fields = sorted(set(it.chain.from_iterable(row[1:3] for row in definitions)))
    for idx, (name, func) in enumerate((("judges",election),("slots",routing),
                                        ("dispatch",markets),("verifiers",panels)),1):
        rows = []
        for s in means:
            r = random.Random(10*s+idx)
            chunk = [dict(seed=s, case=j, **func(r,j)) for j in range(64)]
            rows.extend(chunk)
            for key in fields:
                if key in chunk[0]:
                    nums = [Q(case[key]) for case in chunk if case[key] != ""]
                    ensure(len(nums) == (32 if key in ("complete_gain","any_gain_full_market") else 64),
                           "denominator")
                    means[s][key] = sum(nums)/len(nums)
        compare(folder,name,rows)
    rows = [dict(seed=s, **{k:means[s][k] for k in fields}) for s in means]
    compare(folder,"seed_metrics",rows)
    compare(folder,"contrasts",tests(rows,definitions))
    ensure({p.stem for p in folder.glob("*.csv")} ==
           {"boundaries","quorums","judges","slots","dispatch","verifiers","seed_metrics","contrasts"},
           "unexpected CSV set")
    print("Independent reconstruction passed. All fields, all rows and all exact tests agree.")


if __name__ == "__main__":
    verify(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT)
