#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "$1" in linear|spin) phase=$1 ;; *) exit 2 ;; esac
sha256sum -c PREREGISTRATION.sha256
sha256sum -c "receipts/$phase.sources"
if pgrep -x 'lean|lake|leanchecker'; then echo "Lean busy"; exit 75; else test "$?" -eq 1; fi
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True WEIGHTS=0 NVIDIA_TF32_OVERRIDE=0 CUDA_VISIBLE_DEVICES=0
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 HF_HUB_OFFLINE=1
date -u +%FT%TZ
python3 -I -B "$HOME/.gemini/config/plugins/aletheia-research/scripts/host_resource_guard.py" \
  --exec --min-mem-gib 10 --require-gpu-idle --max-gpu-mib 50 --timeout-seconds 1800 --wait-seconds 180 -- \
  bash -euc '
  test "$ALETHEIA_RESOURCE_GUARD_ACTIVE:$ALETHEIA_POOL_NAME" = 1:heavy
  nvidia-smi --query-gpu=name,memory.used,driver_version --format=csv
  rc=0
  "$HOME/.venvs/aletheia-gpu/bin/python3" -I -B -u "$1.py" || rc=$?
  for i in {1..40}; do
    used=$(nvidia-smi --id=0 --query-gpu=memory.used --format=csv,noheader,nounits)
    apps=$(nvidia-smi --id=0 --query-compute-apps=pid --format=csv,noheader)
    if [[ "$used" =~ ^[0-9]+$ && -z "$apps" ]] && (( used < 50 )); then
      printf "{\"post_mib\":%s,\"compute_apps\":[],\"rc\":%s}\n" "$used" "$rc" | tee "receipts/$1.exit.json"
      exit "$rc"
    fi
    sleep 0.25
  done
  echo "teardown failed $used $apps"; exit 1
' guarded "$phase"
