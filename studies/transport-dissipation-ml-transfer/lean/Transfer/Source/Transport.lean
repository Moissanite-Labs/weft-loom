import Transfer.Source.Potential
/-
Finite optimal transport: duality, complementary slackness, cyclical monotonicity.
-/
namespace EqTransport

/-- A table of fractions with `m` rows and `n` columns. -/
abbrev Grid (m n : Nat) := Fin m → Fin n → Rat

section Plans
variable {m n : Nat}

/-- `p` moves the masses `a` onto the masses `b`. -/
structure IsPlan (a : Vec m) (b : Vec n) (p : Grid m n) : Prop where
  nonneg : ∀ i j, 0 ≤ p i j
  row : ∀ i, sum (p i) = a i
  col : ∀ j, sum (fun i => p i j) = b j

/-- Total cost of a plan. -/
def cost (c p : Grid m n) : Rat := sum fun i => sum fun j => c i j * p i j

/-- No plan with the same marginals is cheaper. -/
def Optimal (c : Grid m n) (a : Vec m) (b : Vec n) (p : Grid m n) : Prop :=
  IsPlan a b p ∧ ∀ q, IsPlan a b q → cost c p ≤ cost c q

/-- Prices that never exceed the cost. -/
def Dual (c : Grid m n) (u : Vec m) (v : Vec n) : Prop := ∀ i j, u i + v j ≤ c i j

/-- Every used pair pays its full cost. -/
def Tight (c p : Grid m n) (u : Vec m) (v : Vec n) : Prop := ∀ i j, 0 < p i j → u i + v j = c i j

/-- Value of a pair of prices. -/
def worth (a : Vec m) (b : Vec n) (u : Vec m) (v : Vec n) : Rat := dot u a + dot v b

/-- The gap between cost and value is a sum of nonnegative terms, one per pair. -/
theorem duality_gap {a : Vec m} {b : Vec n} {p : Grid m n} (hp : IsPlan a b p) (c : Grid m n)
    (u : Vec m) (v : Vec n) :
    cost c p - worth a b u v = sum fun i => sum fun j => (c i j - (u i + v j)) * p i j := by
  have h1 : dot u a = sum fun i => sum fun j => u i * p i j :=
    sum_congr fun i => by rw [mul_sum, hp.row i]
  have h2 : dot v b = sum fun i => sum fun j => v j * p i j := by
    rw [sum_comm]; exact sum_congr fun j => by rw [mul_sum, hp.col j]
  unfold cost worth
  rw [h1, h2, ← sum_add, ← sum_sub]
  exact sum_congr fun i => by rw [← sum_add, ← sum_sub]; exact sum_congr fun j => by grind

/-- **Weak duality.** -/
theorem weak_duality {a : Vec m} {b : Vec n} {p c : Grid m n} (hp : IsPlan a b p) {u : Vec m}
    {v : Vec n} (hd : Dual c u v) : worth a b u v ≤ cost c p := by
  have h := duality_gap hp c u v
  have : 0 ≤ sum fun i => sum fun j => (c i j - (u i + v j)) * p i j :=
    sum_nonneg fun i => sum_nonneg fun j =>
      Rat.mul_nonneg (by have := hd i j; grind) (hp.nonneg i j)
  grind

/-- **Complementary slackness.** Cost and value agree iff every used pair pays its full cost. -/
theorem slackness {a : Vec m} {b : Vec n} {p c : Grid m n} (hp : IsPlan a b p) {u : Vec m} {v : Vec n}
    (hd : Dual c u v) : cost c p = worth a b u v ↔ Tight c p u v := by
  have h := duality_gap hp c u v
  have hn : ∀ i j, 0 ≤ (c i j - (u i + v j)) * p i j := fun i j =>
    Rat.mul_nonneg (by have := hd i j; grind) (hp.nonneg i j)
  constructor
  · intro e i j hij
    rw [e] at h
    have h1 := sum_eq_zero (fun i => sum_nonneg (hn i)) (by grind) i
    have h2 := sum_eq_zero (hn i) h1 j
    rcases Rat.mul_eq_zero.1 h2 with h3 | h3 <;> grind
  · intro ht
    have : sum (fun i => sum fun j => (c i j - (u i + v j)) * p i j) = 0 := by
      refine (sum_congr fun i => (sum_congr fun j => ?_).trans sum_zero).trans sum_zero
      rcases Rat.le_iff_lt_or_eq.1 (hp.nonneg i j) with h1 | h1
      · rw [ht i j h1]; grind
      · rw [← h1]; grind
    grind

/-- Prices with slackness certify optimality. -/
theorem optimal_of_tight {a : Vec m} {b : Vec n} {p c : Grid m n} (hp : IsPlan a b p) {u : Vec m}
    {v : Vec n} (hd : Dual c u v) (ht : Tight c p u v) : Optimal c a b p :=
  ⟨hp, fun q hq => by rw [(slackness hp hd).2 ht]; exact weak_duality hq hd⟩

/-! ### Cyclical monotonicity -/

/-- Extra cost when the source of `p` is sent to the target of `q` instead of its own. -/
def reroute (c : Grid m n) (p q : Fin m × Fin n) : Rat := c p.1 q.2 - c p.1 p.2

/-- **Cyclical monotonicity**: rotating the targets of finitely many used pairs never saves cost. -/
def Monotone (c p : Grid m n) : Prop :=
  ∀ x l, (∀ y ∈ x :: l, 0 < p y.1 y.2) → 0 ≤ loop (reroute c) x l

/-- All pairs of indices. -/
def pairs (m n : Nat) : List (Fin m × Fin n) :=
  (List.finRange m).flatMap fun i => (List.finRange n).map fun j => (i, j)

theorem mem_pairs (x : Fin m × Fin n) : x ∈ pairs m n := by
  exact List.mem_flatMap.2 ⟨x.1, List.mem_finRange _, List.mem_map.2 ⟨x.2, List.mem_finRange _, rfl⟩⟩

theorem walk_support {S : Fin m × Fin n → Prop} {x : Fin m × Fin n} {l : List (Fin m × Fin n)}
    (h : IsWalk (fun x y => S x ∧ S y) x l) : ∀ y ∈ l, S y := by
  induction l generalizing x with
  | nil => simp
  | cons z l ih =>
    intro y hy
    rcases List.mem_cons.1 hy with rfl | hy
    · exact h.1.2
    · exact ih h.2 y hy

theorem support_walk {S : Fin m × Fin n → Prop} {x : Fin m × Fin n} {l : List (Fin m × Fin n)}
    (hx : S x) (h : ∀ y ∈ l, S y) : IsWalk (fun x y => S x ∧ S y) x l := by
  induction l generalizing x with
  | nil => trivial
  | cons z l ih =>
    exact ⟨⟨hx, h z (by simp)⟩, ih (h z (by simp)) fun y hy => h y (by simp [hy])⟩

/-- **From monotone support to prices.** -/
theorem prices_of_monotone {c p : Grid m n} (h : Monotone c p) : ∃ u v, Dual c u v ∧ Tight c p u v := by
  classical
  let S : Fin m × Fin n → Prop := fun x => 0 < p x.1 x.2
  obtain ⟨w, hw⟩ := prices_of_loops (pairs m n) (fun x y => S x ∧ S y) (reroute c)
    (fun x y _ => ⟨mem_pairs x, mem_pairs y⟩) (fun x l hl => by
      have h1 := walk_support hl
      exact h x l fun y hy => h1 y (by grind))
  -- price of a target: cheapest offer from a used pair
  have hv : ∀ j, ∃ y, (∀ x, S x → y ≤ w x + (c x.1 j - c x.1 x.2)) ∧
      ((∃ x, S x) → ∃ x, S x ∧ y = w x + (c x.1 j - c x.1 x.2)) := by
    intro j
    by_cases he : (pairs m n).filter (fun x => S x) = []
    · have hno : ∀ x, ¬ S x := fun x hx => by
        have : x ∈ (pairs m n).filter fun x => S x := by simp [mem_pairs, hx]
        rw [he] at this; exact absurd this (by simp)
      exact ⟨0, fun x hx => absurd hx (hno x), fun ⟨x, hx⟩ => absurd hx (hno x)⟩
    · obtain ⟨x, hx, h1⟩ := exists_min _ he fun x => w x + (c x.1 j - c x.1 x.2)
      exact ⟨_, fun y hy => h1 y (by simp [mem_pairs, hy]), fun _ => ⟨x, by simpa [mem_pairs] using hx, rfl⟩⟩
  let v : Vec n := fun j => Classical.choose (hv j)
  have hv1 : ∀ j, (∀ x, S x → v j ≤ w x + (c x.1 j - c x.1 x.2)) ∧
      ((∃ x, S x) → ∃ x, S x ∧ v j = w x + (c x.1 j - c x.1 x.2)) := fun j => Classical.choose_spec (hv j)
  have hv2 : ∀ x, S x → v x.2 = w x := by
    intro x hx
    have h1 := (hv1 x.2).1 x hx
    obtain ⟨y, hy, h2⟩ := (hv1 x.2).2 ⟨x, hx⟩
    have h3 := hw y x ⟨hy, hx⟩
    unfold reroute at h3
    grind
  -- price of a source: what is left after paying the cheapest target
  have hu : ∀ i, ∃ y, (∀ j, y ≤ c i j - v j) ∧ (0 < n → ∃ j, y = c i j - v j) := by
    intro i
    by_cases hn : 0 < n
    · obtain ⟨j, -, h1⟩ := exists_min _ (finRange_ne_nil hn) fun j => c i j - v j
      exact ⟨_, fun k => h1 k (List.mem_finRange k), fun _ => ⟨j, rfl⟩⟩
    · exact ⟨0, fun j => absurd j.pos hn, fun h => absurd h hn⟩
  let u : Vec m := fun i => Classical.choose (hu i)
  have hu1 : ∀ i, (∀ j, u i ≤ c i j - v j) ∧ (0 < n → ∃ j, u i = c i j - v j) :=
    fun i => Classical.choose_spec (hu i)
  refine ⟨u, v, fun i j => by have := (hu1 i).1 j; grind, fun i j hij => ?_⟩
  have h1 := (hu1 i).1 j
  obtain ⟨k, hk⟩ := (hu1 i).2 j.pos
  have h2 := (hv1 k).1 (i, j) hij
  have h3 := hv2 (i, j) hij
  simp only at h2 h3
  grind

/-! ### Moving mass around a loop -/

/-- The table with a single one at `x`. -/
def unit (x : Fin m × Fin n) (i : Fin m) (j : Fin n) : Rat := if x.1 = i ∧ x.2 = j then 1 else 0

/-- Change of a plan when one unit is moved around a loop of pairs. -/
def shift (x : Fin m × Fin n) (l : List (Fin m × Fin n)) (i : Fin m) (j : Fin n) : Rat :=
  loop (fun y z => unit (y.1, z.2) i j - unit y i j) x l

theorem sum_along {V : Type} {k : Nat} (F : Fin k → V → V → Rat) (a : V) (l : List V) :
    sum (fun i => along (F i) a l) = along (fun x y => sum fun i => F i x y) a l := by
  induction l generalizing a with
  | nil => exact sum_zero
  | cons b l ih => simp only [along]; rw [sum_add, ih]

theorem sum_ite_eq' {k : Nat} (i : Fin k) (f : Fin k → Rat) :
    sum (fun j => if i = j then f j else 0) = f i := by
  rw [← sum_ite_eq i f]
  exact sum_congr fun j => by by_cases h : i = j <;> simp [h, eq_comm]

theorem unit_row (x : Fin m × Fin n) (i : Fin m) :
    sum (unit x i) = if x.1 = i then 1 else 0 := by
  by_cases h : x.1 = i
  · rw [ite_eq_left h, ← sum_ite_eq' x.2 fun _ => 1]
    exact sum_congr fun j => by simp [unit, h]
  · rw [ite_eq_right h, ← sum_zero (n := n)]
    exact sum_congr fun j => by simp [unit, h]

theorem unit_col (x : Fin m × Fin n) (j : Fin n) :
    sum (fun i => unit x i j) = if x.2 = j then 1 else 0 := by
  by_cases h : x.2 = j
  · rw [ite_eq_left h, ← sum_ite_eq' x.1 fun _ => 1]
    exact sum_congr fun i => by simp [unit, h]
  · rw [ite_eq_right h, ← sum_zero (n := m)]
    exact sum_congr fun i => by simp [unit, h]

theorem unit_cost (c : Grid m n) (x : Fin m × Fin n) : cost c (unit x) = c x.1 x.2 := by
  unfold cost
  rw [← sum_ite_eq' x.1 fun i => c i x.2]
  refine sum_congr fun i => ?_
  by_cases h : x.1 = i
  · rw [ite_eq_left h, ← sum_ite_eq' x.2 fun j => c i j]
    exact sum_congr fun j => by by_cases h' : x.2 = j <;> simp [unit, h, h']
  · rw [ite_eq_right h, ← sum_zero (n := n)]
    exact sum_congr fun j => by simp [unit, h]

theorem shift_row (x : Fin m × Fin n) (l : List (Fin m × Fin n)) (i : Fin m) :
    sum (shift x l i) = 0 := by
  unfold shift loop
  rw [sum_along]
  have : (fun y z : Fin m × Fin n => sum fun j => unit (y.1, z.2) i j - unit y i j)
      = fun y z => 0 * (0 : Rat) := by
    funext y z
    rw [sum_sub, unit_row, unit_row]; grind
  rw [this, along_mul]; grind

theorem shift_col (x : Fin m × Fin n) (l : List (Fin m × Fin n)) (j : Fin n) :
    sum (fun i => shift x l i j) = 0 := by
  unfold shift loop
  rw [sum_along]
  have : (fun y z : Fin m × Fin n => sum fun i => unit (y.1, z.2) i j - unit y i j)
      = fun y z => (fun w : Fin m × Fin n => if w.2 = j then (1 : Rat) else 0) z
        - (fun w : Fin m × Fin n => if w.2 = j then (1 : Rat) else 0) y := by
    funext y z
    rw [sum_sub, unit_col, unit_col]
  rw [this]; exact loop_potential _ x l

theorem cost_add_mul (c p q : Grid m n) (e : Rat) :
    cost c (fun i j => p i j + e * q i j) = cost c p + e * cost c q := by
  unfold cost
  rw [← mul_sum, ← sum_add]
  refine sum_congr fun i => ?_
  rw [← mul_sum, ← sum_add]
  exact sum_congr fun j => by grind

theorem cost_add (c p q : Grid m n) :
    cost c (fun i j => p i j + q i j) = cost c p + cost c q := by
  have := cost_add_mul c p q 1
  rw [show (fun i j => p i j + q i j) = fun i j => p i j + 1 * q i j from by funext i j; grind, this]
  grind

theorem cost_sub (c p q : Grid m n) :
    cost c (fun i j => p i j - q i j) = cost c p - cost c q := by
  have := cost_add_mul c p q (-1)
  rw [show (fun i j => p i j - q i j) = fun i j => p i j + -1 * q i j from by funext i j; grind, this]
  grind

/-- Moving one unit around a loop changes the cost by the rerouting sum. -/
theorem shift_cost (c : Grid m n) (x : Fin m × Fin n) (l : List (Fin m × Fin n)) :
    cost c (shift x l) = loop (reroute c) x l := by
  have h : ∀ (l : List (Fin m × Fin n)) (x : Fin m × Fin n),
      cost c (fun i j => along (fun y z => unit (y.1, z.2) i j - unit y i j) x l) =
        along (reroute c) x l := by
    intro l
    induction l with
    | nil =>
      intro x
      refine (sum_congr fun i => (sum_congr fun j => ?_).trans sum_zero).trans sum_zero
      simp only [along]; grind
    | cons y l ih =>
      intro x
      simp only [along]
      rw [cost_add, ih y, cost_sub, unit_cost, unit_cost]; rfl
  exact h _ x

/-- The plan after moving `e` units around a loop. -/
def moved (p : Grid m n) (x : Fin m × Fin n) (l : List (Fin m × Fin n)) (e : Rat) : Grid m n :=
  fun i j => p i j + e * shift x l i j

theorem moved_plan {a : Vec m} {b : Vec n} {p : Grid m n} (hp : IsPlan a b p) {x : Fin m × Fin n}
    {l : List (Fin m × Fin n)} {e : Rat} (h : ∀ i j, 0 ≤ moved p x l e i j) :
    IsPlan a b (moved p x l e) := by
  refine ⟨h, fun i => ?_, fun j => ?_⟩
  · show sum (fun j => p i j + e * shift x l i j) = _
    rw [sum_add, mul_sum, shift_row, hp.row i]; grind
  · show sum (fun i => p i j + e * shift x l i j) = _
    rw [sum_add, mul_sum, shift_col, hp.col j]; grind

theorem moved_cost (c p : Grid m n) (x : Fin m × Fin n) (l : List (Fin m × Fin n)) (e : Rat) :
    cost c (moved p x l e) = cost c p + e * loop (reroute c) x l := by
  unfold moved; rw [cost_add_mul, shift_cost]

/-- Around a loop of used pairs some positive amount can always be moved. -/
theorem exists_amount {p : Grid m n} (h0 : ∀ i j, 0 ≤ p i j) {x : Fin m × Fin n}
    {l : List (Fin m × Fin n)} (hl : ∀ y ∈ x :: l, 0 < p y.1 y.2) :
    ∃ e, 0 < e ∧ ∀ i j, 0 ≤ moved p x l e i j := by
  obtain ⟨z, hz, h1⟩ := exists_min (x :: l) (by simp) fun y => p y.1 y.2
  have hm := hl z hz
  generalize p z.1 z.2 = μ at *
  have hw : IsWalk (fun y z => (0 < p y.1 y.2 ∧ μ ≤ p y.1 y.2) ∧ (0 < p z.1 z.2 ∧ μ ≤ p z.1 z.2)) x
      (l ++ [x]) := support_walk ⟨hl x (by simp), h1 x (by simp)⟩ fun y hy => by
    have : y ∈ x :: l := by simp at hy ⊢; grind
    exact ⟨hl y this, h1 y this⟩
  have hk : (0 : Rat) < ((l ++ [x]).length : Rat) := by
    have : ((0 : Nat) : Rat) < ((l ++ [x]).length : Rat) := Rat.natCast_lt_natCast.2 (by simp)
    simpa using this
  refine ⟨μ / ((l ++ [x]).length : Rat), div_pos hm hk, fun i j => ?_⟩
  have he : 0 < μ / ((l ++ [x]).length : Rat) := div_pos hm hk
  have hu : ∀ y : Fin m × Fin n, 0 ≤ unit y i j := fun y => by unfold unit; split <;> decide
  unfold moved shift loop
  by_cases hij : 0 < p i j ∧ μ ≤ p i j
  · -- a used pair loses at most the amount once per step
    have h2 := along_le (f := fun _ _ => -1) (g := fun y z => unit (y.1, z.2) i j - unit y i j)
      (fun y z _ => by
        have h3 := hu (y.1, z.2)
        have h4 : unit y i j ≤ 1 := by unfold unit; split <;> decide
        grind) hw
    rw [along_const] at h2
    have h3 := mul_le_left h2 (Rat.le_of_lt he)
    have h4 : μ / ((l ++ [x]).length : Rat) * (((l ++ [x]).length : Rat) * -1) = -μ := by
      have := div_mul_self (a := μ) hk; grind
    grind
  · -- any other pair loses nothing
    have h2 := along_le (f := fun _ _ => 0) (g := fun y z => unit (y.1, z.2) i j - unit y i j)
      (fun y z hy => by
        have h3 := hu (y.1, z.2)
        have h4 : unit y i j = 0 := by
          unfold unit; rw [ite_eq_right]; rintro ⟨rfl, rfl⟩; exact hij hy.1
        grind) hw
    rw [along_const] at h2
    have h3 := Rat.mul_nonneg (Rat.le_of_lt he) (show 0 ≤ along _ x (l ++ [x]) by
      refine Rat.le_trans ?_ h2; grind)
    have := h0 i j
    grind

/-- **An optimal plan has cyclically monotone support.** -/
theorem Optimal.monotone {c : Grid m n} {a : Vec m} {b : Vec n} {p : Grid m n} (h : Optimal c a b p) :
    Monotone c p := by
  intro x l hl
  obtain ⟨e, he, h1⟩ := exists_amount h.1.nonneg hl
  have h2 := h.2 _ (moved_plan h.1 h1)
  rw [moved_cost] at h2
  apply Rat.not_lt.1
  intro hn
  have := Rat.mul_lt_mul_of_pos_left hn he
  grind

/-- **Optimality iff cyclical monotonicity.** -/
theorem optimal_iff_monotone {c : Grid m n} {a : Vec m} {b : Vec n} {p : Grid m n}
    (hp : IsPlan a b p) : Optimal c a b p ↔ Monotone c p := by
  refine ⟨Optimal.monotone, fun h => ?_⟩
  obtain ⟨u, v, hd, ht⟩ := prices_of_monotone h
  exact optimal_of_tight hp hd ht

/-- **Optimality iff prices exist** that certify it. -/
theorem optimal_iff_prices {c : Grid m n} {a : Vec m} {b : Vec n} {p : Grid m n} (hp : IsPlan a b p) :
    Optimal c a b p ↔ ∃ u v, Dual c u v ∧ Tight c p u v :=
  ⟨fun h => prices_of_monotone h.monotone, fun ⟨_, _, hd, ht⟩ => optimal_of_tight hp hd ht⟩

/-- Optimality depends only on which pairs are used, not on the amounts. -/
theorem optimal_of_support {c : Grid m n} {a a' : Vec m} {b b' : Vec n} {p q : Grid m n}
    (hp : Optimal c a b p) (hq : IsPlan a' b' q) (h : ∀ i j, 0 < q i j → 0 < p i j) :
    Optimal c a' b' q :=
  (optimal_iff_monotone hq).2 fun x l hl => hp.monotone x l fun y hy => h _ _ (hl y hy)

end Plans

end EqTransport
