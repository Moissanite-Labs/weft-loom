import ControlWaterbed.Matrix
/-
Complex numbers `a + b i` over any ordered field, and finite sums and products in commutative rings.
The rational numbers and the real numbers are ordered fields, so every statement below holds for both.
-/
namespace ControlWaterbed
open Lean.Grind Std

/-! ### Sums and products in a commutative ring -/

section Ring
variable {R : Type} [CommRing R]

/-- `f 0 + ... + f (n-1)`. -/
def gsum (f : Nat → R) : Nat → R
  | 0 => 0
  | n + 1 => gsum f n + f n

/-- `f 0 * ... * f (n-1)`. -/
def gprod (f : Nat → R) : Nat → R
  | 0 => 1
  | n + 1 => gprod f n * f n

/-- The number `n` inside `R`. -/
def count (R : Type) [CommRing R] (n : Nat) : R := gsum (fun _ => (1 : R)) n

theorem gsum_congr {f g : Nat → R} {n : Nat} (h : ∀ k, k < n → f k = g k) : gsum f n = gsum g n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [gsum]; rw [ih fun k hk => h k (by omega), h n (by omega)]

theorem gprod_congr {f g : Nat → R} {n : Nat} (h : ∀ k, k < n → f k = g k) : gprod f n = gprod g n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [gprod]; rw [ih fun k hk => h k (by omega), h n (by omega)]

theorem gsum_add (f g : Nat → R) (n : Nat) : gsum (fun k => f k + g k) n = gsum f n + gsum g n := by
  induction n with
  | zero => simp only [gsum]; grind
  | succ n ih => simp only [gsum, ih]; grind

theorem gsum_mul_left (c : R) (f : Nat → R) (n : Nat) : gsum (fun k => c * f k) n = c * gsum f n := by
  induction n with
  | zero => simp only [gsum]; grind
  | succ n ih => simp only [gsum, ih]; grind

theorem gsum_const (c : R) (n : Nat) : gsum (fun _ => c) n = c * count R n := by
  unfold count; rw [← gsum_mul_left]; exact gsum_congr fun k _ => by grind

theorem gsum_zero (n : Nat) : gsum (fun _ => (0 : R)) n = 0 := by rw [gsum_const]; grind

theorem gsum_comm (f : Nat → Nat → R) (n m : Nat) :
    gsum (fun i => gsum (f i) m) n = gsum (fun j => gsum (fun i => f i j) n) m := by
  induction n with
  | zero => simp only [gsum, gsum_zero]
  | succ n ih => simp only [gsum, ih, gsum_add]

theorem gsum_mul (f g : Nat → R) (n m : Nat) :
    gsum f n * gsum g m = gsum (fun i => gsum (fun j => f i * g j) m) n := by
  have h : ∀ i, gsum (fun j => f i * g j) m = gsum g m * f i := fun i => by rw [gsum_mul_left]; grind
  rw [gsum_congr fun i _ => h i, gsum_mul_left]; grind

/-- A sum with one surviving term. -/
theorem gsum_pick (f : Nat → R) {n i : Nat} (hi : i < n) : gsum (fun j => if j = i then f j else 0) n = f i := by
  induction n with
  | zero => omega
  | succ n ih =>
    simp only [gsum]
    by_cases h : i = n
    · subst h
      rw [gsum_congr (g := fun _ => 0) fun k hk => ite_eq_right (by omega), gsum_zero, ite_eq_left rfl]; grind
    · rw [ih (by omega), ite_eq_right (fun e => h e.symm)]; grind

theorem gprod_split (f : Nat → R) (n m : Nat) : gprod f (n + m) = gprod f n * gprod (fun k => f (n + k)) m := by
  induction m with
  | zero => simp only [gprod, Nat.add_zero]; grind
  | succ m ih => rw [← Nat.add_assoc]; simp only [gprod, ih]; grind

theorem gprod_mul (f g : Nat → R) (n : Nat) : gprod (fun k => f k * g k) n = gprod f n * gprod g n := by
  induction n with
  | zero => simp only [gprod]; grind
  | succ n ih => simp only [gprod, ih]; grind

theorem rpow_add (a : R) (m n : Nat) : a ^ (m + n) = a ^ m * a ^ n := by
  induction n with
  | zero => rw [Nat.add_zero, Semiring.pow_zero]; grind
  | succ n ih => rw [← Nat.add_assoc, Semiring.pow_succ, ih, Semiring.pow_succ]; grind

theorem rone_pow (n : Nat) : (1 : R) ^ n = 1 := by
  induction n with
  | zero => exact Semiring.pow_zero 1
  | succ n ih => rw [Semiring.pow_succ, ih]; grind

theorem rmul_pow (a b : R) (n : Nat) : (a * b) ^ n = a ^ n * b ^ n := by
  induction n with
  | zero => simp only [Semiring.pow_zero]; grind
  | succ n ih => simp only [Semiring.pow_succ, ih]; grind

theorem rpow_mul (a : R) (m n : Nat) : a ^ (m * n) = (a ^ m) ^ n := by
  induction n with
  | zero => rw [Nat.mul_zero, Semiring.pow_zero, Semiring.pow_zero]
  | succ n ih => rw [Nat.mul_succ, rpow_add, ih, Semiring.pow_succ]

/-- **The product law for grids of size `2^(m+1)`.** If `w^(2^m) = -1`, the product of `1 - a w^k` over the grid is
`1 - a^(2^(m+1))`. -/
theorem grid_product (m : Nat) : ∀ (a w : R), w ^ (2 ^ m) = -1 →
    gprod (fun k => 1 - a * w ^ k) (2 ^ (m + 1)) = 1 - a ^ (2 ^ (m + 1)) := by
  induction m with
  | zero =>
    intro a w hw
    have h1 : w = -1 := by
      have : w ^ (2 ^ 0) = w := by
        show w ^ (0 + 1) = w
        rw [Semiring.pow_succ, Semiring.pow_zero]; grind
      rw [← this, hw]
    show gprod (fun k => 1 - a * w ^ k) (0 + 1 + 1) = 1 - a ^ (0 + 1 + 1)
    simp only [gprod, Semiring.pow_succ, Semiring.pow_zero, h1]; grind
  | succ m ih =>
    intro a w hw
    have e : 2 ^ (m + 1 + 1) = 2 ^ (m + 1) + 2 ^ (m + 1) := by rw [Nat.pow_succ]; omega
    have h2 : (w * w) ^ (2 ^ m) = -1 := by
      rw [rmul_pow, ← rpow_add, ← hw]; congr 1; rw [Nat.pow_succ]; omega
    have h3 := ih (a * a) (w * w) h2
    have h4 : ∀ k, (1 - a * w ^ k) * (1 - a * w ^ (2 ^ (m + 1) + k)) = 1 - a * a * (w * w) ^ k := by
      intro k; rw [rpow_add, hw, rmul_pow]; grind
    rw [e, gprod_split, ← gprod_mul, gprod_congr fun k _ => h4 k, h3, rmul_pow, ← rpow_add]

end Ring

/-! ### Complex numbers -/

/-- `re + im i`. -/
@[ext] structure Cx (K : Type) where
  re : K
  im : K
  deriving DecidableEq

namespace Cx
section CxRing
variable {K : Type} [CommRing K]

instance : Add (Cx K) := ⟨fun a b => ⟨a.re + b.re, a.im + b.im⟩⟩
instance : Mul (Cx K) := ⟨fun a b => ⟨a.re * b.re - a.im * b.im, a.re * b.im + a.im * b.re⟩⟩
instance : Neg (Cx K) := ⟨fun a => ⟨-a.re, -a.im⟩⟩
instance : Sub (Cx K) := ⟨fun a b => ⟨a.re - b.re, a.im - b.im⟩⟩

/-- A number of `K` as a complex number. -/
def ofK (a : K) : Cx K := ⟨a, 0⟩

/-- Powers by repeated multiplication. -/
def npow (a : Cx K) : Nat → Cx K
  | 0 => ofK 1
  | n + 1 => npow a n * a

@[simp] theorem add_re (a b : Cx K) : (a + b).re = a.re + b.re := rfl
@[simp] theorem add_im (a b : Cx K) : (a + b).im = a.im + b.im := rfl
@[simp] theorem mul_re (a b : Cx K) : (a * b).re = a.re * b.re - a.im * b.im := rfl
@[simp] theorem mul_im (a b : Cx K) : (a * b).im = a.re * b.im + a.im * b.re := rfl
@[simp] theorem neg_re (a : Cx K) : (-a).re = -a.re := rfl
@[simp] theorem neg_im (a : Cx K) : (-a).im = -a.im := rfl
@[simp] theorem sub_re (a b : Cx K) : (a - b).re = a.re - b.re := rfl
@[simp] theorem sub_im (a b : Cx K) : (a - b).im = a.im - b.im := rfl

attribute [local instance] Semiring.natCast Ring.intCast

instance : NatCast (Cx K) := ⟨fun n => ofK (n : K)⟩
instance : IntCast (Cx K) := ⟨fun n => ofK (n : K)⟩
instance {n : Nat} : OfNat (Cx K) n := ⟨ofK (OfNat.ofNat n)⟩
instance : SMul Nat (Cx K) := ⟨fun n a => (n : Cx K) * a⟩
instance : SMul Int (Cx K) := ⟨fun n a => (n : Cx K) * a⟩
instance : HPow (Cx K) Nat (Cx K) := ⟨npow⟩

@[simp] theorem zero_re : (0 : Cx K).re = 0 := rfl
@[simp] theorem zero_im : (0 : Cx K).im = 0 := rfl
@[simp] theorem one_re : (1 : Cx K).re = 1 := rfl
@[simp] theorem one_im : (1 : Cx K).im = 0 := rfl

instance : CommRing (Cx K) where
  natCast := inferInstance
  ofNat _ := inferInstance
  nsmul := inferInstance
  npow := inferInstance
  intCast := inferInstance
  zsmul := inferInstance
  add_zero a := by ext <;> simp only [add_re, add_im, zero_re, zero_im] <;> grind
  add_comm a b := by ext <;> simp only [add_re, add_im] <;> grind
  add_assoc a b c := by ext <;> simp only [add_re, add_im] <;> grind
  mul_assoc a b c := by ext <;> simp only [mul_re, mul_im] <;> grind
  mul_one a := by ext <;> simp only [mul_re, mul_im, one_re, one_im] <;> grind
  left_distrib a b c := by ext <;> simp only [mul_re, mul_im, add_re, add_im] <;> grind
  zero_mul a := by ext <;> simp only [mul_re, mul_im, zero_re, zero_im] <;> grind
  mul_comm a b := by ext <;> simp only [mul_re, mul_im] <;> grind
  one_mul a := by ext <;> simp only [mul_re, mul_im, one_re, one_im] <;> grind
  right_distrib a b c := by ext <;> simp only [mul_re, mul_im, add_re, add_im] <;> grind
  mul_zero a := by ext <;> simp only [mul_re, mul_im, zero_re, zero_im] <;> grind
  pow_zero a := rfl
  pow_succ a n := rfl
  ofNat_succ n := by
    ext
    · exact Semiring.ofNat_succ n
    · show (0 : K) = 0 + 0; grind
  ofNat_eq_natCast n := by
    ext
    · exact Semiring.ofNat_eq_natCast n
    · rfl
  neg_add_cancel a := by ext <;> simp only [add_re, add_im, neg_re, neg_im, zero_re, zero_im] <;> grind
  sub_eq_add_neg a b := by ext <;> simp only [add_re, add_im, neg_re, neg_im, sub_re, sub_im] <;> grind
  neg_zsmul i a := by
    have e : ((-i : Int) : K) = -(i : K) := Ring.intCast_neg i
    ext
    · show ((-i : Int) : K) * a.re - 0 * a.im = -((i : K) * a.re - 0 * a.im)
      rw [e]; grind
    · show ((-i : Int) : K) * a.im + 0 * a.re = -((i : K) * a.im + 0 * a.re)
      rw [e]; grind
  zsmul_natCast_eq_nsmul n a := by
    have e : ((n : Int) : K) = (n : K) := Ring.intCast_natCast n
    ext
    · show ((n : Int) : K) * a.re - 0 * a.im = (n : K) * a.re - 0 * a.im
      rw [e]
    · show ((n : Int) : K) * a.im + 0 * a.re = (n : K) * a.im + 0 * a.re
      rw [e]
  intCast_ofNat n := by
    ext
    · exact Ring.intCast_ofNat n
    · rfl
  intCast_neg i := by
    ext
    · exact Ring.intCast_neg i
    · show (0 : K) = -0; grind

/-- The complex conjugate. -/
def conj (a : Cx K) : Cx K := ⟨a.re, -a.im⟩

/-- The squared modulus `|a|^2`. -/
def normSq (a : Cx K) : K := a.re * a.re + a.im * a.im

theorem mul_conj (a : Cx K) : a * conj a = ofK (normSq a) := by
  ext
  · show a.re * a.re - a.im * -a.im = _; unfold ofK normSq; grind
  · show a.re * -a.im + a.im * a.re = 0; grind

theorem conj_mul (a b : Cx K) : conj (a * b) = conj a * conj b := by
  ext
  · show _ = a.re * b.re - -a.im * -b.im; simp only [conj, mul_re]; grind
  · show _ = a.re * -b.im + -a.im * b.re; simp only [conj, mul_im]; grind

theorem conj_pow (a : Cx K) (n : Nat) : conj (a ^ n) = conj a ^ n := by
  induction n with
  | zero =>
    rw [Semiring.pow_zero, Semiring.pow_zero]
    ext
    · rfl
    · show -(0 : K) = 0; grind
  | succ n ih => rw [Semiring.pow_succ, conj_mul, ih, Semiring.pow_succ]

theorem normSq_mul (a b : Cx K) : normSq (a * b) = normSq a * normSq b := by
  simp only [normSq, mul_re, mul_im]; grind

theorem normSq_pow (a : Cx K) (n : Nat) : normSq (a ^ n) = normSq a ^ n := by
  induction n with
  | zero => rw [Semiring.pow_zero, Semiring.pow_zero]; show (1 : K) * 1 + 0 * 0 = 1; grind
  | succ n ih => rw [Semiring.pow_succ, normSq_mul, ih, Semiring.pow_succ]

theorem gsum_re (f : Nat → Cx K) (n : Nat) : (gsum f n).re = gsum (fun k => (f k).re) n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [gsum, add_re, ih]

theorem gsum_im (f : Nat → Cx K) (n : Nat) : (gsum f n).im = gsum (fun k => (f k).im) n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [gsum, add_im, ih]

theorem ofK_add (a b : K) : ofK (a + b) = ofK a + ofK b := by
  ext
  · rfl
  · show (0 : K) = 0 + 0; grind

theorem ofK_mul (a b : K) : ofK (a * b) = ofK a * ofK b := by
  ext
  · show a * b = a * b - 0 * 0; grind
  · show (0 : K) = a * 0 + 0 * b; grind

theorem conj_ofK (a : K) : conj (ofK a) = ofK a := by
  ext
  · rfl
  · show -(0 : K) = 0; grind

theorem conj_gsum (f : Nat → Cx K) (n : Nat) : conj (gsum f n) = gsum (fun k => conj (f k)) n := by
  ext
  · rw [gsum_re]; show (gsum f n).re = _; rw [gsum_re]; rfl
  · rw [gsum_im]; show -(gsum f n).im = _; rw [gsum_im]
    induction n with
    | zero => show -(0 : K) = 0; grind
    | succ n ih => simp only [gsum]; rw [← ih]; show _ = _ + -(f n).im; grind

theorem count_eq (n : Nat) : count (Cx K) n = ofK (count K n) := by
  unfold count
  ext
  · rw [gsum_re]; rfl
  · rw [gsum_im]; exact gsum_zero n

end CxRing

/-! ### Over an ordered field -/

section CxField
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

theorem ksq_nonneg (a : K) : 0 ≤ a * a := by
  rcases Std.le_total (a := (0 : K)) (b := a) with h | h
  · exact OrderedRing.mul_nonneg h h
  · have := OrderedRing.mul_nonneg (a := -a) (b := -a) (by grind) (by grind)
    grind

theorem kmul_nonneg {a b : K} (ha : 0 ≤ a) (hb : 0 ≤ b) : 0 ≤ a * b := OrderedRing.mul_nonneg ha hb
omit [LawfulOrderLT K] in
theorem kmul_pos {a b : K} (ha : 0 < a) (hb : 0 < b) : 0 < a * b := OrderedRing.mul_pos ha hb

theorem normSq_nonneg (a : Cx K) : 0 ≤ normSq a := by
  have h1 := ksq_nonneg a.re
  have h2 := ksq_nonneg a.im
  unfold normSq; grind

theorem kne_zero_sq {a : K} (h : a ≠ 0) : 0 < a * a := by
  have h1 := ksq_nonneg a
  have h2 : a * a ≠ 0 := by grind
  grind

theorem normSq_pos {a : Cx K} (h : a ≠ 0) : 0 < normSq a := by
  have h1 := ksq_nonneg a.re
  have h2 := ksq_nonneg a.im
  unfold normSq
  by_cases hr : a.re = 0
  · have hi : a.im ≠ 0 := fun hi => h (by ext; exact hr; exact hi)
    have := kne_zero_sq hi; grind
  · have := kne_zero_sq hr; grind

/-- There are no zero divisors. -/
theorem eq_zero_of_mul {a b : Cx K} (ha : a ≠ 0) (h : a * b = 0) : b = 0 := by
  have hp := normSq_pos ha
  have h1 : normSq a * normSq b = 0 := by
    rw [← normSq_mul, h]; show (0 : K) * 0 + 0 * 0 = 0; grind
  apply Classical.byContradiction
  intro hb
  have := kmul_pos hp (normSq_pos hb)
  grind

/-- A nonnegative number with a power equal to one is one. -/
theorem kpow_eq_one {a : K} (h0 : 0 ≤ a) {n : Nat} (hn : 0 < n) (h : a ^ n = 1) : a = 1 := by
  obtain ⟨n, rfl⟩ : ∃ k, n = k + 1 := ⟨n - 1, by omega⟩
  clear hn
  have nonneg : ∀ k : Nat, 0 ≤ a ^ k := by
    intro k
    induction k with
    | zero => rw [Semiring.pow_zero]; grind
    | succ k ih => rw [Semiring.pow_succ]; exact kmul_nonneg ih h0
  have low : a < 1 → ∀ k : Nat, a ^ (k + 1) < 1 := by
    intro hl k
    induction k with
    | zero => rw [Semiring.pow_succ, Semiring.pow_zero]; grind
    | succ k ih =>
      rw [Semiring.pow_succ]
      have := kmul_nonneg (nonneg (k + 1)) (show 0 ≤ 1 - a by grind)
      grind
  have high : 1 < a → ∀ k : Nat, 1 < a ^ (k + 1) := by
    intro hl k
    induction k with
    | zero => rw [Semiring.pow_succ, Semiring.pow_zero]; grind
    | succ k ih =>
      rw [Semiring.pow_succ]
      have := kmul_pos (show 0 < a ^ (k + 1) by grind) (show 0 < a - 1 by grind)
      grind
  by_cases h1 : a < 1
  · have := low h1 n; grind
  · by_cases h2 : 1 < a
    · have := high h2 n; grind
    · grind

end CxField
end Cx

end ControlWaterbed
