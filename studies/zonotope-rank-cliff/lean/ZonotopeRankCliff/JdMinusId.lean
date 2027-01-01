import ZonotopeRankCliff.Planar
/-
Part 5.2: the matrix `J - I` separates the three classes on octagonal queries.

Correction to the study specification. The specification claims that every per-coordinate code of
rank `r ≥ 2` has distortion at least `d - r + 1`. That is false (`coord_claim_refuted`). The exact
per-coordinate constant is `d - r` (`jd_coord_lower`, `jd_coord_sharp`). The claimed values are
correct and sharp for shared subsets (`jd_sub_lower_one`, `jd_sub_lower`, `jd_sub_sharp`).
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

/-- The query `e_i + e_j`. -/
def addQuery (i j l : Nat) : K := unit i l + unit j l

/-- Octagonal queries: `e_i`, `e_i + e_j` and `e_i - e_j` with `i ≠ j` (negatives follow by symmetry). -/
def Octagonal (d : Nat) (u : Nat → K) : Prop :=
  ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ (u = unit i ∨ u = addQuery i j ∨ u = diffQuery i j)

/-- Boolean to field. -/
def b2 (b : Bool) : K := if b = true then 1 else 0

theorem S_b2 (d : Nat) (s : Nat → Bool) : S d (fun c => (b2 (s c) : K)) = CSemi.nat (cnt d s) := by
  have h := S_cnt d s (1 : K)
  unfold b2; rw [h]
  generalize (CSemi.nat (cnt d s) : K) = x
  exact ring_eq [x]

theorem S_unit {d i : Nat} (hi : i < d) : S d (fun c => (unit i c : K)) = 1 := S_single hi 1

theorem S_ones (d : Nat) (a : K) : S d (fun _ => a) = CSemi.nat d * a := S_const d a

theorem jd_eq (i c : Nat) : (JdMinusId i c : K) = 1 - unit i c := by
  unfold JdMinusId unit
  rcases Decidable.em (i = c) with q | q
  · rw [ite_eq_left q, ite_eq_left q.symm]; exact ring_eq []
  · rw [ite_eq_right q, ite_eq_right (fun h => q h.symm)]; exact ring_eq []

theorem jd_diag (i : Nat) : (JdMinusId i i : K) = 0 := ite_eq_left rfl
theorem jd_off {i c : Nat} (h : i ≠ c) : (JdMinusId i c : K) = 1 := ite_eq_right h

theorem ab_jd (i c : Nat) : ab (JdMinusId (K := K) i c) = JdMinusId i c := by
  unfold JdMinusId; split
  · exact ab_zero
  · exact ab_one

theorem jd_row {d i : Nat} (hi : i < d) :
    S d (fun c => ab (JdMinusId (K := K) i c)) = CSemi.nat d - 1 := by
  rw [S_congr (fun c _ => (ab_jd i c).trans (jd_eq i c)), S_sub, S_unit hi, S_ones]
  generalize (CSemi.nat d : K) = x
  exact ring_eq [x]

theorem ab_diffQuery {i j : Nat} (h : i ≠ j) (l : Nat) :
    ab (diffQuery (K := K) i j l) = unit i l + unit j l := by
  unfold diffQuery unit
  rcases Decidable.em (l = i) with q | q
  · rw [ite_eq_left q, ite_eq_right (fun e => h (q.symm.trans e))]
    have e : (1 : K) - 0 = 1 := ring_eq []
    rw [e, ab_one]; exact ring_eq []
  · rw [ite_eq_right q]
    split
    · have e : (0 : K) - 1 = -1 := ring_eq []
      rw [e, ab_neg, ab_one]; exact ring_eq []
    · have e : (0 : K) - 0 = 0 := ring_eq []
      rw [e, ab_zero]; exact ring_eq []

theorem ab_addQuery (i j l : Nat) : ab (addQuery (K := K) i j l) = unit i l + unit j l :=
  ab_nn' (nn_add (by unfold unit; split; exact one_nn; exact le_rfl') (by unfold unit; split; exact one_nn; exact le_rfl'))

theorem S_units {d i j : Nat} (hi : i < d) (hj : j < d) (f : Nat → K) :
    S d (fun l => f l * (unit i l + unit j l)) = f i + f j := by
  have e1 : S d (fun l => f l * unit i l) = f i := S_pick_r hi f
  have e2 : S d (fun l => f l * unit j l) = f j := S_pick_r hj f
  rw [← e1, ← e2, ← S_add]
  exact S_congr (fun l _ => CSemi.mul_add _ _ _)

theorem box_diff {d i j : Nat} (hi : i < d) (hj : j < d) (h : i ≠ j) (ρ : Nat → K) :
    box d ρ (diffQuery i j) = ρ i + ρ j := by
  rw [← S_units hi hj ρ]; exact S_congr (fun l _ => by rw [ab_diffQuery h])

theorem box_add {d i j : Nat} (hi : i < d) (hj : j < d) (ρ : Nat → K) :
    box d ρ (addQuery i j) = ρ i + ρ j := by
  rw [← S_units hi hj ρ]; exact S_congr (fun l _ => by rw [ab_addQuery])

theorem dot_addQ {d i j : Nat} (hi : i < d) (hj : j < d) (M : Nat → Nat → K) (c : Nat) :
    dot d (addQuery i j) M c = M i c + M j c := by
  rw [← dot_unit hi M c, ← dot_unit hj M c, ← dot_add]; rfl

/-- True widths of the octagonal queries. -/
theorem jd_sup_diff {d i j : Nat} (hi : i < d) (hj : j < d) (h : i ≠ j) :
    sup d d (JdMinusId (K := K)) (diffQuery i j) = 2 := by
  have e : sup d d (JdMinusId (K := K)) (diffQuery i j) = S d (fun c => unit j c + unit i c) :=
    S_congr (fun c _ => by
      rw [dot_diff hi hj, ← ab_diffQuery (fun e => h e.symm), jd_eq, jd_eq]
      exact congrArg ab (by unfold diffQuery; exact ring_eq [unit i c, unit j c]))
  rw [e, S_add, S_unit hi, S_unit hj]; exact ring_eq []

theorem jd_nn (i c : Nat) : (0 : K) ≤ JdMinusId i c := by
  unfold JdMinusId; split; exact le_rfl'; exact one_nn

theorem jd_sup_add {d i j : Nat} (hi : i < d) (hj : j < d) :
    sup d d (JdMinusId (K := K)) (addQuery i j) = 2 * CSemi.nat d - 2 := by
  have e : sup d d (JdMinusId (K := K)) (addQuery i j) = S d (fun c => ab (JdMinusId (K := K) i c)) +
      S d (fun c => ab (JdMinusId (K := K) j c)) := by
    rw [← S_add]
    exact S_congr (fun c _ => by
      rw [dot_addQ hi hj, ab_nn' (nn_add (jd_nn i c) (jd_nn j c)), ab_jd, ab_jd])
  rw [e, jd_row hi, jd_row hj]
  generalize (CSemi.nat d : K) = x
  exact ring_eq [x]

theorem nat_sub_eq {a b : Nat} (h : b ≤ a) : (CSemi.nat (a - b) : K) = CSemi.nat a - CSemi.nat b := by
  have e : (CSemi.nat a : K) = CSemi.nat (a - b) + CSemi.nat b := by
    rw [← nat_add]; congr 1; omega
  rw [e]
  generalize (CSemi.nat (a - b) : K) = x
  generalize (CSemi.nat b : K) = y
  exact ring_eq [x, y]

/-- Rank-1 generator `(d - 2) 𝟙` used on `J - I`. -/
def jdGen (d _i : Nat) : K := CSemi.nat (d - 2)

/-- Part 5.2, rank-1 re-encoding: `h = (d-2) 𝟙`, `ρ = 𝟙` encloses `J - I`. -/
theorem jd_rank1_encloses {d : Nat} (hd : 3 ≤ d) :
    Encloses d d 1 (JdMinusId (K := K)) (col (jdGen d)) (fun _ => 1) := by
  refine (encloses_iff_helly _ _ _ (fun _ _ => one_nn)).2 ⟨fun i hi => ?_, fun i j hi hj _ _ => ?_⟩
  · rw [jd_row hi]
    unfold jdGen
    rw [ab_nn' (nat_nn _), nat_sub_eq (by omega : 2 ≤ d)]
    generalize (CSemi.nat d : K) = x
    exact le_eq (ring_eq [x] : x - 1 = x - 2 + 1)
  · have hz : (0 : K) ≤ CSemi.nat (d - 2) := nat_nn _
    unfold jdGen
    rw [ab_nn' hz]
    generalize (CSemi.nat (d - 2) : K) = z at hz
    have e : S d (fun c => ab (z * JdMinusId i c - z * JdMinusId j c)) =
        z * S d (fun c => ab (JdMinusId i c - JdMinusId j c)) := by
      rw [← S_mul]
      refine S_congr (fun c _ => ?_)
      have e1 : z * JdMinusId i c - z * JdMinusId j c = z * (JdMinusId i c - JdMinusId j c) :=
        ring_eq [z, JdMinusId i c, JdMinusId j c]
      rw [e1, ab_mul, ab_nn' hz]
    rw [e]
    have h2 : S d (fun c => ab (JdMinusId (K := K) i c - JdMinusId j c)) ≤ 2 := by
      rcases Decidable.em (i = j) with q | q
      · rw [q, S_zero (fun c _ => by
          have e1 : (JdMinusId j c : K) - JdMinusId j c = 0 := ring_eq [JdMinusId j c]
          rw [e1, ab_zero])]
        exact le_of_lt' two_pos'
      · refine le_eq (Eq.trans ?_ (jd_sup_diff hi hj q))
        exact S_congr (fun c _ => by rw [dot_diff hi hj])
    exact le_tr (mul_le_l hz h2) (le_eq (ring_eq [z]))

/-- The rank-1 code is exact (`1×`) on every octagonal query. -/
theorem jd_rank1_exact {d : Nat} (hd : 3 ≤ d) (u : Nat → K) (hu : Octagonal d u) :
    code d 1 (col (jdGen d)) (fun _ => 1) u = sup d d JdMinusId u := by
  have hz : (0 : K) ≤ CSemi.nat (d - 2) := nat_nn _
  have hd2 : (CSemi.nat (d - 2) : K) = CSemi.nat d - 2 := nat_sub_eq (by omega : 2 ≤ d)
  have hs : ∀ v : Nat → K, S d (fun l => jdGen d l * v l) = CSemi.nat (d - 2) * S d v := fun v => S_mul _ _ _
  obtain ⟨i, j, hi, hj, hij, h | h | h⟩ := hu
  · rw [h, sup_unit hi, jd_row hi]
    unfold code
    rw [box_unit hi, sup_col, hs, S_unit hi, ab_mul, ab_nn' hz, ab_one, hd2]
    generalize (CSemi.nat d : K) = x
    exact ring_eq [x]
  · rw [h, jd_sup_add hi hj]
    unfold code
    have e : S d (addQuery (K := K) i j) = 1 + 1 := by
      have := S_add d (unit (K := K) i) (unit j)
      rw [S_unit hi, S_unit hj] at this; exact this
    rw [box_add hi hj, sup_col, hs, e, ab_nn' (nn_mul hz (nn_add one_nn one_nn)), hd2]
    generalize (CSemi.nat d : K) = x
    exact ring_eq [x]
  · rw [h, jd_sup_diff hi hj hij]
    unfold code
    have e : S d (diffQuery (K := K) i j) = 0 := by
      have := S_sub d (unit (K := K) i) (unit j)
      rw [S_unit hi, S_unit hj] at this
      exact this.trans (ring_eq [])
    rw [box_diff hi hj hij, sup_col, hs, e]
    have e2 : (CSemi.nat (d - 2) : K) * 0 = 0 := by
      generalize (CSemi.nat (d - 2) : K) = z
      exact ring_eq [z]
    rw [e2, ab_zero]; exact ring_eq []

/-! ### Column-by-column cost of a subset code on `e_i - e_j` -/

/-- Contribution of one column with entries `x, y` and keep flags `a, b`. -/
def colCost (a b : Bool) (x y : K) : K :=
  ab ((if a = true then x else 0) - (if b = true then y else 0)) +
    (if a = true then 0 else ab x) + (if b = true then 0 else ab y)

theorem code_diff {d i j : Nat} (hi : i < d) (hj : j < d) (h : i ≠ j) (s : Nat → Nat → Bool)
    (G : Nat → Nat → K) (m : Nat) : code d m (keep s G) (dropped m s G) (diffQuery i j) =
      S m (fun c => colCost (s i c) (s j c) (G i c) (G j c)) := by
  unfold code; rw [box_diff hi hj h]
  have e : S m (fun c => colCost (s i c) (s j c) (G i c) (G j c)) =
      S m (fun c => ab (keep s G i c - keep s G j c)) + dropped m s G i + dropped m s G j := by
    unfold dropped; rw [← S_add, ← S_add]; rfl
  rw [e]
  have e2 : sup d m (keep s G) (diffQuery i j) = S m (fun c => ab (keep s G i c - keep s G j c)) :=
    S_congr (fun c _ => by rw [dot_diff hi hj])
  rw [e2]; exact (CSemi.add_assoc _ _ _).symm

theorem ab01 : ab (0 - 1 : K) = 1 := by
  have e : (0 : K) - 1 = -1 := ring_eq []
  rw [e, ab_neg, ab_one]
theorem ab10 : ab (1 - 0 : K) = 1 := by
  have e : (1 : K) - 0 = 1 := ring_eq []
  rw [e, ab_one]
theorem ab00 : ab (0 - 0 : K) = 0 := by
  have e : (0 : K) - 0 = 0 := ring_eq []
  rw [e, ab_zero]
theorem ab11 : ab (1 - 1 : K) = 0 := by
  have e : (1 : K) - 1 = 0 := ring_eq []
  rw [e, ab_zero]

theorem cost_01 : ∀ a b, colCost a b (0 : K) 1 = 1
  | true, true => by show ab (0 - 1) + 0 + 0 = 1; rw [ab01]; exact ring_eq []
  | true, false => by show ab (0 - 0) + 0 + ab 1 = 1; rw [ab00, ab_one]; exact ring_eq []
  | false, true => by show ab (0 - 1) + ab 0 + 0 = 1; rw [ab01, ab_zero]; exact ring_eq []
  | false, false => by show ab (0 - 0) + ab 0 + ab 1 = 1; rw [ab00, ab_zero, ab_one]; exact ring_eq []
theorem cost_10 : ∀ a b, colCost a b (1 : K) 0 = 1
  | true, true => by show ab (1 - 0) + 0 + 0 = 1; rw [ab10]; exact ring_eq []
  | true, false => by show ab (1 - 0) + 0 + ab 0 = 1; rw [ab10, ab_zero]; exact ring_eq []
  | false, true => by show ab (0 - 0) + ab 1 + 0 = 1; rw [ab00, ab_one]; exact ring_eq []
  | false, false => by show ab (0 - 0) + ab 1 + ab 0 = 1; rw [ab00, ab_zero, ab_one]; exact ring_eq []
/-- Two unit entries cost `0` when both are kept and `2` otherwise. -/
theorem cost_11 : ∀ a b, colCost a b (1 : K) 1 = 2 - 2 * b2 (a && b)
  | true, true => by show ab (1 - 1) + 0 + 0 = 2 - 2 * 1; rw [ab11]; exact ring_eq []
  | true, false => by show ab (1 - 0) + 0 + ab 1 = 2 - 2 * 0; rw [ab10, ab_one]; exact ring_eq []
  | false, true => by show ab (0 - 1) + ab 1 + 0 = 2 - 2 * 0; rw [ab01, ab_one]; exact ring_eq []
  | false, false => by show ab (0 - 0) + ab 1 + ab 1 = 2 - 2 * 0; rw [ab00, ab_one]; exact ring_eq []

/-- Exact column cost on `J - I`. -/
theorem jd_cost {i j c : Nat} (h : i ≠ j) (a b : Bool) :
    colCost a b (JdMinusId i c) (JdMinusId j c) =
      if c = i then (1 : K) else if c = j then 1 else 2 - 2 * b2 (a && b) := by
  rcases Decidable.em (c = i) with q | q
  · rw [ite_eq_left q, q, jd_diag, jd_off (fun e => h e.symm)]; exact cost_01 a b
  · rw [ite_eq_right q, jd_off (fun e => q e.symm)]
    rcases Decidable.em (c = j) with q' | q'
    · rw [ite_eq_left q', q', jd_diag]; exact cost_10 a b
    · rw [ite_eq_right q', jd_off (fun e => q' e.symm)]; exact cost_11 a b

theorem unit_t {i c : Nat} (h : c = i) : (unit i c : K) = 1 := ite_eq_left h
theorem unit_f {i c : Nat} (h : c ≠ i) : (unit i c : K) = 0 := ite_eq_right h
theorem b2_t {b : Bool} (h : b = true) : (b2 b : K) = 1 := ite_eq_left h
theorem b2_f {b : Bool} (h : b = false) : (b2 b : K) = 0 := ite_eq_right (by rw [h]; decide)
theorem b2_nn (b : Bool) : (0 : K) ≤ b2 b := by unfold b2; split; exact one_nn; exact le_rfl'
theorem b2_le_one (b : Bool) : (b2 b : K) ≤ 1 := by unfold b2; split; exact le_rfl'; exact one_nn
theorem b2_and_le (a b : Bool) : (b2 (a && b) : K) ≤ b2 a := by
  cases a with
  | true => exact b2_le_one b
  | false => exact le_rfl'

/-- Sum of `2 + x·e_i + y·e_j - 2·[s]`. -/
theorem S_profile {d i j : Nat} (hi : i < d) (hj : j < d) (x y : K) (s : Nat → Bool) :
    S d (fun c => 2 + x * unit i c + y * unit j c - 2 * b2 (s c)) =
      2 * CSemi.nat d + x + y - 2 * CSemi.nat (cnt d s) := by
  rw [S_sub, S_add, S_add, S_mul, S_mul, S_mul, S_unit hi, S_unit hj, S_b2, S_ones]
  generalize (CSemi.nat d : K) = D
  generalize (CSemi.nat (cnt d s) : K) = z
  exact ring_eq [D, x, y, z]

/-- If row `i` keeps no column except possibly column `i`, the cost is the full `2(d-1)`. -/
theorem jd_empty_row {d i j : Nat} (hi : i < d) (hj : j < d) (h : i ≠ j) (s : Nat → Nat → Bool)
    (hs : ∀ c, c < d → c ≠ i → s i c = false) :
    2 * CSemi.nat d - 2 ≤ code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := K))) (diffQuery i j) := by
  rw [code_diff hi hj h]
  have e := S_profile (K := K) hi hj (-1) (-1) (fun _ => false)
  have e0 : cnt d (fun _ => false) = 0 := by
    clear e hs hi hj
    induction d with
    | zero => rfl
    | succ d ih => show cnt d _ + 0 = 0; rw [ih]
  rw [e0] at e
  refine le_tr (le_eq ?_) (le_tr (le_eq e.symm) (S_le (fun c hc => ?_)))
  · generalize (CSemi.nat d : K) = D
    exact (ring_eq [D] : 2 * D - 2 = 2 * D + -1 + -1 - 2 * 0)
  · rw [jd_cost h, b2_f rfl]
    rcases Decidable.em (c = i) with q | q
    · rw [ite_eq_left q, unit_t q, unit_f (fun e => h (q.symm.trans e))]; exact le_eq (ring_eq [])
    · rw [ite_eq_right q, unit_f q]
      rcases Decidable.em (c = j) with q' | q'
      · rw [ite_eq_left q', unit_t q']; exact le_eq (ring_eq [])
      · rw [ite_eq_right q', unit_f q', hs c hc q, Bool.false_and, b2_f rfl]; exact le_eq (ring_eq [])

/-- Part 5.2, per-coordinate codes, corrected and sharp constant. Every code of rank `r < d` has
distortion at least `d - r` on some query `e_i - e_j` of true width `2`. For `r = 1` this is `d - 1`. -/
theorem jd_coord_lower {d r : Nat} (hd : 2 ≤ d) (hr1 : 1 ≤ r) (hr : r < d) (s : Nat → Nat → Bool)
    (hs : ∀ i, i < d → cnt d (s i) ≤ r) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := K)) (diffQuery i j) = 2 ∧
      CSemi.nat (d - r) * sup d d (JdMinusId (K := K)) (diffQuery i j) ≤
        code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := K))) (diffQuery i j) := by
  have hrK : (1 : K) ≤ CSemi.nat r := nat_le hr1
  rcases search (P := fun c => c ≠ 0 ∧ s 0 c = true) (fun _ => Decidable.em _) d with ⟨j, hj, hj0, hsj⟩ | h
  · have h0 : 0 < d := by omega
    have hne : (0 : Nat) ≠ j := fun e => hj0 e.symm
    refine ⟨0, j, h0, hj, hne, jd_sup_diff h0 hj hne, ?_⟩
    rw [jd_sup_diff h0 hj hne, nat_sub_eq (Nat.le_of_lt hr), code_diff h0 hj hne]
    have e := S_profile (K := K) h0 hj (-1) 1 (s 0)
    have hcnt : (CSemi.nat (cnt d (s 0)) : K) ≤ CSemi.nat r := nat_le (hs 0 h0)
    refine le_tr ?_ (le_tr (le_eq e.symm) (S_le (fun c _ => ?_)))
    · generalize (CSemi.nat d : K) = D
      generalize (CSemi.nat r : K) = R at *
      generalize (CSemi.nat (cnt d (s 0)) : K) = z at *
      exact le_by (nn_add (sub_nn hcnt) (sub_nn hcnt)) (ring_eq [D, R, z])
    · rw [jd_cost hne]
      rcases Decidable.em (c = 0) with q | q
      · rw [ite_eq_left q, unit_t q, unit_f (fun e => hne (q.symm.trans e))]
        exact le_by (nn_add (b2_nn (s 0 c)) (b2_nn (s 0 c))) (ring_eq [b2 (s 0 c)])
      · rw [ite_eq_right q, unit_f q]
        rcases Decidable.em (c = j) with q' | q'
        · rw [ite_eq_left q', unit_t q', q', b2_t hsj]; exact le_eq (ring_eq [])
        · rw [ite_eq_right q', unit_f q']
          have h1 := b2_and_le (K := K) (s 0 c) (s j c)
          exact le_by (nn_add (sub_nn h1) (sub_nn h1)) (ring_eq [b2 (s 0 c), b2 (s 0 c && s j c)])
  · have h0 : 0 < d := by omega
    have h1 : 1 < d := by omega
    refine ⟨0, 1, h0, h1, by decide, jd_sup_diff h0 h1 (by decide), ?_⟩
    rw [jd_sup_diff h0 h1 (by decide), nat_sub_eq (Nat.le_of_lt hr)]
    refine le_tr ?_ (jd_empty_row h0 h1 (by decide) s (fun c hc hc0 => by
      cases q : s 0 c with
      | false => rfl
      | true => exact absurd ⟨hc0, q⟩ (h c hc)))
    generalize (CSemi.nat d : K) = D
    generalize (CSemi.nat r : K) = R at *
    exact le_by (nn_add (sub_nn hrK) (sub_nn hrK)) (ring_eq [D, R])

/-- Shared subsets: either two distinct kept columns exist, or at most one. -/
theorem two_or_one {d : Nat} (hd : 2 ≤ d) (s : Nat → Bool) :
    (∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ s i = true ∧ s j = true) ∨
      (∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ ∀ c, c < d → c ≠ i → s c = false) := by
  rcases search (P := fun c => s c = true) (fun _ => Decidable.em _) d with ⟨i, hi, hsi⟩ | h
  · rcases search (P := fun c => c ≠ i ∧ s c = true) (fun _ => Decidable.em _) d with ⟨j, hj, hji, hsj⟩ | h
    · exact .inl ⟨i, j, hi, hj, fun e => hji e.symm, hsi, hsj⟩
    · refine .inr ⟨i, if i = 0 then 1 else 0, hi, ?_, ?_, fun c hc hci => ?_⟩
      · split <;> omega
      · split <;> omega
      · cases q : s c with
        | false => rfl
        | true => exact absurd ⟨hci, q⟩ (h c hc)
  · refine .inr ⟨0, 1, by omega, by omega, by decide, fun c hc _ => ?_⟩
    cases q : s c with
    | false => rfl
    | true => exact absurd q (h c hc)

/-- Two kept columns: cost at least `2(d - |S| + 1)`. -/
theorem jd_two_kept {d i j : Nat} (hi : i < d) (hj : j < d) (h : i ≠ j) (s : Nat → Bool)
    (hsi : s i = true) (hsj : s j = true) :
    2 * CSemi.nat d + 2 - 2 * CSemi.nat (cnt d s) ≤
      code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) (JdMinusId (K := K))) (diffQuery i j) := by
  rw [code_diff hi hj h]
  have e := S_profile (K := K) hi hj 1 1 s
  refine le_tr (le_eq ?_) (le_tr (le_eq e.symm) (S_le (fun c _ => ?_)))
  · generalize (CSemi.nat d : K) = D
    generalize (CSemi.nat (cnt d s) : K) = z
    exact ring_eq [D, z]
  · rw [jd_cost h]
    rcases Decidable.em (c = i) with q | q
    · rw [ite_eq_left q, unit_t q, unit_f (fun e => h (q.symm.trans e)), q, b2_t hsi]; exact le_eq (ring_eq [])
    · rw [ite_eq_right q, unit_f q]
      rcases Decidable.em (c = j) with q' | q'
      · rw [ite_eq_left q', unit_t q', q', b2_t hsj]; exact le_eq (ring_eq [])
      · rw [ite_eq_right q', unit_f q']
        have h1 := b2_and_le (K := K) (s c) (s c)
        exact le_by (nn_add (sub_nn h1) (sub_nn h1)) (ring_eq [b2 (s c), b2 (s c && s c)])

/-- Two distinct marked indices force a count of at least two. -/
theorem two_le_cnt {d i j : Nat} (hi : i < d) (hj : j < d) (h : i ≠ j) {s : Nat → Bool}
    (hsi : s i = true) (hsj : s j = true) : 2 ≤ cnt d s := by
  have h2 : ∀ n, (if i < n then 1 else 0) + (if j < n then 1 else 0) ≤ cnt n s := by
    intro n
    induction n with
    | zero => exact Nat.le_refl 0
    | succ n ih =>
      show _ ≤ cnt n s + (if s n = true then 1 else 0)
      rcases Decidable.em (n = i) with q | q
      · rw [ite_eq_left (by rw [q]; exact hsi : s n = true)]
        split at ih <;> split at ih <;> split <;> split <;> omega
      · rcases Decidable.em (n = j) with q' | q'
        · rw [ite_eq_left (by rw [q']; exact hsj : s n = true)]
          split at ih <;> split at ih <;> split <;> split <;> omega
        · refine Nat.le_trans ?_ (Nat.le_add_right _ _)
          split at ih <;> split at ih <;> split <;> split <;> omega
  have h3 := h2 d
  rw [ite_eq_left hi, ite_eq_left hj] at h3; exact h3

/-- Part 5.2, shared subsets of rank `1`: distortion at least `d - 1`. -/
theorem jd_sub_lower_one {d : Nat} (hd : 2 ≤ d) (s : Nat → Bool) (hs : cnt d s ≤ 1) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := K)) (diffQuery i j) = 2 ∧
      CSemi.nat (d - 1) * sup d d (JdMinusId (K := K)) (diffQuery i j) ≤
        code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) (JdMinusId (K := K))) (diffQuery i j) := by
  rcases two_or_one hd s with ⟨i, j, hi, hj, h, hsi, hsj⟩ | ⟨i, j, hi, hj, h, h1⟩
  · have := two_le_cnt hi hj h hsi hsj
    exact absurd this (by omega)
  · refine ⟨i, j, hi, hj, h, jd_sup_diff hi hj h, le_tr (le_eq ?_) (jd_empty_row hi hj h (fun _ => s) h1)⟩
    rw [jd_sup_diff hi hj h, nat_sub_eq (by omega : 1 ≤ d)]
    generalize (CSemi.nat d : K) = D
    exact (ring_eq [D] : (D - 1) * 2 = 2 * D - 2)

/-- Part 5.2, shared subsets of rank `2 ≤ r < d`: distortion at least `d - r + 1`. -/
theorem jd_sub_lower {d r : Nat} (hr2 : 2 ≤ r) (hr : r < d) (s : Nat → Bool) (hs : cnt d s ≤ r) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := K)) (diffQuery i j) = 2 ∧
      CSemi.nat (d - r + 1) * sup d d (JdMinusId (K := K)) (diffQuery i j) ≤
        code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) (JdMinusId (K := K))) (diffQuery i j) := by
  have hcnt : (CSemi.nat (cnt d s) : K) ≤ CSemi.nat r := nat_le hs
  have hrK : (2 : K) ≤ CSemi.nat r := nat_le hr2
  rcases two_or_one (by omega : 2 ≤ d) s with ⟨i, j, hi, hj, h, hsi, hsj⟩ | ⟨i, j, hi, hj, h, h1⟩
  · refine ⟨i, j, hi, hj, h, jd_sup_diff hi hj h, le_tr ?_ (jd_two_kept hi hj h s hsi hsj)⟩
    rw [jd_sup_diff hi hj h, nat_add, nat_sub_eq (Nat.le_of_lt hr)]
    generalize (CSemi.nat d : K) = D
    generalize (CSemi.nat r : K) = R at *
    generalize (CSemi.nat (cnt d s) : K) = z at *
    exact le_by (nn_add (sub_nn hcnt) (sub_nn hcnt)) (ring_eq [D, R, z])
  · refine ⟨i, j, hi, hj, h, jd_sup_diff hi hj h, le_tr ?_ (jd_empty_row hi hj h (fun _ => s) h1)⟩
    rw [jd_sup_diff hi hj h, nat_add, nat_sub_eq (Nat.le_of_lt hr)]
    generalize (CSemi.nat d : K) = D
    generalize (CSemi.nat r : K) = R at *
    exact le_by (nn_add (sub_nn hrK) (sub_nn hrK)) (ring_eq [D, R])

/-- The sharp per-coordinate code: rows `i ≤ r` keep `{0..r} \ {i}`, the others keep `{0..r-1}`. -/
def sharpKeep (r i c : Nat) : Bool :=
  if i ≤ r then decide (c ≤ r ∧ c ≠ i) else decide (c < r)

theorem cnt_below (d r : Nat) : cnt d (fun c => decide (c < r)) = min d r := by
  induction d with
  | zero => show 0 = min 0 r; omega
  | succ d ih =>
    show cnt d _ + (if decide (d < r) = true then 1 else 0) = _
    rw [ih]; simp only [decide_eq_true_eq]; split <;> omega

theorem sharpKeep_cnt {d r : Nat} (hr : r < d) (i : Nat) : cnt d (sharpKeep r i) ≤ r := by
  rcases Decidable.em (i ≤ r) with q | q
  · have h : ∀ n, cnt n (sharpKeep r i) + (if i < n then 1 else 0) ≤ min n (r + 1) := by
      intro n
      induction n with
      | zero => exact Nat.le_of_eq (by show 0 + 0 = min 0 (r + 1); omega)
      | succ n ih =>
        have e : sharpKeep r i n = decide (n ≤ r ∧ n ≠ i) := ite_eq_left q
        show cnt n (sharpKeep r i) + (if sharpKeep r i n = true then 1 else 0) + _ ≤ _
        rw [e]
        rcases Decidable.em (n = i) with q' | q'
        · rw [ite_eq_right (by rw [q']; simp)]
          split at ih <;> split <;> omega
        · rcases Decidable.em (n ≤ r) with q2 | q2
          · rw [ite_eq_left (decide_eq_true ⟨q2, q'⟩)]
            split at ih <;> split <;> omega
          · rw [ite_eq_right (fun e => q2 (of_decide_eq_true e).1)]
            split at ih <;> split <;> omega
    have h1 := h d
    rw [ite_eq_left (by omega : i < d)] at h1; omega
  · refine Nat.le_trans (cnt_mono (t := fun c => decide (c < r)) (fun c _ h => ?_)) ?_
    · unfold sharpKeep at h; rw [ite_eq_right q] at h; exact h
    · rw [cnt_below]; exact Nat.min_le_right _ _

/-- A subset code on a query where kept parts add without cancellation is exact. -/
theorem keep_part (s : Nat → Nat → Bool) (i c : Nat) :
    ab (keep s (JdMinusId (K := K)) i c) + (if s i c = true then 0 else ab (JdMinusId (K := K) i c)) =
      ab (JdMinusId (K := K) i c) := by
  unfold keep; split
  · exact ring_eq [ab (JdMinusId (K := K) i c)]
  · rw [ab_zero]; exact ring_eq [ab (JdMinusId (K := K) i c)]

theorem keep_row (d : Nat) (s : Nat → Nat → Bool) (i : Nat) :
    S d (fun c => ab (keep s (JdMinusId (K := K)) i c)) + dropped d s (JdMinusId (K := K)) i =
      S d (fun c => ab (JdMinusId (K := K) i c)) := by
  unfold dropped; rw [← S_add]; exact S_congr (fun c _ => keep_part s i c)

/-- Cost of the sharp code on `e_i - e_j` is at most `2(d - r)`. -/
theorem sharp_diff {d r i j : Nat} (hr : r < d) (hi : i < d) (hj : j < d) (h : i ≠ j) :
    code d d (keep (sharpKeep r) JdMinusId) (dropped d (sharpKeep r) (JdMinusId (K := K))) (diffQuery i j) ≤
      2 * CSemi.nat d - 2 * CSemi.nat r := by
  rw [code_diff hi hj h]
  have k1 : ∀ {a c : Nat}, a ≤ r → c ≤ r → c ≠ a → sharpKeep r a c = true := fun h1 h2 h3 =>
    (ite_eq_left h1).trans (decide_eq_true ⟨h2, h3⟩)
  have k2 : ∀ {a c : Nat}, ¬ a ≤ r → c < r → sharpKeep r a c = true := fun h1 h2 =>
    (ite_eq_right h1).trans (decide_eq_true h2)
  have hb : ∀ c, colCost (sharpKeep r i c) (sharpKeep r j c) (JdMinusId (K := K) i c) (JdMinusId j c) ≤ 2 := by
    intro c
    rw [jd_cost h]
    have h2 : (1 : K) ≤ 2 := nat_le (by decide)
    split
    · exact h2
    · split
      · exact h2
      · have h3 := b2_nn (K := K) (sharpKeep r i c && sharpKeep r j c)
        exact le_by (nn_add h3 h3) (ring_eq [b2 (sharpKeep r i c && sharpKeep r j c)])
  -- a column kept by both rows and different from `i`, `j` costs nothing
  have hzero : ∀ c, c ≠ i → c ≠ j → sharpKeep r i c = true → sharpKeep r j c = true →
      colCost (sharpKeep r i c) (sharpKeep r j c) (JdMinusId (K := K) i c) (JdMinusId j c) = 0 := by
    intro c h1 h2 h3 h4
    rw [jd_cost h, ite_eq_right h1, ite_eq_right h2, h3, h4]
    exact (ring_eq [] : (2 : K) - 2 * 1 = 0)
  have hone : ∀ c, (c = i ∨ c = j) →
      colCost (sharpKeep r i c) (sharpKeep r j c) (JdMinusId (K := K) i c) (JdMinusId j c) = 1 := by
    intro c h1
    rw [jd_cost h]
    rcases Decidable.em (c = i) with q | q
    · exact ite_eq_left q
    · rw [ite_eq_right q]; exact ite_eq_left (h1.resolve_left q)
  rcases Decidable.em (i ≤ r) with qi | qi <;> rcases Decidable.em (j ≤ r) with qj | qj
  · -- both rows inside the block
    have e := S_profile (K := K) hi hj 1 1 (fun c => decide (c < r + 1))
    rw [cnt_below, Nat.min_eq_right (by omega : r + 1 ≤ d), nat_add] at e
    refine le_tr (S_le (fun c _ => ?_)) (le_tr (le_eq e) (le_eq ?_))
    · rcases Decidable.em (c = i ∨ c = j) with q | q
      · rw [hone c q]
        rcases q with q | q
        · rw [unit_t q, unit_f (fun e => h (q.symm.trans e)), b2_t (decide_eq_true (by omega))]
          exact le_eq (ring_eq [])
        · rw [unit_t q, unit_f (fun e => h (e.symm.trans q)), b2_t (decide_eq_true (by omega))]
          exact le_eq (ring_eq [])
      · have q1 : c ≠ i := fun e => q (.inl e)
        have q2 : c ≠ j := fun e => q (.inr e)
        rw [unit_f q1, unit_f q2]
        rcases Decidable.em (c < r + 1) with w | w
        · rw [hzero c q1 q2 (k1 qi (by omega) q1) (k1 qj (by omega) q2), b2_t (decide_eq_true w)]
          exact le_eq (ring_eq [])
        · rw [b2_f (decide_eq_false w)]; exact le_tr (hb c) (le_eq (ring_eq []))
    · generalize (CSemi.nat d : K) = D
      generalize (CSemi.nat r : K) = R
      exact ring_eq [D, R]
  · have e := S_profile (K := K) hi hj 1 (-1) (fun c => decide (c < r))
    rw [cnt_below, Nat.min_eq_right (by omega : r ≤ d)] at e
    refine le_tr (S_le (fun c _ => ?_)) (le_tr (le_eq e) (le_eq ?_))
    · rcases Decidable.em (c = i ∨ c = j) with q | q
      · rw [hone c q]
        rcases q with q | q
        · rw [unit_t q, unit_f (fun e => h (q.symm.trans e))]
          have h1 := b2_le_one (K := K) (decide (c < r))
          exact le_by (nn_add (sub_nn h1) (sub_nn h1)) (ring_eq [b2 (decide (c < r))])
        · rw [unit_t q, unit_f (fun e => h (e.symm.trans q)), b2_f (decide_eq_false (by omega))]
          exact le_eq (ring_eq [])
      · have q1 : c ≠ i := fun e => q (.inl e)
        have q2 : c ≠ j := fun e => q (.inr e)
        rw [unit_f q1, unit_f q2]
        rcases Decidable.em (c < r) with w | w
        · rw [hzero c q1 q2 (k1 qi (by omega) q1) (k2 qj w), b2_t (decide_eq_true w)]
          exact le_eq (ring_eq [])
        · rw [b2_f (decide_eq_false w)]; exact le_tr (hb c) (le_eq (ring_eq []))
    · generalize (CSemi.nat d : K) = D
      generalize (CSemi.nat r : K) = R
      exact ring_eq [D, R]
  · have e := S_profile (K := K) hi hj (-1) 1 (fun c => decide (c < r))
    rw [cnt_below, Nat.min_eq_right (by omega : r ≤ d)] at e
    refine le_tr (S_le (fun c _ => ?_)) (le_tr (le_eq e) (le_eq ?_))
    · rcases Decidable.em (c = i ∨ c = j) with q | q
      · rw [hone c q]
        rcases q with q | q
        · rw [unit_t q, unit_f (fun e => h (q.symm.trans e)), b2_f (decide_eq_false (by omega))]
          exact le_eq (ring_eq [])
        · rw [unit_t q, unit_f (fun e => h (e.symm.trans q))]
          have h1 := b2_le_one (K := K) (decide (c < r))
          exact le_by (nn_add (sub_nn h1) (sub_nn h1)) (ring_eq [b2 (decide (c < r))])
      · have q1 : c ≠ i := fun e => q (.inl e)
        have q2 : c ≠ j := fun e => q (.inr e)
        rw [unit_f q1, unit_f q2]
        rcases Decidable.em (c < r) with w | w
        · rw [hzero c q1 q2 (k2 qi w) (k1 qj (by omega) q2), b2_t (decide_eq_true w)]
          exact le_eq (ring_eq [])
        · rw [b2_f (decide_eq_false w)]; exact le_tr (hb c) (le_eq (ring_eq []))
    · generalize (CSemi.nat d : K) = D
      generalize (CSemi.nat r : K) = R
      exact ring_eq [D, R]
  · have e := S_profile (K := K) hi hj 0 0 (fun c => decide (c < r))
    rw [cnt_below, Nat.min_eq_right (by omega : r ≤ d)] at e
    refine le_tr (S_le (fun c _ => ?_)) (le_tr (le_eq e) (le_eq ?_))
    · rcases Decidable.em (c < r) with w | w
      · rw [hzero c (by omega) (by omega) (k2 qi w) (k2 qj w), b2_t (decide_eq_true w)]
        exact le_eq (ring_eq [unit i c, unit j c])
      · rw [b2_f (decide_eq_false w)]
        exact le_tr (hb c) (le_eq (ring_eq [unit i c, unit j c]))
    · generalize (CSemi.nat d : K) = D
      generalize (CSemi.nat r : K) = R
      exact ring_eq [D, R]

/-- A subset code on `J - I` that stays within `κ` on every `e_i - e_j` does so on every octagonal query:
sums and single coordinates never cancel, so they are exact. -/
theorem oct_of_diff {d : Nat} {κ : K} (hκ : 1 ≤ κ) (s : Nat → Nat → Bool)
    (hdiff : ∀ i j, i < d → j < d → i ≠ j →
      code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := K))) (diffQuery i j) ≤ κ * 2)
    (u : Nat → K) (hu : Octagonal d u) :
    code d d (keep s JdMinusId) (dropped d s JdMinusId) u ≤ κ * sup d d JdMinusId u := by
  have hscale : ∀ v : Nat → K, sup d d JdMinusId v ≤ κ * sup d d JdMinusId v := by
    intro v
    have h1 := mul_le_r (sup_nn d d (JdMinusId (K := K)) v) hκ
    exact le_tr (le_eq (ring_eq [sup d d JdMinusId v])) h1
  obtain ⟨i, j, hi, hj, hij, h | h | h⟩ := hu
  · rw [h]
    refine le_tr (le_eq ?_) (hscale _)
    unfold code
    rw [sup_unit hi, sup_unit hi, box_unit hi]; exact keep_row d _ i
  · rw [h]
    refine le_tr ?_ (hscale _)
    unfold code
    rw [box_add hi hj, jd_sup_add hi hj]
    have h1 : sup d d (keep s JdMinusId) (addQuery i j) ≤
        S d (fun c => ab (keep s (JdMinusId (K := K)) i c)) +
        S d (fun c => ab (keep s (JdMinusId (K := K)) j c)) := by
      rw [← sup_unit hi, ← sup_unit hj]; exact sup_add _ _ _ _ _
    have h2 := (keep_row (K := K) d s i).trans (jd_row hi)
    have h3 := (keep_row (K := K) d s j).trans (jd_row hj)
    generalize (CSemi.nat d : K) = D at *
    generalize S d (fun c => ab (keep s (JdMinusId (K := K)) i c)) = A at *
    generalize S d (fun c => ab (keep s (JdMinusId (K := K)) j c)) = B at *
    refine le_by (sub_nn h1) ?_
    exact lc2 [D, A, B, sup d d (keep s JdMinusId) (addQuery (K := K) i j),
      dropped d s (JdMinusId (K := K)) i, dropped d s (JdMinusId (K := K)) j] (-1) h2 (-1) h3
  · rw [h, jd_sup_diff hi hj hij]; exact hdiff i j hi hj hij

/-- The per-coordinate constant `d - r` is attained: for `r < d` one rank-`r` per-coordinate code has
distortion at most `d - r` on every octagonal query. -/
theorem jd_coord_sharp {d r : Nat} (hr : r < d) :
    ∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt d (s i) ≤ r) ∧ ∀ u : Nat → K, Octagonal d u →
      code d d (keep s JdMinusId) (dropped d s JdMinusId) u ≤ CSemi.nat (d - r) * sup d d JdMinusId u := by
  refine ⟨sharpKeep r, fun i _ => sharpKeep_cnt hr i,
    oct_of_diff (nat_le (by omega : 1 ≤ d - r)) _ (fun i j hi hj hij => ?_)⟩
  rw [nat_sub_eq (Nat.le_of_lt hr)]
  refine le_tr (sharp_diff hr hi hj hij) (le_eq ?_)
  generalize (CSemi.nat d : K) = D
  generalize (CSemi.nat r : K) = R
  exact ring_eq [D, R]

/-- Any subset code costs at most `2(d - 1)` on `e_i - e_j`. -/
theorem jd_diff_le {d i j : Nat} (hi : i < d) (hj : j < d) (h : i ≠ j) (s : Nat → Nat → Bool) :
    code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := K))) (diffQuery i j) ≤ 2 * CSemi.nat d - 2 := by
  rw [code_diff hi hj h]
  have e := S_profile (K := K) hi hj (-1) (-1) (fun _ => false)
  rw [← S_b2, S_zero (fun c _ => b2_f rfl)] at e
  refine le_tr (S_le (fun c _ => ?_)) (le_tr (le_eq e) (le_eq ?_))
  · rw [jd_cost h, b2_f rfl]
    rcases Decidable.em (c = i) with q | q
    · rw [ite_eq_left q, unit_t q, unit_f (fun e => h (q.symm.trans e))]; exact le_eq (ring_eq [])
    · rw [ite_eq_right q, unit_f q]
      rcases Decidable.em (c = j) with q' | q'
      · rw [ite_eq_left q', unit_t q']; exact le_eq (ring_eq [])
      · rw [ite_eq_right q', unit_f q']
        have h3 := b2_nn (K := K) (s i c && s j c)
        exact le_by (nn_add h3 h3) (ring_eq [b2 (s i c && s j c)])
  · generalize (CSemi.nat d : K) = D
    exact ring_eq [D]

/-- The shared subset `{0..r-1}` costs at most `2(d - r + 1)` on `e_i - e_j`. -/
theorem jd_prefix_diff {d r i j : Nat} (hr : r < d) (hi : i < d) (hj : j < d) (h : i ≠ j) :
    code d d (keep (fun _ c => decide (c < r)) JdMinusId)
      (dropped d (fun _ c => decide (c < r)) (JdMinusId (K := K))) (diffQuery i j) ≤
      2 * CSemi.nat d + 2 - 2 * CSemi.nat r := by
  rw [code_diff hi hj h]
  have e := S_profile (K := K) hi hj 1 1 (fun c => decide (c < r))
  rw [cnt_below, Nat.min_eq_right (Nat.le_of_lt hr)] at e
  refine le_tr (S_le (fun c _ => ?_)) (le_tr (le_eq e) (le_eq ?_))
  · rw [jd_cost h, Bool.and_self]
    have h1 := b2_le_one (K := K) (decide (c < r))
    rcases Decidable.em (c = i) with q | q
    · rw [ite_eq_left q, unit_t q, unit_f (fun e => h (q.symm.trans e))]
      exact le_by (nn_add (sub_nn h1) (sub_nn h1)) (ring_eq [b2 (decide (c < r))])
    · rw [ite_eq_right q, unit_f q]
      rcases Decidable.em (c = j) with q' | q'
      · rw [ite_eq_left q', unit_t q']
        exact le_by (nn_add (sub_nn h1) (sub_nn h1)) (ring_eq [b2 (decide (c < r))])
      · rw [ite_eq_right q', unit_f q']; exact le_eq (ring_eq [b2 (decide (c < r))])
  · generalize (CSemi.nat d : K) = D
    generalize (CSemi.nat r : K) = R
    exact ring_eq [D, R]

/-- The shared-subset constants are attained: `d - 1` with one kept column (or none), and `d - r + 1`
with the first `r < d` columns kept. -/
theorem jd_sub_sharp {d r : Nat} (hr : r < d) :
    ∃ s : Nat → Bool, cnt d s ≤ r ∧ ∀ u : Nat → K, Octagonal d u →
      code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) JdMinusId) u ≤
        CSemi.nat (if r = 1 then d - 1 else d - r + 1) * sup d d JdMinusId u := by
  refine ⟨fun c => decide (c < r), Nat.le_trans (Nat.le_of_eq (cnt_below d r)) (Nat.min_le_right _ _), ?_⟩
  rcases Decidable.em (r = 1) with q | q
  · rw [ite_eq_left q]
    refine oct_of_diff (nat_le (by omega : 1 ≤ d - 1)) _ (fun i j hi hj hij => ?_)
    rw [nat_sub_eq (by omega : 1 ≤ d)]
    refine le_tr (jd_diff_le hi hj hij _) (le_eq ?_)
    generalize (CSemi.nat d : K) = D
    exact (ring_eq [D] : 2 * D - 2 = (D - 1) * 2)
  · rw [ite_eq_right q]
    refine oct_of_diff (nat_le (by omega : 1 ≤ d - r + 1)) _ (fun i j hi hj hij => ?_)
    rw [nat_add, nat_sub_eq (Nat.le_of_lt hr)]
    refine le_tr (jd_prefix_diff hr hi hj hij) (le_eq ?_)
    generalize (CSemi.nat d : K) = D
    generalize (CSemi.nat r : K) = R
    exact (ring_eq [D, R] : 2 * D + 2 - 2 * R = (D - R + 1) * 2)

/-- The specification's per-coordinate claim `≥ d - r + 1` is false for every `2 ≤ r < d`. -/
theorem coord_claim_refuted {d r : Nat} (_hr2 : 2 ≤ r) (hr : r < d) :
    ¬ ∀ s : Nat → Nat → Bool, (∀ i, i < d → cnt d (s i) ≤ r) → ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧
      CSemi.nat (d - r + 1) * sup d d (JdMinusId (K := K)) (diffQuery i j) ≤
        code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := K))) (diffQuery i j) := by
  intro H
  obtain ⟨s, hs, h1⟩ := jd_coord_sharp (K := K) hr
  obtain ⟨i, j, hi, hj, hij, h2⟩ := H s hs
  have h3 := h1 _ ⟨i, j, hi, hj, hij, .inr (.inr rfl)⟩
  rw [jd_sup_diff hi hj hij] at h2 h3
  have h4 := le_tr h2 h3
  rw [nat_add] at h4
  refine absurd ?_ (two_pos' (K := K))
  generalize (CSemi.nat (d - r) : K) = z at *
  exact le_by (sub_nn h4) ((ring_eq [z] : 0 - 2 = z * 2 - (z + 1) * 2))
end
end ZRC
