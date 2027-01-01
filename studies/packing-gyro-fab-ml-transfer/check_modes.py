"""Run each study and oracle in isolation and compare actual bytes."""
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FLAGS = (("-I","-B"),("-I","-O","-B"),("-I","-B","-W","error"))
FILES = ("blocks","contrasts","edits","guards","lookup","packing","pairs","phases","quantization","steps")
ENV = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", CUDA_VISIBLE_DEVICES="",
           OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2")


def run(flags,script,folder):
    process = subprocess.run([sys.executable,*flags,str(ROOT/script),str(folder)],cwd=ROOT,
                             env=ENV,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    if process.returncode or process.stderr:
        raise RuntimeError((script,flags,process.stderr.decode()))
    return process.stdout


def compare():
    reference = None
    receipts = []
    for flags in FLAGS:
        with tempfile.TemporaryDirectory() as d:
            folder = Path(d)
            stdout = run(flags,"study.py",folder)
            oracle = run(flags,"verify_exact_oracle.py",folder)
            batch = {p.name:p.read_bytes() for p in folder.iterdir()}
            if set(batch)!={f+".csv" for f in FILES}:
                raise ValueError("unexpected file set")
            batch["oracle_replay.txt"] = oracle
            for name,content in batch.items():
                if content!=(ROOT/name).read_bytes():
                    raise ValueError((flags,"archive mismatch",name))
            batch["study_stdout"] = stdout
            if reference is None:
                reference = batch
            elif reference!=batch:
                raise ValueError("mode mismatch")
            digests = {name:hashlib.sha256(data).hexdigest() for name,data in batch.items()}
            receipts.append({"flags":flags,"sha256":digests})
    return {"cpu_only":True,"byte_identical":True,"modes":receipts}


if __name__=="__main__":
    print(json.dumps(compare(),indent=2,sort_keys=True))
