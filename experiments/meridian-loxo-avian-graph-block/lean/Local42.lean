import Init

namespace Local42

-- A chart over the rationals. No floating point or trigonometric oracle.
abbrev C := Rat × Rat
def mul (a b : C) : C := (a.1*b.1 - a.2*b.2, a.1*b.2 + a.2*b.1)
def sq (a : C) := a.1*a.1 + a.2*a.2
def one : C := (1,0)

theorem mul_assoc (a b c : C) : mul (mul a b) c = mul a (mul b c) := by
  apply Prod.ext <;> simp only [mul] <;> grind

theorem sq_mul (a b : C) : sq (mul a b) = sq a * sq b := by
  simp only [sq, mul]
  grind

theorem unit_invariance (a x : C) (h : sq a = 1) : sq (mul a x) = sq x := by
  rw [sq_mul, h]
  grind

-- f sends a signed displacement to a chart multiplier.
structure Flow where
  f : Int → C
  zero : f 0 = one
  add : ∀ i j, f (i+j) = mul (f i) (f j)

def rel (g : Flow) (i j : Int) := g.f (j-i)

theorem shift (g : Flow) (i j b : Int) : rel g (i+b) (j+b) = rel g i j := by
  unfold rel
  congr 1
  omega

theorem relative_composition (g : Flow) (i j k : Int) :
    mul (rel g j k) (rel g i j) = rel g i k := by
  unfold rel
  rw [← g.add]
  congr 1
  omega

theorem invertible (g : Flow) (i j : Int) : mul (rel g j i) (rel g i j) = one := by
  rw [relative_composition]
  simp [rel, g.zero]

theorem gain_step (g : Flow) (n : Int) (h : sq (g.f 1) < 1) (p : 0 < sq (g.f n)) :
    sq (g.f (n+1)) < sq (g.f n) := by
  rw [g.add, sq_mul]
  have := Rat.mul_pos p (show 0 < 1 - sq (g.f 1) by grind)
  grind

-- Finite sums, including repeated indices. A substochastic spare slot has value zero.
variable {I : Type}
def total (s : List I) (f : I → Rat) : Rat := (s.map f).sum

theorem swap (s t : List I) (f : I → I → Rat) :
    total s (fun i => total t (f i)) = total t (fun j => total s (fun i => f i j)) := by
  induction s with
  | nil =>
    induction t <;> simp only [total, List.map_cons, List.sum_cons, List.map_nil, List.sum_nil] at * <;> grind
  | cons i s ih =>
    have h : total (i::s) (fun i => total t (f i)) = total t (f i) +
        total t (fun j => total s (fun i => f i j)) := by
      simpa [total] using congrArg (total t (f i) + ·) ih
    rw [h]
    clear h ih
    induction t with
    | nil => simp [total] <;> grind
    | cons j t ht =>
      simp only [total, List.map_cons, List.sum_cons] at *
      grind

theorem total_mono (s : List I) (f g : I → Rat) (h : ∀ i, f i ≤ g i) :
    total s f ≤ total s g := by
  induction s with
  | nil => simp [total]
  | cons i s ih =>
    have := h i
    simp only [total, List.map_cons, List.sum_cons] at *
    grind

theorem scale_total (s : List I) (f : I → Rat) (a : Rat) :
    total s (fun i => f i * a) = total s f * a := by
  induction s <;> simp only [total, List.map_cons, List.sum_cons,
    List.map_nil, List.sum_nil] at * <;> grind

theorem square (x : Rat) : 0 ≤ x*x := by
  by_cases h : 0 ≤ x
  · exact Rat.mul_nonneg h h
  · have p : 0 ≤ -x := by grind
    have := Rat.mul_nonneg p p
    grind

theorem variance (s : List I) (w x : I → Rat) (m : Rat) (hw : ∀ i, 0 ≤ w i) :
    0 ≤ total s (fun i => w i * (x i*x i)) -
      2*m*total s (fun i => w i*x i) + m*m*total s w := by
  induction s with
  | nil => simp [total] <;> grind
  | cons i s ih =>
    have := Rat.mul_nonneg (hw i) (square (x i - m))
    simp only [total, List.map_cons, List.sum_cons] at *
    grind

def avg (s : List I) (w x : I → Rat) := total s (fun j => w j*x j)

theorem row_bound (s : List I) (w x : I → Rat) (hw : ∀ i, 0 ≤ w i)
    (hs : total s w ≤ 1) :
    avg s w x * avg s w x ≤ total s (fun i => w i * (x i*x i)) := by
  have v := variance s w x (avg s w x) hw
  have u := Rat.mul_le_mul_of_nonneg_left hs (square (avg s w x))
  unfold avg at *
  grind

def energy (s : List I) (x : I → Rat) := total s (fun i => x i*x i)

theorem spectral_contraction (s : List I) (W : I → I → Rat) (x : I → Rat)
    (pos : ∀ i j, 0 ≤ W i j) (row : ∀ i, total s (W i) ≤ 1)
    (col : ∀ j, total s (fun i => W i j) ≤ 1) :
    energy s (fun i => avg s (W i) x) ≤ energy s x := by
  unfold energy
  have r := total_mono s _ _ (fun i => row_bound s (W i) x (pos i) (row i))
  rw [swap s s (fun i j => W i j * (x j*x j))] at r
  have c := total_mono s (fun j => total s (fun i => W i j * (x j*x j)))
    (fun j => x j*x j) (by
      intro j
      rw [scale_total s (fun i => W i j)]
      have := Rat.mul_le_mul_of_nonneg_left (col j) (square (x j))
      grind)
  grind

-- A typed transition tree executes in input order, regardless of balance.
inductive Tree (A : Type) where
  | leaf (step : A → A)
  | fork (left right : Tree A)

variable {A : Type}
def tape : Tree A → List (A → A)
  | .leaf f => [f]
  | .fork l r => tape l ++ tape r

def run : Tree A → A → A
  | .leaf f => f
  | .fork l r => run r ∘ run l

theorem graph_sound (t : Tree A) (x : A) :
    run t x = (tape t).foldl (fun a f => f a) x := by
  induction t generalizing x with
  | leaf f => rfl
  | fork l r hl hr => simp [run, tape, List.foldl_append, hl, hr]

def walk (p : A → A) : Nat → A → A
  | 0 => id
  | n+1 => p ∘ walk p n

theorem pointer_jump (p : A → A) (m n : Nat) (x : A) :
    walk p (m+n) x = walk p n (walk p m x) := by
  induction n <;> simp_all [walk]

-- A selected unoriented edge toggles both endpoints, including loops.
abbrev Edge := Nat × Nat
def edgeBit (e : Edge) (v : Nat) : Bool := (e.1 == v) ^^ (e.2 == v)
def boundary (xs : List Edge) (v : Nat) : Bool :=
  xs.foldr (fun e a => edgeBit e v ^^ a) false

theorem boundary_add (xs ys : List Edge) (v : Nat) :
    boundary (xs ++ ys) v = (boundary xs v ^^ boundary ys v) := by
  induction xs <;> simp_all [boundary]

theorem path_step (a b c v : Nat) :
    (edgeBit (a,b) v ^^ edgeBit (b,c) v) = edgeBit (a,c) v := by
  simp only [edgeBit]
  cases a == v <;> cases b == v <;> cases c == v <;> rfl

def path (a : Nat) : List Nat → Nat → List Edge
  | [], b => [(a,b)]
  | v::vs, b => (a,v) :: path v vs b

theorem telescope (a b v : Nat) (xs : List Nat) :
    boundary (path a xs b) v = edgeBit (a,b) v := by
  induction xs generalizing a with
  | nil => simp [path, boundary]
  | cons u xs ih =>
    change (edgeBit (a,u) v ^^ boundary (path u xs b) v) = _
    rw [ih, path_step]

theorem cycle_invariance (x : List Edge) (a v : Nat) (xs : List Nat) :
    boundary (x ++ path a xs a) v = boundary x v := by
  rw [boundary_add, telescope]
  simp [edgeBit]

def check (vs : List Nat) (xs : List Edge) (b : Nat → Bool) :=
  vs.all (fun v => boundary xs v == b v)

theorem certificate (vs : List Nat) (xs : List Edge) (b : Nat → Bool) :
    check vs xs b = true ↔ ∀ v ∈ vs, boundary xs v = b v := by
  simp [check]

theorem valid_difference (x y : List Edge) (v : Nat) :
    boundary (x ++ y) v = false ↔ boundary x v = boundary y v := by
  rw [boundary_add]
  cases boundary x v <;> cases boundary y v <;> decide


-- Concrete representation on forward paths, without any homomorphism hypothesis.
def power (z : C) : Nat → C
  | 0 => one
  | n+1 => mul z (power z n)

theorem power_add (z : C) (m n : Nat) :
    power z (m+n) = mul (power z n) (power z m) := by
  induction n with
  | zero => apply Prod.ext <;> simp [power, one, mul] <;> grind
  | succ n ih => rw [Nat.add_succ, power, power, ih, mul_assoc]

theorem power_positive (z : C) (h : 0 < sq z) (m : Nat) :
    0 < sq (power z m) := by
  induction m with
  | zero => simp only [power, sq, one]; grind
  | succ m ih => rw [power, sq_mul]; exact Rat.mul_pos h ih

theorem strict_decay (z : C) (h : 0 < sq z) (u : sq z < 1) (m : Nat) :
    sq (power z (m+1)) < sq (power z m) := by
  rw [power, sq_mul]
  have := Rat.mul_pos (show 0 < 1 - sq z by grind) (power_positive z h m)
  grind

-- The repeated rows of a uniform consensus matrix kill every zero-mean component.
theorem consensus_zero (s : List I) (x : I → Rat) (c : Rat) (h : total s x = 0) :
    avg s (fun _ => c) x = 0 := by
  have e : (fun i => c*x i) = (fun i => x i*c) := by funext i; grind
  unfold avg
  rw [e, scale_total, h]
  grind

-- The convexity calculation also holds for an attenuated complex transport.
theorem transport_bound (z x : C) (h : sq z ≤ 1) : sq (mul z x) ≤ sq x := by
  rw [sq_mul]
  have hx : 0 ≤ sq x := by
    have a := square x.1
    have b := square x.2
    unfold sq
    grind
  have := Rat.mul_le_mul_of_nonneg_left h hx
  grind

theorem noncommuting (f g : A → A) (x : A) (h : g (f x) ≠ f (g x))
    (score : List (A → A) → A) (symm : score [f,g] = score [g,f]) :
    score [f,g] ≠ run (.fork (.leaf f) (.leaf g)) x ∨
    score [g,f] ≠ run (.fork (.leaf g) (.leaf f)) x := by
  change score [f,g] ≠ g (f x) ∨ score [g,f] ≠ f (g x)
  grind
end Local42
