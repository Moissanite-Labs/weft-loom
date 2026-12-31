"""Recompute isolated exact evidence and the artifact inventory."""
import argparse
import ast
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
VERIFY = 'verify_operators.py'
MUTATE = 'mutate_operators.py'
FILES = (VERIFY,MUTATE,'run_r4.py','README.md','MANUSCRIPT.md','audit_digits.py',
         'bench_ring.py','DIGITS_CPU.json','RING_CPU.json')
MODES = (('-I','-B'),('-I','-O','-B'),('-I','-B','-W','error'))
CASES = dict(graph=60,dynamics=63,cycles=66,order=3,schedule=552,partial=65,memory=50,symmetry=125)
KILLS = dict(graph=8,dynamics=5,cycles=7,order=4,schedule=12,partial=3,memory=4,symmetry=3)
INVALID = ((),('0',),('-1',),('5',),('²',),('１',),('1.0',),('+2',),('01',),(' 2',),('2 ',))


def demand(test,reason):
    if not test:
        raise SystemExit(reason)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def inventory():
    demand(not list(ROOT.rglob('__pycache__')) and not list(ROOT.rglob('*.pyc')), 'cache')
    hashes = {}
    for name in FILES:
        path = ROOT / name
        demand(path.is_file() and not path.is_symlink(),name)
        data = path.read_bytes()
        hashes[name] = digest(data)
        demand(b'/' + b'home/' not in data,name)
        if name.endswith('.py'):
            for node in ast.walk(ast.parse(data)):
                demand(not isinstance(node,ast.Assert),name+' assertion')
                if name == VERIFY:
                    demand(not isinstance(node,ast.Div),'untyped division')
                    if isinstance(node,ast.Constant):
                        demand(not isinstance(node.value,(float,complex)),'inexact constant')
                    if isinstance(node,ast.Name):
                        demand(node.id not in ('float','complex','eval','exec'),'inexact conversion')
                    if isinstance(node,ast.ImportFrom):
                        demand(node.module in ('concurrent.futures','fractions','itertools','math'),'import')
                    if isinstance(node,ast.Import):
                        demand(all(i.name in ('argparse','json','sys') for i in node.names),'import')
    return hashes


def run(mode,script,args,expected=0):
    proc = subprocess.run([sys.executable,*mode,script,*args],cwd=ROOT,capture_output=True,
                          env={**os.environ,'CUDA_VISIBLE_DEVICES':'','PYTHONDONTWRITEBYTECODE':'1'},
                          timeout=240)
    demand(proc.returncode == expected,script+' status '+str(proc.returncode)+' '+
           repr((proc.stdout+proc.stderr)[:500]))
    if expected:
        demand(not proc.stdout and b'usage:' in proc.stderr and b'Traceback' not in proc.stderr,'usage')
    else:
        demand(not proc.stderr,script+' stderr')
    return proc.stdout


def evidence(jobs,hashes):
    expected = {VERIFY:dict(groups=CASES,total=sum(CASES.values())),
                MUTATE:dict(groups=KILLS,total=sum(KILLS.values()),killed=sum(KILLS.values()),
                            faults={},survivors=0,misattributed=0)}
    records = {}
    for script,ref in expected.items():
        raw = (json.dumps(ref,sort_keys=True)+'\n').encode()
        for mode in MODES:
            result = run(mode,script,['--jobs',jobs])
            demand(result == raw,script+' parity '+repr(result))
            for args in INVALID:
                run(mode,script,['--jobs',*args],2)
        records[script] = dict(result=ref,stdout_sha256=digest(raw))
    demand(hashes == inventory(),'inventory changed')
    return (json.dumps(dict(schema=1,status='R4 PASS',modes=MODES,invalid_per_mode=len(INVALID),
                            files=hashes,programs=records,cache_count=0,
                            numerical_evidence='archived only'),sort_keys=True,indent=2)+'\n').encode()


def main():
    parser = argparse.ArgumentParser(allow_abbrev=False)
    toggle = parser.add_mutually_exclusive_group(required=True)
    toggle.add_argument('--write',action='store_true')
    toggle.add_argument('--check',action='store_true')
    parser.add_argument('--jobs',choices=list('1234'),default='4')
    opt = parser.parse_args()
    hashes = inventory()
    receipt = evidence(opt.jobs,hashes)
    hashes['R4_RECEIPT.json'] = digest(receipt)
    manifest = ''.join(f'{hashes[k]}  {k}\n' for k in sorted(hashes)).encode()
    for name,data in [('R4_RECEIPT.json',receipt),('SHA256SUMS.txt',manifest)]:
        path = ROOT/name
        demand(not path.is_symlink(),'link')
        if opt.write:
            path.write_bytes(data)
        demand(path.is_file() and path.read_bytes() == data,'stale '+name)
    inventory()
    print('R4 PASS | 984 cases | 46 killed | 0 survivors | 0 misattributed | 0 caches')


if __name__ == '__main__':
    main()
