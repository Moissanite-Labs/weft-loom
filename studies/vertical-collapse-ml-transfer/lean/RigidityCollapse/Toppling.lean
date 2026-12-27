import RigidityCollapse.Collapse
/-
What an asymmetric cut does. Lower bounds on the overturning moment, the exact reaction at release, the least
counter-cut, and the tilt left behind by a delay.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

section Toppling
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {ι : Type} [Enum ι]

/-! ### Supports on one side

`x j` is the horizontal offset of support `j` from the centre of mass and `r j` its upward reaction. -/

/-- If every remaining support is at least `d` to one side and can only push, the moment is at least `d` times the
supported load. -/
theorem one_sided_moment {x r : ι → K} {d : K} (hx : ∀ j, d ≤ x j) (hr : ∀ j, 0 ≤ r j) :
    d * sum r ≤ sum fun j => x j * r j := by
  rw [← mul_sum]
  exact sum_le fun j => by have := mul_nonneg (hr j) (show 0 ≤ x j - d by have := hx j; grind); grind

/-- **Drift bound.** Let `a` be the downward acceleration of the centre of mass, so that `M (g - a)` is the supported
load. The overturning moment is at least `M (g - a) d`. If the frame is still held up (`a ≤ 0`), it is at least
`M g d`. -/
theorem asymmetric_cut_moment {x r : ι → K} {M g a d : K} (hM : 0 < M) (hd : 0 < d) (hx : ∀ j, d ≤ x j)
    (hr : ∀ j, 0 ≤ r j) (newton : M * a = M * g - sum r) :
    M * (g - a) * d ≤ (sum fun j => x j * r j) ∧ (a ≤ 0 → M * g * d ≤ sum fun j => x j * r j) := by
  have b := one_sided_moment hx hr
  have e : sum r = M * (g - a) := by grind
  rw [e] at b
  refine ⟨by grind, fun h => ?_⟩
  have := mul_nonneg (mul_nonneg (Std.le_of_lt hM) (show 0 ≤ -a by grind)) (Std.le_of_lt hd); grind

/-- **Sharp exception.** With supports on one side only, the moment vanishes exactly in free fall, when the supports
carry nothing. -/
theorem moment_zero_iff_free_fall {x r : ι → K} {M g a d : K} (hM : 0 < M) (hd : 0 < d) (hx : ∀ j, d ≤ x j)
    (hr : ∀ j, 0 ≤ r j) (newton : M * a = M * g - sum r) : (sum fun j => x j * r j) = 0 ↔ a = g := by
  have b := one_sided_moment hx hr
  have s := sum_nonneg hr
  constructor
  · intro h
    have : sum r = 0 := by
      refine Classical.byContradiction fun n => ?_
      have := mul_pos hd (show 0 < sum r by grind); grind
    have : M * (a - g) = 0 := by grind
    have : M ≠ 0 := by grind
    grind
  · intro h
    have z : sum r = 0 := by subst h; grind
    exact sum_eq_zero fun j => by rw [(sum_eq_zero_iff hr).1 z j]; grind

/-! ### The instant of release

A rigid body of mass `M` and central inertia `I` rests on one remaining support at horizontal offset `d`, at a
height `h` below the centre of mass. `α` is the angular acceleration, `r` the vertical reaction. -/

/-- Support without horizontal force: the contact point has no vertical acceleration. -/
structure Release (M I g d a α r : K) : Prop where
  fall : M * a = M * g - r
  turn : I * α = r * d
  contact : a = α * d

/-- **Exact reaction after release.** The support carries `M g I / (I + M d²)`, less than the weight. The moment about
the centre of mass is positive but strictly less than `M g d`, and the moment `M g d` acts about the support. -/
theorem release_exact {M I g d a α r : K} (hM : 0 < M) (hI : 0 < I) (hg : 0 < g) (hd : 0 < d)
    (h : Release M I g d a α r) : r = M * g * I / (I + M * (d * d)) ∧ 0 < r * d ∧ r * d < M * g * d ∧
      (I + M * (d * d)) * α = M * g * d := by
  obtain ⟨h1, h2, h3⟩ := h
  have J : 0 < I + M * (d * d) := by have := mul_pos hM (mul_pos hd hd); grind
  have about : (I + M * (d * d)) * α = M * g * d := by subst h3; grind
  have key : (I + M * (d * d)) * r = M * g * I := by
    have e : r = M * g - M * (α * d) := by grind
    rw [e, show (I + M * (d * d)) * (M * g - M * (α * d))
      = (I + M * (d * d)) * (M * g) - M * d * ((I + M * (d * d)) * α) by grind, about]; grind
  have w := mul_pos hM hg
  have rp : 0 < r := pos_of_mul_pos J (by rw [key]; exact mul_pos w hI)
  have al : 0 < α := pos_of_mul_pos J (by rw [about]; exact mul_pos w hd)
  have ad := mul_pos hM (mul_pos al hd)
  refine ⟨(eq_div_iff J).2 key, mul_pos rp hd, ?_, about⟩
  have := mul_pos hd (show 0 < M * g - r by grind); grind

/-- A uniform beam of length `2 d` held at one end: the support carries a quarter of the weight. -/
theorem uniform_beam_release {M g d a α r : K} (hM : 0 < M) (hg : 0 < g) (hd : 0 < d)
    (h : Release M (M * (2 * d * (2 * d)) / 12) g d a α r) : r = M * g / 4 := by
  have I0 : 0 < M * (2 * d * (2 * d)) / 12 := by have := mul_pos hM (mul_pos hd hd); grind
  have := (release_exact hM I0 hg hd h).1
  have dd := mul_pos hM (mul_pos hd hd)
  have J : 0 < M * (2 * d * (2 * d)) / 12 + M * (d * d) := by grind
  rw [eq_div_iff J] at this
  have : M * (d * d) ≠ 0 := by grind
  have : M * (d * d) * (r - M * g / 4) = 0 := by grind
  grind

/-- Support that also holds horizontally with force `H`. The centre of mass sits at `(-d, h)` from the support. -/
structure PinnedRelease (M I g d h α r H : K) : Prop where
  across : M * -(α * h) = H
  down : M * (α * d) = M * g - r
  turn : I * α = r * d + H * h

/-- **A held base forces sideways momentum.** The support pushes with `H = -M α h`, towards the side of the removed
support, from the first instant and as long as the centre of mass is above the support. -/
theorem pinned_release {M I g d h α r H : K} (hM : 0 < M) (hI : 0 < I) (hg : 0 < g) (hd : 0 < d) (hh : 0 < h)
    (p : PinnedRelease M I g d h α r H) :
    α = M * g * d / (I + M * (d * d + h * h)) ∧ 0 < α ∧ H < 0 := by
  obtain ⟨h1, h2, h3⟩ := p
  have q := mul_pos hM (show 0 < d * d + h * h by have := mul_pos hd hd; have := mul_pos hh hh; grind)
  have J : 0 < I + M * (d * d + h * h) := by grind
  have about : (I + M * (d * d + h * h)) * α = M * g * d := by
    have : r = M * g - M * (α * d) := by grind
    subst this; subst h1; grind
  have al : 0 < α := pos_of_mul_pos J (by rw [about]; exact mul_pos (mul_pos hM hg) hd)
  refine ⟨(eq_div_iff J).2 about, al, ?_⟩
  have := mul_pos hM (mul_pos al hh); grind

/-! ### The least counter-cut

Column `j` stands at offset `x j` and holds with the constant force `F j`. A counter-cut removes `c j` of it. -/

/-- The counter-cut `c` is possible and restores a zero moment. -/
def CounterCut (x F c : ι → K) : Prop :=
  (∀ j, 0 ≤ c j ∧ c j ≤ F j) ∧ (sum fun j => x j * (F j - c j)) = 0

/-- **Lower bound by prices.** `y` prices the moment and `z j` the limit of column `j`. -/
theorem counter_cut_bound {x F c z : ι → K} {y : K} (h : CounterCut x F c) (hz : ∀ j, 0 ≤ z j)
    (price : ∀ j, y * x j ≤ 1 + z j) : y * (sum fun j => x j * F j) - (sum fun j => F j * z j) ≤ sum c := by
  obtain ⟨hc, bal⟩ := h
  rw [sum_congr (g := fun j => x j * F j - x j * c j) fun j => by grind, sum_sub] at bal
  rw [show (sum fun j => x j * F j) = sum fun j => x j * c j by grind, ← mul_sum, ← sum_sub]
  refine sum_le fun j => ?_
  have a := mul_nonneg (hc j).1 (show 0 ≤ 1 + z j - y * x j by have := price j; grind)
  have b := mul_nonneg (hz j) (show 0 ≤ F j - c j by have := (hc j).2; grind)
  grind

/-- **Least counter-cut.** Let the remaining columns have moment `M₀ > 0` and let `o` be the outermost one, strong
enough to supply `M₀ / x o`. Weakening it by `M₀ / x o` restores balance, and no counter-cut removes less. -/
theorem least_counter_cut [DecidableEq ι] {x F : ι → K} {o : ι} (ho : 0 < x o) (outer : ∀ j, x j ≤ x o)
    (hF : ∀ j, 0 ≤ F j) (pos : 0 ≤ sum fun j => x j * F j) (strong : (sum fun j => x j * F j) / x o ≤ F o) :
    CounterCut x F (fun j => if j = o then (sum fun j => x j * F j) / x o else 0) ∧
      ∀ c, CounterCut x F c → (sum fun j => x j * F j) / x o ≤ sum c := by
  have q := mul_div_self (b := sum fun j => x j * F j) ho
  constructor
  · refine ⟨fun j => ?_, ?_⟩
    · by_cases e : j = o
      · subst e; simp only [ite_true]; exact ⟨(le_div_iff ho).2 (by grind), strong⟩
      · simp only [e, ite_false]; exact ⟨Std.le_refl _, hF j⟩
    · rw [sum_congr (g := fun j => x j * F j - if j = o then x j * ((sum fun j => x j * F j) / x o) else 0) fun j => by
        split <;> grind, sum_sub, sum_ite_eq o fun j => x j * ((sum fun j => x j * F j) / x o)]
      grind
  · intro c hc
    have i0 := inv_pos ho
    have b := counter_cut_bound (y := (x o)⁻¹) (z := fun _ => 0) hc (fun _ => Std.le_refl _) fun j => by
      have := mul_nonneg (Std.le_of_lt i0) (show 0 ≤ x o - x j by have := outer j; grind); grind
    rw [sum_eq_zero (f := fun j => F j * 0) fun j => by grind] at b
    grind

/-- Removing a column of force `f` at `-d` from a balanced frame leaves the moment `d f`. If no column stands
farther out than its mirror partner, the least counter-cut is the full mirror column. -/
theorem mirror_cut_least [DecidableEq ι] {x F : ι → K} {o : ι} {d f : K} (hd : 0 < d) (hf : 0 ≤ f)
    (hF : ∀ j, 0 ≤ F j) (before : -d * f + (sum fun j => x j * F j) = 0) (xo : x o = d) (Fo : F o = f)
    (outer : ∀ j, x j ≤ d) {c : ι → K} (h : CounterCut x F c) : f ≤ sum c := by
  have M : (sum fun j => x j * F j) = d * f := by grind
  have e : (sum fun j => x j * F j) / x o = f := by rw [M, xo]; grind
  have := (least_counter_cut (x := x) (F := F) (o := o) (by rw [xo]; exact hd) (fun j => by rw [xo]; exact outer j) hF
    (by rw [M]; exact mul_nonneg (Std.le_of_lt hd) hf) (by rw [e, Fo]; exact Std.le_refl _)).2 c h
  rwa [e] at this

/-! ### Delay between a cut and its mirror cut -/

/-- One step of rotation under the moment `T`: angular velocity first, then the angle. -/
def turn (I dt T : K) (s : K × K) : K × K := (s.1 + dt * T / I, s.2 + dt * (s.1 + dt * T / I))

/-- `n` steps under a constant moment. -/
def turns (I dt T : K) : Nat → K × K → K × K
  | 0, s => s
  | n + 1, s => turn I dt T (turns I dt T n s)

theorem turns_spin {I : K} (hI : 0 < I) (dt T : K) (n : Nat) (s : K × K) :
    I * (turns I dt T n s).1 = I * s.1 + nat n * (dt * T) := by
  induction n with
  | zero => simp only [turns, nat_zero]; grind
  | succ n ih =>
    simp only [turns, turn, nat_succ]
    have := mul_div_self (b := dt * T) hI
    grind

theorem turns_tilt {I : K} (hI : 0 < I) (dt T : K) (n : Nat) (s : K × K) : 2 * I * (turns I dt T n s).2
    = 2 * I * s.2 + 2 * nat n * dt * (I * s.1) + nat n * (nat n + 1) * (dt * dt * T) := by
  induction n with
  | zero => simp only [turns, nat_zero]; grind
  | succ n ih =>
    have e := turns_spin hI dt T n s
    have := mul_div_self (b := dt * T) hI
    show 2 * I * ((turns I dt T n s).2 + dt * ((turns I dt T n s).1 + dt * T / I)) = _
    rw [show 2 * I * ((turns I dt T n s).2 + dt * ((turns I dt T n s).1 + dt * T / I))
      = 2 * I * (turns I dt T n s).2 + 2 * dt * (I * (turns I dt T n s).1) + 2 * dt * (I * (dt * T / I)) by grind,
      ih, e, this, nat_succ]
    grind

/-- `p` steps with moment `T` after the first cut, then `q` steps with the opposite moment `-S`, from rest. -/
def cutAndCounter (I dt T S : K) (p q : Nat) : K × K := turns I dt (-S) q (turns I dt T p (0, 0))

/-- **Shortest compensation.** The rotation has stopped or reversed after `q` counter-steps exactly when
`p T ≤ q S`, and it has stopped exactly when `p T = q S`. -/
theorem counter_steps {I dt T S : K} (hI : 0 < I) (hdt : 0 < dt) (p q : Nat) :
    ((cutAndCounter I dt T S p q).1 ≤ 0 ↔ nat p * T ≤ nat q * S) ∧
    ((cutAndCounter I dt T S p q).1 = 0 ↔ nat p * T = nat q * S) := by
  have e : I * (cutAndCounter I dt T S p q).1 = dt * (nat p * T - nat q * S) := by
    unfold cutAndCounter; rw [turns_spin hI, turns_spin hI]; grind
  generalize (cutAndCounter I dt T S p q).1 = w at *
  have I0 : I ≠ 0 := by grind
  have d0 : dt ≠ 0 := by grind
  constructor <;> constructor <;> intro h
  · refine le_of_mul_le_mul hdt ?_
    have := mul_nonneg (Std.le_of_lt hI) (show 0 ≤ -w by grind); grind
  · refine le_of_mul_le_mul hI ?_
    have := mul_nonneg (Std.le_of_lt hdt) (show 0 ≤ nat q * S - nat p * T by grind); grind
  · subst h
    have : dt * (nat p * T - nat q * S) = 0 := by grind
    grind
  · have : I * w = 0 := by grind
    grind

/-- **A late counter-cut leaves a tilt.** When the rotation has been stopped exactly, the angle is
`dt² T p (p + q) / (2 I)`, which is positive for every delay `p ≥ 1`. -/
theorem delay_leaves_tilt {I dt T S : K} (hI : 0 < I) (hdt : 0 < dt) (hT : 0 < T) {p q : Nat} (hp : 0 < p)
    (stop : (cutAndCounter I dt T S p q).1 = 0) :
    2 * I * (cutAndCounter I dt T S p q).2 = dt * dt * T * (nat p * (nat p + nat q)) ∧
      0 < (cutAndCounter I dt T S p q).2 := by
  have b := ((counter_steps hI hdt p q).2).1 stop
  have e : 2 * I * (cutAndCounter I dt T S p q).2 = dt * dt * T * (nat p * (nat p + nat q)) := by
    unfold cutAndCounter; rw [turns_tilt hI, turns_tilt hI, turns_spin hI]
    have : nat q * (nat q + 1) * (dt * dt * -S) = -(dt * dt * (nat q + 1) * (nat q * S)) := by grind
    rw [this, ← b]; grind
  refine ⟨e, ?_⟩
  have np := nat_pos (K := K) hp
  have nq := nat_nonneg (K := K) q
  refine pos_of_mul_pos (show 0 < 2 * I by grind) ?_
  rw [e]; exact mul_pos (mul_pos (mul_pos hdt hdt) hT) (mul_pos np (by grind))

/-- **Delay bound.** If the mirror column is cut `p` steps late and the frame then falls freely for `f` steps, the
final tilt is `dt² T p (p + 1 + 2 f) / (2 I)`. It stays within `Θ` exactly when `p (p + 1 + 2 f) ≤ 2 I Θ / (dt² T)`. -/
theorem delay_bound {I dt T Θ : K} (hI : 0 < I) (hdt : 0 < dt) (hT : 0 < T) (p f : Nat) :
    (turns I dt 0 f (turns I dt T p (0, 0))).2 ≤ Θ ↔
      nat p * (nat p + 1 + 2 * nat f) ≤ 2 * I * Θ / (dt * dt * T) := by
  have D := mul_pos (mul_pos hdt hdt) hT
  have e : 2 * I * (turns I dt 0 f (turns I dt T p (0, 0))).2
      = dt * dt * T * (nat p * (nat p + 1 + 2 * nat f)) := by
    rw [turns_tilt hI, turns_tilt hI, turns_spin hI]; grind
  rw [le_div_iff D, ← e]
  have I2 : 0 < 2 * I := by grind
  exact ⟨fun h => mul_le_mul_left (Std.le_of_lt I2) h, fun h => le_of_mul_le_mul I2 h⟩

end Toppling
end RigidityCollapse
