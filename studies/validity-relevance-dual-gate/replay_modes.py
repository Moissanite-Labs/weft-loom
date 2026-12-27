"""Run each audit in the three specified interpreter modes, comparing raw bytes."""
import os
from pathlib import Path
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from study import ROOT, digest, dump, require


def run():
    results = {}
    for name in ('verify_exact_oracle.py','check_modes.py'):
        reference = None
        modes = []
        for flags in (('-I','-B'),('-I','-O','-B'),('-I','-B','-W','error')):
            job = subprocess.run([sys.executable,*flags,name],cwd=ROOT,capture_output=True,
                                 env=dict(os.environ,CUDA_VISIBLE_DEVICES='',OMP_NUM_THREADS='4'))
            if job.stderr:
                sys.stderr.buffer.write(job.stderr)
            require(not job.stderr and job.returncode==0 and job.stdout, 'audit process failed')
            if reference is None:
                reference = job.stdout
            require(reference==job.stdout,'different stdout')
            modes.append(dict(flags=list(flags), exit=job.returncode, stderr_bytes=len(job.stderr),
                              stdout_sha256=digest(job.stdout), stdout_bytes=len(job.stdout)))
        results[name] = dict(identical=True, modes=modes, stdout=reference.decode())
        if name=='verify_exact_oracle.py':
            (ROOT/'oracle_replay.txt').write_bytes(reference)
        print(name, 'passed in three modes')
    dump('mode_checks.json',results)


if __name__=='__main__':
    run()
