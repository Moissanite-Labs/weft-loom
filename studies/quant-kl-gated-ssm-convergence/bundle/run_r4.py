"""Recheck the frozen measurement, derived claims, mutation matrix and inventory."""
import argparse
import ast
import os
from pathlib import Path
import subprocess
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
import verify_nvidia_convergence as v

ROOT = v.ROOT
RUNNER = "run_r4.py"
VERIFY = "verify_nvidia_convergence.py"
MUTATE = "mutate_nvidia_convergence.py"
GPU = "gpu_validate_nvidia_convergence.py"
RECEIPT = "R4_RECEIPT.json"
MANIFEST = "SHA256SUMS.txt"
SCRIPTS = [RUNNER,VERIFY,MUTATE,GPU,"assemble.py","report.py","exact.py","independent_checks.py"]
CPU_PINS = {
    "assemble.py": "7ab269def02fb3ab802b521385383acb819b3b105eaf7db26d92b6e90775c5b2",
    "exact.py": "539cc4398a0f5a171edccfbd6795e2e4d18c1e5d1b1f67c1a8bee65b04be6da6",
    "independent_checks.py": "d1d4bbac62928c757794fdcb1cde9ece5fb51a4d92ac359824300460885fe940",
    "mutate_nvidia_convergence.py": "215f4520d718d272fd39d30bc1d8cdea1e25d90b48afc59c607bf4dd58fc9020",
    "report.py": "9e33bfb888108867d30b646614761660293b5e7cd1dd47352248bd63108963b9",
    "verify_nvidia_convergence.py": "baf41fac0523ab324813a4108c59dc490aa56671e90148dd01d65bbdfd676391",
}
TRACKED = sorted([*SCRIPTS,*v.DOCS,"DESIGN.md",v.RAW,v.CERT])
MODES = [("-I","-B"),("-I","-B","-O"),("-I","-B","-W","error")]


def hygiene():
    v.need(not list(ROOT.rglob("__pycache__")) and not list(ROOT.rglob("*.py[co]")),"cache")
    v.need(all(not p.is_symlink() and p.is_file() and p.name in
               TRACKED+[RECEIPT,MANIFEST] for p in ROOT.iterdir()),"inventory")
    for name in TRACKED+[n for n in (RECEIPT,MANIFEST) if (ROOT/n).exists()]:
        raw = (ROOT/name).read_bytes()
        v.need(b"\r" not in raw and raw.endswith(b"\n"),"line endings")
        v.need(v.clean(raw.decode(),name in (*v.DOCS,"DESIGN.md")),"clean-room "+name)
        if name not in SCRIPTS:
            continue
        tree = ast.parse(raw,filename=name)
        for node in ast.walk(tree):
            v.need(not isinstance(node,ast.Assert),name+" assert")
            if name!=GPU:
                v.need(not (isinstance(node,ast.Constant) and type(node.value).__name__ in ("float","complex")),
                       name+" literal")
                v.need(not (isinstance(node,ast.Name) and node.id in
                            ("float","complex","torch","numpy","decimal")),name+" arithmetic")


def call(mode,script,*args,usage=False):
    result = subprocess.run([sys.executable,*mode,script,*args],cwd=ROOT,
                            env={**os.environ,"CUDA_VISIBLE_DEVICES":"","PYTHONDONTWRITEBYTECODE":"1"},
                            text=True,capture_output=True,timeout=150)
    if usage:
        v.need(result.returncode==2 and "usage:" in result.stderr and not result.stdout,"usage "+script)
    else:
        v.need(result.returncode==0 and not result.stderr,script+" "+result.stderr)
    return result.stdout.strip()


def audit(jobs):
    hygiene()
    original = {name:v.sha(name) for name in TRACKED}
    # Diagnose functional changes first. Never regenerate pins as part of --write.
    v.verify(*v.load())
    v.need(set(CPU_PINS)==set(SCRIPTS)-{RUNNER,GPU},"source inventory")
    for name,digest in CPU_PINS.items():
        v.need(original[name]==digest,"source pin "+name)
    modes = []
    for mode in MODES:
        check = call(mode,VERIFY)
        mutation = call(mode,MUTATE,"--jobs",str(jobs))
        v.need(mutation=="mutants=212 killed=212 survivors=0 misattributions=0 "
               "exception_only=0 inputs=176 sources=36","mutation")
        v.need(check.startswith("PASS ") and check.endswith(v.SEAL),"verification")
        if modes:
            v.need((check,mutation)==(modes[0]["verify"],modes[0]["mutation"]),"mode parity")
        modes.append(dict(flags=list(mode),verify=check,mutation=mutation))
    bad = [(VERIFY,["--unknown"]),("assemble.py",["--bad"]),(MUTATE,["--jobs","0"]),
           (MUTATE,["--jobs","3"]),(RUNNER,[]),(RUNNER,["--write","--check"]),
           (RUNNER,["--check","--jobs","0"]),(RUNNER,["--check","--typo"])]
    for script,args in bad:
        call(MODES[0],script,*args,usage=True)
    hygiene()
    v.need(original=={name:v.sha(name) for name in TRACKED},"source change")
    return dict(schema=2,modes=modes,usage=len(bad),asserts=0,exact_float_literals=0,
                clean_room="PASS",pycache=0,files=original,gpu_sha256=v.SEAL)


def main():
    parser = argparse.ArgumentParser(allow_abbrev=False)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--write",action="store_true")
    group.add_argument("--check",action="store_true")
    parser.add_argument("--jobs",type=int,choices=(1,2),default=2)
    args = parser.parse_args()
    result = audit(args.jobs)
    receipt = v.dump(result).encode()
    if args.write:
        (ROOT/RECEIPT).write_bytes(receipt)
    v.need((ROOT/RECEIPT).read_bytes()==receipt,"receipt mismatch")
    hashes = "".join(v.sha(name)+"  "+name+"\n" for name in sorted(TRACKED+[RECEIPT])).encode()
    if args.write:
        (ROOT/MANIFEST).write_bytes(hashes)
    v.need((ROOT/MANIFEST).read_bytes()==hashes,"manifest mismatch")
    hygiene()
    print("R4", "WRITE" if args.write else "CHECK","PASS modes=3 usage=8",
          result["modes"][0]["mutation"],"asserts=0 exact_floats=0 clean=PASS PYCACHE=0")


if __name__=="__main__":
    try:
        main()
    except v.Invalid as error:
        raise SystemExit("Invalid: "+str(error)) from None
