import ZonotopeRankCliff.LinAlg
/-
Determinants by expansion along the last column, and a maximal-determinant (Auerbach) basis of the
finite set of sign-vertex images. Everything is a finite search over the ordered field.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

instance instInhK : Inhabited K := ⟨0⟩

/-- Alternating sign. -/
def sgn : Nat → K
  | 0 => 1
  | n + 1 => -sgn n

theorem sgn_ne : ∀ n, (sgn n : K) ≠ 0
  | 0 => one_ne
  | n + 1 => neg_ne (sgn_ne n)

/-- Determinant of the leading `n × n` block, expanded along the last column. -/
def det : Nat → (Nat → Nat → K) → K
  | 0, _ => 1
  | n + 1, M => S (n + 1) (fun i => sgn i * M i n * det n (fun a => M (skip i a)))

theorem det_congr : ∀ (n : Nat) {M N : Nat → Nat → K},
    (∀ i, i < n → ∀ c, c < n → M i c = N i c) → det n M = det n N
  | 0, _, _, _ => rfl
  | n + 1, M, N, h => S_congr (fun i hi => by
      rw [h i hi n (Nat.lt_succ_self n), det_congr n (M := fun a => M (skip i a))
        (N := fun a => N (skip i a)) (fun a ha c hc => h _ (by unfold skip; split <;> omega) c (by omega))])

/-- Replace row `j` by `x`. -/
def upd (M : Nat → Nat → K) (j : Nat) (x : Nat → K) : Nat → Nat → K :=
  fun i => if i = j then x else M i

omit [OField K] in
theorem upd_same (M : Nat → Nat → K) (j : Nat) (x : Nat → K) : upd M j x j = x := ite_eq_left rfl
omit [OField K] in
theorem upd_ne (M : Nat → Nat → K) {i j : Nat} (h : i ≠ j) (x : Nat → K) : upd M j x i = M i :=
  ite_eq_right h
omit [OField K] in
theorem upd_self (M : Nat → Nat → K) (j : Nat) : upd M j (M j) = M := by
  funext i
  rcases Decidable.em (i = j) with h | h
  · rw [h, upd_same]
  · rw [upd_ne M h]

omit [OField K] in
theorem upd_skip_self (M : Nat → Nat → K) (j : Nat) (x : Nat → K) :
    (fun a => upd M j x (skip j a)) = fun a => M (skip j a) := by
  funext a; exact upd_ne M (by unfold skip; split <;> omega) x

/-- Position of row `j` after deleting row `i ≠ j`. -/
def unskip (i j : Nat) : Nat := if j < i then j else j - 1

omit [OField K] in
theorem upd_skip (M : Nat → Nat → K) {i j : Nat} (h : i ≠ j) (x : Nat → K) :
    (fun a => upd M j x (skip i a)) = upd (fun a => M (skip i a)) (unskip i j) x := by
  funext a
  rcases Decidable.em (a = unskip i j) with q | q
  · have e : skip i a = j := by rw [q]; unfold skip unskip; split <;> (try split) <;> omega
    rw [e, upd_same, q, upd_same]
  · have e : skip i a ≠ j := by
      intro e; apply q; rw [← e]; unfold skip unskip; split <;> (try split) <;> omega
    rw [upd_ne M e, upd_ne _ q]

/-- The determinant is a linear functional of each row. -/
theorem det_functional : ∀ (n : Nat) (M : Nat → Nat → K) (j : Nat), j < n →
    ∃ w : Nat → K, ∀ x : Nat → K, det n (upd M j x) = S n (fun c => w c * x c)
  | 0, _, j, hj => absurd hj (Nat.not_lt_zero j)
  | n + 1, M, j, hj => by
    have hrec : ∀ i, i < n + 1 → ∃ w : Nat → K, i ≠ j → ∀ x : Nat → K,
        det n (fun a => upd M j x (skip i a)) = S n (fun c => w c * x c) := by
      intro i hi
      rcases Decidable.em (i = j) with h | h
      · exact ⟨fun _ => 0, fun h' => absurd h h'⟩
      · obtain ⟨w, hw⟩ := det_functional n (fun a => M (skip i a)) (unskip i j)
          (by unfold unskip; split <;> omega)
        exact ⟨w, fun _ x => by rw [upd_skip M h]; exact hw x⟩
    obtain ⟨W, hW⟩ := fin_choice (n + 1) hrec
    let D := det n (fun a => M (skip j a))
    let w0 : Nat → K := fun c => S (n + 1) (fun i => (if i = j then 0 else sgn i * M i n) * W i c)
    refine ⟨fun c => if c < n then w0 c else sgn j * D, fun x => ?_⟩
    have hterm : ∀ i, i < n + 1 →
        sgn i * upd M j x i n * det n (fun a => upd M j x (skip i a)) =
        S n (fun c => (if i = j then 0 else sgn i * M i n) * W i c * x c) +
          (if i = j then sgn j * D * x n else 0) := by
      intro i hi
      rcases Decidable.em (i = j) with h | h
      · subst h
        rw [upd_same, upd_skip_self, ite_eq_left (rfl : i = i), ite_eq_left (rfl : i = i),
          S_zero (fun c _ => ring_eq [W i c, x c])]
        exact ring_eq [sgn i, x n, D]
      · rw [upd_ne M h, hW i hi h x, ite_eq_right h, ← S_mul]
        rw [ite_eq_right h]
        rw [S_congr (fun c _ => CSemi.mul_assoc _ _ _ : ∀ c, c < n →
            sgn i * M i n * W i c * x c = sgn i * M i n * (W i c * x c))]
        generalize S n (fun c => sgn i * M i n * (W i c * x c)) = z
        exact ring_eq [z]
    show S (n + 1) (fun i => sgn i * upd M j x i n * det n (fun a => upd M j x (skip i a))) =
      S n (fun c => (if c < n then w0 c else sgn j * D) * x c) + (if n < n then w0 n else sgn j * D) * x n
    rw [S_congr hterm, S_add, S_single hj, S_swap, ite_eq_right (Nat.lt_irrefl n)]
    congr 1
    exact S_congr (fun c hc => by
      rw [ite_eq_left hc]; exact S_mul_r _ _ _)

theorem det_add {n j : Nat} (hj : j < n) (M : Nat → Nat → K) (x y : Nat → K) :
    det n (upd M j (fun c => x c + y c)) = det n (upd M j x) + det n (upd M j y) := by
  obtain ⟨w, hw⟩ := det_functional n M j hj
  rw [hw, hw, hw, ← S_add]
  exact S_congr (fun c _ => CSemi.mul_add _ _ _)

theorem det_comb {n j l : Nat} (hj : j < n) (M : Nat → Nat → K) (a : Nat → K) (v : Nat → Nat → K) :
    det n (upd M j (fun c => S l (fun s => a s * v s c))) = S l (fun s => a s * det n (upd M j (v s))) := by
  obtain ⟨w, hw⟩ := det_functional n M j hj
  rw [hw]
  have h := ip_sum n l w a v
  unfold ip at h
  rw [h]
  exact S_congr (fun s _ => by rw [hw])

/-- Sum with at most two adjacent nonzero terms. -/
theorem S_adj {n p : Nat} (hp : p + 1 < n) (f : Nat → K)
    (h : ∀ i, i < n → i ≠ p → i ≠ p + 1 → f i = 0) : S n f = f p + f (p + 1) := by
  have e : S n f = S n (fun i => (if i = p then f p else 0) + (if i = p + 1 then f (p + 1) else 0)) :=
    S_congr (fun i hi => by
      rcases Decidable.em (i = p) with q | q
      · rw [ite_eq_left q, ite_eq_right (by omega), q]; exact ring_eq [f p]
      · rcases Decidable.em (i = p + 1) with q' | q'
        · rw [ite_eq_right q, ite_eq_left q', q']; exact ring_eq [f (p + 1)]
        · rw [ite_eq_right q, ite_eq_right q', h i hi q q']; exact ring_eq [])
  rw [e, S_add, S_single (by omega), S_single hp]

theorem det_adj : ∀ (n : Nat) (M : Nat → Nat → K) (p : Nat), p + 1 < n → M p = M (p + 1) →
    det n M = 0
  | 0, _, _, hp, _ => absurd hp (Nat.not_lt_zero _)
  | n + 1, M, p, hp, h => by
    show S (n + 1) (fun i => sgn i * M i n * det n (fun a => M (skip i a))) = 0
    rw [S_adj hp]
    · have e : (fun a => M (skip p a)) = fun a => M (skip (p + 1) a) := by
        funext a
        rcases Decidable.em (a = p) with q | q
        · rw [q, skip_ge (Nat.le_refl p), skip_lt (Nat.lt_succ_self p)]; exact h.symm
        · have e : skip p a = skip (p + 1) a := by unfold skip; split <;> split <;> omega
          rw [e]
      rw [e, h]
      show sgn p * M (p + 1) n * _ + -sgn p * M (p + 1) n * _ = 0
      exact ring_eq [sgn p, M (p + 1) n, det n (fun a => M (skip (p + 1) a))]
    · intro i hi h1 h2
      have e : det n (fun a => M (skip i a)) = 0 := by
        rcases Nat.lt_or_ge i p with q | q
        · refine det_adj n _ (p - 1) (by omega) ?_
          show M (skip i (p - 1)) = M (skip i (p - 1 + 1))
          rw [skip_ge (by omega), skip_ge (by omega)]
          have e : p - 1 + 1 = p := by omega
          rw [e]; exact h
        · refine det_adj n _ p (by omega) ?_
          show M (skip i p) = M (skip i (p + 1))
          rw [skip_lt (by omega), skip_lt (by omega)]; exact h
      rw [e]; exact ring_eq [sgn i, M i n]

omit [OField K] in
theorem upd_comm (M : Nat → Nat → K) {i j : Nat} (h : i ≠ j) (x y : Nat → K) :
    upd (upd M i x) j y = upd (upd M j y) i x := by
  funext a
  rcases Decidable.em (a = i) with q | q
  · rw [q, upd_ne _ h, upd_same, upd_same]
  · rcases Decidable.em (a = j) with q' | q'
    · rw [q', upd_same, upd_ne _ (fun e => h e.symm), upd_same]
    · rw [upd_ne _ q', upd_ne _ q, upd_ne _ q, upd_ne _ q']

/-- Exchanging two adjacent rows changes the sign. -/
theorem det_swap {n p : Nat} (hp : p + 1 < n) (M : Nat → Nat → K) :
    det n (upd (upd M p (M (p + 1))) (p + 1) (M p)) = -det n M := by
  let x := M p
  let y := M (p + 1)
  let z : Nat → K := fun c => x c + y c
  have ne : p ≠ p + 1 := by omega
  have B : ∀ u, det n (upd (upd M p u) (p + 1) u) = 0 := fun u =>
    det_adj n _ p hp (by rw [upd_ne _ ne, upd_same, upd_same])
  have h1 : det n (upd (upd M p z) (p + 1) z) =
      det n (upd (upd M p z) (p + 1) x) + det n (upd (upd M p z) (p + 1) y) := det_add hp _ x y
  have h2 : ∀ u, det n (upd (upd M p z) (p + 1) u) =
      det n (upd (upd M p x) (p + 1) u) + det n (upd (upd M p y) (p + 1) u) := fun u => by
    rw [upd_comm M ne, upd_comm M ne, upd_comm M ne]
    exact det_add (by omega) _ x y
  have h3 : upd (upd M p x) (p + 1) y = M := by
    show upd (upd M p (M p)) (p + 1) (M (p + 1)) = M
    rw [upd_self, upd_self]
  rw [B, h2, h2, B, B, h3] at h1
  show det n (upd (upd M p y) (p + 1) x) = -det n M
  generalize det n (upd (upd M p y) (p + 1) x) = r at h1
  exact lc1 [r, det n M] (-1) h1

theorem det_rows_eq : ∀ (t : Nat) {n p : Nat} (M : Nat → Nat → K), p + t + 1 < n →
    M p = M (p + t + 1) → det n M = 0
  | 0, n, p, M, hp, h => det_adj n M p hp h
  | t + 1, n, p, M, hp, h => by
    have h1 := det_swap (p := p + t + 1) hp M
    have h2 : det n (upd (upd M (p + t + 1) (M (p + t + 1 + 1))) (p + t + 1 + 1) (M (p + t + 1))) = 0 := by
      refine det_rows_eq t _ (p := p) (by omega) ?_
      rw [upd_ne _ (by omega), upd_ne _ (by omega), upd_ne _ (by omega), upd_same]; exact h
    rw [h2] at h1
    generalize det n M = r at h1
    exact lc1 [r] 1 h1

/-- A matrix with two equal rows has determinant zero. -/
theorem det_two_eq {n i j : Nat} (hi : i < n) (hj : j < n) (hne : i ≠ j) {M : Nat → Nat → K}
    (h : M i = M j) : det n M = 0 := by
  rcases Nat.lt_or_ge i j with q | q
  · have e : j = i + (j - i - 1) + 1 := by omega
    exact det_rows_eq (j - i - 1) (p := i) M (by omega) (by rw [← e]; exact h)
  · have e : i = j + (i - j - 1) + 1 := by omega
    exact det_rows_eq (i - j - 1) (p := j) M (by omega) (by rw [← e]; exact h.symm)

/-- Replacement rule: putting `Σ αₗ bₗ` in row `j` multiplies the determinant by `αⱼ`. -/
theorem det_replace {n j : Nat} (hj : j < n) (b : Nat → Nat → K) (a v : Nat → K)
    (h : ∀ c, c < n → v c = S n (fun l => a l * b l c)) : det n (upd b j v) = a j * det n b := by
  have e : det n (upd b j v) = det n (upd b j (fun c => S n (fun l => a l * b l c))) :=
    det_congr n (fun i _ c hc => by
      rcases Decidable.em (i = j) with q | q
      · rw [q, upd_same, upd_same]; exact h c hc
      · rw [upd_ne _ q, upd_ne _ q])
  rw [e, det_comb hj]
  have e2 : S n (fun l => a l * det n (upd b j (b l))) =
      S n (fun l => if l = j then a j * det n b else 0) := S_congr (fun l hl => by
    rcases Decidable.em (l = j) with q | q
    · rw [ite_eq_left q, q, upd_self]
    · rw [ite_eq_right q, det_two_eq hl hj q (M := upd b j (b l)) (by
        rw [upd_ne _ q, upd_same])]
      exact ring_eq [a l])
  rw [e2, S_single hj]

theorem det_zero_row {n j : Nat} (hj : j < n) (b : Nat → Nat → K) : det n (upd b j (fun _ => 0)) = 0 := by
  obtain ⟨w, hw⟩ := det_functional n b j hj
  rw [hw]; exact S_zero (fun c _ => ring_eq [w c])

/-- Rows with nonzero determinant span. -/
theorem det_span {n : Nat} {b : Nat → Nat → K} (hd : det n b ≠ 0) (v : Nat → K) :
    ∃ a : Nat → K, ∀ c, c < n → v c = S n (fun l => a l * b l c) := by
  obtain ⟨y, ⟨i, hi, hyi⟩, hy⟩ := dep n (upd b n v)
  have hy' : ∀ c, c < n → S n (fun l => y l * b l c) + y n * v c = 0 := by
    intro c hc
    have h1 : S n (fun l => y l * upd b n v l c) + y n * upd b n v n c = 0 := hy c hc
    rw [upd_same, S_congr (fun l hl => by rw [upd_ne _ (by omega)] :
      ∀ l, l < n → y l * upd b n v l c = y l * b l c)] at h1
    exact h1
  rcases Decidable.em (y n = 0) with q | q
  · have hin : i < n := by
      rcases Nat.lt_or_ge i n with h | h
      · exact h
      · have e : i = n := by omega
        rw [e] at hyi; exact absurd q hyi
    have h1 := det_replace hin b y (fun _ => 0) (fun c hc => by
      have h2 := hy' c hc
      rw [q] at h2
      generalize S n (fun l => y l * b l c) = x at h2
      exact lc1 [x, v c] (-1) h2)
    rw [det_zero_row hin] at h1
    rcases mul_eq_zero' h1.symm with h | h
    · exact absurd h hyi
    · exact absurd h hd
  · refine ⟨fun l => -OField.inv (y n) * y l, fun c hc => ?_⟩
    have e : S n (fun l => -OField.inv (y n) * y l * b l c) =
        -OField.inv (y n) * S n (fun l => y l * b l c) := by
      rw [← S_mul]; exact S_congr (fun l _ => CSemi.mul_assoc _ _ _)
    rw [e]
    have h1 := hy' c hc
    have h2 := mul_inv' q
    generalize S n (fun l => y l * b l c) = x at h1
    exact lc2 [x, v c, y n, OField.inv (y n)] (OField.inv (y n)) h1 (-v c) h2

theorem det_one_ne : ∀ n : Nat, det n (fun i c => if i = c then (1 : K) else 0) ≠ 0
  | 0 => one_ne
  | n + 1 => by
    have e : det (n + 1) (fun i c => if i = c then (1 : K) else 0) =
        sgn n * det n (fun i c => if i = c then (1 : K) else 0) := by
      show S (n + 1) (fun i => sgn i * (if i = n then (1 : K) else 0) *
        det n (fun a c => if skip i a = c then (1 : K) else 0)) = _
      show S n _ + sgn n * (if n = n then (1 : K) else 0) * _ = _
      rw [S_zero (fun i hi => by
        rw [ite_eq_right (by omega)]
        exact ring_eq [sgn i, det n (fun a c => if skip i a = c then (1 : K) else 0)]),
        ite_eq_left rfl, det_congr n (M := fun a c => if skip n a = c then (1 : K) else 0)
          (N := fun i c => if i = c then (1 : K) else 0) (fun i hi c _ => by rw [skip_lt hi])]
      exact ring_eq [sgn n, det n (fun i c => if i = c then (1 : K) else 0)]
    rw [e]; exact mul_ne (sgn_ne n) (det_one_ne n)

/-! ### Finite maximisation over sign patterns -/

/-- Cut a boolean sequence at `M`. -/
def trunc (M : Nat) (s : Nat → Bool) (i : Nat) : Bool := if i < M then s i else false

theorem argmax : ∀ (M : Nat) (F : (Nat → Bool) → K), ∃ t, ∀ s, F (trunc M s) ≤ F t
  | 0, F => ⟨fun _ => false, fun s => le_eq (congrArg F (by
      funext i; exact ite_eq_right (Nat.not_lt_zero i)))⟩
  | M + 1, F => by
    let put : Bool → (Nat → Bool) → Nat → Bool := fun b s i => if i = M then b else s i
    obtain ⟨t0, h0⟩ := argmax M (fun s => F (put false s))
    obtain ⟨t1, h1⟩ := argmax M (fun s => F (put true s))
    have key : ∀ s, F (trunc (M + 1) s) ≤ F (put false t0) ∨ F (trunc (M + 1) s) ≤ F (put true t1) := by
      intro s
      have e : trunc (M + 1) s = put (s M) (trunc M s) := by
        funext i
        show (if i < M + 1 then s i else false) = if i = M then s M else if i < M then s i else false
        rcases Decidable.em (i = M) with q | q
        · rw [ite_eq_left q, ite_eq_left (by omega), q]
        · rw [ite_eq_right q]
          rcases Decidable.em (i < M) with q' | q'
          · rw [ite_eq_left q', ite_eq_left (by omega)]
          · rw [ite_eq_right q', ite_eq_right (by omega)]
      rw [e]
      cases s M with
      | false => exact .inl (h0 s)
      | true => exact .inr (h1 s)
    rcases OField.le_total (F (put false t0)) (F (put true t1)) with q | q
    · exact ⟨_, fun s => (key s).elim (fun h => le_tr h q) id⟩
    · exact ⟨_, fun s => (key s).elim id (fun h => le_tr h q)⟩

/-- Sign attached to a boolean. -/
def bs (b : Bool) : K := if b = true then 1 else -1

theorem ab_bs (b : Bool) : ab (bs b : K) = 1 := by
  cases b with
  | true => exact ab_one
  | false => exact (ab_neg (1 : K)).trans ab_one

/-- Sign pattern of a vector. -/
def sg (x : K) : Bool := decide (0 ≤ x)

theorem bs_sg (x : K) : bs (sg x) * x = ab x := by
  unfold bs sg ab
  rcases Decidable.em (0 ≤ x) with h | h
  · rw [ite_eq_left (decide_eq_true h), ite_eq_left h]; exact ring_eq [x]
  · rw [ite_eq_right (by rw [decide_eq_false h]; decide), ite_eq_right h]; exact ring_eq [x]

/-- Image `A ε` of a sign vector, where `A` has rows `M (q s)`. -/
def vert (m : Nat) (A : Nat → Nat → K) (e : Nat → Bool) (s : Nat) : K := S m (fun c => bs (e c) * A s c)

/-- Auerbach basis. If the first `n` rows of `A` have a dual family, some `n` sign vertices
`b 0, …, b (n-1)` of the zonotope span it with all coefficients in `[-1, 1]`. -/
theorem auerbach_vertices {n m : Nat} (A X : Nat → Nat → K)
    (hX : ∀ s, s < n → ∀ t, t < n → ip m (A s) (X t) = if s = t then 1 else 0) :
    ∃ t : Nat → Nat → Bool, ∀ e : Nat → Bool, ∃ a : Nat → K, (∀ l, l < n → ab (a l) ≤ 1) ∧
      ∀ s, s < n → vert m A e s = S n (fun l => a l * vert m A (t l) s) := by
  -- `row σ j` is the `j`-th sign block of a flat boolean sequence
  let row : (Nat → Bool) → Nat → Nat → Bool := fun σ j c => σ (j * m + c)
  let F : (Nat → Bool) → K := fun σ => ab (det n (fun j => vert m A (row σ j)))
  obtain ⟨σ, hσ⟩ := argmax (n * m) F
  have hmax : ∀ t : Nat → Nat → Bool, ab (det n (fun j => vert m A (t j))) ≤ F σ := by
    intro t
    refine le_tr (le_eq ?_) (hσ (fun i => t (i / m) (i % m)))
    refine congrArg ab (det_congr n (fun j hj s _ => S_congr (fun c hc => ?_)))
    have e : row (trunc (n * m) (fun i => t (i / m) (i % m))) j c = t j c := by
      show (if j * m + c < n * m then t ((j * m + c) / m) ((j * m + c) % m) else false) = t j c
      have h1 : j * m + c < n * m := by
        have : (j + 1) * m ≤ n * m := Nat.mul_le_mul_right m hj
        rw [Nat.add_mul, Nat.one_mul] at this; omega
      rw [ite_eq_left h1, Nat.mul_comm j m, Nat.mul_add_div (by omega), Nat.div_eq_of_lt hc,
        Nat.mul_add_mod, Nat.mod_eq_of_lt hc, Nat.add_zero]
    rw [e]
  -- the maximum is positive: replace rows of the identity by sign vertices one at a time
  have hpos : ∀ l, l ≤ n → ∃ t : Nat → Nat → Bool, det n (fun j => if j < l then vert m A (t j) else
      fun s => if s = j then 1 else 0) ≠ 0 := by
    intro l
    induction l with
    | zero =>
      intro _
      refine ⟨fun _ _ => false, ?_⟩
      rw [det_congr n (N := fun i c => if i = c then (1 : K) else 0) (fun i _ c _ => by
        rw [ite_eq_right (Nat.not_lt_zero i)]
        rcases Decidable.em (c = i) with q | q
        · rw [ite_eq_left q, ite_eq_left q.symm]
        · rw [ite_eq_right q, ite_eq_right (fun h => q h.symm)])]
      exact det_one_ne n
    | succ l ih =>
      intro hl
      obtain ⟨t, ht⟩ := ih (by omega)
      let M0 : Nat → Nat → K := fun j => if j < l then vert m A (t j) else fun s => if s = j then 1 else 0
      have ht : det n M0 ≠ 0 := ht
      obtain ⟨w, hw⟩ := det_functional n M0 l (by omega)
      -- `φ c` is the functional applied to column `c` of `A`
      let φ : Nat → K := fun c => S n (fun s => w s * A s c)
      have hφ : ∀ x : Nat → K, S n (fun s => w s * S m (fun c => x c * A s c)) = S m (fun c => x c * φ c) := by
        intro x
        have e1 : S n (fun s => w s * S m (fun c => x c * A s c)) =
            S n (fun s => S m (fun c => x c * (w s * A s c))) := S_congr (fun s _ => by
          rw [← S_mul]; exact S_congr (fun c _ => ring_eq [w s, x c, A s c]))
        rw [e1, S_swap]
        exact S_congr (fun c _ => S_mul _ _ _)
      have h1 : det n M0 = S m (fun c => X l c * φ c) := by
        rw [← hφ, ← upd_self M0 l, hw]
        refine S_congr (fun s hs => ?_)
        congr 1
        show (if l < l then vert m A (t l) else fun s => if s = l then 1 else 0) s = _
        rw [ite_eq_right (Nat.lt_irrefl l)]
        show (if s = l then (1 : K) else 0) = _
        rw [← hX s hs l (by omega)]
        exact S_congr (fun c _ => CSemi.mul_comm _ _)
      have h2 : 0 < S m (fun c => ab (φ c)) := by
        refine lt_of_le_ne (S_nn (fun _ _ => ab_nn _)) (fun h => ht ?_)
        rw [h1]
        exact S_zero (fun c hc => by
          rw [ab_eq_zero (S_all_zero (fun _ _ => ab_nn _) (le_eq h) c hc)]; exact ring_eq [X l c])
      refine ⟨fun j => if j = l then fun c => sg (φ c) else t j, fun h => ?_⟩
      rw [det_congr n (N := upd M0 l (vert m A (fun c => sg (φ c)))) (fun j _ s _ => by
        show (if j < l + 1 then vert m A (if j = l then (fun c => sg (φ c)) else t j)
          else fun s => if s = j then 1 else 0) s = _
        rcases Decidable.em (j = l) with q | q
        · rw [ite_eq_left (by omega), ite_eq_left q, q, upd_same]
        · rw [upd_ne _ q, ite_eq_right q]
          show _ = (if j < l then vert m A (t j) else fun s => if s = j then 1 else 0) s
          rcases Decidable.em (j < l) with q' | q'
          · rw [ite_eq_left q', ite_eq_left (by omega)]
          · rw [ite_eq_right q', ite_eq_right (by omega)]), hw] at h
      have h3 : S n (fun s => w s * vert m A (fun c => sg (φ c)) s) = S m (fun c => ab (φ c)) := by
        refine (hφ (fun c => bs (sg (φ c)))).trans (S_congr (fun c _ => bs_sg _))
      rw [h3] at h
      exact ne_of_lt' h2 h
  let b : Nat → Nat → K := fun j => vert m A (row σ j)
  have hFpos : 0 < ab (det n b) := by
    obtain ⟨t, ht⟩ := hpos n (Nat.le_refl n)
    refine lt_of_lt_of_le' (ab_pos ht) (le_tr (le_eq ?_) (hmax t))
    exact congrArg ab (det_congr n (fun j hj s _ => by rw [ite_eq_left hj]))
  have hdne : det n b ≠ 0 := fun h => by rw [h, ab_zero] at hFpos; exact lt_irrefl' hFpos
  refine ⟨row σ, fun e => ?_⟩
  obtain ⟨a, ha⟩ := det_span hdne (vert m A e)
  refine ⟨a, fun l hl => ?_, ha⟩
  have h1 := det_replace hl b a (vert m A e) ha
  have h2 : ab (det n (upd b l (vert m A e))) ≤ ab (det n b) := by
    refine le_tr (le_eq ?_) (hmax (fun j => if j = l then e else row σ j))
    congr 2
    funext j
    rcases Decidable.em (j = l) with q | q
    · rw [ite_eq_left q, q, upd_same]
    · rw [ite_eq_right q, upd_ne _ q]
  rw [h1, ab_mul] at h2
  refine le_of_mul_le hFpos (le_tr (le_eq (CSemi.mul_comm _ _)) (le_tr h2 (le_eq ?_)))
  exact ring_eq [ab (det n b)]
end
end ZRC
