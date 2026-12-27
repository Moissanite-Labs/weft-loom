#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if grep -nE '\b(sorry|admit|axiom|native_decide|unsafe|implemented_by|Float)\b' ./*.lean; then exit 1; fi
lake build
echo "lake env leanchecker --fresh SequenceTransfer"
lake env leanchecker --fresh SequenceTransfer
echo "Fresh replay passed"
mapfile -t names < <(awk '/^theorem / {print "Transfer." $2}' SequenceTransfer.lean)
test "${#names[@]}" -gt 0
log=$(mktemp)
trap 'rm -f "$log"' EXIT
{
  echo 'import SequenceTransfer'
  printf '#print axioms %s\n' "${names[@]}"
} | lake env lean --stdin | tee "$log"
for name in "${names[@]}"; do
  grep -F "'$name' " "$log" | grep -Eq "does not depend on any axioms$|depends on axioms: \\[(propext|Classical.choice|Quot.sound)(, (propext|Classical.choice|Quot.sound))*\\]$"
done
echo "Checked ${#names[@]} named theorems"
