# Source before invoking the CPU tools. An explicit interpreter takes priority.
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 OMP_NUM_THREADS=2
export OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 LEAN_NUM_THREADS=2
if [[ -z "${PYTHON:-}" ]]; then
    for candidate in python3 "$HOME"/.venvs/*/bin/python; do
        if "$candidate" -B -c 'import numpy' >/dev/null 2>&1; then
            PYTHON="$candidate"
            break
        fi
    done
fi
export PYTHON="${PYTHON:?Select an interpreter with NumPy installed}"
