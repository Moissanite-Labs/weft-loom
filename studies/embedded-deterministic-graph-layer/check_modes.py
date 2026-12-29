"""Check both replays under isolation, optimisation and strict warnings."""
import ast
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parent
record = sys.argv[1:] == ["--record"]
if not record and sys.argv[1:]:
    raise SystemExit("Unknown mode")
files = sorted(root.rglob("*.py"))
for file in files:
    if any(isinstance(x, ast.Assert) for x in ast.walk(ast.parse(file.read_bytes()))):
        raise SystemExit(file.name)
report = {"checked_sources": [x.name for x in files], "bare_assertions": 0,
          "python": sys.version.split()[0], "modes": []}
for name in ("verify_exact_oracle.py", "stress.py"):
    expected = None
    for flags in (["-I", "-B"], ["-I", "-O", "-B"], ["-I", "-B", "-W", "error"]):
        proc = subprocess.run([sys.executable, *flags, name], capture_output=True, cwd=root)
        if proc.returncode or proc.stderr or not proc.stdout:
            raise SystemExit(name+" failed "+proc.stderr.decode())
        if expected is None:
            expected = proc.stdout
        if expected != proc.stdout:
            raise SystemExit(name+" output differs")
        report["modes"].append(dict(source=name, flags=flags, status=proc.returncode,
                                    stderr_bytes=len(proc.stderr), stdout_bytes=len(proc.stdout),
                                    sha256=sha256(proc.stdout).hexdigest()))
    if name == "verify_exact_oracle.py":
        replay = root/"oracle_replay.txt"
        if record and not replay.exists():
            replay.write_bytes(expected)
        if replay.read_bytes() != expected:
            raise SystemExit("Different replay")
print(json.dumps(report, indent=2))
