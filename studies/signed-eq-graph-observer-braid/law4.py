"""Preregistered decisions. Pure Python over receipts, also used in verification."""
from statistics import mean
import csv,io
from inputs import ROOT,read,write,filehash,need
from graph_fixture import SERIAL,TASKS,DEPTHS
RUNS=('E1','E2','E3')
ARMS=('Neural','SurfaceRouter','InvariantGraphLayer','BagPool')
SOURCES=('wiki','python','arabic')
POWER=('tokens','wall_s','nvml_avg_power_w','energy_j_per_tok','energy_tok_per_j','energy_wh_run')

def result(passed,partial):
    return 'PASS' if passed else 'PARTIAL' if partial else 'FALSIFIED'

def gross(tr):
    pairs=list(zip(tr,tr[1:]))
    secs=(tr[-1][0]-tr[0][0])/1.e9
    energy=sum((b[0]-a[0])*(b[1]+a[1]) for a,b in pairs)/2.e12
    return dict(wall_s=secs,nvml_avg_power_w=energy/secs,energy_wh_run=energy/3600,
                sample_hz=(len(tr)-1)/secs)

def excluded():
    records=[]
    for folder in (ROOT/'failed',ROOT/'failed/2'):
        if not (folder/'E2.stage.json').exists():
            continue
        meta=read(folder/'E2.stage.json')['runs']['E2']
        raw=read(folder/'E2.power.json')
        log=(folder/'E2.log').read_text()
        tail=log.splitlines()[-1].split()
        records.append(dict(metadata=meta,folder=str(folder.relative_to(ROOT)),
                   power=gross(raw['continuous_ns_mW_bytes']),log=filehash(folder/'E2.log'),
                   post_exit_mib=int(tail[0].split('=')[1]),rc=int(tail[1].split('=')[1])))
    return records

def telemetry(powers):
    out={'scope':'GPU board draw sampled via NVML every 10 ms with synchronized endpoints. Trapezoidal integration. No idle subtraction. Host, display panel and mains energy excluded. Sampling can repeat stale readings. Continuous includes loading, scoring and gaps. Per-token efficiency uses only the named work intervals.'}
    for name,p in powers.items():
        meters={k:{t:v for t,v in m.items() if t!='trace_ns_mW_bytes'} for k,m in p['meters'].items()}
        out[name]=dict(meters=meters,continuous=gross(p['continuous_ns_mW_bytes']),
                       metered_wh=sum(m['energy_wh_run'] for m in meters.values()),trace_file=name+'.power.json')
    out['excluded_attempts']=[dict(folder=x['folder'],**x['power']) for x in excluded()]
    return out

def aggregate(ms):
    tokens=sum(m['tokens'] for m in ms)
    wall=sum(m['wall_s'] for m in ms)
    j=sum(m['energy_wh_run'] for m in ms)*3600
    return dict(tokens=tokens,wall_s=wall,nvml_avg_power_w=j/wall,energy_j_per_tok=j/tokens,
                energy_tok_per_j=tokens/j,energy_wh_run=j/3600)

def ticks(row):
    return sum(r['ticks'] for r in row['train'].values())

def e1(data,meters,seeds):
    results=[]
    for seed in seeds:
        rows={x['arm']:x for x in data if x['seed']==seed}
        b,s,w=(rows[k] for k in ('Base','Signed','WrongSign'))
        q=s['evaluation']['metrics']['wiki_test']['nll']-b['evaluation']['metrics']['wiki_test']['nll']
        signs=[ticks(s)<ticks(w),s['train_ms_step']<w['train_ms_step'],s['decode_ms_tok']<w['decode_ms_tok']]
        ratios=[]
        tests=[]
        for phase,metric in [('train','train_ms_step'),('decode','decode_ms_tok')]:
            tm=s[metric]/b[metric]
            en=meters[f'{seed}/Signed/{phase}']['energy_tok_per_j']/meters[f'{seed}/Base/{phase}']['energy_tok_per_j']
            ratios.extend([tm,en])
            tests.extend([tm<=.85,en>=1.15])
        results.append(dict(seed=seed,nll_delta=q,quality=q<=.01,sign=signs,
            ratios=ratios,efficiency=tests))
    joint=[all(flags) for flags in zip(*(r['efficiency'] for r in results))]
    other=all(r['quality'] and all(r['sign']) for r in results)
    return dict(verdict=result(other and all(joint),other and any(joint)),rows=results,
                all_seeds_efficiency=joint,all_seeds_quality_and_sign=other)

def e2(data):
    records=[]
    for entry in data:
        arms=entry['arms']
        def scores(arm,mode,field='accuracy',tasks=TASKS):
            return [r[field] for r in arms[arm]['graph'] if r['serialization']==mode and r['task'] in tasks]
        acc={a:{m:mean(scores(a,m)) for m in SERIAL} for a in ARMS}
        routed='InvariantGraphLayer'
        minacc=min(min(scores(routed,m)) for m in SERIAL[1:])
        contrast=min(min(scores(routed,m,'contrast',TASKS[:2])) for m in SERIAL[1:])
        bag=max(max(scores('BagPool',m)) for m in SERIAL[1:])
        surface=acc['SurfaceRouter']['canonical']-acc['SurfaceRouter']['S_perm']
        overhead=sum(arms[routed]['text_wall_s'])/sum(arms['Neural']['text_wall_s'])-1
        records.append(dict(seed=entry['seed'],accuracy=acc,invariant_min=minacc,contrast_min=contrast,
                      bag_max=bag,surface_drop=surface,text_overhead=overhead))
    core=all(r['invariant_min']>=.98 and r['contrast_min']>=.98 for r in records)
    controls=all(r['bag_max']<=.55 and r['surface_drop']>=.30 and r['text_overhead']<.15 for r in records)
    return dict(verdict=result(core and controls,core),rows=records,core=core,controls=controls)

def e3(data):
    arms={k:data['sources'][k]['arms'] for k in SOURCES}
    def beats(a,b):
        return a['kl']<b['kl'] and a['nll']<b['nll']
    pool={k:{f:mean(arms[n][k][f] for n in SOURCES) for f in ('kl','nll')} for k in arms['wiki']}
    def compare(x,y):
        comp={}
        for n in SOURCES:
            a,b=arms[n][x],arms[n][y]
            windows=list(zip(a['windows'],b['windows']))
            comp[n]=dict(kl=a['kl']<b['kl'],nll=a['nll']<b['nll'],both=beats(a,b),
                         kl_windows=sum(u['kl']<v['kl'] for u,v in windows),
                         nll_windows=sum(u['nll']<v['nll'] for u,v in windows),
                         joint_windows=sum(beats(u,v) for u,v in windows))
        return dict(sources=comp,wins=sum(z['both'] for z in comp.values()),
                    windows=sum(z['joint_windows'] for z in comp.values()),pooled_win=beats(pool[x],pool[y]))
    main=compare('SpecDeconv','M2')
    null=compare('SpecDeconv','Permuted')
    erased=not beats(pool['Permuted'],pool['M2'])
    passed=all(r['wins']>=2 and r['windows']>=18 for r in [main,null]) and erased
    return dict(verdict=result(passed,main['wins']>=2 or main['pooled_win']),pool=pool,
                vs_m2=main,vs_permuted=null,null_erased=erased)

def decisions(data,nvml,pre):
    return dict(E1=e1(data['E1'],nvml['E1']['meters'],pre['seeds']),E2=e2(data['E2']),E3=e3(data['E3']))

def tables(data,nvml):
    rows={'E1':[],'E2':[],'E3':[]}
    for r in data['E1']:
        a=r['evaluation']['metrics']
        z={k:r[k] for k in ('seed','arm','gamma','parameters','train_ms_step','decode_ms_tok')}
        z.update({k+'_ticks':rec['ticks'] for k,rec in r['train'].items()})
        z.update({k:v['accuracy'] if k.isdigit() else v['nll'] for k,v in a.items()})
        for phase in ('train','decode'):
            p=nvml['E1']['meters'][str(r['seed'])+'/'+r['arm']+'/'+phase]
            z.update({phase+'_'+k:p[k] for k in POWER})
        rows['E1'].append(z)
    for r in data['E2']:
        for arm,rec in r['arms'].items():
            for q in rec['graph']:
                rows['E2'].append(dict(seed=r['seed'],arm=arm,**{k:q[k] for k in ('task','h','serialization','accuracy','contrast')},
                         wiki_nll=rec['wiki_nll'],python_nll=rec['python_nll'],text_wall_s=sum(rec['text_wall_s'])))
    for n in SOURCES:
        for arm,rec in data['E3']['sources'][n]['arms'].items():
            for i,q in enumerate(rec['windows']):
                rows['E3'].append(dict(source=n,arm=arm,test_window=i,**{k:q.get(k,'') for k in
                      ('kl','nll','log_partition','teacher_shift','label_shift','linear_kl','fisher_half')}))
    rows['ENERGY']=[]
    for k in RUNS:
        groups={}
        for key,m in nvml[k]['meters'].items():
            fields=key.split('/')
            arm=fields[1]
            phase='cached' if k=='E3' else fields[2].rstrip('0123')
            groups.setdefault((arm,phase),[]).append(m)
        for (arm,phase),group in sorted(groups.items()):
            rows['ENERGY'].append(dict(experiment=k,arm=arm,phase=phase,intervals=len(group),**aggregate(group)))
    out={}
    for k,lines in rows.items():
        f=io.StringIO()
        w=csv.DictWriter(f,fieldnames=lines[0].keys(),lineterminator='\n')
        w.writeheader()
        w.writerows(lines)
        out[k]=f.getvalue()
    return out

def load():
    return ({k:read(ROOT/(k+'.json')) for k in RUNS},
            {k:read(ROOT/(k+'.power.json')) for k in RUNS},
            read(ROOT/'PREREGISTRATION.json'),read(ROOT/'STAGE1_VERDICT.json'))

def finish():
    data,powers,pre,stage=load()
    for k,meta in stage['runs'].items():
        post=int((ROOT/(k+'.post_mib')).read_text())
        need(post<50 and meta['cleanup_bytes']==0 and meta['state']=='RECORDED',k+' guard')
        meta['post_exit_mib']=post
        meta['log']=filehash(ROOT/(k+'.log'))
    nvml=telemetry(powers)
    stage['excluded_attempts']=excluded()
    stage['decisions']=decisions(data,nvml,pre)
    stage['all_attempts_cleanup_pass']=all(x['metadata']['cleanup_bytes']==0 for x in excluded())
    stage['promotion']=False if not stage['all_attempts_cleanup_pass'] else all(
        g['verdict']=='PASS' for g in stage['decisions'].values())
    for k,text in tables(data,nvml).items():
        (ROOT/(k+'.csv')).write_text(text)
    write(ROOT/'NVML_TELEMETRY.json',nvml)
    write(ROOT/'STAGE1_VERDICT.json',stage)
    print({k:v['verdict'] for k,v in stage['decisions'].items()})
