"""Fast mode check. The outer replay also runs this file in each of these modes."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
MODES = (('-I','-B'),('-I','-O','-B'),('-I','-B','-W','error'))


def checked(script, mode, cwd):
    run = subprocess.run([sys.executable,*mode,script],cwd=cwd,capture_output=True,check=False)
    if run.returncode or run.stderr or not run.stdout:
        raise RuntimeError((script,mode,run.returncode,run.stderr.decode()))
    summary = dict(flags=' '.join(mode),code=run.returncode,stderr_bytes=len(run.stderr),
                   stdout_bytes=len(run.stdout),stdout_sha256=hashlib.sha256(run.stdout).hexdigest())
    return run.stdout,summary


def repeated(script,cwd):
    out = [checked(script,mode,cwd) for mode in MODES]
    if len({s for s,_ in out})!=1:
        raise ValueError('Output differs across modes for '+script)
    return out[0][0],[r for _,r in out]


if __name__=='__main__':
    out,records = repeated('verify_exact_oracle.py',ROOT)
    if json.loads(out)['status']!='pass':
        raise ValueError('Oracle status')
    print(json.dumps(dict(oracle=records,identical=True),sort_keys=True,indent=2))
