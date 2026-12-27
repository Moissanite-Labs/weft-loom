import Init

open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false

namespace GridResilience

/-! ## 0. Toolkit: order facts and finite sums over a linearly ordered field

Every later theorem is stated for an arbitrary linearly ordered field `K`. The rationals are one, and so are
the real numbers. The certificate checker computes with `Rat`; `Emb` below carries its answers to any `K`. -/

section Order
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

theorem mul_nonneg {a b : K} (ha : 0 ≤ a) (hb : 0 ≤ b) : 0 ≤ a * b := OrderedRing.mul_nonneg ha hb
theorem mul_pos {a b : K} (ha : 0 < a) (hb : 0 < b) : 0 < a * b := OrderedRing.mul_pos ha hb
theorem lt_or_le (a b : K) : a < b ∨ b ≤ a := by grind

theorem sq_nonneg (x : K) : 0 ≤ x * x := by
  rcases Std.le_total (a := 0) (b := x) with h | h
  · exact mul_nonneg h h
  · have := mul_nonneg (a := -x) (b := -x) (by grind) (by grind)
    grind

theorem sq_pos {x : K} (h : x ≠ 0) : 0 < x * x := by
  have := sq_nonneg x
  by_cases e : x * x = 0
  · exact absurd (by grind) h
  · grind

theorem mul_le_mul_left {a b c : K} (hc : 0 ≤ c) (h : a ≤ b) : c * a ≤ c * b := by
  have := mul_nonneg hc (show 0 ≤ b - a by grind)
  grind

theorem mul_lt_mul_left {a b c : K} (hc : 0 < c) (h : a < b) : c * a < c * b := by
  have := mul_pos hc (show 0 < b - a by grind)
  grind

theorem le_of_mul_le_mul {a b c : K} (hc : 0 < c) (h : c * a ≤ c * b) : a ≤ b := by
  rcases lt_or_le b a with k | k
  · have := mul_lt_mul_left hc k; grind
  · exact k

theorem lt_of_mul_lt_mul {a b c : K} (hc : 0 < c) (h : c * a < c * b) : a < b := by
  rcases lt_or_le a b with k | k
  · exact k
  · have := mul_le_mul_left (c := c) (by grind) k; grind

theorem pos_of_mul_pos {a b : K} (ha : 0 < a) (h : 0 < a * b) : 0 < b := by
  rcases lt_or_le 0 b with k | k
  · exact k
  · have := mul_nonneg (a := a) (b := -b) (by grind) (by grind)
    grind

theorem nonneg_of_mul_nonneg {a b : K} (ha : 0 < a) (h : 0 ≤ a * b) : 0 ≤ b := by
  rcases lt_or_le b 0 with k | k
  · have := mul_pos (a := a) (b := -b) ha (by grind)
    grind
  · exact k

theorem inv_pos {a : K} (h : 0 < a) : 0 < a⁻¹ := by
  have e : a * a⁻¹ = 1 := by grind
  exact pos_of_mul_pos h (by grind)

theorem div_pos {a b : K} (ha : 0 < a) (hb : 0 < b) : 0 < a / b := by
  have := mul_pos ha (inv_pos hb); grind

theorem div_nonneg {a b : K} (ha : 0 ≤ a) (hb : 0 < b) : 0 ≤ a / b := by
  have := mul_nonneg ha (show 0 ≤ b⁻¹ by have := inv_pos hb; grind); grind

theorem mul_div_self {b c : K} (hc : 0 < c) : c * (b / c) = b := by
  have : c ≠ 0 := by grind
  grind

theorem le_div_iff {a b c : K} (hc : 0 < c) : a ≤ b / c ↔ c * a ≤ b := by
  constructor
  · intro h; have := mul_le_mul_left (c := c) (by grind) h; rwa [mul_div_self hc] at this
  · intro h; exact le_of_mul_le_mul hc (by rwa [mul_div_self hc])

theorem div_le_iff {a b c : K} (hc : 0 < c) : b / c ≤ a ↔ b ≤ c * a := by
  constructor
  · intro h; have := mul_le_mul_left (c := c) (by grind) h; rwa [mul_div_self hc] at this
  · intro h; exact le_of_mul_le_mul hc (by rwa [mul_div_self hc])

theorem lt_div_iff {a b c : K} (hc : 0 < c) : a < b / c ↔ c * a < b := by
  constructor
  · intro h; have := mul_lt_mul_left hc h; rwa [mul_div_self hc] at this
  · intro h; exact lt_of_mul_lt_mul hc (by rwa [mul_div_self hc])

theorem div_lt_iff {a b c : K} (hc : 0 < c) : b / c < a ↔ b < c * a := by
  constructor
  · intro h; have := mul_lt_mul_left hc h; rwa [mul_div_self hc] at this
  · intro h; exact lt_of_mul_lt_mul hc (by rwa [mul_div_self hc])

/-- `Within c x` says `|x| ≤ c`. -/
def Within (c x : K) : Prop := -c ≤ x ∧ x ≤ c

theorem within_iff_sq {x c : K} (hc : 0 ≤ c) : Within c x ↔ x * x ≤ c * c := by
  constructor
  · intro h; have := mul_nonneg (show 0 ≤ c - x by grind [Within]) (show 0 ≤ c + x by grind [Within]); grind
  · intro h
    constructor
    · rcases lt_or_le x (-c) with k | k
      · have := mul_pos (a := -x - c) (b := -x + c) (by grind) (by grind); grind
      · exact k
    · rcases lt_or_le c x with k | k
      · have := mul_pos (a := x - c) (b := x + c) (by grind) (by grind); grind
      · exact k

theorem within_mul {k x : K} (hk : 0 ≤ k) (h : Within 1 x) : Within k (k * x) := by
  have a := mul_le_mul_left hk h.1
  have b := mul_le_mul_left hk h.2
  constructor <;> grind
end Order

/-! ### Finite sums -/
section Sum
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- `f 0 + ... + f (n-1)`. -/
def sum : Nat → (Nat → K) → K
  | 0, _ => 0
  | n + 1, f => sum n f + f n

theorem sum_congr {f g : Nat → K} : ∀ {n : Nat}, (∀ i, i < n → f i = g i) → sum n f = sum n g
  | 0, _ => rfl
  | n + 1, h => by
    show sum n f + f n = sum n g + g n
    rw [sum_congr fun i hi => h i (Nat.lt_succ_of_lt hi), h n (Nat.lt_succ_self n)]

theorem sum_zero (n : Nat) : sum n (fun _ => (0 : K)) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => show sum n _ + 0 = 0; rw [ih]; grind

theorem sum_add (f g : Nat → K) (n : Nat) : sum n (fun i => f i + g i) = sum n f + sum n g := by
  induction n with
  | zero => show (0 : K) = 0 + 0; grind
  | succ n ih => show sum n _ + (f n + g n) = (sum n f + f n) + (sum n g + g n); rw [ih]; grind

theorem sum_mul (a : K) (f : Nat → K) (n : Nat) : sum n (fun i => a * f i) = a * sum n f := by
  induction n with
  | zero => show (0 : K) = a * 0; grind
  | succ n ih => show sum n _ + a * f n = a * (sum n f + f n); rw [ih]; grind

theorem sum_sub (f g : Nat → K) (n : Nat) : sum n (fun i => f i - g i) = sum n f - sum n g := by
  induction n with
  | zero => show (0 : K) = 0 - 0; grind
  | succ n ih => show sum n _ + (f n - g n) = (sum n f + f n) - (sum n g + g n); rw [ih]; grind

theorem sum_comm (f : Nat → Nat → K) (m n : Nat) :
    sum m (fun i => sum n (f i)) = sum n (fun j => sum m fun i => f i j) := by
  induction m with
  | zero => exact (sum_zero n).symm
  | succ m ih =>
    show sum m _ + sum n (f m) = sum n (fun j => sum m (fun i => f i j) + f m j)
    rw [ih, sum_add]

theorem sum_le {f g : Nat → K} : ∀ {n : Nat}, (∀ i, i < n → f i ≤ g i) → sum n f ≤ sum n g
  | 0, _ => Std.le_refl 0
  | n + 1, h => by
    have a := sum_le fun i hi => h i (Nat.lt_succ_of_lt hi)
    have b := h n (Nat.lt_succ_self n)
    show sum n f + f n ≤ sum n g + g n
    grind

theorem sum_nonneg {f : Nat → K} {n : Nat} (h : ∀ i, i < n → 0 ≤ f i) : 0 ≤ sum n f := by
  have := sum_le h; rw [sum_zero] at this; exact this

theorem sum_eq_zero {f : Nat → K} : ∀ {n : Nat}, (∀ i, i < n → 0 ≤ f i) → sum n f = 0 →
    ∀ i, i < n → f i = 0
  | 0, _, _, i, hi => absurd hi (Nat.not_lt_zero i)
  | n + 1, h, e, i, hi => by
    have a := sum_nonneg fun i hi => h i (Nat.lt_succ_of_lt hi)
    have b := h n (Nat.lt_succ_self n)
    have e' : sum n f + f n = 0 := e
    rcases Nat.lt_succ_iff_lt_or_eq.1 hi with k | k
    · exact sum_eq_zero (fun i hi => h i (Nat.lt_succ_of_lt hi)) (by grind) i k
    · rw [k]; grind

/-- One term taken out of a sum. -/
theorem sum_split (f : Nat → K) {l : Nat} : ∀ {n : Nat}, l < n →
    sum n f = f l + sum n (fun i => if i = l then 0 else f i)
  | 0, h => absurd h (Nat.not_lt_zero l)
  | n + 1, h => by
    show sum n f + f n = f l + (sum n _ + if n = l then 0 else f n)
    by_cases e : n = l
    · subst e
      rw [sum_congr (n := n) (f := fun i => if i = n then 0 else f i) (g := f)
        fun i hi => by simp [Nat.ne_of_lt hi]]
      simp; grind
    · rw [sum_split f (show l < n by omega)]; simp only [e, ite_false]; grind

theorem le_sum {f : Nat → K} {n l : Nat} (h : ∀ i, i < n → 0 ≤ f i) (hl : l < n) : f l ≤ sum n f := by
  rw [sum_split f hl]
  have : 0 ≤ sum n (fun i => if i = l then 0 else f i) := sum_nonneg fun i hi => by
    by_cases e : i = l
    · simp [e]
    · simp only [e, ite_false]; exact h i hi
  grind

theorem sum_pos {f : Nat → K} {n l : Nat} (h : ∀ i, i < n → 0 ≤ f i) (hl : l < n) (p : 0 < f l) :
    0 < sum n f := Std.lt_of_lt_of_le p (le_sum h hl)

theorem sum_within {f c : Nat → K} {n : Nat} (h : ∀ i, i < n → Within (c i) (f i)) :
    Within (sum n c) (sum n f) := by
  constructor
  · have := sum_le (f := fun i => -1 * c i) (g := f) (n := n) fun i hi => by have := (h i hi).1; grind
    rw [sum_mul] at this; grind
  · exact sum_le fun i hi => (h i hi).2

/-- `1` where the indices agree, `0` elsewhere. -/
def delta (a b : Nat) : K := if a = b then 1 else 0

theorem delta_self (a : Nat) : delta a a = (1 : K) := by simp [delta]
theorem delta_ne {a b : Nat} (h : a ≠ b) : delta a b = (0 : K) := by simp [delta, h]

theorem sum_delta (x : Nat → K) {k n : Nat} (h : k < n) : sum n (fun i => x i * delta k i) = x k := by
  rw [sum_split _ h, delta_self, sum_congr (g := fun _ => 0), sum_zero]
  · grind
  · intro i _
    by_cases e : i = k
    · simp [e]
    · simp only [e, ite_false]; rw [delta_ne (Ne.symm e)]; grind

/-- `n` as an element of `K`. -/
def nat : Nat → K
  | 0 => 0
  | n + 1 => nat n + 1

theorem nat_nonneg : ∀ n, (0 : K) ≤ nat n
  | 0 => Std.le_refl _
  | n + 1 => by have := nat_nonneg n; show (0 : K) ≤ nat n + 1; grind

theorem nat_pos {n : Nat} (h : 0 < n) : (0 : K) < nat n := by
  obtain ⟨k, rfl⟩ : ∃ k, n = k + 1 := ⟨n - 1, by omega⟩
  have := nat_nonneg (K := K) k
  show 0 < nat k + 1
  grind

theorem sum_const (c : K) (n : Nat) : sum n (fun _ => c) = nat n * c := by
  induction n with
  | zero => show (0 : K) = 0 * c; grind
  | succ n ih => show sum n _ + c = (nat n + 1) * c; rw [ih]; grind

/-- **Weighted Cauchy inequality** in the form used for energies: with weights `r > 0`,
`(sum f g)^2 ≤ (sum r f^2) (sum g^2 / r)`. -/
theorem cauchy {r f g : Nat → K} {n : Nat} (hr : ∀ i, i < n → 0 < r i) :
    sum n (fun i => f i * g i) * sum n (fun i => f i * g i)
      ≤ sum n (fun i => r i * (f i * f i)) * sum n (fun i => (r i)⁻¹ * (g i * g i)) := by
  have A : 0 ≤ sum n (fun i => r i * (f i * f i)) :=
    sum_nonneg fun i hi => mul_nonneg (by have := hr i hi; grind) (sq_nonneg _)
  have B : 0 ≤ sum n (fun i => (r i)⁻¹ * (g i * g i)) :=
    sum_nonneg fun i hi => mul_nonneg (by have := inv_pos (hr i hi); grind) (sq_nonneg _)
  -- the quadratic `sum r (a f + b g / r)^2` is nonnegative for all `a`, `b`
  have q : ∀ a b : K, 0 ≤ a * a * sum n (fun i => r i * (f i * f i)) + 2 * (a * b) * sum n (fun i => f i * g i)
      + b * b * sum n (fun i => (r i)⁻¹ * (g i * g i)) := by
    intro a b
    rw [← sum_mul, ← sum_mul, ← sum_mul, ← sum_add, ← sum_add]
    refine sum_nonneg fun i hi => ?_
    have h0 : r i ≠ 0 := by have := hr i hi; grind
    have := mul_nonneg (show 0 ≤ r i by have := hr i hi; grind) (sq_nonneg (a * f i + b * ((r i)⁻¹ * g i)))
    grind
  generalize sum n (fun i => r i * (f i * f i)) = X at *
  generalize sum n (fun i => (r i)⁻¹ * (g i * g i)) = Y at *
  generalize sum n (fun i => f i * g i) = Z at *
  by_cases h : X = 0
  · by_cases z : Z = 0
    · subst z; subst h; grind
    · exfalso
      have s := sq_pos z
      have t := mul_nonneg B (Std.le_of_lt s)
      subst h
      have e := q (-(Y + 1) / Z) 1
      have : (-(Y + 1) / Z) * Z = -(Y + 1) := by grind
      grind
  · have p : 0 < X := by grind
    have := q (-Z) X
    refine le_of_mul_le_mul p ?_
    grind
end Sum

/-! ### Exact rationals inside an arbitrary ordered field -/

/-- An embedding of the rationals that respects arithmetic and order. -/
structure Emb {K : Type} [Field K] [LE K] [LT K] (φ : Rat → K) : Prop where
  add : ∀ a b, φ (a + b) = φ a + φ b
  mul : ∀ a b, φ (a * b) = φ a * φ b
  one : φ 1 = 1
  pos : ∀ a, 0 < a → 0 < φ a

namespace Emb
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {φ : Rat → K} (E : Emb φ)
include E

theorem zero : φ 0 = 0 := by have := E.add 0 0; rw [Rat.add_zero] at this; grind
theorem neg (a : Rat) : φ (-a) = -φ a := by
  have := E.add a (-a); rw [Rat.add_neg_cancel, E.zero] at this; grind
theorem sub (a b : Rat) : φ (a - b) = φ a - φ b := by rw [Rat.sub_eq_add_neg, E.add, E.neg]; grind
theorem lt {a b : Rat} : φ a < φ b ↔ a < b := by
  constructor
  · intro h
    rcases lt_or_le a b with k | k
    · exact k
    · exfalso
      by_cases e : a = b
      · rw [e] at h; grind
      · have := E.pos (a - b) (by grind); rw [E.sub] at this; grind
  · intro h; have := E.pos (b - a) (by grind); rw [E.sub] at this; grind
theorem le {a b : Rat} : φ a ≤ φ b ↔ a ≤ b := by
  have := E.lt (a := b) (b := a)
  constructor <;> intro h <;> grind
theorem inj {a b : Rat} : φ a = φ b ↔ a = b := by
  constructor
  · intro h; have p := E.le (a := a) (b := b); have q := E.le (a := b) (b := a); grind
  · intro h; rw [h]
theorem sum (f : Nat → Rat) (n : Nat) : φ (GridResilience.sum n f) = GridResilience.sum n fun i => φ (f i) := by
  induction n with
  | zero => exact E.zero
  | succ n ih => show φ (_ + _) = _ + _; rw [E.add, ih]
theorem delta (a b : Nat) : φ (GridResilience.delta a b) = GridResilience.delta a b := by
  unfold GridResilience.delta; split
  · exact E.one
  · exact E.zero
theorem inv (a : Rat) : φ a⁻¹ = (φ a)⁻¹ := by
  by_cases h : a = 0
  · subst h; rw [Rat.inv_zero, E.zero]; grind
  · have e : φ a * φ a⁻¹ = 1 := by rw [← E.mul, Rat.mul_inv_cancel a h, E.one]
    grind
theorem div (a b : Rat) : φ (a / b) = φ a / φ b := by rw [Rat.div_def, E.mul, E.inv]; grind
theorem within {c x : Rat} : Within (φ c) (φ x) ↔ Within c x := by
  unfold Within; rw [← E.neg, E.le, E.le]
end Emb

theorem emb_id : Emb (fun q : Rat => q) := ⟨fun _ _ => rfl, fun _ _ => rfl, rfl, fun _ h => h⟩

section OfRat
attribute [local instance] Ring.intCast
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- The fraction `q` read in `K`. -/
def ofRat (q : Rat) : K := ((q.num : Int) : K) * ((q.den : Int) : K)⁻¹

theorem int_pos {z : Int} (h : 0 < z) : (0 : K) < ((z : Int) : K) := by
  rcases lt_or_le (0 : K) ((z : Int) : K) with k | k
  · exact k
  · rw [← Ring.intCast_zero] at k
    have := OrderedRing.le_of_intCast_le_intCast (R := K) z 0 k
    omega

theorem ofRat_mkRat (n : Int) {d : Nat} (hd : d ≠ 0) :
    ofRat (mkRat n d) = ((n : Int) : K) * ((d : Int) : K)⁻¹ := by
  have e := (Rat.mkRat_eq_iff (mkRat n d).den_nz hd).1 (Rat.mkRat_self (mkRat n d))
  have e' := congrArg (fun z : Int => (z : K)) e
  simp only [Ring.intCast_mul] at e'
  have p := int_pos (K := K) (show (0 : Int) < (d : Int) by omega)
  have q := int_pos (K := K) (show (0 : Int) < ((mkRat n d).den : Int) by have := (mkRat n d).den_pos; omega)
  unfold ofRat
  generalize (((mkRat n d).num : Int) : K) = a at *
  generalize (((mkRat n d).den : Int) : K) = b at *
  generalize ((d : Int) : K) = c at *
  generalize ((n : Int) : K) = z at *
  have : b ≠ 0 := by grind
  have : c ≠ 0 := by grind
  grind

/-- **Every linearly ordered field contains the rationals**, so statements about all embeddings are never
empty. This is what lets a certificate made of fractions speak about real flows, angles and trajectories. -/
theorem emb_ofRat : Emb (ofRat : Rat → K) where
  add a b := by
    have ha := a.den_nz; have hb := b.den_nz
    have p := int_pos (K := K) (show (0 : Int) < (a.den : Int) by omega)
    have q := int_pos (K := K) (show (0 : Int) < (b.den : Int) by omega)
    rw [Rat.add_def', ofRat_mkRat _ (Nat.mul_ne_zero ha hb), Int.natCast_mul, Ring.intCast_mul, Ring.intCast_add,
      Ring.intCast_mul, Ring.intCast_mul]
    unfold ofRat
    generalize ((a.den : Int) : K) = c at *
    generalize ((b.den : Int) : K) = d at *
    have : c ≠ 0 := by grind
    have : d ≠ 0 := by grind
    grind
  mul a b := by
    have ha := a.den_nz; have hb := b.den_nz
    have p := int_pos (K := K) (show (0 : Int) < (a.den : Int) by omega)
    have q := int_pos (K := K) (show (0 : Int) < (b.den : Int) by omega)
    rw [Rat.mul_def', ofRat_mkRat _ (Nat.mul_ne_zero ha hb), Int.natCast_mul, Ring.intCast_mul, Ring.intCast_mul]
    unfold ofRat
    generalize ((a.den : Int) : K) = c at *
    generalize ((b.den : Int) : K) = d at *
    have : c ≠ 0 := by grind
    have : d ≠ 0 := by grind
    grind
  one := by
    show ((1 : Int) : K) * ((1 : Int) : K)⁻¹ = 1
    rw [Ring.intCast_one]; grind
  pos a h := mul_pos (int_pos (by have := Rat.num_nonneg.2 (Std.le_of_lt h); have := mt Rat.num_eq_zero.1 (show a ≠ 0 by grind); omega)) (inv_pos (int_pos (by have := a.den_pos; omega)))
end OfRat
end GridResilience
