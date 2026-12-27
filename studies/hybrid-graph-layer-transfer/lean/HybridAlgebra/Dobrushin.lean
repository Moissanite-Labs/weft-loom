import HybridAlgebra.Kernel
/-
Dobrushin's coefficient, the contraction theorem, its sharpness, and the erasure of exact
invariants by strictly contractive channels.
-/
namespace HybridAlgebra

section
variable {α β γ : Type} [Enum α] [Enum β] [Enum γ]

/-- `ℓ₁` distance between two rows. -/
def rowGap (P : α → β → Rat) (i j : α) : Rat := norm1 fun k => P i k - P j k

/-- Dobrushin's coefficient `½ max_{i,j} ∑_k |P i k - P j k|`. -/
def alpha (P : α → β → Rat) : Rat :=
  1 / 2 * lmax ((Enum.elems : List (α × α)).map fun p => rowGap P p.1 p.2)

theorem rowGap_le (P : α → β → Rat) (i j : α) : rowGap P i j ≤ 2 * alpha P := by
  have := le_lmax (List.mem_map.2 ⟨(i, j), Enum.complete (i, j), rfl⟩ :
    rowGap P i j ∈ (Enum.elems : List (α × α)).map fun p => rowGap P p.1 p.2)
  unfold alpha; grind

theorem tv_row_le (P : α → β → Rat) (i j : α) : tv (P i) (P j) ≤ alpha P := by
  have := rowGap_le P i j
  unfold rowGap at this
  unfold tv; grind

theorem alpha_nonneg (P : α → β → Rat) : 0 ≤ alpha P := by
  have := lmax_nonneg ((Enum.elems : List (α × α)).map fun p => rowGap P p.1 p.2)
  unfold alpha; grind

/-- An upper bound on every pair of rows is an upper bound on the coefficient. -/
theorem alpha_le {P : α → β → Rat} {c : Rat} (hc : 0 ≤ c) (h : ∀ i j, tv (P i) (P j) ≤ c) :
    alpha P ≤ c := by
  have : lmax ((Enum.elems : List (α × α)).map fun p => rowGap P p.1 p.2) ≤ 2 * c := by
    refine lmax_le (by grind) fun x hx => ?_
    obtain ⟨p, _, rfl⟩ := List.mem_map.1 hx
    have := h p.1 p.2
    unfold tv at this; unfold rowGap; grind
  unfold alpha; grind

/-- The maximum is attained by a pair of rows unless it is zero. -/
theorem alpha_attained (P : α → β → Rat) : alpha P = 0 ∨ ∃ i j, tv (P i) (P j) = alpha P := by
  rcases lmax_mem ((Enum.elems : List (α × α)).map fun p => rowGap P p.1 p.2) with h | h
  · left; unfold alpha; rw [h, Rat.mul_zero]
  · right
    obtain ⟨p, _, e⟩ := List.mem_map.1 h
    exact ⟨p.1, p.2, by unfold alpha; rw [← e]; rfl⟩

theorem alpha_le_one {P : α → β → Rat} (hP : Stochastic P) : alpha P ≤ 1 :=
  alpha_le (by decide) fun i j => tv_le_one (IsDist.row hP i) (IsDist.row hP j)

/-- **Contraction, signed form.** A signed vector of total mass zero shrinks by the factor
`alpha P`. The matrix need not be stochastic. -/
theorem contraction_signed (P : α → β → Rat) {d : α → Rat} (hd : sum d = 0) :
    norm1 (push d P) ≤ alpha P * norm1 d := by
  -- `d = p - q` with nonnegative parts of equal mass `m`
  obtain ⟨m, hm⟩ : ∃ m, m = 1 / 2 * norm1 d := ⟨_, rfl⟩
  obtain ⟨p, hpd⟩ : ∃ p : α → Rat, ∀ a, p a = 1 / 2 * ((d a).abs + d a) := ⟨_, fun _ => rfl⟩
  obtain ⟨q, hqd⟩ : ∃ q : α → Rat, ∀ a, q a = 1 / 2 * ((d a).abs - d a) := ⟨_, fun _ => rfl⟩
  have hp0 : ∀ a, 0 ≤ p a := fun a => by rw [hpd]; simp only [Rat.abs]; grind
  have hq0 : ∀ a, 0 ≤ q a := fun a => by rw [hqd]; simp only [Rat.abs]; grind
  have hp : sum p = m := by
    rw [sum_congr hpd, mul_sum, sum_add, hd, Rat.add_zero, hm]; rfl
  have hq : sum q = m := by
    rw [sum_congr hqd, mul_sum, sum_sub, hd, hm]
    show 1 / 2 * (norm1 d - 0) = 1 / 2 * norm1 d
    grind
  have hm0 : 0 ≤ m := by have := norm1_nonneg d; grind
  -- pair every unit of `p` with every unit of `q`
  have key : ∀ b, m * push d P b = sum fun a => sum fun c => p a * q c * (P a b - P c b) := by
    intro b
    have e1 : (sum fun a => sum fun c => p a * q c * (P a b - P c b))
        = sum q * push p P b - sum p * push q P b := by
      have h1 : ∀ a, (sum fun c => p a * q c * (P a b - P c b))
          = sum q * (p a * P a b) - push q P b * p a := by
        intro a
        unfold push
        rw [← sum_mul, ← sum_mul, ← sum_sub]
        exact sum_congr fun c => by grind
      rw [sum_congr h1, sum_sub, mul_sum, mul_sum, Rat.mul_comm (push q P b)]; rfl
    have e2 : push d P b = push p P b - push q P b := by
      rw [push_sub]
      exact sum_congr fun a => by simp only [hpd, hqd]; grind
    rw [e1, e2, hp, hq]; grind
  have bound : m * norm1 (push d P) ≤ m * (alpha P * norm1 d) := by
    have h1 : m * norm1 (push d P)
        = sum fun b => (sum fun a => sum fun c => p a * q c * (P a b - P c b)).abs := by
      unfold norm1
      rw [← mul_sum]
      refine sum_congr fun b => ?_
      rw [← key b]
      by_cases hs : 0 ≤ push d P b
      · rw [Rat.abs_of_nonneg hs, Rat.abs_of_nonneg (Rat.mul_nonneg hm0 hs)]
      · have hs' : 0 ≤ -push d P b := by grind
        have := Rat.mul_nonneg hm0 hs'
        rw [Rat.abs_of_nonpos (by grind), Rat.abs_of_nonpos (by grind)]; grind
    have h2 : ∀ b, (sum fun a => sum fun c => p a * q c * (P a b - P c b)).abs
        ≤ sum fun a => sum fun c => p a * q c * (P a b - P c b).abs := by
      intro b
      refine Rat.le_trans (abs_sum_le _) (sum_le fun a => Rat.le_trans (abs_sum_le _) (sum_le fun c => ?_))
      have hpq := Rat.mul_nonneg (hp0 a) (hq0 c)
      by_cases hs : 0 ≤ P a b - P c b
      · rw [Rat.abs_of_nonneg hs, Rat.abs_of_nonneg (Rat.mul_nonneg hpq hs)]; exact Rat.le_refl
      · have hs' : 0 ≤ -(P a b - P c b) := by grind
        have := Rat.mul_nonneg hpq hs'
        rw [Rat.abs_of_nonpos (by grind), Rat.abs_of_nonpos (by grind)]; grind
    have h3 : (sum fun b => sum fun a => sum fun c => p a * q c * (P a b - P c b).abs)
        = sum fun a => sum fun c => p a * q c * rowGap P a c := by
      rw [sum_comm]
      refine sum_congr fun a => ?_
      rw [sum_comm]
      exact sum_congr fun c => mul_sum _ _
    have h4 : (sum fun a => sum fun c => p a * q c * rowGap P a c)
        ≤ sum fun a => sum fun c => p a * q c * (2 * alpha P) :=
      sum_le fun a => sum_le fun c =>
        Rat.mul_le_mul_of_nonneg_left (rowGap_le P a c) (Rat.mul_nonneg (hp0 a) (hq0 c))
    have h5 : (sum fun a => sum fun c => p a * q c * (2 * alpha P)) = m * (alpha P * norm1 d) := by
      have : ∀ a, (sum fun c => p a * q c * (2 * alpha P)) = p a * (sum q * (2 * alpha P)) := by
        intro a
        rw [← sum_mul, ← mul_sum]
        exact sum_congr fun c => by grind
      rw [sum_congr this, sum_mul, hp, hq]
      grind
    rw [h1]
    exact Rat.le_trans (sum_le h2) (h3 ▸ h5 ▸ h4)
  by_cases hm : 0 < m
  · exact Rat.le_of_mul_le_mul_left bound hm
  · -- zero vector
    have hz : norm1 d = 0 := by have := norm1_nonneg d; grind
    have : norm1 (push d P) = 0 :=
      (sum_eq_zero_iff fun _ => Rat.abs_nonneg).2 fun b => by
        have : push d P b = 0 := (sum_congr fun a => by
          rw [norm1_eq_zero hz a, Rat.zero_mul]).trans sum_zero
        rw [this]; rfl
    rw [this, hz, Rat.mul_zero]; exact Rat.le_refl

/-- **Dobrushin contraction, one step.** -/
theorem dobrushin_contraction (P : α → β → Rat) {μ ν : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) :
    norm1 (fun b => push μ P b - push ν P b) ≤ alpha P * norm1 fun a => μ a - ν a := by
  have : (fun b => push μ P b - push ν P b) = push (fun a => μ a - ν a) P := funext (push_sub μ ν P)
  rw [this]
  exact contraction_signed P (by rw [sum_sub, hμ.total, hν.total]; grind)

theorem tv_push_le (P : α → β → Rat) {μ ν : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) :
    tv (push μ P) (push ν P) ≤ alpha P * tv μ ν := by
  have := dobrushin_contraction P hμ hν
  unfold tv; grind

/-- **Dobrushin contraction, `L` steps.** -/
theorem dobrushin_contraction_pow {P : α → α → Rat} (hP : Stochastic P) {μ ν : α → Rat}
    (hμ : IsDist μ) (hν : IsDist ν) (L : Nat) :
    norm1 (fun a => run P μ L a - run P ν L a) ≤ alpha P ^ L * norm1 fun a => μ a - ν a := by
  induction L with
  | zero => rw [Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
  | succ L ih =>
    refine Rat.le_trans (dobrushin_contraction P (hμ.run hP L) (hν.run hP L)) ?_
    rw [Rat.pow_succ, Rat.mul_comm (alpha P ^ L), Rat.mul_assoc]
    exact Rat.mul_le_mul_of_nonneg_left ih (alpha_nonneg P)

theorem tv_run_le {P : α → α → Rat} (hP : Stochastic P) {μ ν : α → Rat}
    (hμ : IsDist μ) (hν : IsDist ν) (L : Nat) :
    tv (run P μ L) (run P ν L) ≤ alpha P ^ L * tv μ ν := by
  have := dobrushin_contraction_pow hP hμ hν L
  unfold tv; grind

/-- The coefficient is submultiplicative under composition. -/
theorem alpha_comp_le {P : α → β → Rat} (hP : Stochastic P) (Q : β → γ → Rat) :
    alpha (comp P Q) ≤ alpha P * alpha Q := by
  refine alpha_le (Rat.mul_nonneg (alpha_nonneg P) (alpha_nonneg Q)) fun i j => ?_
  refine Rat.le_trans (tv_push_le Q (IsDist.row hP i) (IsDist.row hP j)) ?_
  rw [Rat.mul_comm (alpha P)]
  exact Rat.mul_le_mul_of_nonneg_left (tv_row_le P i j) (alpha_nonneg Q)

/-- **The coefficient is the best constant.** No smaller factor works for all pairs of laws. -/
theorem alpha_least [DecidableEq α] {P : α → β → Rat} {c : Rat} (hc : 0 ≤ c)
    (h : ∀ μ ν : α → Rat, IsDist μ → IsDist ν → tv (push μ P) (push ν P) ≤ c * tv μ ν) :
    alpha P ≤ c := by
  refine alpha_le hc fun i j => ?_
  have h1 := h _ _ (IsDist.dirac i) (IsDist.dirac j)
  rw [push_dirac, push_dirac] at h1
  have := Rat.mul_le_mul_of_nonneg_left (tv_le_one (IsDist.dirac i) (IsDist.dirac j)) hc
  grind

theorem pow_le_one {a : Rat} (h0 : 0 ≤ a) (h1 : a ≤ 1) (L : Nat) : a ^ L ≤ 1 := by
  induction L with
  | zero => rw [Rat.pow_zero]; exact Rat.le_refl
  | succ L ih =>
    rw [Rat.pow_succ]
    have := Rat.mul_le_mul_of_nonneg_left h1 (Rat.pow_nonneg (n := L) h0)
    grind

theorem pow_succ_le {a : Rat} (h0 : 0 ≤ a) (h1 : a ≤ 1) (L : Nat) : a ^ (L + 1) ≤ a := by
  rw [Rat.pow_succ]
  have := Rat.mul_le_mul_of_nonneg_right (pow_le_one h0 h1 L) h0
  grind

/-- Exact form of geometric decay: `a^L (1 + L (1 - a)) ≤ 1`. -/
theorem pow_mul_linear_le {a : Rat} (h0 : 0 ≤ a) (L : Nat) :
    a ^ L * (1 + (L : Rat) * (1 - a)) ≤ 1 := by
  induction L with
  | zero => rw [Rat.pow_zero]; simp; grind
  | succ L ih =>
    refine Rat.le_trans ?_ ih
    rw [Rat.pow_succ, Rat.mul_assoc]
    refine Rat.mul_le_mul_of_nonneg_left ?_ (Rat.pow_nonneg h0)
    rw [Rat.natCast_add]
    have hL : (0 : Rat) ≤ (L : Rat) := Rat.natCast_nonneg
    have hsq : 0 ≤ (1 - a) * (1 - a) := by
      rcases Rat.le_total (a := a) (b := 1) with h | h
      · exact Rat.mul_nonneg (by grind) (by grind)
      · have := Rat.mul_nonneg (show 0 ≤ a - 1 by grind) (show 0 ≤ a - 1 by grind); grind
    have := Rat.mul_nonneg hL hsq
    grind

theorem mul_den_eq_num (x : Rat) : x * (x.den : Rat) = (x.num : Rat) := by
  have h : (x.den : Rat) ≠ 0 := fun h => x.den_nz (Rat.natCast_eq_zero_iff.1 h)
  have : x = (x.num : Rat) / (x.den : Rat) := by
    rw [← Rat.mkRat_eq_div, Rat.mkRat_self]
  grind

/-- Powers of a number below 1 fall below any positive level, and stay there. -/
theorem pow_eventually_lt {a e : Rat} (h0 : 0 ≤ a) (h1 : a < 1) (he : 0 < e) :
    ∃ N : Nat, ∀ L, N ≤ L → a ^ L < e := by
  have hd : 0 < (1 - a) * e := Rat.mul_pos (by grind) he
  refine ⟨((1 - a) * e).den, fun L hL => ?_⟩
  have hge : 1 ≤ (L : Rat) * ((1 - a) * e) := by
    have hnum : (1 : Rat) ≤ (((1 - a) * e).num : Rat) := by
      have : 0 < ((1 - a) * e).num := by
        have h1 : 0 ≤ ((1 - a) * e).num := Rat.num_nonneg.2 (Rat.le_of_lt hd)
        have h2 : ((1 - a) * e).num ≠ 0 := fun h => by
          have := Rat.num_eq_zero.1 h; grind
        omega
      exact_mod_cast (show (1 : Int) ≤ _ by omega)
    have hden : ((1 - a) * e) * (((1 - a) * e).den : Rat) = (((1 - a) * e).num : Rat) :=
      mul_den_eq_num _
    have hL' : (((1 - a) * e).den : Rat) ≤ (L : Rat) := Rat.natCast_le_natCast.2 hL
    have := Rat.mul_le_mul_of_nonneg_right hL' (Rat.le_of_lt hd)
    grind
  have hlin := pow_mul_linear_le h0 L
  apply Classical.byContradiction
  intro hn
  have hn' : e ≤ a ^ L := Rat.not_lt.1 hn
  have hfac : 0 ≤ 1 + (L : Rat) * (1 - a) := by
    have := Rat.mul_nonneg (Rat.natCast_nonneg (a := L)) (show 0 ≤ 1 - a by grind); grind
  have := Rat.mul_le_mul_of_nonneg_right hn' hfac
  grind

/-! ### Erasure of exact invariants -/

/-- **Ceiling.** For a strictly contractive channel the distance after `L ≥ 1` steps is at most
`alpha^L`, hence at most `alpha`, hence below 1. -/
theorem erasure_ceiling {P : α → α → Rat} (hP : Stochastic P) (hα : alpha P < 1) {μ ν : α → Rat}
    (hμ : IsDist μ) (hν : IsDist ν) {L : Nat} (hL : 1 ≤ L) :
    tv (run P μ L) (run P ν L) ≤ alpha P ^ L ∧ alpha P ^ L ≤ alpha P ∧
      tv (run P μ L) (run P ν L) < 1 := by
  have h0 := alpha_nonneg P
  have h1 := tv_run_le hP hμ hν L
  have h2 := Rat.mul_le_mul_of_nonneg_left (tv_le_one hμ hν) (Rat.pow_nonneg (n := L) h0)
  obtain ⟨M, rfl⟩ : ∃ M, L = M + 1 := ⟨L - 1, by omega⟩
  have h3 := pow_succ_le h0 (Rat.le_of_lt hα) M
  refine ⟨by grind, h3, by grind⟩

/-- **Error floor.** Any readout of a strictly contractive channel that should separate two starts
has total error at least `1 - alpha^L`, which is positive at every depth `L ≥ 1`. -/
theorem erasure_error_floor {P : α → α → Rat} (hP : Stochastic P) (hα : alpha P < 1)
    {μ ν g : α → Rat} (hμ : IsDist μ) (hν : IsDist ν) (g0 : ∀ a, 0 ≤ g a) (g1 : ∀ a, g a ≤ 1)
    {L : Nat} (hL : 1 ≤ L) :
    1 - alpha P ^ L ≤ totalError g (run P μ L) (run P ν L) ∧ 0 < 1 - alpha P ^ L := by
  have h := erasure_ceiling hP hα hμ hν hL
  have := totalError_ge (g := g) ((hμ.run hP L).total.trans (hν.run hP L).total.symm) g0 g1
  constructor <;> grind

/-- **Vanishing.** The best possible advantage tends to zero with depth. -/
theorem erasure_vanishes {P : α → α → Rat} (hP : Stochastic P) (hα : alpha P < 1) {e : Rat}
    (he : 0 < e) : ∃ N : Nat, ∀ L, N ≤ L → ∀ μ ν : α → Rat, IsDist μ → IsDist ν →
      tv (run P μ L) (run P ν L) < e := by
  obtain ⟨N, hN⟩ := pow_eventually_lt (alpha_nonneg P) hα he
  refine ⟨N, fun L hL μ ν hμ hν => ?_⟩
  have h1 := tv_run_le hP hμ hν L
  have h2 := Rat.mul_le_mul_of_nonneg_left (tv_le_one hμ hν)
    (Rat.pow_nonneg (n := L) (alpha_nonneg P))
  have := hN L hL
  grind

/-- **Exact invariants are erased.** Let `c` label states by algebraic class (parity, group
element). If `alpha P < 1`, then for two starts in different classes and any depth `L ≥ 1`, every
decoder misreads the initial class of one of them with positive probability. -/
theorem exact_invariant_erasure [DecidableEq α] {S : Type} {P : α → α → Rat} (hP : Stochastic P)
    (hα : alpha P < 1) (c dec : α → S) {x y : α} (hc : c x ≠ c y) {L : Nat} (hL : 1 ≤ L) :
    (∃ z, 0 < mpow P L x z ∧ dec z ≠ c x) ∨ (∃ z, 0 < mpow P L y z ∧ dec z ≠ c y) := by
  have h := (erasure_ceiling hP hα (IsDist.dirac x) (IsDist.dirac y) hL).2.2
  obtain ⟨z, hx, hy⟩ := (tv_lt_one_iff ((IsDist.dirac x).run hP L) ((IsDist.dirac y).run hP L)).1 h
  by_cases hz : dec z = c x
  · exact Or.inr ⟨z, hy, fun h => hc (hz ▸ h)⟩
  · exact Or.inl ⟨z, hx, hz⟩

end

/-! ### The geometric rate is reached -/

/-- Binary symmetric channel with flip probability `p`. -/
def bsc (p : Rat) : Bool → Bool → Rat := fun a b => if a = b then 1 - p else p

theorem bsc_stochastic {p : Rat} (h0 : 0 ≤ p) (h1 : p ≤ 1) : Stochastic (bsc p) where
  nonneg a b := by unfold bsc; split <;> grind
  row a := by rw [sum_bool]; cases a <;> simp [bsc] <;> grind

theorem alpha_bsc {p : Rat} (h : p ≤ 1 / 2) : alpha (bsc p) = 1 - 2 * p := by
  have e : tv (bsc p false) (bsc p true) = 1 - 2 * p := by
    unfold tv norm1; rw [sum_bool]; simp only [bsc, Rat.abs]; grind
  apply Rat.le_antisymm
  · refine alpha_le (by grind) fun i j => ?_
    unfold tv norm1; rw [sum_bool]
    cases i <;> cases j <;> simp only [bsc, Rat.abs] <;> grind
  · rw [← e]; exact tv_row_le _ _ _

/-- Exact `L`-step law of the binary symmetric channel. -/
theorem run_bsc (p : Rat) (a b : Bool) (L : Nat) :
    run (bsc p) (dirac a) L b = 1 / 2 * (1 + (if a = b then 1 else -1) * (1 - 2 * p) ^ L) := by
  induction L generalizing b with
  | zero => rw [Rat.pow_zero]; unfold run dirac; split <;> grind
  | succ L ih =>
    show push _ _ b = _
    unfold push
    rw [sum_bool, ih, ih, Rat.pow_succ]
    cases a <;> cases b <;> simp only [bsc] <;> grind

/-- **Sharpness.** For flip probability `p ≤ 1/2` the two parities are at distance exactly
`alpha^L` at every depth, so the geometric ceiling cannot be improved. -/
theorem bsc_exact_decay {p : Rat} (h1 : p ≤ 1 / 2) (L : Nat) :
    tv (run (bsc p) (dirac false) L) (run (bsc p) (dirac true) L) = alpha (bsc p) ^ L := by
  have h2 : 0 ≤ (1 - 2 * p) ^ L := Rat.pow_nonneg (by grind)
  rw [alpha_bsc h1]
  unfold tv norm1
  rw [sum_bool]
  simp only [run_bsc, Rat.abs]
  grind

end HybridAlgebra
