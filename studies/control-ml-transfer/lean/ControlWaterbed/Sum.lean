import ControlWaterbed.Rational
/-
Finite sums of rational numbers.
-/
namespace ControlWaterbed

/-! ### Finite sums -/

/-- Sum over `Fin n`. -/
def sum : {n : Nat} → (Fin n → Rat) → Rat
  | 0, _ => 0
  | _ + 1, f => f 0 + sum fun i => f i.succ

/-- Sum of `f 0, ..., f (n - 1)`. -/
def psum (f : Nat → Rat) : Nat → Rat
  | 0 => 0
  | n + 1 => psum f n + f n

section Sum
variable {n m : Nat}

theorem sum_zero : sum (fun _ : Fin n => 0) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [sum, ih]; grind

theorem sum_add (f g : Fin n → Rat) : sum (fun i => f i + g i) = sum f + sum g := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum, ih]; grind

theorem sum_mul_left (c : Rat) (f : Fin n → Rat) : sum (fun i => c * f i) = c * sum f := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum, ih]; grind

theorem sum_mul_right (c : Rat) (f : Fin n → Rat) : sum (fun i => f i * c) = sum f * c := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum, ih]; grind

theorem sum_sub (f g : Fin n → Rat) : sum (fun i => f i - g i) = sum f - sum g := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum, ih]; grind

theorem sum_neg (f : Fin n → Rat) : sum (fun i => -f i) = -sum f := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum, ih]; grind

theorem sum_congr {f g : Fin n → Rat} (h : ∀ i, f i = g i) : sum f = sum g := by rw [funext h]

theorem sum_comm (f : Fin n → Fin m → Rat) : sum (fun i => sum (f i)) = sum fun j => sum fun i => f i j := by
  induction n with
  | zero => simp only [sum, sum_zero]
  | succ n ih => simp only [sum, ih, sum_add]

theorem sum_nonneg {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) : 0 ≤ sum f := by
  induction n with
  | zero => exact Rat.le_refl
  | succ n ih => have := h 0; have := ih fun i => h i.succ; simp only [sum]; grind

theorem sum_le {f g : Fin n → Rat} (h : ∀ i, f i ≤ g i) : sum f ≤ sum g := by
  have := sum_nonneg (f := fun i => g i - f i) fun i => by have := h i; grind
  rw [sum_sub] at this; grind

theorem term_le_sum {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) (i : Fin n) : f i ≤ sum f := by
  induction n with
  | zero => exact i.elim0
  | succ n ih =>
    simp only [sum]
    have h0 := h 0
    have h1 := sum_nonneg fun i => h i.succ
    refine Fin.cases ?_ (fun j => ?_) i
    · grind
    · have := ih (fun i => h i.succ) j; grind

/-- Picking one term. -/
theorem sum_pick (i : Fin n) (f : Fin n → Rat) : sum (fun j => (if i = j then 1 else 0) * f j) = f i := by
  induction n with
  | zero => exact i.elim0
  | succ n ih =>
    simp only [sum]
    revert i
    refine Fin.cases ?_ (fun k => ?_)
    · have : ∀ j : Fin n, (if (0 : Fin (n + 1)) = j.succ then (1 : Rat) else 0) * f j.succ = 0 := by
        intro j; rw [ite_eq_right (Fin.succ_ne_zero j).symm]; grind
      rw [sum_congr this, sum_zero, ite_eq_left rfl]; grind
    · have : ∀ j : Fin n, (if k.succ = j.succ then (1 : Rat) else 0) * f j.succ
          = (if k = j then 1 else 0) * f j.succ := by
        intro j; simp only [Fin.succ_inj]
      rw [sum_congr this, ih k (fun j => f j.succ), ite_eq_right (Fin.succ_ne_zero k)]; grind

theorem psum_congr {f g : Nat → Rat} {n : Nat} (h : ∀ k, k < n → f k = g k) : psum f n = psum g n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [psum]; rw [ih fun k hk => h k (by omega), h n (by omega)]

theorem psum_add (f g : Nat → Rat) (n : Nat) : psum (fun k => f k + g k) n = psum f n + psum g n := by
  induction n with
  | zero => simp only [psum]; grind
  | succ n ih => simp only [psum, ih]; grind

theorem psum_sub (f g : Nat → Rat) (n : Nat) : psum (fun k => f k - g k) n = psum f n - psum g n := by
  induction n with
  | zero => simp only [psum]; grind
  | succ n ih => simp only [psum, ih]; grind

theorem psum_mul_left (c : Rat) (f : Nat → Rat) (n : Nat) : psum (fun k => c * f k) n = c * psum f n := by
  induction n with
  | zero => simp only [psum]; grind
  | succ n ih => simp only [psum, ih]; grind

theorem psum_const (c : Rat) (n : Nat) : psum (fun _ => c) n = n * c := by
  induction n with
  | zero => simp only [psum]; simp
  | succ n ih => simp only [psum, ih, Rat.natCast_add]; have : ((1 : Nat) : Rat) = 1 := rfl; grind

theorem psum_nonneg {f : Nat → Rat} {n : Nat} (h : ∀ k, k < n → 0 ≤ f k) : 0 ≤ psum f n := by
  induction n with
  | zero => exact Rat.le_refl
  | succ n ih => have := h n (by omega); have := ih fun k hk => h k (by omega); simp only [psum]; grind

theorem psum_le {f g : Nat → Rat} {n : Nat} (h : ∀ k, k < n → f k ≤ g k) : psum f n ≤ psum g n := by
  have := psum_nonneg (f := fun k => g k - f k) (n := n) fun k hk => by have := h k hk; grind
  rw [psum_sub] at this; grind

theorem term_le_psum {f : Nat → Rat} {n k : Nat} (h : ∀ j, j < n → 0 ≤ f j) (hk : k < n) : f k ≤ psum f n := by
  induction n with
  | zero => omega
  | succ n ih =>
    simp only [psum]
    have h1 := h n (by omega)
    have h2 := psum_nonneg fun j (hj : j < n) => h j (by omega)
    by_cases e : k = n
    · rw [e]; grind
    · have := ih (fun j hj => h j (by omega)) (by omega); grind

theorem psum_split (f : Nat → Rat) (n k : Nat) : psum f (n + k) = psum f n + psum (fun j => f (n + j)) k := by
  induction k with
  | zero => simp only [psum, Nat.add_zero]; grind
  | succ k ih => rw [← Nat.add_assoc]; simp only [psum, ih]; grind

theorem psum_head (f : Nat → Rat) (n : Nat) : psum f (n + 1) = f 0 + psum (fun k => f (k + 1)) n := by
  induction n with
  | zero => simp only [psum]; grind
  | succ n ih => rw [psum, ih, psum]; grind

theorem sum_psum (f : Fin n → Nat → Rat) (k : Nat) : sum (fun i => psum (f i) k) = psum (fun j => sum fun i => f i j) k := by
  induction k with
  | zero => simp only [psum, sum_zero]
  | succ k ih => simp only [psum, sum_add, ih]

/-- Reversing the order of a sum. -/
theorem psum_reverse (f : Nat → Rat) (n : Nat) : psum (fun k => f (n - 1 - k)) n = psum f n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [psum_head, psum, ← ih]
    have : psum (fun k => f (n + 1 - 1 - (k + 1))) n = psum (fun k => f (n - 1 - k)) n :=
      psum_congr fun k _ => by congr 1; omega
    rw [this]; simp only [Nat.add_sub_cancel, Nat.sub_zero]; grind

/-- The geometric sum. -/
theorem geometric (r : Rat) (n : Nat) : (1 - r) * psum (fun k => r ^ k) n = 1 - r ^ n := by
  induction n with
  | zero => simp only [psum, Rat.pow_zero]; grind
  | succ n ih => simp only [psum, Rat.pow_succ]; grind

end Sum

end ControlWaterbed
