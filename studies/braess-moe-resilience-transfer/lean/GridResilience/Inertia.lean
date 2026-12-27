import GridResilience.Calculus
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false
namespace GridResilience
/-! ## 6. Loss of generation: inertia limits the first rate, droop limits the final error

`P` is the lost power, `M` the inertia, `D` the damping or droop of the load, `w` the frequency deviation.
Statements named `Swing`, `Governor`, `Turbine` and `TwoArea` are about solutions of differential equations
over a complete ordered field. They say what every solution does; they do not construct one. -/
section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-! ### One lumped area: `M w' + D w = -P` -/

structure Swing (M D P : K) (w w' : K → K) : Prop where
  rest : w 0 = 0
  rate : ∀ t, 0 ≤ t → Rate w t (w' t)
  law : ∀ t, 0 ≤ t → M * w' t + D * w t = -P

/-- **Initial rate.** It equals `-P / M` for every damping `D`. -/
theorem rocof_initial {M D P : K} {w w' : K → K} (hM : 0 < M) (S : Swing M D P w w') : w' 0 = -P / M := by
  have := S.law 0 (Std.le_refl _)
  rw [S.rest] at this
  have : M ≠ 0 := by grind
  grind

/-- **Rest point.** Wherever the frequency stops moving it equals `-P / D`, for every inertia `M`. -/
theorem droop_steady {M D P : K} {w w' : K → K} (hD : 0 < D) (S : Swing M D P w w') {t : K} (ht : 0 ≤ t)
    (still : w' t = 0) : w t = -P / D := by
  have := S.law t ht
  have : D ≠ 0 := by grind
  grind

theorem swing_band (C : Complete K) {M D P : K} {w w' : K → K} (hM : 0 < M) (hD : 0 ≤ D) (hP : 0 ≤ P)
    (S : Swing M D P w w') {t : K} (ht : 0 ≤ t) : w t ≤ 0 ∧ -P ≤ D * w t := by
  have one : (0 : K) < 1 := by grind
  constructor
  · refine barrier C ht one (fun s a _ => S.rate s a) (by rw [S.rest]; exact Std.le_refl _) fun s a _ p _ => ?_
    have := S.law s a
    have := mul_nonneg hD (Std.le_of_lt p)
    have : M * w' s ≤ M * 0 := by grind
    exact le_of_mul_le_mul hM this
  · have := barrier C (f := fun s => -D * w s + -P) (f' := fun s => -D * w' s + 0) ht one
      (fun s a _ => ((S.rate s a).smul (-D)).add (Rate.const _ s)) (by rw [S.rest]; grind) fun s a _ p _ => by
        have := S.law s a
        have : 0 ≤ w' s := nonneg_of_mul_nonneg hM (by grind)
        have := mul_nonneg hD this
        grind
    grind

/-- The initial rate is the largest one. -/
theorem swing_rocof (C : Complete K) {M D P : K} {w w' : K → K} (hM : 0 < M) (hD : 0 ≤ D) (hP : 0 ≤ P)
    (S : Swing M D P w w') {t : K} (ht : 0 ≤ t) : -P ≤ M * w' t ∧ M * w' t ≤ 0 := by
  have b := swing_band C hM hD hP S ht
  have := S.law t ht
  have := mul_nonneg hD (show 0 ≤ -w t by grind)
  grind

/-- The frequency error comes arbitrarily close to `P / D`. More inertia only delays this. -/
theorem swing_reaches (C : Complete K) {M D P : K} {w w' : K → K} (hM : 0 < M) (hD : 0 < D)
    (S : Swing M D P w w') {e : K} (he : 0 < e) : ∃ t, 0 ≤ t ∧ D * w t < -P + e := by
  refine Classical.byContradiction fun no => ?_
  have all : ∀ t, 0 ≤ t → -P + e ≤ D * w t := fun t ht => by
    rcases lt_or_le (D * w t) (-P + e) with k | k
    · exact absurd ⟨t, ht, k⟩ no
    · exact k
  -- then `w` falls at rate at least `e / M` forever, and so does `D w`
  have q : 0 < e / M := div_pos he hM
  have a0 := all 0 (Std.le_refl _)
  rw [S.rest] at a0
  have g : ∀ T, 0 ≤ T → w T ≤ w 0 + -(e / M) * T := fun T hT =>
    growth_le C _ hT (fun t a _ => S.rate t a) fun t a _ => by
      have := S.law t a; have := all t a; have := mul_div_self (b := e) hM
      exact le_of_mul_le_mul hM (by grind)
  have dq := mul_pos hD q
  have T0 : 0 ≤ (P + 1) / (D * (e / M)) ∨ P + 1 < 0 := by
    rcases lt_or_le (P + 1) 0 with k | k
    · exact .inr k
    · exact .inl (div_nonneg k dq)
  rcases T0 with T0 | k
  · have g1 := mul_le_mul_left (Std.le_of_lt hD) (g _ T0)
    have a1 := all _ T0
    have := mul_div_self (b := P + 1) dq
    rw [S.rest] at g1
    grind
  · grind

/-- **Sizing theorem for one area.** The rate limit `R` and the deviation limit `W` both hold for all time if
and only if `P ≤ M R` and `P ≤ D W`. The first condition contains no `D` and the second contains no `M`, so
neither resource can replace the other. -/
theorem sizing_iff (C : Complete K) {M D P R W : K} {w w' : K → K} (hM : 0 < M) (hD : 0 < D) (hP : 0 ≤ P)
    (S : Swing M D P w w') :
    (∀ t, 0 ≤ t → Within R (w' t) ∧ Within W (w t)) ↔ P ≤ M * R ∧ P ≤ D * W := by
  constructor
  · intro h
    have h0 := (h 0 (Std.le_refl _)).1.1
    have l0 := S.law 0 (Std.le_refl _)
    rw [S.rest] at l0
    have := mul_le_mul_left (Std.le_of_lt hM) h0
    refine ⟨by grind, ?_⟩
    rcases lt_or_le (D * W) P with k | k
    · obtain ⟨t, t0, ht⟩ := swing_reaches C hM hD S (show 0 < P - D * W by grind)
      have := mul_le_mul_left (Std.le_of_lt hD) (h t t0).2.1
      grind
    · exact k
  · rintro ⟨a, b⟩ t ht
    have r := swing_rocof C hM (Std.le_of_lt hD) hP S ht
    have v := swing_band C hM (Std.le_of_lt hD) hP S ht
    have R0 : 0 ≤ R := nonneg_of_mul_nonneg hM (by grind)
    have W0 : 0 ≤ W := nonneg_of_mul_nonneg hD (by grind)
    exact ⟨⟨le_of_mul_le_mul hM (by grind), le_of_mul_le_mul hM (by have := mul_nonneg (Std.le_of_lt hM) R0; grind)⟩,
      ⟨le_of_mul_le_mul hD (by grind), by grind⟩⟩

/-! ### Governor that integrates the frequency error -/

structure Governor (M D k P : K) (w g w' g' : K → K) : Prop where
  rest : w 0 = 0 ∧ g 0 = 0
  rate : ∀ t, 0 ≤ t → Rate w t (w' t) ∧ Rate g t (g' t)
  swing : ∀ t, 0 ≤ t → M * w' t = -P + g t - D * w t
  act : ∀ t, 0 ≤ t → g' t = -k * w t

/-- **Energy identity in integrated form.** `(M w')^2 + k M w^2` never exceeds its initial value `P^2`. -/
theorem governor_energy (C : Complete K) {M D k P : K} {w g w' g' : K → K} (hM : 0 < M) (hD : 0 ≤ D)
    (G : Governor M D k P w g w' g') {t : K} (ht : 0 ≤ t) :
    M * w' t * (M * w' t) + k * M * (w t * w t) ≤ P * P := by
  have e := energy_decays C (a := 1) (b := k * M) (c := 0) (x := fun s => g s + (-D * w s + -P)) (y := w) (z := w)
    (x' := fun s => g' s + (-D * w' s + 0)) (y' := w') (z' := w')
    (fun s hs => (G.rate s hs).2.add (((G.rate s hs).1.smul (-D)).add (Rate.const _ s)))
    (fun s hs => (G.rate s hs).1) (fun s hs => (G.rate s hs).1) 0 (fun s hs => by
      have a := G.swing s hs; have b := G.act s hs
      have := mul_nonneg hD (mul_nonneg (Std.le_of_lt hM) (sq_nonneg (w' s)))
      rw [b]
      have : g s + (-D * w s + -P) = M * w' s := by grind
      rw [this]; grind) ht
  have a := G.swing t ht
  have : g t + (-D * w t + -P) = M * w' t := by grind
  simp only [this, G.rest.1, G.rest.2] at e
  grind

/-- **Sufficient size, for any damping.** `P ≤ M R` and `P^2 ≤ k M W^2` keep both limits for all time. -/
theorem governor_safe (C : Complete K) {M D k P R W : K} {w g w' g' : K → K} (hM : 0 < M) (hD : 0 ≤ D)
    (hk : 0 < k) (hW : 0 ≤ W) (G : Governor M D k P w g w' g') (hP : 0 ≤ P) (a : P ≤ M * R)
    (b : P * P ≤ k * M * (W * W)) {t : K} (ht : 0 ≤ t) : Within R (w' t) ∧ Within W (w t) := by
  have e := governor_energy C hM hD G ht
  have km := mul_pos hk hM
  have s1 := mul_nonneg (Std.le_of_lt km) (sq_nonneg (w t))
  have s2 := sq_nonneg (M * w' t)
  constructor
  · have : Within P (M * w' t) := (within_iff_sq hP).2 (by grind)
    exact ⟨le_of_mul_le_mul hM (by have := this.1; grind), le_of_mul_le_mul hM (by have := this.2; grind)⟩
  · exact (within_iff_sq hW).2 (le_of_mul_le_mul km (by grind))

/-- **Exact size without damping.** The two inequalities are then also necessary, so
`M ≥ max (P / R) (P^2 / (k W^2))` is the least safe inertia. By `governor_safe`, zero damping is the worst case. -/
theorem governor_sizing_iff (C : Complete K) {M k P R W : K} {w g w' g' : K → K} (hM : 0 < M) (hk : 0 < k)
    (hP : 0 ≤ P) (hW : 0 ≤ W) (G : Governor M 0 k P w g w' g') :
    (∀ t, 0 ≤ t → Within R (w' t) ∧ Within W (w t)) ↔ P ≤ M * R ∧ P * P ≤ k * M * (W * W) := by
  constructor
  · intro h
    have s0 := G.swing 0 (Std.le_refl _)
    rw [G.rest.1, G.rest.2] at s0
    have := mul_le_mul_left (Std.le_of_lt hM) (h 0 (Std.le_refl _)).1.1
    refine ⟨by grind, ?_⟩
    refine Classical.byContradiction fun no => ?_
    have km := mul_pos hk hM
    -- `u = M w'` satisfies `u^2 + k M w^2 = P^2`, so it stays away from zero by a fixed amount `n`
    have cons : ∀ t, 0 ≤ t → P * P ≤ (g t - P) * (g t - P) + k * M * (w t * w t) := fun t ht => by
      have e := energy_decays C (a := -1) (b := -(k * M)) (c := 0) (x := fun s => g s + -P) (y := w) (z := w)
        (x' := fun s => g' s + 0) (y' := w') (z' := w') (fun s hs => (G.rate s hs).2.add (Rate.const _ s))
        (fun s hs => (G.rate s hs).1) (fun s hs => (G.rate s hs).1) 0 (fun s hs => by
          have a := G.swing s hs; have b := G.act s hs
          have : g s + -P = M * w' s := by grind
          rw [b, this]; grind) ht
      simp only [G.rest.1, G.rest.2] at e; grind
    have pp : 0 < P := by
      by_cases z : P = 0
      · subst z; have := mul_nonneg (Std.le_of_lt km) (sq_nonneg W); grind
      · grind
    let n := (P * P - k * M * (W * W)) / P
    have n0 : 0 < n := div_pos (by grind) pp
    have nP : P * n = P * P - k * M * (W * W) := mul_div_self pp
    have far : ∀ t, 0 ≤ t → P * n ≤ (g t - P) * (g t - P) := fun t ht => by
      have a := cons t ht
      have := mul_le_mul_left (Std.le_of_lt km) ((within_iff_sq hW).1 (h t ht).2)
      grind
    have low : ∀ t, 0 ≤ t → -P ≤ g t - P := fun t ht => by
      have e := governor_energy C hM (Std.le_refl _) G ht
      have a := G.swing t ht
      have : M * w' t = g t - P := by grind
      rw [this] at e
      exact ((within_iff_sq hP).2 (by
        have := mul_nonneg (Std.le_of_lt km) (sq_nonneg (w t)); grind)).1
    have down : ∀ T, 0 ≤ T → g T - P ≤ -n := fun T hT => by
      have := barrier C (f := fun s => g s + (-P + n)) (f' := fun s => g' s + 0) hT n0
        (fun s hs _ => (G.rate s hs).2.add (Rate.const _ s)) (by
          rw [G.rest.2]
          have := mul_nonneg (Std.le_of_lt km) (sq_nonneg W)
          have : P * n ≤ P * P := by grind
          have := le_of_mul_le_mul pp this; grind)
        (fun s hs _ p q => by
          exfalso
          have f := far s hs
          have l := low s hs
          have : 0 ≤ -(g s - P) := by grind
          have := mul_pos (show 0 < n + (g s - P) by grind) pp
          have := mul_nonneg ‹0 ≤ -(g s - P)› (show 0 ≤ P + (g s - P) by grind)
          grind)
      grind
    -- so the frequency falls at a fixed rate forever, past every limit
    have T0 : 0 ≤ (M * W + 1) / n := div_nonneg (by have := mul_nonneg (Std.le_of_lt hM) hW; grind) n0
    have fall := growth_le C (f := fun s => M * w s) (f' := fun s => M * w' s) (-n) T0
      (fun s hs _ => (G.rate s hs).1.smul M) fun s hs _ => by
        have := G.swing s hs; have := down s hs; grind
    simp only [G.rest.1] at fall
    have := mul_div_self (b := M * W + 1) n0
    have := mul_le_mul_left (Std.le_of_lt hM) (h _ T0).2.1
    grind
  · rintro ⟨a, b⟩ t ht
    exact governor_safe C hM (Std.le_refl _) hk hW G hP a b ht

end
section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-! ### Discrete time, exact midpoint steps of length `h` -/

structure Steps (M D h P : K) (w : Nat → K) : Prop where
  rest : w 0 = 0
  law : ∀ n, M * (w (n + 1) - w n) = h * (-P - D * ((w n + w (n + 1)) / 2))

theorem steps_ratio {M D h P : K} {w : Nat → K} (S : Steps M D h P w) (n : Nat) :
    (2 * M + h * D) * (P + D * w (n + 1)) = (2 * M - h * D) * (P + D * w n) := by
  have := S.law n; grind

/-- **A rate meter that averages over a window** `h` reads `P / (M + h D / 2)`, less than `P / M`. Damping
enters only through the window, and the reading tends to `P / M` as the window shrinks. -/
theorem windowed_rocof {M D h P : K} {w : Nat → K} (hM : 0 < M) (hD : 0 < D) (hh : 0 < h) (hP : 0 < P)
    (S : Steps M D h P w) : (w 1 - w 0) / h = -(P / (M + h * D / 2)) ∧ P / (M + h * D / 2) < P / M := by
  have hd := mul_pos hh hD
  have q : 0 < M + h * D / 2 := by grind
  have l := S.law 0
  rw [S.rest] at l ⊢
  have e := mul_div_self (b := P) q
  constructor
  · have h0 : h ≠ 0 := by grind
    have q0 : M + h * D / 2 ≠ 0 := by grind
    grind
  · refine (lt_div_iff hM).2 ?_
    have := mul_pos hd (div_pos hP q)
    grind

/-- Every element is below some natural number. True for the rationals and the reals. -/
def Arch (K : Type) [Field K] [LE K] : Prop := ∀ x : K, ∃ n : Nat, x ≤ nat n

theorem nat_rat (n : Nat) : nat (K := Rat) n = ((n : Int) : Rat) := by
  induction n with
  | zero => rfl
  | succ n ih => show nat n + 1 = _; rw [ih, Int.natCast_succ, Rat.intCast_add]; rfl

theorem rat_arch : Arch Rat := fun x => ⟨(x.floor + 1).toNat, by
  have h := Rat.lt_floor_add_one x
  have k : ((x.floor + 1 : Int) : Rat) ≤ (((x.floor + 1).toNat : Int) : Rat) :=
    Rat.intCast_le_intCast.2 (Int.self_le_toNat _)
  rw [nat_rat]; grind⟩

/-- **Sizing theorem in discrete time**, valid over the rationals: for steps with `h D ≤ 2 M` the two limits,
with the rate read from the swing equation at every step, hold forever if and only if `P ≤ M R` and
`P ≤ D W`. -/
theorem steps_sizing_iff (A : Arch K) {M D h P R W : K} {w : Nat → K} (hM : 0 < M) (hD : 0 < D) (hh : 0 < h)
    (hP : 0 ≤ P) (fine : h * D ≤ 2 * M) (S : Steps M D h P w) :
    (∀ n, Within R ((-P - D * w n) / M) ∧ Within W (w n)) ↔ P ≤ M * R ∧ P ≤ D * W := by
  have hd := mul_pos hh hD
  have q : 0 < 2 * M + h * D := by grind
  have band : ∀ n, 0 ≤ P + D * w n ∧ P + D * w n ≤ P := fun n => by
    induction n with
    | zero => rw [S.rest]; grind
    | succ n ih =>
      have r := steps_ratio S n
      have a := mul_nonneg (show 0 ≤ 2 * M - h * D by grind) ih.1
      have b := mul_nonneg (Std.le_of_lt hd) ih.1
      have c := mul_le_mul_left (Std.le_of_lt q) ih.2
      exact ⟨nonneg_of_mul_nonneg q (by grind), le_of_mul_le_mul q (by grind)⟩
  have rd : ∀ n, M * ((-P - D * w n) / M) = -P - D * w n := fun n => mul_div_self hM
  constructor
  · intro H
    have h0 := mul_le_mul_left (Std.le_of_lt hM) (H 0).1.1
    rw [rd, S.rest] at h0
    refine ⟨by grind, Classical.byContradiction fun no => ?_⟩
    -- the distance to the rest point would shrink by a fixed amount at every step
    have m0 : 0 < P - D * W := by grind
    have far : ∀ n, P - D * W ≤ P + D * w n := fun n => by
      have := mul_le_mul_left (Std.le_of_lt hD) (H n).2.1; grind
    let c := 2 * (h * D) * (P - D * W) / (2 * M + h * D)
    have c0 : 0 < c := div_pos (by have := mul_pos hd m0; grind) q
    have cq : (2 * M + h * D) * c = 2 * (h * D) * (P - D * W) := mul_div_self q
    have drift : ∀ n, P + D * w n ≤ P - nat n * c := fun n => by
      induction n with
      | zero => rw [S.rest]; show _ ≤ P - 0 * c; grind
      | succ n ih =>
        have r := steps_ratio S n
        have f := mul_le_mul_left (Std.le_of_lt hd) (far n)
        have : P + D * w (n + 1) ≤ P + D * w n - c := le_of_mul_le_mul q (by grind)
        show _ ≤ P - (nat n + 1) * c
        grind
    obtain ⟨n, hn⟩ := A ((P + 1) / c)
    have := mul_le_mul_left (Std.le_of_lt c0) hn
    rw [mul_div_self c0] at this
    have := drift n
    have := (band n).1
    grind
  · rintro ⟨a, b⟩ n
    have bn := band n
    exact ⟨⟨le_of_mul_le_mul hM (by rw [rd]; grind), le_of_mul_le_mul hM (by rw [rd]; grind)⟩,
      ⟨le_of_mul_le_mul hD (by grind), le_of_mul_le_mul hD (by grind)⟩⟩

/-- Governor in midpoint steps. -/
structure GovSteps (M D k h P : K) (w g : Nat → K) : Prop where
  rest : w 0 = 0 ∧ g 0 = 0
  swing : ∀ n, M * (w (n + 1) - w n) = h * (-P + (g n + g (n + 1)) / 2 - D * ((w n + w (n + 1)) / 2))
  act : ∀ n, g (n + 1) - g n = -(h * k) * ((w n + w (n + 1)) / 2)

/-- **Exact energy step.** Midpoint steps lose exactly the damping work, and conserve energy when `D = 0`. -/
theorem gov_energy_step {M D k h P : K} {w g : Nat → K} (S : GovSteps M D k h P w g) (n : Nat) :
    k * M * (w (n + 1) * w (n + 1)) + (g (n + 1) - P) * (g (n + 1) - P)
      = k * M * (w n * w n) + (g n - P) * (g n - P)
        - 2 * (h * k * D * ((w n + w (n + 1)) / 2 * ((w n + w (n + 1)) / 2))) := by
  have a := S.swing n
  have b := S.act n
  have e1 : k * M * (w (n + 1) * w (n + 1)) - k * M * (w n * w n)
      = k * (w n + w (n + 1)) * (M * (w (n + 1) - w n)) := by grind
  have e2 : (g (n + 1) - P) * (g (n + 1) - P) - (g n - P) * (g n - P)
      = (g n + g (n + 1) - 2 * P) * (g (n + 1) - g n) := by grind
  rw [a] at e1
  rw [b] at e2
  grind

/-- **The nadir bound holds for every step length**: `k M w^2 ≤ P^2` along the whole run. -/
theorem gov_steps_nadir {M D k h P : K} {w g : Nat → K} (hD : 0 ≤ D) (hk : 0 ≤ k) (hh : 0 ≤ h)
    (S : GovSteps M D k h P w g) (n : Nat) : k * M * (w n * w n) ≤ P * P := by
  have : k * M * (w n * w n) + (g n - P) * (g n - P) ≤ P * P := by
    induction n with
    | zero => rw [S.rest.1, S.rest.2]; grind
    | succ n ih =>
      rw [gov_energy_step S n]
      have := mul_nonneg (mul_nonneg (mul_nonneg hh hk) hD) (sq_nonneg ((w n + w (n + 1)) / 2))
      grind
  have := sq_nonneg (g n - P)
  grind

/-- One midpoint step, solved. -/
def govNext (M D k h P : K) (s : K × K) : K × K :=
  let a := (4 * M * s.1 + 2 * h * (s.2 - P)) / (4 * M + 2 * h * D + h * h * k)
  (2 * a - s.1, s.2 - h * k * a)
def govRun (M D k h P : K) : Nat → K × K
  | 0 => (0, 0)
  | n + 1 => govNext M D k h P (govRun M D k h P n)

/-- The computed run is the only one. -/
theorem govRun_unique {M D k h P : K} {w g : Nat → K} (nz : 4 * M + 2 * h * D + h * h * k ≠ 0)
    (S : GovSteps M D k h P w g) : ∀ n, govRun M D k h P n = (w n, g n)
  | 0 => by rw [S.rest.1, S.rest.2]; rfl
  | n + 1 => by
    show govNext M D k h P (govRun M D k h P n) = _
    rw [govRun_unique nz S n]
    have a := S.swing n
    have b := S.act n
    have m : (4 * M * w n + 2 * h * (g n - P)) / (4 * M + 2 * h * D + h * h * k) = (w n + w (n + 1)) / 2 := by
      have : g (n + 1) = g n - h * k * ((w n + w (n + 1)) / 2) := by grind
      rw [this] at a
      have : 4 * M * w n + 2 * h * (g n - P) = (4 * M + 2 * h * D + h * h * k) * ((w n + w (n + 1)) / 2) := by grind
      rw [this]; grind
    simp only [govNext, m, Prod.mk.injEq]
    constructor <;> grind
end
end GridResilience
