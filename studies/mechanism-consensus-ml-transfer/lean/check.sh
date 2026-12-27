#!/usr/bin/env bash
# Adapted from the source package. Lean metaprogramming is confined to
# the temporary auditor, outside the Init-only library.
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2 PYTHONDONTWRITEBYTECODE=1
set -euo pipefail
export LC_ALL=C
cd "$(dirname "${BASH_SOURCE[0]}")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail() { echo "FAILED: $*"; exit 1; }
root=Transfer

echo "== toolchain"
test "$(cat lean-toolchain)" = "leanprover/lean4:v4.37.1"
lake env lean --version | grep -F "version 4.37.1,"

echo "== source identity after reversing the import relocation"
python3 -I -B - <<'PYTHON'
import hashlib
import json
from pathlib import Path
registration = Path("../PREREGISTRATION.json").read_bytes()
locked = "76357e739f7c2518c0f6dd74933255596003a2c95da4ad0a48cf2b690f3c3d5e"
if hashlib.sha256(registration).hexdigest() != locked:
    raise ValueError("registration")
manifest = Path("source_manifest.txt").read_bytes()
if hashlib.sha256(manifest).hexdigest() != json.loads(registration)["source_manifest_sha256"]:
    raise ValueError("source manifest")
checked = 0
for line in manifest.decode().splitlines():
    digest, path = line.split("  ")
    if path.startswith("lean/MechanismConsensus") and path.endswith(".lean"):
        data = Path(path.replace("lean/MechanismConsensus","Transfer/Source")).read_bytes()
        original = data.replace(b"import Transfer.Source.", b"import MechanismConsensus.")
        if hashlib.sha256(original).hexdigest() != digest:
            raise ValueError(path)
        checked += 1
if checked != 23:
    raise ValueError(checked)
print(checked, "source modules match original digests")
PYTHON

echo "== sources"
find . -name '*.lean' -not -path './.lake/*' | sed 's|^\./||' | sort > "$work/files"
xargs sha256sum < "$work/files"

echo "== forbidden words and imports"
grep -v '^lakefile.lean$' "$work/files" > "$work/modules"
grep -E '^Transfer/Source[./]' "$work/modules" > "$work/suite"
grep -vE '^Transfer/Source[./]' "$work/modules" > "$work/theory"
export PYTHONDONTWRITEBYTECODE=1
words='sorry|sorryAx|admit|axiom|native_decide|ofReduceBool|unsafe|implemented_by|extern|Float|Mathlib|skipKernelTC|partial|opaque'
if xargs grep -nwE "$words" < "$work/modules"; then fail "forbidden word"; fi
if xargs grep -nE '^ *(public |meta )*import ' < "$work/modules" | grep -vE ':import Transfer(\.[A-Za-z]+)+$'; then
  fail "import from outside the project"
fi
echo "none in $(wc -l < "$work/modules") modules"

echo "== lake build"
rm -rf .lake/build
lake build --wfail > "$work/build" 2>&1 || { cat "$work/build"; fail "lake build"; }
sed -E 's/^[^[]*\[[0-9]+\/[0-9]+\] //; s/ \([0-9.]+m?s\)$//' "$work/build" | sort
if grep -qiE 'warning|error' "$work/build"; then fail "the build log has a warning"; fi
echo "lake build --wfail exit 0, warnings 0, errors 0"

# The names of all theorems whose name stands behind the word `theorem` in a source file, and a test of every
# constant of the project: no axiom is declared, and none depends on a nonstandard one. To run code, the
# compiler adds copies of some definitions, named `_unsafe_rec` or `_impl`, which are not part of the logic. A copy is
# accepted only beside a safe definition of the same name, and no other constant may mention one.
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
    if module.getRoot != `Transfer then continue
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

# Long reports are wrapped; a line that starts with a space continues the one before.
joined() { awk 'NR > 1 && !/^ / { print line; line = "" } { line = line $0 } END { print line }'; }

audit() {
  lake env lean "$work/Names.lean" > "$work/names" 2>&1 || { cat "$work/names"; return 1; }
  sed -n 's/^theorem //p' "$work/names" | sort -u > "$work/theorems"
  { echo "import Transfer"; echo "set_option format.width 100000"
    sed 's/^/#print axioms /' "$work/theorems"; } > "$work/Axioms.lean"
  lake env lean "$work/Axioms.lean" > "$work/wrapped" 2>&1 || { cat "$work/wrapped"; return 1; }
  joined < "$work/wrapped" > "$work/axioms"
}

echo "== leanchecker --fresh $root"
lake env "$HOME/.local/bin/leanchecker" --fresh "$root"
echo "kernel replay exit 0"
echo "== independent environment and #print axioms audits"
audit
cat "$work/axioms"
pattern='^ *(@\[[a-z, ]+\] *)?theorem '
count() { xargs cat < "$1" | grep -cE "$pattern"; }
declared="$(count "$work/modules")"
listed="$(wc -l < "$work/theorems")"
printed="$(grep -cE "^'.+' (depends on axioms: \[|does not depend on any axioms$)" "$work/axioms")"
[ "$declared" -eq "$listed" ] || fail "$declared theorems in the sources, $listed in the environment"
[ "$declared" -eq "$printed" ] || fail "$declared theorems in the sources, $printed axiom reports"
other="$(sed -n 's/.*depends on axioms: \[\(.*\)\]$/\1/p' "$work/axioms" | tr ',' '\n' | sed 's/ //g' | sort -u |
  grep -vxE 'propext|Classical\.choice|Quot\.sound' || true)"
[ -z "$other" ] || fail "nonstandard axioms: $other"

echo "== theorems per module"
while read -r file; do echo "$(grep -cE "$pattern" "$file" || true) $file"; done < "$work/modules"

echo "== summary"
echo "modules $(wc -l < "$work/modules")"
echo "new transfer theorems $(count "$work/theory")"
echo "source theorems $(count "$work/suite")"
echo "theorems $declared"
echo "theorems without any axiom $(grep -cE 'does not depend on any axioms$' "$work/axioms")"
[ "$(count "$work/suite")" -eq 560 ] || fail "source theorem count"
[ "$(count "$work/theory")" -ge 1 ] || fail "transfer theorem count"
echo "sorry 0, admit 0, sorryAx 0, custom axioms 0"
echo "constants audited $(sed -n 's/^constants //p' "$work/names")"
echo "compiler copies outside the logic $(sed -n 's/^copies //p' "$work/names")"
echo "axioms used: propext, Classical.choice, Quot.sound"
echo "all checks passed"
