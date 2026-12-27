import ControlWaterbed.Complex
/-
Limits of feedback at each frequency and over a grid of frequencies: `S + T = 1`, exact averages of the sensitivity
over roots of unity, and the amplification that every attenuation forces.
-/
namespace ControlWaterbed
open Lean.Grind Std Cx

/-! ### One frequency -/

section OneFrequency
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- With `S = 1 / (1 + L)` and `T = L / (1 + L)`: `S + T = 1`. -/
theorem sensitivity_sum {R : Type} [CommRing R] {L S T : Cx R} (hS : S * (1 + L) = 1) (hT : T = L * S) : S + T = 1 := by grind

theorem re_le_of_normSq {S : Cx K} {s : K} (hs : 0 ≤ s) (h : normSq S ≤ s * s) : S.re ≤ s := by
  have h1 := ksq_nonneg S.im
  unfold normSq at h
  apply Std.not_lt.1
  intro h2
  have := kmul_pos (show 0 < S.re - s by grind) (show 0 < S.re + s by grind)
  grind

/-- **The trade-off at one frequency.** Upper bounds `s` for `|S|` and `t` for `|T|` add up to at least 1. -/
theorem sensitivity_tradeoff {S T : Cx K} (h : S + T = 1) {s t : K} (hs : 0 ≤ s) (ht : 0 ≤ t)
    (h1 : normSq S ≤ s * s) (h2 : normSq T ≤ t * t) : 1 ≤ s + t := by
  have h3 := re_le_of_normSq hs h1
  have h4 := re_le_of_normSq ht h2
  have h5 : S.re + T.re = 1 := by rw [← add_re, h]; rfl
  grind

/-- For `e <= 1/2` the two moduli are never both below `e`. -/
theorem no_double_attenuation {S T : Cx K} (h : S + T = 1) {e : K} (h0 : 0 ≤ e) (he : e + e ≤ 1) :
    ¬ (normSq S < e * e ∧ normSq T < e * e) := by
  rintro ⟨h1, h2⟩
  have h3 := sensitivity_tradeoff h h0 h0 (by grind) (by grind)
  have h4 : e + e = 1 := by grind
  have h5 : S.re + T.re = 1 := by rw [← add_re, h]; rfl
  have h6 := re_le_of_normSq h0 (show normSq S ≤ e * e by grind)
  have h7 := re_le_of_normSq h0 (show normSq T ≤ e * e by grind)
  have h8 : S.re = e := by grind
  have h9 := ksq_nonneg S.im
  unfold normSq at h1
  rw [h8] at h1
  grind

/-- The constant 1/2 is sharp: the loop value `L = 1` gives `|S| = |T| = 1/2`. -/
theorem half_is_sharp {e : K} (he : 1 < e + e) :
    ∃ L S T : Cx K, S * (1 + L) = 1 ∧ T = L * S ∧ normSq S < e * e ∧ normSq T < e * e := by
  have h1 := kmul_pos (show 0 < e + e - 1 by grind) (show 0 < e + e + 1 by grind)
  have h2 : normSq (ofK (1 / 2 : K)) < e * e := by unfold normSq ofK; grind
  refine ⟨1, ofK (1 / 2), ofK (1 / 2), ?_, by grind, h2, h2⟩
  ext
  · show 1 / 2 * ((1 : K) + 1) - 0 * (0 + 0) = 1; grind
  · show 1 / 2 * ((0 : K) + 0) + 0 * (1 + 1) = 0; grind

end OneFrequency

/-! ### A grid of frequencies -/

section Grid
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- `w` is a primitive root of unity of order `N`; the grid is `1, w, ..., w^(N-1)`. -/
structure Grid (w : Cx K) (N : Nat) : Prop where
  pos : 0 < N
  root : w ^ N = 1
  primitive : ∀ j, 0 < j → j < N → w ^ j ≠ 1

/-- The value at `u` of the response with samples `s 0, ..., s (M-1)`, where `u` stands for `1 / z`. -/
def response (s : Nat → K) (M : Nat) (u : Cx K) : Cx K := gsum (fun j => ofK (s j) * u ^ j) M

theorem count_pos {n : Nat} (h : 0 < n) : 0 < count K n := by
  have nonneg : ∀ k, 0 ≤ count K k := by
    intro k
    induction k with
    | zero => show (0 : K) ≤ 0; grind
    | succ k ih => show 0 ≤ count K k + 1; grind
  obtain ⟨k, rfl⟩ : ∃ k, n = k + 1 := ⟨n - 1, by omega⟩
  have := nonneg k
  show 0 < count K k + 1; grind

theorem telescope {R : Type} [CommRing R] (z : R) (n : Nat) : (1 - z) * gsum (fun k => z ^ k) n = 1 - z ^ n := by
  induction n with
  | zero => simp only [gsum, Semiring.pow_zero]; grind
  | succ n ih => simp only [gsum, Semiring.pow_succ]; grind

/-- The powers of a root of unity other than 1 add up to zero. -/
theorem root_sum {z : Cx K} {n : Nat} (h1 : z ≠ 1) (hn : z ^ n = 1) : gsum (fun k => z ^ k) n = 0 := by
  refine eq_zero_of_mul (a := 1 - z) (fun e => h1 (by grind)) ?_
  rw [telescope, hn]; grind

theorem grid_power_sum {w : Cx K} {N : Nat} (hw : Grid w N) (j : Nat) :
    gsum (fun k => (w ^ k) ^ j) N = if j % N = 0 then count (Cx K) N else 0 := by
  have h1 : ∀ k, (w ^ k) ^ j = (w ^ j) ^ k := fun k => by rw [← rpow_mul, ← rpow_mul, Nat.mul_comm]
  have h2 : w ^ j = w ^ (j % N) := by
    conv => lhs; rw [← Nat.div_add_mod j N]
    rw [rpow_add, rpow_mul, hw.root, rone_pow]; grind
  rw [gsum_congr fun k _ => h1 k]
  by_cases h : j % N = 0
  · rw [ite_eq_left h, h2, h, Semiring.pow_zero]
    unfold count
    exact gsum_congr fun k _ => rone_pow k
  · rw [ite_eq_right h]
    refine root_sum (fun e => ?_) ?_
    · rw [h2] at e
      exact hw.primitive _ (Nat.pos_of_ne_zero h) (Nat.mod_lt _ hw.pos) e
    · rw [← rpow_mul, Nat.mul_comm, rpow_mul, hw.root, rone_pow]

theorem ofK_gsum {R : Type} [CommRing R] (f : Nat → R) (n : Nat) : ofK (gsum f n) = gsum (fun k => ofK (f k)) n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [gsum, ofK_add, ih]

/-- **The exact average, with aliasing.** Over a grid of `N` points the values of a response of any length add up to
`N (s 0 + s N + s (2N) + ...)`. -/
theorem grid_sum {w : Cx K} {N : Nat} (hw : Grid w N) (s : Nat → K) (M : Nat) :
    gsum (fun k => response s M (w ^ k)) N = ofK (count K N * gsum (fun j => if j % N = 0 then s j else 0) M) := by
  unfold response
  rw [gsum_comm, ofK_mul, ofK_gsum, ← count_eq, ← gsum_mul_left]
  refine gsum_congr fun j _ => ?_
  rw [gsum_mul_left, grid_power_sum hw]
  by_cases h : j % N = 0
  · rw [ite_eq_left h, ite_eq_left h]; grind
  · rw [ite_eq_right h, ite_eq_right h]
    show _ = count (Cx K) N * (0 : Cx K); grind

/-- **Mean value.** For a response shorter than the grid the average is the first sample `s 0`, the value at
infinite `z`. -/
theorem grid_mean {w : Cx K} {N M : Nat} (hw : Grid w N) (s : Nat → K) (h0 : 0 < M) (hM : M ≤ N) :
    gsum (fun k => response s M (w ^ k)) N = ofK (count K N * s 0) := by
  rw [grid_sum hw]
  congr 2
  rw [← gsum_pick s h0]
  refine gsum_congr fun j hj => ?_
  by_cases h : j = 0
  · subst h; rw [ite_eq_left (Nat.zero_mod N), ite_eq_left rfl]
  · rw [ite_eq_right h, ite_eq_right (by rw [Nat.mod_eq_of_lt (by omega)]; exact h)]

theorem grid_unit {w : Cx K} {N : Nat} (hw : Grid w N) : normSq w = 1 := by
  refine kpow_eq_one (normSq_nonneg w) hw.pos ?_
  rw [← normSq_pow, hw.root]; show (1 : K) * 1 + 0 * 0 = 1; grind

/-- **Parseval.** For a response shorter than the grid the average of `|S|^2` is the sum of the squared samples. -/
theorem grid_parseval {w : Cx K} {N M : Nat} (hw : Grid w N) (s : Nat → K) (hM : M ≤ N) :
    gsum (fun k => normSq (response s M (w ^ k))) N = count K N * gsum (fun j => s j * s j) M := by
  have h1 : conj w * w = 1 := by
    have h2 := mul_conj w
    rw [grid_unit hw] at h2
    have h3 : (ofK 1 : Cx K) = 1 := rfl
    rw [h3] at h2; grind
  -- the mixed powers add up to N on the diagonal and to 0 elsewhere
  have cross : ∀ i j, i < M → j < M →
      gsum (fun k => (w ^ k) ^ i * conj (w ^ k) ^ j) N = if j = i then count (Cx K) N else 0 := by
    intro i j hi hj
    have h2 : ∀ k : Nat, (w ^ k) ^ i * conj (w ^ k) ^ j = (w ^ i * conj w ^ j) ^ k := by
      intro k
      rw [conj_pow, rmul_pow, ← rpow_mul, ← rpow_mul, ← rpow_mul, ← rpow_mul, Nat.mul_comm k i, Nat.mul_comm k j]
    rw [gsum_congr fun k _ => h2 k]
    have h3 : w ^ i * conj w ^ j * w ^ j = w ^ i := by
      have : conj w ^ j * w ^ j = 1 := by rw [← rmul_pow, h1, rone_pow]
      grind
    have h4 : ∀ n : Nat, w ^ n ≠ 0 := by
      intro n e
      have h5 : conj w ^ n * w ^ n = 1 := by rw [← rmul_pow, h1, rone_pow]
      rw [e] at h5
      have h6 : (0 : Cx K) = 1 := by grind
      have h7 : (0 : K) = 1 := congrArg Cx.re h6
      grind
    by_cases e : j = i
    · subst e
      have h5 : w ^ j * conj w ^ j = 1 := by rw [← rmul_pow]; rw [show w * conj w = 1 by grind, rone_pow]
      rw [ite_eq_left rfl, h5]
      unfold count
      exact gsum_congr fun k _ => rone_pow k
    · rw [ite_eq_right e]
      refine root_sum (fun h5 => ?_) ?_
      · rw [h5] at h3
        have h6 : w ^ j = w ^ i := by grind
        rcases Nat.lt_or_gt_of_ne e with hlt | hlt
        · obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le (Nat.le_of_lt hlt)
          rw [rpow_add] at h6
          have h7 := eq_zero_of_mul (h4 j) (show w ^ j * (w ^ d - 1) = 0 by grind)
          exact hw.primitive d (by omega) (by omega) (by grind)
        · obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le (Nat.le_of_lt hlt)
          rw [rpow_add] at h6
          have h7 := eq_zero_of_mul (h4 i) (show w ^ i * (w ^ d - 1) = 0 by grind)
          exact hw.primitive d (by omega) (by omega) (by grind)
      · have h6 : conj w ^ N = 1 := by
          rw [← conj_pow, hw.root]
          ext
          · rfl
          · show -(0 : K) = 0; grind
        rw [rmul_pow, ← rpow_mul, ← rpow_mul, Nat.mul_comm i, Nat.mul_comm j, rpow_mul, rpow_mul, hw.root, h6,
          rone_pow, rone_pow]; grind
  have h2 : ofK (gsum (fun k => normSq (response s M (w ^ k))) N)
      = ofK (count K N * gsum (fun j => s j * s j) M) := by
    have h3 : ∀ u : Cx K, ofK (normSq (response s M u))
        = gsum (fun i => gsum (fun j => ofK (s i) * ofK (s j) * (u ^ i * conj u ^ j)) M) M := by
      intro u
      rw [← mul_conj]
      unfold response
      rw [conj_gsum, gsum_mul]
      refine gsum_congr fun i _ => gsum_congr fun j _ => ?_
      rw [conj_mul, conj_ofK, conj_pow]; grind
    rw [ofK_gsum, gsum_congr fun k _ => h3 (w ^ k), gsum_comm, ofK_mul, ofK_gsum, ← count_eq, ← gsum_mul_left]
    refine gsum_congr fun i hi => ?_
    rw [gsum_comm]
    have h4 : ∀ j, j < M → gsum (fun k => ofK (s i) * ofK (s j) * ((w ^ k) ^ i * conj (w ^ k) ^ j)) N
        = if j = i then ofK (s i) * ofK (s j) * count (Cx K) N else 0 := by
      intro j hj
      rw [gsum_mul_left, cross i j hi hj]
      by_cases e : j = i
      · rw [ite_eq_left e, ite_eq_left e]
      · rw [ite_eq_right e, ite_eq_right e]; grind
    rw [gsum_congr h4, gsum_pick (fun j => ofK (s i) * ofK (s j) * count (Cx K) N) hi, ofK_mul]; grind
  exact congrArg Cx.re h2

theorem ksum_le {f g : Nat → K} {n : Nat} (h : ∀ k, k < n → f k ≤ g k) : gsum f n ≤ gsum g n := by
  induction n with
  | zero => show (0 : K) ≤ 0; grind
  | succ n ih => have := h n (by omega); have := ih fun k hk => h k (by omega); simp only [gsum]; grind

theorem ksum_lt {f g : Nat → K} {n j : Nat} (h : ∀ k, k < n → f k ≤ g k) (hj : j < n) (hl : f j < g j) :
    gsum f n < gsum g n := by
  induction n with
  | zero => omega
  | succ n ih =>
    simp only [gsum]
    by_cases e : j = n
    · subst e
      have := ksum_le fun k hk => h k (Nat.lt_succ_of_lt hk)
      grind
    · have := ih (fun k hk => h k (by omega)) (by omega)
      have := h n (by omega)
      grind

/-- **Any correction costs amplification.** If the sensitivity `1 + s 1 u + ...` is not constant, the average of
`|S|^2` over the grid exceeds 1, so some grid frequency is amplified. -/
theorem waterbed_mean_square {w : Cx K} {N M : Nat} (hw : Grid w N) {s : Nat → K} (h0 : s 0 = 1) (hM : M ≤ N)
    {j : Nat} (hj : 0 < j) (hjM : j < M) (hs : s j ≠ 0) :
    count K N < gsum (fun k => normSq (response s M (w ^ k))) N ∧
      ∃ k, k < N ∧ 1 < normSq (response s M (w ^ k)) := by
  have h1 : 1 < gsum (fun i => s i * s i) M := by
    have h2 := gsum_pick (fun i => s i * s i) (show 0 < M by omega)
    have h3 := ksum_lt (f := fun i => if i = 0 then s i * s i else 0) (g := fun i => s i * s i) (n := M) (j := j)
      (fun i _ => by
        have := ksq_nonneg (s i)
        by_cases e : i = 0
        · simp only [e, ite_eq_left]; grind
        · simp only [e, ite_false]; exact this) hjM (by
        simp only [show j ≠ 0 by omega, ite_false]; exact kne_zero_sq hs)
    rw [h2, h0] at h3
    grind
  have h2 : count K N < gsum (fun k => normSq (response s M (w ^ k))) N := by
    rw [grid_parseval hw s hM]
    have := kmul_pos (count_pos (K := K) hw.pos) (show 0 < gsum (fun i => s i * s i) M - 1 by grind)
    grind
  refine ⟨h2, Classical.byContradiction fun hn => ?_⟩
  have h3 := ksum_le (f := fun k => normSq (response s M (w ^ k))) (g := fun _ => (1 : K)) (n := N)
    fun k hk => Std.not_lt.1 fun e => hn ⟨k, hk, e⟩
  have h4 : gsum (fun _ => (1 : K)) N = count K N := rfl
  rw [h4] at h3
  grind

/-- The number of grid points in a band. -/
def bandCount (K : Type) [CommRing K] (band : Nat → Bool) (N : Nat) : K := gsum (fun k => if band k then 1 else 0) N

/-- **The discrete waterbed law.** Let `|S| <= e` on a band of `m` out of `N` grid points. Then some point outside
the band has `|S| >= R` for every `R` with `R (N - m) <= N - m e`, that is `R = 1 + m (1 - e) / (N - m)`. -/
theorem waterbed_band {w : Cx K} {N M : Nat} (hw : Grid w N) {s : Nat → K} (h0 : s 0 = 1) (hM0 : 0 < M) (hM : M ≤ N)
    {band : Nat → Bool} {e R : K} (he : 0 ≤ e)
    (hb : ∀ k, k < N → band k = true → normSq (response s M (w ^ k)) ≤ e * e)
    (hout : ∃ k, k < N ∧ band k = false) (hR0 : 0 ≤ R)
    (hR : R * (count K N - bandCount K band N) ≤ count K N - bandCount K band N * e) :
    ∃ k, k < N ∧ band k = false ∧ R * R ≤ normSq (response s M (w ^ k)) := by
  apply Classical.byContradiction
  intro hn
  have h1 : ∀ k, k < N → band k = false → (response s M (w ^ k)).re < R := by
    intro k hk hbk
    apply Std.not_le.1
    intro h2
    refine hn ⟨k, hk, hbk, ?_⟩
    have h3 := ksq_nonneg (response s M (w ^ k)).im
    have h4 := kmul_nonneg (show 0 ≤ (response s M (w ^ k)).re - R by grind)
      (show 0 ≤ (response s M (w ^ k)).re + R by grind)
    unfold normSq; grind
  obtain ⟨j, hj, hbj⟩ := hout
  have h2 := ksum_lt (f := fun k => (response s M (w ^ k)).re) (g := fun k => R + (e - R) * (if band k then 1 else 0))
    (n := N) (j := j) (fun k hk => by
      by_cases hbk : band k = true
      · simp only [hbk, ite_true]
        have := re_le_of_normSq he (hb k hk hbk); grind
      · have hf : band k = false := by simpa using hbk
        have := h1 k hk hf
        simp only [hf]; grind) hj (by
      have := h1 j hj hbj
      simp only [hbj]; grind)
  have h3 : gsum (fun k => (response s M (w ^ k)).re) N = count K N := by
    rw [← gsum_re, grid_mean hw s hM0 hM, h0]; show count K N * 1 = _; grind
  rw [h3, gsum_add, gsum_mul_left, gsum_const] at h2
  unfold bandCount at hR
  grind

/-- Attenuation on a nonempty band forces `|S| > 1` at some grid point outside it. -/
theorem waterbed {w : Cx K} {N M : Nat} (hw : Grid w N) {s : Nat → K} (h0 : s 0 = 1) (hM0 : 0 < M) (hM : M ≤ N)
    {band : Nat → Bool} {e : K} (he : 0 ≤ e) (he1 : e < 1)
    (hb : ∀ k, k < N → band k = true → normSq (response s M (w ^ k)) ≤ e * e)
    (hin : ∃ k, k < N ∧ band k = true) (hout : ∃ k, k < N ∧ band k = false) :
    ∃ k, k < N ∧ band k = false ∧ 1 < normSq (response s M (w ^ k)) := by
  obtain ⟨i, hi, hbi⟩ := hin
  obtain ⟨j, hj, hbj⟩ := id hout
  have m0 : 0 < bandCount K band N := by
    have h1 := ksum_lt (f := fun _ => (0 : K)) (g := fun k => if band k then 1 else 0) (n := N) (j := i)
      (fun k _ => by by_cases hk : band k = true <;> simp only [hk] <;> grind) hi (by simp only [hbi]; grind)
    rw [gsum_zero] at h1; exact h1
  have mN : bandCount K band N < count K N :=
    ksum_lt (f := fun k => if band k then (1 : K) else 0) (g := fun _ => 1) (n := N) (j := j)
      (fun k _ => by by_cases hk : band k = true <;> simp only [hk] <;> grind) hj (by simp only [hbj]; grind)
  generalize hm : bandCount K band N = m at *
  generalize hc : count K N = c at *
  have hd : 0 < c - m := by grind
  have hq : (c - m) * (1 / (c - m)) = 1 := by grind
  have hi0 : 0 < 1 / (c - m) := by
    apply Std.not_le.1
    intro h
    have := kmul_nonneg (show 0 ≤ c - m by grind) (show 0 ≤ -(1 / (c - m)) by grind)
    grind
  have h1 := kmul_pos (kmul_pos m0 (show 0 < 1 - e by grind)) hi0
  have h3 : (1 + m * (1 - e) * (1 / (c - m))) * (c - m) = c - m * e := by
    generalize 1 / (c - m) = i at *
    have : m * (1 - e) * ((c - m) * i) = m * (1 - e) := by rw [hq]; grind
    grind
  obtain ⟨k, hk, hbk, h2⟩ := waterbed_band hw h0 hM0 hM (R := 1 + m * (1 - e) * (1 / (c - m))) he hb hout (by grind)
    (by rw [hm, hc, h3]; exact Std.le_refl _)
  refine ⟨k, hk, hbk, ?_⟩
  generalize m * (1 - e) * (1 / (c - m)) = q at *
  have := kmul_pos h1 h1
  grind

/-- **The logarithmic law on grids of size `2^(m+1)`.** A sensitivity factor `1 - a / z`, where `a` is an open-loop
pole, has `|S|^2` values whose product over the grid is `(1 - a^N)^2`. For `|a| < 1` this tends to 1 with growing `N`,
for `|a| > 1` it grows without bound. -/
theorem open_loop_pole_law {R : Type} [CommRing R] {w : Cx R} {m : Nat} (hw : w ^ (2 ^ m) = -1) (a : R) :
    gprod (fun k => normSq (1 - ofK a * w ^ k)) (2 ^ (m + 1)) = (1 - a ^ (2 ^ (m + 1))) * (1 - a ^ (2 ^ (m + 1))) := by
  have h1 : ∀ n (f : Nat → Cx R), gprod (fun k => normSq (f k)) n = normSq (gprod f n) := by
    intro n f
    induction n with
    | zero => show (1 : R) = 1 * 1 + 0 * 0; grind
    | succ n ih => simp only [gprod, normSq_mul, ih]
  have h2 : ∀ n : Nat, (ofK a : Cx R) ^ n = ofK (a ^ n) := by
    intro n
    induction n with
    | zero => rw [Semiring.pow_zero, Semiring.pow_zero]; rfl
    | succ n ih => rw [Semiring.pow_succ, ih, Semiring.pow_succ, ofK_mul]
  rw [h1, grid_product m (ofK a) w hw, h2]
  show (1 - a ^ _) * (1 - a ^ _) + (0 - 0) * (0 - 0) = _
  grind

end Grid

/-- The grid of four frequencies lies in the rational complex numbers. -/
theorem grid_four : Grid (⟨0, 1⟩ : Cx Rat) 4 where
  pos := by decide
  root := by decide +kernel
  primitive := by
    intro j h0 h1
    have : j = 1 ∨ j = 2 ∨ j = 3 := by omega
    rcases this with rfl | rfl | rfl <;> decide +kernel

theorem count_four : count Rat 4 = 4 := by decide +kernel

end ControlWaterbed
