import Transfer.Source.Quasispecies
import Transfer.Source.Immunize

namespace Transfer
open BioThreshold

def errorReward (f : Rat) : Rat := 1 + 9*f
def selectivity (f : Rat) : Rat := 10 / errorReward f

theorem verifier_degrades {f g : Rat} (hf : 0 ≤ f) (h : f < g) :
    selectivity g < selectivity f := by
  have a : 0 < errorReward f := by unfold errorReward; grind
  have b : errorReward f < errorReward g := by unfold errorReward; grind
  have c : 0 < errorReward g := by grind
  have d : 0 < 10 / errorReward f := div_pos (by decide) a
  unfold selectivity
  rw [div_lt_iff c]
  have := Rat.mul_lt_mul_of_pos_left b d
  rwa [div_mul_self a] at this

def melts (q f : Rat) (L : Nat) : Prop :=
  ∀ x, 0 < x → x ≤ 1 → Vanishes (orbit (eigen (q^L) 10 (errorReward f)) x)

theorem loss_condition {q f : Rat} (hq : 0 < q) (hu : q ≤ 1)
    (hf : 0 ≤ f) (hv : f < 1) (L : Nat) :
    melts q f L ↔ 10*q^L ≤ errorReward f := by
  have a : 0 < errorReward f := by unfold errorReward; grind
  have b : errorReward f < 10 := by unfold errorReward; grind
  unfold melts
  rw [eigen_threshold a b (Rat.pow_pos hq) (pow_le_one (Rat.le_of_lt hq) hu L)]
  grind

theorem horizon {q f : Rat} (hq : 0 < q) (hu : q ≤ 1)
    (hf : 0 ≤ f) (hv : f < 1) {m : Nat}
    (lo : errorReward f < 10*q^m) (hi : 10*q^(m+1) ≤ errorReward f) (L : Nat) :
    melts q f L ↔ m < L := by
  rw [loss_condition hq hu hf hv]
  constructor
  · intro h
    have hl : ¬ L ≤ m := by
      intro he
      have := mul_le_left (pow_le_pow_of_le_one (Rat.le_of_lt hq) hu he)
        (show (0:Rat) ≤ 10 by decide)
      grind
    omega
  · intro h
    exact Rat.le_trans (mul_le_left
      (pow_le_pow_of_le_one (Rat.le_of_lt hq) hu (show m+1 ≤ L from h)) (by decide)) hi

theorem exact_lengths (L : Nat) :
    (melts (99/100) 0 L ↔ 229 < L) ∧ (melts (19/20) 0 L ↔ 44 < L) ∧
    (melts (19/20) (1/20) L ↔ 37 < L) := by
  refine ⟨?_, ?_, ?_⟩ <;> apply horizon <;> decide +kernel

/-- Unnormalised exact and one-error offspring relative to unit cloud reward.
    The corrected class feeds the first coordinate back from the second. -/
def repairBlock : Mat 2 := fun i j =>
  if i.val = 0 then (if j.val = 0 then 10*(47/50)^40 else 3/2)
  else (if j.val = 0 then 10*40*(3/50)*(47/50)^39 else 0)

theorem repair_bypass :
    melts (47/50) 0 40 ∧
    ∀ t (i : Fin 2), (3/2:Rat)^t ≤ iter repairBlock (fun _ => 1) t i := by
  constructor
  · rw [loss_condition (by decide +kernel) (by decide +kernel) (by decide) (by decide)]
    decide +kernel
  · intro t i
    have hn : Nonneg repairBlock := by unfold Nonneg; decide +kernel
    have h := outbreak hn (w := fun _ => 1) (l := 3/2) (by decide +kernel)
      (by decide +kernel) t i
    grind
end Transfer
