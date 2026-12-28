import Init

/-!
Rational certificates without normalisation. A value is a difference
of two natural numbers over a positive denominator. Equality of values
is cross multiplication, so no quotient representation is required.
-/

namespace DecisionBounds

structure Q where
  p : Nat
  n : Nat
  d : Nat
  hd : 0 < d

namespace Q

def plus (x y : Q) : Q :=
  ⟨x.p*y.d + y.p*x.d, x.n*y.d + y.n*x.d, x.d*y.d, Nat.mul_pos x.hd y.hd⟩

def times (x y : Q) : Q :=
  ⟨x.p*y.p + x.n*y.n, x.p*y.n + x.n*y.p, x.d*y.d, Nat.mul_pos x.hd y.hd⟩

def opp (x : Q) : Q := ⟨x.n, x.p, x.d, x.hd⟩

def whole (k : Nat) : Q := ⟨k, 0, 1, Nat.zero_lt_succ _⟩

instance : Add Q := ⟨plus⟩
instance : Mul Q := ⟨times⟩
instance : Neg Q := ⟨opp⟩
instance : Sub Q := ⟨fun x y => x + -y⟩
instance : OfNat Q k := ⟨whole k⟩

def NN (x : Q) : Prop := x.n ≤ x.p
def Pos (x : Q) : Prop := x.n < x.p
def Same (x y : Q) : Prop := (x-y).p = (x-y).n
infix:50 " ≃ᵣ " => Same

instance : LE Q := ⟨fun x y => NN (y-x)⟩
instance : LT Q := ⟨fun x y => Pos (y-x)⟩

theorem assoc (a b c : Nat) : a*b*c = a*(b*c) := by
  induction c with
  | zero => rfl
  | succ k ih => rw [Nat.mul_succ, Nat.mul_succ, Nat.mul_add, ih]

theorem lcomm (a b c : Nat) : a*(b*c) = b*(a*c) :=
  (assoc a b c).symm.trans ((congrArg (· * c) (Nat.mul_comm a b)).trans (assoc b a c))

theorem distr (a b c : Nat) : (a+b)*c = a*c + b*c := by
  rw [Nat.mul_comm, Nat.mul_add, Nat.mul_comm c a, Nat.mul_comm c b]

/- Match one monomial at a time in sums with a trailing zero. -/
def Pick (x y z : Nat) := x+y = z

theorem found {x y : Nat} : Pick x y (x+y) := rfl

theorem skipOne {x y z w : Nat} (h : Pick x y z) : Pick x (w+y) (w+z) :=
  (Nat.add_left_comm _ _ _).trans (congrArg (w+·) h)

theorem takeOne {x y z w : Nat} (h : Pick x w z) (k : y = w) : x+y = z :=
  (congrArg (x+·) k).trans h

theorem pad (x y : Nat) (h : x+0 = y+0) : x = y := h

macro "polyNat" : tactic => `(tactic| (
  apply pad
  conv =>
    lhs
    arg 1
    simp only [Nat.mul_add, distr, Nat.mul_zero, Nat.zero_mul, Nat.one_mul, Nat.mul_one,
      Nat.add_zero, Nat.zero_add, Nat.add_assoc]
    simp only [assoc, lcomm, Nat.mul_comm]
  conv =>
    rhs
    arg 1
    simp only [Nat.mul_add, distr, Nat.mul_zero, Nat.zero_mul, Nat.one_mul, Nat.mul_one,
      Nat.add_zero, Nat.zero_add, Nat.add_assoc]
    simp only [assoc, lcomm, Nat.mul_comm]
  conv => lhs; simp only [Nat.add_assoc]
  conv => rhs; simp only [Nat.add_assoc]
  repeat
    first | (with_reducible rfl) | (apply takeOne; (repeat first | (with_reducible apply found) | (with_reducible apply skipOne)))
  ))

theorem diff (x y : Q) : x-y = x + -y := rfl
theorem addP (x y : Q) : (x+y).p = x.p*y.d + y.p*x.d := rfl
theorem addN (x y : Q) : (x+y).n = x.n*y.d + y.n*x.d := rfl
theorem addD (x y : Q) : (x+y).d = x.d*y.d := rfl
theorem mulP (x y : Q) : (x*y).p = x.p*y.p + x.n*y.n := rfl
theorem mulN (x y : Q) : (x*y).n = x.p*y.n + x.n*y.p := rfl
theorem mulD (x y : Q) : (x*y).d = x.d*y.d := rfl
theorem oppP (x : Q) : (-x).p = x.n := rfl
theorem oppN (x : Q) : (-x).n = x.p := rfl
theorem oppD (x : Q) : (-x).d = x.d := rfl
theorem oneP : (1 : Q).p = 1 := rfl
theorem oneN : (1 : Q).n = 0 := rfl
theorem oneD : (1 : Q).d = 1 := rfl
theorem zeroP : (0 : Q).p = 0 := rfl
theorem zeroN : (0 : Q).n = 0 := rfl
theorem zeroD : (0 : Q).d = 1 := rfl

macro "polyQ" : tactic => `(tactic| (
  unfold Same
  conv =>
    lhs
    simp only [diff, addP, addN, addD, mulP, mulN, mulD, oppP, oppN, oppD, oneP, oneN, oneD, zeroP, zeroN, zeroD]
  conv =>
    rhs
    simp only [diff, addP, addN, addD, mulP, mulN, mulD, oppP, oppN, oppD, oneP, oneN, oneD, zeroP, zeroN, zeroD]
  polyNat
  ))

variable {x y z u v : Q}

theorem nn_move (h : NN x) (e : x ≃ᵣ y) : NN y := by
  have a := Nat.mul_le_mul_right y.d h
  have b : x.p*y.d + y.n*x.d = x.n*y.d + y.p*x.d := e
  have c : x.p*y.d + y.n*x.d ≤ x.p*y.d + y.p*x.d :=
    Nat.le_trans (Nat.le_of_eq b) (Nat.add_le_add_right a _)
  have j : y.n*x.d ≤ y.p*x.d := Nat.le_of_not_lt fun g =>
    Nat.not_lt_of_ge c (Nat.add_lt_add_left g _)
  exact Nat.le_of_mul_le_mul_right j x.hd

theorem pos_move (h : Pos x) (e : x ≃ᵣ y) : Pos y := by
  have a := Nat.mul_lt_mul_of_pos_right h y.hd
  have b : x.p*y.d + y.n*x.d = x.n*y.d + y.p*x.d := e
  have c : x.p*y.d + y.n*x.d < x.p*y.d + y.p*x.d :=
    Nat.lt_of_le_of_lt (Nat.le_of_eq b) (Nat.add_lt_add_right a _)
  have j : y.n*x.d < y.p*x.d := Nat.lt_of_add_lt_add_left c
  exact Nat.lt_of_not_ge fun g => Nat.not_lt_of_ge (Nat.mul_le_mul_right x.d g) j

theorem nn_add (h : NN x) (k : NN y) : NN (x+y) :=
  Nat.add_le_add (Nat.mul_le_mul_right y.d h) (Nat.mul_le_mul_right x.d k)

theorem pos_add (h : Pos x) (k : NN y) : Pos (x+y) :=
  Nat.lt_of_lt_of_le (Nat.add_lt_add_right (Nat.mul_lt_mul_of_pos_right h y.hd) _)
    (Nat.add_le_add_left (Nat.mul_le_mul_right x.d k) _)

theorem gap {i j : Nat} (h : i ≤ j) : ∃ r, j = i+r := by
  induction h with
  | refl => exact ⟨0, rfl⟩
  | step _ ih =>
    obtain ⟨r, f⟩ := ih
    exact ⟨r+1, congrArg Nat.succ f⟩

theorem nn_mul (h : NN x) (k : NN y) : NN (x*y) := by
  obtain ⟨r, g⟩ := gap h
  change x.p*y.n+x.n*y.p ≤ x.p*y.p+x.n*y.n
  rw [g, distr, distr, Nat.add_right_comm, Nat.add_right_comm (x.n*y.p), Nat.add_comm (x.n*y.p)]
  exact Nat.add_le_add_left (Nat.mul_le_mul_left r k) _

theorem pos_mul (h : Pos x) (k : Pos y) : Pos (x*y) := by
  obtain ⟨r, g⟩ := gap (Nat.le_of_lt h)
  have rp : 0 < r := Nat.lt_of_add_lt_add_left (n := x.n) (k := 0) (by rw [← g]; exact h)
  change x.p*y.n+x.n*y.p < x.p*y.p+x.n*y.n
  rw [g, distr, distr, Nat.add_right_comm, Nat.add_right_comm (x.n*y.p), Nat.add_comm (x.n*y.p)]
  exact Nat.add_lt_add_left (Nat.mul_lt_mul_of_pos_left k rp) _

theorem nn_refl (x : Q) : x ≤ x := Nat.le_of_eq (Nat.add_comm _ _)
theorem of_pos (h : Pos x) : NN x := Nat.le_of_lt h

theorem lt_le (h : x < y) (k : y ≤ z) : x < z :=
  pos_move (pos_add (x := y-x) (y := z-y) h k) (by polyQ)

theorem le_le (h : x ≤ y) (k : y ≤ z) : x ≤ z :=
  nn_move (nn_add (x := y-x) (y := z-y) h k) (by polyQ)

theorem le_lt (h : x ≤ y) (k : y < z) : x < z :=
  pos_move (pos_add (x := z-y) (y := y-x) k h) (by polyQ)

theorem le_add (h : x ≤ y) (k : u ≤ v) : x+u ≤ y+v :=
  nn_move (nn_add (x := y-x) (y := v-u) h k) (by polyQ)

theorem not_lt (h : x ≤ y) : ¬ y < x := by
  change y.n*x.d + x.p*y.d ≤ y.p*x.d + x.n*y.d at h
  rw [Nat.add_comm, Nat.add_comm (y.p*x.d)] at h
  exact Nat.not_lt_of_ge h

theorem opposite (x : Q) : NN x ∨ NN (-x) := Nat.le_total x.n x.p

theorem pos_of_mul (h : Pos (x*y)) (k : NN y) : Pos x := by
  apply Nat.lt_of_not_ge
  intro g
  exact Nat.not_lt_of_ge (nn_mul (x := -x) g k)
    (show Pos (-(-x*y)) from by
      change x.p*y.n+x.n*y.p < x.p*y.p+x.n*y.n at h
      change x.n*y.p+x.p*y.n < x.n*y.n+x.p*y.p
      rw [Nat.add_comm, Nat.add_comm (x.n*y.n)]
      exact h)

theorem ge_zero (h : NN x) : 0 ≤ x :=
  nn_move h (by polyQ)

theorem mul_mono (h : x ≤ y) (k : NN z) : x*z ≤ y*z :=
  nn_move (nn_mul (x := y-x) h k) (by polyQ)

theorem mono_mul (h : x ≤ y) (k : NN z) : z*x ≤ z*y :=
  nn_move (nn_mul (y := y-x) k h) (by polyQ)

theorem neg_mono (h : x ≤ y) : -y ≤ -x :=
  nn_move (x := y-x) h (by polyQ)

set_option maxHeartbeats 1000000 in
theorem shift {q : Q} (h : y < (x+y)*(1-q)) : q*y < x*(1-q) :=
  pos_move (x := (x+y)*(1-q)-y) h (by polyQ)

theorem pos_zero (h : 0 < x) : Pos x := pos_move (x := x-0) h (by polyQ)

theorem q_ext (a b : Q) (p : a.p = b.p) (n : a.n = b.n) (d : a.d = b.d) : a = b := by
  cases a
  cases b
  cases p
  cases n
  cases d
  rfl

theorem times_swap (x y : Q) : x*y = y*x := by
  apply q_ext
  · rw [mulP, mulP, Nat.mul_comm x.p, Nat.mul_comm x.n]
  · rw [mulN, mulN, Nat.mul_comm x.p, Nat.mul_comm x.n, Nat.add_comm]
  · exact Nat.mul_comm _ _

theorem times_assoc (x y z : Q) : x*y*z = x*(y*z) := by
  apply q_ext
  · rw [mulP, mulP, mulN, mulP, mulP, mulN]
    polyNat
  · rw [mulN, mulP, mulN, mulN, mulN, mulP]
    polyNat
  · exact assoc _ _ _

theorem cancel_plus (h : x+y ≤ x+z) : y ≤ z :=
  nn_move (x := x+z-(x+y)) h (by polyQ)

end Q

open Q

/-- A strict gate remains open. The rate seen now bounds the next loss
of margin after multiplication by q. No estimate of an infinite sum. -/
theorem clock_budget (m d : Nat → Q) (q : Q) (hq : q < 1)
    (step : ∀ t, m t ≤ m (t+1) + d (t+1))
    (contract : ∀ t, d (t+1) ≤ q*d t)
    (gate : q*d 0 < m 0*(1-q)) (t : Nat) : q*d t < m t*(1-q) := by
  induction t with
  | zero => exact gate
  | succ i ih =>
    exact shift (lt_le (le_lt (contract i) ih) (mul_mono (step i) (of_pos hq)))

/-- Score functions may be indexed by any type of classes. The strict
winner stays unique at every subsequent iterate. -/
theorem clock_zero_flip {Class : Type} (score : Nat → Class → Q) (winner : Class)
    (d : Nat → Q) (q : Q) (hq : NN q) (lt1 : q < 1)
    (hd : ∀ t, NN (d t)) (contract : ∀ t, d (t+1) ≤ q*d t)
    (loss : ∀ j, j ≠ winner → ∀ t,
      score t winner-score t j ≤ score (t+1) winner-score (t+1) j + d (t+1))
    (gate : ∀ j, j ≠ winner → q*d 0 < (score 0 winner-score 0 j)*(1-q))
    (t : Nat) (j : Class) (hj : j ≠ winner) : score t j < score t winner := by
  have b := clock_budget (fun i => score i winner-score i j) d q lt1
    (loss j hj) contract (gate j hj) t
  exact pos_of_mul (pos_zero (le_lt (ge_zero (nn_mul hq (hd t))) b)) (of_pos lt1)

/-- A discrete autonomous update with strict energy descent away from
a fixed point cannot return to its initial state after a genuine move. -/
theorem no_cycle {State : Type} (f : State → State) (energy : State → Q)
    (descent : ∀ x, f x = x ∨ energy (f x) < energy x)
    (orbit : Nat → State) (step : ∀ t, orbit (t+1) = f (orbit t))
    (period : Nat) (closed : orbit (period+1) = orbit 0) :
    ∀ t, orbit t = orbit 0 := by
  have first : f (orbit 0) = orbit 0 := by
    cases descent (orbit 0) with
    | inl h => exact h
    | inr h =>
      have chain : ∀ t, energy (orbit (t+1)) < energy (orbit 0) := by
        intro t
        induction t with
        | zero => rw [step]; exact h
        | succ i ih =>
          rw [step]
          cases descent (orbit (i+1)) with
          | inl e => rw [e]; exact ih
          | inr b => exact le_lt (of_pos b) ih
      have bad := chain period
      rw [closed] at bad
      exact False.elim (not_lt (nn_refl _) bad)
  intro t
  induction t with
  | zero => rfl
  | succ i ih => rw [step, ih, first]

namespace IR

/-- An affine form is a syntax tree with shared generator names.
All occurrences of one name use the same error, across every row. -/
inductive Form where
  | point (a : Q)
  | gen (i : Nat)
  | add (a b : Form)
  | scale (w : Q) (a : Form)

def eval (e : Nat → Q) : Form → Q
  | .point a => a
  | .gen i => e i
  | .add a b => eval e a + eval e b
  | .scale w a => w * eval e a

structure Box where
  lo : Q
  hi : Q

def Inside (b : Box) (x : Q) := b.lo ≤ x ∧ x ≤ b.hi

def Box.add (a b : Box) : Box := ⟨a.lo + b.lo, a.hi + b.hi⟩

def Box.scale (w : Q) (a : Box) : Box :=
  if w.n ≤ w.p then ⟨w*a.lo, w*a.hi⟩ else ⟨w*a.hi, w*a.lo⟩

def interval (b : Nat → Box) : Form → Box
  | .point a => ⟨a, a⟩
  | .gen i => b i
  | .add a c => (interval b a).add (interval b c)
  | .scale w a => (interval b a).scale w

theorem scale_negative {w x y : Q} (hw : NN (-w)) (h : x ≤ y) : w*y ≤ w*x :=
  nn_move (nn_mul (y := y-x) hw h) (by polyQ)

theorem scale_sound {a : Box} {x : Q} (w : Q) (h : Inside a x) :
    Inside (a.scale w) (w*x) := by
  unfold Box.scale
  split
  · next hw => exact ⟨mono_mul h.1 hw, mono_mul h.2 hw⟩
  · next hw =>
    have k : NN (-w) := Nat.le_of_lt (Nat.lt_of_not_ge hw)
    exact ⟨scale_negative k h.2, scale_negative k h.1⟩

theorem interval_sound {e : Nat → Q} {b : Nat → Box} (env : ∀ i, Inside (b i) (e i))
    (z : Form) : Inside (interval b z) (eval e z) := by
  induction z with
  | point a => exact ⟨nn_refl a, nn_refl a⟩
  | gen i => exact env i
  | add a c ih ik => exact ⟨le_add ih.1 ik.1, le_add ih.2 ik.2⟩
  | scale w a ih => exact scale_sound w ih

/-- A program is one scalar output, with one shared environment for
all rows. A quantiser supplies a certified bound for its named error. -/
inductive Op where
  | input (i : Nat)
  | bias (a : Q)
  | add (a b : Op)
  | mul (w : Q) (a : Op)
  | quant (i : Nat) (a : Op)

def run (e : Nat → Q) : Op → Q
  | .input i => e i
  | .bias a => a
  | .add a b => run e a + run e b
  | .mul w a => w * run e a
  | .quant i a => run e a + e i

def abstractOp : Op → Form
  | .input i => .gen i
  | .bias a => .point a
  | .add a b => .add (abstractOp a) (abstractOp b)
  | .mul w a => .scale w (abstractOp a)
  | .quant i a => .add (abstractOp a) (.gen i)

theorem affine_exact (e : Nat → Q) (p : Op) :
    run e p = eval e (abstractOp p) := by
  induction p with
  | input i => rfl
  | bias a => rfl
  | add a b ih ik => exact congr (congrArg (· + ·) ih) ik
  | mul w a ih => exact congrArg (w * ·) ih
  | quant i a ih => exact congrArg (· + e i) ih

/-- One noise assignment witnesses joint membership of every output
in the same zonotope. Each projection is inside its interval as well. -/
theorem zonotope_sound {Row : Type} (p : Row → Op) (e : Nat → Q) (b : Nat → Box)
    (env : ∀ i, Inside (b i) (e i)) :
    ∃ η : Nat → Q, (∀ i, Inside (b i) (η i)) ∧
      ∀ j, run e (p j) = eval η (abstractOp (p j)) ∧
        Inside (interval b (abstractOp (p j))) (run e (p j)) := by
  refine ⟨e, env, fun j => ⟨affine_exact e _, ?_⟩⟩
  rw [affine_exact]
  exact interval_sound env _

/- Coefficients with a common generator index may be collected before
bounding a row. Independent interval arithmetic alone loses this
cancellation. Rational representations need not have equal denominators. -/
def Agree (x y : Q) := x ≤ y ∧ y ≤ x
infix:50 " ≈ᵣ " => Agree

variable {x y z u v : Q}

theorem agree_refl (x : Q) : x ≈ᵣ x := ⟨nn_refl _, nn_refl _⟩

theorem agree_of_same (h : x ≃ᵣ y) : x ≈ᵣ y := by
  change x.p*y.d + y.n*x.d = x.n*y.d + y.p*x.d at h
  constructor
  · change y.n*x.d + x.p*y.d ≤ y.p*x.d + x.n*y.d
    rw [Nat.add_comm, Nat.add_comm (y.p*x.d)]
    exact Nat.le_of_eq h
  · exact Nat.le_of_eq h.symm

theorem Agree.join (h : x ≈ᵣ y) (k : y ≈ᵣ z) : x ≈ᵣ z :=
  ⟨le_le h.1 k.1, le_le k.2 h.2⟩

theorem Agree.add (h : x ≈ᵣ y) (k : u ≈ᵣ v) : x+u ≈ᵣ y+v :=
  ⟨le_add h.1 k.1, le_add h.2 k.2⟩

theorem Agree.mul (w : Q) (h : x ≈ᵣ y) : w*x ≈ᵣ w*y := by
  cases opposite w with
  | inl hw => exact ⟨mono_mul h.1 hw, mono_mul h.2 hw⟩
  | inr hw => exact ⟨scale_negative hw h.2, scale_negative hw h.1⟩

structure Dense where
  center : Q
  coeff : Nat → Q

def Dense.point (a : Q) : Dense := ⟨a, fun _ => 0⟩
def Dense.add (f g : Dense) : Dense := ⟨f.center+g.center, fun i => f.coeff i+g.coeff i⟩
def Dense.scale (w : Q) (f : Dense) : Dense := ⟨w*f.center, fun i => w*f.coeff i⟩

def value (f : Dense) (e : Nat → Q) : Nat → Q
  | 0 => f.center
  | n+1 => value f e n + f.coeff n * e n

def hull (f : Dense) (b : Nat → Box) : Nat → Box
  | 0 => ⟨f.center, f.center⟩
  | n+1 => (hull f b n).add ((b n).scale (f.coeff n))

theorem dense_hull (f : Dense) {b : Nat → Box} {e : Nat → Q}
    (env : ∀ i, Inside (b i) (e i)) (n : Nat) : Inside (hull f b n) (value f e n) := by
  induction n with
  | zero => exact ⟨nn_refl _, nn_refl _⟩
  | succ k ih =>
    have h := scale_sound (f.coeff k) (env k)
    exact ⟨le_add ih.1 h.1, le_add ih.2 h.2⟩

theorem plus_zero_mul (x y : Q) : x + 0*y ≈ᵣ x := agree_of_same (by polyQ)

theorem rearrange (a b c d : Q) : a+b+(c+d) ≈ᵣ a+c+(b+d) :=
  agree_of_same (by polyQ)

theorem distribute (a b c : Q) : a*b + a*c ≈ᵣ a*(b+c) :=
  agree_of_same (by polyQ)

theorem distribute_right (a b c : Q) : (a+b)*c ≈ᵣ a*c+b*c :=
  agree_of_same (by polyQ)

theorem value_point (a : Q) (e : Nat → Q) (n : Nat) :
    value (.point a) e n ≈ᵣ a := by
  induction n with
  | zero => exact agree_refl a
  | succ k ih => exact (plus_zero_mul _ (e k)).join ih

theorem value_add (f g : Dense) (e : Nat → Q) (n : Nat) :
    value (f.add g) e n ≈ᵣ value f e n + value g e n := by
  induction n with
  | zero => exact agree_refl (f.center + g.center)
  | succ k ih =>
    exact (ih.add (distribute_right (f.coeff k) (g.coeff k) (e k))).join
      (rearrange (value f e k) (value g e k) (f.coeff k * e k) (g.coeff k * e k))

theorem value_scale (w : Q) (f : Dense) (e : Nat → Q) (n : Nat) :
    value (.scale w f) e n ≈ᵣ w * value f e n := by
  induction n with
  | zero => exact agree_refl (w*f.center)
  | succ k ih =>
    have h : w*f.coeff k*e k ≈ᵣ w*(f.coeff k*e k) := by
      rw [times_assoc]
      exact agree_refl _
    exact (ih.add h).join (distribute w (value f e k) (f.coeff k*e k))

def collect (inputs : Nat → Dense) : Form → Dense
  | .point a => .point a
  | .gen i => inputs i
  | .add f g => (collect inputs f).add (collect inputs g)
  | .scale w f => .scale w (collect inputs f)

theorem collect_sound (inputs : Nat → Dense) (e : Nat → Q) (n : Nat) (f : Form) :
    value (collect inputs f) e n ≈ᵣ eval (fun i => value (inputs i) e n) f := by
  induction f with
  | point a => exact value_point a e n
  | gen i => exact agree_refl _
  | add f g ih ik =>
    exact (value_add (collect inputs f) (collect inputs g) e n).join (ih.add ik)
  | scale w f ih =>
    exact (value_scale w (collect inputs f) e n).join (ih.mul w)

/-- The tighter interval after merging equal generator names also
contains every concrete output. Inputs and additive errors can each be
any affine function of the same n bounded noise coordinates. -/
theorem collected_hull (p : Op) (inputs : Nat → Dense) (n : Nat)
    {b : Nat → Box} {e : Nat → Q} (env : ∀ i, Inside (b i) (e i)) :
    Inside (hull (collect inputs (abstractOp p)) b n)
      (run (fun i => value (inputs i) e n) p) := by
  rw [affine_exact]
  have eq := collect_sound inputs e n (abstractOp p)
  have ih := dense_hull (collect inputs (abstractOp p)) env n
  exact ⟨le_le ih.1 eq.1, le_le eq.2 ih.2⟩

theorem neg_left (x y : Q) : (-x)*y = -(x*y) := by
  apply q_ext
  · exact Nat.add_comm _ _
  · exact Nat.add_comm _ _
  · rfl

theorem gain_positive {r m : Q} (hr : NN r) (hx : Inside ⟨-r, r⟩ x)
    (hy : NN y) (bound : y ≤ m) : Inside ⟨-(r*m), r*m⟩ (x*y) := by
  have low := neg_mono (mono_mul bound hr)
  rw [← neg_left r y] at low
  exact ⟨le_le low (mul_mono hx.1 hy), le_le (mul_mono hx.2 hy) (mono_mul bound hr)⟩

/-- For a lookup group with gain uncertainty x and dot product y,
a new error coordinate of radius r*m encloses the product. -/
theorem uncertain_gain {r m : Q} (hr : NN r) (hx : Inside ⟨-r, r⟩ x)
    (hy : Inside ⟨-m, m⟩ y) : Inside ⟨-(r*m), r*m⟩ (x*y) := by
  cases opposite y with
  | inl h => exact gain_positive hr hx h hy.2
  | inr h =>
    have b : -y ≤ m := neg_mono hy.1
    have neg := gain_positive hr hx h b
    rw [times_swap x (-y), neg_left, times_swap y] at neg
    exact ⟨neg_mono neg.2, neg_mono neg.1⟩

end IR

namespace AntiFlip

variable {a c s t : Q}

theorem opposite_le (h : ¬ s < t) : t ≤ s := by
  change ¬ t.n*s.d+s.p*t.d < t.p*s.d+s.n*t.d at h
  change s.n*t.d+t.p*s.d ≤ s.p*t.d+t.n*s.d
  rw [Nat.add_comm, Nat.add_comm (s.p*t.d)]
  exact Nat.le_of_not_lt h

theorem cancel_strict (h : a*s < a*t) (ha : NN a) : s < t := by
  apply Nat.lt_of_not_ge
  intro k
  exact not_lt (mono_mul (opposite_le (s := s) (t := t) (Nat.not_lt_of_ge k)) ha) h

theorem cancel_weak (h : s*a ≤ t*a) (ha : Pos a) : s ≤ t := by
  apply Nat.le_of_not_lt
  intro k
  have bad : t < s := by
    change s.n*t.d+t.p*s.d < s.p*t.d+t.n*s.d
    rw [Nat.add_comm, Nat.add_comm (s.p*t.d)]
    exact k
  have strict : t*a < s*a := pos_move (pos_mul (x := s-t) bad ha) (by polyQ)
  exact not_lt h strict

theorem square (h : s*s < t*t) (ht : Pos t) : s < t := by
  apply Nat.lt_of_not_ge
  intro k
  have hts : t ≤ s := opposite_le (Nat.not_lt_of_ge k)
  have hs : NN s := nn_move (nn_add (y := s-t) (of_pos ht) hts) (by polyQ)
  exact not_lt (le_le (mul_mono hts (of_pos ht)) (mono_mul hts hs)) h

/-- Positive semidefiniteness of the two-vector Gram matrix,
tested on all rational coefficients. -/
def Gram (a b c : Q) : Prop :=
  ∀ s t : Q, b*s*t + b*s*t ≤ a*(s*s) + c*(t*t)

theorem gram_det {b : Q} (ha : Pos a) (g : Gram a b c) : b*b ≤ a*c := by
  have h := g b a
  apply cancel_weak (a := a) _ ha
  rw [times_swap a (b*b), ← times_assoc c a a, times_swap c a] at h
  exact cancel_plus h

/-- Generalised Rayleigh bounds on the original and perturbed
quadratic forms, expressed without computing any eigenvector. -/
def Relative {V : Type} (base perturbed : V → Q) (ρ : Q) : Prop :=
  ∀ v, (1-ρ)*base v ≤ perturbed v ∧ perturbed v ≤ (1+ρ)*base v

theorem commute_energy (a b c : Q) :
    a*(b*c) ≤ b*(a*c) := by
  rw [← times_assoc, times_swap a b, times_assoc]
  exact nn_refl _

/-- With loss equal to the drop of the winning score gap, dual the
squared dual feature norm and error the row perturbation, the new gap
remains strictly positive. Only the lower Rayleigh bound is needed. -/
theorem anti_flip {V : Type} (base perturbed : V → Q) (ρ : Q) (error : V)
    (relative : Relative base perturbed ρ) (small : ρ < 1)
    (dual loss margin : Q) (hd : NN dual) (hm : Pos margin)
    (gram : loss*loss ≤ dual*base error)
    (gate : dual*perturbed error < (1-ρ)*(margin*margin)) :
    Pos (margin-loss) := by
  have h := mono_mul (relative error).1 hd
  have w := commute_energy (1-ρ) dual (base error)
  have v := mono_mul gram (of_pos small)
  exact square (cancel_strict (le_lt (le_le v (le_le w h)) gate) (of_pos small)) hm

theorem anti_flip_from_gram {V : Type} (base perturbed : V → Q) (ρ : Q) (error : V)
    (relative : Relative base perturbed ρ) (small : ρ < 1)
    (dual loss margin : Q) (hd : Pos dual) (hm : Pos margin)
    (gram : Gram dual loss (base error))
    (gate : dual*perturbed error < (1-ρ)*(margin*margin)) :
    Pos (margin-loss) :=
  anti_flip base perturbed ρ error relative small dual loss margin
    (of_pos hd) hm (gram_det hd gram) gate

/-- Each row is an equally likely feature x. The full margin is
(5+2x) - (2+2x). Rounding the first row to (5,0) changes it by -2x. -/
def scoreError (x : Int) : Int := -2*x

def localData (xs : List Int) : Nat × Int × Int × Int :=
  (xs.length, (xs.map scoreError).sum,
   (xs.map fun x => scoreError x * scoreError x).sum,
   (xs.map fun x => scoreError x * scoreError x * scoreError x).sum)

def sampleA : List Int := [-1, 1, -1, 1, -1, 1, -1, 1]
def sampleB : List Int := [-2, 2, 0, 0, 0, 0, 0, 0]

def flips (xs : List Int) : Nat :=
  (xs.filter fun x => decide (3 + scoreError x ≤ 0)).length

theorem local_collision :
    localData sampleA = (8, 0, 32, 0) ∧ localData sampleA = localData sampleB ∧
    flips sampleA = 0 ∧ flips sampleB = 1 :=
  ⟨rfl, rfl, rfl, rfl⟩

/-- Even supplying the count and all three raw moment sums cannot
decide safety for every sample. Equal sums and equal count imply equal
first three cumulants. A detector may still abstain. -/
theorem no_local_detector :
    ¬ ∃ detector : Nat × Int × Int × Int → Prop,
      ∀ xs, detector (localData xs) ↔ flips xs = 0 := by
  rintro ⟨detector, correct⟩
  obtain ⟨_, same, safe, fails⟩ := local_collision
  have ok := (correct sampleA).mpr safe
  rw [same] at ok
  have impossible := (correct sampleB).mp ok
  rw [fails] at impossible
  exact Nat.noConfusion impossible

/-- Every accepted width retains the same strict winner. Width may
also range over an interval of rational scales. -/
theorem ladder {Width Class V : Type} (score : Width → Class → Q) (winner : Class)
    (margin : Class → Q) (base perturbed : V → Q) (ρ dual : Q)
    (err : Width → Class → V) (relative : Relative base perturbed ρ)
    (small : ρ < 1) (hd : Pos dual)
    (safe : ∀ w j, j ≠ winner →
      Pos (margin j) ∧
      Gram dual (margin j-(score w winner-score w j)) (base (err w j)) ∧
      dual*perturbed (err w j) < (1-ρ)*(margin j * margin j))
    (w : Width) (j : Class) (hj : j ≠ winner) : score w j < score w winner := by
  obtain ⟨hm, hg, gate⟩ := safe w j hj
  have result := anti_flip_from_gram base perturbed ρ (err w j) relative small
    dual _ (margin j) hd hm hg gate
  exact pos_move result (by polyQ)

end AntiFlip

/-- For a fixed rival, take the maximum absolute contrast change over
tokens as d. At a maximising token, the Gram entries are the variance
of the centred contrast, its pairing with the signed increment, and
squared Fisher speed. The strict test uses no square root. -/
theorem clock_fisher (m d : Nat → Q) (q variance speedSq : Q)
    (hq : NN q) (lt1 : q < 1) (hd : ∀ t, NN (d t)) (lead : Pos (m 0))
    (step : ∀ t, m t ≤ m (t+1) + d (t+1))
    (contract : ∀ t, d (t+1) ≤ q*d t)
    (hv : Pos variance) (gram : AntiFlip.Gram variance (d 0) speedSq)
    (gate : (q*q)*(speedSq*variance) < (m 0*(1-q))*(m 0*(1-q))) (t : Nat) :
    Pos (m t) := by
  have cauchy := AntiFlip.gram_det hv gram
  rw [times_swap variance] at cauchy
  have sq := le_lt (mono_mul cauchy (nn_mul hq hq)) gate
  have reorder : q*d 0*(q*d 0) = (q*q)*(d 0*d 0) := by
    rw [times_assoc, ← times_assoc (d 0), times_swap (d 0) q, times_assoc q q, times_assoc q (d 0)]
  rw [← reorder] at sq
  have first := AntiFlip.square sq (pos_mul lead lt1)
  have b := clock_budget m d q lt1 step contract first t
  exact pos_of_mul (pos_zero (le_lt (ge_zero (nn_mul hq (hd t))) b)) (of_pos lt1)

end DecisionBounds

/- Report every proved declaration, including the arithmetic helpers. -/
#print axioms DecisionBounds.Q.assoc
#print axioms DecisionBounds.Q.lcomm
#print axioms DecisionBounds.Q.distr
#print axioms DecisionBounds.Q.found
#print axioms DecisionBounds.Q.skipOne
#print axioms DecisionBounds.Q.takeOne
#print axioms DecisionBounds.Q.pad
#print axioms DecisionBounds.Q.diff
#print axioms DecisionBounds.Q.addP
#print axioms DecisionBounds.Q.addN
#print axioms DecisionBounds.Q.addD
#print axioms DecisionBounds.Q.mulP
#print axioms DecisionBounds.Q.mulN
#print axioms DecisionBounds.Q.mulD
#print axioms DecisionBounds.Q.oppP
#print axioms DecisionBounds.Q.oppN
#print axioms DecisionBounds.Q.oppD
#print axioms DecisionBounds.Q.oneP
#print axioms DecisionBounds.Q.oneN
#print axioms DecisionBounds.Q.oneD
#print axioms DecisionBounds.Q.zeroP
#print axioms DecisionBounds.Q.zeroN
#print axioms DecisionBounds.Q.zeroD
#print axioms DecisionBounds.Q.nn_move
#print axioms DecisionBounds.Q.pos_move
#print axioms DecisionBounds.Q.nn_add
#print axioms DecisionBounds.Q.pos_add
#print axioms DecisionBounds.Q.gap
#print axioms DecisionBounds.Q.nn_mul
#print axioms DecisionBounds.Q.pos_mul
#print axioms DecisionBounds.Q.nn_refl
#print axioms DecisionBounds.Q.of_pos
#print axioms DecisionBounds.Q.lt_le
#print axioms DecisionBounds.Q.le_le
#print axioms DecisionBounds.Q.le_lt
#print axioms DecisionBounds.Q.le_add
#print axioms DecisionBounds.Q.not_lt
#print axioms DecisionBounds.Q.opposite
#print axioms DecisionBounds.Q.pos_of_mul
#print axioms DecisionBounds.Q.ge_zero
#print axioms DecisionBounds.Q.mul_mono
#print axioms DecisionBounds.Q.mono_mul
#print axioms DecisionBounds.Q.neg_mono
#print axioms DecisionBounds.Q.shift
#print axioms DecisionBounds.Q.pos_zero
#print axioms DecisionBounds.Q.q_ext
#print axioms DecisionBounds.Q.times_swap
#print axioms DecisionBounds.Q.times_assoc
#print axioms DecisionBounds.Q.cancel_plus
#print axioms DecisionBounds.clock_budget
#print axioms DecisionBounds.clock_zero_flip
#print axioms DecisionBounds.no_cycle
#print axioms DecisionBounds.IR.scale_negative
#print axioms DecisionBounds.IR.scale_sound
#print axioms DecisionBounds.IR.interval_sound
#print axioms DecisionBounds.IR.affine_exact
#print axioms DecisionBounds.IR.zonotope_sound
#print axioms DecisionBounds.IR.agree_refl
#print axioms DecisionBounds.IR.agree_of_same
#print axioms DecisionBounds.IR.Agree.join
#print axioms DecisionBounds.IR.Agree.add
#print axioms DecisionBounds.IR.Agree.mul
#print axioms DecisionBounds.IR.dense_hull
#print axioms DecisionBounds.IR.plus_zero_mul
#print axioms DecisionBounds.IR.rearrange
#print axioms DecisionBounds.IR.distribute
#print axioms DecisionBounds.IR.distribute_right
#print axioms DecisionBounds.IR.value_point
#print axioms DecisionBounds.IR.value_add
#print axioms DecisionBounds.IR.value_scale
#print axioms DecisionBounds.IR.collect_sound
#print axioms DecisionBounds.IR.collected_hull
#print axioms DecisionBounds.IR.neg_left
#print axioms DecisionBounds.IR.gain_positive
#print axioms DecisionBounds.IR.uncertain_gain
#print axioms DecisionBounds.AntiFlip.opposite_le
#print axioms DecisionBounds.AntiFlip.cancel_strict
#print axioms DecisionBounds.AntiFlip.cancel_weak
#print axioms DecisionBounds.AntiFlip.square
#print axioms DecisionBounds.AntiFlip.gram_det
#print axioms DecisionBounds.AntiFlip.commute_energy
#print axioms DecisionBounds.AntiFlip.anti_flip
#print axioms DecisionBounds.AntiFlip.anti_flip_from_gram
#print axioms DecisionBounds.AntiFlip.local_collision
#print axioms DecisionBounds.AntiFlip.no_local_detector
#print axioms DecisionBounds.AntiFlip.ladder
#print axioms DecisionBounds.clock_fisher
