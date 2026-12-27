import ControlWaterbed.Planar
/-
From continuous to discrete time: the Cayley (Tustin) step keeps certificates in both directions, the forward Euler
step loses stability beyond an exact step length.
-/
namespace ControlWaterbed

/-- `c` times a matrix. -/
def mscale {m n : Nat} (c : Rat) (A : Mat m n) : Mat m n := fun i => c ∙ A i

theorem mscale_mv {m n : Nat} (c : Rat) (A : Mat m n) (x : Vec n) : mv (mscale c A) x = c ∙ mv A x := by
  funext i; exact scale_dot c (A i) x

section Cayley
variable {n : Nat}

/-- `D` is the Cayley transform `(1 - h/2 A)⁻¹ (1 + h/2 A)`. -/
def IsCayley (A : Mat n n) (h : Rat) (D : Mat n n) : Prop :=
  mm (one n - mscale (h / 2) A) D = one n + mscale (h / 2) A

/-- The middle `(1 + D) / 2` of a step. -/
def middle (D : Mat n n) : Mat n n := mscale (1 / 2) (one n + D)

theorem middle_mv (D : Mat n n) (x : Vec n) : mv (middle D) x = (1 / 2 : Rat) ∙ (x + mv D x) := by
  unfold middle; rw [mscale_mv, add_mv, one_mv]

/-- The Cayley step is the implicit midpoint rule: `D x - x = h A z` with `z` halfway between `x` and `D x`. -/
theorem IsCayley.step {A D : Mat n n} {h : Rat} (hc : IsCayley A h D) (x : Vec n) :
    mv D x - x = h ∙ mv A (mv (middle D) x) := by
  have h1 : mv (mm (one n - mscale (h / 2) A) D) x = mv (one n + mscale (h / 2) A) x := by rw [hc]
  rw [mm_mv, sub_mv, add_mv, one_mv, one_mv, mscale_mv, mscale_mv] at h1
  rw [middle_mv, mv_scale, mv_add]
  funext i
  have := congrFun h1 i
  simp only [sub_at, add_at, scale_at] at *
  grind

/-- `z = 0` only for `x = 0`. -/
theorem IsCayley.middle_injective {A D : Mat n n} {h : Rat} (hc : IsCayley A h D) {x : Vec n}
    (hz : mv (middle D) x = 0) : x = 0 := by
  have h1 := hc.step x
  rw [hz, mv_zero, scale_zero] at h1
  rw [middle_mv] at hz
  funext i
  have e1 := congrFun h1 i
  have e2 := congrFun hz i
  simp only [sub_at, add_at, scale_at, zero_at] at *
  grind

/-- **Certificates carry over.** If `Aᵀ P + P A = -Q`, then `Dᵀ P D - P = -(h Zᵀ Q Z)` with `Z = (1 + D) / 2`. -/
theorem cayley_certificate {A P Q D : Mat n n} {h : Rat} (hl : LyapEq A P Q) (hc : IsCayley A h D) :
    SteinEq D P (mscale h (mm (mm (tr (middle D)) Q) (middle D))) := by
  have bil : ∀ x y, dot (mv D x) (mv P (mv D y)) - dot x (mv P y)
      = -(h * dot (mv (middle D) x) (mv Q (mv (middle D) y))) := by
    intro x y
    have ex : mv D x = mv (middle D) x + (h / 2) ∙ mv A (mv (middle D) x) := by
      have h1 := hc.step x
      have h2 := middle_mv D x
      funext i
      have e1 := congrFun h1 i
      have e2 := congrFun h2 i
      simp only [sub_at, add_at, scale_at] at *
      grind
    have ex' : x = mv (middle D) x - (h / 2) ∙ mv A (mv (middle D) x) := by
      have h1 := hc.step x
      have h2 := middle_mv D x
      funext i
      have e1 := congrFun h1 i
      have e2 := congrFun h2 i
      simp only [sub_at, add_at, scale_at] at *
      grind
    have ey : mv D y = mv (middle D) y + (h / 2) ∙ mv A (mv (middle D) y) := by
      have h1 := hc.step y
      have h2 := middle_mv D y
      funext i
      have e1 := congrFun h1 i
      have e2 := congrFun h2 i
      simp only [sub_at, add_at, scale_at] at *
      grind
    have ey' : y = mv (middle D) y - (h / 2) ∙ mv A (mv (middle D) y) := by
      have h1 := hc.step y
      have h2 := middle_mv D y
      funext i
      have e1 := congrFun h1 i
      have e2 := congrFun h2 i
      simp only [sub_at, add_at, scale_at] at *
      grind
    have hq : dot (mv A (mv (middle D) x)) (mv P (mv (middle D) y))
        + dot (mv (middle D) x) (mv P (mv A (mv (middle D) y))) = -dot (mv (middle D) x) (mv Q (mv (middle D) y)) := by
      generalize mv (middle D) x = z
      generalize mv (middle D) y = w
      have h1 : dot z (mv (mm (tr A) P + mm P A) w) = dot z (mv (-Q) w) := by rw [hl]
      have h2 : mv (-Q) w = (-1 : Rat) ∙ mv Q w := by
        rw [← mscale_mv]; congr 1; funext i j; show -Q i j = -1 * Q i j; grind
      rw [add_mv, dot_add, mm_mv, mm_mv, dot_mv z (tr A), tr_tr, h2, dot_scale] at h1
      grind
    rw [ex, ey]
    conv => lhs; rhs; rw [ex', ey']
    generalize mv (middle D) x = z at *
    generalize mv (middle D) y = w at *
    simp only [mv_add, mv_sub, mv_scale, dot_add, add_dot, dot_sub, sub_dot, dot_scale, scale_dot]
    grind
  refine mat_ext fun y => vec_ext fun x => ?_
  have h2 : mv (-mscale h (mm (mm (tr (middle D)) Q) (middle D))) y
      = (-1 : Rat) ∙ mv (mscale h (mm (mm (tr (middle D)) Q) (middle D))) y := by
    rw [← mscale_mv]; congr 1; funext i j; simp only [neg_at, mscale, scale_at]; grind
  rw [h2, sub_mv, dot_sub, mm_mv, mm_mv, dot_mv x (tr D), tr_tr, bil, mscale_mv, dot_scale, dot_scale, mm_mv, mm_mv,
    dot_mv x (tr (middle D)), tr_tr]
  grind

theorem cayley_loss_pos {A Q D : Mat n n} {h : Rat} (h0 : 0 < h) (hQ : PosDef Q) (hc : IsCayley A h D) :
    PosDef (mscale h (mm (mm (tr (middle D)) Q) (middle D))) := by
  intro x hx
  have h1 : quad (mscale h (mm (mm (tr (middle D)) Q) (middle D))) x = h * quad Q (mv (middle D) x) := by
    rw [← quad_congruence]; unfold quad; rw [mscale_mv, dot_scale]
  rw [h1]
  exact Rat.mul_pos h0 (hQ _ fun e => hx (hc.middle_injective e))

/-- A system with a continuous certificate stays stable for every step length. -/
theorem cayley_stable {A P Q D : Mat n n} {h : Rat} (h0 : 0 < h) (hP : PosDef P) (hQ : PosDef Q) (hl : LyapEq A P Q)
    (hc : IsCayley A h D) : Stable D :=
  stein_stable hP (cayley_loss_pos h0 hQ hc) (cayley_certificate hl hc)

/-- With a continuous certificate the Cayley step exists for every step length. -/
theorem cayley_exists {A P Q : Mat n n} {h : Rat} (h0 : 0 < h) (hP : PosDef P) (hQ : PosDef Q) (hl : LyapEq A P Q) :
    ∃ D, IsCayley A h D := by
  obtain ⟨N, hN, _⟩ := inverse_of_injective (M := one n - mscale (h / 2) A) fun x hx => by
    rw [sub_mv, one_mv, mscale_mv] at hx
    have h1 : x = (h / 2) ∙ mv A x := by
      funext i; have := congrFun hx i; simp only [sub_at, scale_at, zero_at] at *; grind
    have h2 := hl.rate x
    have h3 : dot x (mv P x) = h / 2 * dot (mv A x) (mv P x) := by
      conv => lhs; lhs; rw [h1]
      rw [scale_dot]
    have h4 : dot x (mv P x) = h / 2 * dot x (mv P (mv A x)) := by
      conv => lhs; rhs; rw [h1]
      rw [mv_scale, dot_scale]
    have h5 := hP.semi x
    apply hQ.eq_zero
    apply Rat.not_lt.1
    intro h6
    have h7 := Rat.mul_pos h0 h6
    have h8 : h * (dot (mv A x) (mv P x) + dot x (mv P (mv A x))) = h * -quad Q x := by rw [h2]
    have h9 : quad P x = dot x (mv P x) := rfl
    clear h1 h2
    grind
  exact ⟨mm N (one n + mscale (h / 2) A), by unfold IsCayley; rw [← mm_assoc, hN, one_mm]⟩

/-- **Cayley equivalence.** For any step length, a rational system has a continuous Lyapunov certificate iff its
Cayley step is stable. -/
theorem cayley_equivalence {A D : Mat n n} {h : Rat} (h0 : 0 < h) (hc : IsCayley A h D) :
    (∃ P Q, PosDef P ∧ PosDef Q ∧ LyapEq A P Q) ↔ Stable D := by
  constructor
  · rintro ⟨P, Q, hP, hQ, hl⟩
    exact cayley_stable h0 hP hQ hl hc
  · intro hs
    obtain ⟨P, R, hP, hR, he⟩ := converse_stein hs
    refine ⟨P, -(mm (tr A) P + mm P A), hP, fun z hz => ?_, by funext i j; simp only [add_at, neg_at]; grind⟩
    -- every state is the middle of a step
    obtain ⟨x, hx⟩ := onto_of_injective (M := middle D) (fun x => hc.middle_injective) z
    have hx0 : x ≠ 0 := fun e => hz (by rw [← hx, e, mv_zero])
    have h1 := cayley_certificate (Q := -(mm (tr A) P + mm P A)) (P := P)
      (by funext i j; simp only [add_at, neg_at]; grind) hc
    have h2 := h1.drop x
    have h3 := he.drop x
    have h4 := hR x hx0
    have h5 : quad (mscale h (mm (mm (tr (middle D)) (-(mm (tr A) P + mm P A))) (middle D))) x
        = h * quad (-(mm (tr A) P + mm P A)) z := by
      rw [← hx, ← quad_congruence]; unfold quad; rw [mscale_mv, dot_scale]
    rw [h5] at h2
    exact mul_pos_cancel h0 (by grind)

end Cayley

/-- For two states: a Hurwitz system and its Cayley step are stable together, for every step length. -/
theorem hurwitz_iff_cayley {A D : Mat 2 2} {h : Rat} (h0 : 0 < h) (hc : IsCayley A h D) : Hurwitz A ↔ Jury D := by
  rw [hurwitz_iff, cayley_equivalence h0 hc, schur_cohn]

/-! ### The forward Euler step -/

/-- The forward Euler step `1 + h A`. -/
def euler {n : Nat} (A : Mat n n) (h : Rat) : Mat n n := one n + mscale h A

theorem euler_trace (A : Mat 2 2) (h : Rat) : trace (euler A h) = 2 + h * trace A := by
  show (1 + h * A 0 0) + (1 + h * A 1 1) = _; unfold trace; grind

theorem euler_det (A : Mat 2 2) (h : Rat) : det (euler A h) = 1 + h * trace A + h * h * det A := by
  show (1 + h * A 0 0) * (1 + h * A 1 1) - (0 + h * A 0 1) * (0 + h * A 1 0) = _; unfold trace det; grind

/-- **Exact range of stable Euler steps** for a Hurwitz system with two states. -/
theorem euler_iff {A : Mat 2 2} (hA : Hurwitz A) {h : Rat} (h0 : 0 < h) :
    Stable (euler A h) ↔ h * det A < -trace A ∧ 0 < 4 + 2 * h * trace A + h * h * det A := by
  rw [schur_cohn]
  unfold Jury
  rw [euler_trace, euler_det]
  obtain ⟨h1, h2⟩ := hA
  have h3 := Rat.mul_pos (Rat.mul_pos h0 h0) h2
  constructor
  · rintro ⟨_, k2, k3⟩
    have k4 : 0 < h * (-trace A - h * det A) := by grind
    have := mul_pos_cancel h0 k4
    exact ⟨by grind, by grind⟩
  · rintro ⟨k1, k2⟩
    have := Rat.mul_pos h0 (show 0 < -trace A - h * det A by grind)
    exact ⟨by grind, by grind, by grind⟩

/-- With a complex pair of eigenvalues the only limit is `h < -tr A / det A`, which is `-2 Re(lam) / |lam|^2`. -/
theorem euler_iff_complex {A : Mat 2 2} (hA : Hurwitz A) (hc : trace A * trace A < 4 * det A) {h : Rat} (h0 : 0 < h) :
    Stable (euler A h) ↔ h < -trace A / det A := by
  rw [euler_iff hA h0, Rat.lt_div_iff hA.2]
  refine ⟨fun k => k.1, fun k => ⟨k, ?_⟩⟩
  have h1 := sq_nonneg (4 + h * trace A)
  have h2 := Rat.mul_pos (Rat.mul_pos h0 h0) (show 0 < 4 * det A - trace A * trace A by grind)
  grind

/-- The plant with eigenvalues `-a + b i` and `-a - b i`. -/
def spiral (a b : Rat) : Mat 2 2 := mat2 (-a) (-b) b (-a)

/-- Along the spiral every Euler step multiplies the squared length by `(1 - h a)^2 + (h b)^2`, exactly. -/
theorem euler_spiral (a b h : Rat) (x : Vec 2) (k : Nat) :
    dot (iter (euler (spiral a b) h) x k) (iter (euler (spiral a b) h) x k)
      = ((1 - h * a) * (1 - h * a) + h * b * (h * b)) ^ k * dot x x := by
  induction k with
  | zero => rw [Rat.pow_zero, Rat.one_mul]; rfl
  | succ k ih =>
    have e : ∀ y : Vec 2, dot (mv (euler (spiral a b) h) y) (mv (euler (spiral a b) h) y)
        = ((1 - h * a) * (1 - h * a) + h * b * (h * b)) * dot y y := by
      intro y
      rw [dot_two, dot_two, mv_two, mv_two]
      show ((1 + h * -a) * y 0 + (0 + h * -b) * y 1) * ((1 + h * -a) * y 0 + (0 + h * -b) * y 1)
        + ((0 + h * b) * y 0 + (1 + h * -a) * y 1) * ((0 + h * b) * y 0 + (1 + h * -a) * y 1) = _
      grind
    rw [iter, e, ih, Rat.pow_succ]; grind

/-- **Three regimes of the Euler step.** Below `2 a / (a^2 + b^2)` all motions tend to zero, at that value all
lengths are kept, and above it every nonzero motion is unbounded. -/
theorem euler_spiral_regimes {a b h : Rat} (ha : 0 < a) (h0 : 0 < h) :
    (Stable (euler (spiral a b) h) ↔ h < 2 * a / (a * a + b * b)) ∧
    (h = 2 * a / (a * a + b * b) → ∀ x k, dot (iter (euler (spiral a b) h) x k) (iter (euler (spiral a b) h) x k) = dot x x) ∧
    (2 * a / (a * a + b * b) < h → ∀ x, x ≠ 0 → ∀ M, ∃ k,
      M < dot (iter (euler (spiral a b) h) x k) (iter (euler (spiral a b) h) x k)) := by
  have hb := sq_nonneg b
  have haa := Rat.mul_pos ha ha
  have hp : 0 < a * a + b * b := by grind
  have key : (1 - h * a) * (1 - h * a) + h * b * (h * b) = 1 - h * (2 * a - h * (a * a + b * b)) := by grind
  have grow : 2 * a / (a * a + b * b) < h → ∀ x, x ≠ 0 → ∀ M, ∃ k,
      M < dot (iter (euler (spiral a b) h) x k) (iter (euler (spiral a b) h) x k) := by
    intro hh x hx M
    rw [Rat.div_lt_iff hp] at hh
    have h1 := Rat.mul_pos h0 (show 0 < h * (a * a + b * b) - 2 * a by grind)
    obtain ⟨k, hk⟩ := pow_unbounded (a := 1 - h * (2 * a - h * (a * a + b * b))) (by grind) (M / dot x x)
    refine ⟨k, ?_⟩
    rw [euler_spiral, key]
    exact (Rat.div_lt_iff (dot_self_pos hx)).1 hk
  have still : h = 2 * a / (a * a + b * b) → ∀ x k,
      dot (iter (euler (spiral a b) h) x k) (iter (euler (spiral a b) h) x k) = dot x x := by
    intro hh x k
    have h1 : h * (a * a + b * b) = 2 * a := by rw [hh]; exact div_mul_self hp
    have h2 : 1 - h * (2 * a - h * (a * a + b * b)) = 1 := by rw [h1]; grind
    rw [euler_spiral, key, h2]
    have : (1 : Rat) ^ k = 1 := by
      induction k with
      | zero => exact Rat.pow_zero 1
      | succ k ih => rw [Rat.pow_succ, ih]; grind
    rw [this, Rat.one_mul]
  refine ⟨⟨fun hs => ?_, fun hh => ?_⟩, still, grow⟩
  · have hx : vec2 1 0 ≠ 0 := fun e => absurd (show (1 : Rat) = 0 from congrFun e 0) (by decide)
    have ht := (hs (vec2 1 0)).dot_self
    have hd : dot (vec2 1 0) (vec2 1 0) = 1 := by rw [dot_two]; simp only [vec2_zero, vec2_one]; grind
    apply Rat.not_le.1
    intro hc
    refine not_tends_zero (c := 1) (by decide) (fun N => ⟨N, Nat.le_refl N, ?_⟩) ht
    rw [euler_spiral, key, hd, Rat.mul_one]
    apply one_le_pow
    rw [div_le_iff hp] at hc
    have := Rat.mul_nonneg (Rat.le_of_lt h0) (show 0 ≤ h * (a * a + b * b) - 2 * a by grind)
    grind
  · rw [Rat.lt_div_iff hp] at hh
    have h1 := Rat.mul_pos h0 (show 0 < 2 * a - h * (a * a + b * b) by grind)
    intro x
    refine vanishes_of_sq (y := fun k => dot x x * (1 - h * (2 * a - h * (a * a + b * b))) ^ k) ?_ fun k => ?_
    · refine tends_geometric ?_ (by grind)
      rw [← key]
      have := sq_nonneg (1 - h * a)
      have := sq_nonneg (h * b)
      grind
    · rw [euler_spiral, key, Rat.mul_comm]; exact Rat.le_refl

end ControlWaterbed
