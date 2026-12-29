import Transfer.Source.Current
import Transfer.Source.LinAlg
/-
Linear response of a network with terminals: Onsager reciprocity, positivity, and the Hodge decomposition.
-/
namespace EqTransport

/-! ### Fluxes and responses -/

section Response
variable {n : Nat}

/-- Jumps per unit of time in a steady state: nonnegative, undoable, and balanced at every state. -/
structure IsFlux (f : Grid n n) : Prop where
  nonneg : ∀ i j, 0 ≤ f i j
  undo : ∀ i j, 0 < f i j → 0 < f j i
  even : ∀ i, sum (f i) = sum fun j => f j i

/-- Flux of a steady state. -/
def flux (w : Grid n n) (p : Vec n) : Grid n n := fun i j => p i * w i j

theorem flux_pos {w : Grid n n} {p : Vec n} (hp : ∀ i, 0 < p i) {i j : Fin n} : 0 < flux w p i j ↔ 0 < w i j := by
  unfold flux
  refine ⟨fun h => ?_, fun h => Rat.mul_pos (hp i) h⟩
  apply Rat.not_le.1
  intro h1
  have := mul_le_left h1 (Rat.le_of_lt (hp i))
  grind

theorem flux_isFlux {w : Grid n n} (hw : IsRates w) {p : Vec n} (hp : ∀ i, 0 < p i) (hs : Stationary w p) :
    IsFlux (flux w p) :=
  ⟨fun i j => Rat.mul_nonneg (Rat.le_of_lt (hp i)) (hw.nonneg i j),
   fun i j h => (flux_pos hp).2 (hw.undo i j ((flux_pos hp).1 h)),
   fun i => by unfold flux; rw [mul_sum, hs i]⟩

/-- Net current out of `i` when the population of every state `j` is raised by the factor `1 + x j`. -/
def respond (f : Grid n n) (x : Vec n) (i : Fin n) : Rat := sum fun j => f i j * x i - f j i * x j

/-- This is the exact change of the net currents, not only to first order. -/
theorem respond_current {w : Grid n n} {p : Vec n} (hs : Stationary w p) (x : Vec n) (i : Fin n) :
    sum (current w (fun j => p j * (1 + x j)) i) = respond (flux w p) x i := by
  have h := stationary_iff_kirchhoff.1 hs i
  have e : sum (current w (fun j => p j * (1 + x j)) i) = sum (current w p i) + respond (flux w p) x i := by
    unfold respond; rw [← sum_add]
    exact sum_congr fun j => by unfold current flux; grind
  rw [e, h]; grind

theorem respond_add (f : Grid n n) (x y : Vec n) (i : Fin n) :
    respond f (fun j => x j + y j) i = respond f x i + respond f y i := by
  unfold respond; rw [← sum_add]; exact sum_congr fun j => by grind

theorem respond_sub (f : Grid n n) (x y : Vec n) (i : Fin n) :
    respond f (fun j => x j - y j) i = respond f x i - respond f y i := by
  unfold respond; rw [← sum_sub]; exact sum_congr fun j => by grind

theorem respond_const {f : Grid n n} (hf : IsFlux f) (c : Rat) (i : Fin n) : respond f (fun _ => c) i = 0 := by
  unfold respond; rw [sum_sub, sum_mul, sum_mul, hf.even i]; grind

/-- What leaves some states enters others. -/
theorem respond_total (f : Grid n n) (x : Vec n) : sum (respond f x) = 0 := by
  unfold respond
  rw [show (fun i => sum fun j => f i j * x i - f j i * x j) =
    fun i => (sum fun j => f i j * x i) - sum fun j => f j i * x j from funext fun i => sum_sub _ _,
    sum_sub, sum_comm fun i j => f j i * x j]
  grind

/-- Power spent by a deviation: half the sum of flux times squared difference. -/
def power (f : Grid n n) (x : Vec n) : Rat :=
  1 / 2 * sum fun i => sum fun j => f i j * ((x i - x j) * (x i - x j))

theorem power_nonneg {f : Grid n n} (hf : IsFlux f) (x : Vec n) : 0 ≤ power f x :=
  Rat.mul_nonneg (by grind) (sum_nonneg fun i => sum_nonneg fun j => Rat.mul_nonneg (hf.nonneg i j) (sq_nonneg _))

/-- **The response is dissipative**, balanced or not. -/
theorem dot_respond {f : Grid n n} (hf : IsFlux f) (x : Vec n) : dot x (respond f x) = power f x := by
  have h1 : dot x (respond f x) = (sum fun i => sum fun j => f i j * (x i * x i)) -
      sum fun i => sum fun j => f i j * (x i * x j) := by
    rw [sum_comm fun i j => f i j * (x i * x j), ← sum_sub]
    refine sum_congr fun i => ?_
    unfold respond; rw [← mul_sum, ← sum_sub]; exact sum_congr fun j => by grind
  have h2 : (sum fun i => sum fun j => f i j * (x j * x j)) = sum fun i => sum fun j => f i j * (x i * x i) := by
    rw [sum_comm]
    refine sum_congr fun i => ?_
    rw [sum_mul, sum_mul, hf.even i]
  have h3 : (sum fun i => sum fun j => f i j * ((x i - x j) * (x i - x j))) =
      ((sum fun i => sum fun j => f i j * (x i * x i)) + sum fun i => sum fun j => f i j * (x j * x j)) -
        2 * sum fun i => sum fun j => f i j * (x i * x j) := by
    rw [← mul_sum, ← sum_add, ← sum_sub]
    refine sum_congr fun i => ?_
    rw [← mul_sum, ← sum_add, ← sum_sub]
    exact sum_congr fun j => by grind
  unfold power; rw [h1, h3, h2]; grind

/-- In a connected network only constant deviations spend no power. -/
theorem power_zero {f : Grid n n} (hf : IsFlux f) (hc : Connected (Link f)) {x : Vec n} (h : power f x = 0)
    (i j : Fin n) : x i = x j := by
  have h0 : (sum fun i => sum fun j => f i j * ((x i - x j) * (x i - x j))) = 0 := by unfold power at h; grind
  have hn : ∀ i j, 0 ≤ f i j * ((x i - x j) * (x i - x j)) := fun i j =>
    Rat.mul_nonneg (hf.nonneg i j) (sq_nonneg _)
  exact hc.closed (S := fun k => x i = x k) (fun a b ha hab => by
    have h1 := sum_eq_zero (hn a) (sum_eq_zero (fun i => sum_nonneg (hn i)) h0 a) b
    rcases Rat.mul_eq_zero.1 h1 with h2 | h2
    · unfold Link at hab; rw [h2] at hab; exact absurd hab (by decide)
    · rcases Rat.mul_eq_zero.1 h2 with h3 | h3 <;> grind) (a := i) rfl j

/-! ### Terminals -/

/-- `x` takes the values `g` at the terminals `T`, and no net current leaves any other state. -/
structure Extends (f : Grid n n) (T : Fin n → Prop) (g x : Vec n) : Prop where
  fixed : ∀ i, T i → x i = g i
  free : ∀ i, ¬ T i → respond f x i = 0

theorem dirichlet_unique {f : Grid n n} (hf : IsFlux f) (hc : Connected (Link f)) {T : Fin n → Prop} {r : Fin n}
    (hr : T r) {x y : Vec n} (h1 : ∀ i, T i → x i = y i) (h2 : ∀ i, ¬ T i → respond f x i = respond f y i)
    (i : Fin n) : x i = y i := by
  have h3 : dot (fun i => x i - y i) (respond f fun i => x i - y i) = 0 := by
    refine (sum_congr fun i => ?_).trans sum_zero
    simp only
    by_cases hi : T i
    · rw [h1 i hi]; grind
    · rw [respond_sub, h2 i hi]; grind
  rw [dot_respond hf] at h3
  have h4 := power_zero hf hc h3 i r
  have h5 := h1 r hr
  grind

/-- **Every boundary problem has a solution** in fractions, for driven networks as well. -/
theorem dirichlet_exists {f : Grid n n} (hf : IsFlux f) (hc : Connected (Link f)) {T : Fin n → Prop} {r : Fin n}
    (hr : T r) (g b : Vec n) : ∃ x : Vec n, (∀ i, T i → x i = g i) ∧ ∀ i, ¬ T i → respond f x i = b i := by
  classical
  let K : Fin n → Fin n → Rat := fun i j => (if j = i then sum (f i) else 0) - f j i
  have hK : ∀ x i, act K x i = respond f x i := by
    intro x i
    unfold act respond
    rw [sum_sub, sum_mul, ← sum_ite_eq i fun j => sum (f i) * x j, ← sum_sub]
    exact sum_congr fun j => by simp only [K]; split <;> grind
  let M : Fin n → Fin n → Rat := fun i j => if T i then (if j = i then 1 else 0) else if T j then 0 else K i j
  let mask : Vec n → Vec n := fun y j => if T j then 0 else y j
  have hMt : ∀ y i, T i → act M y i = y i := by
    intro y i hi
    rw [← sum_ite_eq i y]
    exact sum_congr fun j => by simp only [M]; rw [ite_eq_left hi]; split <;> grind
  have hMf : ∀ y i, ¬ T i → act M y i = respond f (mask y) i := by
    intro y i hi
    rw [← hK]
    exact sum_congr fun j => by simp only [M, mask]; rw [ite_eq_right hi]; split <;> grind
  have hd : Definite M := by
    intro y hy
    have e : dot y (act M y) = (sum fun i => if T i then y i * y i else 0) + power f (mask y) := by
      rw [← dot_respond hf]; unfold dot; rw [← sum_add]
      refine sum_congr fun i => ?_
      by_cases hi : T i
      · rw [hMt y i hi, ite_eq_left hi]; simp only [mask]; rw [ite_eq_left hi]; grind
      · rw [hMf y i hi, ite_eq_right hi]
        have : mask y i = y i := ite_eq_right hi
        rw [this]; grind
    have h1 : ∀ i, 0 ≤ if T i then y i * y i else 0 := fun i => by
      split
      · exact sq_nonneg _
      · exact Rat.le_refl
    have h2 := sum_nonneg h1
    have h3 := power_nonneg hf (mask y)
    rw [e]
    apply Classical.byContradiction
    intro hn
    have h4 : (sum fun i => if T i then y i * y i else 0) = 0 := by grind
    have h5 : power f (mask y) = 0 := by grind
    obtain ⟨i, hi⟩ := hy
    apply hi
    by_cases ht : T i
    · have := sum_eq_zero h1 h4 i
      rw [ite_eq_left ht] at this
      rcases Rat.mul_eq_zero.1 this with h6 | h6 <;> exact h6
    · have h6 := power_zero hf hc h5 i r
      have h7 : mask y i = y i := ite_eq_right ht
      have h8 : mask y r = 0 := ite_eq_left hr
      rw [← h7, h6, h8]
  let g0 : Vec n := fun j => if T j then g j else 0
  obtain ⟨y, hy⟩ := hd.solve fun i => if T i then 0 else b i - respond f g0 i
  have hy0 : ∀ i, T i → y i = 0 := fun i hi => by
    have := hy i; rw [hMt y i hi, ite_eq_left hi] at this; exact this
  refine ⟨fun i => g0 i + mask y i, fun i hi => ?_, fun i hi => ?_⟩
  · have h1 : g0 i = g i := ite_eq_left hi
    have h2 : mask y i = 0 := ite_eq_left hi
    show g0 i + mask y i = g i
    rw [h1, h2]; grind
  · have h1 := hy i
    rw [hMf y i hi, ite_eq_right hi] at h1
    rw [respond_add, h1]; grind

/-- Indicator of one state. -/
def spike (b i : Fin n) : Rat := if i = b then 1 else 0

/-- `X b` is the network's answer to a unit deviation at terminal `b`. -/
def IsAnswer (f : Grid n n) (T : Fin n → Prop) (X : Fin n → Vec n) : Prop := ∀ b, T b → Extends f T (spike b) (X b)

/-- **Transport matrix:** current out of terminal `a` per unit deviation at terminal `b`. -/
def transport (f : Grid n n) (X : Fin n → Vec n) (a b : Fin n) : Rat := respond f (X b) a

theorem answer_exists {f : Grid n n} (hf : IsFlux f) (hc : Connected (Link f)) {T : Fin n → Prop} {r : Fin n}
    (hr : T r) : ∃ X, IsAnswer f T X := by
  have h : ∀ b, ∃ x, Extends f T (spike b) x := fun b => by
    obtain ⟨x, h1, h2⟩ := dirichlet_exists hf hc hr (spike b) fun _ => 0
    exact ⟨x, h1, h2⟩
  exact ⟨fun b => Classical.choose (h b), fun b _ => Classical.choose_spec (h b)⟩

theorem respond_combine (f : Grid n n) (c : Vec n) (X : Fin n → Vec n) (i : Fin n) :
    respond f (fun j => sum fun b => c b * X b j) i = sum fun b => c b * respond f (X b) i := by
  unfold respond
  rw [show (fun b => c b * sum fun j => f i j * X b i - f j i * X b j) =
    fun b => sum fun j => c b * (f i j * X b i - f j i * X b j) from funext fun b => (mul_sum _ _).symm, sum_comm]
  refine sum_congr fun j => ?_
  rw [← mul_sum, ← mul_sum, ← sum_sub]
  exact sum_congr fun b => by grind

open Classical in
/-- **The matrix describes every experiment:** the currents for any terminal values follow by summation. -/
theorem transport_linear {f : Grid n n} (hf : IsFlux f) (hc : Connected (Link f)) {T : Fin n → Prop} {r : Fin n}
    (hr : T r) {X : Fin n → Vec n} (hX : IsAnswer f T X) {g x : Vec n} (hx : Extends f T g x) (a : Fin n) :
    respond f x a = sum fun b => if T b then transport f X a b * g b else 0 := by
  let c : Vec n := fun b => if T b then g b else 0
  have h := dirichlet_unique hf hc hr (x := x) (y := fun j => sum fun b => c b * X b j)
    (fun i hi => by
      rw [hx.fixed i hi]
      have h1 : c i = g i := ite_eq_left hi
      rw [← h1, ← sum_ite_eq i c]
      refine sum_congr fun b => ?_
      by_cases hb : T b
      · rw [(hX b hb).fixed i hi]
        by_cases h2 : b = i
        · subst h2; rw [ite_eq_left rfl]; unfold spike; rw [ite_eq_left rfl]; grind
        · rw [ite_eq_right h2]; unfold spike; rw [ite_eq_right fun e => h2 e.symm]; grind
      · have h3 : c b = 0 := ite_eq_right hb
        rw [h3]; split <;> grind)
    (fun i hi => by
      rw [hx.free i hi, respond_combine, ← sum_zero (n := n)]
      refine sum_congr fun b => ?_
      by_cases hb : T b
      · rw [(hX b hb).free i hi]; grind
      · have h3 : c b = 0 := ite_eq_right hb
        rw [h3]; grind)
  rw [show x = fun j => sum fun b => c b * X b j from funext h, respond_combine]
  refine sum_congr fun b => ?_
  by_cases hb : T b
  · rw [ite_eq_left hb]; show c b * _ = _
    rw [show c b = g b from ite_eq_left hb]; unfold transport; grind
  · rw [ite_eq_right hb]; show c b * _ = _
    rw [show c b = 0 from ite_eq_right hb]; grind

theorem dot_spike (b : Fin n) (y : Vec n) : dot (spike b) y = y b := by
  unfold dot; rw [← sum_ite_eq b y]; exact sum_congr fun i => by unfold spike; split <;> grind

/-- Pairing an extension with a response reads off the terminal currents. -/
theorem dot_answer {f : Grid n n} {T : Fin n → Prop} {X : Fin n → Vec n} (hX : IsAnswer f T X) {a b : Fin n}
    (ha : T a) (hb : T b) : dot (X a) (respond f (X b)) = transport f X a b := by
  rw [← show dot (spike a) (respond f (X b)) = transport f X a b from dot_spike a _]
  refine sum_congr fun i => ?_
  by_cases hi : T i
  · rw [(hX a ha).fixed i hi]
  · rw [(hX b hb).free i hi]; grind

/-- Without drive the response is a symmetric operation. -/
theorem respond_symm {f : Grid n n} (hs : ∀ i j, f i j = f j i) (x y : Vec n) :
    dot x (respond f y) = dot y (respond f x) := by
  have h : ∀ x y : Vec n, dot x (respond f y) = (sum fun i => sum fun j => f i j * (x i * y i)) -
      sum fun i => sum fun j => f i j * (x i * y j) := by
    intro x y
    rw [← sum_sub]
    refine sum_congr fun i => ?_
    unfold respond; rw [← mul_sum, ← sum_sub]; exact sum_congr fun j => by rw [hs j i]; grind
  rw [h x y, h y x, sum_comm fun i j => f i j * (y i * x j)]
  congr 1
  · exact sum_congr fun i => sum_congr fun j => by grind
  · exact sum_congr fun i => sum_congr fun j => by rw [hs j i]; grind

/-- **Onsager reciprocity.** At detailed balance the transport matrix between any terminals is symmetric. -/
theorem reciprocity {f : Grid n n} (hs : ∀ i j, f i j = f j i) {T : Fin n → Prop} {X : Fin n → Vec n}
    (hX : IsAnswer f T X) {a b : Fin n} (ha : T a) (hb : T b) : transport f X a b = transport f X b a := by
  rw [← dot_answer hX ha hb, respond_symm hs, dot_answer hX hb ha]

open Classical in
/-- **Positivity.** For terminal values `g` the transport matrix gives the power, which is never negative. Detailed
balance is not needed. -/
theorem transport_power {f : Grid n n} (hf : IsFlux f) (hc : Connected (Link f)) {T : Fin n → Prop} {r : Fin n}
    (hr : T r) {X : Fin n → Vec n} (hX : IsAnswer f T X) {g x : Vec n} (hx : Extends f T g x) :
    (sum fun a => sum fun b => if T a ∧ T b then g a * transport f X a b * g b else 0) = power f x := by
  rw [← dot_respond hf]
  refine sum_congr fun a => ?_
  by_cases ha : T a
  · rw [transport_linear hf hc hr hX hx a, hx.fixed a ha, ← mul_sum]
    refine sum_congr fun b => ?_
    by_cases hb : T b
    · rw [ite_eq_left ⟨ha, hb⟩, ite_eq_left hb]; grind
    · rw [ite_eq_right fun h => hb h.2, ite_eq_right hb]; grind
  · rw [hx.free a ha]
    refine Eq.trans ((sum_congr fun b => ?_).trans sum_zero) (by grind)
    rw [ite_eq_right fun h => ha h.1]

/-- **Two terminals are always reciprocal**, driven or not. -/
theorem two_terminals {f : Grid n n} (hf : IsFlux f) (hc : Connected (Link f)) {a b : Fin n} (hab : a ≠ b)
    {X : Fin n → Vec n} (hX : IsAnswer f (fun i => i = a ∨ i = b) X) :
    transport f X a b = transport f X b a := by
  have ha := hX a (.inl rfl)
  have hb := hX b (.inr rfl)
  -- nothing is lost between the terminals
  have h1 : transport f X a b + transport f X b b = 0 := by
    have h2 := respond_total f (X b)
    rw [← h2]
    unfold transport
    rw [← dot_spike a (respond f (X b)), ← dot_spike b (respond f (X b)), ← dot_add_left]
    refine sum_congr fun i => ?_
    show (spike a i + spike b i) * respond f (X b) i = respond f (X b) i
    by_cases h3 : i = a
    · subst h3; unfold spike; rw [ite_eq_left rfl, ite_eq_right hab]; grind
    · by_cases h4 : i = b
      · subst h4; unfold spike; rw [ite_eq_left rfl, ite_eq_right h3]; grind
      · rw [hb.free i (by simp [h3, h4])]; grind
  -- equal deviations at both terminals drive nothing
  have h5 : respond f (X a) b + respond f (X b) b = 0 := by
    rw [← respond_add]
    have h6 := dirichlet_unique hf hc (T := fun i => i = a ∨ i = b) (r := a) (.inl rfl)
      (x := fun i => X a i + X b i) (y := fun _ => 1)
      (fun i hi => by
        rw [ha.fixed i hi, hb.fixed i hi]
        unfold spike
        rcases hi with rfl | rfl
        · rw [ite_eq_left rfl, ite_eq_right hab]; grind
        · rw [ite_eq_left rfl, ite_eq_right fun e => hab e.symm]; grind)
      (fun i hi => by rw [respond_add, ha.free i hi, hb.free i hi, respond_const hf]; grind)
    rw [show (fun i => X a i + X b i) = fun _ => (1 : Rat) from funext h6, respond_const hf]
  unfold transport at h1 ⊢; grind

/-- With every state a terminal, the off-diagonal entry is minus the flux in the opposite direction. -/
theorem transport_all {f : Grid n n} {X : Fin n → Vec n} (hX : IsAnswer f (fun _ => True) X) {a b : Fin n}
    (hab : a ≠ b) : transport f X a b = -f b a := by
  have h : X b = spike b := funext fun i => (hX b trivial).fixed i trivial
  unfold transport respond
  rw [h, ← sum_ite_eq b fun j => -f j a]
  refine sum_congr fun j => ?_
  unfold spike
  rw [ite_eq_right hab]
  by_cases hj : j = b
  · rw [ite_eq_left hj, ite_eq_left hj]; grind
  · rw [ite_eq_right hj, ite_eq_right hj]; grind

/-- **Reciprocity of the full matrix is detailed balance.** -/
theorem reciprocity_iff_balanced {w : Grid n n} {p : Vec n} {X : Fin n → Vec n}
    (hX : IsAnswer (flux w p) (fun _ => True) X) :
    (∀ a b, transport (flux w p) X a b = transport (flux w p) X b a) ↔ Balanced w p := by
  constructor
  · intro h a b
    by_cases hab : a = b
    · subst hab; rfl
    · have := h a b
      rw [transport_all hX hab, transport_all hX fun e => hab e.symm] at this
      unfold flux at this; grind
  · intro h a b
    exact reciprocity (fun i j => h i j) hX trivial trivial

/-- **Hiding one state (Schur complement).** Every hidden path `b -> k -> a` adds its flux through `k`. -/
theorem hide_one {f : Grid n n} {k : Fin n} (hself : f k k = 0) (hk : 0 < sum (f k)) {X : Fin n → Vec n}
    (hX : IsAnswer f (fun i => i ≠ k) X) {a b : Fin n} (ha : a ≠ k) (hb : b ≠ k) (hab : a ≠ b) :
    transport f X a b = -(f b a + f b k * f k a / sum (f k)) := by
  have h := hX b hb
  have hx : ∀ i, i ≠ k → X b i = spike b i := fun i hi => h.fixed i hi
  -- value at the hidden state
  have h1 : sum (f k) * X b k = f b k := by
    have h2 := h.free k (by simp)
    unfold respond at h2
    rw [sum_sub, sum_mul] at h2
    have h3 : (sum fun j => f j k * X b j) = f b k := by
      rw [← sum_ite_eq b fun j => f j k]
      refine sum_congr fun j => ?_
      by_cases hj : j = k
      · subst hj; rw [hself, ite_eq_right fun e => hb e.symm]; grind
      · rw [hx j hj]; unfold spike; split <;> grind
    grind
  have h4 : X b k = f b k / sum (f k) := by grind
  unfold transport respond
  have h5 : X b a = 0 := by rw [hx a ha]; exact ite_eq_right hab
  rw [h5]
  have h6 : (sum fun j => f a j * 0 - f j a * X b j) =
      (sum fun j => if j = b then -f j a else 0) + sum fun j => if j = k then -(f j a * X b j) else 0 := by
    rw [← sum_add]
    refine sum_congr fun j => ?_
    by_cases hj : j = k
    · subst hj; rw [ite_eq_left rfl, ite_eq_right fun e => hb e.symm]; grind
    · rw [ite_eq_right hj, hx j hj]; unfold spike; split <;> grind
  rw [h6, sum_ite_eq, sum_ite_eq, h4]; grind

end Response

/-! ### Gradient and circulation -/

section Hodge
variable {n : Nat}

/-- Inner product of two flows. -/
def pair (J K : Grid n n) : Rat := cost J K

/-- **Summation by parts.** -/
theorem pair_gradient (q : Vec n) {C : Grid n n} (hC : ∀ i j, C i j = -C j i) :
    pair (fun i j => q j - q i) C = -2 * dot q fun i => sum (C i) := by
  have h1 : (sum fun i => sum fun j => q i * C i j) = dot q fun i => sum (C i) :=
    sum_congr fun i => mul_sum _ _
  have h2 : (sum fun i => sum fun j => q j * C i j) = -dot q fun i => sum (C i) := by
    rw [sum_comm, ← h1, ← sum_neg]
    refine sum_congr fun i => ?_
    rw [← sum_neg]; exact sum_congr fun j => by rw [hC j i]; grind
  unfold pair cost
  rw [show (sum fun i => sum fun j => (q j - q i) * C i j) =
    (sum fun i => sum fun j => q j * C i j) - sum fun i => sum fun j => q i * C i j by
      rw [← sum_sub]; refine sum_congr fun i => ?_
      rw [← sum_sub]; exact sum_congr fun j => by grind, h1, h2]
  grind

/-- **Circulation is orthogonal to every gradient**, and only circulation is. -/
theorem kirchhoff_iff_orthogonal {C : Grid n n} (hC : ∀ i j, C i j = -C j i) :
    (∀ i, sum (C i) = 0) ↔ ∀ q : Vec n, pair (fun i j => q j - q i) C = 0 := by
  constructor
  · intro h q
    rw [pair_gradient q hC, show (fun i => sum (C i)) = fun _ => (0 : Rat) from funext h]
    have : dot q (fun _ => 0) = 0 := (sum_congr fun i => Rat.mul_zero _).trans sum_zero
    rw [this]; grind
  · intro h i
    have h1 := h (spike i)
    rw [pair_gradient _ hC, dot_spike] at h1; grind

/-- **A flow is a gradient iff it is orthogonal to all circulation** on the same graph. -/
theorem gradient_iff_orthogonal {E : Fin n → Fin n → Prop} (hE : ∀ i j, E i j → E j i) {J : Grid n n}
    (hJ : ∀ i j, J i j = -J j i) :
    (∃ q : Vec n, ∀ i j, E i j → J i j = q j - q i) ↔
      ∀ C : Grid n n, (∀ i j, C i j = -C j i) → (∀ i j, C i j ≠ 0 → E i j) → (∀ i, sum (C i) = 0) →
        pair J C = 0 := by
  constructor
  · rintro ⟨q, hq⟩ C h1 h2 h3
    rw [← (kirchhoff_iff_orthogonal h1).1 h3 q]
    refine sum_congr fun i => sum_congr fun j => ?_
    by_cases h : C i j = 0
    · rw [h]; grind
    · simp only; rw [hq i j (h2 i j h)]
  · intro h
    refine (gradient_iff_cycles hE fun i j _ => by rw [hJ j i]).2 fun a l ⟨hl, hd, _⟩ => ?_
    have h1 := h (cycleFlow a l) (cycleFlow_anti a l) (fun i j hne => by
      have hs := isWalk_iff_steps.1 hl
      rw [cycleFlow_eq hd] at hne
      by_cases h1 : (i, j) ∈ steps a (l ++ [a])
      · exact hs _ h1
      · by_cases h2 : (j, i) ∈ steps a (l ++ [a])
        · exact hE _ _ (hs _ h2)
        · rw [ite_eq_right h1, ite_eq_right h2] at hne; exact absurd (by grind) hne) (cycleFlow_kirchhoff a l)
    unfold pair at h1
    rw [cost_cycleFlow J hJ] at h1; grind

open Classical in
/-- Gradient of `q` on the edges of a graph. -/
noncomputable def grad (E : Fin n → Fin n → Prop) (q : Vec n) : Grid n n := fun i j => if E i j then q j - q i else 0

/-- **Helmholtz-Hodge decomposition.** On a connected graph every flow is a gradient plus a circulation, the two parts are
orthogonal, and their squares add up. -/
theorem hodge {E : Fin n → Fin n → Prop} (hE : ∀ i j, E i j → E j i) (hc : Connected E) {J : Grid n n}
    (hJ : ∀ i j, J i j = -J j i) (hJE : ∀ i j, J i j ≠ 0 → E i j) :
    ∃ (q : Vec n) (C : Grid n n), (∀ i j, J i j = grad E q i j + C i j) ∧ (∀ i j, C i j = -C j i) ∧
      (∀ i j, C i j ≠ 0 → E i j) ∧ (∀ i, sum (C i) = 0) ∧ pair (grad E q) C = 0 ∧
      pair J J = pair (grad E q) (grad E q) + pair C C := by
  classical
  by_cases hn : 0 < n
  · let c : Grid n n := fun i j => if E i j then 1 else 0
    have hcs : ∀ i j, c i j = c j i := fun i j => by
      by_cases h : E i j
      · simp only [c]; rw [ite_eq_left h, ite_eq_left (hE i j h)]
      · simp only [c]; rw [ite_eq_right h, ite_eq_right fun h' => h (hE j i h')]
    have hpos : ∀ i j, 0 < c i j ↔ E i j := fun i j => by
      simp only [c]; split
      · exact ⟨fun _ => by assumption, fun _ => by decide⟩
      · exact ⟨fun h => absurd h (by decide), fun h => absurd h (by assumption)⟩
    have hf : IsFlux c := ⟨fun i j => by simp only [c]; split <;> decide,
      fun i j h => by rw [← hcs i j]; exact h, fun i => sum_congr fun j => hcs i j⟩
    have hcc : Connected (Link c) := fun a b => (hc a b).imp id fun ⟨l, hl⟩ =>
      ⟨l, hl.mono fun i j h => (hpos i j).2 h⟩
    obtain ⟨q, -, hq⟩ := dirichlet_exists hf hcc (T := fun i => i = ⟨0, hn⟩) (r := ⟨0, hn⟩) rfl (fun _ => 0)
      fun i => -sum (J i)
    -- the equation at the last state follows from conservation
    have htot : sum (fun i => respond c q i + sum (J i)) = 0 := by
      rw [sum_add, respond_total]
      have h1 : (sum fun i => sum (J i)) = -sum fun i => sum (J i) := by
        conv => lhs; rw [sum_comm]
        rw [← sum_neg]
        refine sum_congr fun i => ?_
        rw [← sum_neg]; exact sum_congr fun j => hJ j i
      grind
    have hq' : ∀ i, respond c q i + sum (J i) = 0 := by
      intro i
      by_cases hi : i = ⟨0, hn⟩
      · subst hi
        rw [← htot, ← sum_ite_eq ⟨0, hn⟩ fun i => respond c q i + sum (J i)]
        refine sum_congr fun j => ?_
        by_cases hj : j = ⟨0, hn⟩
        · rw [ite_eq_left hj]
        · rw [ite_eq_right hj, hq j hj]; grind
      · rw [hq i hi]; grind
    have hg : ∀ i, sum (grad E q i) = -respond c q i := by
      intro i
      unfold respond; rw [← sum_neg]
      refine sum_congr fun j => ?_
      have := hcs j i
      rw [this]; unfold grad; simp only [c]; split <;> grind
    have hga : ∀ i j, grad E q i j = -grad E q j i := by
      intro i j
      unfold grad
      by_cases h : E i j
      · rw [ite_eq_left h, ite_eq_left (hE i j h)]; grind
      · rw [ite_eq_right h, ite_eq_right fun h' => h (hE j i h')]; grind
    have hCa : ∀ i j, J i j - grad E q i j = -(J j i - grad E q j i) := fun i j => by
      have := hJ i j; have := hga i j; grind
    have hCE : ∀ i j, J i j - grad E q i j ≠ 0 → E i j := fun i j hne => by
      by_cases h : J i j = 0
      · apply Classical.byContradiction
        intro hE'
        unfold grad at hne; rw [h, ite_eq_right hE'] at hne; exact hne (by grind)
      · exact hJE i j h
    have hCk : ∀ i, sum (fun j => J i j - grad E q i j) = 0 := fun i => by
      rw [sum_sub, hg]; have := hq' i; grind
    have horth : pair (grad E q) (fun i j => J i j - grad E q i j) = 0 := by
      rw [← (kirchhoff_iff_orthogonal hCa).1 hCk q]
      refine sum_congr fun i => sum_congr fun j => ?_
      simp only
      by_cases h : J i j - grad E q i j = 0
      · rw [h]; grind
      · have := hCE i j h
        have e : grad E q i j = q j - q i := ite_eq_left this
        rw [e]
    refine ⟨q, fun i j => J i j - grad E q i j, fun i j => by grind, hCa, hCE, hCk, horth, ?_⟩
    have h1 : pair J J = (pair (grad E q) (grad E q) + 2 * pair (grad E q) fun i j => J i j - grad E q i j) +
        pair (fun i j => J i j - grad E q i j) fun i j => J i j - grad E q i j := by
      unfold pair cost
      rw [← mul_sum, ← sum_add, ← sum_add]
      refine sum_congr fun i => ?_
      rw [← mul_sum, ← sum_add, ← sum_add]
      exact sum_congr fun j => by grind
    rw [h1, horth]; grind
  · refine ⟨fun _ => 0, fun _ _ => 0, fun i => absurd i.pos hn, fun i => absurd i.pos hn, fun i => absurd i.pos hn,
      fun i => absurd i.pos hn, ?_, ?_⟩ <;>
    · have : n = 0 := by omega
      subst this
      first
        | rfl
        | show (0 : Rat) = 0 + 0; grind

/-- The circulation part is unique, and so is the gradient part on the edges. -/
theorem hodge_unique {E : Fin n → Fin n → Prop} {q q' : Vec n} {C C' : Grid n n} (h : ∀ i j, C i j = -C j i)
    (h' : ∀ i j, C' i j = -C' j i) (hE : ∀ i j, C i j ≠ 0 → E i j) (hE' : ∀ i j, C' i j ≠ 0 → E i j)
    (hk : ∀ i, sum (C i) = 0) (hk' : ∀ i, sum (C' i) = 0)
    (e : ∀ i j, grad E q i j + C i j = grad E q' i j + C' i j) (i j : Fin n) : C i j = C' i j := by
  classical
  -- the difference is a gradient and a circulation, hence orthogonal to itself
  let D : Grid n n := fun i j => C i j - C' i j
  have hD : ∀ i j, D i j = -D j i := fun i j => by have := h i j; have := h' i j; simp only [D]; grind
  have hDk : ∀ i, sum (D i) = 0 := fun i => by
    show sum (fun j => C i j - C' i j) = 0
    rw [sum_sub, hk, hk']; grind
  have h0 : pair D D = 0 := by
    rw [← (kirchhoff_iff_orthogonal hD).1 hDk fun i => q' i - q i]
    refine sum_congr fun i => sum_congr fun j => ?_
    by_cases h1 : E i j
    · have h2 := e i j
      unfold grad at h2
      rw [ite_eq_left h1, ite_eq_left h1] at h2
      have : D i j = q' j - q j - (q' i - q i) := by simp only [D]; grind
      simp only [← this]
    · have h2 : C i j = 0 := Classical.byContradiction fun h2 => h1 (hE i j h2)
      have h3 : C' i j = 0 := Classical.byContradiction fun h3 => h1 (hE' i j h3)
      have : D i j = 0 := by simp only [D]; rw [h2, h3]; grind
      rw [this]; grind
  have h1 := sum_eq_zero (fun i => sum_nonneg fun j => sq_nonneg (D i j)) h0 i
  have h2 := sum_eq_zero (fun j => sq_nonneg (D i j)) h1 j
  have h3 : D i j = 0 := by rcases Rat.mul_eq_zero.1 h2 with h3 | h3 <;> exact h3
  simp only [D] at h3; grind

end Hodge

end EqTransport
