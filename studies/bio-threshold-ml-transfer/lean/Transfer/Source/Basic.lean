/-
Exact rational arithmetic, finite sums and convergence.
Everything in this project imports only `Init`.
-/
namespace BioThreshold

/-! ### Order and division -/

theorem lt_of_lt_of_le {a b c : Rat} (h : a < b) (h' : b ≤ c) : a < c := by grind
theorem lt_of_le_of_lt {a b c : Rat} (h : a ≤ b) (h' : b < c) : a < c := by grind

theorem mul_le_left {a b c : Rat} (h : a ≤ b) (hc : 0 ≤ c) : c * a ≤ c * b :=
  Rat.mul_le_mul_of_nonneg_left h hc

theorem mul_le_right {a b c : Rat} (h : a ≤ b) (hc : 0 ≤ c) : a * c ≤ b * c :=
  Rat.mul_le_mul_of_nonneg_right h hc

theorem mul_le_mul' {a b c d : Rat} (h : a ≤ b) (h' : c ≤ d) (hc : 0 ≤ c) (hb : 0 ≤ b) :
    a * c ≤ b * d :=
  Rat.le_trans (mul_le_right h hc) (mul_le_left h' hb)

theorem div_mul_self {a b : Rat} (hb : 0 < b) : a / b * b = a := by grind

theorem div_le_iff {a b c : Rat} (hb : 0 < b) : a / b ≤ c ↔ a ≤ c * b := by
  constructor
  · intro h
    have := mul_le_right h (Rat.le_of_lt hb)
    rwa [div_mul_self hb] at this
  · intro h
    refine Rat.le_of_mul_le_mul_right ?_ hb
    rwa [div_mul_self hb]

theorem le_div_iff {a b c : Rat} (hb : 0 < b) : c ≤ a / b ↔ c * b ≤ a := by
  constructor
  · intro h
    have := mul_le_right h (Rat.le_of_lt hb)
    rwa [div_mul_self hb] at this
  · intro h
    refine Rat.le_of_mul_le_mul_right ?_ hb
    rwa [div_mul_self hb]

theorem div_lt_iff {a b c : Rat} (hb : 0 < b) : a / b < c ↔ a < c * b := Rat.div_lt_iff hb
theorem lt_div_iff {a b c : Rat} (hb : 0 < b) : c < a / b ↔ c * b < a := Rat.lt_div_iff hb

theorem div_pos {a b : Rat} (ha : 0 < a) (hb : 0 < b) : 0 < a / b := by
  rw [lt_div_iff hb]; grind

theorem div_nonneg {a b : Rat} (ha : 0 ≤ a) (hb : 0 < b) : 0 ≤ a / b := by
  rw [le_div_iff hb]; grind

theorem sq_nonneg (a : Rat) : 0 ≤ a * a := by
  rcases Rat.le_total (a := 0) (b := a) with h | h
  · exact Rat.mul_nonneg h h
  · have := Rat.mul_nonneg (a := -a) (b := -a) (by grind) (by grind)
    grind

theorem lt_of_sq_lt {a b : Rat} (hb : 0 ≤ b) (h : a * a < b * b) : a < b := by
  apply Rat.not_le.1
  intro hab
  exact Rat.not_le.2 h (mul_le_mul' hab hab hb (Rat.le_trans hb hab))

theorem le_of_sq_le {a b : Rat} (hb : 0 ≤ b) (h : a * a ≤ b * b) : a ≤ b := by
  apply Rat.not_lt.1
  intro hab
  have h1 := Rat.mul_lt_mul_of_pos_left hab (show 0 < a by grind)
  have h2 := mul_le_right (Rat.le_of_lt hab) hb
  grind

theorem half_pos {a : Rat} (h : 0 < a) : 0 < a / 2 := by grind

/-! ### Powers -/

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

theorem pow_le_pow_left {a b : Rat} (h0 : 0 ≤ a) (h : a ≤ b) (n : Nat) : a ^ n ≤ b ^ n := by
  induction n with
  | zero => rw [Rat.pow_zero, Rat.pow_zero]; exact Rat.le_refl
  | succ n ih =>
    rw [Rat.pow_succ, Rat.pow_succ]
    exact mul_le_mul' ih h h0 (Rat.pow_nonneg (Rat.le_trans h0 h))

theorem pow_lt_pow_left {a b : Rat} (h0 : 0 ≤ a) (h : a < b) {n : Nat} (hn : 0 < n) :
    a ^ n < b ^ n := by
  cases n with
  | zero => omega
  | succ n =>
    rw [Rat.pow_succ, Rat.pow_succ]
    have h1 := mul_le_right (pow_le_pow_left h0 (Rat.le_of_lt h) n) h0
    have hb : 0 < b := by grind
    have h2 := Rat.mul_lt_mul_of_pos_left h (Rat.pow_pos (n := n) hb)
    grind

theorem pow_add (a : Rat) (m n : Nat) : a ^ (m + n) = a ^ m * a ^ n := by
  induction n with
  | zero => rw [Nat.add_zero, Rat.pow_zero]; grind
  | succ n ih => rw [← Nat.add_assoc, Rat.pow_succ, ih, Rat.pow_succ]; grind

theorem pow_le_pow_of_le_one {a : Rat} (h0 : 0 ≤ a) (h1 : a ≤ 1) {m n : Nat} (h : m ≤ n) :
    a ^ n ≤ a ^ m := by
  obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le h
  rw [pow_add]
  have := mul_le_left (pow_le_one h0 h1 k) (Rat.pow_nonneg (n := m) h0)
  grind

theorem mul_pow (a b : Rat) (n : Nat) : (a * b) ^ n = a ^ n * b ^ n := by
  induction n with
  | zero => rw [Rat.pow_zero, Rat.pow_zero, Rat.pow_zero]; grind
  | succ n ih => rw [Rat.pow_succ, Rat.pow_succ, Rat.pow_succ, ih]; grind

/-- Bernoulli's inequality for the reciprocal: a factor `1/(1+d)` decays at least harmonically. -/
theorem bernoulli {d : Rat} (hd : 0 ≤ d) (n : Nat) : 1 + (n : Rat) * d ≤ (1 + d) ^ n := by
  induction n with
  | zero => rw [Rat.pow_zero]; simp; grind
  | succ n ih =>
    rw [Rat.pow_succ, Rat.natCast_add]
    have h1 := mul_le_right ih (show 0 ≤ 1 + d by grind)
    have h2 := Rat.mul_nonneg (Rat.mul_nonneg (Rat.natCast_nonneg (a := n)) hd) hd
    grind

/-! ### Large integers -/

/-- Every rational lies below some natural number. -/
theorem exists_nat_gt (x : Rat) : ∃ n : Nat, x < n := by
  refine ⟨(x.floor + 1).toNat, ?_⟩
  have h1 := Rat.lt_floor_add_one x
  have h2 : ((x.floor + 1 : Int) : Rat) ≤ (((x.floor + 1).toNat : Int) : Rat) :=
    Rat.intCast_le_intCast.2 (Int.self_le_toNat _)
  rw [Rat.intCast_natCast] at h2
  rw [Rat.intCast_add] at h2
  exact lt_of_lt_of_le (by simpa using h1) h2

theorem exists_nat_mul_gt {d : Rat} (hd : 0 < d) (x : Rat) : ∃ n : Nat, x < n * d := by
  obtain ⟨n, hn⟩ := exists_nat_gt (x / d)
  exact ⟨n, (div_lt_iff hd).1 hn⟩

theorem natCast_le {m n : Nat} (h : m ≤ n) : (m : Rat) ≤ n := Rat.natCast_le_natCast.2 h

/-! ### Convergence, stated without real numbers -/

/-- The sequence gets and stays below every positive rational. -/
def Vanishes (x : Nat → Rat) : Prop := ∀ e : Rat, 0 < e → ∃ T, ∀ t, T ≤ t → x t < e

/-- The sequence converges to `l`. -/
def Tends (x : Nat → Rat) (l : Rat) : Prop := Vanishes fun t => (x t - l).abs

/-- The sequence exceeds every bound. -/
def Diverges (x : Nat → Rat) : Prop := ∀ b : Rat, ∃ T, ∀ t, T ≤ t → b < x t

theorem Vanishes.of_le {x y : Nat → Rat} (h : ∀ t, x t ≤ y t) (hy : Vanishes y) : Vanishes x := by
  intro e he
  obtain ⟨T, hT⟩ := hy e he
  exact ⟨T, fun t ht => lt_of_le_of_lt (h t) (hT t ht)⟩

theorem Vanishes.const_mul {x : Nat → Rat} {c : Rat} (hc : 0 ≤ c) (hx : Vanishes x) :
    Vanishes fun t => c * x t := by
  intro e he
  obtain ⟨T, hT⟩ := hx (e / (c + 1)) (div_pos he (by grind))
  refine ⟨T, fun t ht => ?_⟩
  have h1 := (lt_div_iff (show 0 < c + 1 by grind)).1 (hT t ht)
  by_cases h0 : 0 ≤ x t
  · grind
  · have := Rat.mul_nonneg hc (show 0 ≤ -x t by grind)
    grind

/-- A sequence with a positive floor does not vanish. -/
theorem not_vanishes_of_floor {x : Nat → Rat} {m : Rat} (hm : 0 < m) (h : ∀ t, m ≤ x t) :
    ¬ Vanishes x := by
  intro hv
  obtain ⟨T, hT⟩ := hv m hm
  exact Rat.not_le.2 (hT T (Nat.le_refl T)) (h T)

/-- Harmonic decay vanishes. -/
theorem vanishes_harmonic {a c : Rat} (hc : 0 < c) :
    Vanishes fun t => a / (1 + c * (t : Rat)) := by
  intro e he
  obtain ⟨T, hT⟩ := exists_nat_mul_gt (Rat.mul_pos hc he) a
  refine ⟨T, fun t ht => ?_⟩
  have h1 : (T : Rat) * (c * e) ≤ t * (c * e) :=
    mul_le_right (natCast_le ht) (Rat.le_of_lt (Rat.mul_pos hc he))
  have h2 : 0 ≤ c * (t : Rat) := Rat.mul_nonneg (Rat.le_of_lt hc) Rat.natCast_nonneg
  rw [div_lt_iff (show 0 < 1 + c * (t : Rat) by grind)]
  grind

/-- Geometric decay is at least harmonic. -/
theorem pow_le_harmonic {r : Rat} (h0 : 0 < r) (h1 : r ≤ 1) (n : Nat) :
    r ^ n ≤ 1 / (1 + (1 - r) / r * (n : Rat)) := by
  have hd : 0 ≤ (1 - r) / r := div_nonneg (by grind) h0
  have hb := bernoulli hd n
  have hp : 0 < 1 + (1 - r) / r * (n : Rat) := by
    have := Rat.mul_nonneg hd (Rat.natCast_nonneg (a := n)); grind
  rw [le_div_iff hp]
  have e : r ^ n * (1 + (1 - r) / r) ^ n = 1 := by
    rw [← mul_pow, show r * (1 + (1 - r) / r) = 1 by grind]
    exact Rat.le_antisymm (pow_le_one (by decide) Rat.le_refl n) (one_le_pow Rat.le_refl n)
  have := mul_le_left hb (Rat.pow_nonneg (n := n) (Rat.le_of_lt h0))
  grind

theorem vanishes_pow {r : Rat} (h0 : 0 ≤ r) (h1 : r < 1) : Vanishes fun t => r ^ t := by
  have hs : 0 < (r + 1) / 2 := by grind
  refine Vanishes.of_le (fun t => ?_) (vanishes_harmonic (a := 1)
    (div_pos (show 0 < 1 - (r + 1) / 2 by grind) hs))
  exact Rat.le_trans (pow_le_pow_left h0 (by grind) t) (pow_le_harmonic hs (by grind) t)

/-- A growth factor above one exceeds every bound. -/
theorem diverges_pow {r : Rat} (h : 1 < r) : Diverges fun t => r ^ t := by
  intro b
  obtain ⟨T, hT⟩ := exists_nat_mul_gt (show 0 < r - 1 by grind) b
  refine ⟨T, fun t ht => ?_⟩
  have h1 := bernoulli (show 0 ≤ r - 1 by grind) t
  have h2 := mul_le_right (natCast_le ht) (show 0 ≤ r - 1 by grind)
  have e : 1 + (r - 1) = r := by grind
  rw [e] at h1
  grind

/-- The scalar engine behind every critical case: a quadratic loss forces harmonic decay. -/
theorem harmonic_decay {x : Nat → Rat} {c : Rat} (hc : 0 ≤ c) (h0 : ∀ t, 0 ≤ x t)
    (h : ∀ t, x (t + 1) * (1 + c * x t) ≤ x t) (t : Nat) :
    x t * (1 + c * x 0 * (t : Rat)) ≤ x 0 := by
  induction t with
  | zero => simp; grind
  | succ t ih =>
    rw [Rat.natCast_add]
    have hx := h0 t
    have hx' := h0 (t + 1)
    have hq : 0 ≤ c * x t := Rat.mul_nonneg hc hx
    have hn : 0 ≤ c * x 0 * (t : Rat) := Rat.mul_nonneg (Rat.mul_nonneg hc (h0 0)) Rat.natCast_nonneg
    -- write y for the next value; y (1 + c x) ≤ x and x (1 + c x0 t) ≤ x0
    have hy : x (t + 1) ≤ x t := by
      have := Rat.mul_nonneg hx' hq
      have := h t
      grind
    by_cases hz : x t = 0
    · have : x (t + 1) = 0 := Rat.le_antisymm (hz ▸ hy) hx'
      rw [this]; have := h0 0; grind
    · have hpos : 0 < x t := by grind
      have h1 := mul_le_right (h t) (show 0 ≤ 1 + c * x 0 * (t : Rat) by grind)
      have h2 := mul_le_left ih (show 0 ≤ x (t + 1) * c by exact Rat.mul_nonneg hx' hc)
      -- multiply the target by `x t` and compare
      refine Rat.le_of_mul_le_mul_right (c := x t) ?_ hpos
      have h3 := mul_le_right ih (show 0 ≤ x (t + 1) by exact hx')
      have h4 := mul_le_left (h t) (h0 0)
      grind

theorem vanishes_of_quadratic {x : Nat → Rat} {c : Rat} (hc : 0 < c) (h0 : ∀ t, 0 ≤ x t)
    (h : ∀ t, x (t + 1) * (1 + c * x t) ≤ x t) : Vanishes x := by
  by_cases hz : x 0 = 0
  · intro e he
    refine ⟨0, fun t _ => ?_⟩
    have := harmonic_decay (Rat.le_of_lt hc) h0 h t
    rw [hz] at this
    grind
  · have hp : 0 < x 0 := by have := h0 0; grind
    refine Vanishes.of_le (fun t => ?_)
      (vanishes_harmonic (a := x 0) (Rat.mul_pos hc hp))
    have h1 := Rat.mul_nonneg (Rat.le_of_lt (Rat.mul_pos hc hp)) (Rat.natCast_nonneg (a := t))
    rw [le_div_iff (by grind)]
    exact harmonic_decay (Rat.le_of_lt hc) h0 h t

theorem vanishes_of_geometric {x : Nat → Rat} {r : Rat} (h0 : 0 ≤ r) (h1 : r < 1)
    (hx : 0 ≤ x 0) (h : ∀ t, x (t + 1) ≤ r * x t) : Vanishes x := by
  have key : ∀ t, x t ≤ x 0 * r ^ t := by
    intro t
    induction t with
    | zero => rw [Rat.pow_zero]; grind
    | succ t ih =>
      rw [Rat.pow_succ]
      have := mul_le_left ih h0
      have := h t
      grind
  exact Vanishes.of_le key ((vanishes_pow h0 h1).const_mul hx)

/-! ### Sums over `Fin n` -/

/-- Sum of a finite family. -/
def sum : {n : Nat} → (Fin n → Rat) → Rat
  | 0, _ => 0
  | _ + 1, f => f 0 + sum fun i => f i.succ

section Sums
variable {n m : Nat}

theorem sum_succ (f : Fin (n + 1) → Rat) : sum f = f 0 + sum fun i => f i.succ := rfl

theorem sum_congr {f g : Fin n → Rat} (h : ∀ i, f i = g i) : sum f = sum g := by
  rw [show f = g from funext h]

theorem sum_zero : sum (fun _ : Fin n => (0 : Rat)) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => rw [sum_succ, ih]; grind

theorem sum_add (f g : Fin n → Rat) : sum (fun i => f i + g i) = sum f + sum g := by
  induction n with
  | zero => simp [sum]; try grind
  | succ n ih => rw [sum_succ, sum_succ, sum_succ, ih]; grind

theorem sum_sub (f g : Fin n → Rat) : sum (fun i => f i - g i) = sum f - sum g := by
  induction n with
  | zero => simp [sum]; try grind
  | succ n ih => rw [sum_succ, sum_succ, sum_succ, ih]; grind

theorem mul_sum (c : Rat) (f : Fin n → Rat) : sum (fun i => c * f i) = c * sum f := by
  induction n with
  | zero => simp [sum]
  | succ n ih => rw [sum_succ, sum_succ, ih]; grind

theorem sum_mul (c : Rat) (f : Fin n → Rat) : sum (fun i => f i * c) = sum f * c := by
  rw [Rat.mul_comm, ← mul_sum]; exact sum_congr fun i => Rat.mul_comm _ _

theorem sum_le {f g : Fin n → Rat} (h : ∀ i, f i ≤ g i) : sum f ≤ sum g := by
  induction n with
  | zero => exact Rat.le_refl
  | succ n ih =>
    rw [sum_succ, sum_succ]
    have h1 := h 0
    have h2 := ih fun i => h i.succ
    grind

theorem sum_nonneg {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) : 0 ≤ sum f := by
  have := sum_le h
  rwa [sum_zero] at this

theorem le_sum {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) (i : Fin n) : f i ≤ sum f := by
  induction n with
  | zero => exact i.elim0
  | succ n ih =>
    rw [sum_succ]
    refine Fin.cases ?_ (fun j => ?_) i
    · have := sum_nonneg fun j => h j.succ
      grind
    · have h1 := ih (fun j => h j.succ) j
      have h2 := h 0
      grind

theorem sum_lt {f g : Fin n → Rat} (h : ∀ i, f i ≤ g i) (i : Fin n) (hi : f i < g i) :
    sum f < sum g := by
  have h1 := le_sum (f := fun j => g j - f j) (fun j => by have := h j; grind) i
  rw [sum_sub] at h1
  grind

theorem sum_comm (f : Fin n → Fin m → Rat) :
    sum (fun i => sum (f i)) = sum fun j => sum fun i => f i j := by
  induction n with
  | zero => exact sum_zero.symm
  | succ n ih => rw [sum_succ, ih, ← sum_add]; rfl

theorem sum_const (c : Rat) : sum (fun _ : Fin n => c) = (n : Rat) * c := by
  induction n with
  | zero => simp [sum]
  | succ n ih => rw [sum_succ, ih, Rat.natCast_add]; grind

theorem sum_pos {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) (i : Fin n) (hi : 0 < f i) : 0 < sum f :=
  lt_of_lt_of_le hi (le_sum h i)

/-- A positive sum has a positive term. -/
theorem exists_pos_of_sum_pos {f : Fin n → Rat} (h : 0 < sum f) : ∃ i, 0 < f i := by
  apply Classical.byContradiction
  intro hn
  have := sum_le (f := f) (g := fun _ => 0) fun i => Rat.not_lt.1 fun hi => hn ⟨i, hi⟩
  rw [sum_zero] at this
  grind

/-- The only surviving term of a sum against an indicator. -/
theorem sum_ite_eq (i : Fin n) (f : Fin n → Rat) :
    sum (fun j => if j = i then f j else 0) = f i := by
  induction n with
  | zero => exact i.elim0
  | succ n ih =>
    rw [sum_succ]
    refine Fin.cases ?_ (fun k => ?_) i
    · have : sum (fun j : Fin n => if j.succ = 0 then f j.succ else 0) = 0 :=
        (sum_congr fun j => by simp [Fin.succ_ne_zero]).trans sum_zero
      rw [this]; simp; grind
    · have h1 := ih k fun j => f j.succ
      have h2 : (fun j : Fin n => if j.succ = k.succ then f j.succ else 0)
          = fun j => if j = k then f j.succ else 0 := by
        funext j; simp [Fin.succ_inj]
      have h3 : (0 : Fin (n + 1)) ≠ k.succ := (Fin.succ_ne_zero k).symm
      rw [h2, h1, ite_eq_right h3]; grind

/-- A uniform positive floor under finitely many positive numbers. -/
theorem exists_common_pos {f : Fin n → Rat} (h : ∀ i, 0 < f i) : ∃ e : Rat, 0 < e ∧ ∀ i, e ≤ f i := by
  induction n with
  | zero => exact ⟨1, by decide, fun i => i.elim0⟩
  | succ n ih =>
    obtain ⟨e, he, h1⟩ := ih fun i => h i.succ
    refine ⟨min e (f 0), ?_, ?_⟩
    · have := h 0; grind
    · refine Fin.cases ?_ fun i => ?_
      · grind
      · have := h1 i; grind

end Sums

/-! ### Sums over a list -/

/-- Sum of `f` over a list. -/
def lsum {α : Type} (l : List α) (f : α → Rat) : Rat :=
  match l with
  | [] => 0
  | a :: l => f a + lsum l f

section ListSums
variable {α β : Type}

theorem lsum_nil (f : α → Rat) : lsum [] f = 0 := rfl
theorem lsum_cons (a : α) (l : List α) (f : α → Rat) : lsum (a :: l) f = f a + lsum l f := rfl

theorem lsum_congr {l : List α} {f g : α → Rat} (h : ∀ a ∈ l, f a = g a) : lsum l f = lsum l g := by
  induction l with
  | nil => rfl
  | cons a l ih => rw [lsum_cons, lsum_cons, h a (by simp), ih fun b hb => h b (by simp [hb])]

theorem lsum_append (l m : List α) (f : α → Rat) : lsum (l ++ m) f = lsum l f + lsum m f := by
  induction l with
  | nil => rw [List.nil_append, lsum_nil]; grind
  | cons a l ih => rw [List.cons_append, lsum_cons, lsum_cons, ih]; grind

theorem lsum_map (l : List α) (g : α → β) (f : β → Rat) :
    lsum (l.map g) f = lsum l fun a => f (g a) := by
  induction l with
  | nil => rfl
  | cons a l ih => rw [List.map_cons, lsum_cons, lsum_cons, ih]

theorem lsum_add (l : List α) (f g : α → Rat) :
    lsum l (fun a => f a + g a) = lsum l f + lsum l g := by
  induction l with
  | nil => simp [lsum]; try grind
  | cons a l ih => rw [lsum_cons, lsum_cons, lsum_cons, ih]; grind

theorem lsum_sub (l : List α) (f g : α → Rat) :
    lsum l (fun a => f a - g a) = lsum l f - lsum l g := by
  induction l with
  | nil => simp [lsum]; try grind
  | cons a l ih => rw [lsum_cons, lsum_cons, lsum_cons, ih]; grind

theorem mul_lsum (l : List α) (c : Rat) (f : α → Rat) :
    lsum l (fun a => c * f a) = c * lsum l f := by
  induction l with
  | nil => simp [lsum]
  | cons a l ih => rw [lsum_cons, lsum_cons, ih]; grind

theorem lsum_zero (l : List α) : lsum l (fun _ => (0 : Rat)) = 0 := by
  induction l with
  | nil => rfl
  | cons a l ih => rw [lsum_cons, ih]; grind

theorem lsum_le {l : List α} {f g : α → Rat} (h : ∀ a ∈ l, f a ≤ g a) : lsum l f ≤ lsum l g := by
  induction l with
  | nil => exact Rat.le_refl
  | cons a l ih =>
    have h1 := h a (by simp)
    have h2 := ih fun b hb => h b (by simp [hb])
    rw [lsum_cons, lsum_cons]; grind

theorem lsum_nonneg {l : List α} {f : α → Rat} (h : ∀ a ∈ l, 0 ≤ f a) : 0 ≤ lsum l f := by
  have := lsum_le (f := fun _ => 0) (g := f) h
  rwa [lsum_zero] at this

theorem lsum_pos {l : List α} {f : α → Rat} (hl : l ≠ []) (h : ∀ a ∈ l, 0 < f a) : 0 < lsum l f := by
  cases l with
  | nil => exact absurd rfl hl
  | cons a l =>
    have h1 := h a (by simp)
    have h2 := lsum_nonneg (l := l) (f := f) fun b hb => Rat.le_of_lt (h b (by simp [hb]))
    rw [lsum_cons]; grind

end ListSums

end BioThreshold
