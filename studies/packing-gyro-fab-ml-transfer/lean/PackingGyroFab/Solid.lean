import PackingGyroFab.Basic
/-
Solids made of unit cubes on the integer grid, and building them layer by layer without support material.
-/
namespace PackingGyroFab

/-- The unit cube between `(x, y, z)` and `(x + 1, y + 1, z + 1)`. -/
@[ext] structure Cell where
  x : Int
  y : Int
  z : Int
  deriving DecidableEq, Repr

/-- A set of cells. -/
abbrev Solid := Cell → Prop

/-- The six directions along the axes. -/
inductive Dir where
  | east | west | north | south | up | down
  deriving DecidableEq, Repr

namespace Dir

def all : List Dir := [east, west, north, south, up, down]

theorem mem_all (d : Dir) : d ∈ all := by cases d <;> decide

/-- Height of a cell when `d` points upwards. -/
def height : Dir → Cell → Int
  | east, c => c.x
  | west, c => -c.x
  | north, c => c.y
  | south, c => -c.y
  | up, c => c.z
  | down, c => -c.z

/-- First coordinate across `d`. -/
def left : Dir → Cell → Int
  | east, c | west, c => c.y
  | north, c | south, c | up, c | down, c => c.x

/-- Second coordinate across `d`. -/
def side : Dir → Cell → Int
  | up, c | down, c => c.y
  | east, c | west, c | north, c | south, c => c.z

/-- The cell with given height and coordinates across `d`. -/
def cell : Dir → Int → Int → Int → Cell
  | east, h, a, b => ⟨h, a, b⟩
  | west, h, a, b => ⟨-h, a, b⟩
  | north, h, a, b => ⟨a, h, b⟩
  | south, h, a, b => ⟨a, -h, b⟩
  | up, h, a, b => ⟨a, b, h⟩
  | down, h, a, b => ⟨a, b, -h⟩

theorem height_cell (d : Dir) (h a b : Int) : d.height (d.cell h a b) = h := by
  cases d <;> simp only [height, cell] <;> omega
theorem left_cell (d : Dir) (h a b : Int) : d.left (d.cell h a b) = a := by cases d <;> rfl
theorem side_cell (d : Dir) (h a b : Int) : d.side (d.cell h a b) = b := by cases d <;> rfl

theorem cell_eq (d : Dir) (c : Cell) : d.cell (d.height c) (d.left c) (d.side c) = c := by
  cases d <;> ext <;> simp only [height, left, side, cell] <;> omega

theorem ext_dir (d : Dir) {b c : Cell} (h1 : d.height b = d.height c) (h2 : d.left b = d.left c)
    (h3 : d.side b = d.side c) : b = c := by rw [← d.cell_eq b, ← d.cell_eq c, h1, h2, h3]

end Dir

/-! ## Which cells hold a new layer -/

/-- The sideways offsets `(a, b)` that one layer can bridge. -/
abbrev Rule := Int → Int → Prop

/-- The strict rule: `m` steps to a neighbouring cell. -/
def diamond (m : Nat) : Rule := fun a b => a.natAbs + b.natAbs ≤ m

/-- The generous rule: up to `m` cells in both sideways coordinates. -/
def square (m : Nat) : Rule := fun a b => a.natAbs ≤ m ∧ b.natAbs ≤ m

/-- The round rule: an offset of length at most `m`. -/
def disc (m : Nat) : Rule := fun a b => a * a + b * b ≤ (m : Int) * m

instance (m : Nat) (a b : Int) : Decidable (diamond m a b) := inferInstanceAs (Decidable (_ ≤ _))
instance (m : Nat) (a b : Int) : Decidable (square m a b) := inferInstanceAs (Decidable (_ ∧ _))
instance (m : Nat) (a b : Int) : Decidable (disc m a b) := inferInstanceAs (Decidable (_ ≤ _))

theorem int_sq_nonneg (a : Int) : 0 ≤ a * a := by
  rcases Int.le_total 0 a with h | h
  · exact Int.mul_nonneg h h
  · exact Int.mul_nonneg_of_nonpos_of_nonpos h h

theorem int_sq_pos {a : Int} (h : a ≠ 0) : 0 < a * a := by
  rcases Int.lt_or_gt_of_ne h with h | h
  · exact Int.mul_pos_of_neg_of_neg h h
  · exact Int.mul_pos h h

/-- A coordinate of an offset in the disc is at most the radius. -/
theorem disc_left {m : Nat} {a b : Int} (h : disc m a b) : a.natAbs ≤ m := by
  unfold disc at h
  have h1 := int_sq_nonneg b
  have h2 : ((a.natAbs : Int)) * a.natAbs = a * a := Int.natAbs_mul_self
  rcases Nat.lt_or_ge m a.natAbs with h3 | h3
  · have := Int.mul_lt_mul_of_pos_left (a := (m : Int)) (b := a.natAbs) (c := a.natAbs) (by omega) (by omega)
    have := Int.mul_le_mul_of_nonneg_left (a := (m : Int)) (b := a.natAbs) (c := m) (by omega) (by omega)
    have := Int.mul_comm (m : Int) a.natAbs
    omega
  · exact h3

theorem disc_swap {m : Nat} {a b : Int} (h : disc m a b) : disc m b a := by unfold disc at *; omega

/-- The round rule lies between the strict and the generous one. -/
theorem rules_nested (m : Nat) (a b : Int) : (diamond m a b → disc m a b) ∧ (disc m a b → square m a b) := by
  refine ⟨fun h => ?_, fun h => ⟨disc_left h, disc_left (disc_swap h)⟩⟩
  unfold diamond at h; unfold disc
  have h1 : ((a.natAbs : Int)) * a.natAbs = a * a := Int.natAbs_mul_self
  have h2 : ((b.natAbs : Int)) * b.natAbs = b * b := Int.natAbs_mul_self
  have h3 := Int.mul_nonneg (a := (a.natAbs : Int)) (b := b.natAbs) (by omega) (by omega)
  have h4 := Int.mul_le_mul (a := (a.natAbs + b.natAbs : Int)) (b := a.natAbs + b.natAbs) (c := m) (d := m)
    (by omega) (by omega) (by omega) (by omega)
  have h5 : (a.natAbs + b.natAbs : Int) * (a.natAbs + b.natAbs) =
      a.natAbs * a.natAbs + b.natAbs * b.natAbs + 2 * (a.natAbs * b.natAbs) := by grind
  rw [← h1, ← h2]
  exact Int.le_trans (h5 ▸ Int.le_add_of_nonneg_right (Int.mul_nonneg (by decide) h3)) h4

/-- Cell `c` rests on a cell of `S` in the layer below it. -/
def Held (R : Rule) (d : Dir) (S : Solid) (c : Cell) : Prop :=
  ∃ b, S b ∧ d.height b = d.height c - 1 ∧ R (d.left b - d.left c) (d.side b - d.side c)

/-- `S` can be built along `d` from a plate at height `plate`: every cell lies on the plate or is held. -/
structure Built (R : Rule) (d : Dir) (plate : Int) (S : Solid) : Prop where
  above : ∀ c, S c → plate ≤ d.height c
  held : ∀ c, S c → d.height c = plate ∨ Held R d S c

/-- `S` can be built along `d` without support material. -/
def Buildable (R : Rule) (d : Dir) (S : Solid) : Prop := ∃ plate, Built R d plate S

theorem Held.mono {R R' : Rule} {d : Dir} {S S' : Solid} {c : Cell} (hR : ∀ a b, R a b → R' a b)
    (hS : ∀ b, S b → S' b) (h : Held R d S c) : Held R' d S' c := by
  obtain ⟨b, h1, h2, h3⟩ := h; exact ⟨b, hS b h1, h2, hR _ _ h3⟩

theorem Buildable.mono {R R' : Rule} {d : Dir} {S : Solid} (hR : ∀ a b, R a b → R' a b)
    (h : Buildable R d S) : Buildable R' d S := by
  obtain ⟨p, h1, h2⟩ := h; exact ⟨p, h1, fun c hc => (h2 c hc).imp id (Held.mono hR fun _ => id)⟩

/-- Solids that stand on the same plate can be built together. -/
theorem Built.union {ι : Type} {R : Rule} {d : Dir} {p : Int} {S : ι → Solid} (h : ∀ i, Built R d p (S i)) :
    Built R d p (fun c => ∃ i, S i c) :=
  ⟨fun c ⟨i, hi⟩ => (h i).above c hi,
   fun c ⟨i, hi⟩ => ((h i).held c hi).imp id (Held.mono (fun _ _ => id) fun _ hb => ⟨i, hb⟩)⟩

/-- Below every cell of a built solid, `k` layers down, there is a cell at most `k * m` to the side. -/
theorem Built.leg {m : Nat} {d : Dir} {p : Int} {S : Solid} (h : Built (square m) d p S) {c : Cell} (hc : S c) :
    ∀ k : Nat, p ≤ d.height c - k →
      ∃ b, S b ∧ d.height b = d.height c - k ∧ square (k * m) (d.left b - d.left c) (d.side b - d.side c) := by
  intro k
  induction k with
  | zero => intro _; exact ⟨c, hc, by omega, by unfold square; omega⟩
  | succ k ih =>
    intro hk
    obtain ⟨b, h1, h2, h3⟩ := ih (by omega)
    rcases h.held b h1 with h4 | ⟨a, h4, h5, h6⟩
    · omega
    · refine ⟨a, h4, by omega, ?_⟩
      rw [Nat.succ_mul]
      unfold square at *; omega

/-- All cells that a foot on the plate can carry: the cone that widens by `m` in each layer. -/
def Cone (m : Nat) (d : Dir) (foot : Cell) : Solid := fun c =>
  ∃ k : Nat, d.height c = d.height foot + k ∧ square (k * m) (d.left c - d.left foot) (d.side c - d.side foot)

/-- A built solid lies in the cones of its feet. -/
theorem Built.in_cones {m : Nat} {d : Dir} {p : Int} {S : Solid} (h : Built (square m) d p S) {c : Cell} (hc : S c) :
    ∃ foot, S foot ∧ d.height foot = p ∧ Cone m d foot c := by
  have h1 := h.above c hc
  obtain ⟨b, h2, h3, h4⟩ := h.leg hc (d.height c - p).toNat (by omega)
  exact ⟨b, h2, by omega, (d.height c - p).toNat, by omega, by unfold square at *; omega⟩

/-- The whole cone can be built, so the bound `in_cones` is exact. -/
theorem cone_built (m : Nat) (d : Dir) (foot : Cell) : Built (square m) d (d.height foot) (Cone m d foot) := by
  refine ⟨fun c ⟨k, h, _⟩ => by omega, ?_⟩
  rintro c ⟨_ | k, h1, h2⟩
  · left; omega
  · right
    rw [Nat.succ_mul] at h2
    generalize hn : k * m = n at h2
    -- move each sideways coordinate towards the foot by at most `m`
    have pull : ∀ a : Int, a.natAbs ≤ n + m → ∃ b : Int, b.natAbs ≤ n ∧ (b - a).natAbs ≤ m := fun a ha =>
      ⟨if a ≤ -n then -n else if (n : Int) ≤ a then n else a, by grind, by grind⟩
    obtain ⟨a, h3, h4⟩ := pull _ h2.1
    obtain ⟨b, h5, h6⟩ := pull _ h2.2
    refine ⟨d.cell (d.height c - 1) (d.left foot + a) (d.side foot + b), ⟨k, ?_, ?_⟩, ?_, ?_⟩
    · rw [d.height_cell]; omega
    · rw [d.left_cell, d.side_cell, hn]; unfold square; omega
    · rw [d.height_cell]
    · rw [d.left_cell, d.side_cell]; unfold square; omega

/-- One cell that is neither lowest nor held rules a direction out. -/
theorem not_buildable {R : Rule} {d : Dir} {S : Solid} {c b : Cell} (hc : S c) (hb : S b)
    (h1 : d.height b < d.height c) (h2 : ¬ Held R d S c) : ¬ Buildable R d S := fun ⟨p, h3, h4⟩ => by
  have := h3 b hb
  rcases h4 c hc with h | h
  · omega
  · exact h2 h

/-! ## Turning a solid can help, and may not -/

/-- A post of two cells with an arm of `m + 2` cells on top. -/
def gallows (m : Nat) : Solid := fun c => c.y = 0 ∧ ((c.x = 0 ∧ 0 ≤ c.z ∧ c.z ≤ 1) ∨ (c.z = 1 ∧ 0 ≤ c.x ∧ c.x ≤ m + 1))

/-- The arm hangs in the air when built upright. Lying on its side the same solid needs no overhang at all. -/
theorem turning_helps (m : Nat) :
    ¬ Buildable (square m) .up (gallows m) ∧ Buildable (diamond 0) .east (gallows m) := by
  constructor
  · refine not_buildable (c := ⟨m + 1, 0, 1⟩) (b := ⟨0, 0, 0⟩) (by dsimp only [gallows]; omega)
      (by dsimp only [gallows]; omega) (by dsimp only [Dir.height]; omega) ?_
    rintro ⟨b, h1, h2, h3⟩
    dsimp only [gallows, Dir.height, Dir.left, Dir.side, square] at *
    omega
  · refine ⟨0, fun c h => by dsimp only [gallows, Dir.height] at *; omega, fun c h => ?_⟩
    rcases Classical.em (c.x = 0) with h1 | h1
    · exact Or.inl h1
    · refine Or.inr ⟨⟨c.x - 1, c.y, c.z⟩, ?_, ?_, ?_⟩ <;>
        dsimp only [gallows, Dir.height, Dir.left, Dir.side, diamond] at * <;> omega

/-- Six arms of length `n` along the axes. -/
def jack (n : Nat) : Solid := fun c =>
  (c.y = 0 ∧ c.z = 0 ∧ c.x.natAbs ≤ n) ∨ (c.x = 0 ∧ c.z = 0 ∧ c.y.natAbs ≤ n) ∨ (c.x = 0 ∧ c.y = 0 ∧ c.z.natAbs ≤ n)

/-- For every overhang limit there is a solid that needs support along all six directions. -/
theorem jack_needs_support (m : Nat) (d : Dir) : ¬ Buildable (square m) d (jack (m + 1)) := by
  refine not_buildable (c := d.cell 0 (m + 1) 0) (b := d.cell (-1) 0 0) ?_ ?_ ?_ ?_
  · cases d <;> dsimp only [jack, Dir.cell] <;> omega
  · cases d <;> dsimp only [jack, Dir.cell] <;> omega
  · rw [d.height_cell, d.height_cell]; omega
  · rintro ⟨b, h1, h2, h3⟩
    rw [d.height_cell] at h2; rw [d.left_cell, d.side_cell] at h3
    cases d <;> dsimp only [jack, Dir.height, Dir.left, Dir.side, square] at * <;> omega

/-! ## Convex solids -/

/-- A point with fractional coordinates. -/
@[ext] structure Point where
  x : Rat
  y : Rat
  z : Rat
  deriving DecidableEq, Repr

/-- The point that divides the way from `p` to `q` in the ratio `t : 1 - t`. -/
def between (p q : Point) (t : Rat) : Point :=
  ⟨p.x + t * (q.x - p.x), p.y + t * (q.y - p.y), p.z + t * (q.z - p.z)⟩

def Convex (K : Point → Prop) : Prop := ∀ p q, K p → K q → ∀ t, 0 ≤ t → t ≤ 1 → K (between p q t)

/-- The cells whose reference corner lies in `K`. -/
def cellsOf (K : Point → Prop) : Solid := fun c => K ⟨c.x, c.y, c.z⟩

/-- The ball with radius `r` around the origin. -/
def Ball (r : Nat) (p : Point) : Prop := p.x * p.x + p.y * p.y + p.z * p.z ≤ (r : Rat) * r

theorem ball_convex (r : Nat) : Convex (Ball r) := by
  intro p q hp hq t h0 h1
  have h2 := Rat.mul_nonneg h0 (b := 1 - t) (by grind)
  have h3 := Rat.mul_nonneg h2 (sq_nonneg (p.x - q.x))
  have h4 := Rat.mul_nonneg h2 (sq_nonneg (p.y - q.y))
  have h5 := Rat.mul_nonneg h2 (sq_nonneg (p.z - q.z))
  have h6 := mul_le_right (c := 1 - t) (by grind) hp
  have h7 := mul_le_right (c := t) h0 hq
  simp only [Ball, between] at *
  grind

theorem ball_cells (r : Nat) (c : Cell) : cellsOf (Ball r) c ↔ c.x * c.x + c.y * c.y + c.z * c.z ≤ (r : Int) * r := by
  simp only [cellsOf, Ball]
  rw [← Rat.intCast_le_intCast]
  simp only [Rat.intCast_add, Rat.intCast_mul, Rat.intCast_natCast]

theorem ball_sides (r : Nat) (d : Dir) (c : Cell) : cellsOf (Ball r) c ↔
    d.height c * d.height c + d.left c * d.left c + d.side c * d.side c ≤ (r : Int) * r := by
  rw [ball_cells]
  cases d <;> simp only [Dir.height, Dir.left, Dir.side] <;> grind

/-- A large ball needs support along every direction: its second layer is too wide for its lowest cell. -/
theorem ball_needs_support {m r : Nat} (h : (m + 1) * (m + 1) + 1 ≤ 2 * r) (d : Dir) :
    ¬ Buildable (square m) d (cellsOf (Ball r)) := by
  have hr : 1 ≤ r := by omega
  have h' : ((m : Int) + 1) * (m + 1) + 1 ≤ 2 * r := by exact_mod_cast h
  refine not_buildable (c := d.cell (1 - r) (m + 1) 0) (b := d.cell (-r) 0 0) ?_ ?_ ?_ ?_
  · rw [ball_sides r d, d.height_cell, d.left_cell, d.side_cell]; grind
  · rw [ball_sides r d, d.height_cell, d.left_cell, d.side_cell]; grind
  · rw [d.height_cell, d.height_cell]; omega
  · rintro ⟨b, h1, h2, h3⟩
    rw [d.height_cell] at h2; rw [d.left_cell, d.side_cell] at h3
    rw [ball_sides r d, show d.height b = -(r : Int) by omega] at h1
    have h4 := int_sq_nonneg (d.side b)
    have h5 : d.left b = 0 := by
      rcases Classical.em (d.left b = 0) with h5 | h5
      · exact h5
      · have := int_sq_pos h5; grind
    unfold square at h3; omega

/-- "A convex solid can be built without support along some axis" is false, whatever the overhang limit. -/
theorem convex_may_need_support (m : Nat) :
    ∃ K, Convex K ∧ ∀ d, ¬ Buildable (square m) d (cellsOf K) :=
  ⟨Ball ((m + 1) * (m + 1) + 1), ball_convex _, ball_needs_support (by omega)⟩

end PackingGyroFab
