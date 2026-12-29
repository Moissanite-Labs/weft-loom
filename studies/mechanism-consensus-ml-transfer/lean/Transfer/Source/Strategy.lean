import Transfer.Source.Arrow
import Transfer.Source.Basic
/-
Rules that pick one alternative: strategy-proofness, the Gibbard-Satterthwaite theorem as a consequence
of Arrow's theorem, and simple majority on two alternatives, including May's characterization.
-/
namespace MechanismConsensus

/-- A rule that picks one alternative for every profile of `n` voters. -/
abbrev Choice (n : Nat) (A : Type) := Profile (Fin n) A → A

/-- No voter ever gets a better alternative by reporting a different order. -/
def StrategyProof {n : Nat} {A : Type} (f : Choice n A) : Prop :=
  ∀ (P : Profile (Fin n) A) i r, ¬ (P i).lt (f (update P i r)) (f P)

/-- Every alternative is picked for some profile. -/
def Onto {n : Nat} {A : Type} (f : Choice n A) : Prop := ∀ a, ∃ P, f P = a

/-- One voter always gets their best alternative. -/
def Dictated {n : Nat} {A : Type} (f : Choice n A) : Prop :=
  ∃ i, ∀ (P : Profile (Fin n) A) x, x ≠ f P → (P i).lt (f P) x

namespace StrategyProof
variable {n : Nat} {A : Type} {f : Choice n A}

/-- If the picked alternative loses ground against no alternative in any order, it is picked again. -/
theorem monotone (h : StrategyProof f) {P Q : Profile (Fin n) A}
    (hPQ : ∀ i x, (P i).lt (f P) x → (Q i).lt (f P) x) : f Q = f P := by
  have step : ∀ k, k ≤ n → f (fun j => if j.val < k then Q j else P j) = f P := by
    intro k
    induction k with
    | zero => intro _; simp
    | succ k ih =>
      intro hk
      have ih := ih (by omega)
      let i : Fin n := ⟨k, hk⟩
      let R : Profile (Fin n) A := fun j => if j.val < k then Q j else P j
      have e1 : (fun j : Fin n => if j.val < k + 1 then Q j else P j) = update R i (Q i) := by
        funext j
        by_cases hj : j = i
        · subst hj; simp [i]
        · have : j.val ≠ k := fun e => hj (Fin.ext e)
          rw [update_ne _ _ hj]
          by_cases hlt : j.val < k
          · simp [R, hlt]; omega
          · simp [R, hlt]; omega
      have e2 : R = update (update R i (Q i)) i (P i) := by
        funext j
        by_cases hj : j = i
        · subst hj; simp [R, i]
        · rw [update_ne _ _ hj, update_ne _ _ hj]
      rw [e1]
      apply Classical.byContradiction
      intro hne
      have h1 := h R i (Q i)
      have h2 := h (update R i (Q i)) i (P i)
      have hRi : R i = P i := by simp [R, i]
      rw [← e2, show f R = f P from ih, update_self] at h2
      rw [show f R = f P from ih, hRi] at h1
      exact h2 (hPQ i _ (((P i).not_lt hne).1 h1))
  have := step n (Nat.le_refl n)
  rwa [show (fun j : Fin n => if j.val < n then Q j else P j) = Q by funext j; simp] at this

/-- An alternative that everybody ranks below another one is not picked. -/
theorem efficient (h : StrategyProof f) (ho : Onto f) {P : Profile (Fin n) A} {a b : A} (hab : a ≠ b)
    (hP : ∀ i, (P i).lt a b) : f P ≠ b := by
  intro hb
  obtain ⟨R, hR⟩ := ho a
  let Q : Profile (Fin n) A := fun i => ((P i).lift (· = b)).lift (· = a)
  have h1 : f Q = f P := h.monotone fun i x hx => by
    rw [hb] at hx ⊢
    have hxa : x ≠ a := fun e => (P i).asymm (hP i) (e ▸ hx)
    exact (Order.lift_same (by simp [Ne.symm hab, hxa])).2
      (Order.lift_above rfl (Ne.symm ((P i).ne hx)))
  have h2 : f Q = f R := h.monotone fun i x hx => by
    rw [hR] at hx ⊢
    exact Order.lift_above rfl (Ne.symm ((R i).ne hx))
  exact hab (by rw [← hR, ← h2, h1, hb])

/-- The alternatives in `S` move to the top in every order. -/
def raise (P : Profile (Fin n) A) (S : A → Prop) : Profile (Fin n) A := fun i => (P i).lift S

/-- With a group of alternatives on top, the rule picks from the group. -/
theorem raise_mem (h : StrategyProof f) (ho : Onto f) (P : Profile (Fin n) A) {S : A → Prop} {a : A}
    (ha : S a) : S (f (raise P S)) := by
  apply Classical.byContradiction
  intro hn
  refine h.efficient ho (P := raise P S) (a := a) (b := f (raise P S)) (fun e => ?_)
    (fun i => Order.lift_above ha hn) rfl
  rw [← e] at hn; exact hn ha

/-- The pick from a group stays when the group shrinks around it. -/
theorem raise_shrink (h : StrategyProof f) {P Q : Profile (Fin n) A} {S T : A → Prop} {a : A}
    (ha : f (raise P S) = a) (hTS : ∀ x, T x → S x) (haT : T a)
    (hPQ : ∀ i x, T x → (P i).lt a x → (Q i).lt a x) : f (raise Q T) = a := by
  rw [← ha]
  refine h.monotone fun i x hx => ?_
  rw [ha] at hx ⊢
  by_cases hx' : T x
  · refine (Order.lift_same (by simp [haT, hx'])).2 (hPQ i x hx' ?_)
    exact (Order.lift_same (by simp [hTS a haT, hTS x hx'])).1 hx
  · exact Order.lift_above haT hx'

/-- The social order behind a strategy-proof rule: `a` is above `b` if `a` is picked once both are
moved to the top. -/
def welfare (h : StrategyProof f) (ho : Onto f) : Welfare (Fin n) A := fun P =>
  { lt := fun a b => a ≠ b ∧ f (raise P fun x => x = a ∨ x = b) = a
    irrefl := fun a h => h.1 rfl
    total := by
      intro a b hab
      rcases h.raise_mem ho P (S := fun x => x = a ∨ x = b) (Or.inl rfl) with h1 | h1
      · exact Or.inl ⟨hab, h1⟩
      · refine Or.inr ⟨Ne.symm hab, ?_⟩
        rwa [show (fun x => x = b ∨ x = a) = (fun x => x = a ∨ x = b) by funext x; exact propext Or.comm]
    trans := by
      rintro a b c ⟨hab, h1⟩ ⟨hbc, h2⟩
      have shrink : ∀ {x y}, f (raise P fun z => z = a ∨ z = b ∨ z = c) = x →
          (y = a ∨ y = b ∨ y = c) → (x = a ∨ x = b ∨ x = c) → f (raise P fun z => z = x ∨ z = y) = x :=
        fun hx hy hx' => h.raise_shrink hx (by rintro z (rfl | rfl) <;> assumption) (Or.inl rfl)
          fun _ _ _ hlt => hlt
      have hac : a ≠ c := by
        rintro rfl
        rw [show (fun x => x = b ∨ x = a) = (fun x => x = a ∨ x = b) by funext x; exact propext Or.comm,
          h1] at h2
        exact hab h2
      refine ⟨hac, ?_⟩
      rcases h.raise_mem ho P (S := fun x => x = a ∨ x = b ∨ x = c) (Or.inl rfl) with h3 | h3 | h3
      · exact shrink h3 (by simp) (by simp)
      · have h4 := shrink h3 (y := a) (by simp) (by simp)
        rw [show (fun x => x = b ∨ x = a) = (fun x => x = a ∨ x = b) by funext x; exact propext Or.comm,
          h1] at h4
        exact absurd h4 hab
      · have h4 := shrink h3 (y := b) (by simp) (by simp)
        rw [show (fun x => x = c ∨ x = b) = (fun x => x = b ∨ x = c) by funext x; exact propext Or.comm,
          h2] at h4
        exact absurd h4 hbc }

/-- **Gibbard-Satterthwaite theorem**, general form: with three different alternatives, an onto
strategy-proof rule is dictated by one voter. -/
theorem dictated (h : StrategyProof f) (ho : Onto f) (base : Order A) {a b c : A} (hab : a ≠ b)
    (hac : a ≠ c) (hbc : b ≠ c) : Dictated f := by
  have hP : Pareto (h.welfare ho) := by
    intro P x y hxy
    rcases (h.welfare ho P).total (a := x) (b := y) (fun e => by
      subst e
      cases n with
      | zero =>
        obtain ⟨R, hR⟩ := ho a
        obtain ⟨R', hR'⟩ := ho b
        exact hab (by rw [← hR, ← hR', show R = R' from funext fun i => i.elim0])
      | succ n => exact (P 0).irrefl x (hxy 0)) with h1 | h1
    · exact h1
    · refine absurd h1.2 (h.efficient ho (a := x) (Ne.symm h1.1) fun i => ?_)
      exact (Order.lift_same (by simp)).2 (hxy i)
  have hI : Independent (h.welfare ho) := by
    have key : ∀ P Q x y, (∀ i, (P i).lt x y ↔ (Q i).lt x y) →
        (h.welfare ho P).lt x y → (h.welfare ho Q).lt x y := by
      rintro P Q x y hPQ ⟨hne, h1⟩
      refine ⟨hne, h.raise_shrink h1 (fun _ hx => hx) (Or.inl rfl) ?_⟩
      rintro i z (rfl | rfl) hz
      · exact absurd hz ((P i).irrefl _)
      · exact (hPQ i).1 hz
    exact fun P Q x y hPQ => ⟨key P Q x y hPQ, key Q P x y fun i => (hPQ i).symm⟩
  obtain ⟨i, hi⟩ := Arrow.dictator (List.finRange n) List.mem_finRange base hab hac hbc hP hI
  refine ⟨i, fun P x hx => ?_⟩
  rw [← hi P]
  refine ⟨Ne.symm hx, ?_⟩
  refine h.monotone fun j y hy => ?_
  by_cases hyx : y = x
  · subst hyx; exact (Order.lift_same (by simp)).2 hy
  · exact Order.lift_above (Or.inl rfl) (by simp [hyx, Ne.symm ((P j).ne hy)])

/-- The voters on a list all report `r`. -/
def changeAll (P : Profile (Fin n) A) (group : List (Fin n)) (r : Order A) : Profile (Fin n) A :=
  fun i => if i ∈ group then r else P i

/-- If a group with one common order gains by reporting another order together, then some single voter
gains at some profile on the way. -/
theorem group (h : StrategyProof f) {truth : Order A} (r : Order A) :
    ∀ (group : List (Fin n)) (P : Profile (Fin n) A), (∀ i ∈ group, P i = truth) →
      ¬ truth.lt (f (changeAll P group r)) (f P)
  | [], P, _ => by
    rw [show changeAll P [] r = P from funext fun i => ite_eq_right (by simp)]
    exact truth.irrefl _
  | i :: group, P, hP => by
    have ih := StrategyProof.group h r group P fun j hj => hP j (List.mem_cons_of_mem _ hj)
    by_cases hi : i ∈ group
    · rw [show changeAll P (i :: group) r = changeAll P group r from funext fun j => by
        by_cases hj : j = i
        · subst hj; simp [changeAll, hi]
        · simp [changeAll, hj]]
      exact ih
    · have e : changeAll P (i :: group) r = update (changeAll P group r) i r := funext fun j => by
        by_cases hj : j = i
        · subst hj; simp [changeAll]
        · rw [update_ne _ _ hj]; simp [changeAll, hj]
      have h1 := h (changeAll P group r) i r
      rw [show changeAll P group r i = truth by simp [changeAll, hi, hP i List.mem_cons_self], ← e] at h1
      intro hlt
      by_cases he : f (changeAll P (i :: group) r) = f (changeAll P group r)
      · rw [he] at hlt; exact ih hlt
      · exact ih (truth.trans ((truth.not_lt he).1 h1) hlt)

end StrategyProof

/-- **Gibbard-Satterthwaite theorem** for `n` voters and `m >= 3` alternatives. -/
theorem gibbard_satterthwaite {n m : Nat} (hm : 3 ≤ m) {f : Choice n (Fin m)} (h : StrategyProof f)
    (ho : Onto f) : Dictated f :=
  h.dictated ho (Order.nat m) (a := ⟨0, by omega⟩) (b := ⟨1, by omega⟩) (c := ⟨2, by omega⟩)
    (by simp) (by simp) (by simp)

/-- Every onto rule without a dictator can be manipulated at some profile. -/
theorem manipulable_of_not_dictated {n m : Nat} (hm : 3 ≤ m) {f : Choice n (Fin m)} (ho : Onto f)
    (hd : ¬ Dictated f) :
    ∃ (P : Profile (Fin n) (Fin m)) (i : Fin n) (r : Order (Fin m)), (P i).lt (f (update P i r)) (f P) := by
  apply Classical.byContradiction
  intro hn
  exact hd (gibbard_satterthwaite hm (fun P i r hlt => hn ⟨P, i, r, hlt⟩) ho)

/-! ### Two alternatives: majority works -/

/-- Number of voters who rank `a` above `b`. -/
noncomputable def support {n : Nat} {A : Type} (P : Profile (Fin n) A) (a b : A) : Nat :=
  open Classical in count fun i => decide ((P i).lt a b)

/-- Pick `a` if more than half of the voters rank it above `b`, otherwise `b`. -/
noncomputable def majorityOf {n : Nat} {A : Type} (a b : A) : Choice n A := fun P =>
  if n < 2 * support P a b then a else b

theorem majorityOf_strategyProof {n : Nat} {A : Type} (a b : A) :
    StrategyProof (majorityOf a b : Choice n A) := by
  classical
  intro P i r hlt
  have hsame : ∀ j, j ≠ i → update P i r j = P j := fun j hj => update_ne _ _ hj
  by_cases h1 : n < 2 * support P a b <;> by_cases h2 : n < 2 * support (update P i r) a b <;>
    simp only [majorityOf, h1, h2, ite_true, ite_false] at hlt
  · exact (P i).irrefl _ hlt
  · -- the voter prefers `b`, so was not counted for `a`
    refine h2 (Nat.lt_of_lt_of_le h1 (Nat.mul_le_mul_left 2 (count_mono fun j hj => ?_)))
    simp only [decide_eq_true_eq] at hj ⊢
    by_cases hji : j = i
    · subst hji; exact absurd hj ((P j).asymm hlt)
    · rwa [hsame j hji]
  · refine h1 (Nat.lt_of_lt_of_le h2 (Nat.mul_le_mul_left 2 (count_mono fun j hj => ?_)))
    simp only [decide_eq_true_eq] at hj ⊢
    by_cases hji : j = i
    · subst hji; exact hlt
    · rwa [hsame j hji] at hj
  · exact (P i).irrefl _ hlt

/-- With at least two voters, majority between `a` and `b` has no dictator. -/
theorem majorityOf_not_dictated {n : Nat} {A : Type} (hn : 2 ≤ n) (base : Order A) {a b : A}
    (hab : a ≠ b) : ¬ Dictated (majorityOf a b : Choice n A) := by
  classical
  rintro ⟨i, hi⟩
  let P : Profile (Fin n) A := fun j => if j = i then base.lift (· = a) else base.lift (· = b)
  have hPi : (P i).lt a b := by simp only [P, ite_true]; exact Order.lift_above rfl (Ne.symm hab)
  have hs : support P a b = 1 := by
    rw [← count_single i]
    refine count_congr fun j => ?_
    by_cases hj : j = i
    · subst hj; simp [hPi]
    · have : (P j).lt b a := by simp only [P, ite_eq_right hj]; exact Order.lift_above rfl hab
      simp [hj, (P j).asymm this]
  have hb : majorityOf a b P = b := by
    simp only [majorityOf, hs]; exact ite_eq_right (by omega)
  have := hi P a (by rw [hb]; exact hab)
  rw [hb] at this
  exact (P i).asymm hPi this

/-- Three alternatives are needed: on two, majority is onto, strategy-proof and has no dictator. -/
theorem two_alternatives {n : Nat} (hn : 2 ≤ n) :
    ∃ f : Choice n (Fin 2), StrategyProof f ∧ Onto f ∧ ¬ Dictated f := by
  classical
  refine ⟨majorityOf 0 1, majorityOf_strategyProof 0 1, fun a => ?_,
    majorityOf_not_dictated hn (Order.nat 2) (by decide)⟩
  by_cases ha : a = 0
  · refine ⟨fun _ => Order.nat 2, ?_⟩
    have : support (fun _ : Fin n => Order.nat 2) 0 1 = n :=
      count_eq_all fun _ => decide_eq_true (show (0 : Fin 2) < 1 by decide)
    simp only [majorityOf, this, ha]; exact ite_eq_left (by omega)
  · refine ⟨fun _ => (Order.nat 2).lift (· = 1), ?_⟩
    have : support (fun _ : Fin n => (Order.nat 2).lift (· = 1)) 0 1 = 0 :=
      count_eq_zero.2 fun _ => decide_eq_false (Order.asymm _ (Order.lift_above rfl (by decide)))
    simp only [majorityOf, this]; rw [ite_eq_right (by omega)]; omega

/-- The rule must reach three alternatives: majority between two of them is strategy-proof and has no
dictator, for any number of alternatives. -/
theorem onto_needed {n m : Nat} (hn : 2 ≤ n) (hm : 3 ≤ m) :
    ∃ f : Choice n (Fin m), StrategyProof f ∧ ¬ Onto f ∧ ¬ Dictated f := by
  refine ⟨majorityOf ⟨0, by omega⟩ ⟨1, by omega⟩, majorityOf_strategyProof _ _, fun ho => ?_,
    majorityOf_not_dictated hn (Order.nat m) (by simp)⟩
  obtain ⟨P, hP⟩ := ho ⟨2, by omega⟩
  simp only [majorityOf] at hP
  split at hP <;> simp at hP

/-- Majority as a social order on two alternatives. -/
noncomputable def majorityWelfare (n : Nat) : Welfare (Fin n) (Fin 2) := fun P =>
  if n < 2 * support P 0 1 then Order.nat 2 else (Order.nat 2).lift (· = 1)

theorem majorityWelfare_lt {n : Nat} (P : Profile (Fin n) (Fin 2)) :
    ((majorityWelfare n P).lt 0 1 ↔ n < 2 * support P 0 1) ∧
    ((majorityWelfare n P).lt 1 0 ↔ ¬ n < 2 * support P 0 1) := by
  have h1 : (Order.nat 2).lt 0 1 := show (0 : Fin 2) < 1 by decide
  have h2 : ((Order.nat 2).lift (· = 1)).lt 1 0 := Order.lift_above rfl (by decide)
  by_cases h : n < 2 * support P 0 1
  · simp only [majorityWelfare, ite_eq_left h]
    exact ⟨iff_of_true h1 h, iff_of_false (Order.asymm _ h1) (fun h' => h' h)⟩
  · simp only [majorityWelfare, ite_eq_right h]
    exact ⟨iff_of_false (Order.asymm _ h2) h, iff_of_true h2 h⟩

/-- Arrow's theorem needs three alternatives: on two, majority satisfies both conditions and has no
dictator. -/
theorem arrow_needs_three {n : Nat} (hn : 2 ≤ n) :
    ∃ F : Welfare (Fin n) (Fin 2), Pareto F ∧ Independent F ∧ ¬ Dictatorial F := by
  classical
  have two : ∀ x y : Fin 2, x = y ∨ (x = 0 ∧ y = 1) ∨ (x = 1 ∧ y = 0) := by decide
  refine ⟨majorityWelfare n, fun P a b h => ?_, fun P Q a b h => ?_, ?_⟩
  · rcases two a b with rfl | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
    · exact absurd (h ⟨0, by omega⟩) (Order.irrefl _ _)
    · refine (majorityWelfare_lt P).1.2 ?_
      have : support P 0 1 = n := count_eq_all fun i => decide_eq_true (h i)
      omega
    · refine (majorityWelfare_lt P).2.2 ?_
      have : support P 0 1 = 0 := count_eq_zero.2 fun i => decide_eq_false (Order.asymm _ (h i))
      omega
  · rcases two a b with rfl | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
    · exact iff_of_false (Order.irrefl _ _) (Order.irrefl _ _)
    · have : support P 0 1 = support Q 0 1 := count_congr fun i => by simp [h i]
      rw [(majorityWelfare_lt P).1, (majorityWelfare_lt Q).1, this]
    · have : support P 0 1 = support Q 0 1 := count_congr fun i => by
        have := h i
        rw [← (P i).not_lt (by decide), ← (Q i).not_lt (by decide)] at this
        rw [Decidable.not_iff_not.1 this]
      rw [(majorityWelfare_lt P).2, (majorityWelfare_lt Q).2, this]
  · rintro ⟨i, hi⟩
    refine majorityOf_not_dictated hn (Order.nat 2) (a := 0) (b := 1) (by decide) ⟨i, fun P x hx => ?_⟩
    rw [← hi P]
    simp only [majorityOf] at hx ⊢
    by_cases h : n < 2 * support P 0 1
    · rw [ite_eq_left h] at hx ⊢
      rw [show x = 1 by omega]; exact (majorityWelfare_lt P).1.2 h
    · rw [ite_eq_right h] at hx ⊢
      rw [show x = 0 by omega]; exact (majorityWelfare_lt P).2.2 h

/-- Unanimity is needed: a constant order is independent and has no dictator. -/
theorem arrow_needs_pareto {n m : Nat} (hm : 2 ≤ m) :
    ∃ F : Welfare (Fin n) (Fin m), Independent F ∧ ¬ Pareto F ∧ ¬ Dictatorial F := by
  have hne : (⟨1, by omega⟩ : Fin m) ≠ ⟨0, by omega⟩ := by simp
  let r := (Order.nat m).lift (· = ⟨1, by omega⟩)
  have hr : r.lt ⟨1, by omega⟩ ⟨0, by omega⟩ := Order.lift_above rfl (Ne.symm hne)
  have hs : (Order.nat m).lt ⟨0, by omega⟩ ⟨1, by omega⟩ := show (0 : Nat) < 1 by omega
  refine ⟨fun _ => r, fun _ _ _ _ _ => Iff.rfl, fun h => ?_, ?_⟩
  · exact r.asymm hr (h (fun _ => Order.nat m) _ _ fun _ => hs)
  · rintro ⟨i, hi⟩
    have : r = Order.nat m := hi fun _ => Order.nat m
    rw [this] at hr
    exact (Order.nat m).asymm hr hs

/-! ### Votes with indifference: May's theorem -/

/-- A ballot on a motion. -/
inductive Vote where
  | against | abstain | favor
  deriving DecidableEq, Repr

namespace Vote

def flip : Vote → Vote
  | against => favor
  | abstain => abstain
  | favor => against

def rank : Vote → Nat
  | against => 0
  | abstain => 1
  | favor => 2

/-- A voter with ballot `v` strictly prefers outcome `x` to outcome `y`. -/
def Prefers : Vote → Vote → Vote → Prop
  | favor, x, y => y.rank < x.rank
  | against, x, y => x.rank < y.rank
  | abstain, _, _ => False

/-- Simple majority; `abstain` stands for a tie. -/
def majority (l : List Vote) : Vote :=
  if l.count against < l.count favor then favor
  else if l.count favor < l.count against then against
  else abstain

/-- May's conditions for `n` voters: voters are treated alike, both sides are treated alike, and if the
motion does not lose, one more supporting move makes it win. -/
structure Fair (n : Nat) (f : List Vote → Vote) : Prop where
  anonymous : ∀ l l', l.length = n → l.Perm l' → f l = f l'
  neutral : ∀ l, l.length = n → f (l.map flip) = (f l).flip
  responsive : ∀ s t v w, (s ++ v :: t).length = n → v.rank < w.rank → f (s ++ v :: t) ≠ against →
    f (s ++ w :: t) = favor

theorem count_flip (l : List Vote) (v : Vote) : (l.map flip).count v = l.count v.flip := by
  induction l with
  | nil => rfl
  | cons a l ih => rw [List.map_cons, List.count_cons, List.count_cons, ih]; cases a <;> cases v <;> rfl

theorem majority_fair (n : Nat) : Fair n majority where
  anonymous l l' _ h := by simp only [majority, h.count_eq]
  neutral l _ := by
    simp only [majority, count_flip, flip]
    by_cases h1 : l.count favor < l.count against <;> by_cases h2 : l.count against < l.count favor <;>
      simp [h1, h2] <;> omega
  responsive s t v w _ hvw h := by
    simp only [majority, List.count_append, List.count_cons] at h ⊢
    revert h
    cases v <;> cases w <;> simp [rank] at hvw ⊢ <;> split <;> simp <;> omega

/-- **May's theorem**: simple majority is the only rule with these properties. -/
theorem may {n : Nat} {f : List Vote → Vote} (hf : Fair n f) :
    ∀ l, l.length = n → f l = majority l := by
  -- as many votes in favor as against
  have tie : ∀ l, l.length = n → l.count favor = l.count against → f l = abstain := by
    intro l hl h
    have hp : l.Perm (l.map flip) := List.perm_iff_count.2 fun v => by
      rw [count_flip]; cases v <;> simp [flip, h]
    have h1 := hf.anonymous l _ hl hp
    rw [hf.neutral l hl] at h1
    revert h1
    cases f l <;> simp [flip]
  -- a surplus of `d + 1` in favor
  have win : ∀ d l, l.length = n → l.count favor = l.count against + d + 1 → f l = favor := by
    intro d
    induction d with
    | zero =>
      intro l hl h
      have hmem : favor ∈ l := List.count_pos_iff.1 (by omega)
      have hp := List.perm_cons_erase hmem
      have hlen := hp.length_eq
      rw [hf.anonymous l _ hl hp]
      refine hf.responsive [] _ abstain favor (by simp at hlen ⊢; omega) (by decide) ?_
      rw [List.nil_append, tie _ (by simp at hlen ⊢; omega)]
      · decide
      · have h1 := hp.count_eq favor
        have h2 := hp.count_eq against
        simp at h1 h2 ⊢
        omega
    | succ d ih =>
      intro l hl h
      have hmem : favor ∈ l := List.count_pos_iff.1 (by omega)
      have hp := List.perm_cons_erase hmem
      have hlen := hp.length_eq
      rw [hf.anonymous l _ hl hp]
      refine hf.responsive [] _ abstain favor (by simp at hlen ⊢; omega) (by decide) ?_
      rw [List.nil_append, ih _ (by simp at hlen ⊢; omega)]
      · decide
      · have h1 := hp.count_eq favor
        have h2 := hp.count_eq against
        simp at h1 h2 ⊢
        omega
  intro l hl
  simp only [majority]
  by_cases h1 : l.count against < l.count favor
  · rw [ite_eq_left h1]
    exact win (l.count favor - l.count against - 1) l hl (by omega)
  · rw [ite_eq_right h1]
    by_cases h2 : l.count favor < l.count against
    · rw [ite_eq_left h2]
      have h3 := win (l.count against - l.count favor - 1) (l.map flip) (by simpa using hl)
        (by rw [count_flip, count_flip]; simp only [flip]; omega)
      rw [hf.neutral l hl] at h3
      revert h3
      cases f l <;> simp [flip]
    · rw [ite_eq_right h2]
      exact tie l hl (by omega)

theorem may_iff (n : Nat) (f : List Vote → Vote) : Fair n f ↔ ∀ l, l.length = n → f l = majority l := by
  refine ⟨may, fun h => ?_⟩
  have hm := majority_fair n
  constructor
  · intro l l' hl hp
    rw [h l hl, h l' (by rw [← hp.length_eq, hl]), hm.anonymous l l' hl hp]
  · intro l hl
    rw [h l hl, h _ (by simpa using hl), hm.neutral l hl]
  · intro s t v w hl hvw hne
    rw [h _ hl] at hne
    rw [h _ (by simpa using hl), hm.responsive s t v w hl hvw hne]

/-- Majority with abstentions and ties: no voter gains by a different ballot. -/
theorem majority_strategyProof (s t : List Vote) (v w : Vote) :
    ¬ Prefers v (majority (s ++ w :: t)) (majority (s ++ v :: t)) := by
  simp only [majority, List.count_append, List.count_cons]
  cases v <;> cases w <;> simp [Prefers] <;> (repeat' split) <;> simp [rank] <;> omega

end Vote

end MechanismConsensus
