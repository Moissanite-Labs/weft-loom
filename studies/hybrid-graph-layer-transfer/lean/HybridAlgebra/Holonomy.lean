import HybridAlgebra.Group
/-
Graphs with group labels: potentials, holonomy, and the exact dichotomy between them.
-/
namespace HybridAlgebra
open Grp

/-- A directed multigraph with a group element on every edge. Edges can be walked both ways. -/
structure LGraph (V E Γ : Type) where
  src : E → V
  dst : E → V
  lab : E → Γ

namespace LGraph
variable {V E Γ : Type} [Grp Γ] (G : LGraph V E Γ)

/-- A traversal of an edge: `(e, true)` along its direction, `(e, false)` against it. -/
abbrev Step (E : Type) := E × Bool

def tail (s : Step E) : V := if s.2 then G.src s.1 else G.dst s.1
def head (s : Step E) : V := if s.2 then G.dst s.1 else G.src s.1
/-- Label met along a traversal, inverted when walking backwards. -/
def val (s : Step E) : Γ := if s.2 then G.lab s.1 else inv (G.lab s.1)

/-- `p` is a walk from `u` to `v`. -/
def IsWalk : V → List (Step E) → V → Prop
  | u, [], v => u = v
  | u, s :: p, v => G.tail s = u ∧ IsWalk (G.head s) p v

/-- Holonomy: the ordered product of the labels along a walk. -/
def hol (p : List (Step E)) : Γ := word (p.map G.val)

/-- The constraint on one edge: `φ(u)⁻¹ φ(v) = w(u, v)`. -/
def SatEdge (φ : V → Γ) (e : E) : Prop := inv (φ (G.src e)) * φ (G.dst e) = G.lab e

/-- A potential that satisfies every edge. -/
def Sat (φ : V → Γ) : Prop := ∀ e, G.SatEdge φ e

def Satisfiable : Prop := ∃ φ : V → Γ, G.Sat φ

/-- Reversal of a walk. -/
def rev (p : List (Step E)) : List (Step E) := (p.map fun s => (s.1, !s.2)).reverse

variable {G}

omit [Grp Γ] in
theorem isWalk_append {u v w : V} {p q : List (Step E)} (hp : G.IsWalk u p v) (hq : G.IsWalk v q w) :
    G.IsWalk u (p ++ q) w := by
  induction p generalizing u with
  | nil => cases (show u = v from hp); exact hq
  | cons s p ih => exact ⟨hp.1, ih hp.2⟩

theorem hol_append (p q : List (Step E)) : G.hol (p ++ q) = G.hol p * G.hol q := by
  unfold hol; rw [List.map_append, word_append]

theorem hol_cons (s : Step E) (p : List (Step E)) : G.hol (s :: p) = G.val s * G.hol p := rfl
theorem hol_nil : G.hol ([] : List (Step E)) = 1 := rfl

theorem val_flip (s : Step E) : G.val (s.1, !s.2) = inv (G.val s) := by
  obtain ⟨e, b⟩ := s; cases b
  · exact (inv_inv _).symm
  · rfl

omit [Grp Γ] in
theorem isWalk_rev {u v : V} {p : List (Step E)} (hp : G.IsWalk u p v) : G.IsWalk v (rev p) u := by
  induction p generalizing u with
  | nil => exact Eq.symm hp
  | cons s p ih =>
    have h1 : rev (s :: p) = rev p ++ [(s.1, !s.2)] := by simp [rev]
    rw [h1]
    refine isWalk_append (ih hp.2) ⟨?_, ?_⟩
    · obtain ⟨e, b⟩ := s; cases b <;> rfl
    · rw [← hp.1]; obtain ⟨e, b⟩ := s; cases b <;> rfl

theorem hol_rev (p : List (Step E)) : G.hol (rev p) = inv (G.hol p) := by
  induction p with
  | nil => exact inv_one.symm
  | cons s p ih =>
    have h1 : rev (s :: p) = rev p ++ [(s.1, !s.2)] := by simp [rev]
    rw [h1, hol_append, ih, hol_cons, hol_cons, hol_nil, mul_one, val_flip, inv_mul_rev]

/-- **Transport.** Along a walk whose edges are satisfied, the potential moves by the holonomy. -/
theorem transport {φ : V → Γ} {u v : V} {p : List (Step E)} (hp : G.IsWalk u p v)
    (h : ∀ e ∈ p.map Prod.fst, G.SatEdge φ e) : φ v = φ u * G.hol p := by
  induction p generalizing u with
  | nil => cases (show u = v from hp); exact (mul_one _).symm
  | cons s p ih =>
    have h1 := ih hp.2 fun e he => h e (by simp only [List.map_cons, List.mem_cons]; exact Or.inr he)
    have h2 : φ (G.head s) = φ u * G.val s := by
      have h3 : inv (φ (G.src s.1)) * φ (G.dst s.1) = G.lab s.1 := h s.1 (by simp)
      rw [← hp.1]
      obtain ⟨e, b⟩ := s; cases b
      · show φ (G.src e) = φ (G.dst e) * inv (G.lab e)
        rw [← h3, inv_mul_rev, inv_inv, ← mul_assoc, mul_inv, one_mul']
      · show φ (G.dst e) = φ (G.src e) * G.lab e
        rw [← h3, ← mul_assoc, mul_inv, one_mul']
    rw [h1, h2, hol_cons, mul_assoc]

/-- **Abstain certificate.** One closed walk with nontrivial holonomy rules out every potential. -/
theorem frustrated_of_closed_walk {u : V} {p : List (Step E)} (hp : G.IsWalk u p u)
    (h : G.hol p ≠ 1) : ¬ G.Satisfiable := by
  rintro ⟨φ, hφ⟩
  have h1 := transport hp fun e _ => hφ e
  exact h (mul_left_cancel (a := φ u) (h1.symm.trans (mul_one _).symm))

/-- Local form: every potential breaks an edge of the walk itself. -/
theorem exists_violated_edge {u : V} {p : List (Step E)} (hp : G.IsWalk u p u) (h : G.hol p ≠ 1)
    (φ : V → Γ) : ∃ e ∈ p.map Prod.fst, ¬ G.SatEdge φ e := by
  apply Classical.byContradiction
  intro hn
  have h1 := transport (φ := φ) hp fun e he =>
    Classical.byContradiction fun hc => hn ⟨e, he, hc⟩
  exact h (mul_left_cancel (a := φ u) (h1.symm.trans (mul_one _).symm))

/-- Changing the base point of a closed walk does not change whether it is frustrated. -/
theorem hol_rotate {p q : List (Step E)} : G.hol (p ++ q) = 1 ↔ G.hol (q ++ p) = 1 := by
  rw [hol_append, hol_append]
  have key : ∀ a b : Γ, a * b = 1 → b * a = 1 := fun a b h => by
    rw [← inv_eq_of_mul h, inv_mul']
  exact ⟨key _ _, key _ _⟩

/-- Relabelling by a vertex function (a gauge change) conjugates holonomy by the end values. -/
theorem hol_gauge (g : V → Γ) {u v : V} {p : List (Step E)} (hp : G.IsWalk u p v) :
    LGraph.hol ⟨G.src, G.dst, fun e => inv (g (G.src e)) * G.lab e * g (G.dst e)⟩ p
      = inv (g u) * G.hol p * g v := by
  induction p generalizing u with
  | nil => cases (show u = v from hp); rw [hol_nil, hol_nil, mul_one, inv_mul']
  | cons s p ih =>
    rw [hol_cons, ih hp.2, hol_cons, ← hp.1]
    obtain ⟨e, b⟩ := s
    cases b
    · show inv (inv (g (G.src e)) * G.lab e * g (G.dst e)) * (inv (g (G.src e)) * G.hol p * g v)
        = inv (g (G.dst e)) * (inv (G.lab e) * G.hol p) * g v
      rw [inv_mul_rev, inv_mul_rev, inv_inv]
      simp only [mul_assoc]
      rw [← mul_assoc (g (G.src e)), mul_inv, one_mul']
    · show inv (g (G.src e)) * G.lab e * g (G.dst e) * (inv (g (G.dst e)) * G.hol p * g v)
        = inv (g (G.src e)) * (G.lab e * G.hol p) * g v
      simp only [mul_assoc]
      rw [← mul_assoc (g (G.dst e)), mul_inv, one_mul']

/-! ### Root paths and spanning forests -/

variable (G)

/-- A choice of root and of a walk from the root, for every vertex. -/
structure Frame where
  root : V → V
  path : V → List (Step E)
  walk : ∀ v, G.IsWalk (root v) (path v) v
  edge : ∀ e, root (G.src e) = root (G.dst e)

variable {G}

/-- Fundamental closed walk of an edge: out along the root path, over the edge, and back. -/
def Frame.cycle (F : Frame G) (e : E) : List (Step E) :=
  F.path (G.src e) ++ (e, true) :: rev (F.path (G.dst e))

omit [Grp Γ] in
theorem Frame.cycle_walk (F : Frame G) (e : E) :
    G.IsWalk (F.root (G.src e)) (F.cycle e) (F.root (G.src e)) := by
  refine isWalk_append (F.walk _) ⟨rfl, ?_⟩
  rw [F.edge e]; exact isWalk_rev (F.walk _)

theorem Frame.hol_cycle (F : Frame G) (e : E) :
    G.hol (F.cycle e) = G.hol (F.path (G.src e)) * G.lab e * inv (G.hol (F.path (G.dst e))) := by
  unfold Frame.cycle; rw [hol_append, hol_cons, hol_rev, mul_assoc]; rfl

/-- The potential read off a frame. -/
def Frame.potential (F : Frame G) : V → Γ := fun v => G.hol (F.path v)

/-- The frame potential satisfies an edge exactly when its fundamental holonomy is trivial. -/
theorem Frame.satEdge_iff (F : Frame G) (e : E) :
    G.SatEdge F.potential e ↔ G.hol (F.cycle e) = 1 := by
  rw [F.hol_cycle]
  show inv (G.hol (F.path (G.src e))) * G.hol (F.path (G.dst e)) = G.lab e ↔ _
  constructor
  · intro h; rw [← h, ← mul_assoc, mul_inv, one_mul', mul_inv]
  · intro h
    have : G.hol (F.path (G.src e)) * G.lab e = G.hol (F.path (G.dst e)) :=
      mul_right_cancel (h.trans (mul_inv _).symm)
    rw [← this, ← mul_assoc, inv_mul', one_mul']

variable (G)

/-- Two vertices joined by a walk. -/
def Joined (u v : V) : Prop := ∃ p, G.IsWalk u p v

/-- A spanning forest: every vertex is a root or hangs from its parent by one edge, one level lower,
and the ends of every edge of the graph lie under the same root. -/
structure Forest where
  root : V → V
  depth : V → Nat
  parent : V → Option (Step E)
  top : ∀ v, parent v = none → root v = v ∧ depth v = 0
  link : ∀ v s, parent v = some s →
    G.head s = v ∧ root (G.tail s) = root v ∧ depth (G.tail s) + 1 = depth v
  edge : ∀ e, root (G.src e) = root (G.dst e)

variable {G}

omit [Grp Γ] in
/-- Path from the root along parents, by recursion on the depth. -/
def Forest.climb (T : Forest G) : Nat → V → List (Step E)
  | 0, _ => []
  | n + 1, v => match T.parent v with
    | none => []
    | some s => T.climb n (G.tail s) ++ [s]

omit [Grp Γ] in
theorem Forest.climb_walk (T : Forest G) (n : Nat) (v : V) (h : T.depth v = n) :
    G.IsWalk (T.root v) (T.climb n v) v ∧ (T.climb n v).length = n := by
  induction n generalizing v with
  | zero =>
    cases hp : T.parent v with
    | none => exact ⟨(T.top v hp).1, rfl⟩
    | some s => have := (T.link v s hp).2.2; omega
  | succ n ih =>
    unfold Forest.climb
    cases hp : T.parent v with
    | none => have := (T.top v hp).2; omega
    | some s =>
      obtain ⟨h1, h2, h3⟩ := T.link v s hp
      obtain ⟨h4, h5⟩ := ih (G.tail s) (by omega)
      exact ⟨isWalk_append (h2 ▸ h4) ⟨rfl, h1⟩, by simp [h5]⟩

/-- The frame of a spanning forest. -/
def Forest.frame (T : Forest G) : Frame G where
  root := T.root
  path v := T.climb (T.depth v) v
  walk v := (T.climb_walk _ v rfl).1
  edge := T.edge

/-- `e` is the parent edge of one of its ends. -/
def Forest.IsTree (T : Forest G) (e : E) : Prop :=
  T.parent (G.dst e) = some (e, true) ∨ T.parent (G.src e) = some (e, false)

omit [Grp Γ] in
theorem Forest.path_eq (T : Forest G) {v : V} {s : Step E} (h : T.parent v = some s) :
    T.frame.path v = T.frame.path (G.tail s) ++ [s] := by
  have h3 := (T.link v s h).2.2
  show T.climb (T.depth v) v = T.climb (T.depth (G.tail s)) (G.tail s) ++ [s]
  rw [← h3]
  show (match T.parent v with | none => [] | some s => _) = _
  rw [h]

/-- Tree edges carry no information: their fundamental holonomy is always trivial. -/
theorem Forest.tree_edge_trivial (T : Forest G) {e : E} (h : T.IsTree e) :
    G.hol (T.frame.cycle e) = 1 := by
  rw [Frame.hol_cycle]
  rcases h with h | h
  · rw [T.path_eq h, hol_append, hol_cons, hol_nil, mul_one]
    exact mul_inv _
  · rw [T.path_eq h, hol_append, hol_cons, hol_nil, mul_one]
    show G.hol (T.frame.path (G.dst e)) * inv (G.lab e) * G.lab e * _ = 1
    rw [mul_assoc (G.hol (T.frame.path (G.dst e))), inv_mul', mul_one, mul_inv]

/-- **Fundamental cycles decide.** For any spanning forest, the constraints are satisfiable exactly
when the fundamental cycle of every edge outside the forest has trivial holonomy. -/
theorem satisfiable_iff_fundamental (T : Forest G) :
    G.Satisfiable ↔ ∀ e, ¬ T.IsTree e → G.hol (T.frame.cycle e) = 1 := by
  constructor
  · intro h e _
    apply Classical.byContradiction
    intro hn
    exact frustrated_of_closed_walk (T.frame.cycle_walk e) hn h
  · intro h
    refine ⟨T.frame.potential, fun e => (T.frame.satEdge_iff e).2 ?_⟩
    by_cases ht : T.IsTree e
    · exact T.tree_edge_trivial ht
    · exact h e ht

/-! ### Existence of a shortest-path forest -/

omit [Grp Γ] in
theorem Joined.refl (u : V) : G.Joined u u := ⟨[], rfl⟩
omit [Grp Γ] in
theorem Joined.symm {u v : V} : G.Joined u v → G.Joined v u := fun ⟨p, hp⟩ => ⟨rev p, isWalk_rev hp⟩
omit [Grp Γ] in
theorem Joined.trans {u v w : V} : G.Joined u v → G.Joined v w → G.Joined u w :=
  fun ⟨p, hp⟩ ⟨q, hq⟩ => ⟨p ++ q, isWalk_append hp hq⟩

omit [Grp Γ] in
theorem joined_edge (e : E) : G.Joined (G.src e) (G.dst e) := ⟨[(e, true)], rfl, rfl⟩

omit [Grp Γ] in
/-- A nonempty walk splits off its last traversal. -/
theorem isWalk_last {u v : V} {p : List (Step E)} (hp : G.IsWalk u p v) (hne : p ≠ []) :
    ∃ q s, p = q ++ [s] ∧ G.IsWalk u q (G.tail s) ∧ G.head s = v := by
  induction p generalizing u with
  | nil => exact absurd rfl hne
  | cons s p ih =>
    cases p with
    | nil => exact ⟨[], s, rfl, hp.1.symm, hp.2⟩
    | cons t p =>
      obtain ⟨q, r, h1, h2, h3⟩ := ih hp.2 (by simp)
      exact ⟨s :: q, r, by rw [h1]; rfl, ⟨hp.1, h2⟩, h3⟩

theorem exists_least {p : Nat → Prop} (h : ∃ n, p n) : ∃ n, p n ∧ ∀ m, p m → n ≤ m := by
  obtain ⟨n, hn⟩ := h
  induction n using Nat.strongRecOn with
  | ind n ih =>
    by_cases hc : ∃ m, m < n ∧ p m
    · obtain ⟨m, hm, hpm⟩ := hc; exact ih m hm hpm
    · exact ⟨n, hn, fun m hm => Nat.not_lt.1 fun hlt => hc ⟨m, hlt, hm⟩⟩

omit [Grp Γ] in
/-- Every labelled graph has a spanning forest whose depth is the walking distance to the root. -/
theorem exists_forest (G : LGraph V E Γ) :
    ∃ T : Forest G, ∀ v p, G.IsWalk (T.root v) p v → T.depth v ≤ p.length := by
  let S : Setoid V := ⟨G.Joined, Joined.refl, Joined.symm, Joined.trans⟩
  let root : V → V := fun v => Classical.choose (Quotient.exists_rep (Quotient.mk S v))
  have hroot : ∀ v, G.Joined (root v) v := fun v =>
    Quotient.exact (Classical.choose_spec (Quotient.exists_rep (Quotient.mk S v)))
  have hsame : ∀ u v, G.Joined u v → root u = root v := fun u v h => by
    have : Quotient.mk S u = Quotient.mk S v := Quotient.sound h
    show Classical.choose _ = Classical.choose _
    simp only [this]
  have hex : ∀ v, ∃ n, (∃ p, G.IsWalk (root v) p v ∧ p.length = n) ∧
      ∀ m, (∃ p, G.IsWalk (root v) p v ∧ p.length = m) → n ≤ m := fun v =>
    exists_least (by obtain ⟨p, hp⟩ := hroot v; exact ⟨_, p, hp, rfl⟩)
  let depth : V → Nat := fun v => Classical.choose (hex v)
  have hd1 : ∀ v, ∃ p, G.IsWalk (root v) p v ∧ p.length = depth v := fun v =>
    (Classical.choose_spec (hex v)).1
  have hd2 : ∀ v p, G.IsWalk (root v) p v → depth v ≤ p.length := fun v p hp =>
    (Classical.choose_spec (hex v)).2 _ ⟨p, hp, rfl⟩
  have hpar : ∀ v, ∃ o : Option (Step E), (o = none → root v = v ∧ depth v = 0) ∧
      ∀ s, o = some s → G.head s = v ∧ root (G.tail s) = root v ∧ depth (G.tail s) + 1 = depth v := by
    intro v
    obtain ⟨p, hp, hl⟩ := hd1 v
    by_cases hne : p = []
    · subst hne
      exact ⟨none, fun _ => ⟨hp, hl.symm⟩, fun s h => by cases h⟩
    · obtain ⟨q, s, rfl, h2, h3⟩ := isWalk_last hp hne
      refine ⟨some s, (nomatch ·), fun t ht => ?_⟩
      cases ht
      have hr : root (G.tail s) = root v := hsame _ _ ⟨[s], rfl, h3⟩
      refine ⟨h3, hr, ?_⟩
      have h4 : depth (G.tail s) ≤ q.length := hd2 _ _ (by rw [hr]; exact h2)
      obtain ⟨q', hq', hl'⟩ := hd1 (G.tail s)
      have h5 : depth v ≤ (q' ++ [s]).length :=
        hd2 _ _ (isWalk_append (by rw [← hr]; exact hq') ⟨rfl, h3⟩)
      simp at h5 hl
      omega
  exact ⟨⟨root, depth, fun v => Classical.choose (hpar v),
    fun v => (Classical.choose_spec (hpar v)).1, fun v => (Classical.choose_spec (hpar v)).2,
    fun e => hsame _ _ (joined_edge e)⟩, hd2⟩

/-- **Exact dichotomy (discrete first cohomology).** A potential satisfying every edge exists if and
only if every closed walk has trivial holonomy. -/
theorem satisfiable_iff_holonomy (G : LGraph V E Γ) :
    G.Satisfiable ↔ ∀ u p, G.IsWalk u p u → G.hol p = 1 := by
  constructor
  · intro h u p hp
    exact Classical.byContradiction fun hn => frustrated_of_closed_walk hp hn h
  · intro h
    obtain ⟨T, _⟩ := exists_forest G
    exact (satisfiable_iff_fundamental T).2 fun e _ => h _ _ (T.frame.cycle_walk e)

omit [Grp Γ] in
theorem isWalk_split {u v : V} {p q : List (Step E)} (h : G.IsWalk u (p ++ q) v) :
    ∃ x, G.IsWalk u p x ∧ G.IsWalk x q v := by
  induction p generalizing u with
  | nil => exact ⟨u, rfl, h⟩
  | cons s p ih =>
    obtain ⟨x, h1, h2⟩ := ih h.2
    exact ⟨x, ⟨h.1, h1⟩, h2⟩

/-- A list whose images repeat splits at two entries with the same image. -/
theorem split_of_repeat {A B : Type} (f : A → B) {l : List A} (h : ¬ (l.map f).Nodup) :
    ∃ a s b t c, l = a ++ s :: b ++ t :: c ∧ f s = f t := by
  induction l with
  | nil => exact absurd List.nodup_nil h
  | cons s l ih =>
    by_cases hs : f s ∈ l.map f
    · obtain ⟨t, ht, e⟩ := List.mem_map.1 hs
      obtain ⟨b, c, rfl⟩ := List.append_of_mem ht
      exact ⟨[], s, b, t, c, rfl, e.symm⟩
    · obtain ⟨a, x, b, t, c, e, hf⟩ := ih fun hn => h (by
        rw [List.map_cons, List.nodup_cons]; exact ⟨hs, hn⟩)
      exact ⟨s :: a, x, b, t, c, by rw [e]; rfl, hf⟩

/-- **Short certificates.** Unsatisfiable constraints on `n` vertices always have a frustrated closed
walk of at most `n` steps, with pairwise different starting points of its steps. -/
theorem exists_short_certificate [Enum V] (G : LGraph V E Γ) (h : ¬ G.Satisfiable) :
    ∃ u p, G.IsWalk u p u ∧ G.hol p ≠ 1 ∧ (p.map G.tail).Nodup ∧ p.length ≤ card V := by
  have hex : ∃ n, ∃ u p, G.IsWalk u p u ∧ G.hol p ≠ 1 ∧ p.length = n := by
    apply Classical.byContradiction
    intro hn
    exact h ((satisfiable_iff_holonomy G).2 fun u p hp =>
      Classical.byContradiction fun hc => hn ⟨_, u, p, hp, hc, rfl⟩)
  obtain ⟨n, ⟨u, p, hp, hh, hl⟩, hmin⟩ := exists_least hex
  have hnd : (p.map G.tail).Nodup := by
    apply Classical.byContradiction
    intro hr
    obtain ⟨a, s, b, t, c, rfl, hst⟩ := split_of_repeat G.tail hr
    obtain ⟨y, h0, h3⟩ := isWalk_split hp
    obtain ⟨x, h1, h2⟩ := isWalk_split h0
    have hx : G.tail s = x := h2.1
    have hy : G.tail t = y := h3.1
    have hxy : x = y := by rw [← hx, ← hy, hst]
    subst hxy
    -- either the inner loop or what is left of the walk is frustrated, and both are shorter
    by_cases hi : G.hol (s :: b) = 1
    · have h4 : G.hol (a ++ t :: c) ≠ 1 := by
        intro h5
        apply hh
        rw [hol_append, hol_append, hi, mul_one, ← hol_append, h5]
      have := hmin _ ⟨u, a ++ t :: c, isWalk_append h1 h3, h4, rfl⟩
      simp at this hl; omega
    · have := hmin _ ⟨x, s :: b, h2, hi, rfl⟩
      simp at this hl; omega
  refine ⟨u, p, hp, hh, hnd, ?_⟩
  have := hnd.length_le_of_subset (l₂ := Enum.elems) fun v _ => Enum.complete v
  simpa [card] using this

/-- If every single edge can be given up to satisfy the rest, a frustrated closed walk uses all. -/
theorem uses_every_edge (h : ∀ e, ∃ φ : V → Γ, ∀ e', e' ≠ e → G.SatEdge φ e') {u : V}
    {p : List (Step E)} (hp : G.IsWalk u p u) (hh : G.hol p ≠ 1) (e : E) : e ∈ p.map Prod.fst := by
  obtain ⟨φ, hφ⟩ := h e
  obtain ⟨e', he, hv⟩ := exists_violated_edge hp hh φ
  by_cases heq : e' = e
  · exact heq ▸ he
  · exact absurd (hφ e' heq) hv

/-- The cycle `0 → 1 → … → n → 0` with one nontrivial label, on the closing edge. -/
def ring (n : Nat) (a : Γ) : LGraph (Fin (n + 1)) (Fin (n + 1)) Γ where
  src i := i
  dst i := if h : i.val < n then ⟨i.val + 1, by omega⟩ else 0
  lab i := if i.val < n then 1 else a

/-- **The length bound is optimal.** On the cycle with `n + 1` vertices every frustrated closed walk
has at least `n + 1` steps. -/
theorem ring_needs_all (n : Nat) (a : Γ) {u : Fin (n + 1)} {p : List (Step (Fin (n + 1)))}
    (hp : (ring n a).IsWalk u p u) (hh : (ring n a).hol p ≠ 1) : n + 1 ≤ p.length := by
  have hall := uses_every_edge (G := ring n a) (fun e => ⟨fun v => if v.val ≤ e.val then 1 else inv a, by
    intro i hi
    have hne : i.val ≠ e.val := fun h => hi (Fin.ext h)
    show inv (if i.val ≤ e.val then 1 else inv a) *
      (if ((if h : i.val < n then ⟨i.val + 1, by omega⟩ else 0 : Fin (n + 1))).val ≤ e.val then 1 else inv a)
      = if i.val < n then 1 else a
    by_cases h1 : i.val < n
    · simp only [h1, dite_true, ite_true]
      by_cases h2 : i.val ≤ e.val
      · have h3 : i.val + 1 ≤ e.val := by omega
        simp only [h2, h3, ite_true]; exact inv_mul' _
      · have h3 : ¬ i.val + 1 ≤ e.val := by omega
        simp only [h2, h3, ite_false]; exact inv_mul' _
    · have h2 : ¬ i.val ≤ e.val := by omega
      have h3 : ((0 : Fin (n + 1)).val) ≤ e.val := Nat.zero_le _
      simp only [h1, h2, h3, dite_false, ite_true, ite_false]
      rw [inv_inv, mul_one]⟩) hp hh
  have := (Enum.nodup (α := Fin (n + 1))).length_le_of_subset (l₂ := p.map Prod.fst) fun e _ => hall e
  rw [List.length_map] at this
  exact Nat.le_trans (Nat.le_of_eq (card_fin (n + 1)).symm) this

/-! ### When an answer is entailed -/

/-- A left translate of a solution is a solution, and on joined vertices there are no others. -/
theorem solutions_torsor {φ ψ : V → Γ} (hφ : G.Sat φ) (hψ : G.Sat ψ) {u v : V} (h : G.Joined u v) :
    ψ v * inv (φ v) = ψ u * inv (φ u) := by
  obtain ⟨p, hp⟩ := h
  rw [transport hp fun e _ => hφ e, transport hp fun e _ => hψ e, inv_mul_rev]
  rw [mul_assoc, ← mul_assoc (G.hol p), mul_inv, one_mul']

open Classical in
/-- Exact verdict on the relation between `u` and `v`: the holonomy of a walk between them when the
constraints are satisfiable and the vertices are joined, abstention otherwise. -/
noncomputable def verdict (G : LGraph V E Γ) (u v : V) : Option Γ :=
  if h : G.Satisfiable ∧ G.Joined u v then some (G.hol (Classical.choose h.2)) else none

/-- **Abstention is sound and complete.** For a group with at least two elements, the verdict is
`some g` exactly when the constraints have a solution and all solutions agree on `g`. So it abstains
exactly on contradictory and on undetermined queries. -/
theorem verdict_eq_some_iff (hΓ : ∃ a : Γ, a ≠ 1) (G : LGraph V E Γ) (u v : V) (g : Γ) :
    G.verdict u v = some g ↔ G.Satisfiable ∧ ∀ φ, G.Sat φ → inv (φ u) * φ v = g := by
  classical
  have entail : ∀ (h : G.Joined u v) φ, G.Sat φ → inv (φ u) * φ v = G.hol (Classical.choose h) := by
    intro h φ hφ
    rw [transport (Classical.choose_spec h) fun e _ => hφ e, ← mul_assoc, inv_mul', one_mul']
  unfold verdict
  constructor
  · intro h
    split at h
    · rename_i hc
      cases h
      exact ⟨hc.1, entail hc.2⟩
    · cases h
  · rintro ⟨hs, hall⟩
    obtain ⟨φ, hφ⟩ := hs
    by_cases hj : G.Joined u v
    · rw [dite_eq_left ⟨⟨φ, hφ⟩, hj⟩, ← entail hj φ hφ, hall φ hφ]
    · -- translate the part of the solution that is joined to `v`
      exfalso
      obtain ⟨a, ha⟩ := hΓ
      let ψ : V → Γ := fun x => if G.Joined x v then a * φ x else φ x
      have hψ : G.Sat ψ := by
        intro e
        show inv (ψ (G.src e)) * ψ (G.dst e) = G.lab e
        by_cases h1 : G.Joined (G.src e) v
        · have h2 : G.Joined (G.dst e) v := (joined_edge e).symm.trans h1
          simp only [ψ, h1, h2, ite_true]
          rw [inv_mul_rev, mul_assoc, ← mul_assoc (inv a), inv_mul', one_mul']
          exact hφ e
        · have h2 : ¬ G.Joined (G.dst e) v := fun h => h1 ((joined_edge e).trans h)
          simp only [ψ, h1, h2, ite_false]
          exact hφ e
      have h1 := hall φ hφ
      have h2 := hall ψ hψ
      have h3 : ψ u = φ u := by simp only [ψ, hj, ite_false]
      have h4 : ψ v = a * φ v := by simp only [ψ, Joined.refl v, ite_true]
      rw [h3, h4, ← h1] at h2
      have h5 : a * φ v = 1 * φ v := (mul_left_cancel h2).trans (one_mul' _).symm
      exact ha (mul_right_cancel h5)

end LGraph
end HybridAlgebra
