import Transfer.Source.Manipulation

open MechanismConsensus
namespace Transfer.Judges

variable {n m : Nat} {P : Profile (Fin n) (Fin m)} {peak : Fin n → Fin m}

/-- A response selected by pairwise comparisons equals the median, and no replacement
of one reported top (even from a ranking outside the domain) gives that judge a gain. -/
theorem robust_response (hn : n % 2 = 1) (h : ∀ i, SinglePeaked (P i) (peak i)) :
    ∃ w, Median peak w ∧ (∀ x, CondorcetWinner P x ↔ x = w) ∧
      ∀ i q, (∃ y, Median (update peak i q) y) ∧
        ∀ y, Median (update peak i q) y → ¬ (P i).lt y w := by
  obtain ⟨w, hw, win⟩ := single_peaked_winner hn h
  refine ⟨w, hw, fun x => ⟨fun hx => hx.unique win, fun e => e.symm ▸ win⟩, ?_⟩
  exact fun i q => ⟨exists_median hn _, fun _ hy => median_strategyProof i (h i) q hw hy⟩

/-- When the original and replacement profiles both have a strict winner,
the changing judge cannot prefer the new winner. No axis is needed. -/
theorem strict_to_strict {x y : Fin m} (hx : CondorcetWinner P x)
    (i : Fin n) (r : Order (Fin m)) (hy : CondorcetWinner (update P i r) y) :
    ¬ (P i).lt y x := by
  classical
  intro gain
  have ne := (P i).ne gain
  apply (hx y ne).asymm
  refine Nat.lt_of_lt_of_le (hy x (Ne.symm ne)) (Nat.mul_le_mul_left 2 ?_)
  unfold support
  apply count_mono
  intro j hj
  by_cases e : j = i
  · subst j
    exact decide_eq_true gain
  · simpa only [decide_eq_true_eq, update_ne _ _ e] using hj

/-- A profitable lie to a Condorcet completion on a peaked rubric must
trigger its fallback, and must break single-peakedness on that axis. -/
theorem fallback_required (hn : n % 2 = 1) (h : ∀ i, SinglePeaked (P i) (peak i))
    (route : Choice n (Fin m)) (keeps : ∀ Q w, CondorcetWinner Q w → route Q = w)
    (i : Fin n) (r : Order (Fin m)) (gain : (P i).lt (route (update P i r)) (route P)) :
    (∀ y, ¬ CondorcetWinner (update P i r) y) ∧ ∀ q, ¬ SinglePeaked r q := by
  obtain ⟨x, _, hx⟩ := single_peaked_winner hn h
  have fail : ∀ y, ¬ CondorcetWinner (update P i r) y := by
    intro y hy
    rw [keeps _ _ hx, keeps _ _ hy] at gain
    exact strict_to_strict hx i r hy gain
  refine ⟨fail, fun q hq => ?_⟩
  have hall : ∀ j, SinglePeaked (update P i r j) (update peak i q j) := by
    intro j
    by_cases e : j = i
    · subst j
      simpa using hq
    · simpa only [update_ne _ _ e] using h j
  obtain ⟨y, _, hy⟩ := single_peaked_winner hn hall
  exact fail y hy

/-- Each governed rule has a profitable one-judge substitution on three responses. -/
theorem exposed (hn : 3 ≤ n) (rule : Rule) {route : Choice n (Fin 3)} (h : rule.Governs route) :
    ∃ (Q : Profile (Fin n) (Fin 3)), ∃ i r, (Q i).lt (route (update Q i r)) (route Q) := by
  apply Classical.byContradiction
  intro no
  have safe : StrategyProof route := fun Q i r better => no ⟨Q, i, r, better⟩
  cases rule with
  | plurality => exact plurality_manipulable hn (by decide) h safe
  | borda => exact borda_manipulable (by omega) (by decide) h safe
  | runoff => exact runoff_manipulable hn h safe

end Transfer.Judges
