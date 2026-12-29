import Transfer.Source.Transport
/-
Transport when the cost is a distance (Kantorovich-Rubinstein), distances of graphs, and transport by maps.
-/
namespace EqTransport

section Distance
variable {n : Nat}

/-- The laws of a distance that the theory needs. -/
structure IsMetric (d : Grid n n) : Prop where
  self : ∀ i, d i i = 0
  symm : ∀ i j, d i j = d j i
  triangle : ∀ i j k, d i k ≤ d i j + d j k

theorem IsMetric.nonneg {d : Grid n n} (h : IsMetric d) (i j : Fin n) : 0 ≤ d i j := by
  have h1 := h.triangle i j i
  rw [h.self, h.symm j i] at h1; grind

/-- A potential that never changes by more than the distance. -/
def Lipschitz (d : Grid n n) (f : Vec n) : Prop := ∀ i j, f i - f j ≤ d i j

theorem lipschitz_abs {d : Grid n n} (h : IsMetric d) {f : Vec n} :
    Lipschitz d f ↔ ∀ i j, (f i - f j).abs ≤ d i j := by
  constructor
  · intro hf i j
    have h1 := hf i j
    have h2 := hf j i
    rw [h.symm j i] at h2
    unfold Rat.abs; split <;> grind
  · intro hf i j
    have := hf i j
    have h1 : f i - f j ≤ (f i - f j).abs := by unfold Rat.abs; split <;> grind
    exact Rat.le_trans h1 this

theorem lipschitz_dual {d : Grid n n} {f : Vec n} : Lipschitz d f ↔ Dual d f fun j => -f j :=
  ⟨fun h i j => by have := h i j; grind, fun h i j => by have := h i j; grind⟩

theorem worth_single (a b f : Vec n) : (worth a b f fun j => -f j) = dot f fun i => a i - b i := by
  unfold worth dot; rw [← sum_add]; exact sum_congr fun i => by grind

/-- **Lower bound by one potential.** -/
theorem lipschitz_bound {d : Grid n n} {a b f : Vec n} {p : Grid n n} (hp : IsPlan a b p)
    (hf : Lipschitz d f) : dot f (fun i => a i - b i) ≤ cost d p := by
  rw [← worth_single]; exact weak_duality hp (lipschitz_dual.1 hf)

/-- The bound is attained iff the potential falls by the full distance along every used pair. -/
theorem lipschitz_tight_iff {d : Grid n n} {a b f : Vec n} {p : Grid n n} (hp : IsPlan a b p)
    (hf : Lipschitz d f) :
    cost d p = dot f (fun i => a i - b i) ↔ ∀ i j, 0 < p i j → f i - f j = d i j := by
  rw [← worth_single, slackness hp (lipschitz_dual.1 hf)]
  exact ⟨fun h i j hij => by have := h i j hij; grind, fun h i j hij => by have := h i j hij; grind⟩

/-- **Kantorovich-Rubinstein duality.** For a distance, one potential is enough to certify any optimal
plan. -/
theorem kantorovich_rubinstein {d : Grid n n} (hd : IsMetric d) {a b : Vec n} {p : Grid n n}
    (hp : IsPlan a b p) :
    Optimal d a b p ↔ ∃ f, Lipschitz d f ∧ cost d p = dot f fun i => a i - b i := by
  constructor
  · intro h
    obtain ⟨u, v, h1, h2⟩ := prices_of_monotone h.monotone
    have hf : ∀ i, ∃ y, (∀ j, y ≤ d i j - v j) ∧ (0 < n → ∃ j, y = d i j - v j) := by
      intro i
      obtain ⟨j, -, h3⟩ := exists_min _ (finRange_ne_nil i.pos) fun j => d i j - v j
      exact ⟨_, fun k => h3 k (List.mem_finRange k), fun _ => ⟨j, rfl⟩⟩
    let f : Vec n := fun i => Classical.choose (hf i)
    have hf1 : ∀ i, (∀ j, f i ≤ d i j - v j) ∧ (0 < n → ∃ j, f i = d i j - v j) :=
      fun i => Classical.choose_spec (hf i)
    have hL : Lipschitz d f := by
      intro i j
      obtain ⟨k, hk⟩ := (hf1 j).2 j.pos
      have h3 := (hf1 i).1 k
      have h4 := hd.triangle i j k
      grind
    refine ⟨f, hL, (lipschitz_tight_iff hp hL).2 fun i j hij => ?_⟩
    obtain ⟨k, hk⟩ := (hf1 i).2 i.pos
    have h3 := h2 i j hij
    have h4 := h1 i k
    have h5 := (hf1 j).1 j
    rw [hd.self] at h5
    have := hL i j
    grind
  · rintro ⟨f, hf, e⟩
    refine ⟨hp, fun q hq => ?_⟩
    rw [e]; exact lipschitz_bound hq hf

/-! ### Distances of graphs -/

/-- `d` is the length of a shortest walk, for edges `E` with lengths `len`. -/
structure IsGraphDistance (E : Fin n → Fin n → Prop) (len d : Grid n n) : Prop where
  edge_symm : ∀ i j, E i j → E j i
  len_symm : ∀ i j, len i j = len j i
  len_nonneg : ∀ i j, E i j → 0 ≤ len i j
  self : ∀ i, d i i = 0
  below : ∀ i j l, IsWalk E i (l ++ [j]) → d i j ≤ along len i (l ++ [j])
  attained : ∀ i j, i = j ∨ ∃ l, IsWalk E i (l ++ [j]) ∧ along len i (l ++ [j]) = d i j

theorem along_reverse {E : Fin n → Fin n → Prop} {len : Grid n n} (hs : ∀ i j, len i j = len j i)
    {i j : Fin n} {l : List (Fin n)} (h : IsWalk E i (l ++ [j])) :
    along len j (l.reverse ++ [i]) = along len i (l ++ [j]) := by
  induction l generalizing i with
  | nil => simp only [List.nil_append, List.reverse_nil, along]; rw [hs]
  | cons k l ih =>
    rw [List.reverse_cons, List.append_assoc, List.singleton_append, along_append, ih h.2]
    simp only [List.cons_append, along]; rw [hs k i]; grind

theorem IsGraphDistance.metric {E : Fin n → Fin n → Prop} {len d : Grid n n}
    (h : IsGraphDistance E len d) : IsMetric d := by
  have hle : ∀ i j, d j i ≤ d i j := by
    intro i j
    rcases h.attained i j with rfl | ⟨l, hl, e⟩
    · exact Rat.le_refl
    · rw [← e, ← along_reverse h.len_symm hl]
      exact h.below j i _ (Connected.symm_walk h.edge_symm hl)
  refine ⟨h.self, fun i j => Rat.le_antisymm (hle j i) (hle i j), fun i j k => ?_⟩
  rcases h.attained i j with rfl | ⟨l, hl, e⟩
  · rw [h.self]; grind
  · rcases h.attained j k with rfl | ⟨m, hm, e'⟩
    · rw [h.self]; grind
    · rw [← e, ← e', ← along_append, ← List.cons_append, ← List.append_assoc]
      refine h.below i k _ ?_
      rw [List.append_assoc, List.cons_append, isWalk_append]; exact ⟨hl, hm⟩

/-- On a graph the condition on a potential needs to be checked on edges only. -/
theorem lipschitz_iff_edges {E : Fin n → Fin n → Prop} {len d : Grid n n}
    (h : IsGraphDistance E len d) {f : Vec n} :
    Lipschitz d f ↔ ∀ i j, E i j → f i - f j ≤ len i j := by
  constructor
  · intro hf i j hij
    have h1 := h.below i j [] ⟨hij, trivial⟩
    simp only [List.nil_append, along] at h1
    have := hf i j; grind
  · intro hf i j
    rcases h.attained i j with rfl | ⟨l, hl, e⟩
    · rw [h.self]; grind
    · rw [← e]
      have h1 := along_le (f := fun x y => -f y - -f x) (g := len)
        (fun x y hxy => by have := hf x y hxy; grind) hl
      rw [along_potential fun x => -f x] at h1; grind

/-- A finite test for graph distances: one step never beats the table, and listed walks attain it. -/
theorem graphDistance_of_steps {E : Fin n → Fin n → Prop} {len d : Grid n n}
    (hE : ∀ i j, E i j → E j i) (hs : ∀ i j, len i j = len j i) (h0 : ∀ i j, E i j → 0 ≤ len i j)
    (hd : ∀ i, d i i = 0) (hstep : ∀ i j k, E i j → d i k ≤ len i j + d j k)
    (hw : ∀ i j, i = j ∨ ∃ l, IsWalk E i (l ++ [j]) ∧ along len i (l ++ [j]) = d i j) :
    IsGraphDistance E len d := by
  refine ⟨hE, hs, h0, hd, ?_, hw⟩
  intro i j l
  induction l generalizing i with
  | nil =>
    intro h
    have := hstep i j j h.1
    rw [hd] at this
    simpa only [List.nil_append, along] using this
  | cons k l ih =>
    intro h
    have h1 := hstep i k j h.1
    have h2 := ih k h.2
    simp only [List.cons_append, along]; grind

end Distance

/-! ### Maps -/

section Maps
variable {m n : Nat}

/-- The map `t` sends the masses `a` exactly onto the masses `b`. -/
def Pushes (a : Vec m) (b : Vec n) (t : Fin m → Fin n) : Prop :=
  ∀ j, sum (fun i => if t i = j then a i else 0) = b j

/-- The plan of a map: every source goes to one target. -/
def mapPlan (a : Vec m) (t : Fin m → Fin n) : Grid m n := fun i j => if t i = j then a i else 0

theorem mapPlan_plan {a : Vec m} {b : Vec n} {t : Fin m → Fin n} (ha : ∀ i, 0 ≤ a i)
    (h : Pushes a b t) : IsPlan a b (mapPlan a t) := by
  refine ⟨fun i j => ?_, fun i => sum_ite_eq' (t i) fun _ => a i, h⟩
  unfold mapPlan; split
  · exact ha i
  · exact Rat.le_refl

/-- Total cost of a map. -/
def mapCost (c : Grid m n) (a : Vec m) (t : Fin m → Fin n) : Rat := sum fun i => c i (t i) * a i

theorem mapPlan_cost (c : Grid m n) (a : Vec m) (t : Fin m → Fin n) :
    cost c (mapPlan a t) = mapCost c a t := by
  refine sum_congr fun i => ?_
  rw [← sum_ite_eq' (t i) fun j => c i j * a i]
  exact sum_congr fun j => by unfold mapPlan; by_cases h : t i = j <;> simp [h]

/-- A map is as cheap as an optimal plan iff every source pays exactly the certified prices. -/
theorem map_optimal_iff {c p : Grid m n} {a : Vec m} {b : Vec n} (hp : IsPlan a b p) {u : Vec m}
    {v : Vec n} (hd : Dual c u v) (ht : Tight c p u v) {t : Fin m → Fin n} (h : Pushes a b t) :
    mapCost c a t = cost c p ↔ ∀ i, 0 < a i → u i + v (t i) = c i (t i) := by
  have ha : ∀ i, 0 ≤ a i := fun i => hp.row i ▸ sum_nonneg (hp.nonneg i)
  rw [(slackness hp hd).2 ht, ← mapPlan_cost, slackness (mapPlan_plan ha h) hd]
  constructor
  · intro h1 i hi
    exact h1 i (t i) (by unfold mapPlan; rw [ite_eq_left rfl]; exact hi)
  · intro h1 i j hij
    unfold mapPlan at hij
    by_cases h2 : t i = j
    · subst h2; rw [ite_eq_left rfl] at hij; exact h1 i hij
    · rw [ite_eq_right h2] at hij; exact absurd hij (by decide)

/-- One source and two targets that both need mass: no map exists at all. -/
theorem split_forced {a : Vec 1} {b : Vec 2} (h0 : 0 < b 0) (h1 : 0 < b 1) (t : Fin 1 → Fin 2) :
    ¬ Pushes a b t := by
  intro h
  have e0 := h 0
  have e1 := h 1
  simp only [sum] at e0 e1
  have : t 0 = 0 ∨ t 0 = 1 := by omega
  rcases this with h2 | h2 <;> simp [h2] at e0 e1 <;> grind

/-- **Equal masses, two on each side: splitting never helps.** One of the two pairings is optimal. -/
theorem pairing_suffices (c : Grid 2 2) {e : Rat} {p : Grid 2 2} (hp : IsPlan (fun _ => e) (fun _ => e) p) :
    min (mapCost c (fun _ => e) fun i => i) (mapCost c (fun _ => e) fun i => i.rev) ≤ cost c p := by
  have h00 := hp.nonneg 0 0
  have h01 := hp.nonneg 0 1
  have r0 := hp.row 0
  have r1 := hp.row 1
  have c0 := hp.col 0
  have c1 := hp.col 1
  have e1 : mapCost c (fun _ => e) (fun i => i) = c 0 0 * e + (c 1 1 * e + 0) := rfl
  have e2 : mapCost c (fun _ => e) (fun i => i.rev) = c 0 1 * e + (c 1 0 * e + 0) := rfl
  have e3 : cost c p = (c 0 0 * p 0 0 + (c 0 1 * p 0 1 + 0)) + ((c 1 0 * p 1 0 + (c 1 1 * p 1 1 + 0)) + 0) := rfl
  have s0 : p 0 0 + (p 0 1 + 0) = e := r0
  have s1 : p 1 0 + (p 1 1 + 0) = e := r1
  have s2 : p 0 0 + (p 1 0 + 0) = e := c0
  rw [e1, e2, e3]
  have q1 : p 1 1 = p 0 0 := by grind
  have q2 : p 1 0 = p 0 1 := by grind
  have q3 : e = p 0 0 + p 0 1 := by grind
  rw [q1, q2, q3]
  rcases Rat.le_total (a := c 0 0 + c 1 1) (b := c 0 1 + c 1 0) with h | h
  · have := mul_le_right h h01
    refine Rat.le_trans (b := c 0 0 * (p 0 0 + p 0 1) + (c 1 1 * (p 0 0 + p 0 1) + 0)) (by grind) ?_
    grind
  · have := mul_le_right h h00
    refine Rat.le_trans (b := c 0 1 * (p 0 0 + p 0 1) + (c 1 0 * (p 0 0 + p 0 1) + 0)) (by grind) ?_
    grind

end Maps

end EqTransport
