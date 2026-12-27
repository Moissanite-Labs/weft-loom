import Transfer.Source.Majority
/-
Written ballots and three common voting rules: plurality, Borda count and instant runoff.
-/
namespace MechanismConsensus

/-! ### Ballots -/

/-- A ballot lists every alternative once, best first. -/
def IsBallot {m : Nat} (l : List (Fin m)) : Prop := l.Nodup ∧ ∀ x, x ∈ l

instance {m : Nat} (l : List (Fin m)) : Decidable (IsBallot l) := by unfold IsBallot; infer_instance

/-- `a` stands before `b` on the ballot. -/
def Above {m : Nat} (l : List (Fin m)) (a b : Fin m) : Prop := l.idxOf a < l.idxOf b

instance {m : Nat} (l : List (Fin m)) (a b : Fin m) : Decidable (Above l a b) := by
  unfold Above; infer_instance

/-- The order written on a ballot. -/
def ballotOrder {m : Nat} (l : List (Fin m)) (h : IsBallot l) : Order (Fin m) where
  lt := Above l
  irrefl _ := Nat.lt_irrefl _
  trans := fun h h' => Nat.lt_trans h h'
  total := fun hab => Nat.lt_or_gt_of_ne fun e => hab (idxOf_inj (h.2 _) e)

/-- Every order can be written on a ballot. -/
theorem exists_ballot {m : Nat} (r : Order (Fin m)) : ∃ l h, ballotOrder l h = r := by
  classical
  let le : Fin m → Fin m → Bool := fun a b => decide (¬ r.lt b a)
  let l := (List.finRange m).mergeSort le
  have hp : l.Perm (List.finRange m) := List.mergeSort_perm _ _
  have hn : l.Nodup := hp.nodup_iff.2 (List.nodup_finRange m)
  have hs : l.Pairwise fun a b => le a b = true := by
    refine List.pairwise_mergeSort ?_ ?_ _
    · intro a b c h1 h2
      simp only [le, decide_eq_true_eq] at *
      intro h3
      by_cases hab : a = b
      · subst hab; exact h2 h3
      · exact h2 (r.trans h3 (((r.not_lt (Ne.symm hab)).1 h1)))
    · intro a b
      simp only [le, Bool.or_eq_true, decide_eq_true_eq]
      by_cases h : r.lt b a
      · exact Or.inr (r.asymm h)
      · exact Or.inl h
  have hl : IsBallot l := ⟨hn, fun x => hp.mem_iff.2 (List.mem_finRange x)⟩
  have key : ∀ a b, Above l a b → r.lt a b := by
    intro a b h
    have ha := List.idxOf_lt_length_of_mem (hl.2 a)
    have hb := List.idxOf_lt_length_of_mem (hl.2 b)
    have h1 := (List.pairwise_iff_getElem.1 hs) _ _ ha hb h
    rw [List.getElem_idxOf, List.getElem_idxOf] at h1
    have hne : a ≠ b := by rintro rfl; exact Nat.lt_irrefl _ h
    exact (r.not_lt (Ne.symm hne)).1 (by simpa [le] using h1)
  refine ⟨l, hl, Order.ext fun a b => ⟨key a b, fun h => ?_⟩⟩
  exact ((ballotOrder l hl).total (r.ne h)).resolve_right fun h' => r.asymm h (key b a h')

/-- A ballot is determined by its order. -/
theorem ballot_unique {m : Nat} {l l' : List (Fin m)} (h : IsBallot l) (h' : IsBallot l')
    (e : ballotOrder l h = ballotOrder l' h') : l = l' := by
  have sorted : ∀ {l : List (Fin m)}, IsBallot l → l.Pairwise (Above l) := by
    intro l h
    refine List.pairwise_iff_getElem.2 fun i j hi hj hij => ?_
    unfold Above
    rwa [h.1.idxOf_getElem, h.1.idxOf_getElem]
  have same : ∀ a b, Above l a b ↔ Above l' a b := fun a b => by
    have := congrArg (fun r => r.lt a b) e
    exact iff_of_eq this
  refine List.Perm.eq_of_pairwise (le := Above l) (fun a b _ _ h1 h2 => ?_) (sorted h)
    ((sorted h').imp fun h1 => (same _ _).2 h1)
    ((List.perm_ext_iff_of_nodup h.1 h'.1).2 fun x => iff_of_true (h.2 x) (h'.2 x))
  exact absurd h2 (Nat.lt_asymm h1)

/-- One ballot for each voter. -/
abbrev Ballots (n m : Nat) := Fin n → List (Fin m)

/-- The profile written on the ballots. -/
def orders {n m : Nat} (P : Ballots n m) (h : ∀ i, IsBallot (P i)) : Profile (Fin n) (Fin m) :=
  fun i => ballotOrder (P i) (h i)

theorem exists_ballots {n m : Nat} (Q : Profile (Fin n) (Fin m)) : ∃ P h, orders P h = Q := by
  have h := fun i => exists_ballot (Q i)
  refine ⟨fun i => (h i).choose, fun i => (h i).choose_spec.choose, ?_⟩
  funext i
  exact (h i).choose_spec.choose_spec

/-! ### Rules -/

/-- The alternative with strictly the highest score, if there is one. -/
def strictMax {m : Nat} (score : Fin m → Nat) : Option (Fin m) :=
  (List.finRange m).find? fun w => decide (∀ x, x ≠ w → score x < score w)

theorem strictMax_eq_some {m : Nat} {score : Fin m → Nat} {w : Fin m} :
    strictMax score = some w ↔ ∀ x, x ≠ w → score x < score w := by
  constructor
  · intro h
    exact of_decide_eq_true (List.find?_some (p := fun w => decide (∀ x, x ≠ w → score x < score w)) h)
  · intro h
    cases hf : strictMax score with
    | none =>
      have := List.find?_eq_none.1 hf w (List.mem_finRange w)
      exact absurd (decide_eq_true h) this
    | some v =>
      have hv := of_decide_eq_true
        (List.find?_some (p := fun w => decide (∀ x, x ≠ w → score x < score w)) hf)
      by_cases hvw : v = w
      · rw [hvw]
      · have h1 := h v hvw
        have h2 := hv w (Ne.symm hvw)
        omega

/-- Number of ballots that name `x` first among the alternatives in `l`. -/
def firstAmong {n m : Nat} (P : Ballots n m) (l : List (Fin m)) (x : Fin m) : Nat :=
  count fun i => (P i).find? (fun y => decide (y ∈ l)) == some x

/-- Number of ballots with `x` in first place. -/
def firstPlaces {n m : Nat} (P : Ballots n m) (x : Fin m) : Nat := count fun i => (P i).head? == some x

/-- Borda points: `m - 1` for a first place, down to 0 for the last. -/
def borda {n m : Nat} (P : Ballots n m) (x : Fin m) : Nat := total fun i => m - 1 - (P i).idxOf x

/-- Instant runoff: drop the alternative with strictly the fewest first places until one is left. -/
def runoff {n m : Nat} (P : Ballots n m) : Nat → List (Fin m) → Option (Fin m)
  | _, [w] => some w
  | 0, _ => none
  | k + 1, l =>
    match l.find? fun x => decide (∀ y ∈ l, y ≠ x → firstAmong P l x < firstAmong P l y) with
    | none => none
    | some x => runoff P k (l.erase x)

inductive Rule where
  | plurality | borda | runoff
  deriving DecidableEq, Repr

/-- The winner, or `none` if a tie would have to be broken. -/
def Rule.outcome {n m : Nat} : Rule → Ballots n m → Option (Fin m)
  | plurality, P => strictMax (firstPlaces P)
  | borda, P => strictMax (MechanismConsensus.borda P)
  | runoff, P => MechanismConsensus.runoff P m (List.finRange m)

/-- `f` follows the rule whenever no tie occurs; ties may be broken in any way. -/
def Rule.Governs {n m : Nat} (rule : Rule) (f : Choice n (Fin m)) : Prop :=
  ∀ (P : Ballots n m) (h : ∀ i, IsBallot (P i)) (w : Fin m), rule.outcome P = some w → f (orders P h) = w

/-- Such functions exist for every rule. -/
theorem Rule.exists_governed {n m : Nat} (rule : Rule) : ∃ f : Choice n (Fin (m + 1)), rule.Governs f := by
  classical
  have h := fun Q : Profile (Fin n) (Fin (m + 1)) => exists_ballots Q
  refine ⟨fun Q => (rule.outcome (h Q).choose).getD 0, fun P hP w hw => ?_⟩
  have hs := (h (orders P hP)).choose_spec
  have : (h (orders P hP)).choose = P := funext fun i =>
    ballot_unique (hs.choose i) (hP i) (congrFun hs.choose_spec i)
  simp only [this, hw, Option.getD_some]

/-- The voters on a list all submit the ballot `lie`. -/
def submit {n m : Nat} (P : Ballots n m) (group : List (Fin n)) (lie : List (Fin m)) : Ballots n m :=
  fun i => if i ∈ group then lie else P i

/-- One profile in which like-minded voters gain by a common false ballot refutes strategy-proofness, however
ties are broken. -/
theorem Rule.Governs.manipulable {n m : Nat} {rule : Rule} {f : Choice n (Fin m)} (hf : rule.Governs f)
    {P : Ballots n m} (h : ∀ i, IsBallot (P i)) {group : List (Fin n)} {truth lie : List (Fin m)}
    (ht : IsBallot truth) (hg : ∀ i ∈ group, P i = truth) (hl : IsBallot lie)
    {honest gained : Fin m} (h1 : rule.outcome P = some honest)
    (h2 : rule.outcome (submit P group lie) = some gained) (h3 : Above truth gained honest) :
    ¬ StrategyProof f := by
  intro hs
  have hv : ∀ i, IsBallot (submit P group lie i) := fun i => by
    unfold submit; split
    · exact hl
    · exact h i
  have e : orders (submit P group lie) hv =
      StrategyProof.changeAll (orders P h) group (ballotOrder lie hl) := funext fun i => by
    by_cases hi : i ∈ group <;> simp [orders, submit, StrategyProof.changeAll, hi]
  refine hs.group (truth := ballotOrder truth ht) (ballotOrder lie hl) group (orders P h)
    (fun i hi => ?_) ?_
  · have := hg i hi
    simp only [orders, this]
  · rw [← e, hf _ _ _ h2, hf P h _ h1]
    exact h3

/-! ### Plurality and Borda for every size -/

section
variable {m : Nat}

/-- The alternatives other than `a` and `b`. -/
def rest (a b : Fin m) : List (Fin m) := (List.finRange m).filter fun x => decide (x ≠ a ∧ x ≠ b)

theorem mem_rest {a b x : Fin m} : x ∈ rest a b ↔ x ≠ a ∧ x ≠ b := by simp [rest]

theorem nodup_rest (a b : Fin m) : (rest a b).Nodup := (List.nodup_finRange m).filter _

/-- The ballot `a, b, ...`. -/
def upTop (a b : Fin m) : List (Fin m) := a :: b :: rest a b

/-- The ballot `b, ..., a`. -/
def upDown (a b : Fin m) : List (Fin m) := b :: (rest a b ++ [a])

theorem upTop_ballot {a b : Fin m} (h : a ≠ b) : IsBallot (upTop a b) := by
  refine ⟨?_, fun x => ?_⟩
  · simp [upTop, List.nodup_cons, mem_rest, nodup_rest, h]
  · simp only [upTop, List.mem_cons, mem_rest]
    by_cases h1 : x = a <;> by_cases h2 : x = b <;> simp [h1, h2]

theorem upDown_ballot {a b : Fin m} (h : a ≠ b) : IsBallot (upDown a b) := by
  refine ⟨?_, fun x => ?_⟩
  · simp only [upDown, List.nodup_cons, List.nodup_append, List.mem_append, mem_rest, List.mem_singleton]
    refine ⟨by simp [Ne.symm h], nodup_rest a b, by simp, ?_⟩
    intro x hx y hy
    exact hy ▸ hx.1
  · simp only [upDown, List.mem_cons, List.mem_append, mem_rest]
    by_cases h1 : x = a <;> by_cases h2 : x = b <;> simp [h1, h2]

theorem length_ballot {l : List (Fin m)} (h : IsBallot l) : l.length = m := by
  have h1 := h.1.length_le_of_subset (l₂ := List.finRange m) fun x _ => List.mem_finRange x
  have h2 := (List.nodup_finRange m).length_le_of_subset (l₂ := l) fun x _ => h.2 x
  simp at h1 h2; omega

variable {n : Nat}

/-- Voter `i` reports `a, b, ...`; everybody else reports `b, ..., a`. -/
def lonely (i : Fin n) (a b : Fin m) : Ballots n m := fun j => if j = i then upTop a b else upDown a b

theorem lonely_ballot {a b : Fin m} (h : a ≠ b) (i : Fin n) (j : Fin n) : IsBallot (lonely i a b j) := by
  unfold lonely; split
  · exact upTop_ballot h
  · exact upDown_ballot h

/-- With at least three voters, plurality ignores a lone voter. -/
theorem plurality_lonely (hn : 3 ≤ n) {a b : Fin m} (h : a ≠ b) (i : Fin n) :
    Rule.plurality.outcome (lonely i a b) = some b := by
  refine strictMax_eq_some.2 fun x hx => ?_
  have h1 : firstPlaces (lonely i a b) b = n - 1 := by
    have := count_not fun j : Fin n => decide (j = i)
    rw [count_single] at this
    have e : firstPlaces (lonely i a b) b = count fun j => !decide (j = i) := count_congr fun j => by
      by_cases hj : j = i <;> simp [lonely, hj, upTop, upDown, h]
    omega
  have h2 : firstPlaces (lonely i a b) x ≤ 1 := by
    rw [← count_single i]
    refine count_mono fun j hj => ?_
    by_cases hji : j = i
    · simp [hji]
    · simp [lonely, hji, upDown, Ne.symm hx] at hj
  omega

theorem plurality_unanimous (hn : 0 < n) {l : List (Fin m)} {a : Fin m} (hl : l.head? = some a) :
    Rule.plurality.outcome (fun _ : Fin n => l) = some a := by
  refine strictMax_eq_some.2 fun x hx => ?_
  have h1 : firstPlaces (fun _ : Fin n => l) a = n := count_eq_all fun _ => by simp [hl]
  have h2 : firstPlaces (fun _ : Fin n => l) x = 0 := count_eq_zero.2 fun _ => by simp [hl, Ne.symm hx]
  omega

/-- **Plurality is manipulable** for all `n >= 3` voters and `m >= 3` alternatives, however ties are
broken. -/
theorem plurality_manipulable (hn : 3 ≤ n) (hm : 3 ≤ m) {f : Choice n (Fin m)}
    (hf : Rule.plurality.Governs f) : ¬ StrategyProof f := by
  intro hs
  have ho : Onto f := by
    intro a
    obtain ⟨b, hb⟩ : ∃ b : Fin m, b ≠ a := by
      by_cases h0 : a.val = 0
      · exact ⟨⟨1, by omega⟩, fun e => by simp [← e] at h0⟩
      · exact ⟨⟨0, by omega⟩, fun e => by simp [← e] at h0⟩
    exact ⟨_, hf (fun _ => upTop a b) (fun _ => upTop_ballot (Ne.symm hb)) a
      (plurality_unanimous (by omega) rfl)⟩
  obtain ⟨i, hi⟩ := gibbard_satterthwaite hm hs ho
  let a : Fin m := ⟨0, by omega⟩
  let b : Fin m := ⟨1, by omega⟩
  have hab : a ≠ b := by simp [a, b]
  have h := hi (orders (lonely i a b) (lonely_ballot hab i)) a
  rw [hf _ _ b (plurality_lonely hn hab i)] at h
  have h1 := h hab
  simp [orders, ballotOrder, Above, lonely, upTop, List.idxOf_cons] at h1

/-- A social order that agrees with Borda points whenever they differ. -/
def BordaWelfare (F : Welfare (Fin n) (Fin m)) : Prop :=
  ∀ (P : Ballots n m) (h : ∀ i, IsBallot (P i)) a b, borda P b < borda P a → (F (orders P h)).lt a b

theorem borda_pareto (hn : 0 < n) {F : Welfare (Fin n) (Fin m)} (hF : BordaWelfare F) : Pareto F := by
  intro Q a b hQ
  obtain ⟨P, h, rfl⟩ := exists_ballots Q
  refine hF P h a b ?_
  have h1 : ∀ i, (m - 1 - (P i).idxOf b) + 1 ≤ m - 1 - (P i).idxOf a := fun i => by
    have h2 : (P i).idxOf a < (P i).idxOf b := hQ i
    have h3 := List.idxOf_lt_length_of_mem ((h i).2 b)
    rw [length_ballot (h i)] at h3
    omega
  have h2 := total_le h1
  rw [← total_add, total_const] at h2
  unfold borda; omega

/-- **Borda violates independence** for all `n >= 2` voters and `m >= 3` alternatives, because it is
unanimous and has no dictator. -/
theorem borda_not_independent (hn : 2 ≤ n) (hm : 3 ≤ m) {F : Welfare (Fin n) (Fin m)}
    (hF : BordaWelfare F) : ¬ Independent F := by
  intro hI
  obtain ⟨i, hi⟩ := arrow hm (borda_pareto (by omega) hF) hI
  let a : Fin m := ⟨0, by omega⟩
  let b : Fin m := ⟨1, by omega⟩
  have hab : a ≠ b := by simp [a, b]
  have hP := lonely_ballot hab i
  have key : borda (lonely i a b) a < borda (lonely i a b) b := by
    -- voter `i` gives `a` one point more than `b`; every other voter gives `b` at least two points more
    have h1 : ∀ j, (m - 1 - (lonely i a b j).idxOf a) + 2 ≤
        (m - 1 - (lonely i a b j).idxOf b) + if j = i then 3 else 0 := by
      intro j
      by_cases hj : j = i
      · simp only [lonely, hj, ite_true, upTop, List.idxOf_cons]
        simp [hab]; omega
      · have ha : (upDown a b).idxOf a = m - 1 := by
          have hl := length_ballot (upDown_ballot hab)
          simp only [upDown, List.length_cons, List.length_append, List.length_nil] at hl
          simp only [upDown, List.idxOf_cons, List.idxOf_append, mem_rest]
          simp [Ne.symm hab]; omega
        have hb : (upDown a b).idxOf b = 0 := by simp [upDown]
        simp only [lonely, hj, ite_false, ha, hb]; omega
    have h2 := total_le h1
    rw [← total_add, ← total_add, total_const] at h2
    have h3 : total (fun j : Fin n => if j = i then 3 else 0) = 3 := by
      have : ∀ l : List (Fin n), (l.map fun j => if j = i then 3 else 0).sum = 3 * l.count i := by
        intro l
        induction l with
        | nil => rfl
        | cons x l ih =>
          simp only [List.map_cons, List.sum_cons, ih, List.count_cons]
          by_cases hx : x = i <;> simp [hx]; omega
      rw [total, this, (List.nodup_finRange n).count, ite_eq_left (List.mem_finRange i)]
    unfold borda; omega
  have h1 := hF _ hP b a key
  rw [hi] at h1
  simp [orders, ballotOrder, Above, lonely, upTop, List.idxOf_cons] at h1

end

end MechanismConsensus
