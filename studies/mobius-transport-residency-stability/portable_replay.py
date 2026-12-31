"""Tight comparison of archived measurements, not a portable FP32 guarantee.

Known pass: g++ 14.2.0 / glibc 2.41. Known failure: g++ 13.3.0 / glibc 2.39
(sphere tanhf drift). Preserve a hard failure when numeric tolerance is exceeded.
"""
from pathlib import Path
import hashlib
import importlib.util
import json
import math
import platform
import subprocess
import sys

root = Path(__file__).resolve().parent

def need(ok, label):
    if not ok:
        raise ValueError(label)

def sumcheck(file):
    for item in (root/file).read_text().splitlines():
        digest, name = item.split('  ', 1)
        need(hashlib.sha256((root/name).read_bytes()).hexdigest()==digest,
             'hash mismatch: '+name)

def load_source(name):
    spec = importlib.util.spec_from_file_location(name, root/(name+'.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

def check():
    sumcheck('SHA256SUMS.txt')
    sumcheck('REVIEW_SHA256SUMS.txt')
    r4 = json.loads((root/'R4_RECEIPT.json').read_text())
    for name,args,expected in [
        ('verify_spinorflow_convergence.py', [], r4['exact_stdout'].encode()),
        ('mutate_spinorflow_convergence.py', ['--json'], None),
    ]:
        for mode in (['-I','-B'], ['-I','-O','-B'], ['-I','-B','-W','error']):
            result = subprocess.run([sys.executable,*mode,name,*args],
                                    cwd=root,capture_output=True,check=True)
            need(not result.stderr,name+' stderr')
            if expected is not None:
                need(result.stdout==expected,name+' exact stdout')
            else:
                need(hashlib.sha256(result.stdout).hexdigest()==r4['mutation_json_sha256'],
                     name+' mutation digest')
    source = load_source('run_cpu_ablation')
    got = source.run()
    old = json.loads((root/'CPU_RECEIPT.json').read_text())
    need(got.keys()==old.keys(), 'CPU receipt keys')
    print('archived compiler:', old['compiler'])
    print('current compiler:', got['compiler'])
    print('current libc:', platform.libc_ver())
    need(isinstance(got['raw_sha256'],str) and len(got['raw_sha256'])==64,
         'current raw SHA-256')
    for field in old:
        if field not in {'compiler','raw_sha256','drift'}:
            need(got[field]==old[field], 'CPU field '+field)
    need(got['drift'].keys()==old['drift'].keys(),'drift key set')
    changed = 0
    for key,v in old['drift'].items():
        w = got['drift'][key]
        need(len(v)==len(w)==6,'drift shape '+key)
        if v!=w:
            changed+=1
        for col,(a,b) in enumerate(zip(v,w)):
            if col==4:  # projection count, an integer result
                need(type(a)==type(b)==int and a==b, 'projection count '+key)
            else:
                need(math.isfinite(a) and math.isfinite(b), 'nonfinite drift '+key)
                need(math.isclose(a,b,rel_tol=1e-8,abs_tol=1e-15),
                     'drift tolerance '+key+': '+str(col))
    print('PASS portable replay: exact/mutations in three modes, discrete CPU fields exact; '
          +str(changed)+' drift rows differ within rel_tol=1e-8, abs_tol=1e-15')
    print('raw digest:',got['raw_sha256'],'(not required to match)')

if __name__=='__main__':
    if len(sys.argv)!=1:
        sys.exit(2)
    check()
