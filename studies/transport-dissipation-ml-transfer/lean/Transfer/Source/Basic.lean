/-
Exact rational arithmetic, finite sums, vectors and convergence.
Everything in this project imports only `Init`.
-/
namespace EqTransport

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

theorem eq_one_of_mul_eq {x y : Rat} (hy : 0 < y) (h : x * y = y) : x = 1 := by
  have h1 : x = x * y / y := by grind
  rw [h1, h]; grind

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

/-! ### Extreme values -/

theorem exists_max {α : Type} (l : List α) (hl : l ≠ []) (f : α → Rat) :
    ∃ a ∈ l, ∀ b ∈ l, f b ≤ f a := by
  induction l with
  | nil => exact absurd rfl hl
  | cons a l ih =>
    by_cases h : l = []
    · subst h
      exact ⟨a, by simp, fun b hb => by simp at hb; subst hb; exact Rat.le_refl⟩
    · obtain ⟨m, hm, h1⟩ := ih h
      rcases Rat.le_total (a := f m) (b := f a) with h2 | h2
      · refine ⟨a, by simp, fun b hb => ?_⟩
        rcases List.mem_cons.1 hb with rfl | hb
        · exact Rat.le_refl
        · exact Rat.le_trans (h1 b hb) h2
      · refine ⟨m, by simp [hm], fun b hb => ?_⟩
        rcases List.mem_cons.1 hb with rfl | hb
        · exact h2
        · exact h1 b hb

theorem exists_min {α : Type} (l : List α) (hl : l ≠ []) (f : α → Rat) :
    ∃ a ∈ l, ∀ b ∈ l, f a ≤ f b := by
  obtain ⟨a, ha, h⟩ := exists_max l hl fun x => -f x
  exact ⟨a, ha, fun b hb => by have := h b hb; grind⟩

theorem finRange_ne_nil {n : Nat} (h : 0 < n) : List.finRange n ≠ [] := by
  intro e
  have := List.mem_finRange (⟨0, h⟩ : Fin n)
  rw [e] at this
  exact absurd this (by simp)

/-- A number between finitely many lower and upper bounds. -/
theorem exists_between {α β : Type} (l : List α) (m : List β) (lo : α → Rat) (hi : β → Rat)
    (h : ∀ a ∈ l, ∀ b ∈ m, lo a ≤ hi b) : ∃ x, (∀ a ∈ l, lo a ≤ x) ∧ ∀ b ∈ m, x ≤ hi b := by
  by_cases hl : l = []
  · subst hl
    by_cases hm : m = []
    · subst hm; exact ⟨0, by simp, by simp⟩
    · obtain ⟨b, -, h1⟩ := exists_min m hm hi
      exact ⟨hi b, by simp, h1⟩
  · obtain ⟨a, ha, h1⟩ := exists_max l hl lo
    exact ⟨lo a, h1, fun b hb => h a ha b hb⟩

/-- Every nonempty set of natural numbers has a least element. -/
theorem exists_least {P : Nat → Prop} (h : ∃ n, P n) : ∃ n, P n ∧ ∀ m, P m → n ≤ m := by
  obtain ⟨n, hn⟩ := h
  induction n using Nat.strongRecOn with
  | ind n ih =>
    by_cases h' : ∃ m, m < n ∧ P m
    · obtain ⟨m, hm, hp⟩ := h'; exact ih m hm hp
    · exact ⟨n, hn, fun m hm => Nat.not_lt.1 fun hlt => h' ⟨m, hlt, hm⟩⟩

/-! ### Double sums and vectors -/

section Vectors
variable {n : Nat}

theorem sum_neg (f : Fin n → Rat) : sum (fun i => -f i) = -sum f := by
  have := mul_sum (-1) f
  rw [show (fun i => -f i) = fun i => -1 * f i from by funext i; grind, this]; grind

theorem sum_eq_zero {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) (hs : sum f = 0) (i : Fin n) : f i = 0 := by
  have := le_sum h i
  exact Rat.le_antisymm (by grind) (h i)

/-- Vectors of fractions. -/
abbrev Vec (n : Nat) := Fin n → Rat

/-- Inner product. -/
def dot (x y : Vec n) : Rat := sum fun i => x i * y i

/-- Squared length. -/
def sq (x : Vec n) : Rat := dot x x

theorem dot_comm (x y : Vec n) : dot x y = dot y x := sum_congr fun _ => Rat.mul_comm _ _

theorem dot_add_left (x y z : Vec n) : dot (fun i => x i + y i) z = dot x z + dot y z := by
  unfold dot; rw [← sum_add]; exact sum_congr fun i => by grind

theorem dot_sub_left (x y z : Vec n) : dot (fun i => x i - y i) z = dot x z - dot y z := by
  unfold dot; rw [← sum_sub]; exact sum_congr fun i => by grind

theorem dot_smul_left (c : Rat) (x y : Vec n) : dot (fun i => c * x i) y = c * dot x y := by
  unfold dot; rw [← mul_sum]; exact sum_congr fun i => by grind

theorem dot_add_right (x y z : Vec n) : dot x (fun i => y i + z i) = dot x y + dot x z := by
  rw [dot_comm, dot_add_left, dot_comm y, dot_comm z]

theorem dot_sub_right (x y z : Vec n) : dot x (fun i => y i - z i) = dot x y - dot x z := by
  rw [dot_comm, dot_sub_left, dot_comm y, dot_comm z]

theorem dot_smul_right (c : Rat) (x y : Vec n) : dot x (fun i => c * y i) = c * dot x y := by
  rw [dot_comm, dot_smul_left, dot_comm y]

theorem sq_nonneg' (x : Vec n) : 0 ≤ sq x := sum_nonneg fun i => sq_nonneg (x i)

theorem sq_eq_zero {x : Vec n} (h : sq x = 0) (i : Fin n) : x i = 0 := by
  have := sum_eq_zero (fun i => sq_nonneg (x i)) h i
  grind

theorem sq_eq_zero_iff {x : Vec n} : sq x = 0 ↔ ∀ i, x i = 0 := by
  refine ⟨sq_eq_zero, fun h => ?_⟩
  exact (sum_congr fun i => by rw [h i]; grind).trans sum_zero

theorem sq_pos {x : Vec n} (h : ∃ i, x i ≠ 0) : 0 < sq x := by
  obtain ⟨i, hi⟩ := h
  have h1 := sq_nonneg' x
  by_cases h0 : sq x = 0
  · exact absurd (sq_eq_zero h0 i) hi
  · grind

theorem sq_sub_comm (x y : Vec n) : sq (fun i => x i - y i) = sq fun i => y i - x i :=
  sum_congr fun i => by grind

/-- A quadratic that is nowhere negative has a nonpositive discriminant. -/
theorem discriminant {a b c : Rat} (ha : 0 ≤ a) (h : ∀ t : Rat, 0 ≤ a * (t * t) - 2 * b * t + c) :
    b * b ≤ a * c := by
  by_cases h0 : a = 0
  · subst h0
    by_cases hb : b = 0
    · subst hb; grind
    · have h1 := h ((c + 1) / (2 * b))
      have e : 2 * b * ((c + 1) / (2 * b)) = c + 1 := by grind
      rw [e] at h1; grind
  · have hp : 0 < a := by grind
    have h1 := mul_le_left (h (b / a)) (Rat.le_of_lt hp)
    have e : a * (a * (b / a * (b / a)) - 2 * b * (b / a) + c) = a * c - b * b := by grind
    grind

/-- The Cauchy-Schwarz inequality. -/
theorem cauchy_schwarz (x y : Vec n) : dot x y * dot x y ≤ sq x * sq y := by
  refine discriminant (sq_nonneg' x) fun t => ?_
  have h := sq_nonneg' fun i => t * x i - y i
  have e : sq (fun i => t * x i - y i) = sq x * (t * t) - 2 * dot x y * t + sq y := by
    show dot _ _ = _
    rw [dot_sub_left, dot_sub_right, dot_sub_right, dot_smul_left, dot_smul_left, dot_smul_right,
      dot_smul_right, dot_comm y x]
    unfold sq; grind
  rwa [e] at h

end Vectors

end EqTransport
