import Transfer.Source.LinAlg
import Transfer.Source.Potential
/-
Discrete gradient flows: the proximal (implicit) step, the explicit step, and what neither can do.
-/
namespace EqTransport

section Energies
variable {n : Nat}

/-- Half the squared distance over the step size. -/
def moveCost (t : Rat) (x y : Vec n) : Rat := sq (fun i => y i - x i) / (2 * t)

/-- `F` lies above its tangents with slope `g`, by at least `lam/2` times the squared distance. For `lam = 0` this is
convexity; `lam < 0` is allowed. -/
def Convex (F : Vec n → Rat) (g : Vec n → Vec n) (lam : Rat) : Prop :=
  ∀ x y, F x + dot (g x) (fun i => y i - x i) + lam / 2 * sq (fun i => y i - x i) ≤ F y

/-- `F` lies below its tangents plus `L/2` times the squared distance. -/
def Smooth (F : Vec n → Rat) (g : Vec n → Vec n) (L : Rat) : Prop :=
  ∀ x y, F y ≤ F x + dot (g x) (fun i => y i - x i) + L / 2 * sq (fun i => y i - x i)

/-- The equation of the implicit step from `x` to `y`: slope at `y` plus velocity is zero. -/
def ProxStep (g : Vec n → Vec n) (t : Rat) (x y : Vec n) : Prop := ∀ i, g y i + (y i - x i) / t = 0

/-- `y` minimizes energy plus moving cost. -/
def ProxMin (F : Vec n → Rat) (t : Rat) (x y : Vec n) : Prop :=
  ∀ z, F y + moveCost t x y ≤ F z + moveCost t x z

theorem sq_split (x y z : Vec n) : sq (fun i => z i - x i) =
    sq (fun i => y i - x i) + 2 * dot (fun i => y i - x i) (fun i => z i - y i) + sq fun i => z i - y i := by
  unfold sq dot
  rw [← mul_sum, ← sum_add, ← sum_add]
  exact sum_congr fun i => by grind

theorem sq_smul (c : Rat) (x : Vec n) : sq (fun i => c * x i) = c * c * sq x := by
  unfold sq; rw [dot_smul_left, dot_smul_right]; grind

theorem ProxStep.slope {g : Vec n → Vec n} {t : Rat} {x y : Vec n} (h : ProxStep g t x y) (i : Fin n) :
    g y i = -(1 / t) * (y i - x i) := by have := h i; grind

/-- **The step equation gives the minimum**, with an exact margin that grows with the squared distance. -/
theorem prox_margin {F : Vec n → Rat} {g : Vec n → Vec n} {lam t : Rat} (hF : Convex F g lam) (ht : 0 < t)
    {x y : Vec n} (h : ProxStep g t x y) (z : Vec n) :
    F y + moveCost t x y + (1 / t + lam) / 2 * sq (fun i => z i - y i) ≤ F z + moveCost t x z := by
  have h1 := hF y z
  have h2 : dot (g y) (fun i => z i - y i) = -(1 / t) * dot (fun i => y i - x i) fun i => z i - y i := by
    rw [← dot_smul_left]; exact sum_congr fun i => by rw [h.slope i]
  unfold moveCost
  rw [sq_split x y z]
  rw [h2] at h1
  generalize dot (fun i => y i - x i) (fun i => z i - y i) = D at *
  generalize sq (fun i => z i - y i) = Z at *
  generalize sq (fun i => y i - x i) = Y at *
  have e1 : (Y + 2 * D + Z) / (2 * t) = Y / (2 * t) + 1 / t * D + 1 / t / 2 * Z := by grind
  rw [e1]; grind

theorem prox_min_of_step {F : Vec n → Rat} {g : Vec n → Vec n} {lam t : Rat} (hF : Convex F g lam)
    (ht : 0 < t) (hl : 0 < 1 + lam * t) {x y : Vec n} (h : ProxStep g t x y) : ProxMin F t x y := by
  intro z
  have h1 := prox_margin hF ht h z
  have h2 : 0 < 1 / t + lam := by
    have : 1 / t + lam = (1 + lam * t) / t := by grind
    rw [this]; exact div_pos hl ht
  have := Rat.mul_nonneg (show 0 ≤ (1 / t + lam) / 2 by grind) (sq_nonneg' fun i => z i - y i)
  grind

/-- **The optimality equation.** For a smooth energy the minimizer is exactly the solution of the step equation. -/
theorem prox_iff {F : Vec n → Rat} {g : Vec n → Vec n} {lam L t : Rat} (hF : Convex F g lam)
    (hL : Smooth F g L) (hL0 : 0 ≤ L) (ht : 0 < t) (hl : 0 < 1 + lam * t) {x y : Vec n} :
    ProxMin F t x y ↔ ProxStep g t x y := by
  refine ⟨fun h => ?_, prox_min_of_step hF ht hl⟩
  -- move a little against the residual
  let r : Vec n := fun i => g y i + 1 / t * (y i - x i)
  have hK : 0 < L + 1 / t := by have := div_pos (by decide : (0 : Rat) < 1) ht; grind
  have hr : sq r = 0 := by
    apply Classical.byContradiction
    intro hne
    have hpos : 0 < sq r := by have := sq_nonneg' r; grind
    obtain ⟨s, hs, e3⟩ : ∃ s : Rat, 0 < s ∧ s * (L + 1 / t) = 1 :=
      ⟨1 / (L + 1 / t), div_pos (by decide) hK, div_mul_self hK⟩
    have h1 := h fun i => y i + -s * r i
    have h2 := hL y fun i => y i + -s * r i
    have e0 : (fun i => y i + -s * r i - y i) = fun i => -s * r i := by funext i; grind
    unfold moveCost at h1
    rw [sq_split x y fun i => y i + -s * r i] at h1
    rw [e0] at h1 h2
    rw [sq_smul] at h1 h2
    rw [dot_smul_right] at h1 h2
    have e1 : sq r = dot (g y) r + 1 / t * dot (fun i => y i - x i) r := by
      rw [← dot_smul_left, ← dot_add_left]; rfl
    generalize dot (g y) r = A at *
    generalize dot (fun i => y i - x i) r = B at *
    generalize sq (fun i => y i - x i) = Y at *
    generalize sq r = R at *
    have e2 : (Y + 2 * (-s * B) + -s * -s * R) / (2 * t) = Y / (2 * t) - s * (1 / t * B) + s * s * (1 / t) / 2 * R := by
      grind
    rw [e2] at h1
    have e4 : s * s * (L + 1 / t) = s := by rw [Rat.mul_assoc, e3]; grind
    have e5 : s * s * (L + 1 / t) * R = s * R := by rw [e4]
    have e6 : s * R = s * A + s * (1 / t * B) := by rw [e1]; grind
    have e7 := Rat.mul_pos hs hpos
    generalize 1 / t * B = C at *
    generalize 1 / t = c at *
    generalize Y / (2 * t) = E at *
    have e8 : s * s * (L + c) * R = s * s * L * R + s * s * c * R := by grind
    grind
  intro i
  have := sq_eq_zero hr i
  simp only [r] at this; grind

/-- **Dissipation inequality with its exact margin.** One implicit step lowers the energy by at least the moving cost,
twice over, plus the convexity term. It holds for every step size. -/
theorem prox_descent {F : Vec n → Rat} {g : Vec n → Vec n} {lam t : Rat} (hF : Convex F g lam) (ht : 0 < t)
    {x y : Vec n} (h : ProxStep g t x y) :
    F y + moveCost t x y + (1 / t + lam) / 2 * sq (fun i => y i - x i) ≤ F x := by
  have h1 := prox_margin hF ht h x
  have h2 : moveCost t x x = 0 := by
    unfold moveCost
    rw [show sq (fun i => x i - x i) = 0 from sq_eq_zero_iff.2 fun i => by grind]; grind
  rw [h2, sq_sub_comm x y] at h1; grind

/-- The descent that any minimizer satisfies, without convexity. -/
theorem ProxMin.descent {F : Vec n → Rat} {t : Rat} {x y : Vec n} (h : ProxMin F t x y) :
    F y + moveCost t x y ≤ F x := by
  have h1 := h x
  have h2 : moveCost t x x = 0 := by
    unfold moveCost
    rw [show sq (fun i => x i - x i) = 0 from sq_eq_zero_iff.2 fun i => by grind]; grind
  rw [h2] at h1; grind

/-- Slopes of a convex energy grow along the displacement. -/
theorem Convex.slopes {F : Vec n → Rat} {g : Vec n → Vec n} {lam : Rat} (hF : Convex F g lam) (x y : Vec n) :
    lam * sq (fun i => x i - y i) ≤ dot (fun i => g x i - g y i) fun i => x i - y i := by
  have h1 := hF x y
  have h2 := hF y x
  rw [sq_sub_comm y x] at h1
  have e : dot (g x) (fun i => y i - x i) = -dot (g x) fun i => x i - y i := by
    unfold dot; rw [← sum_neg]; exact sum_congr fun i => by grind
  rw [e] at h1
  rw [dot_sub_left]; grind

/-- **Contraction.** Two implicit steps from different points approach each other by the factor `1/(1 + lam t)`. -/
theorem prox_contraction {F : Vec n → Rat} {g : Vec n → Vec n} {lam t : Rat} (hF : Convex F g lam)
    (ht : 0 < t) (hl : 0 < 1 + lam * t) {x y x' y' : Vec n} (h : ProxStep g t x x') (h' : ProxStep g t y y') :
    (1 + lam * t) * (1 + lam * t) * sq (fun i => x' i - y' i) ≤ sq fun i => x i - y i := by
  have h1 := hF.slopes x' y'
  have e1 : dot (fun i => x i - y i) (fun i => x' i - y' i) =
      sq (fun i => x' i - y' i) + t * dot (fun i => g x' i - g y' i) fun i => x' i - y' i := by
    unfold sq; rw [← dot_smul_left, ← dot_add_left]
    refine sum_congr fun i => ?_
    have a1 := h i
    have a2 := h' i
    have a3 : x i - y i = x' i - y' i + t * (g x' i - g y' i) := by grind
    simp only [a3]
  have h2 := cauchy_schwarz (fun i => x i - y i) fun i => x' i - y' i
  have h3 := mul_le_left h1 (Rat.le_of_lt ht)
  have h4 := sq_nonneg' fun i => x' i - y' i
  have h5 := sq_nonneg' fun i => x i - y i
  generalize dot (fun i => x i - y i) (fun i => x' i - y' i) = D at *
  generalize dot (fun i => g x' i - g y' i) (fun i => x' i - y' i) = G at *
  generalize sq (fun i => x' i - y' i) = Q at *
  generalize sq (fun i => x i - y i) = P at *
  by_cases hz : Q = 0
  · rw [hz]; grind
  · have hQ : 0 < Q := by grind
    have h6 : (1 + lam * t) * Q ≤ D := by grind
    have h7 : 0 ≤ (1 + lam * t) * Q := Rat.mul_nonneg (Rat.le_of_lt hl) h4
    have h8 := mul_le_mul' h6 h6 h7 (Rat.le_trans h7 h6)
    refine Rat.le_of_mul_le_mul_right (c := Q) ?_ hQ
    grind

/-- **The clock stops exactly at equilibrium.** The implicit step does not move iff the slope is zero. -/
theorem prox_halts_iff {F : Vec n → Rat} {g : Vec n → Vec n} {lam t : Rat} (hF : Convex F g lam)
    (ht : 0 < t) (hl : 0 < 1 + lam * t) {x y : Vec n} (h : ProxStep g t x y) :
    (∀ i, y i = x i) ↔ ∀ i, g x i = 0 := by
  constructor
  · intro e i
    have : y = x := funext e
    subst this
    have := h i; grind
  · intro h0
    have hx : ProxStep g t x x := fun i => by rw [h0 i]; grind
    have h1 := prox_contraction hF ht hl h hx
    have h2 : sq (fun i => x i - x i) = 0 := sq_eq_zero_iff.2 fun i => by grind
    rw [h2] at h1
    have h3 := sq_nonneg' fun i => y i - x i
    have h4 : sq (fun i => y i - x i) = 0 := by
      have := Rat.mul_pos hl hl
      apply Classical.byContradiction
      intro hne
      have := Rat.mul_pos this (show 0 < sq fun i => y i - x i by grind)
      grind
    intro i
    have := sq_eq_zero h4 i; grind

/-- Orbit of implicit steps with any positive step sizes. -/
def ProxOrbit (g : Vec n → Vec n) (t : Nat → Rat) (x : Nat → Vec n) : Prop :=
  ∀ k, 0 < t k ∧ ProxStep g (t k) (x k) (x (k + 1))

/-- **Geometric approach to equilibrium** with factor `(1 + lam t)^-2` per step for the squared distance. -/
theorem prox_rate {F : Vec n → Rat} {g : Vec n → Vec n} {lam t : Rat} (hF : Convex F g lam) (hl : 0 ≤ lam)
    {x : Nat → Vec n} (hx : ProxOrbit g (fun _ => t) x) {r : Vec n} (hr : ∀ i, g r i = 0) (k : Nat) :
    ((1 + lam * t) * (1 + lam * t)) ^ k * sq (fun i => x k i - r i) ≤ sq fun i => x 0 i - r i := by
  have ht := (hx 0).1
  have h1 : 0 < 1 + lam * t := by have := Rat.mul_nonneg hl (Rat.le_of_lt ht); grind
  induction k with
  | zero => rw [Rat.pow_zero]; grind
  | succ k ih =>
    have h2 := prox_contraction hF ht h1 (hx k).2 (y := r) (y' := r) fun i => by rw [hr i]; grind
    have h3 := mul_le_left h2 (Rat.pow_nonneg (n := k) (Rat.le_of_lt (Rat.mul_pos h1 h1)))
    rw [Rat.pow_succ]; grind

/-- With strong convexity the orbit settles at the equilibrium. -/
theorem prox_settles {F : Vec n → Rat} {g : Vec n → Vec n} {lam t : Rat} (hF : Convex F g lam) (hl : 0 < lam)
    {x : Nat → Vec n} (hx : ProxOrbit g (fun _ => t) x) {r : Vec n} (hr : ∀ i, g r i = 0) :
    Vanishes fun k => sq fun i => x k i - r i := by
  have ht := (hx 0).1
  have h1 : 0 < 1 + lam * t := by have := Rat.mul_pos hl ht; grind
  have h2 : 1 < (1 + lam * t) * (1 + lam * t) := by
    have := Rat.mul_pos hl ht
    have := Rat.mul_pos this this
    grind
  have h3 : 0 ≤ 1 / ((1 + lam * t) * (1 + lam * t)) := div_nonneg (by decide) (by grind)
  refine vanishes_of_geometric h3 (by rw [div_lt_iff (by grind)]; grind) (sq_nonneg' _) fun k => ?_
  have h4 := prox_contraction hF ht h1 (hx k).2 (y := r) (y' := r) fun i => by rw [hr i]; grind
  have h5 := mul_le_left h4 h3
  have h6 : 1 / ((1 + lam * t) * (1 + lam * t)) * ((1 + lam * t) * (1 + lam * t)) = 1 := div_mul_self (by grind)
  generalize sq (fun i => x (k + 1) i - r i) = a at *
  generalize 1 / ((1 + lam * t) * (1 + lam * t)) = c at *
  generalize (1 + lam * t) * (1 + lam * t) = d at *
  have : c * (d * a) = c * d * a := by grind
  rw [this, h6] at h5; grind

/-- Energy never rises along the orbit. -/
theorem orbit_energy {F : Vec n → Rat} {t : Nat → Rat} {x : Nat → Vec n} (ht : ∀ k, 0 < t k)
    (hx : ∀ k, ProxMin F (t k) (x k) (x (k + 1))) (k m : Nat) : F (x (k + m)) ≤ F (x k) := by
  induction m with
  | zero => exact Rat.le_refl
  | succ m ih =>
    have h1 := (hx (k + m)).descent
    have h2 : 0 ≤ moveCost (t (k + m)) (x (k + m)) (x (k + m + 1)) :=
      div_nonneg (sq_nonneg' _) (by have := ht (k + m); grind)
    rw [← Nat.add_assoc]; grind

/-- **No periodic orbit.** If a sequence of minimizing steps returns to its start, it never moved. No convexity is
needed, and the step sizes may change. -/
theorem no_periodic_orbit {F : Vec n → Rat} {t : Nat → Rat} {x : Nat → Vec n} (ht : ∀ k, 0 < t k)
    (hx : ∀ k, ProxMin F (t k) (x k) (x (k + 1))) {N : Nat} (hN : x N = x 0) :
    ∀ k, k < N → x (k + 1) = x k := by
  intro k hk
  have h1 := orbit_energy ht hx 0 k
  have h2 := orbit_energy ht hx (k + 1) (N - (k + 1))
  rw [show k + 1 + (N - (k + 1)) = N by omega, hN] at h2
  rw [Nat.zero_add] at h1
  have h3 := (hx k).descent
  have h4 : moveCost (t k) (x k) (x (k + 1)) ≤ 0 := by grind
  unfold moveCost at h4
  rw [div_le_iff (by have := ht k; grind)] at h4
  have h5 := sq_nonneg' fun i => x (k + 1) i - x k i
  have h6 : sq (fun i => x (k + 1) i - x k i) = 0 := by grind
  funext i
  have := sq_eq_zero h6 i; grind

/-! ### Slopes of a convex energy have no curl -/

/-- **Loops do no positive work.** Around any closed polygon the slope of a convex energy does work at most zero. This
is cyclical monotonicity for the cost `-<x, y>`. -/
theorem slope_loop {F : Vec n → Rat} {g : Vec n → Vec n} (hF : Convex F g 0) (a : Vec n) (l : List (Vec n)) :
    loop (fun x y => dot (g x) fun i => y i - x i) a l ≤ 0 := by
  have h1 := along_le (E := fun _ _ => True) (f := fun x y => dot (g x) fun i => y i - x i)
    (g := fun x y => F y - F x) (fun x y _ => by have := hF x y; grind) (a := a) (l := l ++ [a])
    (by
      generalize l ++ [a] = m
      induction m generalizing a with
      | nil => trivial
      | cons b m ih => exact ⟨trivial, ih b⟩)
  have h2 := loop_potential F a l
  unfold loop at h2 ⊢; grind

/-! ### Quadratic energies -/

/-- `x Q x / 2 - b x`. -/
def quadratic (Q : Fin n → Fin n → Rat) (b x : Vec n) : Rat := dot x (act Q x) / 2 - dot b x

/-- Its slope `Q x - b`. -/
def slope (Q : Fin n → Fin n → Rat) (b x : Vec n) : Vec n := fun i => act Q x i - b i

theorem act_symm {Q : Fin n → Fin n → Rat} (hQ : ∀ i j, Q i j = Q j i) (x y : Vec n) :
    dot x (act Q y) = dot y (act Q x) := by
  unfold dot act
  rw [show (fun i => x i * sum fun j => Q i j * y j) = fun i => sum fun j => x i * (Q i j * y j) from by
    funext i; rw [mul_sum], sum_comm]
  exact sum_congr fun j => by rw [← mul_sum]; exact sum_congr fun i => by rw [hQ i j]; grind

/-- The energy at `y` from its value, slope and curvature at `x`, exactly. -/
theorem quadratic_expand {Q : Fin n → Fin n → Rat} (hQ : ∀ i j, Q i j = Q j i) (b x y : Vec n) :
    quadratic Q b y = quadratic Q b x + dot (slope Q b x) (fun i => y i - x i) +
      dot (fun i => y i - x i) (act Q fun i => y i - x i) / 2 := by
  unfold quadratic slope
  rw [show act Q (fun i => y i - x i) = fun i => act Q y i - act Q x i from funext fun i => act_sub Q y x i]
  simp only [dot_sub_left, dot_sub_right]
  have h1 := act_symm hQ x y
  rw [dot_comm (act Q x) y, dot_comm (act Q x) x]
  grind

theorem quadratic_convex {Q : Fin n → Fin n → Rat} (hQ : ∀ i j, Q i j = Q j i) {lam : Rat}
    (h : ∀ x : Vec n, lam * sq x ≤ dot x (act Q x)) (b : Vec n) : Convex (quadratic Q b) (slope Q b) lam := by
  intro x y
  rw [quadratic_expand hQ b x y]
  have := h fun i => y i - x i
  grind

theorem quadratic_smooth {Q : Fin n → Fin n → Rat} (hQ : ∀ i j, Q i j = Q j i) {L : Rat}
    (h : ∀ x : Vec n, dot x (act Q x) ≤ L * sq x) (b : Vec n) : Smooth (quadratic Q b) (slope Q b) L := by
  intro x y
  rw [quadratic_expand hQ b x y]
  have := h fun i => y i - x i
  grind

/-- **The implicit step exists in fractions** for every quadratic energy, from every point, for every step size with
`1 + lam t > 0`. -/
theorem prox_exists {Q : Fin n → Fin n → Rat} {lam t : Rat} (h : ∀ x : Vec n, lam * sq x ≤ dot x (act Q x))
    (ht : 0 < t) (hl : 0 < 1 + lam * t) (b x : Vec n) : ∃ y, ProxStep (slope Q b) t x y := by
  let A : Fin n → Fin n → Rat := fun i j => (if j = i then 1 else 0) + t * Q i j
  have hA : ∀ y i, act A y i = y i + t * act Q y i := by
    intro y i
    unfold act
    rw [← mul_sum, ← sum_ite_eq i y, ← sum_add]
    exact sum_congr fun j => by simp only [A]; split <;> grind
  have hd : Definite A := by
    intro y hy
    have h1 := sq_pos hy
    have h2 := mul_le_left (h y) (Rat.le_of_lt ht)
    have h3 := Rat.mul_pos hl h1
    have e : dot y (act A y) = sq y + t * dot y (act Q y) := by
      unfold sq; rw [← dot_smul_right, ← dot_add_right]; exact sum_congr fun i => by rw [hA]
    rw [e]; grind
  obtain ⟨y, hy⟩ := hd.solve fun i => x i + t * b i
  refine ⟨y, fun i => ?_⟩
  have := hy i
  rw [hA] at this
  unfold slope; grind

/-- **Exact dissipation identity** for quadratic energies: the energy lost in one implicit step is the squared
displacement over `t`, plus half the curvature along it. -/
theorem prox_identity {Q : Fin n → Fin n → Rat} (hQ : ∀ i j, Q i j = Q j i) {b x y : Vec n} {t : Rat}
    (h : ProxStep (slope Q b) t x y) :
    quadratic Q b x - quadratic Q b y =
      sq (fun i => y i - x i) / t + dot (fun i => y i - x i) (act Q fun i => y i - x i) / 2 := by
  rw [quadratic_expand hQ b y x]
  have h1 : dot (slope Q b y) (fun i => x i - y i) = sq (fun i => y i - x i) / t := by
    rw [show sq (fun i => y i - x i) / t = 1 / t * sq fun i => y i - x i by grind]
    unfold sq dot; rw [← mul_sum]
    exact sum_congr fun i => by rw [h.slope i]; grind
  have h2 : (fun i => x i - y i) = fun i => -1 * (y i - x i) := by funext i; grind
  have h3 : act Q (fun i => -1 * (y i - x i)) = fun i => -1 * act Q (fun i => y i - x i) i :=
    funext fun i => act_smul Q (-1) _ i
  rw [h1, h2, h3, dot_smul_left, dot_smul_right]; grind

/-! ### The explicit step -/

/-- `x - t g(x)`. -/
def euler (g : Vec n → Vec n) (t : Rat) (x : Vec n) : Vec n := fun i => x i - t * g x i

/-- **Explicit descent below the wall `2/L`.** The energy falls by at least `t (1 - L t / 2)` times the squared slope. -/
theorem euler_descent {F : Vec n → Rat} {g : Vec n → Vec n} {L : Rat} (hF : Smooth F g L) (t : Rat) (x : Vec n) :
    F (euler g t x) + t * (1 - L * t / 2) * sq (g x) ≤ F x := by
  have h1 := hF x (euler g t x)
  have e : (fun i => euler g t x i - x i) = fun i => -t * g x i := by funext i; unfold euler; grind
  rw [e, dot_smul_right, sq_smul] at h1
  unfold sq at h1 ⊢; grind

theorem euler_strict {F : Vec n → Rat} {g : Vec n → Vec n} {L t : Rat} (hF : Smooth F g L) (hL : 0 < L)
    (ht : 0 < t) (h : t < 2 / L) {x : Vec n} (hx : ∃ i, g x i ≠ 0) : F (euler g t x) < F x := by
  have h1 := euler_descent hF t x
  rw [lt_div_iff hL] at h
  have := Rat.mul_pos (Rat.mul_pos ht (show 0 < 1 - L * t / 2 by grind)) (sq_pos hx)
  grind

/-- Explicit orbit of a quadratic energy. -/
def eulerOrbit (Q : Fin n → Fin n → Rat) (t : Rat) (x : Vec n) : Nat → Vec n
  | 0 => x
  | k + 1 => euler (slope Q fun _ => 0) t (eulerOrbit Q t x k)

/-- Along an eigenvector every explicit step multiplies by `1 - t L`. -/
theorem eulerOrbit_eigen {Q : Fin n → Fin n → Rat} {L : Rat} {v : Vec n} (h : ∀ i, act Q v i = L * v i) (t : Rat) (k : Nat)
    (i : Fin n) : eulerOrbit Q t v k i = (1 - t * L) ^ k * v i := by
  induction k generalizing i with
  | zero => rw [Rat.pow_zero]; show v i = _; grind
  | succ k ih =>
    show eulerOrbit Q t v k i - t * (act Q (eulerOrbit Q t v k) i - 0) = _
    rw [show eulerOrbit Q t v k = fun j => (1 - t * L) ^ k * v j from funext ih, act_smul, h, Rat.pow_succ]
    grind

theorem pow_sq (a : Rat) (k : Nat) : a ^ k * a ^ k = (a * a) ^ k := (mul_pow a a k).symm

theorem eulerOrbit_sq {Q : Fin n → Fin n → Rat} {L : Rat} {v : Vec n} (h : ∀ i, act Q v i = L * v i) (t : Rat) (k : Nat) :
    sq (eulerOrbit Q t v k) = ((1 - t * L) * (1 - t * L)) ^ k * sq v := by
  rw [show eulerOrbit Q t v k = fun i => (1 - t * L) ^ k * v i from funext (eulerOrbit_eigen h t k), sq_smul, pow_sq]

/-- **The wall `2/L`, exactly.** Started along a direction of curvature `L`, the explicit scheme settles iff
`0 < t < 2/L`. -/
theorem euler_threshold {Q : Fin n → Fin n → Rat} {L : Rat} (hL : 0 < L) {v : Vec n} (hv : ∃ i, v i ≠ 0)
    (h : ∀ i, act Q v i = L * v i) (t : Rat) :
    (Vanishes fun k => sq (eulerOrbit Q t v k)) ↔ 0 < t ∧ t < 2 / L := by
  have hs := sq_pos hv
  constructor
  · intro hV
    apply Classical.byContradiction
    intro hn
    have hge : 1 ≤ (1 - t * L) * (1 - t * L) := by
      rw [lt_div_iff hL] at hn
      by_cases h0 : 0 < t
      · have h1 : 2 ≤ t * L := by grind
        have := Rat.mul_nonneg (show 0 ≤ t * L by grind) (show 0 ≤ t * L - 2 by grind)
        grind
      · have h1 := Rat.mul_nonneg (show 0 ≤ -t by grind) (Rat.le_of_lt hL)
        have := sq_nonneg (t * L)
        grind
    refine not_vanishes_of_floor hs (fun k => ?_) hV
    rw [eulerOrbit_sq h]
    have := mul_le_right (one_le_pow hge k) (Rat.le_of_lt hs)
    grind
  · rintro ⟨h0, h1⟩
    rw [lt_div_iff hL] at h1
    have h2 := Rat.mul_pos h0 hL
    have h3 : (1 - t * L) * (1 - t * L) < 1 := by
      have := Rat.mul_pos h2 (show 0 < 2 - t * L by grind); grind
    have h4 := (vanishes_pow (sq_nonneg (1 - t * L)) h3).const_mul (Rat.le_of_lt hs)
    exact Vanishes.of_le (fun k => by rw [eulerOrbit_sq h]; grind) h4

/-- **On the wall** the orbit alternates between two points forever, with constant energy. -/
theorem euler_oscillates {Q : Fin n → Fin n → Rat} {L : Rat} (hL : 0 < L) {v : Vec n} (h : ∀ i, act Q v i = L * v i)
    (k : Nat) (i : Fin n) : eulerOrbit Q (2 / L) v (2 * k) i = v i ∧ eulerOrbit Q (2 / L) v (2 * k + 1) i = -v i := by
  have e : 1 - 2 / L * L = -1 := by rw [div_mul_self hL]; grind
  have e1 : (-1 : Rat) ^ (2 * k) = 1 := by
    induction k with
    | zero => rfl
    | succ k ih => rw [show 2 * (k + 1) = 2 * k + 1 + 1 by omega, Rat.pow_succ, Rat.pow_succ, ih]; grind
  rw [eulerOrbit_eigen h, eulerOrbit_eigen h, e, Rat.pow_succ, e1]
  constructor <;> grind

/-- **Beyond the wall** the orbit leaves every bound. -/
theorem euler_diverges {Q : Fin n → Fin n → Rat} {L t : Rat} (hL : 0 < L) {v : Vec n} (hv : ∃ i, v i ≠ 0)
    (h : ∀ i, act Q v i = L * v i) (ht : 2 / L < t) : Diverges fun k => sq (eulerOrbit Q t v k) := by
  have hs := sq_pos hv
  rw [div_lt_iff hL] at ht
  have h1 : 1 < (1 - t * L) * (1 - t * L) := by
    have := Rat.mul_pos (show 0 < t * L by grind) (show 0 < t * L - 2 by grind); grind
  intro b
  obtain ⟨T, hT⟩ := diverges_pow h1 (b / sq v)
  refine ⟨T, fun k hk => ?_⟩
  have h2 := hT k hk
  rw [div_lt_iff hs] at h2
  show b < sq (eulerOrbit Q t v k)
  rw [eulerOrbit_sq h]; exact h2

/-- The implicit scheme on the same start: division by `1 + t L`, so it settles for every step size. -/
theorem prox_eigen {Q : Fin n → Fin n → Rat} {L t : Rat} (hL : 0 < L) (ht : 0 < t) {v : Vec n}
    (h : ∀ i, act Q v i = L * v i) : ProxStep (slope Q fun _ => 0) t v fun i => 1 / (1 + t * L) * v i := by
  intro i
  have h1 : 0 < 1 + t * L := by have := Rat.mul_pos ht hL; grind
  unfold slope
  rw [act_smul, h]
  have h2 : 1 / (1 + t * L) * (1 + t * L) = 1 := div_mul_self h1
  generalize 1 / (1 + t * L) = c at *
  have h3 : (c * v i - v i) / t = (c - 1) * v i / t := by grind
  have h4 : c - 1 = -(c * L) * t := by grind
  rw [h3, h4]; grind

end Energies

end EqTransport
