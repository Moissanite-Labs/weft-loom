import PackingGyroFab.Tool
/-
Building against cutting. Each process makes solids that the other cannot make, and together they make a solid
that neither makes alone. All statements hold for a whole family of sizes, overhang limits and tool radii.
-/
namespace PackingGyroFab

/-! ## Inside corners -/

theorem disc_shrink {r : Nat} {a b a' b' : Int} (h : disc r a b) (h1 : a'.natAbs ≤ a.natAbs)
    (h2 : b'.natAbs ≤ b.natAbs) : disc r a' b' := by
  have sq : ∀ {x y : Int}, x.natAbs ≤ y.natAbs → x * x ≤ y * y := fun {x y} h => by
    have h1 : (x.natAbs : Int) * x.natAbs = x * x := Int.natAbs_mul_self
    have h2 : (y.natAbs : Int) * y.natAbs = y * y := Int.natAbs_mul_self
    rw [← h1, ← h2]
    exact Int.mul_le_mul (Int.ofNat_le.mpr h) (Int.ofNat_le.mpr h) (Int.natCast_nonneg _) (Int.natCast_nonneg _)
  have := sq h1; have := sq h2
  unfold disc at *; omega

/-- Two endless walls that meet at a right angle: the free cells have both coordinates across `d` at least zero. -/
def corner (d : Dir) : Solid := fun c => d.left c < 0 ∨ d.side c < 0

/-- Exactly these cells of the corner can be cleared by the round tool with radius `r`. -/
theorem corner_clears_iff (d : Dir) (r : Nat) {c : Cell} (hc : ¬ corner d c) : Cleared (drill d r) (corner d) c ↔
    r ≤ d.left c ∨ r ≤ d.side c ∨ disc r (r - d.left c) (r - d.side c) := by
  unfold corner at hc
  rw [drill_clears_iff]
  constructor
  · rintro ⟨x, y, h1, h2⟩
    have hx : r ≤ x := by
      rcases Int.lt_or_le x r with h | h
      · refine absurd ?_ (h2 (d.cell (d.height c) (x - r) y) (Or.inl (by rw [d.left_cell]; omega))
          (by rw [d.height_cell]; omega))
        rw [d.left_cell, d.side_cell, show x - r - x = -(r : Int) by omega, show y - y = 0 by omega]
        unfold disc; grind
      · exact h
    have hy : r ≤ y := by
      rcases Int.lt_or_le y r with h | h
      · refine absurd ?_ (h2 (d.cell (d.height c) x (y - r)) (Or.inr (by rw [d.side_cell]; omega))
          (by rw [d.height_cell]; omega))
        rw [d.left_cell, d.side_cell, show y - r - y = -(r : Int) by omega, show x - x = 0 by omega]
        unfold disc; grind
      · exact h
    rcases Int.lt_or_le (d.left c) r with h3 | h3
    · rcases Int.lt_or_le (d.side c) r with h4 | h4
      · exact Or.inr (Or.inr (disc_shrink h1 (by omega) (by omega)))
      · exact Or.inr (Or.inl h4)
    · exact Or.inl h3
  · intro h
    have hr : disc r r 0 := by unfold disc; grind
    refine ⟨if d.left c < r then r else d.left c, if d.side c < r then r else d.side c, ?_, fun b hb _ => ?_⟩
    · split <;> split
      · refine disc_shrink (h.resolve_left (by omega) |>.resolve_left (by omega)) ?_ ?_ <;> omega
      · exact disc_shrink hr (by omega) (by omega)
      · exact disc_swap (disc_shrink hr (by omega) (by omega))
      · exact disc_shrink hr (by omega) (by omega)
    · unfold corner at hb
      rcases hb with hb | hb
      · refine disc_far ?_; split <;> omega
      · refine fun hd => disc_far ?_ (disc_swap hd); split <;> omega

/-- No round tool of positive radius reaches the innermost cell of a corner. -/
theorem corner_remains (d : Dir) {r : Nat} (hr : 1 ≤ r) (h : Int) :
    ¬ Cleared (drill d r) (corner d) (d.cell h 0 0) := by
  have hc : ¬ corner d (d.cell h 0 0) := by unfold corner; rw [d.left_cell, d.side_cell]; omega
  rw [corner_clears_iff d r hc, d.left_cell, d.side_cell]
  have := Int.mul_pos (a := (r : Int)) (b := r) (by omega) (by omega)
  unfold disc
  rw [show (r : Int) - 0 = r by omega]; omega

/-- The cells of one layer that the tool leaves in the corner. -/
def cornerRest (r : Nat) : List (Int × Int) :=
  (List.range r).flatMap fun (a : Nat) => (List.range r).filterMap fun (b : Nat) =>
    if disc r (r - (a : Int)) (r - (b : Int)) then none else some (a, b)

theorem mem_cornerRest (d : Dir) (r : Nat) {c : Cell} (hc : ¬ corner d c) :
    (d.left c, d.side c) ∈ cornerRest r ↔ ¬ Cleared (drill d r) (corner d) c := by
  rw [corner_clears_iff d r hc]
  unfold corner at hc
  simp only [cornerRest, List.mem_flatMap, List.mem_filterMap, List.mem_range]
  constructor
  · rintro ⟨a, ha, b, hb, h⟩
    split at h
    · exact nomatch h
    · next h1 =>
      simp only [Option.some.injEq, Prod.mk.injEq] at h
      rw [← h.1, ← h.2]; rintro (h2 | h2 | h2)
      · omega
      · omega
      · exact h1 h2
  · intro h
    refine ⟨(d.left c).toNat, by omega, (d.side c).toNat, by omega, ?_⟩
    rw [show (((d.left c).toNat : Nat) : Int) = d.left c by omega,
      show (((d.side c).toNat : Nat) : Int) = d.side c by omega, ite_eq_right fun h1 => h (Or.inr (Or.inr h1))]

/-- How many cells per layer stay in the corner for the radii 1 to 8. -/
theorem corner_counts : [1, 2, 3, 4, 5, 6, 7, 8].map (fun r => (cornerRest r).length) = [1, 3, 5, 8, 10, 14, 19, 23] := by
  decide +kernel

/-- The same corner without a grid. A disc with radius `r` fits iff its centre is at least `r` from both walls.
A point is covered by such a disc iff it is as far as `r` from one wall or within `r` of the centre `(r, r)`. -/
theorem smooth_corner {r x y : Rat} (hx : 0 ≤ x) (hy : 0 ≤ y) :
    (∃ a b, r ≤ a ∧ r ≤ b ∧ (x - a) * (x - a) + (y - b) * (y - b) ≤ r * r) ↔
      r ≤ x ∨ r ≤ y ∨ (r - x) * (r - x) + (r - y) * (r - y) ≤ r * r := by
  constructor
  · rintro ⟨a, b, h1, h2, h3⟩
    rcases lt_or_le x r with h4 | h4
    · rcases lt_or_le y r with h5 | h5
      · have h6 := sq_mono (a := r - x) (b := a - x) (by grind) (by grind)
        have h7 := sq_mono (a := r - y) (b := b - y) (by grind) (by grind)
        grind
      · exact Or.inr (Or.inl h5)
    · exact Or.inl h4
  · intro h
    have near : ∀ {u : Rat}, 0 ≤ u → u < r → (u - r) * (u - r) ≤ r * r := fun {u} h0 h1 => by
      have := sq_mono (a := r - u) (b := r) (by grind) (by grind); grind
    rcases lt_or_le x r with h4 | h4
    · rcases lt_or_le y r with h5 | h5
      · exact ⟨r, r, Rat.le_refl, Rat.le_refl, by grind⟩
      · exact ⟨r, y, Rat.le_refl, h5, by have := near hx h4; grind⟩
    · rcases lt_or_le y r with h5 | h5
      · exact ⟨x, r, h4, Rat.le_refl, by have := near hy h5; grind⟩
      · exact ⟨x, y, h4, h5, by have := sq_nonneg r; grind⟩

/-- A square with side `2r/7` always stays uncut, so the area left in the corner is at least `4r²/49`. -/
theorem smooth_corner_rest {r x y : Rat} (hr : 0 < r) (hx : 0 ≤ x) (hy : 0 ≤ y) (hx' : x ≤ 2 / 7 * r)
    (hy' : y ≤ 2 / 7 * r) : ¬ ∃ a b, r ≤ a ∧ r ≤ b ∧ (x - a) * (x - a) + (y - b) * (y - b) ≤ r * r := by
  rw [smooth_corner hx hy]
  have h1 := sq_mono (a := 5 / 7 * r) (b := r - x) (by grind) (by grind)
  have h2 := sq_mono (a := 5 / 7 * r) (b := r - y) (by grind) (by grind)
  have h3 := Rat.mul_pos hr hr
  grind

/-! ## A square blind hole -/

/-- Block with a square hole of `n` by `n` cells and depth `h`, open at the top, with walls and floor one cell thick. -/
def pocket (n h : Nat) : Solid := fun c => (-1 ≤ c.x ∧ c.x ≤ n) ∧ (-1 ≤ c.y ∧ c.y ≤ n) ∧ (-1 ≤ c.z ∧ c.z < h) ∧
  ¬ ((0 ≤ c.x ∧ c.x < n) ∧ (0 ≤ c.y ∧ c.y < n) ∧ 0 ≤ c.z)

/-- Something of the solid stands in the way straight above `c`. -/
theorem blocked {d : Dir} {r : Nat} {S : Solid} {c b : Cell} (hb : S b) (h1 : d.height c ≤ d.height b)
    (h2 : d.left b = d.left c) (h3 : d.side b = d.side c) : ¬ Cleared (drill d r) S c := by
  rw [drill_clears_iff]
  rintro ⟨x, y, h4, h5⟩
  exact h5 b hb h1 (by rw [h2, h3]; exact h4)

/-- The hole is printed without overhang. No round tool of positive radius cuts its corners, from any side. A tool
without width could. -/
theorem pocket_needs_building {n h : Nat} (hn : 1 ≤ n) (hh : 1 ≤ h) :
    Buildable (diamond 0) .up (pocket n h) ∧ Machinable 0 (pocket n h) ∧
      ∀ r, 1 ≤ r → ¬ Machinable r (pocket n h) := by
  refine ⟨⟨-1, fun c hc => hc.2.2.1.1, fun c hc => ?_⟩, fun c hc => ?_, fun r hr hm => ?_⟩
  · rcases Classical.em (c.z = -1) with h1 | h1
    · exact Or.inl h1
    · refine Or.inr ⟨⟨c.x, c.y, c.z - 1⟩, ?_, ?_, ?_⟩ <;>
        dsimp only [pocket, Dir.height, Dir.left, Dir.side, diamond] at * <;> omega
  · have out : ∀ d : Dir, (∀ b, pocket n h b → d.height b < d.height c) →
        ∃ d, Cleared (drill d 0) (pocket n h) c := fun d h1 => ⟨d, cleared_above h1 0⟩
    rcases Classical.em (0 ≤ c.x ∧ c.x < n ∧ 0 ≤ c.y ∧ c.y < n ∧ 0 ≤ c.z) with h1 | h1
    · refine ⟨.up, (ray_clears_iff _ _ _).mpr fun t hS => ?_⟩
      dsimp only [pocket, Dir.height, Dir.left, Dir.side, Dir.cell] at *; omega
    · rcases Classical.em (c.x < -1) with h2 | h2
      · exact out .west fun b hb => by dsimp only [pocket, Dir.height] at *; omega
      · rcases Classical.em ((n : Int) < c.x) with h3 | h3
        · exact out .east fun b hb => by dsimp only [pocket, Dir.height] at *; omega
        · rcases Classical.em (c.y < -1) with h4 | h4
          · exact out .south fun b hb => by dsimp only [pocket, Dir.height] at *; omega
          · rcases Classical.em ((n : Int) < c.y) with h5 | h5
            · exact out .north fun b hb => by dsimp only [pocket, Dir.height] at *; omega
            · rcases Classical.em (c.z < -1) with h6 | h6
              · exact out .down fun b hb => by dsimp only [pocket, Dir.height] at *; omega
              · exact out .up fun b hb => by dsimp only [pocket, Dir.height] at *; omega
  · obtain ⟨d, hd⟩ := hm ⟨0, 0, 0⟩ (by dsimp only [pocket]; omega)
    cases d
    case up =>
      obtain ⟨x, y, h1, h2⟩ := (drill_clears_iff _ _ _ _).mp hd
      dsimp only [Dir.left, Dir.side, Dir.height] at h1 h2
      have hx := disc_left h1
      have hy := disc_left (disc_swap h1)
      have sharp : ¬ (r ≤ x ∧ r ≤ y) := fun ⟨h3, h4⟩ => by
        have h5 := disc_shrink (a' := r) (b' := r) h1 (by omega) (by omega)
        have := Int.mul_pos (a := (r : Int)) (b := r) (by omega) (by omega)
        unfold disc at h5; omega
      -- a wall cell that the tool hits: beside the centre, or the point of the rim nearest to it
      have hit : ∀ a b : Int, pocket n h ⟨a, b, 0⟩ → (a - x).natAbs ≤ (0 - x).natAbs → (b - y).natAbs ≤ (0 - y).natAbs →
          False := fun a b k1 k2 k3 => h2 ⟨a, b, 0⟩ k1 (Int.le_refl 0) (disc_shrink h1 k2 k3)
      have hit' : ∀ a b : Int, pocket n h ⟨a, b, 0⟩ → ((a = x ∧ (b - y).natAbs ≤ r) ∨ (b = y ∧ (a - x).natAbs ≤ r)) →
          False := fun a b k1 k2 => by
        have hr0 : disc r r 0 := by unfold disc; grind
        refine h2 ⟨a, b, 0⟩ k1 (Int.le_refl 0) ?_
        rcases k2 with ⟨k2, k3⟩ | ⟨k2, k3⟩
        · exact disc_swap (disc_shrink hr0 (by dsimp only [Dir.side]; omega) (by dsimp only [Dir.left]; omega))
        · exact disc_shrink hr0 (by dsimp only [Dir.left]; omega) (by dsimp only [Dir.side]; omega)
      dsimp only [pocket] at hit hit'
      rcases Classical.em ((0 ≤ x ∧ x < n) ∧ (0 ≤ y ∧ y < n)) with h3 | h3
      · rcases Classical.em ((r : Int) ≤ x) with h4 | h4
        · exact hit' x (-1) (by omega) (Or.inl ⟨rfl, by omega⟩)
        · exact hit' (-1) y (by omega) (Or.inr ⟨rfl, by omega⟩)
      · have clamp : ∀ u : Int, ∃ a : Int, (-1 ≤ a ∧ a ≤ n) ∧ (a - u).natAbs ≤ (0 - u).natAbs ∧
            ((0 ≤ a ∧ a < n) → a = u) := fun u => by
          rcases Int.lt_or_le u (-1) with k1 | k1
          · exact ⟨-1, by omega, by omega, by omega⟩
          · rcases Int.lt_or_le n u with k2 | k2
            · exact ⟨n, by omega, by omega, by omega⟩
            · exact ⟨u, by omega, by omega, fun _ => rfl⟩
        obtain ⟨a, k1, k2, k3⟩ := clamp x
        obtain ⟨b, k4, k5, k6⟩ := clamp y
        exact hit a b (by omega) k2 k5
    case down =>
      refine absurd hd (blocked (S := pocket n h) (b := ⟨0, 0, -1⟩) ?_ ?_ rfl rfl)
      · dsimp only [pocket]; omega
      · dsimp only [Dir.height]; omega
    case east =>
      refine absurd hd (blocked (S := pocket n h) (b := ⟨n, 0, 0⟩) ?_ ?_ rfl rfl)
      · dsimp only [pocket]; omega
      · dsimp only [Dir.height]; omega
    case west =>
      refine absurd hd (blocked (S := pocket n h) (b := ⟨-1, 0, 0⟩) ?_ ?_ rfl rfl)
      · dsimp only [pocket]; omega
      · dsimp only [Dir.height]; omega
    case north =>
      refine absurd hd (blocked (S := pocket n h) (b := ⟨0, n, 0⟩) ?_ ?_ rfl rfl)
      · dsimp only [pocket]; omega
      · dsimp only [Dir.height]; omega
    case south =>
      refine absurd hd (blocked (S := pocket n h) (b := ⟨0, -1, 0⟩) ?_ ?_ rfl rfl)
      · dsimp only [pocket]; omega
      · dsimp only [Dir.height]; omega

/-! ## A vault: built, never cut -/

def Box (k : Nat) : Solid := fun c => c.x.natAbs ≤ k ∧ c.y.natAbs ≤ k ∧ -1 ≤ c.z ∧ c.z ≤ k

/-- A pyramid-shaped void with a floor of radius `k - 1`, closing by one cell per layer. -/
def Vault (k : Nat) : Solid := fun c => 0 ≤ c.z ∧ c.x.natAbs + c.y.natAbs + c.z + 1 ≤ k

/-- The box around the vault. -/
def vaulted (k : Nat) : Solid := fun c => Box k c ∧ ¬ Vault k c

theorem vaulted_buildable (k : Nat) : Buildable (diamond 1) .up (vaulted k) := by
  refine ⟨-1, fun c hc => hc.1.2.2.1, fun c hc => ?_⟩
  rcases Classical.em (c.z = -1) with h1 | h1
  · exact Or.inl h1
  · right
    rcases Classical.em (Vault k ⟨c.x, c.y, c.z - 1⟩) with h2 | h2
    · refine ⟨⟨if 0 ≤ c.x then c.x + 1 else c.x - 1, c.y, c.z - 1⟩, ?_, rfl, ?_⟩ <;>
        dsimp only [vaulted, Box, Vault, Dir.left, Dir.side, diamond] at * <;> split <;> omega
    · refine ⟨⟨c.x, c.y, c.z - 1⟩, ⟨?_, h2⟩, rfl, ?_⟩ <;>
        dsimp only [vaulted, Box, Vault, Dir.left, Dir.side, diamond] at * <;> omega

theorem vault_enclosed {k : Nat} {S : Solid} (h1 : ∀ c, vaulted k c → S c) (h2 : ∀ c, Vault k c → ¬ S c) :
    Enclosed S (Vault k) := by
  refine ⟨h2, fun c b hc ht hb => h1 b ⟨?_, hb⟩⟩
  dsimp only [Vault, Touch, Box] at *; omega

theorem vault_within (k : Nat) : Within k (Vault k) := fun c hc => by dsimp only [Vault] at hc; omega

/-- For every size the vault is built without support, and no tool of any radius from any side can cut it. No cell of
the void is seen from outside in any rational direction. -/
theorem building_only {k : Nat} (hk : 1 ≤ k) : Buildable (diamond 1) .up (vaulted k) ∧
    (∀ r, ¬ Machinable r (vaulted k)) ∧ ∀ c, Vault k c → ¬ Seen (vaulted k) c := by
  have he : Enclosed (vaulted k) (Vault k) := vault_enclosed (fun _ => id) fun c h1 h2 => h2.2 h1
  exact ⟨vaulted_buildable k, enclosed_not_machinable he (vault_within k) (c := ⟨0, 0, 0⟩)
    (by dsimp only [Vault]; omega), fun c hc => enclosed_unseen he (vault_within k) hc⟩

/-! ## Six arms: cut, never built without support -/

theorem jack_machinable (n r : Nat) : Machinable r (jack n) := by
  intro c hc
  have beside : ∀ d : Dir, 0 < d.height c → (d.left c ≠ 0 ∨ d.side c ≠ 0) → ∃ d, Cleared (drill d r) (jack n) c :=
    fun d h1 h2 => ⟨d, cleared_beside (fun b hb hh => by
      cases d <;> dsimp only [jack, Dir.height, Dir.left, Dir.side] at * <;> omega) h2 r⟩
  have above : ∀ d : Dir, n < d.height c → ∃ d, Cleared (drill d r) (jack n) c :=
    fun d h1 => ⟨d, cleared_above (fun b hb => by
      cases d <;> dsimp only [jack, Dir.height, Dir.left, Dir.side] at * <;> omega) r⟩
  have two : ∀ d : Dir, d.height c ≠ 0 → (d.left c ≠ 0 ∨ d.side c ≠ 0) → d = .east ∨ d = .north ∨ d = .up →
      ∃ d, Cleared (drill d r) (jack n) c := by
    intro d h1 h2 h3
    rcases Int.lt_or_gt_of_ne h1 with h4 | h4
    · rcases h3 with rfl | rfl | rfl
      · exact beside .west (by dsimp only [Dir.height] at *; omega) h2
      · exact beside .south (by dsimp only [Dir.height] at *; omega) h2
      · exact beside .down (by dsimp only [Dir.height] at *; omega) h2
    · exact beside d h4 h2
  dsimp only [jack] at hc
  rcases Classical.em (c.x = 0) with hx | hx
  · rcases Classical.em (c.y = 0) with hy | hy
    · rcases Int.le_total 0 c.z with h | h
      · exact above .up (by dsimp only [Dir.height]; omega)
      · exact above .down (by dsimp only [Dir.height]; omega)
    · rcases Classical.em (c.z = 0) with hz | hz
      · rcases Int.le_total 0 c.y with h | h
        · exact above .north (by dsimp only [Dir.height]; omega)
        · exact above .south (by dsimp only [Dir.height]; omega)
      · exact two .north hy (Or.inr hz) (by decide)
  · rcases Classical.em (c.y = 0 ∧ c.z = 0) with hy | hy
    · rcases Int.le_total 0 c.x with h | h
      · exact above .east (by dsimp only [Dir.height]; omega)
      · exact above .west (by dsimp only [Dir.height]; omega)
    · exact two .east hx (by dsimp only [Dir.left, Dir.side]; omega) (by decide)

/-- For every overhang limit `m` and every tool radius `r` the jack with arms `m + 1` is cut, but never built. -/
theorem cutting_only (m r : Nat) :
    Machinable r (jack (m + 1)) ∧ ∀ d, ¬ Buildable (square m) d (jack (m + 1)) :=
  ⟨jack_machinable _ r, jack_needs_support m⟩

/-! ## Build first, then cut -/

/-- First build a solid `P` around `S` without support, then cut away what does not belong to `S`. -/
def Hybrid (R : Rule) (r : Nat) (S : Solid) : Prop :=
  ∃ d P, (∀ c, S c → P c) ∧ Buildable R d P ∧ ∀ c, P c → ¬ S c → ∃ e, Cleared (drill e r) S c

theorem hybrid_of_buildable {R : Rule} {d : Dir} {S : Solid} (h : Buildable R d S) (r : Nat) : Hybrid R r S :=
  ⟨d, S, fun _ => id, h, fun _ h1 h2 => absurd h1 h2⟩

/-- A block of raw material can always be built, so cutting alone is a special case. -/
theorem hybrid_of_machinable {R : Rule} (hR : R 0 0) {r N : Nat} {S : Solid} (hN : Within N S) (h : Machinable r S) :
    Hybrid R r S := by
  refine ⟨.up, fun c => c.x.natAbs ≤ N ∧ c.y.natAbs ≤ N ∧ c.z.natAbs ≤ N, hN,
    ⟨-N, fun c hc => by dsimp only [Dir.height]; omega, fun c hc => ?_⟩, fun c _ => h c⟩
  rcases Classical.em (c.z = -N) with h1 | h1
  · exact Or.inl h1
  · refine Or.inr ⟨⟨c.x, c.y, c.z - 1⟩, by dsimp only; omega, rfl, ?_⟩
    dsimp only [Dir.left, Dir.side]
    rwa [show c.x - c.x = 0 by omega, show c.y - c.y = 0 by omega]

/-- The vaulted box with six arms that reach `m + 1` cells beyond it. -/
def armed (k m : Nat) : Solid := fun c => vaulted k c ∨ (jack (k + m + 1) c ∧ ¬ Box k c)

theorem armed_needs_support {k : Nat} (hk : 1 ≤ k) (m : Nat) (d : Dir) : ¬ Buildable (square m) d (armed k m) := by
  refine not_buildable (c := d.cell 0 (k + m + 1) 0) (b := d.cell (-(k + m + 1)) 0 0) (Or.inr ?_) (Or.inr ?_) ?_ ?_
  · cases d <;> dsimp only [jack, Box, Dir.cell] <;> omega
  · cases d <;> dsimp only [jack, Box, Dir.cell] <;> omega
  · rw [d.height_cell, d.height_cell]; omega
  · rintro ⟨b, h1, h2, h3⟩
    rw [d.height_cell] at h2; rw [d.left_cell, d.side_cell] at h3
    rcases h1 with ⟨h1, _⟩ | ⟨h1, _⟩ <;>
      cases d <;> dsimp only [jack, Box, Dir.height, Dir.left, Dir.side, square] at * <;> omega

theorem armed_not_machinable {k : Nat} (hk : 1 ≤ k) (m r : Nat) : ¬ Machinable r (armed k m) :=
  enclosed_not_machinable (vault_enclosed (S := armed k m) (fun _ => Or.inl) fun c h1 h2 => by
    rcases h2 with h2 | h2
    · exact h2.2 h1
    · apply h2.2; dsimp only [Vault, Box] at *; omega) (vault_within k) (c := ⟨0, 0, 0⟩)
    (by dsimp only [Vault]; omega) r

theorem armed_hybrid (k m r : Nat) : Hybrid (diamond 1) r (armed k m) := by
  refine ⟨.up, fun c => (c.x.natAbs ≤ k + m + 1 ∧ c.y.natAbs ≤ k + m + 1 ∧ c.z.natAbs ≤ k + m + 1) ∧ ¬ Vault k c,
    fun c hc => ?_, ⟨-(k + m + 1), fun c hc => by dsimp only [Dir.height]; omega, fun c hc => ?_⟩, fun c hP hc => ?_⟩
  · rcases hc with hc | hc <;> dsimp only [vaulted, Box, Vault, jack] at * <;> omega
  · rcases Classical.em (c.z = -(k + m + 1)) with h1 | h1
    · exact Or.inl h1
    · right
      rcases Classical.em (Vault k ⟨c.x, c.y, c.z - 1⟩) with h2 | h2
      · refine ⟨⟨if 0 ≤ c.x then c.x + 1 else c.x - 1, c.y, c.z - 1⟩, ?_, rfl, ?_⟩ <;>
          dsimp only [Vault, Dir.left, Dir.side, diamond] at * <;> split <;> omega
      · refine ⟨⟨c.x, c.y, c.z - 1⟩, ⟨by dsimp only; omega, h2⟩, rfl, ?_⟩
        dsimp only [Dir.left, Dir.side, diamond]; omega
  · -- the cell lies outside the box: enter from the side where it sticks out
    have hb : ¬ Box k c := fun hb => hc (Or.inl ⟨hb, hP.2⟩)
    have hj : ¬ jack (k + m + 1) c := fun hj => hc (Or.inr ⟨hj, hb⟩)
    have go : ∀ d : Dir, (if d = .down then 1 else (k : Int)) < d.height c → ∃ e, Cleared (drill e r) (armed k m) c := by
      intro d hd
      refine ⟨d, cleared_beside (fun b h1 h2 => ?_) ?_ r⟩
      · rcases h1 with ⟨h1, _⟩ | ⟨h1, _⟩ <;> cases d <;> simp only [reduceCtorEq, ite_true, ite_false] at hd <;>
          dsimp only [jack, Box, Dir.height, Dir.left, Dir.side] at * <;> omega
      · cases d <;> simp only [reduceCtorEq, ite_true, ite_false] at hd <;>
          dsimp only [jack, Dir.height, Dir.left, Dir.side] at * <;> omega
    dsimp only [Box] at hb
    rcases Classical.em ((k : Int) < c.x) with h1 | h1
    · exact go .east h1
    · rcases Classical.em ((k : Int) < -c.x) with h2 | h2
      · exact go .west h2
      · rcases Classical.em ((k : Int) < c.y) with h3 | h3
        · exact go .north h3
        · rcases Classical.em ((k : Int) < -c.y) with h4 | h4
          · exact go .south h4
          · rcases Classical.em ((k : Int) < c.z) with h5 | h5
            · exact go .up h5
            · exact go .down (by simp only [ite_true]; dsimp only [Dir.height]; omega)

/-- Neither process contains the other, and both together make a solid that neither makes alone. This holds for every
vault size `k`, overhang limit `m` and tool radius `r`, and the building steps here never lean out by more than one
cell per layer. -/
theorem processes_differ {k : Nat} (hk : 1 ≤ k) (m r : Nat) :
    (Buildable (diamond 1) .up (vaulted k) ∧ ∀ r', ¬ Machinable r' (vaulted k)) ∧
    (Machinable r (jack (m + 1)) ∧ ∀ d, ¬ Buildable (square m) d (jack (m + 1))) ∧
    (Hybrid (diamond 1) r (armed k m) ∧ (∀ d, ¬ Buildable (square m) d (armed k m)) ∧
      ∀ r', ¬ Machinable r' (armed k m)) :=
  ⟨⟨(building_only hk).1, (building_only hk).2.1⟩, cutting_only m r,
    armed_hybrid k m r, armed_needs_support hk m, armed_not_machinable hk m⟩

end PackingGyroFab
