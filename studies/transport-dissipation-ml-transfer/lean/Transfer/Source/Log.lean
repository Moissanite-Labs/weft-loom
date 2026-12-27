import Transfer.Source.Basic
/-
The natural logarithm without real numbers. For a fraction `q`, the number `(1 + q/n)^n` climbs to `exp q`, so
`q <= ln x` says that all these numbers stay at or below `x`. This is taken as the definition. The theorems show
that it behaves like the logarithm: consistent, additive, and determined up to any positive error.
-/
namespace EqTransport

/-- `q <= ln x`. -/
def LogGe (x q : Rat) : Prop := ∀ n : Nat, 0 < (n : Rat) + q → (1 + q / n) ^ n ≤ x

/-- `ln x <= q`, stated as `-q <= ln (1/x)`. -/
def LogLe (x q : Rat) : Prop := LogGe (1 / x) (-q)

theorem natCast_pos {n : Nat} (h : 0 < n) : (0 : Rat) < n := by
  have : ((0 : Nat) : Rat) < (n : Rat) := Rat.natCast_lt_natCast.2 h
  simpa using this

theorem one_pow (n : Nat) : (1 : Rat) ^ n = 1 :=
  Rat.le_antisymm (pow_le_one (by decide) Rat.le_refl n) (one_le_pow Rat.le_refl n)

theorem LogGe.one_le {x q : Rat} (h : LogGe x q) (hq : 0 ≤ q) : 1 ≤ x := by
  have h1 := h 1 (by have : ((1 : Nat) : Rat) = 1 := rfl; grind)
  rw [show (1 : Nat) = 0 + 1 from rfl, Rat.pow_succ, Rat.pow_zero] at h1
  have : ((0 + 1 : Nat) : Rat) = 1 := rfl
  rw [this] at h1; grind

theorem logGe_zero {x : Rat} (h : 1 ≤ x) : LogGe x 0 := by
  intro n _
  rw [show (1 : Rat) + 0 / (n : Rat) = 1 by grind, one_pow]; exact h

/-- A smaller number is still a lower bound. -/
theorem LogGe.mono {x p q : Rat} (h : LogGe x q) (hpq : p ≤ q) : LogGe x p := by
  intro n hn
  have h1 := h n (by grind)
  refine Rat.le_trans (pow_le_pow_left ?_ ?_ n) h1
  all_goals
    by_cases h0 : (n : Rat) = 0
    · rw [h0]; grind
    · have hp : (0 : Rat) < n := by have := Rat.natCast_nonneg (a := n); grind
      first
        | have h2 := div_nonneg (a := (n : Rat) + p) (by grind) hp; grind
        | have h2 := div_nonneg (a := q - p) (by grind) hp; grind

theorem LogLe.mono {x p q : Rat} (h : LogLe x p) (hpq : p ≤ q) : LogLe x q :=
  LogGe.mono h (by grind)

/-- Lower bounds add when numbers are multiplied (for bounds of equal sign). -/
theorem LogGe.mul {x y p q : Rat} (hx : LogGe x p) (hy : LogGe y q)
    (h : (0 ≤ p ∧ 0 ≤ q) ∨ (p ≤ 0 ∧ q ≤ 0)) : LogGe (x * y) (p + q) := by
  intro n hn
  rcases Nat.eq_zero_or_pos n with rfl | h0
  · have hz : ((0 : Nat) : Rat) = 0 := rfl
    rw [hz] at hn
    have hs : 0 ≤ p ∧ 0 ≤ q := by grind
    have h1 := hx.one_le hs.1
    have h2 := hy.one_le hs.2
    rw [Rat.pow_zero]
    have := mul_le_mul' h1 h2 (by decide) (by grind)
    grind
  · have hp := natCast_pos h0
    have hnp : 0 < (n : Rat) + p := by grind
    have hnq : 0 < (n : Rat) + q := by grind
    have h1 := hx n hnp
    have h2 := hy n hnq
    have e1 : 1 + p / n = ((n : Rat) + p) / n := by grind
    have e2 : 1 + q / n = ((n : Rat) + q) / n := by grind
    have p1 : 0 < 1 + p / n := by rw [e1]; exact div_pos hnp hp
    have p2 : 0 < 1 + q / n := by rw [e2]; exact div_pos hnq hp
    have hpq : 0 ≤ p / n * (q / n) := by
      rcases h with ⟨a, b⟩ | ⟨a, b⟩
      · exact Rat.mul_nonneg (div_nonneg a hp) (div_nonneg b hp)
      · have := Rat.mul_nonneg (div_nonneg (show 0 ≤ -p by grind) hp) (div_nonneg (show 0 ≤ -q by grind) hp)
        grind
    have h3 : 1 + (p + q) / n ≤ (1 + p / n) * (1 + q / n) := by grind
    have h4 : 0 ≤ 1 + (p + q) / n := by
      have : 1 + (p + q) / n = ((n : Rat) + (p + q)) / n := by grind
      rw [this]; exact div_nonneg (by grind) hp
    refine Rat.le_trans (pow_le_pow_left h4 h3 n) ?_
    rw [mul_pow]
    exact mul_le_mul' h1 h2 (Rat.pow_nonneg (Rat.le_of_lt p2))
      (Rat.le_trans (Rat.pow_nonneg (Rat.le_of_lt p1)) h1)

theorem LogLe.mul {x y p q : Rat} (hx : LogLe x p) (hy : LogLe y q) (hp : 0 ≤ p) (hq : 0 ≤ q) :
    LogLe (x * y) (p + q) := by
  have h := LogGe.mul hx hy (.inr ⟨by grind, by grind⟩)
  unfold LogLe
  rwa [show 1 / (x * y) = 1 / x * (1 / y) by grind, show -(p + q) = -p + -q by grind]

/-! ### The two bounds used for dissipation -/

theorem pow_ratio {s : Rat} (hs : 0 ≤ s) (k : Nat) (hk : (k : Rat) * s ≤ 1) :
    (1 + 2 * s) ^ k * (1 - (k : Rat) * s) ≤ 1 + (k : Rat) * s := by
  induction k with
  | zero => rw [Rat.pow_zero]; have : ((0 : Nat) : Rat) = 0 := rfl; rw [this]; grind
  | succ k ih =>
    rw [Rat.natCast_add] at hk ⊢
    have h1 : ((1 : Nat) : Rat) = 1 := rfl
    rw [h1] at hk ⊢
    have ha : 0 ≤ (k : Rat) * s := Rat.mul_nonneg Rat.natCast_nonneg hs
    have ea : ((k : Rat) + 1) * s = (k : Rat) * s + s := by grind
    have h2 := ih (by grind)
    rw [Rat.pow_succ]
    rw [ea] at hk ⊢
    generalize (k : Rat) * s = a at *
    by_cases hz : a = 1
    · have : s = 0 := by grind
      subst this
      have : (1 + 2 * (0 : Rat)) ^ k = 1 := by rw [show 1 + 2 * (0 : Rat) = 1 by grind, one_pow]
      rw [this]; grind
    · have hd : 0 < 1 - a := by grind
      refine Rat.le_of_mul_le_mul_right ?_ hd
      have hb : 0 ≤ 1 - (a + s) := by grind
      have h3 := mul_le_right h2 (Rat.mul_nonneg (show 0 ≤ 1 + 2 * s by grind) hb)
      have h4 := Rat.mul_nonneg hs hs
      have h5 := Rat.mul_nonneg (Rat.mul_nonneg ha ha) hs
      have h6 := Rat.mul_nonneg (Rat.mul_nonneg ha hs) hs
      grind

/-- **The bound behind algebraic dissipation:** `2 (x-1)/(x+1) <= ln x` for `x >= 1`. -/
theorem logGe_two {x : Rat} (hx : 1 ≤ x) : LogGe x (2 * (x - 1) / (x + 1)) := by
  intro n hn
  rcases Nat.eq_zero_or_pos n with rfl | h0
  · rw [Rat.pow_zero]; exact hx
  · have hp := natCast_pos h0
    have hz : 0 ≤ (x - 1) / (x + 1) := div_nonneg (by grind) (by grind)
    have h1 := pow_ratio (div_nonneg hz hp) n (by
      have : (n : Rat) * ((x - 1) / (x + 1) / n) = (x - 1) / (x + 1) := by grind
      rw [this, div_le_iff (by grind)]; grind)
    rw [show (n : Rat) * ((x - 1) / (x + 1) / n) = (x - 1) / (x + 1) by grind,
      show 2 * ((x - 1) / (x + 1) / n) = 2 * (x - 1) / (x + 1) / n by grind] at h1
    have h2 : 1 - (x - 1) / (x + 1) = 2 / (x + 1) := by grind
    have h3 : 1 + (x - 1) / (x + 1) = x * (2 / (x + 1)) := by grind
    rw [h2, h3] at h1
    exact Rat.le_of_mul_le_mul_right h1 (div_pos (by decide) (by grind))

/-- The tangent bound `1 - 1/x <= ln x`. -/
theorem logGe_tangent {x : Rat} (hx : 1 ≤ x) : LogGe x (1 - 1 / x) := by
  refine (logGe_two hx).mono ?_
  rw [le_div_iff (by grind)]
  have h1 : (1 - 1 / x) * (x + 1) = x - 1 / x := by grind
  have h2 : 1 / x * x = 1 := div_mul_self (by grind)
  have h3 := sq_nonneg (x - 1)
  rw [h1]
  refine Rat.le_of_mul_le_mul_right (c := x) ?_ (by grind)
  grind

/-- The tangent bound `ln x <= x - 1`. -/
theorem logLe_tangent {x : Rat} (hx : 1 ≤ x) : LogLe x (x - 1) := by
  intro n hn
  rcases Nat.eq_zero_or_pos n with rfl | h0
  · have : ((0 : Nat) : Rat) = 0 := rfl
    rw [this] at hn; grind
  · have hp := natCast_pos h0
    have hd : 0 ≤ (x - 1) / n := div_nonneg (by grind) hp
    have h1 := bernoulli hd n
    rw [show (n : Rat) * ((x - 1) / n) = x - 1 by grind] at h1
    have hb : 0 ≤ 1 + -(x - 1) / (n : Rat) := by
      have : 1 + -(x - 1) / (n : Rat) = ((n : Rat) + -(x - 1)) / n := by grind
      rw [this]; exact div_nonneg (by grind) hp
    have h2 : (1 + -(x - 1) / (n : Rat)) * (1 + (x - 1) / n) ≤ 1 := by
      have := sq_nonneg ((x - 1) / (n : Rat)); grind
    have h3 := pow_le_one (Rat.mul_nonneg hb (by grind)) h2 n
    rw [mul_pow] at h3
    have h4 := mul_le_left h1 (Rat.pow_nonneg (n := n) hb)
    rw [le_div_iff (by grind)]
    grind

/-! ### It is one number -/

/-- **Consistency:** no lower bound exceeds an upper bound. -/
theorem log_consistent {x p q : Rat} (hx : 0 < x) (hp : LogGe x p) (hq : LogLe x q) : p ≤ q := by
  apply Rat.not_lt.1
  intro h
  obtain ⟨n, hn⟩ := exists_nat_gt (max (max (-p) q) (max (p * q / (p - q)) 1))
  have n1 : -p < n := by grind
  have n2 : q < n := by grind
  have n3 : p * q / (p - q) < n := by grind
  have n4 : (1 : Rat) < n := by grind
  have n0 : 0 < n := by
    rcases Nat.eq_zero_or_pos n with rfl | h0
    · have : ((0 : Nat) : Rat) = 0 := rfl
      rw [this] at n4; grind
    · exact h0
  have hpos : (0 : Rat) < n := by grind
  have h1 := hp n (by grind)
  have h2 := hq n (by grind)
  rw [div_lt_iff (by grind)] at n3
  have a1 : 0 < 1 + p / (n : Rat) := by
    rw [show 1 + p / (n : Rat) = ((n : Rat) + p) / n by grind]; exact div_pos (by grind) hpos
  have a2 : 0 < 1 + -q / (n : Rat) := by
    rw [show 1 + -q / (n : Rat) = ((n : Rat) + -q) / n by grind]; exact div_pos (by grind) hpos
  have h3 : 1 < (1 + p / (n : Rat)) * (1 + -q / (n : Rat)) := by
    have e : (1 + p / (n : Rat)) * (1 + -q / (n : Rat)) - 1 = ((n : Rat) * (p - q) - p * q) / (n * n) := by
      grind
    have := div_pos (a := (n : Rat) * (p - q) - p * q) (by grind) (Rat.mul_pos hpos hpos)
    grind
  have h4 := pow_lt_pow_left (by decide) h3 n0
  rw [one_pow, mul_pow] at h4
  have h5 := mul_le_mul' h1 h2 (Rat.pow_nonneg (n := n) (Rat.le_of_lt a2)) (Rat.le_of_lt hx)
  have h6 : x * (1 / x) = 1 := by grind
  grind

/-- **Precision:** the bounds leave no gap of positive size. -/
theorem log_gap {x e : Rat} (hx : 1 ≤ x) (he : 0 < e) :
    ∃ p q, 0 ≤ p ∧ LogGe x p ∧ LogLe x q ∧ q - p < e := by
  obtain ⟨N, hN⟩ := exists_nat_mul_gt he (x - 1)
  have hN0 : 0 < N := by
    rcases Nat.eq_zero_or_pos N with rfl | h0
    · have : ((0 : Nat) : Rat) = 0 := rfl
      rw [this] at hN; grind
    · exact h0
  have hp := natCast_pos hN0
  have hh : 0 ≤ (x - 1) / N := div_nonneg (by grind) hp
  have hhe : (x - 1) / N < e := by rw [div_lt_iff hp]; grind
  have key : ∀ k : Nat, ∃ p q, 0 ≤ p ∧ 0 ≤ q ∧ LogGe (1 + (k : Rat) * ((x - 1) / N)) p ∧
      LogLe (1 + (k : Rat) * ((x - 1) / N)) q ∧
      q - p = (x - 1) / N - (x - 1) / N / (1 + (k : Rat) * ((x - 1) / N)) := by
    intro k
    induction k with
    | zero =>
      have e : (1 : Rat) + ((0 : Nat) : Rat) * ((x - 1) / N) = 1 := by
        have : ((0 : Nat) : Rat) = 0 := rfl
        rw [this]; grind
      rw [e]
      refine ⟨0, 0, Rat.le_refl, Rat.le_refl, logGe_zero Rat.le_refl, ?_, by grind⟩
      have := logLe_tangent (x := 1) Rat.le_refl
      rwa [show (1 : Rat) - 1 = 0 by grind] at this
    | succ k ih =>
      obtain ⟨p, q, hp0, hq0, h1, h2, h3⟩ := ih
      have hk : 0 ≤ (k : Rat) * ((x - 1) / N) := Rat.mul_nonneg Rat.natCast_nonneg hh
      rw [Rat.natCast_add, show (1 : Rat) + ((k : Rat) + ((1 : Nat) : Rat)) * ((x - 1) / N) =
        1 + (k : Rat) * ((x - 1) / N) + (x - 1) / N by
          have : ((1 : Nat) : Rat) = 1 := rfl
          rw [this]; grind]
      generalize hT : 1 + (k : Rat) * ((x - 1) / N) = T at *
      generalize (x - 1) / (N : Rat) = d at *
      have hT0 : 0 < T := by grind
      have hr : 1 ≤ (T + d) / T := by rw [le_div_iff hT0]; grind
      have e1 : T + d = T * ((T + d) / T) := by grind
      have e2 : 1 - 1 / ((T + d) / T) = d / (T + d) := by grind
      have e3 : (T + d) / T - 1 = d / T := by grind
      have h4 := logGe_tangent hr
      have h5 := logLe_tangent hr
      rw [e2] at h4
      rw [e3] at h5
      have n1 : 0 ≤ d / (T + d) := div_nonneg hh (by grind)
      have n2 : 0 ≤ d / T := div_nonneg hh hT0
      refine ⟨p + d / (T + d), q + d / T, by grind, by grind, ?_, ?_, by grind⟩
      · have := h1.mul h4 (.inl ⟨hp0, n1⟩)
        rwa [← e1] at this
      · have := h2.mul h5 hq0 n2
        rwa [← e1] at this
  obtain ⟨p, q, hp0, -, h1, h2, h3⟩ := key N
  rw [show 1 + (N : Rat) * ((x - 1) / N) = x by grind] at h1 h2 h3
  refine ⟨p, q, hp0, h1, h2, ?_⟩
  have := div_nonneg hh (show 0 < x by grind)
  grind

/-- Above one, the bound `2 (x-1)/(x+1)` is strict. -/
theorem logGe_two_strict {x : Rat} (hx : 1 < x) : ∃ p, 2 * (x - 1) / (x + 1) < p ∧ LogGe x p := by
  have h1 : 1 ≤ (x + 1) / 2 := by grind
  have h2 : 1 ≤ 2 * x / (x + 1) := by rw [le_div_iff (by grind)]; grind
  have h3 := (logGe_two h1).mul (logGe_two h2) (.inl ⟨div_nonneg (by grind) (by grind),
    div_nonneg (by grind) (by grind)⟩)
  rw [show (x + 1) / 2 * (2 * x / (x + 1)) = x by grind] at h3
  refine ⟨_, ?_, h3⟩
  have e1 : 2 * ((x + 1) / 2 - 1) / ((x + 1) / 2 + 1) = 2 * (x - 1) / (x + 3) := by grind
  have e2 : 2 * (2 * x / (x + 1) - 1) / (2 * x / (x + 1) + 1) = 2 * (x - 1) / (3 * x + 1) := by
    have a : 2 * x / (x + 1) - 1 = (x - 1) / (x + 1) := by grind
    have b : 2 * x / (x + 1) + 1 = (3 * x + 1) / (x + 1) := by grind
    rw [a, b]
    have c : 0 < 3 * x + 1 := by grind
    have d : 0 < x + 1 := by grind
    grind
  rw [e1, e2]
  have p1 : 0 < x + 3 := by grind
  have p2 : 0 < 3 * x + 1 := by grind
  have p3 : 0 < x + 1 := by grind
  -- common denominator, one reciprocal at a time
  have a1 : 1 / (x + 3) * (x + 3) = 1 := div_mul_self p1
  have a2 : 1 / (3 * x + 1) * (3 * x + 1) = 1 := div_mul_self p2
  have a3 : 1 / (x + 1) * (x + 1) = 1 := div_mul_self p3
  have q1 := div_pos (by decide : (0 : Rat) < 1) p1
  have q2 := div_pos (by decide : (0 : Rat) < 1) p2
  have q3 := div_pos (by decide : (0 : Rat) < 1) p3
  rw [show 2 * (x - 1) / (x + 1) = 2 * (x - 1) * (1 / (x + 1)) by grind,
    show 2 * (x - 1) / (x + 3) = 2 * (x - 1) * (1 / (x + 3)) by grind,
    show 2 * (x - 1) / (3 * x + 1) = 2 * (x - 1) * (1 / (3 * x + 1)) by grind]
  generalize 1 / (x + 3) = A at *
  generalize 1 / (3 * x + 1) = B at *
  generalize 1 / (x + 1) = C at *
  have b1 : A = A * B * C * ((3 * x + 1) * (x + 1)) := by
    rw [show A * B * C * ((3 * x + 1) * (x + 1)) = A * (B * (3 * x + 1)) * (C * (x + 1)) by grind, a2, a3]
    grind
  have b2 : B = A * B * C * ((x + 3) * (x + 1)) := by
    rw [show A * B * C * ((x + 3) * (x + 1)) = B * (A * (x + 3)) * (C * (x + 1)) by grind, a1, a3]
    grind
  have b3 : C = A * B * C * ((x + 3) * (3 * x + 1)) := by
    rw [show A * B * C * ((x + 3) * (3 * x + 1)) = C * (A * (x + 3)) * (B * (3 * x + 1)) by grind, a1, a2]
    grind
  have hm : 0 < x - 1 := by grind
  have key : 0 < A + B - C := by
    have : A + B - C = A * B * C * ((x - 1) * (x - 1)) := by grind
    rw [this]
    exact Rat.mul_pos (Rat.mul_pos (Rat.mul_pos q1 q2) q3) (Rat.mul_pos hm hm)
  have := Rat.mul_pos (Rat.mul_pos (by decide : (0 : Rat) < 2) hm) key
  grind

end EqTransport
