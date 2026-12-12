#!/bin/sh
# Runs every exact script under the three required interpreter modes and checks
# that stdout is byte-identical across modes using scratch files. Exit 1 on any
# failure or mismatch.
set -u
cd "$(dirname "$0")" || exit 1
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT

status=0
for s in exact_null.py check_independent.py symmetry_exact.py site_sentence.py; do
  f1="$TMP/a_$s.txt"
  f2="$TMP/b_$s.txt"
  f3="$TMP/c_$s.txt"
  ok=1
  python3 -I -B "$s" >"$f1" 2>&1 || { echo "FAIL -I -B $s"; ok=0; status=1; }
  python3 -I -O -B "$s" >"$f2" 2>&1 || { echo "FAIL -I -O -B $s"; ok=0; status=1; }
  python3 -I -B -W error "$s" >"$f3" 2>&1 || { echo "FAIL -W error $s"; ok=0; status=1; }
  if [ "$ok" -eq 0 ]; then
    continue
  fi
  if cmp -s "$f1" "$f2" && cmp -s "$f1" "$f3"; then
    echo "PARITY OK $s ($(wc -l < "$f1" | tr -d ' ') lines)"
  else
    echo "PARITY MISMATCH $s"
    status=1
  fi
done
exit "$status"
