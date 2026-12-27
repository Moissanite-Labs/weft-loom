/-
Exact rational order, powers and limits. Everything in this project imports only `Init`.
-/
namespace ControlWaterbed

/-! ### Rational order -/

theorem sq_nonneg (a : Rat) : 0 ≤ a * a := by
  rcases Rat.le_total (a := 0) (b := a) with h | h
  · exact Rat.mul_nonneg h h
  · have := Rat.mul_nonneg (a := -a) (b := -a) (by grind) (by grind)
    grind

theorem sq_pos {a : Rat} (h : a ≠ 0) : 0 < a * a := by
  have h1 := sq_nonneg a
  have h2 : a * a ≠ 0 := by grind
  grind

theorem lt_of_le_of_lt {a b c : Rat} (h : a ≤ b) (h' : b < c) : a < c := by grind
theorem lt_of_lt_of_le {a b c : Rat} (h : a < b) (h' : b ≤ c) : a < c := by grind

theorem mul_le_left {a b c : Rat} (h : a ≤ b) (hc : 0 ≤ c) : c * a ≤ c * b :=
  Rat.mul_le_mul_of_nonneg_left h hc

theorem mul_le_right {a b c : Rat} (h : a ≤ b) (hc : 0 ≤ c) : a * c ≤ b * c :=
  Rat.mul_le_mul_of_nonneg_right h hc

theorem mul_le_mul' {a b c d : Rat} (h : a ≤ b) (h' : c ≤ d) (hc : 0 ≤ c) (hb : 0 ≤ b) : a * c ≤ b * d :=
  Rat.le_trans (mul_le_right h hc) (mul_le_left h' hb)

theorem mul_lt_left {a b c : Rat} (h : a < b) (hc : 0 < c) : c * a < c * b :=
  Rat.mul_lt_mul_of_pos_left h hc

theorem div_mul_self {a b : Rat} (hb : 0 < b) : a / b * b = a := by grind

theorem div_pos {a b : Rat} (ha : 0 < a) (hb : 0 < b) : 0 < a / b := by
  rw [Rat.lt_div_iff hb]; grind

theorem div_nonneg {a b : Rat} (ha : 0 ≤ a) (hb : 0 < b) : 0 ≤ a / b := by
  apply Rat.not_lt.1; rw [Rat.div_lt_iff hb]; grind

theorem le_div_iff {a b c : Rat} (hb : 0 < b) : c ≤ a / b ↔ c * b ≤ a := by
  have h := Rat.div_lt_iff (a := a) (c := c) hb
  constructor <;> intro h1 <;> apply Rat.not_lt.1 <;> intro h2
  · exact Rat.not_le.2 (h.2 h2) h1
  · exact Rat.not_le.2 (h.1 h2) h1

theorem div_le_iff {a b c : Rat} (hb : 0 < b) : a / b ≤ c ↔ a ≤ c * b := by
  have h := Rat.lt_div_iff (a := c) (b := a) hb
  constructor <;> intro h1 <;> apply Rat.not_lt.1 <;> intro h2
  · exact Rat.not_le.2 (h.2 h2) h1
  · exact Rat.not_le.2 (h.1 h2) h1

theorem lt_of_sq_lt {a b : Rat} (hb : 0 ≤ b) (h : a * a < b * b) : a < b := by
  apply Rat.not_le.1
  intro hab
  exact Rat.not_le.2 h (mul_le_mul' hab hab hb (Rat.le_trans hb hab))

theorem le_of_sq_le {a b : Rat} (hb : 0 ≤ b) (h : a * a ≤ b * b) : a ≤ b := by
  apply Rat.not_lt.1
  intro hab
  have h1 := mul_lt_left hab (show 0 < a by grind)
  have h2 := mul_le_right (Rat.le_of_lt hab) hb
  grind

theorem sq_lt_iff {a b : Rat} (hb : 0 < b) : a * a < b * b ↔ -b < a ∧ a < b := by
  constructor
  · intro h
    have h1 := lt_of_sq_lt (a := -a) (Rat.le_of_lt hb) (by grind)
    exact ⟨by grind, lt_of_sq_lt (Rat.le_of_lt hb) h⟩
  · intro ⟨h1, h2⟩
    have := Rat.mul_pos (a := b - a) (b := b + a) (by grind) (by grind)
    grind

theorem abs_lt_of_sq {a b : Rat} (hb : 0 < b) (h : a * a < b * b) : -b < a ∧ a < b := (sq_lt_iff hb).1 h

theorem mul_pos_cancel {a b : Rat} (ha : 0 < a) (h : 0 < a * b) : 0 < b := by
  apply Rat.not_le.1
  intro hb
  have := mul_le_left hb (Rat.le_of_lt ha)
  grind

/-- The larger of two numbers. -/
def larger (a b : Rat) : Rat := if a ≤ b then b else a

theorem le_larger_left (a b : Rat) : a ≤ larger a b := by unfold larger; grind
theorem le_larger_right (a b : Rat) : b ≤ larger a b := by unfold larger; grind

/-- The smaller of two numbers. -/
def smaller (a b : Rat) : Rat := if a ≤ b then a else b

theorem smaller_le_left (a b : Rat) : smaller a b ≤ a := by unfold smaller; grind
theorem smaller_le_right (a b : Rat) : smaller a b ≤ b := by unfold smaller; grind
theorem smaller_pos {a b : Rat} (ha : 0 < a) (hb : 0 < b) : 0 < smaller a b := by unfold smaller; grind

/-! ### Powers -/

theorem pow_nonneg {a : Rat} (h : 0 ≤ a) (n : Nat) : 0 ≤ a ^ n := Rat.pow_nonneg h
theorem pow_pos {a : Rat} (h : 0 < a) (n : Nat) : 0 < a ^ n := Rat.pow_pos h

theorem pow_le_one {a : Rat} (h0 : 0 ≤ a) (h1 : a ≤ 1) (n : Nat) : a ^ n ≤ 1 := by
  induction n with
  | zero => rw [Rat.pow_zero]; exact Rat.le_refl
  | succ n ih =>
    rw [Rat.pow_succ]
    have := mul_le_mul' ih h1 h0 (by decide)
    grind

theorem one_le_pow {a : Rat} (h1 : 1 ≤ a) (n : Nat) : 1 ≤ a ^ n := by
  induction n with
  | zero => rw [Rat.pow_zero]; exact Rat.le_refl
  | succ n ih =>
    rw [Rat.pow_succ]
    have := mul_le_mul' ih h1 (by decide) (Rat.le_trans (by decide) ih)
    grind

theorem pow_add (a : Rat) (m n : Nat) : a ^ (m + n) = a ^ m * a ^ n := by
  induction n with
  | zero => rw [Nat.add_zero, Rat.pow_zero]; grind
  | succ n ih => rw [← Nat.add_assoc, Rat.pow_succ, ih, Rat.pow_succ]; grind

theorem mul_pow (a b : Rat) (n : Nat) : (a * b) ^ n = a ^ n * b ^ n := by
  induction n with
  | zero => simp only [Rat.pow_zero]; grind
  | succ n ih => rw [Rat.pow_succ, Rat.pow_succ, Rat.pow_succ, ih]; grind

theorem pow_le_pow_of_le_one {a : Rat} (h0 : 0 ≤ a) (h1 : a ≤ 1) {m n : Nat} (h : m ≤ n) : a ^ n ≤ a ^ m := by
  obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le h
  rw [pow_add]
  have := mul_le_left (pow_le_one h0 h1 k) (pow_nonneg h0 m)
  grind

/-- Bernoulli's inequality. -/
theorem bernoulli {d : Rat} (hd : 0 ≤ d) (n : Nat) : 1 + (n : Rat) * d ≤ (1 + d) ^ n := by
  induction n with
  | zero => rw [Rat.pow_zero]; simp; grind
  | succ n ih =>
    rw [Rat.pow_succ, Rat.natCast_add]
    have h1 := mul_le_right ih (show 0 ≤ 1 + d by grind)
    have h2 := Rat.mul_nonneg (Rat.mul_nonneg (Rat.natCast_nonneg (a := n)) hd) hd
    grind

/-- Every rational number lies below some natural number. -/
theorem exists_nat_gt (a : Rat) : ∃ n : Nat, a < (n : Rat) := by
  refine ⟨a.num.natAbs + 1, ?_⟩
  rw [Rat.lt_iff]
  have hd : (1 : Int) ≤ (a.den : Int) := by have := a.den_pos; omega
  have h1 := Int.mul_le_mul_of_nonneg_left hd (show (0 : Int) ≤ (a.num.natAbs : Int) + 1 by omega)
  show a.num * 1 < ((a.num.natAbs + 1 : Nat) : Int) * (a.den : Int)
  push_cast
  omega

/-- A factor above one grows beyond every bound. -/
theorem pow_unbounded {a : Rat} (ha : 1 < a) (b : Rat) : ∃ n : Nat, b < a ^ n := by
  obtain ⟨n, hn⟩ := exists_nat_gt (b / (a - 1))
  refine ⟨n, ?_⟩
  have h1 := (Rat.div_lt_iff (show 0 < a - 1 by grind)).1 hn
  have h2 := bernoulli (d := a - 1) (by grind) n
  have h3 : 1 + (a - 1) = a := by grind
  rw [h3] at h2
  grind

theorem pow_inv {a : Rat} (ha : a ≠ 0) (n : Nat) : (1 / a) ^ n * a ^ n = 1 := by
  rw [← mul_pow]
  have : 1 / a * a = 1 := by grind
  rw [this]
  induction n with
  | zero => rw [Rat.pow_zero]
  | succ n ih => rw [Rat.pow_succ, ih]; grind

/-- A factor in `[0, 1)` shrinks below every positive bound, and stays there. -/
theorem pow_small {a e : Rat} (h0 : 0 ≤ a) (h1 : a < 1) (he : 0 < e) :
    ∃ N : Nat, ∀ n, N ≤ n → a ^ n < e := by
  by_cases hz : a = 0
  · refine ⟨1, fun n hn => ?_⟩
    obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le hn
    rw [Nat.add_comm, Rat.pow_succ, hz, Rat.mul_zero]; exact he
  · have hp : 0 < a := by grind
    have h2 : 1 < 1 / a := by rw [Rat.lt_div_iff hp]; grind
    obtain ⟨N, hN⟩ := pow_unbounded h2 (1 / e)
    refine ⟨N, fun n hn => ?_⟩
    have h3 := pow_le_pow_of_le_one h0 (Rat.le_of_lt h1) hn
    have h4 := pow_inv hz N
    have h5 := (Rat.div_lt_iff he).1 hN
    have h6 := mul_lt_left h5 (pow_pos hp N)
    generalize a ^ n = u at *
    generalize a ^ N = v at *
    generalize (1 / a) ^ N = w at *
    have h7 : v * (w * e) = w * v * e := by grind
    rw [h7, h4] at h6
    grind

/-! ### Limits -/

/-- `x n` comes and stays within every positive distance of `l`. -/
def Tends (x : Nat → Rat) (l : Rat) : Prop := ∀ e, 0 < e → ∃ N, ∀ n, N ≤ n → -e < x n - l ∧ x n - l < e

theorem Tends.congr {x y : Nat → Rat} {l : Rat} (h : Tends x l) (e : ∀ n, x n = y n) : Tends y l := by
  have : x = y := funext e
  rwa [← this]

theorem tends_const (l : Rat) : Tends (fun _ => l) l := fun e he => ⟨0, fun _ _ => by grind⟩

theorem Tends.add {x y : Nat → Rat} {a b : Rat} (hx : Tends x a) (hy : Tends y b) :
    Tends (fun n => x n + y n) (a + b) := by
  intro e he
  obtain ⟨N, hN⟩ := hx (e / 2) (by grind)
  obtain ⟨M, hM⟩ := hy (e / 2) (by grind)
  refine ⟨N + M, fun n hn => ?_⟩
  have h1 := hN n (by omega)
  have h2 := hM n (by omega)
  grind

theorem Tends.mul_const {x : Nat → Rat} {a : Rat} (c : Rat) (hx : Tends x a) :
    Tends (fun n => c * x n) (c * a) := by
  intro e he
  by_cases hc : c = 0
  · refine ⟨0, fun n _ => ?_⟩
    simp only [hc, Rat.zero_mul]; grind
  · have hp : 0 < larger c (-c) := by unfold larger; grind
    obtain ⟨N, hN⟩ := hx (e / larger c (-c)) (div_pos he hp)
    refine ⟨N, fun n hn => ?_⟩
    obtain ⟨h1, h2⟩ := hN n hn
    have h3 := mul_lt_left h1 hp
    have h4 := mul_lt_left h2 hp
    have h5 : larger c (-c) * (e / larger c (-c)) = e := by grind
    have h6 : larger c (-c) = c ∨ larger c (-c) = -c := by unfold larger; grind
    rcases h6 with h6 | h6 <;> rw [h6] at h3 h4 h5 <;> grind

theorem Tends.sub {x y : Nat → Rat} {a b : Rat} (hx : Tends x a) (hy : Tends y b) :
    Tends (fun n => x n - y n) (a - b) :=
  ((hx.add (hy.mul_const (-1))).congr (fun n => by grind)) |> fun h => by
    have e : a + -1 * b = a - b := by grind
    rwa [e] at h

theorem Tends.shift {x : Nat → Rat} {a : Rat} (h : Tends x a) (k : Nat) : Tends (fun n => x (n + k)) a :=
  fun e he => let ⟨N, hN⟩ := h e he; ⟨N, fun n hn => hN (n + k) (by omega)⟩

theorem Tends.of_shift {x : Nat → Rat} {a : Rat} {k : Nat} (h : Tends (fun n => x (n + k)) a) : Tends x a :=
  fun e he => let ⟨N, hN⟩ := h e he; ⟨N + k, fun n hn => by
    have := hN (n - k) (by omega)
    simp only [Nat.sub_add_cancel (show k ≤ n by omega)] at this
    exact this⟩

/-- A sequence squeezed by one that tends to zero. -/
theorem tends_of_abs_le {x y : Nat → Rat} (hy : Tends y 0) (h : ∀ n, -y n ≤ x n ∧ x n ≤ y n) : Tends x 0 := by
  intro e he
  obtain ⟨N, hN⟩ := hy e he
  exact ⟨N, fun n hn => by have := hN n hn; have := h n; grind⟩

/-- If the squares tend to zero, so do the numbers. -/
theorem tends_of_sq_le {x y : Nat → Rat} (hy : Tends y 0) (h : ∀ n, x n * x n ≤ y n) : Tends x 0 := by
  intro e he
  obtain ⟨N, hN⟩ := hy (e * e) (Rat.mul_pos he he)
  refine ⟨N, fun n hn => ?_⟩
  have h1 := hN n hn
  have h2 := h n
  have := (sq_lt_iff (a := x n) he).1 (by grind)
  grind

theorem tends_geometric {c a : Rat} (h0 : 0 ≤ a) (h1 : a < 1) : Tends (fun n : Nat => c * a ^ n) 0 := by
  have : Tends (fun n : Nat => a ^ n) 0 := by
    intro e he
    obtain ⟨N, hN⟩ := pow_small h0 h1 he
    exact ⟨N, fun n hn => by have := hN n hn; have := pow_nonneg h0 n; grind⟩
  have h := this.mul_const c
  have e : c * 0 = 0 := by grind
  rwa [e] at h

theorem mul_small {a b s : Rat} (h1 : -s < a ∧ a < s) (h2 : -s < b ∧ b < s) : -(s * s) < a * b ∧ a * b < s * s := by
  have h5 := Rat.mul_pos (a := s - a) (b := s + b) (by grind) (by grind)
  have h6 := Rat.mul_pos (a := s + a) (b := s - b) (by grind) (by grind)
  have h7 := Rat.mul_pos (a := s + a) (b := s + b) (by grind) (by grind)
  have h8 := Rat.mul_pos (a := s - a) (b := s - b) (by grind) (by grind)
  clear h1 h2
  exact ⟨by clear h5 h6; grind, by clear h7 h8; grind⟩

theorem Tends.mul_zero {x y : Nat → Rat} (hx : Tends x 0) (hy : Tends y 0) : Tends (fun n => x n * y n) 0 := by
  intro e he
  have hs : 0 < smaller e 1 := smaller_pos he (by decide)
  obtain ⟨N, hN⟩ := hx (smaller e 1) hs
  obtain ⟨M, hM⟩ := hy (smaller e 1) hs
  refine ⟨N + M, fun n hn => ?_⟩
  have h1 := hN n (by omega)
  have h2 := hM n (by omega)
  have h3 := mul_small (a := x n) (b := y n) (s := smaller e 1) (by grind) (by grind)
  have h4 : smaller e 1 * smaller e 1 ≤ smaller e 1 * 1 :=
    mul_le_left (smaller_le_right e 1) (Rat.le_of_lt hs)
  have h5 := smaller_le_left e 1
  clear hN hM h1 h2
  grind

theorem Tends.not_lt {x : Nat → Rat} {a b : Rat} (ha : Tends x a) (hb : Tends x b) : ¬ a < b := by
  intro h
  obtain ⟨N, hN⟩ := ha ((b - a) / 2) (by grind)
  obtain ⟨M, hM⟩ := hb ((b - a) / 2) (by grind)
  have h1 := hN (N + M) (by omega)
  have h2 := hM (N + M) (by omega)
  clear hN hM
  grind

theorem Tends.unique {x : Nat → Rat} {a b : Rat} (ha : Tends x a) (hb : Tends x b) : a = b := by
  have h1 := ha.not_lt hb
  have h2 := hb.not_lt ha
  grind

/-- A sequence that keeps a square of at least `c > 0` infinitely often does not tend to zero. -/
theorem not_tends_zero {x : Nat → Rat} {c : Rat} (hc : 0 < c) (h : ∀ N, ∃ n, N ≤ n ∧ c ≤ x n) :
    ¬ Tends x 0 := by
  intro ht
  obtain ⟨N, hN⟩ := ht c hc
  obtain ⟨n, hn, hx⟩ := h N
  have := hN n hn
  grind

end ControlWaterbed
