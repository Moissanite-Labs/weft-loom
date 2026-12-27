import Transfer.Source.CertificateSuite

open MechanismConsensus
namespace Transfer.Slots

variable {n k : Nat}

/-- On the full value domain an efficient pivot router must sometimes retain money.
The no-deficit conclusion alone would allow every invoice to sum to zero. -/
theorem positive_budget (hn : 2 ≤ n) {pick : Bids n (k + 2) → Fin (k + 2)}
    (he : (clarke pick).Efficient Nonneg) :
    (clarke pick).Truthful Nonneg ∧
    (∀ b, 0 ≤ sum ((clarke pick).pay b)) ∧
    ∃ b, All Nonneg b ∧ 0 < sum ((clarke pick).pay b) := by
  have truth := groves_truthful he (clarke_groves pick)
  refine ⟨truth, clarke_no_deficit pick, Classical.byContradiction fun no => ?_⟩
  apply no_balanced_mechanism hn (clarke pick)
  refine ⟨he, truth, fun b hb => ?_⟩
  have h := clarke_no_deficit pick b
  have weak : ¬ 0 < sum ((clarke pick).pay b) := fun x => no ⟨b, hb, x⟩
  grind

/-- If the slot assignment is unchanged, a unilateral report changes utility
only through the agent's share of the change in total revenue. -/
theorem same_route_gain {pick : Bids n (k + 1) → Fin (k + 1)} (s : Fin n → Rat)
    (b : Bids n (k + 1)) (i : Fin n) (r : Value (k + 1)) (same : pick (update b i r) = pick b) :
    (rebated pick s).utility (b i) (update b i r) i - (rebated pick s).utility (b i) b i =
      s i * (sum ((clarke pick).pay (update b i r)) - sum ((clarke pick).pay b)) := by
  have own : (clarke pick).pay (update b i r) i = (clarke pick).pay b i := by
    simp only [clarke, same, funext (rivals_update b i r)]
  simp only [Mechanism.utility, rebated, same, own]
  grind

/-- The single-slot rule is truthful before sharing and rewards
a false losing bid by half a unit after a balanced equal return. -/
theorem two_requests {pick : Bids 2 2 → Fin 2} (he : (clarke pick).Efficient Nonneg) :
    (clarke pick).Truthful Nonneg ∧ (rebated pick auctionRebate.shares.get).Balanced Nonneg ∧
    (rebated pick auctionRebate.shares.get).utility (auctionRebate.values.bids 1) auctionRebate.reports 1 -
    (rebated pick auctionRebate.shares.get).utility (auctionRebate.values.bids 1) auctionRebate.values.bids 1
      = 1 / 2 := by
  refine ⟨clarke_truthful he, (auctionRebate.sound (by decide +kernel)).balanced pick, ?_⟩
  rw [equal_rebate_gain he]
  grind

/-- Each losing request gains two units jointly. No alternative report
by that same request alone can even strictly improve its utility. -/
theorem joint_only {pick : Bids 3 2 → Fin 2} (he : (clarke pick).Efficient Nonneg)
    (i : Fin 3) (hi : i ≠ 0) :
    let b := losersTogether.values.bids
    let c := losersTogether.reports.bids
    (∀ r, Nonneg r → (clarke pick).utility (b i) (update b i r) i ≤ (clarke pick).utility (b i) b i) ∧
    (clarke pick).utility (b i) c i - (clarke pick).utility (b i) b i = 2 := by
  have hb : All Nonneg losersTogether.values.bids := by unfold All Nonneg; decide +kernel
  have hc : All Nonneg losersTogether.reports.bids := by unfold All Nonneg; decide +kernel
  have e : pick losersTogether.values.bids = 1 :=
    Best.picked (by decide +kernel) he hb
  have d : pick losersTogether.reports.bids = 0 :=
    Best.picked (by decide +kernel) he hc
  refine ⟨clarke_truthful he _ hb i, ?_⟩
  simp only [Mechanism.utility, clarke, e, d]
  revert i
  decide +kernel

/-- Three requests for one slot, with a single positive value per row. -/
def exclusive (v : Fin 3 → Rat) : Bids 3 3 := fun i x => if i = x then v i else 0

def payBid (pick : Bids 3 3 → Fin 3) : Mechanism 3 3 where
  pick := pick
  pay b i := b i (pick b)

/-- With bids 2,5,1 the winner can save one unit at first price.
The first loser can recover twice its share by bidding four under a rebate.
All three allocations coincide, independently of tie policy. -/
theorem same_winner {pick : Bids 3 3 → Fin 3} (he : (clarke pick).Efficient Nonneg)
    (s : Fin 3 → Rat) :
    let b := exclusive #v[2,5,1].get
    let lose := update b 0 #v[4,0,0].get
    let shade := update b 1 #v[0,4,0].get
    pick b = 1 ∧ pick lose = 1 ∧ pick shade = 1 ∧
    (payBid pick).utility (b 1) shade 1 - (payBid pick).utility (b 1) b 1 = 1 ∧
    (rebated pick s).utility (b 0) lose 0 - (rebated pick s).utility (b 0) b 0 = s 0 * 2 := by
  intro b lose shade
  have hb : pick b = 1 := Best.picked (by decide +kernel) he (by unfold All Nonneg; decide +kernel)
  have hl : pick lose = 1 := Best.picked (by decide +kernel) he (by unfold All Nonneg; decide +kernel)
  have hw : pick shade = 1 := Best.picked (by decide +kernel) he (by unfold All Nonneg; decide +kernel)
  refine ⟨hb, hl, hw, ?_, ?_⟩
  · simp only [payBid, Mechanism.utility, hb, hw]
    decide +kernel
  · have eq : pick lose = pick b := hl.trans hb.symm
    rw [same_route_gain s b 0 _ eq]
    change s 0 * (sum ((clarke pick).pay lose) - sum ((clarke pick).pay b)) = _
    congr 1
    simp only [clarke, hl, hb]
    decide +kernel

end Transfer.Slots
