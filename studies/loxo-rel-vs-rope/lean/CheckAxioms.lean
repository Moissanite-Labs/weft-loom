import Lean
import LoxoRelVsRope

open Lean Elab Command

-- Use the compiled declarations so generated theorems are checked as well.
run_cmd do
  let env ← getEnv
  let some idx := env.getModuleIdx? `LoxoRelVsRope | throwError "Missing proof module"
  let mut names := #[]
  for ci in env.header.moduleData[idx.toNat]!.constants do
    match ci with
    | .thmInfo t => names := names.push t.name
    | .axiomInfo a => throwError "Unproved declaration {a.name}"
    | _ => pure ()
  if names.isEmpty then throwError "No theorems found"
  let allowed := #[`propext, `Classical.choice, `Quot.sound]
  for name in names.qsort Name.lt do
    elabCommand (← `(#print axioms $(mkCIdent name)))
    for dep in ← collectAxioms name do
      unless allowed.contains dep do
        throwError "Unexpected dependency {dep} in {name}"
  logInfo m!"Checked {names.size} theorem declarations in LoxoRelVsRope."
