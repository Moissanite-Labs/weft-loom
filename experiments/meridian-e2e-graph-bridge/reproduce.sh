#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
root=$PWD
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 OMP_NUM_THREADS=2
export OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 LEAN_NUM_THREADS=2 LC_ALL=C
scratch=$(mktemp -d "$root/.replay.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
export TMPDIR="$scratch" XDG_CACHE_HOME="$scratch/cache"
mkdir -p "$XDG_CACHE_HOME"
cxx=${CXX:-g++}
flags=(-std=c++17 -Wall -Wextra -Werror -ffp-contract=off -Isrc)
if [[ ${1:-} == predict ]]; then
    "$cxx" -O3 "${flags[@]}" src/experiment.cpp -o "$scratch/meridian"
    "$scratch/meridian" "$@"
    exit
fi
[[ $# == 0 ]] || { echo "Run without arguments or use predict FILE BITS stream|batch" >&2; exit 2; }
sha256sum --quiet -c SHA256SUMS
py=${PYTHON:-python3}
# A local wheel cache can supply the array library on a bare system interpreter.
if ! "$py" -B -c 'import numpy' 2>/dev/null; then
    abi=$("$py" -B -c 'import sys; print(sys.implementation.cache_tag)')
    for folder in "$HOME"/.cache/uv/archive-v0/*; do
        if compgen -G "$folder/numpy/_core/_multiarray_umath.$abi-*.so" >/dev/null; then
            export PYTHONPATH="$folder${PYTHONPATH:+:$PYTHONPATH}"
            break
        fi
    done
fi
"$py" -B -c 'import numpy; print("Array library", numpy.__version__)'
"$cxx" -O3 "${flags[@]}" src/experiment.cpp -o "$scratch/meridian"
"$scratch/meridian" run "$scratch/rebuilt"
"$cxx" -O3 "${flags[@]}" tests/gradients.cpp -o "$scratch/gradients"
"$scratch/gradients" "$scratch/probes"
"$py" -B tests/gradients.py "$scratch/probes" "$scratch/rebuilt/gradient_parity.json"
"$py" -B tests/certify.py "$scratch/rebuilt" lean/Meridian.lean
"$py" -B tests/controls.py "$scratch/rebuilt" "$scratch/meridian" "$scratch"
for file in results/{accuracy.csv,failures.csv,routing.csv,training.csv,scores.csv,probes.csv,summary.json} results/models/*.mrd; do
    cmp "$file" "$scratch/rebuilt/${file#results/}"
done
cat "$scratch/rebuilt/throughput.csv"
"$cxx" -O1 -g "${flags[@]}" -fno-omit-frame-pointer -no-pie \
    -fsanitize=address,undefined -fno-sanitize-recover=all src/experiment.cpp -o "$scratch/sanitized"
ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 UBSAN_OPTIONS=halt_on_error=1 \
    "$scratch/sanitized" quick "$scratch/smoke"
cp -r lean "$scratch/lean"
(
    cd "$scratch/lean"
    lean --version | grep -F 'version 4.37.1'
    lake build --wfail 2>&1 | tee "$scratch/build.log"
    [[ $(grep -c 'does not depend on any axioms' "$scratch/build.log") == 143 ]]
    lake env "$HOME/.local/bin/leanchecker" --fresh -v Meridian
)
sha256sum --quiet -c SHA256SUMS
echo 'Reproduction passed'
