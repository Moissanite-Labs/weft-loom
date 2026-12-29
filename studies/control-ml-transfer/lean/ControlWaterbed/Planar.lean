import ControlWaterbed.Lyapunov
/-
Two states: the exact Schur-Cohn test in discrete time and the exact Hurwitz test in continuous time, each
equivalent to a rational Lyapunov certificate.
-/
namespace ControlWaterbed

theorem sum_two (f : Fin 2 → Rat) : sum f = f 0 + f 1 := by
  show f 0 + (f 1 + 0) = _; grind

theorem sum_three (f : Fin 3 → Rat) : sum f = f 0 + f 1 + f 2 := by
  show f 0 + (f 1 + (f 2 + 0)) = _; grind

theorem dot_two (x y : Vec 2) : dot x y = x 0 * y 0 + x 1 * y 1 := sum_two _

theorem quad_two (P : Mat 2 2) (x : Vec 2) :
    quad P x = x 0 * (P 0 0 * x 0 + P 0 1 * x 1) + x 1 * (P 1 0 * x 0 + P 1 1 * x 1) := by
  unfold quad mv; rw [dot_two, dot_two, dot_two]

theorem vec2_ext {x y : Vec 2} (h0 : x 0 = y 0) (h1 : x 1 = y 1) : x = y := by
  funext i
  match i with
  | ⟨0, _⟩ => exact h0
  | ⟨1, _⟩ => exact h1

theorem mat2_ext {A B : Mat 2 2} (h00 : A 0 0 = B 0 0) (h01 : A 0 1 = B 0 1) (h10 : A 1 0 = B 1 0)
    (h11 : A 1 1 = B 1 1) : A = B := by
  funext i
  match i with
  | ⟨0, _⟩ => exact vec2_ext h00 h01
  | ⟨1, _⟩ => exact vec2_ext h10 h11

/-- The vector `(a, b)`. -/
def vec2 (a b : Rat) : Vec 2 := fun i => if i = 0 then a else b

@[simp] theorem vec2_zero (a b : Rat) : vec2 a b 0 = a := rfl
@[simp] theorem vec2_one (a b : Rat) : vec2 a b 1 = b := rfl

/-- The matrix with rows `(a, b)` and `(c, d)`. -/
def mat2 (a b c d : Rat) : Mat 2 2 := fun i => if i = 0 then vec2 a b else vec2 c d

@[simp] theorem mat2_00 (a b c d : Rat) : mat2 a b c d 0 0 = a := rfl
@[simp] theorem mat2_01 (a b c d : Rat) : mat2 a b c d 0 1 = b := rfl
@[simp] theorem mat2_10 (a b c d : Rat) : mat2 a b c d 1 0 = c := rfl
@[simp] theorem mat2_11 (a b c d : Rat) : mat2 a b c d 1 1 = d := rfl

/-- The sum of the diagonal. -/
def trace (A : Mat 2 2) : Rat := A 0 0 + A 1 1

/-- The determinant. -/
def det (A : Mat 2 2) : Rat := A 0 0 * A 1 1 - A 0 1 * A 1 0

theorem mv_two (A : Mat 2 2) (x : Vec 2) (i : Fin 2) : mv A x i = A i 0 * x 0 + A i 1 * x 1 := dot_two _ _

theorem ne_zero_two {x : Vec 2} (h : x ≠ 0) : 0 < x 0 * x 0 + x 1 * x 1 := by
  have := dot_self_pos h; rwa [dot_two] at this

/-- Strict decrease of one positive form at every nonzero state is enough for stability. -/
theorem stable_of_drop {n : Nat} {A P : Mat n n} (hP : PosDef P) (h : ∀ x, x ≠ 0 → quad P (mv A x) < quad P x) :
    Stable A :=
  stein_stable (Q := P - mm (mm (tr A) P) A) hP (fun x hx => by
    rw [quad_sub_mat, quad_congruence]; have := h x hx; grind)
    (by funext i j; simp only [sub_at, neg_at]; grind)

/-! ### Discrete time -/

/-- The Schur-Cohn conditions `|tr A| < 1 + det A` and `det A < 1`. -/
def Jury (A : Mat 2 2) : Prop := trace A < 1 + det A ∧ -trace A < 1 + det A ∧ det A < 1

instance (A : Mat 2 2) : Decidable (Jury A) := by unfold Jury; infer_instance

/-- The certificate matrix of the Schur-Cohn test, a polynomial in the entries of `A`. -/
def juryForm (A : Mat 2 2) : Mat 2 2 :=
  let p := (A 0 0 - 1) * (A 1 1 + 1) - A 0 1 * A 1 0
  let r := (A 0 0 + 1) * (A 1 1 - 1) - A 0 1 * A 1 0
  let q := (1 + trace A + det A) * (1 - trace A + det A)
  mat2 (q + r * r + 4 * A 1 0 * A 1 0) (-(2 * r * A 0 1 + 2 * p * A 1 0))
    (-(2 * r * A 0 1 + 2 * p * A 1 0)) (q + p * p + 4 * A 0 1 * A 0 1)

theorem juryForm_value (A : Mat 2 2) (x : Vec 2) :
    quad (juryForm A) x = (1 + trace A + det A) * (1 - trace A + det A) * (x 0 * x 0 + x 1 * x 1)
      + (((A 0 0 + 1) * (A 1 1 - 1) - A 0 1 * A 1 0) * x 0 - 2 * A 0 1 * x 1)
        * (((A 0 0 + 1) * (A 1 1 - 1) - A 0 1 * A 1 0) * x 0 - 2 * A 0 1 * x 1)
      + (((A 0 0 - 1) * (A 1 1 + 1) - A 0 1 * A 1 0) * x 1 - 2 * A 1 0 * x 0)
        * (((A 0 0 - 1) * (A 1 1 + 1) - A 0 1 * A 1 0) * x 1 - 2 * A 1 0 * x 0) := by
  rw [quad_two]
  simp only [juryForm, mat2_00, mat2_01, mat2_10, mat2_11]
  grind

theorem juryForm_drop (A : Mat 2 2) (x : Vec 2) :
    quad (juryForm A) (mv A x) = quad (juryForm A) x - 2 * (1 - det A) * (1 - trace A + det A)
      * (((A 0 0 + 1) * x 0 + A 0 1 * x 1) * ((A 0 0 + 1) * x 0 + A 0 1 * x 1)
        + (A 1 0 * x 0 + (A 1 1 + 1) * x 1) * (A 1 0 * x 0 + (A 1 1 + 1) * x 1)) := by
  rw [juryForm_value, juryForm_value, mv_two, mv_two]
  unfold trace det
  generalize A 0 0 = a
  generalize A 0 1 = b
  generalize A 1 0 = c
  generalize A 1 1 = d
  generalize x 0 = u
  generalize x 1 = v
  grind

theorem stable_of_jury {A : Mat 2 2} (h : Jury A) : Stable A := by
  obtain ⟨h1, h2, h3⟩ := h
  have hp : 0 < 1 + trace A + det A := by grind
  have hm : 0 < 1 - trace A + det A := by grind
  have hq := Rat.mul_pos hp hm
  refine stable_of_drop (P := juryForm A) (fun x hx => ?_) fun x hx => ?_
  · rw [juryForm_value]
    have h4 := Rat.mul_pos hq (ne_zero_two hx)
    have h5 := sq_nonneg (((A 0 0 + 1) * (A 1 1 - 1) - A 0 1 * A 1 0) * x 0 - 2 * A 0 1 * x 1)
    have h6 := sq_nonneg (((A 0 0 - 1) * (A 1 1 + 1) - A 0 1 * A 1 0) * x 1 - 2 * A 1 0 * x 0)
    grind
  · rw [juryForm_drop]
    have h4 : vec2 ((A 0 0 + 1) * x 0 + A 0 1 * x 1) (A 1 0 * x 0 + (A 1 1 + 1) * x 1) ≠ 0 := by
      intro e
      have e0 : (A 0 0 + 1) * x 0 + A 0 1 * x 1 = 0 := congrFun e 0
      have e1 : A 1 0 * x 0 + (A 1 1 + 1) * x 1 = 0 := congrFun e 1
      have k0 : (1 + trace A + det A) * x 0 = 0 := by unfold trace det; grind
      have k1 : (1 + trace A + det A) * x 1 = 0 := by unfold trace det; grind
      refine hx (vec2_ext ?_ ?_)
      · rcases Rat.mul_eq_zero.1 k0 with h | h
        · grind
        · exact h
      · rcases Rat.mul_eq_zero.1 k1 with h | h
        · grind
        · exact h
    have h5 := ne_zero_two h4
    simp only [vec2_zero, vec2_one] at h5
    have h6 := Rat.mul_pos (Rat.mul_pos (show 0 < 2 * (1 - det A) by grind) hm) h5
    grind

/-- The trace of the powers obeys the second-order recursion. -/
theorem trace_pow (A : Mat 2 2) (k : Nat) :
    trace (pow A (k + 2)) = trace A * trace (pow A (k + 1)) - det A * trace (pow A k) := by
  have h : ∀ i j, pow A (k + 1) i j = A i 0 * pow A k 0 j + A i 1 * pow A k 1 j :=
    fun i j => sum_two fun l => A i l * pow A k l j
  have h' : ∀ i j, pow A (k + 2) i j = A i 0 * pow A (k + 1) 0 j + A i 1 * pow A (k + 1) 1 j :=
    fun i j => sum_two fun l => A i l * pow A (k + 1) l j
  unfold trace det
  rw [h', h', h, h, h, h]
  grind

theorem det_pow (A : Mat 2 2) (k : Nat) : det (pow A k) = det A ^ k := by
  induction k with
  | zero => rw [Rat.pow_zero]; show (1 : Rat) * 1 - 0 * 0 = 1; grind
  | succ k ih =>
    have h : ∀ i j, pow A (k + 1) i j = A i 0 * pow A k 0 j + A i 1 * pow A k 1 j :=
    fun i j => sum_two fun l => A i l * pow A k l j
    rw [Rat.pow_succ, ← ih]
    unfold det
    rw [h, h, h, h]
    grind

theorem sign_sq (k : Nat) : (-1 : Rat) ^ k * (-1) ^ k = 1 := by
  induction k with
  | zero => simp only [Rat.pow_zero]; grind
  | succ k ih => simp only [Rat.pow_succ]; grind

theorem stable_entries {n : Nat} {A : Mat n n} (h : Stable A) (i j : Fin n) : Tends (fun k => pow A k i j) 0 :=
  (h (fun i => one n i j) i).congr fun k => by
    rw [← pow_mv]
    exact congrFun (congrFun (mm_one (pow A k)) i) j

/-- A second-order recursion whose characteristic polynomial is not positive at 1 does not decay. -/
theorem recursion_persists {s : Nat → Rat} {t d : Rat} (hd : d < 1) (h0 : s 0 = 2) (h1 : s 1 = t)
    (hs : ∀ k, s (k + 2) = t * s (k + 1) - d * s k) (hd' : -1 < d) (ht : 1 + d ≤ t) : ¬ Tends s 0 := by
  have key : ∀ k, 0 ≤ s k ∧ 0 ≤ s (k + 1) ∧ 1 - d ≤ s (k + 1) - d * s k := by
    intro k
    induction k with
    | zero => rw [h0, h1]; exact ⟨by decide, by grind, by grind⟩
    | succ k ih =>
      obtain ⟨i1, i2, i3⟩ := ih
      have h2 := Rat.mul_nonneg (show 0 ≤ t - 1 - d by grind) i2
      have h3 := hs k
      have h4 : 1 - d ≤ s (k + 2) - d * s (k + 1) := by grind
      refine ⟨i2, ?_, h4⟩
      by_cases hz : 0 ≤ d
      · have := Rat.mul_nonneg hz i2; grind
      · have k1 := Rat.mul_nonneg (show 0 ≤ t by grind) i2
        have k2 := Rat.mul_nonneg (show 0 ≤ -d by grind) i1
        grind
  intro h
  have h2 := (h.shift 1).sub (h.mul_const d)
  have h3 : (0 : Rat) - d * 0 = 0 := by grind
  rw [h3] at h2
  exact not_tends_zero (c := 1 - d) (by grind) (fun N => ⟨N, Nat.le_refl N, (key N).2.2⟩) h2

theorem jury_of_stable {A : Mat 2 2} (h : Stable A) : Jury A := by
  have ht : Tends (fun k => trace (pow A k)) 0 := by
    have := (stable_entries h 0 0).add (stable_entries h 1 1)
    have e : (0 : Rat) + 0 = 0 := by grind
    rwa [e] at this
  have hd : Tends (fun k => det A ^ k) 0 := by
    have := ((stable_entries h 0 0).mul_zero (stable_entries h 1 1)).sub
      ((stable_entries h 0 1).mul_zero (stable_entries h 1 0))
    have e : (0 : Rat) - 0 = 0 := by grind
    rw [e] at this
    exact this.congr fun k => det_pow A k
  have hdd : det A * det A < 1 * 1 := by
    apply Rat.not_le.1
    intro hc
    refine not_tends_zero (x := fun k => det A ^ k * det A ^ k) (c := 1) (by decide) (fun N => ⟨N, Nat.le_refl N, ?_⟩)
      (hd.mul_zero hd)
    have := one_le_pow (a := det A * det A) (by grind) N
    rwa [mul_pow] at this
  obtain ⟨d1, d2⟩ := abs_lt_of_sq (by decide) hdd
  have h0 : trace (pow A 0) = 2 := by show (1 : Rat) + 1 = 2; grind
  have h1 : trace (pow A 1) = trace A := by
    show trace (mm A (one 2)) = _; rw [mm_one]
  refine ⟨Rat.not_le.1 fun hc => ?_, Rat.not_le.1 fun hc => ?_, d2⟩
  · exact recursion_persists d2 h0 h1 (trace_pow A) d1 hc ht
  · refine recursion_persists (s := fun k => (-1) ^ k * trace (pow A k)) (t := -trace A) d2 ?_ ?_ ?_ d1 (by grind) ?_
    · simp only [Rat.pow_zero, h0]; grind
    · simp only [Rat.pow_succ, Rat.pow_zero, h1]; grind
    · intro k; simp only [trace_pow, Rat.pow_succ]; grind
    · refine tends_of_sq_le (ht.mul_zero ht) fun k => ?_
      have := sign_sq k
      generalize (-1 : Rat) ^ k = e at *
      generalize trace (pow A k) = t at *
      have h5 : e * t * (e * t) = e * e * (t * t) := by grind
      rw [h5, this]; grind

/-- **Schur-Cohn, both directions.** All motions of a rational 2 x 2 system tend to zero iff `|tr A| < 1 + det A`
and `det A < 1`. -/
theorem schur_cohn (A : Mat 2 2) : Stable A ↔ Jury A := ⟨jury_of_stable, stable_of_jury⟩

/-! ### Continuous time -/

/-- The continuous Lyapunov equation `Aᵀ P + P A = -Q`. -/
def LyapEq {n : Nat} (A P Q : Mat n n) : Prop := mm (tr A) P + mm P A = -Q

/-- The rate of change of `xᵀ P x` along `x' = A x`. -/
theorem LyapEq.rate {n : Nat} {A P Q : Mat n n} (h : LyapEq A P Q) (x : Vec n) :
    dot (mv A x) (mv P x) + dot x (mv P (mv A x)) = -quad Q x := by
  rw [← quad_neg_mat, ← h, quad_add_mat]
  unfold quad
  rw [mm_mv, mm_mv, dot_mv x (tr A), tr_tr]

/-- The Hurwitz conditions `tr A < 0` and `det A > 0`. -/
def Hurwitz (A : Mat 2 2) : Prop := trace A < 0 ∧ 0 < det A

instance (A : Mat 2 2) : Decidable (Hurwitz A) := by unfold Hurwitz; infer_instance

/-- The certificate matrix of the Hurwitz test: `det A + adj(A)ᵀ adj(A)`. -/
def hurwitzForm (A : Mat 2 2) : Mat 2 2 :=
  mat2 (det A + A 1 1 * A 1 1 + A 1 0 * A 1 0) (-(A 1 1 * A 0 1 + A 0 0 * A 1 0))
    (-(A 1 1 * A 0 1 + A 0 0 * A 1 0)) (det A + A 0 1 * A 0 1 + A 0 0 * A 0 0)

theorem hurwitz_certificate {A : Mat 2 2} (h : Hurwitz A) :
    PosDef (hurwitzForm A) ∧ PosDef (mat2 (-2 * trace A * det A) 0 0 (-2 * trace A * det A)) ∧
      LyapEq A (hurwitzForm A) (mat2 (-2 * trace A * det A) 0 0 (-2 * trace A * det A)) := by
  obtain ⟨h1, h2⟩ := h
  refine ⟨fun x hx => ?_, fun x hx => ?_, ?_⟩
  · have e : quad (hurwitzForm A) x = det A * (x 0 * x 0 + x 1 * x 1)
        + (A 1 1 * x 0 - A 0 1 * x 1) * (A 1 1 * x 0 - A 0 1 * x 1)
        + (A 1 0 * x 0 - A 0 0 * x 1) * (A 1 0 * x 0 - A 0 0 * x 1) := by
      rw [quad_two]; simp only [hurwitzForm, mat2_00, mat2_01, mat2_10, mat2_11]; grind
    rw [e]
    have h3 := Rat.mul_pos h2 (ne_zero_two hx)
    have h4 := sq_nonneg (A 1 1 * x 0 - A 0 1 * x 1)
    have h5 := sq_nonneg (A 1 0 * x 0 - A 0 0 * x 1)
    grind
  · have e : quad (mat2 (-2 * trace A * det A) 0 0 (-2 * trace A * det A)) x
        = -2 * trace A * det A * (x 0 * x 0 + x 1 * x 1) := by
      rw [quad_two]; simp only [mat2_00, mat2_01, mat2_10, mat2_11]; grind
    rw [e]
    have h3 := Rat.mul_pos (Rat.mul_pos (show 0 < -trace A by grind) h2) (ne_zero_two hx)
    grind
  · have hm : ∀ (M N : Mat 2 2) (i j : Fin 2), mm M N i j = M i 0 * N 0 j + M i 1 * N 1 j :=
      fun M N i j => sum_two _
    refine mat2_ext ?_ ?_ ?_ ?_ <;>
      simp only [add_at, neg_at, hm, tr, hurwitzForm, mat2_00, mat2_01, mat2_10, mat2_11, trace, det] <;> grind

theorem hurwitz_of_certificate {A P Q : Mat 2 2} (hP : PosDef P) (hQ : PosDef Q) (h : LyapEq A P Q) : Hurwitz A := by
  -- the forms in terms of the symmetric part (p, q; q, r) of P
  have hV : ∀ u v : Rat, vec2 u v ≠ 0 → 0 < P 0 0 * u * u + (P 0 1 + P 1 0) * u * v + P 1 1 * v * v := by
    intro u v huv
    have := hP _ huv
    rw [quad_two] at this
    simp only [vec2_zero, vec2_one] at this
    grind
  have hG : ∀ u v : Rat, vec2 u v ≠ 0 →
      (2 * P 0 0 * A 0 0 + (P 0 1 + P 1 0) * A 1 0) * u * u
        + (2 * P 0 0 * A 0 1 + (P 0 1 + P 1 0) * A 1 1 + (P 0 1 + P 1 0) * A 0 0 + 2 * P 1 1 * A 1 0) * u * v
        + ((P 0 1 + P 1 0) * A 0 1 + 2 * P 1 1 * A 1 1) * v * v < 0 := by
    intro u v huv
    have h1 := hQ _ huv
    have h2 := h.rate (vec2 u v)
    simp only [dot_two, mv_two, vec2_zero, vec2_one] at h2
    grind
  have hne : ∀ {u v : Rat}, u ≠ 0 → vec2 u v ≠ 0 := fun hu e => hu (congrFun e 0)
  have hne' : ∀ {u v : Rat}, v ≠ 0 → vec2 u v ≠ 0 := fun hv e => hv (congrFun e 1)
  unfold Hurwitz trace det
  generalize A 0 0 = a at *
  generalize A 0 1 = b at *
  generalize A 1 0 = c at *
  generalize A 1 1 = d at *
  generalize P 0 0 = p at *
  generalize P 1 1 = r at *
  generalize P 0 1 + P 1 0 = q at *
  have p0 : 0 < p := by have := hV 1 0 (hne (by decide)); grind
  have pd : 0 < 4 * p * r - q * q := by
    have h1 := hV (-q) (2 * p) (hne' (by grind))
    exact mul_pos_cancel p0 (by grind)
  have g0 : 2 * p * a + q * c < 0 := by have := hG 1 0 (hne (by decide)); grind
  have g1 := hG q (-2 * p) (hne' (by grind))
  constructor
  · -- 2 p (4 p r - q^2) tr A = (4 p r - q^2) G(1,0) + G(q, -2p)
    have e : 2 * p * (4 * p * r - q * q) * (a + d) = (4 * p * r - q * q) * (2 * p * a + q * c)
        + ((2 * p * a + q * c) * q * q + (2 * p * b + q * d + q * a + 2 * r * c) * q * (-2 * p)
          + (q * b + 2 * r * d) * (-2 * p) * (-2 * p)) := by grind
    have h1 := Rat.mul_pos pd (show 0 < -(2 * p * a + q * c) by grind)
    have h2 : 0 < 2 * p * (4 * p * r - q * q) * -(a + d) := by grind
    have h3 := mul_pos_cancel (Rat.mul_pos (show 0 < 2 * p by grind) pd) h2
    grind
  · generalize hg1 : 2 * p * a + q * c = g11 at *
    generalize hg2 : 2 * p * b + q * d + q * a + 2 * r * c = g12 at *
    generalize hg3 : q * b + 2 * r * d = g22 at *
    have g2 := hG (-g12) (2 * g11) (hne' (by grind))
    have h1 : 0 < 4 * g11 * g22 - g12 * g12 := by
      refine mul_pos_cancel (show 0 < -g11 by grind) ?_
      grind
    have h2 := sq_nonneg (2 * p * b + q * d - q * a - 2 * r * c)
    have e : 4 * ((4 * p * r - q * q) * (a * d - b * c)) = 4 * g11 * g22 - g12 * g12
        + (2 * p * b + q * d - q * a - 2 * r * c) * (2 * p * b + q * d - q * a - 2 * r * c) := by
      rw [← hg1, ← hg2, ← hg3]; grind
    have h3 : 0 < (4 * p * r - q * q) * (a * d - b * c) := by grind
    exact mul_pos_cancel pd h3

/-- **Hurwitz, both directions.** `tr A < 0` and `det A > 0` iff a rational Lyapunov certificate exists. -/
theorem hurwitz_iff (A : Mat 2 2) : Hurwitz A ↔ ∃ P Q, PosDef P ∧ PosDef Q ∧ LyapEq A P Q :=
  ⟨fun h => ⟨_, _, hurwitz_certificate h⟩, fun ⟨_, _, hP, hQ, h⟩ => hurwitz_of_certificate hP hQ h⟩

end ControlWaterbed
