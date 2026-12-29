import ControlWaterbed.Checker.Base
import ControlWaterbed.Switching
/-
Certificates for stability in discrete and continuous time, for the step from one to the other, and for switching.
-/
namespace ControlWaterbed

/-- A solution of the Stein equation with a contraction rate. -/
structure SteinCert (n : Nat) where
  A : Mat n n
  form : Mat n n
  loss : Mat n n
  rate : Rat

namespace SteinCert
variable {n : Nat} (c : SteinCert n)

def faults : List Tag :=
  need (posDef c.form) .formNotPositive ++
  need (posDef c.loss) .lossNotPositive ++
  need (same (mm (mm (tr c.A) c.form) c.A - c.form) (-c.loss)) .steinMismatch ++
  need (decide (0 < c.rate ∧ c.rate ≤ 1)) .rateRange ++
  need (contracting c.A c.form (1 - c.rate)) .rateTooFast

structure Claim : Prop where
  equation : SteinEq c.A c.form c.loss
  drop : ∀ x, quad c.form (mv c.A x) = quad c.form x - quad c.loss x
  bound : ∀ x k, quad c.form (iter c.A x k) ≤ (1 - c.rate) ^ k * quad c.form x
  stable : Stable c.A

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, same_iff, posDef_iff, contracting_iff, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  exact ⟨h3, SteinEq.drop h3, contracts_iter h5 (by grind), stein_stable h1 h2 h3⟩

end SteinCert

/-- Is a system with two states stable in discrete time? -/
structure SchurCert where
  A : Mat 2 2
  stable : Bool

namespace SchurCert
variable (c : SchurCert)

def faults : List Tag := need (c.stable == decide (Jury c.A)) .verdictMismatch

def Claim : Prop := c.stable = true ↔ Stable c.A

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, need_nil, beq_iff_eq] at h
  unfold Claim
  rw [h, decide_eq_true_eq, schur_cohn]

end SchurCert

/-- Is a system with two states stable in continuous time? -/
structure HurwitzCert where
  A : Mat 2 2
  stable : Bool

namespace HurwitzCert
variable (c : HurwitzCert)

def faults : List Tag := need (c.stable == decide (Hurwitz c.A)) .verdictMismatch

structure Claim : Prop where
  certificate : c.stable = true ↔ ∃ P Q, PosDef P ∧ PosDef Q ∧ LyapEq c.A P Q
  steps : ∀ (h : Rat) (D : Mat 2 2), 0 < h → IsCayley c.A h D → (c.stable = true ↔ Stable D)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, need_nil, beq_iff_eq] at h
  refine ⟨?_, fun s D hs hD => ?_⟩
  · rw [h, decide_eq_true_eq, hurwitz_iff]
  · rw [h, decide_eq_true_eq, hurwitz_iff_cayley hs hD, schur_cohn]

end HurwitzCert

/-- A continuous certificate and its Cayley step. -/
structure CayleyCert (n : Nat) where
  A : Mat n n
  form : Mat n n
  loss : Mat n n
  length : Rat
  step : Mat n n

namespace CayleyCert
variable {n : Nat} (c : CayleyCert n)

def faults : List Tag :=
  need (posDef c.form) .formNotPositive ++
  need (posDef c.loss) .lossNotPositive ++
  need (same (mm (tr c.A) c.form + mm c.form c.A) (-c.loss)) .lyapunovMismatch ++
  need (decide (0 < c.length)) .stepNotPositive ++
  need (same (mm (one n - mscale (c.length / 2) c.A) c.step) (one n + mscale (c.length / 2) c.A)) .cayleyMismatch

structure Claim : Prop where
  equation : SteinEq c.step c.form (mscale c.length (mm (mm (tr (middle c.step)) c.loss) (middle c.step)))
  positive : PosDef (mscale c.length (mm (mm (tr (middle c.step)) c.loss) (middle c.step)))
  stable : Stable c.step

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, same_iff, posDef_iff, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  exact ⟨cayley_certificate h3 h5, cayley_loss_pos h4 h2 h5, cayley_stable h4 h1 h2 h3 h5⟩

end CayleyCert

/-- What a forward Euler step does to a spiral. -/
inductive Regime where
  | decays | keeps | grows
  deriving DecidableEq, Repr

/-- The forward Euler step for the plant with eigenvalues `-decay ± turn i`. -/
structure EulerCert where
  decay : Rat
  turn : Rat
  length : Rat
  regime : Regime

namespace EulerCert
variable (c : EulerCert)

/-- The longest step that does not grow: `2 decay / (decay^2 + turn^2)`. -/
def limit : Rat := 2 * c.decay / (c.decay * c.decay + c.turn * c.turn)

def measured : Regime := if c.length < c.limit then .decays else if c.length = c.limit then .keeps else .grows

def faults : List Tag :=
  need (decide (0 < c.decay)) .dampingNotPositive ++
  need (decide (0 < c.length)) .stepNotPositive ++
  need (decide (c.regime = c.measured)) .regimeMismatch

/-- The step matrix. -/
def matrix : Mat 2 2 := euler (spiral c.decay c.turn) c.length

def Claim : Prop := match c.regime with
  | .decays => Stable c.matrix
  | .keeps => ∀ x k, dot (iter c.matrix x k) (iter c.matrix x k) = dot x x
  | .grows => ∀ x, x ≠ 0 → ∀ M, ∃ k, M < dot (iter c.matrix x k) (iter c.matrix x k)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  obtain ⟨k1, k2, k3⟩ := euler_spiral_regimes (b := c.turn) h1 h2
  unfold Claim
  rw [h3]
  unfold measured
  by_cases e1 : c.length < c.limit
  · rw [ite_eq_left e1]; exact k1.2 e1
  · rw [ite_eq_right e1]
    by_cases e2 : c.length = c.limit
    · rw [ite_eq_left e2]; exact k2 e2
    · rw [ite_eq_right e2]
      exact k3 (Std.lt_of_le_of_ne (Rat.not_lt.1 e1) (Ne.symm e2))

end EulerCert

/-- Two stable modes whose alternation grows. -/
structure SwitchingCert (n : Nat) where
  first : Mat n n
  second : Mat n n
  firstForm : Mat n n
  secondForm : Mat n n
  vector : Vec n
  factor : Rat

namespace SwitchingCert
variable {n : Nat} (c : SwitchingCert n)

def faults : List Tag :=
  need (certifies c.firstForm c.first) .firstNotStable ++
  need (certifies c.secondForm c.second) .secondNotStable ++
  need (nonzero c.vector) .zeroVector ++
  need (sameVec (mv c.first (mv c.second c.vector)) (c.factor ∙ c.vector)) .notEigen ++
  need (decide (1 < c.factor * c.factor)) .modeNotGrowing

structure Claim : Prop where
  first : Stable c.first
  second : Stable c.second
  grows : ∀ M, ∃ k, M < dot (switched (alternate c.first c.second) c.vector k)
    (switched (alternate c.first c.second) c.vector k)
  no_form : ¬ ∃ P : Mat n n, PosDef P ∧ (∀ x, x ≠ 0 → quad P (mv c.first x) < quad P x) ∧
    ∀ x, x ≠ 0 → quad P (mv c.second x) < quad P x

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, sameVec_iff, nonzero_iff, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  rw [← mm_mv] at h4
  exact ⟨stable_of_certifies h1, stable_of_certifies h2, alternate_unbounded h3 h4 h5, no_common_certificate h3 h4 h5⟩

end SwitchingCert

/-- One form that falls under every mode. -/
structure CommonCert (n q : Nat) where
  form : Mat n n
  modes : Fin q → Mat n n
  rate : Rat

namespace CommonCert
variable {n q : Nat} (c : CommonCert n q)

def faults : List Tag :=
  need (posDef c.form) .formNotPositive ++
  need (decide (0 ≤ c.rate ∧ c.rate < 1)) .rateRange ++
  need (decide (∀ i, contracting (c.modes i) c.form c.rate = true)) .modeNotContracting

structure Claim : Prop where
  bound : ∀ (s : Nat → Fin q) x k, quad c.form (switched (fun j => c.modes (s j)) x k) ≤ c.rate ^ k * quad c.form x
  stable : ∀ (s : Nat → Fin q) x, Vanishes (switched (fun j => c.modes (s j)) x)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, posDef_iff, contracting_iff, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  exact ⟨fun s => common_iter h2.1 fun k => h3 (s k), fun s => common_stable h1 h2.1 h2.2 fun k => h3 (s k)⟩

end CommonCert

/-- One form per mode, for switches that are rare enough. -/
structure DwellCert (n q : Nat) where
  modes : Fin q → Mat n n
  forms : Fin q → Mat n n
  rate : Rat
  jump : Rat
  stay : Nat

namespace DwellCert
variable {n q : Nat} (c : DwellCert n q)

def faults : List Tag :=
  need (decide (∀ i, posDef (c.forms i) = true)) .formNotPositive ++
  need (decide (0 ≤ c.rate ∧ c.rate ≤ 1)) .rateRange ++
  need (decide (∀ i, contracting (c.modes i) (c.forms i) c.rate = true)) .modeNotContracting ++
  need (decide (0 ≤ c.jump ∧ ∀ i j, posSemi (mscale c.jump (c.forms j) - c.forms i) = true)) .jumpTooSmall ++
  need (decide (c.jump * c.rate ^ c.stay < 1)) .stayTooShort

def Claim : Prop := ∀ (s : Nat → Fin q) (t : Nat → Nat), (∀ j, c.stay ≤ t j) → ∀ x, Vanishes (stays c.modes s t x)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, posDef_iff, posSemi_iff, contracting_iff, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  refine fun s t ht x => dwell_time h1 h2.1 h2.2 h4.1 h3 (fun i j x => ?_) h5 s t ht x
  have h6 := h4.2 i j x
  have h7 : quad (mscale c.jump (c.forms j)) x = c.jump * quad (c.forms j) x := by
    unfold quad; rw [mscale_mv, dot_scale]
  rw [quad_sub_mat, h7] at h6
  grind

end DwellCert

end ControlWaterbed
