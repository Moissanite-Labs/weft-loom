"""Build and run the scalar C++ study in a disposable directory under this file."""
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import json
import math
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
FILE = ROOT / 'CPU_RECEIPT.json'
FLAGS = ['-std=c++17','-O2','-ffp-contract=off','-fno-fast-math','-Wall','-Wextra','-Werror']
SEEDS = [81,137,911,2027,4242]
HOLDOUT = list(range(9001,9009))
LENGTHS = [16,64,256,512]
TASKS = ['order','S5','GF2','latest','marker','xor']
ARMS = ['A','B','C','D','E','B0']


def require(ok, name):
    if not ok:
        raise ValueError(name)


def run():
    with TemporaryDirectory(dir=ROOT) as tmp:
        env = dict(os.environ, CUDA_VISIBLE_DEVICES='', TMPDIR=tmp, PYTHONDONTWRITEBYTECODE='1')
        def call(*args):
            p = subprocess.run(args, cwd=ROOT, capture_output=True, env=env, check=True, text=True)
            require(not p.stderr, p.stderr)
            return p.stdout
        compiler = call('g++','--version').splitlines()[0]
        exe = str(Path(tmp)/'study')
        call('g++',*FLAGS,'cpu_study.cpp','-o',exe)
        raw = call(exe)
    return receipt(raw, compiler)


def paired_tail(w,l):
    # Descriptive exact two-sided binomial test on discordant test items.
    n = w+l
    num = 2*sum(math.comb(n,j) for j in range(min(w,l)+1))
    return format(min(1,num/(1<<n)),'.6g')


def receipt(raw, compiler):
    scores,drift,failed,extreme,gains = {},{},{},{},{}
    stress={}
    for line in raw.splitlines():
        kind,*row = line.split()
        if kind=='bench':
            seed,t,n,a,*rest=row
            key = (t,int(n),a,int(seed))
            require(key not in scores and len(rest)==8,'bench schema')
            scores[key] = list(map(int,rest))
            require(all(0<=v<=(1000 if int(seed) in HOLDOUT else 400) for v in scores[key]),'bench count')
        elif kind=='drift':
            *key,defect,peak,end,err,count,referr=row
            drift['/'.join(key)] = [float(defect),float(peak),float(end),float(err),int(count),float(referr)]
        elif kind=='failed':
            failed['/'.join(row[:-1])] = int(row[-1])
        elif kind=='extreme':
            extreme['/'.join(row[:4])] = list(map(float,row[4:])) or None
        elif kind=='stress':
            stress[row[0]]=[int(row[1]),float(row[2]),float(row[3])]
        elif kind=='gain':
            gains['/'.join(row[:2])] = float(row[2])
        else:
            raise ValueError(kind)
    require(len(scores)==816 and len(drift)==164 and len(extreme)==36 and len(gains)==6,'grid')
    require(len(stress)==3 and stress['ball'][1]<1.743 and stress['ball'][2]<.91786,'stress')
    require(failed=={'cayley/extreme/0/0':1,'cayley/extreme/0/64':1},'nonfinite control')
    require(all(v[0]==0 for k,v in drift.items() if k.startswith('ball/')), 'empirical trap')
    require(all(v and v[0]<2e-6 for k,v in extreme.items() if k.endswith('/1')), 'safe field')
    require(gains['0/1']<1.743 and gains['0/2']>1.81 and gains['2/1']>1.81,'secants')
    per_seed,pooled = {},{}
    for t in TASKS:
        for n in LENGTHS:
            for a in ARMS:
                key=f'{t}/{n}/{a}'
                runs=[scores[t,n,a,s] for s in SEEDS]
                per_seed[key]=runs
                total=[sum(col) for col in zip(*runs)]
                stats={}
                for base,j in [('A',4),('B',6)]:
                    for row,s in zip(runs,SEEDS):
                        require(row[0]-scores[t,n,base,s][0]==row[j]-row[j+1],'paired counts')
                    stats[base]=[sum(r[j]>r[j+1] for r in runs),paired_tail(*total[j:j+2])]
                pooled[key]={'counts':total,'paired':stats}
    confirm={}
    for n in (256,512):
        for a in ARMS:
            runs=[scores['marker',n,a,s] for s in HOLDOUT]
            for seed,row in zip(HOLDOUT,runs):
                for base,j in [('A',4),('B',6)]:
                    require(row[0]-scores['marker',n,base,seed][0]==row[j]-row[j+1], 'replicate pairing')
            totals=[sum(col) for col in zip(*runs)]
            wins=[sum(r[j]>r[j+1] for r in runs) for j in (4,6)]
            passed=(min(wins)>=7 and all(abs(totals[j]-4000)<=160 for j in (1,3)))
            confirm[f'{n}/{a}']=dict(per_seed=runs,counts=totals,winning_seeds=wins,passed=passed)
    return dict(compiler=compiler, replication=dict(seeds=HOLDOUT, test_n=1000, marker=confirm), flags=FLAGS, source_sha256=hashlib.sha256(
        (ROOT/'cpu_study.cpp').read_bytes()).hexdigest(),raw_sha256=hashlib.sha256(raw.encode()).hexdigest(),
        seeds=SEEDS, train_n=800, test_n=400, fit_length=16, lengths=LENGTHS, width=4,
        trainable_per_class=5, score_columns=['correct','null_labels','shuffle_tokens',
        'shuffle_keys','wins_A','losses_A','wins_B','losses_B'],
        paired_columns=['winning_seeds','pooled_two_sided_item_tail'], per_seed=per_seed, pooled=pooled,
        drift_key='map/drive/scaled/period/steps', drift_columns=['max_pre_squared_defect_or_escape',
        'max_pre_norm2','final_error','max_error','projections','max_fp64_pole_error'],
        stress_columns=["pairs","max_secant","max_norm2"], stress=stress,
        drift=drift, first_nonfinite=failed, extreme_key='map/log10_component/diagonal/scaled',
        extreme_columns=['error','x','y','z'],extreme=extreme, secants=gains,
        secant_key='0 constant, 1 reverse, 2 feedback / steps')


def main(args):
    if args not in (['--check'],['--write'],[]):
        return 2
    record = run()
    data=(json.dumps(record,sort_keys=True,indent=2,allow_nan=False)+'\n').encode()
    if args==['--write']:
        FILE.write_bytes(data)
    require(data==FILE.read_bytes(), 'CPU receipt mismatch')
    print('CPU OK 816 rows 164 horizon records',hashlib.sha256(data).hexdigest())
    return 0


if __name__=='__main__':
    sys.exit(main(sys.argv[1:]))
