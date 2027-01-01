import PackingGyroFab.Basic
/-
Lattices given by a whole-number Gram matrix: shortest vectors among all lattice vectors, the largest radius of
non-overlapping balls, and densities compared as exact fractions.
-/
namespace PackingGyroFab
open Lean.Grind

section Sum
variable {R : Type} [CommRing R]

/-- Sum over `Fin n`. -/
def sum : {n : Nat} → (Fin n → R) → R
  | 0, _ => 0
  | _ + 1, f => f 0 + sum (fun i => f i.succ)

theorem sum_congr {n : Nat} {f g : Fin n → R} (h : ∀ i, f i = g i) : sum f = sum g := by
  rw [show f = g from funext h]

theorem sum_add {n : Nat} (f g : Fin n → R) : sum (fun i => f i + g i) = sum f + sum g := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum, ih]; grind

theorem sum_mul {n : Nat} (c : R) (f : Fin n → R) : sum (fun i => c * f i) = c * sum f := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum, ih]; grind

theorem sum_zero {n : Nat} : sum (fun _ : Fin n => (0 : R)) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [sum, ih]; grind

theorem sum_single {n : Nat} (i : Fin n) (f : Fin n → R) : sum (fun j => if j = i then f j else 0) = f i := by
  induction n with
  | zero => exact i.elim0
  | succ n ih =>
    simp only [sum]
    refine Fin.cases ?_ (fun i => ?_) i
    · have : sum (fun j : Fin n => if j.succ = 0 then f j.succ else 0) = 0 :=
        (sum_congr fun j => ite_eq_right (Fin.succ_ne_zero j)).trans sum_zero
      rw [this, ite_eq_left rfl]; grind
    · have : sum (fun j : Fin n => if j.succ = i.succ then f j.succ else 0) = f i.succ := by
        rw [← ih i (fun j => f j.succ)]
        exact sum_congr fun j => by simp only [Fin.succ_inj]
      rw [this, ite_eq_right (fun h => (Fin.succ_ne_zero i) h.symm)]; grind

end Sum

theorem sum_nonneg {n : Nat} {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) : 0 ≤ sum f := by
  induction n with
  | zero => exact Std.le_refl _
  | succ n ih => simp only [sum]; have := h 0; have := ih (fun i => h i.succ); grind

theorem sum_cast {n : Nat} (f : Fin n → Int) : ((sum f : Int) : Rat) = sum (fun i => (f i : Rat)) := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [sum, Rat.intCast_add, ih]

abbrev Gram (n : Nat) := Fin n → Fin n → Int
abbrev Vec (n : Nat) := Fin n → Int

variable {n : Nat}

/-- Inner product of two vectors with rational coordinates. -/
def inner (G : Gram n) (x y : Fin n → Rat) : Rat := sum fun i => sum fun j => (G i j : Rat) * (x i * y j)
/-- Squared length of a rational vector. -/
def form (G : Gram n) (x : Fin n → Rat) : Rat := inner G x x
/-- Squared length of a lattice vector, in whole numbers. -/
def formZ (G : Gram n) (x : Vec n) : Int := sum fun i => sum fun j => G i j * (x i * x j)

def Vec.rat (x : Vec n) : Fin n → Rat := fun i => x i

theorem form_rat (G : Gram n) (x : Vec n) : form G x.rat = formZ G x := by
  simp only [form, inner, formZ, sum_cast, Vec.rat, Rat.intCast_mul]

theorem inner_add (G : Gram n) (x y z : Fin n → Rat) : inner G x (fun i => y i + z i) = inner G x y + inner G x z := by
  simp only [inner, ← sum_add]
  exact sum_congr fun i => sum_congr fun j => by grind

theorem inner_smul (G : Gram n) (c : Rat) (x y : Fin n → Rat) : inner G x (fun i => c * y i) = c * inner G x y := by
  simp only [inner, ← sum_mul]
  exact sum_congr fun i => sum_congr fun j => by grind

/-- Parallelogram law. -/
theorem parallelogram (G : Gram n) (x y : Fin n → Rat) :
    form G (fun i => x i + y i) + form G (fun i => x i - y i) = 2 * form G x + 2 * form G y := by
  simp only [form, inner, ← sum_mul, ← sum_add]
  exact sum_congr fun i => sum_congr fun j => by grind

theorem form_sub (G : Gram n) (x y : Fin n → Rat) :
    form G (fun i => x i - y i) = form G x + form G y - inner G x y - inner G y x := by
  have : form G x + form G y - inner G x y - inner G y x =
      form G x + form G y + -1 * inner G x y + -1 * inner G y x := by grind
  rw [this]
  simp only [form, inner, ← sum_mul, ← sum_add]
  exact sum_congr fun i => sum_congr fun j => by grind

/-! ## Balls around lattice points -/

/-- `m` is the squared length of the shortest nonzero vectors, and `S` lists these vectors. -/
structure Shortest (G : Gram n) (m : Int) (S : List (List Int)) : Prop where
  bound : ∀ x : Vec n, (∃ i, x i ≠ 0) → m ≤ formZ G x
  list : ∀ x : Vec n, formZ G x = m ↔ List.ofFn x ∈ S
  distinct : S.Nodup
  positive : 0 < m
  semidefinite : ∀ x : Fin n → Rat, 0 ≤ form G x

/-- Open balls of squared radius `r` around lattice points are disjoint. A common point of two balls would, after a
shift, be a point `p` close to `0` and to a lattice vector `v`. -/
def BallsDisjoint (G : Gram n) (r : Rat) : Prop :=
  ∀ v : Vec n, (∃ i, v i ≠ 0) → ∀ p : Fin n → Rat, ¬ (form G p < r ∧ form G (fun i => p i - v i) < r)

/-- The largest squared radius is a quarter of the squared shortest length. -/
theorem balls_disjoint_iff {G : Gram n} {m : Int} {S : List (List Int)} (h : Shortest G m S) (r : Rat)
    (hn : ∃ x : Vec n, List.ofFn x ∈ S) : BallsDisjoint G r ↔ 4 * r ≤ m := by
  constructor
  · intro hd
    obtain ⟨v, hv⟩ := hn
    have hv := (h.list v).mpr hv
    have hne : ∃ i, v i ≠ 0 := by
      rcases Classical.em (∃ i, v i ≠ 0) with h1 | h1
      · exact h1
      · have : formZ G v = 0 := by
          unfold formZ
          rw [← sum_zero (R := Int) (n := n)]
          refine sum_congr fun i => ?_
          rw [← sum_zero (R := Int) (n := n)]
          refine sum_congr fun j => ?_
          have : v i = 0 := Classical.byContradiction fun h2 => h1 ⟨i, h2⟩
          rw [this]; grind
        have := h.positive; omega
    have h1 := hd v hne (fun i => (1/2) * v i)
    have half : form G (fun i => (1/2 : Rat) * v i) = (1/4) * (m : Rat) := by
      rw [← hv, ← form_rat]
      simp only [form, inner, ← sum_mul, Vec.rat]
      exact sum_congr fun i => sum_congr fun j => by grind
    have half' : form G (fun i => (1/2 : Rat) * v i - v i) = (1/4) * (m : Rat) := by
      rw [← half]; simp only [form, inner]
      exact sum_congr fun i => sum_congr fun j => by grind
    rw [half, half'] at h1; grind
  · rintro h1 v hv p ⟨h2, h3⟩
    have h4 := parallelogram G p (fun i => p i - v i)
    have h5 := h.semidefinite (fun i => p i + (p i - v i))
    have h6 : form G (fun i => p i - (p i - v i)) = (formZ G v : Rat) := by
      rw [← form_rat]; exact congrArg (form G) (funext fun i => by simp only [Vec.rat]; grind)
    have h7 : (m : Rat) ≤ formZ G v := Rat.intCast_le_intCast.mpr (h.bound v hv)
    grind

/-- Two different shortest vectors enclose at least 60 degrees: twice their inner product is at most `m`. -/
theorem sixty_degrees {G : Gram n} {m : Int} {S : List (List Int)} (h : Shortest G m S) (hsym : ∀ i j, G i j = G j i)
    {u v : Vec n} (hu : formZ G u = m) (hv : formZ G v = m) (hne : u ≠ v) : 2 * inner G u.rat v.rat ≤ m := by
  have h1 : ∃ i, u i - v i ≠ 0 := by
    rcases Classical.em (∃ i, u i - v i ≠ 0) with h1 | h1
    · exact h1
    · exact absurd (funext fun i => by
        have : u i - v i = 0 := Classical.byContradiction fun h2 => h1 ⟨i, h2⟩
        omega) hne
  have h2 : (m : Rat) ≤ formZ G (fun i => u i - v i) := Rat.intCast_le_intCast.mpr (h.bound _ h1)
  have h3 := form_sub G u.rat v.rat
  have h4 : form G (fun i => u.rat i - v.rat i) = formZ G (fun i => u i - v i) := by
    rw [← form_rat]; exact congrArg (form G) (funext fun i => by simp only [Vec.rat, Rat.intCast_sub])
  have h5 : inner G v.rat u.rat = inner G u.rat v.rat := by
    have swap : ∀ {k l : Nat} (f : Fin k → Fin l → Rat), (sum fun i => sum fun j => f i j) = sum fun j => sum fun i => f i j := by
      intro k l f
      induction k with
      | zero => simp only [sum]; exact sum_zero.symm
      | succ k ih => simp only [sum]; rw [ih, ← sum_add]
    unfold inner; rw [swap]
    exact sum_congr fun i => sum_congr fun j => by rw [hsym j i]; grind
  rw [h4, form_rat, form_rat, hu, hv, h5] at h3
  grind

/-! ## Finding all shortest vectors -/

/-- A square `weight * (coeffs · x)²`. -/
structure Square (n : Nat) where
  weight : Rat
  coeffs : Fin n → Rat

theorem square_sum (c : Fin n → Rat) (x : Fin n → Rat) (w : Rat) :
    (sum fun i => sum fun j => w * (c i * c j) * (x i * x j)) = w * ((sum fun i => c i * x i) * (sum fun i => c i * x i)) := by
  have h1 : ∀ i, (sum fun j => w * (c i * c j) * (x i * x j)) = (w * (sum fun i => c i * x i)) * (c i * x i) := by
    intro i
    have : (sum fun j => w * (c i * c j) * (x i * x j)) = sum fun j => (w * (c i * x i)) * (c j * x j) :=
      sum_congr fun j => by grind
    rw [this, sum_mul]; grind
  rw [sum_congr h1, sum_mul]; grind

/-- If the form is `w x_i²` plus weighted squares, then it is at least `w x_i²`. -/
theorem coordinate_bound (G : Gram n) (i : Fin n) (w : Rat) (S : List (Square n)) (hS : ∀ s ∈ S, 0 ≤ s.weight)
    (h : ∀ j k, (G j k : Rat) = (if j = i then (if k = i then w else 0) else 0) +
      total (S.map fun s => s.weight * (s.coeffs j * s.coeffs k))) (x : Fin n → Rat) : w * (x i * x i) ≤ form G x := by
  have key : ∀ S : List (Square n), (∀ s ∈ S, 0 ≤ s.weight) →
      0 ≤ sum fun j => sum fun k => total (S.map fun s => s.weight * (s.coeffs j * s.coeffs k)) * (x j * x k) := by
    intro S hS
    induction S with
    | nil =>
      refine Std.le_of_eq (Eq.symm ?_)
      rw [← sum_zero (R := Rat) (n := n)]; refine sum_congr fun j => ?_
      rw [← sum_zero (R := Rat) (n := n)]; refine sum_congr fun k => ?_
      simp only [List.map, total]; grind
    | cons s S ih =>
      have h1 := ih fun t ht => hS t (List.mem_cons_of_mem _ ht)
      have h2 := hS s List.mem_cons_self
      have h3 := square_sum s.coeffs x s.weight
      have h4 := Rat.mul_nonneg h2 (sq_nonneg (sum fun i => s.coeffs i * x i))
      have h5 : (sum fun j => sum fun k => total ((s :: S).map fun s => s.weight * (s.coeffs j * s.coeffs k)) * (x j * x k)) =
          (sum fun j => sum fun k => s.weight * (s.coeffs j * s.coeffs k) * (x j * x k)) +
          sum fun j => sum fun k => total (S.map fun s => s.weight * (s.coeffs j * s.coeffs k)) * (x j * x k) := by
        rw [← sum_add]; refine sum_congr fun j => ?_
        rw [← sum_add]; refine sum_congr fun k => ?_
        simp only [List.map, total]; grind
      rw [h5, h3]; grind
  have h1 := key S hS
  have h2 : form G x = (sum fun j => sum fun k => (if j = i then (if k = i then w else 0) else 0) * (x j * x k)) +
      sum fun j => sum fun k => total (S.map fun s => s.weight * (s.coeffs j * s.coeffs k)) * (x j * x k) := by
    unfold form inner; rw [← sum_add]; refine sum_congr fun j => ?_
    rw [← sum_add]; refine sum_congr fun k => ?_
    rw [h j k]; grind
  have h3 : (sum fun j => sum fun k => (if j = i then (if k = i then w else 0) else 0) * (x j * x k)) = w * (x i * x i) := by
    have e1 : ∀ j, (sum fun k => (if j = i then (if k = i then w else 0) else 0) * (x j * x k)) =
        if j = i then w * (x j * x i) else 0 := by
      intro j
      rcases Classical.em (j = i) with e | e
      · subst e
        have := sum_single j (fun k => w * (x j * x k))
        rw [ite_eq_left rfl, ← this]
        exact sum_congr fun k => by rcases Classical.em (k = j) with h | h <;> simp [h]
      · rw [ite_eq_right e]
        exact (sum_congr fun k => by rw [ite_eq_right e]; exact Rat.zero_mul _).trans sum_zero
    rw [sum_congr e1, sum_single i (fun j => w * (x j * x i))]
  rw [h2, h3]; grind

/-- All vectors with entries from `-r` to `r`. -/
def box (r : Nat) : (n : Nat) → List (Vec n)
  | 0 => [fun i => i.elim0]
  | n + 1 => (List.range (2 * r + 1)).flatMap fun a => (box r n).map fun f => Fin.cases ((a : Int) - r) f

theorem mem_box (r : Nat) : ∀ {n : Nat} (x : Vec n), (∀ i, -(r : Int) ≤ x i ∧ x i ≤ r) → x ∈ box r n := by
  intro n
  induction n with
  | zero => intro x _; exact List.mem_singleton.mpr (funext fun i => i.elim0)
  | succ n ih =>
    intro x hx
    have h0 := hx 0
    refine List.mem_flatMap.mpr ⟨(x 0 + r).toNat, List.mem_range.mpr (by omega), List.mem_map.mpr
      ⟨fun i => x i.succ, ih _ fun i => hx i.succ, funext fun i => ?_⟩⟩
    refine Fin.cases ?_ (fun i => rfl) i
    show (((x 0 + r).toNat : Nat) : Int) - r = x 0
    omega

/-- Weighted squares that bound each coordinate, and a box that must then contain all short vectors. -/
structure Bounds (n : Nat) where
  weight : Fin n → Rat
  squares : Fin n → List (Square n)
  radius : Nat

def Bounds.Valid (b : Bounds n) (G : Gram n) (m : Int) : Prop :=
  (∀ i, 0 < b.weight i ∧ (m : Rat) < b.weight i * ((b.radius + 1) * (b.radius + 1))) ∧
  (∀ i, ∀ s ∈ b.squares i, 0 ≤ s.weight) ∧
  (∀ i j k, (G j k : Rat) = (if j = i then (if k = i then b.weight i else 0) else 0) +
      total ((b.squares i).map fun s => s.weight * (s.coeffs j * s.coeffs k)))

instance (b : Bounds n) (G : Gram n) (m : Int) : Decidable (b.Valid G m) := inferInstanceAs (Decidable (_ ∧ _ ∧ _))

/-- What remains to be checked inside the box. -/
def BoxCheck (G : Gram n) (m : Int) (S : List (List Int)) (r : Nat) : Prop :=
  ∀ x ∈ box r n, (∀ i, x i = 0) ∨ (m < formZ G x ∧ List.ofFn x ∉ S) ∨ (formZ G x = m ∧ List.ofFn x ∈ S)

instance (G : Gram n) (m : Int) (S : List (List Int)) (r : Nat) : Decidable (BoxCheck G m S r) :=
  inferInstanceAs (Decidable (∀ x ∈ box r n, _))

theorem shortest_of_box {G : Gram n} {m : Int} {S : List (List Int)} {b : Bounds n} (hm : 0 < m) (hn : 0 < n)
    (hv : b.Valid G m) (hb : BoxCheck G m S b.radius) (hd : S.Nodup) (hz : List.ofFn (fun _ : Fin n => (0 : Int)) ∉ S)
    (hS : ∀ s ∈ S, s.length = n ∧ ∀ a ∈ s, -(b.radius : Int) ≤ a ∧ a ≤ b.radius) : Shortest G m S := by
  obtain ⟨h1, h2, h3⟩ := hv
  have low := fun i => coordinate_bound G i (b.weight i) (b.squares i) (h2 i) (h3 i)
  have psd : ∀ x : Fin n → Rat, 0 ≤ form G x := fun x => by
    have := low ⟨0, hn⟩ x
    have := Rat.mul_nonneg (Std.le_of_lt (h1 ⟨0, hn⟩).1) (sq_nonneg (x ⟨0, hn⟩))
    grind
  have inside : ∀ x : Vec n, formZ G x ≤ m → x ∈ box b.radius n := by
    intro x hx
    refine mem_box _ x fun i => ?_
    have h4 := low i x.rat
    rw [form_rat] at h4
    have h5 : ((formZ G x : Int) : Rat) ≤ (m : Rat) := Rat.intCast_le_intCast.mpr hx
    have h6 := (h1 i).2
    have h7 := (h1 i).1
    have h8 : x.rat i * x.rat i < ((b.radius : Rat) + 1) * (b.radius + 1) := by
      rcases Classical.em (x.rat i * x.rat i < ((b.radius : Rat) + 1) * (b.radius + 1)) with h | h
      · exact h
      · have := Rat.mul_nonneg (Std.le_of_lt h7) (b := x.rat i * x.rat i - ((b.radius : Rat) + 1) * (b.radius + 1)) (by grind)
        grind
    have hr : (0 : Rat) ≤ (b.radius : Rat) + 1 := by have := Quad.natCast_nonneg b.radius; grind
    have e : ((b.radius : Rat) + 1) = (((b.radius : Int) + 1 : Int) : Rat) := by rw [Rat.intCast_add, Rat.intCast_natCast]; rfl
    have h9 := sq_lt (a := x.rat i) hr h8
    have h10 := sq_lt (a := -x.rat i) hr (by grind)
    rw [e] at h9 h10
    simp only [Vec.rat, ← Rat.intCast_neg] at h9 h10
    have := Rat.intCast_lt_intCast.mp h9
    have := Rat.intCast_lt_intCast.mp h10
    omega
  have zero : ∀ x : Vec n, (∀ i, x i = 0) → formZ G x = 0 := by
    intro x hx
    unfold formZ
    rw [← sum_zero (R := Int) (n := n)]; refine sum_congr fun i => ?_
    rw [← sum_zero (R := Int) (n := n)]; refine sum_congr fun j => ?_
    rw [hx i]; grind
  refine ⟨fun x hx => ?_, fun x => ?_, hd, hm, psd⟩
  · rcases Int.lt_or_le m (formZ G x) with h | h
    · omega
    · rcases hb x (inside x h) with h4 | h4 | h4
      · obtain ⟨i, hi⟩ := hx; exact absurd (h4 i) hi
      · omega
      · omega
  · constructor
    · intro h
      rcases hb x (inside x (by omega)) with h4 | h4 | h4
      · have := zero x h4; omega
      · omega
      · exact h4.2
    · intro h
      obtain ⟨_, h5⟩ := hS _ h
      have h6 : x ∈ box b.radius n := mem_box _ x fun i => h5 _ (List.mem_ofFn.mpr ⟨i, rfl⟩)
      rcases hb x h6 with h4 | h4 | h4
      · exact absurd (by rw [← funext h4]; exact h) hz
      · exact absurd h h4.2
      · exact h4.1

/-! ## Density -/

/-- Determinant by expansion along the first row. -/
def det : {n : Nat} → (Fin n → Fin n → Rat) → Rat
  | 0, _ => 1
  | _ + 1, A => sum fun j => (if j.val % 2 = 0 then 1 else -1) * A 0 j * det fun i k => A i.succ (if k.val < j.val then k.castSucc else k.succ)

def Gram.det (G : Gram n) : Rat := PackingGyroFab.det fun i j => (G i j : Rat)

/-- Squared density of the ball packing with shortest squared length `m`, without the factor `V²` for the volume `V` of
the unit ball: `(m/4)^n / det G`. -/
def densitySq (G : Gram n) (m : Int) : Rat := ((m : Rat) / 4) ^ n / G.det

/-! ## The lattices of the plane, of space and of dimension four -/

/-- The bounds for a lattice whose form is given by squares per coordinate, written as lists. -/
def mkBounds (n radius : Nat) (weight : List Rat) (squares : List (List (Rat × List Rat))) : Bounds n where
  weight i := weight.getD i 0
  squares i := (squares.getD i []).map fun s => ⟨s.1, fun j => s.2.getD j 0⟩
  radius := radius

def mkGram (n : Nat) (rows : List (List Int)) : Gram n := fun i j => (rows.getD i []).getD j 0

/-- Square lattice. -/
def z2 : Gram 2 := mkGram 2 [[1, 0], [0, 1]]
/-- Hexagonal lattice, scaled to shortest squared length 2. -/
def a2 : Gram 2 := mkGram 2 [[2, 1], [1, 2]]
/-- Cubic lattice. -/
def z3 : Gram 3 := mkGram 3 [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
/-- Face-centred cubic lattice: the basis `(1,1,0), (1,0,1), (0,1,1)`. -/
def fcc : Gram 3 := mkGram 3 [[2, 1, 1], [1, 2, 1], [1, 1, 2]]
/-- Body-centred cubic lattice: the basis `(-1,1,1), (1,-1,1), (1,1,-1)`. -/
def bcc : Gram 3 := mkGram 3 [[3, -1, -1], [-1, 3, -1], [-1, -1, 3]]
/-- Hexagonal layers stacked exactly above each other, scaled to shortest squared length 2. -/
def prism : Gram 3 := mkGram 3 [[2, 1, 0], [1, 2, 0], [0, 0, 2]]
/-- A face-centred lattice pulled slightly apart: only six vectors keep the shortest length. -/
def loose : Gram 3 := mkGram 3 [[20, 9, 9], [9, 20, 9], [9, 9, 20]]
def z4 : Gram 4 := mkGram 4 [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]
/-- `D4`: the basis `(1,-1,0,0), (0,1,-1,0), (0,0,1,-1), (0,0,1,1)`. -/
def d4 : Gram 4 := mkGram 4 [[2, -1, 0, 0], [-1, 2, -1, -1], [0, -1, 2, 0], [0, -1, 0, 2]]

def z2Vectors : List (List Int) :=
  [[-1, 0], [0, -1], [0, 1], [1, 0]]

theorem z2_shortest : Shortest z2 1 z2Vectors :=
  shortest_of_box (b := mkBounds 2 1 [1, 1]
    [[(1, [0, 1])],
    [(1, [1, 0])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def a2Vectors : List (List Int) :=
  [[-1, 0], [-1, 1], [0, -1], [0, 1], [1, -1], [1, 0]]

theorem a2_shortest : Shortest a2 2 a2Vectors :=
  shortest_of_box (b := mkBounds 2 1 [(3/2), (3/2)]
    [[(2, [(1/2), 1])],
    [(2, [1, (1/2)])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def z3Vectors : List (List Int) :=
  [[-1, 0, 0], [0, -1, 0], [0, 0, -1], [0, 0, 1], [0, 1, 0], [1, 0, 0]]

theorem z3_shortest : Shortest z3 1 z3Vectors :=
  shortest_of_box (b := mkBounds 3 1 [1, 1, 1]
    [[(1, [0, 1, 0]), (1, [0, 0, 1])],
    [(1, [1, 0, 0]), (1, [0, 0, 1])],
    [(1, [1, 0, 0]), (1, [0, 1, 0])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def fccVectors : List (List Int) :=
  [[-1, 0, 0], [-1, 0, 1], [-1, 1, 0], [0, -1, 0], [0, -1, 1], [0, 0, -1], [0, 0, 1], [0, 1, -1], [0, 1, 0], [1, -1,
   0], [1, 0, -1], [1, 0, 0]]

theorem fcc_shortest : Shortest fcc 2 fccVectors :=
  shortest_of_box (b := mkBounds 3 1 [(4/3), (4/3), (4/3)]
    [[(2, [(1/2), 1, (1/2)]), ((3/2), [(1/3), 0, 1])],
    [(2, [1, (1/2), (1/2)]), ((3/2), [0, (1/3), 1])],
    [(2, [1, (1/2), (1/2)]), ((3/2), [0, 1, (1/3)])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def bccVectors : List (List Int) :=
  [[-1, -1, -1], [-1, 0, 0], [0, -1, 0], [0, 0, -1], [0, 0, 1], [0, 1, 0], [1, 0, 0], [1, 1, 1]]

theorem bcc_shortest : Shortest bcc 3 bccVectors :=
  shortest_of_box (b := mkBounds 3 1 [2, 2, 2]
    [[(3, [(-1/3), 1, (-1/3)]), ((8/3), [(-1/2), 0, 1])],
    [(3, [1, (-1/3), (-1/3)]), ((8/3), [0, (-1/2), 1])],
    [(3, [1, (-1/3), (-1/3)]), ((8/3), [0, 1, (-1/2)])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def prismVectors : List (List Int) :=
  [[-1, 0, 0], [-1, 1, 0], [0, -1, 0], [0, 0, -1], [0, 0, 1], [0, 1, 0], [1, -1, 0], [1, 0, 0]]

theorem prism_shortest : Shortest prism 2 prismVectors :=
  shortest_of_box (b := mkBounds 3 1 [(3/2), (3/2), 2]
    [[(2, [(1/2), 1, 0]), (2, [0, 0, 1])],
    [(2, [1, (1/2), 0]), (2, [0, 0, 1])],
    [(2, [1, (1/2), 0]), ((3/2), [0, 1, 0])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def looseVectors : List (List Int) :=
  [[-1, 0, 0], [0, -1, 0], [0, 0, -1], [0, 0, 1], [0, 1, 0], [1, 0, 0]]

theorem loose_shortest : Shortest loose 20 looseVectors :=
  shortest_of_box (b := mkBounds 3 1 [(418/29), (418/29), (418/29)]
    [[(20, [(9/20), 1, (9/20)]), ((319/20), [(9/29), 0, 1])],
    [(20, [1, (9/20), (9/20)]), ((319/20), [0, (9/29), 1])],
    [(20, [1, (9/20), (9/20)]), ((319/20), [0, 1, (9/29)])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def z4Vectors : List (List Int) :=
  [[-1, 0, 0, 0], [0, -1, 0, 0], [0, 0, -1, 0], [0, 0, 0, -1], [0, 0, 0, 1], [0, 0, 1, 0], [0, 1, 0, 0], [1, 0, 0, 0]]

theorem z4_shortest : Shortest z4 1 z4Vectors :=
  shortest_of_box (b := mkBounds 4 1 [1, 1, 1, 1]
    [[(1, [0, 1, 0, 0]), (1, [0, 0, 1, 0]), (1, [0, 0, 0, 1])],
    [(1, [1, 0, 0, 0]), (1, [0, 0, 1, 0]), (1, [0, 0, 0, 1])],
    [(1, [1, 0, 0, 0]), (1, [0, 1, 0, 0]), (1, [0, 0, 0, 1])],
    [(1, [1, 0, 0, 0]), (1, [0, 1, 0, 0]), (1, [0, 0, 1, 0])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

def d4Vectors : List (List Int) :=
  [[-1, -2, -1, -1], [-1, -1, -1, -1], [-1, -1, -1, 0], [-1, -1, 0, -1], [-1, -1, 0, 0], [-1, 0, 0, 0], [0, -1, -1,
   -1], [0, -1, -1, 0], [0, -1, 0, -1], [0, -1, 0, 0], [0, 0, -1, 0], [0, 0, 0, -1], [0, 0, 0, 1], [0, 0, 1, 0], [0,
   1, 0, 0], [0, 1, 0, 1], [0, 1, 1, 0], [0, 1, 1, 1], [1, 0, 0, 0], [1, 1, 0, 0], [1, 1, 0, 1], [1, 1, 1, 0], [1,
   1, 1, 1], [1, 2, 1, 1]]

theorem d4_shortest : Shortest d4 2 d4Vectors :=
  shortest_of_box (b := mkBounds 4 2 [1, (1/2), 1, 1]
    [[(2, [(-1/2), 1, (-1/2), (-1/2)]), ((3/2), [(-1/3), 0, 1, (-1/3)]), ((4/3), [(-1/2), 0, 0, 1])],
    [(2, [1, (-1/2), 0, 0]), (2, [0, (-1/2), 1, 0]), (2, [0, (-1/2), 0, 1])],
    [(2, [1, (-1/2), 0, 0]), ((3/2), [0, 1, (-2/3), (-2/3)]), ((4/3), [0, 0, (-1/2), 1])],
    [(2, [1, (-1/2), 0, 0]), ((3/2), [0, 1, (-2/3), (-2/3)]), ((4/3), [0, 0, 1, (-1/2)])]]) (by decide) (by decide)
    (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel) (by decide +kernel)

/-! ## Comparing densities

The factor `V²` is the same for two lattices of equal dimension, so these ratios are ratios of squared densities. -/

theorem hexagonal_over_square : densitySq a2 2 / densitySq z2 1 = 4/3 := by decide +kernel
theorem fcc_over_cubic : densitySq fcc 2 / densitySq z3 1 = 2 := by decide +kernel
theorem bcc_over_cubic : densitySq bcc 3 / densitySq z3 1 = 27/16 := by decide +kernel
theorem fcc_over_bcc : densitySq fcc 2 / densitySq bcc 3 = 32/27 := by decide +kernel
theorem d4_over_cubic : densitySq d4 2 / densitySq z4 1 = 4 := by decide +kernel

/-- Number of balls that touch a given ball in the lattice packing: 4 and 6 in the plane, 6, 8 and 12 in space, 24 in
dimension four. -/
theorem kissing_numbers : z2Vectors.length = 4 ∧ a2Vectors.length = 6 ∧ z3Vectors.length = 6 ∧ bccVectors.length = 8 ∧
    fccVectors.length = 12 ∧ d4Vectors.length = 24 := by decide +kernel

/-- "The denser lattice has more contacts" fails: `loose` is denser than `bcc` with six contacts against eight.
"The number of contacts fixes the density" fails: `prism` has eight contacts like `bcc` and density ratio `4/3`. -/
theorem contacts_do_not_order_density :
    (looseVectors.length = 6 ∧ bccVectors.length = 8 ∧ densitySq bcc 3 < densitySq loose 20) ∧
    (prismVectors.length = bccVectors.length ∧ densitySq prism 2 < densitySq bcc 3 ∧
      densitySq prism 2 / densitySq z3 1 = 4/3) := by decide +kernel

/-! ## No lattice of the plane is denser than the hexagonal one -/

/-- Lagrange's reduction: if `a x² + 2b xy + c y²` is at least `m` at every nonzero pair of whole numbers, then
`3 m² ≤ 4 (a c - b²)`. -/
theorem plane_bound (m : Int) (hm : 0 < m) (k : Nat) : ∀ a b c : Int, a.toNat ≤ k →
    (∀ x y : Int, (x ≠ 0 ∨ y ≠ 0) → m ≤ a * (x * x) + 2 * b * (x * y) + c * (y * y)) →
    3 * (m * m) ≤ 4 * (a * c - b * b) := by
  induction k with
  | zero =>
    intro a b c hk h
    have := h 1 0 (Or.inl (by decide)); omega
  | succ k ih =>
    intro a b c hk h
    have ha : m ≤ a := by have := h 1 0 (Or.inl (by decide)); omega
    -- shift the second basis vector by `t` copies of the first, so that `2 |b + t a| ≤ a`
    obtain ⟨t, h1, h2⟩ : ∃ t : Int, 2 * (b + t * a) ≤ a ∧ -a ≤ 2 * (b + t * a) := by
      refine ⟨-((2 * b + a) / (2 * a)), ?_⟩
      have e1 := Int.mul_ediv_add_emod (2 * b + a) (2 * a)
      have e2 := Int.emod_nonneg (2 * b + a) (show 2 * a ≠ 0 by omega)
      have e3 := Int.emod_lt_of_pos (2 * b + a) (show 0 < 2 * a by omega)
      generalize (2 * b + a) / (2 * a) = q at *
      generalize (2 * b + a) % (2 * a) = r at *
      have e4 : 2 * (b + -q * a) = r - a := by grind
      rw [e4]; omega
    have hc : a * (c + 2 * b * t + a * (t * t)) - (b + t * a) * (b + t * a) = a * c - b * b := by grind
    have hf : ∀ x y : Int, (x ≠ 0 ∨ y ≠ 0) →
        m ≤ a * (x * x) + 2 * (b + t * a) * (x * y) + (c + 2 * b * t + a * (t * t)) * (y * y) := by
      intro x y hxy
      have := h (x + t * y) y (by
        rcases Classical.em (y = 0) with e | e
        · subst e; rw [Int.mul_zero, Int.add_zero]; exact hxy
        · exact Or.inr e)
      grind
    generalize b + t * a = b' at *
    generalize c + 2 * b * t + a * (t * t) = c' at *
    have hc0 := hf 0 1 (Or.inr (by decide))
    rw [← hc]
    rcases Int.lt_or_le c' a with h3 | h3
    · have := ih c' b' a (by omega) (fun x y hxy => by have := hf y x hxy.symm; grind)
      grind
    · have q1 : 0 ≤ (a - 2 * b') * (a + 2 * b') := Int.mul_nonneg (by omega) (by omega)
      have q2 : 0 ≤ a * (c' - a) := Int.mul_nonneg (by omega) (by omega)
      have q3 : 0 ≤ (a - m) * (a + m) := Int.mul_nonneg (by omega) (by omega)
      grind

/-- Among all lattices of the plane the hexagonal one has the largest density. -/
theorem hexagonal_densest (G : Gram 2) (hs : G 0 1 = G 1 0) {m : Int} {S : List (List Int)} (h : Shortest G m S)
    (hd : 0 < G.det) : densitySq G m ≤ densitySq a2 2 := by
  have e : ∀ x : Vec 2, formZ G x = G 0 0 * (x 0 * x 0) + 2 * G 0 1 * (x 0 * x 1) + G 1 1 * (x 1 * x 1) := by
    intro x
    show (_ + (_ + 0)) + ((_ + (_ + 0)) + 0) = _
    simp only [Fin.succ_zero_eq_one]; rw [← hs]; grind
  have h1 := plane_bound m h.positive _ (G 0 0) (G 0 1) (G 1 1) (Nat.le_refl _) (fun x y hxy => by
    have h2 := h.bound (fun i => if i = 0 then x else y) (by
      rcases hxy with h3 | h3
      · exact ⟨0, h3⟩
      · exact ⟨1, h3⟩)
    rw [e] at h2; exact h2)
  have h2 : G.det = ((G 0 0 * G 1 1 - G 0 1 * G 0 1 : Int) : Rat) := by
    rw [Rat.intCast_sub, Rat.intCast_mul, Rat.intCast_mul]
    show (1 * (G 0 0 : Rat) * (1 * (G 1 1 : Rat) * 1 + 0) + (-1 * (G 0 1 : Rat) * (1 * (G 1 0 : Rat) * 1 + 0) + 0)) = _
    rw [← hs]; grind
  have h3 : (3 : Rat) * (m * m) ≤ 4 * G.det := by
    have := Rat.intCast_le_intCast.mpr h1
    rw [h2]; simp only [Rat.intCast_mul] at this; exact this
  have h4 : densitySq a2 2 = 1/12 := by decide +kernel
  rw [h4]; unfold densitySq
  rw [div_le_iff hd, show ((m : Rat) / 4) ^ 2 = m * m / 16 by grind]; grind

end PackingGyroFab
