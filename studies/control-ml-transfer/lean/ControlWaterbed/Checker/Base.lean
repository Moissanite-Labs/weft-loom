import ControlWaterbed.Discretize
/-
Faults that a checker can report, and exact tests on rational matrices.
-/
namespace ControlWaterbed

/-- Faults a checker can report. -/
inductive Tag where
  | notInverse | zeroVector | notEigen | inputTouches
  | stateMismatch | inputMismatch | outputMismatch | modeSeen | modeNotGrowing
  | targetMissed | energyMismatch
  | formNotPositive | lossNotPositive | steinMismatch | rateRange | rateTooFast
  | verdictMismatch | lyapunovMismatch | stepNotPositive | cayleyMismatch
  | dampingNotPositive | regimeMismatch
  | firstNotStable | secondNotStable
  | modeNotContracting | jumpTooSmall | stayTooShort
  | sensitivityMismatch | complementMismatch | boundNegative | firstBoundExceeded | secondBoundExceeded
  | firstNotOne | tooManySamples | levelNegative | bandNotQuiet | peakInBand | peakMismatch | peakNotForced
  | zeroNotBeyondOne | zeroMismatch | steadyMismatch | finalNotPositive | stepNotNegative | gainZero
  | delayNotCovered
  | storageNegative | storageNotPositive | gainNegative | firstGainExceeded | secondGainExceeded | productNotSmall
  | lossRange | firstNotPassive | secondNotPassive | productNotLarge
  | controllerNotStable | observerNotStable | limitNotPositive | cycleBroken | startZero
  | plantNotGrowing | startInside
  deriving DecidableEq, Repr

/-- Report `t` unless `b` holds. -/
def need (b : Bool) (t : Tag) : List Tag := if b then [] else [t]

theorem need_nil {b : Bool} {t : Tag} : need b t = [] ↔ b = true := by cases b <;> simp [need]

/-- Equal vectors, entry by entry. -/
def sameVec {n : Nat} (x y : Vec n) : Bool := decide (∀ i, x i = y i)

/-- Equal matrices, entry by entry. -/
def same {m n : Nat} (A B : Mat m n) : Bool := decide (∀ i j, A i j = B i j)

theorem sameVec_iff {n : Nat} {x y : Vec n} : sameVec x y = true ↔ x = y := by
  unfold sameVec
  rw [decide_eq_true_eq]
  exact ⟨funext, fun h i => by rw [h]⟩

theorem same_iff {m n : Nat} {A B : Mat m n} : same A B = true ↔ A = B := by
  unfold same
  rw [decide_eq_true_eq]
  exact ⟨fun h => funext fun i => funext (h i), fun h i j => by rw [h]⟩

/-- A vector with an entry other than 0. -/
def nonzero {n : Nat} (x : Vec n) : Bool := !sameVec x 0

theorem nonzero_iff {n : Nat} {x : Vec n} : nonzero x = true ↔ x ≠ 0 := by
  unfold nonzero
  rw [Bool.not_eq_true', ← Bool.not_eq_true, sameVec_iff]

section Loss
variable {n : Nat}

/-- The form `r V(x) - V(A x)`. -/
def lossForm (A P : Mat n n) (r : Rat) : Mat n n := fun i j => r * P i j - mm (mm (tr A) P) A i j

theorem quad_lossForm (A P : Mat n n) (r : Rat) (x : Vec n) :
    quad (lossForm A P r) x = r * quad P x - quad P (mv A x) := by
  have h1 : lossForm A P r = mscale r P - mm (mm (tr A) P) A := rfl
  have h2 : quad (mscale r P) x = r * quad P x := by unfold quad; rw [mscale_mv, dot_scale]
  rw [h1, quad_sub_mat, quad_congruence, h2]

/-- `V(A x) <= r V(x)` for all `x`, decided. -/
def contracting (A P : Mat n n) (r : Rat) : Bool := posSemi (lossForm A P r)

theorem contracting_iff {A P : Mat n n} {r : Rat} : contracting A P r = true ↔ Contracts P A r := by
  unfold contracting Contracts
  rw [posSemi_iff]
  exact forall_congr' fun x => by rw [quad_lossForm]; constructor <;> intro h <;> grind

/-- `P` is positive and falls strictly along `A`, decided. -/
def certifies (P A : Mat n n) : Bool := posDef P && posDef (lossForm A P 1)

theorem stable_of_certifies {A P : Mat n n} (h : certifies P A = true) : Stable A := by
  unfold certifies at h
  rw [Bool.and_eq_true, posDef_iff, posDef_iff] at h
  exact stable_of_drop h.1 fun x hx => by have := h.2 x hx; rw [quad_lossForm] at this; grind

end Loss

end ControlWaterbed
