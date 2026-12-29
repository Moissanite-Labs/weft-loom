#!/usr/bin/env -S python3 -I -B
"""Compare fresh simulations, oracle output and independent CSV audits in three modes."""
import argparse
import ast
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
MODES = (("-I","-B"), ("-I","-O","-B"), ("-I","-B","-W","error"))


def check(test, reason):
    if not test:
        raise RuntimeError(reason)


def digest(content):
    return hashlib.sha256(content).hexdigest()


def run(flags, script, *args):
    p = subprocess.run([sys.executable,*flags,str(ROOT/script),*args],capture_output=True)
    check(p.returncode == 0 and not p.stderr, (flags,script,p.returncode,p.stderr))
    return p.stdout, dict(exit=p.returncode, stderr_bytes=len(p.stderr), stdout_sha256=digest(p.stdout))


def main(record):
    for f in ROOT.rglob("*.py"):
        tree = ast.parse(f.read_bytes(),filename=f.name)
        check(not any(isinstance(v,ast.Assert) for v in ast.walk(tree)), f.name)
    report = dict(python=sys.version.split()[0], bare_asserts=0, modes=[])
    baseline = None
    for flags in MODES:
        with tempfile.TemporaryDirectory() as path:
            oracle, o = run(flags,"verify_exact_oracle.py")
            study, s = run(flags,"study.py","--out",path)
            audit, a = run(flags,"replay.py","--audit",path)
            csvs = {p.name:p.read_bytes() for p in sorted(Path(path).glob("*.csv"))}
            check(len(csvs) == 10,"CSV inventory")
            values = (oracle,study,audit,csvs)
            if baseline is None:
                baseline = values
            check(baseline == values, "mode mismatch")
            report["modes"].append(dict(flags=list(flags),oracle=o,study=s,replay_audit=a,
                                        csv_sha256={k:digest(v) for k,v in csvs.items()}))
    report.update(identical_csv=True,identical_oracle_stdout=True,identical_study_and_audit_stdout=True)
    files = dict(baseline[3])
    files["oracle_replay.txt"] = baseline[0]
    if record:
        files["mode_checks.json"] = (json.dumps(report,indent=2,sort_keys=True)+"\n").encode()
        for name,content in files.items():
            (ROOT/name).write_bytes(content)
    check({p.name for p in ROOT.glob("*.csv")} == set(baseline[3]), "saved CSV inventory")
    for name,content in files.items():
        check((ROOT/name).read_bytes() == content,"saved "+name)
    print("3 modes, 10 CSVs, identical bytes and stdout, empty stderr, no bare assertions")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record",action="store_true",help="write evidence after parity succeeds")
    main(parser.parse_args().record)
