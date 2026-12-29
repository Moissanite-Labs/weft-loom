"""Require parity across three isolated interpreters and the reference archive."""
import ast
import hashlib
import json
import runpy
import subprocess
import sys
import tempfile
from pathlib import Path

BASE = Path(__file__).resolve().parent
TABLES = runpy.run_path(str(BASE/'replay.py'))['tables']
MODES = (('-I','-B'), ('-I','-O','-B'), ('-I','-B','-W','error'))


def digest(blob):
    return hashlib.sha256(blob).hexdigest()


def invoke(mode, script, args):
    proc = subprocess.run([sys.executable, *mode, str(BASE/script), *args], cwd=BASE,
                          capture_output=True, check=False)
    if proc.returncode or proc.stderr:
        raise RuntimeError((script, mode, proc.returncode, proc.stderr.decode('utf-8', 'replace')))
    return proc.stdout, dict(exit=proc.returncode, stderr_bytes=len(proc.stderr),
                             stdout_sha256=digest(proc.stdout))


def verify():
    expected = TABLES(BASE)
    receipts = []
    sources = {}
    for path in sorted(BASE.glob('*.py')):
        if any(isinstance(node, ast.Assert) for node in ast.walk(ast.parse(path.read_bytes()))):
            raise ValueError(path.name)
        sources[path.name] = digest(path.read_bytes())
    reference = (BASE/'oracle_replay.txt').read_bytes()
    for mode in MODES:
        with tempfile.TemporaryDirectory() as directory:
            dest = Path(directory)
            buf, run = invoke(mode, 'study.py', [directory])
            tables = TABLES(dest)
            if buf or expected != tables:
                raise ValueError('study mismatch')
            log, checks = invoke(mode, 'verify_exact_oracle.py', [directory])
            replay, repeat = invoke(mode, 'replay.py', [])
            if not (log == replay == reference and log):
                raise ValueError('oracle mismatch')
            receipts.append(dict(mode='python3 '+' '.join(mode), study=run, oracle=checks,
                                 replay=repeat, csv_sha256={k:digest(v) for k,v in tables.items()}))
    return dict(python=sys.version.split()[0], sources=sources, bare_asserts=0,
                identical_csv=True, identical_oracle=True, modes=receipts)


if __name__ == '__main__':
    receipt = json.dumps(verify(), sort_keys=True, indent=2)+'\n'
    target = BASE/'mode_checks.json'
    if not target.exists() or target.read_text(encoding='utf-8') != receipt:
        target.write_text(receipt, encoding='utf-8')
    print('Three modes passed. CSV files and oracle output agree byte for byte.')
