import Transfer.Source.Examples

namespace Transfer
open BioThreshold BioThreshold.Sir

abbrev PairState := Sir × Sir

def readout (z : PairState) : Sir :=
  ⟨z.1.s + z.2.s, z.1.i + z.2.i, z.1.r + z.2.r⟩

def channel (b g signal : Rat) (x : Sir) : Sir :=
  ⟨x.s - b*x.s*signal, x.i + b*x.s*signal - g*x.i, x.r + g*x.i⟩

def recurrent (b g : Rat) (z : PairState) : PairState :=
  (channel b g (readout z).i z.1, channel b g (readout z).i z.2)

theorem read_step (b g : Rat) (z : PairState) :
    readout (recurrent b g z) = step b g (readout z) := by
  unfold readout recurrent channel step readout
  simp only [Sir.mk.injEq]
  grind

theorem read_run (b g : Rat) (z : PairState) (t : Nat) :
    readout (orbit (recurrent b g) z t) = orbit (step b g) (readout z) t := by
  induction t with
  | zero => rfl
  | succ t ih => rw [orbit, orbit, read_step, ih]

theorem read_freeze (c : Rat) (z : PairState) :
    readout (isolate c z.1, isolate c z.2) = isolate c (readout z) := by
  unfold readout isolate
  simp only [Sir.mk.injEq]
  grind

theorem clamped (g : Rat) (x : Sir) (t : Nat) :
    (orbit (step 0 g) x t).s = x.s ∧ (orbit (step 0 g) x t).i = (1-g)^t*x.i := by
  induction t with
  | zero => rw [Rat.pow_zero, orbit]; grind
  | succ t ih =>
    rw [orbit, Rat.pow_succ]
    show (orbit (step 0 g) x t).s - 0 * _ * _ = _ ∧
      (orbit (step 0 g) x t).i + 0 * _ * _ - g * _ = _
    grind

/-- Releasing the clamp strictly increases active error on the next step, then
    eventually leaves less capacity than keeping it for the same elapsed time. -/
theorem release_gap {b g : Rat} (hr : Rates b g) (hg : g < 1)
    {x : Sir} (hv : Valid x) (hs : g / b < x.s) (hi : 0 < x.i) (k : Nat) :
    let y := orbit (step 0 g) x k
    y.i < (step b g y).i ∧ ∃ T, ∀ t, T ≤ t →
      (orbit (step b g) y t).s < (orbit (step 0 g) x (k+t)).s := by
  let y := orbit (step 0 g) x k
  have hy : Valid y := by
    unfold y
    rw [← policy_const]
    exact hv.policy (fun _ => ⟨Rat.le_refl, by decide⟩) (Rat.le_of_lt hr.g0) hr.g1 k
  have hyi : 0 < y.i := by
    rw [show y.i = _ from (clamped g x k).2]
    exact Rat.mul_pos (Rat.pow_pos (by grind)) hi
  have hys : g / b < y.s := by rw [show y.s = _ from (clamped g x k).1]; exact hs
  constructor
  · change y.i < (step b g y).i
    rw [i_step_eq hr.b0]
    have := Rat.mul_pos hyi (Rat.mul_pos hr.b0 (show 0 < y.s - g/b by grind))
    grind
  · obtain ⟨T,hT⟩ := temporary_policy_wall (β := fun _ => b) hr hy
      (fun _ => ⟨Rat.le_of_lt hr.b0, hr.b1⟩) (L := 0) (fun _ _ => rfl) hyi
    refine ⟨T, fun t ht => ?_⟩
    have h := hT t ht
    rw [policy_const] at h
    rw [(clamped g x (k+t)).1]
    exact lt_of_lt_of_le h (Rat.le_of_lt hs)

theorem pre_beats_peak :
    ∃ T, ∀ t, T ≤ t → (Suite.timing_before_peak.run 19 t).s <
      (Suite.timing_before_peak.run 18 t).s := by
  have hc := Suite.timing_before_peak_claim
  obtain ⟨T,h⟩ := hc.rivals 19 (by decide +kernel)
  exact ⟨T, fun t ht => lt_of_lt_of_le (h t ht) (hc.best t)⟩
end Transfer
