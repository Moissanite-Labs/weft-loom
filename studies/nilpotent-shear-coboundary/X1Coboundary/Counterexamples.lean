/-
Pillar 4: three sharpness counterexamples and the rounded Walsh-shear witness with `r = 2`.
All matrices are explicit and exact; finite checks use kernel evaluation of `Rat` arithmetic.
-/
import X1Coboundary.Coboundary

namespace X1Coboundary

/-- Matrix from a list of rows (missing entries are zero). -/
def ofRows {d : Nat} (rows : List (List Rat)) : Mat d := fun i j =>
  (rows.getD i.val []).getD j.val 0

/-- The alternating schedule `(+1, -1)`. -/
def altSign (t : Nat) : Rat := if t % 2 = 0 then 1 else -1

/-- The Thue-Morse block `(+1, -1, -1, +1)`, repeated with period 4. -/
def tmSign (t : Nat) : Rat := if t % 4 = 0 ∨ t % 4 = 3 then 1 else -1

theorem altSign_sign (j : Nat) : altSign j = 1 ∨ altSign j = -1 := by
  unfold altSign; split <;> simp
theorem altSign_period (j : Nat) : altSign (j + 2) = altSign j := by
  unfold altSign; rw [show (j + 2) % 2 = j % 2 by omega]
theorem altSign_even (k : Nat) : altSign (2 * k) = 1 := by
  unfold altSign; rw [show 2 * k % 2 = 0 by omega]; rfl
theorem altSign_odd (k : Nat) : altSign (2 * k + 1) = -1 := by
  unfold altSign; rw [show (2 * k + 1) % 2 = 1 by omega]; rfl
theorem tmSign_sign (j : Nat) : tmSign j = 1 ∨ tmSign j = -1 := by
  unfold tmSign; split <;> simp
theorem tmSign_period (j : Nat) : tmSign (j + 4) = tmSign j := by
  unfold tmSign; rw [show (j + 4) % 4 = j % 4 by omega]

variable {d : Nat}

theorem bounded_of_tail {F : Nat → Mat d} (h : MatSeqBounded (fun t => F (t + 1))) :
    MatSeqBounded F := by
  obtain ⟨B, hB⟩ := h
  obtain ⟨C, hC⟩ := mat_bound (F 0)
  refine ⟨if B ≤ C then C else B, fun t i j => ?_⟩
  cases t with
  | zero => have := hC i j; grind
  | succ t => have h : ratAbs (F (t + 1) i j) ≤ B := hB t i j; grind

/-- Linear growth along `t = 2 k` in some nonzero direction rules out boundedness. -/
theorem not_bounded_of_linear {F : Nat → Mat d} {X : Mat d} (c : Rat) (hc : c ≠ 0)
    (h : ∀ k, F (2 * k) = matSmul (c * (k : Rat)) X) (i j : Fin d) (hX : X i j ≠ 0) :
    ¬ MatSeqBounded F := fun ⟨B, hB⟩ => by
  have h0 : c * X i j = 0 := linear_bounded (a := 0) (B := B) fun k => by
    have h1 := hB (2 * k) i j
    rw [h k] at h1
    have e : (0 : Rat) + k * (c * X i j) = matSmul (c * (k : Rat)) X i j := by
      show _ = c * (k : Rat) * X i j; grind
    rw [e]; exact h1
  rcases Rat.mul_eq_zero.1 h0 with h | h
  · exact hc h
  · exact hX h

/-! ### 1. Dropping the involution -/

def cex1W : Mat 3 := ofRows [[0, 0, 0], [0, 0, 0], [0, 1, 0]]
def cex1E : Mat 3 := ofRows [[0, 0, 0], [1, 0, 0], [0, 1, 0]]

/-- Without the involution `H`, the defect can be periodic and bounded with `E^2 ≠ 0`.
The main theorem then shows that no admissible `H` exists for this pair. -/
theorem cex_drop_involution :
    matPow cex1W 2 = matZero ∧ matPow cex1E 3 = matZero ∧
    matMul cex1E cex1W = matZero ∧ matMul cex1E cex1E ≠ matZero ∧
    (∀ t, shearF cex1W cex1E altSign (t + 2) = shearF cex1W cex1E altSign t) ∧
    MatSeqBounded (shearF cex1W cex1E altSign) ∧
    ¬ ∃ H : Mat 3, matMul H H = matId ∧ matMul (matMul H cex1W) H = cex1W ∧
      matMul (matMul H cex1E) H = matNeg cex1E := by
  have hW : matPow cex1W 2 = matZero := by decide +kernel
  have hE : matPow cex1E 3 = matZero := by decide +kernel
  have hEW : matMul cex1E cex1W = matZero := by decide +kernel
  have hEE : matMul cex1E cex1E ≠ matZero := by decide +kernel
  have hper := shearF_periodic (W := cex1W) (E := cex1E) (sigma := altSign) (p := 2) hEW
    altSign_period (by decide +kernel)
  have hb := bounded_of_periodic (F := shearF cex1W cex1E altSign) (p := 2) (by omega) hper
  refine ⟨hW, hE, hEW, hEE, hper, hb, fun ⟨H, h1, h2, h3⟩ => hEE ?_⟩
  exact (necessity (r := 2) ⟨2, hW⟩ ⟨3, hE⟩ (by decide +kernel) h1 h2 h3 (p := 2) (by omega)
    altSign_sign altSign_period (by decide +kernel) (by decide +kernel) hb).2.1

/-! ### 2. Dropping nilpotence of `E` -/

def cex2E : Mat 2 := ofRows [[0, 1], [1, 0]]
def cex2H : Mat 2 := ofRows [[1, 0], [0, -1]]

theorem cex2_const : ∀ t, shearF matZero cex2E altSign (t + 1 + 1) = matNeg matId := by
  have hP : ∀ t, shearP matZero cex2E altSign (t + 1 + 1) = 0 := fun t => by
    induction t with
    | zero => decide +kernel
    | succ t ih => rw [shearP_succ, ih, mul_zero]
  have hA : shearA (matZero : Mat 2) = 1 := add_zero 1
  intro t
  rw [shearF_eq, hP, hA, one_pow]
  show (0 : Mat 2) - 1 = -1
  mat_lin

/-- Without nilpotence of `E`, every other hypothesis holds and the defect is bounded, yet
`E^2 ≠ 0` and `F` is not periodic. -/
theorem cex_drop_nilpotent_E :
    matMul cex2H cex2H = matId ∧ matMul (matMul cex2H matZero) cex2H = matZero ∧
    matMul (matMul cex2H cex2E) cex2H = matNeg cex2E ∧ matMul cex2E cex2E ≠ matZero ∧
    MatSeqBounded (shearF matZero cex2E altSign) ∧
    (¬ ∀ t, shearF matZero cex2E altSign (t + 2) = shearF matZero cex2E altSign t) ∧
    ¬ IsNilpotent cex2E := by
  have h1 : matMul cex2H cex2H = matId := by decide +kernel
  have h2 : matMul (matMul cex2H matZero) cex2H = matZero := by decide +kernel
  have h3 : matMul (matMul cex2H cex2E) cex2H = matNeg cex2E := by decide +kernel
  have h4 : matMul cex2E cex2E ≠ matZero := by decide +kernel
  have hb : MatSeqBounded (shearF matZero cex2E altSign) := by
    refine bounded_of_tail (bounded_of_tail ?_)
    rw [show (fun t => shearF matZero cex2E altSign (t + 1 + 1)) = fun _ => matNeg matId from
      funext cex2_const]
    exact bounded_const _
  refine ⟨h1, h2, h3, h4, hb, fun h => absurd (h 0) (by decide +kernel), fun hE => h4 ?_⟩
  exact (necessity (r := 1) ⟨1, by decide +kernel⟩ hE (by decide +kernel) h1 h2 h3 (p := 2)
    (by omega) altSign_sign altSign_period (by decide +kernel) (by decide +kernel) hb).2.1

/-! ### 3. Additive cancellation does not imply multiplicative cancellation -/

def cex3E : Mat 3 := ofRows [[0, 0, 0], [1, 0, 0], [0, 1, 0]]
def cex3H : Mat 3 := ofRows [[1, 0, 0], [0, -1, 0], [0, 0, 1]]

theorem cex3_product : ∀ k : Nat, shearP matZero cex3E altSign (2 * k) =
    matSub matId (matSmul (k : Rat) (matMul cex3E cex3E))
  | 0 => by
      show (1 : Mat 3) = 1 - (0 : Rat) • (cex3E * cex3E)
      mat_lin
  | k + 1 => by
      have hstep : (shearA matZero + altSign (2 * k + 1) • cex3E) *
          (shearA matZero + altSign (2 * k) • cex3E) = 1 - cex3E * cex3E := by
        rw [altSign_even, altSign_odd]; decide +kernel
      have h4 : cex3E * cex3E * (cex3E * cex3E) = 0 := by decide +kernel
      rw [show 2 * (k + 1) = 2 * k + 1 + 1 by omega, shearP_succ, shearP_succ, ← mul_assoc,
        hstep, cex3_product k]
      show (1 - cex3E * cex3E) * (1 - (k : Rat) • (cex3E * cex3E)) =
        1 - ((k + 1 : Nat) : Rat) • (cex3E * cex3E)
      rw [mul_sub, mul_one, sub_mul, one_mul, mul_smul, h4, smul_zero, Rat.natCast_add]
      mat_lin

/-- With `W = 0`, `E^3 = 0`, `E^2 ≠ 0` and an admissible involution, the first-order additive
sum resets to zero at every even time, while `P (2 k) = I - k E^2` grows without bound. -/
theorem cex_additive_vs_multiplicative :
    matPow cex3E 3 = matZero ∧ matMul cex3E cex3E ≠ matZero ∧
    (matMul cex3H cex3H = matId ∧ matMul (matMul cex3H cex3E) cex3H = matNeg cex3E) ∧
    (∀ k, matMul (matSum (2 * k) (fun j => matSmul (altSign j)
      (matPow (shearA matZero) (2 * k - 1 - j)))) cex3E = matZero) ∧
    (∀ k : Nat, shearP matZero cex3E altSign (2 * k) =
      matSub matId (matSmul (k : Rat) (matMul cex3E cex3E))) ∧
    ¬ MatSeqBounded (shearF matZero cex3E altSign) := by
  have hA : shearA (matZero : Mat 3) = 1 := add_zero 1
  refine ⟨by decide +kernel, by decide +kernel, by decide +kernel, fun k => ?_, cex3_product, ?_⟩
  · rw [← polyEvalMat_fPoly, hA]
    have : polyEvalMat (fPoly altSign (2 * k)) (1 : Mat 3) = 0 := by
      induction k with
      | zero => rfl
      | succ k ih =>
        rw [show 2 * (k + 1) = 2 * k + 1 + 1 by omega, fPoly, fPoly, peval_cons, peval_cons, ih,
          altSign_even, altSign_odd, mul_zero, add_zero, one_mul]
        mat_lin
    rw [this]; exact zero_mul _
  · refine not_bounded_of_linear (X := matMul cex3E cex3E) (-1) (by decide +kernel)
      (fun k => ?_) 2 0 (by decide +kernel)
    rw [shearF_eq, cex3_product, hA, one_pow]
    show 1 - (k : Rat) • (cex3E * cex3E) - 1 = (-1 * (k : Rat)) • (cex3E * cex3E)
    mat_lin

/-! ### 4. The rounded Walsh shear, `r = 2` -/

def walshM (i : Nat) : Rat := [-1, 1, 1, 1].getD i 0
def walshU (i : Nat) : Rat := [1 / 4, -1 / 4, 3 / 4, -1 / 4].getD i 0
def walshV (i : Nat) : Rat := [1, 1, 0, 0].getD i 0

/-- `[[u v^T, 0], [m^T, 0]]`. -/
def walshW : Mat 5 := fun i j =>
  if i.val < 4 then walshU i.val * walshV j.val else walshM j.val

/-- `(I - m m^T / 2) ⊕ (-1)`. -/
def walshH : Mat 5 := fun i j =>
  if i.val < 4 ∧ j.val < 4 then
    (if i = j then 1 else 0) - walshM i.val * walshM j.val / 2
  else if i = j then -1 else 0

/-- Entrywise rounding to the nearest integer, `Q x = floor (x + 1/2)`. -/
def roundMat (M : Mat d) : Mat d := fun i j => (((M i j + 1 / 2).floor : Int) : Rat)

/-- The exact rounding defect `Q(W) - W`. -/
def walshE : Mat 5 := matSub (roundMat walshW) walshW

/-- `(m v^T / 4) ⊕ 0`. -/
def walshDefect : Mat 5 := fun i j =>
  if i.val < 4 ∧ j.val < 4 then walshM i.val * walshV j.val / 4 else 0

/-- The rounding defect is `(m v^T / 4) ⊕ 0`. -/
theorem walshE_eq : walshE = walshDefect := by decide +kernel

theorem walsh_alt_growth : ∀ k : Nat, shearF walshW walshE altSign (2 * k) =
    matSmul (k : Rat) (matMul walshW walshE)
  | 0 => by
      rw [show shearF walshW walshE altSign (2 * 0) = 0 by decide +kernel]
      exact (zero_smul (walshW * walshE)).symm
  | k + 1 => by
      have hEW : walshE * walshW = 0 := by decide +kernel
      have hEE : walshE * walshE = 0 := by decide +kernel
      have hWWE : walshW * (walshW * walshE) = 0 := by decide +kernel
      have hEWE : walshE * (walshW * walshE) = 0 := by rw [← mul_assoc, hEW, zero_mul]
      rw [show 2 * (k + 1) = 2 * k + 1 + 1 by omega, shearF_succ, shearF_succ,
        walsh_alt_growth k, mul_shearA_pow hEW, mul_shearA_pow hEW, altSign_even, altSign_odd,
        shearB_eq, shearB_eq, altSign_even, altSign_odd, shearA_eq]
      show (1 + walshW + (-1 : Rat) • walshE) * ((1 + walshW + (1 : Rat) • walshE) *
        ((k : Rat) • (walshW * walshE)) + (1 : Rat) • walshE) + (-1 : Rat) • walshE =
        ((k + 1 : Nat) : Rat) • (walshW * walshE)
      simp only [mul_add, add_mul, mul_smul, smul_mul, one_mul, hWWE, hEWE, hEE, smul_zero,
        add_zero, Rat.natCast_add]
      mat_lin

/-- The rounded Walsh shear: every hypothesis of the main theorem holds with `r = 2`; the
Thue-Morse block cancels, the alternating block grows linearly along `W E`. -/
theorem witness_walsh_r2 :
    matPow walshW 3 = matZero ∧ matMul walshE walshE = matZero ∧
    matMul walshE walshW = matZero ∧ matMul walshW walshE ≠ matZero ∧
    matMul (matPow walshW 2) walshE = matZero ∧
    matMul walshH walshH = matId ∧ matMul (matMul walshH walshW) walshH = walshW ∧
    matMul (matMul walshH walshE) walshH = matNeg walshE ∧
    (∀ t, shearF walshW walshE tmSign (t + 4) = shearF walshW walshE tmSign t) ∧
    MatSeqBounded (shearF walshW walshE tmSign) ∧
    (∀ k : Nat, shearF walshW walshE altSign (2 * k) =
      matSmul (k : Rat) (matMul walshW walshE)) ∧
    ¬ MatSeqBounded (shearF walshW walshE altSign) := by
  have hEW : matMul walshE walshW = matZero := by decide +kernel
  have hper := shearF_periodic (W := walshW) (E := walshE) (sigma := tmSign) (p := 4) hEW
    tmSign_period (by decide +kernel)
  refine ⟨by decide +kernel, by decide +kernel, hEW, by decide +kernel, by decide +kernel,
    by decide +kernel, by decide +kernel, by decide +kernel, hper,
    bounded_of_periodic (F := shearF walshW walshE tmSign) (p := 4) (by omega) hper,
    walsh_alt_growth, ?_⟩
  refine not_bounded_of_linear (X := matMul walshW walshE) 1 (by decide +kernel)
    (fun k => ?_) 4 0 (by decide +kernel)
  rw [walsh_alt_growth, Rat.one_mul]

/-- The main theorem applied to the Walsh shear: for any periodic sign schedule, boundedness
is exactly divisibility of the period polynomial by `(z - 1)^2`. In particular its hypotheses
are jointly satisfiable. -/
theorem walsh_bounded_iff {sigma : Nat → Rat} {p : Nat} (hp : p > 0)
    (hs : ∀ j, sigma j = 1 ∨ sigma j = -1) (hper : ∀ j, sigma (j + p) = sigma j) :
    MatSeqBounded (shearF walshW walshE sigma) ↔
      PolyDivByXMinusOnePow (fPoly sigma p) 2 := by
  have hw := witness_walsh_r2
  have h := (periodic_cancellation_iff (W := walshW) (E := walshE) (H := walshH) (r := 2)
    ⟨3, hw.1⟩ ⟨2, by decide +kernel⟩ (by decide +kernel) hw.2.2.2.2.2.1 hw.2.2.2.2.2.2.1
    hw.2.2.2.2.2.2.2.1 hp hs hper hw.2.2.2.2.1 (by decide +kernel)).1
  exact ⟨fun hb => (h.1 hb).2.2, fun hd => h.2 ⟨hw.2.2.1, hw.2.1, hd⟩⟩

end X1Coboundary
