import Transfer.Source.Immunize
import Transfer.Source.SIS

namespace Transfer
open BioThreshold

def gain : Vec 10 := fun i => if i.val = 0 then 10 else 1
def attention : Vec 10 := fun i => gain i / 19
def head : Mat 10 := mixing gain attention
def cut : Vec 10 := fun i => if i.val = 0 then 91/100 else 0

theorem head_nonnegative : Nonneg head := by
  exact nonneg_mixing (a := gain) (b := attention) (by decide +kernel) (by decide +kernel)

theorem head_stable : Controls head cut := by
  have ha : ∀ i, 0 ≤ gain i := by decide +kernel
  have hb : ∀ i, 0 ≤ attention i := by decide +kernel
  have hp : Allocation cut := by unfold Allocation; decide +kernel
  exact (mixing_controls_iff ha hb hp).2 (by decide +kernel)

/-- Uniform row decay has a strict cost threshold on the ten channels. -/
theorem uniform_budget {p : Rat} (h0 : 0 ≤ p) (h1 : p ≤ 1) :
    Controls head (fun _ => p) ↔ 900/109 < 10*p := by
  have ha : ∀ i, 0 ≤ gain i := by decide +kernel
  have hb : ∀ i, 0 ≤ attention i := by decide +kernel
  have hs : (sum fun i => gain i * attention i) = 109/19 := by decide +kernel
  unfold head
  rw [mixing_uniform_iff ha hb hs (by decide +kernel) h0 h1]
  constructor <;> intro h <;> grind

theorem cost_ratio {p : Rat} (h0 : 0 ≤ p) (h1 : p ≤ 1)
    (h : Controls head (fun _ => p)) :
    dose (fun _ => 1) cut = 91/100 ∧ 90000/9919 < 10*p / dose (fun _ => 1) cut := by
  have e : dose (fun _ => 1) cut = 91/100 := by decide +kernel
  refine ⟨e, ?_⟩
  rw [e, lt_div_iff (by decide +kernel)]
  have := (uniform_budget h0 h1).1 h
  grind

/-- A coordinatewise cap preserves the upper bound for any positive linear map. -/
def capped {n : Nat} (K : Mat n) (c : Rat) (x : Vec n) : Vec n :=
  fun i => min c (mulVec K x i)

theorem cap_decay {n : Nat} {K : Mat n} (hK : Nonneg K) (h : Subcritical K)
    {x : Vec n} (hx : ∀ i, 0 ≤ x i) {c : Rat} (hc : 0 ≤ c) (i : Fin n) :
    (∀ t, 0 ≤ orbit (capped K c) x t i) ∧ Vanishes fun t => orbit (capped K c) x t i := by
  constructor
  · intro t
    induction t generalizing i with
    | zero => exact hx i
    | succ t ih =>
      have := mulVec_nonneg hK ih i
      show 0 ≤ min c (mulVec K _ i)
      grind
  have bound (t : Nat) : ∀ j, orbit (capped K c) x t j ≤ iter K x t j := by
    induction t with
    | zero => exact fun _ => Rat.le_refl
    | succ t ih =>
      intro j
      show min c (mulVec K _ j) ≤ mulVec K _ j
      have := mulVec_mono hK ih j
      grind
  exact Vanishes.of_le (fun t => bound t i) (h.vanishes hK hx i)

theorem saturation_plateau :
    (∀ j, vecMul gain head j = 109/19 * gain j) ∧
    (∀ i, capped head (1/4) (fun _ => 1/4) i = 1/4) := by decide +kernel

def dense : Mat 10 := fun i j =>
  if (i.val < 5) = (j.val < 5) then 1/5 else 1/100
def otherBlock : Vec 10 := fun i => if i.val < 5 then 0 else 1

theorem dense_counterexample :
    ¬ Controls dense cut ∧ Controls dense (fun _ => 91/1000) := by
  constructor
  · intro h
    have hk : Nonneg (treat cut dense) := by unfold Nonneg; decide +kernel
    exact not_both hk h ⟨otherBlock, by decide +kernel, ⟨5, by decide⟩, by decide +kernel⟩
  · exact ⟨fun _ => 1, by decide +kernel, by decide +kernel⟩

/-- Post-run explanation of the rising bounded arm. The hub is at its cap
    and every other coordinate has the same gap to the cap. -/
def capState (d : Rat) : Vec 10 := fun i => if i.val = 0 then 1/4 else 1/4 - d

theorem cap_step {d : Rat} (hl : 0 ≤ d) (hu : d ≤ 1/4) :
    capped head (1/4) (capState d) = capState (9/19*d) := by
  have read : (sum fun j => attention j * capState d j) = 1/4 - 9/19*d := by
    rw [sum_succ]
    have rest : (fun i : Fin 9 => attention i.succ * capState d i.succ) =
        fun _ => (1/19:Rat)*(1/4-d) := by
      funext i
      simp [attention, gain, capState]
    rw [rest, sum_const]
    change (10/19:Rat)*(1/4) + (9:Rat)*(1/19*(1/4-d)) = _
    grind
  funext i
  have pre : mulVec head (capState d) i = gain i*(1/4 - 9/19*d) := by
    rw [← read, ← mul_sum]
    exact sum_congr fun j => by unfold head mixing; grind
  unfold capped
  rw [pre]
  unfold gain capState
  split <;> grind

theorem cap_gap {d : Rat} (hl : 0 ≤ d) (hu : d ≤ 1/4) (t : Nat) :
    orbit (capped head (1/4)) (capState d) t = capState ((9/19)^t*d) := by
  induction t with
  | zero => rw [orbit, Rat.pow_zero, Rat.one_mul]
  | succ t ih =>
    have pos : 0 ≤ (9/19:Rat)^t := Rat.pow_nonneg (by decide +kernel)
    have small : (9/19:Rat)^t ≤ 1 := pow_le_one (by decide +kernel) (by decide +kernel) t
    have le := mul_le_right small hl
    rw [orbit, ih, cap_step (Rat.mul_nonneg pos hl) (by grind), Rat.pow_succ]
    congr 1
    grind
end Transfer
