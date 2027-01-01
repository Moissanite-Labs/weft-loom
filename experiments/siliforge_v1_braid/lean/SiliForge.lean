import Init

/- All scores on a given head use a common offset and scale. A shift makes
   signed scores nonnegative without changing gaps. Rational factors and
   errors are compared by clearing denominators. -/
namespace SiliForge

theorem mulAssoc (x y z : Nat) : x * y * z = x * (y * z) := by
  induction z with
  | zero => rw [Nat.mul_zero, Nat.mul_zero, Nat.mul_zero]
  | succ z ih => rw [Nat.mul_succ, Nat.mul_succ, Nat.mul_add, ih]

theorem mulSwap (x y z : Nat) : x * (y * z) = y * (x * z) := by
  rw [← mulAssoc, Nat.mul_comm x y, mulAssoc]

theorem mulSpread (x y z : Nat) : (x + y) * z = x*z + y*z := by
  rw [Nat.mul_comm, Nat.mul_add, Nat.mul_comm z x, Nat.mul_comm z y]

/-- With contraction a/b, the geometric sum has denominator b^t. -/
def geom (a b : Nat) : Nat → Nat
  | 0 => 0
  | t+1 => a * geom a b t + b^(t+1)

/-- Cleared form of (1 - a/b) G(t) = 1 - (a/b)^t, G(t) = geom(t) / b^t. -/
theorem geometricIdentity (a b t : Nat) :
    a * geom a b t + b^(t+1) = b * geom a b t + b * a^t := by
  induction t with
  | zero => rw [show geom a b 0 = 0 from rfl, Nat.mul_zero, Nat.mul_zero,
                show b^(0+1) = b from Nat.one_mul b, show a^0 = 1 from rfl, Nat.mul_one]
  | succ t ih =>
    change a * (a * geom a b t + b^(t+1)) + b^(t+1+1) =
      b * (a * geom a b t + b^(t+1)) + b * a^(t+1)
    rw [ih, Nat.mul_add, mulSwap a b, mulSwap a b (a^t),
        Nat.mul_comm a (a^t), ← Nat.pow_succ, Nat.pow_succ b (t+1),
        Nat.mul_comm (b^(t+1)) b, Nat.add_right_comm, ← Nat.mul_add, ← ih]

/-- d is a per-coordinate error envelope. The local estimate is only
    required on the executed prefix. -/
theorem propagatedError (d : Nat → Nat) (a b p t : Nat)
    (start : d 0 = 0)
    (step : ∀ k, k < t → b * d (k+1) ≤ a * d k + b * p) :
    b^t * d t ≤ geom a b t * p := by
  induction t with
  | zero =>
    rw [start, Nat.mul_zero]
    exact Nat.zero_le _
  | succ t ih =>
    have prev := ih (fun k hk => step k (Nat.lt_of_lt_of_le hk (Nat.le_succ _)))
    have scale := Nat.mul_le_mul_left (b^t) (step t (Nat.lt_succ_self _))
    rw [← mulAssoc, ← Nat.pow_succ, Nat.mul_add, mulSwap (b^t) a, ← mulAssoc (b^t) b,
        ← Nat.pow_succ] at scale
    have next := Nat.add_le_add (Nat.mul_le_mul_left a prev) (Nat.le_refl (b^(t+1)*p))
    rw [← mulAssoc a (geom a b t), ← mulSpread] at next
    exact Nat.le_trans scale next

/-- The two local contributions are in the same logit units. -/
def localError (lq eq lkv ekv : Nat) := lq * eq + lkv * ekv

/-- The unexecuted suffix has a separate per-logit allowance. -/
def ClockGate (a b t p tail gap : Nat) : Prop :=
  2 * (geom a b t * p + b^t * tail) < b^t * gap

theorem clockRadius (d : Nat → Nat) (a b t p tail gap : Nat)
    (start : d 0 = 0)
    (step : ∀ k, k < t → b * d (k+1) ≤ a * d k + b * p)
    (gate : ClockGate a b t p tail gap) :
    2 * (d t + tail) < gap := by
  have bound := Nat.add_le_add (propagatedError d a b p t start step)
    (Nat.le_refl (b^t * tail))
  rw [← Nat.mul_add] at bound
  have h := Nat.lt_of_le_of_lt (Nat.mul_le_mul_left 2 bound) gate
  rw [mulSwap 2] at h
  cases Nat.lt_or_ge (2*(d t + tail)) gap with
  | inl hg => exact hg
  | inr hg => exact False.elim (Nat.not_le_of_lt h (Nat.mul_le_mul_left _ hg))

variable {I R S : Type}

def Close (x y : I → Nat) (r : Nat) : Prop :=
  ∀ i, x i ≤ y i + r ∧ y i ≤ x i + r

/-- One quotient visit consists of two phases with slope 1/2 each. -/
def travel : Nat → Nat
  | 0 => 0
  | n+1 => 4^n + travel n

theorem travelNumerator (n : Nat) : 3 * travel n + 1 = 4^n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change 3 * (4^n + travel n) + 1 = 4^(n+1)
    rw [Nat.mul_add, Nat.add_assoc, ih, Nat.pow_succ, Nat.mul_comm (4^n)]
    have h := mulSpread 3 1 (4^n)
    rw [Nat.one_mul] at h
    exact h.symm

/-- The clock compares the previous state x(0) and current state x(1).
    The update 4*x(k+1) - x(k) is constant in the same phase. -/
theorem quotientIdentity (x : Nat → Nat) (n : Nat)
    (phase : ∀ k, k ≤ n → 4*x (k+1) + x 0 = 4*x 1 + x k) :
    4^n * x (n+1) + travel n * x 0 = 4^n * x 1 + travel n * x 1 := by
  induction n with
  | zero => change 1 * x 1 + 0 * x 0 = 1 * x 1 + 0 * x 1
            rw [Nat.zero_mul, Nat.zero_mul]
  | succ n ih =>
    have prev := ih (fun k hk => phase k (Nat.le_trans hk (Nat.le_succ _)))
    change 4^(n+1) * x (n+1+1) + (4^n + travel n) * x 0 =
      4^(n+1) * x 1 + (4^n + travel n) * x 1
    rw [mulSpread, ← Nat.add_assoc, Nat.pow_succ, mulAssoc (4^n) 4,
        ← Nat.mul_add, phase (n+1) (Nat.le_refl _), Nat.mul_add,
        Nat.add_assoc, prev, mulSpread, mulAssoc (4^n) 4]

theorem transferFloor {m k x y u v diff tail : Nat}
    (eq : m*x + k*u = m*y + k*v) (dist : v ≤ u + diff)
    (bound : k*diff < m*(tail+1)) : x ≤ y + tail := by
  have hv := Nat.mul_le_mul_left k dist
  rw [Nat.mul_add] at hv
  have hi := Nat.lt_of_le_of_lt hv (Nat.add_lt_add_left bound (k*u))
  have h := Nat.add_lt_add_left hi (m*y)
  rw [← eq, Nat.add_comm (k*u) (m*(tail+1)), ← Nat.add_assoc, ← Nat.mul_add] at h
  have hs := Nat.lt_of_add_lt_add_right h
  cases Nat.lt_or_ge x (y+(tail+1)) with
  | inl hx => exact Nat.le_of_succ_le_succ hx
  | inr hx => exact False.elim (Nat.not_le_of_lt hs (Nat.mul_le_mul_left _ hx))

/-- The integer floor suffices because both endpoints are on the grid.
    The strict bound holds for floor(diff*(4^n-1)/(3*4^n)). -/
theorem quotientTail (x : Nat → I → Nat) (n diff tail : Nat)
    (phase : ∀ k, k ≤ n → ∀ i, 4*x (k+1) i + x 0 i = 4*x 1 i + x k i)
    (dist : Close (x 0) (x 1) diff)
    (bound : travel n * diff < 4^n * (tail+1)) : Close (x 1) (x (n+1)) tail := by
  intro i
  have eq := quotientIdentity (fun t => x t i) n (fun k hk => phase k hk i)
  exact ⟨transferFloor eq.symm (dist i).1 bound, transferFloor eq (dist i).2 bound⟩

def Margin (x : I → Nat) (i : I) (gap : Nat) : Prop :=
  ∀ j, j ≠ i → x j + gap ≤ x i

def Top (x : I → Nat) (i : I) : Prop := ∀ j, x j ≤ x i

theorem composeDrift {x y z : I → Nat} {r s : Nat}
    (h : Close x y r) (k : Close y z s) : Close x z (r+s) := by
  intro i
  constructor
  · have b := Nat.le_trans (h i).1 (Nat.add_le_add_right (k i).1 r)
    rw [Nat.add_assoc, Nat.add_comm s r] at b
    exact b
  · have b := Nat.le_trans (k i).2 (Nat.add_le_add_right (h i).2 s)
    rw [Nat.add_assoc] at b
    exact b

/-- Strict separation excludes every competing index, even if the
    implementation uses an arbitrary tie rule. -/
theorem marginStrict {x y : I → Nat} {i : I} {gap r : Nat}
    (h : Margin x i gap) (k : Close x y r) (hg : 2*r < gap) :
    ∀ j, j ≠ i → y j < y i := by
  intro j hj
  rw [Nat.two_mul] at hg
  have low := Nat.add_le_add_right (k j).2 r
  rw [Nat.add_assoc] at low
  have high := Nat.le_trans (h j hj) (k i).1
  exact Nat.lt_of_add_lt_add_right (Nat.lt_of_le_of_lt low
    (Nat.lt_of_lt_of_le (Nat.add_lt_add_left hg (x j)) high))

theorem marginWinner [DecidableEq I] {x y : I → Nat} {i j : I} {gap r : Nat}
    (h : Margin x i gap) (k : Close x y r) (hg : 2*r < gap) (top : Top y j) :
    i = j := by
  by_cases hji : j = i
  · exact hji.symm
  · exact False.elim (Nat.not_le_of_lt (marginStrict h k hg j hji) (top i))

def walk (edge : S → R → S) (start : S) (route : Nat → R) : Nat → S
  | 0 => start
  | t+1 => edge (walk edge start route t) (route t)

/-- Any deterministic co-layer can be used as the transition. -/
theorem sameWalk (edge : S → R → S) (start : S) (u v : Nat → R) (n : Nat)
    (h : ∀ t, t < n → u t = v t) :
    walk edge start u n = walk edge start v n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change edge (walk edge start u n) (u n) = edge (walk edge start v n) (v n)
    rw [ih (fun t ht => h t (Nat.lt_of_lt_of_le ht (Nat.le_succ _))),
      h n (Nat.lt_succ_self _)]

/-- x is the observed exit, y the approximate full run, z the exact unhalted
    output. u is the guarded route and v the reference route. -/
theorem braidedSoundness [DecidableEq I] [DecidableEq R]
    (a b lq eq lkv ekv t tail gap gamma er hops : Nat)
    (d : Nat → Nat) (x y z : I → Nat) (i j : I)
    (rx ry : Nat → R → Nat) (u v : Nat → R) (edge : S → R → S) (s : S)
    (_contraction : a < b) (start : d 0 = 0)
    (step : ∀ k, k < t → b * d (k+1) ≤ a * d k + b * localError lq eq lkv ekv)
    (suffixError : Close x y tail) (fullError : Close y z (d t))
    (observed : Margin x i gap) (full : Top z j)
    (clock : ClockGate a b t (localError lq eq lkv ekv) tail gap)
    (guard : 2*er < gamma)
    (routes : ∀ k, k < hops → Margin (rx k) (u k) gamma ∧
      Close (rx k) (ry k) er ∧ Top (ry k) (v k)) :
    i = j ∧ (∀ k, k < hops → u k = v k) ∧ walk edge s u hops = walk edge s v hops := by
  have radius := clockRadius d a b t _ tail gap start step clock
  rw [Nat.add_comm (d t) tail] at radius
  have same : ∀ k, k < hops → u k = v k := by
    intro k hk
    obtain ⟨gapR, errR, topR⟩ := routes k hk
    exact marginWinner gapR errR guard topR
  exact ⟨marginWinner observed (composeDrift suffixError fullError) radius full,
    same, sameWalk edge s u v hops same⟩

/- A menu lists the allowed precisions of one layer or pool. Every entry
   includes all bytes charged to that choice. Nonnegative rational gains
   use one denominator across all menus. No unit-cost premise is needed. -/
structure Offer where
  bytes : Nat
  gain : Nat

abbrev Menu := List Offer

def combine (x y : Offer) : Offer := ⟨x.bytes + y.bytes, x.gain + y.gain⟩

def Dominates (x y : Offer) : Prop := x.bytes ≤ y.bytes ∧ y.gain ≤ x.gain

theorem domRefl (x : Offer) : Dominates x x := ⟨Nat.le_refl _, Nat.le_refl _⟩

theorem domTrans {x y z : Offer} (h : Dominates x y) (k : Dominates y z) :
    Dominates x z := ⟨Nat.le_trans h.1 k.1, Nat.le_trans k.2 h.2⟩

theorem extensionDominance (p : Offer) {x y : Offer} (h : Dominates x y) :
    Dominates (combine p x) (combine p y) :=
  ⟨Nat.add_le_add_left h.1 _, Nat.add_le_add_left h.2 _⟩

/-- For the 2, 3, 4 bit menu, loss proportional to 4^(-bits) has values
    16c, 4c, c after scaling. Its successive improvements decrease. -/
theorem discreteConvexLoss (c : Nat) :
    16*c = 4*c + 12*c ∧ 4*c = c + 3*c ∧ 3*c ≤ 12*c ∧ 12*c + 3*c = 15*c := by
  have h := mulSpread 1 3 c
  rw [Nat.one_mul] at h
  exact ⟨mulSpread 4 12 c, h, Nat.mul_le_mul_right c (by decide), (mulSpread 12 3 c).symm⟩

/-- A reserve bounded by every completion's cost can tighten the
    prefix budget without discarding any feasible completion. -/
theorem reserveSafe (spent reserve completion budget : Nat)
    (lower : reserve ≤ completion) (fits : spent + completion ≤ budget) :
    spent + reserve ≤ budget := Nat.le_trans (Nat.add_le_add_left lower spent) fits

/-- Independent specification of legal plans. One entry per menu. -/
inductive Plan : List Menu → Offer → Prop where
  | empty : Plan [] ⟨0, 0⟩
  | add {row : Menu} {rows : List Menu} {x y : Offer} :
      x ∈ row → Plan rows y → Plan (row :: rows) (combine x y)

def extend (x : Offer) (acc : Menu) : Menu → Menu
  | [] => acc
  | y :: ys => combine x y :: extend x acc ys

def pairs (ys : Menu) : Menu → Menu
  | [] => []
  | x :: xs => extend x (pairs ys xs) ys

theorem extendMem (p x : Offer) (acc ys : Menu) :
    p ∈ extend x acc ys ↔ p ∈ acc ∨ ∃ y ∈ ys, p = combine x y := by
  induction ys with
  | nil =>
    constructor
    · exact fun hp => Or.inl hp
    · intro h
      cases h with
      | inl ha => exact ha
      | inr hh =>
        obtain ⟨_, hn, _⟩ := hh
        cases hn
  | cons y ys ih =>
    constructor
    · intro h
      change p ∈ combine x y :: extend x acc ys at h
      cases h with
      | head => exact Or.inr ⟨y, .head _, rfl⟩
      | tail _ hm =>
        cases ih.mp hm with
        | inl ha => exact Or.inl ha
        | inr hex =>
          obtain ⟨z, hz, he⟩ := hex
          exact Or.inr ⟨z, .tail _ hz, he⟩
    · intro h
      change p ∈ combine x y :: extend x acc ys
      cases h with
      | inl ha => exact .tail _ (ih.mpr (Or.inl ha))
      | inr hex =>
        obtain ⟨z, hz, he⟩ := hex
        cases hz with
        | head => rw [he]; exact .head _
        | tail _ hz => exact .tail _ (ih.mpr (Or.inr ⟨_, hz, he⟩))

theorem pairMem (p : Offer) (xs ys : Menu) :
    p ∈ pairs ys xs ↔ ∃ x ∈ xs, ∃ y ∈ ys, p = combine x y := by
  induction xs with
  | nil =>
    constructor
    · intro h
      change p ∈ ([] : Menu) at h
      cases h
    · rintro ⟨_, h, _⟩
      cases h
  | cons x xs ih =>
    constructor
    · intro h
      cases (extendMem p x (pairs ys xs) ys).mp h with
      | inl hs =>
        obtain ⟨z, hz, hy⟩ := ih.mp hs
        exact ⟨z, .tail _ hz, hy⟩
      | inr hy => exact ⟨x, .head _, hy⟩
    · rintro ⟨z, hz, hy⟩
      apply (extendMem p x (pairs ys xs) ys).mpr
      cases hz with
      | head => exact Or.inr hy
      | tail _ hz => exact Or.inl (ih.mpr ⟨_, hz, hy⟩)

/-- Local obligations for arbitrary frontier pruning orders. -/
structure Reduction (trim : Nat → Menu → Menu) : Prop where
  valid : ∀ cap xs x, x ∈ trim cap xs → x ∈ xs ∧ x.bytes ≤ cap
  covers : ∀ cap xs x, x ∈ xs → x.bytes ≤ cap → ∃ y ∈ trim cap xs, Dominates y x

/-- Reference pruning pass. A candidate is skipped only for a retained
    dominator or a budget violation. Sorting is unnecessary for soundness. -/
def hit (x : Offer) : Menu → Bool
  | [] => false
  | y :: ys => if y.bytes ≤ x.bytes ∧ x.gain ≤ y.gain then true else hit x ys

def thin (cap : Nat) : Menu → Menu
  | [] => []
  | x :: xs =>
    let rest := thin cap xs
    if x.bytes ≤ cap then
      if hit x rest = true then rest else x :: rest
    else rest

theorem hitWitness (x : Offer) (xs : Menu) (h : hit x xs = true) :
    ∃ y ∈ xs, Dominates y x := by
  induction xs with
  | nil => cases h
  | cons y ys ih =>
    by_cases hd : y.bytes ≤ x.bytes ∧ x.gain ≤ y.gain
    · exact ⟨y, .head _, hd⟩
    · change (if y.bytes ≤ x.bytes ∧ x.gain ≤ y.gain then true else hit x ys) = true at h
      rw [ite_eq_right hd] at h
      obtain ⟨z, hz, hw⟩ := ih h
      exact ⟨z, .tail _ hz, hw⟩

theorem thinValid (cap : Nat) (xs : Menu) (x : Offer) (h : x ∈ thin cap xs) :
    x ∈ xs ∧ x.bytes ≤ cap := by
  induction xs with
  | nil => exact False.elim (List.not_mem_nil h)
  | cons y ys ih =>
    have tail (hx : x ∈ thin cap ys) : x ∈ y :: ys ∧ x.bytes ≤ cap :=
      ⟨.tail _ (ih hx).1, (ih hx).2⟩
    change x ∈ (if y.bytes ≤ cap then
      if hit y (thin cap ys) = true then thin cap ys else y :: thin cap ys
      else thin cap ys) at h
    by_cases hy : y.bytes ≤ cap
    · rw [ite_eq_left hy] at h
      by_cases hh : hit y (thin cap ys) = true
      · rw [ite_eq_left hh] at h
        exact tail h
      · rw [ite_eq_right hh] at h
        cases h with
        | head => exact ⟨.head _, hy⟩
        | tail _ hx => exact tail hx
    · rw [ite_eq_right hy] at h
      exact tail h

theorem thinCovers (cap : Nat) (xs : Menu) (x : Offer) (h : x ∈ xs)
    (hc : x.bytes ≤ cap) : ∃ y ∈ thin cap xs, Dominates y x := by
  induction xs with
  | nil => cases h
  | cons y ys ih =>
    change ∃ z ∈ (if y.bytes ≤ cap then
      if hit y (thin cap ys) = true then thin cap ys else y :: thin cap ys
      else thin cap ys), Dominates z x
    cases h with
    | head =>
      rw [ite_eq_left hc]
      by_cases hh : hit x (thin cap ys) = true
      · rw [ite_eq_left hh]
        exact hitWitness x _ hh
      · rw [ite_eq_right hh]
        exact ⟨_, .head _, domRefl _⟩
    | tail _ hx =>
      obtain ⟨z, hz, hd⟩ := ih hx
      by_cases hy : y.bytes ≤ cap
      · rw [ite_eq_left hy]
        by_cases hh : hit y (thin cap ys) = true
        · rw [ite_eq_left hh]
          exact ⟨z, hz, hd⟩
        · rw [ite_eq_right hh]
          exact ⟨z, .tail _ hz, hd⟩
      · rw [ite_eq_right hy]
        exact ⟨z, hz, hd⟩

theorem thinReduction : Reduction thin := ⟨thinValid, thinCovers⟩

def frontier (trim : Nat → Menu → Menu) (cap : Nat) : List Menu → Menu
  | [] => [⟨0,0⟩]
  | row :: rows => trim cap (pairs (frontier trim cap rows) row)

variable {trim : Nat → Menu → Menu}

theorem frontierValid (red : Reduction trim) (cap : Nat) (rows : List Menu)
    (x : Offer) (h : x ∈ frontier trim cap rows) : Plan rows x ∧ x.bytes ≤ cap := by
  induction rows generalizing x with
  | nil =>
    change x ∈ ([⟨0,0⟩] : Menu) at h
    cases h with
    | head => exact ⟨.empty, Nat.zero_le _⟩
    | tail _ hn => cases hn
  | cons row rows ih =>
    obtain ⟨hp, hc⟩ := red.valid cap (pairs (frontier trim cap rows) row) x h
    obtain ⟨y, hy, z, hz, he⟩ := (pairMem _ _ _).mp hp
    exact ⟨he.symm ▸ Plan.add hy (ih z hz).1, hc⟩

/-- Every feasible mixed-precision plan has a retained representative
    with at least its gain and at most its byte count. -/
theorem frontierDominance (red : Reduction trim) (cap : Nat) (rows : List Menu)
    (x : Offer) (h : Plan rows x) (hc : x.bytes ≤ cap) :
    ∃ y ∈ frontier trim cap rows, Dominates y x := by
  induction h with
  | empty => exact ⟨⟨0,0⟩, List.mem_cons_self, domRefl _⟩
  | @add row rows p q hp _ ih =>
    obtain ⟨z, hz, hd⟩ := ih (Nat.le_trans (Nat.le_add_left _ p.bytes) hc)
    have ext := extensionDominance p hd
    have pair := (pairMem (combine p z) row (frontier trim cap rows)).mpr
      ⟨p, hp, z, hz, rfl⟩
    obtain ⟨w, hw, dw⟩ := red.covers cap _ _ pair (Nat.le_trans ext.1 hc)
    exact ⟨w, hw, domTrans dw ext⟩

theorem menuPeak (x : Offer) (xs : Menu) :
    ∃ y ∈ x :: xs, ∀ z ∈ x :: xs, z.gain ≤ y.gain := by
  induction xs generalizing x with
  | nil =>
    refine ⟨x, .head _, ?_⟩
    intro z hz
    cases hz with
    | head => exact Nat.le_refl _
    | tail _ hn => cases hn
  | cons p ps ih =>
    obtain ⟨y, hy, high⟩ := ih p
    cases Nat.le_total x.gain y.gain with
    | inl h =>
      refine ⟨y, .tail _ hy, ?_⟩
      intro z hz
      cases hz with
      | head => exact h
      | tail _ ht => exact high z ht
    | inr h =>
      refine ⟨x, .head _, ?_⟩
      intro z hz
      cases hz with
      | head => exact Nat.le_refl _
      | tail _ ht => exact Nat.le_trans (high z ht) h

/-- Discrete budget optimality includes decreasing marginal gains as
    a special case. Even when increments cost different numbers of bytes,
    feasibility implies existence of an attainable global maximiser. -/
theorem allocationOptimality (red : Reduction trim) (cap : Nat) (rows : List Menu)
    (feasible : ∃ x, Plan rows x ∧ x.bytes ≤ cap) :
    ∃ y ∈ frontier trim cap rows, Plan rows y ∧ y.bytes ≤ cap ∧
      ∀ z, Plan rows z → z.bytes ≤ cap → z.gain ≤ y.gain := by
  obtain ⟨x, hx, hc⟩ := feasible
  obtain ⟨_, hw, _⟩ := frontierDominance red cap rows x hx hc
  have peak : ∃ y ∈ frontier trim cap rows, ∀ z ∈ frontier trim cap rows, z.gain ≤ y.gain := by
    cases he : frontier trim cap rows with
    | nil =>
      rw [he] at hw
      cases hw
    | cons p ps => exact menuPeak p ps
  obtain ⟨y, hy, high⟩ := peak
  obtain ⟨plan, cost⟩ := frontierValid red cap rows y hy
  refine ⟨y, hy, plan, cost, ?_⟩
  intro z hz hzc
  obtain ⟨w, hw, hd⟩ := frontierDominance red cap rows z hz hzc
  exact Nat.le_trans hd.2 (high w hw)

/-- Two classes, with the first at index false. -/
def logits (first second : Nat) : Bool → Nat
  | false => first
  | true => second

def TwoVisits (p first last : Nat) : Prop :=
  2 * first = 0 + 2 * p ∧ 2 * last = first + 2 * p

/-- At a gap equal to twice the error, even one competitor can tie. -/
theorem boundaryTie :
    Margin (logits 7 3) false 4 ∧ Close (logits 7 3) (logits 5 5) 2 ∧
    Top (logits 5 5) true ∧ ¬ ClockGate 1 2 1 2 0 4 := by
  unfold Margin Close Top ClockGate
  decide

/-- Two steps, contraction 1/2. A local error of 2 can accumulate to 3
    per source. Both sources have the same adverse sign on each logit. -/
theorem finiteClash :
    TwoVisits (localError 1 2 1 0) 2 3 ∧ TwoVisits (localError 1 0 1 2) 2 3 ∧
    TwoVisits (localError 1 2 1 2) 4 6 ∧
    (geom 1 2 2 * 2 = 2^2 * 3 ∧ geom 1 2 2 * localError 1 2 1 2 = 2^2 * 6) ∧
    Close (logits 17 10) (logits 14 13) 3 ∧
    Close (logits 14 13) (logits 11 16) 3 ∧
    Margin (logits 17 10) false 7 ∧ Margin (logits 14 13) false 1 ∧
    Margin (logits 11 16) true 5 ∧
    Close (logits 15 10) (logits 12 13) 3 ∧
    Close (logits 12 13) (logits 9 16) 3 ∧
    Margin (logits 15 10) false 5 ∧ Margin (logits 9 16) true 7 ∧
    ClockGate 1 2 2 (localError 1 2 1 0) 0 7 ∧
    ClockGate 1 2 2 (localError 1 0 1 2) 0 7 ∧
    ¬ ClockGate 1 2 2 (localError 1 2 1 2) 0 7 := by
  unfold Close Margin ClockGate TwoVisits
  decide

end SiliForge
