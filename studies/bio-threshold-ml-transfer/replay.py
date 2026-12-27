"""Run the study and independent verifier in the parent interpreter mode."""
import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
ENV = dict(os.environ, CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2",
           OPENBLAS_NUM_THREADS="2", PYTHONDONTWRITEBYTECODE="1")


def execute(script, folder):
    flags = ["-I", "-B"]
    if sys.flags.optimize:
        flags.insert(1, "-O")
    for option in sys.warnoptions:
        flags.extend(["-W", option])
    run = subprocess.run([sys.executable, *flags, str(ROOT/script), str(folder)],
                         capture_output=True, env=ENV)
    if run.returncode or run.stderr:
        raise RuntimeError(f"{script} exited {run.returncode}\n{run.stderr.decode()}")
    return run.stdout


def regenerate(folder):
    if execute("study.py", folder):
        raise RuntimeError("unexpected study output")
    receipt = execute("verify_exact_oracle.py", folder)
    if not receipt.endswith(b"All exact checks passed\n"):
        raise ValueError("incomplete oracle receipt")
    (folder/"oracle_replay.txt").write_bytes(receipt)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="write a fresh set of results here")
    args = parser.parse_args()
    if args.output is not None:
        regenerate(args.output.resolve())
        return
    with tempfile.TemporaryDirectory() as work:
        path = Path(work)
        regenerate(path)
        names = {p.name for p in path.iterdir()}
        if names != {p.name for p in ROOT.glob("*.csv")} | {"oracle_replay.txt"}:
            raise ValueError("result file set changed")
        for name in sorted(names):
            if (ROOT/name).read_bytes() != (path/name).read_bytes():
                raise ValueError(f"{name} changed")
            print(name, "OK")


if __name__ == "__main__":
    main()
