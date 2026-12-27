import ZonotopeRankCliff.JdMinusId
/-
Theorem Z1-A, stated for the rational numbers `Q`. Every statement specialises a theorem that is
proved for an arbitrary ordered field with decidable order. Hypotheses such as `1 ≤ m` or `k ≤ d`
that a statement does not need are left out, so the statements are slightly stronger than asked.
-/
namespace ZRC.Z1A

/-! ### Anchors: what the symbols mean -/

/-- The order on `Q` is cross-multiplication of reduced fractions. -/
theorem q_le_iff (a b : Q) : a ≤ b ↔ a.num * (b.den : Int) ≤ b.num * (a.den : Int) := Iff.rfl

/-- Sums and products in `Q` are the usual fractions, normalised. -/
theorem q_arith (a b : Q) :
    a + b = Q.mk' (a.num * (b.den : Int) + b.num * (a.den : Int)) (a.den * b.den)
      (Nat.mul_pos a.den_pos b.den_pos) ∧
    a * b = Q.mk' (a.num * b.num) (a.den * b.den) (Nat.mul_pos a.den_pos b.den_pos) := ⟨rfl, rfl⟩

/-- `nceil d k` is the ceiling of `d / k`. -/
theorem nceil_spec {d k : Nat} (hk : 1 ≤ k) (l : Nat) : nceil d k ≤ l ↔ d ≤ l * k := by
  constructor
  · intro h
    have h1 := Nat.lt_mul_div_succ (d + k - 1) (Nat.lt_of_lt_of_le Nat.zero_lt_one hk)
    have h2 := Nat.mul_le_mul_right k h
    unfold nceil at h2
    rw [Nat.mul_add, Nat.mul_one, Nat.mul_comm k] at h1
    generalize (d + k - 1) / k * k = x at *
    omega
  · intro h
    rcases Nat.lt_or_ge l (nceil d k) with h1 | h1
    · exact absurd (nceil_mul_lt hk h1) (Nat.not_lt.2 h)
    · exact h1

/-! ### Part 1: which matrices have a finite code -/

/-- Re-encoding: finite distortion at rank `r` exactly when the rows in `I(G, k)` have rank at most `r`. -/
theorem part1_reenc_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    CReenc d m k r G ↔ RankLe d m r (KernelSupport d m k G) G := creenc_iff hk G

/-- The factorisation form of rank agrees with linear dependence of any `r + 1` rows. -/
theorem part1_rank_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    RankLe d m r (KernelSupport d m k G) G ↔ RowsDependent d m r (KernelSupport d m k G) G :=
  rankLe_iff_rowsDependent (kernelSupport_dec hk G)

/-- Per-coordinate subsets: every row in `I(G, k)` has at most `r` nonzero entries. -/
theorem part1_coord_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    CCoord d m k r G ↔ ∀ i, i < d → KernelSupport d m k G i → nnz m (G i) ≤ r := ccoord_iff hk G

/-- One shared subset: the rows in `I(G, k)` have at most `r` nonzero columns. -/
theorem part1_sub_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    CSub d m k r G ↔ NonzeroColsLe d m r (KernelSupport d m k G) G := csub_iff hk G

/-- Every subset code encloses, for any choice of kept columns (a shared subset is the constant choice). -/
theorem part1_subset_encloses (d m : Nat) (s : Nat → Nat → Bool) (G : Nat → Nat → Q) :
    Encloses d m m G (keep s G) (dropped m s G) := keep_encloses d m s G

/-! ### Part 2: the uniform cliff -/

/-- One `0/1` matrix defeats every rank-`r` re-encoding when `r < min(m, d - ⌈d/k⌉)`. -/
theorem part2_reenc_obstruction {d m k r : Nat} (hk : 2 ≤ k) (hr : r < min m (d - nceil d k))
    (H : Nat → Nat → Q) (ρ : Nat → Q) (hE : Encloses d m r (cliffMatrix r k) H ρ) :
    ∃ u : Nat → Q, Sparse d k u ∧ sup d m (cliffMatrix r k) u = 0 ∧ 0 < code d r H ρ u :=
  reenc_obstruction hk (Nat.lt_of_lt_of_le hr (Nat.min_le_left _ _))
    (Nat.lt_of_lt_of_le hr (Nat.min_le_right _ _)) H ρ hE

/-- The matrix with two rows of ones defeats every per-coordinate subset code of rank `r < m`. -/
theorem part2_coord_obstruction {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) (hm : r < m)
    (s : Nat → Nat → Bool) (hs : ∀ i, i < d → cnt m (s i) ≤ r) :
    ∃ u : Nat → Q, Sparse d k u ∧ sup d m onesMatrix u = 0 ∧
      0 < code d m (keep s onesMatrix) (dropped m s onesMatrix) u := coord_obstruction hd hk hm s hs

/-- The same matrix defeats every shared-subset code of rank `r < m`. -/
theorem part2_sub_obstruction {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) (hm : r < m)
    (s : Nat → Bool) (hs : cnt m s ≤ r) :
    ∃ u : Nat → Q, Sparse d k u ∧ sup d m onesMatrix u = 0 ∧
      0 < code d m (keep (fun _ => s) onesMatrix) (dropped m (fun _ => s) onesMatrix) u :=
  sub_obstruction hd hk hm s hs

/-- For `r ≥ m` all three classes contain an exact code. -/
theorem part2_exact {d m r : Nat} (h : m ≤ r) (G : Nat → Nat → Q) :
    (∃ H ρ, Encloses d m r G H ρ ∧ ∀ u, code d r H ρ u = sup d m G u) ∧
    (∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt m (s i) ≤ r) ∧
      ∀ u, code d m (keep s G) (dropped m s G) u = sup d m G u) ∧
    (∃ s : Nat → Bool, cnt m s ≤ r ∧
      ∀ u, code d m (keep (fun _ => s) G) (dropped m (fun _ => s) G) u = sup d m G u) :=
  ⟨reenc_exact h G, coord_exact h G, sub_exact h G⟩

/-- Exact rank thresholds that serve every matrix, for the three classes. -/
theorem part2_uniform_iff {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) :
    ((∀ G : Nat → Nat → Q, CReenc d m k r G) ↔ min m (d - nceil d k) ≤ r) ∧
    ((∀ G : Nat → Nat → Q, CCoord d m k r G) ↔ m ≤ r) ∧
    ((∀ G : Nat → Nat → Q, CSub d m k r G) ↔ m ≤ r) :=
  ⟨creenc_uniform_iff hk, ccoord_uniform_iff hd hk, csub_uniform_iff hd hk⟩

/-! ### Part 3: the uniform upper bound -/

/-- For `r ≥ R = d - n`, `n = ⌈d/k⌉`, every matrix has a rank-`r` code with distortion at most
`R + (R + 1)(2ⁿ - 2^(n - k))`. Subtraction on `Nat` stops at zero, so `n - k` is `max(0, n - k)`. -/
theorem part3_uniform_bound {d m k r : Nat} (hk : 1 ≤ k) (hr : d - nceil d k ≤ r) (G : Nat → Nat → Q) :
    ∃ H ρ, Encloses d m r G H ρ ∧ DistortionLe d m k r G H ρ
      (Q.ofNat ((d - nceil d k) +
        (d - nceil d k + 1) * (2 ^ nceil d k - 2 ^ (nceil d k - k)))) := uniform_bound hk hr G

/-- The simpler bound `R + (R + 1)(2ⁿ - 1)`. -/
theorem part3_simple_bound {d m k r : Nat} (hk : 1 ≤ k) (hr : d - nceil d k ≤ r) (G : Nat → Nat → Q) :
    ∃ H ρ, Encloses d m r G H ρ ∧ DistortionLe d m k r G H ρ
      (Q.ofNat ((d - nceil d k) + (d - nceil d k + 1) * (2 ^ nceil d k - 1))) :=
  uniform_bound_simple hk hr G

/-- The minimum `τᵢ` over `k`-sparse queries with `uᵢ = 1` is attained at a rational query. -/
theorem part3_tau_attained (d m k : Nat) (hk : 1 ≤ k) (G : Nat → Nat → Q) {i : Nat} (hi : i < d) :
    ∃ u : Nat → Q, Sparse d k u ∧ u i = 1 ∧
      ∀ v, Sparse d k v → ab (v i) * sup d m G u ≤ sup d m G v := tau_attained d m k hk G hi

/-- Rational maximal-determinant basis: `n ≤ |J|` generators enclose `Z(M)` within a factor `n`. -/
theorem part3_auerbach (d m : Nat) (J : Nat → Bool) (M : Nat → Nat → Q)
    (hJ : ∀ i, i < d → J i = false → ∀ c, c < m → M i c = 0) :
    ∃ (n : Nat) (H : Nat → Nat → Q), n ≤ cnt d J ∧
      (∀ u, sup d m M u ≤ sup d n H u) ∧
      (∀ u, sup d n H u ≤ CSemi.nat n * sup d m M u) ∧
      ∀ r, RowsDependent d m r (fun i => J i = true) M → n ≤ r := auerbach d m J M hJ

/-! ### Part 4: the planar constant is exactly two -/

/-- Every rank-1 enclosure of the padded diamond has ratio at least `2` at `(1, 1)` or `(1, -1)`. -/
theorem part4_diamond_lower {m : Nat} (hm : 2 ≤ m) (h ρ : Nat → Q)
    (hE : Encloses 2 m 1 diamond (col h) ρ) :
    ∃ b : Q, (b = 1 ∨ b = -1) ∧ sup 2 m diamond (vec2 1 b) = 2 ∧
      2 * sup 2 m diamond (vec2 1 b) ≤ code 2 1 (col h) ρ (vec2 1 b) := planar_lower hm h ρ hE

/-- The up-ray has a least element, it is rational, and it also lies in the down-ray. -/
theorem part4_betaU (m : Nat) (G : Nat → Nat → Q) (hN : 0 < width0 m G) :
    ∃ b, UpRay m G b ∧ (∀ b', UpRay m G b' → b ≤ b') ∧ DownRay m G b := betaU_exact m G hN

/-- Every planar matrix has a rank-1 code with distortion at most `2` on every query. -/
theorem part4_planar_upper (m : Nat) (G : Nat → Nat → Q) :
    ∃ h ρ, Encloses 2 m 1 G (col h) ρ ∧ ∀ u, code 2 1 (col h) ρ u ≤ 2 * sup 2 m G u :=
  planar_upper m G

/-- `2` is the best constant that serves every planar matrix with `m ≥ 2` columns. -/
theorem part4_constant_two {m : Nat} (hm : 2 ≤ m) (κ : Q) :
    (∀ G : Nat → Nat → Q, ∃ h ρ, Encloses 2 m 1 G (col h) ρ ∧
      ∀ u, code 2 1 (col h) ρ u ≤ κ * sup 2 m G u) ↔ 2 ≤ κ := by
  constructor
  · intro H
    obtain ⟨h, ρ, hE, hκ⟩ := H diamond
    obtain ⟨b, _, h2, h3⟩ := planar_lower hm h ρ hE
    have h4 := le_tr h3 (hκ _)
    rw [h2] at h4
    exact le_of_mul_le two_pos' (le_tr h4 (le_eq (CSemi.mul_comm _ _)))
  · intro hκ G
    obtain ⟨h, ρ, hE, h2⟩ := planar_upper m G
    exact ⟨h, ρ, hE, fun u => le_tr (h2 u) (mul_le_r (sup_nn 2 m G u) hκ)⟩

/-! ### Part 5: rank-1 containment and `J - I` -/

/-- Rank-1 containment on all queries is decided by one inequality per row and one per pair of rows. -/
theorem part5_helly_iff {d m : Nat} (G : Nat → Nat → Q) (h ρ : Nat → Q) (hρ : ∀ i, i < d → 0 ≤ ρ i) :
    (∀ u : Nat → Q, sup d m G u ≤ ab (S d (fun i => h i * u i)) + S d (fun i => ρ i * ab (u i))) ↔
      HellyCondition d m G h ρ := helly_iff G h ρ hρ

/-- `h = (d - 2) 𝟙`, `ρ = 𝟙` encloses `J - I` and is exact on every octagonal query. -/
theorem part5_jd_rank1 {d : Nat} (hd : 3 ≤ d) :
    Encloses d d 1 (JdMinusId (K := Q)) (col (jdGen d)) (fun _ => 1) ∧
    ∀ u : Nat → Q, Octagonal d u → code d 1 (col (jdGen d)) (fun _ => 1) u = sup d d JdMinusId u :=
  ⟨jd_rank1_encloses hd, jd_rank1_exact hd⟩

/-- Per-coordinate codes of rank `r < d` on `J - I`: distortion at least `d - r` on some `e_i - e_j`. -/
theorem part5_jd_coord_lower {d r : Nat} (hd : 2 ≤ d) (hr1 : 1 ≤ r) (hr : r < d) (s : Nat → Nat → Bool)
    (hs : ∀ i, i < d → cnt d (s i) ≤ r) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := Q)) (diffQuery i j) = 2 ∧
      Q.ofNat (d - r) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := Q))) (diffQuery i j) :=
  jd_coord_lower hd hr1 hr s hs

/-- The constant `d - r` is attained on all octagonal queries. -/
theorem part5_jd_coord_sharp {d r : Nat} (hr : r < d) :
    ∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt d (s i) ≤ r) ∧ ∀ u : Nat → Q, Octagonal d u →
      code d d (keep s JdMinusId) (dropped d s JdMinusId) u ≤ Q.ofNat (d - r) * sup d d JdMinusId u :=
  jd_coord_sharp hr

/-- Shared subsets of rank `1` on `J - I`: distortion at least `d - 1`. -/
theorem part5_jd_sub_lower_one {d : Nat} (hd : 2 ≤ d) (s : Nat → Bool) (hs : cnt d s ≤ 1) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := Q)) (diffQuery i j) = 2 ∧
      Q.ofNat (d - 1) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) (JdMinusId (K := Q)))
          (diffQuery i j) := jd_sub_lower_one hd s hs

/-- Shared subsets of rank `2 ≤ r < d` on `J - I`: distortion at least `d - r + 1`. -/
theorem part5_jd_sub_lower {d r : Nat} (hr2 : 2 ≤ r) (hr : r < d) (s : Nat → Bool) (hs : cnt d s ≤ r) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := Q)) (diffQuery i j) = 2 ∧
      Q.ofNat (d - r + 1) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) (JdMinusId (K := Q)))
          (diffQuery i j) := jd_sub_lower hr2 hr s hs

/-- Both shared-subset constants are attained on all octagonal queries. -/
theorem part5_jd_sub_sharp {d r : Nat} (hr : r < d) :
    ∃ s : Nat → Bool, cnt d s ≤ r ∧ ∀ u : Nat → Q, Octagonal d u →
      code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) JdMinusId) u ≤
        Q.ofNat (if r = 1 then d - 1 else d - r + 1) * sup d d JdMinusId u := jd_sub_sharp hr

/-- The bound `d - r + 1` fails for per-coordinate codes at every `2 ≤ r < d`. -/
theorem part5_coord_claim_refuted {d r : Nat} (hr2 : 2 ≤ r) (hr : r < d) :
    ¬ ∀ s : Nat → Nat → Bool, (∀ i, i < d → cnt d (s i) ≤ r) → ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧
      Q.ofNat (d - r + 1) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := Q))) (diffQuery i j) :=
  coord_claim_refuted hr2 hr
end ZRC.Z1A
