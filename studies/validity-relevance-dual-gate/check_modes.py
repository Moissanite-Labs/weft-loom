"""Reconstruct every prediction, derive a second cost ledger and recheck the statistical family."""
import ast
from collections import Counter, defaultdict
import csv
from fractions import Fraction as F
import json
from math import comb
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from study import (ARMS, PANELS, ROOT, calibration, calibrate, digest, flatten, packed,
                   predict, pretrain, registration, require, sharpen, sign, suites, dot)


def read(name):
    with (ROOT/name).open(newline='') as f:
        return list(csv.DictReader(f))


def graph_cost(pkt, binding):
    if not pkt.declared:
        return 1
    blocks = []
    for k,(a,b,z) in enumerate(pkt.edges):
        if z is None:
            return 3+6*k
        touched = [v for v in blocks if a in v or b in v]
        blocks = [v for v in blocks if v not in touched] + [set((a,b)).union(*touched)]
    n = sum(map(len,blocks))
    linked = any(set(pkt.declared) <= v for v in blocks)
    return 16*len(pkt.edges)+6*n+2*len(blocks)+5+3*linked+7*binding


def verify_parameters(seed, arms, table, earlier, val):
    initial = pretrain(earlier)
    prob = calibrate(val)
    for arm in ARMS:
        row = table[seed,arm]
        w = arms[arm]
        require(len(w)==int(row['count'])==15 and len(packed(w))==120,'parameter ledger')
        require(row['pretrained']==digest(packed(initial)), 'start bank')
        require(row['after_fit']==row['after_test']==digest(packed(w[:8])), 'test freeze')
        require(row['fitted_all']==row['tested_all']==digest(packed(w)), 'adapter freeze')
        require((initial==tuple(w[:8]))==(arm!='joint')==bool(int(row['frozen'])), 'placement')
        if arm!='soft':
            require(tuple(w[8:])==prob, 'calibration')


def verify_tests(reg, counter):
    results = read('primary.csv')
    family = reg['primary']['family']
    require([[x['subset'],x['rival']] for x in results] == family, 'test omission')
    ps = []
    for r in results:
        diffs = [counter[k,r['subset'],'dual']-counter[k,r['subset'],r['rival']]
                 for k in reg['seeds']]
        w,l = sum(d>0 for d in diffs),sum(d<0 for d in diffs)
        n = w+l
        p = F(sum(comb(n,j) for j in range(n+1) if abs(2*j-n)>=abs(w-l)),2**n)
        require((int(r['gain']),int(r['wins']),int(r['losses']),int(r['ties']),F(r['raw']))
                == (sum(diffs),w,l,len(diffs)-n,p), 'sign probability')
        ps.append(p)
    for p,row in zip(ps,results,strict=True):
        adj = min(1,max(q*sum(t>=q for t in ps) for q in ps if q<=p))
        require(F(row['adjusted'])==adj, 'Holm probability')
        balance = int(row['wins'])-int(row['losses'])
        d = ('win' if balance>0 else 'loss') if adj<=F(1,20) and balance*int(row['gain'])>0 else 'open'
        require(row['decision']==d, 'decision')
    print(len(results),'paired sign tests and Holm decisions')


def verify_stress():
    stress = json.loads((ROOT/'stress.json').read_text())
    seen = set()
    for row in stress['rows']:
        key = tuple(row[k] for k in ('context','calibration_noise','outcome_noise','prevalence','tau'))
        require(key not in seen, 'duplicate cell')
        seen.add(key)
        d,a,b,t,e,x,y = (F(row[k]) for k in
            ('prevalence','alpha','beta','tau','dual_error','dense_error','valid_error'))
        require(F(row['switch_error']) == a*d + b*(1-d), 'weighted risk')
        if row['context']=='neutral':
            require(a+b==1, 'information leak')
        require((t!=0 or e==y) and (t!=1 or e==x),'constant thresholds')
    require(len(seen)==399 and stress['per_class']==2304, 'stress coverage')
    print(len(seen),'stress cells')


def run():
    for p in ROOT.rglob('*.py'):
        require(not any(isinstance(node,ast.Assert) for node in ast.walk(ast.parse(p.read_text()))),
                'optimisation-sensitive syntax')
    reg = registration()
    weights = json.loads((ROOT/'weights.json').read_text())
    table = {(int(row['seed']),row['arm']):row for row in read('parameters.csv')}
    require(len(table)==112,'hash ledger')
    cases = iter(read('cases.csv'))
    tallies = defaultdict(Counter)
    counter = Counter()
    counts = Counter()
    for seed in reg['seeds']:
        arms = weights[str(seed)]
        earlier, val = suites(seed,True),calibration(seed)
        verify_parameters(seed,arms,table,earlier,val)
        held = suites(seed)
        prior = {s.packet.x for s in flatten(earlier)+val}
        require(prior.isdisjoint(s.packet.x for s in flatten(held)), 'test split')
        for panel in PANELS:
            for group, data in held.items():
                for index,s in enumerate(data):
                    row = next(cases)
                    pkt = s.packet
                    require((int(row['seed']),row['panel'],row['suite'],int(row['index']),
                             int(row['y']),int(row['bit']),int(row['relevant']),row['kind'],
                             int(row['marker']),int(row['depth']),row['input_sha256']) ==
                            (seed,panel,group,index,s.y,s.bit,s.relevant,s.kind,pkt.marker,
                             s.depth,digest(repr(pkt).encode())), 'packet replay')
                    n = len(pkt.edges)
                    m = sum(isinstance(z,tuple) for _,_,z in pkt.edges)
                    basic = 7*(m+1)
                    target = basic+40+(40*n+96 if panel=='total' else 0)
                    extras = dict(dense=1,valid=4,bound=5,dual=8,joint=8,oracle=6,soft=2)
                    no_bind,bind = graph_cost(pkt,False),graph_cost(pkt,True)
                    for a in ARMS:
                        out = predict(a,arms[a],s,panel)
                        expected_f = basic+5+22*(a=='soft')+out.degree
                        expected_l = n+m+3+extras[a]
                        if a!='dense':
                            expected_l += no_bind if a in ('valid','oracle') else bind
                        require((out.arithmetic,out.logic)==(expected_f,expected_l), 'cost formula')
                        require(expected_f + (expected_l if panel=='total' else 0)==target,
                                'panel budget')
                        require((int(row[a+'_degree']),int(row[a+'_write']),row[a+'_score']) ==
                                (out.degree,out.write,float(out.score).hex()), 'score replay')
                        if a=='dual':
                            require((out.route.value,out.route.reason,int(out.route.bound),
                                     int(out.route.valid),out.probability)==(int(row['route']),
                                     row['reason'],int(row['bound']),int(row['valid']),float(row['p'])),
                                    'trace replay')
                        if out.write==0 and a!='dense':
                            w = arms[a]
                            ref = (1-w[11+pkt.marker])*sharpen(dot(w[:4],pkt.x),out.degree)
                            require(packed([ref])==packed([out.score]),'scheduled fallback')
                            counts['fallbacks'] += 1
                        hit = int(sign(out.score)==s.y)
                        tallies[panel,seed,group,a].update(n=1,correct=hit,arithmetic=expected_f,
                                                         logical=expected_l,total=expected_f+expected_l)
                        counts['scores'] += 1
                        if panel=='arithmetic':
                            counter[seed,group,a] += hit
                            if group in ('C','D3'):
                                counter[seed,'mix',a] += hit
                            if group=='D3' and pkt.marker!=0:
                                counter[seed,'marked',a] += hit
    require(next(cases,None) is None, 'extra rows')
    aggregate = defaultdict(Counter)
    for name in ('by_seed.csv','totals.csv'):
        for r in read(name):
            if r['subset'] not in held:
                continue
            p,g,a = r['panel'],r['subset'],r['arm']
            if 'seed' in r:
                stats = tallies.pop((p,int(r['seed']),g,a))
                aggregate[p,g,a].update(stats)
            else:
                stats = aggregate.pop((p,g,a))
            require(all(int(r[k])==value for k,value in stats.items()),'aggregation')
    require(not tallies and not aggregate, 'missing summary')
    print(len(table),'weight ledgers,',counts['scores'],'outputs,',counts['fallbacks'],'closed routes')
    verify_tests(reg,counter)
    verify_stress()
    print('Packet budgets, fitted scalars, held-out calibration and syntax checks passed')


if __name__ == '__main__':
    run()
