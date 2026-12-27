import RigidityCollapse.Prestress
/-
A frame of point masses that falls under gravity while members and supports are removed. Time advances in
exact steps: velocities first, then positions with the new velocities. This scheme changes linear and angular
momentum only through the ground, for every step size and every history of member forces.
Axis `0` is horizontal, axis `1` is vertical.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

/-- Positions and velocities. -/
structure State (V K : Type) where
  pos : V × Fin 2 → K
  vel : V × Fin 2 → K

/-- One time step: its length, the tension per unit length in every member, the ground reaction on every mass.
A removed member has tension zero and a removed support has reaction zero. -/
structure Load (V ε K : Type) where
  dt : K
  w : ε → K
  R : V × Fin 2 → K

section Dynamics
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {V ε : Type} [Enum V] [DecidableEq V] [Enum ε]

/-- Force on each mass: ground reaction, member tensions, weight. -/
def total (G : Graph V ε) (m : V → K) (g : K) (l : Load V ε K) (p : V × Fin 2 → K) : V × Fin 2 → K :=
  fun x => l.R x - force G p l.w x - if x.2 = 1 then m x.1 * g else 0

def step (G : Graph V ε) (m : V → K) (g : K) (l : Load V ε K) (s : State V K) : State V K :=
  let v : V × Fin 2 → K := fun x => s.vel x + l.dt * total G m g l s.pos x / m x.1
  ⟨fun x => s.pos x + l.dt * v x, v⟩

/-- The motion under a sequence of loads. -/
def run (G : Graph V ε) (m : V → K) (g : K) (l : Nat → Load V ε K) (s : State V K) : Nat → State V K
  | 0 => s
  | n + 1 => step G m g (l n) (run G m g l s n)

/-- Sum over the masses of a component. -/
def side (c : Fin 2) (f : V × Fin 2 → K) : K := sum fun i => f (i, c)
/-- Moment about the origin of a force field `f` at positions `p`. -/
def moment (p f : V × Fin 2 → K) : K := sum fun i => p (i, 0) * f (i, 1) - p (i, 1) * f (i, 0)

def momentum (m : V → K) (c : Fin 2) (s : State V K) : K := sum fun i => m i * s.vel (i, c)
/-- Coordinates of the centre of mass. -/
def center (m : V → K) (c : Fin 2) (s : State V K) : K := (sum fun i => m i * s.pos (i, c)) / sum m
/-- Angular momentum about the centre of mass. -/
def spin (m : V → K) (s : State V K) : K := sum fun i => m i * ((s.pos (i, 0) - center m 0 s) * s.vel (i, 1)
  - (s.pos (i, 1) - center m 1 s) * s.vel (i, 0))
/-- Moment of the ground reactions about the centre of mass. -/
def torque (m : V → K) (R : V × Fin 2 → K) (s : State V K) : K :=
  sum fun i => (s.pos (i, 0) - center m 0 s) * R (i, 1) - (s.pos (i, 1) - center m 1 s) * R (i, 0)
/-- Moment of the vertical reactions alone. -/
def baseMoment (m : V → K) (R : V × Fin 2 → K) (s : State V K) : K :=
  sum fun i => (s.pos (i, 0) - center m 0 s) * R (i, 1)

/-! ### Member forces never move the balance -/

/-- Member forces have no resultant. -/
theorem internal_side (G : Graph V ε) (p : V × Fin 2 → K) (w : ε → K) (c : Fin 2) : side c (force G p w) = 0 := by
  have t : Triv p fun x : V × Fin 2 => if x.2 = c then (1 : K) else 0 :=
    ⟨fun a => if a = c then 1 else 0, fun _ _ => 0, fun _ _ => by grind, fun i a => by
      rw [sum_eq_zero fun b => by grind]; grind⟩
  have h := force_triv G w t
  rw [dot, sum_prod] at h
  rw [← h, side]
  refine sum_congr fun i => ?_
  rw [← sum_ite_eq c fun a => force G p w (i, a)]
  exact sum_congr fun a => by split <;> grind

/-- Member forces have no moment. -/
theorem internal_moment (G : Graph V ε) (p : V × Fin 2 → K) (w : ε → K) : moment p (force G p w) = 0 := by
  have t : Triv p fun x : V × Fin 2 => if x.2 = 0 then -p (x.1, 1) else p (x.1, 0) := by
    refine ⟨fun _ => 0, fun a b => if a = b then 0 else if a = 0 then -1 else 1, fun a b => ?_, fun i a => ?_⟩
    · match a, b with
      | 0, 0 => simp; grind
      | 0, 1 => simp
      | 1, 0 => simp; grind
      | 1, 1 => simp; grind
    · match a with
      | 0 => simp only [sum_fin_succ, sum_fin_zero]; simp; grind
      | 1 => simp only [sum_fin_succ, sum_fin_zero]; simp; grind
  have h := force_triv G w t
  rw [dot, sum_prod] at h
  rw [← h, moment]
  refine sum_congr fun i => ?_
  simp only [sum_fin_succ, sum_fin_zero]; simp; grind

/-! ### Exact balance laws -/

theorem spin_eq (m : V → K) (s : State V K) : spin m s
    = (sum fun i => s.pos (i, 0) * (m i * s.vel (i, 1)) - s.pos (i, 1) * (m i * s.vel (i, 0)))
      - (center m 0 s * momentum m 1 s - center m 1 s * momentum m 0 s) := by
  unfold spin momentum
  rw [← mul_sum, ← mul_sum, ← sum_sub, ← sum_sub]
  exact sum_congr fun i => by grind

theorem torque_eq (m : V → K) (R : V × Fin 2 → K) (s : State V K) :
    torque m R s = moment s.pos R - (center m 0 s * side 1 R - center m 1 s * side 0 R) := by
  unfold torque moment side
  rw [← mul_sum, ← mul_sum, ← sum_sub, ← sum_sub]
  exact sum_congr fun i => by grind

section Balance
variable {G : Graph V ε} {m : V → K} {g : K} (hm : ∀ i, 0 < m i)
include hm

theorem step_vel (l : Load V ε K) (s : State V K) (x : V × Fin 2) :
    m x.1 * (step G m g l s).vel x = m x.1 * s.vel x + l.dt * total G m g l s.pos x := by
  have := hm x.1
  show m x.1 * (s.vel x + l.dt * total G m g l s.pos x / m x.1) = _
  have := mul_div_self (b := l.dt * total G m g l s.pos x) this
  grind

theorem side_total (l : Load V ε K) (p : V × Fin 2 → K) (c : Fin 2) :
    side c (total G m g l p) = side c l.R - if c = 1 then sum m * g else 0 := by
  unfold side total
  rw [sum_sub, sum_sub, show (sum fun i => force G p l.w (i, c)) = 0 from internal_side G p l.w c]
  by_cases h : c = 1
  · subst h; simp only [ite_true]; rw [sum_mul]; grind
  · simp only [h, ite_false]; rw [sum_zero]; grind

/-- **Momentum changes only through the ground** (and, vertically, through the weight). -/
theorem momentum_step (l : Load V ε K) (s : State V K) (c : Fin 2) : momentum m c (step G m g l s)
    = momentum m c s + l.dt * (side c l.R - if c = 1 then sum m * g else 0) := by
  rw [← side_total (G := G) hm l s.pos c]
  unfold momentum side
  rw [← mul_sum, ← sum_add]
  exact sum_congr fun i => step_vel hm l s (i, c)

theorem mass_pos (i : V) : 0 < sum m := sum_pos (fun i => Std.le_of_lt (hm i)) (hm i)

/-- The centre of mass moves with the momentum. -/
theorem center_step (l : Load V ε K) (s : State V K) (c : Fin 2) :
    center m c (step G m g l s) = center m c s + l.dt * (momentum m c (step G m g l s) / sum m) := by
  unfold center momentum
  rw [show (sum fun i => m i * (step G m g l s).pos (i, c)) = (sum fun i => m i * s.pos (i, c))
    + l.dt * sum fun i => m i * (step G m g l s).vel (i, c) by
      rw [← mul_sum, ← sum_add]; exact sum_congr fun i => by
        show m i * (s.pos (i, c) + l.dt * (step G m g l s).vel (i, c)) = _
        grind]
  grind

/-- **Angular momentum changes only through the moment of the ground reactions.** Exact for every step size. -/
theorem spin_step [ne : Nonempty V] (l : Load V ε K) (s : State V K) :
    spin m (step G m g l s) = spin m s + l.dt * torque m l.R s := by
  obtain ⟨i0⟩ := ne
  have M := mass_pos hm i0
  have M0 : sum m ≠ 0 := by grind
  rw [spin_eq, spin_eq, torque_eq, center_step hm, center_step hm]
  -- the new positions differ from the old ones by multiples of the new velocities, which carry no moment
  have a : (sum fun i => (step G m g l s).pos (i, 0) * (m i * (step G m g l s).vel (i, 1))
        - (step G m g l s).pos (i, 1) * (m i * (step G m g l s).vel (i, 0)))
      = (sum fun i => s.pos (i, 0) * (m i * s.vel (i, 1)) - s.pos (i, 1) * (m i * s.vel (i, 0)))
        + l.dt * (moment s.pos l.R - center m 0 s * (sum m * g)) := by
    have weight : center m 0 s * (sum m * g) = sum fun i => s.pos (i, 0) * (m i * g) := by
      rw [show (sum fun i => s.pos (i, 0) * (m i * g)) = (sum fun i => m i * s.pos (i, 0)) * g by
        rw [← sum_mul]; exact sum_congr fun i => by grind]
      unfold center; grind
    rw [weight, show moment s.pos l.R = moment s.pos l.R - moment s.pos (force G s.pos l.w) by
      rw [internal_moment]; grind]
    unfold moment
    rw [← sum_sub, ← sum_sub, ← mul_sum, ← sum_add]
    refine sum_congr fun i => ?_
    have v0 := step_vel (G := G) (g := g) hm l s (i, 0)
    have v1 := step_vel (G := G) (g := g) hm l s (i, 1)
    simp only [total, show ((0 : Fin 2) = 1) = False by simp, ite_true, ite_false] at v0 v1
    show (s.pos (i, 0) + l.dt * (step G m g l s).vel (i, 0)) * (m i * (step G m g l s).vel (i, 1))
      - (s.pos (i, 1) + l.dt * (step G m g l s).vel (i, 1)) * (m i * (step G m g l s).vel (i, 0)) = _
    generalize (step G m g l s).vel (i, 0) = u0 at *
    generalize (step G m g l s).vel (i, 1) = u1 at *
    rw [show (s.pos (i, 0) + l.dt * u0) * (m i * u1) - (s.pos (i, 1) + l.dt * u1) * (m i * u0)
      = s.pos (i, 0) * (m i * u1) - s.pos (i, 1) * (m i * u0) by grind, v0, v1]
    grind
  rw [a, momentum_step hm, momentum_step hm]
  simp only [show ((0 : Fin 2) = 1) = False by simp, ite_true, ite_false]
  grind

end Balance

/-! ### Zero drift -/

/-- All horizontal reactions act at one height. -/
def LevelBase (R : V × Fin 2 → K) (s : State V K) : Prop := ∃ h, ∀ i, R (i, 0) ≠ 0 → s.pos (i, 1) = h

/-- With a level base and no net horizontal reaction, the overturning moment is the moment of the vertical
reactions. -/
theorem torque_level {m : V → K} {R : V × Fin 2 → K} {s : State V K} (lv : LevelBase R s) (h : side 0 R = 0) :
    torque m R s = baseMoment m R s := by
  obtain ⟨y, hy⟩ := lv
  unfold torque baseMoment
  rw [sum_sub, sum_congr (f := fun i => (s.pos (i, 1) - center m 1 s) * R (i, 0))
    (g := fun i => (y - center m 1 s) * R (i, 0)) fun i => by
      by_cases e : R (i, 0) = 0
      · rw [e]; grind
      · rw [hy i e], mul_sum, show (sum fun i => R (i, 0)) = 0 from h]
  grind

section Drift
variable {G : Graph V ε} {m : V → K} {g : K} {l : Nat → Load V ε K} {s : State V K}

/-- Momentum is the time integral of the horizontal reaction. -/
theorem momentum_integral (hm : ∀ i, 0 < m i) (n : Nat) : momentum m 0 (run G m g l s n)
    = momentum m 0 s + rsum n fun k => (l k).dt * side 0 (l k).R := by
  induction n with
  | zero => show _ = _ + 0; simp only [run]; grind
  | succ n ih =>
    rw [run, momentum_step hm, ih, rsum]
    simp only [show ((0 : Fin 2) = 1) = False by simp, ite_false]; grind

/-- Angular momentum is the time integral of the overturning moment. -/
theorem spin_integral [Nonempty V] (hm : ∀ i, 0 < m i) (n : Nat) : spin m (run G m g l s n)
    = spin m s + rsum n fun k => (l k).dt * torque m (l k).R (run G m g l s k) := by
  induction n with
  | zero => show _ = _ + 0; simp only [run]; grind
  | succ n ih => rw [run, spin_step hm, ih, rsum]; grind

/-- **Zero-lateral-drift theorem.** Let the frame start with no horizontal and no angular momentum and stand on a
level base. Both stay zero at all times if and only if at every step the horizontal reactions cancel and the
vertical reactions have no moment about the centre of mass. Member forces and removals do not matter. -/
theorem zero_drift_iff [Nonempty V] (hm : ∀ i, 0 < m i) (hdt : ∀ n, 0 < (l n).dt)
    (p0 : momentum m 0 s = 0) (s0 : spin m s = 0) (lv : ∀ n, LevelBase (l n).R (run G m g l s n)) :
    (∀ n, momentum m 0 (run G m g l s n) = 0 ∧ spin m (run G m g l s n) = 0) ↔
      ∀ n, side 0 (l n).R = 0 ∧ baseMoment m (l n).R (run G m g l s n) = 0 := by
  constructor
  · intro h n
    have dt := hdt n
    have a := momentum_step (G := G) (g := g) hm (l n) (run G m g l s n) 0
    have b := spin_step (G := G) (g := g) hm (l n) (run G m g l s n)
    have e : ∀ k, run G m g l s (k + 1) = step G m g (l k) (run G m g l s k) := fun _ => rfl
    rw [← e, (h (n + 1)).1, (h n).1] at a
    rw [← e, (h (n + 1)).2, (h n).2] at b
    simp only [show ((0 : Fin 2) = 1) = False by simp, ite_false] at a
    have r : side 0 (l n).R = 0 := by grind
    rw [torque_level (lv n) r] at b
    exact ⟨r, by grind⟩
  · intro h n
    induction n with
    | zero => exact ⟨p0, s0⟩
    | succ n ih =>
      obtain ⟨r, b⟩ := h n
      refine ⟨?_, ?_⟩
      · rw [run, momentum_step hm, ih.1, r]
        simp only [show ((0 : Fin 2) = 1) = False by simp, ite_false]; grind
      · rw [run, spin_step hm, ih.2, torque_level (lv n) r, b]; grind

/-- Without horizontal momentum the centre of mass falls on a fixed vertical line. -/
theorem center_fixed (hm : ∀ i, 0 < m i) (h : ∀ n, momentum m 0 (run G m g l s n) = 0) (n : Nat) :
    center m 0 (run G m g l s n) = center m 0 s := by
  induction n with
  | zero => rfl
  | succ n ih =>
    have := h (n + 1)
    rw [run] at this ⊢
    rw [center_step hm, this, ih]; grind

/-- The integrated form: no horizontal momentum at any time exactly when the horizontal impulse received up to
every time is zero. -/
theorem no_momentum_iff_impulse (hm : ∀ i, 0 < m i) (p0 : momentum m 0 s = 0) :
    (∀ n, momentum m 0 (run G m g l s n) = 0) ↔ ∀ n, (rsum n fun k => (l k).dt * side 0 (l k).R) = 0 := by
  constructor <;> intro h n <;> have := h n <;> have := momentum_integral (G := G) (g := g) (l := l) (s := s) hm n <;> grind

/-- **Width.** If every loaded member is vertical and the ground pushes only vertically, no mass moves sideways, so
the outline of the frame does not widen. -/
theorem footprint_fixed (v0 : ∀ i, s.vel (i, 0) = 0) (hR : ∀ n i, (l n).R (i, 0) = 0)
    (vert : ∀ n e, (l n).w e ≠ 0 → s.pos (G.a e, 0) = s.pos (G.b e, 0)) (n : Nat) (i : V) :
    (run G m g l s n).pos (i, 0) = s.pos (i, 0) ∧ (run G m g l s n).vel (i, 0) = 0 := by
  induction n generalizing i with
  | zero => exact ⟨rfl, v0 i⟩
  | succ n ih =>
    have f : total G m g (l n) (run G m g l s n).pos (i, 0) = 0 := by
      show (l n).R (i, 0) - sum (fun e => rig G (run G m g l s n).pos e (i, 0) * (l n).w e) - _ = 0
      rw [hR, sum_eq_zero fun e => by
        by_cases k : (l n).w e = 0
        · rw [k]; grind
        · unfold rig diff; rw [(ih _).1, (ih _).1, vert n e k]; grind]
      simp only [show ((0 : Fin 2) = 1) = False by simp, ite_false]; grind
    have v : (run G m g l s (n + 1)).vel (i, 0) = 0 := by
      show (run G m g l s n).vel (i, 0) + (l n).dt * total G m g (l n) (run G m g l s n).pos (i, 0) / m i = 0
      rw [(ih i).2, f]; grind
    refine ⟨?_, v⟩
    show (run G m g l s n).pos (i, 0) + (l n).dt * (run G m g l s (n + 1)).vel (i, 0) = _
    rw [v, (ih i).1]; grind

end Drift

/-! ### Mirror symmetry -/

/-- A mirror of the frame: it exchanges masses, members, and the two sides. -/
structure Mirror (G : Graph V ε) (m : V → K) where
  σ : V → V
  τ : ε → ε
  σσ : ∀ i, σ (σ i) = i
  ττ : ∀ e, τ (τ e) = e
  ends : ∀ e, (G.a (τ e) = σ (G.a e) ∧ G.b (τ e) = σ (G.b e)) ∨ (G.a (τ e) = σ (G.b e) ∧ G.b (τ e) = σ (G.a e))
  mass : ∀ i, m (σ i) = m i

/-- Horizontal components are opposite and vertical components equal at mirror masses. -/
def Even (σ : V → V) (f : V × Fin 2 → K) : Prop := ∀ i, f (σ i, 0) = -f (i, 0) ∧ f (σ i, 1) = f (i, 1)

/-- A sum may be taken in mirror order. -/
theorem sum_involution {α : Type} [Enum α] (r : α → α) (rr : ∀ a, r (r a) = a) (f : α → K) :
    (sum fun a => f (r a)) = sum f := by
  have := decEq α
  rw [sum_congr (g := fun a => sum fun b => if b = r a then f b else 0) fun a => (sum_ite_eq (r a) f).symm, sum_comm]
  refine sum_congr fun b => ?_
  refine Eq.trans (sum_congr fun a => ?_) (sum_ite_eq (r b) fun _ => f b)
  have : b = r a ↔ a = r b := ⟨fun h => by rw [h, rr], fun h => by rw [h, rr]⟩
  by_cases h : a = r b
  · rw [ite_eq_left (this.2 h), ite_eq_left h]
  · rw [ite_eq_right (fun k => h (this.1 k)), ite_eq_right h]

theorem sum_odd {α : Type} [Enum α] (r : α → α) (rr : ∀ a, r (r a) = a) {f : α → K} (h : ∀ a, f (r a) = -f a) :
    sum f = 0 := by
  have := sum_involution r rr f
  rw [sum_congr h, sum_neg] at this; grind

section MirrorRun
variable {G : Graph V ε} {m : V → K} {g : K} {l : Nat → Load V ε K} {s : State V K}

theorem force_even (μ : Mirror G m) {p : V × Fin 2 → K} {w : ε → K} (hp : Even μ.σ p) (hw : ∀ e, w (μ.τ e) = w e) :
    Even μ.σ (force G p w) := by
  have inj : ∀ i j, (μ.σ i = μ.σ j) ↔ i = j := fun i j =>
    ⟨fun h => by rw [← μ.σσ i, h, μ.σσ], fun h => by rw [h]⟩
  have row : ∀ i c e, rig G p (μ.τ e) (μ.σ i, c) = (if c = 0 then -1 else 1) * rig G p e (i, c) := fun i c e => by
    have q : ∀ j, p (μ.σ j, c) = (if c = 0 then -1 else 1) * p (j, c) := fun j => by
      match c with
      | 0 => rw [(hp j).1]; simp; grind
      | 1 => rw [(hp j).2]; simp; grind
    unfold rig diff
    simp only
    rcases μ.ends e with ⟨h1, h2⟩ | ⟨h1, h2⟩
    · rw [h1, h2, q, q]; simp only [inj]; grind
    · rw [h1, h2, q, q]; simp only [inj]; grind
  have main : ∀ i c, force G p w (μ.σ i, c) = (if c = 0 then -1 else 1) * force G p w (i, c) := fun i c => by
    show sum (fun e => rig G p e (μ.σ i, c) * w e) = _ * sum (fun e => rig G p e (i, c) * w e)
    rw [← sum_involution μ.τ μ.ττ, ← mul_sum]
    exact sum_congr fun e => by rw [row, hw]; grind
  exact fun i => ⟨by rw [main]; simp; grind, by rw [main]; simp; grind⟩

/-- A symmetric load keeps a symmetric state symmetric. -/
theorem step_even (μ : Mirror G m) {l : Load V ε K} {s : State V K} (hp : Even μ.σ s.pos) (hv : Even μ.σ s.vel)
    (hw : ∀ e, l.w (μ.τ e) = l.w e) (hR : Even μ.σ l.R) :
    Even μ.σ (step G m g l s).pos ∧ Even μ.σ (step G m g l s).vel := by
  have f := force_even μ hp hw
  have v : Even μ.σ (step G m g l s).vel := fun i => by
    constructor
    · show s.vel (μ.σ i, 0) + l.dt * (l.R (μ.σ i, 0) - force G s.pos l.w (μ.σ i, 0) - _) / m (μ.σ i)
        = -(s.vel (i, 0) + l.dt * (l.R (i, 0) - force G s.pos l.w (i, 0) - _) / m i)
      rw [(hv i).1, (hR i).1, (f i).1, μ.mass]
      simp only [show ((0 : Fin 2) = 1) = False by simp, ite_false]; grind
    · show s.vel (μ.σ i, 1) + l.dt * (l.R (μ.σ i, 1) - force G s.pos l.w (μ.σ i, 1) - _) / m (μ.σ i)
        = s.vel (i, 1) + l.dt * (l.R (i, 1) - force G s.pos l.w (i, 1) - _) / m i
      rw [(hv i).2, (hR i).2, (f i).2, μ.mass]
  refine ⟨fun i => ?_, v⟩
  constructor
  · show s.pos (μ.σ i, 0) + l.dt * (step G m g l s).vel (μ.σ i, 0) = -(s.pos (i, 0) + l.dt * (step G m g l s).vel (i, 0))
    rw [(hp i).1, (v i).1]; grind
  · show s.pos (μ.σ i, 1) + l.dt * (step G m g l s).vel (μ.σ i, 1) = s.pos (i, 1) + l.dt * (step G m g l s).vel (i, 1)
    rw [(hp i).2, (v i).2]

/-- A symmetric state has its centre of mass on the axis, no horizontal momentum and no angular momentum. -/
theorem even_balanced (μ : Mirror G m) {s : State V K} (hp : Even μ.σ s.pos) (hv : Even μ.σ s.vel) :
    center m 0 s = 0 ∧ momentum m 0 s = 0 ∧ spin m s = 0 := by
  have c : center m 0 s = 0 := by
    unfold center
    rw [sum_odd μ.σ μ.σσ fun i => by rw [(hp i).1, μ.mass]; grind]; grind
  refine ⟨c, sum_odd μ.σ μ.σσ fun i => by rw [(hv i).1, μ.mass]; grind, ?_⟩
  unfold spin; rw [c]
  exact sum_odd μ.σ μ.σσ fun i => by rw [(hp i).1, (hp i).2, (hv i).1, (hv i).2, μ.mass]; grind

/-- **Symmetry is kept.** Member forces and reactions may depend on the state in any way, as long as symmetric
states produce symmetric loads. -/
theorem mirror_run (μ : Mirror G m) (hp : Even μ.σ s.pos) (hv : Even μ.σ s.vel)
    (hw : ∀ n, Even μ.σ (run G m g l s n).pos → Even μ.σ (run G m g l s n).vel → ∀ e, (l n).w (μ.τ e) = (l n).w e)
    (hR : ∀ n, Even μ.σ (run G m g l s n).pos → Even μ.σ (run G m g l s n).vel → Even μ.σ (l n).R) (n : Nat) :
    Even μ.σ (run G m g l s n).pos ∧ Even μ.σ (run G m g l s n).vel := by
  induction n with
  | zero => exact ⟨hp, hv⟩
  | succ n ih => exact step_even μ ih.1 ih.2 (hw n ih.1 ih.2) (hR n ih.1 ih.2)

/-- **Symmetric cut schedules.** `member n e` and `support n i` say which members and supports are still present at
step `n`. If mirror partners are always removed together and the force laws `φ`, `ψ` respect the mirror, then at every
step the centre of mass is on the axis and the horizontal and angular momentum are zero. -/
theorem symmetric_cuts (μ : Mirror G m) (hp : Even μ.σ s.pos) (hv : Even μ.σ s.vel)
    (member : Nat → ε → Bool) (support : Nat → V → Bool)
    (φ : (V × Fin 2 → K) → (V × Fin 2 → K) → ε → K) (ψ : (V × Fin 2 → K) → (V × Fin 2 → K) → V × Fin 2 → K)
    (hφ : ∀ p v, Even μ.σ p → Even μ.σ v → ∀ e, φ p v (μ.τ e) = φ p v e)
    (hψ : ∀ p v, Even μ.σ p → Even μ.σ v → Even μ.σ (ψ p v))
    (pairs : ∀ n e, member n (μ.τ e) = member n e) (pairs' : ∀ n i, support n (μ.σ i) = support n i)
    (lw : ∀ n e, (l n).w e = if member n e then φ (run G m g l s n).pos (run G m g l s n).vel e else 0)
    (lR : ∀ n x, (l n).R x = if support n x.1 then ψ (run G m g l s n).pos (run G m g l s n).vel x else 0) (n : Nat) :
    center m 0 (run G m g l s n) = 0 ∧ momentum m 0 (run G m g l s n) = 0 ∧ spin m (run G m g l s n) = 0 := by
  have h := mirror_run (g := g) (l := l) μ hp hv
    (fun n a b e => by rw [lw, lw, pairs, hφ _ _ a b])
    (fun n a b i => by
      rw [lR, lR, lR, lR]
      simp only [pairs']
      have := hψ _ _ a b i
      constructor <;> split <;> grind) n
  exact even_balanced μ h.1 h.2

end MirrorRun

/-! ### Two limits of the statements -/

/-- **A level base is needed.** Horizontal reactions that cancel but act at different heights overturn the frame,
although the vertical reactions have no moment. -/
theorem level_base_needed : ∃ (m : Fin 2 → Rat) (R : Fin 2 × Fin 2 → Rat) (s : State (Fin 2) Rat),
    side 0 R = 0 ∧ baseMoment m R s = 0 ∧ torque m R s = 2 :=
  ⟨fun _ => 1, fun x => if x.2 = 0 then (if x.1 = 0 then 1 else -1) else 0,
    ⟨fun x => if x.2 = 1 then (if x.1 = 0 then -1 else 1) else 0, fun _ => 0⟩, by decide +kernel⟩

/-- **Symmetry does not fix the width.** Two mirror masses pushed apart by a strut: the state stays symmetric, the
centre of mass stays on the axis, and after one step the distance has grown from 2 to 4. -/
theorem symmetric_spread : ∃ (l : Load (Fin 2) (Fin 1) Rat) (s : State (Fin 2) Rat),
    let s' := step ⟨fun _ => 0, fun _ => 1⟩ (fun _ => 1) 1 l s
    s.pos (1, 0) - s.pos (0, 0) = 2 ∧ s'.pos (1, 0) - s'.pos (0, 0) = 4 ∧ center (fun _ => 1) 0 s' = 0 :=
  ⟨⟨1, fun _ => -1 / 2, fun _ => 0⟩, ⟨fun x => if x.2 = 0 then (if x.1 = 0 then -1 else 1) else 0, fun _ => 0⟩,
    by decide +kernel⟩

end Dynamics
end RigidityCollapse
