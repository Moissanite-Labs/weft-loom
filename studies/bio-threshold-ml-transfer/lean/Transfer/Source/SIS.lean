import Transfer.Source.Spectral
/-
Infection without lasting immunity (susceptible, infected, susceptible), in discrete time.
-/
namespace BioThreshold

/-- The orbit of a map. -/
def orbit {α : Type} (F : α → α) (x : α) : Nat → α
  | 0 => x
  | t + 1 => F (orbit F x t)

/-! ### One group -/

/-- `b` is the transmission rate and `g` the recovery rate per step; `R0 = b / g`. -/
def sis (b g x : Rat) : Rat := (1 - g) * x + b * (1 - x) * x

section OneGroup
variable {b g : Rat}

theorem sis_eq (b g x : Rat) : sis b g x = x * (1 - g + b * (1 - x)) := by unfold sis; grind

/-- The fraction infected stays a fraction. -/
theorem sis_box (hb0 : 0 ≤ b) (hb1 : b ≤ 1) (hg0 : 0 ≤ g) (hg1 : g ≤ 1) {x : Rat} (h0 : 0 ≤ x)
    (h1 : x ≤ 1) : 0 ≤ sis b g x ∧ sis b g x ≤ 1 := by
  rw [sis_eq]
  have h2 : 0 ≤ b * (1 - x) := Rat.mul_nonneg hb0 (by grind)
  refine ⟨Rat.mul_nonneg h0 (by grind), ?_⟩
  have h3 := mul_le_right hb1 (Rat.mul_nonneg h0 (show 0 ≤ 1 - x by grind))
  have h4 := Rat.mul_nonneg hg0 h0
  have h5 := sq_nonneg (1 - x)
  grind

theorem sis_orbit_box (hb0 : 0 ≤ b) (hb1 : b ≤ 1) (hg0 : 0 ≤ g) (hg1 : g ≤ 1) {x : Rat} (h0 : 0 ≤ x)
    (h1 : x ≤ 1) (t : Nat) : 0 ≤ orbit (sis b g) x t ∧ orbit (sis b g) x t ≤ 1 := by
  induction t with
  | zero => exact ⟨h0, h1⟩
  | succ t ih => exact sis_box hb0 hb1 hg0 hg1 ih.1 ih.2

/-- The map preserves order when `b + g ≤ 1`. -/
theorem sis_mono (hb0 : 0 ≤ b) (hbg : b + g ≤ 1) {x y : Rat} (hxy : x ≤ y) (hy : y ≤ 1) :
    sis b g x ≤ sis b g y := by
  have e : sis b g y - sis b g x = (y - x) * (1 - g - b + b * ((1 - x) + (1 - y))) := by
    unfold sis; grind
  have h1 := Rat.mul_nonneg hb0 (show 0 ≤ (1 - x) + (1 - y) by grind)
  have h2 := Rat.mul_nonneg (show 0 ≤ y - x by grind)
    (show 0 ≤ 1 - g - b + b * ((1 - x) + (1 - y)) by grind)
  grind

/-- The endemic level is the only fixed point besides zero. -/
theorem sis_fixed_iff (hb : 0 < b) (x : Rat) : sis b g x = x ↔ x = 0 ∨ x = 1 - g / b := by
  have e : g / b * b = g := div_mul_self hb
  have key : sis b g x - x = x * (b * (1 - g / b - x)) := by rw [sis_eq]; grind
  constructor
  · intro h
    rw [h] at key
    have h1 : x * (b * (1 - g / b - x)) = 0 := by grind
    rcases Rat.mul_eq_zero.1 h1 with h2 | h2
    · exact Or.inl h2
    · rcases Rat.mul_eq_zero.1 h2 with h3 | h3 <;> grind
  · intro h
    rcases h with h | h <;> rw [h] at key ⊢ <;> grind

/-- Exact error recursion around the endemic level. -/
theorem sis_error (hb : 0 < b) (x : Rat) :
    sis b g x - (1 - g / b) = (x - (1 - g / b)) * (1 - b * x) := by
  have e : g / b * b = g := div_mul_self hb
  rw [sis_eq]; grind

/-- At and below `R0 = 1` the infection dies out from every start. -/
theorem sis_extinct (hb0 : 0 ≤ b) (hb1 : b ≤ 1) (hg0 : 0 < g) (hg1 : g ≤ 1) (h : b ≤ g) {x : Rat}
    (h0 : 0 ≤ x) (h1 : x ≤ 1) : Vanishes (orbit (sis b g) x) := by
  have hbox := sis_orbit_box hb0 hb1 (Rat.le_of_lt hg0) hg1 h0 h1
  by_cases hb : b = 0
  · refine vanishes_of_geometric (r := 1 - g) (by grind) (by grind) h0 fun t => ?_
    show sis b g _ ≤ _
    rw [sis_eq, hb]; grind
  · refine vanishes_of_quadratic (c := b) (by grind) (fun t => (hbox t).1) fun t => ?_
    show sis b g (orbit (sis b g) x t) * _ ≤ _
    obtain ⟨h2, h3⟩ := hbox t
    generalize orbit (sis b g) x t = y at *
    rw [sis_eq]
    have hq : 0 ≤ b * y := Rat.mul_nonneg hb0 h2
    have h4 : 1 - g + b * (1 - y) ≤ 1 - b * y := by grind
    have h5 := mul_le_right (mul_le_left h4 h2) (show 0 ≤ 1 + b * y by grind)
    have h6 := Rat.mul_nonneg h2 (sq_nonneg (b * y))
    grind

/-- Above `R0 = 1` every positive start converges to the endemic level at a geometric rate. -/
theorem sis_endemic_rate (hb1 : b ≤ 1) (hg0 : 0 < g) (h : g < b) {x : Rat} (h0 : 0 < x)
    (h1 : x ≤ 1) (t : Nat) :
    (orbit (sis b g) x t - (1 - g / b)).abs
      ≤ (x - (1 - g / b)).abs * (1 - b * min x (1 - g / b)) ^ t := by
  have hb : 0 < b := by grind
  have hs : 0 < 1 - g / b := by have := (div_lt_iff (c := 1) hb).2 (show g < 1 * b by grind); grind
  have hbox := sis_orbit_box (Rat.le_of_lt hb) hb1 (Rat.le_of_lt hg0) (by grind) (Rat.le_of_lt h0) h1
  generalize he : 1 - g / b = s at *
  have hm : 0 < min x s := by grind
  have hms : min x s ≤ s := by grind
  have hstep : ∀ y, sis b g y - s = (y - s) * (1 - b * y) := fun y => by rw [← he]; exact sis_error hb y
  have hby : ∀ y, 0 ≤ y → y ≤ 1 → 0 ≤ 1 - b * y := fun y h2 h3 => by
    have := mul_le_mul' hb1 h3 h2 (by decide); grind
  have floor : ∀ t, min x s ≤ orbit (sis b g) x t := by
    intro t
    induction t with
    | zero => show _ ≤ x; grind
    | succ t ih =>
      show _ ≤ sis b g (orbit (sis b g) x t)
      obtain ⟨h2, h3⟩ := hbox t
      generalize orbit (sis b g) x t = y at *
      have h4 := hstep y
      by_cases h5 : y ≤ s
      · have h6 := Rat.mul_nonneg (show 0 ≤ s - y by grind) (Rat.mul_nonneg (Rat.le_of_lt hb) h2)
        grind
      · have h6 := Rat.mul_nonneg (show 0 ≤ y - s by grind) (hby y h2 h3)
        grind
  induction t with
  | zero => rw [Rat.pow_zero]; show (x - s).abs ≤ _; grind
  | succ t ih =>
    show (sis b g (orbit (sis b g) x t) - s).abs ≤ _
    obtain ⟨h2, h3⟩ := hbox t
    have h4 := floor t
    generalize orbit (sis b g) x t = y at *
    rw [hstep y, Rat.pow_succ]
    have h5 : 1 - b * y ≤ 1 - b * min x s := by have := mul_le_left h4 (Rat.le_of_lt hb); grind
    have h6 := hby y h2 h3
    have e : ((y - s) * (1 - b * y)).abs = (y - s).abs * (1 - b * y) := by
      rcases Rat.le_total (a := 0) (b := y - s) with h7 | h7
      · rw [Rat.abs_of_nonneg h7, Rat.abs_of_nonneg (Rat.mul_nonneg h7 h6)]
      · have := Rat.mul_nonneg (show 0 ≤ -(y - s) by grind) h6
        rw [Rat.abs_of_nonpos h7, Rat.abs_of_nonpos (by grind)]; grind
    rw [e]
    have := mul_le_mul' ih h5 h6 (Rat.le_trans (Rat.abs_nonneg (x := y - s)) ih)
    grind

theorem sis_endemic (hb1 : b ≤ 1) (hg0 : 0 < g) (h : g < b) {x : Rat} (h0 : 0 < x) (h1 : x ≤ 1) :
    Tends (orbit (sis b g) x) (1 - g / b) := by
  have hb : 0 < b := by grind
  have hs : 0 < 1 - g / b := by have := (div_lt_iff (c := 1) hb).2 (show g < 1 * b by grind); grind
  have hm : 0 < min x (1 - g / b) := by grind
  have h2 := Rat.mul_pos hb hm
  have h3 : b * min x (1 - g / b) ≤ 1 := by
    have := mul_le_mul' hb1 (show min x (1 - g / b) ≤ 1 by grind) (Rat.le_of_lt hm) (by decide); grind
  exact Vanishes.of_le (sis_endemic_rate hb1 hg0 h h0 h1)
    ((vanishes_pow (by grind) (by grind)).const_mul Rat.abs_nonneg)

/-- Exact threshold: the infection dies out from every start exactly when `R0 = b / g ≤ 1`. -/
theorem sis_threshold (hb0 : 0 ≤ b) (hb1 : b ≤ 1) (hg0 : 0 < g) (hg1 : g ≤ 1) :
    (∀ x, 0 ≤ x → x ≤ 1 → Vanishes (orbit (sis b g) x)) ↔ b / g ≤ 1 := by
  rw [div_le_iff hg0, Rat.one_mul]
  refine ⟨fun h => ?_, fun h x h0 h1 => sis_extinct hb0 hb1 hg0 hg1 h h0 h1⟩
  apply Rat.not_lt.1
  intro hgb
  have hb : 0 < b := by grind
  have hq : g / b * b = g := div_mul_self hb
  have hs0 : 0 < 1 - g / b := by have := (div_lt_iff (c := 1) hb).2 (show g < 1 * b by grind); grind
  have hs1 : 1 - g / b ≤ 1 := by have := div_nonneg (Rat.le_of_lt hg0) hb; grind
  have hfix : ∀ t, orbit (sis b g) (1 - g / b) t = 1 - g / b := by
    intro t
    induction t with
    | zero => rfl
    | succ t ih => show sis b g _ = _; rw [ih]; exact (sis_fixed_iff hb _).2 (Or.inr rfl)
  exact not_vanishes_of_floor hs0 (fun t => by rw [hfix t]; exact Rat.le_refl)
    (h _ (Rat.le_of_lt hs0) hs1)

end OneGroup

/-! ### Many groups -/

section Groups
variable {n : Nat}

/-- `B i j` is transmission from group `j` to group `i`, `g i` is recovery in group `i`. -/
def hsis (B : Mat n) (g : Vec n) (x : Vec n) : Vec n :=
  fun i => (1 - g i) * x i + (1 - x i) * mulVec B x i

/-- Next-generation matrix: an infection in group `j` lasts `1 / g j` steps. -/
def ngm (B : Mat n) (g : Vec n) : Mat n := fun i j => B i j / g j

def Box (x : Vec n) : Prop := ∀ i, 0 ≤ x i ∧ x i ≤ 1

variable {B : Mat n} {g : Vec n}

theorem hsis_box (hB : Nonneg B) (hg : Box g) (hr : ∀ i, sum (B i) ≤ 1) {x : Vec n} (hx : Box x) :
    Box (hsis B g x) := by
  intro i
  obtain ⟨h0, h1⟩ := hx i
  obtain ⟨g0, g1⟩ := hg i
  have h2 : 0 ≤ mulVec B x i := mulVec_nonneg hB (fun j => (hx j).1) i
  have h3 : mulVec B x i ≤ 1 := by
    refine Rat.le_trans (sum_le fun j => ?_) (hr i)
    have := mul_le_left (hx j).2 (hB i j); grind
  have h4 := Rat.mul_nonneg (show 0 ≤ 1 - g i by grind) h0
  have h5 := Rat.mul_nonneg (show 0 ≤ 1 - x i by grind) h2
  have h6 := mul_le_left h3 (show 0 ≤ 1 - x i by grind)
  have h7 := Rat.mul_nonneg g0 h0
  constructor
  · show 0 ≤ _ + _; grind
  · show _ + _ ≤ 1; grind

theorem hsis_orbit_box (hB : Nonneg B) (hg : Box g) (hr : ∀ i, sum (B i) ≤ 1) {x : Vec n}
    (hx : Box x) (t : Nat) : Box (orbit (hsis B g) x t) := by
  induction t with
  | zero => exact hx
  | succ t ih => exact hsis_box hB hg hr ih

/-- The map preserves the componentwise order when recovery plus incoming transmission is at most one. -/
theorem hsis_mono (hB : Nonneg B) (hr : ∀ i, g i + sum (B i) ≤ 1) {x y : Vec n} (hx : Box x)
    (hy : Box y) (h : ∀ i, x i ≤ y i) (i : Fin n) : hsis B g x i ≤ hsis B g y i := by
  have h1 : mulVec B x i ≤ mulVec B y i := mulVec_mono hB h i
  have h2 : mulVec B x i ≤ sum (B i) := sum_le fun j => by
    have := mul_le_left (hx j).2 (hB i j); grind
  have h3 := mul_le_left h1 (show 0 ≤ 1 - y i by have := (hy i).2; grind)
  have h4 := Rat.mul_nonneg (show 0 ≤ y i - x i by have := h i; grind)
    (show 0 ≤ 1 - g i - mulVec B x i by have := hr i; grind)
  show _ + _ ≤ _ + _
  grind

/-- Exact balance of the weighted infection `dot v x`: recovery, new cases, and the loss of new cases
to people who are already infected. -/
theorem hsis_balance (hg : ∀ i, 0 < g i) (v x : Vec n) :
    dot v (hsis B g x) = dot v x - (sum fun j => (v j - vecMul v (ngm B g) j) * (g j * x j))
      - sum fun i => v i * (x i * mulVec B x i) := by
  have e1 : dot v (hsis B g x)
      = (dot v x - sum fun j => v j * (g j * x j)) + dot v (mulVec B x)
        - sum fun i => v i * (x i * mulVec B x i) := by
    show sum _ = sum _ - sum _ + sum _ - sum _
    rw [← sum_sub, ← sum_add, ← sum_sub]
    exact sum_congr fun i => by show v i * (_ + _) = _; grind
  have e2 : dot v (mulVec B x) = sum fun j => vecMul v (ngm B g) j * (g j * x j) := by
    rw [dot_mulVec]
    refine sum_congr fun j => ?_
    have : vecMul v B j = vecMul v (ngm B g) j * g j := by
      show sum _ = sum _ * _
      rw [← sum_mul]
      exact sum_congr fun i => by have := div_mul_self (a := B i j) (hg j); simp only [ngm]; grind
    rw [this]; grind
  have e3 : (sum fun j => (v j - vecMul v (ngm B g) j) * (g j * x j))
      = (sum fun j => v j * (g j * x j)) - sum fun j => vecMul v (ngm B g) j * (g j * x j) := by
    rw [← sum_sub]; exact sum_congr fun j => by grind
  rw [e1, e2, e3]; grind

theorem component_le_dot {v x : Vec n} (hv : ∀ i, 0 < v i) (hx : ∀ i, 0 ≤ x i) (i : Fin n) :
    x i ≤ 1 / v i * dot v x := by
  have h : v i * x i ≤ dot v x := le_sum (f := fun j => v j * x j)
    (fun j => Rat.mul_nonneg (Rat.le_of_lt (hv j)) (hx j)) i
  have := mul_le_left h (div_nonneg (a := 1) (by decide) (hv i))
  have e := div_mul_self (a := 1) (hv i)
  have e' : 1 / v i * (v i * x i) = x i := by grind
  rw [e'] at this; exact this

/-- A subcritical network clears the infection from every start at a geometric rate. -/
theorem hsis_extinct_of_subcritical (hB : Nonneg B) (hg : ∀ i, 0 < g i) (hg1 : ∀ i, g i ≤ 1)
    (hr : ∀ i, sum (B i) ≤ 1) (h : Subcritical (ngm B g)) {x : Vec n} (hx : Box x) (i : Fin n) :
    Vanishes fun t => orbit (hsis B g) x t i := by
  have hbox := hsis_orbit_box hB (fun i => ⟨Rat.le_of_lt (hg i), hg1 i⟩) hr hx
  obtain ⟨v, r, hv, hr0, hr1, h⟩ := h.rate
  obtain ⟨e, he, h1⟩ := exists_common_pos hg
  have he1 : e ≤ 1 := Rat.le_trans (h1 i) (hg1 i)
  have hq : 0 < (1 - r) * e := Rat.mul_pos (by grind) he
  have hq1 : (1 - r) * e ≤ 1 := by
    have := mul_le_mul' (show 1 - r ≤ 1 by grind) he1 (Rat.le_of_lt he) (by decide); grind
  have hvan : Vanishes fun t => dot v (orbit (hsis B g) x t) := by
    refine vanishes_of_geometric (r := 1 - (1 - r) * e) (by grind) (by grind)
      (dot_nonneg (fun i => Rat.le_of_lt (hv i)) fun i => (hx i).1) fun t => ?_
    show dot v (hsis B g (orbit (hsis B g) x t)) ≤ _
    have hb := hbox t
    generalize orbit (hsis B g) x t = y at *
    rw [hsis_balance hg]
    have h2 : (1 - r) * e * dot v y ≤ sum fun j => (v j - vecMul v (ngm B g) j) * (g j * y j) := by
      show _ * sum _ ≤ _
      rw [← mul_sum]
      refine sum_le fun j => ?_
      have a1 := h j
      have a2 : (1 - r) * v j ≤ v j - vecMul v (ngm B g) j := by grind
      have a3 := mul_le_mul' a2 (mul_le_right (h1 j) (hb j).1)
        (Rat.mul_nonneg (Rat.le_of_lt he) (hb j).1)
        (Rat.le_trans (Rat.mul_nonneg (by grind) (Rat.le_of_lt (hv j))) a2)
      grind
    have h3 : 0 ≤ sum fun i => v i * (y i * mulVec B y i) := sum_nonneg fun i =>
      Rat.mul_nonneg (Rat.le_of_lt (hv i)) (Rat.mul_nonneg (hb i).1
        (mulVec_nonneg hB (fun j => (hb j).1) i))
    grind
  exact Vanishes.of_le (fun t => component_le_dot hv (fun j => (hbox t j).1) i)
    (hvan.const_mul (div_nonneg (by decide) (hv i)))

theorem sq_sum_le (y : Vec n) : sum y * sum y ≤ (n : Rat) * sum fun i => y i * y i := by
  induction n with
  | zero => simp [sum]
  | succ n ih =>
    have h := ih fun i => y i.succ
    rw [sum_succ, sum_succ, Rat.natCast_add]
    generalize sum (fun i : Fin n => y i.succ) = s at *
    generalize hq : sum (fun i : Fin n => y i.succ * y i.succ) = q at *
    generalize y 0 = a
    have hq0 : 0 ≤ q := by rw [← hq]; exact sum_nonneg fun i => sq_nonneg _
    by_cases hn : n = 0
    · subst hn
      have hs : s * s ≤ 0 := by simpa using h
      have hs' : s = 0 := by
        rcases Rat.mul_eq_zero.1 (Rat.le_antisymm hs (sq_nonneg s)) with h | h <;> exact h
      rw [hs']; simp; grind
    · have hn' : (0 : Rat) < n := Rat.natCast_pos.2 (by omega)
      have h1 := sq_nonneg ((n : Rat) * a - s)
      refine Rat.le_of_mul_le_mul_left (c := (n : Rat)) ?_ hn'
      have h2 := mul_le_left h (Rat.le_of_lt hn')
      have h3 : ((1 : Nat) : Rat) = 1 := rfl
      grind

/-- The critical case: if weighted transmission does not exceed recovery and every group transmits
within itself, the infection still dies out, now at least harmonically. -/
theorem hsis_extinct_critical (hB : Nonneg B) (hg : ∀ i, 0 < g i) (hg1 : ∀ i, g i ≤ 1)
    (hr : ∀ i, sum (B i) ≤ 1) (hd : ∀ i, 0 < B i i) {v : Vec n} (hv : ∀ i, 0 < v i)
    (h : ∀ j, vecMul v (ngm B g) j ≤ v j) {x : Vec n} (hx : Box x) (i : Fin n) :
    Vanishes fun t => orbit (hsis B g) x t i := by
  have hbox := hsis_orbit_box hB (fun i => ⟨Rat.le_of_lt (hg i), hg1 i⟩) hr hx
  obtain ⟨e, he, h1⟩ := exists_common_pos (f := fun i => B i i / v i) fun i => div_pos (hd i) (hv i)
  have hn : 0 < (n : Rat) := Rat.natCast_pos.2 (Nat.lt_of_le_of_lt (Nat.zero_le _) i.isLt)
  have hc : 0 < e / n := div_pos he hn
  have hv0 : ∀ i, 0 ≤ v i := fun i => Rat.le_of_lt (hv i)
  have hnn : ∀ t, 0 ≤ dot v (orbit (hsis B g) x t) := fun t => dot_nonneg hv0 fun i => (hbox t i).1
  have hvan : Vanishes fun t => dot v (orbit (hsis B g) x t) := by
    refine vanishes_of_quadratic hc hnn fun t => ?_
    have hb := hbox t
    have hl0 := hnn t
    have hl1 := hnn (t + 1)
    show dot v (hsis B g (orbit (hsis B g) x t)) * _ ≤ _
    change 0 ≤ dot v (hsis B g (orbit (hsis B g) x t)) at hl1
    generalize orbit (hsis B g) x t = y at *
    have h2 : 0 ≤ sum fun j => (v j - vecMul v (ngm B g) j) * (g j * y j) := sum_nonneg fun j =>
      Rat.mul_nonneg (by have := h j; grind) (Rat.mul_nonneg (Rat.le_of_lt (hg j)) (hb j).1)
    have h3 : e / n * (dot v y * dot v y) ≤ sum fun i => v i * (y i * mulVec B y i) := by
      have a1 := sq_sum_le fun i => v i * y i
      have a2 : e * (sum fun i => (v i * y i) * (v i * y i)) ≤ sum fun i => v i * (y i * mulVec B y i) := by
        rw [← mul_sum]
        refine sum_le fun i => ?_
        have b1 := (le_div_iff (hv i)).1 (h1 i)
        have b2 : B i i * y i ≤ mulVec B y i := le_sum (f := fun j => B i j * y j)
          (fun j => Rat.mul_nonneg (hB i j) (hb j).1) i
        have b3 := mul_le_left b2 (Rat.mul_nonneg (hv0 i) (hb i).1)
        have b4 := mul_le_right b1 (Rat.mul_nonneg (hv0 i) (Rat.mul_nonneg (hb i).1 (hb i).1))
        grind
      have a3 := mul_le_left a1 (Rat.le_of_lt hc)
      have a4 : e / n * n = e := div_mul_self hn
      have a5 : e / n * ((n : Rat) * sum fun i => (v i * y i) * (v i * y i))
          = e * sum fun i => (v i * y i) * (v i * y i) := by grind
      rw [a5] at a3
      exact Rat.le_trans a3 a2
    have h4 : dot v (hsis B g y) ≤ dot v y - e / n * (dot v y * dot v y) := by
      rw [hsis_balance hg]; grind
    generalize dot v (hsis B g y) = a at *
    generalize dot v y = d at *
    generalize e / (n : Rat) = c at *
    have h5 := mul_le_right h4 (show 0 ≤ 1 + c * d by
      have := Rat.mul_nonneg (Rat.le_of_lt hc) hl0; grind)
    have h6 := Rat.mul_nonneg hl0 (sq_nonneg (c * d))
    grind
  exact Vanishes.of_le (fun t => component_le_dot hv (fun j => (hbox t j).1) i)
    (hvan.const_mul (div_nonneg (by decide) (hv i)))

/-- A supercritical profile gives a positive floor: every start above a small multiple of it stays
above it forever. -/
theorem hsis_persists (hB : Nonneg B) (hg : ∀ i, 0 < g i) (hr : ∀ i, g i + sum (B i) ≤ 1) {w : Vec n}
    {l e : Rat} (hl : 1 < l) (hw : ∀ i, 0 ≤ w i) (h : ∀ i, l * w i ≤ mulVec (ngm B g) w i)
    (he0 : 0 ≤ e) (he : ∀ i, e * (w i / g i) ≤ 1 - 1 / l) {x : Vec n} (hx : Box x)
    (hxw : ∀ i, e * (w i / g i) ≤ x i) (t : Nat) :
    ∀ i, e * (w i / g i) ≤ orbit (hsis B g) x t i := by
  have hl0 : 0 < l := by grind
  have hq : 0 < 1 / l := div_pos (by decide) hl0
  have hrow : ∀ i, 0 ≤ sum (B i) := fun i => sum_nonneg (hB i)
  have hgb : Box g := fun i => ⟨Rat.le_of_lt (hg i), by have := hr i; have := hrow i; grind⟩
  have hbox := hsis_orbit_box hB hgb (fun i => by have := hr i; have := hg i; grind) hx
  have hz0 : ∀ i, 0 ≤ e * (w i / g i) := fun i => Rat.mul_nonneg he0 (div_nonneg (hw i) (hg i))
  have hz : Box fun i => e * (w i / g i) := fun i => ⟨hz0 i, by have := he i; grind⟩
  have hstep : ∀ i, e * (w i / g i) ≤ hsis B g (fun i => e * (w i / g i)) i := by
    intro i
    have e1 : mulVec B (fun i => e * (w i / g i)) i = e * mulVec (ngm B g) w i := by
      show sum _ = _ * sum _
      rw [← mul_sum]; exact sum_congr fun j => by simp only [ngm]; grind
    show _ ≤ _ + (1 - e * (w i / g i)) * mulVec B (fun i => e * (w i / g i)) i
    rw [e1]
    have a1 := mul_le_left (h i) he0
    have a2 := mul_le_left a1 (show 0 ≤ 1 - e * (w i / g i) by have := (hz i).2; grind)
    have a3 := div_mul_self (a := w i) (hg i)
    have a4 := div_mul_self (a := 1) hl0
    have a5 := mul_le_right (show 1 / l ≤ 1 - e * (w i / g i) by have := he i; grind)
      (Rat.mul_nonneg (Rat.le_of_lt hl0) (Rat.mul_nonneg he0 (hw i)))
    have a6 : 1 / l * (l * (e * w i)) = e * w i := by grind
    have a7 : g i * (e * (w i / g i)) = e * w i := by grind
    grind
  induction t with
  | zero => exact hxw
  | succ t ih => exact fun i => Rat.le_trans (hstep i) (hsis_mono hB hr hz (hbox t) ih i)

/-- Exact threshold for a heterogeneous network with left eigenvector `v`: the infection dies out from
every start exactly when `R ≤ 1`, the critical value included. -/
theorem hsis_threshold (hn : 0 < n) (hB : Nonneg B) (hg : ∀ i, 0 < g i)
    (hr : ∀ i, g i + sum (B i) ≤ 1) (hd : ∀ i, 0 < B i i) {v : Vec n} {R : Rat} (hv : ∀ i, 0 < v i)
    (h : ∀ j, vecMul v (ngm B g) j = R * v j) :
    (∀ x, Box x → ∀ i, Vanishes fun t => orbit (hsis B g) x t i) ↔ R ≤ 1 := by
  have hrow : ∀ i, 0 ≤ sum (B i) := fun i => sum_nonneg (hB i)
  have hK : Nonneg (ngm B g) := fun i j => div_nonneg (hB i j) (hg j)
  constructor
  · intro hall
    apply Rat.not_lt.1
    intro hR
    have hl : 0 < (1 + R) / 2 := by grind
    have hc : 0 < 1 / ((1 + R) / 2) := div_pos (by decide) hl
    have hc' := div_mul_self (a := 1) hl
    -- the network scaled by `2 / (1 + R)` is still not subcritical
    have hns : ¬ Subcritical (scale (1 / ((1 + R) / 2)) (ngm B g)) := by
      rw [scale_subcritical_iff hK hn hv h (Rat.le_of_lt hc)]
      have := mul_le_left (show (1 + R) / 2 ≤ R by grind) (Rat.le_of_lt hc)
      grind
    obtain ⟨w, hw, ⟨i, hi⟩, h1⟩ := (not_subcritical_iff (nonneg_scale hK (Rat.le_of_lt hc))).1 hns
    have h2 : ∀ i, (1 + R) / 2 * w i ≤ mulVec (ngm B g) w i := by
      intro i
      have := mul_le_left (h1 i) (Rat.le_of_lt hl)
      rw [mulVec_scale] at this
      grind
    have hlam : 0 < 1 - 1 / ((1 + R) / 2) := by
      have := (div_lt_iff (a := 1) (c := 1) hl).2 (by grind); grind
    obtain ⟨e, he, h3⟩ := exists_common_pos (f := fun i => (1 - 1 / ((1 + R) / 2)) / (w i / g i + 1))
      fun i => div_pos hlam (by have := div_nonneg (hw i) (hg i); grind)
    have h4 : ∀ i, e * (w i / g i) ≤ 1 - 1 / ((1 + R) / 2) := fun i => by
      have := (le_div_iff (show 0 < w i / g i + 1 by have := div_nonneg (hw i) (hg i); grind)).1 (h3 i)
      grind
    have hz : Box fun i => e * (w i / g i) := fun i =>
      ⟨Rat.mul_nonneg (Rat.le_of_lt he) (div_nonneg (hw i) (hg i)), by have := h4 i; grind⟩
    exact not_vanishes_of_floor (Rat.mul_pos he (div_pos hi (hg i)))
      (fun t => hsis_persists hB hg hr (by grind) hw h2 (Rat.le_of_lt he) h4 hz
        (fun _ => Rat.le_refl) t i) (hall _ hz i)
  · intro hR x hx i
    refine hsis_extinct_critical hB hg (fun i => by have := hr i; have := hrow i; grind)
      (fun i => by have := hr i; have := hg i; grind) hd hv (fun j => ?_) hx i
    rw [h j]
    have := mul_le_right hR (Rat.le_of_lt (hv j)); grind

end Groups

end BioThreshold
