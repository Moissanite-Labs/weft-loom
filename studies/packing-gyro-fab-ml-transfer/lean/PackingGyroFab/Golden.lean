import PackingGyroFab.Basic
/-
The ring `ℤ[φ]` with `φ² = φ + 1`, Fibonacci and Pell numbers, and how well fractions approximate
`φ`, `√2` and fractions themselves.
-/
namespace PackingGyroFab

/-! ## The ring `ℤ[φ]` -/

/-- The number `a + b φ` with whole `a`, `b`. -/
@[ext] structure ZPhi where
  a : Int
  b : Int
  deriving DecidableEq, Repr

namespace ZPhi

def phi : ZPhi := ⟨0, 1⟩
/-- Exchanges `φ` with the other root `1 - φ` of `x² = x + 1`. -/
def conj (x : ZPhi) : ZPhi := ⟨x.a + x.b, -x.b⟩
def norm (x : ZPhi) : Int := x.a * x.a + x.a * x.b - x.b * x.b

def pow (x : ZPhi) : Nat → ZPhi
  | 0 => ⟨1, 0⟩
  | n + 1 => ⟨(pow x n).a * x.a + (pow x n).b * x.b, (pow x n).a * x.b + (pow x n).b * x.a + (pow x n).b * x.b⟩

instance : Add ZPhi := ⟨fun x y => ⟨x.a + y.a, x.b + y.b⟩⟩
instance : Mul ZPhi := ⟨fun x y => ⟨x.a * y.a + x.b * y.b, x.a * y.b + x.b * y.a + x.b * y.b⟩⟩
instance : Neg ZPhi := ⟨fun x => ⟨-x.a, -x.b⟩⟩
instance : Sub ZPhi := ⟨fun x y => ⟨x.a - y.a, x.b - y.b⟩⟩
instance : NatCast ZPhi := ⟨fun n => ⟨n, 0⟩⟩
instance : IntCast ZPhi := ⟨fun n => ⟨n, 0⟩⟩
instance (n : Nat) : OfNat ZPhi n := ⟨⟨n, 0⟩⟩
instance : SMul Nat ZPhi := ⟨fun n x => (n : ZPhi) * x⟩
instance : SMul Int ZPhi := ⟨fun n x => (n : ZPhi) * x⟩
instance : HPow ZPhi Nat ZPhi := ⟨pow⟩

@[simp] theorem a_add (x y : ZPhi) : (x + y).a = x.a + y.a := rfl
@[simp] theorem b_add (x y : ZPhi) : (x + y).b = x.b + y.b := rfl
@[simp] theorem a_mul (x y : ZPhi) : (x * y).a = x.a * y.a + x.b * y.b := rfl
@[simp] theorem b_mul (x y : ZPhi) : (x * y).b = x.a * y.b + x.b * y.a + x.b * y.b := rfl
@[simp] theorem a_neg (x : ZPhi) : (-x).a = -x.a := rfl
@[simp] theorem b_neg (x : ZPhi) : (-x).b = -x.b := rfl
@[simp] theorem a_sub (x y : ZPhi) : (x - y).a = x.a - y.a := rfl
@[simp] theorem b_sub (x y : ZPhi) : (x - y).b = x.b - y.b := rfl
@[simp] theorem a_natCast (n : Nat) : (n : ZPhi).a = n := rfl
@[simp] theorem b_natCast (n : Nat) : (n : ZPhi).b = 0 := rfl
@[simp] theorem a_intCast (n : Int) : (n : ZPhi).a = n := rfl
@[simp] theorem b_intCast (n : Int) : (n : ZPhi).b = 0 := rfl
@[simp] theorem a_zero : (0 : ZPhi).a = 0 := rfl
@[simp] theorem b_zero : (0 : ZPhi).b = 0 := rfl
@[simp] theorem a_one : (1 : ZPhi).a = 1 := rfl
@[simp] theorem b_one : (1 : ZPhi).b = 0 := rfl

instance : Lean.Grind.CommRing ZPhi where
  nsmul := inferInstance
  zsmul := inferInstance
  npow := inferInstance
  add_zero x := by ext <;> simp
  add_comm x y := by ext <;> simp <;> grind
  add_assoc x y z := by ext <;> simp <;> grind
  mul_assoc x y z := by ext <;> simp <;> grind
  mul_one x := by ext <;> simp
  one_mul x := by ext <;> simp
  left_distrib x y z := by ext <;> simp <;> grind
  right_distrib x y z := by ext <;> simp <;> grind
  zero_mul x := by ext <;> simp
  mul_zero x := by ext <;> simp
  pow_zero x := rfl
  pow_succ x n := rfl
  ofNat_succ n := by ext <;> rfl
  neg_add_cancel x := by ext <;> simp <;> grind
  sub_eq_add_neg x y := by ext <;> simp <;> grind
  neg_zsmul i x := by
    show ((-i : Int) : ZPhi) * x = -((i : ZPhi) * x)
    ext <;> simp <;> grind
  zsmul_natCast_eq_nsmul n x := rfl
  intCast_neg i := by ext <;> simp
  mul_comm x y := by ext <;> simp <;> grind

theorem phi_sq : phi * phi = phi + 1 := by decide
theorem conj_mul (x y : ZPhi) : (x * y).conj = x.conj * y.conj := by ext <;> simp [conj] <;> grind
theorem conj_conj (x : ZPhi) : x.conj.conj = x := by ext <;> simp [conj] <;> omega
theorem mul_conj (x : ZPhi) : x * x.conj = (x.norm : ZPhi) := by ext <;> simp [conj, norm] <;> grind
theorem norm_mul (x y : ZPhi) : (x * y).norm = x.norm * y.norm := by simp [norm]; grind

/-- The norm vanishes only at zero: `φ` is not a fraction. -/
theorem norm_eq_zero {x : ZPhi} (h : x.norm = 0) : x = 0 := by
  have h1 : (((2 * x.a + x.b) * (2 * x.a + x.b) : Int) : Rat) = ((5 * (x.b * x.b) : Int) : Rat) :=
    Rat.intCast_inj.mpr (by unfold norm at h; grind)
  simp only [Rat.intCast_mul] at h1
  have h2 : x.b = 0 := by
    have := Nonsquare.no_root (d := 5) ((2 * x.a + x.b : Int) : Rat) (x.b : Rat) h1
    exact Rat.intCast_eq_zero_iff.mp this
  have h3 : x.a * x.a = 0 := by unfold norm at h; rw [h2] at h; grind
  have h4 : x.a = 0 := by rcases Int.mul_eq_zero.mp h3 with h | h <;> exact h
  ext
  · exact h4
  · exact h2

/-- A number of `ℤ[φ]` is invertible iff its norm is `1` or `-1`. -/
theorem unit_iff (x : ZPhi) : (∃ y, x * y = 1) ↔ x.norm = 1 ∨ x.norm = -1 := by
  constructor
  · rintro ⟨y, h⟩
    have h1 := norm_mul x y
    rw [h] at h1
    have h2 : x.norm.natAbs * y.norm.natAbs = 1 := by rw [← Int.natAbs_mul, ← h1]; rfl
    have h3 := Nat.eq_one_of_mul_eq_one_right h2
    omega
  · have h2 := mul_conj x
    rintro (h | h)
    · exact ⟨x.conj, by rw [h2, h]; rfl⟩
    · exact ⟨-x.conj, by rw [show x * -x.conj = -(x * x.conj) by grind, h2, h]; decide⟩

end ZPhi

/-! ## Fibonacci numbers -/

def fib : Nat → Int
  | 0 => 0
  | 1 => 1
  | n + 2 => fib n + fib (n + 1)

/-- `(-1)^n`. -/
def alt : Nat → Int
  | 0 => 1
  | n + 1 => -alt n

theorem fib_succ (n : Nat) : fib (n + 2) = fib n + fib (n + 1) := rfl

theorem alt_cases (n : Nat) : alt n = 1 ∨ alt n = -1 := by
  induction n with
  | zero => exact Or.inl rfl
  | succ n ih => simp only [alt]; omega

theorem alt_sq (n : Nat) : alt n * alt n = 1 := by rcases alt_cases n with h | h <;> rw [h] <;> rfl

theorem fib_nonneg (n : Nat) : 0 ≤ fib n ∧ 0 < fib (n + 1) := by
  induction n with
  | zero => decide
  | succ n ih => rw [fib_succ]; omega

theorem fib_pos {n : Nat} (h : 0 < n) : 0 < fib n := by
  cases n with
  | zero => omega
  | succ n => exact (fib_nonneg n).2

theorem fib_mono (n : Nat) : fib n ≤ fib (n + 1) := by
  cases n with
  | zero => decide
  | succ n => rw [fib_succ]; have := fib_nonneg n; omega

theorem fib_large (n : Nat) : (n : Int) ≤ fib (n + 1) := by
  induction n with
  | zero => decide
  | succ n ih =>
    rw [fib_succ]
    cases n with
    | zero => decide
    | succ n => have := (fib_nonneg n).2; omega

/-- Cassini: `F(n+2) F(n) - F(n+1)² = (-1)^(n+1)`. -/
theorem cassini (n : Nat) : fib (n + 2) * fib n - fib (n + 1) * fib (n + 1) = alt (n + 1) := by
  induction n with
  | zero => decide
  | succ n ih => simp only [fib_succ, alt] at *; grind

/-- The powers of `φ` are `F(n) + F(n+1) φ`. -/
theorem phi_pow (n : Nat) : ZPhi.phi ^ (n + 1) = ⟨fib n, fib (n + 1)⟩ := by
  induction n with
  | zero => decide
  | succ n ih =>
    rw [Lean.Grind.Semiring.pow_succ, ih]; ext
    · simp [ZPhi.phi]
    · simp [ZPhi.phi, fib_succ]

/-- `F(n) + F(n+1) φ` has norm `(-1)^(n+1)`. -/
theorem fib_unit_norm (n : Nat) : (⟨fib n, fib (n + 1)⟩ : ZPhi).norm = alt (n + 1) := by
  rw [← cassini, fib_succ]; simp only [ZPhi.norm]; grind

/-- The error of the approximation `F(n+1) / F(n)`: exactly `F(n+1) - F(n) φ = (1 - φ)^n`. -/
theorem fib_error (n : Nat) : (⟨fib (n + 1), -fib n⟩ : ZPhi) = ZPhi.phi.conj ^ n := by
  induction n with
  | zero => decide
  | succ n ih =>
    rw [Lean.Grind.Semiring.pow_succ, ← ih]; ext
    · simp [ZPhi.phi, ZPhi.conj, fib_succ]; omega
    · simp [ZPhi.phi, ZPhi.conj]; omega

/-- The same error in whole numbers only: `F(n+1)² - F(n+1) F(n) - F(n)² = (-1)^n`. -/
theorem fib_error_int (n : Nat) :
    fib (n + 1) * fib (n + 1) - fib (n + 1) * fib n - fib n * fib n = alt n := by
  have := cassini n; simp only [fib_succ, alt] at this; grind

/-! ## `φ` as a number of `ℚ(√5)` -/

/-- `(1 + √5) / 2`. -/
def golden : Quad 5 := ⟨1/2, 1/2⟩

theorem golden_sq : golden * golden = golden + 1 := by decide +kernel
theorem golden_bounds : (8/5 : Quad 5) < golden ∧ golden < 13/8 := by decide +kernel
theorem root_five : (Quad.root : Quad 5) = 2 * golden - 1 := by decide +kernel

/-- Places `ℤ[φ]` inside `ℚ(√5)`. -/
def ZPhi.val (x : ZPhi) : Quad 5 := x.a + x.b * golden

theorem ZPhi.val_add (x y : ZPhi) : (x + y).val = x.val + y.val := by
  simp only [val, a_add, b_add, Quad.intCast_add]; grind
theorem ZPhi.val_mul (x y : ZPhi) : (x * y).val = x.val * y.val := by
  have := golden_sq
  simp only [val, a_mul, b_mul, Quad.intCast_add, Quad.intCast_mul]; grind
theorem ZPhi.val_one : (1 : ZPhi).val = 1 := by decide +kernel
theorem ZPhi.val_pow (x : ZPhi) (n : Nat) : (x ^ n).val = x.val ^ n := by
  induction n with
  | zero => exact ZPhi.val_one
  | succ n ih => rw [Lean.Grind.Semiring.pow_succ, val_mul, ih, Lean.Grind.Semiring.pow_succ]

/-- The error `q θ - p`. -/
def err {d : Nat} (θ : Quad d) (p q : Int) : Quad d := (q : Quad d) * θ - (p : Quad d)

theorem conj_pow (n : Nat) : (1 - golden) ^ n = (alt n : Quad 5) * (golden - 1) ^ n := by
  induction n with
  | zero => decide +kernel
  | succ n ih =>
    rw [Lean.Grind.Semiring.pow_succ, ih, Lean.Grind.Semiring.pow_succ, alt, Quad.intCast_neg]; grind

theorem fib_error_val (n : Nat) : err golden (fib (n + 1)) (fib n) = -(alt n : Quad 5) * (golden - 1) ^ n := by
  have := congrArg ZPhi.val (fib_error n)
  rw [ZPhi.val_pow, show ZPhi.phi.conj.val = 1 - golden by decide +kernel, conj_pow] at this
  simp only [err, ZPhi.val, Quad.intCast_neg] at *; grind

theorem small_pow_pos (n : Nat) : 0 < (golden - 1) ^ n := Quad.pow_pos (by decide +kernel) n

/-- `|F(n) φ - F(n+1)| = (φ - 1)^n`, where `φ - 1 = 1/φ`. -/
theorem fib_error_abs (n : Nat) : Quad.abs (err golden (fib (n + 1)) (fib n)) = (golden - 1) ^ n := by
  have h := small_pow_pos n
  rw [fib_error_val]
  rcases alt_cases n with h1 | h1 <;> rw [h1]
  · rw [show (((1 : Int) : Quad 5)) = 1 from rfl]; unfold Quad.abs; grind
  · rw [Quad.intCast_neg, show (((1 : Int) : Quad 5)) = 1 from rfl]; unfold Quad.abs; grind

theorem inverse_pow (n : Nat) : (golden - 1) ^ n * golden ^ n = 1 := by
  induction n with
  | zero => decide +kernel
  | succ n ih =>
    have := golden_sq
    rw [Lean.Grind.Semiring.pow_succ, Lean.Grind.Semiring.pow_succ]; grind

/-- `|F(n) φ - F(n+1)| = φ^(-n)`, written without a negative power. -/
theorem fib_error_exact (n : Nat) : Quad.abs (err golden (fib (n + 1)) (fib n)) * golden ^ n = 1 := by
  rw [fib_error_abs, inverse_pow]

/-- Binet's formula. -/
theorem binet (n : Nat) : Quad.root * (fib n : Quad 5) = golden ^ n - (1 - golden) ^ n ∧
    Quad.root * (fib (n + 1) : Quad 5) = golden ^ (n + 1) - (1 - golden) ^ (n + 1) := by
  induction n with
  | zero => decide +kernel
  | succ n ih =>
    refine ⟨ih.2, ?_⟩
    have := golden_sq
    simp only [fib_succ, Quad.intCast_add, Lean.Grind.Semiring.pow_succ] at *; grind

/-! ## Fractions approximate `φ` badly

`q |q θ - p|` measures how well `p/q` approximates `θ`, relative to `1/q²`. -/

def miss {d : Nat} (θ : Quad d) (p q : Int) : Quad d := (q : Quad d) * Quad.abs (err θ p q)

theorem miss_nonneg {d : Nat} [Nonsquare d] (θ : Quad d) (p q : Int) (hq : 0 < q) : 0 ≤ miss θ p q :=
  Quad.mul_nonneg (by have := (Quad.intCast_lt (d := d)).mpr hq; have : ((0 : Int) : Quad d) = 0 := rfl; grind)
    (Quad.abs_nonneg _)

theorem one_le_abs {d : Nat} [Nonsquare d] {n : Int} (h : n ≠ 0) : (1 : Quad d) ≤ Quad.abs (n : Quad d) := by
  have h1 : ((1 : Int) : Quad d) = 1 := rfl
  rcases Quad.abs_eq (n : Quad d) with h2 | h2
  · have h3 := Quad.abs_nonneg (n : Quad d)
    have : (0 : Int) ≤ n := by rw [h2] at h3; exact Quad.intCast_le.mp h3
    rw [h2, ← h1]; exact Quad.intCast_le.mpr (by omega)
  · have h3 := Quad.abs_nonneg (n : Quad d)
    have : (0 : Int) ≤ -n := by
      rw [h2, ← Quad.intCast_neg] at h3; exact Quad.intCast_le.mp h3
    rw [h2, ← h1, ← Quad.intCast_neg]; exact Quad.intCast_le.mpr (by omega)

theorem abs_add_le {d : Nat} [Nonsquare d] {x y : Quad d} (hy : 0 ≤ y) : Quad.abs (x + y) ≤ Quad.abs x + y := by
  unfold Quad.abs; grind

/-- Common core: an error `e` whose product with the conjugate error is at least 1. -/
theorem miss_core {d : Nat} [Nonsquare d] {q e s c : Quad d} (hq : 0 < q) (he : 0 ≤ e) (hs : 0 ≤ s)
    (h : 1 ≤ e * (e + q * s)) (hc : q * e ≤ c) : q * q * (1 - c * s) ≤ c * c := by
  have h1 : 0 ≤ q * e := Quad.mul_nonneg (by grind) he
  have h2 : 0 ≤ (c - q * e) * (c + q * e) := Quad.mul_nonneg (by grind) (by grind)
  have h3 : 0 ≤ (q * q) * (e * (e + q * s) - 1) := Quad.mul_nonneg (Quad.mul_nonneg (by grind) (by grind)) (by grind)
  have h4 : 0 ≤ (q * q * s) * (c - q * e) :=
    Quad.mul_nonneg (Quad.mul_nonneg (Quad.mul_nonneg (by grind) (by grind)) hs) (by grind)
  grind

theorem abs_sub_le {d : Nat} [Nonsquare d] {x y : Quad d} (hy : 0 ≤ y) : Quad.abs (x - y) ≤ Quad.abs x + y := by
  unfold Quad.abs; grind

theorem intCast_pos {d : Nat} {q : Int} (hq : 0 < q) : (0 : Quad d) < q := (Quad.intCast_lt (a := 0)).mpr hq

theorem golden_conj_error (p q : Int) (hq : 0 < q) :
    1 ≤ Quad.abs (err golden p q) * (Quad.abs (err golden p q) + (q : Quad 5) * Quad.root) := by
  have h0 := intCast_pos (d := 5) hq
  have h1 : (⟨p, -q⟩ : ZPhi).norm ≠ 0 := fun h => by
    have := congrArg ZPhi.b (ZPhi.norm_eq_zero h); simp at this; omega
  have h2 := one_le_abs (d := 5) h1
  have h3 : (((⟨p, -q⟩ : ZPhi).norm : Int) : Quad 5) = err golden p q * (err golden p q - (q : Quad 5) * Quad.root) := by
    have := golden_sq
    simp only [err, ZPhi.norm, Quad.intCast_add, Quad.intCast_sub, Quad.intCast_mul, Quad.intCast_neg, root_five]; grind
  rw [h3, Quad.abs_mul] at h2
  have h4 := abs_sub_le (x := err golden p q) (Quad.mul_nonneg (Std.le_of_lt h0) (Std.le_of_lt Quad.root_pos))
  have h5 := Quad.mul_nonneg (Quad.abs_nonneg (err golden p q)) (Quad.sub_nonneg.mpr h4)
  grind

/-- No fraction comes closer to `φ` than `(2 - φ)/q²`, about `0.382/q²`. -/
theorem golden_floor (p q : Int) (hq : 0 < q) : 2 - golden ≤ miss golden p q := by
  have h0 := intCast_pos (d := 5) hq
  have h1 : (1 : Quad 5) ≤ (q : Quad 5) := (Quad.intCast_le (a := 1)).mpr hq
  have h2 := golden_conj_error p q hq
  have he := Quad.abs_nonneg (err golden p q)
  have hr := Quad.root_pos (d := 5)
  unfold miss
  generalize Quad.abs (err golden p q) = e at *
  generalize (q : Quad 5) = q at *
  rcases Classical.em (2 - golden ≤ q * e) with h | h
  · exact h
  · -- then `e (e + q √5) < (2 - φ) (2 - φ + √5) = 1`
    have h3 : (2 - golden) * (2 - golden + Quad.root) = 1 := by decide +kernel
    have h4 : 0 ≤ (q - 1) * e := Quad.mul_nonneg (by grind) he
    have h5 : 0 < (2 - golden - q * e) * (2 - golden + Quad.root) := Quad.mul_pos (by grind) (by decide +kernel)
    have h6 : 0 ≤ (q * e) * (2 - golden - e) := Quad.mul_nonneg (Quad.mul_nonneg (by grind) he) (by grind)
    have h7 : 0 ≤ ((q - 1) * e) * e := Quad.mul_nonneg h4 he
    grind

/-- The floor is reached at `2/1`, so the constant is the best one. -/
theorem golden_floor_sharp : miss golden 2 1 = 2 - golden := by decide +kernel

/-- Below `1/√5` only finitely many fractions are left: `q² (1 - c √5) ≤ c²`. -/
theorem golden_finitely_many {p q : Int} (hq : 0 < q) {c : Quad 5} (h : miss golden p q ≤ c) :
    (q : Quad 5) * (q : Quad 5) * (1 - c * Quad.root) ≤ c * c :=
  miss_core (intCast_pos hq) (Quad.abs_nonneg _) (Std.le_of_lt Quad.root_pos) (golden_conj_error p q hq) h

/-- The Fibonacci fractions reach the constant `1/√5` in the limit:
`√5 F(n) |F(n) φ - F(n+1)| = 1 - (-1)^n φ^(-2n)`. -/
theorem fib_miss (n : Nat) :
    Quad.root * miss golden (fib (n + 1)) (fib n) = 1 - (alt n : Quad 5) * ((golden - 1) ^ n * (golden - 1) ^ n) := by
  have h1 := (binet n).1
  have h2 := inverse_pow n
  rw [conj_pow] at h1
  unfold miss; rw [fib_error_abs]; grind

/-! ## Pell numbers and `√2` -/

/-- The fractions `1/1, 3/2, 7/5, 17/12, ...` as pairs, starting with `1/0`. -/
def pell : Nat → Int × Int
  | 0 => (1, 0)
  | n + 1 => ((pell n).1 + 2 * (pell n).2, (pell n).1 + (pell n).2)

theorem pell_norm (n : Nat) : (pell n).1 * (pell n).1 - 2 * ((pell n).2 * (pell n).2) = alt n := by
  induction n with
  | zero => decide
  | succ n ih => simp only [pell, alt]; grind

theorem pell_large (n : Nat) : 1 ≤ (pell n).1 ∧ (n : Int) ≤ (pell n).2 := by
  induction n with
  | zero => decide
  | succ n ih => simp only [pell]; omega

/-- `√2`. -/
def rootTwo : Quad 2 := Quad.root

theorem root_two_sq : rootTwo * rootTwo = 2 := by decide +kernel
theorem root_two_pos : 0 < rootTwo := by decide +kernel

/-- `(q √2 - p)(q √2 + p) = -(-1)^n` for the Pell fractions. -/
theorem pell_error (n : Nat) :
    err rootTwo (pell n).1 (pell n).2 * (((pell n).2 : Quad 2) * rootTwo + ((pell n).1 : Quad 2)) = -(alt n : Quad 2) := by
  have h := congrArg (Int.cast (R := Quad 2)) (pell_norm n)
  have := root_two_sq
  rw [show (2 : Int) * ((pell n).2 * (pell n).2) = (pell n).2 * (pell n).2 + (pell n).2 * (pell n).2 by omega] at h
  simp only [Quad.intCast_sub, Quad.intCast_mul, Quad.intCast_add] at h
  unfold err; grind

theorem alt_double (k : Nat) : alt (2 * k) = 1 := by
  induction k with
  | zero => rfl
  | succ k ih => rw [show 2 * (k + 1) = 2 * k + 1 + 1 by omega]; simp only [alt]; omega

/-- Every second Pell fraction comes closer to `√2` than `1/(2√2)`, relative to `1/q²`. -/
theorem pell_miss (k : Nat) (hk : 0 < k) :
    2 * rootTwo * miss rootTwo (pell (2 * k)).1 (pell (2 * k)).2 < 1 := by
  have h1 := pell_error (2 * k)
  have h2 := pell_large (2 * k)
  rw [alt_double, show (((1 : Int) : Quad 2)) = 1 from rfl] at h1
  have hp : (0 : Quad 2) < ((pell (2 * k)).1 : Quad 2) := intCast_pos (by omega)
  have hq : (0 : Quad 2) < ((pell (2 * k)).2 : Quad 2) := intCast_pos (by omega)
  unfold miss
  unfold err at *
  generalize ((pell (2 * k)).1 : Quad 2) = p at *
  generalize ((pell (2 * k)).2 : Quad 2) = q at *
  have h3 := Quad.mul_pos hq (root_two_pos)
  have h4 : q * rootTwo - p < 0 := by
    rcases Classical.em (q * rootTwo - p < 0) with h | h
    · exact h
    · have := Quad.mul_nonneg (x := q * rootTwo - p) (y := q * rootTwo + p) (by grind) (by grind); grind
  have h5 : Quad.abs (q * rootTwo - p) = p - q * rootTwo := by unfold Quad.abs; grind
  have h6 := Quad.mul_pos (x := p - q * rootTwo) (y := p - q * rootTwo) (by grind) (by grind)
  rw [h5]; grind

theorem root_two_conj_error (p q : Int) (hq : 0 < q) :
    1 ≤ Quad.abs (err rootTwo p q) * (Quad.abs (err rootTwo p q) + (q : Quad 2) * (2 * rootTwo)) := by
  have h0 := intCast_pos (d := 2) hq
  have h1 : p * p - 2 * (q * q) ≠ 0 := fun h => by
    have h1 : ((p * p : Int) : Rat) = ((2 * (q * q) : Int) : Rat) := Rat.intCast_inj.mpr (by omega)
    simp only [Rat.intCast_mul] at h1
    have := Rat.intCast_eq_zero_iff.mp (Nonsquare.no_root (d := 2) (p : Rat) (q : Rat) h1)
    omega
  have h2 := one_le_abs (d := 2) h1
  have h3 : ((p * p - 2 * (q * q) : Int) : Quad 2) =
      err rootTwo p q * (err rootTwo p q - (q : Quad 2) * (2 * rootTwo)) * -1 * -1 := by
    have := root_two_sq
    rw [show 2 * (q * q) = q * q + q * q by omega]
    simp only [err, Quad.intCast_add, Quad.intCast_sub, Quad.intCast_mul]; grind
  rw [h3] at h2
  have h4 : Quad.abs (err rootTwo p q * (err rootTwo p q - (q : Quad 2) * (2 * rootTwo)) * -1 * -1) =
      Quad.abs (err rootTwo p q) * Quad.abs (err rootTwo p q - (q : Quad 2) * (2 * rootTwo)) := by
    rw [← Quad.abs_mul]; congr 1; grind
  rw [h4] at h2
  have hr : 0 ≤ (q : Quad 2) * (2 * rootTwo) := Quad.mul_nonneg (Std.le_of_lt h0) (by decide +kernel)
  have h5 := Quad.mul_nonneg (Quad.abs_nonneg (err rootTwo p q)) (Quad.sub_nonneg.mpr (abs_sub_le (x := err rootTwo p q) hr))
  grind

/-- Below `1/(2√2)` only finitely many fractions are left for `√2`. -/
theorem root_two_finitely_many {p q : Int} (hq : 0 < q) {c : Quad 2} (h : miss rootTwo p q ≤ c) :
    (q : Quad 2) * (q : Quad 2) * (1 - c * (2 * rootTwo)) ≤ c * c :=
  miss_core (intCast_pos hq) (Quad.abs_nonneg _) (by decide +kernel) (root_two_conj_error p q hq) h

theorem golden_bound {q c : Quad 5} (hc : 0 < c) (h : 5 * (c * c) < 1) (h3 : q * q * (1 - c * Quad.root) ≤ c * c) :
    q * q * (1 - 5 * (c * c)) ≤ 2 * (c * c) := by
  have hr : (Quad.root : Quad 5) * Quad.root = 5 := by decide +kernel
  have h5 := Quad.mul_pos hc (Quad.root_pos (d := 5))
  have h4 : c * Quad.root < 1 := by
    rcases Classical.em (c * Quad.root < 1) with h | h
    · exact h
    · have h6 := Quad.mul_nonneg (x := c * Quad.root - 1) (y := c * Quad.root + 1) (by grind) (by grind)
      have h7 : (c * Quad.root - 1) * (c * Quad.root + 1) = 5 * (c * c) - 1 := by grind
      grind
  have h6 := Quad.mul_nonneg (Quad.sub_nonneg.mpr h3) (y := 1 + c * Quad.root) (by grind)
  have h7 := Quad.mul_nonneg (Quad.mul_nonneg (Std.le_of_lt hc) (Std.le_of_lt hc)) (y := 1 - c * Quad.root) (by grind)
  have h8 : (c * c - q * q * (1 - c * Quad.root)) * (1 + c * Quad.root) =
      c * c * (1 + c * Quad.root) - q * q * (1 - 5 * (c * c)) := by grind
  rw [h8] at h6; grind

/-- The two limit constants are `1/√5` and `1/(2√2)`. Any fraction `c` between them separates the numbers: `√2` has
arbitrarily late fractions within `c/q²`, while for `φ` the inequality `q² (1 - 5c²) ≤ 2c²` leaves finitely many. -/
theorem golden_versus_root_two {c : Rat} (hc : 0 < c) (h1 : 1 ≤ 8 * (c * c)) :
    (∀ m : Nat, ∃ p q : Int, (m : Int) < q ∧ miss rootTwo p q < Quad.ofRat c) ∧
    (5 * (c * c) < 1 → ∀ p q : Int, 0 < q → miss golden p q ≤ Quad.ofRat c →
      (q : Rat) * q * (1 - 5 * (c * c)) ≤ 2 * (c * c)) := by
  constructor
  · intro m
    have h2 := pell_large (2 * (m + 1))
    refine ⟨(pell (2 * (m + 1))).1, (pell (2 * (m + 1))).2, ?_, ?_⟩
    · omega
    · have h3 := pell_miss (m + 1) (by omega)
      have hc' : (0 : Quad 2) < Quad.ofRat c := Quad.ofRat_lt.mpr hc
      -- `(2 √2 c)² = 8 c² ≥ 1`
      have h4 : 1 ≤ 2 * rootTwo * Quad.ofRat c := by
        rcases Classical.em (1 ≤ 2 * rootTwo * Quad.ofRat c) with h | h
        · exact h
        · have h5 : (1 : Quad 2) ≤ 8 * (Quad.ofRat c * Quad.ofRat c) := by
            have := (Quad.ofRat_le (d := 2)).mpr h1
            rw [Quad.ofRat_mul, Quad.ofRat_mul] at this; exact this
          have h6 := Quad.mul_pos (by decide +kernel : 0 < 2 * rootTwo) hc'
          have h7 := Quad.mul_pos (x := 1 - 2 * rootTwo * Quad.ofRat c) (y := 1 + 2 * rootTwo * Quad.ofRat c)
            (by grind) (by grind)
          have h8 : (1 - 2 * rootTwo * Quad.ofRat c) * (1 + 2 * rootTwo * Quad.ofRat c) =
              1 - 8 * (Quad.ofRat c * Quad.ofRat c) := by have := root_two_sq; grind
          rw [h8] at h7; grind
      generalize miss rootTwo (pell (2 * (m + 1))).1 (pell (2 * (m + 1))).2 = e at *
      rcases Classical.em (e < Quad.ofRat c) with h | h
      · exact h
      · have := Quad.mul_nonneg (x := 2 * rootTwo) (by decide +kernel) (Quad.sub_nonneg.mpr (Std.not_lt.mp h))
        grind
  · intro h2 p q hq h
    have h3 := golden_finitely_many hq h
    have h4 := golden_bound (Quad.ofRat_lt.mpr hc) (by
      have := (Quad.ofRat_lt (d := 5)).mpr h2
      rw [Quad.ofRat_mul, Quad.ofRat_mul] at this; exact this) h3
    apply (Quad.ofRat_le (d := 5)).mp
    have e : (Quad.ofRat ((q : Rat) * q * (1 - 5 * (c * c))) : Quad 5) =
        (q : Quad 5) * (q : Quad 5) * (1 - 5 * (Quad.ofRat c * Quad.ofRat c)) := by
      rw [Quad.ofRat_mul, Quad.ofRat_mul, show Quad.ofRat (1 - 5 * (c * c)) = 1 - 5 * (Quad.ofRat c * Quad.ofRat c : Quad 5) by
        rw [← Quad.ofRat_mul]; ext
        · show (1 : Rat) - 5 * (c * c) = 1 - (5 * (c * c) + (5 : Nat) * (0 * 0)); grind
        · show (0 : Rat) = 0 - (5 * 0 + 0 * (c * c)); grind]; rfl
    have e' : (Quad.ofRat (2 * (c * c)) : Quad 5) = 2 * (Quad.ofRat c * Quad.ofRat c) := by
      rw [Quad.ofRat_mul, Quad.ofRat_mul]; rfl
    rw [e, e']; exact h4

/-- A fraction has no floor at all: `a/b` is hit exactly at `q = b`. -/
theorem fraction_has_no_floor {d : Nat} [Nonsquare d] (a b : Int) (hb : 0 < b) :
    miss (Quad.ofRat (a / b) : Quad d) a b = 0 := by
  have h1 : (b : Rat) ≠ 0 := fun h => by have := Rat.intCast_eq_zero_iff.mp h; omega
  have h2 : err (Quad.ofRat (a / b) : Quad d) a b = 0 := by
    unfold err; ext <;> simp <;> grind
  unfold miss; rw [h2, Quad.abs_of_nonneg (Std.le_refl _)]; grind

end PackingGyroFab
