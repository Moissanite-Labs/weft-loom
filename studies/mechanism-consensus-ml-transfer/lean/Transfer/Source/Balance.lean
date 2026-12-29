import Transfer.Source.Groves
/-
Balanced budgets on small explicit domains: bilateral trade, and impossibility proofs as weighted sums of
incentive constraints.
-/
namespace MechanismConsensus

/-! ### Bilateral trade -/

/-- A buyer and a seller, each with two possible private values. Entries are indexed by "the buyer's value is
the high one" and "the seller's cost is the high one". -/
structure Trade where
  deal : Bool → Bool → Bool
  pays : Bool → Bool → Rat
  gets : Bool → Bool → Rat

namespace Trade

/-- The conditions on a trading mechanism with buyer values `value` and seller costs `cost`. -/
structure Sound (value cost : Bool → Rat) (M : Trade) : Prop where
  efficient : ∀ v c, M.deal v c = true ↔ cost c < value v
  buyer : ∀ v c v', (if M.deal v' c then value v else 0) - M.pays v' c ≤
    (if M.deal v c then value v else 0) - M.pays v c
  seller : ∀ v c c', M.gets v c' - (if M.deal v c' then cost c else 0) ≤
    M.gets v c - (if M.deal v c then cost c else 0)
  buyerIn : ∀ v c, 0 ≤ (if M.deal v c then value v else 0) - M.pays v c
  sellerIn : ∀ v c, 0 ≤ M.gets v c - (if M.deal v c then cost c else 0)

variable {value cost : Bool → Rat}

/-- **Trade needs a subsidy**: with `cost low < value low < cost high < value high`, an efficient and
truthful mechanism that nobody leaves has a deficit of at least `cost high - value low`. -/
theorem deficit (h1 : cost false < value false) (h2 : value false < cost true)
    (h3 : cost true < value true) {M : Trade} (h : M.Sound value cost) :
    cost true - value false ≤ M.gets true false - M.pays true false := by
  have d1 : M.deal false false = true := (h.efficient _ _).2 h1
  have d2 : M.deal true true = true := (h.efficient _ _).2 h3
  have d3 : M.deal true false = true := (h.efficient _ _).2 (by grind)
  have a := h.buyer true false false
  have b := h.buyerIn false false
  have c := h.seller true false true
  have d := h.sellerIn true true
  simp only [d1, d2, d3, ite_true] at a b c d
  grind

/-- So no such mechanism is balanced. -/
theorem not_balanced (h1 : cost false < value false) (h2 : value false < cost true)
    (h3 : cost true < value true) {M : Trade} (h : M.Sound value cost) :
    ¬ ∀ v c, M.pays v c = M.gets v c := by
  intro hb
  have := deficit h1 h2 h3 h
  rw [hb] at this; grind

/-- The bound is sharp: some mechanism has exactly this deficit, and only when both sides are eager. -/
theorem deficit_attained (h1 : cost false < value false) (h2 : value false < cost true)
    (h3 : cost true < value true) : ∃ M : Trade, M.Sound value cost ∧
      M.gets true false - M.pays true false = cost true - value false ∧
      ∀ v c, ¬ (v = true ∧ c = false) → M.pays v c = M.gets v c := by
  refine ⟨{ deal := fun v c => v || !c
            pays := fun v c => if v then (if c then cost true else value false)
              else if c then 0 else value false
            gets := fun v c => if v then cost true else if c then 0 else value false }, ?_, ?_, ?_⟩
  · constructor
    · intro v c; cases v <;> cases c <;> simp <;> grind
    · intro v c v'; cases v <;> cases c <;> cases v' <;> simp <;> grind
    · intro v c c'; cases v <;> cases c <;> cases c' <;> simp <;> grind
    · intro v c; cases v <;> cases c <;> simp <;> grind
    · intro v c; cases v <;> cases c <;> simp <;> grind
  · simp
  · intro v c hvc; cases v <;> cases c <;> simp at hvc ⊢

/-- If every value is above every cost, a posted price between them balances the budget. -/
theorem posted_price {p : Rat} (hc : ∀ c, cost c < p) (hv : ∀ v, p < value v) :
    ∃ M : Trade, M.Sound value cost ∧ ∀ v c, M.pays v c = M.gets v c := by
  refine ⟨⟨fun _ _ => true, fun _ _ => p, fun _ _ => p⟩, ⟨?_, ?_, ?_, ?_, ?_⟩, fun _ _ => rfl⟩
  · intro v c; have := hc c; have := hv v; simp; grind
  · intro v c v'; exact Rat.le_refl
  · intro v c c'; exact Rat.le_refl
  · intro v c; have := hv v; simp; grind
  · intro v c; have := hc c; simp; grind

end Trade

/-! ### Impossibility by adding up constraints -/

/-- Two agents with finitely many possible value functions, and an outcome for every pair of them. -/
structure Domain (p q k : Nat) where
  first : Fin p → Value k
  second : Fin q → Value k
  pick : Fin p → Fin q → Fin k

namespace Domain
variable {p q k : Nat} (D : Domain p q k)

/-- The outcome is the only best one for every pair of types. -/
def Strict : Prop := ∀ x y z, z ≠ D.pick x y →
  D.first x z + D.second y z < D.first x (D.pick x y) + D.second y (D.pick x y)

/-- `t x y` is what the first agent pays to the second one, and truth is dominant for both. -/
structure Honest (t : Fin p → Fin q → Rat) : Prop where
  first : ∀ x x' y, D.first x (D.pick x' y) - t x' y ≤ D.first x (D.pick x y) - t x y
  second : ∀ x y y', D.second y (D.pick x y') + t x y' ≤ D.second y (D.pick x y) + t x y

/-- Moreover nobody is worse off than without the mechanism. -/
structure Works (t : Fin p → Fin q → Rat) : Prop extends D.Honest t where
  firstIn : ∀ x y, 0 ≤ D.first x (D.pick x y) - t x y
  secondIn : ∀ x y, 0 ≤ D.second y (D.pick x y) + t x y

/-- One of the conditions in `Works`. -/
inductive Step (p q : Nat) where
  | first (x x' : Fin p) (y : Fin q)
  | second (x : Fin p) (y y' : Fin q)
  | firstIn (x : Fin p) (y : Fin q)
  | secondIn (x : Fin p) (y : Fin q)
  deriving DecidableEq, Repr

/-- The condition says that somebody is not worse off. The others say that truth is dominant. -/
def Step.joins : Step p q → Bool
  | .first .. | .second .. => false
  | .firstIn .. | .secondIn .. => true

/-- The part of a condition that does not involve transfers. -/
def constant : Step p q → Rat
  | .first x x' y => D.first x (D.pick x y) - D.first x (D.pick x' y)
  | .second x y y' => D.second y (D.pick x y) - D.second y (D.pick x y')
  | .firstIn x y => D.first x (D.pick x y)
  | .secondIn x y => D.second y (D.pick x y)

/-- 1 at one pair of types and 0 elsewhere. -/
def unit (x : Fin p) (y : Fin q) (a : Fin p) (b : Fin q) : Rat := if a = x then if b = y then 1 else 0 else 0

/-- How often each transfer occurs in a condition. -/
def coefficient : Step p q → Fin p → Fin q → Rat
  | .first x x' y, a, b => unit x' y a b - unit x y a b
  | .second x y y', a, b => unit x y a b - unit x y' a b
  | .firstIn x y, a, b => 0 - unit x y a b
  | .secondIn x y, a, b => unit x y a b

/-- Sum over all pairs of types. -/
def pair (c t : Fin p → Fin q → Rat) : Rat := sum fun a => sum fun b => t a b * c a b

theorem pair_unit (t : Fin p → Fin q → Rat) (x : Fin p) (y : Fin q) : pair (unit x y) t = t x y := by
  rw [pair, sum_congr (g := fun a => if a = x then t x y else 0), sum_ite_eq]
  intro a
  by_cases ha : a = x
  · subst ha
    rw [sum_congr (g := fun b => if b = y then t a y else 0), sum_ite_eq]
    · simp
    · intro b; by_cases hb : b = y <;> simp [unit, hb]
  · rw [sum_congr (g := fun _ => 0), sum_zero]
    · simp [ha]
    · intro b; simp [unit, ha]

theorem pair_sub (c c' t : Fin p → Fin q → Rat) :
    pair (fun a b => c a b - c' a b) t = pair c t - pair c' t := by
  simp only [pair, ← sum_sub]
  refine sum_congr fun a => sum_congr fun b => ?_
  grind

theorem pair_add (c c' t : Fin p → Fin q → Rat) :
    pair (fun a b => c a b + c' a b) t = pair c t + pair c' t := by
  simp only [pair, Rat.mul_add, sum_add]

theorem pair_scale (w : Rat) (c t : Fin p → Fin q → Rat) :
    pair (fun a b => w * c a b) t = w * pair c t := by
  simp only [pair, ← sum_mul]
  refine sum_congr fun a => sum_congr fun b => ?_
  grind

theorem pair_zero (t : Fin p → Fin q → Rat) : pair (fun _ _ => 0) t = 0 := by
  rw [pair, sum_congr (g := fun _ => 0), sum_zero]
  intro a
  rw [sum_congr (g := fun _ => 0), sum_zero]
  intro b; grind

theorem step_holds {t : Fin p → Fin q → Rat} (h : D.Honest t) (s : Step p q) (hj : s.joins = true → D.Works t) :
    0 ≤ D.constant s + pair (coefficient s) t := by
  cases s with
  | first x x' y =>
    have := h.first x x' y
    rw [show pair (coefficient (.first x x' y)) t = t x' y - t x y from by
      rw [← pair_unit t x' y, ← pair_unit t x y, ← pair_sub]; rfl]
    simp only [constant]; grind
  | second x y y' =>
    have := h.second x y y'
    rw [show pair (coefficient (.second x y y')) t = t x y - t x y' from by
      rw [← pair_unit t x y, ← pair_unit t x y', ← pair_sub]; rfl]
    simp only [constant]; grind
  | firstIn x y =>
    have := (hj rfl).firstIn x y
    rw [show pair (coefficient (.firstIn x y)) t = 0 - t x y from by
      rw [← pair_unit t x y, ← pair_zero t, ← pair_sub]; rfl]
    simp only [constant]; grind
  | secondIn x y =>
    have := (hj rfl).secondIn x y
    rw [show pair (coefficient (.secondIn x y)) t = t x y from pair_unit t x y]
    simp only [constant]; grind

/-- Weighted sum of the constant parts. -/
def constantSum (l : List (Rat × Step p q)) : Rat := (l.map fun s => s.1 * D.constant s.2).sum

/-- Weighted sum of the coefficients of one transfer. -/
def coefficientSum (l : List (Rat × Step p q)) (a : Fin p) (b : Fin q) : Rat :=
  (l.map fun s => s.1 * coefficient s.2 a b).sum

theorem sum_holds {t : Fin p → Fin q → Rat} (h : D.Honest t) (l : List (Rat × Step p q))
    (hj : ∀ s ∈ l, s.2.joins = true → D.Works t) (hw : ∀ s ∈ l, 0 ≤ s.1) : 0 ≤ D.constantSum l + pair (coefficientSum l) t := by
  induction l with
  | nil =>
    rw [show pair (coefficientSum ([] : List (Rat × Step p q))) t = 0 from pair_zero t]
    simp only [constantSum, List.map_nil, List.sum_nil]; grind
  | cons s l ih =>
    have h1 := ih (fun s hs => hj s (List.mem_cons_of_mem _ hs)) fun s hs => hw s (List.mem_cons_of_mem _ hs)
    have h2 := Rat.mul_nonneg (hw s List.mem_cons_self) (D.step_holds h s.2 (hj s List.mem_cons_self))
    have h3 : pair (coefficientSum (s :: l)) t = s.1 * pair (coefficient s.2) t + pair (coefficientSum l) t := by
      rw [← pair_scale, ← pair_add]
      rfl
    rw [h3]
    simp only [constantSum, List.map_cons, List.sum_cons] at h1 ⊢
    grind

theorem no_transfer {t : Fin p → Fin q → Rat} (h : D.Honest t) (l : List (Rat × Step p q))
    (hj : ∀ s ∈ l, s.2.joins = true → D.Works t) (hw : ∀ s ∈ l, 0 ≤ s.1)
    (hc : ∀ a b, coefficientSum l a b = 0) (hneg : D.constantSum l < 0) : False := by
  have h := D.sum_holds h l hj hw
  rw [show coefficientSum l = fun _ _ => (0 : Rat) from funext fun a => funext fun b => hc a b,
    pair_zero] at h
  grind

theorem Strict.pick_eq {D : Domain p q k} (hs : D.Strict) {pick : Fin p → Fin q → Fin k}
    (he : ∀ x y z, D.first x z + D.second y z ≤ D.first x (pick x y) + D.second y (pick x y)) :
    pick = D.pick := by
  funext x y
  apply Classical.byContradiction
  intro hne
  have h1 := hs x y _ hne
  have h2 := he x y (D.pick x y)
  grind

/-- **Impossibility certificate**: if a sum of conditions with weights that are not negative cancels every
transfer and leaves a negative constant, no efficient mechanism on the domain has balanced transfers that
satisfy the conditions. -/
theorem no_efficient_transfer (hs : D.Strict) (l : List (Rat × Step p q)) (hw : ∀ s ∈ l, 0 ≤ s.1)
    (hc : ∀ a b, coefficientSum l a b = 0) (hneg : D.constantSum l < 0) (pick : Fin p → Fin q → Fin k)
    (he : ∀ x y z, D.first x z + D.second y z ≤ D.first x (pick x y) + D.second y (pick x y)) :
    ¬ ∃ t, Works ⟨D.first, D.second, pick⟩ t := by
  rw [hs.pick_eq he]
  rintro ⟨t, ht⟩
  exact D.no_transfer ht.toHonest l (fun _ _ _ => ht) hw hc hneg

/-- If the sum does not use that agents take part voluntarily, truthfulness alone is impossible. -/
theorem no_efficient_honest_transfer (hs : D.Strict) (l : List (Rat × Step p q)) (hw : ∀ s ∈ l, 0 ≤ s.1)
    (hc : ∀ a b, coefficientSum l a b = 0) (hneg : D.constantSum l < 0) (hj : ∀ s ∈ l, s.2.joins = false)
    (pick : Fin p → Fin q → Fin k)
    (he : ∀ x y z, D.first x z + D.second y z ≤ D.first x (pick x y) + D.second y (pick x y)) :
    ¬ ∃ t, Honest ⟨D.first, D.second, pick⟩ t := by
  rw [hs.pick_eq he]
  rintro ⟨t, ht⟩
  exact D.no_transfer ht l (fun s h1 h2 => absurd h2 (by simp [hj s h1])) hw hc hneg

end Domain

end MechanismConsensus
