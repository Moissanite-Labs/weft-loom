import Transfer.Source.Strategy
/-
Pairwise majority: cycles in general, and none for single-peaked preferences.
-/
namespace MechanismConsensus

/-- More than half of the voters rank `a` above `b`. -/
def Beats {n : Nat} {A : Type} (P : Profile (Fin n) A) (a b : A) : Prop := n < 2 * support P a b

/-- `w` beats every other alternative. -/
def CondorcetWinner {n : Nat} {A : Type} (P : Profile (Fin n) A) (w : A) : Prop :=
  ∀ x, x ≠ w → Beats P w x

section
variable {n : Nat} {A : Type} {P : Profile (Fin n) A}

theorem support_add (P : Profile (Fin n) A) {a b : A} (h : a ≠ b) : support P a b + support P b a = n := by
  classical
  rw [show support P b a = count fun i => !decide ((P i).lt a b) from count_congr fun i => by
    simp [← (P i).not_lt h]]
  exact count_not _

theorem support_mono {a b c d : A} (h : ∀ i, (P i).lt a b → (P i).lt c d) :
    support P a b ≤ support P c d := by
  classical
  exact count_mono fun i hi => decide_eq_true (h i (of_decide_eq_true hi))

theorem beats_iff {a b : A} (h : a ≠ b) : Beats P a b ↔ 2 * support P b a < n := by
  have := support_add P h
  unfold Beats; omega

theorem Beats.ne {a b : A} (h : Beats P a b) : a ≠ b := by
  classical
  rintro rfl
  have : support P a a = 0 := count_eq_zero.2 fun i => decide_eq_false ((P i).irrefl a)
  unfold Beats at h; omega

theorem Beats.asymm {a b : A} (h : Beats P a b) : ¬ Beats P b a := by
  intro h'
  have := (beats_iff h.ne).1 h
  unfold Beats at h'; omega

/-- With an odd number of voters there are no ties. -/
theorem beats_total (hn : n % 2 = 1) {a b : A} (h : a ≠ b) : Beats P a b ∨ Beats P b a := by
  have := support_add P h
  unfold Beats; omega

theorem CondorcetWinner.unique {v w : A} (hv : CondorcetWinner P v) (hw : CondorcetWinner P w) : v = w :=
  Classical.byContradiction fun h => (hv w (Ne.symm h)).asymm (hw v h)

/-- One or two voters never produce a majority cycle. -/
theorem beats_trans_of_two (hn : n ≤ 2) {a b c : A} (h1 : Beats P a b) (h2 : Beats P b c) : Beats P a c := by
  classical
  have all : ∀ {x y}, Beats P x y → ∀ i, (P i).lt x y := by
    intro x y h i
    have : support P x y ≤ n := count_le _
    exact of_decide_eq_true (count_eq_imp (p := fun i => decide ((P i).lt x y)) (q := fun _ => true)
      (fun _ _ => rfl) (by rw [count_all]; unfold Beats support at *; omega) i rfl)
  have : support P a c = n := count_eq_all fun i => decide_eq_true ((P i).trans (all h1 i) (all h2 i))
  have := count_le fun i => decide ((P i).lt a b)
  unfold Beats support at *; omega

end

/-! ### The cycle -/

/-- Position of `a` in the list `i, i+1, ..., k-1, 0, ..., i-1`. -/
def place {k : Nat} (i a : Fin k) : Nat := if i ≤ a then a - i else a + k - i

/-- Voter `i` starts at alternative `i` and goes round. -/
def cyclic (k : Nat) : Profile (Fin k) (Fin k) := fun i =>
  { lt := fun a b => place i a < place i b
    irrefl := fun a => by omega
    trans := by intro a b c h h'; omega
    total := by
      intro a b h
      simp only [place, Fin.le_def] at *
      split <;> split <;> omega }

/-- The alternative after `a`, going round. -/
def next {k : Nat} (a : Fin k) : Fin k := ⟨if a.val + 1 < k then a.val + 1 else 0, by split <;> omega⟩

/-- **Majority cycle**: for every `k >= 3`, with `k` voters and `k` alternatives, each alternative can
beat the next one all the way round, with `k - 1` votes. -/
theorem cyclic_beats {k : Nat} (hk : 3 ≤ k) (a : Fin k) :
    Beats (cyclic k) a (next a) ∧ support (cyclic k) a (next a) = k - 1 := by
  classical
  have h : support (cyclic k) a (next a) = count fun i => !decide (i = next a) := count_congr fun i => by
    simp only [cyclic, place, next, Fin.le_def, Fin.ext_iff]
    rw [← decide_not]
    refine decide_eq_decide.2 ?_
    by_cases h1 : a.val + 1 < k <;> simp only [h1, ite_true, ite_false] <;>
      split <;> (try split) <;> omega
  have h1 := count_not fun i : Fin k => decide (i = next a)
  rw [count_single] at h1
  have h2 : support (cyclic k) a (next a) = k - 1 := by omega
  exact ⟨by unfold Beats; omega, h2⟩

/-- In a cycle nobody wins, and no order of the alternatives agrees with all majorities. -/
theorem cyclic_obstruction {k : Nat} (hk : 3 ≤ k) :
    (∀ w, ¬ CondorcetWinner (cyclic k) w) ∧ ¬ ∃ r : Order (Fin k), ∀ a b, Beats (cyclic k) a b → r.lt a b := by
  constructor
  · intro w hw
    let u : Fin k := ⟨if w.val = 0 then k - 1 else w.val - 1, by split <;> omega⟩
    have hu : next u = w := by
      apply Fin.ext
      simp only [next, u]
      split <;> split <;> omega
    have h := (cyclic_beats hk u).1
    rw [hu] at h
    exact h.asymm (hw u h.ne)
  · rintro ⟨r, hr⟩
    have up : ∀ j, (hj : j + 1 < k) → r.lt ⟨0, by omega⟩ ⟨j + 1, hj⟩ := by
      intro j
      induction j with
      | zero =>
        intro hj
        have := hr _ _ (cyclic_beats hk ⟨0, by omega⟩).1
        simpa [next, hj] using this
      | succ j ih =>
        intro hj
        have := hr _ _ (cyclic_beats hk ⟨j + 1, by omega⟩).1
        rw [show next (⟨j + 1, by omega⟩ : Fin k) = ⟨j + 1 + 1, hj⟩ by
          simp only [next]; exact Fin.ext (ite_eq_left (by simpa using hj))] at this
        exact r.trans (ih (by omega)) this
    have last := hr _ _ (cyclic_beats hk ⟨k - 2 + 1, by omega⟩).1
    rw [show next (⟨k - 2 + 1, by omega⟩ : Fin k) = ⟨0, by omega⟩ by
      simp only [next]; exact Fin.ext (ite_eq_right (by omega))] at last
    exact r.asymm (up (k - 2) (by omega)) last

/-! ### Single-peaked preferences -/

/-- The alternatives lie on a line; the voter likes `p` best and likes others less the further away they
are on the same side. -/
structure SinglePeaked {m : Nat} (r : Order (Fin m)) (p : Fin m) : Prop where
  right : ∀ x y, p ≤ x → x < y → r.lt x y
  left : ∀ x y, y < x → x ≤ p → r.lt x y

/-- Of three alternatives, the one in the middle is never the worst. -/
theorem SinglePeaked.middle {m : Nat} {r : Order (Fin m)} {p a b c : Fin m} (h : SinglePeaked r p)
    (hab : a < b) (hbc : b < c) : r.lt b a ∨ r.lt b c := by
  by_cases hp : p ≤ b
  · exact Or.inr (h.right b c hp hbc)
  · exact Or.inl (h.left b a hab (by omega))

/-- Conversely, an order in which the middle is never the worst has a single peak. -/
theorem singlePeaked_of_middle {m : Nat} {r : Order (Fin m)} {p : Fin m} (hp : ∀ x, x ≠ p → r.lt p x)
    (h : ∀ a b c : Fin m, a < b → b < c → r.lt b a ∨ r.lt b c) : SinglePeaked r p := by
  constructor
  · intro x y hx hy
    by_cases e : x = p
    · subst e; exact hp y (by omega)
    · exact (h p x y (by omega) hy).resolve_left (r.asymm (hp x e))
  · intro x y hy hx
    by_cases e : x = p
    · subst e; exact hp y (by omega)
    · exact (h y x p hy (by omega)).resolve_right (r.asymm (hp x e))

section
variable {n m : Nat} {P : Profile (Fin n) (Fin m)} {peak : Fin n → Fin m}

/-- Majority is transitive if every voter is single-peaked on the same line. -/
theorem beats_trans (h : ∀ i, SinglePeaked (P i) (peak i)) {a b c : Fin m} (h1 : Beats P a b)
    (h2 : Beats P b c) : Beats P a c := by
  have hab := h1.ne
  have hbc := h2.ne
  have h1' := (beats_iff hab).1 h1
  have h2' := (beats_iff hbc).1 h2
  have hac : a ≠ c := by rintro rfl; exact h1.asymm h2
  have mid : ∀ {x y z : Fin m}, (x < y ∧ y < z ∨ z < y ∧ y < x) → ∀ i, (P i).lt y x ∨ (P i).lt y z := by
    rintro x y z (⟨hx, hz⟩ | ⟨hz, hx⟩) i
    · exact (h i).middle hx hz
    · exact ((h i).middle hz hx).symm
  rw [beats_iff hac]
  by_cases hb : a < b ∧ b < c ∨ c < b ∧ b < a
  · have : support P c a ≤ support P b a := support_mono fun i hi =>
      (mid hb i).elim id fun hbc => (P i).trans hbc hi
    omega
  by_cases ha : b < a ∧ a < c ∨ c < a ∧ a < b
  · have : support P c a ≤ support P c b := support_mono fun i hi =>
      (mid ha i).elim (fun hab => (P i).trans hi hab) fun hac => absurd hac ((P i).asymm hi)
    omega
  have hc : a < c ∧ c < b ∨ b < c ∧ c < a := by omega
  have : support P b c ≤ support P b a := support_mono fun i hi =>
    (mid hc i).elim (fun hca => (P i).trans hi hca) fun hcb => absurd hcb ((P i).asymm hi)
  unfold Beats at h2; omega

/-- **Black's theorem**: for an odd number of single-peaked voters, majority is an order. -/
theorem black (hn : n % 2 = 1) (h : ∀ i, SinglePeaked (P i) (peak i)) :
    ∃ r : Order (Fin m), ∀ a b, r.lt a b ↔ Beats P a b :=
  ⟨{ lt := Beats P
     irrefl := fun _ h => h.ne rfl
     trans := beats_trans h
     total := beats_total hn }, fun _ _ => Iff.rfl⟩

/-- More than half of the peaks are at `w` or left of it, and more than half at `w` or right of it. -/
def Median (peak : Fin n → Fin m) (w : Fin m) : Prop :=
  n < 2 * count (fun i => decide (peak i ≤ w)) ∧ n < 2 * count (fun i => decide (w ≤ peak i))

instance (peak : Fin n → Fin m) (w : Fin m) : Decidable (Median peak w) := by
  unfold Median; infer_instance

/-- An odd number of peaks has a median. -/
theorem exists_median (hn : n % 2 = 1) (peak : Fin n → Fin m) : ∃ w, Median peak w := by
  let left (k : Nat) := count fun i => decide ((peak i).val ≤ k)
  have hm : 0 < m := Nat.lt_of_le_of_lt (Nat.zero_le _) (peak ⟨0, by omega⟩).isLt
  have full : left (m - 1) = n := count_eq_all fun i => decide_eq_true (by omega)
  have first : ∀ k, n < 2 * left k → ∃ j, j ≤ k ∧ n < 2 * left j ∧ ∀ i, i < j → ¬ n < 2 * left i := by
    intro k
    induction k with
    | zero => intro h; exact ⟨0, Nat.le_refl _, h, fun i hi => absurd hi (by omega)⟩
    | succ k ih =>
      intro h
      by_cases h' : n < 2 * left k
      · obtain ⟨j, hj, h1⟩ := ih h'
        exact ⟨j, by omega, h1⟩
      · by_cases h'' : ∃ i, i < k ∧ n < 2 * left i
        · obtain ⟨i, hi, hl⟩ := h''
          have : left i ≤ left k := count_mono fun x hx => by
            simp only [decide_eq_true_eq] at hx ⊢; omega
          omega
        · refine ⟨k + 1, Nat.le_refl _, h, fun i hi => ?_⟩
          by_cases hik : i = k
          · rw [hik]; exact h'
          · exact fun hl => h'' ⟨i, by omega, hl⟩
  obtain ⟨w, hw, h1, h2⟩ := first (m - 1) (by omega)
  refine ⟨⟨w, by omega⟩, h1, ?_⟩
  have split := count_not fun i => decide ((⟨w, by omega⟩ : Fin m) ≤ peak i)
  by_cases h0 : w = 0
  · have : count (fun i => decide ((⟨w, by omega⟩ : Fin m) ≤ peak i)) = n :=
      count_eq_all fun i => decide_eq_true (by simp [Fin.le_def, h0])
    omega
  · have h3 := h2 (w - 1) (by omega)
    have : count (fun i => !decide ((⟨w, by omega⟩ : Fin m) ≤ peak i)) = left (w - 1) :=
      count_congr fun i => by
        rw [← decide_not]; exact decide_eq_decide.2 (by simp only [Fin.le_def]; omega)
    omega

/-- **Median voter theorem**: the median peak beats every other alternative. -/
theorem median_wins (h : ∀ i, SinglePeaked (P i) (peak i)) {w : Fin m} (hw : Median peak w) :
    CondorcetWinner P w := by
  classical
  intro x hx
  by_cases hlt : w < x
  · refine Nat.lt_of_lt_of_le hw.1 (Nat.mul_le_mul_left 2 (count_mono fun i hi => ?_))
    exact decide_eq_true ((h i).right w x (of_decide_eq_true hi) hlt)
  · refine Nat.lt_of_lt_of_le hw.2 (Nat.mul_le_mul_left 2 (count_mono fun i hi => ?_))
    exact decide_eq_true ((h i).left w x (by omega) (of_decide_eq_true hi))

/-- An odd number of single-peaked voters always has a Condorcet winner. -/
theorem single_peaked_winner (hn : n % 2 = 1) (h : ∀ i, SinglePeaked (P i) (peak i)) :
    ∃ w, Median peak w ∧ CondorcetWinner P w := by
  obtain ⟨w, hw⟩ := exists_median hn peak
  exact ⟨w, hw, median_wins h hw⟩

/-- Nobody gains by reporting a false peak to the median rule. -/
theorem median_strategyProof (i : Fin n) (h : SinglePeaked (P i) (peak i)) (q : Fin m) {w w' : Fin m}
    (hw : Median peak w) (hw' : Median (update peak i q) w') : ¬ (P i).lt w' w := by
  have key : ∀ {s s' : Fin n → Bool}, (∀ j, s' j = true → s j = true ∨ j = i) →
      s i = true → n < 2 * count s' → n < 2 * count s := by
    intro s s' h1 h2 h3
    have : count s' ≤ count s := count_mono fun j hj => (h1 j hj).elim id fun e => e ▸ h2
    omega
  have other : ∀ j, j ≠ i → update peak i q j = peak j := fun j hj => update_ne _ _ hj
  intro hlt
  rcases Nat.lt_trichotomy (peak i).val w.val with hp | hp | hp
  · -- the peak is left of the median, so a gain needs a new median further left
    have hlt' : w' < w := by
      rcases Nat.lt_trichotomy w'.val w.val with h1 | h1 | h1
      · exact h1
      · exact absurd (Fin.ext h1) ((P i).ne hlt)
      · exact absurd (h.right w w' (by omega) h1) ((P i).asymm hlt)
    have h1 := key (s := fun j => !decide (w ≤ peak j)) (s' := fun j => decide (update peak i q j ≤ w'))
      (fun j hj => by
        by_cases hji : j = i
        · exact Or.inr hji
        · rw [other j hji] at hj
          left; simp only [decide_eq_true_eq] at hj; simp; omega)
      (by simp; omega) hw'.1
    have := count_not fun j => decide (w ≤ peak j)
    have := hw.2
    omega
  · have : w = peak i := Fin.ext hp.symm
    subst this
    by_cases h1 : w' < peak i
    · exact (P i).asymm hlt (h.left _ _ h1 (by omega))
    · have := (P i).ne hlt
      exact (P i).asymm hlt (h.right _ _ (by omega) (by omega))
  · have hlt' : w < w' := by
      rcases Nat.lt_trichotomy w'.val w.val with h1 | h1 | h1
      · exact absurd (h.left w w' h1 (by omega)) ((P i).asymm hlt)
      · exact absurd (Fin.ext h1) ((P i).ne hlt)
      · exact h1
    have h1 := key (s := fun j => !decide (peak j ≤ w)) (s' := fun j => decide (w' ≤ update peak i q j))
      (fun j hj => by
        by_cases hji : j = i
        · exact Or.inr hji
        · rw [other j hji] at hj
          left; simp only [decide_eq_true_eq] at hj; simp; omega)
      (by simp; omega) hw'.2
    have := count_not fun j => decide (peak j ≤ w)
    have := hw.1
    omega

end

/-- An odd number of voters is needed: two single-peaked voters with different peaks on two alternatives
tie, and nobody wins. -/
theorem odd_needed : ∃ (P : Profile (Fin 2) (Fin 2)) (peak : Fin 2 → Fin 2),
    (∀ i, SinglePeaked (P i) (peak i)) ∧ ∀ w, ¬ CondorcetWinner P w := by
  refine ⟨cyclic 2, id, fun i => ?_, fun w hw => ?_⟩
  · constructor <;> intro x y h1 h2 <;> revert i x y <;> simp only [cyclic] <;> decide
  · have h0 : support (cyclic 2) w (next w) = 1 := by
      rw [← count_single w]
      have key : ∀ w i : Fin 2, place i w < place i (next w) ↔ i = w := by decide
      exact count_congr fun i => decide_eq_decide.2 (key w i)
    have ne : ∀ w : Fin 2, next w ≠ w := by decide
    have := hw (next w) (ne w)
    unfold Beats at this; omega

end MechanismConsensus
