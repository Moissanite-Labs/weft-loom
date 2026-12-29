import Transfer.Source.Tests
/-
Certificates as plain data, checkers that list every fault, and soundness: an empty fault list implies
the mathematical claim.
-/
namespace EqTransport

/-- Faults a checker can report. -/
inductive Tag where
  | planNegative | rowMismatch | columnMismatch | priceTooHigh | pairNotTight | totalMismatch
  | pairUnused | savingMismatch | savingNotPositive | amountNotPositive | amountTooLarge
  | lengthNegative | lengthAsymmetric | selfDistance | shortcut | walkFails | potentialSteep | potentialLoose
  | mapCountMismatch | marginNotPositive | mapTooCheap
  | rateNegative | jumpNotUndoable | weightNotPositive | notBalanced | stepMissing | productMismatch | productsEqual
  | notSteady | lossMismatch | verdictMismatch
  | factorBelowOne | factorProductWrong | lowerTooHigh | upperTooLow
  | notAntisymmetric | cycleNotPositive | cycleBroken | sumMismatch | parentOrder | edgeOutsideForest
  | matrixAsymmetric | squareNegative | squaresMismatch | modulusNegative | stepNotPositive | pathBroken | restMoves
  | directionZero | eigenFails | curvatureNotPositive | regimeMismatch
  | differenceMismatch | circulationMismatch | circulationZero | flowOutsideGraph | remainderMismatch
  | remainderLeaks | partsMismatch | workMismatch | workNotPositive
  | countAsymmetric | currentMismatch | varianceMismatch
  | notConnected | terminalMissing | answerNotFixed | answerLeaks | matrixMismatch
  deriving DecidableEq, Repr

/-- Report `t` unless `b` holds. -/
def need (b : Bool) (t : Tag) : List Tag := if b then [] else [t]

theorem need_nil {b : Bool} {t : Tag} : need b t = [] ↔ b = true := by cases b <;> simp [need]

abbrev Row (n : Nat) := Vector Rat n
abbrev Table (m n : Nat) := Vector (Row n) m

def Table.fn {m n : Nat} (t : Table m n) : Grid m n := fun i j => (t.get i).get j

/-! ## Transport -/

section PlanFaults
variable {m n : Nat}

def planFaults (a : Row m) (b : Row n) (p : Table m n) : List Tag :=
  need (decide (∀ i j, 0 ≤ p.fn i j)) .planNegative ++
  need (decide (∀ i, sum (p.fn i) = a.get i)) .rowMismatch ++
  need (decide (∀ j, sum (fun i => p.fn i j) = b.get j)) .columnMismatch

theorem planFaults_nil {a : Row m} {b : Row n} {p : Table m n} :
    planFaults a b p = [] ↔ IsPlan a.get b.get p.fn := by
  simp only [planFaults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq]
  exact ⟨fun ⟨⟨h1, h2⟩, h3⟩ => ⟨h1, h2, h3⟩, fun ⟨h1, h2, h3⟩ => ⟨⟨h1, h2⟩, h3⟩⟩

end PlanFaults

/-- A cheapest plan with prices that prove it. -/
structure TransportCert (m n : Nat) where
  cost : Table m n
  source : Row m
  target : Row n
  plan : Table m n
  left : Row m
  right : Row n
  total : Rat

namespace TransportCert
variable {m n : Nat} (c : TransportCert m n)

def faults : List Tag :=
  planFaults c.source c.target c.plan ++
  need (decide (∀ i j, c.left.get i + c.right.get j ≤ c.cost.fn i j)) .priceTooHigh ++
  need (decide (∀ i j, 0 < c.plan.fn i j → c.left.get i + c.right.get j = c.cost.fn i j)) .pairNotTight ++
  need (decide (EqTransport.cost c.cost.fn c.plan.fn = c.total)) .totalMismatch

structure Claim : Prop where
  optimal : Optimal c.cost.fn c.source.get c.target.get c.plan.fn
  value : EqTransport.cost c.cost.fn c.plan.fn = c.total
  highest : ∀ u v, Dual c.cost.fn u v → worth c.source.get c.target.get u v ≤ c.total
  monotone : Monotone c.cost.fn c.plan.fn

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, planFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  have h5 := optimal_of_tight h1 h2 h3
  exact ⟨h5, h4, fun u v hd => h4 ▸ weak_duality h1 hd, h5.monotone⟩

end TransportCert

/-- A plan that is not cheapest: a loop of used pairs whose rotation saves cost. -/
structure RerouteCert (m n : Nat) where
  cost : Table m n
  source : Row m
  target : Row n
  plan : Table m n
  start : Fin m × Fin n
  rest : List (Fin m × Fin n)
  amount : Rat
  saving : Rat

namespace RerouteCert
variable {m n : Nat} (c : RerouteCert m n)

def faults : List Tag :=
  planFaults c.source c.target c.plan ++
  need (decide (∀ y ∈ c.start :: c.rest, 0 < c.plan.fn y.1 y.2)) .pairUnused ++
  need (decide (-loop (reroute c.cost.fn) c.start c.rest = c.saving)) .savingMismatch ++
  need (decide (0 < c.saving)) .savingNotPositive ++
  need (decide (0 < c.amount)) .amountNotPositive ++
  need (decide (∀ i j, 0 ≤ moved c.plan.fn c.start c.rest c.amount i j)) .amountTooLarge

structure Claim : Prop where
  better : IsPlan c.source.get c.target.get (moved c.plan.fn c.start c.rest c.amount)
  cheaper : EqTransport.cost c.cost.fn (moved c.plan.fn c.start c.rest c.amount) =
    EqTransport.cost c.cost.fn c.plan.fn - c.amount * c.saving
  not_optimal : ¬ Optimal c.cost.fn c.source.get c.target.get c.plan.fn
  not_monotone : ¬ Monotone c.cost.fn c.plan.fn

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, planFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩ := h
  have hm : ¬ Monotone c.cost.fn c.plan.fn := fun hm => by have := hm c.start c.rest h2; grind
  refine ⟨moved_plan h1 h6, ?_, fun ho => hm ho.monotone, hm⟩
  rw [moved_cost, ← h3]; grind

end RerouteCert

/-- Transport on a graph with edge lengths: the distance table with walks that attain it, a plan and one potential.
Length zero means that there is no edge. -/
structure DistanceCert (n : Nat) where
  length : Table n n
  distance : Table n n
  walks : Vector (Vector (List (Fin n)) n) n
  source : Row n
  target : Row n
  plan : Table n n
  potential : Row n
  total : Rat

namespace DistanceCert
variable {n : Nat} (c : DistanceCert n)

abbrev Edge (i j : Fin n) : Prop := 0 < c.length.fn i j

def faults : List Tag :=
  need (decide (∀ i j, 0 ≤ c.length.fn i j)) .lengthNegative ++
  need (decide (∀ i j, c.length.fn i j = c.length.fn j i)) .lengthAsymmetric ++
  need (decide (∀ i, c.distance.fn i i = 0)) .selfDistance ++
  need (decide (∀ i j k, 0 < c.length.fn i j → c.distance.fn i k ≤ c.length.fn i j + c.distance.fn j k)) .shortcut ++
  need (decide (∀ i j, i = j ∨ IsWalk c.Edge i (((c.walks.get i).get j) ++ [j]) ∧
    along c.length.fn i (((c.walks.get i).get j) ++ [j]) = c.distance.fn i j)) .walkFails ++
  planFaults c.source c.target c.plan ++
  need (decide (∀ i j, c.potential.get i - c.potential.get j ≤ c.distance.fn i j)) .potentialSteep ++
  need (decide (∀ i j, 0 < c.plan.fn i j →
    c.potential.get i - c.potential.get j = c.distance.fn i j)) .potentialLoose ++
  need (decide (cost c.distance.fn c.plan.fn = c.total)) .totalMismatch

structure Claim : Prop where
  shortest : IsGraphDistance c.Edge c.length.fn c.distance.fn
  metric : IsMetric c.distance.fn
  optimal : Optimal c.distance.fn c.source.get c.target.get c.plan.fn
  value : cost c.distance.fn c.plan.fn = c.total ∧
    dot c.potential.get (fun i => c.source.get i - c.target.get i) = c.total
  highest : ∀ f, (∀ i j, c.Edge i j → f i - f j ≤ c.length.fn i j) →
    dot f (fun i => c.source.get i - c.target.get i) ≤ c.total

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, planFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩ := h
  have hd : IsGraphDistance c.Edge c.length.fn c.distance.fn :=
    graphDistance_of_steps (fun i j hij => by unfold Edge at hij ⊢; rw [← h2 i j]; exact hij) h2
      (fun i j _ => h1 i j) h3 h4 fun i j => (h5 i j).imp id fun hw => ⟨_, hw⟩
  have e := (lipschitz_tight_iff h6 h7).2 h8
  refine ⟨hd, hd.metric, (kantorovich_rubinstein hd.metric h6).2 ⟨_, h7, e⟩, ⟨h9, by rw [← e, h9]⟩, ?_⟩
  intro f hf
  rw [← h9]; exact lipschitz_bound h6 ((lipschitz_iff_edges hd).2 hf)

end DistanceCert

/-- Mass has to split: every map that moves the masses exactly costs more than the plan. -/
structure SplitCert (m n : Nat) where
  cost : Table m n
  source : Row m
  target : Row n
  plan : Table m n
  maps : Nat
  margin : Rat

namespace SplitCert
variable {m n : Nat} (c : SplitCert m n)

def fitting : List (Fin m → Fin n) := (allMaps m n).filter fun t => decide (Pushes c.source.get c.target.get t)

def faults : List Tag :=
  planFaults c.source c.target c.plan ++
  need (decide (c.fitting.length = c.maps)) .mapCountMismatch ++
  need (decide (0 < c.margin)) .marginNotPositive ++
  need (decide (∀ t ∈ c.fitting,
    EqTransport.cost c.cost.fn c.plan.fn + c.margin ≤ mapCost c.cost.fn c.source.get t)) .mapTooCheap

structure Claim : Prop where
  plan : IsPlan c.source.get c.target.get c.plan.fn
  dearer : ∀ t, Pushes c.source.get c.target.get t →
    EqTransport.cost c.cost.fn c.plan.fn + c.margin ≤ mapCost c.cost.fn c.source.get t
  no_map_optimal : ∀ t, Pushes c.source.get c.target.get t →
    ¬ Optimal c.cost.fn c.source.get c.target.get (mapPlan c.source.get t)
  none : c.maps = 0 → ∀ t, ¬ Pushes c.source.get c.target.get t

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, planFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  have hm : ∀ t, Pushes c.source.get c.target.get t → t ∈ c.fitting := fun t ht =>
    List.mem_filter.2 ⟨mem_allMaps t, by simpa using ht⟩
  refine ⟨h1, fun t ht => h4 t (hm t ht), fun t ht ho => ?_, fun h0 t ht => ?_⟩
  · have h5 := ho.2 _ h1
    rw [mapPlan_cost] at h5
    have := h4 t (hm t ht); grind
  · rw [h0] at h2
    have := hm t ht
    rw [List.length_eq_zero_iff.1 h2] at this; exact absurd this (by simp)

end SplitCert

/-! ## Jump networks -/

section RateFaults
variable {n : Nat}

def rateFaults (w : Table n n) : List Tag :=
  need (decide (∀ i j, 0 ≤ w.fn i j)) .rateNegative ++
  need (decide (∀ i j, 0 < w.fn i j → 0 < w.fn j i)) .jumpNotUndoable

theorem rateFaults_nil {w : Table n n} : rateFaults w = [] ↔ IsRates w.fn := by
  simp only [rateFaults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq]
  exact ⟨fun ⟨h1, h2⟩ => ⟨h1, h2⟩, fun ⟨h1, h2⟩ => ⟨h1, h2⟩⟩

instance (w : Grid n n) (p : Vec n) : Decidable (Stationary w p) :=
  inferInstanceAs (Decidable (∀ i, sum (fun j => p j * w j i) = p i * sum (w i)))

instance (w : Grid n n) (p : Vec n) : Decidable (Balanced w p) :=
  inferInstanceAs (Decidable (∀ i j, p i * w i j = p j * w j i))

end RateFaults

/-- Rates with a weight that balances them. -/
structure BalanceCert (n : Nat) where
  rates : Table n n
  weight : Row n

namespace BalanceCert
variable {n : Nat} (c : BalanceCert n)

def faults : List Tag :=
  rateFaults c.rates ++
  need (decide (∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (Balanced c.rates.fn c.weight.get)) .notBalanced

structure Claim : Prop where
  balanced : Balanced c.rates.fn c.weight.get
  steady : Stationary c.rates.fn c.weight.get
  cycles : ∀ a l, IsCycle (Link c.rates.fn) a l → forward c.rates.fn a l = backward c.rates.fn a l
  silent : dissipation c.rates.fn c.weight.get = 0 ∧ EntropyLe c.rates.fn c.weight.get 0

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, rateFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  exact ⟨h3, h3.stationary, (kolmogorov h1).1 ⟨_, h2, h3⟩, (dissipation_zero_iff h1 h2).2 h3,
    (entropy_zero_iff h1 h2).2 h3⟩

end BalanceCert

/-- Rates that no weight balances: a loop with different products. -/
structure AffinityCert (n : Nat) where
  rates : Table n n
  start : Fin n
  rest : List (Fin n)
  forward : Rat
  backward : Rat

namespace AffinityCert
variable {n : Nat} (c : AffinityCert n)

def faults : List Tag :=
  rateFaults c.rates ++
  need (decide (IsWalk (Link c.rates.fn) c.start (c.rest ++ [c.start]))) .stepMissing ++
  need (decide (EqTransport.forward c.rates.fn c.start c.rest = c.forward ∧
    EqTransport.backward c.rates.fn c.start c.rest = c.backward)) .productMismatch ++
  need (decide (c.forward ≠ c.backward)) .productsEqual

structure Claim : Prop where
  no_balance : ∀ p : Vec n, (∀ i, 0 < p i) → ¬ Balanced c.rates.fn p
  dissipates : ∀ p : Vec n, (∀ i, 0 < p i) → 0 < dissipation c.rates.fn p

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, rateFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3, h4⟩, h5⟩ := h
  have hb : ∀ p : Vec n, (∀ i, 0 < p i) → ¬ Balanced c.rates.fn p := fun p hp =>
    no_balance_of_loop h2 (by rw [h3, h4]; exact h5) p hp
  refine ⟨hb, fun p hp => ?_⟩
  have h6 := dissipation_nonneg h1 hp
  have h7 : dissipation c.rates.fn p ≠ 0 := fun h0 => hb p hp ((dissipation_zero_iff h1 hp).1 h0)
  grind

end AffinityCert

/-- A steady state with its algebraic dissipation. -/
structure SteadyCert (n : Nat) where
  rates : Table n n
  weight : Row n
  loss : Rat
  balanced : Bool

namespace SteadyCert
variable {n : Nat} (c : SteadyCert n)

def faults : List Tag :=
  rateFaults c.rates ++
  need (decide (∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (Stationary c.rates.fn c.weight.get)) .notSteady ++
  need (decide (dissipation c.rates.fn c.weight.get = c.loss)) .lossMismatch ++
  need (decide (c.balanced = decide (c.loss = 0))) .verdictMismatch

structure Claim : Prop where
  steady : Stationary c.rates.fn c.weight.get
  loss_eq : dissipation c.rates.fn c.weight.get = c.loss
  verdict : c.balanced = true ↔ Balanced c.rates.fn c.weight.get
  entropy : EntropyGe c.rates.fn c.weight.get c.loss
  silent : ∀ s, EntropyLe c.rates.fn c.weight.get s → c.loss ≤ s

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, rateFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have h6 := entropy_ge_dissipation h1 h2
  rw [h4] at h6
  refine ⟨h3, h4, ?_, h6, fun s hs => entropy_consistent h1 h2 h6 hs⟩
  rw [h5, decide_eq_true_eq, ← h4, dissipation_zero_iff h1 h2]

end SteadyCert

/-- Fractions around the entropy production. For each edge in the direction of the current, `factors` splits the
ratio of flow to backflow into factors close to one. -/
structure EntropyCert (n : Nat) where
  rates : Table n n
  weight : Row n
  factors : Vector (Vector (List Rat) n) n
  lower : Rat
  upper : Rat

namespace EntropyCert
variable {n : Nat} (c : EntropyCert n)

abbrev list (i j : Fin n) : List Rat := (c.factors.get i).get j

def faults : List Tag :=
  rateFaults c.rates ++
  need (decide (∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (Stationary c.rates.fn c.weight.get)) .notSteady ++
  need (decide (∀ i j, ∀ r ∈ c.list i j, 1 ≤ r)) .factorBelowOne ++
  need (decide (∀ i j, 0 < current c.rates.fn c.weight.get i j →
    factorProduct (c.list i j) = odds c.rates.fn c.weight.get i j)) .factorProductWrong ++
  need (decide (c.lower ≤ downstream c.rates.fn c.weight.get
    fun i j => current c.rates.fn c.weight.get i j * factorLower (c.list i j))) .lowerTooHigh ++
  need (decide (downstream c.rates.fn c.weight.get
    (fun i j => current c.rates.fn c.weight.get i j * factorUpper (c.list i j)) ≤ c.upper)) .upperTooLow

structure Claim : Prop where
  above : EntropyGe c.rates.fn c.weight.get c.lower
  below : EntropyLe c.rates.fn c.weight.get c.upper
  dissipation_below : dissipation c.rates.fn c.weight.get ≤ c.upper

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, rateFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨h1, h2⟩, _⟩, h4⟩, h5⟩, h6⟩, h7⟩ := h
  have hb : EntropyLe c.rates.fn c.weight.get c.upper :=
    ⟨_, fun i j hij => by rw [← h5 i j hij]; exact (factor_bounds (h4 i j)).2.2.2, h7⟩
  exact ⟨⟨_, fun i j hij => by rw [← h5 i j hij]; exact (factor_bounds (h4 i j)).2.2.1, h6⟩, hb,
    entropy_consistent h1 h2 (entropy_ge_dissipation h1 h2) hb⟩

end EntropyCert

theorem sum_lsum {α : Type} {n : Nat} (L : List α) (f : α → Vec n) :
    (sum fun j => lsum L fun k => f k j) = lsum L fun k => sum (f k) := by
  induction L with
  | nil => exact sum_zero
  | cons a L ih => simp only [lsum_cons]; rw [sum_add, ih]

instance {V : Type} [DecidableEq V] (E : V → V → Prop) [∀ a b, Decidable (E a b)] (a : V) (l : List V) :
    Decidable (IsCycle E a l) :=
  inferInstanceAs (Decidable (IsWalk E a (l ++ [a]) ∧ (a :: l).Nodup ∧ 2 ≤ l.length))

/-- A circulating current as a sum of directed cycles. -/
structure CirculationCert (n : Nat) where
  flow : Table n n
  cycles : List (Rat × Fin n × List (Fin n))

namespace CirculationCert
variable {n : Nat} (c : CirculationCert n)

def faults : List Tag :=
  need (decide (∀ i j, c.flow.fn i j = -c.flow.fn j i)) .notAntisymmetric ++
  need (decide (∀ k ∈ c.cycles, 0 < k.1)) .cycleNotPositive ++
  need (decide (∀ k ∈ c.cycles, IsCycle (fun i j => 0 < c.flow.fn i j) k.2.1 k.2.2)) .cycleBroken ++
  need (decide (∀ i j, c.flow.fn i j = lsum c.cycles fun k => k.1 * cycleFlow k.2.1 k.2.2 i j)) .sumMismatch

structure Claim : Prop where
  parts : ∀ i j, c.flow.fn i j = lsum c.cycles fun k => k.1 * cycleFlow k.2.1 k.2.2 i j
  along : ∀ k ∈ c.cycles, 0 < k.1 ∧ IsCycle (fun i j => 0 < c.flow.fn i j) k.2.1 k.2.2
  kirchhoff : ∀ i, sum (c.flow.fn i) = 0
  forces : ∀ X : Grid n n, (∀ i j, X i j = -X j i) →
    upper (fun i j => c.flow.fn i j * X i j) = lsum c.cycles fun k => k.1 * loop X k.2.1 k.2.2

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  refine ⟨h4, fun k hk => ⟨h2 k hk, h3 k hk⟩, fun i => ?_, fun X hX => power_by_cycles h1 hX h4⟩
  rw [sum_congr (h4 i), sum_lsum c.cycles fun k j => k.1 * cycleFlow k.2.1 k.2.2 i j, ← lsum_zero c.cycles]
  exact lsum_congr fun k _ => by rw [mul_sum, cycleFlow_kirchhoff]; grind

end CirculationCert

/-- A network whose edges form a forest: every state except the first is joined to one state with a smaller index. -/
structure ForestCert (n : Nat) where
  rates : Table n n
  parent : Vector (Fin n) n

namespace ForestCert
variable {n : Nat} (c : ForestCert n)

def faults : List Tag :=
  rateFaults c.rates ++
  need (decide (∀ i : Fin n, 0 < i.val → c.parent.get i < i)) .parentOrder ++
  need (decide (∀ i j : Fin n, 0 < c.rates.fn i j → (0 < i.val ∧ c.parent.get i = j) ∨
    (0 < j.val ∧ c.parent.get j = i))) .edgeOutsideForest

structure Claim : Prop where
  acyclic : Acyclic (Link c.rates.fn)
  balanceable : ∃ p : Vec n, (∀ i, 0 < p i) ∧ Balanced c.rates.fn p
  steady_balanced : ∀ w : Grid n n, IsRates w → (∀ i j, 0 < w i j → 0 < c.rates.fn i j) →
    ∀ p : Vec n, (∀ i, 0 < p i) → Stationary w p → Balanced w p

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, rateFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  have ha : Acyclic (Link c.rates.fn) := acyclic_of_parents (par := c.parent.get) h2 h3
  refine ⟨ha, (kolmogorov h1).2 fun a l hc => absurd hc (ha a l), fun w hw hl p hp hs => ?_⟩
  exact forest_steady_balanced hw (fun a l hc => ha a l ⟨hc.1.mono hl, hc.2⟩) hp hs

end ForestCert

/-! ## Gradient flows -/

/-- Implicit steps on a quadratic energy, with squares that certify its convexity. -/
structure ProximalCert (n : Nat) where
  matrix : Table n n
  linear : Row n
  modulus : Rat
  squares : List (Rat × Row n)
  step : Rat
  start : Row n
  path : List (Row n)
  rest : Row n

namespace ProximalCert
variable {n : Nat} (c : ProximalCert n)

def energy (x : Vec n) : Rat := quadratic c.matrix.fn c.linear.get x

def faults : List Tag :=
  need (decide (∀ i j, c.matrix.fn i j = c.matrix.fn j i)) .matrixAsymmetric ++
  need (decide (0 ≤ c.modulus)) .modulusNegative ++
  need (decide (∀ k ∈ c.squares, 0 ≤ k.1)) .squareNegative ++
  need (decide (∀ i j, c.matrix.fn i j = (if j = i then c.modulus else 0) +
    lsum c.squares fun k => k.1 * (k.2.get i * k.2.get j))) .squaresMismatch ++
  need (decide (0 < c.step)) .stepNotPositive ++
  need (decide (∀ s ∈ steps c.start c.path, ∀ i, slope c.matrix.fn c.linear.get s.2.get i +
    (s.2.get i - s.1.get i) / c.step = 0)) .pathBroken ++
  need (decide (∀ i, slope c.matrix.fn c.linear.get c.rest.get i = 0)) .restMoves

structure Claim : Prop where
  minimizes : ∀ s ∈ steps c.start c.path, ProxMin c.energy c.step s.1.get s.2.get
  identity : ∀ s ∈ steps c.start c.path, c.energy s.1.get - c.energy s.2.get =
    sq (fun i => s.2.get i - s.1.get i) / c.step +
      dot (fun i => s.2.get i - s.1.get i) (act c.matrix.fn fun i => s.2.get i - s.1.get i) / 2
  contracts : ∀ s ∈ steps c.start c.path,
    (1 + c.modulus * c.step) * (1 + c.modulus * c.step) * sq (fun i => s.2.get i - c.rest.get i) ≤
      sq fun i => s.1.get i - c.rest.get i
  halts : ∀ s ∈ steps c.start c.path,
    (∀ i, s.2.get i = s.1.get i) ↔ ∀ i, slope c.matrix.fn c.linear.get s.1.get i = 0
  lowest : ∀ z, c.energy c.rest.get ≤ c.energy z
  extends_forever : ∀ x : Vec n, ∃ y, ProxStep (slope c.matrix.fn c.linear.get) c.step x y

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩ := h
  have hm := modulus_of_squares (l := c.squares.map fun k => (k.1, k.2.get)) (Q := c.matrix.fn)
    (lam := c.modulus) (fun k hk => by
      obtain ⟨k', hk', rfl⟩ := List.mem_map.1 hk
      exact h3 k' hk') fun i j => by rw [h4 i j]; unfold EqTransport.squares; rw [lsum_map]
  have hF : Convex c.energy (slope c.matrix.fn c.linear.get) c.modulus := quadratic_convex h1 hm c.linear.get
  have hl : 0 < 1 + c.modulus * c.step := by have := Rat.mul_nonneg h2 (Rat.le_of_lt h5); grind
  have hs : ∀ s ∈ steps c.start c.path, ProxStep (slope c.matrix.fn c.linear.get) c.step s.1.get s.2.get := h6
  have hr : ProxStep (slope c.matrix.fn c.linear.get) c.step c.rest.get c.rest.get := fun i => by
    rw [h7 i]; grind
  refine ⟨fun s hk => prox_min_of_step hF h5 hl (hs s hk), fun s hk => prox_identity h1 (hs s hk),
    fun s hk => prox_contraction hF h5 hl (hs s hk) hr, fun s hk => prox_halts_iff hF h5 hl (hs s hk), fun z => ?_,
    prox_exists hm h5 hl c.linear.get⟩
  have h8 := hF c.rest.get z
  have h9 : dot (slope c.matrix.fn c.linear.get c.rest.get) (fun i => z i - c.rest.get i) = 0 :=
    (sum_congr fun i => by rw [h7 i]; grind).trans sum_zero
  rw [h9] at h8
  have := Rat.mul_nonneg h2 (sq_nonneg' fun i => z i - c.rest.get i)
  grind

end ProximalCert

/-- What the explicit scheme does. -/
inductive Regime where
  | settles | alternates | diverges
  deriving DecidableEq, Repr

/-- Explicit steps along a direction of known curvature. -/
structure ExplicitCert (n : Nat) where
  matrix : Table n n
  direction : Row n
  curvature : Rat
  step : Rat
  regime : Regime

namespace ExplicitCert
variable {n : Nat} (c : ExplicitCert n)

def faults : List Tag :=
  need (decide (∃ i, c.direction.get i ≠ 0)) .directionZero ++
  need (decide (∀ i, act c.matrix.fn c.direction.get i = c.curvature * c.direction.get i)) .eigenFails ++
  need (decide (0 < c.curvature)) .curvatureNotPositive ++
  need (decide (0 < c.step)) .stepNotPositive ++
  need (decide (c.regime = if c.step * c.curvature < 2 then .settles
    else if c.step * c.curvature = 2 then .alternates else .diverges)) .regimeMismatch

structure Claim : Prop where
  settles : c.regime = .settles ↔ Vanishes fun k => sq (eulerOrbit c.matrix.fn c.step c.direction.get k)
  alternates : c.regime = .alternates → ∀ k i, eulerOrbit c.matrix.fn c.step c.direction.get (2 * k) i = c.direction.get i ∧
    eulerOrbit c.matrix.fn c.step c.direction.get (2 * k + 1) i = -c.direction.get i
  diverges : c.regime = .diverges → Diverges fun k => sq (eulerOrbit c.matrix.fn c.step c.direction.get k)
  implicit : ProxStep (slope c.matrix.fn fun _ => 0) c.step c.direction.get
    fun i => 1 / (1 + c.step * c.curvature) * c.direction.get i

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have hw : c.regime = .settles ↔ c.step * c.curvature < 2 := by
    rw [h5]; split
    · simp_all
    · split <;> simp_all
  refine ⟨?_, fun hr => ?_, fun hr => ?_, prox_eigen h3 h4 h2⟩
  · rw [euler_threshold h3 h1 h2, lt_div_iff h3, hw]
    exact ⟨fun h => ⟨h4, h⟩, fun h => h.2⟩
  · have h6 : c.step * c.curvature = 2 := by
      rw [h5] at hr
      by_cases a : c.step * c.curvature < 2
      · rw [ite_eq_left a] at hr; exact absurd hr (by decide)
      · by_cases b : c.step * c.curvature = 2
        · exact b
        · rw [ite_eq_right a, ite_eq_right b] at hr; exact absurd hr (by decide)
    have h7 : c.step = 2 / c.curvature := by grind
    rw [h7]; exact euler_oscillates h3 h2
  · have h6 : 2 < c.step * c.curvature := by
      rw [h5] at hr
      by_cases a : c.step * c.curvature < 2
      · rw [ite_eq_left a] at hr; exact absurd hr (by decide)
      · by_cases b : c.step * c.curvature = 2
        · rw [ite_eq_right a, ite_eq_left b] at hr; exact absurd hr (by decide)
        · grind
    exact euler_diverges h3 h1 h2 ((div_lt_iff h3).2 h6)

end ExplicitCert

/-- A closed polygon on which the slopes do positive work: no convex energy has these slopes. -/
structure WorkCert (n : Nat) where
  start : Row n × Row n
  rest : List (Row n × Row n)
  work : Rat

namespace WorkCert
variable {n : Nat} (c : WorkCert n)

/-- Work of the slope at `x` along the segment from `x` to `y`. -/
def push (x y : Row n × Row n) : Rat := dot x.2.get fun i => y.1.get i - x.1.get i

def faults : List Tag :=
  need (decide (loop push c.start c.rest = c.work)) .workMismatch ++
  need (decide (0 < c.work)) .workNotPositive

structure Claim : Prop where
  no_energy : ∀ (F : Vec n → Rat) (g : Vec n → Vec n), Convex F g 0 →
    ¬ ∀ k ∈ c.start :: c.rest, g k.1.get = k.2.get

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨h1, h2⟩ := h
  refine ⟨fun F g hF hg => ?_⟩
  have hw : ∀ (l : List (Row n × Row n)) (a : Row n × Row n), g a.1.get = a.2.get → (∀ k ∈ l, g k.1.get = k.2.get) →
      IsWalk (fun x _ => g x.1.get = x.2.get) a l := by
    intro l
    induction l with
    | nil => intro a _ _; trivial
    | cons b l ih => intro a ha hl; exact ⟨ha, ih b (hl b (by simp)) fun k hk => hl k (by simp [hk])⟩
  have h3 := along_le (g := fun x y => F y.1.get - F x.1.get) (f := push) (fun x y hx => by
    have := hF x.1.get y.1.get
    unfold push; rw [← hx]; grind) (hw (c.rest ++ [c.start]) c.start (hg _ (by simp)) fun k hk => hg k (by
      simp only [List.mem_append, List.mem_singleton] at hk
      rcases hk with hk | rfl
      · exact List.mem_cons_of_mem _ hk
      · exact List.mem_cons_self))
  have h4 := loop_potential (fun x : Row n × Row n => F x.1.get) c.start c.rest
  unfold loop at h1 h4
  rw [h4, h1] at h3; grind

end WorkCert

/-! ## Gradient and circulation on graphs -/

section Graphs
variable {n : Nat}

/-- Joined by an edge of the list, in either direction. -/
abbrev Joined (e : List (Fin n × Fin n)) (i j : Fin n) : Prop := (i, j) ∈ e ∨ (j, i) ∈ e

theorem joined_symm {e : List (Fin n × Fin n)} (i j : Fin n) (h : Joined e i j) : Joined e j i := h.symm

end Graphs

/-- A flow that is the difference of a potential. -/
structure GradientCert (n : Nat) where
  edges : List (Fin n × Fin n)
  flow : Table n n
  potential : Row n

namespace GradientCert
variable {n : Nat} (c : GradientCert n)

def faults : List Tag :=
  need (decide (∀ i j, c.flow.fn i j = -c.flow.fn j i)) .notAntisymmetric ++
  need (decide (∀ i j, Joined c.edges i j → c.flow.fn i j = c.potential.get j - c.potential.get i)) .differenceMismatch

structure Claim : Prop where
  loops : ∀ a l, IsLoop (Joined c.edges) a l → loop c.flow.fn a l = 0
  orthogonal : ∀ C : Grid n n, (∀ i j, C i j = -C j i) → (∀ i j, C i j ≠ 0 → Joined c.edges i j) →
    (∀ i, sum (C i) = 0) → pair c.flow.fn C = 0

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨h1, h2⟩ := h
  refine ⟨fun a l hl => ?_, (gradient_iff_orthogonal joined_symm h1).1 ⟨_, h2⟩⟩
  have := along_congr (g := fun x y => c.potential.get y - c.potential.get x) h2 hl
  unfold loop; rw [this]; exact loop_potential _ a l

end GradientCert

/-- A flow with a circulating loop: no potential exists. -/
structure CurlCert (n : Nat) where
  edges : List (Fin n × Fin n)
  flow : Table n n
  start : Fin n
  rest : List (Fin n)
  circulation : Rat

namespace CurlCert
variable {n : Nat} (c : CurlCert n)

def faults : List Tag :=
  need (decide (∀ i j, c.flow.fn i j = -c.flow.fn j i)) .notAntisymmetric ++
  need (decide (IsWalk (Joined c.edges) c.start (c.rest ++ [c.start]))) .stepMissing ++
  need (decide (loop c.flow.fn c.start c.rest = c.circulation)) .circulationMismatch ++
  need (decide (c.circulation ≠ 0)) .circulationZero

structure Claim : Prop where
  no_potential : ¬ ∃ q : Vec n, ∀ i j, Joined c.edges i j → c.flow.fn i j = q j - q i

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨_, h2⟩, h3⟩, h4⟩ := h
  refine ⟨fun ⟨q, hq⟩ => h4 ?_⟩
  have := along_congr (g := fun x y => q y - q x) hq h2
  rw [← h3]; unfold loop; rw [this]; exact loop_potential q _ _

end CurlCert

/-- A flow split into its gradient and its circulation. -/
structure HodgeCert (n : Nat) where
  edges : List (Fin n × Fin n)
  flow : Table n n
  potential : Row n
  remainder : Table n n
  gradientPart : Rat
  circulationPart : Rat

namespace HodgeCert
variable {n : Nat} (c : HodgeCert n)

def slopeFlow (i j : Fin n) : Rat := if Joined c.edges i j then c.potential.get j - c.potential.get i else 0

def faults : List Tag :=
  need (decide (∀ i j, c.flow.fn i j = -c.flow.fn j i)) .notAntisymmetric ++
  need (decide (∀ i j, c.flow.fn i j ≠ 0 → Joined c.edges i j)) .flowOutsideGraph ++
  need (decide (∀ i j, c.flow.fn i j = c.slopeFlow i j + c.remainder.fn i j)) .remainderMismatch ++
  need (decide (∀ i, sum (c.remainder.fn i) = 0)) .remainderLeaks ++
  need (decide (pair c.slopeFlow c.slopeFlow = c.gradientPart ∧
    pair c.remainder.fn c.remainder.fn = c.circulationPart)) .partsMismatch

structure Claim : Prop where
  split : ∀ i j, c.flow.fn i j = grad (Joined c.edges) c.potential.get i j + c.remainder.fn i j
  orthogonal : pair (grad (Joined c.edges) c.potential.get) c.remainder.fn = 0
  squares_add : pair c.flow.fn c.flow.fn = c.gradientPart + c.circulationPart
  unique : ∀ (q : Vec n) (C : Grid n n), (∀ i j, C i j = -C j i) → (∀ i j, C i j ≠ 0 → Joined c.edges i j) →
    (∀ i, sum (C i) = 0) → (∀ i j, c.flow.fn i j = grad (Joined c.edges) q i j + C i j) →
    ∀ i j, C i j = c.remainder.fn i j

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5, h6⟩ := h
  have hg : c.slopeFlow = grad (Joined c.edges) c.potential.get := by
    funext i j; unfold slopeFlow grad; by_cases h : Joined c.edges i j
    · rw [ite_eq_left h, ite_eq_left h]
    · rw [ite_eq_right h, ite_eq_right h]
  have hga : ∀ i j, c.slopeFlow i j = -c.slopeFlow j i := by
    intro i j; unfold slopeFlow
    by_cases h : Joined c.edges i j
    · rw [ite_eq_left h, ite_eq_left h.symm]; grind
    · rw [ite_eq_right h, ite_eq_right fun h' : Joined c.edges j i => h h'.symm]; grind
  have hCa : ∀ i j, c.remainder.fn i j = -c.remainder.fn j i := fun i j => by
    have := h1 i j; have := h3 i j; have := h3 j i; have := hga i j; grind
  have hCE : ∀ i j, c.remainder.fn i j ≠ 0 → Joined c.edges i j := fun i j hne => by
    apply Classical.byContradiction
    intro hE
    have h7 : c.flow.fn i j = 0 := Classical.byContradiction fun h7 => hE (h2 i j h7)
    have h8 := h3 i j
    unfold slopeFlow at h8; rw [ite_eq_right hE, h7] at h8; exact hne (by grind)
  have horth : pair c.slopeFlow c.remainder.fn = 0 := by
    rw [← (kirchhoff_iff_orthogonal hCa).1 h4 c.potential.get]
    refine sum_congr fun i => sum_congr fun j => ?_
    by_cases h : c.remainder.fn i j = 0
    · rw [h]; grind
    · have e : c.slopeFlow i j = c.potential.get j - c.potential.get i := ite_eq_left (hCE i j h)
      rw [e]
  refine ⟨fun i j => by rw [← hg]; exact h3 i j, by rw [← hg]; exact horth, ?_, fun q C k1 k2 k3 k4 i j =>
    hodge_unique k1 hCa k2 hCE k3 h4 (q := q) (q' := c.potential.get)
      (fun i j => by rw [← k4 i j, ← hg]; exact h3 i j) i j⟩
  have e : pair c.flow.fn c.flow.fn = (pair c.slopeFlow c.slopeFlow + 2 * pair c.slopeFlow c.remainder.fn) +
      pair c.remainder.fn c.remainder.fn := by
    unfold pair cost
    rw [← mul_sum, ← sum_add, ← sum_add]
    refine sum_congr fun i => ?_
    rw [← mul_sum, ← sum_add, ← sum_add]
    exact sum_congr fun j => by rw [h3 i j]; grind
  rw [e, horth, h5, h6]; grind

end HodgeCert

/-! ## Precision and response -/

/-- A weighted current in a steady state, with its variance and dissipation. -/
structure PrecisionCert (n : Nat) where
  rates : Table n n
  weight : Row n
  count : Table n n
  current : Rat
  variance : Rat
  loss : Rat
  tight : Bool

namespace PrecisionCert
variable {n : Nat} (c : PrecisionCert n)

def faults : List Tag :=
  rateFaults c.rates ++
  need (decide (∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (Stationary c.rates.fn c.weight.get)) .notSteady ++
  need (decide (∀ i j, c.count.fn i j = -c.count.fn j i)) .countAsymmetric ++
  need (decide (observed c.rates.fn c.weight.get c.count.fn = c.current)) .currentMismatch ++
  need (decide (EqTransport.variance c.rates.fn c.weight.get c.count.fn = c.variance)) .varianceMismatch ++
  need (decide (dissipation c.rates.fn c.weight.get = c.loss)) .lossMismatch ++
  need (decide (c.tight = decide (c.current * c.current = 1 / 2 * c.variance * c.loss))) .verdictMismatch

structure Claim : Prop where
  values : observed c.rates.fn c.weight.get c.count.fn = c.current ∧
    EqTransport.variance c.rates.fn c.weight.get c.count.fn = c.variance ∧
    dissipation c.rates.fn c.weight.get = c.loss
  bound : c.current * c.current ≤ 1 / 2 * c.variance * c.loss
  ratio : c.current ≠ 0 → 2 ≤ c.variance / (c.current * c.current) * c.loss
  tight_iff : 0 < c.variance → (c.tight = true ↔ ∃ t, ∀ i j, i < j →
    EqTransport.current c.rates.fn c.weight.get i j =
      t * (c.count.fn i j * traffic c.rates.fn c.weight.get i j))

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, rateFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, _⟩, _⟩, h5⟩, h6⟩, h7⟩, h8⟩ := h
  have hb := precision_bound h1 h2 c.count.fn
  have hr := uncertainty_bound h1 h2 (c := c.count.fn)
  have ht := precision_tight_iff h1 h2 (c := c.count.fn)
  rw [h5, h6, h7] at hb hr ht
  exact ⟨⟨h5, h6, h7⟩, hb, hr, fun hV => by rw [h8, decide_eq_true_eq]; exact ht hV⟩

end PrecisionCert

/-- Response of a steady network between terminals, with the answers that prove it. -/
structure ResponseCert (n : Nat) where
  rates : Table n n
  weight : Row n
  parent : Vector (Fin n) n
  terminals : Vector Bool n
  answer : Table n n
  matrix : Table n n
  reciprocal : Bool

namespace ResponseCert
variable {n : Nat} (c : ResponseCert n)

abbrev Terminal (i : Fin n) : Prop := c.terminals.get i = true

def faults : List Tag :=
  rateFaults c.rates ++
  need (decide (∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (Stationary c.rates.fn c.weight.get)) .notSteady ++
  need (decide (∀ i : Fin n, 0 < i.val → c.parent.get i < i ∧ 0 < c.rates.fn (c.parent.get i) i)) .notConnected ++
  need (decide (∃ i, c.Terminal i)) .terminalMissing ++
  need (decide (∀ b, c.Terminal b → ∀ i, c.Terminal i → c.answer.fn b i = spike b i)) .answerNotFixed ++
  need (decide (∀ b, c.Terminal b → ∀ i, ¬ c.Terminal i →
    respond (flux c.rates.fn c.weight.get) (c.answer.fn b) i = 0)) .answerLeaks ++
  need (decide (∀ a b, c.Terminal a → c.Terminal b →
    transport (flux c.rates.fn c.weight.get) c.answer.fn a b = c.matrix.fn a b)) .matrixMismatch ++
  need (decide (c.reciprocal = decide (∀ a b, c.Terminal a → c.Terminal b →
    c.matrix.fn a b = c.matrix.fn b a))) .verdictMismatch

structure Claim : Prop where
  currents : ∀ g x, Extends (flux c.rates.fn c.weight.get) c.Terminal g x → ∀ a, c.Terminal a →
    respond (flux c.rates.fn c.weight.get) x a = sum fun b => if c.Terminal b then c.matrix.fn a b * g b else 0
  positive : ∀ g : Vec n,
    0 ≤ sum fun a => sum fun b => if c.Terminal a ∧ c.Terminal b then g a * c.matrix.fn a b * g b else 0
  verdict : c.reciprocal = true ↔ ∀ a b, c.Terminal a → c.Terminal b → c.matrix.fn a b = c.matrix.fn b a
  balanced : Balanced c.rates.fn c.weight.get → c.reciprocal = true

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, rateFaults_nil, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, r, hr⟩, h6⟩, h7⟩, h8⟩, h9⟩ := h
  have hf := flux_isFlux h1 h2 h3
  have hc : Connected (Link (flux c.rates.fn c.weight.get)) :=
    connected_of_parents hf.undo (par := c.parent.get) (fun i hi => (h4 i hi).1)
      fun i hi => (flux_pos h2).2 (h4 i hi).2
  have hX : IsAnswer (flux c.rates.fn c.weight.get) c.Terminal c.answer.fn := fun b hb => ⟨h6 b hb, h7 b hb⟩
  have hv : c.reciprocal = true ↔ ∀ a b, c.Terminal a → c.Terminal b → c.matrix.fn a b = c.matrix.fn b a := by
    rw [h9, decide_eq_true_eq]
  refine ⟨fun g x hx a ha => ?_, fun g => ?_, hv, fun hb => hv.2 fun a b ha hb' => ?_⟩
  · rw [transport_linear hf hc hr hX hx a]
    refine sum_congr fun b => ?_
    by_cases hb : c.Terminal b
    · rw [ite_eq_left hb, ite_eq_left hb, h8 a b ha hb]
    · rw [ite_eq_right hb, ite_eq_right hb]
  · obtain ⟨x, k1, k2⟩ := dirichlet_exists hf hc hr g fun _ => 0
    have h10 := transport_power hf hc hr hX ⟨k1, k2⟩
    have h11 := power_nonneg hf x
    rw [← h10] at h11
    refine Rat.le_trans h11 (sum_le fun a => sum_le fun b => ?_)
    by_cases hab : c.Terminal a ∧ c.Terminal b
    · rw [ite_eq_left hab, ite_eq_left hab, h8 a b hab.1 hab.2]; exact Rat.le_refl
    · rw [ite_eq_right hab, ite_eq_right hab]; exact Rat.le_refl
  · rw [← h8 a b ha hb', ← h8 b a hb' ha]
    exact reciprocity (fun i j => hb i j) hX ha hb'

end ResponseCert

end EqTransport
