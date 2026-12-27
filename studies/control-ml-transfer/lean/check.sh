#!/usr/bin/env bash
# Rebuild from source and clean the generated workspace on exit.
set -euo pipefail
export LC_ALL=C PYTHONDONTWRITEBYTECODE=1 CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=4 LEAN_NUM_THREADS=4
cd "$(dirname "${BASH_SOURCE[0]}")"
work="$(mktemp -d)"
trap 'rm -rf "$work" .lake' EXIT
fail() { echo "FAILED $*"; exit 1; }
rm -rf .lake
statement='^ *(@\[[a-z, ]+\] *)?theorem '
echo '== Foundation source digests'
echo "1e751559b2936f0b93f1fee77350801948031ba1271f2475b15d630598dc93a2  companion.sha256" | sha256sum -c -
sha256sum -c companion.sha256
find ControlWaterbed ControlWaterbed.lean -name '*.lean' | sort > "$work/reused"
grep -v '/Suite/' "$work/reused" > "$work/theory"
grep '/Suite/' "$work/reused" > "$work/suite"
awk '{print $2}' companion.sha256 | cmp - "$work/reused"
find Transfer -name '*.lean' | sort > "$work/new"
{ echo Transfer.lean; cat "$work/reused" "$work/new"; } | sort > "$work/modules"
find . -name '*.lean' ! -name lakefile.lean -printf '%P\n' | sort | cmp - "$work/modules"
echo '== Study sources'
sha256sum lakefile.lean lean-toolchain lake-manifest.json ControlWaterbed.lean Transfer.lean Transfer/*.lean
words='sorry|admit|axiom|native_decide|ofReduceBool|unsafe|implemented_by|extern|Float|Mathlib|skipKernelTC|partial|opaque'
if xargs grep -nwE "$words" < "$work/modules"; then fail "forbidden word"; fi
if xargs grep -nE '^ *(public |meta )*import ' < "$work/modules" | grep -vE ':import (ControlWaterbed|Transfer)(\.[A-Za-z]+)*$'; then
  fail "external import"
fi
echo '== Toolchain'
timeout 300 lake env lean --version | tee "$work/version"
grep -q 'version 4\.37\.1,' "$work/version" || fail "toolchain"
echo '== lake build --wfail'
timeout 300 lake build --wfail > "$work/build" 2>&1 || { cat "$work/build"; fail "build"; }
if grep -iE 'warning|error' "$work/build"; then fail "build messages"; fi
sed -E 's/^[^[]*\[[0-9]+\/[0-9]+\] //; s/ \([0-9.]+m?s\)$//' "$work/build" | sort
echo 'warnings 0'
# Check the entire import closure of Transfer against the build inventory.
find .lake/build/lib/lean -name '*.olean' -printf '%P\n' | sed 's/\.olean$/.lean/' | sort > "$work/objects"
cmp "$work/objects" "$work/modules"
echo '== leanchecker --fresh Transfer'
timeout 300 lake env "$HOME/.local/bin/leanchecker" --fresh Transfer
echo 'kernel replay passed'
# Environment audit adapted from the companion. The temporary metaprogram
# uses the compiler library separately from the theorem modules.
cat > "$work/Names.lean" <<'LEAN'
import Lean
import Transfer
open Lean
run_cmd do
  let env ← getEnv
  let allowed := [``propext, ``Classical.choice, ``Quot.sound]
  let mut constants := 0
  let mut copies := 0
  for i in [0:env.header.moduleNames.size] do
    let module := env.header.moduleNames[i]!
    if module.getRoot != `ControlWaterbed && module.getRoot != `Transfer then continue
    IO.println s!"module {module}"
    let lines := (← IO.FS.readFile ((module.toString.replace "." "/") ++ ".lean")).splitOn "\n"
    for name in env.header.moduleData[i]!.constNames do
      let some info := env.find? name | throwError "{name} is missing"
      let last := name.replacePrefix name.getPrefix .anonymous
      if (info.isUnsafe || info.isPartial) && [`_unsafe_rec, `_impl].contains last then
        if let some (.defnInfo base) := env.find? name.getPrefix then
          if base.safety == DefinitionSafety.safe then
            copies := copies + 1
            continue
      constants := constants + 1
      if info.isAxiom || info.isUnsafe || info.isPartial then throwError "{name} is not a checked definition"
      for other in info.getUsedConstantsAsSet.toList do
        if let some o := env.find? other then
          if o.isUnsafe || o.isPartial then throwError "{name} mentions {other}"
      let used ← collectAxioms name
      unless used.all allowed.contains do throwError "{name} depends on {used}"
      if let .thmInfo _ := info then
        if let some r := declRangeExt.find? env name then
          let line := lines.getD (r.selectionRange.pos.line - 1) ""
          if ((line.take r.selectionRange.pos.column).toString.trimAscii.toString.endsWith "theorem") then
            IO.println s!"theorem {name}"
  IO.println s!"constants {constants}"
  IO.println s!"copies {copies}"
LEAN

audit() {
  timeout 300 lake env lean "$work/Names.lean" > "$work/names" 2>&1 || { cat "$work/names"; return 1; }
  sed -n 's/^module //p' "$work/names" | tr '.' '/' | sed 's/$/.lean/' | sort | cmp - "$work/objects"
  sed -n 's/^theorem //p' "$work/names" | sort -u > "$work/theorems"
  { echo "import Transfer"; echo "set_option format.width 100000"
    sed 's/^/#print axioms /' "$work/theorems"; } > "$work/Axioms.lean"
  timeout 300 lake env lean "$work/Axioms.lean" > "$work/wrapped" 2>&1 || { cat "$work/wrapped"; return 1; }
  awk 'NR > 1 && !/^ / { print line; line = "" } { line = line $0 } END { print line }' < "$work/wrapped" > "$work/axioms"
  sed -E "s/^'(.*)' (depends on axioms: .*|does not depend on any axioms)$/\\1/" "$work/axioms" | cmp - "$work/theorems"
}
audit
echo "== axioms"
cat "$work/axioms"
count() { xargs cat < "$1" | grep -cE "$statement"; }
declared="$(count "$work/modules")"
listed="$(wc -l < "$work/theorems")"
printed="$(grep -cE "^'.+' (depends on axioms: \[|does not depend on any axioms$)" "$work/axioms")"
[ "$declared" -eq "$listed" ] || fail "$declared theorems in the sources, $listed in the environment"
[ "$declared" -eq "$printed" ] || fail "$declared theorems in the sources, $printed axiom reports"
other="$(sed -n 's/.*depends on axioms: \[\(.*\)\]$/\1/p' "$work/axioms" | tr ',' '\n' | sed 's/ //g' | sort -u |
  grep -vxE 'propext|Classical\.choice|Quot\.sound' || true)"
[ -z "$other" ] || fail "nonstandard axioms: $other"
echo "== theorems per module"
while read -r file; do echo "$(grep -cE "$statement" "$file" || true) $file"; done < "$work/modules"

echo "== summary"
echo "modules $(wc -l < "$work/modules")"
echo "theory theorems $(count "$work/theory")"
echo "certificate verdict theorems $(count "$work/suite")"
echo "reused theorems $(count "$work/reused")"
echo "objects in fresh replay $(wc -l < "$work/objects")"
echo "transfer theorems $(count "$work/new")"
echo "theorems $declared"
echo "theorems without any axiom $(grep -c 'does not depend on any axioms$' "$work/axioms" || true)"
echo "theorems without Classical.choice $(grep -vc 'Classical\.choice' "$work/axioms" || true)"
echo "constants audited $(sed -n 's/^constants //p' "$work/names")"
echo "compiler copies outside the logic $(sed -n 's/^copies //p' "$work/names")"
echo "axioms used: $(sed -n 's/.*depends on axioms: \[\(.*\)\]$/\1/p' "$work/axioms" | tr ',' '\n' | sed 's/ //g' | sort -u | paste -sd' ')"
[ "$(count "$work/new")" -eq 44 ] && [ "$(count "$work/theory")" -eq 516 ] || fail "theorem totals"
[ "$(count "$work/suite")" -eq 280 ] || fail "verdict total"
for root in ControlWaterbed Transfer; do
  echo "$root without any axiom $(grep -c "^'${root}\\..*does not depend on any axioms$" "$work/axioms" || true)"
done
echo 'all checks passed'
