import Transfer.Source.Basic
/-
Stable matching with incomplete lists: deferred acceptance, best and worst partners, and the invariance of
the matched sets.
-/
namespace MechanismConsensus

/-- `m` proposers and `n` receivers. Each lists the acceptable partners, best first; anybody not on the list
is unacceptable. -/
structure Market (m n : Nat) where
  left : Fin m → List (Fin n)
  right : Fin n → List (Fin m)

/-- Nobody is listed twice. -/
def Market.Proper {m n : Nat} (I : Market m n) : Prop := (∀ p, (I.left p).Nodup) ∧ ∀ r, (I.right r).Nodup

instance {m n : Nat} (I : Market m n) : Decidable I.Proper := by unfold Market.Proper; infer_instance

/-- The same market with the two sides exchanged. -/
def Market.swap {m n : Nat} (I : Market m n) : Market n m := ⟨I.right, I.left⟩

/-- Who is matched to whom, seen from both sides. -/
structure Matching (m n : Nat) where
  left : Fin m → Option (Fin n)
  right : Fin n → Option (Fin m)
  link : ∀ p r, left p = some r ↔ right r = some p

def Matching.swap {m n : Nat} (μ : Matching m n) : Matching n m := ⟨μ.right, μ.left, fun p r => (μ.link r p).symm⟩

/-- Position of a partner on a list, counted from 0. Being unmatched, or matched to somebody who is not on
the list, counts as the position after the last one. Smaller is better. -/
def rank {α : Type} [BEq α] (l : List α) : Option α → Nat
  | none => l.length
  | some x => l.idxOf x

/-- `p` and `r` both prefer each other to what they have. -/
def Market.Blocks {m n : Nat} (I : Market m n) (μ : Matching m n) (p : Fin m) (r : Fin n) : Prop :=
  rank (I.left p) (some r) < rank (I.left p) (μ.left p) ∧
  rank (I.right r) (some p) < rank (I.right r) (μ.right r)

instance {m n : Nat} (I : Market m n) (μ : Matching m n) (p : Fin m) (r : Fin n) :
    Decidable (I.Blocks μ p r) := by unfold Market.Blocks; infer_instance

/-- All partners are acceptable to each other and no pair blocks. -/
structure Market.Stable {m n : Nat} (I : Market m n) (μ : Matching m n) : Prop where
  acceptable : ∀ p r, μ.left p = some r → r ∈ I.left p ∧ p ∈ I.right r
  unblocked : ∀ p r, ¬ I.Blocks μ p r

/-! ### Ranks -/

section
variable {α : Type} [BEq α] [LawfulBEq α]

theorem rank_le (l : List α) (o : Option α) : rank l o ≤ l.length := by
  cases o with
  | none => exact Nat.le_refl _
  | some x => exact List.idxOf_le_length

theorem rank_lt {l : List α} {x : α} : rank l (some x) < l.length ↔ x ∈ l := List.idxOf_lt_length_iff

theorem rank_inj {l : List α} {o o' : Option α} (h : rank l o = rank l o') (hl : rank l o < l.length) :
    o = o' := by
  have hl' : rank l o' < l.length := h ▸ hl
  cases o with
  | none => exact absurd hl (Nat.lt_irrefl _)
  | some x =>
    cases o' with
    | none => exact absurd hl' (Nat.lt_irrefl _)
    | some y => rw [idxOf_inj (rank_lt.1 hl) h]

theorem rank_getElem? {l : List α} (hn : l.Nodup) {k : Nat} (hk : k ≤ l.length) : rank l l[k]? = k := by
  by_cases h : k < l.length
  · rw [List.getElem?_eq_getElem h]; exact hn.idxOf_getElem k h
  · rw [List.getElem?_eq_none (by omega)]; simp only [rank]; omega

end

variable {m n : Nat}

theorem Matching.ext_left {μ μ' : Matching m n} (h : ∀ p, μ.left p = μ'.left p) : μ = μ' := by
  have h' : ∀ r, μ.right r = μ'.right r := fun r => by
    apply Option.ext
    intro p
    rw [← μ.link, ← μ'.link, h]
  cases μ; cases μ'
  simp only [mk.injEq]
  exact ⟨funext h, funext h'⟩

theorem Market.Stable.swap {I : Market m n} {μ : Matching m n} (h : I.Stable μ) : I.swap.Stable μ.swap where
  acceptable r p hr := (h.acceptable p r ((μ.link p r).2 hr)).symm
  unblocked r p hb := h.unblocked p r hb.symm

/-! ### Deferred acceptance -/

namespace Market
variable (I : Market m n)

/-- How many receivers have rejected each proposer so far. -/
abbrev State (m : Nat) := Vector Nat m

/-- The receiver to whom `p` is now proposing: the best one who has not rejected `p`. -/
def target (k : State m) (p : Fin m) : Option (Fin n) := (I.left p)[k[p]]?

/-- The receiver finds `p` unacceptable or has a better proposal. -/
def rejected (k : State m) (p : Fin m) : Bool :=
  match I.target k p with
  | none => false
  | some r => decide (p ∉ I.right r ∨ ∃ q, I.target k q = some r ∧ (I.right r).idxOf q < (I.right r).idxOf p)

/-- One round: all proposers propose, and every receiver keeps only the best acceptable proposal. -/
def round (k : State m) : State m := Vector.ofFn fun p => if I.rejected k p then k[p] + 1 else k[p]

/-- The state after `t` rounds. -/
def run : Nat → State m
  | 0 => Vector.replicate m 0
  | t + 1 => I.round (run t)

variable {I}

theorem round_get (k : State m) (p : Fin m) :
    (I.round k)[p] = if I.rejected k p then k[p] + 1 else k[p] := by simp [round]

theorem rejected_iff {k : State m} {p : Fin m} : I.rejected k p = true ↔
    ∃ r, I.target k p = some r ∧
      (p ∉ I.right r ∨ ∃ q, I.target k q = some r ∧ (I.right r).idxOf q < (I.right r).idxOf p) := by
  unfold rejected
  cases h : I.target k p with
  | none => simp
  | some r => simp

theorem run_le (t : Nat) (p : Fin m) : (I.run t)[p] ≤ (I.left p).length := by
  induction t with
  | zero => simp [run]
  | succ t ih =>
    simp only [run]
    rw [round_get]
    split
    · next h =>
      obtain ⟨r, hr, _⟩ := rejected_iff.1 h
      have : (I.run t)[p] < (I.left p).length := by
        apply Classical.byContradiction
        intro hn
        simp only [target] at hr
        rw [List.getElem?_eq_none (by omega)] at hr
        simp at hr
      omega
    · exact ih

theorem length_left (h : I.Proper) (p : Fin m) : (I.left p).length ≤ n := by
  have := (h.1 p).length_le_of_subset (l₂ := List.finRange n) fun x _ => List.mem_finRange x
  simpa using this

theorem round_ne {k : State m} (h : I.round k ≠ k) :
    total (fun p : Fin m => k[p]) + 1 ≤ total fun p : Fin m => (I.round k)[p] := by
  have hle : ∀ p : Fin m, k[p] ≤ (I.round k)[p] := fun p => by rw [round_get]; split <;> omega
  obtain ⟨p, hp⟩ : ∃ p : Fin m, (I.round k)[p] ≠ k[p] := by
    apply Classical.byContradiction
    intro hn
    exact h (Vector.ext fun i hi => Classical.byContradiction fun hc => hn ⟨⟨i, hi⟩, hc⟩)
  have := hle p
  exact total_lt hle (i := p) (by omega)

theorem run_progress (t : Nat) :
    I.run (t + 1) = I.run t ∨ t + 1 ≤ total fun p : Fin m => (I.run (t + 1))[p] := by
  induction t with
  | zero =>
    by_cases h : I.run 1 = I.run 0
    · exact Or.inl h
    · have := round_ne (I := I) (k := I.run 0) h
      exact Or.inr (by simp only [run] at this ⊢; omega)
  | succ t ih =>
    by_cases h : I.run (t + 2) = I.run (t + 1)
    · exact Or.inl h
    · right
      have h1 := round_ne (I := I) (k := I.run (t + 1)) h
      rcases ih with ih | ih
      · refine absurd ?_ h
        show I.round (I.run (t + 1)) = I.run (t + 1)
        rw [ih]; exact ih
      · simp only [run] at h1 ih ⊢; omega

/-- The list lengths bound the number of rounds. -/
theorem run_fixed_total {t : Nat} (ht : total (fun p => (I.left p).length) ≤ t) :
    I.round (I.run t) = I.run t := by
  rcases run_progress (I := I) t with h | h
  · exact h
  · have := total_le fun p => run_le (I := I) (t + 1) p
    omega

/-- **Termination**: after at most `m * n` rounds nothing changes any more. -/
theorem run_fixed (h : I.Proper) {t : Nat} (ht : m * n ≤ t) : I.round (I.run t) = I.run t := by
  refine run_fixed_total (Nat.le_trans ?_ ht)
  rw [← total_const]
  exact total_le fun p => length_left h p

theorem run_eq_of_fixed {t : Nat} (h : I.round (I.run t) = I.run t) {s : Nat} (hs : t ≤ s) :
    I.run s = I.run t := by
  obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le hs
  clear hs
  induction d with
  | zero => rfl
  | succ d ih => show I.round (I.run (t + d)) = _; rw [ih, h]

theorem not_rejected (h : I.round (I.run (m * n)) = I.run (m * n)) (p : Fin m) :
    I.rejected (I.run (m * n)) p = false := by
  have := round_get (I := I) (I.run (m * n)) p
  rw [h] at this
  cases hr : I.rejected (I.run (m * n)) p
  · rfl
  · rw [hr] at this; simp at this

theorem target_unique (h : I.Proper) {p q : Fin m} {r : Fin n} (hp : I.target (I.run (m * n)) p = some r)
    (hq : I.target (I.run (m * n)) q = some r) : p = q := by
  have hf := run_fixed h (Nat.le_refl (m * n))
  have np := not_rejected hf p
  have nq := not_rejected hf q
  have hp' : p ∈ I.right r := Classical.byContradiction fun hn => by
    rw [rejected_iff.2 ⟨r, hp, Or.inl hn⟩] at np; simp at np
  have h1 : ¬ (I.right r).idxOf q < (I.right r).idxOf p := fun hlt => by
    rw [rejected_iff.2 ⟨r, hp, Or.inr ⟨q, hq, hlt⟩⟩] at np; simp at np
  have h2 : ¬ (I.right r).idxOf p < (I.right r).idxOf q := fun hlt => by
    rw [rejected_iff.2 ⟨r, hq, Or.inr ⟨p, hp, hlt⟩⟩] at nq; simp at nq
  have h3 : rank (I.right r) (some p) = rank (I.right r) (some q) := by simp only [rank]; omega
  simpa using rank_inj h3 (rank_lt.2 hp')

/-- **Deferred acceptance**: run `m * n` rounds; each proposer is matched to the receiver who has not
rejected them. -/
def accept (I : Market m n) (h : I.Proper) : Matching m n where
  left p := I.target (I.run (m * n)) p
  right r := (List.finRange m).find? fun p => decide (I.target (I.run (m * n)) p = some r)
  link p r := by
    constructor
    · intro hp
      cases hf : (List.finRange m).find? fun p => decide (I.target (I.run (m * n)) p = some r) with
      | none =>
        have := List.find?_eq_none.1 hf p (List.mem_finRange p)
        simp [hp] at this
      | some q =>
        have := List.find?_some hf
        rw [target_unique h hp (of_decide_eq_true this)]
    · intro hr
      exact of_decide_eq_true (List.find?_some (p := fun p => decide (I.target (I.run (m * n)) p = some r)) hr)

/-! ### What the rounds preserve -/

/-- No stable matching gives anybody a receiver who has rejected them. -/
theorem run_optimal (h : I.Proper) {μ : Matching m n} (hs : I.Stable μ) (t : Nat) (p : Fin m) :
    (I.run t)[p] ≤ rank (I.left p) (μ.left p) := by
  induction t generalizing p with
  | zero => simp [run]
  | succ t ih =>
    simp only [run]
    rw [round_get]
    split
    · next hrej =>
      obtain ⟨r, hr, hrej⟩ := rejected_iff.1 hrej
      have rank_eq : ∀ {q}, I.target (I.run t) q = some r → rank (I.left q) (some r) = (I.run t)[q] := by
        intro q hq
        rw [← hq]; exact rank_getElem? (h.1 q) (run_le t q)
      have hlt : ∀ {q}, I.target (I.run t) q = some r → (I.run t)[q] < (I.left q).length := by
        intro q hq
        rw [← rank_eq hq]
        exact rank_lt.2 (List.mem_of_getElem? hq)
      have hp := ih p
      apply Classical.byContradiction
      intro hn
      have he : μ.left p = some r := by
        refine (rank_inj (l := I.left p) ?_ ?_).symm
        · rw [rank_eq hr]; omega
        · rw [rank_eq hr]; exact hlt hr
      rcases hrej with hrej | ⟨q, hq, hqp⟩
      · exact hrej (hs.acceptable p r he).2
      · have hqr : μ.left q ≠ some r := fun e => by
          have h1 := (μ.link q r).1 e
          rw [(μ.link p r).1 he] at h1
          simp only [Option.some.injEq] at h1
          rw [h1] at hqp; exact Nat.lt_irrefl _ hqp
        refine hs.unblocked q r ⟨?_, ?_⟩
        · refine Nat.lt_of_le_of_ne (by rw [rank_eq hq]; exact ih q) fun e => hqr ?_
          exact (rank_inj e (by rw [rank_eq hq]; exact hlt hq)).symm
        · rw [(μ.link p r).1 he]; exact hqp
    · exact ih p

/-- Among the acceptable proposers of `r` in one round, one is not rejected and is at least as good as `p`. -/
theorem best_kept {k : State m} {r : Fin n} : ∀ (d : Nat) (p : Fin m), (I.right r).idxOf p ≤ d →
    I.target k p = some r → p ∈ I.right r →
    ∃ q, I.target k q = some r ∧ I.rejected k q = false ∧ (I.right r).idxOf q ≤ (I.right r).idxOf p := by
  intro d
  induction d with
  | zero =>
    intro p hd hp hm
    refine ⟨p, hp, ?_, Nat.le_refl _⟩
    cases hr : I.rejected k p with
    | false => rfl
    | true =>
      obtain ⟨r', hr', h⟩ := rejected_iff.1 hr
      rw [hp] at hr'
      obtain rfl := Option.some.inj hr'
      rcases h with h | ⟨q, _, hq⟩
      · exact absurd hm h
      · omega
  | succ d ih =>
    intro p hd hp hm
    cases hr : I.rejected k p with
    | false => exact ⟨p, hp, hr, Nat.le_refl _⟩
    | true =>
      obtain ⟨r', hr', h⟩ := rejected_iff.1 hr
      rw [hp] at hr'
      obtain rfl := Option.some.inj hr'
      rcases h with h | ⟨q, hq, hqp⟩
      · exact absurd hm h
      · have hql : (I.right r).idxOf q < (I.right r).length :=
          Nat.lt_of_lt_of_le hqp List.idxOf_le_length
        obtain ⟨s, h1, h2, h3⟩ := ih q (by omega) hq (List.idxOf_lt_length_iff.1 hql)
        exact ⟨s, h1, h2, by omega⟩

/-- A receiver who has rejected an acceptable proposer holds a better one. -/
theorem run_held (h : I.Proper) (t : Nat) {p : Fin m} {r : Fin n} (hm : p ∈ I.right r)
    (hlt : (I.left p).idxOf r < (I.run t)[p]) :
    ∃ q, I.target (I.run t) q = some r ∧ (I.right r).idxOf q < (I.right r).idxOf p := by
  induction t with
  | zero => simp [run] at hlt
  | succ t ih =>
    have better : ∃ q, I.target (I.run t) q = some r ∧ (I.right r).idxOf q < (I.right r).idxOf p := by
      simp only [run] at hlt
      rw [round_get] at hlt
      split at hlt
      · next hrej =>
        by_cases hlt' : (I.left p).idxOf r < (I.run t)[p]
        · exact ih hlt'
        · obtain ⟨r', hr', hrej⟩ := rejected_iff.1 hrej
          have h1 := rank_getElem? (h.1 p) (run_le (I := I) t p)
          rw [show (I.left p)[(I.run t)[p]]? = some r' from hr'] at h1
          have h2 : rank (I.left p) (some r') < (I.left p).length := rank_lt.2 (List.mem_of_getElem? hr')
          have : some r' = some r := rank_inj (l := I.left p) (by simp only [rank] at h1 ⊢; omega) h2
          obtain rfl := Option.some.inj this
          exact hrej.resolve_left fun hn => hn hm
      · exact ih hlt
    obtain ⟨q, hq, hqp⟩ := better
    have hql : (I.right r).idxOf q < (I.right r).length := Nat.lt_of_lt_of_le hqp List.idxOf_le_length
    obtain ⟨s, h1, h2, h3⟩ := best_kept _ q (Nat.le_refl _) hq (List.idxOf_lt_length_iff.1 hql)
    refine ⟨s, ?_, by omega⟩
    simp only [run, target] at h1 ⊢
    rw [round_get, h2]
    exact h1

/-! ### Stability and extremality -/

variable (I) in
theorem accept_rank (h : I.Proper) (p : Fin m) :
    rank (I.left p) ((I.accept h).left p) = (I.run (m * n))[p] :=
  rank_getElem? (h.1 p) (run_le _ p)

/-- **Deferred acceptance is stable**: it has no blocking pair and only acceptable partners. -/
theorem accept_stable (h : I.Proper) : I.Stable (I.accept h) where
  acceptable p r hp := by
    refine ⟨List.mem_of_getElem? hp, Classical.byContradiction fun hn => ?_⟩
    have := not_rejected (run_fixed h (Nat.le_refl (m * n))) p
    rw [rejected_iff.2 ⟨r, hp, Or.inl hn⟩] at this; simp at this
  unblocked p r hb := by
    obtain ⟨h1, h2⟩ := hb
    rw [accept_rank] at h1
    have hm : p ∈ I.right r := rank_lt.1 (Nat.lt_of_lt_of_le h2 (rank_le _ _))
    obtain ⟨q, hq, hqp⟩ := run_held h (m * n) hm h1
    rw [((I.accept h).link q r).1 hq] at h2
    simp only [rank] at h2
    omega

/-- Every market has a stable matching. -/
theorem exists_stable (h : I.Proper) : ∃ μ, I.Stable μ := ⟨_, accept_stable h⟩

/-- **Best for proposers**: no stable matching gives any proposer a better partner. -/
theorem accept_best (h : I.Proper) {μ : Matching m n} (hs : I.Stable μ) (p : Fin m) :
    rank (I.left p) ((I.accept h).left p) ≤ rank (I.left p) (μ.left p) := by
  rw [accept_rank]; exact run_optimal h hs _ p

theorem Stable.rank_lt_left {μ : Matching m n} (hs : I.Stable μ) {p : Fin m} {r : Fin n}
    (hp : μ.left p = some r) : rank (I.left p) (some r) < (I.left p).length :=
  rank_lt.2 (hs.acceptable p r hp).1

theorem Stable.rank_lt_right {μ : Matching m n} (hs : I.Stable μ) {p : Fin m} {r : Fin n}
    (hp : μ.left p = some r) : rank (I.right r) (some p) < (I.right r).length :=
  rank_lt.2 (hs.acceptable p r hp).2

/-- In stable matchings, partners of equal rank are equal. -/
theorem Stable.eq_of_rank {μ μ' : Matching m n} (hs : I.Stable μ) (hs' : I.Stable μ') {p : Fin m}
    (h : rank (I.left p) (μ.left p) = rank (I.left p) (μ'.left p)) : μ.left p = μ'.left p := by
  by_cases hl : rank (I.left p) (μ.left p) < (I.left p).length
  · exact rank_inj h hl
  · have none : ∀ {ν : Matching m n}, I.Stable ν → ¬ rank (I.left p) (ν.left p) < (I.left p).length →
        ν.left p = none := by
      intro ν hν hn
      cases hp : ν.left p with
      | none => rfl
      | some r => rw [hp] at hn; exact absurd (hν.rank_lt_left hp) hn
    rw [none hs hl, none hs' (h ▸ hl)]

/-- A proposer with a different partner in another stable matching is strictly worse off there. -/
theorem accept_strictly_best (h : I.Proper) {μ : Matching m n} (hs : I.Stable μ) {p : Fin m}
    (hne : μ.left p ≠ (I.accept h).left p) :
    rank (I.left p) ((I.accept h).left p) < rank (I.left p) (μ.left p) :=
  Nat.lt_of_le_of_ne (accept_best h hs p) fun e => hne ((accept_stable h).eq_of_rank hs e).symm

/-- **Worst for receivers**: no stable matching gives any receiver a worse partner. -/
theorem accept_worst (h : I.Proper) {μ : Matching m n} (hs : I.Stable μ) (r : Fin n) :
    rank (I.right r) (μ.right r) ≤ rank (I.right r) ((I.accept h).right r) := by
  apply Classical.byContradiction
  intro hn
  cases hr : (I.accept h).right r with
  | none => rw [hr] at hn; exact hn (rank_le _ _)
  | some p =>
    have hp := ((I.accept h).link p r).2 hr
    rw [hr] at hn
    refine hs.unblocked p r ⟨?_, by omega⟩
    rw [← hp]
    refine accept_strictly_best h hs fun e => ?_
    rw [hp] at e
    rw [(μ.link p r).1 e] at hn
    exact hn (Nat.le_refl _)

theorem accept_strictly_worst (h : I.Proper) {μ : Matching m n} (hs : I.Stable μ) {r : Fin n}
    (hne : μ.right r ≠ (I.accept h).right r) :
    rank (I.right r) (μ.right r) < rank (I.right r) ((I.accept h).right r) :=
  Nat.lt_of_le_of_ne (accept_worst h hs r) fun e => hne (Stable.eq_of_rank hs.swap (accept_stable h).swap e)

/-! ### Who is matched -/

/-- A matching pairs the receivers in `B` who are matched with as many proposers. -/
theorem matched_count (μ : Matching m n) (B : Fin n → Bool) :
    count (fun p => (μ.left p).any B) = count fun r => B r && (μ.right r).isSome := by
  let f : Fin m → Option (Fin n) := fun p => (μ.left p).filter B
  have h1 : ((List.finRange m).filterMap f).Nodup := by
    refine List.Pairwise.filterMap f ?_ (List.nodup_finRange m)
    intro p q hpq r hr s hs e
    subst e
    simp only [f, Option.filter_eq_some_iff] at hr hs
    have h1 := (μ.link _ _).1 hr.1
    rw [(μ.link _ _).1 hs.1] at h1
    exact hpq (by simpa using h1.symm)
  have h2 : ((List.finRange n).filter fun r => B r && (μ.right r).isSome).Nodup :=
    (List.nodup_finRange n).filter _
  have h3 : ((List.finRange m).filterMap f).Perm
      ((List.finRange n).filter fun r => B r && (μ.right r).isSome) := by
    refine (List.perm_ext_iff_of_nodup h1 h2).2 fun r => ?_
    simp only [f, List.mem_filterMap, List.mem_finRange, true_and, List.mem_filter, Bool.and_eq_true,
      Option.filter_eq_some_iff, Option.isSome_iff_exists]
    constructor
    · rintro ⟨p, hp, hb⟩; exact ⟨hb, p, (μ.link _ _).1 hp⟩
    · rintro ⟨hb, p, hp⟩; exact ⟨p, (μ.link _ _).2 hp, hb⟩
  have h4 := h3.length_eq
  rw [List.length_filterMap_eq_countP, ← List.countP_eq_length_filter] at h4
  rw [show (count fun r => B r && (μ.right r).isSome) = _ from h4.symm]
  refine count_congr fun p => ?_
  simp only [f]
  cases hp : μ.left p with
  | none => rfl
  | some r => cases hb : B r <;> simp [Option.filter, hb]

theorem matched_total (μ : Matching m n) :
    count (fun p => (μ.left p).isSome) = count fun r => (μ.right r).isSome := by
  have := matched_count μ fun _ => true
  simp only [Bool.true_and] at this
  rw [← this]
  exact count_congr fun p => by cases μ.left p <;> rfl

theorem Stable.isSome_left {μ : Matching m n} (hs : I.Stable μ) (p : Fin m) :
    (μ.left p).isSome = true ↔ rank (I.left p) (μ.left p) < (I.left p).length := by
  cases hp : μ.left p with
  | none => simp [rank]
  | some r => simp [hs.rank_lt_left hp]

/-- **Lone wolf theorem** (one-to-one rural hospitals theorem): exactly the same proposers and exactly the
same receivers are matched in all stable matchings. -/
theorem matched_invariant (h : I.Proper) {μ μ' : Matching m n} (hs : I.Stable μ) (hs' : I.Stable μ') :
    (∀ p, (μ.left p).isSome = (μ'.left p).isSome) ∧ ∀ r, (μ.right r).isSome = (μ'.right r).isSome := by
  have key : ∀ {μ : Matching m n}, I.Stable μ →
      (∀ p, (μ.left p).isSome = ((I.accept h).left p).isSome) ∧
      ∀ r, (μ.right r).isSome = ((I.accept h).right r).isSome := by
    intro μ hs
    have h0 := accept_stable h
    have h1 : ∀ p, (μ.left p).isSome = true → ((I.accept h).left p).isSome = true := fun p hp =>
      (h0.isSome_left p).2 (Nat.lt_of_le_of_lt (accept_best h hs p) ((hs.isSome_left p).1 hp))
    have h2 : ∀ r, ((I.accept h).right r).isSome = true → (μ.right r).isSome = true := fun r hr =>
      (hs.swap.isSome_left r).2
        (Nat.lt_of_le_of_lt (accept_worst h hs r) ((h0.swap.isSome_left r).1 hr))
    have c1 := count_mono h1
    have c2 := count_mono h2
    have e1 := matched_total μ
    have e2 := matched_total (I.accept h)
    exact ⟨fun p => Bool.eq_iff_iff.2 ⟨h1 p, count_eq_imp h1 (by omega) p⟩,
      fun r => Bool.eq_iff_iff.2 ⟨count_eq_imp h2 (by omega) r, h2 r⟩⟩
  exact ⟨fun p => ((key hs).1 p).trans ((key hs').1 p).symm,
    fun r => ((key hs).2 r).trans ((key hs').2 r).symm⟩

end Market

end MechanismConsensus
