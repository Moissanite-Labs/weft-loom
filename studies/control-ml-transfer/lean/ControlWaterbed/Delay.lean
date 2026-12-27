import ControlWaterbed.Planar
/-
Pure delay in the loop: the exact gain ranges of `x (k+1) = a x k - K x (k-d)` for `d = 0, 1, 2`.
-/
namespace ControlWaterbed

/-- `x` obeys `x (k+1) = a x k - K x (k-d)`, written from the oldest sample on. -/
def DelayLoop (a K : Rat) (d : Nat) (x : Nat → Rat) : Prop := ∀ k, x (k + d + 1) = a * x (k + d) - K * x k

/-- All solutions tend to zero. -/
def DelayStable (a K : Rat) (d : Nat) : Prop := ∀ x, DelayLoop a K d x → Tends x 0

/-- Changing the sign of every second sample. -/
theorem delay_flip {a K : Rat} {d : Nat} {x : Nat → Rat} (h : DelayLoop a K d x) :
    DelayLoop (-a) (-((-1) ^ d * K)) d (fun k => (-1) ^ k * x k) := by
  intro k
  have h1 := h k
  have h2 := sign_sq d
  show (-1) ^ (k + d + 1) * x (k + d + 1) = -a * ((-1) ^ (k + d) * x (k + d)) - -((-1) ^ d * K) * ((-1) ^ k * x k)
  rw [h1, Rat.pow_succ, pow_add]
  grind

theorem delayStable_flip {a K : Rat} {d : Nat} (h : DelayStable a K d) : DelayStable (-a) (-((-1) ^ d * K)) d := by
  intro x hx
  have h1 := delay_flip hx
  have e1 : - -a = a := by grind
  have e2 : -((-1 : Rat) ^ d * -((-1) ^ d * K)) = K := by have := sign_sq d; grind
  rw [e1, e2] at h1
  have h2 := h _ h1
  refine tends_of_sq_le (h2.mul_zero h2) fun k => ?_
  have := sign_sq k
  have e : (-1) ^ k * x k * ((-1) ^ k * x k) = (-1) ^ k * (-1) ^ k * (x k * x k) := by grind
  rw [e, this]; grind

/-! ### No delay -/

theorem delay_zero_iff (a K : Rat) : DelayStable a K 0 ↔ K < 1 + a ∧ a - 1 < K := by
  have sol : ∀ x, DelayLoop a K 0 x → ∀ k, x k = (a - K) ^ k * x 0 := by
    intro x hx k
    induction k with
    | zero => rw [Rat.pow_zero, Rat.one_mul]
    | succ k ih => have := hx k; simp only [Nat.add_zero] at this; rw [this, ih, Rat.pow_succ]; grind
  constructor
  · intro h
    have hx : DelayLoop a K 0 fun k => (a - K) ^ k := fun k => by
      show (a - K) ^ (k + 0 + 1) = a * (a - K) ^ (k + 0) - K * (a - K) ^ k
      rw [Nat.add_zero, Rat.pow_succ]; grind
    have h1 := (h _ hx).mul_zero (h _ hx)
    have h2 : (a - K) * (a - K) < 1 * 1 := by
      apply Rat.not_le.1
      intro hc
      refine not_tends_zero (c := 1) (by decide) (fun N => ⟨N, Nat.le_refl N, ?_⟩) h1
      show 1 ≤ (a - K) ^ N * (a - K) ^ N
      rw [← mul_pow]; exact one_le_pow (by grind) N
    have := abs_lt_of_sq (by decide) h2
    grind
  · intro ⟨h1, h2⟩ x hx
    have h3 : (a - K) * (a - K) < 1 := by
      have := Rat.mul_pos (a := 1 - (a - K)) (b := 1 + (a - K)) (by grind) (by grind); grind
    refine tends_of_sq_le (tends_geometric (c := x 0 * x 0) (sq_nonneg (a - K)) h3) fun k => ?_
    rw [sol x hx k, mul_pow]; grind

/-! ### One step of delay -/

/-- The companion matrix for one step of delay. -/
def delayOne (a K : Rat) : Mat 2 2 := mat2 0 1 (-K) a

theorem delay_one_iff (a K : Rat) : DelayStable a K 1 ↔ a < 1 + K ∧ -a < 1 + K ∧ K < 1 := by
  have hJ : Jury (delayOne a K) ↔ a < 1 + K ∧ -a < 1 + K ∧ K < 1 := by
    unfold Jury trace det delayOne
    simp only [mat2_00, mat2_01, mat2_10, mat2_11]
    constructor <;> intro ⟨h1, h2, h3⟩ <;> exact ⟨by grind, by grind, by grind⟩
  rw [← hJ, ← schur_cohn]
  constructor
  · intro h v
    have hx : DelayLoop a K 1 fun k => iter (delayOne a K) v k 0 := by
      intro k
      have e0 : ∀ k, iter (delayOne a K) v (k + 1) 0 = iter (delayOne a K) v k 1 := by
        intro k; rw [iter, mv_two]; simp only [delayOne, mat2_00, mat2_01]; grind
      have e1 : iter (delayOne a K) v (k + 1) 1 = -K * iter (delayOne a K) v k 0 + a * iter (delayOne a K) v k 1 := by
        rw [iter, mv_two]; simp only [delayOne, mat2_10, mat2_11]
      show iter (delayOne a K) v (k + 1 + 1) 0 = a * iter (delayOne a K) v (k + 1) 0 - K * iter (delayOne a K) v k 0
      rw [e0, e1, e0]; grind
    intro i
    match i with
    | ⟨0, _⟩ => exact h _ hx
    | ⟨1, _⟩ =>
      refine ((h _ hx).shift 1).congr fun k => ?_
      show iter (delayOne a K) v (k + 1) 0 = iter (delayOne a K) v k 1
      rw [iter, mv_two]; simp only [delayOne, mat2_00, mat2_01]; grind
  · intro h x hx
    have e : ∀ k, iter (delayOne a K) (vec2 (x 0) (x 1)) k = vec2 (x k) (x (k + 1)) := by
      intro k
      induction k with
      | zero => rfl
      | succ k ih =>
        rw [iter, ih]
        refine vec2_ext ?_ ?_
        · rw [mv_two]; simp only [delayOne, mat2_00, mat2_01, vec2_zero, vec2_one]; grind
        · rw [mv_two]; simp only [delayOne, mat2_10, mat2_11, vec2_zero, vec2_one]
          have h2 : x (k + 2) = a * x (k + 1) - K * x k := hx k
          show _ = x (k + 2)
          rw [h2]; grind
    exact (h (vec2 (x 0) (x 1)) 0).congr fun k => by rw [e]; rfl

/-! ### Two steps of delay -/

/-- The exact stability conditions for two steps of delay. -/
def JuryTwo (a K : Rat) : Prop := 0 < 1 - a + K ∧ 0 < 1 + a - K ∧ K * K + a * K < 1

instance (a K : Rat) : Decidable (JuryTwo a K) := by unfold JuryTwo; infer_instance

/-- The vector `(a, b, c)`. -/
def vec3 (a b c : Rat) : Vec 3 := fun i => if i = 0 then a else if i = 1 then b else c

theorem vec3_ext {x y : Vec 3} (h0 : x 0 = y 0) (h1 : x 1 = y 1) (h2 : x 2 = y 2) : x = y := by
  funext i
  match i with
  | ⟨0, _⟩ => exact h0
  | ⟨1, _⟩ => exact h1
  | ⟨2, _⟩ => exact h2

/-- The companion matrix for two steps of delay. -/
def delayTwo (a K : Rat) : Mat 3 3 := fun i => if i = 0 then vec3 0 1 0 else if i = 1 then vec3 0 0 1 else vec3 (-K) 0 a

theorem delayTwo_mv (a K : Rat) (x : Vec 3) : mv (delayTwo a K) x = vec3 (x 1) (x 2) (a * x 2 - K * x 0) := by
  refine vec3_ext ?_ ?_ ?_
  · show sum (fun j => vec3 0 1 0 j * x j) = x 1
    rw [sum_three]; show 0 * x 0 + 1 * x 1 + 0 * x 2 = _; grind
  · show sum (fun j => vec3 0 0 1 j * x j) = x 2
    rw [sum_three]; show 0 * x 0 + 0 * x 1 + 1 * x 2 = _; grind
  · show sum (fun j => vec3 (-K) 0 a j * x j) = a * x 2 - K * x 0
    rw [sum_three]; show -K * x 0 + 0 * x 1 + a * x 2 = _; grind

/-- The certificate matrix for two steps of delay. -/
def delayForm (a K : Rat) : Mat 3 3 := fun i =>
  if i = 0 then vec3 (1 - K * K) (-a) (K * a)
  else if i = 1 then vec3 (-a) (a * a + 1 - K * K) (-a) else vec3 (K * a) (-a) (1 - K * K)

/-- The energy lost per step is the square of this combination. -/
def delayLoss (a K : Rat) : Mat 1 3 := fun _ => vec3 (1 - K * K) (-a) (a * K)

theorem delayLoss_mv (a K : Rat) (x : Vec 3) (i : Fin 1) :
    mv (delayLoss a K) x i = (1 - K * K) * x 0 - a * x 1 + a * K * x 2 := by
  show sum (fun j => vec3 (1 - K * K) (-a) (a * K) j * x j) = _
  rw [sum_three]
  show (1 - K * K) * x 0 + -a * x 1 + a * K * x 2 = _; grind

theorem delayForm_value (a K : Rat) (x : Vec 3) :
    quad (delayForm a K) x = (1 - K * K) * x 0 * x 0 + (a * a + 1 - K * K) * x 1 * x 1 + (1 - K * K) * x 2 * x 2
      - 2 * a * x 0 * x 1 - 2 * a * x 1 * x 2 + 2 * K * a * x 0 * x 2 := by
  unfold quad mv dot
  simp only [sum_three]
  show x 0 * ((1 - K * K) * x 0 + -a * x 1 + K * a * x 2)
    + x 1 * (-a * x 0 + (a * a + 1 - K * K) * x 1 + -a * x 2)
    + x 2 * (K * a * x 0 + -a * x 1 + (1 - K * K) * x 2) = _
  grind

theorem delayForm_drop (a K : Rat) (x : Vec 3) :
    quad (delayForm a K) (mv (delayTwo a K) x)
      = quad (delayForm a K) x - dot (mv (delayLoss a K) x) (mv (delayLoss a K) x) := by
  have h1 : dot (mv (delayLoss a K) x) (mv (delayLoss a K) x)
      = mv (delayLoss a K) x 0 * mv (delayLoss a K) x 0 + 0 := rfl
  rw [h1, delayLoss_mv, delayForm_value, delayForm_value, delayTwo_mv]
  show (1 - K * K) * x 1 * x 1 + (a * a + 1 - K * K) * x 2 * x 2
      + (1 - K * K) * (a * x 2 - K * x 0) * (a * x 2 - K * x 0) - 2 * a * x 1 * x 2 - 2 * a * x 2 * (a * x 2 - K * x 0)
      + 2 * K * a * x 1 * (a * x 2 - K * x 0) = _
  grind

theorem juryTwo_third {a K : Rat} (h : JuryTwo a K) : 0 < 1 - K * K + a * K := by
  obtain ⟨h1, h2, h3⟩ := h
  by_cases hs : 0 ≤ a * K
  · grind
  · have := Rat.mul_pos h1 h2
    have := sq_nonneg a
    grind

theorem delayForm_pos {a K : Rat} (h : JuryTwo a K) : PosDef (delayForm a K) := by
  have h3 := juryTwo_third h
  obtain ⟨k1, k2, k3⟩ := h
  have f2 := Rat.mul_pos k1 k2
  have f1 : 0 < 1 - K * K - a * K := by grind
  have f12 := Rat.mul_pos f1 f2
  have f13 := Rat.mul_pos h3 f1
  intro x hx
  rw [delayForm_value]
  -- twice the form times `1 - K^2 + a K` is a sum of three squares with positive weights
  have e : 2 * (1 - K * K + a * K) * ((1 - K * K) * x 0 * x 0 + (a * a + 1 - K * K) * x 1 * x 1
        + (1 - K * K) * x 2 * x 2 - 2 * a * x 0 * x 1 - 2 * a * x 1 * x 2 + 2 * K * a * x 0 * x 2)
      = (1 - K * K + a * K) * (1 - K * K - a * K) * ((x 0 - x 2) * (x 0 - x 2))
        + ((1 - K * K + a * K) * (x 0 + x 2) - 2 * a * x 1) * ((1 - K * K + a * K) * (x 0 + x 2) - 2 * a * x 1)
        + 2 * ((1 - K * K - a * K) * ((1 - a + K) * (1 + a - K))) * (x 1 * x 1) := by grind
  refine mul_pos_cancel (show 0 < 2 * (1 - K * K + a * K) by grind) ?_
  rw [e]
  have s1 := Rat.mul_nonneg (Rat.le_of_lt f13) (sq_nonneg (x 0 - x 2))
  have s2 := sq_nonneg ((1 - K * K + a * K) * (x 0 + x 2) - 2 * a * x 1)
  have s3 := Rat.mul_nonneg (Rat.le_of_lt f12) (sq_nonneg (x 1))
  by_cases h1 : x 1 = 0
  · by_cases h02 : x 0 - x 2 = 0
    · have h0 : x 0 + x 2 ≠ 0 := fun e0 => hx (vec3_ext (by simp only [zero_at]; grind) h1 (by simp only [zero_at]; grind))
      have h4 : (1 - K * K + a * K) * (x 0 + x 2) - 2 * a * x 1 ≠ 0 := by
        intro e1
        have : (1 - K * K + a * K) * (x 0 + x 2) = 0 := by rw [h1] at e1; grind
        rcases Rat.mul_eq_zero.1 this with e2 | e2
        · grind
        · exact h0 e2
      have := sq_pos h4
      clear e
      grind
    · have := Rat.mul_pos f13 (sq_pos h02)
      clear e
      grind
  · have := Rat.mul_pos f12 (sq_pos h1)
    clear e
    grind

/-- The loss vanishes for three steps only at the zero state: the determinant is
`(1 - K^2 - a K)^2 (1 - (a - K)^2)`. -/
theorem delayLoss_observable {a K : Rat} (h : JuryTwo a K) (x : Vec 3)
    (hx : ∀ k, k < 3 → mv (delayLoss a K) (iter (delayTwo a K) x k) = 0) : x = 0 := by
  obtain ⟨k1, k2, k3⟩ := h
  have f1 : 0 < 1 - K * K - a * K := by grind
  have hD := Rat.mul_pos (Rat.mul_pos f1 f1) (Rat.mul_pos k1 k2)
  have l0 : (1 - K * K) * x 0 - a * x 1 + a * K * x 2 = 0 := by
    have := congrFun (hx 0 (by omega)) 0
    rwa [delayLoss_mv] at this
  have l1 : (1 - K * K) * x 1 - a * x 2 + a * K * (a * x 2 - K * x 0) = 0 := by
    have := congrFun (hx 1 (by omega)) 0
    rw [delayLoss_mv] at this
    simp only [iter, delayTwo_mv] at this
    exact this
  have l2 : (1 - K * K) * x 2 - a * (a * x 2 - K * x 0) + a * K * (a * (a * x 2 - K * x 0) - K * x 1) = 0 := by
    have := congrFun (hx 2 (by omega)) 0
    rw [delayLoss_mv] at this
    simp only [iter, delayTwo_mv] at this
    exact this
  generalize hL0 : (1 - K * K) * x 0 - a * x 1 + a * K * x 2 = u0 at l0
  generalize hL1 : (1 - K * K) * x 1 - a * x 2 + a * K * (a * x 2 - K * x 0) = u1 at l1
  generalize hL2 : (1 - K * K) * x 2 - a * (a * x 2 - K * x 0) + a * K * (a * (a * x 2 - K * x 0) - K * x 1) = u2 at l2
  have cancel : ∀ y : Rat, (1 - K * K - a * K) * (1 - K * K - a * K) * ((1 - a + K) * (1 + a - K)) * y = 0 → y = 0 := by
    intro y hy
    rcases Rat.mul_eq_zero.1 hy with e | e
    · grind
    · exact e
  refine vec3_ext (cancel _ ?_) (cancel _ ?_) (cancel _ ?_)
  · have e : (1 - K * K - a * K) * (1 - K * K - a * K) * ((1 - a + K) * (1 + a - K)) * x 0
        = (1 - 2 * K * K + K * K * K * K - a * a + a * a * a * K) * u0
          + (a - a * K * K - a * a * K * K * K - a * a * a + a * a * a * a * K) * u1
          + (-a * K + a * K * K * K + a * a - a * a * a * K) * u2 := by
      rw [← hL0, ← hL1, ← hL2]; grind
    rw [e, l0, l1, l2]; grind
  · have e : (1 - K * K - a * K) * (1 - K * K - a * K) * ((1 - a + K) * (1 + a - K)) * x 1
        = (a * K * K - a * K * K * K * K - a * a * K + a * a * a * K * K) * u0
          + (1 - 2 * K * K + K * K * K * K - a * a + a * a * a * K) * u1
          + (a - a * K * K - a * a * K) * u2 := by
      rw [← hL0, ← hL1, ← hL2]; grind
    rw [e, l0, l1, l2]; grind
  · have e : (1 - K * K - a * K) * (1 - K * K - a * K) * ((1 - a + K) * (1 + a - K)) * x 2
        = (-a * K + a * K * K * K + a * a * K * K) * u0
          + (a * K * K - a * K * K * K * K - a * a * K + a * a * a * K * K) * u1
          + (1 - 2 * K * K + K * K * K * K - a * a * K * K) * u2 := by
      rw [← hL0, ← hL1, ← hL2]; grind
    rw [e, l0, l1, l2]; grind

theorem delayTwo_stable {a K : Rat} (h : JuryTwo a K) : Stable (delayTwo a K) :=
  stable_of_observable (delayForm_pos h) (delayForm_drop a K) (delayLoss_observable h)

theorem delay_two_of_jury {a K : Rat} (h : JuryTwo a K) : DelayStable a K 2 := by
  intro x hx
  have e : ∀ k, iter (delayTwo a K) (vec3 (x 0) (x 1) (x 2)) k = vec3 (x k) (x (k + 1)) (x (k + 2)) := by
    intro k
    induction k with
    | zero => rfl
    | succ k ih =>
      rw [iter, ih, delayTwo_mv]
      have := hx k
      show vec3 (x (k + 1)) (x (k + 2)) (a * x (k + 2) - K * x k) = vec3 (x (k + 1)) (x (k + 2)) (x (k + 3))
      rw [← this]
  exact (delayTwo_stable h (vec3 (x 0) (x 1) (x 2)) 0).congr fun k => by rw [e]; rfl

/-- The solution with given first three samples. -/
def delayRun (a K : Rat) (p q r : Rat) (k : Nat) : Rat := iter (delayTwo a K) (vec3 p q r) k 0

theorem delayRun_loop (a K p q r : Rat) : DelayLoop a K 2 (delayRun a K p q r) := by
  intro k
  have e : ∀ k, iter (delayTwo a K) (vec3 p q r) (k + 1) = vec3 (iter (delayTwo a K) (vec3 p q r) k 1)
      (iter (delayTwo a K) (vec3 p q r) k 2) (a * iter (delayTwo a K) (vec3 p q r) k 2 - K * iter (delayTwo a K) (vec3 p q r) k 0) :=
    fun k => delayTwo_mv a K _
  show iter (delayTwo a K) (vec3 p q r) (k + 2 + 1) 0
    = a * iter (delayTwo a K) (vec3 p q r) (k + 2) 0 - K * iter (delayTwo a K) (vec3 p q r) k 0
  rw [e (k + 2), e (k + 1), e k]; rfl

theorem not_tends_of_ge_one {x : Nat → Rat} (h : ∀ k, 1 ≤ x k) : ¬ Tends x 0 :=
  not_tends_zero (c := 1) (by decide) fun N => ⟨N, Nat.le_refl N, h N⟩

/-- The pairwise minors of two solutions obey a recursion with coefficients `a K` and `K^2`. -/
theorem minors {a K : Rat} {x y : Nat → Rat} (hx : DelayLoop a K 2 x) (hy : DelayLoop a K 2 y) (k : Nat) :
    x (k + 4) * y (k + 3) - x (k + 3) * y (k + 4) = a * K * (x (k + 2) * y (k + 1) - x (k + 1) * y (k + 2))
      + K * K * (x (k + 1) * y k - x k * y (k + 1)) := by
  have h1 : x (k + 4) = a * x (k + 3) - K * x (k + 1) := hx (k + 1)
  have h2 : y (k + 4) = a * y (k + 3) - K * y (k + 1) := hy (k + 1)
  have h3 : x (k + 3) = a * x (k + 2) - K * x k := hx k
  have h4 : y (k + 3) = a * y (k + 2) - K * y k := hy k
  rw [h1, h2, h3, h4]; grind

/-- With `a K >= 0` and `K^2 + a K >= 1` two solutions keep a minor of at least 1, so they cannot both vanish. -/
theorem delay_two_minor {a K : Rat} (h0 : 0 ≤ a * K) (h1 : 1 ≤ K * K + a * K) : ¬ DelayStable a K 2 := by
  intro h
  have hK : K ≠ 0 := by intro e; rw [e] at h1; grind
  have hx := delayRun_loop a K 0 1 (1 / K)
  have hy := delayRun_loop a K 1 0 (-1)
  have tx := h _ hx
  have ty := h _ hy
  have x0 : delayRun a K 0 1 (1 / K) 0 = 0 := rfl
  have x1 : delayRun a K 0 1 (1 / K) 1 = 1 := by unfold delayRun; rw [iter, delayTwo_mv]; rfl
  have x2 : delayRun a K 0 1 (1 / K) 2 = 1 / K := by unfold delayRun; rw [iter, iter, delayTwo_mv, delayTwo_mv]; rfl
  have y0 : delayRun a K 1 0 (-1) 0 = 1 := rfl
  have y1 : delayRun a K 1 0 (-1) 1 = 0 := by unfold delayRun; rw [iter, delayTwo_mv]; rfl
  have y2 : delayRun a K 1 0 (-1) 2 = -1 := by unfold delayRun; rw [iter, iter, delayTwo_mv, delayTwo_mv]; rfl
  generalize delayRun a K 0 1 (1 / K) = x at *
  generalize delayRun a K 1 0 (-1) = y at *
  have x3 : x 3 = a * x 2 - K * x 0 := hx 0
  have y3 : y 3 = a * y 2 - K * y 0 := hy 0
  have key : ∀ k, 1 ≤ x (k + 1) * y k - x k * y (k + 1) ∧ 1 ≤ x (k + 2) * y (k + 1) - x (k + 1) * y (k + 2)
      ∧ 1 ≤ x (k + 3) * y (k + 2) - x (k + 2) * y (k + 3) := by
    intro k
    induction k with
    | zero =>
      refine ⟨?_, ?_, ?_⟩
      · show 1 ≤ x 1 * y 0 - x 0 * y 1; rw [x0, x1, y0, y1]; grind
      · show 1 ≤ x 2 * y 1 - x 1 * y 2; rw [x1, x2, y1, y2]; grind
      · show 1 ≤ x 3 * y 2 - x 2 * y 3; rw [x3, y3, x0, x2, y0, y2]; grind
    | succ k ih =>
      obtain ⟨i1, i2, i3⟩ := ih
      refine ⟨i2, i3, ?_⟩
      show 1 ≤ x (k + 4) * y (k + 3) - x (k + 3) * y (k + 4)
      rw [minors hx hy]
      have k1 := mul_le_left i2 h0
      have k2 := mul_le_left i1 (sq_nonneg K)
      grind
  have t := ((tx.shift 1).mul_zero ty).sub (tx.mul_zero (ty.shift 1))
  have e : (0 : Rat) - 0 = 0 := by grind
  rw [e] at t
  exact not_tends_of_ge_one (fun k => (key k).1) t

/-- If the characteristic polynomial is not positive at 1, some solution stays at or above 1. -/
theorem delay_two_at_one {a K : Rat} (h : DelayStable a K 2) : 0 < 1 - a + K := by
  apply Rat.not_le.1
  intro hc
  have hx := delayRun_loop a K 1 1 1
  have x0 : delayRun a K 1 1 1 0 = 1 := rfl
  have x1 : delayRun a K 1 1 1 1 = 1 := by unfold delayRun; rw [iter, delayTwo_mv]; rfl
  have x2 : delayRun a K 1 1 1 2 = 1 := by unfold delayRun; rw [iter, iter, delayTwo_mv, delayTwo_mv]; rfl
  have tx := h _ hx
  generalize delayRun a K 1 1 1 = x at *
  by_cases hK : 0 ≤ K
  · -- the solution never decreases
    have key : ∀ k, 1 ≤ x k ∧ x k ≤ x (k + 1) ∧ x (k + 1) ≤ x (k + 2) := by
      intro k
      induction k with
      | zero =>
        refine ⟨by rw [x0]; exact Rat.le_refl, ?_, ?_⟩
        · show x 0 ≤ x 1; rw [x0, x1]; exact Rat.le_refl
        · show x 1 ≤ x 2; rw [x1, x2]; exact Rat.le_refl
      | succ k ih =>
        obtain ⟨i1, i2, i3⟩ := ih
        have h1 : x (k + 3) = a * x (k + 2) - K * x k := hx k
        refine ⟨by grind, i3, ?_⟩
        show x (k + 2) ≤ x (k + 3)
        have k1 := mul_le_left (Rat.le_trans i2 i3) hK
        have k2 := Rat.mul_nonneg (show 0 ≤ a - 1 - K by grind) (show 0 ≤ x (k + 2) by grind)
        rw [h1]; grind
    exact not_tends_of_ge_one (fun k => (key k).1) tx
  · by_cases ha : 0 ≤ a
    · -- both coefficients are nonnegative and add up to at least 1
      have key : ∀ k, 1 ≤ x k ∧ 1 ≤ x (k + 1) ∧ 1 ≤ x (k + 2) := by
        intro k
        induction k with
        | zero =>
          refine ⟨by rw [x0]; exact Rat.le_refl, ?_, ?_⟩
          · show 1 ≤ x 1; rw [x1]; exact Rat.le_refl
          · show 1 ≤ x 2; rw [x2]; exact Rat.le_refl
        | succ k ih =>
          obtain ⟨i1, i2, i3⟩ := ih
          have h1 : x (k + 3) = a * x (k + 2) - K * x k := hx k
          refine ⟨i2, i3, ?_⟩
          show 1 ≤ x (k + 3)
          have k1 := mul_le_left i3 ha
          have k2 := mul_le_left i1 (show 0 ≤ -K by grind)
          rw [h1]; grind
      exact not_tends_of_ge_one (fun k => (key k).1) tx
    · have k1 := Rat.mul_pos (show 0 < -a by grind) (show 0 < -K by grind)
      have k2 := mul_le_mul' (show (1 : Rat) ≤ -K by grind) (show (1 : Rat) ≤ -K by grind) (by decide) (by grind)
      exact delay_two_minor (by grind) (by grind) h

theorem jury_of_delay_two {a K : Rat} (h : DelayStable a K 2) : JuryTwo a K := by
  have h1 := delay_two_at_one h
  have h2 : 0 < 1 + a - K := by
    have h3 := delayStable_flip h
    have e : -((-1 : Rat) ^ 2 * K) = -K := by
      have : (-1 : Rat) ^ 2 = 1 := by rw [show 2 = 0 + 1 + 1 from rfl, Rat.pow_succ, Rat.pow_succ, Rat.pow_zero]; grind
      rw [this]; grind
    rw [e] at h3
    have := delay_two_at_one h3
    grind
  refine ⟨h1, h2, Rat.not_le.1 fun hc => ?_⟩
  by_cases hs : 0 ≤ a * K
  · exact delay_two_minor hs hc h
  · -- opposite signs: the first two conditions already bound the product
    by_cases hK : 0 ≤ K
    · have ha : a < 0 := Rat.not_le.1 fun ha => hs (Rat.mul_nonneg ha hK)
      have k1 := Rat.mul_nonneg hK (show 0 ≤ 1 + a - K by grind)
      grind
    · have ha : 0 < a := Rat.not_le.1 fun ha => hs (by
        have := Rat.mul_nonneg (show 0 ≤ -a by grind) (show 0 ≤ -K by grind); grind)
      have k1 := Rat.mul_nonneg (show 0 ≤ -K by grind) (show 0 ≤ 1 - a + K by grind)
      grind

/-- **Two steps of delay, exactly.** For every rational plant `a` and gain `K`. -/
theorem delay_two_iff (a K : Rat) : DelayStable a K 2 ↔ JuryTwo a K := ⟨jury_of_delay_two, delay_two_of_jury⟩

/-! ### The integrator -/

/-- **Gain ranges of the integrator** `x (k+1) = x k - K x (k-d)`: `0 < K < 2`, then `0 < K < 1`, then
`0 < K` with `K^2 + K < 1`. -/
theorem integrator_ranges (K : Rat) :
    (DelayStable 1 K 0 ↔ 0 < K ∧ K < 2) ∧ (DelayStable 1 K 1 ↔ 0 < K ∧ K < 1) ∧
      (DelayStable 1 K 2 ↔ 0 < K ∧ K * K + K < 1) := by
  rw [delay_zero_iff, delay_one_iff, delay_two_iff]
  unfold JuryTwo
  refine ⟨⟨?_, ?_⟩, ⟨?_, ?_⟩, ⟨?_, ?_⟩⟩
  · rintro ⟨h1, h2⟩; exact ⟨by grind, by grind⟩
  · rintro ⟨h1, h2⟩; exact ⟨by grind, by grind⟩
  · rintro ⟨h1, h2, h3⟩; exact ⟨by grind, by grind⟩
  · rintro ⟨h1, h2⟩; exact ⟨by grind, by grind, by grind⟩
  · rintro ⟨h1, h2, h3⟩; exact ⟨by grind, by grind⟩
  · rintro ⟨h1, h2⟩
    have := Rat.mul_pos h1 h1
    exact ⟨by grind, by grind, by grind⟩

theorem five_not_square (n d : Nat) (hd : 0 < d) : n * n ≠ 5 * (d * d) := by
  induction d using Nat.strongRecOn generalizing n with
  | ind d ih =>
    intro h
    have five : ∀ m : Nat, m * m % 5 = 0 → m % 5 = 0 := by
      intro m hm
      rw [Nat.mul_mod] at hm
      have : m % 5 = 0 ∨ m % 5 = 1 ∨ m % 5 = 2 ∨ m % 5 = 3 ∨ m % 5 = 4 := by omega
      rcases this with e | e | e | e | e <;> rw [e] at hm <;> first | exact e | simp at hm
    have h1 := five n (by omega)
    obtain ⟨p, rfl⟩ : ∃ p, n = 5 * p := ⟨n / 5, by omega⟩
    have h2 : 5 * (p * p) = d * d := by
      have : 5 * p * (5 * p) = 5 * (5 * (p * p)) := by
        rw [Nat.mul_assoc, Nat.mul_left_comm p 5 p]
      omega
    have h3 := five d (by omega)
    obtain ⟨q, rfl⟩ : ∃ q, d = 5 * q := ⟨d / 5, by omega⟩
    have h4 : p * p = 5 * (q * q) := by
      have : 5 * q * (5 * q) = 5 * (5 * (q * q)) := by
        rw [Nat.mul_assoc, Nat.mul_left_comm q 5 q]
      omega
    exact ih q (by omega) p (by omega) h4

/-- The boundary `K^2 + K = 1` contains no rational number. -/
theorem golden_irrational (K : Rat) : K * K + K ≠ 1 := by
  intro h
  have h1 : (2 * K + 1) * (2 * K + 1) = 5 := by grind
  generalize 2 * K + 1 = r at h1
  have h2 : r * (r.den : Rat) = (r.num : Rat) := by
    have hd : (r.den : Rat) ≠ 0 := by
      have := Rat.natCast_pos.2 r.den_pos
      grind
    have e : r = (r.num : Rat) / ((r.den : Int) : Rat) := by
      rw [← Rat.divInt_eq_div]; exact (Rat.num_divInt_den r).symm
    rw [Rat.intCast_natCast] at e
    generalize (r.num : Rat) = p at *
    generalize (r.den : Rat) = q at *
    rw [e]; grind
  have h3 : (r.num : Rat) * (r.num : Rat) = 5 * ((r.den : Rat) * (r.den : Rat)) := by
    rw [← h2]; grind
  have h4 : r.num * r.num = 5 * ((r.den : Int) * (r.den : Int)) := by
    have e : ((r.num * r.num : Int) : Rat) = ((5 * ((r.den : Int) * (r.den : Int)) : Int) : Rat) := by
      simp only [Rat.intCast_mul, Rat.intCast_natCast]; exact h3
    exact Rat.intCast_inj.1 e
  have h5 : r.num.natAbs * r.num.natAbs = 5 * (r.den * r.den) := by
    have := congrArg Int.natAbs h4
    simpa [Int.natAbs_mul] using this
  exact five_not_square _ _ r.den_pos h5

/-- **There is no sharp rational ceiling for two steps of delay.** No rational `c` describes the range as
`0 < K < c`; the boundary is the irrational number with `K^2 + K = 1`. -/
theorem no_rational_ceiling : ¬ ∃ c : Rat, ∀ K, DelayStable 1 K 2 ↔ 0 < K ∧ K < c := by
  rintro ⟨c, hc⟩
  have h : ∀ K, (0 < K ∧ K * K + K < 1) ↔ (0 < K ∧ K < c) := fun K => (integrator_ranges K).2.2.symm.trans (hc K)
  have c0 : 1 / 2 < c := ((h (1 / 2)).1 ⟨by grind, by grind⟩).2
  have c1 : c ≤ 1 := by
    apply Rat.not_lt.1
    intro h1
    have := ((h 1).2 ⟨by decide, h1⟩).2
    grind
  rcases Std.lt_trichotomy (a := c * c + c) (b := 1) with h1 | h1 | h1
  · -- c itself would be stable
    have := ((h c).1 ⟨by grind, h1⟩).2
    grind
  · exact golden_irrational c h1
  · -- a number slightly below c is still unstable
    have k1 : 0 < c - (c * c + c - 1) / 4 := by
      have := mul_le_left c1 (show 0 ≤ c by grind); grind
    have := ((h (c - (c * c + c - 1) / 4)).2 ⟨k1, by grind⟩).2
    have k2 := sq_nonneg (c * c + c - 1)
    have k3 := Rat.mul_nonneg (show 0 ≤ 1 - c by grind) (show 0 ≤ c * c + c - 1 by grind)
    grind

/-- **Each step of delay costs gain when `a > 0`.** The stable ranges are nested. -/
theorem delay_nested {a K : Rat} (ha : 0 < a) :
    (DelayStable a K 2 → DelayStable a K 1) ∧ (DelayStable a K 1 → DelayStable a K 0) := by
  rw [delay_zero_iff, delay_one_iff, delay_two_iff]
  unfold JuryTwo
  constructor
  · rintro ⟨h1, h2, h3⟩
    have hK : K < 1 := by
      apply Rat.not_le.1
      intro hc
      have k1 := mul_le_mul' hc hc (by decide) (by grind)
      have k2 := Rat.mul_nonneg (Rat.le_of_lt ha) (show 0 ≤ K by grind)
      grind
    refine ⟨by grind, ?_, hK⟩
    apply Rat.not_le.1
    intro hc
    have k1 := Rat.mul_nonneg (show 0 ≤ -K - 1 by grind) (show 0 ≤ -K - a by grind)
    grind
  · rintro ⟨h1, h2, h3⟩; exact ⟨by grind, by grind⟩

/-- The nesting is strict for every plant `0 < a < 2`. -/
theorem delay_strict {a : Rat} (h0 : 0 < a) (h2 : a < 2) :
    (∃ K, DelayStable a K 1 ∧ ¬ DelayStable a K 2) ∧ ∃ K, DelayStable a K 0 ∧ ¬ DelayStable a K 1 := by
  constructor
  · -- K = 1 - e with e = min (a / (2 + a), (2 - a) / 2)
    have p1 : 0 < a / (2 + a) := div_pos h0 (by grind)
    have p2 := smaller_pos p1 (show 0 < (2 - a) / 2 by grind)
    have p3 := smaller_le_left (a / (2 + a)) ((2 - a) / 2)
    have p4 := smaller_le_right (a / (2 + a)) ((2 - a) / 2)
    have p5 : a / (2 + a) * (2 + a) = a := div_mul_self (by grind)
    generalize smaller (a / (2 + a)) ((2 - a) / 2) = e at *
    have p6 := mul_le_right p3 (show 0 ≤ 2 + a by grind)
    rw [p5] at p6
    refine ⟨1 - e, (delay_one_iff _ _).2 ⟨by grind, by grind, by grind⟩, fun h => ?_⟩
    have := ((delay_two_iff _ _).1 h).2.2
    have := sq_nonneg e
    grind
  · refine ⟨1 + a / 4, (delay_zero_iff _ _).2 ⟨by grind, by grind⟩, fun h => ?_⟩
    have := ((delay_one_iff _ _).1 h).2.2
    grind

/-- **Delay limits which unstable plants a gain can stabilise**: no limit without delay, `|a| < 2` with one step,
`|a| < 3/2` with two. -/
theorem delay_limits_plant (a : Rat) :
    (∃ K, DelayStable a K 0) ∧ ((∃ K, DelayStable a K 1) ↔ -2 < a ∧ a < 2) ∧
      ((∃ K, DelayStable a K 2) ↔ -(3 / 2) < a ∧ a < 3 / 2) := by
  refine ⟨⟨a, (delay_zero_iff _ _).2 ⟨by grind, by grind⟩⟩, ⟨?_, ?_⟩, ⟨?_, ?_⟩⟩
  · rintro ⟨K, h⟩
    obtain ⟨h1, h2, h3⟩ := (delay_one_iff _ _).1 h
    exact ⟨by grind, by grind⟩
  · rintro ⟨h1, h2⟩
    by_cases hs : 0 ≤ a
    · exact ⟨a / 2, (delay_one_iff _ _).2 ⟨by grind, by grind, by grind⟩⟩
    · exact ⟨-a / 2, (delay_one_iff _ _).2 ⟨by grind, by grind, by grind⟩⟩
  · rintro ⟨K, h⟩
    obtain ⟨h1, h2, h3⟩ := (delay_two_iff _ _).1 h
    constructor <;> apply Rat.not_le.1 <;> intro hc
    · have := Rat.mul_pos (show 0 < -K - 1 / 2 by grind) (show 0 < -K - a - 2 + 2 by grind)
      have := Rat.mul_nonneg (show 0 ≤ -K - 1 / 2 by grind) (show 0 ≤ -(3 / 2) - a by grind)
      grind
    · have := Rat.mul_pos (show 0 < K - 1 / 2 by grind) (show 0 < K + a by grind)
      grind
  · rintro ⟨h1, h2⟩
    by_cases hs : 0 ≤ a
    · refine ⟨a / 2 - 1 / 4, (delay_two_iff _ _).2 ⟨by grind, by grind, ?_⟩⟩
      have := Rat.mul_nonneg hs (show 0 ≤ 3 / 2 - a by grind)
      grind
    · refine ⟨a / 2 + 1 / 4, (delay_two_iff _ _).2 ⟨by grind, by grind, ?_⟩⟩
      have := Rat.mul_nonneg (show 0 ≤ -a by grind) (show 0 ≤ 3 / 2 + a by grind)
      grind

end ControlWaterbed
