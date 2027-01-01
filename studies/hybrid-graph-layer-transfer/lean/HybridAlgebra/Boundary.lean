import HybridAlgebra.Dobrushin
/-
The sharp boundary: which homogeneous channels keep some pair of laws exactly separated forever.
-/
namespace HybridAlgebra

section
variable {α : Type} [Enum α] [DecidableEq α]

/-- Two starts can sit on a common state after exactly `L` steps. -/
def meets (P : α → α → Rat) : Nat → α → α → Prop
  | 0, i, j => i = j
  | L + 1, i, j => ∃ k l, 0 < P i k ∧ 0 < P j l ∧ meets P L k l

omit [DecidableEq α] in
theorem push_pos {β : Type} {μ : α → Rat} {P : α → β → Rat} (hμ : ∀ a, 0 ≤ μ a)
    (hP : ∀ a b, 0 ≤ P a b) (b : β) : 0 < push μ P b ↔ ∃ a, 0 < μ a ∧ 0 < P a b := by
  constructor
  · intro h
    obtain ⟨a, ha⟩ := exists_pos_of_sum_pos h
    have h1 := hμ a; have h2 := hP a b
    refine ⟨a, ?_, ?_⟩
    · apply Classical.byContradiction; intro hn
      have : μ a = 0 := by grind
      rw [this, Rat.zero_mul] at ha; exact absurd ha (by decide)
    · apply Classical.byContradiction; intro hn
      have : P a b = 0 := by grind
      rw [this, Rat.mul_zero] at ha; exact absurd ha (by decide)
  · rintro ⟨a, h1, h2⟩
    have := le_sum (f := fun a => μ a * P a b) (fun c => Rat.mul_nonneg (hμ c) (hP c b)) a
    have := Rat.mul_pos h1 h2
    unfold push; grind

omit [DecidableEq α] in
theorem run_push (P : α → α → Rat) (μ : α → Rat) (L : Nat) :
    run P μ (L + 1) = run P (push μ P) L := by
  rw [Nat.add_comm, run_add]; rfl

/-- `meets` says that two rows of the matrix power overlap. -/
theorem meets_iff {P : α → α → Rat} (hP : Stochastic P) (L : Nat) (i j : α) :
    meets P L i j ↔ ∃ k, 0 < mpow P L i k ∧ 0 < mpow P L j k := by
  induction L generalizing i j with
  | zero =>
    constructor
    · intro h
      cases (show i = j from h)
      exact ⟨i, by simp [mpow, run, dirac]; decide, by simp [mpow, run, dirac]; decide⟩
    · rintro ⟨k, h1, h2⟩
      show i = j
      simp only [mpow, run, dirac] at h1 h2
      split at h1
      · split at h2
        · simp_all
        · exact absurd h2 (by decide)
      · exact absurd h1 (by decide)
  | succ L ih =>
    have e : ∀ a k, 0 < mpow P (L + 1) a k ↔ ∃ b, 0 < P a b ∧ 0 < mpow P L b k := by
      intro a k
      have : mpow P (L + 1) a = push (P a) (mpow P L) := by
        show run P (dirac a) (L + 1) = _
        rw [run_push, push_dirac, run_eq_push_mpow]
      rw [this]
      exact push_pos (hP.nonneg a) (hP.mpow L).nonneg k
    constructor
    · rintro ⟨k, l, h1, h2, h3⟩
      obtain ⟨m, h4, h5⟩ := (ih k l).1 h3
      exact ⟨m, (e i m).2 ⟨k, h1, h4⟩, (e j m).2 ⟨l, h2, h5⟩⟩
    · rintro ⟨m, h1, h2⟩
      obtain ⟨k, h3, h4⟩ := (e i m).1 h1
      obtain ⟨l, h5, h6⟩ := (e j m).1 h2
      exact ⟨k, l, h3, h5, (ih k l).2 ⟨m, h4, h6⟩⟩

omit [DecidableEq α] in
theorem exists_succ {P : α → α → Rat} (hP : Stochastic P) (i : α) : ∃ k, 0 < P i k :=
  exists_pos_of_sum_pos (by rw [show sum (P i) = 1 from hP.row i]; decide)

omit [DecidableEq α] in
theorem meets_mono {P : α → α → Rat} (hP : Stochastic P) {L : Nat} {i j : α}
    (h : meets P L i j) : meets P (L + 1) i j := by
  induction L generalizing i j with
  | zero =>
    cases (show i = j from h)
    obtain ⟨k, hk⟩ := exists_succ hP i
    exact ⟨k, k, hk, hk, rfl⟩
  | succ L ih =>
    obtain ⟨k, l, h1, h2, h3⟩ := h
    exact ⟨k, l, h1, h2, ih h3⟩

omit [DecidableEq α] in
theorem meets_mono_le {P : α → α → Rat} (hP : Stochastic P) {L M : Nat} (hLM : L ≤ M) {i j : α}
    (h : meets P L i j) : meets P M i j := by
  induction hLM with
  | refl => exact h
  | step _ ih => exact meets_mono hP ih

omit [Enum α] [DecidableEq α] in
theorem meets_symm {P : α → α → Rat} {L : Nat} {i j : α} (h : meets P L i j) : meets P L j i := by
  induction L generalizing i j with
  | zero => exact Eq.symm h
  | succ L ih =>
    obtain ⟨k, l, h1, h2, h3⟩ := h
    exact ⟨l, k, h2, h1, ih h3⟩

omit [Enum α] [DecidableEq α] in
/-- Once a level adds no pair, no later level does. -/
theorem meets_stable {P : α → α → Rat} {L : Nat}
    (h : ∀ i j, meets P (L + 1) i j → meets P L i j) (M : Nat) (i j : α)
    (hM : meets P (L + M) i j) : meets P L i j := by
  induction M generalizing i j with
  | zero => exact hM
  | succ M ih =>
    obtain ⟨k, l, h1, h2, h3⟩ := hM
    exact h i j ⟨k, l, h1, h2, ih k l h3⟩

open Classical in
/-- Number of ordered pairs that can meet within `L` steps. -/
noncomputable def meetCount (P : α → α → Rat) (L : Nat) : Nat :=
  ((Enum.elems : List (α × α)).filter fun p => decide (meets P L p.1 p.2)).length

omit [DecidableEq α] in
theorem meetCount_zero (P : α → α → Rat) : card α ≤ meetCount P 0 := by
  have h : ((Enum.elems : List α).map fun a => (a, a)).Nodup :=
    nodup_map (fun _ _ e => (Prod.mk.inj e).1) Enum.nodup
  have := h.length_le_of_subset (l₂ := (Enum.elems : List (α × α)).filter fun p =>
    @decide (meets P 0 p.1 p.2) (Classical.propDecidable _)) (by
      intro p hp
      obtain ⟨a, _, rfl⟩ := List.mem_map.1 hp
      exact List.mem_filter.2 ⟨Enum.complete _, by simp [meets]⟩)
  simpa [card, meetCount] using this

omit [DecidableEq α] in
theorem meetCount_le (P : α → α → Rat) (L : Nat) : meetCount P L ≤ card α * card α := by
  rw [← card_prod]; exact List.length_filter_le _ _

omit [DecidableEq α] in
/-- New meeting pairs appear at least two at a time, `(i, j)` together with `(j, i)`. -/
theorem meetCount_step {P : α → α → Rat} (hP : Stochastic P) {L : Nat} {i j : α}
    (h1 : meets P (L + 1) i j) (h0 : ¬ meets P L i j) :
    meetCount P L + 2 ≤ meetCount P (L + 1) := by
  have hij : i ≠ j := fun e => by
    subst e
    exact h0 (meets_mono_le hP (Nat.zero_le L) rfl)
  have h0' : ¬ meets P L j i := fun h => h0 (meets_symm h)
  have hnd : ((i, j) :: (j, i) :: (Enum.elems : List (α × α)).filter fun p =>
      @decide (meets P L p.1 p.2) (Classical.propDecidable _)).Nodup := by
    rw [List.nodup_cons, List.nodup_cons]
    refine ⟨?_, ?_, Enum.nodup.sublist List.filter_sublist⟩
    · rw [List.mem_cons]
      rintro (h | h)
      · exact hij (Prod.mk.inj h).1
      · exact h0 (by simpa using (List.mem_filter.1 h).2)
    · intro h
      exact h0' (by simpa using (List.mem_filter.1 h).2)
  have := hnd.length_le_of_subset (l₂ := (Enum.elems : List (α × α)).filter fun p =>
    @decide (meets P (L + 1) p.1 p.2) (Classical.propDecidable _)) (by
      intro p hp
      refine List.mem_filter.2 ⟨Enum.complete _, ?_⟩
      rcases List.mem_cons.1 hp with rfl | hp
      · simpa using h1
      rcases List.mem_cons.1 hp with rfl | hp
      · simpa using meets_symm h1
      · have : meets P L p.1 p.2 := by simpa using (List.mem_filter.1 hp).2
        simpa using meets_mono hP this)
  simpa [meetCount] using this

/-- The depth at which every channel on `n` states has shown whether it erases: `n (n - 1) / 2`. -/
def horizon (α : Type) [Enum α] : Nat := card α * (card α - 1) / 2

omit [DecidableEq α] in
/-- **Finite horizon.** Two starts that ever meet have met after `n (n - 1) / 2` steps. -/
theorem meets_horizon {P : α → α → Rat} (hP : Stochastic P) {M : Nat} {i j : α}
    (h : meets P M i j) : meets P (horizon α) i j := by
  -- either some level up to the horizon is stable, or the count grows by 2 at each of them
  by_cases hs : ∃ L, L ≤ horizon α ∧ ∀ i j, meets P (L + 1) i j → meets P L i j
  · obtain ⟨L, hL, hst⟩ := hs
    have : meets P (L + M) i j := meets_mono_le hP (by omega) h
    exact meets_mono_le hP hL (meets_stable hst M i j this)
  · have grow : ∀ L, L ≤ horizon α + 1 → card α + 2 * L ≤ meetCount P L := by
      intro L
      induction L with
      | zero => intro _; simpa using meetCount_zero P
      | succ L ih =>
        intro hL
        have h1 := ih (by omega)
        have h2 : ∃ i j, meets P (L + 1) i j ∧ ¬ meets P L i j := by
          apply Classical.byContradiction
          intro hn
          refine hs ⟨L, by omega, fun i j h => Classical.byContradiction fun h' => hn ⟨i, j, h, h'⟩⟩
        obtain ⟨i, j, h3, h4⟩ := h2
        have := meetCount_step hP h3 h4
        omega
    have h1 := grow (horizon α + 1) (Nat.le_refl _)
    have h2 := meetCount_le P (horizon α + 1)
    have h3 : card α * card α = card α * (card α - 1) + card α := by
      cases h : card α with
      | zero => rfl
      | succ n => simp [Nat.mul_succ]
    unfold horizon at h1 h2
    omega

omit [DecidableEq α] in
/-- A coefficient below 1 means that every two rows share a state. -/
theorem alpha_lt_one_iff {P : α → α → Rat} (hP : Stochastic P) :
    alpha P < 1 ↔ ∀ i j, ∃ k, 0 < P i k ∧ 0 < P j k := by
  constructor
  · intro h i j
    refine (tv_lt_one_iff (IsDist.row hP i) (IsDist.row hP j)).1 ?_
    have := tv_row_le P i j; grind
  · intro h
    rcases alpha_attained P with h0 | ⟨i, j, h0⟩
    · rw [h0]; decide
    · rw [← h0]; exact (tv_lt_one_iff (IsDist.row hP i) (IsDist.row hP j)).2 (h i j)

/-- A pair of laws that stays exactly distinguishable at every depth. -/
def Eternal (P : α → α → Rat) (μ ν : α → Rat) : Prop := ∀ L, tv (run P μ L) (run P ν L) = 1

/-- A nonempty relation between different states that one joint step cannot leave. It is the finite
certificate that a channel has a part without mixing. -/
structure Shield (P : α → α → Rat) (R : α → α → Prop) : Prop where
  start : ∃ i j, R i j
  irrefl : ∀ i, ¬ R i i
  closed : ∀ i j k l, R i j → 0 < P i k → 0 < P j l → R k l

omit [Enum α] [DecidableEq α] in
theorem Shield.not_meets {P : α → α → Rat} {R : α → α → Prop} (hR : Shield P R) (L : Nat)
    {i j : α} (h : R i j) : ¬ meets P L i j := by
  induction L generalizing i j with
  | zero => intro e; cases (show i = j from e); exact hR.irrefl i h
  | succ L ih =>
    rintro ⟨k, l, h1, h2, h3⟩
    exact ih (hR.closed i j k l h h1 h2) h3

/-- A shield keeps its pairs exactly separated at every depth. -/
theorem Shield.eternal {P : α → α → Rat} (hP : Stochastic P) {R : α → α → Prop} (hR : Shield P R)
    {i j : α} (h : R i j) : Eternal P (dirac i) (dirac j) := by
  intro L
  have hi := (IsDist.dirac i).run hP L
  have hj := (IsDist.dirac j).run hP L
  refine (tv_eq_one_iff hi hj).2 fun k => ?_
  have hn : ¬ ∃ k, 0 < mpow P L i k ∧ 0 < mpow P L j k :=
    fun hk => hR.not_meets L h ((meets_iff hP L i j).2 hk)
  have h1 := hi.nonneg k; have h2 := hj.nonneg k
  apply Classical.byContradiction
  intro hc
  refine hn ⟨k, ?_, ?_⟩ <;> (show 0 < run P _ L k) <;> grind

/-- **Sharp boundary.** For a finite homogeneous channel the following agree:
some pair of laws stays exactly separated forever; every power has coefficient 1; the single power
`n (n - 1) / 2` has coefficient 1; a shield exists. -/
theorem sharp_boundary {P : α → α → Rat} (hP : Stochastic P) :
    ((∃ μ ν, IsDist μ ∧ IsDist ν ∧ Eternal P μ ν) ↔ ∀ L, alpha (mpow P L) = 1) ∧
    ((∀ L, alpha (mpow P L) = 1) ↔ alpha (mpow P (horizon α)) = 1) ∧
    (alpha (mpow P (horizon α)) = 1 ↔ ∃ R, Shield P R) := by
  have step1 : (∃ μ ν, IsDist μ ∧ IsDist ν ∧ Eternal P μ ν) → ∀ L, alpha (mpow P L) = 1 := by
    rintro ⟨μ, ν, hμ, hν, h⟩ L
    have h1 := h L
    rw [run_eq_push_mpow, run_eq_push_mpow] at h1
    have h2 := tv_push_le (mpow P L) hμ hν
    have h3 := Rat.mul_le_mul_of_nonneg_left (tv_le_one hμ hν) (alpha_nonneg (mpow P L))
    have := alpha_le_one (hP.mpow L)
    grind
  have step3 : alpha (mpow P (horizon α)) = 1 → ∃ R, Shield P R := by
    intro h
    refine ⟨fun i j => ∀ L, ¬ meets P L i j, ?_, fun i h => h 0 rfl, ?_⟩
    · apply Classical.byContradiction
      intro hn
      have : alpha (mpow P (horizon α)) < 1 := (alpha_lt_one_iff (hP.mpow _)).2 fun i j => by
        have : ∃ L, meets P L i j := Classical.byContradiction fun hc =>
          hn ⟨i, j, fun L hL => hc ⟨L, hL⟩⟩
        obtain ⟨L, hL⟩ := this
        exact (meets_iff hP _ i j).1 (meets_horizon hP hL)
      grind
    · intro i j k l h1 h2 h3 L h4
      exact h1 (L + 1) ⟨k, l, h2, h3, h4⟩
  have step4 : (∃ R, Shield P R) → ∃ μ ν, IsDist μ ∧ IsDist ν ∧ Eternal P μ ν := by
    rintro ⟨R, hR⟩
    obtain ⟨i, j, h⟩ := hR.start
    exact ⟨_, _, IsDist.dirac i, IsDist.dirac j, hR.eternal hP h⟩
  exact ⟨⟨step1, fun h => step4 (step3 (h _))⟩, ⟨fun h => h _, fun h => step1 (step4 (step3 h))⟩,
    ⟨step3, fun h => step1 (step4 h) _⟩⟩

omit [DecidableEq α] in
/-- Exact preservation needs coefficient 1 already for one step. -/
theorem eternal_requires_alpha_one {P : α → α → Rat} (hP : Stochastic P) {μ ν : α → Rat}
    (hμ : IsDist μ) (hν : IsDist ν) (h : Eternal P μ ν) : alpha P = 1 := by
  have h1 := h 1
  have h2 := tv_run_le hP hμ hν 1
  rw [h1, Rat.pow_one] at h2
  have h3 := Rat.mul_le_mul_of_nonneg_left (tv_le_one hμ hν) (alpha_nonneg P)
  have := alpha_le_one hP
  grind

theorem run_iterate_le {P : α → α → Rat} (hP : Stochastic P) (N q r : Nat) {μ ν : α → Rat}
    (hμ : IsDist μ) (hν : IsDist ν) :
    tv (run P μ (N * q + r)) (run P ν (N * q + r)) ≤ alpha (mpow P N) ^ q := by
  have hblock : ∀ (ρ : α → Rat), run P ρ (N * q) = run (mpow P N) ρ q := by
    intro ρ
    induction q with
    | zero => rfl
    | succ q ih => rw [Nat.mul_succ, run_add, ih, run_eq_push_mpow]; rfl
  rw [Nat.add_comm, run_add, run_add, ← run_add, ← run_add, Nat.add_comm, run_add, run_add]
  have h1 := tv_run_le hP (hμ.run hP (N * q)) (hν.run hP (N * q)) r
  have h2 := tv_run_le (hP.mpow N) hμ hν q
  rw [hblock, hblock] at *
  have h3 := Rat.mul_le_mul_of_nonneg_left (tv_le_one hμ hν)
    (Rat.pow_nonneg (n := q) (alpha_nonneg (mpow P N)))
  have h4 := Rat.mul_le_mul_of_nonneg_right (pow_le_one (alpha_nonneg P) (alpha_le_one hP) r)
    (tv_nonneg (run (mpow P N) μ q) (run (mpow P N) ν q))
  grind

/-- **Dichotomy.** With `N = n (n - 1) / 2`, either some pair of laws is exactly separated forever,
or every pair decays at least as fast as `alpha (P^N)^⌊L / N⌋` with `alpha (P^N) < 1`. -/
theorem eternal_or_geometric {P : α → α → Rat} (hP : Stochastic P) :
    (∃ μ ν, IsDist μ ∧ IsDist ν ∧ Eternal P μ ν) ∨
    (alpha (mpow P (horizon α)) < 1 ∧ ∀ μ ν, IsDist μ → IsDist ν → ∀ L,
      tv (run P μ L) (run P ν L) ≤ alpha (mpow P (horizon α)) ^ (L / horizon α)) := by
  by_cases h : alpha (mpow P (horizon α)) = 1
  · left
    have hb := sharp_boundary hP
    exact hb.1.2 (hb.2.1.2 h)
  · right
    have := alpha_le_one (hP.mpow (horizon α))
    refine ⟨by grind, fun μ ν hμ hν L => ?_⟩
    have h1 := run_iterate_le hP (horizon α) (L / horizon α) (L % horizon α) hμ hν
    rwa [Nat.div_add_mod] at h1

/-! ### The invariant quotient -/

/-- One step never confuses two classes of the labelling `c`. -/
def KeepsClasses {S : Type} (P : α → α → Rat) (c : α → S) : Prop :=
  ∀ x y x' y', c x ≠ c y → 0 < P x x' → 0 < P y y' → c x' ≠ c y'

omit [DecidableEq α] in
/-- **Permutation on the quotient.** A channel keeps all classes of a surjective finite labelling
apart exactly when it moves the labels by a permutation: an injective, hence bijective, map. -/
theorem keepsClasses_iff_permutation {S : Type} [Enum S] {P : α → α → Rat}
    (hP : Stochastic P) (c : α → S) (hc : ∀ s, ∃ x, c x = s) :
    KeepsClasses P c ↔ ∃ d : S → S, (∀ s t, d s = d t → s = t) ∧ (∀ t, ∃ s, d s = t) ∧
      ∀ x y, 0 < P x y → c y = d (c x) := by
  constructor
  · intro hk
    have hnext : ∀ s, ∃ t, ∃ x y, c x = s ∧ 0 < P x y ∧ c y = t := by
      intro s
      obtain ⟨x, hx⟩ := hc s
      obtain ⟨y, hy⟩ := exists_succ hP x
      exact ⟨c y, x, y, hx, hy, rfl⟩
    let d : S → S := fun s => Classical.choose (hnext s)
    have hd : ∀ s, ∃ x y, c x = s ∧ 0 < P x y ∧ c y = d s := fun s => Classical.choose_spec (hnext s)
    have hinj : ∀ s t, d s = d t → s = t := by
      intro s t e
      obtain ⟨x, x', h1, h2, h3⟩ := hd s
      obtain ⟨y, y', h4, h5, h6⟩ := hd t
      apply Classical.byContradiction
      intro hst
      exact hk x y x' y' (by rw [h1, h4]; exact hst) h2 h5 (by rw [h3, h6, e])
    refine ⟨d, hinj, surjective_of_injective d hinj, fun x y hxy => ?_⟩
    obtain ⟨s, hs⟩ := surjective_of_injective d hinj (c y)
    obtain ⟨u, v, h1, h2, h3⟩ := hd s
    have : c x = s := by
      apply Classical.byContradiction
      intro hn
      exact hk x u y v (by rw [h1]; exact hn) hxy h2 (by rw [h3, hs])
    rw [this, hs]
  · rintro ⟨d, hinj, _, hd⟩ x y x' y' hxy h1 h2 e
    rw [hd x x' h1, hd y y' h2] at e
    exact hxy (hinj _ _ e)

/-- Classes moved by a permutation are read off exactly at every depth. -/
theorem keepsClasses_eternal {S : Type} {P : α → α → Rat} (hP : Stochastic P) (c : α → S)
    (hk : KeepsClasses P c) {x y : α} (h : c x ≠ c y) : Eternal P (dirac x) (dirac y) :=
  Shield.eternal hP (R := fun i j => c i ≠ c j)
    ⟨⟨x, y, h⟩, fun _ h => h rfl, fun i j k l => hk i j k l⟩ h

end

/-! ### Coefficient 1 is necessary, not sufficient -/

/-- Three states, `0 → 0`, `1 → 0`, `2 → 1`. -/
def funnel : Fin 3 → Fin 3 → Rat := det fun i => if i = 2 then 1 else 0

/-- The funnel has coefficient 1 but its square has coefficient 0: no pair survives two steps. -/
theorem alpha_one_not_sufficient :
    Stochastic funnel ∧ alpha funnel = 1 ∧ alpha (mpow funnel 2) = 0 :=
  ⟨Stochastic.det _, by decide +kernel, by decide +kernel⟩

/-- `0 → 1`, `1 → 2`, `2 → 0` or `1` with probability one half each. -/
def lateMixer : Fin 3 → Fin 3 → Rat := fun i j =>
  if i = 0 then (if j = 1 then 1 else 0)
  else if i = 1 then (if j = 2 then 1 else 0)
  else if j = 2 then 0 else 1 / 2

/-- On three states the horizon is 3 and it is needed: this channel has coefficient 1 at depths
1 and 2 and drops below 1 at depth 3. -/
theorem horizon_attained :
    horizon (Fin 3) = 3 ∧ Stochastic lateMixer ∧ alpha lateMixer = 1 ∧
      alpha (mpow lateMixer 2) = 1 ∧ alpha (mpow lateMixer 3) = 1 / 2 := by
  refine ⟨by decide +kernel, ⟨by decide +kernel, by decide +kernel⟩, by decide +kernel,
    by decide +kernel, by decide +kernel⟩

end HybridAlgebra
