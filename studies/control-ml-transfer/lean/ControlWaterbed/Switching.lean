import ControlWaterbed.Planar
/-
Switched systems: a common quadratic certificate handles every switching sequence, separate certificates do not,
and separate certificates suffice when switches are rare enough.
-/
namespace ControlWaterbed

section Switching
variable {n m : Nat}

/-- The motion under a sequence of matrices. -/
def switched (S : Nat → Mat n n) (x : Vec n) : Nat → Vec n
  | 0 => x
  | k + 1 => mv (S k) (switched S x k)

theorem common_iter {P : Mat n n} {S : Nat → Mat n n} {r : Rat} (h0 : 0 ≤ r) (h : ∀ k, Contracts P (S k) r)
    (x : Vec n) (k : Nat) : quad P (switched S x k) ≤ r ^ k * quad P x := by
  induction k with
  | zero => rw [Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
  | succ k ih =>
    have h1 := h k (switched S x k)
    have h2 := mul_le_left ih h0
    rw [switched, Rat.pow_succ]; grind

/-- **One common certificate covers all switching sequences.** -/
theorem common_stable {P : Mat n n} (hP : PosDef P) {S : Nat → Mat n n} {r : Rat} (h0 : 0 ≤ r) (h1 : r < 1)
    (h : ∀ k, Contracts P (S k) r) (x : Vec n) : Vanishes (switched S x) := by
  apply vanishes_of_quad hP
  exact tends_of_abs_le (tends_geometric (c := quad P x) h0 h1) fun k => by
    have h2 := common_iter h0 h x k
    have h3 := hP.semi (switched S x k)
    exact ⟨by grind, by grind⟩

/-- Finitely many modes that decrease one form share one contraction factor. -/
theorem common_rate {P : Mat n n} (hP : PosDef P) (M : Fin m → Mat n n)
    (h : ∀ i x, x ≠ 0 → quad P (mv (M i) x) < quad P x) : ∃ r, 0 ≤ r ∧ r < 1 ∧ ∀ i, Contracts P (M i) r := by
  induction m with
  | zero => exact ⟨0, by decide, by decide, fun i => i.elim0⟩
  | succ m ih =>
    obtain ⟨r, r0, r1, hr⟩ := ih (fun i => M i.succ) fun i => h i.succ
    obtain ⟨a, a0, a1, ha⟩ := stein_contracts (A := M 0) (Q := P - mm (mm (tr (M 0)) P) (M 0)) hP
      (fun x hx => by rw [quad_sub_mat, quad_congruence]; have := h 0 x hx; grind)
      (by funext i j; simp only [sub_at, neg_at]; grind)
    refine ⟨larger r (1 - a), by have := le_larger_left r (1 - a); grind, by unfold larger; grind, fun i x => ?_⟩
    have h2 := hP.semi x
    refine Fin.cases ?_ (fun i => ?_) i
    · exact Rat.le_trans (ha x) (mul_le_right (le_larger_right r (1 - a)) h2)
    · exact Rat.le_trans (hr i x) (mul_le_right (le_larger_left r (1 - a)) h2)

/-- **Arbitrary switching.** If one positive definite form decreases strictly under each of finitely many modes, then
every switching sequence drives every state to zero. -/
theorem arbitrary_switching {P : Mat n n} (hP : PosDef P) (M : Fin m → Mat n n)
    (h : ∀ i x, x ≠ 0 → quad P (mv (M i) x) < quad P x) (s : Nat → Fin m) (x : Vec n) :
    Vanishes (switched (fun k => M (s k)) x) := by
  obtain ⟨r, r0, r1, hr⟩ := common_rate hP M h
  exact common_stable hP r0 r1 (fun k => hr (s k)) x

/-- The sequence `A₂, A₁, A₂, A₁, ...` -/
def alternate (A₁ A₂ : Mat n n) (k : Nat) : Mat n n := if k % 2 = 0 then A₂ else A₁

/-- Two alternating steps are one step of the product. -/
theorem alternate_even (A₁ A₂ : Mat n n) (x : Vec n) (k : Nat) :
    switched (alternate A₁ A₂) x (2 * k) = iter (mm A₁ A₂) x k := by
  induction k with
  | zero => rfl
  | succ k ih =>
    have e1 : (2 * k + 1) % 2 ≠ 0 := by omega
    have e0 : 2 * k % 2 = 0 := by omega
    show mv (alternate A₁ A₂ (2 * k + 1)) (mv (alternate A₁ A₂ (2 * k)) (switched (alternate A₁ A₂) x (2 * k))) = _
    rw [ih, iter, mm_mv]
    unfold alternate
    rw [ite_eq_left e0, ite_eq_right e1]

/-- An eigenvector of the product with `mu ^ 2 > 1` makes the alternating motion unbounded. -/
theorem alternate_unbounded {A₁ A₂ : Mat n n} {v : Vec n} {mu : Rat} (hv : v ≠ 0) (h : mv (mm A₁ A₂) v = mu ∙ v)
    (hm : 1 < mu * mu) (M : Rat) :
    ∃ k, M < dot (switched (alternate A₁ A₂) v k) (switched (alternate A₁ A₂) v k) := by
  obtain ⟨k, hk⟩ := eigen_unbounded hv h hm M
  exact ⟨2 * k, by rwa [alternate_even]⟩

/-- Then the two modes have no common certificate at all. -/
theorem no_common_certificate {A₁ A₂ : Mat n n} {v : Vec n} {mu : Rat} (hv : v ≠ 0) (h : mv (mm A₁ A₂) v = mu ∙ v)
    (hm : 1 < mu * mu) : ¬ ∃ P : Mat n n, PosDef P ∧ (∀ x, x ≠ 0 → quad P (mv A₁ x) < quad P x) ∧
      ∀ x, x ≠ 0 → quad P (mv A₂ x) < quad P x := by
  rintro ⟨P, hP, h1, h2⟩
  have h3 : quad P (mv (mm A₁ A₂) v) < quad P v := by
    rw [mm_mv]
    by_cases e : mv A₂ v = 0
    · rw [e, mv_zero, quad_zero]; exact hP v hv
    · have := h1 _ e; have := h2 v hv; grind
  rw [h, quad_scale] at h3
  have := Rat.mul_pos (show 0 < mu * mu - 1 by grind) (hP v hv)
  grind

/-! ### Rare switches -/

/-- The state at the start of each stay: stay `j` applies mode `s j` for `t j` steps. -/
def stays (M : Fin m → Mat n n) (s : Nat → Fin m) (t : Nat → Nat) (x : Vec n) : Nat → Vec n
  | 0 => x
  | j + 1 => iter (M (s j)) (stays M s t x j) (t j)

/-- **Dwell time.** Each mode has its own certificate `P i` with factor `r`, and `P i <= mu P j` for all pairs. If
every stay lasts at least `T` steps with `mu r^T < 1`, the motion tends to zero. -/
theorem dwell_time {P M : Fin m → Mat n n} (hP : ∀ i, PosDef (P i)) {r mu : Rat} (r0 : 0 ≤ r) (r1 : r ≤ 1)
    (mu0 : 0 ≤ mu) (hr : ∀ i, Contracts (P i) (M i) r) (hmu : ∀ i j x, quad (P i) x ≤ mu * quad (P j) x) {T : Nat}
    (hT : mu * r ^ T < 1) (s : Nat → Fin m) (t : Nat → Nat) (ht : ∀ j, T ≤ t j) (x : Vec n) :
    Vanishes (stays M s t x) := by
  have q0 : 0 ≤ mu * r ^ T := Rat.mul_nonneg mu0 (pow_nonneg r0 T)
  have h1 : ∀ j, quad (P (s j)) (stays M s t x j) ≤ (mu * r ^ T) ^ j * quad (P (s 0)) x := by
    intro j
    induction j with
    | zero => rw [Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
    | succ j ih =>
      have k1 := hmu (s (j + 1)) (s j) (stays M s t x (j + 1))
      have k2 := contracts_iter (hr (s j)) r0 (stays M s t x j) (t j)
      have k3 := mul_le_right (pow_le_pow_of_le_one r0 r1 (ht j)) ((hP (s j)).semi (stays M s t x j))
      have k4 := mul_le_left (Rat.le_trans k2 k3) mu0
      have k5 := mul_le_left ih q0
      have k6 : stays M s t x (j + 1) = iter (M (s j)) (stays M s t x j) (t j) := rfl
      rw [← k6] at k4
      rw [Rat.pow_succ]
      grind
  apply vanishes_of_quad (hP (s 0))
  have h2 := (tends_geometric (c := quad (P (s 0)) x) q0 hT).mul_const mu
  have e : mu * 0 = 0 := by grind
  rw [e] at h2
  exact tends_of_abs_le h2 fun j => by
    have k1 := hmu (s 0) (s j) (stays M s t x j)
    have k2 := mul_le_left (h1 j) mu0
    have k3 := (hP (s 0)).semi (stays M s t x j)
    exact ⟨by grind, by grind⟩

end Switching

end ControlWaterbed
