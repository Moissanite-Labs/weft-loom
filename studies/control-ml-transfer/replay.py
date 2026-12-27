#!/usr/bin/env -S python3 -I -B
"""Verify the sealed archive, rebuild temporary tables and exercise the checker."""
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
from fractions import Fraction
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ENV = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", CUDA_VISIBLE_DEVICES="",
           OMP_NUM_THREADS="4", LEAN_NUM_THREADS="4")


def seal():
    files = sorted(ROOT.rglob("*"))
    for path in files:
        if path.is_symlink() or path.name in {".lake", "__pycache__"} or path.suffix in {".pyc", ".html"}:
            raise ValueError(("generated files or links", path.name))
    sums = [hashlib.sha256(p.read_bytes()).hexdigest()+"  "+p.relative_to(ROOT).as_posix()
            for p in files if p.is_file() and p != ROOT / "SHA256SUMS"]
    if sorted(sums) != sorted((ROOT / "SHA256SUMS").read_text(encoding="ascii").splitlines()):
        raise ValueError("package inventory or checksum mismatch")
    print("verified", len(sums), "digests for", len(sums)+1, "files", flush=True)


def compare(args, record, limit):
    result = subprocess.run(args, cwd=ROOT, env=ENV, capture_output=True, timeout=limit, check=True)
    if result.stderr or result.stdout != (ROOT / record).read_bytes():
        raise ValueError("replay differs from "+record)
    print("matched", record, flush=True)


def negative_tests():
    with tempfile.TemporaryDirectory() as directory:
        folder = shutil.copytree(ROOT / "data", Path(directory) / "data")
        tables = sorted(folder.glob("*.csv"))
        for table in tables:
            original = table.read_bytes()
            lines = original.decode("ascii").splitlines()
            # Every final column contains an integer or a reduced fraction.
            prefix, last = lines[1].rsplit(",", 1)
            lines[1] = prefix+","+str(Fraction(last)+1)
            table.write_bytes(("\n".join(lines)+"\n").encode("ascii"))
            proc = subprocess.run([sys.executable, "-I", "-O", "-B", "verify_exact_oracle.py", str(folder)],
                                  cwd=ROOT, env=ENV, capture_output=True, timeout=90)
            if proc.returncode != 1 or b"ValueError:" not in proc.stderr:
                raise ValueError(("unexpected response to changed input", table.name))
            table.write_bytes(original)
        print("rejected", len(tables), "altered tables", flush=True)


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--lean"]):
        raise ValueError("only --lean is optional")
    seal()
    compare([sys.executable, "-I", "-B", "check_modes.py"], "mode_checks.json", 600)
    negative_tests()
    if sys.argv[1:]:
        compare(["bash", "lean/check.sh"], "lean_replay.txt", 1600)
    seal()
