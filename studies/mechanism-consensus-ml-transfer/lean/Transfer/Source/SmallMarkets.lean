import Transfer.Source.Lattice
import Transfer.Source.Voting
/-
The smallest markets in which the receiving side can gain by a false list.
-/
namespace MechanismConsensus
namespace Market

/-- Two proposers and two receivers with opposite wishes. -/
def crossed : Market 2 2 where
  left p := if p = 0 then [0, 1] else [1, 0]
  right r := if r = 0 then [1, 0] else [0, 1]

theorem crossed_proper : crossed.Proper := by decide

/-- **No stable rule is safe for both sides**: every rule that always picks a stable matching gives some
proposer or some receiver a profitable false list, already with two agents on each side. -/
theorem no_two_sided (φ : Market 2 2 → Matching 2 2) (hφ : ∀ I : Market 2 2, I.Proper → I.Stable (φ I)) :
    ∃ I : Market 2 2, I.Proper ∧
      ((∃ p l, l.Nodup ∧ rank (I.left p) ((φ (I.changeLeft p l)).left p) < rank (I.left p) ((φ I).left p)) ∨
       ∃ r l, l.Nodup ∧
        rank (I.right r) ((φ (I.changeRight r l)).right r) < rank (I.right r) ((φ I).right r)) := by
  refine ⟨crossed, crossed_proper, ?_⟩
  by_cases h : (φ crossed).right 0 = some 1
  · -- the receivers' favorite matching: proposer 0 lists only receiver 0
    left
    have hp : (crossed.changeLeft 0 [0]).Proper := by decide
    have h1 := acceptRight_worst hp (hφ _ hp) 0
    rw [show rank ((crossed.changeLeft 0 [0]).left 0) (((crossed.changeLeft 0 [0]).acceptRight hp).left 0) = 0
      by clear h1; revert hp; decide +kernel] at h1
    have h2 : (φ (crossed.changeLeft 0 [0])).left 0 = some 0 := by
      cases hc : (φ (crossed.changeLeft 0 [0])).left 0 with
      | none => rw [hc] at h1; revert h1; decide
      | some x => rw [hc] at h1; clear hc; revert x; decide
    refine ⟨0, [0], by decide, ?_⟩
    rw [h2]
    have h3 := ((φ crossed).link 1 0).2 h
    cases hc : (φ crossed).left 0 with
    | none => decide
    | some x =>
      by_cases hx : x = 0
      · subst hx
        have := ((φ crossed).link 0 0).1 hc
        rw [h] at this; simp at this
      · rw [show x = 1 by omega]; decide
  · -- otherwise receiver 0 lists only proposer 1
    right
    have hp : (crossed.changeRight 0 [1]).Proper := by decide
    have h1 := accept_worst hp (hφ _ hp) 0
    rw [show rank ((crossed.changeRight 0 [1]).right 0) (((crossed.changeRight 0 [1]).accept hp).right 0) = 0
      by clear h1; revert hp; decide +kernel] at h1
    have h2 : (φ (crossed.changeRight 0 [1])).right 0 = some 1 := by
      cases hc : (φ (crossed.changeRight 0 [1])).right 0 with
      | none => rw [hc] at h1; revert h1; decide
      | some x => rw [hc] at h1; clear hc; revert x; decide
    refine ⟨0, [1], by decide, ?_⟩
    rw [h2]
    cases hc : (φ crossed).right 0 with
    | none => decide
    | some x =>
      rw [hc] at h
      have : x = 0 := by
        by_cases hx : x = 0
        · exact hx
        · exact absurd (congrArg some (show x = 1 by omega)) h
      rw [this]; decide

/-- A complete list of two people, in one of the two orders. -/
def pairList (b : Bool) : List (Fin 2) := if b then [0, 1] else [1, 0]

theorem pairList_ballot (b : Bool) : IsBallot (pairList b) := by cases b <;> decide

theorem eq_pairList {l : List (Fin 2)} (h : IsBallot l) : ∃ b, l = pairList b := by
  have hl := length_ballot h
  match l, hl with
  | [x, y], _ =>
    have key : ∀ x y : Fin 2, IsBallot [x, y] → ∃ b, [x, y] = pairList b := by decide
    exact key x y h

/-- The market in which everybody's list is one of the two complete lists. -/
def pairMarket (a b c d : Bool) : Market 2 2 where
  left p := pairList (if p = 0 then a else b)
  right r := pairList (if r = 0 then c else d)

theorem pairMarket_proper (a b c d : Bool) : (pairMarket a b c d).Proper :=
  ⟨fun _ => (pairList_ballot _).1, fun _ => (pairList_ballot _).1⟩

theorem pairMarket_no_gain (a b c d : Bool) (r : Fin 2) (e : Bool) :
    ¬ rank ((pairMarket a b c d).right r)
      ((((pairMarket a b c d).changeRight r (pairList e)).accept
        (changeRight_proper (pairMarket_proper a b c d) r (pairList_ballot e).1)).right r) <
      rank ((pairMarket a b c d).right r)
        (((pairMarket a b c d).accept (pairMarket_proper a b c d)).right r) := by
  revert a b c d r e
  decide +kernel

/-- With two agents on each side and complete lists, true and false, no receiver gains. A gain needs a
shortened list or a third agent. -/
theorem complete_two_by_two {I : Market 2 2} (h : I.Proper) (hl : ∀ p, IsBallot (I.left p))
    (hr : ∀ r, IsBallot (I.right r)) (r : Fin 2) {l : List (Fin 2)} (hb : IsBallot l) :
    ¬ rank (I.right r) (((I.changeRight r l).accept (changeRight_proper h r hb.1)).right r) <
      rank (I.right r) ((I.accept h).right r) := by
  obtain ⟨a, ha⟩ := eq_pairList (hl 0)
  obtain ⟨b, hb'⟩ := eq_pairList (hl 1)
  obtain ⟨c, hc⟩ := eq_pairList (hr 0)
  obtain ⟨d, hd⟩ := eq_pairList (hr 1)
  obtain ⟨e, rfl⟩ := eq_pairList hb
  have hI : I = pairMarket a b c d := by
    cases I with
    | mk left right =>
      simp only [pairMarket, mk.injEq]
      constructor <;> funext x <;> by_cases hx : x = 0
      · rw [hx]; exact ha
      · rw [show x = 1 by omega]; exact hb'
      · rw [hx]; exact hc
      · rw [show x = 1 by omega]; exact hd
  subst hI
  exact pairMarket_no_gain a b c d r e

/-- A receiver of the crossed market gains by a shortened list. -/
theorem crossed_gain : rank (crossed.right 0)
    (((crossed.changeRight 0 [1]).accept (by decide)).right 0) <
      rank (crossed.right 0) ((crossed.accept crossed_proper).right 0) := by decide +kernel

end Market
end MechanismConsensus
