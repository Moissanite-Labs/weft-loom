import ControlWaterbed.Examples

namespace Transfer.Updates
open ControlWaterbed

/-- Scalar parameter w, target b, delayed gradient of (w-b)^2/2. -/
def Update (b a K : Rat) (d : Nat) (w : Nat → Rat) : Prop :=
  ∀ t, w (t+d+1) = b + a*(w (t+d)-b) - K*(w t-b)

def Learns (b a K : Rat) (d : Nat) := ∀ w, Update b a K d w → Tends w b

theorem centre {w : Nat → Rat} {a b K : Rat} {d : Nat} :
    Update b a K d w ↔ DelayLoop a K d (fun t => w t-b) := by
  unfold Update DelayLoop
  exact ⟨fun h t => by have := h t; grind, fun h t => by have := h t; grind⟩

theorem learns_iff (b a K : Rat) (d : Nat) : Learns b a K d ↔ DelayStable a K d := by
  constructor
  · intro h e he
    have hw : Update b a K d (fun t => e t+b) := by
      intro t
      have := he t
      grind
    have z := (h _ hw).sub (tends_const b)
    rw [show b-b = 0 by grind] at z
    exact z.congr fun t => by grind
  · intro h w hw
    have z := (h _ (centre.1 hw)).add (tends_const b)
    rw [show 0+b = b by grind] at z
    exact z.congr fun t => by grind

def slack (K : Rat) := 1 - K - K*K

theorem golden_cut (b K : Rat) : Learns b 1 K 2 ↔ 0 < K ∧ 0 < slack K := by
  rw [learns_iff, (integrator_ranges K).2.2]
  unfold slack
  grind

theorem adjacent_gains (b : Rat) :
    Learns b 1 (144/233) 2 ∧ ¬ Learns b 1 (89/144) 2 ∧
    slack (144/233) = 1/54289 ∧ slack (89/144) = -1/20736 ∧
    (89/144 : Rat) - 144/233 = 1/33552 := by
  rw [golden_cut, golden_cut]
  decide +kernel

theorem irrational_boundary (b : Rat) :
    ¬ ∃ c : Rat, ∀ K, Learns b 1 K 2 ↔ 0 < K ∧ K < c := by
  rintro ⟨c,h⟩
  exact no_rational_ceiling ⟨c, fun K => (learns_iff b 1 K 2).symm.trans (h K)⟩

theorem delay_reversal (b : Rat) :
    (¬ Learns b (-1/2) (3/4) 0 ∧ Learns b (-1/2) (3/4) 1) ∧
    (Learns b 1 (5/4) 0 ∧ ¬ Learns b 1 (5/4) 1) := by
  simp only [learns_iff]
  refine ⟨delay_can_help, ?_⟩
  rw [(integrator_ranges _).1, (integrator_ranges _).2.1]
  decide +kernel

/-- A bad finite comparison cannot overturn the exact asymptotic verdict. -/
theorem first_step_tie (b K : Rat) (w : Nat → Rat) (h : Update b 1 K 2 w)
    (flat : w 0 = w 2) : w 3 - b = (1-K)*(w 2-b) := by
  have e : w 3 = b + 1*(w 2-b) - K*(w 0-b) := h 0
  grind

end Transfer.Updates
