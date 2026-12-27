import ControlWaterbed.Checker.Base
import ControlWaterbed.Sensitivity
import ControlWaterbed.Undershoot
/-
Certificates for the limits of feedback: one frequency, a grid of frequencies, zeros and first moves.
-/
namespace ControlWaterbed

/-! ### Finite responses with prescribed zeros -/

/-- The weighted sums of a response with the factor `1 - z w` telescope. -/
theorem withZero_sums {z : Rat} (hz : z ≠ 0) (h : Nat → Rat) (k : Nat) :
    psum (fun j => withZero z h j * (1 / z) ^ j) (k + 1) = h k * (1 / z) ^ k := by
  induction k with
  | zero => simp only [psum, withZero, Rat.pow_zero]; grind
  | succ k ih =>
    rw [psum, ih]
    show _ + (h (k + 1) - z * h k) * (1 / z) ^ (k + 1) = _
    rw [Rat.pow_succ]
    generalize (1 / z) ^ k = t
    have e : z * h k * (t * (1 / z)) = h k * t := by grind
    grind

/-- One real zero beyond 1 is enough: the step response of `fromZeros` takes both signs. -/
theorem fromZeros_both_signs {g z : Rat} {zs : List Rat} (hg : g ≠ 0) (hz : 1 < z) :
    (∃ n, step (fromZeros g (z :: zs)) n < 0) ∧ ∃ n, 0 < step (fromZeros g (z :: zs)) n := by
  refine zero_forces_both_signs (r := 1 / z) (div_pos (by decide) (by grind))
    (by rw [Rat.div_lt_iff (by grind)]; grind) (Tends.of_shift (k := zs.length + 2) ((tends_const 0).congr fun n => ?_))
    ⟨0, by rw [fromZeros_first]; exact hg⟩
  show 0 = psum (fun k => withZero z (fromZeros g zs) k * (1 / z) ^ k) (n + (zs.length + 2))
  rw [show n + (zs.length + 2) = n + zs.length + 1 + 1 by omega, withZero_sums (by grind),
    fromZeros_end _ _ _ (by omega), Rat.zero_mul]

theorem sign_pow (n : Nat) : (-1 : Rat) ^ n = if n % 2 = 1 then -1 else 1 := by
  induction n with
  | zero => rw [Rat.pow_zero]; rfl
  | succ n ih =>
    rw [Rat.pow_succ, ih]
    by_cases h : n % 2 = 1
    · rw [ite_eq_left h, ite_eq_right (by omega)]; grind
    · rw [ite_eq_right h, ite_eq_left (by omega)]; grind

/-! ### Certificates -/

/-- Loop value, sensitivities and bounds for their moduli at one frequency. -/
structure TradeoffCert where
  loop : Cx Rat
  sensitivity : Cx Rat
  complement : Cx Rat
  first : Rat
  second : Rat

namespace TradeoffCert
variable (c : TradeoffCert)

def faults : List Tag :=
  need (decide (c.sensitivity * (1 + c.loop) = 1)) .sensitivityMismatch ++
  need (decide (c.complement = c.loop * c.sensitivity)) .complementMismatch ++
  need (decide (0 ≤ c.first ∧ 0 ≤ c.second)) .boundNegative ++
  need (decide (Cx.normSq c.sensitivity ≤ c.first * c.first)) .firstBoundExceeded ++
  need (decide (Cx.normSq c.complement ≤ c.second * c.second)) .secondBoundExceeded

structure Claim : Prop where
  sum : c.sensitivity + c.complement = 1
  price : 1 ≤ c.first + c.second

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  have h6 := sensitivity_sum h1 h2
  exact ⟨h6, sensitivity_tradeoff h6 h3.1 h3.2 h4 h5⟩

end TradeoffCert

/-- A finite sensitivity response, a band where it is small, and the amplification elsewhere on four frequencies. -/
structure WaterbedCert where
  samples : List Rat
  band : List Nat
  level : Rat
  peakAt : Nat
  peakSquare : Rat
  forced : Rat

namespace WaterbedCert
variable (c : WaterbedCert)

def sample (k : Nat) : Rat := c.samples.getD k 0

def inBand (k : Nat) : Bool := c.band.contains k

/-- `|S|^2` at the frequency number `k`. -/
def square (k : Nat) : Rat := Cx.normSq (response c.sample c.samples.length ((⟨0, 1⟩ : Cx Rat) ^ k))

def faults : List Tag :=
  need (decide (c.sample 0 = 1)) .firstNotOne ++
  need (decide (c.samples.length ≤ 4)) .tooManySamples ++
  need (decide (0 ≤ c.level)) .levelNegative ++
  need (decide (∀ k : Fin 4, c.inBand k = true → c.square k ≤ c.level * c.level)) .bandNotQuiet ++
  need (decide (c.peakAt < 4 ∧ c.inBand c.peakAt = false)) .peakInBand ++
  need (decide (c.square c.peakAt = c.peakSquare ∧ ∀ k : Fin 4, c.inBand k = false → c.square k ≤ c.peakSquare))
    .peakMismatch ++
  need (decide (0 ≤ c.forced ∧ c.forced * (4 - bandCount Rat c.inBand 4) ≤ 4 - bandCount Rat c.inBand 4 * c.level))
    .peakNotForced

structure Claim : Prop where
  peak : c.square c.peakAt = c.peakSquare
  above : c.forced * c.forced ≤ c.peakSquare
  mean_square : gsum c.square 4 = 4 * gsum (fun j => c.sample j * c.sample j) c.samples.length
  every : ∀ (s : Nat → Rat) (M : Nat), s 0 = 1 → 0 < M → M ≤ 4 →
    (∀ k, k < 4 → c.inBand k = true → Cx.normSq (response s M ((⟨0, 1⟩ : Cx Rat) ^ k)) ≤ c.level * c.level) →
      ∃ k, k < 4 ∧ c.inBand k = false ∧ c.forced * c.forced ≤ Cx.normSq (response s M ((⟨0, 1⟩ : Cx Rat) ^ k))

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩ := h
  have every : ∀ (s : Nat → Rat) (M : Nat), s 0 = 1 → 0 < M → M ≤ 4 →
      (∀ k, k < 4 → c.inBand k = true → Cx.normSq (response s M ((⟨0, 1⟩ : Cx Rat) ^ k)) ≤ c.level * c.level) →
        ∃ k, k < 4 ∧ c.inBand k = false ∧ c.forced * c.forced ≤ Cx.normSq (response s M ((⟨0, 1⟩ : Cx Rat) ^ k)) :=
    fun s M hs h0 hM hb => waterbed_band grid_four hs h0 hM h3 hb ⟨_, h5⟩ h7.1 (by rw [count_four]; exact h7.2)
  have h0 : 0 < c.samples.length := by
    apply Nat.pos_of_ne_zero
    intro e
    have : c.samples = [] := List.length_eq_zero_iff.1 e
    unfold sample at h1
    rw [this] at h1
    exact absurd (show (0 : Rat) = 1 from h1) (by decide)
  obtain ⟨k, k1, k2, k3⟩ := every c.sample c.samples.length h1 h0 h2 fun k hk => h4 ⟨k, hk⟩
  refine ⟨h6.1, Rat.le_trans k3 (h6.2 ⟨k, k1⟩ k2), ?_, every⟩
  have h8 := grid_parseval grid_four c.sample h2
  rw [count_four] at h8
  exact h8

end WaterbedCert

/-- A stable system with a real zero beyond 1, its final value, and a time with a negative step response. -/
structure UndershootCert (n : Nat) where
  A : Mat n n
  input : Vec n
  output : Vec n
  direct : Rat
  form : Mat n n
  zero : Rat
  zeroState : Vec n
  steady : Vec n
  time : Nat

namespace UndershootCert
variable {n : Nat} (c : UndershootCert n)

/-- The final value of the step response. -/
def final : Rat := dot c.output c.steady + c.direct

/-- The step response. -/
def response (k : Nat) : Rat := step (impulse c.A c.input c.output c.direct) k

def faults : List Tag :=
  need (certifies c.form c.A) .firstNotStable ++
  need (decide (1 < c.zero)) .zeroNotBeyondOne ++
  need (sameVec (mv c.A c.zeroState + c.input) (c.zero ∙ c.zeroState) &&
    decide (dot c.output c.zeroState + c.direct = 0)) .zeroMismatch ++
  need (sameVec (mv c.A c.steady + c.input) c.steady) .steadyMismatch ++
  need (decide (0 < c.final)) .finalNotPositive ++
  need (decide (c.response c.time < 0)) .stepNotNegative

structure Claim : Prop where
  settles : Tends c.response c.final
  positive : 0 < c.final
  dips : c.response c.time < 0
  vanishes : Tends (fun k => psum (fun j => impulse c.A c.input c.output c.direct j * (1 / c.zero) ^ j) k) 0

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, Bool.and_eq_true, sameVec_iff, decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩ := h
  have hA := stable_of_certifies h1
  exact ⟨step_settles hA h4, h5, h6, IsZero.tends h2 h3 hA⟩

end UndershootCert

/-- A finite response given by its zeros, all real and beyond 1. Does it start in the wrong direction? -/
structure FirstMoveCert where
  gain : Rat
  zeros : List Rat
  wrongWay : Bool

namespace FirstMoveCert
variable (c : FirstMoveCert)

def faults : List Tag :=
  need (decide (c.gain ≠ 0)) .gainZero ++
  need (decide (∀ z ∈ c.zeros, 1 < z)) .zeroNotBeyondOne ++
  need (c.wrongWay == decide (c.zeros.length % 2 = 1)) .verdictMismatch

structure Claim : Prop where
  first : step (fromZeros c.gain c.zeros) 0 = c.gain
  last : ∀ k, c.zeros.length ≤ k → step (fromZeros c.gain c.zeros) k = c.gain * gainFactor c.zeros
  sign : c.wrongWay = true ↔ c.gain * (c.gain * gainFactor c.zeros) < 0
  both : c.zeros ≠ [] → (∃ n, step (fromZeros c.gain c.zeros) n < 0) ∧ ∃ n, 0 < step (fromZeros c.gain c.zeros) n

theorem sound (h : c.faults = []) : c.Claim := by
  simp only [faults, List.append_eq_nil_iff, need_nil, beq_iff_eq, decide_eq_true_eq] at h
  obtain ⟨⟨h1, h2⟩, h3⟩ := h
  refine ⟨?_, fromZeros_last _ _, ?_, ?_⟩
  · show 0 + fromZeros c.gain c.zeros 0 = c.gain
    rw [fromZeros_first]; grind
  · rw [h3, decide_eq_true_eq]
    have k1 := first_move_sign h2
    have k2 := sq_pos h1
    rw [sign_pow] at k1
    by_cases e : c.zeros.length % 2 = 1
    · rw [ite_eq_left e] at k1
      have := Rat.mul_pos k2 k1
      exact ⟨fun _ => by grind, fun _ => e⟩
    · rw [ite_eq_right e] at k1
      have := Rat.mul_pos k2 k1
      exact ⟨fun h => absurd h e, fun h => by grind⟩
  · intro hne
    cases hz : c.zeros with
    | nil => exact absurd hz hne
    | cons z zs => exact fromZeros_both_signs h1 (h2 z (by rw [hz]; exact List.mem_cons_self))

end FirstMoveCert

end ControlWaterbed
