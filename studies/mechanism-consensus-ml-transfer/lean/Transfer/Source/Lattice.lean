import Transfer.Source.Matching
/-
The lattice of stable matchings, and who can gain by a false list.
-/
namespace MechanismConsensus
namespace Market
variable {m n : Nat} {I : Market m n}

/-! ### Combining two stable matchings -/

/-- If `p` strictly prefers the partner in `μ'` and is matched to `r` in `μ'`, then `r` strictly prefers
`μ`: otherwise the pair would block `μ`. -/
theorem Stable.opposed {μ μ' : Matching m n} (hs : I.Stable μ) {p : Fin m} {r : Fin n}
    (hp : μ'.left p = some r) (hlt : rank (I.left p) (μ'.left p) < rank (I.left p) (μ.left p))
    (hs' : I.Stable μ') : rank (I.right r) (μ.right r) < rank (I.right r) (μ'.right r) := by
  have hr := (μ'.link p r).1 hp
  rw [hp] at hlt
  apply Classical.byContradiction
  intro hn
  rw [hr] at hn
  by_cases he : rank (I.right r) (some p) = rank (I.right r) (μ.right r)
  · have := rank_inj he (hs'.rank_lt_right hp)
    rw [(μ.link p r).2 this.symm] at hlt
    exact Nat.lt_irrefl _ hlt
  · exact hs.unblocked p r ⟨hlt, by omega⟩

/-- The same for the partner in `μ`: if `p` strictly prefers `μ'` and is matched to `r` in `μ`, then `r`
strictly prefers `μ`. -/
theorem Stable.opposed_old (h : I.Proper) {μ μ' : Matching m n} (hs : I.Stable μ) (hs' : I.Stable μ')
    {p : Fin m} {r : Fin n} (hp : μ.left p = some r)
    (hlt : rank (I.left p) (μ'.left p) < rank (I.left p) (μ.left p)) :
    rank (I.right r) (μ.right r) < rank (I.right r) (μ'.right r) := by
  -- `A`: proposers who prefer `μ'`;  `B`: receivers who prefer `μ`
  let A : Fin m → Bool := fun p => decide (rank (I.left p) (μ'.left p) < rank (I.left p) (μ.left p))
  let B : Fin n → Bool := fun r => decide (rank (I.right r) (μ.right r) < rank (I.right r) (μ'.right r))
  have matchedA : ∀ q, A q = true → (μ'.left q).isSome = true := fun q hq =>
    (hs'.isSome_left q).2 (Nat.lt_of_lt_of_le (of_decide_eq_true hq) (rank_le _ _))
  have matchedB : ∀ s, B s = true → (μ.right s).isSome = true := fun s hq =>
    (hs.swap.isSome_left s).2 (Nat.lt_of_lt_of_le (of_decide_eq_true hq) (rank_le _ _))
  -- `μ'` leads from `A` to `B`, and `μ` from `B` back to `A`
  have h1 : ∀ q, A q = true → (μ'.left q).any B = true := fun q hq => by
    obtain ⟨s, hs1⟩ := Option.isSome_iff_exists.1 (matchedA q hq)
    rw [hs1]
    exact decide_eq_true (hs.opposed hs1 (of_decide_eq_true hq) hs')
  have h2 : ∀ q, (μ.left q).any B = true → A q = true := fun q hq => by
    obtain ⟨s, hs1, hb⟩ := (Option.any_eq_true _ _).1 hq
    exact decide_eq_true (hs'.swap.opposed (μ := μ'.swap) (μ' := μ.swap) (p := s) (r := q)
      ((μ.link q s).1 hs1) (of_decide_eq_true hb) hs.swap)
  have c1 := count_mono h1
  have c2 := count_mono h2
  rw [matched_count] at c1 c2
  have e : ∀ ν : Matching m n, I.Stable ν → count (fun s => B s && (ν.right s).isSome) = count B := by
    intro ν hν
    refine count_congr fun s => ?_
    cases hb : B s
    · rfl
    · rw [(matched_invariant h hν hs).2 s, matchedB s hb]; rfl
  rw [e μ' hs'] at c1
  rw [e μ hs] at c2
  have h3 := count_eq_imp h2 (by rw [matched_count, e μ hs]; omega) p (decide_eq_true hlt)
  rw [hp] at h3
  exact of_decide_eq_true h3

/-- Every proposer takes the better partner of the two, every receiver the worse one. -/
def join (h : I.Proper) {μ μ' : Matching m n} (hs : I.Stable μ) (hs' : I.Stable μ') : Matching m n where
  left p := if rank (I.left p) (μ.left p) ≤ rank (I.left p) (μ'.left p) then μ.left p else μ'.left p
  right r := if rank (I.right r) (μ.right r) ≤ rank (I.right r) (μ'.right r) then μ'.right r else μ.right r
  link p r := by
    have tie : ∀ {r p}, rank (I.right r) (μ.right r) = rank (I.right r) (μ'.right r) →
        (μ.right r = some p ↔ μ'.right r = some p) := fun {r p} e => by
      rw [show μ.right r = μ'.right r from Stable.eq_of_rank hs.swap hs'.swap e]
    constructor
    · intro hp
      split at hp
      · next hle =>
        by_cases he : rank (I.left p) (μ.left p) = rank (I.left p) (μ'.left p)
        · have h1 : μ'.left p = some r := by rw [← hs.eq_of_rank hs' he, hp]
          split
          · exact (μ'.link p r).1 h1
          · exact (μ.link p r).1 hp
        · have := hs'.opposed hp (by omega) hs
          rw [ite_eq_right (by omega)]
          exact (μ.link p r).1 hp
      · next hlt =>
        have := hs.opposed hp (by omega) hs'
        rw [ite_eq_left (by omega)]
        exact (μ'.link p r).1 hp
    · intro hr
      split at hr
      · next hle =>
        have hp := (μ'.link p r).2 hr
        by_cases hlt : rank (I.left p) (μ.left p) ≤ rank (I.left p) (μ'.left p)
        · rw [ite_eq_left hlt]
          by_cases he : rank (I.left p) (μ.left p) = rank (I.left p) (μ'.left p)
          · rw [hs.eq_of_rank hs' he, hp]
          · have := hs'.opposed_old h hs hp (by omega)
            omega
        · rw [ite_eq_right hlt]; exact hp
      · next hgt =>
        have hp := (μ.link p r).2 hr
        by_cases hlt : rank (I.left p) (μ.left p) ≤ rank (I.left p) (μ'.left p)
        · rw [ite_eq_left hlt]; exact hp
        · have := hs.opposed_old h hs' hp (by omega)
          omega

section
variable (h : I.Proper) {μ μ' : Matching m n} (hs : I.Stable μ) (hs' : I.Stable μ')

theorem join_left (p : Fin m) : rank (I.left p) ((join h hs hs').left p) =
    min (rank (I.left p) (μ.left p)) (rank (I.left p) (μ'.left p)) := by
  simp only [join]; split <;> omega

theorem join_right (r : Fin n) : rank (I.right r) ((join h hs hs').right r) =
    max (rank (I.right r) (μ.right r)) (rank (I.right r) (μ'.right r)) := by
  simp only [join]; split <;> omega

/-- **Join**: letting every proposer choose the better of two stable partners gives a stable matching. -/
theorem join_stable : I.Stable (join h hs hs') where
  acceptable p r hp := by
    simp only [join] at hp
    split at hp
    · exact hs.acceptable p r hp
    · exact hs'.acceptable p r hp
  unblocked p r hb := by
    obtain ⟨h1, h2⟩ := hb
    rw [join_left] at h1
    rw [join_right] at h2
    by_cases hle : rank (I.right r) (μ.right r) ≤ rank (I.right r) (μ'.right r)
    · exact hs'.unblocked p r ⟨by omega, by omega⟩
    · exact hs.unblocked p r ⟨by omega, by omega⟩

/-- Every proposer takes the worse partner of the two, every receiver the better one. -/
def meet : Matching m n := (join (I := I.swap) h.symm hs.swap hs'.swap).swap

/-- **Meet**: letting every receiver choose the better of two stable partners gives a stable matching. -/
theorem meet_stable : I.Stable (meet h hs hs') := (join_stable (I := I.swap) h.symm hs.swap hs'.swap).swap

theorem meet_right (r : Fin n) : rank (I.right r) ((meet h hs hs').right r) =
    min (rank (I.right r) (μ.right r)) (rank (I.right r) (μ'.right r)) :=
  join_left (I := I.swap) h.symm hs.swap hs'.swap r

theorem meet_left (p : Fin m) : rank (I.left p) ((meet h hs hs').left p) =
    max (rank (I.left p) (μ.left p)) (rank (I.left p) (μ'.left p)) :=
  join_right (I := I.swap) h.symm hs.swap hs'.swap p

/-- The two operations distribute over each other. -/
theorem lattice_distributive {ν : Matching m n} (ht : I.Stable ν) :
    join h hs (meet_stable h hs' ht) = meet h (join_stable h hs hs') (join_stable h hs ht) := by
  refine Matching.ext_left fun p => ?_
  refine (join_stable h _ _).eq_of_rank (meet_stable h _ _) ?_
  rw [join_left, meet_left, meet_left, join_left, join_left]
  omega

end

/-- Deferred acceptance with the receivers proposing. -/
def acceptRight (I : Market m n) (h : I.Proper) : Matching m n := (I.swap.accept h.symm).swap

theorem acceptRight_stable (h : I.Proper) : I.Stable (I.acceptRight h) :=
  (accept_stable (I := I.swap) h.symm).swap

theorem acceptRight_best (h : I.Proper) {μ : Matching m n} (hs : I.Stable μ) (r : Fin n) :
    rank (I.right r) ((I.acceptRight h).right r) ≤ rank (I.right r) (μ.right r) :=
  accept_best (I := I.swap) h.symm hs.swap r

theorem acceptRight_worst (h : I.Proper) {μ : Matching m n} (hs : I.Stable μ) (p : Fin m) :
    rank (I.left p) (μ.left p) ≤ rank (I.left p) ((I.acceptRight h).left p) :=
  accept_worst (I := I.swap) h.symm hs.swap p

/-- The stable matching is unique iff both sides get the same result when they propose. -/
theorem unique_iff (h : I.Proper) :
    (∀ μ μ' : Matching m n, I.Stable μ → I.Stable μ' → μ = μ') ↔ I.accept h = I.acceptRight h := by
  constructor
  · intro hu; exact hu _ _ (accept_stable h) (acceptRight_stable h)
  · intro he
    have key : ∀ μ : Matching m n, I.Stable μ → μ = I.accept h := fun μ hs => by
      refine Matching.ext_left fun p => ?_
      refine hs.eq_of_rank (accept_stable h) ?_
      have h1 := accept_best h hs p
      have h2 := acceptRight_worst h hs p
      rw [← he] at h2; omega
    exact fun μ μ' hs hs' => (key μ hs).trans (key μ' hs').symm

/-! ### False lists -/

/-- Proposer `p` submits the list `l`. -/
def changeLeft (I : Market m n) (p : Fin m) (l : List (Fin n)) : Market m n := ⟨update I.left p l, I.right⟩

/-- Receiver `r` submits the list `l`. -/
def changeRight (I : Market m n) (r : Fin n) (l : List (Fin m)) : Market m n := ⟨I.left, update I.right r l⟩

theorem changeLeft_proper (h : I.Proper) (p : Fin m) {l : List (Fin n)} (hl : l.Nodup) :
    (I.changeLeft p l).Proper := by
  refine ⟨fun q => ?_, h.2⟩
  by_cases hq : q = p
  · subst hq; simpa [changeLeft] using hl
  · simp only [changeLeft, update_ne _ _ hq]; exact h.1 q

theorem changeRight_proper (h : I.Proper) (r : Fin n) {l : List (Fin m)} (hl : l.Nodup) :
    (I.changeRight r l).Proper := (changeLeft_proper (I := I.swap) h.symm r hl).symm

theorem idxOf_take {α : Type} [BEq α] [LawfulBEq α] (l : List α) (k : Nat) (x : α) :
    (l.take k).idxOf x = min k (l.idxOf x) := by
  induction l generalizing k with
  | nil => simp
  | cons a l ih =>
    cases k with
    | zero => simp
    | succ k =>
      rw [List.take_succ_cons, List.idxOf_cons, List.idxOf_cons, ih]
      cases a == x <;> simp <;> omega

/-- **Limits of manipulation**: whatever list a proposer submits, no matching that is stable for the
submitted lists gives them a better partner than some matching that is stable for the true lists. -/
theorem changeLeft_limit (h : I.Proper) (p : Fin m) {l : List (Fin n)} {μ : Matching m n}
    (hs : (I.changeLeft p l).Stable μ) :
    ∃ ν, I.Stable ν ∧ rank (I.left p) (ν.left p) ≤ rank (I.left p) (μ.left p) := by
  by_cases hr : rank (I.left p) (μ.left p) < (I.left p).length
  case neg => exact ⟨_, accept_stable h, by have := rank_le (I.left p) ((I.accept h).left p); omega⟩
  cases hp : μ.left p with
  | none => rw [hp] at hr; exact absurd hr (Nat.lt_irrefl _)
  | some r =>
    rw [hp] at hr
    have hmem := rank_lt.1 hr
    -- `J`: `p` lists only `r`.  `K`: `p` lists everybody down to `r`.
    have J : ∃ J : Market m n, J = I.changeLeft p [r] := ⟨_, rfl⟩
    obtain ⟨J, hJ⟩ := J
    let c := (I.left p).idxOf r + 1
    obtain ⟨K, hK⟩ : ∃ K : Market m n, K = I.changeLeft p ((I.left p).take c) := ⟨_, rfl⟩
    have hJp : J.Proper := by rw [hJ]; exact changeLeft_proper h p (by simp)
    have hKp : K.Proper := by rw [hK]; exact changeLeft_proper h p ((h.1 p).sublist (List.take_sublist _ _))
    have Jl : J.left p = [r] := by rw [hJ]; simp [changeLeft]
    have Kl : K.left p = (I.left p).take c := by rw [hK]; simp [changeLeft]
    have Jo : ∀ q, q ≠ p → J.left q = I.left q := fun q hq => by rw [hJ]; exact update_ne _ _ hq
    have Ko : ∀ q, q ≠ p → K.left q = I.left q := fun q hq => by rw [hK]; exact update_ne _ _ hq
    have Jr : J.right = I.right := by rw [hJ]; rfl
    have Kr : K.right = I.right := by rw [hK]; rfl
    have Lo : ∀ q, q ≠ p → (I.changeLeft p l).left q = I.left q := fun q hq => update_ne _ _ hq
    have hsJ : J.Stable μ := by
      constructor
      · intro q s hq
        have h1 := hs.acceptable q s hq
        rw [Jr]
        by_cases hqp : q = p
        · subst hqp
          rw [hp] at hq
          obtain rfl := Option.some.inj hq
          exact ⟨by rw [Jl]; simp, h1.2⟩
        · rw [Lo q hqp] at h1; rw [Jo q hqp]; exact h1
      · intro q s hb
        obtain ⟨h1, h2⟩ := hb
        rw [Jr] at h2
        by_cases hqp : q = p
        · subst hqp; rw [hp, Jl] at h1; simp [rank] at h1
        · rw [Jo q hqp] at h1
          exact hs.unblocked q s ⟨by rw [Lo q hqp]; exact h1, h2⟩
    have hν := accept_stable hKp
    generalize K.accept hKp = ν at hν
    -- `ν` matches `p`, because otherwise it would be stable for `J`, where `μ` matches `p`
    have hsome : (ν.left p).isSome = true := by
      apply Classical.byContradiction
      intro hn
      have hnone : ν.left p = none := by simpa using hn
      have hνJ : J.Stable ν := by
        constructor
        · intro q s hq
          have h1 := hν.acceptable q s hq
          have hqp : q ≠ p := by rintro rfl; rw [hnone] at hq; simp at hq
          rw [Kr, Ko q hqp] at h1
          rw [Jr, Jo q hqp]; exact h1
        · intro q s hb
          obtain ⟨h1, h2⟩ := hb
          rw [Jr] at h2
          by_cases hqp : q = p
          · subst hqp
            have hsr : s = r := by
              have := rank_lt.1 (Nat.lt_of_lt_of_le h1 (rank_le _ _))
              rw [Jl] at this; simpa using this
            subst hsr
            refine hν.unblocked q s ⟨?_, by rw [Kr]; exact h2⟩
            rw [hnone]
            refine rank_lt.2 ?_
            rw [Kl]
            refine List.idxOf_lt_length_iff.1 ?_
            rw [idxOf_take, List.length_take]
            have := List.idxOf_lt_length_of_mem hmem
            omega
          · rw [Jo q hqp] at h1
            exact hν.unblocked q s ⟨by rw [Ko q hqp]; exact h1, by rw [Kr]; exact h2⟩
      have := (matched_invariant hJp hsJ hνJ).1 p
      rw [hp, hnone] at this
      simp at this
    obtain ⟨s, hs1⟩ := Option.isSome_iff_exists.1 hsome
    have hsK := (hν.acceptable p s hs1).1
    have hidx : (I.left p).idxOf s < c := by
      have h1 := List.idxOf_lt_length_of_mem hsK
      rw [Kl, idxOf_take, List.length_take] at h1; omega
    refine ⟨ν, ⟨?_, ?_⟩, ?_⟩
    · intro q x hq
      have h1 := hν.acceptable q x hq
      rw [Kr] at h1
      by_cases hqp : q = p
      · subst hqp; rw [Kl] at h1; exact ⟨List.mem_of_mem_take h1.1, h1.2⟩
      · rw [Ko q hqp] at h1; exact h1
    · intro q x hb
      obtain ⟨h1, h2⟩ := hb
      refine hν.unblocked q x ⟨?_, by rw [Kr]; exact h2⟩
      by_cases hqp : q = p
      · subst hqp
        rw [hs1] at h1 ⊢
        simp only [rank] at h1 ⊢
        rw [Kl, idxOf_take, idxOf_take]; omega
      · rw [Ko q hqp]; exact h1
    · rw [hs1]; simp only [rank]; omega

/-- **Truth is a dominant strategy for proposers**: in deferred acceptance no proposer ever gets a better
partner by submitting another list. All sizes, incomplete lists included. -/
theorem proposer_strategyProof (h : I.Proper) (p : Fin m) {l : List (Fin n)} (hl : l.Nodup) :
    rank (I.left p) ((I.accept h).left p) ≤
      rank (I.left p) (((I.changeLeft p l).accept (changeLeft_proper h p hl)).left p) := by
  obtain ⟨ν, h1, h2⟩ := changeLeft_limit h p (accept_stable (changeLeft_proper h p hl))
  exact Nat.le_trans (accept_best h h1 p) h2

/-- No receiver can do better than their best partner in a matching that is stable for the true lists. -/
theorem changeRight_limit (h : I.Proper) (r : Fin n) {l : List (Fin m)} {μ : Matching m n}
    (hs : (I.changeRight r l).Stable μ) :
    ∃ ν, I.Stable ν ∧ rank (I.right r) (ν.right r) ≤ rank (I.right r) (μ.right r) := by
  obtain ⟨ν, h1, h2⟩ := changeLeft_limit (I := I.swap) h.symm r (l := l) (μ := μ.swap) hs.swap
  exact ⟨ν.swap, h1.swap, h2⟩

/-- **Truncation**: a receiver who cuts the list below a stable partner gets that partner or a better one. -/
theorem truncation_reaches (h : I.Proper) (r : Fin n) {μ : Matching m n} (hs : I.Stable μ) {p : Fin m}
    (hr : μ.right r = some p) :
    let l := (I.right r).take ((I.right r).idxOf p + 1)
    ∃ hl : l.Nodup, rank (I.right r)
      (((I.changeRight r l).accept (changeRight_proper h r hl)).right r) ≤ rank (I.right r) (some p) := by
  intro l
  have hl : l.Nodup := (h.2 r).sublist (List.take_sublist _ _)
  refine ⟨hl, ?_⟩
  have hK := changeRight_proper h r hl
  have Kl : (I.changeRight r l).right r = l := by simp [changeRight]
  have Ko : ∀ s, s ≠ r → (I.changeRight r l).right s = I.right s := fun s hs => update_ne _ _ hs
  have hpm := (hs.acceptable p r ((μ.link p r).2 hr)).2
  have hsK : (I.changeRight r l).Stable μ := by
    constructor
    · intro q s hq
      have h1 := hs.acceptable q s hq
      refine ⟨h1.1, ?_⟩
      by_cases hsr : s = r
      · subst hsr
        rw [(μ.link q s).1 hq] at hr
        obtain rfl := Option.some.inj hr
        rw [Kl]
        refine List.idxOf_lt_length_iff.1 ?_
        have := List.idxOf_lt_length_of_mem hpm
        simp only [l, idxOf_take, List.length_take]; omega
      · rw [Ko s hsr]; exact h1.2
    · intro q s hb
      obtain ⟨h1, h2⟩ := hb
      refine hs.unblocked q s ⟨h1, ?_⟩
      by_cases hsr : s = r
      · subst hsr
        rw [Kl, hr] at h2
        rw [hr]
        simp only [rank, l, idxOf_take] at h2 ⊢; omega
      · rw [Ko s hsr] at h2; exact h2
  have hd := accept_stable hK
  have hm := (matched_invariant hK hsK hd).2 r
  rw [hr] at hm
  obtain ⟨q, hq⟩ := Option.isSome_iff_exists.1 hm.symm
  have h1 := (hd.acceptable q r ((Matching.link _ q r).2 hq)).2
  rw [Kl] at h1
  have h2 := List.idxOf_lt_length_of_mem h1
  rw [hq]
  simp only [l, idxOf_take, List.length_take, rank] at h2 ⊢; omega

/-- **Who can gain**: when proposers propose, a receiver has a profitable false list iff the receiver has
more than one partner in stable matchings. -/
theorem receiver_gain_iff (h : I.Proper) (r : Fin n) :
    (∃ l, ∃ hl : l.Nodup, rank (I.right r)
        (((I.changeRight r l).accept (changeRight_proper h r hl)).right r) <
        rank (I.right r) ((I.accept h).right r)) ↔
      ∃ μ, I.Stable μ ∧ μ.right r ≠ (I.accept h).right r := by
  constructor
  · rintro ⟨l, hl, hlt⟩
    obtain ⟨ν, h1, h2⟩ := changeRight_limit h r (accept_stable (changeRight_proper h r hl))
    exact ⟨ν, h1, fun e => by rw [e] at h2; omega⟩
  · rintro ⟨μ, hs, hne⟩
    have hlt := accept_strictly_worst h hs hne
    cases hr : μ.right r with
    | none =>
      rw [hr] at hlt
      have := rank_le (I.right r) ((I.accept h).right r)
      simp only [rank] at hlt this
      omega
    | some p =>
      obtain ⟨hl, hle⟩ := truncation_reaches h r hs hr
      rw [hr] at hlt
      exact ⟨_, hl, by omega⟩

/-- With one proposer or one receiver, no receiver can gain. So two on each side are the least possible. -/
theorem no_gain_below_two (h : I.Proper) (hmn : m ≤ 1 ∨ n ≤ 1) (r : Fin n) {l : List (Fin m)}
    (hl : l.Nodup) : ¬ rank (I.right r) (((I.changeRight r l).accept (changeRight_proper h r hl)).right r) <
      rank (I.right r) ((I.accept h).right r) := by
  intro hlt
  obtain ⟨μ, hs, hne⟩ := (receiver_gain_iff h r).1 ⟨l, hl, hlt⟩
  apply hne
  have hs' := accept_stable h
  generalize I.accept h = μ' at hs'
  have inv := matched_invariant h hs hs'
  cases h1 : μ.right r with
  | none => have := inv.2 r; rw [h1] at this; cases h2 : μ'.right r <;> simp [h2] at this ⊢
  | some p =>
    have h2 := inv.2 r
    rw [h1] at h2
    obtain ⟨q, hq⟩ := Option.isSome_iff_exists.1 h2.symm
    rw [hq]
    rcases hmn with hm | hn
    · congr 1; omega
    · have h3 := inv.1 p
      rw [(μ.link p r).2 h1] at h3
      obtain ⟨s, hs⟩ := Option.isSome_iff_exists.1 h3.symm
      rw [show s = r by omega] at hs
      rw [← hq, (μ'.link p r).1 hs]

end Market
end MechanismConsensus
