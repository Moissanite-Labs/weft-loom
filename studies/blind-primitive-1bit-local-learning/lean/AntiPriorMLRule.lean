import Init

/-!
Binary activations, full master storage. One master unit is 2^(-24).
The confirmed learning rate is 1/2, with layer scale 1/4.
A true bit denotes +1. A zero field ties upward.
-/
namespace AntiPrior

abbrev C : Int := 16777216
abbrev dh : Int := 1048576
abbrev dv : Int := 2097152

def spin (b : Bool) : Int := if b then 1 else -1
def bit (w : Int) : Bool := decide (0 ≤ w)
def prod (a b : Bool) : Bool := if a then b else !b
def box (c w : Int) : Int := if w < -c then -c else if c < w then c else w
def valid (w : Int) : Prop := -C ≤ w ∧ w ≤ C
def facing (p : Bool) (w : Int) : Int := if p then w else -w
def gap (p : Bool) (w : Int) : Int := C - facing p w
def move (p : Bool) (d w : Int) : Int := box C (w + d * spin p)

-- Exact clipped gate in quarter units. Multiply by eta*s/4 = 1/32.
def hiddenDelta (b t o x : Bool) : Int :=
  524288 * box 4 (spin b * (spin t - spin o) * spin x)
def readDelta (t o h : Bool) : Int :=
  524288 * box 4 (4 * (spin t - spin o) * spin h)

theorem quiet (b t x h : Bool) :
    hiddenDelta b t t x = 0 ∧ readDelta t t h = 0 := by
  simp [hiddenDelta, readDelta, box]

theorem hidden_mistake (b t x : Bool) :
    hiddenDelta b t (!t) x = dh * spin (prod (prod b t) x) := by
  cases b <;> cases t <;> cases x <;> decide

theorem read_mistake (t h : Bool) :
    readDelta t (!t) h = dv * spin (prod t h) := by
  cases t <;> cases h <;> decide

theorem move_valid (p : Bool) (d w : Int) : valid (move p d w) := by
  unfold move box
  split
  · unfold valid; decide
  split
  · unfold valid; decide
  exact ⟨Int.le_of_not_gt (by assumption), Int.le_of_not_gt (by assumption)⟩

theorem facing_valid (p : Bool) {w : Int} (hw : valid w) : valid (facing p w) := by
  cases p
  · exact ⟨Int.neg_le_neg hw.2, Int.neg_le_iff.mpr hw.1⟩
  · exact hw

theorem facing_move (p : Bool) (d w : Int) (hd : 0 ≤ d) (hw : valid w) :
    facing p (move p d w) = min C (facing p w + d) := by
  cases p
  · have le := Int.le_trans (Int.sub_le_self w hd) hw.2
    simp only [facing, move, spin, box, Bool.false_eq_true, ↓reduceIte, Int.mul_neg_one]
    change w + -d ≤ C at le
    rw [ite_eq_right (Int.not_lt_of_ge le)]
    split
    next h =>
      have h' := Int.neg_lt_neg h
      rw [Int.neg_neg, Int.neg_add, Int.neg_neg] at h'
      rw [Int.neg_neg, Int.min_eq_left (Int.le_of_lt h')]
    next h =>
      have h' := Int.neg_le_neg (Int.le_of_not_gt h)
      rw [Int.neg_add, Int.neg_neg, Int.neg_neg] at h'
      rw [Int.neg_add, Int.neg_neg, Int.min_eq_right h']
  · have le := Int.le_trans hw.1 (Int.le_add_of_nonneg_right hd)
    simp only [facing, move, spin, box, ↓reduceIte, Int.mul_one]
    rw [ite_eq_right (Int.not_lt_of_ge le)]
    split
    next h => exact (Int.min_eq_left (Int.le_of_lt h)).symm
    next h => exact (Int.min_eq_right (Int.le_of_not_gt h)).symm

theorem gap_step (p : Bool) (d w : Int) (hd : 0 ≤ d) (hw : valid w) :
    gap p (move p d w) = max 0 (gap p w - d) := by
  unfold gap
  rw [facing_move p d w hd hw, Int.sub_sub]
  generalize facing p w + d = z
  rw [Int.sub_eq_add_neg, ← Int.neg_max_neg, ← Int.max_add_left, Int.add_right_neg]
  rfl

theorem move_fixed (p : Bool) (d w : Int) (hd : 0 < d) (hw : valid w) :
    move p d w = w ↔ w = C * spin p := by
  constructor
  · intro h
    have u := facing_move p d w (Int.le_of_lt hd) hw
    rw [h, Int.min_def] at u
    split at u
    · cases p
      · simp only [spin, Bool.false_eq_true, ↓reduceIte, Int.mul_neg_one]
        exact Int.eq_neg_of_eq_neg (show C = -w from u.symm)
      · simpa [spin] using (show w = C from u)
    · have bad := Int.add_left_cancel ((Int.add_zero _).trans u)
      exact False.elim ((Int.ne_of_lt hd) bad)
  · intro e
    rw [e]
    cases p
    · have neg := Int.neg_neg_of_pos hd
      have h := Int.add_lt_add_left neg (-C)
      rw [Int.add_zero] at h
      simp only [move, spin, Bool.false_eq_true, ↓reduceIte, Int.mul_neg_one, box, h]
    · have h := Int.add_lt_add_left hd C
      rw [Int.add_zero] at h
      have h' := Int.not_lt_of_ge (Int.le_trans (show -C ≤ C by decide) (Int.le_of_lt h))
      simp only [move, spin, ↓reduceIte, Int.mul_one, box, h, h']

theorem bit_box (w : Int) : bit (box C w) = bit w := by
  unfold box
  split
  next h =>
    have n := Int.lt_trans h (show -C < 0 by decide)
    simp [bit, Int.not_le.mpr n, C]
  split
  next h =>
    have n := Int.le_of_lt (Int.lt_trans (show 0 < C by decide) h)
    simp [bit, n, C]
  rfl

-- Sharp asymmetric boundary, including the upward tie at zero.
theorem projection_iff (z : Int) :
    (∀ p : Bool, bit (box C (C * spin p + z)) = p) ↔ -C ≤ z ∧ z < C := by
  have hi : bit (C * spin false + z) = false ↔ z < C := by
    simp only [spin, Bool.false_eq_true, ↓reduceIte, Int.mul_neg_one, bit,
               decide_eq_false_iff_not, Int.not_le]
    rw [← Int.add_lt_add_iff_left (-C) (b := z) (c := C), Int.add_left_neg]
  have lo : bit (C * spin true + z) = true ↔ -C ≤ z := by
    simp only [spin, ↓reduceIte, Int.mul_one, bit, decide_eq_true_eq]
    rw [← Int.add_le_add_iff_left C (b := -C) (c := z), Int.add_right_neg]
  simp only [bit_box]
  exact ⟨fun h => ⟨lo.mp (h true), hi.mp (h false)⟩,
         fun h p => by cases p; exact hi.mpr h.2; exact lo.mpr h.1⟩

theorem direct_frozen (p b t o x h : Bool) :
    bit (box C (C * spin p + hiddenDelta b t o x)) = p ∧
    bit (box C (C * spin p + readDelta t o h)) = p := by
  constructor
  · apply (projection_iff _).mpr _ p
    cases b <;> cases t <;> cases o <;> cases x <;> decide
  · apply (projection_iff _).mpr _ p
    cases t <;> cases o <;> cases h <;> decide

theorem eventual_bit (p : Bool) (d : Int) (hd : 0 ≤ d) (w : Nat → Int)
    (hw : valid (w 0)) (step : ∀ i, w (i+1) = move p d (w i))
    (n : Nat) (enough : C < (n : Int) * d) : bit (w n) = p := by
  have bound : ∀ i : Nat, valid (w i) ∧
      min C (-C + (i : Int)*d) ≤ facing p (w i) := by
    intro i
    induction i with
    | zero =>
      refine ⟨hw, ?_⟩
      simp only [Int.natCast_zero, Int.zero_mul, Int.add_zero]
      exact Int.le_trans (Int.min_le_right ..) (facing_valid p hw).1
    | succ i ih =>
      rw [step i]
      refine ⟨move_valid .., ?_⟩
      rw [facing_move p d _ hd ih.1, Int.natCast_succ, Int.add_mul, Int.one_mul,
          ← Int.add_assoc]
      refine Int.le_min.mpr ⟨Int.min_le_left .., ?_⟩
      apply Int.le_trans _ (Int.add_le_add_right ih.2 d)
      rw [← Int.min_add_right]
      exact Int.le_min.mpr ⟨Int.le_trans (Int.min_le_left ..) (Int.le_add_of_nonneg_right hd),
                            Int.min_le_right ..⟩
  have pos := Int.add_lt_add_left enough (-C)
  rw [Int.add_left_neg] at pos
  have h : 0 < facing p (w n) := by
    apply Int.lt_of_lt_of_le _ (bound n).2
    rw [Int.min_def]
    split
    · decide
    · exact pos
  cases p
  · exact decide_eq_false (Int.not_le.mpr (Int.zero_lt_neg_iff.mp h))
  · exact decide_eq_true (Int.le_of_lt h)


-- A nonempty vote is a distinguished first term plus a list of remaining votes.
def tally {α : Type} (f : α → Bool) : List α → Int
  | [] => 0
  | j :: js => spin (f j) + tally f js

theorem unanimity {α : Type} (p : Bool) (f : α → Bool) (l : List α)
    (h : ∀ i, f i = p) : bit (spin p + tally f l) = p := by
  cases p
  · have nonpos : tally f l ≤ 0 := by
      induction l with
      | nil => exact Int.le_refl _
      | cons i l ih =>
        rw [tally, h]
        exact Int.le_trans (Int.add_le_add_left ih _) (by decide)
    exact decide_eq_false (Int.not_le.mpr
      (Int.lt_of_le_of_lt (Int.add_le_add_left nonpos _) (by decide)))
  · have nonneg : 0 ≤ tally f l := by
      induction l with
      | nil => exact Int.le_refl _
      | cons i l ih =>
        rw [tally, h]
        exact Int.le_trans (by decide) (Int.add_le_add_left ih _)
    exact decide_eq_true (Int.le_trans (by decide) (Int.add_le_add_left nonneg _))

abbrev I := Fin 10
abbrev J := Fin 12
structure State where
  w : J → I → Int
  v : J → Int
  bias : Int

def bounded (a : State) : Prop :=
  (∀ j i, valid (a.w j i)) ∧ (∀ j, valid (a.v j)) ∧ valid a.bias

def hidden (x : I → Bool) (a : State) (j : J) : Bool :=
  let f := fun i => prod (bit (a.w j i)) (x i)
  bit (spin (f 9) + tally f [0,1,2,3,4,5,6,7,8])

def predict (x : I → Bool) (a : State) : Bool :=
  let f := fun j => prod (bit (a.v j)) (hidden x a j)
  bit (spin (bit a.bias) + tally f [0,1,2,3,4,5,6,7,8,9,10,11])

-- Hypothetical path conditional on a mistake every time.
def push (x : I → Bool) (b : J → Bool) (t : Bool) (a : State) : State :=
  ⟨fun j i => move (prod (prod (b j) t) (x i)) dh (a.w j i),
   fun j => move (prod t (hidden x a j)) dv (a.v j), move t dv a.bias⟩

def update (x : I → Bool) (b : J → Bool) (t : Bool) (a : State) : State :=
  if predict x a = t then a else push x b t a

def orbit (f : State → State) (a : State) : Nat → State
  | 0 => a
  | n+1 => f (orbit f a n)

theorem push_valid (x b t a) : bounded (push x b t a) :=
  ⟨fun _ _ => move_valid .., fun _ => move_valid .., move_valid ..⟩

theorem cancel_sign (p q : Bool) : prod (prod p q) q = p := by
  cases p <;> cases q <;> rfl

variable (x : I → Bool) (b : J → Bool) (t : Bool) (a : State)

theorem hidden_aligned (ha : bounded a) (k : Nat) (j : J) :
    hidden x (orbit (push x b t) a (17+k)) j = prod (b j) t := by
  let s := orbit (push x b t) a
  let f := fun i => prod (bit ((s (17+k)).w j i)) (x i)
  have all : ∀ i, f i = prod (b j) t := by
    intro i
    have hk : C < ((17+k : Nat) : Int) * dh := by
      have h := Int.mul_le_mul_of_nonneg_right
        (Int.ofNat_le.mpr (Nat.le_add_right 17 k)) (show 0 ≤ dh by decide)
      exact Int.lt_of_lt_of_le (by decide) h
    have z := eventual_bit (prod (prod (b j) t) (x i)) dh (by decide)
      (fun n => (s n).w j i) (ha.1 j i) (fun n => rfl) (17+k) hk
    change prod (bit ((s (17+k)).w j i)) (x i) = _
    rw [z, cancel_sign]
  change bit (spin (f 9) + tally f _) = _
  rw [all 9]
  exact unanimity _ f _ all

set_option maxRecDepth 4096 in
theorem forced_correct (ha : bounded a) :
    predict x (orbit (push x b t) a 26) = t := by
  let s := orbit (push x b t) a
  let f := fun j => prod (bit ((s 26).v j)) (hidden x (s 26) j)
  have bias : bit (s 26).bias = t :=
    eventual_bit t dv (by decide) (fun n => (s n).bias) ha.2.2 (fun n => rfl) 26 (by decide)
  have all : ∀ j, f j = t := by
    intro j
    have tailStep : ∀ n : Nat, (s (17+(n+1))).v j =
        move (prod t (prod (b j) t)) dv ((s (17+n)).v j) := by
      intro n
      change move (prod t (hidden x (s (17+n)) j)) dv ((s (17+n)).v j) = _
      rw [show hidden x (s (17+n)) j = _ from hidden_aligned x b t a ha n j]
    have start : valid ((s 17).v j) := (push_valid x b t (s 16)).2.1 j
    have z : bit ((s 26).v j) = prod t (prod (b j) t) :=
      eventual_bit _ dv (by decide) (fun n => (s (17+n)).v j) start tailStep 9 (by decide)
    have u : hidden x (s 26) j = prod (b j) t := hidden_aligned x b t a ha 9 j
    change prod (bit ((s 26).v j)) (hidden x (s 26) j) = _
    rw [z, u, cancel_sign]
  change bit (spin (bit (s 26).bias) + tally f _) = _
  rw [bias]
  exact unanimity _ f _ all

theorem correct_fixed (h : predict x a = t) : update x b t a = a := by
  exact ite_eq_left h

theorem path_until_hit (n : Nat) (miss : predict x (orbit (update x b t) a n) ≠ t) :
    orbit (update x b t) a n = orbit (push x b t) a n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [orbit] at miss ⊢
    by_cases h : predict x (orbit (update x b t) a n) = t
    · rw [correct_fixed x b t _ h] at miss
      exact False.elim (miss h)
    · rw [update, ite_eq_right h, ih h, orbit]

theorem convergence (ha : bounded a) :
    let z := orbit (update x b t) a 26
    predict x z = t ∧ update x b t z = z := by
  have h : predict x (orbit (update x b t) a 26) = t := by
    by_cases e : predict x (orbit (update x b t) a 26) = t
    · exact e
    · rw [path_until_hit x b t a 26 e]
      exact forced_correct x b t a ha
  exact ⟨h, correct_fixed x b t _ h⟩

theorem fixed_iff_correct (ha : bounded a) :
    update x b t a = a ↔ predict x a = t := by
  constructor
  · intro he
    have eq : ∀ n, orbit (update x b t) a n = a := by
      intro n
      induction n with
      | zero => rfl
      | succ n ih => rw [orbit, ih, he]
    have h := (convergence x b t a ha).1
    rw [eq 26] at h
    exact h
  · exact correct_fixed x b t a

-- A collision at two inputs with only the first coordinate different.
-- The final incoming coordinate is the constant +1 bias feature.
def sample (p : Bool) (i : I) : Bool := if i.val = 0 then p else true
def weights (i : I) : Int :=
  if i.val = 9 then -4194304
  else if 1 ≤ i.val ∧ i.val ≤ 4 then 524288 else 4194304
def witness : State := ⟨fun _ => weights, fun _ => 4194304, 4194304⟩
def corrected : State := update (sample false) (fun _ => true) false witness

def field (p : Bool) : Int :=
  let f := fun i => prod (bit (weights i)) (sample p i)
  spin (f 9) + tally f [0,1,2,3,4,5,6,7,8]

theorem saturated_pair : field true = 8 ∧ field false = 6 := by decide

theorem blocked (readout : (J → Bool) → Bool) :
    ¬ (readout (hidden (sample true) witness) = true ∧
       readout (hidden (sample false) witness) = false) := by
  have same : hidden (sample true) witness = hidden (sample false) witness := by
    funext j
    change bit (field true) = bit (field false)
    decide
  rw [same]
  intro h
  exact Bool.noConfusion (h.1.symm.trans h.2)

set_option maxRecDepth 4096 in
theorem restored :
    predict (sample false) witness = true ∧
    predict (sample true) corrected = true ∧
    predict (sample false) corrected = false := by decide

-- k paired sign changes among common coordinates, each subtracting two.
theorem minimum_crossings (k : Int) :
    (bit (8 - 2*k) = true ∧ bit (6 - 2*k) = false) ↔ k = 4 := by
  constructor
  · intro h
    have lo := Int.lt_of_not_ge (of_decide_eq_false h.2)
    have hi := of_decide_eq_true h.1
    have hlo : 2*3 < 2*k := Int.lt_of_sub_neg lo
    have hhi : 2*k ≤ 2*4 := Int.le_of_sub_nonneg hi
    exact Int.le_antisymm (Int.le_of_mul_le_mul_left hhi (by decide))
      (Int.le_of_lt_add_one (Int.add_lt_add_right
        (Int.lt_of_mul_lt_mul_left hlo (by decide)) 1))
  · intro h
    rw [h]
    decide

end AntiPrior
