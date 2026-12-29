/- Path and loss lemmas excerpted from ReversiblePebblingThermo.lean. -/
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false

namespace ReversiblePebblingThermo

/-- Close the open goals in order. -/
local macro "exacts " "[" ts:term,* "]" : tactic => do
  let ts := ts.getElems
  `(tactic| ($[(· exact $ts)];*))

/-! ## 1. The two pebble games -/

/-- Which nodes carry a pebble. -/
abbrev Config := Nat → Bool

def empty : Config := fun _ => false
def single (n : Nat) : Config := fun v => decide (v = n)
def toggle (C : Config) (v : Nat) : Config := fun w => if w = v then !C w else C w

/-- Pebbles on the nodes `1..n`. -/
def count : Nat → Config → Nat
  | 0, _ => 0
  | n + 1, C => count n C + (if C (n + 1) = true then 1 else 0)

/-- A graph on the nodes `1..size`, given by the predecessors of each node. -/
structure Dag where
  size : Nat
  pred : Nat → List Nat

def Dag.IsNode (G : Dag) (v : Nat) : Prop := 1 ≤ v ∧ v ≤ G.size
def Dag.Ready (G : Dag) (C : Config) (v : Nat) : Prop := ∀ u, u ∈ G.pred v → C u = true

/-- No directed cycle: some rank grows along every edge. -/
def Dag.Acyclic (G : Dag) : Prop := ∃ rank : Nat → Nat, ∀ v u, u ∈ G.pred v → rank u < rank v

/-- `Run G s A σ e B`: the moves `σ`, latest first, lead from `A` to `B` with at most `s` pebbles after every
move. A move toggles one node. If all predecessors carry pebbles the move can be undone. Removing a pebble
without them destroys information, and `e` counts these erasures.
Black pebbling allows any `e`. Bennett's reversible game is `e = 0`. -/
inductive Run (G : Dag) (s : Nat) (A : Config) : List Nat → Nat → Config → Prop
  | start : Run G s A [] 0 A
  | move {σ : List Nat} {e : Nat} {B : Config} (v : Nat) : Run G s A σ e B → G.IsNode v → G.Ready B v →
      count G.size (toggle B v) ≤ s → Run G s A (v :: σ) e (toggle B v)
  | erase {σ : List Nat} {e : Nat} {B : Config} (v : Nat) : Run G s A σ e B → G.IsNode v → B v = true →
      ¬ G.Ready B v → count G.size (toggle B v) ≤ s → Run G s A (v :: σ) (e + 1) (toggle B v)

/-- The path `1 → 2 → ... → n`. -/
def path (n : Nat) : Dag := ⟨n, fun v => if v ≤ 1 then [] else [v - 1]⟩

theorem toggle_same (C : Config) (v : Nat) : toggle C v v = !C v := by simp [toggle]
theorem toggle_ne (C : Config) {v w : Nat} (h : w ≠ v) : toggle C v w = C w := by simp [toggle, h]
theorem toggle_toggle (C : Config) (v : Nat) : toggle (toggle C v) v = C := by
  funext w; by_cases h : w = v <;> simp [toggle, h]
theorem toggle_comm (C : Config) (v w : Nat) : toggle (toggle C v) w = toggle (toggle C w) v := by
  funext x; by_cases h : x = v <;> by_cases k : x = w <;> simp_all [toggle]

theorem count_congr {C D : Config} : ∀ {n : Nat}, (∀ v, 1 ≤ v → v ≤ n → C v = D v) → count n C = count n D
  | 0, _ => rfl
  | n + 1, h => by
    simp only [count]
    rw [count_congr fun v a b => h v a (by omega), h (n + 1) (by omega) (by omega)]

theorem count_empty (n : Nat) : count n empty = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp [count, ih, empty]

theorem count_place {C : Config} {v : Nat} (h : C v = false) : ∀ {n : Nat}, 1 ≤ v → v ≤ n →
    count n (toggle C v) = count n C + 1
  | 0, a, b => by omega
  | n + 1, a, b => by
    simp only [count]
    by_cases k : v = n + 1
    · subst k
      have : count n (toggle C (n + 1)) = count n C := count_congr fun w _ q => toggle_ne C (by omega)
      rw [toggle_same, h, this]
      simp
    · rw [count_place h a (by omega), toggle_ne C (by omega)]; omega

theorem count_remove {C : Config} {v n : Nat} (h : C v = true) (a : 1 ≤ v) (b : v ≤ n) :
    count n (toggle C v) + 1 = count n C := by
  have := count_place (C := toggle C v) (v := v) (n := n) (by rw [toggle_same, h]; rfl) a b
  rw [toggle_toggle] at this; omega

theorem count_zero {C : Config} : ∀ {n : Nat}, count n C = 0 → ∀ v, 1 ≤ v → v ≤ n → C v = false
  | 0, _, v, a, b => by omega
  | n + 1, h, v, a, b => by
    simp only [count] at h
    by_cases k : v = n + 1
    · subst k; cases q : C (n + 1) <;> simp_all
    · exact count_zero (n := n) (C := C) (by omega) v a (by omega)

theorem count_single {n v : Nat} (a : 1 ≤ v) (b : v ≤ n) : count n (single v) = 1 := by
  have : single v = toggle empty v := by
    funext w; by_cases h : w = v <;> simp [toggle, single, empty, h]
  rw [this, count_place rfl a b, count_empty]

theorem empty_toggle (v : Nat) : toggle empty v = single v := by
  funext w; by_cases h : w = v <;> simp [toggle, single, empty, h]

section Runs
variable {G : Dag} {s v : Nat} {A B D : Config} {σ ρ : List Nat} {e f : Nat}

theorem Run.trans (h : Run G s A σ e B) (k : Run G s B ρ f D) : Run G s A (ρ ++ σ) (e + f) D := by
  induction k with
  | start => exact h
  | move v _ a b c ih => exact .move v ih a b c
  | erase v _ a b c d ih => exact .erase v ih a b c d

theorem Run.mono {t : Nat} (h : Run G s A σ e B) (k : s ≤ t) : Run G t A σ e B := by
  induction h with
  | start => exact .start
  | move v _ a b c ih => exact .move v ih a b (Nat.le_trans c k)
  | erase v _ a b c d ih => exact .erase v ih a b c (Nat.le_trans d k)

theorem Run.capacity (h : Run G s A σ e B) (k : count G.size A ≤ s) : count G.size B ≤ s := by
  cases h with
  | start => exact k
  | move v _ _ _ c => exact c
  | erase v _ _ _ _ d => exact d

/-- Nodes outside the graph never change. -/
theorem Run.outside (h : Run G s A σ e B) {w : Nat} (k : ¬ G.IsNode w) : B w = A w := by
  induction h with
  | start => rfl
  | move v _ a _ _ ih => rw [toggle_ne _ (fun q => k (by rw [q]; exact a)), ih]
  | erase v _ a _ _ _ ih => rw [toggle_ne _ (fun q => k (by rw [q]; exact a)), ih]

theorem Run.nodes (h : Run G s A σ e B) : ∀ v, v ∈ σ → G.IsNode v := by
  induction h with
  | start => intro v hv; cases hv
  | move v _ a _ _ ih => intro w hw; rcases List.mem_cons.1 hw with rfl | q; exacts [a, ih w q]
  | erase v _ a _ _ _ ih => intro w hw; rcases List.mem_cons.1 hw with rfl | q; exacts [a, ih w q]

theorem Dag.Acyclic.irrefl (h : G.Acyclic) (v : Nat) : v ∉ G.pred v := by
  obtain ⟨rank, h⟩ := h; intro k; exact Nat.lt_irrefl _ (h v v k)

theorem ready_toggle (h : v ∉ G.pred v) : G.Ready (toggle B v) v ↔ G.Ready B v := by
  constructor
  · intro k u hu; have := k u hu; rwa [toggle_ne _ (fun q => h (by subst q; exact hu))] at this
  · intro k u hu; rw [toggle_ne _ (fun q => h (by subst q; exact hu))]; exact k u hu

/-- A run without erasures can be played backwards. -/
theorem Run.reverse (hG : G.Acyclic) (h : Run G s A σ e B) (z : e = 0) (k : count G.size A ≤ s) :
    Run G s B σ.reverse 0 A := by
  induction h with
  | start => exact .start
  | @move σ e B v h a b c ih =>
    have one : Run G s (toggle B v) [v] 0 (toggle (toggle B v) v) :=
      .move v .start a ((ready_toggle (hG.irrefl v)).2 b) (by rw [toggle_toggle]; exact h.capacity k)
    rw [toggle_toggle] at one
    simpa using one.trans (ih z)
  | erase => omega

/-- A run can be cut at any point. -/
theorem Run.split {σ₁ σ₂ : List Nat} (h : Run G s A (σ₂ ++ σ₁) e B) :
    ∃ e₁ e₂ D, e = e₁ + e₂ ∧ Run G s A σ₁ e₁ D ∧ Run G s D σ₂ e₂ B := by
  induction σ₂ generalizing e B with
  | nil => exact ⟨e, 0, B, rfl, h, .start⟩
  | cons v σ₂ ih =>
    cases h with
    | move _ h a b c => 
      obtain ⟨e₁, e₂, D, q, h₁, h₂⟩ := ih h
      exact ⟨e₁, e₂, D, q, h₁, .move v h₂ a b c⟩
    | erase _ h a b c d =>
      obtain ⟨e₁, e₂, D, q, h₁, h₂⟩ := ih h
      exact ⟨e₁, e₂ + 1, D, by omega, h₁, .erase v h₂ a b c d⟩
end Runs

theorem path_acyclic (n : Nat) : (path n).Acyclic :=
  ⟨id, fun v u h => by simp only [path] at h; split at h <;> simp_all; omega⟩

theorem ready_path {n v : Nat} {C : Config} : (path n).Ready C v ↔ v ≤ 1 ∨ C (v - 1) = true := by
  unfold Dag.Ready path
  by_cases h : v ≤ 1 <;> simp [h]

/-! ## 2. The exact law between pebbles and erasures

`Tower s e L` describes how the pebbles `L`, latest first, could have been put down one at a time: the pebble
placed on top of `k` others stands at most `(f + 2) * 2 ^ (s - k - 2)` above some earlier pebble or the input,
and the credits `f` add up to at most `e`. Every run keeps such a description alive. -/

inductive Tower (s : Nat) : Nat → List Nat → Prop
  | nil {e : Nat} : Tower s e []
  | cons {e e' : Nat} {L : List Nat} (f p v : Nat) : Tower s e L → e + f ≤ e' → v ∉ L → (p = 0 ∨ p ∈ L) → p < v →
      L.length + 1 ≤ s → 2 * (v - p) ≤ (f + 2) * 2 ^ (s - (L.length + 1)) → Tower s e' (v :: L)

theorem two_pow_step {s k : Nat} (h : k + 1 ≤ s) : 2 ^ (s - k) = 2 * 2 ^ (s - (k + 1)) := by
  rw [show s - k = (s - (k + 1)) + 1 by omega, Nat.pow_succ]; omega

theorem Tower.mono {s e e' : Nat} {L : List Nat} (h : Tower s e L) (k : e ≤ e') : Tower s e' L := by
  cases h with
  | nil => exact .nil
  | cons f p v h a b c d q r => exact .cons f p v h (by omega) b c d q r

/-- Put `c` in the place of a lower pebble `v`; costs one erasure credit. -/
theorem Tower.replace {s e : Nat} {L : List Nat} (h : Tower s e L) : ∀ {v c f : Nat}, v ∈ L → v < c →
    (∀ x, x ∈ L → ¬ (v < x ∧ x ≤ c)) → L.length + 1 ≤ s → 2 * (c - v) ≤ (f + 2) * 2 ^ (s - (L.length + 1)) →
    ∃ L', Tower s (e + f + 1) L' ∧ L'.length = L.length ∧ ∀ x, x ∈ L' ↔ (x = c ∨ (x ∈ L ∧ x ≠ v)) := by
  induction h with
  | nil => intro v c f hv; cases hv
  | @cons e e' M f₁ p d hM he hd hp hpd hl hb ih =>
    intro v c f hv hvc hx hs hg
    simp only [List.length_cons] at hs hg
    have hP := two_pow_step hs
    have hcM : c ∉ M := fun q => hx c (List.mem_cons_of_mem _ q) ⟨hvc, Nat.le_refl c⟩
    have hcd : c ≠ d := fun q => hx c (by rw [q]; exact List.mem_cons_self) ⟨hvc, Nat.le_refl c⟩
    generalize 2 ^ (s - (M.length + 1 + 1)) = P at *
    rw [hP] at hb
    simp only [Nat.add_mul] at hb hg
    by_cases hdv : v = d
    · subst hdv
      refine ⟨c :: M, .cons (f₁ + f + 1) p c hM (by omega) hcM hp (by omega) hl ?_, rfl, ?_⟩
      · rw [hP]; simp only [Nat.add_mul]
        have : f * (2 * P) = 2 * (f * P) := by rw [Nat.mul_left_comm]
        omega
      · intro x; simp only [List.mem_cons]
        constructor
        · rintro (q | q)
          · exact .inl q
          · exact .inr ⟨.inr q, fun k => hd (k ▸ q)⟩
        · rintro (q | ⟨q | q, k⟩)
          · exact .inl q
          · exact absurd q k
          · exact .inr q
    · have hvM : v ∈ M := by rcases List.mem_cons.1 hv with q | q; exacts [absurd q hdv, q]
      obtain ⟨M', t, len, mem⟩ := ih hvM hvc (fun x q => hx x (List.mem_cons_of_mem _ q)) (by omega)
        (f := f) (by rw [hP]; simp only [Nat.add_mul]; have : f * (2 * P) = 2 * (f * P) := by rw [Nat.mul_left_comm]
                     omega)
      have hdn : d ∉ M' := by rw [mem]; rintro (q | q); exacts [hcd q.symm, hd q.1]
      have out : ∀ x, x ∈ d :: M' ↔ (x = c ∨ (x ∈ d :: M ∧ x ≠ v)) := by
        intro x; simp only [List.mem_cons, mem]
        constructor
        · rintro (q | q | q)
          · exact .inr ⟨.inl q, by omega⟩
          · exact .inl q
          · exact .inr ⟨.inr q.1, q.2⟩
        · rintro (q | ⟨q | q, k⟩)
          · exact .inr (.inl q)
          · exact .inl q
          · exact .inr (.inr ⟨q, k⟩)
      by_cases hpv : p = v
      · have : c < d := by
          have := hx d List.mem_cons_self
          omega
        refine ⟨d :: M', .cons f₁ c d t (by omega) hdn (.inr ((mem c).2 (.inl rfl))) this (by omega) ?_, by simp [len], out⟩
        rw [len, hP]; simp only [Nat.add_mul]; omega
      · refine ⟨d :: M', .cons f₁ p d t (by omega) hdn ?_ hpd (by omega) ?_, by simp [len], out⟩
        · rcases hp with q | q
          · exact .inl q
          · exact .inr ((mem p).2 (.inr ⟨q, hpv⟩))
        · rw [len, hP]; simp only [Nat.add_mul]; omega

/-- Remove any pebble; costs one erasure credit. -/
theorem Tower.delete {s e : Nat} {L : List Nat} (h : Tower s e L) : ∀ {v : Nat}, v ∈ L →
    ∃ L', Tower s (e + 1) L' ∧ L'.length + 1 = L.length ∧ ∀ x, x ∈ L' ↔ (x ∈ L ∧ x ≠ v) := by
  induction h with
  | nil => intro v hv; cases hv
  | @cons e e' M f p c hM he hc hp hpc hl hb ih =>
    intro v hv
    by_cases hcv : v = c
    · subst hcv
      refine ⟨M, hM.mono (by omega), rfl, fun x => ?_⟩
      simp only [List.mem_cons]
      constructor
      · intro q; exact ⟨.inr q, fun k => hc (k ▸ q)⟩
      · rintro ⟨q | q, k⟩; exacts [absurd q k, q]
    · have hvM : v ∈ M := by rcases List.mem_cons.1 hv with q | q; exacts [absurd q hcv, q]
      by_cases direct : p = v ∧ ∀ x, x ∈ M → ¬ (v < x ∧ x < c)
      · obtain ⟨rfl, none⟩ := direct
        obtain ⟨L', t, len, mem⟩ := hM.replace hvM hpc
          (fun x q k => none x q ⟨k.1, by have : x ≠ c := fun z => hc (z ▸ q)
                                          omega⟩) hl hb
        refine ⟨L', t.mono (by omega), by simp [len], fun x => ?_⟩
        rw [mem, List.mem_cons]
        constructor
        · rintro (q | q)
          · exact ⟨.inl q, by omega⟩
          · exact ⟨.inr q.1, q.2⟩
        · rintro ⟨q | q, k⟩; exacts [.inl q, .inr ⟨q, k⟩]
      · obtain ⟨M', t, len, mem⟩ := ih hvM
        have base : ∃ p', (p' = 0 ∨ p' ∈ M') ∧ p' < c ∧ p ≤ p' := by
          by_cases hpv : p = v
          · have : ∃ x, x ∈ M ∧ v < x ∧ x < c := by
              refine Classical.byContradiction fun no => direct ⟨hpv, fun x q k => no ⟨x, q, k⟩⟩
            obtain ⟨x, q, k₁, k₂⟩ := this
            exact ⟨x, .inr ((mem x).2 ⟨q, by omega⟩), k₂, by omega⟩
          · refine ⟨p, ?_, hpc, Nat.le_refl p⟩
            rcases hp with q | q
            · exact .inl q
            · exact .inr ((mem p).2 ⟨q, hpv⟩)
        obtain ⟨p', hp', hlt, hle⟩ := base
        have hP := two_pow_step hl
        refine ⟨c :: M', .cons f p' c t (by omega) (fun q => hc ((mem c).1 q).1) hp' hlt (by omega) ?_, by simp [len], ?_⟩
        · rw [len, hP]
          generalize 2 ^ (s - (M.length + 1)) = P at *
          simp only [Nat.add_mul] at hb ⊢
          have : f * (2 * P) = 2 * (f * P) := by rw [Nat.mul_left_comm]
          omega
        · intro x; simp only [List.mem_cons, mem]
          constructor
          · rintro (q | q); exacts [⟨.inl q, by omega⟩, ⟨.inr q.1, q.2⟩]
          · rintro ⟨q | q, k⟩; exacts [.inl q, .inr ⟨q, k⟩]

/-- Remove a pebble that has support close below; free of charge. -/
theorem Tower.undo {s e : Nat} {L : List Nat} (h : Tower s e L) : ∀ {v p : Nat}, v ∈ L → (p = 0 ∨ p ∈ L) → p < v →
    v - p ≤ 2 ^ (s - L.length) →
    ∃ L', Tower s e L' ∧ L'.length + 1 = L.length ∧ ∀ x, x ∈ L' ↔ (x ∈ L ∧ x ≠ v) := by
  induction h with
  | nil => intro v p hv; cases hv
  | @cons e e' M f q c hM he hc hq hqc hl hb ih =>
    intro v p hv hp hpv hgap
    simp only [List.length_cons] at hgap
    have hP := two_pow_step hl
    generalize hPd : 2 ^ (s - (M.length + 1)) = P at *
    have hf : f * (2 * P) = 2 * (f * P) := by rw [Nat.mul_left_comm]
    have hf2 : f = 0 ∨ P ≤ f * P := by
      rcases Nat.eq_zero_or_pos f with z | z
      · exact .inl z
      · exact .inr (Nat.le_mul_of_pos_left P z)
    by_cases hcv : v = c
    · subst hcv
      refine ⟨M, hM.mono (by omega), rfl, fun x => ?_⟩
      simp only [List.mem_cons]
      constructor
      · intro q; exact ⟨.inr q, fun k => hc (k ▸ q)⟩
      · rintro ⟨q | q, k⟩; exacts [absurd q k, q]
    · have hvM : v ∈ M := by rcases List.mem_cons.1 hv with z | z; exacts [absurd z hcv, z]
      have finish : ∀ {M' : List Nat} {e₁ : Nat} (f₁ p₁ : Nat), Tower s e₁ M' → M'.length + 1 = M.length →
          (∀ x, x ∈ M' ↔ (x ∈ M ∧ x ≠ v)) → e₁ + f₁ ≤ e' → (p₁ = 0 ∨ p₁ ∈ M') → p₁ < c →
          2 * (c - p₁) ≤ (f₁ + 2) * (2 * P) →
          ∃ L', Tower s e' L' ∧ L'.length + 1 = (c :: M).length ∧ ∀ x, x ∈ L' ↔ (x ∈ c :: M ∧ x ≠ v) := by
        intro M' e₁ f₁ p₁ t len mem h₁ h₂ h₃ h₄
        refine ⟨c :: M', .cons f₁ p₁ c t h₁ (fun z => hc ((mem c).1 z).1) h₂ h₃ (by omega) (by rw [len, hP]; exact h₄),
          by simp [len], ?_⟩
        intro x; simp only [List.mem_cons, mem]
        constructor
        · rintro (z | z); exacts [⟨.inl z, by omega⟩, ⟨.inr z.1, z.2⟩]
        · rintro ⟨z | z, k⟩; exacts [.inl z, .inr ⟨z, k⟩]
      by_cases hpc : p = c
      · subst hpc
        rcases Nat.eq_zero_or_pos f with z | z
        · subst z
          obtain ⟨M', t, len, mem⟩ := ih hvM hq (by omega) (by rw [hP]; omega)
          refine finish 0 q t len mem he ?_ hqc (by omega)
          rcases hq with k | k
          · exact .inl k
          · exact .inr ((mem q).2 ⟨k, by omega⟩)
        · obtain ⟨M', t, len, mem⟩ := hM.delete hvM
          refine finish (f - 1) q t len mem (by omega) ?_ hqc ?_
          · rcases hq with k | k
            · exact .inl k
            · exact .inr ((mem q).2 ⟨k, by omega⟩)
          · rw [show f - 1 + 2 = f + 1 by omega]; simp only [Nat.add_mul] at hb ⊢; omega
      · have hpM : p = 0 ∨ p ∈ M := by
          rcases hp with k | k
          · exact .inl k
          · rcases List.mem_cons.1 k with z | z; exacts [absurd z hpc, .inr z]
        obtain ⟨M', t, len, mem⟩ := ih hvM hpM hpv (by rw [hP]; omega)
        by_cases hqv : q = v
        · refine finish f p t len mem he ?_ (by omega) (by simp only [Nat.add_mul] at hb ⊢; omega)
          rcases hpM with k | k
          · exact .inl k
          · exact .inr ((mem p).2 ⟨k, by omega⟩)
        · refine finish f q t len mem he ?_ hqc (by simp only [Nat.add_mul] at hb ⊢; omega)
          rcases hq with k | k
          · exact .inl k
          · exact .inr ((mem q).2 ⟨k, hqv⟩)

/-- Every configuration reached from the empty path has a tower whose credit is the number of erasures. -/
theorem Run.tower {n s e : Nat} {σ : List Nat} {C : Config} (h : Run (path n) s empty σ e C) :
    ∃ L, Tower s e L ∧ L.length = count n C ∧ ∀ x, x ∈ L ↔ C x = true := by
  induction h with
  | start => exact ⟨[], .nil, (count_empty n).symm, fun x => by simp [empty]⟩
  | @move σ e B v h a b c ih =>
    obtain ⟨L, t, len, mem⟩ := ih
    have a1 : 1 ≤ v := a.1
    have a2 : v ≤ n := a.2
    have support : v - 1 = 0 ∨ v - 1 ∈ L := by
      rcases ready_path.1 b with q | q
      · exact .inl (by omega)
      · exact .inr ((mem _).2 q)
    cases hv : B v with
    | false =>
      have hc := count_place hv a1 a2
      have c' : count n (toggle B v) ≤ s := c
      refine ⟨v :: L, .cons 0 (v - 1) v t (by omega) (fun q => ?_) support (by omega) (by omega) ?_, by simp [len, hc], ?_⟩
      · rw [mem, hv] at q; cases q
      · have : 0 < 2 ^ (s - (L.length + 1)) := Nat.two_pow_pos _
        omega
      · intro x; rw [List.mem_cons, mem]
        by_cases hx : x = v
        · subst hx; simp [toggle_same, hv]
        · simp [toggle_ne _ hx, hx]
    | true =>
      have hc := count_remove hv a1 a2
      obtain ⟨L', t', len', mem'⟩ := t.undo (v := v) (p := v - 1) ((mem v).2 hv) support (by omega)
        (by have : 0 < 2 ^ (s - L.length) := Nat.two_pow_pos _
            omega)
      refine ⟨L', t', by omega, fun x => ?_⟩
      rw [mem', mem]
      by_cases hx : x = v
      · subst hx; simp [toggle_same, hv]
      · simp [toggle_ne _ hx, hx]
  | @erase σ e B v h a hv _ _ ih =>
    obtain ⟨L, t, len, mem⟩ := ih
    have hc := count_remove hv a.1 a.2
    obtain ⟨L', t', len', mem'⟩ := t.delete ((mem v).2 hv)
    have hc : count n (toggle B v) + 1 = count n B := hc
    refine ⟨L', t', by omega, fun x => ?_⟩
    rw [mem', mem]
    by_cases hx : x = v
    · subst hx; simp [toggle_same, hv]
    · simp [toggle_ne _ hx, hx]

theorem Tower.height {s e : Nat} {L : List Nat} (h : Tower s e L) : ∀ x, (x = 0 ∨ x ∈ L) →
    2 * x + 2 * 2 ^ (s - L.length) ≤ 2 * 2 ^ s + e * 2 ^ (s - 1) := by
  induction h with
  | nil =>
    intro x hx
    rcases hx with rfl | hx
    · simp
    · cases hx
  | @cons e e' M f p v hM he hv hp hpv hl hb ih =>
    intro x hx
    simp only [List.length_cons]
    have hP := two_pow_step hl
    have big : 2 ^ (s - (M.length + 1)) ≤ 2 ^ (s - 1) := Nat.pow_le_pow_right (by omega) (by omega)
    have h₁ : e * 2 ^ (s - 1) + f * 2 ^ (s - 1) ≤ e' * 2 ^ (s - 1) := by
      rw [← Nat.add_mul]; exact Nat.mul_le_mul_right _ he
    have h₂ : f * 2 ^ (s - (M.length + 1)) ≤ f * 2 ^ (s - 1) := Nat.mul_le_mul_left _ big
    have hp' := ih p hp
    rw [hP] at hp'
    simp only [Nat.add_mul] at hb
    have old : ∀ y, (y = 0 ∨ y ∈ M) → 2 * y + 2 * 2 ^ (s - (M.length + 1)) ≤ 2 * 2 ^ s + e' * 2 ^ (s - 1) := by
      intro y hy; have := ih y hy; rw [hP] at this; omega
    rcases hx with hx | hx
    · exact old x (.inl hx)
    · rcases List.mem_cons.1 hx with hx | hx
      · subst hx; omega
      · exact old x (.inr hx)

/-- **Erasure law, clean end.** If a run ends with one pebble, on node `n`, then `n ≤ (e + 2) * 2 ^ (s - 2)`. -/
theorem erasure_law {n s e : Nat} {σ : List Nat} (hn : 1 ≤ n) (h : Run (path n) s empty σ e (single n)) :
    2 * n ≤ (e + 2) * 2 ^ (s - 1) := by
  obtain ⟨L, t, len, mem⟩ := h.tower
  rw [count_single hn (Nat.le_refl n)] at len
  match L, t, len, mem with
  | [x], t, _, mem =>
    have : x = n := by have := (mem x).1 List.mem_cons_self; simpa [single] using this
    subst this
    cases t with
    | cons f p _ hM he _ hp hpv hl hb =>
      have p0 : p = 0 := by rcases hp with q | q; exacts [q, by cases q]
      have : (f + 2) * 2 ^ (s - 1) ≤ (e + 2) * 2 ^ (s - 1) := Nat.mul_le_mul_right _ (by omega)
      simp only [List.length_nil, Nat.zero_add] at hb
      omega

/-- **Erasure law, any end.** No run with `e` erasures ever puts a pebble beyond `2 ^ s - 1 + e * 2 ^ (s - 2)`. -/
theorem erasure_reach {n s e x : Nat} {σ : List Nat} {C : Config} (h : Run (path n) s empty σ e C)
    (hx : C x = true) : 2 * x + 2 ≤ 2 * 2 ^ s + e * 2 ^ (s - 1) := by
  obtain ⟨L, t, _, mem⟩ := h.tower
  have := t.height x (.inr ((mem x).2 hx))
  have : 0 < 2 ^ (s - L.length) := Nat.two_pow_pos _
  omega

/-- **Reversible ceiling, clean end.** -/
theorem reversible_ceiling {n s : Nat} {σ : List Nat} (hn : 1 ≤ n) (h : Run (path n) s empty σ 0 (single n)) :
    n ≤ 2 ^ (s - 1) := by
  have := erasure_law hn h; omega

/-- **Reversible ceiling, any end.** -/
theorem reversible_reach {n s x : Nat} {σ : List Nat} {C : Config} (h : Run (path n) s empty σ 0 C)
    (hx : C x = true) : x ≤ 2 ^ s - 1 := by
  have := erasure_reach h hx; omega

/-! ## 3. The least number of moves without erasures

`Cost n s L` is the cost of the divide step: reach a midpoint `m` with `s + 1` pebbles, go on to `m + k` with the
`s` pebbles left, then clear the midpoint with `s`. Every such cost is realised by a run, and every run costs at
least one of them. -/

inductive Cost : Nat → Nat → Nat → Prop
  | one (s : Nat) : Cost 1 (s + 1) 1
  | split {m k s a b c : Nat} : Cost m (s + 1) a → Cost m s b → Cost k s c → Cost (m + k) (s + 1) (a + b + c)

theorem Cost.pos {n s L : Nat} (h : Cost n s L) : 1 ≤ n ∧ 1 ≤ s ∧ 1 ≤ L := by
  induction h with
  | one s => omega
  | split _ _ _ i j k => omega

theorem Cost.mono {n s t L : Nat} (h : Cost n s L) (k : s ≤ t) : Cost n t L := by
  induction h generalizing t with
  | one s => obtain ⟨t, rfl⟩ : ∃ r, t = r + 1 := ⟨t - 1, by omega⟩; exact .one t
  | split _ _ _ i j l =>
    obtain ⟨t, rfl⟩ : ∃ r, t = r + 1 := ⟨t - 1, by omega⟩
    exact .split (i k) (j (by omega)) (l (by omega))

/-- Each cost is realised: from any configuration whose next `n` nodes are free. -/
theorem Cost.run {n s L : Nat} (h : Cost n s L) : ∀ {N S b : Nat} {A : Config}, b + n ≤ N → (b = 0 ∨ A b = true) →
    (∀ x, b < x → x ≤ b + n → A x = false) → count N A + s ≤ S →
    ∃ σ, Run (path N) S A σ 0 (toggle A (b + n)) ∧ σ.length = L := by
  induction h with
  | one s =>
    intro N S b A hN hb free cap
    refine ⟨[b + 1], .move (b + 1) .start ⟨by omega, hN⟩ (ready_path.2 ?_) ?_, rfl⟩
    · rcases hb with q | q
      · exact .inl (by omega)
      · exact .inr q
    · have := count_place (free (b + 1) (by omega) (by omega)) (n := N) (by omega) hN
      show count N _ ≤ S
      omega
  | @split m k s a b c hm hm' hk ih₁ ih₂ ih₃ =>
    intro N S o A hN hb free cap
    have m1 := hm.pos.1
    have k1 := hk.pos.1
    obtain ⟨σ₁, r₁, l₁⟩ := ih₁ (N := N) (S := S) (b := o) (A := A) (by omega) hb (fun x p q => free x p (by omega)) cap
    have cm := count_place (free (o + m) (by omega) (by omega)) (n := N) (by omega) (by omega)
    have ck := count_place (free (o + (m + k)) (by omega) (by omega)) (n := N) (by omega) (by omega)
    obtain ⟨σ₂, r₂, l₂⟩ := ih₃ (N := N) (S := S) (b := o + m) (A := toggle A (o + m)) (by omega)
      (.inr (by rw [toggle_same, free (o + m) (by omega) (by omega)]; rfl))
      (fun x p q => by rw [toggle_ne _ (by omega)]; exact free x (by omega) (by omega)) (by omega)
    obtain ⟨σ₃, r₃, l₃⟩ := ih₂ (N := N) (S := S) (b := o) (A := toggle A (o + (m + k))) (by omega)
      (hb.imp id fun q => by rw [toggle_ne _ (by omega)]; exact q)
      (fun x p q => by rw [toggle_ne _ (by omega)]; exact free x (by omega) (by omega)) (by omega)
    have r₃' := r₃.reverse (path_acyclic N) rfl (show count N _ ≤ S by omega)
    rw [toggle_comm] at r₃'
    rw [show o + m + k = o + (m + k) by omega] at r₂
    refine ⟨σ₃.reverse ++ (σ₂ ++ σ₁), (r₁.trans r₂).trans r₃', ?_⟩
    simp [l₁, l₂, l₃]; omega

theorem Cost.run_empty {n s L : Nat} (h : Cost n s L) : ∃ σ, Run (path n) s empty σ 0 (single n) ∧ σ.length = L := by
  have := h.run (N := n) (S := s) (b := 0) (A := empty) (by omega) (.inl rfl) (fun _ _ _ => rfl)
    (by rw [count_empty]; omega)
  simpa [empty_toggle] using this

/-- The part of a configuration on `1..m`. -/
def low (m : Nat) (C : Config) : Config := fun v => decide (v ≤ m) && C v
/-- The part beyond `m`, renumbered from `1`. -/
def shift (m : Nat) (C : Config) : Config := fun v => decide (1 ≤ v) && C (v + m)

theorem low_toggle_le {m v : Nat} (C : Config) (h : v ≤ m) : low m (toggle C v) = toggle (low m C) v := by
  funext w; by_cases k : w = v
  · subst k; simp [low, toggle, h]
  · simp [low, toggle, k]
theorem low_toggle_gt {m v : Nat} (C : Config) (h : m < v) : low m (toggle C v) = low m C := by
  funext w; by_cases k : w = v
  · subst k; have : ¬ w ≤ m := by omega
    simp [low, this]
  · simp [low, toggle, k]
theorem shift_toggle_gt {m v : Nat} (C : Config) (h : m < v) : shift m (toggle C v) = toggle (shift m C) (v - m) := by
  funext w; by_cases k : w = v - m
  · subst k; have : v - m + m = v := by omega
    have q : 1 ≤ v - m := by omega
    simp [shift, toggle, this, q]
  · have : w + m ≠ v := by omega
    simp [shift, toggle, k, this]
theorem shift_toggle_le {m v : Nat} (C : Config) (h : v ≤ m) : shift m (toggle C v) = shift m C := by
  funext w; by_cases k : 1 ≤ w
  · have : w + m ≠ v := by omega
    simp [shift, toggle, this]
  · simp [shift, k]

theorem count_low (C : Config) (m : Nat) : ∀ k, count (m + k) (low m C) = count m C
  | 0 => count_congr fun v _ h => by
    have : v ≤ m := h
    simp [low, this]
  | k + 1 => by
    have : ¬ m + k + 1 ≤ m := by omega
    show count (m + k) _ + _ = _
    rw [count_low C m k]; simp [low, this]

theorem count_shift (C : Config) (m : Nat) : ∀ k, count (m + k) C = count m C + count k (shift m C)
  | 0 => rfl
  | k + 1 => by
    show count (m + k) C + _ = count m C + (count k _ + _)
    rw [count_shift C m k]
    simp only [shift, show k + 1 + m = m + k + 1 by omega]; simp; omega

theorem count_le_of_le (C : Config) {m n : Nat} (h : m ≤ n) : count m C ≤ count n C := by
  obtain ⟨k, rfl⟩ := Nat.le.dest h; rw [count_shift]; omega

theorem first_pebble {C : Config} : ∀ {n : Nat}, 1 ≤ count n C →
    ∃ a, 1 ≤ a ∧ a ≤ n ∧ C a = true ∧ ∀ x, 1 ≤ x → x < a → C x = false
  | 0, h => by simp [count] at h
  | n + 1, h => by
    by_cases k : 1 ≤ count n C
    · obtain ⟨a, h₁, h₂, h₃, h₄⟩ := first_pebble k
      exact ⟨a, h₁, by omega, h₃, h₄⟩
    · refine ⟨n + 1, by omega, by omega, ?_, fun x p q => count_zero (n := n) (by omega) x p (by omega)⟩
      simp only [count] at h
      cases q : C (n + 1) <;> simp_all

theorem two_pebbles {C : Config} : ∀ {n : Nat}, 2 ≤ count n C →
    ∃ a b, 1 ≤ a ∧ a < b ∧ b ≤ n ∧ C a = true ∧ C b = true ∧ ∀ x, 1 ≤ x → x < a → C x = false
  | 0, h => by simp [count] at h
  | n + 1, h => by
    by_cases k : 2 ≤ count n C
    · obtain ⟨a, b, h₁, h₂, h₃, h₄⟩ := two_pebbles k
      exact ⟨a, b, h₁, h₂, by omega, h₄⟩
    · simp only [count] at h
      cases q : C (n + 1) with
      | false => simp [q] at h; omega
      | true =>
        simp [q] at h
        obtain ⟨a, h₁, h₂, h₃, h₄⟩ := first_pebble (n := n) (C := C) (by omega)
        exact ⟨a, n + 1, h₁, by omega, by omega, h₃, q, h₄⟩

theorem count_two {C : Config} {a b n : Nat} (h₁ : 1 ≤ a) (h₂ : a < b) (h₃ : b ≤ n) (ha : C a = true) (hb : C b = true) :
    2 ≤ count n C := by
  have p := count_remove ha (n := n) h₁ (by omega)
  have q := count_remove (C := toggle C a) (v := b) (n := n) (by rw [toggle_ne _ (by omega)]; exact hb) (by omega) h₃
  omega

section Projections
variable {n m k s t e : Nat} {A B : Config} {σ : List Nat}

/-- Forget everything beyond node `m`. -/
theorem Run.low (h : Run (path n) s A σ e B) (z : e = 0)
    (cap : ∀ σ₁ σ₂ e₁ D, σ = σ₂ ++ σ₁ → Run (path n) s A σ₁ e₁ D → count n (low m D) ≤ t) :
    Run (path n) t (low m A) (σ.filter fun v => decide (v ≤ m)) 0 (ReversiblePebblingThermo.low m B) := by
  induction h with
  | start => exact .start
  | @move σ e B v h a b c ih =>
    have ih := ih z fun σ₁ σ₂ e₁ D q => cap σ₁ (v :: σ₂) e₁ D (by rw [q]; rfl)
    have here := cap (v :: σ) [] e _ rfl (.move v h a b c)
    by_cases hv : v ≤ m
    · rw [low_toggle_le _ hv] at here ⊢
      rw [List.filter_cons_of_pos (by simpa using hv)]
      refine .move v ih a (ready_path.2 ?_) here
      rcases ready_path.1 b with q | q
      · exact .inl q
      · exact .inr (by simp [ReversiblePebblingThermo.low, q]; omega)
    · rw [low_toggle_gt _ (by omega), List.filter_cons_of_neg (by simpa using hv)]
      exact ih
  | erase => omega

/-- Forget everything up to node `m`. -/
theorem Run.high (h : Run (path (m + k)) s A σ e B) (z : e = 0)
    (cap : ∀ σ₁ σ₂ e₁ D, σ = σ₂ ++ σ₁ → Run (path (m + k)) s A σ₁ e₁ D → count k (shift m D) ≤ t) :
    Run (path k) t (shift m A) ((σ.filter fun v => decide (m < v)).map (· - m)) 0 (shift m B) := by
  induction h with
  | start => exact .start
  | @move σ e B v h a b c ih =>
    have ih := ih z fun σ₁ σ₂ e₁ D q => cap σ₁ (v :: σ₂) e₁ D (by rw [q]; rfl)
    have here := cap (v :: σ) [] e _ rfl (.move v h a b c)
    have hvn : v ≤ m + k := a.2
    by_cases hv : m < v
    · rw [shift_toggle_gt _ hv] at here ⊢
      rw [List.filter_cons_of_pos (by simpa using hv), List.map_cons]
      refine .move (v - m) ih ⟨by omega, by show v - m ≤ k; omega⟩ (ready_path.2 ?_) here
      by_cases q : v - m ≤ 1
      · exact .inl q
      · refine .inr ?_
        rcases ready_path.1 b with p | p
        · omega
        · have : v - m - 1 + m = v - 1 := by omega
          simp [shift, this, p]; omega
    · rw [shift_toggle_le _ (by omega), List.filter_cons_of_neg (by simpa using hv)]
      exact ih
  | erase => omega

theorem Run.shrink (h : Run (path n) s A σ e B) (hm : m ≤ n) (small : ∀ v, v ∈ σ → v ≤ m) :
    Run (path m) s A σ e B := by
  induction h with
  | start => exact .start
  | @move σ e B v h a b c ih =>
    exact .move v (ih fun w q => small w (List.mem_cons_of_mem _ q)) ⟨a.1, small v List.mem_cons_self⟩ b
      (Nat.le_trans (count_le_of_le _ hm) c)
  | @erase σ e B v h a b c d ih =>
    exact .erase v (ih fun w q => small w (List.mem_cons_of_mem _ q)) ⟨a.1, small v List.mem_cons_self⟩ b c
      (Nat.le_trans (count_le_of_le _ hm) d)

theorem Run.touched {G : Dag} (h : Run G s A σ e B) {w : Nat} (k : B w ≠ A w) : w ∈ σ := by
  induction h with
  | start => exact absurd rfl k
  | @move σ e B v h a b c ih =>
    by_cases q : w = v
    · rw [q]; exact List.mem_cons_self
    · rw [toggle_ne _ q] at k; exact List.mem_cons_of_mem _ (ih k)
  | @erase σ e B v h a b c d ih =>
    by_cases q : w = v
    · rw [q]; exact List.mem_cons_self
    · rw [toggle_ne _ q] at k; exact List.mem_cons_of_mem _ (ih k)

/-- The moves alone determine where a run ends. -/
theorem Run.end_unique {G : Dag} (h : Run G s A σ e B) : ∀ {f : Nat} {D : Config}, Run G s A σ f D → D = B := by
  induction h with
  | start => intro f D k; cases k; rfl
  | move v _ _ _ _ ih =>
    intro f D k
    cases k with
    | move _ r => rw [ih r]
    | erase _ r => rw [ih r]
  | erase v _ _ _ _ _ ih =>
    intro f D k
    cases k with
    | move _ r => rw [ih r]
    | erase _ r => rw [ih r]
end Projections

theorem filter_split (m : Nat) (σ : List Nat) :
    (σ.filter fun v => decide (v ≤ m)).length + (σ.filter fun v => decide (m < v)).length = σ.length := by
  induction σ with
  | nil => rfl
  | cons v σ ih => by_cases h : v ≤ m <;> simp [h, Nat.not_lt.2, Nat.lt_of_not_le] <;> omega

theorem filter_short {m y : Nat} {σ : List Nat} (h : y ∈ σ) (hy : m < y) :
    (σ.filter fun v => decide (v ≤ m)).length < σ.length := by
  have := filter_split m σ
  have : 0 < (σ.filter fun v => decide (m < v)).length := List.length_pos_of_mem (List.mem_filter.2 ⟨h, by simpa using hy⟩)
  omega

theorem exists_max {P : Nat → Prop} (n : Nat) : ∀ d, (∃ m, P m ∧ n ≤ m + d) → (∀ m, P m → m < n) →
    ∃ m, P m ∧ ∀ m', P m' → m' ≤ m
  | 0, ⟨m, h, k⟩, b => absurd (b m h) (by omega)
  | d + 1, ⟨m, h, k⟩, b => by
    by_cases q : ∃ m', P m' ∧ m < m'
    · obtain ⟨m', h', l⟩ := q
      exact exists_max n d ⟨m', h', by omega⟩ b
    · exact ⟨m, h, fun m' h' => Nat.le_of_not_lt fun l => q ⟨m', h', l⟩⟩

/-- **No strategy beats the recursion.** -/
theorem run_cost (n : Nat) : ∀ {s : Nat} {σ : List Nat}, 1 ≤ n → Run (path n) s empty σ 0 (single n) →
    ∃ L, L ≤ σ.length ∧ Cost n s L := by
  induction n using Nat.strongRecOn with
  | _ n IH =>
  intro s
  suffices H : ∀ ℓ, ∀ {σ : List Nat}, σ.length = ℓ → 1 ≤ n → Run (path n) s empty σ 0 (single n) →
      ∃ L, L ≤ σ.length ∧ Cost n s L by
    intro σ; exact H _ rfl
  intro ℓ
  induction ℓ using Nat.strongRecOn with
  | _ ℓ JH =>
  intro σ hℓ hn run
  -- either a shorter run exists, or `σ` is as short as possible
  by_cases shorter : ∃ σ', σ'.length < σ.length ∧ Run (path n) s empty σ' 0 (single n)
  · obtain ⟨σ', hs, r'⟩ := shorter
    obtain ⟨L, hL, c⟩ := JH σ'.length (by omega) rfl hn r'
    exact ⟨L, by omega, c⟩
  have best : ∀ σ', Run (path n) s empty σ' 0 (single n) → σ.length ≤ σ'.length := fun σ' r' =>
    Nat.le_of_not_lt fun q => shorter ⟨σ', q, r'⟩
  have cap : ∀ {ρ : List Nat} {e : Nat} {D : Config}, Run (path n) s empty ρ e D → count n D ≤ s :=
    fun r => r.capacity (by show count n empty ≤ s; rw [count_empty]; omega)
  have s1 : 1 ≤ s := by have := cap run; rwa [count_single hn (Nat.le_refl n)] at this
  obtain ⟨t, rfl⟩ : ∃ t, s = t + 1 := ⟨s - 1, by omega⟩
  rcases Nat.lt_or_ge n 2 with n2 | n2
  · obtain rfl : n = 1 := by omega
    refine ⟨1, ?_, .one t⟩
    cases σ with
    | cons v σ => simp
    | nil =>
      have : ∀ {ρ : List Nat} {e : Nat} {D : Config}, Run (path 1) (t + 1) empty ρ e D → ρ = [] → D 1 = false := by
        intro ρ e D r q; cases r with
        | start => rfl
        | move => cases q
        | erase => cases q
      have := this run rfl
      simp [single] at this
  -- `P m`: at some moment `m` is the lowest pebble and there is another one
  let P : Nat → Prop := fun m => 1 ≤ m ∧ m < n ∧ ∃ σ₁ σ₂ D y, σ = σ₂ ++ σ₁ ∧ Run (path n) (t + 1) empty σ₁ 0 D ∧
    Run (path n) (t + 1) D σ₂ 0 (single n) ∧ D m = true ∧ (∀ x, 1 ≤ x → x < m → D x = false) ∧ m < y ∧ y ≤ n ∧ D y = true
  have cut : ∀ {σ₁ σ₂ : List Nat} {e₁ : Nat} {D : Config}, σ = σ₂ ++ σ₁ → Run (path n) (t + 1) empty σ₁ e₁ D →
      Run (path n) (t + 1) empty σ₁ 0 D ∧ Run (path n) (t + 1) D σ₂ 0 (single n) := by
    intro σ₁ σ₂ e₁ D q r
    obtain ⟨a, b, D', z, r₁, r₂⟩ := Run.split (q ▸ run)
    obtain ⟨rfl, rfl⟩ : a = 0 ∧ b = 0 := by omega
    rw [r₁.end_unique r]; exact ⟨r₁, r₂⟩
  have off : ∀ {ρ : List Nat} {e : Nat} {D : Config}, Run (path n) (t + 1) empty ρ e D → ∀ x, ¬ (1 ≤ x ∧ x ≤ n) → D x = false :=
    fun r x hx => r.outside (w := x) hx
  -- two pebbles at some moment give such an `m`
  have found : ∀ {σ₁ σ₂ : List Nat} {e₁ : Nat} {D : Config}, σ = σ₂ ++ σ₁ → Run (path n) (t + 1) empty σ₁ e₁ D →
      2 ≤ count n D → e₁ = 0 → Run (path n) (t + 1) D σ₂ 0 (single n) → ∃ m, P m ∧ D m = true := by
    intro σ₁ σ₂ e₁ D q r₁ two z r₂
    obtain ⟨a, b, h₁, h₂, h₃, h₄, h₅, h₆⟩ := two_pebbles two
    subst z
    exact ⟨a, ⟨h₁, by omega, σ₁, σ₂, D, b, q, r₁, r₂, h₄, h₆, h₂, h₃, h₅⟩, h₄⟩
  -- just before the last move there are two pebbles
  have ⟨last, t1⟩ : (∃ m, P m) ∧ 1 ≤ t := by
    have key : ∀ {ρ : List Nat} {e : Nat} {D : Config}, Run (path n) (t + 1) empty ρ e D → ρ = σ → e = 0 → D = single n →
        ∃ v ρ' B, σ = [v] ++ ρ' ∧ Run (path n) (t + 1) empty ρ' 0 B ∧ Run (path n) (t + 1) B [v] 0 (single n) ∧
          1 ≤ v ∧ v ≤ n ∧ (v ≤ 1 ∨ B (v - 1) = true) ∧ B = toggle (single n) v := by
      intro ρ e D r h₁ h₂ h₃
      cases r with
      | start => have := congrFun h₃ n; simp [empty, single] at this
      | @move ρ' _ B v r a b c =>
        subst h₂
        refine ⟨v, ρ', B, h₁.symm, r, ?_, a.1, a.2, ready_path.1 b, by rw [← h₃, toggle_toggle]⟩
        rw [← h₃]; exact .move v .start a b c
      | erase => omega
    obtain ⟨v, ρ', B, q, r₁, r₂, v1, vn, rd, hB⟩ := key run rfl rfl rfl
    have hvn : v ≠ n := by
      intro h; subst h
      rcases rd with h | h
      · omega
      · rw [hB, toggle_ne _ (by omega)] at h; simp [single] at h; omega
    have two : 2 ≤ count n B := by
      refine count_two (a := v) (b := n) v1 (by omega) (Nat.le_refl n) ?_ ?_
      · rw [hB, toggle_same]; simp [single, hvn]
      · rw [hB, toggle_ne _ (Ne.symm hvn)]; simp [single]
    refine ⟨?_, by have := cap r₁; omega⟩
    obtain ⟨m, h, _⟩ := found q r₁ two rfl r₂
    exact ⟨m, h⟩
  obtain ⟨m, hP, top⟩ := exists_max n n (by obtain ⟨m, h⟩ := last; exact ⟨m, h, by omega⟩) (fun m (h : P m) => h.2.1)
  obtain ⟨m1, mn, σ₁, σ₂, D, y, hσ, r₁, r₂, hDm, hDlow, hmy, hyn, hDy⟩ := hP
  obtain ⟨k, rfl⟩ : ∃ k, n = m + k := ⟨n - m, by omega⟩
  -- beyond `m` there are never `t + 1` pebbles
  have high_cap : ∀ ρ₁ ρ₂ e₁ X, σ = ρ₂ ++ ρ₁ → Run (path (m + k)) (t + 1) empty ρ₁ e₁ X → count k (shift m X) ≤ t := by
    intro ρ₁ ρ₂ e₁ X q r
    refine Classical.byContradiction fun big => ?_
    have total := cap r
    rw [count_shift] at total
    have none := count_zero (n := m) (C := X) (by omega)
    obtain ⟨r', r''⟩ := cut q r
    obtain ⟨m', hm', hX⟩ := found q r' (by rw [count_shift]; omega) rfl r''
    rw [none m' hm'.1 (top m' hm')] at hX
    cases hX
  have hi := run.high rfl high_cap
  rw [show shift m empty = empty by funext w; simp [shift, empty],
    show shift m (single (m + k)) = single k by
      funext w; by_cases h : w = k
      · subst h; have : 1 ≤ w := by omega
        simp [shift, single, this, Nat.add_comm]
      · have : w + m ≠ m + k := by omega
        simp [shift, single, h, this]] at hi
  have lowD : low m D = single m := by
    funext w
    by_cases h : w = m
    · subst h; simp [low, single, hDm]
    · by_cases h' : w < m
      · have : D w = false := by
          by_cases h1 : 1 ≤ w
          · exact hDlow w h1 h'
          · exact off r₁ w (by omega)
        simp [low, single, h, this]
      · have : ¬ w ≤ m := by omega
        simp [low, single, h, this]
  have lowE : low m empty = empty := by funext w; simp [low, empty]
  have small : ∀ ρ : List Nat, ∀ v, v ∈ (ρ.filter fun v => decide (v ≤ m)) → v ≤ m := fun ρ v h => by
    simpa using (List.mem_filter.1 h).2
  have lowcap : ∀ {ρ : List Nat} {e₁ : Nat} {X : Config}, Run (path (m + k)) (t + 1) empty ρ e₁ X →
      count (m + k) (low m X) ≤ t + 1 := fun r => by
    rw [count_low]; have := cap r; rw [count_shift] at this; omega
  have lo₁ := (r₁.low (m := m) rfl fun _ _ _ _ _ r => lowcap r).shrink (by omega) (small σ₁)
  rw [lowE, lowD] at lo₁
  -- after that moment there are never `t + 1` pebbles up to `m`, or a shortcut would exist
  have low_cap : ∀ ρ₁ ρ₂ e₁ X, σ₂ = ρ₂ ++ ρ₁ → Run (path (m + k)) (t + 1) D ρ₁ e₁ X → count (m + k) (low m X) ≤ t := by
    intro ρ₁ ρ₂ e₁ X q r
    refine Classical.byContradiction fun big => ?_
    rw [count_low] at big
    have q' : σ = ρ₂ ++ (ρ₁ ++ σ₁) := by rw [hσ, q, List.append_assoc]
    obtain ⟨r', r''⟩ := cut q' (r₁.trans r)
    have total := cap r'
    rw [count_shift] at total
    have none := count_zero (n := k) (C := shift m X) (by omega)
    have lowX : low m X = X := by
      funext w
      by_cases h : w ≤ m
      · simp [low, h]
      · have : X w = false := by
          by_cases h' : w ≤ m + k
          · have := none (w - m) (by omega) (by omega)
            have e₁ : w - m + m = w := by omega
            have e₂ : 1 ≤ w - m := by omega
            simpa [shift, e₁, e₂] using this
          · exact off r' w (by omega)
        simp [low, this]
    have short := r'.low (m := m) rfl fun _ _ _ _ _ r => lowcap r
    rw [lowE, lowX] at short
    have h₁ := best _ (short.trans r'')
    have h₂ := filter_short (m := m) (σ := ρ₁ ++ σ₁)
      (List.mem_append_right _ (r₁.touched (w := y) (by rw [hDy]; simp [empty]))) hmy
    rw [q'] at h₁
    simp only [List.length_append] at h₁ h₂
    omega
  have lo₂ := (r₂.low (m := m) rfl low_cap).shrink (by omega) (small σ₂)
  rw [lowD, show low m (single (m + k)) = empty by
    funext w; by_cases h : w = m + k
    · have : ¬ w ≤ m := by omega
      simp [low, this, empty]
    · simp [low, single, h, empty]] at lo₂
  have lo₂ := lo₂.reverse (path_acyclic m) rfl (by
    show count m _ ≤ t; rw [count_single m1 (Nat.le_refl m)]; exact t1)
  obtain ⟨a, ha, ca⟩ := IH m (by omega) m1 lo₁
  obtain ⟨b, hb, cb⟩ := IH m (by omega) m1 lo₂
  obtain ⟨c, hc, cc⟩ := IH k (by omega) (by omega) hi
  refine ⟨a + b + c, ?_, .split ca cb cc⟩
  have := filter_split m σ
  rw [List.length_map] at hc
  rw [List.length_reverse] at hb
  have h₃ : (σ.filter fun v => decide (v ≤ m)).length =
      (σ₂.filter fun v => decide (v ≤ m)).length + (σ₁.filter fun v => decide (v ≤ m)).length := by
    rw [hσ, List.filter_append, List.length_append]
  omega

/-- **Exact time under a space budget.** `L` moves are enough and necessary exactly when `L` is the least cost. -/
theorem least_moves {n s L : Nat} (hn : 1 ≤ n) (h : Cost n s L) (least : ∀ L', Cost n s L' → L ≤ L') :
    (∃ σ, Run (path n) s empty σ 0 (single n) ∧ σ.length = L) ∧
    ∀ σ, Run (path n) s empty σ 0 (single n) → L ≤ σ.length := by
  refine ⟨h.run_empty, fun σ r => ?_⟩
  obtain ⟨L', k, c⟩ := run_cost n hn r
  exact Nat.le_trans (least L' c) k

/-! ### Bounds that follow from the recursion -/

theorem Cost.length_le {n s L : Nat} (h : Cost n s L) : n ≤ 2 ^ (s - 1) := by
  induction h with
  | one s => exact Nat.two_pow_pos _
  | @split m k s a b c _ hm hk _ i j =>
    have := hm.pos.2.1
    have : 2 ^ (s + 1 - 1) = 2 * 2 ^ (s - 1) := by
      rw [show s + 1 - 1 = (s - 1) + 1 by omega, Nat.pow_succ]; omega
    omega

/-- Two lines below the true cost: slope two up to the budget, slope four beyond it. -/
theorem Cost.lines {n s L : Nat} (h : Cost n s L) : 2 * n ≤ L + 1 ∧ 4 * n ≤ L + 2 * s + 1 := by
  induction h with
  | one s => omega
  | split _ _ _ i j k => omega

/-- **Every node past the budget costs two extra moves.** -/
theorem overhead {n s : Nat} {σ : List Nat} (hn : 1 ≤ n) (h : Run (path n) s empty σ 0 (single n)) :
    (2 * n - 1) + 2 * (n - s) ≤ σ.length := by
  obtain ⟨L, k, c⟩ := run_cost n hn h
  have := c.lines; omega

/-- No recomputation is possible only with one pebble per node. -/
theorem no_overhead {n s : Nat} {σ : List Nat} (hn : 1 ≤ n) (h : Run (path n) s empty σ 0 (single n))
    (k : σ.length = 2 * n - 1) : n ≤ s := by
  have := overhead hn h; omega

theorem Cost.at_least_space {L : Nat} : ∀ {k n s : Nat}, Cost n s L → n = 2 ^ k → s = k + 1 → k * 2 ^ k + 1 ≤ L := by
  intro k
  induction k generalizing L with
  | zero => intro n s h _ _; have := h.pos; omega
  | succ k ih =>
    intro n s h hn hs
    cases h with
    | one s => have : 0 < 2 ^ k := Nat.two_pow_pos _; rw [Nat.pow_succ] at hn; omega
    | @split m r s a b c ha hb hc =>
      obtain rfl : s = k + 1 := by omega
      have h₁ := hb.length_le
      have h₂ := hc.length_le
      simp only [Nat.add_sub_cancel] at h₁ h₂
      rw [Nat.pow_succ] at hn
      have b' := ih hb (by omega) rfl
      have c' := ih hc (by omega) rfl
      have a' := ha.lines.1
      have : (k + 1) * 2 ^ (k + 1) = 2 * (k * 2 ^ k) + 2 * 2 ^ k := by
        rw [Nat.pow_succ, Nat.add_mul, Nat.one_mul, ← Nat.mul_assoc]; omega
      omega

/-- **Superlinear time at the smallest space.** With `k + 1` pebbles, node `2 ^ k` needs at least `k * 2 ^ k + 1` moves. -/
theorem superlinear {k : Nat} {σ : List Nat} (h : Run (path (2 ^ k)) (k + 1) empty σ 0 (single (2 ^ k))) :
    k * 2 ^ k + 1 ≤ σ.length := by
  obtain ⟨L, q, c⟩ := run_cost _ (Nat.two_pow_pos k) h
  exact Nat.le_trans (c.at_least_space rfl rfl) q

/-- **Bennett's recursion.** Node `2 ^ k` with `k + 1` pebbles in `3 ^ k` moves. -/
theorem Cost.bennett : ∀ k, Cost (2 ^ k) (k + 1) (3 ^ k)
  | 0 => .one 0
  | k + 1 => by
    have h := Cost.bennett k
    have := Cost.split (h.mono (Nat.le_succ _)) h h
    rwa [show 2 ^ k + 2 ^ k = 2 ^ (k + 1) by rw [Nat.pow_succ]; omega,
      show 3 ^ k + 3 ^ k + 3 ^ k = 3 ^ (k + 1) by rw [Nat.pow_succ]; omega] at this

theorem bennett (k : Nat) : ∃ σ, Run (path (2 ^ k)) (k + 1) empty σ 0 (single (2 ^ k)) ∧ σ.length = 3 ^ k :=
  (Cost.bennett k).run_empty

/-- `3 ^ k` is not optimal: at node 8 with 4 pebbles 25 moves do, not 27. -/
theorem bennett_not_optimal : Cost 8 4 25 := by
  have c1 := fun s => Cost.one s
  have c2 : ∀ s, Cost 2 (s + 2) 3 := fun s => .split (m := 1) (k := 1) (c1 _) (c1 _) (c1 _)
  have c3 : ∀ s, Cost 3 (s + 3) 5 := fun s => .split (m := 1) (k := 2) (c1 _) (c1 _) (c2 _)
  have c4 : Cost 4 4 7 := .split (m := 1) (k := 3) (c1 _) (c1 _) (c3 0)
  have c4' : Cost 4 3 9 := .split (m := 2) (k := 2) (c2 1) (c2 0) (c2 0)
  exact .split (m := 4) (k := 4) c4 c4' c4'

theorem Cost.full_space : ∀ {n s : Nat}, 1 ≤ n → n ≤ s → Cost n s (2 * n - 1)
  | 1, s, _, h => by obtain ⟨t, rfl⟩ : ∃ t, s = t + 1 := ⟨s - 1, by omega⟩; exact .one t
  | n + 2, s, _, h => by
    obtain ⟨t, rfl⟩ : ∃ t, s = t + 1 := ⟨s - 1, by omega⟩
    obtain ⟨r, rfl⟩ : ∃ r, t = r + 1 := ⟨t - 1, by omega⟩
    have := Cost.split (.one (r + 1)) (.one r) (Cost.full_space (n := n + 1) (s := r + 1) (by omega) (by omega))
    rwa [show 1 + (n + 1) = n + 2 by omega, show 1 + 1 + (2 * (n + 1) - 1) = 2 * (n + 2) - 1 by omega] at this

/-- The window where slope four is attained: `s ≤ n` and `2 (n - 1) ≤ s (s - 1)`. -/
theorem Cost.window : ∀ {s n : Nat}, 1 ≤ s → s ≤ n → 2 * n ≤ s * (s - 1) + 2 → Cost n s (4 * n - 2 * s - 1)
  | 0, _, h, _, _ => by omega
  | 1, n, _, h, k => by obtain rfl : n = 1 := by omega
                        exact .one 0
  | s + 2, n, _, h, k => by
    have e : (s + 2) * (s + 2 - 1) = (s + 1) * (s + 1 - 1) + 2 * (s + 1) := by
      simp only [Nat.add_sub_cancel, show s + 2 - 1 = s + 1 by omega]
      rw [show s + 2 = s + 1 + 1 by omega, Nat.add_mul, Nat.mul_add]; omega
    rw [e] at k
    -- the midpoint: as close to `s + 1` as the rest allows
    let r := max 1 (min (s + 1) (n - (s + 1)))
    have r1 : 1 ≤ r ∧ r ≤ s + 1 ∧ r < n ∧ s + 1 ≤ n - r := by omega
    have sq : 2 * s ≤ (s + 1) * (s + 1 - 1) := by
      rw [Nat.add_sub_cancel, Nat.add_mul, Nat.one_mul]
      rcases Nat.eq_zero_or_pos s with z | z
      · subst z; simp
      · have := Nat.le_mul_of_pos_left s z; omega
    have k' : 2 * (n - r) ≤ (s + 1) * (s + 1 - 1) + 2 := by omega
    have a := Cost.full_space (n := r) (s := s + 2) r1.1 (by omega)
    have b := Cost.full_space (n := r) (s := s + 1) r1.1 r1.2.1
    have c := Cost.window (s := s + 1) (n := n - r) (by omega) r1.2.2.2 k'
    have := Cost.split a b c
    rwa [show r + (n - r) = n by omega,
      show 2 * r - 1 + (2 * r - 1) + (4 * (n - r) - 2 * (s + 1) - 1) = 4 * n - 2 * (s + 2) - 1 by omega] at this

/-- **Exact time from `s` nodes to `1 + s (s - 1) / 2` nodes:** `4 n - 2 s - 1` moves. -/
theorem exact_window {n s : Nat} (h₁ : 1 ≤ s) (h₂ : s ≤ n) (h₃ : 2 * n ≤ s * (s - 1) + 2) :
    (∃ σ, Run (path n) s empty σ 0 (single n) ∧ σ.length = 4 * n - 2 * s - 1) ∧
    ∀ σ, Run (path n) s empty σ 0 (single n) → 4 * n - 2 * s - 1 ≤ σ.length :=
  least_moves (by omega) (Cost.window h₁ h₂ h₃) fun L c => by have := c.lines; omega

/-- `(1, 1) ↦ 1` and Pascal's rule: `reach j s = C(s-1, 0) + ... + C(s-1, j)` nodes. -/
def reach : Nat → Nat → Nat
  | _, 0 => 0
  | 0, _ + 1 => 1
  | _ + 1, 1 => 1
  | j + 1, s + 2 => reach (j + 1) (s + 1) + reach j (s + 1)

/-- The same rule with every recursion level doubled: `C(s-1, 0) + 2 C(s-1, 1) + ... + 2 ^ j C(s-1, j)` moves. -/
def effort : Nat → Nat → Nat
  | _, 0 => 0
  | 0, _ + 1 => 1
  | _ + 1, 1 => 1
  | j + 1, s + 2 => effort (j + 1) (s + 1) + 2 * effort j (s + 1)

/-- **Binomial family.** Recursion depth `j` with `s` pebbles reaches `reach j s` nodes in `effort j s` moves. -/
theorem Cost.binomial : ∀ (s j : Nat), Cost (reach j (s + 1)) (s + 1) (effort j (s + 1))
  | s, 0 => .one s
  | 0, j + 1 => .one 0
  | s + 1, j + 1 => by
    have h := Cost.binomial s j
    have := Cost.split (h.mono (Nat.le_succ _)) h (Cost.binomial s (j + 1))
    show Cost (reach (j + 1) (s + 1) + reach j (s + 1)) _ (effort (j + 1) (s + 1) + 2 * effort j (s + 1))
    rwa [Nat.add_comm (reach j (s + 1)), show effort j (s + 1) + effort j (s + 1) + effort (j + 1) (s + 1) =
      effort (j + 1) (s + 1) + 2 * effort j (s + 1) by omega] at this

/-- Full depth gives back Bennett's numbers. -/
theorem binomial_full : ∀ (s j : Nat), s ≤ j → reach j (s + 1) = 2 ^ s ∧ effort j (s + 1) = 3 ^ s
  | 0, 0, _ => ⟨rfl, rfl⟩
  | 0, j + 1, _ => ⟨rfl, rfl⟩
  | s + 1, j + 1, h => by
    have a := binomial_full s (j + 1) (by omega)
    have b := binomial_full s j (by omega)
    constructor
    · show reach (j + 1) (s + 1) + reach j (s + 1) = _
      rw [a.1, b.1, Nat.pow_succ]; omega
    · show effort (j + 1) (s + 1) + 2 * effort j (s + 1) = _
      rw [a.2, b.2, Nat.pow_succ]; omega

/-! ### A certificate for a lower bound on time

`T s n` is a table of prices. If it never rises faster than the recursion allows, it is a lower bound for every
strategy. -/

structure PriceTable (N S : Nat) (T : Nat → Nat → Nat) : Prop where
  first : ∀ s, s < S → T (s + 1) 1 ≤ 1
  step : ∀ s n m, s < S → n ≤ N → 1 ≤ m → m < n → T (s + 1) n ≤ T (s + 1) m + T s m + T s (n - m)

theorem PriceTable.le_cost {N S : Nat} {T : Nat → Nat → Nat} (h : PriceTable N S T) {n s L : Nat} (c : Cost n s L)
    (hn : n ≤ N) (hs : s ≤ S) : T s n ≤ L := by
  induction c with
  | one s => exact h.first s hs
  | @split m k s a b c ca cb cc i j l =>
    have := h.step s (m + k) m hs hn ca.pos.1 (by have := cc.pos; omega)
    rw [Nat.add_sub_cancel_left] at this
    have := i (by omega) hs
    have := j (by omega) (by omega)
    have := l (by omega) (by omega)
    omega

theorem PriceTable.bound {N S : Nat} {T : Nat → Nat → Nat} (h : PriceTable N S T) {n s : Nat} {σ : List Nat}
    (hn : 1 ≤ n) (hN : n ≤ N) (hs : s ≤ S) (r : Run (path n) s empty σ 0 (single n)) : T s n ≤ σ.length := by
  obtain ⟨L, k, c⟩ := run_cost n hn r
  exact Nat.le_trans (h.le_cost c hN hs) k

/-! ## 4. Strategies that meet the erasure law -/

theorem Run.lift {n N s e : Nat} {A B : Config} {σ : List Nat} (h : Run (path n) s A σ e B) (hN : n ≤ N)
    (hA : ∀ x, n < x → A x = false) : Run (path N) s A σ e B := by
  have key : ∀ {ρ : List Nat} {e : Nat} {D : Config}, Run (path n) s A ρ e D → count N D = count n D := by
    intro ρ e D r
    obtain ⟨k, rfl⟩ := Nat.le.dest hN
    rw [count_shift, count_congr (C := shift n D) (D := empty) (n := k) fun v h _ => ?_, count_empty]; · rfl
    have := r.outside (w := v + n) (fun q => by have : v + n ≤ n := q.2; omega)
    simp [shift, empty, this, hA (v + n) (by omega)]
  induction h with
  | start => exact .start
  | move v h a b c ih =>
    exact .move v ih ⟨a.1, Nat.le_trans a.2 hN⟩ b (by have := key (.move v h a b c); show count N _ ≤ s; rw [this]; exact c)
  | erase v h a b c d ih =>
    exact .erase v ih ⟨a.1, Nat.le_trans a.2 hN⟩ b c
      (by have := key (.erase v h a b c d); show count N _ ≤ s; rw [this]; exact d)

theorem single_far {n x : Nat} (h : x ≠ n) : single n x = false := by simp [single, h]
theorem single_same (n : Nat) : single n n = true := by simp [single]

/-- Taking a pebble away is always allowed; it costs at most one erasure. -/
theorem Run.discard {G : Dag} {s : Nat} {B : Config} {v : Nat} (a : G.IsNode v) (hv : B v = true)
    (cap : count G.size B ≤ s) : ∃ e, e ≤ 1 ∧ Run G s B [v] e (toggle B v) := by
  have := count_remove hv a.1 a.2
  by_cases h : G.Ready B v
  · exact ⟨0, by omega, .move v .start a h (by omega)⟩
  · exact ⟨1, by omega, .erase v .start a hv h (by omega)⟩

theorem Cost.exists : ∀ {s n : Nat}, 1 ≤ n → n ≤ 2 ^ s → ∃ L, Cost n (s + 1) L
  | 0, n, h, k => ⟨1, by obtain rfl : n = 1 := by omega
                         exact .one 0⟩
  | s + 1, n, h, k => by
    by_cases q : n ≤ 2 ^ s
    · obtain ⟨L, c⟩ := Cost.exists h q; exact ⟨L, c.mono (Nat.le_succ _)⟩
    · rw [Nat.pow_succ] at k
      obtain ⟨a, ca⟩ := Cost.exists (s := s) (n := n - 2 ^ s) (by omega) (by omega)
      have := Cost.split (ca.mono (Nat.le_succ _)) ca (Cost.bennett s)
      exact ⟨_, by rwa [show n - 2 ^ s + 2 ^ s = n by omega] at this⟩

/-- Every length the law allows is reached. -/
theorem erasure_witness {s : Nat} : ∀ (e : Nat) {n : Nat}, 1 ≤ n → n ≤ (e + 2) * 2 ^ s →
    ∃ σ e', e' ≤ e ∧ Run (path n) (s + 2) empty σ e' (single n)
  | 0, n, h, k => by
    obtain ⟨L, c⟩ := Cost.exists (s := s + 1) h (by rw [Nat.pow_succ]; omega)
    obtain ⟨σ, r, _⟩ := c.run_empty
    exact ⟨σ, 0, Nat.le_refl 0, r⟩
  | e + 1, n, h, k => by
    have K := Nat.two_pow_pos s
    by_cases q : n ≤ (e + 2) * 2 ^ s
    · obtain ⟨σ, e', h₁, r⟩ := erasure_witness e h q
      exact ⟨σ, e', by omega, r⟩
    · have k' : n ≤ (e + 2) * 2 ^ s + 2 ^ s := by rw [show e + 1 + 2 = (e + 2) + 1 by omega, Nat.add_mul] at k; omega
      have q' : 2 * 2 ^ s ≤ (e + 2) * 2 ^ s := Nat.mul_le_mul_right _ (by omega)
      obtain ⟨m, rfl⟩ : ∃ m, n = m + 2 ^ s := ⟨n - 2 ^ s, by omega⟩
      obtain ⟨σ, e', h₁, r⟩ := erasure_witness (s := s) e (n := m) (by omega) (by omega)
      have r := r.lift (N := m + 2 ^ s) (by omega) fun _ _ => rfl
      have hc : count (m + 2 ^ s) (single m) = 1 := count_single (by omega) (by omega)
      obtain ⟨ρ, r', _⟩ := (Cost.bennett s).run (N := m + 2 ^ s) (S := s + 2) (b := m) (A := single m)
        (Nat.le_refl _) (.inr (single_same m)) (fun x h _ => single_far (by omega)) (by omega)
      have hp := count_place (single_far (n := m) (x := m + 2 ^ s) (by omega)) (n := m + 2 ^ s) (by omega) (Nat.le_refl _)
      obtain ⟨f, hf, r''⟩ := Run.discard (G := path (m + 2 ^ s)) (s := s + 2) (B := toggle (single m) (m + 2 ^ s)) (v := m)
        ⟨by omega, by show m ≤ m + 2 ^ s; omega⟩ (by rw [toggle_ne _ (by omega)]; exact single_same m)
        (by show count (m + 2 ^ s) _ ≤ _; omega)
      rw [show toggle (toggle (single m) (m + 2 ^ s)) m = single (m + 2 ^ s) by
        rw [toggle_comm, ← empty_toggle m, toggle_toggle, empty_toggle]] at r''
      exact ⟨_, e' + 0 + f, by omega, (r.trans r').trans r''⟩

/-- The least number of erasures: `ceil(n / 2 ^ (s - 2)) - 2`. -/
def minErasures (n s : Nat) : Nat := (n + 2 ^ (s - 2) - 1) / 2 ^ (s - 2) - 2

/-- **Exact space against erasure.** With `s ≥ 2` pebbles, node `n` can be computed with at most `e` erasures and
nothing left behind if and only if `ceil(n / 2 ^ (s - 2)) - 2 ≤ e`. -/
theorem erasures_exact {n s e : Nat} (hn : 1 ≤ n) (hs : 2 ≤ s) :
    (∃ σ e', e' ≤ e ∧ Run (path n) s empty σ e' (single n)) ↔ minErasures n s ≤ e := by
  obtain ⟨t, rfl⟩ : ∃ t, s = t + 2 := ⟨s - 2, by omega⟩
  have K := Nat.two_pow_pos t
  have form : minErasures n (t + 2) ≤ e ↔ n ≤ (e + 2) * 2 ^ t := by
    unfold minErasures
    rw [Nat.add_sub_cancel, Nat.sub_le_iff_le_add, ← Nat.lt_succ_iff, Nat.div_lt_iff_lt_mul K, Nat.succ_mul]
    omega
  rw [form]
  constructor
  · rintro ⟨σ, e', h, r⟩
    have := erasure_law hn r
    have q : (e' + 2) * 2 ^ t ≤ (e + 2) * 2 ^ t := Nat.mul_le_mul_right _ (by omega)
    rw [show t + 2 - 1 = t + 1 by omega, Nat.pow_succ, ← Nat.mul_assoc] at this
    omega
  · exact fun h => erasure_witness e hn h

/-- **When dissipation can vanish.** A run without erasures exists exactly up to node `2 ^ (s - 1)`. -/
theorem reversible_iff {n s : Nat} (hn : 1 ≤ n) (hs : 1 ≤ s) :
    (∃ σ, Run (path n) s empty σ 0 (single n)) ↔ n ≤ 2 ^ (s - 1) := by
  constructor
  · rintro ⟨σ, r⟩; exact reversible_ceiling hn r
  · intro h
    obtain ⟨t, rfl⟩ : ∃ t, s = t + 1 := ⟨s - 1, by omega⟩
    obtain ⟨L, c⟩ := Cost.exists hn h
    obtain ⟨σ, r, _⟩ := c.run_empty
    exact ⟨σ, r⟩

/-- From a pebble at `b`, `j` more pebbles reach `b + 2 ^ j - 1` if pebbles may stay behind. -/
theorem climb {N S : Nat} : ∀ (j : Nat) {b : Nat} {A : Config}, (b = 0 ∨ A b = true) → (∀ x, b < x → A x = false) →
    b + 2 ^ j - 1 ≤ N → count N A + j ≤ S → 1 ≤ j → ∃ σ B, Run (path N) S A σ 0 B ∧ B (b + 2 ^ j - 1) = true
  | 0, _, _, _, _, _, _, h => by omega
  | j + 1, b, A, hb, free, hN, cap, _ => by
    have K := Nat.two_pow_pos j
    rw [Nat.pow_succ] at hN ⊢
    obtain ⟨σ, r, _⟩ := (Cost.bennett j).run (N := N) (S := S) (b := b) (A := A) (by omega) hb
      (fun x h _ => free x h) cap
    have on : toggle A (b + 2 ^ j) (b + 2 ^ j) = true := by rw [toggle_same, free _ (by omega)]; rfl
    rcases Nat.eq_zero_or_pos j with z | z
    · subst z; exact ⟨σ, _, r, on⟩
    · have := count_place (free (b + 2 ^ j) (by omega)) (n := N) (by omega) (by omega)
      obtain ⟨ρ, B, r', hB⟩ := climb (N := N) (S := S) j (b := b + 2 ^ j) (A := toggle A (b + 2 ^ j)) (.inr on)
        (fun x h => by rw [toggle_ne _ (by omega)]; exact free x (by omega)) (by omega) (by omega) z
      exact ⟨_, B, r.trans r', by rwa [show b + 2 ^ j * 2 - 1 = b + 2 ^ j + 2 ^ j - 1 by omega]⟩

/-- **The reach bound is sharp.** With `e` erasures and `s + 2` pebbles, node `2 ^ (s + 2) - 1 + e * 2 ^ s` is reached. -/
theorem reach_sharp (s e : Nat) : ∃ σ e' C, e' ≤ e ∧ Run (path (4 * 2 ^ s - 1 + e * 2 ^ s)) (s + 2) empty σ e' C ∧
    C (4 * 2 ^ s - 1 + e * 2 ^ s) = true := by
  have K := Nat.two_pow_pos s
  have q : (e + 2) * 2 ^ s = e * 2 ^ s + 2 * 2 ^ s := Nat.add_mul _ _ _
  obtain ⟨σ, e', h, r⟩ := erasure_witness (s := s) e (n := (e + 2) * 2 ^ s) (by omega) (Nat.le_refl _)
  have r := r.lift (N := 4 * 2 ^ s - 1 + e * 2 ^ s) (by omega) fun _ _ => rfl
  obtain ⟨ρ, C, r', hC⟩ := climb (N := 4 * 2 ^ s - 1 + e * 2 ^ s) (S := s + 2) (s + 1) (b := (e + 2) * 2 ^ s)
    (A := single ((e + 2) * 2 ^ s)) (.inr (single_same _)) (fun x h => single_far (by omega))
    (by rw [Nat.pow_succ]; omega) (by rw [count_single (by omega) (by omega)]; omega) (by omega)
  rw [show (e + 2) * 2 ^ s + 2 ^ (s + 1) - 1 = 4 * 2 ^ s - 1 + e * 2 ^ s by rw [Nat.pow_succ]; omega] at hC
  exact ⟨_, e' + 0, C, by omega, r.trans r', hC⟩
section Thermo
attribute [local instance] Semiring.natCast
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

theorem mul_nonneg {a b : K} (ha : 0 ≤ a) (hb : 0 ≤ b) : 0 ≤ a * b := OrderedRing.mul_nonneg ha hb
theorem mul_pos {a b : K} (ha : 0 < a) (hb : 0 < b) : 0 < a * b := OrderedRing.mul_pos ha hb

theorem sq_nonneg (x : K) : 0 ≤ x * x := by
  rcases Std.le_total (a := 0) (b := x) with h | h
  · exact mul_nonneg h h
  · have := mul_nonneg (a := -x) (b := -x) (by grind) (by grind)
    grind

theorem le_of_mul_le {a b c : K} (hc : 0 < c) (h : c * a ≤ c * b) : a ≤ b := by
  rcases Std.le_total (a := a) (b := b) with k | k
  · exact k
  · by_cases q : a = b
    · grind
    · have := mul_pos (a := c) (b := a - b) hc (by grind)
      grind

theorem lt_of_mul_lt {a b c : K} (hc : 0 < c) (h : c * a < c * b) : a < b := by
  rcases Std.le_total (a := b) (b := a) with k | k
  · have := mul_nonneg (a := c) (b := a - b) (by grind) (by grind)
    grind
  · grind

theorem mul_le_mul_left {a b c : K} (hc : 0 ≤ c) (h : a ≤ b) : c * a ≤ c * b := by
  have := mul_nonneg (a := c) (b := b - a) hc (by grind)
  grind

theorem inv_pos {a : K} (h : 0 < a) : 0 < 1 / a := by
  refine lt_of_mul_lt h ?_
  have : a * (1 / a) = 1 := by grind
  rw [this]; grind

theorem div_pos {a b : K} (ha : 0 < a) (hb : 0 < b) : 0 < a / b := by
  have := mul_pos ha (inv_pos hb); grind

theorem div_nonneg {a b : K} (ha : 0 ≤ a) (hb : 0 < b) : 0 ≤ a / b := by
  have := mul_nonneg ha (b := 1 / b) (by have := inv_pos hb; grind); grind

/-- `f 0 + ... + f (n - 1)`. -/
def sum : Nat → (Nat → K) → K
  | 0, _ => 0
  | n + 1, f => sum n f + f n

theorem sum_congr {f g : Nat → K} : ∀ {n : Nat}, (∀ i, i < n → f i = g i) → sum n f = sum n g
  | 0, _ => rfl
  | n + 1, h => by
    show sum n f + f n = sum n g + g n
    rw [sum_congr fun i hi => h i (Nat.lt_succ_of_lt hi), h n (Nat.lt_succ_self n)]

theorem sum_add (f g : Nat → K) (n : Nat) : sum n (fun i => f i + g i) = sum n f + sum n g := by
  induction n with
  | zero => show (0 : K) = 0 + 0; grind
  | succ n ih => show sum n _ + (f n + g n) = (sum n f + f n) + (sum n g + g n); rw [ih]; grind

theorem sum_mul (a : K) (f : Nat → K) (n : Nat) : sum n (fun i => a * f i) = a * sum n f := by
  induction n with
  | zero => show (0 : K) = a * 0; grind
  | succ n ih => show sum n _ + a * f n = a * (sum n f + f n); rw [ih]; grind

theorem sum_const (a : K) (n : Nat) : sum n (fun _ => a) = (n : K) * a := by
  induction n with
  | zero => show (0 : K) = ((0 : Nat) : K) * a; rw [Semiring.natCast_zero]; grind
  | succ n ih => show sum n _ + a = _; rw [ih, Semiring.natCast_succ]; grind

theorem sum_nonneg {f : Nat → K} : ∀ {n : Nat}, (∀ i, i < n → 0 ≤ f i) → 0 ≤ sum n f
  | 0, _ => Std.le_refl 0
  | n + 1, h => by
    have a := sum_nonneg fun i hi => h i (Nat.lt_succ_of_lt hi)
    have b := h n (Nat.lt_succ_self n)
    show 0 ≤ sum n f + f n
    grind

theorem sum_le {f g : Nat → K} {n : Nat} (h : ∀ i, i < n → f i ≤ g i) : sum n f ≤ sum n g := by
  have := sum_nonneg (f := fun i => g i + (-1) * f i) (n := n) fun i hi => by have := h i hi; grind
  rw [sum_add, sum_mul] at this; grind

theorem sum_eq_zero {f : Nat → K} : ∀ {n : Nat}, (∀ i, i < n → 0 ≤ f i) → sum n f = 0 → ∀ i, i < n → f i = 0
  | 0, _, _, i, hi => absurd hi (Nat.not_lt_zero i)
  | n + 1, h, e, i, hi => by
    have a := sum_nonneg fun i hi => h i (Nat.lt_succ_of_lt hi)
    have b := h n (Nat.lt_succ_self n)
    have e' : sum n f + f n = 0 := e
    rcases Nat.lt_succ_iff_lt_or_eq.1 hi with k | k
    · exact sum_eq_zero (fun i hi => h i (Nat.lt_succ_of_lt hi)) (by grind) i k
    · rw [k]; grind

theorem sum_pos {f : Nat → K} {n : Nat} (hn : 1 ≤ n) (h : ∀ i, i < n → 0 < f i) : 0 < sum n f := by
  obtain ⟨m, rfl⟩ : ∃ m, n = m + 1 := ⟨n - 1, by omega⟩
  have a := sum_nonneg (f := f) (n := m) fun i hi => by have := h i (by omega); grind
  have b := h m (by omega)
  show 0 < sum m f + f m
  grind

theorem sum_telescope (v : Nat → K) (n : Nat) : sum n (fun i => v (i + 1) - v i) = v n - v 0 := by
  induction n with
  | zero => show (0 : K) = v 0 - v 0; grind
  | succ n ih => show sum n _ + (v (n + 1) - v n) = _; rw [ih]; grind

/-- **Margin certificate:** `scale * (cost - floor) = sum of price * slack`, with a positive scale and nothing
negative on the right. -/
structure Margin (cost floor scale : K) (n : Nat) (price slack : Nat → K) : Prop where
  scale_pos : 0 < scale
  price_nonneg : ∀ i, i < n → 0 ≤ price i
  slack_nonneg : ∀ i, i < n → 0 ≤ slack i
  identity : scale * (cost - floor) = sum n fun i => price i * slack i

section
variable {cost floor scale : K} {n : Nat} {price slack : Nat → K}

theorem Margin.bound (h : Margin cost floor scale n price slack) : floor ≤ cost := by
  have := sum_nonneg (f := fun i => price i * slack i) (n := n) fun i hi =>
    mul_nonneg (h.price_nonneg i hi) (h.slack_nonneg i hi)
  rw [← h.identity] at this
  have := le_of_mul_le (a := 0) (b := cost - floor) h.scale_pos (by grind)
  grind

theorem Margin.tight (h : Margin cost floor scale n price slack) :
    cost = floor ↔ ∀ i, i < n → price i * slack i = 0 := by
  have hs := h.scale_pos
  constructor
  · intro e
    refine sum_eq_zero (fun i hi => mul_nonneg (h.price_nonneg i hi) (h.slack_nonneg i hi)) ?_
    rw [← h.identity, e]; grind
  · intro z
    have := h.identity
    rw [sum_congr (g := fun _ => (0 : K)) z, sum_const] at this
    grind

/-- With positive prices and squares as slacks, the floor is met only where every square vanishes. -/
theorem Margin.tight_square {x : Nat → K} (h : Margin cost floor scale n price fun i => x i * x i)
    (hp : ∀ i, i < n → 0 < price i) : cost = floor ↔ ∀ i, i < n → x i = 0 := by
  rw [h.tight]
  constructor
  · intro z i hi; have := z i hi; have := hp i hi; grind
  · intro z i hi; rw [z i hi]; grind
end
/-! ## 10. Many gates in a fixed time -/

/-- Heat of `n` gates that each move the charge `Q` through `R`, gate `i` lasting `t i`. -/
def gates (R Q : K) (t : Nat → K) (n : Nat) : K := sum n fun i => R * Q * Q / t i

theorem gates_margin {R Q : K} {t : Nat → K} {n : Nat} (hR : 0 < R) (hn : 1 ≤ n) (ht : ∀ i, i < n → 0 < t i) :
    Margin (gates R Q t n * sum n t) (R * Q * Q * (n : K) * (n : K)) (sum n t) n (fun i => R * Q * Q / t i)
      fun i => (sum n t - (n : K) * t i) * (sum n t - (n : K) * t i) := by
  have hp : 0 ≤ R * Q * Q := by have := mul_nonneg (a := R) (by grind) (sq_nonneg Q); grind
  refine ⟨sum_pos hn ht, fun i hi => div_nonneg hp (ht i hi), fun _ _ => sq_nonneg _, ?_⟩
  generalize hT : sum n t = T
  have e : sum n (fun i => R * Q * Q / t i * ((T - (n : K) * t i) * (T - (n : K) * t i))) =
      T * T * gates R Q t n + (n : K) * (-(2 * (n : K) * T * (R * Q * Q))) + R * Q * Q * (n : K) * (n : K) * sum n t := by
    rw [gates, ← sum_const, ← sum_mul, ← sum_mul, ← sum_add, ← sum_add]
    exact sum_congr fun i hi => by have := ht i hi; grind
  rw [e, hT]; grind

/-- **Latency wall:** `n` gates within total time `T` lose at least `R Q ^ 2 n ^ 2 / T`. -/
theorem gates_floor {R Q : K} {t : Nat → K} {n : Nat} (hR : 0 < R) (hn : 1 ≤ n) (ht : ∀ i, i < n → 0 < t i) :
    R * Q * Q * (n : K) * (n : K) ≤ gates R Q t n * sum n t := (gates_margin hR hn ht).bound

theorem gates_unique {R Q : K} {t : Nat → K} {n : Nat} (hR : 0 < R) (hQ : Q ≠ 0) (hn : 1 ≤ n) (ht : ∀ i, i < n → 0 < t i) :
    gates R Q t n * sum n t = R * Q * Q * (n : K) * (n : K) ↔ ∀ i, i < n → t i = sum n t / (n : K) := by
  have hm : 0 < (n : K) := OrderedRing.pos_natCast_of_pos n hn
  have hq : 0 < Q * Q := by have := sq_nonneg Q; have : Q * Q ≠ 0 := fun z => hQ (by grind); grind
  rw [(gates_margin hR hn ht).tight_square fun i hi => div_pos (by have := mul_pos hR hq; grind) (ht i hi)]
  constructor
  · intro h i hi; have := h i hi; grind
  · intro h i hi; have := h i hi; grind

theorem gates_uniform {R Q T : K} {n : Nat} (hn : 1 ≤ n) (hT : 0 < T) :
    gates R Q (fun _ => T / (n : K)) n = R * Q * Q * (n : K) * (n : K) / T ∧ sum n (fun _ => T / (n : K)) = T := by
  have hm : 0 < (n : K) := OrderedRing.pos_natCast_of_pos n hn
  constructor
  · rw [gates, sum_const]; grind
  · rw [sum_const]; grind

theorem cast_sq_le {L M : Nat} (h : L ≤ M) : (L : K) * (L : K) ≤ (M : K) * (M : K) := by
  rw [← Semiring.natCast_mul, ← Semiring.natCast_mul]
  exact OrderedRing.natCast_le_natCast_of_le _ _ (Nat.mul_le_mul h h)

/-- **Pebbles, time and drag together.** `L` is the least number of moves for node `n` with `s` pebbles. Every
reversible strategy loses at least `R Q ^ 2 L ^ 2 / T` within total time `T`, although it erases nothing. -/
theorem pareto_wall {R Q : K} {n s L : Nat} (hR : 0 < R) (hn : 1 ≤ n) (c : Cost n s L) (least : ∀ L', Cost n s L' → L ≤ L')
    {σ : List Nat} (r : Run (path n) s empty σ 0 (single n)) {t : Nat → K} (ht : ∀ i, i < σ.length → 0 < t i) :
    R * Q * Q * (L : K) * (L : K) ≤ gates R Q t σ.length * sum σ.length t := by
  have hL := (least_moves hn c least).2 σ r
  have a := gates_floor (Q := Q) hR (Nat.le_trans c.pos.2.2 hL) ht
  have p : 0 ≤ R * (Q * Q) := mul_nonneg (by grind) (sq_nonneg Q)
  have b := mul_le_mul_left p (cast_sq_le (K := K) hL)
  grind

/-- The wall is met at every total time. -/
theorem pareto_wall_met {R Q T : K} {n s L : Nat} (hT : 0 < T) (c : Cost n s L) :
    ∃ σ, Run (path n) s empty σ 0 (single n) ∧ gates R Q (fun _ => T / (σ.length : K)) σ.length =
      R * Q * Q * (L : K) * (L : K) / T ∧ sum σ.length (fun _ => T / (σ.length : K)) = T := by
  obtain ⟨σ, r, l⟩ := c.run_empty
  subst l
  exact ⟨σ, r, gates_uniform c.pos.2.2 hT⟩
/-- Drag `A / t` plus a cost `B t` that grows with exposure. -/
def dual (A B t : K) : K := A / t + B * t

theorem dual_square {A B t : K} (ht : 0 < t) : dual A B t * dual A B t - 4 * A * B = (A / t - B * t) * (A / t - B * t) := by
  unfold dual; grind

/-- **Floor at every speed:** the square of the loss is at least `4 A B`. -/
theorem dual_floor {A B t : K} (ht : 0 < t) : 4 * A * B ≤ dual A B t * dual A B t := by
  have := dual_square (A := A) (B := B) ht
  have := sq_nonneg (A / t - B * t); grind

/-- **Certificate:** `t * (loss - 2 B t0) = B * (t - t0) ^ 2` when `A = B t0 ^ 2`. -/
theorem dual_margin {A B t t0 : K} (hB : 0 ≤ B) (ht : 0 < t) (h : A = B * t0 * t0) :
    Margin (dual A B t) (2 * B * t0) t 1 (fun _ => B) fun _ => (t - t0) * (t - t0) := by
  refine ⟨ht, fun _ _ => hB, fun _ _ => sq_nonneg _, ?_⟩
  show _ = 0 + _
  unfold dual; subst h; grind

/-- **One best speed.** -/
theorem dual_unique {A B t t0 : K} (hB : 0 < B) (ht : 0 < t) (h : A = B * t0 * t0) :
    2 * B * t0 ≤ dual A B t ∧ (dual A B t = 2 * B * t0 ↔ t = t0) := by
  have m := dual_margin (by grind) ht h
  refine ⟨m.bound, ?_⟩
  rw [m.tight_square fun _ _ => hB]
  constructor
  · intro z; have := z 0 (by omega); grind
  · intro z _ _; grind

/-- **At the best speed drag and reset cost are equal.** -/
theorem dual_balance {A B t : K} (ht : 0 < t) : A / t = B * t ↔ A = B * t * t := by
  constructor <;> intro h <;> grind
/-- Loss of a protected run: drag, exposure of all gates at rate `B`, and erasures. -/
def protectedLoss (R Q B ε : K) (t : Nat → K) (σ : List Nat) (e : Nat) : K :=
  (sum σ.length fun i => dual (R * Q * Q) B (t i)) + ε * (e : K)

/-- **Fault-tolerant wall.** With `R Q ^ 2 = B t0 ^ 2`, every reversible strategy for node `n` with `s` pebbles loses at
least `2 B t0` per move, so `2 B t0 L` in all, at any choice of speeds. -/
theorem fault_tolerant_wall {R Q B ε t0 : K} {n s L : Nat} (hB : 0 < B) (ht0 : 0 < t0) (hA : R * Q * Q = B * t0 * t0)
    (hn : 1 ≤ n) (c : Cost n s L) (least : ∀ L', Cost n s L' → L ≤ L') {σ : List Nat}
    (r : Run (path n) s empty σ 0 (single n)) {t : Nat → K} (ht : ∀ i, i < σ.length → 0 < t i) :
    2 * B * t0 * (L : K) ≤ protectedLoss R Q B ε t σ 0 := by
  have hL := (least_moves hn c least).2 σ r
  have a := sum_le (n := σ.length) (f := fun _ => 2 * B * t0) fun i hi => (dual_unique hB (ht i hi) hA).1
  rw [sum_const] at a
  have b := mul_le_mul_left (c := 2 * B * t0) (by have := mul_pos hB ht0; grind) (OrderedRing.natCast_le_natCast_of_le (R := K) _ _ hL)
  unfold protectedLoss; rw [Semiring.natCast_zero]; grind

/-- The wall is met by the shortest strategy with every gate lasting `t0`. -/
theorem fault_tolerant_met {R Q B ε t0 : K} {n s L : Nat} (hB : 0 < B) (ht0 : 0 < t0) (hA : R * Q * Q = B * t0 * t0)
    (c : Cost n s L) : ∃ σ, Run (path n) s empty σ 0 (single n) ∧ protectedLoss R Q B ε (fun _ => t0) σ 0 = 2 * B * t0 * (L : K) := by
  obtain ⟨σ, r, l⟩ := c.run_empty
  refine ⟨σ, r, ?_⟩
  unfold protectedLoss
  rw [sum_congr (g := fun _ => 2 * B * t0) fun i _ => ((dual_unique hB ht0 hA).2).2 rfl, sum_const, l, Semiring.natCast_zero]
  grind
end Thermo

/-! ## 12. A finite supply of fresh bits only postpones the reset -/

/-- **Ledger.** `bank` fresh bits at the start, `need` used per cycle, `reset i` bits erased and returned in cycle `i`. -/
theorem ledger {bank need : Nat} {fresh reset : Nat → Nat} (h0 : fresh 0 = bank)
    (step : ∀ i, fresh (i + 1) + need = fresh i + reset i) : ∀ c, fresh c + c * need = bank + (List.range c).foldl (fun a i => a + reset i) 0
  | 0 => by simp [h0]
  | c + 1 => by
    have := ledger h0 step c
    have := step c
    rw [List.range_succ, List.foldl_append, Nat.add_mul]; simp; omega

/-- Without any reset the bank lasts at most `bank / need` cycles. -/
theorem bank_lifetime {bank need c : Nat} {fresh : Nat → Nat} (hn : 0 < need) (h0 : fresh 0 = bank)
    (step : ∀ i, i < c → fresh (i + 1) + need = fresh i) : c ≤ bank / need := by
  rw [Nat.le_div_iff_mul_le hn]
  have : ∀ k, k ≤ c → fresh k + k * need = bank := by
    intro k
    induction k with
    | zero => intro _; simp [h0]
    | succ k ih => intro hk; have := ih (by omega); have := step k (by omega); rw [Nat.add_mul]; omega
  have := this c (Nat.le_refl c); omega

/-- The bound is met. -/
theorem bank_lifetime_met (bank need : Nat) : ∃ fresh : Nat → Nat, fresh 0 = bank ∧
    ∀ i, i < bank / need → fresh (i + 1) + need = fresh i := by
  refine ⟨fun i => bank - i * need, by simp, fun i hi => ?_⟩
  have : (i + 1) * need ≤ bank := Nat.le_trans (Nat.mul_le_mul_right _ hi) (Nat.div_mul_le_self bank need)
  rw [Nat.add_mul] at this
  show bank - (i + 1) * need + need = bank - i * need
  rw [Nat.add_mul]; omega

theorem pigeonhole : ∀ {N m : Nat} {f : Nat → Nat}, (∀ i, i < m → f i < N) → (∀ i j, i < m → j < m → f i = f j → i = j) → m ≤ N
  | 0, m, f, b, _ => by
    refine Classical.byContradiction fun h => ?_
    have := b 0 (by omega); omega
  | N + 1, m, f, b, inj => by
    by_cases h : ∃ i, i < m ∧ f i = N
    · obtain ⟨k, hk, fk⟩ := h
      have := pigeonhole (N := N) (m := m - 1) (f := fun i => if i = k then f (m - 1) else f i)
        (fun i hi => by
          by_cases q : i = k
          · simp only [q, ite_true]
            have : f (m - 1) ≠ N := fun z => by have := inj (m - 1) k (by omega) hk (by omega); omega
            have := b (m - 1) (by omega); omega
          · simp only [q, ite_false]
            have : f i ≠ N := fun z => q (inj i k (by omega) hk (by omega))
            have := b i (by omega); omega)
        (fun i j hi hj e => by
          by_cases q : i = k <;> by_cases p : j = k <;> simp only [q, p, ite_true, ite_false] at e
          · omega
          · have := inj _ _ (by omega) (by omega) e; omega
          · have := inj _ _ (by omega) (by omega) e; omega
          · exact inj _ _ (by omega) (by omega) e)
      omega
    · have := pigeonhole (N := N) (m := m) (f := f) (fun i hi => by
        have : f i ≠ N := fun z => h ⟨i, hi, z⟩
        have := b i hi; omega) inj
      omega

/-- The machine after `c` cycles. Cycle `i` takes the state and a syndrome in `0..q-1` to a new state; the number
`m` lists the syndromes in base `q`. -/
def history (step : Nat → Nat → Nat → Nat) (q x : Nat) : Nat → Nat → Nat
  | 0, _ => x
  | c + 1, m => step c (history step q x c (m / q)) (m % q)

/-- Logically reversible cycles keep every syndrome history apart. -/
theorem history_injective {step : Nat → Nat → Nat → Nat} {q : Nat} (hq : 0 < q)
    (rev : ∀ c x y a b, a < q → b < q → step c x a = step c y b → x = y ∧ a = b) (x : Nat) :
    ∀ c m m', m < q ^ c → m' < q ^ c → history step q x c m = history step q x c m' → m = m'
  | 0, m, m', h, h', _ => by simp at h h'; omega
  | c + 1, m, m', h, h', e => by
    rw [Nat.pow_succ] at h h'
    obtain ⟨a, b⟩ := rev c _ _ _ _ (Nat.mod_lt _ hq) (Nat.mod_lt _ hq) e
    have := history_injective hq rev x c (m / q) (m' / q) ((Nat.div_lt_iff_lt_mul hq).2 h) ((Nat.div_lt_iff_lt_mul hq).2 h') a
    rw [← Nat.div_add_mod m q, ← Nat.div_add_mod m' q, this, b]

/-- **No reversible bookkeeping beats the count.** If every cycle is logically reversible, can absorb each of the
`2 ^ need` syndromes and all states fit into `bank` bits, then there are at most `bank / need` cycles. -/
theorem bank_exhausted {step : Nat → Nat → Nat → Nat} {bank need c x : Nat} (hn : 0 < need)
    (rev : ∀ c x y a b, a < 2 ^ need → b < 2 ^ need → step c x a = step c y b → x = y ∧ a = b)
    (fits : ∀ m, m < (2 ^ need) ^ c → history step (2 ^ need) x c m < 2 ^ bank) : c ≤ bank / need := by
  have := pigeonhole fits (history_injective (Nat.two_pow_pos need) rev x c)
  rw [← Nat.pow_mul] at this
  rw [Nat.le_div_iff_mul_le hn, Nat.mul_comm]
  exact (Nat.pow_le_pow_iff_right (by omega)).1 this
end ReversiblePebblingThermo
