"""Replay all programs in three isolated interpreters, verify and seal the deliverables."""
import argparse
import ast
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

os.environ.update(CUDA_VISIBLE_DEVICES='', PYTHONDONTWRITEBYTECODE='1')
ROOT=Path(__file__).resolve().parent
MODES=[['-I','-B'],['-I','-O','-B'],['-I','-B','-W','error']]
THEORY='verify_weft96_theory.py'
PILOT='run_weft96_pilot.py'
MUTATE='mutate_weft96.py'
REPORT='REPORT.md'
SOURCES=[THEORY,PILOT,MUTATE,'weft_cpu.c','run_r4.py','PREREGISTRATION.json',
         'PREREGISTRATION.sha256']
PROGRAMS={THEORY:[],PILOT:['--emit'],MUTATE:[]}


def require(ok,why):
    if not ok:
        raise SystemExit(why)


def sha(b):
    return hashlib.sha256(b).hexdigest()


def encoded(obj):
    return (json.dumps(obj,sort_keys=True,indent=2,allow_nan=False)+'\n').encode()


def vet():
    tree=ast.parse((ROOT/THEORY).read_bytes())
    errors=dict(floating=0,asserts=0,division=0)
    imports=set()
    for item in ast.walk(tree):
        if isinstance(item,ast.Assert):
            errors['asserts']+=1
        if isinstance(item,ast.Div):
            errors['division']+=1
        if (isinstance(item,ast.Constant) and type(item.value) in (float,complex) or
            isinstance(item,ast.Name) and item.id in ('float','complex','eval','exec','__import__') or
            isinstance(item,ast.Attribute) and item.attr in ('truediv','__truediv__','from_float')):
            errors['floating']+=1
        if isinstance(item,ast.Import):
            imports.update(t.name for t in item.names)
        if isinstance(item,ast.ImportFrom):
            imports.add(item.module)
    require(imports=={'argparse','json','fractions','itertools'},'unexpected theory dependency')
    require(not any(errors.values()),'theory arithmetic violation')
    return errors


def invoke(mode,program,args,code):
    proc=subprocess.run([sys.executable,*mode,program,*args],cwd=ROOT,capture_output=True)
    if proc.returncode!=code:
        sys.stderr.buffer.write(proc.stderr)
        raise SystemExit('unexpected exit from '+program)
    if code==0:
        require(not proc.stderr,program+' wrote stderr')
    else:
        require(not proc.stdout and b'usage:' in proc.stderr,program+' bad CLI')
    return proc.stdout


def roundtrip(mode):
    artifacts={}
    signals={}
    streams={}
    for program,args in PROGRAMS.items():
        out=invoke(mode,program,args,0)
        streams[program]=out
        signals[program]=dict(stdout_sha256=sha(out),stdout_bytes=len(out),
                              returncode=0,stderr_bytes=0)
        if program==PILOT:
            bundle=json.loads(out)
            require(set(bundle)=={'PILOT_RESULTS.json','DISJOINTNESS_AUDIT.json'},'pilot outputs')
            artifacts.update({k:v.encode() for k,v in bundle.items()})
        else:
            artifacts['THEORY_LEDGER.json' if program==THEORY else 'MUTATIONS.json']=out
    for name,b in artifacts.items():
        require(b==encoded(json.loads(b)),name+' noncanonical JSON')
    return artifacts,signals,streams


def validate(outputs):
    t=json.loads(outputs['THEORY_LEDGER.json'])
    m=json.loads(outputs['MUTATIONS.json'])
    a=json.loads(outputs['DISJOINTNESS_AUDIT.json'])
    p=json.loads(outputs['PILOT_RESULTS.json'])
    require(set(t)=={'T1','T2','T3'} and
            len(t['T1']['asymmetric']['input_refutations'])==24,'theory coverage')
    require(m['killed']==len(m['assignments'])==70 and
            m['survivors']==m['misattributed']==0,'mutation coverage')
    require(a['conflicts']==p['conflicts']==0 and len(a['checks'])==7,'overlap')
    require(p['seal']==a['seal']==sha((ROOT/SOURCES[-2]).read_bytes()),'link to plan')
    require(p['audit_sha256']==sha(outputs['DISJOINTNESS_AUDIT.json']),'link to audit')
    require(all(p['totals']['A'][k]['correct']==512 for k in ['111','fixed','retrieval']),
            'negative control')
    require(p['batches']==[1,7,64] and len(p['trace_sha256'])==288,'evaluation coverage')
    require(p['budget']['arena_including_model_bytes']==13928 and
            p['budget']['per_seed_fit_then_one_eval']['B'][1]['calls']==704,'budget')
    gates={'KG1':'PASS',**{k:p['decision'][k] for k in ['KG2','KG3','KG4']}}
    return gates


def main():
    parser=argparse.ArgumentParser(allow_abbrev=False)
    mode=parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--check',action='store_true')
    mode.add_argument('--write',action='store_true')
    args=parser.parse_args()
    ast_counts=vet()
    src={name:sha((ROOT/name).read_bytes()) for name in SOURCES}
    for name in [*PROGRAMS,'run_r4.py']:
        invoke(MODES[0],name,['--bogus'],2)
    receipts=[]
    first=None
    for flags in MODES:
        outputs,signals,streams=roundtrip(flags)
        if first is None:
            first=outputs,streams
        require(first==(outputs,streams),'R4 mismatch')
        receipts.append(dict(flags=flags,commands=signals,
                             json_sha256={k:sha(b) for k,b in outputs.items()}))
    require(src=={name:sha((ROOT/name).read_bytes()) for name in SOURCES},'inputs changed')
    gates=validate(outputs)
    result=dict(modes=receipts,identical=True,theory_ast=ast_counts,invalid_cli_exit=2,
                kg=gates,overall='PASS' if set(gates.values())=={'PASS'} else 'NO PROMOTION',
                sources=src)
    outputs['R4_RECEIPT.json']=encoded(result)
    payload={k:(ROOT/k).read_bytes() for k in SOURCES+[REPORT,'README.md']}
    payload.update(outputs)
    for name,b in payload.items():
        require(b'/home'+b'/' not in b and b'node_'+b'id' not in b,'private path or ID '+name)
    outputs['SHA256SUMS.txt']=''.join(sha(b)+'  '+k+'\n' for k,b in sorted(payload.items())).encode()
    for name,b in outputs.items():
        path=ROOT/name
        if args.write:
            path.write_bytes(b)
        require(path.read_bytes()==b,'stale '+name)
    print('R4 identical | '+str(len(payload))+' hashes | '+result['overall'])


if __name__=='__main__':
    main()
