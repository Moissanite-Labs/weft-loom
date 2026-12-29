/-
Finite types, ordered fields and exact finite sums.
Everything in this project imports only `Init`.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

/-! ### Order facts in a linearly ordered field

Every theorem is stated for an arbitrary linearly ordered field `K`. The rationals are one, and so are the
real numbers. -/

section Order
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

theorem mul_nonneg {a b : K} (ha : 0 ≤ a) (hb : 0 ≤ b) : 0 ≤ a * b := OrderedRing.mul_nonneg ha hb
theorem mul_pos {a b : K} (ha : 0 < a) (hb : 0 < b) : 0 < a * b := OrderedRing.mul_pos ha hb
theorem lt_or_le (a b : K) : a < b ∨ b ≤ a := by grind

theorem sq_nonneg (x : K) : 0 ≤ x * x := by
  rcases Std.le_total (a := 0) (b := x) with h | h
  · exact mul_nonneg h h
  · have := mul_nonneg (a := -x) (b := -x) (by grind) (by grind)
    grind

theorem sq_pos {x : K} (h : x ≠ 0) : 0 < x * x := by
  have := sq_nonneg x
  by_cases e : x * x = 0
  · exact absurd (by grind) h
  · grind

theorem mul_le_mul_left {a b c : K} (hc : 0 ≤ c) (h : a ≤ b) : c * a ≤ c * b := by
  have := mul_nonneg hc (show 0 ≤ b - a by grind)
  grind

theorem mul_lt_mul_left {a b c : K} (hc : 0 < c) (h : a < b) : c * a < c * b := by
  have := mul_pos hc (show 0 < b - a by grind)
  grind

theorem le_of_mul_le_mul {a b c : K} (hc : 0 < c) (h : c * a ≤ c * b) : a ≤ b := by
  rcases lt_or_le b a with k | k
  · have := mul_lt_mul_left hc k; grind
  · exact k

theorem lt_of_mul_lt_mul {a b c : K} (hc : 0 < c) (h : c * a < c * b) : a < b := by
  rcases lt_or_le a b with k | k
  · exact k
  · have := mul_le_mul_left (c := c) (by grind) k; grind

theorem pos_of_mul_pos {a b : K} (ha : 0 < a) (h : 0 < a * b) : 0 < b := by
  rcases lt_or_le 0 b with k | k
  · exact k
  · have := mul_nonneg (a := a) (b := -b) (by grind) (by grind)
    grind

theorem inv_pos {a : K} (h : 0 < a) : 0 < a⁻¹ := by
  have e : a * a⁻¹ = 1 := by grind
  exact pos_of_mul_pos h (by grind)

theorem div_pos {a b : K} (ha : 0 < a) (hb : 0 < b) : 0 < a / b := by
  have := mul_pos ha (inv_pos hb); grind

theorem mul_div_self {b c : K} (hc : 0 < c) : c * (b / c) = b := by
  have : c ≠ 0 := by grind
  grind

theorem lt_div_iff {a b c : K} (hc : 0 < c) : a < b / c ↔ c * a < b := by
  constructor
  · intro h; have := mul_lt_mul_left hc h; rwa [mul_div_self hc] at this
  · intro h; exact lt_of_mul_lt_mul hc (by rwa [mul_div_self hc])

theorem div_lt_iff {a b c : K} (hc : 0 < c) : b / c < a ↔ b < c * a := by
  constructor
  · intro h; have := mul_lt_mul_left hc h; rwa [mul_div_self hc] at this
  · intro h; exact lt_of_mul_lt_mul hc (by rwa [mul_div_self hc])

theorem le_div_iff {a b c : K} (hc : 0 < c) : a ≤ b / c ↔ c * a ≤ b := by
  have := div_lt_iff (a := a) (b := b) hc
  constructor <;> intro h <;> grind

theorem div_le_iff {a b c : K} (hc : 0 < c) : b / c ≤ a ↔ b ≤ c * a := by
  have := lt_div_iff (a := a) (b := b) hc
  constructor <;> intro h <;> grind

theorem eq_div_iff {a b c : K} (hc : 0 < c) : a = b / c ↔ c * a = b := by
  have : c ≠ 0 := by grind
  constructor <;> intro h <;> grind

/-! ### Natural numbers inside the field -/

/-- `n` as an element of `K`. -/
def nat : Nat → K
  | 0 => 0
  | n + 1 => nat n + 1

theorem nat_zero : nat 0 = (0 : K) := rfl
theorem nat_succ (n : Nat) : nat (n + 1) = (nat n + 1 : K) := rfl

theorem nat_nonneg : ∀ n, (0 : K) ≤ nat n
  | 0 => Std.le_refl _
  | n + 1 => by have := nat_nonneg n; rw [nat_succ]; grind

theorem nat_pos {n : Nat} (h : 0 < n) : (0 : K) < nat n := by
  obtain ⟨k, rfl⟩ : ∃ k, n = k + 1 := ⟨n - 1, by omega⟩
  have := nat_nonneg (K := K) k
  rw [nat_succ]; grind

theorem nat_add (m n : Nat) : nat (m + n) = (nat m + nat n : K) := by
  induction n with
  | zero => rw [Nat.add_zero, nat_zero]; grind
  | succ n ih => rw [← Nat.add_assoc, nat_succ, nat_succ, ih]; grind

theorem nat_mul (m n : Nat) : nat (m * n) = (nat m * nat n : K) := by
  induction n with
  | zero => rw [Nat.mul_zero, nat_zero]; grind
  | succ n ih => rw [Nat.mul_succ, nat_add, nat_succ, ih]; grind

theorem nat_lt {m n : Nat} : (nat m : K) < nat n ↔ m < n := by
  have up : ∀ {m n : Nat}, m < n → (nat m : K) < nat n := by
    intro m n h
    obtain ⟨k, rfl⟩ : ∃ k, n = m + k := ⟨n - m, by omega⟩
    have := nat_pos (K := K) (n := k) (by omega)
    rw [nat_add]; grind
  constructor
  · intro h
    rcases Nat.lt_or_ge m n with k | k
    · exact k
    · rcases Nat.lt_or_eq_of_le k with k | k
      · have := up k; grind
      · subst k; grind
  · exact up

/-- The field has characteristic zero, so counts can be read off from traces. -/
theorem nat_inj {m n : Nat} (h : (nat m : K) = nat n) : m = n := by
  have a := nat_lt (K := K) (m := m) (n := n)
  have b := nat_lt (K := K) (m := n) (n := m)
  rw [h] at a b
  have c : ¬ (nat n : K) < nat n := by grind
  have a' : ¬ m < n := fun k => c (a.2 k)
  have b' : ¬ n < m := fun k => c (b.2 k)
  omega

end Order

/-! ### Finite types -/

/-- Equality is decidable, classically. -/
noncomputable def decEq (α : Type) : DecidableEq α := fun a b => Classical.propDecidable (a = b)

/-- A finite type, given by a list that contains every element once. -/
class Enum (α : Type) where
  elems : List α
  nodup : elems.Nodup
  complete : ∀ a, a ∈ elems

/-- Number of elements. -/
def card (α : Type) [Enum α] : Nat := (Enum.elems : List α).length

instance (n : Nat) : Enum (Fin n) := ⟨List.finRange n, List.nodup_finRange n, List.mem_finRange⟩

instance : Enum Empty := ⟨[], List.nodup_nil, fun a => a.elim⟩

theorem nodup_map {α β : Type} {f : α → β} (hf : ∀ a b, f a = f b → a = b) {l : List α}
    (h : l.Nodup) : (l.map f).Nodup := by
  induction l with
  | nil => simp
  | cons a l ih =>
    rw [List.nodup_cons] at h
    rw [List.map_cons, List.nodup_cons]
    refine ⟨fun hm => ?_, ih h.2⟩
    obtain ⟨b, hb, e⟩ := List.mem_map.1 hm
    exact h.1 (hf _ _ e ▸ hb)

instance {α : Type} [Enum α] : Enum (Option α) where
  elems := none :: Enum.elems.map some
  nodup := by
    rw [List.nodup_cons]
    exact ⟨by simp, nodup_map (fun _ _ h => Option.some.inj h) Enum.nodup⟩
  complete := by
    intro a
    cases a with
    | none => simp
    | some a => exact List.mem_cons_of_mem _ (List.mem_map.2 ⟨a, Enum.complete a, rfl⟩)

instance {α β : Type} [Enum α] [Enum β] : Enum (α ⊕ β) where
  elems := Enum.elems.map Sum.inl ++ Enum.elems.map Sum.inr
  nodup := by
    rw [List.nodup_append]
    refine ⟨nodup_map (fun _ _ h => Sum.inl.inj h) Enum.nodup,
      nodup_map (fun _ _ h => Sum.inr.inj h) Enum.nodup, ?_⟩
    intro a ha b hb e
    obtain ⟨x, _, rfl⟩ := List.mem_map.1 ha
    obtain ⟨y, _, rfl⟩ := List.mem_map.1 hb
    cases e
  complete := by
    intro a
    rw [List.mem_append]
    cases a with
    | inl a => exact .inl (List.mem_map.2 ⟨a, Enum.complete a, rfl⟩)
    | inr a => exact .inr (List.mem_map.2 ⟨a, Enum.complete a, rfl⟩)

theorem nodup_prod {α β : Type} {l : List α} {m : List β} (hl : l.Nodup) (hm : m.Nodup) :
    (l.flatMap fun a => m.map fun b => (a, b)).Nodup := by
  induction l with
  | nil => simp
  | cons a l ih =>
    rw [List.nodup_cons] at hl
    rw [List.flatMap_cons, List.nodup_append]
    refine ⟨nodup_map (fun _ _ h => (Prod.mk.inj h).2) hm, ih hl.2, ?_⟩
    intro p hp q hq e
    subst e
    obtain ⟨b, _, rfl⟩ := List.mem_map.1 hp
    obtain ⟨a', ha', hb'⟩ := List.mem_flatMap.1 hq
    obtain ⟨b', _, e⟩ := List.mem_map.1 hb'
    exact hl.1 ((Prod.mk.inj e).1 ▸ ha')

instance {α β : Type} [Enum α] [Enum β] : Enum (α × β) where
  elems := Enum.elems.flatMap fun a => Enum.elems.map fun b => (a, b)
  nodup := nodup_prod Enum.nodup Enum.nodup
  complete := fun (a, b) => List.mem_flatMap.2
    ⟨a, Enum.complete a, List.mem_map.2 ⟨b, Enum.complete b, rfl⟩⟩

/-- The elements of a list that satisfy `p`, with the proof attached. -/
def pick {α : Type} (p : α → Prop) [DecidablePred p] : List α → List {a // p a}
  | [] => []
  | a :: l => if h : p a then ⟨a, h⟩ :: pick p l else pick p l

theorem mem_pick {α : Type} {p : α → Prop} [DecidablePred p] {l : List α} {a : {a // p a}} :
    a ∈ pick p l ↔ a.1 ∈ l := by
  induction l with
  | nil => simp [pick]
  | cons b l ih =>
    unfold pick
    split
    · rw [List.mem_cons, List.mem_cons, ih, Subtype.ext_iff]
    · rename_i h
      rw [List.mem_cons, ih]
      exact ⟨.inr, fun o => o.resolve_left fun e => h (e ▸ a.2)⟩

theorem nodup_pick {α : Type} {p : α → Prop} [DecidablePred p] {l : List α} (h : l.Nodup) :
    (pick p l).Nodup := by
  induction l with
  | nil => simp [pick]
  | cons b l ih =>
    rw [List.nodup_cons] at h
    unfold pick
    split
    · rw [List.nodup_cons]; exact ⟨fun m => h.1 (mem_pick.1 m), ih h.2⟩
    · exact ih h.2

instance {α : Type} [Enum α] (p : α → Prop) [DecidablePred p] : Enum {a // p a} :=
  ⟨pick p Enum.elems, nodup_pick Enum.nodup, fun a => mem_pick.2 (Enum.complete a.1)⟩

theorem card_fin (n : Nat) : card (Fin n) = n := List.length_finRange
theorem card_empty : card Empty = 0 := rfl
theorem card_option (α : Type) [Enum α] : card (Option α) = card α + 1 := by
  show (none :: Enum.elems.map some).length = _
  rw [List.length_cons, List.length_map]; rfl
theorem card_sum (α β : Type) [Enum α] [Enum β] : card (α ⊕ β) = card α + card β := by
  show (Enum.elems.map Sum.inl ++ Enum.elems.map Sum.inr).length = _
  rw [List.length_append, List.length_map, List.length_map]; rfl
theorem card_prod (α β : Type) [Enum α] [Enum β] : card (α × β) = card α * card β := by
  show (List.flatMap _ _).length = _
  rw [List.length_flatMap]
  simp only [List.length_map]
  show _ = (Enum.elems : List α).length * _
  induction (Enum.elems : List α) with
  | nil => simp
  | cons a l ih => simp only [List.map_cons, List.sum_cons, ih, List.length_cons, card]; grind

/-! ### Exact finite sums -/

section Sums
variable {K : Type} [Field K]
variable {α β : Type}

/-- Sum of `f` over a list. -/
def lsum : List α → (α → K) → K
  | [], _ => 0
  | a :: l, f => f a + lsum l f

theorem lsum_congr {l : List α} {f g : α → K} (h : ∀ a, f a = g a) : lsum l f = lsum l g := by
  rw [show f = g from funext h]

theorem lsum_append (l m : List α) (f : α → K) : lsum (l ++ m) f = lsum l f + lsum m f := by
  induction l with
  | nil => show lsum m f = 0 + _; grind
  | cons a l ih => simp only [List.cons_append, lsum, ih]; grind

theorem lsum_map (l : List α) (g : α → β) (f : β → K) :
    lsum (l.map g) f = lsum l fun a => f (g a) := by
  induction l with
  | nil => rfl
  | cons a l ih => simp only [List.map_cons, lsum, ih]

theorem lsum_flatMap (l : List α) (g : α → List β) (f : β → K) :
    lsum (l.flatMap g) f = lsum l fun a => lsum (g a) f := by
  induction l with
  | nil => rfl
  | cons a l ih => rw [List.flatMap_cons, lsum_append]; simp only [lsum, ih]

theorem lsum_add (l : List α) (f g : α → K) :
    lsum l (fun a => f a + g a) = lsum l f + lsum l g := by
  induction l with
  | nil => simp only [lsum]; grind
  | cons a l ih => simp only [lsum, ih]; grind

theorem mul_lsum (l : List α) (c : K) (f : α → K) : lsum l (fun a => c * f a) = c * lsum l f := by
  induction l with
  | nil => simp only [lsum]; grind
  | cons a l ih => simp only [lsum, ih]; grind

theorem lsum_zero (l : List α) : lsum l (fun _ => (0 : K)) = 0 := by
  induction l with
  | nil => rfl
  | cons a l ih => simp only [lsum, ih]; grind

theorem lsum_comm (l : List α) (m : List β) (f : α → β → K) :
    lsum l (fun a => lsum m (f a)) = lsum m fun b => lsum l fun a => f a b := by
  induction l with
  | nil => simp only [lsum]; exact (lsum_zero m).symm
  | cons a l ih => simp only [lsum, ih, lsum_add]

variable [Enum α] [Enum β]

/-- Sum of `f` over a finite type. -/
def sum (f : α → K) : K := lsum Enum.elems f

theorem sum_congr {f g : α → K} (h : ∀ a, f a = g a) : sum f = sum g := lsum_congr h
theorem sum_add (f g : α → K) : sum (fun a => f a + g a) = sum f + sum g := lsum_add _ f g
theorem mul_sum (c : K) (f : α → K) : sum (fun a => c * f a) = c * sum f := mul_lsum _ c f
theorem sum_zero : sum (fun _ : α => (0 : K)) = 0 := lsum_zero _
theorem sum_comm (f : α → β → K) :
    sum (fun a => sum (f a)) = sum fun b => sum fun a => f a b := lsum_comm _ _ f

theorem sum_mul (c : K) (f : α → K) : sum (fun a => f a * c) = sum f * c := by
  rw [show sum f * c = c * sum f by grind, ← mul_sum]; exact sum_congr fun a => by grind
theorem sum_neg (f : α → K) : sum (fun a => -f a) = -sum f := by
  rw [show -sum f = (-1) * sum f by grind, ← mul_sum]; exact sum_congr fun a => by grind
theorem sum_sub (f g : α → K) : sum (fun a => f a - g a) = sum f - sum g := by
  rw [show sum f - sum g = sum f + -sum g by grind, ← sum_neg, ← sum_add]
  exact sum_congr fun a => by grind
theorem sum_eq_zero {f : α → K} (h : ∀ a, f a = 0) : sum f = 0 := by
  rw [sum_congr h, sum_zero]

theorem lsum_ite_eq [DecidableEq α] {l : List α} (hl : l.Nodup) (a : α) (f : α → K) :
    lsum l (fun b => if b = a then f b else 0) = if a ∈ l then f a else 0 := by
  induction l with
  | nil => simp [lsum]
  | cons b l ih =>
    rw [List.nodup_cons] at hl
    simp only [lsum, ih hl.2, List.mem_cons]
    by_cases hab : b = a
    · subst hab; simp [hl.1]; grind
    · have : a ≠ b := fun e => hab e.symm
      simp [hab, this]; grind

/-- The only surviving term of a sum against an indicator. -/
theorem sum_ite_eq [DecidableEq α] (a : α) (f : α → K) :
    sum (fun b => if b = a then f b else 0) = f a := by
  rw [sum, lsum_ite_eq Enum.nodup, ite_eq_left (Enum.complete a)]

theorem sum_prod (f : α × β → K) : sum f = sum fun a => sum fun b => f (a, b) := by
  show lsum (Enum.elems.flatMap _) f = _
  rw [lsum_flatMap]
  exact lsum_congr fun a => lsum_map _ _ _

theorem sum_sum (f : α ⊕ β → K) :
    sum f = (sum fun a => f (.inl a)) + sum fun b => f (.inr b) := by
  show lsum (Enum.elems.map Sum.inl ++ Enum.elems.map Sum.inr) f = _
  rw [lsum_append, lsum_map, lsum_map]; rfl

theorem sum_option (f : Option α → K) : sum f = f none + sum fun a => f (some a) := by
  show f none + lsum (Enum.elems.map some) f = _
  rw [lsum_map]; rfl

theorem lsum_pick (p : α → Prop) [DecidablePred p] (l : List α) (f : α → K) :
    lsum (pick p l) (fun a => f a.1) = lsum l fun a => if p a then f a else 0 := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    unfold pick
    split
    · rename_i h; simp only [lsum, ih, h, ite_true]
    · rename_i h; simp only [lsum, ih, h, ite_false]; grind

theorem sum_subtype (p : α → Prop) [DecidablePred p] (f : α → K) :
    sum (fun a : {a // p a} => f a.1) = sum fun a => if p a then f a else 0 := lsum_pick p _ f

theorem sum_fin_zero (f : Fin 0 → K) : sum f = 0 := rfl
theorem sum_fin_succ {n : Nat} (f : Fin (n + 1) → K) :
    sum f = f 0 + sum fun i : Fin n => f i.succ := by
  show lsum (List.finRange (n + 1)) f = _
  rw [List.finRange_succ, lsum, lsum_map]; rfl

end Sums

section OrderedSums
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {α : Type}

theorem lsum_const (l : List α) (c : K) : lsum l (fun _ => c) = nat l.length * c := by
  induction l with
  | nil => rw [List.length_nil, nat_zero]; simp only [lsum]; grind
  | cons a l ih => rw [List.length_cons, nat_succ]; simp only [lsum, ih]; grind

theorem lsum_le {l : List α} {f g : α → K} (h : ∀ a, f a ≤ g a) : lsum l f ≤ lsum l g := by
  induction l with
  | nil => exact Std.le_refl _
  | cons a l ih => have := h a; simp only [lsum]; grind

theorem lsum_nonneg {l : List α} {f : α → K} (h : ∀ a, 0 ≤ f a) : 0 ≤ lsum l f := by
  have := lsum_le (l := l) (f := fun _ => 0) (g := f) h
  rwa [lsum_zero] at this

theorem le_lsum_of_mem {l : List α} {f : α → K} (h : ∀ a, 0 ≤ f a) {a : α} (ha : a ∈ l) :
    f a ≤ lsum l f := by
  induction l with
  | nil => cases ha
  | cons b l ih =>
    have hb := h b
    have hl : 0 ≤ lsum l f := lsum_nonneg h
    simp only [lsum]
    rcases List.mem_cons.1 ha with rfl | ha
    · grind
    · have := ih ha; grind

variable [Enum α]

theorem sum_const (c : K) : sum (fun _ : α => c) = nat (card α) * c := lsum_const _ c
theorem sum_le {f g : α → K} (h : ∀ a, f a ≤ g a) : sum f ≤ sum g := lsum_le h
theorem sum_nonneg {f : α → K} (h : ∀ a, 0 ≤ f a) : 0 ≤ sum f := lsum_nonneg h
theorem le_sum {f : α → K} (h : ∀ a, 0 ≤ f a) (a : α) : f a ≤ sum f :=
  le_lsum_of_mem h (Enum.complete a)

theorem sum_pos {f : α → K} (h : ∀ a, 0 ≤ f a) {a : α} (ha : 0 < f a) : 0 < sum f := by
  have := le_sum h a; grind

theorem sum_eq_zero_iff {f : α → K} (h : ∀ a, 0 ≤ f a) : sum f = 0 ↔ ∀ a, f a = 0 := by
  constructor
  · intro h0 a
    have := le_sum h a; have := h a; grind
  · exact sum_eq_zero

/-- A sum of nonpositive terms that is nonnegative has only zero terms. -/
theorem terms_zero {f : α → K} (h : ∀ a, f a ≤ 0) (s : 0 ≤ sum f) (a : α) : f a = 0 := by
  have n : ∀ a, 0 ≤ -f a := fun a => by have := h a; grind
  have e : sum (fun a => -f a) = 0 := by
    have := sum_nonneg n; rw [sum_neg] at *; grind
  have := (sum_eq_zero_iff n).1 e a
  grind

end OrderedSums
end RigidityCollapse
