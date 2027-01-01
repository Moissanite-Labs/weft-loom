import ZonotopeRankCliff.Defs
/-
Constructive linear algebra over an ordered field: dependence of `r + 1` vectors in dimension `r`,
a row basis with an explicit dual basis, and determinants with the replacement rule (Cramer).
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

/-! ### Dependence -/

/-- Index map that skips `p`. -/
def skip (p i : Nat) : Nat := if i < p then i else i + 1

theorem skip_lt {p i : Nat} (h : i < p) : skip p i = i := ite_eq_left h
theorem skip_ge {p i : Nat} (h : p ≤ i) : skip p i = i + 1 := ite_eq_right (by omega)

theorem S_skip {n p : Nat} (hp : p ≤ n) (f : Nat → K) :
    S (n + 1) f = f p + S n (fun i => f (skip p i)) := by
  induction n with
  | zero => have e : p = 0 := by omega
            subst e; exact (ring_eq [f 0] : 0 + f 0 = f 0 + 0)
  | succ n ih =>
    rcases Nat.lt_or_ge n p with q | q
    · have e : p = n + 1 := by omega
      subst e
      have : S (n + 1) (fun i => f (skip (n + 1) i)) = S (n + 1) f :=
        S_congr (fun i hi => by rw [skip_lt hi])
      rw [this]; exact CSemi.add_comm _ _
    · show S (n + 1) f + f (n + 1) = f p + (S n (fun i => f (skip p i)) + f (skip p n))
      rw [ih q, skip_ge q]; exact ring_eq [f p, S n (fun i => f (skip p i)), f (n + 1)]

/-- `r + 1` vectors of length `r` are linearly dependent. -/
theorem dep : ∀ (r : Nat) (H : Nat → Nat → K), ∃ y : Nat → K,
    (∃ i, i ≤ r ∧ y i ≠ 0) ∧ ∀ c, c < r → S (r + 1) (fun i => y i * H i c) = 0
  | 0, _ => ⟨fun _ => 1, ⟨0, Nat.le_refl 0, one_ne⟩, fun c hc => absurd hc (Nat.not_lt_zero c)⟩
  | r + 1, H => by
    rcases ne_search (fun p => H p r) (r + 2) with ⟨p, hp, ha⟩ | hz
    · obtain ⟨y, ⟨i0, hi0, hy0⟩, hy⟩ :=
        dep r (fun i c => H p r * H (skip p i) c - H (skip p i) r * H p c)
      let s := S (r + 1) (fun i => y i * H (skip p i) r)
      let Y : Nat → K := fun j => if j = p then -s else H p r * y (if j < p then j else j - 1)
      have Yp : Y p = -s := ite_eq_left rfl
      have Ys : ∀ i, Y (skip p i) = H p r * y i := by
        intro i
        rcases Nat.lt_or_ge i p with q | q
        · rw [skip_lt q]
          show (if i = p then _ else H p r * y (if i < p then i else i - 1)) = _
          rw [ite_eq_right (by omega), ite_eq_left q]
        · rw [skip_ge q]
          show (if i + 1 = p then _ else H p r * y (if i + 1 < p then i + 1 else i + 1 - 1)) = _
          rw [ite_eq_right (by omega), ite_eq_right (by omega)]; rfl
      refine ⟨Y, ⟨skip p i0, ?_, ?_⟩, ?_⟩
      · unfold skip; split <;> omega
      · rw [Ys]; exact mul_ne ha hy0
      · intro c hc
        rw [S_skip (by omega : p ≤ r + 1)]
        have e1 : S (r + 1) (fun i => Y (skip p i) * H (skip p i) c)
            = H p r * S (r + 1) (fun i => y i * H (skip p i) c) := by
          rw [← S_mul]
          exact S_congr (fun i _ => by rw [Ys]; exact CSemi.mul_assoc _ _ _)
        show Y p * H p c + S (r + 1) (fun i => Y (skip p i) * H (skip p i) c) = 0
        rw [e1, Yp]
        rcases Nat.lt_or_ge c r with q | q
        · have h := hy c q
          have e2 : S (r + 1) (fun i => y i * (H p r * H (skip p i) c - H (skip p i) r * H p c))
              = H p r * S (r + 1) (fun i => y i * H (skip p i) c) - H p c * s := by
            show _ = _ - H p c * S (r + 1) (fun i => y i * H (skip p i) r)
            rw [← S_mul, ← S_mul, ← S_sub]
            exact S_congr (fun i _ =>
              ring_eq [y i, H p r, H (skip p i) c, H (skip p i) r, H p c])
          rw [e2] at h
          generalize S (r + 1) (fun i => y i * H (skip p i) c) = x at h
          exact lc1 [s, H p c, H p r, x] 1 h
        · have e : c = r := by omega
          subst e
          show -s * H p c + H p c * s = 0
          exact ring_eq [s, H p c]
    · obtain ⟨y, ⟨i0, hi0, hy0⟩, hy⟩ := dep r H
      refine ⟨fun i => if i ≤ r then y i else 0, ⟨i0, by omega, by
        show (if i0 ≤ r then y i0 else 0) ≠ 0
        rw [ite_eq_left hi0]; exact hy0⟩, fun c hc => ?_⟩
      show S (r + 1) (fun i => (if i ≤ r then y i else 0) * H i c) +
        (if r + 1 ≤ r then y (r + 1) else 0) * H (r + 1) c = 0
      have e : S (r + 1) (fun i => (if i ≤ r then y i else 0) * H i c) =
          S (r + 1) (fun i => y i * H i c) :=
        S_congr (fun i hi => by rw [ite_eq_left (Nat.le_of_lt_succ hi)])
      rw [e, ite_eq_right (by omega)]
      rcases Nat.lt_or_ge c r with q | q
      · rw [hy c q]; exact ring_eq [H (r + 1) c]
      · have e : c = r := by omega
        subst e
        have hz' : ∀ i, i < c + 2 → H i c = 0 := hz
        rw [S_zero (fun i hi => by rw [hz' i (by omega)]; exact ring_eq [y i])]
        exact ring_eq [H (c + 1) c]

/-! ### Inner products and a row basis with its dual basis -/

/-- Inner product of length `m`. -/
def ip (m : Nat) (x y : Nat → K) : K := S m (fun c => x c * y c)

theorem ip_lin (m : Nat) (x y z : Nat → K) (a b : K) :
    ip m x (fun c => a * y c - b * z c) = a * ip m x y - b * ip m x z := by
  unfold ip; rw [← S_mul, ← S_mul, ← S_sub]
  exact S_congr (fun c _ => ring_eq [x c, y c, z c, a, b])

theorem ip_lin_l (m : Nat) (x y z : Nat → K) (b : K) :
    ip m (fun c => y c - b * z c) x = ip m y x - b * ip m z x := by
  unfold ip; rw [← S_mul, ← S_sub]
  exact S_congr (fun c _ => ring_eq [x c, y c, z c, b])

theorem ip_sum (m n : Nat) (x a : Nat → K) (y : Nat → Nat → K) :
    ip m x (fun c => S n (fun s => a s * y s c)) = S n (fun s => a s * ip m x (y s)) := by
  unfold ip
  have e : S m (fun c => x c * S n (fun s => a s * y s c)) =
      S m (fun c => S n (fun s => a s * (x c * y s c))) := S_congr (fun c _ => by
    rw [← S_mul]; exact S_congr (fun s _ => ring_eq [x c, a s, y s c]))
  rw [e, S_swap]
  exact S_congr (fun s _ => S_mul _ _ _)

theorem ip_sum_l (m n : Nat) (x a : Nat → K) (y : Nat → Nat → K) :
    ip m (fun c => S n (fun s => a s * y s c)) x = S n (fun s => a s * ip m (y s) x) := by
  unfold ip
  have e : S m (fun c => S n (fun s => a s * y s c) * x c) =
      S m (fun c => S n (fun s => a s * (y s c * x c))) := S_congr (fun c _ => by
    rw [← S_mul_r]; exact S_congr (fun s _ => CSemi.mul_assoc _ _ _))
  rw [e, S_swap]
  exact S_congr (fun s _ => S_mul _ _ _)

theorem ip_congr {m : Nat} {x x' y y' : Nat → K} (h : ∀ c, c < m → x c = x' c)
    (h' : ∀ c, c < m → y c = y' c) : ip m x y = ip m x' y' :=
  S_congr (fun c hc => by rw [h c hc, h' c hc])

theorem ip_unit {m p : Nat} (hp : p < m) (x : Nat → K) : ip m x (unit p) = x p := S_pick_r hp x

/-- Data of a row basis: `n` rows `q 0, …, q (n-1)` inside the mask `J`, coefficients `C` that
express every row, and a dual family `X` with `⟨row (q s), X t⟩ = δ`. -/
structure RowBasis (N m : Nat) (J : Nat → Bool) (M : Nat → Nat → K) where
  n : Nat
  q : Nat → Nat
  C : Nat → Nat → K
  X : Nat → Nat → K
  le : n ≤ cnt N J
  mem : ∀ s, s < n → q s < N ∧ J (q s) = true
  span : ∀ i, i < N → ∀ c, c < m → M i c = S n (fun s => C i s * M (q s) c)
  dual : ∀ s, s < n → ∀ t, t < n → ip m (M (q s)) (X t) = if s = t then 1 else 0

theorem rowBasis (m : Nat) (J : Nat → Bool) (M : Nat → Nat → K) :
    ∀ N, (∀ i, i < N → J i = false → ∀ c, c < m → M i c = 0) → Nonempty (RowBasis N m J M)
  | 0, _ => ⟨⟨0, fun _ => 0, fun _ _ => 0, fun _ _ => 0, Nat.le_refl 0,
      fun s hs => absurd hs (Nat.not_lt_zero s), fun i hi => absurd hi (Nat.not_lt_zero i),
      fun s hs => absurd hs (Nat.not_lt_zero s)⟩⟩
  | N + 1, hJ => by
    obtain ⟨n, q, C, X, hle, hmem, hspan, hdual⟩ :=
      rowBasis m J M N (fun i hi => hJ i (Nat.lt_succ_of_lt hi))
    let a : Nat → K := fun s => ip m (M N) (X s)
    let e : Nat → K := fun c => M N c - S n (fun s => a s * M (q s) c)
    have hcnt : cnt N J ≤ cnt (N + 1) J := Nat.le_add_right _ _
    rcases ne_search e m with ⟨p, hp, hep⟩ | hz
    · -- a new independent row
      have hJN : J N = true := by
        cases hj : J N with
        | true => rfl
        | false =>
          have hN := hJ N (Nat.lt_succ_self N) hj
          refine absurd ?_ hep
          have ha : ∀ s, a s = 0 := fun s => S_zero (fun c hc => by
            rw [hN c hc]; exact ring_eq [X s c])
          show M N p - S n (fun s => a s * M (q s) p) = 0
          rw [hN p hp, S_zero (fun s _ => by rw [ha s]; exact ring_eq [M (q s) p])]
          exact ring_eq []
      have hcnt2 : cnt N J + 1 = cnt (N + 1) J := by
        show _ = cnt N J + (if J N = true then 1 else 0)
        rw [ite_eq_left hJN]
      let w : Nat → K := fun c => S n (fun s => M (q s) p * X s c)
      let Z : Nat → K := fun c => OField.inv (e p) * unit p c - OField.inv (e p) * w c
      have hZ1 : ∀ s, s < n → ip m (M (q s)) Z = 0 := by
        intro s hs
        have e1 : ip m (M (q s)) w = M (q s) p := by
          show ip m _ (fun c => S n (fun t => M (q t) p * X t c)) = _
          rw [ip_sum]
          have e2 : S n (fun t => M (q t) p * ip m (M (q s)) (X t)) =
              S n (fun t => M (q t) p * (if t = s then 1 else 0)) :=
            S_congr (fun t ht => by
              rw [hdual s hs t ht]
              rcases Decidable.em (s = t) with h | h
              · rw [ite_eq_left h, ite_eq_left h.symm]
              · rw [ite_eq_right h, ite_eq_right (fun h' => h h'.symm)])
          rw [e2, S_pick_r hs (fun t => M (q t) p)]
        show ip m _ (fun c => OField.inv (e p) * unit p c - OField.inv (e p) * w c) = 0
        rw [ip_lin, ip_unit hp, e1]
        exact ring_eq [OField.inv (e p), M (q s) p]
      have hZ2 : ip m (M N) Z = 1 := by
        have e1 : ip m (M N) w = S n (fun s => a s * M (q s) p) := by
          show ip m _ (fun c => S n (fun t => M (q t) p * X t c)) = _
          rw [ip_sum]
          exact S_congr (fun s _ => CSemi.mul_comm _ _)
        show ip m _ (fun c => OField.inv (e p) * unit p c - OField.inv (e p) * w c) = 1
        rw [ip_lin, ip_unit hp, e1]
        have h1 : (M N p - S n (fun s => a s * M (q s) p)) * OField.inv (e p) = 1 := mul_inv' hep
        generalize S n (fun s => a s * M (q s) p) = x at h1
        generalize OField.inv (e p) = y at h1
        exact lc1 [M N p, x, y] 1 h1
      refine ⟨⟨n + 1, fun s => if s < n then q s else N,
        fun i s => if i = N then (if s = n then 1 else 0) else if s < n then C i s else 0,
        fun t c => if t < n then X t c - a t * Z c else Z c, by omega, ?_, ?_, ?_⟩⟩
      · intro s _
        show (if s < n then q s else N) < N + 1 ∧ J (if s < n then q s else N) = true
        split
        · rename_i h; have := hmem s h; exact ⟨by omega, this.2⟩
        · exact ⟨Nat.lt_succ_self N, hJN⟩
      · intro i hi c hc
        show M i c = S n (fun s => (if i = N then (if s = n then 1 else 0) else
            if s < n then C i s else 0) * M (if s < n then q s else N) c) +
          (if i = N then (if n = n then 1 else 0) else if n < n then C i n else 0) *
            M (if n < n then q n else N) c
        rw [ite_eq_right (Nat.lt_irrefl n), ite_eq_right (Nat.lt_irrefl n), ite_eq_left (rfl : n = n)]
        rcases Decidable.em (i = N) with h | h
        · subst h
          rw [S_zero (fun s hs => by
            rw [ite_eq_left rfl, ite_eq_right (by omega)]; exact ring_eq [M (if s < n then q s else i) c]),
            ite_eq_left rfl]
          exact ring_eq [M i c]
        · rw [ite_eq_right h, hspan i (by omega) c hc]
          have e1 : S n (fun s => (if i = N then (if s = n then 1 else 0) else
              if s < n then C i s else 0) * M (if s < n then q s else N) c) =
              S n (fun s => C i s * M (q s) c) :=
            S_congr (fun s hs => by rw [ite_eq_right h, ite_eq_left hs, ite_eq_left hs])
          rw [e1]; exact ring_eq [S n (fun s => C i s * M (q s) c), M N c]
      · intro s hs t ht
        show ip m (M (if s < n then q s else N)) (fun c => if t < n then X t c - a t * Z c else Z c) = _
        rcases Decidable.em (t < n) with h | h
        · have e1 : ∀ x, ip m x (fun c => if t < n then X t c - a t * Z c else Z c) =
              1 * ip m x (X t) - a t * ip m x Z := by
            intro x; rw [← ip_lin]
            exact ip_congr (fun _ _ => rfl) (fun c _ => by
              rw [ite_eq_left h]; exact ring_eq [X t c, a t, Z c])
          rw [e1]
          rcases Decidable.em (s < n) with h' | h'
          · rw [ite_eq_left h', hZ1 s h', hdual s h' t h]
            generalize (if s = t then (1 : K) else 0) = x
            exact ring_eq [x, a t]
          · rw [ite_eq_right h', hZ2, ite_eq_right (by omega)]
            show 1 * a t - a t * 1 = 0
            exact ring_eq [a t]
        · have e1 : ∀ x, ip m x (fun c => if t < n then X t c - a t * Z c else Z c) = ip m x Z :=
            fun x => ip_congr (fun _ _ => rfl) (fun c _ => by rw [ite_eq_right h])
          rw [e1]
          rcases Decidable.em (s < n) with h' | h'
          · rw [ite_eq_left h', hZ1 s h', ite_eq_right (by omega)]
          · rw [ite_eq_right h', hZ2, ite_eq_left (by omega)]
    · -- the new row is a combination of the old basis
      refine ⟨⟨n, q, fun i s => if i = N then a s else C i s, X, Nat.le_trans hle hcnt,
        fun s hs => ⟨Nat.lt_succ_of_lt (hmem s hs).1, (hmem s hs).2⟩, ?_, hdual⟩⟩
      intro i hi c hc
      show M i c = S n (fun s => (if i = N then a s else C i s) * M (q s) c)
      rcases Decidable.em (i = N) with h | h
      · subst h
        have h1 : M i c - S n (fun s => a s * M (q s) c) = 0 := hz c hc
        have e1 : S n (fun s => (if i = i then a s else C i s) * M (q s) c) =
            S n (fun s => a s * M (q s) c) := S_congr (fun s _ => by rw [ite_eq_left rfl])
        rw [e1]
        generalize S n (fun s => a s * M (q s) c) = x at h1
        exact lc1 [M i c, x] 1 h1
      · rw [hspan i (by omega) c hc]
        exact S_congr (fun s _ => by rw [ite_eq_right h])

/-- Rows of a basis are independent: a vanishing combination has zero coefficients. -/
theorem RowBasis.indep {N m : Nat} {J : Nat → Bool} {M : Nat → Nat → K} (B : RowBasis N m J M)
    {l : Nat} (hl : l ≤ B.n) {y : Nat → K}
    (h : ∀ c, c < m → S l (fun s => y s * M (B.q s) c) = 0) : ∀ t, t < l → y t = 0 := by
  intro t ht
  have h1 : ip m (fun c => S l (fun s => y s * M (B.q s) c)) (B.X t) = 0 :=
    S_zero (fun c hc => by
      show S l (fun s => y s * M (B.q s) c) * B.X t c = 0
      rw [h c hc]; exact ring_eq [B.X t c])
  rw [ip_sum_l] at h1
  rw [← h1, ← S_pick_r ht y]
  exact S_congr (fun s hs => by rw [B.dual s (by omega) t (by omega)])

/-- A row basis inside `I` is no larger than any `r` with `RowsDependent … r I`. -/
theorem RowBasis.le_of_dep {N m r : Nat} {J : Nat → Bool} {M : Nat → Nat → K}
    (B : RowBasis N m J M) (h : RowsDependent N m r (fun i => J i = true) M) : B.n ≤ r := by
  rcases Nat.lt_or_ge r B.n with q | q
  · obtain ⟨y, ⟨s, hs, hy⟩, h1⟩ := h B.q (fun s hs => B.mem s (by omega))
    exact absurd (B.indep (by omega : r + 1 ≤ B.n) h1 s (by omega)) hy
  · exact q
end
end ZRC
