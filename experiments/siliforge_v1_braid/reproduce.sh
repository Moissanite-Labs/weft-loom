#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname -- "$0")"
source ./cpu.sh
sha256sum -c SHA256SUMS
work=$(mktemp -d "$PWD/../.siliforge.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" XDG_CACHE_HOME="$work/cache" PYTHONPATH="$PWD/src/python"
export BRAID_BINARIES="$work/braid:$work/checked"
export ASAN_OPTIONS="detect_leaks=1:halt_on_error=1"
export UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1"
"$PYTHON" -W error - <<'PY'
import os, sys, numpy
if os.getenv("CUDA_VISIBLE_DEVICES") != "" or "torch" in sys.modules:
    raise RuntimeError("need CPU-only process")
print("Python", sys.version.split()[0], "NumPy", numpy.__version__)
PY
g++ --version | sed -n '1p'
flags=(-std=c++17 -Wall -Wextra -Werror -ffp-contract=off)
g++ -O3 "${flags[@]}" src/cpp/braid.cpp -o "$work/braid"
g++ -O1 -g "${flags[@]}" -D_GLIBCXX_ASSERTIONS -fno-omit-frame-pointer \
    -fno-sanitize-recover=all -fsanitize=address,undefined -no-pie \
    src/cpp/braid.cpp -o "$work/checked"
"$PYTHON" -W error -m unittest discover -s tests -v
./forge demo "$work/demo"
"$PYTHON" -W error src/python/planner.py "$work/manifests"
diff -r results/manifests "$work/manifests"
"$PYTHON" -W error src/python/footprints.py "$work/manifests" "$work/footprints.csv"
cmp results/footprints.csv "$work/footprints.csv"
"$PYTHON" -W error src/python/audit.py "$work/results" "$work/fixtures" \
    "$work/braid" "$work/checked"
for file in matrix.csv trials.csv matrix.json; do
    cmp "results/$file" "$work/results/$file"
done
cp -r lean "$work/"
here=$PWD
(cd "$work/lean" && bash "$here/tests/proofs.sh")
cmp results/axioms.txt "$work/lean/actual.txt"
if [[ -n "${APROS_GATE:-}" ]]; then
    for file in *.md; do
        "$PYTHON" -I -B "$APROS_GATE" "$file" --dupes --strict
    done
fi
sha256sum -c --quiet SHA256SUMS
echo "All CPU checks passed"
