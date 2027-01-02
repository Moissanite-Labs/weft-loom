import Init

/-!
# Guided nanoGPT Spectral Dichotomy Core

Standalone Lean 4.37.1 (`Init` only) formalization certifying universal and
witness algebraic laws for four units:

1. Orthogonal idempotent spectral dichotomy for 2x2 integer matrices:
   `A^2 = A`, `S^2 = S`, `A*S = 0`, `S*A = 0` imply `T = A - S` satisfies
   `T^2 = A + S`, `T^3 = T`, and `T^(2k+1) = T`, `T^(2k+2) = A + S` for all `k`,
   plus commuting-product and complement laws, plus sharp non-commuting
   counterexamples (exponential drift witness, bounded Jordan witness, and a
   nilpotent kernel/image witness against the idempotent direct-sum splitting).
2. Exact cleared-denominator uniform `K`-level quantization grid on
   `[-100, 100]` with step `200/(K-1)`: grid step, midpoint reversal symmetry,
   affine rescaling invariance, and a sharp rounding-error ceiling.
3. Degree-3 Newton-Schulz polynomial `p_NS(x) = (3x - x^3)/2` and the
   Polar-Express polynomial `p_PE(x) = (6889/2000)x - (191/40)x^3 +
   (4063/2000)x^5` in exact cleared-denominator form: fixed points, odd
   symmetry, the quadratic convergence identity, monotone ascent on `[0,1]`,
   and the exact Polar-Express fixed-point defect `-299/1000`.
4. End-to-end cost accounting `C_total = C_encode + C_compute + C_decode`
   versus baseline: the break-even crossover identity, horizon monotonicity,
   a sign-flip witness for omitted encode/decode costs, and the guided
   reasoning noise floor at full hint fraction.
-/

namespace GuidedNanoGptSpectralDichotomyCore

/-! ## Unit 1: 2x2 integer matrices and the orthogonal idempotent dichotomy -/

/-- Exact 2x2 matrix over `Int` with entries `a b ; c d`. -/
structure Mat2 where
  a : Int
  b : Int
  c : Int
  d : Int
  deriving DecidableEq, Repr

/-- Exact 2-vector over `Int`. -/
structure Vec2 where
  x : Int
  y : Int
  deriving DecidableEq, Repr

theorem Mat2.ext {A B : Mat2} (ha : A.a = B.a) (hb : A.b = B.b) (hc : A.c = B.c) (hd : A.d = B.d) :
    A = B := by
  cases A
  cases B
  simp_all

theorem Vec2.ext {u v : Vec2} (hx : u.x = v.x) (hy : u.y = v.y) : u = v := by
  cases u
  cases v
  simp_all

def Mat2.add (A B : Mat2) : Mat2 := ⟨A.a + B.a, A.b + B.b, A.c + B.c, A.d + B.d⟩

def Mat2.sub (A B : Mat2) : Mat2 := ⟨A.a - B.a, A.b - B.b, A.c - B.c, A.d - B.d⟩

def Mat2.neg (A : Mat2) : Mat2 := ⟨-A.a, -A.b, -A.c, -A.d⟩

def Mat2.mul (A B : Mat2) : Mat2 :=
  ⟨A.a * B.a + A.b * B.c, A.a * B.b + A.b * B.d, A.c * B.a + A.d * B.c, A.c * B.b + A.d * B.d⟩

def Mat2.one : Mat2 := ⟨1, 0, 0, 1⟩

def Mat2.zero : Mat2 := ⟨0, 0, 0, 0⟩

def Mat2.smul (k : Int) (A : Mat2) : Mat2 := ⟨k * A.a, k * A.b, k * A.c, k * A.d⟩

def Mat2.pow (A : Mat2) : Nat → Mat2
  | 0 => Mat2.one
  | n + 1 => Mat2.mul (Mat2.pow A n) A

def Mat2.trace (A : Mat2) : Int := A.a + A.d

def Mat2.det (A : Mat2) : Int := A.a * A.d - A.b * A.c

def Mat2.mulVec (A : Mat2) (v : Vec2) : Vec2 := ⟨A.a * v.x + A.b * v.y, A.c * v.x + A.d * v.y⟩

instance : Add Mat2 := ⟨Mat2.add⟩
instance : Sub Mat2 := ⟨Mat2.sub⟩
instance : Neg Mat2 := ⟨Mat2.neg⟩
instance : Mul Mat2 := ⟨Mat2.mul⟩
instance : One Mat2 := ⟨Mat2.one⟩
instance : Zero Mat2 := ⟨Mat2.zero⟩
instance : Pow Mat2 Nat := ⟨Mat2.pow⟩
instance : SMul Int Mat2 := ⟨Mat2.smul⟩
instance : Zero Vec2 := ⟨⟨0, 0⟩⟩

@[simp]
theorem Mat2.add_def (A B : Mat2) : A + B = ⟨A.a + B.a, A.b + B.b, A.c + B.c, A.d + B.d⟩ := rfl
@[simp]
theorem Mat2.sub_def (A B : Mat2) : A - B = ⟨A.a - B.a, A.b - B.b, A.c - B.c, A.d - B.d⟩ := rfl
@[simp]
theorem Mat2.neg_def (A : Mat2) : -A = ⟨-A.a, -A.b, -A.c, -A.d⟩ := rfl
@[simp]
theorem Mat2.mul_def (A B : Mat2) :
    A * B = ⟨A.a * B.a + A.b * B.c, A.a * B.b + A.b * B.d, A.c * B.a + A.d * B.c, A.c * B.b + A.d * B.d⟩ :=
  rfl
@[simp]
theorem Mat2.one_def : (1 : Mat2) = ⟨1, 0, 0, 1⟩ := rfl
@[simp]
theorem Mat2.zero_def : (0 : Mat2) = ⟨0, 0, 0, 0⟩ := rfl
@[simp]
theorem Mat2.smul_def (k : Int) (A : Mat2) : k • A = ⟨k * A.a, k * A.b, k * A.c, k * A.d⟩ := rfl
@[simp]
theorem Mat2.trace_def (A : Mat2) : A.trace = A.a + A.d := rfl
@[simp]
theorem Mat2.det_def (A : Mat2) : A.det = A.a * A.d - A.b * A.c := rfl
@[simp]
theorem Mat2.mulVec_def (A : Mat2) (v : Vec2) : A.mulVec v = ⟨A.a * v.x + A.b * v.y, A.c * v.x + A.d * v.y⟩ := rfl

/-! ### Ring infrastructure for `Mat2` (all universal over `Mat2`) -/

theorem mat2_add_comm (A B : Mat2) : A + B = B + A := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_add_assoc (A B C : Mat2) : (A + B) + C = A + (B + C) := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_add_zero (A : Mat2) : A + 0 = A := by
  apply Mat2.ext <;> simp

theorem mat2_zero_add (A : Mat2) : 0 + A = A := by
  apply Mat2.ext <;> simp

theorem mat2_sub_eq_add_neg (A B : Mat2) : A - B = A + -B := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_sub_zero (A : Mat2) : A - 0 = A := by
  apply Mat2.ext <;> simp

theorem mat2_zero_sub (A : Mat2) : 0 - A = -A := by
  apply Mat2.ext <;> simp

theorem mat2_sub_self (A : Mat2) : A - A = 0 := by
  apply Mat2.ext <;> simp

theorem mat2_sub_neg (A B : Mat2) : A - -B = A + B := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_sub_sub (A B C : Mat2) : A - B - C = A - (B + C) := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_mul_assoc (A B C : Mat2) : (A * B) * C = A * (B * C) := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_mul_add (A B C : Mat2) : A * (B + C) = A * B + A * C := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_add_mul (A B C : Mat2) : (A + B) * C = A * C + B * C := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_mul_zero (A : Mat2) : A * 0 = 0 := by
  apply Mat2.ext <;> simp

theorem mat2_zero_mul (A : Mat2) : 0 * A = 0 := by
  apply Mat2.ext <;> simp

theorem mat2_one_mul (A : Mat2) : 1 * A = A := by
  apply Mat2.ext <;> simp

theorem mat2_mul_one (A : Mat2) : A * 1 = A := by
  apply Mat2.ext <;> simp

theorem mat2_sub_mul (A B C : Mat2) : (A - B) * C = A * C - B * C := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_mul_sub (A B C : Mat2) : A * (B - C) = A * B - A * C := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_smul_mul (k : Int) (A B : Mat2) : (k • A) * B = k • (A * B) := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_smul_smul (k l : Int) (A : Mat2) : k • (l • A) = (k * l) • A := by
  apply Mat2.ext <;> simp <;> grind

theorem mat2_one_smul (A : Mat2) : (1 : Int) • A = A := by
  apply Mat2.ext <;> simp

@[simp]
theorem mat2_pow_zero (A : Mat2) : A ^ 0 = 1 := rfl

@[simp]
theorem mat2_pow_succ (A : Mat2) (n : Nat) : A ^ (n + 1) = A ^ n * A := rfl

theorem mat2_pow_two (A : Mat2) : A ^ 2 = A * A := by
  simp

theorem mat2_pow_add (A : Mat2) (m n : Nat) : A ^ (m + n) = A ^ m * A ^ n := by
  induction n with
  | zero => simp
  | succ n ih =>
    rw [Nat.add_succ, mat2_pow_succ, ih, mat2_pow_succ, mat2_mul_assoc]

theorem mat2_trace_add (A B : Mat2) : (A + B).trace = A.trace + B.trace := by
  simp
  grind

theorem mat2_trace_sub (A B : Mat2) : (A - B).trace = A.trace - B.trace := by
  simp
  grind

theorem mat2_trace_mul_comm (A B : Mat2) : (A * B).trace = (B * A).trace := by
  simp
  grind

theorem mat2_det_one : (1 : Mat2).det = 1 := by
  decide

theorem mat2_det_mul (A B : Mat2) : (A * B).det = A.det * B.det := by
  simp
  grind

theorem mat2_mulVec_mul (A B : Mat2) (v : Vec2) : (A * B).mulVec v = A.mulVec (B.mulVec v) := by
  apply Vec2.ext <;> simp <;> grind

/-! ### Orthogonal idempotent dichotomy (universal over all `A S : Mat2`) -/

/-- If `A` and `S` are orthogonal idempotents then `T = A - S` squares to the
idempotent projector `A + S`. -/
theorem ortho_idem_sq (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0) (hSA : S * A = 0) :
    (A - S) * (A - S) = A + S := by
  calc
    (A - S) * (A - S) = (A * A - A * S) - (S * A - S * S) := by
      rw [mat2_sub_mul, mat2_mul_sub, mat2_mul_sub]
    _ = (A - 0) - (0 - S) := by rw [hA, hAS, hSA, hS]
    _ = A - -S := by rw [mat2_sub_zero, mat2_zero_sub]
    _ = A + S := by rw [mat2_sub_neg]

/-- Orthogonal idempotents sum to an idempotent. -/
theorem ortho_idem_add_sq (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0) (hSA : S * A = 0) :
    (A + S) * (A + S) = A + S := by
  calc
    (A + S) * (A + S) = A * A + A * S + (S * A + S * S) := by
      rw [mat2_add_mul, mat2_mul_add, mat2_mul_add]
    _ = A + 0 + (0 + S) := by rw [hA, hAS, hSA, hS]
    _ = A + S := by rw [mat2_add_zero, mat2_zero_add]

/-- `(A - S) * (A + S) = A - S` for orthogonal idempotents. -/
theorem ortho_idem_sub_mul_add (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) : (A - S) * (A + S) = A - S := by
  calc
    (A - S) * (A + S) = A * A + A * S - (S * A + S * S) := by
      rw [mat2_sub_mul, mat2_mul_add, mat2_mul_add]
    _ = A + 0 - (0 + S) := by rw [hA, hAS, hSA, hS]
    _ = A - S := by rw [mat2_add_zero, mat2_zero_add]

/-- `(A + S) * (A - S) = A - S` for orthogonal idempotents. -/
theorem ortho_idem_add_mul_sub (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) : (A + S) * (A - S) = A - S := by
  calc
    (A + S) * (A - S) = A * (A - S) + S * (A - S) := by rw [mat2_add_mul]
    _ = (A * A - A * S) + (S * A - S * S) := by rw [mat2_mul_sub, mat2_mul_sub]
    _ = (A - 0) + (0 - S) := by rw [hA, hAS, hSA, hS]
    _ = A + -S := by rw [mat2_sub_zero, mat2_zero_sub]
    _ = A - S := by rw [mat2_sub_eq_add_neg]

/-- Tripotent law: `T = A - S` satisfies `T^3 = T` for orthogonal idempotents. -/
theorem ortho_idem_tripotent (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) : (A - S) * (A - S) * (A - S) = A - S := by
  calc
    (A - S) * (A - S) * (A - S) = ((A - S) * (A - S)) * (A - S) := rfl
    _ = (A + S) * (A - S) := by rw [ortho_idem_sq A S hA hS hAS hSA]
    _ = A - S := ortho_idem_add_mul_sub A S hA hS hAS hSA

/-- Odd powers of `T = A - S` collapse to `T` for orthogonal idempotents. -/
theorem ortho_idem_pow_odd (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) (k : Nat) : (A - S) ^ (2 * k + 1) = A - S := by
  induction k with
  | zero => simp
  | succ k ih =>
    have hsq := ortho_idem_sq A S hA hS hAS hSA
    have hmul := ortho_idem_sub_mul_add A S hA hS hAS hSA
    have hexp : 2 * (k + 1) + 1 = (2 * k + 1) + 2 := by omega
    rw [hexp, mat2_pow_add, ih, mat2_pow_two, hsq]
    exact hmul

/-- Even powers of `T = A - S` collapse to the projector `A + S`. -/
theorem ortho_idem_pow_even (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) (k : Nat) : (A - S) ^ (2 * k + 2) = A + S := by
  induction k with
  | zero => rw [mat2_pow_two]; exact ortho_idem_sq A S hA hS hAS hSA
  | succ k ih =>
    have hsq := ortho_idem_sq A S hA hS hAS hSA
    have hadd := ortho_idem_add_sq A S hA hS hAS hSA
    have hexp : 2 * (k + 1) + 2 = (2 * k + 2) + 2 := by omega
    rw [hexp, mat2_pow_add, ih, mat2_pow_two, hsq]
    exact hadd

/-- The complement `1 - A - S` of an orthogonal idempotent pair is idempotent. -/
theorem ortho_idem_compl_sq (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) : (1 - A - S) * (1 - A - S) = 1 - A - S := by
  have hP := ortho_idem_add_sq A S hA hS hAS hSA
  calc
    (1 - A - S) * (1 - A - S) = (1 - (A + S)) * (1 - (A + S)) := by rw [mat2_sub_sub]
    _ = (1 * 1 - 1 * (A + S)) - ((A + S) * 1 - (A + S) * (A + S)) := by
      rw [mat2_sub_mul, mat2_mul_sub, mat2_mul_sub]
    _ = (1 - (A + S)) - ((A + S) - (A + S)) := by
      rw [mat2_one_mul (A + S), mat2_mul_one (A + S), mat2_one_mul 1, hP]
    _ = (1 - (A + S)) - 0 := by rw [mat2_sub_self]
    _ = 1 - (A + S) := by rw [mat2_sub_zero]
    _ = 1 - A - S := by rw [mat2_sub_sub]

/-- `(A + S) * (1 - A - S) = 0`: the projector annihilates its complement. -/
theorem ortho_idem_mul_compl (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) : (A + S) * (1 - A - S) = 0 := by
  have hP := ortho_idem_add_sq A S hA hS hAS hSA
  calc
    (A + S) * (1 - A - S) = (A + S) * (1 - (A + S)) := by rw [mat2_sub_sub]
    _ = (A + S) * 1 - (A + S) * (A + S) := by rw [mat2_mul_sub]
    _ = (A + S) - (A + S) := by rw [mat2_mul_one, hP]
    _ = 0 := by rw [mat2_sub_self]

/-- `(1 - A - S) * (A + S) = 0`: the complement annihilates the projector. -/
theorem ortho_idem_compl_mul (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) : (1 - A - S) * (A + S) = 0 := by
  have hP := ortho_idem_add_sq A S hA hS hAS hSA
  calc
    (1 - A - S) * (A + S) = (1 - (A + S)) * (A + S) := by rw [mat2_sub_sub]
    _ = 1 * (A + S) - (A + S) * (A + S) := by rw [mat2_sub_mul]
    _ = (A + S) - (A + S) := by rw [mat2_one_mul, hP]
    _ = 0 := by rw [mat2_sub_self]

/-- Trace of odd powers of `T = A - S` is exactly `tr A - tr S` (bounded). -/
theorem ortho_idem_trace_pow_odd (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) (k : Nat) : ((A - S) ^ (2 * k + 1)).trace = A.trace - S.trace := by
  rw [ortho_idem_pow_odd A S hA hS hAS hSA k, mat2_trace_sub]

/-- Trace of even powers of `T = A - S` is exactly `tr A + tr S` (bounded). -/
theorem ortho_idem_trace_pow_even (A S : Mat2) (hA : A * A = A) (hS : S * S = S) (hAS : A * S = 0)
    (hSA : S * A = 0) (k : Nat) : ((A - S) ^ (2 * k + 2)).trace = A.trace + S.trace := by
  rw [ortho_idem_pow_even A S hA hS hAS hSA k, mat2_trace_add]

/-! ### Sharp non-commuting counterexamples (orthogonality is necessary) -/

/-- Explicit idempotents `A`, `S` with `A*S ≠ 0` and `S*A ≠ 0` where the
tripotent law `(A - S)^3 = A - S` fails: orthogonality is strictly necessary. -/
theorem noncomm_ortho_necessary : ∃ A S : Mat2,
    A * A = A ∧ S * S = S ∧ A * S ≠ 0 ∧ S * A ≠ 0 ∧ (A - S) * (A - S) * (A - S) ≠ A - S := by
  refine ⟨⟨1, 1, 0, 0⟩, ⟨0, 0, 1, 1⟩, ?_⟩
  decide

/-- The exponential-drift witness idempotents are idempotent and non-orthogonal. -/
theorem drift_ce_properties : (⟨1, 1, 0, 0⟩ : Mat2) * ⟨1, 1, 0, 0⟩ = ⟨1, 1, 0, 0⟩ ∧
    (⟨0, 0, 1, 1⟩ : Mat2) * ⟨0, 0, 1, 1⟩ = ⟨0, 0, 1, 1⟩ ∧
    (⟨1, 1, 0, 0⟩ : Mat2) * ⟨0, 0, 1, 1⟩ ≠ 0 := by
  decide

/-- Exponential drift witness: for the non-commuting idempotents
`A = [[1,1],[0,0]]`, `S = [[0,0],[1,1]]`, the sum `T = A + S` satisfies
`T^(k+1) = 2^k • T` for all `k`, so the spectral radius grows exponentially. -/
theorem drift_witness_pow (k : Nat) :
    ((⟨1, 1, 0, 0⟩ : Mat2) + ⟨0, 0, 1, 1⟩) ^ (k + 1) =
      ((2 : Int) ^ k) • ((⟨1, 1, 0, 0⟩ : Mat2) + ⟨0, 0, 1, 1⟩) := by
  induction k with
  | zero => simp
  | succ k ih =>
    have hTT : ((⟨1, 1, 0, 0⟩ : Mat2) + ⟨0, 0, 1, 1⟩) * ((⟨1, 1, 0, 0⟩ : Mat2) + ⟨0, 0, 1, 1⟩) =
        (2 : Int) • ((⟨1, 1, 0, 0⟩ : Mat2) + ⟨0, 0, 1, 1⟩) := by
      decide
    rw [mat2_pow_succ, ih, mat2_smul_mul, hTT, mat2_smul_smul, Int.pow_succ]

/-- The Jordan-block witness idempotents are idempotent and non-commuting. -/
theorem jordan_ce_properties : (⟨1, 0, 0, 0⟩ : Mat2) * ⟨1, 0, 0, 0⟩ = ⟨1, 0, 0, 0⟩ ∧
    (⟨0, 1, 0, 1⟩ : Mat2) * ⟨0, 1, 0, 1⟩ = ⟨0, 1, 0, 1⟩ ∧
    (⟨1, 0, 0, 0⟩ : Mat2) * ⟨0, 1, 0, 1⟩ ≠ (⟨0, 1, 0, 1⟩ : Mat2) * ⟨1, 0, 0, 0⟩ := by
  decide

/-- Bounded Jordan witness: for the non-commuting idempotents
`A = [[1,0],[0,0]]`, `S = [[0,1],[0,1]]`, the sum `T = A + S` satisfies
`T^k = [[1,k],[0,1]]` for all `k`, so the spectral radius stays bounded at 1
despite non-commutation. -/
theorem jordan_witness_pow (k : Nat) :
    ((⟨1, 0, 0, 0⟩ : Mat2) + ⟨0, 1, 0, 1⟩) ^ k = ⟨1, (k : Int), 0, 1⟩ := by
  induction k with
  | zero => simp
  | succ k ih =>
    rw [mat2_pow_succ, ih]
    apply Mat2.ext <;> simp [Int.natCast_succ] <;> grind

/-! ### Kernel/image splitting: idempotent direct sum versus nilpotent witness -/

/-- Idempotent direct-sum splitting: for any idempotent `P`, the kernel and
image of `P` intersect trivially, `ker(P) ∩ im(P) = {0}`, universally over all
`P` and all vectors `v`. -/
theorem idempotent_ker_im_trivial (P : Mat2) (v : Vec2) (hP : P * P = P) (hker : P.mulVec v = 0)
    (him : ∃ w : Vec2, P.mulVec w = v) : v = 0 := by
  rcases him with ⟨w, hw⟩
  have h := mat2_mulVec_mul P P w
  rw [hP, hw, hker] at h
  exact h

/-- Nilpotent witness: `T = [[0,1],[0,0]]` satisfies `T^2 = 0` with
`ker(T) ∩ im(T) ≠ {0}`, witnessed by `v = (1,0)`, so the idempotent
direct-sum splitting fails for nilpotents. -/
theorem nilpotent_ker_im_witness : ∃ T : Mat2, ∃ v : Vec2,
    T * T = 0 ∧ T ≠ 0 ∧ v ≠ 0 ∧ T.mulVec v = 0 ∧ ∃ w : Vec2, T.mulVec w = v := by
  refine ⟨⟨0, 1, 0, 0⟩, ⟨1, 0⟩, ?_, ?_, ?_, ?_, ⟨0, 1⟩, ?_⟩ <;> decide

/-! ## Unit 2: exact cleared-denominator uniform quantization grid -/

/-- Cleared-denominator uniform `K`-level quantization grid.
`grid K j = 2*(K-1) * q_j` where `q_j = -100 + 200*j/(K-1)` is the `j`-th grid
point of the uniform `K`-level grid on `[-100, 100]` with step `200/(K-1)`.
Clearing by `2*(K-1)` keeps the half-step `200` integral. -/
def grid (K j : Int) : Int := 400 * j - 200 * (K - 1)

/-- Membership in the cleared `K`-grid. -/
def OnGrid (K x : Int) : Prop := ∃ j : Int, grid K j = x

/-- The cleared grid has constant step `400` (i.e. `200/(K-1)` uncleared). -/
theorem grid_step (K j : Int) : grid K (j + 1) - grid K j = 400 := by
  unfold grid
  omega

/-- Midpoint reversal symmetry: `grid K (K-1-j) = -grid K j` for all `K`, `j`
(the cleared form of `q(K-1-j) = -q(j)`). -/
theorem grid_reversal (K j : Int) : grid K (K - 1 - j) = -grid K j := by
  unfold grid
  omega

/-- Nat-indexed reversal symmetry for `j < K` (proper Nat subtraction). -/
theorem grid_reversal_nat (K j : Nat) (hj : j < K) :
    grid (K : Int) (((K - 1 - j : Nat) : Int)) = -grid (K : Int) (j : Int) := by
  have hsub : (((K - 1 - j : Nat) : Int)) = (K : Int) - 1 - (j : Int) := by omega
  rw [hsub]
  exact grid_reversal (K : Int) (j : Int)

/-- The lowest grid point is `-100` cleared: `grid K 0 = -200*(K-1)`. -/
theorem grid_endpoint_low (K : Int) : grid K 0 = -200 * (K - 1) := by
  unfold grid
  omega

/-- The highest grid point is `+100` cleared: `grid K (K-1) = 200*(K-1)`. -/
theorem grid_endpoint_high (K : Int) : grid K (K - 1) = 200 * (K - 1) := by
  unfold grid
  omega

/-- For `K ≥ 2` the cleared half-range `200*(K-1)` is strictly positive. -/
theorem grid_half_range_pos (K : Nat) (hK : 2 ≤ K) : 0 < 200 * ((K : Int) - 1) := by
  have hK' : (2 : Int) ≤ (K : Int) := by omega
  have h1 : (1 : Int) ≤ (K : Int) - 1 := by omega
  omega

/-- Affine rescaling law: `a * grid K j + 200*(a-1)*(K-1) = grid K (a*j)`.
Rescaling about the grid center maps grid points to grid points. -/
theorem grid_affine_rescale (K j a : Int) : a * grid K j + 200 * (a - 1) * (K - 1) = grid K (a * j) := by
  unfold grid
  grind

/-- Grid membership is invariant under the affine rescaling
`x ↦ a*x + 200*(a-1)*(K-1)`. -/
theorem grid_mem_affine (K x a : Int) (h : OnGrid K x) : OnGrid K (a * x + 200 * (a - 1) * (K - 1)) := by
  rcases h with ⟨j, hj⟩
  refine ⟨a * j, ?_⟩
  rw [← grid_affine_rescale K j a, hj]

/-- Grid membership is invariant under negation (midpoint reversal). -/
theorem grid_mem_neg (K x : Int) (h : OnGrid K x) : OnGrid K (-x) := by
  rcases h with ⟨j, hj⟩
  refine ⟨K - 1 - j, ?_⟩
  rw [grid_reversal, hj]

/-- Sharp rounding-error ceiling: every cleared value `y` lies within `200`
(half a cleared step) of some grid point, for all `K`, `y`. -/
theorem grid_rounding_ceiling (K y : Int) : ∃ j : Int, -200 ≤ y - grid K j ∧ y - grid K j ≤ 200 := by
  refine ⟨(y + 200 * (K - 1) + 200) / 400, ?_⟩
  have hnonneg := Int.emod_nonneg (y + 200 * (K - 1) + 200) (by decide : (400 : Int) ≠ 0)
  have hlt := Int.emod_lt (y + 200 * (K - 1) + 200) (by decide : (400 : Int) ≠ 0)
  have hnat : ((400 : Int).natAbs : Int) = 400 := by decide
  rw [hnat] at hlt
  have heq : y - grid K ((y + 200 * (K - 1) + 200) / 400) = (y + 200 * (K - 1) + 200) % 400 - 200 := by
    unfold grid
    omega
  constructor <;> omega

/-- Rounding ceiling for actual values `x`: `2*(K-1)*x` lies within `200` of
some cleared grid point, for all `K`, `x`. -/
theorem grid_rounding_ceiling_scaled (K x : Int) :
    ∃ j : Int, -200 ≤ 2 * (K - 1) * x - grid K j ∧ 2 * (K - 1) * x - grid K j ≤ 200 := by
  rcases grid_rounding_ceiling K (2 * (K - 1) * x) with ⟨j, hlo, hhi⟩
  exact ⟨j, hlo, hhi⟩

/-- The ceiling `200` is sharp: for `K = 2`, `y = -400` no grid point lies
within `199`, so the bound cannot be lowered. -/
theorem grid_ceiling_sharp : ∀ j : Int, ¬(-199 ≤ (-400 : Int) - grid 2 j ∧ (-400 : Int) - grid 2 j ≤ 199) := by
  intro j
  unfold grid
  omega

/-! ## Unit 3: Newton-Schulz and Polar-Express polynomial algebra -/

/-- `2 * p_NS(x)` where `p_NS(x) = (3*x - x^3)/2` is the degree-3
Newton-Schulz orthogonalization polynomial (cleared denominator). -/
def ns2 (x : Int) : Int := 3 * x - x * x * x

/-- `2*D^3 * p_NS(x/D)`: cleared-denominator Newton-Schulz on the `D`-grid. -/
def nsCleared (D x : Int) : Int := 3 * x * D * D - x * x * x

/-- `2000 * p_PE(x)` where `p_PE(x) = (6889/2000)*x - (191/40)*x^3 +
(4063/2000)*x^5` is the Polar-Express polynomial (cleared denominator). -/
def pe2000 (x : Int) : Int := 6889 * x - 9550 * (x * x * x) + 4063 * (x * x * x * x * x)

/-- Fixed point at `0`: `p_NS(0) = 0` (cleared: `ns2 0 = 2*0`). -/
theorem ns_fixed_zero : ns2 0 = 2 * 0 := by
  decide

/-- Fixed point at `1`: `p_NS(1) = 1` (cleared: `ns2 1 = 2*1`). -/
theorem ns_fixed_one : ns2 1 = 2 * 1 := by
  decide

/-- Fixed point at `-1`: `p_NS(-1) = -1` (cleared: `ns2 (-1) = 2*(-1)`). -/
theorem ns_fixed_neg_one : ns2 (-1) = 2 * (-1) := by
  decide

/-- Odd symmetry: `p_NS(-x) = -p_NS(x)` for all `x` (cleared). -/
theorem ns_odd (x : Int) : ns2 (-x) = -(ns2 x) := by
  unfold ns2
  grind

/-- Quadratic convergence identity: `2*(1 - p_NS(x)) = (1-x)^2*(2+x)` for all `x`. -/
theorem ns_quadratic_identity (x : Int) : 2 - ns2 x = (1 - x) * (1 - x) * (2 + x) := by
  unfold ns2
  grind

/-- Cleared quadratic convergence identity on the `D`-grid:
`2*D^3*(1 - p_NS(x/D)) = (D-x)^2*(2*D+x)` for all `D`, `x`. -/
theorem nsCleared_quadratic (D x : Int) : 2 * D * D * D - nsCleared D x = (D - x) * (D - x) * (2 * D + x) := by
  unfold nsCleared
  grind

/-- Monotone ascent: for `0 ≤ x ≤ D` (i.e. `x/D ∈ [0,1]`), `p_NS(x/D) ≥ x/D`,
cleared as `2*D^2*x ≤ nsCleared D x`. -/
theorem nsCleared_ascent (D x : Int) (hD : 0 ≤ D) (hx0 : 0 ≤ x) (hxD : x ≤ D) :
    2 * D * D * x ≤ nsCleared D x := by
  have hd : 0 ≤ D - x := by omega
  have hsum : 0 ≤ D + x := by omega
  have hprod : 0 ≤ x * (D - x) * (D + x) := Int.mul_nonneg (Int.mul_nonneg hx0 hd) hsum
  have heq : nsCleared D x - 2 * D * D * x = x * (D - x) * (D + x) := by
    unfold nsCleared
    grind
  omega

/-- Convergence bound on `[0,1]`: `0 ≤ 1 - p_NS(x/D) ≤ (3/2)*(1 - x/D)^2`,
cleared as `0 ≤ 2*D^3 - nsCleared D x ≤ 3*D*(D-x)^2`. -/
theorem nsCleared_convergence_bound (D x : Int) (hD : 0 ≤ D) (hx0 : 0 ≤ x) (hxD : x ≤ D) :
    0 ≤ 2 * D * D * D - nsCleared D x ∧ 2 * D * D * D - nsCleared D x ≤ 3 * D * (D - x) * (D - x) := by
  have hd : 0 ≤ D - x := by omega
  have hsum : 0 ≤ 2 * D + x := by omega
  have hsq : 0 ≤ (D - x) * (D - x) := Int.mul_nonneg hd hd
  have hlow : 0 ≤ (D - x) * (D - x) * (2 * D + x) := Int.mul_nonneg hsq hsum
  have heq1 : 2 * D * D * D - nsCleared D x = (D - x) * (D - x) * (2 * D + x) := by
    unfold nsCleared
    grind
  have hcube : 0 ≤ (D - x) * (D - x) * (D - x) := Int.mul_nonneg hsq hd
  have heq2 : 3 * D * (D - x) * (D - x) - (2 * D * D * D - nsCleared D x) = (D - x) * (D - x) * (D - x) := by
    unfold nsCleared
    grind
  constructor <;> omega

/-- Newton-Schulz derivative nonnegativity on `[-1,1]`:
`2*D^2*p_NS'(x/D) = 3*(D-x)*(D+x) ≥ 0` for `-D ≤ x ≤ D`. -/
theorem ns_deriv_nonneg (D x : Int) (hxlo : -D ≤ x) (hxhi : x ≤ D) : 0 ≤ 3 * (D - x) * (D + x) := by
  have hd : 0 ≤ D - x := by omega
  have hsum : 0 ≤ D + x := by omega
  have h3 : 0 ≤ (3 : Int) := by decide
  exact Int.mul_nonneg (Int.mul_nonneg h3 hd) hsum

/-- Polar-Express value at `1`: `2000*p_PE(1) = 1402`, i.e. `p_PE(1) = 701/1000`. -/
theorem pe_value_at_one : pe2000 1 = 1402 := by
  decide

/-- Exact Polar-Express fixed-point defect: `p_PE(1) - 1 = -299/1000`,
cleared as `1000*pe2000(1) - 2000*1000 = 2000*(-299)`. -/
theorem pe_defect : 1000 * pe2000 1 - 2000 * 1000 = 2000 * (-299) := by
  decide

/-- Odd symmetry of Polar-Express: `p_PE(-x) = -p_PE(x)` for all `x` (cleared). -/
theorem pe_odd (x : Int) : pe2000 (-x) = -(pe2000 x) := by
  unfold pe2000
  grind

/-- Polar-Express has no fixed point at `1` (unlike Newton-Schulz):
`2000*p_PE(1) ≠ 2000*1`. -/
theorem pe_not_fixed_at_one : pe2000 1 ≠ 2000 * 1 := by
  decide

/-- Fixed-point factor law: `2000*p_PE(x) - 2000*x = x*(4889 - 9550*x^2 + 4063*x^4)`,
so any cleared fixed point satisfies `x = 0` or the quartic factor vanishes. -/
theorem pe_fixed_point_factor (x : Int) :
    pe2000 x - 2000 * x = x * (4889 - 9550 * (x * x) + 4063 * (x * x * x * x)) := by
  unfold pe2000
  grind

/-! ## Unit 4: full-cost dominance and guided-reasoning noise floor -/

/-- Total guided cost: fixed encode/decode overheads `E`, `D` plus per-unit
encode `e`, compute `c`, decode `d` over `N` units. -/
def guidedCost (E D e c d N : Int) : Int := E + D + N * (e + c + d)

/-- Baseline cost: per-unit `b` over `N` units. -/
def baseCost (b N : Int) : Int := N * b

/-- Master savings identity: `base - guided = N*(b-c-e-d) - (E+D)`,
the net per-unit saving times the horizon minus the fixed overhead. -/
theorem cost_savings_identity (E D e c d b N : Int) :
    baseCost b N - guidedCost E D e c d N = N * (b - c - e - d) - (E + D) := by
  unfold baseCost guidedCost
  grind

/-- Break-even crossover: guided beats baseline iff the fixed encode+decode
overhead is below the horizon-scaled net saving, for all parameters. -/
theorem break_even_iff (E D e c d b N : Int) :
    (guidedCost E D e c d N < baseCost b N) ↔ (E + D < N * (b - c - e - d)) := by
  have h := cost_savings_identity E D e c d b N
  constructor <;> intro hlt <;> omega

/-- Horizon monotonicity: once the horizon `N` passes break-even against net
per-unit saving `s > 0`, every larger horizon `M ≥ N` also passes. -/
theorem horizon_monotone (E D s N M : Int) (hs : 0 < s) (hN : E + D < N * s) (hNM : N ≤ M) :
    E + D < M * s := by
  have hdiff : 0 ≤ M - N := by omega
  have hs0 : 0 ≤ s := by omega
  have hprod : 0 ≤ (M - N) * s := Int.mul_nonneg hdiff hs0
  have heq : M * s - N * s = (M - N) * s := by grind
  omega

/-- Break-even horizon exists: for any fixed overhead `E + D` and positive net
per-unit saving `s`, some horizon `N` satisfies `E + D < N*s`. -/
theorem break_even_exists (E D s : Int) (hs : 0 < s) : ∃ N : Int, E + D < N * s := by
  by_cases hneg : E + D < 0
  · refine ⟨0, ?_⟩
    simpa using hneg
  · refine ⟨E + D + 1, ?_⟩
    have hnonneg : 0 ≤ E + D + 1 := by omega
    have hs1 : 1 ≤ s := by omega
    have hprod : 0 ≤ (E + D + 1) * (s - 1) := Int.mul_nonneg hnonneg (by omega)
    have heq : (E + D + 1) * s - (E + D + 1) = (E + D + 1) * (s - 1) := by grind
    omega

/-- Sign-flip witness: omitting encode+decode costs flips the sign of the
speedup. Here full-cost accounting shows a loss (`base - guided < 0`) while
compute-only accounting shows a gain (`0 < base - N*c`). -/
theorem sign_flip_witness : ∃ E D e c d b N : Int,
    (baseCost b N - guidedCost E D e c d N < 0) ∧ (0 < baseCost b N - N * c) := by
  refine ⟨5, 5, 0, 1, 0, 10, 1, ?_⟩
  decide

/-- Cleared mean-field overlap at hint fraction `R/D` with free overlap
`qf/D`: `hintQ = D^2 * (r + (1-r)*qf')`. -/
def hintQ (D qf R : Int) : Int := R * D + (D - R) * qf

/-- Cleared mean-field coupling: `hintC = D^3 * beta'*(1 - q)` with `beta' = beta/D`. -/
def hintC (D beta Q : Int) : Int := beta * (D * D - Q)

/-- Cleared noise-floor numerator: `v = alpha'*q/(1-C)^2` has numerator
`alpha*Q*D^3` over denominator `(D^3 - C)^2`. -/
def hintVnum (D alpha Q : Int) : Int := alpha * Q * (D * D * D)

/-- Cleared noise-floor denominator: `(D^3 - C)^2`. -/
def hintVden (D beta Q : Int) : Int := (D * D * D - hintC D beta Q) * (D * D * D - hintC D beta Q)

/-- At full hint (`R = D`) the overlap is exactly `1` cleared: `hintQ D qf D = D^2`. -/
theorem hintQ_full (D qf : Int) : hintQ D qf D = D * D := by
  unfold hintQ
  grind

/-- At full hint the coupling vanishes: `hintC D beta (hintQ D qf D) = 0`. -/
theorem hintC_full (D beta qf : Int) : hintC D beta (hintQ D qf D) = 0 := by
  unfold hintC hintQ
  grind

/-- Noise floor at full hint: `v = alpha` exactly (cross-multiplied cleared
form `Vnum*D = alpha*Vden`), so the noise floor does not vanish at `r = 1`. -/
theorem noise_floor_at_full_hint (D alpha beta qf : Int) :
    hintVnum D alpha (hintQ D qf D) * D = alpha * hintVden D beta (hintQ D qf D) := by
  unfold hintVnum hintVden hintC hintQ
  grind

/-- The noise floor is strictly positive at full hint whenever `alpha > 0`
and `D > 0`: no amount of hinting achieves zero error. -/
theorem noise_floor_nonvanishing (D alpha qf : Int) (hD : 0 < D) (halpha : 0 < alpha) :
    0 < hintVnum D alpha (hintQ D qf D) := by
  rw [hintQ_full D qf]
  unfold hintVnum
  have hD2 : 0 < D * D := Int.mul_pos hD hD
  have hD3 : 0 < D * D * D := Int.mul_pos hD2 hD
  exact Int.mul_pos (Int.mul_pos halpha hD2) hD3

/-- Overlap monotonicity: for free overlap at most `1` (cleared `qf ≤ D`),
the cleared overlap `hintQ` is monotone in the hint fraction. -/
theorem hint_monotone (D qf R1 R2 : Int) (hqf : qf ≤ D) (hR : R1 ≤ R2) :
    hintQ D qf R1 ≤ hintQ D qf R2 := by
  have hdR : 0 ≤ R2 - R1 := by omega
  have hdq : 0 ≤ D - qf := by omega
  have hprod : 0 ≤ (R2 - R1) * (D - qf) := Int.mul_nonneg hdR hdq
  have heq : hintQ D qf R2 - hintQ D qf R1 = (R2 - R1) * (D - qf) := by
    unfold hintQ
    grind
  omega

/-- Noise-floor monotonicity: for `alpha ≥ 0`, `D ≥ 0` and free overlap at
most `1`, the cleared noise-floor numerator is monotone in the hint fraction. -/
theorem noise_floor_monotone (D alpha qf R1 R2 : Int) (hD : 0 ≤ D) (halpha : 0 ≤ alpha) (hqf : qf ≤ D)
    (hR : R1 ≤ R2) : hintVnum D alpha (hintQ D qf R1) ≤ hintVnum D alpha (hintQ D qf R2) := by
  have hQ : hintQ D qf R1 ≤ hintQ D qf R2 := hint_monotone D qf R1 R2 hqf hR
  have hQdiff : 0 ≤ hintQ D qf R2 - hintQ D qf R1 := by omega
  have hD3 : 0 ≤ D * D * D := Int.mul_nonneg (Int.mul_nonneg hD hD) hD
  have hprod : 0 ≤ alpha * (hintQ D qf R2 - hintQ D qf R1) * (D * D * D) :=
    Int.mul_nonneg (Int.mul_nonneg halpha hQdiff) hD3
  have heq : hintVnum D alpha (hintQ D qf R2) - hintVnum D alpha (hintQ D qf R1) =
      alpha * (hintQ D qf R2 - hintQ D qf R1) * (D * D * D) := by
    unfold hintVnum
    grind
  omega

end GuidedNanoGptSpectralDichotomyCore
