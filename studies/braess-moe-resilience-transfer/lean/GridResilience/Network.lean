import GridResilience.Toolkit
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false
namespace GridResilience
/-! ## 1. One network for all four mechanisms, Thomson's principle and Rayleigh's law

A network has nodes `0..n-1` and directed lines `0..m-1`. A flow is a number per line, positive from `src` to
`dst`. Kirchhoff flows, traffic and phase-locked power flows are all flows on such a network. -/

structure Net where
  n : Nat
  m : Nat
  src : Nat → Nat
  dst : Nat → Nat

namespace Net
/-- Every line joins two nodes of the network. -/
def Ok (N : Net) : Prop := ∀ e, e < N.m → N.src e < N.n ∧ N.dst e < N.n
/-- The same network with one more line, the line of index `N.m`. -/
def more (N : Net) : Net := { N with m := N.m + 1 }
end Net

section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- Net flow out of node `i`. -/
def div (N : Net) (f : Nat → K) (i : Nat) : K :=
  sum N.m fun e => (delta (N.src e) i - delta (N.dst e) i) * f e

/-- Potential difference along line `e`. -/
def drop (N : Net) (v : Nat → K) (e : Nat) : K := v (N.src e) - v (N.dst e)

/-- `f` meets the injections `p` at every node (Kirchhoff's current law). -/
def Carries (N : Net) (p f : Nat → K) : Prop := ∀ i, i < N.n → div N f i = p i

/-- **Summation by parts.** Every later result about conserved flows uses this identity. -/
theorem by_parts {N : Net} (ok : N.Ok) (v f : Nat → K) :
    sum N.n (fun i => v i * div N f i) = sum N.m (fun e => drop N v e * f e) := by
  have h : ∀ i, v i * div N f i = sum N.m fun e => v i * ((delta (N.src e) i - delta (N.dst e) i) * f e) :=
    fun i => (sum_mul _ _ _).symm
  rw [sum_congr fun i _ => h i, sum_comm]
  refine sum_congr fun e he => ?_
  have e1 := sum_delta v (ok e he).1
  have e2 := sum_delta v (ok e he).2
  have : ∀ i, v i * ((delta (N.src e) i - delta (N.dst e) i) * f e)
      = f e * (v i * delta (N.src e) i - v i * delta (N.dst e) i) := fun i => by grind
  rw [sum_congr fun i _ => this i, sum_mul, sum_sub, e1, e2]
  unfold drop; grind

theorem by_parts_carries {N : Net} (ok : N.Ok) {p f : Nat → K} (c : Carries N p f) (v : Nat → K) :
    sum N.n (fun i => v i * p i) = sum N.m (fun e => drop N v e * f e) := by
  rw [← by_parts ok]; exact sum_congr fun i hi => by rw [c i hi]

theorem div_add (N : Net) (f g : Nat → K) (i : Nat) : div N (fun e => f e + g e) i = div N f i + div N g i := by
  unfold div; rw [← sum_add]; exact sum_congr fun e _ => by grind
theorem div_sub (N : Net) (f g : Nat → K) (i : Nat) : div N (fun e => f e - g e) i = div N f i - div N g i := by
  unfold div; rw [← sum_sub]; exact sum_congr fun e _ => by grind
theorem div_smul (N : Net) (c : K) (f : Nat → K) (i : Nat) : div N (fun e => c * f e) i = c * div N f i := by
  unfold div; rw [← sum_mul]; exact sum_congr fun e _ => by grind
theorem div_congr {N : Net} {f g : Nat → K} (h : ∀ e, e < N.m → f e = g e) (i : Nat) : div N f i = div N g i := by
  unfold div; exact sum_congr fun e he => by rw [h e he]
theorem div_single {N : Net} {l : Nat} (hl : l < N.m) (c : K) (i : Nat) :
    div N (fun e => if e = l then c else 0) i = (delta (N.src l) i - delta (N.dst l) i) * c := by
  unfold div
  rw [sum_split _ hl]
  rw [sum_congr (g := fun _ => 0) fun e _ => by by_cases h : e = l <;> simp [h] <;> grind]
  rw [sum_zero]; simp; grind
theorem div_more (N : Net) (f : Nat → K) (i : Nat) :
    div N.more f i = div N f i + (delta (N.src N.m) i - delta (N.dst N.m) i) * f N.m := rfl

theorem drop_add (N : Net) (v w : Nat → K) (c : K) (e : Nat) :
    drop N (fun i => v i + c * w i) e = drop N v e + c * drop N w e := by unfold drop; grind

/-! ### Thomson's principle -/

/-- Dissipation `sum r f^2`. -/
def energy (N : Net) (r f : Nat → K) : K := sum N.m fun e => r e * (f e * f e)

/-- Ohm's law with potential `v`: this is Kirchhoff's voltage law in its integrated form. -/
def Ohm (N : Net) (r v f : Nat → K) : Prop := ∀ e, e < N.m → r e * f e = drop N v e

/-- **Exact slack.** A flow that comes from a potential is orthogonal to every circulation `d`. -/
theorem thomson_slack {N : Net} (ok : N.Ok) {r v f d : Nat → K} (h : Ohm N r v f) (hd : Carries N (fun _ => 0) d) :
    energy N r (fun e => f e + d e) = energy N r f + energy N r d := by
  have z := by_parts_carries ok hd v
  rw [sum_congr (g := fun _ => 0) (fun i _ => by grind), sum_zero] at z
  have : energy N r (fun e => f e + d e)
      = energy N r f + energy N r d + 2 * sum N.m (fun e => drop N v e * d e) := by
    unfold energy
    rw [← sum_mul, ← sum_add, ← sum_add]
    exact sum_congr fun e he => by rw [← h e he]; grind
  rw [this, ← z]; grind

/-- The same slack, written for an arbitrary competitor `g` with the same injections. -/
theorem thomson_gap {N : Net} (ok : N.Ok) {r p v f g : Nat → K} (h : Ohm N r v f) (cf : Carries N p f)
    (cg : Carries N p g) : energy N r g = energy N r f + energy N r (fun e => g e - f e) := by
  rw [← thomson_slack ok h (d := fun e => g e - f e)]
  · exact sum_congr fun e _ => by grind
  · intro i hi; rw [div_sub, cf i hi, cg i hi]; grind

theorem energy_nonneg {N : Net} {r : Nat → K} (hr : ∀ e, e < N.m → 0 ≤ r e) (f : Nat → K) : 0 ≤ energy N r f :=
  sum_nonneg fun e he => mul_nonneg (hr e he) (sq_nonneg _)

/-- **Thomson.** The potential flow minimizes dissipation, and it is the only minimizer. -/
theorem thomson {N : Net} (ok : N.Ok) {r p v f g : Nat → K} (hr : ∀ e, e < N.m → 0 < r e) (h : Ohm N r v f)
    (cf : Carries N p f) (cg : Carries N p g) :
    energy N r f ≤ energy N r g ∧ (energy N r g = energy N r f ↔ ∀ e, e < N.m → g e = f e) := by
  have s := thomson_gap ok h cf cg
  have n := energy_nonneg (N := N) (r := r) (fun e he => Std.le_of_lt (hr e he)) (fun e => g e - f e)
  refine ⟨by grind, fun q => ?_, fun q => sum_congr fun e he => by rw [q e he]⟩
  have z : energy N r (fun e => g e - f e) = 0 := by grind
  intro e he
  have := sum_eq_zero (fun e he => mul_nonneg (Std.le_of_lt (hr e he)) (sq_nonneg _)) z e he
  have p := hr e he
  have : (g e - f e) * (g e - f e) = 0 := by grind
  grind

/-- Dissipation equals injected power. -/
theorem energy_eq_power {N : Net} (ok : N.Ok) {r p v f : Nat → K} (h : Ohm N r v f) (cf : Carries N p f) :
    energy N r f = sum N.n fun i => v i * p i := by
  rw [by_parts_carries ok cf]; exact sum_congr fun e he => by rw [← h e he]; grind

/-! ### Rayleigh's law -/

/-- **Exact Rayleigh drop.** `f'` is the potential flow for the new resistances `r'`, and `f` is any flow with
the same injections, for example the old minimizer. The dissipations differ by exactly these two sums. -/
theorem rayleigh_exact {N : Net} (ok : N.Ok) {r r' p v' f f' : Nat → K} (h' : Ohm N r' v' f')
    (cf : Carries N p f) (cf' : Carries N p f') :
    energy N r f = energy N r' f' + energy N r' (fun e => f e - f' e) + energy N (fun e => r e - r' e) f := by
  rw [← thomson_gap ok h' cf' cf]
  unfold energy; rw [← sum_add]; exact sum_congr fun e _ => by grind

/-- **Rayleigh monotonicity.** Lowering resistances never raises the minimum dissipation. -/
theorem rayleigh {N : Net} (ok : N.Ok) {r r' p v' f f' : Nat → K} (hr' : ∀ e, e < N.m → 0 ≤ r' e)
    (le : ∀ e, e < N.m → r' e ≤ r e) (h' : Ohm N r' v' f') (cf : Carries N p f)
    (cf' : Carries N p f') : energy N r' f' ≤ energy N r f := by
  have := rayleigh_exact (r := r) ok h' cf cf'
  have a := energy_nonneg hr' (fun e => f e - f' e)
  have b := energy_nonneg (N := N) (r := fun e => r e - r' e) (fun e he => by have := le e he; grind) f
  grind

/-- Equality needs every improved line to have been idle. -/
theorem rayleigh_strict {N : Net} (ok : N.Ok) {r r' p v' f f' : Nat → K} (hr' : ∀ e, e < N.m → 0 ≤ r' e)
    (le : ∀ e, e < N.m → r' e ≤ r e) (h' : Ohm N r' v' f') (cf : Carries N p f)
    (cf' : Carries N p f') {l : Nat} (hl : l < N.m) (lt : r' l < r l) (used : f l ≠ 0) :
    energy N r' f' < energy N r f := by
  have := rayleigh_exact (r := r) ok h' cf cf'
  have a := energy_nonneg hr' (fun e => f e - f' e)
  have b : 0 < energy N (fun e => r e - r' e) f :=
    sum_pos (fun e he => mul_nonneg (by have := le e he; grind) (sq_nonneg _)) hl
      (mul_pos (by grind) (sq_pos used))
  grind

/-- **A new line never raises the minimum dissipation**, whatever its resistance. This is the sense in which
Braess's paradox cannot happen for losses. -/
theorem new_line_never_raises_dissipation {N : Net} (ok : N.more.Ok) {r p f v' f' : Nat → K}
    (hr : ∀ e, e < N.more.m → 0 < r e) (h' : Ohm N.more r v' f') (cf : Carries N p f)
    (cf' : Carries N.more p f') : energy N.more r f' ≤ energy N r f := by
  let g : Nat → K := fun e => if e = N.m then 0 else f e
  have eg : ∀ e, e < N.m → g e = f e := fun e he => by simp [g, Nat.ne_of_lt he]
  have em : g N.m = 0 := by simp [g]
  have cg : Carries N.more p g := fun i hi => by
    rw [div_more, div_congr eg, cf i hi, em]; grind
  have := (thomson ok hr h' cf' cg).1
  have k : energy N.more r g = energy N r f := by
    show energy N r g + r N.m * (g N.m * g N.m) = _
    rw [em]
    have : energy N r g = energy N r f := sum_congr fun e he => by rw [eg e he]
    rw [this]; grind
  rw [k] at this; exact this

/-! ### Cuts -/

/-- Indicator of a node set given as a Boolean test. -/
def bit (b : Bool) : K := if b then 1 else 0
/-- Total injection inside `S`. -/
def inside (N : Net) (S : Nat → Bool) (p : Nat → K) : K := sum N.n fun i => bit (S i) * p i
/-- Total weight of the lines with exactly one end in `S`. -/
def across (N : Net) (S : Nat → Bool) (k : Nat → K) : K :=
  sum N.m fun e => if S (N.src e) = S (N.dst e) then 0 else k e

/-- **Cut balance.** What `S` injects leaves through its boundary. -/
theorem cut_balance {N : Net} (ok : N.Ok) {p f : Nat → K} (c : Carries N p f) (S : Nat → Bool) :
    inside N S p = sum N.m fun e => (bit (S (N.src e)) - bit (S (N.dst e))) * f e :=
  by_parts_carries ok c fun i => bit (S i)

/-- **Cut bound.** If line `e` can carry at most `k e`, then `S` can export at most the capacity of its
boundary. Thermal limits and synchronization limits are both of this form. -/
theorem cut_bound {N : Net} (ok : N.Ok) {p f k : Nat → K} (c : Carries N p f)
    (h : ∀ e, e < N.m → Within (k e) (f e)) (S : Nat → Bool) : Within (across N S k) (inside N S p) := by
  rw [cut_balance ok c]
  refine sum_within fun e he => ?_
  have := h e he
  unfold bit Within at *
  cases S (N.src e) <;> cases S (N.dst e) <;> simp <;> grind

/-- **Islanding obstruction.** If every line across the boundary of `S` is dead and `S` has a net injection,
no flow at all balances the network. In particular no potential does. -/
theorem island_infeasible {N : Net} (ok : N.Ok) {p : Nat → K} {S : Nat → Bool} {dead : Nat → Prop}
    (sever : ∀ e, e < N.m → S (N.src e) ≠ S (N.dst e) → dead e) (net : inside N S p ≠ 0) :
    ¬ ∃ f : Nat → K, (∀ e, e < N.m → dead e → f e = 0) ∧ Carries N p f := by
  rintro ⟨f, hf, c⟩
  apply net
  rw [cut_balance ok c, sum_congr (g := fun _ => 0), sum_zero]
  intro e he
  by_cases s : S (N.src e) = S (N.dst e)
  · rw [s]; grind
  · rw [hf e he (sever e he s)]; grind
end
end GridResilience
