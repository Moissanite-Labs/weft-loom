#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cp run_benchmarks.py verify_exact_oracle.py preregistration.json "$scratch/"
for mode in plain optimised strict; do
  case "$mode" in
    plain) flags=(-I -B);;
    optimised) flags=(-I -O -B);;
    strict) flags=(-I -B -W error);;
  esac
  for script in run_benchmarks.py verify_exact_oracle.py; do
    echo "python3 ${flags[*]} $script"
    output="$scratch/$script.$mode"
    if ! python3 "${flags[@]}" "$scratch/$script" >"$output" 2>"$output.err" || [ -s "$output.err" ]; then
      cat "$output.err" >&2
      exit 1
    fi
    cmp "$scratch/$script.plain" "$output"
    cmp results.json "$scratch/results.json"
    echo "exit 0, stderr empty, stdout SHA256 $(sha256sum "$output" | cut -d' ' -f1)"
  done
done
sha256sum results.json preregistration.json
cat "$scratch/run_benchmarks.py.plain" "$scratch/verify_exact_oracle.py.plain"
echo "All modes agree byte for byte."
