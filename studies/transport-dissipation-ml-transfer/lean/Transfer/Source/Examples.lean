import Transfer.Source.Checker
/-
Counterexamples: usual short statements that fail, each with exact fractions. A comment before each one gives
the short statement.
-/
namespace EqTransport.Examples

/-! ### Transport -/

def swapCost : Table 3 3 := #v[#v[1, 0, 3], #v[3, 1, 0], #v[0, 3, 1]]
def ones : Row 3 := #v[1, 1, 1]
def diagonal : Table 3 3 := #v[#v[1, 0, 0], #v[0, 1, 0], #v[0, 0, 1]]

/-- "A plan that no exchange of two targets improves is optimal." False: here every exchange of two targets costs more,
and rotating three targets saves everything. -/
theorem exchanges_are_not_enough :
    (∀ x y : Fin 3 × Fin 3, 0 < diagonal.fn x.1 x.2 → 0 < diagonal.fn y.1 y.2 →
      0 ≤ loop (reroute swapCost.fn) x [y]) ∧
    ¬ Optimal swapCost.fn ones.get ones.get diagonal.fn := by
  constructor
  · have h : ∀ i j k l : Fin 3, 0 < diagonal.fn i j → 0 < diagonal.fn k l →
        0 ≤ loop (reroute swapCost.fn) (i, j) [(k, l)] := by decide +kernel
    exact fun x y => h x.1 x.2 y.1 y.2
  · intro h
    have := h.monotone (0, 0) [(1, 1), (2, 2)] (by decide +kernel)
    exact absurd this (by decide +kernel)

def squareCost : Table 3 3 := #v[#v[0, 1, 4], #v[1, 0, 1], #v[4, 1, 0]]
def atZero : Row 3 := #v[1, 0, 0]
def atTwo : Row 3 := #v[0, 0, 1]
def jump : Table 3 3 := #v[#v[0, 0, 1], #v[0, 0, 0], #v[0, 0, 0]]

/-- "One potential certifies the cost for any symmetric cost that is zero on the diagonal." False for the squared distance
on a line: the cost is 4, no potential proves more than 2. The triangle inequality is needed. -/
theorem one_potential_needs_triangle :
    Optimal squareCost.fn atZero.get atTwo.get jump.fn ∧ cost squareCost.fn jump.fn = 4 ∧
      ∀ f, Lipschitz squareCost.fn f → dot f (fun i => atZero.get i - atTwo.get i) ≤ 2 := by
  refine ⟨?_, by decide +kernel, fun f hf => ?_⟩
  · exact optimal_of_tight (u := fun i => (#v[0, -3, -4] : Row 3).get i) (v := fun j => (#v[0, 1, 4] : Row 3).get j)
      (planFaults_nil.1 (by decide +kernel)) (by unfold Dual; decide +kernel) (by unfold Tight; decide +kernel)
  · have h1 : f 0 - f 1 ≤ 1 := hf 0 1
    have h2 : f 1 - f 2 ≤ 1 := hf 1 2
    have e : dot f (fun i => atZero.get i - atTwo.get i) =
      f 0 * (1 - 0) + (f 1 * (0 - 0) + (f 2 * (0 - 1) + 0)) := rfl
    rw [e]; grind

/-! ### Balance -/

def driven : Table 3 3 := #v[#v[0, 2, 1], #v[1, 0, 2], #v[2, 1, 0]]
def third : Row 3 := #v[1/3, 1/3, 1/3]

/-- "A steady state is an equilibrium." False: this one keeps a current of 1/3 around the ring. -/
theorem steady_is_not_balanced : Stationary driven.fn third.get ∧ ¬ Balanced driven.fn third.get ∧
    current driven.fn third.get 0 1 = 1/3 ∧ dissipation driven.fn third.get = 2/3 := by decide +kernel

def square : Table 4 4 := #v[#v[0, 2, 0, 1], #v[1, 0, 1, 0], #v[0, 1, 0, 1], #v[1, 0, 1, 0]]

/-- "Testing triangles is enough." False: this square has no triangle, and no weight balances it. -/
theorem triangles_are_not_enough :
    (∀ a b c : Fin 4, ¬ IsCycle (Link square.fn) a [b, c]) ∧
      ∀ p : Vec 4, (∀ i, 0 < p i) → ¬ Balanced square.fn p :=
  ⟨by decide +kernel, fun p hp => no_balance_of_loop (a := 0) (l := [1, 2, 3]) (by unfold IsLoop; decide +kernel)
    (by decide +kernel) p hp⟩

/-- "Balance needs equal rates in both directions." False: all three edges are unequal here. -/
theorem unequal_rates_can_balance :
    let w : Table 3 3 := #v[#v[0, 2, 3], #v[1, 0, 3], #v[1, 2, 0]]
    (∀ i j, i ≠ j → w.fn i j ≠ w.fn j i) ∧ Balanced w.fn (#v[1, 2, 3] : Row 3).get := by decide +kernel

/-! ### Flows -/

/-- "The implicit scheme always ends at an equilibrium." False without a minimum: for the energy `-x` each step of size one
moves by one, forever. No orbit returns, yet none settles. -/
theorem descent_without_rest :
    Convex (fun x : Vec 1 => -x 0) (fun _ _ => -1) 0 ∧
      (∀ k : Nat, ProxStep (fun _ _ => (-1 : Rat)) 1 (fun _ : Fin 1 => (k : Rat)) fun _ => ((k + 1 : Nat) : Rat)) ∧
      Diverges fun k => ((k : Nat) : Rat) := by
  refine ⟨fun x y => ?_, fun k i => ?_, fun b => ?_⟩
  · have e : dot (fun _ : Fin 1 => (-1 : Rat)) (fun i => y i - x i) = -1 * (y 0 - x 0) + 0 := rfl
    simp only; rw [e]; grind
  · rw [Rat.natCast_add]
    have : ((1 : Nat) : Rat) = 1 := rfl
    rw [this]; grind
  · obtain ⟨T, hT⟩ := exists_nat_gt b
    exact ⟨T, fun t ht => lt_of_lt_of_le hT (natCast_le ht)⟩

/-- "The implicit scheme lowers the energy for every step size." False without convexity: for the energy `-x^2/2` and step
size 3, the step equation leads from 2 to -1, and the energy rises from -2 to -1/2. -/
theorem implicit_needs_convexity :
    let F : Vec 1 → Rat := fun x => -(x 0 * x 0) / 2
    let g : Vec 1 → Vec 1 := fun x i => -x i
    Convex F g (-1) ∧ ProxStep g 3 (fun _ => 2) (fun _ => -1) ∧ F (fun _ => 2) = -2 ∧ F (fun _ => -1) = -1/2 := by
  intro F g
  refine ⟨fun x y => ?_, fun i => by simp only [g]; decide +kernel, by decide +kernel, by decide +kernel⟩
  have e1 : dot (g x) (fun i => y i - x i) = -x 0 * (y 0 - x 0) + 0 := rfl
  have e2 : sq (fun i => y i - x i) = (y 0 - x 0) * (y 0 - x 0) + 0 := rfl
  rw [e1, e2]; simp only [F]; grind

/-- "At step size `2/L` the explicit scheme oscillates." Only along a direction whose curvature is `L`. Here `L = 2` is a
valid smoothness constant, the step is `2/L = 1`, and one step reaches the minimum. -/
theorem wall_needs_its_direction :
    let Q : Fin 1 → Fin 1 → Rat := fun _ _ => 1
    Smooth (quadratic Q fun _ => 0) (slope Q fun _ => 0) 2 ∧
      ∀ x i, euler (slope Q fun _ => 0) (2 / 2) x i = 0 := by
  intro Q
  have hact : ∀ (x : Vec 1), act Q x 0 = 1 * x 0 + 0 := fun _ => rfl
  refine ⟨quadratic_smooth (fun _ _ => rfl) (fun x => ?_) _, fun x i => ?_⟩
  · have e1 : dot x (act Q x) = x 0 * act Q x 0 + 0 := rfl
    have e2 : sq x = x 0 * x 0 + 0 := rfl
    rw [e1, e2, hact]
    have := sq_nonneg (x 0); grind
  · have : i = 0 := by omega
    subst this
    unfold euler slope; rw [hact]; grind

/-- The quarter turn of the plane. -/
def turn (x : Vec 2) : Vec 2 := fun i => if i = 0 then -x 1 else x 0

/-- "A field that never pushes two points together is a slope." False: the quarter turn is monotone, but it is not the slope
of any convex energy, because it does work around a square. -/
theorem monotone_is_not_gradient :
    (∀ x y : Vec 2, 0 ≤ dot (fun i => turn x i - turn y i) fun i => x i - y i) ∧
      ¬ ∃ F : Vec 2 → Rat, Convex F turn 0 := by
  constructor
  · intro x y
    have e : dot (fun i => turn x i - turn y i) (fun i => x i - y i) =
      (-x 1 - -y 1) * (x 0 - y 0) + ((x 0 - y 0) * (x 1 - y 1) + 0) := rfl
    rw [e]; grind
  · rintro ⟨F, hF⟩
    have h := slope_loop hF (#v[1, 0] : Row 2).get
      [(#v[0, 1] : Row 2).get, (#v[-1, 0] : Row 2).get, (#v[0, -1] : Row 2).get]
    exact absurd h (by decide +kernel)

/-- No sequence of minimizing steps, for any energy and any step sizes, follows the quarter turn. -/
theorem turn_is_not_a_flow (F : Vec 2 → Rat) (t : Nat → Rat) (ht : ∀ k, 0 < t k) (x : Nat → Vec 2)
    (hx : ∀ k, x (k + 1) = turn (x k)) (h0 : x 0 0 ≠ 0) : ¬ ∀ k, ProxMin F (t k) (x k) (x (k + 1)) := by
  intro h
  have h4 : x 4 = x 0 := by
    rw [hx 3, hx 2, hx 1, hx 0]
    funext i
    have : i = 0 ∨ i = 1 := by omega
    rcases this with rfl | rfl <;> simp [turn]
  have h1 := no_periodic_orbit ht h h4 0 (by omega)
  have h2 := no_periodic_orbit ht h h4 1 (by omega)
  rw [hx 1, hx 0] at h2
  rw [hx 0] at h1
  have e1 := congrFun h1 0
  have e2 := congrFun h2 0
  simp [turn] at e1 e2
  grind

/-! ### Precision and response -/

/-- "More dissipation gives a more precise clock." False: this count sees no current although the network dissipates 2/3. The
bound limits precision from above only. -/
theorem dissipation_does_not_buy_precision :
    let c : Table 3 3 := #v[#v[0, 1, 0], #v[-1, 0, -1], #v[0, 1, 0]]
    observed driven.fn third.get c.fn = 0 ∧ 0 < variance driven.fn third.get c.fn ∧
      dissipation driven.fn third.get = 2/3 := by decide +kernel

/-- "Relative uncertainty times dissipation is at least 2 for every random walk." False when time runs in steps: a walk that
goes forward with chance 9/10 and back with chance 1/10 has mean 4/5 and variance 9/25 per step, its entropy production per
step is `4/5 ln 9`, and the product is at most 9/5. The theorem counts jumps in continuous time. -/
theorem steps_beat_the_bound :
    let ahead : Rat := 9/10
    let back : Rat := 1/10
    let mean := ahead - back
    let spread := ahead * ((1 - mean) * (1 - mean)) + back * ((-1 - mean) * (-1 - mean))
    mean = 4/5 ∧ spread = 9/25 ∧ ∃ s, LogLe (ahead / back) s ∧ spread / (mean * mean) * (mean * s) = 9/5 := by
  refine ⟨by decide +kernel, by decide +kernel, 4, ?_, by decide +kernel⟩
  have h : LogLe 3 (3 - 1) := logLe_tangent (by decide)
  have h2 := h.mul h (by decide +kernel) (by decide +kernel)
  rwa [show (3 : Rat) * 3 = 9/10 / (1/10) by decide +kernel, show (3 : Rat) - 1 + (3 - 1) = 4 by decide +kernel] at h2

def driveAnswer : Table 3 3 := #v[#v[1, 0, 1/3], #v[0, 1, 2/3], #v[0, 0, 0]]

/-- "Broken balance shows as a broken symmetry of the response." False for two terminals: the driven ring seen from two of its
states is reciprocal. -/
theorem driven_but_reciprocal :
    IsAnswer (flux driven.fn third.get) (fun i => i = 0 ∨ i = 1) driveAnswer.fn ∧
    transport (flux driven.fn third.get) driveAnswer.fn 0 1 = -(7/9) ∧
    transport (flux driven.fn third.get) driveAnswer.fn 1 0 = -(7/9) ∧ ¬ Balanced driven.fn third.get := by
  refine ⟨fun b hb => ?_, by decide +kernel, by decide +kernel, by decide +kernel⟩
  have h : ∀ b : Fin 3, (b = 0 ∨ b = 1) → (∀ i : Fin 3, (i = 0 ∨ i = 1) → driveAnswer.fn b i = spike b i) ∧
    ∀ i : Fin 3, ¬ (i = 0 ∨ i = 1) → respond (flux driven.fn third.get) (driveAnswer.fn b) i = 0 := by decide +kernel
  exact ⟨(h b hb).1, (h b hb).2⟩

/-- The same ring with all states as terminals: the response is not symmetric. -/
theorem driven_not_reciprocal {X : Fin 3 → Vec 3} (hX : IsAnswer (flux driven.fn third.get) (fun _ => True) X) :
    transport (flux driven.fn third.get) X 0 1 = -(1/3) ∧ transport (flux driven.fn third.get) X 1 0 = -(2/3) := by
  rw [transport_all hX (by decide), transport_all hX (by decide)]; decide +kernel

end EqTransport.Examples
