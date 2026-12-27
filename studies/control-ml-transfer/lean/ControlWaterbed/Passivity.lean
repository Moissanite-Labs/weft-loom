import ControlWaterbed.Energy
import ControlWaterbed.Stein
/-
Two sufficient conditions for feedback: small gains, where the product of the gains is below 1, and passivity, where
the gains may be as large as one likes.
-/
namespace ControlWaterbed

/-! ### Small gains -/

section SmallGain
variable {n m : Nat}

/-- `|G u|^2 <= g^2 |u|^2` over every horizon. `G` may be nonlinear and may have memory. -/
def FiniteGain (G : (Nat → Vec n) → Nat → Vec m) (g : Rat) : Prop := ∀ u N, energy (G u) N ≤ g * g * energy u N

/-- If `e = w + v` and `|v| <= g |e|` with `g < 1`, then `(1 - g) |e| <= |w|`. -/
theorem loop_bound {e w v : Nat → Vec n} {g : Rat} {N : Nat} (h : ∀ k, k < N → e k = w k + v k) (h0 : 0 ≤ g) (h1 : g < 1)
    (hv : energy v N ≤ g * g * energy e N) : (1 - g) * (1 - g) * energy e N ≤ energy w N := by
  by_cases hg : g = 0
  · have hv0 : energy v N ≤ 0 := by rw [hg] at hv; grind
    have h2 : energy e N = energy w N := psum_congr fun k hk => by
      rw [h k hk, energy_zero hv0 k hk, add_zero]
    rw [hg, h2]; grind
  · have hp : 0 < g := by grind
    have h2 : 0 ≤ psum (fun k => dot (g ∙ e k - v k) (g ∙ e k - v k)) N := psum_nonneg fun k _ => dot_self_nonneg _
    have h3 : psum (fun k => dot (g ∙ e k - v k) (g ∙ e k - v k)) N
        = g * energy w N - g * (1 - g) * energy e N + (1 - g) * energy v N := by
      unfold energy
      rw [← psum_mul_left, ← psum_mul_left, ← psum_mul_left, ← psum_sub, ← psum_add]
      refine psum_congr fun k hk => ?_
      have h4 : w k = e k - v k := by rw [h k hk]; funext i; simp only [sub_at, add_at]; grind
      rw [h4]
      simp only [dot_sub, sub_dot, dot_scale, scale_dot, dot_comm (v k) (e k)]
      grind
    rw [h3] at h2
    have h5 := mul_le_left hv (show 0 ≤ 1 - g by grind)
    refine Rat.le_of_mul_le_mul_left ?_ hp
    grind

/-- **Small gain.** Two operators with gains `g₁ g₂ < 1` in a loop: the error is bounded by the disturbance, for
every horizon and for either sign of the feedback, since `-G₂` has the same gain as `G₂`. -/
theorem small_gain {G₁ : (Nat → Vec n) → Nat → Vec m} {G₂ : (Nat → Vec m) → Nat → Vec n} {g₁ g₂ : Rat}
    (h₁ : FiniteGain G₁ g₁) (h₂ : FiniteGain G₂ g₂) (p₁ : 0 ≤ g₁) (p₂ : 0 ≤ g₂) (hp : g₁ * g₂ < 1)
    {e w : Nat → Vec n} (h : ∀ k, e k = w k + G₂ (G₁ e) k) (N : Nat) :
    (1 - g₁ * g₂) * (1 - g₁ * g₂) * energy e N ≤ energy w N := by
  refine loop_bound (fun k _ => h k) (Rat.mul_nonneg p₁ p₂) hp ?_
  have k1 := h₂ (G₁ e) N
  have k2 := mul_le_left (h₁ e N) (sq_nonneg g₂)
  grind

theorem finiteGain_neg {G : (Nat → Vec n) → Nat → Vec m} {g : Rat} (h : FiniteGain G g) :
    FiniteGain (fun u k => -G u k) g := by
  intro u N
  have : energy (fun k => -G u k) N = energy (G u) N := psum_congr fun k _ => by
    have e : -G u k = (-1 : Rat) ∙ G u k := by funext i; simp only [neg_at, scale_at]; grind
    show dot (-G u k) (-G u k) = _
    rw [e, dot_scale, scale_dot]; grind
  rw [this]; exact h u N

/-- Repeating a map. -/
def repeated {X : Type} (F : X → X) (x : X) : Nat → X
  | 0 => x
  | k + 1 => F (repeated F x k)

/-- **Small gain for maps.** If `f` and `g` stretch distances by at most `a` and `b` with `a b < 1`, the loop
`g ∘ f` brings any two motions together at the rate `(a b)^k`, and it has at most one fixed point. -/
theorem contraction_loop {X Y : Type} {dX : X → X → Rat} {dY : Y → Y → Rat} {f : X → Y} {g : Y → X} {a b : Rat}
    (h0 : ∀ x y, 0 ≤ dX x y) (hd : ∀ x y, dX x y = 0 → x = y) (a0 : 0 ≤ a) (b0 : 0 ≤ b) (hab : a * b < 1)
    (hf : ∀ x y, dY (f x) (f y) ≤ a * dX x y) (hg : ∀ x y, dX (g x) (g y) ≤ b * dY x y) :
    (∀ x y k, dX (repeated (fun z => g (f z)) x k) (repeated (fun z => g (f z)) y k) ≤ (a * b) ^ k * dX x y) ∧
    (∀ x y, Tends (fun k => dX (repeated (fun z => g (f z)) x k) (repeated (fun z => g (f z)) y k)) 0) ∧
    ∀ x y, g (f x) = x → g (f y) = y → x = y := by
  have p := Rat.mul_nonneg a0 b0
  have one : ∀ x y, dX (g (f x)) (g (f y)) ≤ a * b * dX x y := by
    intro x y
    have h1 := hg (f x) (f y)
    have h2 := mul_le_left (hf x y) b0
    grind
  have all : ∀ x y k, dX (repeated (fun z => g (f z)) x k) (repeated (fun z => g (f z)) y k) ≤ (a * b) ^ k * dX x y := by
    intro x y k
    induction k with
    | zero => rw [Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
    | succ k ih =>
      have h1 := one (repeated (fun z => g (f z)) x k) (repeated (fun z => g (f z)) y k)
      have h2 := mul_le_left ih p
      show dX (g (f _)) (g (f _)) ≤ _
      rw [Rat.pow_succ]; grind
  refine ⟨all, fun x y => ?_, fun x y hx hy => hd x y ?_⟩
  · exact tends_of_abs_le (tends_geometric (c := dX x y) p hab) fun k => by
      have h1 := all x y k
      have h2 := h0 (repeated (fun z => g (f z)) x k) (repeated (fun z => g (f z)) y k)
      exact ⟨by grind, by grind⟩
  · have h1 := one x y
    rw [hx, hy] at h1
    have h2 := h0 x y
    apply Classical.byContradiction
    intro h3
    have := Rat.mul_pos (show 0 < 1 - a * b by grind) (show 0 < dX x y by grind)
    grind

end SmallGain

/-! ### Passivity -/

/-- A system with states in `X` and scalar input and output. -/
structure Block (X : Type) where
  next : X → Rat → X
  out : X → Rat → Rat

/-- `V` stores at most what the input supplies and loses the fraction `a` in every step. -/
def Passive {X : Type} (S : Block X) (V : X → Rat) (a : Rat) : Prop :=
  (∀ x, 0 ≤ V x) ∧ ∀ x u, V (S.next x u) ≤ (1 - a) * V x + u * S.out x u

/-- A motion of the negative feedback loop: `u₁ = -y₂`, `u₂ = y₁`. -/
structure Feedback {X Y : Type} (S₁ : Block X) (S₂ : Block Y) (x : Nat → X) (y : Nat → Y) (u v : Nat → Rat) : Prop where
  first : ∀ k, x (k + 1) = S₁.next (x k) (u k)
  second : ∀ k, y (k + 1) = S₂.next (y k) (v k)
  minus : ∀ k, u k = -S₂.out (y k) (v k)
  plus : ∀ k, v k = S₁.out (x k) (u k)

/-- **Passivity theorem.** In the loop the supplies cancel, so `V₁ + V₂` shrinks by `1 - a` in every step. No bound on
the gains is needed, and the blocks may be nonlinear. -/
theorem passive_feedback {X Y : Type} {S₁ : Block X} {S₂ : Block Y} {V₁ : X → Rat} {V₂ : Y → Rat} {a : Rat}
    (h₁ : Passive S₁ V₁ a) (h₂ : Passive S₂ V₂ a) (ha : a ≤ 1) {x : Nat → X} {y : Nat → Y} {u v : Nat → Rat}
    (h : Feedback S₁ S₂ x y u v) (k : Nat) : V₁ (x k) + V₂ (y k) ≤ (1 - a) ^ k * (V₁ (x 0) + V₂ (y 0)) := by
  induction k with
  | zero => rw [Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
  | succ k ih =>
    have k1 := h₁.2 (x k) (u k)
    have k2 := h₂.2 (y k) (v k)
    have k3 := h.minus k
    have k4 := h.plus k
    rw [← h.first] at k1
    rw [← h.second] at k2
    rw [← k4] at k1
    have k5 : u k * v k + v k * S₂.out (y k) (v k) = 0 := by rw [k3]; grind
    have k6 := mul_le_left ih (show 0 ≤ 1 - a by grind)
    rw [Rat.pow_succ]
    grind

theorem passive_feedback_vanishes {X Y : Type} {S₁ : Block X} {S₂ : Block Y} {V₁ : X → Rat} {V₂ : Y → Rat} {a : Rat}
    (h₁ : Passive S₁ V₁ a) (h₂ : Passive S₂ V₂ a) (h0 : 0 < a) (ha : a ≤ 1) {x : Nat → X} {y : Nat → Y}
    {u v : Nat → Rat} (h : Feedback S₁ S₂ x y u v) : Tends (fun k => V₁ (x k) + V₂ (y k)) 0 :=
  tends_of_abs_le (tends_geometric (c := V₁ (x 0) + V₂ (y 0)) (a := 1 - a) (by grind) (by grind)) fun k => by
    have k1 := passive_feedback h₁ h₂ ha h k
    have k2 := h₁.1 (x k)
    have k3 := h₂.1 (y k)
    exact ⟨by grind, by grind⟩

/-! ### Blocks with one rational state -/

/-- The block `x' = a x + b u`, `y = c x + d u`. -/
def lin (a b c d : Rat) : Block Rat := ⟨fun x u => a * x + b * u, fun x u => c * x + d * u⟩

/-- The states of a block driven by `u`. -/
def Block.run {X : Type} (S : Block X) (x : X) (u : Nat → Rat) : Nat → X
  | 0 => x
  | k + 1 => S.next (Block.run S x u k) (u k)

/-- `g` bounds the squared gain of the block: `|y|^2 <= g |u|^2 + (a term that depends on the start only)`. -/
def SquaredGain {X : Type} (S : Block X) (g : Rat) : Prop :=
  ∀ x, ∃ c, ∀ u N, psum (fun k => S.out (S.run x u k) (u k) * S.out (S.run x u k) (u k)) N ≤ g * psum (fun k => u k * u k) N + c

/-- A block with one state, started at zero, as an operator on signals. -/
def Block.signal (S : Block Rat) (u : Nat → Vec 1) (k : Nat) : Vec 1 := fun _ => S.out (S.run 0 (fun j => u j 0) k) (u k 0)

/-- **Certificate for a gain.** If a stored energy `p x^2` satisfies `p x'^2 + y^2 <= p x^2 + g^2 u^2`, the gain of the
block is at most `g`. -/
theorem lin_gain {a b c d p g : Rat} (hp : 0 ≤ p)
    (h : ∀ x u : Rat, p * (a * x + b * u) * (a * x + b * u) + (c * x + d * u) * (c * x + d * u) ≤ p * x * x + g * g * (u * u)) :
    FiniteGain (lin a b c d).signal g := by
  intro u N
  have one : ∀ v : Vec 1, dot v v = v 0 * v 0 := fun v => by
    show sum _ = _; simp only [sum]; grind
  have key : psum (fun k => dot ((lin a b c d).signal u k) ((lin a b c d).signal u k)) N
      + p * (lin a b c d).run 0 (fun j => u j 0) N * (lin a b c d).run 0 (fun j => u j 0) N
      ≤ g * g * psum (fun k => dot (u k) (u k)) N := by
    induction N with
    | zero => show 0 + p * 0 * 0 ≤ g * g * 0; grind
    | succ N ih =>
      have h1 := h ((lin a b c d).run 0 (fun j => u j 0) N) (u N 0)
      have e1 : (lin a b c d).signal u N 0 = c * (lin a b c d).run 0 (fun j => u j 0) N + d * u N 0 := rfl
      have e2 : (lin a b c d).run 0 (fun j => u j 0) (N + 1) = a * (lin a b c d).run 0 (fun j => u j 0) N + b * u N 0 := rfl
      simp only [psum]
      rw [one, one, e1, e2]
      grind
  have h2 := Rat.mul_nonneg hp (sq_nonneg ((lin a b c d).run 0 (fun j => u j 0) N))
  unfold energy
  grind

/-- The response of a linear block to a constant input, in steady state. -/
def dcGain (a b c d : Rat) : Rat := c * (b / (1 - a)) + d

/-- **A lower bound for the gain.** The squared gain of a linear block is at least the square of its steady response
to a constant. -/
theorem gain_ge_dc {a b c d g : Rat} (ha : a ≠ 1) (h : SquaredGain (lin a b c d) g) :
    dcGain a b c d * dcGain a b c d ≤ g := by
  obtain ⟨r, hr⟩ := h (b / (1 - a))
  have still : ∀ k, (lin a b c d).run (b / (1 - a)) (fun _ => 1) k = b / (1 - a) := by
    intro k
    induction k with
    | zero => rfl
    | succ k ih =>
      show a * (lin a b c d).run (b / (1 - a)) (fun _ => 1) k + b * 1 = _
      rw [ih]; grind
  have h1 : ∀ N : Nat, (N : Rat) * (dcGain a b c d * dcGain a b c d) ≤ g * N + r := by
    intro N
    have h2 := hr (fun _ => 1) N
    rw [psum_congr (g := fun _ => dcGain a b c d * dcGain a b c d) fun k _ => by
      rw [still]; show (c * (b / (1 - a)) + d * 1) * (c * (b / (1 - a)) + d * 1) = _; unfold dcGain; grind,
      psum_const, psum_const] at h2
    grind
  apply Rat.not_lt.1
  intro hc
  obtain ⟨N, hN⟩ := exists_nat_gt (r / (dcGain a b c d * dcGain a b c d - g))
  rw [Rat.div_lt_iff (by grind)] at hN
  have := h1 N
  grind

/-- Passivity of a linear block, as a condition on a quadratic form in state and input. -/
theorem lin_passive {a b c d p q : Rat} (hp : 0 ≤ p)
    (h : ∀ x u : Rat, p * (a * x + b * u) * (a * x + b * u) ≤ (1 - q) * (p * x * x) + u * (c * x + d * u)) :
    Passive (lin a b c d) (fun x => p * x * x) q :=
  ⟨fun x => by have := Rat.mul_nonneg hp (sq_nonneg x); grind, h⟩

/-! ### Passive blocks of any gain -/

/-- The block `x' = x / 2 + u`, `y = p (x + u)`. -/
def lag (p : Rat) : Block Rat := lin (1 / 2) 1 p p

/-- The energy `p x^2` of the block changes by exactly the supply `u y` and the loss `3/4`. -/
theorem lag_balance (p x u : Rat) :
    p * (lag p).next x u * (lag p).next x u = (1 - 3 / 4) * (p * x * x) + u * (lag p).out x u := by
  show p * (1 / 2 * x + 1 * u) * (1 / 2 * x + 1 * u) = _ + u * (p * x + p * u); grind

theorem lag_passive {p : Rat} (hp : 0 ≤ p) : Passive (lag p) (fun x => p * x * x) (3 / 4) :=
  lin_passive hp fun x u => by
    have h : p * (1 / 2 * x + 1 * u) * (1 / 2 * x + 1 * u) = (1 - 3 / 4) * (p * x * x) + u * (p * x + p * u) := lag_balance p x u
    rw [h]; exact Rat.le_refl

/-- The gain of the block is exactly `3 p`. -/
theorem lag_gain {p : Rat} (g : Rat) : SquaredGain (lag p) g ↔ 3 * p * (3 * p) ≤ g := by
  constructor
  · intro h
    have h1 := gain_ge_dc (by decide +kernel) h
    have e : dcGain (1 / 2) 1 p p = 3 * p := by unfold dcGain; grind
    rwa [e] at h1
  · intro hg x
    refine ⟨3 * (p * p) * (x * x), fun u N => ?_⟩
    -- the storage 3 p^2 x^2 certifies the gain
    have h1 : psum (fun k => (lag p).out ((lag p).run x u k) (u k) * (lag p).out ((lag p).run x u k) (u k)) N
        + 3 * (p * p) * ((lag p).run x u N * (lag p).run x u N)
        ≤ 3 * p * (3 * p) * psum (fun k => u k * u k) N + 3 * (p * p) * (x * x) := by
      induction N with
      | zero => show 0 + 3 * (p * p) * (x * x) ≤ 3 * p * (3 * p) * 0 + _; grind
      | succ N ih =>
        simp only [psum]
        have e1 : (lag p).out ((lag p).run x u N) (u N) = p * (lag p).run x u N + p * u N := rfl
        have e2 : (lag p).run x u (N + 1) = 1 / 2 * (lag p).run x u N + 1 * u N := rfl
        rw [e1, e2]
        have h2 := sq_nonneg (p * ((lag p).run x u N - 2 * u N))
        generalize (lag p).run x u N = y at *
        generalize u N = v at *
        generalize psum (fun k => u k * u k) N = s at *
        grind
    have h2 := Rat.mul_nonneg (sq_nonneg p) (sq_nonneg ((lag p).run x u N))
    have h3 : 0 ≤ psum (fun k => u k * u k) N := psum_nonneg fun k _ => sq_nonneg _
    have h4 := mul_le_right hg h3
    grind

/-- **The small gain condition is not necessary, by any margin.** For every `G` there is a loop of two strictly passive
blocks whose squared gains have a product above `G` whatever valid bounds are used, and whose total energy still falls
to exactly one quarter in every step. -/
theorem passive_with_any_gain (G : Rat) : ∃ p : Rat, 0 < p ∧ Passive (lag p) (fun x => p * x * x) (3 / 4) ∧
    (∀ g₁ g₂, SquaredGain (lag p) g₁ → SquaredGain (lag p) g₂ → G < g₁ * g₂) ∧
    ∀ x y u v, Feedback (lag p) (lag p) x y u v → ∀ k,
      p * x k * x k + p * y k * y k = (1 / 4) ^ k * (p * x 0 * x 0 + p * y 0 * y 0) := by
  have h0 := le_larger_right G 0
  have h1 := le_larger_left G 0
  generalize larger G 0 = q at *
  refine ⟨1 + q, by grind, lag_passive (by grind), fun g₁ g₂ hg₁ hg₂ => ?_, fun x y u v h k => ?_⟩
  · have k1 := (lag_gain g₁).1 hg₁
    have k2 := (lag_gain g₂).1 hg₂
    have k3 := Rat.mul_nonneg h0 h0
    have k4 : 1 + q ≤ 3 * (1 + q) * (3 * (1 + q)) := by grind
    have k5 : (1 : Rat) ≤ 3 * (1 + q) * (3 * (1 + q)) := by grind
    have k6 := mul_le_mul' (Rat.le_trans k4 k1) (Rat.le_trans k5 k2) (by decide) (by grind)
    grind
  · induction k with
    | zero => rw [Rat.pow_zero, Rat.one_mul]
    | succ k ih =>
      have k1 := lag_balance (1 + q) (x k) (u k)
      have k2 := lag_balance (1 + q) (y k) (v k)
      rw [← h.first] at k1
      rw [← h.second] at k2
      rw [← h.plus] at k1
      have k3 : u k * v k + v k * (lag (1 + q)).out (y k) (v k) = 0 := by rw [h.minus k]; grind
      rw [Rat.pow_succ, k1, k2]
      grind

end ControlWaterbed
