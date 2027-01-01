#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 PYTHONDONTWRITEBYTECODE=1
export LEAN_NUM_THREADS=2
mkdir -p ../work/{tmp,lean,results}
export TMPDIR="$PWD/../work/tmp"
cp lean/{Local42.lean,lakefile.toml,lake-manifest.json,lean-toolchain} ../work/lean/
cd ../work/lean
{
    lean --version
    lake build --wfail
    lake env "$HOME/.local/bin/leanchecker" --fresh -v Local42
    echo 'fresh replay passed'
    cp Local42.lean Audit.lean
    awk '/^theorem / {print "#print axioms Local42."$2}' Local42.lean >> Audit.lean
    lake env lean Audit.lean > axioms.txt
    python3 -I -B - <<'PY'
from pathlib import Path
import re
src = Path("Local42.lean").read_text()
if re.findall(r"^import .*$",src,re.M) != ["import Init"] or re.search(
        r"\b(axiom|sorry|admit|native_decide|unsafe)\b",src):
    raise SystemExit("bad source")
names = re.findall(r"^theorem (\w+)",src,re.M)
lines = Path("axioms.txt").read_text().splitlines()
if not names or len(names) != len(lines):
    raise SystemExit("incomplete audit")
for name,line in zip(names,lines):
    key = repr("Local42."+name)
    if line == key+" does not depend on any axioms":
        continue
    start = key+" depends on axioms: ["
    if not line.startswith(start) or not line.endswith("]"):
        raise SystemExit(line)
    if set(line[len(start):-1].split(", ")) - {"propext","Quot.sound","Classical.choice"}:
        raise SystemExit(line)
print(len(names),"theorems checked for custom axioms")
PY
    cat axioms.txt
} 2>&1 | tee ../results/lean.txt
