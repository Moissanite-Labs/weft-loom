import Transfer.Source.Entropy
/-
Precision costs dissipation: a Cauchy-Schwarz inequality between a weighted current, its short-time variance and
the algebraic dissipation.
-/
namespace EqTransport

section Precision
variable {n : Nat} {w : Grid n n} {p : Vec n}

/-- Weighted current: every jump over the edge `i < j` counts `c i j`, every jump back counts `-c i j`. -/
def observed (w : Grid n n) (p : Vec n) (c : Grid n n) : Rat := upper fun i j => c i j * current w p i j

/-- Variance of that count per unit of time, for short times: jumps are then independent, and each adds the square
of its weight. -/
def variance (w : Grid n n) (p : Vec n) (c : Grid n n) : Rat :=
  upper fun i j => c i j * c i j * traffic w p i j

theorem variance_nonneg (hw : IsRates w) (hp : ∀ i, 0 < p i) (c : Grid n n) : 0 ≤ variance w p c :=
  upper_nonneg fun i j _ => Rat.mul_nonneg (sq_nonneg _) (traffic_nonneg hw hp i j)

/-- Squared mismatch between the current and `t` times weight times traffic. -/
def mismatch (w : Grid n n) (p : Vec n) (c : Grid n n) (t : Rat) (i j : Fin n) : Rat :=
  (t * (c i j * traffic w p i j) - current w p i j) * (t * (c i j * traffic w p i j) - current w p i j) /
    traffic w p i j

theorem mismatch_nonneg (hw : IsRates w) (hp : ∀ i, 0 < p i) (c : Grid n n) (t : Rat) (i j : Fin n) :
    0 ≤ mismatch w p c t i j := by
  have h1 := traffic_nonneg hw hp i j
  unfold mismatch
  by_cases h : traffic w p i j = 0
  · rw [h]; grind
  · exact div_nonneg (sq_nonneg _) (by grind)

theorem mismatch_sum (hw : IsRates w) (hp : ∀ i, 0 < p i) (c : Grid n n) (t : Rat) :
    upper (mismatch w p c t) =
      variance w p c * (t * t) - 2 * observed w p c * t + dissipation w p / 2 := by
  have h : ∀ i j, i < j → mismatch w p c t i j =
      ((t * t) * (c i j * c i j * traffic w p i j) + (-2 * t) * (c i j * current w p i j)) +
        1 / 2 * edgeLoss w p i j := by
    intro i j _
    unfold mismatch edgeLoss
    by_cases h : traffic w p i j = 0
    · rw [current_zero_of_traffic hw hp h, h]; grind
    · grind
  rw [upper_congr h, upper_add, upper_add, upper_mul, upper_mul, upper_mul]
  unfold variance observed dissipation; grind

/-- **Precision costs dissipation.** The squared current is at most half the variance times the dissipation. -/
theorem precision_bound (hw : IsRates w) (hp : ∀ i, 0 < p i) (c : Grid n n) :
    observed w p c * observed w p c ≤ 1 / 2 * variance w p c * dissipation w p := by
  have h := discriminant (a := variance w p c) (b := observed w p c) (c := dissipation w p / 2)
    (variance_nonneg hw hp c) fun t => by
      rw [← mismatch_sum hw hp]; exact upper_nonneg fun i j _ => mismatch_nonneg hw hp c t i j
  grind

/-- The same bound as a ratio: relative uncertainty times dissipation is at least two. -/
theorem uncertainty_bound (hw : IsRates w) (hp : ∀ i, 0 < p i) {c : Grid n n} (h : observed w p c ≠ 0) :
    2 ≤ variance w p c / (observed w p c * observed w p c) * dissipation w p := by
  have h1 := precision_bound hw hp c
  have h2 : 0 < observed w p c * observed w p c := by
    have := sq_nonneg (observed w p c)
    have : observed w p c * observed w p c ≠ 0 := fun h0 => by
      rcases Rat.mul_eq_zero.1 h0 with h3 | h3 <;> exact h h3
    grind
  rw [show variance w p c / (observed w p c * observed w p c) * dissipation w p =
    variance w p c * dissipation w p / (observed w p c * observed w p c) by grind, le_div_iff h2]
  grind

/-- **When the bound is tight:** exactly when the weights are proportional to current over traffic. -/
theorem precision_tight_iff (hw : IsRates w) (hp : ∀ i, 0 < p i) {c : Grid n n} (hV : 0 < variance w p c) :
    observed w p c * observed w p c = 1 / 2 * variance w p c * dissipation w p ↔
      ∃ t, ∀ i j, i < j → current w p i j = t * (c i j * traffic w p i j) := by
  constructor
  · intro h
    refine ⟨observed w p c / variance w p c, fun i j hij => ?_⟩
    have h1 := mismatch_sum hw hp c (observed w p c / variance w p c)
    have h2 : upper (mismatch w p c (observed w p c / variance w p c)) = 0 := by
      rw [h1]
      generalize observed w p c = O at *
      generalize variance w p c = V at *
      generalize dissipation w p = D at *
      have h3 : D = 2 * (O * O) / V := by grind
      rw [h3]; grind
    have h3 := upper_eq_zero (fun i j _ => mismatch_nonneg hw hp c _ i j) h2 hij
    unfold mismatch at h3
    by_cases h0 : traffic w p i j = 0
    · rw [current_zero_of_traffic hw hp h0, h0]; grind
    · generalize observed w p c / variance w p c * (c i j * traffic w p i j) = x at *
      have h4 : (x - current w p i j) * (x - current w p i j) = 0 := by grind
      rcases Rat.mul_eq_zero.1 h4 with h5 | h5 <;> grind
  · rintro ⟨t, h⟩
    have h1 : observed w p c = t * variance w p c := by
      unfold observed variance; rw [← upper_mul]
      exact upper_congr fun i j hij => by rw [h i j hij]; grind
    have h2 : dissipation w p = 2 * (t * t) * variance w p c := by
      unfold dissipation variance; rw [← upper_mul]
      refine upper_congr fun i j hij => ?_
      unfold edgeLoss
      by_cases h0 : traffic w p i j = 0
      · rw [h0]; grind
      · rw [h i j hij]; grind
    rw [h1, h2]; grind

/-- **The bound is attained** by the weights current over traffic. -/
theorem precision_attained (hw : IsRates w) (hp : ∀ i, 0 < p i) :
    let c : Grid n n := fun i j => current w p i j / traffic w p i j
    observed w p c * observed w p c = 1 / 2 * variance w p c * dissipation w p := by
  intro c
  have h : ∀ i j, current w p i j = c i j * traffic w p i j := by
    intro i j
    by_cases h0 : traffic w p i j = 0
    · rw [current_zero_of_traffic hw hp h0, h0]; grind
    · simp only [c]; grind
  have h1 : observed w p c = variance w p c := by
    unfold observed variance
    exact upper_congr fun i j _ => by rw [h i j]; grind
  have h2 : dissipation w p = 2 * variance w p c := by
    unfold dissipation variance; rw [← upper_mul]
    refine upper_congr fun i j _ => ?_
    unfold edgeLoss
    by_cases h0 : traffic w p i j = 0
    · rw [h0]; grind
    · rw [h i j]; grind
  rw [h1, h2]; grind

/-- **A price for precision.** A clock whose squared current is at least `d` times its variance dissipates at least
`2 d`. -/
theorem precision_price (hw : IsRates w) (hp : ∀ i, 0 < p i) {c : Grid n n} (hV : 0 < variance w p c) {d : Rat}
    (h : d * variance w p c ≤ observed w p c * observed w p c) : 2 * d ≤ dissipation w p := by
  have h1 := Rat.le_trans h (precision_bound hw hp c)
  refine Rat.le_of_mul_le_mul_right (c := variance w p c) ?_ hV
  grind

/-- At detailed balance no weighted current flows, whatever the weights. -/
theorem no_clock_at_balance (hw : IsRates w) (hp : ∀ i, 0 < p i) (h : Balanced w p) (c : Grid n n) :
    observed w p c = 0 := by
  have h1 := precision_bound hw hp c
  rw [(dissipation_zero_iff hw hp).2 h] at h1
  have h2 := sq_nonneg (observed w p c)
  have h3 : observed w p c * observed w p c = 0 := by grind
  rcases Rat.mul_eq_zero.1 h3 with h4 | h4 <;> exact h4

/-- The same price in terms of entropy production. -/
theorem precision_entropy (hw : IsRates w) (hp : ∀ i, 0 < p i) (c : Grid n n) {s : Rat} (hs : EntropyLe w p s) :
    2 * (observed w p c * observed w p c) ≤ variance w p c * s := by
  have h1 := precision_bound hw hp c
  have h2 := entropy_consistent hw hp (entropy_ge_dissipation hw hp) hs
  have := mul_le_left h2 (variance_nonneg hw hp c)
  grind

end Precision

end EqTransport
