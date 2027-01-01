import PackingGyroFab.GoldenGaps
import PackingGyroFab.Kissing
import PackingGyroFab.Flip
import PackingGyroFab.Fabrication
import PackingGyroFab.Channel
/-
Certificates as plain data, checkers that list every fault, and soundness: an empty fault list implies
the mathematical claim.
-/
namespace PackingGyroFab

/-- Faults a checker can report. -/
inductive Tag where
  | normMismatch | normNotUnit | inverseFails
  | denominatorNotPositive | missMismatch | verdictMismatch
  | boundNotPositive | boundTooLarge | largestTooSmall
  | angleOutside | pointRepeated | neighbourOutside | firstNotNearest | lastNotNearest | gapMismatch | countMismatch
  | gramNotSymmetric | shortestNotPositive | weightTooSmall | squareNegative | squaresMismatch | boxMismatch
  | vectorRepeated | zeroListed | vectorOutside | contactMismatch | densityMismatch
  | weightNegative | lengthMismatch | tooClose
  | radiiNotOrdered | innerSlips | outerSlips
  | slopeNotPositive | slopeTooLarge | markPassed | markMissing | centreRepeated | centreOffCircle | ballsOverlap
  | cornerOffCircle | edgeEmpty | deficitMismatch
  | massNotPositive | centreOff | axesMixed | momentMismatch | momentsNotOrdered
  | momentumMismatch | energyMismatch | placeMismatch
  | amplitudeNotPositive | firstFails | secondFails | thirdFails
  | frictionNegative | timeNotPositive | stepFails | lossMismatch
  | cellBelowPlate | cellUnsupported
  | blockerMissing | blockerLowest | blockerHeld | blockerBeside
  | cellOutsideStock | cutHitsSolid | stockRemains
  | voidEmpty | voidFilled | voidLeaks
  | supportInSolid | supportRemains
  | restMismatch
  | walkBroken | walkBlocked | endInside
  deriving DecidableEq, Repr

/-- Report `t` unless `b` holds. -/
def need (b : Bool) (t : Tag) : List Tag := if b then [] else [t]

theorem need_nil {b : Bool} {t : Tag} : need b t = [] ↔ b = true := by cases b <;> simp [need]

/-! ## Golden ratio -/

/-- An element of `ℤ[φ]` with its norm and its inverse. -/
structure UnitCert where
  element : ZPhi
  inverse : ZPhi
  norm : Int

namespace UnitCert
variable (c : UnitCert)

def faults : List Tag :=
  need (decide (c.element.norm = c.norm)) .normMismatch ++
  need (decide (c.norm = 1 ∨ c.norm = -1)) .normNotUnit ++
  need (decide (c.element * c.inverse = 1)) .inverseFails

structure Claim : Prop where
  inverse : c.element * c.inverse = 1
  norm : c.element.norm = c.norm
  unit : c.norm = 1 ∨ c.norm = -1
  unique : ∀ y, c.element * y = 1 → y = c.inverse

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  refine ⟨h3, h1, h2, fun y hy => ?_⟩
  have : c.inverse * (c.element * y) = y * (c.element * c.inverse) := by grind
  rw [hy, h3] at this; grind

end UnitCert

/-- How well a fraction `p/q` hits a number of `ℚ(√d)`: the value `q |q θ - p|`, compared with a bound. -/
structure MissCert (d : Nat) where
  angle : Quad d
  p : Int
  q : Int
  miss : Quad d
  bound : Rat
  below : Bool

namespace MissCert
variable {d : Nat} (c : MissCert d)

def faults : List Tag :=
  need (decide (0 < c.q)) .denominatorNotPositive ++
  need (decide (PackingGyroFab.miss c.angle c.p c.q = c.miss)) .missMismatch ++
  need (decide (c.below = decide (c.miss < Quad.ofRat c.bound))) .verdictMismatch

structure Claim : Prop where
  value : PackingGyroFab.miss c.angle c.p c.q = c.miss
  positive : 0 < c.q
  verdict : c.below = true ↔ PackingGyroFab.miss c.angle c.p c.q < Quad.ofRat c.bound

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  exact ⟨h2, h1, by rw [h2, h3, decide_eq_true_eq]⟩

end MissCert

/-- All fractions that hit the golden ratio with `q |q φ - p|` at most `bound` have a denominator at most `largest`. -/
structure FloorCert where
  bound : Rat
  largest : Nat
  separates : Bool

namespace FloorCert
variable (c : FloorCert)

def faults : List Tag :=
  need (decide (0 < c.bound)) .boundNotPositive ++
  need (decide (5 * (c.bound * c.bound) < 1)) .boundTooLarge ++
  need (decide (2 * (c.bound * c.bound) < ((c.largest : Rat) + 1) * (c.largest + 1) * (1 - 5 * (c.bound * c.bound))))
    .largestTooSmall ++
  need (decide (c.separates = decide (1 ≤ 8 * (c.bound * c.bound)))) .verdictMismatch

structure Claim : Prop where
  few : ∀ p q : Int, 0 < q → miss golden p q ≤ Quad.ofRat c.bound → q ≤ c.largest
  many : c.separates = true → ∀ m : Nat, ∃ p q : Int, (m : Int) < q ∧ miss rootTwo p q < Quad.ofRat c.bound

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  constructor
  · intro p q hq hm
    -- the bound for `q` does not depend on the comparison with the root of two
    generalize c.bound = b at h1 h2 h3 hm
    have key : (q : Rat) * q * (1 - 5 * (b * b)) ≤ 2 * (b * b) := by
      have h5 := golden_bound (Quad.ofRat_lt.mpr h1) (by
        have := (Quad.ofRat_lt (d := 5)).mpr h2
        rw [Quad.ofRat_mul, Quad.ofRat_mul] at this; exact this) (golden_finitely_many hq hm)
      apply (Quad.ofRat_le (d := 5)).mp
      have e : (Quad.ofRat ((q : Rat) * q * (1 - 5 * (b * b))) : Quad 5) =
          (q : Quad 5) * (q : Quad 5) * (1 - 5 * (Quad.ofRat b * Quad.ofRat b)) := by
        rw [Quad.ofRat_mul, Quad.ofRat_mul, show Quad.ofRat (1 - 5 * (b * b)) = 1 - 5 * (Quad.ofRat b * Quad.ofRat b : Quad 5) by
          rw [← Quad.ofRat_mul]; ext
          · show (1 : Rat) - 5 * (b * b) = 1 - (5 * (b * b) + (5 : Nat) * (0 * 0)); grind
          · show (0 : Rat) = 0 - (5 * 0 + 0 * (b * b)); grind]; rfl
      have e' : (Quad.ofRat (2 * (b * b)) : Quad 5) = 2 * (Quad.ofRat b * Quad.ofRat b) := by
        rw [Quad.ofRat_mul, Quad.ofRat_mul]; rfl
      rw [e, e']; exact h5
    rcases Int.lt_or_le c.largest q with h5 | h5
    · have h6 : ((c.largest : Rat) + 1) ≤ q := by
        have : (((c.largest : Int) + 1 : Int) : Rat) ≤ q := Rat.intCast_le_intCast.mpr (by omega)
        rwa [cast_succ, Rat.intCast_natCast] at this
      have h7 := Quad.natCast_nonneg c.largest
      have h8 := mul_le_right (c := 1 - 5 * (b * b)) (by grind)
        (sq_mono (a := (c.largest : Rat) + 1) (b := q) (by grind) h6)
      grind
    · exact h5
  · intro hs
    rw [h4, decide_eq_true_eq] at hs
    exact (golden_versus_root_two h1 hs).1

end FloorCert

/-- `points` points `0, θ, 2θ, ...` on a circle of length 1: the neighbours of the point 0 on both sides, their
distances, and how often each distance occurs. -/
structure GapsCert (d : Nat) where
  angle : Quad d
  points : Nat
  first : Nat
  last : Nat
  after : Quad d
  before : Quad d
  counts : Nat × Nat × Nat

namespace GapsCert
variable {d : Nat} (c : GapsCert d)

def faults : List Tag :=
  need (decide (0 ≤ c.angle ∧ c.angle < 1)) .angleOutside ++
  need (decide (∀ k, k < c.points → 0 < k → 0 < spot c.angle k)) .pointRepeated ++
  need (decide ((0 < c.first ∧ c.first < c.points) ∧ (0 < c.last ∧ c.last < c.points))) .neighbourOutside ++
  need (decide (∀ k, k < c.points → 0 < k → spot c.angle c.first ≤ spot c.angle k)) .firstNotNearest ++
  need (decide (∀ k, k < c.points → 0 < k → spot c.angle k ≤ spot c.angle c.last)) .lastNotNearest ++
  need (decide (spot c.angle c.first = c.after ∧ 1 - spot c.angle c.last = c.before)) .gapMismatch ++
  need (decide (c.counts = (c.points - c.first, c.points - c.last, c.first + c.last - c.points))) .countMismatch

structure Claim : Prop where
  nearest : Nearest c.angle c.points c.first c.last
  short : ∀ i, i < c.counts.1 → IsGap c.angle c.points i c.after
  long : ∀ i, i < c.points → c.points - c.counts.2.1 ≤ i → IsGap c.angle c.points i c.before
  joined : ∀ i, c.counts.1 ≤ i → i < c.counts.1 + c.counts.2.2 → IsGap c.angle c.points i (c.after + c.before)
  all : c.counts.1 + c.counts.2.1 + c.counts.2.2 = c.points

theorem sound [Nonsquare d] (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩ := h
  have hn : Nearest c.angle c.points c.first c.last :=
    ⟨h1, fun k a b => h2 k b a, h3.1, h3.2, fun k a b => h4 k b a, fun k a b => h5 k b a⟩
  have hcov := hn.cover
  obtain ⟨⟨h8, h9⟩, h10, h11⟩ := h3
  refine ⟨hn, fun i hi => ?_, fun i hi hb => ?_, fun i ha hb => ?_, ?_⟩
  · rw [h7] at hi; rw [← h6.1]; exact hn.gap_first (by dsimp only at hi; omega)
  · rw [h7] at hb; rw [← h6.2]; exact hn.gap_last hi (by dsimp only at hb; omega)
  · rw [h7] at ha hb; dsimp only at ha hb; rw [← h6.1, ← h6.2]; exact hn.gap_joined (by omega) (by omega)
  · rw [h7]; dsimp only; omega

end GapsCert

/-! ## Packings -/

/-- All shortest vectors of a lattice with their proof, and the squared density up to the factor of the unit ball. -/
structure LatticeCert (n : Nat) where
  gram : List (List Int)
  shortest : Int
  vectors : List (List Int)
  weights : List Rat
  squares : List (List (Rat × List Rat))
  radius : Nat
  contacts : Nat
  density : Rat

namespace LatticeCert
variable {n : Nat} (c : LatticeCert n)

def form : Gram n := mkGram n c.gram
def bounds : Bounds n := mkBounds n c.radius c.weights c.squares

def faults : List Tag :=
  need (decide (∀ i j, c.form i j = c.form j i)) .gramNotSymmetric ++
  need (decide (0 < c.shortest)) .shortestNotPositive ++
  need (decide (∀ i, 0 < c.bounds.weight i ∧
    (c.shortest : Rat) < c.bounds.weight i * ((c.bounds.radius + 1) * (c.bounds.radius + 1)))) .weightTooSmall ++
  need (decide (∀ i, ∀ s ∈ c.bounds.squares i, 0 ≤ s.weight)) .squareNegative ++
  need (decide (∀ i j k, (c.form j k : Rat) = (if j = i then (if k = i then c.bounds.weight i else 0) else 0) +
    total ((c.bounds.squares i).map fun s => s.weight * (s.coeffs j * s.coeffs k)))) .squaresMismatch ++
  need (decide (BoxCheck c.form c.shortest c.vectors c.radius)) .boxMismatch ++
  need (decide c.vectors.Nodup) .vectorRepeated ++
  need (decide (List.ofFn (fun _ : Fin n => (0 : Int)) ∉ c.vectors)) .zeroListed ++
  need (decide (∀ s ∈ c.vectors, s.length = n ∧ ∀ a ∈ s, -(c.radius : Int) ≤ a ∧ a ≤ c.radius)) .vectorOutside ++
  need (decide (c.vectors.length = c.contacts)) .contactMismatch ++
  need (decide (densitySq c.form c.shortest = c.density)) .densityMismatch

structure Claim : Prop where
  shortest : Shortest c.form c.shortest c.vectors
  contacts : c.vectors.length = c.contacts
  density : densitySq c.form c.shortest = c.density
  apart : ∀ u v : Vec n, formZ c.form u = c.shortest → formZ c.form v = c.shortest → u ≠ v →
    2 * inner c.form u.rat v.rat ≤ c.shortest

theorem sound (hn : 0 < n) (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩, h11⟩ := h
  have hs : Shortest c.form c.shortest c.vectors :=
    shortest_of_box (b := c.bounds) h2 hn ⟨h3, h4, h5⟩ h6 h7 h8 h9
  exact ⟨hs, h10, h11, fun u v hu hv hne => sixty_degrees hs h1 hu hv hne⟩

end LatticeCert

/-- Equal discs that touch a disc of the same size: directions `(x, y)` with `x² + weight * y² = length`. -/
structure ContactsCert where
  weight : Rat
  length : Rat
  directions : List (Rat × Rat)
  contacts : Nat
  full : Bool

namespace ContactsCert
variable (c : ContactsCert)

def faults : List Tag :=
  need (decide (0 ≤ c.weight)) .weightNegative ++
  need (decide (0 < c.length)) .shortestNotPositive ++
  need (decide c.directions.Nodup) .vectorRepeated ++
  need (decide (∀ u ∈ c.directions, dot c.weight u u = c.length)) .lengthMismatch ++
  need (decide (∀ u ∈ c.directions, ∀ v ∈ c.directions, u ≠ v → 2 * dot c.weight u v ≤ c.length)) .tooClose ++
  need (decide (c.directions.length = c.contacts)) .contactMismatch ++
  need (decide (c.full = decide (c.contacts = 6))) .verdictMismatch

structure Claim : Prop where
  arrangement : c.directions.Nodup ∧ (∀ u ∈ c.directions, dot c.weight u u = c.length) ∧
    ∀ u ∈ c.directions, ∀ v ∈ c.directions, u ≠ v → 2 * dot c.weight u v ≤ c.length
  most : c.directions.length ≤ 6
  largest : c.full = true → ∀ L : List (Rat × Rat), L.Nodup → (∀ u ∈ L, dot c.weight u u = c.length) →
    (∀ u ∈ L, ∀ v ∈ L, u ≠ v → 2 * dot c.weight u v ≤ c.length) → L.length ≤ c.directions.length

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩ := h
  refine ⟨⟨h3, h4, h5⟩, planar_kissing h1 h2 _ h3 h4 h5, fun hf L k1 k2 k3 => ?_⟩
  rw [h7, decide_eq_true_eq] at hf
  rw [h6, hf]; exact planar_kissing h1 h2 L k1 k2 k3

end ContactsCert

/-- Rolling without slip between two rings. -/
structure BearingCert where
  inner : Rat
  outer : Rat
  innerSpin : Rat
  outerSpin : Rat
  cage : Rat
  ball : Rat

namespace BearingCert
variable (c : BearingCert)

def faults : List Tag :=
  need (decide (0 < c.inner ∧ c.inner < c.outer)) .radiiNotOrdered ++
  need (decide (c.cage * ((c.inner + c.outer) / 2) - c.ball * ((c.outer - c.inner) / 2) = c.innerSpin * c.inner))
    .innerSlips ++
  need (decide (c.cage * ((c.inner + c.outer) / 2) + c.ball * ((c.outer - c.inner) / 2) = c.outerSpin * c.outer))
    .outerSlips

structure Claim : Prop where
  rolls : NoSlip c.inner c.outer c.innerSpin c.outerSpin c.cage c.ball
  cage : c.cage = (c.innerSpin * c.inner + c.outerSpin * c.outer) / (c.inner + c.outer)
  unique : ∀ w s, NoSlip c.inner c.outer c.innerSpin c.outerSpin w s → w = c.cage ∧ s = c.ball

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  have hs : NoSlip c.inner c.outer c.innerSpin c.outerSpin c.cage c.ball := ⟨h3, h4⟩
  have k := (no_slip_iff h1 h2).mp hs
  exact ⟨hs, k.1, fun w s hw => by have := (no_slip_iff h1 h2).mp hw; grind⟩

end BearingCert

/-- Balls with radius `ball` on a circle with radius `pitch`: an arrangement, and the most balls that fit in any
arrangement. The number `slope` is a lower bound for `r / √(R² - r²)`. -/
structure RingCert where
  pitch : Rat
  ball : Rat
  slope : Rat
  most : Nat
  centres : List (Rat × Rat)
  full : Bool

namespace RingCert
variable (c : RingCert)

def faults : List Tag :=
  need (decide (0 < c.ball ∧ c.ball < c.pitch)) .radiiNotOrdered ++
  need (decide (0 < c.slope)) .slopeNotPositive ++
  need (decide (c.slope * c.slope * (c.pitch * c.pitch - c.ball * c.ball) ≤ c.ball * c.ball)) .slopeTooLarge ++
  need (decide (∀ k, k < c.most - 1 → mark c.slope k * c.slope < 1)) .markPassed ++
  need (decide (0 < c.most ∧ 1 < mark c.slope (c.most - 1) * c.slope)) .markMissing ++
  need (decide c.centres.Nodup) .centreRepeated ++
  need (decide (∀ p ∈ c.centres, p.1 * p.1 + p.2 * p.2 = c.pitch * c.pitch)) .centreOffCircle ++
  need (decide (∀ p ∈ c.centres, ∀ q ∈ c.centres, p ≠ q → 4 * (c.ball * c.ball) ≤ dist2 p q)) .ballsOverlap ++
  need (decide (c.full = decide (c.centres.length = c.most))) .verdictMismatch

structure Claim : Prop where
  clear : Clear c.pitch c.ball c.centres
  most : ∀ P, Clear c.pitch c.ball P → P.length ≤ c.most
  full : c.full = true → ∀ P, Clear c.pitch c.ball P → P.length ≤ c.centres.length

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩ := h
  have key : ∀ P, Clear c.pitch c.ball P → P.length ≤ c.most := fun P hP => by
    have := ball_bound h1.1 h1.2 h2 h3 h4 h5.2 P hP
    omega
  refine ⟨⟨h6, h7, h8⟩, key, fun hf P hP => ?_⟩
  rw [h9, decide_eq_true_eq] at hf
  rw [hf]; exact key P hP

end RingCert

/-- Consecutive pairs of a closed polygon. -/
def edges {α : Type} (start : α) (rest : List α) : List (α × α) := (start :: rest).zip (rest ++ [start])

/-- A polygon with corners on a circle: how much `R² - x²` is missing at the middle of each edge. -/
structure PolygonCert where
  radius : Rat
  start : Rat × Rat
  rest : List (Rat × Rat)
  deficits : List Rat

namespace PolygonCert
variable (c : PolygonCert)

def faults : List Tag :=
  need (decide (∀ p ∈ c.start :: c.rest, p.1 * p.1 + p.2 * p.2 = c.radius * c.radius)) .cornerOffCircle ++
  need (decide (∀ e ∈ edges c.start c.rest, 0 < dist2 e.1 e.2)) .edgeEmpty ++
  need (decide ((edges c.start c.rest).map (fun e => dist2 e.1 e.2 / 4) = c.deficits)) .deficitMismatch

structure Claim : Prop where
  inside : ∀ e ∈ edges c.start c.rest, ∀ x : Rat, 0 < x → x < 1 →
    ((1 - x) * e.1.1 + x * e.2.1) * ((1 - x) * e.1.1 + x * e.2.1) +
      ((1 - x) * e.1.2 + x * e.2.2) * ((1 - x) * e.1.2 + x * e.2.2) < c.radius * c.radius
  middle : (edges c.start c.rest).map (fun e => c.radius * c.radius -
    ((e.1.1 + e.2.1) / 2 * ((e.1.1 + e.2.1) / 2) + (e.1.2 + e.2.2) / 2 * ((e.1.2 + e.2.2) / 2))) = c.deficits
  positive : ∀ x ∈ c.deficits, 0 < x

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  have on : ∀ e ∈ edges c.start c.rest, e.1.1 * e.1.1 + e.1.2 * e.1.2 = c.radius * c.radius ∧
      e.2.1 * e.2.1 + e.2.2 * e.2.2 = c.radius * c.radius := by
    rintro ⟨a, b⟩ he
    have h4 := List.of_mem_zip he
    refine ⟨h1 a h4.1, h1 b ?_⟩
    rcases List.mem_append.mp h4.2 with h5 | h5
    · exact List.mem_cons_of_mem _ h5
    · rw [List.mem_singleton.mp h5]; exact List.mem_cons_self
  refine ⟨fun e he x h0 h4 => edge_inside (on e he).1 (on e he).2 (h2 e he) h0 h4, ?_, ?_⟩
  · rw [← h3]
    refine List.map_congr_left fun e he => ?_
    have := chord_point (on e he).1 (on e he).2 (1 / 2)
    grind
  · rw [← h3]
    intro x hx
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp hx
    have := h2 e he; grind

end PolygonCert

/-! ## Rigid bodies -/

instance (b : Body Rat) : Decidable b.Ordered :=
  decidable_of_iff (0 < b.I1 ∧ b.I1 < b.I2 ∧ b.I2 < b.I3) ⟨fun ⟨a, b, c⟩ => ⟨a, b, c⟩, fun ⟨a, b, c⟩ => ⟨a, b, c⟩⟩

/-- Point masses with given principal moments. -/
structure BodyCert where
  masses : List (Mass Rat)
  moments : Body Rat

namespace BodyCert
variable (c : BodyCert)

def faults : List Tag :=
  need (decide (∀ p ∈ c.masses, 0 < p.m)) .massNotPositive ++
  need (decide (massSum (·.x) c.masses = 0 ∧ massSum (·.y) c.masses = 0 ∧ massSum (·.z) c.masses = 0)) .centreOff ++
  need (decide (massSum (fun p => p.x * p.y) c.masses = 0 ∧ massSum (fun p => p.y * p.z) c.masses = 0 ∧
    massSum (fun p => p.z * p.x) c.masses = 0)) .axesMixed ++
  need (decide (massSum (fun p => p.y * p.y + p.z * p.z) c.masses = c.moments.I1 ∧
    massSum (fun p => p.z * p.z + p.x * p.x) c.masses = c.moments.I2 ∧
    massSum (fun p => p.x * p.x + p.y * p.y) c.masses = c.moments.I3)) .momentMismatch ++
  need (decide c.moments.Ordered) .momentsNotOrdered

structure Claim : Prop where
  realized : Realizes c.masses c.moments
  ordered : c.moments.Ordered
  triangle : c.moments.I3 ≤ c.moments.I1 + c.moments.I2

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have hr : Realizes c.masses c.moments := ⟨h1, h2, h3, h4.1, h4.2.1, h4.2.2⟩
  exact ⟨hr, h5, (moments_triangle hr).1⟩

end BodyCert

/-- Where a state lies between the bounds `L²/I3 ≤ 2T ≤ L²/I1`. -/
inductive Place where
  | major | minor | between
  deriving DecidableEq, Repr

/-- Momentum and energy of one state. -/
structure EnergyCert where
  moments : Body Rat
  state : Vec3 Rat
  momentum : Rat
  energy : Rat
  place : Place

namespace EnergyCert
variable (c : EnergyCert)

def faults : List Tag :=
  need (decide c.moments.Ordered) .momentsNotOrdered ++
  need (decide (PackingGyroFab.momentum c.state = c.momentum)) .momentumMismatch ++
  need (decide (c.moments.energy c.state = c.energy)) .energyMismatch ++
  need (decide (c.place = if c.energy = 1 / c.moments.I3 * c.momentum then .major
    else if c.energy = 1 / c.moments.I1 * c.momentum then .minor else .between)) .placeMismatch

structure Claim : Prop where
  values : PackingGyroFab.momentum c.state = c.momentum ∧ c.moments.energy c.state = c.energy
  bounds : 1 / c.moments.I3 * c.momentum ≤ c.energy ∧ c.energy ≤ 1 / c.moments.I1 * c.momentum
  major : c.place = .major ↔ c.state.x = 0 ∧ c.state.y = 0
  minor : c.place = .minor → c.state.y = 0 ∧ c.state.z = 0
  strict : c.place = .between → 1 / c.moments.I3 * c.momentum < c.energy ∧ c.energy < 1 / c.moments.I1 * c.momentum

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
  obtain ⟨k1, k2, k3⟩ := energy_bounds h1 c.state
  rw [h2, h3] at k1 k2 k3
  refine ⟨⟨h2, h3⟩, k1, ?_, ?_, ?_⟩
  · rw [← k2, h4]; constructor
    · intro h; split at h
      · assumption
      · split at h <;> exact absurd h (by decide)
    · intro h; rw [ite_eq_left h]
  · rw [← k3, h4]; intro h; split at h
    · exact absurd h (by decide)
    · split at h
      · assumption
      · exact absurd h (by decide)
  · rw [h4]; intro h; split at h
    · exact absurd h (by decide)
    · split at h
      · exact absurd h (by decide)
      · grind

end EnergyCert

/-- A turnover from one direction of the middle axis to the other, in closed form. -/
structure FlipCert where
  moments : Body Rat
  a : Rat
  c : Rat
  l : Rat
  rate : Rat

namespace FlipCert
variable (c : FlipCert)

def faults : List Tag :=
  need (decide c.moments.Ordered) .momentsNotOrdered ++
  need (decide (0 < c.a ∧ 0 < c.c ∧ 0 < c.l ∧ 0 < c.rate)) .amplitudeNotPositive ++
  need (decide (c.a * c.rate = c.moments.beta * c.l * c.c)) .firstFails ++
  need (decide (c.l * c.rate = (c.moments.alpha + c.moments.beta) * c.a * c.c)) .secondFails ++
  need (decide (c.c * c.rate = c.moments.alpha * c.a * c.l)) .thirdFails

structure Claim : Prop where
  motion : Follows (flip c.a c.c c.l) (fun u => c.rate * u) c.moments.euler
  level : ∀ u, momentum (flip c.a c.c c.l u) = c.l * c.l ∧ c.moments.middle (flip c.a c.c c.l u) = 0
  flips : ∀ d, 0 < d → ∃ u v, 0 < u ∧ u < v ∧ (flip c.a c.c c.l u).dist2 ⟨0, -c.l, 0⟩ < d ∧
    (flip c.a c.c c.l v).dist2 ⟨0, c.l, 0⟩ < d
  growth : c.rate * c.rate = c.moments.alpha * c.moments.beta * (c.l * c.l)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have hd : FlipData c.moments c.a c.c c.l c.rate := ⟨h2, h3, h5, h4⟩
  exact ⟨flip_is_motion hd, flip_level hd h1, fun _ => middle_axis_flips hd h1, (hd.relations h1).2.1⟩

end FlipCert

/-- Every state follows from the one before by an implicit midpoint step with its own time and friction. -/
def Runs (b : Body Rat) : Vec3 Rat → List (Rat × Rat × Vec3 Rat) → Prop
  | _, [] => True
  | L, (h, k, L') :: l => b.Step k h L L' ∧ Runs b L' l

instance (b : Body Rat) : ∀ (L : Vec3 Rat) (l : List (Rat × Rat × Vec3 Rat)), Decidable (Runs b L l)
  | _, [] => isTrue trivial
  | _, (_, _, L') :: l =>
    have := instDecidableRuns b L' l
    inferInstanceAs (Decidable (L' = _ ∧ Runs b L' l))

def lastState : Vec3 Rat → List (Rat × Rat × Vec3 Rat) → Vec3 Rat
  | L, [] => L
  | _, (_, _, L') :: l => lastState L' l

/-- Spinning with internal friction, in exact steps. -/
structure SpinCert where
  moments : Body Rat
  start : Vec3 Rat
  steps : List (Rat × Rat × Vec3 Rat)
  loss : Rat

namespace SpinCert
variable (c : SpinCert)

def faults : List Tag :=
  need (decide c.moments.Ordered) .momentsNotOrdered ++
  need (decide (∀ s ∈ c.steps, 0 < s.1)) .timeNotPositive ++
  need (decide (∀ s ∈ c.steps, 0 ≤ s.2.1)) .frictionNegative ++
  need (decide (Runs c.moments c.start c.steps)) .stepFails ++
  need (decide (c.moments.energy c.start - c.moments.energy (lastState c.start c.steps) = c.loss)) .lossMismatch

structure Claim : Prop where
  momentum : momentum (lastState c.start c.steps) = momentum c.start
  loss : 0 ≤ c.loss
  major : c.moments.major (lastState c.start c.steps) = c.moments.major c.start - c.loss
  minor : c.moments.minor (lastState c.start c.steps) = c.moments.minor c.start + c.loss

theorem runs_loss {b : Body Rat} : ∀ (l : List (Rat × Rat × Vec3 Rat)) (L : Vec3 Rat), Runs b L l →
    (∀ s ∈ l, 0 < s.1) → (∀ s ∈ l, 0 ≤ s.2.1) →
    PackingGyroFab.momentum (lastState L l) = PackingGyroFab.momentum L ∧ b.energy (lastState L l) ≤ b.energy L
  | [], _, _, _, _ => ⟨rfl, Rat.le_refl⟩
  | (h, k, L') :: l, L, hr, h1, h2 => by
    obtain ⟨k1, k2⟩ := runs_loss l L' hr.2 (fun s hs => h1 s (List.mem_cons_of_mem _ hs))
      fun s hs => h2 s (List.mem_cons_of_mem _ hs)
    obtain ⟨k3, k4⟩ := step_exact b hr.1
    have k5 := Rat.mul_nonneg (Rat.le_of_lt (h1 _ List.mem_cons_self)) (h2 _ List.mem_cons_self)
    have k6 : 0 ≤ PackingGyroFab.momentum (b.euler (mid L L')) := by
      have a1 := sq_nonneg (b.euler (mid L L')).x
      have a2 := sq_nonneg (b.euler (mid L L')).y
      have a3 := sq_nonneg (b.euler (mid L L')).z
      unfold PackingGyroFab.momentum Vec3.dot; grind
    have k7 := Rat.mul_nonneg k5 k6
    refine ⟨k1.trans k3, Rat.le_trans k2 ?_⟩
    rw [k4]; dsimp only at k7; grind

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨_, h2⟩, h3⟩, h4⟩, h5⟩ := h
  obtain ⟨k1, k2⟩ := runs_loss _ _ h4 h2 h3
  refine ⟨k1, by grind, ?_, ?_⟩
  · unfold Body.major; rw [k1]; grind
  · unfold Body.minor; rw [k1]; grind

end SpinCert

/-! ## Building and cutting -/

abbrev solidOf (l : List Cell) : Solid := fun c => c ∈ l

/-- Position of a direction in `Dir.all`. -/
def Dir.index : Dir → Fin 6
  | east => 0 | west => 1 | north => 2 | south => 3 | up => 4 | down => 5

theorem all_dirs {P : Dir → Prop} (h : ∀ d ∈ Dir.all, P d) (d : Dir) : P d := h d d.mem_all

/-- `c` rests on one of the listed cells. -/
def HeldBy (R : Rule) (d : Dir) (l : List Cell) (c : Cell) : Prop :=
  ∃ b ∈ l, d.height b = d.height c - 1 ∧ R (d.left b - d.left c) (d.side b - d.side c)

theorem heldBy_iff {R : Rule} {d : Dir} {l : List Cell} {c : Cell} : HeldBy R d l c ↔ Held R d (solidOf l) c := Iff.rfl

instance (m : Nat) (d : Dir) (l : List Cell) (c : Cell) : Decidable (HeldBy (diamond m) d l c) :=
  inferInstanceAs (Decidable (∃ b ∈ l, _))
instance (m : Nat) (d : Dir) (l : List Cell) (c : Cell) : Decidable (HeldBy (square m) d l c) :=
  inferInstanceAs (Decidable (∃ b ∈ l, _))

/-- Building order along one direction, with the strict rule. -/
structure BuildCert where
  cells : List Cell
  direction : Dir
  reach : Nat
  plate : Int

/-- The two tests of a build with the strict rule. -/
def buildFaults (l : List Cell) (d : Dir) (m : Nat) (plate : Int) : List Tag :=
  need (decide (∀ c ∈ l, plate ≤ d.height c)) .cellBelowPlate ++
  need (decide (∀ c ∈ l, d.height c = plate ∨ HeldBy (diamond m) d l c)) .cellUnsupported

theorem buildFaults_nil {l : List Cell} {d : Dir} {m : Nat} {plate : Int} :
    buildFaults l d m plate = [] ↔ Built (diamond m) d plate (solidOf l) := by
  simp only [buildFaults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq]
  exact ⟨fun ⟨h1, h2⟩ => ⟨h1, h2⟩, fun ⟨h1, h2⟩ => ⟨h1, h2⟩⟩

namespace BuildCert
variable (c : BuildCert)

def faults : List Tag := buildFaults c.cells c.direction c.reach c.plate

structure Claim : Prop where
  strict : Buildable (diamond c.reach) c.direction (solidOf c.cells)
  round : Buildable (disc c.reach) c.direction (solidOf c.cells)
  generous : Buildable (square c.reach) c.direction (solidOf c.cells)

theorem sound (h : c.faults = []) : c.Claim := by
  have h1 : Buildable (diamond c.reach) c.direction (solidOf c.cells) := ⟨_, buildFaults_nil.mp h⟩
  have h2 := h1.mono fun a b => (rules_nested c.reach a b).1
  exact ⟨h1, h2, h2.mono fun a b => (rules_nested c.reach a b).2⟩

end BuildCert

/-- For each of the six directions one cell that has nothing to rest on, even with the generous rule. -/
structure OverhangCert where
  cells : List Cell
  reach : Nat
  blockers : Vector Cell 6

/-- The three tests that a solid needs support along every direction. -/
def overhangFaults (l : List Cell) (m : Nat) (blockers : Vector Cell 6) : List Tag :=
  need (decide (∀ d ∈ Dir.all, blockers.get d.index ∈ l)) .blockerMissing ++
  need (decide (∀ d ∈ Dir.all, ∃ b ∈ l, d.height b < d.height (blockers.get d.index))) .blockerLowest ++
  need (decide (∀ d ∈ Dir.all, ¬ HeldBy (square m) d l (blockers.get d.index))) .blockerHeld

theorem overhangFaults_nil {l : List Cell} {m : Nat} {blockers : Vector Cell 6} (h : overhangFaults l m blockers = [])
    (d : Dir) : ¬ Buildable (square m) d (solidOf l) := by
  simp only [overhangFaults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  obtain ⟨b, hb, hl⟩ := h2 d d.mem_all
  exact not_buildable (h1 d d.mem_all) hb hl (h3 d d.mem_all)

namespace OverhangCert
variable (c : OverhangCert)

def faults : List Tag := overhangFaults c.cells c.reach c.blockers

structure Claim : Prop where
  generous : ∀ d, ¬ Buildable (square c.reach) d (solidOf c.cells)
  round : ∀ d, ¬ Buildable (disc c.reach) d (solidOf c.cells)
  strict : ∀ d, ¬ Buildable (diamond c.reach) d (solidOf c.cells)

theorem sound (h : c.faults = []) : c.Claim := by
  have h1 := overhangFaults_nil h
  have h2 : ∀ d, ¬ Buildable (disc c.reach) d (solidOf c.cells) := fun d hd =>
    h1 d (hd.mono fun a b => (rules_nested c.reach a b).2)
  exact ⟨h1, h2, fun d hd => h2 d (hd.mono fun a b => (rules_nested c.reach a b).1)⟩

end OverhangCert

/-- One cut: the tool comes against `dir`, its axis has the coordinates `x`, `y` across it, and it stops at height
`depth`. -/
structure Cut where
  dir : Dir
  x : Int
  y : Int
  depth : Int
  deriving DecidableEq, Repr

/-- The cell `c` lies in the path of the cut. -/
def Cut.Takes (k : Cut) (r : Nat) (c : Cell) : Prop :=
  k.depth ≤ k.dir.height c ∧ disc r (k.dir.left c - k.x) (k.dir.side c - k.y)

instance (k : Cut) (r : Nat) (c : Cell) : Decidable (k.Takes r c) := inferInstanceAs (Decidable (_ ∧ _))

/-- A cut that avoids the solid shows that the cells in its path can be cleared. -/
theorem Cut.clears {k : Cut} {r : Nat} {l : List Cell} {c : Cell} (h : ∀ b ∈ l, ¬ k.Takes r b) (hc : k.Takes r c) :
    Cleared (drill k.dir r) (solidOf l) c :=
  (drill_clears_iff _ _ _ _).mpr ⟨k.x, k.y, hc.2, fun b hb hh hd => h b hb ⟨Int.le_trans hc.1 hh, hd⟩⟩

/-- All whole numbers from `-n` to `n`. -/
def around (n : Nat) : List Int := (List.range (2 * n + 1)).map fun (k : Nat) => (k : Int) - n

theorem mem_around {n : Nat} {a : Int} : a ∈ around n ↔ a.natAbs ≤ n := by
  simp only [around, List.mem_map, List.mem_range]
  exact ⟨fun ⟨k, h1, h2⟩ => by omega, fun h => ⟨(a + n).toNat, by omega, by omega⟩⟩

/-- A list of cuts that leaves exactly the solid from a cube of raw material. -/
structure CutCert where
  cells : List Cell
  radius : Nat
  stock : Nat
  cuts : List Cut

namespace CutCert
variable (c : CutCert)

def faults : List Tag :=
  need (decide (∀ b ∈ c.cells, b.x.natAbs ≤ c.stock ∧ b.y.natAbs ≤ c.stock ∧ b.z.natAbs ≤ c.stock)) .cellOutsideStock ++
  need (decide (∀ k ∈ c.cuts, ∀ b ∈ c.cells, ¬ k.Takes c.radius b)) .cutHitsSolid ++
  need (decide (∀ x ∈ around c.stock, ∀ y ∈ around c.stock, ∀ z ∈ around c.stock,
    (⟨x, y, z⟩ : Cell) ∈ c.cells ∨ ∃ k ∈ c.cuts, k.Takes c.radius ⟨x, y, z⟩)) .stockRemains

structure Claim : Prop where
  machinable : Machinable c.radius (solidOf c.cells)
  stock : Within c.stock (solidOf c.cells)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  refine ⟨fun b hb => ?_, h1⟩
  have out : ∀ d : Dir, (∀ e : Cell, e ∈ c.cells → d.height e < d.height b) →
      ∃ d, Cleared (drill d c.radius) (solidOf c.cells) b := fun d hd => ⟨d, cleared_above hd c.radius⟩
  rcases Classical.em (b.x.natAbs ≤ c.stock ∧ b.y.natAbs ≤ c.stock ∧ b.z.natAbs ≤ c.stock) with h4 | h4
  · rcases h3 _ (mem_around.mpr h4.1) _ (mem_around.mpr h4.2.1) _ (mem_around.mpr h4.2.2) with h5 | ⟨k, hk, h5⟩
    · exact absurd h5 hb
    · exact ⟨k.dir, k.clears (h2 k hk) h5⟩
  · rcases Int.lt_or_le c.stock b.x with k1 | k1
    · exact out .east fun e he => by have := h1 e he; dsimp only [Dir.height]; omega
    rcases Int.lt_or_le c.stock (-b.x) with k2 | k2
    · exact out .west fun e he => by have := h1 e he; dsimp only [Dir.height]; omega
    rcases Int.lt_or_le c.stock b.y with k3 | k3
    · exact out .north fun e he => by have := h1 e he; dsimp only [Dir.height]; omega
    rcases Int.lt_or_le c.stock (-b.y) with k4 | k4
    · exact out .south fun e he => by have := h1 e he; dsimp only [Dir.height]; omega
    rcases Int.lt_or_le c.stock b.z with k5 | k5
    · exact out .up fun e he => by have := h1 e he; dsimp only [Dir.height]; omega
    · exact out .down fun e he => by have := h1 e he; dsimp only [Dir.height]; omega

end CutCert

/-- The cells that share a face with `c`. -/
def neighbours (c : Cell) : List Cell :=
  [⟨c.x + 1, c.y, c.z⟩, ⟨c.x - 1, c.y, c.z⟩, ⟨c.x, c.y + 1, c.z⟩, ⟨c.x, c.y - 1, c.z⟩, ⟨c.x, c.y, c.z + 1⟩, ⟨c.x, c.y, c.z - 1⟩]

theorem mem_neighbours {c b : Cell} (h : Touch c b) : b ∈ neighbours c := by
  unfold Touch at h
  simp only [neighbours, List.mem_cons, List.not_mem_nil, or_false]
  rcases Classical.em (b.x = c.x) with hx | hx
  · rcases Classical.em (b.y = c.y) with hy | hy
    · rcases Int.lt_or_le c.z b.z with hz | hz
      · right; right; right; right; left; ext <;> dsimp only <;> omega
      · right; right; right; right; right; ext <;> dsimp only <;> omega
    · rcases Int.lt_or_le c.y b.y with hz | hz
      · right; right; left; ext <;> dsimp only <;> omega
      · right; right; right; left; ext <;> dsimp only <;> omega
  · rcases Int.lt_or_le c.x b.x with hz | hz
    · left; ext <;> dsimp only <;> omega
    · right; left; ext <;> dsimp only <;> omega

/-- A size that bounds every coordinate of the listed cells. -/
def extent (l : List Cell) : Nat := l.foldr (fun c n => c.x.natAbs + c.y.natAbs + c.z.natAbs + n) 0

theorem within_extent (l : List Cell) : Within (extent l) (solidOf l) := by
  intro c hc
  induction l with
  | nil => exact nomatch hc
  | cons a l ih =>
    simp only [extent, List.foldr_cons]
    rcases List.mem_cons.mp hc with rfl | hc
    · omega
    · have := ih hc; unfold extent at this; omega

/-- A void with solid cells all around it. -/
structure CavityCert where
  cells : List Cell
  void : List Cell

/-- The three tests of an enclosed void. -/
def cavityFaults (l void : List Cell) : List Tag :=
  need (decide (void ≠ [])) .voidEmpty ++
  need (decide (∀ c ∈ void, c ∉ l)) .voidFilled ++
  need (decide (∀ c ∈ void, ∀ b ∈ neighbours c, b ∈ void ∨ b ∈ l)) .voidLeaks

theorem cavityFaults_nil {l void : List Cell} (h : cavityFaults l void = []) :
    Enclosed (solidOf l) (solidOf void) ∧ ∃ c, c ∈ void := by
  simp only [cavityFaults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  exact ⟨⟨h2, fun c b hc ht hb => (h3 c hc b (mem_neighbours ht)).resolve_left hb⟩, List.exists_mem_of_ne_nil _ h1⟩

namespace CavityCert
variable (c : CavityCert)

def faults : List Tag := cavityFaults c.cells c.void

structure Claim : Prop where
  enclosed : Enclosed (solidOf c.cells) (solidOf c.void)
  unseen : ∀ b ∈ c.void, ¬ Seen (solidOf c.cells) b
  uncut : ∀ r, ¬ Machinable r (solidOf c.cells)

theorem sound (h : c.faults = []) : c.Claim := by
  obtain ⟨h1, b, hb⟩ := cavityFaults_nil h
  exact ⟨h1, fun b hb => enclosed_unseen h1 (within_extent _) hb,
    enclosed_not_machinable h1 (within_extent _) hb⟩

end CavityCert

/-- Build the solid together with support cells, then cut the support away. The blockers and the void show that neither
building nor cutting alone is enough. -/
structure HybridCert where
  cells : List Cell
  support : List Cell
  direction : Dir
  reach : Nat
  plate : Int
  radius : Nat
  cuts : List Cut
  blockers : Vector Cell 6
  void : List Cell

namespace HybridCert
variable (c : HybridCert)

def faults : List Tag :=
  need (decide (∀ b ∈ c.support, b ∉ c.cells)) .supportInSolid ++
  buildFaults (c.cells ++ c.support) c.direction c.reach c.plate ++
  need (decide (∀ k ∈ c.cuts, ∀ b ∈ c.cells, ¬ k.Takes c.radius b)) .cutHitsSolid ++
  need (decide (∀ b ∈ c.support, ∃ k ∈ c.cuts, k.Takes c.radius b)) .supportRemains ++
  overhangFaults c.cells c.reach c.blockers ++
  cavityFaults c.cells c.void

structure Claim : Prop where
  hybrid : Hybrid (diamond c.reach) c.radius (solidOf c.cells)
  not_built : ∀ d, ¬ Buildable (square c.reach) d (solidOf c.cells)
  not_cut : ∀ r, ¬ Machinable r (solidOf c.cells)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨_, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩ := h
  obtain ⟨h7, b, hb⟩ := cavityFaults_nil h6
  refine ⟨⟨c.direction, solidOf (c.cells ++ c.support), fun b hb => List.mem_append_left _ hb, ⟨_, buildFaults_nil.mp h2⟩,
    fun b hb hn => ?_⟩, overhangFaults_nil h5, enclosed_not_machinable h7 (within_extent _) hb⟩
  obtain ⟨k, hk, h8⟩ := h4 b ((List.mem_append.mp hb).resolve_left hn)
  exact ⟨k.dir, k.clears (h3 k hk) h8⟩

end HybridCert

/-- The cells of one layer that a round tool leaves in a right-angled corner. -/
structure CornerCert where
  radius : Nat
  rest : List (Int × Int)
  count : Nat

namespace CornerCert
variable (c : CornerCert)

def faults : List Tag :=
  need (decide (cornerRest c.radius = c.rest)) .restMismatch ++
  need (decide (c.rest.length = c.count)) .countMismatch

structure Claim : Prop where
  exact : ∀ (d : Dir) (b : Cell), ¬ corner d b →
    ((d.left b, d.side b) ∈ c.rest ↔ ¬ Cleared (drill d c.radius) (corner d) b)
  count : c.rest.length = c.count

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  exact ⟨fun d b hb => by rw [← h.1]; exact mem_cornerRest d c.radius hb, h.2⟩

end CornerCert

/-- A free cell that a walk connects to the outside while something stands in the way along all six directions. -/
structure HiddenCert where
  cells : List Cell
  target : Cell
  walk : List Cell
  blockers : Vector Cell 6

/-- Consecutive cells share a face. -/
def Linked : Cell → List Cell → Prop
  | _, [] => True
  | a, b :: l => Touch a b ∧ Linked b l

instance : ∀ (a : Cell) (l : List Cell), Decidable (Linked a l)
  | _, [] => isTrue trivial
  | _, b :: l =>
    have := instDecidableLinked b l
    inferInstanceAs (Decidable (_ ∧ _))

theorem walk_of_linked {S : Solid} : ∀ (l : List Cell) (a : Cell), Linked a l → (∀ b ∈ a :: l, ¬ S b) →
    Walk S a ((a :: l).getLast (List.cons_ne_nil a l))
  | [], a, _, h => .stay a (h a List.mem_cons_self)
  | b :: l, a, h, h1 => by
    rw [List.getLast_cons (List.cons_ne_nil b l)]
    exact .step (h1 a List.mem_cons_self) h.1 (walk_of_linked l b h.2 fun e he => h1 e (List.mem_cons_of_mem a he))

namespace HiddenCert
variable (c : HiddenCert)

def last : Cell := (c.target :: c.walk).getLast (List.cons_ne_nil _ _)

def faults : List Tag :=
  need (decide (Linked c.target c.walk)) .walkBroken ++
  need (decide (∀ b ∈ c.target :: c.walk, b ∉ c.cells)) .walkBlocked ++
  need (decide (∃ d ∈ Dir.all, ∀ b ∈ c.cells, d.height b < d.height c.last)) .endInside ++
  need (decide (∀ d ∈ Dir.all, c.blockers.get d.index ∈ c.cells)) .blockerMissing ++
  need (decide (∀ d ∈ Dir.all, d.height c.target ≤ d.height (c.blockers.get d.index) ∧
    d.left (c.blockers.get d.index) = d.left c.target ∧ d.side (c.blockers.get d.index) = d.side c.target))
    .blockerBeside

structure Claim : Prop where
  connected : Walk (solidOf c.cells) c.target c.last
  outside : ∃ d : Dir, ∀ b ∈ c.cells, d.height b < d.height c.last
  uncut : ∀ d r, ¬ Cleared (drill d r) (solidOf c.cells) c.target
  not_machinable : ∀ r, ¬ Machinable r (solidOf c.cells)

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have k : ∀ d r, ¬ Cleared (drill d r) (solidOf c.cells) c.target := fun d r => by
    obtain ⟨k1, k2, k3⟩ := h5 d d.mem_all
    exact blocked (h4 d d.mem_all) k1 k2 k3
  obtain ⟨d, _, hd⟩ := h3
  exact ⟨walk_of_linked _ _ h1 h2, ⟨d, hd⟩, k, fun r hm => by
    obtain ⟨d, hd⟩ := hm c.target (h2 _ List.mem_cons_self); exact k d r hd⟩

end HiddenCert

end PackingGyroFab
