import Transfer.Source.Walk
/-
Three uses of the engine: sums (gradients), products of positive fractions (detailed balance) and
inequalities (transport prices, Lyapunov functions). Spanning trees cut the number of loops to test.
-/
namespace EqTransport

section Exact
variable {V : Type} {E : V → V → Prop}

/-! ### Sums -/

theorem addLaws : GroupLaws (fun x y : Rat => x + y) 0 (fun x => -x) :=
  ⟨by intros; grind, by intros; grind, by intros; grind, by intros; grind, by intros; grind⟩

theorem hol_add (J : V → V → Rat) (a : V) (l : List V) :
    hol (fun x y : Rat => x + y) 0 J a l = along J a l := by
  induction l generalizing a with
  | nil => rfl
  | cons b l ih => simp only [hol, along, ih]

theorem addReversible {J : V → V → Rat} (hE : ∀ a b, E a b → E b a)
    (hJ : ∀ a b, E a b → J b a = -J a b) : Reversible E 0 (fun x : Rat => -x) J :=
  ⟨hE, hJ, fun a h => by have := hJ a a h; grind⟩

/-- **Gradient iff no circulation.** A flow on the edges of a graph is the difference of a potential
iff its sum around every simple cycle is zero. -/
theorem gradient_iff_cycles {J : V → V → Rat} (hE : ∀ a b, E a b → E b a)
    (hJ : ∀ a b, E a b → J b a = -J a b) :
    (∃ p : V → Rat, ∀ a b, E a b → J a b = p b - p a) ↔ ∀ a l, IsCycle E a l → loop J a l = 0 := by
  have h := potential_iff_cycles addLaws (addReversible hE hJ)
  simp only [hol_add] at h
  refine Iff.trans ⟨?_, ?_⟩ h
  · rintro ⟨p, hp⟩; exact ⟨p, fun a b hab => by have := hp a b hab; grind⟩
  · rintro ⟨p, hp⟩; exact ⟨p, fun a b hab => by have := hp a b hab; grind⟩

/-- Simple cycles decide all closed walks. -/
theorem loops_of_cycles {J : V → V → Rat} (hE : ∀ a b, E a b → E b a)
    (hJ : ∀ a b, E a b → J b a = -J a b) (h : ∀ a l, IsCycle E a l → loop J a l = 0) (a : V)
    (l : List V) (hl : IsLoop E a l) : loop J a l = 0 := by
  obtain ⟨p, hp⟩ := (gradient_iff_cycles hE hJ).2 h
  have := along_congr (g := fun x y => p y - p x) hp hl
  unfold loop; rw [this]; exact loop_potential p a l

/-! ### Products of positive fractions -/

/-- Positive fractions. -/
abbrev Pos := {q : Rat // 0 < q}

def Pos.mul (x y : Pos) : Pos := ⟨x.1 * y.1, Rat.mul_pos x.2 y.2⟩
def Pos.one : Pos := ⟨1, by decide⟩
def Pos.inv (x : Pos) : Pos := ⟨1 / x.1, div_pos (by decide) x.2⟩

theorem mulLaws : GroupLaws Pos.mul Pos.one Pos.inv := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> intros <;> apply Subtype.ext <;>
    simp only [Pos.mul, Pos.one, Pos.inv]
  · grind
  · grind
  · grind
  · rename_i x; have := x.2; grind
  · rename_i x; have := x.2; grind

open Classical in
/-- The ratio of the two rates on an edge. -/
noncomputable def ratio (w : V → V → Rat) (a b : V) : Pos :=
  if h : 0 < w a b ∧ 0 < w b a then ⟨w a b / w b a, div_pos h.1 h.2⟩ else Pos.one

theorem ratio_val {w : V → V → Rat} {a b : V} (h : 0 < w a b) (h' : 0 < w b a) :
    (ratio w a b).1 = w a b / w b a := by
  unfold ratio; rw [dite_eq_left ⟨h, h'⟩]

theorem ratioReversible {w : V → V → Rat} (hE : ∀ a b, E a b → E b a) (hw : ∀ a b, E a b → 0 < w a b) :
    Reversible E Pos.one Pos.inv (ratio w) := by
  refine ⟨hE, fun a b h => ?_, fun a h => ?_⟩ <;> apply Subtype.ext
  · have h1 := hw a b h
    have h2 := hw b a (hE a b h)
    simp only [Pos.inv]; rw [ratio_val h1 h2, ratio_val h2 h1]; grind
  · have h1 := hw a a h
    rw [ratio_val h1 h1]; simp only [Pos.one]; grind

theorem hol_ratio {w : V → V → Rat} (hE : ∀ a b, E a b → E b a) (hw : ∀ a b, E a b → 0 < w a b)
    {a : V} {l : List V} (hl : IsWalk E a l) :
    (hol Pos.mul Pos.one (ratio w) a l).1 * product (fun x y => w y x) a l = product w a l := by
  induction l generalizing a with
  | nil => simp only [hol, product, Pos.one]; grind
  | cons b l ih =>
    have h1 := hw a b hl.1
    have h2 := hw b a (hE a b hl.1)
    have h3 := ih hl.2
    simp only [hol, product, Pos.mul]
    rw [ratio_val h1 h2, ← h3]
    have : w a b / w b a * w b a = w a b := div_mul_self h2
    generalize w a b / w b a = r at *
    rw [← this]; grind

/-- **Balance iff equal products.** Positive edge rates are balanced by some positive weight iff on
every simple cycle the product of the rates is the same in both directions. -/
theorem balance_iff_cycles {w : V → V → Rat} (hE : ∀ a b, E a b → E b a)
    (hw : ∀ a b, E a b → 0 < w a b) :
    (∃ p : V → Rat, (∀ a, 0 < p a) ∧ ∀ a b, E a b → p a * w a b = p b * w b a) ↔
      ∀ a l, IsCycle E a l →
        product w a (l ++ [a]) = product (fun x y => w y x) a (l ++ [a]) := by
  have h := potential_iff_cycles mulLaws (ratioReversible hE hw)
  have h1 : (∃ p : V → Rat, (∀ a, 0 < p a) ∧ ∀ a b, E a b → p a * w a b = p b * w b a) ↔
      ∃ p : V → Pos, ∀ a b, E a b → p b = Pos.mul (p a) (ratio w a b) := by
    constructor
    · rintro ⟨p, hp, h⟩
      refine ⟨fun a => ⟨p a, hp a⟩, fun a b hab => Subtype.ext ?_⟩
      have h1 := hw a b hab
      have h2 := hw b a (hE a b hab)
      have h3 := h a b hab
      simp only [Pos.mul]; rw [ratio_val h1 h2]; grind
    · rintro ⟨p, h⟩
      refine ⟨fun a => (p a).1, fun a => (p a).2, fun a b hab => ?_⟩
      have h1 := hw a b hab
      have h2 := hw b a (hE a b hab)
      have h3 := congrArg Subtype.val (h a b hab)
      simp only [Pos.mul] at h3; rw [ratio_val h1 h2] at h3
      show (p a).1 * w a b = (p b).1 * w b a
      rw [h3]; grind
  rw [h1, h]
  refine ⟨fun H a l hl => ?_, fun H a l hl => Subtype.ext ?_⟩
  · have h2 := hol_ratio hE hw hl.1
    rw [H a l hl] at h2; simp only [Pos.one] at h2; grind
  · have h2 := hol_ratio hE hw hl.1
    have h3 : 0 < product (fun x y => w y x) a (l ++ [a]) :=
      product_pos (fun x y hxy => hw y x (hE x y hxy)) hl.1
    rw [H a l hl] at h2; simp only [Pos.one]
    exact eq_one_of_mul_eq h3 h2

end Exact

/-! ### Inequalities -/

section OneSided
variable {V : Type}

/-- **No losing loop, then prices exist.** If every closed walk has a nonnegative sum, some `p` satisfies
`p b <= p a + f a b` on every edge. The proof removes one vertex at a time. -/
theorem prices_of_loops (vs : List V) : ∀ (E : V → V → Prop) (f : V → V → Rat),
    (∀ a b, E a b → a ∈ vs ∧ b ∈ vs) → (∀ a l, IsLoop E a l → 0 ≤ loop f a l) →
    ∃ p : V → Rat, ∀ a b, E a b → p b ≤ p a + f a b := by
  classical
  induction vs with
  | nil => intro E f hE _; exact ⟨fun _ => 0, fun a b h => absurd (hE a b h).1 (by simp)⟩
  | cons v vs ih =>
    intro E f hE hl
    -- edges that avoid `v`, with every detour through `v` replaced by one step
    let E' : V → V → Prop := fun a b => (a ≠ v ∧ b ≠ v) ∧ (E a b ∨ (E a v ∧ E v b))
    let f' : V → V → Rat := fun a b =>
      if E a v ∧ E v b then (if E a b then min (f a b) (f a v + f v b) else f a v + f v b) else f a b
    have step : ∀ a b, E' a b → ∃ s, IsWalk E a (s ++ [b]) ∧ along f a (s ++ [b]) = f' a b := by
      rintro a b ⟨-, h⟩
      have direct : E a b → f' a b = f a b →
          ∃ s, IsWalk E a (s ++ [b]) ∧ along f a (s ++ [b]) = f' a b := fun h1 h2 =>
        ⟨[], ⟨h1, trivial⟩, by simp only [List.nil_append, along]; grind⟩
      have detour : E a v ∧ E v b → f' a b = f a v + f v b →
          ∃ s, IsWalk E a (s ++ [b]) ∧ along f a (s ++ [b]) = f' a b := fun h1 h2 =>
        ⟨[v], ⟨h1.1, h1.2, trivial⟩, by simp only [List.cons_append, List.nil_append, along]; grind⟩
      by_cases h1 : E a v ∧ E v b
      · by_cases h2 : E a b
        · have e : f' a b = min (f a b) (f a v + f v b) := by simp only [f']; rw [ite_eq_left h1, ite_eq_left h2]
          rcases Rat.le_total (a := f a b) (b := f a v + f v b) with h3 | h3
          · exact direct h2 (by rw [e]; grind)
          · exact detour h1 (by rw [e]; grind)
        · exact detour h1 (by simp only [f']; rw [ite_eq_left h1, ite_eq_right h2])
      · exact direct (h.resolve_right h1) (by simp only [f']; rw [ite_eq_right h1])
    have walk : ∀ (l : List V) (a b : V), IsWalk E' a (l ++ [b]) →
        ∃ m, IsWalk E a (m ++ [b]) ∧ along f a (m ++ [b]) = along f' a (l ++ [b]) := by
      intro l
      induction l with
      | nil =>
        intro a b h
        obtain ⟨s, h1, h2⟩ := step a b h.1
        exact ⟨s, h1, by rw [h2]; simp only [List.nil_append, along]; grind⟩
      | cons c l ihl =>
        intro a b h
        obtain ⟨s, h1, h2⟩ := step a c h.1
        obtain ⟨m, h3, h4⟩ := ihl c b h.2
        refine ⟨s ++ c :: m, ?_, ?_⟩
        · rw [List.append_assoc, List.cons_append, isWalk_append]; exact ⟨h1, h3⟩
        · rw [List.append_assoc, List.cons_append, along_append, h2, h4]
          simp only [List.cons_append, along]
    obtain ⟨p, hp⟩ := ih E' f'
      (by
        rintro a b ⟨⟨ha, hb⟩, h | h⟩
        · have := hE a b h; grind
        · have h1 := (hE a v h.1).1
          have h2 := (hE v b h.2).2
          grind)
      (by
        intro a l h
        obtain ⟨m, h1, h2⟩ := walk l a a h
        have := hl a m h1
        unfold loop at this ⊢; rwa [h2] at this)
    obtain ⟨x, hx, hx'⟩ := exists_between ((v :: vs).filter fun b => b ≠ v ∧ E v b)
      ((v :: vs).filter fun a => a ≠ v ∧ E a v) (fun b => p b - f v b) (fun a => p a + f a v) (by
        intro b hb a ha
        simp only [List.mem_filter, decide_eq_true_eq] at ha hb
        have h1 := hp a b ⟨⟨ha.2.1, hb.2.1⟩, .inr ⟨ha.2.2, hb.2.2⟩⟩
        have h2 : f' a b ≤ f a v + f v b := by
          simp only [f']; rw [ite_eq_left ⟨ha.2.2, hb.2.2⟩]; split <;> grind
        grind)
    refine ⟨fun y => if y = v then x else p y, fun a b hab => ?_⟩
    have hm := hE a b hab
    by_cases ha : a = v
    · by_cases hb : b = v
      · subst ha; subst hb
        have := hl b [] ⟨hab, trivial⟩
        simp only [loop, List.nil_append, along] at this
        grind
      · subst ha
        have := hx b (by simp only [List.mem_filter, decide_eq_true_eq]; exact ⟨hm.2, hb, hab⟩)
        simp only [ite_eq_right hb, ite_true]; grind
    · by_cases hb : b = v
      · subst hb
        have := hx' a (by simp only [List.mem_filter, decide_eq_true_eq]; exact ⟨hm.1, ha, hab⟩)
        simp only [ite_eq_right ha, ite_true]; grind
      · have h1 := hp a b ⟨⟨ha, hb⟩, .inl hab⟩
        have h2 : f' a b ≤ f a b := by
          simp only [f']; split
          · grind
          · exact Rat.le_refl
        simp only [ite_eq_right ha, ite_eq_right hb]; grind

theorem loop_nonneg_of_prices {E : V → V → Prop} {f : V → V → Rat} {p : V → Rat}
    (hp : ∀ a b, E a b → p b ≤ p a + f a b) {a : V} {l : List V} (hl : IsLoop E a l) :
    0 ≤ loop f a l := by
  have h := along_le (f := fun x y => p y - p x) (g := f) (fun x y h => by have := hp x y h; grind) hl
  have := loop_potential p a l
  unfold loop at this ⊢; grind

theorem along_const (c : Rat) (a : V) (l : List V) :
    along (fun _ _ => c) a l = (l.length : Rat) * c := by
  induction l generalizing a with
  | nil => simp [along]
  | cons b l ih => simp only [along, ih, List.length_cons, Rat.natCast_add]; grind

/-- **Arrow of time.** On a finite set, a relation admits a function that strictly falls along every
step iff no closed walk exists. -/
theorem lyapunov_iff_no_loop (vs : List V) {E : V → V → Prop} (hE : ∀ a b, E a b → a ∈ vs ∧ b ∈ vs) :
    (∃ p : V → Rat, ∀ a b, E a b → p b < p a) ↔ ∀ a l, ¬ IsLoop E a l := by
  constructor
  · rintro ⟨p, hp⟩ a l hl
    have key : ∀ (l : List V) (a b : V), IsWalk E a (l ++ [b]) → p b < p a := by
      intro l
      induction l with
      | nil => intro a b h; exact hp a b h.1
      | cons c l ih =>
        intro a b h
        have h1 := hp a c h.1
        have h2 := ih c b h.2
        grind
    have := key l a a hl
    grind
  · intro h
    obtain ⟨p, hp⟩ := prices_of_loops vs E (fun _ _ => -1) hE fun a l hl => absurd hl (h a l)
    exact ⟨p, fun a b hab => by have := hp a b hab; grind⟩

end OneSided

/-! ### Spanning trees -/

section Trees
variable {V : Type}

/-- A spanning tree: every vertex except the root has a parent, and its branch from the root is the
branch of the parent plus one step. -/
structure Tree (E : V → V → Prop) where
  root : V
  parent : V → V
  branch : V → List V
  branch_root : branch root = []
  step : ∀ v, v ≠ root → E (parent v) v ∧ branch v = branch (parent v) ++ [v]

namespace Tree
variable {E : V → V → Prop} (T : Tree E)

theorem along_snoc (f : V → V → Rat) (v u : V) :
    along f T.root (T.branch v ++ [u]) = along f T.root (T.branch v) + f v u := by
  classical
  by_cases h : v = T.root
  · subst h; rw [T.branch_root]; simp only [List.nil_append, along]; grind
  · rw [(T.step v h).2, List.append_assoc, List.singleton_append, along_append]
    simp only [along]; grind

theorem branch_walk (v : V) : ∀ n, (T.branch v).length ≤ n → IsWalk E T.root (T.branch v) := by
  classical
  intro n
  induction n generalizing v with
  | zero => intro h; rw [List.length_eq_zero_iff.1 (Nat.le_zero.1 h)]; trivial
  | succ n ih =>
    intro h
    by_cases hv : v = T.root
    · subst hv; rw [T.branch_root]; trivial
    · obtain ⟨h1, h2⟩ := T.step v hv
      rw [h2] at h ⊢
      have h3 := ih (T.parent v) (by simp at h; omega)
      by_cases hp : T.parent v = T.root
      · rw [hp, T.branch_root]; rw [hp] at h1; exact ⟨h1, trivial⟩
      · obtain ⟨-, h4⟩ := T.step _ hp
        rw [h4] at h3 ⊢
        rw [List.append_assoc, List.singleton_append, isWalk_append]; exact ⟨h3, h1, trivial⟩

/-- Sum around the fundamental loop of the edge `a b`: out along the branch of `a`, over the edge, and
back along the branch of `b`. The common part of the two branches cancels. -/
def fundamental (J : V → V → Rat) (a b : V) : Rat :=
  along J T.root (T.branch a) + J a b - along J T.root (T.branch b)

/-- An edge of the tree itself. -/
def Uses (a b : V) : Prop := (b ≠ T.root ∧ T.parent b = a) ∨ (a ≠ T.root ∧ T.parent a = b)

theorem fundamental_of_uses {J : V → V → Rat} (hJ : ∀ a b, E a b → J b a = -J a b) {a b : V}
    (h : T.Uses a b) : T.fundamental J a b = 0 := by
  unfold fundamental
  rcases h with ⟨h, rfl⟩ | ⟨h, rfl⟩
  · rw [(T.step b h).2, along_snoc]; grind
  · rw [(T.step a h).2, along_snoc, hJ _ _ (T.step a h).1]; grind

/-- **One loop per missing edge.** A flow is a gradient iff the fundamental loops of the edges outside
one spanning tree have sum zero. -/
theorem gradient_iff_fundamental {J : V → V → Rat} (hJ : ∀ a b, E a b → J b a = -J a b) :
    (∃ p : V → Rat, ∀ a b, E a b → J a b = p b - p a) ↔
      ∀ a b, E a b → ¬ T.Uses a b → T.fundamental J a b = 0 := by
  classical
  constructor
  · rintro ⟨p, hp⟩ a b hab -
    have key : ∀ v, along J T.root (T.branch v) = p v - p T.root := by
      intro v
      by_cases hv : v = T.root
      · subst hv; rw [T.branch_root]; simp only [along]; grind
      · have h1 := T.branch_walk v _ (Nat.le_refl _)
        rw [along_congr hp h1, (T.step v hv).2, along_potential]
    unfold fundamental; rw [key a, key b, hp a b hab]; grind
  · intro h
    refine ⟨fun v => along J T.root (T.branch v), fun a b hab => ?_⟩
    have : T.fundamental J a b = 0 := by
      by_cases hu : T.Uses a b
      · exact T.fundamental_of_uses hJ hu
      · exact h a b hab hu
    unfold fundamental at this; grind

end Tree

/-- Every connected graph has a spanning tree with any chosen root. -/
theorem exists_tree {E : V → V → Prop} (h : Connected E) (r : V) : ∃ T : Tree E, T.root = r := by
  classical
  let D : V → Nat → Prop := fun v n => (v = r ∧ n = 0) ∨ ∃ l, IsWalk E r (l ++ [v]) ∧ n = l.length + 1
  have hD : ∀ v, ∃ n, D v n := by
    intro v
    rcases h r v with e | ⟨l, hl⟩
    · exact ⟨0, .inl ⟨e.symm, rfl⟩⟩
    · exact ⟨_, .inr ⟨l, hl, rfl⟩⟩
  let d : V → Nat := fun v => Classical.choose (exists_least (hD v))
  have hd : ∀ v, D v (d v) ∧ ∀ m, D v m → d v ≤ m := fun v => Classical.choose_spec (exists_least (hD v))
  have hpar : ∀ v, ∃ u, v ≠ r → E u v ∧ d u < d v := by
    intro v
    by_cases hv : v = r
    · exact ⟨v, fun h => absurd hv h⟩
    · rcases (hd v).1 with ⟨e, -⟩ | ⟨l, hl, hn⟩
      · exact absurd e hv
      · rcases List.eq_nil_or_concat l with rfl | ⟨m, u, rfl⟩ <;> try rw [List.concat_eq_append] at hl hn
        · refine ⟨r, fun _ => ⟨hl.1, ?_⟩⟩
          have := (hd r).2 0 (.inl ⟨rfl, rfl⟩)
          omega
        · rw [List.append_assoc, List.singleton_append, isWalk_append] at hl
          refine ⟨u, fun _ => ⟨hl.2.1, ?_⟩⟩
          have := (hd u).2 (m.length + 1) (.inr ⟨m, hl.1, rfl⟩)
          simp only [List.length_append, List.length_singleton] at hn
          omega
  let par : V → V := fun v => Classical.choose (hpar v)
  have hp : ∀ v, v ≠ r → E (par v) v ∧ d (par v) < d v := fun v => Classical.choose_spec (hpar v)
  let br : Nat → V → List V := fun n => Nat.rec (fun _ => [])
    (fun _ g v => if v = r then [] else g (par v) ++ [v]) n
  have br_succ : ∀ n v, br (n + 1) v = if v = r then [] else br n (par v) ++ [v] := fun _ _ => rfl
  have stable : ∀ n v, d v ≤ n → br n v = br (n + 1) v := by
    intro n
    induction n with
    | zero =>
      intro v hv
      by_cases e : v = r
      · rw [br_succ, ite_eq_left e]; rfl
      · have := (hp v e).2; omega
    | succ n ih =>
      intro v hv
      rw [br_succ n, br_succ (n + 1)]
      by_cases e : v = r
      · rw [ite_eq_left e, ite_eq_left e]
      · rw [ite_eq_right e, ite_eq_right e, ih _ (by have := (hp v e).2; omega)]
  have stable' : ∀ k v, br (d v + k) v = br (d v) v := by
    intro k v
    induction k with
    | zero => rfl
    | succ k ih => rw [← Nat.add_assoc, ← stable _ v (by omega), ih]
  refine ⟨⟨r, par, fun v => br (d v) v, ?_, fun v hv => ⟨(hp v hv).1, ?_⟩⟩, rfl⟩
  · show br (d r) r = []
    have : d r = 0 := Nat.le_zero.1 ((hd r).2 0 (.inl ⟨rfl, rfl⟩))
    rw [this]; rfl
  · show br (d v) v = br (d (par v)) (par v) ++ [v]
    have h1 := (hp v hv).2
    obtain ⟨k, hk⟩ := Nat.exists_eq_add_of_lt h1
    rw [hk, br_succ, ite_eq_right hv, stable']

end Trees

end EqTransport
