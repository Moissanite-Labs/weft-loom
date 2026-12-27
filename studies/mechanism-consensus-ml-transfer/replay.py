"""Run generation and verification in the invoking interpreter mode."""
import os
os.environ.update(CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                  PYTHONDONTWRITEBYTECODE="1")
import subprocess
import sys
from pathlib import Path


def main():
    root = Path(__file__).resolve().parent
    dest = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else root
    cmd = [sys.executable, "-I"] + ["-O"]*sys.flags.optimize + ["-B"]
    for option in sys.warnoptions:
        cmd.extend(["-W", option])
    subprocess.run(cmd+[str(root/"study.py"), str(dest)], check=True)
    proof = subprocess.run(cmd+[str(root/"verify_exact_oracle.py"), str(dest)],
                           check=True, stdout=subprocess.PIPE).stdout
    (dest/"oracle_replay.txt").write_bytes(proof)
    sys.stdout.buffer.write(proof)


if __name__ == "__main__":
    main()
