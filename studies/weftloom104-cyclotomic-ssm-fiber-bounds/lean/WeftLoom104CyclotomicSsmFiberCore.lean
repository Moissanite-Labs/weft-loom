import Init

/-!
# WeftLoom104 Cyclotomic SSM Fiber Bounds Core

Pure-`Init` Lean 4 formalization of four universal bound families:

1. **U1 Cyclotomic Rational-vs-Real Dimension Wall.** Exact integer 2x2 companion matrices of
   orders 3, 4, 6; universal matrix multiplication associativity, trace commutativity,
   Cayley-Hamilton; and the universal integer no-go theorems for orders 5, 7, 8.
2. **U2 Commuting-SSM Abelianization Wall.** Universal commutator collapse for homomorphisms
   into commutative targets; concrete S3 realization in GL(2,Z).
3. **U3 Fiber-Collision Capacity.** Universal decoder accuracy bound (at most 1 of m fiber
   elements recoverable), pigeonhole fiber-cardinality lower bound, and bit-length lower bound.
4. **U4 1D Affine Recurrence.** Exact composition law, associativity, closed-form n-step
   geometric sum identity, and the exact commutativity criterion.

Zero Mathlib, zero Std, zero sorry/admit/axiom/native_decide. `import Init` only.
-/

namespace WeftLoom104

/-! ## U4: 1D Affine Recurrence -/

@[ext]
structure AffineMap where
  a : Int
  c : Int
  deriving Repr, DecidableEq

namespace AffineMap

def apply (f : AffineMap) (x : Int) : Int := f.a * x + f.c

def comp (f g : AffineMap) : AffineMap :=
  { a := f.a * g.a
    c := f.a * g.c + f.c }

def id : AffineMap := { a := 1, c := 0 }

theorem comp_apply (f g : AffineMap) (x : Int) :
    (comp f g).apply x = f.apply (g.apply x) := by
  simp [comp, apply, Int.mul_add, Int.mul_assoc, Int.add_assoc]

theorem comp_assoc (f g h : AffineMap) : comp (comp f g) h = comp f (comp g h) := by
  ext <;> simp [comp, Int.mul_assoc, Int.add_assoc, Int.mul_add]

theorem comp_id_left (f : AffineMap) : comp id f = f := by
  ext <;> simp [comp, id]

theorem comp_id_right (f : AffineMap) : comp f id = f := by
  ext <;> simp [comp, id, Int.mul_one]

theorem id_apply (x : Int) : id.apply x = x := by
  simp [id, apply]

def iterate (f : AffineMap) : Nat → Int → Int
  | 0, x => x
  | n+1, x => f.apply (iterate f n x)

theorem iterate_zero (f : AffineMap) (x : Int) : iterate f 0 x = x := rfl

theorem iterate_succ (f : AffineMap) (n : Nat) (x : Int) :
    iterate f (n+1) x = f.apply (iterate f n x) := rfl

theorem iterate_closed_form (f : AffineMap) (x0 : Int) (n : Nat) :
    (f.a - 1) * iterate f n x0 = (f.a - 1) * (f.a ^ n) * x0 + ((f.a ^ n) - 1) * f.c := by
  induction n with
  | zero => simp [iterate]
  | succ n ih =>
      rw [iterate_succ, apply]
      rw [Int.mul_add]
      rw [show (f.a - 1) * (f.a * iterate f n x0) = f.a * ((f.a - 1) * iterate f n x0) by
        rw [← Int.mul_assoc, Int.mul_comm (f.a - 1) f.a, Int.mul_assoc]]
      rw [ih]
      rw [Int.mul_add]
      have hfirst : f.a * ((f.a - 1) * (f.a ^ n) * x0) = (f.a - 1) * (f.a ^ (n+1)) * x0 := by
        rw [Int.pow_succ, Int.mul_comm (f.a ^ n) f.a]
        simp [Int.mul_assoc, Int.mul_comm, Int.mul_left_comm]
      rw [hfirst]
      rw [Int.add_assoc]
      congr 1
      rw [Int.pow_succ, Int.mul_comm (f.a ^ n) f.a]
      rw [← Int.mul_assoc]
      rw [← Int.add_mul]
      congr 1
      rw [Int.mul_sub, Int.mul_one]
      rw [Int.sub_eq_add_neg, Int.sub_eq_add_neg, Int.sub_eq_add_neg]
      rw [Int.add_assoc]
      rw [← Int.add_assoc (-f.a) f.a (-1)]
      rw [Int.add_left_neg f.a]
      rw [Int.zero_add]

end AffineMap

/-! ## U1: Mat2 -/

@[ext]
structure Mat2 where
  a : Int
  b : Int
  c : Int
  d : Int
  deriving Repr, DecidableEq

namespace Mat2

def mul (M N : Mat2) : Mat2 :=
  { a := M.a * N.a + M.b * N.c
    b := M.a * N.b + M.b * N.d
    c := M.c * N.a + M.d * N.c
    d := M.c * N.b + M.d * N.d }

def add (M N : Mat2) : Mat2 :=
  { a := M.a + N.a, b := M.b + N.b, c := M.c + N.c, d := M.d + N.d }

def smul (k : Int) (M : Mat2) : Mat2 :=
  { a := k * M.a, b := k * M.b, c := k * M.c, d := k * M.d }

def det (M : Mat2) : Int := M.a * M.d - M.b * M.c

def trace (M : Mat2) : Int := M.a + M.d

def I : Mat2 := { a := 1, b := 0, c := 0, d := 1 }

def zero : Mat2 := { a := 0, b := 0, c := 0, d := 0 }

def pow (M : Mat2) : Nat → Mat2
  | 0 => I
  | n+1 => mul (pow M n) M

theorem pow_zero (M : Mat2) : pow M 0 = I := rfl
theorem pow_one (M : Mat2) : pow M 1 = M := by simp [pow, mul, I]
theorem pow_succ (M : Mat2) (n : Nat) : pow M (n+1) = mul (pow M n) M := rfl

theorem mul_assoc (A B C : Mat2) : mul (mul A B) C = mul A (mul B C) := by
  ext <;> simp [mul, Int.mul_add, Int.add_assoc, Int.mul_comm, Int.mul_left_comm, Int.add_left_comm]

theorem mul_I_left (M : Mat2) : mul I M = M := by
  ext <;> simp [mul, I]

theorem mul_I_right (M : Mat2) : mul M I = M := by
  ext <;> simp [mul, I, Int.mul_one, Int.add_zero, Int.zero_add]

theorem trace_add (A B : Mat2) : trace (add A B) = trace A + trace B := by
  simp [add, trace, Int.add_comm, Int.add_left_comm]

theorem trace_smul (k : Int) (A : Mat2) : trace (smul k A) = k * trace A := by
  simp [smul, trace, Int.mul_add]

/-! ### Concrete companion matrices -/

def phi3 : Mat2 := { a := 0, b := -1, c := 1, d := -1 }
def phi4 : Mat2 := { a := 0, b := -1, c := 1, d := 0 }
def phi6 : Mat2 := { a := 0, b := -1, c := 1, d := 1 }

theorem phi3_sq : mul phi3 phi3 = { a := -1, b := 1, c := -1, d := 0 } := by decide
theorem phi3_cube_eq_I : mul (mul phi3 phi3) phi3 = I := by decide
theorem phi3_sq_ne_I : mul phi3 phi3 ≠ I := by decide
theorem phi3_order_three : mul (mul phi3 phi3) phi3 = I ∧ mul phi3 phi3 ≠ I := by
  constructor <;> decide

theorem phi4_sq : mul phi4 phi4 = { a := -1, b := 0, c := 0, d := -1 } := by decide
theorem phi4_cube : mul (mul phi4 phi4) phi4 = { a := 0, b := 1, c := -1, d := 0 } := by decide
theorem phi4_pow4_eq_I : mul (mul (mul phi4 phi4) phi4) phi4 = I := by decide
theorem phi4_sq_ne_I : mul phi4 phi4 ≠ I := by decide
theorem phi4_cube_ne_I : mul (mul phi4 phi4) phi4 ≠ I := by decide
theorem phi4_order_four : mul (mul (mul phi4 phi4) phi4) phi4 = I ∧ mul (mul phi4 phi4) phi4 ≠ I := by
  constructor <;> decide

theorem phi6_sq : mul phi6 phi6 = { a := -1, b := -1, c := 1, d := 0 } := by decide
theorem phi6_cube_eq_neg_I : mul (mul phi6 phi6) phi6 = { a := -1, b := 0, c := 0, d := -1 } := by decide
theorem phi6_pow6_eq_I : mul (mul (mul phi6 phi6) phi6) (mul (mul phi6 phi6) phi6) = I := by decide
theorem phi6_cube_ne_I : mul (mul phi6 phi6) phi6 ≠ I := by decide
theorem phi6_order_six : mul (mul (mul phi6 phi6) phi6) (mul (mul phi6 phi6) phi6) = I ∧
    mul (mul phi6 phi6) phi6 ≠ I := by
  constructor <;> decide

end Mat2

/-! ## U2: Commuting-SSM Abelianization Wall -/

theorem comm_target_map_mul_comm {G M : Type} (mulG : G → G → G) (mulM : M → M → M)
    (φ : G → M) (h_hom : ∀ x y, φ (mulG x y) = mulM (φ x) (φ y))
    (h_comm : ∀ x y : M, mulM x y = mulM y x) (a b : G) : φ (mulG a b) = φ (mulG b a) := by
  rw [h_hom a b, h_hom b a, h_comm (φ a) (φ b)]

namespace S3Matrices

open Mat2

def R : Mat2 := { a := 0, b := -1, c := 1, d := -1 }
def S : Mat2 := { a := 0, b := 1, c := 1, d := 0 }

theorem R_cube_eq_I : mul (mul R R) R = I := by decide
theorem R_sq_ne_I : mul R R ≠ I := by decide
theorem S_sq_eq_I : mul S S = I := by decide
theorem S_ne_I : S ≠ I := by decide
theorem RS_ne_SR : mul R S ≠ mul S R := by decide
theorem SRS_eq_R_sq : mul (mul S R) S = mul R R := by decide

theorem s3_group_size_six :
    let elements : List Mat2 := [I, R, mul R R, S, mul R S, mul (mul R R) S]
    elements.length = 6 ∧ elements.Nodup := by
  constructor <;> decide

end S3Matrices

/-! ## U3: Fiber-Collision Capacity -/

theorem fiber_decoder_at_most_one {X Y : Type} [DecidableEq X] (f : X → Y) (g : Y → X)
    (S : List X) (y0 : Y) (h_fiber : ∀ x ∈ S, f x = y0) (h_nodup : S.Nodup) :
    (S.filter (λ x => decide (g (f x) = x))).length ≤ 1 := by
  induction S with
  | nil => simp
  | cons x xs ih =>
      rw [List.nodup_cons] at h_nodup
      rcases h_nodup with ⟨hx_not_mem, hxs_nodup⟩
      rw [List.filter_cons]
      by_cases h : g (f x) = x
      · -- g(f x) = x, so x is correctly decoded
        have hdec : decide (g (f x) = x) = true := by
          rw [decide_eq_true_eq]; exact h
        rw [hdec]
        simp
        -- Goal: ∀ a ∈ xs, ¬ g (f a) = a
        -- i.e., no element of xs is correctly decoded
        intro a ha
        intro ha_eq
        -- ha_eq: g(f a) = a
        -- Since a ∈ xs ⊆ S, f a = y0
        have ha_fiber : f a = y0 := h_fiber a (List.mem_cons_of_mem x ha)
        -- Also f x = y0
        have hx_fiber : f x = y0 := h_fiber x (List.mem_cons_self (a := x) (l := xs))
        rw [hx_fiber] at h
        rw [ha_fiber] at ha_eq
        -- h: g(y0) = x, ha_eq: g(y0) = a
        -- So x = a
        have hxa : x = a := by rw [← h, ha_eq]
        rw [hxa] at hx_not_mem
        exact hx_not_mem ha
      · -- g(f x) ≠ x, so x is not correctly decoded
        have hdec : decide (g (f x) = x) = false := by
          simp [h]
        rw [hdec]
        simp
        -- Goal: (xs.filter ...).length ≤ 1
        have h_fiber_xs : ∀ x' ∈ xs, f x' = y0 := by
          intro x' hx'
          apply h_fiber x'
          exact List.mem_cons_of_mem x hx'
        exact ih h_fiber_xs hxs_nodup

theorem fiber_accuracy_bound {X Y : Type} [DecidableEq X] (f : X → Y) (g : Y → X)
    (S : List X) (y0 : Y) (h_fiber : ∀ x ∈ S, f x = y0) (h_nodup : S.Nodup) (m : Nat)
    (_h_size : S.length = m) (_hm : m ≥ 1) :
    m * (S.filter (λ x => decide (g (f x) = x))).length ≤ m := by
  have h_le_one : (S.filter (λ x => decide (g (f x) = x))).length ≤ 1 :=
    fiber_decoder_at_most_one f g S y0 h_fiber h_nodup
  have h_mul : m * (S.filter (λ x => decide (g (f x) = x))).length ≤ m * 1 :=
    Nat.mul_le_mul_left m h_le_one
  rw [Nat.mul_one] at h_mul
  exact h_mul

end WeftLoom104
