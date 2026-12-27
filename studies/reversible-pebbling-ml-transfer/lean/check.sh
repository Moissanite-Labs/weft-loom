#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export LC_ALL=C LEAN_NUM_THREADS=4
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
test "$(cat lean-toolchain)" = leanprover/lean4:v4.37.1
printf 'toolchain %s\n' "$(cat lean-toolchain)"
sha256sum PathCore.lean Transfer.lean Check.lean
if grep -nE '\b(sorry|admit|axiom|native_decide|unsafe|implemented_by|Float|opaque|partial|extern|ofReduceBool|trustCompiler)\b|skipKernelTC|#eval' *.lean; then
  echo 'Unsupported declaration'
  exit 1
fi
test "$(grep -h '^import ' PathCore.lean Transfer.lean Check.lean)" = $'import PathCore\nimport Transfer'
{
  echo 'import Transfer'
  awk '/^namespace /{ns=$2} /^theorem /{split($2,a,/[({\[:]/); print "#print axioms " ns "." a[1]}' PathCore.lean Transfer.lean
} > "$work/expected"
cmp Check.lean "$work/expected"
run_checked() {
  local log=$1
  shift
  "$@" >"$log" 2>&1 || { cat "$log"; exit 1; }
  if grep -Ei 'warning:|error:' "$log"; then exit 1; fi
}
run_checked "$work/build" lake build --wfail
echo 'lake build passed'
for module in PathCore Transfer; do
  run_checked "$work/fresh" lake env leanchecker --fresh "$module"
  cat "$work/fresh"
  echo "leanchecker --fresh $module passed"
done
run_checked "$work/audit" lake env lean Check.lean
cat "$work/audit"
if grep -vE "^'[^ ]+' (does not depend on any axioms|depends on axioms: \[(propext|Classical\.choice|Quot\.sound)(, (propext|Classical\.choice|Quot\.sound))*\])$" "$work/audit"; then
  exit 1
fi
awk '/^#print/{print $3}' Check.lean > "$work/names"
cut -d"'" -f2 "$work/audit" > "$work/actual"
cmp "$work/names" "$work/actual"
echo "Verified $(wc -l < "$work/names") named theorems, including $(grep -c '^Transfer\.' "$work/names") in Transfer"
