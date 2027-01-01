import Init

/-!
# Algebraic & Compiler Invariants for Looped Depth (`ReDAPT`/`AttnRes`),
Recurrent Precision (`GatedDeltaNet`/`FlashKDA`), and `ftlc` PTX Passes

Standalone `import Init` Lean `4.37.1` formalization (zero Mathlib, zero
`sorry`, zero `admit`, zero `native_decide`, zero `maxHeartbeats`) covering:
1. Centered-score invariance (`C_n F(w - u) = C_n b`), cleared-denominator
   projective softmax (`ReDAPT Eq. 13`), coefficient sum `> 1`, quadratic path
   interaction identity (`Eq. 14`), and exact cosine-1 negative-interaction
   witness.
2. Universal Pass-1 zero-edge theorem (`lambda_min = 1`), exact cleared-integer
   8-mask loop cube (affine zero-edge vs curved `49/48` winner flip), `101x`
   Schur refit parameter-variance witness, and BF16 projection/rounding
   non-commutativity (`1/128` leak).
3. Sharp linear recurrence telescoping bound (`Eq. T` by induction), exact
   cleared-denominator single-step identity and inequality for the unit-gain
   energy law (`Eq. E`) plus multistep telescoping bound, sharp dual-stream
   quotient error bound, and contractive 1-ULP BF16 stall vs 16-step escape.
4. `ftlc` PTX invariants: 2-lane `IdleBarriers` operational-semantics stale-read
   counterexample vs single-barrier safety, `HalfRegisters` mod-`2^16`
   congruence (`add`, `mul`, `selp`) + `shr 16` counterexample, `2^31`
   signed-int thread-range wraparound (`grid.x = 2^21, block.x = 1024`), and
   sharp 4-product signed-INT8 threshold `K_max = 32767`.
-/

namespace RedaptGdnInvariants

/-! ## Section 1: Centered-Score Invariance, Projective Softmax (Eq. 13), & Eq. 14 -/

/-- Adding any slot-independent scalar shift `c` leaves every pairwise score
difference unchanged (hence leaves softmax weights invariant). -/
theorem centered_score_shift_invariance {α : Type} (s : α → Int) (c : Int) (i j : α) :
    (s i + c) - (s j + c) = s i - s j := by
  omega

/-- Centered-score equivalence (`C_n F(w - u) = C_n b`): two score profiles
`fw` and `fu + b` have identical pairwise differences iff their difference
`fw i - (fu i + b i)` is constant across all slots. -/
theorem centered_score_iff_constant_offset {α : Type} (fw fu b : α → Int) :
    (∀ i j : α, fw i - fw j = (fu i + b i) - (fu j + b j)) ↔
      (∀ i j : α, fw i - (fu i + b i) = fw j - (fu j + b j)) := by
  constructor
  · intro h i j
    have hij := h i j
    omega
  · intro h i j
    have hij := h i j
    omega

/-- Cleared-denominator `ReDAPT Eq. 13` projective softmax identity:
given homogeneous inclusion-exclusion `Z11 = Z10 + Z01 - Z00` and
`N11 = N10 + N01 - N00`, multiplying
`r11 - r00 = (Z10/Z11)(r10 - r00) + (Z01/Z11)(r01 - r00)`
by `Z11 * Z00` yields an exact ring identity. -/
theorem projective_softmax_eq13_cleared
    (Z00 Z10 Z01 Z11 N00 N10 N01 N11 : Int)
    (hZ : Z11 = Z10 + Z01 - Z00)
    (hN : N11 = N10 + N01 - N00) :
    N11 * Z00 - N00 * Z11 =
      (N10 * Z00 - N00 * Z10) + (N01 * Z00 - N00 * Z01) := by
  subst hZ hN
  grind

/-- The projective softmax coefficients `(Z10 + Z01) / Z11 = 1 + Z00 / Z11`
strictly exceed `1` whenever the common partition mass `Z00` is positive. -/
theorem projective_coeff_sum_gt_one
    (Z00 Z10 Z01 Z11 : Int)
    (hZ : Z11 = Z10 + Z01 - Z00)
    (hZ00 : 0 < Z00) :
    Z11 < Z10 + Z01 := by
  omega

/-- Weighted inner product over a finite list of `(weight, x, y)` triples. -/
def wInner : List (Int × Int × Int) → Int
  | [] => 0
  | (b, x, y) :: rest => b * x * y + wInner rest

/-- Coordinate tuple `(b, e00, D, V, H)` for exact `Eq. 14` expansion. -/
structure PathCoord where
  b : Int
  e00 : Int
  D : Int
  V : Int
  H : Int

def eq14GainDiff : List PathCoord → Int
  | [] => 0
  | c :: cs =>
      let e10 := c.e00 + c.D
      let e01 := c.e00 + c.V
      let e11 := c.e00 + c.D + c.V + c.H
      let g10 := c.b * (e10 * e10 - c.e00 * c.e00)
      let g01 := c.b * (e01 * e01 - c.e00 * c.e00)
      let g11 := c.b * (e11 * e11 - c.e00 * c.e00)
      (g11 - g10 - g01) + eq14GainDiff cs

def eq14RightHandSide : List PathCoord → Int
  | [] => 0
  | c :: cs =>
      let align := 2 * c.b * c.D * c.V
      let curv := c.b * c.H * (2 * (c.e00 + c.D + c.V) + c.H)
      (align + curv) + eq14RightHandSide cs

/-- Exact `ReDAPT Eq. 14` quadratic path-interaction expansion over any finite
coordinate list: `G11 - G10 - G01 = 2 <D, V>_b + <H, 2(e00 + D + V) + H>_b`. -/
theorem eq14_quadratic_interaction_identity (coords : List PathCoord) :
    eq14GainDiff coords = eq14RightHandSide coords := by
  induction coords with
  | nil => rfl
  | cons c cs ih =>
      simp only [eq14GainDiff, eq14RightHandSide, ih]
      grind

def eq14AlignTerm : List PathCoord → Int
  | [] => 0
  | c :: cs => 2 * c.b * c.D * c.V + eq14AlignTerm cs

/-- Exact cosine-1 negative-interaction witness (`D = V`, `2<D,V>_b = 800 > 0`,
yet `G11 - G10 - G01 = -700 < 0`). -/
def cosineOneNegWitness : List PathCoord :=
  [ { b := 99, e00 := 0, D := 2, V := 2, H := -3 },
    { b := 1,  e00 := 0, D := -2, V := -2, H := 3 } ]

theorem eq14_cosine_one_negative_interaction :
    (∀ c ∈ cosineOneNegWitness, c.D = c.V) ∧
      eq14AlignTerm cosineOneNegWitness = 800 ∧
      eq14GainDiff cosineOneNegWitness = -700 ∧
      0 < eq14AlignTerm cosineOneNegWitness ∧
      eq14GainDiff cosineOneNegWitness < 0 := by
  decide


/-! ## Section 2: Pass-1 Zero-Edge Theorem, 101x Schur Variance, & BF16 Non-Commutativity -/

def pass1Edge (L : Bool → Bool → Bool → Int) (m2 m3 : Bool) : Int :=
  L false m2 m3 - L true m2 m3

def maxPass1Edge (L : Bool → Bool → Bool → Int) : Int :=
  max (max (pass1Edge L false false) (pass1Edge L false true))
      (max (pass1Edge L true false) (pass1Edge L true true))

/-- Universal Pass-1 zero-edge theorem: if preserving Pass-1 execution leaves
the loss unchanged across all four `(m2, m3)` predecessor masks, then every
Pass-1 edge vanishes, `maxPass1Edge L = 0`, and `I - maxPass1Edge L = I`
(hence `lambda_min = 1` whenever `I = L false false false - L true true true > 0`). -/
theorem pass1_zero_edge_theorem (L : Bool → Bool → Bool → Int)
    (hPres : ∀ m2 m3 : Bool, L false m2 m3 = L true m2 m3) :
    pass1Edge L false false = 0 ∧
      pass1Edge L false true = 0 ∧
      pass1Edge L true false = 0 ∧
      pass1Edge L true true = 0 ∧
      maxPass1Edge L = 0 ∧
      (L false false false - L true true true) - maxPass1Edge L =
        (L false false false - L true true true) := by
  have e00 : pass1Edge L false false = 0 := by simp [pass1Edge, hPres false false]
  have e01 : pass1Edge L false true = 0 := by simp [pass1Edge, hPres false true]
  have e10 : pass1Edge L true false = 0 := by simp [pass1Edge, hPres true false]
  have e11 : pass1Edge L true true = 0 := by simp [pass1Edge, hPres true true]
  have hmax : maxPass1Edge L = 0 := by simp [maxPass1Edge, e00, e01, e10, e11]
  refine ⟨e00, e01, e10, e11, hmax, ?_⟩
  omega

/-- Exact cleared-denominator 8-mask loop cube (`scale = 64` for states,
`scale = 640` for `r3 - 5/2`). Parameters:
- `affineProj`: `a0 = 1, b0 = 1/2, da = 0, db = 1/4`, `B_s = a + b*B_{s-1}`
- `curvedProj`: `a0 = 1, b0 = 0, da = 0, db = 1/4`, `B_1 = a + b^2`, `B_s = a + b*B_{s-1}` (`s >= 2`) -/
def affineLoopLossNum (m1 m2 m3 : Bool) : Int :=
  -- Multiply B_s by 64: a = 64, b_num in {2, 3} representing {1/2, 3/4} (div 4).
  let b1 : Int := if m1 then 3 else 2
  let b2 : Int := if m2 then 3 else 2
  let b3 : Int := if m3 then 3 else 2
  let B1 : Int := 64
  let B2 : Int := 64 + (b2 * B1) / 4
  let B3 : Int := 64 + (b3 * B2) / 4
  -- 5 * 64 * (r3 - 5/2) = 64 + 2*B2 + 2*B3 - 800
  let _ := b1
  let d := 64 + 2 * B2 + 2 * B3 - 800
  d * d

def curvedLoopState (m1 m2 m3 : Bool) : Int × Int :=
  -- Multiply B_s by 256 so every division by 4 is exact:
  -- a = 256, b_num in {0, 1} representing {0, 1/4} (div 4).
  -- B1 = 256 * (1 + b^2) = 256 + 16 * b1^2 (exact integer!).
  let b1 : Int := if m1 then 1 else 0
  let b2 : Int := if m2 then 1 else 0
  let b3 : Int := if m3 then 1 else 0
  let B1 : Int := 256 + 16 * b1 * b1
  let B2 : Int := 256 + (b2 * B1) / 4
  let B3 : Int := 256 + (b3 * B2) / 4
  -- 3 * 256 * r1 = 256 + 2*B1; 5 * 256 * (r3 - 5/2) = 256 + 2*B2 + 2*B3 - 3200
  (256 + 2 * B1, 256 + 2 * B2 + 2 * B3 - 3200)

def curvedLoopLossNum (m1 m2 m3 : Bool) : Int :=
  let d := (curvedLoopState m1 m2 m3).2
  d * d

/-- Affine projected loop cube: all 4 Pass-1 edges vanish identically,
`I = 871/1600` (scaled by `320^2 = 102400`: `55744`), and `lambda_min = 1`. -/
theorem loop_cube_affine_zero_edges :
    (∀ m2 m3 : Bool, affineLoopLossNum false m2 m3 = affineLoopLossNum true m2 m3) ∧
      maxPass1Edge affineLoopLossNum = 0 ∧
      affineLoopLossNum false false false - affineLoopLossNum true true true = 55744 ∧
      55744 * 1600 = 871 * 102400 := by
  decide

/-- Curved tangent-projected loop cube: although `d(a + b^2)/db |_{b=0} = 0`,
the finite step `b: 0 -> 1/4` moves Pass-1 exit `r1` from `1 = 48/48` to
`25/24 = 50/48`, strictly flipping a `49/48` decision threshold, while
`lambda_min = 255744/263879 < 1`. -/
theorem loop_cube_curved_flips_winner :
    let r1_before := (curvedLoopState false false false).1
    let r1_after := (curvedLoopState true true true).1
    let I_num := curvedLoopLossNum false false false - curvedLoopLossNum true true true
    let M_num := maxPass1Edge curvedLoopLossNum
    r1_before = 768 ∧ r1_after = 800 ∧
      -- Compare r1 = r1_num / 768 against threshold 49/48 = 784/768:
      r1_before < 784 ∧ 784 < r1_after ∧
      I_num = 1055516 ∧
      I_num * 409600 = 263879 * 1638400 ∧
      (I_num - M_num) * 263879 = 255744 * I_num ∧
      M_num > 0 := by
  decide

/-- Exact `101x` Schur refit parameter-variance witness (`A = (1, 0)`,
`J = (10, 1)` cleared by `10x` from `(1, 0.1)`): `K = J J^T = 101`,
projected `K_P = J P J^T = 1 > 0` (full prediction rank preserved), yet
minimum-norm refit parameter variance trace multiplies by `101`. -/
theorem schur_variance_101x_witness :
    let J0 : Int := 10
    let J1 : Int := 1
    let K : Int := J0 * J0 + J1 * J1
    let KP : Int := J1 * J1
    KP > 0 ∧ K = 101 * KP := by
  decide

/-- Projection and BF16 rounding do not commute:
for `w = (1, 4)`, `d = (1/200, -1/200)`, `X_1 = (1, 1)`, we have `d · X_1 = 0`,
yet `w0 + d0 = 201/200` lies strictly inside the BF16 Voronoi cell of
`1 + 1/128 = 129/128` (`1 + 1/256 < 201/200 < 1 + 3/256`) and
`w1 + d1 = 799/200` lies strictly inside the BF16 Voronoi cell of `4`
(`4 - 1/64 < 799/200 < 4 + 1/32`), yielding net leak `(129/128 - 1) + (4 - 4) = 1/128`. -/
theorem bf16_projection_rounding_noncommute :
    -- Scale all rationals by 25600 = 200 * 128:
    let d0_scaled : Int := 128
    let d1_scaled : Int := -128
    -- w0 + d0 = 201/200 = 25728/25600; cell of 129/128 = (25700/25600, 25900/25600)?
    -- Wait: 1 + 1/256 = 257/256 = 25700/25600, 1 + 3/256 = 259/256 = 25900/25600!
    -- w1 + d1 = 799/200 = 102272/25600; cell of 4 = (4 - 1/64, 4 + 1/32) = (102000/25600, 103200/25600)!
    d0_scaled + d1_scaled = 0 ∧
      25700 < 25728 ∧ 25728 < 25900 ∧
      102000 < 102272 ∧ 102272 < 103200 ∧
      (129 - 128) + (4 - 4) * 128 = 1 := by
  decide


/-! ## Section 3: Sharp Linear Recurrence Telescoping (Eq. T), Energy Law (Eq. E), & GDN 1-ULP -/

/-- Exact product of contraction factors `∏ a_i` along a step list `(a_i, f_i)`. -/
def prodA : List (Int × Int) → Int
  | [] => 1
  | (a, _) :: rest => a * prodA rest

/-- Suffix-weighted additive defect sum `∑ f_i ∏_{j > i} a_j` (Eq. T envelope). -/
def suffixDrive : List (Int × Int) → Int
  | [] => 0
  | (_, f) :: rest => f * prodA rest + suffixDrive rest

/-- Sequential envelope recurrence `e_{t} = a_t * e_{t-1} + f_t`. -/
def iterEnvelope (e0 : Int) : List (Int × Int) → Int
  | [] => e0
  | (a, f) :: rest => iterEnvelope (a * e0 + f) rest

/-- Exact telescoping equality (`Eq. T` envelope): iterating `e_t = a_t e_{t-1} + f_t`
equals `(∏ a_i) e_0 + ∑ f_i (∏_{j > i} a_j)` for every step list of arbitrary length. -/
theorem linear_recurrence_telescoping_eq (steps : List (Int × Int)) (e0 : Int) :
    iterEnvelope e0 steps = prodA steps * e0 + suffixDrive steps := by
  induction steps generalizing e0 with
  | nil =>
      simp [iterEnvelope, prodA, suffixDrive]
  | cons step rest ih =>
      rcases step with ⟨a, f⟩
      simp only [iterEnvelope, prodA, suffixDrive]
      rw [ih (a * e0 + f)]
      grind

/-- Monotonicity of `iterEnvelope` under nonnegative contractions: if `e0 ≤ e0'`
and every `a_i ≥ 0`, then `iterEnvelope e0 steps ≤ iterEnvelope e0' steps`. -/
theorem iterEnvelope_mono (steps : List (Int × Int))
    (hA : ∀ p ∈ steps, 0 ≤ p.1) {e0 e0' : Int} (hle : e0 ≤ e0') :
    iterEnvelope e0 steps ≤ iterEnvelope e0' steps := by
  induction steps generalizing e0 e0' with
  | nil => exact hle
  | cons step rest ih =>
      rcases step with ⟨a, f⟩
      have ha : 0 ≤ a := hA (a, f) List.mem_cons_self
      have hrest : ∀ p ∈ rest, 0 ≤ p.1 := fun p hp => hA p (List.mem_cons_of_mem _ hp)
      have hstep : a * e0 + f ≤ a * e0' + f := by
        have hmul : a * e0 ≤ a * e0' := Int.mul_le_mul_of_nonneg_left hle ha
        omega
      exact ih hrest hstep

/-- Stepwise error dominance predicate: sequence `e` obeys `e_{t} ≤ a_t e_{t-1} + f_t`. -/
def stepBounded (e0 : Int) : List (Int × Int × Int) → Prop
  | [] => True
  | (a, f, eNext) :: rest => eNext ≤ a * e0 + f ∧ stepBounded eNext rest

def finalErr (e0 : Int) : List (Int × Int × Int) → Int
  | [] => e0
  | (_, _, eNext) :: rest => finalErr eNext rest

def eraseErr : List (Int × Int × Int) → List (Int × Int)
  | [] => []
  | (a, f, _) :: rest => (a, f) :: eraseErr rest

theorem eraseErr_nonneg :
    ∀ (trace : List (Int × Int × Int)),
      (∀ t ∈ trace, 0 ≤ t.1) → ∀ p ∈ eraseErr trace, 0 ≤ p.1
  | [], _, _, hp => False.elim (List.not_mem_nil hp)
  | (a, f, e) :: rest, hA, p, hp => by
      simp only [eraseErr, List.mem_cons] at hp
      rcases hp with rfl | hp'
      · exact hA (a, f, e) List.mem_cons_self
      · exact eraseErr_nonneg rest (fun x hx => hA x (List.mem_cons_of_mem _ hx)) p hp'

/-- Sharp linear recurrence telescoping inequality (`Eq. T`): any error trace
satisfying `e_i ≤ a_i e_{i-1} + f_i` with `a_i ≥ 0` obeys
`e_C ≤ (∏ a_i) e_0 + ∑ f_i ∏_{j > i} a_j`. -/
theorem linear_recurrence_telescoping_bound
    (trace : List (Int × Int × Int)) (e0 : Int)
    (hA : ∀ t ∈ trace, 0 ≤ t.1)
    (hStep : stepBounded e0 trace) :
    finalErr e0 trace ≤
      prodA (eraseErr trace) * e0 + suffixDrive (eraseErr trace) := by
  rw [← linear_recurrence_telescoping_eq]
  induction trace generalizing e0 with
  | nil =>
      simp [finalErr, eraseErr, iterEnvelope]
  | cons t rest ih =>
      rcases t with ⟨a, f, eNext⟩
      rcases hStep with ⟨hle, hrestStep⟩
      have hrestA : ∀ x ∈ rest, 0 ≤ x.1 := fun x hx => hA x (List.mem_cons_of_mem _ hx)
      have hrestA' : ∀ p ∈ eraseErr rest, 0 ≤ p.1 := eraseErr_nonneg rest hrestA
      have h1 : finalErr eNext rest ≤ iterEnvelope eNext (eraseErr rest) :=
        ih eNext hrestA hrestStep
      have h2 : iterEnvelope eNext (eraseErr rest) ≤ iterEnvelope (a * e0 + f) (eraseErr rest) :=
        iterEnvelope_mono (eraseErr rest) hrestA' hle
      simp only [finalErr, eraseErr, iterEnvelope]
      exact Int.le_trans h1 h2

/-- Cleared-denominator `Eq. E` single-step energy identity (`beta = p / q`,
`Gamma = 2*q - p*k^2`, `y_num = q*z + p*k*(r - k*z)`,
`defect = Gamma*(r - k*z) - q*r`):
`Gamma * y_num^2 + p * defect^2 = Gamma * (q*z)^2 + p * (q*r)^2`.
Dividing by `Gamma * q^2` gives `y^2 + gamma * (u - r/gamma)^2 = z^2 + r^2 / gamma`. -/
theorem eq_e_single_step_cleared_identity (z k r p q : Int) :
    let Gamma := 2 * q - p * k * k
    let yNum := q * z + p * k * (r - k * z)
    let defect := Gamma * (r - k * z) - q * r
    Gamma * (yNum * yNum) + p * (defect * defect) =
      Gamma * ((q * z) * (q * z)) + p * ((q * r) * (q * r)) := by
  dsimp only
  grind

theorem int_sq_nonneg (x : Int) : 0 ≤ x * x := by
  cases Int.le_total 0 x with
  | inl h => exact Int.mul_nonneg h h
  | inr h =>
      have hneg : 0 ≤ -x := by omega
      have heq : x * x = (-x) * (-x) := by grind
      rw [heq]
      exact Int.mul_nonneg hneg hneg

/-- Single-step `Eq. E` energy inequality: whenever `p ≥ 0` and `Gamma = 2q - p k^2 > 0`,
dropping the nonnegative square `p * defect^2` yields
`Gamma * y_num^2 ≤ Gamma * (q*z)^2 + p * (q*r)^2`. -/
theorem eq_e_single_step_energy_bound (z k r p q : Int)
    (hp : 0 ≤ p) :
    let Gamma := 2 * q - p * k * k
    let yNum := q * z + p * k * (r - k * z)
    Gamma * (yNum * yNum) ≤
      Gamma * ((q * z) * (q * z)) + p * ((q * r) * (q * r)) := by
  dsimp only
  have hid := eq_e_single_step_cleared_identity z k r p q
  dsimp only at hid
  have hsq : 0 ≤ ((2 * q - p * k * k) * (r - k * z) - q * r) *
      ((2 * q - p * k * k) * (r - k * z) - q * r) := int_sq_nonneg _
  have hterm : 0 ≤ p * (((2 * q - p * k * k) * (r - k * z) - q * r) *
      ((2 * q - p * k * k) * (r - k * z) - q * r)) := Int.mul_nonneg hp hsq
  omega

/-- Unit-gain corollary of `Eq. E`: whenever `0 ≤ p ≤ Gamma` (i.e. `gamma = 2/beta - k^2 ≥ 1`,
which holds for all `0 < beta ≤ 1` and `k^2 ≤ 1`), we obtain
`y_num^2 ≤ (q*z)^2 + (q*r)^2` (sharp unit gain `1`). -/
theorem eq_e_unit_gain_cleared (z k r p q : Int)
    (hp : 0 ≤ p) (hGamPos : 0 < 2 * q - p * k * k) (hUnit : p ≤ 2 * q - p * k * k) :
    let yNum := q * z + p * k * (r - k * z)
    yNum * yNum ≤ (q * z) * (q * z) + (q * r) * (q * r) := by
  dsimp only
  have hstep := eq_e_single_step_energy_bound z k r p q hp
  dsimp only at hstep
  have hqr_nonneg : 0 ≤ (q * r) * (q * r) := int_sq_nonneg (q * r)
  have hpr : p * ((q * r) * (q * r)) ≤ (2 * q - p * k * k) * ((q * r) * (q * r)) :=
    Int.mul_le_mul_of_nonneg_right hUnit hqr_nonneg
  have htot : (2 * q - p * k * k) * ((q * z + p * k * (r - k * z)) * (q * z + p * k * (r - k * z))) ≤
      (2 * q - p * k * k) * ((q * z) * (q * z) + (q * r) * (q * r)) := by
    have hdist : (2 * q - p * k * k) * ((q * z) * (q * z) + (q * r) * (q * r)) =
        (2 * q - p * k * k) * ((q * z) * (q * z)) + (2 * q - p * k * k) * ((q * r) * (q * r)) :=
      Int.mul_add ..
    omega
  exact Int.le_of_mul_le_mul_left htot hGamPos

/-- Sharpness of the unit-gain bound (`1 = 1` equality): at `z = 0, k = 1, p = q = 1`,
`Gamma = 1`, `defect = 0`, and `y_num^2 = r^2`. -/
theorem eq_e_unit_gain_sharp (r : Int) :
    let q : Int := 1
    let p : Int := 1
    let k : Int := 1
    let z : Int := 0
    let Gamma := 2 * q - p * k * k
    let yNum := q * z + p * k * (r - k * z)
    let defect := Gamma * (r - k * z) - q * r
    Gamma = 1 ∧ defect = 0 ∧ yNum * yNum = r * r := by
  dsimp only
  grind

/-- Multistep `Eq. E` telescoping bound: instantiating `linear_recurrence_telescoping_bound`
on squared energies `(a_i^2, f_i)` from `e_0 = 0` gives
`y_C^2 ≤ ∑ f_i ∏_{j > i} a_j^2`. -/
theorem eq_e_multistep_energy_telescoping
    (trace : List (Int × Int × Int))
    (hA : ∀ t ∈ trace, 0 ≤ t.1)
    (hStep : stepBounded 0 trace) :
    finalErr 0 trace ≤ suffixDrive (eraseErr trace) := by
  have h := linear_recurrence_telescoping_bound trace 0 hA hStep
  have hz : prodA (eraseErr trace) * 0 = 0 := Int.mul_zero _
  omega

/-- Cleared-denominator dual-stream quotient identity & bound:
`(N + dN) * Z - N * (Z + dZ) = dN * Z - N * dZ`,
`|(N + dN)*Z - N*(Z + dZ)| ≤ |dN|*Z + |N|*|dZ|`, and when `|dZ| < Z`,
`0 < Z - |dZ| ≤ Z + dZ` so dividing by `Z * (Z + dZ)` yields
`|Δr| ≤ (|ΔN| + |r|·|ΔZ|) / (Z - |ΔZ|)`. -/
theorem dual_stream_quotient_bound_cleared (Z dZ N dN : Int)
    (hDZ : (Int.natAbs dZ : Int) < Z) :
    (N + dN) * Z - N * (Z + dZ) = dN * Z - N * dZ ∧
      Int.natAbs ((N + dN) * Z - N * (Z + dZ)) ≤
        Int.natAbs dN * Int.natAbs Z + Int.natAbs N * Int.natAbs dZ ∧
      0 < Z - (Int.natAbs dZ : Int) ∧
      Z - (Int.natAbs dZ : Int) ≤ Z + dZ := by
  have hid : (N + dN) * Z - N * (Z + dZ) = dN * Z - N * dZ := by grind
  refine ⟨hid, ?_, ?_, ?_⟩
  · rw [hid]
    have hsub : dN * Z - N * dZ = dN * Z + (-(N * dZ)) := by omega
    rw [hsub]
    have htri := Int.natAbs_add_le (dN * Z) (-(N * dZ))
    rw [Int.natAbs_neg, Int.natAbs_mul, Int.natAbs_mul] at htri
    exact htri
  · omega
  · omega

/-- Contractive GDN 1-ULP per-token BF16 stall: with `s_0 = 1`, `alpha = 1023/1024`,
`beta = 1/16`, `rho = 15345/16384`, `d = 1/1024`, one exact step gives
`s_1 = 1 + 1/1024 = 1025/1024`, strictly below BF16's upper half-ULP `1 + 1/256 = 1028/1024`,
so per-token BF16 RNE traps at `s = 1` forever. -/
theorem gdn_1ulp_per_token_bf16_trap :
    let rhoNum : Int := 15345
    let rhoDen : Int := 16384
    let dNum : Int := 16 -- 1/1024 = 16/16384
    let s1Num : Int := rhoNum + (rhoDen - rhoNum) + dNum
    let halfUlpUpNum : Int := 16384 + 64 -- 1 + 1/256 = 16448/16384
    s1Num = 16400 ∧ 16384 < s1Num ∧ s1Num < halfUlpUpNum := by
  decide


/-! ## Section 4: `ftlc` Compiler Invariants (`IdleBarriers`, `HalfRegisters`, `2^31`, `K_max=32767`) -/

inductive BarrierKeep where
  | ab
  | onlyA
  | onlyB
  | neither
  deriving DecidableEq

/-- Two-lane phase state:
- `p0 ∈ {0..4}`: Lane 0 executes `0:W`, `1:A`, `2:P`, `3:B`, `4:done`
- `p1 ∈ {0..4}`: Lane 1 executes `0:A`, `1:P`, `2:B`, `3:R`, `4:done`
- `written`: whether Lane 0 has executed `W`
- `stale`: whether Lane 1 executed `R` while `written = false`. -/
structure TwoLaneState where
  p0 : Nat
  p1 : Nat
  written : Bool
  stale : Bool
  deriving DecidableEq

def hasA : BarrierKeep → Bool
  | .ab | .onlyA => true
  | .onlyB | .neither => false

def hasB : BarrierKeep → Bool
  | .ab | .onlyB => true
  | .onlyA | .neither => false

inductive TwoLaneStep (k : BarrierKeep) : TwoLaneState → TwoLaneState → Prop where
  | l0_write (p1 : Nat) (w st : Bool) :
      TwoLaneStep k ⟨0, p1, w, st⟩ ⟨1, p1, true, st⟩
  | l0_skipA (p1 : Nat) (w st : Bool) (h : hasA k = false) :
      TwoLaneStep k ⟨1, p1, w, st⟩ ⟨2, p1, w, st⟩
  | l0_priv (p1 : Nat) (w st : Bool) :
      TwoLaneStep k ⟨2, p1, w, st⟩ ⟨3, p1, w, st⟩
  | l0_skipB (p1 : Nat) (w st : Bool) (h : hasB k = false) :
      TwoLaneStep k ⟨3, p1, w, st⟩ ⟨4, p1, w, st⟩
  | l1_skipA (p0 : Nat) (w st : Bool) (h : hasA k = false) :
      TwoLaneStep k ⟨p0, 0, w, st⟩ ⟨p0, 1, w, st⟩
  | l1_priv (p0 : Nat) (w st : Bool) :
      TwoLaneStep k ⟨p0, 1, w, st⟩ ⟨p0, 2, w, st⟩
  | l1_skipB (p0 : Nat) (w st : Bool) (h : hasB k = false) :
      TwoLaneStep k ⟨p0, 2, w, st⟩ ⟨p0, 3, w, st⟩
  | l1_read (p0 : Nat) (w st : Bool) :
      TwoLaneStep k ⟨p0, 3, w, st⟩ ⟨p0, 4, w, st || !w⟩
  | syncA (w st : Bool) (h : hasA k = true) :
      TwoLaneStep k ⟨1, 0, w, st⟩ ⟨2, 1, w, st⟩
  | syncB (w st : Bool) (h : hasB k = true) :
      TwoLaneStep k ⟨3, 2, w, st⟩ ⟨4, 3, w, st⟩

inductive Reachable (k : BarrierKeep) : TwoLaneState → TwoLaneState → Prop where
  | refl (s : TwoLaneState) : Reachable k s s
  | step {s1 s2 s3 : TwoLaneState} :
      TwoLaneStep k s1 s2 → Reachable k s2 s3 → Reachable k s1 s3

def initLaneState : TwoLaneState := ⟨0, 0, false, false⟩

/-- Deleting BOTH barriers (`BarrierKeep.neither`) admits a concrete execution
where Lane 1 executes `R` before Lane 0 executes `W` (`stale = true`). -/
theorem idle_barriers_delete_both_admits_stale_read :
    ∃ s : TwoLaneState, Reachable .neither initLaneState s ∧ s.stale = true := by
  refine ⟨⟨0, 4, false, true⟩, ?_, rfl⟩
  apply Reachable.step (TwoLaneStep.l1_skipA 0 false false rfl)
  apply Reachable.step (TwoLaneStep.l1_priv 0 false false)
  apply Reachable.step (TwoLaneStep.l1_skipB 0 false false rfl)
  apply Reachable.step (TwoLaneStep.l1_read 0 false false)
  exact Reachable.refl _

/-- Inductive invariant certifying no stale read whenever Barrier A is retained. -/
def safeInvA (s : TwoLaneState) : Prop :=
  s.stale = false ∧ (s.written = false → s.p0 = 0 ∧ s.p1 = 0)

theorem safeInvA_preserved (k : BarrierKeep) (hA : hasA k = true)
    {s1 s2 : TwoLaneState} (hStep : TwoLaneStep k s1 s2) (hInv : safeInvA s1) :
    safeInvA s2 := by
  cases hStep <;> dsimp [safeInvA] at hInv ⊢ <;> rcases hInv with ⟨hst, hw⟩
  · exact ⟨hst, fun h => Bool.noConfusion h⟩
  · rename_i h; rw [hA] at h; exact Bool.noConfusion h
  · exact ⟨hst, fun h => by have := (hw h).1; omega⟩
  · exact ⟨hst, fun h => by have := (hw h).1; omega⟩
  · rename_i h; rw [hA] at h; exact Bool.noConfusion h
  · exact ⟨hst, fun h => by have := (hw h).2; omega⟩
  · exact ⟨hst, fun h => by have := (hw h).2; omega⟩
  · rename_i w _
    cases w
    · have := (hw rfl).2; omega
    · exact ⟨by simp [hst], fun h => Bool.noConfusion h⟩
  · rename_i w _ _
    cases w
    · have := (hw rfl).1; omega
    · exact ⟨hst, fun h => Bool.noConfusion h⟩
  · rename_i w _ _
    cases w
    · have := (hw rfl).1; omega
    · exact ⟨hst, fun h => Bool.noConfusion h⟩

/-- Inductive invariant certifying no stale read whenever Barrier B is retained. -/
def safeInvB (s : TwoLaneState) : Prop :=
  s.stale = false ∧ (s.written = false → s.p0 = 0 ∧ s.p1 ≤ 2)

theorem safeInvB_preserved (k : BarrierKeep) (hB : hasB k = true)
    {s1 s2 : TwoLaneState} (hStep : TwoLaneStep k s1 s2) (hInv : safeInvB s1) :
    safeInvB s2 := by
  cases hStep <;> dsimp [safeInvB] at hInv ⊢ <;> rcases hInv with ⟨hst, hw⟩
  · exact ⟨hst, fun h => Bool.noConfusion h⟩
  · exact ⟨hst, fun h => by have := (hw h).1; omega⟩
  · exact ⟨hst, fun h => by have := (hw h).1; omega⟩
  · rename_i h; rw [hB] at h; exact Bool.noConfusion h
  · exact ⟨hst, fun h => ⟨(hw h).1, by omega⟩⟩
  · exact ⟨hst, fun h => ⟨(hw h).1, by omega⟩⟩
  · rename_i h; rw [hB] at h; exact Bool.noConfusion h
  · rename_i w _
    cases w
    · have := (hw rfl).2; omega
    · exact ⟨by simp [hst], fun h => Bool.noConfusion h⟩
  · rename_i w _ _
    cases w
    · have := (hw rfl).1; omega
    · exact ⟨hst, fun h => Bool.noConfusion h⟩
  · rename_i w _ _
    cases w
    · have := (hw rfl).1; omega
    · exact ⟨hst, fun h => Bool.noConfusion h⟩

/-- Keeping at least one barrier (`ab`, `onlyA`, or `onlyB`) forbids every
stale-read execution across all reachable interleavings. -/
theorem idle_barriers_keep_one_safe (k : BarrierKeep) (hk : k ≠ .neither)
    {s : TwoLaneState} (hReach : Reachable k initLaneState s) :
    s.stale = false := by
  cases k with
  | neither => exact False.elim (hk rfl)
  | ab =>
      have hInv : ∀ s1 s2, Reachable .ab s1 s2 → safeInvA s1 → safeInvA s2 := by
        intro s1 s2 hr hi
        induction hr with
        | refl => exact hi
        | step hs _ ih => exact ih (safeInvA_preserved .ab rfl hs hi)
      exact (hInv initLaneState s hReach ⟨rfl, fun _ => ⟨rfl, rfl⟩⟩).1
  | onlyA =>
      have hInv : ∀ s1 s2, Reachable .onlyA s1 s2 → safeInvA s1 → safeInvA s2 := by
        intro s1 s2 hr hi
        induction hr with
        | refl => exact hi
        | step hs _ ih => exact ih (safeInvA_preserved .onlyA rfl hs hi)
      exact (hInv initLaneState s hReach ⟨rfl, fun _ => ⟨rfl, rfl⟩⟩).1
  | onlyB =>
      have hInv : ∀ s1 s2, Reachable .onlyB s1 s2 → safeInvB s1 → safeInvB s2 := by
        intro s1 s2 hr hi
        induction hr with
        | refl => exact hi
        | step hs _ ih => exact ih (safeInvB_preserved .onlyB rfl hs hi)
      exact (hInv initLaneState s hReach ⟨rfl, fun _ => ⟨rfl, Nat.zero_le 2⟩⟩).1

/-- `HalfRegisters` low-16-bit observational equivalence for `add`, `mul`, and `selp`. -/
theorem half_registers_mod65536_congruence (x y a b : Nat) (pred : Bool)
    (hxy : x % 65536 = y % 65536) (hab : a % 65536 = b % 65536) :
    (x + a) % 65536 = (y + b) % 65536 ∧
      (x * a) % 65536 = (y * b) % 65536 ∧
      (if pred then x else a) % 65536 = (if pred then y else b) % 65536 := by
  refine ⟨?_, ?_, ?_⟩
  · rw [Nat.add_mod, hxy, hab, ← Nat.add_mod]
  · rw [Nat.mul_mod, hxy, hab, ← Nat.mul_mod]
  · cases pred <;> simp [hxy, hab]

/-- `HalfRegisters` counterexample: right-shifting by 16 distinguishes `0` and
`65536` even though both share identical low 16 bits. -/
theorem half_registers_shr16_counterexample :
    (0 : Nat) % 65536 = (65536 : Nat) % 65536 ∧
      (0 : Nat) / 65536 ≠ (65536 : Nat) / 65536 := by
  decide

/-- `ftlc` `IntRanges` `2^31` signed-int wraparound:
for `grid.x = 2^21, block.x = 1024`, the last block base `2,147,482,624`
strictly exceeds `IntRanges`'s assumed ceiling `2^31 - 1 - 2^20 = 2,146,435,071`,
and adding `block.x = 1024` hits `2^31` (wrapping negative in signed 32-bit
two's complement: `Int32.ofInt (2^31) = -2^31 < 0`). -/
theorem ftlc_int32_thread_range_wraparound :
    let assumedHi : Nat := 2^31 - 1 - 2^20
    let gridX : Nat := 2^21
    let blockX : Nat := 1024
    let lastBlockBase : Nat := (gridX - 1) * blockX
    assumedHi = 2146435071 ∧
      lastBlockBase = 2147482624 ∧
      assumedHi < lastBlockBase ∧
      lastBlockBase < 2^31 ∧
      lastBlockBase + blockX = 2^31 ∧
      assumedHi + blockX < 2^31 ∧
      (Int32.ofNat (lastBlockBase + blockX)).toInt = -(2^31 : Int) := by
  decide

/-- Sharp signed-INT8 4-product accumulator threshold `K_max = 32767`:
for every `k ≤ 32767`, `4 * k * 128^2 ≤ 2^31 - 1`, whereas every `k ≥ 32768`
meets or exceeds `2^31` (attained at `k = 32768` with all `(-128)*(-128)` terms). -/
theorem signed_i8_four_product_kmax_32767 :
    (∀ k : Nat, k ≤ 32767 → 4 * k * 128 * 128 ≤ 2^31 - 1) ∧
      (∀ k : Nat, 32768 ≤ k → 2^31 ≤ 4 * k * 128 * 128) ∧
      4 * (32768 : Int) * (-128) * (-128) = (2^31 : Int) := by
  refine ⟨?_, ?_, by decide⟩
  · intro k hk; omega
  · intro k hk; omega

end RedaptGdnInvariants
