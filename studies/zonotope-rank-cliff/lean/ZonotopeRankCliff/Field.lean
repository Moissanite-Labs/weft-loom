import ZonotopeRankCliff.Ring
/-
Ordered fields with a decidable order, absolute values and finite sums.
All theorems of the study are proved over this class and then stated for `ZRC.Q`.
-/
universe u v

namespace ZRC

/-- An ordered field with decidable order. `inv` is only constrained on nonzero elements. -/
class OField (K : Type u) extends CRing K, LE K where
  inv : K → K
  mul_inv : ∀ a : K, a ≠ CSemi.nat 0 → a * inv a = CSemi.nat 1
  decLe : ∀ a b : K, Decidable (a ≤ b)
  le_refl : ∀ a : K, a ≤ a
  le_trans : ∀ a b c : K, a ≤ b → b ≤ c → a ≤ c
  le_antisymm : ∀ a b : K, a ≤ b → b ≤ a → a = b
  le_total : ∀ a b : K, a ≤ b ∨ b ≤ a
  add_le : ∀ a b c : K, a ≤ b → a + c ≤ b + c
  mul_nn : ∀ a b : K, CSemi.nat 0 ≤ a → CSemi.nat 0 ≤ b → CSemi.nat 0 ≤ a * b
  one_pos : ¬ (CSemi.nat 1 : K) ≤ CSemi.nat 0

instance (priority := low) instLTOField {K : Type u} [OField K] : LT K := ⟨fun a b => ¬ b ≤ a⟩
instance instDecLe {K : Type u} [OField K] (a b : K) : Decidable (a ≤ b) := OField.decLe a b
instance instDecLt {K : Type u} [OField K] (a b : K) : Decidable (a < b) :=
  inferInstanceAs (Decidable (¬ b ≤ a))
instance instDecEqO {K : Type u} [OField K] : DecidableEq K := fun a b =>
  if h : a ≤ b ∧ b ≤ a then .isTrue (OField.le_antisymm a b h.1 h.2)
  else .isFalse (fun e => h (e ▸ ⟨OField.le_refl a, OField.le_refl a⟩))

section
variable {K : Type u} [OField K]
open OField

theorem le_rfl' {a : K} : a ≤ a := OField.le_refl a
theorem le_tr {a b c : K} (h : a ≤ b) (h' : b ≤ c) : a ≤ c := OField.le_trans a b c h h'
theorem le_eq {a b : K} (h : a = b) : a ≤ b := h ▸ OField.le_refl a
theorem not_le' {a b : K} : ¬ a ≤ b ↔ b < a := Iff.rfl
theorem le_of_lt' {a b : K} (h : a < b) : a ≤ b := (OField.le_total a b).resolve_right h
theorem lt_or_ge' (a b : K) : a < b ∨ b ≤ a := by
  rcases Decidable.em (b ≤ a) with h | h
  · exact .inr h
  · exact .inl h
theorem lt_irrefl' {a : K} (h : a < a) : False := h le_rfl'
theorem not_lt_le {a b : K} (h : a ≤ b) (h' : b < a) : False := h' h
theorem lt_of_lt_of_le' {a b c : K} (h : a < b) (h' : b ≤ c) : a < c := fun e => h (le_tr h' e)
theorem lt_of_le_of_lt' {a b c : K} (h : a ≤ b) (h' : b < c) : a < c := fun e => h' (le_tr e h)
theorem ne_of_lt' {a b : K} (h : a < b) : b ≠ a := fun e => h (le_eq e)
theorem lt_of_le_ne {a b : K} (h : a ≤ b) (h' : b ≠ a) : a < b :=
  fun e => h' (OField.le_antisymm b a e h)

theorem sub_nn {a b : K} (h : a ≤ b) : 0 ≤ b - a := by
  have h1 := OField.add_le a b (-a) h
  have e1 : a + -a = 0 := ring_eq [a]
  have e2 : b + -a = b - a := ring_eq [a, b]
  rw [e1, e2] at h1; exact h1
theorem le_of_sub_nn {a b : K} (h : 0 ≤ b - a) : a ≤ b := by
  have h1 := OField.add_le 0 (b - a) a h
  have e1 : 0 + a = a := ring_eq [a]
  have e2 : b - a + a = b := ring_eq [a, b]
  rw [e1, e2] at h1; exact h1
/-- Linear-arithmetic step: `a ≤ b` because `b - a` equals a known nonnegative quantity. -/
theorem le_by {a b s : K} (h : 0 ≤ s) (e : b - a = s) : a ≤ b := le_of_sub_nn (e ▸ h)
theorem sub_pos' {a b : K} (h : a < b) : 0 < b - a := fun e => h (by
  have h1 := OField.add_le (b - a) 0 a e
  have e1 : 0 + a = a := ring_eq [a]
  have e2 : b - a + a = b := ring_eq [a, b]
  rw [e1, e2] at h1; exact h1)
theorem lt_by {a b s : K} (h : 0 < s) (e : b - a = s) : a < b := fun h' => h (by
  have h1 := sub_nn h'
  exact le_by h1 (by rw [← e]; exact ring_eq [a, b]))
theorem nn_add {a b : K} (h : 0 ≤ a) (h' : 0 ≤ b) : 0 ≤ a + b := by
  have h1 := OField.add_le 0 a b h
  have e1 : 0 + b = b := ring_eq [b]
  rw [e1] at h1; exact le_tr h' h1
theorem nn_mul {a b : K} (h : 0 ≤ a) (h' : 0 ≤ b) : 0 ≤ a * b := OField.mul_nn a b h h'
theorem one_pos' : (0 : K) < 1 := OField.one_pos
theorem one_nn : (0 : K) ≤ 1 := le_of_lt' one_pos'
theorem one_ne : (1 : K) ≠ 0 := ne_of_lt' one_pos'
theorem pos_add_nn {a b : K} (h : 0 < a) (h' : 0 ≤ b) : 0 < a + b :=
  fun e => h (le_tr (le_by h' (ring_eq [a, b])) e)
theorem nn_add_pos {a b : K} (h : 0 ≤ a) (h' : 0 < b) : 0 < a + b := by
  rw [CSemi.add_comm]; exact pos_add_nn h' h
theorem add_le_add' {a b c d : K} (h : a ≤ b) (h' : c ≤ d) : a + c ≤ b + d :=
  le_by (nn_add (sub_nn h) (sub_nn h')) (ring_eq [a, b, c, d])
theorem mul_le_l {a b c : K} (hc : 0 ≤ c) (h : a ≤ b) : c * a ≤ c * b :=
  le_by (nn_mul hc (sub_nn h)) (ring_eq [a, b, c])
theorem mul_le_r {a b c : K} (hc : 0 ≤ c) (h : a ≤ b) : a * c ≤ b * c :=
  le_by (nn_mul hc (sub_nn h)) (ring_eq [a, b, c])
theorem nat_nn : ∀ n : Nat, (0 : K) ≤ CSemi.nat n
  | 0 => le_rfl'
  | n + 1 => by rw [CSemi.nat_succ]; exact nn_add (nat_nn n) one_nn
theorem nat_pos' {n : Nat} (h : 0 < n) : (0 : K) < CSemi.nat n := by
  cases n with
  | zero => exact absurd h (Nat.lt_irrefl 0)
  | succ n => rw [CSemi.nat_succ]; exact nn_add_pos (nat_nn n) one_pos'
theorem nat_le {a b : Nat} (h : a ≤ b) : (CSemi.nat a : K) ≤ CSemi.nat b := by
  obtain ⟨c, rfl⟩ := Nat.exists_eq_add_of_le h
  rw [nat_add]
  generalize (CSemi.nat a : K) = x
  have hc : (0 : K) ≤ CSemi.nat c := nat_nn c
  generalize (CSemi.nat c : K) = y at hc
  exact le_by hc (ring_eq [x, y])
theorem two_pos' : (0 : K) < 2 := nat_pos' (by decide)

theorem mul_inv' {a : K} (h : a ≠ 0) : a * inv a = 1 := OField.mul_inv a h
theorem mul_eq_zero' {a b : K} (h : a * b = 0) : a = 0 ∨ b = 0 := by
  rcases Decidable.em (a = 0) with h1 | h1
  · exact .inl h1
  · exact .inr (lc2 [a, b, inv a] (inv a) h (-b) (mul_inv' h1))
theorem mul_ne {a b : K} (h : a ≠ 0) (h' : b ≠ 0) : a * b ≠ 0 := fun e =>
  (mul_eq_zero' e).elim h h'
theorem neg_ne {a : K} (h : a ≠ 0) : -a ≠ 0 := fun e => h (lc1 [a] (-1) e)
theorem pos_mul {a b : K} (h : 0 < a) (h' : 0 < b) : 0 < a * b :=
  lt_of_le_ne (nn_mul (le_of_lt' h) (le_of_lt' h')) (mul_ne (ne_of_lt' h) (ne_of_lt' h'))
theorem inv_ne {a : K} (h : a ≠ 0) : inv a ≠ 0 := by
  intro e
  have hi := mul_inv' h
  rw [e] at hi; exact one_ne (lc1 [a] (-1) hi)
theorem sq_nn (a : K) : 0 ≤ a * a := by
  rcases OField.le_total 0 a with h | h
  · exact nn_mul h h
  · have h1 := sub_nn h
    exact le_by (nn_mul h1 h1) (ring_eq [a])
theorem inv_pos' {a : K} (h : 0 < a) : 0 < inv a := by
  have hn := ne_of_lt' h
  refine lt_of_le_ne ?_ (inv_ne hn)
  have h1 := nn_mul (le_of_lt' h) (sq_nn (inv a))
  have e : a * (inv a * inv a) = inv a := lc1 [a, inv a] (inv a) (mul_inv' hn)
  rw [e] at h1; exact h1
theorem le_of_mul_le {a b c : K} (hc : 0 < c) (h : c * a ≤ c * b) : a ≤ b := by
  have h1 := mul_le_l (le_of_lt' (inv_pos' hc)) h
  have hi := mul_inv' (ne_of_lt' hc)
  have e1 : inv c * (c * a) = a := lc1 [a, c, inv c] a hi
  have e2 : inv c * (c * b) = b := lc1 [b, c, inv c] b hi
  rw [e1, e2] at h1; exact h1
theorem mul_lt_l {a b c : K} (hc : 0 < c) (h : a < b) : c * a < c * b :=
  fun e => h (le_of_mul_le hc e)
theorem add_lt_add' {a b c d : K} (h : a < b) (h' : c < d) : a + c < b + d :=
  lt_by (pos_add_nn (sub_pos' h) (le_of_lt' (sub_pos' h'))) (ring_eq [a, b, c, d])
theorem left_zero {a b : K} (ha : 0 ≤ a) (hb : 0 ≤ b) (h : a + b ≤ 0) : a = 0 :=
  OField.le_antisymm _ _ (le_tr (le_by hb (ring_eq [a, b])) h) ha
theorem right_zero {a b : K} (ha : 0 ≤ a) (hb : 0 ≤ b) (h : a + b ≤ 0) : b = 0 :=
  OField.le_antisymm _ _ (le_tr (le_by ha (ring_eq [a, b])) h) hb

/-- Absolute value. -/
def ab (x : K) : K := if 0 ≤ x then x else -x

theorem ab_nn' {x : K} (h : 0 ≤ x) : ab x = x := ite_eq_left h
theorem ab_np {x : K} (h : x ≤ 0) : ab x = -x := by
  unfold ab
  split
  · rename_i h'
    have : x = 0 := OField.le_antisymm _ _ h h'
    rw [this]; exact ring_eq []
  · rfl
theorem ab_cases (x : K) : (0 ≤ x ∧ ab x = x) ∨ (x ≤ 0 ∧ ab x = -x) := by
  rcases OField.le_total 0 x with h | h
  · exact .inl ⟨h, ab_nn' h⟩
  · exact .inr ⟨h, ab_np h⟩
theorem ab_nn (x : K) : 0 ≤ ab x := by
  rcases ab_cases x with ⟨h, e⟩ | ⟨h, e⟩ <;> rw [e]
  · exact h
  · exact le_by (sub_nn h) (ring_eq [x])
theorem le_ab (x : K) : x ≤ ab x := by
  rcases ab_cases x with ⟨h, e⟩ | ⟨h, e⟩ <;> rw [e]
  · exact le_rfl'
  · have h1 := sub_nn h
    exact le_by (nn_add h1 h1) (ring_eq [x])
theorem neg_le_ab (x : K) : -x ≤ ab x := by
  rcases ab_cases x with ⟨h, e⟩ | ⟨h, e⟩ <;> rw [e]
  · exact le_by (nn_add h h) (ring_eq [x])
  · exact le_rfl'
theorem ab_le {x t : K} (h : x ≤ t) (h' : -x ≤ t) : ab x ≤ t := by
  rcases ab_cases x with ⟨_, e⟩ | ⟨_, e⟩ <;> rw [e]
  · exact h
  · exact h'
theorem ab_zero : ab (0 : K) = 0 := ab_nn' le_rfl'
theorem ab_neg (x : K) : ab (-x) = ab x := by
  refine OField.le_antisymm _ _ (ab_le (neg_le_ab x) ?_) (ab_le ?_ (le_ab (-x)))
  · have e : - -x = x := ring_eq [x]
    rw [e]; exact le_ab x
  · have h := neg_le_ab (-x)
    have e : - -x = x := ring_eq [x]
    rw [e] at h; exact h
theorem ab_add (x y : K) : ab (x + y) ≤ ab x + ab y := by
  refine ab_le (add_le_add' (le_ab x) (le_ab y)) ?_
  have e : -(x + y) = -x + -y := ring_eq [x, y]
  rw [e]; exact add_le_add' (neg_le_ab x) (neg_le_ab y)
theorem ab_sub (x y : K) : ab (x - y) ≤ ab x + ab y := by
  have h := ab_add x (-y)
  rw [ab_neg] at h
  have e : x - y = x + -y := ring_eq [x, y]
  rw [e]; exact h
theorem ab_mul (x y : K) : ab (x * y) = ab x * ab y := by
  rcases ab_cases x with ⟨h, e⟩ | ⟨h, e⟩ <;> rcases ab_cases y with ⟨h', e'⟩ | ⟨h', e'⟩ <;>
    rw [e, e']
  · exact ab_nn' (nn_mul h h')
  · rw [ab_np (le_by (nn_mul h (sub_nn h')) (ring_eq [x, y]))]; exact ring_eq [x, y]
  · rw [ab_np (le_by (nn_mul (sub_nn h) h') (ring_eq [x, y]))]; exact ring_eq [x, y]
  · rw [ab_nn' (by
      have h1 := nn_mul (sub_nn h) (sub_nn h')
      exact le_by h1 (ring_eq [x, y]))]
    exact ring_eq [x, y]
theorem ab_eq_zero {x : K} (h : ab x = 0) : x = 0 :=
  OField.le_antisymm _ _ (h ▸ le_ab x) (by
    have h1 := neg_le_ab x
    rw [h] at h1
    exact le_by (sub_nn h1) (ring_eq [x]))
theorem ab_pos {x : K} (h : x ≠ 0) : 0 < ab x :=
  lt_of_le_ne (ab_nn x) (fun e => h (ab_eq_zero e))
theorem ab_ab (x : K) : ab (ab x) = ab x := ab_nn' (ab_nn x)
theorem ab_one : ab (1 : K) = 1 := ab_nn' one_nn

/-- Finite sum `f 0 + … + f (n-1)`. -/
def S : Nat → (Nat → K) → K
  | 0, _ => 0
  | n + 1, f => S n f + f n

theorem S_congr {n : Nat} {f g : Nat → K} (h : ∀ i, i < n → f i = g i) : S n f = S n g := by
  induction n with
  | zero => rfl
  | succ n ih =>
    show S n f + f n = S n g + g n
    rw [ih (fun i hi => h i (Nat.lt_succ_of_lt hi)), h n (Nat.lt_succ_self n)]

theorem S_zero {n : Nat} {f : Nat → K} (h : ∀ i, i < n → f i = 0) : S n f = 0 := by
  induction n with
  | zero => rfl
  | succ n ih =>
    show S n f + f n = 0
    rw [ih (fun i hi => h i (Nat.lt_succ_of_lt hi)), h n (Nat.lt_succ_self n)]; exact ring_eq []

theorem S_add (n : Nat) (f g : Nat → K) : S n (fun i => f i + g i) = S n f + S n g := by
  induction n with
  | zero => exact (ring_eq [] : (0 : K) = 0 + 0)
  | succ n ih =>
    show S n (fun i => f i + g i) + (f n + g n) = (S n f + f n) + (S n g + g n)
    rw [ih]; exact ring_eq [S n f, S n g, f n, g n]

theorem S_mul (n : Nat) (a : K) (f : Nat → K) : S n (fun i => a * f i) = a * S n f := by
  induction n with
  | zero => exact (ring_eq [a] : (0 : K) = a * 0)
  | succ n ih =>
    show S n (fun i => a * f i) + a * f n = a * (S n f + f n)
    rw [ih]; exact ring_eq [a, S n f, f n]

theorem S_mul_r (n : Nat) (a : K) (f : Nat → K) : S n (fun i => f i * a) = S n f * a := by
  rw [CSemi.mul_comm (S n f), ← S_mul]
  exact S_congr (fun i _ => CSemi.mul_comm _ _)

theorem S_neg (n : Nat) (f : Nat → K) : S n (fun i => -f i) = -S n f := by
  have h := S_mul n (-1) f
  have e : (-1) * S n f = -S n f := ring_eq [S n f]
  rw [← e, ← h]
  exact S_congr (fun i _ => ring_eq [f i])

theorem S_sub (n : Nat) (f g : Nat → K) : S n (fun i => f i - g i) = S n f - S n g := by
  have h := S_add n f (fun i => -g i)
  rw [S_neg] at h
  have e : S n f - S n g = S n f + -S n g := ring_eq [S n f, S n g]
  rw [e, ← h]
  exact S_congr (fun i _ => ring_eq [f i, g i])

theorem S_le {n : Nat} {f g : Nat → K} (h : ∀ i, i < n → f i ≤ g i) : S n f ≤ S n g := by
  induction n with
  | zero => exact le_rfl'
  | succ n ih =>
    exact add_le_add' (ih (fun i hi => h i (Nat.lt_succ_of_lt hi))) (h n (Nat.lt_succ_self n))

theorem S_nn {n : Nat} {f : Nat → K} (h : ∀ i, i < n → 0 ≤ f i) : 0 ≤ S n f := by
  have h1 := S_le (f := fun _ => 0) h
  rw [S_zero (fun _ _ => rfl)] at h1; exact h1

theorem S_term {n : Nat} {f : Nat → K} (h : ∀ i, i < n → 0 ≤ f i) {p : Nat} (hp : p < n) :
    f p ≤ S n f := by
  induction n with
  | zero => exact absurd hp (Nat.not_lt_zero p)
  | succ n ih =>
    have h' : ∀ i, i < n → 0 ≤ f i := fun i hi => h i (Nat.lt_succ_of_lt hi)
    have b := h n (Nat.lt_succ_self n)
    have c := S_nn h'
    show f p ≤ S n f + f n
    rcases Nat.lt_or_ge p n with q | q
    · exact le_tr (ih h' q) (le_by b (ring_eq [S n f, f n]))
    · have e : p = n := by omega
      subst e; exact le_by c (ring_eq [S p f, f p])

theorem S_all_zero {n : Nat} {f : Nat → K} (h : ∀ i, i < n → 0 ≤ f i) (h0 : S n f ≤ 0) :
    ∀ i, i < n → f i = 0 := fun i hi =>
  OField.le_antisymm _ _ (le_tr (S_term h hi) h0) (h i hi)

theorem S_single {n p : Nat} (hp : p < n) (a : K) : S n (fun i => if i = p then a else 0) = a := by
  induction n with
  | zero => exact absurd hp (Nat.not_lt_zero p)
  | succ n ih =>
    show S n (fun i => if i = p then a else 0) + (if n = p then a else 0) = a
    rcases Nat.lt_or_ge p n with q | q
    · rw [ih q, ite_eq_right (by omega)]; exact ring_eq [a]
    · have e : n = p := by omega
      rw [ite_eq_left e, S_zero (fun i hi => ite_eq_right (by omega))]; exact ring_eq [a]

/-- Sum of `f` against an indicator of one index. -/
theorem S_pick {n p : Nat} (hp : p < n) (f : Nat → K) :
    S n (fun i => (if i = p then 1 else 0) * f i) = f p := by
  rw [← S_single hp (f p)]
  refine S_congr (fun i _ => ?_)
  rcases Decidable.em (i = p) with e | e
  · rw [ite_eq_left e, ite_eq_left e, e]; exact ring_eq [f p]
  · rw [ite_eq_right e, ite_eq_right e]; exact ring_eq [f i]

theorem S_pick_r {n p : Nat} (hp : p < n) (f : Nat → K) :
    S n (fun i => f i * (if i = p then 1 else 0)) = f p := by
  rw [← S_pick hp f]; exact S_congr (fun i _ => CSemi.mul_comm _ _)

theorem S_swap (n m : Nat) (f : Nat → Nat → K) :
    S n (fun i => S m (fun j => f i j)) = S m (fun j => S n (fun i => f i j)) := by
  induction n with
  | zero => exact (S_zero (fun _ _ => rfl)).symm
  | succ n ih =>
    show S n (fun i => S m (fun j => f i j)) + S m (fun j => f n j) = _
    rw [ih, ← S_add]; rfl

theorem S_tail {R d : Nat} {f : Nat → K} (hR : R ≤ d) (h : ∀ i, R ≤ i → i < d → f i = 0) :
    S d f = S R f := by
  induction d with
  | zero => have e : R = 0 := by omega
            subst e; rfl
  | succ d ih =>
    rcases Nat.lt_or_ge d R with q | q
    · have e : R = d + 1 := by omega
      subst e; rfl
    · show S d f + f d = S R f
      rw [ih q (fun i h1 h2 => h i h1 (by omega)), h d q (by omega)]
      exact ring_eq [S R f]

theorem ab_S (n : Nat) (f : Nat → K) : ab (S n f) ≤ S n (fun i => ab (f i)) := by
  induction n with
  | zero => exact le_eq ab_zero
  | succ n ih => exact le_tr (ab_add _ _) (add_le_add' ih le_rfl')

theorem S_const (n : Nat) (a : K) : S n (fun _ => a) = CSemi.nat n * a := by
  induction n with
  | zero => exact (ring_eq [a] : (0 : K) = 0 * a)
  | succ n ih =>
    show S n (fun _ => a) + a = _
    rw [ih, CSemi.nat_succ]
    generalize (CSemi.nat n : K) = x
    exact (ring_eq [x, a] : x * a + a = (x + 1) * a)

/-- Finite search over a decidable predicate. -/
theorem search {P : Nat → Prop} (hd : ∀ i, P i ∨ ¬ P i) :
    ∀ n, (∃ p, p < n ∧ P p) ∨ (∀ p, p < n → ¬ P p)
  | 0 => .inr (fun p hp => absurd hp (Nat.not_lt_zero p))
  | n + 1 => by
    rcases search hd n with ⟨p, hp, h⟩ | h
    · exact .inl ⟨p, Nat.lt_succ_of_lt hp, h⟩
    · rcases hd n with z | z
      · exact .inl ⟨n, Nat.lt_succ_self n, z⟩
      · refine .inr (fun p hp => ?_)
        rcases Nat.lt_or_ge p n with q | q
        · exact h p q
        · have e : p = n := by omega
          subst e; exact z

theorem ne_search (f : Nat → K) (n : Nat) : (∃ p, p < n ∧ f p ≠ 0) ∨ (∀ p, p < n → f p = 0) := by
  rcases search (P := fun p => f p ≠ 0) (fun i => Decidable.em _) n with h | h
  · exact .inl h
  · exact .inr (fun p hp => Decidable.not_not.1 (h p hp))

/-- Finite choice below a numeral, by induction. -/
theorem fin_choice {α : Type v} [Inhabited α] {P : Nat → α → Prop} :
    ∀ n, (∀ i, i < n → ∃ a, P i a) → ∃ f : Nat → α, ∀ i, i < n → P i (f i)
  | 0, _ => ⟨fun _ => default, fun i hi => absurd hi (Nat.not_lt_zero i)⟩
  | n + 1, h => by
    obtain ⟨f, hf⟩ := fin_choice n (fun i hi => h i (Nat.lt_succ_of_lt hi))
    obtain ⟨a, ha⟩ := h n (Nat.lt_succ_self n)
    refine ⟨fun i => if i = n then a else f i, fun i hi => ?_⟩
    rcases Decidable.em (i = n) with e | e
    · show P i (if i = n then a else f i)
      rw [ite_eq_left e, e]; exact ha
    · show P i (if i = n then a else f i)
      rw [ite_eq_right e]; exact hf i (by omega)

/-- Number of indices below `n` satisfying a boolean predicate. -/
def cnt : Nat → (Nat → Bool) → Nat
  | 0, _ => 0
  | n + 1, s => cnt n s + (if s n = true then 1 else 0)

theorem cnt_mono {n : Nat} {s t : Nat → Bool} (h : ∀ i, i < n → s i = true → t i = true) :
    cnt n s ≤ cnt n t := by
  induction n with
  | zero => exact Nat.le_refl 0
  | succ n ih =>
    have h1 := ih (fun i hi => h i (Nat.lt_succ_of_lt hi))
    have h2 := h n (Nat.lt_succ_self n)
    show cnt n s + _ ≤ cnt n t + _
    split
    · rename_i h3
      rw [ite_eq_left (h2 h3)]; omega
    · omega

theorem cnt_le (n : Nat) (s : Nat → Bool) : cnt n s ≤ n := by
  induction n with
  | zero => exact Nat.le_refl 0
  | succ n ih => show cnt n s + _ ≤ n + 1; split <;> omega

theorem cnt_compl (n : Nat) (s : Nat → Bool) : cnt n s + cnt n (fun i => !s i) = n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    show cnt n s + (if s n = true then 1 else 0) +
      (cnt n (fun i => !s i) + (if (!s n) = true then 1 else 0)) = n + 1
    cases h : s n
    · rw [ite_eq_right (by decide), ite_eq_left (by decide)]; omega
    · rw [ite_eq_left (by decide), ite_eq_right (by decide)]; omega

theorem cnt_or (n : Nat) (s t : Nat → Bool) : cnt n (fun i => s i || t i) ≤ cnt n s + cnt n t := by
  induction n with
  | zero => exact Nat.le_refl 0
  | succ n ih =>
    show cnt n (fun i => s i || t i) + (if (s n || t n) = true then 1 else 0) ≤
      cnt n s + (if s n = true then 1 else 0) + (cnt n t + (if t n = true then 1 else 0))
    cases s n <;> cases t n <;>
      simp only [Bool.or_false, Bool.or_true, reduceIte, Bool.false_eq_true] <;> omega

/-- Not everything is covered when the count is small. -/
theorem cnt_lt {n : Nat} {s : Nat → Bool} (h : cnt n s < n) : ∃ i, i < n ∧ s i = false := by
  rcases search (P := fun i => s i = false) (fun i => Decidable.em _) n with h1 | h1
  · exact h1
  · have h2 := cnt_mono (n := n) (s := fun _ => true) (t := s) (fun i hi _ => by
      have := h1 i hi
      cases h3 : s i
      · exact absurd h3 this
      · rfl)
    have h3 : cnt n (fun _ => true) = n := by
      have := cnt_compl n (fun _ => false)
      have h4 : cnt n (fun _ => false) = 0 := by
        clear h h1 h2 this
        induction n with
        | zero => rfl
        | succ n ih => show cnt n _ + 0 = 0; omega
      rw [h4] at this; simpa using this
    omega

theorem S_cnt (n : Nat) (s : Nat → Bool) (a : K) :
    S n (fun i => if s i = true then a else 0) = CSemi.nat (cnt n s) * a := by
  induction n with
  | zero => exact (ring_eq [a] : (0 : K) = 0 * a)
  | succ n ih =>
    show S n (fun i => if s i = true then a else 0) + (if s n = true then a else 0) =
      CSemi.nat (cnt n s + (if s n = true then 1 else 0)) * a
    rw [ih, nat_add]
    generalize (CSemi.nat (cnt n s) : K) = x
    split
    · exact (ring_eq [x, a] : x * a + a = (x + 1) * a)
    · exact (ring_eq [x, a] : x * a + 0 = (x + 0) * a)
end

end ZRC
