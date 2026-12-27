import Transfer.Source.Examples

namespace Transfer
open EqTransport EqTransport.Examples

def diagLoss : Table 2 2 := #v[#v[2,0], #v[0,1]]
def top : Vec 2 := (#v[1,0] : Row 2).get
def flatAxis : Vec 2 := (#v[0,1] : Row 2).get
def gradLoss := slope diagLoss.fn (fun _ => 0)

/-- One Hessian, two starts and the same step sizes. On the top axis the wall gives
    a two-cycle. On the other axis it gives the minimiser immediately. -/
theorem directional_cliff :
    sq (euler gradLoss (1/2) top) = 0 ∧
    (∀ k i, eulerOrbit diagLoss.fn 1 top (2*k) i = top i ∧
      eulerOrbit diagLoss.fn 1 top (2*k+1) i = -top i) ∧
    Diverges (fun k => sq (eulerOrbit diagLoss.fn (3/2) top k)) ∧
    sq (euler gradLoss 1 flatAxis) = 0 ∧
    sq (euler gradLoss (3/2) flatAxis) = 1/4 ∧
    ProxStep gradLoss 1 top (#v[1/3,0] : Row 2).get ∧
    ProxStep gradLoss 1 flatAxis (#v[0,1/2] : Row 2).get ∧
    ProxStep gradLoss (3/2) top (#v[1/4,0] : Row 2).get := by
  have he : ∀ i, act diagLoss.fn top i = 2 * top i := by decide +kernel
  exact ⟨by decide +kernel, by simpa only [show (2 : Rat) / 2 = 1 by decide +kernel] using euler_oscillates (by decide) he,
    euler_diverges (by decide) ⟨0, by decide +kernel⟩ he (by decide +kernel),
    by decide +kernel, by decide +kernel, by unfold ProxStep; decide +kernel,
    by unfold ProxStep; decide +kernel, by unfold ProxStep; decide +kernel⟩

/-- Solving the stationarity equation uphill rules out a proximal minimiser. -/
theorem uphill_root :
    let F : Vec 1 → Rat := fun x => -(x 0 * x 0) / 2
    let x : Vec 1 := fun _ => 2
    let y : Vec 1 := fun _ => -1
    ProxStep (fun z i => -z i) 3 x y ∧ F y - F x = 3/2 ∧ ¬ ProxMin F 3 x y := by
  intro F x y
  refine ⟨implicit_needs_convexity.2.1, by decide +kernel, fun h => ?_⟩
  exact absurd h.descent (by decide +kernel)

/-- A convex potential game solved implicitly cannot close even one nontrivial loop. -/
theorem potential_no_return {n : Nat} {F : Vec n → Rat} {g : Vec n → Vec n}
    (hc : Convex F g 0) {t : Nat → Rat} (ht : ∀ k, 0 < t k) {x : Nat → Vec n}
    (hx : ∀ k, ProxStep g (t k) (x k) (x (k+1))) {N : Nat}
    (hm : ∃ k, k < N ∧ x (k+1) ≠ x k) : x N ≠ x 0 := by
  rintro h
  obtain ⟨k, hk, hne⟩ := hm
  exact hne (no_periodic_orbit ht (fun j => prox_min_of_step hc (ht j) (by grind) (hx j)) h k hk)

def extra (g : Vec 2 → Vec 2) (t : Rat) (z : Vec 2) : Vec 2 :=
  fun i => z i - t * g (euler g t z) i

/-- For the saddle field of -xy, Euler spirals out. The correction has a second wall at t=1. -/
theorem rotation_factors (t : Rat) (z : Vec 2) :
    sq (euler turn t z) = (1+t*t)*sq z ∧
    sq (extra turn t z) = (1-t*t+t*t*t*t)*sq z := by
  change (z 0-t*(-z 1))*(z 0-t*(-z 1)) + ((z 1-t*z 0)*(z 1-t*z 0)+0) =
    (1+t*t)*(z 0*z 0+(z 1*z 1+0)) ∧
    (z 0-t*(-(z 1-t*z 0)))*(z 0-t*(-(z 1-t*z 0))) +
      ((z 1-t*(z 0-t*(-z 1)))*(z 1-t*(z 0-t*(-z 1)))+0) =
      (1-t*t+t*t*t*t)*(z 0*z 0+(z 1*z 1+0))
  constructor <;> grind

/-- A step that removes the potential direction in Euler leaves it intact in extragradient. -/
theorem potential_stall (z : Vec 2) : euler id 1 z = (fun _ => 0) ∧ extra id 1 z = z := by
  constructor <;> funext i <;> simp [extra, euler] <;> grind

def work (g : Vec 2 → Vec 2) (x y : Vec 2) : Rat :=
  dot (g (fun i => (x i + y i)/2)) (fun i => y i - x i)

/-- Midpoint integration is exact for this linear game. The gradient contribution
    telescopes while the rotation contributes twice the oriented area. -/
theorem rectangle_work (r s a b : Rat) :
    let g := fun z : Vec 2 => fun i => a*z i + b*turn z i
    let o : Vec 2 := fun _ => 0
    let u : Vec 2 := fun i => if i = 0 then r else 0
    let v : Vec 2 := fun i => if i = 0 then r else s
    let w : Vec 2 := fun i => if i = 0 then 0 else s
    work g o u + work g u v + work g v w + work g w o = 2*b*r*s := by
  intro g o u v w
  have e (x y : Vec 2) : work g x y =
      (a*((x 0+y 0)/2) + b*(-((x 1+y 1)/2)))*(y 0-x 0) +
      ((a*((x 1+y 1)/2) + b*((x 0+y 0)/2))*(y 1-x 1)+0) := rfl
  rw [e, e, e, e]
  simp only [o, u, v, w, ite_true, show (1 : Fin 2) ≠ 0 by decide, ite_false]
  grind

/-- On the square, edge differences with zero sum are perpendicular to constant circulation. -/
theorem square_projection (a b c d : Rat) :
    let m := (a+b+c+d)/4
    (a-m)*m+(b-m)*m+(c-m)*m+(d-m)*m = 0 ∧
    a*a+b*b+c*c+d*d = (a-m)*(a-m)+(b-m)*(b-m)+(c-m)*(c-m)+(d-m)*(d-m)+4*m*m := by
  intro m
  unfold m
  constructor <;> grind

/-- Clockwise rotation by a quarter turn. -/
def clockwise (z : Vec 2) : Vec 2 := fun i => if i = 0 then z 1 else -z 0

/-- On the same monotone saddle operator the implicit midpoint rule at step two
    is an exact nonconstant four-cycle. Simultaneous Euler increases the radius. -/
theorem midpoint_and_simultaneous (z : Vec 2) (hz : ∃ i, z i ≠ 0) (t : Rat) (ht : 0 < t) :
    (∀ i, clockwise z i = z i - 2 * turn (fun j => (z j + clockwise z j)/2) i) ∧
    clockwise (clockwise (clockwise (clockwise z))) = z ∧
    clockwise (clockwise z) ≠ z ∧ sq z < sq (euler turn t z) := by
  have hh (i : Fin 2) : i = 0 ∨ i = 1 := by omega
  refine ⟨fun i => ?_, ?_, fun he => ?_, ?_⟩
  · rcases hh i with rfl | rfl <;> simp [turn, clockwise] <;> grind
  · funext i
    rcases hh i with rfl | rfl <;> simp [clockwise] <;> grind
  · obtain ⟨i, hi⟩ := hz
    have eq := congrFun he i
    rcases hh i with rfl | rfl <;> simp [clockwise] at eq <;> grind
  · rw [(rotation_factors t z).1]
    have := Rat.mul_pos (Rat.mul_pos ht ht) (sq_pos hz)
    grind

end Transfer
