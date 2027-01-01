/-
Pillar 1: the three-way periodic-cancellation equivalence.
Pillar 2: the bounded periodic gauge and linearity in the defect.
Pillar 3: the affine block-matrix coboundary.
-/
import X1Coboundary.Poly

namespace X1Coboundary

variable {d : Nat}

/-- `A = I + W`. -/
def shearA (W : Mat d) : Mat d := matAdd matId W

/-- `B j = A + sigma j E`. -/
def shearB (W E : Mat d) (sigma : Nat → Rat) (j : Nat) : Mat d :=
  matAdd (shearA W) (matSmul (sigma j) E)

/-- `P 0 = I`, `P (t + 1) = B t * P t`. -/
def shearP (W E : Mat d) (sigma : Nat → Rat) : Nat → Mat d
  | 0 => matId
  | t + 1 => matMul (shearB W E sigma t) (shearP W E sigma t)

/-- `F t = P t - A^t`. -/
def shearF (W E : Mat d) (sigma : Nat → Rat) (t : Nat) : Mat d :=
  matSub (shearP W E sigma t) (matPow (shearA W) t)

theorem shearA_eq (W : Mat d) : shearA W = 1 + W := rfl
theorem shearB_eq (W E : Mat d) (sigma : Nat → Rat) (t : Nat) :
    shearB W E sigma t = shearA W + sigma t • E := rfl
theorem shearP_zero (W E : Mat d) (sigma : Nat → Rat) : shearP W E sigma 0 = 1 := rfl
theorem shearP_succ (W E : Mat d) (sigma : Nat → Rat) (t : Nat) :
    shearP W E sigma (t + 1) = (shearA W + sigma t • E) * shearP W E sigma t := rfl
theorem shearF_eq (W E : Mat d) (sigma : Nat → Rat) (t : Nat) :
    shearF W E sigma t = shearP W E sigma t - shearA W ^ t := rfl
theorem shearP_eq (W E : Mat d) (sigma : Nat → Rat) (t : Nat) :
    shearP W E sigma t = shearA W ^ t + shearF W E sigma t := by
  rw [shearF_eq]; mat_lin

theorem sign_sq {s : Rat} (h : s = 1 ∨ s = -1) : s * s = 1 := by grind

/-- `F (t + 1) = B t F t + sigma t E A^t`. -/
theorem shearF_succ (W E : Mat d) (sigma : Nat → Rat) (t : Nat) :
    shearF W E sigma (t + 1) =
      shearB W E sigma t * shearF W E sigma t + sigma t • (E * shearA W ^ t) := by
  rw [shearF_eq, shearF_eq, shearP_succ, shearB_eq, pow_succ', mul_sub, add_mul (shearA W),
    add_mul (shearA W), smul_mul, smul_mul]
  mat_lin

/-! ### Step 2: boundedness forces `E W = 0` -/

theorem defect_transport_bounded {W E : Mat d} {sigma : Nat → Rat}
    (hs : ∀ j, sigma j = 1 ∨ sigma j = -1) (hF : MatSeqBounded (shearF W E sigma)) :
    MatSeqBounded (fun t => E * shearA W ^ t) := by
  have hsb : ∃ C, ∀ t, ratAbs (sigma t) ≤ C :=
    ⟨1, fun t => by rcases hs t with h | h <;> rw [h] <;> decide +kernel⟩
  have hB : MatSeqBounded (shearB W E sigma) :=
    bounded_add (bounded_const (shearA W)) (bounded_smul (bounded_const E) hsb)
  have h := bounded_smul (bounded_sub (bounded_comp hF (· + 1)) (bounded_mul hB hF)) hsb
  have e : (fun t => sigma t •
      (shearF W E sigma (t + 1) - shearB W E sigma t * shearF W E sigma t)) =
      fun t => E * shearA W ^ t := funext fun t => by
    rw [shearF_succ]
    have := sign_sq (hs t)
    refine Mat.ext fun i j => ?_
    simp only [add_apply, sub_apply, smul_apply]
    grind
  rwa [e] at h

theorem mul_eq_zero_of_transport_bounded {W E : Mat d} (hW : IsNilpotent W)
    (h : MatSeqBounded (fun t => E * shearA W ^ t)) : E * W = 0 := by
  obtain ⟨n, hn⟩ := hW
  have hn2 : W ^ (n + 1 + 1) = 0 := pow_eq_zero_of_le (m := n) hn (by omega)
  have e : (fun t => E * shearA W ^ t) =
      fun t => matSum (n + 1 + 1) (fun k => (natChoose t k : Rat) • (E * W ^ k)) :=
    funext fun t => by
      rw [shearA_eq, newton_pow hn2, mul_matSum]
      exact matSum_congr fun k _ => mul_smul _ _ _
  rw [e] at h
  have := newton_bounded h (k := 1) (by omega) (by omega)
  rwa [pow_one] at this

/-! ### Step 3: normal-form words and `P p = A^p` -/

/-- The span of the normal-form words `W^a E^b` of length at least `n`. -/
inductive WordSpan (W E : Mat d) (n : Nat) : Mat d → Prop
  | zero : WordSpan W E n 0
  | add {X Y : Mat d} : WordSpan W E n X → WordSpan W E n Y → WordSpan W E n (X + Y)
  | smul (c : Rat) {X : Mat d} : WordSpan W E n X → WordSpan W E n (c • X)
  | word (a b : Nat) : n ≤ a + b → WordSpan W E n (W ^ a * E ^ b)

theorem WordSpan.mono {W E X : Mat d} {m n : Nat} (h : m ≤ n) (hX : WordSpan W E n X) :
    WordSpan W E m X := by
  induction hX with
  | zero => exact .zero
  | add _ _ h1 h2 => exact .add h1 h2
  | smul c _ h1 => exact .smul c h1
  | word a b hab => exact .word a b (by omega)

theorem WordSpan.word_mul {W E : Mat d} (hEW : E * W = 0) (a b c e : Nat) {n : Nat}
    (h : n ≤ (a + b) + (c + e)) : WordSpan W E n ((W ^ a * E ^ b) * (W ^ c * E ^ e)) := by
  cases b with
  | zero =>
    rw [pow_zero, mul_one, ← mul_assoc, ← pow_add]
    exact .word _ _ (by omega)
  | succ b =>
    cases c with
    | zero =>
      rw [pow_zero, one_mul, mul_assoc, ← pow_add]
      exact .word _ _ (by omega)
    | succ c =>
      have : (W ^ a * E ^ (b + 1)) * (W ^ (c + 1) * E ^ e) = 0 := by
        rw [pow_succ, pow_succ']
        simp only [mul_assoc]
        rw [← mul_assoc E W, hEW, zero_mul, mul_zero, mul_zero]
      rw [this]; exact .zero

theorem WordSpan.mul {W E X Y : Mat d} (hEW : E * W = 0) {m n : Nat}
    (hX : WordSpan W E m X) (hY : WordSpan W E n Y) : WordSpan W E (m + n) (X * Y) := by
  induction hX with
  | zero => rw [zero_mul]; exact .zero
  | add _ _ h1 h2 => rw [add_mul]; exact .add h1 h2
  | smul c _ h1 => rw [smul_mul]; exact .smul c h1
  | word a b hab =>
    induction hY with
    | zero => rw [mul_zero]; exact .zero
    | add _ _ h1 h2 => rw [mul_add]; exact .add h1 h2
    | smul c _ h1 => rw [mul_smul]; exact .smul c h1
    | word c e hce => exact .word_mul hEW a b c e (by omega)

theorem WordSpan.eq_zero {W E X : Mat d} {m n : Nat} (hW : W ^ m = 0) (hE : E ^ n = 0)
    (hX : WordSpan W E (m + n) X) : X = 0 := by
  induction hX with
  | zero => rfl
  | add _ _ h1 h2 => rw [h1, h2, add_zero]
  | smul c _ h1 => rw [h1, smul_zero]
  | word a b hab =>
    by_cases h : m ≤ a
    · rw [pow_eq_zero_of_le hW h, zero_mul]
    · rw [pow_eq_zero_of_le hE (show n ≤ b by omega), mul_zero]

theorem WordSpan.pow {W E X : Mat d} (hEW : E * W = 0) (hX : WordSpan W E 1 X) :
    ∀ k : Nat, WordSpan W E k (X ^ k)
  | 0 => by
      have := WordSpan.word (W := W) (E := E) (n := 0) 0 0 (by omega)
      rwa [pow_zero, pow_zero, one_mul] at this
  | k + 1 => by rw [pow_succ]; exact (WordSpan.pow hEW hX k).mul hEW hX

theorem wordSpan_shearP {W E : Mat d} (hEW : E * W = 0) (sigma : Nat → Rat) :
    ∀ t, WordSpan W E 1 (shearP W E sigma t - 1)
  | 0 => by
      rw [shearP_zero, show (1 : Mat d) - 1 = 0 by mat_lin]; exact .zero
  | t + 1 => by
      have ih := wordSpan_shearP hEW sigma t
      have hW : WordSpan W E 1 W := by
        have := WordSpan.word (W := W) (E := E) (n := 1) 1 0 (by omega)
        rwa [pow_one, pow_zero, mul_one] at this
      have hE : WordSpan W E 1 E := by
        have := WordSpan.word (W := W) (E := E) (n := 1) 0 1 (by omega)
        rwa [pow_one, pow_zero, one_mul] at this
      have e : shearP W E sigma (t + 1) - 1 = (shearP W E sigma t - 1) +
          (W + sigma t • E) * (shearP W E sigma t - 1) + (W + sigma t • E) := by
        rw [shearP_succ, shearA_eq, mul_sub, mul_one, add_mul, add_mul, add_mul, one_mul]
        mat_lin
      have hWE := WordSpan.add hW (.smul (sigma t) hE)
      rw [e]
      exact .add (.add ih ((hWE.mul hEW ih).mono (by omega))) hWE

theorem shearP_zero_sign (W E : Mat d) : ∀ t, shearP W E (fun _ => 0) t = shearA W ^ t
  | 0 => rfl
  | t + 1 => by rw [shearP_succ, shearP_zero_sign W E t, zero_smul, add_zero, pow_succ']

theorem shearP_add_period {W E : Mat d} {sigma : Nat → Rat} {p : Nat}
    (hper : ∀ j, sigma (j + p) = sigma j) :
    ∀ t, shearP W E sigma (t + p) = shearP W E sigma t * shearP W E sigma p
  | 0 => by rw [Nat.zero_add, shearP_zero, one_mul]
  | t + 1 => by
      rw [show t + 1 + p = (t + p) + 1 by omega, shearP_succ, shearP_add_period hper t, hper,
        shearP_succ, mul_assoc]

theorem shearP_mul_period {W E : Mat d} {sigma : Nat → Rat} {p : Nat}
    (hper : ∀ j, sigma (j + p) = sigma j) :
    ∀ k, shearP W E sigma (k * p) = shearP W E sigma p ^ k
  | 0 => by rw [Nat.zero_mul]; rfl
  | k + 1 => by
      rw [Nat.succ_mul, shearP_add_period hper, shearP_mul_period hper k, pow_succ]

/-- Step 3: a bounded defect with `E W = 0` closes up after one period. -/
theorem shearF_period_eq_zero {W E : Mat d} {sigma : Nat → Rat} {p : Nat}
    (hW : IsNilpotent W) (hE : IsNilpotent E) (hEW : E * W = 0)
    (hper : ∀ j, sigma (j + p) = sigma j) (hF : MatSeqBounded (shearF W E sigma)) :
    shearF W E sigma p = 0 := by
  obtain ⟨m, hm⟩ := hW
  obtain ⟨n, hn⟩ := hE
  have expand : ∀ s : Nat → Rat, (∀ j, s (j + p) = s j) → ∀ k,
      shearP W E s (k * p) = matSum (m + n + 1 + 1)
        (fun j => (natChoose k j : Rat) • (shearP W E s p - 1) ^ j) := by
    intro s hs k
    have hz : (shearP W E s p - 1) ^ (m + n + 1 + 1) = 0 :=
      pow_eq_zero_of_le
        (WordSpan.eq_zero hm hn ((wordSpan_shearP hEW s p).pow hEW (m + n))) (by omega)
    rw [shearP_mul_period hs, ← newton_pow hz,
      show (1 : Mat d) + (shearP W E s p - 1) = shearP W E s p by mat_lin]
  have hb := bounded_comp hF (· * p)
  have e : (fun k => shearF W E sigma (k * p)) = fun k => matSum (m + n + 1 + 1)
      (fun j => (natChoose k j : Rat) •
        ((shearP W E sigma p - 1) ^ j - (shearA W ^ p - 1) ^ j)) := funext fun k => by
    rw [shearF_eq, expand sigma hper, ← shearP_zero_sign W E (k * p),
      expand (fun _ => 0) (fun _ => rfl), matSum_sub, shearP_zero_sign]
    exact matSum_congr fun j _ => by mat_lin
  rw [e] at hb
  have h1 := newton_bounded hb (k := 1) (by omega) (by omega)
  rw [pow_one, pow_one] at h1
  rw [shearF_eq, ← h1]
  mat_lin

/-! ### Step 4: the `H`-parity split -/

theorem mul_shearA_pow {W E : Mat d} (hEW : E * W = 0) : ∀ t : Nat, E * shearA W ^ t = E
  | 0 => by rw [pow_zero, mul_one]
  | t + 1 => by
      rw [pow_succ, ← mul_assoc, mul_shearA_pow hEW t, shearA_eq, mul_add, mul_one, hEW,
        add_zero]

/-- `E P_t` depends on `E` alone. -/
theorem mul_shearP {W E : Mat d} (hEW : E * W = 0) (sigma : Nat → Rat) :
    ∀ t, E * shearP W E sigma t = shearP 0 E sigma t * E
  | 0 => by rw [shearP_zero, shearP_zero, mul_one, one_mul]
  | t + 1 => by
      have : E * (shearA W + sigma t • E) = (shearA 0 + sigma t • E) * E := by
        rw [shearA_eq, shearA_eq, mul_add, mul_add, hEW, mul_one, add_mul, add_mul, one_mul,
          zero_mul, mul_smul, smul_mul]
      rw [shearP_succ, ← mul_assoc, this, mul_assoc, mul_shearP hEW sigma t, ← mul_assoc,
        ← shearP_succ]

theorem commute_shearP_zero (E : Mat d) (sigma : Nat → Rat) :
    ∀ t, E * shearP 0 E sigma t = shearP 0 E sigma t * E :=
  mul_shearP (mul_zero E) sigma

/-- The product of the two opposite sign walks in `E` alone is `(I - E^2)^t`. -/
theorem shearP_zero_mul_neg (E : Mat d) {sigma : Nat → Rat}
    (hs : ∀ j, sigma j = 1 ∨ sigma j = -1) :
    ∀ t, shearP 0 E sigma t * shearP 0 E (fun j => -sigma j) t = (1 + -(E * E)) ^ t
  | 0 => by rw [shearP_zero, shearP_zero, one_mul, pow_zero]
  | t + 1 => by
      have hc := commute_shearP_zero E sigma t
      have hc' : shearP 0 E sigma t * (shearA 0 + (-sigma t) • E) =
          (shearA 0 + (-sigma t) • E) * shearP 0 E sigma t := by
        rw [shearA_eq, add_zero, mul_add, add_mul, mul_one, one_mul, mul_smul, smul_mul, hc]
      have hsq : (shearA 0 + sigma t • E) * (shearA 0 + (-sigma t) • E) = 1 + -(E * E) := by
        have := sign_sq (hs t)
        rw [shearA_eq, add_zero, mul_add, add_mul, add_mul, mul_one, one_mul, mul_one,
          mul_smul, smul_mul]
        refine Mat.ext fun i j => ?_
        simp only [add_apply, smul_apply, neg_apply]
        grind
      rw [shearP_succ, shearP_succ, mul_assoc, ← mul_assoc (shearP 0 E sigma t), hc',
        mul_assoc, shearP_zero_mul_neg E hs t, ← mul_assoc, hsq, pow_succ']

/-- Conjugation by the involution flips every sign. -/
theorem conj_shearP {W E H : Mat d} (hHH : H * H = 1) (hHW : H * W = W * H)
    (hHE : H * E = -(E * H)) (sigma : Nat → Rat) :
    ∀ t, H * shearP W E sigma t = shearP W E (fun j => -sigma j) t * H
  | 0 => by rw [shearP_zero, shearP_zero, mul_one, one_mul]
  | t + 1 => by
      have : H * (shearA W + sigma t • E) = (shearA W + (-sigma t) • E) * H := by
        rw [shearA_eq, mul_add, mul_add, mul_smul, hHW, hHE, add_mul, add_mul, smul_mul,
          mul_one, one_mul]
        mat_lin
      rw [shearP_succ, ← mul_assoc, this, mul_assoc, conj_shearP hHH hHW hHE sigma t,
        ← mul_assoc, ← shearP_succ (sigma := fun j => -sigma j)]

theorem neg_sq_pow (E : Mat d) : ∀ k : Nat, ∃ c : Rat, (-(E * E)) ^ k = c • E ^ (k + k)
  | 0 => ⟨1, (one_smul 1).symm⟩
  | k + 1 => by
      obtain ⟨c, hc⟩ := neg_sq_pow E k
      refine ⟨-c, ?_⟩
      rw [pow_succ, hc, show k + 1 + (k + 1) = k + k + 1 + 1 by omega, pow_succ, pow_succ,
        smul_mul, mul_neg, mul_assoc]
      mat_lin

/-- Combining both sign walks: `P p = A^p` and the involution give `E^3 = 0`. -/
theorem cube_eq_zero {W E H : Mat d} {sigma : Nat → Rat} {p : Nat}
    (hE : IsNilpotent E) (hHH : H * H = 1) (hHW : H * W = W * H) (hHE : H * E = -(E * H))
    (hp : p > 0) (hs : ∀ j, sigma j = 1 ∨ sigma j = -1) (hEW : E * W = 0)
    (hP : shearP W E sigma p = shearA W ^ p) : E * E * E = 0 := by
  have hA : H * shearA W = shearA W * H := by
    rw [shearA_eq, mul_add, add_mul, mul_one, one_mul, hHW]
  have hN : shearP W E (fun j => -sigma j) p = shearA W ^ p := by
    have h := conj_shearP hHH hHW hHE sigma p
    rw [hP, commute_pow hA] at h
    have h2 := congrArg (· * H) h
    simp only [mul_assoc, hHH, mul_one] at h2
    exact h2.symm
  have h1 := mul_shearP hEW sigma p
  have h2 := mul_shearP hEW (fun j => -sigma j) p
  rw [hP, mul_shearA_pow hEW] at h1
  rw [hN, mul_shearA_pow hEW] at h2
  have hD : (1 + -(E * E)) ^ p * E = E := by
    rw [← shearP_zero_mul_neg E hs, mul_assoc, ← h2, ← h1]
  have hper : ∀ t, (1 + -(E * E)) ^ (t + p) * E = (1 + -(E * E)) ^ t * E := fun t => by
    rw [pow_add, mul_assoc, hD]
  have hb := bounded_of_periodic (F := fun t => (1 + -(E * E)) ^ t * E) hp hper
  obtain ⟨n, hn⟩ := hE
  have hz : (-(E * E)) ^ (n + 1 + 1) = 0 := by
    obtain ⟨c, hc⟩ := neg_sq_pow E (n + 1 + 1)
    rw [hc, pow_eq_zero_of_le (m := n) hn (by omega), smul_zero]
  have e : (fun t => (1 + -(E * E)) ^ t * E) = fun t => matSum (n + 1 + 1)
      (fun k => (natChoose t k : Rat) • ((-(E * E)) ^ k * E)) := funext fun t => by
    rw [newton_pow hz, matSum_mul]
    exact matSum_congr fun k _ => smul_mul _ _ _
  rw [e] at hb
  have h := newton_bounded hb (k := 1) (by omega) (by omega)
  rw [pow_one, neg_mul, neg_eq_smul] at h
  rw [← one_smul (E * E * E), show (1 : Rat) = (-1) * (-1) by decide +kernel, ← smul_smul, h,
    smul_zero]

/-- The sign sum `sum_{j < t} sigma j`, read off as the constant shifted coefficient. -/
def signSum (sigma : Nat → Rat) (t : Nat) : Rat := polyCoeff (polyShift (fPoly sigma t)) 0

theorem signSum_succ (sigma : Nat → Rat) (t : Nat) :
    signSum sigma (t + 1) = sigma t + signSum sigma t :=
  polyCoeff_shift_zero _ _

/-- The polynomial in `W` multiplying `E^2` in `P t`. -/
def quadPoly (sigma : Nat → Rat) : Nat → List Rat
  | 0 => []
  | t + 1 => polyAdd (polyMul [1, 1] (quadPoly sigma t)) [sigma t * signSum sigma t]

/-- Its constant term is `(s^2 - t) / 2`. -/
theorem quadPoly_coeff_zero {sigma : Nat → Rat} (hs : ∀ j, sigma j = 1 ∨ sigma j = -1) :
    ∀ t : Nat, 2 * polyCoeff (quadPoly sigma t) 0 = signSum sigma t * signSum sigma t - t
  | 0 => by
      show (2 : Rat) * 0 = 0 * 0 - ((0 : Nat) : Rat)
      decide +kernel
  | t + 1 => by
      have ih := quadPoly_coeff_zero hs t
      have := sign_sq (hs t)
      rw [quadPoly, polyCoeff_add, polyCoeff_linear_zero, signSum_succ, polyCoeff,
        Rat.natCast_add]
      grind

/-- With `E W = 0` and `E^3 = 0`: `P t = A^t + f_t(A) E + K_t(W) E^2`. -/
theorem shearP_expand {W E : Mat d} (hEW : E * W = 0) (hE3 : E * E * E = 0)
    (sigma : Nat → Rat) : ∀ t, shearP W E sigma t = shearA W ^ t +
      polyEvalMat (polyShift (fPoly sigma t)) W * E + polyEvalMat (quadPoly sigma t) W * (E * E)
  | 0 => by
      rw [shearP_zero, pow_zero, fPoly, quadPoly, polyShift, peval_nil, zero_mul, zero_mul,
        add_zero, add_zero]
  | t + 1 => by
      have h1 : E * (polyEvalMat (polyShift (fPoly sigma t)) W * E) =
          signSum sigma t • (E * E) := by
        rw [← mul_assoc, mul_peval_of_mul_eq_zero hEW, smul_mul]; rfl
      have h2 : E * (polyEvalMat (quadPoly sigma t) W * (E * E)) = 0 := by
        rw [← mul_assoc, mul_peval_of_mul_eq_zero hEW, smul_mul, ← mul_assoc, hE3, smul_zero]
      rw [shearP_succ, shearP_expand hEW hE3 sigma t, fPoly, quadPoly, polyShift, peval_add,
        peval_add, peval_mul, peval_mul, peval_const, peval_const, peval_one_add, ← shearA_eq,
        add_mul (shearA W), smul_mul, mul_add E, mul_add E, h1, h2, mul_shearA_pow hEW,
        mul_add (shearA W), mul_add (shearA W), pow_succ', add_mul (_ • (1 : Mat d)),
        add_mul (shearA W * _), smul_mul, smul_mul, one_mul, one_mul, mul_assoc, mul_assoc]
      mat_lin

/-! ### Sufficiency and the explicit first-order form -/

/-- With `E W = 0` and `E^2 = 0` the defect is exactly first order: `F t = f_t(A) E`. -/
theorem shearF_first_order {W E : Mat d} (hEW : E * W = 0) (hEE : E * E = 0)
    (sigma : Nat → Rat) (t : Nat) :
    shearF W E sigma t = polyEvalMat (polyShift (fPoly sigma t)) W * E := by
  rw [shearF_eq, shearP_expand hEW (by rw [hEE, zero_mul]) sigma t, hEE, mul_zero]
  mat_lin

/-- The same statement as an explicit sum `sum_{j < t} sigma j A^(t - 1 - j) E`. -/
theorem shearF_eq_sum {W E : Mat d} (hEW : matMul E W = matZero) (hEE : matMul E E = matZero)
    (sigma : Nat → Rat) (t : Nat) :
    shearF W E sigma t = matMul
      (matSum t (fun j => matSmul (sigma j) (matPow (shearA W) (t - 1 - j)))) E := by
  rw [← polyEvalMat_fPoly, shearF_first_order hEW hEE, polyEvalMat_shift]
  rfl

theorem shearF_periodic {W E : Mat d} {sigma : Nat → Rat} {p : Nat} (hEW : E * W = 0)
    (hper : ∀ j, sigma (j + p) = sigma j) (h0 : shearF W E sigma p = 0) :
    ∀ t, shearF W E sigma (t + p) = shearF W E sigma t
  | 0 => by
      rw [Nat.zero_add, h0, shearF_eq, shearP_zero, pow_zero]; mat_lin
  | t + 1 => by
      rw [show t + 1 + p = (t + p) + 1 by omega, shearF_succ, shearF_succ,
        shearF_periodic hEW hper h0 t, mul_shearA_pow hEW, mul_shearA_pow hEW, shearB_eq,
        shearB_eq, hper]

/-! ### Necessity -/

theorem necessity {W E H : Mat d} {sigma : Nat → Rat} {p r : Nat}
    (hW : IsNilpotent W) (hE : IsNilpotent E) (hE_ne : E ≠ 0) (hHH : H * H = 1)
    (hHWH : H * W * H = W) (hHEH : H * E * H = -E) (hp : p > 0)
    (hs : ∀ j, sigma j = 1 ∨ sigma j = -1) (hper : ∀ j, sigma (j + p) = sigma j)
    (hr0 : W ^ r * E = 0) (hr : ∀ a, a < r → W ^ a * E ≠ 0)
    (hF : MatSeqBounded (shearF W E sigma)) :
    E * W = 0 ∧ E * E = 0 ∧ PolyDivByXMinusOnePow (fPoly sigma p) r := by
  have hHW : H * W = W * H := by
    have h := congrArg (· * H) hHWH
    simp only [mul_assoc, hHH, mul_one] at h
    exact h
  have hHE : H * E = -(E * H) := by
    have h := congrArg (· * H) hHEH
    simp only [mul_assoc, hHH, mul_one, neg_mul] at h
    exact h
  have hEW := mul_eq_zero_of_transport_bounded hW (defect_transport_bounded hs hF)
  have hFp := shearF_period_eq_zero hW hE hEW hper hF
  have hE3 := cube_eq_zero hE hHH hHW hHE hp hs hEW (eq_of_sub_eq_zero hFp)
  have hsum : polyEvalMat (polyShift (fPoly sigma p)) W * E +
      polyEvalMat (quadPoly sigma p) W * (E * E) = 0 := by
    rw [← hFp, shearF_eq, shearP_expand hEW hE3]; mat_lin
  have hflip : -(polyEvalMat (polyShift (fPoly sigma p)) W * E) +
      polyEvalMat (quadPoly sigma p) W * (E * E) = 0 := by
    have hEE : H * (E * E) = E * E * H := by
      rw [← mul_assoc, hHE, neg_mul, mul_assoc, hHE, mul_neg, mul_assoc]; mat_lin
    have h := congrArg (fun X => H * X * H) hsum
    simp only [mul_add, mul_zero, zero_mul, ← mul_assoc H, peval_commute hHW] at h
    rw [mul_assoc _ H, mul_assoc _ H, hHE, hEE, mul_neg, add_mul, neg_mul, mul_assoc,
      mul_assoc E, mul_assoc _ (E * E * H), mul_assoc (E * E), hHH, mul_one, mul_one] at h
    exact h
  have hodd : polyEvalMat (polyShift (fPoly sigma p)) W * E = 0 := by
    refine Mat.ext fun i j => ?_
    have h1 := congrFun (congrFun hsum i) j
    have h2 := congrFun (congrFun hflip i) j
    simp only [add_apply, neg_apply, zero_apply] at h1 h2 ⊢
    grind
  have heven : polyEvalMat (quadPoly sigma p) W * (E * E) = 0 := by
    rw [hodd, zero_add] at hsum; exact hsum
  have hcoeff := coeff_eq_zero_of_peval_mul hW _ E r hodd hr
  have hrpos : 0 < r := Nat.pos_of_ne_zero fun h => by
    subst h; rw [pow_zero, one_mul] at hr0; exact hE_ne hr0
  refine ⟨hEW, Classical.byContradiction fun hEE => ?_, (polyDiv_iff_shift r _).2 hcoeff⟩
  have hs0 : signSum sigma p = 0 := hcoeff 0 hrpos
  have hq := coeff_eq_zero_of_peval_mul hW _ (E * E) 1 heven (fun a ha => by
    rw [show a = 0 by omega, pow_zero, one_mul]; exact hEE) 0 (by omega)
  have h := quadPoly_coeff_zero hs p
  rw [hq, hs0] at h
  have hp' : (p : Rat) = 0 := by grind
  rw [Rat.natCast_eq_zero_iff] at hp'
  omega

/-! ### Pillar 1 -/

/-- **Main theorem.** For nilpotent `W` and `E ≠ 0` with an involution `H` fixing `W` and
negating `E`, a `p`-periodic sign schedule, and `r` the exact index with `W^r E = 0`, these
are equivalent: the defect `F` is bounded; `E W = 0`, `E^2 = 0` and `(z - 1)^r` divides the
period sign polynomial; `F` is `p`-periodic. -/
theorem periodic_cancellation_iff {W E H : Mat d} {sigma : Nat → Rat} {p r : Nat}
    (hW : IsNilpotent W) (hE : IsNilpotent E) (hE_ne : E ≠ matZero)
    (hH2 : matMul H H = matId)
    (hHW : matMul (matMul H W) H = W)
    (hHE : matMul (matMul H E) H = matNeg E)
    (hp : p > 0)
    (hsigma_sign : ∀ j, sigma j = 1 ∨ sigma j = -1)
    (hsigma_per : ∀ j, sigma (j + p) = sigma j)
    (hWrE_zero : matMul (matPow W r) E = matZero)
    (hWrE_min : ∀ a, a < r → matMul (matPow W a) E ≠ matZero) :
    (MatSeqBounded (shearF W E sigma) ↔
      (matMul E W = matZero ∧ matMul E E = matZero ∧
        PolyDivByXMinusOnePow (fPoly sigma p) r)) ∧
    ((matMul E W = matZero ∧ matMul E E = matZero ∧
        PolyDivByXMinusOnePow (fPoly sigma p) r) ↔
      ∀ t, shearF W E sigma (t + p) = shearF W E sigma t) := by
  have h12 := necessity hW hE hE_ne hH2 hHW hHE hp hsigma_sign hsigma_per hWrE_zero hWrE_min
  have h31 := bounded_of_periodic (F := shearF W E sigma) hp
  have h23 : (matMul E W = matZero ∧ matMul E E = matZero ∧
        PolyDivByXMinusOnePow (fPoly sigma p) r) →
      ∀ t, shearF W E sigma (t + p) = shearF W E sigma t := fun ⟨hEW, hEE, hdiv⟩ =>
    shearF_periodic hEW hsigma_per <| by
      rw [shearF_first_order hEW hEE]
      exact peval_mul_eq_zero _ E r ((polyDiv_iff_shift r _).1 hdiv) hWrE_zero
  exact ⟨⟨h12, fun h => h31 (h23 h)⟩, ⟨h23, fun h => h12 (h31 h)⟩⟩

/-- The main theorem with divisibility read as vanishing of the first `r` coefficients of
`f(1 + u)`. -/
theorem periodic_cancellation_iff_shift {W E H : Mat d} {sigma : Nat → Rat} {p r : Nat}
    (hW : IsNilpotent W) (hE : IsNilpotent E) (hE_ne : E ≠ matZero)
    (hH2 : matMul H H = matId)
    (hHW : matMul (matMul H W) H = W)
    (hHE : matMul (matMul H E) H = matNeg E)
    (hp : p > 0)
    (hsigma_sign : ∀ j, sigma j = 1 ∨ sigma j = -1)
    (hsigma_per : ∀ j, sigma (j + p) = sigma j)
    (hWrE_zero : matMul (matPow W r) E = matZero)
    (hWrE_min : ∀ a, a < r → matMul (matPow W a) E ≠ matZero) :
    (MatSeqBounded (shearF W E sigma) ↔
      (matMul E W = matZero ∧ matMul E E = matZero ∧
        ∀ k, k < r → polyCoeff (polyShift (fPoly sigma p)) k = 0)) ∧
    ((matMul E W = matZero ∧ matMul E E = matZero ∧
        ∀ k, k < r → polyCoeff (polyShift (fPoly sigma p)) k = 0) ↔
      ∀ t, shearF W E sigma (t + p) = shearF W E sigma t) := by
  rw [← polyDiv_iff_shift]
  exact periodic_cancellation_iff hW hE hE_ne hH2 hHW hHE hp hsigma_sign hsigma_per hWrE_zero
    hWrE_min

/-- The index `r` of the main theorem always exists. -/
theorem exists_nilpotence_index {W : Mat d} (hW : IsNilpotent W) (E : Mat d) :
    ∃ r, matMul (matPow W r) E = matZero ∧
      ∀ a, a < r → matMul (matPow W a) E ≠ matZero := by
  obtain ⟨n, hn⟩ := hW
  have key : ∀ n, matMul (matPow W n) E = matZero → ∃ r, matMul (matPow W r) E = matZero ∧
      ∀ a, a < r → matMul (matPow W a) E ≠ matZero := by
    intro n
    induction n using Nat.strongRecOn with
    | ind n ih =>
      intro h
      by_cases hex : ∃ a, a < n ∧ matMul (matPow W a) E = matZero
      · obtain ⟨a, ha, h0⟩ := hex; exact ih a ha h0
      · exact ⟨n, h, fun a ha h0 => hex ⟨a, ha, h0⟩⟩
  exact key n (by rw [hn]; exact zero_mul E)

/-! ### Pillar 2 -/

/-- The gauge `U t = I + F t`. -/
def gaugeU (W E : Mat d) (sigma : Nat → Rat) (t : Nat) : Mat d :=
  matAdd matId (shearF W E sigma t)

/-- Its inverse `I - F t`. -/
def gaugeUinv (W E : Mat d) (sigma : Nat → Rat) (t : Nat) : Mat d :=
  matSub matId (shearF W E sigma t)

theorem mul_shearF {W E : Mat d} (hEW : E * W = 0) (hEE : E * E = 0) (sigma : Nat → Rat)
    (t : Nat) : E * shearF W E sigma t = 0 := by
  rw [shearF_first_order hEW hEE, ← mul_assoc, mul_peval_of_mul_eq_zero hEW, smul_mul, hEE,
    smul_zero]

theorem shearF_mul_shearF {W E : Mat d} (hEW : E * W = 0) (hEE : E * E = 0)
    (sigma : Nat → Rat) (s t : Nat) : shearF W E sigma s * shearF W E sigma t = 0 := by
  rw [shearF_first_order hEW hEE sigma s, mul_assoc, mul_shearF hEW hEE, mul_zero]

/-- `U t` and `Uinv t` are mutually inverse. -/
theorem gauge_inverse {W E : Mat d} (hEW : matMul E W = matZero) (hEE : matMul E E = matZero)
    (sigma : Nat → Rat) (t : Nat) :
    matMul (gaugeU W E sigma t) (gaugeUinv W E sigma t) = matId ∧
      matMul (gaugeUinv W E sigma t) (gaugeU W E sigma t) = matId := by
  have hFF := shearF_mul_shearF hEW hEE sigma t t
  constructor
  · show (1 + shearF W E sigma t) * (1 - shearF W E sigma t) = 1
    rw [mul_sub, mul_one, add_mul, one_mul, hFF]; mat_lin
  · show (1 - shearF W E sigma t) * (1 + shearF W E sigma t) = 1
    rw [mul_add, mul_one, sub_mul, one_mul, hFF]; mat_lin

/-- Exact coboundary identity `B t = U (t + 1) A Uinv t`. -/
theorem gauge_coboundary {W E : Mat d} (hEW : matMul E W = matZero)
    (hEE : matMul E E = matZero) (sigma : Nat → Rat) (t : Nat) :
    shearB W E sigma t =
      matMul (matMul (gaugeU W E sigma (t + 1)) (shearA W)) (gaugeUinv W E sigma t) := by
  have hEA : E * shearA W = E := by
    have := mul_shearA_pow hEW 1; rwa [pow_one] at this
  have hFA : shearF W E sigma (t + 1) * shearA W = shearF W E sigma (t + 1) := by
    rw [shearF_first_order hEW hEE, mul_assoc, hEA]
  have hBU : gaugeU W E sigma (t + 1) * shearA W = shearB W E sigma t * gaugeU W E sigma t := by
    show (1 + shearF W E sigma (t + 1)) * shearA W =
      shearB W E sigma t * (1 + shearF W E sigma t)
    rw [add_mul, one_mul, hFA, shearF_succ, mul_shearA_pow hEW, mul_add, mul_one, shearB_eq]
    mat_lin
  show _ = gaugeU W E sigma (t + 1) * shearA W * gaugeUinv W E sigma t
  rw [hBU, mul_assoc, show gaugeU W E sigma t * gaugeUinv W E sigma t = 1 from
    (gauge_inverse hEW hEE sigma t).1, mul_one]

/-- Chord linearity: scaling the defect `E` by `u` scales `F t` by exactly `u`. -/
theorem chord_linear {W E : Mat d} (hEW : matMul E W = matZero) (hEE : matMul E E = matZero)
    (sigma : Nat → Rat) (u : Rat) (t : Nat) :
    shearF W (matSmul u E) sigma t = matSmul u (shearF W E sigma t) := by
  have h1 : (u • E) * W = 0 := by rw [smul_mul, show E * W = 0 from hEW, smul_zero]
  have h2 : (u • E) * (u • E) = 0 := by
    rw [smul_mul, mul_smul, show E * E = 0 from hEE, smul_zero, smul_zero]
  show shearF W (u • E) sigma t = u • shearF W E sigma t
  rw [shearF_first_order h1 h2, shearF_first_order hEW hEE, mul_smul]

/-- **Pillar 2.** Under the hypotheses of the main theorem, a bounded defect yields a bounded,
`p`-periodic, invertible gauge that carries the constant cocycle `A` to `B t`, and the defect
is linear in `E`. -/
theorem periodic_gauge_coboundary {W E H : Mat d} {sigma : Nat → Rat} {p r : Nat}
    (hW : IsNilpotent W) (hE : IsNilpotent E) (hE_ne : E ≠ matZero)
    (hH2 : matMul H H = matId)
    (hHW : matMul (matMul H W) H = W)
    (hHE : matMul (matMul H E) H = matNeg E)
    (hp : p > 0)
    (hsigma_sign : ∀ j, sigma j = 1 ∨ sigma j = -1)
    (hsigma_per : ∀ j, sigma (j + p) = sigma j)
    (hWrE_zero : matMul (matPow W r) E = matZero)
    (hWrE_min : ∀ a, a < r → matMul (matPow W a) E ≠ matZero)
    (hF : MatSeqBounded (shearF W E sigma)) :
    (∀ t, matMul (gaugeU W E sigma t) (gaugeUinv W E sigma t) = matId ∧
      matMul (gaugeUinv W E sigma t) (gaugeU W E sigma t) = matId) ∧
    (∀ t, gaugeU W E sigma (t + p) = gaugeU W E sigma t) ∧
    MatSeqBounded (gaugeU W E sigma) ∧
    (∀ t, shearB W E sigma t =
      matMul (matMul (gaugeU W E sigma (t + 1)) (shearA W)) (gaugeUinv W E sigma t)) ∧
    (∀ (u : Rat) (t : Nat),
      shearF W (matSmul u E) sigma t = matSmul u (shearF W E sigma t)) := by
  have main := periodic_cancellation_iff hW hE hE_ne hH2 hHW hHE hp hsigma_sign hsigma_per
    hWrE_zero hWrE_min
  have hcond := main.1.1 hF
  have hper : ∀ t, gaugeU W E sigma (t + p) = gaugeU W E sigma t := fun t => by
    unfold gaugeU; rw [main.2.1 hcond t]
  exact ⟨gauge_inverse hcond.1 hcond.2.1 sigma, hper, bounded_of_periodic hp hper,
    gauge_coboundary hcond.1 hcond.2.1 sigma, chord_linear hcond.1 hcond.2.1 sigma⟩

/-! ### Pillar 3 -/

def vecZero : Vec d := fun _ => 0
def vecAdd (v w : Vec d) : Vec d := fun i => v i + w i
def vecSub (v w : Vec d) : Vec d := fun i => v i - w i
def vecNeg (v : Vec d) : Vec d := fun i => -v i
def matVecMul (M : Mat d) (v : Vec d) : Vec d := fun i => finSum d (fun k => M i k * v k)

/-- The affine lift `[[M, v], [0, 1]]`. -/
def affMat (M : Mat d) (v : Vec d) : Mat (d + 1) := fun i j =>
  if hi : i.val < d then
    if hj : j.val < d then M ⟨i.val, hi⟩ ⟨j.val, hj⟩ else v ⟨i.val, hi⟩
  else if j.val < d then 0 else 1

/-- The transport `Phi T = A_{T-1} ... A_0`. -/
def transport (A : Nat → Mat d) : Nat → Mat d
  | 0 => matId
  | t + 1 => matMul (A t) (transport A t)

theorem affMat_cc (M : Mat d) (v : Vec d) (i j : Fin d) :
    affMat M v i.castSucc j.castSucc = M i j := by
  simp [affMat]
theorem affMat_cl (M : Mat d) (v : Vec d) (i : Fin d) :
    affMat M v i.castSucc (Fin.last d) = v i := by
  simp [affMat]
theorem affMat_lc (M : Mat d) (v : Vec d) (j : Fin d) :
    affMat M v (Fin.last d) j.castSucc = 0 := by
  simp [affMat]
theorem affMat_ll (M : Mat d) (v : Vec d) :
    affMat M v (Fin.last d) (Fin.last d) = 1 := by
  simp [affMat]

/-- Affine lifts multiply as affine maps compose. -/
theorem affMat_mul (M N : Mat d) (v w : Vec d) :
    matMul (affMat M v) (affMat N w) = affMat (matMul M N) (vecAdd (matVecMul M w) v) := by
  refine Mat.ext fun i j => ?_
  refine Fin.lastCases ?_ (fun i => ?_) i <;> refine Fin.lastCases ?_ (fun j => ?_) j <;>
    simp only [matMul, finSum, affMat_cc, affMat_cl, affMat_lc, affMat_ll, vecAdd, matVecMul]
  · rw [finSum_congr (g := fun _ => 0) fun k => by grind, finSum_zero]; grind
  · rw [finSum_congr (g := fun _ => 0) fun k => by grind, finSum_zero]; grind
  · grind
  · grind

theorem matVecMul_id (v : Vec d) : matVecMul matId v = v :=
  funext fun i => finSum_ite_left d i v

theorem matVecMul_mul (M N : Mat d) (v : Vec d) :
    matVecMul (matMul M N) v = matVecMul M (matVecMul N v) := by
  funext i
  simp only [matVecMul, matMul]
  rw [finSum_congr fun k => (finSum_mul_right (v k) d (fun l => M i l * N l k)).symm,
    finSum_comm]
  refine finSum_congr fun l => ?_
  rw [← finSum_mul_left]
  exact finSum_congr fun k => by grind

theorem matVecMul_sub (M : Mat d) (v w : Vec d) :
    matVecMul M (vecSub v w) = vecSub (matVecMul M v) (matVecMul M w) := by
  funext i
  have h := finSum_add d (fun k => M i k * v k) (fun k => (-1) * (M i k * w k))
  rw [finSum_mul_left] at h
  simp only [matVecMul, vecSub]
  rw [finSum_congr (g := fun k => M i k * v k + (-1) * (M i k * w k)) fun k => by grind, h]
  grind

theorem matVecMul_neg (M : Mat d) (v : Vec d) :
    matVecMul M (vecNeg v) = vecNeg (matVecMul M v) := by
  funext i
  simp only [matVecMul, vecNeg]
  rw [finSum_congr (g := fun k => (-1) * (M i k * v k)) fun k => by grind, finSum_mul_left]
  grind

/-- The right-hand side of the multiplicative coboundary, computed. -/
theorem affMat_coboundary_eq (M : Mat d) (v w : Vec d) :
    matMul (matMul (affMat matId v) (affMat M vecZero)) (affMat matId (vecNeg w)) =
      affMat M (vecSub v (matVecMul M w)) := by
  rw [affMat_mul, affMat_mul, show matMul matId M = M from one_mul M,
    show matMul M matId = M from mul_one M, matVecMul_id, matVecMul_neg]
  congr 1
  funext i
  simp only [vecAdd, vecNeg, vecZero, vecSub]; grind

theorem affMat_injective {M : Mat d} {v w : Vec d} (h : affMat M v = affMat M w) : v = w :=
  funext fun i => by rw [← affMat_cl M v i, h, affMat_cl]

/-- **Pillar 3, first half.** Additive coboundary iff multiplicative affine coboundary. -/
theorem affine_coboundary_iff (A_seq : Nat → Mat d) (d_seq u_seq : Nat → Vec d) :
    (∀ t, d_seq t = vecSub (u_seq (t + 1)) (matVecMul (A_seq t) (u_seq t))) ↔
      ∀ t, affMat (A_seq t) (d_seq t) =
        matMul (matMul (affMat matId (u_seq (t + 1))) (affMat (A_seq t) vecZero))
          (affMat matId (vecNeg (u_seq t))) := by
  simp only [affMat_coboundary_eq]
  exact ⟨fun h t => by rw [h t], fun h t => affMat_injective (h t)⟩

/-- **Pillar 3, second half.** The additive coboundary is also equivalent to telescoping of
every solution of `e (t + 1) = A_t e_t + d_t`. -/
theorem affine_telescope_iff (A_seq : Nat → Mat d) (d_seq u_seq : Nat → Vec d) :
    (∀ t, d_seq t = vecSub (u_seq (t + 1)) (matVecMul (A_seq t) (u_seq t))) ↔
      ∀ e : Nat → Vec d, (∀ t, e (t + 1) = vecAdd (matVecMul (A_seq t) (e t)) (d_seq t)) →
        ∀ T, e T = vecAdd (u_seq T)
          (matVecMul (transport A_seq T) (vecSub (e 0) (u_seq 0))) := by
  constructor
  · intro h e he T
    induction T with
    | zero =>
      rw [transport, matVecMul_id]; funext i; simp only [vecAdd, vecSub]; grind
    | succ T ih =>
      have h2 : matVecMul (transport A_seq T) (vecSub (e 0) (u_seq 0)) =
          vecSub (e T) (u_seq T) := by
        rw [ih]; funext i; simp only [vecAdd, vecSub]; grind
      rw [he T, h T, transport, matVecMul_mul, h2, matVecMul_sub]
      funext i; simp only [vecAdd, vecSub]; grind
  · intro h t
    let e : Nat → Vec d := fun n =>
      Nat.rec (u_seq 0) (fun k x => vecAdd (matVecMul (A_seq k) x) (d_seq k)) n
    have he : ∀ T, e T = u_seq T := fun T => by
      rw [h e (fun _ => rfl) T, show vecSub (e 0) (u_seq 0) = vecSub (u_seq 0) (u_seq 0) from rfl,
        matVecMul_sub]
      funext i; simp only [vecAdd, vecSub]; grind
    have h1 : e (t + 1) = vecAdd (matVecMul (A_seq t) (e t)) (d_seq t) := rfl
    rw [he t, he (t + 1)] at h1
    rw [h1]; funext i; simp only [vecAdd, vecSub]; grind

/-- **Pillar 3.** The additive form is equivalent to the multiplicative affine coboundary, and
either one telescopes the affine recurrence. -/
theorem affine_block_coboundary (A_seq : Nat → Mat d) (d_seq u_seq : Nat → Vec d) :
    ((∀ t, d_seq t = vecSub (u_seq (t + 1)) (matVecMul (A_seq t) (u_seq t))) ↔
      ∀ t, affMat (A_seq t) (d_seq t) =
        matMul (matMul (affMat matId (u_seq (t + 1))) (affMat (A_seq t) vecZero))
          (affMat matId (vecNeg (u_seq t)))) ∧
    ((∀ t, d_seq t = vecSub (u_seq (t + 1)) (matVecMul (A_seq t) (u_seq t))) →
      ∀ e : Nat → Vec d, (∀ t, e (t + 1) = vecAdd (matVecMul (A_seq t) (e t)) (d_seq t)) →
        ∀ T, e T = vecAdd (u_seq T)
          (matVecMul (transport A_seq T) (vecSub (e 0) (u_seq 0)))) :=
  ⟨affine_coboundary_iff A_seq d_seq u_seq, (affine_telescope_iff A_seq d_seq u_seq).1⟩

end X1Coboundary
