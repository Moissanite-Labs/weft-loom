"""Compare whole byte streams with the archive and across three isolated runs."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
from pathlib import Path
from hashlib import sha256
import json
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
MODES = ["-I -B", "-I -O -B", "-I -B -W error"]


def main():
    names = sorted(p.name for p in ROOT.glob("*.csv"))+["oracle_replay.txt"]
    if len(names) != 13:
        raise ValueError("expected 12 CSVs and one oracle replay")
    archive = {name:(ROOT/name).read_bytes() for name in names}
    hashes = {}
    first = None
    for flags in MODES:
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            subprocess.run([sys.executable, *flags.split(), str(ROOT/"replay.py"), "--out", tmp],
                           check=True)
            data = {f.name:f.read_bytes() for f in folder.iterdir()}
            if data != archive or (first is not None and data != first):
                raise ValueError("output mismatch for " + flags)
            first = data
            hashes["python3 "+flags] = {n:sha256(data[n]).hexdigest() for n in names}
    report = {"byte_identical":True, "archive_match":True, "file_count":len(names),
              "sha256_by_mode":hashes, "python":sys.version.split()[0]}
    (ROOT/"mode_checks.json").write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print("All three modes match each other and the archive on all 13 outputs")


if __name__ == "__main__":
    main()
