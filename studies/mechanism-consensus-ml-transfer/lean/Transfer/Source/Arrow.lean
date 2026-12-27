/-
Strict preference orders, social welfare functions and Arrow's theorem.
-/
namespace MechanismConsensus

/-- A strict total order; `r.lt a b` reads "`a` is ranked above `b`". -/
structure Order (A : Type) where
  lt : A → A → Prop
  irrefl : ∀ a, ¬ lt a a
  trans : ∀ {a b c}, lt a b → lt b c → lt a c
  total : ∀ {a b}, a ≠ b → lt a b ∨ lt b a

namespace Order
variable {A : Type}

theorem asymm (r : Order A) {a b : A} (h : r.lt a b) : ¬ r.lt b a := fun h' => r.irrefl a (r.trans h h')

theorem ne (r : Order A) {a b : A} (h : r.lt a b) : a ≠ b := fun e => r.irrefl b (e ▸ h)

theorem not_lt (r : Order A) {a b : A} (hab : a ≠ b) : ¬ r.lt a b ↔ r.lt b a :=
  ⟨fun h => (r.total hab).resolve_left h, r.asymm⟩

theorem ext {r s : Order A} (h : ∀ a b, r.lt a b ↔ s.lt a b) : r = s := by
  cases r; cases s
  simp only [mk.injEq]
  funext a b
  exact propext (h a b)

/-- Move the alternatives in `S` above all others and keep both blocks in their old order. -/
def lift (S : A → Prop) (r : Order A) : Order A where
  lt a b := (S a ∧ ¬ S b) ∨ ((S a ↔ S b) ∧ r.lt a b)
  irrefl a := by have := r.irrefl a; grind
  trans := by
    intro a b c h h'
    have := @r.trans a b c
    grind
  total := by
    intro a b h
    have := r.total h
    grind

theorem lift_above {S : A → Prop} {r : Order A} {a b : A} (ha : S a) (hb : ¬ S b) : (lift S r).lt a b :=
  Or.inl ⟨ha, hb⟩

theorem lift_same {S : A → Prop} {r : Order A} {a b : A} (h : S a ↔ S b) :
    (lift S r).lt a b ↔ r.lt a b := by
  constructor
  · rintro (⟨h1, h2⟩ | ⟨_, h1⟩)
    · exact absurd (h.1 h1) h2
    · exact h1
  · exact fun h1 => Or.inr ⟨h, h1⟩

end Order

/-- One order for each voter. -/
abbrev Profile (V A : Type) := V → Order A

/-- A rule that turns every profile into one social order. -/
abbrev Welfare (V A : Type) := Profile V A → Order A

/-- If everybody ranks `a` above `b`, so does society. -/
def Pareto {V A : Type} (F : Welfare V A) : Prop :=
  ∀ P a b, (∀ i, (P i).lt a b) → (F P).lt a b

/-- The social ranking of `a` and `b` depends only on how each voter ranks `a` and `b`. -/
def Independent {V A : Type} (F : Welfare V A) : Prop :=
  ∀ P Q a b, (∀ i, (P i).lt a b ↔ (Q i).lt a b) → ((F P).lt a b ↔ (F Q).lt a b)

/-- One voter's order is always the social order. -/
def Dictatorial {V A : Type} (F : Welfare V A) : Prop := ∃ i, ∀ P, F P = P i

namespace Arrow
variable {V A : Type} {F : Welfare V A}

/-- The group `S` forces `a` above `b` whatever the others say. -/
def Forces (F : Welfare V A) (S : V → Prop) (a b : A) : Prop :=
  ∀ P, (∀ i, S i → (P i).lt a b) → (F P).lt a b

/-- The group `S` once got `a` above `b` against everybody else. -/
def Wins (F : Welfare V A) (S : V → Prop) (a b : A) : Prop :=
  ∃ P, (∀ i, S i → (P i).lt a b) ∧ (∀ i, ¬ S i → (P i).lt b a) ∧ (F P).lt a b

/-- The group `S` forces every pair. -/
def Decisive (F : Welfare V A) (S : V → Prop) : Prop := ∀ a b, a ≠ b → Forces F S a b

theorem Wins.transfer (hI : Independent F) {S : V → Prop} {a b : A} (h : Wins F S a b) {Q : Profile V A}
    (h1 : ∀ i, S i → (Q i).lt a b) (h2 : ∀ i, ¬ S i → (Q i).lt b a) : (F Q).lt a b := by
  obtain ⟨P, p1, p2, p3⟩ := h
  refine (hI P Q a b fun i => ?_).1 p3
  by_cases hi : S i
  · exact ⟨fun _ => h1 i hi, fun _ => p1 i hi⟩
  · exact ⟨fun h => absurd h ((P i).asymm (p2 i hi)), fun h => absurd h ((Q i).asymm (h2 i hi))⟩

theorem Forces.wins (base : Order A) {S : V → Prop} {a b : A} (hab : a ≠ b) (h : Forces F S a b) :
    Wins F S a b := by
  classical
  let P : Profile V A := fun i => if S i then base.lift (· = a) else base.lift (· = b)
  have h1 : ∀ i, S i → (P i).lt a b := fun i hi => by
    simp only [P, ite_eq_left hi]; exact Order.lift_above rfl (Ne.symm hab)
  refine ⟨P, h1, fun i hi => ?_, h P h1⟩
  simp only [P, ite_eq_right hi]; exact Order.lift_above rfl hab

/-- A group that wins `a` over `b` forces `a` over every third alternative. -/
theorem Wins.forces_right (hP : Pareto F) (hI : Independent F) {S : V → Prop} {a b c : A}
    (hab : a ≠ b) (hca : c ≠ a) (hcb : c ≠ b) (h : Wins F S a b) : Forces F S a c := by
  classical
  intro P hS
  -- voters in `S`: a > b > c; the others: b on top, the rest as before
  let Q : Profile V A := fun i =>
    if S i then ((P i).lift (· = b)).lift (· = a) else (P i).lift (· = b)
  have q1 : ∀ i, S i → (Q i).lt a b := fun i hi => by
    simp only [Q, ite_eq_left hi]; exact Order.lift_above rfl (Ne.symm hab)
  have q2 : ∀ i, ¬ S i → (Q i).lt b a := fun i hi => by
    simp only [Q, ite_eq_right hi]; exact Order.lift_above rfl hab
  have q3 : ∀ i, (Q i).lt b c := fun i => by
    by_cases hi : S i
    · simp only [Q, ite_eq_left hi]
      exact (Order.lift_same (by simp [Ne.symm hab, hca])).2 (Order.lift_above rfl hcb)
    · simp only [Q, ite_eq_right hi]; exact Order.lift_above rfl hcb
  have hac := (F Q).trans (h.transfer hI q1 q2) (hP Q b c q3)
  refine (hI P Q a c fun i => ?_).2 hac
  by_cases hi : S i
  · refine ⟨fun _ => ?_, fun _ => hS i hi⟩
    exact (Q i).trans (q1 i hi) (q3 i)
  · simp only [Q, ite_eq_right hi]
    exact (Order.lift_same (by simp [hab, hcb])).symm

/-- A group that wins `a` over `b` forces every third alternative over `b`. -/
theorem Wins.forces_left (hP : Pareto F) (hI : Independent F) {S : V → Prop} {a b c : A}
    (hab : a ≠ b) (hca : c ≠ a) (hcb : c ≠ b) (h : Wins F S a b) : Forces F S c b := by
  classical
  intro P hS
  -- voters in `S`: c > a > b; the others: a at the bottom, the rest as before
  let Q : Profile V A := fun i =>
    if S i then ((P i).lift (· ≠ a)).lift (· ≠ b) else (P i).lift (· ≠ a)
  have q1 : ∀ i, S i → (Q i).lt a b := fun i hi => by
    simp only [Q, ite_eq_left hi]; exact Order.lift_above hab (by simp)
  have q2 : ∀ i, ¬ S i → (Q i).lt b a := fun i hi => by
    simp only [Q, ite_eq_right hi]; exact Order.lift_above (Ne.symm hab) (by simp)
  have q3 : ∀ i, (Q i).lt c a := fun i => by
    by_cases hi : S i
    · simp only [Q, ite_eq_left hi]
      exact (Order.lift_same (by simp [hab, hcb])).2 (Order.lift_above hca (by simp))
    · simp only [Q, ite_eq_right hi]; exact Order.lift_above hca (by simp)
  have hcb' := (F Q).trans (hP Q c a q3) (h.transfer hI q1 q2)
  refine (hI P Q c b fun i => ?_).2 hcb'
  by_cases hi : S i
  · refine ⟨fun _ => ?_, fun _ => hS i hi⟩
    exact (Q i).trans (q3 i) (q1 i hi)
  · simp only [Q, ite_eq_right hi]
    exact (Order.lift_same (by simp [hca, Ne.symm hab])).symm

/-- Three different alternatives give a third one for every pair. -/
theorem third {a b c : A} (hab : a ≠ b) (hac : a ≠ c) (hbc : b ≠ c) (x y : A) : ∃ z, z ≠ x ∧ z ≠ y := by
  by_cases h1 : a ≠ x ∧ a ≠ y
  · exact ⟨a, h1⟩
  by_cases h2 : b ≠ x ∧ b ≠ y
  · exact ⟨b, h2⟩
  exact ⟨c, by grind⟩

/-- A group that wins one pair forces all pairs. -/
theorem Wins.decisive (base : Order A) (three : ∀ x y : A, ∃ z, z ≠ x ∧ z ≠ y) (hP : Pareto F)
    (hI : Independent F) {S : V → Prop} {a b : A} (hab : a ≠ b) (h : Wins F S a b) : Decisive F S := by
  have right : ∀ {a b}, a ≠ b → Wins F S a b → ∀ y, y ≠ a → Forces F S a y := by
    intro a b hab h y hy
    by_cases hyb : y = b
    · subst hyb
      obtain ⟨c, hca, hcy⟩ := three a y
      have hc := h.forces_right hP hI hab hca hcy
      exact (hc.wins base (Ne.symm hca)).forces_right hP hI (Ne.symm hca) hy (Ne.symm hcy)
    · exact h.forces_right hP hI hab hy hyb
  intro x y hxy
  by_cases hy : y = a
  · subst hy
    by_cases hxb : x = b
    · subst hxb
      obtain ⟨z, hzy, hzx⟩ := three y x
      have h1 := (right hab h z hzy).wins base (Ne.symm hzy)
      have h2 := (h1.forces_left hP hI (Ne.symm hzy) hxy (Ne.symm hzx)).wins base (Ne.symm hzx)
      exact right (Ne.symm hzx) h2 y (Ne.symm hxy)
    · have h2 := (h.forces_left hP hI hab hxy hxb).wins base hxb
      exact right hxb h2 y (Ne.symm hxy)
  · by_cases hx : x = a
    · subst hx; exact right hab h y hy
    · exact ((right hab h y hy).wins base (Ne.symm hy)).forces_left hP hI (Ne.symm hy) hx hxy

theorem Forces.mono {S T : V → Prop} (hST : ∀ i, S i → T i) {a b : A} (h : Forces F S a b) :
    Forces F T a b := fun P hP => h P fun i hi => hP i (hST i hi)

/-- If a decisive group is split in two, one of the parts is decisive. -/
theorem Decisive.split (base : Order A) {a b c : A} (hab : a ≠ b) (hac : a ≠ c) (hbc : b ≠ c)
    (hP : Pareto F) (hI : Independent F) {S : V → Prop} (h : Decisive F S) (T : V → Prop) :
    Decisive F (fun i => S i ∧ T i) ∨ Decisive F (fun i => S i ∧ ¬ T i) := by
  classical
  have three := third hab hac hbc
  -- S and T: a > b > c;  S without T: b > c > a;  the others: c > a > b
  let P : Profile V A := fun i =>
    if S i then
      if T i then ((base.lift (· = c)).lift (· = b)).lift (· = a)
      else ((base.lift (· = a)).lift (· = c)).lift (· = b)
    else ((base.lift (· = b)).lift (· = a)).lift (· = c)
  have t1 : ∀ i, S i ∧ T i → (P i).lt a b ∧ (P i).lt b c := fun i hi => by
    simp only [P, ite_eq_left hi.1, ite_eq_left hi.2]
    exact ⟨Order.lift_above rfl (Ne.symm hab),
      (Order.lift_same (by simp [Ne.symm hab, Ne.symm hac])).2 (Order.lift_above rfl (Ne.symm hbc))⟩
  have t2 : ∀ i, S i ∧ ¬ T i → (P i).lt b c ∧ (P i).lt c a := fun i hi => by
    simp only [P, ite_eq_left hi.1, ite_eq_right hi.2]
    exact ⟨Order.lift_above rfl (Ne.symm hbc),
      (Order.lift_same (by simp [Ne.symm hbc, hab])).2 (Order.lift_above rfl hac)⟩
  have t3 : ∀ i, ¬ S i → (P i).lt c a ∧ (P i).lt a b := fun i hi => by
    simp only [P, ite_eq_right hi]
    exact ⟨Order.lift_above rfl hac,
      (Order.lift_same (by simp [hac, hbc])).2 (Order.lift_above rfl (Ne.symm hab))⟩
  have hbc' : (F P).lt b c := h b c hbc P fun i hi => by
    by_cases ht : T i
    · exact (t1 i ⟨hi, ht⟩).2
    · exact (t2 i ⟨hi, ht⟩).1
  rcases (F P).total hab with hab' | hba'
  · left
    refine Wins.decisive base three hP hI hac ⟨P, fun i hi => ?_, fun i hi => ?_, (F P).trans hab' hbc'⟩
    · exact (P i).trans (t1 i hi).1 (t1 i hi).2
    · by_cases hs : S i
      · exact (t2 i ⟨hs, fun ht => hi ⟨hs, ht⟩⟩).2
      · exact (t3 i hs).1
  · right
    refine Wins.decisive base three hP hI (Ne.symm hab) ⟨P, fun i hi => ?_, fun i hi => ?_, hba'⟩
    · exact (P i).trans (t2 i hi).1 (t2 i hi).2
    · by_cases hs : S i
      · have ht : T i := Classical.byContradiction fun ht => hi ⟨hs, ht⟩
        exact (t1 i ⟨hs, ht⟩).1
      · exact (t3 i hs).2

/-- In a finite electorate every decisive group contains a voter who is decisive alone. -/
theorem Decisive.single (base : Order A) {a b c : A} (hab : a ≠ b) (hac : a ≠ c) (hbc : b ≠ c)
    (hP : Pareto F) (hI : Independent F) (l : List V) :
    ∀ S : V → Prop, (∀ i, S i → i ∈ l) → Decisive F S → ∃ i, Decisive F (· = i) := by
  induction l with
  | nil =>
    intro S hS h
    have none : ∀ P : Profile V A, (F P).lt a b ∧ (F P).lt b a := fun P =>
      ⟨h a b hab P fun i hi => absurd (hS i hi) (by simp),
       h b a (Ne.symm hab) P fun i hi => absurd (hS i hi) (by simp)⟩
    have := none fun _ => base
    exact absurd this.2 ((F _).asymm this.1)
  | cons v l ih =>
    intro S hS h
    rcases h.split base hab hac hbc hP hI (· = v) with h | h
    · exact ⟨v, fun x y hxy => (h x y hxy).mono fun i hi => hi.2⟩
    · exact ih _ (fun i hi => (List.mem_cons.1 (hS i hi.1)).resolve_left hi.2) h

/-- **Arrow's theorem.** `voters` lists the electorate, `base` is any order, and `a`, `b`, `c` are
different alternatives. -/
theorem dictator (voters : List V) (all : ∀ i, i ∈ voters) (base : Order A) {a b c : A} (hab : a ≠ b)
    (hac : a ≠ c) (hbc : b ≠ c) (hP : Pareto F) (hI : Independent F) : Dictatorial F := by
  have whole : Decisive F (fun _ => True) := fun x y _ P h => hP P x y fun i => h i trivial
  obtain ⟨i, hi⟩ := whole.single base hab hac hbc hP hI voters _ fun i _ => all i
  refine ⟨i, fun P => Order.ext fun x y => ?_⟩
  have force : ∀ x y, (P i).lt x y → (F P).lt x y := fun x y h =>
    hi x y ((P i).ne h) P fun j hj => hj ▸ h
  refine ⟨fun h => ?_, force x y⟩
  exact ((P i).total ((F P).ne h)).resolve_right fun h' => (F P).asymm h (force y x h')

end Arrow

/-- The order of numbers, smallest first. -/
def Order.nat (m : Nat) : Order (Fin m) where
  lt a b := a < b
  irrefl a := by omega
  trans := by intro a b c h h'; omega
  total := by intro a b h; omega

/-- **Arrow's theorem** for `n` voters and `m >= 3` alternatives: unanimity and independence of
irrelevant alternatives leave only dictatorships. -/
theorem arrow {n m : Nat} (hm : 3 ≤ m) {F : Welfare (Fin n) (Fin m)} (hP : Pareto F)
    (hI : Independent F) : Dictatorial F :=
  Arrow.dictator (List.finRange n) List.mem_finRange (Order.nat m)
    (a := ⟨0, by omega⟩) (b := ⟨1, by omega⟩) (c := ⟨2, by omega⟩)
    (by simp) (by simp) (by simp) hP hI

/-- Dictatorships satisfy both conditions, so the theorem describes them completely. -/
theorem arrow_iff {n m : Nat} (hm : 3 ≤ m) (F : Welfare (Fin n) (Fin m)) :
    (Pareto F ∧ Independent F) ↔ Dictatorial F := by
  refine ⟨fun h => arrow hm h.1 h.2, ?_⟩
  rintro ⟨i, hi⟩
  exact ⟨fun P a b h => by rw [hi]; exact h i, fun P Q a b h => by rw [hi, hi]; exact h i⟩

end MechanismConsensus
