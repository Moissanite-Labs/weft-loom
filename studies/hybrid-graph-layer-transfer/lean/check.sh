#!/bin/sh
# Build, scan the sources, audit the axioms of every named theorem and of every other constant, and
# replay all modules in a fresh kernel. Save output with: ./check.sh > ../lean_replay.txt
set -eu
export PYTHONDONTWRITEBYTECODE=1 CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=4 MKL_NUM_THREADS=4 NUMEXPR_NUM_THREADS=4
cd "$(dirname "$0")"
export LC_ALL=C LEAN_NUM_THREADS="${LEAN_NUM_THREADS:-4}"
root=HybridAlgebra
work=$(mktemp -d)
trap 'find "$work" -depth -delete' EXIT
sources="$root.lean $(find $root -name '*.lean' | sort)"

test "$(cat lean-toolchain)" = "leanprover/lean4:v4.37.1"
echo "toolchain: $(cat lean-toolchain)"
sha256sum $sources Check.lean lean-toolchain lake-manifest.json lakefile.lean check.sh
echo "lake build --wfail"
lake build --wfail >"$work/build.log" 2>&1 || { cat "$work/build.log"; exit 1; }
cat "$work/build.log"

if grep -nE '\b(sorry|admit|axiom|unsafe|native_decide|ofReduceBool|trustCompiler|extern|implemented_by|partial|opaque|Float)\b|#eval|debug\.|skipKernelTC' \
    $sources Check.lean; then echo "forbidden token"; exit 1; fi
if grep -hE '^(public |meta )*import ' $sources Check.lean | grep -vE "^import $root(\.|$)"; then echo "foreign import"; exit 1; fi
echo "source scan: ok, no forbidden token, no import from outside the project (Init only)"

# Every theorem in the sources, with its namespace, goes through #print axioms.
for f in $sources; do
  awk '/^namespace /{n[++d]=$2} /^end /{if(d>0 && $2==n[d])d--}
       {sub(/^(@\[[^]]*\] )*/, "")}
       /^(theorem|lemma) /{p=""; for(i=1;i<=d;i++)p=p n[i] "."; split($2,a,/[({\[:]/); print "#print axioms " p a[1]}' "$f"
done >"$work/names"
{ echo "import $root"; cat "$work/names"; } >"$work/named.lean"
cmp Check.lean "$work/named.lean"
# The same question asked of the compiled modules: all constants, including generated ones.
cat >"$work/all.lean" <<'LEAN'
import Lean
import HybridAlgebra
open Lean
run_cmd do
  let env ← getEnv
  let mut thms : Nat := 0
  let mut others : Nat := 0
  let mut mods : Nat := 0
  let mut used : NameSet := {}
  for (name, data) in env.header.moduleNames.zip env.header.moduleData do
    if name.getRoot != `HybridAlgebra then continue
    mods := mods + 1
    for i in data.imports do
      unless i.module == `Init || i.module.getRoot == `HybridAlgebra do throwError "{name} imports {i.module}"
    for c in data.constants do
      match c with
      | .axiomInfo _ => throwError "axiom declared: {c.name}"
      | .thmInfo _ => thms := thms + 1
      | _ => others := others + 1
      for a in ← Elab.Command.liftCoreM (collectAxioms c.name) do
        unless [`propext, `Classical.choice, `Quot.sound].contains a do throwError "{c.name} uses {a}"
        used := used.insert a
  logInfo m!"compiled constants in {mods} modules: {thms} theorems and {others} other constants, none an axiom; axioms used overall: {", ".intercalate ((used.toList.map toString).mergeSort (· ≤ ·))}"
LEAN
lake env lean -DwarningAsError=true Check.lean >"$work/named.log" 2>&1 & p1=$!
lake env lean -DwarningAsError=true "$work/all.lean" >"$work/all.log" 2>&1 & p2=$!
echo "leanchecker --fresh $root"
lake env leanchecker --fresh "$root" >"$work/replay.log" 2>&1 & p3=$!

bad=0
wait $p1 || bad=1
wait $p2 || bad=1
tr '\n' ' ' <"$work/named.log" | sed "s/ '\($root\)/\n'\1/g; s/  */ /g; s/ *$//" >"$work/named.txt"; echo >>"$work/named.txt"
total=$(wc -l <"$work/names")
clean=$(grep -cE "^'[^ ]*' (does not depend on any axioms|depends on axioms: \[(propext|Classical\.choice|Quot\.sound)(, (propext|Classical\.choice|Quot\.sound))*\])$" "$work/named.txt" || true)
sed 's/^[^ ]*: info: //; s/^.*all.lean:[0-9:]* *//' "$work/all.log"
[ -z "$p3" ] || wait $p3 || { cat "$work/replay.log"; echo "fresh kernel replay: FAILED"; exit 1; }
cat "$work/replay.log"
[ -z "$p3" ] || echo "fresh kernel replay of $root and all its imports: ok, every declaration rechecked from an empty environment"
echo "axioms: $clean of $total named theorems use at most propext, Classical.choice, Quot.sound"
for k in 'does not depend' 'depends on axioms'; do echo "  $(grep -c "$k" "$work/named.txt" || true) $k"; done
cat "$work/named.log"
[ "$bad" -eq 0 ] && [ "$total" -eq "$clean" ] || { echo "axiom audit: FAILED"; exit 1; }
echo "all checks passed"
