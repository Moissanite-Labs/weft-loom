#!/bin/bash
# Run the exact checker under three interpreter modes in a scratch directory;
# every mode must exit 0 and outputs must be byte-identical.
set -u
D="$(cd "$(dirname "$0")/.." && pwd)" || exit 1
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT

status=0
i=0
for mode in "-I -B" "-I -O -B" "-I -B -W error"; do
  i=$((i+1))
  python3 $mode "$D/scripts/check_exact.py" > "$TMP/check_exact_mode$i.txt" 2>&1
  rc=$?
  echo "mode '$mode' exit $rc"
  if [ "$rc" -ne 0 ]; then
    status=1
  fi
done
if cmp -s "$TMP/check_exact_mode1.txt" "$TMP/check_exact_mode2.txt" && cmp -s "$TMP/check_exact_mode1.txt" "$TMP/check_exact_mode3.txt"; then
  echo "outputs byte-identical"
else
  echo "outputs DIFFER"
  status=1
fi
exit "$status"
