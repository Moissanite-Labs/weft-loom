import PackingGyroFab.Sight
/-
Cutting material away with a tool that comes from outside. A tool is a set of cells around a centre. What it can
clear is the union of all its positions that avoid the solid.
-/
namespace PackingGyroFab

/-- The cell `c` moved by the offset `u`. -/
def Cell.shift (c u : Cell) : Cell := ⟨c.x + u.x, c.y + u.y, c.z + u.z⟩

/-- With its centre at `a` the tool `T` avoids the solid `S`. -/
def Fits (T S : Solid) (a : Cell) : Prop := ∀ u, T u → ¬ S (a.shift u)

/-- The tool `T` can clear the cell `c`: some position covers `c` and avoids `S`. -/
def Cleared (T S : Solid) (c : Cell) : Prop := ∃ a u, T u ∧ c = a.shift u ∧ Fits T S a

/-! ## What holds for every tool -/

theorem cleared_outside {T S : Solid} {c : Cell} (h : Cleared T S c) : ¬ S c := by
  obtain ⟨a, u, h1, rfl, h2⟩ := h; exact h2 u h1

/-- Around a larger solid the tool clears less. -/
theorem cleared_anti {T S S' : Solid} (h : ∀ c, S c → S' c) {c : Cell} (hc : Cleared T S' c) : Cleared T S c := by
  obtain ⟨a, u, h1, h2, h3⟩ := hc; exact ⟨a, u, h1, h2, fun v hv hS => h3 v hv (h _ hS)⟩

/-- What the tool leaves behind: the solid and the cells it cannot clear. -/
def leftover (T S : Solid) : Solid := fun c => ¬ Cleared T S c

/-- A second pass with the same tool changes nothing. -/
theorem second_pass (T S : Solid) (c : Cell) : Cleared T (leftover T S) c ↔ Cleared T S c := by
  constructor
  · exact cleared_anti fun b hb hc => cleared_outside hc hb
  · rintro ⟨a, u, h1, h2, h3⟩
    exact ⟨a, u, h1, h2, fun v hv hl => hl ⟨a, v, hv, rfl, h3⟩⟩

/-- The tool can produce `S` exactly iff the outside of `S` is a union of positions of the tool. -/
theorem machinable_iff_union (T S : Solid) :
    (∀ c, ¬ S c → Cleared T S c) ↔ ∃ A : Solid, ∀ c, ¬ S c ↔ ∃ a u, A a ∧ T u ∧ c = a.shift u := by
  constructor
  · intro h
    refine ⟨Fits T S, fun c => ⟨fun hc => ?_, ?_⟩⟩
    · obtain ⟨a, u, h1, h2, h3⟩ := h c hc; exact ⟨a, u, h3, h1, h2⟩
    · rintro ⟨a, u, h1, h2, rfl⟩; exact h1 u h2
  · rintro ⟨A, h⟩ c hc
    obtain ⟨a, u, h1, h2, h3⟩ := (h c).mp hc
    exact ⟨a, u, h2, h3, fun v hv => (h _).mpr ⟨a, v, h1, hv, rfl⟩⟩

/-! ## Round tools along the axes -/

/-- An endless round tool with radius `r` that enters against the direction `d`. -/
def drill (d : Dir) (r : Nat) : Solid := fun u => 0 ≤ d.height u ∧ disc r (d.left u) (d.side u)

instance (d : Dir) (r : Nat) (u : Cell) : Decidable (drill d r u) := inferInstanceAs (Decidable (_ ∧ _))

/-- Every cell outside `S` is cleared by a round tool with radius `r` along one of the six directions. -/
def Machinable (r : Nat) (S : Solid) : Prop := ∀ c, ¬ S c → ∃ d, Cleared (drill d r) S c

theorem height_shift (d : Dir) (a u : Cell) : d.height (a.shift u) = d.height a + d.height u := by
  cases d <;> dsimp only [Dir.height, Cell.shift] <;> omega
theorem left_shift (d : Dir) (a u : Cell) : d.left (a.shift u) = d.left a + d.left u := by cases d <;> rfl
theorem side_shift (d : Dir) (a u : Cell) : d.side (a.shift u) = d.side a + d.side u := by cases d <;> rfl

theorem shift_cell (d : Dir) (a : Cell) (h x y : Int) :
    a.shift (d.cell h x y) = d.cell (d.height a + h) (d.left a + x) (d.side a + y) := by
  apply d.ext_dir
  · rw [height_shift, d.height_cell, d.height_cell]
  · rw [left_shift, d.left_cell, d.left_cell]
  · rw [side_shift, d.side_cell, d.side_cell]

/-- The round tool in coordinates: `c` is cleared along `d` iff a centre across `d` lies within `r` of `c` and
farther than `r` from every cell of `S` that is at least as high as `c`. -/
theorem drill_clears_iff (d : Dir) (r : Nat) (S : Solid) (c : Cell) : Cleared (drill d r) S c ↔
    ∃ x y : Int, disc r (d.left c - x) (d.side c - y) ∧
      ∀ b, S b → d.height c ≤ d.height b → ¬ disc r (d.left b - x) (d.side b - y) := by
  constructor
  · rintro ⟨a, u, ⟨h1, h2⟩, rfl, h3⟩
    refine ⟨d.left a, d.side a, ?_, fun b hb hh hd => h3 (d.cell (d.height b - d.height a) (d.left b - d.left a)
      (d.side b - d.side a)) ?_ ?_⟩
    · rw [left_shift, side_shift]
      rwa [show d.left a + d.left u - d.left a = d.left u by omega,
        show d.side a + d.side u - d.side a = d.side u by omega]
    · rw [height_shift] at hh
      unfold drill; rw [d.height_cell, d.left_cell, d.side_cell]; exact ⟨by omega, hd⟩
    · rw [shift_cell, show d.height a + (d.height b - d.height a) = d.height b by omega,
        show d.left a + (d.left b - d.left a) = d.left b by omega,
        show d.side a + (d.side b - d.side a) = d.side b by omega, d.cell_eq]; exact hb
  · rintro ⟨x, y, h1, h2⟩
    refine ⟨d.cell (d.height c) x y, d.cell 0 (d.left c - x) (d.side c - y), ?_, ?_, fun u ⟨h3, h4⟩ hS => ?_⟩
    · unfold drill; rw [d.height_cell, d.left_cell, d.side_cell]; exact ⟨by omega, h1⟩
    · rw [shift_cell, d.height_cell, d.left_cell, d.side_cell, show d.height c + 0 = d.height c by omega,
        show x + (d.left c - x) = d.left c by omega, show y + (d.side c - y) = d.side c by omega, d.cell_eq]
    · refine h2 _ hS (by rw [height_shift, d.height_cell]; omega) ?_
      rw [left_shift, side_shift, d.left_cell, d.side_cell]
      rwa [show x + d.left u - x = d.left u by omega, show y + d.side u - y = d.side u by omega]

theorem disc_zero {a b : Int} : disc 0 a b ↔ a = 0 ∧ b = 0 := by
  constructor
  · intro h; have := disc_left h; have := disc_left (disc_swap h); omega
  · rintro ⟨rfl, rfl⟩; decide

/-- A tool without width: `c` is cleared along `d` iff the whole ray above it is free. -/
theorem ray_clears_iff (d : Dir) (S : Solid) (c : Cell) : Cleared (drill d 0) S c ↔
    ∀ t : Nat, ¬ S (d.cell (d.height c + t) (d.left c) (d.side c)) := by
  rw [drill_clears_iff]
  constructor
  · rintro ⟨x, y, h1, h2⟩ t hS
    refine h2 _ hS (by rw [d.height_cell]; omega) ?_
    rwa [d.left_cell, d.side_cell]
  · intro h
    refine ⟨d.left c, d.side c, disc_zero.mpr (by omega), fun b hb hh hd => ?_⟩
    have h1 := disc_zero.mp hd
    apply h (d.height b - d.height c).toNat
    rw [show d.height c + ((d.height b - d.height c).toNat : Int) = d.height b by omega,
      show d.left c = d.left b by omega, show d.side c = d.side b by omega, d.cell_eq]
    exact hb

/-- The unit vector along `d`. -/
def Dir.arrow : Dir → Point
  | east => ⟨1, 0, 0⟩
  | west => ⟨-1, 0, 0⟩
  | north => ⟨0, 1, 0⟩
  | south => ⟨0, -1, 0⟩
  | up => ⟨0, 0, 1⟩
  | down => ⟨0, 0, -1⟩

/-- Whatever a tool clears along an axis is seen from far away. -/
theorem cleared_seen {d : Dir} {r : Nat} {S : Solid} {c : Cell} (h : Cleared (drill d r) S c) : Seen S c := by
  obtain ⟨x, y, h1, h2⟩ := (drill_clears_iff d r S c).mp h
  -- the ray from the middle of the cell
  have near : ∀ {n k : Int}, (n : Rat) ≤ k + 1 / 2 → (k : Rat) + 1 / 2 ≤ n + 1 → n = k := by
    intro n k h1 h2
    have h3 : (n : Rat) < ((k + 1 : Int) : Rat) := by rw [cast_succ]; grind
    have h4 : (k : Rat) < ((n + 1 : Int) : Rat) := by rw [cast_succ]; grind
    have := cast_lt h3; have := cast_lt h4; omega
  have far : ∀ {n k : Int} {t : Rat}, 0 ≤ t → (k : Rat) + 1 / 2 + t ≤ n + 1 → k ≤ n := by
    intro n k t h0 h1
    have h2 : (k : Rat) < ((n + 1 : Int) : Rat) := by rw [cast_succ]; grind
    have := cast_lt h2; omega
  have far' : ∀ {n k : Int} {t : Rat}, 0 ≤ t → (n : Rat) ≤ k + 1 / 2 - t → n ≤ k := by
    intro n k t h0 h1
    have h2 : (n : Rat) < ((k + 1 : Int) : Rat) := by rw [cast_succ]; grind
    have := cast_lt h2; omega
  have mid : ∀ k : Int, (k : Rat) ≤ k + 1 / 2 ∧ (k : Rat) + 1 / 2 ≤ k + 1 := fun k => by grind
  refine ⟨⟨c.x + 1 / 2, c.y + 1 / 2, c.z + 1 / 2⟩, d.arrow, by cases d <;> decide +kernel, ⟨mid _, mid _, mid _⟩,
    fun t ht b hb hS => ?_⟩
  have h3 : d.height c ≤ d.height b ∧ d.left b = d.left c ∧ d.side b = d.side c := by
    obtain ⟨⟨a1, a2⟩, ⟨b1, b2⟩, c1, c2⟩ := hb
    cases d <;> dsimp only [ray, Dir.arrow] at a1 a2 b1 b2 c1 c2 <;> dsimp only [Dir.height, Dir.left, Dir.side]
    · exact ⟨far ht (by grind), near (by grind) (by grind), near (by grind) (by grind)⟩
    · have := far' (n := b.x) (k := c.x) ht (by grind)
      exact ⟨by omega, near (by grind) (by grind), near (by grind) (by grind)⟩
    · exact ⟨far ht (by grind), near (by grind) (by grind), near (by grind) (by grind)⟩
    · have := far' (n := b.y) (k := c.y) ht (by grind)
      exact ⟨by omega, near (by grind) (by grind), near (by grind) (by grind)⟩
    · exact ⟨far ht (by grind), near (by grind) (by grind), near (by grind) (by grind)⟩
    · have := far' (n := b.z) (k := c.z) ht (by grind)
      exact ⟨by omega, near (by grind) (by grind), near (by grind) (by grind)⟩
  exact h2 b hS h3.1 (by rw [h3.2.1, h3.2.2]; exact h1)

theorem machinable_seen {r : Nat} {S : Solid} (h : Machinable r S) {c : Cell} (hc : ¬ S c) : Seen S c := by
  obtain ⟨d, hd⟩ := h c hc; exact cleared_seen hd

/-- A solid around an enclosed void cannot be cut from outside, with any tool from any side. -/
theorem enclosed_not_machinable {S V : Solid} (h : Enclosed S V) {N : Nat} (hN : Within N V) {c : Cell} (hc : V c)
    (r : Nat) : ¬ Machinable r S := fun hm => enclosed_unseen h hN hc (machinable_seen hm (h.empty c hc))

/-! ## Two ways to be cleared by every round tool -/

/-- Nothing of the solid is as high as `c`. -/
theorem cleared_above {d : Dir} {S : Solid} {c : Cell} (h : ∀ b, S b → d.height b < d.height c) (r : Nat) :
    Cleared (drill d r) S c :=
  (drill_clears_iff d r S c).mpr ⟨d.left c, d.side c,
    by rw [show d.left c - d.left c = 0 by omega, show d.side c - d.side c = 0 by omega]; unfold disc
       have := int_sq_nonneg r; omega,
    fun b hb hh => absurd (h b hb) (by omega)⟩

theorem disc_far {r : Nat} {a b : Int} (h : r < a.natAbs) : ¬ disc r a b := fun hd => by
  have := disc_left hd; omega

/-- From the height of `c` upwards the solid is only a pin on the axis, and `c` is not on it: the tool passes beside. -/
theorem cleared_beside {d : Dir} {S : Solid} {c : Cell}
    (h : ∀ b, S b → d.height c ≤ d.height b → d.left b = 0 ∧ d.side b = 0) (hc : d.left c ≠ 0 ∨ d.side c ≠ 0)
    (r : Nat) : Cleared (drill d r) S c := by
  have hr : disc r r 0 ∧ disc r (-r) 0 := by unfold disc; constructor <;> grind
  refine (drill_clears_iff d r S c).mpr ?_
  rcases hc with hc | hc
  · refine ⟨if 0 < d.left c then d.left c + r else d.left c - r, d.side c, ?_, fun b hb hh => ?_⟩
    · split
      · rw [show d.left c - (d.left c + r) = -(r : Int) by omega, show d.side c - d.side c = 0 by omega]; exact hr.2
      · rw [show d.left c - (d.left c - r) = (r : Int) by omega, show d.side c - d.side c = 0 by omega]; exact hr.1
    · have := h b hb hh
      split <;> exact disc_far (by omega)
  · refine ⟨d.left c, if 0 < d.side c then d.side c + r else d.side c - r, ?_, fun b hb hh hd => ?_⟩
    · split
      · rw [show d.side c - (d.side c + r) = -(r : Int) by omega, show d.left c - d.left c = 0 by omega]
        exact disc_swap hr.2
      · rw [show d.side c - (d.side c - r) = (r : Int) by omega, show d.left c - d.left c = 0 by omega]
        exact disc_swap hr.1
    · have := h b hb hh
      split at hd <;> exact disc_far (by omega) (disc_swap hd)

end PackingGyroFab
