#!/usr/bin/env bash
set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1 CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=4 MKL_NUM_THREADS=4 NUMEXPR_NUM_THREADS=4
export LC_ALL=C
cd "$(dirname "${BASH_SOURCE[0]}")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail_check() { echo "FAILED $*"; exit 1; }

echo "== toolchain"
lake env lean --version | tee "$work/version"
grep -Fq 'version 4.37.1,' "$work/version" || fail_check toolchain
echo "== sources"
find . -name '*.lean' -not -path './.lake/*' | sed 's|^./||' | sort > "$work/files"
xargs sha256sum < "$work/files"
words='sorry|admit|axiom|native_decide|unsafe|implemented_by|Float|Mathlib|ofReduceBool|skipKernelTC|extern|partial|opaque'
if xargs grep -nwE "$words" < "$work/files"; then fail_check sources; fi
if xargs grep -nE '^ *(public |meta )*import ' < "$work/files" | grep -vE ':import (RigidityCollapse\.[A-Za-z]+|Transfer)$'; then
  fail_check imports
fi
# The only namespace in each proof file has the same name as its root module.
awk '/^theorem / {print "RigidityCollapse."$2}' RigidityCollapse/*.lean > "$work/decl"
awk '/^theorem / {print "Transfer."$2}' Transfer.lean >> "$work/decl"
awk '/^#print axioms / {print $3}' Check.lean > "$work/requested"
diff -u "$work/decl" "$work/requested"
echo "== lake build --wfail"
rm -rf .lake/build
lake build --wfail 2>&1 | tee "$work/build"
echo "== leanchecker --fresh Transfer"
lake env leanchecker --fresh Transfer 2>&1 | tee "$work/fresh"
echo "== #print axioms"
lake env lean -DwarningAsError=true Check.lean 2>&1 | tee "$work/response"
if grep -iE 'warning|error' "$work/build" "$work/fresh" "$work/response"; then fail_check diagnostics; fi
sed -nE "s/^'([^']+)' (depends on axioms: \\[(propext|Classical\\.choice|Quot\\.sound)(, (propext|Classical\\.choice|Quot\\.sound))*\\]|does not depend on any axioms)$/\\1/p" "$work/response" > "$work/verified"
diff -u "$work/decl" "$work/verified"
[ "$(wc -l < "$work/response")" -eq "$(wc -l < "$work/decl")" ] || fail_check output
echo "== checked $(wc -l < "$work/verified") theorems, including $(grep -c '^Transfer\.' "$work/decl") transfer theorems"
