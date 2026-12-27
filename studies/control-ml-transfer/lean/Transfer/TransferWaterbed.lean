import ControlWaterbed.Examples

namespace Transfer.Waterbed
open ControlWaterbed

/-- The residual subtracts a fraction of the previous sample. -/
def residual (a x prev : Rat) := x - a * prev
def correction (a prev : Rat) := a * prev
def taps (a : Rat) (j : Nat) := if j = 0 then 1 else if j = 1 then -a else 0
def loop (a : Rat) (j : Nat) : Rat := if j = 0 then 0 else a^j
def power (x y : Rat) := (x*x + y*y)/2

theorem split (a x prev : Rat) : residual a x prev + correction a prev = x := by
  unfold residual correction
  grind

theorem causal_inverse (a : Rat) : IsSensitivity (loop a) (taps a) := by
  intro k
  match k with
  | 0 => simp [taps, filter, loop, psum, pulse]; grind
  | 1 => simp [taps, filter, loop, psum, pulse]; grind
  | k+2 =>
    show 0 + filter _ _ (k + 2) = 0
    unfold filter
    rw [psum, psum, psum_congr (n := k + 1) (g := fun _ => 0) fun j hj => by
      unfold taps
      rw [ite_eq_right (show ¬ k + 2 - j = 0 by omega),
        ite_eq_right (show ¬ k + 2 - j = 1 by omega), Rat.mul_zero], psum_const]
    have h : k+2-(k+1) = 1 := by omega
    simp only [loop, taps, h, Nat.sub_self, ite_eq_left, Nat.succ_ne_zero]
    rw [Rat.pow_succ a (k+1)]
    grind

theorem finite_gain_cost {a g : Rat} (ha : a ≠ 0)
    (bound : ∀ u T, psum (fun k => filter (taps a) u k * filter (taps a) u k) T ≤
      g * psum (fun k => u k * u k) T) : 1 < g := by
  apply loop_amplifies (causal_inverse a) rfl _ bound
  exact ⟨1, by simpa [loop] using ha⟩

theorem high_from_low (a : Rat)
    (low : residual a 1 1 * residual a 1 1 < 1) :
    1 < residual a 1 (-1) * residual a 1 (-1) := by
  have h := sq_nonneg a
  unfold residual at *
  grind

/-- The two samples are one full period of a constant plus an alternating signal. -/
def mse (a l h : Rat) := power (residual a (l+h) (l-h)) (residual a (l-h) (l+h))

theorem two_bands (a l h : Rat) :
    mse a l h = (1-a)*(1-a)*l*l + (1+a)*(1+a)*h*h := by
  unfold mse power residual
  grind

theorem crossover (l h : Rat) : mse 1 l h < mse (1/2) l h ↔ 7*h*h < l*l := by
  rw [two_bands, two_bands]
  grind

/-- On a general four-point grid the penalty need only occur outside the quiet band. -/
theorem outside_dc {s : Nat → Rat} {M : Nat} (hs : s 0 = 1) (hm : 0 < M) (hM : M ≤ 4)
    {e : Rat} (he : 0 ≤ e) (he1 : e < 1)
    (low : Cx.normSq (response s M ((⟨0,1⟩ : Cx Rat)^0)) ≤ e*e) :
    ∃ k, 0 < k ∧ k < 4 ∧ 1 < Cx.normSq (response s M ((⟨0,1⟩ : Cx Rat)^k)) := by
  obtain ⟨k,hk,hb,hp⟩ := waterbed grid_four hs hm hM (band := fun j => decide (j = 0)) he he1
    (fun j _ hj => by have : j = 0 := of_decide_eq_true hj; rwa [this])
    ⟨0, by decide, rfl⟩ ⟨1, by decide, rfl⟩
  exact ⟨k, by simp at hb; omega, hk, hp⟩

theorem filter_step (a : Rat) (x : Nat → Rat) (k : Nat) :
    filter (taps a) x (k+1) = residual a (x (k+1)) (x k) := by
  unfold filter
  rw [psum_head, psum_head, psum_congr (g := fun _ => 0) (fun j _ => by
    show taps a (j+1+1) * _ = 0
    simp [taps]), psum_const]
  simp [taps, residual]
  grind

end Transfer.Waterbed
