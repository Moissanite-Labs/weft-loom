import Transfer.Source.Potential
import Transfer.Source.Transport
/-
Jump rates on finitely many states: detailed balance, the cycle criterion, existence and uniqueness of the
steady state.
-/
namespace EqTransport

section Rates
variable {n : Nat}

/-- Jump rates: nonnegative, and every possible jump can be undone. -/
structure IsRates (w : Grid n n) : Prop where
  nonneg : ∀ i j, 0 ≤ w i j
  undo : ∀ i j, 0 < w i j → 0 < w j i

/-- States joined by a jump. -/
abbrev Link (w : Grid n n) (i j : Fin n) : Prop := 0 < w i j

/-- **Detailed balance:** the flow on every edge equals the flow back. -/
def Balanced (w : Grid n n) (p : Vec n) : Prop := ∀ i j, p i * w i j = p j * w j i

/-- Net current from `i` to `j`. -/
def current (w : Grid n n) (p : Vec n) (i j : Fin n) : Rat := p i * w i j - p j * w j i

/-- Total number of jumps on an edge per unit of time, both directions. -/
def traffic (w : Grid n n) (p : Vec n) (i j : Fin n) : Rat := p i * w i j + p j * w j i

/-- Steady state: what enters a state per unit of time also leaves it. -/
def Stationary (w : Grid n n) (p : Vec n) : Prop :=
  ∀ i, sum (fun j => p j * w j i) = p i * sum (w i)

theorem current_anti (w : Grid n n) (p : Vec n) (i j : Fin n) : current w p i j = -current w p j i := by
  unfold current; grind

/-- **Kirchhoff's law.** A state is steady iff the currents out of every state add up to zero. -/
theorem stationary_iff_kirchhoff {w : Grid n n} {p : Vec n} :
    Stationary w p ↔ ∀ i, sum (current w p i) = 0 := by
  have h : ∀ i, sum (current w p i) = p i * sum (w i) - sum fun j => p j * w j i := fun i => by
    rw [← mul_sum, ← sum_sub]; rfl
  exact ⟨fun hs i => by rw [h, hs i]; grind, fun hs i => by have := hs i; rw [h] at this; grind⟩

theorem balanced_iff_current {w : Grid n n} {p : Vec n} : Balanced w p ↔ ∀ i j, current w p i j = 0 :=
  ⟨fun h i j => by unfold current; rw [h i j]; grind,
   fun h i j => by have := h i j; unfold current at this; grind⟩

theorem Balanced.stationary {w : Grid n n} {p : Vec n} (h : Balanced w p) : Stationary w p := by
  rw [stationary_iff_kirchhoff]; intro i
  exact (sum_congr fun j => balanced_iff_current.1 h i j).trans sum_zero

theorem balanced_iff_links {w : Grid n n} (hw : IsRates w) {p : Vec n} :
    Balanced w p ↔ ∀ i j, Link w i j → p i * w i j = p j * w j i := by
  refine ⟨fun h i j _ => h i j, fun h i j => ?_⟩
  by_cases h1 : 0 < w i j
  · exact h i j h1
  · have h2 : ¬ 0 < w j i := fun h2 => h1 (hw.undo j i h2)
    have := hw.nonneg i j
    have := hw.nonneg j i
    have e1 : w i j = 0 := by grind
    have e2 : w j i = 0 := by grind
    rw [e1, e2]; grind

/-- Product of the rates around the loop from `a` through `l`. -/
def forward (w : Grid n n) (a : Fin n) (l : List (Fin n)) : Rat := product w a (l ++ [a])

/-- The same loop, every jump reversed. -/
def backward (w : Grid n n) (a : Fin n) (l : List (Fin n)) : Rat := product (fun x y => w y x) a (l ++ [a])

/-- **The cycle criterion (Kolmogorov).** Some positive weight balances the rates iff the product of the rates
is the same both ways around every simple cycle. -/
theorem kolmogorov {w : Grid n n} (hw : IsRates w) :
    (∃ p : Vec n, (∀ i, 0 < p i) ∧ Balanced w p) ↔
      ∀ a l, IsCycle (Link w) a l → forward w a l = backward w a l := by
  refine Iff.trans ?_ (balance_iff_cycles hw.undo fun a b h => h)
  exact ⟨fun ⟨p, h, hb⟩ => ⟨p, h, (balanced_iff_links hw).1 hb⟩,
    fun ⟨p, h, hb⟩ => ⟨p, h, (balanced_iff_links hw).2 hb⟩⟩

/-- One loop with different products excludes balance, whether or not it is simple. -/
theorem no_balance_of_loop {w : Grid n n} {a : Fin n} {l : List (Fin n)}
    (hl : IsLoop (Link w) a l) (h : forward w a l ≠ backward w a l) (p : Vec n) (hp : ∀ i, 0 < p i) :
    ¬ Balanced w p := by
  intro hb
  have key : ∀ (l : List (Fin n)) (a b : Fin n), IsWalk (Link w) a (l ++ [b]) →
      p a * product w a (l ++ [b]) = p b * product (fun x y => w y x) a (l ++ [b]) := by
    intro l
    induction l with
    | nil => intro a b _; simp only [List.nil_append, product]; have := hb a b; grind
    | cons c l ih =>
      intro a b h
      have h1 := ih c b h.2
      have h2 := hb a c
      simp only [List.cons_append, product]
      generalize product w c (l ++ [b]) = P at *
      generalize product (fun x y => w y x) c (l ++ [b]) = Q at *
      have : p a * (w a c * P) = w c a * (p c * P) := by grind
      rw [this, h1]; grind
  have h1 := key l a a hl
  have h2 := hp a
  apply h
  unfold forward backward
  refine Rat.le_antisymm (Rat.le_of_mul_le_mul_left ?_ h2) (Rat.le_of_mul_le_mul_left ?_ h2) <;>
    rw [h1] <;> exact Rat.le_refl

/-! ### The steady state -/

/-- **At most one steady state**, up to a factor. -/
theorem stationary_unique {w : Grid n n} (hw : IsRates w) (hc : Connected (Link w)) {p q : Vec n}
    (hp : ∀ i, 0 < p i) (hs : Stationary w p) (hq : Stationary w q) : ∃ c, ∀ i, q i = c * p i := by
  by_cases hn : 0 < n
  · obtain ⟨m, -, hm⟩ := exists_max _ (finRange_ne_nil hn) fun i => q i / p i
    refine ⟨q m / p m, fun i => ?_⟩
    have hle : ∀ j, 0 ≤ q m / p m * p j - q j := fun j => by
      have h1 := hm j (List.mem_finRange j)
      rw [div_le_iff (hp j)] at h1; grind
    have hcm : q m = q m / p m * p m := (div_mul_self (hp m)).symm
    generalize q m / p m = c at *
    have hS : ∀ i j, q i = c * p i → Link w i j → q j = c * p j := by
      intro i j hi hij
      have h0 : sum (fun k => (c * p k - q k) * w k i) = 0 := by
        rw [show (fun k => (c * p k - q k) * w k i) = fun k => c * (p k * w k i) - q k * w k i from by
          funext k; grind, sum_sub, mul_sum, hs i, hq i, hi]; grind
      have h1 := sum_eq_zero (fun k => Rat.mul_nonneg (hle k) (hw.nonneg k i)) h0 j
      have h2 := hw.undo i j hij
      rcases Rat.mul_eq_zero.1 h1 with h3 | h3 <;> grind
    exact hc.closed (S := fun i => q i = c * p i) hS (a := m) hcm i
  · exact ⟨0, fun i => absurd i.pos hn⟩

/-- **The steady state decides.** In a connected network the balance test on the steady state and the cycle
test on the rates agree. -/
theorem steady_balanced_iff_cycles {w : Grid n n} (hw : IsRates w) (hc : Connected (Link w)) {p : Vec n}
    (hp : ∀ i, 0 < p i) (hs : Stationary w p) :
    Balanced w p ↔ ∀ a l, IsCycle (Link w) a l → forward w a l = backward w a l := by
  rw [← kolmogorov hw]
  refine ⟨fun h => ⟨p, hp, h⟩, fun ⟨q, hq, hb⟩ => ?_⟩
  obtain ⟨c, h⟩ := stationary_unique hw hc hq hb.stationary hs
  intro i j
  rw [h i, h j]
  have := hb i j
  have e : c * q i * w i j = c * (q i * w i j) := by grind
  rw [e, this]; grind

end Rates

/-- **A steady state exists** and is made of positive fractions, for every connected network. One state at a time
is removed, and jumps through it are added to the remaining rates. -/
theorem exists_stationary : ∀ {n : Nat} {w : Grid n n}, IsRates w → Connected (Link w) →
    ∃ p : Vec n, (∀ i, 0 < p i) ∧ Stationary w p := by
  intro n
  induction n with
  | zero => intro w _ _; exact ⟨fun i => i.elim0, fun i => i.elim0, fun i => i.elim0⟩
  | succ n ih =>
    intro w hw hc
    by_cases hz : n = 0
    · subst hz
      refine ⟨fun _ => 1, fun _ => (by decide : (0 : Rat) < 1), fun i => ?_⟩
      have : i = 0 := by omega
      subst this
      show 1 * w 0 0 + 0 = 1 * (w 0 0 + 0)
      grind
    · -- total rate out of the state that is removed
      let W := sum fun j : Fin n => w 0 j.succ
      have h0 : ∀ j : Fin n, 0 ≤ w 0 j.succ := fun j => hw.nonneg _ _
      have hW : 0 < W := by
        apply Rat.not_le.1
        intro hle
        have h1 := sum_eq_zero h0 (Rat.le_antisymm hle (sum_nonneg h0))
        have h2 := hc.closed (S := fun i => i = 0) (fun i j hi hij => by
          subst hi
          rcases Fin.eq_zero_or_eq_succ j with h | ⟨k, rfl⟩
          · exact h
          · unfold Link at hij; rw [h1 k] at hij; exact absurd hij (by decide)) (a := 0) rfl
          (Fin.succ ⟨0, by omega⟩)
        exact absurd h2 (Fin.succ_ne_zero _)
      let v : Grid n n := fun i j => w i.succ j.succ + w i.succ 0 * w 0 j.succ / W
      have hv0 : ∀ i j : Fin n, 0 ≤ w i.succ 0 * w 0 j.succ / W := fun i j =>
        div_nonneg (Rat.mul_nonneg (hw.nonneg _ _) (hw.nonneg _ _)) hW
      have hmix : ∀ i j : Fin n, 0 < w i.succ 0 → 0 < w 0 j.succ → 0 < v i j := fun i j h1 h2 => by
        have := div_pos (Rat.mul_pos h1 h2) hW
        have := hw.nonneg i.succ j.succ
        simp only [v]; grind
      have hdir : ∀ i j : Fin n, 0 < w i.succ j.succ → 0 < v i j := fun i j h => by
        have := hv0 i j; simp only [v]; grind
      have hv : IsRates v := by
        refine ⟨fun i j => ?_, fun i j h => ?_⟩
        · have := hv0 i j; have := hw.nonneg i.succ j.succ; simp only [v]; grind
        · by_cases h1 : 0 < w i.succ j.succ
          · exact hdir j i (hw.undo _ _ h1)
          · have e1 : w i.succ j.succ = 0 := by have := hw.nonneg i.succ j.succ; grind
            simp only [v] at h
            rw [e1] at h
            have a1 := hw.nonneg i.succ 0
            have a2 := hw.nonneg 0 j.succ
            by_cases e2 : w i.succ 0 = 0
            · rw [e2] at h; grind
            · by_cases e3 : w 0 j.succ = 0
              · rw [e3] at h; grind
              · exact hmix j i (hw.undo _ _ (by grind)) (hw.undo _ _ (by grind))
      have hvc : Connected (Link v) := by
        intro a b
        -- everything reachable from `a`; the removed state counts when a neighbour is reachable
        let R : Fin n → Prop := fun x => a = x ∨ ∃ l, IsWalk (Link v) a (l ++ [x])
        have hR : ∀ x y, R x → Link v x y → R y := by
          rintro x y (rfl | ⟨l, hl⟩) hxy
          · exact .inr ⟨[], hxy, trivial⟩
          · refine .inr ⟨l ++ [x], ?_⟩
            rw [List.append_assoc, List.singleton_append, isWalk_append]; exact ⟨hl, hxy, trivial⟩
        have := hc.closed (S := fun x => (∀ i : Fin n, x = i.succ → R i) ∧
            (x = 0 → ∃ i : Fin n, R i ∧ 0 < w i.succ 0))
          (by
            intro x y ⟨h1, h2⟩ hxy
            refine ⟨?_, ?_⟩
            · rintro j rfl
              rcases Fin.eq_zero_or_eq_succ x with rfl | ⟨i, rfl⟩
              · obtain ⟨i, hi, h3⟩ := h2 rfl
                exact hR i j hi (hmix i j h3 hxy)
              · exact hR i j (h1 i rfl) (hdir i j hxy)
            · rintro rfl
              rcases Fin.eq_zero_or_eq_succ x with rfl | ⟨i, rfl⟩
              · exact h2 rfl
              · exact ⟨i, h1 i rfl, hxy⟩)
          (a := a.succ) ⟨fun i h => .inl (Fin.succ_inj.1 h), fun h => absurd h (Fin.succ_ne_zero a)⟩ b.succ
        exact this.1 b rfl
      obtain ⟨q, hq, hs⟩ := ih hv hvc
      let q0 := sum (fun i => q i * w i.succ 0) / W
      have hq0 : 0 < q0 := by
        apply div_pos _ hW
        -- the removed state has a neighbour
        obtain ⟨j, hj⟩ := exists_pos_of_sum_pos hW
        exact sum_pos (fun i => Rat.mul_nonneg (Rat.le_of_lt (hq i)) (hw.nonneg _ _)) j
          (Rat.mul_pos (hq j) (hw.undo _ _ hj))
      have hq1 : q0 * W = sum fun i => q i * w i.succ 0 := div_mul_self hW
      refine ⟨fun i => Fin.cases q0 q i, fun i => ?_, fun i => ?_⟩
      · rcases Fin.eq_zero_or_eq_succ i with rfl | ⟨k, rfl⟩
        · exact hq0
        · exact hq k
      · rcases Fin.eq_zero_or_eq_succ i with rfl | ⟨k, rfl⟩
        · show q0 * w 0 0 + sum (fun j => q j * w j.succ 0) = q0 * (w 0 0 + W)
          rw [← hq1]; grind
        · show q0 * w 0 k.succ + sum (fun j => q j * w j.succ k.succ) =
            q k * (w k.succ 0 + sum fun j => w k.succ j.succ)
          have h1 := hs k
          have e1 : sum (fun j => q j * v j k) = sum (fun j => q j * w j.succ k.succ) + q0 * w 0 k.succ := by
            rw [show (fun j => q j * v j k) = fun j => q j * w j.succ k.succ +
              w 0 k.succ / W * (q j * w j.succ 0) from by funext j; simp only [v]; grind, sum_add, mul_sum, ← hq1]
            grind
          have e2 : sum (v k) = sum (fun j => w k.succ j.succ) + w k.succ 0 := by
            rw [show v k = fun j => w k.succ j.succ + w k.succ 0 / W * w 0 j.succ from by
              funext j; simp only [v]; grind, sum_add, mul_sum]
            have : w k.succ 0 / W * W = w k.succ 0 := div_mul_self hW
            show _ + w k.succ 0 / W * W = _
            rw [this]
          rw [e1, e2] at h1; grind

end EqTransport
