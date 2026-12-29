import RigidityCollapse.Column
/-
The cusp potential `V(x) = x⁴/4 - a x²/2 - b x`: number of equilibria, stability, barriers, and the energy
released when an equilibrium disappears.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

section Cusp
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

def cuspV (a b x : K) : K := x * x * (x * x) / 4 - a / 2 * (x * x) - b * x
/-- `V'(x) = x³ - a x - b`. -/
def cuspF (a b x : K) : K := x * x * x - a * x - b
/-- `4 a³ - 27 b²`. -/
def disc (a b : K) : K := 4 * (a * a * a) - 27 * (b * b)

/-- Exact Taylor expansion, which identifies `cuspF` as the derivative of `cuspV`. -/
theorem cusp_expand (a b x h : K) : cuspV a b (x + h) = cuspV a b x + cuspF a b x * h
    + (3 * (x * x) - a) / 2 * (h * h) + x * (h * h * h) + h * h * (h * h) / 4 := by
  unfold cuspV cuspF; grind

theorem cuspF_sub (a b x y : K) :
    cuspF a b y - cuspF a b x = (y - x) * (x * x + x * y + y * y - a) := by unfold cuspF; grind

/-- **`V'` is strictly increasing exactly when `a ≤ 0`.** For `a > 0` it is not monotone, even where it has a
single root. -/
theorem cuspF_mono_iff (a b : K) : (∀ x y, x < y → cuspF a b x < cuspF a b y) ↔ a ≤ 0 := by
  constructor
  · intro h
    rcases lt_or_le 0 a with p | p
    · exfalso
      have q : 0 < a + 1 := by grind
      have r0 := div_pos p q
      have hr := mul_div_self (b := a) q
      have r1 : a / (a + 1) < 1 := by rw [div_lt_iff q]; grind
      generalize a / (a + 1) = r at *
      have := h (-r) r (by grind)
      have := cuspF_sub a b (-r) r
      have := mul_pos r0 (show 0 < a - r * r by have := mul_pos r0 (show 0 < 1 - r by grind); have := mul_pos r0 p; grind)
      grind
    · exact p
  · intro p x y l
    have e := cuspF_sub a b x y
    have s := sq_nonneg (x + y)
    have t := sq_pos (show y - x ≠ 0 by grind)
    have := mul_pos (show 0 < y - x by grind) (show 0 < x * x + x * y + y * y - a by grind)
    grind

/-- Two different equilibria determine the parameters and the third equilibrium `-x - y`. -/
theorem two_roots {a b x y : K} (hx : cuspF a b x = 0) (hy : cuspF a b y = 0) (ne : x ≠ y) :
    a = x * x + x * y + y * y ∧ b = -(x * y * (x + y)) := by
  have e := cuspF_sub a b x y
  have : a = x * x + x * y + y * y := by
    have : (y - x) * (x * x + x * y + y * y - a) = 0 := by grind
    have : y - x ≠ 0 := by grind
    grind
  exact ⟨this, by unfold cuspF at hx; grind⟩

/-- **The discriminant is the squared product of root differences.** -/
theorem disc_eq {a b x y : K} (hx : cuspF a b x = 0) (hy : cuspF a b y = 0) (ne : x ≠ y) :
    disc a b = ((x - y) * (x + 2 * y) * (2 * x + y)) * ((x - y) * (x + 2 * y) * (2 * x + y)) := by
  obtain ⟨ha, hb⟩ := two_roots hx hy ne
  subst ha; subst hb; unfold disc; grind

/-- **One equilibrium at most** when `4 a³ < 27 b²` or `a ≤ 0`. -/
theorem unique_equilibrium {a b x y : K} (h : disc a b < 0 ∨ a ≤ 0) (hx : cuspF a b x = 0) (hy : cuspF a b y = 0) :
    x = y := by
  refine Classical.byContradiction fun ne => ?_
  rcases h with h | h
  · rw [disc_eq hx hy ne] at h
    have := sq_nonneg ((x - y) * (x + 2 * y) * (2 * x + y)); grind
  · have m := (cuspF_mono_iff a b).2 h
    rcases lt_or_le x y with l | l
    · have := m x y l; grind
    · have := m y x (by grind); grind

/-- **On the wall.** For `4 a³ = 27 b²` and `a > 0` there are exactly two equilibria: a double one at
`-3 b / (2 a)` and a simple one at `3 b / a`. -/
theorem wall_equilibria {a b : K} (ha : 0 < a) (h : disc a b = 0) (x : K) :
    (cuspF a b x = 0 ↔ x = -(3 * b / (2 * a)) ∨ x = 3 * b / a) ∧ -(3 * b / (2 * a)) ≠ 3 * b / a := by
  have a0 : a ≠ 0 := by grind
  have hr := mul_div_self (b := 3 * b) (show 0 < 2 * a by grind)
  have e : 3 * b / a = 2 * (3 * b / (2 * a)) := by grind
  rw [e]
  generalize 3 * b / (2 * a) = r at *
  have hb : b = 2 * a * r / 3 := by grind
  have ar : a = 3 * (r * r) := by
    subst hb; unfold disc at h
    have : 4 * (a * a) * (a - 3 * (r * r)) = 0 := by grind
    have : 4 * (a * a) ≠ 0 := by grind
    grind
  have br : b = 2 * (r * r * r) := by grind
  have r0 : r ≠ 0 := by rintro rfl; grind
  have f : cuspF a b x = (x + r) * (x + r) * (x - 2 * r) := by subst br; subst ar; unfold cuspF; grind
  rw [f]
  refine ⟨⟨fun z => ?_, ?_⟩, by grind⟩
  · by_cases p : x + r = 0
    · left; grind
    · right
      have : (x + r) * (x + r) ≠ 0 := by grind
      grind
  · rintro (rfl | rfl) <;> grind

/-! ### Inside the wall -/

/-- **Rational separating points.** For `4 a³ > 27 b²` there are explicit points where `V'` has the signs
`-, +, -, +`. For `b ≠ 0` the inner points are `± 3 |b| / (2 a)`. No root is needed. -/
theorem sign_chain {a b : K} (h : 0 < disc a b) :
    0 < a ∧ ∃ r M, 0 < r ∧ r < M ∧ cuspF a b (-M) < 0 ∧ 0 < cuspF a b (-r) ∧ cuspF a b r < 0 ∧ 0 < cuspF a b M := by
  have ha : 0 < a := by
    rcases lt_or_le 0 a with p | p
    · exact p
    · exfalso
      have := mul_nonneg (show 0 ≤ -a by grind) (sq_nonneg a)
      have := sq_nonneg b
      unfold disc at h; grind
  refine ⟨ha, ?_⟩
  -- it is enough to have `β = |b|` below `r (a - r²)`
  have key : ∀ β r : K, 0 ≤ β → b ≤ β → -β ≤ b → 0 < r → β < r * (a - r * r) →
      ∃ r M, 0 < r ∧ r < M ∧ cuspF a b (-M) < 0 ∧ 0 < cuspF a b (-r) ∧ cuspF a b r < 0 ∧ 0 < cuspF a b M := by
    intro β r b0 b1 b2 r0 q
    have M1 := mul_nonneg (show 0 ≤ a + β by grind) (show 0 ≤ a + β + 1 by grind)
    have M2 := mul_nonneg (show 0 ≤ a + β by grind) (show 0 ≤ (a + β + 1) * (a + β + 1) - a by grind)
    have ra : r * r < a := by
      have := pos_of_mul_pos r0 (show 0 < r * (a - r * r) by grind); grind
    refine ⟨r, a + β + 1, r0, ?_, ?_, ?_, ?_, ?_⟩
    · rcases lt_or_le r (a + β + 1) with p | p
      · exact p
      · have := mul_nonneg (show 0 ≤ r - (a + β + 1) by grind) (show 0 ≤ r + (a + β + 1) by grind); grind
    all_goals unfold cuspF; grind
  by_cases b0 : b = 0
  · have q : 0 < a + 1 := by grind
    have r0 := div_pos ha q
    have hr := mul_div_self (b := a) q
    have r1 : a / (a + 1) < 1 := by rw [div_lt_iff q]; grind
    generalize a / (a + 1) = r at *
    refine key 0 r (Std.le_refl _) (by grind) (by grind) r0 (mul_pos r0 ?_)
    have := mul_pos r0 (show 0 < 1 - r by grind); have := mul_pos r0 ha; grind
  · have abs : ∃ β, 0 < β ∧ b ≤ β ∧ -β ≤ b ∧ β * β = b * b := by
      rcases lt_or_le 0 b with p | p
      · exact ⟨b, p, by grind, by grind, rfl⟩
      · exact ⟨-b, by grind, by grind, by grind, by grind⟩
    obtain ⟨β, β0, β1, β2, sq⟩ := abs
    have a2 : 0 < 2 * a := by grind
    have r0 := div_pos (show 0 < 3 * β by grind) a2
    have hr := mul_div_self (b := 3 * β) a2
    generalize 3 * β / (2 * a) = r at *
    refine key β r (by grind) β1 β2 r0 ?_
    -- `8 a³ (r (a - r²) - β) = β (4 a³ - 27 b²)`
    have pos := mul_pos β0 h
    have cube := mul_pos ha (mul_pos ha ha)
    have e : 8 * (a * (a * a)) * (r * (a - r * r) - β) = β * disc a b := by
      unfold disc; rw [← sq]
      have h1 : 8 * (a * (a * a)) * (r * (a - r * r) - β)
        = 4 * (a * a * a) * (2 * a * r) - 2 * a * r * (2 * a * r) * (2 * a * r) - 8 * (a * (a * a)) * β := by grind
      rw [h1, hr]; grind
    have := pos_of_mul_pos (show 0 < 8 * (a * (a * a)) by grind) (by rw [e]; exact pos)
    grind

/-- The root property of cubics: a sign change from minus to plus contains a root. The real numbers have it, the
rationals do not. -/
def CubicRoots (K : Type) [Field K] [LE K] [LT K] : Prop :=
  ∀ a b x y : K, x < y → cuspF a b x < 0 → 0 < cuspF a b y → ∃ z, x < z ∧ z < y ∧ cuspF a b z = 0

theorem cuspF_flip (a b x : K) : cuspF a (-b) (-x) = -cuspF a b x := by unfold cuspF; grind

/-- With three equilibria the derivative factors. -/
theorem three_factor {a b x y : K} (hx : cuspF a b x = 0) (hy : cuspF a b y = 0) (ne : x ≠ y) (t : K) :
    cuspF a b t = (t - x) * (t - y) * (t + x + y) := by
  obtain ⟨ha, hb⟩ := two_roots hx hy ne
  subst ha; subst hb; unfold cuspF; grind

/-- **Three equilibria exactly** when `4 a³ > 27 b²`, over any ordered field with the root property. -/
theorem three_equilibria (R : CubicRoots K) {a b : K} (h : 0 < disc a b) :
    ∃ x y z, x < y ∧ y < z ∧ x + y + z = 0 ∧ ∀ t, cuspF a b t = 0 ↔ t = x ∨ t = y ∨ t = z := by
  obtain ⟨_, r, M, r0, rM, s1, s2, s3, s4⟩ := sign_chain h
  obtain ⟨x, _, x2, hx⟩ := R a b (-M) (-r) (by grind) s1 s2
  obtain ⟨z, z1, _, hz⟩ := R a b r M rM s3 s4
  -- the third root is `-x - z`, and the signs at `-r` and `r` place it between the other two
  have f := three_factor hx hz (by grind)
  have y1 : -r < -x - z := by
    have := pos_of_mul_pos (mul_pos (show 0 < -r - x by grind) (show 0 < z - -r by grind))
      (show 0 < (-r - x) * (z - -r) * -(-r + x + z) by have := f (-r); grind)
    grind
  have y2 : -x - z < r := by
    have := pos_of_mul_pos (mul_pos (show 0 < r - x by grind) (show 0 < z - r by grind))
      (show 0 < (r - x) * (z - r) * (r + x + z) by have := f r; grind)
    grind
  refine ⟨x, -x - z, z, by grind, by grind, by grind, fun t => ?_⟩
  rw [f t, show t + x + z = t - (-x - z) by grind]
  constructor
  · intro e
    by_cases p : t = x
    · exact .inl p
    · by_cases q : t = z
      · exact .inr (.inr q)
      · right; left
        have : t - x ≠ 0 := by grind
        have : t - z ≠ 0 := by grind
        have : (t - x) * (t - z) ≠ 0 := by grind
        grind
  · rintro (rfl | rfl | rfl) <;> grind

/-- **One equilibrium exactly** when `4 a³ < 27 b²` or `a ≤ 0`. -/
theorem one_equilibrium (R : CubicRoots K) {a b : K} (h : disc a b < 0 ∨ a ≤ 0) :
    ∃ x, ∀ t, cuspF a b t = 0 ↔ t = x := by
  -- far enough out the cubic term wins on both sides
  obtain ⟨M, M0, m1, m2⟩ : ∃ M, 0 < M ∧ cuspF a b (-M) < 0 ∧ 0 < cuspF a b M := by
    have := sq_nonneg a; have := sq_nonneg b
    have sa := sq_nonneg (a - 1); have sb := sq_nonneg (b - 1)
    have sa' := sq_nonneg (a + 1); have sb' := sq_nonneg (b + 1)
    have A : a ≤ a * a + 1 := by grind
    have B : b ≤ b * b + 1 := by grind
    have B' : -(b * b + 1) ≤ b := by grind
    have p : 0 ≤ a * a + b * b + 2 := by grind
    have q : a * a + b * b + 3 ≤ (a * a + b * b + 3) * (a * a + b * b + 3) := by
      have := mul_nonneg (show 0 ≤ a * a + b * b + 3 by grind) p; grind
    have r := mul_nonneg p (show 0 ≤ (a * a + b * b + 3) * (a * a + b * b + 3) - a by grind)
    refine ⟨a * a + b * b + 3, by grind, ?_, ?_⟩ <;> unfold cuspF <;> grind
  obtain ⟨x, _, _, hx⟩ := R a b (-M) M (by grind) m1 m2
  exact ⟨x, fun t => ⟨fun ht => unique_equilibrium h ht hx, fun e => e ▸ hx⟩⟩

/-! ### Stability -/

/-- `x` is a strict local minimum of `f`. -/
def LocalMin (f : K → K) (x : K) : Prop := ∃ δ, 0 < δ ∧ ∀ y, y ≠ x → -δ < y - x → y - x < δ → f x < f y

/-- A step small enough for finitely many bounds. -/
theorem small_step {c C δ : K} (hc : 0 < c) (hC : 0 ≤ C) (hδ : 0 < δ) : ∃ t, 0 < t ∧ t < 1 ∧ t < δ ∧ t * C < c := by
  have D : 0 < 2 * (C + 1) := by grind
  have e := div_pos hc D
  have e' := mul_div_self (b := c) D
  generalize c / (2 * (C + 1)) = q at *
  have w : ∀ t, 0 < t → t ≤ q → t * C < c := fun t t0 tq => by
    have := mul_nonneg hC (show 0 ≤ q - t by grind); grind
  rcases lt_or_le q (1 / 2) with p | p
  · rcases lt_or_le q (δ / 2) with r | r
    · exact ⟨q, e, by grind, by grind, w q e (Std.le_refl _)⟩
    · exact ⟨δ / 2, by grind, by grind, by grind, w _ (by grind) r⟩
  · rcases lt_or_le (1 / 2) (δ / 2) with r | r
    · exact ⟨1 / 2, by grind, by grind, by grind, w _ (by grind) p⟩
    · exact ⟨δ / 2, by grind, by grind, by grind, w _ (by grind) (by grind)⟩

/-- Energy difference to an equilibrium, factored. -/
theorem cusp_from_equilibrium {a b x : K} (h : cuspF a b x = 0) (y : K) : cuspV a b y - cuspV a b x
    = (y - x) * (y - x) / 4 * ((y + x) * (y + x) + 2 * (x * x) - 2 * a) := by
  have : b = x * x * x - a * x := by unfold cuspF at h; grind
  subst this; unfold cuspV; grind

/-- Positive stiffness `3 x² - a` makes an equilibrium a strict local minimum. -/
theorem stable_of_stiff {a b x : K} (h : cuspF a b x = 0) (s : a < 3 * (x * x)) : LocalMin (cuspV a b) x := by
  have x2 := sq_nonneg x
  obtain ⟨t, t0, _, _, t2⟩ := small_step (c := 3 * (x * x) - a) (C := 4 * (x * x) + 2) (δ := 1)
    (by grind) (by grind) (by grind)
  refine ⟨t, t0, fun y n l u => ?_⟩
  have e := cusp_from_equilibrium h y
  have q := sq_pos (show y - x ≠ 0 by grind)
  -- `(y + x)² ≥ 4 x² - t (4 x² + 1)` since `(y + x) = 2 x + (y - x)`
  have p1 := mul_nonneg (show 0 ≤ t - (y - x) by grind) (sq_nonneg (2 * x - 1))
  have p2 := mul_nonneg (show 0 ≤ t + (y - x) by grind) (sq_nonneg (2 * x + 1))
  have := mul_pos q (show 0 < (y + x) * (y + x) + 2 * (x * x) - 2 * a by grind)
  grind

/-- Negative stiffness makes it a strict local maximum. -/
theorem unstable_of_soft {a b x : K} (h : cuspF a b x = 0) (s : 3 * (x * x) < a) :
    LocalMin (fun y => -cuspV a b y) x := by
  have x2 := sq_nonneg x
  obtain ⟨t, t0, t1, _, t2⟩ := small_step (c := a - 3 * (x * x)) (C := 4 * (x * x) + 2) (δ := 1)
    (by grind) (by grind) (by grind)
  refine ⟨t, t0, fun y n l u => ?_⟩
  have e := cusp_from_equilibrium h y
  have q := sq_pos (show y - x ≠ 0 by grind)
  have p1 := mul_nonneg (show 0 ≤ t - (y - x) by grind) (sq_nonneg (2 * x + 1))
  have p2 := mul_nonneg (show 0 ≤ t + (y - x) by grind) (sq_nonneg (2 * x - 1))
  have p3 := mul_nonneg (show 0 ≤ t - (y - x) by grind) (show 0 ≤ t + (y - x) by grind)
  have p4 := mul_pos t0 (show 0 < 1 - t by grind)
  have := mul_pos q (show 0 < 2 * a - 2 * (x * x) - (y + x) * (y + x) by grind)
  grind

/-- A local minimum is an equilibrium. -/
theorem equilibrium_of_min {a b x : K} (h : LocalMin (cuspV a b) x) : cuspF a b x = 0 := by
  refine Classical.byContradiction fun n => ?_
  obtain ⟨δ, δ0, h⟩ := h
  have ff := sq_pos n
  have g0 := sq_nonneg (cuspF a b x)
  -- move against the slope by a small step
  have bound : ∀ s : K, s * s = 1 → 0 < s * cuspF a b x → False := by
    intro s s1 sf
    have c1 := sq_nonneg (3 * (x * x) - a); have c2 := sq_nonneg x
    obtain ⟨t, t0, t1, t2, t3⟩ := small_step (c := s * cuspF a b x)
      (C := (3 * (x * x) - a) * (3 * (x * x) - a) + x * x + 3) sf (by grind) δ0
    have ss : s = 1 ∨ s = -1 := by
      by_cases e : s = 1
      · exact .inl e
      · right
        have : (s - 1) * (s + 1) = 0 := by grind
        have : s - 1 ≠ 0 := by grind
        grind
    have m := h (x + -(s * t)) (by rcases ss with rfl | rfl <;> grind) (by rcases ss with rfl | rfl <;> grind)
      (by rcases ss with rfl | rfl <;> grind)
    rw [cusp_expand] at m
    -- drop: `-t (s F) + t² (3 x² - a) / 2 - s t³ x + t⁴ / 4`
    have e : cuspF a b x * -(s * t) + (3 * (x * x) - a) / 2 * (-(s * t) * -(s * t)) + x * (-(s * t) * -(s * t) * -(s * t))
        + -(s * t) * -(s * t) * (-(s * t) * -(s * t)) / 4
        = t * (-(s * cuspF a b x) + t * ((3 * (x * x) - a) / 2 - s * t * x + t * t / 4)) := by
      rw [show -(s * t) * -(s * t) = t * t * (s * s) by grind, s1]; grind
    have tt := mul_pos t0 (show 0 < 1 - t by grind)
    have k : (3 * (x * x) - a) / 2 - s * t * x + t * t / 4
        ≤ (3 * (x * x) - a) * (3 * (x * x) - a) + x * x + 3 := by
      have k1 := sq_nonneg (3 * (x * x) - a - 1)
      have k2 := sq_nonneg (s * t + x)
      have k3 : s * t * (s * t) = t * t := by rw [show s * t * (s * t) = t * t * (s * s) by grind, s1]; grind
      grind
    have := mul_le_mul_left (Std.le_of_lt t0) k
    have := mul_pos t0 (show 0 < s * cuspF a b x - t * ((3 * (x * x) - a) / 2 - s * t * x + t * t / 4) by grind)
    grind
  rcases lt_or_le 0 (cuspF a b x) with p | p
  · exact bound 1 (by grind) (by grind)
  · exact bound (-1) (by grind) (by grind)

/-- A local minimum that is not the only equilibrium has positive stiffness. -/
theorem stiff_of_min {a b x : K} (h : LocalMin (cuspV a b) x) : a < 3 * (x * x) ∨ (x = 0 ∧ a = 0) := by
  have e := equilibrium_of_min h
  rcases lt_or_le a (3 * (x * x)) with p | p
  · exact .inl p
  · right
    obtain ⟨δ, δ0, h⟩ := h
    have clash : ∀ y, y ≠ x → -δ < y - x → y - x < δ → 0 < (y + x) * (y + x) + 2 * (x * x) - 2 * a := fun y n l u => by
      have := h y n l u
      have e := cusp_from_equilibrium e y
      exact pos_of_mul_pos (sq_pos (show y - x ≠ 0 by grind)) (by grind)
    have step : ∀ s : K, x = 0 ∨ x * s < 0 → s * s = 1 → x = 0 ∧ a = 0 := by
      intro s xs s1
      by_cases x0 : x = 0
      · subst x0
        by_cases a0 : a = 0
        · exact ⟨rfl, a0⟩
        · exfalso
          obtain ⟨t, t0, t1, t2, t3⟩ := small_step (c := a) (C := 1) (δ := δ) (by grind) (by grind) δ0
          have := clash t (by grind) (by grind) (by grind)
          have := mul_pos t0 (show 0 < 1 - t by grind); grind
      · exfalso
        have xs := xs.resolve_left x0
        obtain ⟨t, t0, t1, t2, t3⟩ := small_step (c := -(4 * (x * s))) (C := 1) (δ := δ) (by grind) (by grind) δ0
        have ss : s = 1 ∨ s = -1 := by
          by_cases e : s = 1
          · exact .inl e
          · right
            have : (s - 1) * (s + 1) = 0 := by grind
            have : s - 1 ≠ 0 := by grind
            grind
        have m := clash (x + s * t) (by rcases ss with rfl | rfl <;> grind) (by rcases ss with rfl | rfl <;> grind)
          (by rcases ss with rfl | rfl <;> grind)
        have := mul_pos t0 (show 0 < -(4 * (x * s)) - t by grind)
        have k3 : s * t * (s * t) = t * t := by rw [show s * t * (s * t) = t * t * (s * s) by grind, s1]; grind
        grind
    rcases lt_or_le 0 x with q | q
    · exact step (-1) (.inr (by grind)) (by grind)
    · by_cases x0 : x = 0
      · exact step 1 (.inl x0) (by grind)
      · exact step 1 (.inr (by grind)) (by grind)

/-- Stiffness at three ordered equilibria: positive, negative, positive. -/
theorem stiffness_signs {a b x y z : K} (hx : cuspF a b x = 0) (hy : cuspF a b y = 0) (xy : x < y) (yz : y < z)
    (s : x + y + z = 0) : a < 3 * (x * x) ∧ 3 * (y * y) < a ∧ a < 3 * (z * z) := by
  obtain ⟨ha, _⟩ := two_roots hx hy (by grind)
  have p := mul_pos (show 0 < y - x by grind) (show 0 < z - x by grind)
  have q := mul_pos (show 0 < y - x by grind) (show 0 < z - y by grind)
  have r := mul_pos (show 0 < z - x by grind) (show 0 < z - y by grind)
  have : z = -x - y := by grind
  subst this; subst ha
  refine ⟨by grind, by grind, by grind⟩

/-- **Two wells exactly when `4 a³ > 27 b²`.** -/
theorem double_well_iff (R : CubicRoots K) (a b : K) :
    (∃ x z, x < z ∧ LocalMin (cuspV a b) x ∧ LocalMin (cuspV a b) z) ↔ 0 < disc a b := by
  constructor
  · rintro ⟨x, z, xz, hx, hz⟩
    have ex := equilibrium_of_min hx
    have ez := equilibrium_of_min hz
    have ne : x ≠ z := by grind
    obtain ⟨ha, _⟩ := two_roots ex ez ne
    rw [disc_eq ex ez ne]
    refine sq_pos ?_
    have big : 0 < a := by
      have h1 := sq_nonneg (x + z); have h2 := sq_pos (show x - z ≠ 0 by grind); grind
    have sx := (stiff_of_min hx).resolve_right (by grind)
    have sz := (stiff_of_min hz).resolve_right (by grind)
    have n1 : x + 2 * z ≠ 0 := fun e => by
      have : x = -2 * z := by grind
      subst this; grind
    have n2 : 2 * x + z ≠ 0 := fun e => by
      have : z = -2 * x := by grind
      subst this; grind
    have : x - z ≠ 0 := by grind
    have : (x - z) * (x + 2 * z) ≠ 0 := by grind
    grind
  · intro h
    obtain ⟨x, y, z, xy, yz, s, all⟩ := three_equilibria R h
    have hx := (all x).2 (.inl rfl); have hy := (all y).2 (.inr (.inl rfl)); have hz := (all z).2 (.inr (.inr rfl))
    have ⟨s1, _, s3⟩ := stiffness_signs hx hy xy yz s
    exact ⟨x, z, by grind, stable_of_stiff hx s1, stable_of_stiff hz s3⟩

/-! ### Barriers and the snap -/

/-- **Energy gap between two equilibria**, in terms of the third: `4 (V x - V y) = (x - y)³ z`. -/
theorem energy_gap {a b x y : K} (hx : cuspF a b x = 0) (hy : cuspF a b y = 0) (ne : x ≠ y) :
    4 * (cuspV a b x - cuspV a b y) = (x - y) * (x - y) * (x - y) * -(x + y) := by
  obtain ⟨ha, hb⟩ := two_roots hx hy ne
  subst ha; subst hb; unfold cuspV; grind

/-- The middle equilibrium is a barrier above both wells. -/
theorem barrier_above {a b x y z : K} (hx : cuspF a b x = 0) (hy : cuspF a b y = 0) (hz : cuspF a b z = 0)
    (xy : x < y) (yz : y < z) (s : x + y + z = 0) : cuspV a b x < cuspV a b y ∧ cuspV a b z < cuspV a b y := by
  have g1 := energy_gap hy hx (by grind)
  have g2 := energy_gap hy hz (by grind)
  have c1 := mul_pos (mul_pos (mul_pos (show 0 < y - x by grind) (show 0 < y - x by grind)) (show 0 < y - x by grind))
    (show 0 < z by grind)
  have c2 := mul_pos (mul_pos (mul_pos (show 0 < z - y by grind) (show 0 < z - y by grind)) (show 0 < z - y by grind))
    (show 0 < -x by grind)
  rw [show -(y + x) = z by grind] at g1
  rw [show -(y + z) = x by grind] at g2
  grind

/-- At the wall `a = 3 r²`, `b = 2 r³` the double equilibrium `-r` meets the far one at `2 r`. -/
theorem fold_factor (r x : K) : cuspF (3 * (r * r)) (2 * (r * r * r)) x = (x + r) * (x + r) * (x - 2 * r) := by
  unfold cuspF; grind

/-- **Energy released by the snap.** From `-r` to `2 r` the potential drops by `27 r⁴ / 4 = 3 a² / 4`. -/
theorem fold_release (r : K) : cuspV (3 * (r * r)) (2 * (r * r * r)) (-r) - cuspV (3 * (r * r)) (2 * (r * r * r)) (2 * r)
    = 27 * (r * r * (r * r)) / 4 ∧ 27 * (r * r * (r * r)) / 4 = 3 * (3 * (r * r) * (3 * (r * r))) / 4 := by
  unfold cuspV; constructor <;> grind

/-- **Discontinuous jump.** At the wall `-r` is an equilibrium. For any larger `b`, however close, every
equilibrium lies beyond `2 r`, a distance of more than `3 r` away. -/
theorem snap_through {r b x : K} (hb : 2 * (r * r * r) < b) (hx : cuspF (3 * (r * r)) b x = 0) :
    cuspF (3 * (r * r)) (2 * (r * r * r)) (-r) = 0 ∧ 2 * r < x ∧ 3 * r < x - -r := by
  have f := fold_factor r x
  have e : cuspF (3 * (r * r)) b x = (x + r) * (x + r) * (x - 2 * r) - (b - 2 * (r * r * r)) := by
    rw [← f]; unfold cuspF; grind
  have l : 2 * r < x := by
    rcases lt_or_le (2 * r) x with p | p
    · exact p
    · have := mul_nonneg (sq_nonneg (x + r)) (show 0 ≤ 2 * r - x by grind); grind
  exact ⟨by rw [fold_factor]; grind, l, by grind⟩

/-- Just inside the wall the left equilibrium is still there: `V'` changes sign on `(-2 r, -r)`. -/
theorem before_snap {r b : K} (hb : b < 2 * (r * r * r)) (hb' : -(2 * (r * r * r)) < b) :
    cuspF (3 * (r * r)) b (-(2 * r)) < 0 ∧ 0 < cuspF (3 * (r * r)) b (-r) ∧ 0 < disc (3 * (r * r)) b := by
  have d := mul_pos (show 0 < 2 * (r * r * r) - b by grind) (show 0 < 2 * (r * r * r) + b by grind)
  refine ⟨by unfold cuspF; grind, by unfold cuspF; grind, by unfold disc; grind⟩

/-- **A buckling column is a cusp.** Two links with a side support of potential `c x⁴ / 4` and a side force `f` have
the energy `c V(x)` with `a = 2 (P - Pc) / (c L)`, `Pc = 2 k / L`, and `b = f / c`. -/
theorem column_is_cusp {k L P c f : K} (hL : 0 < L) (hc : 0 < c) {x : Nat → K} (h : Held 1 x) :
    column k L P 1 straight x + c / 4 * (x 1 * x 1 * (x 1 * x 1)) - f * x 1
      = c * cuspV (2 * (P - 2 * k / L) / (c * L)) (f / c) (x 1) := by
  have : L ≠ 0 := by grind
  have : c ≠ 0 := by grind
  rw [two_link_energy hL h]; unfold cuspV
  generalize x 1 = y
  have e1 : c * (2 * (P - 2 * k / L) / (c * L) / 2 * (y * y)) = (P - 2 * k / L) / L * (y * y) := by grind
  have e2 : c * (f / c * y) = f * y := by grind
  rw [show c * (y * y * (y * y) / 4 - 2 * (P - 2 * k / L) / (c * L) / 2 * (y * y) - f / c * y)
    = c / 4 * (y * y * (y * y)) - c * (2 * (P - 2 * k / L) / (c * L) / 2 * (y * y)) - c * (f / c * y) by grind, e1, e2]
  grind

end Cusp
end RigidityCollapse
