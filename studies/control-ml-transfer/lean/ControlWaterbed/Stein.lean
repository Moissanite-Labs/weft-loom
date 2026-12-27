import ControlWaterbed.Matrix
/-
Quadratic forms, an exact test for definiteness, and the discrete Lyapunov (Stein) theorem with its converse.
-/
namespace ControlWaterbed

/-- The quadratic form `xᵀ P x`. -/
def quad {n : Nat} (P : Mat n n) (x : Vec n) : Rat := dot x (mv P x)

/-- `P` is positive on every nonzero vector. -/
def PosDef {n : Nat} (P : Mat n n) : Prop := ∀ x, x ≠ 0 → 0 < quad P x

/-- `P` is nowhere negative. -/
def PosSemi {n : Nat} (P : Mat n n) : Prop := ∀ x, 0 ≤ quad P x

section Quad
variable {n m : Nat}

theorem quad_zero (P : Mat n n) : quad P 0 = 0 := by unfold quad; exact zero_dot _
theorem quad_add_mat (P Q : Mat n n) (x : Vec n) : quad (P + Q) x = quad P x + quad Q x := by
  unfold quad; rw [add_mv, dot_add]
theorem quad_sub_mat (P Q : Mat n n) (x : Vec n) : quad (P - Q) x = quad P x - quad Q x := by
  unfold quad; rw [sub_mv, dot_sub]
theorem quad_scale (P : Mat n n) (c : Rat) (x : Vec n) : quad P (c ∙ x) = c * c * quad P x := by
  unfold quad; rw [mv_scale, dot_scale, scale_dot]; grind
theorem quad_one (x : Vec n) : quad (one n) x = dot x x := by unfold quad; rw [one_mv]

/-- `xᵀ (Mᵀ P M) x = (M x)ᵀ P (M x)`. -/
theorem quad_congruence (P : Mat m m) (M : Mat m n) (x : Vec n) : quad (mm (mm (tr M) P) M) x = quad P (mv M x) := by
  unfold quad; rw [mm_mv, mm_mv, dot_mv, tr_tr]

theorem PosDef.semi {P : Mat n n} (h : PosDef P) : PosSemi P := fun x => by
  by_cases e : x = 0
  · rw [e, quad_zero]; exact Rat.le_refl
  · exact Rat.le_of_lt (h x e)

theorem PosDef.eq_zero {P : Mat n n} (h : PosDef P) {x : Vec n} (h0 : quad P x ≤ 0) : x = 0 :=
  Classical.byContradiction fun e => Rat.not_le.2 (h x e) h0

theorem posDef_one : PosDef (one n) := fun x h => by rw [quad_one]; exact dot_self_pos h

/-- A form is at most a multiple of the squared length. -/
theorem quad_le (P : Mat n n) (x : Vec n) : quad P x ≤ (size P + 1) * dot x x := by
  have h0 := dot_self_nonneg x
  have h1 := size_nonneg P
  apply le_of_sq_le (Rat.mul_nonneg (by grind) h0)
  have h2 := cauchy x (mv P x)
  have h3 := mul_le_left (mv_size P x) h0
  have h4 := Rat.mul_nonneg (Rat.mul_nonneg h1 h1) (Rat.mul_nonneg h0 h0)
  have h5 := Rat.mul_nonneg h1 (Rat.mul_nonneg h0 h0)
  have h6 := Rat.mul_nonneg h0 h0
  unfold quad
  generalize dot x (mv P x) = q at *
  generalize dot x x = s at *
  generalize size P = t at *
  grind

/-- **Weighted parallelogram bound.** `V(p + q) <= (1 + t) V(p) + (1 + 1/t) V(q)`. -/
theorem quad_add_le {P : Mat n n} (h : PosSemi P) {t : Rat} (ht : 0 < t) (p q : Vec n) :
    quad P (p + q) ≤ (1 + t) * quad P p + (1 + 1 / t) * quad P q := by
  have h1 := h (t ∙ p - q)
  unfold quad at *
  simp only [mv_add, mv_sub, mv_scale, dot_add, add_dot, dot_sub, sub_dot, dot_scale, scale_dot] at *
  generalize dot p (mv P p) = a at *
  generalize dot q (mv P q) = b at *
  generalize dot p (mv P q) = c at *
  generalize dot q (mv P p) = d at *
  have h2 := mul_le_left h1 (Rat.le_of_lt (div_pos (show (0 : Rat) < 1 by decide) ht))
  have h3 : 1 / t * (t * (t * a) - t * c - (t * d - b)) = t * a - c - d + 1 / t * b := by grind
  grind

end Quad

/-! ### Exact test for definiteness -/

/-- The form without its first variable. -/
def corner {n : Nat} (P : Mat (n + 1) (n + 1)) : Mat n n := fun i j => P i.succ j.succ

/-- The coefficients of the products with the first variable. -/
def edge {n : Nat} (P : Mat (n + 1) (n + 1)) : Vec n := fun j => P 0 j.succ + P j.succ 0

/-- What is left after completing the square in the first variable. -/
def bend {n : Nat} (P : Mat (n + 1) (n + 1)) : Mat n n :=
  fun i j => P i.succ j.succ - edge P i * edge P j / (4 * P 0 0)

/-- Positive on all nonzero vectors, decided by completing squares. -/
def posDef : {n : Nat} → Mat n n → Bool
  | 0, _ => true
  | _ + 1, P => decide (0 < P 0 0) && posDef (bend P)

/-- Nowhere negative, decided by completing squares. -/
def posSemi : {n : Nat} → Mat n n → Bool
  | 0, _ => true
  | _ + 1, P =>
    if P 0 0 = 0 then decide (∀ j, edge P j = 0) && posSemi (corner P)
    else decide (0 < P 0 0) && posSemi (bend P)

section Definite
variable {n : Nat}

/-- The vector with first entry `a` and further entries `y`. -/
def cons (a : Rat) (y : Vec n) : Vec (n + 1) := Fin.cases a y

theorem cons_eta (x : Vec (n + 1)) : cons (x 0) (fun i => x i.succ) = x :=
  funext fun i => Fin.cases rfl (fun _ => rfl) i

theorem quad_cons (P : Mat (n + 1) (n + 1)) (a : Rat) (y : Vec n) :
    quad P (cons a y) = P 0 0 * a * a + a * dot (edge P) y + quad (corner P) y := by
  have h1 : quad P (cons a y) = a * (P 0 0 * a + dot (fun j => P 0 j.succ) y)
      + sum fun i : Fin n => y i * (P i.succ 0 * a + mv (corner P) y i) := rfl
  have h2 : ∀ i : Fin n, y i * (P i.succ 0 * a + mv (corner P) y i)
      = a * (P i.succ 0 * y i) + y i * mv (corner P) y i := fun i => by grind
  have h3 : dot (edge P) y = dot (fun j => P 0 j.succ) y + sum fun i : Fin n => P i.succ 0 * y i := by
    unfold dot edge; rw [← sum_add]; exact sum_congr fun i => by grind
  rw [h1, sum_congr h2, sum_add, sum_mul_left, h3]
  unfold quad dot
  grind

theorem quad_bend (P : Mat (n + 1) (n + 1)) (y : Vec n) :
    quad (bend P) y = quad (corner P) y - dot (edge P) y * dot (edge P) y / (4 * P 0 0) := by
  have h1 : ∀ i, mv (bend P) y i = mv (corner P) y i - edge P i * (dot (edge P) y / (4 * P 0 0)) := by
    intro i
    have h2 : ∀ j, bend P i j * y j = corner P i j * y j - edge P i / (4 * P 0 0) * (edge P j * y j) :=
      fun j => by unfold bend corner; grind
    unfold mv dot
    rw [sum_congr h2, sum_sub, sum_mul_left]
    grind
  unfold quad dot
  have h3 : ∀ i, y i * mv (bend P) y i = y i * mv (corner P) y i - dot (edge P) y / (4 * P 0 0) * (edge P i * y i) :=
    fun i => by rw [h1 i]; grind
  rw [sum_congr h3, sum_sub, sum_mul_left]
  unfold dot
  grind

theorem quad_square {P : Mat (n + 1) (n + 1)} (h : P 0 0 ≠ 0) (a : Rat) (y : Vec n) :
    quad P (cons a y) = P 0 0 * ((a + dot (edge P) y / (2 * P 0 0)) * (a + dot (edge P) y / (2 * P 0 0)))
      + quad (bend P) y := by
  rw [quad_cons, quad_bend]
  generalize dot (edge P) y = s
  generalize quad (corner P) y = q
  generalize P 0 0 = p at *
  grind

theorem cons_zero_ne {y : Vec n} (h : y ≠ 0) (a : Rat) : cons a y ≠ 0 :=
  fun e => h (funext fun i => congrFun e i.succ)

/-- The test is exact in both directions. -/
theorem posDef_iff (P : Mat n n) : posDef P = true ↔ PosDef P := by
  induction n with
  | zero => exact ⟨fun _ x h => absurd (funext fun i => i.elim0) h, fun _ => rfl⟩
  | succ n ih =>
    simp only [posDef, Bool.and_eq_true, decide_eq_true_eq, ih]
    constructor
    · rintro ⟨h0, h1⟩ x hx
      rw [← cons_eta x, quad_square (by grind)]
      generalize hy : (fun i : Fin n => x i.succ) = y at *
      by_cases hy0 : y = 0
      · have hx0 : x 0 ≠ 0 := fun e => hx (by rw [← cons_eta x, hy, hy0, e]; exact funext fun i => Fin.cases rfl (fun _ => rfl) i)
        rw [hy0, dot_zero, quad_zero]
        have := Rat.mul_pos h0 (sq_pos hx0)
        grind
      · have h2 := h1 y hy0
        have h3 := Rat.mul_nonneg (Rat.le_of_lt h0) (sq_nonneg (x 0 + dot (edge P) y / (2 * P 0 0)))
        grind
    · intro h
      have h0 : 0 < P 0 0 := by
        have h1 := h (cons 1 0) fun e => by
          have h2 : (1 : Rat) = 0 := congrFun e 0
          exact absurd h2 (by decide)
        rw [quad_cons, dot_zero, quad_zero] at h1
        grind
      refine ⟨h0, fun y hy => ?_⟩
      have h1 := h (cons (-(dot (edge P) y / (2 * P 0 0))) y) (cons_zero_ne hy _)
      rw [quad_square (by grind)] at h1
      have h2 : -(dot (edge P) y / (2 * P 0 0)) + dot (edge P) y / (2 * P 0 0) = 0 := by grind
      rw [h2] at h1
      grind

theorem posSemi_iff (P : Mat n n) : posSemi P = true ↔ PosSemi P := by
  induction n with
  | zero => exact ⟨fun _ _ => Rat.le_refl, fun _ => rfl⟩
  | succ n ih =>
    unfold posSemi
    by_cases h0 : P 0 0 = 0
    · simp only [ite_eq_left h0, Bool.and_eq_true, decide_eq_true_eq, ih]
      constructor
      · rintro ⟨h1, h2⟩ x
        have h3 : edge P = 0 := funext h1
        rw [← cons_eta x, quad_cons, h0, h3, zero_dot]
        have := h2 fun i => x i.succ
        grind
      · intro h
        have h2 : PosSemi (corner P) := fun y => by
          have := h (cons 0 y)
          rw [quad_cons] at this; grind
        refine ⟨fun j => Classical.byContradiction fun hj => ?_, h2⟩
        have he : edge P ≠ 0 := fun e => hj (congrFun e j)
        have h3 := dot_self_pos he
        have h4 := h (cons (-(quad (corner P) (edge P) + 1) / dot (edge P) (edge P)) (edge P))
        rw [quad_cons, h0] at h4
        generalize dot (edge P) (edge P) = s at *
        generalize quad (corner P) (edge P) = q at *
        have h5 : -(q + 1) / s * s = -(q + 1) := by grind
        rw [h5] at h4
        clear h h2 ih
        grind
    · simp only [ite_eq_right h0, Bool.and_eq_true, decide_eq_true_eq, ih]
      constructor
      · rintro ⟨h1, h2⟩ x
        rw [← cons_eta x, quad_square h0]
        have h3 := h2 fun i => x i.succ
        have h4 := Rat.mul_nonneg (Rat.le_of_lt h1) (sq_nonneg (x 0 + dot (edge P) (fun i => x i.succ) / (2 * P 0 0)))
        grind
      · intro h
        have h1 := h (cons 1 0)
        rw [quad_cons, dot_zero, quad_zero] at h1
        refine ⟨by grind, fun y => ?_⟩
        have h1 := h (cons (-(dot (edge P) y / (2 * P 0 0))) y)
        rw [quad_square h0] at h1
        have h2 : -(dot (edge P) y / (2 * P 0 0)) + dot (edge P) y / (2 * P 0 0) = 0 := by grind
        rw [h2] at h1
        grind

/-- A positive definite rational form is bounded below by a positive multiple of the squared length. -/
theorem PosDef.coercive {P : Mat n n} (h : PosDef P) : ∃ c, 0 < c ∧ ∀ x, c * dot x x ≤ quad P x := by
  induction n with
  | zero => exact ⟨1, by decide, fun _ => by unfold quad dot sum; grind⟩
  | succ n ih =>
    have hb := (posDef_iff P).2 h
    simp only [posDef, Bool.and_eq_true, decide_eq_true_eq, posDef_iff] at hb
    obtain ⟨h0, h1⟩ := hb
    obtain ⟨c, hc, h2⟩ := ih h1
    generalize hL : dot (edge P) (edge P) / (4 * P 0 0 * P 0 0) = L
    have hL0 : 0 ≤ L := by
      rw [← hL]
      exact div_nonneg (dot_self_nonneg _) (by have := Rat.mul_pos h0 h0; grind)
    have hd : 0 < 2 * L + 1 := by grind
    refine ⟨smaller (P 0 0 / 2) (c / (2 * L + 1)), smaller_pos (by grind) (div_pos hc hd), fun x => ?_⟩
    rw [← cons_eta x, quad_square (by grind)]
    generalize (fun i : Fin n => x i.succ) = y
    generalize x 0 = a
    have h3 := h2 y
    have h4 := cauchy (edge P) y
    have h5 : dot (cons a y) (cons a y) = a * a + dot y y := rfl
    have h6 := smaller_le_left (P 0 0 / 2) (c / (2 * L + 1))
    have h7 := smaller_le_right (P 0 0 / 2) (c / (2 * L + 1))
    have h8 := smaller_pos (a := P 0 0 / 2) (b := c / (2 * L + 1)) (by grind) (div_pos hc hd)
    rw [h5]
    generalize smaller (P 0 0 / 2) (c / (2 * L + 1)) = s at *
    have h9 := dot_self_nonneg y
    -- the shift l = (edge . y) / (2 P00) satisfies l^2 <= L |y|^2
    have h10 : dot (edge P) y / (2 * P 0 0) * (dot (edge P) y / (2 * P 0 0)) ≤ L * dot y y := by
      have e1 : dot (edge P) y / (2 * P 0 0) * (dot (edge P) y / (2 * P 0 0))
          = dot (edge P) y * dot (edge P) y / (4 * P 0 0 * P 0 0) := by grind
      have hq : 0 < 4 * P 0 0 * P 0 0 := by have := Rat.mul_pos h0 h0; grind
      rw [e1, div_le_iff hq, ← hL]
      have e2 : dot (edge P) (edge P) / (4 * P 0 0 * P 0 0) * dot y y * (4 * P 0 0 * P 0 0)
          = dot (edge P) (edge P) * dot y y := by grind
      rw [e2]; exact h4
    generalize dot (edge P) y / (2 * P 0 0) = l at *
    generalize dot y y = w at *
    generalize quad (bend P) y = q at *
    generalize P 0 0 = p at *
    clear hL h4 h2 h1 h ih
    -- a^2 <= 2 (a + l)^2 + 2 l^2
    have k1 := sq_nonneg (a + 2 * l)
    have k2 := mul_le_right h6 (sq_nonneg (a + l))
    have k3 := mul_le_right h7 (Rat.mul_nonneg (Rat.le_of_lt hd) h9)
    have k4 : c / (2 * L + 1) * ((2 * L + 1) * w) = c * w := by grind
    have k5 := mul_le_left h10 (Rat.le_of_lt h8)
    have k6 := mul_le_left k1 (Rat.le_of_lt h8)
    grind

end Definite

end ControlWaterbed
