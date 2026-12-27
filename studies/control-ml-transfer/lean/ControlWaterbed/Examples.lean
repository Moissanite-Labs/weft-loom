import ControlWaterbed.Checker.Linear
import ControlWaterbed.Checker.Stability
import ControlWaterbed.Checker.Feedback
import ControlWaterbed.Checker.Loops
import ControlWaterbed.Loop
/-
Common shortcuts of control theory that fail, each with an exact counterexample.
-/
namespace ControlWaterbed

/-- A column with two entries. -/
def pair (a b : Rat) : Mat 2 1 := fun i _ => vec2 a b i

/-- A row with two entries. -/
def line (a b : Rat) : Mat 1 2 := fun _ => vec2 a b

/-- A single number as a matrix. -/
def cell (a : Rat) : Mat 1 1 := fun _ _ => a

theorem mv_cell (a : Rat) (x : Vec 1) (i : Fin 1) : mv (cell a) x i = a * x 0 := by
  show a * x 0 + 0 = _; grind

/-! ### Bounded outputs do not show internal growth -/

/-- The plant `1 / (z - 2)` followed by the filter `(z - 2) / (z - 1/2)`. -/
def plantThenFilter : CancelledCert 2 1 1 1 where
  A := mat2 2 0 1 (1 / 2)
  B := pair 1 0
  C := line 1 (-3 / 2)
  reduction := line 2 (-3)
  smallA := cell (1 / 2)
  smallB := cell 2
  smallC := cell (1 / 2)
  form := cell 1
  rate := 1 / 4
  mode := vec2 3 2
  factor := 2

/-- **"Bounded outputs mean a stable system."** The impulse response is `(1/2)^k` and bounded inputs give bounded
outputs, but one unit input drives the state beyond every bound. -/
theorem bounded_output_hides_growth :
    Bibo plantThenFilter.A plantThenFilter.B plantThenFilter.C ∧
      (∀ k, markov plantThenFilter.A plantThenFilter.B plantThenFilter.C k 0 0 = (1 / 2) ^ k) ∧
      ¬ Stable plantThenFilter.A ∧
      ∀ M, ∃ k, M < dot (traj plantThenFilter.A plantThenFilter.B (fun j => if j = 0 then fun _ => 1 else 0) 0 k)
        (traj plantThenFilter.A plantThenFilter.B (fun j => if j = 0 then fun _ => 1 else 0) 0 k) := by
  have h := plantThenFilter.sound (by decide +kernel)
  refine ⟨h.bounded, fun k => ?_, h.unstable,
    driven_growth (v := vec2 1 0) (lam := 2) (sameVec_iff.1 (by decide +kernel)) (by decide +kernel) (by decide +kernel)⟩
  rw [h.response]
  have e : ∀ k, pow (cell (1 / 2)) k 0 0 = (1 / 2) ^ k := by
    intro k
    induction k with
    | zero => rw [Rat.pow_zero]; rfl
    | succ k ih =>
      show 1 / 2 * pow (cell (1 / 2)) k 0 0 + 0 = _
      rw [ih, Rat.pow_succ]; grind
  show 1 / 2 * (pow (cell (1 / 2)) k 0 0 * 2 + 0) + 0 = _
  rw [e]; grind

section Embeds
variable {n m p r : Nat}

/-- `S` maps the small system into the large one. -/
structure Embeds (S : Mat n r) (A : Mat n n) (B : Mat n m) (C : Mat p n) (A' : Mat r r) (B' : Mat r m)
    (C' : Mat p r) : Prop where
  state : mm A S = mm S A'
  input : B = mm S B'
  output : mm C S = C'

variable {S : Mat n r} {A : Mat n n} {B : Mat n m} {C : Mat p n} {A' : Mat r r} {B' : Mat r m} {C' : Mat p r}

theorem Embeds.traj (h : Embeds S A B C A' B' C') (u : Nat → Vec m) (x : Vec r) (k : Nat) :
    traj A B u (mv S x) k = mv S (ControlWaterbed.traj A' B' u x k) := by
  induction k with
  | zero => rfl
  | succ k ih => rw [ControlWaterbed.traj, ih, ← mm_mv, h.state, h.input, mm_mv, mm_mv, ← mv_add]; rfl

/-- From rest, the large system answers like the small one. -/
theorem Embeds.bibo (h : Embeds S A B C A' B' C') {P : Mat r r} {q : Rat} (hP : PosDef P) (hq : Contracts P A' q)
    (h0 : 0 ≤ q) (h1 : q < 1) : Bibo A B C := by
  intro U
  obtain ⟨M, hM⟩ := bibo_of_contracts hP hq h0 h1 B' C' U
  refine ⟨M, fun u hu k => ?_⟩
  have e := h.traj u 0 k
  rw [mv_zero] at e
  rw [e, ← mm_mv, h.output]
  exact hM u hu k

end Embeds

/-- **"The order of a cancellation does not matter."** With the filter before the plant the transfer function is the
same and bounded inputs still give bounded outputs from rest. Now the lost mode is visible but out of reach of the
input: from the start `(1, 0)` the output is `2^k`. -/
theorem order_of_cancellation :
    Bibo (mat2 2 (-3 / 2) 0 (1 / 2)) (pair 1 1) (line 1 0) ∧
      ¬ Controllable (mat2 2 (-3 / 2) 0 (1 / 2)) (pair 1 1) ∧
      ∀ k, mv (line 1 0) (iter (mat2 2 (-3 / 2) 0 (1 / 2)) (vec2 1 0) k) 0 = 2 ^ k := by
  have h : Embeds (pair 1 1) (mat2 2 (-3 / 2) 0 (1 / 2)) (pair 1 1) (line 1 0) (cell (1 / 2)) (cell 1) (cell 1) :=
    ⟨same_iff.1 (by decide +kernel), same_iff.1 (by decide +kernel), same_iff.1 (by decide +kernel)⟩
  refine ⟨h.bibo (P := cell 1) (q := 1 / 4) ((posDef_iff _).1 (by decide +kernel))
    (contracting_iff.1 (by decide +kernel)) (by decide +kernel) (by decide +kernel), ?_, fun k => ?_⟩
  · exact (UntouchedCert.sound ⟨_, _, vec2 1 (-1), 2⟩ (by decide +kernel)).stuck
  · rw [iter_eigen (lam := 2) (sameVec_iff.1 (by decide +kernel)), mv_scale]
    have e : mv (line 1 0) (vec2 1 0) 0 = 1 := by decide +kernel
    rw [scale_at, e, Rat.mul_one]

/-! ### Tests for controllability -/

/-- A quarter turn beside a decaying mode. -/
def turnBesideDecay : Mat 3 3 := fun i => if i = 0 then vec3 0 (-1) 0 else if i = 1 then vec3 1 0 0 else vec3 0 0 (1 / 2)

/-- **"No untouched eigenvector over the rational numbers means controllable."** Every rational left eigenvector is
touched by the input, and still the system is not controllable: the missed eigenvectors are complex. -/
theorem rational_eigenvectors_miss :
    (∀ v lam, v ≠ 0 → mv (tr turnBesideDecay) v = lam ∙ v → mv (tr fun i (_ : Fin 1) => vec3 0 0 1 i) v ≠ 0) ∧
      ¬ Controllable turnBesideDecay fun i (_ : Fin 1) => vec3 0 0 1 i := by
  constructor
  · intro v lam hv h hb
    have e0 : v 1 = lam * v 0 := by
      have : 0 * v 0 + (1 * v 1 + (0 * v 2 + 0)) = lam * v 0 := congrFun h 0
      grind
    have e1 : -v 0 = lam * v 1 := by
      have : -1 * v 0 + (0 * v 1 + (0 * v 2 + 0)) = lam * v 1 := congrFun h 1
      grind
    have e2 : v 2 = 0 := by
      have : 0 * v 0 + (0 * v 1 + (1 * v 2 + 0)) = 0 := congrFun hb 0
      grind
    have e3 : (1 + lam * lam) * v 0 = 0 := by grind
    have e4 := sq_nonneg lam
    have e5 : v 0 = 0 := by
      rcases Rat.mul_eq_zero.1 e3 with h | h
      · grind
      · exact h
    exact hv (vec3_ext e5 (by show v 1 = 0; rw [e0, e5]; grind) e2)
  · intro h
    have h1 := (controllable_iff_hidden _ _).1 h (vec3 1 0 0) fun k hk => by
      have : k = 0 ∨ k = 1 ∨ k = 2 := by omega
      rcases this with rfl | rfl | rfl <;> exact sameVec_iff.1 (by decide +kernel)
    exact absurd (show (1 : Rat) = 0 from congrFun h1 0) (by decide)

/-- **"If every state can be brought to rest, every state can be reached."** A pure delay line without any input
empties itself in two steps, and it reaches nothing. The converse needs an invertible `A`, see `controllable_of_null`. -/
theorem rest_is_not_reach :
    (∀ x, ∃ u, traj (mat2 0 1 0 0) (0 : Mat 2 1) u x 2 = 0) ∧ ¬ Controllable (mat2 0 1 0 0) (0 : Mat 2 1) := by
  constructor
  · intro x
    refine ⟨0, vec2_ext ?_ ?_⟩
    · show 0 * (0 * x 0 + (1 * x 1 + 0) + (0 * 0 + 0)) + (1 * (0 * x 0 + (0 * x 1 + 0) + (0 * 0 + 0)) + 0) + (0 * 0 + 0) = 0
      grind
    · show 0 * (0 * x 0 + (1 * x 1 + 0) + (0 * 0 + 0)) + (0 * (0 * x 0 + (0 * x 1 + 0) + (0 * 0 + 0)) + 0) + (0 * 0 + 0) = 0
      grind
  · exact (UntouchedCert.sound ⟨_, _, vec2 0 1, 0⟩ (by decide +kernel)).stuck

/-! ### Stability of one mode and of many -/

/-- The first of two stable modes. The second one is its transpose. -/
def shear : Mat 2 2 := mat2 (1 / 2) (4 / 3) 0 (1 / 2)

/-- **"A stable system moves closer to rest in every step."** All motions of `shear` tend to zero, but the first step
from `(0, 1)` increases the squared length from 1 to `73/36`. -/
theorem stable_but_longer :
    Stable shear ∧ dot (vec2 0 1) (vec2 0 1) = 1 ∧ dot (mv shear (vec2 0 1)) (mv shear (vec2 0 1)) = 73 / 36 :=
  ⟨(schur_cohn _).2 (by decide +kernel), by decide +kernel, by decide +kernel⟩

/-- The two modes with one certificate each. -/
def shearPair : SwitchingCert 2 where
  first := shear
  second := tr shear
  firstForm := mat2 81 72 72 401
  secondForm := mat2 401 72 72 81
  vector := vec2 3 1
  factor := 9 / 4

/-- **"Switching between stable modes is stable."** Both modes are stable, and two steps of the alternation multiply
`(3, 1)` by `9/4`. So no quadratic form falls under both modes. -/
theorem switching_paradox :
    Stable shear ∧ Stable (tr shear) ∧ mv (mm shear (tr shear)) (vec2 3 1) = (9 / 4 : Rat) ∙ vec2 3 1 ∧
      (∀ M, ∃ k, M < dot (switched (alternate shear (tr shear)) (vec2 3 1) k)
        (switched (alternate shear (tr shear)) (vec2 3 1) k)) ∧
      ¬ ∃ P : Mat 2 2, PosDef P ∧ (∀ x, x ≠ 0 → quad P (mv shear x) < quad P x) ∧
        ∀ x, x ≠ 0 → quad P (mv (tr shear) x) < quad P x := by
  have h := shearPair.sound (by decide +kernel)
  exact ⟨h.first, h.second, sameVec_iff.1 (by decide +kernel), h.grows, h.no_form⟩

/-- The two modes as a family. -/
def shears : Fin 2 → Mat 2 2 := fun i => if i = 0 then shear else tr shear

/-- **The shortest safe stay is 4 steps.** If each mode is kept for at least 4 steps, every motion tends to zero.
With stays of 3 steps some motion does not. -/
theorem shortest_stay :
    (∀ (s : Nat → Fin 2) (t : Nat → Nat), (∀ j, 4 ≤ t j) → ∀ x, Vanishes (stays shears s t x)) ∧
      ∃ s : Nat → Fin 2, ∃ x, ¬ Vanishes (stays shears s (fun _ => 3) x) := by
  constructor
  · exact DwellCert.sound ⟨shears, fun i => if i = 0 then mat2 1 0 0 20 else mat2 20 0 0 1, 9 / 20, 20, 4⟩ (by decide +kernel)
  · let s : Nat → Fin 2 := fun j => if j % 2 = 0 then 1 else 0
    refine ⟨s, Classical.byContradiction fun hn => ?_⟩
    have hv : ∀ x, Vanishes (stays shears s (fun _ => 3) x) := fun x => Classical.byContradiction fun e => hn ⟨x, e⟩
    have round : ∀ y, mv (mm (pow shear 3) (pow (tr shear) 3)) y = iter shear (iter (tr shear) y 3) 3 :=
      fun y => by rw [mm_mv, pow_mv, pow_mv]
    have e : ∀ x k, stays shears s (fun _ => 3) x (2 * k) = iter (mm (pow shear 3) (pow (tr shear) 3)) x k := by
      intro x k
      induction k with
      | zero => rfl
      | succ k ih =>
        have e0 : s (2 * k) = 1 := ite_eq_left (by omega)
        have e1 : s (2 * k + 1) = 0 := ite_eq_right (by omega)
        show iter (shears (s (2 * k + 1))) (iter (shears (s (2 * k))) (stays shears s (fun _ => 3) x (2 * k)) 3) 3 = _
        rw [ih, e0, e1]
        exact (round _).symm
    have hs : Stable (mm (pow shear 3) (pow (tr shear) 3)) := by
      intro x i ε hε
      obtain ⟨N, hN⟩ := hv x i ε hε
      refine ⟨N, fun k hk => ?_⟩
      have := hN (2 * k) (by omega)
      simp only [e] at this
      exact this
    exact absurd ((schur_cohn _).1 hs) (by decide +kernel)

/-- Two modes that shrink the larger entry of the state by `3/4`. -/
def folds : Fin 2 → Mat 2 2 := fun i => if i = 0 then mat2 (3 / 4) 0 (3 / 4) 0 else mat2 0 (3 / 4) 0 (-3 / 4)

/-- **"Safe switching needs one common quadratic form."** Every switching sequence of these two modes drives every
state to zero, but no quadratic form falls under both. -/
theorem no_form_needed :
    (∀ (s : Nat → Fin 2) x, Vanishes (switched (fun k => folds (s k)) x)) ∧
      ¬ ∃ P : Mat 2 2, PosDef P ∧ ∀ i x, x ≠ 0 → quad P (mv (folds i) x) < quad P x := by
  constructor
  · intro s x
    have key : ∀ k i, switched (fun k => folds (s k)) x k i * switched (fun k => folds (s k)) x k i
        ≤ dot x x * (9 / 16) ^ k := by
      intro k
      induction k with
      | zero => intro i; rw [Rat.pow_zero, Rat.mul_one]; exact entry_sq_le x i
      | succ k ih =>
        intro i
        rw [switched, Rat.pow_succ]
        generalize switched (fun k => folds (s k)) x k = y at *
        have h0 := ih 0
        have h1 := ih 1
        have hs : s k = 0 ∨ s k = 1 := by omega
        have hi : i = 0 ∨ i = 1 := by omega
        rcases hs with e | e <;> rcases hi with e' | e' <;> rw [e, e', mv_two]
        · show (3 / 4 * y 0 + 0 * y 1) * (3 / 4 * y 0 + 0 * y 1) ≤ _; grind
        · show (3 / 4 * y 0 + 0 * y 1) * (3 / 4 * y 0 + 0 * y 1) ≤ _; grind
        · show (0 * y 0 + 3 / 4 * y 1) * (0 * y 0 + 3 / 4 * y 1) ≤ _; grind
        · show (0 * y 0 + -3 / 4 * y 1) * (0 * y 0 + -3 / 4 * y 1) ≤ _; grind
    exact fun i => tends_of_sq_le (tends_geometric (by decide +kernel) (by decide +kernel)) fun k => key k i
  · rintro ⟨P, hP, h⟩
    have n0 : vec2 1 0 ≠ 0 := nonzero_iff.1 (by decide +kernel)
    have n1 : vec2 0 1 ≠ 0 := nonzero_iff.1 (by decide +kernel)
    have e0 : mv (folds 0) (vec2 1 0) = vec2 (3 / 4) (3 / 4) := sameVec_iff.1 (by decide +kernel)
    have e1 : mv (folds 1) (vec2 0 1) = vec2 (3 / 4) (-3 / 4) := sameVec_iff.1 (by decide +kernel)
    have h0 := h 0 _ n0
    have h1 := h 1 _ n1
    have p0 := hP _ n0
    have p1 := hP _ n1
    rw [e0] at h0
    rw [e1] at h1
    simp only [quad_two, vec2_zero, vec2_one] at h0 h1 p0 p1
    grind

/-- **"A forward Euler step is safe below `-tr A / det A`."** That limit is exact for complex eigenvalues only. With the
eigenvalues `-1` and `-10` it reads `11/10`, and the step `1/2` is unstable already. The exact limit is `1/5`. -/
theorem euler_limit_needs_complex :
    Hurwitz (mat2 (-1) 0 0 (-10)) ∧ (1 : Rat) / 2 < -trace (mat2 (-1) 0 0 (-10)) / det (mat2 (-1) 0 0 (-10)) ∧
      ¬ Stable (euler (mat2 (-1) 0 0 (-10)) (1 / 2)) ∧
      ∀ h : Rat, 0 < h → (Stable (euler (mat2 (-1) 0 0 (-10)) h) ↔ h < 1 / 5) := by
  have hA : Hurwitz (mat2 (-1) 0 0 (-10)) := by decide +kernel
  refine ⟨hA, by decide +kernel, fun h => absurd ((schur_cohn _).1 h) (by decide +kernel), fun h h0 => ?_⟩
  rw [euler_iff hA h0]
  have e1 : trace (mat2 (-1) 0 0 (-10)) = -11 := by decide +kernel
  have e2 : det (mat2 (-1) 0 0 (-10)) = 10 := by decide +kernel
  rw [e1, e2]
  have e3 : 4 + 2 * h * -11 + h * h * 10 = 10 * ((1 / 5 - h) * (2 - h)) := by grind
  rw [e3]
  constructor
  · rintro ⟨k1, k2⟩
    apply Rat.not_le.1
    intro hc
    have := Rat.mul_nonneg (show 0 ≤ h - 1 / 5 by grind) (show 0 ≤ 2 - h by grind)
    grind
  · intro k
    have := Rat.mul_pos (show 0 < 1 / 5 - h by grind) (show 0 < 2 - h by grind)
    exact ⟨by grind, by grind⟩

/-! ### Feedback, zeros and first moves -/

/-- The loop `L = 1 / (z - 1)` has `S = 1 - 1/z`. On four frequencies `|S|^2` is 0, 2, 4, 2, with the mean `2`. -/
theorem integrator_waterbed :
    IsSensitivity (fun k => if k = 0 then 0 else 1) (fun k => if k = 0 then 1 else if k = 1 then -1 else 0) ∧
      (List.range 4).map (WaterbedCert.square ⟨[1, -1], [0], 0, 2, 4, 4 / 3⟩) = [0, 2, 4, 2] := by
  constructor
  · intro k
    match k with
    | 0 => decide +kernel
    | 1 => decide +kernel
    | k + 2 =>
      show 0 + filter _ _ (k + 2) = 0
      unfold filter
      rw [psum, psum, psum_congr (n := k + 1) (g := fun _ => 0) fun j hj => by
        show _ * (if k + 2 - j = 0 then (1 : Rat) else if k + 2 - j = 1 then -1 else 0) = 0
        rw [ite_eq_right (show ¬ k + 2 - j = 0 by omega), ite_eq_right (show ¬ k + 2 - j = 1 by omega), Rat.mul_zero],
        psum_const]
      have e1 : k + 2 - (k + 1) = 1 := by omega
      simp only [e1, Nat.sub_self]
      show 0 + ((k + 1 : Nat) * 0 + 1 * -1 + 1 * 1 : Rat) = 0
      grind
  · decide +kernel

/-- **The waterbed bound is attained.** Among four frequencies, `S = 0` at the first one forces `|S| >= 4/3` at another
one, and the response `1, -1/3, -1/3, -1/3` has `|S| = 4/3` at all three others. -/
theorem waterbed_sharp :
    (∀ (s : Nat → Rat) (M : Nat), s 0 = 1 → 0 < M → M ≤ 4 → Cx.normSq (response s M ((⟨0, 1⟩ : Cx Rat) ^ 0)) ≤ 0 →
      ∃ k, k < 4 ∧ 16 / 9 ≤ Cx.normSq (response s M ((⟨0, 1⟩ : Cx Rat) ^ k))) ∧
      (List.range 4).map (WaterbedCert.square ⟨[1, -1 / 3, -1 / 3, -1 / 3], [0], 0, 1, 16 / 9, 4 / 3⟩)
        = [0, 16 / 9, 16 / 9, 16 / 9] := by
  refine ⟨fun s M h0 h1 h2 h3 => ?_, by decide +kernel⟩
  have h := WaterbedCert.sound ⟨[1, -1 / 3, -1 / 3, -1 / 3], [0], 0, 1, 16 / 9, 4 / 3⟩ (by decide +kernel)
  obtain ⟨k, k1, _, k3⟩ := h.every s M h0 h1 h2 fun k hk hb => by
    have e : k = 0 := by simpa [WaterbedCert.inBand] using hb
    rw [e]; exact Rat.le_trans h3 (by decide +kernel)
  exact ⟨k, k1, Rat.le_trans (by decide +kernel) k3⟩

/-- The transfer function `(2 - z) / (z - 1/2)`: a zero at 2 and the final value 2. -/
def wrongWay : UndershootCert 1 where
  A := cell (1 / 2)
  input := fun _ => 1
  output := fun _ => 3 / 2
  direct := -1
  form := cell 1
  zero := 2
  zeroState := fun _ => 2 / 3
  steady := fun _ => 2
  time := 0

theorem wrong_way_first : Tends wrongWay.response 2 ∧ wrongWay.response 0 = -1 := by
  have h := wrongWay.sound (by decide +kernel)
  have e : wrongWay.final = 2 := by decide +kernel
  exact ⟨by rw [← e]; exact h.settles, by decide +kernel⟩

/-- **A zero inside the unit circle does not force undershoot.** With the zero `1/2` the step response is 1, then `1/2`
forever. -/
theorem inner_zero_no_dip : ∀ k, 0 < step (fromZeros 1 [1 / 2]) k := by
  intro k
  cases k with
  | zero => decide +kernel
  | succ k =>
    rw [fromZeros_last 1 [1 / 2] (k + 1) (by simp)]; decide +kernel

/-- **"Undershoot shows a zero outside the unit circle."** Both zeros are `9/10`. The step response is `1`, then
`-4/5`, then `1/100` forever. -/
theorem inner_zeros_can_dip :
    step (fromZeros 1 [9 / 10, 9 / 10]) 0 = 1 ∧ step (fromZeros 1 [9 / 10, 9 / 10]) 1 = -4 / 5 ∧
      ∀ k, 2 ≤ k → step (fromZeros 1 [9 / 10, 9 / 10]) k = 1 / 100 := by
  refine ⟨by decide +kernel, by decide +kernel, fun k hk => ?_⟩
  rw [fromZeros_last 1 [9 / 10, 9 / 10] k (by simpa using hk)]; decide +kernel

/-- **"A zero beyond 1 makes the first move go the wrong way."** With the zeros 2 and 3 the step response starts at 1,
on the side of its final value 2, and falls to `-4` in between. -/
theorem two_zeros_start_right :
    step (fromZeros 1 [2, 3]) 0 = 1 ∧ step (fromZeros 1 [2, 3]) 1 = -4 ∧
      ∀ k, 2 ≤ k → step (fromZeros 1 [2, 3]) k = 2 := by
  refine ⟨by decide +kernel, by decide +kernel, fun k hk => ?_⟩
  rw [fromZeros_last 1 [2, 3] k (by simpa using hk)]; decide +kernel

/-! ### Delay and saturation -/

/-- **"More delay never helps."** For `x (k+1) = -x k / 2 - 3/4 x (k-d)` the loop is unstable without delay and stable
with one step of delay. For plants with `a > 0` the ranges are nested, see `delay_nested`. -/
theorem delay_can_help : ¬ DelayStable (-1 / 2) (3 / 4) 0 ∧ DelayStable (-1 / 2) (3 / 4) 1 :=
  ⟨fun h => absurd ((delay_zero_iff _ _).1 h) (by decide +kernel), (delay_one_iff _ _).2 (by decide +kernel)⟩

/-- A stable plant with a stable controller, a stable observer, and an actuator with the limit 1. -/
def cyclingLoop : SaturationCert 2 1 1 where
  A := mat2 0 1 (-9 / 10) (3 / 10)
  B := pair 0 1
  C := line 1 0
  K := line 0 2
  L := pair (3 / 10) (-81 / 100)
  controllerForm := mat2 315 306 306 380
  observerForm := mat2 10981 (-3270) (-3270) 20900
  limit := 1
  start := (vec2 2 (-4), vec2 2 (-4))
  others := [(vec2 (-4) (-2), vec2 (-4) (-2)), (vec2 (-2) 4, vec2 (-2) 4), (vec2 4 2, vec2 4 2)]

/-- **"Separate stability survives saturation, at least for a stable plant."** The plant, the controller loop
`A - B K`, the observer `A - L C` and every loop `A - s B K` with `0 <= s <= 1` are stable. With the actuator limit 1
the loop runs around the states `(2, -4)`, `(-4, -2)`, `(-2, 4)`, `(4, 2)` forever, with a perfect estimate. -/
theorem stable_parts_cycle :
    Stable cyclingLoop.A ∧ Stable (cyclingLoop.A - mm cyclingLoop.B cyclingLoop.K) ∧
      Stable (cyclingLoop.A - mm cyclingLoop.L cyclingLoop.C) ∧
      (∀ s : Rat, 0 ≤ s → s ≤ 1 → Stable (cyclingLoop.A - mscale s (mm cyclingLoop.B cyclingLoop.K))) ∧
      (∀ j k, cyclingLoop.run (j * 4 + k) = cyclingLoop.run k) ∧
      ¬ Vanishes fun k => (cyclingLoop.run k).1 := by
  have h := cyclingLoop.sound (by decide +kernel)
  refine ⟨(schur_cohn _).2 (by decide +kernel), (schur_cohn _).2 (by decide +kernel),
    (schur_cohn _).2 (by decide +kernel), fun s h0 h1 => ?_, h.cycle, h.stays⟩
  rw [schur_cohn]
  have e00 : (cyclingLoop.A - mscale s (mm cyclingLoop.B cyclingLoop.K)) 0 0 = 0 - s * (0 * 0 + 0) := rfl
  have e01 : (cyclingLoop.A - mscale s (mm cyclingLoop.B cyclingLoop.K)) 0 1 = 1 - s * (0 * 2 + 0) := rfl
  have e10 : (cyclingLoop.A - mscale s (mm cyclingLoop.B cyclingLoop.K)) 1 0 = -9 / 10 - s * (1 * 0 + 0) := rfl
  have e11 : (cyclingLoop.A - mscale s (mm cyclingLoop.B cyclingLoop.K)) 1 1 = 3 / 10 - s * (1 * 2 + 0) := rfl
  unfold Jury trace det
  rw [e00, e01, e10, e11]
  exact ⟨by grind, by grind, by grind⟩

/-- **A growing plant is lost for good.** With `x' = 2 x + u` and `|u| <= 1` the deadbeat controller `u = sat (-2 x)`
brings exactly the starts with `|x 0| < 1` to rest. From `x 0 = 1` it stays at 1, and above 1 no controller helps. -/
theorem lost_beyond_one :
    (∀ x : Nat → Rat, (∀ k, x (k + 1) = 2 * x k + sat 1 (-(2 * x k))) → (Tends x 0 ↔ -1 < x 0 ∧ x 0 < 1)) ∧
      2 * 1 + sat 1 (-(2 * 1)) = 1 ∧
      ∀ x₀ : Rat, 1 < x₀ → RunawayCert.Claim ⟨2, 1, x₀⟩ := by
  refine ⟨fun x hx => ?_, by decide +kernel, fun x₀ h => ?_⟩
  · have h := saturated_basin (a := 2) (M := 1) (by decide) (by decide) hx
    have e : ((2 : Rat) - 1) * x 0 = x 0 := by grind
    rwa [e] at h
  · intro x w h0 hx hw
    refine (bounded_input_runaway (a := 2) (W := 1) (by decide) hx hw ?_).2
    rw [h0]
    show 1 < (2 - 1) * x₀
    grind

end ControlWaterbed
