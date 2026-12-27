import ZonotopeRankCliff.Dichotomy
/-
Part 2: explicit matrices that defeat every code below the cliff, and exactness at `r ≥ m`.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

/-- `⌈d/k⌉`. -/
def nceil (d k : Nat) : Nat := (d + k - 1) / k

/-- Obstruction matrix: `r + 1` identity rows, then sums of blocks of `k - 1` of them. -/
def cliffMatrix (r k i c : Nat) : K :=
  if i < r + 1 then (if i = c then 1 else 0)
  else if c < r + 1 ∧ c / (k - 1) = i - (r + 1) then 1 else 0

/-- Block query: block-sum row `b` minus its block. -/
def blockQuery (r k b i : Nat) : K :=
  if i = r + 1 + b then 1 else if i < r + 1 ∧ i / (k - 1) = b then -1 else 0

theorem cnt_single (n p : Nat) : cnt n (fun i => decide (i = p)) ≤ 1 := by
  have h : ∀ n, cnt n (fun i => decide (i = p)) ≤ if p < n then 1 else 0 := by
    intro n
    induction n with
    | zero => exact Nat.zero_le _
    | succ n ih =>
      show cnt n _ + (if decide (n = p) = true then 1 else 0) ≤ _
      simp only [decide_eq_true_eq]
      split at ih <;> split <;> split <;> omega
  have := h n
  split at this <;> omega

theorem cnt_interval (n a w : Nat) : cnt n (fun i => decide (a ≤ i ∧ i < a + w)) ≤ w := by
  have h : ∀ n, cnt n (fun i => decide (a ≤ i ∧ i < a + w)) ≤ w ∧
      cnt n (fun i => decide (a ≤ i ∧ i < a + w)) ≤ n - a := by
    intro n
    induction n with
    | zero => exact ⟨Nat.zero_le _, Nat.zero_le _⟩
    | succ n ih =>
      show cnt n _ + (if decide _ = true then 1 else 0) ≤ w ∧ cnt n _ + (if decide _ = true then 1 else 0) ≤ _
      simp only [decide_eq_true_eq]
      obtain ⟨h1, h2⟩ := ih
      split
      · rename_i h3
        obtain ⟨h4, h5⟩ := h3
        exact ⟨by omega, by omega⟩
      · rename_i h3
        clear h3
        exact ⟨by omega, by omega⟩
  exact (h n).1

theorem blockQuery_sparse {d r k b : Nat} (hk : 2 ≤ k) : Sparse (K := K) d k (blockQuery r k b) := by
  have h1 := cnt_or d (fun i => decide (i = r + 1 + b))
    (fun i => decide (b * (k - 1) ≤ i ∧ i < b * (k - 1) + (k - 1)))
  have h2 := cnt_single d (r + 1 + b)
  have h3 := cnt_interval d (b * (k - 1)) (k - 1)
  refine Nat.le_trans (cnt_mono (fun i _ h => ?_)) (by omega : _ ≤ k)
    (m := cnt d (fun i => decide (i = r + 1 + b) || decide (b * (k - 1) ≤ i ∧ i < b * (k - 1) + (k - 1))))
  have h : blockQuery (K := K) r k b i ≠ 0 := of_decide_eq_true h
  unfold blockQuery at h
  rcases Decidable.em (i = r + 1 + b) with q | q
  · rw [decide_eq_true q]; rfl
  · rw [ite_eq_right q] at h
    rcases Decidable.em (i < r + 1 ∧ i / (k - 1) = b) with w | w
    · have h4 := Nat.div_add_mod i (k - 1)
      have h5 := Nat.mod_lt i (by omega : k - 1 > 0)
      rw [w.2, Nat.mul_comm] at h4
      rw [decide_eq_true (⟨by omega, by omega⟩ : b * (k - 1) ≤ i ∧ i < b * (k - 1) + (k - 1)), Bool.or_true]
    · rw [ite_eq_right w] at h; exact absurd rfl h

theorem blockQuery_kernel {d r k b : Nat} (hb : r + 1 + b < d) (c : Nat) :
    dot d (blockQuery (K := K) r k b) (cliffMatrix r k) c = 0 := by
  rcases Decidable.em (c < r + 1 ∧ c / (k - 1) = b) with w | w
  · have e : dot d (blockQuery (K := K) r k b) (cliffMatrix r k) c =
        S d (fun i => (if i = r + 1 + b then 1 else 0) + (if i = c then -1 else 0)) := by
      refine S_congr (fun i _ => ?_)
      unfold blockQuery cliffMatrix
      rcases Decidable.em (i = r + 1 + b) with q | q
      · rw [ite_eq_left q, ite_eq_left q, ite_eq_right (by omega : ¬ i < r + 1),
          ite_eq_left (⟨w.1, by omega⟩ : c < r + 1 ∧ c / (k - 1) = i - (r + 1)),
          ite_eq_right (by omega : ¬ i = c)]
        exact ring_eq []
      · rw [ite_eq_right q, ite_eq_right q]
        rcases Decidable.em (i = c) with v | v
        · subst v
          rw [ite_eq_left w, ite_eq_left w.1, ite_eq_left rfl, ite_eq_left rfl]; exact ring_eq []
        · rw [ite_eq_right v, ite_eq_right v]
          rcases Decidable.em (i < r + 1) with x | x
          · rw [ite_eq_left x]
            generalize (if i < r + 1 ∧ i / (k - 1) = b then (-1 : K) else 0) = z
            exact ring_eq [z]
          · rw [ite_eq_right (fun t : i < r + 1 ∧ _ => x t.1), ite_eq_right x]
            generalize (if c < r + 1 ∧ c / (k - 1) = i - (r + 1) then (1 : K) else 0) = z
            exact ring_eq [z]
    rw [e, S_add, S_single hb, S_single (by omega)]; exact ring_eq []
  · refine S_zero (fun i _ => ?_)
    unfold blockQuery cliffMatrix
    rcases Decidable.em (i = r + 1 + b) with q | q
    · rw [ite_eq_left q, ite_eq_right (by omega : ¬ i < r + 1), ite_eq_right (fun t => w ⟨t.1, by omega⟩)]
      exact ring_eq []
    · rw [ite_eq_right q]
      rcases Decidable.em (i < r + 1 ∧ i / (k - 1) = b) with v | v
      · rw [ite_eq_left v, ite_eq_left v.1, ite_eq_right (fun e : i = c => w (e ▸ v))]; exact ring_eq []
      · rw [ite_eq_right v]
        generalize (if i < r + 1 then (if i = c then (1 : K) else 0) else
          if c < r + 1 ∧ c / (k - 1) = i - (r + 1) then 1 else 0) = z
        exact ring_eq [z]

/-- `r < d - ⌈d/k⌉` leaves enough block rows to cover all `r + 1` identity rows. -/
theorem blocks_fit {d k r : Nat} (hk : 2 ≤ k) (hd : r < d - nceil d k) :
    r + 1 ≤ (d - (r + 1)) * (k - 1) := by
  have hr : r + 1 ≤ d := Nat.lt_of_lt_of_le hd (Nat.sub_le _ _)
  unfold nceil at hd
  have h1 : (d + k - 1) / k ≤ d - (r + 1) := by omega
  have h2 : d + k - 1 < ((d + k - 1) / k + 1) * k := by
    have h := Nat.div_add_mod (d + k - 1) k
    have h' := Nat.mod_lt (d + k - 1) (by omega : k > 0)
    rw [Nat.add_mul, Nat.one_mul, Nat.mul_comm]; omega
  have h3 : ((d + k - 1) / k + 1) * k ≤ (d - (r + 1) + 1) * k :=
    Nat.mul_le_mul_right k (Nat.succ_le_succ h1)
  obtain ⟨j, rfl⟩ : ∃ j, k = j + 1 := ⟨k - 1, by omega⟩
  have h4 : (d - (r + 1) + 1) * (j + 1) = (d - (r + 1)) * j + (d - (r + 1)) + (j + 1) := by
    rw [Nat.add_mul, Nat.mul_add, Nat.mul_one, Nat.one_mul]
  rw [h4] at h3
  show r + 1 ≤ (d - (r + 1)) * j
  omega

/-- Part 2.1. For `r < min m (d - ⌈d/k⌉)` the `0/1` matrix `cliffMatrix r k` defeats every rank-`r`
code: some `k`-sparse query has true width zero and positive encoded width. -/
theorem reenc_obstruction {d m k r : Nat} (hk : 2 ≤ k) (hm : r < m) (hd : r < d - nceil d k)
    (H : Nat → Nat → K) (ρ : Nat → K) (hE : Encloses d m r (cliffMatrix r k) H ρ) :
    ∃ u : Nat → K, Sparse d k u ∧ sup d m (cliffMatrix r k) u = 0 ∧ 0 < code d r H ρ u := by
  have hblk := blocks_fit hk hd
  have hdr : r + 1 ≤ d := by omega
  have hq : ∀ i, i < r + 1 → r + 1 + i / (k - 1) < d := by
    intro i hi
    have : i / (k - 1) < d - (r + 1) :=
      (Nat.div_lt_iff_lt_mul (by omega)).2 (Nat.lt_of_lt_of_le hi hblk)
    generalize i / (k - 1) = q at this
    omega
  rcases search (P := fun i => 0 < code d r H ρ (blockQuery r k (i / (k - 1))))
      (fun _ => Decidable.em _) (r + 1) with ⟨i, hi, h⟩ | h
  · exact ⟨_, blockQuery_sparse hk, sup_zero_iff.2 (fun c _ => blockQuery_kernel (hq i hi) c), h⟩
  · exfalso
    have hρ : ∀ i, i < d → i < r + 1 → ρ i = 0 := by
      intro i hi hir
      have h1 : code d r H ρ (blockQuery r k (i / (k - 1))) ≤ 0 := Decidable.not_not.1 (h i hir)
      have h2 := right_zero (sup_nn _ _ _ _) (box_nn hE.1 _) h1
      have h3 := S_all_zero (f := fun j => ρ j * ab (blockQuery r k (i / (k - 1)) j))
        (fun j hj => nn_mul (hE.1 j hj) (ab_nn _)) (le_eq h2) i hi
      have h4 : blockQuery (K := K) r k (i / (k - 1)) i = -1 := by
        unfold blockQuery
        rw [ite_eq_right (by generalize i / (k - 1) = q; omega), ite_eq_left ⟨hir, rfl⟩]
      rw [h4, ab_neg, ab_one] at h3
      exact (ring_eq [ρ i] : ρ i = ρ i * 1).trans h3
    obtain ⟨y, ⟨s, hs, hy⟩, h1⟩ := dependent_of_rho_zero hE hρ (fun s => s)
      (fun s hs => ⟨by omega, by omega⟩)
    have h2 := h1 s (by omega)
    refine hy (Eq.trans ?_ h2)
    rw [← S_pick_r (by omega : s < r + 1) y]
    refine S_congr (fun i hi => ?_)
    unfold cliffMatrix; rw [ite_eq_left hi]

/-- Two equal rows of ones. -/
def onesMatrix (i _c : Nat) : K := if i < 2 then 1 else 0

/-- The query `e_i - e_j`. -/
def diffQuery (i j l : Nat) : K := unit i l - unit j l

theorem diffQuery_sparse (d i j : Nat) : Sparse (K := K) d 2 (diffQuery i j) := by
  have h1 := cnt_or d (fun l => decide (l = i)) (fun l => decide (l = j))
  have h2 := cnt_single d i
  have h3 := cnt_single d j
  refine Nat.le_trans (cnt_mono (fun l _ h => ?_)) (by omega : _ ≤ 2)
    (m := cnt d (fun l => decide (l = i) || decide (l = j)))
  have h : diffQuery (K := K) i j l ≠ 0 := of_decide_eq_true h
  unfold diffQuery unit at h
  rcases Decidable.em (l = i) with q | q
  · rw [decide_eq_true q]; rfl
  · rcases Decidable.em (l = j) with q' | q'
    · rw [decide_eq_true q', Bool.or_true]
    · rw [ite_eq_right q, ite_eq_right q'] at h; exact absurd (ring_eq []) h

theorem dot_diff {d i j : Nat} (hi : i < d) (hj : j < d) (M : Nat → Nat → K) (c : Nat) :
    dot d (diffQuery i j) M c = M i c - M j c := by
  rw [← dot_unit hi M c, ← dot_unit hj M c]
  unfold dot; rw [← S_sub]
  exact S_congr (fun l _ => by unfold diffQuery; exact ring_eq [unit i l, unit j l, M l c])

/-- Part 2.2. For `r < m` the matrix `onesMatrix` defeats every per-coordinate code of rank `r`:
the 2-sparse query `e₀ - e₁` has true width zero and positive encoded width. -/
theorem coord_obstruction {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) (hm : r < m)
    (s : Nat → Nat → Bool) (hs : ∀ i, i < d → cnt m (s i) ≤ r) :
    ∃ u : Nat → K, Sparse d k u ∧ sup d m onesMatrix u = 0 ∧
      0 < code d m (keep s onesMatrix) (dropped m s onesMatrix) u := by
  refine ⟨diffQuery 0 1, Nat.le_trans (diffQuery_sparse d 0 1) hk, ?_, ?_⟩
  · exact sup_zero_iff.2 (fun c _ => by
      rw [dot_diff (by omega) (by omega)]; exact (ring_eq [] : (1 : K) - 1 = 0))
  · obtain ⟨c, hc, h1⟩ := cnt_lt (Nat.lt_of_le_of_lt (hs 0 (by omega)) hm)
    have h2 : (1 : K) ≤ dropped m s onesMatrix 0 := by
      have h3 := S_term (f := fun c => if s 0 c = true then (0 : K) else ab (onesMatrix 0 c))
        (fun c _ => by split; exact le_rfl'; exact ab_nn _) hc
      refine le_tr (le_eq ?_) h3
      show 1 = if s 0 c = true then (0 : K) else ab (onesMatrix 0 c)
      rw [ite_eq_right (by rw [h1]; decide)]; exact ab_one.symm
    have h3 := S_term (f := fun i => dropped m s (onesMatrix (K := K)) i * ab (diffQuery 0 1 i))
      (fun i _ => nn_mul (dropped_nn m s _ i) (ab_nn _)) (by omega : 0 < d)
    have h4 : ab (diffQuery (K := K) 0 1 0) = 1 := by
      have : diffQuery (K := K) 0 1 0 = 1 := by
        unfold diffQuery unit; rw [ite_eq_left rfl, ite_eq_right (by decide)]; exact ring_eq []
      rw [this, ab_one]
    have h5 : (1 : K) ≤ dropped m s onesMatrix 0 * ab (diffQuery (K := K) 0 1 0) := by
      rw [h4]; exact le_tr h2 (le_eq (ring_eq [dropped m s (onesMatrix (K := K)) 0]))
    exact lt_of_lt_of_le' one_pos' (le_tr h5 (le_tr h3
      (le_by (sup_nn d m (keep s onesMatrix) (diffQuery 0 1)) (by
        unfold code box
        exact ring_eq [sup d m (keep s onesMatrix) (diffQuery (K := K) 0 1),
          S d (fun i => dropped m s (onesMatrix (K := K)) i * ab (diffQuery 0 1 i))]))))

/-- Part 2.2 for shared subsets. -/
theorem sub_obstruction {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) (hm : r < m)
    (s : Nat → Bool) (hs : cnt m s ≤ r) :
    ∃ u : Nat → K, Sparse d k u ∧ sup d m onesMatrix u = 0 ∧
      0 < code d m (keep (fun _ => s) onesMatrix) (dropped m (fun _ => s) onesMatrix) u :=
  coord_obstruction hd hk hm (fun _ => s) (fun _ _ => hs)

/-- A positive encoded width on a zero-width `k`-sparse query rules out finite distortion. -/
theorem not_finite_of_witness {d m k r : Nat} {G H : Nat → Nat → K} {ρ : Nat → K}
    (h : ∃ u : Nat → K, Sparse d k u ∧ sup d m G u = 0 ∧ 0 < code d r H ρ u) :
    ¬ HasFiniteDistortion d m k r G H ρ := by
  rintro ⟨κ, _, h1⟩
  obtain ⟨u, h2, h3, h4⟩ := h
  have h5 := h1 u h2
  rw [h3] at h5
  exact h4 (le_tr h5 (le_eq (ring_eq [κ])))

theorem box_zero (d : Nat) (u : Nat → K) : box d (fun _ => 0) u = 0 :=
  S_zero (fun i _ => ring_eq [ab (u i)])

/-- With `r ≥ m` re-encoding is exact: enclosure and distortion `1` for all queries. -/
theorem reenc_exact {d m r : Nat} (h : m ≤ r) (G : Nat → Nat → K) :
    ∃ H ρ, Encloses d m r G H ρ ∧ ∀ u, code d r H ρ u = sup d m G u := by
  have h1 : ∀ u, code d r (fun i c => if c < m then G i c else 0) (fun _ => 0) u = sup d m G u := by
    intro u
    unfold code; rw [sup_pad h, box_zero]; exact ring_eq [sup d m G u]
  exact ⟨_, _, ⟨fun _ _ => le_rfl', fun u => le_eq (h1 u).symm⟩, h1⟩

/-- With `r ≥ m` the shared subset of all columns is exact. -/
theorem sub_exact {d m r : Nat} (h : m ≤ r) (G : Nat → Nat → K) :
    ∃ s : Nat → Bool, cnt m s ≤ r ∧
      ∀ u, code d m (keep (fun _ => s) G) (dropped m (fun _ => s) G) u = sup d m G u := by
  refine ⟨fun _ => true, Nat.le_trans (cnt_le _ _) h, fun u => ?_⟩
  have e1 : keep (fun _ _ => true) G = G := by
    funext i c; exact ite_eq_left rfl
  have e2 : dropped m (fun _ _ => true) G = fun _ => 0 := by
    funext i; exact S_zero (fun c _ => ite_eq_left rfl)
  rw [e1, e2]; unfold code; rw [box_zero]; exact ring_eq [sup d m G u]

theorem coord_exact {d m r : Nat} (h : m ≤ r) (G : Nat → Nat → K) :
    ∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt m (s i) ≤ r) ∧
      ∀ u, code d m (keep s G) (dropped m s G) u = sup d m G u := by
  obtain ⟨s, hs, h1⟩ := sub_exact (d := d) h G
  exact ⟨fun _ => s, fun _ _ => hs, h1⟩

theorem finite_of_exact {d m k r : Nat} {G H : Nat → Nat → K} {ρ : Nat → K}
    (h : ∀ u, code d r H ρ u = sup d m G u) : HasFiniteDistortion d m k r G H ρ :=
  ⟨1, le_rfl', fun u _ => by rw [h]; exact le_eq (ring_eq [sup d m G u])⟩

/-- Uniform threshold for per-coordinate condensation. -/
theorem ccoord_uniform_iff {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) :
    (∀ G : Nat → Nat → K, CCoord d m k r G) ↔ m ≤ r := by
  constructor
  · intro h
    rcases Nat.lt_or_ge r m with q | q
    · obtain ⟨s, hs, hF⟩ := h onesMatrix
      exact absurd hF (not_finite_of_witness (coord_obstruction hd hk q s hs))
    · exact q
  · intro h G
    obtain ⟨s, hs, h1⟩ := coord_exact (d := d) h G
    exact ⟨s, hs, finite_of_exact h1⟩

/-- Uniform threshold for shared-subset condensation. -/
theorem csub_uniform_iff {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) :
    (∀ G : Nat → Nat → K, CSub d m k r G) ↔ m ≤ r := by
  constructor
  · intro h
    exact (ccoord_uniform_iff (K := K) hd hk).1 (fun G => ccoord_of_csub (h G))
  · intro h G
    obtain ⟨s, hs, h1⟩ := sub_exact (d := d) h G
    exact ⟨s, hs, finite_of_exact h1⟩
end
end ZRC
