import Transfer.Source.Spectral
/-
Immunization as a cut of the transmission network. Group `i` receives the immune fraction `p i`, a
dose costs `c i` per unit of coverage (the size of the group), and control means that the remaining
network is subcritical.
-/
namespace BioThreshold

section Defs
variable {n : Nat}

/-- The network that is left when the fraction `p i` of each group is immune. -/
def treat (p : Vec n) (K : Mat n) : Mat n := fun i j => (1 - p i) * K i j
def Allocation (p : Vec n) : Prop := ∀ i, 0 ≤ p i ∧ p i ≤ 1
def Controls (K : Mat n) (p : Vec n) : Prop := Subcritical (treat p K)
/-- Total number of doses. -/
def dose (c p : Vec n) : Rat := sum fun i => c i * p i
/-- Proportionate mixing: contacts split by the activity of the two groups. -/
def mixing (a b : Vec n) : Mat n := fun i j => a i * b j

end Defs

section General
variable {n : Nat} {K : Mat n}

theorem nonneg_treat (hK : Nonneg K) {p : Vec n} (hp : Allocation p) : Nonneg (treat p K) :=
  fun i j => Rat.mul_nonneg (by have := (hp i).2; grind) (hK i j)

theorem treat_uniform (p : Rat) (K : Mat n) : treat (fun _ => p) K = scale (1 - p) K := rfl

/-- More coverage never hurts. -/
theorem Controls.mono (hK : Nonneg K) {p q : Vec n} (h : Controls K p) (hpq : ∀ i, p i ≤ q i) :
    Controls K q :=
  Subcritical.mono h fun i j => mul_le_right (by have := hpq i; grind) (hK i j)

/-- If the network grows by `l` on the profile `w`, some group on that profile needs coverage above
`1 - 1/l`. -/
theorem some_group_above (hK : Nonneg K) {w : Vec n} {l : Rat} (hl : 0 < l) (hw : ∀ i, 0 ≤ w i)
    (hw0 : ∃ i, 0 < w i) (h : ∀ i, l * w i ≤ mulVec K w i) {p : Vec n} (hp : Allocation p)
    (hc : Controls K p) : ∃ i, 0 < w i ∧ 1 - 1 / l < p i := by
  apply Classical.byContradiction
  intro hn
  refine not_both (nonneg_treat hK hp) hc ⟨w, hw, hw0, fun i => ?_⟩
  have e : mulVec (treat p K) w i = (1 - p i) * mulVec K w i := by
    show sum _ = _ * sum _
    rw [← mul_sum]; exact sum_congr fun j => by simp only [treat]; grind
  rw [e]
  by_cases hi : 0 < w i
  · have h1 : p i ≤ 1 - 1 / l := Rat.not_lt.1 fun h' => hn ⟨i, hi, h'⟩
    have h2 := mul_le_left (h i) (show 0 ≤ 1 - p i by have := (hp i).2; grind)
    have h3 := mul_le_right (show 1 / l ≤ 1 - p i by grind) (Rat.le_of_lt hl)
    rw [div_mul_self hl] at h3
    have h4 := mul_le_right h3 (hw i)
    grind
  · have h1 : w i = 0 := Rat.le_antisymm (Rat.not_lt.1 hi) (hw i)
    have := Rat.mul_nonneg (show 0 ≤ 1 - p i by have := (hp i).2; grind) (mulVec_nonneg hK hw i)
    grind

/-- Lower bound from a pair of witness vectors: if `a i * b j ≤ K i j`, every successful allocation
removes more than `sum a b - 1` of the products `a i * b i`. -/
theorem minorant_floor (hK : Nonneg K) {a b : Vec n} (ha : ∀ i, 0 ≤ a i) (hb : ∀ i, 0 ≤ b i)
    (hab : ∀ i j, a i * b j ≤ K i j) {p : Vec n} (hp : Allocation p) (hc : Controls K p) :
    (sum fun i => a i * b i) - 1 < sum fun i => p i * (a i * b i) := by
  apply Rat.not_le.1
  intro h
  let w : Vec n := fun i => (1 - p i) * a i
  have hd : ∀ i, 0 ≤ 1 - p i := fun i => by have := (hp i).2; grind
  have hw : ∀ i, 0 ≤ w i := fun i => Rat.mul_nonneg (hd i) (ha i)
  have hs : 1 ≤ sum fun i => b i * w i := by
    have e : (sum fun i => b i * w i) = (sum fun i => a i * b i) - sum fun i => p i * (a i * b i) := by
      rw [← sum_sub]; exact sum_congr fun i => by show b i * ((1 - p i) * a i) = _; grind
    rw [e]; grind
  refine not_both (nonneg_treat hK hp) hc ⟨w, hw, ?_, fun i => ?_⟩
  · obtain ⟨i, hi⟩ := exists_pos_of_sum_pos (lt_of_lt_of_le (by decide) hs)
    refine ⟨i, Rat.not_le.1 fun h0 => ?_⟩
    have := mul_le_left h0 (hb i)
    grind
  · have h1 : (1 - p i) * a i * (sum fun j => b j * w j) ≤ mulVec (treat p K) w i := by
      show _ ≤ sum _
      rw [← mul_sum]
      refine sum_le fun j => ?_
      have h2 := mul_le_left (mul_le_right (hab i j) (hw j)) (hd i)
      simp only [treat]; grind
    have h2 := mul_le_left hs (hw i)
    have h3 : w i = (1 - p i) * a i := rfl
    rw [← h3] at h1
    grind

/-- Minimum-dose floor by linear duality: nonnegative multipliers `y k` on witness pairs and
nonnegative slacks `s i` for the ceiling `p i ≤ 1`. -/
theorem dose_floor (hK : Nonneg K) {m : Nat} {a b : Fin m → Vec n} {y : Vec m} {c s : Vec n}
    (ha : ∀ k i, 0 ≤ a k i) (hb : ∀ k i, 0 ≤ b k i) (hab : ∀ k i j, a k i * b k j ≤ K i j)
    (hy : ∀ k, 0 ≤ y k) (hs : ∀ i, 0 ≤ s i)
    (h : ∀ i, (sum fun k => y k * (a k i * b k i)) ≤ c i + s i)
    {p : Vec n} (hp : Allocation p) (hc : Controls K p) :
    (sum fun k => y k * ((sum fun i => a k i * b k i) - 1)) - sum s ≤ dose c p := by
  have h1 : (sum fun k => y k * ((sum fun i => a k i * b k i) - 1))
      ≤ sum fun k => sum fun i => p i * (y k * (a k i * b k i)) := by
    refine sum_le fun k => ?_
    have h2 := minorant_floor hK (ha k) (hb k) (hab k) hp hc
    have h3 := mul_le_left (Rat.le_of_lt h2) (hy k)
    refine Rat.le_trans h3 ?_
    rw [← mul_sum]
    exact sum_le fun i => by grind
  rw [sum_comm] at h1
  have h2 : (sum fun i => sum fun k => p i * (y k * (a k i * b k i))) ≤ sum fun i => c i * p i + s i := by
    refine sum_le fun i => ?_
    rw [mul_sum]
    have h3 := mul_le_left (h i) (hp i).1
    have h4 := mul_le_right (hp i).2 (hs i)
    grind
  rw [sum_add] at h2
  show _ ≤ sum _
  have := Rat.le_trans h1 h2
  grind

end General

/-! ### Proportionate mixing: the exact law -/

section Mixing
variable {n : Nat} {a b : Vec n}

theorem nonneg_mixing (ha : ∀ i, 0 ≤ a i) (hb : ∀ i, 0 ≤ b i) : Nonneg (mixing a b) :=
  fun i j => Rat.mul_nonneg (ha i) (hb j)

/-- Control of a proportionate network is one linear inequality in the coverages. -/
theorem mixing_controls_iff (ha : ∀ i, 0 ≤ a i) (hb : ∀ i, 0 ≤ b i) {p : Vec n} (hp : Allocation p) :
    Controls (mixing a b) p ↔ (sum fun i => a i * b i) - 1 < sum fun i => p i * (a i * b i) := by
  refine ⟨minorant_floor (nonneg_mixing ha hb) ha hb (fun _ _ => Rat.le_refl) hp, fun h => ?_⟩
  have hd : ∀ i, 0 ≤ 1 - p i := fun i => by have := (hp i).2; grind
  let s : Rat := sum fun i => (1 - p i) * a i * b i
  let A : Rat := sum fun i => (1 - p i) * a i
  have hA : 0 ≤ A := sum_nonneg fun i => Rat.mul_nonneg (hd i) (ha i)
  have hs : s < 1 := by
    have e : s = (sum fun i => a i * b i) - sum fun i => p i * (a i * b i) := by
      rw [← sum_sub]; exact sum_congr fun i => by grind
    rw [e]; grind
  have he : 0 < (1 - s) / (A + 1) := div_pos (by grind) (by grind)
  refine ⟨fun i => b i + (1 - s) / (A + 1), fun i => by have := hb i; grind, fun j => ?_⟩
  have e : vecMul (fun i => b i + (1 - s) / (A + 1)) (treat p (mixing a b)) j
      = (s + (1 - s) / (A + 1) * A) * b j := by
    show sum _ = (sum _ + _ * sum _) * _
    rw [← mul_sum, ← sum_add, ← sum_mul]
    exact sum_congr fun i => by simp only [treat, mixing]; grind
  rw [e]
  have h1 := div_mul_self (a := 1 - s) (show 0 < A + 1 by grind)
  have h2 := mul_le_right (show s + (1 - s) / (A + 1) * A ≤ 1 by grind) (hb j)
  grind

theorem dose_uniform (c : Vec n) (p : Rat) : dose c (fun _ => p) = sum c * p := sum_mul p c

/-- Uniform coverage of a proportionate network works exactly above `1 - 1/R`. -/
theorem mixing_uniform_iff (ha : ∀ i, 0 ≤ a i) (hb : ∀ i, 0 ≤ b i) {R p : Rat}
    (hR : (sum fun i => a i * b i) = R) (hR0 : 0 < R) (h0 : 0 ≤ p) (h1 : p ≤ 1) :
    Controls (mixing a b) (fun _ => p) ↔ 1 - 1 / R < p := by
  rw [mixing_controls_iff ha hb fun _ => ⟨h0, h1⟩, mul_sum, hR]
  have e : 1 / R * R = 1 := div_mul_self hR0
  constructor
  · intro h
    have := Rat.lt_of_mul_lt_mul_right (a := 1 - 1 / R) (b := p) (c := R) (by grind) (Rat.le_of_lt hR0)
    exact this
  · intro h
    have := Rat.mul_lt_mul_of_pos_right h hR0
    grind

/-- When every dose removes the same amount of transmission, uniform coverage is already optimal. -/
theorem homogeneous_floor (ha : ∀ i, 0 ≤ a i) (hb : ∀ i, 0 ≤ b i) {c : Vec n} {R : Rat}
    (hR : (sum fun i => a i * b i) = R) (hR0 : 0 < R) (hC : 0 < sum c)
    (h : ∀ i j, a i * b i * c j = a j * b j * c i) {p : Vec n} (hp : Allocation p)
    (hc : Controls (mixing a b) p) : sum c * (1 - 1 / R) < dose c p := by
  have h1 := (mixing_controls_iff ha hb hp).1 hc
  rw [hR] at h1
  -- each product is the share `R / sum c` of the cost
  have h2 : ∀ i, a i * b i * sum c = R * c i := by
    intro i
    rw [← mul_sum, ← hR, ← sum_mul]
    exact sum_congr fun j => h i j
  have h3 : (sum fun i => p i * (a i * b i)) * sum c = R * dose c p := by
    show _ = R * sum _
    rw [← sum_mul, ← mul_sum]
    exact sum_congr fun i => by have := h2 i; grind
  have h4 := Rat.mul_lt_mul_of_pos_right h1 hC
  rw [h3] at h4
  refine Rat.lt_of_mul_lt_mul_left (c := R) ?_ (Rat.le_of_lt hR0)
  have e : 1 / R * R = 1 := div_mul_self hR0
  grind

/-- When two groups differ in transmission removed per dose, moving doses to the better one is
strictly cheaper than uniform coverage. -/
theorem targeted_beats_uniform (ha : ∀ i, 0 ≤ a i) (hb : ∀ i, 0 ≤ b i) {c : Vec n} {R : Rat}
    (hR : (sum fun i => a i * b i) = R) (hR1 : 1 < R) (hc : ∀ i, 0 < c i) {i j : Fin n}
    (h : a j * b j * c i < a i * b i * c j) :
    ∃ p, Allocation p ∧ Controls (mixing a b) p ∧ dose c p < sum c * (1 - 1 / R) := by
  have hR0 : 0 < R := by grind
  have hij : i ≠ j := by rintro rfl; exact Rat.lt_irrefl h
  have e : 1 / R * R = 1 := div_mul_self hR0
  have hq0 : 0 < 1 / R := div_pos (by decide) hR0
  have hq1 : 0 < 1 - 1 / R := by
    have := (div_lt_iff (a := 1) (b := R) (c := 1) hR0).2 (by grind); grind
  have hgi : 0 ≤ a i * b i := Rat.mul_nonneg (ha i) (hb i)
  have hgj : 0 ≤ a j * b j := Rat.mul_nonneg (ha j) (hb j)
  have hi := hc i
  have hj := hc j
  -- raise group `i` by `t (g j + u) `, lower group `j` by `t g i`, where `u` is a small surplus
  let D : Rat := a i * b i * c j - a j * b j * c i
  have hD : 0 < D := by show 0 < _ - _; grind
  let u : Rat := D / (2 * c i)
  have hu : 0 < u := div_pos hD (by grind)
  have hu' : u * (2 * c i) = D := div_mul_self (by grind)
  have hx0 : 0 < a j * b j + u := by grind
  have hy0 : 0 < a i * b i := by
    have h1 := Rat.mul_nonneg hgj (Rat.le_of_lt hi)
    rcases Rat.le_iff_lt_or_eq.1 hgi with h2 | h2
    · exact h2
    · rw [← h2] at h; grind
  obtain ⟨t, ht, ht1, ht2⟩ : ∃ t : Rat, 0 < t ∧ t * (a j * b j + u) ≤ 1 / R ∧ t * (a i * b i) ≤ 1 - 1 / R := by
    refine ⟨min (1 / R / (a j * b j + u)) ((1 - 1 / R) / (a i * b i)), ?_, ?_, ?_⟩
    · have := div_pos hq0 hx0
      have := div_pos hq1 hy0
      grind
    · exact (le_div_iff hx0).1 (by grind)
    · exact (le_div_iff hy0).1 (by grind)
  let p : Vec n := fun k => (1 - 1 / R) + (if k = i then t * (a j * b j + u) else 0)
    - (if k = j then t * (a i * b i) else 0)
  have ht1' : 0 ≤ t * (a j * b j + u) := Rat.le_of_lt (Rat.mul_pos ht hx0)
  have ht2' : 0 ≤ t * (a i * b i) := Rat.le_of_lt (Rat.mul_pos ht hy0)
  have hp : Allocation p := by
    intro k
    by_cases h1 : k = i
    · have h2 : k ≠ j := fun h' => hij (h1 ▸ h')
      simp only [p, ite_eq_left h1, ite_eq_right h2]; constructor <;> grind
    · by_cases h2 : k = j
      · simp only [p, ite_eq_right h1, ite_eq_left h2]; constructor <;> grind
      · simp only [p, ite_eq_right h1, ite_eq_right h2]; constructor <;> grind
  have expand : ∀ f : Vec n, (sum fun k => f k * p k)
      = sum f * (1 - 1 / R) + f i * (t * (a j * b j + u)) - f j * (t * (a i * b i)) := by
    intro f
    have e1 : (sum fun k => f k * p k) = sum fun k => (f k * (1 - 1 / R)
        + (if k = i then f k * (t * (a j * b j + u)) else 0))
        - (if k = j then f k * (t * (a i * b i)) else 0) := by
      refine sum_congr fun k => ?_
      show f k * (_ + _ - _) = _
      by_cases h1 : k = i <;> by_cases h2 : k = j <;> simp only [h1, h2, ite_true, ite_false] <;> grind
    rw [e1, sum_sub, sum_add, sum_mul, sum_ite_eq i fun k => f k * (t * (a j * b j + u)),
      sum_ite_eq j fun k => f k * (t * (a i * b i))]
  refine ⟨p, hp, ?_, ?_⟩
  · rw [mixing_controls_iff ha hb hp]
    have e1 : (sum fun k => p k * (a k * b k)) = sum fun k => (a k * b k) * p k :=
      sum_congr fun k => Rat.mul_comm _ _
    rw [e1, expand fun k => a k * b k, hR]
    have := Rat.mul_pos (Rat.mul_pos ht hy0) hu
    grind
  · show sum _ < _
    rw [expand c]
    have h1 : c i * (a j * b j + u) - c j * (a i * b i) = -(u * c i) := by
      show _ = _
      have : u * (2 * c i) = a i * b i * c j - a j * b j * c i := hu'
      grind
    have h2 := Rat.mul_pos ht (Rat.mul_pos hu hi)
    have h3 : c i * (t * (a j * b j + u)) - c j * (t * (a i * b i)) = t * -(u * c i) := by
      rw [← h1]; grind
    generalize c i * (t * (a j * b j + u)) = X at *
    generalize c j * (t * (a i * b i)) = Y at *
    generalize sum c * (1 - 1 / R) = Z
    grind

/-- Uniform coverage is optimal exactly for homogeneous networks. -/
theorem uniform_optimal_iff (ha : ∀ i, 0 ≤ a i) (hb : ∀ i, 0 ≤ b i) {c : Vec n} {R : Rat}
    (hR : (sum fun i => a i * b i) = R) (hR1 : 1 < R) (hc : ∀ i, 0 < c i) (hn : 0 < n) :
    (∀ p, Allocation p → Controls (mixing a b) p → sum c * (1 - 1 / R) ≤ dose c p) ↔
      ∀ i j, a i * b i * c j = a j * b j * c i := by
  constructor
  · intro h i j
    apply Classical.byContradiction
    intro hne
    have hlt : a i * b i * c j < a j * b j * c i ∨ a j * b j * c i < a i * b i * c j := by grind
    rcases hlt with h1 | h1
    · obtain ⟨p, h2, h3, h4⟩ := targeted_beats_uniform ha hb hR hR1 hc h1
      exact Rat.not_le.2 h4 (h p h2 h3)
    · obtain ⟨p, h2, h3, h4⟩ := targeted_beats_uniform ha hb hR hR1 hc h1
      exact Rat.not_le.2 h4 (h p h2 h3)
  · intro h p hp hcp
    exact Rat.le_of_lt (homogeneous_floor ha hb hR (by grind)
      (sum_pos (fun i => Rat.le_of_lt (hc i)) ⟨0, hn⟩ (hc _)) h hp hcp)

end Mixing

/-! ### A hub and its leaves -/

section Star
variable {n : Nat}

/-- Group `0` is the hub. Leaf `j` infects the hub at rate `f j` and is infected at rate `h j`. -/
def star (f h : Vec n) : Mat (n + 1) :=
  Fin.cases (Fin.cases 0 f) fun i => Fin.cases (h i) fun _ => 0

theorem nonneg_star {f h : Vec n} (hf : ∀ j, 0 ≤ f j) (hh : ∀ j, 0 ≤ h j) : Nonneg (star f h) := by
  intro i j
  refine Fin.cases ?_ (fun i => ?_) i <;> refine Fin.cases ?_ (fun j => ?_) j
  · exact Rat.le_refl
  · exact hf j
  · exact hh i
  · exact Rat.le_refl

/-- Control of a star is one product inequality. -/
theorem star_controls_iff {f h : Vec n} (hf : ∀ j, 0 ≤ f j) (hh : ∀ j, 0 ≤ h j) {p : Vec (n + 1)}
    (hp : Allocation p) :
    Controls (star f h) p ↔ (1 - p 0) * (sum fun j => (1 - p j.succ) * (f j * h j)) < 1 := by
  have hd : ∀ i, 0 ≤ 1 - p i := fun i => by have := (hp i).2; grind
  constructor
  · intro hc
    apply Rat.not_le.1
    intro h1
    refine not_both (nonneg_treat (nonneg_star hf hh) hp) hc
      ⟨Fin.cases 1 fun j => (1 - p j.succ) * h j, ?_, ⟨0, by simp; decide⟩, ?_⟩
    · intro i
      refine Fin.cases ?_ (fun j => ?_) i
      · simp; decide
      · exact Rat.mul_nonneg (hd _) (hh j)
    · intro i
      refine Fin.cases ?_ (fun i => ?_) i
      · show 1 ≤ (1 - p 0) * 0 * 1 + sum fun j => (1 - p 0) * f j * ((1 - p j.succ) * h j)
        have e : (sum fun j => (1 - p 0) * f j * ((1 - p j.succ) * h j))
            = (1 - p 0) * sum fun j => (1 - p j.succ) * (f j * h j) := by
          rw [← mul_sum]; exact sum_congr fun j => by grind
        rw [e]; grind
      · show (1 - p i.succ) * h i
          ≤ (1 - p i.succ) * h i * 1 + sum fun j : Fin n => (1 - p i.succ) * 0 * ((1 - p j.succ) * h j)
        rw [sum_congr (g := fun _ => 0) fun j => by grind, sum_zero]; grind
  · intro h1
    let s : Rat := (1 - p 0) * sum fun j => (1 - p j.succ) * (f j * h j)
    let H : Rat := sum fun j => (1 - p j.succ) * h j
    have hs : s < 1 := h1
    have hH : 0 ≤ H := sum_nonneg fun j => Rat.mul_nonneg (hd _) (hh j)
    let e : Rat := (1 - s) / (H + 1)
    have he : 0 < e := div_pos (by grind) (by grind)
    have he' : e * (H + 1) = 1 - s := div_mul_self (by grind)
    refine ⟨Fin.cases 1 fun j => (1 - p 0) * f j + e, ?_, ?_⟩
    · intro i
      refine Fin.cases ?_ (fun j => ?_) i
      · simp; decide
      · have := Rat.mul_nonneg (hd 0) (hf j)
        show 0 < (1 - p 0) * f j + e
        grind
    · intro j
      refine Fin.cases ?_ (fun j => ?_) j
      · show 1 * ((1 - p 0) * 0) + (sum fun i => ((1 - p 0) * f i + e) * ((1 - p i.succ) * h i)) < 1
        have e1 : (sum fun i => ((1 - p 0) * f i + e) * ((1 - p i.succ) * h i)) = s + e * H := by
          show _ = _ * sum _ + e * sum _
          rw [← mul_sum, ← mul_sum, ← sum_add]; exact sum_congr fun j => by grind
        rw [e1]; grind
      · show 1 * ((1 - p 0) * f j) + (sum fun i : Fin n => ((1 - p 0) * f i + e) * ((1 - p i.succ) * 0))
          < (1 - p 0) * f j + e
        rw [sum_congr (g := fun _ => 0) fun j => by grind, sum_zero]; grind

/-- Coverage of the hub alone. -/
def hubOnly (q : Rat) : Vec (n + 1) := Fin.cases q fun _ => 0

theorem hubOnly_controls_iff {f h : Vec n} (hf : ∀ j, 0 ≤ f j) (hh : ∀ j, 0 ≤ h j) {S q : Rat}
    (hS : (sum fun j => f j * h j) = S) (hS0 : 0 < S) (h0 : 0 ≤ q) (h1 : q ≤ 1) :
    Controls (star f h) (hubOnly q) ↔ 1 - 1 / S < q := by
  have hp : Allocation (hubOnly (n := n) q) := by
    intro i
    refine Fin.cases ⟨h0, h1⟩ (fun j => ?_) i
    exact ⟨Rat.le_refl, by show (0 : Rat) ≤ 1; decide⟩
  rw [star_controls_iff hf hh hp]
  have e : (sum fun j : Fin n => (1 - hubOnly (n := n) q j.succ) * (f j * h j)) = S := by
    rw [← hS]; exact sum_congr fun j => by show (1 - 0) * _ = _; grind
  rw [e]
  show (1 - q) * S < 1 ↔ _
  rw [← lt_div_iff hS0]
  constructor <;> intro h <;> grind

theorem dose_hubOnly (c : Vec (n + 1)) (q : Rat) : dose c (hubOnly q) = c 0 * q := by
  show c 0 * q + sum (fun j : Fin n => c j.succ * 0) = _
  rw [sum_congr fun j => Rat.mul_zero _, sum_zero]; grind

/-- Exact minimum dose on a star. If a dose on any leaf removes at most `1/y` of transmission and the
hub is cheap enough, no successful allocation costs `c 0 * (1 - 1/S)` or less. The bound is approached
by coverage of the hub alone. -/
theorem star_minimum_dose {f h : Vec n} (hf : ∀ j, 0 ≤ f j) (hh : ∀ j, 0 ≤ h j) {c : Vec (n + 1)}
    {S y : Rat} (hS : (sum fun j => f j * h j) = S) (hS1 : 1 ≤ S) (hc0 : 0 < c 0)
    (hy : ∀ j : Fin n, y * (f j * h j) ≤ c j.succ) (hhub : c 0 ≤ y * S)
    {p : Vec (n + 1)} (hp : Allocation p) (hc : Controls (star f h) p) :
    c 0 * (1 - 1 / S) < dose c p := by
  have h1 := (star_controls_iff hf hh hp).1 hc
  let s : Rat := sum fun j => (1 - p j.succ) * (f j * h j)
  have hS0 : 0 < S := by grind
  have hy0 : 0 < y := by
    apply Rat.not_le.1; intro h'
    have := mul_le_right h' (Rat.le_of_lt hS0); grind
  have h2 : y * (S - s) ≤ sum fun j => c j.succ * p j.succ := by
    show y * (S - sum _) ≤ _
    rw [← hS, ← sum_sub, ← mul_sum]
    refine sum_le fun j => ?_
    have := mul_le_right (hy j) (hp j.succ).1
    grind
  have h3 : dose c p = c 0 * p 0 + sum fun j => c j.succ * p j.succ := rfl
  rw [h3]
  have e : 1 / S * S = 1 := div_mul_self hS0
  have hs : (1 - p 0) * s < 1 := h1
  by_cases h4 : s < 1
  · have h5 := Rat.mul_nonneg (Rat.le_of_lt hc0) (hp 0).1
    have h6 := Rat.mul_lt_mul_of_pos_left h4 hy0
    -- c0 (1 - 1/S) ≤ y (S - 1)
    have h7 : c 0 * (1 - 1 / S) ≤ y * S * (1 - 1 / S) :=
      mul_le_right hhub (by have := (div_le_iff (a := 1) (c := 1) hS0).2 (by grind); grind)
    have h8 : y * S * (1 - 1 / S) = y * S - y := by grind
    have h9 : y * (S - s) = y * S - y * s := by grind
    rw [h8] at h7
    rw [h9] at h2
    grind
  · have hs1 : 1 ≤ s := Rat.not_lt.1 h4
    have hs0 : 0 < s := by grind
    have e' : 1 / s * s = 1 := div_mul_self hs0
    have h5 : 1 - 1 / s < p 0 := by
      have := (lt_div_iff (a := 1) (c := 1 - p 0) hs0).2 hs; grind
    have h6 := Rat.mul_lt_mul_of_pos_left h5 hc0
    have h7 : s ≤ S := by
      show sum _ ≤ _
      rw [← hS]
      refine sum_le fun j => ?_
      have := Rat.mul_nonneg (hp j.succ).1 (Rat.mul_nonneg (hf j) (hh j))
      grind
    -- c0 (1/s - 1/S) ≤ y (S - s)
    have h8 : c 0 * (1 / s - 1 / S) ≤ y * (S - s) := by
      have e2 : 1 / s - 1 / S = (S - s) * (1 / s * (1 / S)) := by grind
      have q1 : 1 / s ≤ 1 := (div_le_iff hs0).2 (by grind)
      have q2 : 0 ≤ 1 / S := div_nonneg (by decide) hS0
      have q3 : c 0 * (1 / S) ≤ y := by
        have := mul_le_right hhub q2; grind
      have q4 : c 0 * (1 / s * (1 / S)) ≤ y := by
        have := mul_le_right q1 (Rat.mul_nonneg (Rat.le_of_lt hc0) q2); grind
      have := mul_le_left q4 (show 0 ≤ S - s by grind)
      rw [e2]; grind
    grind

/-- Uniform coverage of a star with growth factor `r` works exactly above `1 - 1/r`. -/
theorem star_uniform_iff {f h : Vec n} (hf : ∀ j, 0 ≤ f j) (hh : ∀ j, 0 ≤ h j) {r p : Rat}
    (hS : (sum fun j => f j * h j) = r * r) (hr : 0 < r) (h0 : 0 ≤ p) (h1 : p ≤ 1) :
    Controls (star f h) (fun _ => p) ↔ 1 - 1 / r < p := by
  rw [star_controls_iff hf hh fun _ => ⟨h0, h1⟩, mul_sum, hS]
  have e : 1 / r * r = 1 := div_mul_self hr
  have hx : 0 ≤ (1 - p) * r := Rat.mul_nonneg (by grind) (Rat.le_of_lt hr)
  constructor
  · intro h
    have h2 : (1 - p) * r < 1 := lt_of_sq_lt (by decide) (by grind)
    have := (lt_div_iff (a := 1) (c := 1 - p) hr).2 h2
    grind
  · intro h
    have h2 : (1 - p) * r < 1 := by
      have := Rat.mul_lt_mul_of_pos_right (show 1 - p < 1 / r by grind) hr; grind
    have h3 := mul_le_right (Rat.le_of_lt h2) hx
    grind

/-- The hub strategy needs strictly fewer doses than uniform coverage exactly when the hub is smaller
than `r` times all leaves together. -/
theorem star_hub_cheaper_iff {c : Vec (n + 1)} {r : Rat} (hr : 1 < r) :
    c 0 * (1 - 1 / (r * r)) < sum c * (1 - 1 / r) ↔ c 0 < r * sum fun j => c j.succ := by
  have hr0 : 0 < r := by grind
  have e : 1 / r * r = 1 := div_mul_self hr0
  have e2 : 1 / (r * r) = 1 / r * (1 / r) := by grind
  have hq : 0 < 1 - 1 / r := by
    have := (div_lt_iff (a := 1) (c := 1) hr0).2 (by grind); grind
  have hsum : sum c = c 0 + sum fun j => c j.succ := rfl
  generalize (sum fun j => c j.succ) = L at *
  rw [hsum, e2]
  have key : (c 0 + L) * (1 - 1 / r) - c 0 * (1 - 1 / r * (1 / r))
      = (1 - 1 / r) * (1 / r) * (r * L - c 0) := by grind
  have hpos : 0 < (1 - 1 / r) * (1 / r) := Rat.mul_pos hq (div_pos (by decide) hr0)
  constructor
  · intro h
    apply Rat.not_le.1; intro h'
    have := mul_le_left (show r * L - c 0 ≤ 0 by grind) (Rat.le_of_lt hpos)
    grind
  · intro h
    have := Rat.mul_pos hpos (show 0 < r * L - c 0 by grind)
    grind

end Star

end BioThreshold
