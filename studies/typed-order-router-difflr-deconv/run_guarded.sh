#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export HF_HUB_OFFLINE=1 PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
py="$HOME/.venvs/aletheia-gpu/bin/python3"
guard="$HOME/.gemini/config/plugins/aletheia-research/scripts/host_resource_guard.py"
pools="$HOME/.cache/aletheia-pools"
sha256sum -c PREREGISTRATION.sha256
mkdir -p "$pools" results
exec 8>>"$pools/lean.lock"
exec 9>>"$pools/heavy_model_loader.lock"
clear_lean() {
    local proc status
    for proc in lake leanchecker; do
        if pgrep -x "$proc" >/dev/null; then return 1; else status=$?; fi
        if ((status != 1)); then exit 3; fi
    done
}
deadline=$((SECONDS+120))
while true; do
    if flock -n 8 && flock -n 9 && clear_lean && awk '/MemAvailable/ {exit ($2 < 12582912)}' /proc/meminfo; then
        break
    fi
    flock -u 9
    flock -u 8
    if (( SECONDS >= deadline )); then echo 'No admission in 120 s' >&2; exit 3; fi
    sleep 2
done
export ASTRA_LOCKS=held
date -u
clear_lean
awk '/MemAvailable/' /proc/meminfo
# The guard independently takes its own heavy lock in aletheia-locks.
# Keep both additional pool locks until the post-process board check.
"$py" -I -B "$guard" --exec --min-mem-gib 12 --require-gpu-idle --timeout-seconds 900 -- \
    "$py" -I -B race.py &
guard_pid=$!
while kill -0 "$guard_pid" 2>/dev/null; do
    if ! clear_lean; then
        echo 'Unexpected unguarded Lean process, terminating guarded child' >&2
        kill -TERM "$guard_pid" || true
        wait "$guard_pid" || true
        exit 4
    fi
    sleep 1
done
wait "$guard_pid"
for ((i=0;i<20;i++)); do
    mib=$(nvidia-smi -i 0 --query-gpu=memory.used --format=csv,noheader,nounits)
    if [[ $mib =~ ^[0-9]+$ ]] && ((mib<50)); then
        printf '{"nvidia_smi_exit_MiB":%s,"guard_rc":0,"lean_checks":"clear","utc":"%s"}\n' "$mib" "$(date -u +%FT%TZ)" | tee results/host_exit.json
        exit 0
    fi
    sleep 1
done
exit 5
