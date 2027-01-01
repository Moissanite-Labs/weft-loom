/-
Polynomials over `Rat` as coefficient lists (lowest degree first), the Taylor
shift `f(z) ↦ f(1 + u)`, divisibility by `(z - 1)^r`, evaluation at matrices,
and the coefficient-vanishing lemma for nilpotent arguments.
-/
import X1Coboundary.Matrix

namespace X1Coboundary

variable {d : Nat}

/-- Coefficient of degree `k`; zero past the end of the list. -/
def polyCoeff : List Rat → Nat → Rat
  | [], _ => 0
  | c :: _, 0 => c
  | _ :: cs, k + 1 => polyCoeff cs k

/-- Equality of polynomials: equality of all coefficients. -/
def polyEquiv (f g : List Rat) : Prop := ∀ k, polyCoeff f k = polyCoeff g k

def polyAdd : List Rat → List Rat → List Rat
  | [], g => g
  | f, [] => f
  | a :: f, b :: g => (a + b) :: polyAdd f g

def polySmul (c : Rat) (f : List Rat) : List Rat := f.map (c * ·)

def polyMul : List Rat → List Rat → List Rat
  | [], _ => []
  | c :: f, g => polyAdd (polySmul c g) (0 :: polyMul f g)

/-- `(z - 1)^r`. -/
def xMinusOnePow : Nat → List Rat
  | 0 => [1]
  | r + 1 => polyMul [-1, 1] (xMinusOnePow r)

/-- `(z - 1)^r` divides `f`. -/
def PolyDivByXMinusOnePow (f : List Rat) (r : Nat) : Prop :=
  ∃ q : List Rat, polyEquiv f (polyMul (xMinusOnePow r) q)

/-- Taylor shift: the coefficients of `f(1 + u)` in `u`, by Horner's rule. -/
def polyShift : List Rat → List Rat
  | [] => []
  | c :: f => polyAdd [c] (polyMul [1, 1] (polyShift f))

/-- Horner evaluation at a square matrix. -/
def polyEvalMat : List Rat → Mat d → Mat d
  | [], _ => matZero
  | c :: f, M => matAdd (matSmul c matId) (matMul M (polyEvalMat f M))

/-- The period sign polynomial `sum_{j < p} sigma j * z^(p - 1 - j)`. -/
def fPoly (sigma : Nat → Rat) : Nat → List Rat
  | 0 => []
  | p + 1 => sigma p :: fPoly sigma p

/-! ### Coefficients -/

theorem polyCoeff_add : ∀ (f g : List Rat) (k : Nat),
    polyCoeff (polyAdd f g) k = polyCoeff f k + polyCoeff g k
  | [], g, k => by simp only [polyAdd, polyCoeff]; grind
  | a :: f, [], k => by simp only [polyAdd, polyCoeff]; grind
  | a :: f, b :: g, 0 => rfl
  | a :: f, b :: g, k + 1 => polyCoeff_add f g k

theorem polyCoeff_smul (c : Rat) : ∀ (f : List Rat) (k : Nat),
    polyCoeff (polySmul c f) k = c * polyCoeff f k
  | [], k => by simp only [polySmul, List.map, polyCoeff]; grind
  | a :: f, 0 => rfl
  | a :: f, k + 1 => polyCoeff_smul c f k

theorem polyCoeff_linear_zero (a b : Rat) (f : List Rat) :
    polyCoeff (polyMul [a, b] f) 0 = a * polyCoeff f 0 := by
  simp only [polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff]; grind

theorem polyCoeff_linear_succ (a b : Rat) (f : List Rat) (k : Nat) :
    polyCoeff (polyMul [a, b] f) (k + 1) = a * polyCoeff f (k + 1) + b * polyCoeff f k := by
  cases k <;> simp only [polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff] <;> grind

theorem polyCoeff_shift_zero (c : Rat) (f : List Rat) :
    polyCoeff (polyShift (c :: f)) 0 = c + polyCoeff (polyShift f) 0 := by
  simp only [polyShift, polyCoeff_add, polyCoeff_linear_zero, polyCoeff]; grind

theorem polyCoeff_shift_succ (c : Rat) (f : List Rat) (k : Nat) :
    polyCoeff (polyShift (c :: f)) (k + 1) =
      polyCoeff (polyShift f) (k + 1) + polyCoeff (polyShift f) k := by
  simp only [polyShift, polyCoeff_add, polyCoeff_linear_succ, polyCoeff]; grind

theorem polyCoeff_one_mul (f : List Rat) (k : Nat) :
    polyCoeff (polyMul [1] f) k = polyCoeff f k := by
  cases k <;> simp only [polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff] <;> grind

theorem polyCoeff_add_mul : ∀ (f g h : List Rat) (k : Nat),
    polyCoeff (polyMul (polyAdd f g) h) k =
      polyCoeff (polyMul f h) k + polyCoeff (polyMul g h) k
  | [], g, h, k => by simp only [polyAdd, polyMul, polyCoeff]; grind
  | a :: f, [], h, k => by simp only [polyAdd, polyMul, polyCoeff]; grind
  | a :: f, b :: g, h, 0 => by
      simp only [polyAdd, polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff]; grind
  | a :: f, b :: g, h, k + 1 => by
      simp only [polyAdd, polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff,
        polyCoeff_add_mul f g h k]
      grind

theorem polyCoeff_smul_mul (c : Rat) : ∀ (f h : List Rat) (k : Nat),
    polyCoeff (polyMul (polySmul c f) h) k = c * polyCoeff (polyMul f h) k
  | [], h, k => by simp only [polySmul, List.map, polyMul, polyCoeff]; grind
  | a :: f, h, 0 => by
      simp only [polySmul, List.map, polyMul, polyCoeff_add, polyCoeff]
      rw [← polySmul, ← polySmul, polyCoeff_smul, polyCoeff_smul]; grind
  | a :: f, h, k + 1 => by
      have ih := polyCoeff_smul_mul c f h k
      have e : polySmul c (a :: f) = (c * a) :: polySmul c f := rfl
      simp only [e, polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff, ih]; grind

/-- `((z - 1) A) q = (z - 1) (A q)` coefficientwise. -/
theorem polyMul_xsub_assoc (A q : List Rat) :
    polyEquiv (polyMul (polyMul [-1, 1] A) q) (polyMul [-1, 1] (polyMul A q)) := by
  intro k
  have e : polyMul [-1, 1] A = polyAdd (polySmul (-1) A) (0 :: polyMul [1] A) := rfl
  have e1 : polyMul [1] A = polyAdd (polySmul 1 A) [0] := rfl
  have z : ∀ k, polyCoeff (polyMul [0] q) k = 0 := fun k => by
    cases k <;> simp only [polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff] <;> grind
  rw [e, polyCoeff_add_mul, polyCoeff_smul_mul]
  cases k with
  | zero =>
    rw [polyCoeff_linear_zero]
    simp only [polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff]; grind
  | succ k =>
    rw [polyCoeff_linear_succ, polyMul, polyCoeff_add, polyCoeff_smul, polyCoeff, e1,
      polyCoeff_add_mul, polyCoeff_smul_mul, z]
    grind

/-! ### The shift respects equality and turns `z - 1` into `u` -/

theorem polyShift_of_zero : ∀ (f : List Rat), (∀ k, polyCoeff f k = 0) →
    ∀ k, polyCoeff (polyShift f) k = 0
  | [], _, _ => rfl
  | c :: f, h, k => by
      have hc : c = 0 := h 0
      have ih := polyShift_of_zero f fun k => h (k + 1)
      cases k with
      | zero => rw [polyCoeff_shift_zero, ih, hc]; grind
      | succ k => rw [polyCoeff_shift_succ, ih, ih]; grind

theorem polyShift_congr : ∀ {f g : List Rat}, polyEquiv f g →
    polyEquiv (polyShift f) (polyShift g)
  | [], g, h, k => (polyShift_of_zero g (fun k => (h k).symm) k).symm
  | c :: f, [], h, k => polyShift_of_zero (c :: f) h k
  | a :: f, b :: g, h, k => by
      have h0 : a = b := h 0
      have ih := polyShift_congr (f := f) (g := g) fun k => h (k + 1)
      cases k with
      | zero => rw [polyCoeff_shift_zero, polyCoeff_shift_zero, ih 0, h0]
      | succ k => rw [polyCoeff_shift_succ, polyCoeff_shift_succ, ih k, ih (k + 1)]

theorem polyShift_add : ∀ (f g : List Rat) (k : Nat),
    polyCoeff (polyShift (polyAdd f g)) k =
      polyCoeff (polyShift f) k + polyCoeff (polyShift g) k
  | [], g, k => by simp only [polyAdd, polyShift, polyCoeff]; grind
  | a :: f, [], k => by simp only [polyAdd, polyShift, polyCoeff]; grind
  | a :: f, b :: g, 0 => by
      rw [polyAdd]
      simp only [polyCoeff_shift_zero, polyShift_add f g]; grind
  | a :: f, b :: g, k + 1 => by
      rw [polyAdd]
      simp only [polyCoeff_shift_succ, polyShift_add f g]; grind

theorem polyShift_smul (c : Rat) : ∀ (f : List Rat) (k : Nat),
    polyCoeff (polyShift (polySmul c f)) k = c * polyCoeff (polyShift f) k
  | [], k => by simp only [polySmul, List.map, polyShift, polyCoeff]; grind
  | a :: f, k => by
      have e : polySmul c (a :: f) = (c * a) :: polySmul c f := rfl
      rw [e]
      cases k with
      | zero => rw [polyCoeff_shift_zero, polyCoeff_shift_zero, polyShift_smul c f]; grind
      | succ k =>
        rw [polyCoeff_shift_succ, polyCoeff_shift_succ, polyShift_smul c f,
          polyShift_smul c f]
        grind

/-- `f(z) = (z - 1) q(z)` becomes `f(1 + u) = u q(1 + u)`. -/
theorem polyShift_xsub (q : List Rat) :
    polyEquiv (polyShift (polyMul [-1, 1] q)) (0 :: polyShift q) := by
  intro k
  have e : polyMul [-1, 1] q = polyAdd (polySmul (-1) q) (0 :: polyMul [1] q) := rfl
  have h1 := polyShift_congr (f := polyMul [1] q) (g := q) (polyCoeff_one_mul q)
  rw [e, polyShift_add, polyShift_smul]
  cases k with
  | zero => rw [polyCoeff_shift_zero, h1 0, polyCoeff]; grind
  | succ k => rw [polyCoeff_shift_succ, h1 k, h1 (k + 1), polyCoeff]; grind

/-- Synthetic division by `z - 1`. -/
def synthDiv : List Rat → List Rat
  | [] => []
  | _ :: f => polyCoeff (polyShift f) 0 :: synthDiv f

theorem synthDiv_spec : ∀ (f : List Rat) (k : Nat),
    polyCoeff f k = polyCoeff (polyMul [-1, 1] (synthDiv f)) k +
      (if k = 0 then polyCoeff (polyShift f) 0 else 0)
  | [], k => by
      cases k <;> simp only [synthDiv, polyShift, polyCoeff_linear_zero,
        polyCoeff_linear_succ, polyCoeff] <;> grind
  | c :: f, 0 => by
      rw [polyCoeff_linear_zero, polyCoeff_shift_zero]
      simp only [synthDiv, polyCoeff]; grind
  | c :: f, 1 => by
      have ih := synthDiv_spec f 0
      rw [polyCoeff_linear_zero] at ih
      rw [polyCoeff_linear_succ]
      simp only [synthDiv, polyCoeff]; grind
  | c :: f, k + 2 => by
      have ih := synthDiv_spec f (k + 1)
      rw [polyCoeff_linear_succ] at ih
      rw [polyCoeff_linear_succ]
      simp only [synthDiv, polyCoeff]; grind

/-- Divisibility by `(z - 1)^r` is vanishing of the first `r` shifted coefficients. -/
theorem polyDiv_iff_shift : ∀ (r : Nat) (f : List Rat),
    PolyDivByXMinusOnePow f r ↔ ∀ k, k < r → polyCoeff (polyShift f) k = 0
  | 0, f => ⟨fun _ _ h => absurd h (by omega),
      fun _ => ⟨f, fun k => (polyCoeff_one_mul f k).symm⟩⟩
  | r + 1, f => by
      constructor
      · rintro ⟨q, hq⟩ k hk
        have h1 : polyEquiv f (polyMul [-1, 1] (polyMul (xMinusOnePow r) q)) := fun k =>
          (hq k).trans (polyMul_xsub_assoc (xMinusOnePow r) q k)
        rw [polyShift_congr h1 k, polyShift_xsub]
        cases k with
        | zero => rfl
        | succ k =>
          exact (polyDiv_iff_shift r (polyMul (xMinusOnePow r) q)).1 ⟨q, fun _ => rfl⟩ k
            (by omega)
      · intro h
        have h1 : polyEquiv f (polyMul [-1, 1] (synthDiv f)) := fun k => by
          rw [synthDiv_spec f k, h 0 (by omega)]; grind
        obtain ⟨q, hq⟩ := (polyDiv_iff_shift r (synthDiv f)).2 fun k hk => by
          have := h (k + 1) (by omega)
          rwa [polyShift_congr h1, polyShift_xsub] at this
        refine ⟨q, fun k => (h1 k).trans ?_⟩
        refine Eq.trans ?_ (polyMul_xsub_assoc (xMinusOnePow r) q k).symm
        cases k with
        | zero => rw [polyCoeff_linear_zero, polyCoeff_linear_zero, hq 0]
        | succ k => rw [polyCoeff_linear_succ, polyCoeff_linear_succ, hq k, hq (k + 1)]

/-! ### Evaluation at matrices -/

theorem peval_nil (M : Mat d) : polyEvalMat [] M = 0 := rfl
theorem peval_cons (c : Rat) (f : List Rat) (M : Mat d) :
    polyEvalMat (c :: f) M = c • (1 : Mat d) + M * polyEvalMat f M := rfl

theorem peval_add (M : Mat d) : ∀ f g : List Rat,
    polyEvalMat (polyAdd f g) M = polyEvalMat f M + polyEvalMat g M
  | [], g => by rw [polyAdd, peval_nil, zero_add]
  | a :: f, [] => by rw [polyAdd, peval_nil, add_zero]; exact fun h => by cases h
  | a :: f, b :: g => by
      rw [polyAdd, peval_cons, peval_cons, peval_cons, peval_add M f g, mul_add]; mat_lin

theorem peval_smul (c : Rat) (M : Mat d) : ∀ f : List Rat,
    polyEvalMat (polySmul c f) M = c • polyEvalMat f M
  | [] => (smul_zero c).symm
  | a :: f => by
      rw [show polySmul c (a :: f) = (c * a) :: polySmul c f from rfl, peval_cons,
        peval_cons, peval_smul c M f, mul_smul]
      mat_lin

theorem peval_mul (M : Mat d) (g : List Rat) : ∀ f : List Rat,
    polyEvalMat (polyMul f g) M = polyEvalMat f M * polyEvalMat g M
  | [] => (zero_mul _).symm
  | a :: f => by
      rw [polyMul, peval_add, peval_smul, peval_cons, peval_cons, peval_mul M g f, add_mul,
        smul_mul, one_mul, mul_assoc]
      mat_lin

theorem peval_const (c : Rat) (M : Mat d) : polyEvalMat [c] M = c • (1 : Mat d) := by
  rw [peval_cons, peval_nil, mul_zero, add_zero]

theorem peval_one_add (M : Mat d) : polyEvalMat [1, 1] M = 1 + M := by
  rw [peval_cons, peval_const, mul_smul, mul_one, one_smul, one_smul]

/-- `f(1 + u)` evaluated at `W` is `f` evaluated at `I + W`. -/
theorem polyEvalMat_shift (W : Mat d) : ∀ f : List Rat,
    polyEvalMat (polyShift f) W = polyEvalMat f (matAdd matId W)
  | [] => rfl
  | c :: f => by
      rw [polyShift, peval_add, peval_mul, peval_const, peval_one_add, polyEvalMat_shift W f]
      rfl

theorem peval_commute {H M : Mat d} (h : H * M = M * H) : ∀ f : List Rat,
    H * polyEvalMat f M = polyEvalMat f M * H
  | [] => by rw [peval_nil, mul_zero, zero_mul]
  | c :: f => by
      rw [peval_cons, mul_add, add_mul, mul_smul, smul_mul, mul_one, one_mul, ← mul_assoc, h,
        mul_assoc, peval_commute h f, mul_assoc]

/-- If `E W = 0` then `E g(W) = g(0) E`. -/
theorem mul_peval_of_mul_eq_zero {E W : Mat d} (h : E * W = 0) (g : List Rat) :
    E * polyEvalMat g W = polyCoeff g 0 • E := by
  cases g with
  | nil => rw [peval_nil, mul_zero, polyCoeff, zero_smul]
  | cons c g =>
    rw [peval_cons, mul_add, mul_smul, mul_one, ← mul_assoc, h, zero_mul, add_zero, polyCoeff]

/-! ### Coefficient vanishing for nilpotent arguments -/

/-- `c I + W S` with `c ≠ 0`, `W` nilpotent and `S` commuting with `W` kills only zero. -/
theorem nilScalar {W S X : Mat d} {c : Rat} (hW : IsNilpotent W) (hc : c ≠ 0)
    (hS : W * S = S * W) (h : c • X + W * S * X = 0) : X = 0 := by
  obtain ⟨N, hN⟩ := hW
  have hX : X = (-c⁻¹) • (S * (W * X)) := by
    rw [← mul_assoc, ← hS]
    refine Mat.ext fun i j => ?_
    have := congrFun (congrFun h i) j
    simp only [add_apply, smul_apply, zero_apply] at this ⊢
    grind
  have down : ∀ n : Nat, W ^ n * X = 0 → X = 0 := by
    intro n
    induction n with
    | zero => intro h; rwa [pow_zero, one_mul] at h
    | succ n ih =>
      intro h
      apply ih
      rw [hX, mul_smul, ← mul_assoc, ← commute_pow hS.symm n, mul_assoc, ← mul_assoc (W ^ n),
        ← pow_succ, h, mul_zero, smul_zero]
  exact down N (by rw [show W ^ N = 0 from hN, zero_mul])

/-- If `g(W) X = 0` and `W^a X ≠ 0` for `a < r`, the first `r` coefficients of `g` vanish. -/
theorem coeff_eq_zero_of_peval_mul {W : Mat d} (hW : IsNilpotent W) :
    ∀ (g : List Rat) (X : Mat d) (r : Nat), polyEvalMat g W * X = 0 →
      (∀ a, a < r → W ^ a * X ≠ 0) → ∀ k, k < r → polyCoeff g k = 0
  | [], _, _, _, _, _, _ => rfl
  | c :: g, X, r, h, hr, k, hk => by
      have hcomm := peval_commute (H := W) (M := W) rfl g
      rw [peval_cons, add_mul, smul_mul, one_mul] at h
      have hc : c = 0 := Classical.byContradiction fun hc =>
        hr 0 (by omega) (by rw [pow_zero, one_mul]; exact nilScalar hW hc hcomm h)
      cases k with
      | zero => exact hc
      | succ k =>
        rw [hc, zero_smul, zero_add, hcomm, mul_assoc] at h
        refine coeff_eq_zero_of_peval_mul hW g (W * X) (r - 1) h (fun a ha => ?_) k (by omega)
        rw [← mul_assoc, ← pow_succ]
        exact hr (a + 1) (by omega)

/-- Converse direction: vanishing low coefficients and `W^r X = 0` give `g(W) X = 0`. -/
theorem peval_mul_eq_zero {W : Mat d} : ∀ (g : List Rat) (X : Mat d) (r : Nat),
    (∀ k, k < r → polyCoeff g k = 0) → W ^ r * X = 0 → polyEvalMat g W * X = 0
  | [], X, _, _, _ => zero_mul X
  | c :: g, X, 0, _, h => by
      rw [pow_zero, one_mul] at h; rw [h, mul_zero]
  | c :: g, X, r + 1, hg, h => by
      have hc : c = 0 := hg 0 (by omega)
      rw [peval_cons, hc, zero_smul, zero_add, peval_commute (H := W) (M := W) rfl g, mul_assoc]
      refine peval_mul_eq_zero g (W * X) r (fun k hk => hg (k + 1) (by omega)) ?_
      rw [← mul_assoc, ← pow_succ, h]

/-! ### The period sign polynomial -/

theorem fPoly_length (sigma : Nat → Rat) : ∀ p, (fPoly sigma p).length = p
  | 0 => rfl
  | p + 1 => congrArg (· + 1) (fPoly_length sigma p)

/-- The coefficient of `z^(p - 1 - j)` is `sigma j`. -/
theorem fPoly_coeff (sigma : Nat → Rat) : ∀ (p j : Nat), j < p →
    polyCoeff (fPoly sigma p) (p - 1 - j) = sigma j
  | 0, _, h => absurd h (by omega)
  | p + 1, j, h => by
      by_cases hj : j = p
      · subst hj; rw [show j + 1 - 1 - j = 0 by omega]; rfl
      · rw [show p + 1 - 1 - j = (p - 1 - j) + 1 by omega]
        exact fPoly_coeff sigma p j (by omega)

theorem polyEvalMat_fPoly (sigma : Nat → Rat) (A : Mat d) : ∀ p,
    polyEvalMat (fPoly sigma p) A =
      matSum p (fun j => matSmul (sigma j) (matPow A (p - 1 - j)))
  | 0 => rfl
  | p + 1 => by
      rw [fPoly, peval_cons, polyEvalMat_fPoly sigma A p, mul_matSum, matSum_succ]
      have : matSum p (fun j => A * matSmul (sigma j) (matPow A (p - 1 - j))) =
          matSum p (fun j => matSmul (sigma j) (matPow A (p + 1 - 1 - j))) := by
        refine matSum_congr fun j hj => ?_
        rw [show p + 1 - 1 - j = (p - 1 - j) + 1 by omega]
        exact (mul_smul _ _ _).trans (congrArg _ (pow_succ' A _).symm)
      rw [this, show p + 1 - 1 - p = 0 by omega]
      show sigma p • (1 : Mat d) + _ = _ + sigma p • (1 : Mat d)
      mat_lin

end X1Coboundary
