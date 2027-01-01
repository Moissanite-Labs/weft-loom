#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 OMP_NUM_THREADS=2
export OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 LC_ALL=C
sha256sum -c SHA256SUMS
work=$(mktemp -d "$PWD/.replay.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" XDG_CACHE_HOME="$work/cache"
out="$work/results"
mkdir -p "$out" "$work/lean" "$XDG_CACHE_HOME"
py=(python3 -I -B -W error)
flags=(-O3 -std=c++17 -Wall -Wextra -Werror)
g++ "${flags[@]}" src/clock_bench.cpp -o "$work/clock"
g++ "${flags[@]}" src/quant_bench.cpp -lgmpxx -lgmp -o "$work/quant"
g++ "${flags[@]}" tests/forge.cpp -lgmpxx -lgmp -o "$work/forge"
"$work/forge"
"${py[@]}" -m unittest discover -s tests -v
"${py[@]}" src/clock_bench.py "$work/clock" "$out"
"${py[@]}" src/quant_bench.py "$work/quant" "$out"
"${py[@]}" src/digits.py "$work/forge" "$out"
"${py[@]}" src/ir_bench.py "$out"
"${py[@]}" src/tensor_ir.py results/program.json results/certificate.json
cp lean/{DecisionBounds.lean,lakefile.toml,lean-toolchain,lake-manifest.json} "$work/lean/"
(
  cd "$work/lean"
  lean --version | grep -F 'version 4.37.1,'
  lake build --wfail 2>&1 | tee "$work/build.log"
  if [[ -x "$HOME/.local/bin/leanchecker" ]]; then
    lake env "$HOME/.local/bin/leanchecker" --fresh -v DecisionBounds
  else
    lake env leanchecker --fresh -v DecisionBounds
  fi 2>&1 | tee "$work/fresh.log"
)
"${py[@]}" tests/replay.py formal lean/DecisionBounds.lean "$work/build.log" "$work/fresh.log" "$out/proofs.json"
"${py[@]}" tests/replay.py compare results "$out"
if [[ -n "${APROS_GATE:-}" ]]; then
  "${py[@]}" "$APROS_GATE" README.md SPECIFICATION.md --dupes --strict
fi
sha256sum -c --quiet SHA256SUMS
