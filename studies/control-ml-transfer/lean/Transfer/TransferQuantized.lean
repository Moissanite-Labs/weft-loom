import ControlWaterbed.Examples

namespace Transfer.Quantized
open ControlWaterbed

abbrev State := Vec 2 × Vec 2
def ternary (a : Rat) := if a < -1/2 then (-1 : Rat) else if 1/2 < a then 1 else 0
def command (z : State) := sat 1 (-mv cyclingLoop.K z.2 0)
def update (z : State) : State :=
  let u := mv cyclingLoop.B (fun _ => ternary (command z))
  (mv cyclingLoop.A z.1 + u,
   mv cyclingLoop.A z.2 + u + mv cyclingLoop.L (mv cyclingLoop.C z.1 - mv cyclingLoop.C z.2))
def rollout := repeated update cyclingLoop.start

theorem unchanged (k : Nat) : ternary (command (cyclingLoop.run k)) = command (cyclingLoop.run k) := by
  have h : k = k/4*4 + k%4 := by omega
  rw [h]
  rw [stable_parts_cycle.2.2.2.2.1]
  have : k%4 = 0 ∨ k%4 = 1 ∨ k%4 = 2 ∨ k%4 = 3 := by omega
  rcases this with a|a|a|a <;> rw [a] <;> decide +kernel

theorem quantized_agrees (k : Nat) : rollout k = cyclingLoop.run k := by
  induction k with
  | zero => rfl
  | succ k ih =>
    change update (rollout k) = _
    rw [ih]
    unfold update
    rw [unchanged]
    rfl

theorem breakdown :
    Stable (cyclingLoop.A - mm cyclingLoop.B cyclingLoop.K) ∧
    Stable (cyclingLoop.A - mm cyclingLoop.L cyclingLoop.C) ∧
    (∀ j k, rollout (j*4+k) = rollout k) ∧ ¬ Vanishes (fun k => (rollout k).1) := by
  obtain ⟨_,a,b,_,h,n⟩ := stable_parts_cycle
  simp only [quantized_agrees]
  exact ⟨a,b,h,n⟩

theorem all_phases (j : Nat) :
    (rollout (j*4+0)).1 0 = 2 ∧ (rollout (j*4+1)).1 0 = -4 ∧
    (rollout (j*4+2)).1 0 = -2 ∧ (rollout (j*4+3)).1 0 = 4 := by
  simp only [breakdown.2.2.1]
  decide +kernel

theorem persistent_cost (k : Nat) :
    dot (rollout k).1 (rollout k).1 = 20 ∧ (rollout k).1 = (rollout k).2 := by
  have e : rollout k = rollout (k%4) :=
    (congrArg rollout (show k = k/4*4+k%4 by omega)).trans (breakdown.2.2.1 _ _)
  rw [e]
  have : k%4 = 0 ∨ k%4 = 1 ∨ k%4 = 2 ∨ k%4 = 3 := by omega
  rcases this with a|a|a|a <;> rw [a] <;>
    exact ⟨by decide +kernel, sameVec_iff.1 (by decide +kernel)⟩

theorem dead_zone (a : Rat) :
    ternary (sat 1 a) = 0 ↔ -1/2 ≤ a ∧ a ≤ 1/2 := by
  unfold ternary sat
  grind

/-- After two measurements this observer has zero error even with a clipped input. -/
def limited (s : State) := satRun cyclingLoop.A cyclingLoop.B cyclingLoop.C
    cyclingLoop.K cyclingLoop.L 1 s

theorem two_measurements (s : State) (k : Nat) :
    (limited s (2+k)).1 - (limited s (2+k)).2 = 0 := by
  let E := cyclingLoop.A - mm cyclingLoop.L cyclingLoop.C
  have h : pow E 2 = 0 := same_iff.1 (by decide +kernel)
  have e : iter E (s.1 - s.2) 2 = 0 := by
    rw [← pow_mv, h]
    funext i
    exact zero_dot _
  unfold limited
  rw [sat_error, iter_add, e, iter_zero]

end Transfer.Quantized
