import Transfer.Source.CertificateSuite

open MechanismConsensus
namespace Transfer.Dispatch

variable {m n : Nat} {I : Market m n}

/-- A receiver's vulnerability can be detected with just two runs.
There is no need to enumerate stable matchings or possible false lists. -/
theorem two_runs (h : I.Proper) (r : Fin n) :
    (∃ l, ∃ hl : l.Nodup, rank (I.right r)
        (((I.changeRight r l).accept (Market.changeRight_proper h r hl)).right r) <
        rank (I.right r) ((I.accept h).right r)) ↔
    (I.acceptRight h).right r ≠ (I.accept h).right r := by
  rw [Market.receiver_gain_iff h]
  constructor
  · rintro ⟨μ, hs, diff⟩ eq
    have best := Market.acceptRight_best h hs r
    rw [eq] at best
    exact Nat.not_lt_of_le best (Market.accept_strictly_worst h hs diff)
  · exact fun diff => ⟨_, Market.acceptRight_stable h, diff⟩

/-- Changing the proposing side cannot change the number of occupied workers.
Each task weakly prefers to propose among the two dispatches. -/
theorem capacity_and_rank (h : I.Proper) :
    count (fun r => ((I.accept h).right r).isSome) =
      count (fun r => ((I.acceptRight h).right r).isSome) ∧
    ∀ p, rank (I.left p) ((I.accept h).left p) ≤ rank (I.left p) ((I.acceptRight h).left p) := by
  have hs := Market.acceptRight_stable h
  exact ⟨count_congr (Market.matched_invariant h (Market.accept_stable h) hs).2, Market.accept_best h hs⟩

/-- Greedy dispatch visits rank zero first, breaking ties by task index.
Skip an edge if either endpoint is taken or the worker refuses the task. -/
def greedy (J : Market m n) : Fin m → Option (Fin n) :=
  (List.range n).foldl (fun assigned k =>
    (List.finRange m).foldl (fun a p =>
      match (J.left p)[k]? with
      | none => a
      | some r => if a p = none ∧ p ∈ J.right r ∧ (∀ t, a t ≠ some r)
          then update a p (some r) else a) assigned) (fun _ => none)

def congested : Market 2 2 := ⟨fun _ => [0,1], fun _ => [1,0]⟩

/-- Both slots are occupied under both methods. Task 1 and worker 0
would leave their greedy partners for one another. -/
theorem full_but_blocked :
    let J := congested
    ∃ h : OneToOne (greedy J), ∃ hp : J.Proper,
      (∀ p, (greedy J p).isSome ∧ ((J.accept hp).left p).isSome) ∧
      J.Blocks (Matching.ofLeft (greedy J) h) 1 0 ∧ J.Stable (J.accept hp) := by
  refine ⟨by decide +kernel, by decide +kernel, ?_, ?_, Market.accept_stable _⟩ <;> decide +kernel

end Transfer.Dispatch
