import Lake
open Lake DSL

package transfer where
  leanOptions := #[⟨`autoImplicit, false⟩]

@[default_target]
lean_lib Transfer
