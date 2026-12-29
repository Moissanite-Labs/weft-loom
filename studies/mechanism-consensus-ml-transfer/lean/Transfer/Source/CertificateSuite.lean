import Transfer.Source.Manipulation
import Transfer.Source.Suite.Voting
import Transfer.Source.Suite.Payments
import Transfer.Source.Suite.Matching
import Transfer.Source.Suite.Consensus
/-
The certificate suite. The four imported files prove the verdict on every stored input: genuine, tampered and
malformed. This file states what some of the genuine certificates say about common claims, most of them as
counterexamples.
-/
namespace MechanismConsensus

/-! ## Voting -/

/-- A majority cycle does not exclude a winner: alternatives 0, 1, 2 beat each other in a circle while
alternative 3 beats all of them. -/
theorem cycle_beside_winner : ∃ P : Profile (Fin 3) (Fin 4),
    CondorcetWinner P 3 ∧ Beats P 0 1 ∧ Beats P 1 2 ∧ Beats P 2 0 := by
  let P : Ballots 3 4 := #v[[3, 0, 1, 2], [3, 1, 2, 0], [3, 2, 0, 1]].get
  have h : ∀ i, IsBallot (P i) := by decide +kernel
  have beats : ∀ a b, 3 < 2 * margin P a b → Beats (orders P h) a b := fun a b hab => by
    unfold Beats; rw [support_orders]; exact hab
  have won : ∀ x, x ≠ 3 → 3 < 2 * margin P 3 x := by decide +kernel
  exact ⟨orders P h, fun x hx => beats _ _ (won x hx), beats _ _ (by decide +kernel),
    beats _ _ (by decide +kernel), beats _ _ (by decide +kernel)⟩

/-! ## Payments -/

/-- Two items and three bidders: 5 for both items together, 3 for the first, 7/2 for the second. Outcome
`x` gives the first item to bidder `x % 3` and the second to bidder `x / 3`. -/
def twoItems : ClarkeCert 3 8 :=
  ⟨#v[#v[5, 0, 0, 0, 0, 0, 0, 0, 0], #v[0, 3, 0, 0, 3, 0, 0, 3, 0], #v[0, 0, 0, 0, 0, 0, 7/2, 7/2, 7/2]],
   7, #v[0, 3/2, 2], 7/2⟩

/-- **The surplus of an auction**: every efficient rule with Clarke payments takes 7/2 from the three bidders. -/
theorem auction_surplus {pick : Bids 3 9 → Fin 9} (he : (clarke pick).Efficient Nonneg) :
    sum ((clarke pick).pay twoItems.values.bids) = 7 / 2 :=
  (twoItems.sound (by decide +kernel)).surplus pick he

def twoBidders : ClarkeCert 2 1 := ⟨#v[#v[5, 0], #v[0, 6]], 1, #v[0, 5], 5⟩
def threeBidders : ClarkeCert 3 1 := ⟨#v[#v[5, 0], #v[0, 6], #v[0, 6]], 1, #v[0, 0, 0], 0⟩

/-- **More bidders can bring in less**: one more bidder, and all payments drop from 5 in total to 0. The first
two bidders value everything as before. -/
theorem third_bidder_ends_revenue :
    (∀ i : Fin 2, threeBidders.values.bids i.castSucc = twoBidders.values.bids i) ∧
    (∀ pick : Bids 2 2 → Fin 2, (clarke pick).Efficient Nonneg →
      sum ((clarke pick).pay twoBidders.values.bids) = 5) ∧
    ∀ pick : Bids 3 2 → Fin 2, (clarke pick).Efficient Nonneg →
      sum ((clarke pick).pay threeBidders.values.bids) = 0 :=
  ⟨fun i => funext fun x => by revert i x; decide +kernel,
    (twoBidders.sound (by decide +kernel)).surplus, (threeBidders.sound (by decide +kernel)).surplus⟩

def auctionRebate : RebateCert 2 1 :=
  ⟨#v[#v[4, 0], #v[0, 2]], #v[1/2, 1/2], 1, #v[0, 3], 0, 0, 1/2⟩

/-- **Sharing the surplus equally rewards a lie**: in an auction with values 4 and 2, the loser gains 1/2 by
bidding 3. -/
theorem equal_rebate_gain {pick : Bids 2 2 → Fin 2} (he : (clarke pick).Efficient Nonneg) :
    (rebated pick auctionRebate.shares.get).utility (auctionRebate.values.bids 1) auctionRebate.reports 1 =
      (rebated pick auctionRebate.shares.get).utility (auctionRebate.values.bids 1) auctionRebate.values.bids 1
        + 1 / 2 :=
  (auctionRebate.sound (by decide +kernel)).gains pick he

def losersTogether : CollusionCert 3 1 :=
  ⟨#v[#v[0, 5], #v[2, 0], #v[2, 0]], #v[#v[0, 5], #v[6, 0], #v[6, 0]], 1, 0⟩

/-- **Truth is dominant for single agents only**: two agents who would lose both gain by exaggerating together. -/
theorem losers_gain_together {pick : Bids 3 2 → Fin 2} (he : (clarke pick).Efficient Nonneg) (i : Fin 3)
    (hi : i ≠ 0) : (clarke pick).utility (losersTogether.values.bids i) losersTogether.values.bids i <
      (clarke pick).utility (losersTogether.values.bids i) losersTogether.reports.bids i :=
  (losersTogether.sound (by decide +kernel)).all_gain pick he i (by revert i; decide +kernel)

def smallAuction : SettledCert 2 2 2 :=
  ⟨#v[#v[1, 0], #v[3, 0]], #v[#v[0, 2], #v[0, 4]], #v[#v[1, 1], #v[0, 1]], #v[#v[-2, -2], #v[0, -2]]⟩

/-- **A small domain can escape**: one item, values 1 or 3 against 2 or 4. Some transfers between the two agents
keep truth dominant, leave nobody worse off and balance the budget, and the item goes to the higher value. -/
theorem small_auction_balances : smallAuction.domain.Strict ∧ ∃ t, smallAuction.domain.Works t :=
  let h := smallAuction.sound (by decide +kernel)
  ⟨h.efficient, _, h.works⟩

def largerAuction : UnbalancedCert 3 3 2 :=
  ⟨#v[#v[0, 0], #v[2, 0], #v[4, 0]], #v[#v[0, 1], #v[0, 3], #v[0, 5]], #v[#v[1, 1, 1], #v[0, 1, 1], #v[0, 0, 1]],
   [(1, .first 1 0 0), (1, .second 0 2 0), (1, .first 0 2 2), (1, .second 2 1 2), (1, .second 2 0 1),
    (1, .first 2 1 0)]⟩

/-- **Three values each are too many**: with values 0, 2, 4 against 1, 3, 5 no efficient rule has balanced
transfers that keep truth dominant, even if agents may be forced to take part. -/
theorem larger_auction_fails (pick : Fin 3 → Fin 3 → Fin 2)
    (he : ∀ x y z, largerAuction.domain.first x z + largerAuction.domain.second y z ≤
      largerAuction.domain.first x (pick x y) + largerAuction.domain.second y (pick x y)) :
    ¬ ∃ t, Domain.Honest ⟨largerAuction.domain.first, largerAuction.domain.second, pick⟩ t :=
  (largerAuction.sound (by decide +kernel)).truth_alone (by decide +kernel) pick he

/-! ## Matching -/

def completeLists : ReceiverCert 3 3 :=
  ⟨⟨#v[[0, 1, 2], [0, 1, 2], [1, 0, 2]], #v[[2, 0, 1], [0, 2, 1], [0, 1, 2]]⟩, 0, [2, 1, 0], some 0, some 2⟩

/-- **A receiver can gain without shortening the list**: with three agents on each side and complete lists,
receiver 0 swaps the last two names and gets proposer 2 instead of proposer 0. -/
theorem complete_list_gain : (∀ p, IsBallot (completeLists.lists.market.left p)) ∧
    (∀ r, IsBallot (completeLists.lists.market.right r)) ∧ IsBallot completeLists.lie ∧ completeLists.Claim :=
  ⟨by decide +kernel, by decide +kernel, by decide +kernel, completeLists.sound (by decide +kernel)⟩

/-! ## Consensus -/

/-- **A quorum of 2f + 1 is right only at n = 3f + 1**: with one more node, two different values can both
collect `2f + 1` votes although at most `f` nodes lie. -/
theorem fixed_quorum_unsafe {n f : Nat} (h : 3 * f + 2 ≤ n) :
    ∃ (votes : Fin n → Nat → Bool) (F : Fin n → Bool) (v w : Nat), count F ≤ f ∧ SingleVote votes F ∧
      Committed (2 * f + 1) votes v ∧ Committed (2 * f + 1) votes w ∧ v ≠ w :=
  (conflict_iff (by omega)).2 (by omega)

/-- **Agreement alone is free of any wall**: a protocol that ignores its input decides the same everywhere,
whatever faulty nodes do. Validity is what needs `n >= 3f + 1`. -/
theorem agreement_alone (n : Nat) : ∃ P : Protocol n, ∀ (F input : Fin n → Bool) (attack : P.Attack),
    (∀ i, ∃ b, P.Decides F input attack i b) ∧
    ∀ i j b c, P.Decides F input attack i b → P.Decides F input attack j c → b = c := by
  refine ⟨⟨Unit, Unit, fun _ _ => (), fun _ _ _ _ => (), fun _ _ s _ => s, fun _ _ _ => some true⟩,
    fun F input attack => ⟨fun i => ⟨true, ?_⟩, ?_⟩⟩
  · exact ⟨0, rfl, fun s hs => absurd hs (Nat.not_lt_zero s)⟩
  · rintro i j b c ⟨_, hb, _⟩ ⟨_, hc, _⟩
    exact (Option.some.inj hb).symm.trans (Option.some.inj hc)

end MechanismConsensus
