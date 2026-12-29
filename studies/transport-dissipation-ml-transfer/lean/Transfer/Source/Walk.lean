import Transfer.Source.Basic
/-
Walks on a graph with vertex type `V`, and the engine behind all four parts of the project:
a potential exists exactly when no closed walk gains anything.
-/
namespace EqTransport

/-! ### Walks -/

section Walks
variable {V : Type}

/-- `IsWalk E a l`: starting at `a`, every step of the list `l` follows an edge. -/
def IsWalk (E : V → V → Prop) : V → List V → Prop
  | _, [] => True
  | a, b :: l => E a b ∧ IsWalk E b l

/-- A walk from `a` through `l` back to `a`. -/
def IsLoop (E : V → V → Prop) (a : V) (l : List V) : Prop := IsWalk E a (l ++ [a])

/-- A simple cycle: a closed walk through at least three different vertices. -/
def IsCycle (E : V → V → Prop) (a : V) (l : List V) : Prop :=
  IsLoop E a l ∧ (a :: l).Nodup ∧ 2 ≤ l.length

/-- Every two vertices are joined by a walk. -/
def Connected (E : V → V → Prop) : Prop := ∀ a b, a = b ∨ ∃ l, IsWalk E a (l ++ [b])

/-- No simple cycle: the graph is a forest. -/
def Acyclic (E : V → V → Prop) : Prop := ∀ a l, ¬ IsCycle E a l

theorem isWalk_append {E : V → V → Prop} {a b : V} {l m : List V} :
    IsWalk E a (l ++ b :: m) ↔ IsWalk E a (l ++ [b]) ∧ IsWalk E b m := by
  induction l generalizing a with
  | nil => simp [IsWalk]
  | cons c l ih => simp only [List.cons_append, IsWalk, ih, and_assoc]

theorem IsWalk.mono {E E' : V → V → Prop} (h : ∀ a b, E a b → E' a b) {a : V} {l : List V}
    (hl : IsWalk E a l) : IsWalk E' a l := by
  induction l generalizing a with
  | nil => trivial
  | cons b l ih => exact ⟨h a b hl.1, ih hl.2⟩

/-- A set closed under steps contains every walk that starts in it. -/
theorem IsWalk.closed {E : V → V → Prop} {S : V → Prop} (hS : ∀ a b, S a → E a b → S b) {a : V}
    {l : List V} (hl : IsWalk E a l) (ha : S a) : ∀ b ∈ l, S b := by
  induction l generalizing a with
  | nil => simp
  | cons c l ih =>
    have hc := hS a c ha hl.1
    intro b hb
    rcases List.mem_cons.1 hb with rfl | hb
    · exact hc
    · exact ih hl.2 hc b hb

/-- In a connected graph a nonempty set closed under steps is everything. -/
theorem Connected.closed {E : V → V → Prop} (h : Connected E) {S : V → Prop}
    (hS : ∀ a b, S a → E a b → S b) {a : V} (ha : S a) (b : V) : S b := by
  rcases h a b with rfl | ⟨l, hl⟩
  · exact ha
  · exact hl.closed hS ha b (by simp)

theorem Connected.symm_walk {E : V → V → Prop} (hE : ∀ a b, E a b → E b a) {a b : V} {l : List V}
    (h : IsWalk E a (l ++ [b])) : IsWalk E b (l.reverse ++ [a]) := by
  induction l generalizing a with
  | nil => exact ⟨hE _ _ h.1, trivial⟩
  | cons c l ih =>
    have h1 := ih h.2
    rw [List.reverse_cons, List.append_assoc, List.singleton_append, isWalk_append]
    exact ⟨h1, hE _ _ h.1, trivial⟩

/-- Sum of `f` over the steps of the walk from `a` through the listed vertices. -/
def along (f : V → V → Rat) : V → List V → Rat
  | _, [] => 0
  | a, b :: l => f a b + along f b l

/-- Sum of `f` around the closed walk from `a` through `l` back to `a`. -/
def loop (f : V → V → Rat) (a : V) (l : List V) : Rat := along f a (l ++ [a])

/-- Product of `f` over the steps of a walk. -/
def product (f : V → V → Rat) : V → List V → Rat
  | _, [] => 1
  | a, b :: l => f a b * product f b l

theorem along_append (f : V → V → Rat) (a b : V) (l m : List V) :
    along f a (l ++ b :: m) = along f a (l ++ [b]) + along f b m := by
  induction l generalizing a with
  | nil => simp only [List.nil_append, along]; grind
  | cons c l ih => simp only [List.cons_append, along, ih]; grind

theorem along_add (f g : V → V → Rat) (a : V) (l : List V) :
    along (fun x y => f x y + g x y) a l = along f a l + along g a l := by
  induction l generalizing a with
  | nil => simp only [along]; grind
  | cons b l ih => simp only [along, ih]; grind

theorem along_mul (c : Rat) (f : V → V → Rat) (a : V) (l : List V) :
    along (fun x y => c * f x y) a l = c * along f a l := by
  induction l generalizing a with
  | nil => simp only [along]; grind
  | cons b l ih => simp only [along, ih]; grind

theorem along_congr {E : V → V → Prop} {f g : V → V → Rat} (h : ∀ a b, E a b → f a b = g a b) {a : V}
    {l : List V} (hl : IsWalk E a l) : along f a l = along g a l := by
  induction l generalizing a with
  | nil => rfl
  | cons b l ih => simp only [along, h a b hl.1, ih hl.2]

theorem along_le {E : V → V → Prop} {f g : V → V → Rat} (h : ∀ a b, E a b → f a b ≤ g a b) {a : V}
    {l : List V} (hl : IsWalk E a l) : along f a l ≤ along g a l := by
  induction l generalizing a with
  | nil => exact Rat.le_refl
  | cons b l ih =>
    have h1 := h a b hl.1
    have h2 := ih hl.2
    simp only [along]; grind

/-- Differences of a potential add up to the difference between the ends. -/
theorem along_potential (p : V → Rat) (a b : V) (l : List V) :
    along (fun x y => p y - p x) a (l ++ [b]) = p b - p a := by
  induction l generalizing a with
  | nil => simp only [List.nil_append, along]; grind
  | cons c l ih => simp only [List.cons_append, along, ih]; grind

/-- Around a closed walk a potential gains nothing. -/
theorem loop_potential (p : V → Rat) (a : V) (l : List V) : loop (fun x y => p y - p x) a l = 0 := by
  unfold loop; rw [along_potential]; grind

theorem product_pos {E : V → V → Prop} {f : V → V → Rat} (h : ∀ a b, E a b → 0 < f a b) {a : V}
    {l : List V} (hl : IsWalk E a l) : 0 < product f a l := by
  induction l generalizing a with
  | nil => exact (by decide : (0 : Rat) < 1)
  | cons b l ih => exact Rat.mul_pos (h a b hl.1) (ih hl.2)

/-- A list with a repetition splits at two equal entries. -/
theorem exists_repeat {l : List V} (h : ¬ l.Nodup) : ∃ x s t u, l = s ++ x :: (t ++ x :: u) := by
  induction l with
  | nil => exact absurd List.nodup_nil h
  | cons a l ih =>
    by_cases ha : a ∈ l
    · obtain ⟨s, t, e⟩ := List.append_of_mem ha
      exact ⟨a, [], s, t, by rw [e]; rfl⟩
    · obtain ⟨x, s, t, u, e⟩ := ih fun hl => h (List.nodup_cons.2 ⟨ha, hl⟩)
      exact ⟨x, a :: s, t, u, by rw [e]; rfl⟩

end Walks

/-! ### Exact potentials with values in any group -/

/-- The group laws that the argument needs. No commutativity and no order is used. -/
structure GroupLaws {G : Type} (op : G → G → G) (e : G) (inv : G → G) : Prop where
  assoc : ∀ x y z, op (op x y) z = op x (op y z)
  one_op : ∀ x, op e x = x
  op_one : ∀ x, op x e = x
  inv_op : ∀ x, op (inv x) x = e
  op_inv : ∀ x, op x (inv x) = e

section Holonomy
variable {V G : Type} {op : G → G → G} {e : G} {inv : G → G}

/-- The product of `f` along a walk. -/
def hol (op : G → G → G) (e : G) (f : V → V → G) : V → List V → G
  | _, [] => e
  | a, b :: l => op (f a b) (hol op e f b l)

theorem hol_append (hG : GroupLaws op e inv) (f : V → V → G) (a b : V) (l m : List V) :
    hol op e f a (l ++ b :: m) = op (hol op e f a (l ++ [b])) (hol op e f b m) := by
  induction l generalizing a with
  | nil => simp only [List.nil_append, hol, hG.op_one]
  | cons c l ih => simp only [List.cons_append, hol, ih, hG.assoc]

/-- An edge function that is inverted when an edge is reversed. -/
structure Reversible (E : V → V → Prop) (e : G) (inv : G → G) (f : V → V → G) : Prop where
  symm : ∀ a b, E a b → E b a
  back : ∀ a b, E a b → f b a = inv (f a b)
  self : ∀ a, E a a → f a a = e

variable {E : V → V → Prop} {f : V → V → G}

theorem hol_reverse (hG : GroupLaws op e inv) (hf : Reversible E e inv f) {a b : V} {l : List V}
    (h : IsWalk E a (l ++ [b])) :
    op (hol op e f a (l ++ [b])) (hol op e f b (l.reverse ++ [a])) = e := by
  induction l generalizing a with
  | nil => simp only [List.nil_append, List.reverse_nil, hol, hG.op_one]; rw [hf.back a b h.1, hG.op_inv]
  | cons c l ih =>
    have h1 := ih h.2
    rw [List.reverse_cons, List.append_assoc, List.singleton_append, hol_append hG f b c _ [a]]
    simp only [List.cons_append, hol, hG.op_one]
    rw [hf.back a c h.1, hG.assoc, ← hG.assoc _ _ (inv (f a c)), h1, hG.one_op, hG.op_inv]

/-- If every simple cycle is trivial, every closed walk is. -/
theorem hol_loop_of_cycles (hG : GroupLaws op e inv) (hf : Reversible E e inv f)
    (h : ∀ a l, IsCycle E a l → hol op e f a (l ++ [a]) = e) :
    ∀ (n : Nat) (a : V) (l : List V), l.length ≤ n → IsLoop E a l → hol op e f a (l ++ [a]) = e := by
  intro n
  induction n with
  | zero =>
    intro a l hl hw
    have : l = [] := List.length_eq_zero_iff.1 (by omega)
    subst this
    simp only [List.nil_append, hol, hG.op_one]
    exact hf.self a hw.1
  | succ n ih =>
    intro a l hl hw
    by_cases hd : (a :: l).Nodup
    · match l, hw, hd with
      | [], hw, _ => simp only [List.nil_append, hol, hG.op_one]; exact hf.self a hw.1
      | [b], hw, _ =>
        simp only [List.cons_append, List.nil_append, hol, hG.op_one]
        rw [hf.back a b hw.1, hG.op_inv]
      | b :: c :: l, hw, hd => exact h a _ ⟨hw, hd, by simp⟩
    · by_cases ha : a ∈ l
      · obtain ⟨s, t, rfl⟩ := List.append_of_mem ha
        simp only [List.length_append, List.length_cons] at hl
        unfold IsLoop at hw
        rw [List.append_assoc, List.cons_append, isWalk_append] at hw
        rw [List.append_assoc, List.cons_append, hol_append hG, ih a s (by omega) hw.1,
          ih a t (by omega) hw.2, hG.op_one]
      · have hd' : ¬ l.Nodup := fun h' => hd (List.nodup_cons.2 ⟨ha, h'⟩)
        obtain ⟨x, s, t, u, rfl⟩ := exists_repeat hd'
        simp only [List.length_append, List.length_cons] at hl
        unfold IsLoop at hw
        rw [List.append_assoc, List.cons_append, List.append_assoc, List.cons_append] at hw
        obtain ⟨h1, h2⟩ := isWalk_append.1 hw
        obtain ⟨h2, h3⟩ := isWalk_append.1 h2
        rw [List.append_assoc, List.cons_append, List.append_assoc, List.cons_append,
          hol_append hG f a x s, hol_append hG f x x t, ih x t (by omega) h2, hG.one_op,
          ← hol_append hG]
        have := ih a (s ++ x :: u) (by simp only [List.length_append, List.length_cons]; omega)
          (by unfold IsLoop; rw [List.append_assoc, List.cons_append, isWalk_append]; exact ⟨h1, h3⟩)
        rwa [List.append_assoc, List.cons_append] at this

/-- **Potentials exist iff simple cycles are trivial**, for any graph, finite or not, connected or not,
and values in any group. -/
theorem potential_iff_cycles (hG : GroupLaws op e inv) (hf : Reversible E e inv f) :
    (∃ p : V → G, ∀ a b, E a b → p b = op (p a) (f a b)) ↔
      ∀ a l, IsCycle E a l → hol op e f a (l ++ [a]) = e := by
  constructor
  · rintro ⟨p, hp⟩ a l ⟨hw, -, -⟩
    have key : ∀ (l : List V) (a b : V), IsWalk E a (l ++ [b]) →
        p b = op (p a) (hol op e f a (l ++ [b])) := by
      intro l
      induction l with
      | nil => intro a b h; simp only [List.nil_append, hol, hG.op_one]; exact hp a b h.1
      | cons c l ih =>
        intro a b h
        simp only [List.cons_append, hol]
        rw [← hG.assoc, ← hp a c h.1]
        exact ih c b h.2
    have h1 := congrArg (op (inv (p a))) (key l a a hw)
    rw [← hG.assoc, hG.inv_op, hG.one_op] at h1
    exact h1.symm
  · intro h
    have hloop := fun a l => hol_loop_of_cycles hG hf h l.length a l (Nat.le_refl _)
    -- one base point per component, and one walk from it to every vertex
    let R : V → V → Prop := fun a b => a = b ∨ ∃ l, IsWalk E a (l ++ [b])
    have hsymm : ∀ {a b}, R a b → R b a := by
      rintro a b (rfl | ⟨l, hl⟩)
      · exact .inl rfl
      · exact .inr ⟨_, Connected.symm_walk hf.symm hl⟩
    have htrans : ∀ {a b c}, R a b → R b c → R a c := by
      rintro a b c (rfl | ⟨l, hl⟩) (rfl | ⟨m, hm⟩)
      · exact .inl rfl
      · exact .inr ⟨m, hm⟩
      · exact .inr ⟨l, hl⟩
      · refine .inr ⟨l ++ b :: m, ?_⟩
        rw [List.append_assoc, List.cons_append, isWalk_append]; exact ⟨hl, hm⟩
    let s : Setoid V := ⟨R, fun _ => .inl rfl, hsymm, htrans⟩
    let r : V → V := fun a => Classical.choose (Quotient.exists_rep (Quotient.mk s a))
    have hr : ∀ a, R (r a) a := fun a =>
      Quotient.exact (Classical.choose_spec (Quotient.exists_rep (Quotient.mk s a)))
    have hrr : ∀ a b, E a b → r a = r b := by
      intro a b hab
      have : Quotient.mk s a = Quotient.mk s b := Quotient.sound (.inr ⟨[], hab, trivial⟩)
      show Classical.choose _ = Classical.choose _
      rw [this]
    have hv : ∀ a, ∃ g : G, (r a = a ∧ g = e) ∨
        ∃ l, IsWalk E (r a) (l ++ [a]) ∧ g = hol op e f (r a) (l ++ [a]) := by
      intro a
      rcases hr a with h | ⟨l, hl⟩
      · exact ⟨e, .inl ⟨h, rfl⟩⟩
      · exact ⟨_, .inr ⟨l, hl, rfl⟩⟩
    refine ⟨fun a => Classical.choose (hv a), fun a b hab => ?_⟩
    have ha := Classical.choose_spec (hv a)
    have hb := Classical.choose_spec (hv b)
    show Classical.choose (hv b) = op (Classical.choose (hv a)) (f a b)
    generalize Classical.choose (hv a) = x at ha
    generalize Classical.choose (hv b) = y at hb
    rw [← hrr a b hab] at hb
    -- a walk from the base point to `b` through `a`
    have h1 : ∃ l, IsWalk E (r a) (l ++ [b]) ∧ op x (f a b) = hol op e f (r a) (l ++ [b]) := by
      rcases ha with ⟨h, h'⟩ | ⟨l, hl, rfl⟩
      · refine ⟨[], ?_, ?_⟩
        · rw [h]; exact ⟨hab, trivial⟩
        · rw [h, h']; simp only [List.nil_append, hol, hG.op_one, hG.one_op]
      · refine ⟨l ++ [a], ?_, ?_⟩
        · rw [List.append_assoc, List.singleton_append, isWalk_append]; exact ⟨hl, hab, trivial⟩
        · rw [List.append_assoc, List.singleton_append, hol_append hG f (r a) a l [b]]
          simp only [hol, hG.op_one]
    obtain ⟨l, hl, h1⟩ := h1
    rw [h1]
    rcases hb with ⟨h, h'⟩ | ⟨m, hm, rfl⟩
    · rw [h] at hl ⊢; rw [h']; exact (hloop b l hl).symm
    · -- close the first walk with the reverse of the second
      have hback := Connected.symm_walk hf.symm hm
      have h2 := hloop (r a) (l ++ b :: m.reverse) (by
        unfold IsLoop; rw [List.append_assoc, List.cons_append, isWalk_append]; exact ⟨hl, hback⟩)
      rw [List.append_assoc, List.cons_append, hol_append hG] at h2
      have h3 := hol_reverse hG hf hm
      have h4 := congrArg (op (hol op e f (r a) (m ++ [b]))) (hG.inv_op (hol op e f b (m.reverse ++ [r a])))
      have h5 := congrArg (fun z => op z (inv (hol op e f b (m.reverse ++ [r a])))) (h2.trans h3.symm)
      simp only [hG.assoc, hG.op_inv, hG.op_one] at h5
      exact h5.symm

end Holonomy

end EqTransport
