import Transfer.Source.CertificateSuite

open MechanismConsensus
namespace Transfer.Verifiers

/-- Of f potentially silent verifiers, up to e may also sign conflicting
values. Safety and availability have separate adversarial quantifiers. -/
def Ready (n f e q : Nat) : Prop :=
  (∀ (votes : Fin n → Nat → Bool) (F : Fin n → Bool) (v w : Nat),
    count F ≤ e → SingleVote votes F → Committed q votes v → Committed q votes w → v = w) ∧
  (∀ F : Fin n → Bool, count F ≤ f → q ≤ count fun i => !F i)

theorem ready_iff {n f e q : Nat} (hf : f ≤ n) :
    Ready n f e q ↔ n + e < 2 * q ∧ q + f ≤ n := by
  unfold Ready
  rw [quorum_live_iff hf]
  constructor
  · rintro ⟨safe, live⟩
    refine ⟨?_, live⟩
    apply Classical.byContradiction
    intro hn
    obtain ⟨votes, F, v, w, size, one, left, right, diff⟩ :=
      (conflict_iff (n := n) (q := q) (f := e) (by omega)).2 (by omega)
    exact diff (safe votes F v w size one left right)
  · exact fun ⟨bound, live⟩ => ⟨fun _ _ _ _ size one a b => commit_unique bound size one a b, live⟩

/-- Each identity still able to equivocate adds one verifier at the population minimum. -/
theorem partial_lock {n f e : Nat} (hf : f ≤ n) :
    (∃ q, Ready n f e q) ↔ 2 * f + e + 1 ≤ n := by
  constructor
  · rintro ⟨q, h⟩
    have := (ready_iff hf).1 h
    omega
  · exact fun _ => ⟨n - f, (ready_iff hf).2 (by omega)⟩

/-- The least safe threshold is available, and bounds every live, safe certificate cost. -/
theorem least_cost {n f e : Nat} (hn : 2 * f + e + 1 ≤ n) :
    Ready n f e ((n + e) / 2 + 1) ∧
      ∀ q, Ready n f e q → (n + e) / 2 + 1 ≤ q := by
  have hf : f ≤ n := by omega
  refine ⟨(ready_iff hf).2 (by omega), fun q h => ?_⟩
  have := (ready_iff hf).1 h
  omega

/-- Adding d nodes to a minimal Byzantine deployment costs ceil(d/2)
extra vote checks for a minimum safe certificate. -/
theorem growth_cost (f d : Nat) :
    ∀ q, Ready (3*f+1+d) f f q ↔ 2*f+1+(d+1)/2 ≤ q ∧ q ≤ 2*f+1+d := by
  intro q
  rw [ready_iff (by omega)]
  omega

/-- The sets {0,1,2} and {2,3,4} allow two commits. A uniform
single vote at node 2 would suffice for safety at the same cost. -/
theorem five_verifiers :
    (∃ votes : Fin 5 → Nat → Bool, SingleVote votes (fun i => decide (i = 2)) ∧
      Committed 3 votes 0 ∧ Committed 3 votes 1) ∧ Ready 5 1 0 3 ∧
      ¬ Ready 5 1 1 3 ∧ Ready 5 1 1 4 := by
  refine ⟨split_commit (Q := firstNodes 5 3) (R := lastNodes 5 3)
    (by decide) (by decide) (by decide), ?_, ?_, ?_⟩ <;> rw [ready_iff (by decide)] <;> decide

/-- With honest broadcast, the feasibility of a certificate threshold agrees
with existence of the corresponding protocol. Their semantics remain separate. -/
theorem protocol_counts {n f : Nat} (hn : 2 ≤ n) (hf : f ≤ n) :
    ((∃ q, Ready n f f q) ↔ ∃ P : Protocol n, P.Solves f P.Any) ∧
    ((∃ q, Ready n f 0 q) ↔ ∃ P : Protocol n, P.Broadcast ∧ P.Solves f P.Uniform) ∧
    ((∃ q, Ready n f 0 q) ↔ ∃ (P : Protocol n) (s : P.Msg), P.Solves f (P.Crash s)) := by
  rw [partial_lock hf, partial_lock hf, Protocol.consensus_iff hn,
      (Protocol.equivocation_cost hn).2, Protocol.crash_consensus_iff hn]
  omega

/-- A globally visible write-once record for each verifier and decision.
The record stores the accepted value. Empty entries model silence. -/
def logged {n : Nat} (book : Fin n → Option Nat) (i : Fin n) (v : Nat) : Bool :=
  decide (book i = some v)

/-- A single record per identity and decision gives precisely the non-equivocating
ballots. No signature or network assumption constructs such a record here. -/
theorem log_iff {n : Nat} (votes : Fin n → Nat → Bool) :
    (∃ book, votes = logged book) ↔ SingleVote votes (fun _ => false) := by
  classical
  constructor
  · rintro ⟨book, rfl⟩ i _ v w hv hw
    exact Option.some.inj ((of_decide_eq_true hv).symm.trans (of_decide_eq_true hw))
  · intro single
    let book := fun i => if h : ∃ v, votes i v = true then some h.choose else none
    refine ⟨book, ?_⟩
    funext i v
    by_cases h : ∃ x, votes i x = true
    · by_cases e : v = h.choose
      · simp [logged, book, h, e, h.choose_spec]
      · have nope : votes i v ≠ true := fun yes => e (single i rfl _ _ yes h.choose_spec)
        simp [logged, book, h, Ne.symm e, Bool.eq_false_iff.2 nope]
    · have nope : votes i v ≠ true := fun yes => h ⟨v, yes⟩
      simp [logged, book, h, Bool.eq_false_iff.2 nope]

end Transfer.Verifiers
