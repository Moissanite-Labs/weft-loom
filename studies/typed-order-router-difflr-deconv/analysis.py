"""Shared estimator and prospectively specified scoring. No torch dependency."""
import hashlib
import json
import math
import os
from pathlib import Path
from statistics import mean,stdev

ROOT=Path(__file__).resolve().parent


def seal():
    raw=(ROOT/'PREREGISTRATION.json').read_bytes()
    digest=hashlib.sha256(raw).hexdigest()
    if digest!=(ROOT/'PREREGISTRATION.sha256').read_text().split()[0]:
        raise ValueError('Protocol hash mismatch')
    return json.loads(raw),digest


def eb(y2,blank2):
    return blank2/max(y2-blank2,1e-12)


def write_json(path,obj):
    tmp=path.with_suffix('.tmp')
    with tmp.open('w') as f:
        json.dump(obj,f,sort_keys=True,allow_nan=False,separators=(',',':'))
        f.write('\n')
        f.flush()
        os.fsync(f.fileno())
    tmp.replace(path)


def verdict(gates,substantive):
    if all(gates.values()):
        return 'PASS'
    return 'PARTIAL' if any(gates[k] for k in substantive) else 'FALSIFIED'


def load_runs(folder):
    plan,digest=seal()
    def read(stem):
        d=json.loads((folder/(stem+'.json')).read_text())
        if d['prereg_sha256']!=digest:
            raise ValueError('Broken provenance')
        return d
    return {k:[read(f'{k}_{s}') for s in plan['protocol']['seeds']] for k in (*'ABCD','router')}


def gpu_verdict(folder):
    plan,_=seal()
    data=load_runs(folder)
    seeds=plan['protocol']['seeds']
    n=len(seeds)*plan['streams']['test_per_class_per_length']
    g1,g2,exp1,arms={},{},{},{}
    for key in map(str,plan['streams']['test_lengths']):
        audits=[r['lengths'][key] for r in data['router']]
        row={}
        for k in ('typed','pooled'):
            cm=[a[k+'_confusion'] for a in audits]
            row[k+'_router']=sum(mat[j][j] for mat in cm for j in range(4))/(4*n)
        for k in ('typed','pooled','neural'):
            rates=[mean(r['lengths'][key][k][j] for r in data['A']) for j in range(4)]
            row[k+'_acc']=rates
            row[k+'_algo']=mean(rates[1:])
        g1['router_'+key]=row['typed_router']>=.95
        g1['pooled_'+key]=row['pooled_router']==.5
        if key in ('128','256'):
            g1['hybrid_'+key]=row['typed_algo']>=.95
            g1['neural_'+key]=row['neural_algo']<.25
        for label,chance in [('reach_hits',.5),('s4_null',1/48),('s5_null',1/120)]:
            hits=sum(a['null'][label] for a in audits)
            row[label]=hits
            g1[label+'_'+key]=abs(hits-n*chance)<=4*math.sqrt(n*chance*(1-chance))+1
        for label in ['dag_hits','topology_hits','s4_clean','s5_clean']:
            row[label]=sum(a['null'][label] for a in audits)
            g1[label+'_'+key]=row[label]==n
        exp1[key]=row
    for arm in 'ABCD':
        runs=data[arm]
        a={k:mean(r[k] for r in runs) for k in
           ('nll','steps','tokens','energy_tok_per_j','energy_j_per_tok','energy_wh_run',
            'nvml_avg_power_w','fp_residual','kick_gain','old_only','second_increment')}
        a['nll_sd']=stdev(r['nll'] for r in runs)
        for key in ('128','256'):
            a[key]=mean(mean(r['lengths'][key]['typed' if arm=='D' else 'neural'][1:]) for r in runs)
        arms[arm]=a
    g2['C_below_B']=arms['C']['nll']<arms['B']['nll']
    g2['C_at_most_A']=arms['C']['nll']<=arms['A']['nll']
    g2['D_at_most_A']=arms['D']['nll']<=arms['A']['nll']
    for k in ('128','256','energy_tok_per_j'):
        g2['D_above_A_'+k]=arms['D'][k]>arms['A'][k]
    g2['shock']=all(r['birth']['shock']<1e-5 for k in 'BCD' for r in data[k])
    g2['timing']=all(abs(r['elapsed_s']-45)<=.1 and abs(r['phase_boundary_s']-18)<=.1
                     for k in 'ABCD' for r in data[k])
    g2['nvml']=all(r['sample_count']>2 and r['energy_wh_run']>0 for k in 'ABCD' for r in data[k])
    wins={a+'_below_'+b:sum(x['nll']<y['nll'] for x,y in zip(data[a],data[b]))
          for a,b in ('CB','CA','DA','BA')}
    return dict(exp1=exp1,arms=arms,gates1=g1,gates2=g2,paired_wins=wins,
                verdict1=verdict(g1,['router_128','router_256','hybrid_128','hybrid_256']),
                verdict2=verdict(g2,[k for k in g2 if k.startswith(('C_','D_'))]))
