"""Replay in a temporary directory and compare every byte with the sealed tables."""
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def command(name, path):
    args = [sys.executable, "-I"]
    if sys.flags.optimize:
        args.append("-O")
    args.append("-B")
    if "error" in sys.warnoptions:
        args.extend(("-W", "error"))
    result = subprocess.run([*args, str(ROOT/name), str(path)], capture_output=True, check=False)
    if result.returncode or result.stderr:
        raise RuntimeError((name, result.returncode, result.stderr.decode()))
    return result.stdout


def replay():
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        command("study.py", directory)
        expected = sorted(p.name for p in ROOT.glob("*.csv"))
        if len(expected) != 13 or expected != sorted(p.name for p in directory.iterdir()):
            raise ValueError("unexpected results inventory")
        hashes = {}
        for name in expected:
            data = (directory/name).read_bytes()
            if data != (ROOT/name).read_bytes():
                raise ValueError("different bytes in "+name)
            hashes[name] = hashlib.sha256(data).hexdigest()
        oracle = command("verify_exact_oracle.py", directory)
        if oracle != (ROOT/"oracle_replay.txt").read_bytes():
            raise ValueError("oracle transcript differs")
        return {"csv_sha256": hashes, "oracle_sha256": hashlib.sha256(oracle).hexdigest()}


if __name__ == "__main__":
    print(json.dumps(replay(), sort_keys=True))
