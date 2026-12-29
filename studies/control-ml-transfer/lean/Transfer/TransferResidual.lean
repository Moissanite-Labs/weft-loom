import ControlWaterbed.Examples

namespace Transfer.Residual
open ControlWaterbed

abbrev Pair := Rat × Rat
def sq (z : Pair) := z.1*z.1 + z.2*z.2
def u (p : Rat) (z : Pair) := -p*(z.2+p*z.1)/(1+p*p)
def v (p : Rat) (z : Pair) := p*(z.1-p*z.2)/(1+p*p)
def step (p : Rat) (z : Pair) : Pair :=
  ((lag p).next z.1 (u p z), (lag p).next z.2 (v p z))
def run (p : Rat) (z : Pair) := repeated (step p) z

theorem cancel {a b c : Rat} (ha : a ≠ 0) (h : a*b = a*c) : b = c := by
  have z : a*(b-c) = 0 := by grind
  have := (Rat.mul_eq_zero.1 z).resolve_left ha
  grind

theorem solve_ports (p : Rat) (z : Pair) :
    u p z = -(lag p).out z.2 (v p z) ∧ v p z = (lag p).out z.1 (u p z) := by
  have h := sq_nonneg p
  have d : 0 < 1+p*p := by grind
  have hu : u p z * (1+p*p) = -p*(z.2+p*z.1) := div_mul_self d
  have hv : v p z * (1+p*p) = p*(z.1-p*z.2) := div_mul_self d
  change u p z = -(p*z.2+p*v p z) ∧ v p z = p*z.1+p*u p z
  constructor <;> apply cancel (show 1+p*p ≠ 0 by grind) <;> grind

theorem skew_run (p : Rat) (z : Pair) :
    Feedback (lag p) (lag p) (fun k => (run p z k).1) (fun k => (run p z k).2)
      (fun k => u p (run p z k)) (fun k => v p (run p z k)) :=
  ⟨fun _ => rfl, fun _ => rfl, fun _ => (solve_ports p _).1, fun _ => (solve_ports p _).2⟩

theorem quarter (p : Rat) (z : Pair) : sq (step p z) = sq z / 4 := by
  obtain ⟨a,b⟩ := solve_ports p z
  change u p z = -(p*z.2+p*v p z) at a
  change v p z = p*z.1+p*u p z at b
  have e : u p z * (p*z.1+p*u p z) + v p z * (p*z.2+p*v p z) = 0 := by
    rw [← b, show p*z.2+p*v p z = -u p z by grind]
    grind
  by_cases hp : p = 0
  · rw [hp]
    unfold sq step lag lin u v
    simp
    grind
  change (1/2*z.1+1*u p z)*(1/2*z.1+1*u p z) +
    (1/2*z.2+1*v p z)*(1/2*z.2+1*v p z) = (z.1*z.1+z.2*z.2)/4
  apply cancel hp
  grind

def diff (z w : Pair) : Pair := (z.1-w.1, z.2-w.2)

theorem distance_drop (p : Rat) (z w : Pair) :
    sq (diff (step p z) (step p w)) = sq (diff z w) / 4 := by
  have e : diff (step p z) (step p w) = step p (diff z w) := by
    apply Prod.ext <;> simp only [step, diff, lag, lin, u, v] <;> grind
  rw [e, quarter]

theorem any_product (G : Rat) : ∃ p : Rat, 0 < p ∧
    (∀ g₁ g₂, SquaredGain (lag p) g₁ → SquaredGain (lag p) g₂ → G < g₁*g₂) ∧
    ∀ z k, sq (run p z k) = (1/4)^k * sq z := by
  obtain ⟨p,hp,_,hg,he⟩ := passive_with_any_gain G
  refine ⟨p,hp,hg,fun z k => ?_⟩
  have f := he _ _ _ _ (skew_run p z) k
  change p*(run p z k).1*(run p z k).1 + p*(run p z k).2*(run p z k).2 =
    (1/4)^k*(p*z.1*z.1+p*z.2*z.2) at f
  unfold sq
  apply cancel (show p ≠ 0 by grind)
  grind

/-- Reversing the second output reverses the sign of its supply. -/
def flipped (p : Rat) := lin (1/2) 1 (-p) (-p)

theorem not_passive {p q : Rat} (hp : 0 < p) (hq : 0 ≤ q) (V : Rat → Rat) :
    ¬ Passive (flipped p) V q := by
  intro h
  have t : V (1/2*2+1*1) ≤ (1-q)*V 2+1*(-p*2 + -p*1) := h.2 2 1
  rw [show (1/2*2+1*1 : Rat) = 2 by decide +kernel] at t
  have := Rat.mul_nonneg hq (h.1 2)
  grind

theorem signal_bound (p : Rat) : FiniteGain (lag p).signal (3*p) ∧
    FiniteGain (flipped p).signal (3*p) := by
  have h : 0 ≤ 3*(p*p) := by have := sq_nonneg p; grind
  constructor <;> apply lin_gain h <;> intro x w <;>
    have := sq_nonneg (p*(x-2*w)) <;> grind

theorem broken_passivity_bound {p : Rat} (hp : 0 < p) (hs : 3*p < 1)
    {e w : Nat → Vec 1} (h : ∀ k, e k = w k + -((flipped p).signal ((lag p).signal e) k))
    (N : Nat) : (1-3*p*(3*p))*(1-3*p*(3*p))*energy e N ≤ energy w N := by
  have := Rat.mul_pos (show 0 < 1-3*p by grind) (show 0 < 1+3*p by grind)
  exact small_gain (signal_bound p).1 (finiteGain_neg (signal_bound p).2)
    (by grind) (by grind) (by grind) h N

/-- With the second sign reversed, a common input of x sustains a 3/2 multiplier. -/
theorem positive_growth (x : Rat) :
    (lag (1/2)).out x x = x ∧ -(flipped (1/2)).out x x = x ∧
    (lag (1/2)).next x x = 3/2*x ∧ (flipped (1/2)).next x x = 3/2*x := by
  simp only [flipped, lag, lin]
  grind

end Transfer.Residual
