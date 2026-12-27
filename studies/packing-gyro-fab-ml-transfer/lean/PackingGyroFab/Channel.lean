import PackingGyroFab.Tool
/-
A blind channel with one bend. Its end is connected to the outside, a broken line with a single corner reaches it,
and yet no straight line does, in any rational direction.
-/
namespace PackingGyroFab

/-- The channel: `l` cells along `x` from the opening, then up to height `h` at the closed end. -/
def Passage (l h : Nat) : Solid := fun c => c.y = 0 ∧ ((c.z = 0 ∧ 0 ≤ c.x ∧ c.x < l) ∨ (c.x = 0 ∧ 0 ≤ c.z ∧ c.z ≤ h))

/-- The block around the channel. The channel opens on the face `x = l`. -/
def elbow (l h : Nat) : Solid := fun c =>
  ((-1 ≤ c.x ∧ c.x < l) ∧ (-1 ≤ c.y ∧ c.y ≤ 1) ∧ (-1 ≤ c.z ∧ c.z ≤ h + 1)) ∧ ¬ Passage l h c

/-- Between whole numbers `a < b` every fraction lies in a unit interval that starts at one of `a, ..., b - 1`. -/
theorem slot {a b : Int} {r : Rat} (h : a < b) (h1 : (a : Rat) ≤ r) (h2 : r ≤ b) :
    ∃ i : Int, a ≤ i ∧ i < b ∧ (i : Rat) ≤ r ∧ r ≤ i + 1 := by
  have h3 : a ≤ r.floor := Rat.le_floor_iff.mpr h1
  have h4 := Rat.floor_le r
  have h5 := Rat.lt_floor_add_one r
  rw [cast_succ] at h5
  rcases Int.lt_or_le r.floor b with h6 | h6
  · exact ⟨r.floor, h3, h6, h4, Rat.le_of_lt h5⟩
  · have h7 : (b : Rat) ≤ r := Rat.le_floor_iff.mp h6
    have h8 : ((b - 1 : Int) : Rat) = b - 1 := by rw [Rat.intCast_sub]; rfl
    exact ⟨b - 1, by omega, by omega, by rw [h8]; grind, by rw [h8]; grind⟩

/-- Two numbers between `a` and `b` have everything between them there as well. -/
theorem part_in {a b u v t T : Rat} (h0 : 0 ≤ t) (h1 : t ≤ T) (hu : a ≤ u ∧ u ≤ b)
    (hv : a ≤ u + T * v ∧ u + T * v ≤ b) : a ≤ u + t * v ∧ u + t * v ≤ b := by
  rcases Std.le_total (a := 0) (b := v) with h | h
  · have h2 := Rat.mul_nonneg h0 h
    have h3 := Rat.mul_nonneg (a := T - t) (by grind) h
    grind
  · have h2 := Rat.mul_nonneg (b := -v) h0 (by grind)
    have h3 := Rat.mul_nonneg (a := T - t) (b := -v) (by grind) (by grind)
    grind

/-- No straight line of any rational direction leads from the end of the channel to the outside. -/
theorem elbow_unseen {l h : Nat} (hl : 3 ≤ l) (hh : 2 ≤ h) : ¬ Seen (elbow l h) ⟨0, 0, h⟩ := by
  rintro ⟨p, e, he, hp, hf⟩
  obtain ⟨t0, h0, h1⟩ := ray_far (p := p) he (l + h + 2)
  obtain ⟨w, hw⟩ := holds_exists (ray p e t0)
  have hfar := h1 w hw
  -- the line leaves the channel through its opening
  obtain ⟨s, hs0, hs1, v, b, hv, hb, hv', hb'⟩ := line_leaves (Passage l h) _ p (ray p e t0) (Nat.le_refl _)
    ⟨0, 0, h⟩ w (by dsimp only [Passage]; omega) hp (by dsimp only [Passage]; omega) hw
  rw [between_ray] at hv' hb'
  have hT := Rat.mul_nonneg hs0 h0
  generalize s * t0 = T at hv' hb' hT
  have hbS := hf T hT b hb'
  have hc := holds_close hv' hb'
  have hx : b.x = l ∧ v.x + 1 = l ∧ v.z = 0 ∧ v.y = 0 := by
    dsimp only [elbow, Passage] at *; omega
  clear hw hfar h1 h0 hs0 hs1 hbS hc hv hb he w
  -- all coordinates at the start and at the opening
  obtain ⟨⟨p1, p2⟩, ⟨p3, p4⟩, p5, p6⟩ := hp
  obtain ⟨⟨_, q2⟩, ⟨q3, q4⟩, q5, q6⟩ := hv'
  obtain ⟨⟨q1, _⟩, _, _⟩ := hb'
  have cast1 : ((v.x : Int) : Rat) + 1 = l := by rw [← cast_succ, hx.2.1, Rat.intCast_natCast]
  rw [cast1] at q2
  rw [hx.1, Rat.intCast_natCast] at q1
  rw [hx.2.2.1] at q5 q6
  rw [hx.2.2.2] at q3 q4
  dsimp only [ray] at q1 q2 q3 q4 q5 q6 p1 p2 p3 p4 p5 p6
  rw [Rat.intCast_natCast] at p5 p6
  have l3 : (3 : Rat) ≤ l := by exact_mod_cast hl
  have h2 : (2 : Rat) ≤ h := by exact_mod_cast hh
  have z0 : ((0 : Int) : Rat) = 0 := rfl
  rw [z0] at p1 p2 p3 p4 q3 q4 q5 q6
  have hxT : p.x + T * e.x = l := Rat.le_antisymm q2 q1
  have ex : 0 < e.x := by
    rcases lt_or_le 0 e.x with h | h
    · exact h
    · have := Rat.mul_nonneg hT (b := -e.x) (by grind); grind
  have ez : 0 < -e.z := by
    rcases lt_or_le 0 (-e.z) with h | h
    · exact h
    · have := Rat.mul_nonneg hT (b := e.z) (by grind); grind
  -- a point of the line inside the block lies in the channel
  have inside : ∀ t, 0 ≤ t → t ≤ T → ∀ i j k : Int, (Cell.mk i j k).Holds (ray p e t) →
      -1 ≤ i → i < l → -1 ≤ j → j ≤ 1 → -1 ≤ k → k ≤ h + 1 → Passage l h ⟨i, j, k⟩ := by
    intro t k0 k1 i j k k2 k3 k4 k5 k6 k7 k8
    have := hf t k0 _ k2
    unfold elbow at this
    exact Classical.byContradiction fun k9 => this ⟨⟨⟨k3, k4⟩, ⟨k5, k6⟩, k7, k8⟩, k9⟩
  have ys : ∀ t, 0 ≤ t → t ≤ T → 0 ≤ p.y + t * e.y ∧ p.y + t * e.y ≤ 0 + 1 := fun t k0 k1 =>
    part_in k0 k1 ⟨p3, p4⟩ ⟨q3, q4⟩
  have xs : ∀ t, 0 ≤ t → t ≤ T → 0 ≤ p.x + t * e.x ∧ p.x + t * e.x ≤ l := fun t k0 k1 =>
    part_in k0 k1 ⟨p1, by grind⟩ ⟨by grind, q2⟩
  have zs : ∀ t, 0 ≤ t → t ≤ T → 0 ≤ p.z + t * e.z ∧ p.z + t * e.z ≤ h + 1 := fun t k0 k1 =>
    part_in k0 k1 ⟨by grind, p6⟩ ⟨q5, by grind⟩
  have c1 : ((1 : Int) : Rat) = 1 := rfl
  -- where the line passes the plane `z = 1` it is still in the upright part
  have first : ∃ t, 0 ≤ t ∧ t * -e.z = p.z - 1 ∧ p.x + t * e.x ≤ 1 := by
    have k0 : 0 ≤ (p.z - 1) / -e.z := (le_div_iff ez).mpr (by grind)
    have k1 : (p.z - 1) / -e.z ≤ T := (div_le_iff ez).mpr (by grind)
    have k2 : (p.z - 1) / -e.z * -e.z = p.z - 1 := by grind
    generalize (p.z - 1) / -e.z = t at k0 k1 k2
    refine ⟨t, k0, k2, ?_⟩
    obtain ⟨i, i1, i2, i3, i4⟩ := slot (a := 0) (b := l) (by omega) (xs t k0 k1).1
      (by rw [Rat.intCast_natCast]; exact (xs t k0 k1).2)
    have k3 := inside t k0 k1 i 0 1 ⟨⟨i3, i4⟩, ys t k0 k1, by rw [c1]; dsimp only [ray]; grind,
      by rw [c1]; dsimp only [ray]; grind⟩ (by omega) i2 (by omega) (by omega) (by omega) (by omega)
    have k4 : i = 0 := by dsimp only [Passage] at k3; omega
    rw [k4, z0] at i4; grind
  -- where it passes the plane `x = 1` it is already in the level part
  have second : ∃ t, t ≤ T ∧ p.x + t * e.x = 1 ∧ p.z + t * e.z ≤ 1 := by
    have k0 : 0 ≤ (1 - p.x) / e.x := (le_div_iff ex).mpr (by grind)
    have k1 : (1 - p.x) / e.x ≤ T := (div_le_iff ex).mpr (by grind)
    have k2 : (1 - p.x) / e.x * e.x = 1 - p.x := by grind
    generalize (1 - p.x) / e.x = t at k0 k1 k2
    refine ⟨t, k1, by grind, ?_⟩
    obtain ⟨k, i1, i2, i3, i4⟩ := slot (a := 0) (b := h + 1) (r := p.z + t * e.z) (by omega) (zs t k0 k1).1
      (by rw [cast_succ, Rat.intCast_natCast]; exact (zs t k0 k1).2)
    have k3 := inside t k0 k1 1 0 k ⟨⟨by rw [c1]; dsimp only [ray]; grind, by rw [c1]; dsimp only [ray]; grind⟩,
      ys t k0 k1, i3, i4⟩ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have k4 : k = 0 := by dsimp only [Passage] at k3; omega
    rw [k4, z0] at i4; grind
  -- the first part says the line is steep, the second that it is flat
  obtain ⟨t, a0, a1, a2⟩ := first
  obtain ⟨u, b0, b1, b2⟩ := second
  have steep : e.x ≤ -e.z := by
    rcases lt_or_le (-e.z) e.x with k | k
    · have k1 : 0 < t := by
        rcases lt_or_le 0 t with k1 | k1
        · exact k1
        · have : t = 0 := Rat.le_antisymm k1 a0
          rw [this] at a1; grind
      have := Rat.mul_pos k1 (b := e.x - -e.z) (by grind); grind
    · exact k
  have := Rat.mul_nonneg (a := T - u) (b := -e.z - e.x) (by grind) (by grind)
  grind

/-- A walk through faces from one free cell to the next. -/
inductive Walk (S : Solid) : Cell → Cell → Prop where
  | stay (c : Cell) (h : ¬ S c) : Walk S c c
  | step {a b c : Cell} (h : ¬ S a) (h1 : Touch a b) (h2 : Walk S b c) : Walk S a c

theorem Walk.trans {S : Solid} {a b c : Cell} (h1 : Walk S a b) (h2 : Walk S b c) : Walk S a c := by
  induction h1 with
  | stay => exact h2
  | step h h' _ ih => exact .step h h' (ih h2)

/-- The end of the channel is connected to the outside, as far away as one likes. -/
theorem elbow_connected (l h : Nat) : ∀ n : Nat, Walk (elbow l h) ⟨0, 0, h⟩ ⟨l + n, 0, 0⟩ := by
  have down : ∀ k : Nat, k ≤ h → Walk (elbow l h) ⟨0, 0, k⟩ ⟨0, 0, 0⟩ := by
    intro k
    induction k with
    | zero => intro _; exact .stay _ (by dsimp only [elbow, Passage]; omega)
    | succ k ih =>
      intro hk
      exact .step (by dsimp only [elbow, Passage]; omega) (by dsimp only [Touch]; omega) (ih (by omega))
  have across : ∀ k : Nat, Walk (elbow l h) ⟨0, 0, 0⟩ ⟨k, 0, 0⟩ := by
    intro k
    induction k with
    | zero => exact .stay _ (by dsimp only [elbow, Passage]; omega)
    | succ k ih =>
      exact ih.trans (.step (b := ⟨k + 1, 0, 0⟩) (by dsimp only [elbow, Passage]; omega)
        (by dsimp only [Touch]; omega) (.stay _ (by dsimp only [elbow, Passage]; omega)))
  intro n
  have := (down h (Nat.le_refl h)).trans (across (l + n))
  rwa [Int.natCast_add] at this

/-- One corner is enough: a broken line of two segments joins the end of the channel to a point outside. -/
theorem elbow_two_segments (l h : Nat) : Route (elbow l h) ⟨1 / 2, 1 / 2, h + 1 / 2⟩
    [⟨1 / 2, 1 / 2, 1 / 2⟩, ⟨l + 1 / 2, 1 / 2, 1 / 2⟩] := by
  have near : ∀ {n k : Int}, (n : Rat) ≤ k + 1 / 2 → (k : Rat) + 1 / 2 ≤ n + 1 → n = k := by
    intro n k h1 h2
    have h3 : (n : Rat) < ((k + 1 : Int) : Rat) := by rw [cast_succ]; grind
    have h4 : (k : Rat) < ((n + 1 : Int) : Rat) := by rw [cast_succ]; grind
    have := cast_lt h3; have := cast_lt h4; omega
  have zero : ∀ {n : Int}, (n : Rat) ≤ 1 / 2 → (1 / 2 : Rat) ≤ n + 1 → n = 0 := fun h1 h2 =>
    near (k := 0) (by rw [show ((0 : Int) : Rat) = 0 from rfl]; grind)
      (by rw [show ((0 : Int) : Rat) = 0 from rfl]; grind)
  have range : ∀ {n : Int} {k : Nat} {u : Rat}, 0 ≤ u → u ≤ k → (n : Rat) ≤ 1 / 2 + u → (1 / 2 : Rat) + u ≤ n + 1 →
      0 ≤ n ∧ n ≤ k := by
    intro n k u h0 h1 h2 h3
    have h4 : ((0 : Int) : Rat) < ((n + 1 : Int) : Rat) := by rw [cast_succ]; show (0 : Rat) < _; grind
    have h5 : (n : Rat) < (((k : Int) + 1 : Int) : Rat) := by rw [cast_succ, Rat.intCast_natCast]; grind
    have := cast_lt h4; have := cast_lt h5; omega
  have hl := Quad.natCast_nonneg l
  have hh := Quad.natCast_nonneg h
  refine ⟨fun t h0 h1 c hc hS => ?_, fun t h0 h1 c hc hS => ?_, trivial⟩
  · obtain ⟨⟨a1, a2⟩, ⟨a3, a4⟩, a5, a6⟩ := hc
    dsimp only [between] at a1 a2 a3 a4 a5 a6
    have k1 := zero (n := c.x) (by grind) (by grind)
    have k2 := zero (n := c.y) (by grind) (by grind)
    have k3 := range (n := c.z) (k := h) (u := (1 - t) * h) (Rat.mul_nonneg (by grind) hh)
      (by have := Rat.mul_nonneg h0 hh; grind) (by grind) (by grind)
    dsimp only [elbow, Passage] at hS; omega
  · obtain ⟨⟨a1, a2⟩, ⟨a3, a4⟩, a5, a6⟩ := hc
    dsimp only [between] at a1 a2 a3 a4 a5 a6
    have k1 := range (n := c.x) (k := l) (u := t * l) (Rat.mul_nonneg h0 hl)
      (by have := Rat.mul_nonneg (a := 1 - t) (by grind) hl; grind) (by grind) (by grind)
    have k2 := zero (n := c.y) (by grind) (by grind)
    have k3 := zero (n := c.z) (by grind) (by grind)
    dsimp only [elbow, Passage] at hS; omega

/-- "Cutting from many sides reaches every void that is connected to the outside" is false: here the void is
connected, one bent path reaches it, and no straight tool of any radius does. -/
theorem connected_but_unreachable {l h : Nat} (hl : 3 ≤ l) (hh : 2 ≤ h) :
    (∀ n : Nat, Walk (elbow l h) ⟨0, 0, h⟩ ⟨l + n, 0, 0⟩) ∧ ¬ Seen (elbow l h) ⟨0, 0, h⟩ ∧
      ∀ r, ¬ Machinable r (elbow l h) :=
  ⟨elbow_connected l h, elbow_unseen hl hh, fun _ hm => elbow_unseen hl hh
    (machinable_seen hm (by dsimp only [elbow, Passage]; omega))⟩

/-- The lengths matter: with two level cells and one cell up, a straight line reaches the end of the channel. -/
theorem short_elbow_seen : Seen (elbow 2 1) ⟨0, 0, 1⟩ := by
  refine ⟨⟨1 / 2, 1 / 2, 13 / 10⟩, ⟨1, 0, -4 / 5⟩, Or.inl (by decide +kernel), by unfold Cell.Holds; decide +kernel, ?_⟩
  rintro t h0 ⟨x, y, z⟩ ⟨⟨a1, a2⟩, ⟨a3, a4⟩, a5, a6⟩ hS
  dsimp only [ray] at a1 a2 a3 a4 a5 a6
  have lift : ∀ {n k : Int}, (n : Rat) < ((k + 1 : Int) : Rat) → n ≤ k := fun h => by have := cast_lt h; omega
  have hy : y = 0 := by
    have h1 : y ≤ 0 := lift (by show (y : Rat) < 1; grind)
    have h2 : 0 ≤ y := lift (by rw [cast_succ]; show (0 : Rat) < _; grind)
    omega
  have hx : 0 ≤ x := lift (by rw [cast_succ]; show (0 : Rat) < _; grind)
  dsimp only [elbow, Passage] at hS
  have hx2 : x = 0 ∨ x = 1 := by omega
  rcases hx2 with rfl | rfl
  · rw [show ((0 : Int) : Rat) = 0 from rfl] at a1 a2
    have h1 : z ≤ 1 := lift (by show (z : Rat) < 2; grind)
    have h2 : 0 ≤ z := lift (by rw [cast_succ]; show (0 : Rat) < _; grind)
    omega
  · rw [show ((1 : Int) : Rat) = 1 from rfl] at a1 a2
    have h1 : z ≤ 0 := lift (by show (z : Rat) < 1; grind)
    have h2 : 0 ≤ z := lift (by rw [cast_succ]; show (0 : Rat) < _; grind)
    omega

end PackingGyroFab
