import PackingGyroFab.Solid
/-
Straight lines that avoid a solid. The lines may have any rational direction, not only those of the grid.
An enclosed void is out of reach for every line and every broken line. A bent channel shows that a void
connected to the outside can still be out of reach for every single straight line.
-/
namespace PackingGyroFab

/-- `p` lies in the cube `c`, faces included. -/
def Cell.Holds (c : Cell) (p : Point) : Prop :=
  ((c.x : Rat) ≤ p.x ∧ p.x ≤ c.x + 1) ∧ ((c.y : Rat) ≤ p.y ∧ p.y ≤ c.y + 1) ∧ ((c.z : Rat) ≤ p.z ∧ p.z ≤ c.z + 1)

/-- `p` lies in no cube of `S`. -/
def Free (S : Solid) (p : Point) : Prop := ∀ c, c.Holds p → ¬ S c

/-- The segment from `p` to `q` avoids `S`. -/
def OpenLine (S : Solid) (p q : Point) : Prop := ∀ t, 0 ≤ t → t ≤ 1 → Free S (between p q t)

/-! ## Whole numbers between two fractions -/

theorem cast_le {a b : Int} (h : (a : Rat) ≤ b) : a ≤ b := Rat.intCast_le_intCast.mp h
theorem cast_lt {a b : Int} (h : (a : Rat) < b) : a < b := Rat.intCast_lt_intCast.mp h
theorem cast_succ (a : Int) : ((a + 1 : Int) : Rat) = a + 1 := by rw [Rat.intCast_add]; rfl

theorem lt_or_le (a b : Rat) : a < b ∨ b ≤ a := by
  rcases Classical.em (a < b) with h | h
  · exact Or.inl h
  · exact Or.inr (Rat.not_lt.mp h)

theorem floor_ceil {a b : Rat} (h : a ≤ b) :
    a.floor ≤ b.floor ∧ a.ceil ≤ b.ceil ∧ a.ceil ≤ b.floor + 1 ∧ a.floor ≤ b.ceil :=
  ⟨Rat.floor_monotone h, Rat.ceil_le_iff.mpr (Rat.le_trans h Rat.le_ceil),
   Rat.ceil_le_iff.mpr (Rat.le_trans h (Rat.le_of_lt (Rat.lt_floor_add_one b))),
   cast_le (Rat.le_trans (Rat.floor_le a) (Rat.le_trans h Rat.le_ceil))⟩

/-- How many whole numbers lie strictly between `a` and `b`. -/
def crossings (a b : Rat) : Nat := (b.ceil - a.floor - 1).toNat + (a.ceil - b.floor - 1).toNat

/-- Without a whole number between them, two fractions share a unit interval. -/
theorem crossings_zero {a b : Rat} (h : crossings a b = 0) :
    ∃ n : Int, ((n : Rat) ≤ a ∧ a ≤ n + 1) ∧ ((n : Rat) ≤ b ∧ b ≤ n + 1) := by
  unfold crossings at h
  have key : ∀ {a b : Rat}, a ≤ b → b.ceil - a.floor - 1 ≤ 0 →
      ((a.floor : Rat) ≤ a ∧ a ≤ a.floor + 1) ∧ ((a.floor : Rat) ≤ b ∧ b ≤ a.floor + 1) := by
    intro a b hab h
    have h1 := Rat.floor_le a
    have h2 : b ≤ ((a.floor + 1 : Int) : Rat) := Rat.ceil_le_iff.mp (by omega)
    rw [cast_succ] at h2
    grind
  rcases Std.le_total (a := a) (b := b) with h1 | h1
  · exact ⟨_, key h1 (by omega)⟩
  · exact ⟨_, (key h1 (by omega)).2, (key h1 (by omega)).1⟩

theorem part_between {a b t : Rat} (h0 : 0 ≤ t) (h1 : t ≤ 1) :
    (a ≤ b → a ≤ a + t * (b - a) ∧ a + t * (b - a) ≤ b) ∧ (b ≤ a → b ≤ a + t * (b - a) ∧ a + t * (b - a) ≤ a) := by
  constructor <;> intro h
  · have h2 := Rat.mul_nonneg h0 (b := b - a) (by grind)
    have h3 := Rat.mul_nonneg (a := 1 - t) (b := b - a) (by grind) (by grind)
    grind
  · have h2 := Rat.mul_nonneg h0 (b := a - b) (by grind)
    have h3 := Rat.mul_nonneg (a := 1 - t) (b := a - b) (by grind) (by grind)
    grind

theorem crossings_part {a b t : Rat} (h0 : 0 ≤ t) (h1 : t ≤ 1) :
    crossings a (a + t * (b - a)) ≤ crossings a b ∧ crossings (a + t * (b - a)) b ≤ crossings a b := by
  have h := part_between (a := a) (b := b) h0 h1
  generalize a + t * (b - a) = m at h ⊢
  unfold crossings
  rcases Std.le_total (a := a) (b := b) with h2 | h2
  · have h3 := floor_ceil (h.1 h2).1; have h4 := floor_ceil (h.1 h2).2; omega
  · have h3 := floor_ceil (h.2 h2).1; have h4 := floor_ceil (h.2 h2).2; omega

/-- Cutting a segment at a whole number leaves fewer whole numbers inside each part. -/
theorem crossings_cut {a b : Rat} (h : crossings a b ≠ 0) :
    ∃ t, 0 ≤ t ∧ t ≤ 1 ∧ crossings a (a + t * (b - a)) < crossings a b ∧
      crossings (a + t * (b - a)) b < crossings a b := by
  have key : ∃ n : Int, ((a < n ∧ (n : Rat) < b) ∨ (b < n ∧ (n : Rat) < a)) ∧
      crossings a n < crossings a b ∧ crossings n b < crossings a b := by
    unfold crossings at *
    rcases Std.le_total (a := a) (b := b) with h1 | h1
    · have h2 := floor_ceil h1
      refine ⟨a.floor + 1, Or.inl ⟨Rat.lt_floor_add_one a, Rat.lt_ceil_iff.mp (by omega)⟩, ?_⟩
      rw [Rat.floor_intCast, Rat.ceil_intCast]
      have := floor_ceil (Rat.le_refl (a := a)); omega
    · have h2 := floor_ceil h1
      refine ⟨b.floor + 1, Or.inr ⟨Rat.lt_floor_add_one b, Rat.lt_ceil_iff.mp (by omega)⟩, ?_⟩
      rw [Rat.floor_intCast, Rat.ceil_intCast]
      have := floor_ceil (Rat.le_refl (a := b)); omega
  obtain ⟨n, h1, h2⟩ := key
  have h3 : b - a ≠ 0 := by grind
  have h4 : a + (n - a) / (b - a) * (b - a) = n := by grind
  refine ⟨(n - a) / (b - a), ?_, ?_, by rw [h4]; exact h2⟩
  · rcases h1 with h1 | h1
    · exact (le_div_iff (by grind)).mpr (by grind)
    · rw [show (n - a) / (b - a) = (a - n) / (a - b) by grind]
      exact (le_div_iff (by grind)).mpr (by grind)
  · rcases h1 with h1 | h1
    · exact (div_le_iff (by grind)).mpr (by grind)
    · rw [show (n - a) / (b - a) = (a - n) / (a - b) by grind]
      exact (div_le_iff (by grind)).mpr (by grind)

/-! ## Leaving a set of cells -/

theorem between_zero (p q : Point) : between p q 0 = p := by ext <;> simp only [between] <;> grind
theorem between_one (p q : Point) : between p q 1 = q := by ext <;> simp only [between] <;> grind

theorem between_first (p q : Point) (s t : Rat) : between p (between p q t) s = between p q (s * t) := by
  ext <;> simp only [between] <;> grind
theorem between_second (p q : Point) (s t : Rat) :
    between (between p q t) q s = between p q (t + s * (1 - t)) := by ext <;> simp only [between] <;> grind

theorem holds_exists (p : Point) : ∃ c : Cell, c.Holds p := by
  have h : ∀ a : Rat, (a.floor : Rat) ≤ a ∧ a ≤ a.floor + 1 := fun a =>
    ⟨Rat.floor_le a, by have := Rat.lt_floor_add_one a; rw [cast_succ] at this; exact Rat.le_of_lt this⟩
  exact ⟨⟨p.x.floor, p.y.floor, p.z.floor⟩, h _, h _, h _⟩

/-- A segment from a cell inside `V` to a cell outside `V` passes a point that two such cells share. -/
theorem line_leaves (V : Solid) : ∀ (n : Nat) (p q : Point),
    crossings p.x q.x + crossings p.y q.y + crossings p.z q.z ≤ n →
    ∀ v w : Cell, V v → v.Holds p → ¬ V w → w.Holds q →
      ∃ t, 0 ≤ t ∧ t ≤ 1 ∧ ∃ v w : Cell, V v ∧ ¬ V w ∧ v.Holds (between p q t) ∧ w.Holds (between p q t) := by
  intro n
  induction n with
  | zero =>
    intro p q hn v w hv hp hw hq
    obtain ⟨i, hi⟩ := crossings_zero (a := p.x) (b := q.x) (by omega)
    obtain ⟨j, hj⟩ := crossings_zero (a := p.y) (b := q.y) (by omega)
    obtain ⟨k, hk⟩ := crossings_zero (a := p.z) (b := q.z) (by omega)
    have h1 : (Cell.mk i j k).Holds p := ⟨hi.1, hj.1, hk.1⟩
    have h2 : (Cell.mk i j k).Holds q := ⟨hi.2, hj.2, hk.2⟩
    rcases Classical.em (V ⟨i, j, k⟩) with h | h
    · exact ⟨1, by decide, by decide, ⟨i, j, k⟩, w, h, hw, by rw [between_one]; exact h2, by rw [between_one]; exact hq⟩
    · exact ⟨0, by decide, by decide, v, ⟨i, j, k⟩, hv, h, by rw [between_zero]; exact hp, by rw [between_zero]; exact h1⟩
  | succ n ih =>
    intro p q hn v w hv hp hw hq
    rcases Classical.em (crossings p.x q.x + crossings p.y q.y + crossings p.z q.z ≤ n) with h | h
    · exact ih p q h v w hv hp hw hq
    · -- cut one coordinate at a whole number
      have cut : ∃ t, 0 ≤ t ∧ t ≤ 1 ∧
          crossings p.x (between p q t).x + crossings p.y (between p q t).y + crossings p.z (between p q t).z ≤ n ∧
          crossings (between p q t).x q.x + crossings (between p q t).y q.y + crossings (between p q t).z q.z ≤ n := by
        simp only [between]
        rcases Classical.em (crossings p.x q.x = 0) with hx | hx
        · rcases Classical.em (crossings p.y q.y = 0) with hy | hy
          · obtain ⟨t, h0, h1, h2, h3⟩ := crossings_cut (a := p.z) (b := q.z) (by omega)
            have h4 := crossings_part (a := p.x) (b := q.x) h0 h1
            have h5 := crossings_part (a := p.y) (b := q.y) h0 h1
            exact ⟨t, h0, h1, by omega, by omega⟩
          · obtain ⟨t, h0, h1, h2, h3⟩ := crossings_cut hy
            have h4 := crossings_part (a := p.x) (b := q.x) h0 h1
            have h5 := crossings_part (a := p.z) (b := q.z) h0 h1
            exact ⟨t, h0, h1, by omega, by omega⟩
        · obtain ⟨t, h0, h1, h2, h3⟩ := crossings_cut hx
          have h4 := crossings_part (a := p.y) (b := q.y) h0 h1
          have h5 := crossings_part (a := p.z) (b := q.z) h0 h1
          exact ⟨t, h0, h1, by omega, by omega⟩
      obtain ⟨t, h0, h1, h2, h3⟩ := cut
      obtain ⟨u, hu⟩ := holds_exists (between p q t)
      rcases Classical.em (V u) with h4 | h4
      · obtain ⟨s, k0, k1, a, b, k2, k3, k4, k5⟩ := ih _ q h3 u w h4 hu hw hq
        rw [between_second] at k4 k5
        have h5 := Rat.mul_nonneg k0 (b := 1 - t) (by grind)
        have h6 := Rat.mul_nonneg (a := 1 - s) (b := 1 - t) (by grind) (by grind)
        exact ⟨_, by grind, by grind, a, b, k2, k3, k4, k5⟩
      · obtain ⟨s, k0, k1, a, b, k2, k3, k4, k5⟩ := ih p _ h2 v u hv hp h4 hu
        rw [between_first] at k4 k5
        have h5 := Rat.mul_nonneg k0 h0
        have h6 := Rat.mul_nonneg (a := 1 - s) (b := t) (by grind) h0
        exact ⟨_, h5, by grind, a, b, k2, k3, k4, k5⟩

/-! ## Enclosed voids -/

/-- Two cells share a face. -/
def Touch (b c : Cell) : Prop := (b.x - c.x).natAbs + (b.y - c.y).natAbs + (b.z - c.z).natAbs = 1

instance (b c : Cell) : Decidable (Touch b c) := inferInstanceAs (Decidable (_ = _))

/-- `V` is empty, and every cell next to it belongs to `V` or to the solid `S`. -/
structure Enclosed (S V : Solid) : Prop where
  empty : ∀ c, V c → ¬ S c
  wall : ∀ c b, V c → Touch c b → ¬ V b → S b

theorem holds_close {v w : Cell} {p : Point} (h1 : v.Holds p) (h2 : w.Holds p) :
    (v.x ≤ w.x + 1 ∧ w.x ≤ v.x + 1) ∧ (v.y ≤ w.y + 1 ∧ w.y ≤ v.y + 1) ∧ (v.z ≤ w.z + 1 ∧ w.z ≤ v.z + 1) := by
  have key : ∀ {a b : Int} {r : Rat}, (a : Rat) ≤ r → r ≤ b + 1 → a ≤ b + 1 := fun h1 h2 =>
    cast_le (by rw [cast_succ]; exact Rat.le_trans h1 h2)
  exact ⟨⟨key h1.1.1 h2.1.2, key h2.1.1 h1.1.2⟩, ⟨key h1.2.1.1 h2.2.1.2, key h2.2.1.1 h1.2.1.2⟩,
    ⟨key h1.2.2.1 h2.2.2.2, key h2.2.2.1 h1.2.2.2⟩⟩

/-- No straight line leaves an enclosed void. -/
theorem enclosed_line {S V : Solid} (h : Enclosed S V) {p q : Point} (hl : OpenLine S p q) {v w : Cell}
    (hv : V v) (hp : v.Holds p) (hq : w.Holds q) : V w := by
  refine Classical.byContradiction fun hw => ?_
  obtain ⟨t, h0, h1, a, b, h2, h3, h4, h5⟩ := line_leaves V _ p q (Nat.le_refl _) v w hv hp hw hq
  have hf := hl t h0 h1
  have hc := holds_close h4 h5
  -- change one coordinate at a time
  have step : ∀ c d : Cell, V c → d.Holds (between p q t) → (c = d ∨ Touch c d) → V d := by
    intro c d hc hd hcd
    rcases hcd with rfl | hcd
    · exact hc
    · exact Classical.byContradiction fun hn => hf d hd (h.wall c d hc hcd hn)
  have e : ∀ c d : Cell, (c.x - d.x).natAbs + (c.y - d.y).natAbs + (c.z - d.z).natAbs ≤ 1 → c = d ∨ Touch c d := by
    intro c d hcd
    rcases Nat.lt_or_ge 0 ((c.x - d.x).natAbs + (c.y - d.y).natAbs + (c.z - d.z).natAbs) with h | h
    · right; unfold Touch; omega
    · left; ext <;> omega
  have s1 := step a ⟨b.x, a.y, a.z⟩ h2 ⟨h5.1, h4.2.1, h4.2.2⟩ (e _ _ (by dsimp only; omega))
  have s2 := step _ ⟨b.x, b.y, a.z⟩ s1 ⟨h5.1, h5.2.1, h4.2.2⟩ (e _ _ (by dsimp only; omega))
  exact h3 (step _ b s2 h5 (e _ _ (by dsimp only; omega)))

/-- A broken line that avoids `S` and starts at `p`. -/
def Route (S : Solid) : Point → List Point → Prop
  | _, [] => True
  | p, q :: l => OpenLine S p q ∧ Route S q l

/-- No broken line leaves an enclosed void, however many corners it has. -/
theorem enclosed_route {S V : Solid} (h : Enclosed S V) : ∀ (l : List Point) (p : Point) (v : Cell),
    V v → v.Holds p → Route S p l → ∀ q ∈ l, ∀ w : Cell, w.Holds q → V w
  | [], _, _, _, _, _ => fun _ hq => nomatch hq
  | r :: l, p, v, hv, hp, hr => fun q hq w hw => by
    rcases List.mem_cons.mp hq with rfl | hq
    · exact enclosed_line h hr.1 hv hp hw
    · obtain ⟨u, hu⟩ := holds_exists r
      exact enclosed_route h l r u (enclosed_line h hr.1 hv hp hu) hu hr.2 q hq w hw

/-! ## Seen from far away -/

/-- The point reached from `p` after time `t` with velocity `e`. -/
def ray (p e : Point) (t : Rat) : Point := ⟨p.x + t * e.x, p.y + t * e.y, p.z + t * e.z⟩

/-- Some point of the cell sees infinity: a straight line in a rational direction leads there without
touching `S`. A straight tool that comes from outside must follow such a line. -/
def Seen (S : Solid) (c : Cell) : Prop :=
  ∃ p e : Point, (e.x ≠ 0 ∨ e.y ≠ 0 ∨ e.z ≠ 0) ∧ c.Holds p ∧ ∀ t, 0 ≤ t → Free S (ray p e t)

theorem between_ray (p e : Point) (s t : Rat) : between p (ray p e t) s = ray p e (s * t) := by
  ext <;> simp only [between, ray] <;> grind

theorem seen_line {S : Solid} {p e : Point} (h : ∀ t, 0 ≤ t → Free S (ray p e t)) {t : Rat} (ht : 0 ≤ t) :
    OpenLine S p (ray p e t) := fun s h0 _ => by rw [between_ray]; exact h _ (Rat.mul_nonneg h0 ht)

/-- A line leaves every box. -/
theorem ray_far {p e : Point} (he : e.x ≠ 0 ∨ e.y ≠ 0 ∨ e.z ≠ 0) (N : Nat) :
    ∃ t, 0 ≤ t ∧ ∀ w : Cell, w.Holds (ray p e t) → N < w.x.natAbs ∨ N < w.y.natAbs ∨ N < w.z.natAbs := by
  have key : ∀ a b : Rat, b ≠ 0 → ∃ t, 0 ≤ t ∧ ∀ n : Int, (n : Rat) ≤ a + t * b → a + t * b ≤ n + 1 → N < n.natAbs := by
    intro a b hb
    have ha := sq_nonneg (a + 1 / 2)
    have ha' := sq_nonneg (a - 1 / 2)
    have hN := Quad.natCast_nonneg N
    rcases Std.lt_trichotomy b 0 with h | h | h
    · refine ⟨(a * a + 3 + N) / -b, (le_div_iff (by grind)).mpr (by grind), fun n h1 h2 => ?_⟩
      have h3 : (a * a + 3 + N) / -b * b = -(a * a + 3 + N) := by grind
      rw [h3] at h1 h2
      have : ((n : Int) : Rat) < ((-(N : Int) : Int) : Rat) := by
        rw [Rat.intCast_neg, Rat.intCast_natCast]; grind
      have := cast_lt this; omega
    · exact absurd h hb
    · refine ⟨(a * a + 3 + N) / b, (le_div_iff h).mpr (by grind), fun n h1 h2 => ?_⟩
      have h3 : (a * a + 3 + N) / b * b = a * a + 3 + N := by grind
      rw [h3] at h1 h2
      have : (((N : Int) : Int) : Rat) < ((n : Int) : Rat) := by rw [Rat.intCast_natCast]; grind
      have := cast_lt this; omega
  rcases he with h | h | h
  · obtain ⟨t, h0, h1⟩ := key p.x e.x h
    exact ⟨t, h0, fun w hw => Or.inl (h1 _ hw.1.1 hw.1.2)⟩
  · obtain ⟨t, h0, h1⟩ := key p.y e.y h
    exact ⟨t, h0, fun w hw => Or.inr (Or.inl (h1 _ hw.2.1.1 hw.2.1.2))⟩
  · obtain ⟨t, h0, h1⟩ := key p.z e.z h
    exact ⟨t, h0, fun w hw => Or.inr (Or.inr (h1 _ hw.2.2.1 hw.2.2.2))⟩

/-- All cells of `S` have coordinates between `-N` and `N`. -/
def Within (N : Nat) (S : Solid) : Prop := ∀ c, S c → c.x.natAbs ≤ N ∧ c.y.natAbs ≤ N ∧ c.z.natAbs ≤ N

/-- An enclosed void is seen from nowhere. -/
theorem enclosed_unseen {S V : Solid} (h : Enclosed S V) {N : Nat} (hN : Within N V) {c : Cell} (hc : V c) :
    ¬ Seen S c := fun ⟨p, e, he, hp, hf⟩ => by
  obtain ⟨t, h0, h1⟩ := ray_far (p := p) he N
  obtain ⟨w, hw⟩ := holds_exists (ray p e t)
  have := hN w (enclosed_line h (seen_line hf h0) hc hp hw)
  have := h1 w hw
  omega

end PackingGyroFab
