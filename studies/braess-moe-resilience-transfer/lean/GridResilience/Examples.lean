import GridResilience.Sync
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false
namespace GridResilience
/-! ## 10. Worked examples in closed form -/
section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- **Braess's example in the textbook form**, by route flows and without node times. Before the shortcut any
split `x + y = 1` in which used routes are fastest costs `3/2` on every used route. After it, any such split
`x + y + z = 1` puts everybody on the shortcut route at cost `2`. -/
theorem braess_textbook :
    (∀ x y : K, 0 ≤ x → 0 ≤ y → x + y = 1 → (0 < x → x + 1 ≤ 1 + y) → (0 < y → 1 + y ≤ x + 1) →
      x = 1 / 2 ∧ y = 1 / 2 ∧ x + 1 = 3 / 2 ∧ 1 + y = 3 / 2)
    ∧ ∀ x y z : K, 0 ≤ x → 0 ≤ y → 0 ≤ z → x + y + z = 1 →
      (0 < x → (x + z) + 1 ≤ 1 + (y + z) ∧ (x + z) + 1 ≤ (x + z) + (y + z)) →
      (0 < y → 1 + (y + z) ≤ (x + z) + 1 ∧ 1 + (y + z) ≤ (x + z) + (y + z)) →
      (0 < z → (x + z) + (y + z) ≤ (x + z) + 1 ∧ (x + z) + (y + z) ≤ 1 + (y + z)) →
      x = 0 ∧ y = 0 ∧ z = 1 ∧ (x + z) + (y + z) = 2 := by
  constructor
  · intro x y hx hy h a b
    have : x = y := by
      rcases lt_or_le 0 x with p | p <;> rcases lt_or_le 0 y with q | q
      · have := a p; have := b q; grind
      · have := a p; grind
      · have := b q; grind
      · grind
    grind
  · intro x y z hx hy hz h a b _
    have : x = 0 := by
      rcases lt_or_le 0 x with p | p
      · have := (a p).2; grind
      · grind
    have : y = 0 := by
      rcases lt_or_le 0 y with p | p
      · have := (b p).2; grind
      · grind
    grind

/-! ### A new line that overloads an old one -/

/-- Susceptances `2, 1, 1, 2` on the square and `2` on the new line `1→2`. -/
def squareB : Nat → K := entries [2, 1, 1, 2, 2]

theorem square_flows {P : K} {v : Nat → K} (s : Solves (diamond 4) squareB (entries [P, 0, 0, -P]) v) :
    ∀ e, e < 4 → lineFlow (diamond 4) squareB v e = P / 2 := by
  have h0 := s 0 (by decide); have h1 := s 1 (by decide); have h2 := s 2 (by decide)
  have d := diamond_div4 (lineFlow (diamond 4) squareB v)
  rw [d.1] at h0; rw [d.2.1] at h1; rw [d.2.2.1] at h2
  refine below4 ?_ ?_ ?_ ?_ <;> simp [lineFlow, drop, diamond, squareB, entries] at * <;> grind

theorem braced_flows {P : K} {v : Nat → K} (s : Solves (diamond 5) squareB (entries [P, 0, 0, -P]) v) :
    lineFlow (diamond 5) squareB v 0 = 3 * P / 5 ∧ lineFlow (diamond 5) squareB v 1 = 2 * P / 5
      ∧ lineFlow (diamond 5) squareB v 2 = 2 * P / 5 ∧ lineFlow (diamond 5) squareB v 3 = 3 * P / 5
      ∧ lineFlow (diamond 5) squareB v 4 = P / 5 := by
  have h0 := s 0 (by decide); have h1 := s 1 (by decide); have h2 := s 2 (by decide)
  have d := diamond_div5 (lineFlow (diamond 5) squareB v)
  rw [d.1] at h0; rw [d.2.1] at h1; rw [d.2.2.1] at h2
  simp [lineFlow, drop, diamond, squareB, entries] at *
  refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> grind

theorem square_solves (P : K) : Solves (diamond 4) squareB (entries [P, 0, 0, -P]) (entries [3 * P / 4, P / 2, P / 4, 0])
    ∧ Solves (diamond 5) squareB (entries [P, 0, 0, -P]) (entries [7 * P / 10, 2 * P / 5, 3 * P / 10, 0]) := by
  have d := diamond_div4 (lineFlow (diamond 4) squareB (entries [3 * P / 4, P / 2, P / 4, 0]))
  have d' := diamond_div5 (lineFlow (diamond 5) squareB (entries [7 * P / 10, 2 * P / 5, 3 * P / 10, 0]))
  constructor <;> refine below4 ?_ ?_ ?_ ?_ <;>
    simp [lineFlow, drop, diamond, squareB, entries] at * <;> grind

/-- **Building a line lowers what the grid can carry.** With limit `11/10` on every line the square carries
exactly the transfers `|P| ≤ 11/5`. After line `1→2` is added, with the same limit, it carries exactly
`|P| ≤ 11/6`. So a transfer of `2` is safe before and overloads line `0→1` after. -/
theorem capacity_falls (P : K) :
    ((∃ v, Solves (diamond 4) squareB (entries [P, 0, 0, -P]) v
        ∧ Safe (diamond 4) (fun _ => 11 / 10) (lineFlow (diamond 4) squareB v)) ↔ Within (11 / 5) P)
    ∧ ((∃ v, Solves (diamond 5) squareB (entries [P, 0, 0, -P]) v
        ∧ Safe (diamond 5) (fun _ => 11 / 10) (lineFlow (diamond 5) squareB v)) ↔ Within (11 / 6) P) := by
  constructor
  · constructor
    · rintro ⟨v, s, w⟩
      have a := square_flows s 0 (by decide)
      have b := w 0 (by decide)
      rw [a] at b; unfold Within at *; grind
    · intro w
      refine ⟨_, (square_solves P).1, fun e he => ?_⟩
      rw [square_flows (square_solves P).1 e he]; unfold Within at *; grind
  · constructor
    · rintro ⟨v, s, w⟩
      have a := (braced_flows s).1
      have b := w 0 (by decide)
      rw [a] at b; unfold Within at *; grind
    · intro w
      have f := braced_flows (square_solves P).2
      refine ⟨_, (square_solves P).2, below5 ?_ ?_ ?_ ?_ ?_⟩
      · rw [f.1]; unfold Within at *; grind
      · rw [f.2.1]; unfold Within at *; grind
      · rw [f.2.2.1]; unfold Within at *; grind
      · rw [f.2.2.2.1]; unfold Within at *; grind
      · rw [f.2.2.2.2]; unfold Within at *; grind

/-- **The paradox and Rayleigh's law side by side.** At transfer 2 the new line lifts the flow on line `0→1`
from `1` to `6/5`, past the limit `11/10`, while the losses fall from `3` to `14/5`. -/
theorem thermal_braess {v w : Nat → K} (sv : Solves (diamond 4) squareB (entries [2, 0, 0, -2]) v)
    (sw : Solves (diamond 5) squareB (entries [2, 0, 0, -2]) w) :
    (∀ e, e < 4 → lineFlow (diamond 4) squareB v e = 1) ∧ lineFlow (diamond 5) squareB w 0 = 6 / 5
      ∧ (1 : K) < 11 / 10 ∧ (11 / 10 : K) < 6 / 5
      ∧ loss (diamond 4) squareB v = 3 ∧ loss (diamond 5) squareB w = 14 / 5 := by
  have a := square_flows sv
  have b := braced_flows sw
  have a0 := a 0 (by decide); have a1 := a 1 (by decide); have a2 := a 2 (by decide); have a3 := a 3 (by decide)
  refine ⟨fun e he => by rw [a e he]; grind, by rw [b.1]; grind, by grind, by grind, ?_, ?_⟩
  · simp [loss, sum, lineFlow, drop, diamond, squareB, entries] at *
    have h0 : v 0 - v 1 = 1 / 2 := by grind
    have h1 : v 0 - v 2 = 1 := by grind
    have h2 : v 1 - v 3 = 1 := by grind
    have h3 : v 2 - v 3 = 1 / 2 := by grind
    rw [h0, h1, h2, h3]; grind
  · simp [loss, sum, lineFlow, drop, diamond, squareB, entries] at *
    have h0 : w 0 - w 1 = 3 / 5 := by grind
    have h1 : w 0 - w 2 = 4 / 5 := by grind
    have h2 : w 1 - w 3 = 4 / 5 := by grind
    have h3 : w 2 - w 3 = 3 / 5 := by grind
    have h4 : w 1 - w 2 = 1 / 5 := by grind
    rw [h0, h1, h2, h3, h4]; grind

/-! ### The triangle near its true limit -/

/-- **A line past a quarter turn can be stable.** On the unit triangle a transfer of `44/25` locks with the
direct line at cosine `-7/25`, and every nonconstant direction still has positive stiffness. By `mesh_gap` a
transfer of `9/5` cannot lock at any angles, while every cut allows `2`. -/
theorem mesh_near_limit : ∃ x y : Nat → K, Locked triangle (fun _ => 1) (entries [44 / 25, -44 / 25, 0]) x y
    ∧ cs triangle x y 0 = -7 / 25
    ∧ ∀ z : Nat → K, (z 0 ≠ z 1 ∨ z 0 ≠ z 2) → 0 < stiff triangle (fun e => 1 * cs triangle x y e) z := by
  refine ⟨entries [-7 / 25, 1, 3 / 5], entries [24 / 25, 0, 4 / 5], ⟨fun i hi => ?_, fun i hi => ?_⟩, ?_, ?_⟩
  · match i, hi with
    | 0, _ | 1, _ | 2, _ => simp [entries] <;> grind
    | i + 3, h => exact absurd h (by simp [triangle])
  · match i, hi with
    | 0, _ | 1, _ | 2, _ => simp [div, triangle, sum, delta, entries, sn] <;> grind
    | i + 3, h => exact absurd h (by simp [triangle])
  · simp [cs, triangle, entries]; grind
  · intro z ne
    simp [loss, sum, drop, triangle, cs, entries]
    -- `(3/5)(a^2 + b^2) - (7/25)(a + b)^2` with `a = z0 - z2`, `b = z2 - z1`
    have ha : ∃ a, a = z 0 - z 2 := ⟨_, rfl⟩
    have hb : ∃ b, b = z 2 - z 1 := ⟨_, rfl⟩
    obtain ⟨a, ha⟩ := ha; obtain ⟨b, hb⟩ := hb
    have e : z 0 - z 1 = a + b := by grind
    have s := sq_nonneg (a - b)
    have pa := sq_nonneg a
    have pb := sq_nonneg b
    rw [e, ← ha, ← hb]
    by_cases q : a = 0
    · have : b ≠ 0 := by grind
      have := sq_pos this
      grind
    · have := sq_pos q
      grind
end
end GridResilience
