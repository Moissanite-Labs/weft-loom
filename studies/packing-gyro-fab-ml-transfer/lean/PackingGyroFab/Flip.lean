import PackingGyroFab.Rigid
/-
Exact motions: the flip from one end of the middle axis to the other, the steady turning of a symmetric top,
bodies made of point masses, and what friction does not guarantee.
-/
namespace PackingGyroFab
open Lean.Grind

section Flip
variable {K : Type} [Field K] [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K]

/-- `f` has derivative `s` at `u`: for all steps `|h| ≤ 1` the linear approximation errs by at most `C h²`. -/
def Slope (f : K → K) (u s : K) : Prop := ∃ C, ∀ h, -1 ≤ h → h ≤ 1 →
  -(C * (h * h)) ≤ f (u + h) - f u - h * s ∧ f (u + h) - f u - h * s ≤ C * (h * h)

theorem Slope.scale {f : K → K} {u s : K} (h : Slope f u s) (c : K) : Slope (fun u => c * f u) u (c * s) := by
  obtain ⟨C, hC⟩ := h
  have h1 := hC 1 (by have := OrderedRing.zero_lt_one (R := K); grind) (Std.le_refl _)
  have hC0 : 0 ≤ C := by grind
  refine ⟨(1 + c * c) * C, fun h h2 h3 => ?_⟩
  obtain ⟨h4, h5⟩ := hC h h2 h3
  have hh := self_mul_nonneg h
  have hCh := OrderedRing.mul_nonneg hC0 hh
  have c1 := self_mul_nonneg (1 - c)
  have c2 := self_mul_nonneg (1 + c)
  have cc := self_mul_nonneg c
  have e : c * f (u + h) - c * f u - h * (c * s) = c * (f (u + h) - f u - h * s) := by grind
  rw [e]
  generalize f (u + h) - f u - h * s = d at *
  -- `|c| ≤ 1 + c²`
  have b1 := OrderedRing.mul_nonneg (a := 1 + c * c - c) (b := C * (h * h) + d) (by grind) (by grind)
  have b2 := OrderedRing.mul_nonneg (a := 1 + c * c + c) (b := C * (h * h) - d) (by grind) (by grind)
  have b3 := OrderedRing.mul_nonneg (a := 1 + c * c - c) (b := C * (h * h) - d) (by grind) (by grind)
  have b4 := OrderedRing.mul_nonneg (a := 1 + c * c + c) (b := C * (h * h) + d) (by grind) (by grind)
  constructor <;> grind

theorem slope_const (c u : K) : Slope (fun _ => c) u 0 :=
  ⟨0, fun h _ _ => by constructor <;> grind⟩

/-- `2u/(1+u²)` and `(u²-1)/(u²+1)`: rational forms of `1/cosh x` and `tanh x` for `u = e^x`. -/
def bell (u : K) : K := 2 * u / (1 + u * u)
def tilt (u : K) : K := (u * u - 1) / (1 + u * u)

theorem bell_tilt (u : K) : bell u * bell u + tilt u * tilt u = 1 := by
  have h : 1 + u * u ≠ 0 := by have := self_mul_nonneg u; have := OrderedRing.zero_lt_one (R := K); grind
  unfold bell tilt; grind

theorem quotient_bound {n e C : K} (hC : 0 ≤ C) (he : 1 ≤ e) (h1 : -C ≤ n) (h2 : n ≤ C) : -C ≤ n / e ∧ n / e ≤ C := by
  have h0 : 0 < e := by have := OrderedRing.zero_lt_one (R := K); grind
  have e1 : n / e * e = n := by grind
  have h3 := OrderedRing.mul_nonneg hC (b := e - 1) (by grind)
  constructor
  · rcases Classical.em (-C ≤ n / e) with h | h
    · exact h
    · have := OrderedRing.mul_pos (a := -C - n / e) (b := e) (by grind) h0; grind
  · rcases Classical.em (n / e ≤ C) with h | h
    · exact h
    · have := OrderedRing.mul_pos (a := n / e - C) (b := e) (by grind) h0; grind

theorem quotient_cancel {x y : K} (h : y ≠ 0) : x / y * y = x := by grind

/-- Clears three denominators at once. -/
theorem clear_three {A B s r p q D E h n N : K} (h1 : A * E = p) (h2 : B * D = q) (h3 : s * (D * D) = n)
    (h4 : r * (E * (D * D)) = N) (hD : D ≠ 0) (hE : E ≠ 0)
    (h5 : p * (D * D) - q * (D * E) - h * n * E = N * (h * h)) : A - B - h * s = r * (h * h) := by
  have e : (A - B - h * s) * (E * (D * D)) = r * (h * h) * (E * (D * D)) := by
    have : (A - B - h * s) * (E * (D * D)) = A * E * (D * D) - B * D * (D * E) - h * (s * (D * D)) * E := by grind
    rw [this, h1, h2, h3, h5, ← h4]; grind
  have hne : E * (D * D) ≠ 0 := by grind
  grind

theorem bell_slope (u : K) : Slope bell u (2 * (1 - u * u) / ((1 + u * u) * (1 + u * u))) := by
  have one := OrderedRing.zero_lt_one (R := K)
  have hu := self_mul_nonneg u
  have hD : 1 ≤ 1 + u * u := by grind
  have hDD : 1 ≤ (1 + u * u) * (1 + u * u) := by have := self_mul_nonneg (u * u); grind
  refine ⟨5 + 6 * (u * u) + u * u * (u * u), fun h h1 h2 => ?_⟩
  have hu' := self_mul_nonneg (u + h)
  have hE : 1 ≤ (1 + (u + h) * (u + h)) * ((1 + u * u) * (1 + u * u)) := by
    have := OrderedRing.mul_nonneg hu' (b := (1 + u * u) * (1 + u * u)) (by grind); grind
  have n0 : 1 + u * u ≠ 0 := by grind
  have n1 : 1 + (u + h) * (u + h) ≠ 0 := by grind
  have e : bell (u + h) - bell u - h * (2 * (1 - u * u) / ((1 + u * u) * (1 + u * u))) =
      (2 * (u * u * u) - 6 * u - 2 * h * (1 - u * u)) / ((1 + (u + h) * (u + h)) * ((1 + u * u) * (1 + u * u))) * (h * h) := by
    refine clear_three (p := 2 * (u + h)) (q := 2 * u) (n := 2 * (1 - u * u)) (D := 1 + u * u) (E := 1 + (u + h) * (u + h)) (N := 2 * (u * u * u) - 6 * u - 2 * h * (1 - u * u))
      (quotient_cancel n1) (quotient_cancel n0) (quotient_cancel (by grind)) (quotient_cancel (by grind)) n0 n1 (by grind)
  have hh := self_mul_nonneg h
  have k1 := self_mul_nonneg (u - 1)
  have k2 := self_mul_nonneg (u + 1)
  have k3 := OrderedRing.mul_nonneg hu k1
  have k4 := OrderedRing.mul_nonneg hu k2
  have k5 := OrderedRing.mul_nonneg (a := 1 - h) (by grind) hu
  have k6 := OrderedRing.mul_nonneg (a := 1 + h) (by grind) hu
  obtain ⟨b1, b2⟩ := quotient_bound (C := 5 + 6 * (u * u) + u * u * (u * u))
    (n := 2 * (u * u * u) - 6 * u - 2 * h * (1 - u * u)) (by have := self_mul_nonneg (u * u); grind) hE (by grind) (by grind)
  rw [e]
  have a1 := OrderedRing.mul_nonneg (Lean.Grind.OrderedAdd.sub_nonneg_iff.mpr b1) hh
  have a2 := OrderedRing.mul_nonneg (Lean.Grind.OrderedAdd.sub_nonneg_iff.mpr b2) hh
  constructor <;> grind

theorem tilt_slope (u : K) : Slope tilt u (4 * u / ((1 + u * u) * (1 + u * u))) := by
  have one := OrderedRing.zero_lt_one (R := K)
  have hu := self_mul_nonneg u
  have hDD : 1 ≤ (1 + u * u) * (1 + u * u) := by have := self_mul_nonneg (u * u); grind
  refine ⟨4 + 8 * (u * u), fun h h1 h2 => ?_⟩
  have hu' := self_mul_nonneg (u + h)
  have hE : 1 ≤ (1 + (u + h) * (u + h)) * ((1 + u * u) * (1 + u * u)) := by
    have := OrderedRing.mul_nonneg hu' (b := (1 + u * u) * (1 + u * u)) (by grind); grind
  have n0 : 1 + u * u ≠ 0 := by grind
  have n1 : 1 + (u + h) * (u + h) ≠ 0 := by grind
  have e : tilt (u + h) - tilt u - h * (4 * u / ((1 + u * u) * (1 + u * u))) =
      (2 - 6 * (u * u) - 4 * u * h) / ((1 + (u + h) * (u + h)) * ((1 + u * u) * (1 + u * u))) * (h * h) := by
    refine clear_three (p := (u + h) * (u + h) - 1) (q := u * u - 1) (n := 4 * u) (D := 1 + u * u) (E := 1 + (u + h) * (u + h)) (N := 2 - 6 * (u * u) - 4 * u * h)
      (quotient_cancel n1) (quotient_cancel n0) (quotient_cancel (by grind)) (quotient_cancel (by grind)) n0 n1 (by grind)
  have hh := self_mul_nonneg h
  have k1 := self_mul_nonneg (u - h)
  have k2 := self_mul_nonneg (u + h)
  have k3 := OrderedRing.mul_nonneg (a := 1 - h) (b := 1 + h) (by grind) (by grind)
  obtain ⟨b1, b2⟩ := quotient_bound (C := 4 + 8 * (u * u)) (n := 2 - 6 * (u * u) - 4 * u * h) (by grind) hE (by grind) (by grind)
  rw [e]
  have a1 := OrderedRing.mul_nonneg (Lean.Grind.OrderedAdd.sub_nonneg_iff.mpr b1) hh
  have a2 := OrderedRing.mul_nonneg (Lean.Grind.OrderedAdd.sub_nonneg_iff.mpr b2) hh
  constructor <;> grind

/-- The curve `P` runs along the field `G` when its parameter moves at the given speed: derivative times speed equals `G`. -/
def Follows (P : K → Vec3 K) (speed : K → K) (G : Vec3 K → Vec3 K) : Prop := ∀ u, ∃ s : Vec3 K,
  Slope (fun u => (P u).x) u s.x ∧ Slope (fun u => (P u).y) u s.y ∧ Slope (fun u => (P u).z) u s.z ∧
  s.smul (speed u) = G (P u)

/-- Amplitudes `a`, `c` in the first and third component, total momentum `l` and growth rate `r` of a flip. -/
structure FlipData (b : Body K) (a c l r : K) : Prop where
  pos : 0 < a ∧ 0 < c ∧ 0 < l ∧ 0 < r
  first : a * r = b.beta * l * c
  third : c * r = b.alpha * a * l
  second : l * r = (b.alpha + b.beta) * a * c

/-- The flip: `(a sech, l tanh, c sech)` with `u = e^(r t)`. -/
def flip (a c l : K) (u : K) : Vec3 K := ⟨a * bell u, l * tilt u, c * bell u⟩

/-- The flip is a motion of the free rigid body: with `du/dt = r u` it satisfies Euler's equations at every `u`. -/
theorem flip_is_motion {b : Body K} {a c l r : K} (h : FlipData b a c l r) :
    Follows (flip a c l) (fun u => r * u) b.euler := by
  intro u
  have hu := self_mul_nonneg u
  have one := OrderedRing.zero_lt_one (R := K)
  have n0 : 1 + u * u ≠ 0 := by grind
  refine ⟨⟨a * (2 * (1 - u * u) / ((1 + u * u) * (1 + u * u))), l * (4 * u / ((1 + u * u) * (1 + u * u))),
    c * (2 * (1 - u * u) / ((1 + u * u) * (1 + u * u)))⟩, (bell_slope u).scale a, (tilt_slope u).scale l, (bell_slope u).scale c, ?_⟩
  obtain ⟨_, h1, h2, h3⟩ := h
  have d1 : r * u * (2 * (1 - u * u) / ((1 + u * u) * (1 + u * u))) = -(r * (bell u * tilt u)) := by unfold bell tilt; grind
  have d2 : r * u * (4 * u / ((1 + u * u) * (1 + u * u))) = r * (bell u * bell u) := by unfold bell; grind
  rw [euler_components]
  ext <;> simp only [Vec3.smul, flip]
  · have : r * u * (a * (2 * (1 - u * u) / ((1 + u * u) * (1 + u * u)))) = a * (-(r * (bell u * tilt u))) := by rw [← d1]; grind
    rw [this]; unfold Body.beta at h1; grind
  · have : r * u * (l * (4 * u / ((1 + u * u) * (1 + u * u)))) = l * (r * (bell u * bell u)) := by rw [← d2]; grind
    rw [this]; unfold Body.alpha Body.beta at h3; grind
  · have : r * u * (c * (2 * (1 - u * u) / ((1 + u * u) * (1 + u * u)))) = c * (-(r * (bell u * tilt u))) := by rw [← d1]; grind
    rw [this]; unfold Body.alpha at h2; grind

theorem FlipData.relations {b : Body K} {a c l r : K} (h : FlipData b a c l r) (ho : b.Ordered) :
    b.alpha * (a * a) = b.beta * (c * c) ∧ r * r = b.alpha * b.beta * (l * l) ∧ l * l = a * a + c * c := by
  obtain ⟨⟨ha, hc, hl, hr⟩, h1, h2, h3⟩ := h
  have hac := OrderedRing.mul_pos ha hc
  have hlr := OrderedRing.mul_pos hl hr
  have cancel : ∀ {x y z : K}, 0 < z → x * z = y * z → x = y := fun hz h => by grind
  have r1 : b.alpha * (a * a) = b.beta * (c * c) := cancel hl (by grind)
  have r2 : r * r = b.alpha * b.beta * (l * l) := cancel hac (by grind)
  refine ⟨r1, r2, ?_⟩
  have := OrderedRing.mul_pos ho.alpha_pos (OrderedRing.mul_pos ha ha)
  have e1 : l * l * (r * a * c) = (a * a + c * c) * (r * a * c) := by grind
  exact cancel (OrderedRing.mul_pos (OrderedRing.mul_pos hr ha) hc) e1

/-- All points of the flip have momentum `l`, and they lie on the level of the middle axis. -/
theorem flip_level {b : Body K} {a c l r : K} (h : FlipData b a c l r) (ho : b.Ordered) (u : K) :
    momentum (flip a c l u) = l * l ∧ b.middle (flip a c l u) = 0 := by
  obtain ⟨r1, _, r3⟩ := h.relations ho
  have := bell_tilt u
  constructor
  · simp only [momentum, Vec3.dot, flip]; grind
  · rw [middle_eq]; simp only [flip]; grind

def Vec3.dist2 (p q : Vec3 K) : K := momentum (p.add (q.smul (-1)))

/-- Spin about the middle axis is unstable: for every `d > 0` some motion starts within squared distance `d` of spin `-l`
about this axis and later comes within squared distance `d` of the opposite spin `l`. -/
theorem middle_axis_flips {b : Body K} {a c l r : K} (h : FlipData b a c l r) (ho : b.Ordered) {d : K} (hd : 0 < d) :
    ∃ u v, 0 < u ∧ u < v ∧ (flip a c l u).dist2 ⟨0, -l, 0⟩ < d ∧ (flip a c l v).dist2 ⟨0, l, 0⟩ < d := by
  obtain ⟨_, _, r3⟩ := h.relations ho
  have hl := h.pos.2.2.1
  have one := OrderedRing.zero_lt_one (R := K)
  have hll := OrderedRing.mul_pos hl hl
  have low : ∀ u, (flip a c l u).dist2 ⟨0, -l, 0⟩ = 2 * (l * l) * (1 + tilt u) := by
    intro u; have := bell_tilt u
    simp only [Vec3.dist2, momentum, Vec3.dot, Vec3.add, Vec3.smul, flip]; grind
  have high : ∀ u, (flip a c l u).dist2 ⟨0, l, 0⟩ = 2 * (l * l) * (1 - tilt u) := by
    intro u; have := bell_tilt u
    simp only [Vec3.dist2, momentum, Vec3.dot, Vec3.add, Vec3.smul, flip]; grind
  have hs : 0 < 4 * (l * l) + d := by grind
  -- `u = d / (4 l² + d)` and `v = 1/u`
  obtain ⟨u, hu⟩ : ∃ u, u * (4 * (l * l) + d) = d := ⟨d / (4 * (l * l) + d), by grind⟩
  have u0 : 0 < u := by
    rcases Classical.em (0 < u) with h | h
    · exact h
    · have := OrderedRing.mul_nonneg (a := -u) (b := 4 * (l * l) + d) (by grind) (by grind); grind
  have u1 : u < 1 := by
    rcases Classical.em (u < 1) with h | h
    · exact h
    · have := OrderedRing.mul_nonneg (a := u - 1) (b := 4 * (l * l) + d) (by grind) (by grind); grind
  have huu := OrderedRing.mul_pos u0 u0
  have n0 : 1 + u * u ≠ 0 := by grind
  have small : 2 * (l * l) * (1 + tilt u) < d := by
    have e : (1 + tilt u) * (1 + u * u) = 2 * (u * u) := by unfold tilt; grind
    have e2 : 2 * (l * l) * (1 + tilt u) * (1 + u * u) = d * u - d * (u * u) := by
      have : 2 * (l * l) * (1 + tilt u) * (1 + u * u) = 2 * (l * l) * ((1 + tilt u) * (1 + u * u)) := by grind
      rw [this, e]; grind
    have q1 := OrderedRing.mul_pos hd (b := 1 - u) (by grind)
    have q2 := OrderedRing.mul_pos hd huu
    rcases Classical.em (2 * (l * l) * (1 + tilt u) < d) with h | h
    · exact h
    · have q3 := OrderedRing.mul_nonneg (a := 2 * (l * l) * (1 + tilt u) - d) (b := 1 + u * u) (by grind) (by grind)
      have q4 : (2 * (l * l) * (1 + tilt u) - d) * (1 + u * u) = d * u - d * (u * u) - d * (1 + u * u) := by
        rw [← e2]; grind
      rw [q4] at q3; grind
  have inv : tilt (1 / u) = -tilt u := by
    have h1 : 1 / u * u = 1 := by grind
    have n1 : 1 + 1 / u * (1 / u) ≠ 0 := by have := self_mul_nonneg (1 / u); grind
    unfold tilt; grind
  have uv : u < 1 / u := by
    have h1 : 1 / u * u = 1 := by grind
    have h2 := OrderedRing.mul_pos u0 (b := 1 - u) (by grind)
    rcases Classical.em (u < 1 / u) with h | h
    · exact h
    · have := OrderedRing.mul_nonneg (a := u - 1 / u) (b := u) (by grind) (by grind); grind
  exact ⟨u, 1 / u, u0, uv, by rw [low]; exact small, by rw [high, inv]; grind⟩

/-- Halfway through the flip the spin about the middle axis is zero and the excursion is complete. -/
theorem flip_halfway (a c l : K) : flip a c l 1 = ⟨a, 0, c⟩ := by
  have : (1 : K) + 1 * 1 ≠ 0 := by have := OrderedRing.zero_lt_one (R := K); grind
  ext <;> simp only [flip, bell, tilt] <;> grind

omit [Std.LawfulOrderLT K] in
/-- Every body with ordered moments has a flip as soon as the field contains the three square roots of
`α`, `β` and `α + β`. -/
theorem flip_exists (b : Body K) {x y z : K} (hx : 0 < x) (hy : 0 < y) (hz : 0 < z)
    (h1 : x * x = b.alpha) (h2 : y * y = b.beta) (h3 : z * z = b.alpha + b.beta) : FlipData b y x z (x * y * z) :=
  ⟨⟨hy, hx, hz, OrderedRing.mul_pos (OrderedRing.mul_pos hx hy) hz⟩, by rw [← h2]; grind, by rw [← h1]; grind, by rw [← h3]; grind⟩

/-! ## The symmetric top -/

/-- Two equal moments of inertia, `I1 = I2`. The spin about the third axis is constant, and the other two components turn
with the exact frequency `(1/I1 - 1/I3) L3`. -/
def turnRate (b : Body K) (L3 : K) : K := (1 / b.I1 - 1 / b.I3) * L3

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
theorem top_equations (b : Body K) (hs : b.I1 = b.I2) (L : Vec3 K) :
    b.euler L = ⟨-(turnRate b L.z * L.y), turnRate b L.z * L.x, 0⟩ := by
  rw [euler_components]; unfold turnRate; rw [← hs]; ext <;> grind

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- In terms of the spin `w3 = L3/I3` the frequency is `(I3 - I1)/I1 * w3`. -/
theorem turn_rate_spin (b : Body K) (h1 : b.I1 ≠ 0) (h3 : b.I3 ≠ 0) (L3 : K) :
    turnRate b L3 = (b.I3 - b.I1) / b.I1 * (L3 / b.I3) := by unfold turnRate; grind

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- The distance from the axis neither grows nor shrinks: its rate is zero for every state. -/
theorem top_neutral (b : Body K) (hs : b.I1 = b.I2) :
    Rate (fun L => L.x * L.x + L.y * L.y) b.euler (fun _ => 0) ∧ Rate (fun L => L.z) b.euler (fun _ => 0) := by
  constructor <;> intro L h <;> rw [top_equations b hs] <;> simp only [Vec3.add, Vec3.smul] <;> grind

/-- The circle of radius `p` around the third axis, run through by the parameter `v`. -/
def circleMotion (p L3 : K) (v : K) : Vec3 K := ⟨-p * tilt v, p * bell v, L3⟩

theorem circle_is_motion (b : Body K) (hs : b.I1 = b.I2) (p L3 : K) :
    Follows (circleMotion p L3) (fun v => turnRate b L3 / 2 * (1 + v * v)) b.euler := by
  intro v
  have hv := self_mul_nonneg v
  have one := OrderedRing.zero_lt_one (R := K)
  have n0 : 1 + v * v ≠ 0 := by grind
  refine ⟨⟨-p * (4 * v / ((1 + v * v) * (1 + v * v))), p * (2 * (1 - v * v) / ((1 + v * v) * (1 + v * v))), 0⟩,
    (tilt_slope v).scale (-p), (bell_slope v).scale p, slope_const L3 v, ?_⟩
  rw [top_equations b hs]
  ext <;> simp only [Vec3.smul, circleMotion, bell, tilt] <;> grind

/-- "Without exponential growth a spin axis is stable" fails: for a symmetric top both linear rates at spin `p` about the
first axis have product zero, yet the motion from `(p, 0, e)` reaches `(0, p, e)` for every `e ≠ 0`. -/
theorem equator_not_stable (b : Body K) (hs : b.I1 = b.I2) (p e : K) :
    (b.alpha + b.beta) * p * (-(b.alpha * p)) = 0 ∧ circleMotion p e 0 = ⟨p, 0, e⟩ ∧ circleMotion p e 1 = ⟨0, p, e⟩ := by
  have one := OrderedRing.zero_lt_one (R := K)
  refine ⟨by unfold Body.alpha; rw [hs]; grind, ?_, ?_⟩
  · have : (1 : K) + 0 * 0 ≠ 0 := by grind
    ext <;> simp only [circleMotion, bell, tilt] <;> grind
  · have : (1 : K) + 1 * 1 ≠ 0 := by grind
    ext <;> simp only [circleMotion, bell, tilt] <;> grind

/-! ## Bodies made of point masses -/

/-- A point of mass `m` at `(x, y, z)`. -/
structure Mass (K : Type) where
  m : K
  x : K
  y : K
  z : K
  deriving DecidableEq, Repr

/-- Sum of `m f` over the masses. -/
def massSum (f : Mass K → K) : List (Mass K) → K
  | [] => 0
  | p :: l => p.m * f p + massSum f l

/-- The masses have their centre at the origin, no mixed moments, and the given principal moments. -/
structure Realizes (l : List (Mass K)) (b : Body K) : Prop where
  positive : ∀ p ∈ l, 0 < p.m
  centre : massSum (·.x) l = 0 ∧ massSum (·.y) l = 0 ∧ massSum (·.z) l = 0
  mixed : massSum (fun p => p.x * p.y) l = 0 ∧ massSum (fun p => p.y * p.z) l = 0 ∧ massSum (fun p => p.z * p.x) l = 0
  moment1 : massSum (fun p => p.y * p.y + p.z * p.z) l = b.I1
  moment2 : massSum (fun p => p.z * p.z + p.x * p.x) l = b.I2
  moment3 : massSum (fun p => p.x * p.x + p.y * p.y) l = b.I3

/-- The largest moment of a real body is at most the sum of the other two, with equality only for a flat body. -/
theorem moments_triangle {l : List (Mass K)} {b : Body K} (h : Realizes l b) :
    b.I3 ≤ b.I1 + b.I2 ∧ (b.I3 = b.I1 + b.I2 → ∀ p ∈ l, p.z = 0) := by
  have key : massSum (fun p => p.y * p.y + p.z * p.z) l + massSum (fun p => p.z * p.z + p.x * p.x) l =
      massSum (fun p => p.x * p.x + p.y * p.y) l + 2 * massSum (fun p => p.z * p.z) l := by
    clear h
    induction l with
    | nil => simp only [massSum]; grind
    | cons p l ih => simp only [massSum]; grind
  rw [h.moment1, h.moment2, h.moment3] at key
  have pos := h.positive
  clear h
  have nonneg : ∀ l : List (Mass K), (∀ p ∈ l, 0 < p.m) → 0 ≤ massSum (fun p => p.z * p.z) l ∧
      (massSum (fun p => p.z * p.z) l = 0 → ∀ p ∈ l, p.z = 0) := by
    intro l hl
    induction l with
    | nil => exact ⟨Std.le_refl _, fun _ p hp => by cases hp⟩
    | cons p l ih =>
      obtain ⟨h1, h2⟩ := ih fun q hq => hl q (List.mem_cons_of_mem _ hq)
      have h3 := hl p List.mem_cons_self
      have h4 := OrderedRing.mul_nonneg (Std.le_of_lt h3) (self_mul_nonneg p.z)
      simp only [massSum]
      refine ⟨by grind, fun h5 q hq => ?_⟩
      rcases List.mem_cons.mp hq with e | e
      · subst e
        rcases Classical.em (q.z = 0) with h6 | h6
        · exact h6
        · have := OrderedRing.mul_pos h3 (self_mul_pos h6); grind
      · exact h2 (by grind) q e
  obtain ⟨h1, h2⟩ := nonneg l pos
  exact ⟨by grind, fun h3 => h2 (by grind)⟩

/-! ## What friction does not guarantee -/

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- Spin about any principal axis stays where it is, with friction as without. So friction alone does not lead every
motion to the third axis. -/
theorem principal_spin_stays (b : Body K) (k h l : K) :
    b.Step k h ⟨l, 0, 0⟩ ⟨l, 0, 0⟩ ∧ b.Step k h ⟨0, l, 0⟩ ⟨0, l, 0⟩ ∧ b.Step k h ⟨0, 0, l⟩ ⟨0, 0, l⟩ := by
  refine ⟨?_, ?_, ?_⟩ <;> unfold Body.Step <;> ext <;>
    simp only [Body.field, Body.euler, Body.spin, Vec3.cross, Vec3.add, Vec3.smul, mid] <;> grind

end Flip

/-! ## Examples with numbers -/

/-- A flat body with moments 3, 5 and 8. -/
def plate : Body Rat := ⟨3, 5, 8⟩

theorem plate_ordered : plate.Ordered := ⟨by decide +kernel, by decide +kernel, by decide +kernel⟩

def plateMasses : List (Mass Rat) := [⟨5/2, 1, 0, 0⟩, ⟨5/2, -1, 0, 0⟩, ⟨3/2, 0, 1, 0⟩, ⟨3/2, 0, -1, 0⟩]

theorem plate_realized : Realizes plateMasses plate := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide +kernel

/-- The plate flips with amplitudes 3 and 4, momentum 5 and growth rate `1/2`. -/
theorem plate_flip : FlipData plate 3 4 5 (1/2) := by
  refine ⟨?_, ?_, ?_, ?_⟩ <;> decide +kernel

/-- "Any three ordered moments belong to a body" fails for 1, 2 and 4. -/
theorem no_body_one_two_four (l : List (Mass Rat)) : ¬ Realizes l (⟨1, 2, 4⟩ : Body Rat) := fun h => by
  have h1 := (moments_triangle h).1
  exact absurd h1 (by decide +kernel)

/-- The parameters `3/4, 2/3, 5/8, ...`, falling towards `1/2`. -/
def fading (n : Nat) : Rat := 1/2 + 1 / (2 * (n : Rat) + 4)

/-- States of momentum 1 that lose energy at every step. -/
def slowLoss (n : Nat) : Vec3 Rat := ⟨0, bell (fading n), -tilt (fading n)⟩

theorem fading_range (n : Nat) : 1/2 < fading n ∧ fading n < 1 ∧ fading (n + 1) < fading n := by
  have hn := Quad.natCast_nonneg n
  have p0 : (0 : Rat) < 2 * (n : Rat) + 4 := by grind
  have p1 : (0 : Rat) < 2 * ((n : Rat) + 1) + 4 := by grind
  have h2 : (0 : Rat) < 1 / (2 * (n : Rat) + 4) := (Rat.lt_div_iff p0).mpr (by grind)
  have h3 : (1 : Rat) / (2 * (n : Rat) + 4) < 1/2 := (Rat.div_lt_iff p0).mpr (by grind)
  have h4 : (1 : Rat) / (2 * ((n : Rat) + 1) + 4) < 1 / (2 * (n : Rat) + 4) := by
    refine (Rat.lt_div_iff p0).mpr ?_
    rw [show (1 : Rat) / (2 * ((n : Rat) + 1) + 4) * (2 * (n : Rat) + 4) = (2 * (n : Rat) + 4) / (2 * ((n : Rat) + 1) + 4) by grind]
    exact (Rat.div_lt_iff p1).mpr (by grind)
  have h5 : ((n + 1 : Nat) : Rat) = (n : Rat) + 1 := by simp [Rat.natCast_add]
  unfold fading
  rw [h5]
  refine ⟨?_, ?_, ?_⟩ <;> grind

theorem bell_rises {x y : Rat} (h1 : 1/2 < x) (h2 : x < y) (h3 : y < 1) : 4/5 < bell x ∧ bell x < bell y := by
  have hx : (0 : Rat) < 1 + x * x := by have := self_mul_nonneg x; grind
  have hy : (0 : Rat) < 1 + y * y := by have := self_mul_nonneg y; grind
  unfold bell
  constructor
  · refine (Rat.lt_div_iff hx).mpr ?_
    have := Rat.mul_pos (a := 2 * x - 1) (b := 2 - x) (by grind) (by grind); grind
  · refine (Rat.lt_div_iff hy).mpr ?_
    have h5 : 2 * x / (1 + x * x) * (1 + y * y) = 2 * x * (1 + y * y) / (1 + x * x) := by
      simp only [Rat.div_def]; grind
    rw [h5]
    refine (Rat.div_lt_iff hx).mpr ?_
    have h4 : x * y < 1 := by have := Rat.mul_pos (a := x) (b := 1 - y) (by grind) (by grind); grind
    have := Rat.mul_pos (a := y - x) (b := 1 - x * y) (by grind) (by grind); grind

/-- "Losing energy at constant momentum leads to the third axis" fails: here the energy falls at every step, but
`2T - L²/I3` never goes below `6/125`. -/
theorem loss_is_not_enough (n : Nat) : momentum (slowLoss n) = 1 ∧ plate.energy (slowLoss (n + 1)) < plate.energy (slowLoss n) ∧
    6/125 < plate.major (slowLoss n) := by
  have level : ∀ n, momentum (slowLoss n) = 1 := by
    intro n
    have := bell_tilt (fading n)
    simp only [slowLoss, momentum, Vec3.dot]; grind
  have value : ∀ n, plate.major (slowLoss n) = 3/40 * (bell (fading n) * bell (fading n)) := by
    intro n
    rw [major_eq, show plate.beta = 3/40 by decide +kernel]; simp only [slowLoss]; grind
  have split : ∀ n, plate.energy (slowLoss n) = plate.major (slowLoss n) + 1/8 := by
    intro n
    have h := level n
    simp only [Body.major, h]; simp only [plate]; grind
  obtain ⟨r1, r2, r3⟩ := fading_range n
  obtain ⟨q1, q2, q3⟩ := fading_range (n + 1)
  obtain ⟨g1, g2⟩ := bell_rises q1 r3 r2
  refine ⟨level n, ?_, ?_⟩
  · rw [split, split, value, value]
    have := Rat.mul_pos (a := bell (fading n) - bell (fading (n + 1))) (b := bell (fading n) + bell (fading (n + 1))) (by grind) (by grind)
    grind
  · rw [value]
    have := Rat.mul_pos (a := bell (fading n) - 4/5) (b := bell (fading n) + 4/5) (by grind) (by grind)
    grind

end PackingGyroFab
