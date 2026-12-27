import Transfer.Source.SIS
/-
Infection with lasting immunity (susceptible, infected, recovered), in discrete time. `b` is the
transmission rate, `g` the recovery rate, and `h = g / b = 1 / R0` the herd-immunity level.
-/
namespace BioThreshold

structure Sir where
  s : Rat
  i : Rat
  r : Rat

namespace Sir

def step (b g : Rat) (x : Sir) : Sir :=
  ⟨x.s - b * x.s * x.i, x.i + b * x.s * x.i - g * x.i, x.r + g * x.i⟩

/-- A run in which transmission may change from step to step. -/
def policy (b : Nat → Rat) (g : Rat) (x : Sir) : Nat → Sir
  | 0 => x
  | t + 1 => step (b t) g (policy b g x t)

/-- Fractions of one population. -/
structure Valid (x : Sir) : Prop where
  s0 : 0 ≤ x.s
  i0 : 0 ≤ x.i
  r0 : 0 ≤ x.r
  total : x.s + x.i + x.r = 1

/-! ### Conservation and monotonicity -/

theorem step_total (b g : Rat) (x : Sir) :
    (step b g x).s + (step b g x).i + (step b g x).r = x.s + x.i + x.r := by
  show x.s - b * x.s * x.i + (x.i + b * x.s * x.i - g * x.i) + (x.r + g * x.i) = _; grind

theorem policy_total (b : Nat → Rat) (g : Rat) (x : Sir) (t : Nat) :
    (policy b g x t).s + (policy b g x t).i + (policy b g x t).r = x.s + x.i + x.r := by
  induction t with
  | zero => rfl
  | succ t ih => exact (step_total _ _ _).trans ih

theorem Valid.step {b g : Rat} (hb0 : 0 ≤ b) (hb1 : b ≤ 1) (hg0 : 0 ≤ g) (hg1 : g ≤ 1) {x : Sir}
    (h : Valid x) : Valid (step b g x) := by
  obtain ⟨h1, h2, h3, h4⟩ := h
  have a1 := Rat.mul_nonneg h1 h2
  have a2 := Rat.mul_nonneg hb0 a1
  have a3 := Rat.mul_nonneg hg0 h2
  have a4 := mul_le_right hg1 h2
  have a5 := mul_le_mul' hb1 (show x.i ≤ 1 by grind) h2 (by decide)
  have a6 := mul_le_left a5 h1
  refine ⟨?_, ?_, ?_, (step_total b g x).trans h4⟩
  · show 0 ≤ x.s - _; grind
  · show 0 ≤ x.i + _ - _; grind
  · show 0 ≤ x.r + _; grind

theorem Valid.policy {b : Nat → Rat} {g : Rat} (hb : ∀ t, 0 ≤ b t ∧ b t ≤ 1) (hg0 : 0 ≤ g)
    (hg1 : g ≤ 1) {x : Sir} (h : Valid x) (t : Nat) : Valid (policy b g x t) := by
  induction t with
  | zero => exact h
  | succ t ih => exact ih.step (hb t).1 (hb t).2 hg0 hg1

theorem policy_const (b g : Rat) (x : Sir) (t : Nat) :
    policy (fun _ => b) g x t = orbit (Sir.step b g) x t := by
  induction t with
  | zero => rfl
  | succ t ih => show Sir.step b g _ = Sir.step b g _; rw [ih]

/-- Restarting a run in the middle. -/
theorem policy_add (b : Nat → Rat) (g : Rat) (x : Sir) (m t : Nat) :
    policy b g x (m + t) = policy (fun u => b (m + u)) g (policy b g x m) t := by
  induction t with
  | zero => rfl
  | succ t ih => exact congrArg (Sir.step (b (m + t)) g) ih

theorem orbit_add {α : Type} (F : α → α) (x : α) (m t : Nat) :
    orbit F x (m + t) = orbit F (orbit F x m) t := by
  induction t with
  | zero => rfl
  | succ t ih => exact congrArg F ih

theorem s_step_le {b g : Rat} (hb0 : 0 ≤ b) {x : Sir} (h : Valid x) : (step b g x).s ≤ x.s := by
  have := Rat.mul_nonneg (Rat.mul_nonneg hb0 h.s0) h.i0
  show x.s - _ ≤ _; grind

/-- Susceptibles fall strictly as long as somebody is infected. -/
theorem s_step_lt {b g : Rat} (hb0 : 0 < b) {x : Sir} (hs : 0 < x.s) (hi : 0 < x.i) :
    (step b g x).s < x.s := by
  have := Rat.mul_pos (Rat.mul_pos hb0 hs) hi
  show x.s - _ < _; grind

theorem s_step_pos {b g : Rat} (hb1 : b ≤ 1) {x : Sir} (h : Valid x) (hs : 0 < x.s) :
    0 < (step b g x).s := by
  have h1 : x.i < 1 := by have := h.total; have := h.r0; grind
  have h2 : b * x.i < 1 := lt_of_le_of_lt (mul_le_right hb1 h.i0) (by grind)
  have := Rat.mul_pos hs (show 0 < 1 - b * x.i by grind)
  show 0 < x.s - _; grind

theorem i_step_pos {b g : Rat} (hb0 : 0 < b) (hg1 : g ≤ 1) {x : Sir} (hs : 0 < x.s) (hi : 0 < x.i) :
    0 < (step b g x).i := by
  have := Rat.mul_pos (show 0 < 1 - g + b * x.s by have := Rat.mul_pos hb0 hs; grind) hi
  show 0 < x.i + _ - _; grind

/-! ### Runs with fixed rates -/

/-- Admissible rates. -/
structure Rates (b g : Rat) : Prop where
  b0 : 0 < b
  b1 : b ≤ 1
  g0 : 0 < g
  g1 : g ≤ 1

section Run
variable {b g : Rat} {x : Sir}

theorem Valid.orbit (hr : Rates b g) (h : Valid x) (t : Nat) :
    Valid (orbit (Sir.step b g) x t) := by
  rw [← policy_const]
  exact h.policy (fun _ => ⟨Rat.le_of_lt hr.b0, hr.b1⟩) (Rat.le_of_lt hr.g0) hr.g1 t

theorem pos_orbit (hr : Rates b g) (h : Valid x) (hs : 0 < x.s) (hi : 0 < x.i) (t : Nat) :
    0 < (orbit (Sir.step b g) x t).s ∧ 0 < (orbit (Sir.step b g) x t).i := by
  induction t with
  | zero => exact ⟨hs, hi⟩
  | succ t ih => exact ⟨s_step_pos hr.b1 (h.orbit hr t) ih.1, i_step_pos hr.b0 hr.g1 ih.1 ih.2⟩

theorem s_antitone (hr : Rates b g) (h : Valid x) {m t : Nat} (hmt : m ≤ t) :
    (orbit (Sir.step b g) x t).s ≤ (orbit (Sir.step b g) x m).s := by
  induction hmt with
  | refl => exact Rat.le_refl
  | step _ ih => exact Rat.le_trans (s_step_le (Rat.le_of_lt hr.b0) (h.orbit hr _)) ih

/-- Change of prevalence in one step. -/
theorem i_step_eq (hb : 0 < b) (g : Rat) (x : Sir) :
    (step b g x).i = x.i * (1 + b * (x.s - g / b)) := by
  have := div_mul_self (a := g) hb
  show x.i + _ - _ = _; grind

theorem i_step_ge (hr : Rates b g) (h : Valid x) (hs : g / b ≤ x.s) : x.i ≤ (step b g x).i := by
  rw [i_step_eq hr.b0]
  have := Rat.mul_nonneg h.i0 (Rat.mul_nonneg (Rat.le_of_lt hr.b0) (show 0 ≤ x.s - g / b by grind))
  grind

theorem i_step_le (hr : Rates b g) (h : Valid x) (hs : x.s ≤ g / b) : (step b g x).i ≤ x.i := by
  rw [i_step_eq hr.b0]
  have := Rat.mul_nonneg h.i0 (Rat.mul_nonneg (Rat.le_of_lt hr.b0) (show 0 ≤ g / b - x.s by grind))
  grind

/-- Below the herd-immunity level prevalence only falls. -/
theorem i_antitone_after (hr : Rates b g) (h : Valid x) (hs : x.s ≤ g / b) {m t : Nat} (hmt : m ≤ t) :
    (orbit (Sir.step b g) x t).i ≤ (orbit (Sir.step b g) x m).i := by
  induction hmt with
  | refl => exact Rat.le_refl
  | step _ ih =>
    refine Rat.le_trans (i_step_le hr (h.orbit hr _) ?_) ih
    exact Rat.le_trans (s_antitone hr h (Nat.zero_le _)) hs

/-! ### Two potentials that bracket the epidemic -/

theorem sq_div_expand {s : Rat} (hs : 0 < s) (k : Rat) :
    (s - k) * (s - k) / (2 * s) = s / 2 - k + k * k / 2 * (1 / s) := by grind

theorem sq_div_const {k : Rat} (hk : 0 < k) (s : Rat) :
    (s - k) * (s - k) / (2 * k) = s * s * (1 / k) / 2 - s + k / 2 := by grind

theorem half_div {k : Rat} (hk : 0 < k) (a : Rat) : a / (2 * k) = a * (1 / k) / 2 := by grind

theorem inv_sub_inv {s u : Rat} (hs : 0 < s) (hu : 0 < u) :
    1 / u - 1 / s = (s - u) * (1 / s * (1 / u)) := by grind

theorem growth_split {s : Rat} (hs : 0 < s) (b k y : Rat) :
    y * (1 + b * (s - k)) = y + (s - s * (1 - b * y)) * (1 - k * (1 / s)) := by grind

/-- Lower potential: it never falls along a run. -/
def lower (h : Rat) (x : Sir) : Rat := x.i + (x.s - h) * (x.s - h) / (2 * x.s)
/-- Upper potential: it rises only by a term of second order in the step. -/
def upper (h : Rat) (x : Sir) : Rat := x.i + (x.s - h) * (x.s - h) / (2 * h)

theorem lower_step (hr : Rates b g) (h : Valid x) (hs : 0 < x.s) :
    lower (g / b) x ≤ lower (g / b) (step b g x) := by
  have hs' : 0 < (step b g x).s := s_step_pos hr.b1 h hs
  have hle : (step b g x).s ≤ x.s := s_step_le (Rat.le_of_lt hr.b0) h
  have e1 := i_step_eq hr.b0 g x
  have e2 : (step b g x).s = x.s * (1 - b * x.i) := by show x.s - _ = _; grind
  have hh : 0 < g / b := div_pos hr.g0 hr.b0
  unfold lower
  rw [e1]
  generalize (step b g x).s = u at *
  generalize g / b = k at *
  generalize x.s = s at *
  generalize x.i = y at *
  -- with `d = s - u = b s y` the claim is `0 ≤ d (1/2 - k/s + k k/(2 s u))`
  have hd : 0 ≤ s - u := by grind
  have h1 := sq_div_expand hs k
  have h2 := sq_div_expand hs' k
  have h3 := inv_sub_inv hs hs'
  have h4 : y * (1 + b * (s - k)) = y + (s - u) * (1 - k * (1 / s)) := by
    rw [e2]; exact growth_split hs b k y
  have h5 : 1 / s ≤ 1 / u := by
    have := Rat.mul_nonneg hd (Rat.mul_nonneg (div_nonneg (a := 1) (by decide) hs)
      (div_nonneg (a := 1) (by decide) hs'))
    grind
  have h6 := mul_le_left (mul_le_left h5 (div_nonneg (a := 1) (by decide) hs)) (sq_nonneg k)
  have h7 := sq_nonneg (1 - k * (1 / s))
  have h8 := Rat.mul_nonneg hd (show 0 ≤ 1 / 2 - k * (1 / s) + k * k * (1 / s * (1 / u)) / 2 by grind)
  rw [h1, h2, h4]
  have h9 : 1 / u = 1 / s + (s - u) * (1 / s * (1 / u)) := by grind
  rw [h9]
  grind

theorem upper_step (hr : Rates b g) (h : Valid x) (hs : 0 < x.s) :
    upper (g / b) (step b g x) ≤ upper (g / b) x
      + (x.s - (step b g x).s) * (x.s - (step b g x).s) / (2 * (g / b)) := by
  have hle : (step b g x).s ≤ x.s := s_step_le (Rat.le_of_lt hr.b0) h
  have e1 := i_step_eq hr.b0 g x
  have e2 : (step b g x).s = x.s * (1 - b * x.i) := by show x.s - _ = _; grind
  have hh : 0 < g / b := div_pos hr.g0 hr.b0
  unfold upper
  rw [e1]
  generalize (step b g x).s = u at *
  generalize g / b = k at *
  generalize x.s = s at *
  generalize x.i = y at *
  have hd : 0 ≤ s - u := by grind
  have h4 : y * (1 + b * (s - k)) = y + (s - u) * (1 - k * (1 / s)) := by
    rw [e2]; exact growth_split hs b k y
  have hks : 0 < 1 / s * (1 / k) := Rat.mul_pos (div_pos (by decide) hs) (div_pos (by decide) hh)
  have h5 : 0 ≤ k * (1 / s) + s * (1 / k) - 2 := by
    have := Rat.mul_nonneg (sq_nonneg (s - k)) (Rat.le_of_lt hks)
    grind
  have h6 := Rat.mul_nonneg hd h5
  have h7 := sq_div_const hh s
  have h8 := sq_div_const hh u
  have h9 : (s - u) * (s - u) / (2 * k) = (s - u) * (s - u) * (1 / k) / 2 := half_div hh _
  rw [h4, h7, h8, h9]
  generalize 1 / k = q at *
  generalize 1 / s = r at *
  grind

theorem lower_mono (hr : Rates b g) (h : Valid x) (hs : 0 < x.s) (hi : 0 < x.i) {m t : Nat}
    (hmt : m ≤ t) :
    lower (g / b) (orbit (Sir.step b g) x m) ≤ lower (g / b) (orbit (Sir.step b g) x t) := by
  induction hmt with
  | refl => exact Rat.le_refl
  | step _ ih => exact Rat.le_trans ih (lower_step hr (h.orbit hr _) (pos_orbit hr h hs hi _).1)

/-- Upper bracket with an explicit discretization term. -/
theorem upper_bound (hr : Rates b g) (h : Valid x) (hs : 0 < x.s) (hi : 0 < x.i) {M : Rat} (t : Nat)
    (hM : ∀ u, u < t → (orbit (Sir.step b g) x u).i ≤ M) :
    upper (g / b) (orbit (Sir.step b g) x t) ≤ upper (g / b) x
      + b * x.s * M / (2 * (g / b)) * (x.s - (orbit (Sir.step b g) x t).s) := by
  induction t with
  | zero => show upper _ x ≤ _ + _ * (x.s - x.s); grind
  | succ t ih =>
    have h1 := ih fun u hu => hM u (by omega)
    have hv := h.orbit hr t
    have hp := pos_orbit hr h hs hi t
    have h2 := upper_step hr hv hp.1
    have h3 := hM t (by omega)
    have h4 := s_antitone hr h (Nat.zero_le t)
    have h5 : (orbit (Sir.step b g) x (t + 1)).s = (Sir.step b g (orbit (Sir.step b g) x t)).s := rfl
    show upper _ (Sir.step b g (orbit (Sir.step b g) x t)) ≤ _
    rw [h5]
    change (orbit (Sir.step b g) x t).s ≤ x.s at h4
    have h6 : (Sir.step b g (orbit (Sir.step b g) x t)).s ≤ (orbit (Sir.step b g) x t).s :=
      s_step_le (Rat.le_of_lt hr.b0) hv
    have h7 : (orbit (Sir.step b g) x t).s - (Sir.step b g (orbit (Sir.step b g) x t)).s
        = b * (orbit (Sir.step b g) x t).s * (orbit (Sir.step b g) x t).i := by
      show _ - (_ - _) = _; grind
    generalize upper (g / b) (Sir.step b g (orbit (Sir.step b g) x t)) = U' at *
    generalize upper (g / b) (orbit (Sir.step b g) x t) = U at *
    generalize (Sir.step b g (orbit (Sir.step b g) x t)).s = s' at *
    generalize (orbit (Sir.step b g) x t).s = s at *
    generalize (orbit (Sir.step b g) x t).i = y at *
    have hk : 0 < 2 * (g / b) := by have := div_pos hr.g0 hr.b0; grind
    generalize 2 * (g / b) = k at *
    -- the new loss `(s - s')^2 / k` is at most `b x.s M / k * (s - s')`
    have h8 : s - s' ≤ b * x.s * M := by
      rw [h7]
      have a1 := mul_le_mul' h4 h3 (Rat.le_of_lt hp.2) (Rat.le_of_lt hs)
      have := mul_le_left a1 (Rat.le_of_lt hr.b0)
      grind
    have h9 := mul_le_right (mul_le_right h8 (show 0 ≤ s - s' by grind)) (div_nonneg (a := 1) (by decide) hk)
    grind

/-! ### The peak and the overshoot -/

/-- While susceptibles exceed the herd-immunity level, prevalence does not fall. -/
theorem i_ge_before (hr : Rates b g) (h : Valid x) {t : Nat}
    (hs : ∀ u, u < t → g / b < (orbit (Sir.step b g) x u).s) {m : Nat} (hmt : m ≤ t) :
    (orbit (Sir.step b g) x m).i ≤ (orbit (Sir.step b g) x t).i := by
  induction t with
  | zero => have : m = 0 := by omega
            subst this; exact Rat.le_refl
  | succ t ih =>
    rcases Nat.lt_or_ge m (t + 1) with h1 | h1
    · exact Rat.le_trans (ih (fun u hu => hs u (by omega)) (by omega))
        (i_step_ge hr (h.orbit hr t) (Rat.le_of_lt (hs t (by omega))))
    · have : m = t + 1 := by omega
      subst this; exact Rat.le_refl

/-- Step `T` is the first at which susceptibles are at or below the herd-immunity level. -/
def Crossing (b g : Rat) (x : Sir) (T : Nat) : Prop :=
  (orbit (Sir.step b g) x T).s ≤ g / b ∧ ∀ u, u < T → g / b < (orbit (Sir.step b g) x u).s

/-- With `R0 * S0 > 1` the herd-immunity level is crossed after finitely many steps. -/
theorem exists_crossing (hr : Rates b g) (h : Valid x) (hi : 0 < x.i) : ∃ T, Crossing b g x T := by
  have hh : 0 < g / b := div_pos hr.g0 hr.b0
  have h1 : ∃ T, (orbit (Sir.step b g) x T).s ≤ g / b := by
    apply Classical.byContradiction
    intro hn
    have hall : ∀ u, g / b < (orbit (Sir.step b g) x u).s := fun u => Rat.not_le.1 fun h' => hn ⟨u, h'⟩
    have hbi : 0 < b * x.i := Rat.mul_pos hr.b0 hi
    have hx1 : x.i ≤ 1 := by have := h.total; have := h.r0; have := h.s0; grind
    have hbi1 : b * x.i ≤ 1 := by
      have := mul_le_mul' hr.b1 hx1 (Rat.le_of_lt hi) (by decide); grind
    refine not_vanishes_of_floor hh (fun u => Rat.le_of_lt (hall u)) (vanishes_of_geometric
      (r := 1 - b * x.i) (by grind) (by grind) h.s0 fun t => ?_)
    have h2 : x.i ≤ (orbit (Sir.step b g) x t).i := i_ge_before hr h (fun u _ => hall u) (Nat.zero_le t)
    have h3 := mul_le_left h2 (Rat.mul_nonneg (Rat.le_of_lt hr.b0) (h.orbit hr t).s0)
    show _ - _ ≤ _; grind
  obtain ⟨T, hT⟩ := h1
  induction T with
  | zero => exact ⟨0, hT, fun u hu => absurd hu (by omega)⟩
  | succ T ih =>
    by_cases h2 : (orbit (Sir.step b g) x T).s ≤ g / b
    · exact ih h2
    · refine ⟨T + 1, hT, fun u hu => ?_⟩
      exact lt_of_lt_of_le (Rat.not_le.1 h2) (s_antitone hr h (by omega))

/-- Prevalence at the crossing is the maximum of the whole epidemic. -/
theorem Crossing.peak {T : Nat} (hT : Crossing b g x T) (hr : Rates b g) (h : Valid x) (t : Nat) :
    (orbit (Sir.step b g) x t).i ≤ (orbit (Sir.step b g) x T).i := by
  rcases Nat.le_total t T with h1 | h1
  · exact i_ge_before hr h hT.2 h1
  · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le h1
    rw [orbit_add]
    exact i_antitone_after hr (h.orbit hr T) hT.1 (Nat.zero_le k)

/-- The crossing overshoots the herd-immunity level by at most one step of recoveries. -/
theorem Crossing.landing {T : Nat} (hT : Crossing b g x T) (hs : g / b < x.s) (hr : Rates b g)
    (h : Valid x) : g / b - (orbit (Sir.step b g) x T).s ≤ g * (orbit (Sir.step b g) x T).i := by
  cases T with
  | zero => exact absurd hT.1 (Rat.not_le.2 hs)
  | succ T =>
    have h1 := hT.2 T (by omega)
    have h2 : (orbit (Sir.step b g) x T).i ≤ (orbit (Sir.step b g) x (T + 1)).i := hT.peak hr h T
    have hv := h.orbit hr T
    have hv' := h.orbit hr (T + 1)
    have h3 : (orbit (Sir.step b g) x (T + 1)).s
        = (orbit (Sir.step b g) x T).s * (1 - b * (orbit (Sir.step b g) x T).i) := by
      show _ - _ = _; grind
    have h4 : b * (orbit (Sir.step b g) x T).i ≤ 1 := by
      have := mul_le_mul' hr.b1 (show (orbit (Sir.step b g) x T).i ≤ 1 by
        have := hv.total; have := hv.r0; have := hv.s0; grind) hv.i0 (by decide)
      grind
    have h5 := mul_le_right (Rat.le_of_lt h1) (show 0 ≤ 1 - b * (orbit (Sir.step b g) x T).i by grind)
    have h6 := div_mul_self (a := g) hr.b0
    have h7 := mul_le_left h2 (Rat.le_of_lt hr.g0)
    rw [h3]
    have h8 : g / b * (1 - b * (orbit (Sir.step b g) x T).i)
        = g / b - g / b * b * (orbit (Sir.step b g) x T).i := by grind
    rw [h8, h6] at h5
    grind

/-- After the crossing the infection dies out. -/
theorem i_vanishes_after (hr : Rates b g) (h : Valid x) (hs : x.s ≤ g / b) :
    Vanishes fun t => (orbit (Sir.step b g) x t).i := by
  have key : ∀ t : Nat, g * (t : Rat) * (orbit (Sir.step b g) x t).i ≤ (orbit (Sir.step b g) x t).r := by
    intro t
    induction t with
    | zero => have := h.r0; show g * ((0 : Nat) : Rat) * _ ≤ x.r; simp; exact this
    | succ t ih =>
      have h1 : (orbit (Sir.step b g) x (t + 1)).i ≤ (orbit (Sir.step b g) x t).i :=
        i_antitone_after hr h hs (Nat.le_succ t)
      have h2 : (orbit (Sir.step b g) x (t + 1)).r
          = (orbit (Sir.step b g) x t).r + g * (orbit (Sir.step b g) x t).i := rfl
      have h3 := mul_le_left h1 (Rat.mul_nonneg (Rat.le_of_lt hr.g0) (Rat.natCast_nonneg (a := t + 1)))
      rw [h2]
      rw [Rat.natCast_add] at h3 ⊢
      have : ((1 : Nat) : Rat) = 1 := rfl
      grind
  intro e he
  obtain ⟨T, hT⟩ := exists_nat_mul_gt (Rat.mul_pos hr.g0 he) 1
  refine ⟨T, fun t ht => ?_⟩
  have h1 := key t
  have hv := h.orbit hr t
  have h2 : (orbit (Sir.step b g) x t).r ≤ 1 := by
    have := hv.total; have := hv.s0; have := hv.i0; grind
  have h3 := mul_le_right (natCast_le ht) (Rat.le_of_lt (Rat.mul_pos hr.g0 he))
  apply Rat.not_le.1
  intro h4
  have h5 := mul_le_left h4 (Rat.mul_nonneg (Rat.le_of_lt hr.g0) (Rat.natCast_nonneg (a := t)))
  grind

/-- Overshoot from any state at or below the herd-immunity level: susceptibles end lower by every
margin `m` with `m^2 < 2 (h - m) I`. -/
theorem overshoot_from (hr : Rates b g) (h : Valid x) (hs0 : 0 < x.s) (hi : 0 < x.i)
    (hs : x.s ≤ g / b) {m : Rat} (hm : m < g / b) (hq : m * m < 2 * (g / b - m) * x.i) :
    ∃ T, ∀ t, T ≤ t → (orbit (Sir.step b g) x t).s < g / b - m := by
  have hh : 0 < g / b := div_pos hr.g0 hr.b0
  have hk : 0 < 2 * (g / b - m) := by grind
  have hq' : m * m / (2 * (g / b - m)) < x.i := by rw [div_lt_iff hk]; grind
  obtain ⟨T, hT⟩ := i_vanishes_after hr h hs (x.i - m * m / (2 * (g / b - m))) (by grind)
  refine ⟨T, fun t ht => ?_⟩
  apply Rat.not_le.1
  intro h1
  have h2 : (orbit (Sir.step b g) x t).s ≤ x.s := s_antitone hr h (Nat.zero_le t)
  have h3 : lower (g / b) x ≤ lower (g / b) (orbit (Sir.step b g) x t) :=
    lower_mono hr h hs0 hi (Nat.zero_le t)
  have h4 : (orbit (Sir.step b g) x t).i < x.i - m * m / (2 * (g / b - m)) := hT t ht
  have hsp : 0 < (orbit (Sir.step b g) x t).s := (pos_orbit hr h hs0 hi t).1
  have h5 : 0 ≤ (x.s - g / b) * (x.s - g / b) / (2 * x.s) := div_nonneg (sq_nonneg _) (by grind)
  unfold lower at h3
  generalize (orbit (Sir.step b g) x t).s = s at *
  generalize (orbit (Sir.step b g) x t).i = y at *
  generalize g / b = k at *
  -- the square of the gap at time `t` exceeds `2 s (I - y)`
  have hm0 : 0 ≤ k - s := by grind
  have h6 : (s - k) * (s - k) ≤ m * m := by
    have := mul_le_mul' (show k - s ≤ m by grind) (show k - s ≤ m by grind) hm0 (by grind)
    grind
  have h7 : (s - k) * (s - k) / (2 * s) ≤ m * m / (2 * (k - m)) := by
    rw [le_div_iff hk]
    have h8 : (s - k) * (s - k) / (2 * s) * (2 * (k - m)) ≤ (s - k) * (s - k) / (2 * s) * (2 * s) :=
      mul_le_left (by grind) (div_nonneg (sq_nonneg _) (by grind))
    rw [div_mul_self (show 0 < 2 * s by grind)] at h8
    exact Rat.le_trans h8 h6
  generalize (s - k) * (s - k) / (2 * s) = A at *
  generalize m * m / (2 * (k - m)) = C at *
  generalize (x.s - k) * (x.s - k) / (2 * x.s) = D at *
  grind

/-- **Overshoot theorem.** If `R0 * S0 > 1` and somebody is infected, then the epidemic peaks with
positive prevalence `I` at the first step where `S ≤ h`, and the final susceptible fraction lies below
`h * h / (h + I)`, that is below `h` by the explicit margin `h * I / (h + I)`. -/
theorem overshoot (hr : Rates b g) (h : Valid x) (hi : 0 < x.i) (hs : g / b < x.s) :
    ∃ T, Crossing b g x T ∧ (∀ t, (orbit (Sir.step b g) x t).i ≤ (orbit (Sir.step b g) x T).i) ∧
      x.i ≤ (orbit (Sir.step b g) x T).i ∧
      ∃ T', ∀ t, T' ≤ t → (orbit (Sir.step b g) x t).s
        < g / b - g / b * (orbit (Sir.step b g) x T).i / (g / b + (orbit (Sir.step b g) x T).i) := by
  have hh : 0 < g / b := div_pos hr.g0 hr.b0
  obtain ⟨T, hT⟩ := exists_crossing hr h hi
  have hp := pos_orbit hr h (by grind) hi T
  refine ⟨T, hT, hT.peak hr h, hT.peak hr h 0, ?_⟩
  have hsum : 0 < g / b + (orbit (Sir.step b g) x T).i := by have := hp.2; grind
  obtain ⟨T', hT'⟩ := overshoot_from hr (h.orbit hr T) hp.1 hp.2 hT.1
    (m := g / b * (orbit (Sir.step b g) x T).i / (g / b + (orbit (Sir.step b g) x T).i)) (by
      rw [div_lt_iff hsum]
      have := Rat.mul_pos hh hh; grind) (by
      have hI := hp.2
      generalize (orbit (Sir.step b g) x T).i = y at *
      generalize g / b = k at *
      have e1 : k * y / (k + y) * (k + y) = k * y := div_mul_self hsum
      have e2 : k - k * y / (k + y) = k * k / (k + y) := by grind
      have e3 : k * k / (k + y) = k * k * (1 / (k + y)) := by grind
      have e4 : k * y / (k + y) = k * y * (1 / (k + y)) := by grind
      have e5 : 1 / (k + y) * (k + y) = 1 := div_mul_self hsum
      have hq : 0 < 1 / (k + y) := div_pos (by decide) hsum
      rw [e2, e3, e4]
      generalize 1 / (k + y) = q at *
      -- `k k y y q q < 2 k k q y` because `y q < 2`
      have h1 : y * q < 2 := by have := Rat.mul_pos hh hq; grind
      have h2 := Rat.mul_lt_mul_of_pos_left h1 (Rat.mul_pos (Rat.mul_pos hh hh) (Rat.mul_pos hI hq))
      grind)
  refine ⟨T + T', fun t ht => ?_⟩
  obtain ⟨u, rfl⟩ := Nat.exists_eq_add_of_le (Nat.le_trans (Nat.le_add_right T T') ht)
  rw [orbit_add]
  exact hT' u (by omega)

/-- Two-sided bracket on the peak. The upper side carries the explicit discretization term. -/
theorem Crossing.peak_bracket {T : Nat} (hT : Crossing b g x T) (hr : Rates b g) (h : Valid x)
    (hs : 0 < x.s) (hi : 0 < x.i) :
    lower (g / b) x ≤ lower (g / b) (orbit (Sir.step b g) x T) ∧
    upper (g / b) (orbit (Sir.step b g) x T) ≤ upper (g / b) x
      + b * x.s * (orbit (Sir.step b g) x T).i / (2 * (g / b)) * (x.s - (orbit (Sir.step b g) x T).s) :=
  ⟨lower_mono hr h hs hi (Nat.zero_le T), upper_bound hr h hs hi T fun u _ => hT.peak hr h u⟩

/-- A lower bracket for all later times, once susceptibles are strictly below the herd level. -/
theorem tail_floor (hr : Rates b g) (h : Valid x) {u : Rat} (hsu : x.s ≤ u) (hu : u < g / b) (t : Nat) :
    x.s * (1 - x.i / (g / b - u)) ≤ (orbit (Sir.step b g) x t).s := by
  have hk : 0 < g / b - u := by grind
  have key : x.s * (1 - (x.i - (orbit (Sir.step b g) x t).i) / (g / b - u))
      ≤ (orbit (Sir.step b g) x t).s := by
    induction t with
    | zero => show x.s * (1 - (x.i - x.i) / _) ≤ x.s; grind
    | succ t ih =>
      have hv := h.orbit hr t
      have h1 : (orbit (Sir.step b g) x t).s ≤ x.s := s_antitone hr h (Nat.zero_le t)
      have h2 : (orbit (Sir.step b g) x (t + 1)).s
          = (orbit (Sir.step b g) x t).s - b * (orbit (Sir.step b g) x t).s * (orbit (Sir.step b g) x t).i :=
        rfl
      have h3 : (orbit (Sir.step b g) x (t + 1)).i
          = (orbit (Sir.step b g) x t).i * (1 + b * ((orbit (Sir.step b g) x t).s - g / b)) :=
        i_step_eq hr.b0 g _
      rw [h2, h3]
      have hs0 := hv.s0
      have hi0 := hv.i0
      have hxs := h.s0
      generalize (orbit (Sir.step b g) x t).s = s at *
      generalize (orbit (Sir.step b g) x t).i = y at *
      generalize g / b = k at *
      have e1 : ∀ z, z / (k - u) = z * (1 / (k - u)) := fun z => by grind
      have e2 : 1 / (k - u) * (k - u) = 1 := div_mul_self hk
      have hq : 0 < 1 / (k - u) := div_pos (by decide) hk
      rw [e1] at ih ⊢
      generalize 1 / (k - u) = q at *
      -- loss of susceptibles `b s y` against `x.s b y (k - s) q ≥ x.s b y`
      have a0 : 0 ≤ b * y := Rat.mul_nonneg (Rat.le_of_lt hr.b0) hi0
      have a1 := mul_le_left h1 a0
      have a2 : 1 ≤ (k - s) * q := by
        have := mul_le_right (show k - u ≤ k - s by grind) (Rat.le_of_lt hq); grind
      have a3 := mul_le_left a2 (Rat.mul_nonneg a0 hxs)
      grind
  have h1 : (x.i - (orbit (Sir.step b g) x t).i) / (g / b - u) ≤ x.i / (g / b - u) := by
    rw [div_le_iff hk, div_mul_self hk]; have := (h.orbit hr t).i0; grind
  have := mul_le_left h1 h.s0
  grind

end Run

/-! ### Interventions -/

section Intervention
variable {b g : Rat} {x : Sir}

/-- **Herd-immunity wall.** Whatever is done to transmission for the first `L` steps, once normal
rates return and infection is still present, susceptibles end strictly below the herd-immunity level. -/
theorem temporary_policy_wall {β : Nat → Rat} (hr : Rates b g) (h : Valid x)
    (hβ : ∀ t, 0 ≤ β t ∧ β t ≤ 1) {L : Nat} (hL : ∀ t, L ≤ t → β t = b)
    (hi : 0 < (policy β g x L).i) :
    ∃ T, ∀ t, T ≤ t → (policy β g x t).s < g / b := by
  have hv : Valid (policy β g x L) := h.policy hβ (Rat.le_of_lt hr.g0) hr.g1 L
  have hh : 0 < g / b := div_pos hr.g0 hr.b0
  have e : ∀ u, policy β g x (L + u) = orbit (Sir.step b g) (policy β g x L) u := by
    intro u
    rw [policy_add, ← policy_const]
    congr 1
    funext v
    exact hL _ (Nat.le_add_right _ _)
  generalize policy β g x L = y at *
  have fin : ∃ T, ∀ u, T ≤ u → (orbit (Sir.step b g) y u).s < g / b := by
    by_cases hs : 0 < y.s
    · obtain ⟨T, hT⟩ := exists_crossing hr hv hi
      have hp := pos_orbit hr hv hs hi T
      refine ⟨T + 1, fun u hu => ?_⟩
      have h1 : (orbit (Sir.step b g) y (T + 1)).s < (orbit (Sir.step b g) y T).s :=
        s_step_lt hr.b0 hp.1 hp.2
      have h2 := s_antitone hr hv hu
      have h3 := hT.1
      grind
    · refine ⟨0, fun u _ => ?_⟩
      have h2 : (orbit (Sir.step b g) y u).s ≤ y.s := s_antitone hr hv (Nat.zero_le u)
      grind
  obtain ⟨T, hT⟩ := fin
  refine ⟨L + T, fun t ht => ?_⟩
  obtain ⟨u, rfl⟩ := Nat.exists_eq_add_of_le (Nat.le_trans (Nat.le_add_right L T) ht)
  rw [e]; exact hT u (by omega)

/-- One-off isolation: only the fraction `c` of current cases stays infectious. A complete stop of
transmission for `k` steps is the case `c = (1 - g)^k`. -/
def isolate (c : Rat) (x : Sir) : Sir := ⟨x.s, c * x.i, x.r + (1 - c) * x.i⟩

theorem Valid.isolate {c : Rat} (h0 : 0 ≤ c) (h1 : c ≤ 1) (h : Valid x) : Valid (isolate c x) := by
  have a1 := Rat.mul_nonneg h0 h.i0
  have a2 := Rat.mul_nonneg (show 0 ≤ 1 - c by grind) h.i0
  have := h.r0
  have := h.total
  exact ⟨h.s0, a1, by show 0 ≤ x.r + _; grind, by show x.s + c * x.i + (x.r + _) = 1; grind⟩

/-- A complete stop for `k` steps acts on the state like one-off isolation. -/
theorem lockdown_eq_isolate (g : Rat) (x : Sir) (k : Nat) :
    orbit (Sir.step 0 g) x k = isolate ((1 - g) ^ k) x := by
  induction k with
  | zero => rw [Rat.pow_zero]; cases x; show Sir.mk _ _ _ = Sir.mk _ _ _; congr 1 <;> grind
  | succ k ih =>
    show Sir.step 0 g (orbit _ _ _) = _
    rw [ih, Rat.pow_succ]
    show Sir.mk _ _ _ = Sir.mk _ _ _
    simp only [isolate]
    congr 1 <;> grind

/-- Isolation at any time lowers both potentials by the cases it removes, so the largest possible
reduction happens at the peak. -/
theorem isolation_best_at_peak {T : Nat} (hT : Crossing b g x T) (hr : Rates b g) (h : Valid x)
    {c : Rat} (hc : c ≤ 1) (k : Rat) (t : Nat) :
    lower k (orbit (Sir.step b g) x t) - lower k (isolate c (orbit (Sir.step b g) x t))
      ≤ lower k (orbit (Sir.step b g) x T) - lower k (isolate c (orbit (Sir.step b g) x T)) := by
  have h1 := mul_le_left (hT.peak hr h t) (show 0 ≤ 1 - c by grind)
  have e : ∀ y : Sir, lower k y - lower k (isolate c y) = (1 - c) * y.i := fun y => by
    show y.i + (y.s - k) * (y.s - k) / (2 * y.s)
      - (c * y.i + (y.s - k) * (y.s - k) / (2 * y.s)) = _
    generalize (y.s - k) * (y.s - k) / (2 * y.s) = A
    grind
  rw [e, e]; exact h1

/-- Upper bound on the overshoot after isolation at the crossing. -/
theorem isolation_overshoot_le (hr : Rates b g) (h : Valid x) (hs0 : 0 < x.s) (hi : 0 < x.i)
    (hs : x.s ≤ g / b) {c : Rat} (h0 : 0 < c) (h1 : c ≤ 1) (t : Nat) :
    (g / b - (orbit (Sir.step b g) (isolate c x) t).s) * (g / b - (orbit (Sir.step b g) (isolate c x) t).s)
      ≤ (g / b - x.s) * (g / b - x.s) + c * x.i * (2 * (g / b) + b * (g / b) * (g / b)) := by
  have hh : 0 < g / b := div_pos hr.g0 hr.b0
  have hv := h.isolate (Rat.le_of_lt h0) h1
  have hM : ∀ u, u < t → (orbit (Sir.step b g) (isolate c x) u).i ≤ c * x.i := fun u _ =>
    i_antitone_after hr hv hs (Nat.zero_le u)
  have h2 := upper_bound hr hv hs0 (Rat.mul_pos h0 hi) t hM
  have hv' := hv.orbit hr t
  have h3 : (orbit (Sir.step b g) (isolate c x) t).s ≤ x.s := s_antitone hr hv (Nat.zero_le t)
  have hs1 := hv'.s0
  have hi1 := hv'.i0
  unfold upper at h2
  change _ ≤ c * x.i + (x.s - g / b) * (x.s - g / b) / (2 * (g / b))
    + b * x.s * (c * x.i) / (2 * (g / b)) * (x.s - _) at h2
  generalize (orbit (Sir.step b g) (isolate c x) t).s = s at *
  generalize (orbit (Sir.step b g) (isolate c x) t).i = y at *
  have hci : 0 < c * x.i := Rat.mul_pos h0 hi
  have hb := hr.b0
  generalize c * x.i = z at *
  generalize g / b = k at *
  have h2k : 0 < 2 * k := by grind
  have e1 : ∀ w, w / (2 * k) * (2 * k) = w := fun w => div_mul_self h2k
  have h4 := mul_le_right h2 (Rat.le_of_lt h2k)
  have h5 : (y + (s - k) * (s - k) / (2 * k)) * (2 * k) = 2 * k * y + (s - k) * (s - k) := by
    have := e1 ((s - k) * (s - k)); grind
  have h6 : (z + (x.s - k) * (x.s - k) / (2 * k) + b * x.s * z / (2 * k) * (x.s - s)) * (2 * k)
      = 2 * k * z + (x.s - k) * (x.s - k) + b * x.s * z * (x.s - s) := by
    have := e1 ((x.s - k) * (x.s - k)); have := e1 (b * x.s * z); grind
  rw [h5, h6] at h4
  have h7 : x.s * (x.s - s) ≤ k * k := mul_le_mul' hs (by grind) (by grind) (Rat.le_of_lt hh)
  have h8 := mul_le_left h7 (Rat.mul_nonneg (Rat.le_of_lt hb) (Rat.le_of_lt hci))
  have h9 := Rat.mul_nonneg (Rat.le_of_lt h2k) hi1
  grind

/-- Isolation at the peak strictly improves the final susceptible fraction whenever some margin `m`
separates the two explicit brackets. -/
theorem isolation_beats_nothing (hr : Rates b g) (h : Valid x) (hs0 : 0 < x.s) (hi : 0 < x.i)
    (hs : x.s ≤ g / b) {c m : Rat} (h0 : 0 < c) (h1 : c ≤ 1) (hm0 : 0 ≤ m) (hm : m < g / b)
    (hlo : (g / b - x.s) * (g / b - x.s) + c * x.i * (2 * (g / b) + b * (g / b) * (g / b)) < m * m)
    (hhi : m * m < 2 * (g / b - m) * x.i) :
    ∃ T, ∀ t t', T ≤ t →
      (orbit (Sir.step b g) x t).s < (orbit (Sir.step b g) (isolate c x) t').s := by
  obtain ⟨T, hT⟩ := overshoot_from hr h hs0 hi hs hm hhi
  refine ⟨T, fun t t' ht => ?_⟩
  have h2 := hT t ht
  have h3 := isolation_overshoot_le hr h hs0 hi hs h0 h1 t'
  have h4 := lt_of_sq_lt hm0 (lt_of_le_of_lt h3 hlo)
  grind

end Intervention
end Sir

end BioThreshold
