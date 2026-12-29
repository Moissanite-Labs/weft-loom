import RigidityCollapse.Definite
/-
A column of rigid links with rotational springs at the joints, under an axial load `P`.
Exact buckling loads, the effect of an imperfection, finite rotations, and the identity that makes buckling a
case of compressive prestress.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

section Column
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- `x j` is the lateral position of joint `j`. The column has `n + 1` links and its two ends are held. -/
def Held (n : Nat) (x : Nat → K) : Prop := x 0 = 0 ∧ x (n + 1) = 0

/-- Sum of the squared second differences at the `n` inner joints. -/
def bending (n : Nat) (x : Nat → K) : K :=
  sum fun j : Fin n => (x (j + 2) - 2 * x (j + 1) + x j) * (x (j + 2) - 2 * x (j + 1) + x j)

/-- Sum of the squared first differences of the `n + 1` links. -/
def slope (n : Nat) (x : Nat → K) : K := sum fun j : Fin (n + 1) => (x (j + 1) - x j) * (x (j + 1) - x j)

/-- Second-order energy: spring stiffness `k`, link length `L`, load `P`, stress-free shape `z`. A joint turns by
`(second difference) / L`; the load sinks by `slope / (2 L)`. -/
def column (k L P : K) (n : Nat) (z x : Nat → K) : K :=
  k / (2 * (L * L)) * bending n (fun j => x j - z j) - P / (2 * L) * slope n x

/-- The straight column. -/
def straight : Nat → K := fun _ => 0

theorem column_straight (k L P : K) (n : Nat) (x : Nat → K) :
    column k L P n straight x = k / (2 * (L * L)) * bending n x - P / (2 * L) * slope n x := by
  unfold column; rw [show (fun j => x j - straight j) = x from funext fun j => by unfold straight; grind]

theorem bending_smul (n : Nat) (t : K) (x : Nat → K) : bending n (fun j => t * x j) = t * t * bending n x := by
  unfold bending; rw [← mul_sum]; exact sum_congr fun j => by grind
theorem slope_smul (n : Nat) (t : K) (x : Nat → K) : slope n (fun j => t * x j) = t * t * slope n x := by
  unfold slope; rw [← mul_sum]; exact sum_congr fun j => by grind

theorem column_smul (k L P : K) (n : Nat) (t : K) (x : Nat → K) :
    column k L P n straight (fun j => t * x j) = t * t * column k L P n straight x := by
  rw [column_straight, column_straight, bending_smul, slope_smul]; grind

/-- A held column that is not straight has a sloping link. -/
theorem slope_pos {n : Nat} {x : Nat → K} (h : Held n x) (ne : ∃ j, j ≤ n ∧ x j ≠ 0) : 0 < slope n x := by
  have nn := sum_nonneg fun j : Fin (n + 1) => sq_nonneg (x (j + 1) - x j)
  by_cases e : slope n x = 0
  · exfalso
    obtain ⟨j, jn, hj⟩ := ne
    have all := (sum_eq_zero_iff fun j : Fin (n + 1) => sq_nonneg (x (j + 1) - x j)).1 e
    have z : ∀ j, j ≤ n → x j = 0 := by
      intro j
      induction j with
      | zero => intro _; exact h.1
      | succ j ih =>
        intro l
        have := all ⟨j, by omega⟩
        have := ih (by omega)
        have : x (j + 1) - x j = 0 := Classical.byContradiction fun k => by have := sq_pos k; grind
        grind
    exact hj (z j jn)
  · unfold slope at *; grind

/-- More load, less energy. -/
theorem column_antitone {k L P Q : K} (hL : 0 < L) {n : Nat} {x : Nat → K} (h : Held n x)
    (ne : ∃ j, j ≤ n ∧ x j ≠ 0) (PQ : P < Q) : column k L Q n straight x < column k L P n straight x := by
  have := mul_pos (div_pos (show 0 < Q - P by grind) (show 0 < 2 * L by grind)) (slope_pos h ne)
  rw [column_straight, column_straight]; grind

/-- **The critical load is exact.** Suppose that at the load `Pc` no held shape has negative energy and one bent
shape has energy zero. Below `Pc` every bent shape costs energy. Above `Pc` that shape releases energy at every
amplitude. Any number of links. -/
theorem threshold_exact {k L Pc : K} (hL : 0 < L) {n : Nat}
    (floor : ∀ x, Held n x → 0 ≤ column k L Pc n straight x) {y : Nat → K} (hy : Held n y)
    (ne : ∃ j, j ≤ n ∧ y j ≠ 0) (null : column k L Pc n straight y = 0) (P : K) :
    (P < Pc → ∀ x, Held n x → (∃ j, j ≤ n ∧ x j ≠ 0) → 0 < column k L P n straight x) ∧
    (Pc < P → ∀ t, t ≠ 0 → column k L P n straight (fun j => t * y j) < 0) := by
  refine ⟨fun l x hx nx => ?_, fun l t ht => ?_⟩
  · have := column_antitone hL hx nx l (k := k); have := floor x hx; grind
  · have a := column_antitone hL hy ne l (k := k)
    rw [column_smul]
    have := mul_pos (sq_pos ht) (show 0 < -column k L P n straight y by grind)
    grind

/-! ### The stiffness matrix -/

/-- The shape that moves joint `i + 1` only. -/
def hinge (i : Nat) : Nat → K := fun j => if j = i + 1 then 1 else 0

/-- Stiffness matrix of the straight column in the lateral positions of its `n` inner joints. -/
def columnMatrix (k L P : K) (n : Nat) (i j : Fin n) : K :=
  k / (2 * (L * L)) * (sum fun b : Fin n => (hinge i (b + 2) - 2 * hinge i (b + 1) + hinge i b)
    * (hinge j (b + 2) - 2 * hinge j (b + 1) + hinge j b))
  - P / (2 * L) * sum fun b : Fin (n + 1) => (hinge i (b + 1) - hinge i b) * (hinge j (b + 1) - hinge j b)

/-- A sum of squares of linear forms, written with its Gram matrix. -/
theorem gram_form {β η : Type} [Enum β] [Enum η] (A : β → η → K) (y : η → K) :
    (sum fun b => (sum fun i => y i * A b i) * sum fun i => y i * A b i)
      = quad (fun i j => sum fun b => A b i * A b j) y := by
  unfold quad
  rw [sum_congr (f := fun b => (sum fun i => y i * A b i) * sum fun i => y i * A b i)
    (g := fun b => sum fun i => y i * A b i * sum fun j => y j * A b j) fun b => by rw [sum_mul], sum_comm]
  refine sum_congr fun i => ?_
  rw [sum_congr (f := fun j => (sum fun b => A b i * A b j) * y j) (g := fun j => sum fun b => A b i * (y j * A b j))
    fun j => by rw [← sum_mul]; exact sum_congr fun b => by grind, sum_comm, ← mul_sum]
  exact sum_congr fun b => by rw [mul_sum]; grind

/-- A held shape is a combination of the single-joint shapes. -/
theorem held_comb {n : Nat} {x : Nat → K} (h : Held n x) {j : Nat} (hj : j ≤ n + 1) :
    x j = sum fun i : Fin n => x (i + 1) * hinge i j := by
  unfold hinge
  by_cases r : 1 ≤ j ∧ j ≤ n
  · rw [sum_congr (g := fun i : Fin n => if i = ⟨j - 1, by omega⟩ then x (i + 1) else 0) fun i => by
      have : j = i.1 + 1 ↔ i = ⟨j - 1, by omega⟩ := ⟨fun e => Fin.ext (by simp; omega), fun e => by rw [e]; simp; omega⟩
      by_cases e : j = i.1 + 1
      · rw [ite_eq_left e, ite_eq_left (this.1 e)]; grind
      · rw [ite_eq_right e, ite_eq_right (fun q => e (this.2 q))]; grind,
      sum_ite_eq (⟨j - 1, by omega⟩ : Fin n) fun i => x (i + 1)]
    exact congrArg x (by simp; omega)
  · rw [sum_eq_zero fun i => by
      have := i.2
      rw [ite_eq_right (by omega)]; grind]
    rcases (show j = 0 ∨ j = n + 1 by omega) with e | e
    · rw [e]; exact h.1
    · rw [e]; exact h.2

/-- The energy of a held shape is the quadratic form of the stiffness matrix. -/
theorem column_matrix (k L P : K) {n : Nat} {x : Nat → K} (h : Held n x) :
    column k L P n straight x = quad (columnMatrix k L P n) fun i => x (i + 1) := by
  have b : bending n x = quad (fun i j : Fin n => sum fun b : Fin n =>
      (hinge i (b + 2) - 2 * hinge i (b + 1) + hinge i b) * (hinge j (b + 2) - 2 * hinge j (b + 1) + hinge j b))
      fun i => x (i + 1) := by
    rw [← gram_form]
    refine sum_congr fun b => ?_
    have := b.2
    have e : x (b + 2) - 2 * x (b + 1) + x b = sum fun i : Fin n =>
        x (i + 1) * (hinge i (b + 2) - 2 * hinge i (b + 1) + hinge i b) := by
      rw [held_comb h (j := b + 2) (by omega), held_comb h (j := b + 1) (by omega), held_comb h (j := b) (by omega),
        ← mul_sum, ← sum_sub, ← sum_add]
      exact sum_congr fun i => by grind
    rw [e]
  have s : slope n x = quad (fun i j : Fin n => sum fun b : Fin (n + 1) =>
      (hinge i (b + 1) - hinge i b) * (hinge j (b + 1) - hinge j b)) fun i => x (i + 1) := by
    rw [← gram_form]
    refine sum_congr fun b => ?_
    have := b.2
    have e : x (b + 1) - x b = sum fun i : Fin n => x (i + 1) * (hinge i (b + 1) - hinge i b) := by
      rw [held_comb h (j := b + 1) (by omega), held_comb h (j := b) (by omega), ← sum_sub]
      exact sum_congr fun i => by grind
    rw [e]
  rw [column_straight, b, s]
  unfold quad columnMatrix
  rw [← mul_sum, ← mul_sum, ← sum_sub]
  refine sum_congr fun i => ?_
  rw [show ∀ a b c d e : K, a * (e * b) - c * (e * d) = e * (a * b - c * d) from fun a b c d e => by grind,
    ← mul_sum, ← mul_sum, ← sum_sub]
  exact congrArg _ (sum_congr fun j => by grind)

/-! ### Two links -/

theorem two_link_energy {k L P : K} (hL : 0 < L) {x : Nat → K} (h : Held 1 x) :
    column k L P 1 straight x = (2 * k / L - P) / L * (x 1 * x 1) := by
  have h0 := h.1; have h2 : x 2 = 0 := h.2
  have : L ≠ 0 := by grind
  rw [column_straight]
  simp only [bending, slope, sum_fin_succ, sum_fin_zero, Fin.val_zero, Fin.val_succ, Nat.zero_add, h0, h2,
    show 0 + 1 + 1 = 2 from rfl]
  grind

/-- **Euler load of two links: `2 k / L`.** Below it the straight column is a strict minimum, above it a strict
maximum. -/
theorem two_link_threshold {k L P : K} (hL : 0 < L) {x : Nat → K} (h : Held 1 x) (ne : x 1 ≠ 0) :
    (P < 2 * k / L ↔ 0 < column k L P 1 straight x) ∧ (2 * k / L < P ↔ column k L P 1 straight x < 0) := by
  rw [two_link_energy hL h]
  have sq := sq_pos ne
  have key : ∀ c : K, c / L * (x 1 * x 1) = c * ((x 1 * x 1) / L) := fun c => by grind
  have q := div_pos sq hL
  rw [key]
  constructor <;> constructor <;> intro l
  · exact mul_pos (by grind) q
  · have := pos_of_mul_pos q (show 0 < x 1 * x 1 / L * (2 * k / L - P) by grind); grind
  · have := mul_pos (show 0 < P - 2 * k / L by grind) q; grind
  · have := pos_of_mul_pos q (show 0 < x 1 * x 1 / L * (P - 2 * k / L) by grind); grind

/-! ### Three links -/

/-- The energy splits into the symmetric mode `x₁ + x₂` and the antisymmetric mode `x₁ - x₂`. -/
theorem three_link_energy {k L P : K} (hL : 0 < L) {x : Nat → K} (h : Held 2 x) :
    column k L P 2 straight x = ((k / L - P) * ((x 1 + x 2) * (x 1 + x 2))
      + 3 * (3 * k / L - P) * ((x 1 - x 2) * (x 1 - x 2))) / (4 * L) := by
  have h0 := h.1; have h3 : x 3 = 0 := h.2
  have : L ≠ 0 := by grind
  rw [column_straight]
  simp only [bending, slope, sum_fin_succ, sum_fin_zero, Fin.val_zero, Fin.val_succ, Nat.zero_add, h0, h3,
    show 0 + 1 + 1 = 2 from rfl, show 1 + 2 = 3 from rfl]
  grind

theorem four_L {L : K} (hL : 0 < L) {a : K} : (0 < a / (4 * L) ↔ 0 < a) ∧ (a / (4 * L) < 0 ↔ a < 0) := by
  have h : 0 < 4 * L := by grind
  have := lt_div_iff (a := 0) (b := a) h
  have := div_lt_iff (a := 0) (b := a) h
  constructor <;> constructor <;> intro k <;> grind

/-- **Euler load of three links: `k / L`.** -/
theorem three_link_stable_iff {k L P : K} (hk : 0 < k) (hL : 0 < L) :
    P < k / L ↔ ∀ x : Nat → K, Held 2 x → (x 1 ≠ 0 ∨ x 2 ≠ 0) → 0 < column k L P 2 straight x := by
  have kL := div_pos hk hL
  have e3 : 3 * k / L = 3 * (k / L) := by grind
  constructor
  · intro l x h ne
    rw [three_link_energy hL h, (four_L hL).1, e3]
    have a := mul_nonneg (show 0 ≤ k / L - P by grind) (sq_nonneg (x 1 + x 2))
    have b := mul_nonneg (show 0 ≤ 3 * (3 * (k / L) - P) by grind) (sq_nonneg (x 1 - x 2))
    by_cases s : x 1 + x 2 = 0
    · have : x 1 - x 2 ≠ 0 := by grind
      have := mul_pos (show 0 < 3 * (3 * (k / L) - P) by grind) (sq_pos this); grind
    · have := mul_pos (show 0 < k / L - P by grind) (sq_pos s); grind
  · intro h
    have := h (fun j => if j = 1 ∨ j = 2 then 1 else 0) ⟨rfl, rfl⟩ (.inl (by simp; grind))
    rw [three_link_energy hL ⟨rfl, rfl⟩, (four_L hL).1] at this
    simp at this; grind

/-- The second critical load is `3 k / L`: above it every bent shape releases energy. -/
theorem three_link_unstable_iff {k L P : K} (hk : 0 < k) (hL : 0 < L) :
    3 * k / L < P ↔ ∀ x : Nat → K, Held 2 x → (x 1 ≠ 0 ∨ x 2 ≠ 0) → column k L P 2 straight x < 0 := by
  have kL := div_pos hk hL
  have e3 : 3 * k / L = 3 * (k / L) := by grind
  constructor
  · intro l x h ne
    rw [e3] at l
    rw [three_link_energy hL h, (four_L hL).2, e3]
    have a := mul_nonneg (show 0 ≤ P - k / L by grind) (sq_nonneg (x 1 + x 2))
    have b := mul_nonneg (show 0 ≤ 3 * (P - 3 * (k / L)) by grind) (sq_nonneg (x 1 - x 2))
    by_cases s : x 1 + x 2 = 0
    · have : x 1 - x 2 ≠ 0 := by grind
      have := mul_pos (show 0 < 3 * (P - 3 * (k / L)) by grind) (sq_pos this); grind
    · have := mul_pos (show 0 < P - k / L by grind) (sq_pos s); grind
  · intro h
    have := h (fun j => if j = 1 then 1 else if j = 2 then -1 else 0) ⟨rfl, rfl⟩ (.inl (by simp; grind))
    rw [three_link_energy hL ⟨rfl, rfl⟩, (four_L hL).2] at this
    simp at this; grind

/-! ### Imperfection -/

/-- One degree of freedom: springs relaxed at `e`, load potential `-P B x²`. -/
def imperfect (A B P e x : K) : K := A * ((x - e) * (x - e)) - P * B * (x * x)

theorem two_link_imperfect {k L P : K} (hL : 0 < L) {z x : Nat → K} (hz : Held 1 z) (h : Held 1 x) :
    column k L P 1 z x = imperfect (2 * k / (L * L)) (1 / L) P (z 1) (x 1) := by
  have h0 := h.1; have h2 : x 2 = 0 := h.2; have z0 := hz.1; have z2 : z 2 = 0 := hz.2
  have : L ≠ 0 := by grind
  simp only [column, imperfect, bending, slope, sum_fin_succ, sum_fin_zero, Fin.val_zero, Fin.val_succ, Nat.zero_add,
    h0, h2, z0, z2, show 0 + 1 + 1 = 2 from rfl]
  grind

theorem three_link_imperfect {k L P e : K} (hL : 0 < L) {z x : Nat → K} (hz : Held 2 z) (z1 : z 1 = e) (z2 : z 2 = e)
    (h : Held 2 x) : column k L P 2 z x = imperfect (k / (L * L)) (1 / L) P e ((x 1 + x 2) / 2)
      + 3 / (4 * L) * (3 * k / L - P) * ((x 1 - x 2) * (x 1 - x 2)) := by
  have h0 := h.1; have h3 : x 3 = 0 := h.2; have z0 := hz.1; have z3 : z 3 = 0 := hz.2
  have : L ≠ 0 := by grind
  simp only [column, imperfect, bending, slope, sum_fin_succ, sum_fin_zero, Fin.val_zero, Fin.val_succ, Nat.zero_add,
    h0, h3, z0, z1, z2, z3, show 0 + 1 + 1 = 2 from rfl, show 1 + 2 = 3 from rfl]
  -- clear denominators with `r = 1 / (4 L)` and the mean displacement `m`
  obtain ⟨r, hr⟩ : ∃ r, r * (4 * L) = 1 := ⟨1 / (4 * L), by grind⟩
  obtain ⟨m, hm⟩ : ∃ m, x 2 = 2 * m - x 1 := ⟨(x 1 + x 2) / 2, by grind⟩
  have e1 : k / (2 * (L * L)) = 8 * k * (r * r) := by grind
  have e2 : P / (2 * L) = 2 * P * r := by grind
  have e3 : k / (L * L) = 16 * k * (r * r) := by grind
  have e4 : 3 / (4 * L) = 3 * r := by grind
  have e5 : 3 * k / L = 12 * k * r := by grind
  have e6 : 1 / L = 4 * r := by grind
  have e7 : (x 1 + x 2) / 2 = m := by grind
  rw [e1, e2, e3, e4, e5, e6, e7, hm]
  clear e1 e2 e3 e4 e5 e6 e7 hr hm
  grind

/-- Rate of change of the energy. -/
def imperfectSlope (A B P e x : K) : K := 2 * A * (x - e) - 2 * P * B * x

theorem imperfect_expand (A B P e x h : K) : imperfect A B P e (x + h)
    = imperfect A B P e x + imperfectSlope A B P e x * h + (A - P * B) * (h * h) := by
  unfold imperfect imperfectSlope; grind

/-- **Amplification law.** With critical load `Pc = A / B`, the only equilibrium is `x = e Pc / (Pc - P)`. -/
theorem amplification {A B P e x : K} (hB : 0 < B) (ne : P ≠ A / B) :
    imperfectSlope A B P e x = 0 ↔ x = e * (A / B) / (A / B - P) := by
  have b : B ≠ 0 := by grind
  have : A / B - P ≠ 0 := by grind
  unfold imperfectSlope
  constructor <;> intro h
  · have : x * (A / B - P) = e * (A / B) := by grind
    grind
  · have : x * (A / B - P) = e * (A / B) := by grind
    have : B * (x * (A / B - P)) = B * (e * (A / B)) := by rw [this]
    grind

/-- At the critical load an imperfect column has no equilibrium at all. -/
theorem no_equilibrium_at_critical {A B e : K} (hA : 0 < A) (hB : 0 < B) (he : e ≠ 0) (x : K) :
    imperfectSlope A B (A / B) e x ≠ 0 := by
  have b : B ≠ 0 := by grind
  unfold imperfectSlope
  have : 2 * A * (x - e) - 2 * (A / B) * B * x = -(2 * (A * e)) := by grind
  rw [this]
  have : A * e ≠ 0 := by grind
  grind

/-- Below the critical load the equilibrium is the strict minimum and lies on the side of the imperfection. Above
it, it is the strict maximum and lies on the other side. -/
theorem imperfect_sign {A B P e x : K} (hA : 0 < A) (hB : 0 < B) (eq : imperfectSlope A B P e x = 0) (he : e ≠ 0) :
    (P < A / B → 0 < e * x ∧ ∀ y, y ≠ x → imperfect A B P e x < imperfect A B P e y) ∧
    (A / B < P → e * x < 0 ∧ ∀ y, y ≠ x → imperfect A B P e y < imperfect A B P e x) := by
  have side : (A - P * B) * (e * x) = A * (e * e) := by unfold imperfectSlope at eq; grind
  have ee := mul_pos hA (sq_pos he)
  have shift : ∀ y, imperfect A B P e y = imperfect A B P e x + (A - P * B) * ((y - x) * (y - x)) := fun y => by
    have := imperfect_expand A B P e x (y - x)
    rw [eq, show x + (y - x) = y by grind] at this; grind
  constructor
  · intro l
    rw [lt_div_iff hB] at l
    have s : 0 < A - P * B := by grind
    refine ⟨pos_of_mul_pos s (by grind), fun y n => ?_⟩
    have := mul_pos s (sq_pos (show y - x ≠ 0 by grind)); rw [shift y]; grind
  · intro l
    rw [div_lt_iff hB] at l
    have s : 0 < P * B - A := by grind
    refine ⟨?_, fun y n => ?_⟩
    · have := pos_of_mul_pos s (show 0 < (P * B - A) * -(e * x) by grind); grind
    · have := mul_pos s (sq_pos (show y - x ≠ 0 by grind)); rw [shift y]; grind

/-! ### Finite rotations of the two-link column

Both links make the angle with cosine `c` to the vertical and the load sinks by `2 L (1 - c)`. The joint angle is
twice the link angle. Two spring laws with the same small-angle stiffness are compared: `k (1 - cos)`, which softens,
and `2 k tan²` of half the joint angle, which stiffens. -/

def softColumn (k L P c s : K) : K := k * (1 - (c * c - s * s)) - 2 * P * L * (1 - c)
def stiffColumn (k L P c s : K) : K := 2 * k * ((s * s) / (c * c)) - 2 * P * L * (1 - c)

/-- **Exact barrier of the softening column.** Its height is `2 k (1 - P / Pc)²` with `Pc = 2 k / L`. -/
theorem soft_barrier {k L P c s : K} (hk : 0 < k) (u : c * c + s * s = 1) :
    softColumn k L P c s = 2 * k * ((1 - P * L / (2 * k)) * (1 - P * L / (2 * k)))
      - 2 * k * ((c - P * L / (2 * k)) * (c - P * L / (2 * k))) := by
  have : 2 * k ≠ 0 := by grind
  unfold softColumn
  have : s * s = 1 - c * c := by grind
  rw [this]; grind

/-- At and above the critical load the softening column falls without a barrier: every tilt releases energy. -/
theorem soft_collapse {k L P c s : K} (hk : 0 < k) (u : c * c + s * s = 1) (c1 : c < 1) (load : 2 * k ≤ P * L) :
    softColumn k L P c s < 0 := by
  have e : softColumn k L P c s = 2 * (1 - c) * (k * (1 + c) - P * L) := by
    unfold softColumn; have : s * s = 1 - c * c := by grind
    rw [this]; grind
  have := mul_pos hk (show 0 < 1 - c by grind)
  have := mul_pos (show 0 < 2 * (1 - c) by grind) (show 0 < P * L - k * (1 + c) by grind)
  rw [e]; grind

/-- Below the critical load the upright state holds up to the tilt `c = P L / k - 1`. -/
theorem soft_holds {k L P c s : K} (u : c * c + s * s = 1) (c1 : c < 1) (inside : P * L < k * (1 + c)) :
    0 < softColumn k L P c s := by
  have e : softColumn k L P c s = 2 * (1 - c) * (k * (1 + c) - P * L) := by
    unfold softColumn; have : s * s = 1 - c * c := by grind
    rw [this]; grind
  rw [e]; exact mul_pos (by grind) (by grind)

theorem stiff_factor {k L P c s : K} (u : c * c + s * s = 1) (c0 : 0 < c) :
    c * c * stiffColumn k L P c s = 2 * (1 - c) * (k * (1 + c) - P * L * (c * c)) := by
  have : c ≠ 0 := by grind
  unfold stiffColumn; have : s * s = 1 - c * c := by grind
  rw [this]; grind

/-- The stiffening column stands up to and including the same critical load, against every tilt below horizontal. -/
theorem stiff_holds {k L P c s : K} (hk : 0 < k) (u : c * c + s * s = 1) (c0 : 0 < c) (c1 : c < 1)
    (load : P * L ≤ 2 * k) : 0 < stiffColumn k L P c s := by
  refine pos_of_mul_pos (mul_pos c0 c0) ?_
  rw [stiff_factor u c0]
  refine mul_pos (by grind) ?_
  have a := mul_nonneg (show 0 ≤ 2 * k - P * L by grind) (sq_nonneg c)
  have b := mul_pos hk (mul_pos (show 0 < 1 - c by grind) (show 0 < 1 + 2 * c by grind))
  grind

/-- Above the critical load every small enough tilt releases energy, so the two laws share the critical load. -/
theorem stiff_buckles {k L P : K} (hk : 0 < k) (load : 2 * k < P * L) :
    ∃ c0, c0 < 1 ∧ 0 < c0 ∧ ∀ c s, c * c + s * s = 1 → c0 < c → c < 1 → stiffColumn k L P c s < 0 := by
  have pl : 0 < P * L := by grind
  have r0 := div_pos (show 0 < 2 * k by grind) pl
  have r1 : 2 * k / (P * L) < 1 := by rw [div_lt_iff pl]; grind
  have r := mul_div_self (b := 2 * k) pl
  generalize 2 * k / (P * L) = q at *
  refine ⟨(1 + q) / 2, by grind, by grind, fun c s u l c1 => ?_⟩
  have c0 : 0 < c := by grind
  have cc : q ≤ c * c := by
    have := mul_pos (show 0 < c - (1 + q) / 2 by grind) (show 0 < c + (1 + q) / 2 by grind)
    have := sq_nonneg (1 - q); grind
  have a := mul_le_mul_left (Std.le_of_lt pl) cc
  have b := mul_pos hk (show 0 < 1 - c by grind)
  have := mul_pos (show 0 < 2 * (1 - c) by grind) (show 0 < P * L * (c * c) - k * (1 + c) by grind)
  have e := stiff_factor (k := k) (L := L) (P := P) u c0
  have := pos_of_mul_pos (mul_pos c0 c0) (show 0 < c * c * -stiffColumn k L P c s by grind)
  grind

/-! ### Buckling is compressive prestress -/

/-- The path with `n + 1` members. -/
def path (n : Nat) : Graph (Fin (n + 2)) (Fin (n + 1)) := ⟨fun e => e.succ, fun e => e.castSucc⟩

/-- Joint `j` moves sideways by `x j`. -/
def lateral (n : Nat) (x : Nat → K) : Fin (n + 2) × Fin 2 → K := fun y => if y.2 = 1 then x y.1 else 0

/-- **The load term is a prestress.** A load `P` puts the force density `-P / L` in every link, and the energy of the
column is the spring energy plus half the prestress energy of the lateral motion. -/
theorem column_is_prestress (k L P : K) (n : Nat) (x : Nat → K) :
    column k L P n straight x
      = k / (2 * (L * L)) * bending n x + 1 / 2 * energy (path n) (fun _ => -(P / L)) (lateral n x) := by
  rw [column_straight, energy_eq_len2, mul_sum]
  have : (sum fun e => len2 (path n) (lateral n x) e) = slope n x := sum_congr fun e => by
    unfold len2 dot
    simp only [sum_fin_succ, sum_fin_zero, diff, lateral, path, show Fin.succ (0 : Fin 1) = 1 from rfl,
      show ((0 : Fin 2) = 1) = False by simp, ite_true, ite_false, Fin.val_succ, Fin.val_castSucc]
    grind
  rw [this]
  by_cases h : L = 0
  · subst h
    have : (2 * (0 : K)) = 0 := by grind
    rw [this, Field.div_eq_mul_inv, Field.div_eq_mul_inv, Field.div_eq_mul_inv, Field.inv_zero]; grind
  · grind

/-- The straight chain has the lateral displacements among its first-order motions. -/
theorem lateral_motion (n : Nat) (L : K) (x : Nat → K) :
    Motion (path n) (fun y : Fin (n + 2) × Fin 2 => if y.2 = 0 then nat y.1 * L else 0) (lateral n x) := by
  rw [motion_iff]
  intro e
  unfold dot
  simp only [sum_fin_succ, sum_fin_zero, diff, lateral, path, show Fin.succ (0 : Fin 1) = 1 from rfl,
    show ((0 : Fin 2) = 1) = False by simp, show ((1 : Fin 2) = 0) = False by simp, ite_true, ite_false]
  grind

end Column
end RigidityCollapse
