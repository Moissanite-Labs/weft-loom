"""Check source syntax and repeat both the study and oracle in three interpreters."""
import ast
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MODES = (("-I", "-B"), ("-I", "-O", "-B"), ("-I", "-B", "-W", "error"))


def run():
    counts = {p.relative_to(ROOT).as_posix(): sum(isinstance(n, ast.Assert) for n in
              ast.walk(ast.parse(p.read_text(encoding="utf-8")))) for p in sorted(ROOT.rglob("*.py"))}
    if any(counts.values()):
        raise ValueError(counts)
    checks = []
    first = None
    for flags in MODES:
        child = subprocess.run([sys.executable, *flags, str(ROOT/"replay.py")],
                               capture_output=True, check=False)
        if child.returncode or child.stderr:
            raise RuntimeError((flags, child.returncode, child.stderr.decode()))
        if first is None:
            first = child.stdout
        if child.stdout != first:
            raise ValueError("mode mismatch")
        checks.append(dict(flags=list(flags), exit_code=child.returncode,
                           stderr_bytes=len(child.stderr),
                           replay_sha256=hashlib.sha256(child.stdout).hexdigest()))
    return dict(ast_asserts=counts, modes=checks, byte_identical=True, **json.loads(first))


if __name__ == "__main__":
    report = json.dumps(run(), sort_keys=True, indent=2)+"\n"
    if sys.argv[1:] == ["--write"]:
        (ROOT/"mode_checks.json").write_bytes(report.encode())
    elif sys.argv[1:]:
        raise ValueError("usage: check_modes.py [--write]")
    elif (ROOT/"mode_checks.json").read_bytes() != report.encode():
        raise ValueError("saved mode report differs")
    print(report, end="")
