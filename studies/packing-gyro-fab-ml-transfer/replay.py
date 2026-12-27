#!/usr/bin/env -S python3 -I -B
"""Check a sealed package without replacing any stored result."""
import hashlib
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ENV = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", CUDA_VISIBLE_DEVICES="",
           OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2", LEAN_NUM_THREADS="2")


def seal():
    paths = sorted(ROOT.rglob("*"))
    if any(p.is_symlink() or p.name in {".lake","__pycache__"} or p.suffix==".pyc" for p in paths):
        raise ValueError("generated files or links")
    actual = {str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest()
              for p in paths if p.is_file() and p!=ROOT/"SHA256SUMS"}
    expected = (ROOT/"SHA256SUMS").read_text().splitlines()
    if sorted(expected)!=sorted(h+"  "+f for f,h in actual.items()):
        raise ValueError("package inventory or checksum mismatch")
    print("verified",len(actual),"digests for",len(actual)+1,"files",flush=True)


def compare(args,record):
    result = subprocess.run(args,cwd=ROOT,env=ENV,stdout=subprocess.PIPE,check=True)
    if result.stdout!=(ROOT/record).read_bytes():
        raise ValueError("replay differs from "+record)
    print("matched",record,flush=True)


if __name__=="__main__":
    if sys.argv[1:] not in ([],["--lean"]):
        raise ValueError("only --lean is optional")
    seal()
    compare([sys.executable,"-I","-B","check_modes.py"],"mode_checks.json")
    if sys.argv[1:]:
        compare(["bash","lean/check.sh"],"lean_replay.txt")
    seal()
