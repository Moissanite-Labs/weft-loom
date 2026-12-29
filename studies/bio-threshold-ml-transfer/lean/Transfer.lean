import Transfer.Routing
import Transfer.Drift
import Transfer.Sequence
import Transfer.Experts

namespace Transfer
open BioThreshold

/-- With the same nominal budget only the targeted map clears every
    nonnegative fault on the head. On the block router only uniform does. -/
def clears (K : Mat 10) (p : Vec 10) : Prop :=
  ∀ x : Vec 10, (∀ i, 0 ≤ x i) → ∀ i, Vanishes fun t => iter (treat p K) x t i

theorem routing_reversal :
    clears head cut ∧ ¬ clears head (fun _ => 91/1000) ∧
    ¬ clears dense cut ∧ clears dense (fun _ => 91/1000) := by
  have hp : Allocation cut := by unfold Allocation; decide +kernel
  have hu : Allocation (n := 10) (fun _ => 91/1000) := by unfold Allocation; decide +kernel
  have hd : Nonneg dense := by unfold Nonneg; decide +kernel
  unfold clears
  rw [← subcritical_iff_extinct (nonneg_treat head_nonnegative hp),
      ← subcritical_iff_extinct (nonneg_treat head_nonnegative hu),
      ← subcritical_iff_extinct (nonneg_treat hd hp),
      ← subcritical_iff_extinct (nonneg_treat hd hu)]
  refine ⟨head_stable, fun h => ?_, dense_counterexample⟩
  have bad := (uniform_budget (hu 0).1 (hu 0).2).1 h
  exact (by decide +kernel : ¬ (900/109:Rat) < 10*(91/1000)) bad

theorem verifier_flip : ¬ melts (19/20) 0 40 ∧ melts (19/20) (1/20) 40 := by
  rw [(exact_lengths 40).2.1, (exact_lengths 40).2.2]
  decide
end Transfer
