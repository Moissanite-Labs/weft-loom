#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 PYTHONDONTWRITEBYTECODE=1
export OPENBLAS_NUM_THREADS=2 MKL_NUM_THREADS=2 NUMEXPR_NUM_THREADS=2
mkdir -p ../work/{tmp,results}
export TMPDIR="$PWD/../work/tmp"
py="${PYTHON:-python3}"
if [[ -z "${PYTHON:-}" ]] && ! "$py" -B -c 'import numpy' 2>/dev/null; then
    py="$HOME/.venvs/aletheia-gpu/bin/python"
fi
"$py" -B -c 'import numpy'
out=../work/results
bash build.sh | tee "$out/cpp.txt"
"$py" -B -W error verify.py | tee "$out/tests.txt"
"$py" -B -W error reasoning.py "$out" | tee "$out/reasoning.txt"
"$py" -B -W error bench.py "$out"
bash certify.sh
"$py" -B audit.py "$out"
if [[ -f results/sweep.csv ]]; then
    cmp results/sweep.csv "$out/sweep.csv"
    echo "Saved per-length counts reproduced"
fi
