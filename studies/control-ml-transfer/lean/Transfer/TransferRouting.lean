import ControlWaterbed.Examples

namespace Transfer.Routing
open ControlWaterbed

def route (x : Vec 2) := switched (alternate shear (tr shear)) x
def energyAt (x : Vec 2) := dot x x

theorem alternating_features (r : Rat) (k : Nat) :
    Stable shear ∧ Stable (tr shear) ∧
    route (r ∙ vec2 3 1) (2*k) = ((9/4 : Rat)^k) ∙ (r ∙ vec2 3 1) := by
  obtain ⟨a,b,e,_⟩ := switching_paradox
  refine ⟨a,b,?_⟩
  unfold route
  rw [alternate_even]
  apply iter_eigen
  rw [mv_scale, e]
  funext i
  simp only [scale_at]
  grind

theorem alternating_energy (r : Rat) (k : Nat) :
    energyAt (route (r ∙ vec2 3 1) (2*k)) = (81/16)^k * (10*r*r) := by
  have e : dot (vec2 3 1) (vec2 3 1) = 10 := by decide +kernel
  have f : (81/16 : Rat) = 9/4 * (9/4) := by decide +kernel
  unfold energyAt
  rw [(alternating_features r k).2.2, f, mul_pow]
  simp only [scale_dot, dot_scale, e]
  grind

/-- A guarantee at the end of every completed run of identical routes. -/
def SafeDwell (d : Nat) : Prop :=
  ∀ (s : Nat → Fin 2) (t : Nat → Nat), (∀ j, d ≤ t j) → ∀ x, Vanishes (stays shears s t x)

theorem exact_minimum (d : Nat) : SafeDwell d ↔ 4 ≤ d := by
  constructor
  · intro h
    obtain ⟨s,x,hx⟩ := shortest_stay.2
    by_cases hd : 4 ≤ d
    · exact hd
    · exact False.elim (hx (h s (fun _ => 3) (fun _ => by omega) x))
  · exact fun hd s t ht => shortest_stay.1 s t fun j => Nat.le_trans hd (ht j)

def roundTrip (d : Nat) := mm (pow shear d) (pow (tr shear) d)

theorem paired_blocks : ¬ Stable (roundTrip 3) ∧ Stable (roundTrip 4) :=
  ⟨fun h => absurd ((schur_cohn _).1 h) (by decide +kernel),
   (schur_cohn _).2 (by decide +kernel)⟩

/-- One-step prediction on a common input when the correct expert has just changed. -/
def loss (A B : Mat 2 2) (x : Vec 2) := energyAt (mv A x - mv B x)

theorem mismatch (x : Vec 2) : loss shear (tr shear) x = 16/9 * energyAt x := by
  show ((1/2*x 0 + (4/3*x 1 + 0)) - (1/2*x 0 + (0*x 1 + 0))) *
       ((1/2*x 0 + (4/3*x 1 + 0)) - (1/2*x 0 + (0*x 1 + 0))) +
       (((0*x 0 + (1/2*x 1 + 0)) - (4/3*x 0 + (1/2*x 1 + 0))) *
       ((0*x 0 + (1/2*x 1 + 0)) - (4/3*x 0 + (1/2*x 1 + 0))) + 0) =
       16/9 * (x 0*x 0 + (x 1*x 1 + 0))
  grind

/-- Holding the old expert hurts after a real change and helps after a false alarm. -/
theorem lag_reversal (x : Vec 2) (hx : x ≠ 0) :
    loss (tr shear) (tr shear) x < loss shear (tr shear) x ∧
    loss shear shear x < loss (tr shear) shear x := by
  have pos := Rat.mul_pos (show (0 : Rat) < 16/9 by decide +kernel) (dot_self_pos hx)
  have symm : loss (tr shear) shear x = loss shear (tr shear) x := by
    unfold loss energyAt
    simp only [sub_dot, dot_sub]
    grind
  rw [symm, mismatch]
  unfold loss energyAt
  rw [sub_self, sub_self, zero_dot]
  exact ⟨pos,pos⟩

end Transfer.Routing
