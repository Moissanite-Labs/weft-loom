import Transfer.Judges
import Transfer.Dispatch
import Transfer.Slots
import Transfer.Verifiers

open MechanismConsensus
namespace Transfer

/-- For the same five identities, the median resists every single change of
peak, yet two contradictory three-vote certificates are possible with one
equivocator. The median and the certificate test use different hypotheses. -/
theorem five_agents {m : Nat} {P : Profile (Fin 5) (Fin m)} {p : Fin 5 → Fin m}
    (h : ∀ i, SinglePeaked (P i) (p i)) :
    (∃ x, CondorcetWinner P x ∧ ∀ i q y, Median (update p i q) y → ¬ (P i).lt y x) ∧
    (∃ votes : Fin 5 → Nat → Bool, SingleVote votes (fun i => decide (i = 2)) ∧
      Committed 3 votes 0 ∧ Committed 3 votes 1) ∧
    (∀ q, Verifiers.Ready 5 1 1 q ↔ q = 4) := by
  obtain ⟨x, _, wins, robust⟩ := Judges.robust_response (by decide) h
  refine ⟨⟨x, (wins x).2 rfl, fun i q => (robust i q).2⟩, Verifiers.five_verifiers.1, fun q => ?_⟩
  rw [Verifiers.ready_iff (by decide)]
  omega

end Transfer
