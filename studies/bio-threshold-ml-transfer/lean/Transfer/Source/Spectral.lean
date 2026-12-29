import Transfer.Source.Basic
/-
Next-generation matrices. `K i j` is the expected number of infections in group `i` caused by one
case in group `j`. Every statement about the reproduction number is made with rational witness
vectors, so no eigenvalue has to be rational.
-/
namespace BioThreshold

abbrev Vec (n : Nat) := Fin n → Rat
abbrev Mat (n : Nat) := Fin n → Fin n → Rat

section Defs
variable {n : Nat}

/-- One generation of infections. -/
def mulVec (K : Mat n) (x : Vec n) : Vec n := fun i => sum fun j => K i j * x j
/-- Weighted infections caused by one case in group `j`. -/
def vecMul (v : Vec n) (K : Mat n) : Vec n := fun j => sum fun i => v i * K i j
def dot (v x : Vec n) : Rat := sum fun i => v i * x i
/-- The state after `t` generations. -/
def iter (K : Mat n) (x : Vec n) : Nat → Vec n
  | 0 => x
  | t + 1 => mulVec K (iter K x t)
def scale (c : Rat) (K : Mat n) : Mat n := fun i j => c * K i j

def Nonneg (K : Mat n) : Prop := ∀ i j, 0 ≤ K i j

/-- A strictly positive weighting whose total falls in every generation. -/
def Subcritical (K : Mat n) : Prop := ∃ v : Vec n, (∀ i, 0 < v i) ∧ ∀ j, vecMul v K j < v j

/-- A nonzero infection profile that at least reproduces itself. -/
def SelfSustaining (K : Mat n) : Prop :=
  ∃ w : Vec n, (∀ i, 0 ≤ w i) ∧ (∃ i, 0 < w i) ∧ ∀ i, w i ≤ mulVec K w i

end Defs

section Linear
variable {n : Nat}

theorem dot_mulVec (v : Vec n) (K : Mat n) (x : Vec n) : dot v (mulVec K x) = dot (vecMul v K) x := by
  have h1 : dot v (mulVec K x) = sum fun i => sum fun j => v i * K i j * x j :=
    sum_congr fun i => by
      show v i * sum _ = _
      rw [← mul_sum]; exact sum_congr fun j => by grind
  have h2 : dot (vecMul v K) x = sum fun j => sum fun i => v i * K i j * x j :=
    sum_congr fun j => by
      show sum _ * x j = _
      rw [← sum_mul]
  rw [h1, h2, sum_comm]

theorem mulVec_nonneg {K : Mat n} (hK : Nonneg K) {x : Vec n} (hx : ∀ i, 0 ≤ x i) (i : Fin n) :
    0 ≤ mulVec K x i := sum_nonneg fun j => Rat.mul_nonneg (hK i j) (hx j)

theorem mulVec_mono {K : Mat n} (hK : Nonneg K) {x y : Vec n} (h : ∀ i, x i ≤ y i) (i : Fin n) :
    mulVec K x i ≤ mulVec K y i := sum_le fun j => mul_le_left (h j) (hK i j)

theorem mulVec_smul (K : Mat n) (c : Rat) (x : Vec n) (i : Fin n) :
    mulVec K (fun j => c * x j) i = c * mulVec K x i := by
  show sum _ = c * sum _
  rw [← mul_sum]; exact sum_congr fun j => by grind

theorem mulVec_scale (c : Rat) (K : Mat n) (x : Vec n) (i : Fin n) :
    mulVec (scale c K) x i = c * mulVec K x i := by
  show sum _ = c * sum _
  rw [← mul_sum]; exact sum_congr fun j => by simp only [scale]; grind

theorem vecMul_scale (c : Rat) (K : Mat n) (v : Vec n) (j : Fin n) :
    vecMul v (scale c K) j = c * vecMul v K j := by
  show sum _ = c * sum _
  rw [← mul_sum]; exact sum_congr fun i => by simp only [scale]; grind

theorem iter_nonneg {K : Mat n} (hK : Nonneg K) {x : Vec n} (hx : ∀ i, 0 ≤ x i) (t : Nat) :
    ∀ i, 0 ≤ iter K x t i := by
  induction t with
  | zero => exact hx
  | succ t ih => exact mulVec_nonneg hK ih

theorem dot_le_dot {u v x : Vec n} (h : ∀ i, u i ≤ v i) (hx : ∀ i, 0 ≤ x i) : dot u x ≤ dot v x :=
  sum_le fun i => mul_le_right (h i) (hx i)

theorem dot_smul (c : Rat) (v x : Vec n) : dot (fun i => c * v i) x = c * dot v x := by
  show sum _ = c * sum _
  rw [← mul_sum]; exact sum_congr fun i => by grind

theorem dot_nonneg {v x : Vec n} (hv : ∀ i, 0 ≤ v i) (hx : ∀ i, 0 ≤ x i) : 0 ≤ dot v x :=
  sum_nonneg fun i => Rat.mul_nonneg (hv i) (hx i)

theorem dot_pos {v x : Vec n} (hv : ∀ i, 0 < v i) (hx : ∀ i, 0 ≤ x i) (h : ∃ i, 0 < x i) :
    0 < dot v x := by
  obtain ⟨i, hi⟩ := h
  exact sum_pos (fun j => Rat.mul_nonneg (Rat.le_of_lt (hv j)) (hx j)) i (Rat.mul_pos (hv i) hi)

theorem nonneg_scale {K : Mat n} (hK : Nonneg K) {c : Rat} (hc : 0 ≤ c) : Nonneg (scale c K) :=
  fun i j => Rat.mul_nonneg hc (hK i j)

end Linear

/-! ### The two certificates -/

section Certificates
variable {n : Nat} {K : Mat n}

/-- Extinction certificate: the weighted size falls by the factor `g` in every generation. -/
theorem extinction (hK : Nonneg K) {v : Vec n} {g : Rat} (hg : 0 ≤ g)
    (h : ∀ j, vecMul v K j ≤ g * v j) {x : Vec n} (hx : ∀ i, 0 ≤ x i) (t : Nat) :
    dot v (iter K x t) ≤ g ^ t * dot v x := by
  induction t with
  | zero => rw [Rat.pow_zero]; show dot v x ≤ _; grind
  | succ t ih =>
    show dot v (mulVec K _) ≤ _
    rw [dot_mulVec, Rat.pow_succ]
    have h1 := dot_le_dot h (iter_nonneg hK hx t)
    rw [dot_smul] at h1
    have h2 := mul_le_left ih hg
    grind

/-- Outbreak certificate: the profile `w` grows by the factor `l` in every generation. -/
theorem outbreak (hK : Nonneg K) {w : Vec n} {l : Rat} (hl : 0 ≤ l)
    (h : ∀ i, l * w i ≤ mulVec K w i) (t : Nat) : ∀ i, l ^ t * w i ≤ iter K w t i := by
  induction t with
  | zero => intro i; rw [Rat.pow_zero]; show _ ≤ w i; grind
  | succ t ih =>
    intro i
    have h1 := mulVec_mono hK ih i
    rw [mulVec_smul] at h1
    have h2 := mul_le_left (h i) (Rat.pow_nonneg (n := t) hl)
    rw [Rat.pow_succ]
    show _ ≤ mulVec K (iter K w t) i
    grind

/-- Growth without bound in every group that the profile reaches. -/
theorem outbreak_diverges (hK : Nonneg K) {w : Vec n} {l : Rat} (hl : 1 < l)
    (h : ∀ i, l * w i ≤ mulVec K w i) {i : Fin n} (hi : 0 < w i) :
    Diverges fun t => iter K w t i := by
  intro b
  obtain ⟨T, hT⟩ := diverges_pow hl (b / w i)
  refine ⟨T, fun t ht => ?_⟩
  have h1 := (div_lt_iff hi).1 (hT t ht)
  exact lt_of_lt_of_le h1 (outbreak hK (by grind) h t i)

/-- A strict witness always has a rate below one. -/
theorem Subcritical.rate (h : Subcritical K) :
    ∃ v : Vec n, ∃ g : Rat, (∀ i, 0 < v i) ∧ 0 ≤ g ∧ g < 1 ∧ ∀ j, vecMul v K j ≤ g * v j := by
  obtain ⟨v, hv, h⟩ := h
  obtain ⟨e, he, h1⟩ := exists_common_pos (f := fun j => (v j - vecMul v K j) / v j)
    fun j => div_pos (by have := h j; grind) (hv j)
  refine ⟨v, 1 - min e 1, hv, by grind, by grind, fun j => ?_⟩
  have h2 := (le_div_iff (hv j)).1 (h1 j)
  have h3 := mul_le_right (show min e 1 ≤ e by grind) (Rat.le_of_lt (hv j))
  grind

/-- In the subcritical case every group is cleared from every start. -/
theorem Subcritical.vanishes (hK : Nonneg K) (h : Subcritical K) {x : Vec n} (hx : ∀ i, 0 ≤ x i)
    (i : Fin n) : Vanishes fun t => iter K x t i := by
  obtain ⟨v, g, hv, hg0, hg1, h⟩ := h.rate
  have hd := dot_nonneg (fun j => Rat.le_of_lt (hv j)) hx
  refine Vanishes.of_le (fun t => ?_)
    ((vanishes_pow hg0 hg1).const_mul (div_nonneg hd (hv i)))
  have h1 := extinction hK hg0 h hx t
  have h2 : v i * iter K x t i ≤ dot v (iter K x t) :=
    le_sum (f := fun j => v j * iter K x t j)
      (fun j => Rat.mul_nonneg (Rat.le_of_lt (hv j)) (iter_nonneg hK hx t j)) i
  have h3 : iter K x t i ≤ (g ^ t * dot v x) / v i := by rw [le_div_iff (hv i)]; grind
  grind

/-- A profile that reproduces itself never goes extinct. -/
theorem SelfSustaining.persists (hK : Nonneg K) (h : SelfSustaining K) :
    ∃ x : Vec n, (∀ i, 0 ≤ x i) ∧ ∃ i, 0 < x i ∧ ∀ t, x i ≤ iter K x t i := by
  obtain ⟨w, h0, ⟨i, hi⟩, h⟩ := h
  refine ⟨w, h0, i, hi, fun t => ?_⟩
  have h1 := outbreak hK (l := 1) (by decide) (fun i => by rw [Rat.one_mul]; exact h i) t i
  have h2 : (1 : Rat) ^ t = 1 :=
    Rat.le_antisymm (pow_le_one (by decide) Rat.le_refl t) (one_le_pow Rat.le_refl t)
  rw [h2, Rat.one_mul] at h1; exact h1

theorem not_both (hK : Nonneg K) (h1 : Subcritical K) (h2 : SelfSustaining K) : False := by
  obtain ⟨x, hx, i, hi, hp⟩ := h2.persists hK
  exact not_vanishes_of_floor hi hp (h1.vanishes hK hx i)

end Certificates

/-! ### Completeness of the certificates -/

/-- Exactly one of the two witnesses exists, and it is rational. The proof removes one group at a
time and passes its infections on to the others. -/
theorem dichotomy : {n : Nat} → (K : Mat n) → Nonneg K → Subcritical K ∨ SelfSustaining K
  | 0, _, _ => Or.inl ⟨fun _ => 1, fun i => i.elim0, fun j => j.elim0⟩
  | n + 1, K, hK => by
    by_cases ha : 1 ≤ K 0 0
    · refine Or.inr ⟨Fin.cases 1 fun _ => 0, ?_, ⟨0, by simp; decide⟩, ?_⟩
      · intro i; refine Fin.cases ?_ (fun j => ?_) i
        · simp; decide
        · simp
      · intro i
        have e : mulVec K (Fin.cases 1 fun _ => 0) i = K i 0 := by
          show K i 0 * 1 + sum (fun j : Fin n => K i j.succ * 0) = _
          rw [sum_congr fun j => Rat.mul_zero _, sum_zero]; grind
        rw [e]
        refine Fin.cases ?_ (fun j => ?_) i
        · simpa using ha
        · simpa using hK j.succ 0
    · have ha' : 0 < 1 - K 0 0 := by grind
      let K' : Mat n := fun i j => K i.succ j.succ + K i.succ 0 * (K 0 j.succ / (1 - K 0 0))
      have hK' : Nonneg K' := fun i j => by
        have := Rat.mul_nonneg (hK i.succ 0) (div_nonneg (hK 0 j.succ) ha')
        have := hK i.succ j.succ
        show 0 ≤ _ + _; grind
      rcases dichotomy K' hK' with ⟨v, hv, h⟩ | ⟨w, hw, ⟨i, hi⟩, h⟩
      · left
        obtain ⟨e, he, h1⟩ := exists_common_pos (f := fun j => (v j - vecMul v K' j) / (K 0 j.succ + 1))
          fun j => div_pos (by have := h j; grind) (by have := hK 0 j.succ; grind)
        let c : Rat := sum fun i => v i * K i.succ 0
        have hc : 0 ≤ c := sum_nonneg fun i => Rat.mul_nonneg (Rat.le_of_lt (hv i)) (hK i.succ 0)
        have hv0 : 0 < c / (1 - K 0 0) + e := by have := div_nonneg hc ha'; grind
        refine ⟨Fin.cases (c / (1 - K 0 0) + e) v, ?_, ?_⟩
        · intro i; refine Fin.cases ?_ (fun j => ?_) i
          · exact hv0
          · exact hv j
        · intro j
          refine Fin.cases ?_ (fun j => ?_) j
          · show (c / (1 - K 0 0) + e) * K 0 0 + c < c / (1 - K 0 0) + e
            have h2 := div_mul_self (a := c) ha'
            have h3 := Rat.mul_pos he ha'
            grind
          · show (c / (1 - K 0 0) + e) * K 0 j.succ + sum (fun i => v i * K i.succ j.succ) < v j
            have e1 : vecMul v K' j
                = sum (fun i => v i * K i.succ j.succ) + c * (K 0 j.succ / (1 - K 0 0)) := by
              show sum _ = _
              rw [← sum_mul, ← sum_add]
              exact sum_congr fun i => by show v i * (_ + _) = _; grind
            have h2 := (le_div_iff (show 0 < K 0 j.succ + 1 by have := hK 0 j.succ; grind)).1 (h1 j)
            rw [e1] at h2
            have e2 : c / (1 - K 0 0) * K 0 j.succ = c * (K 0 j.succ / (1 - K 0 0)) := by grind
            grind
      · right
        let c : Rat := sum fun j => (K 0 j.succ / (1 - K 0 0)) * w j
        have hc : 0 ≤ c := sum_nonneg fun j => Rat.mul_nonneg (div_nonneg (hK 0 j.succ) ha') (hw j)
        refine ⟨Fin.cases c w, ?_, ⟨i.succ, by simpa using hi⟩, ?_⟩
        · intro i; refine Fin.cases ?_ (fun j => ?_) i
          · exact hc
          · exact hw j
        · intro i
          refine Fin.cases ?_ (fun i => ?_) i
          · show c ≤ K 0 0 * c + sum fun j => K 0 j.succ * w j
            have e1 : sum (fun j => K 0 j.succ * w j) = (1 - K 0 0) * c := by
              show _ = (1 - K 0 0) * sum _
              rw [← mul_sum]
              exact sum_congr fun j => by have := div_mul_self (a := K 0 j.succ) ha'; grind
            rw [e1]; grind
          · show w i ≤ K i.succ 0 * c + sum fun j => K i.succ j.succ * w j
            have e1 : mulVec K' w i = K i.succ 0 * c + sum fun j => K i.succ j.succ * w j := by
              show sum _ = K i.succ 0 * sum _ + _
              rw [← mul_sum, ← sum_add]
              exact sum_congr fun j => by show (_ + _) * w j = _; grind
            rw [← e1]; exact h i

section Exact
variable {n : Nat} {K : Mat n}

theorem not_subcritical_iff (hK : Nonneg K) : ¬ Subcritical K ↔ SelfSustaining K :=
  ⟨(dichotomy K hK).resolve_left, fun h h' => not_both hK h' h⟩

/-- Subcritical means extinction of every infection vector, no more and no less. -/
theorem subcritical_iff_extinct (hK : Nonneg K) :
    Subcritical K ↔ ∀ x : Vec n, (∀ i, 0 ≤ x i) → ∀ i, Vanishes fun t => iter K x t i := by
  refine ⟨fun h x hx i => h.vanishes hK hx i, fun h => ?_⟩
  rcases dichotomy K hK with h1 | h1
  · exact h1
  · obtain ⟨x, hx, i, hi, hp⟩ := h1.persists hK
    exact absurd (h x hx i) (not_vanishes_of_floor hi hp)

/-- Removing transmission keeps a subcritical network subcritical. -/
theorem Subcritical.mono {K' : Mat n} (h : Subcritical K) (hle : ∀ i j, K' i j ≤ K i j) :
    Subcritical K' := by
  obtain ⟨v, hv, h⟩ := h
  exact ⟨v, hv, fun j => lt_of_le_of_lt
    (sum_le fun i => mul_le_left (hle i j) (Rat.le_of_lt (hv i))) (h j)⟩

/-- A lower witness never exceeds an upper witness. -/
theorem collatz_wielandt {v w : Vec n} {l m : Rat} (hv : ∀ i, 0 < v i)
    (hw : ∀ i, 0 ≤ w i) (hw0 : ∃ i, 0 < w i) (h1 : ∀ j, vecMul v K j ≤ m * v j)
    (h2 : ∀ i, l * w i ≤ mulVec K w i) : l ≤ m := by
  have hd := dot_pos hv hw hw0
  have e1 : dot v (mulVec K w) ≤ m * dot v w := by
    rw [dot_mulVec, ← dot_smul]; exact dot_le_dot h1 hw
  have e2 : l * dot v w ≤ dot v (mulVec K w) := by
    show l * sum _ ≤ sum _
    rw [← mul_sum]
    exact sum_le fun i => by
      have := mul_le_left (h2 i) (Rat.le_of_lt (hv i))
      grind
  exact Rat.le_of_mul_le_mul_right (Rat.le_trans e2 e1) hd

/-- With an exact left eigenvector the scaled network is subcritical exactly below `1/R`. -/
theorem scale_subcritical_iff (hK : Nonneg K) (hn : 0 < n) {v : Vec n} {R c : Rat}
    (hv : ∀ i, 0 < v i) (h : ∀ j, vecMul v K j = R * v j) (hc : 0 ≤ c) :
    Subcritical (scale c K) ↔ c * R < 1 := by
  constructor
  · intro hs
    apply Rat.not_le.1
    intro h1
    let i0 : Fin n := ⟨0, hn⟩
    -- the weighted size of the profile `v` never falls
    have hK' := nonneg_scale hK hc
    have hv' : ∀ i, 0 ≤ v i := fun i => Rat.le_of_lt (hv i)
    obtain ⟨u, g, hu, hg0, hg1, h5⟩ := hs.rate
    have hgrow : ∀ t, dot v v ≤ dot v (iter (scale c K) v t) := by
      intro t
      induction t with
      | zero => exact Rat.le_refl
      | succ t ih =>
        refine Rat.le_trans ih ?_
        show _ ≤ dot v (mulVec _ _)
        rw [dot_mulVec]
        refine dot_le_dot (fun j => ?_) (iter_nonneg hK' hv' t)
        rw [vecMul_scale, h j]
        have := mul_le_right h1 (hv' j)
        grind
    -- bound the weight `v` by a multiple of `u`
    obtain ⟨e, he, h6⟩ := exists_common_pos (f := fun i => u i / v i)
      fun i => div_pos (hu i) (hv i)
    have h7 : ∀ t, dot v (iter (scale c K) v t) ≤ (dot u v / e) * g ^ t := by
      intro t
      have h8 := extinction hK' hg0 h5 hv' t
      have h9 : e * dot v (iter (scale c K) v t) ≤ dot u (iter (scale c K) v t) := by
        rw [← dot_smul]
        exact dot_le_dot (fun i => (le_div_iff (hv i)).1 (h6 i)) (iter_nonneg hK' hv' t)
      have : dot v (iter (scale c K) v t) ≤ g ^ t * dot u v / e := by
        rw [le_div_iff he]; grind
      grind
    exact not_vanishes_of_floor (dot_pos hv hv' ⟨i0, hv i0⟩) hgrow
      (Vanishes.of_le h7 ((vanishes_pow hg0 hg1).const_mul
        (div_nonneg (dot_nonneg (fun i => Rat.le_of_lt (hu i)) hv') he)))
  · intro h1
    refine ⟨v, hv, fun j => ?_⟩
    rw [vecMul_scale, h j]
    have := Rat.mul_lt_mul_of_pos_right h1 (hv j)
    grind

/-- Sharp uniform threshold: immunizing the fraction `p` of every group stops transmission exactly
when `p > 1 - 1/R`. -/
theorem uniform_threshold (hK : Nonneg K) (hn : 0 < n) {v : Vec n} {R p : Rat} (hR : 0 < R)
    (hv : ∀ i, 0 < v i) (h : ∀ j, vecMul v K j = R * v j) (hp : p ≤ 1) :
    Subcritical (scale (1 - p) K) ↔ 1 - 1 / R < p := by
  rw [scale_subcritical_iff hK hn hv h (by grind)]
  have e : 1 / R * R = 1 := div_mul_self hR
  constructor
  · intro h1
    have := Rat.lt_of_mul_lt_mul_right (a := 1 - p) (b := 1 / R) (c := R) (by grind) (Rat.le_of_lt hR)
    grind
  · intro h1
    have := Rat.mul_lt_mul_of_pos_right (show 1 - p < 1 / R by grind) hR
    grind

/-- Without exact eigenvectors, a pair of witnesses still brackets the threshold. -/
theorem uniform_threshold_bracket (hK : Nonneg K) {v w : Vec n} {l m p : Rat} (hl : 0 < l) (hm : 0 < m)
    (hv : ∀ i, 0 < v i) (h1 : ∀ j, vecMul v K j ≤ m * v j) (hw : ∀ i, 0 ≤ w i)
    (hw0 : ∃ i, 0 < w i) (h2 : ∀ i, l * w i ≤ mulVec K w i) (hp : p ≤ 1) :
    (1 - 1 / m < p → Subcritical (scale (1 - p) K)) ∧
    (p ≤ 1 - 1 / l → ¬ Subcritical (scale (1 - p) K)) := by
  have hK' := nonneg_scale hK (show 0 ≤ 1 - p by grind)
  constructor
  · intro h
    refine ⟨v, hv, fun j => ?_⟩
    rw [vecMul_scale]
    have e : 1 / m * m = 1 := div_mul_self hm
    have h3 := Rat.mul_lt_mul_of_pos_right (show 1 - p < 1 / m by grind) hm
    have h4 := mul_le_left (h1 j) (show 0 ≤ 1 - p by grind)
    have h5 := Rat.mul_lt_mul_of_pos_right h3 (hv j)
    grind
  · intro h
    rw [not_subcritical_iff hK']
    refine ⟨w, hw, hw0, fun i => ?_⟩
    rw [mulVec_scale]
    have e : 1 / l * l = 1 := div_mul_self hl
    have h3 := mul_le_right (show 1 / l ≤ 1 - p by grind) (Rat.le_of_lt hl)
    have h4 := mul_le_left (h2 i) (show 0 ≤ 1 - p by grind)
    have h5 := mul_le_right h3 (hw i)
    grind

end Exact

end BioThreshold
