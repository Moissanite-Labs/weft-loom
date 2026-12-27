import ControlWaterbed.Hidden
import ControlWaterbed.Planar
/-
State estimates in the loop: the separation principle for linear loops, in general dimension, and its failure when the
actuator saturates.
-/
namespace ControlWaterbed

section Observer
variable {n m p : Nat}

/-- State `x` and estimate `z` under `u = -K z` with the observer `z' = A z + B u + L (C x - C z)`. -/
structure ObserverLoop (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (x z : Nat → Vec n) :
    Prop where
  plant : ∀ k, x (k + 1) = mv A (x k) - mv B (mv K (z k))
  observer : ∀ k, z (k + 1) = mv A (z k) - mv B (mv K (z k)) + mv L (mv C (x k) - mv C (z k))

variable {A : Mat n n} {B : Mat n m} {C : Mat p n} {K : Mat m n} {L : Mat n p} {x z : Nat → Vec n}

/-- The estimation error runs on its own: `e' = (A - L C) e`. -/
theorem ObserverLoop.error (h : ObserverLoop A B C K L x z) (k : Nat) :
    x (k + 1) - z (k + 1) = mv (A - mm L C) (x k - z k) := by
  rw [h.plant, h.observer, sub_mv, mm_mv]
  simp only [mv_sub]
  funext i; simp only [sub_at, add_at]; grind

/-- The state follows `x' = (A - B K) x + B K e`. -/
theorem ObserverLoop.state (h : ObserverLoop A B C K L x z) (k : Nat) :
    x (k + 1) = mv (A - mm B K) (x k) + mv (mm B K) (x k - z k) := by
  rw [h.plant, sub_mv, mm_mv, mm_mv]
  simp only [mv_sub]
  funext i; simp only [sub_at, add_at]; grind

theorem ObserverLoop.error_iter (h : ObserverLoop A B C K L x z) (k : Nat) :
    x k - z k = iter (A - mm L C) (x 0 - z 0) k := by
  induction k with
  | zero => rfl
  | succ k ih => rw [h.error, ih]; rfl

/-- The loop started in `(a, b)`. -/
def observerRun (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (a b : Vec n) :
    Nat → Vec n × Vec n
  | 0 => (a, b)
  | k + 1 =>
    let s := observerRun A B C K L a b k
    (mv A s.1 - mv B (mv K s.2), mv A s.2 - mv B (mv K s.2) + mv L (mv C s.1 - mv C s.2))

theorem observerRun_loop (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (a b : Vec n) :
    ObserverLoop A B C K L (fun k => (observerRun A B C K L a b k).1) fun k => (observerRun A B C K L a b k).2 :=
  ⟨fun _ => rfl, fun _ => rfl⟩

theorem contracts_of_stable {F : Mat n n} (h : Stable F) : ∃ P r, PosDef P ∧ 0 ≤ r ∧ r < 1 ∧ Contracts P F r := by
  obtain ⟨P, Q, hP, hQ, he⟩ := converse_stein h
  obtain ⟨a, h0, h1, h2⟩ := stein_contracts hP hQ he
  exact ⟨P, 1 - a, hP, by grind, by grind, h2⟩

/-- **Separation principle, both directions.** All motions of the loop with observer tend to zero iff `A - B K` and
`A - L C` are both stable. Controller and observer can be designed independently. -/
theorem separation (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) :
    (∀ x z, ObserverLoop A B C K L x z → Vanishes x ∧ Vanishes z) ↔ Stable (A - mm B K) ∧ Stable (A - mm L C) := by
  constructor
  · intro h
    constructor
    · intro a
      have h1 := observerRun_loop A B C K L a a
      have h2 := (h _ _ h1).1
      have h3 : ∀ k, (observerRun A B C K L a a k).1 = iter (A - mm B K) a k := by
        intro k
        have h4 : ∀ k, (observerRun A B C K L a a k).1 - (observerRun A B C K L a a k).2 = 0 := by
          intro k
          have := h1.error_iter k
          have e : (observerRun A B C K L a a 0).1 - (observerRun A B C K L a a 0).2 = 0 := sub_self a
          rw [e, iter_zero] at this; exact this
        induction k with
        | zero => rfl
        | succ k ih =>
          have := h1.state k
          rw [h4 k, mv_zero, add_zero] at this
          rw [this, ih]; rfl
      intro i
      exact (h2 i).congr fun k => congrFun (h3 k) i
    · intro a
      have h1 := observerRun_loop A B C K L a 0
      obtain ⟨h2, h3⟩ := h _ _ h1
      intro i
      have h4 := (h2 i).sub (h3 i)
      have e : (0 : Rat) - 0 = 0 := by grind
      rw [e] at h4
      refine h4.congr fun k => ?_
      have := congrFun (h1.error_iter k) i
      have e0 : (observerRun A B C K L a 0 0).1 - (observerRun A B C K L a 0 0).2 = a := by
        funext j; show a j - 0 = a j; grind
      rw [e0] at this
      exact this
  · rintro ⟨h1, h2⟩ x z h
    obtain ⟨P, r, hP, r0, r1, hr⟩ := contracts_of_stable h1
    have he : Vanishes fun k => x k - z k := by
      intro i
      exact (h2 (x 0 - z 0) i).congr fun k => (congrFun (h.error_iter k) i).symm
    have hb : Vanishes fun k => mv (mm B K) (x k - z k) := fun i => he.dot_left (mm B K i)
    have hx := cascade hP hr r0 r1 h.state hb
    refine ⟨hx, fun i => ?_⟩
    have h3 := (hx i).sub (he i)
    have e : (0 : Rat) - 0 = 0 := by grind
    rw [e] at h3
    exact h3.congr fun k => by simp only [sub_at]; grind

/-- `lam` is an eigenvalue of `F`. -/
def Eigen (F : Mat n n) (lam : Rat) : Prop := ∃ v, v ≠ 0 ∧ mv F v = lam ∙ v

/-- `lam` is an eigenvalue of the loop, seen as a map on pairs of state and estimate. -/
def LoopEigen (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (lam : Rat) : Prop :=
  ∃ a b : Vec n, (a ≠ 0 ∨ b ≠ 0) ∧ mv A a - mv B (mv K b) = lam ∙ a ∧
    mv A b - mv B (mv K b) + mv L (mv C a - mv C b) = lam ∙ b

/-- The rational eigenvalues of the loop are those of `A - B K` together with those of `A - L C`. -/
theorem loop_eigenvalues (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (lam : Rat) :
    LoopEigen A B C K L lam ↔ Eigen (A - mm B K) lam ∨ Eigen (A - mm L C) lam := by
  constructor
  · rintro ⟨a, b, h0, h1, h2⟩
    by_cases he : a - b = 0
    · have hab : a = b := by
        funext i; have := congrFun he i; simp only [sub_at, zero_at] at this; grind
      subst hab
      refine .inl ⟨a, by rcases h0 with h | h <;> exact h, ?_⟩
      rw [sub_mv, mm_mv]; exact h1
    · refine .inr ⟨a - b, he, ?_⟩
      rw [sub_mv, mm_mv]
      simp only [mv_sub] at h2 ⊢
      funext i
      have e1 := congrFun h1 i
      have e2 := congrFun h2 i
      simp only [sub_at, add_at, scale_at] at *
      grind
  · have first : Eigen (A - mm B K) lam → LoopEigen A B C K L lam := by
      rintro ⟨v, hv, h⟩
      refine ⟨v, v, .inl hv, ?_, ?_⟩
      · rw [sub_mv, mm_mv] at h; exact h
      · rw [sub_mv, mm_mv] at h
        rw [sub_self, mv_zero, add_zero]; exact h
    rintro (h | ⟨v, hv, h⟩)
    · exact first h
    · by_cases hs : Eigen (A - mm B K) lam
      · exact first hs
      · -- solve (A - B K - lam) a = -B K v
        obtain ⟨a, ha⟩ := onto_of_injective (M := A - mm B K - mscaleOne n lam) (fun x hx => by
          apply Classical.byContradiction
          intro hx0
          refine hs ⟨x, hx0, ?_⟩
          rw [sub_mv, mscaleOne_mv] at hx
          funext i; have := congrFun hx i; simp only [sub_at, scale_at, zero_at] at *; grind) (-mv (mm B K) v)
        refine ⟨a, a - v, ?_, ?_, ?_⟩
        · by_cases ha0 : a = 0
          · right; intro e; apply hv
            funext i; have := congrFun e i; rw [ha0] at this; simp only [sub_at, zero_at] at *; grind
          · exact .inl ha0
        · rw [sub_mv, sub_mv, mm_mv, mm_mv, mscaleOne_mv] at ha
          simp only [mv_sub]
          funext i; have := congrFun ha i; simp only [sub_at, neg_at, scale_at] at *; grind
        · rw [sub_mv, sub_mv, mm_mv, mm_mv, mscaleOne_mv] at ha
          rw [sub_mv, mm_mv] at h
          simp only [mv_sub]
          funext i
          have e1 := congrFun ha i
          have e2 := congrFun h i
          simp only [sub_at, add_at, neg_at, scale_at] at *
          grind

end Observer

/-! ### The loop as a block matrix -/

/-- A matrix on pairs of vectors, cut into four quadrants. -/
@[ext] structure Quadrants (n : Nat) where
  a : Mat n n
  b : Mat n n
  c : Mat n n
  d : Mat n n

namespace Quadrants
variable {n m p : Nat}

/-- The action on a pair. -/
def act (M : Quadrants n) (s : Vec n × Vec n) : Vec n × Vec n :=
  (mv M.a s.1 + mv M.b s.2, mv M.c s.1 + mv M.d s.2)

def mul (M N : Quadrants n) : Quadrants n :=
  ⟨mm M.a N.a + mm M.b N.c, mm M.a N.b + mm M.b N.d, mm M.c N.a + mm M.d N.c, mm M.c N.b + mm M.d N.d⟩

def unit (n : Nat) : Quadrants n := ⟨one n, 0, 0, one n⟩

def power (M : Quadrants n) : Nat → Quadrants n
  | 0 => unit n
  | k + 1 => mul M (power M k)

/-- The sum of the diagonal entries. -/
def diag (A : Mat n n) : Rat := sum fun i => A i i

def total (M : Quadrants n) : Rat := diag M.a + diag M.d

theorem zero_mv (x : Vec m) : mv (0 : Mat n m) x = 0 := by funext i; exact zero_dot x

theorem act_ext {M N : Quadrants n} (h : ∀ s, act M s = act N s) : M = N := by
  have left : ∀ x, mv M.a x = mv N.a x ∧ mv M.c x = mv N.c x := by
    intro x
    have h1 := h (x, 0)
    simp only [act, mv_zero, add_zero, Prod.mk.injEq] at h1; exact h1
  have right : ∀ x, mv M.b x = mv N.b x ∧ mv M.d x = mv N.d x := by
    intro x
    have h1 := h (0, x)
    simp only [act, mv_zero, zero_add, Prod.mk.injEq] at h1; exact h1
  exact Quadrants.ext (mat_ext fun x => (left x).1) (mat_ext fun x => (right x).1) (mat_ext fun x => (left x).2)
    (mat_ext fun x => (right x).2)

theorem act_mul (M N : Quadrants n) (s : Vec n × Vec n) : act (mul M N) s = act M (act N s) := by
  simp only [act, mul, add_mv, mm_mv, mv_add, Prod.mk.injEq]
  constructor <;> funext i <;> simp only [add_at] <;> grind

theorem act_unit (s : Vec n × Vec n) : act (unit n) s = s := by
  simp only [act, unit, one_mv, zero_mv, add_zero, zero_add]

theorem mul_assoc (M N R : Quadrants n) : mul (mul M N) R = mul M (mul N R) :=
  act_ext fun s => by simp only [act_mul]

theorem unit_mul (M : Quadrants n) : mul (unit n) M = M := act_ext fun s => by rw [act_mul, act_unit]
theorem mul_unit (M : Quadrants n) : mul M (unit n) = M := act_ext fun s => by rw [act_mul, act_unit]

theorem diag_mm (A B : Mat n n) : diag (mm A B) = diag (mm B A) := by
  unfold diag mm
  rw [sum_comm]
  exact sum_congr fun i => sum_congr fun j => by grind

theorem diag_add (A B : Mat n n) : diag (A + B) = diag A + diag B := sum_add _ _

theorem total_mul (M N : Quadrants n) : total (mul M N) = total (mul N M) := by
  simp only [total, mul, diag_add]
  rw [diag_mm M.a, diag_mm M.b, diag_mm M.c, diag_mm M.d]; grind

/-- The change of coordinates `(x, z) -> (x, x - z)`, which is its own inverse. -/
def change (n : Nat) : Quadrants n := ⟨one n, 0, one n, -one n⟩

theorem neg_one_mv (x : Vec n) : mv (-one n) x = -x := by
  funext i
  have h : mv (-one n) x i = -dot (one n i) x := by
    have e : (-one n : Mat n n) i = (-1 : Rat) ∙ one n i := by funext j; simp only [neg_at, scale_at]; grind
    show dot ((-one n : Mat n n) i) x = _
    rw [e, scale_dot]; grind
  rw [h]; exact congrArg (fun y : Vec n => -y i) (one_mv x)

theorem act_change (s : Vec n × Vec n) : act (change n) s = (s.1, s.1 - s.2) := by
  simp only [act, change, one_mv, zero_mv, add_zero, neg_one_mv, Prod.mk.injEq, true_and]
  funext i; simp only [add_at, sub_at, neg_at]; grind

theorem change_twice (n : Nat) : mul (change n) (change n) = unit n := act_ext fun s => by
  rw [act_mul, act_change, act_change, act_unit]
  refine Prod.ext rfl ?_
  funext i; simp only [sub_at]; grind

/-- The matrix of the loop with observer, on pairs of state and estimate. -/
def loop (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) : Quadrants n :=
  ⟨A, -mm B K, mm L C, A - mm B K - mm L C⟩

theorem neg_mv (A : Mat n m) (x : Vec m) : mv (-A) x = -mv A x := by
  funext i
  have e : (-A) i = (-1 : Rat) ∙ A i := by funext j; simp only [neg_at, scale_at]; grind
  show dot ((-A) i) x = -dot (A i) x
  rw [e, scale_dot]; grind

theorem act_loop (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (s : Vec n × Vec n) :
    act (loop A B C K L) s = (mv A s.1 - mv B (mv K s.2), mv A s.2 - mv B (mv K s.2) + mv L (mv C s.1 - mv C s.2)) := by
  simp only [act, loop, neg_mv, sub_mv, mm_mv, mv_sub, Prod.mk.injEq]
  constructor <;> funext i <;> simp only [add_at, sub_at, neg_at] <;> grind

/-- **The block-triangular form.** In the coordinates `(x, x - z)` the loop is `[[A - B K, B K], [0, A - L C]]`. -/
theorem loop_triangular (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) :
    mul (change n) (mul (loop A B C K L) (change n)) = ⟨A - mm B K, mm B K, 0, A - mm L C⟩ :=
  act_ext fun s => by
    rw [act_mul, act_mul, act_change, act_loop, act_change]
    simp only [act, zero_mv, sub_mv, mm_mv, mv_sub, Prod.mk.injEq]
    constructor <;> funext i <;> simp only [add_at, sub_at, zero_at] <;> grind

theorem power_change (M : Quadrants n) (k : Nat) :
    power (mul (change n) (mul M (change n))) k = mul (change n) (mul (power M k) (change n)) := by
  induction k with
  | zero => simp only [power, unit_mul, change_twice]
  | succ k ih =>
    refine act_ext fun s => ?_
    have h := fun s => (act_mul (change n) (change n) s).symm
    simp only [change_twice, act_unit] at h
    simp only [power, ih, act_mul, h]

theorem power_triangular (a b d : Mat n n) (k : Nat) :
    (power ⟨a, b, 0, d⟩ k).a = pow a k ∧ (power ⟨a, b, 0, d⟩ k).c = 0 ∧ (power ⟨a, b, 0, d⟩ k).d = pow d k := by
  have z1 : ∀ X : Mat n n, mm X (0 : Mat n n) = 0 := fun X => mat_ext fun x => by
    rw [mm_mv, zero_mv, mv_zero]
  have z2 : ∀ X : Mat n n, mm (0 : Mat n n) X = 0 := fun X => mat_ext fun x => by rw [mm_mv, zero_mv, zero_mv]
  have z3 : ∀ X : Mat n n, X + 0 = X := fun X => mat_ext fun x => by rw [add_mv, zero_mv, add_zero]
  have z4 : ∀ X : Mat n n, 0 + X = X := fun X => mat_ext fun x => by rw [add_mv, zero_mv, zero_add]
  induction k with
  | zero => exact ⟨rfl, rfl, rfl⟩
  | succ k ih =>
    obtain ⟨h1, h2, h3⟩ := ih
    refine ⟨?_, ?_, ?_⟩
    · show mm a _ + mm b _ = _
      rw [h1, h2, z1, z3]; rfl
    · show mm 0 _ + mm d _ = _
      rw [h2, z1, z2, z3]
    · show mm 0 _ + mm d _ = _
      rw [h3, z2, z4]; rfl

/-- **The spectrum of the loop.** For every `k` the trace of the `k`-th power of the loop is the sum of the traces for
`A - B K` and `A - L C`. Traces of powers are the power sums of the eigenvalues, which determine the eigenvalues with
their multiplicities. -/
theorem loop_power_traces (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (k : Nat) :
    total (power (loop A B C K L) k) = diag (pow (A - mm B K) k) + diag (pow (A - mm L C) k) := by
  have h1 := power_change (loop A B C K L) k
  rw [loop_triangular] at h1
  have h2 := power_triangular (A - mm B K) (mm B K) (A - mm L C) k
  have h3 : total (mul (change n) (mul (power (loop A B C K L) k) (change n))) = total (power (loop A B C K L) k) := by
    rw [total_mul, mul_assoc, change_twice, mul_unit]
  rw [← h3, ← h1, total, h2.1, h2.2.2]

end Quadrants

/-! ### Saturation -/

/-- The actuator passes values up to `M` in size and cuts off the rest. -/
def sat (M u : Rat) : Rat := if u < -M then -M else if M < u then M else u

theorem sat_bounds {M : Rat} (hM : 0 ≤ M) (u : Rat) : -M ≤ sat M u ∧ sat M u ≤ M := by
  unfold sat; grind

theorem sat_inside {M u : Rat} (h1 : -M ≤ u) (h2 : u ≤ M) : sat M u = u := by unfold sat; grind

theorem sat_neg {M : Rat} (hM : 0 ≤ M) (u : Rat) : sat M (-u) = -sat M u := by unfold sat; grind

section Saturation
variable {n m p : Nat}

/-- One step of the loop with observer when every actuator saturates at `M`. The observer knows the true input. -/
def satStep (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (M : Rat) (s : Vec n × Vec n) :
    Vec n × Vec n :=
  let u : Vec m := fun i => sat M (-mv K s.2 i)
  (mv A s.1 + mv B u, mv A s.2 + mv B u + mv L (mv C s.1 - mv C s.2))

/-- The motion of the saturated loop. -/
def satRun (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (M : Rat) (s : Vec n × Vec n) :
    Nat → Vec n × Vec n
  | 0 => s
  | k + 1 => satStep A B C K L M (satRun A B C K L M s k)

/-- The estimation error is not affected by saturation. -/
theorem sat_error (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (M : Rat) (s : Vec n × Vec n)
    (k : Nat) : (satRun A B C K L M s k).1 - (satRun A B C K L M s k).2 = iter (A - mm L C) (s.1 - s.2) k := by
  induction k with
  | zero => rfl
  | succ k ih =>
    rw [iter, ← ih, sub_mv, mm_mv]
    simp only [satRun, satStep, mv_sub]
    funext i; simp only [sub_at, add_at]; grind

/-- A motion that returns to its start repeats forever. -/
theorem satRun_periodic {A : Mat n n} {B : Mat n m} {C : Mat p n} {K : Mat m n} {L : Mat n p} {M : Rat}
    {s : Vec n × Vec n} {N : Nat} (h : satRun A B C K L M s N = s) (j k : Nat) :
    satRun A B C K L M s (j * N + k) = satRun A B C K L M s k := by
  have shift : ∀ k, satRun A B C K L M s (N + k) = satRun A B C K L M s k := by
    intro k
    induction k with
    | zero => exact h
    | succ k ih => rw [← Nat.add_assoc]; simp only [satRun, ih]
  induction j with
  | zero => rw [Nat.zero_mul, Nat.zero_add]
  | succ j ih => rw [Nat.succ_mul, show j * N + N + k = N + (j * N + k) by omega, shift, ih]

/-- A nonzero periodic motion does not tend to zero. -/
theorem periodic_not_vanishing {A : Mat n n} {B : Mat n m} {C : Mat p n} {K : Mat m n} {L : Mat n p} {M : Rat}
    {s : Vec n × Vec n} {N : Nat} (hN : 0 < N) (h : satRun A B C K L M s N = s) (h0 : s.1 ≠ 0) :
    ¬ Vanishes fun k => (satRun A B C K L M s k).1 := by
  intro hv
  refine not_tends_zero (dot_self_pos h0) (fun j => ⟨j * N, Nat.le_mul_of_pos_right j hN, ?_⟩) hv.dot_self
  have := satRun_periodic h j 0
  rw [Nat.add_zero] at this
  rw [this]; exact Rat.le_refl

end Saturation

/-- **No controller helps outside the reach of the actuator.** With `a > 1` and inputs of size at most `W`, a start with
`(a - 1) x 0 > W` runs away geometrically whatever the inputs are. -/
theorem bounded_input_runaway {a W : Rat} (ha : 1 < a) {x w : Nat → Rat} (hx : ∀ k, x (k + 1) = a * x k + w k)
    (hw : ∀ k, -W ≤ w k ∧ w k ≤ W) (h0 : W < (a - 1) * x 0) :
    (∀ k, a ^ k * ((a - 1) * x 0 - W) ≤ (a - 1) * x k - W) ∧ ∀ M, ∃ k, M < x k := by
  have key : ∀ k, a ^ k * ((a - 1) * x 0 - W) ≤ (a - 1) * x k - W := by
    intro k
    induction k with
    | zero => rw [Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
    | succ k ih =>
      have h1 := mul_le_left ih (show 0 ≤ a by grind)
      have h2 := mul_le_left (hw k).1 (show 0 ≤ a - 1 by grind)
      rw [Rat.pow_succ, hx]; grind
  refine ⟨key, fun M => ?_⟩
  have hd : 0 < (a - 1) * x 0 - W := by grind
  obtain ⟨k, hk⟩ := pow_unbounded ha (((a - 1) * M - W) / ((a - 1) * x 0 - W))
  refine ⟨k, ?_⟩
  rw [Rat.div_lt_iff hd] at hk
  have h1 := key k
  have h2 : 0 < (a - 1) * (x k - M) := by grind
  have := mul_pos_cancel (show 0 < a - 1 by grind) h2
  grind

/-- **Exact basin of the saturated deadbeat loop** `x' = a x - sat_M (a x)` with `a > 1`: the motion tends to zero iff
`(a - 1) |x 0| < M`. Without saturation every motion is at zero after one step. -/
theorem saturated_basin {a M : Rat} (ha : 1 < a) (hM : 0 < M) {x : Nat → Rat}
    (hx : ∀ k, x (k + 1) = a * x k + sat M (-(a * x k))) :
    Tends x 0 ↔ -M < (a - 1) * x 0 ∧ (a - 1) * x 0 < M := by
  -- the statement for nonnegative starts; the loop is odd
  have pos : ∀ y : Nat → Rat, (∀ k, y (k + 1) = a * y k + sat M (-(a * y k))) → 0 ≤ y 0 →
      (Tends y 0 ↔ (a - 1) * y 0 < M) := by
    intro y hy h0
    constructor
    · intro ht
      apply Rat.not_le.1
      intro hc
      -- the state never falls below M / (a - 1)
      have key : ∀ k, M ≤ (a - 1) * y k := by
        intro k
        induction k with
        | zero => exact hc
        | succ k ih =>
          have h1 := (sat_bounds (Rat.le_of_lt hM) (-(a * y k))).1
          have h2 := mul_le_left h1 (show 0 ≤ a - 1 by grind)
          have h3 := mul_le_left ih (show 0 ≤ a by grind)
          rw [hy]; grind
      have h1 := ht.mul_const (a - 1)
      have e : (a - 1) * 0 = 0 := by grind
      rw [e] at h1
      exact not_tends_zero hM (fun N => ⟨N, Nat.le_refl N, key N⟩) h1
    · intro hc
      -- while the actuator saturates, the state falls by at least the gap g
      have hg : 0 < M - (a - 1) * y 0 := by grind
      have key : ∀ k, (∃ j, j ≤ k ∧ y j = 0) ∨
          (0 ≤ y k ∧ y k ≤ y 0 - k * (M - (a - 1) * y 0)) := by
        intro k
        induction k with
        | zero => exact .inr ⟨h0, by simp; grind⟩
        | succ k ih =>
          rcases ih with ⟨j, hj, h1⟩ | ⟨h1, h2⟩
          · exact .inl ⟨j, by omega, h1⟩
          · have h3 := hy k
            have h4 := Rat.mul_nonneg (show 0 ≤ a by grind) h1
            by_cases hs : a * y k ≤ M
            · refine .inl ⟨k + 1, Nat.le_refl _, ?_⟩
              rw [h3, sat_inside (by grind) (by grind)]; grind
            · have h5 : sat M (-(a * y k)) = -M := by unfold sat; grind
              rw [h5] at h3
              refine .inr ⟨by grind, ?_⟩
              have h6 := Rat.mul_nonneg (Rat.natCast_nonneg (a := k)) (Rat.le_of_lt hg)
              have h7 := mul_le_left (show y k ≤ y 0 by grind) (show 0 ≤ a - 1 by grind)
              have h8 : ((1 : Nat) : Rat) = 1 := rfl
              rw [h3, Rat.natCast_add, h8]; grind
      obtain ⟨k, hk⟩ := exists_nat_gt (y 0 / (M - (a - 1) * y 0))
      rw [Rat.div_lt_iff hg] at hk
      rcases key k with ⟨j, _, hj⟩ | ⟨h1, h2⟩
      · refine Tends.of_shift (k := j) ((tends_const 0).congr fun i => ?_)
        induction i with
        | zero => rw [Nat.zero_add]; exact hj.symm
        | succ i ih =>
          have h1 := hy (i + j)
          rw [← ih] at h1
          rw [show i + 1 + j = i + j + 1 by omega, h1, sat_inside (by grind) (by grind)]; grind
      · grind
  by_cases h0 : 0 ≤ x 0
  · rw [pos x hx h0]
    have := Rat.mul_nonneg (show 0 ≤ a - 1 by grind) h0
    exact ⟨fun h => ⟨by grind, h⟩, fun h => h.2⟩
  · have h1 := pos (fun k => -x k) (fun k => by
      show -x (k + 1) = a * -x k + sat M (-(a * -x k))
      have e : -(a * -x k) = -(-(a * x k)) := by grind
      rw [hx, e, sat_neg (Rat.le_of_lt hM)]; grind) (by grind)
    have h2 : Tends x 0 ↔ Tends (fun k => -x k) 0 := by
      have e : (-1 : Rat) * 0 = 0 := by grind
      constructor <;> intro h <;> have h3 := h.mul_const (-1) <;> rw [e] at h3 <;> exact h3.congr fun k => by grind
    rw [h2, h1]
    have := Rat.mul_nonneg (show 0 ≤ a - 1 by grind) (show 0 ≤ -x 0 by grind)
    exact ⟨fun h => ⟨by grind, by grind⟩, fun h => by grind⟩

end ControlWaterbed
