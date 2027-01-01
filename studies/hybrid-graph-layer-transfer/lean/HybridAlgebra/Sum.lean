/-
Finite types and exact rational sums.
Everything in this project imports only `Init`.
-/
namespace HybridAlgebra

/-- A finite type, given by a list that contains every element once. -/
class Enum (α : Type) where
  elems : List α
  nodup : elems.Nodup
  complete : ∀ a, a ∈ elems

/-- Number of elements. -/
def card (α : Type) [Enum α] : Nat := (Enum.elems : List α).length

/-! ### Sums over a list -/

/-- Sum of `f` over a list. -/
def lsum {α : Type} (l : List α) (f : α → Rat) : Rat := (l.map f).sum

section ListSums
variable {α β : Type}

@[simp] theorem lsum_nil (f : α → Rat) : lsum [] f = 0 := rfl
@[simp] theorem lsum_cons (a : α) (l : List α) (f : α → Rat) :
    lsum (a :: l) f = f a + lsum l f := rfl

theorem lsum_congr {l : List α} {f g : α → Rat} (h : ∀ a ∈ l, f a = g a) :
    lsum l f = lsum l g := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    rw [lsum_cons, lsum_cons, h a (by simp), ih fun b hb => h b (by simp [hb])]

theorem lsum_append (l m : List α) (f : α → Rat) :
    lsum (l ++ m) f = lsum l f + lsum m f := by
  induction l with
  | nil => simp [Rat.zero_add]
  | cons a l ih => simp only [List.cons_append, lsum_cons, ih]; grind

theorem lsum_map (l : List α) (g : α → β) (f : β → Rat) :
    lsum (l.map g) f = lsum l fun a => f (g a) := by
  simp [lsum, List.map_map, Function.comp_def]

theorem lsum_flatMap (l : List α) (g : α → List β) (f : β → Rat) :
    lsum (l.flatMap g) f = lsum l fun a => lsum (g a) f := by
  induction l with
  | nil => rfl
  | cons a l ih => rw [List.flatMap_cons, lsum_append, lsum_cons, ih]

theorem lsum_add (l : List α) (f g : α → Rat) :
    lsum l (fun a => f a + g a) = lsum l f + lsum l g := by
  induction l with
  | nil => simp [Rat.zero_add]
  | cons a l ih => simp only [lsum_cons, ih]; grind

theorem lsum_sub (l : List α) (f g : α → Rat) :
    lsum l (fun a => f a - g a) = lsum l f - lsum l g := by
  induction l with
  | nil => simp; grind
  | cons a l ih => simp only [lsum_cons, ih]; grind

theorem mul_lsum (l : List α) (c : Rat) (f : α → Rat) :
    lsum l (fun a => c * f a) = c * lsum l f := by
  induction l with
  | nil => simp
  | cons a l ih => simp only [lsum_cons, ih]; grind

theorem lsum_zero (l : List α) : lsum l (fun _ => (0 : Rat)) = 0 := by
  induction l with
  | nil => rfl
  | cons a l ih => simp only [lsum_cons, ih]; grind

theorem lsum_const (l : List α) (c : Rat) : lsum l (fun _ => c) = (l.length : Rat) * c := by
  induction l with
  | nil => simp
  | cons a l ih => simp only [lsum_cons, ih, List.length_cons, Rat.natCast_add]; grind

theorem lsum_comm (l : List α) (m : List β) (f : α → β → Rat) :
    lsum l (fun a => lsum m (f a)) = lsum m fun b => lsum l fun a => f a b := by
  induction l with
  | nil => simp [lsum_zero]
  | cons a l ih => simp only [lsum_cons, ih, lsum_add]

theorem lsum_le {l : List α} {f g : α → Rat} (h : ∀ a ∈ l, f a ≤ g a) :
    lsum l f ≤ lsum l g := by
  induction l with
  | nil => exact Rat.le_refl
  | cons a l ih =>
    have h1 := h a (by simp)
    have h2 := ih fun b hb => h b (by simp [hb])
    simp only [lsum_cons]; grind

theorem lsum_nonneg {l : List α} {f : α → Rat} (h : ∀ a ∈ l, 0 ≤ f a) : 0 ≤ lsum l f := by
  have := lsum_le (f := fun _ => 0) (g := f) h
  rwa [lsum_zero] at this

theorem le_lsum_of_mem {l : List α} {f : α → Rat} (h : ∀ a ∈ l, 0 ≤ f a) {a : α} (ha : a ∈ l) :
    f a ≤ lsum l f := by
  induction l with
  | nil => cases ha
  | cons b l ih =>
    have hb := h b (by simp)
    have hl : 0 ≤ lsum l f := lsum_nonneg fun c hc => h c (by simp [hc])
    simp only [lsum_cons]
    rcases List.mem_cons.1 ha with rfl | ha
    · grind
    · have := ih (fun c hc => h c (by simp [hc])) ha
      grind

theorem abs_lsum_le (l : List α) (f : α → Rat) : (lsum l f).abs ≤ lsum l fun a => (f a).abs := by
  induction l with
  | nil => exact Rat.le_refl
  | cons a l ih =>
    simp only [lsum_cons]
    simp only [Rat.abs] at *
    grind

/-- The only surviving term of a sum against an indicator. -/
theorem lsum_ite_eq [DecidableEq α] {l : List α} (hl : l.Nodup) {a : α} (ha : a ∈ l) (f : α → Rat) :
    lsum l (fun b => if a = b then f b else 0) = f a := by
  induction l with
  | nil => cases ha
  | cons b l ih =>
    rw [List.nodup_cons] at hl
    rw [lsum_cons]
    by_cases hab : a = b
    · subst hab
      have : lsum l (fun b => if a = b then f b else 0) = 0 :=
        (lsum_congr fun c hc => ite_eq_right fun h : a = c => hl.1 (h ▸ hc)).trans (lsum_zero l)
      rw [this]; simp; grind
    · have ha' : a ∈ l := by
        rcases List.mem_cons.1 ha with h | h
        · exact absurd h hab
        · exact h
      rw [ih hl.2 ha', ite_eq_right hab]; grind

end ListSums

/-! ### Sums over a finite type -/

/-- Sum of `f` over a finite type. -/
def sum {α : Type} [Enum α] (f : α → Rat) : Rat := lsum Enum.elems f

section TypeSums
variable {α β : Type} [Enum α] [Enum β]

theorem sum_congr {f g : α → Rat} (h : ∀ a, f a = g a) : sum f = sum g :=
  lsum_congr fun a _ => h a

theorem sum_add (f g : α → Rat) : sum (fun a => f a + g a) = sum f + sum g := lsum_add _ f g
theorem sum_sub (f g : α → Rat) : sum (fun a => f a - g a) = sum f - sum g := lsum_sub _ f g
theorem mul_sum (c : Rat) (f : α → Rat) : sum (fun a => c * f a) = c * sum f := mul_lsum _ c f
theorem sum_mul (c : Rat) (f : α → Rat) : sum (fun a => f a * c) = sum f * c := by
  rw [Rat.mul_comm, ← mul_sum]; exact sum_congr fun a => Rat.mul_comm _ _
theorem sum_zero : sum (fun _ : α => (0 : Rat)) = 0 := lsum_zero _
theorem sum_const (c : Rat) : sum (fun _ : α => c) = (card α : Rat) * c := lsum_const _ c
theorem sum_comm (f : α → β → Rat) :
    sum (fun a => sum (f a)) = sum fun b => sum fun a => f a b := lsum_comm _ _ f
theorem sum_le {f g : α → Rat} (h : ∀ a, f a ≤ g a) : sum f ≤ sum g := lsum_le fun a _ => h a
theorem sum_nonneg {f : α → Rat} (h : ∀ a, 0 ≤ f a) : 0 ≤ sum f := lsum_nonneg fun a _ => h a
theorem le_sum {f : α → Rat} (h : ∀ a, 0 ≤ f a) (a : α) : f a ≤ sum f :=
  le_lsum_of_mem (fun b _ => h b) (Enum.complete a)
theorem abs_sum_le (f : α → Rat) : (sum f).abs ≤ sum fun a => (f a).abs := abs_lsum_le _ f
theorem sum_ite_eq [DecidableEq α] (a : α) (f : α → Rat) :
    sum (fun b => if a = b then f b else 0) = f a := lsum_ite_eq Enum.nodup (Enum.complete a) f

theorem sum_eq_zero_iff {f : α → Rat} (h : ∀ a, 0 ≤ f a) : sum f = 0 ↔ ∀ a, f a = 0 := by
  constructor
  · intro h0 a
    exact Rat.le_antisymm (h0 ▸ le_sum h a) (h a)
  · intro h0
    rw [sum_congr h0, sum_zero]

theorem exists_pos_of_sum_pos {f : α → Rat} (h : 0 < sum f) : ∃ a, 0 < f a := by
  apply Classical.byContradiction
  intro hn
  have : sum f ≤ sum fun _ : α => (0 : Rat) :=
    sum_le fun a => Rat.not_lt.1 fun ha => hn ⟨a, ha⟩
  rw [sum_zero] at this
  exact Rat.not_le.2 h this

end TypeSums

/-! ### Largest entry -/

/-- Largest entry of a list of rationals, with 0 as the floor. -/
def lmax (l : List Rat) : Rat := l.foldr max 0

theorem le_lmax {l : List Rat} {x : Rat} (h : x ∈ l) : x ≤ lmax l := by
  induction l with
  | nil => cases h
  | cons a l ih =>
    simp only [lmax, List.foldr_cons] at *
    rcases List.mem_cons.1 h with rfl | h
    · grind
    · have := ih h; grind

theorem lmax_le {l : List Rat} {b : Rat} (hb : 0 ≤ b) (h : ∀ x ∈ l, x ≤ b) : lmax l ≤ b := by
  induction l with
  | nil => exact hb
  | cons a l ih =>
    have h1 := h a (by simp)
    have h2 := ih fun x hx => h x (by simp [hx])
    simp only [lmax, List.foldr_cons] at *
    grind

theorem lmax_nonneg (l : List Rat) : 0 ≤ lmax l := by
  induction l with
  | nil => exact Rat.le_refl
  | cons a l ih => simp only [lmax, List.foldr_cons] at *; grind

theorem lmax_mem (l : List Rat) : lmax l = 0 ∨ lmax l ∈ l := by
  induction l with
  | nil => exact Or.inl rfl
  | cons a l ih =>
    have : lmax (a :: l) = max a (lmax l) := rfl
    rw [this, Rat.max_def]
    split
    · rcases ih with h | h
      · exact Or.inl h
      · exact Or.inr (List.mem_cons_of_mem _ h)
    · exact Or.inr (by simp)

/-! ### Finite types used below -/

instance (n : Nat) : Enum (Fin n) where
  elems := List.finRange n
  nodup := by
    rw [List.nodup_iff_eq_of_getElem_eq]
    intro i j hi hj h
    simpa using h
  complete := List.mem_finRange

instance : Enum Bool := ⟨[false, true], by decide, by intro a; cases a <;> decide⟩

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

theorem sum_prod {α β : Type} [Enum α] [Enum β] (f : α × β → Rat) :
    sum f = sum fun a => sum fun b => f (a, b) := by
  show lsum (Enum.elems.flatMap _) f = _
  rw [lsum_flatMap]
  exact lsum_congr fun a _ => lsum_map _ _ _

theorem sum_bool (f : Bool → Rat) : sum f = f false + f true := by
  show f false + (f true + 0) = _
  rw [Rat.add_zero]

theorem card_fin (n : Nat) : card (Fin n) = n := List.length_finRange

theorem card_prod (α β : Type) [Enum α] [Enum β] : card (α × β) = card α * card β := by
  show (List.flatMap _ _).length = _
  rw [List.length_flatMap]
  simp only [List.length_map]
  show _ = (Enum.elems : List α).length * _
  induction (Enum.elems : List α) with
  | nil => simp
  | cons a l ih => simp only [List.map_cons, List.sum_cons, ih, List.length_cons, card]; grind

/-! ### Counting -/

/-- An injection into a finite type bounds the size of the source. -/
theorem card_le_of_injective {α β : Type} [Enum α] [Enum β] (f : α → β)
    (hf : ∀ a b, f a = f b → a = b) : card α ≤ card β := by
  have := (nodup_map hf (Enum.nodup (α := α))).length_le_of_subset
    (l₂ := Enum.elems) (fun b _ => Enum.complete b)
  simpa [card] using this

/-- On a finite type an injective self-map reaches every point. -/
theorem surjective_of_injective {α : Type} [Enum α] (f : α → α)
    (hf : ∀ a b, f a = f b → a = b) (c : α) : ∃ a, f a = c := by
  apply Classical.byContradiction
  intro hn
  have hnd : (c :: Enum.elems.map f).Nodup := by
    rw [List.nodup_cons]
    refine ⟨fun h => ?_, nodup_map hf Enum.nodup⟩
    obtain ⟨a, _, e⟩ := List.mem_map.1 h
    exact hn ⟨a, e⟩
  have := hnd.length_le_of_subset (l₂ := Enum.elems) (fun b _ => Enum.complete b)
  simp at this
  omega

/-- Pigeonhole: more pigeons than holes forces a collision. -/
theorem pigeonhole {r M : Nat} (h : M < r) (f : Fin r → Fin M) :
    ∃ i j, i ≠ j ∧ f i = f j := by
  apply Classical.byContradiction
  intro hn
  have := card_le_of_injective f fun i j e =>
    Classical.byContradiction fun hij => hn ⟨i, j, hij, e⟩
  rw [card_fin, card_fin] at this
  omega

end HybridAlgebra
