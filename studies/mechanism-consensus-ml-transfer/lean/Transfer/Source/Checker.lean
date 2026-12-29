import Transfer.Source.Balance
import Transfer.Source.Crash
import Transfer.Source.King
import Transfer.Source.Quorum
import Transfer.Source.SmallMarkets
/-
Certificates as plain data, checkers that list every fault, and soundness: an empty fault list implies
the mathematical claim.
-/
namespace MechanismConsensus

/-- Faults a checker can report. -/
inductive Tag where
  | notBallot | cycleShort | notBeaten | evenElectorate | notPeaked | notMedian | groupDiffers | lieNotBallot
  | honestMismatch | gainedMismatch | notProfitable | pairChanged | scoreNotAbove | scoreNotBelow
  | countMismatch | resultMismatch
  | valueNegative | notEfficient | paymentMismatch | surplusMismatch | shareSum | notBest | notBestAfter
  | gainMismatch | nobodyLies | liarLoses | pickNotBest | weightNegative | notCancelled | notNegative
  | lyingPays | staysAway
  | orderWrong | deficitMismatch
  | duplicateEntry | roundsMismatch | partnerMismatch | notMatching | notBlocking | notStable
  | joinMismatch | meetMismatch | lieDuplicate | notUnique
  | notLive | notSafe | overlapMismatch | verdictMismatch | notQuorum | tooManyFaulty | honestShared
  | blockTooLarge | blockEmpty | faultyWitness | noViolation | nodesTooFew
  deriving DecidableEq, Repr

/-- Report `t` unless `b` holds. -/
def need (b : Bool) (t : Tag) : List Tag := if b then [] else [t]

theorem need_nil {b : Bool} {t : Tag} : need b t = [] ↔ b = true := by cases b <;> simp [need]

/-! ## Voting -/

/-- Number of ballots with `a` before `b`. -/
def margin {n m : Nat} (P : Ballots n m) (a b : Fin m) : Nat := count fun i => decide (Above (P i) a b)

theorem support_orders {n m : Nat} (P : Ballots n m) (h : ∀ i, IsBallot (P i)) (a b : Fin m) :
    support (orders P h) a b = margin P a b := count_congr fun _ => decide_eq_decide.2 Iff.rfl

/-- A majority cycle: each listed alternative beats the next one, and the last beats the first. -/
structure CycleCert (n m : Nat) where
  ballots : Vector (List (Fin m)) n
  cycle : List (Fin m)

namespace CycleCert
variable {n m : Nat} (c : CycleCert n m)

/-- Neighbors in the cycle. -/
def steps : List (Fin m × Fin m) := c.cycle.zip (c.cycle.tail ++ c.cycle.head?.toList)

def faults : List Tag :=
  need (decide (∀ i, IsBallot (c.ballots.get i))) .notBallot ++
  need (decide (0 < c.cycle.length)) .cycleShort ++
  need (c.steps.all fun s => decide (n < 2 * margin c.ballots.get s.1 s.2)) .notBeaten

structure Claim : Prop where
  valid : ∀ i, IsBallot (c.ballots.get i)
  beats : ∀ s ∈ c.steps, Beats (orders c.ballots.get valid) s.1 s.2
  no_winner : ∀ w ∈ c.cycle, ¬ CondorcetWinner (orders c.ballots.get valid) w
  no_order : ¬ ∃ r : Order (Fin m), ∀ a b, Beats (orders c.ballots.get valid) a b → r.lt a b

theorem around {A : Type} (R : A → A → Prop) (trans : ∀ {a b c}, R a b → R b c → R a c) (b : A) :
    ∀ (t : List A) (a : A), (∀ s ∈ (a :: t).zip (t ++ [b]), R s.1 s.2) → R a b
  | [], a, h => h (a, b) (by simp)
  | x :: t, a, h => trans (h (a, x) (by simp))
      (around R trans b t x fun s hs => h s (by simp only [List.cons_append, List.zip_cons_cons]; exact List.mem_cons_of_mem _ hs))

theorem before {A : Type} (b : A) : ∀ (t : List A) (a w : A), w ∈ t ++ [b] →
    ∃ u, (u, w) ∈ (a :: t).zip (t ++ [b])
  | [], a, w, h => ⟨a, by simp at h; simp [h]⟩
  | x :: t, a, w, h => by
    simp only [List.cons_append, List.mem_cons] at h
    rcases h with rfl | h
    · exact ⟨a, by simp⟩
    · obtain ⟨u, hu⟩ := before b t x w h
      exact ⟨u, by simp only [List.cons_append, List.zip_cons_cons]; exact List.mem_cons_of_mem _ hu⟩

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, List.all_eq_true] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  have hb : ∀ s ∈ c.steps, Beats (orders c.ballots.get h1) s.1 s.2 := fun s hs => by
    unfold Beats; rw [support_orders]; exact h3 s hs
  obtain ⟨a, t, ht⟩ : ∃ a t, c.cycle = a :: t := by
    cases hc : c.cycle with
    | nil => rw [hc] at h2; simp at h2
    | cons a t => exact ⟨a, t, rfl⟩
  have hs : c.steps = (a :: t).zip (t ++ [a]) := by simp [steps, ht]
  refine ⟨h1, hb, ?_, ?_⟩
  · intro w hw hwin
    rw [ht] at hw
    have hw' : w ∈ t ++ [a] := by simpa [or_comm] using hw
    obtain ⟨u, hu⟩ := before a t a w hw'
    have h4 := hb (u, w) (hs ▸ hu)
    exact h4.asymm (hwin u h4.ne)
  · rintro ⟨r, hr⟩
    exact r.irrefl a (around r.lt r.trans a t a fun s h => hr _ _ (hb s (hs ▸ h)))

end CycleCert

/-- Single-peaked ballots on a line and the median peak. -/
structure PeakedCert (n m : Nat) where
  ballots : Vector (List (Fin m)) n
  peaks : Vector (Fin m) n
  winner : Fin m

namespace PeakedCert
variable {n m : Nat} (c : PeakedCert n m)

def faults : List Tag :=
  need (decide (∀ i, IsBallot (c.ballots.get i))) .notBallot ++
  need (decide (n % 2 = 1)) .evenElectorate ++
  need (decide (∀ i x y, (c.peaks.get i ≤ x ∧ x < y ∨ y < x ∧ x ≤ c.peaks.get i) →
    Above (c.ballots.get i) x y)) .notPeaked ++
  need (decide (Median c.peaks.get c.winner)) .notMedian

structure Claim : Prop where
  valid : ∀ i, IsBallot (c.ballots.get i)
  peaked : ∀ i, SinglePeaked (orders c.ballots.get valid i) (c.peaks.get i)
  wins : CondorcetWinner (orders c.ballots.get valid) c.winner
  order : ∃ r : Order (Fin m), ∀ a b, r.lt a b ↔ Beats (orders c.ballots.get valid) a b
  honest : ∀ i q w, Median (update c.peaks.get i q) w → ¬ Above (c.ballots.get i) w c.winner

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  have hp : ∀ i, SinglePeaked (orders c.ballots.get h1 i) (c.peaks.get i) := fun i =>
    ⟨fun x y hx hy => h3 i x y (Or.inl ⟨hx, hy⟩), fun x y hy hx => h3 i x y (Or.inr ⟨hy, hx⟩)⟩
  exact ⟨h1, hp, median_wins hp h4, black h2 hp, fun i q w hw => median_strategyProof i (hp i) q h4 hw⟩

end PeakedCert

/-- Voters with the same true ballot who gain by submitting the same false one. -/
structure ManipulationCert (n m : Nat) where
  rule : Rule
  ballots : Vector (List (Fin m)) n
  group : List (Fin n)
  truth : List (Fin m)
  lie : List (Fin m)
  honest : Fin m
  gained : Fin m

namespace ManipulationCert
variable {n m : Nat} (c : ManipulationCert n m)

def faults : List Tag :=
  need (decide (∀ i, IsBallot (c.ballots.get i))) .notBallot ++
  need (decide (IsBallot c.truth ∧ ∀ i ∈ c.group, c.ballots.get i = c.truth)) .groupDiffers ++
  need (decide (IsBallot c.lie)) .lieNotBallot ++
  need (decide (c.rule.outcome c.ballots.get = some c.honest)) .honestMismatch ++
  need (decide (c.rule.outcome (submit c.ballots.get c.group c.lie) = some c.gained)) .gainedMismatch ++
  need (decide (Above c.truth c.gained c.honest)) .notProfitable

structure Claim : Prop where
  honest : c.rule.outcome c.ballots.get = some c.honest
  gained : c.rule.outcome (submit c.ballots.get c.group c.lie) = some c.gained
  better : ∀ i ∈ c.group, Above (c.ballots.get i) c.gained c.honest
  manipulable : ∀ f : Choice n (Fin m), c.rule.Governs f → ¬ StrategyProof f

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨h1, h2, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩ := h
  exact ⟨h5, h6, fun i hi => by rw [h3 i hi]; exact h7,
    fun f hf => hf.manipulable h1 h2 h3 h4 h5 h6 h7⟩

end ManipulationCert

/-- Two profiles in which every voter ranks `a` and `b` the same way, but the Borda points do not. -/
structure ReversalCert (n m : Nat) where
  before : Vector (List (Fin m)) n
  after : Vector (List (Fin m)) n
  a : Fin m
  b : Fin m

namespace ReversalCert
variable {n m : Nat} (c : ReversalCert n m)

def faults : List Tag :=
  need (decide (∀ i, IsBallot (c.before.get i) ∧ IsBallot (c.after.get i))) .notBallot ++
  need (decide (∀ i, Above (c.before.get i) c.a c.b ↔ Above (c.after.get i) c.a c.b)) .pairChanged ++
  need (decide (borda c.before.get c.b < borda c.before.get c.a)) .scoreNotAbove ++
  need (decide (borda c.after.get c.a < borda c.after.get c.b)) .scoreNotBelow

structure Claim : Prop where
  same : ∀ i, Above (c.before.get i) c.a c.b ↔ Above (c.after.get i) c.a c.b
  flips : ∀ F : Welfare (Fin n) (Fin m), BordaWelfare F → ¬ Independent F

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  refine ⟨h2, fun F hF hI => ?_⟩
  have h5 := hF c.before.get (fun i => (h1 i).1) _ _ h3
  have h6 := hF c.after.get (fun i => (h1 i).2) _ _ h4
  exact Order.asymm _ h6 ((hI _ _ c.a c.b fun i => h2 i).1 h5)

end ReversalCert

/-- The result of a vote on one motion. -/
structure TallyCert where
  votes : List Vote
  favor : Nat
  against : Nat
  result : Vote

namespace TallyCert
variable (c : TallyCert)

def faults : List Tag :=
  need (decide (c.votes.count .favor = c.favor ∧ c.votes.count .against = c.against)) .countMismatch ++
  need (decide (Vote.majority c.votes = c.result)) .resultMismatch

structure Claim : Prop where
  forced : ∀ f, Vote.Fair c.votes.length f → f c.votes = c.result
  honest : ∀ s t v w, c.votes = s ++ v :: t → ¬ Vote.Prefers v (Vote.majority (s ++ w :: t)) c.result

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  refine ⟨fun f hf => by rw [← h.2]; exact Vote.may hf _ rfl, fun s t v w e => ?_⟩
  rw [← h.2, e]; exact Vote.majority_strategyProof s t v w

end TallyCert

/-! ## Payments -/

abbrev Row (k : Nat) := Vector Rat k
abbrev Table (n k : Nat) := Vector (Row k) n

def Table.bids {n k : Nat} (t : Table n k) : Bids n k := fun i x => (t.get i).get x

/-- `x` is the only outcome of largest total value. -/
def Best {n k : Nat} (b : Bids n k) (x : Fin k) : Prop := ∀ y, y ≠ x → welfare b y < welfare b x

instance {n k : Nat} (b : Bids n k) (x : Fin k) : Decidable (Best b x) := by unfold Best; infer_instance

theorem Best.picked {n k : Nat} {b : Bids n k} {x : Fin k} (h : Best b x) {M : Mechanism n k}
    (he : M.Efficient Nonneg) (hb : All Nonneg b) : M.pick b = x := by
  apply Classical.byContradiction
  intro hne
  exact Rat.not_lt.2 (he b hb x) (h _ hne)

/-- What agent `i` pays under the Clarke rule if `x` is picked. -/
def clarkePay {n k : Nat} (b : Bids n (k + 1)) (x : Fin (k + 1)) (i : Fin n) : Rat :=
  top (rivals b i) - rivals b i x

/-- Clarke payments for one list of values. -/
structure ClarkeCert (n k : Nat) where
  values : Table n (k + 1)
  pick : Fin (k + 1)
  payments : Row n
  surplus : Rat

namespace ClarkeCert
variable {n k : Nat} (c : ClarkeCert n k)

def faults : List Tag :=
  need (decide (∀ i x, 0 ≤ c.values.bids i x)) .valueNegative ++
  need (decide (Best c.values.bids c.pick)) .notEfficient ++
  need (decide (∀ i, clarkePay c.values.bids c.pick i = c.payments.get i)) .paymentMismatch ++
  need (decide (sum c.payments.get = c.surplus)) .surplusMismatch

/-- The claim covers every efficient mechanism with Clarke payments. -/
structure Claim : Prop where
  pick : ∀ pick, (clarke pick).Efficient Nonneg → pick c.values.bids = c.pick
  pays : ∀ pick, (clarke pick).Efficient Nonneg → ∀ i, (clarke pick).pay c.values.bids i = c.payments.get i
  surplus : ∀ pick, (clarke pick).Efficient Nonneg → sum ((clarke pick).pay c.values.bids) = c.surplus
  no_deficit : 0 ≤ c.surplus ∧ ∀ i, 0 ≤ c.payments.get i
  rational : ∀ i, c.payments.get i ≤ c.values.bids i c.pick
  truthful : ∀ pick, (clarke pick).Efficient Nonneg → ∀ i r, Nonneg r →
    (clarke pick).utility (c.values.bids i) (update c.values.bids i r) i ≤
      c.values.bids i c.pick - c.payments.get i

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  have hb : All Nonneg c.values.bids := h1
  have pick : ∀ pick, (clarke pick).Efficient Nonneg → pick c.values.bids = c.pick := fun _ he =>
    h2.picked he hb
  have pays : ∀ pick, (clarke pick).Efficient Nonneg → ∀ i,
      (clarke pick).pay c.values.bids i = c.payments.get i := fun p he i => by
    rw [← h3 i]; simp only [clarke, clarkePay, pick p he]
  obtain ⟨p, hp⟩ := exists_efficient n k
  have he : (clarke p).Efficient Nonneg := fun b _ => hp b
  refine ⟨pick, pays, fun p he => ?_, ⟨?_, fun i => ?_⟩, fun i => ?_, fun p he i r hr => ?_⟩
  · rw [← h4]; exact sum_congr (pays p he)
  · rw [← h4, ← sum_congr (pays p he)]; exact clarke_no_deficit p _
  · rw [← pays p he]; exact clarke_pay_nonneg p _ i
  · have := clarke_rational he _ hb i
    simp only [Mechanism.utility, pays p he i, show (clarke p).pick c.values.bids = c.pick from pick p he] at this
    grind
  · have := clarke_truthful he _ hb i r hr
    simp only [Mechanism.utility, pays p he i, show (clarke p).pick c.values.bids = c.pick from pick p he] at this ⊢
    exact this

end ClarkeCert

/-- Giving the Clarke surplus back in fixed shares: a profitable false report. -/
structure RebateCert (n k : Nat) where
  values : Table n (k + 1)
  shares : Row n
  agent : Fin n
  lie : Row (k + 1)
  honest : Fin (k + 1)
  after : Fin (k + 1)
  gain : Rat

namespace RebateCert
variable {n k : Nat} (c : RebateCert n k)

/-- All reports after the lie. -/
def reports : Bids n (k + 1) := update c.values.bids c.agent c.lie.get

/-- Net benefit of the agent if the reports are `b` and `x` is picked. -/
def net (b : Bids n (k + 1)) (x : Fin (k + 1)) : Rat :=
  c.values.bids c.agent x - (clarkePay b x c.agent - c.shares.get c.agent * sum (clarkePay b x))

def faults : List Tag :=
  need (decide ((∀ i x, 0 ≤ c.values.bids i x) ∧ ∀ x, 0 ≤ c.lie.get x)) .valueNegative ++
  need (decide (sum c.shares.get = 1)) .shareSum ++
  need (decide (Best c.values.bids c.honest)) .notBest ++
  need (decide (Best c.reports c.after)) .notBestAfter ++
  need (decide (c.net c.reports c.after - c.net c.values.bids c.honest = c.gain)) .gainMismatch ++
  need (decide (0 < c.gain)) .notProfitable

structure Claim : Prop where
  balanced : ∀ pick : Bids n (k + 1) → Fin (k + 1), (rebated pick c.shares.get).Balanced Nonneg
  gains : ∀ pick, (clarke pick).Efficient Nonneg →
    (rebated pick c.shares.get).utility (c.values.bids c.agent) c.reports c.agent =
      (rebated pick c.shares.get).utility (c.values.bids c.agent) c.values.bids c.agent + c.gain
  not_truthful : ∀ pick : Bids n (k + 1) → Fin (k + 1), (clarke pick).Efficient Nonneg →
    ¬ (rebated pick c.shares.get).Truthful Nonneg

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩ := h
  have hb : All Nonneg c.values.bids := h1.1
  have hr : All Nonneg c.reports := update_all hb _ h1.2
  have gains : ∀ pick, (clarke pick).Efficient Nonneg →
      (rebated pick c.shares.get).utility (c.values.bids c.agent) c.reports c.agent =
        (rebated pick c.shares.get).utility (c.values.bids c.agent) c.values.bids c.agent + c.gain := by
    intro pick he
    have e1 : pick c.values.bids = c.honest := h3.picked he hb
    have e2 : pick c.reports = c.after := h4.picked he hr
    have p1 : (clarke pick).pay c.values.bids = clarkePay c.values.bids c.honest := by
      funext i; simp only [clarke, clarkePay, e1]
    have p2 : (clarke pick).pay c.reports = clarkePay c.reports c.after := by
      funext i; simp only [clarke, clarkePay, e2]
    simp only [Mechanism.utility, rebated, e1, e2, p1, p2]
    rw [← h5]; simp only [net]; grind
  refine ⟨fun pick b _ => rebated_balanced pick h2 b, gains, fun pick he ht => ?_⟩
  have h7 := ht _ hb c.agent c.lie.get h1.2
  have h8 := gains pick he
  simp only [reports] at h8
  rw [h8] at h7
  grind

end RebateCert

/-- Agents who lie together under the Clarke rule. -/
structure CollusionCert (n k : Nat) where
  values : Table n (k + 1)
  reports : Table n (k + 1)
  honest : Fin (k + 1)
  after : Fin (k + 1)

namespace CollusionCert
variable {n k : Nat} (c : CollusionCert n k)

def faults : List Tag :=
  need (decide (∀ i x, 0 ≤ c.values.bids i x ∧ 0 ≤ c.reports.bids i x)) .valueNegative ++
  need (decide (Best c.values.bids c.honest)) .notBest ++
  need (decide (Best c.reports.bids c.after)) .notBestAfter ++
  need (decide (∃ i, c.reports.get i ≠ c.values.get i)) .nobodyLies ++
  need (decide (∀ i, c.reports.get i ≠ c.values.get i →
    c.values.bids i c.honest - clarkePay c.values.bids c.honest i <
      c.values.bids i c.after - clarkePay c.reports.bids c.after i)) .liarLoses

structure Claim : Prop where
  liars : ∃ i, c.reports.get i ≠ c.values.get i
  all_gain : ∀ pick, (clarke pick).Efficient Nonneg → ∀ i, c.reports.get i ≠ c.values.get i →
    (clarke pick).utility (c.values.bids i) c.values.bids i <
      (clarke pick).utility (c.values.bids i) c.reports.bids i

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  refine ⟨h4, fun pick he i hi => ?_⟩
  have e1 : pick c.values.bids = c.honest := h2.picked he fun i x => (h1 i x).1
  have e2 : pick c.reports.bids = c.after := h3.picked he fun i x => (h1 i x).2
  have := h5 i hi
  simp only [Mechanism.utility, clarke, e1, e2]
  simpa only [clarkePay] using this

end CollusionCert

/-- Weighted conditions that add up to a contradiction. -/
structure UnbalancedCert (p q k : Nat) where
  first : Vector (Row k) p
  second : Vector (Row k) q
  pick : Vector (Vector (Fin k) q) p
  weights : List (Rat × Domain.Step p q)

namespace UnbalancedCert
variable {p q k : Nat} (c : UnbalancedCert p q k)

def domain : Domain p q k := ⟨fun x => (c.first.get x).get, fun y => (c.second.get y).get,
  fun x y => (c.pick.get x).get y⟩

def faults : List Tag :=
  need (decide (∀ x y z, z ≠ c.domain.pick x y → c.domain.first x z + c.domain.second y z <
    c.domain.first x (c.domain.pick x y) + c.domain.second y (c.domain.pick x y))) .pickNotBest ++
  need (c.weights.all fun s => decide (0 ≤ s.1)) .weightNegative ++
  need (decide (∀ x y, Domain.coefficientSum c.weights x y = 0)) .notCancelled ++
  need (decide (c.domain.constantSum c.weights < 0)) .notNegative

/-- No efficient outcome rule has balanced transfers that keep truth dominant and nobody worse off. -/
structure Claim : Prop where
  impossible : ∀ pick : Fin p → Fin q → Fin k,
    (∀ x y z, c.domain.first x z + c.domain.second y z ≤
      c.domain.first x (pick x y) + c.domain.second y (pick x y)) →
    ¬ ∃ t, Domain.Works ⟨c.domain.first, c.domain.second, pick⟩ t
  truth_alone : (∀ s ∈ c.weights, s.2.joins = false) → ∀ pick : Fin p → Fin q → Fin k,
    (∀ x y z, c.domain.first x z + c.domain.second y z ≤
      c.domain.first x (pick x y) + c.domain.second y (pick x y)) →
    ¬ ∃ t, Domain.Honest ⟨c.domain.first, c.domain.second, pick⟩ t

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, List.all_eq_true] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  exact ⟨fun pick he => c.domain.no_efficient_transfer h1 c.weights h2 h3 h4 pick he,
    fun hj pick he => c.domain.no_efficient_honest_transfer h1 c.weights h2 h3 h4 hj pick he⟩

end UnbalancedCert

/-- Balanced transfers that keep truth dominant and leave nobody worse off. -/
structure SettledCert (p q k : Nat) where
  first : Vector (Row k) p
  second : Vector (Row k) q
  pick : Vector (Vector (Fin k) q) p
  transfers : Vector (Row q) p

namespace SettledCert
variable {p q k : Nat} (c : SettledCert p q k)

def domain : Domain p q k := ⟨fun x => (c.first.get x).get, fun y => (c.second.get y).get,
  fun x y => (c.pick.get x).get y⟩

def transfer (x : Fin p) (y : Fin q) : Rat := (c.transfers.get x).get y

def faults : List Tag :=
  need (decide (∀ x y z, z ≠ c.domain.pick x y → c.domain.first x z + c.domain.second y z <
    c.domain.first x (c.domain.pick x y) + c.domain.second y (c.domain.pick x y))) .pickNotBest ++
  need (decide ((∀ x x' y, c.domain.first x (c.domain.pick x' y) - c.transfer x' y ≤
      c.domain.first x (c.domain.pick x y) - c.transfer x y) ∧
    ∀ x y y', c.domain.second y (c.domain.pick x y') + c.transfer x y' ≤
      c.domain.second y (c.domain.pick x y) + c.transfer x y)) .lyingPays ++
  need (decide (∀ x y, 0 ≤ c.domain.first x (c.domain.pick x y) - c.transfer x y ∧
    0 ≤ c.domain.second y (c.domain.pick x y) + c.transfer x y)) .staysAway

structure Claim : Prop where
  efficient : c.domain.Strict
  works : c.domain.Works c.transfer

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2, h3⟩, h4⟩ := h
  exact ⟨h1, ⟨⟨h2, h3⟩, fun x y => (h4 x y).1, fun x y => (h4 x y).2⟩⟩

end SettledCert

/-- Two buyer values and two seller costs that overlap. -/
structure TradeCert where
  valueLow : Rat
  valueHigh : Rat
  costLow : Rat
  costHigh : Rat
  deficit : Rat

namespace TradeCert
variable (c : TradeCert)

def value (high : Bool) : Rat := if high then c.valueHigh else c.valueLow
def cost (high : Bool) : Rat := if high then c.costHigh else c.costLow

def faults : List Tag :=
  need (decide (c.costLow < c.valueLow ∧ c.valueLow < c.costHigh ∧ c.costHigh < c.valueHigh)) .orderWrong ++
  need (decide (c.costHigh - c.valueLow = c.deficit)) .deficitMismatch

structure Claim : Prop where
  least : ∀ M : Trade, M.Sound c.value c.cost → c.deficit ≤ M.gets true false - M.pays true false
  attained : ∃ M : Trade, M.Sound c.value c.cost ∧ M.gets true false - M.pays true false = c.deficit
  unbalanced : ¬ ∃ M : Trade, M.Sound c.value c.cost ∧ ∀ v s, M.pays v s = M.gets v s

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2, h3⟩, h4⟩ := h
  refine ⟨fun M hM => ?_, ?_, ?_⟩
  · rw [← h4]; exact Trade.deficit (value := c.value) (cost := c.cost) h1 h2 h3 hM
  · obtain ⟨M, hM, he, _⟩ := Trade.deficit_attained (value := c.value) (cost := c.cost) h1 h2 h3
    exact ⟨M, hM, by rw [← h4]; exact he⟩
  · rintro ⟨M, hM, hb⟩
    exact Trade.not_balanced (value := c.value) (cost := c.cost) h1 h2 h3 hM hb

end TradeCert

/-! ## Matching markets -/

/-- Partner of proposer `p` after deferred acceptance. -/
def Market.partner {m n : Nat} (I : Market m n) (p : Fin m) : Option (Fin n) := I.target (I.run (m * n)) p

/-- Partner of receiver `r` after deferred acceptance. -/
def Market.partnerRight {m n : Nat} (I : Market m n) (r : Fin n) : Option (Fin m) :=
  (List.finRange m).find? fun p => decide (I.target (I.run (m * n)) p = some r)

/-- No receiver has two proposers. -/
def OneToOne {m n : Nat} (f : Fin m → Option (Fin n)) : Prop :=
  ∀ p q r, f p = some r → f q = some r → p = q

instance {m n : Nat} (f : Fin m → Option (Fin n)) : Decidable (OneToOne f) := by
  unfold OneToOne; infer_instance

/-- The matching given by the partners of the proposers. -/
def Matching.ofLeft {m n : Nat} (f : Fin m → Option (Fin n)) (h : OneToOne f) : Matching m n where
  left := f
  right r := (List.finRange m).find? fun p => decide (f p = some r)
  link p r := by
    constructor
    · intro hp
      cases hf : (List.finRange m).find? fun p => decide (f p = some r) with
      | none =>
        have := List.find?_eq_none.1 hf p (List.mem_finRange p)
        simp [hp] at this
      | some q => rw [h p q r hp (of_decide_eq_true (List.find?_some (p := fun p => decide (f p = some r)) hf))]
    · intro hr
      exact of_decide_eq_true (List.find?_some (p := fun p => decide (f p = some r)) hr)

instance {m n : Nat} (I : Market m n) (μ : Matching m n) : Decidable (I.Stable μ) :=
  decidable_of_iff ((∀ p r, μ.left p = some r → r ∈ I.left p ∧ p ∈ I.right r) ∧ ∀ p r, ¬ I.Blocks μ p r)
    ⟨fun h => ⟨h.1, h.2⟩, fun h => ⟨h.1, h.2⟩⟩

/-- The partners form a stable matching. -/
def Market.stableB {m n : Nat} (I : Market m n) (f : Fin m → Option (Fin n)) : Bool :=
  if h : OneToOne f then decide (I.Stable (Matching.ofLeft f h)) else false

theorem Market.stableB_iff {m n : Nat} {I : Market m n} {f : Fin m → Option (Fin n)} (h : OneToOne f) :
    I.stableB f = true ↔ I.Stable (Matching.ofLeft f h) := by simp [stableB, h]

/-- Two sides of a market with their lists. -/
structure Lists (m n : Nat) where
  left : Vector (List (Fin n)) m
  right : Vector (List (Fin m)) n

def Lists.market {m n : Nat} (l : Lists m n) : Market m n := ⟨l.left.get, l.right.get⟩

/-- The outcome of deferred acceptance and the number of rounds. -/
structure AcceptanceCert (m n : Nat) where
  lists : Lists m n
  rounds : Nat
  partners : Vector (Option (Fin n)) m

namespace AcceptanceCert
variable {m n : Nat} (c : AcceptanceCert m n)

def faults : List Tag :=
  need (decide c.lists.market.Proper) .duplicateEntry ++
  need (decide (c.lists.market.round (c.lists.market.run c.rounds) = c.lists.market.run c.rounds ∧
    ∀ t, t < c.rounds → c.lists.market.round (c.lists.market.run t) ≠ c.lists.market.run t)) .roundsMismatch ++
  need (decide (∀ p, c.lists.market.target (c.lists.market.run c.rounds) p = c.partners.get p)) .partnerMismatch

structure Claim : Prop where
  proper : c.lists.market.Proper
  result : ∀ p, (c.lists.market.accept proper).left p = c.partners.get p
  stable : ∃ μ, c.lists.market.Stable μ ∧ ∀ p, μ.left p = c.partners.get p
  best : ∀ μ, c.lists.market.Stable μ → ∀ p,
    rank (c.lists.market.left p) (c.partners.get p) ≤ rank (c.lists.market.left p) (μ.left p)
  worst : ∀ μ, c.lists.market.Stable μ → ∀ r, rank (c.lists.market.right r) (μ.right r) ≤
    rank (c.lists.market.right r) ((c.lists.market.accept proper).right r)
  matched : ∀ μ, c.lists.market.Stable μ → ∀ p, (μ.left p).isSome = (c.partners.get p).isSome
  honest : ∀ p l, ∀ hl : l.Nodup, rank (c.lists.market.left p) (c.partners.get p) ≤
    rank (c.lists.market.left p)
      (((c.lists.market.changeLeft p l).accept (Market.changeLeft_proper proper p hl)).left p)
  rounds_least : c.rounds ≤ m * n

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2, h3⟩, h4⟩ := h
  have hf := Market.run_fixed h1 (Nat.le_refl (m * n))
  have hle : c.rounds ≤ m * n := by
    apply Classical.byContradiction
    intro hn
    exact h3 (m * n) (by omega) hf
  have hr : ∀ p, (c.lists.market.accept h1).left p = c.partners.get p := fun p => by
    rw [← h4 p]
    show c.lists.market.target (c.lists.market.run (m * n)) p = _
    rw [Market.run_eq_of_fixed h2 hle]
  have hs := Market.accept_stable h1
  refine ⟨h1, hr, ⟨_, hs, hr⟩, fun μ hμ p => ?_, fun μ hμ r => Market.accept_worst h1 hμ r, fun μ hμ p => ?_,
    fun p l hl => ?_, hle⟩
  · rw [← hr p]; exact Market.accept_best h1 hμ p
  · rw [← hr p]; exact (Market.matched_invariant h1 hμ hs).1 p
  · rw [← hr p]; exact Market.proposer_strategyProof h1 p hl

end AcceptanceCert

/-- A matching with a blocking pair. -/
structure BlockedCert (m n : Nat) where
  lists : Lists m n
  partners : Vector (Option (Fin n)) m
  proposer : Fin m
  receiver : Fin n

namespace BlockedCert
variable {m n : Nat} (c : BlockedCert m n)

def blocksB : Bool :=
  if h : OneToOne c.partners.get then
    decide (c.lists.market.Blocks (Matching.ofLeft c.partners.get h) c.proposer c.receiver) else false

def faults : List Tag :=
  need (decide c.lists.market.Proper) .duplicateEntry ++
  need (decide (OneToOne c.partners.get)) .notMatching ++
  need c.blocksB .notBlocking

structure Claim : Prop where
  matching : OneToOne c.partners.get
  blocks : c.lists.market.Blocks (Matching.ofLeft c.partners.get matching) c.proposer c.receiver
  unstable : ¬ c.lists.market.Stable (Matching.ofLeft c.partners.get matching)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨_, h2⟩, h3⟩ := h
  have hb : c.lists.market.Blocks (Matching.ofLeft c.partners.get h2) c.proposer c.receiver := by
    simpa [blocksB, h2] using h3
  exact ⟨h2, hb, fun hs => hs.unblocked _ _ hb⟩

end BlockedCert

/-- Two stable matchings with their join and meet. -/
structure LatticeCert (m n : Nat) where
  lists : Lists m n
  one : Vector (Option (Fin n)) m
  two : Vector (Option (Fin n)) m
  join : Vector (Option (Fin n)) m
  meet : Vector (Option (Fin n)) m

namespace LatticeCert
variable {m n : Nat} (c : LatticeCert m n)

/-- `p` does not prefer the second partner. -/
def keeps (p : Fin m) : Bool := decide
  (rank (c.lists.market.left p) (c.one.get p) ≤ rank (c.lists.market.left p) (c.two.get p))

def faults : List Tag :=
  need (decide c.lists.market.Proper) .duplicateEntry ++
  need (decide (OneToOne c.one.get ∧ OneToOne c.two.get)) .notMatching ++
  need (c.lists.market.stableB c.one.get && c.lists.market.stableB c.two.get) .notStable ++
  need (decide (∀ p, c.join.get p = if c.keeps p then c.one.get p else c.two.get p)) .joinMismatch ++
  need (decide (∀ p, c.meet.get p = if c.keeps p then c.two.get p else c.one.get p)) .meetMismatch

/-- All four matchings are stable; the join is best for proposers, the meet for receivers. -/
structure Claim : Prop where
  inputs : ∃ μ ν, c.lists.market.Stable μ ∧ c.lists.market.Stable ν ∧
    (∀ p, μ.left p = c.one.get p) ∧ ∀ p, ν.left p = c.two.get p
  join : ∃ μ, c.lists.market.Stable μ ∧ (∀ p, μ.left p = c.join.get p) ∧
    ∀ p, rank (c.lists.market.left p) (μ.left p) =
      min (rank (c.lists.market.left p) (c.one.get p)) (rank (c.lists.market.left p) (c.two.get p))
  meet : ∃ μ, c.lists.market.Stable μ ∧ (∀ p, μ.left p = c.meet.get p) ∧
    ∀ p, rank (c.lists.market.left p) (μ.left p) =
      max (rank (c.lists.market.left p) (c.one.get p)) (rank (c.lists.market.left p) (c.two.get p))

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, Bool.and_eq_true] at h
  obtain ⟨⟨⟨⟨h1, h2, h3⟩, h4, h5⟩, h6⟩, h7⟩ := h
  have s1 := (Market.stableB_iff h2).1 h4
  have s2 := (Market.stableB_iff h3).1 h5
  refine ⟨⟨_, _, s1, s2, fun _ => rfl, fun _ => rfl⟩,
    ⟨_, Market.join_stable h1 s1 s2, fun p => ?_, fun p => Market.join_left h1 s1 s2 p⟩,
    ⟨_, Market.meet_stable h1 s1 s2, fun p => ?_, fun p => Market.meet_left h1 s1 s2 p⟩⟩
  · rw [h6 p]; simp only [keeps, decide_eq_true_eq]; rfl
  · rw [h7 p]; simp only [keeps, decide_eq_true_eq]; rfl

end LatticeCert

/-- A receiver who gains by a false list. -/
structure ReceiverCert (m n : Nat) where
  lists : Lists m n
  receiver : Fin n
  lie : List (Fin m)
  honest : Option (Fin m)
  gained : Option (Fin m)

namespace ReceiverCert
variable {m n : Nat} (c : ReceiverCert m n)

def faults : List Tag :=
  need (decide c.lists.market.Proper) .duplicateEntry ++
  need (decide c.lie.Nodup) .lieDuplicate ++
  need (decide (c.lists.market.partnerRight c.receiver = c.honest)) .honestMismatch ++
  need (decide ((c.lists.market.changeRight c.receiver c.lie).partnerRight c.receiver = c.gained))
    .gainedMismatch ++
  need (decide (rank (c.lists.market.right c.receiver) c.gained <
    rank (c.lists.market.right c.receiver) c.honest)) .notProfitable

structure Claim : Prop where
  proper : c.lists.market.Proper
  nodup : c.lie.Nodup
  honest : (c.lists.market.accept proper).right c.receiver = c.honest
  gained : ((c.lists.market.changeRight c.receiver c.lie).accept
    (Market.changeRight_proper proper c.receiver nodup)).right c.receiver = c.gained
  better : rank (c.lists.market.right c.receiver) c.gained < rank (c.lists.market.right c.receiver) c.honest
  second_partner : ∃ μ, c.lists.market.Stable μ ∧ μ.right c.receiver ≠ c.honest

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have e1 : (c.lists.market.accept h1).right c.receiver = c.honest := h3
  have e2 : ((c.lists.market.changeRight c.receiver c.lie).accept
    (Market.changeRight_proper h1 c.receiver h2)).right c.receiver = c.gained := h4
  refine ⟨h1, h2, e1, e2, h5, ?_⟩
  rw [← e1]
  exact (Market.receiver_gain_iff h1 c.receiver).1 ⟨c.lie, h2, by rw [e1, e2]; exact h5⟩

end ReceiverCert

/-- A market with exactly one stable matching. -/
structure UniqueCert (m n : Nat) where
  lists : Lists m n
  partners : Vector (Option (Fin n)) m

namespace UniqueCert
variable {m n : Nat} (c : UniqueCert m n)

def faults : List Tag :=
  need (decide c.lists.market.Proper) .duplicateEntry ++
  need (decide (∀ p, c.lists.market.partner p = c.partners.get p)) .partnerMismatch ++
  need (decide (∀ p, c.lists.market.swap.partnerRight p = c.lists.market.partner p)) .notUnique

structure Claim : Prop where
  exists_one : ∃ μ, c.lists.market.Stable μ
  unique : ∀ μ, c.lists.market.Stable μ → ∀ p, μ.left p = c.partners.get p

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  have e : c.lists.market.accept h1 = c.lists.market.acceptRight h1 :=
    Matching.ext_left fun p => (h3 p).symm
  refine ⟨Market.exists_stable h1, fun μ hμ p => ?_⟩
  rw [(Market.unique_iff h1).2 e μ _ hμ (Market.accept_stable h1)]
  exact h2 p

end UniqueCert

/-! ## Consensus -/

/-- Sizes of a voting system that tolerates lies. -/
structure QuorumCert where
  nodes : Nat
  faulty : Nat
  quorum : Nat
  shared : Nat
  honestShared : Nat

namespace QuorumCert
variable (c : QuorumCert)

def faults : List Tag :=
  need (decide (c.quorum + c.faulty ≤ c.nodes)) .notLive ++
  need (decide (c.nodes + c.faulty < 2 * c.quorum)) .notSafe ++
  need (decide (c.shared + c.nodes = 2 * c.quorum ∧ c.honestShared + c.faulty = c.shared)) .overlapMismatch

structure Claim : Prop where
  overlap : ∀ Q R : Fin c.nodes → Bool, c.quorum ≤ count Q → c.quorum ≤ count R →
    c.shared ≤ count fun i => Q i && R i
  witness : ∀ Q R F : Fin c.nodes → Bool, c.quorum ≤ count Q → c.quorum ≤ count R → count F ≤ c.faulty →
    1 ≤ c.honestShared ∧ c.honestShared ≤ count fun i => (Q i && R i) && !F i
  safe : ∀ (votes : Fin c.nodes → Nat → Bool) F v w, count F ≤ c.faulty → SingleVote votes F →
    Committed c.quorum votes v → Committed c.quorum votes w → v = w
  live : ∀ F : Fin c.nodes → Bool, count F ≤ c.faulty → c.quorum ≤ count fun i => !F i
  enough : 3 * c.faulty + 1 ≤ c.nodes

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3, h4⟩ := h
  refine ⟨fun Q R hQ hR => ?_, fun Q R F hQ hR hF => ?_, fun votes F v w hF hs hv hw => ?_,
    (quorum_live_iff (by omega)).2 h1, by omega⟩
  · have := quorum_overlap hQ hR; omega
  · have := honest_overlap hQ hR hF; omega
  · exact commit_unique h2 hF hs hv hw

end QuorumCert

/-- Sizes of a voting system in which nodes may fall silent, and whether it would also survive lies. -/
structure CrashQuorumCert where
  nodes : Nat
  faulty : Nat
  quorum : Nat
  shared : Nat
  survivesLies : Bool

namespace CrashQuorumCert
variable (c : CrashQuorumCert)

def faults : List Tag :=
  need (decide (c.quorum + c.faulty ≤ c.nodes)) .notLive ++
  need (decide (c.nodes < 2 * c.quorum)) .notSafe ++
  need (decide (c.shared + c.nodes = 2 * c.quorum)) .overlapMismatch ++
  need (decide (c.survivesLies = decide (c.nodes + c.faulty < 2 * c.quorum))) .verdictMismatch

structure Claim : Prop where
  overlap : ∀ Q R : Fin c.nodes → Bool, c.quorum ≤ count Q → c.quorum ≤ count R →
    1 ≤ c.shared ∧ c.shared ≤ count fun i => Q i && R i
  live : ∀ F : Fin c.nodes → Bool, count F ≤ c.faulty → c.quorum ≤ count fun i => !F i
  enough : 2 * c.faulty + 1 ≤ c.nodes
  lies : c.survivesLies = false ↔ ∃ (votes : Fin c.nodes → Nat → Bool) (F : Fin c.nodes → Bool) (v w : Nat),
    count F ≤ c.faulty ∧ SingleVote votes F ∧ Committed c.quorum votes v ∧ Committed c.quorum votes w ∧ v ≠ w

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  refine ⟨fun Q R hQ hR => ?_, (quorum_live_iff (by omega)).2 h1, by omega, ?_⟩
  · have := quorum_overlap hQ hR; omega
  · rw [conflict_iff (by omega), h4, decide_eq_false_iff_not]; omega

end CrashQuorumCert

/-- Two quorums that share only faulty nodes. -/
structure SplitCert (n : Nat) where
  faulty : Nat
  quorum : Nat
  first : List (Fin n)
  second : List (Fin n)
  liars : List (Fin n)

namespace SplitCert
variable {n : Nat} (c : SplitCert n)

/-- The nodes on a list. -/
def on (l : List (Fin n)) : Fin n → Bool := fun i => decide (i ∈ l)

def faults : List Tag :=
  need (decide (c.quorum ≤ count (on c.first) ∧ c.quorum ≤ count (on c.second))) .notQuorum ++
  need (decide (count (on c.liars) ≤ c.faulty)) .tooManyFaulty ++
  need (decide (∀ i, on c.first i = true → on c.second i = true → on c.liars i = true)) .honestShared

structure Claim : Prop where
  conflict : ∃ votes, count (on c.liars) ≤ c.faulty ∧ SingleVote votes (on c.liars) ∧
    Committed c.quorum votes 0 ∧ Committed c.quorum votes 1

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  obtain ⟨votes, hv⟩ := split_commit h1.1 h1.2 h3
  exact ⟨votes, h2, hv⟩

end SplitCert

/-- Three small blocks of nodes. -/
structure PartitionCert (n : Nat) where
  faulty : Nat
  blocks : Vector (Fin 3) n

namespace PartitionCert
variable {n : Nat} (c : PartitionCert n)

def faults : List Tag :=
  need (decide (∀ b, count (fun i => decide (c.blocks.get i = b)) ≤ c.faulty)) .blockTooLarge ++
  need (decide ((∃ i, c.blocks.get i = 0) ∧ ∃ i, c.blocks.get i = 1)) .blockEmpty

structure Claim : Prop where
  impossible : ∀ P : Protocol n, ¬ P.Solves c.faulty P.Any

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨h1, ⟨a, ha⟩, b, hb⟩ := h
  exact ⟨fun P => P.no_consensus_of_blocks c.blocks.get h1 ha hb⟩

end PartitionCert

/-- A run of the phase king protocol in which two honest nodes decide differently. Entry `[t][j][i]` is what
faulty node `j` sends to `i` in round `t`. -/
structure AttackCert (n : Nat) where
  faulty : Nat
  liars : List (Fin n)
  inputs : Vector Bool n
  messages : List (Vector (Vector (Option Bool) n) n)
  one : Fin n
  zero : Fin n

namespace AttackCert
variable {n : Nat} (c : AttackCert n)

def F : Fin n → Bool := SplitCert.on c.liars

def attack : (Protocol.king n c.faulty).Attack := fun t j i =>
  match c.messages[t]? with
  | none => none
  | some m => (m.get j).get i

/-- The value of a node after the last round. -/
def decision (i : Fin n) : Bool :=
  ((Protocol.king n c.faulty).run c.F c.inputs.get c.attack (3 * (c.faulty + 1)) i).value

def faults : List Tag :=
  need (decide (count c.F ≤ c.faulty)) .tooManyFaulty ++
  need (decide (c.messages.length = 3 * (c.faulty + 1))) .roundsMismatch ++
  need (decide (c.F c.one = false ∧ c.F c.zero = false)) .faultyWitness ++
  need (decide (c.decision c.one = true ∧ c.decision c.zero = false)) .noViolation

structure Claim : Prop where
  few : count c.F ≤ c.faulty
  one : (Protocol.king n c.faulty).Decides c.F c.inputs.get c.attack c.one true
  zero : (Protocol.king n c.faulty).Decides c.F c.inputs.get c.attack c.zero false
  fails : ¬ (Protocol.king n c.faulty).Solves c.faulty (Protocol.king n c.faulty).Any

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, _⟩, h3, h4⟩, h5, h6⟩ := h
  have d1 := (Protocol.king_decides (F := c.F) (input := c.inputs.get) (attack := c.attack) c.one true).2 h5.symm
  have d2 := (Protocol.king_decides (F := c.F) (input := c.inputs.get) (attack := c.attack) c.zero false).2 h6.symm
  refine ⟨h1, d1, d2, fun hs => ?_⟩
  have := hs.agreement _ _ _ h1 trivial _ _ h3 h4 _ _ d1 d2
  simp at this

end AttackCert

/-- For which kinds of faults consensus is possible with these numbers. -/
structure WallCert where
  nodes : Nat
  faulty : Nat
  lies : Bool
  sameToAll : Bool
  crashes : Bool

namespace WallCert
variable (c : WallCert)

def faults : List Tag :=
  need (decide (2 ≤ c.nodes)) .nodesTooFew ++
  need (decide (c.lies = decide (3 * c.faulty + 1 ≤ c.nodes) ∧
    c.sameToAll = decide (2 * c.faulty + 1 ≤ c.nodes) ∧
    c.crashes = decide (2 * c.faulty + 1 ≤ c.nodes))) .verdictMismatch

structure Claim : Prop where
  lies : c.lies = true ↔ ∃ P : Protocol c.nodes, P.Solves c.faulty P.Any
  sameToAll : c.sameToAll = true ↔ ∃ P : Protocol c.nodes, P.Broadcast ∧ P.Solves c.faulty P.Uniform
  crashes : c.crashes = true ↔
    ∃ (P : Protocol c.nodes) (silent : P.Msg), P.Solves c.faulty (P.Crash silent)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨h1, h2, h3, h4⟩ := h
  exact ⟨by rw [h2, decide_eq_true_eq, Protocol.consensus_iff h1],
    by rw [h3, decide_eq_true_eq, Protocol.broadcast_consensus_iff h1],
    by rw [h4, decide_eq_true_eq, Protocol.crash_consensus_iff h1]⟩

end WallCert

end MechanismConsensus
