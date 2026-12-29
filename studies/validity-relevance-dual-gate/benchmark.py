"""Run registered study and write all individual outcomes before aggregation."""
import csv
from collections import Counter, defaultdict
from fractions import Fraction as F
from math import comb, prod
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from study import (ARMS, PANELS, ROOT, digest, dump, fit, flatten, packed, predict,
                   registration, require, sign, suites)


def csv_rows(name, rows):
    with (ROOT / name).open('w', newline='') as out:
        writer = csv.DictWriter(out, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


def signs(delta):
    w = sum(d > 0 for d in delta)
    l = sum(d < 0 for d in delta)
    n = w+l
    p = min(F(1), F(2*sum(comb(n, i) for i in range(min(w, l)+1)), 2**n))
    return dict(gain=sum(delta), wins=w, losses=l, ties=len(delta)-n, raw=p)


def holm(family, seeds, hits):
    require(len(family) <= 16, 'primary family')
    tests = []
    for subset, rival in family:
        ds = [hits[seed, subset, 'dual']-hits[seed, subset, rival] for seed in seeds]
        tests.append(dict(subset=subset, rival=rival, **signs(ds)))
    adj = F(0)
    for i, row in enumerate(sorted(tests, key=lambda x: x['raw'])):
        adj = min(F(1), max(adj, row['raw']*(len(tests)-i)))
        balance = row['wins']-row['losses']
        row.update(raw=str(row['raw']), adjusted=str(adj),
                   decision=('win' if balance > 0 else 'loss')
                   if adj <= F(1, 20) and row['gain']*balance > 0 else 'open')
    return tests


def groups_of(suite, s):
    yield suite
    if suite in ('C', 'D3'):
        yield 'mix'
        if suite == 'D3':
            yield 'silent' if s.packet.marker == 0 else 'marked'
        else:
            yield 'C_silent' if s.packet.marker == 0 else 'C_marked'
            yield 'depth_'+str(s.depth)
    if suite == 'D12':
        yield s.kind
        yield 'D2' if s.kind in ('split', 'disjoint') else 'D1'


def run():
    reg = registration()
    seeds = reg['seeds']
    summaries = defaultdict(Counter)
    hashes, records, cases, weights = [], [], [], {}
    hits, ceiling = Counter(), Counter()
    calibration = defaultdict(Counter)
    for seed in seeds:
        arms, initial, earlier, val = fit(seed)
        weights[seed] = arms
        before = {k:digest(packed(w)) for k, w in arms.items()}
        after_fit = {k:digest(packed(w[:8])) for k, w in arms.items()}
        test = suites(seed)
        require(not earlier.intersection(s.packet.x for s in flatten(test)), 'split overlap')
        unique = [s.packet.x for name, group in test.items() if name != 'D3' for s in group]
        require(len(unique) == len(set(unique)), 'unplanned reuse')
        for item in val:
            calibration['validation', item.packet.marker]['n'] += 1
            calibration['validation', item.packet.marker]['positive'] += int(item.relevant)
        for j, (s, t) in enumerate(zip(test['C'], test['D3'])):
            require(s.packet.edges == t.packet.edges and s.packet.x == t.packet.x and
                    s.packet.request == t.packet.request, 'broken twin')
            if j < 32:
                require(s.packet == t.packet, 'silent context')
                ceiling['pairs'] += 1
                ceiling['opposite'] += int(s.y != t.y)
        for panel in PANELS:
            twins = {}
            for suite, batch in test.items():
                for j, s in enumerate(batch):
                    results = {a:predict(a, arms[a], s, panel) for a in ARMS}
                    budgets = {o.arithmetic + (o.logic if panel == 'total' else 0)
                               for o in results.values()}
                    require(len(budgets) == 1, 'unmatched packet')
                    dense = results['dense']
                    d = results['dual']
                    require(d.route.valid == (suite in ('A', 'C', 'D3') or s.kind in
                            ('disjoint', 'split')), 'validity classification')
                    require((d.route.valid and d.route.bound) == (suite in ('A','C','D3')),
                            'binding classification')
                    if j < 32 and suite in ('C', 'D3'):
                        blind = tuple((a, packed([o.score]), o.write) for a, o in results.items()
                                      if a != 'oracle')
                        if suite == 'C':
                            twins[j] = blind
                        else:
                            require(twins[j] == blind, 'silent information leak')
                    row = dict(seed=seed, panel=panel, suite=suite, index=j, kind=s.kind,
                               depth=s.depth, marker=s.packet.marker, y=s.y, bit=s.bit,
                               relevant=int(s.relevant), valid=int(d.route.valid),
                               bound=int(d.route.bound), reason=d.route.reason, route=d.route.value,
                               input_sha256=digest(repr(s.packet).encode()))
                    for arm, o in results.items():
                        hit = int(sign(o.score) == s.y)
                        same = packed([o.score]) == packed([dense.score])
                        fallback = o.write == 0 and arm != 'dense'
                        if fallback:
                            require(packed([o.score]) == packed([o.fallback]), 'fallback drift')
                            if arm != 'joint' and panel == 'arithmetic':
                                require(same, 'shared readout drift')
                        row.update({arm+'_score':float(o.score).hex(), arm+'_write':o.write,
                                    arm+'_degree':o.degree})
                        inc = dict(n=1, correct=hit, writes=int(o.write == 1),
                                   same_bytes=int(same), same_sign=int(sign(o.score)==sign(dense.score)),
                                   fallbacks=int(fallback), drift=int(fallback and not same),
                                   arithmetic=o.arithmetic, logical=o.logic,
                                   total=o.logic+o.arithmetic)
                        if suite in ('C', 'D3'):
                            correct_path = prod(s.signs[k] for k in s.route)
                            inc.update(cues=len(s.signs),
                                       edge_hits=sum(z == y for (_, _, z), y in
                                        zip(o.edge_hits_input, s.signs, strict=True)),
                                       route_hits=int(o.route is not None and o.route.value==correct_path))
                        for group in groups_of(suite, s):
                            summaries[panel, seed, group, arm].update(inc)
                            if panel == 'arithmetic':
                                hits[seed, group, arm] += hit
                    if panel == 'arithmetic' and suite in ('C', 'D3'):
                        b = calibration['test', s.packet.marker]
                        b['n'] += 1
                        b['positive'] += int(s.relevant)
                        b['brier_sum'] += (d.probability-s.relevant)**2
                        b['prob_sum'] += d.probability
                        row['p'] = d.probability
                        g, f = sign(results['valid'].score), sign(dense.score)
                        if g != f:
                            k = 'opportunity' if g == s.y else 'hazard'
                            ceiling[k] += 1
                            ceiling[k+'_errors'] += int(d.write != (g == s.y))
                    else:
                        row['p'] = d.probability
                    cases.append(row)
        for a, w in arms.items():
            after = digest(packed(w[:8]))
            require(digest(packed(w)) == before[a], 'test-time fitting')
            require(a == 'joint' or initial == after_fit[a] == after, 'hash mismatch')
            hashes.append(dict(seed=seed, arm=a, count=len(w), frozen=int(a!='joint'),
                               pretrained=initial, after_fit=after_fit[a], after_test=after,
                               fitted_all=before[a], tested_all=digest(packed(w))))
    totals = defaultdict(Counter)
    for (panel, seed, group, arm), c in summaries.items():
        totals[panel, group, arm].update(c)
        records.append(dict(panel=panel, seed=seed, subset=group, arm=arm, **c))
    for row in records:
        for key in ('cues','edge_hits','route_hits'):
            row.setdefault(key, 0)
    grouped = [dict(panel=p, subset=s, arm=a, **c) for (p,s,a),c in totals.items()]
    for row in grouped:
        for key in ('cues','edge_hits','route_hits'):
            row.setdefault(key, 0)
    tests = holm(reg['primary']['family'], seeds, hits)
    def count(subset, arm='dual'):
        return totals['arithmetic', subset, arm]
    def win(subset, arm):
        return next(t['decision']=='win' for t in tests if
                    t['subset']==subset and t['rival']==arm)
    c = ceiling
    require(c['pairs']==512, 'pair count')
    c['label_ceiling'] = 2*c['pairs']-c['opposite']
    c['switch_ceiling'] = c['pairs']
    require(count('mix')['correct'] == count('mix','dense')['correct']+
            c['opportunity']-c['opportunity_errors']-c['hazard_errors'], 'risk identity')
    checks = {
        'A': count('A')['correct']==1024,
        'G1': count('B')['same_bytes']==1024 and count('B')['writes']==0,
        'G2': win('C','dense'),
        'G3a': count('D12')['writes']==0 and count('D1','valid')['writes']==0 and
               count('D2','valid')['writes']==512 and count('D2','bound')['writes']==0 and
               count('C','bound')['writes']==1152 and count('A','bound')['writes']==1024,
        'G3b': win('marked','bound') and win('mix','dense') and win('mix','valid'),
        'placement': win('mix','joint'),
        'full_dominance': all(win('mix', k) for k in ('dense','valid','bound','soft','joint'))
    }
    for name, rows in [('cases',cases),('parameters',hashes),('by_seed',records),
                       ('totals',grouped),('primary',tests)]:
        csv_rows(name+'.csv',rows)
    dump('weights.json', weights)
    dump('results.json',dict(registration=digest((ROOT/'PREREGISTRATION.json').read_bytes()),
         checks=checks, counts=c, calibration={f'{k}/{m}':v for (k,m),v in calibration.items()}))
    print(json_summary(checks, c))


def json_summary(checks, counts):
    return ' '.join(f'{k}={v}' for row in (checks, counts) for k,v in row.items())


if __name__ == '__main__':
    run()
