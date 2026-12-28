#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export HF_HUB_OFFLINE=1 PYTHONDONTWRITEBYTECODE=1 PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True OMP_NUM_THREADS=2
export OPENBLAS_NUM_THREADS=2
PYTHON_BIN="${PYTHON_BIN:-python3}"
GUARD_CMD="${GUARD_CMD:-}"
case "$1" in
  A|B) script="$1.py" ;;
  *) exit 2 ;;
esac
export TRITON_CACHE_DIR="$(mktemp -d "$PWD/.jit.XXXXXXXX")"
export CUDA_CACHE_PATH="$TRITON_CACHE_DIR/driver" TORCHINDUCTOR_CACHE_DIR="$TRITON_CACHE_DIR/inductor"
trap 'rm -rf -- "$TRITON_CACHE_DIR"' EXIT
rc=0
if [[ -n "$GUARD_CMD" ]]; then
    "$PYTHON_BIN" -I -B "$GUARD_CMD" --exec --min-mem-gib 12 --require-gpu-idle --timeout-seconds 900 -- "$PYTHON_BIN" -I -B "$script" || rc=$?
else
    "$PYTHON_BIN" -I -B "$script" || rc=$?
fi
for i in {1..10}; do
    used=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits -i 0)
    if [[ $used =~ ^[0-9]+$ ]] && ((used<50)); then
        echo "$used" | tee "$1.teardown_mib.txt"
        exit "$rc"
    fi
    sleep 1
done
exit 1
