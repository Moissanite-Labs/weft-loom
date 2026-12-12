#!/bin/bash
# Runs check_exact_mine.py under three interpreter modes in a scratch directory,
# compares outputs byte for byte without overwriting tracked receipts, and exits
# non-zero on any child failure or parity mismatch.
set -u
cd "$(dirname "$0")" || exit 1
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT

python3 -I -B check_exact_mine.py > "$TMP/exact_mode1.txt" 2>&1; e1=$?
python3 -I -O -B check_exact_mine.py > "$TMP/exact_mode2.txt" 2>&1; e2=$?
python3 -I -B -W error check_exact_mine.py > "$TMP/exact_mode3.txt" 2>&1; e3=$?
if cmp -s "$TMP/exact_mode1.txt" "$TMP/exact_mode2.txt" && cmp -s "$TMP/exact_mode1.txt" "$TMP/exact_mode3.txt"; then
  same=identical
else
  same=DIFFER
fi
cat "$TMP/exact_mode1.txt"
echo "exits $e1 $e2 $e3; outputs $same; python3 $(python3 -c 'import sys;print(sys.version.split()[0])')"
if [ "$e1" -ne 0 ] || [ "$e2" -ne 0 ] || [ "$e3" -ne 0 ] || [ "$same" != "identical" ]; then
  exit 1
fi
exit 0
