import Transfer.Source.Markov
/-
Currents: algebraic dissipation, decomposition into directed cycles, and networks without cycles.
-/
namespace EqTransport

/-! ### Sums over unordered pairs -/

section Upper
variable {n : Nat}

/-- Sum over the pairs `i < j`. -/
def upper (g : Grid n n) : Rat := sum fun i => sum fun j => if i < j then g i j else 0

theorem upper_congr {g h : Grid n n} (e : ∀ i j, i < j → g i j = h i j) : upper g = upper h :=
  sum_congr fun i => sum_congr fun j => by
    by_cases hij : i < j
    · rw [ite_eq_left hij, ite_eq_left hij, e i j hij]
    · rw [ite_eq_right hij, ite_eq_right hij]

theorem upper_add (g h : Grid n n) : upper (fun i j => g i j + h i j) = upper g + upper h := by
  unfold upper; rw [← sum_add]
  exact sum_congr fun i => by rw [← sum_add]; exact sum_congr fun j => by split <;> grind

theorem upper_mul (c : Rat) (g : Grid n n) : upper (fun i j => c * g i j) = c * upper g := by
  unfold upper; rw [← mul_sum]
  exact sum_congr fun i => by rw [← mul_sum]; exact sum_congr fun j => by split <;> grind

theorem upper_nonneg {g : Grid n n} (h : ∀ i j, i < j → 0 ≤ g i j) : 0 ≤ upper g :=
  sum_nonneg fun i => sum_nonneg fun j => by
    split
    · exact h i j (by assumption)
    · exact Rat.le_refl

theorem upper_eq_zero {g : Grid n n} (h : ∀ i j, i < j → 0 ≤ g i j) (h0 : upper g = 0) {i j : Fin n}
    (hij : i < j) : g i j = 0 := by
  have hn : ∀ i j : Fin n, 0 ≤ if i < j then g i j else 0 := fun i j => by
    split
    · exact h i j (by assumption)
    · exact Rat.le_refl
  have h1 := sum_eq_zero (fun i => sum_nonneg (hn i)) h0 i
  have h2 := sum_eq_zero (hn i) h1 j
  rwa [ite_eq_left hij] at h2

/-- A table that is symmetric and zero on the diagonal counts every pair twice. -/
theorem sum_eq_two_upper {g : Grid n n} (hs : ∀ i j, g i j = g j i) (hd : ∀ i, g i i = 0) :
    sum (fun i => sum (g i)) = 2 * upper g := by
  have h1 : sum (fun i => sum (g i)) =
      sum (fun i => sum fun j => if i < j then g i j else 0) +
      sum (fun i => sum fun j => if j < i then g i j else 0) := by
    rw [← sum_add]
    refine sum_congr fun i => ?_
    rw [← sum_add]
    refine sum_congr fun j => ?_
    rcases Std.lt_trichotomy i j with h | h | h
    · rw [ite_eq_left h, ite_eq_right (by omega)]; grind
    · subst h; rw [hd]; simp; try grind
    · rw [ite_eq_right (by omega), ite_eq_left h]; grind
  have h2 : sum (fun i => sum fun j => if j < i then g i j else 0) = upper g := by
    rw [sum_comm]
    exact sum_congr fun i => sum_congr fun j => by rw [hs]
  rw [h1, h2]; show upper g + upper g = _; grind

end Upper

/-! ### Algebraic dissipation -/

section Dissipation
variable {n : Nat}

/-- Dissipation of one edge, `2 J^2 / A`. -/
def edgeLoss (w : Grid n n) (p : Vec n) (i j : Fin n) : Rat :=
  2 * (current w p i j * current w p i j) / traffic w p i j

/-- **Algebraic dissipation:** the sum of `2 J^2 / A` over the edges. -/
def dissipation (w : Grid n n) (p : Vec n) : Rat := upper (edgeLoss w p)

theorem traffic_nonneg {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i) (i j : Fin n) :
    0 ≤ traffic w p i j := by
  have := Rat.mul_nonneg (Rat.le_of_lt (hp i)) (hw.nonneg i j)
  have := Rat.mul_nonneg (Rat.le_of_lt (hp j)) (hw.nonneg j i)
  unfold traffic; grind

/-- No traffic, no current. -/
theorem current_zero_of_traffic {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i)
    {i j : Fin n} (h : traffic w p i j = 0) : current w p i j = 0 := by
  have := Rat.mul_nonneg (Rat.le_of_lt (hp i)) (hw.nonneg i j)
  have := Rat.mul_nonneg (Rat.le_of_lt (hp j)) (hw.nonneg j i)
  unfold traffic at h; unfold current; grind

theorem edgeLoss_nonneg {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i) (i j : Fin n) :
    0 ≤ edgeLoss w p i j := by
  have h1 := traffic_nonneg hw hp i j
  have h2 := sq_nonneg (current w p i j)
  unfold edgeLoss
  by_cases h : traffic w p i j = 0
  · rw [h]; grind
  · exact div_nonneg (by grind) (by grind)

theorem edgeLoss_symm (w : Grid n n) (p : Vec n) (i j : Fin n) : edgeLoss w p i j = edgeLoss w p j i := by
  unfold edgeLoss
  rw [current_anti w p i j, show traffic w p i j = traffic w p j i by unfold traffic; grind]; grind

theorem edgeLoss_self (w : Grid n n) (p : Vec n) (i : Fin n) : edgeLoss w p i i = 0 := by
  unfold edgeLoss current; grind

theorem edgeLoss_eq_zero {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i) {i j : Fin n}
    (h : edgeLoss w p i j = 0) : current w p i j = 0 := by
  by_cases h0 : traffic w p i j = 0
  · exact current_zero_of_traffic hw hp h0
  · unfold edgeLoss at h
    have h1 : current w p i j * current w p i j = 0 := by grind
    rcases Rat.mul_eq_zero.1 h1 with h2 | h2 <;> exact h2

theorem dissipation_nonneg {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i) :
    0 ≤ dissipation w p := upper_nonneg fun i j _ => edgeLoss_nonneg hw hp i j

/-- **Zero dissipation is detailed balance.** -/
theorem dissipation_zero_iff {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i) :
    dissipation w p = 0 ↔ Balanced w p := by
  rw [balanced_iff_current]
  constructor
  · intro h i j
    rcases Std.lt_trichotomy i j with hij | hij | hij
    · exact edgeLoss_eq_zero hw hp (upper_eq_zero (fun i j _ => edgeLoss_nonneg hw hp i j) h hij)
    · subst hij; unfold current; grind
    · rw [current_anti]
      have := edgeLoss_eq_zero hw hp (upper_eq_zero (fun i j _ => edgeLoss_nonneg hw hp i j) h hij)
      rw [this]; grind
  · intro h
    unfold dissipation
    rw [show edgeLoss w p = fun i j => 0 * (0 : Rat) from by
      funext i j; unfold edgeLoss; rw [h i j]; grind, upper_mul]
    grind

/-- **No free circulation:** any nonzero current costs dissipation. -/
theorem dissipation_pos {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i) {i j : Fin n}
    (h : current w p i j ≠ 0) : 0 < dissipation w p := by
  have h1 := dissipation_nonneg hw hp
  have h2 : dissipation w p ≠ 0 := fun h0 =>
    h (balanced_iff_current.1 ((dissipation_zero_iff hw hp).1 h0) i j)
  grind

end Dissipation

/-! ### Steps of a walk as a list -/

section Steps
variable {V : Type}

def steps : V → List V → List (V × V)
  | _, [] => []
  | a, b :: l => (a, b) :: steps b l

theorem along_eq_lsum (f : V → V → Rat) (a : V) (l : List V) :
    along f a l = lsum (steps a l) fun s => f s.1 s.2 := by
  induction l generalizing a with
  | nil => rfl
  | cons b l ih => simp only [along, steps, lsum, ih]

theorem isWalk_iff_steps {E : V → V → Prop} {a : V} {l : List V} :
    IsWalk E a l ↔ ∀ s ∈ steps a l, E s.1 s.2 := by
  induction l generalizing a with
  | nil => simp [IsWalk, steps]
  | cons b l ih => simp only [IsWalk, steps, List.mem_cons, forall_eq_or_imp, ih]

theorem steps_fst (a b : V) (l : List V) : (steps a (l ++ [b])).map Prod.fst = a :: l := by
  induction l generalizing a with
  | nil => rfl
  | cons c l ih => simp only [List.cons_append, steps, List.map_cons, ih]

theorem steps_ne_nil (a b : V) (l : List V) : steps a (l ++ [b]) ≠ [] := by
  intro h
  have := steps_fst a b l
  rw [h] at this; exact absurd this (by simp)

theorem nodup_of_map {α β : Type} {f : α → β} {l : List α} (h : (l.map f).Nodup) : l.Nodup := by
  induction l with
  | nil => exact List.nodup_nil
  | cons a l ih =>
    rw [List.map_cons, List.nodup_cons] at h
    exact List.nodup_cons.2 ⟨fun ha => h.1 (List.mem_map.2 ⟨a, ha, rfl⟩), ih h.2⟩

theorem steps_nodup {a b : V} {l : List V} (h : (a :: l).Nodup) : (steps a (l ++ [b])).Nodup :=
  nodup_of_map (f := Prod.fst) (by rw [steps_fst]; exact h)

/-- **Every flow has a loop.** If each active vertex has an active predecessor, some simple loop exists. -/
theorem exists_loop {n : Nat} {R : Fin n → Fin n → Prop} {A : Fin n → Prop}
    (h : ∀ v, A v → ∃ u, A u ∧ R u v) {v : Fin n} (hv : A v) :
    ∃ a l, IsLoop R a l ∧ (a :: l).Nodup := by
  have key : ∀ (k : Nat) (a : Fin n) (l : List (Fin n)), A a → IsWalk R a l → (a :: l).Nodup →
      n + 1 ≤ (a :: l).length + k → ∃ a l, IsLoop R a l ∧ (a :: l).Nodup := by
    intro k
    induction k with
    | zero =>
      intro a l _ _ hd hk
      have := hd.length_le_of_subset (l₂ := List.finRange n) fun x _ => List.mem_finRange x
      rw [List.length_finRange] at this; omega
    | succ k ih =>
      intro a l ha hl hd hk
      obtain ⟨u, hu, hua⟩ := h a ha
      by_cases hm : u ∈ a :: l
      · obtain ⟨s, t, e⟩ := List.append_of_mem hm
        have hw : IsWalk R u (s ++ u :: t) := by rw [← e]; exact ⟨hua, hl⟩
        rw [e] at hd
        have h1 := (List.nodup_append.1 hd)
        refine ⟨u, s, (isWalk_append.1 hw).1, List.nodup_cons.2 ⟨fun hs => ?_, h1.1⟩⟩
        exact h1.2.2 u hs u (by simp) rfl
      · exact ih u (a :: l) hu ⟨hua, hl⟩ (List.nodup_cons.2 ⟨hm, hd⟩)
          (by simp only [List.length_cons] at hk ⊢; omega)
  exact key (n + 1) v [] hv trivial (by simp) (by simp)

end Steps

/-! ### Decomposition into cycles -/

section Decomposition
variable {n : Nat}

/-- A unit of current around the loop from `a` through `l`. -/
def cycleFlow (a : Fin n) (l : List (Fin n)) (i j : Fin n) : Rat :=
  loop (fun x y => unit (x, y) i j - unit (y, x) i j) a l

theorem unit_swap (x y i j : Fin n) : unit (y, x) i j = unit (x, y) j i := by
  unfold unit; by_cases h1 : x = j <;> by_cases h2 : y = i <;> simp [h1, h2]

theorem cycleFlow_anti (a : Fin n) (l : List (Fin n)) (i j : Fin n) :
    cycleFlow a l i j = -cycleFlow a l j i := by
  unfold cycleFlow loop
  rw [show -along (fun x y => unit (x, y) j i - unit (y, x) j i) a (l ++ [a]) =
    -1 * along (fun x y => unit (x, y) j i - unit (y, x) j i) a (l ++ [a]) by grind, ← along_mul]
  congr 1; funext x y; rw [unit_swap x y i j, unit_swap x y j i]; grind

/-- Circulating current enters and leaves every state equally. -/
theorem cycleFlow_kirchhoff (a : Fin n) (l : List (Fin n)) (i : Fin n) : sum (cycleFlow a l i) = 0 := by
  unfold cycleFlow loop
  rw [sum_along]
  have : (fun x y : Fin n => sum fun j => unit (x, y) i j - unit (y, x) i j) = fun x y =>
      (fun z => -(if z = i then (1 : Rat) else 0)) y - (fun z => -(if z = i then (1 : Rat) else 0)) x := by
    funext x y; rw [sum_sub, unit_row, unit_row]; grind
  rw [this]; exact loop_potential _ a l

theorem lsum_unit {L : List (Fin n × Fin n)} (h : L.Nodup) (i j : Fin n) :
    lsum L (fun s => unit s i j) = if (i, j) ∈ L then 1 else 0 := by
  induction L with
  | nil => simp [lsum]
  | cons s L ih =>
    obtain ⟨h1, h2⟩ := List.nodup_cons.1 h
    rw [lsum_cons, ih h2]
    by_cases hs : s = (i, j)
    · subst hs
      rw [ite_eq_right h1, ite_eq_left (by simp)]; simp [unit]; try grind
    · have h3 : unit s i j = 0 := by
        unfold unit; rw [ite_eq_right]; rintro ⟨e1, e2⟩; exact hs (Prod.ext e1 e2)
      have h4 : ((i, j) ∈ s :: L) ↔ (i, j) ∈ L := by simp [Ne.symm hs]
      rw [h3]; simp only [h4]; grind

/-- Around a loop without repetition the current is one, forwards minus backwards. -/
theorem cycleFlow_eq {a : Fin n} {l : List (Fin n)} (h : (a :: l).Nodup) (i j : Fin n) :
    cycleFlow a l i j = (if (i, j) ∈ steps a (l ++ [a]) then 1 else 0)
      - (if (j, i) ∈ steps a (l ++ [a]) then 1 else 0) := by
  unfold cycleFlow loop
  rw [along_eq_lsum, lsum_sub, ← lsum_unit (steps_nodup h), ← lsum_unit (steps_nodup h)]
  congr 1
  exact lsum_congr fun s _ => unit_swap s.1 s.2 i j

theorem cost_cycleFlow (X : Grid n n) (hX : ∀ i j, X i j = -X j i) (a : Fin n) (l : List (Fin n)) :
    cost X (cycleFlow a l) = 2 * loop X a l := by
  have h : ∀ (l : List (Fin n)) (a : Fin n),
      cost X (fun i j => along (fun x y => unit (x, y) i j - unit (y, x) i j) a l) = 2 * along X a l := by
    intro l
    induction l with
    | nil =>
      intro a
      simp only [along]
      refine Eq.trans ((sum_congr fun i => (sum_congr fun j => ?_).trans sum_zero).trans sum_zero) ?_ <;> grind
    | cons b l ih =>
      intro a
      simp only [along]
      rw [cost_add, ih b, cost_sub, unit_cost, unit_cost]
      have := hX b a
      simp only; rw [this]; grind
  exact h _ a

theorem filter_length_lt {α : Type} {l : List α} {P Q : α → Bool} (h : ∀ x, Q x = true → P x = true)
    {x : α} (hx : x ∈ l) (h1 : P x = true) (h2 : Q x = false) :
    (l.filter Q).length < (l.filter P).length := by
  have hle : ∀ l : List α, (l.filter Q).length ≤ (l.filter P).length := by
    intro l
    induction l with
    | nil => exact Nat.le_refl _
    | cons a l ih =>
      have := h a
      by_cases hq : Q a = true
      · rw [List.filter_cons_of_pos hq, List.filter_cons_of_pos (this hq)]; simpa using ih
      · rw [List.filter_cons_of_neg hq]
        by_cases hp : P a = true
        · rw [List.filter_cons_of_pos hp]; simp; omega
        · rw [List.filter_cons_of_neg hp]; exact ih
  induction l with
  | nil => simp at hx
  | cons a l ih =>
    rcases List.mem_cons.1 hx with rfl | hx
    · rw [List.filter_cons_of_pos h1, List.filter_cons_of_neg (by simp [h2])]
      have := hle l; simp; omega
    · have h3 := ih hx
      by_cases hq : Q a = true
      · rw [List.filter_cons_of_pos hq, List.filter_cons_of_pos (h a hq)]; simpa using h3
      · rw [List.filter_cons_of_neg hq]
        by_cases hp : P a = true
        · rw [List.filter_cons_of_pos hp]; simp; omega
        · rw [List.filter_cons_of_neg hp]; exact h3

/-- Number of directed edges that carry positive current. -/
def busy (J : Grid n n) : Nat := ((pairs n n).filter fun s => decide (0 < J s.1 s.2)).length

/-- **Cycle decomposition.** A current that obeys Kirchhoff's law is a sum of positive amounts of directed simple
cycles, each running along the current. At most one cycle per busy edge is needed. -/
theorem cycle_decomposition (J : Grid n n) (ha : ∀ i j, J i j = -J j i) (hk : ∀ i, sum (J i) = 0) :
    ∃ L : List (Rat × Fin n × List (Fin n)), L.length ≤ busy J ∧
      (∀ k ∈ L, 0 < k.1 ∧ IsCycle (fun i j => 0 < J i j) k.2.1 k.2.2) ∧
      ∀ i j, J i j = lsum L fun k => k.1 * cycleFlow k.2.1 k.2.2 i j := by
  have main : ∀ (N : Nat) (J : Grid n n), busy J ≤ N → (∀ i j, J i j = -J j i) →
      (∀ i, sum (J i) = 0) → ∃ L : List (Rat × Fin n × List (Fin n)), L.length ≤ busy J ∧
      (∀ k ∈ L, 0 < k.1 ∧ IsCycle (fun i j => 0 < J i j) k.2.1 k.2.2) ∧
      ∀ i j, J i j = lsum L fun k => k.1 * cycleFlow k.2.1 k.2.2 i j := by
    intro N
    induction N with
    | zero =>
      intro J hN ha _
      have h0 : (pairs n n).filter (fun s => decide (0 < J s.1 s.2)) = [] :=
        List.length_eq_zero_iff.1 (Nat.le_zero.1 hN)
      have hno : ∀ i j, ¬ 0 < J i j := fun i j h => by
        have : (i, j) ∈ (pairs n n).filter fun s => decide (0 < J s.1 s.2) := by simp [mem_pairs, h]
        rw [h0] at this; exact absurd this (by simp)
      refine ⟨[], by simp, by simp, fun i j => ?_⟩
      have h1 := hno i j
      have h2 := hno j i
      have := ha i j
      rw [lsum_nil]; grind
    | succ N ih =>
      intro J hN ha hk
      by_cases h : ∃ i j, 0 < J i j
      · obtain ⟨i0, j0, h0⟩ := h
        obtain ⟨a, l, hl, hd⟩ := exists_loop (R := fun i j => 0 < J i j) (A := fun v => ∃ u, 0 < J v u)
          (by
            rintro v ⟨u, hu⟩
            apply Classical.byContradiction
            intro hno
            have h1 : ∀ j, 0 ≤ J v j := fun j => by
              apply Rat.not_lt.1
              intro hj
              have := ha v j
              exact hno ⟨j, ⟨v, by grind⟩, by grind⟩
            have := sum_eq_zero h1 (hk v) u
            grind) ⟨j0, h0⟩
        have hstep := isWalk_iff_steps.1 hl
        have hlen : 2 ≤ l.length := by
          match l, hl with
          | [], hl => have := hl.1; have := ha a a; grind
          | [b], hl => have h1 := hl.1; have h2 := hl.2.1; have := ha a b; grind
          | _ :: _ :: _, _ => simp
        obtain ⟨s, hs, hmin⟩ := exists_min _ (steps_ne_nil a a l) fun s => J s.1 s.2
        have hm := hstep s hs
        have hrev : ∀ i j, (i, j) ∈ steps a (l ++ [a]) → (j, i) ∉ steps a (l ++ [a]) := by
          intro i j h1 h2
          have h1 := hstep _ h1
          have h2 := hstep _ h2
          have := ha i j
          simp only at h1 h2; grind
        generalize hμ : J s.1 s.2 = μ at *
        let K : Grid n n := fun i j => J i j - μ * cycleFlow a l i j
        have hKs : K s.1 s.2 = 0 := by
          simp only [K]
          rw [cycleFlow_eq hd, ite_eq_left hs, ite_eq_right (hrev _ _ hs), hμ]; grind
        have hKle : ∀ i j, 0 < K i j → 0 < J i j := by
          intro i j hij
          by_cases h1 : (i, j) ∈ steps a (l ++ [a])
          · exact hstep _ h1
          · simp only [K] at hij
            rw [cycleFlow_eq hd, ite_eq_right h1] at hij
            by_cases h2 : (j, i) ∈ steps a (l ++ [a])
            · rw [ite_eq_left h2] at hij
              have := hmin _ h2
              have := ha i j
              grind
            · rw [ite_eq_right h2] at hij; grind
        have hbusy : busy K < busy J :=
          filter_length_lt (fun x hx => by simp only [decide_eq_true_eq] at hx ⊢; exact hKle _ _ hx)
            (mem_pairs s) (by simp [hμ, hm]) (by simp [hKs])
        obtain ⟨L, h1, h2, h3⟩ := ih K (by omega)
          (fun i j => by
            have := ha i j
            have := cycleFlow_anti a l i j
            simp only [K]; grind)
          (fun i => by
            show sum (fun j => J i j - μ * cycleFlow a l i j) = 0
            rw [sum_sub, mul_sum, hk i, cycleFlow_kirchhoff]; grind)
        refine ⟨(μ, a, l) :: L, by simp only [List.length_cons]; omega, fun k hk => ?_, fun i j => ?_⟩
        · rcases List.mem_cons.1 hk with rfl | hk
          · exact ⟨hm, hl, hd, hlen⟩
          · obtain ⟨h4, h5, h6⟩ := h2 k hk
            exact ⟨h4, h5.mono hKle, h6⟩
        · rw [lsum_cons, ← h3]; simp only [K]; grind
      · exact ⟨[], by simp, by simp, fun i j => by
          have h1 : ¬ 0 < J i j := fun h' => h ⟨i, j, h'⟩
          have h2 : ¬ 0 < J j i := fun h' => h ⟨j, i, h'⟩
          have := ha i j
          rw [lsum_nil]; grind⟩
  exact main _ J (Nat.le_refl _) ha hk

/-- **Forces add up over cycles (Schnakenberg).** For any antisymmetric force the total power of a decomposed current
is the sum of amount times force around each cycle. -/
theorem power_by_cycles {J X : Grid n n} (hJ : ∀ i j, J i j = -J j i) (hX : ∀ i j, X i j = -X j i)
    {L : List (Rat × Fin n × List (Fin n))}
    (h : ∀ i j, J i j = lsum L fun k => k.1 * cycleFlow k.2.1 k.2.2 i j) :
    upper (fun i j => J i j * X i j) = lsum L fun k => k.1 * loop X k.2.1 k.2.2 := by
  have h1 := sum_eq_two_upper (g := fun i j => J i j * X i j) (fun i j => by have := hJ i j; have := hX i j; grind)
    (fun i => by have := hX i i; have : X i i = 0 := by grind
                 rw [this]; grind)
  have h2 : ∀ L : List (Rat × Fin n × List (Fin n)),
      sum (fun i => sum fun j => (lsum L fun k => k.1 * cycleFlow k.2.1 k.2.2 i j) * X i j) =
        2 * lsum L fun k => k.1 * loop X k.2.1 k.2.2 := by
    intro L
    induction L with
    | nil =>
      simp only [lsum_nil]
      refine Eq.trans ((sum_congr fun i => (sum_congr fun j => ?_).trans sum_zero).trans sum_zero) ?_ <;> grind
    | cons k L ih =>
      have h3 := cost_cycleFlow X hX k.2.1 k.2.2
      simp only [lsum_cons]
      rw [show (sum fun i => sum fun j => (k.1 * cycleFlow k.2.1 k.2.2 i j +
          lsum L fun k => k.1 * cycleFlow k.2.1 k.2.2 i j) * X i j) =
          k.1 * cost X (cycleFlow k.2.1 k.2.2) +
          sum fun i => sum fun j => (lsum L fun k => k.1 * cycleFlow k.2.1 k.2.2 i j) * X i j by
        unfold cost
        rw [← mul_sum, ← sum_add]
        refine sum_congr fun i => ?_
        rw [← mul_sum, ← sum_add]
        exact sum_congr fun j => by grind, ih, h3]
      grind
  have h3 := h2 L
  rw [show (fun i => sum fun j => (lsum L fun k => k.1 * cycleFlow k.2.1 k.2.2 i j) * X i j) =
    fun i => sum fun j => J i j * X i j from by funext i; exact sum_congr fun j => by rw [← h i j]] at h3
  grind

/-- The algebraic force on an edge, `2 J / A`. -/
def force (w : Grid n n) (p : Vec n) (i j : Fin n) : Rat := 2 * current w p i j / traffic w p i j

/-- **Dissipation lives on cycles.** In a steady state it is a sum over directed cycles of amount times force. -/
theorem dissipation_by_cycles {w : Grid n n} {p : Vec n} (hs : Stationary w p) :
    ∃ L : List (Rat × Fin n × List (Fin n)),
      (∀ k ∈ L, 0 < k.1 ∧ IsCycle (fun i j => 0 < current w p i j) k.2.1 k.2.2) ∧
      dissipation w p = lsum L fun k => k.1 * loop (force w p) k.2.1 k.2.2 := by
  obtain ⟨L, -, h1, h2⟩ := cycle_decomposition (current w p) (current_anti w p) (stationary_iff_kirchhoff.1 hs)
  refine ⟨L, h1, ?_⟩
  have hf : ∀ i j, force w p i j = -force w p j i := fun i j => by
    unfold force
    rw [current_anti w p i j, show traffic w p i j = traffic w p j i by unfold traffic; grind]; grind
  rw [← power_by_cycles (current_anti w p) hf h2]
  exact upper_congr fun i j _ => by unfold edgeLoss force; grind

/-! ### Networks without cycles -/

/-- **On a forest nothing circulates:** a current that obeys Kirchhoff's law on a graph without cycles is zero. -/
theorem forest_no_current {E : Fin n → Fin n → Prop} (hE : Acyclic E) {J : Grid n n}
    (ha : ∀ i j, J i j = -J j i) (hk : ∀ i, sum (J i) = 0) (hJ : ∀ i j, 0 < J i j → E i j) (i j : Fin n) :
    J i j = 0 := by
  obtain ⟨L, -, h1, h2⟩ := cycle_decomposition J ha hk
  match L, h1, h2 with
  | [], _, h2 => rw [h2 i j, lsum_nil]
  | k :: L, h1, _ =>
    have := (h1 k (by simp)).2
    exact absurd ⟨this.1.mono hJ, this.2⟩ (hE k.2.1 k.2.2)

/-- **A steady state on a forest is balanced**, whatever the rates. -/
theorem forest_steady_balanced {w : Grid n n} (hw : IsRates w) (hf : Acyclic (Link w)) {p : Vec n}
    (hp : ∀ i, 0 < p i) (hs : Stationary w p) : Balanced w p := by
  refine balanced_iff_current.2 (forest_no_current hf (current_anti w p) (stationary_iff_kirchhoff.1 hs) ?_)
  intro i j h
  apply Rat.not_le.1
  intro h1
  have e : w i j = 0 := Rat.le_antisymm h1 (hw.nonneg i j)
  have := Rat.mul_nonneg (Rat.le_of_lt (hp j)) (hw.nonneg j i)
  unfold current at h; rw [e] at h; grind

end Decomposition

/-- **Cycles are the only obstruction.** Every choice of positive rates on a graph can be balanced iff the graph
has no cycle. -/
theorem always_balanced_iff_acyclic {V : Type} {E : V → V → Prop} (hE : ∀ a b, E a b → E b a) :
    (∀ w : V → V → Rat, (∀ a b, E a b → 0 < w a b) →
      ∃ p : V → Rat, (∀ a, 0 < p a) ∧ ∀ a b, E a b → p a * w a b = p b * w b a) ↔ Acyclic E := by
  classical
  constructor
  · intro h a l hc
    obtain ⟨hl, hd, hlen⟩ := hc
    match l, hl, hd, hlen with
    | b :: c :: l, hl, hd, _ =>
      -- double the rate of one step of the cycle
      let w : V → V → Rat := fun x y => if x = a ∧ y = b then 2 else 1
      obtain ⟨p, hp, hb⟩ := h w fun x y _ => by simp only [w]; split <;> decide
      have h1 := (balance_iff_cycles (w := w) hE fun x y _ => by simp only [w]; split <;> decide).1
        ⟨p, hp, hb⟩ a (b :: c :: l) ⟨hl, hd, by simp⟩
      have hone : ∀ (f : V → V → Rat) (l : List V) (x : V), (∀ s ∈ steps x l, f s.1 s.2 = 1) →
          product f x l = 1 := by
        intro f l
        induction l with
        | nil => intro x _; rfl
        | cons y l ih =>
          intro x hs
          simp only [steps, List.mem_cons, forall_eq_or_imp] at hs
          simp only [product]; rw [hs.1, ih y hs.2]; grind
      have hab : a ≠ b := fun e => by subst e; simp at hd
      have hfst : ∀ s ∈ steps b ((c :: l) ++ [a]), s.1 ≠ a := by
        intro s hs e
        have h2 : s.1 ∈ (steps b ((c :: l) ++ [a])).map Prod.fst := List.mem_map.2 ⟨s, hs, rfl⟩
        rw [steps_fst, e] at h2
        exact (List.nodup_cons.1 hd).1 h2
      have hback : ∀ (l : List V) (x : V), a ∉ l → b ∉ l → (x = b → l ≠ []) →
          ∀ s ∈ steps x (l ++ [a]), ¬ (s.2 = a ∧ s.1 = b) := by
        intro l
        induction l with
        | nil =>
          intro x _ _ hx s hs
          simp only [List.nil_append, steps, List.mem_singleton] at hs
          subst hs; rintro ⟨-, e⟩; exact hx e rfl
        | cons y l ih =>
          intro x ha hb _ s hs
          simp only [List.cons_append, steps, List.mem_cons] at hs
          simp only [List.mem_cons, not_or] at ha hb
          rcases hs with rfl | hs
          · rintro ⟨e, -⟩; exact ha.1 e.symm
          · exact ih y ha.2 hb.2 (fun e => absurd e.symm hb.1) s hs
      have e1 : product w a (b :: c :: l ++ [a]) = 2 := by
        show w a b * product w b ((c :: l) ++ [a]) = 2
        rw [hone w _ b fun s hs => by simp only [w]; rw [ite_eq_right fun h => hfst s hs h.1]]
        simp only [w]; simp; try grind
      have e2 : product (fun x y => w y x) a (b :: c :: l ++ [a]) = 1 := by
        refine hone _ _ a fun s hs => ?_
        have h3 : s ∈ (a, b) :: steps b ((c :: l) ++ [a]) := hs
        simp only [w]
        rcases List.mem_cons.1 h3 with rfl | h3
        · rw [ite_eq_right fun h => hab h.1.symm]
        · have hd1 := (List.nodup_cons.1 hd).1
          have hd2 := (List.nodup_cons.1 (List.nodup_cons.1 hd).2).1
          have := hback (c :: l) b (fun h => hd1 (List.mem_cons_of_mem _ h)) hd2 (fun _ => by simp) s h3
          rw [ite_eq_right this]
      rw [e1, e2] at h1
      exact absurd h1 (by decide)
  · intro h w hw
    exact (balance_iff_cycles hE hw).2 fun a l hc => absurd hc (h a l)

end EqTransport
