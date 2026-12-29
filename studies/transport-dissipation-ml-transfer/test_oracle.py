"""Negative checks on temporary copies. The archived CSVs remain untouched."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent


def main():
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        for csv in sorted(ROOT.glob("*.csv")):
            (folder/csv.name).write_bytes(csv.read_bytes())
        command = [sys.executable, "-I", "-O", "-B", str(ROOT/"verify_exact_oracle.py"), tmp]
        genuine = subprocess.run(command, check=True, capture_output=True)
        if genuine.stdout != (ROOT/"oracle_replay.txt").read_bytes():
            raise ValueError("genuine replay")
        print("Original evidence accepted under optimisation")
        for csv in sorted(folder.glob("*.csv")):
            data = csv.read_text()
            rows = data.splitlines()
            index = len(rows)//2
            prefix, _, _ = rows[index].rpartition(",")
            rows[index] = prefix + ",999999991"
            csv.write_text("\n".join(rows)+"\n")
            altered = subprocess.run(command, capture_output=True)
            reason = f"ValueError: {csv.stem} row {index} "
            if altered.returncode != 1 or reason not in altered.stderr.decode():
                raise ValueError(f"missed alteration in {csv.name}")
            csv.write_text(data)
            print(f"{csv.name} altered field rejected in row {index}")


if __name__ == "__main__":
    main()
