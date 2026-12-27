import Init

/- All gains use common integer units. A charge is indexed by mode and channel. -/
namespace Gain

def total : Nat → (Nat → Nat) → Nat
  | 0, _ => 0
  | n+1, f => total n f + f n

theorem mono (n : Nat) (f g : Nat → Nat) (h : ∀ i, i < n → f i ≤ g i) :
    total n f ≤ total n g := by
  induction n with
  | zero => exact Nat.le_refl _
  | succ n ih =>
    exact Nat.add_le_add (ih (fun i hi => h i (Nat.lt_succ_of_lt hi)))
      (h n (Nat.lt_succ_self n))

theorem constant (n t : Nat) : total n (fun _ => t) = n*t := by
  induction n with
  | zero => exact (Nat.zero_mul t).symm
  | succ n ih => exact (congrArg (· + t) ih).trans (Nat.succ_mul n t).symm

theorem add (n : Nat) (f g : Nat → Nat) :
    total n (fun i => f i + g i) = total n f + total n g := by
  induction n with
  | zero => rfl
  | succ n ih =>
    exact (congrArg (· + (f n + g n)) ih).trans (Nat.add_add_add_comm _ _ _ _)

theorem transpose (d w : Nat) (a : Nat → Nat → Nat) :
    total d (fun i => total w (a i)) = total w (fun j => total d (fun i => a i j)) := by
  induction d with
  | zero => exact ((constant w 0).trans (Nat.mul_zero w)).symm
  | succ d ih =>
    exact (congrArg (· + total w (a d)) ih).trans
      (add w (fun j => total d (fun i => a i j)) (a d)).symm

theorem weightedCut (d w t : Nat) (a : Nat → Nat → Nat) (g : Nat → Nat)
    (floor : ∀ i, i < d → t ≤ total w (a i))
    (cap : ∀ j, j < w → total d (fun i => a i j) ≤ g j) :
    d*t ≤ total w g := by
  calc
    d*t = total d (fun _ => t) := (constant d t).symm
    _ ≤ total d (fun i => total w (a i)) := mono d _ _ floor
    _ = total w (fun j => total d (fun i => a i j)) := transpose d w a
    _ ≤ total w g := mono w _ _ cap

theorem uniformCut (d w t g : Nat) (a : Nat → Nat → Nat)
    (floor : ∀ i, i < d → t ≤ total w (a i))
    (cap : ∀ j, j < w → total d (fun i => a i j) ≤ g) :
    d*t ≤ w*g := by
  rw [← constant w g]
  exact weightedCut d w t a (fun _ => g) floor cap

theorem widthFloor (d w t g k : Nat) (a : Nat → Nat → Nat)
    (floor : ∀ i, i < d → t ≤ total w (a i))
    (cap : ∀ j, j < w → total d (fun i => a i j) ≤ g)
    (shortfall : k*g < d*t) : k < w := by
  apply Nat.lt_of_not_ge
  intro small
  exact Nat.not_le_of_lt shortfall
    (Nat.le_trans (uniformCut d w t g a floor cap) (Nat.mul_le_mul_right g small))

theorem fiveNeedsEight (w : Nat) (a : Nat → Nat → Nat)
    (floor : ∀ i, i < 5 → 8 ≤ total w (a i))
    (cap : ∀ j, j < w → total 5 (fun i => a i j) ≤ 5) : 8 ≤ w :=
  widthFloor 5 w 8 5 7 a floor cap (by decide)

theorem tenNeedsSixteen (w : Nat) (a : Nat → Nat → Nat)
    (floor : ∀ i, i < 10 → 8 ≤ total w (a i))
    (cap : ∀ j, j < w → total 10 (fun i => a i j) ≤ 5) : 16 ≤ w :=
  widthFloor 10 w 8 5 15 a floor cap (by decide)

theorem pruned (d : Nat) (a : Nat → Nat → Nat)
    (floor : ∀ i, i < d → 8 ≤ total 8 (a i))
    (cap : ∀ j, j < 8 → total d (fun i => a i j) ≤ if j < 4 then 8 else 1) :
    d < 5 := by
  have h : d*8 ≤ 36 := weightedCut d 8 8 a (fun j => if j < 4 then 8 else 1) floor cap
  apply Nat.lt_of_not_ge
  intro five
  exact Nat.not_le_of_lt (show 36 < 5*8 by decide)
    (Nat.le_trans (Nat.mul_le_mul_right 8 five) h)

theorem pairedProducts (x y : Nat) : x*y+y*x ≤ x*x+y*y := by
  induction x generalizing y with
  | zero =>
    rw [Nat.zero_mul, Nat.mul_zero]
    exact Nat.zero_le _
  | succ x ih =>
    cases y with
    | zero =>
      rw [Nat.mul_zero, Nat.zero_mul]
      exact Nat.zero_le _
    | succ y =>
      have expand (a b : Nat) :
          (a+1)*(b+1) = a*b+(a+b+1) := by
        rw [Nat.succ_mul, Nat.mul_succ, Nat.add_assoc, Nat.add_assoc a b 1]
      rw [expand, expand y x, expand x x, expand y y,
          Nat.add_add_add_comm, Nat.add_add_add_comm (x*x)]
      apply Nat.add_le_add (ih y)
      rw [Nat.add_add_add_comm (x+y) 1, Nat.add_add_add_comm (x+x) 1,
          Nat.add_comm y x, Nat.add_add_add_comm x y]
      exact Nat.le_refl _

/- Absolute projections p and q of the two factors onto paired directions.
   The squared energy budget is in twice the product units. -/
theorem factorCut (d w t : Nat) (p q : Nat → Nat → Nat) (g : Nat → Nat)
    (floor : ∀ i, i < d → t ≤ total w (fun j => p i j * q i j + q i j * p i j))
    (cap : ∀ j, j < w →
       total d (fun i => p i j * p i j + q i j * q i j) ≤ g j) :
    d*t ≤ total w g := by
  apply weightedCut d w t (fun i j => p i j * q i j + q i j * p i j) g floor
  intro j hj
  exact Nat.le_trans (mono d _ _ (fun i _ => pairedProducts (p i j) (q i j))) (cap j hj)

end Gain

/- Rows may come from any decidable linear span. We use only the generator,
   substitution and single row exchange laws. No dimension laws are assumed. -/
namespace Rows
variable {W : Type}

theorem member {a b : W} {l : List W} : a ∈ b :: l ↔ a = b ∨ a ∈ l := by
  constructor
  · intro h
    cases h with
    | head => exact .inl rfl
    | tail _ m => exact .inr m
  · intro h
    cases h with
    | inl eq => subst a; exact List.mem_cons_self
    | inr m => exact List.mem_cons_of_mem b m

theorem join {a : W} {l r : List W} : a ∈ l ++ r ↔ a ∈ l ∨ a ∈ r := by
  induction l with
  | nil =>
    constructor
    · exact fun h => .inr h
    · exact fun h => h.elim (fun m => False.elim (List.not_mem_nil m)) id
  | cons x xs ih =>
    constructor
    · intro h
      cases member.mp h with
      | inl eq => exact .inl (member.mpr (.inl eq))
      | inr m =>
        cases ih.mp m with
        | inl z => exact .inl (List.mem_cons_of_mem x z)
        | inr z => exact .inr z
    · intro h
      cases h with
      | inr z => exact List.mem_cons_of_mem x (ih.mpr (.inr z))
      | inl m =>
        cases member.mp m with
        | inl eq => exact member.mpr (.inl eq)
        | inr z => exact List.mem_cons_of_mem x (ih.mpr (.inl z))

theorem assoc (l r s : List W) : l ++ r ++ s = l ++ (r ++ s) := by
  induction l with
  | nil => rfl
  | cons x _ ih => exact congrArg (List.cons x) ih

theorem empty (l : List W) : l ++ [] = l := by
  induction l with
  | nil => rfl
  | cons x _ ih => exact congrArg (List.cons x) ih

theorem len (l r : List W) : (l ++ r).length = l.length + r.length := by
  induction l with
  | nil => exact (Nat.zero_add _).symm
  | cons _ l ih => exact (congrArg Nat.succ ih).trans (Nat.succ_add l.length r.length).symm

theorem inTask {y : W} {ts : List (List W)} (h : y ∈ ts.flatten) :
    ∃ t, t ∈ ts ∧ y ∈ t := by
  induction ts with
  | nil => exact False.elim (List.not_mem_nil h)
  | cons t ts ih =>
    cases join.mp h with
    | inl m => exact ⟨t, List.mem_cons_self, m⟩
    | inr m =>
      obtain ⟨a, ha, ya⟩ := ih m
      exact ⟨a, List.mem_cons_of_mem t ha, ya⟩

def back : List W → List W
  | [] => []
  | x :: xs => back xs ++ [x]

theorem inBack {a : W} {l : List W} : a ∈ back l ↔ a ∈ l := by
  induction l with
  | nil => exact Iff.rfl
  | cons x xs ih =>
    constructor
    · intro h
      cases join.mp h with
      | inl m => exact List.mem_cons_of_mem x (ih.mp m)
      | inr m =>
        cases member.mp m with
        | inl eq => exact member.mpr (.inl eq)
        | inr z => exact False.elim (List.not_mem_nil z)
    · intro h
      cases member.mp h with
      | inl eq => exact join.mpr (.inr (member.mpr (.inl eq)))
      | inr m => exact join.mpr (.inl (ih.mpr m))

theorem cancel (a b : Nat) : a+b-a = b := by
  induction a with
  | zero => rw [Nat.zero_add]; rfl
  | succ a ih =>
    rw [Nat.succ_add]
    exact (Nat.succ_sub_succ_eq_sub (a+b) a).trans ih

def memberTest (x : Nat) : (s : List Nat) → Decidable (x ∈ s)
  | [] => isFalse List.not_mem_nil
  | y :: ys =>
    if eq : x = y then isTrue (member.mpr (.inl eq))
    else match memberTest x ys with
      | isTrue h => isTrue (List.mem_cons_of_mem y h)
      | isFalse h => isFalse (fun z => (member.mp z).elim eq h)

structure Space (V : Type) where
  span : List V → V → Prop
  test : ∀ s x, Decidable (span s x)
  gen : ∀ {s x}, x ∈ s → span s x
  subst : ∀ {s t}, (∀ y, y ∈ s → span t y) → ∀ {x}, span s x → span t x
  exchange : ∀ {s x y}, span (y :: s) x → ¬ span s x → span (x :: s) y

variable {V : Type} (R : Space V)
local instance (s : List V) (x : V) : Decidable (R.span s x) := R.test s x

def inc (s : List V) (x : V) : Nat := if R.span s x then 0 else 1

def scan (s : List V) : List V → Nat
  | [] => 0
  | x :: xs => inc R s x + scan (x :: s) xs

def rank (s : List V) := scan R [] s

theorem extend {s t : List V} (sub : ∀ x, x ∈ s → x ∈ t) {x : V}
    (h : R.span s x) : R.span t x :=
  R.subst (fun y hy => R.gen (sub y hy)) h

theorem oneRow {s t : List V} (sub : ∀ x, x ∈ s → x ∈ t) (x : V) :
    inc R t x ≤ inc R s x := by
  unfold inc
  by_cases h : R.span s x
  · rw [ite_eq_left h, ite_eq_left (extend R sub h)]
    exact Nat.le_refl _
  · rw [ite_eq_right h]
    split
    · exact Nat.zero_le _
    · exact Nat.le_refl _

theorem block {s t : List V} (sub : ∀ x, x ∈ s → x ∈ t) (e : List V) :
    scan R t e ≤ scan R s e := by
  induction e generalizing s t with
  | nil => exact Nat.le_refl _
  | cons x xs ih =>
    apply Nat.add_le_add (oneRow R sub x)
    apply ih
    intro y hy
    cases member.mp hy with
    | inl a => exact member.mpr (.inl a)
    | inr b => exact List.mem_cons_of_mem x (sub y b)

theorem stack (s a e : List V) :
    scan R s (a ++ e) = scan R s a + scan R ((back a) ++ s) e := by
  induction a generalizing s with
  | nil => exact (Nat.zero_add _).symm
  | cons x xs ih =>
    rw [List.cons_append, scan, ih, scan, back, assoc,
      Nat.add_assoc]
    rfl

theorem marginal (s e : List V) :
    rank R (s ++ e) - rank R s = scan R (back s) e := by
  unfold rank
  rw [stack, empty, cancel]

theorem submodularity (s t e : List V) (sub : ∀ x, x ∈ s → x ∈ t) :
    rank R (t ++ e) - rank R t ≤ rank R (s ++ e) - rank R s := by
  rw [marginal, marginal]
  exact block R (fun x h => inBack.mpr (sub x (inBack.mp h))) e

/- A fresh row consumes one of the remaining generators. -/
theorem replace (s l : List V) (x : V) (fresh : ¬ R.span s x)
    (covered : R.span (l ++ s) x) :
    ∃ u : List V, l.length = u.length + 1 ∧
      ∀ y, y ∈ l ++ s → R.span (u ++ (x :: s)) y := by
  induction l with
  | nil => exact False.elim (fresh covered)
  | cons z zs ih =>
    by_cases h : R.span (zs ++ s) x
    · obtain ⟨u, hu, move⟩ := ih h
      refine ⟨z :: u, congrArg Nat.succ hu, ?_⟩
      intro y hy
      cases member.mp hy with
      | inl eq => exact R.gen (member.mpr (.inl eq))
      | inr m => exact extend R (fun _ a => List.mem_cons_of_mem z a) (move y m)
    · have sub : ∀ y, y ∈ x :: (zs ++ s) → y ∈ zs ++ (x :: s) := by
        intro y hy
        cases member.mp hy with
        | inl eq => exact join.mpr (.inr (member.mpr (.inl eq)))
        | inr m =>
          cases join.mp m with
          | inl a => exact join.mpr (.inl a)
          | inr a => exact join.mpr (.inr (List.mem_cons_of_mem x a))
      refine ⟨zs, rfl, ?_⟩
      intro y hy
      cases member.mp hy with
      | inl eq =>
        subst y
        exact extend R sub (R.exchange covered h)
      | inr m => exact R.gen (sub y (List.mem_cons_of_mem x m))

theorem reserve (s l a : List V) (cover : ∀ y, y ∈ a → R.span (l ++ s) y) :
    scan R s a ≤ l.length := by
  induction a generalizing s l with
  | nil => exact Nat.zero_le _
  | cons x xs ih =>
    rw [scan, inc]
    by_cases h : R.span s x
    · rw [ite_eq_left h, Nat.zero_add]
      apply ih
      intro y hy
      apply extend R _ (cover y (List.mem_cons_of_mem x hy))
      intro z hz
      cases join.mp hz with
      | inl m => exact join.mpr (.inl m)
      | inr m => exact join.mpr (.inr (List.mem_cons_of_mem x m))
    · obtain ⟨u, hu, move⟩ := replace R s l x h (cover x List.mem_cons_self)
      rw [ite_eq_right h, hu, Nat.add_comm]
      exact Nat.succ_le_succ (ih (x :: s) u (fun y hy =>
        R.subst move (cover y (List.mem_cons_of_mem x hy))))

theorem encoder (a l : List V) (cover : ∀ y, y ∈ a → R.span l y) :
    rank R a ≤ l.length := by
  apply reserve R [] l a
  rw [empty]
  exact cover

theorem staticWidth (tasks : List (List V)) (l : List V)
    (fixed : ∀ a, a ∈ tasks → ∀ y, y ∈ a → R.span l y) :
    rank R tasks.flatten ≤ l.length := by
  apply encoder
  intro y hy
  obtain ⟨a, ha, ya⟩ := inTask hy
  exact fixed a ha y ya

theorem switchedWidth (tasks : List (List V)) (w : Nat)
    (switch : ∀ a, a ∈ tasks → ∃ l : List V, l.length ≤ w ∧ ∀ y, y ∈ a → R.span l y) :
    ∀ a, a ∈ tasks → rank R a ≤ w := by
  intro a ha
  obtain ⟨l, hl, cov⟩ := switch a ha
  exact Nat.le_trans (encoder R a l cov) hl
end Rows

namespace Rows
variable {V : Type} (R : Space V)
local instance (s : List V) (x : V) : Decidable (R.span s x) := R.test s x

theorem generators (s a : List V) :
    ∃ u : List V, u.length = scan R s a ∧ ∀ y, y ∈ a → R.span (u ++ s) y := by
  induction a generalizing s with
  | nil => exact ⟨[], rfl, fun _ h => False.elim (List.not_mem_nil h)⟩
  | cons x xs ih =>
    obtain ⟨u, hu, h⟩ := ih (x :: s)
    rw [scan, inc]
    by_cases hx : R.span s x
    · rw [ite_eq_left hx, Nat.zero_add]
      have move : ∀ z, z ∈ u ++ (x :: s) → R.span (u ++ s) z := by
        intro z hz
        cases join.mp hz with
        | inl m => exact R.gen (join.mpr (.inl m))
        | inr m =>
          cases member.mp m with
          | inl eq =>
            subst z
            exact extend R (fun _ t => join.mpr (.inr t)) hx
          | inr b => exact R.gen (join.mpr (.inr b))
      refine ⟨u, hu, ?_⟩
      intro y hy
      cases member.mp hy with
      | inl eq => exact move y (join.mpr (.inr (member.mpr (.inl eq))))
      | inr m => exact R.subst move (h y m)
    · rw [ite_eq_right hx, Nat.add_comm]
      refine ⟨u ++ [x], ?_, ?_⟩
      · rw [len, hu]
        rfl
      · rw [assoc]
        intro y hy
        cases member.mp hy with
        | inl eq => exact R.gen (join.mpr (.inr (member.mpr (.inl eq))))
        | inr m => exact h y m

theorem rankIsMinimum (a : List V) :
    (∃ l : List V, l.length = rank R a ∧ ∀ x, x ∈ a → R.span l x) ∧
    (∀ l : List V, (∀ x, x ∈ a → R.span l x) → rank R a ≤ l.length) := by
  obtain ⟨u, hu, gen⟩ := generators R [] a
  rw [empty] at gen
  exact ⟨⟨u, hu, gen⟩, encoder R a⟩

def coordinates : Space Nat where
  span s x := x ∈ s
  test s x := memberTest x s
  gen h := h
  subst sub := fun {_} h => sub _ h
  exchange h fresh := by
    cases member.mp h with
    | inl eq => exact member.mpr (.inl eq.symm)
    | inr m => exact False.elim (fresh m)

def first := [0,1,2,3,4]
def second := [5,6,7,8,9]

theorem switchGap :
    rank coordinates [first, second].flatten = 10 ∧
    rank coordinates first = 5 ∧ rank coordinates second = 5 := by decide

end Rows

namespace Interaction

/- Three shears unrolled on the first unit vector. The last operation
   rectifies either the positive or the negative incoming value. -/
def response (positive a b c : Bool) : Int :=
  let x : Int := if a then 1 else 0
  let y : Int := if b then x else 0
  let z : Int := if positive then y else -y
  if c then max 0 z else 0

def contrast (f : Bool → Bool → Bool → Int) : Int :=
  f true true true - f true true false - f true false true - f false true true +
  f true false false + f false true false + f false false true - f false false false

theorem separation :
    (∀ a b c : Bool, (a && b && c) = false →
      response true a b c = response false a b c) ∧
    contrast (response true) = 1 ∧ contrast (response false) = 0 := by decide

def sensor (dead lane : Nat) (bit : Bool) : Option Bool :=
  if lane = dead then none else some bit

theorem staticCollision (lane : Nat) (predict : Option Bool → Bool) :
    ∃ dead, ¬ (∀ b, predict (sensor dead lane b) = b) := by
  refine ⟨lane, ?_⟩
  intro h
  have same : sensor lane lane false = sensor lane lane true := by
    unfold sensor
    rw [ite_eq_left rfl, ite_eq_left rfl]
  exact Bool.false_ne_true (((h false).symm.trans (congrArg predict same)).trans (h true))

theorem alternate (dead : Nat) (b : Bool) :
    sensor dead (if dead = 0 then 1 else 0) b = some b := by
  unfold sensor
  apply ite_eq_right
  by_cases h : dead = 0
  · rw [ite_eq_left h, h]
    intro e; cases e
  · rw [ite_eq_right h]
    exact fun e => h e.symm

inductive Run : Nat → Nat → Prop where
  | stop : Run 0 0
  | next {n m k : Nat} : m < n → Run m k → Run n (k+1)

theorem bounded {n k : Nat} (trace : Run n k) : k ≤ n := by
  induction trace with
  | stop => exact Nat.le_refl _
  | next h _ ih => exact Nat.le_trans (Nat.succ_le_succ ih) h

end Interaction
#print axioms Gain.mono
#print axioms Gain.constant
#print axioms Gain.add
#print axioms Gain.transpose
#print axioms Gain.weightedCut
#print axioms Gain.uniformCut
#print axioms Gain.widthFloor
#print axioms Gain.fiveNeedsEight
#print axioms Gain.tenNeedsSixteen
#print axioms Gain.pruned
#print axioms Gain.pairedProducts
#print axioms Gain.factorCut
#print axioms Rows.member
#print axioms Rows.join
#print axioms Rows.assoc
#print axioms Rows.empty
#print axioms Rows.len
#print axioms Rows.inTask
#print axioms Rows.inBack
#print axioms Rows.cancel
#print axioms Rows.extend
#print axioms Rows.oneRow
#print axioms Rows.block
#print axioms Rows.stack
#print axioms Rows.marginal
#print axioms Rows.submodularity
#print axioms Rows.replace
#print axioms Rows.reserve
#print axioms Rows.encoder
#print axioms Rows.staticWidth
#print axioms Rows.switchedWidth
#print axioms Rows.generators
#print axioms Rows.rankIsMinimum
#print axioms Rows.switchGap
#print axioms Interaction.separation
#print axioms Interaction.staticCollision
#print axioms Interaction.alternate
#print axioms Interaction.bounded
