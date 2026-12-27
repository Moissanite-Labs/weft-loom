"""Require byte equality, clean exits and empty stderr for all isolated runs."""
import ast
import concurrent.futures
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MODES = [('-I','-B'), ('-I','-O','-B'), ('-I','-B','-W','error')]


def exercise(flags):
    env = dict(os.environ, PYTHONDONTWRITEBYTECODE='1', CUDA_VISIBLE_DEVICES='',
               OMP_NUM_THREADS='4', OPENBLAS_NUM_THREADS='4', MKL_NUM_THREADS='4', NUMEXPR_NUM_THREADS='4')
    job = subprocess.run(['python3', *flags, 'replay.py'],cwd=ROOT,env=env,capture_output=True,check=False)
    if job.returncode or job.stderr:
        raise RuntimeError((flags,job.returncode,job.stderr.decode()))
    return dict(flags=list(flags), exit_code=job.returncode, stderr_bytes=len(job.stderr),
                stdout_sha256=hashlib.sha256(job.stdout).hexdigest(), reproduced=json.loads(job.stdout))


def main():
    count = sum(isinstance(node,ast.Assert) for p in ROOT.rglob('*.py')
                for node in ast.walk(ast.parse(p.read_text())))
    if count:
        raise RuntimeError('bare assertion')
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        runs = list(pool.map(exercise,MODES))
    if len({r['stdout_sha256'] for r in runs}) != 1:
        raise RuntimeError('mode disagreement')
    ref = {p.name:hashlib.sha256(p.read_bytes()).hexdigest()
           for p in list(ROOT.glob('*.csv'))+[ROOT/'oracle_replay.txt']}
    if any(r['reproduced']!=ref for r in runs):
        raise RuntimeError('reference mismatch')
    record = dict(interpreter=list(sys.version_info[:3]), bare_assertions=count,
                  csv_count=len(ref)-1, byte_identical=True, runs=runs)
    raw = json.dumps(record,indent=2,sort_keys=True)+'\n'
    out = ROOT/'mode_checks.json'
    if not out.exists() or out.read_text()!=raw:
        out.write_text(raw)
    print(raw,end='')


if __name__=='__main__':
    main()
