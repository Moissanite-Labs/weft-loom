"""CPU-only checks, including reconstructing energy from raw board samples."""
from pathlib import Path
import ast, csv, json, math, re
from fractions import Fraction
from itertools import product
from statistics import median

root=Path(__file__).resolve().parent
def need(test,msg):
    if not test:
        raise ValueError(str(msg))

def rows(name):
    with (root/(name+'.csv')).open(newline='') as f:
        return list(csv.DictReader(f))

def dataset(name,fields):
    records=rows(name)
    out={tuple(row[k] for k in fields.split()):row for row in records}
    need(len(out)==len(records),name+' duplicate key')
    return out

def close(a,b):
    need(math.isclose(float(a),float(b),rel_tol=1e-8,abs_tol=1e-12),(a,b))

def hardware(name,budget):
    device=json.loads((root/(name+'_device.json')).read_text())
    need(device['sm']==86 and '3080 Laptop' in device['name'],name)
    close(device['end']-device['start'],device['elapsed_s'])
    need(0<device['elapsed_s']<budget and device['final_allocated_bytes']==0,name)
    need(0<=int((root/(name+'.teardown_mib.txt')).read_text())<50,name)
    data=[(float(r['time']),float(r['power_w']),int(r['mib'])) for r in rows(name+'_power')]
    need(0<max(m for t,w,m in data)==device['board_peak_mib']<=5632,name)
    need(all(a[0]<b[0] and a[1]>0 for a,b in zip(data,data[1:])),name)
    return data

def telemetry(row,data,p=''):
    get=lambda key:float(row[p+key])
    start,end=get('start'),get('end')
    sel=[r for r in data if start<=r[0]<=end]
    need(len(sel)==get('samples')>=2,p+' samples')
    close(max(r[2] for r in sel),get('board_peak_mib'))
    edges=[start]+[(a[0]+b[0])/2 for a,b in zip(sel,sel[1:])]+[end]
    joules=sum((b-a)*r[1] for r,a,b in zip(sel,edges,edges[1:]))
    close(end-start,get('seconds'))
    close(joules/(end-start),get('nvml_avg_power_w'))
    close(joules/3600,get('energy_wh_run'))
    close(joules/get('units'),get('energy_j_per_tok'))
    close(get('units')/joules,get('energy_tok_per_j'))

def weights():
    data=hardware('B',300)
    inv=json.loads((root/'inventory.json').read_text())
    need(len(inv)==40,'matrix coverage')
    scores=dataset('audit','index codec')
    codecs='LUT-4 Mixed-4 v3 NF4 RTN-INT4 W80 RVQ VQ Fold80'.split()
    need(len(scores)==360,'codec coverage')
    for j,x in enumerate(inv):
        for key in ('','tile_'):
            close(Fraction(x[key+'exact']),x[key+'kappa'])
        for c in codecs:
            d=scores[str(j),c]
            need(d['model']==x['model'] and d['key']==x['key'],d)
            close(d['kappa'],x['kappa'])
            close(d['tile_kappa'],x['tile_kappa'])
            need(0<float(d['rel_frob'])<1 and 0<float(d['output_rel_frob'])<1,c)
            if c=='LUT-4':
                need(float(d['packed_rel_frob'])<1e-4,c)
    bench=dataset('gemv','n k batch')
    need(len(bench)==9,'GEMV coverage')
    for (n,k),b in product([(4096,4096),(4096,11008),(11008,4096)],[1,4,16]):
        d=bench[str(n),str(k),str(b)]
        need(float(d['rel_frob_err'])<1e-4 and float(d['max_abs_err'])<.005,d)
        need(0<float(d['peak_mib'])<=5632,'GEMV peak')
        for prefix in ('','fp16_'):
            telemetry(d,data,prefix)
            close(d[prefix+'j_per_matvec'],d[prefix+'energy_j_per_tok'])
            close(d[prefix+'units'],int(d[prefix+'repeats'])*12*b)
            close(median(map(float,d[prefix+'blocks_us'].split(','))),d[prefix+'us'])
        close(float(d['fp16_us'])/float(d['us']),d['speedup'])
        close((n*k*34/64+4*(n+k)*b)/float(d['us'])/1000,d['GB_s'])
        close(float(d['GB_s'])*100/384.064,d['peak_pct'])

def training():
    data=hardware('A',600)
    train=dataset('training','arm seed')
    speed=dataset('throughput','arm seed L')
    score=dataset('accuracy','arm seed L mode task')
    history=dataset('history','arm seed step')
    arms='Dense Loxo Meridian Age Global Freeze'.split()
    need((len(train),len(speed),len(score))==(18,54,360),'run coverage')
    for a,s in product(arms,('42','43','44')):
        d=train[a,s]
        telemetry(d,data)
        need(int(d['steps'])==256 and int(d['units'])==64*(24+32+64+128+184*16),d)
        need(3e6<=int(d['final'])<=8e6 and 0<float(d['all_peak_mib'])<=5632,a)
        if a in arms[3:]:
            for p in ['shock_fp32','shock_bf16']:
                need(abs(float(d[p]))<1e-4,p)
            close(d['birth_in_grad'],0)
            need((float(d['birth_out_grad'])==0)==(a=='Freeze'),a)
            for step in [*range(0,192,16),191]:
                close(history[a,s,str(step)]['objective'],history['Age',s,str(step)]['objective'])
        for l in ('256','1024','4096'):
            t=speed[a,s,l]
            for p,num in [('pre',int(l)),('dec',1)]:
                telemetry(t,data,p+'_')
                key='prefill' if p=='pre' else 'decode'
                samples=sorted(map(float,t[key+'_s'].split(',')))
                close(num/samples[len(samples)//2],t[key+'_tps'])
                close(5*num*len(samples),t[p+'_units'])
        modes=['neural']
        if a=='Meridian':
            modes+=['hard_executor','soft_executor','hard_assisted','soft_assisted']
        for l,mode,task in product(('16','64','256','1024','2048','4096'),modes,('S5','Graph')):
            y=score[a,s,l,mode,task]
            need(0<=int(y['correct'])<=int(y['n'])==64,y)
            n=int(y['decisions'])
            need(n==(320 if task=='S5' else 64),y)
            applies=a not in ('Dense','Loxo') and 'executor' not in mode
            need(int(y['full'])==12*n*applies and n*applies<=int(y['steps'])<=int(y['full']),y)
            need(int(y['flips'])==0,y)
    need({sum(d*4**j for j,d in enumerate(ds)) for ds in product(range(4),repeat=6)}==set(range(4096)),'reach')

def main():
    for file in root.glob('*.py'):
        need(not any(isinstance(n,ast.Assert) for n in ast.walk(ast.parse(file.read_text()))),file)
    banned=[chr(47)+'home'+chr(47),'sprint'+chr(95)+'dec','local'+chr(52),'local'+chr(53),'lpi'+chr(45),'exp'+chr(45)+'q','sop'+chr(45),'cs'+chr(45),'track'+chr(32)+'s',chr(46)+'html','co'+chr(45)+'authored'+chr(45)+'by','gpu'+chr(95)+'strike','alet'+'heia',chr(0x2014)]
    pat=re.compile('|'.join(re.escape(t) for t in banned),re.IGNORECASE)
    for file in root.iterdir():
        if file.is_file() and file.suffix in ('.py','.md','.csv','.json','.sh','.txt'):
            need(not pat.search(file.read_text()),file.name)
    weights()
    training()
    summary=json.loads((root/'summary.json').read_text())
    elapsed=0
    for name in ('admission1','admission2','admission3','A'):
        device=json.loads((root/(name+'_device.json')).read_text())
        elapsed+=device['elapsed_s']
        need(device['board_peak_mib']<=5632 and int((root/(name+'.teardown_mib.txt')).read_text())<50,name)
    close(elapsed,summary['A_total_s'])
    need(elapsed<600,'total compute time')
    for a,item in summary['architecture'].items():
        check_rows=[r for r in rows('training') if r['arm']==a]
        close(sum(float(x['seconds']) for x in check_rows),item['train_s'])
        close(sum(float(x['energy_wh_run']) for x in check_rows),item['energy_wh_run'])
    print('PASS | hardware, telemetry, 40 matrices, 9 GEMV cells, 18 fits, 360 accuracy rows')

if __name__=='__main__':
    main()
