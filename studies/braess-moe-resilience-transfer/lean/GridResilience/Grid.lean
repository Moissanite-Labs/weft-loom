import GridResilience.Network
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false
namespace GridResilience
/-! ## 2. DC power flow: outages, bridges, new lines and cascades

`b e` is the susceptance of line `e`. A dead line has susceptance zero. The flow on a line is `b e` times the
angle difference, and the angles `v` solve the network when these flows meet the injections. -/
section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

def lineFlow (N : Net) (b v : Nat → K) (e : Nat) : K := b e * drop N v e
def Solves (N : Net) (b p v : Nat → K) : Prop := Carries N p (lineFlow N b v)
/-- `h` carries one unit from `s` to `t`. -/
def Transfer (N : Net) (b : Nat → K) (s t : Nat) (h : Nat → K) : Prop :=
  Solves N b (fun i => delta s i - delta t i) h
/-- Dissipation of an angle profile. -/
def loss (N : Net) (b v : Nat → K) : K := sum N.m fun e => b e * (drop N v e * drop N v e)

theorem lineFlow_add (N : Net) (b v w : Nat → K) (c : K) (e : Nat) :
    lineFlow N b (fun i => v i + c * w i) e = lineFlow N b v e + c * lineFlow N b w e := by
  unfold lineFlow; rw [drop_add]; grind

theorem Solves.add {N : Net} {b p q v w : Nat → K} (h : Solves N b p v) (k : Solves N b q w) (c : K) :
    Solves N b (fun i => p i + c * q i) (fun i => v i + c * w i) := by
  intro i hi
  rw [div_congr fun e _ => lineFlow_add N b v w c e, div_add, div_smul, h i hi, k i hi]

theorem loss_eq {N : Net} (ok : N.Ok) {b p v : Nat → K} (h : Solves N b p v) :
    loss N b v = sum N.n fun i => v i * p i := by
  rw [by_parts_carries ok h]; exact sum_congr fun e _ => by unfold lineFlow; grind

/-- **The post-outage flow is unique**, even when some lines are dead. -/
theorem dc_unique {N : Net} (ok : N.Ok) {b p v w : Nat → K} (hb : ∀ e, e < N.m → 0 ≤ b e)
    (h : Solves N b p v) (k : Solves N b p w) : ∀ e, e < N.m → lineFlow N b v e = lineFlow N b w e := by
  have s := h.add k (-1)
  have z := loss_eq ok s
  rw [sum_congr (g := fun _ => 0) (fun i _ => by grind), sum_zero] at z
  intro e he
  have t := sum_eq_zero (fun e he => mul_nonneg (hb e he) (sq_nonneg _)) z e he
  have u := lineFlow_add N b v w (-1) e
  have : lineFlow N b (fun i => v i + -1 * w i) e * lineFlow N b (fun i => v i + -1 * w i) e = 0 := by
    unfold lineFlow; grind
  grind

/-! ### Losing a line -/

/-- The network after line `l` is out. -/
def kill (b : Nat → K) (l : Nat) : Nat → K := fun e => if e = l then 0 else b e
/-- Line outage distribution factor, from the potential `h` of a unit transfer across line `l`. -/
def lodf (N : Net) (b h : Nat → K) (l e : Nat) : K := lineFlow N b h e / (1 - lineFlow N b h l)

theorem lineFlow_kill (N : Net) (b v : Nat → K) (l e : Nat) :
    lineFlow N (kill b l) v e = if e = l then 0 else lineFlow N b v e := by
  unfold lineFlow kill; split <;> grind

theorem kill_nonneg {N : Net} {b : Nat → K} (hb : ∀ e, e < N.m → 0 ≤ b e) (l : Nat) :
    ∀ e, e < N.m → 0 ≤ kill b l e := fun e he => by
  unfold kill; split
  · exact Std.le_refl _
  · exact hb e he

/-- **Outage redistribution.** If the unit transfer across `l` does not run entirely through `l`, then
`f'_e = f_e + LODF_(e,l) f_l` satisfies both Kirchhoff laws on the network without `l`. The voltage law holds
because `f'` comes from an explicit potential. -/
theorem lodf_solves {N : Net} {b p v h : Nat → K} {l : Nat} (hl : l < N.m) (sv : Solves N b p v)
    (sh : Transfer N b (N.src l) (N.dst l) h) (ne : lineFlow N b h l ≠ 1) :
    ∃ v' : Nat → K, Solves N (kill b l) p v' ∧
      ∀ e, e ≠ l → lineFlow N (kill b l) v' e = lineFlow N b v e + lodf N b h l e * lineFlow N b v l := by
  let k := lineFlow N b v l / (1 - lineFlow N b h l)
  have nz : 1 - lineFlow N b h l ≠ 0 := by grind
  have fl := lineFlow_add N b v h k
  have s := sv.add sh k
  refine ⟨fun i => v i + k * h i, fun i hi => ?_, fun e he => ?_⟩
  · have t := s i hi
    -- the updated flow through `l` is exactly the extra transfer, so removing it restores the injections
    have fk : lineFlow N b (fun i => v i + k * h i) l = k := by rw [fl]; grind
    have : ∀ e, e < N.m → lineFlow N (kill b l) (fun i => v i + k * h i) e
        = lineFlow N b (fun i => v i + k * h i) e - (if e = l then k else 0) := fun e _ => by
      rw [lineFlow_kill]; by_cases q : e = l
      · subst q; simp only [ite_true]; rw [fk]; grind
      · simp only [q, ite_false]; grind
    rw [div_congr this, div_sub, div_single hl, t]; grind
  · rw [lineFlow_kill, ite_eq_right he, fl]; unfold lodf; grind

/-- With nonnegative susceptances every solution of the outage network has these flows. -/
theorem lodf_unique {N : Net} (ok : N.Ok) {b p v h w : Nat → K} {l : Nat} (hl : l < N.m)
    (hb : ∀ e, e < N.m → 0 ≤ b e) (sv : Solves N b p v) (sh : Transfer N b (N.src l) (N.dst l) h)
    (ne : lineFlow N b h l ≠ 1) (sw : Solves N (kill b l) p w) :
    ∀ e, e < N.m → e ≠ l → lineFlow N (kill b l) w e = lineFlow N b v e + lodf N b h l e * lineFlow N b v l := by
  obtain ⟨v', s, q⟩ := lodf_solves hl sv sh ne
  intro e he hne
  rw [dc_unique ok (kill_nonneg hb l) sw s e he, q e hne]

/-- Line `l` is a bridge: some node set touches the rest of the live network only through `l`. -/
def Bridge (N : Net) (b : Nat → K) (l : Nat) : Prop :=
  ∃ S : Nat → Bool, S (N.src l) ≠ S (N.dst l) ∧ ∀ e, e < N.m → e ≠ l → S (N.src e) ≠ S (N.dst e) → b e = 0

/-- For a unit transfer, dissipation equals the potential difference between its ends. -/
theorem transfer_loss {N : Net} (ok : N.Ok) {b h : Nat → K} {s t : Nat} (hs : s < N.n) (ht : t < N.n)
    (sh : Transfer N b s t h) : loss N b h = h s - h t := by
  rw [loss_eq ok sh, sum_congr (g := fun i => h i * delta s i - h i * delta t i) fun i _ => by grind,
    sum_sub, sum_delta h hs, sum_delta h ht]

/-- The share of a unit transfer that uses the direct line lies between 0 and 1. -/
theorem share_range {N : Net} (ok : N.Ok) {b h : Nat → K} {l : Nat} (hl : l < N.m)
    (hb : ∀ e, e < N.m → 0 ≤ b e) (sh : Transfer N b (N.src l) (N.dst l) h) :
    0 ≤ lineFlow N b h l ∧ lineFlow N b h l ≤ 1 := by
  have t := transfer_loss ok (ok l hl).1 (ok l hl).2 sh
  have a := le_sum (f := fun e => b e * (drop N h e * drop N h e))
    (fun e he => mul_nonneg (hb e he) (sq_nonneg _)) hl
  have t' : sum N.m (fun e => b e * (drop N h e * drop N h e)) = drop N h l := t
  rw [t'] at a
  have c := mul_le_mul_left (hb l hl) a
  have c' : b l * drop N h l * (b l * drop N h l) ≤ b l * drop N h l := by grind
  have q := sq_nonneg (b l * drop N h l)
  have r : 0 ≤ b l * drop N h l := by grind
  refine ⟨r, ?_⟩
  show b l * drop N h l ≤ 1
  generalize b l * drop N h l = x at *
  rcases lt_or_le 1 x with k | k
  · have := mul_pos (show 0 < x by grind) (show 0 < x - 1 by grind); grind
  · exact k

/-- **Exact bridge test.** A line is a bridge if and only if the whole unit transfer across it uses it.
This is the only case in which the outage factors do not exist. -/
theorem bridge_iff_share_one {N : Net} (ok : N.Ok) {b h : Nat → K} {l : Nat} (hl : l < N.m)
    (hb : ∀ e, e < N.m → 0 ≤ b e) (sh : Transfer N b (N.src l) (N.dst l) h) :
    Bridge N b l ↔ lineFlow N b h l = 1 := by
  constructor
  · rintro ⟨S, hS, only⟩
    have c := cut_balance ok sh S
    have i1 : inside N S (fun i => delta (N.src l) i - delta (N.dst l) i)
        = bit (S (N.src l)) - (bit (S (N.dst l)) : K) := by
      unfold inside
      rw [sum_congr (g := fun i => bit (S i) * delta (N.src l) i - bit (S i) * delta (N.dst l) i)
        fun i _ => by grind, sum_sub, sum_delta (fun i => bit (S i)) (ok l hl).1,
        sum_delta (fun i => bit (S i)) (ok l hl).2]
    rw [i1, sum_split _ hl, sum_congr (g := fun _ => 0), sum_zero] at c
    · have : bit (S (N.src l)) - (bit (S (N.dst l)) : K) ≠ 0 := by
        unfold bit; revert hS; cases S (N.src l) <;> cases S (N.dst l) <;> simp <;> grind
      grind
    · intro e he
      by_cases q : e = l
      · simp [q]
      · simp only [q, ite_false]
        by_cases s : S (N.src e) = S (N.dst e)
        · rw [s]; grind
        · have := only e he q s; unfold lineFlow; rw [this]; grind
  · intro one
    have t : loss N b h = drop N h l := transfer_loss ok (ok l hl).1 (ok l hl).2 sh
    unfold loss at t
    rw [sum_split _ hl] at t
    have o : b l * drop N h l = 1 := one
    have z : sum N.m (fun e => if e = l then 0 else b e * (drop N h e * drop N h e)) = 0 := by grind
    have each := sum_eq_zero (fun e he => by
      by_cases q : e = l
      · simp only [q, ite_true]; exact Std.le_refl _
      · simp only [q, ite_false]; exact mul_nonneg (hb e he) (sq_nonneg _)) z
    let g : K → Bool := fun x => @decide (x = h (N.src l)) (Classical.propDecidable _)
    refine ⟨fun i => g (h i), ?_, ?_⟩
    · have : h (N.dst l) ≠ h (N.src l) := by unfold drop at o; grind
      simp [g, this]
    · intro e he q s
      have w := each e he
      simp only [q, ite_false] at w
      have dz : drop N h e ≠ 0 := by
        intro d; apply s; unfold drop at d
        exact congrArg g (show h (N.src e) = h (N.dst e) by grind)
      grind

/-- **Bridge obstruction.** When the only live line across `S` is lost and `S` has a net injection, no finite
angles balance the remaining network. -/
theorem bridge_outage_infeasible {N : Net} (ok : N.Ok) {b p : Nat → K} {l : Nat} {S : Nat → Bool}
    (only : ∀ e, e < N.m → e ≠ l → S (N.src e) ≠ S (N.dst e) → b e = 0) (net : inside N S p ≠ 0) :
    ¬ ∃ v', Solves N (kill b l) p v' := by
  rintro ⟨v', s⟩
  refine island_infeasible ok (S := S) (dead := fun e => kill b l e = 0) (fun e he q => ?_) net
    ⟨_, fun e _ d => ?_, s⟩
  · unfold kill; split
    · rfl
    · exact only e he ‹_› q
  · unfold lineFlow; rw [d]; grind

/-- The obstruction is exact: a bridge outage can be balanced if and only if its island is balanced. -/
theorem bridge_outage_iff {N : Net} (ok : N.Ok) {b p v : Nat → K} {l : Nat} (hl : l < N.m) {S : Nat → Bool}
    (sep : S (N.src l) ≠ S (N.dst l))
    (only : ∀ e, e < N.m → e ≠ l → S (N.src e) ≠ S (N.dst e) → b e = 0) (sv : Solves N b p v) :
    (∃ v', Solves N (kill b l) p v') ↔ inside N S p = 0 := by
  constructor
  · intro ex
    by_cases z : inside N S p = 0
    · exact z
    · exact absurd ex (bridge_outage_infeasible ok only z)
  · intro z
    have c := cut_balance ok sv S
    rw [z, sum_split _ hl, sum_congr (g := fun _ => 0), sum_zero] at c
    · have : bit (S (N.src l)) - (bit (S (N.dst l)) : K) ≠ 0 := by
        unfold bit; revert sep; cases S (N.src l) <;> cases S (N.dst l) <;> simp <;> grind
      have f0 : lineFlow N b v l = 0 := by grind
      refine ⟨v, fun i hi => ?_⟩
      rw [← sv i hi]
      refine div_congr (fun e _ => ?_) i
      rw [lineFlow_kill]; by_cases q : e = l
      · subst q; simp [f0]
      · simp [q]
    · intro e he
      by_cases q : e = l
      · simp [q]
      · simp only [q, ite_false]
        by_cases s : S (N.src e) = S (N.dst e)
        · rw [s]; grind
        · have := only e he q s; unfold lineFlow; rw [this]; grind

/-- Every line within its limit. -/
def Safe (N : Net) (C f : Nat → K) : Prop := ∀ e, e < N.m → Within (C e) (f e)

/-- After losing `l` the network has a solution and every solution is safe. -/
def SecureAfter (N : Net) (b C p : Nat → K) (l : Nat) : Prop :=
  (∃ v', Solves N (kill b l) p v') ∧ ∀ v', Solves N (kill b l) p v' → Safe N C (lineFlow N (kill b l) v')

/-- **Single-outage security from outage factors.** -/
theorem secure_after {N : Net} (ok : N.Ok) {b C p v h : Nat → K} {l : Nat} (hl : l < N.m)
    (hb : ∀ e, e < N.m → 0 ≤ b e) (sv : Solves N b p v) (safe : Safe N C (lineFlow N b v))
    (sh : Transfer N b (N.src l) (N.dst l) h) (ne : lineFlow N b h l ≠ 1)
    (post : ∀ e, e < N.m → e ≠ l → Within (C e) (lineFlow N b v e + lodf N b h l e * lineFlow N b v l)) :
    SecureAfter N b C p l := by
  obtain ⟨v', s, _⟩ := lodf_solves hl sv sh ne
  refine ⟨⟨v', s⟩, fun w sw e he => ?_⟩
  by_cases q : e = l
  · subst q
    rw [lineFlow_kill]; simp only [ite_true]
    have := safe e he; unfold Within at *; grind
  · rw [lodf_unique ok hl hb sv sh ne sw e he q]; exact post e he q

/-! ### Adding a line -/

/-- **A new line is the inverse of an outage.** With `D` the angle difference across the new line before it is
built and `R` the effective resistance between its ends, the new line carries `beta D / (1 + beta R)` and every
old flow moves by the unit-transfer pattern times that amount. -/
theorem new_line_solves {N : Net} (ok : N.more.Ok) {b p v h : Nat → K} (hb : ∀ e, e < N.more.m → 0 ≤ b e)
    (sv : Solves N b p v) (sh : Transfer N b (N.src N.m) (N.dst N.m) h) :
    0 ≤ drop N h N.m ∧ Solves N.more b p
      (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) := by
  have ok' : N.Ok := fun e he => ok e (Nat.lt_succ_of_lt he)
  have hm : N.src N.m < N.n ∧ N.dst N.m < N.n := ok N.m (Nat.lt_succ_self _)
  have t := transfer_loss ok' hm.1 hm.2 sh
  have r : 0 ≤ drop N h N.m := by
    show 0 ≤ h (N.src N.m) - h (N.dst N.m)
    rw [← t]; exact sum_nonneg fun e he => mul_nonneg (hb e (Nat.lt_succ_of_lt he)) (sq_nonneg _)
  refine ⟨r, fun i hi => ?_⟩
  have s := (sv.add sh (-(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)))) i hi
  have br := mul_nonneg (hb N.m (Nat.lt_succ_self _)) r
  rw [div_more]
  have e1 := lineFlow_add N b v h (-(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m))) N.m
  have e2 : lineFlow N.more b (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) N.m
      = lineFlow N b (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) N.m := rfl
  have e3 : div N (lineFlow N.more b (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i)) i
      = div N (lineFlow N b (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i)) i := rfl
  rw [e2, e3, s, e1]
  unfold lineFlow
  generalize b N.m = B at *
  generalize drop N v N.m = D at *
  generalize drop N h N.m = R at *
  have : 1 + B * R ≠ 0 := by grind
  grind

/-- Flow on an old line after the new line is built. -/
theorem new_line_flow {N : Net} (b v h : Nat → K) (e : Nat) :
    lineFlow N.more b (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) e
      = lineFlow N b v e - b N.m * drop N v N.m / (1 + b N.m * drop N h N.m) * lineFlow N b h e := by
  have := lineFlow_add N b v h (-(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m))) e
  have e2 : lineFlow N.more b (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) e
      = lineFlow N b (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) e := rfl
  rw [e2, this]; grind

/-- **Losses always fall**, by exactly `beta D^2 / (1 + beta R)`. -/
theorem new_line_saves {N : Net} (ok : N.more.Ok) {b p v h w : Nat → K} (hb : ∀ e, e < N.more.m → 0 ≤ b e)
    (sv : Solves N b p v) (sh : Transfer N b (N.src N.m) (N.dst N.m) h) (sw : Solves N.more b p w) :
    loss N.more b w = loss N b v
      - b N.m * (drop N v N.m * drop N v N.m) / (1 + b N.m * drop N h N.m) := by
  have ok' : N.Ok := fun e he => ok e (Nat.lt_succ_of_lt he)
  have hm : N.src N.m < N.n ∧ N.dst N.m < N.n := ok N.m (Nat.lt_succ_self _)
  obtain ⟨r, s⟩ := new_line_solves ok hb sv sh
  have same : loss N.more b w = loss N.more b
      (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) := by
    -- equal line flows and equal injections give equal losses
    have u := dc_unique ok hb sw s
    rw [loss_eq ok sw, by_parts_carries ok s w, loss_eq ok s, by_parts_carries ok sw]
    refine sum_congr fun e he => ?_
    have := u e he
    unfold lineFlow at *; grind
  rw [same, loss_eq ok s, loss_eq ok' sv]
  have cross : sum N.n (fun i => h i * p i) = drop N v N.m := by
    rw [by_parts_carries ok' sv h,
      sum_congr (g := fun e => drop N v e * lineFlow N b h e) fun e _ => by unfold lineFlow; grind,
      ← by_parts_carries ok' sh v,
      sum_congr (g := fun i => v i * delta (N.src N.m) i - v i * delta (N.dst N.m) i) fun i _ => by grind,
      sum_sub, sum_delta v hm.1, sum_delta v hm.2]
    rfl
  show sum N.n _ = _
  rw [sum_congr (g := fun i => v i * p i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * (h i * p i))
    fun i _ => by grind, sum_add, sum_mul, cross]
  grind

/-- **Loads need not fall.** A live new line raises the flow on line `e` exactly when the transfer it creates
opposes the unit-transfer pattern there. Rayleigh's law controls the sum of losses and says nothing about the
sign of this product, which is why a thermal limit can fail while losses improve. -/
theorem new_line_raises_iff {N : Net} (ok : N.more.Ok) {b p v h : Nat → K} (hb : ∀ e, e < N.more.m → 0 ≤ b e)
    (bm : 0 < b N.m) (sv : Solves N b p v) (sh : Transfer N b (N.src N.m) (N.dst N.m) h) (e : Nat) :
    lineFlow N b v e < lineFlow N.more b
        (fun i => v i + -(b N.m * drop N v N.m / (1 + b N.m * drop N h N.m)) * h i) e
      ↔ drop N v N.m * lineFlow N b h e < 0 := by
  have r := (new_line_solves ok hb sv sh).1
  have br := mul_nonneg (hb N.m (Nat.lt_succ_self _)) r
  rw [new_line_flow]
  have g : 0 < b N.m / (1 + b N.m * drop N h N.m) := div_pos bm (by grind)
  have : b N.m * drop N v N.m / (1 + b N.m * drop N h N.m) * lineFlow N b h e
      = b N.m / (1 + b N.m * drop N h N.m) * (drop N v N.m * lineFlow N b h e) := by grind
  rw [this]
  generalize b N.m / (1 + b N.m * drop N h N.m) = G at *
  generalize drop N v N.m * lineFlow N b h e = x at *
  constructor
  · intro q
    rcases lt_or_le x 0 with k | k
    · exact k
    · have := mul_nonneg (Std.le_of_lt g) k; grind
  · intro q; have := mul_pos g (show 0 < -x by grind); grind

/-! ### Cascades -/

/-- Susceptances when only the lines in `on` are in service. -/
def mask (on : Nat → Bool) (b : Nat → K) : Nat → K := fun e => if on e then b e else 0

theorem mask_nonneg {N : Net} {b : Nat → K} (hb : ∀ e, e < N.m → 0 ≤ b e) (on : Nat → Bool) :
    ∀ e, e < N.m → 0 ≤ mask on b e := fun e he => by
  unfold mask; split
  · exact hb e he
  · exact Std.le_refl _

/-- One round of a cascade: the network settles, at least one line in service is over its limit, and exactly
the overloaded lines trip. -/
def Trip (N : Net) (b C p : Nat → K) (on on' : Nat → Bool) : Prop :=
  ∃ v, Solves N (mask on b) p v
    ∧ (∃ e, e < N.m ∧ on e = true ∧ ¬ Within (C e) (lineFlow N (mask on b) v e))
    ∧ ∀ e, e < N.m → (on' e = true ↔ on e = true ∧ Within (C e) (lineFlow N (mask on b) v e))

/-- `Chain k on on'`: exactly `k` rounds lead from `on` to `on'`. -/
inductive Chain (N : Net) (b C p : Nat → K) : Nat → (Nat → Bool) → (Nat → Bool) → Prop
  | done (on : Nat → Bool) : Chain N b C p 0 on on
  | round {k : Nat} {on mid on' : Nat → Bool} : Trip N b C p on mid → Chain N b C p k mid on' →
      Chain N b C p (k + 1) on on'

theorem mask_congr {N : Net} {b : Nat → K} {on on' : Nat → Bool} (h : ∀ e, e < N.m → on e = on' e)
    {p v : Nat → K} (s : Solves N (mask on b) p v) : Solves N (mask on' b) p v := by
  intro i hi; rw [← s i hi]
  exact div_congr (fun e he => by unfold lineFlow mask; rw [h e he]) i

/-- A round has only one possible outcome. -/
theorem trip_deterministic {N : Net} (ok : N.Ok) {b C p : Nat → K} (hb : ∀ e, e < N.m → 0 ≤ b e)
    {on on₂ a a₂ : Nat → Bool} (same : ∀ e, e < N.m → on e = on₂ e) (h : Trip N b C p on a)
    (k : Trip N b C p on₂ a₂) : ∀ e, e < N.m → a e = a₂ e := by
  obtain ⟨v, s, _, q⟩ := h
  obtain ⟨w, t, _, r⟩ := k
  intro e he
  have t' := mask_congr (fun e he => (same e he).symm) t
  have u := dc_unique ok (mask_nonneg hb on) s t' e he
  have m : lineFlow N (mask on₂ b) w e = lineFlow N (mask on b) w e := by
    unfold lineFlow mask; rw [same e he]
  have q' := q e he
  have r' := r e he
  rw [m, ← u, ← same e he] at r'
  exact Bool.eq_iff_iff.2 (q'.trans r'.symm)

/-- **A cascade is deterministic**: the set of lines left after `k` rounds does not depend on the angles used
to describe it. -/
theorem cascade_deterministic {N : Net} (ok : N.Ok) {b C p : Nat → K} (hb : ∀ e, e < N.m → 0 ≤ b e) :
    ∀ {k : Nat} {on on₂ a a₂ : Nat → Bool}, (∀ e, e < N.m → on e = on₂ e) → Chain N b C p k on a →
      Chain N b C p k on₂ a₂ → ∀ e, e < N.m → a e = a₂ e
  | 0, _, _, _, _, same, .done _, .done _ => same
  | _ + 1, _, _, _, _, same, .round t c, .round t' c' =>
    cascade_deterministic ok hb (trip_deterministic ok hb same t t') c c'

/-- A state from which no balanced operation is possible. -/
def Blackout (N : Net) (b p : Nat → K) (on : Nat → Bool) : Prop := ¬ ∃ v, Solves N (mask on b) p v

theorem blackout_of_cut {N : Net} (ok : N.Ok) {b p : Nat → K} {on S : Nat → Bool}
    (sever : ∀ e, e < N.m → S (N.src e) ≠ S (N.dst e) → on e = false) (net : inside N S p ≠ 0) :
    Blackout N b p on := by
  rintro ⟨v, s⟩
  refine island_infeasible ok (S := S) (dead := fun e => on e = false) sever net ⟨_, fun e _ d => ?_, s⟩
  unfold lineFlow mask; rw [d]; simp; grind
end
end GridResilience
