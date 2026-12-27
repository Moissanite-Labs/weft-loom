import RigidityCollapse.LinAlg
/-
Bar frameworks: rigidity matrix, trivial motions, self-stresses, and the Maxwell-Calladine count
for every graph, every dimension and every placement.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

/-- A finite graph. Member `e` joins the joints `a e` and `b e`. -/
structure Graph (V ε : Type) where
  a : ε → V
  b : ε → V

section Frameworks
variable {K : Type} [Field K]
variable {V ε δ : Type} [Enum V] [DecidableEq V] [Enum ε] [Enum δ]

/-- Difference of a vector field across member `e`, along axis `c`. -/
def diff (G : Graph V ε) (v : V × δ → K) (e : ε) : δ → K := fun c => v (G.a e, c) - v (G.b e, c)

/-- The rigidity matrix of the placement `p`. Rows are members, columns are joint coordinates. -/
def rig (G : Graph V ε) (p : V × δ → K) : ε → V × δ → K := fun e x =>
  ((if x.1 = G.a e then 1 else 0) - if x.1 = G.b e then 1 else 0) * diff G p e x.2

/-- Row `e` applied to velocities `v` is half the rate of change of the squared length. -/
theorem rig_app (G : Graph V ε) (p v : V × δ → K) (e : ε) :
    app (rig G p) v e = dot (diff G p e) (diff G v e) := by
  show sum (fun x : V × δ => rig G p e x * v x) = _
  rw [sum_prod, sum_comm]
  refine sum_congr fun c => ?_
  rw [sum_congr (g := fun i => (if i = G.a e then diff G p e c * v (i, c) else 0)
    - if i = G.b e then diff G p e c * v (i, c) else 0) fun i => by
      unfold rig; split <;> split <;> grind, sum_sub, sum_ite_eq, sum_ite_eq]
  show _ = diff G p e c * (v (G.a e, c) - v (G.b e, c))
  grind

/-- First-order motions: no member changes its length to first order. -/
def Motion (G : Graph V ε) (p v : V × δ → K) : Prop := Ker (rig G p) v
/-- Self-stresses: the member forces are in balance at every joint. -/
def Stress (G : Graph V ε) (p : V × δ → K) (w : ε → K) : Prop := Ker (tr (rig G p)) w

theorem motion_iff (G : Graph V ε) (p v : V × δ → K) :
    Motion G p v ↔ ∀ e, dot (diff G p e) (diff G v e) = 0 := by
  constructor <;> intro h e
  · rw [← rig_app]; exact h e
  · rw [rig_app]; exact h e

/-- Net force on joint `x.1` along axis `x.2` when member `e` carries force `w e` per unit length. -/
def force (G : Graph V ε) (p : V × δ → K) (w : ε → K) : V × δ → K := app (tr (rig G p)) w

/-- **Virtual work.** Forces of the members against velocities equal member stresses against stretch rates. -/
theorem virtual_work (G : Graph V ε) (p v : V × δ → K) (w : ε → K) :
    dot (force G p w) v = sum fun e => w e * dot (diff G p e) (diff G v e) := by
  rw [force, ← dot_app]; exact sum_congr fun e => by rw [rig_app]

end Frameworks

/-! ### Trivial motions -/

section Trivial
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {V : Type} [Enum V]

/-- Translations plus infinitesimal rotations: `v i = t + W (p i)` with `W` skew. -/
def Triv {d : Nat} (p v : V × Fin d → K) : Prop :=
  ∃ (t : Fin d → K) (W : Fin d → Fin d → K), (∀ a b, W a b = -W b a) ∧
    ∀ i c, v (i, c) = t c + sum fun b => W c b * p (i, b)

theorem triv_subspace {d : Nat} (p : V × Fin d → K) : Subspace (Triv p) where
  zero := ⟨fun _ => 0, fun _ _ => 0, fun _ _ => by grind, fun i c => by
    rw [sum_eq_zero fun b => by grind]; grind⟩
  add := by
    rintro u v ⟨t, W, s, h⟩ ⟨t', W', s', h'⟩
    refine ⟨fun c => t c + t' c, fun a b => W a b + W' a b, fun a b => by grind, fun i c => ?_⟩
    simp only [h, h']
    rw [sum_congr (f := fun b => (W c b + W' c b) * p (i, b))
      (g := fun b => W c b * p (i, b) + W' c b * p (i, b)) fun b => by grind, sum_add]
    grind
  smul := by
    rintro k v ⟨t, W, s, h⟩
    refine ⟨fun c => k * t c, fun a b => k * W a b, fun a b => by grind, fun i c => ?_⟩
    simp only [h]
    rw [sum_congr (f := fun b => k * W c b * p (i, b)) (g := fun b => k * (W c b * p (i, b))) fun b => by grind,
      mul_sum]
    grind

/-- The placement determines the parameters of a trivial motion. -/
def Faithful {d : Nat} (p : V × Fin d → K) : Prop :=
  ∀ (t : Fin d → K) (W : Fin d → Fin d → K), (∀ a b, W a b = -W b a) →
    (∀ i c, (t c + sum fun b => W c b * p (i, b)) = 0) → (∀ c, t c = 0) ∧ ∀ a b, W a b = 0

/-- No hyperplane contains all joints. -/
def Spanning {d : Nat} (p : V × Fin d → K) : Prop :=
  ∀ (s : K) (u : Fin d → K), (∀ i, (s + sum fun b => u b * p (i, b)) = 0) → s = 0 ∧ ∀ b, u b = 0

theorem Spanning.faithful {d : Nat} {p : V × Fin d → K} (h : Spanning p) : Faithful p :=
  fun t W _ e => ⟨fun c => (h (t c) (W c) fun i => e i c).1, fun a => (h (t a) (W a) fun i => e i a).2⟩

/-- Index set of the trivial motions: `(c, c)` is a translation, `(a, b)` with `a < b` a rotation. -/
abbrev Pair (d : Nat) := {x : Fin d × Fin d // x.1 ≤ x.2}

/-- The standard trivial motions. -/
def triv {d : Nat} (p : V × Fin d → K) (k : Pair d) : V × Fin d → K := fun x =>
  if k.1.1 = k.1.2 then (if x.2 = k.1.1 then 1 else 0)
  else (if x.2 = k.1.1 then p (x.1, k.1.2) else 0) - if x.2 = k.1.2 then p (x.1, k.1.1) else 0

/-- A combination of the standard motions, written with a translation and a skew matrix. -/
theorem triv_comb {d : Nat} (p : V × Fin d → K) (g : Fin d × Fin d → K) (i : V) (c : Fin d) :
    (sum fun k : Pair d => g k.1 * triv p k (i, c))
      = g (c, c) + sum fun b => (if c < b then g (c, b) else if b < c then -g (b, c) else 0) * p (i, b) := by
  refine (sum_subtype (fun x : Fin d × Fin d => x.1 ≤ x.2) fun x => g x *
    if x.1 = x.2 then (if c = x.1 then 1 else 0)
    else (if c = x.1 then p (i, x.2) else 0) - if c = x.2 then p (i, x.1) else 0).trans ?_
  rw [sum_prod, sum_congr (g := fun a => (sum fun b => if b = a then (if a = c then g (a, a) else 0) else 0)
      + ((sum fun b => if a = c then (if a < b then g (a, b) * p (i, b) else 0) else 0)
      - sum fun b => if b = c then (if a < b then g (a, b) * p (i, a) else 0) else 0)) fun a => by
    rw [← sum_sub, ← sum_add]
    refine sum_congr fun b => ?_
    by_cases hab : a = b
    · subst hab
      by_cases hc : a = c
      · subst hc; simp; grind
      · have : c ≠ a := fun e => hc e.symm
        simp [hc, this]; grind
    · have hba : b ≠ a := fun e => hab e.symm
      have hlt : a ≤ b ↔ a < b := by omega
      simp only [hab, hba, hlt, ite_false]
      by_cases h1 : a = c <;> by_cases h2 : b = c <;> by_cases h3 : a < b <;>
        simp [h1, h2, h3, eq_comm (a := c)] <;> grind]
  rw [sum_add, sum_sub]
  have e1 : (sum fun a : Fin d => sum fun b : Fin d => if b = a then (if a = c then g (a, a) else 0) else 0)
      = g (c, c) := by
    rw [sum_congr (g := fun a => if a = c then g (a, a) else 0) fun a =>
      sum_ite_eq a fun _ => if a = c then g (a, a) else 0]
    exact sum_ite_eq c fun a => g (a, a)
  have e2 : (sum fun a : Fin d => sum fun b : Fin d => if a = c then (if a < b then g (a, b) * p (i, b) else 0) else 0)
      = sum fun b => if c < b then g (c, b) * p (i, b) else 0 := by
    rw [sum_comm]
    exact sum_congr fun b => sum_ite_eq c fun a => if a < b then g (a, b) * p (i, b) else 0
  have e3 : (sum fun a : Fin d => sum fun b : Fin d => if b = c then (if a < b then g (a, b) * p (i, a) else 0) else 0)
      = sum fun a => if a < c then g (a, c) * p (i, a) else 0 :=
    sum_congr fun a => sum_ite_eq c fun b => if a < b then g (a, b) * p (i, a) else 0
  rw [e1, e2, e3, ← sum_sub]
  refine congrArg (g (c, c) + ·) (sum_congr fun b => ?_)
  by_cases h1 : c < b
  · have : ¬ b < c := by omega
    simp only [h1, this, ite_true, ite_false]; grind
  · by_cases h2 : b < c <;> simp only [h1, h2, ite_true, ite_false] <;> grind

theorem triv_mem {d : Nat} (p : V × Fin d → K) (k : Pair d) : Triv p (triv p k) := by
  have comb : ∀ g : Fin d × Fin d → K, Triv p fun x => sum fun k : Pair d => g k.1 * triv p k x := fun g =>
    ⟨fun c => g (c, c), fun a b => if a < b then g (a, b) else if b < a then -g (b, a) else 0, fun a b => by
      by_cases h1 : a < b
      · have : ¬ b < a := by omega
        simp only [h1, this, ite_true, ite_false]; grind
      · by_cases h2 : b < a <;> simp only [h1, h2, ite_true, ite_false] <;> grind, fun i c => triv_comb p g i c⟩
  have := comb fun x => if x = k.1 then 1 else 0
  rwa [show (fun x => sum fun j : Pair d => (if j.1 = k.1 then 1 else 0) * triv p j x) = triv p k from
    funext fun x => by
      rw [← sum_ite_eq k fun j => triv p j x]
      exact sum_congr fun j => by
        by_cases e : j = k
        · subst e; simp; grind
        · have : j.1 ≠ k.1 := fun h => e (Subtype.ext h)
          simp only [e, this, ite_false]; grind] at this

theorem triv_basis {d : Nat} {p : V × Fin d → K} (hp : Faithful p) : Basis (Triv p) (triv p) := by
  -- extend a coefficient vector on pairs `a ≤ b` to all pairs
  have ext : ∀ c : Pair d → K, ∃ g : Fin d × Fin d → K, c = fun k => g k.1 := fun c =>
    ⟨fun x => if h : x.1 ≤ x.2 then c ⟨x, h⟩ else 0, funext fun k => by simp [k.2]⟩
  refine ⟨triv_mem p, fun c hc k => ?_, ?_⟩
  · obtain ⟨g, rfl⟩ := ext c
    obtain ⟨t0, W0⟩ := hp (fun c => g (c, c)) (fun a b => if a < b then g (a, b) else if b < a then -g (b, a) else 0)
      (fun a b => by
        by_cases h1 : a < b
        · have : ¬ b < a := by omega
          simp only [h1, this, ite_true, ite_false]; grind
        · by_cases h2 : b < a <;> simp only [h1, h2, ite_true, ite_false] <;> grind)
      (fun i c => by rw [← triv_comb p g i c]; exact hc (i, c))
    obtain ⟨⟨a, b⟩, h⟩ := k
    by_cases e : a = b
    · subst e; exact t0 a
    · have := W0 a b
      have l : a < b := by simp at h; omega
      simpa only [l, ite_true] using this
  · rintro v ⟨t, W, s, h⟩
    refine ⟨fun k => (fun x : Fin d × Fin d => if x.1 = x.2 then t x.1 else W x.1 x.2) k.1, fun x => ?_⟩
    obtain ⟨i, c⟩ := x
    rw [triv_comb p (fun x => if x.1 = x.2 then t x.1 else W x.1 x.2) i c, h]
    simp only [ite_true]
    refine congrArg (t c + ·) (sum_congr fun b => ?_)
    by_cases h1 : c < b
    · have : c ≠ b := by omega
      simp only [h1, this, ite_true, ite_false]
    · by_cases h2 : b < c
      · have : b ≠ c := by omega
        simp only [h1, h2, this, ite_true, ite_false]; rw [s c b]
      · have : c = b := by omega
        subst this
        have := s c c
        simp only [h1, ite_false]
        have : W c c = 0 := by grind
        rw [this]

theorem sum_skew {d : Nat} {W : Fin d → Fin d → K} (s : ∀ a b, W a b = -W b a) (u : Fin d → K) :
    (sum fun c => u c * sum fun b => W c b * u b) = 0 := by
  have e : (sum fun c => u c * sum fun b => W c b * u b) = -sum fun c => u c * sum fun b => W c b * u b := by
    rw [← sum_neg]
    rw [sum_congr (g := fun c => sum fun b => u c * (W c b * u b)) fun c => (mul_sum _ _).symm, sum_comm]
    refine sum_congr fun b => ?_
    rw [show -(u b * sum fun c => W b c * u c) = (-u b) * sum fun c => W b c * u c by grind, ← mul_sum]
    exact sum_congr fun c => by rw [s c b]; grind
  grind

/-- A trivial motion keeps the distance of every pair of joints, joined or not. -/
theorem triv_pair {d : Nat} {p v : V × Fin d → K} (h : Triv p v) (i j : V) :
    (sum fun c => (p (i, c) - p (j, c)) * (v (i, c) - v (j, c))) = 0 := by
  obtain ⟨t, W, s, h⟩ := h
  rw [← sum_skew s fun c => p (i, c) - p (j, c)]
  refine sum_congr fun c => ?_
  rw [h, h, sum_congr (f := fun b => W c b * (p (i, b) - p (j, b)))
    (g := fun b => W c b * p (i, b) - W c b * p (j, b)) fun b => by grind, sum_sub]
  grind

theorem motion_subspace {ε : Type} [Enum ε] [DecidableEq V] {d : Nat} (G : Graph V ε) (p : V × Fin d → K) :
    Subspace (Motion G p) := ker_subspace _
theorem stress_subspace {ε : Type} [Enum ε] [DecidableEq V] {d : Nat} (G : Graph V ε) (p : V × Fin d → K) :
    Subspace (Stress G p) := ker_subspace _

theorem triv_motion {ε : Type} [Enum ε] [DecidableEq V] {d : Nat} (G : Graph V ε) {p v : V × Fin d → K}
    (h : Triv p v) : Motion G p v := (motion_iff G p v).2 fun _ => triv_pair h _ _

/-- **Balance of internal forces.** Whatever the member forces are, they have no net force and no net moment:
their work on every trivial motion is zero. -/
theorem force_triv {ε : Type} [Enum ε] [DecidableEq V] {d : Nat} (G : Graph V ε) {p v : V × Fin d → K}
    (w : ε → K) (h : Triv p v) : dot (force G p w) v = 0 := by
  rw [force, ← dot_app, show app (rig G p) v = fun _ => 0 from funext (triv_motion G h), dot_zero]

/-! ### When the count of trivial motions is `d (d + 1) / 2` -/

/-- Two distinct joints are enough in the plane. -/
theorem faithful_plane {p : V × Fin 2 → K} {i j : V} (h : p (i, 0) ≠ p (j, 0) ∨ p (i, 1) ≠ p (j, 1)) :
    Faithful p := by
  intro t W s e
  have a := e i 0; have b := e j 0; have c := e i 1; have f := e j 1
  simp only [sum_fin_succ, sum_fin_zero, show Fin.succ (0 : Fin 1) = 1 from rfl] at a b c f
  have s0 := s 0 0; have s1 := s 1 1; have s01 := s 0 1
  have w : W 0 1 = 0 := by
    rcases h with h | h
    · have : W 0 1 * (p (i, 0) - p (j, 0)) = 0 := by grind
      grind
    · have : W 0 1 * (p (i, 1) - p (j, 1)) = 0 := by grind
      grind
  have w' : ∀ a b, W a b = 0 := by
    intro a b
    match a, b with
    | 0, 0 => grind
    | 0, 1 => exact w
    | 1, 0 => grind
    | 1, 1 => grind
  refine ⟨fun c => ?_, w'⟩
  have := e i c
  rw [sum_eq_zero fun b => by rw [w']; grind] at this
  grind

theorem card_pair (d : Nat) : 2 * card (Pair d) = d * (d + 1) := by
  refine nat_inj (K := Rat) ?_
  have count : ∀ (q : Fin d × Fin d → Prop) [DecidablePred q],
      (nat (card {x // q x}) : Rat) = sum fun x => if q x then 1 else 0 := fun q _ => by
    rw [← sum_subtype q fun _ => (1 : Rat), sum_const]; grind
  have flip : (sum fun x : Fin d × Fin d => if x.1 ≤ x.2 then (1 : Rat) else 0)
      = sum fun x : Fin d × Fin d => if x.2 ≤ x.1 then (1 : Rat) else 0 := by
    rw [sum_prod, sum_prod, sum_comm]
  have total : (sum fun x : Fin d × Fin d => if x.1 ≤ x.2 then (1 : Rat) else 0)
      + (sum fun x : Fin d × Fin d => if x.2 ≤ x.1 then (1 : Rat) else 0) = nat d * nat d + nat d := by
    rw [← sum_add, sum_prod, sum_congr (g := fun a => sum fun b : Fin d => (1 : Rat) + if b = a then 1 else 0)
      fun a => sum_congr fun b => by
        by_cases h1 : a ≤ b <;> by_cases h2 : b ≤ a <;> by_cases h3 : b = a <;>
          simp only [h1, h2, h3, ite_true, ite_false] <;> first | rfl | omega | grind]
    rw [sum_congr (g := fun _ => (nat d + 1 : Rat)) fun a => by
      rw [sum_add, sum_const, card_fin, sum_ite_eq a fun _ => (1 : Rat)]; grind, sum_const, card_fin]
    grind
  rw [nat_mul, nat_mul, count, nat_succ d, show (nat 2 : Rat) = 2 by rw [nat_succ, nat_succ, nat_zero]; grind]
  grind

/-! ### The Maxwell-Calladine count -/

section Count
variable {ε : Type} [Enum ε] [DecidableEq V] {d : Nat}

/-- `m` is the number of independent flexes: the dimension of all motions minus that of the trivial ones. -/
def Flexes (G : Graph V ε) (p : V × Fin d → K) (m : Nat) : Prop :=
  ∃ t k, Dim (Triv p) t ∧ Dim (Motion G p) k ∧ k = t + m

/-- `s` is the number of independent self-stresses. -/
def Stresses (G : Graph V ε) (p : V × Fin d → K) (s : Nat) : Prop := Dim (Stress G p) s

theorem flexes_exist (G : Graph V ε) (p : V × Fin d → K) : ∃ m, Flexes G p m := by
  obtain ⟨t, ht⟩ := exists_dim (triv_subspace p)
  obtain ⟨k, hk⟩ := exists_dim (motion_subspace G p)
  have := dim_mono (triv_subspace p) (motion_subspace G p) (fun v => triv_motion G) ht hk
  exact ⟨k - t, t, k, ht, hk, by omega⟩

theorem stresses_exist (G : Graph V ε) (p : V × Fin d → K) : ∃ s, Stresses G p s :=
  exists_dim (stress_subspace G p)

theorem flexes_unique {G : Graph V ε} {p : V × Fin d → K} {m n : Nat} (hm : Flexes G p m)
    (hn : Flexes G p n) : m = n := by
  obtain ⟨t, k, ht, hk, e⟩ := hm
  obtain ⟨t', k', ht', hk', e'⟩ := hn
  have := dim_unique (triv_subspace p) ht ht'
  have := dim_unique (motion_subspace G p) hk hk'
  omega

theorem stresses_unique {G : Graph V ε} {p : V × Fin d → K} {m n : Nat} (hm : Stresses G p m)
    (hn : Stresses G p n) : m = n := dim_unique (stress_subspace G p) hm hn

/-- **Maxwell-Calladine law, general form.** For every graph, dimension and placement,
`m - s = d |V| - |E| - dim (trivial motions)`. -/
theorem maxwell_calladine_general {G : Graph V ε} {p : V × Fin d → K} {m s t : Nat} (hm : Flexes G p m)
    (hs : Stresses G p s) (ht : Dim (Triv p) t) :
    (m : Int) - s = (d * card V : Nat) - card ε - t := by
  obtain ⟨t', k, ht', hk, e⟩ := hm
  have := dim_unique (triv_subspace p) ht ht'
  have := index_law (rig G p) hk hs
  rw [card_prod, card_fin, Nat.mul_comm] at this
  omega

theorem dim_triv {p : V × Fin d → K} (hp : Faithful p) : Dim (Triv p) (d * (d + 1) / 2) := by
  have := (triv_basis hp).dim
  rwa [show card (Pair d) = d * (d + 1) / 2 by have := card_pair d; omega] at this

/-- **Maxwell-Calladine law.** `m - s = d |V| - |E| - d (d + 1) / 2`. -/
theorem maxwell_calladine {G : Graph V ε} {p : V × Fin d → K} (hp : Faithful p) {m s : Nat}
    (hm : Flexes G p m) (hs : Stresses G p s) :
    (m : Int) - s = (d * card V : Nat) - card ε - (d * (d + 1) / 2 : Nat) :=
  maxwell_calladine_general hm hs (dim_triv hp)

/-- There is a flex exactly when some motion is not trivial. -/
theorem flexes_pos_iff {G : Graph V ε} {p : V × Fin d → K} {m : Nat} (hm : Flexes G p m) :
    0 < m ↔ ∃ v, Motion G p v ∧ ¬ Triv p v := by
  obtain ⟨t, k, ht, hk, e⟩ := hm
  constructor
  · intro h
    refine Classical.byContradiction fun no => ?_
    have := dim_mono (motion_subspace G p) (triv_subspace p)
      (fun v hv => Classical.byContradiction fun n => no ⟨v, hv, n⟩) hk ht
    omega
  · rintro ⟨v, hv, n⟩
    refine Nat.pos_of_ne_zero fun z => n ?_
    subst z; subst e
    exact full_of_dim (triv_subspace p) (motion_subspace G p) (fun v => triv_motion G) ht hk hv

theorem stresses_pos_iff {G : Graph V ε} {p : V × Fin d → K} {s : Nat} (hs : Stresses G p s) :
    0 < s ↔ ∃ w, Stress G p w ∧ ∃ e, w e ≠ 0 := dim_pos_iff (stress_subspace G p) hs

/-! ### Removing one member -/

/-- The graph without its member `none`. -/
def Graph.cut (G : Graph V (Option ε)) : Graph V ε := ⟨fun e => G.a (some e), fun e => G.b (some e)⟩

theorem cut_stress {G : Graph V (Option ε)} {p : V × Fin d → K} {w : Option ε → K} (h : w none = 0) :
    Stress G p w ↔ Stress G.cut p fun e => w (some e) := by
  have : app (tr (rig G p)) w = app (tr (rig G.cut p)) fun e => w (some e) := funext fun x => by
    show sum (fun e => rig G p e x * w e) = _
    rw [sum_option, h]
    show rig G p none x * 0 + sum (fun e => rig G.cut p e x * w (some e)) = sum fun e => rig G.cut p e x * w (some e)
    grind
  unfold Stress Ker; rw [this]

/-- **Cut alternative.** Removing a member either destroys one self-stress and creates no flex, or creates one
flex and destroys no self-stress. The first case holds exactly when some self-stress loads the member. -/
theorem cut_alternative {G : Graph V (Option ε)} {p : V × Fin d → K} {m s m' s' : Nat}
    (hm : Flexes G p m) (hs : Stresses G p s) (hm' : Flexes G.cut p m') (hs' : Stresses G.cut p s') :
    ((∃ w, Stress G p w ∧ w none ≠ 0) ∧ m' = m ∧ s = s' + 1) ∨
      ((¬ ∃ w, Stress G p w ∧ w none ≠ 0) ∧ m' = m + 1 ∧ s = s') := by
  obtain ⟨t, ht⟩ := exists_dim (triv_subspace p)
  have l := maxwell_calladine_general hm hs ht
  have l' := maxwell_calladine_general hm' hs' ht
  rw [card_option] at l
  -- fewer members, more motions
  have mono : m ≤ m' := by
    obtain ⟨t1, k, h1, hk, e⟩ := hm
    obtain ⟨t2, k', h2, hk', e'⟩ := hm'
    have a := dim_unique (triv_subspace p) h1 h2
    have := dim_mono (motion_subspace G p) (motion_subspace G.cut p) (fun v hv e => hv (some e)) hk hk'
    omega
  -- self-stresses of the cut graph are those of `G` that vanish on the member
  have S0 : Subspace fun w => Stress G p w ∧ w none = 0 :=
    ⟨⟨(stress_subspace G p).zero, rfl⟩,
      fun hu hv => ⟨(stress_subspace G p).add hu.1 hv.1, by have := hu.2; have := hv.2; grind⟩,
      fun c v hv => ⟨(stress_subspace G p).smul c hv.1, by have := hv.2; grind⟩⟩
  have h0 : Dim (fun w => Stress G p w ∧ w none = 0) s' := by
    obtain ⟨ι, _, b, c, B⟩ := hs'
    refine ⟨ι, inferInstance, fun i o => o.elim 0 (b i), c, fun i => ⟨(cut_stress rfl).2 (B.mem i), rfl⟩,
      fun c hc => B.indep c fun e => hc (some e), fun w hw => ?_⟩
    obtain ⟨c, hc⟩ := B.span _ ((cut_stress hw.2).1 hw.1)
    refine ⟨c, ?_⟩
    rintro (_ | e)
    · exact hw.2.trans (sum_eq_zero fun i => by show c i * 0 = 0; grind).symm
    · exact hc e
  have le := dim_mono S0 (stress_subspace G p) (fun w hw => hw.1) h0 hs
  by_cases q : ∃ w, Stress G p w ∧ w none ≠ 0
  · refine .inl ⟨q, ?_⟩
    have : s' ≠ s := by
      rintro rfl
      obtain ⟨w, hw, n⟩ := q
      exact n (full_of_dim S0 (stress_subspace G p) (fun w hw => hw.1) h0 hs hw).2
    omega
  · refine .inr ⟨q, ?_⟩
    have := dim_mono (stress_subspace G p) S0
      (fun w hw => ⟨hw, Classical.byContradiction fun n => q ⟨w, hw, n⟩⟩) hs h0
    omega

end Count
end Trivial
end RigidityCollapse
