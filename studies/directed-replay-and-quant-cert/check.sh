#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
export CUDA_VISIBLE_DEVICES=""
export HF_HUB_CACHE="/nonexistent"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for script in verify_directed_replay.py verify_quant_trigger_and_denoising.py; do
  python3 -I -B "$script" > "$tmp/${script}.r1"
  python3 -I -O -B "$script" > "$tmp/${script}.r2"
  python3 -I -B -W error "$script" > "$tmp/${script}.r3"
  cmp -s "$tmp/${script}.r1" "$tmp/${script}.r2"
  cmp -s "$tmp/${script}.r1" "$tmp/${script}.r3"
  tail -n 1 "$tmp/${script}.r1"
done

sha256sum -c SHA256SUMS
echo "ALL_CHECKS_PASS=1"
