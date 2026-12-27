import ZonotopeRankCliff.Uniform
/-
Part 5.1: rank-1 containment `Z(G) ⊆ Z(h) + B(ρ)` is decided by finitely many pairwise inequalities.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

theorem sup_col (d : Nat) (h u : Nat → K) : sup d 1 (col h) u = ab (S d (fun i => h i * u i)) := by
  show 0 + ab (dot d u (col h) 0) = _
  have e : dot d u (col h) 0 = S d (fun i => h i * u i) := S_congr (fun i _ => CSemi.mul_comm _ _)
  rw [e]; exact ring_eq [ab (S d (fun i => h i * u i))]

theorem ab_unit (p i : Nat) : ab (unit (K := K) p i) = unit p i := by
  unfold unit; split
  · exact ab_one
  · exact ab_zero

theorem box_unit {d p : Nat} (hp : p < d) (ρ : Nat → K) : box d ρ (unit p) = ρ p := by
  unfold box
  rw [← S_pick_r hp ρ]
  exact S_congr (fun i _ => by rw [ab_unit]; rfl)

/-- Part 5.1. Exact one-dimensional Helly law for rank-1 containment. -/
theorem helly_iff {d m : Nat} (G : Nat → Nat → K) (h ρ : Nat → K) (hρ : ∀ i, i < d → 0 ≤ ρ i) :
    (∀ u : Nat → K, sup d m G u ≤ ab (S d (fun i => h i * u i)) + S d (fun i => ρ i * ab (u i))) ↔
      HellyCondition d m G h ρ := by
  constructor
  · intro H
    refine ⟨fun i hi => ?_, fun i j hi hj _ _ => ?_⟩
    · have h1 := H (unit i)
      rw [sup_unit hi] at h1
      have e1 : S d (fun l => h l * unit i l) = h i := S_pick_r hi h
      have e2 : S d (fun l => ρ l * ab (unit i l)) = ρ i := box_unit hi ρ
      rw [e1, e2] at h1; exact h1
    · have h1 := H (fun l => h j * unit i l - h i * unit j l)
      have e0 : ∀ M : Nat → Nat → K, ∀ c, dot d (fun l => h j * unit i l - h i * unit j l) M c =
          h j * M i c - h i * M j c := by
        intro M c
        rw [← dot_unit hi M c, ← dot_unit hj M c]
        unfold dot; rw [← S_mul, ← S_mul, ← S_sub]
        exact S_congr (fun l _ => ring_eq [h j, h i, unit i l, unit j l, M l c])
      have e1 : S d (fun l => h l * (h j * unit i l - h i * unit j l)) = 0 := by
        have h2 := e0 (col h) 0
        have e : dot d (fun l => h j * unit i l - h i * unit j l) (col h) 0 =
            S d (fun l => h l * (h j * unit i l - h i * unit j l)) :=
          S_congr (fun l _ => CSemi.mul_comm _ _)
        rw [← e, h2]; exact (ring_eq [h i, h j] : h j * h i - h i * h j = 0)
      have e2 : S d (fun l => ρ l * ab (h j * unit i l - h i * unit j l)) ≤
          ab (h j) * ρ i + ab (h i) * ρ j := by
        rw [← box_unit hi ρ, ← box_unit hj ρ]
        unfold box; rw [← S_mul, ← S_mul, ← S_add]
        refine S_le (fun l hl => ?_)
        have h3 := ab_sub (h j * unit i l) (h i * unit j l)
        rw [ab_mul, ab_mul] at h3
        refine le_tr (mul_le_l (hρ l hl) h3) (le_eq ?_)
        exact ring_eq [ρ l, ab (h j), ab (h i), ab (unit i l), ab (unit j l)]
      rw [e1, ab_zero] at h1
      have e3 : sup d m G (fun l => h j * unit i l - h i * unit j l) =
          S m (fun c => ab (h j * G i c - h i * G j c)) := S_congr (fun c _ => by rw [e0])
      rw [e3] at h1
      exact le_tr h1 (le_tr (add_le_add' le_rfl' e2) (le_eq (ring_eq [ab (h j), ab (h i), ρ i, ρ j])))
  · rintro ⟨H1, H2⟩ u
    let e : Nat → Bool := fun c => sg (dot d u G c)
    let x : Nat → K := fun i => pair m e (G i)
    have hx : sup d m G u = S d (fun i => u i * x i) := by
      show S m (fun c => ab (dot d u G c)) = _
      rw [← pair_sg]
      have e1 : S d (fun i => u i * x i) = S d (fun i => S m (fun c => bs (e c) * (u i * G i c))) :=
        S_congr (fun i _ => by
          show u i * S m _ = _
          rw [← S_mul]; exact S_congr (fun c _ => ring_eq [u i, bs (e c), G i c]))
      rw [e1, S_swap]
      exact S_congr (fun c _ => by rw [S_mul]; rfl)
    have hx1 : ∀ i, i < d → ab (x i) ≤ ab (h i) + ρ i := fun i hi => le_tr (ab_pair_le _ _ _) (H1 i hi)
    have hx2 : ∀ i j, i < d → j < d → h i ≠ 0 → h j ≠ 0 →
        ab (h j * x i - h i * x j) ≤ ab (h j) * ρ i + ab (h i) * ρ j := by
      intro i j hi hj hi0 hj0
      have e1 : h j * x i - h i * x j = pair m e (fun c => h j * G i c - h i * G j c) := by
        show h j * S m _ - h i * S m _ = _
        rw [← S_mul, ← S_mul, ← S_sub]
        exact S_congr (fun c _ => ring_eq [h j, h i, bs (e c), G i c, G j c])
      rw [e1]; exact le_tr (ab_pair_le _ _ _) (H2 i j hi hj hi0 hj0)
    let z : Nat → K := fun i => OField.inv (h i)
    have hz : ∀ i, h i ≠ 0 → h i * z i = 1 := fun i hi => mul_inv' hi
    have hza : ∀ i, h i ≠ 0 → ab (h i) * ab (z i) = 1 := fun i hi => by
      rw [← ab_mul, hz i hi, ab_one]
    -- the common point of the intervals `[x i / h i ± ρ i / |h i|]` and `[-1, 1]`
    obtain ⟨t, ht1, ht2⟩ := between (List.range (d + 1)) (fun i => i = d ∨ h i ≠ 0) (fun i => i = d ∨ h i ≠ 0)
      (fun _ => Decidable.em _) (fun _ => Decidable.em _)
      (fun i => if i = d then -1 else x i * z i - ρ i * ab (z i))
      (fun i => if i = d then 1 else x i * z i + ρ i * ab (z i)) (by
        intro i hi j hj hPi hPj
        have hi := List.mem_range.1 hi
        have hj := List.mem_range.1 hj
        rcases Decidable.em (i = d) with qi | qi <;> rcases Decidable.em (j = d) with qj | qj
        · rw [ite_eq_left qi, ite_eq_left qj]
          exact le_by (nn_add (one_nn (K := K)) one_nn) (ring_eq [])
        · rw [ite_eq_left qi, ite_eq_right qj]
          have hj0 := hPj.resolve_left qj
          have h1 := mul_le_r (ab_nn (z j)) (hx1 j (by omega))
          have h2 := neg_le_ab (x j * z j)
          rw [ab_mul] at h2
          have h3 := hza j hj0
          refine le_by (nn_add (sub_nn h1) (sub_nn h2)) ?_
          exact lc1 [x j, z j, ρ j, ab (x j), ab (z j), ab (h j)] (-1) h3
        · rw [ite_eq_right qi, ite_eq_left qj]
          have hi0 := hPi.resolve_left qi
          have h1 := mul_le_r (ab_nn (z i)) (hx1 i (by omega))
          have h2 := le_ab (x i * z i)
          rw [ab_mul] at h2
          have h3 := hza i hi0
          refine le_by (nn_add (sub_nn h1) (sub_nn h2)) ?_
          exact lc1 [x i, z i, ρ i, ab (x i), ab (z i), ab (h i)] (-1) h3
        · rw [ite_eq_right qi, ite_eq_right qj]
          have hi0 := hPi.resolve_left qi
          have hj0 := hPj.resolve_left qj
          have h1 := mul_le_r (nn_mul (ab_nn (z i)) (ab_nn (z j))) (hx2 i j (by omega) (by omega) hi0 hj0)
          have h2 := le_ab ((h j * x i - h i * x j) * (z i * z j))
          rw [ab_mul, ab_mul] at h2
          have h3 := hz i hi0
          have h4 := hz j hj0
          have h5 := hza i hi0
          have h6 := hza j hj0
          have e1 : (h j * x i - h i * x j) * (z i * z j) = x i * z i - x j * z j :=
            lc2 [h i, h j, x i, x j, z i, z j] (x i * z i) h4 (-(x j * z j)) h3
          have e2 : (ab (h j) * ρ i + ab (h i) * ρ j) * (ab (z i) * ab (z j)) =
              ρ i * ab (z i) + ρ j * ab (z j) :=
            lc2 [ab (h i), ab (h j), ρ i, ρ j, ab (z i), ab (z j)] (ρ i * ab (z i)) h6 (ρ j * ab (z j)) h5
          rw [e1] at h2; rw [e2] at h1
          refine le_by (nn_add (sub_nn h1) (sub_nn h2)) ?_
          exact ring_eq [x i, z i, x j, z j, ρ i, ρ j, ab (z i), ab (z j), ab (h j * x i - h i * x j)])
    have hd : d ∈ List.range (d + 1) := List.mem_range.2 (Nat.lt_succ_self d)
    have t1 := ht1 d hd (.inl rfl)
    have t2 := ht2 d hd (.inl rfl)
    rw [ite_eq_left rfl] at t1 t2
    have habt : ab t ≤ 1 := ab_le t2 (le_by (sub_nn t1) (ring_eq [t]))
    have hres : ∀ i, i < d → ab (x i - t * h i) ≤ ρ i := by
      intro i hi
      rcases Decidable.em (h i = 0) with q | q
      · have h1 := hx1 i hi
        rw [q, ab_zero] at h1
        have e1 : x i - t * h i = x i := by rw [q]; exact ring_eq [x i, t]
        rw [e1]; exact le_tr h1 (le_eq (ring_eq [ρ i]))
      · have hm : i ∈ List.range (d + 1) := List.mem_range.2 (by omega)
        have h1 := ht1 i hm (.inr q)
        have h2 := ht2 i hm (.inr q)
        rw [ite_eq_right (by omega)] at h1 h2
        have h3 : ab (x i * z i - t) ≤ ρ i * ab (z i) :=
          ab_le (le_by (sub_nn h1) (ring_eq [x i * z i, t, ρ i * ab (z i)]))
            (le_by (sub_nn h2) (ring_eq [x i * z i, t, ρ i * ab (z i)]))
        have h4 := mul_le_l (ab_nn (h i)) h3
        have e1 : h i * (x i * z i - t) = x i - t * h i := lc1 [h i, x i, z i, t] (x i) (hz i q)
        rw [← ab_mul, e1] at h4
        refine le_tr h4 (le_eq ?_)
        exact lc1 [ab (h i), ab (z i), ρ i] (ρ i) (hza i q)
    rw [hx]
    have e1 : S d (fun i => u i * x i) = t * S d (fun i => h i * u i) + S d (fun i => u i * (x i - t * h i)) := by
      rw [← S_mul, ← S_add]
      exact S_congr (fun i _ => ring_eq [u i, x i, t, h i])
    rw [e1]
    refine add_le_add' ?_ ?_
    · refine le_tr (le_ab _) ?_
      rw [ab_mul]
      exact le_tr (mul_le_r (ab_nn _) habt) (le_eq (ring_eq [ab (S d (fun i => h i * u i))]))
    · refine le_tr (le_ab _) (le_tr (ab_S _ _) (S_le (fun i hi => ?_)))
      rw [ab_mul]
      exact le_tr (mul_le_l (ab_nn _) (hres i hi)) (le_eq (CSemi.mul_comm _ _))

/-- The same law phrased with the enclosure predicate used in the other parts. -/
theorem encloses_iff_helly {d m : Nat} (G : Nat → Nat → K) (h ρ : Nat → K) (hρ : ∀ i, i < d → 0 ≤ ρ i) :
    Encloses d m 1 G (col h) ρ ↔ HellyCondition d m G h ρ := by
  rw [← helly_iff G h ρ hρ]
  constructor
  · intro H u
    have h1 := H.2 u
    unfold code at h1; rw [sup_col] at h1; exact h1
  · intro H
    refine ⟨hρ, fun u => ?_⟩
    unfold code; rw [sup_col]; exact H u
end
end ZRC
