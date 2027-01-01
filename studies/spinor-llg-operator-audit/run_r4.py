"""Re-run the standard-library verifier and fail closed on parity or mutation errors."""
import ast
import hashlib
import os
from pathlib import Path
import resource
import subprocess
import sys

os.environ['CUDA_VISIBLE_DEVICES'] = ''
limit = 2600000*1024
old = resource.getrlimit(resource.RLIMIT_AS)
resource.setrlimit(resource.RLIMIT_AS, (min(limit, old[0]) if old[0] > 0 else limit, old[1]))
os.chdir(Path(__file__).resolve().parent)
script = Path('verify_spinor_llg_operators.py')
source = script.read_text()
if any(isinstance(node, ast.Assert) for node in ast.walk(ast.parse(source))):
    sys.exit('bare assertion')
outputs = []
for j, flags in enumerate(('-I -B', '-I -O -B', '-I -B -W error'), 1):
    result = subprocess.run(['python3', *flags.split(), str(script)], capture_output=True, timeout=180)
    Path(f'r4_mode{j}.stdout').write_bytes(result.stdout)
    Path(f'r4_mode{j}.stderr').write_bytes(result.stderr)
    print(flags, 'rc', result.returncode, 'bytes', len(result.stdout), len(result.stderr),
          hashlib.sha256(result.stdout).hexdigest(), flush=True)
    if result.returncode or result.stderr or not result.stdout.splitlines()[-1].startswith(b'PASS '):
        sys.exit('failed mode '+flags)
    outputs.append(result.stdout)
if len(set(outputs)) != 1:
    sys.exit('outputs differ')
print('max verifier RSS KiB', resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)
for before, after, label in (
        ('return [[1, -g], [g, 1]]', 'return [[1, g], [-g, 1]]', '2D wall'),
        ('mm(w, inv) == solve', 'mm(inv, w) == solve', 'cancellation algebra'),
        ('1+2*t+q) for x', '1-2*t+q) for x', 'sphere'),
        ('return mul(b, a), qm(r, s)', 'return mul(b, a), qm(s, r)', 'affine associativity'),
        ('alpha = (2*t, 2*max(0., t)', 'alpha = (2*t, 1.', 'antipodes')):
    if source.count(before) != 1:
        sys.exit('stale mutation '+label)
    test = subprocess.run(['python3','-I','-O','-B','-'], input=source.replace(before, after).encode(),
                          capture_output=True, timeout=180)
    reason = test.stderr.decode().splitlines()[-1] if test.stderr else ''
    print('mutation', label, 'rc', test.returncode, reason, flush=True)
    if not test.returncode or reason != 'ArithmeticError: '+label:
        sys.exit('unexpected mutation result')
print('R4 PASS')
