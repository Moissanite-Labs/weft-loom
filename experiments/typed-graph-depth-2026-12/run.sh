#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in mixed|core) ;; *) echo 'choose mixed or core' >&2; exit 2;; esac
time env CUDA_VISIBLE_DEVICES=0 HF_HUB_OFFLINE=1 PYTHONDONTWRITEBYTECODE=1 python3 -I -B "$HOME/.gemini/config/plugins/aletheia-research/scripts/host_resource_guard.py" --exec --min-mem-gib 12 --require-gpu-idle --timeout-seconds 2400 -- "$HOME/.venvs/aletheia-gpu/bin/python3" -I -B src/run.py "$1"
used=$(nvidia-smi --id=0 --query-gpu=memory.used --format=csv,noheader,nounits)
printf '{"nvidia_smi_exit_mib":%d}\n' "$used" | tee "results/$1-exit.json"
test "$used" -lt 50
