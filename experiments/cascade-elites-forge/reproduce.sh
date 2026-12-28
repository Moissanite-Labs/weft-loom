#!/usr/bin/env bash
# Offline reproduction in a private temporary directory. The installed theorem checker is required.
set -euo pipefail
cd -- "$(dirname -- "$0")"
base="$PWD"
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 OMP_NUM_THREADS=2
export OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 PYTHONHASHSEED=0
export PYTHONPATH="$base/src/python"
sha256sum -c SHA256SUMS
work="$(mktemp -d "$base/.replay.XXXXXXXX")"
trap 'python3 -I -B -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
export TMPDIR="$work" XDG_CACHE_HOME="$work/cache" CASCADE_QUANT="$work/quant.so"
mkdir -p "$work/results"
compiler="${CXX:-g++}"
flags=(-std=c++17 -Wall -Wextra -Werror)
"$compiler" "${flags[@]}" -O3 -fPIC -shared src/cpp/quant.cpp -o "$CASCADE_QUANT"
"$compiler" "${flags[@]}" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer \
    -fno-sanitize-recover=all tests/native.cpp -o "$work/native"
ASAN_OPTIONS=halt_on_error=1 UBSAN_OPTIONS=halt_on_error=1 "$work/native"
echo 'Native address and undefined behaviour checks passed.'
python3 -W error -m unittest discover -s tests -v
python3 src/python/native_bench.py > "$work/native.json"
python3 - "$work/native.json" <<'PYTHON'
import json, sys
from pathlib import Path
def signatures(path):
    return [(x["bits"], x["coordinates"], x["digest"]) for x in json.loads(Path(path).read_text())]
if signatures(sys.argv[1]) != signatures("results/native.json"):
    raise SystemExit("native checksum mismatch")
PYTHON

verify_proofs() (
    cp -r lean "$work/lean"
    cd "$work/lean"
    export ELAN_TOOLCHAIN=leanprover/lean4:v4.37.1
    name=leanprover--lean4---v4.37.1
    installed="${ELAN_HOME:-$HOME/.elan}/toolchains/$name"
    test -x "$installed/bin/lean"
    export ELAN_HOME="$work/elan"
    mkdir -p "$ELAN_HOME/toolchains"
    ln -s "$installed" "$ELAN_HOME/toolchains/$name"
    export PATH="$installed/bin:$PATH"
    lean --version | grep -F 'version 4.37.1'
    test "$(grep '^import ' CascadeProofs.lean)" = 'import Init'
    if grep -En '\b(sorry|axiom|admit)\b' CascadeProofs.lean; then exit 1; fi
    lake build --wfail 2>&1 | tee "$work/build.log"
    test "$(grep -c '^theorem ' CascadeProofs.lean)" -eq 19
    test "$(grep -c 'does not depend on any axioms' "$work/build.log")" -eq 19
    lake env "$HOME/.local/bin/leanchecker" --fresh -v CascadeProofs
)

replay_search() (
    for task in matmul q3 q4; do
        python3 src/python/benchmark.py "$task" "$work/results" > "$work/$task.log"
        cmp "results/$task.jsonl" "$work/results/$task.jsonl"
        cmp "results/$task-events.jsonl" "$work/results/$task-events.jsonl"
        echo "Reproduced $task"
    done
    python3 src/python/assess.py "$work/results"
    cmp results/summary.json "$work/results/summary.json"
    python3 -c 'import json,sys; sys.exit(not json.load(open(sys.argv[1]))["all_primary_passed"])' \
        "$work/results/summary.json"
)
verify_proofs & proof_job=$!
replay_search & search_job=$!
status=0
wait "$proof_job" || status=1
wait "$search_job" || status=1
if ((status)); then exit 1; fi
# Use the observed proposal counts. Machine speeds need not agree.
python3 src/python/cpu_trial.py "$work/results" --replay results/cpu-prefixes.jsonl
cmp results/cpu-prefixes.jsonl "$work/results/cpu-prefixes.jsonl"
cmp results/cpu-summary.json "$work/results/cpu-summary.json"
echo 'All evidence replayed.'
