#!/bin/sh
set -eu
cd "$(dirname "$0")"
export LC_ALL=C LEAN_NUM_THREADS=4
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sources="GridResilience/*.lean Transfer.lean"
names() {
  echo "import Transfer"
  awk '
    /^namespace /{ns[++d]=$2}
    /^end /{if(d>0 && $2==ns[d])d--}
    /^theorem /{p=""; for(i=1;i<=d;i++)p=p ns[i] "."
      print "#print axioms " p $2}
  ' $sources
}
if [ "${1:-}" = "--generate" ]; then names; exit; fi
names >"$work/check"
cmp Check.lean "$work/check"
if grep -nE '\b(sorry|admit|axiom|unsafe|native_decide|ofReduceBool|trustCompiler|extern|implemented_by|partial|opaque|Float|Mathlib|skipKernelTC)\b|#eval' $sources Check.lean; then exit 1; fi
if grep -h '^import ' $sources Check.lean | grep -vE '^import (Init|GridResilience\.[A-Za-z]+|Transfer)$'; then exit 1; fi
echo "toolchain $(cat lean-toolchain)"
lake build --wfail >"$work/build" 2>&1 || { cat "$work/build"; exit 1; }
echo 'lake build --wfail passed'
lake env leanchecker --fresh Transfer
echo 'leanchecker --fresh Transfer passed'
lake env lean Check.lean >"$work/audit" 2>&1 || { cat "$work/audit"; exit 1; }
tr '\n' ' ' <"$work/audit" | sed -E "s/ '(GridResilience|Transfer)\./\n'\1./g; s/  */ /g; s/ *$//" >"$work/list"
echo >>"$work/list"
cat "$work/list"
if grep -vE "^'[^']*'* (does not depend on any axioms|depends on axioms: \[(propext|Classical\.choice|Quot\.sound)(, (propext|Classical\.choice|Quot\.sound))*\])$" "$work/list"; then exit 1; fi
awk '/^#print axioms /{print $3}' Check.lean >"$work/expected"
sed -E "s/^'(.*)' (does not depend on any axioms|depends on axioms: .*)$/\1/" "$work/list" >"$work/observed"
cmp "$work/expected" "$work/observed"
echo "Verified $(wc -l <"$work/expected") named theorems including $(grep -c '^Transfer\.' "$work/expected") in Transfer."
