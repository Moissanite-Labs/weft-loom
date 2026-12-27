import ControlWaterbed.Examples

namespace Transfer.State
open ControlWaterbed

/-- A unit pulse has just written the first column of B into the recurrent state. -/
def hidden (k : Nat) := iter plantThenFilter.A (vec2 1 0) k
def headValue (k : Nat) := mv plantThenFilter.C (hidden k) 0
def mag (r : Rat) := larger r (-r)
def peak (x : Vec 2) := larger (mag (x 0)) (mag (x 1))

theorem head_loss (k : Nat) : mag (headValue k) = (1 / 2) ^ k := by
  have h := bounded_output_hides_growth.2.1 k
  have e : headValue k = (1 / 2) ^ k := by
    unfold markov ctrbBlock at h
    unfold headValue hidden
    rw [← pow_mv]
    exact h
  have hp := pow_pos (a := 1 / 2) (by decide +kernel) k
  rw [e]
  unfold mag larger
  grind

theorem state_range (k : Nat) :
    hidden k 0 = 2 ^ k ∧ 0 ≤ hidden k 1 ∧ hidden k 1 ≤ hidden k 0 := by
  induction k with
  | zero => exact ⟨by decide +kernel, by decide +kernel, by decide +kernel⟩
  | succ k ih =>
    have e : hidden (k+1) 0 = 2 * hidden k 0 + (0 * hidden k 1 + 0) := rfl
    have f : hidden (k+1) 1 = 1 * hidden k 0 + (1/2 * hidden k 1 + 0) := rfl
    rw [e, f, Rat.pow_succ]
    grind

theorem norm_and_loss (k : Nat) :
    peak (hidden k) = 2 ^ k ∧ mag (headValue k) * peak (hidden k) = 1 := by
  have h := state_range k
  have e : peak (hidden k) = 2 ^ k := by unfold peak mag larger; grind
  rw [e, head_loss]
  exact ⟨rfl, pow_inv (by decide +kernel) k⟩

/-- Energy collected by a stack of readouts over N observations. -/
def probe {m : Nat} (C : Mat m 2) (N : Nat) :=
  let O := obsv C plantThenFilter.A N
  mm (tr O) O

theorem silent_mode (N : Nat) : mv (probe plantThenFilter.C N) (vec2 3 2) = 0 := by
  have a : mv plantThenFilter.A (vec2 3 2) = (2 : Rat) ∙ vec2 3 2 :=
    sameVec_iff.1 (by decide +kernel)
  have b : mv plantThenFilter.C (vec2 3 2) = 0 := sameVec_iff.1 (by decide +kernel)
  have h := (obsv_kernel plantThenFilter.C plantThenFilter.A N (vec2 3 2)).2
    (fun k _ => by rw [iter_eigen a, mv_scale, b, scale_zero])
  unfold probe
  rw [mm_mv, h, mv_zero]

def both := mat2 1 (-3 / 2) 1 0

theorem probe_separates :
    ¬ Observable plantThenFilter.C plantThenFilter.A ∧
    PosDef (probe both 2) ∧ quad (probe both 2) (vec2 3 2) = 45 := by
  refine ⟨fun h => ?_, (posDef_iff _).1 (by decide +kernel), by decide +kernel⟩
  have hz := (observable_iff _ _).1 h (vec2 3 2) (sameVec_iff.1 (by decide +kernel))
  exact absurd (show (3 : Rat) = 0 from congrFun hz 0) (by decide +kernel)

theorem perturbation_energy (r : Rat) :
    quad (probe plantThenFilter.C 2) (r ∙ vec2 3 2) = 0 ∧
    quad (probe both 2) (r ∙ vec2 3 2) = 45 * r * r := by
  have e := probe_separates.2.2
  unfold quad at *
  simp only [mv_scale, scale_dot, dot_scale, silent_mode, dot_zero, e]
  grind

end Transfer.State
