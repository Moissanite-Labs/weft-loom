#!/bin/sh
set -eu
export PYTHONDONTWRITEBYTECODE=1 CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=4 MKL_NUM_THREADS=4 NUMEXPR_NUM_THREADS=4
cd "$(dirname "$0")"
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
work=$(mktemp -d)
trap 'find "$work" -depth -delete' EXIT
cp -R lean *.py *.csv PREREGISTRATION.* oracle_replay.txt "$work/"
"$work/lean/check.sh"
python3 -I -B -W error "$work/check_modes.py"
sha256sum -c SHA256SUMS
