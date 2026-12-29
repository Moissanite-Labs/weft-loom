import ControlWaterbed.Sum
/-
The waterbed law in the time domain, for loops with infinite responses: every strictly proper loop that is not zero
amplifies some disturbance.
-/
namespace ControlWaterbed

/-- The signal `a` filtered by the response `s`. -/
def filter (s a : Nat → Rat) (k : Nat) : Rat := psum (fun j => s j * a (k - j)) (k + 1)

/-- The unit pulse. -/
def pulse (k : Nat) : Rat := if k = 0 then 1 else 0

theorem filter_pulse (s : Nat → Rat) (k : Nat) : filter s pulse k = s k := by
  unfold filter
  rw [psum, psum_congr (g := fun _ => 0) fun j hj => by
    simp only [pulse, ite_eq_right (show k - j ≠ 0 by omega)]; grind, psum_const]
  simp only [pulse, Nat.sub_self, ite_eq_left]; grind

/-- `s` answers disturbances of the loop with response `l`: `s + l * s = pulse`. -/
def IsSensitivity (l s : Nat → Rat) : Prop := ∀ k, s k + filter l s k = pulse k

/-- The sensitivity of a strictly proper loop starts with 1, and is not constant unless the loop is zero. -/
theorem sensitivity_starts {l s : Nat → Rat} (h : IsSensitivity l s) (h0 : l 0 = 0) :
    s 0 = 1 ∧ ((∃ j, l j ≠ 0) → ∃ j, 0 < j ∧ s j ≠ 0) := by
  have h1 : s 0 = 1 := by
    have := h 0
    simp only [filter, psum, pulse, ite_eq_left, h0] at this
    grind
  refine ⟨h1, fun ⟨j, hj⟩ => Classical.byContradiction fun hn => hj ?_⟩
  have h2 : ∀ k, 0 < k → s k = 0 := fun k hk => Classical.byContradiction fun e => hn ⟨k, hk, e⟩
  by_cases hj0 : j = 0
  · rw [hj0]; exact h0
  have h3 := h j
  have h4 : filter l s j = l j := by
    unfold filter
    rw [psum, psum_congr (g := fun _ => 0) fun i hi => by rw [h2 (j - i) (by omega)]; grind, psum_const,
      Nat.sub_self, h1]; grind
  rw [h4, h2 j (by omega)] at h3
  simp only [pulse, ite_eq_right hj0] at h3
  grind

/-- **Every nonzero strictly proper loop amplifies.** Any number `g` that bounds the energy gain of the sensitivity
over all disturbances and all horizons is greater than 1. In the language of frequencies: the peak of `|S|^2` over
the whole circle exceeds 1. -/
theorem loop_amplifies {l s : Nat → Rat} (h : IsSensitivity l s) (h0 : l 0 = 0) (hl : ∃ j, l j ≠ 0) {g : Rat}
    (hg : ∀ a T, psum (fun k => filter s a k * filter s a k) T ≤ g * psum (fun k => a k * a k) T) : 1 < g := by
  obtain ⟨h1, h2⟩ := sensitivity_starts h h0
  obtain ⟨j, hj, hsj⟩ := h2 hl
  have h3 := hg pulse (j + 1)
  rw [psum_congr fun k _ => by rw [filter_pulse], psum_head] at h3
  rw [psum_head (fun k => pulse k * pulse k), psum_congr (f := fun k => pulse (k + 1) * pulse (k + 1))
    (g := fun _ => 0) (fun k _ => by simp only [pulse, ite_eq_right (Nat.succ_ne_zero k)]; grind), psum_const] at h3
  obtain ⟨i, rfl⟩ : ∃ i, j = i + 1 := ⟨j - 1, by omega⟩
  have h4 := term_le_psum (f := fun k => s (k + 1) * s (k + 1)) (n := i + 1) (k := i) (fun k _ => sq_nonneg _) (by omega)
  have h5 := sq_pos hsj
  rw [h1] at h3
  simp only [pulse, ite_eq_left] at h3
  grind

end ControlWaterbed
