#!/usr/bin/env bash
# Wait for a clear window (no lean/lake process + >= 12 GiB MemAvailable) then run the
# guarded ASTRA-3 GPU campaign. Bounded retry (~30 min).
set -u
cd "$HOME/Projects/expedition/scratch/sprint_dec24/codex_ultra_blitz_dec29/astra3_multilane_spinor_graph_gpu" || exit 1

GUARD="$HOME/.gemini/config/plugins/aletheia-research/scripts/host_resource_guard.py"
PY="$HOME/.venvs/aletheia-gpu/bin/python3"
MIN_KB=$((12 * 1024 * 1024))

clear=0
for i in $(seq 1 120); do
  lean="$(pgrep -x lake 2>/dev/null | head -1; pgrep -x leanchecker 2>/dev/null | head -1)"
  memkb="$(awk '/MemAvailable/{print $2}' /proc/meminfo)"
  if [ -z "$lean" ] && [ "${memkb:-0}" -ge "$MIN_KB" ]; then
    echo "CLEAR at iteration $i: MemAvailable=$((memkb/1024))MiB"
    clear=1
    break
  fi
  sleep 15
done

if [ "$clear" -ne 1 ]; then
  echo "TIMED_OUT waiting for a clear window (lean/ram busy)"
  exit 3
fi

PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True "$PY" -I -B "$GUARD" \
  --exec --min-mem-gib 12 --require-gpu-idle --timeout-seconds 900 -- \
  "$PY" -I -B train_astra3.py 2>&1
echo "GUARD_EXIT=$?"
