"""Require byte parity in three isolated runs and against the shipped ledgers."""
import ast
import csv
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
MODES = [["-I", "-B"], ["-I", "-O", "-B"], ["-I", "-B", "-W", "error"]]
CAP = dict(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2",
           OPENBLAS_NUM_THREADS="2", PYTHONDONTWRITEBYTECODE="1")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def reject_edits(out):
    """Change one well-formed field in each disposable ledger and require a local error."""
    edits = {"routing": "mass", "drift": "i0", "sequence": "near", "groups": "variance",
             "modules": "core", "pairs": "benefit", "contrasts": "holm"}
    receipts = {}
    for name, field in edits.items():
        path = out/(name+".csv")
        clean = path.read_bytes()
        rows = list(csv.reader(clean.decode().splitlines()))
        j = rows[0].index(field)
        rows[1][j] = "0" if rows[1][j] != "0" else "1"
        with path.open("w", newline="") as handle:
            csv.writer(handle, lineterminator="\n").writerows(rows)
        run = subprocess.run([sys.executable, *MODES[1], str(ROOT/"verify_exact_oracle.py"), str(out)],
                             capture_output=True, env={**os.environ, **CAP})
        path.write_bytes(clean)
        if run.returncode == 0 or f"ValueError: {name} (".encode() not in run.stderr:
            raise ValueError(f"unrecognised response to changed field {name}.{field}")
        receipts[name] = {"field": field, "rejected": True}
    return receipts


def main():
    scripts = {}
    for file in sorted(ROOT.glob("*.py")):
        tree = ast.parse(file.read_bytes())
        if any(isinstance(node, ast.Assert) for node in ast.walk(tree)):
            raise ValueError(f"removable check in {file.name}")
        scripts[file.name] = digest(file)
    ledgers = {str(f.relative_to(ROOT)) for f in ROOT.rglob("*.csv")
               if ".lake" not in f.parts and "__pycache__" not in f.parts}
    if len(ledgers) != 7:
        raise ValueError("unexpected CSV set")
    expected = sorted(ledgers | {"oracle_replay.txt"})
    record = {"python": sys.version.split()[0], "environment": CAP,
              "preregistration_sha256": digest(ROOT/"PREREGISTRATION.json"),
              "script_sha256": scripts, "modes": []}
    for flags in MODES:
        with tempfile.TemporaryDirectory() as work:
            out = Path(work)
            run = subprocess.run([sys.executable, *flags, str(ROOT/"replay.py"), "--output", work],
                                 capture_output=True, env={**os.environ, **CAP})
            if run.returncode != 0 or run.stderr or run.stdout:
                raise RuntimeError(f"mode {flags} failed {run.returncode}: {run.stderr.decode()}")
            if sorted(x.name for x in out.iterdir()) != expected:
                raise ValueError("incomplete output set")
            hashes = {}
            for name in expected:
                if (ROOT/name).read_bytes() != (out/name).read_bytes():
                    raise ValueError(f"{flags} mismatch for {name}")
                hashes[name] = digest(out/name)
            record["modes"].append({"flags": flags, "exit": run.returncode,
                                    "stderr_bytes": len(run.stderr), "sha256": hashes})
            if flags == MODES[-1]:
                record["negative_controls_optimized"] = reject_edits(out)
    record["all_byte_identical"] = True
    (ROOT/"mode_checks.json").write_text(json.dumps(record, indent=2, sort_keys=True)+"\n")
    print("Three modes matched all seven CSV files and oracle_replay.txt")


if __name__ == "__main__":
    main()
