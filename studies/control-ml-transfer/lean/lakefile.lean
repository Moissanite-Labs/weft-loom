import Lake
open Lake DSL

package controlWaterbed where
  leanOptions := #[⟨`autoImplicit, false⟩]

/-- Core library only, no external packages. -/
@[default_target]
lean_lib ControlWaterbed

@[default_target]
lean_lib Transfer
