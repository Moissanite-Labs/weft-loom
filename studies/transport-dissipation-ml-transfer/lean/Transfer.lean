import Transfer.Routing
import Transfer.Sampling
import Transfer.Optimisation
import Transfer.Precision

namespace Transfer
open EqTransport

/-- Combining the two observations of one sampler. Full access reads the current
    directly, yet holding the same traffic fixed hides the drive at lag one. -/
theorem visible_and_hidden {n : Nat} {p : Vec n} {w v : Grid n n}
    {X : Fin n → Vec n} (h : IsAnswer (flux w p) (fun _ => True) X)
    (ht : ∀ i j, traffic w p i j = traffic v p i j)
    {i j : Fin n} (hne : i ≠ j) (hj : current w p i j ≠ 0) :
    transport (flux w p) X i j ≠ transport (flux w p) X j i ∧
    ∀ f, lag p f w = lag p f v := by
  refine ⟨fun he => hj ?_, fun f => same_lag p f ht⟩
  rw [← read_current h hne, he]
  grind
end Transfer
