"""Rebuild in isolated directories and compare raw bytes, including the oracle's stdout."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
import ast
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MODES = (("-I","-B"), ("-I","-O","-B"), ("-I","-B","-W","error"))


def files(folder):
    return {p.name:p.read_bytes() for p in sorted(folder.iterdir())
            if p.suffix == ".csv" or p.name == "oracle_replay.txt"}


def main():
    scripts = sorted(ROOT.glob("*.py"))
    for script in scripts:
        if any(isinstance(node, ast.Assert) for node in ast.walk(ast.parse(script.read_bytes()))):
            raise ValueError("bare assertion in "+script.name)
    reference = files(ROOT)
    if len(reference) != 9 or "oracle_replay.txt" not in reference:
        raise ValueError("incomplete reference set")
    records = {}
    for flags in MODES:
        label = " ".join(("python3",*flags))
        with tempfile.TemporaryDirectory() as temp:
            proc = subprocess.run([sys.executable,*flags,str(ROOT/"replay.py"),temp],
                                  check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            actual = files(Path(temp))
            if proc.stderr or proc.stdout != actual["oracle_replay.txt"]:
                raise ValueError((label,"unexpected process output",proc.stderr))
            if actual != reference:
                raise ValueError((label,[k for k in set(actual)|set(reference)
                                         if actual.get(k) != reference.get(k)]))
            records[label] = dict(exit_code=proc.returncode,
                                  sha256={k:hashlib.sha256(v).hexdigest() for k,v in actual.items()})
            print(label, "matches", len(reference), "files", flush=True)
    record = dict(byte_identical=True, csv_count=len(reference)-1, modes=records,
                  python=sys.version.split()[0], bare_assertions=0,
                  scripts={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in scripts})
    (ROOT/"mode_checks.json").write_text(json.dumps(record, indent=2, sort_keys=True)+"\n")


if __name__ == "__main__":
    main()
