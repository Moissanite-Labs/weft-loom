import PackingGyroFab.Examples

namespace Transfer.Updates
open PackingGyroFab
variable {b : Body Rat} {x y : Vec3 Rat} {h k : Rat}

def explicit (b : Body Rat) (h : Rat) (x : Vec3 Rat) := x.add ((b.euler x).smul h)

/-- Skew generator frozen at the midpoint in the Cayley equation. -/
def cayley (w : Vec3 Rat) (h : Rat) (x y : Vec3 Rat) : Prop :=
  y.add ((y.cross w).smul (-h/2)) = x.add ((x.cross w).smul (h/2))

theorem cayley_step (hs : b.Step 0 h x y) :
    cayley (b.spin (mid x y)) h x y ∧ b.Level x y := by
  obtain ⟨p,e⟩ := step_exact b hs
  refine ⟨?_, p, by grind⟩
  unfold Body.Step at hs
  rw [field_zero] at hs
  let w := b.spin (mid x y)
  change y = x.add (((mid x y).cross w).smul h) at hs
  change cayley w h x y
  generalize w = u at *
  have a := congrArg Vec3.x hs
  have c := congrArg Vec3.y hs
  have d := congrArg Vec3.z hs
  unfold cayley
  ext <;> simp only [mid,Vec3.add,Vec3.smul,Vec3.cross] at a c d ⊢ <;> grind

theorem drift_contrast (hs : b.Step 0 h x y) (ht : h ≠ 0)
    (hm : 0 < b.energy (b.euler x)) :
    b.energy y = b.energy x ∧ b.energy y < b.energy (explicit b h x) := by
  have w := (cayley_step hs).2.energy
  have d := (explicit_step_drifts b h x).2
  have p := Rat.mul_pos (self_mul_pos ht) hm
  unfold explicit
  exact ⟨w, by grind⟩

/-- Compare transverse errors at any two states of a conservative run. -/
theorem control_bounds (hl : plate.Level x y) :
    16*(y.y*y.y + y.z*y.z) ≤ 25*(x.y*x.y + x.z*x.z) ∧
    9*(y.x*y.x + y.y*y.y) ≤ 25*(x.x*x.x + x.y*x.y) := by
  have a := minor_axis_stable plate_ordered hl
  have c := major_axis_stable plate_ordered hl
  rw [show plate.alpha = 2/15 by decide +kernel,
      show plate.beta = 3/40 by decide +kernel] at a c
  constructor <;> grind

theorem opposite_readouts {d : Rat} (hd : 0 < d) (small : d ≤ 1) :
    ∃ u v, 0 < u ∧ u < v ∧ (flip 3 4 5 u).y * (flip 3 4 5 v).y < 0 ∧
      plate.Level (flip 3 4 5 u) (flip 3 4 5 v) := by
  obtain ⟨u,v,hu,hv,e,f⟩ := middle_axis_flips plate_flip plate_ordered hd
  obtain ⟨pu,eu⟩ := flip_level plate_flip plate_ordered u
  obtain ⟨pv,ev⟩ := flip_level plate_flip plate_ordered v
  refine ⟨u,v,hu,hv,?_,by grind,?_⟩
  · generalize flip 3 4 5 u = a at *
    generalize flip 3 4 5 v = b at *
    simp only [Vec3.dist2,Vec3.add,Vec3.smul,momentum,Vec3.dot] at e f pu pv
    have := Rat.mul_pos (a := -a.y) (b := b.y) (by grind) (by grind)
    grind
  · unfold Body.middle at eu ev
    grind

theorem damping_descent (hs : b.Step k h x y) (hl : 0 < h*k)
    (hm : 0 < momentum (b.euler (mid x y))) :
    momentum y = momentum x ∧ b.major y < b.major x ∧ b.minor x < b.minor y := by
  obtain ⟨a,c,_⟩ := friction_step hs
  have := Rat.mul_pos hl hm
  exact ⟨(step_exact b hs).1, by grind, by grind⟩

theorem three_step_gap :
    plate.major ⟨6,3,2⟩ - plate.major ⟨2,3,-6⟩ = 20/3 ∧
    plate.minor ⟨2,3,-6⟩ - plate.minor ⟨6,3,2⟩ = 20/3 := by
  obtain ⟨a,b,c,d⟩ := Examples.friction_leaves_first_axis
  have p := (step_exact plate a).1
  have q := (step_exact plate b).1
  have r := (step_exact plate c).1
  unfold Body.major Body.minor
  rw [r,q,p]
  constructor <;> grind

theorem fading_counterexample (n : Nat) :
    plate.major (slowLoss (n+1)) < plate.major (slowLoss n) ∧
    6/125 < plate.major (slowLoss (n+1)) ∧
    plate.minor (slowLoss n) < plate.minor (slowLoss (n+1)) := by
  obtain ⟨p,e,_⟩ := loss_is_not_enough n
  obtain ⟨q,_,a⟩ := loss_is_not_enough (n+1)
  obtain ⟨i,j⟩ := Examples.any_loss (q.trans p.symm) e
  exact ⟨j,a,i⟩

/-- On the sampled meridian the excess is a positive multiple of squared bell. -/
theorem meridian_gap (a b t : Rat) :
    plate.major ⟨a*bell t, -b*bell t, -tilt t⟩ =
      (5/24*(a*a) + 3/40*(b*b)) * (bell t * bell t) := by
  rw [major_eq, show plate.alpha = 2/15 by decide +kernel, show plate.beta = 3/40 by decide +kernel]
  dsimp only
  grind

/-- Applies to every fading iterate, even beyond the sampled horizon. -/
theorem stalled_meridian {a b t : Rat} (unit : a*a+b*b = 1) (low : 1/2 < t) (high : t < 1) :
    6/125 < plate.major ⟨a*bell t, -b*bell t, -tilt t⟩ := by
  rw [meridian_gap]
  have gt := (bell_rises low (y := (1+t)/2) (by grind) (by grind)).1
  have p := Rat.mul_pos (a := bell t - 4/5) (b := bell t + 4/5) (by grind) (by grind)
  have h := Rat.mul_nonneg (self_mul_nonneg a) (self_mul_nonneg (bell t))
  have u := congrArg (fun z => z * (bell t * bell t)) unit
  grind

end Transfer.Updates
