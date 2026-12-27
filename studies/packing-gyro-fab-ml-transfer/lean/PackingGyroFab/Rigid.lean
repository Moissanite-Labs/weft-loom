import PackingGyroFab.Bearing
/-
The torque-free rigid body in terms of its angular momentum: conserved quantities, the bounds between energy
and momentum, stable and unstable axes, and the effect of internal friction. All statements hold over any ordered field.
-/
namespace PackingGyroFab
open Lean.Grind

/-- Components along the three principal axes. -/
@[ext] structure Vec3 (K : Type) where
  x : K
  y : K
  z : K
  deriving DecidableEq, Repr

section Rigid
variable {K : Type} [Field K]

def Vec3.add (a b : Vec3 K) : Vec3 K := ⟨a.x + b.x, a.y + b.y, a.z + b.z⟩
def Vec3.smul (c : K) (a : Vec3 K) : Vec3 K := ⟨c * a.x, c * a.y, c * a.z⟩
def Vec3.dot (a b : Vec3 K) : K := a.x * b.x + a.y * b.y + a.z * b.z
def Vec3.cross (a b : Vec3 K) : Vec3 K := ⟨a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x⟩

/-- Principal moments of inertia. -/
structure Body (K : Type) where
  I1 : K
  I2 : K
  I3 : K
  deriving DecidableEq, Repr

variable (b : Body K)

/-- Angular velocity `L_i / I_i`. -/
def Body.spin (L : Vec3 K) : Vec3 K := ⟨1 / b.I1 * L.x, 1 / b.I2 * L.y, 1 / b.I3 * L.z⟩
/-- Euler's equations in the body frame: `dL/dt = L × ω`. -/
def Body.euler (L : Vec3 K) : Vec3 K := L.cross (b.spin L)
/-- `L²`. -/
def momentum (L : Vec3 K) : K := L.dot L
/-- Twice the kinetic energy, `L1²/I1 + L2²/I2 + L3²/I3`. -/
def Body.energy (L : Vec3 K) : K := L.dot (b.spin L)

def Body.alpha : K := 1 / b.I1 - 1 / b.I2
def Body.beta : K := 1 / b.I2 - 1 / b.I3

/-- Component form of the equations. -/
theorem euler_components (L : Vec3 K) : b.euler L =
    ⟨(1 / b.I3 - 1 / b.I2) * L.y * L.z, (1 / b.I1 - 1 / b.I3) * L.z * L.x, (1 / b.I2 - 1 / b.I1) * L.x * L.y⟩ := by
  ext <;> simp only [Body.euler, Body.spin, Vec3.cross] <;> grind

/-- With all three signs exchanged the equations describe the same motion run backwards. -/
theorem euler_reversed (L : Vec3 K) :
    (⟨(1 / b.I2 - 1 / b.I3) * L.y * L.z, (1 / b.I3 - 1 / b.I1) * L.z * L.x, (1 / b.I1 - 1 / b.I2) * L.x * L.y⟩ : Vec3 K) =
      (b.euler L).smul (-1) := by
  rw [euler_components]; ext <;> simp only [Vec3.smul] <;> grind

/-- `Q` changes along the field `G` at rate `r`: for every step `h` the exact expansion is
`Q (L + h G) = Q L + h r + h² Q G`. -/
def Rate (Q : Vec3 K → K) (G : Vec3 K → Vec3 K) (r : Vec3 K → K) : Prop :=
  ∀ L h, Q (L.add ((G L).smul h)) = Q L + h * r L + h * h * Q (G L)

/-- Euler's equations conserve `L²` and `2T`: both rates are zero for every state. -/
theorem conserved : Rate momentum b.euler (fun _ => 0) ∧ Rate b.energy b.euler (fun _ => 0) := by
  constructor <;> intro L h <;>
    simp only [momentum, Body.energy, Body.euler, Body.spin, Vec3.add, Vec3.smul, Vec3.dot, Vec3.cross] <;> grind

/-- `2T - L²/I3`. -/
def Body.major (L : Vec3 K) : K := b.energy L - 1 / b.I3 * momentum L
/-- `L²/I1 - 2T`. -/
def Body.minor (L : Vec3 K) : K := 1 / b.I1 * momentum L - b.energy L
/-- `2T - L²/I2`. -/
def Body.middle (L : Vec3 K) : K := b.energy L - 1 / b.I2 * momentum L

theorem major_eq (L : Vec3 K) : b.major L = (b.alpha + b.beta) * (L.x * L.x) + b.beta * (L.y * L.y) := by
  simp only [Body.major, Body.energy, momentum, Body.spin, Vec3.dot, Body.alpha, Body.beta]; grind
theorem minor_eq (L : Vec3 K) : b.minor L = b.alpha * (L.y * L.y) + (b.alpha + b.beta) * (L.z * L.z) := by
  simp only [Body.minor, Body.energy, momentum, Body.spin, Vec3.dot, Body.alpha, Body.beta]; grind
/-- Around the middle axis the conserved quantity is a saddle. -/
theorem middle_eq (L : Vec3 K) : b.middle L = b.alpha * (L.x * L.x) - b.beta * (L.z * L.z) := by
  simp only [Body.middle, Body.energy, momentum, Body.spin, Vec3.dot, Body.alpha, Body.beta]; grind

/-! ## Finite steps with internal friction

One step of size `h` from `L` to `L'` uses the field at the midpoint. Friction of strength `k` adds `k L × (L × ω)`,
which keeps `L²` and lowers the energy. For `k = 0` this is the plain motion. -/

def Body.field (k : K) (L : Vec3 K) : Vec3 K := L.cross ((b.spin L).add ((b.euler L).smul k))

theorem field_zero (L : Vec3 K) : b.field 0 L = b.euler L := by
  ext <;> simp only [Body.field, Body.euler, Vec3.cross, Vec3.add, Vec3.smul] <;> grind

def mid (L L' : Vec3 K) : Vec3 K := (L.add L').smul (1 / 2)

def Body.Step (k h : K) (L L' : Vec3 K) : Prop := L' = L.add ((b.field k (mid L L')).smul h)

/-- Rates with friction: `L²` stays, `2T` falls at rate `2k |L × ω|²`. -/
theorem friction_rates (k : K) : Rate momentum (b.field k) (fun _ => 0) ∧
    Rate b.energy (b.field k) (fun L => -(2 * k * momentum (b.euler L))) := by
  constructor <;> intro L h <;>
    simp only [momentum, Body.energy, Body.field, Body.euler, Body.spin, Vec3.add, Vec3.smul, Vec3.dot, Vec3.cross] <;> grind

variable [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K]

/-- The same for finite steps, without any error term. -/
theorem step_exact {k h : K} {L L' : Vec3 K} (hs : b.Step k h L L') :
    momentum L' = momentum L ∧
    b.energy L' = b.energy L - 2 * (h * k) * momentum (b.euler (mid L L')) := by
  have key : ∀ M D : Vec3 K, L = M.add (D.smul (-1 / 2)) → L' = M.add (D.smul (1 / 2)) →
      momentum L' = momentum L + 2 * M.dot D ∧ b.energy L' = b.energy L + 2 * (b.spin M).dot D := by
    intro M D h1 h2
    subst h1 h2
    simp only [momentum, Body.energy, Body.spin, Vec3.dot, Vec3.add, Vec3.smul]; constructor <;> grind
  unfold Body.Step at hs
  have hD : ∀ M : Vec3 K, M.dot ((b.field k M).smul h) = 0 ∧
      (b.spin M).dot ((b.field k M).smul h) = -(h * k * momentum (b.euler M)) := by
    intro M
    simp only [momentum, Body.field, Body.euler, Body.spin, Vec3.add, Vec3.smul, Vec3.dot, Vec3.cross]; constructor <;> grind
  have hM := hD (mid L L')
  obtain ⟨e1, e2⟩ := key (mid L L') ((b.field k (mid L L')).smul h) (by
      generalize (b.field k (mid L L')).smul h = D at *
      subst hs; ext <;> simp only [mid, Vec3.add, Vec3.smul] <;> grind) (by
      generalize (b.field k (mid L L')).smul h = D at *
      subst hs; ext <;> simp only [mid, Vec3.add, Vec3.smul] <;> grind)
  rw [hM.1] at e1
  rw [hM.2] at e2
  exact ⟨by grind, by grind⟩

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- The plain explicit step is not a substitute: it raises `L²` and `2T` whenever the state moves. -/
theorem explicit_step_drifts (h : K) (L : Vec3 K) :
    momentum (L.add ((b.euler L).smul h)) = momentum L + h * h * momentum (b.euler L) ∧
    b.energy (L.add ((b.euler L).smul h)) = b.energy L + h * h * b.energy (b.euler L) := by
  obtain ⟨h1, h2⟩ := conserved b
  exact ⟨by rw [h1]; grind, by rw [h2]; grind⟩

/-! ## Ordered moments of inertia -/

structure Body.Ordered : Prop where
  pos : 0 < b.I1
  lt12 : b.I1 < b.I2
  lt23 : b.I2 < b.I3

omit b in
theorem inv_lt {x y : K} (hx : 0 < x) (h : x < y) : 0 < 1 / y ∧ 1 / y < 1 / x := by
  have hy : 0 < y := by grind
  have ex : 1 / x * x = 1 := by grind
  have ey : 1 / y * y = 1 := by grind
  have p1 : 0 < 1 / y := by
    rcases Classical.em (0 < 1 / y) with h | h
    · exact h
    · have := OrderedRing.mul_nonneg (a := -(1 / y)) (b := y) (by grind) (by grind)
      have := OrderedRing.zero_lt_one (R := K); grind
  have p2 : 0 < 1 / x := by
    rcases Classical.em (0 < 1 / x) with h | h
    · exact h
    · have := OrderedRing.mul_nonneg (a := -(1 / x)) (b := x) (by grind) (by grind)
      have := OrderedRing.zero_lt_one (R := K); grind
  have p3 := OrderedRing.mul_pos (OrderedRing.mul_pos p1 p2) (b := y - x) (by grind)
  have p4 : 1 / y * (1 / x) * (y - x) = 1 / x - 1 / y := by grind
  exact ⟨p1, by grind⟩

variable {b}

theorem Body.Ordered.alpha_pos (h : b.Ordered) : 0 < b.alpha := by
  have := (inv_lt h.pos h.lt12).2; unfold Body.alpha; grind
theorem Body.Ordered.beta_pos (h : b.Ordered) : 0 < b.beta := by
  have := (inv_lt (by have := h.pos; have := h.lt12; grind) h.lt23).2; unfold Body.beta; grind

/-- `L²/I3 ≤ 2T ≤ L²/I1`, with equality exactly for spin about the third or the first axis. -/
theorem energy_bounds (h : b.Ordered) (L : Vec3 K) :
    (1 / b.I3 * momentum L ≤ b.energy L ∧ b.energy L ≤ 1 / b.I1 * momentum L) ∧
    (b.energy L = 1 / b.I3 * momentum L ↔ L.x = 0 ∧ L.y = 0) ∧
    (b.energy L = 1 / b.I1 * momentum L ↔ L.y = 0 ∧ L.z = 0) := by
  have ha := h.alpha_pos
  have hb := h.beta_pos
  have h1 := major_eq b L
  have h2 := minor_eq b L
  unfold Body.major at h1
  unfold Body.minor at h2
  have hx := OrderedRing.mul_nonneg (a := b.alpha + b.beta) (by grind) (self_mul_nonneg L.x)
  have hy := OrderedRing.mul_nonneg (Std.le_of_lt hb) (self_mul_nonneg L.y)
  have hy' := OrderedRing.mul_nonneg (Std.le_of_lt ha) (self_mul_nonneg L.y)
  have hz := OrderedRing.mul_nonneg (a := b.alpha + b.beta) (by grind) (self_mul_nonneg L.z)
  have pos : ∀ {c t : K}, 0 < c → c * (t * t) ≤ 0 → t = 0 := by
    intro c t hc ht
    rcases Classical.em (t = 0) with e | e
    · exact e
    · have := OrderedRing.mul_pos hc (self_mul_pos e); grind
  refine ⟨⟨by grind, by grind⟩, ⟨fun e => ⟨pos (c := b.alpha + b.beta) (by grind) (by grind), pos hb (by grind)⟩, fun ⟨e1, e2⟩ => ?_⟩,
    ⟨fun e => ⟨pos ha (by grind), pos (c := b.alpha + b.beta) (by grind) (by grind)⟩, fun ⟨e1, e2⟩ => ?_⟩⟩
  · rw [e1, e2] at h1; grind
  · rw [e1, e2] at h2; grind

/-- Two states with the same `L²` and `2T`. Every state that the motion reaches has these values. -/
structure Body.Level (b : Body K) (L L' : Vec3 K) : Prop where
  momentum : momentum L' = momentum L
  energy : b.energy L' = b.energy L

/-- Distance from the third axis stays below a fixed multiple of its value at the start. -/
theorem major_axis_stable (h : b.Ordered) {L L' : Vec3 K} (hl : b.Level L L') :
    b.beta * (L'.x * L'.x + L'.y * L'.y) ≤ (b.alpha + b.beta) * (L.x * L.x + L.y * L.y) := by
  have h1 := major_eq b L
  have h2 := major_eq b L'
  have h3 : b.major L' = b.major L := by unfold Body.major; rw [hl.momentum, hl.energy]
  have h4 := OrderedRing.mul_nonneg (Std.le_of_lt h.alpha_pos) (self_mul_nonneg L'.x)
  have h5 := OrderedRing.mul_nonneg (Std.le_of_lt h.alpha_pos) (self_mul_nonneg L.y)
  grind

/-- The same for the first axis. -/
theorem minor_axis_stable (h : b.Ordered) {L L' : Vec3 K} (hl : b.Level L L') :
    b.alpha * (L'.y * L'.y + L'.z * L'.z) ≤ (b.alpha + b.beta) * (L.y * L.y + L.z * L.z) := by
  have h1 := minor_eq b L
  have h2 := minor_eq b L'
  have h3 : b.minor L' = b.minor L := by unfold Body.minor; rw [hl.momentum, hl.energy]
  have h4 := OrderedRing.mul_nonneg (Std.le_of_lt h.beta_pos) (self_mul_nonneg L'.z)
  have h5 := OrderedRing.mul_nonneg (Std.le_of_lt h.beta_pos) (self_mul_nonneg L.y)
  grind

/-- Any number of midpoint steps of any sizes stays on one level. -/
theorem orbit_level {s : Nat → Vec3 K} {h : Nat → K} (hs : ∀ n, b.Step 0 (h n) (s n) (s (n + 1))) (n : Nat) :
    b.Level (s 0) (s n) := by
  induction n with
  | zero => exact ⟨rfl, rfl⟩
  | succ n ih =>
    obtain ⟨h1, h2⟩ := step_exact b (hs n)
    exact ⟨by rw [h1]; exact ih.momentum, by rw [h2, ih.energy]; grind⟩

/-- Conversely, two states of one level are always joined by one midpoint step of a suitable size, unless the midpoint
does not move. So midpoint steps reach the whole level. -/
theorem level_step {L L' : Vec3 K} (hl : b.Level L L') (hm : momentum (b.euler (mid L L')) ≠ 0) :
    ∃ h, b.Step 0 h L L' := by
  obtain ⟨h1, h2⟩ := hl
  refine ⟨((L'.add (L.smul (-1))).dot (b.euler (mid L L'))) / momentum (b.euler (mid L L')), ?_⟩
  unfold Body.Step; rw [field_zero]
  -- the difference `D` is orthogonal to `M` and to `ω`, hence parallel to `M × ω`
  have o1 : (L'.x - L.x) * (mid L L').x + (L'.y - L.y) * (mid L L').y + (L'.z - L.z) * (mid L L').z = 0 := by
    simp only [momentum, Vec3.dot, mid, Vec3.add, Vec3.smul] at *; grind
  have o2 : (L'.x - L.x) * (b.spin (mid L L')).x + (L'.y - L.y) * (b.spin (mid L L')).y +
      (L'.z - L.z) * (b.spin (mid L L')).z = 0 := by
    simp only [Body.energy, Body.spin, Vec3.dot, mid, Vec3.add, Vec3.smul] at *; grind
  simp only [Body.euler, momentum, Vec3.dot, Vec3.cross, Vec3.add, Vec3.smul] at *
  generalize (mid L L') = M at *
  generalize b.spin M = W at *
  have e1 : L'.x - L.x = L'.x + -1 * L.x := by grind
  have e2 : L'.y - L.y = L'.y + -1 * L.y := by grind
  have e3 : L'.z - L.z = L'.z + -1 * L.z := by grind
  rw [e1, e2, e3] at o1 o2
  have back : ∀ i i' : K, i' = i + (i' + -1 * i) := by intro i i'; grind
  have p1 := back L.x L'.x
  have p2 := back L.y L'.y
  have p3 := back L.z L'.z
  generalize L'.x + -1 * L.x = u at *
  generalize L'.y + -1 * L.y = v at *
  generalize L'.z + -1 * L.z = w at *
  have par : ∀ f g k : K, f = M.y * W.z - M.z * W.y → g = M.z * W.x - M.x * W.z → k = M.x * W.y - M.y * W.x →
      v * k = w * g ∧ w * f = u * k ∧ u * g = v * f := by
    intro f g k hf hg hk; subst hf hg hk; exact ⟨by grind, by grind, by grind⟩
  obtain ⟨q1, q2, q3⟩ := par _ _ _ rfl rfl rfl
  generalize M.y * W.z - M.z * W.y = f at *
  generalize M.z * W.x - M.x * W.z = g at *
  generalize M.x * W.y - M.y * W.x = k at *
  ext
  · rw [p1]; have : u = (u * f + v * g + w * k) / (f * f + g * g + k * k) * f := by grind
    simp only; rw [← this]
  · rw [p2]; have : v = (u * f + v * g + w * k) / (f * f + g * g + k * k) * g := by grind
    simp only; rw [← this]
  · rw [p3]; have : w = (u * f + v * g + w * k) / (f * f + g * g + k * k) * k := by grind
    simp only; rw [← this]

/-! ## The middle axis -/

/-- To first order around spin `l` about the middle axis, `L1` and `L3` obey a system whose square is
`α β l²`, which is positive. Around the other two axes the same product is negative. -/
theorem linear_rates (h : b.Ordered) {l : K} (hl : l ≠ 0) :
    (-(b.beta * l)) * (-(b.alpha * l)) = b.alpha * b.beta * (l * l) ∧ 0 < b.alpha * b.beta * (l * l) ∧
    (-(b.beta * l)) * ((b.alpha + b.beta) * l) < 0 ∧ ((b.alpha + b.beta) * l) * (-(b.alpha * l)) < 0 := by
  have ha := h.alpha_pos
  have hb := h.beta_pos
  have h1 := self_mul_pos hl
  have h2 := OrderedRing.mul_pos (OrderedRing.mul_pos ha hb) h1
  have h3 := OrderedRing.mul_pos (OrderedRing.mul_pos hb (b := b.alpha + b.beta) (by grind)) h1
  have h4 := OrderedRing.mul_pos (OrderedRing.mul_pos ha (b := b.alpha + b.beta) (by grind)) h1
  exact ⟨by grind, h2, by grind, by grind⟩

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- The linear system meant above: `L + h E(L)` near an axis has exactly these first-order terms. -/
theorem linearization (l u v : K) :
    b.euler ⟨u, l, v⟩ = ⟨-(b.beta * l) * v, (b.alpha + b.beta) * (u * v), -(b.alpha * l) * u⟩ ∧
    b.euler ⟨u, v, l⟩ = ⟨-(b.beta * l) * v, (b.alpha + b.beta) * l * u, -(b.alpha * (u * v))⟩ ∧
    b.euler ⟨l, u, v⟩ = ⟨-(b.beta * (u * v)), (b.alpha + b.beta) * l * v, -(b.alpha * l) * u⟩ := by
  refine ⟨?_, ?_, ?_⟩ <;> rw [euler_components] <;> ext <;> simp only [Body.alpha, Body.beta] <;> grind

/-- The product `L1 L3` changes at rate `-L2 (α L1² + β L3²)`. For `L2 < 0` it grows, and at least in proportion to
its own size. For `L2 > 0` the same holds for `-L1 L3`. -/
theorem product_grows (h : b.Ordered) (L : Vec3 K) :
    L.z * (b.euler L).x + L.x * (b.euler L).z = -(L.y * (b.alpha * (L.x * L.x) + b.beta * (L.z * L.z))) ∧
    4 * (b.alpha * b.beta) * ((L.x * L.z) * (L.x * L.z)) ≤
      (b.alpha * (L.x * L.x) + b.beta * (L.z * L.z)) * (b.alpha * (L.x * L.x) + b.beta * (L.z * L.z)) ∧
    ((L.x ≠ 0 ∨ L.z ≠ 0) → 0 < b.alpha * (L.x * L.x) + b.beta * (L.z * L.z)) := by
  have ha := h.alpha_pos
  have hb := h.beta_pos
  refine ⟨?_, ?_, fun hne => ?_⟩
  · rw [euler_components]; simp only [Body.alpha, Body.beta]; grind
  · have := self_mul_nonneg (b.alpha * (L.x * L.x) - b.beta * (L.z * L.z)); grind
  · have h1 := OrderedRing.mul_nonneg (Std.le_of_lt ha) (self_mul_nonneg L.x)
    have h2 := OrderedRing.mul_nonneg (Std.le_of_lt hb) (self_mul_nonneg L.z)
    rcases hne with h3 | h3
    · have := OrderedRing.mul_pos ha (self_mul_pos h3); grind
    · have := OrderedRing.mul_pos hb (self_mul_pos h3); grind

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- How far a motion can leave the middle axis: exact values of `L1²` and `L3²` in terms of `L2`. They are largest
where `L2 = 0`. -/
theorem excursion (L : Vec3 K) :
    (b.alpha + b.beta) * (L.x * L.x) = b.beta * momentum L + b.middle L - b.beta * (L.y * L.y) ∧
    (b.alpha + b.beta) * (L.z * L.z) = b.alpha * momentum L - b.middle L - b.alpha * (L.y * L.y) := by
  rw [middle_eq]; simp only [momentum, Vec3.dot]; constructor <;> grind

/-! ## Friction -/

/-- `|L × ω|²` vanishes exactly for spin about a principal axis. -/
theorem slip_zero_iff (h : b.Ordered) (L : Vec3 K) (hc : ∀ x y : K, x * y = 0 → x = 0 ∨ y = 0) :
    momentum (b.euler L) = 0 ↔ (L.y = 0 ∧ L.z = 0) ∨ (L.x = 0 ∧ L.z = 0) ∨ (L.x = 0 ∧ L.y = 0) := by
  have ha := h.alpha_pos
  have hb := h.beta_pos
  have e : momentum (b.euler L) = b.beta * L.y * L.z * (b.beta * L.y * L.z) +
      (b.alpha + b.beta) * L.z * L.x * ((b.alpha + b.beta) * L.z * L.x) + b.alpha * L.x * L.y * (b.alpha * L.x * L.y) := by
    rw [euler_components]; simp only [momentum, Vec3.dot, Body.alpha, Body.beta]; grind
  constructor
  · intro h0
    rw [e] at h0
    have z1 := self_mul_nonneg (b.beta * L.y * L.z)
    have z2 := self_mul_nonneg ((b.alpha + b.beta) * L.z * L.x)
    have z3 := self_mul_nonneg (b.alpha * L.x * L.y)
    have zero : ∀ {t : K}, t * t = 0 → t = 0 := fun ht => (hc _ _ ht).elim id id
    have y1 := hc _ _ (zero (t := b.beta * L.y * L.z) (by grind))
    have y2 := hc _ _ (zero (t := (b.alpha + b.beta) * L.z * L.x) (by grind))
    have y3 := hc _ _ (zero (t := b.alpha * L.x * L.y) (by grind))
    have x1 : L.y = 0 ∨ L.z = 0 := y1.elim (fun h => Or.inl ((hc _ _ h).elim (fun h => by grind) id)) Or.inr
    have x2 : L.z = 0 ∨ L.x = 0 := y2.elim (fun h => Or.inl ((hc _ _ h).elim (fun h => by grind) id)) Or.inr
    have x3 : L.x = 0 ∨ L.y = 0 := y3.elim (fun h => Or.inl ((hc _ _ h).elim (fun h => by grind) id)) Or.inr
    grind
  · rw [e]; rintro (⟨h1, h2⟩ | ⟨h1, h2⟩ | ⟨h1, h2⟩) <;> rw [h1, h2] <;> grind

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- With friction `L²/I1 - 2T` grows and `2T - L²/I3` shrinks, both at rate `2k |L × ω|²`. -/
theorem friction_on_axes (k : K) : Rate b.minor (b.field k) (fun L => 2 * k * momentum (b.euler L)) ∧
    Rate b.major (b.field k) (fun L => -(2 * k * momentum (b.euler L))) := by
  obtain ⟨h1, h2⟩ := friction_rates b k
  constructor <;> intro L h <;> simp only [Body.minor, Body.major, h1 L h, h2 L h] <;> grind

/-- How strong this is: near the first axis the growth is at least proportional to the distance measure itself, so spin
about the first axis is unstable. Near the third axis the decay is at least proportional. -/
theorem friction_strength (h : b.Ordered) (L : Vec3 K) :
    b.alpha * (L.x * L.x) * b.minor L ≤ momentum (b.euler L) ∧
    b.beta * (L.z * L.z) * b.major L ≤ momentum (b.euler L) ∧
    -b.middle L * b.major L ≤ momentum (b.euler L) := by
  have ha := h.alpha_pos
  have hb := h.beta_pos
  have e : momentum (b.euler L) = b.beta * b.beta * ((L.y * L.z) * (L.y * L.z)) +
      (b.alpha + b.beta) * (b.alpha + b.beta) * ((L.z * L.x) * (L.z * L.x)) + b.alpha * b.alpha * ((L.x * L.y) * (L.x * L.y)) := by
    rw [euler_components]; simp only [momentum, Vec3.dot, Body.alpha, Body.beta]; grind
  rw [e, minor_eq, major_eq, middle_eq]
  have hab := OrderedRing.mul_pos ha hb
  have p1 := OrderedRing.mul_nonneg (a := b.beta * b.beta) (self_mul_nonneg _) (self_mul_nonneg (L.y * L.z))
  have p2 := OrderedRing.mul_nonneg (a := b.beta * (b.alpha + b.beta)) (Std.le_of_lt (OrderedRing.mul_pos hb (by grind)))
    (self_mul_nonneg (L.z * L.x))
  have p3 := OrderedRing.mul_nonneg (a := b.alpha * b.alpha) (self_mul_nonneg _) (self_mul_nonneg (L.x * L.y))
  have p4 := OrderedRing.mul_nonneg (a := b.alpha * (b.alpha + b.beta)) (Std.le_of_lt (OrderedRing.mul_pos ha (by grind)))
    (self_mul_nonneg (L.z * L.x))
  have p5 := OrderedRing.mul_nonneg (a := b.alpha * (b.alpha + b.beta)) (Std.le_of_lt (OrderedRing.mul_pos ha (by grind)))
    (self_mul_nonneg (L.x * L.x))
  have p6 := OrderedRing.mul_nonneg (Std.le_of_lt hab) (self_mul_nonneg (L.x * L.y))
  exact ⟨by grind, by grind, by grind⟩

/-- For finite steps: each step with friction lowers `2T - L²/I3` and raises `L²/I1 - 2T` by the same exact amount,
which is positive unless the midpoint spins about a principal axis. -/
theorem friction_step {k h : K} {L L' : Vec3 K} (hs : b.Step k h L L') :
    b.major L' = b.major L - 2 * (h * k) * momentum (b.euler (mid L L')) ∧
    b.minor L' = b.minor L + 2 * (h * k) * momentum (b.euler (mid L L')) ∧
    -b.middle L' = -b.middle L + 2 * (h * k) * momentum (b.euler (mid L L')) := by
  obtain ⟨h1, h2⟩ := step_exact b hs
  simp only [Body.major, Body.minor, Body.middle, h1, h2]; exact ⟨by grind, by grind, by grind⟩

/-- If every step removes at least the fraction `q` of `2T - L²/I3`, the spin settles on the third axis:
after `n` steps `(1 + n q) β (L1² + L2²)` is at most the starting value. -/
theorem settles_on_major (h : b.Ordered) {s : Nat → Vec3 K} {q : K} (hq : 0 ≤ q)
    (hs : ∀ n, b.major (s (n + 1)) ≤ (1 - q) * b.major (s n)) (c : Nat → K) (hc0 : c 0 = 0) (hc : ∀ n, c (n + 1) = c n + 1) (n : Nat) :
    (1 + c n * q) * (b.beta * ((s n).x * (s n).x + (s n).y * (s n).y)) ≤ b.major (s 0) := by
  have ha := h.alpha_pos
  have hb := h.beta_pos
  have pos : ∀ L : Vec3 K, b.beta * (L.x * L.x + L.y * L.y) ≤ b.major L := by
    intro L
    have := OrderedRing.mul_nonneg (Std.le_of_lt ha) (self_mul_nonneg L.x)
    rw [major_eq]; grind
  have pos' : ∀ L : Vec3 K, 0 ≤ b.beta * (L.x * L.x + L.y * L.y) := fun L =>
    OrderedRing.mul_nonneg (Std.le_of_lt hb) (by have := self_mul_nonneg L.x; have := self_mul_nonneg L.y; grind)
  have hcn : ∀ n, 0 ≤ c n := by
    intro n
    induction n with
    | zero => rw [hc0]; exact Std.le_refl _
    | succ n ih => rw [hc]; have := OrderedRing.zero_lt_one (R := K); grind
  have key : ∀ n, (1 + c n * q) * b.major (s n) ≤ b.major (s 0) := by
    intro n
    induction n with
    | zero => rw [hc0]; grind
    | succ n ih =>
      have h1 := hs n
      have h2 := hcn n
      have h3 := Std.le_trans (pos' (s n)) (pos (s n))
      have h4 := OrderedRing.mul_nonneg h2 hq
      have h5 := OrderedRing.mul_nonneg (a := 1 + (c n + 1) * q) (b := (1 - q) * b.major (s n) - b.major (s (n + 1))) (by grind) (by grind)
      have h6 := OrderedRing.mul_nonneg (OrderedRing.mul_nonneg hq hq) h3
      have h7 := OrderedRing.mul_nonneg h2 h6
      rw [hc]; grind
  have h1 := OrderedRing.mul_nonneg (a := 1 + c n * q) (b := b.major (s n) - b.beta * ((s n).x * (s n).x + (s n).y * (s n).y))
    (by have := OrderedRing.mul_nonneg (hcn n) hq; have := OrderedRing.zero_lt_one (R := K); grind) (by have := pos (s n); grind)
  have := key n
  grind

end Rigid

end PackingGyroFab
