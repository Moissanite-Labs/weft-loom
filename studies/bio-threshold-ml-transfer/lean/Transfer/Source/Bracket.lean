import Transfer.Source.SIR
/-
Rational brackets for long epidemic runs. Exact values double in length at every step, so runs are
enclosed between numbers with a fixed count of decimals, rounded outward.
-/
namespace BioThreshold
namespace Sir

def down (d : Nat) (x : Rat) : Rat := ((x * (10 ^ d : Nat)).floor : Rat) / (10 ^ d : Nat)
def up (d : Nat) (x : Rat) : Rat := ((x * (10 ^ d : Nat)).ceil : Rat) / (10 ^ d : Nat)

theorem ten_pow_pos (d : Nat) : (0 : Rat) < ((10 ^ d : Nat) : Rat) :=
  Rat.natCast_pos.2 (Nat.pow_pos (by decide))

theorem down_le (d : Nat) (x : Rat) : down d x ≤ x := by
  unfold down; rw [div_le_iff (ten_pow_pos d)]; exact Rat.floor_le _

theorem le_up (d : Nat) (x : Rat) : x ≤ up d x := by
  unfold up; rw [le_div_iff (ten_pow_pos d)]; exact Rat.le_ceil

/-- Lower and upper bounds for susceptible and infected fractions. -/
structure Br where
  sl : Rat
  su : Rat
  il : Rat
  iu : Rat

def Br.next (d : Nat) (b g : Rat) (B : Br) : Br :=
  ⟨max 0 (down d (B.sl * (1 - b * B.iu))), up d (B.su * (1 - b * B.il)),
   max 0 (down d (B.il * (1 - g + b * B.sl))), min 1 (up d (B.iu * (1 - g + b * B.su)))⟩

structure Encl (B : Br) (x : Sir) : Prop where
  sl0 : 0 ≤ B.sl
  il0 : 0 ≤ B.il
  iu1 : B.iu ≤ 1
  sl : B.sl ≤ x.s
  su : x.s ≤ B.su
  il : B.il ≤ x.i
  iu : x.i ≤ B.iu

/-- The bracket of a known state. -/
def Br.point (s i : Rat) : Br := ⟨s, s, i, i⟩

theorem Encl.point {x : Sir} (h : Valid x) : Encl (Br.point x.s x.i) x :=
  ⟨h.s0, h.i0, by have := h.total; have := h.s0; have := h.r0; show x.i ≤ 1; grind,
    Rat.le_refl, Rat.le_refl, Rat.le_refl, Rat.le_refl⟩

theorem Encl.next {b g : Rat} (hr : Rates b g) {B : Br} {x : Sir} (hv : Valid x) (h : Encl B x)
    (d : Nat) : Encl (B.next d b g) (step b g x) := by
  obtain ⟨h1, h2, h3, h4, h5, h6, h7⟩ := h
  have hv' := hv.step (Rat.le_of_lt hr.b0) hr.b1 (Rat.le_of_lt hr.g0) hr.g1
  have hb := Rat.le_of_lt hr.b0
  have hi1 : x.i ≤ 1 := Rat.le_trans h7 h3
  have es : (step b g x).s = x.s * (1 - b * x.i) := by show _ - _ = _; grind
  have ei : (step b g x).i = x.i * (1 - g + b * x.s) := by show _ + _ - _ = _; grind
  have hbi : b * B.iu ≤ 1 := by
    have := mul_le_mul' hr.b1 h3 (Rat.le_trans hv.i0 h7) (by decide); grind
  have a1 := mul_le_left h6 hb
  have a2 := mul_le_left h7 hb
  have a3 := mul_le_left h4 hb
  have a4 := mul_le_left h5 hb
  have hg := hr.g1
  have hsl := Rat.mul_nonneg hb h1
  have hxs := Rat.mul_nonneg hb hv.s0
  have b1 : B.sl * (1 - b * B.iu) ≤ (step b g x).s := by
    rw [es]; exact mul_le_mul' h4 (by grind) (by grind) hv.s0
  have b2 : (step b g x).s ≤ B.su * (1 - b * B.il) := by
    rw [es]; exact mul_le_mul' h5 (by grind) (by grind) (Rat.le_trans hv.s0 h5)
  have b3 : B.il * (1 - g + b * B.sl) ≤ (step b g x).i := by
    rw [ei]; exact mul_le_mul' h6 (by grind) (by grind) hv.i0
  have b4 : (step b g x).i ≤ B.iu * (1 - g + b * B.su) := by
    rw [ei]; exact mul_le_mul' h7 (by grind) (by grind) (Rat.le_trans hv.i0 h7)
  have c1 := down_le d (B.sl * (1 - b * B.iu))
  have c2 := le_up d (B.su * (1 - b * B.il))
  have c3 := down_le d (B.il * (1 - g + b * B.sl))
  have c4 := le_up d (B.iu * (1 - g + b * B.su))
  have hs0' := hv'.s0
  have hi0' := hv'.i0
  have hi1' : (step b g x).i ≤ 1 := by have := hv'.total; have := hv'.r0; grind
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · show 0 ≤ max _ _; grind
  · show 0 ≤ max _ _; grind
  · show min _ _ ≤ 1; grind
  · show max _ _ ≤ _; grind
  · show _ ≤ up _ _; grind
  · show max _ _ ≤ _; grind
  · show _ ≤ min _ _; grind

theorem Encl.orbit {b g : Rat} (hr : Rates b g) {B : Br} {x : Sir} (hv : Valid x) (h : Encl B x)
    (d t : Nat) : Encl (orbit (Br.next d b g) B t) (orbit (step b g) x t) := by
  induction t with
  | zero => exact h
  | succ t ih => exact ih.next hr (hv.orbit hr t) d

/-- Bracket after one-off isolation. -/
def Br.isolate (c : Rat) (B : Br) : Br := ⟨B.sl, B.su, c * B.il, c * B.iu⟩

theorem Encl.isolate {c : Rat} (h0 : 0 ≤ c) (h1 : c ≤ 1) {B : Br} {x : Sir} (hv : Valid x)
    (h : Encl B x) : Encl (B.isolate c) (isolate c x) := by
  obtain ⟨h2, h3, h4, h5, h6, h7, h8⟩ := h
  have a1 := mul_le_right h1 (Rat.le_trans hv.i0 h8)
  exact ⟨h2, Rat.mul_nonneg h0 h3, by show c * B.iu ≤ 1; grind, h5, h6, mul_le_left h7 h0,
    mul_le_left h8 h0⟩

/-- Lower bound for all later susceptible fractions, read off a bracket. -/
def Br.tail (h : Rat) (B : Br) : Rat := B.sl * (1 - B.iu / (h - B.su))

theorem Encl.tail {b g : Rat} (hr : Rates b g) {B : Br} {x : Sir} (hv : Valid x) (h : Encl B x)
    (h1 : B.su < g / b) (h2 : B.iu < g / b - B.su) (t : Nat) :
    B.tail (g / b) ≤ (BioThreshold.orbit (step b g) x t).s := by
  have hk : 0 < g / b - B.su := by grind
  refine Rat.le_trans ?_ (tail_floor hr hv h.su h1 t)
  have e1 : x.i / (g / b - B.su) ≤ B.iu / (g / b - B.su) := by
    rw [div_le_iff hk, div_mul_self hk]; exact h.iu
  have e2 : B.iu / (g / b - B.su) ≤ 1 := by rw [div_le_iff hk]; grind
  exact mul_le_mul' h.sl (by grind) (by grind) hv.s0

end Sir
end BioThreshold
