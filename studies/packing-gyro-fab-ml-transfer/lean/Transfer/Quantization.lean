import PackingGyroFab.Kissing
import PackingGyroFab.Bearing

namespace Transfer.Quantization
open PackingGyroFab
open Lean.Grind
variable {n : Nat} {G : Gram n} {m : Int} {S : List (List Int)}

/-- The decoder can test a code by checking linear inequalities on the residual. -/
theorem residual_test (p : Fin n → Rat) (v : Vec n) :
    form G p ≤ form G (fun i => p i - v.rat i) ↔
    inner G p v.rat + inner G v.rat p ≤ (formZ G v : Rat) := by
  rw [form_sub G p v.rat, form_rat]
  grind

/-- Only competitors of squared length at most four times the residual matter. -/
theorem finite_decoder (h : Shortest G m S) (p : Fin n → Rat)
    (tested : ∀ v : Vec n, (formZ G v : Rat) ≤ 4*form G p →
      inner G p v.rat + inner G v.rat p ≤ (formZ G v : Rat)) (v : Vec n) :
    form G p ≤ form G (fun i => p i - v i) := by
  by_cases hv : (formZ G v : Rat) ≤ 4*form G p
  · exact (residual_test p v).mpr (tested v hv)
  have key := parallelogram G p (fun i => p i - v.rat i)
  have eq : (fun i => p i - (p i - v.rat i)) = v.rat := by funext i; grind
  rw [eq, form_rat] at key
  have := h.semidefinite (fun i => p i + (p i - v.rat i))
  change form G p ≤ form G (fun i => p i - v.rat i)
  grind

/-- The boundary itself is excluded from the open decoding ball. -/
theorem strict_decode (h : Shortest G m S) (hn : ∃ x : Vec n, List.ofFn x ∈ S)
    (p : Fin n → Rat) (hp : 4*form G p < m) (v : Vec n) (hv : ∃ i, v i ≠ 0) :
    form G p < form G (fun i => p i - v i) := by
  have sep := (balls_disjoint_iff h ((m : Rat)/4) hn).mpr (by grind) v hv p
  grind

/-- Gains in the powered guard threshold after normalising to equal cell volume. -/
def guard {d : Nat} (g : Gram d) (s : Int) := 4^d * densitySq g s

theorem guard_gains :
    guard a2 2 = 4/3 ∧ guard fcc 2 = 2 ∧ guard bcc 3 = 27/16 ∧
    guard fcc 2 / guard bcc 3 = 32/27 ∧ guard d4 2 = 4 := by
  unfold guard
  have a := hexagonal_over_square
  have b := fcc_over_cubic
  have c := bcc_over_cubic
  have d := d4_over_cubic
  rw [show densitySq z2 1 = 1/16 by decide +kernel] at a
  rw [show densitySq z3 1 = 1/64 by decide +kernel] at b c
  rw [show densitySq z4 1 = 1/256 by decide +kernel] at d
  refine ⟨by grind, by grind, by grind, by decide +kernel, by grind⟩

theorem six_contact_probe :
    looseVectors.length < bccVectors.length ∧ guard bcc 3 < 17/10 ∧ 17/10 ≤ guard loose 20 := by
  obtain ⟨l,b,_⟩ := contacts_do_not_order_density.1
  exact ⟨by omega, by decide +kernel, by decide +kernel⟩

/-- Pairwise separated codes at minimum distance from zero have at most six entries. -/
theorem planar_neighbours {d m : Rat} (hd : 0 ≤ d) (hm : 0 < m)
    (l : List (Rat × Rat)) (hl : l.Nodup) (h : ∀ u ∈ l, dot d u u = m)
    (sep : ∀ u ∈ l, ∀ v ∈ l, u ≠ v →
      m ≤ (u.1-v.1)*(u.1-v.1) + d*((u.2-v.2)*(u.2-v.2))) : l.length ≤ 6 := by
  apply planar_kissing hd hm l hl h
  intro u hu v hv ne
  have e := sep u hu v hv ne
  have a := h u hu
  have b := h v hv
  unfold dot at *
  grind

theorem midpoint_loss {R : Rat} {p q : Rat × Rat}
    (hp : p.1*p.1 + p.2*p.2 = R*R) (hq : q.1*q.1 + q.2*q.2 = R*R) :
    R*R - (((p.1+q.1)/2)^2 + ((p.2+q.2)/2)^2) = dist2 p q / 4 := by
  have := chord_point hp hq (1/2)
  grind

/-- A uniform error budget smaller than this floor is infeasible. -/
theorem table_budget {K : Type} [Field K] [LE K] [LT K] [Std.LawfulOrderLT K]
    [Std.IsLinearOrder K] [OrderedRing K] {R : K} (hr : 0 < R)
    (s : Nat → K) (h0 : 0 < s 0) (h1 : ∀ j, 0 ≤ s j ∧ s j ≤ R)
    (recurrence : ∀ j, s (j+1)*(2*R-s (j+1)) = R*s j/2)
    (k : Nat) (budget : K) (hb : 4^k * budget < s 0) : budget < s k := by
  have := (never_round hr s h0 h1 recurrence k).2
  have p : (0 : K) ≤ 4^k := by
    clear this hb
    induction k with
    | zero => rw [Semiring.pow_zero]; exact Std.le_of_lt OrderedRing.zero_lt_one
    | succ k ih =>
      rw [Semiring.pow_succ]
      exact OrderedRing.mul_nonneg ih (by have := OrderedRing.zero_lt_one (R := K); grind)
  rcases Std.le_total (a := s k) (b := budget) with e|e
  · have := OrderedRing.mul_nonneg p (b := budget-s k) (by grind)
    grind
  · grind

end Transfer.Quantization
