/-
Shared facts about fractions, and the field of numbers `a + b √d` with its exact order.
-/
namespace PackingGyroFab

theorem sq_nonneg (a : Rat) : 0 ≤ a * a := by
  rcases Std.le_total (a := (0 : Rat)) (b := a) with h | h
  · exact Rat.mul_nonneg h h
  · have := Rat.mul_nonneg (a := -a) (b := -a) (by grind) (by grind); grind

theorem sq_pos {a : Rat} (h : a ≠ 0) : 0 < a * a := by
  rcases Std.lt_trichotomy a 0 with h1 | h1 | h1
  · have := Rat.mul_pos (a := -a) (b := -a) (by grind) (by grind); grind
  · exact absurd h1 h
  · exact Rat.mul_pos h1 h1

theorem sq_eq_zero {a : Rat} (h : a * a = 0) : a = 0 := by
  rcases Classical.em (a = 0) with h1 | h1
  · exact h1
  · have := sq_pos h1; grind

/-- On nonnegative numbers squares keep the order. -/
theorem sq_le {a b : Rat} (hb : 0 ≤ b) (h : a * a ≤ b * b) : a ≤ b := by
  rcases Classical.em (a ≤ b) with h1 | h1
  · exact h1
  · have := Rat.mul_pos (a := a - b) (b := a + b) (by grind) (by grind); grind

theorem sq_lt {a b : Rat} (hb : 0 ≤ b) (h : a * a < b * b) : a < b := by
  rcases Classical.em (a < b) with h1 | h1
  · exact h1
  · have := Rat.mul_nonneg (a := a - b) (b := a + b) (by grind) (by grind); grind

theorem sq_mono {a b : Rat} (ha : 0 ≤ a) (h : a ≤ b) : a * a ≤ b * b := by
  have := Rat.mul_nonneg (a := b - a) (b := a + b) (by grind) (by grind); grind

theorem sq_smono {a b : Rat} (ha : 0 ≤ a) (h : a < b) : a * a < b * b := by
  have := Rat.mul_pos (a := b - a) (b := a + b) (by grind) (by grind); grind

theorem mul_le_right {a b c : Rat} (hc : 0 ≤ c) (h : a ≤ b) : a * c ≤ b * c := by
  have := Rat.mul_nonneg (a := b - a) (b := c) (by grind) hc; grind

theorem mul_lt_right {a b c : Rat} (hc : 0 < c) (h : a < b) : a * c < b * c := by
  have := Rat.mul_pos (a := b - a) (b := c) (by grind) hc; grind

theorem le_of_mul_le {a b c : Rat} (hc : 0 < c) (h : a * c ≤ b * c) : a ≤ b := by
  rcases Classical.em (a ≤ b) with h1 | h1
  · exact h1
  · have := Rat.mul_pos (a := a - b) (b := c) (by grind) hc; grind

theorem div_le_iff {a b c : Rat} (hb : 0 < b) : a / b ≤ c ↔ a ≤ c * b := by
  rw [← Std.not_lt, ← Std.not_lt, Rat.lt_div_iff hb]

theorem le_div_iff {a b c : Rat} (hc : 0 < c) : a ≤ b / c ↔ a * c ≤ b := by
  rw [← Std.not_lt, ← Std.not_lt, Rat.div_lt_iff hc]

theorem mul_eq_zero {a b : Rat} (h : a * b = 0) : a = 0 ∨ b = 0 := by grind

/-- Sum of a list of fractions. -/
def total : List Rat → Rat
  | [] => 0
  | a :: l => a + total l

theorem total_append (l k : List Rat) : total (l ++ k) = total l + total k := by
  induction l with
  | nil => simp only [List.nil_append, total]; grind
  | cons a l ih => simp only [List.cons_append, total, ih]; grind

/-! ## Numbers `a + b √d` -/

/-- `d` is not the square of a fraction. -/
class Nonsquare (d : Nat) : Prop where
  no_root : ∀ a b : Rat, a * a = d * (b * b) → b = 0

/-- The number `re + im √d`. -/
@[ext] structure Quad (d : Nat) where
  re : Rat
  im : Rat
  deriving DecidableEq, Repr

namespace Quad
variable {d : Nat}

def ofRat (a : Rat) : Quad d := ⟨a, 0⟩
/-- The square root of `d` itself. -/
def root : Quad d := ⟨0, 1⟩
def conj (x : Quad d) : Quad d := ⟨x.re, -x.im⟩
def norm (x : Quad d) : Rat := x.re * x.re - d * (x.im * x.im)

def pow (x : Quad d) : Nat → Quad d
  | 0 => ⟨1, 0⟩
  | n + 1 => ⟨(pow x n).re * x.re + d * ((pow x n).im * x.im), (pow x n).re * x.im + (pow x n).im * x.re⟩

instance : Add (Quad d) := ⟨fun x y => ⟨x.re + y.re, x.im + y.im⟩⟩
instance : Mul (Quad d) := ⟨fun x y => ⟨x.re * y.re + d * (x.im * y.im), x.re * y.im + x.im * y.re⟩⟩
instance : Neg (Quad d) := ⟨fun x => ⟨-x.re, -x.im⟩⟩
instance : Sub (Quad d) := ⟨fun x y => ⟨x.re - y.re, x.im - y.im⟩⟩
instance : NatCast (Quad d) := ⟨fun n => ⟨n, 0⟩⟩
instance : IntCast (Quad d) := ⟨fun n => ⟨n, 0⟩⟩
instance (n : Nat) : OfNat (Quad d) n := ⟨⟨n, 0⟩⟩
instance : SMul Nat (Quad d) := ⟨fun n x => (n : Quad d) * x⟩
instance : SMul Int (Quad d) := ⟨fun n x => (n : Quad d) * x⟩
instance : HPow (Quad d) Nat (Quad d) := ⟨pow⟩

@[simp] theorem re_add (x y : Quad d) : (x + y).re = x.re + y.re := rfl
@[simp] theorem im_add (x y : Quad d) : (x + y).im = x.im + y.im := rfl
@[simp] theorem re_mul (x y : Quad d) : (x * y).re = x.re * y.re + d * (x.im * y.im) := rfl
@[simp] theorem im_mul (x y : Quad d) : (x * y).im = x.re * y.im + x.im * y.re := rfl
@[simp] theorem re_neg (x : Quad d) : (-x).re = -x.re := rfl
@[simp] theorem im_neg (x : Quad d) : (-x).im = -x.im := rfl
@[simp] theorem re_sub (x y : Quad d) : (x - y).re = x.re - y.re := rfl
@[simp] theorem im_sub (x y : Quad d) : (x - y).im = x.im - y.im := rfl
@[simp] theorem re_natCast (n : Nat) : (n : Quad d).re = n := rfl
@[simp] theorem im_natCast (n : Nat) : (n : Quad d).im = 0 := rfl
@[simp] theorem re_intCast (n : Int) : (n : Quad d).re = n := rfl
@[simp] theorem im_intCast (n : Int) : (n : Quad d).im = 0 := rfl
@[simp] theorem re_zero : (0 : Quad d).re = 0 := rfl
@[simp] theorem im_zero : (0 : Quad d).im = 0 := rfl
@[simp] theorem re_one : (1 : Quad d).re = 1 := rfl
@[simp] theorem im_one : (1 : Quad d).im = 0 := rfl
@[simp] theorem re_ofRat (a : Rat) : (ofRat a : Quad d).re = a := rfl
@[simp] theorem im_ofRat (a : Rat) : (ofRat a : Quad d).im = 0 := rfl
@[simp] theorem re_root : (root : Quad d).re = 0 := rfl
@[simp] theorem im_root : (root : Quad d).im = 1 := rfl
@[simp] theorem re_conj (x : Quad d) : x.conj.re = x.re := rfl
@[simp] theorem im_conj (x : Quad d) : x.conj.im = -x.im := rfl

instance : Lean.Grind.CommRing (Quad d) where
  nsmul := inferInstance
  zsmul := inferInstance
  npow := inferInstance
  add_zero x := by ext <;> simp <;> grind
  add_comm x y := by ext <;> simp <;> grind
  add_assoc x y z := by ext <;> simp <;> grind
  mul_assoc x y z := by ext <;> simp <;> grind
  mul_one x := by ext <;> simp <;> grind
  one_mul x := by ext <;> simp <;> grind
  right_distrib x y z := by ext <;> simp <;> grind
  mul_zero x := by ext <;> simp <;> grind
  left_distrib x y z := by ext <;> simp <;> grind
  zero_mul x := by ext <;> simp <;> grind
  pow_zero x := rfl
  pow_succ x n := rfl
  ofNat_succ n := by
    ext
    · show ((n + 1 : Nat) : Rat) = (n : Rat) + 1
      exact Rat.natCast_add n 1
    · show (0 : Rat) = 0 + 0
      grind
  neg_add_cancel x := by ext <;> simp <;> grind
  sub_eq_add_neg x y := by ext <;> simp <;> grind
  neg_zsmul i x := by
    show ((-i : Int) : Quad d) * x = -((i : Quad d) * x)
    ext <;> simp <;> grind
  zsmul_natCast_eq_nsmul n x := rfl
  intCast_neg i := by ext <;> simp
  mul_comm x y := by ext <;> simp <;> grind

theorem root_sq : (root : Quad d) * root = (d : Quad d) := by ext <;> simp <;> grind

theorem mul_conj (x : Quad d) : x * x.conj = ofRat x.norm := by ext <;> simp [norm] <;> grind

theorem norm_mul (x y : Quad d) : (x * y).norm = x.norm * y.norm := by simp [norm]; grind

theorem norm_zero : (0 : Quad d).norm = 0 := by simp only [norm, re_zero, im_zero]; grind

theorem ofRat_add (a b : Rat) : (ofRat (a + b) : Quad d) = ofRat a + ofRat b := by ext <;> simp <;> grind
theorem ofRat_mul (a b : Rat) : (ofRat (a * b) : Quad d) = ofRat a * ofRat b := by ext <;> simp <;> grind
theorem ofRat_inj {a b : Rat} (h : (ofRat a : Quad d) = ofRat b) : a = b := congrArg re h

/-- Exact test for `0 ≤ a + b √d`, by comparing squares. -/
def Pos (d : Nat) (a b : Rat) : Prop :=
  (0 ≤ a ∧ 0 ≤ b) ∨ (0 ≤ a ∧ d * (b * b) ≤ a * a) ∨ (0 ≤ b ∧ a * a ≤ d * (b * b))

instance (a b : Rat) : Decidable (Pos d a b) := inferInstanceAs (Decidable (_ ∨ _ ∨ _))

instance : LE (Quad d) := ⟨fun x y => Pos d (y.re - x.re) (y.im - x.im)⟩
instance : LT (Quad d) := ⟨fun x y => x ≤ y ∧ ¬ y ≤ x⟩
instance (x y : Quad d) : Decidable (x ≤ y) := inferInstanceAs (Decidable (Pos d _ _))
instance (x y : Quad d) : Decidable (x < y) := inferInstanceAs (Decidable (_ ∧ ¬ _))

theorem le_def {x y : Quad d} : x ≤ y ↔ Pos d (y.re - x.re) (y.im - x.im) := Iff.rfl

theorem natCast_nonneg (n : Nat) : (0 : Rat) ≤ n := by
  have : ((0 : Int) : Rat) ≤ ((n : Int) : Rat) := Rat.intCast_le_intCast.mpr (by omega)
  rwa [Rat.intCast_natCast] at this

/-- Each nonnegative number is governed by its rational part or by its root part. -/
theorem pos_iff {a b : Rat} : Pos d a b ↔ (0 ≤ a ∧ d * (b * b) ≤ a * a) ∨ (0 ≤ b ∧ a * a ≤ d * (b * b)) := by
  unfold Pos; grind

/-- `|p| ≤ |q|` in the form of squares gives `p ≤ q` for `q ≥ 0`. -/
theorem abs_le {p q : Rat} (hq : 0 ≤ q) (h : p * p ≤ q * q) : p ≤ q ∧ -p ≤ q :=
  ⟨sq_le hq h, sq_le hq (by grind)⟩

theorem mul_sq_le {a b c e : Rat} (ha : 0 ≤ a) (hc : 0 ≤ c) (h1 : a ≤ b) (h2 : c ≤ e) : a * c ≤ b * e := by
  have h3 := mul_le_right hc h1
  have h4 := mul_le_right (Std.le_trans ha h1) h2
  grind

theorem pos_mul {a b p q : Rat} (h1 : Pos d a b) (h2 : Pos d p q) :
    Pos d (a * p + d * (b * q)) (a * q + b * p) := by
  have hd := natCast_nonneg d
  have hbb := Rat.mul_nonneg hd (sq_nonneg b)
  have hqq := Rat.mul_nonneg hd (sq_nonneg q)
  rw [pos_iff] at *
  rcases h1 with ⟨ha, h1⟩ | ⟨hb, h1⟩ <;> rcases h2 with ⟨hp, h2⟩ | ⟨hq, h2⟩
  · left
    have h3 := Rat.mul_nonneg ha hp
    have h4 := mul_sq_le hbb hqq h1 h2
    have h5 := abs_le (p := d * (b * q)) h3 (by grind)
    have h6 := Rat.mul_nonneg (a := a * a - d * (b * b)) (b := p * p - d * (q * q)) (by grind) (by grind)
    exact ⟨by grind, by grind⟩
  · right
    have h3 := Rat.mul_nonneg ha hq
    have h4 := mul_sq_le hbb (sq_nonneg p) h1 h2
    have h5 : (b * p) * (b * p) ≤ (a * q) * (a * q) := by
      rcases Std.lt_trichotomy (d : Rat) 0 with h' | h' | h'
      · grind
      · rw [h'] at h2
        have := sq_eq_zero (a := p) (by have := sq_nonneg p; grind)
        have := sq_nonneg (a * q)
        grind
      · exact le_of_mul_le h' (by grind)
    have h5 := abs_le (p := b * p) h3 h5
    have h6 := Rat.mul_nonneg (a := a * a - d * (b * b)) (b := d * (q * q) - p * p) (by grind) (by grind)
    exact ⟨by grind, by grind⟩
  · right
    have h3 := Rat.mul_nonneg hb hp
    have h4 := mul_sq_le (sq_nonneg a) hqq h1 h2
    have h5 : (a * q) * (a * q) ≤ (b * p) * (b * p) := by
      rcases Std.lt_trichotomy (d : Rat) 0 with h' | h' | h'
      · grind
      · rw [h'] at h1
        have := sq_eq_zero (a := a) (by have := sq_nonneg a; grind)
        have := sq_nonneg (b * p)
        grind
      · exact le_of_mul_le h' (by grind)
    have h5 := abs_le (p := a * q) h3 h5
    have h6 := Rat.mul_nonneg (a := d * (b * b) - a * a) (b := p * p - d * (q * q)) (by grind) (by grind)
    exact ⟨by grind, by grind⟩
  · left
    have h3 := Rat.mul_nonneg hd (Rat.mul_nonneg hb hq)
    have h4 := mul_sq_le (sq_nonneg a) (sq_nonneg p) h1 h2
    have h5 := abs_le (p := a * p) h3 (by grind)
    have h6 := Rat.mul_nonneg (a := d * (b * b) - a * a) (b := d * (q * q) - p * p) (by grind) (by grind)
    exact ⟨by grind, by grind⟩

theorem pos_neg {a b : Rat} : Pos d a b ∨ Pos d (-a) (-b) := by
  unfold Pos
  rcases Std.le_total (a := (0 : Rat)) (b := a) with h | h <;>
  rcases Std.le_total (a := (0 : Rat)) (b := b) with h' | h' <;>
  rcases Std.le_total (a := d * (b * b)) (b := a * a) with h'' | h'' <;> grind

theorem pos_antisymm [Nonsquare d] {a b : Rat} (h : Pos d a b) (h' : Pos d (-a) (-b)) : a = 0 ∧ b = 0 := by
  have h0 : a * a = d * (b * b) := by
    rw [pos_iff] at *
    have hd := natCast_nonneg d
    have h1 := sq_nonneg a
    have h2 := Rat.mul_nonneg hd (sq_nonneg b)
    rcases h with ⟨ha, h⟩ | ⟨ha, h⟩ <;> rcases h' with ⟨hb, h'⟩ | ⟨hb, h'⟩
    · have : a = 0 := by grind
      grind
    · grind
    · grind
    · have : b = 0 := by grind
      grind
  have hb := Nonsquare.no_root a b h0
  exact ⟨sq_eq_zero (by grind), hb⟩

theorem pos_add_re {a b p q : Rat} (ha : 0 ≤ a) (h1 : d * (b * b) ≤ a * a) (hp : 0 ≤ p)
    (h2 : d * (q * q) ≤ p * p) : d * ((b + q) * (b + q)) ≤ (a + p) * (a + p) := by
  have hd := natCast_nonneg d
  have h4 := mul_sq_le (Rat.mul_nonneg hd (sq_nonneg b)) (Rat.mul_nonneg hd (sq_nonneg q)) h1 h2
  have h5 := abs_le (p := d * (b * q)) (Rat.mul_nonneg ha hp) (by grind)
  grind

theorem pos_add_im {a b p q : Rat} (hb : 0 ≤ b) (h1 : a * a ≤ d * (b * b)) (hq : 0 ≤ q)
    (h2 : p * p ≤ d * (q * q)) : (a + p) * (a + p) ≤ d * ((b + q) * (b + q)) := by
  have hd := natCast_nonneg d
  have h4 := mul_sq_le (sq_nonneg a) (sq_nonneg p) h1 h2
  have h5 := abs_le (p := a * p) (Rat.mul_nonneg hd (Rat.mul_nonneg hb hq)) (by grind)
  grind

/-- Of `x`, `y` and `-(x + y)` two are governed by the same part, and then their sum is easy. -/
theorem pos_add [Nonsquare d] {a b p q : Rat} (h1 : Pos d a b) (h2 : Pos d p q) : Pos d (a + p) (b + q) := by
  have hx := h1
  have hy := h2
  rcases pos_neg (d := d) (a := a + p) (b := b + q) with hu | hw
  · exact hu
  rw [pos_iff] at h1 h2 hw
  have ex : a + p + -a = p := by grind
  have fin1 : Pos d (-a) (-b) → Pos d (a + p) (b + q) := fun h => by
    obtain ⟨h3, h4⟩ := pos_antisymm hx h
    subst h3 h4; rwa [Rat.zero_add, Rat.zero_add]
  have fin2 : Pos d (-p) (-q) → Pos d (a + p) (b + q) := fun h => by
    obtain ⟨h3, h4⟩ := pos_antisymm hy h
    subst h3 h4; rwa [Rat.add_zero, Rat.add_zero]
  have ea : -(a + p) + p = -a := by grind
  have eb : -(b + q) + q = -b := by grind
  have ep : -(a + p) + a = -p := by grind
  have eq : -(b + q) + b = -q := by grind
  rcases h1 with ⟨ha, h1⟩ | ⟨ha, h1⟩ <;> rcases h2 with ⟨hb, h2⟩ | ⟨hb, h2⟩
  · exact Or.inr (Or.inl ⟨by grind, pos_add_re ha h1 hb h2⟩)
  · rcases hw with ⟨hc, hw⟩ | ⟨hc, hw⟩
    · exact fin2 (Or.inr (Or.inl ⟨by grind, by have := pos_add_re hc hw ha h1; rwa [ep, eq] at this⟩))
    · exact fin1 (Or.inr (Or.inr ⟨by grind, by have := pos_add_im hc hw hb h2; rwa [ea, eb] at this⟩))
  · rcases hw with ⟨hc, hw⟩ | ⟨hc, hw⟩
    · exact fin1 (Or.inr (Or.inl ⟨by grind, by have := pos_add_re hc hw hb h2; rwa [ea, eb] at this⟩))
    · exact fin2 (Or.inr (Or.inr ⟨by grind, by have := pos_add_im hc hw ha h1; rwa [ep, eq] at this⟩))
  · exact Or.inr (Or.inr ⟨by grind, pos_add_im ha h1 hb h2⟩)

instance : Std.LawfulOrderLT (Quad d) := ⟨fun _ _ => Iff.rfl⟩

instance [Nonsquare d] : Std.IsLinearOrder (Quad d) where
  le_refl x := Or.inl ⟨by grind, by grind⟩
  le_trans x y z h1 h2 := by
    have := pos_add h1 h2
    rw [le_def]
    rwa [show y.re - x.re + (z.re - y.re) = z.re - x.re by grind,
      show y.im - x.im + (z.im - y.im) = z.im - x.im by grind] at this
  le_antisymm x y h1 h2 := by
    rw [le_def] at h1 h2
    rw [show x.re - y.re = -(y.re - x.re) by grind, show x.im - y.im = -(y.im - x.im) by grind] at h2
    obtain ⟨h3, h4⟩ := pos_antisymm h1 h2
    ext <;> grind
  le_total x y := by
    rw [le_def, le_def]
    rw [show x.re - y.re = -(y.re - x.re) by grind, show x.im - y.im = -(y.im - x.im) by grind]
    exact pos_neg

theorem zero_le {x : Quad d} : 0 ≤ x ↔ Pos d x.re x.im := by
  rw [le_def]; simp only [re_zero, im_zero]
  rw [show x.re - 0 = x.re by grind, show x.im - 0 = x.im by grind]

instance [Nonsquare d] : Lean.Grind.OrderedAdd (Quad d) where
  add_le_left_iff {x y} z := by
    rw [le_def, le_def]; simp only [re_add, im_add]
    rw [show y.re + z.re - (x.re + z.re) = y.re - x.re by grind, show y.im + z.im - (x.im + z.im) = y.im - x.im by grind]

theorem sub_nonneg {x y : Quad d} : 0 ≤ y - x ↔ x ≤ y := by rw [zero_le, le_def]; rfl

theorem sub_pos {x y : Quad d} : 0 < y - x ↔ x < y := by
  have h : y - x ≤ 0 ↔ y ≤ x := by
    rw [le_def, le_def]; simp only [re_sub, im_sub, re_zero, im_zero]
    rw [show 0 - (y.re - x.re) = x.re - y.re by grind, show 0 - (y.im - x.im) = x.im - y.im by grind]
  show (_ ≤ _ ∧ ¬ _ ≤ _) ↔ (_ ≤ _ ∧ ¬ _ ≤ _)
  rw [sub_nonneg, h]

theorem norm_eq_zero [Nonsquare d] {x : Quad d} (h : x.norm = 0) : x = 0 := by
  have h1 := Nonsquare.no_root (d := d) x.re x.im (by unfold norm at h; grind)
  have h2 : x.re * x.re = 0 := by unfold norm at h; grind
  ext
  · rw [sq_eq_zero h2]; rfl
  · rw [h1]; rfl

theorem mul_nonneg {x y : Quad d} (hx : 0 ≤ x) (hy : 0 ≤ y) : 0 ≤ x * y := by
  rw [zero_le] at *; exact pos_mul hx hy

theorem mul_ne_zero [Nonsquare d] {x y : Quad d} (hx : x ≠ 0) (hy : y ≠ 0) : x * y ≠ 0 := by
  intro h
  have h1 := norm_mul x y
  rw [h, show (0 : Quad d).norm = 0 from norm_zero] at h1
  rcases mul_eq_zero h1.symm with h2 | h2
  · exact hx (norm_eq_zero h2)
  · exact hy (norm_eq_zero h2)

theorem mul_pos [Nonsquare d] {x y : Quad d} (hx : 0 < x) (hy : 0 < y) : 0 < x * y := by
  have h1 : 0 ≤ x * y := mul_nonneg (by grind) (by grind)
  have h2 : x * y ≠ 0 := mul_ne_zero (by grind) (by grind)
  grind

instance [Nonsquare d] : Lean.Grind.OrderedRing (Quad d) where
  zero_lt_one := by
    refine ⟨zero_le.mpr (Or.inl ⟨by simp only [re_one]; decide, by simp only [im_one]; decide⟩), ?_⟩
    rw [le_def]; simp only [re_zero, im_zero, re_one, im_one]
    rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩) <;> grind
  mul_lt_mul_of_pos_left {x y z} h hz := by
    rw [← sub_pos, show z * y - z * x = z * (y - x) by grind]; exact mul_pos hz (sub_pos.mpr h)
  mul_lt_mul_of_pos_right {x y z} h hz := by
    rw [← sub_pos, show y * z - x * z = (y - x) * z by grind]; exact mul_pos (sub_pos.mpr h) hz

theorem ofRat_le {a b : Rat} : (ofRat a : Quad d) ≤ ofRat b ↔ a ≤ b := by
  have hd := natCast_nonneg d
  rw [le_def]; simp only [re_ofRat, im_ofRat]
  constructor
  · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩)
    · grind
    · grind
    · have : (b - a) * (b - a) = 0 := by have := sq_nonneg (b - a); grind
      have := sq_eq_zero this; grind
  · intro h; exact Or.inl ⟨by grind, by grind⟩

theorem ofRat_lt {a b : Rat} : (ofRat a : Quad d) < ofRat b ↔ a < b := by
  show (_ ≤ _ ∧ ¬ _ ≤ _) ↔ _
  rw [ofRat_le, ofRat_le]; grind

theorem intCast_le {a b : Int} : (a : Quad d) ≤ b ↔ a ≤ b :=
  (ofRat_le (a := a) (b := b)).trans Rat.intCast_le_intCast

theorem intCast_lt {a b : Int} : (a : Quad d) < b ↔ a < b :=
  (ofRat_lt (a := a) (b := b)).trans Rat.intCast_lt_intCast

theorem intCast_inj {a b : Int} : (a : Quad d) = b ↔ a = b :=
  ⟨fun h => Rat.intCast_inj.mp (congrArg re h), fun h => by rw [h]⟩

theorem intCast_mul (a b : Int) : ((a * b : Int) : Quad d) = a * b := Lean.Grind.Ring.intCast_mul a b
theorem intCast_add (a b : Int) : ((a + b : Int) : Quad d) = a + b := Lean.Grind.Ring.intCast_add a b
theorem intCast_sub (a b : Int) : ((a - b : Int) : Quad d) = a - b := Lean.Grind.Ring.intCast_sub a b
theorem intCast_neg (a : Int) : ((-a : Int) : Quad d) = -a := Lean.Grind.Ring.intCast_neg a

theorem root_pos [Nonsquare d] : (0 : Quad d) < root := by
  have h1 : (0 : Quad d) ≤ root := by rw [zero_le]; exact Or.inl ⟨by simp only [re_root]; decide, by simp only [im_root]; decide⟩
  have h2 : (root : Quad d) ≠ 0 := fun h => by have := congrArg im h; simp at this
  grind

theorem pow_pos [Nonsquare d] {x : Quad d} (h : 0 < x) (n : Nat) : 0 < x ^ n := by
  induction n with
  | zero => rw [Lean.Grind.Semiring.pow_zero]; exact Lean.Grind.OrderedRing.zero_lt_one
  | succ n ih => rw [Lean.Grind.Semiring.pow_succ]; exact mul_pos ih h

/-! Division, so that the numbers `a + b √d` form an ordered field. -/

def inv (x : Quad d) : Quad d := ⟨x.re / x.norm, -x.im / x.norm⟩

def zpow (x : Quad d) : Int → Quad d
  | .ofNat n => pow x n
  | .negSucc n => inv (pow x (n + 1))

instance : Inv (Quad d) := ⟨inv⟩
instance : Div (Quad d) := ⟨fun x y => x * inv y⟩
instance : HPow (Quad d) Int (Quad d) := ⟨zpow⟩

theorem inv_inv (x : Quad d) [Nonsquare d] : inv (inv x) = x := by
  rcases Classical.em (x.norm = 0) with h | h
  · rw [norm_eq_zero h]; ext <;> simp only [inv, norm, re_zero, im_zero] <;> grind
  · have h2 : (inv x).norm = 1 / x.norm := by simp only [norm, inv] at *; grind
    have h3 : 1 / x.norm ≠ 0 := by grind
    ext <;> simp only [inv] at * <;> rw [h2] <;> grind

instance [Nonsquare d] : Lean.Grind.Field (Quad d) where
  zpow := inferInstance
  div_eq_mul_inv x y := rfl
  zero_ne_one h := by have := congrArg re h; simp at this
  inv_zero := by show inv 0 = 0; ext <;> simp only [inv, norm, re_zero, im_zero] <;> grind
  mul_inv_cancel {x} h := by
    have hn : x.norm ≠ 0 := fun h' => h (norm_eq_zero h')
    show x * inv x = 1
    ext <;> simp only [re_mul, im_mul, inv, re_one, im_one] <;> simp only [norm] at * <;> grind
  zpow_zero x := rfl
  zpow_succ x n := rfl
  zpow_neg x n := by
    show zpow x (-n) = inv (zpow x n)
    rcases n with n | n
    · rcases n with _ | n
      · show (⟨1, 0⟩ : Quad d) = inv ⟨1, 0⟩
        ext <;> simp only [inv, norm] <;> grind
      · rfl
    · show pow x (n + 1) = inv (inv (pow x (n + 1)))
      rw [inv_inv]

/-- The larger of a number and its negative. -/
def abs (x : Quad d) : Quad d := if 0 ≤ x then x else -x

theorem abs_nonneg [Nonsquare d] (x : Quad d) : 0 ≤ abs x := by unfold abs; grind
theorem abs_eq [Nonsquare d] (x : Quad d) : abs x = x ∨ abs x = -x := by unfold abs; grind
theorem abs_mul [Nonsquare d] (x y : Quad d) : abs (x * y) = abs x * abs y := by
  have h1 := mul_nonneg (abs_nonneg x) (abs_nonneg y)
  have h2 := abs_nonneg (x * y)
  have h3 : abs (x * y) * abs (x * y) = (abs x * abs y) * (abs x * abs y) := by
    have hx : abs x * abs x = x * x := by rcases abs_eq x with h | h <;> rw [h] <;> grind
    have hy : abs y * abs y = y * y := by rcases abs_eq y with h | h <;> rw [h] <;> grind
    have hz : abs (x * y) * abs (x * y) = x * y * (x * y) := by
      rcases abs_eq (x * y) with h | h <;> rw [h] <;> grind
    rw [hz, show abs x * abs y * (abs x * abs y) = (abs x * abs x) * (abs y * abs y) by grind, hx, hy]; grind
  have h4 : (abs (x * y) - abs x * abs y) * (abs (x * y) + abs x * abs y) = 0 := by grind
  rcases Classical.em (abs (x * y) - abs x * abs y = 0) with h | h
  · grind
  · rcases Classical.em (abs (x * y) + abs x * abs y = 0) with h' | h'
    · grind
    · exact absurd h4 (mul_ne_zero h h')

theorem abs_of_nonneg {x : Quad d} (h : 0 ≤ x) : abs x = x := ite_eq_left h

end Quad

/-! ## Square roots of 2, 3 and 5 are not fractions -/

/-- Descent: if a prime-like `p` divides `x` whenever it divides `x²`, then `x² = p y²` only for `y = 0`. -/
theorem descent (p : Nat) (hp : 1 < p) (h : ∀ x, p ∣ x * x → p ∣ x) (y : Nat) :
    ∀ x : Nat, x * x = p * (y * y) → y = 0 := by
  induction y using Nat.strongRecOn with
  | _ y ih =>
    intro x hx
    obtain ⟨k, rfl⟩ := h x ⟨_, hx⟩
    have h1 : p * (k * k) = y * y := by
      apply Nat.eq_of_mul_eq_mul_left (show 0 < p by omega); rw [← hx]; ac_rfl
    obtain ⟨j, rfl⟩ := h y ⟨_, h1.symm⟩
    have h2 : k * k = p * (j * j) := by
      apply Nat.eq_of_mul_eq_mul_left (show 0 < p by omega); rw [h1]; ac_rfl
    rcases Nat.eq_zero_or_pos j with h3 | h3
    · subst h3; rfl
    · have h4 : j < p * j := by
        have := Nat.mul_lt_mul_of_pos_right hp h3; rwa [Nat.one_mul] at this
      have := ih j h4 k h2; omega

theorem rat_mul_den (a : Rat) : a * a.den = a.num := by
  have h1 : (a.num : Rat) / (a.den : Int) = a := by rw [← Rat.divInt_eq_div, Rat.num_divInt_den]
  rw [Rat.intCast_natCast] at h1
  have h2 : (a.den : Rat) ≠ 0 := fun h => a.den_nz (Rat.natCast_eq_zero_iff.mp h)
  grind

theorem nonsquare_of_descent (p : Nat) (hp : 1 < p) (h : ∀ x, p ∣ x * x → p ∣ x) : Nonsquare p := by
  refine ⟨fun a b hab => ?_⟩
  -- clear denominators: `(a.num b.den)² = p (b.num a.den)²`
  have ha := rat_mul_den a
  have hb := rat_mul_den b
  have h1 : (((a.num * b.den) * (a.num * b.den) : Int) : Rat) = ((p * ((b.num * a.den) * (b.num * a.den)) : Int) : Rat) := by
    simp only [Rat.intCast_mul, Rat.intCast_natCast, ← ha, ← hb]; grind
  have h2 := Rat.intCast_inj.mp h1
  have h3 := congrArg Int.natAbs h2
  simp only [Int.natAbs_mul, Int.natAbs_natCast] at h3
  have h4 := descent p hp h _ _ h3
  have h5 : b.num = 0 := by
    rcases Nat.mul_eq_zero.mp h4 with h5 | h5
    · omega
    · exact absurd h5 a.den_nz
  exact Rat.num_eq_zero.mp h5

theorem dvd_of_sq (p : Nat) (h : ∀ r : Fin p, p ∣ r.val * r.val → r.val = 0) (hp : 0 < p) (x : Nat)
    (hx : p ∣ x * x) : p ∣ x := by
  have h1 := h ⟨x % p, Nat.mod_lt _ hp⟩ (Nat.dvd_of_mod_eq_zero (by
    show (x % p) * (x % p) % p = 0
    rw [← Nat.mul_mod]; exact Nat.mod_eq_zero_of_dvd hx))
  exact Nat.dvd_of_mod_eq_zero h1

instance : Nonsquare 2 := nonsquare_of_descent 2 (by decide) (dvd_of_sq 2 (by decide) (by decide))
instance : Nonsquare 3 := nonsquare_of_descent 3 (by decide) (dvd_of_sq 3 (by decide) (by decide))
instance : Nonsquare 5 := nonsquare_of_descent 5 (by decide) (dvd_of_sq 5 (by decide) (by decide))

/-- "Any two square roots differ by a fraction" and similar claims fail: the order test needs a nonsquare `d`.
For `d = 4` the numbers `2` and `√4` would be different and yet not comparable strictly. -/
theorem four_is_square : ¬ Nonsquare 4 := fun h => by
  have := h.no_root 2 1 (by decide +kernel); exact absurd this (by decide +kernel)

end PackingGyroFab
