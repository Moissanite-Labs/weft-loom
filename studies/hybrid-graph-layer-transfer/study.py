"""Run the frozen experiment and write all raw and aggregate tables."""
import argparse
import math
import sys
from collections import defaultdict
from fractions import Fraction as F
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import ROOT, protocol, require, write
from sequence import boundaries, sequence
from graphs import graphs
from interface import interfaces

NAMES = ('boundary','trace','sequence','graphs','interface','stress','pairs','primary','summary')


def mean(values):
    values = list(values)
    return F(sum(values), len(values))


def summarize(t, seeds, family):
    accum = defaultdict(list)

    def store(seed, name, a, b):
        accum[name].append(a-b)
        t['pairs'].append(dict(seed=seed, comparison=name, left=a, right=b, difference=a-b))

    def metric(section, cell, name, numerator, denominator):
        t['summary'].append(dict(section=section, cell=cell, measure=name,
                                  numerator=numerator, denominator=denominator,
                                  value=F(numerator, denominator)))

    for seed in seeds+[None]:
        def subset(table):
            return [r for r in t[table] if seed is None or r['seed'] == seed]
        sq, gr, wi, st = map(subset, ('sequence','graphs','interface','stress'))
        clean = [r for r in gr if r['mode'] not in ('noisy','odd')]
        soft = [r for r in gr if r['mode'] == 'noisy']
        def accuracy(key, depth):
            return mean(r[key] == r['truth'] for r in sq if r['L'] == depth)
        def correct(key):
            return mean(r[key] == bool(r['minimum']) for r in clean)
        def recovery(key):
            return F(sum(r[key] for r in soft), sum(r['queries'] for r in soft))
        def wide(m, kind):
            return mean(r['accuracy'] for r in wi if r['k'] == 7 and r['M'] == m and r['kind'] == kind)
        if seed is not None:
            for name, a, b, L in [('parallel_pure','product','pure',128),
                    ('parallel_series','product','series',128),('series_pure','series','pure',128),
                    ('filter_rigid','filter','rigid',32),('vote_rigid','vote','rigid',32)]:
                store(seed, name, accuracy(a,L), accuracy(b,L))
            store(seed,'audit_soft',correct('audit_bad'),correct('soft_bad'))
            store(seed,'lp_greedy',mean(r['lp'] for r in clean),mean(r['greedy'] for r in clean))
            store(seed,'soft_hard',recovery('bp_hits'),recovery('fallback'))
            for kind in ('deterministic','private'):
                store(seed, 'full_'+kind, wide(128,kind), wide(127,kind))
            store(seed, 'full_xor', F(1), 1-mean(r['rate'] for r in st if r['case']=='unequal' and r['bits']==7))
            continue
        for group in ('all','Z2','Z3','S3'):
            for L in (1,6,32,128):
                rows = [r for r in sq if r['L']==L and group in ('all',r['group'])]
                for key in ('product','pure','series','rigid','vote','filter'):
                    metric('sequence',group+'_'+str(L),key,sum(r[key]==r['truth'] for r in rows),len(rows))
                metric('sequence',group+'_'+str(L),'brier',sum(r['token_brier'] for r in rows),len(rows))
        for group in ('all','Z2','S3'):
            rows = [r for r in clean if group in ('all',r['group'])]
            for key in ('audit_bad','soft_bad','greedy'):
                metric('clean',group,key,sum(bool(r[key])==bool(r['minimum']) for r in rows),len(rows))
            for key in ('lp','greedy','minimum'):
                metric('bound',group,key,sum(r[key] for r in rows),len(rows))
                metric('tight',group,key,sum(r[key]==r['minimum'] for r in rows),len(rows))
            rows = [r for r in soft if group in ('all',r['group'])]
            for key in ('bp_hits','covered','hard_hits','fallback','posterior_hits'):
                metric('noisy',group,key,sum(r[key] for r in rows),sum(r['queries'] for r in rows))
            if sum(r['covered'] for r in rows):
                metric('noisy',group,'selective',sum(r['hard_hits'] for r in rows),sum(r['covered'] for r in rows))
        for kind in ('deterministic','private','public_xor'):
            for scope in ('below','full'):
                rows = [r for r in wi if r['kind']==kind and (r['M']==2**r['k'])==(scope=='full')]
                if rows:
                    metric('interface',scope,kind+'_zero_error',sum(r['error']==0 for r in rows),len(rows))
        for task in ('all','equality','disjointness','fan_connectivity'):
            for m, kind in [(127,'deterministic'),(127,'private'),(128,'deterministic'),(8,'public_xor')]:
                rows = [r for r in wi if r['k']==7 and r['M']==m and r['kind']==kind and task in ('all',r['task'])]
                metric('accuracy',task,kind+str(m),sum(r['accuracy'] for r in rows),len(rows))
        for task, case, b in sorted(set((r['task'],r['case'],r['bits']) for r in st)):
            rows = [r for r in st if (r['task'],r['case'],r['bits'])==(task,case,b)]
            metric('stress',task+'_'+case,str(b),sum(r['errors'] for r in rows),sum(r['trials'] for r in rows))
    require(set(accum) == {k for k, desc in family} and len(accum)==len(family), 'family')
    results = []
    for key, diffs in accum.items():
        require(len(diffs)==len(seeds), 'missing pair')
        w, l = sum(x>0 for x in diffs), sum(x<0 for x in diffs)
        p = min(F(1), F(2*sum(math.comb(w+l,i) for i in range(min(w,l)+1)),2**(w+l)))
        results.append(dict(comparison=key, wins=w, losses=l, ties=len(diffs)-w-l, mean=mean(diffs), p=p))
    adj = F(0)
    for i, row in enumerate(sorted(results,key=lambda x:(x['p'],x['comparison']))):
        adj = min(F(1),max(adj,(len(results)-i)*row['p']))
        row.update(rank=i+1, holm=adj, reject=int(adj<=F(1,20)))
        t['primary'].append(row)


def run(out):
    spec = protocol()
    out.mkdir(exist_ok=True, parents=True)
    tables = defaultdict(list)
    boundaries(tables)
    for seed in spec['seeds']:
        sequence(seed, spec['sequence'], tables)
        graphs(seed, spec['graphs'], tables)
        interfaces(seed, spec['interface'], tables)
    summarize(tables, spec['seeds'], spec['primary'])
    for name in NAMES:
        write(out, name, tables[name])
        print(name, len(tables[name]))


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', type=Path, default=ROOT)
    run(ap.parse_args().out)
