#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2 MKL_NUM_THREADS=2
export PYTHONDONTWRITEBYTECODE=1
work=$(mktemp -d "$PWD/.verify.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" XDG_CACHE_HOME="$work" REPLAY="$work/replay"
PYTHON=${PYTHON:-python3}
CXX=${CXX:-g++}
"$PYTHON" -B -c 'import sys,numpy; print("Python",sys.version.split()[0],"NumPy",numpy.__version__)'
"$CXX" --version | head -n 1
flags=(-std=c++17 -Wall -Wextra -Werror -ffp-contract=off)
"$CXX" "${flags[@]}" -O2 replay.cpp -o "$REPLAY"
"$PYTHON" -B -W error test_engine.py
if [[ ${SANITIZE:-0} = 1 ]]; then
  "$CXX" "${flags[@]}" -O1 -g -D_GLIBCXX_ASSERTIONS -fsanitize=undefined,address \
    -fno-sanitize-recover=all -fno-omit-frame-pointer replay.cpp -o "$REPLAY"
  "$PYTHON" -B -W error test_engine.py
fi
"$PYTHON" -B -W error certificates.py > "$work/exact.json"
"$PYTHON" -B -W error experiment.py > "$work/experiment.json"
"$PYTHON" -B -W error pipeline.py demo "$work/demo" > "$work/report.json"
"$PYTHON" -B -W error pipeline.py fit "$work/demo/donor.npz" "$work/demo/new.npz" \
    --ranks 4 3 3 3 > "$work/fit.json"
"$PYTHON" -B -W error pipeline.py audit "$work/demo/new.npz" "$work/demo/test.npz" \
    --span 8 --rank 8 --hot 8 > "$work/audit.json"
cmp "$work/exact.json" results/exact.json
"$PYTHON" -B -W error - "$work" <<'PY'
import json
import math
from pathlib import Path
import sys

def compare(a, b, where):
    if isinstance(a, dict):
        if a.keys() != b.keys():
            raise ValueError(where)
        for key in a:
            compare(a[key], b[key], where+"."+key)
    elif isinstance(a, list):
        for j, (x, y) in enumerate(zip(a,b,strict=True)):
            compare(x,y,where+str(j))
    elif isinstance(a,float):
        if not math.isclose(a,b,rel_tol=1e-7,abs_tol=1e-11):
            raise ArithmeticError((where,a,b))
    elif a!=b:
        raise ValueError((where,a,b))

work = Path(sys.argv[1])
compare(json.loads(Path("results/experiment.json").read_text()),
        json.loads((work/"experiment.json").read_text()), "experiment")
report=json.loads((work/"report.json").read_text())
for name in ("audit","fit"):
    compare(report[name],json.loads((work/(name+".json")).read_text()),name)
print("Verified exact witnesses, five seeds and CLI round trips")
PY
if grep -En '^[[:space:]]*(axiom|opaque|unsafe)|\b(sorry|admit|native_decide)\b' Local43.lean; then
  exit 1
fi
test "$(grep '^import ' Local43.lean)" = 'import Init'
cp Local43.lean lake-manifest.json lakefile.toml lean-toolchain "$work/"
(
  cd "$work"
  lean --version
  lake build --wfail
  lake env "$HOME/.local/bin/leanchecker" --fresh -v Local43
  {
    echo 'import Local43'
    awk '/^theorem / {print "#print axioms Local43."$2}' Local43.lean
  } > Check.lean
  lake env lean Check.lean | tee axioms.log
  if grep 'depends on axioms' axioms.log | sed 's/.*depends on axioms: //' |
      sed -e 's/propext//g;s/Classical.choice//g;s/Quot.sound//g' | grep -E '[[:alnum:]]'; then
    exit 1
  fi
)
echo 'All checks passed'

