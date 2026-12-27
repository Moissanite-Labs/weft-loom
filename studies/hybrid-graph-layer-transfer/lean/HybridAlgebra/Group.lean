import HybridAlgebra.SplitStream
/-
Finite groups used as labels: integers modulo `m`, and the permutations of three points.
-/
namespace HybridAlgebra

/-- A group, written multiplicatively. -/
class Grp (Γ : Type) where
  mul : Γ → Γ → Γ
  one : Γ
  inv : Γ → Γ
  assoc : ∀ a b c, mul (mul a b) c = mul a (mul b c)
  one_mul : ∀ a, mul one a = a
  inv_mul : ∀ a, mul (inv a) a = one

namespace Grp
variable {Γ : Type} [Grp Γ]

instance : Mul Γ := ⟨mul⟩
instance : One Γ := ⟨one⟩

theorem mul_assoc (a b c : Γ) : a * b * c = a * (b * c) := assoc a b c
theorem one_mul' (a : Γ) : 1 * a = a := one_mul a
theorem inv_mul' (a : Γ) : inv a * a = 1 := inv_mul a

theorem mul_left_cancel {a b c : Γ} (h : a * b = a * c) : b = c := by
  have := congrArg (fun x => inv a * x) h
  simpa only [← mul_assoc, inv_mul', one_mul'] using this

theorem mul_inv (a : Γ) : a * inv a = 1 := by
  have h : a * inv a = inv (inv a) * (inv a * a * inv a) := by
    rw [mul_assoc (inv a), ← mul_assoc (inv (inv a)), inv_mul', one_mul']
  rw [h, inv_mul', one_mul', inv_mul']

theorem mul_one (a : Γ) : a * 1 = a := by rw [← inv_mul' a, ← mul_assoc, mul_inv, one_mul']

theorem inv_eq_of_mul {a b : Γ} (h : a * b = 1) : inv a = b :=
  mul_left_cancel (a := a) (by rw [mul_inv, h])

theorem inv_inv (a : Γ) : inv (inv a) = a := inv_eq_of_mul (inv_mul' a)

theorem inv_mul_rev (a b : Γ) : inv (a * b) = inv b * inv a :=
  inv_eq_of_mul (by rw [mul_assoc, ← mul_assoc b, mul_inv, one_mul', mul_inv])

theorem inv_one : inv (1 : Γ) = 1 := inv_eq_of_mul (one_mul' 1)

theorem inv_mul_eq_one {a b : Γ} : inv a * b = 1 ↔ b = a := by
  constructor
  · intro h; exact mul_left_cancel (a := inv a) (by rw [h, inv_mul'])
  · rintro rfl; exact inv_mul' _

theorem mul_right_cancel {a b c : Γ} (h : a * c = b * c) : a = b := by
  have := congrArg (fun x => x * inv c) h
  simpa only [mul_assoc, mul_inv, mul_one] using this

/-- Conjugation does not create or destroy triviality. -/
theorem conj_eq_one {a b : Γ} : inv a * b * a = 1 ↔ b = 1 := by
  constructor
  · intro h
    rw [mul_assoc, inv_mul_eq_one] at h
    exact mul_right_cancel (h.trans (one_mul' a).symm)
  · rintro rfl; rw [mul_one, inv_mul']

/-- Value of a word, read left to right. -/
def word : List Γ → Γ
  | [] => 1
  | g :: w => g * word w

/-- **Homomorphic composition.** Word values multiply under concatenation, at any length. -/
theorem word_append (u v : List Γ) : word (u ++ v) = word u * word v := by
  induction u with
  | nil => exact (one_mul' _).symm
  | cons g u ih => show g * word (u ++ v) = g * word u * word v; rw [ih, mul_assoc]

/-- Right multiplication, the update rule of the exact fiber. -/
def step (g s : Γ) : Γ := s * g

theorem act_step (w : List Γ) (s : Γ) : act step w s = s * word w := by
  induction w generalizing s with
  | nil => exact (mul_one s).symm
  | cons g w ih => show act step w (s * g) = s * (g * word w); rw [ih, mul_assoc]

theorem step_injective (g s t : Γ) (h : step g s = step g t) : s = t := mul_right_cancel h

end Grp

/-! ### Integers modulo `m` -/

/-- Integers modulo `m`, for `m > 0`, written multiplicatively as a group. -/
structure Z (m : Nat) where
  val : Fin m
  deriving DecidableEq

instance {m : Nat} [NeZero m] : Grp (Z m) where
  mul a b := ⟨a.val + b.val⟩
  one := ⟨0⟩
  inv a := ⟨-a.val⟩
  assoc a b c := by congr 1; exact Fin.ext (by simp [Fin.val_add, Nat.add_assoc])
  one_mul a := by cases a; congr 1; exact Fin.zero_add _
  inv_mul a := by congr 1; exact Lean.Grind.Fin.neg_add_cancel _

instance {m : Nat} : Enum (Z m) where
  elems := (Enum.elems : List (Fin m)).map Z.mk
  nodup := nodup_map (fun _ _ h => Z.mk.inj h) Enum.nodup
  complete := fun ⟨a⟩ => List.mem_map.2 ⟨a, Enum.complete a, rfl⟩

/-- Label with the given residue. -/
def z (m : Nat) [NeZero m] (a : Nat) : Z m := ⟨Fin.ofNat m a⟩

theorem card_Z (m : Nat) : card (Z m) = m := by
  show ((Enum.elems : List (Fin m)).map Z.mk).length = m
  rw [List.length_map]; exact card_fin m

/-! ### Permutations of three points -/

/-- The six permutations of `{0, 1, 2}`, named by the images of 0, 1, 2. -/
inductive S3 where
  | p012 | p021 | p102 | p120 | p201 | p210
  deriving DecidableEq

namespace S3

/-- Action on the three points. -/
def app : S3 → Fin 3 → Fin 3
  | p012 => fun i => i
  | p021 => fun i => if i = 0 then 0 else if i = 1 then 2 else 1
  | p102 => fun i => if i = 0 then 1 else if i = 1 then 0 else 2
  | p120 => fun i => if i = 0 then 1 else if i = 1 then 2 else 0
  | p201 => fun i => if i = 0 then 2 else if i = 1 then 0 else 1
  | p210 => fun i => if i = 0 then 2 else if i = 1 then 1 else 0

/-- The permutation with the given images of 0 and 1. -/
def ofImages (a b : Fin 3) : S3 :=
  if a = 0 then (if b = 1 then p012 else p021)
  else if a = 1 then (if b = 0 then p102 else p120)
  else if b = 0 then p201 else p210

/-- First `a`, then `b`. -/
def comp (a b : S3) : S3 := ofImages (b.app (a.app 0)) (b.app (a.app 1))

def inverse : S3 → S3
  | p120 => p201
  | p201 => p120
  | a => a

instance : Enum S3 where
  elems := [p012, p021, p102, p120, p201, p210]
  nodup := by decide
  complete := by intro a; cases a <;> decide

instance : Grp S3 where
  mul := comp
  one := p012
  inv := inverse
  assoc := by intro a b c; cases a <;> cases b <;> cases c <;> rfl
  one_mul := by intro a; cases a <;> rfl
  inv_mul := by intro a; cases a <;> rfl

/-- The product is composition of permutations. -/
theorem app_mul (a b : S3) (i : Fin 3) : (a * b).app i = b.app (a.app i) := by
  revert i; cases a <;> cases b <;> decide

/-- Different names are different permutations. -/
theorem app_faithful {a b : S3} (h : ∀ i, a.app i = b.app i) : a = b := by
  revert h; cases a <;> cases b <;> decide

/-- Every injective map of three points is on the list. -/
theorem app_surjective (f : Fin 3 → Fin 3) (hf : ∀ i j, f i = f j → i = j) : ∃ a : S3, ∀ i, a.app i = f i := by
  have key : ∀ x y w : Fin 3, x ≠ y → x ≠ w → y ≠ w →
      ∃ a : S3, a.app 0 = x ∧ a.app 1 = y ∧ a.app 2 = w := by
    intro x y w h1 h2 h3
    refine ⟨ofImages x y, ?_⟩
    revert x y w; decide
  obtain ⟨a, h0, h1, h2⟩ := key (f 0) (f 1) (f 2)
    (fun h => absurd (hf _ _ h) (by decide)) (fun h => absurd (hf _ _ h) (by decide))
    (fun h => absurd (hf _ _ h) (by decide))
  refine ⟨a, fun i => ?_⟩
  have : i = 0 ∨ i = 1 ∨ i = 2 := by omega
  rcases this with rfl | rfl | rfl <;> assumption

theorem not_commutative : p021 * p102 ≠ p102 * p021 := by decide

/-- Parity of a permutation, a homomorphism to `Z 2`. -/
def sign : S3 → Z 2
  | p012 | p120 | p201 => z 2 0
  | _ => z 2 1

theorem sign_mul (a b : S3) : sign (a * b) = sign a * sign b := by cases a <;> cases b <;> decide

end S3

/-! ### The exact fiber evaluates words -/

/-- **Exact word evaluation.** In the guarded product with a group fiber, the algebraic marginal
after reading `w` is the point mass at `s * word w`, for every length and every coefficient of `P`. -/
theorem fiber_word_value {X Y Γ : Type} [Enum X] [Enum Γ] [DecidableEq Γ] [Grp Γ]
    {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P) (hR : ∀ y, Stochastic (R y))
    (guard : Γ → Option Y) (w : List Γ) {μ : X → Rat} (hμ : IsDist μ) (s : Γ) :
    margS (runWord (guarded P R guard Grp.step) w (prodLaw μ (dirac s))) = dirac (s * Grp.word w) := by
  rw [zero_drift_point hP hR _ _ _ hμ, Grp.act_step]

/-- Different start elements stay at distance exactly 1 at every depth. -/
theorem fiber_word_separation {X Y Γ : Type} [Enum X] [Enum Γ] [DecidableEq Γ] [Grp Γ]
    {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P) (hR : ∀ y, Stochastic (R y))
    (guard : Γ → Option Y) (w : List Γ) {μ : X → Rat} (hμ : IsDist μ) {s t : Γ} (h : s ≠ t) :
    tv (margS (runWord (guarded P R guard Grp.step) w (prodLaw μ (dirac s))))
       (margS (runWord (guarded P R guard Grp.step) w (prodLaw μ (dirac t)))) = 1 := by
  refine fiber_separation hP hR _ _ _ hμ fun e => h ?_
  rw [Grp.act_step, Grp.act_step] at e
  exact Grp.mul_right_cancel e

end HybridAlgebra
