import Transfer.Source.Voting
/-
Borda and instant runoff can be manipulated for every number of voters from a small bound on, however ties
are broken. Both follow from the Gibbard-Satterthwaite theorem once a lone voter is outvoted.
-/
namespace MechanismConsensus
variable {n m : Nat}

/-- A rule that lets everybody else outvote a lone voter, for every pair of alternatives, is manipulable. -/
theorem Rule.Governs.manipulable_of_lonely (hn : 0 < n) (hm : 3 ≤ m) {rule : Rule} {f : Choice n (Fin m)}
    (hf : rule.Governs f)
    (h : ∀ (i : Fin n) (a b : Fin m), a ≠ b → rule.outcome (lonely i a b) = some b) : ¬ StrategyProof f := by
  intro hs
  have ho : Onto f := by
    intro b
    obtain ⟨a, hab⟩ : ∃ a : Fin m, a ≠ b := by
      by_cases h0 : b.val = 0
      · exact ⟨⟨1, by omega⟩, fun e => by simp [← e] at h0⟩
      · exact ⟨⟨0, by omega⟩, fun e => by simp [← e] at h0⟩
    exact ⟨_, hf _ (lonely_ballot hab ⟨0, hn⟩) b (h _ a b hab)⟩
  obtain ⟨i, hi⟩ := gibbard_satterthwaite hm hs ho
  have hab : (⟨0, by omega⟩ : Fin m) ≠ ⟨1, by omega⟩ := by simp
  have h1 := hi (orders _ (lonely_ballot hab i)) ⟨0, by omega⟩
  rw [hf _ _ _ (h i _ _ hab)] at h1
  have h2 := h1 hab
  simp [orders, ballotOrder, Above, lonely, upTop, List.idxOf_cons] at h2

/-! ### Borda -/

/-- What everybody ranks lower gets fewer Borda points. -/
theorem borda_unanimous (hn : 0 < n) {P : Ballots n m} (h : ∀ i, IsBallot (P i)) {a b : Fin m}
    (hab : ∀ i, Above (P i) a b) : borda P b < borda P a := by
  have h1 : ∀ i, (m - 1 - (P i).idxOf b) + 1 ≤ m - 1 - (P i).idxOf a := fun i => by
    have h2 : (P i).idxOf a < (P i).idxOf b := hab i
    have h3 := List.idxOf_lt_length_of_mem ((h i).2 b)
    rw [length_ballot (h i)] at h3
    omega
  have h2 := total_le h1
  rw [← total_add, total_const] at h2
  unfold borda; omega

theorem total_single (i : Fin n) (c : Nat) : total (fun j => if j = i then c else 0) = c := by
  have h : ∀ l : List (Fin n), (l.map fun j => if j = i then c else 0).sum = c * l.count i := by
    intro l
    induction l with
    | nil => simp
    | cons x l ih =>
      simp only [List.map_cons, List.sum_cons, ih, List.count_cons]
      by_cases hx : x = i
      · simp [hx, Nat.mul_add]; omega
      · simp [hx]
  rw [total, h, (List.nodup_finRange n).count, ite_eq_left (List.mem_finRange i), Nat.mul_one]

/-- With at least two voters and three alternatives, Borda ignores a lone voter. -/
theorem borda_lonely (hn : 2 ≤ n) (hm : 3 ≤ m) {a b : Fin m} (h : a ≠ b) (i : Fin n) :
    Rule.borda.outcome (lonely i a b) = some b := by
  refine strictMax_eq_some.2 fun x hx => ?_
  by_cases hxa : x = a
  · subst hxa
    -- voter `i` gives `x` one point more than `b`; every other voter gives `b` at least two points more
    have h1 : ∀ j, (m - 1 - (lonely i x b j).idxOf x) + 2 ≤
        (m - 1 - (lonely i x b j).idxOf b) + if j = i then 3 else 0 := by
      intro j
      by_cases hj : j = i
      · simp only [lonely, hj, ite_true, upTop, List.idxOf_cons]
        simp [h]; omega
      · have ha : (upDown x b).idxOf x = m - 1 := by
          have hl := length_ballot (upDown_ballot h)
          simp only [upDown, List.length_cons, List.length_append, List.length_nil] at hl
          simp only [upDown, List.idxOf_cons, List.idxOf_append, mem_rest]
          simp [Ne.symm h]; omega
        have hb : (upDown x b).idxOf b = 0 := by simp [upDown]
        simp only [lonely, hj, ite_false, ha, hb]; omega
    have h2 := total_le h1
    rw [← total_add, ← total_add, total_const, total_single] at h2
    unfold borda; omega
  · refine borda_unanimous (by omega) (lonely_ballot h i) fun j => ?_
    by_cases hj : j = i
    · simp only [Above, lonely, hj, ite_true, upTop, List.idxOf_cons]
      simp [h, Ne.symm hx, Ne.symm hxa]
    · simp only [Above, lonely, hj, ite_false, upDown, List.idxOf_cons]
      simp [Ne.symm hx]

/-- **Borda is manipulable** for all `n >= 2` voters and `m >= 3` alternatives, however ties are broken. -/
theorem borda_manipulable (hn : 2 ≤ n) (hm : 3 ≤ m) {f : Choice n (Fin m)} (hf : Rule.borda.Governs f) :
    ¬ StrategyProof f :=
  hf.manipulable_of_lonely (by omega) hm fun i _ _ h => borda_lonely hn hm h i

/-! ### Instant runoff -/

/-- If only `x` can pass the test, the search finds `x`. -/
theorem find_only {α : Type} {p : α → Bool} {x : α} (hx : p x = true) : ∀ {l : List α}, x ∈ l →
    (∀ y ∈ l, p y = true → y = x) → l.find? p = some x
  | y :: l, h, hl => by
    by_cases hy : p y = true
    · rw [List.find?_cons_of_pos hy, hl y List.mem_cons_self hy]
    · rw [List.find?_cons_of_neg hy]
      refine find_only hx ((List.mem_cons.1 h).resolve_left fun e => hy (e ▸ hx)) fun z hz =>
        hl z (List.mem_cons_of_mem _ hz)

/-- First places among the alternatives in `l`, if everybody but voter `i` agrees. -/
theorem firstAmong_lonely (i : Fin n) {a b : Fin m} (hab : a ≠ b) {l : List (Fin m)}
    (ha : (upTop a b).find? (fun y => decide (y ∈ l)) = some a)
    (hb : (upDown a b).find? (fun y => decide (y ∈ l)) = some b) (x : Fin m) :
    firstAmong (lonely i a b) l x = if x = a then 1 else if x = b then n - 1 else 0 := by
  have h1 : ∀ j, ((lonely i a b j).find? (fun y => decide (y ∈ l)) == some x) =
      if j = i then decide (x = a) else decide (x = b) := fun j => by
    by_cases hj : j = i
    · simp only [lonely, hj, ite_true, ha]
      by_cases hx : x = a <;> simp [hx, Ne.symm]
    · simp only [lonely, hj, ite_false, hb]
      by_cases hx : x = b <;> simp [hx, Ne.symm]
  unfold firstAmong
  rw [count_congr h1]
  split
  · rename_i hx
    subst hx
    rw [← count_single i]
    exact count_congr fun j => by by_cases hj : j = i <;> simp [hj, hab]
  · rename_i hx
    split
    · rename_i hx'
      have h2 := count_not fun j : Fin n => decide (j = i)
      rw [count_single] at h2
      rw [count_congr (q := fun j => !decide (j = i)) fun j => by by_cases hj : j = i <;> simp [hj, hx', Ne.symm hab]]
      omega
    · rename_i hx'
      exact count_eq_zero.2 fun j => by by_cases hj : j = i <;> simp [hj, hx, hx']

/-- With at least three voters and three alternatives, instant runoff ignores a lone voter. -/
theorem runoff_lonely (hn : 3 ≤ n) {a b : Fin 3} (hab : a ≠ b) (i : Fin n) :
    Rule.runoff.outcome (lonely i a b) = some b := by
  have key : ∀ a b c : Fin 3, a ≠ b → c ≠ a → c ≠ b → List.finRange 3 = [0, 1, 2] ∧
      (∀ x : Fin 3, x = a ∨ x = b ∨ x = c) ∧ ((List.finRange 3).erase c).length = 2 ∧
      a ∈ (List.finRange 3).erase c ∧ (∀ x ∈ (List.finRange 3).erase c, x = a ∨ x = b) ∧
      ((List.finRange 3).erase c).erase a = [b] ∧
      (upTop a b).find? (fun y => decide (y ∈ List.finRange 3)) = some a ∧
      (upDown a b).find? (fun y => decide (y ∈ List.finRange 3)) = some b ∧
      (upTop a b).find? (fun y => decide (y ∈ (List.finRange 3).erase c)) = some a ∧
      (upDown a b).find? (fun y => decide (y ∈ (List.finRange 3).erase c)) = some b := by decide +kernel
  obtain ⟨c, hca, hcb⟩ : ∃ c : Fin 3, c ≠ a ∧ c ≠ b :=
    Arrow.third (a := (0 : Fin 3)) (b := 1) (c := 2) (by decide) (by decide) (by decide) a b
  obtain ⟨h3, hall, hlen, hal, hmem, hlast, f1, f2, f3, f4⟩ := key a b c hab hca hcb
  generalize hl : (List.finRange 3).erase c = l at *
  have s1 := firstAmong_lonely i hab f1 f2
  have s2 := firstAmong_lonely i hab f3 f4
  have r1 : ∀ y, y ≠ c → firstAmong (lonely i a b) (List.finRange 3) c <
      firstAmong (lonely i a b) (List.finRange 3) y := fun y hy => by
    rw [s1, s1, ite_eq_right hca, ite_eq_right hcb]
    rcases hall y with rfl | rfl | rfl
    · simp
    · simp only [Ne.symm hab, ite_false, ite_true]; omega
    · exact absurd rfl hy
  have r2 : ∀ y ∈ l, y ≠ a → firstAmong (lonely i a b) l a < firstAmong (lonely i a b) l y := fun y hy hya => by
    rw [s2, s2, (hmem y hy).resolve_left hya, ite_eq_left rfl, ite_eq_right (Ne.symm hab), ite_eq_left rfl]
    omega
  show runoff (lonely i a b) 3 (List.finRange 3) = some b
  have step1 : runoff (lonely i a b) 3 (List.finRange 3) = runoff (lonely i a b) 2 l := by
    have h4 := find_only (p := fun x => decide (∀ y ∈ List.finRange 3, y ≠ x →
      firstAmong (lonely i a b) (List.finRange 3) x < firstAmong (lonely i a b) (List.finRange 3) y))
      (decide_eq_true fun y _ hy => r1 y hy) (List.mem_finRange c) fun y _ hy => by
        apply Classical.byContradiction
        intro hyc
        have := of_decide_eq_true hy c (List.mem_finRange c) (Ne.symm hyc)
        have := r1 y hyc
        omega
    rw [← hl]
    revert h4
    generalize hf : List.finRange 3 = l'
    rw [h3] at hf; subst hf
    intro h4
    simp only [runoff, h4]
  have step2 : runoff (lonely i a b) 2 l = runoff (lonely i a b) 1 (l.erase a) := by
    have h4 := find_only (p := fun x => decide (∀ y ∈ l, y ≠ x →
      firstAmong (lonely i a b) l x < firstAmong (lonely i a b) l y))
      (decide_eq_true r2) hal fun y hy' hy => by
        apply Classical.byContradiction
        intro hya
        have := of_decide_eq_true hy a hal (Ne.symm hya)
        have := r2 y hy' hya
        omega
    match l, hlen, h4 with
    | [x, y], _, h4 => simp only [runoff, h4]
  rw [step1, step2, hlast]
  rfl

/-- **Instant runoff is manipulable** for three alternatives and all `n >= 3` voters, however ties are
broken. -/
theorem runoff_manipulable (hn : 3 ≤ n) {f : Choice n (Fin 3)} (hf : Rule.runoff.Governs f) :
    ¬ StrategyProof f :=
  hf.manipulable_of_lonely (by omega) (by omega) fun i _ _ h => runoff_lonely hn h i

end MechanismConsensus
