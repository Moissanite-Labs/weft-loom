import Transfer.Source.Immunize
import Transfer.Source.Bracket
import Transfer.Source.Shell
import Transfer.Source.Hypercycle
import Transfer.Source.RAF
/-
Certificates as plain data, checkers that list every fault, and soundness: an empty fault list implies
the mathematical claim.
-/
namespace BioThreshold

/-- Faults a checker can report. -/
inductive Tag where
  | entryNegative | weightNotPositive | weightNegative | weightZero | factorRange | witnessFails
  | eigenFails | thresholdMismatch | sizeNotPositive | allocationRange | minorantFails
  | multiplierNegative | dualFails | growthFails | doseMismatch | floorMismatch | notCheaper
  | rateNegative | rootMismatch | noOutbreak | multiplierFails | hubTooLarge | uniformMismatch
  | rateRange | ratioMismatch | levelMismatch | verdictMismatch | selfTransmission
  | stateRange | crossingWrong | peakBracket | horizonShort | finalBracket
  | keepRange | bestNotProved | rivalTooGood | lateTimings
  | fidelityRange | fitnessOrder | ceilingTooHigh | ceilingTooLow
  | notAbove | notBeyond | profileNotPositive | envelopeFails | foldTooLarge
  | indexRange | maximalMismatch | emptyClaim | stageNotClosed | notPeeled
  | benefitOrder | populationRange | boundMismatch | cellRange | meanMismatch | nextMismatch
  | varianceMismatch | covarianceMismatch | lossMismatch | founderRange | poolRange | floorFails
  deriving DecidableEq, Repr

/-- Report `t` unless `b` holds. -/
def need (b : Bool) (t : Tag) : List Tag := if b then [] else [t]

theorem need_nil {b : Bool} {t : Tag} : need b t = [] ↔ b = true := by cases b <;> simp [need]

abbrev Row (n : Nat) := Vector Rat n
abbrev Table (n : Nat) := Vector (Row n) n

def Table.fn {n : Nat} (m : Table n) : Mat n := fun i j => (m.get i).get j

def nonnegB {n : Nat} (m : Table n) : Bool := decide (∀ i j, 0 ≤ m.fn i j)

/-! ## Spread on contact networks -/

/-- Extinction: a positive weighting that loses the factor `g` in every generation. -/
structure ExtinctionCert (n : Nat) where
  matrix : Table n
  weight : Row n
  factor : Rat

namespace ExtinctionCert
variable {n : Nat} (c : ExtinctionCert n)

def faults : List Tag :=
  need (nonnegB c.matrix) .entryNegative ++
  need (decide (∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (0 ≤ c.factor ∧ c.factor < 1)) .factorRange ++
  need (decide (∀ j, vecMul c.weight.get c.matrix.fn j ≤ c.factor * c.weight.get j)) .witnessFails

structure Claim : Prop where
  decay : ∀ x : Vec n, (∀ i, 0 ≤ x i) → ∀ t,
    dot c.weight.get (iter c.matrix.fn x t) ≤ c.factor ^ t * dot c.weight.get x
  cleared : ∀ x : Vec n, (∀ i, 0 ≤ x i) → ∀ i, Vanishes fun t => iter c.matrix.fn x t i

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, nonnegB, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3, h4⟩, h5⟩ := h
  refine ⟨fun x hx t => extinction h1 h3 h5 hx t, fun x hx i => ?_⟩
  refine Subcritical.vanishes h1 ⟨_, h2, fun j => lt_of_le_of_lt (h5 j) ?_⟩ hx i
  have := Rat.mul_lt_mul_of_pos_right h4 (h2 j); grind

end ExtinctionCert

/-- Outbreak: a profile that gains the factor `l` in every generation. -/
structure OutbreakCert (n : Nat) where
  matrix : Table n
  profile : Row n
  factor : Rat

namespace OutbreakCert
variable {n : Nat} (c : OutbreakCert n)

def faults : List Tag :=
  need (nonnegB c.matrix) .entryNegative ++
  need (decide (∀ i, 0 ≤ c.profile.get i)) .weightNegative ++
  need (decide (∃ i, 0 < c.profile.get i)) .weightZero ++
  need (decide (1 < c.factor)) .factorRange ++
  need (decide (∀ i, c.factor * c.profile.get i ≤ mulVec c.matrix.fn c.profile.get i)) .witnessFails

structure Claim : Prop where
  growth : ∀ t i, c.factor ^ t * c.profile.get i ≤ iter c.matrix.fn c.profile.get t i
  unbounded : ∃ i, Diverges fun t => iter c.matrix.fn c.profile.get t i
  uncontrolled : ¬ Subcritical c.matrix.fn

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, nonnegB, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  refine ⟨outbreak h1 (by grind) h5, h3.imp fun i hi => outbreak_diverges h1 h4 h5 hi, ?_⟩
  refine (not_subcritical_iff h1).2 ⟨_, h2, h3, fun i => Rat.le_trans ?_ (h5 i)⟩
  have := mul_le_right (Rat.le_of_lt h4) (h2 i); grind

end OutbreakCert

/-- Uniform immunization with an exact left eigenvector. -/
structure UniformCert (n : Nat) where
  matrix : Table n
  weight : Row n
  number : Rat
  threshold : Rat

namespace UniformCert
variable {n : Nat} (c : UniformCert n)

def faults : List Tag :=
  need (nonnegB c.matrix) .entryNegative ++
  need (decide (0 < n ∧ ∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (∀ j, vecMul c.weight.get c.matrix.fn j = c.number * c.weight.get j)) .eigenFails ++
  need (decide (1 < c.number)) .noOutbreak ++
  need (decide (1 - 1 / c.number = c.threshold)) .thresholdMismatch

structure Claim : Prop where
  sharp : ∀ p, p ≤ 1 → (Subcritical (scale (1 - p) c.matrix.fn) ↔ c.threshold < p)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, nonnegB, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h0, h2⟩, h3⟩, h4⟩, h5⟩ := h
  exact ⟨fun p hp => by rw [← h5]; exact uniform_threshold h1 h0 (by grind) h2 h3 hp⟩

end UniformCert

/-- Targeted immunization: an allocation that works, a floor that no allocation can beat, and the
price of uniform coverage. -/
structure TargetedCert (n : Nat) where
  matrix : Table n
  sizes : Row n
  cover : Row n
  weight : Row n
  minorants : List (Rat × Row n × Row n)
  slack : Row n
  profile : Row n
  growth : Rat
  doses : Rat
  floor : Rat
  uniform : Rat

namespace TargetedCert
variable {n : Nat} (c : TargetedCert n)

def mult (k : Fin c.minorants.length) : Rat := (c.minorants.get k).1
def left (k : Fin c.minorants.length) : Vec n := (c.minorants.get k).2.1.get
def right (k : Fin c.minorants.length) : Vec n := (c.minorants.get k).2.2.get

def faults : List Tag :=
  need (nonnegB c.matrix) .entryNegative ++
  need (decide (∀ i, 0 < c.sizes.get i)) .sizeNotPositive ++
  need (decide (∀ i, 0 ≤ c.cover.get i ∧ c.cover.get i ≤ 1)) .allocationRange ++
  need (decide (∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (∀ j, vecMul c.weight.get (treat c.cover.get c.matrix.fn) j < c.weight.get j)) .witnessFails ++
  need (decide (∀ k i, 0 ≤ c.left k i ∧ 0 ≤ c.right k i ∧ ∀ j, c.left k i * c.right k j ≤ c.matrix.fn i j))
    .minorantFails ++
  need (decide ((∀ k, 0 ≤ c.mult k) ∧ ∀ i, 0 ≤ c.slack.get i)) .multiplierNegative ++
  need (decide (∀ i, (sum fun k => c.mult k * (c.left k i * c.right k i)) ≤ c.sizes.get i + c.slack.get i))
    .dualFails ++
  need (decide ((∀ i, 0 ≤ c.profile.get i) ∧ 1 < c.growth ∧
    ∀ i, c.growth * c.profile.get i ≤ mulVec c.matrix.fn c.profile.get i)) .growthFails ++
  need (decide (∃ i, 0 < c.profile.get i)) .weightZero ++
  need (decide (dose c.sizes.get c.cover.get = c.doses)) .doseMismatch ++
  need (decide ((sum fun k => c.mult k * ((sum fun i => c.left k i * c.right k i) - 1)) - sum c.slack.get
    = c.floor)) .floorMismatch ++
  need (decide (sum c.sizes.get * (1 - 1 / c.growth) = c.uniform)) .uniformMismatch ++
  need (decide (c.doses < c.uniform)) .notCheaper

structure Claim : Prop where
  controls : Controls c.matrix.fn c.cover.get
  cost : dose c.sizes.get c.cover.get = c.doses
  floor : ∀ q, Allocation q → Controls c.matrix.fn q → c.floor ≤ dose c.sizes.get q
  uniform : ∀ u, 0 ≤ u → u ≤ 1 → Controls c.matrix.fn (fun _ => u) →
    c.uniform < dose c.sizes.get fun _ => u
  cheaper : c.doses < c.uniform

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, nonnegB, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, _⟩, h4⟩, h5⟩, h6⟩, h7, h8⟩, h9⟩, h10, h11, h12⟩, h13⟩, h14⟩, h15⟩, h16⟩, h17⟩ := h
  refine ⟨⟨_, h4, h5⟩, h14, fun q hq hc => ?_, fun u h0 hu hc => ?_, h17⟩
  · rw [← h15]
    exact dose_floor h1 (fun k i => (h6 k i).1) (fun k i => (h6 k i).2.1)
      (fun k i j => (h6 k i).2.2 j) h7 h8 h9 hq hc
  · obtain ⟨i, _, hi⟩ := some_group_above h1 (show 0 < c.growth by grind) h10 h13 h12
      (fun _ => ⟨h0, hu⟩) hc
    rw [dose_uniform, ← h16]
    exact Rat.mul_lt_mul_of_pos_left hi (sum_pos (fun i => Rat.le_of_lt (h2 i)) i (h2 i))

end TargetedCert

/-- A hub with leaves: the exact minimum dose. -/
structure StarCert (n : Nat) where
  toHub : Row n
  toLeaf : Row n
  sizes : Row (n + 1)
  multiplier : Rat
  root : Rat
  floor : Rat
  uniform : Rat

namespace StarCert
variable {n : Nat} (c : StarCert n)

def faults : List Tag :=
  need (decide (∀ j, 0 ≤ c.toHub.get j ∧ 0 ≤ c.toLeaf.get j)) .rateNegative ++
  need (decide (∀ i, 0 < c.sizes.get i)) .sizeNotPositive ++
  need (decide ((sum fun j => c.toHub.get j * c.toLeaf.get j) = c.root * c.root)) .rootMismatch ++
  need (decide (1 < c.root)) .noOutbreak ++
  need (decide (∀ j : Fin n, c.multiplier * (c.toHub.get j * c.toLeaf.get j) ≤ c.sizes.get j.succ))
    .multiplierFails ++
  need (decide (c.sizes.get 0 ≤ c.multiplier * (c.root * c.root))) .hubTooLarge ++
  need (decide (c.sizes.get 0 * (1 - 1 / (c.root * c.root)) = c.floor)) .floorMismatch ++
  need (decide (sum c.sizes.get * (1 - 1 / c.root) = c.uniform)) .uniformMismatch ++
  need (decide (c.floor < c.uniform)) .notCheaper

structure Claim : Prop where
  floor : ∀ q, Allocation q → Controls (star c.toHub.get c.toLeaf.get) q → c.floor < dose c.sizes.get q
  attained : ∀ e : Rat, 0 < e → ∃ q, Allocation q ∧ Controls (star c.toHub.get c.toLeaf.get) q ∧
    dose c.sizes.get q < c.floor + e
  uniform : ∀ u, 0 ≤ u → u ≤ 1 → Controls (star c.toHub.get c.toLeaf.get) (fun _ => u) →
    c.uniform < dose c.sizes.get fun _ => u
  cheaper : c.floor < c.uniform

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩ := h
  have hf := fun j => (h1 j).1
  have hh := fun j => (h1 j).2
  have hS1 : 1 < c.root * c.root := by
    have := Rat.mul_lt_mul_of_pos_right h4 (show 0 < c.root by grind); grind
  refine ⟨fun q hq hc => ?_, fun e he => ?_, fun u h0 hu hc => ?_, h9⟩
  · rw [← h7]
    exact star_minimum_dose hf hh h3 (Rat.le_of_lt hS1) (h2 0) h5 h6 hq hc
  · have hS0 : 0 < c.root * c.root := by grind
    generalize c.root * c.root = S at *
    have hq0 : 0 < 1 / S := div_pos (by decide) hS0
    have hq1 : 1 / S < 1 := by rw [div_lt_iff hS0]; grind
    have hc0 := h2 0
    have hd0 : 0 < e / (2 * c.sizes.get 0) := div_pos he (by grind)
    have hd1 := div_mul_self (a := e) (show 0 < 2 * c.sizes.get 0 by grind)
    generalize e / (2 * c.sizes.get 0) = d at *
    have hq : 0 ≤ 1 - 1 / S + min (1 / S) d ∧ 1 - 1 / S + min (1 / S) d ≤ 1 := by grind
    refine ⟨hubOnly (1 - 1 / S + min (1 / S) d), fun i => ?_, ?_, ?_⟩
    · refine Fin.cases hq (fun j => ?_) i
      exact ⟨Rat.le_refl, by show (0 : Rat) ≤ 1; decide⟩
    · exact (hubOnly_controls_iff hf hh h3 hS0 hq.1 hq.2).2 (by grind)
    · rw [dose_hubOnly, ← h7]
      have := mul_le_left (show min (1 / S) d ≤ d by grind) (Rat.le_of_lt hc0)
      grind
  · rw [dose_uniform, ← h8]
    exact Rat.mul_lt_mul_of_pos_left ((star_uniform_iff hf hh h3 (by grind) h0 hu).1 hc)
      (sum_pos (fun i => Rat.le_of_lt (h2 i)) 0 (h2 0))

end StarCert

/-! ## Epidemics -/

/-- One group without lasting immunity. -/
structure SisCert where
  transmission : Rat
  recovery : Rat
  ratio : Rat
  level : Rat
  extinct : Bool

namespace SisCert
variable (c : SisCert)

def faults : List Tag :=
  need (decide (0 ≤ c.transmission ∧ c.transmission ≤ 1 ∧ 0 < c.recovery ∧ c.recovery ≤ 1)) .rateRange ++
  need (decide (c.transmission / c.recovery = c.ratio)) .ratioMismatch ++
  need (decide ((if c.transmission ≤ c.recovery then 0 else 1 - c.recovery / c.transmission) = c.level))
    .levelMismatch ++
  need (decide (c.ratio ≤ 1) == c.extinct) .verdictMismatch

structure Claim : Prop where
  threshold : c.extinct = true ↔ ∀ x, 0 ≤ x → x ≤ 1 → Vanishes (orbit (sis c.transmission c.recovery) x)
  endemic : c.extinct = false → 0 < c.level ∧ ∀ x, 0 < x → x ≤ 1 →
    Tends (orbit (sis c.transmission c.recovery) x) c.level

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, beq_iff_eq] at h
  obtain ⟨⟨⟨⟨h1, h2, h3, h4⟩, h5⟩, h6⟩, h7⟩ := h
  have ht := sis_threshold h1 h2 h3 h4
  rw [h5] at ht
  refine ⟨?_, fun he => ?_⟩
  · rw [ht, ← h7, decide_eq_true_iff]
  · have hn : ¬ c.ratio ≤ 1 := by rw [he] at h7; exact of_decide_eq_false h7
    have hlt : c.recovery < c.transmission := by
      rw [← h5, div_le_iff h3] at hn; grind
    rw [ite_eq_right (Rat.not_le.2 hlt)] at h6
    have hb : 0 < c.transmission := by grind
    refine ⟨?_, fun x h0 h1 => by rw [← h6]; exact sis_endemic h2 h3 hlt h0 h1⟩
    have := (div_lt_iff (c := 1) hb).2 (show c.recovery < 1 * c.transmission by grind)
    grind

end SisCert

/-- Several groups without lasting immunity, with an exact left eigenvector. -/
structure NetworkCert (n : Nat) where
  matrix : Table n
  recovery : Row n
  weight : Row n
  number : Rat
  extinct : Bool

namespace NetworkCert
variable {n : Nat} (c : NetworkCert n)

def faults : List Tag :=
  need (nonnegB c.matrix) .entryNegative ++
  need (decide (∀ i, 0 < c.recovery.get i ∧ c.recovery.get i + sum (c.matrix.fn i) ≤ 1)) .rateRange ++
  need (decide (∀ i, 0 < c.matrix.fn i i)) .selfTransmission ++
  need (decide (0 < n ∧ ∀ i, 0 < c.weight.get i)) .weightNotPositive ++
  need (decide (∀ j, vecMul c.weight.get (ngm c.matrix.fn c.recovery.get) j = c.number * c.weight.get j))
    .eigenFails ++
  need (decide (c.number ≤ 1) == c.extinct) .verdictMismatch

structure Claim : Prop where
  threshold : c.extinct = true ↔ ∀ x : Vec n, Box x → ∀ i,
    Vanishes fun t => orbit (hsis c.matrix.fn c.recovery.get) x t i

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, nonnegB, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, beq_iff_eq] at h
  obtain ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h0, h4⟩, h5⟩, h6⟩ := h
  refine ⟨?_⟩
  rw [hsis_threshold h0 h1 (fun i => (h2 i).1) (fun i => (h2 i).2) h3 h4 h5, ← h6, decide_eq_true_iff]

end NetworkCert

/-- An epidemic with lasting immunity: step of the peak, bracket of the peak, bracket of the final
susceptible fraction. -/
structure SirCert where
  transmission : Rat
  recovery : Rat
  susceptible : Rat
  infected : Rat
  digits : Nat
  peakStep : Nat
  peakLow : Rat
  peakHigh : Rat
  horizon : Nat
  finalLow : Rat
  finalHigh : Rat

namespace SirCert
open Sir
variable (c : SirCert)

def herd : Rat := c.recovery / c.transmission
def start : Sir := ⟨c.susceptible, c.infected, 1 - c.susceptible - c.infected⟩
def at_ (t : Nat) : Br :=
  orbit (Br.next c.digits c.transmission c.recovery) (Br.point c.susceptible c.infected) t

def ratesB (b g : Rat) : Bool := decide (0 < b ∧ b ≤ 1 ∧ 0 < g ∧ g ≤ 1)
def stateB (s i : Rat) : Bool := decide (0 < s ∧ 0 < i ∧ s + i ≤ 1)

def faults : List Tag :=
  need (ratesB c.transmission c.recovery) .rateRange ++
  need (stateB c.susceptible c.infected) .stateRange ++
  need (decide (c.herd < c.susceptible)) .noOutbreak ++
  need (decide (0 < c.peakStep ∧ (c.at_ c.peakStep).su ≤ c.herd ∧ c.herd < (c.at_ (c.peakStep - 1)).sl))
    .crossingWrong ++
  need (decide (c.peakLow ≤ (c.at_ c.peakStep).il ∧ (c.at_ c.peakStep).iu ≤ c.peakHigh)) .peakBracket ++
  need (decide ((c.at_ c.horizon).su < c.herd ∧ (c.at_ c.horizon).iu < c.herd - (c.at_ c.horizon).su))
    .horizonShort ++
  need (decide (c.finalLow ≤ (c.at_ c.horizon).tail c.herd ∧ (c.at_ c.horizon).su ≤ c.finalHigh ∧
    c.finalHigh < c.herd)) .finalBracket

structure Claim : Prop where
  crossing : Crossing c.transmission c.recovery c.start c.peakStep
  peak : ∀ t, (orbit (Sir.step c.transmission c.recovery) c.start t).i
    ≤ (orbit (Sir.step c.transmission c.recovery) c.start c.peakStep).i
  peakLow : c.peakLow ≤ (orbit (Sir.step c.transmission c.recovery) c.start c.peakStep).i
  peakHigh : (orbit (Sir.step c.transmission c.recovery) c.start c.peakStep).i ≤ c.peakHigh
  final : ∀ t, c.horizon ≤ t → c.finalLow ≤ (orbit (Sir.step c.transmission c.recovery) c.start t).s ∧
    (orbit (Sir.step c.transmission c.recovery) c.start t).s ≤ c.finalHigh
  overshoot : c.finalHigh < c.herd

theorem crossing_of_step {b g : Rat} {x : Sir} (hr : Rates b g) (hv : Valid x) {T : Nat} (h0 : 0 < T)
    (h1 : (orbit (Sir.step b g) x T).s ≤ g / b) (h2 : g / b < (orbit (Sir.step b g) x (T - 1)).s) :
    Crossing b g x T :=
  ⟨h1, fun _ hu => lt_of_lt_of_le h2 (s_antitone hr hv (by omega))⟩

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, ratesB, stateB, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨a1, a2, a3, a4⟩, b1, b2, b3⟩, _⟩, h0, h4, h5⟩, h6, h7⟩, h8, h9⟩, h10, h11, h12⟩ := h
  have hr : Rates c.transmission c.recovery := ⟨a1, a2, a3, a4⟩
  have hv : Valid c.start := ⟨Rat.le_of_lt b1, Rat.le_of_lt b2, by
    show 0 ≤ 1 - c.susceptible - c.infected; grind, by
    show c.susceptible + c.infected + (1 - c.susceptible - c.infected) = 1; grind⟩
  have he : ∀ t, Encl (c.at_ t) (orbit (Sir.step c.transmission c.recovery) c.start t) :=
    fun t => (Encl.point hv).orbit hr hv c.digits t
  have hc : Crossing c.transmission c.recovery c.start c.peakStep :=
    crossing_of_step hr hv h0 (Rat.le_trans (he _).su h4) (lt_of_lt_of_le h5 (he _).sl)
  refine ⟨hc, hc.peak hr hv, Rat.le_trans h6 (he _).il, Rat.le_trans (he _).iu h7, fun t ht => ?_, h12⟩
  obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le ht
  constructor
  · rw [orbit_add]
    exact Rat.le_trans h10 ((he c.horizon).tail hr (hv.orbit hr _) h8 h9 k)
  · exact Rat.le_trans (Rat.le_trans (s_antitone hr hv ht) (he c.horizon).su) h11

end SirCert

/-- One-off isolation of the fraction `1 - keep` of current cases: one timing beats all others. -/
structure TimingCert where
  transmission : Rat
  recovery : Rat
  susceptible : Rat
  infected : Rat
  keep : Rat
  digits : Nat
  peakStep : Nat
  best : Nat
  last : Nat
  horizon : Nat
  level : Rat

namespace TimingCert
open Sir SirCert
variable (c : TimingCert)

def herd : Rat := c.recovery / c.transmission
def start : Sir := ⟨c.susceptible, c.infected, 1 - c.susceptible - c.infected⟩
def at_ (t : Nat) : Br :=
  orbit (Br.next c.digits c.transmission c.recovery) (Br.point c.susceptible c.infected) t
/-- Bracket at the horizon when cases are isolated at step `u`. -/
def late (u : Nat) : Br :=
  orbit (Br.next c.digits c.transmission c.recovery) ((c.at_ u).isolate c.keep) c.horizon
/-- The run in which cases are isolated at step `u`, counted from that step. -/
def run (u t : Nat) : Sir :=
  orbit (Sir.step c.transmission c.recovery)
    (isolate c.keep (orbit (Sir.step c.transmission c.recovery) c.start u)) t

def faults : List Tag :=
  need (ratesB c.transmission c.recovery) .rateRange ++
  need (stateB c.susceptible c.infected) .stateRange ++
  need (decide (0 < c.keep ∧ c.keep ≤ 1)) .keepRange ++
  need (decide (0 < c.peakStep ∧ (c.at_ c.peakStep).su ≤ c.herd ∧ c.herd < (c.at_ (c.peakStep - 1)).sl))
    .crossingWrong ++
  need (decide ((c.late c.best).su < c.herd ∧ (c.late c.best).iu < c.herd - (c.late c.best).su ∧
    c.level ≤ (c.late c.best).tail c.herd)) .bestNotProved ++
  need (decide (∀ u : Fin (c.last + 1), u.val ≠ c.best → (c.late u.val).su < c.level)) .rivalTooGood ++
  need (decide (c.best ≤ c.last ∧ (c.at_ (c.last + 1)).su < c.level)) .lateTimings

structure Claim : Prop where
  crossing : Crossing c.transmission c.recovery c.start c.peakStep
  best : ∀ t, c.level ≤ (c.run c.best t).s
  rivals : ∀ u, u ≠ c.best → ∃ T, ∀ t, T ≤ t → (c.run u t).s < c.level

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, ratesB, stateB, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨a1, a2, a3, a4⟩, b1, b2, b3⟩, k0, k1⟩, h0, h4, h5⟩, h6, h7, h8⟩, h9⟩, _, h11⟩ := h
  have hr : Rates c.transmission c.recovery := ⟨a1, a2, a3, a4⟩
  have hv : Valid c.start := ⟨Rat.le_of_lt b1, Rat.le_of_lt b2, by
    show 0 ≤ 1 - c.susceptible - c.infected; grind, by
    show c.susceptible + c.infected + (1 - c.susceptible - c.infected) = 1; grind⟩
  have he : ∀ t, Encl (c.at_ t) (orbit (Sir.step c.transmission c.recovery) c.start t) :=
    fun t => (Encl.point hv).orbit hr hv c.digits t
  have hv' : ∀ u, Valid (isolate c.keep (orbit (Sir.step c.transmission c.recovery) c.start u)) :=
    fun u => (hv.orbit hr u).isolate (Rat.le_of_lt k0) k1
  have hl : ∀ u, Encl (c.late u) (c.run u c.horizon) := fun u =>
    ((he u).isolate (Rat.le_of_lt k0) k1 (hv.orbit hr u)).orbit hr (hv' u) c.digits c.horizon
  have hanti : ∀ u {m t : Nat}, m ≤ t → (c.run u t).s ≤ (c.run u m).s := fun u {_ _} hmt =>
    s_antitone hr (hv' u) hmt
  refine ⟨crossing_of_step hr hv h0 (Rat.le_trans (he _).su h4) (lt_of_lt_of_le h5 (he _).sl),
    fun t => ?_, fun u hu => ?_⟩
  · refine Rat.le_trans ?_ (hanti c.best (Nat.le_add_left t c.horizon))
    refine Rat.le_trans h8 ?_
    have := (hl c.best).tail hr ((hv' c.best).orbit hr c.horizon) h6 h7 t
    unfold run
    rw [orbit_add]; exact this
  · by_cases hul : u ≤ c.last
    · refine ⟨c.horizon, fun t ht => ?_⟩
      exact lt_of_le_of_lt (Rat.le_trans (hanti u ht) (hl u).su) (h9 ⟨u, by omega⟩ hu)
    · refine ⟨0, fun t _ => ?_⟩
      refine lt_of_le_of_lt (hanti u (Nat.zero_le t)) ?_
      refine lt_of_le_of_lt ?_ (lt_of_le_of_lt (he (c.last + 1)).su h11)
      exact s_antitone hr hv (by omega)

end TimingCert

/-! ## Mutation and selection -/

/-- Master sequence against the cloud of mutants. -/
structure MasterCert where
  fidelity : Rat
  length : Nat
  master : Rat
  other : Rat
  level : Rat
  persists : Bool

namespace MasterCert
variable (c : MasterCert)

def faults : List Tag :=
  need (decide (0 < c.fidelity ∧ c.fidelity < 1)) .fidelityRange ++
  need (decide (0 < c.other ∧ c.other < c.master)) .fitnessOrder ++
  need (decide (masterLevel (c.fidelity ^ c.length) c.master c.other = c.level)) .levelMismatch ++
  need (decide (c.other < c.fidelity ^ c.length * c.master) == c.persists) .verdictMismatch

structure Claim : Prop where
  positive : c.persists = true ↔ 0 < c.level
  kept : c.persists = true → ∀ x, 0 < x → x ≤ 1 →
    Tends (orbit (eigen (c.fidelity ^ c.length) c.master c.other) x) c.level
  lost : c.persists = false → ∀ x, 0 < x → x ≤ 1 →
    Vanishes (orbit (eigen (c.fidelity ^ c.length) c.master c.other) x)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, beq_iff_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3, h4⟩, h5⟩, h6⟩ := h
  have hQ0 := Rat.pow_pos (n := c.length) h1
  have hQ1 := pow_le_one (Rat.le_of_lt h1) (Rat.le_of_lt h2) c.length
  refine ⟨?_, fun hp x h0 h1 => ?_, fun hp x h0 h1 => ?_⟩
  · rw [← h5, masterLevel_pos_iff h4, ← h6, decide_eq_true_iff]
  · rw [hp] at h6; rw [← h5]
    exact eigen_persists h3 h4 hQ1 (of_decide_eq_true h6) h0 h1
  · rw [hp] at h6
    exact eigen_catastrophe h3 h4 hQ0 (Rat.not_lt.1 (of_decide_eq_false h6)) h0 h1

end MasterCert

/-- The longest genome that a fidelity can maintain. -/
structure LengthCert where
  fidelity : Rat
  superiority : Rat
  longest : Nat

namespace LengthCert
variable (c : LengthCert)

def faults : List Tag :=
  need (decide (0 < c.fidelity ∧ c.fidelity < 1)) .fidelityRange ++
  need (decide (1 < c.superiority)) .fitnessOrder ++
  need (decide (1 < c.superiority * c.fidelity ^ c.longest)) .ceilingTooHigh ++
  need (decide (c.superiority * c.fidelity ^ (c.longest + 1) ≤ 1)) .ceilingTooLow

structure Claim : Prop where
  ceiling : ∀ L : Nat, 1 / c.superiority < c.fidelity ^ L ↔ L ≤ c.longest
  paradox : ∀ (q : Rat) (L : Nat), 0 ≤ q → c.longest < L → 1 / c.superiority < q ^ L → c.fidelity < q

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have hs : 0 < c.superiority := by grind
  have e : ∀ y : Rat, 1 / c.superiority < y ↔ 1 < c.superiority * y := fun y => by
    rw [div_lt_iff hs, Rat.mul_comm]
  have hc := length_ceiling h1 (Rat.le_of_lt h2) hs h4 h5
  exact ⟨fun L => (e _).trans (hc L), fun q L hq hL hlt =>
    longer_needs_fidelity hs hc hq hL ((e _).1 hlt)⟩

end LengthCert

/-! ### A truncated shell table -/

/-- One site added to the first entries of a table. -/
def addSiteT (p : Rat) : Rat → List Rat → List Rat
  | _, [] => []
  | c, x :: l => (c + (1 - p) * x) :: addSiteT p (p * x) l

def freshShellT (q : Rat) (m : Nat) : Nat → List Rat
  | 0 => (List.range m).map fun k => if k = 0 then 1 else 0
  | z + 1 => addSiteT (1 - q) 0 (freshShellT q m z)

/-- The first `m` entries of `shell q a z`. -/
def shellT (q : Rat) (m : Nat) : Nat → Nat → List Rat
  | 0, z => freshShellT q m z
  | a + 1, z => addSiteT q 0 (shellT q m a z)

theorem addSiteT_length (p c : Rat) (l : List Rat) : (addSiteT p c l).length = l.length := by
  induction l generalizing c with
  | nil => rfl
  | cons x l ih => simp [addSiteT, ih]

theorem addSiteT_getD (p c : Rat) (l : List Rat) (k : Nat) (hk : k < l.length) :
    (addSiteT p c l).getD k 0 = (1 - p) * l.getD k 0 + if k = 0 then c else p * l.getD (k - 1) 0 := by
  induction l generalizing c k with
  | nil => simp at hk
  | cons x l ih =>
    cases k with
    | zero => simp [addSiteT]; grind
    | succ k =>
      have := ih (p * x) k (by simpa using hk)
      cases k with
      | zero => simp [addSiteT] at this ⊢; exact this
      | succ k => simp [addSiteT] at this ⊢; exact this

theorem addSiteT_eq {p : Rat} {l : List Rat} {f : Nat → Rat} {m : Nat} (hm : l.length = m)
    (h : ∀ k, k < m → l.getD k 0 = f k) (k : Nat) (hk : k < m) :
    (addSiteT p 0 l).getD k 0 = addSite p f k := by
  rw [addSiteT_getD p 0 l k (by omega)]
  cases k with
  | zero => rw [h 0 hk]; simp only [addSite]; simp; grind
  | succ k => rw [h _ hk, Nat.add_sub_cancel, h k (by omega)]; simp only [addSite]; simp

theorem shellT_length (q : Rat) (m a z : Nat) : (shellT q m a z).length = m := by
  induction a with
  | zero =>
    induction z with
    | zero => simp [shellT, freshShellT]
    | succ z ih => exact (addSiteT_length _ _ _).trans ih
  | succ a ih => exact (addSiteT_length _ _ _).trans ih

theorem shellT_eq (q : Rat) (m a z : Nat) : ∀ k, k < m → (shellT q m a z).getD k 0 = shell q a z k := by
  induction a with
  | zero =>
    induction z with
    | zero => intro k hk; simp [shellT, freshShellT, shell, freshShell, List.getD, hk]
    | succ z ih => exact addSiteT_eq (shellT_length q m 0 z) ih
  | succ a ih => exact addSiteT_eq (shellT_length q m a z) ih

theorem getD_of_lt {α : Type} {l : List α} {i : Nat} (d : α) (h : i < l.length) : l.getD i d = l[i] := by
  simp [List.getD, h]

/-- Largest entry of a list, at least zero. -/
def top (l : List Rat) : Rat := l.foldr max 0

theorem le_top {l : List Rat} {x : Rat} (h : x ∈ l) : x ≤ top l := by
  induction l with
  | nil => cases h
  | cons a l ih =>
    have e : top (a :: l) = max a (top l) := rfl
    rw [e]
    rcases List.mem_cons.1 h with rfl | h
    · grind
    · have := ih h; grind

/-- A small loss of fidelity destroys the master: a floor at the better fidelity and an envelope of the
lowest shells at the worse one. -/
structure CollapseCert where
  length : Nat
  better : Rat
  worse : Rat
  master : Rat
  other : Rat
  profile : List Rat
  level : Rat
  fold : Rat

namespace CollapseCert
variable (c : CollapseCert)

def m : Nat := c.profile.length
def prof (k : Nat) : Rat := if k < c.m then c.profile.getD k 0 else 1
def cols : List (List Rat) :=
  (List.range (c.length + 1)).map fun s => shellT c.worse c.m s (c.length - s)
def entry (k s : Nat) : Rat := (c.cols.getD s []).getD k 0
/-- Worst inflow into shell `k` from a shell outside the profile. -/
def inflow (k : Nat) : Rat := top ((c.cols.drop c.m).map fun l => l.getD k 0) * c.other
def rowOk (k : Nat) : Bool :=
  decide (0 < c.inflow k) &&
  decide (lsum (List.range c.m) (fun s =>
    c.entry k s * ((if s = 0 then c.master else c.other) * c.prof s)) + c.inflow k ≤ c.other * c.prof k)

def faults : List Tag :=
  need (decide (0 < c.worse ∧ c.worse < c.better ∧ c.better < 1)) .fidelityRange ++
  need (decide (0 < c.other ∧ c.other < c.master)) .fitnessOrder ++
  need (decide (c.other < c.better ^ c.length * c.master)) .notAbove ++
  need (decide (c.worse ^ c.length * c.master ≤ c.other)) .notBeyond ++
  need (decide (masterLevel (c.better ^ c.length) c.master c.other = c.level)) .levelMismatch ++
  need (decide (0 < c.m ∧ c.m ≤ c.length) && c.profile.all fun x => decide (0 < x)) .profileNotPositive ++
  need ((List.range c.m).all c.rowOk) .envelopeFails ++
  need (decide (c.fold * c.prof 0 < c.level)) .foldTooLarge

/-- Statement about every start in which the master is present. -/
structure Claim : Prop where
  kept : ∀ x : Vec (c.length + 1), Simplex x → 0 < x 0 → ∀ e, 0 < e → ∃ T, ∀ t, T ≤ t →
    c.level - e < orbit (qstep (shellMat c.length c.better) c.master c.other) x t 0
  lost : ∀ x : Vec (c.length + 1), Simplex x → ∀ e, 0 < e → ∃ T, ∀ t, T ≤ t →
    orbit (qstep (shellMat c.length c.worse) c.master c.other) x t 0 < c.prof 0 + e
  gap : c.fold * c.prof 0 < c.level

theorem entry_eq {k s : Nat} (hk : k < c.m) (hs : s ≤ c.length) :
    c.entry k s = shell c.worse s (c.length - s) k := by
  have h : c.cols.getD s [] = shellT c.worse c.m s (c.length - s) := by
    simp [cols, List.getD, Nat.lt_succ_of_le hs]
  rw [entry, h, shellT_eq _ _ _ _ _ hk]

theorem inflow_ge {k s : Nat} (ho : 0 ≤ c.other) (hk : k < c.m) (hs : s ≤ c.length) (hm : c.m ≤ s) :
    shell c.worse s (c.length - s) k * c.other ≤ c.inflow k := by
  rw [← c.entry_eq hk hs]
  refine mul_le_right (le_top (List.mem_map.2 ⟨c.cols.getD s [], ?_, rfl⟩)) ho
  have hl : s < c.cols.length := by simp [cols]; omega
  have h1 : c.cols.getD s [] = (c.cols.drop c.m)[s - c.m]'(by simp; omega) := by
    rw [List.getElem_drop, getD_of_lt _ hl]; congr 1; omega
  rw [h1]; exact List.getElem_mem _

/-- A sum over low shells written with indices or as a list. -/
theorem low_sum {n m : Nat} (hm : m ≤ n) (f : Nat → Rat) :
    (sum fun s : Fin n => if s.val < m then f s.val else 0) = lsum (List.range m) f := by
  induction n generalizing m f with
  | zero => have : m = 0 := by omega
            subst this; rfl
  | succ n ih =>
    rw [sum_last (fun s => if s < m then f s else 0)]
    by_cases h : m ≤ n
    · rw [ih h f, ite_eq_right (by omega)]; grind
    · have : m = n + 1 := by omega
      subst this
      rw [List.range_succ, lsum_append, ← ih (Nat.le_refl n) f, ite_eq_left (Nat.lt_succ_self n)]
      have : (sum fun s : Fin n => if s.val < n + 1 then f s.val else 0)
          = sum fun s : Fin n => if s.val < n then f s.val else 0 :=
        sum_congr fun s => by rw [ite_eq_left (by omega), ite_eq_left s.isLt]
      rw [this, lsum_cons, lsum_nil]; grind

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, Bool.and_eq_true,
    List.all_eq_true, List.mem_range, rowOk] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨h1, h2, h3⟩, h4, h5⟩, h6⟩, _⟩, h8⟩, ⟨hm0, hm⟩, h9⟩, h10⟩, h11⟩ := h
  refine ⟨fun x hx hx0 e he => ?_, fun x hx e he => ?_, h11⟩
  · rw [← h8]; exact shell_persists h4 h5 (by grind) (by grind) h6 hx hx0 he
  · have hprof : ∀ k, 0 < c.prof k := by
      intro k
      unfold prof
      split
      · next hk =>
        have hk' : k < c.profile.length := hk
        rw [getD_of_lt _ hk']; exact h9 _ (List.getElem_mem _)
      · decide
    have hq0 : 0 ≤ c.worse := Rat.le_of_lt h1
    have hq1 : c.worse ≤ 1 := by grind
    exact envelope (M := shellMat c.length c.worse) h4 h5 (shellMat_nonneg hq0 hq1 _)
      (shellMat_total _ _) (X := fun k => c.prof k.val)
      (β := fun k => if k.val < c.m then c.inflow k.val else 1)
      (low := fun k => decide (k.val < c.m)) (fun k => hprof k.val)
      (fun k => by
        show 0 < if k.val < c.m then c.inflow k.val else 1
        split
        · next hk => exact (h10 _ hk).1
        · decide)
      (fun k s hk hs => by
        have hk' : k.val < c.m := of_decide_eq_true hk
        have hs' : ¬ s.val < c.m := of_decide_eq_false hs
        show shell _ _ _ _ * _ ≤ if k.val < c.m then c.inflow k.val else 1
        rw [ite_eq_left hk']
        exact c.inflow_ge (Rat.le_of_lt h4) hk' (by omega) (by omega))
      (decide_eq_true hm0)
      (fun k hk => by
        have hk' : k.val < c.m := of_decide_eq_true hk
        show (sum fun s : Fin (c.length + 1) => _) + (if k.val < c.m then c.inflow k.val else 1) ≤ _
        rw [ite_eq_left hk']
        have e1 : (sum fun s : Fin (c.length + 1) => if decide (s.val < c.m) = true then
            shellMat c.length c.worse k s * ((if s = 0 then c.master else c.other) * c.prof s.val) else 0)
            = sum fun s : Fin (c.length + 1) => if s.val < c.m then
              c.entry k.val s.val * ((if s.val = 0 then c.master else c.other) * c.prof s.val) else 0 := by
          refine sum_congr fun s => ?_
          by_cases hs : s.val < c.m
          · rw [ite_eq_left (decide_eq_true hs), ite_eq_left hs, c.entry_eq hk' (by omega)]
            have : (s = 0) = (s.val = 0) := propext Fin.ext_iff
            simp only [this]; rfl
          · rw [ite_eq_right (by simpa using hs), ite_eq_right hs]
        rw [e1, low_sum (by omega) fun s =>
          c.entry k.val s * ((if s = 0 then c.master else c.other) * c.prof s)]
        exact (h10 _ hk').2)
      hx he (k := 0) (decide_eq_true hm0)

end CollapseCert

/-! ## Catalytic networks and cooperation -/

/-- The largest self-sustaining catalytic subset, given by indices. -/
structure RafCert where
  food : List Nat
  reactions : List Reaction
  maximal : List Nat

namespace RafCert
variable (c : RafCert)

def picked : List Reaction := c.maximal.map fun i => c.reactions.getD i ⟨[], [], []⟩

def faults : List Tag :=
  need (decide (c.maximal ≠ [])) .emptyClaim ++
  need (c.maximal.all fun i => decide (i < c.reactions.length)) .indexRange ++
  need (decide (c.picked = maxRaf c.food c.reactions)) .maximalMismatch

structure Claim : Prop where
  raf : IsRaf c.food c.picked
  inside : ∀ r ∈ c.picked, r ∈ c.reactions
  largest : ∀ T, IsRaf c.food T → (∀ r ∈ T, r ∈ c.reactions) → ∀ r ∈ T, r ∈ c.picked

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, _⟩, h3⟩ := h
  have hne : maxRaf c.food c.reactions ≠ [] := by
    rw [← h3]; intro h'; exact h1 (List.map_eq_nil_iff.1 h')
  exact ⟨h3 ▸ maxRaf_isRaf hne, fun r hr => maxRaf_subset (h3 ▸ hr),
    fun T hT hTS r hr => h3 ▸ raf_subset_maxRaf hT hTS r hr⟩

end RafCert

/-- A finite proof that a network has no self-sustaining catalytic subset. -/
structure ObstructionCert where
  food : List Nat
  reactions : List Reaction
  stages : List (List Nat)

namespace ObstructionCert
variable (c : ObstructionCert)

def faults : List Tag :=
  need (peelOk c.food c.stages c.reactions) .stageNotClosed ++
  need (decide (peel c.stages c.reactions = [])) .notPeeled

structure Claim : Prop where
  empty : maxRaf c.food c.reactions = []
  blocked : ∀ T : List Reaction, T ≠ [] → (∀ r ∈ T, r ∈ c.reactions) →
    ∃ r ∈ T, (∃ m ∈ r.reactants, ¬ Gen c.food T m) ∨ ∀ u ∈ r.catalysts, ¬ Gen c.food T u

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  have h1 := no_raf_of_peel h.1 h.2
  exact ⟨h1, maxRaf_empty_iff.1 h1⟩

end ObstructionCert

/-- Parasite takeover in one well-mixed pool, with an explicit lower bound after `steps` rounds. -/
structure ParasiteCert where
  host : Rat
  parasite : Rat
  hosts : Rat
  parasites : Rat
  steps : Nat
  bound : Rat

namespace ParasiteCert
variable (c : ParasiteCert)

def pool : Nat → Rat × Rat := orbit (mix c.host c.parasite) (c.hosts, c.parasites)

def faults : List Tag :=
  need (decide (0 ≤ c.host ∧ c.host < c.parasite)) .benefitOrder ++
  need (decide (0 < c.hosts ∧ 0 < c.parasites)) .populationRange ++
  need (decide (c.parasites / c.hosts + (c.steps : Rat) * ((c.parasite - c.host) * (c.parasites / c.hosts)
    / (1 + c.host + c.parasites / c.hosts)) = c.bound)) .boundMismatch

structure Claim : Prop where
  reached : c.bound ≤ (c.pool c.steps).2 / (c.pool c.steps).1
  takeover : Diverges fun t => (c.pool t).2 / (c.pool t).1
  extinct : Vanishes fun t => (c.pool t).1 / ((c.pool t).1 + (c.pool t).2)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3, h4⟩, h5⟩ := h
  refine ⟨?_, mix_ratio_diverges (x := (c.hosts, c.parasites)) h1 h2 h3 h4,
    cooperators_vanish (x := (c.hosts, c.parasites)) h1 h2 h3 h4⟩
  rw [← h5]; exact mix_ratio_linear (x := (c.hosts, c.parasites)) h1 h2 h3 h4 c.steps

end ParasiteCert

/-- One growth-and-pooling cycle of compartments under the catalytic growth law. -/
structure CellsCert where
  host : Rat
  parasite : Rat
  groups : List (Rat × Rat)
  before : Rat
  after : Rat
  spread : Rat
  threshold : Rat
  covariance : Rat
  loss : Rat
  rises : Bool

namespace CellsCert
variable (c : CellsCert)

def all : List Cell := cells c.host c.parasite c.groups

def faults : List Tag :=
  need (decide (0 ≤ c.host ∧ c.host < c.parasite)) .benefitOrder ++
  need (decide (c.groups ≠ []) && c.groups.all fun x => decide (0 < x.1 ∧ 0 ≤ x.2 ∧ x.2 ≤ 1)) .cellRange ++
  need (decide (fracBefore c.all = c.before)) .meanMismatch ++
  need (decide (0 < c.before ∧ c.before < 1)) .poolRange ++
  need (decide (fracAfter c.all = c.after)) .nextMismatch ++
  need (decide (variance c.all = c.spread)) .varianceMismatch ++
  need (decide ((c.parasite - c.host) * (c.before * c.before) * (1 - c.before)
    / (c.host * (1 - c.before) + c.parasite * c.before) = c.threshold)) .thresholdMismatch ++
  need (decide (covar c.all = c.covariance)) .covarianceMismatch ++
  need (decide (withinLoss c.all = c.loss)) .lossMismatch ++
  need (decide (c.threshold < c.spread) == c.rises) .verdictMismatch

structure Claim : Prop where
  verdict : c.rises = true ↔ c.before < c.after
  byVariance : c.before < c.after ↔ c.threshold < c.spread
  byPrice : c.before < c.after ↔ c.loss < c.covariance
  insideLoss : ∀ x ∈ c.groups, 0 < x.2 → x.2 < 1 →
    (catalytic c.host c.parasite x.1 x.2).after < (catalytic c.host c.parasite x.1 x.2).before
  global : fracBefore c.all = c.before ∧ fracAfter c.all = c.after

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, Bool.and_eq_true,
    List.all_eq_true, beq_iff_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩, h11⟩, h12⟩ := h
  have hC : Cells c.groups := h3
  have hv := variance_threshold h1 h2 hC h4 h5 h6
  change c.before < fracAfter c.all ↔ _ < variance c.all at hv
  rw [h7, h8, h9] at hv
  have hp := rescue_iff (l := c.all) (cells_total_pos hC) (cells_growth_pos h1 (by grind) hC)
  rw [h4, h7, h10, h11] at hp
  refine ⟨?_, hv, hp, fun x _ h0 h1' => loses_inside h1 h2 h0 h1', h4, h7⟩
  rw [hv, ← h12, decide_eq_true_iff]

end CellsCert

/-- The Price balance for arbitrary compartments. -/
structure PriceCert where
  groups : List Cell
  before : Rat
  after : Rat
  covariance : Rat
  loss : Rat
  rises : Bool

namespace PriceCert
variable (c : PriceCert)

def faults : List Tag :=
  need (decide (c.groups ≠ []) && c.groups.all fun x => decide (0 < x.size ∧ 0 < x.grow ∧
    0 ≤ x.before ∧ x.before ≤ 1 ∧ 0 ≤ x.after ∧ x.after ≤ 1)) .cellRange ++
  need (decide (fracBefore c.groups = c.before)) .meanMismatch ++
  need (decide (fracAfter c.groups = c.after)) .nextMismatch ++
  need (decide (covar c.groups = c.covariance)) .covarianceMismatch ++
  need (decide (withinLoss c.groups = c.loss)) .lossMismatch ++
  need (decide (c.loss < c.covariance) == c.rises) .verdictMismatch

structure Claim : Prop where
  verdict : c.rises = true ↔ c.before < c.after
  balance : avg c.groups Cell.grow * (c.after - c.before) = c.covariance - c.loss

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, Bool.and_eq_true,
    List.all_eq_true, beq_iff_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨h0, h1⟩, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩ := h
  have hN : 0 < total c.groups := lsum_pos h0 fun x hx => (h1 x hx).1
  have hW : 0 < lsum c.groups fun x => x.size * x.grow :=
    lsum_pos h0 fun x hx => Rat.mul_pos (h1 x hx).1 (h1 x hx).2.1
  have hp := price hW
  have hr := rescue_iff hN hW
  rw [h2, h3, h4, h5] at hp hr
  exact ⟨by rw [hr, ← h6, decide_eq_true_iff], hp⟩

end PriceCert

/-- Compartments founded at random by `founders` individuals. -/
structure FounderCert where
  host : Rat
  parasite : Rat
  founders : Nat
  pool : Rat
  next : Rat
  rises : Bool
  floor : Rat

namespace FounderCert
variable (c : FounderCert)

def faults : List Tag :=
  need (decide (0 ≤ c.host ∧ c.host < c.parasite)) .benefitOrder ++
  need (decide (0 < c.founders)) .founderRange ++
  need (decide (0 < c.pool ∧ c.pool < 1)) .poolRange ++
  need (decide ((c.pool + c.host * founderMoment c.founders c.pool)
    / (1 + c.host * founderMoment c.founders c.pool + c.parasite * (c.pool - founderMoment c.founders c.pool))
    = c.next)) .nextMismatch ++
  need (decide (((c.founders : Rat) - 1) * (c.parasite - c.host) * c.pool < c.host) == c.rises)
    .verdictMismatch ++
  need (decide (0 ≤ c.floor ∧ c.floor ≤ c.pool ∧
    ((c.founders : Rat) - 1) * (c.parasite - c.host) * c.floor ≤ c.host)) .floorFails

structure Claim : Prop where
  next : founder c.host c.parasite c.founders c.pool = c.next
  verdict : c.rises = true ↔ c.pool < c.next
  floor : ∀ t, c.floor ≤ orbit (founder c.host c.parasite c.founders) c.pool t

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq, beq_iff_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4, h5⟩, h6⟩, h7⟩, h8, h9, h10⟩ := h
  have hb : 0 ≤ c.parasite := by grind
  have e : founder c.host c.parasite c.founders c.pool = c.next := (founder_eq _ _ h3 _).trans h6
  refine ⟨e, ?_, fun t => (founder_persists h1 hb h3 h8 h10 h9 (Rat.le_of_lt h5) t).1⟩
  rw [← e, founder_rescue_iff h1 hb h3 h4 h5, ← h7, decide_eq_true_iff]

end FounderCert

end BioThreshold
