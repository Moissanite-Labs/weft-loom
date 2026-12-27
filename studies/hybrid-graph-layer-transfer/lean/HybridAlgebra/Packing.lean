import HybridAlgebra.Holonomy
/-
How much must be violated: exact lower bounds from packings of frustrated closed walks.
-/
namespace HybridAlgebra
open Grp

namespace LGraph
variable {V E Γ : Type} [Grp Γ] [DecidableEq Γ] [Enum E] [DecidableEq E] (G : LGraph V E Γ)

instance (φ : V → Γ) (e : E) : Decidable (G.SatEdge φ e) := inferInstanceAs (Decidable (_ = _))

/-- Total cost of the edges that `φ` violates. -/
def violation (c : E → Rat) (φ : V → Γ) : Rat := sum fun e => if G.SatEdge φ e then 0 else c e

/-- Number of edges that `φ` violates. -/
def violated (φ : V → Γ) : Nat := ((Enum.elems : List E).filter fun e => ¬ G.SatEdge φ e).length

/-- A family of closed walks with nontrivial holonomy. -/
structure FrustratedFamily (I : Type) (start : I → V) (walk : I → List (Step E)) : Prop where
  closed : ∀ i, G.IsWalk (start i) (walk i) (start i)
  frustrated : ∀ i, G.hol (walk i) ≠ 1

variable {G}

/-- **Weighted frustration floor.** Give the closed walk `i` a weight `y i ≥ 0` so that no edge
carries more than its cost. Then every potential pays at least the total weight. -/
theorem weighted_floor {I : Type} [Enum I] {start : I → V} {walk : I → List (Step E)}
    (hF : G.FrustratedFamily I start walk) {y : I → Rat} (hy : ∀ i, 0 ≤ y i) {c : E → Rat}
    (hc : ∀ e, (sum fun i => if e ∈ (walk i).map Prod.fst then y i else 0) ≤ c e) (φ : V → Γ) :
    sum y ≤ G.violation c φ := by
  have h1 : (sum fun i => sum fun e =>
        if ¬ G.SatEdge φ e ∧ e ∈ (walk i).map Prod.fst then y i else 0) ≤ G.violation c φ := by
    rw [sum_comm]
    refine sum_le fun e => ?_
    by_cases h : G.SatEdge φ e
    · simp only [h, not_true, false_and, ite_true, ite_false]
      rw [sum_zero]; exact Rat.le_refl
    · simp only [h, not_false_iff, true_and, ite_false]
      exact hc e
  refine Rat.le_trans (sum_le fun i => ?_) h1
  obtain ⟨e, he, hv⟩ := exists_violated_edge (hF.closed i) (hF.frustrated i) φ
  have := le_sum (f := fun e => if ¬ G.SatEdge φ e ∧ e ∈ (walk i).map Prod.fst then y i else 0)
    (fun e => by split <;> first | exact hy i | exact Rat.le_refl) e
  simpa only [hv, he, not_false_iff, true_and, ite_true] using this

omit [DecidableEq E] in
/-- **Frustration floor.** With `k` frustrated closed walks, no two sharing an edge, every potential
violates at least `k` edges. -/
theorem disjoint_floor {k : Nat} {start : Fin k → V} {walk : Fin k → List (Step E)}
    (hF : G.FrustratedFamily (Fin k) start walk)
    (hd : ∀ i j, i ≠ j → ∀ e, e ∈ (walk i).map Prod.fst → e ∉ (walk j).map Prod.fst) (φ : V → Γ) :
    k ≤ G.violated φ := by
  have hex : ∀ i, ∃ e, e ∈ (walk i).map Prod.fst ∧ ¬ G.SatEdge φ e := fun i => by
    obtain ⟨e, he, hv⟩ := exists_violated_edge (hF.closed i) (hF.frustrated i) φ
    exact ⟨e, he, hv⟩
  have hnd : ((Enum.elems : List (Fin k)).map fun i => Classical.choose (hex i)).Nodup := by
    refine nodup_map (fun i j e => ?_) Enum.nodup
    apply Classical.byContradiction
    intro hij
    have h1 := (Classical.choose_spec (hex i)).1
    have h2 := (Classical.choose_spec (hex j)).1
    exact hd i j hij _ h1 (e ▸ h2)
  have := hnd.length_le_of_subset (l₂ := (Enum.elems : List E).filter fun e => ¬ G.SatEdge φ e) (by
    intro e he
    obtain ⟨i, _, rfl⟩ := List.mem_map.1 he
    exact List.mem_filter.2 ⟨Enum.complete _, by simpa using (Classical.choose_spec (hex i)).2⟩)
  rw [List.length_map] at this
  exact Nat.le_trans (Nat.le_of_eq (card_fin k).symm) this

/-- A packing and a potential of equal value certify each other as optimal. -/
theorem floor_tight {I : Type} [Enum I] {start : I → V} {walk : I → List (Step E)}
    (hF : G.FrustratedFamily I start walk) {y : I → Rat} (hy : ∀ i, 0 ≤ y i) {c : E → Rat}
    (hc : ∀ e, (sum fun i => if e ∈ (walk i).map Prod.fst then y i else 0) ≤ c e) {φ : V → Γ}
    (h : G.violation c φ = sum y) : ∀ ψ : V → Γ, G.violation c φ ≤ G.violation c ψ :=
  fun ψ => h ▸ weighted_floor hF hy hc ψ

end LGraph

/-! ### Tight at every `k`: triangles sharing one vertex -/

section Windmill
variable {Γ : Type} [Grp Γ]

/-- `k` triangles through a common center. In each, two edges carry 1 and one edge carries `a`. -/
def windmill (k : Nat) (a : Γ) : LGraph (Option (Fin k × Bool)) (Fin k × Fin 3) Γ where
  src e := if e.2 = 0 then none else if e.2 = 1 then some (e.1, false) else some (e.1, true)
  dst e := if e.2 = 0 then some (e.1, false) else if e.2 = 1 then some (e.1, true) else none
  lab e := if e.2 = 2 then a else 1

/-- The triangle with index `i`. -/
def blade {k : Nat} (i : Fin k) : List ((Fin k × Fin 3) × Bool) :=
  [((i, 0), true), ((i, 1), true), ((i, 2), true)]

theorem windmill_family (k : Nat) {a : Γ} (ha : a ≠ 1) :
    (windmill k a).FrustratedFamily (Fin k) (fun _ => none) blade where
  closed i := ⟨rfl, rfl, rfl, rfl⟩
  frustrated i := by
    show 1 * (1 * (a * 1)) ≠ 1
    rw [one_mul', one_mul', mul_one]; exact ha

theorem windmill_disjoint {k : Nat} (i j : Fin k) (h : i ≠ j) (e : Fin k × Fin 3)
    (hi : e ∈ (blade i).map Prod.fst) : e ∉ (blade j).map Prod.fst := by
  have key : ∀ i, e ∈ (blade i).map Prod.fst → e.1 = i := by
    intro i hi
    simp only [blade, List.map_cons, List.map_nil, List.mem_cons, List.not_mem_nil, or_false] at hi
    rcases hi with rfl | rfl | rfl <;> rfl
  exact fun hj => h ((key i hi).symm.trans (key j hj))

variable [DecidableEq Γ]

theorem windmill_const (k : Nat) {a : Γ} (ha : a ≠ 1) :
    (windmill k a).violated (fun _ => 1) = k := by
  have hs : ∀ e : Fin k × Fin 3, (windmill k a).SatEdge (fun _ => 1) e ↔ e.2 ≠ 2 := by
    intro e
    show inv (1 : Γ) * 1 = (if e.2 = 2 then a else 1) ↔ _
    rw [inv_mul']
    by_cases h : e.2 = 2
    · simp [h, Ne.symm ha]
    · simp [h]
  have h1 : (Enum.elems : List (Fin k × Fin 3)).filter
        (fun e => ¬ (windmill k a).SatEdge (fun _ => 1) e)
      = (Enum.elems : List (Fin k × Fin 3)).filter fun e => decide (e.2 = 2) :=
    List.filter_congr fun e _ => by simp [hs]
  unfold LGraph.violated
  rw [h1]
  apply Nat.le_antisymm
  · have hnd : (((Enum.elems : List (Fin k × Fin 3)).filter fun e => decide (e.2 = 2)).map
        Prod.fst).Nodup := by
      have : ∀ l : List (Fin k × Fin 3), l.Nodup → (∀ e ∈ l, e.2 = 2) → (l.map Prod.fst).Nodup := by
        intro l hl h2
        induction l with
        | nil => simp
        | cons e l ih =>
          rw [List.nodup_cons] at hl
          rw [List.map_cons, List.nodup_cons]
          refine ⟨fun hm => ?_, ih hl.2 fun e' he' => h2 e' (by simp [he'])⟩
          obtain ⟨e', he', h⟩ := List.mem_map.1 hm
          have : e' = e := Prod.ext h ((h2 e' (by simp [he'])).trans (h2 e (by simp)).symm)
          exact hl.1 (this ▸ he')
      exact this _ (Enum.nodup.sublist List.filter_sublist) fun e he => by
        simpa using (List.mem_filter.1 he).2
    have := hnd.length_le_of_subset (l₂ := (Enum.elems : List (Fin k))) fun i _ => Enum.complete i
    rw [List.length_map] at this
    exact Nat.le_trans this (Nat.le_of_eq (card_fin k))
  · have hnd : ((Enum.elems : List (Fin k)).map fun i => (i, (2 : Fin 3))).Nodup :=
      nodup_map (fun _ _ h => (Prod.mk.inj h).1) Enum.nodup
    have := hnd.length_le_of_subset (l₂ := (Enum.elems : List (Fin k × Fin 3)).filter
      fun e => decide (e.2 = 2)) (by
        intro e he
        obtain ⟨i, _, rfl⟩ := List.mem_map.1 he
        exact List.mem_filter.2 ⟨Enum.complete _, by simp⟩)
    rw [List.length_map] at this
    exact Nat.le_trans (Nat.le_of_eq (card_fin k).symm) this

/-- **Tightness for every group and every `k`.** For `a ≠ 1` the windmill with `k` triangles has
minimum violation exactly `k`. -/
theorem windmill_minimum (k : Nat) {a : Γ} (ha : a ≠ 1) :
    (∀ φ, k ≤ (windmill k a).violated φ) ∧ (windmill k a).violated (fun _ => 1) = k :=
  ⟨LGraph.disjoint_floor (windmill_family k ha) windmill_disjoint, windmill_const k ha⟩

end Windmill

/-! ### Where disjoint packing stops being tight -/

/-- Pairs `i < j` of a finite list of vertices, as an edge list. -/
def k4Edges : Fin 6 → Fin 4 × Fin 4 := fun e =>
  match e with
  | 0 => (0, 1) | 1 => (0, 2) | 2 => (0, 3) | 3 => (1, 2) | 4 => (1, 3) | 5 => (2, 3)

/-- The complete graph on four vertices with every label odd. -/
def oddK4 : LGraph (Fin 4) (Fin 6) (Z 2) where
  src e := (k4Edges e).1
  dst e := (k4Edges e).2
  lab _ := z 2 1

/-- Its four triangles. -/
def k4Tri : Fin 4 → List (Fin 6 × Bool) := fun i =>
  match i with
  | 0 => [(0, true), (3, true), (1, false)]
  | 1 => [(0, true), (4, true), (2, false)]
  | 2 => [(1, true), (5, true), (2, false)]
  | 3 => [(3, true), (5, true), (4, false)]

def k4Start : Fin 4 → Fin 4 := fun i => if i = 3 then 1 else 0

instance decIsWalk {V E Γ : Type} [DecidableEq V] (G : LGraph V E Γ) :
    ∀ (u : V) (p : List (E × Bool)) (v : V), Decidable (G.IsWalk u p v)
  | u, [], v => inferInstanceAs (Decidable (u = v))
  | u, s :: p, v => @instDecidableAnd _ _ (inferInstanceAs (Decidable (G.tail s = u)))
      (decIsWalk G (G.head s) p v)

theorem k4_family : oddK4.FrustratedFamily (Fin 4) k4Start k4Tri :=
  ⟨by decide +kernel, by decide +kernel⟩

/-- **Fractional weights are needed.** On the odd complete graph with four vertices, weight one half
on each of the four triangles proves a floor of 2, and two violations suffice. -/
theorem oddK4_minimum :
    (∀ φ, 2 ≤ oddK4.violation (fun _ => 1) φ) ∧
    oddK4.violation (fun _ => 1) (fun v => if v.val < 2 then z 2 0 else z 2 1) = 2 := by
  refine ⟨fun φ => ?_, by decide +kernel⟩
  have h := LGraph.weighted_floor k4_family (y := fun _ => 1 / 2) (fun _ => by decide +kernel)
    (c := fun _ => 1) (by decide +kernel) φ
  have e : sum (fun _ : Fin 4 => (1 / 2 : Rat)) = 2 := by decide +kernel
  rw [e] at h; exact h

/-- Potential on four vertices with value 0 at vertex 0. -/
def pot4 (a b c : Fin 2) : Fin 4 → Z 2 := fun v =>
  if v = 0 then z 2 0 else if v = 1 then ⟨a⟩ else if v = 2 then ⟨b⟩ else ⟨c⟩

/-- However the six edges are split in two, one side is satisfiable. -/
theorem oddK4_split (b0 b1 b2 b3 b4 b5 : Bool) :
    let sel : Fin 6 → Bool := fun e => match e with
      | 0 => b0 | 1 => b1 | 2 => b2 | 3 => b3 | 4 => b4 | 5 => b5
    (∃ a b c, ∀ e, sel e = true → oddK4.SatEdge (pot4 a b c) e) ∨
    (∃ a b c, ∀ e, sel e = false → oddK4.SatEdge (pot4 a b c) e) := by
  revert b0 b1 b2 b3 b4 b5; decide +kernel

/-- **Disjoint packing stops at 1 here.** Any two frustrated closed walks in the odd complete graph
on four vertices share an edge, although every potential violates at least two edges. -/
theorem oddK4_no_disjoint_pair {u v : Fin 4} {p q : List (Fin 6 × Bool)}
    (hp : oddK4.IsWalk u p u) (hq : oddK4.IsWalk v q v) (h1 : oddK4.hol p ≠ 1)
    (h2 : oddK4.hol q ≠ 1) : ∃ e, e ∈ p.map Prod.fst ∧ e ∈ q.map Prod.fst := by
  apply Classical.byContradiction
  intro hn
  let m : Fin 6 → Bool := fun e => decide (e ∈ p.map Prod.fst)
  have hm : ∀ e, (match e with
      | 0 => m 0 | 1 => m 1 | 2 => m 2 | 3 => m 3 | 4 => m 4 | 5 => m 5 : Bool) = m e := by
    intro e
    have : e = 0 ∨ e = 1 ∨ e = 2 ∨ e = 3 ∨ e = 4 ∨ e = 5 := by omega
    rcases this with rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
  rcases oddK4_split (m 0) (m 1) (m 2) (m 3) (m 4) (m 5) with ⟨a, b, c, h⟩ | ⟨a, b, c, h⟩
  · obtain ⟨e, he, hv⟩ := LGraph.exists_violated_edge hp h1 (pot4 a b c)
    exact hv (h e ((hm e).trans (by simpa [m] using he)))
  · obtain ⟨e, he, hv⟩ := LGraph.exists_violated_edge hq h2 (pot4 a b c)
    refine hv (h e ((hm e).trans ?_))
    have : e ∉ p.map Prod.fst := fun hc => hn ⟨e, hc, he⟩
    simpa [m] using this

/-- Number of odd labels met by a walk, modulo 2, when every label is odd: its length modulo 2. -/
theorem hol_all_odd {V E : Type} (s t : E → V) (p : List (E × Bool)) :
    LGraph.hol (⟨s, t, fun _ => z 2 1⟩ : LGraph V E (Z 2)) p = z 2 p.length := by
  induction p with
  | nil => rfl
  | cons a p ih =>
    rw [LGraph.hol_cons, ih]
    have h1 : LGraph.val (⟨s, t, fun _ => z 2 1⟩ : LGraph V E (Z 2)) a = z 2 1 := by
      obtain ⟨e, b⟩ := a; cases b <;> rfl
    rw [h1, List.length_cons]
    show (⟨Fin.ofNat 2 1 + Fin.ofNat 2 p.length⟩ : Z 2) = ⟨Fin.ofNat 2 (p.length + 1)⟩
    congr 1
    apply Fin.ext
    simp [Fin.ofNat, Fin.val_add]
    omega

/-! ### What a coarser label misses -/

/-- Two loops at one vertex and their commutator, labelled in the permutations of three points. -/
def commLoops : LGraph (Fin 1) (Fin 2) S3 := ⟨fun _ => 0, fun _ => 0, fun e => if e = 0 then S3.p021 else S3.p102⟩

/-- **Parity misses it.** The commutator walk has trivial parity but nontrivial holonomy in `S3`. -/
theorem commutator_needs_order :
    let p : List (Fin 2 × Bool) := [(0, true), (1, true), (0, false), (1, false)]
    commLoops.IsWalk 0 p 0 ∧ commLoops.hol p ≠ 1 ∧ S3.sign (commLoops.hol p) = 1 := by
  decide +kernel

end HybridAlgebra
