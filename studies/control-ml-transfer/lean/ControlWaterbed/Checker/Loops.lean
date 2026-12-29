import ControlWaterbed.Checker.Base
import ControlWaterbed.Delay
import ControlWaterbed.Observer
import ControlWaterbed.Passivity
/-
Certificates for loops: delay, small gain, passivity, observers and saturation.
-/
namespace ControlWaterbed

/-- Is `x (k+1) = plant x k - gain x (k-delay)` stable? -/
structure DelayCert where
  plant : Rat
  gain : Rat
  delay : Nat
  stable : Bool

namespace DelayCert
variable (c : DelayCert)

def measured : Bool := match c.delay with
  | 0 => decide (c.gain < 1 + c.plant ∧ c.plant - 1 < c.gain)
  | 1 => decide (c.plant < 1 + c.gain ∧ -c.plant < 1 + c.gain ∧ c.gain < 1)
  | _ => decide (JuryTwo c.plant c.gain)

def faults : List Tag :=
  if 2 < c.delay then [.delayNotCovered] else need (c.stable == c.measured) .verdictMismatch

def Claim : Prop := c.stable = true ↔ DelayStable c.plant c.gain c.delay

theorem sound (h : c.faults = []) : c.Claim := by
  unfold faults at h
  by_cases hd : 2 < c.delay
  · rw [ite_eq_left hd] at h; exact absurd h (by simp)
  · rw [ite_eq_right hd, need_nil, beq_iff_eq] at h
    unfold Claim
    rw [h]
    unfold measured
    have : c.delay = 0 ∨ c.delay = 1 ∨ c.delay = 2 := by omega
    rcases this with e | e | e <;> rw [e] <;> simp only [decide_eq_true_eq]
    · exact (delay_zero_iff _ _).symm
    · exact (delay_one_iff _ _).symm
    · exact (delay_two_iff _ _).symm

end DelayCert

/-- The four numbers of the block `x' = a x + b u`, `y = c x + d u`. -/
structure Numbers where
  a : Rat
  b : Rat
  c : Rat
  d : Rat

namespace Numbers

def block (s : Numbers) : Block Rat := lin s.a s.b s.c s.d

/-- The form `p x^2 + g^2 u^2 - p x'^2 - y^2` in `x` and `u`. -/
def gainForm (s : Numbers) (p g : Rat) : Mat 2 2 :=
  mat2 (p - p * s.a * s.a - s.c * s.c) (-(p * s.a * s.b + s.c * s.d)) (-(p * s.a * s.b + s.c * s.d))
    (g * g - p * s.b * s.b - s.d * s.d)

theorem gain_of_form {s : Numbers} {p g : Rat} (hp : 0 ≤ p) (h : posSemi (s.gainForm p g) = true) :
    FiniteGain s.block.signal g := by
  rw [posSemi_iff] at h
  refine lin_gain hp fun x u => ?_
  have := h (vec2 x u)
  rw [quad_two] at this
  simp only [gainForm, mat2_00, mat2_01, mat2_10, mat2_11, vec2_zero, vec2_one] at this
  grind

/-- The form `(1 - q) p x^2 + u y - p x'^2` in `x` and `u`. -/
def supplyForm (s : Numbers) (p q : Rat) : Mat 2 2 :=
  mat2 ((1 - q) * p - p * s.a * s.a) (s.c / 2 - p * s.a * s.b) (s.c / 2 - p * s.a * s.b) (s.d - p * s.b * s.b)

theorem passive_of_form {s : Numbers} {p q : Rat} (hp : 0 ≤ p) (h : posSemi (s.supplyForm p q) = true) :
    Passive s.block (fun x => p * x * x) q := by
  rw [posSemi_iff] at h
  refine lin_passive hp fun x u => ?_
  have := h (vec2 x u)
  rw [quad_two] at this
  simp only [supplyForm, mat2_00, mat2_01, mat2_10, mat2_11, vec2_zero, vec2_one] at this
  grind

/-- A passive block has a direct term of at least 0. -/
theorem direct_nonneg {s : Numbers} {p q : Rat} (hp : 0 ≤ p) (h : posSemi (s.supplyForm p q) = true) : 0 ≤ s.d := by
  rw [posSemi_iff] at h
  have := h (vec2 0 1)
  rw [quad_two] at this
  simp only [supplyForm, mat2_00, mat2_01, mat2_10, mat2_11, vec2_zero, vec2_one] at this
  have := Rat.mul_nonneg hp (sq_nonneg s.b)
  grind

/-- The response to a constant input, in steady state. -/
def dc (s : Numbers) : Rat := dcGain s.a s.b s.c s.d

/-- The input of the first block in the negative feedback loop, solved from both outputs. -/
def loopInput (s t : Numbers) (x y : Rat) : Rat := -(t.c * y + t.d * (s.c * x)) / (1 + s.d * t.d)

/-- The states of the negative feedback loop. -/
def loopRun (s t : Numbers) (x y : Rat) : Nat → Rat × Rat
  | 0 => (x, y)
  | k + 1 =>
    let r := loopRun s t x y k
    let u := loopInput s t r.1 r.2
    (s.a * r.1 + s.b * u, t.a * r.2 + t.b * (s.c * r.1 + s.d * u))

/-- **The loop has a motion from every start** when `1 + d₁ d₂` is not 0. -/
theorem feedback_exists {s t : Numbers} (h : 1 + s.d * t.d ≠ 0) (x₀ y₀ : Rat) :
    ∃ x y u v, Feedback s.block t.block x y u v ∧ x 0 = x₀ ∧ y 0 = y₀ := by
  refine ⟨fun k => (loopRun s t x₀ y₀ k).1, fun k => (loopRun s t x₀ y₀ k).2,
    fun k => loopInput s t (loopRun s t x₀ y₀ k).1 (loopRun s t x₀ y₀ k).2,
    fun k => s.c * (loopRun s t x₀ y₀ k).1
      + s.d * loopInput s t (loopRun s t x₀ y₀ k).1 (loopRun s t x₀ y₀ k).2,
    ⟨fun _ => rfl, fun _ => rfl, fun k => ?_, fun _ => rfl⟩, rfl, rfl⟩
  show loopInput s t _ _ = -(t.c * _ + t.d * (s.c * _ + s.d * loopInput s t _ _))
  generalize (loopRun s t x₀ y₀ k).1 = x
  generalize (loopRun s t x₀ y₀ k).2 = y
  have e : loopInput s t x y * (1 + s.d * t.d) = -(t.c * y + t.d * (s.c * x)) := by unfold loopInput; grind
  grind

end Numbers

/-- Two linear blocks with certified gains whose product is below 1. -/
structure SmallGainCert where
  first : Numbers
  second : Numbers
  firstStorage : Rat
  secondStorage : Rat
  firstGain : Rat
  secondGain : Rat

namespace SmallGainCert
variable (c : SmallGainCert)

def faults : List Tag :=
  need (decide (0 ≤ c.firstStorage ∧ 0 ≤ c.secondStorage)) .storageNegative ++
  need (decide (0 ≤ c.firstGain ∧ 0 ≤ c.secondGain)) .gainNegative ++
  need (posSemi (c.first.gainForm c.firstStorage c.firstGain)) .firstGainExceeded ++
  need (posSemi (c.second.gainForm c.secondStorage c.secondGain)) .secondGainExceeded ++
  need (decide (c.firstGain * c.secondGain < 1)) .productNotSmall

/-- The error stays bounded by the disturbance, for both signs of the feedback. -/
structure Claim : Prop where
  first : FiniteGain c.first.block.signal c.firstGain
  second : FiniteGain c.second.block.signal c.secondGain
  plus : ∀ e w : Nat → Vec 1, (∀ k, e k = w k + c.second.block.signal (c.first.block.signal e) k) → ∀ N,
    (1 - c.firstGain * c.secondGain) * (1 - c.firstGain * c.secondGain) * energy e N ≤ energy w N
  minus : ∀ e w : Nat → Vec 1, (∀ k, e k = w k + -c.second.block.signal (c.first.block.signal e) k) → ∀ N,
    (1 - c.firstGain * c.secondGain) * (1 - c.firstGain * c.secondGain) * energy e N ≤ energy w N

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have k1 := Numbers.gain_of_form h1.1 h3
  have k2 := Numbers.gain_of_form h1.2 h4
  exact ⟨k1, k2, fun e w he => small_gain k1 k2 h2.1 h2.2 h5 he,
    fun e w he => small_gain (G₂ := fun u k => -c.second.block.signal u k) k1 (finiteGain_neg k2) h2.1 h2.2 h5 he⟩

end SmallGainCert

/-- Two passive linear blocks whose gains have a product above 1. -/
structure PassiveCert where
  first : Numbers
  second : Numbers
  firstStorage : Rat
  secondStorage : Rat
  loss : Rat

namespace PassiveCert
variable (c : PassiveCert)

def faults : List Tag :=
  need (decide (0 < c.firstStorage ∧ 0 < c.secondStorage)) .storageNotPositive ++
  need (decide (0 < c.loss ∧ c.loss ≤ 1)) .lossRange ++
  need (posSemi (c.first.supplyForm c.firstStorage c.loss)) .firstNotPassive ++
  need (posSemi (c.second.supplyForm c.secondStorage c.loss)) .secondNotPassive ++
  need (decide (c.first.a ≠ 1 ∧ c.second.a ≠ 1 ∧ 1 < c.first.dc * c.first.dc * (c.second.dc * c.second.dc)))
    .productNotLarge

structure Claim : Prop where
  runs : ∀ x₀ y₀, ∃ x y u v, Feedback c.first.block c.second.block x y u v ∧ x 0 = x₀ ∧ y 0 = y₀
  vanishes : ∀ x y u v, Feedback c.first.block c.second.block x y u v → Tends x 0 ∧ Tends y 0
  large : ∀ g₁ g₂, SquaredGain c.first.block g₁ → SquaredGain c.second.block g₂ → 1 < g₁ * g₂

theorem tends_of_storage {p : Rat} (hp : 0 < p) {x v : Nat → Rat} (hv : Tends v 0) (h : ∀ k, p * x k * x k ≤ v k) :
    Tends x 0 := by
  have h1 := hv.mul_const (1 / p)
  have e : 1 / p * 0 = 0 := by grind
  rw [e] at h1
  refine tends_of_sq_le h1 fun k => ?_
  have h2 := mul_le_left (h k) (Rat.le_of_lt (div_pos (show (0 : Rat) < 1 by decide) hp))
  have h3 : 1 / p * (p * x k * x k) = x k * x k := by grind
  rwa [h3] at h2

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have p1 := Rat.le_of_lt h1.1
  have p2 := Rat.le_of_lt h1.2
  have k1 := Numbers.passive_of_form p1 h3
  have k2 := Numbers.passive_of_form p2 h4
  refine ⟨Numbers.feedback_exists ?_, fun x y u v hf => ?_, fun g₁ g₂ hg₁ hg₂ => ?_⟩
  · have := Rat.mul_nonneg (Numbers.direct_nonneg p1 h3) (Numbers.direct_nonneg p2 h4)
    grind
  · have k3 := passive_feedback_vanishes k1 k2 h2.1 h2.2 hf
    exact ⟨tends_of_storage h1.1 k3 fun k => by have := k2.1 (y k); grind,
      tends_of_storage h1.2 k3 fun k => by have := k1.1 (x k); grind⟩
  · have k3 := gain_ge_dc h5.1 hg₁
    have k4 := gain_ge_dc h5.2.1 hg₂
    have k5 := mul_le_mul' k3 k4 (sq_nonneg _) (Rat.le_trans (sq_nonneg _) k3)
    exact lt_of_lt_of_le h5.2.2 k5

end PassiveCert

/-- Controller and observer with one stability certificate each. -/
structure ObserverCert (n m p : Nat) where
  A : Mat n n
  B : Mat n m
  C : Mat p n
  K : Mat m n
  L : Mat n p
  controllerForm : Mat n n
  observerForm : Mat n n

namespace ObserverCert
variable {n m p : Nat} (c : ObserverCert n m p)

def faults : List Tag :=
  need (certifies c.controllerForm (c.A - mm c.B c.K)) .controllerNotStable ++
  need (certifies c.observerForm (c.A - mm c.L c.C)) .observerNotStable

def Claim : Prop := ∀ x z, ObserverLoop c.A c.B c.C c.K c.L x z → Vanishes x ∧ Vanishes z

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil] at h
  exact (separation _ _ _ _ _).2 ⟨stable_of_certifies h.1, stable_of_certifies h.2⟩

end ObserverCert

/-- A linear loop that is stable, with a cycle of the same loop under a saturated actuator. -/
structure SaturationCert (n m p : Nat) extends ObserverCert n m p where
  limit : Rat
  start : Vec n × Vec n
  others : List (Vec n × Vec n)

namespace SaturationCert
variable {n m p : Nat} (c : SaturationCert n m p)

/-- Do the listed states follow one another, and does the last one lead to `goal`? -/
def follows (f : Vec n × Vec n → Vec n × Vec n) (goal : Vec n × Vec n) :
    Vec n × Vec n → List (Vec n × Vec n) → Bool
  | s, [] => sameVec (f s).1 goal.1 && sameVec (f s).2 goal.2
  | s, t :: l => sameVec (f s).1 t.1 && sameVec (f s).2 t.2 && follows f goal t l

/-- The motion of the saturated loop. -/
def run : Nat → Vec n × Vec n := satRun c.A c.B c.C c.K c.L c.limit c.start

/-- The number of steps in one round. -/
def period : Nat := c.others.length + 1

def faults : List Tag :=
  c.toObserverCert.faults ++
  need (decide (0 < c.limit)) .limitNotPositive ++
  need (follows (satStep c.A c.B c.C c.K c.L c.limit) c.start c.start c.others) .cycleBroken ++
  need (nonzero c.start.1) .startZero

structure Claim : Prop where
  linear : c.toObserverCert.Claim
  cycle : ∀ j k, c.run (j * c.period + k) = c.run k
  stays : ¬ Vanishes fun k => (c.run k).1

theorem satRun_head (A : Mat n n) (B : Mat n m) (C : Mat p n) (K : Mat m n) (L : Mat n p) (M : Rat)
    (s : Vec n × Vec n) (k : Nat) : satRun A B C K L M s (k + 1) = satRun A B C K L M (satStep A B C K L M s) k := by
  induction k with
  | zero => rfl
  | succ k ih => rw [satRun, ih]; rfl

theorem run_of_follows {A : Mat n n} {B : Mat n m} {C : Mat p n} {K : Mat m n} {L : Mat n p} {M : Rat}
    {goal : Vec n × Vec n} : ∀ {l : List (Vec n × Vec n)} {s : Vec n × Vec n},
    follows (satStep A B C K L M) goal s l = true → satRun A B C K L M s (l.length + 1) = goal
  | [], s, h => by
    simp only [follows, Bool.and_eq_true, sameVec_iff] at h
    exact Prod.ext h.1 h.2
  | t :: l, s, h => by
    simp only [follows, Bool.and_eq_true, sameVec_iff] at h
    rw [List.length_cons, satRun_head, show satStep A B C K L M s = t from Prod.ext h.1.1 h.1.2]
    exact run_of_follows h.2

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, nonzero_iff] at h
  obtain ⟨⟨⟨h1, _⟩, h3⟩, h4⟩ := h
  have h5 := run_of_follows h3
  exact ⟨ObserverCert.sound _ h1, satRun_periodic h5,
    periodic_not_vanishing (Nat.succ_pos _) h5 h4⟩

end SaturationCert

/-- A growing plant with one state that starts outside the reach of a limited input. -/
structure RunawayCert where
  plant : Rat
  limit : Rat
  start : Rat

namespace RunawayCert
variable (c : RunawayCert)

def faults : List Tag :=
  need (decide (1 < c.plant)) .plantNotGrowing ++
  need (decide (0 < c.limit)) .limitNotPositive ++
  need (decide (c.limit < (c.plant - 1) * c.start)) .startInside

/-- No input within the limits keeps the state bounded. -/
def Claim : Prop := ∀ x w : Nat → Rat, x 0 = c.start → (∀ k, x (k + 1) = c.plant * x k + w k) →
  (∀ k, -c.limit ≤ w k ∧ w k ≤ c.limit) → ∀ M, ∃ k, M < x k

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨h1, _⟩, h3⟩ := h
  exact fun x w h0 hx hw => (bounded_input_runaway h1 hx hw (by rw [h0]; exact h3)).2

end RunawayCert

end ControlWaterbed
