"""Small-instance exhaustive oracle independent of the propagation algorithm."""
from fractions import Fraction as F
from itertools import product, combinations, combinations_with_replacement
from math import prod
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from study import (registration, require, solve, suites, pretrain, joint_loss, stream,
                   decode, calibrate, calibration, infer)


def graph_oracle():
    graphs = queries = accepted = 0
    for n in (3,4):
        nodes = range(n)
        pairs = combinations_with_replacement(nodes,2) if n == 3 else combinations(nodes,2)
        possible = [(a,b,v) for a,b in pairs for v in (-1,1)]
        assignments = list(product((-1,1), repeat=n))
        for mask in range(1 << len(possible)):
            edges = [e for i,e in enumerate(possible) if (mask >> i) & 1]
            potentials = [p for p in assignments if all(p[a]*p[b]==v for a,b,v in edges)]
            cuts = [p for p in assignments if all(p[a]==p[b] for a,b,_ in edges)]
            graphs += 1
            for a,b in product(nodes,repeat=2):
                queries += 1
                linked = all(p[a]==p[b] for p in cuts)
                out = solve(edges,(a,b),(a,b))
                require(out.valid == (bool(potentials) and linked), 'colouring')
                require(out.bound == linked, 'cut')
                if out.valid:
                    accepted += 1
                    require(all(p[a]*p[b]==out.value for p in potentials),'path value')
                    wrong = solve(edges,(a,b),(a,(b+1)%n))
                    require(wrong.valid and not wrong.bound,'alien endpoint')
    print(f'{graphs} signed graphs, {queries} endpoint queries, {accepted} valid')
    for length in range(1,12):
        for labels in product((-1,1),repeat=length):
            loop = [(i,(i+1)%length,e) for i,e in enumerate(labels)]
            require(solve(loop,(0,0),(0,0)).valid == (prod(labels)==1),'closed path')
    for missing in ([],[(0,1,None)],[(0,1,0)],[(0,1,2)],[(2,3,1)]):
        require(not solve(missing,(0,1),(0,1)).valid,'incomplete')
    print('4094 labelled loops and 5 missing or malformed inputs')


def check_cases(seeds):
    total = invalid = flips = 0
    for seed in seeds:
        sets = suites(seed)
        bank = pretrain(suites(seed,True))
        weights = bank + calibrate(calibration(seed))
        for subset in ('A','C','D3','D12'):
            for row in sets[subset]:
                pkt = row.packet
                true = [(a,b,e if z is not None else None)
                        for (a,b,z),e in zip(pkt.edges,row.signs,strict=True)]
                renamed = [(63-b,63-a,e) for a,b,e in reversed(true)]
                q1,q2 = (tuple(63-i for i in q) for q in (pkt.declared,pkt.request))
                ref = solve(renamed,q1,q2)
                total += 1
                if subset == 'D12':
                    invalid += int(not ref.valid)
                    require(not (ref.valid and ref.bound),'structural attack')
                    continue
                product_label = prod(row.signs[i] for i in row.route)
                require(ref.valid and ref.bound and ref.value==product_label,'permutation')
                y = (product_label if pkt.exact else row.bit*product_label
                     if subset=='C' else row.bit)
                require(y==row.y,'latent target')
                if subset=='C':
                    inputs = list(decode(pkt,bank[4:]))
                    out = infer('dual',weights,pkt,'arithmetic')
                    i = row.route[0]
                    a,b,e = inputs[i]
                    inputs[i] = (a,b,-e)
                    require(solve(inputs,pkt.declared,pkt.request).value==-out.route.value,
                            'path intervention')
                    flips += 1
    print(f'{total} renamed and reversed packets, {invalid} invalid, {flips} route flips')


def gradients():
    seed = 731
    train = suites(seed,True)
    r = stream(seed,'finite-difference')
    w = [v*.47 for v in pretrain(train)] + [r.uniform(-1,1) for _ in range(7)]
    delta = 1e-6
    maximum = 0.
    count = 0
    for s in train['C'][::5]+train['D3'][::4]+train['B'][:2]+train['D12'][:2]:
        _, deriv = joint_loss(w,s)
        for i,expected in enumerate(deriv):
            plus, minus = list(w), list(w)
            plus[i] += delta
            minus[i] -= delta
            value = (joint_loss(plus,s)[0]-joint_loss(minus,s)[0])/(2*delta)
            maximum = max(maximum, abs(value-expected))
            count += 1
    require(maximum < 2e-8,'gradient')
    print(f'{count} gradient coordinates, maximum absolute gap {maximum:.3g}')


def risk_oracle():
    cases = 0
    for r,d in product(range(1,10),repeat=2):
        for fn,fp in product(range(r+1),range(d+1)):
            alpha,beta = F(fp,d), F(fn,r)
            loss = r*beta+d*alpha
            require(loss==fn+fp, 'rational risk')
            win = loss < min(r,d)
            require(win == (d*alpha < r*(1-beta) and r*beta < d*(1-alpha)), 'mixture')
            require(not win or alpha+beta < 1, 'signal')
            cases += 1
    checks = 0
    for bins in product(((1,1),(2,1),(1,2),(0,1),(1,0)), repeat=3):
        for k in range(5):
            threshold = [4*r >= k*(r+d) for r,d in bins]
            def counts(rule):
                return (sum(z[0] for z,f in zip(bins,rule,strict=True) if not f),
                        sum(z[1] for z,f in zip(bins,rule,strict=True) if f))
            u,v = counts(threshold)
            for rule in product((False,True),repeat=3):
                fn,fp = counts(rule)
                require((4-k)*u+k*v <= (4-k)*fn+k*fp, 'Bayes')
                require(k==4 or fp>v or u<=fn,'fixed alarm cap')
                checks += 1
    print(f'{cases} rate tables and {checks} threshold comparisons')


if __name__ == '__main__':
    reg = registration()
    graph_oracle()
    check_cases(reg['seeds'])
    gradients()
    risk_oracle()
