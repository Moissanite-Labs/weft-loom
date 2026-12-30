"""Read-only consistency checks for the study receipts. Standard library only."""
from hashlib import sha256
import json
from math import isclose
from pathlib import Path
from statistics import mean
import subprocess
import sys

BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE))
from analysis import gpu_verdict,load_runs,seal,verdict

RES=BASE/'results'


def check(condition,what):
    if not condition:
        raise ValueError(what)


def read(f):
    return json.loads(f.read_bytes())


def check_r4():
    z=read(BASE/'R4.json')
    script=BASE/'verify_exact_identities.py'
    check(sha256(script.read_bytes()).hexdigest()==z['source_sha256'],'source')
    modes=['-I -B','-I -O -B','-I -B -W error']
    check([entry['flags'] for entry in z['runs']]==modes,'modes')
    for entry in z['runs']:
        run=subprocess.run(['python3',*entry['flags'].split(),str(script)],capture_output=True)
        check(run.returncode==entry['rc']==0 and len(run.stderr)==entry['stderr_bytes']==0,'R4 exit')
        check(run.stdout==z['stdout'].encode() and len(run.stdout)==entry['stdout_bytes'],'R4 parity')
        check(sha256(run.stdout).hexdigest()==entry['stdout_sha256'],'R4 digest')


def check_energy(row):
    trace=row['trace_ms_mW_C']
    check(len(trace)==row['sample_count'] and len(trace)>2,'samples')
    total=row['elapsed_s']
    joules=row['energy_wh_run']*3600
    check(isclose(row['nvml_avg_power_w']*total,joules),'power')
    check(isclose(row['energy_j_per_tok']*row['tokens'],joules),'joules per token')
    check(isclose(row['energy_tok_per_j']*joules,row['tokens']),'tokens per joule')
    t=[min(total,max(0,p[0]/1000)) for p in trace]
    check(t[0]==0 and abs(t[-1]-total)<.001,'trace endpoints')
    check(all(0<=b-a<=1.001 for a,b in zip(t,t[1:])),'trace monotonicity')
    approx=sum((b-a)*(trace[i][1]+trace[i+1][1])/2000 for i,(a,b) in enumerate(zip(t,t[1:])))
    # Receipts store timestamps rounded to ms, metering uses full precision.
    error=abs(approx/joules-1)
    check(error<.001,'independent trace integral')
    return error


def check_dc(plan,digest):
    z=read(RES/'deconvolution.json')
    cfg=plan['deconvolution']
    check(z['prereg_sha256']==digest and len(z['cells'])==20,'DC provenance')
    gates={}
    for h in cfg['H']:
        for w in cfg['widths']:
            for r in cfg['snr_power']:
                key=f'{h}/{w}/{r}'
                cell=z['cells'][key]
                check([x['seed'] for x in cell['runs']]==cfg['seeds'],'DC seeds')
                m={name:mean(x['mse'][name] for x in cell['runs']) for name in cfg['rules']}
                check(m==cell['mean'],'DC mean')
                gates[key+'/vs_oracle']=m['blind']<=1.15*m['oracle']
                if r in (.1,1000):
                    gates[key+'/vs_affine']=m['affine']>=m['blind']*(1 if r==.1 else 10)
    check(gates==z['gates'] and verdict(gates,gates)==z['verdict'],'DC gates')
    return z['verdict']


def main():
    plan,digest=seal()
    check_r4()
    dc=check_dc(plan,digest)
    d=load_runs(RES)
    result=read(RES/'gpu_verdict.json')
    check(result['prereg_sha256']==digest,'seal')
    source=sha256(b''.join((BASE/f).read_bytes() for f in ['race.py','streams.py','analysis.py'])).hexdigest()
    check(source==result['race_sha256'],'source hash')
    errors=[]
    for i,s in enumerate(plan['protocol']['seeds']):
        for a in 'ABCD':
            row=d[a][i]
            check(row['seed']==s and row['arm']==a and row['race_sha256']==source,'arm')
            check(row['params']==184064 and row['probes']==row['steps']//32,'architecture')
            check(12*256*row['steps']<=row['tokens']<=22*256*row['steps'],'budget')
            check(isclose(row['old_only']+row['second_increment'],row['nll']),'NLL sum')
            if a!='A':
                birth=row['birth']
                check(birth['shock']==abs(birth['old_loss']-birth['new_loss']),'birth')
                check(0<=birth['stiffness']<1 and birth['readout_grad']>0,'active')
                exposure=row['post_lr_sum'][0]/row['post_lr_sum'][1]
                expected=1 if a=='B' else .35/(1+.35*birth['stiffness'])
                check(isclose(exposure,expected),'schedule')
            for l,metrics in row['lengths'].items():
                for col in ('typed','neural','pooled'):
                    check(all(0<=v<=1 and (512*v).is_integer() for v in metrics[col]),'counts')
                receipt=d['router'][i]['lengths'][l]
                check(all(sum(r)==512 for r in receipt['typed_confusion']),'routing sample size')
                null=receipt['null']
                check(sum(null['reach_by_label'])==null['reach_hits']==512-null['switches'],'targeted null')
            errors.append(check_energy(row))
    for k,v in gpu_verdict(RES).items():
        check(v==result[k],k)
    check(read(RES/'cuda_exit.json')['allocated_on_exit']==0,'cuda allocation')
    host=read(RES/'host_exit.json')
    check(host['nvidia_smi_exit_MiB']<50 and host['guard_rc']==0,'guard')
    print('Checks passed. Maximum relative NVML trace integration error',max(errors))
    print('Gate outcomes',result['verdict1'],result['verdict2'],dc)


if __name__=='__main__':
    main()
