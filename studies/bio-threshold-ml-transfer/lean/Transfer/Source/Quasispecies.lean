import Transfer.Source.SIS
/-
Mutation and selection. A master sequence has fitness `A`, every other sequence has fitness `a`, and
`Q` is the probability of an error-free copy (`Q = q ^ L` for `L` sites copied with fidelity `q`).
-/
namespace BioThreshold

/-! ### Master sequence against the cloud of mutants -/

/-- Frequency of the master after one round of copying, without back mutation. -/
def eigen (Q A a x : Rat) : Rat := Q * A * x / (A * x + a * (1 - x))

/-- The predicted equilibrium frequency of the master. -/
def masterLevel (Q A a : Rat) : Rat := (Q * A - a) / (A - a)

section TwoClass
variable {Q A a : Rat}

/-- **Error threshold.** The predicted frequency is positive exactly when `Q * A > a`. -/
theorem masterLevel_pos_iff (hA : a < A) : 0 < masterLevel Q A a ↔ a < Q * A := by
  unfold masterLevel
  rw [lt_div_iff (show 0 < A - a by grind)]
  constructor <;> intro h <;> grind

/-- The same condition as a bound on the copy probability. -/
theorem error_threshold_ratio (ha : 0 < a) (hA : a < A) : a < Q * A ↔ a / A < Q := by
  rw [div_lt_iff (show 0 < A by grind)]

theorem mean_pos (ha : 0 < a) (hA : a < A) {x : Rat} (h0 : 0 ≤ x) : 0 < A * x + a * (1 - x) := by
  have := Rat.mul_nonneg (show 0 ≤ A - a by grind) h0; grind

theorem eigen_box (ha : 0 < a) (hA : a < A) (hQ0 : 0 < Q) (hQ1 : Q ≤ 1) {x : Rat} (h0 : 0 < x)
    (h1 : x ≤ 1) : 0 < eigen Q A a x ∧ eigen Q A a x ≤ 1 := by
  have hm := mean_pos ha hA (Rat.le_of_lt h0)
  have hAx := Rat.mul_pos (show 0 < A by grind) h0
  refine ⟨div_pos (by have := Rat.mul_pos hQ0 hAx; grind) hm, ?_⟩
  unfold eigen
  rw [div_le_iff hm]
  have h2 := mul_le_right hQ1 (Rat.le_of_lt hAx)
  have h3 := Rat.mul_nonneg (Rat.le_of_lt ha) (show 0 ≤ 1 - x by grind)
  grind

theorem eigen_orbit_box (ha : 0 < a) (hA : a < A) (hQ0 : 0 < Q) (hQ1 : Q ≤ 1) {x : Rat} (h0 : 0 < x)
    (h1 : x ≤ 1) (t : Nat) : 0 < orbit (eigen Q A a) x t ∧ orbit (eigen Q A a) x t ≤ 1 := by
  induction t with
  | zero => exact ⟨h0, h1⟩
  | succ t ih => exact eigen_box ha hA hQ0 hQ1 ih.1 ih.2

/-- Exact error recursion around the predicted equilibrium. -/
theorem eigen_error (ha : 0 < a) (hA : a < A) {x : Rat} (h0 : 0 ≤ x) :
    eigen Q A a x - masterLevel Q A a
      = (x - masterLevel Q A a) * (a / (A * x + a * (1 - x))) := by
  have hm := mean_pos ha hA h0
  have e : masterLevel Q A a * (A - a) = Q * A - a := div_mul_self (by grind)
  generalize masterLevel Q A a = s at *
  unfold eigen
  have hQ : Q * A = a + (A - a) * s := by grind
  rw [hQ]
  generalize hM : A * x + a * (1 - x) = M at *
  have e1 : (a + (A - a) * s) * x / M = (a + (A - a) * s) * x * (1 / M) := by grind
  have e2 : a / M = a * (1 / M) := by grind
  have e3 : 1 / M * M = 1 := div_mul_self hm
  rw [e1, e2]
  generalize 1 / M = u at *
  have e4 : s = s * (u * (A * x + a * (1 - x))) := by rw [hM, e3]; grind
  have : (a + (A - a) * s) * x * u - s * (u * (A * x + a * (1 - x))) = (x - s) * (a * u) := by grind
  grind

/-- **Error catastrophe.** At and beyond the threshold the master sequence is lost from every start. -/
theorem eigen_catastrophe (ha : 0 < a) (hA : a < A) (hQ0 : 0 < Q) (h : Q * A ≤ a) {x : Rat}
    (h0 : 0 < x) (h1 : x ≤ 1) : Vanishes (orbit (eigen Q A a) x) := by
  have hQ1 : Q ≤ 1 := by
    apply Rat.not_lt.1; intro h'
    have := Rat.mul_lt_mul_of_pos_right h' (show 0 < A by grind); grind
  have hbox := eigen_orbit_box ha hA hQ0 hQ1 h0 h1
  refine vanishes_of_quadratic (c := (A - a) / a) (div_pos (by grind) ha)
    (fun t => Rat.le_of_lt (hbox t).1) fun t => ?_
  show eigen Q A a (orbit (eigen Q A a) x t) * _ ≤ _
  obtain ⟨h2, _⟩ := hbox t
  generalize orbit (eigen Q A a) x t = y at *
  have hm := mean_pos ha hA (Rat.le_of_lt h2)
  have e1 : (1 + (A - a) / a * y) = (A * y + a * (1 - y)) / a := by grind
  have e2 : eigen Q A a y * ((A * y + a * (1 - y)) / a) = Q * A * y / a := by
    unfold eigen
    have := div_mul_self (a := Q * A * y) hm
    generalize A * y + a * (1 - y) = M at *
    have e3 : Q * A * y / M * (M / a) = Q * A * y / M * M / a := by grind
    rw [e3, this]
  rw [e1, e2, div_le_iff ha]
  have := mul_le_right h (Rat.le_of_lt h2); grind

/-- Below the threshold the master converges to the predicted level at a geometric rate. -/
theorem eigen_persists_rate (ha : 0 < a) (hA : a < A) (hQ1 : Q ≤ 1) (h : a < Q * A) {x : Rat}
    (h0 : 0 < x) (h1 : x ≤ 1) (t : Nat) :
    (orbit (eigen Q A a) x t - masterLevel Q A a).abs ≤ (x - masterLevel Q A a).abs
      * (a / (a + (A - a) * min x (masterLevel Q A a))) ^ t := by
  have hQ0 : 0 < Q := by
    apply Rat.not_le.1; intro h'
    have := mul_le_right h' (show 0 ≤ A by grind); grind
  have hs := (masterLevel_pos_iff (Q := Q) hA).2 h
  have hbox := eigen_orbit_box ha hA hQ0 hQ1 h0 h1
  have herr : ∀ y, 0 ≤ y → eigen Q A a y - masterLevel Q A a
      = (y - masterLevel Q A a) * (a / (A * y + a * (1 - y))) := fun y hy => eigen_error ha hA hy
  generalize masterLevel Q A a = s at *
  have hAa : 0 < A - a := by grind
  have hms : 0 < min x s := by grind
  have hf0 : ∀ y, 0 ≤ y → 0 < a / (A * y + a * (1 - y)) := fun y hy => div_pos ha (mean_pos ha hA hy)
  have hf1 : ∀ y, 0 ≤ y → a / (A * y + a * (1 - y)) ≤ 1 := fun y hy => by
    rw [div_le_iff (mean_pos ha hA hy)]
    have := Rat.mul_nonneg (Rat.le_of_lt hAa) hy; grind
  have floor : ∀ t, min x s ≤ orbit (eigen Q A a) x t := by
    intro t
    induction t with
    | zero => show _ ≤ x; grind
    | succ t ih =>
      show _ ≤ eigen Q A a (orbit (eigen Q A a) x t)
      have hy := Rat.le_of_lt (hbox t).1
      generalize orbit (eigen Q A a) x t = y at *
      have h4 := herr y hy
      have h5 := hf0 y hy
      have h6 := hf1 y hy
      generalize a / (A * y + a * (1 - y)) = f at *
      by_cases h7 : y ≤ s
      · have := mul_le_left h6 (show 0 ≤ s - y by grind); grind
      · have := Rat.mul_nonneg (show 0 ≤ y - s by grind) (Rat.le_of_lt h5); grind
  induction t with
  | zero => rw [Rat.pow_zero]; show (x - s).abs ≤ _; grind
  | succ t ih =>
    show (eigen Q A a (orbit (eigen Q A a) x t) - s).abs ≤ _
    have hy := Rat.le_of_lt (hbox t).1
    have h4 := floor t
    generalize orbit (eigen Q A a) x t = y at *
    rw [herr y hy, Rat.pow_succ]
    have hD : 0 < a + (A - a) * min x s := by have := Rat.mul_pos hAa hms; grind
    have h5 : a / (A * y + a * (1 - y)) ≤ a / (a + (A - a) * min x s) := by
      rw [div_le_iff (mean_pos ha hA hy)]
      have a1 := mul_le_left h4 (Rat.le_of_lt hAa)
      have a2 := mul_le_left (show a + (A - a) * min x s ≤ A * y + a * (1 - y) by grind)
        (Rat.le_of_lt (div_pos ha hD))
      rw [div_mul_self hD] at a2; exact a2
    have h6 := Rat.le_of_lt (hf0 y hy)
    generalize a / (A * y + a * (1 - y)) = f at *
    have e : ((y - s) * f).abs = (y - s).abs * f := by
      rcases Rat.le_total (a := 0) (b := y - s) with h7 | h7
      · rw [Rat.abs_of_nonneg h7, Rat.abs_of_nonneg (Rat.mul_nonneg h7 h6)]
      · have := Rat.mul_nonneg (show 0 ≤ -(y - s) by grind) h6
        rw [Rat.abs_of_nonpos h7, Rat.abs_of_nonpos (by grind)]; grind
    rw [e]
    have := mul_le_mul' ih h5 h6 (Rat.le_trans (Rat.abs_nonneg (x := y - s)) ih)
    grind

theorem eigen_persists (ha : 0 < a) (hA : a < A) (hQ1 : Q ≤ 1) (h : a < Q * A) {x : Rat}
    (h0 : 0 < x) (h1 : x ≤ 1) : Tends (orbit (eigen Q A a) x) (masterLevel Q A a) := by
  have hs := (masterLevel_pos_iff (Q := Q) hA).2 h
  have hm : 0 < (A - a) * min x (masterLevel Q A a) := Rat.mul_pos (by grind) (by grind)
  exact Vanishes.of_le (eigen_persists_rate ha hA hQ1 h h0 h1)
    ((vanishes_pow (div_nonneg (Rat.le_of_lt ha) (by grind))
      (by rw [div_lt_iff (by grind)]; grind)).const_mul Rat.abs_nonneg)

/-- **Phase transition.** The master is lost from every start exactly when `Q * A ≤ a`. -/
theorem eigen_threshold (ha : 0 < a) (hA : a < A) (hQ0 : 0 < Q) (hQ1 : Q ≤ 1) :
    (∀ x, 0 < x → x ≤ 1 → Vanishes (orbit (eigen Q A a) x)) ↔ Q * A ≤ a := by
  refine ⟨fun h => ?_, fun h x h0 h1 => eigen_catastrophe ha hA hQ0 h h0 h1⟩
  apply Rat.not_lt.1
  intro hlt
  have hs := (masterLevel_pos_iff (Q := Q) hA).2 hlt
  have hs1 : masterLevel Q A a ≤ 1 := by
    unfold masterLevel
    rw [div_le_iff (by grind)]
    have := mul_le_right hQ1 (show 0 ≤ A by grind); grind
  have hfix : ∀ t, orbit (eigen Q A a) (masterLevel Q A a) t = masterLevel Q A a := by
    intro t
    induction t with
    | zero => rfl
    | succ t ih =>
      show eigen Q A a _ = _
      rw [ih]
      have := eigen_error (Q := Q) ha hA (Rat.le_of_lt hs); grind
  exact not_vanishes_of_floor hs (fun t => by rw [hfix t]; exact Rat.le_refl) (h _ hs hs1)

end TwoClass

/-! ### The longest genome that can be maintained -/

section Length
variable {q s : Rat}

/-- `M` is the ceiling as soon as the threshold holds at `M` and fails at `M + 1`. -/
theorem length_ceiling (hq0 : 0 < q) (hq1 : q ≤ 1) (hs : 0 < s) {M : Nat} (h1 : 1 < s * q ^ M)
    (h2 : s * q ^ (M + 1) ≤ 1) (L : Nat) : 1 < s * q ^ L ↔ L ≤ M := by
  constructor
  · intro h
    apply Nat.le_of_not_lt
    intro hlt
    have h3 := mul_le_left (pow_le_pow_of_le_one (Rat.le_of_lt hq0) hq1 (show M + 1 ≤ L by omega))
      (Rat.le_of_lt hs)
    grind
  · intro h
    have h3 := mul_le_left (pow_le_pow_of_le_one (Rat.le_of_lt hq0) hq1 h) (Rat.le_of_lt hs)
    grind

/-- A bound on the genome length without logarithms. -/
theorem length_lt (hq0 : 0 < q) (hq1 : q ≤ 1) {L : Nat} (h : 1 < s * q ^ L) :
    (L : Rat) * ((1 - q) / q) < s - 1 := by
  have h1 := pow_le_harmonic hq0 hq1 L
  have hd : 0 ≤ (1 - q) / q * (L : Rat) :=
    Rat.mul_nonneg (div_nonneg (by grind) hq0) Rat.natCast_nonneg
  rw [le_div_iff (by grind)] at h1
  have hp := Rat.pow_pos (n := L) hq0
  have h2 : q ^ L * (1 + (1 - q) / q * (L : Rat)) < q ^ L * s := by grind
  have := Rat.lt_of_mul_lt_mul_left h2 (Rat.le_of_lt hp)
  grind

/-- With imperfect copying a longest maintainable genome always exists. -/
theorem exists_length_ceiling (hq0 : 0 < q) (hq1 : q < 1) (hs : 1 < s) :
    ∃ M : Nat, ∀ L : Nat, 1 < s * q ^ L ↔ L ≤ M := by
  obtain ⟨T, hT⟩ := vanishes_pow (Rat.le_of_lt hq0) hq1 (1 / s) (div_pos (by decide) (by grind))
  have hbad : s * q ^ T ≤ 1 := by
    have h1 : q ^ T < 1 / s := hT T (Nat.le_refl T)
    have := (lt_div_iff (show 0 < s by grind)).1 h1; grind
  clear hT
  induction T with
  | zero => rw [Rat.pow_zero] at hbad; grind
  | succ T ih =>
    by_cases h : s * q ^ T ≤ 1
    · exact ih h
    · exact ⟨T, length_ceiling hq0 (Rat.le_of_lt hq1) (by grind) (Rat.not_le.1 h) hbad⟩

/-- **Length paradox.** A genome longer than the ceiling of fidelity `q` needs a strictly better
copying fidelity. -/
theorem longer_needs_fidelity (hs : 0 < s) {M : Nat} (hM : ∀ L : Nat, 1 < s * q ^ L ↔ L ≤ M)
    {q' : Rat} (hq0' : 0 ≤ q') {L : Nat} (hL : M < L) (h : 1 < s * q' ^ L) : q < q' := by
  apply Rat.not_le.1
  intro hle
  have h1 := mul_le_left (pow_le_pow_left hq0' hle L) (Rat.le_of_lt hs)
  have := (hM L).1 (by grind)
  omega

end Length

/-! ### Any finite set of sequence classes, with back mutation -/

section Classes
variable {n : Nat}

/-- Frequencies after one round. `M k s` is the probability that a copy of class `s` lands in class
`k`; class `0` is the master. -/
def qstep (M : Mat (n + 1)) (A a : Rat) (x : Vec (n + 1)) : Vec (n + 1) := fun k =>
  (M k 0 * (A * x 0) + sum fun s : Fin n => M k s.succ * (a * x s.succ)) / (A * x 0 + a * (1 - x 0))

structure Simplex (x : Vec (n + 1)) : Prop where
  nonneg : ∀ i, 0 ≤ x i
  total : sum x = 1

variable {M : Mat (n + 1)} {A a : Rat}

theorem Simplex.le_one {x : Vec (n + 1)} (h : Simplex x) (i : Fin (n + 1)) : x i ≤ 1 := by
  have := le_sum h.nonneg i; rw [h.total] at this; exact this

theorem Simplex.tail {x : Vec (n + 1)} (h : Simplex x) : (sum fun s : Fin n => x s.succ) = 1 - x 0 := by
  have := h.total; rw [sum_succ] at this; grind

theorem qstep_simplex (ha : 0 < a) (hA : a < A) (hM : Nonneg M) (hc : ∀ s, (sum fun k => M k s) = 1)
    {x : Vec (n + 1)} (hx : Simplex x) : Simplex (qstep M A a x) := by
  have hm := mean_pos ha hA (hx.nonneg 0)
  refine ⟨fun k => ?_, ?_⟩
  · refine div_nonneg ?_ hm
    have h1 := Rat.mul_nonneg (hM k 0) (Rat.mul_nonneg (show 0 ≤ A by grind) (hx.nonneg 0))
    have h2 := sum_nonneg fun s : Fin n =>
      Rat.mul_nonneg (hM k s.succ) (Rat.mul_nonneg (Rat.le_of_lt ha) (hx.nonneg s.succ))
    grind
  · have e1 : sum (qstep M A a x) = (sum fun k =>
        M k 0 * (A * x 0) + sum fun s : Fin n => M k s.succ * (a * x s.succ)) *
          (1 / (A * x 0 + a * (1 - x 0))) := by
      rw [← sum_mul]; exact sum_congr fun k => by simp only [qstep]; grind
    have e2 : (sum fun k => M k 0 * (A * x 0) + sum fun s : Fin n => M k s.succ * (a * x s.succ))
        = A * x 0 + a * (1 - x 0) := by
      rw [sum_add, sum_mul, hc 0, sum_comm, sum_congr fun s : Fin n => sum_mul _ fun k => M k s.succ,
        sum_congr fun s : Fin n => by rw [hc s.succ, Rat.one_mul], mul_sum, hx.tail]
      grind
    rw [e1, e2]
    have := div_mul_self (a := 1) hm; grind

theorem qstep_orbit_simplex (ha : 0 < a) (hA : a < A) (hM : Nonneg M)
    (hc : ∀ s, (sum fun k => M k s) = 1) {x : Vec (n + 1)} (hx : Simplex x) (t : Nat) :
    Simplex (orbit (qstep M A a) x t) := by
  induction t with
  | zero => exact hx
  | succ t ih => exact qstep_simplex ha hA hM hc ih

theorem eigen_mono {Q : Rat} (ha : 0 < a) (hA : a < A) (hQ : 0 ≤ Q) {x y : Rat} (h0 : 0 ≤ x)
    (h : x ≤ y) : eigen Q A a x ≤ eigen Q A a y := by
  have hx := mean_pos ha hA h0
  have hy := mean_pos ha hA (Rat.le_trans h0 h)
  unfold eigen
  rw [div_le_iff hx]
  have e : Q * A * y / (A * y + a * (1 - y)) * (A * x + a * (1 - x))
      = Q * A * y * (A * x + a * (1 - x)) / (A * y + a * (1 - y)) := by
    generalize A * y + a * (1 - y) = m; grind
  rw [e, le_div_iff hy]
  have := Rat.mul_nonneg (Rat.mul_nonneg (Rat.mul_nonneg hQ (show 0 ≤ A by grind)) (Rat.le_of_lt ha))
    (show 0 ≤ y - x by grind)
  grind

/-- Back mutation only helps: the full model keeps at least the master frequency of the two-class
model, at every time. -/
theorem master_ge_eigen (ha : 0 < a) (hA : a < A) (hM : Nonneg M) (hc : ∀ s, (sum fun k => M k s) = 1)
    (hQ : 0 < M 0 0) {x : Vec (n + 1)} (hx : Simplex x) (h0 : 0 < x 0) (t : Nat) :
    orbit (eigen (M 0 0) A a) (x 0) t ≤ orbit (qstep M A a) x t 0 := by
  have hQ1 : M 0 0 ≤ 1 := by have := le_sum (fun k => hM k 0) 0; rw [hc 0] at this; exact this
  induction t with
  | zero => exact Rat.le_refl
  | succ t ih =>
    have hs := qstep_orbit_simplex ha hA hM hc hx t
    have h1 := (eigen_orbit_box ha hA hQ hQ1 h0 (hx.le_one 0) t).1
    refine Rat.le_trans (eigen_mono ha hA (Rat.le_of_lt hQ) (Rat.le_of_lt h1) ih) ?_
    show eigen _ _ _ _ ≤ qstep M A a (orbit (qstep M A a) x t) 0
    generalize orbit (qstep M A a) x t = y at *
    unfold eigen qstep
    have hm := mean_pos ha hA (hs.nonneg 0)
    rw [div_le_iff hm, div_mul_self hm]
    have h2 := sum_nonneg fun s : Fin n =>
      Rat.mul_nonneg (hM 0 s.succ) (Rat.mul_nonneg (Rat.le_of_lt ha) (hs.nonneg s.succ))
    grind

/-- Below the threshold the master stays above every level smaller than the predicted one. -/
theorem master_persists (ha : 0 < a) (hA : a < A) (hM : Nonneg M) (hc : ∀ s, (sum fun k => M k s) = 1)
    (h : a < M 0 0 * A) {x : Vec (n + 1)} (hx : Simplex x) (h0 : 0 < x 0) {e : Rat} (he : 0 < e) :
    ∃ T, ∀ t, T ≤ t → masterLevel (M 0 0) A a - e < orbit (qstep M A a) x t 0 := by
  have hQ1 : M 0 0 ≤ 1 := by have := le_sum (fun k => hM k 0) 0; rw [hc 0] at this; exact this
  have hQ0 : 0 < M 0 0 := by
    apply Rat.not_le.1; intro h'
    have := mul_le_right h' (show 0 ≤ A by grind); grind
  obtain ⟨T, hT⟩ := eigen_persists ha hA hQ1 h h0 (hx.le_one 0) e he
  refine ⟨T, fun t ht => ?_⟩
  have h1 : (orbit (eigen (M 0 0) A a) (x 0) t - masterLevel (M 0 0) A a).abs < e := hT t ht
  have h2 := master_ge_eigen ha hA hM hc hQ0 hx h0 t
  have h3 : -(orbit (eigen (M 0 0) A a) (x 0) t - masterLevel (M 0 0) A a)
      ≤ (orbit (eigen (M 0 0) A a) (x 0) t - masterLevel (M 0 0) A a).abs := by
    simp only [Rat.abs]; grind
  grind

/-- **Catastrophe with back mutation.** Beyond the threshold, if back mutation into the master has
probability at most `β` per copy, the master falls below every level above `X`, where
`(A - a) X^2 ≥ a β`. -/
theorem master_collapses (ha : 0 < a) (hA : a < A) (hM : Nonneg M)
    (hc : ∀ s, (sum fun k => M k s) = 1) (h : M 0 0 * A ≤ a) {β X : Rat} (hβ0 : 0 ≤ β)
    (hβ : ∀ s : Fin n, M 0 s.succ ≤ β) (hX0 : 0 < X) (hX1 : (A - a) * X ≤ a)
    (hX : a * β ≤ (A - a) * (X * X)) {x : Vec (n + 1)} (hx : Simplex x) {e : Rat} (he : 0 < e) :
    ∃ T, ∀ t, T ≤ t → orbit (qstep M A a) x t 0 < X + e := by
  have hD : 0 < A - a := by grind
  let r : Rat := 1 - (A - a) * X / a
  have hcX : 0 < (A - a) * X / a := div_pos (Rat.mul_pos hD hX0) ha
  have hr0 : 0 ≤ r := by
    have : (A - a) * X / a ≤ 1 := (div_le_iff ha).2 (by grind)
    show 0 ≤ 1 - _; grind
  have hr1 : r < 1 := by show 1 - _ < 1; grind
  have hra : r * a = a - (A - a) * X := by
    have := div_mul_self (a := (A - a) * X) ha
    show (1 - _) * a = _; grind
  have key : ∀ t, orbit (qstep M A a) x t 0 ≤ X + r ^ t := by
    intro t
    induction t with
    | zero => rw [Rat.pow_zero]; have := hx.le_one 0; show x 0 ≤ _; grind
    | succ t ih =>
      have hs := qstep_orbit_simplex ha hA hM hc hx t
      show qstep M A a (orbit (qstep M A a) x t) 0 ≤ _
      generalize orbit (qstep M A a) x t = y at *
      have hy0 := hs.nonneg 0
      have hm := mean_pos ha hA hy0
      have hp : 0 ≤ r ^ t := Rat.pow_nonneg hr0
      have h1 : (sum fun s : Fin n => M 0 s.succ * (a * y s.succ)) ≤ β * (a * (1 - y 0)) := by
        rw [← hs.tail, ← mul_sum, ← mul_sum]
        exact sum_le fun s => mul_le_right (hβ s) (Rat.mul_nonneg (Rat.le_of_lt ha) (hs.nonneg _))
      have h2 := mul_le_right h hy0
      unfold qstep
      rw [div_le_iff hm, Rat.pow_succ]
      have h3 := Rat.mul_nonneg (Rat.mul_nonneg hβ0 (Rat.le_of_lt ha)) hy0
      -- numerator is at most `a y + a β ≤ a y + (A - a) X^2`
      generalize r ^ t = p at *
      generalize y 0 = z at *
      have h4 : (X + p * r) * (A * z + a * (1 - z)) = (X + p * r) * a + (X + p * r) * ((A - a) * z) := by
        grind
      have h5 : a * z + (A - a) * (X * X) ≤ (X + p * r) * (A * z + a * (1 - z)) := by
        rw [h4]
        have h6 := Rat.mul_nonneg (Rat.mul_nonneg hp hr0) (Rat.mul_nonneg (Rat.le_of_lt hD) hy0)
        have h7 : (X + p * r) * a = X * a + p * (a - (A - a) * X) := by rw [← hra]; grind
        rw [h7]
        -- `(X + p - z) (a - (A - a) X) ≥ 0`
        have h8 := Rat.mul_nonneg (show 0 ≤ X + p - z by grind) (show 0 ≤ a - (A - a) * X by grind)
        grind
      grind
  obtain ⟨T, hT⟩ := vanishes_pow hr0 hr1 e he
  refine ⟨T, fun t ht => ?_⟩
  have h1 := key t
  have h2 : r ^ t < e := hT t ht
  grind

/-- **Envelope.** Let `m` low classes have a joint upper profile `X` that one round cannot raise even
if every other sequence sat in its worst class. Then each low class ends below its profile. -/
theorem envelope (ha : 0 < a) (hA : a < A) (hM : Nonneg M) (hc : ∀ s, (sum fun k => M k s) = 1)
    {X β : Vec (n + 1)} {low : Fin (n + 1) → Bool} (hX : ∀ k, 0 < X k) (hβ : ∀ k, 0 < β k)
    (hout : ∀ k s, low k = true → low s = false → M k s * a ≤ β k)
    (h0 : low 0 = true)
    (hin : ∀ k, low k = true → (sum fun s : Fin (n + 1) => if low s = true then
      M k s * ((if s = 0 then A else a) * X s) else 0) + β k ≤ a * X k)
    {x : Vec (n + 1)} (hx : Simplex x) {e : Rat} (he : 0 < e) {k : Fin (n + 1)} (hk : low k = true) :
    ∃ T, ∀ t, T ≤ t → orbit (qstep M A a) x t k < X k + e := by
  -- a common contraction factor `1 - d`
  obtain ⟨d', hd', h1⟩ := exists_common_pos (f := fun k => β k / (a * X k))
    fun k => div_pos (hβ k) (Rat.mul_pos ha (hX k))
  obtain ⟨c', hc', h2⟩ := exists_common_pos hX
  let d : Rat := min d' 1
  have hd0 : 0 < d := by show 0 < min _ _; grind
  have hd1 : d ≤ 1 := by show min _ _ ≤ 1; grind
  have hdβ : ∀ k, d * (a * X k) ≤ β k := fun k => by
    have h3 := (le_div_iff (Rat.mul_pos ha (hX k))).1 (h1 k)
    have h4 := mul_le_right (show d ≤ d' by show min _ _ ≤ _; grind) (Rat.le_of_lt (Rat.mul_pos ha (hX k)))
    grind
  let C : Rat := 1 / c'
  have hC : 0 < C := div_pos (by decide) hc'
  have hCX : ∀ k, 1 ≤ C * X k := fun k => by
    have := mul_le_left (h2 k) (Rat.le_of_lt hC)
    have e1 : C * c' = 1 := div_mul_self hc'
    grind
  have key : ∀ t k, low k = true → orbit (qstep M A a) x t k ≤ (1 + C * (1 - d) ^ t) * X k := by
    intro t
    induction t with
    | zero =>
      intro k _
      rw [Rat.pow_zero]
      have := hx.le_one k; have := hCX k; have := hX k
      show x k ≤ _; grind
    | succ t ih =>
      intro k hk
      have hs := qstep_orbit_simplex ha hA hM hc hx t
      show qstep M A a (orbit (qstep M A a) x t) k ≤ _
      generalize orbit (qstep M A a) x t = y at *
      have hy0 := hs.nonneg 0
      have hm := mean_pos ha hA hy0
      have hp : 0 ≤ C * (1 - d) ^ t := Rat.mul_nonneg (Rat.le_of_lt hC) (Rat.pow_nonneg (by grind))
      rw [Rat.pow_succ]
      have e1 : C * ((1 - d) ^ t * (1 - d)) = C * (1 - d) ^ t * (1 - d) := by grind
      rw [e1]
      generalize C * (1 - d) ^ t = p at *
      let f : Fin (n + 1) → Rat := fun s => if s = 0 then A else a
      have hf : ∀ s, 0 ≤ f s := fun s => by
        show 0 ≤ if s = 0 then A else a; split <;> grind
      -- numerator as one sum
      have e2 : M k 0 * (A * y 0) + (sum fun s : Fin n => M k s.succ * (a * y s.succ))
          = sum fun s => M k s * (f s * y s) := by
        rw [sum_succ]
        have : ∀ s : Fin n, f s.succ = a := fun s => by simp [f, Fin.succ_ne_zero]
        rw [show f 0 = A by simp [f], sum_congr fun s : Fin n => by rw [← this s]]
      have h3 : (sum fun s => M k s * (f s * y s)) ≤ (1 + p) *
          (sum fun s => if low s = true then M k s * (f s * X s) else 0) + β k * sum y := by
        rw [← mul_sum, ← mul_sum, ← sum_add]
        refine sum_le fun s => ?_
        by_cases hls : low s = true
        · simp only [hls, ite_true]
          have a1 := mul_le_left (mul_le_left (ih s hls) (hf s)) (hM k s)
          have a2 := Rat.mul_nonneg (Rat.le_of_lt (hβ k)) (hs.nonneg s)
          grind
        · have hls' : low s = false := by simpa using hls
          have hs0 : s ≠ 0 := fun h => by rw [h, h0] at hls'; cases hls'
          have a1 := mul_le_right (hout k s hk hls') (hs.nonneg s)
          have a2 : f s = a := by simp [f, hs0]
          simp only [hls', a2]
          grind
      have h4 := hin k hk
      rw [hs.total] at h3
      unfold qstep
      rw [e2, div_le_iff hm]
      have h5 := hdβ k
      have h6 := mul_le_left h4 (show 0 ≤ 1 + p by grind)
      have h7 := mul_le_left h5 hp
      have hXk := hX k
      -- mean fitness is at least `a`
      have h8 := mul_le_left (show a ≤ A * y 0 + a * (1 - y 0) by
        have := Rat.mul_nonneg (show 0 ≤ A - a by grind) hy0; grind)
        (show 0 ≤ (1 + p * (1 - d)) * X k from
          Rat.mul_nonneg (by have := Rat.mul_nonneg hp (show 0 ≤ 1 - d by grind); grind)
            (Rat.le_of_lt hXk))
      refine Rat.le_trans (Rat.le_trans h3 ?_) h8
      show (1 + p) * (sum fun s => if low s = true then
        M k s * ((if s = 0 then A else a) * X s) else 0) + β k * 1 ≤ _
      generalize (sum fun s => if low s = true then
        M k s * ((if s = 0 then A else a) * X s) else 0) = S at *
      grind
  have hXk := hX k
  obtain ⟨T, hT⟩ := ((vanishes_pow (r := 1 - d) (by grind) (by grind)).const_mul
    (Rat.le_of_lt (Rat.mul_pos hC hXk))) e he
  refine ⟨T, fun t ht => ?_⟩
  have h1 := key t k hk
  have h2 : C * X k * (1 - d) ^ t < e := hT t ht
  grind

end Classes

end BioThreshold
