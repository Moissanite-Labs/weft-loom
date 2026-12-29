import ControlWaterbed.Checker.Base
import ControlWaterbed.Energy
import ControlWaterbed.Hidden
/-
Certificates for reachability, hidden modes, cancelled modes and least energy.
-/
namespace ControlWaterbed

/-- A right inverse of the controllability matrix. -/
structure ReachCert (n m : Nat) where
  A : Mat n n
  B : Mat n m
  inverse : Mat (n * m) n

namespace ReachCert
variable {n m : Nat} (c : ReachCert n m)

def faults : List Tag := need (same (mm (ctrb c.A c.B n) c.inverse) (one n)) .notInverse

structure Claim : Prop where
  steers : Controllable c.A c.B
  dual : Observable (tr c.B) (tr c.A)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, need_nil, same_iff] at h
  have h1 : Controllable c.A c.B := (controllable_iff _ _).2 fun y => ⟨mv c.inverse y, by rw [← mm_mv, h, one_mv]⟩
  exact ⟨h1, (controllable_iff_dual _ _).1 h1⟩

end ReachCert

/-- A left eigenvector that the inputs do not touch. -/
structure UntouchedCert (n m : Nat) where
  A : Mat n n
  B : Mat n m
  vector : Vec n
  factor : Rat

namespace UntouchedCert
variable {n m : Nat} (c : UntouchedCert n m)

def faults : List Tag :=
  need (nonzero c.vector) .zeroVector ++
  need (sameVec (mv (tr c.A) c.vector) (c.factor ∙ c.vector)) .notEigen ++
  need (sameVec (mv (tr c.B) c.vector) 0) .inputTouches

structure Claim : Prop where
  fixed : ∀ (u : Nat → Vec m) x k, dot c.vector (traj c.A c.B u x k) = c.factor ^ k * dot c.vector x
  stuck : ¬ Controllable c.A c.B

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, sameVec_iff, nonzero_iff] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  exact ⟨hautus_invariant h2 h3, hautus_uncontrollable h1 h2 h3⟩

end UntouchedCert

/-- A stable smaller system with the same outputs, and a growing mode that the reduction loses. -/
structure CancelledCert (n m p r : Nat) where
  A : Mat n n
  B : Mat n m
  C : Mat p n
  reduction : Mat r n
  smallA : Mat r r
  smallB : Mat r m
  smallC : Mat p r
  form : Mat r r
  rate : Rat
  mode : Vec n
  factor : Rat

namespace CancelledCert
variable {n m p r : Nat} (c : CancelledCert n m p r)

def faults : List Tag :=
  need (same (mm c.reduction c.A) (mm c.smallA c.reduction)) .stateMismatch ++
  need (same (mm c.reduction c.B) c.smallB) .inputMismatch ++
  need (same c.C (mm c.smallC c.reduction)) .outputMismatch ++
  need (posDef c.form) .formNotPositive ++
  need (decide (0 ≤ c.rate ∧ c.rate < 1)) .rateRange ++
  need (contracting c.smallA c.form c.rate) .rateTooFast ++
  need (nonzero c.mode) .zeroVector ++
  need (sameVec (mv c.A c.mode) (c.factor ∙ c.mode)) .notEigen ++
  need (sameVec (mv c.reduction c.mode) 0) .modeSeen ++
  need (decide (1 < c.factor * c.factor)) .modeNotGrowing

structure Claim : Prop where
  bounded : Bibo c.A c.B c.C
  response : ∀ k, markov c.A c.B c.C k = markov c.smallA c.smallB c.smallC k
  unstable : ¬ Stable c.A
  silent : ∀ k, mv c.C (iter c.A c.mode k) = 0
  grows : ∀ M, ∃ k, M < dot (iter c.A c.mode k) (iter c.A c.mode k)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, sameVec_iff, same_iff, nonzero_iff, posDef_iff, contracting_iff,
    decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩ := h
  have hr : Reduces c.reduction c.A c.B c.C c.smallA c.smallB c.smallC := ⟨h1, h2, h3⟩
  obtain ⟨k1, k2, k3, k4⟩ := cancellation hr h4 h6 h5.1 h5.2 h7 h8 h9 h10
  exact ⟨k1, hr.markov, k2, k3, k4⟩

end CancelledCert

/-- The multiplier of the cheapest input. -/
structure EnergyCert (n m : Nat) where
  A : Mat n n
  B : Mat n m
  steps : Nat
  start : Vec n
  target : Vec n
  multiplier : Vec n
  energy : Rat

namespace EnergyCert
variable {n m : Nat} (c : EnergyCert n m)

def faults : List Tag :=
  need (sameVec (iter c.A c.start c.steps + mv (gramian c.A c.B c.steps) c.multiplier) c.target) .targetMissed ++
  need (decide (dot c.multiplier (c.target - iter c.A c.start c.steps) = c.energy)) .energyMismatch

/-- The cheapest input is unique during the given steps. -/
def Claim : Prop := ∃ u : Nat → Vec m, traj c.A c.B u c.start c.steps = c.target ∧
  ControlWaterbed.energy u c.steps = c.energy ∧ ∀ v : Nat → Vec m, traj c.A c.B v c.start c.steps = c.target →
    c.energy ≤ ControlWaterbed.energy v c.steps ∧
      (ControlWaterbed.energy v c.steps = c.energy → ∀ k, k < c.steps → v k = u k)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, sameVec_iff, decide_eq_true_eq] at h
  obtain ⟨h1, h2⟩ := h
  have h3 := gramInput_effect c.A c.B c.steps c.multiplier c.start
  rw [h1] at h3
  have h4 := least_energy_value c.A c.B c.steps c.multiplier c.start
  rw [h3, h2] at h4
  refine ⟨_, h3, h4, fun v hv => ?_⟩
  have h5 := least_energy c.A c.B c.steps c.multiplier c.start v (hv.trans h3.symm)
  rw [h4] at h5
  exact h5

end EnergyCert

end ControlWaterbed
