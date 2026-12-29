import Transfer.Source.Basic
/-
Quorums: how large two groups must be so that they share an honest node, and still can be formed when
faulty nodes are silent.
-/
namespace MechanismConsensus
variable {n : Nat}

/-- Two groups of at least `q` nodes share at least `2q - n` nodes. -/
theorem quorum_overlap {q : Nat} {Q R : Fin n → Bool} (hQ : q ≤ count Q) (hR : q ≤ count R) :
    2 * q ≤ n + count fun i => Q i && R i := by
  have := count_overlap Q R; omega

/-- Of the shared nodes, at least `2q - n - f` are honest. -/
theorem honest_overlap {q f : Nat} {Q R F : Fin n → Bool} (hQ : q ≤ count Q) (hR : q ≤ count R)
    (hF : count F ≤ f) : 2 * q ≤ n + f + count fun i => (Q i && R i) && !F i := by
  have h1 := quorum_overlap hQ hR
  have h2 := count_split (fun i => (Q i && R i) && !F i) F
  have h3 : (count fun i => Q i && R i) ≤ count fun i => ((Q i && R i) && !F i) || F i :=
    count_mono fun i hi => by rw [hi]; cases F i <;> rfl
  omega

/-- **Quorum intersection**: if `2q > n + f`, any two quorums share an honest node. -/
theorem quorum_honest_witness {q f : Nat} (h : n + f < 2 * q) {Q R F : Fin n → Bool} (hQ : q ≤ count Q)
    (hR : q ≤ count R) (hF : count F ≤ f) : ∃ i, Q i = true ∧ R i = true ∧ F i = false := by
  have h1 := honest_overlap hQ hR hF
  obtain ⟨i, hi⟩ := count_pos.1 (show 0 < count fun i => (Q i && R i) && !F i by omega)
  simp only [Bool.and_eq_true, Bool.not_eq_true'] at hi
  exact ⟨i, hi.1.1, hi.1.2, hi.2⟩

/-- With `n = 3f + 1` and `q = 2f + 1`, any two quorums share at least `f + 1` nodes. -/
theorem quorum_overlap_standard {f : Nat} {Q R : Fin (3 * f + 1) → Bool} (hQ : 2 * f + 1 ≤ count Q)
    (hR : 2 * f + 1 ≤ count R) : f + 1 ≤ count fun i => Q i && R i := by
  have := quorum_overlap hQ hR; omega

/-- The first `q` nodes and the last `q` nodes. -/
def firstNodes (n q : Nat) : Fin n → Bool := fun i => decide (i.val < q)
def lastNodes (n q : Nat) : Fin n → Bool := fun i => !decide (i.val < n - q)

theorem count_firstNodes {q : Nat} (h : q ≤ n) : count (firstNodes n q) = q := count_lt h

theorem count_lastNodes {q : Nat} (h : q ≤ n) : count (lastNodes n q) = q := by
  have h1 := count_not fun i : Fin n => decide (i.val < n - q)
  rw [count_lt (by omega)] at h1
  show (count fun i : Fin n => !decide (i.val < n - q)) = q
  omega

theorem count_shared {q f : Nat} (hq : q ≤ n) (h : 2 * q ≤ n + f) :
    (count fun i => firstNodes n q i && lastNodes n q i) ≤ f := by
  have h1 := count_split (firstNodes n q) (lastNodes n q)
  rw [count_firstNodes hq, count_lastNodes hq] at h1
  by_cases h2 : n ≤ 2 * q
  · rw [count_eq_all (p := fun i => firstNodes n q i || lastNodes n q i) (fun i => by
      simp only [firstNodes, lastNodes]; by_cases h : i.val < q <;> simp [h]; omega)] at h1
    omega
  · rw [count_eq_zero.2 fun i => by
      simp only [firstNodes, lastNodes]; by_cases h : i.val < q <;> simp [h]; omega]
    exact Nat.zero_le _

/-- **The bound is exact**: every two quorums share an honest node iff `2q > n + f`. -/
theorem quorum_safe_iff {q f : Nat} (hq : q ≤ n) :
    (∀ Q R F : Fin n → Bool, q ≤ count Q → q ≤ count R → count F ≤ f →
      ∃ i, Q i = true ∧ R i = true ∧ F i = false) ↔ n + f < 2 * q := by
  refine ⟨fun h => ?_, fun h Q R F => quorum_honest_witness h⟩
  apply Classical.byContradiction
  intro hn
  obtain ⟨i, h1, h2, h3⟩ := h (firstNodes n q) (lastNodes n q)
    (fun i => firstNodes n q i && lastNodes n q i) (by rw [count_firstNodes hq]; exact Nat.le_refl _)
    (by rw [count_lastNodes hq]; exact Nat.le_refl _) (count_shared hq (by omega))
  simp [h1, h2] at h3

/-- **Liveness**: the honest nodes alone form a quorum, whichever `f` nodes fail, iff `q + f <= n`. -/
theorem quorum_live_iff {q f : Nat} (hf : f ≤ n) :
    (∀ F : Fin n → Bool, count F ≤ f → q ≤ count fun i => !F i) ↔ q + f ≤ n := by
  constructor
  · intro h
    have h1 := h (firstNodes n f) (by rw [count_firstNodes hf]; exact Nat.le_refl _)
    have h2 := count_not (firstNodes n f)
    rw [count_firstNodes hf] at h2; omega
  · intro h F hF
    have := count_not F; omega

/-- **Byzantine quorums exist iff `n >= 3f + 1`.** -/
theorem byzantine_quorum_iff (n f : Nat) : (∃ q, q + f ≤ n ∧ n + f < 2 * q) ↔ 3 * f + 1 ≤ n :=
  ⟨fun ⟨q, h1, h2⟩ => by omega, fun h => ⟨n - f, by omega, by omega⟩⟩

/-- At `n = 3f + 1` the only possible quorum size is `2f + 1`. -/
theorem byzantine_quorum_unique (f q : Nat) :
    (q + f ≤ 3 * f + 1 ∧ 3 * f + 1 + f < 2 * q) ↔ q = 2 * f + 1 := by omega

/-- **Crash quorums exist iff `n >= 2f + 1`**: nodes that may fall silent but never lie only need any
shared node, which `2q > n` guarantees. -/
theorem crash_quorum_iff (n f : Nat) : (∃ q, q + f ≤ n ∧ n < 2 * q) ↔ 2 * f + 1 ≤ n :=
  ⟨fun ⟨q, h1, h2⟩ => by omega, fun h => ⟨n - f, by omega, by omega⟩⟩

/-- Without lies, any two quorums share a node iff `2q > n`. -/
theorem crash_quorum_safe_iff {q : Nat} (hq : q ≤ n) :
    (∀ Q R : Fin n → Bool, q ≤ count Q → q ≤ count R → ∃ i, Q i = true ∧ R i = true) ↔ n < 2 * q := by
  have h := quorum_safe_iff (n := n) (f := 0) hq
  rw [Nat.add_zero] at h
  rw [← h]
  constructor
  · intro h1 Q R F hQ hR hF
    obtain ⟨i, h2, h3⟩ := h1 Q R hQ hR
    exact ⟨i, h2, h3, count_eq_zero.1 (by omega) i⟩
  · intro h1 Q R hQ hR
    obtain ⟨i, h2, h3, _⟩ := h1 Q R (fun _ => false) hQ hR (by rw [count_none]; exact Nat.le_refl _)
    exact ⟨i, h2, h3⟩

/-! ### Commit certificates -/

/-- `votes i v` means that node `i` signed a vote for value `v`. Honest nodes sign at most one value; faulty
nodes may sign several. -/
def SingleVote (votes : Fin n → Nat → Bool) (F : Fin n → Bool) : Prop :=
  ∀ i, F i = false → ∀ v w, votes i v = true → votes i w = true → v = w

/-- A value is committed once `q` nodes have voted for it. -/
def Committed (q : Nat) (votes : Fin n → Nat → Bool) (v : Nat) : Prop := q ≤ count fun i => votes i v

/-- **No conflicting commits** if `2q > n + f`. -/
theorem commit_unique {q f : Nat} (h : n + f < 2 * q) {votes : Fin n → Nat → Bool} {F : Fin n → Bool}
    (hF : count F ≤ f) (hs : SingleVote votes F) {v w : Nat} (hv : Committed q votes v)
    (hw : Committed q votes w) : v = w := by
  obtain ⟨i, h1, h2, h3⟩ := quorum_honest_witness h hv hw hF
  exact hs i h3 v w h1 h2

/-- Two quorums whose shared nodes are all faulty can commit two different values. -/
theorem split_commit {q : Nat} {Q R F : Fin n → Bool} (hQ : q ≤ count Q) (hR : q ≤ count R)
    (h : ∀ i, Q i = true → R i = true → F i = true) :
    ∃ votes, SingleVote votes F ∧ Committed q votes 0 ∧ Committed q votes 1 := by
  refine ⟨fun i v => if v = 0 then Q i else if v = 1 then R i else false, ?_, by simpa [Committed] using hQ,
    by simpa [Committed] using hR⟩
  intro i hi v w hv hw
  have := h i
  by_cases h1 : v = 0 <;> by_cases h2 : w = 0 <;> simp_all

/-- **Conflicting commits are possible iff `2q <= n + f`.** -/
theorem conflict_iff {q f : Nat} (hq : q ≤ n) :
    (∃ (votes : Fin n → Nat → Bool) (F : Fin n → Bool) (v w : Nat), count F ≤ f ∧ SingleVote votes F ∧
      Committed q votes v ∧ Committed q votes w ∧ v ≠ w) ↔ 2 * q ≤ n + f := by
  constructor
  · rintro ⟨votes, F, v, w, hF, hs, hv, hw, hne⟩
    apply Classical.byContradiction
    intro hn
    exact hne (commit_unique (by omega) hF hs hv hw)
  · intro h
    obtain ⟨votes, h1, h2, h3⟩ := split_commit (q := q) (Q := firstNodes n q) (R := lastNodes n q)
      (F := fun i => firstNodes n q i && lastNodes n q i) (by rw [count_firstNodes hq]; exact Nat.le_refl _)
      (by rw [count_lastNodes hq]; exact Nat.le_refl _) (fun i h1 h2 => by simp [h1, h2])
    exact ⟨votes, _, 0, 1, count_shared hq h, h1, h2, h3, by decide⟩

end MechanismConsensus
