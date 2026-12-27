import ZonotopeRankCliff.Cliff
/-
Part 3: a uniform, condition-number-free rational construction at rank `d - ⌈d/k⌉`.
Greedy pivots, triangular elimination, then the Auerbach enclosure of the remaining rows.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

/-- Rank reached by the construction: `R = d - ⌈d/k⌉`. -/
def cliffRank (d k : Nat) : Nat := d - nceil d k

/-- The uniform bound `R + (R + 1)(2ⁿ - 2^{max(0, n-k)})`, `n = ⌈d/k⌉`
(natural subtraction `n - k` is already truncated at zero). -/
def kappa (d k : Nat) : Nat :=
  cliffRank d k + (cliffRank d k + 1) * (2 ^ nceil d k - 2 ^ (nceil d k - k))

/-- Indicator of the first `l` pivots. -/
def piv (p : Nat → Nat) : Nat → Nat → Bool
  | 0, _ => false
  | l + 1, j => piv p l j || decide (j = p l)

theorem piv_iff (p : Nat → Nat) : ∀ l j, piv p l j = true ↔ ∃ s, s < l ∧ p s = j
  | 0, j => ⟨fun h => absurd h (by decide : ¬ false = true), fun ⟨_, h, _⟩ => absurd h (Nat.not_lt_zero _)⟩
  | l + 1, j => by
    show (piv p l j || decide (j = p l)) = true ↔ _
    rw [Bool.or_eq_true, piv_iff p l j, decide_eq_true_eq]
    constructor
    · rintro (⟨s, h1, h2⟩ | h)
      · exact ⟨s, by omega, h2⟩
      · exact ⟨l, by omega, h.symm⟩
    · rintro ⟨s, h1, h2⟩
      rcases Decidable.em (s = l) with q | q
      · exact .inr (by rw [← h2, q])
      · exact .inl ⟨s, by omega, h2⟩

theorem piv_false_of_inj {p : Nat → Nat} {n l : Nat} (hl : l < n)
    (hinj : ∀ s, s < n → ∀ q, q < s → p q ≠ p s) : piv p l (p l) = false := by
  cases h : piv p l (p l) with
  | false => rfl
  | true =>
    obtain ⟨s, h1, h2⟩ := (piv_iff p l _).1 h
    exact absurd h2 (hinj l hl s h1)

/-- Reindex a sum over the pivots. -/
theorem S_piv {d n : Nat} {p : Nat → Nat} (hp : ∀ s, s < n → p s < d)
    (hinj : ∀ s, s < n → ∀ q, q < s → p q ≠ p s) (f : Nat → K) :
    ∀ l, l ≤ n → S d (fun j => if piv p l j = true then f j else 0) = S l (fun s => f (p s))
  | 0, _ => S_zero (fun j _ => ite_eq_right (by decide : ¬ false = true))
  | l + 1, hl => by
    show _ = S l (fun s => f (p s)) + f (p l)
    rw [← S_piv hp hinj f l (by omega), ← S_single (hp l (by omega)) (f (p l)), ← S_add]
    refine S_congr (fun j _ => ?_)
    show (if (piv p l j || decide (j = p l)) = true then f j else 0) = _
    rcases Decidable.em (j = p l) with q | q
    · rw [q, piv_false_of_inj (by omega) hinj, decide_eq_true rfl, ite_eq_left (by decide),
        ite_eq_right (by decide), ite_eq_left rfl]
      exact ring_eq [f (p l)]
    · rw [decide_eq_false q, Bool.or_false, ite_eq_right q]
      generalize (if piv p l j = true then f j else 0) = z
      exact ring_eq [z]

theorem cnt_piv {d n : Nat} {p : Nat → Nat} (hp : ∀ s, s < n → p s < d)
    (hinj : ∀ s, s < n → ∀ q, q < s → p q ≠ p s) (a : Nat → Bool) :
    ∀ l, l ≤ n → cnt l (fun s => a (p s)) = cnt d (fun j => piv p l j && a j)
  | 0, _ => by
    have h : ∀ e, cnt e (fun j => piv p 0 j && a j) = 0 := by
      intro e
      induction e with
      | zero => rfl
      | succ e ih => show cnt e _ + 0 = 0; rw [ih]
    rw [h]; rfl
  | l + 1, hl => by
    show cnt l (fun s => a (p s)) + (if a (p l) = true then 1 else 0) = _
    rw [cnt_piv hp hinj a l (by omega)]
    have hf := piv_false_of_inj (by omega : l < n) hinj
    have h : ∀ e, cnt e (fun j => piv p (l + 1) j && a j) = cnt e (fun j => piv p l j && a j) +
        (if p l < e ∧ a (p l) = true then 1 else 0) := by
      intro e
      induction e with
      | zero => rfl
      | succ e ih =>
        show cnt e _ + (if ((piv p l e || decide (e = p l)) && a e) = true then 1 else 0) =
          cnt e _ + (if (piv p l e && a e) = true then 1 else 0) + _
        rw [ih]
        rcases Decidable.em (e = p l) with q | q
        · rw [q, hf, decide_eq_true rfl]
          cases a (p l) <;> simp
        · rw [decide_eq_false q, Bool.or_false]
          have e1 : (p l < e + 1 ∧ a (p l) = true) ↔ (p l < e ∧ a (p l) = true) :=
            ⟨fun h => ⟨by omega, h.2⟩, fun h => ⟨by omega, h.2⟩⟩
          simp only [e1]; omega
    rw [h d]
    congr 1
    have := hp l (by omega)
    simp only [this, true_and]

/-- Greedy pivots: each pivot avoids the supports of the earlier minimal queries. -/
theorem pivots {d k n : Nat} (hn : ∀ l, l < n → l * k < d) (U : Nat → Nat → K)
    (hU : ∀ i, i < d → Sparse d k (U i)) : ∀ l, l ≤ n →
    ∃ p : Nat → Nat, (∀ s, s < l → p s < d) ∧ (∀ s, s < l → ∀ q, q < s → U (p q) (p s) = 0) ∧
      ∃ cov : Nat → Bool, cnt d cov ≤ l * k ∧ ∀ q, q < l → ∀ i, i < d → U (p q) i ≠ 0 → cov i = true
  | 0, _ => ⟨fun _ => 0, fun _ h => absurd h (Nat.not_lt_zero _), fun _ h => absurd h (Nat.not_lt_zero _),
      fun _ => false, by
        have h : ∀ e, cnt e (fun _ => false) = 0 := by
          intro e
          induction e with
          | zero => rfl
          | succ e ih => show cnt e _ + 0 = 0; rw [ih]
        rw [h]; exact Nat.zero_le _, fun _ h => absurd h (Nat.not_lt_zero _)⟩
  | l + 1, hl => by
    obtain ⟨p, h1, h2, cov, h3, h4⟩ := pivots hn U hU l (by omega)
    obtain ⟨i, hi, hci⟩ := cnt_lt (Nat.lt_of_le_of_lt h3 (hn l (by omega)))
    let p' : Nat → Nat := fun s => if s = l then i else p s
    have pl : p' l = i := ite_eq_left rfl
    have pn : ∀ s, s < l → p' s = p s := fun s hs => ite_eq_right (by omega)
    refine ⟨p', fun s hs => ?_, fun s hs q hq => ?_, fun j => cov j || decide (U i j ≠ 0), ?_, ?_⟩
    · rcases Decidable.em (s = l) with e | e
      · rw [e, pl]; exact hi
      · rw [pn s (by omega)]; exact h1 s (by omega)
    · rcases Decidable.em (s = l) with e | e
      · rw [e, pl, pn q (by omega)]
        rcases Decidable.em (U (p q) i = 0) with z | z
        · exact z
        · have h5 := h4 q (by omega) i hi z
          rw [hci] at h5; exact absurd h5 (by decide)
      · rw [pn s (by omega), pn q (by omega)]; exact h2 s (by omega) q hq
    · have h5 : cnt d (fun j => decide (U i j ≠ 0)) ≤ k := hU i hi
      have h6 := cnt_or d cov (fun j => decide (U i j ≠ 0))
      rw [Nat.add_mul, Nat.one_mul]; omega
    · intro q hq j hj hne
      rcases Decidable.em (q = l) with e | e
      · rw [e, pl] at hne
        show (cov j || decide (U i j ≠ 0)) = true
        rw [decide_eq_true hne, Bool.or_true]
      · rw [pn q (by omega)] at hne
        show (cov j || decide (U i j ≠ 0)) = true
        rw [h4 q (by omega) j hj hne]; rfl

theorem pow_sum : ∀ s : Nat, S s (fun q => (CSemi.nat (2 ^ q) : K)) + 1 = CSemi.nat (2 ^ s)
  | 0 => (ring_eq [] : (0 : K) + 1 = 1)
  | s + 1 => by
    have h := pow_sum s
    show S s (fun q => (CSemi.nat (2 ^ q) : K)) + CSemi.nat (2 ^ s) + 1 = _
    rw [Nat.pow_succ, Nat.mul_two, nat_add, ← h]
    exact ring_eq [S s (fun q => (CSemi.nat (2 ^ q) : K))]

/-- Triangular elimination. Every pivot row is a combination of non-pivot rows up to an `ℓ₁` error
of at most `2^q τ`. The case `τ = 0` is included and gives error zero. -/
theorem elimination {d m k n : Nat} {G : Nat → Nat → K} {U : Nat → Nat → K} {p : Nat → Nat}
    (hU1 : ∀ i, i < d → Sparse d k (U i)) (hU2 : ∀ i, i < d → U i i = 1)
    (hU3 : ∀ i, i < d → ∀ v, Sparse d k v → ab (v i) * sup d m G (U i) ≤ sup d m G v)
    (hp : ∀ s, s < n → p s < d) (hz : ∀ s, s < n → ∀ q, q < s → U (p q) (p s) = 0)
    (hinj : ∀ s, s < n → ∀ q, q < s → p q ≠ p s) :
    ∀ s, s ≤ n → ∃ M : Nat → Nat → K, ∀ q, q < s → (∀ j, piv p n j = true → M q j = 0) ∧
      S m (fun c => ab (G (p q) c - dot d (M q) G c)) ≤ CSemi.nat (2 ^ q) * sup d m G (U (p q))
  | 0, _ => ⟨fun _ _ => 0, fun q hq => absurd hq (Nat.not_lt_zero q)⟩
  | s + 1, hs => by
    obtain ⟨M, hM⟩ := elimination hU1 hU2 hU3 hp hz hinj s (by omega)
    let v := U (p s)
    let N : Nat → K := fun j => (if piv p n j = true then 0 else -v j) - S s (fun q => v (p q) * M q j)
    refine ⟨upd M s N, fun q hq => ?_⟩
    rcases Decidable.em (q = s) with e | e
    · subst e
      rw [upd_same]
      refine ⟨fun j hj => ?_, ?_⟩
      · show (if piv p n j = true then 0 else -v j) - S q (fun r => v (p r) * M r j) = 0
        rw [ite_eq_left hj, S_zero (fun r hr => by rw [(hM r hr).1 j hj]; exact ring_eq [v (p r)])]
        exact ring_eq []
      · -- the new residual is `Gᵀ v` minus earlier residuals
        have key : ∀ c, G (p q) c - dot d N G c =
            dot d v G c - S q (fun r => v (p r) * (G (p r) c - dot d (M r) G c)) := by
          intro c
          have e1 : dot d N G c = S d (fun j => (if piv p n j = true then 0 else -v j) * G j c) -
              S q (fun r => v (p r) * dot d (M r) G c) := by
            rw [← dot_sum]; unfold dot; rw [← S_sub]
            refine S_congr (fun j _ => ?_)
            show ((if piv p n j = true then 0 else -v j) - S q (fun r => v (p r) * M r j)) * G j c = _
            generalize (if piv p n j = true then 0 else -v j) = x
            exact ring_eq [x, S q (fun r => v (p r) * M r j), G j c]
          have e2 : dot d v G c = S n (fun r => v (p r) * G (p r) c) -
              S d (fun j => (if piv p n j = true then 0 else -v j) * G j c) := by
            rw [← S_piv hp hinj (fun j => v j * G j c) n (Nat.le_refl n)]
            unfold dot; rw [← S_sub]
            refine S_congr (fun j _ => ?_)
            split
            · exact ring_eq [v j, G j c]
            · exact ring_eq [v j, G j c]
          have e3 : S n (fun r => v (p r) * G (p r) c) = S q (fun r => v (p r) * G (p r) c) + G (p q) c := by
            rw [S_tail (R := q + 1) hs (fun r hr hrn => by
              have h0 : v (p r) = 0 := hz r hrn q (by omega)
              show v (p r) * G (p r) c = 0
              rw [h0]; exact ring_eq [G (p r) c])]
            show S q _ + v (p q) * G (p q) c = _
            have h1 : v (p q) = 1 := hU2 (p q) (hp q (by omega))
            rw [h1]; exact ring_eq [S q (fun r => v (p r) * G (p r) c), G (p q) c]
          have e4 : S q (fun r => v (p r) * (G (p r) c - dot d (M r) G c)) =
              S q (fun r => v (p r) * G (p r) c) - S q (fun r => v (p r) * dot d (M r) G c) := by
            rw [← S_sub]
            exact S_congr (fun r _ => ring_eq [v (p r), G (p r) c, dot d (M r) G c])
          rw [e1, e4, e2, e3]
          exact ring_eq [G (p q) c, S d (fun j => (if piv p n j = true then 0 else -v j) * G j c),
            S q (fun r => v (p r) * dot d (M r) G c), S q (fun r => v (p r) * G (p r) c)]
        have hv := hU1 (p q) (hp q (by omega))
        have h1 : S m (fun c => ab (G (p q) c - dot d N G c)) ≤ sup d m G v +
            S q (fun r => ab (v (p r)) * S m (fun c => ab (G (p r) c - dot d (M r) G c))) := by
          have e5 : S q (fun r => ab (v (p r)) * S m (fun c => ab (G (p r) c - dot d (M r) G c))) =
              S m (fun c => S q (fun r => ab (v (p r)) * ab (G (p r) c - dot d (M r) G c))) := by
            rw [← S_swap]; exact S_congr (fun r _ => (S_mul _ _ _).symm)
          rw [e5]; unfold sup; rw [← S_add]
          refine S_le (fun c _ => ?_)
          rw [key]
          refine le_tr (ab_sub _ _) (add_le_add' le_rfl' (le_tr (ab_S _ _) (S_le (fun r _ => ?_))))
          exact le_eq (ab_mul _ _)
        refine le_tr h1 ?_
        have h2 : S q (fun r => ab (v (p r)) * S m (fun c => ab (G (p r) c - dot d (M r) G c))) ≤
            S q (fun r => (CSemi.nat (2 ^ r) : K)) * sup d m G v := by
          rw [← S_mul_r]
          refine S_le (fun r hr => ?_)
          have h3 := mul_le_l (ab_nn (v (p r))) (hM r hr).2
          have h4 := mul_le_l (nat_nn (2 ^ r)) (hU3 (p r) (hp r (by omega)) v hv)
          refine le_tr h3 (le_tr (le_eq ?_) h4)
          generalize (CSemi.nat (2 ^ r) : K) = x
          exact ring_eq [x, ab (v (p r)), sup d m G (U (p r))]
        have h5 := pow_sum (K := K) q
        refine le_by (sub_nn h2) ?_
        rw [← h5]
        generalize S q (fun r => (CSemi.nat (2 ^ r) : K)) = x
        generalize S q (fun r => ab (v (p r)) * S m (fun c => ab (G (p r) c - dot d (M r) G c))) = y
        exact ring_eq [x, y, sup d m G v]
    · rw [upd_ne _ e]; exact hM q (by omega)

/-- Weight of the active pivots: at most `2ⁿ - 2^{n - count}`. -/
theorem active_weight (a : Nat → Bool) : ∀ n, ∃ P : Nat,
    S n (fun s => if a s = true then (CSemi.nat (2 ^ s) : K) else 0) = CSemi.nat P ∧
      P + 2 ^ (n - cnt n a) ≤ 2 ^ n
  | 0 => ⟨0, rfl, Nat.le_refl 1⟩
  | n + 1 => by
    obtain ⟨P, h1, h2⟩ := active_weight a n
    have hc := cnt_le n a
    show ∃ P : Nat, S n _ + (if a n = true then _ else 0) = CSemi.nat P ∧
      P + 2 ^ (n + 1 - (cnt n a + if a n = true then 1 else 0)) ≤ 2 ^ (n + 1)
    rw [h1, Nat.pow_succ]
    cases a n with
    | true =>
      refine ⟨P + 2 ^ n, ?_, ?_⟩
      · rw [ite_eq_left rfl, nat_add]
      · rw [ite_eq_left rfl]
        have e : n + 1 - (cnt n a + 1) = n - cnt n a := by omega
        rw [e]; omega
    | false =>
      refine ⟨P, ?_, ?_⟩
      · rw [ite_eq_right (by decide)]
        generalize (CSemi.nat P : K) = x
        exact ring_eq [x]
      · rw [ite_eq_right (by decide)]
        have e : n + 1 - (cnt n a + 0) = (n - cnt n a) + 1 := by omega
        rw [e, Nat.pow_succ]
        have : 2 ^ (n - cnt n a) ≤ 2 ^ n := Nat.pow_le_pow_right (by decide) (Nat.sub_le _ _)
        omega

theorem nceil_mul_lt {d k : Nat} (hk : 1 ≤ k) {l : Nat} (hl : l < nceil d k) : l * k < d := by
  have h1 := (Nat.le_div_iff_mul_le (by omega : 0 < k)).1 (show l + 1 ≤ (d + k - 1) / k from hl)
  rw [Nat.add_mul, Nat.one_mul] at h1; omega

theorem nceil_le {d k : Nat} (hk : 1 ≤ k) : nceil d k ≤ d := by
  rcases Nat.lt_or_ge d (nceil d k) with h | h
  · have h1 := nceil_mul_lt hk h
    have h2 : d * 1 ≤ d * k := Nat.mul_le_mul_left d hk
    omega
  · exact h

/-- Part 3. For every `d, m`, every `k ≥ 1`, every `r ≥ R = d - ⌈d/k⌉` and every matrix `G` there is a
rank-`r` code that encloses `Z(G)` exactly and has `k`-sparse distortion at most
`R + (R+1)(2ⁿ - 2^{max(0,n-k)})`. The bound does not involve `m` or the entries of `G`. -/
theorem uniform_bound {d m k r : Nat} (hk : 1 ≤ k) (hr : cliffRank d k ≤ r) (G : Nat → Nat → K) :
    ∃ H ρ, Encloses d m r G H ρ ∧ DistortionLe d m k r G H ρ (CSemi.nat (kappa d k)) := by
  let n := nceil d k
  obtain ⟨U, hU⟩ := fin_choice (P := fun i (u : Nat → K) => Sparse d k u ∧ u i = 1 ∧
    ∀ v, Sparse d k v → ab (v i) * sup d m G u ≤ sup d m G v) d (fun i hi => tau_attained d m k hk G hi)
  obtain ⟨p, hp, hz, -⟩ := pivots (n := n) (fun l hl => nceil_mul_lt hk hl) U
    (fun i hi => (hU i hi).1) n (Nat.le_refl n)
  have hinj : ∀ s, s < n → ∀ q, q < s → p q ≠ p s := fun s hs q hq e => by
    have h1 := hz s hs q hq
    rw [e, (hU _ (hp s hs)).2.1] at h1; exact one_ne h1
  obtain ⟨M, hM⟩ := elimination (n := n) (fun i hi => (hU i hi).1) (fun i hi => (hU i hi).2.1)
    (fun i hi => (hU i hi).2.2) hp hz hinj n (Nat.le_refl n)
  let J : Nat → Bool := fun j => !piv p n j
  obtain ⟨r', H', h1, h2, h3, _⟩ := auerbach d m J (maskRows J G)
    (fun i _ hi c _ => ite_eq_right (by rw [hi]; decide))
  have hr' : r' ≤ cliffRank d k := by
    have e1 := cnt_piv hp hinj (fun _ => true) n (Nat.le_refl n)
    have e2 : cnt n (fun _ => true) = n := by
      have h : ∀ e, cnt e (fun _ => true) = e := by
        intro e
        induction e with
        | zero => rfl
        | succ e ih => show cnt e _ + 1 = _; rw [ih]
      exact h n
    have e3 : cnt d (fun j => piv p n j && true) ≤ cnt d (piv p n) :=
      cnt_mono (fun j _ h => by rw [Bool.and_true] at h; exact h)
    have e4 := cnt_compl d (piv p n)
    have h1 : r' ≤ cnt d (fun j => !piv p n j) := h1
    show r' ≤ d - n
    rw [← e1, e2] at e3; omega
  let err : Nat → Nat → K := fun s c => G (p s) c - dot d (M s) G c
  let E : Nat → K := fun s => S m (fun c => ab (err s c))
  have hE : ∀ s, 0 ≤ E s := fun s => S_nn (fun _ _ => ab_nn _)
  let H : Nat → Nat → K := fun i j => (if piv p n i = true then 0 else H' i j) +
    S n (fun s => unit (p s) i * dot d (M s) H' j)
  let ρ : Nat → K := fun i => S n (fun s => unit (p s) i * E s)
  -- the query seen by the non-pivot rows
  let w : (Nat → K) → Nat → K := fun u l => (if piv p n l = true then 0 else u l) +
    S n (fun s => u (p s) * M s l)
  have hw : ∀ u l, piv p n l = true → w u l = 0 := by
    intro u l hl
    show (if piv p n l = true then 0 else u l) + S n (fun s => u (p s) * M s l) = 0
    rw [ite_eq_left hl, S_zero (fun s hs => by rw [(hM s hs).1 l hl]; exact ring_eq [u (p s)])]
    exact ring_eq []
  have dot_w : ∀ (u : Nat → K) (A : Nat → Nat → K) c, dot d (w u) A c =
      S d (fun i => if piv p n i = true then 0 else u i * A i c) + S n (fun s => u (p s) * dot d (M s) A c) := by
    intro u A c
    rw [← dot_sum]; unfold dot; rw [← S_add]
    refine S_congr (fun i _ => ?_)
    show ((if piv p n i = true then 0 else u i) + S n (fun s => u (p s) * M s i)) * A i c = _
    split
    · exact ring_eq [S n (fun s => u (p s) * M s i), A i c]
    · exact ring_eq [u i, S n (fun s => u (p s) * M s i), A i c]
  have pick : ∀ (u f : Nat → K), S d (fun i => u i * S n (fun s => unit (p s) i * f s)) =
      S n (fun s => u (p s) * f s) := by
    intro u f
    have e1 : S d (fun i => u i * S n (fun s => unit (p s) i * f s)) =
        S d (fun i => S n (fun s => unit (p s) i * (u i * f s))) := S_congr (fun i _ => by
      rw [← S_mul]; exact S_congr (fun s _ => ring_eq [u i, unit (p s) i, f s]))
    rw [e1, S_swap]
    exact S_congr (fun s hs => S_pick (hp s hs) (fun i => u i * f s))
  have hH : ∀ u, sup d r' H u = sup d r' H' (w u) := by
    intro u
    refine sup_congr_dot (fun j _ => ?_)
    rw [dot_w, ← pick u (fun s => dot d (M s) H' j)]
    unfold dot; rw [← S_add]
    refine S_congr (fun i _ => ?_)
    show u i * ((if piv p n i = true then 0 else H' i j) + S n (fun s => unit (p s) i * dot d (M s) H' j)) =
      (if piv p n i = true then 0 else u i * H' i j) + u i * S n (fun s => unit (p s) i * dot d (M s) H' j)
    split
    · exact ring_eq [u i, S n (fun s => unit (p s) i * dot d (M s) H' j)]
    · exact ring_eq [u i, H' i j, S n (fun s => unit (p s) i * dot d (M s) H' j)]
  let B : (Nat → K) → K := fun u => S n (fun s => ab (u (p s)) * E s)
  have hbox : ∀ u, box d ρ u = B u := by
    intro u
    show _ = S n (fun s => ab (u (p s)) * E s)
    rw [← pick (fun i => ab (u i)) E]
    exact S_congr (fun i _ => CSemi.mul_comm _ _)
  -- `Gᵀ u` and `G'ᵀ w` differ by the pivot residuals
  have hG : ∀ u c, dot d u G c = dot d (w u) (maskRows J G) c + S n (fun s => u (p s) * err s c) := by
    intro u c
    have e1 : dot d (w u) (maskRows J G) c = dot d (w u) G c := S_congr (fun i _ => by
      show w u i * (if (!piv p n i) = true then G i c else 0) = _
      cases h : piv p n i with
      | true => rw [hw u i h]; exact (ring_eq [G i c] : 0 * 0 = 0 * G i c)
      | false => rw [ite_eq_left (by decide)])
    have e2 : dot d u G c = S d (fun i => if piv p n i = true then 0 else u i * G i c) +
        S n (fun s => u (p s) * G (p s) c) := by
      rw [← S_piv hp hinj (fun j => u j * G j c) n (Nat.le_refl n)]
      unfold dot; rw [← S_add]
      refine S_congr (fun i _ => ?_)
      split
      · exact ring_eq [u i, G i c]
      · exact ring_eq [u i, G i c]
    have e3 : S n (fun s => u (p s) * err s c) = S n (fun s => u (p s) * G (p s) c) -
        S n (fun s => u (p s) * dot d (M s) G c) := by
      rw [← S_sub]
      exact S_congr (fun s _ => ring_eq [u (p s), G (p s) c, dot d (M s) G c])
    rw [e1, dot_w, e2, e3]
    exact ring_eq [S d (fun i => if piv p n i = true then 0 else u i * G i c),
      S n (fun s => u (p s) * G (p s) c), S n (fun s => u (p s) * dot d (M s) G c)]
  have hres : ∀ u, S m (fun c => ab (S n (fun s => u (p s) * err s c))) ≤ B u := by
    intro u
    have e : B u = S m (fun c => S n (fun s => ab (u (p s)) * ab (err s c))) := by
      rw [← S_swap]; exact S_congr (fun s _ => (S_mul _ _ _).symm)
    rw [e]
    exact S_le (fun c _ => le_tr (ab_S _ _) (S_le (fun s _ => le_eq (ab_mul _ _))))
  have hle1 : ∀ u, sup d m G u ≤ sup d m (maskRows J G) (w u) + B u := by
    intro u
    refine le_tr ?_ (add_le_add' le_rfl' (hres u))
    unfold sup; rw [← S_add]
    exact S_le (fun c _ => by rw [hG u c]; exact ab_add _ _)
  have hle2 : ∀ u, sup d m (maskRows J G) (w u) ≤ sup d m G u + B u := by
    intro u
    refine le_tr ?_ (add_le_add' le_rfl' (hres u))
    unfold sup; rw [← S_add]
    refine S_le (fun c _ => ?_)
    have e : dot d (w u) (maskRows J G) c = dot d u G c - S n (fun s => u (p s) * err s c) := by
      rw [hG u c]
      exact ring_eq [dot d (w u) (maskRows J G) c, S n (fun s => u (p s) * err s c)]
    rw [e]; exact ab_sub _ _
  have hrr : r' ≤ r := Nat.le_trans hr' hr
  refine ⟨fun i c => if c < r' then H i c else 0, ρ, ⟨fun i _ => S_nn (fun s _ => nn_mul (by
    unfold unit; split; exact one_nn; exact le_rfl') (hE s)), fun u => ?_⟩, fun u hu => ?_⟩
  · unfold code; rw [sup_pad hrr, hH, hbox]
    exact le_tr (hle1 u) (add_le_add' (h2 (w u)) le_rfl')
  · unfold code; rw [sup_pad hrr, hH, hbox]
    let a : Nat → Bool := fun s => decide (u (p s) ≠ 0)
    obtain ⟨P, hP1, hP2⟩ := active_weight (K := K) a n
    have hB : B u ≤ CSemi.nat P * sup d m G u := by
      rw [← hP1, ← S_mul_r]
      refine S_le (fun s hs => ?_)
      rcases Decidable.em (u (p s) = 0) with q | q
      · rw [q, ab_zero, ite_eq_right (by show ¬ decide (u (p s) ≠ 0) = true; rw [q]; simp)]
        exact le_eq (ring_eq [E s, sup d m G u])
      · rw [ite_eq_left (decide_eq_true q : a s = true)]
        have h4 := mul_le_l (ab_nn (u (p s))) (hM s hs).2
        have h5 := mul_le_l (nat_nn (2 ^ s)) ((hU (p s) (hp s hs)).2.2 u hu)
        refine le_tr h4 (le_tr (le_eq ?_) h5)
        generalize (CSemi.nat (2 ^ s) : K) = x
        exact ring_eq [x, ab (u (p s)), sup d m G (U (p s))]
    have hcnt : cnt n a ≤ k := by
      have e1 := cnt_piv hp hinj (fun j => decide (u j ≠ 0)) n (Nat.le_refl n)
      refine Nat.le_trans (Nat.le_of_eq e1) (Nat.le_trans (cnt_mono (fun j _ h => ?_)) hu)
      have h : (piv p n j && decide (u j ≠ 0)) = true := h
      rw [Bool.and_eq_true] at h; exact h.2
    have hPle : P ≤ 2 ^ n - 2 ^ (n - k) := by
      have : 2 ^ (n - k) ≤ 2 ^ (n - cnt n a) := Nat.pow_le_pow_right (by decide) (by omega)
      omega
    have h4 := h3 (w u)
    have h5 := mul_le_l (nat_nn r') (hle2 u)
    have hs := sup_nn d m G u
    have hBn : 0 ≤ B u := S_nn (fun s _ => nn_mul (ab_nn _) (hE s))
    have h6 : (CSemi.nat r' : K) ≤ CSemi.nat (cliffRank d k) := nat_le hr'
    have h7 : (CSemi.nat P : K) ≤ CSemi.nat (2 ^ n - 2 ^ (n - k)) := nat_le hPle
    show _ ≤ CSemi.nat (cliffRank d k + (cliffRank d k + 1) * (2 ^ n - 2 ^ (n - k))) * _
    rw [nat_add, nat_mul, nat_add]
    have h8 := mul_le_r (nn_add hs hBn) h6
    have h9 := mul_le_l (nn_add (nat_nn (K := K) (cliffRank d k)) one_nn) (le_tr hB (mul_le_r hs h7))
    generalize (CSemi.nat r' : K) = x at *
    generalize (CSemi.nat (cliffRank d k) : K) = y at *
    generalize (CSemi.nat (2 ^ n - 2 ^ (n - k)) : K) = z at *
    refine le_by (nn_add (nn_add (nn_add (sub_nn h4) (sub_nn h5)) (sub_nn h8)) (sub_nn h9)) ?_
    exact ring_eq [x, y, z, sup d r' H' (w u), sup d m (maskRows J G) (w u), sup d m G u, B u]

/-- The cleaner, weaker bound `R + (R+1)(2ⁿ - 1)`. -/
theorem kappa_le (d k : Nat) :
    kappa d k ≤ cliffRank d k + (cliffRank d k + 1) * (2 ^ nceil d k - 1) := by
  have h : 1 ≤ 2 ^ (nceil d k - k) := Nat.one_le_two_pow
  exact Nat.add_le_add_left (Nat.mul_le_mul_left _ (by omega)) _

theorem uniform_bound_simple {d m k r : Nat} (hk : 1 ≤ k) (hr : cliffRank d k ≤ r) (G : Nat → Nat → K) :
    ∃ H ρ, Encloses d m r G H ρ ∧ DistortionLe d m k r G H ρ
      (CSemi.nat (cliffRank d k + (cliffRank d k + 1) * (2 ^ nceil d k - 1))) := by
  obtain ⟨H, ρ, h1, h2⟩ := uniform_bound (m := m) hk hr G
  exact ⟨H, ρ, h1, fun u hu => le_tr (h2 u hu) (mul_le_r (sup_nn _ _ _ _) (nat_le (kappa_le d k)))⟩

/-- The cliff is sharp: every matrix has a finite-distortion rank-`r` re-encoding iff
`r ≥ min m (d - ⌈d/k⌉)`. -/
theorem creenc_uniform_iff {d m k r : Nat} (hk : 2 ≤ k) :
    (∀ G : Nat → Nat → K, CReenc d m k r G) ↔ min m (cliffRank d k) ≤ r := by
  constructor
  · intro h
    rcases Nat.lt_or_ge r (min m (cliffRank d k)) with q | q
    · obtain ⟨H, ρ, hE, hF⟩ := h (cliffMatrix r k)
      exact absurd hF (not_finite_of_witness (reenc_obstruction hk
        (Nat.lt_of_lt_of_le q (Nat.min_le_left _ _)) (Nat.lt_of_lt_of_le q (Nat.min_le_right _ _)) H ρ hE))
    · exact q
  · intro h G
    rcases Nat.lt_or_ge r m with q | q
    · have hr : cliffRank d k ≤ r := by omega
      obtain ⟨H, ρ, hE, hD⟩ := uniform_bound (m := m) (by omega : 1 ≤ k) hr G
      refine ⟨H, ρ, hE, 1 + CSemi.nat (kappa d k), le_by (nat_nn (kappa d k)) ?_, fun u hu => ?_⟩
      · generalize (CSemi.nat (kappa d k) : K) = x
        exact ring_eq [x]
      · refine le_tr (hD u hu) (mul_le_r (sup_nn _ _ _ _) (le_by one_nn ?_))
        generalize (CSemi.nat (kappa d k) : K) = x
        exact ring_eq [x]
    · obtain ⟨H, ρ, hE, h1⟩ := reenc_exact (d := d) q G
      exact ⟨H, ρ, hE, finite_of_exact h1⟩
end
end ZRC
