import ControlWaterbed.Sum
/-
Rational vectors and matrices.
-/
namespace ControlWaterbed

/-! ### Vectors -/

abbrev Vec (n : Nat) := Fin n → Rat

instance {ι α : Type} [Add α] : Add (ι → α) := ⟨fun x y i => x i + y i⟩
instance {ι α : Type} [Sub α] : Sub (ι → α) := ⟨fun x y i => x i - y i⟩
instance {ι α : Type} [Neg α] : Neg (ι → α) := ⟨fun x i => -x i⟩
instance {ι α : Type} [Zero α] : Zero (ι → α) := ⟨fun _ => 0⟩
/-- `c ∙ x` multiplies every entry of `x` by the number `c`. -/
def scale {n : Nat} (c : Rat) (x : Vec n) : Vec n := fun i => c * x i
infixr:73 " ∙ " => scale

@[simp] theorem add_at {ι α : Type} [Add α] (x y : ι → α) (i : ι) : (x + y) i = x i + y i := rfl
@[simp] theorem sub_at {ι α : Type} [Sub α] (x y : ι → α) (i : ι) : (x - y) i = x i - y i := rfl
@[simp] theorem neg_at {ι α : Type} [Neg α] (x : ι → α) (i : ι) : (-x) i = -x i := rfl
@[simp] theorem zero_at {ι α : Type} [Zero α] (i : ι) : (0 : ι → α) i = 0 := rfl
@[simp] theorem scale_at {n : Nat} (c : Rat) (x : Vec n) (i : Fin n) : (c ∙ x) i = c * x i := rfl

/-- The scalar product. -/
def dot {n : Nat} (x y : Vec n) : Rat := sum fun i => x i * y i

section Dot
variable {n : Nat}

theorem dot_comm (x y : Vec n) : dot x y = dot y x := sum_congr fun i => by grind
theorem dot_add (x y z : Vec n) : dot x (y + z) = dot x y + dot x z := by
  unfold dot; rw [← sum_add]; exact sum_congr fun i => by simp only [add_at]; grind
theorem dot_sub (x y z : Vec n) : dot x (y - z) = dot x y - dot x z := by
  unfold dot; rw [← sum_sub]; exact sum_congr fun i => by simp only [sub_at]; grind
theorem dot_scale (x : Vec n) (c : Rat) (y : Vec n) : dot x (c ∙ y) = c * dot x y := by
  unfold dot; rw [← sum_mul_left]; exact sum_congr fun i => by simp only [scale_at]; grind
theorem add_dot (x y z : Vec n) : dot (x + y) z = dot x z + dot y z := by
  rw [dot_comm, dot_add, dot_comm z x, dot_comm z y]
theorem sub_dot (x y z : Vec n) : dot (x - y) z = dot x z - dot y z := by
  rw [dot_comm, dot_sub, dot_comm z x, dot_comm z y]
theorem scale_dot (c : Rat) (x y : Vec n) : dot (c ∙ x) y = c * dot x y := by
  rw [dot_comm, dot_scale, dot_comm]
theorem dot_zero (x : Vec n) : dot x 0 = 0 := by
  unfold dot; rw [← sum_zero (n := n)]; exact sum_congr fun i => by simp only [zero_at]; grind
theorem zero_dot (x : Vec n) : dot 0 x = 0 := by rw [dot_comm, dot_zero]

theorem dot_self_nonneg (x : Vec n) : 0 ≤ dot x x := sum_nonneg fun i => sq_nonneg (x i)

theorem entry_sq_le (x : Vec n) (i : Fin n) : x i * x i ≤ dot x x :=
  term_le_sum (f := fun i => x i * x i) (fun i => sq_nonneg (x i)) i

theorem eq_zero_of_dot_self {x : Vec n} (h : dot x x = 0) : x = 0 := by
  funext i
  have h1 := entry_sq_le x i
  have h2 := sq_nonneg (x i)
  rw [h] at h1
  apply Classical.byContradiction
  intro h3
  have := sq_pos (a := x i) h3
  grind

theorem dot_self_pos {x : Vec n} (h : x ≠ 0) : 0 < dot x x := by
  have h1 := dot_self_nonneg x
  have h2 : dot x x ≠ 0 := fun e => h (eq_zero_of_dot_self e)
  grind

theorem dot_self_eq_zero {x : Vec n} : dot x x = 0 ↔ x = 0 :=
  ⟨eq_zero_of_dot_self, fun h => by rw [h, dot_zero]⟩

/-- The Cauchy-Schwarz inequality. -/
theorem cauchy (x y : Vec n) : dot x y * dot x y ≤ dot x x * dot y y := by
  by_cases h : dot y y = 0
  · rw [eq_zero_of_dot_self h, dot_zero, dot_zero]; grind
  · have hp : 0 < dot y y := by have := dot_self_nonneg y; grind
    have h1 := dot_self_nonneg (dot y y ∙ x - dot x y ∙ y)
    simp only [dot_sub, sub_dot, dot_scale, scale_dot, dot_comm y x] at h1
    apply Rat.not_lt.1
    intro h2
    have := mul_lt_left h2 hp
    grind

theorem vec_ext {x y : Vec n} (h : ∀ z, dot z x = dot z y) : x = y := by
  have h1 : dot (x - y) (x - y) = 0 := by rw [dot_sub, h (x - y)]; grind
  have h2 := eq_zero_of_dot_self h1
  funext i
  have := congrFun h2 i
  simp only [sub_at, zero_at] at this
  grind

theorem scale_zero (c : Rat) : c ∙ (0 : Vec n) = 0 := by funext i; simp only [scale_at, zero_at]; grind
theorem sub_self (x : Vec n) : x - x = 0 := by funext i; simp only [sub_at, zero_at]; grind
theorem zero_add (x : Vec n) : 0 + x = x := by funext i; simp only [add_at, zero_at]; grind
theorem add_zero (x : Vec n) : x + 0 = x := by funext i; simp only [add_at, zero_at]; grind

end Dot

/-! ### Matrices -/

/-- Matrices with `m` rows and `n` columns. -/
abbrev Mat (m n : Nat) := Fin m → Vec n

/-- Matrix times vector. -/
def mv {m n : Nat} (A : Mat m n) (x : Vec n) : Vec m := fun i => dot (A i) x

/-- The transpose. -/
def tr {m n : Nat} (A : Mat m n) : Mat n m := fun j i => A i j

/-- Matrix times matrix. -/
def mm {m n p : Nat} (A : Mat m n) (B : Mat n p) : Mat m p := fun i j => sum fun k => A i k * B k j

/-- The identity matrix. -/
def one (n : Nat) : Mat n n := fun i j => if i = j then 1 else 0

/-- Powers of a square matrix. -/
def pow {n : Nat} (A : Mat n n) : Nat → Mat n n
  | 0 => one n
  | k + 1 => mm A (pow A k)

/-- The free motion `x, A x, A (A x), ...` -/
def iter {n : Nat} (A : Mat n n) (x : Vec n) : Nat → Vec n
  | 0 => x
  | k + 1 => mv A (iter A x k)

section Matrix
variable {m n p q : Nat}

theorem mv_add (A : Mat m n) (x y : Vec n) : mv A (x + y) = mv A x + mv A y := by
  funext i; simp only [mv, add_at, dot_add]
theorem mv_sub (A : Mat m n) (x y : Vec n) : mv A (x - y) = mv A x - mv A y := by
  funext i; simp only [mv, sub_at, dot_sub]
theorem mv_scale (A : Mat m n) (c : Rat) (x : Vec n) : mv A (c ∙ x) = c ∙ mv A x := by
  funext i; simp only [mv, scale_at, dot_scale]
theorem mv_zero (A : Mat m n) : mv A 0 = 0 := by funext i; simp only [mv, zero_at, dot_zero]
theorem add_mv (A B : Mat m n) (x : Vec n) : mv (A + B) x = mv A x + mv B x := by
  funext i; simp only [mv, add_at]; rw [← add_dot]
theorem sub_mv (A B : Mat m n) (x : Vec n) : mv (A - B) x = mv A x - mv B x := by
  funext i; simp only [mv, sub_at]; rw [← sub_dot]
theorem one_mv (x : Vec n) : mv (one n) x = x := by
  funext i; exact sum_pick i x

theorem tr_tr (A : Mat m n) : tr (tr A) = A := rfl

/-- Moving a matrix across the scalar product. -/
theorem dot_mv (y : Vec m) (A : Mat m n) (x : Vec n) : dot y (mv A x) = dot (mv (tr A) y) x := by
  unfold mv dot tr
  have h1 : ∀ i, y i * sum (fun j => A i j * x j) = sum fun j => y i * (A i j * x j) :=
    fun i => (sum_mul_left _ _).symm
  rw [sum_congr h1, sum_comm]
  refine sum_congr fun j => ?_
  rw [← sum_mul_right]
  exact sum_congr fun i => by grind

theorem mm_mv (A : Mat m n) (B : Mat n p) (x : Vec p) : mv (mm A B) x = mv A (mv B x) := by
  funext i
  unfold mv mm dot
  have h1 : ∀ k, A i k * sum (fun j => B k j * x j) = sum fun j => A i k * (B k j * x j) :=
    fun k => (sum_mul_left _ _).symm
  rw [sum_congr h1, sum_comm]
  refine sum_congr fun j => ?_
  rw [← sum_mul_right]
  exact sum_congr fun k => by grind

/-- A matrix is determined by its action on vectors. -/
theorem mat_ext {A B : Mat m n} (h : ∀ x, mv A x = mv B x) : A = B := by
  funext i
  refine vec_ext fun z => ?_
  rw [dot_comm z, dot_comm z]
  exact congrFun (h z) i

theorem mm_assoc (A : Mat m n) (B : Mat n p) (C : Mat p q) : mm (mm A B) C = mm A (mm B C) :=
  mat_ext fun x => by simp only [mm_mv]

theorem one_mm (A : Mat m n) : mm (one m) A = A := mat_ext fun x => by rw [mm_mv, one_mv]
theorem mm_one (A : Mat m n) : mm A (one n) = A := mat_ext fun x => by rw [mm_mv, one_mv]

theorem tr_mm (A : Mat m n) (B : Mat n p) : tr (mm A B) = mm (tr B) (tr A) := by
  funext j i; exact sum_congr fun k => by simp only [tr]; grind

theorem tr_one : tr (one n) = one n := by
  funext i j; simp only [tr, one, eq_comm]

theorem mv_iter (A : Mat n n) (x : Vec n) (k : Nat) : iter A (mv A x) k = mv A (iter A x k) := by
  induction k with
  | zero => rfl
  | succ k ih => simp only [iter, ih]

theorem iter_add (A : Mat n n) (x : Vec n) (j k : Nat) : iter A x (j + k) = iter A (iter A x j) k := by
  induction k with
  | zero => rfl
  | succ k ih => rw [← Nat.add_assoc]; simp only [iter, ih]

theorem pow_mv (A : Mat n n) (x : Vec n) (k : Nat) : mv (pow A k) x = iter A x k := by
  induction k with
  | zero => exact one_mv x
  | succ k ih => simp only [pow, iter, mm_mv, ih]

theorem pow_succ' (A : Mat n n) (k : Nat) : pow A (k + 1) = mm (pow A k) A :=
  mat_ext fun x => by simp only [mm_mv, pow_mv, iter, mv_iter]

theorem tr_pow (A : Mat n n) (k : Nat) : tr (pow A k) = pow (tr A) k := by
  induction k with
  | zero => exact tr_one
  | succ k ih => rw [pow_succ', tr_mm, ih]; rfl

theorem iter_linear (A : Mat n n) (x y : Vec n) (a b : Rat) (k : Nat) :
    iter A (a ∙ x + b ∙ y) k = a ∙ iter A x k + b ∙ iter A y k := by
  induction k with
  | zero => rfl
  | succ k ih => simp only [iter, ih, mv_add, mv_scale]

theorem iter_zero (A : Mat n n) (k : Nat) : iter A 0 k = 0 := by
  induction k with
  | zero => rfl
  | succ k ih => simp only [iter, ih, mv_zero]

theorem dot_iter (A : Mat n n) (v x : Vec n) (k : Nat) : dot v (iter A x k) = dot (iter (tr A) v k) x := by
  rw [← pow_mv, dot_mv, tr_pow, pow_mv]

/-- Size bound for a matrix: `|A x|^2 <= c |x|^2` with an explicit `c`. -/
def size (A : Mat m n) : Rat := sum fun i => dot (A i) (A i)

theorem size_nonneg (A : Mat m n) : 0 ≤ size A := sum_nonneg fun i => dot_self_nonneg (A i)

theorem mv_size (A : Mat m n) (x : Vec n) : dot (mv A x) (mv A x) ≤ size A * dot x x := by
  unfold size
  rw [← sum_mul_right]
  exact sum_le fun i => cauchy (A i) x

end Matrix

/-- `c` times the identity matrix. -/
def mscaleOne (n : Nat) (c : Rat) : Mat n n := fun i => c ∙ one n i

theorem mscaleOne_mv {n : Nat} (c : Rat) (x : Vec n) : mv (mscaleOne n c) x = c ∙ x := by
  have h : mv (mscaleOne n c) x = c ∙ mv (one n) x := by funext i; exact scale_dot c (one n i) x
  rw [h, one_mv]

/-- Every entry of a sequence of vectors tends to zero. -/
def Vanishes {n : Nat} (x : Nat → Vec n) : Prop := ∀ i, Tends (fun k => x k i) 0

theorem vanishes_of_sq {n : Nat} {x : Nat → Vec n} {y : Nat → Rat} (hy : Tends y 0)
    (h : ∀ k, dot (x k) (x k) ≤ y k) : Vanishes x :=
  fun i => tends_of_sq_le hy fun k => Rat.le_trans (entry_sq_le (x k) i) (h k)

theorem tends_sum {n : Nat} {x : Nat → Vec n} {c : Vec n} (h : ∀ i, Tends (fun k => x k i) (c i)) :
    Tends (fun k => sum (x k)) (sum c) := by
  induction n with
  | zero => exact tends_const 0
  | succ n ih => exact (h 0).add (ih (x := fun k i => x k i.succ) (c := fun i => c i.succ) fun i => h i.succ)

theorem Vanishes.dot_self {n : Nat} {x : Nat → Vec n} (h : Vanishes x) : Tends (fun k => dot (x k) (x k)) 0 := by
  have := tends_sum (x := fun k i => x k i * x k i) (c := fun _ => 0) fun i => (h i).mul_zero (h i)
  rwa [sum_zero] at this

theorem Vanishes.dot_left {n : Nat} {x : Nat → Vec n} (h : Vanishes x) (v : Vec n) :
    Tends (fun k => dot v (x k)) 0 := by
  have := tends_sum (x := fun k i => v i * x k i) (c := fun _ => 0) fun i => by
    have := (h i).mul_const (v i)
    have e : v i * 0 = 0 := by grind
    rwa [e] at this
  rwa [sum_zero] at this

end ControlWaterbed
