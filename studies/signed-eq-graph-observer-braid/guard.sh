#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "$1" in
  exp1_signed_eq.py) name=E1 ;;
  exp2_invariant_graph.py) name=E2 ;;
  exp3_lfm3_deconv.py) name=E3 ;;
  *) exit 2 ;;
esac
sha256sum -c PREREGISTRATION.sha256
# Hold the canonical lock on a read-only descriptor. Redirect writable guard
# metadata and framework caches to this directory.
LOCK_FILE="${RESOURCE_GUARD_LOCK:-$PWD/.tmp/guard.lock}"
exec 9<"$LOCK_FILE"
flock -n -x 9
if pgrep -x 'lake|lean|leanchecker'; then exit 75; else test "$?" -eq 1; fi
mkdir -p .tmp/{cache,triton,cuda,inductor,extensions}
export TMPDIR="$PWD/.tmp" XDG_CACHE_HOME="$PWD/.tmp/cache" TRITON_CACHE_DIR="$PWD/.tmp/triton" CUDA_CACHE_PATH="$PWD/.tmp/cuda" TORCHINDUCTOR_CACHE_DIR="$PWD/.tmp/inductor" TORCH_EXTENSIONS_DIR="$PWD/.tmp/extensions" TRITON_HOME="$PWD/.tmp" HF_HOME="$PWD/.tmp/hf" TORCH_HOME="$PWD/.tmp/torch" HF_HUB_DISABLE_TELEMETRY=1
export OMP_NUM_THREADS=3 OPENBLAS_NUM_THREADS=1 HF_HUB_DISABLE_PROGRESS_BARS=1 TOKENIZERS_PARALLELISM=false PYTHONUNBUFFERED=1
echo "$name guard $(date -u +%FT%TZ) no Lean"
rc=0
time env PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True HF_HUB_OFFLINE=1 PYTHONDONTWRITEBYTECODE=1 \
  python3 -I -B "${RESOURCE_GUARD_SCRIPT:?set RESOURCE_GUARD_SCRIPT to the host resource guard script}" \
  --exec --min-mem-gib 10 --require-gpu-idle --timeout-seconds 900 -- \
  "${STUDY_PYTHON:-python3}" -I -B "$1" || rc=$?
for i in {1..30}; do
    used=$(nvidia-smi --id=0 --query-gpu=memory.used --format=csv,noheader,nounits)
    if ((used<50)); then break; fi
    sleep 0.25
done
echo "post_exit_mib=$used rc=$rc"
test "$used" -lt 50
if ((rc!=0)); then exit "$rc"; fi
printf '%s\n' "$used" > "$name.post_mib"
