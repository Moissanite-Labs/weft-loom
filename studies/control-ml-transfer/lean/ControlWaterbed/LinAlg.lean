import ControlWaterbed.Matrix
/-
Linear systems: every wide system has a nonzero solution, an injective square matrix is onto, and a system
is solvable iff no hidden equation contradicts it.
-/
namespace ControlWaterbed

/-- All indices except `p`. -/
def skip : {m : Nat} → Fin (m + 1) → Fin m → Fin (m + 1)
  | 0, _, j => j.elim0
  | _ + 1, p, j => Fin.cases j.succ (fun q => Fin.cases 0 (fun i => (skip q i).succ) j) p

/-- The vector with entry `v` at `p` and the entries of `d` elsewhere. -/
def insertAt : {m : Nat} → Fin (m + 1) → Rat → Vec m → Vec (m + 1)
  | 0, _, v, _ => fun _ => v
  | _ + 1, p, v, d =>
    Fin.cases (Fin.cases v d) (fun q => Fin.cases (d 0) (insertAt q v fun i => d i.succ)) p

theorem insertAt_self {m : Nat} (p : Fin (m + 1)) (v : Rat) (d : Vec m) : insertAt p v d p = v := by
  induction m with
  | zero => rfl
  | succ m ih =>
    revert p
    refine Fin.cases rfl fun q => ?_
    exact ih q _

theorem insertAt_skip {m : Nat} (p : Fin (m + 1)) (v : Rat) (d : Vec m) (j : Fin m) :
    insertAt p v d (skip p j) = d j := by
  induction m with
  | zero => exact j.elim0
  | succ m ih =>
    revert p
    refine Fin.cases rfl fun q => ?_
    revert j
    refine Fin.cases rfl fun i => ?_
    exact ih q _ i

theorem sum_skip {m : Nat} (p : Fin (m + 1)) (f : Vec (m + 1)) : sum f = f p + sum fun j => f (skip p j) := by
  induction m with
  | zero =>
    have : p = 0 := Fin.ext (by omega)
    rw [this]; rfl
  | succ m ih =>
    revert p
    refine Fin.cases rfl fun q => ?_
    have h := ih q fun j => f j.succ
    have h1 : sum f = f 0 + sum fun j : Fin (m + 1) => f j.succ := rfl
    have h2 : (sum fun j => f (skip q.succ j)) = f 0 + sum fun j => f (skip q j).succ := rfl
    rw [h1, h2, h]; grind

/-- A homogeneous system with more unknowns than equations has a nonzero solution. -/
theorem wide_kernel {n m : Nat} (h : n < m) (M : Mat n m) : ∃ c : Vec m, c ≠ 0 ∧ mv M c = 0 := by
  induction n generalizing m with
  | zero =>
    obtain ⟨m, rfl⟩ := Nat.exists_eq_add_of_lt h
    refine ⟨fun _ => 1, fun e => ?_, funext fun i => i.elim0⟩
    have h1 : (1 : Rat) = 0 := congrFun e ⟨0, by omega⟩
    exact absurd h1 (by decide)
  | succ n ih =>
    by_cases h0 : M 0 = 0
    · obtain ⟨c, hc, h1⟩ := ih (by omega) fun i => M i.succ
      refine ⟨c, hc, funext fun i => ?_⟩
      revert i
      refine Fin.cases ?_ fun i => congrFun h1 i
      simp only [mv, h0, zero_dot, zero_at]
    · obtain ⟨m, rfl⟩ : ∃ k, m = k + 1 := ⟨m - 1, by omega⟩
      obtain ⟨p, hp⟩ : ∃ p, M 0 p ≠ 0 := by
        apply Classical.byContradiction
        intro hn
        exact h0 (funext fun j => Classical.byContradiction fun hj => hn ⟨j, hj⟩)
      -- eliminate the unknown number p
      obtain ⟨d, hd, h1⟩ := ih (m := m) (by omega) fun i j =>
        M i.succ (skip p j) - M i.succ p / M 0 p * M 0 (skip p j)
      have hrow : ∀ i : Fin (n + 1), ∀ v, dot (M i) (insertAt p v d)
          = M i p * v + sum fun j => M i (skip p j) * d j := by
        intro i v
        unfold dot
        rw [sum_skip p, insertAt_self]
        congr 1
        exact sum_congr fun j => by rw [insertAt_skip]
      refine ⟨insertAt p (-(sum fun j => M 0 (skip p j) * d j) / M 0 p) d, fun e => hd ?_, funext fun i => ?_⟩
      · funext j
        have := congrFun e (skip p j)
        rwa [insertAt_skip] at this
      · revert i
        refine Fin.cases ?_ fun i => ?_
        · simp only [mv, hrow, zero_at]
          generalize (sum fun j => M 0 (skip p j) * d j) = s
          grind
        · have h2 := congrFun h1 i
          simp only [mv, dot, zero_at] at h2
          have h3 : ∀ j, (M i.succ (skip p j) - M i.succ p / M 0 p * M 0 (skip p j)) * d j
              = M i.succ (skip p j) * d j - M i.succ p / M 0 p * (M 0 (skip p j) * d j) := fun j => by grind
          rw [sum_congr h3, sum_sub, sum_mul_left] at h2
          simp only [mv, hrow, zero_at]
          generalize (sum fun j => M 0 (skip p j) * d j) = s at *
          generalize (sum fun j => M i.succ (skip p j) * d j) = t at *
          grind

/-- An injective square matrix reaches every vector. -/
theorem onto_of_injective {n : Nat} {M : Mat n n} (h : ∀ x, mv M x = 0 → x = 0) (b : Vec n) :
    ∃ x, mv M x = b := by
  obtain ⟨c, hc, h1⟩ := wide_kernel (Nat.lt_succ_self n) fun i => (Fin.cases (b i) (M i) : Vec (n + 1))
  have h2 : ∀ i, b i * c 0 + dot (M i) (fun j => c j.succ) = 0 := fun i => congrFun h1 i
  by_cases h0 : c 0 = 0
  · exfalso
    apply hc
    have h3 : (fun j : Fin n => c j.succ) = 0 := h _ (funext fun i => by
      have := h2 i
      simp only [mv, zero_at]; rw [h0] at this; grind)
    funext j
    exact Fin.cases h0 (fun j => congrFun h3 j) j
  · refine ⟨(-1 / c 0) ∙ (fun j : Fin n => c j.succ), ?_⟩
    funext i
    have := h2 i
    simp only [mv, dot_scale]
    generalize dot (M i) (fun j => c j.succ) = s at *
    grind

/-- An injective square matrix has an inverse on both sides. -/
theorem inverse_of_injective {n : Nat} {M : Mat n n} (h : ∀ x, mv M x = 0 → x = 0) :
    ∃ N : Mat n n, mm M N = one n ∧ mm N M = one n := by
  have h1 := fun j => onto_of_injective h (fun i => one n i j)
  refine ⟨fun i j => Classical.choose (h1 j) i, ?_, ?_⟩
  · funext i j
    exact congrFun (Classical.choose_spec (h1 j)) i
  · have h2 : mm M (fun i j => Classical.choose (h1 j) i) = one n := by
      funext i j
      exact congrFun (Classical.choose_spec (h1 j)) i
    refine mat_ext fun x => ?_
    have h3 : mv M (mv (mm (fun i j => Classical.choose (h1 j) i) M) x - mv (one n) x) = 0 := by
      rw [mv_sub, mm_mv, ← mm_mv, h2, one_mv, one_mv, sub_self]
    have h4 := h _ h3
    funext i
    have := congrFun h4 i
    simp only [sub_at, zero_at] at this
    grind

/-- Fredholm's alternative: a system is solvable, or a combination of its equations reads `0 = 1`. -/
theorem solvable_or_hidden {m n : Nat} (M : Mat m n) (b : Vec m) :
    (∃ x, mv M x = b) ∨ ∃ y, mv (tr M) y = 0 ∧ dot y b ≠ 0 := by
  induction n generalizing b with
  | zero =>
    by_cases h : b = 0
    · refine .inl ⟨0, ?_⟩; rw [h]; rfl
    · refine .inr ⟨b, funext fun i => i.elim0, ?_⟩
      have := dot_self_pos h; grind
  | succ n ih =>
    let M' : Mat m n := fun i j => M i j.succ
    let c : Vec m := fun i => M i 0
    have split : ∀ x : Vec (n + 1), mv M x = x 0 ∙ c + mv M' fun j => x j.succ := by
      intro x; funext i
      show M i 0 * x 0 + _ = x 0 * M i 0 + _
      rw [Rat.mul_comm]; rfl
    have hid : ∀ y, dot y c = 0 → mv (tr M') y = 0 → mv (tr M) y = 0 := by
      intro y h1 h2; funext j
      refine Fin.cases ?_ (fun j => congrFun h2 j) j
      rw [dot_comm] at h1; exact h1
    rcases ih M' b with ⟨x, hx⟩ | ⟨y1, h1, h1b⟩
    · refine .inl ⟨(Fin.cases 0 x : Vec (n + 1)), ?_⟩
      rw [split]; funext i
      have := congrFun hx i
      show 0 * c i + mv M' x i = b i
      grind
    rcases ih M' c with ⟨x, hx⟩ | ⟨y2, h2, h2c⟩
    · refine .inr ⟨y1, hid y1 ?_ h1, h1b⟩
      rw [← hx, dot_mv, h1, zero_dot]
    rcases ih M' (b - (dot y2 b / dot y2 c) ∙ c) with ⟨x, hx⟩ | ⟨y3, h3, h3b⟩
    · refine .inl ⟨(Fin.cases (dot y2 b / dot y2 c) x : Vec (n + 1)), ?_⟩
      rw [split]; funext i
      have := congrFun hx i
      show dot y2 b / dot y2 c * c i + mv M' x i = b i
      simp only [sub_at, scale_at] at this
      grind
    · refine .inr ⟨y3 - (dot y3 c / dot y2 c) ∙ y2, hid _ ?_ ?_, ?_⟩
      · rw [sub_dot, scale_dot]; grind
      · rw [mv_sub, mv_scale, h2, h3, scale_zero, sub_self]
      · rw [sub_dot, scale_dot]
        rw [dot_sub, dot_scale] at h3b
        grind

/-- A system is solvable iff every hidden equation is satisfied. -/
theorem solvable_iff {m n : Nat} (M : Mat m n) (b : Vec m) :
    (∃ x, mv M x = b) ↔ ∀ y, mv (tr M) y = 0 → dot y b = 0 := by
  constructor
  · rintro ⟨x, rfl⟩ y hy
    rw [dot_mv, hy, zero_dot]
  · intro h
    rcases solvable_or_hidden M b with h1 | ⟨y, h1, h2⟩
    · exact h1
    · exact absurd (h y h1) h2

/-- For a row `c` and a square matrix `A` of size `n`: if `c, c A, ..., c A^(n-1)` all vanish on `x`, so do all
later powers. This is the part of the Cayley-Hamilton theorem that control theory uses. -/
theorem krylov_stops {n : Nat} (A : Mat n n) (c x : Vec n) (h : ∀ k, k < n → dot c (iter A x k) = 0) (k : Nat) :
    dot c (iter A x k) = 0 := by
  -- a nontrivial relation among the first n + 1 powers
  obtain ⟨a, ha, h1⟩ := wide_kernel (Nat.lt_succ_self n) fun i (j : Fin (n + 1)) => iter (tr A) c j.val i
  have rel : ∀ z, sum (fun j : Fin (n + 1) => a j * dot c (iter A z j.val)) = 0 := by
    intro z
    have h2 : dot (mv (fun i (j : Fin (n + 1)) => iter (tr A) c j.val i) a) z = 0 := by rw [h1, zero_dot]
    rw [dot_comm, dot_mv, dot_comm] at h2
    rw [← h2]
    refine sum_congr fun j => ?_
    rw [dot_iter]; rfl
  -- its last nonzero coefficient
  have last : ∃ t : Nat, ∃ ht : t < n + 1, a ⟨t, ht⟩ ≠ 0 ∧ ∀ s (hs : s < n + 1), t < s → a ⟨s, hs⟩ = 0 := by
    apply Classical.byContradiction
    intro hn
    apply ha
    have : ∀ d t (ht : t < n + 1), n + 1 ≤ t + d → a ⟨t, ht⟩ = 0 := by
      intro d
      induction d with
      | zero => intro t ht hd; omega
      | succ d ih =>
        intro t ht hd
        apply Classical.byContradiction
        intro h0
        exact hn ⟨t, ht, h0, fun s hs hts => ih s hs (by omega)⟩
    funext i
    exact this (n + 1) i.val i.isLt (by omega)
  obtain ⟨t, ht, h0, hlast⟩ := last
  -- strong induction on k
  induction k using Nat.strongRecOn with
  | ind k ih =>
    by_cases hk : k < n
    · exact h k hk
    · have h2 := rel (iter A x (k - t))
      have h3 : sum (fun j : Fin (n + 1) => a j * dot c (iter A (iter A x (k - t)) j.val))
          = sum fun j : Fin (n + 1) => (if (⟨t, ht⟩ : Fin (n + 1)) = j then 1 else 0) * (a j * dot c (iter A x k)) := by
        refine sum_congr fun j => ?_
        rw [← iter_add]
        by_cases hj : (⟨t, ht⟩ : Fin (n + 1)) = j
        · subst hj
          have : k - t + t = k := by omega
          simp only [this, ite_eq_left]; grind
        · rw [ite_eq_right hj]
          have hne : t ≠ j.val := fun e => hj (Fin.ext e)
          by_cases hjt : j.val < t
          · rw [ih (k - t + j.val) (by omega)]; grind
          · rw [show a j = 0 from hlast j.val j.isLt (by omega)]; grind
      rw [h3, sum_pick] at h2
      apply Classical.byContradiction
      intro h4
      rcases Rat.mul_eq_zero.1 h2 with h5 | h5
      · exact h0 h5
      · exact h4 h5

end ControlWaterbed
