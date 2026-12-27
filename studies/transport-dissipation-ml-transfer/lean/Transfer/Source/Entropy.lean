import Transfer.Source.Current
import Transfer.Source.Log
/-
Entropy production, bounded from both sides by fractions. The logarithm enters only through `LogGe` and `LogLe`.
-/
namespace EqTransport

section Entropy
variable {n : Nat}

/-- Flow over backflow on an edge. -/
def odds (w : Grid n n) (p : Vec n) (i j : Fin n) : Rat := p i * w i j / (p j * w j i)

/-- Sum over the edges in the direction of the current. -/
def downstream (w : Grid n n) (p : Vec n) (g : Grid n n) : Rat :=
  sum fun i => sum fun j => if 0 < current w p i j then g i j else 0

/-- `q` is at most the entropy production, the sum over edges of current times `ln (flow / backflow)`. -/
def EntropyGe (w : Grid n n) (p : Vec n) (q : Rat) : Prop :=
  ∃ b : Grid n n, (∀ i j, 0 < current w p i j → LogGe (odds w p i j) (b i j)) ∧
    q ≤ downstream w p fun i j => current w p i j * b i j

/-- `q` is at least the entropy production. -/
def EntropyLe (w : Grid n n) (p : Vec n) (q : Rat) : Prop :=
  ∃ b : Grid n n, (∀ i j, 0 < current w p i j → LogLe (odds w p i j) (b i j)) ∧
    downstream w p (fun i j => current w p i j * b i j) ≤ q

theorem downstream_le {w : Grid n n} {p : Vec n} {g h : Grid n n}
    (e : ∀ i j, 0 < current w p i j → g i j ≤ h i j) : downstream w p g ≤ downstream w p h :=
  sum_le fun i => sum_le fun j => by
    split
    · exact e i j (by assumption)
    · exact Rat.le_refl

theorem downstream_congr {w : Grid n n} {p : Vec n} {g h : Grid n n}
    (e : ∀ i j, 0 < current w p i j → g i j = h i j) : downstream w p g = downstream w p h :=
  sum_congr fun i => sum_congr fun j => by
    split
    · exact e i j (by assumption)
    · rfl

theorem downstream_sub (w : Grid n n) (p : Vec n) (g h : Grid n n) :
    downstream w p (fun i j => g i j - h i j) = downstream w p g - downstream w p h := by
  unfold downstream; rw [← sum_sub]
  exact sum_congr fun i => by rw [← sum_sub]; exact sum_congr fun j => by split <;> grind

theorem downstream_mul (w : Grid n n) (p : Vec n) (c : Rat) (g : Grid n n) :
    downstream w p (fun i j => g i j * c) = downstream w p g * c := by
  unfold downstream; rw [← sum_mul]
  exact sum_congr fun i => by rw [← sum_mul]; exact sum_congr fun j => by split <;> grind

theorem downstream_lt {w : Grid n n} {p : Vec n} {g h : Grid n n}
    (e : ∀ i j, 0 < current w p i j → g i j ≤ h i j) {i j : Fin n} (hij : 0 < current w p i j)
    (hlt : g i j < h i j) : downstream w p g < downstream w p h := by
  have hle : ∀ i j, (if 0 < current w p i j then g i j else 0) ≤ if 0 < current w p i j then h i j else 0 :=
    fun i j => by
      split
      · exact e i j (by assumption)
      · exact Rat.le_refl
  refine sum_lt (fun i => sum_le (hle i)) i (sum_lt (hle i) j ?_)
  rw [ite_eq_left hij, ite_eq_left hij]; exact hlt

/-- A symmetric edge quantity that vanishes without current is counted once by either sum. -/
theorem downstream_eq_upper {w : Grid n n} {p : Vec n} {g : Grid n n} (hs : ∀ i j, g i j = g j i)
    (h0 : ∀ i j, current w p i j = 0 → g i j = 0) : downstream w p g = upper g := by
  have h1 := sum_eq_two_upper hs fun i => h0 i i (by unfold current; grind)
  have h2 : sum (fun i => sum (g i)) = downstream w p g + downstream w p g := by
    have h3 : downstream w p g = sum fun i => sum fun j => if 0 < current w p j i then g i j else 0 := by
      unfold downstream; rw [sum_comm]
      exact sum_congr fun i => sum_congr fun j => by rw [hs i j]
    conv => rhs; rhs; rw [h3]
    unfold downstream; rw [← sum_add]
    refine sum_congr fun i => ?_
    rw [← sum_add]
    refine sum_congr fun j => ?_
    have h4 := current_anti w p i j
    rcases Std.lt_trichotomy (current w p i j) 0 with h | h | h
    · rw [ite_eq_right (by grind), ite_eq_left (by grind)]; grind
    · rw [ite_eq_right (by grind), ite_eq_right (by grind), h0 i j h]; grind
    · rw [ite_eq_left h, ite_eq_right (by grind)]; grind
  grind

variable {w : Grid n n} {p : Vec n}

/-- Along the current the backflow is positive and the odds exceed one. -/
theorem odds_facts (hw : IsRates w) (hp : ∀ i, 0 < p i) {i j : Fin n} (h : 0 < current w p i j) :
    0 < p j * w j i ∧ 1 < odds w p i j ∧ p i * w i j = odds w p i j * (p j * w j i) := by
  have h1 : 0 < w i j := by
    apply Rat.not_le.1
    intro h1
    have e : w i j = 0 := Rat.le_antisymm h1 (hw.nonneg i j)
    have := Rat.mul_nonneg (Rat.le_of_lt (hp j)) (hw.nonneg j i)
    unfold current at h; rw [e] at h; grind
  have h2 := Rat.mul_pos (hp j) (hw.undo i j h1)
  refine ⟨h2, ?_, ?_⟩
  · unfold odds; rw [lt_div_iff h2]; unfold current at h; grind
  · unfold odds; rw [div_mul_self h2]

theorem edgeLoss_eq_odds (hw : IsRates w) (hp : ∀ i, 0 < p i) {i j : Fin n} (h : 0 < current w p i j) :
    edgeLoss w p i j = current w p i j * (2 * (odds w p i j - 1) / (odds w p i j + 1)) := by
  obtain ⟨h1, h2, h3⟩ := odds_facts hw hp h
  unfold edgeLoss traffic
  have h4 : current w p i j = (odds w p i j - 1) * (p j * w j i) := by unfold current; rw [h3]; grind
  rw [h3]
  have h5 : odds w p i j * (p j * w j i) + p j * w j i = (odds w p i j + 1) * (p j * w j i) := by grind
  rw [h5]
  generalize odds w p i j = r at *
  generalize p j * w j i = y at *
  rw [h4]
  have : 0 < r + 1 := by grind
  grind

theorem dissipation_downstream (w : Grid n n) (p : Vec n) :
    dissipation w p = downstream w p (edgeLoss w p) :=
  (downstream_eq_upper (edgeLoss_symm w p) fun i j h => by unfold edgeLoss; rw [h]; grind).symm

/-- **Algebraic dissipation is a lower bound for entropy production.** -/
theorem entropy_ge_dissipation (hw : IsRates w) (hp : ∀ i, 0 < p i) : EntropyGe w p (dissipation w p) := by
  refine ⟨fun i j => 2 * (odds w p i j - 1) / (odds w p i j + 1), fun i j h => ?_, ?_⟩
  · exact logGe_two (Rat.le_of_lt (odds_facts hw hp h).2.1)
  · rw [dissipation_downstream]
    exact downstream_le fun i j h => by rw [edgeLoss_eq_odds hw hp h]; exact Rat.le_refl

/-- **The bound is strict** as soon as any current flows. -/
theorem entropy_gt_dissipation (hw : IsRates w) (hp : ∀ i, 0 < p i) {i j : Fin n}
    (h : 0 < current w p i j) : ∃ q, dissipation w p < q ∧ EntropyGe w p q := by
  have hb : ∀ i j, ∃ b, 0 < current w p i j → 2 * (odds w p i j - 1) / (odds w p i j + 1) < b ∧
      LogGe (odds w p i j) b := by
    intro i j
    by_cases hij : 0 < current w p i j
    · obtain ⟨b, h1, h2⟩ := logGe_two_strict (odds_facts hw hp hij).2.1
      exact ⟨b, fun _ => ⟨h1, h2⟩⟩
    · exact ⟨0, fun h => absurd h hij⟩
  let b : Grid n n := fun i j => Classical.choose (hb i j)
  have hb1 : ∀ i j, 0 < current w p i j → 2 * (odds w p i j - 1) / (odds w p i j + 1) < b i j ∧
      LogGe (odds w p i j) (b i j) := fun i j => Classical.choose_spec (hb i j)
  have hlt : ∀ i j, 0 < current w p i j → edgeLoss w p i j < current w p i j * b i j := fun i j hij => by
    rw [edgeLoss_eq_odds hw hp hij]
    exact Rat.mul_lt_mul_of_pos_left (hb1 i j hij).1 hij
  refine ⟨_, ?_, b, fun i j hij => (hb1 i j hij).2, Rat.le_refl⟩
  rw [dissipation_downstream]
  exact downstream_lt (fun i j hij => Rat.le_of_lt (hlt i j hij)) h (hlt i j h)

/-- Lower bounds never exceed upper bounds. -/
theorem entropy_consistent (hw : IsRates w) (hp : ∀ i, 0 < p i) {q r : Rat} (hq : EntropyGe w p q)
    (hr : EntropyLe w p r) : q ≤ r := by
  obtain ⟨b, h1, h2⟩ := hq
  obtain ⟨c, h3, h4⟩ := hr
  refine Rat.le_trans h2 (Rat.le_trans (downstream_le fun i j h => ?_) h4)
  have := (odds_facts hw hp h).2.1
  exact mul_le_left (log_consistent (by grind) (h1 i j h) (h3 i j h)) (Rat.le_of_lt h)

/-- **Entropy production is one number:** the bounds meet up to any positive error. -/
theorem entropy_gap (hw : IsRates w) (hp : ∀ i, 0 < p i) {e : Rat} (he : 0 < e) :
    ∃ q r, EntropyGe w p q ∧ EntropyLe w p r ∧ r - q < e := by
  let T := downstream w p (current w p)
  have hT : 0 ≤ T := by
    have := downstream_le (w := w) (p := p) (g := fun _ _ => 0 * (0 : Rat)) (h := current w p)
      fun i j h => by grind
    rw [downstream_mul] at this; simp only [T]; grind
  have hd : 0 < e / (T + 1) := div_pos he (by grind)
  have hb : ∀ i j, ∃ b c, 0 < current w p i j →
      LogGe (odds w p i j) b ∧ LogLe (odds w p i j) c ∧ c - b < e / (T + 1) := by
    intro i j
    by_cases hij : 0 < current w p i j
    · obtain ⟨b, c, -, h1, h2, h3⟩ := log_gap (Rat.le_of_lt (odds_facts hw hp hij).2.1) hd
      exact ⟨b, c, fun _ => ⟨h1, h2, h3⟩⟩
    · exact ⟨0, 0, fun h => absurd h hij⟩
  let b : Grid n n := fun i j => Classical.choose (hb i j)
  let c : Grid n n := fun i j => Classical.choose (Classical.choose_spec (hb i j))
  have hbc : ∀ i j, 0 < current w p i j →
      LogGe (odds w p i j) (b i j) ∧ LogLe (odds w p i j) (c i j) ∧ c i j - b i j < e / (T + 1) :=
    fun i j => Classical.choose_spec (Classical.choose_spec (hb i j))
  refine ⟨_, _, ⟨b, fun i j h => (hbc i j h).1, Rat.le_refl⟩, ⟨c, fun i j h => (hbc i j h).2.1, Rat.le_refl⟩, ?_⟩
  rw [← downstream_sub]
  have h1 := downstream_le (w := w) (p := p) (g := fun i j => current w p i j * c i j - current w p i j * b i j)
    (h := fun i j => current w p i j * (e / (T + 1))) fun i j h => by
      have := mul_le_left (Rat.le_of_lt (hbc i j h).2.2) (Rat.le_of_lt h)
      grind
  rw [downstream_mul] at h1
  have h2 : T * (e / (T + 1)) < e := by
    have h3 := div_mul_self (a := e) (show 0 < T + 1 by grind)
    have : (T + 1) * (e / (T + 1)) = e := by rw [Rat.mul_comm]; exact h3
    have : T * (e / (T + 1)) = e - e / (T + 1) := by grind
    grind
  exact lt_of_le_of_lt h1 h2

/-- An upper bound without logarithms: the sum of `J^2` over the backflow. -/
theorem entropy_le_square (hw : IsRates w) (hp : ∀ i, 0 < p i) :
    EntropyLe w p (downstream w p fun i j => current w p i j * current w p i j / (p j * w j i)) := by
  refine ⟨fun i j => odds w p i j - 1, fun i j h => logLe_tangent (Rat.le_of_lt (odds_facts hw hp h).2.1), ?_⟩
  refine downstream_le fun i j h => ?_
  obtain ⟨h1, h2, h3⟩ := odds_facts hw hp h
  have h4 : current w p i j = (odds w p i j - 1) * (p j * w j i) := by unfold current; rw [h3]; grind
  have h5 : odds w p i j - 1 = current w p i j / (p j * w j i) := by
    rw [h4]; generalize odds w p i j - 1 = r; generalize p j * w j i = y at *; grind
  show current w p i j * (odds w p i j - 1) ≤ _
  rw [h5]
  generalize current w p i j = J at *
  generalize p j * w j i = y at *
  rw [show J * (J / y) = J * J / y by grind]; exact Rat.le_refl

/-- **Entropy production vanishes exactly at detailed balance.** -/
theorem entropy_zero_iff (hw : IsRates w) (hp : ∀ i, 0 < p i) : EntropyLe w p 0 ↔ Balanced w p := by
  constructor
  · intro h
    have h1 := entropy_consistent hw hp (entropy_ge_dissipation hw hp) h
    exact (dissipation_zero_iff hw hp).1 (Rat.le_antisymm h1 (dissipation_nonneg hw hp))
  · intro h
    refine ⟨fun _ _ => 0, fun i j hij => ?_, ?_⟩
    · rw [balanced_iff_current.1 h i j] at hij; exact absurd hij (by decide)
    · have := downstream_le (w := w) (p := p) (g := fun i j => current w p i j * 0) (h := fun _ _ => 0 * (0 : Rat))
        fun i j _ => by grind
      rw [downstream_mul w p 0 fun _ _ => 0] at this; grind

end Entropy

end EqTransport
