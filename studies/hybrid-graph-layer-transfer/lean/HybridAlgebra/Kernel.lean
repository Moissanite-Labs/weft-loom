import HybridAlgebra.Sum
/-
Exact stochastic matrices, laws, total variation and readouts.
-/
namespace HybridAlgebra

section
variable {α β γ : Type} [Enum α] [Enum β] [Enum γ]

/-- A stochastic matrix with rational entries. -/
structure Stochastic (P : α → β → Rat) : Prop where
  nonneg : ∀ a b, 0 ≤ P a b
  row : ∀ a, sum (P a) = 1

/-- A probability distribution with rational weights. -/
structure IsDist (μ : α → Rat) : Prop where
  nonneg : ∀ a, 0 ≤ μ a
  total : sum μ = 1

/-- One step of a law through a matrix: `μ P`. -/
def push (μ : α → Rat) (P : α → β → Rat) : β → Rat := fun b => sum fun a => μ a * P a b

/-- Matrix product. -/
def comp (P : α → β → Rat) (Q : β → γ → Rat) : α → γ → Rat := fun a => push (P a) Q

/-- Point mass, also the identity matrix. -/
def dirac [DecidableEq α] (a : α) : α → Rat := fun b => if a = b then 1 else 0

/-- The matrix of a deterministic map. -/
def det [DecidableEq β] (f : α → β) : α → β → Rat := fun a => dirac (f a)

/-- The law after `L` steps of one fixed matrix. -/
def run (P : α → α → Rat) (μ : α → Rat) : Nat → α → Rat
  | 0 => μ
  | L + 1 => push (run P μ L) P

/-- Matrix power. -/
def mpow [DecidableEq α] (P : α → α → Rat) (L : Nat) : α → α → Rat := fun a => run P (dirac a) L

/-- `ℓ₁` norm. -/
def norm1 (f : α → Rat) : Rat := sum fun a => (f a).abs

/-- Total variation distance: half the `ℓ₁` distance. -/
def tv (μ ν : α → Rat) : Rat := 1 / 2 * norm1 fun a => μ a - ν a

/-! ### Basic facts -/

theorem norm1_nonneg (f : α → Rat) : 0 ≤ norm1 f := sum_nonneg fun _ => Rat.abs_nonneg

theorem norm1_eq_zero {f : α → Rat} (h : norm1 f = 0) (a : α) : f a = 0 := by
  have := (sum_eq_zero_iff fun _ => Rat.abs_nonneg).1 h a
  simp only [Rat.abs] at this
  grind

theorem tv_nonneg (μ ν : α → Rat) : 0 ≤ tv μ ν := by
  have := norm1_nonneg fun a => μ a - ν a
  unfold tv; grind

omit [Enum β] in
theorem push_sub (μ ν : α → Rat) (P : α → β → Rat) (b : β) :
    push μ P b - push ν P b = push (fun a => μ a - ν a) P b := by
  unfold push
  rw [← sum_sub]
  exact sum_congr fun a => by grind

omit [Enum β] in
theorem push_congr {μ ν : α → Rat} (h : ∀ a, μ a = ν a) (P : α → β → Rat) : push μ P = push ν P := by
  rw [show μ = ν from funext h]

omit [Enum γ] in
theorem push_assoc (μ : α → Rat) (P : α → β → Rat) (Q : β → γ → Rat) :
    push (push μ P) Q = push μ (comp P Q) := by
  funext c
  show sum (fun b => sum (fun a => μ a * P a b) * Q b c) = sum fun a => μ a * sum fun b => P a b * Q b c
  have h1 : ∀ b, sum (fun a => μ a * P a b) * Q b c = sum fun a => μ a * P a b * Q b c :=
    fun b => (sum_mul _ _).symm
  rw [sum_congr h1, sum_comm]
  exact sum_congr fun a => by
    rw [← mul_sum]; exact sum_congr fun b => Rat.mul_assoc _ _ _

omit [Enum β] in
theorem push_dirac [DecidableEq α] (a : α) (P : α → β → Rat) : push (dirac a) P = P a := by
  funext b
  refine Eq.trans (sum_congr fun c => ?_) (sum_ite_eq a fun c => P c b)
  unfold dirac; split <;> simp

theorem push_id [DecidableEq α] (μ : α → Rat) : push μ dirac = μ := by
  funext b
  refine Eq.trans (sum_congr fun c => ?_) (sum_ite_eq b fun c => μ c)
  unfold dirac
  by_cases h : c = b
  · simp [h]
  · simp [h, Ne.symm h]

theorem sum_push {P : α → β → Rat} (hP : Stochastic P) (μ : α → Rat) : sum (push μ P) = sum μ := by
  unfold push
  rw [sum_comm]
  exact sum_congr fun a => by
    rw [mul_sum, show sum (fun b => P a b) = 1 from hP.row a, Rat.mul_one]

theorem IsDist.push {μ : α → Rat} {P : α → β → Rat} (hμ : IsDist μ) (hP : Stochastic P) :
    IsDist (push μ P) :=
  ⟨fun b => sum_nonneg fun a => Rat.mul_nonneg (hμ.nonneg a) (hP.nonneg a b),
   (sum_push hP μ).trans hμ.total⟩

theorem IsDist.dirac [DecidableEq α] (a : α) : IsDist (dirac a) where
  nonneg b := by unfold HybridAlgebra.dirac; split <;> decide
  total := sum_ite_eq a fun _ => 1

omit [Enum α] in
theorem IsDist.row {P : α → β → Rat} (hP : Stochastic P) (a : α) : IsDist (P a) :=
  ⟨hP.nonneg a, hP.row a⟩

omit [Enum α] in
theorem Stochastic.det [DecidableEq β] (f : α → β) : Stochastic (det f) :=
  ⟨fun a => (IsDist.dirac (f a)).nonneg, fun a => (IsDist.dirac (f a)).total⟩

omit [Enum α] in
theorem Stochastic.comp {P : α → β → Rat} {Q : β → γ → Rat} (hP : Stochastic P) (hQ : Stochastic Q) :
    Stochastic (comp P Q) :=
  ⟨fun a => ((IsDist.row hP a).push hQ).nonneg, fun a => ((IsDist.row hP a).push hQ).total⟩

theorem IsDist.run {μ : α → Rat} {P : α → α → Rat} (hμ : IsDist μ) (hP : Stochastic P) (L : Nat) :
    IsDist (run P μ L) := by
  induction L with
  | zero => exact hμ
  | succ L ih => exact ih.push hP

theorem Stochastic.mpow [DecidableEq α] {P : α → α → Rat} (hP : Stochastic P) (L : Nat) :
    Stochastic (mpow P L) :=
  ⟨fun a => ((IsDist.dirac a).run hP L).nonneg, fun a => ((IsDist.dirac a).run hP L).total⟩

/-- Running from a law is the same as multiplying it by the matrix power. -/
theorem run_eq_push_mpow [DecidableEq α] (P : α → α → Rat) (μ : α → Rat) (L : Nat) :
    run P μ L = push μ (mpow P L) := by
  induction L with
  | zero => exact (push_id μ).symm
  | succ L ih =>
    show push (run P μ L) P = _
    rw [ih, push_assoc]; rfl

theorem run_add (P : α → α → Rat) (μ : α → Rat) (L M : Nat) :
    run P μ (L + M) = run P (run P μ L) M := by
  induction M with
  | zero => rfl
  | succ M ih => show push (run P μ (L + M)) P = _; rw [ih]; rfl

/-! ### Total variation and readouts -/

/-- `1 - tv` is the shared mass. -/
theorem tv_eq_one_sub_overlap {μ ν : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) :
    tv μ ν = 1 - sum fun a => min (μ a) (ν a) := by
  have h : norm1 (fun a => μ a - ν a) = sum μ + sum ν - 2 * sum fun a => min (μ a) (ν a) := by
    rw [← mul_sum, ← sum_add, ← sum_sub]
    exact sum_congr fun a => by simp only [Rat.abs]; grind
  unfold tv; rw [h, hμ.total, hν.total]; grind

theorem min_nonneg {μ ν : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) (a : α) :
    0 ≤ min (μ a) (ν a) := by
  have := hμ.nonneg a; have := hν.nonneg a; grind

theorem tv_le_one {μ ν : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) : tv μ ν ≤ 1 := by
  have := sum_nonneg (min_nonneg hμ hν)
  rw [tv_eq_one_sub_overlap hμ hν]; grind

/-- Distance 1 means disjoint supports: the only case where one look identifies the source. -/
theorem tv_eq_one_iff {μ ν : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) :
    tv μ ν = 1 ↔ ∀ a, μ a = 0 ∨ ν a = 0 := by
  rw [tv_eq_one_sub_overlap hμ hν]
  have h := sum_eq_zero_iff (min_nonneg hμ hν)
  constructor
  · intro h1 a
    have := h.1 (by grind) a
    have := hμ.nonneg a; have := hν.nonneg a; grind
  · intro h1
    rw [h.2 fun a => by
      have := h1 a; have := hμ.nonneg a; have := hν.nonneg a; grind]
    grind

theorem tv_lt_one_iff {μ ν : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) :
    tv μ ν < 1 ↔ ∃ a, 0 < μ a ∧ 0 < ν a := by
  have h1 := tv_eq_one_iff hμ hν
  have h2 := tv_le_one hμ hν
  constructor
  · intro h
    apply Classical.byContradiction
    intro hn
    have : tv μ ν = 1 := h1.2 fun a => by
      have := hμ.nonneg a; have := hν.nonneg a
      apply Classical.byContradiction
      intro hc
      exact hn ⟨a, by grind, by grind⟩
    grind
  · rintro ⟨a, ha, hb⟩
    have : tv μ ν ≠ 1 := fun h => by have := h1.1 h a; grind
    grind

/-- Probability that a randomized yes/no readout `g` says yes on the law `μ`. -/
def says (g : α → Rat) (μ : α → Rat) : Rat := sum fun a => μ a * g a

/-- No readout tells two laws apart by more than their total variation distance. -/
theorem says_sub_le {μ ν g : α → Rat} (h : sum μ = sum ν) (g0 : ∀ a, 0 ≤ g a) (g1 : ∀ a, g a ≤ 1) :
    says g μ - says g ν ≤ tv μ ν := by
  have e : says g μ - says g ν = sum fun a => (μ a - ν a) * (g a - 1 / 2) := by
    have : sum (fun a => (μ a - ν a) * (g a - 1 / 2))
        = (sum (fun a => μ a * g a) - sum fun a => ν a * g a) - 1 / 2 * (sum μ - sum ν) := by
      rw [← sum_sub, ← sum_sub, ← mul_sum, ← sum_sub]
      exact sum_congr fun a => by grind
    rw [this, h]; unfold says; grind
  rw [e]
  unfold tv norm1
  rw [← mul_sum]
  refine sum_le fun a => ?_
  have h0 := g0 a; have h1 := g1 a
  have h2 : (0 : Rat) ≤ g a := h0
  by_cases hs : 0 ≤ μ a - ν a
  · rw [Rat.abs_of_nonneg hs, Rat.mul_comm (1 / 2)]
    exact Rat.mul_le_mul_of_nonneg_left (by grind) hs
  · have hs' : μ a - ν a ≤ 0 := by grind
    rw [Rat.abs_of_nonpos hs']
    have := Rat.mul_le_mul_of_nonneg_left (show 1 / 2 - g a ≤ 1 / 2 by grind)
      (show 0 ≤ -(μ a - ν a) by grind)
    grind

/-- Total error of a readout that should say yes on `μ` and no on `ν`. -/
def totalError (g μ ν : α → Rat) : Rat := (1 - says g μ) + says g ν

theorem totalError_ge {μ ν g : α → Rat} (h : sum μ = sum ν) (g0 : ∀ a, 0 ≤ g a)
    (g1 : ∀ a, g a ≤ 1) : 1 - tv μ ν ≤ totalError g μ ν := by
  have := says_sub_le h g0 g1
  unfold totalError; grind

/-- The bound is reached by the readout that says yes where `μ` is the larger law. -/
theorem totalError_best {μ ν : α → Rat} (h : sum μ = sum ν) :
    totalError (fun a => if ν a ≤ μ a then 1 else 0) μ ν = 1 - tv μ ν := by
  have e : says (fun a => if ν a ≤ μ a then 1 else 0) μ - says (fun a => if ν a ≤ μ a then 1 else 0) ν
      = 1 / 2 * norm1 (fun a => μ a - ν a) + 1 / 2 * (sum μ - sum ν) := by
    unfold says norm1
    rw [← sum_sub, ← sum_sub, ← mul_sum, ← mul_sum, ← sum_add]
    exact sum_congr fun a => by simp only [Rat.abs]; grind
  unfold totalError tv
  rw [h] at e
  grind

end
end HybridAlgebra
