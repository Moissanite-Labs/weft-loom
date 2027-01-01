import HybridAlgebra.Boundary
/-
Two ways to couple a stochastic dynamics with a deterministic algebraic transition system:
in series through a noisy channel, or side by side as a fibered product with a guarded readout.
-/
namespace HybridAlgebra

/-- Folding a word of letters into an algebraic state. -/
def act {A S : Type} (δ : A → S → S) : List A → S → S
  | [], s => s
  | a :: w, s => act δ w (δ a s)

/-- The state after a concatenation is the state after the second word started from the first. -/
theorem act_append {A S : Type} (δ : A → S → S) (w v : List A) (s : S) :
    act δ (w ++ v) s = act δ v (act δ w s) := by
  induction w generalizing s with
  | nil => rfl
  | cons a w ih => exact ih _

/-- Law after a word, one matrix per letter. -/
def runWord {A Z : Type} [Enum Z] (K : A → Z → Z → Rat) : List A → (Z → Rat) → Z → Rat
  | [], μ => μ
  | a :: w, μ => runWord K w (push μ (K a))

theorem runWord_append {A Z : Type} [Enum Z] (K : A → Z → Z → Rat) (w v : List A) (μ : Z → Rat) :
    runWord K (w ++ v) μ = runWord K v (runWord K w μ) := by
  induction w generalizing μ with
  | nil => rfl
  | cons a w ih => exact ih _

theorem runWord_const {A Z : Type} [Enum Z] (P : Z → Z → Rat) (w : List A) (μ : Z → Rat) :
    runWord (fun _ => P) w μ = run P μ w.length := by
  induction w generalizing μ with
  | nil => rfl
  | cons a w ih => rw [List.length_cons, run_push]; exact ih _

theorem IsDist.runWord {A Z : Type} [Enum Z] {K : A → Z → Z → Rat} (hK : ∀ a, Stochastic (K a))
    {μ : Z → Rat} (hμ : IsDist μ) (w : List A) : IsDist (runWord K w μ) := by
  induction w generalizing μ with
  | nil => exact hμ
  | cons a w ih => exact ih (hμ.push (hK a))

/-! ### Series bottleneck -/

section Series
variable {A S : Type} [Enum S]

/-- **Heterogeneous contraction.** Along any sequence of stochastic matrices the distance shrinks
by the product of their coefficients. -/
theorem chain_contraction (Ks : List (S → S → Rat)) (hK : ∀ K ∈ Ks, Stochastic K) {μ ν : S → Rat}
    (hμ : IsDist μ) (hν : IsDist ν) :
    tv (runWord id Ks μ) (runWord id Ks ν) ≤ (Ks.map alpha).foldr (· * ·) 1 * tv μ ν := by
  induction Ks generalizing μ ν with
  | nil => simp only [List.map_nil, List.foldr_nil, Rat.one_mul]; exact Rat.le_refl
  | cons K Ks ih =>
    have hK1 := hK K (by simp)
    have h1 := ih (fun K' h => hK K' (by simp [h])) (hμ.push hK1) (hν.push hK1)
    have h2 := tv_push_le K hμ hν
    have h0 : 0 ≤ (Ks.map alpha).foldr (· * ·) 1 := by
      clear ih h1 hK
      induction Ks with
      | nil => simp only [List.map_nil, List.foldr_nil]; decide
      | cons K Ks ih => exact Rat.mul_nonneg (alpha_nonneg K) ih
    have h3 := Rat.mul_le_mul_of_nonneg_left h2 h0
    simp only [List.map_cons, List.foldr_cons]
    show tv (runWord id Ks (push μ K)) (runWord id Ks (push ν K)) ≤ _
    rw [Rat.mul_comm (alpha K), Rat.mul_assoc]
    exact Rat.le_trans h1 h3

/-- One step of the series coupling: update the state exactly, then send it through the channel. -/
def serial (δ : A → S → S) (Q : S → S → Rat) : A → S → S → Rat := fun a s => Q (δ a s)

theorem serial_stochastic {δ : A → S → S} {Q : S → S → Rat} (hQ : Stochastic Q) (a : A) :
    Stochastic (serial δ Q a) := ⟨fun _ => hQ.nonneg _, fun _ => hQ.row _⟩

theorem alpha_serial_le (δ : A → S → S) (Q : S → S → Rat) (a : A) :
    alpha (serial δ Q a) ≤ alpha Q :=
  alpha_le (alpha_nonneg Q) fun i j => tv_row_le Q (δ a i) (δ a j)

/-- **Series bottleneck.** The distance between two algebraic states passed through the channel at
every step is at most `alpha Q ^ L`, whatever the update rule is. -/
theorem serial_contraction {δ : A → S → S} {Q : S → S → Rat} (hQ : Stochastic Q) (w : List A)
    {μ ν : S → Rat} (hμ : IsDist μ) (hν : IsDist ν) :
    tv (runWord (serial δ Q) w μ) (runWord (serial δ Q) w ν) ≤ alpha Q ^ w.length * tv μ ν := by
  induction w generalizing μ ν with
  | nil => simp only [List.length_nil, Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
  | cons a w ih =>
    have hs := serial_stochastic (δ := δ) hQ a
    have h1 := ih (hμ.push hs) (hν.push hs)
    have h2 := tv_push_le (serial δ Q a) hμ hν
    have h3 := Rat.mul_le_mul_of_nonneg_right (alpha_serial_le δ Q a) (tv_nonneg μ ν)
    have h4 := Rat.mul_le_mul_of_nonneg_left (Rat.le_trans h2 h3)
      (Rat.pow_nonneg (n := w.length) (alpha_nonneg Q))
    refine Rat.le_trans h1 (Rat.le_trans h4 ?_)
    rw [List.length_cons, Rat.pow_succ, Rat.mul_assoc]; exact Rat.le_refl

/-- **Strict loss at every step.** While two laws still differ, one more pass through a channel with
coefficient below 1 brings them strictly closer. -/
theorem serial_strict_loss {δ : A → S → S} {Q : S → S → Rat} (hα : alpha Q < 1)
    (a : A) {μ ν : S → Rat} (hμ : IsDist μ) (hν : IsDist ν) (h : 0 < tv μ ν) :
    tv (push μ (serial δ Q a)) (push ν (serial δ Q a)) < tv μ ν := by
  have h2 := tv_push_le (serial δ Q a) hμ hν
  have h3 := Rat.mul_le_mul_of_nonneg_right (alpha_serial_le δ Q a) (Rat.le_of_lt h)
  have h4 := Rat.mul_lt_mul_of_pos_right hα h
  grind

/-- After any nonempty word the series coupling has no error-free readout of the initial state. -/
theorem serial_no_exact_readout [DecidableEq S] {δ : A → S → S} {Q : S → S → Rat}
    (hQ : Stochastic Q) (hα : alpha Q < 1) {w : List A} (hw : w ≠ []) (s t : S) {g : S → Rat}
    (g0 : ∀ a, 0 ≤ g a) (g1 : ∀ a, g a ≤ 1) :
    0 < 1 - alpha Q ^ w.length ∧
    1 - alpha Q ^ w.length ≤
      totalError g (runWord (serial δ Q) w (dirac s)) (runWord (serial δ Q) w (dirac t)) := by
  have hs := IsDist.runWord (serial_stochastic (δ := δ) hQ) (IsDist.dirac s) w
  have ht := IsDist.runWord (serial_stochastic (δ := δ) hQ) (IsDist.dirac t) w
  have h1 := totalError_ge (g := g) (hs.total.trans ht.total.symm) g0 g1
  have h2 := serial_contraction (δ := δ) hQ w (IsDist.dirac s) (IsDist.dirac t)
  have h3 := Rat.mul_le_mul_of_nonneg_left (tv_le_one (IsDist.dirac s) (IsDist.dirac t))
    (Rat.pow_nonneg (n := w.length) (alpha_nonneg Q))
  obtain ⟨M, hM⟩ : ∃ M, w.length = M + 1 :=
    ⟨w.length - 1, by have := List.length_pos_iff.2 hw; omega⟩
  have h4 := pow_succ_le (alpha_nonneg Q) (Rat.le_of_lt hα) M
  rw [← hM] at h4
  constructor <;> grind

end Series

/-! ### Fibered product with a guard -/

section Split
variable {A X S Y : Type} [Enum X] [Enum S] [DecidableEq S]

/-- Projection of a joint law to the stochastic coordinate. -/
def margX (l : X × S → Rat) : X → Rat := fun x => sum fun s => l (x, s)

/-- Projection of a joint law to the algebraic coordinate. -/
def margS (l : X × S → Rat) : S → Rat := fun s => sum fun x => l (x, s)

/-- Independent joint law. -/
def prodLaw (μ : X → Rat) (ν : S → Rat) : X × S → Rat := fun p => μ p.1 * ν p.2

/-- The matrix that drives `X` when the guard answers `v`: the free dynamics on `none` (abstain),
the override `R y` on `some y`. -/
def driver (P : X → X → Rat) (R : Y → X → X → Rat) : Option Y → X → X → Rat
  | none => P
  | some y => R y

/-- Guarded fibered product. The algebraic coordinate moves by `δ` alone. The stochastic coordinate
moves by `P` unless the guard fires. -/
def guarded (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y) (δ : A → S → S) :
    A → X × S → X × S → Rat :=
  fun a p q => driver P R (guard p.2) p.1 q.1 * dirac (δ a p.2) q.2

/-- The product without a guard. -/
def split (P : X → X → Rat) (δ : A → S → S) : A → X × S → X × S → Rat :=
  fun a p q => P p.1 q.1 * dirac (δ a p.2) q.2

theorem driver_stochastic {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (v : Option Y) : Stochastic (driver P R v) := by
  cases v with
  | none => exact hP
  | some y => exact hR y

theorem guarded_stochastic {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (a : A) :
    Stochastic (guarded P R guard δ a) where
  nonneg p q := Rat.mul_nonneg ((driver_stochastic hP hR _).nonneg _ _) ((IsDist.dirac _).nonneg _)
  row p := by
    rw [sum_prod]
    refine Eq.trans (sum_congr fun x => ?_) ((driver_stochastic hP hR (guard p.2)).row p.1)
    show sum (fun s => driver P R (guard p.2) p.1 x * dirac (δ a p.2) s) = _
    rw [mul_sum, (IsDist.dirac (δ a p.2)).total, Rat.mul_one]

omit [Enum X] [Enum S] in
theorem split_eq_guarded (P : X → X → Rat) (δ : A → S → S) :
    split P δ = guarded P (fun y : Empty => y.elim) (fun _ => none) δ := rfl

omit [Enum S] [DecidableEq S] in
theorem margS_prodLaw {μ : X → Rat} (hμ : IsDist μ) (ν : S → Rat) : margS (prodLaw μ ν) = ν := by
  funext s
  show sum (fun x => μ x * ν s) = _
  rw [sum_mul, hμ.total, Rat.one_mul]

omit [Enum X] [DecidableEq S] in
theorem margX_prodLaw (μ : X → Rat) {ν : S → Rat} (hν : IsDist ν) : margX (prodLaw μ ν) = μ := by
  funext x
  show sum (fun s => μ x * ν s) = _
  rw [mul_sum, hν.total, Rat.mul_one]

omit [DecidableEq S] in
theorem IsDist.prodLaw {μ : X → Rat} {ν : S → Rat} (hμ : IsDist μ) (hν : IsDist ν) :
    IsDist (prodLaw μ ν) where
  nonneg p := Rat.mul_nonneg (hμ.nonneg _) (hν.nonneg _)
  total := by
    rw [sum_prod]
    exact (sum_congr fun x => by
      show sum (fun s => μ x * ν s) = μ x
      rw [mul_sum, hν.total, Rat.mul_one]).trans hμ.total

/-- One step of the algebraic marginal: the noise and the guard drop out. -/
theorem margS_push {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (a : A)
    (l : X × S → Rat) : margS (push l (guarded P R guard δ a)) = push (margS l) (det (δ a)) := by
  funext s'
  show sum (fun x' => sum fun p : X × S => l p * (driver P R (guard p.2) p.1 x' * dirac (δ a p.2) s'))
    = sum fun s => sum (fun x => l (x, s)) * dirac (δ a s) s'
  rw [sum_comm, sum_prod, sum_comm]
  refine sum_congr fun s => ?_
  rw [← sum_mul]
  refine sum_congr fun x => ?_
  have : sum (fun x' => l (x, s) * (driver P R (guard s) x x' * dirac (δ a s) s'))
      = l (x, s) * dirac (δ a s) s' * sum (driver P R (guard s) x) := by
    rw [← mul_sum]; exact sum_congr fun x' => by grind
  rw [this, (driver_stochastic hP hR _).row, Rat.mul_one]

/-- **Zero drift.** From any joint law, the algebraic marginal after a word is the exact image of the
initial one. No property of `P`, `R` or the guard enters beyond being stochastic. -/
theorem zero_drift {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (w : List A)
    (l : X × S → Rat) :
    margS (runWord (guarded P R guard δ) w l) = push (margS l) (det (act δ w)) := by
  induction w generalizing l with
  | nil => exact (push_id _).symm
  | cons a w ih =>
    show margS (runWord _ w _) = _
    rw [ih, margS_push hP hR, push_assoc]
    congr 1
    funext s
    exact push_dirac _ _

/-- From a known algebraic state the fiber is a point mass at the exact word value. -/
theorem zero_drift_point {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (w : List A)
    {μ : X → Rat} (hμ : IsDist μ) (s : S) :
    margS (runWord (guarded P R guard δ) w (prodLaw μ (dirac s))) = dirac (act δ w s) := by
  rw [zero_drift hP hR, margS_prodLaw hμ, push_dirac]; rfl

/-- Two different fiber values that the update keeps apart stay at distance exactly 1. -/
theorem fiber_separation {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (w : List A)
    {μ : X → Rat} (hμ : IsDist μ) {s t : S} (h : act δ w s ≠ act δ w t) :
    tv (margS (runWord (guarded P R guard δ) w (prodLaw μ (dirac s))))
       (margS (runWord (guarded P R guard δ) w (prodLaw μ (dirac t)))) = 1 := by
  rw [zero_drift_point hP hR _ _ _ hμ, zero_drift_point hP hR _ _ _ hμ,
    tv_eq_one_iff (IsDist.dirac _) (IsDist.dirac _)]
  intro u
  unfold dirac
  by_cases h1 : act δ w s = u
  · right; rw [ite_eq_right]; intro h2; exact h (h1.trans h2.symm)
  · left; rw [ite_eq_right h1]

/-- The guard abstains at every state visited while reading `w` from `s`. -/
def Quiet (guard : S → Option Y) (δ : A → S → S) : List A → S → Prop
  | [], _ => True
  | a :: w, s => guard s = none ∧ Quiet guard δ w (δ a s)

/-- One step of the stochastic marginal when the guard abstains wherever there is mass. -/
theorem margX_push {P : X → X → Rat} {R : Y → X → X → Rat} (guard : S → Option Y)
    (δ : A → S → S) (a : A) (l : X × S → Rat) (h : ∀ x s, l (x, s) ≠ 0 → guard s = none) :
    margX (push l (guarded P R guard δ a)) = push (margX l) P := by
  funext x'
  show sum (fun s' => sum fun p : X × S => l p * (driver P R (guard p.2) p.1 x' * dirac (δ a p.2) s'))
    = sum fun x => sum (fun s => l (x, s)) * P x x'
  rw [sum_comm, sum_prod]
  refine sum_congr fun x => ?_
  rw [← sum_mul]
  refine sum_congr fun s => ?_
  by_cases hl : l (x, s) = 0
  · simp only [hl, Rat.zero_mul]; exact sum_zero
  · simp only [h x s hl, driver]
    have : sum (fun s' => l (x, s) * (P x x' * dirac (δ a s) s'))
        = l (x, s) * P x x' * sum (dirac (δ a s)) := by
      rw [← mul_sum]; exact sum_congr fun s' => by grind
    rw [this, (IsDist.dirac (δ a s)).total, Rat.mul_one]

/-- **Zero interference.** If the guard abstains along the path of every algebraic state that carries
mass, the stochastic marginal equals the law of the uncoupled chain, entry by entry. The overrides
`R` are arbitrary. -/
theorem zero_interference (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y)
    (δ : A → S → S) (w : List A) (l : X × S → Rat)
    (h : ∀ x s, l (x, s) ≠ 0 → Quiet guard δ w s) :
    margX (runWord (guarded P R guard δ) w l) = run P (margX l) w.length := by
  induction w generalizing l with
  | nil => rfl
  | cons a w ih =>
    rw [List.length_cons, run_push, ← margX_push (R := R) guard δ a l fun x s hl => (h x s hl).1]
    refine ih _ fun x' s' hne => ?_
    -- mass at `(x', s')` comes from some `(x, s)` with `δ a s = s'`
    have : ∃ p : X × S, l p ≠ 0 ∧ δ a p.2 = s' := by
      apply Classical.byContradiction
      intro hn
      refine hne ((sum_congr fun p => ?_).trans sum_zero)
      by_cases hp : l p = 0
      · rw [hp, Rat.zero_mul]
      · have : δ a p.2 ≠ s' := fun e => hn ⟨p, hp, e⟩
        simp [guarded, dirac, this]
    obtain ⟨p, hp, rfl⟩ := this
    exact (h p.1 p.2 hp).2

/-- Without a guard the marginal is always the uncoupled law, for every joint start. -/
theorem split_marginal (P : X → X → Rat) (δ : A → S → S) (w : List A) (l : X × S → Rat) :
    margX (runWord (split P δ) w l) = run P (margX l) w.length := by
  rw [split_eq_guarded]
  refine zero_interference _ _ _ _ _ _ fun x s _ => ?_
  generalize s = t
  induction w generalizing t with
  | nil => trivial
  | cons a w ih => exact ⟨rfl, ih _⟩

/-- One step of the guarded product started from an independent law at a known algebraic state. -/
theorem guarded_push_prodLaw (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y)
    (δ : A → S → S) (a : A) (μ : X → Rat) (s : S) :
    push (prodLaw μ (dirac s)) (guarded P R guard δ a)
      = prodLaw (push μ (driver P R (guard s))) (dirac (δ a s)) := by
  funext q
  show sum (fun p : X × S => μ p.1 * dirac s p.2 * (driver P R (guard p.2) p.1 q.1 * dirac (δ a p.2) q.2))
    = push μ (driver P R (guard s)) q.1 * dirac (δ a s) q.2
  rw [sum_prod]
  unfold push
  rw [← sum_mul]
  refine sum_congr fun x => ?_
  have := sum_ite_eq s fun t => μ x * (driver P R (guard t) x q.1 * dirac (δ a t) q.2)
  refine Eq.trans (sum_congr fun t => ?_) (this.trans (by grind))
  show μ x * (if s = t then 1 else 0) * _ = _
  split <;> grind

/-- The stochastic law driven by the guard along the exact algebraic path. -/
def driven (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y) (δ : A → S → S) :
    List A → S → (X → Rat) → X → Rat
  | [], _, μ => μ
  | a :: w, s, μ => driven P R guard δ w (δ a s) (push μ (driver P R (guard s)))

/-- **Exact joint law.** The two coordinates stay independent: the fiber is a point mass and the
stochastic part follows the guard's choices along the exact path. -/
theorem guarded_law (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y)
    (δ : A → S → S) (w : List A) (μ : X → Rat) (s : S) :
    runWord (guarded P R guard δ) w (prodLaw μ (dirac s))
      = prodLaw (driven P R guard δ w s μ) (dirac (act δ w s)) := by
  induction w generalizing μ s with
  | nil => rfl
  | cons a w ih =>
    show runWord _ w (push _ _) = _
    rw [guarded_push_prodLaw, ih]; rfl

omit [Enum S] [DecidableEq S] in
theorem driven_quiet (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y)
    (δ : A → S → S) (w : List A) (s : S) (μ : X → Rat) (h : Quiet guard δ w s) :
    driven P R guard δ w s μ = run P μ w.length := by
  induction w generalizing s μ with
  | nil => rfl
  | cons a w ih =>
    show driven P R guard δ w _ (push μ (driver P R (guard s))) = _
    rw [h.1, ih _ _ h.2, List.length_cons, run_push]; rfl

omit [Enum S] [DecidableEq S] in
theorem IsDist.driven {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (w : List A) (s : S)
    {μ : X → Rat} (hμ : IsDist μ) : IsDist (driven P R guard δ w s μ) := by
  induction w generalizing s μ with
  | nil => exact hμ
  | cons a w ih => exact ih _ (hμ.push (driver_stochastic hP hR _))

omit [Enum S] [DecidableEq S] in
theorem driven_append (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y)
    (δ : A → S → S) (w v : List A) (s : S) (μ : X → Rat) :
    driven P R guard δ (w ++ v) s μ = driven P R guard δ v (act δ w s) (driven P R guard δ w s μ) := by
  induction w generalizing s μ with
  | nil => rfl
  | cons a w ih => exact ih _ _

/-- **Washout.** Interventions made while reading `w` are forgotten at the rate of the free chain:
after a quiet stretch `v` the marginal is within `alpha P ^ |v|` of the uncoupled law. -/
theorem interference_washout {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (w v : List A) (s : S)
    {μ : X → Rat} (hμ : IsDist μ) (hv : Quiet guard δ v (act δ w s)) :
    tv (margX (runWord (guarded P R guard δ) (w ++ v) (prodLaw μ (dirac s))))
       (run P μ (w ++ v).length) ≤ alpha P ^ v.length := by
  rw [guarded_law, margX_prodLaw _ (IsDist.dirac _), driven_append, driven_quiet _ _ _ _ _ _ _ hv,
    List.length_append, run_add]
  have hd := IsDist.driven hP hR guard δ w s hμ
  have h1 := tv_run_le hP hd (hμ.run hP w.length) v.length
  have h2 := Rat.mul_le_mul_of_nonneg_left (tv_le_one hd (hμ.run hP w.length))
    (Rat.pow_nonneg (n := v.length) (alpha_nonneg P))
  grind

/-! ### Guarded readout -/

/-- Output of one sample: the exact answer when there is one, the stochastic guess otherwise. -/
def readout {B : Type} (exact : S → Option B) (guess : X → B) : X × S → B :=
  fun p => (exact p.2).getD (guess p.1)

variable {B : Type} [DecidableEq B]

/-- Law of the output. -/
def outLaw (exact : S → Option B) (guess : X → B) (l : X × S → Rat) : B → Rat :=
  push l (det (readout exact guess))

theorem outLaw_prodLaw (exact : S → Option B) (guess : X → B) (μ : X → Rat) (s : S) :
    outLaw exact guess (prodLaw μ (dirac s)) = push μ (det fun x => (exact s).getD (guess x)) := by
  funext b
  show sum (fun p : X × S => μ p.1 * dirac s p.2 * det (readout exact guess) p b) = _
  rw [sum_prod]
  refine sum_congr fun x => ?_
  have := sum_ite_eq s fun t => μ x * det (readout exact guess) (x, t) b
  refine Eq.trans (sum_congr fun t => ?_) this
  show μ x * (if s = t then 1 else 0) * _ = _
  split <;> grind

/-- **Readout, exact branch.** If the final fiber determines the answer, the output is that answer
with probability 1 at every depth. -/
theorem readout_exact {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P)
    (hR : ∀ y, Stochastic (R y)) (guard : S → Option Y) (δ : A → S → S) (w : List A) (s : S)
    {μ : X → Rat} (hμ : IsDist μ) (exact : S → Option B) (guess : X → B) {b : B}
    (hb : exact (act δ w s) = some b) :
    outLaw exact guess (runWord (guarded P R guard δ) w (prodLaw μ (dirac s))) = dirac b := by
  rw [guarded_law, outLaw_prodLaw, hb]
  funext c
  show sum (fun x => _ * dirac b c) = _
  rw [sum_mul, (IsDist.driven hP hR guard δ w s hμ).total, Rat.one_mul]

/-- **Readout, abstain branch.** If the final fiber gives no answer and the guard stayed quiet, the
output law is that of the uncoupled chain read by `guess`. -/
theorem readout_abstain (P : X → X → Rat) (R : Y → X → X → Rat) (guard : S → Option Y)
    (δ : A → S → S) (w : List A) (s : S) (μ : X → Rat) (exact : S → Option B) (guess : X → B)
    (hq : Quiet guard δ w s) (hb : exact (act δ w s) = none) :
    outLaw exact guess (runWord (guarded P R guard δ) w (prodLaw μ (dirac s)))
      = push (run P μ w.length) (det guess) := by
  rw [guarded_law, outLaw_prodLaw, hb, driven_quiet _ _ _ _ _ _ _ hq]; rfl

omit [Enum X] [Enum S] in
/-- The product keeps the classes of its algebraic coordinate whenever each letter acts injectively:
the coefficient-1 block that exact preservation requires is the fiber itself. -/
theorem guarded_keepsClasses {P : X → X → Rat} {R : Y → X → X → Rat} (guard : S → Option Y)
    (δ : A → S → S) (a : A) (hδ : ∀ s t, δ a s = δ a t → s = t) :
    KeepsClasses (guarded P R guard δ a) (fun p : X × S => p.2) := by
  have h : ∀ p q : X × S, 0 < guarded P R guard δ a p q → δ a p.2 = q.2 := by
    intro p q hpq
    apply Classical.byContradiction
    intro hn
    have : guarded P R guard δ a p q = 0 := by simp [guarded, dirac, hn]
    rw [this] at hpq; exact absurd hpq (by decide)
  intro p q p' q' hne h1 h2 e
  have := h p p' h1; have := h q q' h2
  exact hne (hδ _ _ (by simp_all))

end Split
end HybridAlgebra
