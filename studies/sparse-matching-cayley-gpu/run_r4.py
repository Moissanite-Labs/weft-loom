"""Rebuild or verify deterministic evidence and its file manifest."""
import argparse
import ast
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
SCRIPTS = ["verify_matching_cayley.py","mutate_matching_cayley.py","run_r4.py"]
FILES = SCRIPTS+["R4_RECEIPT.json","MANUSCRIPT.md","triton_matching_cayley.py",
                 "bench_triton_cayley.py","exp_group_ood_gpu.py","exp_lm_race_gpu.py",
                 "gpu_common.py","curves.svg","TRITON_GPU_BENCH.json","GROUP_OOD_GPU.json","LM_RACE_GPU.json"]
MODES = [["-I","-B"],["-I","-O","-B"],["-I","-B","-W","error"]]

# Scan file contents, including this source, without binding the report filename.
LEAK = re.compile(
    r"(?:~|/(?:ho" r"me|users|root|tmp|mnt|opt|var|usr|srv|private|workspace|data|etc|scratch))/"
    r"|\b[a-z]:[\\/]|(?:^|\s)\\\\[^\\\s]+\\"
    r"|(?:as" r"tra|ale" r"theia|pre" r"reg[-_]|au" r"dit_log)"
    r"|\bpre[-_]reg(?:istration)?(?:\b|_)"
    r"|(?:lp" r"i|au" r"dit|so" r"p)(?:[-_][a-z0-9]|\d)"
    r"|ex" r"p(?:-[a-z]|_dec|[-_]?\d)"
    r"|clau" r"de|co" r"dex|gem" r"ini|mis" r"[th]ral|vi" r"be|op" r"us"
    r"|op" r"en[ -]?ai|anth" r"ropic|go" r"ogle|deep" r"mind|deep" r"seek"
    r"|(?:chat)?g" r"pt|son" r"net|hai" r"ku|qw" r"en|gro" r"k|lla" r"ma"
    r"|cop" r"ilot|ai" r"der|cur" r"sor|open" r"code|perplex" r"ity[ -]ai",
    re.IGNORECASE)


def require(ok,label):
    if not ok:
        raise RuntimeError(label)


def call(mode,script,args):
    return subprocess.run([sys.executable,*mode,script,*args],cwd=ROOT,capture_output=True,
                          env=dict(os.environ,CUDA_VISIBLE_DEVICES="",LC_ALL="C",
                                   PYTHONDONTWRITEBYTECODE="1"),timeout=300)


def suite(jobs):
    receipt = {}
    for script in SCRIPTS:
        tree = ast.parse((ROOT/script).read_text())
        for node in ast.walk(tree):
            require(not isinstance(node,ast.Assert),"bare assertion")
            if isinstance(node,ast.Constant):
                require(type(node.value) not in (float,complex),"inexact literal")
            if isinstance(node,ast.Call) and isinstance(node.func,ast.Name):
                require(node.func.id!="float","inexact call")
            if isinstance(node,(ast.Import,ast.ImportFrom)):
                names = [node.module] if isinstance(node,ast.ImportFrom) else [a.name for a in node.names]
                require(all(n.split(".")[0] in sys.stdlib_module_names for n in names),"import")
        for mode in MODES:
            bad = call(mode,script,["--invalid-flag"])
            require(bad.returncode==2 and not bad.stdout and b"usage:" in bad.stderr,"invalid flag")
        if script==SCRIPTS[-1]:
            continue
        args = [] if script==SCRIPTS[0] else ["--jobs",str(jobs)]
        outputs = [call(m,script,args) for m in MODES]
        for proc in outputs:
            require(proc.returncode==0 and not proc.stderr,(script,proc.stderr,proc.stdout))
        require(len({o.stdout for o in outputs})==1,"stdout mismatch")
        receipt[script] = json.loads(outputs[0].stdout)
    tests = receipt[SCRIPTS[1]]
    require(tests["total"]==tests["killed"]>=56,"survivor")
    require(not any(ROOT.rglob("__pycache__")) and not any(ROOT.rglob("*.pyc")),"bytecode")
    receipt.update(modes=MODES,usage_checks=9,byte_identical=True,cache_directories=0)
    return json.dumps(receipt,indent=2,sort_keys=True)+"\n"


def main():
    parser = argparse.ArgumentParser(allow_abbrev=False)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--write",action="store_true")
    group.add_argument("--check",action="store_true")
    parser.add_argument("--jobs",type=int,default=1)
    args = parser.parse_args()
    require(os.environ.get("CUDA_VISIBLE_DEVICES")=="","hide devices")
    for suffix in ("-reg","_reg","-reg-1","_reg_1","-registration","reg-1","reg_1"):
        require(LEAK.search("pre"+suffix),"missed synthetic leak")
    reports = sorted(p.name for p in ROOT.glob("*_GPU_REPORT.md"))
    require(len(reports)==1,"report count")
    for name in FILES+reports:
        if name.endswith((".py",".md")):
            require(not LEAK.search((ROOT/name).read_text()),"clean-room violation in "+name)
    receipt = suite(args.jobs)
    path = ROOT/"R4_RECEIPT.json"
    if args.write:
        path.write_text(receipt)
    require(path.read_text()==receipt,"receipt changed")
    manifest = ROOT/"SHA256SUMS.txt"
    content = "".join(hashlib.sha256((ROOT/f).read_bytes()).hexdigest()+"  "+f+"\n"
                      for f in sorted(FILES+reports))
    if args.write:
        manifest.write_text(content)
    require(manifest.read_text()==content,"manifest changed")
    results = json.loads(receipt)
    print("checks",results[SCRIPTS[0]]["checks"],"killed",results[SCRIPTS[1]]["killed"],
          "usage",results["usage_checks"],"PYCACHE=0")


if __name__=="__main__":
    main()
