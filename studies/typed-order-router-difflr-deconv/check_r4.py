"""Recreate the three-mode receipt and audit the standalone verifier's syntax."""
import ast
from hashlib import sha256
import json
from pathlib import Path
import subprocess

root=Path(__file__).resolve().parent
script=root/'verify_exact_identities.py'
tree=ast.parse(script.read_bytes())
for node in ast.walk(tree):
    if isinstance(node,ast.Assert) or isinstance(node,ast.Constant) and isinstance(node.value,(float,complex)):
        raise ValueError('Forbidden syntax')
    if isinstance(node,ast.BinOp) and isinstance(node.op,ast.Div):
        if isinstance(node.left,ast.Constant) and isinstance(node.right,ast.Constant):
            raise ValueError('Unreviewed literal division')
items=[]
for mode in ('-I -B','-I -O -B','-I -B -W error'):
    process=subprocess.run(['python3',*mode.split(),str(script)],capture_output=True)
    if process.returncode or process.stderr:
        raise RuntimeError((mode,process.returncode,process.stderr))
    if items and process.stdout!=ref:
        raise ValueError('Output mismatch')
    ref=process.stdout
    items.append(dict(flags=mode,rc=process.returncode,stderr_bytes=len(process.stderr),
                      stdout_sha256=sha256(ref).hexdigest(),stdout_bytes=len(ref)))
if json.loads(ref)['status']!='PASS':
    raise ValueError('Certificate failed')
out=dict(source_sha256=sha256(script.read_bytes()).hexdigest(),runs=items,stdout=ref.decode())
(root/'R4.json').write_text(json.dumps(out,sort_keys=True,indent=2)+'\n')
print(json.dumps(out,sort_keys=True))
