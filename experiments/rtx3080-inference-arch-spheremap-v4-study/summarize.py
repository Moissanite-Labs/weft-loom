"""Reduce the CSV measurements without depending on a framework or accelerator."""
import sys, json
from pathlib import Path
from statistics import mean,median
sys.path.insert(0,str(Path(__file__).resolve().parent))
from verify import root, rows

def board(name):
    info=json.loads((root/(name+'_device.json')).read_text())
    p=rows(name+'_power')
    t=[float(d['time']) for d in p]
    edges=[info['start']]+[(a+b)/2 for a,b in zip(t,t[1:])]+[info['end']]
    j=sum((b-a)*float(d['power_w']) for a,b,d in zip(edges,edges[1:],p))
    return dict(elapsed_s=info['elapsed_s'],sample_count=len(p),peak_mib=info['board_peak_mib'],
                nvml_avg_power_w=j/info['elapsed_s'],energy_wh_run=j/3600)

def quant():
    audit=rows('audit')
    out={}
    def col(c):
        return [r for r in audit if r['codec']==c]
    for c in dict.fromkeys(r['codec'] for r in audit):
        stress,*panel=col(c)
        def avg(k):
            return mean(float(r[k]) for r in panel)
        out[c]=dict(rel_frob=avg('rel_frob'),output_error=avg('output_rel_frob'),
            stress_rel_frob=float(stress['rel_frob']),bpw=avg('bpw'))
    for a,b in [('Mixed-4','LUT-4'),('W80','RVQ'),('W80','VQ'),('Fold80','VQ'),('LUT-4','v3')]:
        out[a+'_beats_'+b]=[int(r['index']) for r,s in zip(col(a),col(b)) if float(r['rel_frob'])<float(s['rel_frob'])]
    return out

def pick(items,**conditions):
    return [x for x in items if all(x[k]==str(v) for k,v in conditions.items())]

def total(items,k):
    return sum(float(r[k]) for r in items)

def learning():
    train,speed,scores=map(rows,['training','throughput','accuracy'])
    res={}
    for a in dict.fromkeys(r['arm'] for r in train):
        t=pick(train,arm=a)
        seconds=total(t,'seconds')
        energy=total(t,'energy_wh_run')*3600
        ntok=total(t,'units')
        d=res[a]=dict(params=int(t[0]['final']),initial=int(t[0]['initial']),train_s=seconds,
            peak_mib=max(float(r['all_peak_mib']) for r in t),nvml_avg_power_w=energy/seconds,
            energy_wh_run=energy/3600,energy_j_per_tok=energy/ntok,energy_tok_per_j=ntok/energy)
        if t[0]['shock_fp32']:
            d.update(shock=max(abs(float(r[k])) for r in t for k in ['shock_fp32','shock_bf16']),
                     mass=float(t[0]['new_lr']),out_grad=mean(float(x['birth_out_grad']) for x in t))
        d['rates']={l:[median(float(r[key]) for r in pick(speed,arm=a,L=l))
                       for key in ['prefill_tps','decode_tps','pre_energy_j_per_tok','dec_energy_j_per_tok']]
                    for l in [256,1024,4096]}
        d['accuracy']={}
        for mode in dict.fromkeys(r['mode'] for r in pick(scores,arm=a)):
            s=pick(scores,arm=a,mode=mode)
            z=d['accuracy'][mode]={task:[int(total(pick(s,L=l,task=task),'correct')) for l in
                [16,64,256,1024,2048,4096]] for task in ['S5','Graph']}
            z['ood_by_seed']=[sum(int(x['correct']) for x in pick(s,seed=seed) if x['L']!='16')
                              for seed in [42,43,44]]
            z.update(saved=int(total(s,'full')-total(s,'steps')),full=int(total(s,'full')),
                     flips=int(total(s,'flips')))
    return res

if __name__=='__main__':
    failed=[board(row['trace']) for row in json.loads((root/'interruptions.json').read_text())]
    data=dict(A=board('A'),B=board('B'),interruptions=failed,architecture=learning(),codecs=quant())
    data['A_total_s']=sum(x['elapsed_s'] for x in failed)+data['A']['elapsed_s']
    data['A_total_wh']=sum(x['energy_wh_run'] for x in failed)+data['A']['energy_wh_run']
    (root/'summary.json').write_text(json.dumps(data,allow_nan=False,indent=2)+'\n')
