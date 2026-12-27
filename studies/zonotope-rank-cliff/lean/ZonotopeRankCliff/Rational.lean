import ZonotopeRankCliff.Field
/-
The rational numbers `Q`, as reduced fractions, with `Classical.choice`-free arithmetic.
Core `Rat.add`, `Rat.mul` and `Rat.sub` depend on `Classical.choice`, so core `Rat` is not used.
The representation relation follows the sibling study `f0b_choi_lam_phase_diagram`.
-/
namespace ZRC

instance instCRingInt : CRing Int where
  nat n := (n : Int)
  add_assoc := Int.add_assoc
  add_comm := Int.add_comm
  mul_assoc := Int.mul_assoc
  mul_comm := Int.mul_comm
  mul_add := Int.mul_add
  zero_add := Int.zero_add
  zero_mul := Int.zero_mul
  one_mul := Int.one_mul
  nat_succ _ := rfl
  add_neg := Int.add_right_neg
  sub_eq _ _ := Int.sub_eq_add_neg

instance rfIntLit0 (l : List Int) : Rf l (.num 0) (0 : Int) := ⟨rfl⟩
instance rfIntLit1 (l : List Int) : Rf l (.num 1) (1 : Int) := ⟨rfl⟩

/-- Rational numbers as reduced fractions, so equality is literal equality. -/
structure Q where
  num : Int
  den : Nat
  den_pos : 0 < den
  red : Nat.gcd num.natAbs den = 1

namespace Q

theorem ext' : ∀ {a b : Q}, a.num = b.num → a.den = b.den → a = b
  | ⟨_, _, _, _⟩, ⟨_, _, _, _⟩, rfl, rfl => rfl

theorem den_ne (a : Q) : (a.den : Int) ≠ 0 := by have := a.den_pos; omega

theorem den_dvd {a b : Q} (h : a.num * (b.den : Int) = b.num * (a.den : Int)) : a.den ∣ b.den := by
  have h1 : a.num.natAbs * b.den = b.num.natAbs * a.den := by
    have h2 := congrArg Int.natAbs h
    rw [Int.natAbs_mul, Int.natAbs_mul, Int.natAbs_natCast, Int.natAbs_natCast] at h2
    exact h2
  have h3 : a.den ∣ a.num.natAbs * b.den := ⟨b.num.natAbs, by rw [h1, Nat.mul_comm]⟩
  exact Nat.Coprime.dvd_of_dvd_mul_left (Nat.gcd_comm _ _ ▸ a.red : Nat.gcd a.den a.num.natAbs = 1) h3

theorem eq_of_cross {a b : Q} (h : a.num * (b.den : Int) = b.num * (a.den : Int)) : a = b := by
  have hd : a.den = b.den := Nat.dvd_antisymm (den_dvd h) (den_dvd h.symm)
  refine ext' ?_ hd
  rw [hd] at h
  exact Int.eq_of_mul_eq_mul_right b.den_ne h

/-- `a` equals the fraction `n / d`. -/
def Rep (a : Q) (n : Int) (d : Nat) : Prop := a.num * (d : Int) = n * (a.den : Int) ∧ 0 < d

theorem Rep.congr {a : Q} {n n' : Int} {d d' : Nat} (h : Rep a n d) (hd' : 0 < d')
    (e : n * (d' : Int) = n' * (d : Int)) : Rep a n' d' := by
  obtain ⟨h1, hd⟩ := h
  refine ⟨Int.eq_of_mul_eq_mul_right (a := (d : Int)) (by omega) ?_, hd'⟩
  generalize (a.den : Int) = A at *
  generalize (d' : Int) = B at *
  generalize (d : Int) = D at *
  exact lc2 [a.num, A, B, D, n, n'] B h1 A e

theorem Rep.uniq {a b : Q} {n : Int} {d : Nat} (ha : Rep a n d) (hb : Rep b n d) : a = b := by
  apply eq_of_cross
  obtain ⟨h1, hd⟩ := ha
  obtain ⟨h2, _⟩ := hb
  apply Int.eq_of_mul_eq_mul_right (a := (d : Int)) (by omega)
  generalize (a.den : Int) = A at *
  generalize (b.den : Int) = B at *
  generalize (d : Int) = D at *
  exact lc2 [a.num, b.num, A, B, D, n] B h1 (-A) h2

theorem Rep.self (a : Q) : Rep a a.num a.den := ⟨rfl, a.den_pos⟩

theorem natAbs_div {n : Int} {g : Nat} (h : (g : Int) ∣ n) (hg : 0 < g) :
    (n / (g : Int)).natAbs = n.natAbs / g := by
  obtain ⟨c, hc⟩ := h
  rw [hc, Int.mul_ediv_cancel_left _ (by omega), Int.natAbs_mul, Int.natAbs_natCast,
    Nat.mul_div_cancel_left _ hg]

/-- The normalised fraction `n / d`. -/
def mk' (n : Int) (d : Nat) (hd : 0 < d) : Q where
  num := n / (Nat.gcd n.natAbs d : Int)
  den := d / Nat.gcd n.natAbs d
  den_pos := Nat.div_pos (Nat.le_of_dvd hd (Nat.gcd_dvd_right _ _)) (Nat.gcd_pos_of_pos_right _ hd)
  red := by
    rw [natAbs_div (Int.ofNat_dvd_left.2 (Nat.gcd_dvd_left _ _)) (Nat.gcd_pos_of_pos_right _ hd)]
    exact Nat.coprime_div_gcd_div_gcd (Nat.gcd_pos_of_pos_right _ hd)

theorem Rep.mk (n : Int) (d : Nat) (hd : 0 < d) : Rep (mk' n d hd) n d := by
  refine ⟨?_, hd⟩
  show n / (Nat.gcd n.natAbs d : Int) * (d : Int) = n * ((d / Nat.gcd n.natAbs d : Nat) : Int)
  have h1 : (Nat.gcd n.natAbs d : Int) ∣ n := Int.ofNat_dvd_left.2 (Nat.gcd_dvd_left _ _)
  have h2 := Nat.gcd_dvd_right n.natAbs d
  have hg := Nat.gcd_pos_of_pos_right n.natAbs hd
  generalize Nat.gcd n.natAbs d = g at *
  obtain ⟨c, hc⟩ := h1
  obtain ⟨e, he⟩ := h2
  have e1 : n / (g : Int) = c := by rw [hc]; exact Int.mul_ediv_cancel_left _ (by omega)
  have e2 : d / g = e := by rw [he]; exact Nat.mul_div_cancel_left _ hg
  have e3 : (d : Int) = (g : Int) * (e : Int) := by rw [he]; exact Int.natCast_mul g e
  rw [e1, e2, e3, hc]
  generalize (g : Int) = G
  generalize (e : Int) = E
  exact ring_eq [c, G, E]

/-- Addition. -/
def add (a b : Q) : Q :=
  mk' (a.num * (b.den : Int) + b.num * (a.den : Int)) (a.den * b.den) (Nat.mul_pos a.den_pos b.den_pos)
/-- Multiplication. -/
def mul (a b : Q) : Q := mk' (a.num * b.num) (a.den * b.den) (Nat.mul_pos a.den_pos b.den_pos)
/-- Negation. -/
def neg (a : Q) : Q := ⟨-a.num, a.den, a.den_pos, by rw [Int.natAbs_neg]; exact a.red⟩
/-- A natural number as a rational. -/
def ofNat (n : Nat) : Q := ⟨n, 1, Nat.one_pos, Nat.gcd_one_right _⟩
/-- Fraction `d / z` for an integer `z` (zero at zero). -/
def invAux (d : Nat) (z : Int) : Q :=
  if h : 0 < z.natAbs then mk' (z.sign * (d : Int)) z.natAbs h else ofNat 0
/-- Reciprocal (zero at zero). -/
def inv (a : Q) : Q := invAux a.den a.num

instance : Add Q := ⟨add⟩
instance : Mul Q := ⟨mul⟩
instance : Neg Q := ⟨neg⟩
instance : Sub Q := ⟨fun a b => add a (neg b)⟩

theorem Rep.add {a b : Q} {n m : Int} {d e : Nat} (ha : Rep a n d) (hb : Rep b m e) :
    Rep (a + b) (n * (e : Int) + m * (d : Int)) (d * e) := by
  refine (Rep.mk _ _ (Nat.mul_pos a.den_pos b.den_pos)).congr (Nat.mul_pos ha.2 hb.2) ?_
  have h1 := ha.1
  have h2 := hb.1
  rw [Int.natCast_mul, Int.natCast_mul]
  generalize (a.den : Int) = A at *
  generalize (b.den : Int) = B at *
  generalize (d : Int) = D at *
  generalize (e : Int) = E at *
  exact lc2 [a.num, b.num, A, B, D, E, n, m] (B * E) h1 (A * D) h2

theorem Rep.mul {a b : Q} {n m : Int} {d e : Nat} (ha : Rep a n d) (hb : Rep b m e) :
    Rep (a * b) (n * m) (d * e) := by
  refine (Rep.mk _ _ (Nat.mul_pos a.den_pos b.den_pos)).congr (Nat.mul_pos ha.2 hb.2) ?_
  have h1 := ha.1
  have h2 := hb.1
  rw [Int.natCast_mul, Int.natCast_mul]
  generalize (a.den : Int) = A at *
  generalize (b.den : Int) = B at *
  generalize (d : Int) = D at *
  generalize (e : Int) = E at *
  exact lc2 [a.num, b.num, A, B, D, E, n, m] (b.num * E) h1 (n * A) h2

theorem Rep.neg {a : Q} {n : Int} {d : Nat} (ha : Rep a n d) : Rep (-a) (-n) d := by
  refine ⟨?_, ha.2⟩
  have h1 := ha.1
  show -a.num * (d : Int) = -n * (a.den : Int)
  generalize (a.den : Int) = A at *
  generalize (d : Int) = D at *
  exact lc1 [a.num, A, D, n] (-1) h1

theorem Rep.nat (n : Nat) : Rep (ofNat n) (n : Int) 1 := Rep.self (ofNat n)

theorem Rep.zero_num {a : Q} (h : a.num = 0) : a = ofNat 0 := by
  refine (Rep.self a).uniq ((Rep.nat 0).congr a.den_pos ?_)
  rw [h]; omega

theorem mul_inv'' (a : Q) (h : a ≠ ofNat 0) : a * inv a = ofNat 1 := by
  have hz : a.num ≠ 0 := fun e => h (Rep.zero_num e)
  have hp : 0 < a.num.natAbs := by omega
  have e : inv a = mk' (a.num.sign * (a.den : Int)) a.num.natAbs hp := dite_eq_left hp
  rw [e]
  refine ((Rep.self a).mul (Rep.mk _ _ hp)).uniq
    ((Rep.nat 1).congr (Nat.mul_pos a.den_pos hp) ?_)
  have h3 : a.num.sign * a.num = a.num.natAbs := by
    rcases Int.lt_trichotomy a.num 0 with h | h | h
    · rw [Int.sign_eq_neg_one_of_neg h]; omega
    · exact absurd h hz
    · rw [Int.sign_eq_one_of_pos h]; omega
  rw [Int.natCast_mul]
  generalize (a.num.natAbs : Int) = N at h3
  generalize a.num.sign = s at h3
  generalize (a.den : Int) = A
  show (1 : Int) * (A * N) = a.num * (s * A) * 1
  exact lc1 [a.num, A, N, s] (-A) h3

instance instCRing : CRing Q where
  nat := ofNat
  add_assoc a b c := (((Rep.self a).add (Rep.self b)).add (Rep.self c)).uniq
    (((Rep.self a).add ((Rep.self b).add (Rep.self c))).congr
      (Nat.mul_pos (Nat.mul_pos a.den_pos b.den_pos) c.den_pos)
      (by simp only [Int.natCast_mul]
          exact ring_eq [a.num, b.num, c.num, (a.den : Int), (b.den : Int), (c.den : Int)]))
  add_comm a b := ((Rep.self a).add (Rep.self b)).uniq
    (((Rep.self b).add (Rep.self a)).congr (Nat.mul_pos a.den_pos b.den_pos)
      (by simp only [Int.natCast_mul]
          exact ring_eq [a.num, b.num, (a.den : Int), (b.den : Int)]))
  mul_assoc a b c := (((Rep.self a).mul (Rep.self b)).mul (Rep.self c)).uniq
    (((Rep.self a).mul ((Rep.self b).mul (Rep.self c))).congr
      (Nat.mul_pos (Nat.mul_pos a.den_pos b.den_pos) c.den_pos)
      (by simp only [Int.natCast_mul]
          exact ring_eq [a.num, b.num, c.num, (a.den : Int), (b.den : Int), (c.den : Int)]))
  mul_comm a b := ((Rep.self a).mul (Rep.self b)).uniq
    (((Rep.self b).mul (Rep.self a)).congr (Nat.mul_pos a.den_pos b.den_pos)
      (by simp only [Int.natCast_mul]
          exact ring_eq [a.num, b.num, (a.den : Int), (b.den : Int)]))
  mul_add a b c := ((Rep.self a).mul ((Rep.self b).add (Rep.self c))).uniq
    ((((Rep.self a).mul (Rep.self b)).add ((Rep.self a).mul (Rep.self c))).congr
      (Nat.mul_pos a.den_pos (Nat.mul_pos b.den_pos c.den_pos))
      (by simp only [Int.natCast_mul]
          exact ring_eq [a.num, b.num, c.num, (a.den : Int), (b.den : Int), (c.den : Int)]))
  zero_add a := ((Rep.nat 0).add (Rep.self a)).uniq
    ((Rep.self a).congr (Nat.mul_pos Nat.one_pos a.den_pos) (by
      rw [Nat.one_mul, Int.natCast_zero, Int.zero_mul, Int.zero_add, Int.natCast_one, Int.mul_one]))
  zero_mul a := ((Rep.nat 0).mul (Rep.self a)).uniq
    ((Rep.nat 0).congr (Nat.mul_pos Nat.one_pos a.den_pos) (by
      rw [Int.natCast_zero, Int.zero_mul, Int.zero_mul, Int.zero_mul]))
  one_mul a := ((Rep.nat 1).mul (Rep.self a)).uniq
    ((Rep.self a).congr (Nat.mul_pos Nat.one_pos a.den_pos) (by
      rw [Nat.one_mul, Int.natCast_one, Int.one_mul]))
  nat_succ n := (Rep.nat (n + 1)).uniq
    (((Rep.nat n).add (Rep.nat 1)).congr Nat.one_pos (by
      rw [Int.natCast_add, Int.natCast_one, Int.mul_one]; omega))
  add_neg a := ((Rep.self a).add (Rep.self a).neg).uniq
    ((Rep.nat 0).congr (Nat.mul_pos a.den_pos a.den_pos) (by
      rw [Int.natCast_zero, Int.zero_mul, Int.neg_mul, Int.add_right_neg, Int.zero_mul]))
  sub_eq _ _ := rfl

/-- Order by cross-multiplication. -/
def le (a b : Q) : Prop := a.num * (b.den : Int) ≤ b.num * (a.den : Int)
instance : LE Q := ⟨le⟩

theorem Rep.le_iff {a b : Q} {n m : Int} {d e : Nat} (ha : Rep a n d) (hb : Rep b m e) :
    a ≤ b ↔ n * (e : Int) ≤ m * (d : Int) := by
  obtain ⟨h1, hd⟩ := ha
  obtain ⟨h2, he⟩ := hb
  have hA := a.den_pos
  have hB := b.den_pos
  show a.num * (b.den : Int) ≤ b.num * (a.den : Int) ↔ _
  have pDE : (0 : Int) < (d : Int) * e := Int.mul_pos (by omega) (by omega)
  have pAB : (0 : Int) < (a.den : Int) * b.den := Int.mul_pos (by omega) (by omega)
  have key : (b.num * (a.den : Int) - a.num * (b.den : Int)) * ((d : Int) * e) =
      (m * (d : Int) - n * (e : Int)) * ((a.den : Int) * b.den) := by
    generalize (a.den : Int) = A at *
    generalize (b.den : Int) = B at *
    generalize (d : Int) = D at *
    generalize (e : Int) = E at *
    exact lc2 [a.num, b.num, A, B, D, E, n, m] (-(B * E)) h1 (A * D) h2
  constructor
  · intro h
    have h3 := Int.mul_nonneg (Int.sub_nonneg_of_le h) (Int.le_of_lt pDE)
    rw [key] at h3
    exact Int.le_of_sub_nonneg (Int.nonneg_of_mul_nonneg_left h3 pAB)
  · intro h
    have h3 := Int.mul_nonneg (Int.sub_nonneg_of_le h) (Int.le_of_lt pAB)
    rw [← key] at h3
    exact Int.le_of_sub_nonneg (Int.nonneg_of_mul_nonneg_left h3 pDE)

theorem nonneg_iff (a : Q) : ofNat 0 ≤ a ↔ 0 ≤ a.num := by
  rw [(Rep.nat 0).le_iff (Rep.self a), Int.natCast_zero, Int.zero_mul, Int.natCast_one, Int.mul_one]

instance instOField : OField Q where
  le := le
  inv := inv
  mul_inv := mul_inv''
  decLe a b := inferInstanceAs (Decidable (a.num * (b.den : Int) ≤ b.num * (a.den : Int)))
  le_refl a := Int.le_refl _
  le_trans a b c h h' := by
    have h1 : a.num * (b.den : Int) ≤ b.num * (a.den : Int) := h
    have h2 : b.num * (c.den : Int) ≤ c.num * (b.den : Int) := h'
    show a.num * (c.den : Int) ≤ c.num * (a.den : Int)
    have hA := a.den_pos
    have hB := b.den_pos
    have hC := c.den_pos
    have h3 := Int.mul_nonneg (Int.sub_nonneg_of_le h1) (by omega : (0 : Int) ≤ c.den)
    have h4 := Int.mul_nonneg (Int.sub_nonneg_of_le h2) (by omega : (0 : Int) ≤ a.den)
    have h5 := Int.add_nonneg h3 h4
    have e : (b.num * (a.den : Int) - a.num * (b.den : Int)) * (c.den : Int) +
        (c.num * (b.den : Int) - b.num * (c.den : Int)) * (a.den : Int) =
        (c.num * (a.den : Int) - a.num * (c.den : Int)) * (b.den : Int) :=
      ring_eq [a.num, b.num, c.num, (a.den : Int), (b.den : Int), (c.den : Int)]
    rw [e] at h5
    exact Int.le_of_sub_nonneg (Int.nonneg_of_mul_nonneg_left h5 (by omega))
  le_antisymm a b h h' := eq_of_cross (Int.le_antisymm h h')
  le_total a b := Int.le_total _ _
  add_le a b c h := by
    refine (((Rep.self a).add (Rep.self c)).le_iff ((Rep.self b).add (Rep.self c))).2 ?_
    have h1 : a.num * (b.den : Int) ≤ b.num * (a.den : Int) := h
    have hC := c.den_pos
    have pC : (0 : Int) ≤ (c.den : Int) * c.den := Int.mul_nonneg (by omega) (by omega)
    have h3 := Int.mul_nonneg (Int.sub_nonneg_of_le h1) pC
    apply Int.le_of_sub_nonneg
    rw [Int.natCast_mul, Int.natCast_mul]
    have e : (b.num * (c.den : Int) + c.num * (b.den : Int)) * ((a.den : Int) * c.den) -
        (a.num * (c.den : Int) + c.num * (a.den : Int)) * ((b.den : Int) * c.den) =
        (b.num * (a.den : Int) - a.num * (b.den : Int)) * ((c.den : Int) * c.den) :=
      ring_eq [a.num, b.num, c.num, (a.den : Int), (b.den : Int), (c.den : Int)]
    rw [e]; exact h3
  mul_nn a b ha hb := by
    have h1 := (nonneg_iff a).1 ha
    have h2 := (nonneg_iff b).1 hb
    refine ((Rep.nat 0).le_iff ((Rep.self a).mul (Rep.self b))).2 ?_
    rw [Int.natCast_zero, Int.zero_mul, Int.natCast_one, Int.mul_one]
    exact Int.mul_nonneg h1 h2
  one_pos := by
    show ¬ ((1 : Int) * 1 ≤ 0 * 1)
    decide

/-- The fraction `n / d` with integer numerator, for use in statements about explicit matrices. -/
def frac (n : Int) (d : Nat) (hd : 0 < d := by decide) : Q := mk' n d hd

/-- Every element of `Q` is the quotient of its numerator by its denominator. -/
theorem mul_den (a : Q) : a * ofNat a.den = ⟨a.num, 1, Nat.one_pos, Nat.gcd_one_right _⟩ :=
  ((Rep.self a).mul (Rep.nat a.den)).uniq ((Rep.self _).congr (Nat.mul_pos a.den_pos Nat.one_pos)
    (by rw [Nat.mul_one, Int.natCast_one, Int.mul_one]))

instance : Inhabited Q := ⟨0⟩

/-- Sanity check: arithmetic evaluates in the kernel. -/
theorem eval_test : frac 4 9 + 1 = frac 13 9 ∧ frac (-3) 6 * 2 = -1 ∧ frac (-1) 2 < frac 1 3 := by
  decide +kernel
end Q
end ZRC
