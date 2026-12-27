"""Run both programs in three isolated interpreters and compare actual bytes."""
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FLAGS = (("-I", "-B"), ("-I", "-O", "-B"), ("-I", "-B", "-W", "error"))
FILES = {"bands", "contrasts", "limits", "observer", "pairs", "ports",
         "prediction", "probes", "routes", "states", "weights"}
ENV = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", CUDA_VISIBLE_DEVICES="", OMP_NUM_THREADS="4")


def run(flags, script, path):
    proc = subprocess.run([sys.executable, *flags, str(ROOT / script), str(path)],
                          cwd=ROOT, env=ENV, capture_output=True, timeout=90)
    if proc.returncode or proc.stderr:
        raise RuntimeError((script, flags, proc.stderr.decode()))
    return proc.stdout


def compare():
    reference = None
    receipts = []
    for flags in FLAGS:
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            stdout = run(flags, "study.py", folder)
            oracle = run(flags, "verify_exact_oracle.py", folder)
            batch = {"data/"+p.name: p.read_bytes() for p in folder.iterdir()}
            if set(batch) != {"data/"+name+".csv" for name in FILES}:
                raise ValueError("unexpected output files")
            batch["oracle_replay.txt"] = oracle
            for key, data in batch.items():
                if data != (ROOT / key).read_bytes():
                    raise ValueError((flags, key, "archive differs"))
            batch["study_stdout"] = stdout
            if reference is None:
                reference = batch
            elif reference != batch:
                raise ValueError((flags, "mode differs"))
            digests = {key: hashlib.sha256(buf).hexdigest() for key, buf in batch.items()}
            receipts.append({"flags": flags, "sha256": digests})
    return {"cpu_only": True, "byte_identical": True, "modes": receipts}


if __name__ == "__main__":
    print(json.dumps(compare(), indent=2, sort_keys=True))
