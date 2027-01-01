"""Repeat the standalone audit in three isolated interpreter modes.

Runs verify_standalone.py under -I -B, -I -O -B and -I -B -W error and
requires exit code zero, empty stderr and byte-identical stdout in all
three modes. Prints the shared stdout SHA-256 and the mutation tally.
Writes nothing; the historical R4.json receipt is not modified.
"""
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from inputs import ROOT


def main():
    os.chdir(ROOT)
    modes = [('normal', ['-I', '-B']), ('optimized', ['-I', '-O', '-B']),
             ('warnings', ['-I', '-B', '-W', 'error'])]
    outputs = []
    info = []
    for name, flags in modes:
        proc = subprocess.run([sys.executable, *flags, 'verify_standalone.py'],
                              capture_output=True, check=False,
                              env=dict(os.environ, PYTHONDONTWRITEBYTECODE='1'))
        if proc.returncode or proc.stderr or not proc.stdout:
            raise SystemExit(name + ' verification failed '
                             + proc.stderr.decode(errors='replace'))
        outputs.append(proc.stdout)
        info.append(dict(name=name, flags=flags, returncode=proc.returncode,
                         stderr_bytes=len(proc.stderr), stdout_bytes=len(proc.stdout),
                         stdout_sha256=hashlib.sha256(proc.stdout).hexdigest()))
    if len(set(outputs)) != 1:
        raise SystemExit('R4 stdout mismatch')
    record = json.loads(outputs[0])
    n = record['mutations']
    if record['killed'] != n or n < 30 or record['kill_rate'] != 1.0:
        raise SystemExit('mutation guard')
    print('3/3 identical', info[0]['stdout_sha256'], str(n) + '/' + str(n), 'mutations rejected')
    print(json.dumps(info, sort_keys=True))


if __name__ == '__main__':
    main()
