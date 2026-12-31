"""Regenerate or verify the local study. Requires Python 3 and a C++17 g++."""
import ast
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT=Path(__file__).resolve().parent
EXACT='verify_spinorflow_convergence.py'
MUT='mutate_spinorflow_convergence.py'
CPU='run_cpu_ablation.py'
REPORT='REPORT.md'
R4='R4_RECEIPT.json'
SUMS='SHA256SUMS.txt'
CORE=sorted([EXACT,MUT,CPU,'cpu_study.cpp','run_r4.py','CPU_RECEIPT.json',REPORT])
MODES=[['-I','-B'],['-I','-O','-B'],['-I','-B','-W','error']]
# Input provenance captured during the study. Replay is self-contained.
READS={
 'audit_report.md':'2d783df901abd18c6067a29ad8ecf72c733d83253e8b3d99f40ccb5263ae2dd1',
 'reference/README.md':'108b557f00b433511d872f8bcb8d265218635d760c030f2f855a0da1c9f4114a',
 'reference/THEORY.md':'66e800ac89016507a189856e5b18da248ab55cccde6e27328f461917964d712f',
 'reference/GRAPH_AND_LIMITS.md':'37c15d3824fab6f88a51c03ad264cc4ba408543a81b853527f1e2d6c19c6dc76',
 'reference/verify.py':'a652dd90e73e0b726e18f301d45d4317f341e8143e05b7edc824cc4a808c4169',
 'reference/reasoning.py':'7af4dd2860259ea69b4dff4d73cc7656e22249189749623fb3488f6bcaf78061',
 'operator_audit_report.md':'50ee9523ca2d14b035e1b8e86a91d1699da13307da838d983f88bd9a4c072ed5',
 'interface_contract.md':'66242780f4fb5a468cb79d688683020eab70269a99fe662a0c5522d0438aa8af'
}


def require(ok,name):
    if not ok:
        raise ValueError(name)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read(name):
    return (ROOT/name).read_bytes()


def manifest():
    return ''.join(sha(read(k))+'  '+k+'\n' for k in sorted(CORE+[R4])).encode()


def audit():
    tree=ast.parse(read(EXACT),filename=EXACT)
    forbidden={'float','complex','Decimal','numpy','cmath','eval','exec','compile',
               '__import__','from_float','getattr','globals','locals','pow','round'}
    imports=[]
    for node in ast.walk(tree):
        require(not isinstance(node,(ast.Assert,ast.Div,ast.AsyncFunctionDef)), 'assert or unsafe op')
        if isinstance(node,ast.Constant):
            require(type(node.value) in (int,str,bool,type(None)), 'inexact constant')
        if isinstance(node,ast.Name):
            require(node.id not in forbidden, 'inexact name')
        if isinstance(node,ast.Attribute):
            require(node.attr not in forbidden, 'inexact attribute')
        if isinstance(node,ast.BinOp) and isinstance(node.op,ast.Pow):
            require(isinstance(node.right,(ast.Name,ast.Constant)), 'unexpected exponent')
            if isinstance(node.right,ast.Name):
                require(node.right.id in ('i','j','k'), 'non-index exponent')
        if isinstance(node,(ast.ImportFrom,ast.Import)):
            imports.append(ast.unparse(node))
    require(imports==['from fractions import Fraction as Q','from math import comb, lcm',
                      'from itertools import product','import sys'],'exact imports')
    return dict(imports=imports,assertions=0,inexact_constants=0,inexact_calls=0,true_divisions=0)


def child(name,mode,arguments,code=0):
    env=dict(os.environ,PYTHONDONTWRITEBYTECODE='1',CUDA_VISIBLE_DEVICES='',
             TMPDIR=str(ROOT),OMP_NUM_THREADS='1',OPENBLAS_NUM_THREADS='1',LC_ALL='C')
    p=subprocess.run([sys.executable,*mode,name,*arguments],env=env,cwd=ROOT,capture_output=True)
    require(p.returncode==code,(name,mode,arguments,p.returncode,p.stderr[-1500:]))
    if code==0:
        require(p.stdout and not p.stderr,(name,'stderr',p.stderr[-500:]))
    return p.stdout


def check_modes(name,arguments):
    outputs=[child(name,mode,args) for mode,args in zip(MODES,arguments)]
    require(len(set(outputs))==1 and len(outputs)==3, name+' parity')
    for mode in MODES:
        child(name,mode,['--bogus'],2)
    return outputs[0]


def score_lines(receipt):
    for task in ['order','S5','GF2','latest','marker','xor']:
        for n in (16,64,256,512):
            vals=[receipt['pooled'][f'{task}/{n}/{arm}']['counts'][0] for arm in ('A','B','C','D','E','B0')]
            yield '| '+' | '.join([task,str(n)]+[f'{v//20}.{v%20*5:02d}' for v in vals])+' |'


def report_check():
    report=read(REPORT).decode()
    cpu=json.loads(read('CPU_RECEIPT.json'))
    rows=list(score_lines(cpu))
    require('\n'.join(rows) in report,'benchmark table drift')
    for length in [256,512]:
        rep=cpu['replication']['marker']
        a,b,c,d,e=[rep[f'{length}/{arm}'] for arm in 'ABCDE']
        require(a==b==d and c==e and c['passed'],'holdout comparison')
        line='| '+' | '.join(map(str,[length,a['counts'][0],*c['counts'][:4],*c['counts'][4:6]]))+' |'
        require(line in report,'replication table drift')
    return dict(primary_rows=len(rows),holdout_rows=2)


def perform(write):
    for name in CORE+[SUMS,R4]:
        require(not (ROOT/name).is_symlink(),name+' symlink')
    if not write:
        require(read(SUMS)==manifest(),'manifest mismatch before replay')
    purity=audit()
    ver=check_modes(EXACT,[[]]*3)
    for flag in ('--help','--write','--check','0'):
        child(EXACT,MODES[0],[flag],2)
    muts=check_modes(MUT,[['--json']]*3)
    stats=json.loads(muts)
    require(stats['total']==stats['killed']==len(stats['rows'])>=35 and
            stats['survivors']==stats['misattributed']==0 and
            all(t==v for _,t,v in stats['rows']), 'mutation attribution')
    commands=[['--check'] for _ in MODES]
    if write:
        commands[0]=['--write']
    cpu=check_modes(CPU,commands)
    tables=report_check()
    require(not list(ROOT.rglob('__pycache__')) and not list(ROOT.rglob('*.pyc')), 'bytecode')
    receipt=dict(schema=1,read_only_input_sha256_at_study=READS, ast=purity, modes=MODES,
                 byte_identical=True,exit_codes=[0,0,0],stderr_bytes=[0,0,0],
                 invalid_option_exit=2, scripts=[EXACT,MUT,CPU], mutations=stats,
                 exact_stdout=ver.decode(),mutation_json_sha256=sha(muts),cpu_stdout=cpu.decode(),
                 report_checks=tables, files={k:sha(read(k)) for k in CORE})
    data=(json.dumps(receipt,indent=2,sort_keys=True)+'\n').encode()
    if write:
        (ROOT/R4).write_bytes(data)
        (ROOT/SUMS).write_bytes(manifest())
    require(read(R4)==data and read(SUMS)==manifest(),'seal mismatch after replay')
    print('R4 OK, three modes per script,',stats['killed'],'assigned kills,',
          len(CORE)+1,'sealed files, receipt',sha(data))


def main(args):
    if args not in (['--check'],['--write']):
        print('usage: run_r4.py --check | --write',file=sys.stderr)
        return 2
    perform(args==['--write'])
    return 0


if __name__=='__main__':
    sys.exit(main(sys.argv[1:]))
