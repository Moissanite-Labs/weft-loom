prelude
import Init.Core
import Init.NotationExtra
import Init.Tactics
import Init.RCases
import Init.Data.Nat.Basic
import Init.Data.Int.Basic

private theorem isub_eq_add_neg (a b : Int) : a - b = a + -b := rfl

private theorem ineg_neg (a : Int) : - -a = a := by
  cases a with
  | ofNat n =>
    cases n with
    | zero => rfl
    | succ n => rfl
  | negSucc n => rfl

private theorem iadd_zero (a : Int) : a + 0 = a := by
  cases a with
  | ofNat n =>
    show Int.ofNat (n + 0) = Int.ofNat n
    rw [Nat.add_zero]
  | negSucc n => rfl

private theorem none_mul_priv (n : Nat) : 1 * n = n := by
  rw [Nat.mul_comm, Nat.mul_one]

private theorem ione_mul (a : Int) : 1 * a = a := by
  cases a with
  | ofNat n =>
    show Int.ofNat (1 * n) = Int.ofNat n
    rw [none_mul_priv]
  | negSucc n =>
    show Int.negOfNat (1 * Nat.succ n) = Int.negSucc n
    rw [none_mul_priv]
    rfl

private theorem isubNatNat_eq_zero {m n : Nat} (h : n - m = 0) :
    Int.subNatNat m n = Int.ofNat (m - n) := by
  unfold Int.subNatNat
  rw [h]

private theorem isubNatNat_eq_succ {m n k : Nat} (h : n - m = Nat.succ k) :
    Int.subNatNat m n = Int.negSucc k := by
  unfold Int.subNatNat
  rw [h]

private theorem ineg_eq_neg_one_mul (a : Int) : -a = -1 * a := by
  cases a with
  | ofNat n =>
    cases n with
    | zero => rfl
    | succ n =>
      show Int.negSucc n = Int.negOfNat (1 * Nat.succ n)
      rw [none_mul_priv]
      rfl
  | negSucc n =>
    show Int.ofNat (Nat.succ n) = Int.ofNat (1 * Nat.succ n)
    rw [none_mul_priv]

/-!
# Exact Orthogonal-Subspace Continual-Learning Forgetting Cut Certificate

Pure-`Init` Lean 4 formalization (targeted `Init.*` modules only, constructive kernel proofs)
of the exact algebraic laws governing orthogonal-subspace continual-learning weight updates over `Int`:

1. **Arbitrary-Dimension `(d, r)` Nullspace Projection & Exact Zero-Forgetting Laws:**
   Symmetry, scaled idempotence, mutual orthogonality, trace-rank decomposition, annihilation of
   old-task spans `U α`, exact single- and multi-step zero forgetting `(W + ΔW P_perp)(U α) = W(U α)`,
   and exact Pythagorean Frobenius energy decomposition.
2. **Arbitrary-Dimension Two-Subspace Projector Interference Identity & Sharp Optimality Bounds:**
   Exact identity `2 tr(P) + 2 c tr(Q) - ||P + Q||_F^2 = tr(P) + (2 c - 1) tr(Q) - 2 tr(P Q)`,
   exact quadratic forgetting cost `||P Q||_F^2 = tr(P Q) >= 0`, uniqueness of the zero-overlap
   maximum, strict penalty for any nonzero overlap, arbitrary-dimension Frobenius Cauchy-Schwarz,
   and cleared-denominator scaled-projector extensions.
3. **Dimension Pigeonhole Capacity Floor & Impossibility Certificates:**
   Exact complement identity `tr(P Q) = (tr(P) + tr(Q) - d) + ||(I - P)(I - Q)||_F^2`,
   capacity floor `tr(P Q) >= r_A + r_B - d`, exact zero-forgetting impossibility whenever
   `r_A + r_B > d` (unit-scale, cleared-denominator scaled, and explicit Gram-basis forms),
   strict objective ceiling under capacity overflow, and 3-task pairwise-orthogonal capacity bound.
4. **Explicit Closed-Form Low-Dimensional Models & Parametric Ill-Conditioned Läuchli Stability:**
   Explicit `d = 2` (`r = 1`), `d = 3` (`r = 1` and `r = 2` `2 x 2` Gram-adjugate duality
   `Δ I_3 - U adj(G) U^T = (u x v)(u x v)^T`), and universal `3 x 2` and `4 x 3` Läuchli
   Gram-determinant positivity (`2 s^2 + 1 > 0` and `3 s^2 + 1 > 0` for all `s : Int`) with
   exact zero forgetting across arbitrary condition scales.
-/

/-! ## Private Axiom-Free `Nat` / `Int` Ring & Order Foundation -/

private theorem nsub_eq_zero_of_le : ∀ (m : Nat), ∀ (n : Nat), n ≤ m → n - m = 0 := by
  intro m
  induction m with
  | zero =>
    intro n h
    cases n with
    | zero => rfl
    | succ k => cases h
  | succ m ih =>
    intro n h
    cases n with
    | zero => exact Nat.zero_sub _
    | succ k =>
      rw [Nat.succ_sub_succ_eq_sub]
      exact ih k (Nat.le_of_succ_le_succ h)

private theorem nle_of_sub_eq_zero : ∀ (m : Nat), ∀ (n : Nat), n - m = 0 → n ≤ m := by
  intro m
  induction m with
  | zero =>
    intro n h
    cases n with
    | zero => exact Nat.le_refl 0
    | succ k =>
      have h2 : Nat.succ k = 0 := h
      cases h2
  | succ m ih =>
    intro n h
    cases n with
    | zero => exact Nat.zero_le _
    | succ k =>
      rw [Nat.succ_sub_succ_eq_sub] at h
      exact Nat.succ_le_succ (ih k h)

private theorem nnot_succ_le_self : ∀ (m : Nat), ¬ Nat.succ m ≤ m := by
  intro m
  induction m with
  | zero =>
    intro h
    cases h
  | succ m ih =>
    intro h
    exact ih (Nat.le_of_succ_le_succ h)

private theorem nsub_ne_zero_of_lt : ∀ (n : Nat), ∀ (m : Nat), m < n → n - m ≠ 0 := by
  intro n
  induction n with
  | zero =>
    intro m h
    cases h
  | succ n ih =>
    intro m h heq
    cases m with
    | zero =>
      have h2 : Nat.succ n = 0 := heq
      cases h2
    | succ k =>
      have h3 : k < n := Nat.le_of_succ_le_succ h
      rw [Nat.succ_sub_succ_eq_sub] at heq
      exact ih k h3 heq

private theorem nsub_add_cancel_of_le : ∀ (n : Nat), ∀ (m : Nat), m ≤ n → n - m + m = n := by
  intro n
  induction n with
  | zero =>
    intro m h
    cases m with
    | zero => rfl
    | succ k => cases h
  | succ n ih =>
    intro m h
    cases m with
    | zero => rfl
    | succ k =>
      have h2 : n - k + k = n := ih k (Nat.le_of_succ_le_succ h)
      rw [Nat.succ_sub_succ_eq_sub]
      show Nat.succ (n - k + k) = Nat.succ n
      rw [h2]

private theorem nsub_sub : ∀ (c : Nat), ∀ (a b : Nat), a - b - c = a - (b + c) := by
  intro c
  induction c with
  | zero =>
    intro a b
    rw [Nat.add_zero, Nat.sub_zero]
  | succ c ih =>
    intro a b
    rw [Nat.sub_succ, ih a b]
    show Nat.pred (a - (b + c)) = a - Nat.succ (b + c)
    rw [Nat.sub_succ]

private theorem npos_of_sub_ne_zero : ∀ (a c : Nat), c < a → 0 < a - c := by
  intro a c h
  cases hcd : a - c with
  | zero =>
    have hle : a ≤ c := nle_of_sub_eq_zero c a hcd
    have hlt : Nat.succ c ≤ a := h
    exact absurd (Nat.le_trans hlt hle) (nnot_succ_le_self c)
  | succ k => exact Nat.succ_pos k

private theorem nsucc_add : ∀ (b x : Nat), Nat.succ x + b = Nat.succ (x + b) := by
  intro b
  induction b with
  | zero => intro x; rfl
  | succ b ih =>
    intro x
    have h1 : Nat.succ x + Nat.succ b = Nat.succ (Nat.succ x + b) := rfl
    have h2 : Nat.succ (x + Nat.succ b) = Nat.succ (Nat.succ (x + b)) := rfl
    rw [h1, h2, ih x]

private theorem npred_add_of_pos : ∀ (x b : Nat), 0 < x → (x + b).pred = x.pred + b := by
  intro x b hx
  cases x with
  | zero => cases hx
  | succ x =>
    rw [nsucc_add, Nat.pred_succ, Nat.pred_succ]

private theorem nadd_sub_assoc_of_le : ∀ (c : Nat), ∀ (a b : Nat), c ≤ a → a + b - c = (a - c) + b := by
  intro c
  induction c with
  | zero =>
    intro a b _h
    rfl
  | succ c ih =>
    intro a b h
    have hpos : 0 < a - c := npos_of_sub_ne_zero a c h
    have step1 : a + b - Nat.succ c = (a + b - c).pred := Nat.sub_succ _ _
    have step2 : a - Nat.succ c = (a - c).pred := Nat.sub_succ _ _
    have hle : c ≤ a := by
      cases a with
      | zero => cases h
      | succ a' => exact Nat.le_trans (Nat.le_of_succ_le_succ h) (Nat.le_succ _)
    rw [step1, step2, ih a b hle]
    exact npred_add_of_pos (a - c) b hpos

private theorem nadd_le_add_left_own : ∀ (k : Nat), ∀ {a b : Nat}, a ≤ b → k + a ≤ k + b := by
  intro k a b h
  induction h with
  | refl => exact Nat.le_refl _
  | step _ ih =>
    have h1 : ∀ x : Nat, k + Nat.succ x = Nat.succ (k + x) := fun x => rfl
    rw [h1]
    exact Nat.le_trans ih (Nat.le_succ _)

private theorem nadd_le_add_right_own : ∀ (k : Nat), ∀ {a b : Nat}, a ≤ b → a + k ≤ b + k := by
  intro k a b h
  rw [Nat.add_comm a k, Nat.add_comm b k]
  exact nadd_le_add_left_own k h

private theorem nadd_le_add_own : ∀ {a b c d : Nat}, a ≤ b → c ≤ d → a + c ≤ b + d := by
  intro a b c d hab hcd
  exact Nat.le_trans (nadd_le_add_right_own c hab) (nadd_le_add_left_own b hcd)

private theorem nmul_le_mul_left_own : ∀ (a : Nat), ∀ {b c : Nat}, b ≤ c → a * b ≤ a * c := by
  intro a
  induction a with
  | zero =>
    intro b c _h
    rw [Nat.zero_mul, Nat.zero_mul]
    exact Nat.le_refl 0
  | succ a ih =>
    intro b c h
    rw [Nat.succ_mul, Nat.succ_mul]
    have h2 : a * b ≤ a * c := ih h
    exact nadd_le_add_own h2 h

private theorem nadd_sub_cancel_own : ∀ (m n : Nat), m + n - n = m := by
  intro m n
  induction n with
  | zero =>
    rw [Nat.add_zero, Nat.sub_zero]
  | succ n ih =>
    have h1 : m + Nat.succ n = Nat.succ (m + n) := rfl
    rw [h1, Nat.succ_sub_succ_eq_sub]
    exact ih

private theorem nsub_sub_swap : ∀ (k n m : Nat), n ≤ k → m - (k - n) = m + n - k := by
  intro k
  induction k with
  | zero =>
    intro n m h
    cases n with
    | zero => rw [Nat.add_zero, Nat.sub_zero]
    | succ k => cases h
  | succ k ih =>
    intro n m h
    cases n with
    | zero =>
      rw [Nat.sub_zero (Nat.succ k), Nat.add_zero m]
    | succ n =>
      have h2 : n ≤ k := Nat.le_of_succ_le_succ h
      have h3 : m + Nat.succ n = Nat.succ (m + n) := rfl
      rw [Nat.succ_sub_succ_eq_sub, h3, Nat.succ_sub_succ_eq_sub]
      exact ih n m h2

private theorem nadd_le_add_iff_right : ∀ (k a b : Nat), a + k ≤ b + k ↔ a ≤ b := by
  intro k
  induction k with
  | zero => intro a b; exact Iff.rfl
  | succ k ih =>
    intro a b
    have h1 : ∀ x : Nat, x + Nat.succ k = Nat.succ (x + k) := fun x => rfl
    rw [h1 a, h1 b]
    constructor
    · intro h
      exact (ih a b).mp (Nat.le_of_succ_le_succ h)
    · intro h
      exact Nat.succ_le_succ ((ih a b).mpr h)

private theorem nsub_le_of_add_le : ∀ {k m n : Nat}, k ≤ m + n → n ≤ k → k - n ≤ m := by
  intro k m n h1 h2
  have h3 : k - n + n = k := nsub_add_cancel_of_le k n h2
  rw [← h3] at h1
  exact (nadd_le_add_iff_right n (k - n) m).mp h1

private theorem nmul_sub_own : ∀ (a b c : Nat), a * (b - c) = a * b - a * c := by
  intro a
  induction a with
  | zero =>
    intro b c
    rw [Nat.zero_mul, Nat.zero_mul, Nat.zero_mul]
  | succ a ih =>
    intro b c
    rw [Nat.succ_mul, Nat.succ_mul, Nat.succ_mul, ih]
    rcases Nat.le_total b c with hbc | hcb
    · rw [nsub_eq_zero_of_le c b hbc,
        nsub_eq_zero_of_le (a * c) (a * b) (nmul_le_mul_left_own a hbc),
        nsub_eq_zero_of_le (a * c + c) (a * b + b) (nadd_le_add_own (nmul_le_mul_left_own a hbc) hbc)]
    · have stepA : (a * b + b) - (a * c + c) = ((a * b + b) - c) - a * c := by
        rw [Nat.add_comm (a * c) c, ← nsub_sub]
      have stepB : (a * b + b) - c = (b - c) + a * b := by
        rw [Nat.add_comm (a * b) b]
        exact nadd_sub_assoc_of_le c b (a * b) hcb
      have stepC : ((b - c) + a * b) - a * c = (b - c) + (a * b - a * c) := by
        rw [Nat.add_comm (b - c) (a * b), nadd_sub_assoc_of_le (a * c) (a * b) (b - c) (nmul_le_mul_left_own a hcb),
          Nat.add_comm (a * b - a * c) (b - c)]
      rw [stepA, stepB, stepC, Nat.add_comm (a * b - a * c) (b - c)]

private theorem nmul_lt_mul_right_succ : ∀ (k : Nat), ∀ {m n : Nat}, m < n → m * Nat.succ k < n * Nat.succ k := by
  intro k
  induction k with
  | zero =>
    intro m n h
    rw [Nat.mul_one, Nat.mul_one]
    exact h
  | succ k ih =>
    intro m n h
    have h1 : m * Nat.succ (Nat.succ k) = m * Nat.succ k + m := rfl
    have h2 : n * Nat.succ (Nat.succ k) = n * Nat.succ k + n := rfl
    have hmn : m ≤ n := Nat.le_trans (Nat.le_succ m) h
    rw [h1, h2]
    have h3 : Nat.succ (m * Nat.succ k + m) ≤ n * Nat.succ k + n := by
      rw [← nsucc_add]
      exact Nat.le_trans (nadd_le_add_right_own m (ih h)) (nadd_le_add_own (Nat.le_refl _) hmn)
    exact h3

private theorem isubNatNat_of_le : ∀ {m n : Nat}, n ≤ m → Int.subNatNat m n = Int.ofNat (m - n) := by
  intro m n h
  exact isubNatNat_eq_zero (nsub_eq_zero_of_le m n h)

private theorem isubNatNat_of_gt : ∀ {m n : Nat}, m < n →
    ∃ k, n - m = Nat.succ k ∧ Int.subNatNat m n = Int.negSucc k := by
  intro m n h
  cases hnm : n - m with
  | zero =>
    exact absurd hnm (nsub_ne_zero_of_lt n m h)
  | succ k =>
    refine ⟨k, ?_, ?_⟩
    · rfl
    · exact isubNatNat_eq_succ hnm

private theorem nle_add_left_self : ∀ (m n : Nat), n ≤ m + n := by
  intro m
  induction m with
  | zero =>
    intro n
    rw [Nat.zero_add]
    exact Nat.le_refl n
  | succ m ih =>
    intro n
    rw [Nat.add_comm (Nat.succ m) n]
    show n ≤ Nat.succ (n + m)
    rw [Nat.add_comm n m]
    exact Nat.le_trans (ih n) (Nat.le_succ _)

private theorem nle_add_right_self : ∀ (k m : Nat), k ≤ k + m := by
  intro k m
  induction m with
  | zero =>
    rw [Nat.add_zero]
    exact Nat.le_refl k
  | succ m ih =>
    show k ≤ Nat.succ (k + m)
    exact Nat.le_trans ih (Nat.le_succ _)

private theorem nlt_sub_of_add_lt : ∀ {k m n : Nat}, m + n < k → m < k - n := by
  intro k m n h
  have hnk : n ≤ k := Nat.le_trans (nle_add_left_self m n) (Nat.le_trans (Nat.le_succ _) h)
  have hcancel : k - n + n = k := nsub_add_cancel_of_le k n hnk
  rcases Nat.le_total (k - n) m with hle | hle
  · exfalso
    have h2 : k - n + n ≤ m + n := nadd_le_add_right_own n hle
    rw [hcancel] at h2
    exact nnot_succ_le_self k (Nat.le_trans (Nat.succ_le_succ h2) h)
  · rcases Nat.lt_or_eq_of_le hle with hlt | heq
    · exact hlt
    · exfalso
      subst heq
      rw [hcancel] at h
      exact nnot_succ_le_self k h

private theorem hofNat_add_subNatNat : ∀ (m n k : Nat),
    Int.ofNat m + Int.subNatNat n k = Int.subNatNat (m + n) k := by
  intro m n k
  rcases Nat.le_total k n with hkn | hkn
  · rw [isubNatNat_of_le hkn, isubNatNat_of_le (Nat.le_trans hkn (nle_add_left_self m n))]
    show Int.ofNat (m + (n - k)) = Int.ofNat (m + n - k)
    rw [Nat.add_comm m (n - k), ← nadd_sub_assoc_of_le k n m hkn, Nat.add_comm n m]
  · rcases Nat.lt_or_eq_of_le hkn with hlt | heq
    · obtain ⟨j, hj, hsub⟩ := isubNatNat_of_gt hlt
      rw [hsub]
      show Int.subNatNat m (Nat.succ j) = Int.subNatNat (m + n) k
      rw [← hj]
      rcases Nat.le_total k (m + n) with h1 | h1
      · rw [isubNatNat_of_le h1, isubNatNat_of_le (nsub_le_of_add_le h1 hkn),
          nsub_sub_swap k n m hkn]
      · rcases Nat.lt_or_eq_of_le h1 with hlt2 | heq2
        · obtain ⟨t, ht, hsub2⟩ := isubNatNat_of_gt hlt2
          obtain ⟨s, hs, hsub3⟩ :=
            isubNatNat_of_gt (show m < k - n from nlt_sub_of_add_lt hlt2)
          have hst : Nat.succ s = Nat.succ t := by
            rw [← hs, ← ht, nsub_sub, Nat.add_comm n m]
          have hst2 : s = t := Nat.succ.inj hst
          subst hst2
          rw [hsub3, hsub2]
        · have hle1 : k ≤ m + n := by
            rw [← heq2]
            exact Nat.le_refl _
          have hle2 : m + n ≤ k := by
            rw [heq2]
            exact Nat.le_refl _
          have hkm : k - n = m := by
            rw [← heq2]
            exact nadd_sub_cancel_own m n
          rw [hkm, isubNatNat_of_le (Nat.le_refl m), nsub_eq_zero_of_le m m (Nat.le_refl m),
            isubNatNat_of_le hle1, nsub_eq_zero_of_le k (m + n) hle2]
    · subst heq
      rw [isubNatNat_of_le (Nat.le_refl n), isubNatNat_of_le (nle_add_left_self m n),
        nsub_eq_zero_of_le n n (Nat.le_refl n)]
      show Int.ofNat (m + 0) = Int.ofNat (m + n - n)
      rw [Nat.add_zero, nadd_sub_cancel_own]

private theorem hnegSucc_add_subNatNat : ∀ (m n k : Nat),
    Int.negSucc m + Int.subNatNat n k = Int.subNatNat n (k + Nat.succ m) := by
  intro m n k
  rcases Nat.le_total k n with hkn | hkn
  · rw [isubNatNat_of_le hkn]
    show Int.subNatNat (n - k) (Nat.succ m) = Int.subNatNat n (k + Nat.succ m)
    rcases Nat.le_total (k + Nat.succ m) n with h1 | h1
    · have hle : Nat.succ m ≤ n - k := by
        have h2 : Nat.succ m + k ≤ (n - k) + k := by
          rw [nsub_add_cancel_of_le n k hkn, Nat.add_comm (Nat.succ m) k]
          exact h1
        exact (nadd_le_add_iff_right k (Nat.succ m) (n - k)).mp h2
      rw [isubNatNat_of_le hle, isubNatNat_of_le h1, nsub_sub]
    · rcases Nat.lt_or_eq_of_le h1 with hlt | heq
      · obtain ⟨t, ht, hsubR⟩ := isubNatNat_of_gt hlt
        have hnot : ¬ Nat.succ m ≤ n - k := by
          intro hle
          have h2 : Nat.succ m + k ≤ n := by
            have h3 : Nat.succ m + k ≤ (n - k) + k := nadd_le_add_right_own k hle
            rwa [nsub_add_cancel_of_le n k hkn] at h3
          rw [Nat.add_comm (Nat.succ m) k] at h2
          exact nnot_succ_le_self n (Nat.le_trans hlt h2)
        have hlt2 : n - k < Nat.succ m := by
          rcases Nat.le_total (Nat.succ m) (n - k) with hle | hle
          · exact absurd hle hnot
          · rcases Nat.lt_or_eq_of_le hle with hlt3 | heq3
            · exact hlt3
            · exfalso
              have h4 : (n - k) + k = n := nsub_add_cancel_of_le n k hkn
              have h5 : (n - k) + k = k + Nat.succ m := by
                rw [heq3, Nat.add_comm (Nat.succ m) k]
              rw [h4] at h5
              rw [h5] at hlt
              exact nnot_succ_le_self (k + Nat.succ m) hlt
        obtain ⟨s, hs, hsubL⟩ := isubNatNat_of_gt hlt2
        have hst : Nat.succ s = Nat.succ t := by
          rw [← hs, ← ht, nsub_sub_swap n k (Nat.succ m) hkn, Nat.add_comm (Nat.succ m) k]
        have hst2 : s = t := Nat.succ.inj hst
        subst hst2
        rw [hsubL, hsubR]
      · subst heq
        rw [Nat.add_comm k (Nat.succ m), nadd_sub_cancel_own,
          isubNatNat_of_le (Nat.le_refl (Nat.succ m)), nsub_eq_zero_of_le (Nat.succ m) (Nat.succ m) (Nat.le_refl _),
          isubNatNat_of_le (Nat.le_refl (Nat.succ m + k)),
          nsub_eq_zero_of_le (Nat.succ m + k) (Nat.succ m + k) (Nat.le_refl _)]
  · rcases Nat.lt_or_eq_of_le hkn with hlt | heq
    · obtain ⟨j, hj, hsub⟩ := isubNatNat_of_gt hlt
      rw [hsub]
      show Int.negSucc (Nat.succ (m + j)) = Int.subNatNat n (k + Nat.succ m)
      have hlt2 : n < k + Nat.succ m :=
        Nat.le_trans hlt (nle_add_right_self k (Nat.succ m))
      obtain ⟨t, ht, hsubR⟩ := isubNatNat_of_gt hlt2
      rw [hsubR]
      have hk : k = (k - n) + n := (nsub_add_cancel_of_le k n hkn).symm
      have hst : Nat.succ t = Nat.succ (Nat.succ (m + j)) := by
        rw [← ht, hk, hj]
        have hrear : Nat.succ j + n + Nat.succ m = (Nat.succ j + Nat.succ m) + n := by
          rw [Nat.add_assoc, Nat.add_comm n (Nat.succ m), ← Nat.add_assoc]
        rw [hrear, nadd_sub_cancel_own, nsucc_add]
        show Nat.succ (Nat.succ (j + m)) = Nat.succ (Nat.succ (m + j))
        rw [Nat.add_comm j m]
      have hst2 : t = Nat.succ (m + j) := Nat.succ.inj hst
      subst hst2
      rfl
    · subst heq
      rw [isubNatNat_of_le (Nat.le_refl n), nsub_eq_zero_of_le n n (Nat.le_refl n)]
      show Int.subNatNat 0 (Nat.succ m) = Int.subNatNat n (n + Nat.succ m)
      obtain ⟨t, ht, hsubR⟩ := isubNatNat_of_gt (show n < n + Nat.succ m from by
        show Nat.succ n ≤ Nat.succ (n + m)
        exact Nat.succ_le_succ (nle_add_right_self n m))
      rw [Nat.add_comm n (Nat.succ m), nadd_sub_cancel_own] at ht
      have hmt : m = t := Nat.succ.inj ht
      subst hmt
      obtain ⟨j, hj, hsubL⟩ := isubNatNat_of_gt (Nat.succ_pos m)
      rw [Nat.sub_zero] at hj
      have hmj : m = j := Nat.succ.inj hj
      subst hmj
      rw [hsubL, hsubR]

private theorem iadd_comm_thm : ∀ (a b : Int), a + b = b + a := by
  intro a b
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      show Int.ofNat (m + n) = Int.ofNat (n + m)
      rw [Nat.add_comm m n]
    | negSucc n => rfl
  | negSucc m =>
    cases b with
    | ofNat n => rfl
    | negSucc n =>
      show Int.negSucc (Nat.succ (m + n)) = Int.negSucc (Nat.succ (n + m))
      rw [Nat.add_comm m n]

private theorem imul_comm_thm : ∀ (a b : Int), a * b = b * a := by
  intro a b
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      show Int.ofNat (m * n) = Int.ofNat (n * m)
      rw [Nat.mul_comm m n]
    | negSucc n =>
      show Int.negOfNat (m * Nat.succ n) = Int.negOfNat (Nat.succ n * m)
      rw [Nat.mul_comm m (Nat.succ n)]
  | negSucc m =>
    cases b with
    | ofNat n =>
      show Int.negOfNat (Nat.succ m * n) = Int.negOfNat (n * Nat.succ m)
      rw [Nat.mul_comm (Nat.succ m) n]
    | negSucc n =>
      show Int.ofNat (Nat.succ m * Nat.succ n) = Int.ofNat (Nat.succ n * Nat.succ m)
      rw [Nat.mul_comm (Nat.succ m) (Nat.succ n)]

private theorem hsubNatNat_add_ofNat : ∀ (m n k : Nat),
    Int.subNatNat m n + Int.ofNat k = Int.subNatNat (m + k) n := by
  intro m n k
  rw [iadd_comm_thm (Int.subNatNat m n) (Int.ofNat k), hofNat_add_subNatNat, Nat.add_comm k m]

private theorem hsubNatNat_add_negSucc : ∀ (m n k : Nat),
    Int.subNatNat m n + Int.negSucc k = Int.subNatNat m (n + Nat.succ k) := by
  intro m n k
  rw [iadd_comm_thm (Int.subNatNat m n) (Int.negSucc k), hnegSucc_add_subNatNat]

private theorem hneg_subNatNat : ∀ (x y : Nat), -Int.subNatNat x y = Int.subNatNat y x := by
  intro x y
  rcases Nat.le_total y x with h | h
  · rw [isubNatNat_of_le h]
    show Int.negOfNat (x - y) = Int.subNatNat y x
    rcases Nat.lt_or_eq_of_le h with hlt | heq
    · obtain ⟨j, hj, hsub⟩ := isubNatNat_of_gt hlt
      rw [hj, hsub]
      rfl
    · subst heq
      rw [isubNatNat_of_le (Nat.le_refl y), nsub_eq_zero_of_le y y (Nat.le_refl y)]
      exact rfl
  · rcases Nat.lt_or_eq_of_le h with hlt | heq
    · obtain ⟨j, hj, hsub⟩ := isubNatNat_of_gt hlt
      rw [hsub, isubNatNat_of_le h, hj]
      rfl
    · subst heq
      rw [isubNatNat_of_le (Nat.le_refl x), nsub_eq_zero_of_le x x (Nat.le_refl x)]
      exact rfl

private theorem hnegOfNat_mul_ofNat : ∀ (t k : Nat),
    Int.negOfNat t * Int.ofNat k = Int.negOfNat (t * k) := by
  intro t k
  cases t with
  | zero =>
    show Int.ofNat (0 * k) = Int.negOfNat (0 * k)
    rw [Nat.zero_mul]
    exact rfl
  | succ t =>
    show Int.negOfNat (Nat.succ t * k) = Int.negOfNat (Nat.succ t * k)
    rfl

private theorem hofNat_mul_negOfNat : ∀ (m t : Nat),
    Int.ofNat m * Int.negOfNat t = Int.negOfNat (m * t) := by
  intro m t
  cases t with
  | zero =>
    show Int.ofNat (m * 0) = Int.negOfNat (m * 0)
    rw [Nat.mul_zero]
    exact rfl
  | succ t =>
    show Int.negOfNat (m * Nat.succ t) = Int.negOfNat (m * Nat.succ t)
    rfl

private theorem hnegOfNat_mul_negSucc : ∀ (t k : Nat),
    Int.negOfNat t * Int.negSucc k = Int.ofNat (t * Nat.succ k) := by
  intro t k
  cases t with
  | zero =>
    show Int.negOfNat (0 * Nat.succ k) = Int.ofNat (0 * Nat.succ k)
    rw [Nat.zero_mul]
    exact rfl
  | succ t =>
    show Int.ofNat (Nat.succ t * Nat.succ k) = Int.ofNat (Nat.succ t * Nat.succ k)
    rfl

private theorem hnegSucc_mul_negOfNat : ∀ (m t : Nat),
    Int.negSucc m * Int.negOfNat t = Int.ofNat (Nat.succ m * t) := by
  intro m t
  cases t with
  | zero =>
    show Int.negOfNat (Nat.succ m * 0) = Int.ofNat (Nat.succ m * 0)
    rw [Nat.mul_zero]
    exact rfl
  | succ t =>
    show Int.ofNat (Nat.succ m * Nat.succ t) = Int.ofNat (Nat.succ m * Nat.succ t)
    rfl

private theorem hneg_negOfNat : ∀ (t : Nat), -Int.negOfNat t = Int.ofNat t := by
  intro t
  cases t with
  | zero => rfl
  | succ t =>
    show Int.ofNat (Nat.succ t) = Int.ofNat (Nat.succ t)
    rfl

private theorem hofNat_add_negOfNat : ∀ (x y : Nat),
    Int.ofNat x + Int.negOfNat y = Int.subNatNat x y := by
  intro x y
  cases y with
  | zero =>
    show Int.ofNat x = Int.subNatNat x 0
    rw [isubNatNat_of_le (Nat.zero_le x), Nat.sub_zero]
  | succ y =>
    show Int.subNatNat x (Nat.succ y) = Int.subNatNat x (Nat.succ y)
    rfl

private theorem hnegOfNat_add_ofNat : ∀ (x y : Nat),
    Int.negOfNat x + Int.ofNat y = -Int.subNatNat x y := by
  intro x y
  rw [hneg_subNatNat x y]
  cases x with
  | zero =>
    show Int.ofNat (0 + y) = Int.subNatNat y 0
    rw [Nat.zero_add, isubNatNat_of_le (Nat.zero_le y), Nat.sub_zero]
  | succ x =>
    show Int.subNatNat y (Nat.succ x) = Int.subNatNat y (Nat.succ x)
    rfl

private theorem hnegOfNat_add_negOfNat : ∀ (x y : Nat),
    Int.negOfNat x + Int.negOfNat y = Int.negOfNat (x + y) := by
  intro x y
  cases x with
  | zero =>
    cases y with
    | zero => exact rfl
    | succ y =>
      rw [Nat.zero_add]
      exact rfl
  | succ x =>
    cases y with
    | zero =>
      rw [Nat.add_zero]
      exact rfl
    | succ y =>
      rw [nsucc_add]
      exact rfl

private theorem nsucc_ne_zero_own : ∀ (n : Nat), Nat.succ n ≠ 0 :=
  fun _ h => Nat.noConfusion h

private theorem hsubNatNat_mul_ofNat : ∀ (m n k : Nat),
    Int.subNatNat m n * Int.ofNat k = Int.subNatNat (m * k) (n * k) := by
  intro m n k
  rcases Nat.le_total n m with h | h
  · rw [isubNatNat_of_le h,
      isubNatNat_of_le (show n * k ≤ m * k from by
        rw [Nat.mul_comm n k, Nat.mul_comm m k]
        exact nmul_le_mul_left_own k h)]
    show Int.ofNat ((m - n) * k) = Int.ofNat (m * k - n * k)
    rw [Nat.mul_comm (m - n) k, nmul_sub_own, Nat.mul_comm k m, Nat.mul_comm k n]
  · rcases Nat.lt_or_eq_of_le h with hlt | heq
    · obtain ⟨j, hj, hsub⟩ := isubNatNat_of_gt hlt
      rw [hsub]
      show Int.negOfNat (Nat.succ j * k) = Int.subNatNat (m * k) (n * k)
      cases k with
      | zero =>
        rw [Nat.mul_zero (Nat.succ j), Nat.mul_zero m, Nat.mul_zero n,
          isubNatNat_of_le (Nat.le_refl 0)]
        exact rfl
      | succ k =>
        obtain ⟨t, ht, hsubR⟩ := isubNatNat_of_gt (nmul_lt_mul_right_succ k hlt)
        have heq : Nat.succ j * Nat.succ k = n * Nat.succ k - m * Nat.succ k := by
          rw [← hj, Nat.mul_comm (n - m) (Nat.succ k), nmul_sub_own,
            Nat.mul_comm (Nat.succ k) n, Nat.mul_comm (Nat.succ k) m]
        rw [hsubR, heq, ht]
        exact rfl
    · subst heq
      rw [isubNatNat_of_le (Nat.le_refl m), isubNatNat_of_le (Nat.le_refl (m * k)),
        nsub_eq_zero_of_le m m (Nat.le_refl m), nsub_eq_zero_of_le (m * k) (m * k) (Nat.le_refl _)]
      show Int.ofNat (0 * k) = Int.ofNat 0
      rw [Nat.zero_mul]

private theorem iadd_assoc_thm : ∀ (a b c : Int), (a + b) + c = a + (b + c) := by
  intro a b c
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      cases c with
      | ofNat k =>
        show Int.ofNat ((m + n) + k) = Int.ofNat (m + (n + k))
        rw [Nat.add_assoc]
      | negSucc k =>
        show Int.subNatNat (m + n) (Nat.succ k) = Int.ofNat m + Int.subNatNat n (Nat.succ k)
        rw [hofNat_add_subNatNat]
    | negSucc n =>
      cases c with
      | ofNat k =>
        show Int.subNatNat m (Nat.succ n) + Int.ofNat k = Int.ofNat m + Int.subNatNat k (Nat.succ n)
        rw [hsubNatNat_add_ofNat, hofNat_add_subNatNat]
      | negSucc k =>
        show Int.subNatNat m (Nat.succ n) + Int.negSucc k =
          Int.ofNat m + Int.negSucc (Nat.succ (n + k))
        rw [hsubNatNat_add_negSucc]
        show Int.subNatNat m (Nat.succ n + Nat.succ k) = Int.subNatNat m (Nat.succ (Nat.succ (n + k)))
        rw [nsucc_add]
        exact rfl
  | negSucc m =>
    cases b with
    | ofNat n =>
      cases c with
      | ofNat k =>
        show Int.subNatNat n (Nat.succ m) + Int.ofNat k = Int.subNatNat (n + k) (Nat.succ m)
        rw [hsubNatNat_add_ofNat]
      | negSucc k =>
        show Int.subNatNat n (Nat.succ m) + Int.negSucc k =
          Int.negSucc m + Int.subNatNat n (Nat.succ k)
        rw [hsubNatNat_add_negSucc, hnegSucc_add_subNatNat, Nat.add_comm (Nat.succ m) (Nat.succ k)]
    | negSucc n =>
      cases c with
      | ofNat k =>
        show Int.subNatNat k (Nat.succ (Nat.succ (m + n))) =
          Int.negSucc m + Int.subNatNat k (Nat.succ n)
        rw [hnegSucc_add_subNatNat, nsucc_add, Nat.add_comm m n]
        exact rfl
      | negSucc k =>
        show Int.negSucc (Nat.succ (Nat.succ (m + n) + k)) =
          Int.negSucc (Nat.succ (m + Nat.succ (n + k)))
        rw [nsucc_add, Nat.add_assoc]
        exact rfl

private theorem nmul_assoc_own : ∀ (a b c : Nat), (a * b) * c = a * (b * c) := by
  intro a b c
  induction c with
  | zero => rw [Nat.mul_zero, Nat.mul_zero, Nat.mul_zero]
  | succ c ih => rw [Nat.mul_succ, Nat.mul_succ, Nat.mul_add, ih]

private theorem imul_assoc_thm : ∀ (a b c : Int), (a * b) * c = a * (b * c) := by
  intro a b c
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      cases c with
      | ofNat k =>
        show Int.ofNat ((m * n) * k) = Int.ofNat (m * (n * k))
        rw [nmul_assoc_own]
      | negSucc k =>
        show Int.negOfNat ((m * n) * Nat.succ k) = Int.ofNat m * Int.negOfNat (n * Nat.succ k)
        rw [hofNat_mul_negOfNat, nmul_assoc_own]
    | negSucc n =>
      cases c with
      | ofNat k =>
        show Int.negOfNat (m * Nat.succ n) * Int.ofNat k =
          Int.ofNat m * Int.negOfNat (Nat.succ n * k)
        rw [hnegOfNat_mul_ofNat, hofNat_mul_negOfNat, nmul_assoc_own]
      | negSucc k =>
        show Int.negOfNat (m * Nat.succ n) * Int.negSucc k =
          Int.ofNat m * Int.ofNat (Nat.succ n * Nat.succ k)
        rw [hnegOfNat_mul_negSucc]
        show Int.ofNat ((m * Nat.succ n) * Nat.succ k) = Int.ofNat (m * (Nat.succ n * Nat.succ k))
        rw [nmul_assoc_own]
  | negSucc m =>
    cases b with
    | ofNat n =>
      cases c with
      | ofNat k =>
        show Int.negOfNat (Nat.succ m * n) * Int.ofNat k =
          Int.negOfNat (Nat.succ m * (n * k))
        rw [hnegOfNat_mul_ofNat, nmul_assoc_own]
      | negSucc k =>
        show Int.negOfNat (Nat.succ m * n) * Int.negSucc k =
          Int.negSucc m * Int.negOfNat (n * Nat.succ k)
        rw [hnegOfNat_mul_negSucc, hnegSucc_mul_negOfNat, nmul_assoc_own]
    | negSucc n =>
      cases c with
      | ofNat k =>
        show Int.ofNat (Nat.succ m * Nat.succ n) * Int.ofNat k =
          Int.negSucc m * Int.negOfNat (Nat.succ n * k)
        rw [hnegSucc_mul_negOfNat]
        show Int.ofNat ((Nat.succ m * Nat.succ n) * k) = Int.ofNat (Nat.succ m * (Nat.succ n * k))
        rw [nmul_assoc_own]
      | negSucc k =>
        show Int.negOfNat ((Nat.succ m * Nat.succ n) * Nat.succ k) =
          Int.negOfNat (Nat.succ m * (Nat.succ n * Nat.succ k))
        rw [nmul_assoc_own]

private theorem ineg_mul_thm : ∀ (a b : Int), (-a) * b = -(a * b) := by
  intro a b
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      show Int.negOfNat m * Int.ofNat n = -Int.ofNat (m * n)
      rw [hnegOfNat_mul_ofNat]
      exact rfl
    | negSucc n =>
      show Int.negOfNat m * Int.negSucc n = -Int.negOfNat (m * Nat.succ n)
      rw [hnegOfNat_mul_negSucc, hneg_negOfNat]
  | negSucc m =>
    cases b with
    | ofNat n =>
      show Int.ofNat (Nat.succ m) * Int.ofNat n = -Int.negOfNat (Nat.succ m * n)
      rw [hneg_negOfNat]
      exact rfl
    | negSucc n =>
      show Int.negOfNat (Nat.succ m * Nat.succ n) = -Int.ofNat (Nat.succ m * Nat.succ n)
      exact rfl

private theorem imul_neg_thm : ∀ (a b : Int), a * (-b) = -(a * b) := by
  intro a b
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      show Int.ofNat m * Int.negOfNat n = -Int.ofNat (m * n)
      rw [hofNat_mul_negOfNat]
      exact rfl
    | negSucc n =>
      show Int.ofNat (m * Nat.succ n) = -Int.negOfNat (m * Nat.succ n)
      rw [hneg_negOfNat]
  | negSucc m =>
    cases b with
    | ofNat n =>
      show Int.negSucc m * Int.negOfNat n = -Int.negOfNat (Nat.succ m * n)
      rw [hnegSucc_mul_negOfNat, hneg_negOfNat]
    | negSucc n =>
      show Int.negOfNat (Nat.succ m * Nat.succ n) = -Int.ofNat (Nat.succ m * Nat.succ n)
      exact rfl

private theorem inegSucc_eq : ∀ (k : Nat), Int.negSucc k = -Int.ofNat (Nat.succ k) :=
  fun _ => rfl

private theorem iadd_mul_thm : ∀ (a b c : Int), (a + b) * c = a * c + b * c := by
  intro a b c
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      cases c with
      | ofNat k =>
        show Int.ofNat ((m + n) * k) = Int.ofNat (m * k + n * k)
        rw [Nat.mul_comm (m + n) k, Nat.mul_add, Nat.mul_comm k m, Nat.mul_comm k n]
      | negSucc k =>
        show Int.negOfNat ((m + n) * Nat.succ k) =
          Int.negOfNat (m * Nat.succ k) + Int.negOfNat (n * Nat.succ k)
        rw [hnegOfNat_add_negOfNat, Nat.mul_comm (m + n) (Nat.succ k), Nat.mul_add,
          Nat.mul_comm (Nat.succ k) m, Nat.mul_comm (Nat.succ k) n]
    | negSucc n =>
      cases c with
      | ofNat k =>
        show Int.subNatNat m (Nat.succ n) * Int.ofNat k =
          Int.ofNat (m * k) + Int.negOfNat (Nat.succ n * k)
        rw [hsubNatNat_mul_ofNat, hofNat_add_negOfNat]
      | negSucc k =>
        show Int.subNatNat m (Nat.succ n) * Int.negSucc k =
          Int.negOfNat (m * Nat.succ k) + Int.ofNat (Nat.succ n * Nat.succ k)
        rw [inegSucc_eq, imul_neg_thm, hsubNatNat_mul_ofNat, hnegOfNat_add_ofNat]
  | negSucc m =>
    cases b with
    | ofNat n =>
      cases c with
      | ofNat k =>
        rw [iadd_comm_thm (Int.negSucc m) (Int.ofNat n)]
        show Int.subNatNat n (Nat.succ m) * Int.ofNat k =
          Int.negOfNat (Nat.succ m * k) + Int.ofNat (n * k)
        rw [hsubNatNat_mul_ofNat, hnegOfNat_add_ofNat, hneg_subNatNat]
      | negSucc k =>
        rw [iadd_comm_thm (Int.negSucc m) (Int.ofNat n)]
        show Int.subNatNat n (Nat.succ m) * Int.negSucc k =
          Int.ofNat (Nat.succ m * Nat.succ k) + Int.negOfNat (n * Nat.succ k)
        rw [inegSucc_eq, imul_neg_thm, hsubNatNat_mul_ofNat, hneg_subNatNat, hofNat_add_negOfNat]
    | negSucc n =>
      cases c with
      | ofNat k =>
        have hdist : Nat.succ (Nat.succ (m + n)) * k = Nat.succ m * k + Nat.succ n * k := by
          rw [show Nat.succ (Nat.succ (m + n)) = Nat.succ m + Nat.succ n from
            (congrArg Nat.succ (rfl : Nat.succ (m + n) = m + Nat.succ n)).trans
              (nsucc_add (Nat.succ n) m).symm,
            Nat.mul_comm (Nat.succ m + Nat.succ n) k, Nat.mul_add,
            Nat.mul_comm k (Nat.succ m), Nat.mul_comm k (Nat.succ n)]
        show Int.negOfNat (Nat.succ (Nat.succ (m + n)) * k) =
          Int.negOfNat (Nat.succ m * k) + Int.negOfNat (Nat.succ n * k)
        rw [hdist, hnegOfNat_add_negOfNat]
      | negSucc k =>
        have hdist : Nat.succ (Nat.succ (n + m)) * Nat.succ k =
            Nat.succ m * Nat.succ k + Nat.succ n * Nat.succ k := by
          rw [show Nat.succ (Nat.succ (n + m)) = Nat.succ n + Nat.succ m from
            (congrArg Nat.succ (rfl : Nat.succ (n + m) = n + Nat.succ m)).trans
              (nsucc_add (Nat.succ m) n).symm,
            Nat.mul_comm (Nat.succ n + Nat.succ m) (Nat.succ k), Nat.mul_add,
            Nat.mul_comm (Nat.succ k) (Nat.succ n), Nat.mul_comm (Nat.succ k) (Nat.succ m),
            Nat.add_comm (Nat.succ n * Nat.succ k) (Nat.succ m * Nat.succ k)]
        rw [iadd_comm_thm (Int.negSucc m) (Int.negSucc n)]
        show Int.ofNat (Nat.succ (Nat.succ (n + m)) * Nat.succ k) =
          Int.ofNat (Nat.succ m * Nat.succ k + Nat.succ n * Nat.succ k)
        rw [hdist]

private theorem imul_add_thm : ∀ (a b c : Int), a * (b + c) = a * b + a * c := by
  intro a b c
  rw [imul_comm_thm a (b + c), iadd_mul_thm, imul_comm_thm b a, imul_comm_thm c a]

private theorem ineg_add_rev_thm : ∀ (a b : Int), -(a + b) = -a + -b := by
  intro a b
  have h1 : -(a + b) = (-1) * (a + b) := ineg_eq_neg_one_mul (a + b)
  rw [h1, imul_add_thm, ← ineg_eq_neg_one_mul, ← ineg_eq_neg_one_mul]

private theorem iadd_neg_self_thm : ∀ (a : Int), a + -a = 0 := by
  intro a
  cases a with
  | ofNat m =>
    cases m with
    | zero => exact rfl
    | succ m =>
      show Int.subNatNat (Nat.succ m) (Nat.succ m) = Int.ofNat 0
      rw [isubNatNat_of_le (Nat.le_refl _), nsub_eq_zero_of_le _ _ (Nat.le_refl _)]
  | negSucc m =>
    show Int.subNatNat (Nat.succ m) (Nat.succ m) = Int.ofNat 0
    rw [isubNatNat_of_le (Nat.le_refl _), nsub_eq_zero_of_le _ _ (Nat.le_refl _)]

private theorem ineg_add_self_thm : ∀ (a : Int), -a + a = 0 := by
  intro a
  rw [iadd_comm_thm]
  exact iadd_neg_self_thm a

private theorem isub_self_thm : ∀ (a : Int), a - a = 0 := by
  intro a
  rw [isub_eq_add_neg]
  exact iadd_neg_self_thm a

private theorem iadd_sub_cancel_thm : ∀ (a b : Int), (a + b) - b = a := by
  intro a b
  rw [isub_eq_add_neg, iadd_assoc_thm, iadd_neg_self_thm, iadd_zero]

private theorem isub_add_cancel_thm : ∀ (a b : Int), (a - b) + b = a := by
  intro a b
  rw [isub_eq_add_neg, iadd_assoc_thm, ineg_add_self_thm, iadd_zero]

private theorem ineg_sub_rev_thm : ∀ (a b : Int), -(a - b) = b - a := by
  intro a b
  rw [isub_eq_add_neg, ineg_add_rev_thm, ineg_neg, iadd_comm_thm (-a) b,
    ← isub_eq_add_neg]

private theorem izero_le_ofNat_thm : ∀ (n : Nat), (0 : Int) ≤ Int.ofNat n :=
  fun n => Int.NonNeg.mk n

private theorem iexists_of_nonneg_thm : ∀ {x : Int}, (0 : Int) ≤ x → ∃ n, x = Int.ofNat n := by
  intro x h
  have h2 : x - 0 = x := by
    rw [isub_eq_add_neg]
    exact iadd_zero x
  have h' : Int.NonNeg (x - 0) := h
  rw [h2] at h'
  cases h' with
  | mk n => exact ⟨n, rfl⟩

private theorem inonneg_add_thm : ∀ {x y : Int}, (0 : Int) ≤ x → (0 : Int) ≤ y → (0 : Int) ≤ x + y := by
  intro x y hx hy
  obtain ⟨m, rfl⟩ := iexists_of_nonneg_thm hx
  obtain ⟨n, rfl⟩ := iexists_of_nonneg_thm hy
  show (0 : Int) ≤ Int.ofNat (m + n)
  exact Int.NonNeg.mk _

private theorem inonneg_mul_thm : ∀ {x y : Int}, (0 : Int) ≤ x → (0 : Int) ≤ y → (0 : Int) ≤ x * y := by
  intro x y hx hy
  obtain ⟨m, rfl⟩ := iexists_of_nonneg_thm hx
  obtain ⟨n, rfl⟩ := iexists_of_nonneg_thm hy
  show (0 : Int) ≤ Int.ofNat (m * n)
  exact Int.NonNeg.mk _

private theorem isquare_nonneg_thm : ∀ (a : Int), (0 : Int) ≤ a * a := by
  intro a
  cases a with
  | ofNat m => exact Int.NonNeg.mk _
  | negSucc m => exact Int.NonNeg.mk _

private theorem izero_le_two_thm : (0 : Int) ≤ 2 := Int.NonNeg.mk 2



private theorem imul_one_thm : ∀ (a : Int), a * 1 = a := by
  intro a
  cases a with
  | ofNat m =>
    show Int.ofNat (m * 1) = Int.ofNat m
    rw [Nat.mul_one]
  | negSucc m =>
    show Int.negOfNat (Nat.succ m * 1) = Int.negSucc m
    rw [Nat.mul_one]
    exact rfl

private theorem iadd_middle_swap : ∀ (x y z w : Int), (x + y) + (z + w) = (x + z) + (y + w) := by
  intro x y z w
  rw [iadd_assoc_thm x y (z + w), ← iadd_assoc_thm y z w, iadd_comm_thm y z,
    iadd_assoc_thm z y w, ← iadd_assoc_thm x z (y + w)]

private theorem imul_mul_swap : ∀ (a b c d : Int), (a * b) * (c * d) = (b * c) * (a * d) := by
  intro a b c d
  rw [imul_assoc_thm a b (c * d), ← imul_assoc_thm b c d, ← imul_assoc_thm a (b * c) d,
    imul_comm_thm a (b * c), imul_assoc_thm (b * c) a d]

private theorem imul_self_swap : ∀ (a b : Int), (a * b) * (a * b) = (a * a) * (b * b) := by
  intro a b
  rw [imul_assoc_thm a b (a * b), ← imul_assoc_thm b a b, imul_comm_thm b a,
    ← imul_assoc_thm a (a * b) b, ← imul_assoc_thm a a b, imul_assoc_thm (a * a) b b]

private theorem isub_add_swap : ∀ (x y z w : Int), (x - z) + (y - w) = (x + y) - (z + w) := by
  intro x y z w
  rw [isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, ineg_add_rev_thm,
    iadd_middle_swap x (-z) y (-w)]


private theorem ineg_one_mul_thm : ∀ (a : Int), (-1) * a = -a := by
  intro a
  rw [ineg_mul_thm, ione_mul]

private theorem itwo_add_thm : ∀ (x : Int), x + x = x * 2 := by
  intro x
  show x + x = x * (1 + 1)
  rw [imul_add_thm, imul_one_thm]

private theorem itwo_mul_add_thm : ∀ (c x : Int), c * x + c * x = 2 * c * x := by
  intro c x
  show c * x + c * x = (1 + 1) * c * x
  rw [iadd_mul_thm, ione_mul, iadd_mul_thm]

private theorem ineg_two_mul_thm : ∀ (x : Int), -(2 * x) = -x + -x := by
  intro x
  rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul, ineg_add_rev_thm]

private theorem izero_add_thm : ∀ (a : Int), 0 + a = a := by
  intro a
  rw [iadd_comm_thm, iadd_zero]

private theorem izero_mul_thm : ∀ (a : Int), 0 * a = 0 := by
  intro a
  cases a with
  | ofNat m =>
    show Int.ofNat (0 * m) = Int.ofNat 0
    rw [Nat.zero_mul]
  | negSucc m =>
    show Int.negOfNat (0 * Nat.succ m) = Int.ofNat 0
    rw [Nat.zero_mul]
    rfl

private theorem imul_zero_thm : ∀ (a : Int), a * 0 = 0 := by
  intro a
  rw [imul_comm_thm, izero_mul_thm]

private theorem ite_pos_thm {c : Prop} [h : Decidable c] {α : Sort u} {a b : α} (hc : c) :
    (if c then a else b) = a := by
  cases h with
  | isTrue _ => rfl
  | isFalse hnc => exact absurd hc hnc

private theorem ite_neg_thm {c : Prop} [h : Decidable c] {α : Sort u} {a b : α} (hnc : ¬c) :
    (if c then a else b) = b := by
  cases h with
  | isTrue hc => exact absurd hc hnc
  | isFalse _ => rfl

private theorem iadd_add_neg_cancel_head : ∀ (x y : Int), x + (-x + y) = y := by
  intro x y
  rw [← iadd_assoc_thm, iadd_neg_self_thm, izero_add_thm]

private theorem isub_add_cancel_left_thm : ∀ (a b : Int), (a + b) - a = b := by
  intro a b
  rw [isub_eq_add_neg, iadd_comm_thm a b, iadd_assoc_thm b a (-a), iadd_neg_self_thm, iadd_zero]

private theorem isub_sub_cancel_thm : ∀ (x y : Int), x - (x - y) = y := by
  intro x y
  rw [isub_eq_add_neg, isub_eq_add_neg, ineg_add_rev_thm, ineg_neg,
    ← iadd_assoc_thm, iadd_neg_self_thm, izero_add_thm]

private theorem iadd_sub_cancel_rev_thm : ∀ (a b : Int), a + (b - a) = b := by
  intro a b
  rw [isub_eq_add_neg, iadd_comm_thm a (b + -a), iadd_assoc_thm, ineg_add_self_thm,
    iadd_zero]

private theorem nadd_eq_zero_thm : ∀ {a b : Nat}, a + b = 0 → a = 0 ∧ b = 0 := by
  intro a b h
  cases a with
  | zero =>
    rw [Nat.zero_add] at h
    exact ⟨rfl, h⟩
  | succ a =>
    rw [nsucc_add] at h
    exact absurd h (nsucc_ne_zero_own _)

private theorem isquare_eq_zero_thm : ∀ (a : Int), a * a = 0 → a = 0 := by
  intro a h
  cases a with
  | ofNat m =>
    have h2 : Int.ofNat (m * m) = Int.ofNat 0 := h
    cases hm : m * m with
    | zero =>
      cases m with
      | zero => exact rfl
      | succ m =>
        rw [Nat.mul_succ] at hm
        exact absurd hm (nsucc_ne_zero_own _)
    | succ k =>
      rw [hm] at h2
      cases h2
  | negSucc m =>
    have h2 : Int.ofNat (Nat.succ m * Nat.succ m) = Int.ofNat 0 := h
    cases hm : Nat.succ m * Nat.succ m with
    | zero =>
      rw [Nat.mul_succ] at hm
      exact absurd hm (nsucc_ne_zero_own _)
    | succ k =>
      rw [hm] at h2
      cases h2


/-! ## Additional Private Axiom-Free `Int` Ring & Order Lemmas -/

private theorem ineg_zero_thm : -(0 : Int) = 0 := rfl

private theorem isub_zero_thm : ∀ (a : Int), a - 0 = a := by
  intro a
  rw [isub_eq_add_neg, ineg_zero_thm, iadd_zero]

private theorem izero_sub_thm : ∀ (a : Int), 0 - a = -a := by
  intro a
  rw [isub_eq_add_neg, izero_add_thm]

private theorem imul_sub_thm : ∀ (a b c : Int), a * (b - c) = a * b - a * c := by
  intro a b c
  rw [isub_eq_add_neg, imul_add_thm, imul_neg_thm, ← isub_eq_add_neg]

private theorem isub_mul_thm : ∀ (a b c : Int), (a - b) * c = a * c - b * c := by
  intro a b c
  rw [isub_eq_add_neg, iadd_mul_thm, ineg_mul_thm, ← isub_eq_add_neg]

private theorem iadd_left_comm : ∀ (a b c : Int), a + (b + c) = b + (a + c) := by
  intro a b c
  rw [← iadd_assoc_thm, iadd_comm_thm a b, iadd_assoc_thm]

private theorem imul_left_comm : ∀ (a b c : Int), a * (b * c) = b * (a * c) := by
  intro a b c
  rw [← imul_assoc_thm, imul_comm_thm a b, imul_assoc_thm]

private theorem ile_refl_thm : ∀ (a : Int), a ≤ a := by
  intro a
  show Int.NonNeg (a - a)
  rw [isub_self_thm]
  exact Int.NonNeg.mk 0

private theorem isub_nonneg_of_le_thm : ∀ {a b : Int}, a ≤ b → (0 : Int) ≤ b - a := by
  intro a b h
  show Int.NonNeg ((b - a) - 0)
  rw [isub_zero_thm]
  exact h

private theorem ile_of_sub_nonneg_thm : ∀ {a b : Int}, (0 : Int) ≤ b - a → a ≤ b := by
  intro a b h
  have h' : Int.NonNeg ((b - a) - 0) := h
  rw [isub_zero_thm] at h'
  exact h'

private theorem ile_trans_thm : ∀ {a b c : Int}, a ≤ b → b ≤ c → a ≤ c := by
  intro a b c hab hbc
  apply ile_of_sub_nonneg_thm
  have h1 : (0 : Int) ≤ (b - a) + (c - b) :=
    inonneg_add_thm (isub_nonneg_of_le_thm hab) (isub_nonneg_of_le_thm hbc)
  have heq : (b - a) + (c - b) = c - a := by
    rw [isub_eq_add_neg, isub_eq_add_neg, iadd_comm_thm b (-a), iadd_assoc_thm (-a) b (c + -b),
      iadd_comm_thm c (-b), ← iadd_assoc_thm b (-b) c, iadd_neg_self_thm, izero_add_thm,
      iadd_comm_thm (-a) c, ← isub_eq_add_neg]
  rw [heq] at h1
  exact h1

private theorem iadd_le_add_right_thm : ∀ {a b : Int} (c : Int), a ≤ b → a + c ≤ b + c := by
  intro a b c h
  apply ile_of_sub_nonneg_thm
  have heq : (b + c) - (a + c) = b - a := by
    rw [isub_eq_add_neg, ineg_add_rev_thm, iadd_middle_swap b c (-a) (-c),
      iadd_neg_self_thm, iadd_zero, ← isub_eq_add_neg]
  rw [heq]
  exact isub_nonneg_of_le_thm h

private theorem iadd_le_add_left_thm : ∀ (c : Int) {a b : Int}, a ≤ b → c + a ≤ c + b := by
  intro c a b h
  rw [iadd_comm_thm c a, iadd_comm_thm c b]
  exact iadd_le_add_right_thm c h

private theorem ile_add_of_nonneg_right_thm : ∀ {a b : Int}, (0 : Int) ≤ b → a ≤ a + b := by
  intro a b hb
  have h := iadd_le_add_left_thm a hb
  rw [iadd_zero] at h
  exact h

private theorem ile_add_of_nonneg_left_thm : ∀ {a b : Int}, (0 : Int) ≤ a → b ≤ a + b := by
  intro a b ha
  rw [iadd_comm_thm]
  exact ile_add_of_nonneg_right_thm ha

private theorem imul_le_mul_left_nonneg_thm : ∀ {k a b : Int}, (0 : Int) ≤ k → a ≤ b → k * a ≤ k * b := by
  intro k a b hk hab
  apply ile_of_sub_nonneg_thm
  rw [← imul_sub_thm]
  exact inonneg_mul_thm hk (isub_nonneg_of_le_thm hab)

private theorem imul_le_mul_right_nonneg_thm : ∀ {k a b : Int}, (0 : Int) ≤ k → a ≤ b → a * k ≤ b * k := by
  intro k a b hk hab
  rw [imul_comm_thm a k, imul_comm_thm b k]
  exact imul_le_mul_left_nonneg_thm hk hab

private theorem iexists_of_lt_thm : ∀ {a b : Int}, a < b → ∃ n : Nat, b - a = Int.ofNat (Nat.succ n) := by
  intro a b h
  have h0 : (0 : Int) ≤ b - (a + 1) := by
    show Int.NonNeg ((b - (a + 1)) - 0)
    rw [isub_zero_thm]
    exact h
  obtain ⟨n, hn⟩ := iexists_of_nonneg_thm h0
  refine ⟨n, ?_⟩
  have h1 : b - a = (b - (a + 1)) + 1 := by
    rw [isub_eq_add_neg, isub_eq_add_neg, ineg_add_rev_thm,
      ← iadd_assoc_thm b (-a) (-1), iadd_assoc_thm (b + -a) (-1) 1,
      ineg_add_self_thm, iadd_zero]
  rw [h1, hn]
  rfl

private theorem ilt_of_sub_eq_succ_thm : ∀ {a b : Int} (n : Nat), b - a = Int.ofNat (Nat.succ n) → a < b := by
  intro a b n h
  show Int.NonNeg (b - (a + 1))
  have h1 : b - (a + 1) = (b - a) - 1 := by
    rw [isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, ineg_add_rev_thm, iadd_assoc_thm]
  rw [h1, h]
  have hsub : Int.ofNat (Nat.succ n) - (1 : Int) = Int.ofNat n := by
    show Int.subNatNat (Nat.succ n) 1 = Int.ofNat n
    rw [isubNatNat_of_le (Nat.succ_le_succ (Nat.zero_le n)), Nat.succ_sub_succ_eq_sub, Nat.sub_zero]
  rw [hsub]
  exact Int.NonNeg.mk n

private theorem iexists_of_pos_thm : ∀ {x : Int}, (0 : Int) < x → ∃ n : Nat, x = Int.ofNat (Nat.succ n) := by
  intro x h
  obtain ⟨n, hn⟩ := iexists_of_lt_thm h
  rw [isub_zero_thm] at hn
  exact ⟨n, hn⟩

private theorem ipos_of_eq_succ_thm : ∀ {x : Int} (n : Nat), x = Int.ofNat (Nat.succ n) → (0 : Int) < x := by
  intro x n h
  apply ilt_of_sub_eq_succ_thm n
  rw [isub_zero_thm]
  exact h

private theorem ilt_of_sub_pos_thm : ∀ {a b : Int}, (0 : Int) < b - a → a < b := by
  intro a b h
  obtain ⟨n, hn⟩ := iexists_of_pos_thm h
  exact ilt_of_sub_eq_succ_thm n hn

private theorem isub_pos_of_lt_thm : ∀ {a b : Int}, a < b → (0 : Int) < b - a := by
  intro a b h
  obtain ⟨n, hn⟩ := iexists_of_lt_thm h
  exact ipos_of_eq_succ_thm n hn

private theorem ilt_of_lt_of_le_thm : ∀ {a b c : Int}, a < b → b ≤ c → a < c := by
  intro a b c hab hbc
  obtain ⟨m, hm⟩ := iexists_of_lt_thm hab
  obtain ⟨n, hn⟩ := iexists_of_nonneg_thm (isub_nonneg_of_le_thm hbc)
  apply ilt_of_sub_eq_succ_thm (m + n)
  have heq : c - a = (b - a) + (c - b) := by
    rw [isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
      iadd_comm_thm b (-a), iadd_assoc_thm (-a) b (c + -b),
      iadd_comm_thm c (-b), ← iadd_assoc_thm b (-b) c, iadd_neg_self_thm, izero_add_thm,
      iadd_comm_thm (-a) c]
  rw [heq, hm, hn]
  show Int.ofNat (Nat.succ m + n) = Int.ofNat (Nat.succ (m + n))
  rw [nsucc_add]

private theorem ipos_mul_pos_thm : ∀ {a b : Int}, (0 : Int) < a → (0 : Int) < b → (0 : Int) < a * b := by
  intro a b ha hb
  obtain ⟨m, hm⟩ := iexists_of_pos_thm ha
  obtain ⟨n, hn⟩ := iexists_of_pos_thm hb
  rw [hm, hn]
  apply ipos_of_eq_succ_thm (m * Nat.succ n + n)
  show Int.ofNat (Nat.succ m * Nat.succ n) = Int.ofNat (Nat.succ (m * Nat.succ n + n))
  rw [Nat.succ_mul]
  rfl

private theorem inonneg_of_mul_nonneg_pos_left : ∀ {k x : Int}, (0 : Int) < k → (0 : Int) ≤ k * x → (0 : Int) ≤ x := by
  intro k x hk hkx
  obtain ⟨m, hm⟩ := iexists_of_pos_thm hk
  cases x with
  | ofNat n => exact Int.NonNeg.mk n
  | negSucc n =>
    rw [hm] at hkx
    obtain ⟨p, hp⟩ := iexists_of_nonneg_thm hkx
    have hmul : Int.ofNat (Nat.succ m) * Int.negSucc n = Int.negSucc (m * Nat.succ n + n) := by
      show Int.negOfNat (Nat.succ m * Nat.succ n) = Int.negSucc (m * Nat.succ n + n)
      rw [Nat.succ_mul]
      rfl
    rw [hmul] at hp
    cases hp

private theorem ine_zero_of_pos_thm : ∀ {x : Int}, (0 : Int) < x → x ≠ 0 := by
  intro x hx h0
  obtain ⟨n, hn⟩ := iexists_of_pos_thm hx
  rw [h0] at hn
  cases hn

private theorem ipos_of_ne_zero_nonneg_thm : ∀ {x : Int}, (0 : Int) ≤ x → x ≠ 0 → (0 : Int) < x := by
  intro x hx hne
  obtain ⟨n, hn⟩ := iexists_of_nonneg_thm hx
  cases n with
  | zero => exact absurd hn hne
  | succ k => exact ipos_of_eq_succ_thm k hn

private theorem iadd_eq_zero_of_nonneg_thm : ∀ {a b : Int}, (0 : Int) ≤ a → (0 : Int) ≤ b → a + b = 0 → a = 0 ∧ b = 0 := by
  intro a b ha hb hab
  obtain ⟨m, hm⟩ := iexists_of_nonneg_thm ha
  obtain ⟨n, hn⟩ := iexists_of_nonneg_thm hb
  rw [hm, hn] at hab
  have hnat : m + n = 0 := by
    have h2 : Int.ofNat (m + n) = Int.ofNat 0 := hab
    cases hmn : m + n with
    | zero => rfl
    | succ k =>
      rw [hmn] at h2
      cases h2
  obtain ⟨hm0, hn0⟩ := nadd_eq_zero_thm hnat
  rw [hm0] at hm
  rw [hn0] at hn
  exact ⟨hm, hn⟩

private theorem imul_eq_zero_of_pos_left_thm : ∀ {k x : Int}, (0 : Int) < k → k * x = 0 → x = 0 := by
  intro k x hk hkx
  have h1 : (0 : Int) ≤ k * x := by rw [hkx]; exact ile_refl_thm 0
  have h2 : (0 : Int) ≤ k * (-x) := by rw [imul_neg_thm, hkx, ineg_zero_thm]; exact ile_refl_thm 0
  have hx1 : (0 : Int) ≤ x := inonneg_of_mul_nonneg_pos_left hk h1
  have hx2 : (0 : Int) ≤ -x := inonneg_of_mul_nonneg_pos_left hk h2
  exact (iadd_eq_zero_of_nonneg_thm hx1 hx2 (iadd_neg_self_thm x)).1

private theorem ipos_two_thm : (0 : Int) < 2 := ipos_of_eq_succ_thm 1 rfl
private theorem ipos_one_thm : (0 : Int) < 1 := ipos_of_eq_succ_thm 0 rfl

private theorem inot_le_of_lt_thm : ∀ {a b : Int}, a < b → ¬ (b ≤ a) := by
  intro a b hlt hle
  have hcontra : a < a := ilt_of_lt_of_le_thm hlt hle
  have hpos : (0 : Int) < a - a := isub_pos_of_lt_thm hcontra
  rw [isub_self_thm] at hpos
  exact ine_zero_of_pos_thm hpos rfl

private theorem ipos_add_one_of_nonneg_thm : ∀ {x : Int}, (0 : Int) ≤ x → (0 : Int) < x + 1 := by
  intro x hx
  obtain ⟨n, hn⟩ := iexists_of_nonneg_thm hx
  apply ipos_of_eq_succ_thm n
  rw [hn]
  rfl

private theorem nlt_succ_iff_thm : ∀ {i n : Nat}, i < Nat.succ n ↔ i < n ∨ i = n := by
  intro i n
  constructor
  · intro h
    exact Nat.lt_or_eq_of_le (Nat.le_of_succ_le_succ h)
  · intro h
    cases h with
    | inl hlt => exact Nat.le_trans hlt (Nat.le_succ n)
    | inr heq => rw [heq]; exact Nat.le_refl (Nat.succ n)

private theorem nne_of_lt_thm : ∀ {i n : Nat}, i < n → i ≠ n := by
  intro i n h heq
  rw [heq] at h
  exact nnot_succ_le_self n h

/-! ## Private Axiom-Free Finite-Sum Engine `sumN` -/

/-- Exact integer finite sum `∑_{i=0}^{n-1} f i`. -/
def sumN : Nat → (Nat → Int) → Int
  | 0, _ => 0
  | Nat.succ n, f => sumN n f + f n

private theorem sumN_zero_thm : ∀ (n : Nat), sumN n (fun _ => 0) = 0 := by
  intro n
  induction n with
  | zero => rfl
  | succ n ih =>
    show sumN n (fun _ => 0) + 0 = 0
    rw [ih, iadd_zero]

private theorem sumN_const_thm : ∀ (n : Nat) (c : Int), sumN n (fun _ => c) = c * Int.ofNat n := by
  intro n c
  induction n with
  | zero =>
    show (0 : Int) = c * 0
    rw [imul_zero_thm]
  | succ n ih =>
    show sumN n (fun _ => c) + c = c * Int.ofNat (Nat.succ n)
    rw [ih]
    have hs : Int.ofNat (Nat.succ n) = Int.ofNat n + 1 := rfl
    rw [hs, imul_add_thm, imul_one_thm]

private theorem sumN_add_thm : ∀ (n : Nat) (f g : Nat → Int),
    sumN n (fun i => f i + g i) = sumN n f + sumN n g := by
  intro n f g
  induction n with
  | zero => rfl
  | succ n ih =>
    show sumN n (fun i => f i + g i) + (f n + g n) = (sumN n f + f n) + (sumN n g + g n)
    rw [ih, iadd_middle_swap]

private theorem sumN_sub_thm : ∀ (n : Nat) (f g : Nat → Int),
    sumN n (fun i => f i - g i) = sumN n f - sumN n g := by
  intro n f g
  induction n with
  | zero => rfl
  | succ n ih =>
    show sumN n (fun i => f i - g i) + (f n - g n) = (sumN n f + f n) - (sumN n g + g n)
    rw [ih, isub_add_swap]

private theorem sumN_mul_left_thm : ∀ (n : Nat) (c : Int) (f : Nat → Int),
    sumN n (fun i => c * f i) = c * sumN n f := by
  intro n c f
  induction n with
  | zero =>
    show (0 : Int) = c * 0
    rw [imul_zero_thm]
  | succ n ih =>
    show sumN n (fun i => c * f i) + c * f n = c * (sumN n f + f n)
    rw [ih, imul_add_thm]

private theorem sumN_mul_right_thm : ∀ (n : Nat) (f : Nat → Int) (c : Int),
    sumN n (fun i => f i * c) = sumN n f * c := by
  intro n f c
  induction n with
  | zero =>
    show (0 : Int) = 0 * c
    rw [izero_mul_thm]
  | succ n ih =>
    show sumN n (fun i => f i * c) + f n * c = (sumN n f + f n) * c
    rw [ih, iadd_mul_thm]

private theorem sumN_swap_thm : ∀ (m n : Nat) (f : Nat → Nat → Int),
    sumN m (fun i => sumN n (fun j => f i j)) = sumN n (fun j => sumN m (fun i => f i j)) := by
  intro m n f
  induction m with
  | zero =>
    show (0 : Int) = sumN n (fun _ => 0)
    rw [sumN_zero_thm]
  | succ m ih =>
    show sumN m (fun i => sumN n (fun j => f i j)) + sumN n (fun j => f m j) =
      sumN n (fun j => sumN m (fun i => f i j) + f m j)
    rw [ih, sumN_add_thm]

private theorem sumN_congr_thm : ∀ {n : Nat} {f g : Nat → Int},
    (∀ i, i < n → f i = g i) → sumN n f = sumN n g := by
  intro n f g h
  induction n with
  | zero => rfl
  | succ n ih =>
    show sumN n f + f n = sumN n g + g n
    rw [ih (fun i hi => h i (Nat.le_trans hi (Nat.le_succ n))),
        h n (Nat.le_refl (Nat.succ n))]

private theorem sumN_nonneg_thm : ∀ {n : Nat} {f : Nat → Int},
    (∀ i, i < n → (0 : Int) ≤ f i) → (0 : Int) ≤ sumN n f := by
  intro n f h
  induction n with
  | zero => exact ile_refl_thm 0
  | succ n ih =>
    show (0 : Int) ≤ sumN n f + f n
    exact inonneg_add_thm (ih (fun i hi => h i (Nat.le_trans hi (Nat.le_succ n))))
      (h n (Nat.le_refl (Nat.succ n)))

private theorem sumN_eq_zero_of_nonneg_thm : ∀ {n : Nat} {f : Nat → Int},
    (∀ i, i < n → (0 : Int) ≤ f i) → sumN n f = 0 → ∀ i, i < n → f i = 0 := by
  intro n f hnn hsum
  induction n with
  | zero =>
    intro i hi
    cases hi
  | succ n ih =>
    have hnn_prev : ∀ i, i < n → (0 : Int) ≤ f i :=
      fun i hi => hnn i (Nat.le_trans hi (Nat.le_succ n))
    obtain ⟨hprev0, hfn0⟩ := iadd_eq_zero_of_nonneg_thm
      (sumN_nonneg_thm hnn_prev) (hnn n (Nat.le_refl (Nat.succ n))) hsum
    intro i hi
    cases (nlt_succ_iff_thm.mp hi) with
    | inl hlt => exact ih hnn_prev hprev0 i hlt
    | inr heq => rw [heq]; exact hfn0

private theorem sumN_delta_left_thm : ∀ (d i : Nat) (f : Nat → Int),
    i < d → sumN d (fun k => (if i = k then (1 : Int) else 0) * f k) = f i := by
  intro d i f hi
  induction d with
  | zero => cases hi
  | succ d ih =>
    show sumN d (fun k => (if i = k then (1 : Int) else 0) * f k) +
      (if i = d then (1 : Int) else 0) * f d = f i
    cases (nlt_succ_iff_thm.mp hi) with
    | inl hlt =>
      rw [ih hlt, ite_neg_thm (nne_of_lt_thm hlt), izero_mul_thm, iadd_zero]
    | inr heq =>
      have hprev : sumN d (fun k => (if i = k then (1 : Int) else 0) * f k) = 0 := by
        refine Eq.trans (sumN_congr_thm ?_) (sumN_zero_thm d)
        intro k hk
        have hne : i ≠ k := fun hik => nne_of_lt_thm hk (Eq.trans hik.symm heq)
        rw [ite_neg_thm hne, izero_mul_thm]
      rw [hprev, heq, ite_pos_thm rfl, ione_mul, izero_add_thm]

private theorem sumN_delta_right_thm : ∀ (d j : Nat) (f : Nat → Int),
    j < d → sumN d (fun k => f k * (if k = j then (1 : Int) else 0)) = f j := by
  intro d j f hj
  have hcongr : sumN d (fun k => f k * (if k = j then (1 : Int) else 0)) =
      sumN d (fun k => (if j = k then (1 : Int) else 0) * f k) := by
    apply sumN_congr_thm
    intro k _
    rw [imul_comm_thm]
    cases decEq k j with
    | isTrue h => rw [ite_pos_thm h, ite_pos_thm h.symm]
    | isFalse h => rw [ite_neg_thm h, ite_neg_thm (fun hjk => h hjk.symm)]
  rw [hcongr]
  exact sumN_delta_left_thm d j f hj

private theorem sumN_double_cauchy_schwarz_thm : ∀ (m n : Nat) (A B : Nat → Nat → Int),
    sumN m (fun i => sumN n (fun j => A i j * B i j)) *
      sumN m (fun i => sumN n (fun j => A i j * B i j)) ≤
    sumN m (fun i => sumN n (fun j => A i j * A i j)) *
      sumN m (fun i => sumN n (fun j => B i j * B i j)) := by
  intro m n A B
  apply ile_of_sub_nonneg_thm
  apply inonneg_of_mul_nonneg_pos_left ipos_two_thm
  have hdouble :
      sumN m (fun i => sumN n (fun j => sumN m (fun p => sumN n (fun q =>
        (A i j * B p q - A p q * B i j) * (A i j * B p q - A p q * B i j))))) =
      2 * (sumN m (fun i => sumN n (fun j => A i j * A i j)) *
           sumN m (fun p => sumN n (fun q => B p q * B p q)) -
           sumN m (fun i => sumN n (fun j => A i j * B i j)) *
           sumN m (fun p => sumN n (fun q => A p q * B p q))) := by
    have hterm : ∀ (a b c d : Int),
        (a * d - b * c) * (a * d - b * c) =
          ((a * a) * (d * d) + (b * b) * (c * c)) - ((a * c) * (b * d) + (a * c) * (b * d)) := by
      intro a b c d
      have hm1 : (a * d) * (b * c) = (a * c) * (b * d) := by
        rw [imul_mul_swap a d b c, imul_comm_thm (d * b) (a * c), imul_comm_thm d b]
      have hm2 : (b * c) * (a * d) = (a * c) * (b * d) := by
        rw [imul_comm_thm (b * c) (a * d), hm1]
      rw [isub_mul_thm, imul_sub_thm, imul_sub_thm, imul_self_swap a d, imul_self_swap b c,
        hm1, hm2,
        isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
        ineg_add_rev_thm, ineg_add_rev_thm, ineg_neg,
        iadd_assoc_thm ((a * a) * (d * d)) (-((a * c) * (b * d))) (-((a * c) * (b * d)) + (b * b) * (c * c)),
        iadd_comm_thm (-((a * c) * (b * d))) (-((a * c) * (b * d)) + (b * b) * (c * c)),
        iadd_assoc_thm (-((a * c) * (b * d))) ((b * b) * (c * c)) (-((a * c) * (b * d))),
        iadd_comm_thm ((b * b) * (c * c)) (-((a * c) * (b * d))),
        ← iadd_assoc_thm (-((a * c) * (b * d))) (-((a * c) * (b * d))) ((b * b) * (c * c)),
        iadd_comm_thm (-((a * c) * (b * d)) + -((a * c) * (b * d))) ((b * b) * (c * c)),
        ← iadd_assoc_thm ((a * a) * (d * d)) ((b * b) * (c * c)) (-((a * c) * (b * d)) + -((a * c) * (b * d)))]
    have hinner : ∀ i j,
        sumN m (fun p => sumN n (fun q =>
          (A i j * B p q - A p q * B i j) * (A i j * B p q - A p q * B i j))) =
        ((A i j * A i j) * sumN m (fun p => sumN n (fun q => B p q * B p q)) +
         sumN m (fun p => sumN n (fun q => A p q * A p q)) * (B i j * B i j)) -
        ((A i j * B i j) * sumN m (fun p => sumN n (fun q => A p q * B p q)) +
         (A i j * B i j) * sumN m (fun p => sumN n (fun q => A p q * B p q))) := by
      intro i j
      have h1 : sumN m (fun p => sumN n (fun q =>
            (A i j * B p q - A p q * B i j) * (A i j * B p q - A p q * B i j))) =
          sumN m (fun p =>
            ((A i j * A i j) * sumN n (fun q => B p q * B p q) +
             sumN n (fun q => A p q * A p q) * (B i j * B i j)) -
            ((A i j * B i j) * sumN n (fun q => A p q * B p q) +
             (A i j * B i j) * sumN n (fun q => A p q * B p q))) := by
        apply sumN_congr_thm; intro p _
        have hq : sumN n (fun q => (A i j * B p q - A p q * B i j) * (A i j * B p q - A p q * B i j)) =
            sumN n (fun q => ((A i j * A i j) * (B p q * B p q) + (A p q * A p q) * (B i j * B i j)) -
              ((A i j * B i j) * (A p q * B p q) + (A i j * B i j) * (A p q * B p q))) := by
          apply sumN_congr_thm; intro q _; exact hterm (A i j) (A p q) (B i j) (B p q)
        rw [hq, sumN_sub_thm, sumN_add_thm, sumN_add_thm, sumN_mul_left_thm, sumN_mul_right_thm,
          sumN_mul_left_thm]
      rw [h1, sumN_sub_thm, sumN_add_thm, sumN_add_thm, sumN_mul_left_thm, sumN_mul_right_thm,
        sumN_mul_left_thm]
    have houter : sumN m (fun i => sumN n (fun j => sumN m (fun p => sumN n (fun q =>
          (A i j * B p q - A p q * B i j) * (A i j * B p q - A p q * B i j))))) =
        sumN m (fun i =>
          (sumN n (fun j => A i j * A i j) * sumN m (fun p => sumN n (fun q => B p q * B p q)) +
           sumN m (fun p => sumN n (fun q => A p q * A p q)) * sumN n (fun j => B i j * B i j)) -
          (sumN n (fun j => A i j * B i j) * sumN m (fun p => sumN n (fun q => A p q * B p q)) +
           sumN n (fun j => A i j * B i j) * sumN m (fun p => sumN n (fun q => A p q * B p q)))) := by
      apply sumN_congr_thm; intro i _
      have hj : sumN n (fun j => sumN m (fun p => sumN n (fun q =>
            (A i j * B p q - A p q * B i j) * (A i j * B p q - A p q * B i j)))) =
          sumN n (fun j =>
            ((A i j * A i j) * sumN m (fun p => sumN n (fun q => B p q * B p q)) +
             sumN m (fun p => sumN n (fun q => A p q * A p q)) * (B i j * B i j)) -
            ((A i j * B i j) * sumN m (fun p => sumN n (fun q => A p q * B p q)) +
             (A i j * B i j) * sumN m (fun p => sumN n (fun q => A p q * B p q)))) := by
        apply sumN_congr_thm; intro j _; exact hinner i j
      rw [hj, sumN_sub_thm, sumN_add_thm, sumN_add_thm, sumN_mul_right_thm, sumN_mul_left_thm,
        sumN_mul_right_thm]
    rw [houter, sumN_sub_thm, sumN_add_thm, sumN_add_thm, sumN_mul_right_thm, sumN_mul_left_thm,
      sumN_mul_right_thm, imul_sub_thm, show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, iadd_mul_thm,
      ione_mul, ione_mul]
  rw [← hdouble]
  apply sumN_nonneg_thm; intro i _
  apply sumN_nonneg_thm; intro j _
  apply sumN_nonneg_thm; intro p _
  apply sumN_nonneg_thm; intro q _
  exact isquare_nonneg_thm _

/-! ## Part 1: Arbitrary-Dimension Matrix & Vector Definitions over `Int` -/

/-- Integer vector indexed by `Nat`. -/
abbrev Vec := Nat → Int

/-- Integer matrix indexed by `Nat → Nat`. -/
abbrev Mat := Nat → Nat → Int

def vecZero : Vec := fun _ => 0
def vecAdd (u v : Vec) : Vec := fun i => u i + v i
def vecSub (u v : Vec) : Vec := fun i => u i - v i
def vecSmul (c : Int) (u : Vec) : Vec := fun i => c * u i
def vecDot (d : Nat) (u v : Vec) : Int := sumN d (fun i => u i * v i)
def vecNorm2 (d : Nat) (u : Vec) : Int := vecDot d u u
def vecEqOn (d : Nat) (u v : Vec) : Prop := ∀ i, i < d → u i = v i

def matZero : Mat := fun _ _ => 0
def matId : Mat := fun i j => if i = j then 1 else 0
def matAdd (A B : Mat) : Mat := fun i j => A i j + B i j
def matSub (A B : Mat) : Mat := fun i j => A i j - B i j
def matSmul (c : Int) (A : Mat) : Mat := fun i j => c * A i j
def matTrans (A : Mat) : Mat := fun i j => A j i
def matMulRect (k : Nat) (A B : Mat) : Mat := fun i j => sumN k (fun m => A i m * B m j)
def matVecMul (k : Nat) (A : Mat) (v : Vec) : Vec := fun i => sumN k (fun j => A i j * v j)
def matTrace (d : Nat) (A : Mat) : Int := sumN d (fun i => A i i)
def matInnerF (m n : Nat) (A B : Mat) : Int := sumN m (fun i => sumN n (fun j => A i j * B i j))
def matFrob2 (m n : Nat) (A : Mat) : Int := matInnerF m n A A
def outerVec (u v : Vec) : Mat := fun i j => u i * v j
def matEqOn (m n : Nat) (A B : Mat) : Prop := ∀ i j, i < m → j < n → A i j = B i j

/-- Symmetry predicate on the leading `d × d` block. -/
def IsSymmOn (d : Nat) (P : Mat) : Prop := matEqOn d d (matTrans P) P

/-- Cleared-denominator orthogonal projector: symmetric and `P² = g P` on `d × d`. -/
def IsScaledProj (d : Nat) (g : Int) (P : Mat) : Prop :=
  IsSymmOn d P ∧ matEqOn d d (matMulRect d P P) (matSmul g P)

/-- Unit-scale orthogonal projector: symmetric and `P² = P` on `d × d`. -/
def IsUnitProj (d : Nat) (P : Mat) : Prop := IsScaledProj d 1 P

/-- Orthogonal complement projector `P_perp = g I - P`. -/
def compProj (g : Int) (P : Mat) : Mat := matSub (matSmul g matId) P

/-- Exact Gram matrix `G = U^T U` of a `d × r` integer basis `U`. -/
def gramMat (d : Nat) (U : Mat) : Mat := matMulRect d (matTrans U) U

/-- Cleared-denominator subspace projector `U A U^T` where `A = adj(U^T U)`. -/
def gramProj (r : Nat) (U A : Mat) : Mat := matMulRect r (matMulRect r U A) (matTrans U)

/-- Cleared-denominator orthogonal-complement projector `Δ I - U A U^T`. -/
def gramPerp (r : Nat) (Δ : Int) (U A : Mat) : Mat := compProj Δ (gramProj r U A)

/-- Two-subspace continual-learning interference objective `2 tr(P) + 2 c tr(Q) - ||P + Q||_F^2`. -/
def interferenceObj (d : Nat) (c : Int) (P Q : Mat) : Int :=
  2 * matTrace d P + 2 * c * matTrace d Q - matFrob2 d d (matAdd P Q)

/-- Common-denominator scaled interference objective `2 D tr(P) + 2 c D tr(Q) - ||P + Q||_F^2`. -/
def scaledInterferenceObj (d : Nat) (D c : Int) (P Q : Mat) : Int :=
  2 * D * matTrace d P + 2 * c * D * matTrace d Q - matFrob2 d d (matAdd P Q)

/-! ## Private Arbitrary-Dimension Matrix Algebra Plumbing -/

private theorem matEqOn_refl : ∀ (m n : Nat) (A : Mat), matEqOn m n A A :=
  fun _ _ _ _ _ _ _ => rfl

private theorem matMulRect_congr : ∀ {m k n : Nat} {A A' B B' : Mat},
    matEqOn m k A A' → matEqOn k n B B' → matEqOn m n (matMulRect k A B) (matMulRect k A' B') := by
  intro m k n A A' B B' hA hB i j hi hj
  show sumN k (fun t => A i t * B t j) = sumN k (fun t => A' i t * B' t j)
  apply sumN_congr_thm
  intro t ht
  rw [hA i t hi ht, hB t j ht hj]

private theorem matTrace_congr : ∀ {d : Nat} {A B : Mat},
    matEqOn d d A B → matTrace d A = matTrace d B := by
  intro d A B h
  apply sumN_congr_thm
  intro i hi
  exact h i i hi hi

private theorem matFrob2_congr : ∀ {m n : Nat} {A B : Mat},
    matEqOn m n A B → matFrob2 m n A = matFrob2 m n B := by
  intro m n A B h
  apply sumN_congr_thm; intro i hi
  apply sumN_congr_thm; intro j hj
  rw [h i j hi hj]

private theorem matVecMul_congr : ∀ {m k : Nat} {A A' : Mat} {v v' : Vec},
    matEqOn m k A A' → vecEqOn k v v' → vecEqOn m (matVecMul k A v) (matVecMul k A' v') := by
  intro m k A A' v v' hA hv i hi
  apply sumN_congr_thm
  intro j hj
  rw [hA i j hi hj, hv j hj]

private theorem matMulRect_assoc : ∀ (p q : Nat) (A B C : Mat) (i j : Nat),
    matMulRect q (matMulRect p A B) C i j = matMulRect p A (matMulRect q B C) i j := by
  intro p q A B C i j
  show sumN q (fun t => sumN p (fun s => A i s * B s t) * C t j) =
    sumN p (fun s => A i s * sumN q (fun t => B s t * C t j))
  have h1 : sumN q (fun t => sumN p (fun s => A i s * B s t) * C t j) =
      sumN q (fun t => sumN p (fun s => (A i s * B s t) * C t j)) := by
    apply sumN_congr_thm; intro t _; rw [← sumN_mul_right_thm]
  rw [h1, sumN_swap_thm]
  apply sumN_congr_thm; intro s _
  rw [← sumN_mul_left_thm]
  apply sumN_congr_thm; intro t _
  exact imul_assoc_thm (A i s) (B s t) (C t j)

private theorem matMulRect_add_left : ∀ (k : Nat) (A B C : Mat) (i j : Nat),
    matMulRect k (matAdd A B) C i j = matMulRect k A C i j + matMulRect k B C i j := by
  intro k A B C i j
  show sumN k (fun t => (A i t + B i t) * C t j) =
    sumN k (fun t => A i t * C t j) + sumN k (fun t => B i t * C t j)
  rw [← sumN_add_thm]
  apply sumN_congr_thm; intro t _; exact iadd_mul_thm _ _ _

private theorem matMulRect_add_right : ∀ (k : Nat) (A B C : Mat) (i j : Nat),
    matMulRect k A (matAdd B C) i j = matMulRect k A B i j + matMulRect k A C i j := by
  intro k A B C i j
  show sumN k (fun t => A i t * (B t j + C t j)) =
    sumN k (fun t => A i t * B t j) + sumN k (fun t => A i t * C t j)
  rw [← sumN_add_thm]
  apply sumN_congr_thm; intro t _; exact imul_add_thm _ _ _

private theorem matMulRect_sub_left : ∀ (k : Nat) (A B C : Mat) (i j : Nat),
    matMulRect k (matSub A B) C i j = matMulRect k A C i j - matMulRect k B C i j := by
  intro k A B C i j
  show sumN k (fun t => (A i t - B i t) * C t j) =
    sumN k (fun t => A i t * C t j) - sumN k (fun t => B i t * C t j)
  rw [← sumN_sub_thm]
  apply sumN_congr_thm; intro t _; exact isub_mul_thm _ _ _

private theorem matMulRect_sub_right : ∀ (k : Nat) (A B C : Mat) (i j : Nat),
    matMulRect k A (matSub B C) i j = matMulRect k A B i j - matMulRect k A C i j := by
  intro k A B C i j
  show sumN k (fun t => A i t * (B t j - C t j)) =
    sumN k (fun t => A i t * B t j) - sumN k (fun t => A i t * C t j)
  rw [← sumN_sub_thm]
  apply sumN_congr_thm; intro t _; exact imul_sub_thm _ _ _

private theorem matMulRect_smul_left : ∀ (k : Nat) (c : Int) (A B : Mat) (i j : Nat),
    matMulRect k (matSmul c A) B i j = c * matMulRect k A B i j := by
  intro k c A B i j
  show sumN k (fun t => (c * A i t) * B t j) = c * sumN k (fun t => A i t * B t j)
  rw [← sumN_mul_left_thm]
  apply sumN_congr_thm; intro t _; exact imul_assoc_thm _ _ _

private theorem matMulRect_smul_right : ∀ (k : Nat) (c : Int) (A B : Mat) (i j : Nat),
    matMulRect k A (matSmul c B) i j = c * matMulRect k A B i j := by
  intro k c A B i j
  show sumN k (fun t => A i t * (c * B t j)) = c * sumN k (fun t => A i t * B t j)
  rw [← sumN_mul_left_thm]
  apply sumN_congr_thm; intro t _; exact imul_left_comm _ _ _

private theorem matMulRect_id_left : ∀ (d : Nat) (A : Mat) (i j : Nat),
    i < d → matMulRect d matId A i j = A i j :=
  fun d A i j hi => sumN_delta_left_thm d i (fun k => A k j) hi

private theorem matMulRect_id_right : ∀ (d : Nat) (A : Mat) (i j : Nat),
    j < d → matMulRect d A matId i j = A i j :=
  fun d A i j hj => sumN_delta_right_thm d j (fun k => A i k) hj

private theorem matMulRect_zero_right : ∀ (k : Nat) (A : Mat) (i j : Nat),
    matMulRect k A matZero i j = 0 := by
  intro k A i j
  exact Eq.trans (sumN_congr_thm (fun t _ => imul_zero_thm (A i t))) (sumN_zero_thm k)

private theorem matTrans_mul : ∀ (k : Nat) (A B : Mat) (i j : Nat),
    matTrans (matMulRect k A B) i j = matMulRect k (matTrans B) (matTrans A) i j := by
  intro k A B i j
  show sumN k (fun t => A j t * B t i) = sumN k (fun t => B t i * A j t)
  apply sumN_congr_thm; intro t _; exact imul_comm_thm _ _

private theorem matTrace_add : ∀ (d : Nat) (A B : Mat),
    matTrace d (matAdd A B) = matTrace d A + matTrace d B :=
  fun d A B => sumN_add_thm d (fun i => A i i) (fun i => B i i)

private theorem matTrace_sub : ∀ (d : Nat) (A B : Mat),
    matTrace d (matSub A B) = matTrace d A - matTrace d B :=
  fun d A B => sumN_sub_thm d (fun i => A i i) (fun i => B i i)

private theorem matTrace_smul : ∀ (d : Nat) (c : Int) (A : Mat),
    matTrace d (matSmul c A) = c * matTrace d A :=
  fun d c A => sumN_mul_left_thm d c (fun i => A i i)

private theorem matTrace_id : ∀ (d : Nat), matTrace d matId = Int.ofNat d := by
  intro d
  have h : sumN d (fun i => matId i i) = sumN d (fun _ => (1 : Int)) := by
    apply sumN_congr_thm; intro i _; exact ite_pos_thm rfl
  rw [matTrace, h, sumN_const_thm, ione_mul]

private theorem matTrace_zero : ∀ (d : Nat), matTrace d matZero = 0 :=
  fun d => sumN_zero_thm d

private theorem matTrace_mul_comm_rect : ∀ (m n : Nat) (A B : Mat),
    matTrace m (matMulRect n A B) = matTrace n (matMulRect m B A) := by
  intro m n A B
  show sumN m (fun i => sumN n (fun j => A i j * B j i)) =
    sumN n (fun j => sumN m (fun i => B j i * A i j))
  rw [sumN_swap_thm]
  apply sumN_congr_thm; intro j _
  apply sumN_congr_thm; intro i _
  exact imul_comm_thm _ _

private theorem matInnerF_eq_trace_trans_mul : ∀ (m n : Nat) (A B : Mat),
    matInnerF m n A B = matTrace n (matMulRect m (matTrans A) B) := by
  intro m n A B
  show sumN m (fun i => sumN n (fun j => A i j * B i j)) =
    sumN n (fun j => sumN m (fun i => A i j * B i j))
  exact sumN_swap_thm m n (fun i j => A i j * B i j)

private theorem matFrob2_add : ∀ (m n : Nat) (A B : Mat),
    matFrob2 m n (matAdd A B) = matFrob2 m n A + 2 * matInnerF m n A B + matFrob2 m n B := by
  intro m n A B
  have h1 : ∀ i j, (A i j + B i j) * (A i j + B i j) =
      (A i j * A i j + 2 * (A i j * B i j)) + B i j * B i j := by
    intro i j
    rw [iadd_mul_thm, imul_add_thm, imul_add_thm, imul_comm_thm (B i j) (A i j),
      show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul,
      iadd_assoc_thm (A i j * A i j) (A i j * B i j) (A i j * B i j + B i j * B i j),
      ← iadd_assoc_thm (A i j * B i j) (A i j * B i j) (B i j * B i j),
      ← iadd_assoc_thm (A i j * A i j) (A i j * B i j + A i j * B i j) (B i j * B i j)]
  show sumN m (fun i => sumN n (fun j => (A i j + B i j) * (A i j + B i j))) =
    sumN m (fun i => sumN n (fun j => A i j * A i j)) +
    2 * sumN m (fun i => sumN n (fun j => A i j * B i j)) +
    sumN m (fun i => sumN n (fun j => B i j * B i j))
  have h2 : sumN m (fun i => sumN n (fun j => (A i j + B i j) * (A i j + B i j))) =
      sumN m (fun i => (sumN n (fun j => A i j * A i j) + 2 * sumN n (fun j => A i j * B i j)) +
        sumN n (fun j => B i j * B i j)) := by
    apply sumN_congr_thm; intro i _
    have hrow : sumN n (fun j => (A i j + B i j) * (A i j + B i j)) =
        sumN n (fun j => (A i j * A i j + 2 * (A i j * B i j)) + B i j * B i j) := by
      apply sumN_congr_thm; intro j _; exact h1 i j
    rw [hrow, sumN_add_thm, sumN_add_thm, sumN_mul_left_thm]
  rw [h2, sumN_add_thm, sumN_add_thm, sumN_mul_left_thm]

private theorem matFrob2_smul : ∀ (m n : Nat) (c : Int) (A : Mat),
    matFrob2 m n (matSmul c A) = (c * c) * matFrob2 m n A := by
  intro m n c A
  show sumN m (fun i => sumN n (fun j => (c * A i j) * (c * A i j))) =
    (c * c) * sumN m (fun i => sumN n (fun j => A i j * A i j))
  have h1 : sumN m (fun i => sumN n (fun j => (c * A i j) * (c * A i j))) =
      sumN m (fun i => (c * c) * sumN n (fun j => A i j * A i j)) := by
    apply sumN_congr_thm; intro i _
    rw [← sumN_mul_left_thm]
    apply sumN_congr_thm; intro j _
    exact imul_self_swap c (A i j)
  rw [h1, sumN_mul_left_thm]

private theorem matFrob2_nonneg : ∀ (m n : Nat) (A : Mat), (0 : Int) ≤ matFrob2 m n A := by
  intro m n A
  apply sumN_nonneg_thm; intro i _
  apply sumN_nonneg_thm; intro j _
  exact isquare_nonneg_thm _

private theorem matFrob2_eq_zero_iff : ∀ (m n : Nat) (A : Mat),
    matFrob2 m n A = 0 ↔ matEqOn m n A matZero := by
  intro m n A
  constructor
  · intro h0 i j hi hj
    have hrow : sumN n (fun t => A i t * A i t) = 0 :=
      sumN_eq_zero_of_nonneg_thm
        (fun _ _ => sumN_nonneg_thm (fun _ _ => isquare_nonneg_thm _)) h0 i hi
    have hsq : A i j * A i j = 0 :=
      sumN_eq_zero_of_nonneg_thm (fun _ _ => isquare_nonneg_thm _) hrow j hj
    exact isquare_eq_zero_thm (A i j) hsq
  · intro hzero
    refine Eq.trans (sumN_congr_thm ?_) (sumN_zero_thm m)
    intro i hi
    refine Eq.trans (sumN_congr_thm ?_) (sumN_zero_thm n)
    intro j hj
    have hz : A i j = 0 := hzero i j hi hj
    rw [hz, izero_mul_thm]

private theorem matFrob2_pos_of_ne_zero : ∀ {m n : Nat} {A : Mat},
    (∃ i j, i < m ∧ j < n ∧ A i j ≠ 0) → (0 : Int) < matFrob2 m n A := by
  intro m n A hex
  apply ipos_of_ne_zero_nonneg_thm (matFrob2_nonneg m n A)
  intro h0
  obtain ⟨i, j, hi, hj, hne⟩ := hex
  exact hne ((matFrob2_eq_zero_iff m n A).mp h0 i j hi hj)

private theorem matVecMul_add_mat : ∀ (k : Nat) (A B : Mat) (v : Vec) (i : Nat),
    matVecMul k (matAdd A B) v i = matVecMul k A v i + matVecMul k B v i := by
  intro k A B v i
  show sumN k (fun j => (A i j + B i j) * v j) =
    sumN k (fun j => A i j * v j) + sumN k (fun j => B i j * v j)
  rw [← sumN_add_thm]
  apply sumN_congr_thm; intro j _; exact iadd_mul_thm _ _ _

private theorem matVecMul_sub_mat : ∀ (k : Nat) (A B : Mat) (v : Vec) (i : Nat),
    matVecMul k (matSub A B) v i = matVecMul k A v i - matVecMul k B v i := by
  intro k A B v i
  show sumN k (fun j => (A i j - B i j) * v j) =
    sumN k (fun j => A i j * v j) - sumN k (fun j => B i j * v j)
  rw [← sumN_sub_thm]
  apply sumN_congr_thm; intro j _; exact isub_mul_thm _ _ _

private theorem matVecMul_smul_mat : ∀ (k : Nat) (c : Int) (A : Mat) (v : Vec) (i : Nat),
    matVecMul k (matSmul c A) v i = c * matVecMul k A v i := by
  intro k c A v i
  show sumN k (fun j => (c * A i j) * v j) = c * sumN k (fun j => A i j * v j)
  rw [← sumN_mul_left_thm]
  apply sumN_congr_thm; intro j _; exact imul_assoc_thm _ _ _

private theorem matVecMul_smul_vec : ∀ (k : Nat) (c : Int) (A : Mat) (v : Vec) (i : Nat),
    matVecMul k A (vecSmul c v) i = c * matVecMul k A v i := by
  intro k c A v i
  show sumN k (fun j => A i j * (c * v j)) = c * sumN k (fun j => A i j * v j)
  rw [← sumN_mul_left_thm]
  apply sumN_congr_thm; intro j _; exact imul_left_comm _ _ _

private theorem matVecMul_id : ∀ (d : Nat) (v : Vec) (i : Nat),
    i < d → matVecMul d matId v i = v i :=
  fun d v i hi => sumN_delta_left_thm d i v hi

private theorem matVecMul_zero_vec : ∀ (k : Nat) (A : Mat) (i : Nat),
    matVecMul k A vecZero i = 0 := by
  intro k A i
  exact Eq.trans (sumN_congr_thm (fun j _ => imul_zero_thm (A i j))) (sumN_zero_thm k)

private theorem matVecMul_mul : ∀ (p q : Nat) (A B : Mat) (v : Vec) (i : Nat),
    matVecMul q (matMulRect p A B) v i = matVecMul p A (matVecMul q B v) i := by
  intro p q A B v i
  show sumN q (fun j => sumN p (fun t => A i t * B t j) * v j) =
    sumN p (fun t => A i t * sumN q (fun j => B t j * v j))
  have h1 : sumN q (fun j => sumN p (fun t => A i t * B t j) * v j) =
      sumN q (fun j => sumN p (fun t => (A i t * B t j) * v j)) := by
    apply sumN_congr_thm; intro j _; rw [← sumN_mul_right_thm]
  rw [h1, sumN_swap_thm]
  apply sumN_congr_thm; intro t _
  rw [← sumN_mul_left_thm]
  apply sumN_congr_thm; intro j _
  exact imul_assoc_thm _ _ _

private theorem matSmul_isScaledProj : ∀ {d : Nat} {g c : Int} {P : Mat},
    IsScaledProj d g P → IsScaledProj d (c * g) (matSmul c P) := by
  intro d g c P ⟨hsym, hid⟩
  constructor
  · intro i j hi hj
    have h : P j i = P i j := hsym i j hi hj
    show c * P j i = c * P i j
    rw [h]
  · intro i j hi hj
    rw [matMulRect_smul_left, matMulRect_smul_right]
    have h : matMulRect d P P i j = g * P i j := hid i j hi hj
    show c * (c * matMulRect d P P i j) = (c * g) * (c * P i j)
    rw [h]
    show c * (c * (g * P i j)) = (c * g) * (c * P i j)
    rw [imul_assoc_thm c g (c * P i j), imul_left_comm g c (P i j)]

private theorem symm_adj_left_inv : ∀ {d r : Nat} {Δ : Int} {U A : Mat},
    IsSymmOn r A →
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    matEqOn r r (matMulRect r A (gramMat d U)) (matSmul Δ matId) := by
  intro d r Δ U A hA hGA i j hi hj
  have hG : IsSymmOn r (gramMat d U) := by
    intro a b _ _
    show sumN d (fun k => U k b * U k a) = sumN d (fun k => U k a * U k b)
    apply sumN_congr_thm; intro k _; exact imul_comm_thm _ _
  have htr : matMulRect r A (gramMat d U) i j = matMulRect r (gramMat d U) A j i := by
    have h1 : matMulRect r A (gramMat d U) i j =
        matMulRect r (matTrans A) (matTrans (gramMat d U)) i j :=
      (matMulRect_congr hA hG i j hi hj).symm
    rw [h1, ← matTrans_mul r (gramMat d U) A i j]
    rfl
  rw [htr, hGA j i hj hi]
  show Δ * (if j = i then 1 else 0) = Δ * (if i = j then 1 else 0)
  cases decEq i j with
  | isTrue h => rw [ite_pos_thm h, ite_pos_thm h.symm]
  | isFalse h => rw [ite_neg_thm h, ite_neg_thm (fun hji => h hji.symm)]

/-! ## Part 2 (Group A): Arbitrary-Dimension Exact Orthogonal Projector Algebra -/

/-- A1. The orthogonal complement `g I - P` of a symmetric matrix is symmetric. -/
theorem compProj_symm : ∀ (d : Nat) (g : Int) (P : Mat),
    IsSymmOn d P → IsSymmOn d (compProj g P) := by
  intro d g P hsym i j hi hj
  have hs : P j i = P i j := hsym i j hi hj
  show g * (if j = i then (1 : Int) else 0) - P j i = g * (if i = j then (1 : Int) else 0) - P i j
  rw [hs]
  cases decEq i j with
  | isTrue h => rw [ite_pos_thm h, ite_pos_thm h.symm]
  | isFalse h => rw [ite_neg_thm h, ite_neg_thm (fun hji => h hji.symm)]

/-- A2. Exact resolution of the scaled identity: `P + (g I - P) = g I`. -/
theorem proj_add_compProj : ∀ (d : Nat) (g : Int) (P : Mat),
    matEqOn d d (matAdd P (compProj g P)) (matSmul g matId) := by
  intro d g P i j _ _
  show P i j + (g * matId i j - P i j) = g * matId i j
  exact iadd_sub_cancel_rev_thm _ _

/-- A3. The orthogonal complement `g I - P` of a scaled orthogonal projector is itself a scaled orthogonal projector. -/
theorem compProj_isScaledProj : ∀ (d : Nat) (g : Int) (P : Mat),
    IsScaledProj d g P → IsScaledProj d g (compProj g P) := by
  intro d g P ⟨hsym, hid⟩
  refine ⟨compProj_symm d g P hsym, ?_⟩
  intro i j hi hj
  unfold compProj
  rw [matMulRect_sub_left, matMulRect_sub_right, matMulRect_sub_right]
  show (matMulRect d (matSmul g matId) (matSmul g matId) i j - matMulRect d (matSmul g matId) P i j) -
       (matMulRect d P (matSmul g matId) i j - matMulRect d P P i j) =
       g * (g * matId i j - P i j)
  rw [matMulRect_smul_left, matMulRect_smul_right, matMulRect_id_left d matId i j hi,
      matMulRect_smul_left, matMulRect_id_left d P i j hi,
      matMulRect_smul_right, matMulRect_id_right d P i j hj,
      hid i j hi hj]
  show (g * (g * matId i j) - g * P i j) - (g * P i j - g * P i j) = g * (g * matId i j - P i j)
  rw [isub_self_thm, isub_zero_thm, imul_sub_thm]

/-- A4. Right orthogonality: `P (g I - P) = 0`. -/
theorem proj_mul_compProj_zero : ∀ (d : Nat) (g : Int) (P : Mat),
    IsScaledProj d g P → matEqOn d d (matMulRect d P (compProj g P)) matZero := by
  intro d g P ⟨_, hid⟩ i j hi hj
  unfold compProj
  rw [matMulRect_sub_right, matMulRect_smul_right]
  have h : matMulRect d P P i j = g * P i j := hid i j hi hj
  show g * matMulRect d P matId i j - matMulRect d P P i j = 0
  rw [matMulRect_id_right d P i j hj, h]
  exact isub_self_thm _

/-- A5. Left orthogonality: `(g I - P) P = 0`. -/
theorem compProj_mul_proj_zero : ∀ (d : Nat) (g : Int) (P : Mat),
    IsScaledProj d g P → matEqOn d d (matMulRect d (compProj g P) P) matZero := by
  intro d g P ⟨_, hid⟩ i j hi hj
  unfold compProj
  rw [matMulRect_sub_left, matMulRect_smul_left]
  have h : matMulRect d P P i j = g * P i j := hid i j hi hj
  show g * matMulRect d matId P i j - matMulRect d P P i j = 0
  rw [matMulRect_id_left d P i j hi, h]
  exact isub_self_thm _

/-- A6. Exact trace conservation: `tr(P) + tr(g I - P) = g * d`. -/
theorem proj_trace_add_compProj_trace : ∀ (d : Nat) (g : Int) (P : Mat),
    matTrace d P + matTrace d (compProj g P) = g * Int.ofNat d := by
  intro d g P
  rw [← matTrace_add, matTrace_congr (proj_add_compProj d g P), matTrace_smul, matTrace_id]

/-- A7. Annihilation of the old-task eigenspace: if `P x = g x`, then `(g I - P) x = 0`. -/
theorem compProj_annihilates_eigenspace : ∀ (d : Nat) (g : Int) (P : Mat) (x : Vec),
    vecEqOn d (matVecMul d P x) (vecSmul g x) →
    vecEqOn d (matVecMul d (compProj g P) x) vecZero := by
  intro d g P x hfix i hi
  unfold compProj
  rw [matVecMul_sub_mat, matVecMul_smul_mat]
  have hf : matVecMul d P x i = g * x i := hfix i hi
  show g * matVecMul d matId x i - matVecMul d P x i = 0
  rw [matVecMul_id d x i hi, hf]
  exact isub_self_thm _

/-- A8. Arbitrary-dimension exact zero-forgetting law: `(W + ΔW P_perp) x = W x` whenever `P x = g x`. -/
theorem scaledProj_zero_forgetting : ∀ (d : Nat) (g : Int) (P W ΔW : Mat) (x : Vec),
    vecEqOn d (matVecMul d P x) (vecSmul g x) →
    vecEqOn d (matVecMul d (matAdd W (matMulRect d ΔW (compProj g P))) x) (matVecMul d W x) := by
  intro d g P W ΔW x hfix i hi
  rw [matVecMul_add_mat]
  show matVecMul d W x i + matVecMul d (matMulRect d ΔW (compProj g P)) x i = matVecMul d W x i
  rw [matVecMul_mul]
  have hann : matVecMul d ΔW (matVecMul d (compProj g P) x) i = 0 := by
    rw [matVecMul_congr (matEqOn_refl d d ΔW) (compProj_annihilates_eigenspace d g P x hfix) i hi]
    exact matVecMul_zero_vec d ΔW i
  rw [hann, iadd_zero]

/-- A9. Orthogonal update split: `ΔW P + ΔW P_perp = g ΔW`. -/
theorem scaledProj_update_decomp : ∀ (d : Nat) (g : Int) (P ΔW : Mat),
    matEqOn d d (matAdd (matMulRect d ΔW P) (matMulRect d ΔW (compProj g P))) (matSmul g ΔW) := by
  intro d g P ΔW i j hi hj
  show matMulRect d ΔW P i j + matMulRect d ΔW (compProj g P) i j = g * ΔW i j
  rw [← matMulRect_add_right,
      matMulRect_congr (matEqOn_refl d d ΔW) (proj_add_compProj d g P) i j hi hj,
      matMulRect_smul_right]
  show g * matMulRect d ΔW matId i j = g * ΔW i j
  rw [matMulRect_id_right d ΔW i j hj]

/-- A10. Zero Frobenius cross-term between old-task and nullspace update components: `<ΔW P, ΔW P_perp>_F = 0`. -/
theorem scaledProj_cross_inner_zero : ∀ (d : Nat) (g : Int) (P ΔW : Mat),
    IsScaledProj d g P →
    matInnerF d d (matMulRect d ΔW P) (matMulRect d ΔW (compProj g P)) = 0 := by
  intro d g P ΔW hP
  rw [matInnerF_eq_trace_trans_mul]
  have h1 : matEqOn d d (matMulRect d (matTrans (matMulRect d ΔW P)) (matMulRect d ΔW (compProj g P)))
      (matMulRect d P (matMulRect d (matMulRect d (matTrans ΔW) ΔW) (compProj g P))) := by
    intro i j hi hj
    have htr : matEqOn d d (matTrans (matMulRect d ΔW P)) (matMulRect d P (matTrans ΔW)) := by
      intro r c hr hc
      rw [matTrans_mul]
      exact matMulRect_congr hP.1 (matEqOn_refl d d (matTrans ΔW)) r c hr hc
    rw [matMulRect_congr htr (matEqOn_refl d d _) i j hi hj,
        matMulRect_assoc d d P (matTrans ΔW) (matMulRect d ΔW (compProj g P)) i j]
    have hinner : matEqOn d d (matMulRect d (matTrans ΔW) (matMulRect d ΔW (compProj g P)))
        (matMulRect d (matMulRect d (matTrans ΔW) ΔW) (compProj g P)) :=
      fun a b _ _ => (matMulRect_assoc d d (matTrans ΔW) ΔW (compProj g P) a b).symm
    exact matMulRect_congr (matEqOn_refl d d P) hinner i j hi hj
  rw [matTrace_congr h1, matTrace_mul_comm_rect]
  have h2 : matEqOn d d
      (matMulRect d (matMulRect d (matMulRect d (matTrans ΔW) ΔW) (compProj g P)) P) matZero := by
    intro i j hi hj
    show matMulRect d (matMulRect d (matMulRect d (matTrans ΔW) ΔW) (compProj g P)) P i j = 0
    rw [matMulRect_assoc d d (matMulRect d (matTrans ΔW) ΔW) (compProj g P) P i j,
        matMulRect_congr (matEqOn_refl d d _) (compProj_mul_proj_zero d g P hP) i j hi hj,
        matMulRect_zero_right]
  rw [matTrace_congr h2, matTrace_zero]

/-- A11. Arbitrary-dimension Pythagorean Frobenius decomposition: `g^2 ||ΔW||_F^2 = ||ΔW P||_F^2 + ||ΔW P_perp||_F^2`. -/
theorem scaledProj_pythagorean_frob : ∀ (d : Nat) (g : Int) (P ΔW : Mat),
    IsScaledProj d g P →
    (g * g) * matFrob2 d d ΔW =
      matFrob2 d d (matMulRect d ΔW P) + matFrob2 d d (matMulRect d ΔW (compProj g P)) := by
  intro d g P ΔW hP
  rw [← matFrob2_smul d d g ΔW,
      ← matFrob2_congr (scaledProj_update_decomp d g P ΔW),
      matFrob2_add, scaledProj_cross_inner_zero d g P ΔW hP, imul_zero_thm, iadd_zero]

/-- A12. Projecting an update onto the orthogonal complement never increases Frobenius energy. -/
theorem scaledProj_energy_nonincrease : ∀ (d : Nat) (g : Int) (P ΔW : Mat),
    IsScaledProj d g P →
    matFrob2 d d (matMulRect d ΔW (compProj g P)) ≤ (g * g) * matFrob2 d d ΔW := by
  intro d g P ΔW hP
  rw [scaledProj_pythagorean_frob d g P ΔW hP]
  exact ile_add_of_nonneg_left_thm (matFrob2_nonneg d d _)

/-- A13. Exact Frobenius-trace identity for any scaled orthogonal projector: `||P||_F^2 = g tr(P)`. -/
theorem scaledProj_frob2_eq_scale_trace : ∀ (d : Nat) (g : Int) (P : Mat),
    IsScaledProj d g P → matFrob2 d d P = g * matTrace d P := by
  intro d g P ⟨hsym, hid⟩
  show matInnerF d d P P = g * matTrace d P
  rw [matInnerF_eq_trace_trans_mul,
      matTrace_congr (matMulRect_congr hsym (matEqOn_refl d d P)),
      matTrace_congr hid, matTrace_smul]

/-- A14. Any scaled orthogonal projector with positive denominator has nonnegative trace. -/
theorem scaledProj_trace_nonneg : ∀ (d : Nat) (g : Int) (P : Mat),
    IsScaledProj d g P → (0 : Int) < g → (0 : Int) ≤ matTrace d P := by
  intro d g P hP hg
  apply inonneg_of_mul_nonneg_pos_left hg
  rw [← scaledProj_frob2_eq_scale_trace d g P hP]
  exact matFrob2_nonneg d d P

/-! ## Part 3 (Group B): Arbitrary-`(d, r)` Gram-Adjugate Projector & Continual-Learning Laws -/

/-- B1. The Gram matrix `G = U^T U` is symmetric for any `d × r` integer basis `U`. -/
theorem gramMat_symm : ∀ (d r : Nat) (U : Mat), IsSymmOn r (gramMat d U) := by
  intro d r U i j _ _
  show sumN d (fun k => U k j * U k i) = sumN d (fun k => U k i * U k j)
  apply sumN_congr_thm; intro k _; exact imul_comm_thm _ _

/-- B2. If the Gram adjugate `A` is symmetric, then `U A U^T` is symmetric. -/
theorem gramProj_symm : ∀ (d r : Nat) (U A : Mat),
    IsSymmOn r A → IsSymmOn d (gramProj r U A) := by
  intro d r U A hA i j hi hj
  show matTrans (matMulRect r (matMulRect r U A) (matTrans U)) i j =
    matMulRect r (matMulRect r U A) (matTrans U) i j
  rw [matTrans_mul]
  have htr : matEqOn r d (matTrans (matMulRect r U A)) (matMulRect r A (matTrans U)) := by
    intro a b ha hb
    rw [matTrans_mul]
    exact matMulRect_congr hA (matEqOn_refl r d (matTrans U)) a b ha hb
  have hUU : matEqOn d r (matTrans (matTrans U)) U := fun _ _ _ _ => rfl
  rw [matMulRect_congr hUU htr i j hi hj, ← matMulRect_assoc r r U A (matTrans U) i j]

/-- B3. Any symmetric exact Gram adjugate `G A = Δ I_r` yields a `Δ`-scaled orthogonal projector `U A U^T`. -/
theorem gramProj_isScaledProj : ∀ (d r : Nat) (Δ : Int) (U A : Mat),
    IsSymmOn r A →
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    IsScaledProj d Δ (gramProj r U A) := by
  intro d r Δ U A hA hGA
  refine ⟨gramProj_symm d r U A hA, ?_⟩
  intro i j hi hj
  show matMulRect d (matMulRect r (matMulRect r U A) (matTrans U))
      (matMulRect r (matMulRect r U A) (matTrans U)) i j =
    matSmul Δ (matMulRect r (matMulRect r U A) (matTrans U)) i j
  rw [matMulRect_assoc r d (matMulRect r U A) (matTrans U) (matMulRect r (matMulRect r U A) (matTrans U)) i j]
  have hmid : matEqOn r d
      (matMulRect d (matTrans U) (matMulRect r (matMulRect r U A) (matTrans U)))
      (matSmul Δ (matTrans U)) := by
    intro a b ha hb
    rw [← matMulRect_assoc d r (matTrans U) (matMulRect r U A) (matTrans U) a b]
    have h1 : matEqOn r r (matMulRect d (matTrans U) (matMulRect r U A)) (matSmul Δ matId) := by
      intro p q hp hq
      rw [← matMulRect_assoc d r (matTrans U) U A p q]
      exact hGA p q hp hq
    rw [matMulRect_congr h1 (matEqOn_refl r d (matTrans U)) a b ha hb,
        matMulRect_smul_left, matMulRect_id_left r (matTrans U) a b ha]
    rfl
  rw [matMulRect_congr (matEqOn_refl d r (matMulRect r U A)) hmid i j hi hj,
      matMulRect_smul_right]
  rfl

/-- B4. The Gram-adjugate projector fixes every old-task vector `U α` up to exact factor `Δ`. -/
theorem gramProj_fixes_span : ∀ (d r : Nat) (Δ : Int) (U A : Mat) (α : Vec),
    IsSymmOn r A →
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    vecEqOn d (matVecMul d (gramProj r U A) (matVecMul r U α)) (vecSmul Δ (matVecMul r U α)) := by
  intro d r Δ U A α hA hGA i hi
  have hAG : matEqOn r r (matMulRect r A (gramMat d U)) (matSmul Δ matId) :=
    symm_adj_left_inv hA hGA
  show matVecMul d (matMulRect r (matMulRect r U A) (matTrans U)) (matVecMul r U α) i =
    Δ * matVecMul r U α i
  rw [matVecMul_mul r d (matMulRect r U A) (matTrans U) (matVecMul r U α) i]
  have hstep : vecEqOn r (matVecMul d (matTrans U) (matVecMul r U α))
      (matVecMul r (gramMat d U) α) :=
    fun k _ => (matVecMul_mul d r (matTrans U) U α k).symm
  rw [matVecMul_congr (matEqOn_refl d r (matMulRect r U A)) hstep i hi,
      matVecMul_mul r r U A (matVecMul r (gramMat d U) α) i]
  have hAGv : vecEqOn r (matVecMul r A (matVecMul r (gramMat d U) α)) (vecSmul Δ α) := by
    intro k hk
    rw [← matVecMul_mul r r A (gramMat d U) α k,
        matVecMul_congr hAG (fun _ _ => rfl) k hk,
        matVecMul_smul_mat, matVecMul_id r α k hk]
    rfl
  rw [matVecMul_congr (matEqOn_refl d r U) hAGv i hi, matVecMul_smul_vec]

/-- B5. The orthogonal-complement projector `Δ I - U A U^T` annihilates every vector `U α` in the old-task span. -/
theorem gramPerp_annihilates_span : ∀ (d r : Nat) (Δ : Int) (U A : Mat) (α : Vec),
    IsSymmOn r A →
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    vecEqOn d (matVecMul d (gramPerp r Δ U A) (matVecMul r U α)) vecZero := by
  intro d r Δ U A α hA hGA
  exact compProj_annihilates_eigenspace d Δ (gramProj r U A) (matVecMul r U α)
    (gramProj_fixes_span d r Δ U A α hA hGA)

/-- B6. Master Arbitrary-`(d, r)` Exact Zero-Forgetting Theorem: `(W + ΔW P_perp)(U α) = W(U α)` identically. -/
theorem gramPerp_zero_forgetting : ∀ (d r : Nat) (Δ : Int) (U A W ΔW : Mat) (α : Vec),
    IsSymmOn r A →
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    vecEqOn d (matVecMul d (matAdd W (matMulRect d ΔW (gramPerp r Δ U A))) (matVecMul r U α))
      (matVecMul d W (matVecMul r U α)) := by
  intro d r Δ U A W ΔW α hA hGA
  exact scaledProj_zero_forgetting d Δ (gramProj r U A) W ΔW (matVecMul r U α)
    (gramProj_fixes_span d r Δ U A α hA hGA)

/-- B7. Sequential two-step continual-learning zero forgetting: `(W + ΔW1 P_perp + ΔW2 P_perp)(U α) = W(U α)`. -/
theorem gramPerp_multi_step_zero_forgetting : ∀ (d r : Nat) (Δ : Int) (U A W ΔW1 ΔW2 : Mat) (α : Vec),
    IsSymmOn r A →
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    vecEqOn d
      (matVecMul d (matAdd (matAdd W (matMulRect d ΔW1 (gramPerp r Δ U A)))
        (matMulRect d ΔW2 (gramPerp r Δ U A))) (matVecMul r U α))
      (matVecMul d W (matVecMul r U α)) := by
  intro d r Δ U A W ΔW1 ΔW2 α hA hGA i hi
  have h1 := gramPerp_zero_forgetting d r Δ U A (matAdd W (matMulRect d ΔW1 (gramPerp r Δ U A))) ΔW2 α hA hGA i hi
  have h2 := gramPerp_zero_forgetting d r Δ U A W ΔW1 α hA hGA i hi
  exact Eq.trans h1 h2

/-- B8. Exact trace-rank identity in arbitrary `(d, r)`: `tr(U A U^T) = r * Δ`. -/
theorem gramProj_trace_eq_rank_mul_det : ∀ (d r : Nat) (Δ : Int) (U A : Mat),
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    matTrace d (gramProj r U A) = Int.ofNat r * Δ := by
  intro d r Δ U A hGA
  show matTrace d (matMulRect r (matMulRect r U A) (matTrans U)) = Int.ofNat r * Δ
  rw [matTrace_mul_comm_rect]
  have h1 : matEqOn r r (matMulRect d (matTrans U) (matMulRect r U A)) (matSmul Δ matId) := by
    intro i j hi hj
    rw [← matMulRect_assoc d r (matTrans U) U A i j]
    exact hGA i j hi hj
  rw [matTrace_congr h1, matTrace_smul, matTrace_id, imul_comm_thm]

/-- B9. Exact complementary trace-codimension identity: `tr(Δ I - U A U^T) = (d - r) * Δ`. -/
theorem gramPerp_trace_eq_codim_mul_det : ∀ (d r : Nat) (Δ : Int) (U A : Mat),
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    matTrace d (gramPerp r Δ U A) = (Int.ofNat d - Int.ofNat r) * Δ := by
  intro d r Δ U A hGA
  show matTrace d (matSub (matSmul Δ matId) (gramProj r U A)) = (Int.ofNat d - Int.ofNat r) * Δ
  rw [matTrace_sub, matTrace_smul, matTrace_id, gramProj_trace_eq_rank_mul_det d r Δ U A hGA,
      isub_mul_thm, imul_comm_thm Δ (Int.ofNat d)]

/-- B10. Arbitrary-`(d, r)` Gram-projector Pythagorean Frobenius decomposition. -/
theorem gramProj_pythagorean_frob : ∀ (d r : Nat) (Δ : Int) (U A ΔW : Mat),
    IsSymmOn r A →
    matEqOn r r (matMulRect r (gramMat d U) A) (matSmul Δ matId) →
    (Δ * Δ) * matFrob2 d d ΔW =
      matFrob2 d d (matMulRect d ΔW (gramProj r U A)) +
      matFrob2 d d (matMulRect d ΔW (gramPerp r Δ U A)) := by
  intro d r Δ U A ΔW hA hGA
  exact scaledProj_pythagorean_frob d Δ (gramProj r U A) ΔW (gramProj_isScaledProj d r Δ U A hA hGA)

/-! ## Part 4 (Group C): Arbitrary-Dimension Two-Subspace Projector Interference Bounds -/

/-- C1. General arbitrary-dimension Frobenius Cauchy-Schwarz inequality: `<A, B>_F^2 ≤ ||A||_F^2 ||B||_F^2`. -/
theorem frob_cauchy_schwarz : ∀ (m n : Nat) (A B : Mat),
    matInnerF m n A B * matInnerF m n A B ≤ matFrob2 m n A * matFrob2 m n B :=
  sumN_double_cauchy_schwarz_thm

/-- C2. Exact Frobenius expansion of a sum of two orthogonal projectors: `||P + Q||_F^2 = tr(P) + tr(Q) + 2 tr(P Q)`. -/
theorem unitProj_frob2_sum : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matFrob2 d d (matAdd P Q) = matTrace d P + matTrace d Q + 2 * matTrace d (matMulRect d P Q) := by
  intro d P Q hP hQ
  rw [matFrob2_add,
      scaledProj_frob2_eq_scale_trace d 1 P hP, ione_mul,
      scaledProj_frob2_eq_scale_trace d 1 Q hQ, ione_mul,
      matInnerF_eq_trace_trans_mul,
      matTrace_congr (matMulRect_congr hP.1 (matEqOn_refl d d Q)),
      iadd_assoc_thm, iadd_comm_thm (2 * matTrace d (matMulRect d P Q)) (matTrace d Q),
      ← iadd_assoc_thm]

/-- C3. Exact two-subspace interference identity:
    `2 tr(P) + 2 c tr(Q) - ||P + Q||_F^2 = tr(P) + (2 c - 1) tr(Q) - 2 tr(P Q)`. -/
theorem two_proj_interference_identity : ∀ (d : Nat) (c : Int) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    interferenceObj d c P Q =
      matTrace d P + (2 * c - 1) * matTrace d Q - 2 * matTrace d (matMulRect d P Q) := by
  intro d c P Q hP hQ
  unfold interferenceObj
  rw [unitProj_frob2_sum d P Q hP hQ]
  generalize matTrace d P = tP
  generalize matTrace d Q = tQ
  generalize matTrace d (matMulRect d P Q) = tPQ
  have h2tP : 2 * tP = tP + tP := by
    rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul]
  have h2ctQ : (2 * c - 1) * tQ = 2 * c * tQ - tQ := by
    rw [isub_mul_thm, ione_mul]
  rw [h2tP, h2ctQ,
      isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
      ineg_add_rev_thm, ineg_add_rev_thm]
  rw [iadd_assoc_thm (tP + tP) (2 * c * tQ) ((-tP + -tQ) + -(2 * tPQ)),
      iadd_assoc_thm tP tP (2 * c * tQ + ((-tP + -tQ) + -(2 * tPQ))),
      ← iadd_assoc_thm (2 * c * tQ) (-tP + -tQ) (-(2 * tPQ)),
      iadd_comm_thm (2 * c * tQ) (-tP + -tQ),
      iadd_assoc_thm (-tP) (-tQ) (2 * c * tQ),
      ← iadd_assoc_thm tP ((-tP) + (-tQ + 2 * c * tQ)) (-(2 * tPQ)),
      ← iadd_assoc_thm tP (-tP) (-tQ + 2 * c * tQ),
      iadd_neg_self_thm, izero_add_thm, iadd_comm_thm (-tQ) (2 * c * tQ),
      ← iadd_assoc_thm tP (2 * c * tQ + -tQ) (-(2 * tPQ))]

/-- C4. Exact quadratic forgetting cost: `||P Q||_F^2 = tr(P Q)` for any two unit orthogonal projectors. -/
theorem two_proj_frob_pq_eq_trace_pq : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matFrob2 d d (matMulRect d P Q) = matTrace d (matMulRect d P Q) := by
  intro d P Q hP hQ
  show matInnerF d d (matMulRect d P Q) (matMulRect d P Q) = matTrace d (matMulRect d P Q)
  rw [matInnerF_eq_trace_trans_mul]
  have h1 : matEqOn d d (matMulRect d (matTrans (matMulRect d P Q)) (matMulRect d P Q))
      (matMulRect d Q (matMulRect d P Q)) := by
    intro i j hi hj
    have htr : matEqOn d d (matTrans (matMulRect d P Q)) (matMulRect d Q P) := by
      intro a b ha hb
      rw [matTrans_mul]
      exact matMulRect_congr hQ.1 hP.1 a b ha hb
    rw [matMulRect_congr htr (matEqOn_refl d d _) i j hi hj,
        matMulRect_assoc d d Q P (matMulRect d P Q) i j]
    have hPPQ : matEqOn d d (matMulRect d P (matMulRect d P Q)) (matMulRect d P Q) := by
      intro a b ha hb
      rw [← matMulRect_assoc d d P P Q a b,
          matMulRect_congr hP.2 (matEqOn_refl d d Q) a b ha hb,
          matMulRect_smul_left]
      show 1 * matMulRect d P Q a b = matMulRect d P Q a b
      exact ione_mul _
    exact matMulRect_congr (matEqOn_refl d d Q) hPPQ i j hi hj
  rw [matTrace_congr h1, matTrace_mul_comm_rect]
  have h2 : matEqOn d d (matMulRect d (matMulRect d P Q) Q) (matMulRect d P Q) := by
    intro i j hi hj
    rw [matMulRect_assoc d d P Q Q i j,
        matMulRect_congr (matEqOn_refl d d P) hQ.2 i j hi hj,
        matMulRect_smul_right]
    show 1 * matMulRect d P Q i j = matMulRect d P Q i j
    exact ione_mul _
  exact matTrace_congr h2

/-- C5. Nonnegativity of projector overlap trace: `0 ≤ tr(P Q)`. -/
theorem two_proj_trace_pq_nonneg : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q → (0 : Int) ≤ matTrace d (matMulRect d P Q) := by
  intro d P Q hP hQ
  rw [← two_proj_frob_pq_eq_trace_pq d P Q hP hQ]
  exact matFrob2_nonneg d d _

/-- C6. Sharp upper bound on the interference objective: `2 tr(P) + 2 c tr(Q) - ||P + Q||_F^2 ≤ tr(P) + (2 c - 1) tr(Q)`. -/
theorem two_proj_interference_upper_bound : ∀ (d : Nat) (c : Int) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    interferenceObj d c P Q ≤ matTrace d P + (2 * c - 1) * matTrace d Q := by
  intro d c P Q hP hQ
  rw [two_proj_interference_identity d c P Q hP hQ]
  apply ile_of_sub_nonneg_thm
  rw [isub_sub_cancel_thm]
  exact inonneg_mul_thm izero_le_two_thm (two_proj_trace_pq_nonneg d P Q hP hQ)

/-- C7. Uniqueness of the interference maximum: the upper bound is achieved iff `P Q = 0` (exact zero overlap). -/
theorem two_proj_interference_max_iff_zero_overlap : ∀ (d : Nat) (c : Int) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    (interferenceObj d c P Q = matTrace d P + (2 * c - 1) * matTrace d Q ↔
      matEqOn d d (matMulRect d P Q) matZero) := by
  intro d c P Q hP hQ
  rw [two_proj_interference_identity d c P Q hP hQ]
  constructor
  · intro heq
    have hsub : (matTrace d P + (2 * c - 1) * matTrace d Q) -
        (matTrace d P + (2 * c - 1) * matTrace d Q - 2 * matTrace d (matMulRect d P Q)) = 0 := by
      rw [heq, isub_self_thm]
    rw [isub_sub_cancel_thm] at hsub
    have hpq0 : matTrace d (matMulRect d P Q) = 0 := imul_eq_zero_of_pos_left_thm ipos_two_thm hsub
    rw [← two_proj_frob_pq_eq_trace_pq d P Q hP hQ] at hpq0
    exact (matFrob2_eq_zero_iff d d (matMulRect d P Q)).mp hpq0
  · intro hzero
    have hf0 : matFrob2 d d (matMulRect d P Q) = 0 :=
      (matFrob2_eq_zero_iff d d (matMulRect d P Q)).mpr hzero
    rw [two_proj_frob_pq_eq_trace_pq d P Q hP hQ] at hf0
    rw [hf0, imul_zero_thm, isub_zero_thm]

/-- C8. Strict forgetting cost for any nonzero subspace overlap: `P Q ≠ 0` implies `tr(P Q) > 0` and strict objective drop. -/
theorem two_proj_nonzero_overlap_strict_cost : ∀ (d : Nat) (c : Int) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    (∃ i j, i < d ∧ j < d ∧ matMulRect d P Q i j ≠ 0) →
    (0 : Int) < matTrace d (matMulRect d P Q) ∧
    interferenceObj d c P Q < matTrace d P + (2 * c - 1) * matTrace d Q := by
  intro d c P Q hP hQ hex
  have hpos : (0 : Int) < matTrace d (matMulRect d P Q) := by
    rw [← two_proj_frob_pq_eq_trace_pq d P Q hP hQ]
    exact matFrob2_pos_of_ne_zero hex
  refine ⟨hpos, ?_⟩
  rw [two_proj_interference_identity d c P Q hP hQ]
  apply ilt_of_sub_pos_thm
  rw [isub_sub_cancel_thm]
  exact ipos_mul_pos_thm ipos_two_thm hpos

/-- C9. Overlap trace cannot exceed the old-task rank: `tr(P Q) ≤ tr(P)`. -/
theorem two_proj_trace_pq_le_trace_p : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matTrace d (matMulRect d P Q) ≤ matTrace d P := by
  intro d P Q hP hQ
  apply ile_of_sub_nonneg_thm
  have hdiff : matTrace d P - matTrace d (matMulRect d P Q) =
      matTrace d (matMulRect d P (compProj 1 Q)) := by
    have heq : matEqOn d d (matMulRect d P (compProj 1 Q)) (matSub P (matMulRect d P Q)) := by
      intro i j hi hj
      unfold compProj
      rw [matMulRect_sub_right, matMulRect_smul_right, matMulRect_id_right d P i j hj]
      show 1 * P i j - matMulRect d P Q i j = P i j - matMulRect d P Q i j
      rw [ione_mul]
    rw [matTrace_congr heq, matTrace_sub]
  rw [hdiff]
  exact two_proj_trace_pq_nonneg d P (compProj 1 Q) hP (compProj_isScaledProj d 1 Q hQ)

/-- C10. Overlap trace cannot exceed the new-task rank: `tr(P Q) ≤ tr(Q)`. -/
theorem two_proj_trace_pq_le_trace_q : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matTrace d (matMulRect d P Q) ≤ matTrace d Q := by
  intro d P Q hP hQ
  rw [matTrace_mul_comm_rect]
  exact two_proj_trace_pq_le_trace_p d Q P hQ hP

/-- C11. Projector overlap Cauchy-Schwarz bound: `tr(P Q)^2 ≤ tr(P) tr(Q)`. -/
theorem two_proj_trace_pq_cauchy_schwarz : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matTrace d (matMulRect d P Q) * matTrace d (matMulRect d P Q) ≤ matTrace d P * matTrace d Q := by
  intro d P Q hP hQ
  have hnn : (0 : Int) ≤ matTrace d (matMulRect d P Q) := two_proj_trace_pq_nonneg d P Q hP hQ
  have hPnn : (0 : Int) ≤ matTrace d P := scaledProj_trace_nonneg d 1 P hP ipos_one_thm
  have hleP : matTrace d (matMulRect d P Q) ≤ matTrace d P := two_proj_trace_pq_le_trace_p d P Q hP hQ
  have hleQ : matTrace d (matMulRect d P Q) ≤ matTrace d Q := two_proj_trace_pq_le_trace_q d P Q hP hQ
  exact ile_trans_thm (imul_le_mul_right_nonneg_thm hnn hleP) (imul_le_mul_left_nonneg_thm hPnn hleQ)

/-- C12. Cleared-denominator quadratic forgetting cost: `||P Q||_F^2 = gP gQ tr(P Q)` for scaled projectors. -/
theorem scaled_two_proj_frob_pq_eq_scale_trace : ∀ (d : Nat) (gP gQ : Int) (P Q : Mat),
    IsScaledProj d gP P → IsScaledProj d gQ Q →
    matFrob2 d d (matMulRect d P Q) = (gP * gQ) * matTrace d (matMulRect d P Q) := by
  intro d gP gQ P Q hP hQ
  show matInnerF d d (matMulRect d P Q) (matMulRect d P Q) = (gP * gQ) * matTrace d (matMulRect d P Q)
  rw [matInnerF_eq_trace_trans_mul]
  have h1 : matEqOn d d (matMulRect d (matTrans (matMulRect d P Q)) (matMulRect d P Q))
      (matSmul gP (matMulRect d Q (matMulRect d P Q))) := by
    intro i j hi hj
    have htr : matEqOn d d (matTrans (matMulRect d P Q)) (matMulRect d Q P) := by
      intro a b ha hb
      rw [matTrans_mul]
      exact matMulRect_congr hQ.1 hP.1 a b ha hb
    rw [matMulRect_congr htr (matEqOn_refl d d _) i j hi hj,
        matMulRect_assoc d d Q P (matMulRect d P Q) i j]
    have hPPQ : matEqOn d d (matMulRect d P (matMulRect d P Q)) (matSmul gP (matMulRect d P Q)) := by
      intro a b ha hb
      rw [← matMulRect_assoc d d P P Q a b,
          matMulRect_congr hP.2 (matEqOn_refl d d Q) a b ha hb,
          matMulRect_smul_left]
      rfl
    rw [matMulRect_congr (matEqOn_refl d d Q) hPPQ i j hi hj, matMulRect_smul_right]
    rfl
  rw [matTrace_congr h1, matTrace_smul, matTrace_mul_comm_rect]
  have h2 : matEqOn d d (matMulRect d (matMulRect d P Q) Q) (matSmul gQ (matMulRect d P Q)) := by
    intro i j hi hj
    rw [matMulRect_assoc d d P Q Q i j,
        matMulRect_congr (matEqOn_refl d d P) hQ.2 i j hi hj,
        matMulRect_smul_right]
    rfl
  rw [matTrace_congr h2, matTrace_smul, ← imul_assoc_thm]

/-- C13. Cleared-denominator two-subspace interference identity at common denominator `D = gP * gQ`. -/
theorem scaled_two_proj_interference_identity : ∀ (d : Nat) (gP gQ c : Int) (P Q : Mat),
    IsScaledProj d gP P → IsScaledProj d gQ Q →
    scaledInterferenceObj d (gP * gQ) c (matSmul gQ P) (matSmul gP Q) =
      (gP * gQ) * matTrace d (matSmul gQ P) +
      (2 * c - 1) * ((gP * gQ) * matTrace d (matSmul gP Q)) -
      2 * matTrace d (matMulRect d (matSmul gQ P) (matSmul gP Q)) := by
  intro d gP gQ c P Q hP hQ
  have hP' : IsScaledProj d (gP * gQ) (matSmul gQ P) := by
    have h := matSmul_isScaledProj (c := gQ) hP
    rw [imul_comm_thm gQ gP] at h
    exact h
  have hQ' : IsScaledProj d (gP * gQ) (matSmul gP Q) := matSmul_isScaledProj (c := gP) hQ
  unfold scaledInterferenceObj
  rw [matFrob2_add,
      scaledProj_frob2_eq_scale_trace d (gP * gQ) (matSmul gQ P) hP',
      scaledProj_frob2_eq_scale_trace d (gP * gQ) (matSmul gP Q) hQ',
      matInnerF_eq_trace_trans_mul,
      matTrace_congr (matMulRect_congr hP'.1 (matEqOn_refl d d _))]
  rw [imul_assoc_thm 2 (gP * gQ) (matTrace d (matSmul gQ P)),
      imul_assoc_thm (2 * c) (gP * gQ) (matTrace d (matSmul gP Q))]
  generalize (gP * gQ) * matTrace d (matSmul gQ P) = a
  generalize (gP * gQ) * matTrace d (matSmul gP Q) = b
  generalize matTrace d (matMulRect d (matSmul gQ P) (matSmul gP Q)) = t
  have ha : 2 * a = a + a := by
    rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul]
  have hbm1 : (2 * c - 1) * b = (2 * c) * b - b := by
    rw [isub_mul_thm, ione_mul]
  rw [ha, hbm1,
      isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
      ineg_add_rev_thm, ineg_add_rev_thm]
  rw [iadd_assoc_thm (a + a) (2 * c * b) ((-a + -(2 * t)) + -b),
      iadd_assoc_thm a a (2 * c * b + ((-a + -(2 * t)) + -b)),
      iadd_comm_thm (-a + -(2 * t)) (-b),
      ← iadd_assoc_thm (2 * c * b) (-b) (-a + -(2 * t)),
      iadd_comm_thm (2 * c * b + -b) (-a + -(2 * t)),
      iadd_assoc_thm (-a) (-(2 * t)) (2 * c * b + -b),
      iadd_comm_thm (-(2 * t)) (2 * c * b + -b),
      ← iadd_assoc_thm a (-a) ((2 * c * b + -b) + -(2 * t)),
      iadd_neg_self_thm, izero_add_thm,
      ← iadd_assoc_thm a (2 * c * b + -b) (-(2 * t))]

/-- C14. Cleared-denominator sharp interference upper bound for arbitrary scaled projectors. -/
theorem scaled_two_proj_interference_upper_bound : ∀ (d : Nat) (gP gQ c : Int) (P Q : Mat),
    IsScaledProj d gP P → IsScaledProj d gQ Q →
    scaledInterferenceObj d (gP * gQ) c (matSmul gQ P) (matSmul gP Q) ≤
      (gP * gQ) * matTrace d (matSmul gQ P) +
      (2 * c - 1) * ((gP * gQ) * matTrace d (matSmul gP Q)) := by
  intro d gP gQ c P Q hP hQ
  rw [scaled_two_proj_interference_identity d gP gQ c P Q hP hQ]
  apply ile_of_sub_nonneg_thm
  rw [isub_sub_cancel_thm]
  have htr_nn : (0 : Int) ≤ matTrace d (matMulRect d (matSmul gQ P) (matSmul gP Q)) := by
    have h1 : matEqOn d d (matMulRect d (matSmul gQ P) (matSmul gP Q))
        (matSmul (gP * gQ) (matMulRect d P Q)) := by
      intro i j _ _
      rw [matMulRect_smul_left, matMulRect_smul_right]
      show gQ * (gP * matMulRect d P Q i j) = (gP * gQ) * matMulRect d P Q i j
      rw [← imul_assoc_thm, imul_comm_thm gQ gP]
    rw [matTrace_congr h1, matTrace_smul, ← scaled_two_proj_frob_pq_eq_scale_trace d gP gQ P Q hP hQ]
    exact matFrob2_nonneg d d _
  exact inonneg_mul_thm izero_le_two_thm htr_nn

/-- C15. Cleared-denominator uniqueness of the interference maximum: attained iff `P Q = 0`. -/
theorem scaled_two_proj_zero_overlap_iff_max : ∀ (d : Nat) (gP gQ c : Int) (P Q : Mat),
    IsScaledProj d gP P → IsScaledProj d gQ Q →
    (scaledInterferenceObj d (gP * gQ) c (matSmul gQ P) (matSmul gP Q) =
      (gP * gQ) * matTrace d (matSmul gQ P) +
      (2 * c - 1) * ((gP * gQ) * matTrace d (matSmul gP Q)) ↔
      matEqOn d d (matMulRect d P Q) matZero) := by
  intro d gP gQ c P Q hP hQ
  have hD : matTrace d (matMulRect d (matSmul gQ P) (matSmul gP Q)) = matFrob2 d d (matMulRect d P Q) := by
    have h1 : matEqOn d d (matMulRect d (matSmul gQ P) (matSmul gP Q))
        (matSmul (gP * gQ) (matMulRect d P Q)) := by
      intro i j _ _
      rw [matMulRect_smul_left, matMulRect_smul_right]
      show gQ * (gP * matMulRect d P Q i j) = (gP * gQ) * matMulRect d P Q i j
      rw [← imul_assoc_thm, imul_comm_thm gQ gP]
    rw [matTrace_congr h1, matTrace_smul, ← scaled_two_proj_frob_pq_eq_scale_trace d gP gQ P Q hP hQ]
  rw [scaled_two_proj_interference_identity d gP gQ c P Q hP hQ, hD]
  constructor
  · intro heq
    have hsub : ((gP * gQ) * matTrace d (matSmul gQ P) + (2 * c - 1) * ((gP * gQ) * matTrace d (matSmul gP Q))) -
        ((gP * gQ) * matTrace d (matSmul gQ P) + (2 * c - 1) * ((gP * gQ) * matTrace d (matSmul gP Q)) -
          2 * matFrob2 d d (matMulRect d P Q)) = 0 := by
      rw [heq, isub_self_thm]
    rw [isub_sub_cancel_thm] at hsub
    have hf0 : matFrob2 d d (matMulRect d P Q) = 0 := imul_eq_zero_of_pos_left_thm ipos_two_thm hsub
    exact (matFrob2_eq_zero_iff d d _).mp hf0
  · intro hzero
    rw [(matFrob2_eq_zero_iff d d _).mpr hzero, imul_zero_thm, isub_zero_thm]

/-! ## Part 5 (Group D): Dimension Pigeonhole Capacity Floor & Impossibility Certificates -/

/-- D1. Exact complement-overlap identity: `tr(P Q) = (tr(P) + tr(Q) - d) + ||(I - P)(I - Q)||_F^2`. -/
theorem pigeonhole_complement_identity : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matTrace d (matMulRect d P Q) =
      (matTrace d P + matTrace d Q - Int.ofNat d) +
      matFrob2 d d (matMulRect d (compProj 1 P) (compProj 1 Q)) := by
  intro d P Q hP hQ
  rw [two_proj_frob_pq_eq_trace_pq d (compProj 1 P) (compProj 1 Q)
        (compProj_isScaledProj d 1 P hP) (compProj_isScaledProj d 1 Q hQ)]
  have hexp : matEqOn d d (matMulRect d (compProj 1 P) (compProj 1 Q))
      (matSub (matSub matId Q) (matSub P (matMulRect d P Q))) := by
    intro i j hi hj
    unfold compProj
    rw [matMulRect_sub_left, matMulRect_sub_right, matMulRect_sub_right,
        matMulRect_smul_left, matMulRect_smul_right, matMulRect_id_left d matId i j hi,
        matMulRect_smul_left, matMulRect_id_left d Q i j hi,
        matMulRect_smul_right, matMulRect_id_right d P i j hj]
    show (1 * (1 * matId i j) - 1 * Q i j) - (1 * P i j - matMulRect d P Q i j) =
      (matId i j - Q i j) - (P i j - matMulRect d P Q i j)
    rw [ione_mul, ione_mul, ione_mul, ione_mul]
  rw [matTrace_congr hexp, matTrace_sub, matTrace_sub, matTrace_sub, matTrace_id]
  generalize matTrace d P = tP
  generalize matTrace d Q = tQ
  generalize matTrace d (matMulRect d P Q) = tPQ
  generalize Int.ofNat d = D
  rw [isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
      ineg_add_rev_thm, ineg_neg]
  rw [iadd_assoc_thm (tP + tQ) (-D) ((D + -tQ) + (-tP + tPQ)),
      ← iadd_assoc_thm (-D) (D + -tQ) (-tP + tPQ),
      ← iadd_assoc_thm (-D) D (-tQ), ineg_add_self_thm, izero_add_thm,
      iadd_assoc_thm tP tQ (-tQ + (-tP + tPQ)),
      ← iadd_assoc_thm tQ (-tQ) (-tP + tPQ), iadd_neg_self_thm, izero_add_thm,
      ← iadd_assoc_thm tP (-tP) tPQ, iadd_neg_self_thm, izero_add_thm]

/-- D2. Dimension pigeonhole overlap floor: `tr(P) + tr(Q) - d ≤ tr(P Q)`. -/
theorem pigeonhole_overlap_floor : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matTrace d P + matTrace d Q - Int.ofNat d ≤ matTrace d (matMulRect d P Q) := by
  intro d P Q hP hQ
  rw [pigeonhole_complement_identity d P Q hP hQ]
  exact ile_add_of_nonneg_right_thm (matFrob2_nonneg d d _)

/-- D3. Dimension pigeonhole Frobenius floor: `tr(P) + tr(Q) - d ≤ ||P Q||_F^2`. -/
theorem pigeonhole_frob_floor : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matTrace d P + matTrace d Q - Int.ofNat d ≤ matFrob2 d d (matMulRect d P Q) := by
  intro d P Q hP hQ
  rw [two_proj_frob_pq_eq_trace_pq d P Q hP hQ]
  exact pigeonhole_overlap_floor d P Q hP hQ

/-- D4. Exact orthogonal capacity ceiling: zero forgetting (`P Q = 0`) forces `tr(P) + tr(Q) ≤ d`. -/
theorem pigeonhole_zero_forgetting_capacity_bound : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    matEqOn d d (matMulRect d P Q) matZero →
    matTrace d P + matTrace d Q ≤ Int.ofNat d := by
  intro d P Q hP hQ hzero
  have hfloor := pigeonhole_overlap_floor d P Q hP hQ
  rw [matTrace_congr hzero, matTrace_zero] at hfloor
  have h0 : (0 : Int) ≤ 0 - (matTrace d P + matTrace d Q - Int.ofNat d) := isub_nonneg_of_le_thm hfloor
  rw [izero_sub_thm, ineg_sub_rev_thm] at h0
  exact ile_of_sub_nonneg_thm h0

/-- D5. Zero-forgetting impossibility certificate: whenever `tr(P) + tr(Q) > d`, `P Q = 0` is impossible. -/
theorem pigeonhole_zero_forgetting_impossible : ∀ (d : Nat) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    Int.ofNat d < matTrace d P + matTrace d Q →
    ¬ matEqOn d d (matMulRect d P Q) matZero := by
  intro d P Q hP hQ hover hzero
  exact inot_le_of_lt_thm hover (pigeonhole_zero_forgetting_capacity_bound d P Q hP hQ hzero)

/-- D6. Sharp interference capacity ceiling under any subspace ranks:
    `2 tr(P) + 2 c tr(Q) - ||P + Q||_F^2 ≤ 2 d - tr(P) + (2 c - 3) tr(Q)`. -/
theorem pigeonhole_interference_capacity_ceiling : ∀ (d : Nat) (c : Int) (P Q : Mat),
    IsUnitProj d P → IsUnitProj d Q →
    interferenceObj d c P Q ≤ 2 * Int.ofNat d - matTrace d P + (2 * c - 3) * matTrace d Q := by
  intro d c P Q hP hQ
  rw [two_proj_interference_identity d c P Q hP hQ]
  have hfloor := pigeonhole_overlap_floor d P Q hP hQ
  have h2 : 2 * (matTrace d P + matTrace d Q - Int.ofNat d) ≤ 2 * matTrace d (matMulRect d P Q) :=
    imul_le_mul_left_nonneg_thm izero_le_two_thm hfloor
  apply ile_of_sub_nonneg_thm
  have hdiff : (2 * Int.ofNat d - matTrace d P + (2 * c - 3) * matTrace d Q) -
      (matTrace d P + (2 * c - 1) * matTrace d Q - 2 * matTrace d (matMulRect d P Q)) =
      2 * matTrace d (matMulRect d P Q) - 2 * (matTrace d P + matTrace d Q - Int.ofNat d) := by
    generalize Int.ofNat d = D
    generalize matTrace d P = tP
    generalize matTrace d Q = tQ
    generalize matTrace d (matMulRect d P Q) = tPQ
    have h23 : (2 * c - 3) * tQ = (2 * c - 1) * tQ - 2 * tQ := by
      have hsub : (2 * c - 3 : Int) = (2 * c - 1) - 2 := by
        rw [isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, iadd_assoc_thm]
        rfl
      rw [hsub, isub_mul_thm]
    have h2p : 2 * (tP + tQ - D) = 2 * tP + 2 * tQ - 2 * D := by
      rw [imul_sub_thm, imul_add_thm]
    have h2tP : 2 * tP = tP + tP := by
      rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul]
    rw [h23]
    generalize (2 * c - 1) * tQ = W
    rw [h2p, h2tP,
        isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
        isub_eq_add_neg, isub_eq_add_neg,
        ineg_add_rev_thm, ineg_add_rev_thm, ineg_add_rev_thm, ineg_add_rev_thm,
        ineg_neg, ineg_neg]
    rw [iadd_assoc_thm (2 * D) (-tP) (W + -(2 * tQ)),
        iadd_assoc_thm (2 * D) (-tP + (W + -(2 * tQ))) ((-tP + -W) + 2 * tPQ),
        ← iadd_assoc_thm (-tP + (W + -(2 * tQ))) (-tP + -W) (2 * tPQ),
        iadd_middle_swap (-tP) (W + -(2 * tQ)) (-tP) (-W),
        iadd_comm_thm W (-(2 * tQ)),
        iadd_assoc_thm (-(2 * tQ)) W (-W),
        iadd_neg_self_thm, iadd_zero, ineg_add_rev_thm tP tP,
        iadd_comm_thm (2 * tPQ) (((-tP + -tP) + -(2 * tQ)) + 2 * D),
        iadd_comm_thm ((-tP + -tP) + -(2 * tQ)) (2 * D),
        iadd_assoc_thm (2 * D) ((-tP + -tP) + -(2 * tQ)) (2 * tPQ)]
  rw [hdiff]
  exact isub_nonneg_of_le_thm h2

/-- D7. Cleared-denominator complement-overlap identity for arbitrary scaled projectors `P, Q`. -/
theorem scaled_pigeonhole_overlap_identity : ∀ (d : Nat) (gP gQ : Int) (P Q : Mat),
    IsScaledProj d gP P → IsScaledProj d gQ Q →
    matFrob2 d d (matMulRect d P Q) +
      (gP * gQ) * (gP * gQ * Int.ofNat d - gQ * matTrace d P - gP * matTrace d Q) =
      matFrob2 d d (matMulRect d (compProj gP P) (compProj gQ Q)) := by
  intro d gP gQ P Q hP hQ
  rw [scaled_two_proj_frob_pq_eq_scale_trace d gP gQ (compProj gP P) (compProj gQ Q)
        (compProj_isScaledProj d gP P hP) (compProj_isScaledProj d gQ Q hQ),
      scaled_two_proj_frob_pq_eq_scale_trace d gP gQ P Q hP hQ]
  have hexp : matEqOn d d (matMulRect d (compProj gP P) (compProj gQ Q))
      (matSub (matSub (matSmul (gP * gQ) matId) (matSmul gP Q))
              (matSub (matSmul gQ P) (matMulRect d P Q))) := by
    intro i j hi hj
    unfold compProj
    rw [matMulRect_sub_left, matMulRect_sub_right, matMulRect_sub_right,
        matMulRect_smul_left, matMulRect_smul_right, matMulRect_id_left d matId i j hi,
        matMulRect_smul_left, matMulRect_id_left d Q i j hi,
        matMulRect_smul_right, matMulRect_id_right d P i j hj]
    show (gP * (gQ * matId i j) - gP * Q i j) - (gQ * P i j - matMulRect d P Q i j) =
      ((gP * gQ) * matId i j - gP * Q i j) - (gQ * P i j - matMulRect d P Q i j)
    rw [imul_assoc_thm]
  rw [matTrace_congr hexp, matTrace_sub, matTrace_sub, matTrace_sub,
      matTrace_smul, matTrace_smul, matTrace_smul, matTrace_id, ← imul_add_thm]
  congr 1
  generalize gP * gQ * Int.ofNat d = A
  generalize gP * matTrace d Q = B
  generalize gQ * matTrace d P = C
  generalize matTrace d (matMulRect d P Q) = T
  rw [isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
      isub_eq_add_neg, ineg_add_rev_thm, ineg_neg,
      iadd_comm_thm T ((A + -C) + -B),
      iadd_assoc_thm A (-C) (-B), iadd_comm_thm (-C) (-B), ← iadd_assoc_thm A (-B) (-C),
      iadd_assoc_thm (A + -B) (-C) T]

/-- D8. Cleared-denominator pigeonhole overlap floor:
    `gP^2 gQ^2 (r_A + r_B - d) ≤ ||P Q||_F^2`. -/
theorem scaled_pigeonhole_overlap_floor : ∀ (d : Nat) (gP gQ rA rB : Int) (P Q : Mat),
    IsScaledProj d gP P → IsScaledProj d gQ Q →
    matTrace d P = gP * rA → matTrace d Q = gQ * rB →
    (gP * gP) * (gQ * gQ) * (rA + rB - Int.ofNat d) ≤ matFrob2 d d (matMulRect d P Q) := by
  intro d gP gQ rA rB P Q hP hQ htrP htrQ
  apply ile_of_sub_nonneg_thm
  have hid := scaled_pigeonhole_overlap_identity d gP gQ P Q hP hQ
  have heq : matFrob2 d d (matMulRect d P Q) - (gP * gP) * (gQ * gQ) * (rA + rB - Int.ofNat d) =
      matFrob2 d d (matMulRect d (compProj gP P) (compProj gQ Q)) := by
    rw [← hid, htrP, htrQ]
    have hneg : -((gP * gP) * (gQ * gQ) * (rA + rB - Int.ofNat d)) =
        (gP * gQ) * (gP * gQ * Int.ofNat d - gQ * (gP * rA) - gP * (gQ * rB)) := by
      have hsq : (gP * gP) * (gQ * gQ) = (gP * gQ) * (gP * gQ) := (imul_self_swap gP gQ).symm
      rw [hsq, ← imul_neg_thm, ineg_sub_rev_thm, imul_assoc_thm (gP * gQ) (gP * gQ) (Int.ofNat d - (rA + rB)),
          imul_sub_thm, imul_add_thm]
      congr 1
      rw [isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, ineg_add_rev_thm,
          ← iadd_assoc_thm, imul_assoc_thm gP gQ rA, imul_left_comm gP gQ rA,
          imul_assoc_thm gP gQ rB]
    rw [isub_eq_add_neg, hneg]
  rw [heq]
  exact matFrob2_nonneg d d _

/-- D9. Cleared-denominator zero-forgetting impossibility whenever `r_A + r_B > d` and `gP, gQ > 0`. -/
theorem scaled_pigeonhole_zero_forgetting_impossible : ∀ (d : Nat) (gP gQ rA rB : Int) (P Q : Mat),
    IsScaledProj d gP P → IsScaledProj d gQ Q →
    (0 : Int) < gP → (0 : Int) < gQ →
    matTrace d P = gP * rA → matTrace d Q = gQ * rB →
    Int.ofNat d < rA + rB →
    ¬ matEqOn d d (matMulRect d P Q) matZero := by
  intro d gP gQ rA rB P Q hP hQ hgP hgQ htrP htrQ hover hzero
  have hfloor := scaled_pigeonhole_overlap_floor d gP gQ rA rB P Q hP hQ htrP htrQ
  rw [(matFrob2_eq_zero_iff d d _).mpr hzero] at hfloor
  have hpos : (0 : Int) < (gP * gP) * (gQ * gQ) * (rA + rB - Int.ofNat d) :=
    ipos_mul_pos_thm (ipos_mul_pos_thm (ipos_mul_pos_thm hgP hgP) (ipos_mul_pos_thm hgQ hgQ))
      (isub_pos_of_lt_thm hover)
  exact inot_le_of_lt_thm hpos hfloor

/-- D10. Direct basis-level pigeonhole overlap floor for arbitrary integer bases `U_A ∈ Z^{d×r_A}`, `U_B ∈ Z^{d×r_B}`. -/
theorem gram_basis_pigeonhole_floor : ∀ (d rA rB : Nat) (ΔA ΔB : Int) (UA AA UB AB : Mat),
    IsSymmOn rA AA → matEqOn rA rA (matMulRect rA (gramMat d UA) AA) (matSmul ΔA matId) →
    IsSymmOn rB AB → matEqOn rB rB (matMulRect rB (gramMat d UB) AB) (matSmul ΔB matId) →
    (ΔA * ΔA) * (ΔB * ΔB) * (Int.ofNat rA + Int.ofNat rB - Int.ofNat d) ≤
      matFrob2 d d (matMulRect d (gramProj rA UA AA) (gramProj rB UB AB)) := by
  intro d rA rB ΔA ΔB UA AA UB AB hAA hGA hAB hGB
  have htrA : matTrace d (gramProj rA UA AA) = ΔA * Int.ofNat rA := by
    rw [gramProj_trace_eq_rank_mul_det d rA ΔA UA AA hGA, imul_comm_thm]
  have htrB : matTrace d (gramProj rB UB AB) = ΔB * Int.ofNat rB := by
    rw [gramProj_trace_eq_rank_mul_det d rB ΔB UB AB hGB, imul_comm_thm]
  exact scaled_pigeonhole_overlap_floor d ΔA ΔB (Int.ofNat rA) (Int.ofNat rB)
    (gramProj rA UA AA) (gramProj rB UB AB)
    (gramProj_isScaledProj d rA ΔA UA AA hAA hGA)
    (gramProj_isScaledProj d rB ΔB UB AB hAB hGB) htrA htrB

/-- D11. Three-task sequential orthogonal capacity law:
    pairwise orthogonal unit projectors `P1, P2, P3` satisfy `tr(P1) + tr(P2) + tr(P3) ≤ d`. -/
theorem three_task_orthogonal_capacity_bound : ∀ (d : Nat) (P1 P2 P3 : Mat),
    IsUnitProj d P1 → IsUnitProj d P2 → IsUnitProj d P3 →
    matEqOn d d (matMulRect d P1 P2) matZero →
    matEqOn d d (matMulRect d P1 P3) matZero →
    matEqOn d d (matMulRect d P2 P3) matZero →
    matTrace d P1 + matTrace d P2 + matTrace d P3 ≤ Int.ofNat d := by
  intro d P1 P2 P3 h1 h2 h3 h12 h13 h23
  have h21 : matEqOn d d (matMulRect d P2 P1) matZero := by
    intro i j hi hj
    have htr : matMulRect d P2 P1 i j = matMulRect d P1 P2 j i := by
      have h := (matMulRect_congr h2.1 h1.1 i j hi hj).symm
      rw [h, ← matTrans_mul d P1 P2 i j]
      rfl
    rw [htr, h12 j i hj hi]
    rfl
  have h12proj : IsUnitProj d (matAdd P1 P2) := by
    constructor
    · intro i j hi hj
      have hs1 : P1 j i = P1 i j := h1.1 i j hi hj
      have hs2 : P2 j i = P2 i j := h2.1 i j hi hj
      show P1 j i + P2 j i = P1 i j + P2 i j
      rw [hs1, hs2]
    · intro i j hi hj
      show matMulRect d (matAdd P1 P2) (matAdd P1 P2) i j = 1 * (P1 i j + P2 i j)
      rw [matMulRect_add_left, matMulRect_add_right, matMulRect_add_right]
      show (matMulRect d P1 P1 i j + matMulRect d P1 P2 i j) +
           (matMulRect d P2 P1 i j + matMulRect d P2 P2 i j) = 1 * (P1 i j + P2 i j)
      rw [h1.2 i j hi hj, h12 i j hi hj, h21 i j hi hj, h2.2 i j hi hj]
      show (1 * P1 i j + 0) + (0 + 1 * P2 i j) = 1 * (P1 i j + P2 i j)
      rw [ione_mul, ione_mul, ione_mul, iadd_zero, izero_add_thm]
  have h12_3 : matEqOn d d (matMulRect d (matAdd P1 P2) P3) matZero := by
    intro i j hi hj
    rw [matMulRect_add_left]
    show matMulRect d P1 P3 i j + matMulRect d P2 P3 i j = 0
    rw [h13 i j hi hj, h23 i j hi hj]
    rfl
  have hcap := pigeonhole_zero_forgetting_capacity_bound d (matAdd P1 P2) P3 h12proj h3 h12_3
  rw [matTrace_add] at hcap
  exact hcap

/-! ## Part 6 (Group E): Explicit Closed Forms (`d=2`, `d=3` Rank-1 & Rank-2 Gram Adjugate, Parametric Läuchli) -/

structure Vec2 where
  x : Int
  y : Int

structure Vec3 where
  x : Int
  y : Int
  z : Int

def vec2ToVec (u : Vec2) : Vec
  | 0 => u.x
  | 1 => u.y
  | _ => 0

def vec3ToVec (u : Vec3) : Vec
  | 0 => u.x
  | 1 => u.y
  | 2 => u.z
  | _ => 0

def g2 (u : Vec2) : Int := u.x * u.x + u.y * u.y
def g3 (u : Vec3) : Int := (u.x * u.x + u.y * u.y) + u.z * u.z
def dot3 (u v : Vec3) : Int := (u.x * v.x + u.y * v.y) + u.z * v.z
def cross3 (u v : Vec3) : Vec3 :=
  ⟨u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x⟩
def gram2x2Det (u v : Vec3) : Int := g3 u * g3 v - dot3 u v * dot3 u v

/-- Explicit `d × 1` column matrix for a single vector `u`. -/
def col1 (u : Vec) : Mat := fun i j => if j = 0 then u i else 0

/-- Explicit `3 × 2` column matrix `U = [u, v]`. -/
def cols2 (u v : Vec3) : Mat := fun i j =>
  if j = 0 then vec3ToVec u i else if j = 1 then vec3ToVec v i else 0

/-- Explicit `2 × 2` adjugate `adj(U^T U)` for two 3D columns `u, v`. -/
def adjGram2x2 (u v : Vec3) : Mat := fun i j =>
  if i = 0 then (if j = 0 then g3 v else if j = 1 then -(dot3 u v) else 0)
  else if i = 1 then (if j = 0 then -(dot3 u v) else if j = 1 then g3 u else 0)
  else 0

/-- Explicit `4 × 3` Läuchli ill-conditioned basis matrix at integer scale `s`:
    columns `(s, 1, 0, 0)`, `(s, 0, 1, 0)`, `(s, 0, 0, 1)`. -/
def lauchli4U (s : Int) : Mat := fun i j =>
  if i = 0 then (if j = 0 then s else if j = 1 then s else if j = 2 then s else 0)
  else if i = 1 then (if j = 0 then 1 else 0)
  else if i = 2 then (if j = 1 then 1 else 0)
  else if i = 3 then (if j = 2 then 1 else 0)
  else 0

/-- Explicit `3 × 3` exact integer adjugate `adj(U_4(s)^T U_4(s)) = (3 s^2 + 1) I_3 - s^2 1 1^T`. -/
def lauchli4Adj (s : Int) : Mat := fun i j =>
  if i = j then 2 * (s * s) + 1 else -(s * s)

/-- Exact nullspace normal vector `(1, -s, -s, -s)` of the `4 × 3` Läuchli basis. -/
def lauchli4Normal (s : Int) : Vec
  | 0 => 1
  | 1 => -s
  | 2 => -s
  | 3 => -s
  | _ => 0

private theorem i2_lagrange_priv : ∀ (a b c d : Int),
    (a * a + b * b) * (c * c + d * d) =
      (a * c + b * d) * (a * c + b * d) + (a * d - b * c) * (a * d - b * c) := by
  intro a b c d
  rw [isub_eq_add_neg, iadd_mul_thm, imul_add_thm, imul_add_thm, iadd_mul_thm, iadd_mul_thm,
    imul_add_thm, imul_add_thm, imul_add_thm, imul_add_thm,
    imul_self_swap a c, imul_self_swap b d, imul_self_swap a d,
    ineg_mul_thm (b * c) (-(b * c)), imul_neg_thm (b * c) (b * c), ineg_neg, imul_self_swap b c,
    imul_neg_thm (a * d) (b * c), ineg_mul_thm (b * c) (a * d),
    imul_mul_swap a d b c, imul_comm_thm d b, imul_comm_thm a c,
    imul_mul_swap b d c a, imul_comm_thm d c, imul_comm_thm b a,
    imul_comm_thm c a, imul_comm_thm b d, imul_mul_swap a c d b,
    imul_mul_swap b c a d, imul_comm_thm c a, imul_comm_thm b d, imul_mul_swap a c d b,
    imul_comm_thm (c * d) (a * b)]
  repeat rw [iadd_assoc_thm]
  rw [iadd_left_comm ((a * a) * (d * d)) (-((a * b) * (c * d))) (-((a * b) * (c * d)) + (b * b) * (c * c)),
      iadd_left_comm ((b * b) * (d * d)) (-((a * b) * (c * d))) ((a * a) * (d * d) + (-((a * b) * (c * d)) + (b * b) * (c * c))),
      iadd_add_neg_cancel_head,
      iadd_left_comm ((a * a) * (d * d)) (-((a * b) * (c * d))) ((b * b) * (c * c)),
      iadd_left_comm ((b * b) * (d * d)) (-((a * b) * (c * d))) ((a * a) * (d * d) + (b * b) * (c * c)),
      iadd_add_neg_cancel_head,
      iadd_left_comm ((b * b) * (d * d)) ((a * a) * (d * d)) ((b * b) * (c * c)),
      iadd_comm_thm ((b * b) * (d * d)) ((b * b) * (c * c))]

private theorem i3_diag_duality_priv : ∀ (a b c d e f : Int),
    (((a * a + b * b) + c * c) * ((d * d + e * e) + f * f) -
      ((a * d + b * e) + c * f) * ((a * d + b * e) + c * f)) -
    ((a * ((d * d + e * e) + f * f) + d * -((a * d + b * e) + c * f)) * a +
     (a * -((a * d + b * e) + c * f) + d * ((a * a + b * b) + c * c)) * d) =
    (b * f - c * e) * (b * f - c * e) := by
  intro a b c d e f
  rw [iadd_assoc_thm (a * a) (b * b) (c * c),
      iadd_assoc_thm (d * d) (e * e) (f * f),
      iadd_assoc_thm (a * d) (b * e) (c * f)]
  let S1 := b * b + c * c
  let S2 := e * e + f * f
  let P := b * e + c * f
  let A2 := a * a
  let D2 := d * d
  let AD := a * d
  change (((A2 + S1) * (D2 + S2) - (AD + P) * (AD + P)) -
    ((a * (D2 + S2) + d * -(AD + P)) * a + (a * -(AD + P) + d * (A2 + S1)) * d)) =
    (b * f - c * e) * (b * f - c * e)
  have hmul : (A2 + S1) * (D2 + S2) = (A2 * D2 + A2 * S2) + (S1 * D2 + S1 * S2) := by
    rw [iadd_mul_thm A2 S1 (D2 + S2), imul_add_thm A2 D2 S2, imul_add_thm S1 D2 S2]
  have hsq : (AD + P) * (AD + P) = (AD * AD + (AD * P + AD * P)) + P * P := by
    rw [iadd_mul_thm AD P (AD + P), imul_add_thm AD AD P, imul_add_thm P AD P, imul_comm_thm P AD,
        iadd_assoc_thm (AD * AD) (AD * P) (AD * P + P * P),
        ← iadd_assoc_thm (AD * P) (AD * P) (P * P),
        ← iadd_assoc_thm (AD * AD) (AD * P + AD * P) (P * P)]
  have hterm : (a * (D2 + S2) + d * -(AD + P)) * a + (a * -(AD + P) + d * (A2 + S1)) * d =
      (A2 * S2 + S1 * D2) - (AD * P + AD * P) := by
    have ha1 : a * (D2 + S2) * a = A2 * D2 + A2 * S2 := by
      rw [imul_add_thm, iadd_mul_thm, imul_comm_thm (a * D2) a, ← imul_assoc_thm a a D2,
          imul_comm_thm (a * S2) a, ← imul_assoc_thm a a S2]
    have ha2 : d * -(AD + P) * a = -(A2 * D2) + -(AD * P) := by
      rw [imul_neg_thm, ineg_mul_thm, imul_comm_thm (d * (AD + P)) a, ← imul_assoc_thm a d (AD + P),
          imul_add_thm, imul_self_swap a d, ineg_add_rev_thm]
    have hd1 : a * -(AD + P) * d = -(A2 * D2) + -(AD * P) := by
      rw [imul_neg_thm, ineg_mul_thm, imul_comm_thm (a * (AD + P)) d, ← imul_assoc_thm d a (AD + P),
          imul_comm_thm d a, imul_add_thm, imul_self_swap a d, ineg_add_rev_thm]
    have hd2 : d * (A2 + S1) * d = A2 * D2 + S1 * D2 := by
      rw [imul_add_thm, iadd_mul_thm, imul_comm_thm (d * A2) d, ← imul_assoc_thm d d A2,
          imul_comm_thm D2 A2, imul_comm_thm (d * S1) d, ← imul_assoc_thm d d S1, imul_comm_thm D2 S1]
    rw [iadd_mul_thm, iadd_mul_thm, ha1, ha2, hd1, hd2, isub_eq_add_neg, ineg_add_rev_thm]
    rw [iadd_middle_swap (A2 * D2) (A2 * S2) (-(A2 * D2)) (-(AD * P)),
        iadd_neg_self_thm, izero_add_thm,
        iadd_middle_swap (-(A2 * D2)) (-(AD * P)) (A2 * D2) (S1 * D2),
        ineg_add_self_thm, izero_add_thm,
        iadd_comm_thm (-(AD * P)) (S1 * D2),
        iadd_middle_swap (A2 * S2) (-(AD * P)) (S1 * D2) (-(AD * P))]
  have hAD2 : AD * AD = A2 * D2 := imul_self_swap a d
  rw [hmul, hsq, hAD2, hterm]
  have hcancel :
      (((A2 * D2 + A2 * S2) + (S1 * D2 + S1 * S2)) - ((A2 * D2 + (AD * P + AD * P)) + P * P)) -
      ((A2 * S2 + S1 * D2) - (AD * P + AD * P)) = S1 * S2 - P * P := by
    generalize A2 * D2 = X
    generalize AD * P + AD * P = Z
    have hlhs : (X + A2 * S2) + (S1 * D2 + S1 * S2) = (X + (A2 * S2 + S1 * D2)) + S1 * S2 := by
      rw [iadd_assoc_thm X (A2 * S2) (S1 * D2 + S1 * S2),
          ← iadd_assoc_thm (A2 * S2) (S1 * D2) (S1 * S2),
          ← iadd_assoc_thm X (A2 * S2 + S1 * D2) (S1 * S2)]
    rw [hlhs]
    generalize A2 * S2 + S1 * D2 = Y
    rw [ isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
        ineg_add_rev_thm, ineg_add_rev_thm, ineg_add_rev_thm, ineg_neg]
    rw [iadd_middle_swap (X + Y) (S1 * S2) (-X + -Z) (-(P * P)),
        iadd_middle_swap X Y (-X) (-Z), iadd_neg_self_thm, izero_add_thm,
        iadd_assoc_thm (Y + -Z) (S1 * S2 + -(P * P)) (-Y + Z),
        iadd_comm_thm (S1 * S2 + -(P * P)) (-Y + Z),
        ← iadd_assoc_thm (Y + -Z) (-Y + Z) (S1 * S2 + -(P * P)),
        iadd_middle_swap Y (-Z) (-Y) Z, iadd_neg_self_thm, ineg_add_self_thm,
        iadd_zero, izero_add_thm]
  rw [hcancel]
  show (b * b + c * c) * (e * e + f * f) - (b * e + c * f) * (b * e + c * f) =
    (b * f - c * e) * (b * f - c * e)
  rw [i2_lagrange_priv b c e f, isub_add_cancel_left_thm]

private theorem i3_off_duality_priv : ∀ (a b c d e f : Int),
    0 - ((a * ((d * d + e * e) + f * f) + d * -((a * d + b * e) + c * f)) * b +
         (a * -((a * d + b * e) + c * f) + d * ((a * a + b * b) + c * c)) * e) =
    (b * f - c * e) * (c * d - a * f) := by
  intro a b c d e f
  rw [izero_sub_thm]
  let G11 := (a * a + b * b) + c * c
  let G22 := (d * d + e * e) + f * f
  let G12 := (a * d + b * e) + c * f
  change -((a * G22 + d * -G12) * b + (a * -G12 + d * G11) * e) =
    (b * f - c * e) * (c * d - a * f)
  have h1 : (a * G22 + d * -G12) * b + (a * -G12 + d * G11) * e =
      (a * b) * G22 + (d * e) * G11 - (a * e + b * d) * G12 := by
    rw [iadd_mul_thm, iadd_mul_thm, imul_neg_thm, imul_neg_thm, ineg_mul_thm, ineg_mul_thm,
        imul_comm_thm (a * G22) b, ← imul_assoc_thm b a G22, imul_comm_thm b a,
        imul_comm_thm (d * G12) b, ← imul_assoc_thm b d G12,
        imul_comm_thm (a * G12) e, ← imul_assoc_thm e a G12, imul_comm_thm e a,
        imul_comm_thm (d * G11) e, ← imul_assoc_thm e d G11, imul_comm_thm e d,
        iadd_mul_thm, isub_eq_add_neg, ineg_add_rev_thm,
        iadd_comm_thm (-((a * e) * G12)) ((d * e) * G11),
        iadd_middle_swap ((a * b) * G22) (-((b * d) * G12)) ((d * e) * G11) (-((a * e) * G12)),
        iadd_comm_thm (-((b * d) * G12)) (-((a * e) * G12))]
  rw [h1, ineg_sub_rev_thm]
  have hG22 : (a * b) * G22 = ((a * b) * (d * d) + (a * b) * (e * e)) + (a * b) * (f * f) := by
    show (a * b) * ((d * d + e * e) + f * f) = _
    rw [imul_add_thm, imul_add_thm]
  have hG11 : (d * e) * G11 = ((d * e) * (a * a) + (d * e) * (b * b)) + (d * e) * (c * c) := by
    show (d * e) * ((a * a + b * b) + c * c) = _
    rw [imul_add_thm, imul_add_thm]
  have hG12 : (a * e + b * d) * G12 =
      ((a * e) * (a * d) + (a * e) * (b * e) + (a * e) * (c * f)) +
      ((b * d) * (a * d) + (b * d) * (b * e) + (b * d) * (c * f)) := by
    show (a * e + b * d) * ((a * d + b * e) + c * f) = _
    rw [iadd_mul_thm, imul_add_thm, imul_add_thm, imul_add_thm, imul_add_thm]
  have heq1 : (a * e) * (a * d) = (d * e) * (a * a) := by
    rw [imul_assoc_thm a e (a * d), imul_comm_thm e (a * d), ← imul_assoc_thm a (a * d) e,
        ← imul_assoc_thm a a d, imul_assoc_thm (a * a) d e, imul_comm_thm (a * a) (d * e)]
  have heq2 : (a * e) * (b * e) = (a * b) * (e * e) := by
    rw [imul_assoc_thm a e (b * e), imul_comm_thm e (b * e), imul_assoc_thm b e e,
        ← imul_assoc_thm a b (e * e)]
  have heq3 : (b * d) * (a * d) = (a * b) * (d * d) := by
    rw [imul_assoc_thm b d (a * d), imul_comm_thm d (a * d), imul_assoc_thm a d d,
        ← imul_assoc_thm b a (d * d), imul_comm_thm b a]
  have heq4 : (b * d) * (b * e) = (d * e) * (b * b) := by
    rw [imul_assoc_thm b d (b * e), imul_comm_thm d (b * e), ← imul_assoc_thm b (b * e) d,
        ← imul_assoc_thm b b e, imul_assoc_thm (b * b) e d, imul_comm_thm e d,
        imul_comm_thm (b * b) (d * e)]
  have hLHS : (a * e + b * d) * G12 - ((a * b) * G22 + (d * e) * G11) =
      ((a * e) * (c * f) + (b * d) * (c * f)) - ((a * b) * (f * f) + (d * e) * (c * c)) := by
    rw [hG22, hG11, hG12, heq1, heq2, heq3, heq4]
    generalize (d * e) * (a * a) = X1
    generalize (a * b) * (e * e) = X2
    generalize (a * b) * (d * d) = X3
    generalize (d * e) * (b * b) = X4
    generalize (a * e) * (c * f) = U1
    generalize (b * d) * (c * f) = U2
    generalize (a * b) * (f * f) = V1
    generalize (d * e) * (c * c) = V2
    have hA : ((X1 + X2) + U1) + ((X3 + X4) + U2) = ((X3 + X2) + (X1 + X4)) + (U1 + U2) := by
      rw [iadd_middle_swap (X1 + X2) U1 (X3 + X4) U2,
          iadd_middle_swap X1 X2 X3 X4, iadd_comm_thm X1 X3,
          iadd_middle_swap X3 X1 X2 X4]
    have hB : ((X3 + X2) + V1) + ((X1 + X4) + V2) = ((X3 + X2) + (X1 + X4)) + (V1 + V2) := by
      rw [iadd_middle_swap (X3 + X2) V1 (X1 + X4) V2]
    rw [hA, hB, isub_eq_add_neg, isub_eq_add_neg, ineg_add_rev_thm,
        iadd_middle_swap ((X3 + X2) + (X1 + X4)) (U1 + U2) (-((X3 + X2) + (X1 + X4))) (-(V1 + V2)),
        iadd_neg_self_thm, izero_add_thm]
  rw [hLHS, isub_mul_thm, imul_sub_thm, imul_sub_thm]
  have hm1 : (b * f) * (c * d) = (b * d) * (c * f) := by
    rw [imul_assoc_thm b f (c * d), imul_comm_thm f (c * d), imul_assoc_thm c d f,
        imul_comm_thm c (d * f), ← imul_assoc_thm b (d * f) c, ← imul_assoc_thm b d f,
        imul_assoc_thm (b * d) f c, imul_comm_thm f c]
  have hm2 : (b * f) * (a * f) = (a * b) * (f * f) := by
    rw [imul_assoc_thm b f (a * f), imul_comm_thm f (a * f), imul_assoc_thm a f f,
        ← imul_assoc_thm b a (f * f), imul_comm_thm b a]
  have hm3 : (c * e) * (c * d) = (d * e) * (c * c) := by
    rw [imul_assoc_thm c e (c * d), imul_comm_thm e (c * d), ← imul_assoc_thm c (c * d) e,
        ← imul_assoc_thm c c d, imul_assoc_thm (c * c) d e, imul_comm_thm (c * c) (d * e)]
  have hm4 : (c * e) * (a * f) = (a * e) * (c * f) := by
    rw [imul_assoc_thm c e (a * f), imul_comm_thm e (a * f), ← imul_assoc_thm c (a * f) e,
        imul_comm_thm c (a * f), imul_assoc_thm a f c, imul_comm_thm f c,
        imul_assoc_thm a (c * f) e, imul_comm_thm (c * f) e, ← imul_assoc_thm a e (c * f)]
  rw [hm1, hm2, hm3, hm4,
      isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg,
      ineg_add_rev_thm, ineg_add_rev_thm, ineg_neg,
      iadd_comm_thm ((a * e) * (c * f)) ((b * d) * (c * f)),
      iadd_middle_swap ((b * d) * (c * f)) ((a * e) * (c * f)) (-((a * b) * (f * f))) (-((d * e) * (c * c))),
      iadd_comm_thm ((a * e) * (c * f)) (-((d * e) * (c * c)))]

private theorem i3_rot_sum : ∀ (x y z : Int), (x + y) + z = (y + z) + x := by
  intro x y z
  rw [iadd_assoc_thm, iadd_comm_thm x (y + z)]

private theorem i3_rot2_sum : ∀ (x y z : Int), (x + y) + z = (z + x) + y := by
  intro x y z
  rw [iadd_comm_thm (x + y) z, ← iadd_assoc_thm]

private theorem cols2_adj_symm_priv : ∀ (u v : Vec3), IsSymmOn 2 (adjGram2x2 u v) := by
  intro u v i j hi hj
  cases i with
  | zero =>
    cases j with
    | zero => rfl
    | succ j =>
      cases j with
      | zero => rfl
      | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)
  | succ i =>
    cases i with
    | zero =>
      cases j with
      | zero => rfl
      | succ j =>
        cases j with
        | zero => rfl
        | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)
    | succ i => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hi)

private theorem cols2_gram_adj_priv : ∀ (u v : Vec3),
    matEqOn 2 2 (matMulRect 2 (gramMat 3 (cols2 u v)) (adjGram2x2 u v))
      (matSmul (gram2x2Det u v) matId) := by
  intro ⟨a, b, c⟩ ⟨d, e, f⟩ i j hi hj
  cases i with
  | zero =>
    cases j with
    | zero =>
      show (0 + ((0 + a * a + b * b) + c * c) * ((d * d + e * e) + f * f)) +
           ((0 + a * d + b * e) + c * f) * -((a * d + b * e) + c * f) =
           (((a * a + b * b) + c * c) * ((d * d + e * e) + f * f) -
             ((a * d + b * e) + c * f) * ((a * d + b * e) + c * f)) * 1
      rw [izero_add_thm, izero_add_thm, izero_add_thm, imul_neg_thm, imul_one_thm, ← isub_eq_add_neg]
    | succ j =>
      cases j with
      | zero =>
        show (0 + ((0 + a * a + b * b) + c * c) * -((a * d + b * e) + c * f)) +
             ((0 + a * d + b * e) + c * f) * ((a * a + b * b) + c * c) =
             gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0
        rw [izero_add_thm, izero_add_thm, izero_add_thm, imul_zero_thm, imul_neg_thm,
            imul_comm_thm ((a * d + b * e) + c * f) ((a * a + b * b) + c * c), ineg_add_self_thm]
      | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)
  | succ i =>
    cases i with
    | zero =>
      cases j with
      | zero =>
        show (0 + ((0 + d * a + e * b) + f * c) * ((d * d + e * e) + f * f)) +
             ((0 + d * d + e * e) + f * f) * -((a * d + b * e) + c * f) =
             gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0
        rw [izero_add_thm, izero_add_thm, izero_add_thm, imul_zero_thm,
            imul_comm_thm d a, imul_comm_thm e b, imul_comm_thm f c,
            imul_neg_thm, imul_comm_thm ((d * d + e * e) + f * f) ((a * d + b * e) + c * f),
            iadd_neg_self_thm]
      | succ j =>
        cases j with
        | zero =>
          show (0 + ((0 + d * a + e * b) + f * c) * -((a * d + b * e) + c * f)) +
               ((0 + d * d + e * e) + f * f) * ((a * a + b * b) + c * c) =
               (((a * a + b * b) + c * c) * ((d * d + e * e) + f * f) -
                 ((a * d + b * e) + c * f) * ((a * d + b * e) + c * f)) * 1
          rw [izero_add_thm, izero_add_thm, izero_add_thm,
              imul_comm_thm d a, imul_comm_thm e b, imul_comm_thm f c,
              imul_neg_thm, imul_one_thm,
              imul_comm_thm ((d * d + e * e) + f * f) ((a * a + b * b) + c * c),
              iadd_comm_thm (-(((a * d + b * e) + c * f) * ((a * d + b * e) + c * f))),
              ← isub_eq_add_neg]
        | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)
    | succ i => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hi)

/-- E1. 2D Lagrange identity: `(a^2 + b^2)(c^2 + d^2) = (a c + b d)^2 + (a d - b c)^2`. -/
theorem lagrange2_identity : ∀ (a b c d : Int),
    (a * a + b * b) * (c * c + d * d) =
      (a * c + b * d) * (a * c + b * d) + (a * d - b * c) * (a * d - b * c) :=
  i2_lagrange_priv

/-- E2. Exact `2 × 2` Gram-adjugate equation for any two 3D vectors `u, v ∈ Z^3`: `G adj(G) = (det G) I_2`. -/
theorem rank2_gram_adj_eq_det_id : ∀ (u v : Vec3),
    matEqOn 2 2 (matMulRect 2 (gramMat 3 (cols2 u v)) (adjGram2x2 u v))
      (matSmul (gram2x2Det u v) matId) :=
  cols2_gram_adj_priv

/-- E3. Exact 3D rank-2 adjugate duality: `Δ I_3 - U adj(G) U^T = (u × v)(u × v)^T` identically over `Z^6`. -/
theorem rank2_adjugate_duality : ∀ (u v : Vec3),
    matEqOn 3 3 (gramPerp 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v))
      (outerVec (vec3ToVec (cross3 u v)) (vec3ToVec (cross3 u v))) := by
  intro ⟨a, b, c⟩ ⟨d, e, f⟩ i j hi hj
  cases i with
  | zero =>
    cases j with
    | zero =>
      show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 1 -
           ((0 + (0 + a * g3 ⟨d, e, f⟩ + d * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * a) +
            (0 + a * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + d * g3 ⟨a, b, c⟩) * d) =
           (b * f - c * e) * (b * f - c * e)
      rw [imul_one_thm, izero_add_thm, izero_add_thm, izero_add_thm]
      exact i3_diag_duality_priv a b c d e f
    | succ j =>
      cases j with
      | zero =>
        show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0 -
             ((0 + (0 + a * g3 ⟨d, e, f⟩ + d * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * b) +
              (0 + a * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + d * g3 ⟨a, b, c⟩) * e) =
             (b * f - c * e) * (c * d - a * f)
        rw [imul_zero_thm, izero_add_thm, izero_add_thm, izero_add_thm]
        exact i3_off_duality_priv a b c d e f
      | succ j =>
        cases j with
        | zero =>
          show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0 -
               ((0 + (0 + a * g3 ⟨d, e, f⟩ + d * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * c) +
                (0 + a * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + d * g3 ⟨a, b, c⟩) * f) =
               (b * f - c * e) * (a * e - b * d)
          rw [imul_zero_thm, izero_add_thm, izero_add_thm, izero_add_thm]
          have h := i3_off_duality_priv a c b d f e
          have hG1 : (a * a + b * b) + c * c = (a * a + c * c) + b * b := by
            rw [iadd_assoc_thm, iadd_comm_thm (b * b) (c * c), ← iadd_assoc_thm]
          have hG2 : (d * d + e * e) + f * f = (d * d + f * f) + e * e := by
            rw [iadd_assoc_thm, iadd_comm_thm (e * e) (f * f), ← iadd_assoc_thm]
          have hD : (a * d + b * e) + c * f = (a * d + c * f) + b * e := by
            rw [iadd_assoc_thm, iadd_comm_thm (b * e) (c * f), ← iadd_assoc_thm]
          show 0 - ((a * ((d * d + e * e) + f * f) + d * -((a * d + b * e) + c * f)) * c +
                    (a * -((a * d + b * e) + c * f) + d * ((a * a + b * b) + c * c)) * f) =
               (b * f - c * e) * (a * e - b * d)
          rw [hG1, hG2, hD, h]
          have hs1 : c * e - b * f = -(b * f - c * e) := (ineg_sub_rev_thm (b * f) (c * e)).symm
          have hs2 : b * d - a * e = -(a * e - b * d) := (ineg_sub_rev_thm (a * e) (b * d)).symm
          rw [hs1, hs2, ineg_mul_thm, imul_neg_thm, ineg_neg]
        | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj))
  | succ i =>
    cases i with
    | zero =>
      cases j with
      | zero =>
        show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0 -
             ((0 + (0 + b * g3 ⟨d, e, f⟩ + e * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * a) +
              (0 + b * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + e * g3 ⟨a, b, c⟩) * d) =
             (c * d - a * f) * (b * f - c * e)
        rw [imul_zero_thm, izero_add_thm, izero_add_thm, izero_add_thm]
        have h := i3_off_duality_priv b a c e d f
        have hG1 : (a * a + b * b) + c * c = (b * b + a * a) + c * c := by rw [iadd_comm_thm (a * a) (b * b)]
        have hG2 : (d * d + e * e) + f * f = (e * e + d * d) + f * f := by rw [iadd_comm_thm (d * d) (e * e)]
        have hD : (a * d + b * e) + c * f = (b * e + a * d) + c * f := by rw [iadd_comm_thm (a * d) (b * e)]
        show 0 - ((b * ((d * d + e * e) + f * f) + e * -((a * d + b * e) + c * f)) * a +
                  (b * -((a * d + b * e) + c * f) + e * ((a * a + b * b) + c * c)) * d) =
             (c * d - a * f) * (b * f - c * e)
        rw [hG1, hG2, hD, h]
        have hs1 : a * f - c * d = -(c * d - a * f) := (ineg_sub_rev_thm (c * d) (a * f)).symm
        have hs2 : c * e - b * f = -(b * f - c * e) := (ineg_sub_rev_thm (b * f) (c * e)).symm
        rw [hs1, hs2, ineg_mul_thm, imul_neg_thm, ineg_neg]
      | succ j =>
        cases j with
        | zero =>
          show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 1 -
               ((0 + (0 + b * g3 ⟨d, e, f⟩ + e * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * b) +
                (0 + b * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + e * g3 ⟨a, b, c⟩) * e) =
               (c * d - a * f) * (c * d - a * f)
          rw [imul_one_thm, izero_add_thm, izero_add_thm, izero_add_thm]
          have h := i3_diag_duality_priv b c a e f d
          show (((a * a + b * b) + c * c) * ((d * d + e * e) + f * f) -
                ((a * d + b * e) + c * f) * ((a * d + b * e) + c * f)) -
               ((b * ((d * d + e * e) + f * f) + e * -((a * d + b * e) + c * f)) * b +
                (b * -((a * d + b * e) + c * f) + e * ((a * a + b * b) + c * c)) * e) =
               (c * d - a * f) * (c * d - a * f)
          rw [i3_rot_sum (a * a) (b * b) (c * c), i3_rot_sum (d * d) (e * e) (f * f),
              i3_rot_sum (a * d) (b * e) (c * f)]
          exact h
        | succ j =>
          cases j with
          | zero =>
            show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0 -
                 ((0 + (0 + b * g3 ⟨d, e, f⟩ + e * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * c) +
                  (0 + b * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + e * g3 ⟨a, b, c⟩) * f) =
                 (c * d - a * f) * (a * e - b * d)
            rw [imul_zero_thm, izero_add_thm, izero_add_thm, izero_add_thm]
            have h := i3_off_duality_priv b c a e f d
            show 0 - ((b * ((d * d + e * e) + f * f) + e * -((a * d + b * e) + c * f)) * c +
                      (b * -((a * d + b * e) + c * f) + e * ((a * a + b * b) + c * c)) * f) =
                 (c * d - a * f) * (a * e - b * d)
            rw [i3_rot_sum (a * a) (b * b) (c * c), i3_rot_sum (d * d) (e * e) (f * f),
                i3_rot_sum (a * d) (b * e) (c * f)]
            exact h
          | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj))
    | succ i =>
      cases i with
      | zero =>
        cases j with
        | zero =>
          show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0 -
               ((0 + (0 + c * g3 ⟨d, e, f⟩ + f * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * a) +
                (0 + c * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + f * g3 ⟨a, b, c⟩) * d) =
               (a * e - b * d) * (b * f - c * e)
          rw [imul_zero_thm, izero_add_thm, izero_add_thm, izero_add_thm]
          have h := i3_off_duality_priv c a b f d e
          show 0 - ((c * ((d * d + e * e) + f * f) + f * -((a * d + b * e) + c * f)) * a +
                    (c * -((a * d + b * e) + c * f) + f * ((a * a + b * b) + c * c)) * d) =
               (a * e - b * d) * (b * f - c * e)
          rw [i3_rot2_sum (a * a) (b * b) (c * c), i3_rot2_sum (d * d) (e * e) (f * f),
              i3_rot2_sum (a * d) (b * e) (c * f)]
          exact h
        | succ j =>
          cases j with
          | zero =>
            show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 0 -
                 ((0 + (0 + c * g3 ⟨d, e, f⟩ + f * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * b) +
                  (0 + c * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + f * g3 ⟨a, b, c⟩) * e) =
                 (a * e - b * d) * (c * d - a * f)
            rw [imul_zero_thm, izero_add_thm, izero_add_thm, izero_add_thm]
            have h := i3_off_duality_priv c b a f e d
            have hG1 : (a * a + b * b) + c * c = (c * c + b * b) + a * a := by
              rw [iadd_comm_thm (a * a) (b * b), iadd_assoc_thm, iadd_comm_thm (a * a) (c * c),
                  ← iadd_assoc_thm, iadd_comm_thm (b * b) (c * c)]
            have hG2 : (d * d + e * e) + f * f = (f * f + e * e) + d * d := by
              rw [iadd_comm_thm (d * d) (e * e), iadd_assoc_thm, iadd_comm_thm (d * d) (f * f),
                  ← iadd_assoc_thm, iadd_comm_thm (e * e) (f * f)]
            have hD : (a * d + b * e) + c * f = (c * f + b * e) + a * d := by
              rw [iadd_comm_thm (a * d) (b * e), iadd_assoc_thm, iadd_comm_thm (a * d) (c * f),
                  ← iadd_assoc_thm, iadd_comm_thm (b * e) (c * f)]
            show 0 - ((c * ((d * d + e * e) + f * f) + f * -((a * d + b * e) + c * f)) * b +
                      (c * -((a * d + b * e) + c * f) + f * ((a * a + b * b) + c * c)) * e) =
                 (a * e - b * d) * (c * d - a * f)
            rw [hG1, hG2, hD, h]
            have hs1 : b * d - a * e = -(a * e - b * d) := (ineg_sub_rev_thm (a * e) (b * d)).symm
            have hs2 : a * f - c * d = -(c * d - a * f) := (ineg_sub_rev_thm (c * d) (a * f)).symm
            rw [hs1, hs2, ineg_mul_thm, imul_neg_thm, ineg_neg]
          | succ j =>
            cases j with
            | zero =>
              show gram2x2Det ⟨a, b, c⟩ ⟨d, e, f⟩ * 1 -
                   ((0 + (0 + c * g3 ⟨d, e, f⟩ + f * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩) * c) +
                    (0 + c * -dot3 ⟨a, b, c⟩ ⟨d, e, f⟩ + f * g3 ⟨a, b, c⟩) * f) =
                   (a * e - b * d) * (a * e - b * d)
              rw [imul_one_thm, izero_add_thm, izero_add_thm, izero_add_thm]
              have h := i3_diag_duality_priv c a b f d e
              show (((a * a + b * b) + c * c) * ((d * d + e * e) + f * f) -
                    ((a * d + b * e) + c * f) * ((a * d + b * e) + c * f)) -
                   ((c * ((d * d + e * e) + f * f) + f * -((a * d + b * e) + c * f)) * c +
                    (c * -((a * d + b * e) + c * f) + f * ((a * a + b * b) + c * c)) * f) =
                   (a * e - b * d) * (a * e - b * d)
              rw [i3_rot2_sum (a * a) (b * b) (c * c), i3_rot2_sum (d * d) (e * e) (f * f),
                  i3_rot2_sum (a * d) (b * e) (c * f)]
              exact h
            | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj))
      | succ i => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hi))

/-- E4. 3D Lagrange-Gram determinant identity: `det(U^T U) = ||u × v||^2` for all `u, v ∈ Z^3`. -/
theorem lagrange3_cross_identity : ∀ (u v : Vec3), gram2x2Det u v = g3 (cross3 u v) := by
  intro u v
  have htr1 := gramPerp_trace_eq_codim_mul_det 3 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v)
    (cols2_gram_adj_priv u v)
  have htr2 := matTrace_congr (rank2_adjugate_duality u v)
  rw [htr1] at htr2
  have h32 : (Int.ofNat 3 - Int.ofNat 2) * gram2x2Det u v = gram2x2Det u v := by
    show (1 : Int) * gram2x2Det u v = gram2x2Det u v
    exact ione_mul _
  rw [h32] at htr2
  rw [htr2]
  show ((0 + (cross3 u v).x * (cross3 u v).x) + (cross3 u v).y * (cross3 u v).y) +
       (cross3 u v).z * (cross3 u v).z = g3 (cross3 u v)
  rw [izero_add_thm]
  rfl

/-- E5. Nonnegativity of the `2 × 2` Gram determinant in 3D: `0 ≤ det(U^T U)`. -/
theorem gram2x2Det_nonneg : ∀ (u v : Vec3), (0 : Int) ≤ gram2x2Det u v := by
  intro u v
  rw [lagrange3_cross_identity u v]
  exact inonneg_add_thm (inonneg_add_thm (isquare_nonneg_thm _) (isquare_nonneg_thm _)) (isquare_nonneg_thm _)

/-- E6. Cross product orthogonality to the first basis vector: `(u × v) · u = 0`. -/
theorem cross3_orth_left : ∀ (u v : Vec3), dot3 (cross3 u v) u = 0 := by
  intro ⟨a, b, c⟩ ⟨d, e, f⟩
  show ((b * f - c * e) * a + (c * d - a * f) * b) + (a * e - b * d) * c = 0
  rw [isub_mul_thm, isub_mul_thm, isub_mul_thm,
      isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg]
  have h1 : (b * f) * a = (a * f) * b := by
    rw [imul_comm_thm (b * f) a, ← imul_assoc_thm a b f, imul_comm_thm a b,
        imul_assoc_thm b a f, imul_comm_thm b (a * f)]
  have h2 : (c * e) * a = (a * e) * c := by
    rw [imul_comm_thm (c * e) a, ← imul_assoc_thm a c e, imul_comm_thm a c,
        imul_assoc_thm c a e, imul_comm_thm c (a * e)]
  have h3 : (c * d) * b = (b * d) * c := by
    rw [imul_comm_thm (c * d) b, ← imul_assoc_thm b c d, imul_comm_thm b c,
        imul_assoc_thm c b d, imul_comm_thm c (b * d)]
  rw [h1, h2, h3]
  generalize (a * f) * b = X
  generalize (a * e) * c = Y
  generalize (b * d) * c = Z
  rw [iadd_middle_swap X (-Y) Z (-X), iadd_comm_thm (-Y) (-X),
      iadd_middle_swap X Z (-X) (-Y), iadd_neg_self_thm, izero_add_thm,
      iadd_middle_swap Z (-Y) Y (-Z), iadd_assoc_thm Z Y (-Y + -Z),
      ← iadd_assoc_thm Y (-Y) (-Z), iadd_neg_self_thm, izero_add_thm, iadd_neg_self_thm]

/-- E7. Cross product orthogonality to the second basis vector: `(u × v) · v = 0`. -/
theorem cross3_orth_right : ∀ (u v : Vec3), dot3 (cross3 u v) v = 0 := by
  intro ⟨a, b, c⟩ ⟨d, e, f⟩
  show ((b * f - c * e) * d + (c * d - a * f) * e) + (a * e - b * d) * f = 0
  rw [isub_mul_thm, isub_mul_thm, isub_mul_thm,
      isub_eq_add_neg, isub_eq_add_neg, isub_eq_add_neg]
  have h1 : (b * f) * d = (b * d) * f := by
    rw [imul_assoc_thm b f d, imul_comm_thm f d, ← imul_assoc_thm b d f]
  have h2 : (c * e) * d = (c * d) * e := by
    rw [imul_assoc_thm c e d, imul_comm_thm e d, ← imul_assoc_thm c d e]
  have h3 : (a * f) * e = (a * e) * f := by
    rw [imul_assoc_thm a f e, imul_comm_thm f e, ← imul_assoc_thm a e f]
  rw [h1, h2, h3]
  generalize (b * d) * f = X
  generalize (c * d) * e = Y
  generalize (a * e) * f = Z
  rw [iadd_middle_swap X (-Y) Y (-Z), iadd_assoc_thm X Y (-Y + -Z),
      ← iadd_assoc_thm Y (-Y) (-Z), iadd_neg_self_thm, izero_add_thm,
      iadd_middle_swap X (-Z) Z (-X), iadd_assoc_thm X Z (-Z + -X),
      ← iadd_assoc_thm Z (-Z) (-X), iadd_neg_self_thm, izero_add_thm, iadd_neg_self_thm]

/-- E8. Explicit 3D rank-2 Gram-adjugate projector is a `det G`-scaled orthogonal projector. -/
theorem rank2_3d_isScaledProj : ∀ (u v : Vec3),
    IsScaledProj 3 (gram2x2Det u v) (gramProj 2 (cols2 u v) (adjGram2x2 u v)) :=
  fun u v => gramProj_isScaledProj 3 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v)
    (cols2_adj_symm_priv u v) (cols2_gram_adj_priv u v)

/-- E9. Explicit 3D rank-2 exact zero-forgetting theorem for arbitrary two-column span `α u + β v`. -/
theorem rank2_3d_zero_forgetting : ∀ (u v : Vec3) (α β : Int) (W ΔW : Mat),
    vecEqOn 3
      (matVecMul 3 (matAdd W (matMulRect 3 ΔW (gramPerp 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v))))
        (vecAdd (vecSmul α (vec3ToVec u)) (vecSmul β (vec3ToVec v))))
      (matVecMul 3 W (vecAdd (vecSmul α (vec3ToVec u)) (vecSmul β (vec3ToVec v)))) := by
  intro u v α β W ΔW
  let coeff : Vec := fun j => if j = 0 then α else if j = 1 then β else 0
  have hspan : vecEqOn 3 (matVecMul 2 (cols2 u v) coeff)
      (vecAdd (vecSmul α (vec3ToVec u)) (vecSmul β (vec3ToVec v))) := by
    intro i _
    show (0 + vec3ToVec u i * α) + vec3ToVec v i * β = α * vec3ToVec u i + β * vec3ToVec v i
    rw [izero_add_thm, imul_comm_thm (vec3ToVec u i) α, imul_comm_thm (vec3ToVec v i) β]
  intro i hi
  have hz := gramPerp_zero_forgetting 3 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v) W ΔW coeff
    (cols2_adj_symm_priv u v) (cols2_gram_adj_priv u v) i hi
  rw [matVecMul_congr (matEqOn_refl 3 3 _) hspan i hi,
      matVecMul_congr (matEqOn_refl 3 3 W) hspan i hi] at hz
  exact hz

/-- E10. Explicit 3D rank-2 Pythagorean Frobenius decomposition. -/
theorem rank2_3d_pythagorean_frob : ∀ (u v : Vec3) (ΔW : Mat),
    (gram2x2Det u v * gram2x2Det u v) * matFrob2 3 3 ΔW =
      matFrob2 3 3 (matMulRect 3 ΔW (gramProj 2 (cols2 u v) (adjGram2x2 u v))) +
      matFrob2 3 3 (matMulRect 3 ΔW (gramPerp 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v))) :=
  fun u v ΔW => gramProj_pythagorean_frob 3 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v) ΔW
    (cols2_adj_symm_priv u v) (cols2_gram_adj_priv u v)

/-- E11. Exact trace of the 3D rank-2 Gram-adjugate projector: `tr(U adj(G) U^T) = 2 det G`. -/
theorem rank2_3d_trace_pu : ∀ (u v : Vec3),
    matTrace 3 (gramProj 2 (cols2 u v) (adjGram2x2 u v)) = 2 * gram2x2Det u v :=
  fun u v => gramProj_trace_eq_rank_mul_det 3 2 (gram2x2Det u v) (cols2 u v) (adjGram2x2 u v)
    (cols2_gram_adj_priv u v)

/-- E12. Universal non-singularity of the `3 × 2` Läuchli basis for ALL `s : Int`:
    `det G = 2 s^2 + 1 > 0` (even at `s = 2^27` where `binary64` normal equations collapse). -/
theorem lauchli3_gram_det_pos : ∀ (s : Int),
    gram2x2Det ⟨s, 1, 0⟩ ⟨s, 0, 1⟩ = 2 * (s * s) + 1 ∧
    (0 : Int) < gram2x2Det ⟨s, 1, 0⟩ ⟨s, 0, 1⟩ := by
  intro s
  have heq : gram2x2Det ⟨s, 1, 0⟩ ⟨s, 0, 1⟩ = 2 * (s * s) + 1 := by
    rw [lagrange3_cross_identity]
    show ((1 * 1 - 0 * 0) * (1 * 1 - 0 * 0) + (0 * s - s * 1) * (0 * s - s * 1)) +
         (s * 0 - 1 * s) * (s * 0 - 1 * s) = 2 * (s * s) + 1
    repeat (first | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm] | rw [isub_zero_thm] | rw [izero_sub_thm] | rw [ineg_mul_thm] | rw [imul_neg_thm] | rw [ineg_neg])
    rw [iadd_assoc_thm 1 (s * s) (s * s), iadd_comm_thm 1 (s * s + s * s),
        show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul]
  refine ⟨heq, ?_⟩
  rw [heq]
  exact ipos_add_one_of_nonneg_thm (inonneg_mul_thm izero_le_two_thm (isquare_nonneg_thm s))

/-- E13. Exact zero forgetting on the `3 × 2` Läuchli basis for EVERY integer scale `s : Int`. -/
theorem lauchli3_zero_forgetting_all_scales : ∀ (s α β : Int) (W ΔW : Mat),
    vecEqOn 3
      (matVecMul 3 (matAdd W (matMulRect 3 ΔW (gramPerp 2 (gram2x2Det ⟨s, 1, 0⟩ ⟨s, 0, 1⟩)
        (cols2 ⟨s, 1, 0⟩ ⟨s, 0, 1⟩) (adjGram2x2 ⟨s, 1, 0⟩ ⟨s, 0, 1⟩))))
        (vecAdd (vecSmul α (vec3ToVec ⟨s, 1, 0⟩)) (vecSmul β (vec3ToVec ⟨s, 0, 1⟩))))
      (matVecMul 3 W (vecAdd (vecSmul α (vec3ToVec ⟨s, 1, 0⟩)) (vecSmul β (vec3ToVec ⟨s, 0, 1⟩)))) :=
  fun s α β W ΔW => rank2_3d_zero_forgetting ⟨s, 1, 0⟩ ⟨s, 0, 1⟩ α β W ΔW

private theorem lauchli4_adj_symm_priv : ∀ (s : Int), IsSymmOn 3 (lauchli4Adj s) := by
  intro s i j _ _
  show (if j = i then 2 * (s * s) + 1 else -(s * s)) = (if i = j then 2 * (s * s) + 1 else -(s * s))
  cases decEq i j with
  | isTrue h => rw [ite_pos_thm h, ite_pos_thm h.symm]
  | isFalse h => rw [ite_neg_thm h, ite_neg_thm (fun hji => h hji.symm)]

private theorem lauchli4_diag_calc : ∀ (s : Int),
    ((s * s + 1) * (2 * (s * s) + 1) + (s * s) * -(s * s)) + (s * s) * -(s * s) =
      3 * (s * s) + 1 := by
  intro s
  generalize s * s = x
  rw [iadd_mul_thm, imul_add_thm, imul_add_thm, ione_mul, imul_one_thm, ione_mul,
      imul_neg_thm, imul_left_comm x 2 x,
      show (2 : Int) * (x * x) = x * x + x * x by rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul],
      show (3 : Int) * x = x + (x + x) by rw [show (3 : Int) = 1 + (1 + 1) from rfl, iadd_mul_thm, iadd_mul_thm, ione_mul],
      show (2 : Int) * x = x + x by rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul]]
  rw [iadd_assoc_thm ((x * x + x * x + x) + ((x + x) + 1)) (-(x * x)) (-(x * x)),
      iadd_comm_thm (x * x + x * x + x) ((x + x) + 1),
      iadd_assoc_thm ((x + x) + 1) (x * x + x * x + x) (-(x * x) + -(x * x)),
      iadd_comm_thm (x * x + x * x) x,
      iadd_assoc_thm x (x * x + x * x) (-(x * x) + -(x * x)),
      iadd_middle_swap (x * x) (x * x) (-(x * x)) (-(x * x)),
      iadd_neg_self_thm, iadd_zero, iadd_zero,
      iadd_comm_thm ((x + x) + 1) x, ← iadd_assoc_thm x (x + x) 1]

private theorem lauchli4_off_calc : ∀ (s : Int),
    ((s * s + 1) * -(s * s) + (s * s) * (2 * (s * s) + 1)) + (s * s) * -(s * s) = 0 := by
  intro s
  generalize s * s = x
  rw [imul_neg_thm, imul_neg_thm, iadd_mul_thm, ione_mul, ineg_add_rev_thm,
      imul_add_thm, imul_one_thm, imul_left_comm x 2 x,
      show (2 : Int) * (x * x) = x * x + x * x by rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul]]
  rw [iadd_middle_swap (-(x * x)) (-x) (x * x + x * x) x,
      ineg_add_self_thm, iadd_zero,
      ← iadd_assoc_thm (-(x * x)) (x * x) (x * x), ineg_add_self_thm, izero_add_thm,
      iadd_neg_self_thm]

private theorem lauchli4_off_calc2 : ∀ (s : Int),
    ((s * s) * (2 * (s * s) + 1) + (s * s + 1) * -(s * s)) + (s * s) * -(s * s) = 0 := by
  intro s
  rw [iadd_comm_thm ((s * s) * (2 * (s * s) + 1)) ((s * s + 1) * -(s * s))]
  exact lauchli4_off_calc s

private theorem lauchli4_off_calc3 : ∀ (s : Int),
    ((s * s) * -(s * s) + (s * s) * -(s * s)) + (s * s + 1) * (2 * (s * s) + 1) =
      3 * (s * s) + 1 := by
  intro s
  rw [iadd_comm_thm ((s * s) * -(s * s) + (s * s) * -(s * s)),
      ← iadd_assoc_thm ((s * s + 1) * (2 * (s * s) + 1))]
  exact lauchli4_diag_calc s

private theorem lauchli4_off_calc4 : ∀ (s : Int),
    ((s * s) * -(s * s) + (s * s + 1) * (2 * (s * s) + 1)) + (s * s) * -(s * s) =
      3 * (s * s) + 1 := by
  intro s
  rw [iadd_comm_thm ((s * s) * -(s * s)) ((s * s + 1) * (2 * (s * s) + 1))]
  exact lauchli4_diag_calc s

private theorem lauchli4_off_calc5 : ∀ (s : Int),
    ((s * s) * -(s * s) + (s * s) * (2 * (s * s) + 1)) + (s * s + 1) * -(s * s) = 0 := by
  intro s
  rw [iadd_comm_thm ((s * s) * -(s * s)) ((s * s) * (2 * (s * s) + 1)),
      iadd_comm_thm ((s * s) * (2 * (s * s) + 1) + (s * s) * -(s * s)) ((s * s + 1) * -(s * s)),
      ← iadd_assoc_thm ((s * s + 1) * -(s * s)) ((s * s) * (2 * (s * s) + 1)) ((s * s) * -(s * s))]
  exact lauchli4_off_calc s

/-- E14. Exact `3 × 3` Gram-adjugate identity for the `4 × 3` Läuchli matrix at ALL scales `s : Int`:
    `G_4(s) adj(G_4(s)) = (3 s^2 + 1) I_3` with strictly positive determinant `3 s^2 + 1 > 0`. -/
theorem lauchli4_gram_adj_eq_det_id : ∀ (s : Int),
    matEqOn 3 3 (matMulRect 3 (gramMat 4 (lauchli4U s)) (lauchli4Adj s))
      (matSmul (3 * (s * s) + 1) matId) ∧
    (0 : Int) < 3 * (s * s) + 1 := by
  intro s
  refine ⟨?_, ?_⟩
  · intro i j hi hj
    cases i with
    | zero =>
      cases j with
      | zero =>
        show ((0 + (((0 + s * s) + 1 * 1) + 0 * 0 + 0 * 0) * (2 * (s * s) + 1)) +
              (((0 + s * s) + 1 * 0) + 0 * 1 + 0 * 0) * -(s * s)) +
              (((0 + s * s) + 1 * 0) + 0 * 0 + 0 * 1) * -(s * s) =
              (3 * (s * s) + 1) * 1
        repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
        exact lauchli4_diag_calc s
      | succ j =>
        cases j with
        | zero =>
          show ((0 + (((0 + s * s) + 1 * 1) + 0 * 0 + 0 * 0) * -(s * s)) +
                (((0 + s * s) + 1 * 0) + 0 * 1 + 0 * 0) * (2 * (s * s) + 1)) +
                (((0 + s * s) + 1 * 0) + 0 * 0 + 0 * 1) * -(s * s) =
                (3 * (s * s) + 1) * 0
          repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
          exact lauchli4_off_calc s
        | succ j =>
          cases j with
          | zero =>
            show ((0 + (((0 + s * s) + 1 * 1) + 0 * 0 + 0 * 0) * -(s * s)) +
                  (((0 + s * s) + 1 * 0) + 0 * 1 + 0 * 0) * -(s * s)) +
                  (((0 + s * s) + 1 * 0) + 0 * 0 + 0 * 1) * (2 * (s * s) + 1) =
                  (3 * (s * s) + 1) * 0
            repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
            rw [iadd_assoc_thm, iadd_comm_thm ((s * s) * -(s * s)) ((s * s) * (2 * (s * s) + 1)),
                ← iadd_assoc_thm]
            exact lauchli4_off_calc s
          | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj))
    | succ i =>
      cases i with
      | zero =>
        cases j with
        | zero =>
          show ((0 + (((0 + s * s) + 0 * 1) + 1 * 0 + 0 * 0) * (2 * (s * s) + 1)) +
                (((0 + s * s) + 0 * 0) + 1 * 1 + 0 * 0) * -(s * s)) +
                (((0 + s * s) + 0 * 0) + 1 * 0 + 0 * 1) * -(s * s) =
                (3 * (s * s) + 1) * 0
          repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
          exact lauchli4_off_calc2 s
        | succ j =>
          cases j with
          | zero =>
            show ((0 + (((0 + s * s) + 0 * 1) + 1 * 0 + 0 * 0) * -(s * s)) +
                  (((0 + s * s) + 0 * 0) + 1 * 1 + 0 * 0) * (2 * (s * s) + 1)) +
                  (((0 + s * s) + 0 * 0) + 1 * 0 + 0 * 1) * -(s * s) =
                  (3 * (s * s) + 1) * 1
            repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
            exact lauchli4_off_calc4 s
          | succ j =>
            cases j with
            | zero =>
              show ((0 + (((0 + s * s) + 0 * 1) + 1 * 0 + 0 * 0) * -(s * s)) +
                    (((0 + s * s) + 0 * 0) + 1 * 1 + 0 * 0) * -(s * s)) +
                    (((0 + s * s) + 0 * 0) + 1 * 0 + 0 * 1) * (2 * (s * s) + 1) =
                    (3 * (s * s) + 1) * 0
              repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
              rw [iadd_comm_thm ((s * s) * -(s * s)) ((s * s + 1) * -(s * s)),
                  iadd_assoc_thm, iadd_comm_thm ((s * s) * -(s * s)) ((s * s) * (2 * (s * s) + 1)),
                  ← iadd_assoc_thm]
              exact lauchli4_off_calc s
            | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj))
      | succ i =>
        cases i with
        | zero =>
          cases j with
          | zero =>
            show ((0 + (((0 + s * s) + 0 * 1) + 0 * 0 + 1 * 0) * (2 * (s * s) + 1)) +
                  (((0 + s * s) + 0 * 0) + 0 * 1 + 1 * 0) * -(s * s)) +
                  (((0 + s * s) + 0 * 0) + 0 * 0 + 1 * 1) * -(s * s) =
                  (3 * (s * s) + 1) * 0
            repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
            rw [iadd_comm_thm ((s * s) * (2 * (s * s) + 1)) ((s * s) * -(s * s))]
            exact lauchli4_off_calc5 s
          | succ j =>
            cases j with
            | zero =>
              show ((0 + (((0 + s * s) + 0 * 1) + 0 * 0 + 1 * 0) * -(s * s)) +
                    (((0 + s * s) + 0 * 0) + 0 * 1 + 1 * 0) * (2 * (s * s) + 1)) +
                    (((0 + s * s) + 0 * 0) + 0 * 0 + 1 * 1) * -(s * s) =
                    (3 * (s * s) + 1) * 0
              repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
              exact lauchli4_off_calc5 s
            | succ j =>
              cases j with
              | zero =>
                show ((0 + (((0 + s * s) + 0 * 1) + 0 * 0 + 1 * 0) * -(s * s)) +
                      (((0 + s * s) + 0 * 0) + 0 * 1 + 1 * 0) * -(s * s)) +
                      (((0 + s * s) + 0 * 0) + 0 * 0 + 1 * 1) * (2 * (s * s) + 1) =
                      (3 * (s * s) + 1) * 1
                repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
                exact lauchli4_off_calc3 s
              | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj))
        | succ i => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hi))
  · exact ipos_add_one_of_nonneg_thm (inonneg_mul_thm (Int.NonNeg.mk 3) (isquare_nonneg_thm s))

/-- E15. Exact zero forgetting on the `4 × 3` Läuchli basis for EVERY scale `s : Int` (including `s = 2^27` where `binary64` CGS leaks). -/
theorem lauchli4_zero_forgetting_all_scales : ∀ (s : Int) (W ΔW : Mat) (α : Vec),
    vecEqOn 4
      (matVecMul 4 (matAdd W (matMulRect 4 ΔW (gramPerp 3 (3 * (s * s) + 1) (lauchli4U s) (lauchli4Adj s))))
        (matVecMul 3 (lauchli4U s) α))
      (matVecMul 4 W (matVecMul 3 (lauchli4U s) α)) :=
  fun s W ΔW α => gramPerp_zero_forgetting 4 3 (3 * (s * s) + 1) (lauchli4U s) (lauchli4Adj s) W ΔW α
    (lauchli4_adj_symm_priv s) (lauchli4_gram_adj_eq_det_id s).1

/-- E16. Exact closed-form nullspace projector duality for `4 × 3` Läuchli:
    `P_perp(s) = n_4(s) n_4(s)^T` where `n_4(s) = (1, -s, -s, -s)`. -/
theorem lauchli4_perp_eq_normal_outer : ∀ (s : Int),
    matEqOn 4 4 (gramPerp 3 (3 * (s * s) + 1) (lauchli4U s) (lauchli4Adj s))
      (outerVec (lauchli4Normal s) (lauchli4Normal s)) := by
  intro s
  have hrow0 : ∀ (x : Int), ((0 + x * (2 * (x * x) + 1)) + x * -(x * x)) + x * -(x * x) = x := by
    intro x
    rw [izero_add_thm, imul_add_thm, imul_one_thm, imul_neg_thm,
        imul_left_comm x 2 (x * x),
        show (2 : Int) * (x * (x * x)) = x * (x * x) + x * (x * x) by
          rw [show (2 : Int) = 1 + 1 from rfl, iadd_mul_thm, ione_mul]]
    rw [iadd_assoc_thm (x * (x * x) + x * (x * x) + x) (-(x * (x * x))) (-(x * (x * x))),
        iadd_comm_thm (x * (x * x) + x * (x * x)) x,
        iadd_assoc_thm x (x * (x * x) + x * (x * x)) (-(x * (x * x)) + -(x * (x * x))),
        iadd_middle_swap (x * (x * x)) (x * (x * x)) (-(x * (x * x))) (-(x * (x * x))),
        iadd_neg_self_thm, iadd_zero, iadd_zero]
  have hrow0b : ∀ (x : Int), ((0 + x * -(x * x)) + x * (2 * (x * x) + 1)) + x * -(x * x) = x := by
    intro x
    rw [izero_add_thm, iadd_comm_thm (x * -(x * x)) (x * (2 * (x * x) + 1)),
        ← izero_add_thm (x * (2 * (x * x) + 1))]
    exact hrow0 x
  have hrow0c : ∀ (x : Int), ((0 + x * -(x * x)) + x * -(x * x)) + x * (2 * (x * x) + 1) = x := by
    intro x
    rw [izero_add_thm, iadd_comm_thm (x * -(x * x) + x * -(x * x)) (x * (2 * (x * x) + 1)),
        ← iadd_assoc_thm, ← izero_add_thm (x * (2 * (x * x) + 1))]
    exact hrow0 x
  have hrow0' : ∀ (x : Int), (x * (2 * (x * x) + 1) + x * -(x * x)) + x * -(x * x) = x := by
    intro x; have h := hrow0 x; rw [izero_add_thm] at h; exact h
  have hrow0b' : ∀ (x : Int), (x * -(x * x) + x * (2 * (x * x) + 1)) + x * -(x * x) = x := by
    intro x; have h := hrow0b x; rw [izero_add_thm] at h; exact h
  have hrow0c' : ∀ (x : Int), (x * -(x * x) + x * -(x * x)) + x * (2 * (x * x) + 1) = x := by
    intro x; have h := hrow0c x; rw [izero_add_thm] at h; exact h
  have h3x : 3 * (s * s) + 1 - ((s * s + s * s) + s * s) = 1 := by
    have h3 : 3 * (s * s) = (s * s + s * s) + s * s := by
      rw [show (3 : Int) = (1 + 1) + 1 from rfl, iadd_mul_thm, iadd_mul_thm, ione_mul]
    rw [h3, iadd_comm_thm ((s * s + s * s) + s * s) 1, iadd_sub_cancel_thm]
  have hdiag : (3 * (s * s) + 1) - (2 * (s * s) + 1) = s * s := by
    have h3 : 3 * (s * s) = 2 * (s * s) + s * s := by
      rw [show (3 : Int) = 2 + 1 from rfl, iadd_mul_thm, ione_mul]
    rw [h3, iadd_assoc_thm (2 * (s * s)) (s * s) 1, iadd_comm_thm (s * s) 1,
        ← iadd_assoc_thm (2 * (s * s)) 1 (s * s), isub_add_cancel_left_thm]
  have hns : (-s) * (-s) = s * s := by rw [ineg_mul_thm, imul_neg_thm, ineg_neg]
  intro i j hi hj
  cases i with
  | zero =>
    cases j with
    | zero =>
      show (3 * (s * s) + 1) * 1 -
           (((0 + (((0 + s * (2 * (s * s) + 1)) + s * -(s * s)) + s * -(s * s)) * s) +
             (((0 + s * -(s * s)) + s * (2 * (s * s) + 1)) + s * -(s * s)) * s) +
            (((0 + s * -(s * s)) + s * -(s * s)) + s * (2 * (s * s) + 1)) * s) = 1 * 1
      rw [imul_one_thm, ione_mul, hrow0 s, hrow0b s, hrow0c s, izero_add_thm]
      exact h3x
    | succ j =>
      cases j with
      | zero =>
        show (3 * (s * s) + 1) * 0 -
             (((0 + (((0 + s * (2 * (s * s) + 1)) + s * -(s * s)) + s * -(s * s)) * 1) +
               (((0 + s * -(s * s)) + s * (2 * (s * s) + 1)) + s * -(s * s)) * 0) +
              (((0 + s * -(s * s)) + s * -(s * s)) + s * (2 * (s * s) + 1)) * 0) = 1 * -s
        rw [imul_zero_thm, imul_zero_thm, imul_zero_thm, hrow0 s, ione_mul, imul_one_thm,
            izero_add_thm, iadd_zero, iadd_zero, izero_sub_thm]
      | succ j =>
        cases j with
        | zero =>
          show (3 * (s * s) + 1) * 0 -
               (((0 + (((0 + s * (2 * (s * s) + 1)) + s * -(s * s)) + s * -(s * s)) * 0) +
                 (((0 + s * -(s * s)) + s * (2 * (s * s) + 1)) + s * -(s * s)) * 1) +
                (((0 + s * -(s * s)) + s * -(s * s)) + s * (2 * (s * s) + 1)) * 0) = 1 * -s
          rw [imul_zero_thm, imul_zero_thm, imul_zero_thm, hrow0b s, ione_mul, imul_one_thm,
              izero_add_thm, izero_add_thm, iadd_zero, izero_sub_thm]
        | succ j =>
          cases j with
          | zero =>
            show (3 * (s * s) + 1) * 0 -
                 (((0 + (((0 + s * (2 * (s * s) + 1)) + s * -(s * s)) + s * -(s * s)) * 0) +
                   (((0 + s * -(s * s)) + s * (2 * (s * s) + 1)) + s * -(s * s)) * 0) +
                  (((0 + s * -(s * s)) + s * -(s * s)) + s * (2 * (s * s) + 1)) * 1) = 1 * -s
            rw [imul_zero_thm, imul_zero_thm, imul_zero_thm, hrow0c s, ione_mul, imul_one_thm,
                izero_add_thm, izero_add_thm, izero_add_thm, izero_sub_thm]
          | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)))
  | succ i =>
    cases i with
    | zero =>
      cases j with
      | zero =>
        show (3 * (s * s) + 1) * 0 -
             (((0 + (((0 + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 0 * -(s * s)) * s) +
               (((0 + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) * s) +
              (((0 + 1 * -(s * s)) + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) * s) = -s * 1
        repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
        rw [imul_comm_thm (2 * (s * s) + 1) s, imul_comm_thm (-(s * s)) s,
            hrow0' s, izero_sub_thm]
      | succ j =>
        cases j with
        | zero =>
          show (3 * (s * s) + 1) * 1 -
               (((0 + (((0 + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 0 * -(s * s)) * 1) +
                 (((0 + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) * 0) +
                (((0 + 1 * -(s * s)) + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) * 0) = -s * -s
          repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
          rw [hns]
          exact hdiag
        | succ j =>
          cases j with
          | zero =>
            show (3 * (s * s) + 1) * 0 -
                 (((0 + (((0 + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 0 * -(s * s)) * 0) +
                   (((0 + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) * 1) +
                  (((0 + 1 * -(s * s)) + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) * 0) = -s * -s
            repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
            rw [izero_sub_thm, ineg_neg, hns]
          | succ j =>
            cases j with
            | zero =>
              show (3 * (s * s) + 1) * 0 -
                   (((0 + (((0 + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 0 * -(s * s)) * 0) +
                     (((0 + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) * 0) +
                    (((0 + 1 * -(s * s)) + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) * 1) = -s * -s
              repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
              rw [izero_sub_thm, ineg_neg, hns]
            | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)))
    | succ i =>
      cases i with
      | zero =>
        cases j with
        | zero =>
          show (3 * (s * s) + 1) * 0 -
               (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) + 0 * -(s * s)) * s) +
                 (((0 + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) * s) +
                (((0 + 0 * -(s * s)) + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) * s) = -s * 1
          repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
          rw [imul_comm_thm (2 * (s * s) + 1) s, imul_comm_thm (-(s * s)) s,
              hrow0b' s, izero_sub_thm]
        | succ j =>
          cases j with
          | zero =>
            show (3 * (s * s) + 1) * 0 -
                 (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) + 0 * -(s * s)) * 1) +
                   (((0 + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) * 0) +
                  (((0 + 0 * -(s * s)) + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) * 0) = -s * -s
            repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
            rw [izero_sub_thm, ineg_neg, hns]
          | succ j =>
            cases j with
            | zero =>
              show (3 * (s * s) + 1) * 1 -
                   (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) + 0 * -(s * s)) * 0) +
                     (((0 + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) * 1) +
                    (((0 + 0 * -(s * s)) + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) * 0) = -s * -s
              repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
              rw [hns]
              exact hdiag
            | succ j =>
              cases j with
              | zero =>
                show (3 * (s * s) + 1) * 0 -
                     (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) + 0 * -(s * s)) * 0) +
                       (((0 + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) + 0 * -(s * s)) * 0) +
                      (((0 + 0 * -(s * s)) + 1 * -(s * s)) + 0 * (2 * (s * s) + 1)) * 1) = -s * -s
                repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
                rw [izero_sub_thm, ineg_neg, hns]
              | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)))
      | succ i =>
        cases i with
        | zero =>
          cases j with
          | zero =>
            show (3 * (s * s) + 1) * 0 -
                 (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 1 * -(s * s)) * s) +
                   (((0 + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) * s) +
                  (((0 + 0 * -(s * s)) + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) * s) = -s * 1
            repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
            rw [imul_comm_thm (2 * (s * s) + 1) s, imul_comm_thm (-(s * s)) s,
                hrow0c' s, izero_sub_thm]
          | succ j =>
            cases j with
            | zero =>
              show (3 * (s * s) + 1) * 0 -
                   (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 1 * -(s * s)) * 1) +
                     (((0 + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) * 0) +
                    (((0 + 0 * -(s * s)) + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) * 0) = -s * -s
              repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
              rw [izero_sub_thm, ineg_neg, hns]
            | succ j =>
              cases j with
              | zero =>
                show (3 * (s * s) + 1) * 0 -
                     (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 1 * -(s * s)) * 0) +
                       (((0 + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) * 1) +
                      (((0 + 0 * -(s * s)) + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) * 0) = -s * -s
                repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
                rw [izero_sub_thm, ineg_neg, hns]
              | succ j =>
                cases j with
                | zero =>
                  show (3 * (s * s) + 1) * 1 -
                       (((0 + (((0 + 0 * (2 * (s * s) + 1)) + 0 * -(s * s)) + 1 * -(s * s)) * 0) +
                         (((0 + 0 * -(s * s)) + 0 * (2 * (s * s) + 1)) + 1 * -(s * s)) * 0) +
                        (((0 + 0 * -(s * s)) + 0 * -(s * s)) + 1 * (2 * (s * s) + 1)) * 1) = -s * -s
                  repeat (first | rw [izero_add_thm] | rw [iadd_zero] | rw [izero_mul_thm] | rw [imul_zero_thm] | rw [ione_mul] | rw [imul_one_thm])
                  rw [hns]
                  exact hdiag
                | succ j => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hj)))
        | succ i => cases Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ (Nat.le_of_succ_le_succ hi)))

private theorem col1_gram_adj_priv : ∀ (d : Nat) (u : Vec),
    matEqOn 1 1 (matMulRect 1 (gramMat d (col1 u)) matId) (matSmul (vecNorm2 d u) matId) := by
  intro d u i j hi hj
  cases i with
  | zero =>
    cases j with
    | zero =>
      show 0 + sumN d (fun k => u k * u k) * 1 = vecNorm2 d u * 1
      rw [izero_add_thm]
      rfl
    | succ j => cases Nat.le_of_succ_le_succ hj
  | succ i => cases Nat.le_of_succ_le_succ hi

/-- E17. Arbitrary-dimension rank-1 exact outer-product projector equality: `U I_1 U^T = u u^T`. -/
theorem rank1_gramProj_eq_outer : ∀ (d : Nat) (u : Vec),
    matEqOn d d (gramProj 1 (col1 u) matId) (outerVec u u) := by
  intro d u i j _ _
  show 0 + (0 + u i * 1) * u j = u i * u j
  rw [izero_add_thm, izero_add_thm, imul_one_thm]

/-- E18. Arbitrary-dimension rank-1 exact zero-forgetting theorem for `(W + ΔW (||u||^2 I - u u^T))(α u) = W(α u)`. -/
theorem rank1_zero_forgetting : ∀ (d : Nat) (u : Vec) (α : Int) (W ΔW : Mat),
    vecEqOn d
      (matVecMul d (matAdd W (matMulRect d ΔW (compProj (vecNorm2 d u) (outerVec u u)))) (vecSmul α u))
      (matVecMul d W (vecSmul α u)) := by
  intro d u α W ΔW
  let coeff : Vec := fun j => if j = 0 then α else 0
  have hspan : vecEqOn d (matVecMul 1 (col1 u) coeff) (vecSmul α u) := by
    intro i _
    show 0 + u i * α = α * u i
    rw [izero_add_thm, imul_comm_thm]
  have hperp : matEqOn d d (gramPerp 1 (vecNorm2 d u) (col1 u) matId)
      (compProj (vecNorm2 d u) (outerVec u u)) := by
    intro i j hi hj
    show vecNorm2 d u * matId i j - gramProj 1 (col1 u) matId i j =
      vecNorm2 d u * matId i j - outerVec u u i j
    rw [rank1_gramProj_eq_outer d u i j hi hj]
  have hsym : IsSymmOn 1 matId := by
    intro i j hi hj
    cases i with
    | zero =>
      cases j with
      | zero => rfl
      | succ j => cases Nat.le_of_succ_le_succ hj
    | succ i => cases Nat.le_of_succ_le_succ hi
  intro i hi
  have hz := gramPerp_zero_forgetting d 1 (vecNorm2 d u) (col1 u) matId W ΔW coeff hsym
    (col1_gram_adj_priv d u) i hi
  have hmat : matEqOn d d
      (matAdd W (matMulRect d ΔW (gramPerp 1 (vecNorm2 d u) (col1 u) matId)))
      (matAdd W (matMulRect d ΔW (compProj (vecNorm2 d u) (outerVec u u)))) := by
    intro r c hr hc
    show W r c + matMulRect d ΔW (gramPerp 1 (vecNorm2 d u) (col1 u) matId) r c =
      W r c + matMulRect d ΔW (compProj (vecNorm2 d u) (outerVec u u)) r c
    rw [matMulRect_congr (matEqOn_refl d d ΔW) hperp r c hr hc]
  rw [matVecMul_congr hmat hspan i hi, matVecMul_congr (matEqOn_refl d d W) hspan i hi] at hz
  exact hz

/-- E19. Arbitrary-dimension rank-1 Pythagorean Frobenius decomposition. -/
theorem rank1_pythagorean_frob : ∀ (d : Nat) (u : Vec) (ΔW : Mat),
    (vecNorm2 d u * vecNorm2 d u) * matFrob2 d d ΔW =
      matFrob2 d d (matMulRect d ΔW (outerVec u u)) +
      matFrob2 d d (matMulRect d ΔW (compProj (vecNorm2 d u) (outerVec u u))) := by
  intro d u ΔW
  have hsym : IsSymmOn 1 matId := by
    intro i j hi hj
    cases i with
    | zero =>
      cases j with
      | zero => rfl
      | succ j => cases Nat.le_of_succ_le_succ hj
    | succ i => cases Nat.le_of_succ_le_succ hi
  have hpy := gramProj_pythagorean_frob d 1 (vecNorm2 d u) (col1 u) matId ΔW hsym (col1_gram_adj_priv d u)
  have hp : matEqOn d d (matMulRect d ΔW (gramProj 1 (col1 u) matId)) (matMulRect d ΔW (outerVec u u)) :=
    matMulRect_congr (matEqOn_refl d d ΔW) (rank1_gramProj_eq_outer d u)
  have hpp : matEqOn d d (matMulRect d ΔW (gramPerp 1 (vecNorm2 d u) (col1 u) matId))
      (matMulRect d ΔW (compProj (vecNorm2 d u) (outerVec u u))) := by
    apply matMulRect_congr (matEqOn_refl d d ΔW)
    intro i j hi hj
    show vecNorm2 d u * matId i j - gramProj 1 (col1 u) matId i j =
      vecNorm2 d u * matId i j - outerVec u u i j
    rw [rank1_gramProj_eq_outer d u i j hi hj]
  rw [matFrob2_congr hp, matFrob2_congr hpp] at hpy
  exact hpy

/-- E20. Explicit rank-1 overlap trace identity in arbitrary dimension `d`: `tr((u u^T)(v v^T)) = (u · v)^2`. -/
theorem rank1_overlap_trace_eq_dot_sq : ∀ (d : Nat) (u v : Vec),
    matTrace d (matMulRect d (outerVec u u) (outerVec v v)) = vecDot d u v * vecDot d u v := by
  intro d u v
  show sumN d (fun i => sumN d (fun k => (u i * u k) * (v k * v i))) =
    sumN d (fun i => u i * v i) * sumN d (fun k => u k * v k)
  have h1 : sumN d (fun i => sumN d (fun k => (u i * u k) * (v k * v i))) =
      sumN d (fun i => (u i * v i) * sumN d (fun k => u k * v k)) := by
    apply sumN_congr_thm; intro i _
    rw [← sumN_mul_left_thm]
    apply sumN_congr_thm; intro k _
    rw [imul_assoc_thm (u i) (u k) (v k * v i), ← imul_assoc_thm (u k) (v k) (v i),
        imul_comm_thm (u k * v k) (v i), ← imul_assoc_thm (u i) (v i) (u k * v k)]
  rw [h1, sumN_mul_right_thm]

/-- E21. Explicit rank-1 overlap Frobenius identity in arbitrary dimension `d`:
    `||(u u^T)(v v^T)||_F^2 = ||u||^2 ||v||^2 (u · v)^2`. -/
theorem rank1_overlap_frob2_eq : ∀ (d : Nat) (u v : Vec),
    matFrob2 d d (matMulRect d (outerVec u u) (outerVec v v)) =
      (vecNorm2 d u * vecNorm2 d v) * (vecDot d u v * vecDot d u v) := by
  intro d u v
  have hsym : IsSymmOn 1 matId := by
    intro i j hi hj
    cases i with
    | zero =>
      cases j with
      | zero => rfl
      | succ j => cases Nat.le_of_succ_le_succ hj
    | succ i => cases Nat.le_of_succ_le_succ hi
  have hpU : IsScaledProj d (vecNorm2 d u) (outerVec u u) := by
    have h := gramProj_isScaledProj d 1 (vecNorm2 d u) (col1 u) matId hsym (col1_gram_adj_priv d u)
    have heq := rank1_gramProj_eq_outer d u
    refine ⟨fun i j _ _ => imul_comm_thm (u j) (u i), ?_⟩
    intro i j hi hj
    have h1 := matMulRect_congr heq heq i j hi hj
    rw [← h1, h.2 i j hi hj]
    show vecNorm2 d u * gramProj 1 (col1 u) matId i j = vecNorm2 d u * outerVec u u i j
    rw [heq i j hi hj]
  have hpV : IsScaledProj d (vecNorm2 d v) (outerVec v v) := by
    have h := gramProj_isScaledProj d 1 (vecNorm2 d v) (col1 v) matId hsym (col1_gram_adj_priv d v)
    have heq := rank1_gramProj_eq_outer d v
    refine ⟨fun i j _ _ => imul_comm_thm (v j) (v i), ?_⟩
    intro i j hi hj
    have h1 := matMulRect_congr heq heq i j hi hj
    rw [← h1, h.2 i j hi hj]
    show vecNorm2 d v * gramProj 1 (col1 v) matId i j = vecNorm2 d v * outerVec v v i j
    rw [heq i j hi hj]
  rw [scaled_two_proj_frob_pq_eq_scale_trace d (vecNorm2 d u) (vecNorm2 d v) (outerVec u u) (outerVec v v) hpU hpV,
      rank1_overlap_trace_eq_dot_sq d u v]

/-- E22. Orthogonal rank-1 vectors yield exact zero projector overlap: `u · v = 0 → (u u^T)(v v^T) = 0`. -/
theorem rank1_orth_imp_zero_overlap : ∀ (d : Nat) (u v : Vec),
    vecDot d u v = 0 → matEqOn d d (matMulRect d (outerVec u u) (outerVec v v)) matZero := by
  intro d u v hdot i j _ _
  show sumN d (fun k => (u i * u k) * (v k * v j)) = 0
  have h1 : sumN d (fun k => (u i * u k) * (v k * v j)) =
      (u i * v j) * sumN d (fun k => u k * v k) := by
    rw [← sumN_mul_left_thm]
    apply sumN_congr_thm; intro k _
    rw [imul_assoc_thm (u i) (u k) (v k * v j), ← imul_assoc_thm (u k) (v k) (v j),
        imul_comm_thm (u k * v k) (v j), ← imul_assoc_thm (u i) (v j) (u k * v k)]
  rw [h1, show sumN d (fun k => u k * v k) = vecDot d u v from rfl, hdot, imul_zero_thm]
