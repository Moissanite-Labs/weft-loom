"""Recompute the entire paired run without changing the archived evidence."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent


def build(directory):
    flags = ["-I"] + ["-O"]*sys.flags.optimize + ["-B"]
    for option in sys.warnoptions:
        flags += ["-W", option]
    for script in ("study.py", "verify_exact_oracle.py"):
        result = subprocess.run([sys.executable, *flags, str(ROOT/script), str(directory)],
                                check=True, stdout=subprocess.PIPE)
        if script == "study.py" and result.stdout:
            raise ValueError("unexpected output from generator")
    (directory/"oracle_replay.txt").write_bytes(result.stdout)


def compare(directory):
    files = {p.name for p in ROOT.glob("*.csv")} | {"oracle_replay.txt"}
    if len(files) != 13 or files != {p.name for p in directory.iterdir()}:
        raise ValueError("output set changed")
    for name in sorted(files):
        if (ROOT/name).read_bytes() != (directory/name).read_bytes():
            raise ValueError("byte mismatch in " + name)
    print("12 CSVs and oracle_replay.txt match the archive byte for byte")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--out":
        dest = Path(sys.argv[2]).resolve()
        dest.mkdir(parents=True, exist_ok=True)
        if any(dest.iterdir()):
            raise ValueError("output directory must be empty")
        build(dest)
    elif len(sys.argv) == 1:
        with tempfile.TemporaryDirectory() as tmp:
            build(Path(tmp))
            compare(Path(tmp))
    else:
        raise SystemExit("usage: replay.py [--out EMPTY_DIRECTORY]")
