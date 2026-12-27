import ZonotopeRankCliff.Attain
/-
Part 1: for one fixed matrix, the exact rank at which each compression class reaches finite
`k`-sparse distortion.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

theorem kernelSupport_iff_sup {d m k : Nat} {G : Nat → Nat → K} {i : Nat} :
    KernelSupport d m k G i ↔ ∃ u : Nat → K, Sparse d k u ∧ sup d m G u = 0 ∧ u i ≠ 0 :=
  ⟨fun ⟨u, h1, h2, h3⟩ => ⟨u, h1, sup_zero_iff.2 h2, h3⟩,
    fun ⟨u, h1, h2, h3⟩ => ⟨u, h1, sup_zero_iff.1 h2, h3⟩⟩

/-- Either `i` is in the kernel support or `|v i| τ ≤ h_G(v)` for some rational `τ > 0`. -/
theorem kernel_or_tau {d m k : Nat} (hk : 1 ≤ k) (G : Nat → Nat → K) {i : Nat} (hi : i < d) :
    KernelSupport d m k G i ∨
      ∃ τ : K, 0 < τ ∧ ∀ v, Sparse d k v → ab (v i) * τ ≤ sup d m G v := by
  obtain ⟨u, h1, h2, h3⟩ := tau_attained d m k hk G hi
  rcases Decidable.em (sup d m G u = 0) with h | h
  · exact .inl (kernelSupport_iff_sup.2 ⟨u, h1, h, by rw [h2]; exact one_ne⟩)
  · exact .inr ⟨_, lt_of_le_ne (sup_nn _ _ _ _) h, h3⟩

theorem not_kernel_of_tau {d m k : Nat} {G : Nat → Nat → K} {i : Nat} {τ : K} (h : 0 < τ)
    (h' : ∀ v, Sparse d k v → ab (v i) * τ ≤ sup d m G v) : ¬ KernelSupport d m k G i := by
  intro hk
  obtain ⟨u, h1, h2, h3⟩ := kernelSupport_iff_sup.1 hk
  have h4 := h' u h1
  rw [h2] at h4
  exact pos_mul (ab_pos h3) h h4

/-- The kernel support is a decidable set of rows. -/
theorem kernel_mask {d m k : Nat} (hk : 1 ≤ k) (G : Nat → Nat → K) :
    ∃ J : Nat → Bool, ∀ i, i < d → ((J i = true → KernelSupport d m k G i) ∧
      (J i = false → ∃ τ : K, 0 < τ ∧ ∀ v, Sparse d k v → ab (v i) * τ ≤ sup d m G v)) := by
  refine fin_choice (P := fun i b => (b = true → KernelSupport d m k G i) ∧
    (b = false → ∃ τ : K, 0 < τ ∧ ∀ v, Sparse d k v → ab (v i) * τ ≤ sup d m G v)) d (fun i hi => ?_)
  rcases kernel_or_tau (m := m) hk G hi with h | h
  · exact ⟨true, fun _ => h, fun h' => absurd h' (by decide)⟩
  · exact ⟨false, fun h' => absurd h' (by decide), fun _ => h⟩

theorem mask_true {d m k : Nat} {G : Nat → Nat → K} {J : Nat → Bool}
    (hJ : ∀ i, i < d → ((J i = true → KernelSupport d m k G i) ∧
      (J i = false → ∃ τ : K, 0 < τ ∧ ∀ v, Sparse d k v → ab (v i) * τ ≤ sup d m G v)))
    {i : Nat} (hi : i < d) (h : KernelSupport d m k G i) : J i = true := by
  cases q : J i with
  | true => rfl
  | false =>
    obtain ⟨τ, h1, h2⟩ := (hJ i hi).2 q
    exact absurd h (not_kernel_of_tau h1 h2)

/-- Finite distortion forces a zero remainder on every kernel-support row. -/
theorem rho_zero {d m k r : Nat} {G H : Nat → Nat → K} {ρ : Nat → K} (hρ : ∀ i, i < d → 0 ≤ ρ i)
    (h : HasFiniteDistortion d m k r G H ρ) {i : Nat} (hi : i < d) (hk : KernelSupport d m k G i) :
    ρ i = 0 := by
  obtain ⟨κ, _, h1⟩ := h
  obtain ⟨u, h2, h3, h4⟩ := kernelSupport_iff_sup.1 hk
  have h5 := h1 u h2
  rw [h3] at h5
  have h5 : code d r H ρ u ≤ 0 := le_tr h5 (le_eq (ring_eq [κ]))
  have h6 := right_zero (sup_nn _ _ _ _) (box_nn hρ u) h5
  have h7 := S_all_zero (f := fun i => ρ i * ab (u i)) (fun i hi => nn_mul (hρ i hi) (ab_nn _)) (le_eq h6) i hi
  rcases mul_eq_zero' h7 with h | h
  · exact h
  · exact absurd (ab_eq_zero h) h4

/-- A code whose remainder vanishes on the kernel support, and whose generators are controlled by
`h_G + box`, has finite distortion. -/
theorem finite_of {d m k r : Nat} {G H : Nat → Nat → K} {ρ : Nat → K} (hρ : ∀ i, i < d → 0 ≤ ρ i)
    (h : ∀ i, i < d → ρ i = 0 ∨ ∃ τ : K, 0 < τ ∧ ∀ v, Sparse d k v → ab (v i) * τ ≤ sup d m G v)
    {A : K} (hA : 0 ≤ A) (hH : ∀ u, sup d r H u ≤ A * (sup d m G u + box d ρ u)) :
    HasFiniteDistortion d m k r G H ρ := by
  obtain ⟨b, hb⟩ := fin_choice (P := fun i (b : K) => 0 ≤ b ∧ ∀ v, Sparse d k v →
    ρ i * ab (v i) ≤ b * sup d m G v) d (fun i hi => by
      rcases h i hi with h0 | ⟨τ, h1, h2⟩
      · exact ⟨0, le_rfl', fun v _ => le_eq (by rw [h0]; exact ring_eq [ab (v i), sup d m G v])⟩
      · have hi' := mul_inv' (ne_of_lt' h1)
        refine ⟨ρ i * OField.inv τ, nn_mul (hρ i hi) (le_of_lt' (inv_pos' h1)), fun v hv => ?_⟩
        have h3 := mul_le_l (nn_mul (hρ i hi) (le_of_lt' (inv_pos' h1))) (h2 v hv)
        refine le_tr (le_eq ?_) h3
        exact lc1 [ρ i, ab (v i), τ, OField.inv τ] (-(ρ i * ab (v i))) hi')
  let T := S d b
  have hT : 0 ≤ T := S_nn (fun i hi => (hb i hi).1)
  refine ⟨1 + (A + A * T + T), le_by (nn_add (nn_add hA (nn_mul hA hT)) hT) (ring_eq [A, T]),
    fun u hu => ?_⟩
  have h1 : box d ρ u ≤ T * sup d m G u := by
    show S d _ ≤ S d b * _
    rw [← S_mul_r]
    exact S_le (fun i hi => (hb i hi).2 u hu)
  have h2 := hH u
  have h3 := mul_le_l hA h1
  have h4 := sup_nn d m G u
  show sup d r H u + box d ρ u ≤ _
  exact le_by (nn_add (nn_add (nn_add (sub_nn h1) (sub_nn h2)) (sub_nn h3)) h4)
    (ring_eq [A, T, sup d m G u, box d ρ u, sup d r H u])

/-- Changing the rows by `E` changes the support function by at most the box of row norms of `E`. -/
theorem sup_perturb {d m : Nat} {M N E : Nat → Nat → K}
    (h : ∀ i, i < d → ∀ c, c < m → M i c = N i c + E i c) (u : Nat → K) :
    sup d m M u ≤ sup d m N u + box d (fun i => S m (fun c => ab (E i c))) u :=
  le_tr (sup_split (fun i hi c hc => by rw [h i hi c hc]; exact CSemi.mul_add _ _ _))
    (add_le_add' le_rfl' (sup_le_box _ _ _ _))

/-- Rows outside the mask replaced by zero. -/
def maskRows (J : Nat → Bool) (G : Nat → Nat → K) (i c : Nat) : K := if J i = true then G i c else 0

/-- Remainder that covers exactly the rows outside the mask. -/
def maskRho (m : Nat) (J : Nat → Bool) (G : Nat → Nat → K) (i : Nat) : K :=
  if J i = true then 0 else S m (fun c => ab (G i c))

theorem maskRho_nn (m : Nat) (J : Nat → Bool) (G : Nat → Nat → K) (i : Nat) : 0 ≤ maskRho m J G i := by
  unfold maskRho; split
  · exact le_rfl'
  · exact S_nn (fun _ _ => ab_nn _)

theorem mask_le (d m : Nat) (J : Nat → Bool) (G : Nat → Nat → K) (u : Nat → K) :
    sup d m G u ≤ sup d m (maskRows J G) u + box d (maskRho m J G) u ∧
    sup d m (maskRows J G) u ≤ sup d m G u + box d (maskRho m J G) u := by
  constructor
  · refine le_tr (sup_perturb (N := maskRows J G) (E := fun i c => if J i = true then 0 else G i c)
      (fun i _ c _ => ?_) u) (add_le_add' le_rfl' (le_eq (S_congr (fun i _ => ?_))))
    · unfold maskRows; split
      · exact ring_eq [G i c]
      · exact ring_eq [G i c]
    · show S m (fun c => ab (if J i = true then 0 else G i c)) * _ = maskRho m J G i * _
      unfold maskRho; split
      · rw [S_zero (fun _ _ => ab_zero)]
      · rfl
  · refine le_tr (sup_perturb (N := G) (E := fun i c => if J i = true then 0 else -G i c)
      (fun i _ c _ => ?_) u) (add_le_add' le_rfl' (le_eq (S_congr (fun i _ => ?_))))
    · unfold maskRows; split
      · exact ring_eq [G i c]
      · exact ring_eq [G i c]
    · show S m (fun c => ab (if J i = true then 0 else -G i c)) * _ = maskRho m J G i * _
      unfold maskRho; split
      · rw [S_zero (fun _ _ => ab_zero)]
      · rw [S_congr (fun c _ => ab_neg _)]

/-! ### Rank as factorisation and as dependence -/

theorem rowsDependent_of_rankLe {d m r : Nat} {I : Nat → Prop} {G : Nat → Nat → K}
    (h : RankLe d m r I G) : RowsDependent d m r I G := by
  obtain ⟨A, B, hAB⟩ := h
  intro p hp
  obtain ⟨y, hy, h1⟩ := dep r (fun s j => A (p s) j)
  refine ⟨y, hy, fun c hc => ?_⟩
  have e : S (r + 1) (fun s => y s * G (p s) c) =
      S (r + 1) (fun s => S r (fun j => y s * A (p s) j * B j c)) := S_congr (fun s hs => by
    have h2 := hp s (Nat.le_of_lt_succ hs)
    rw [hAB _ h2.1 h2.2 c hc, ← S_mul]
    exact S_congr (fun j _ => (CSemi.mul_assoc _ _ _).symm))
  rw [e, S_swap]
  exact S_zero (fun j hj => by rw [S_mul_r, h1 j hj]; exact ring_eq [B j c])

theorem rankLe_of_rowsDependent {d m r : Nat} {I : Nat → Prop} (hI : ∀ i, i < d → I i ∨ ¬ I i)
    {G : Nat → Nat → K} (h : RowsDependent d m r I G) : RankLe d m r I G := by
  obtain ⟨J, hJ⟩ := fin_choice (P := fun i b => (b = true ↔ I i)) d (fun i hi => by
    rcases hI i hi with q | q
    · exact ⟨true, fun _ => q, fun _ => rfl⟩
    · exact ⟨false, fun e => absurd e (by decide), fun e => absurd e q⟩)
  obtain ⟨B⟩ := rowBasis m J (maskRows J G) d (fun i _ hi c _ => ite_eq_right (by rw [hi]; decide))
  have hn : B.n ≤ r := B.le_of_dep (fun p hp => by
    obtain ⟨y, hy, h1⟩ := h p (fun s hs => ⟨(hp s hs).1, (hJ _ (hp s hs).1).1 (hp s hs).2⟩)
    refine ⟨y, hy, fun c hc => ?_⟩
    rw [← h1 c hc]
    exact S_congr (fun s hs => by unfold maskRows; rw [ite_eq_left (hp s (Nat.le_of_lt_succ hs)).2]))
  refine ⟨fun i j => if j < B.n then B.C i j else 0, fun j => maskRows J G (B.q j), fun i hi hIi c hc => ?_⟩
  have h1 := B.span i hi c hc
  have h2 : maskRows J G i c = G i c := ite_eq_left ((hJ i hi).2 hIi)
  rw [h2] at h1
  show G i c = S r (fun j => (if j < B.n then B.C i j else 0) * maskRows J G (B.q j) c)
  rw [h1, S_tail (f := fun j => (if j < B.n then B.C i j else 0) * maskRows J G (B.q j) c) hn
    (fun j hj _ => by rw [ite_eq_right (by omega)]; exact ring_eq [maskRows J G (B.q j) c])]
  exact S_congr (fun j hj => by rw [ite_eq_left hj])

/-- Factorisation rank and Gaussian (dependence) rank agree on decidable row sets. -/
theorem rankLe_iff_rowsDependent {d m r : Nat} {I : Nat → Prop} (hI : ∀ i, i < d → I i ∨ ¬ I i)
    {G : Nat → Nat → K} : RankLe d m r I G ↔ RowsDependent d m r I G :=
  ⟨rowsDependent_of_rankLe, rankLe_of_rowsDependent hI⟩

theorem kernelSupport_dec {d m k : Nat} (hk : 1 ≤ k) (G : Nat → Nat → K) (i : Nat) (hi : i < d) :
    KernelSupport d m k G i ∨ ¬ KernelSupport d m k G i :=
  (kernel_or_tau hk G hi).imp id (fun ⟨_, h1, h2⟩ => not_kernel_of_tau h1 h2)

/-! ### The three equivalences -/

/-- Forward half for re-encoding, in dependence form: `ker H_Iᵀ ⊆ ker G_Iᵀ`. -/
theorem dependent_of_rho_zero {d m r : Nat} {I : Nat → Prop} {G H : Nat → Nat → K} {ρ : Nat → K}
    (hE : Encloses d m r G H ρ) (hρ : ∀ i, i < d → I i → ρ i = 0) : RowsDependent d m r I G := by
  intro p hp
  obtain ⟨y, hy, h1⟩ := dep r (fun s j => H (p s) j)
  refine ⟨y, hy, fun c hc => ?_⟩
  let v : Nat → K := fun i => S (r + 1) (fun s => y s * unit (p s) i)
  have hps : ∀ s, s < r + 1 → p s < d := fun s hs => (hp s (Nat.le_of_lt_succ hs)).1
  have hH : sup d r H v = 0 := sup_zero_iff.2 (fun j hj => (dot_rows y p hps H j).trans (h1 j hj))
  have hB : box d ρ v = 0 := S_zero (fun i hi => by
    rcases Decidable.em (ρ i = 0) with h | h
    · rw [h]; exact ring_eq [ab (v i)]
    · have hv : v i = 0 := S_zero (fun s hs => by
        have hne : i ≠ p s := fun e => h (hρ i hi (e ▸ (hp s (Nat.le_of_lt_succ hs)).2))
        show y s * (if i = p s then 1 else 0) = 0
        rw [ite_eq_right hne]; exact ring_eq [y s])
      rw [hv, ab_zero]; exact ring_eq [ρ i])
  have h2 := hE.2 v
  unfold code at h2
  rw [hH, hB] at h2
  have h3 : sup d m G v = 0 :=
    OField.le_antisymm _ _ (le_tr h2 (le_eq (ring_eq []))) (sup_nn _ _ _ _)
  exact (dot_rows y p hps G c).symm.trans (sup_zero_iff.1 h3 c hc)

/-- Part 1.1. Rank-`r` re-encoding reaches finite `k`-sparse distortion iff `rank G_I ≤ r`. -/
theorem creenc_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → K) :
    CReenc d m k r G ↔ RankLe d m r (KernelSupport d m k G) G := by
  rw [rankLe_iff_rowsDependent (kernelSupport_dec hk G)]
  constructor
  · rintro ⟨H, ρ, hE, hF⟩
    exact dependent_of_rho_zero hE (fun i hi h => rho_zero hE.1 hF hi h)
  · intro h
    obtain ⟨J, hJ⟩ := kernel_mask (m := m) hk G
    obtain ⟨n, H, _, h1, h2, h3⟩ := auerbach d m J (maskRows J G)
      (fun i _ hi c _ => ite_eq_right (by rw [hi]; decide))
    have hn : n ≤ r := h3 r (fun p hp => by
      obtain ⟨y, hy, h4⟩ := h p (fun s hs => ⟨(hp s hs).1, (hJ _ (hp s hs).1).1 (hp s hs).2⟩)
      refine ⟨y, hy, fun c hc => ?_⟩
      rw [← h4 c hc]
      exact S_congr (fun s hs => by unfold maskRows; rw [ite_eq_left (hp s (Nat.le_of_lt_succ hs)).2]))
    refine ⟨fun i c => if c < n then H i c else 0, maskRho m J G,
      ⟨fun i _ => maskRho_nn m J G i, fun u => ?_⟩, ?_⟩
    · unfold code; rw [sup_pad hn]
      exact le_tr (mask_le d m J G u).1 (add_le_add' (h1 u) le_rfl')
    · refine finite_of (A := CSemi.nat n) (fun i _ => maskRho_nn m J G i) (fun i hi => ?_)
        (nat_nn n) (fun u => ?_)
      · cases q : J i with
        | true => exact .inl (ite_eq_left q)
        | false => exact .inr ((hJ i hi).2 q)
      · rw [sup_pad hn]
        exact le_tr (h2 u) (mul_le_l (nat_nn n) (mask_le d m J G u).2)

theorem dropped_nn (m : Nat) (s : Nat → Nat → Bool) (G : Nat → Nat → K) (i : Nat) : 0 ≤ dropped m s G i :=
  S_nn (fun c _ => by split; exact le_rfl'; exact ab_nn _)

/-- Subset codes always enclose, and never exceed `h_G + box`. -/
theorem keep_le (d m : Nat) (s : Nat → Nat → Bool) (G : Nat → Nat → K) (u : Nat → K) :
    sup d m G u ≤ code d m (keep s G) (dropped m s G) u ∧
    sup d m (keep s G) u ≤ sup d m G u + box d (dropped m s G) u := by
  constructor
  · refine le_tr (sup_perturb (N := keep s G) (E := fun i c => if s i c = true then 0 else G i c)
      (fun i _ c _ => ?_) u) (add_le_add' le_rfl' (le_eq (S_congr (fun i _ => ?_))))
    · unfold keep; split
      · exact ring_eq [G i c]
      · exact ring_eq [G i c]
    · refine congrArg (· * ab (u i)) (S_congr (fun c _ => ?_))
      show ab (if s i c = true then 0 else G i c) = if s i c = true then 0 else ab (G i c)
      split
      · exact ab_zero
      · rfl
  · refine le_tr (sup_perturb (N := G) (E := fun i c => if s i c = true then 0 else -G i c)
      (fun i _ c _ => ?_) u) (add_le_add' le_rfl' (le_eq (S_congr (fun i _ => ?_))))
    · unfold keep; split
      · exact ring_eq [G i c]
      · exact ring_eq [G i c]
    · refine congrArg (· * ab (u i)) (S_congr (fun c _ => ?_))
      show ab (if s i c = true then 0 else -G i c) = if s i c = true then 0 else ab (G i c)
      split
      · exact ab_zero
      · exact ab_neg _

theorem keep_encloses (d m : Nat) (s : Nat → Nat → Bool) (G : Nat → Nat → K) :
    Encloses d m m G (keep s G) (dropped m s G) :=
  ⟨fun i _ => dropped_nn m s G i, fun u => (keep_le d m s G u).1⟩

theorem dropped_zero {m : Nat} {s : Nat → Nat → Bool} {G : Nat → Nat → K} {i : Nat} :
    dropped m s G i = 0 ↔ ∀ c, c < m → G i c ≠ 0 → s i c = true := by
  constructor
  · intro h c hc hne
    have h1 := S_all_zero (f := fun c => if s i c = true then 0 else ab (G i c))
      (fun c _ => by split; exact le_rfl'; exact ab_nn _) (le_eq h) c hc
    rcases Decidable.em (s i c = true) with q | q
    · exact q
    · have h1 : (if s i c = true then 0 else ab (G i c)) = 0 := h1
      rw [ite_eq_right q] at h1; exact absurd (ab_eq_zero h1) hne
  · intro h
    refine S_zero (fun c hc => ?_)
    rcases Decidable.em (s i c = true) with q | q
    · exact ite_eq_left q
    · rw [ite_eq_right q]
      rcases Decidable.em (G i c = 0) with q' | q'
      · rw [q', ab_zero]
      · exact absurd (h c hc q') q

/-- A subset code has finite distortion iff it drops nothing on the kernel support. -/
theorem keep_finite_iff {d m k : Nat} (hk : 1 ≤ k) (s : Nat → Nat → Bool) (G : Nat → Nat → K) :
    HasFiniteDistortion d m k m G (keep s G) (dropped m s G) ↔
      ∀ i, i < d → KernelSupport d m k G i → ∀ c, c < m → G i c ≠ 0 → s i c = true := by
  constructor
  · intro h i hi hI
    exact dropped_zero.1 (rho_zero (fun i _ => dropped_nn m s G i) h hi hI)
  · intro h
    refine finite_of (A := 1) (fun i _ => dropped_nn m s G i) (fun i hi => ?_) one_nn (fun u => ?_)
    · rcases kernel_or_tau (m := m) hk G hi with q | q
      · exact .inl (dropped_zero.2 (h i hi q))
      · exact .inr q
    · exact le_tr (keep_le d m s G u).2 (le_eq (ring_eq [sup d m G u, box d (dropped m s G) u]))

/-- Part 1.2. Per-coordinate subset condensation: every kernel-support row has at most `r` nonzeros. -/
theorem ccoord_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → K) :
    CCoord d m k r G ↔ ∀ i, i < d → KernelSupport d m k G i → nnz m (G i) ≤ r := by
  constructor
  · rintro ⟨s, hs, hF⟩ i hi hI
    exact Nat.le_trans (cnt_mono (fun c hc h =>
      (keep_finite_iff hk s G).1 hF i hi hI c hc (of_decide_eq_true h))) (hs i hi)
  · intro h
    obtain ⟨J, hJ⟩ := kernel_mask (m := m) hk G
    refine ⟨fun i c => J i && decide (G i c ≠ 0), fun i hi => ?_, (keep_finite_iff hk _ G).2 ?_⟩
    · show cnt m (fun c => J i && decide (G i c ≠ 0)) ≤ r
      cases q : J i with
      | true => exact Nat.le_trans (cnt_mono (fun _ _ h => h)) (h i hi ((hJ i hi).1 q))
      | false =>
        have e : ∀ n, cnt n (fun c => false && decide (G i c ≠ 0)) = 0 := by
          intro n
          induction n with
          | zero => rfl
          | succ n ih => show cnt n _ + 0 = 0; omega
        show cnt m (fun c => false && decide (G i c ≠ 0)) ≤ r
        rw [e]; exact Nat.zero_le r
    · intro i hi hI c _ hne
      show (J i && decide (G i c ≠ 0)) = true
      rw [mask_true hJ hi hI, decide_eq_true hne]; rfl

/-- Part 1.3. Shared-subset condensation: `G_I` has at most `r` nonzero columns. -/
theorem csub_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → K) :
    CSub d m k r G ↔ NonzeroColsLe d m r (KernelSupport d m k G) G := by
  constructor
  · rintro ⟨s, hs, hF⟩
    exact ⟨s, hs, (keep_finite_iff hk (fun _ => s) G).1 hF⟩
  · rintro ⟨t, ht, h⟩
    exact ⟨t, ht, (keep_finite_iff hk (fun _ => t) G).2 h⟩

/-- Every shared-subset code is a per-coordinate code. -/
theorem ccoord_of_csub {d m k r : Nat} {G : Nat → Nat → K} (h : CSub d m k r G) : CCoord d m k r G := by
  obtain ⟨s, hs, hF⟩ := h
  exact ⟨fun _ => s, fun _ _ => hs, hF⟩
end
end ZRC
