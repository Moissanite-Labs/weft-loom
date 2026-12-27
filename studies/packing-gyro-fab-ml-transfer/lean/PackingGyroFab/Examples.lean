import PackingGyroFab.Checker
/-
Counterexamples: usual short statements that fail, each with exact numbers. The comment in front of a theorem
quotes the short statement. More of them stand beside the theory: `golden_never_best_for_known_count`,
`contacts_do_not_order_density`, `no_body_one_two_four`, `loss_is_not_enough`, `explicit_step_drifts`,
`equator_not_stable`, `convex_may_need_support`, `connected_but_unreachable` and `short_elbow_seen`.
-/
namespace PackingGyroFab.Examples

/-! ### Golden ratio -/

/-- "The golden angle spreads any fixed number of points best." False for four points: a quarter turn gives equal
distances, and the golden angle gives largest over smallest `φ + 1`. -/
theorem quarter_turn_beats_golden : Spread (1 / ((4 : Nat) : Rat)) 4 1 ∧ Spread turn 4 (golden + 1) :=
  ⟨equal_steps_even (by decide), golden_spread (n := 2) (by decide) (by decide)⟩

/-- "The golden angle keeps the ratio of distances at `φ`." False: eight points have ratio `φ`, nine have `φ + 1`. -/
theorem ratio_jumps_after_eight : Spread turn 8 golden ∧ Spread turn 9 (golden + 1) := one_past_fibonacci 2

/-- "A fraction near the golden angle works as well." False: with step `3/8`, the ninth point falls on the first. -/
theorem three_eighths_returns : IsGap ((3 : Nat) / (8 : Nat) : Rat) 9 0 0 := fraction_returns 3 8 (by decide) (by decide)

/-- "Every fraction misses `φ` by at least `1/(√5 q²)`." False for every second pair of Fibonacci numbers, and already
for `2/1`. The bound that holds for all fractions is `golden_floor`. -/
theorem below_root_five (k : Nat) : Quad.root * miss golden (fib (2 * k + 1)) (fib (2 * k)) < 1 ∧
    Quad.root * miss golden 2 1 < 1 := by
  refine ⟨?_, by decide +kernel⟩
  have h := small_pow_pos (2 * k)
  have h2 := Quad.mul_pos h h
  rw [fib_miss, alt_double, Lean.Grind.Ring.intCast_one]; grind

/-! ### Bearings -/

/-- "As many balls fit as their diameters go into the pitch circle." False: for pitch radius 5 and ball radius `18/5`,
four diameters are shorter than the circle, even with 3 in place of `π`. Only three balls fit. -/
theorem diameters_overcount : 4 * (2 * (18/5)) ≤ 3 * (2 * (5 : Rat)) ∧
    ∀ P : List (Rat × Rat), Clear 5 (18/5) P → P.length ≤ 3 :=
  ⟨by decide +kernel, ball_bound (t := 28/27) (M := 2) (by decide +kernel) (by decide +kernel) (by decide +kernel)
    (by decide +kernel) (by decide +kernel) (by decide +kernel)⟩

/-- "The cage turns with the mean of the two ring speeds." False: rings of radius 3 and 5 with speeds 5 and -3 have mean
speed 1 and a cage at rest. -/
theorem cage_is_not_the_mean : NoSlip (3 : Rat) 5 5 (-3) 0 (-15) ∧ (5 + -3 : Rat) / 2 = 1 := by
  refine ⟨⟨?_, ?_⟩, ?_⟩ <;> decide +kernel

/-! ### Rigid bodies -/

/-- What any loss of energy at constant momentum does, whatever its cause: the distance function of the first axis
grows, and that of the third axis falls. -/
theorem any_loss {b : Body Rat} {L L' : Vec3 Rat} (h1 : momentum L' = momentum L) (h2 : b.energy L' < b.energy L) :
    b.minor L < b.minor L' ∧ b.major L' < b.major L := by
  unfold Body.minor Body.major; rw [h1]; constructor <;> grind

/-- "Both extreme axes are stable for a real body." False with friction: three steps of positive length and friction take the
plate from a state near the first axis to one near the third. -/
theorem friction_leaves_first_axis : plate.Step (1/6) (40/27) ⟨6, 3, 2⟩ ⟨3, 6, -2⟩ ∧
    plate.Step (25/42) (8064/64153) ⟨3, 6, -2⟩ ⟨2, 6, -3⟩ ∧ plate.Step (9/82) (26240/20657) ⟨2, 6, -3⟩ ⟨2, 3, -6⟩ ∧
    plate.energy ⟨6, 3, 2⟩ - plate.energy ⟨2, 3, -6⟩ = 20/3 := by
  unfold Body.Step; decide +kernel

/-! ### Building and cutting -/

/-- "A convex solid can be built without support in some direction." False: the ball of radius 3 cannot, even when each layer
may reach out by a full cell on all sides. -/
theorem ball_three : Convex (Ball 3) ∧ ∀ d, ¬ Buildable (square 1) d (cellsOf (Ball 3)) :=
  ⟨ball_convex 3, ball_needs_support (by decide)⟩

/-- "A tool from outside reaches every void with an opening." False: a walk of face neighbours leads out of this bent
channel, and no straight line and no tool of any radius reaches its end. -/
theorem open_but_hidden : Walk (elbow 3 2) ⟨0, 0, 2⟩ ⟨3, 0, 0⟩ ∧ ¬ Seen (elbow 3 2) ⟨0, 0, 2⟩ ∧
    ∀ r, ¬ Machinable r (elbow 3 2) :=
  have h := connected_but_unreachable (l := 3) (h := 2) (by decide) (by decide)
  ⟨h.1 0, h.2⟩

/-- A block of two layers with a hole in the upper one. -/
def pot : Solid := fun c => (c.x.natAbs ≤ 1 ∧ c.y.natAbs ≤ 1 ∧ -1 ≤ c.z ∧ c.z ≤ 0) ∧ c ≠ ⟨0, 0, 0⟩

/-- A plate that closes it. -/
def lid : Solid := fun c => c.x.natAbs ≤ 1 ∧ c.y.natAbs ≤ 1 ∧ c.z = 1

/-- "Two solids that can be cut can be cut as one piece." False: the pot and its lid can, their union cannot. For building on
one plate the statement is true (`Built.union`). -/
theorem joined_parts : Machinable 0 pot ∧ Machinable 0 lid ∧ ∀ r, ¬ Machinable r (fun c => pot c ∨ lid c) := by
  refine ⟨fun c hc => ?_, fun c hc => ?_, enclosed_not_machinable (V := fun c => c = ⟨0, 0, 0⟩) (N := 0) (c := ⟨0, 0, 0⟩)
    ⟨?_, ?_⟩ ?_ rfl⟩
  · have key : c = ⟨0, 0, 0⟩ ∨ 1 < c.x ∨ c.x < -1 ∨ 1 < c.y ∨ c.y < -1 ∨ 0 < c.z ∨ c.z < -1 := by
      by_cases h : c = ⟨0, 0, 0⟩
      · exact Or.inl h
      · have : ¬ (c.x.natAbs ≤ 1 ∧ c.y.natAbs ≤ 1 ∧ -1 ≤ c.z ∧ c.z ≤ 0) := fun h' => hc ⟨h', h⟩
        omega
    rcases key with h | h | h | h | h | h | h
    · subst h
      refine ⟨.up, (ray_clears_iff _ _ _).mpr fun t ⟨h1, h2⟩ => ?_⟩
      dsimp only [Dir.cell, Dir.height, Dir.left, Dir.side] at h1 h2
      exact h2 (by ext <;> dsimp only <;> omega)
    · exact ⟨.east, cleared_above (fun b hb => by have := hb.1; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.west, cleared_above (fun b hb => by have := hb.1; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.north, cleared_above (fun b hb => by have := hb.1; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.south, cleared_above (fun b hb => by have := hb.1; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.up, cleared_above (fun b hb => by have := hb.1; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.down, cleared_above (fun b hb => by have := hb.1; dsimp only [Dir.height]; omega) 0⟩
  · have key : 1 < c.x ∨ c.x < -1 ∨ 1 < c.y ∨ c.y < -1 ∨ 1 < c.z ∨ c.z < 1 := by dsimp only [lid] at hc; omega
    rcases key with h | h | h | h | h | h
    · exact ⟨.east, cleared_above (fun b hb => by dsimp only [lid] at hb; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.west, cleared_above (fun b hb => by dsimp only [lid] at hb; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.north, cleared_above (fun b hb => by dsimp only [lid] at hb; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.south, cleared_above (fun b hb => by dsimp only [lid] at hb; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.up, cleared_above (fun b hb => by dsimp only [lid] at hb; dsimp only [Dir.height]; omega) 0⟩
    · exact ⟨.down, cleared_above (fun b hb => by dsimp only [lid] at hb; dsimp only [Dir.height]; omega) 0⟩
  · rintro c rfl (h | h)
    · exact h.2 rfl
    · exact absurd h.2.2 (by decide)
  · rintro c b rfl ht hb
    dsimp only [Touch] at ht
    dsimp only [pot, lid]
    by_cases h : b.z = 1
    · right; omega
    · left; exact ⟨by omega, hb⟩
  · rintro c rfl; decide

end PackingGyroFab.Examples
