import Lake
open Lake DSL

package packingGyroFab where
  leanOptions := #[⟨`autoImplicit, false⟩]

/-- Core library only, no external packages. -/
@[default_target]
lean_lib PackingGyroFab

@[default_target]
lean_lib Transfer
