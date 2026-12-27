import GridResilience.Grid
import GridResilience.Routing
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false
namespace GridResilience
/-! ## 4. Phase locking: the cut obstruction, its exact reach, and stiffness

The angle of node `i` is stored as the point `(x i, y i)` on the unit circle. Over the real numbers every
angle is such a point and every such point is an angle, so statements about all points are statements about all
angles. The sine and cosine of an angle difference are polynomials in these coordinates. -/
section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- Sine of the angle difference along line `e`. -/
def sn (N : Net) (x y : Nat → K) (e : Nat) : K := y (N.src e) * x (N.dst e) - x (N.src e) * y (N.dst e)
/-- Cosine of the angle difference along line `e`. -/
def cs (N : Net) (x y : Nat → K) (e : Nat) : K := x (N.src e) * x (N.dst e) + y (N.src e) * y (N.dst e)

/-- A phase-locked state: unit phases whose sine flows meet the injections `P`. -/
structure Locked (N : Net) (k P x y : Nat → K) : Prop where
  unit : ∀ i, i < N.n → x i * x i + y i * y i = 1
  power : Carries N P fun e => k e * sn N x y e

theorem sn_sq_add_cs_sq {N : Net} (ok : N.Ok) {x y : Nat → K} (u : ∀ i, i < N.n → x i * x i + y i * y i = 1)
    {e : Nat} (he : e < N.m) : sn N x y e * sn N x y e + cs N x y e * cs N x y e = 1 := by
  have a := u _ (ok e he).1
  have b := u _ (ok e he).2
  have : sn N x y e * sn N x y e + cs N x y e * cs N x y e
      = (x (N.src e) * x (N.src e) + y (N.src e) * y (N.src e))
        * (x (N.dst e) * x (N.dst e) + y (N.dst e) * y (N.dst e)) := by unfold sn cs; grind
  rw [this, a, b]; grind

theorem sn_within {N : Net} (ok : N.Ok) {x y : Nat → K} (u : ∀ i, i < N.n → x i * x i + y i * y i = 1)
    {e : Nat} (he : e < N.m) : Within 1 (sn N x y e) := by
  have := sn_sq_add_cs_sq ok u he
  have := sq_nonneg (cs N x y e)
  exact (within_iff_sq (by grind)).2 (by grind)

/-- **Synchronization cut bound.** A phase-locked state exists only if every node set exports at most the
coupling that leaves it. -/
theorem sync_cut {N : Net} (ok : N.Ok) {k P x y : Nat → K} (hk : ∀ e, e < N.m → 0 ≤ k e)
    (L : Locked N k P x y) (S : Nat → Bool) : Within (across N S k) (inside N S P) :=
  cut_bound ok L.power (fun e he => within_mul (hk e he) (sn_within ok L.unit he)) S

/-- One overloaded cut rules out every phase-locked state. -/
theorem no_lock_of_cut {N : Net} (ok : N.Ok) {k P : Nat → K} (hk : ∀ e, e < N.m → 0 ≤ k e) {S : Nat → Bool}
    (bad : ¬ Within (across N S k) (inside N S P)) : ¬ ∃ x y, Locked N k P x y :=
  fun ⟨_, _, L⟩ => bad (sync_cut ok hk L S)

/-- The same obstruction for any coupling function bounded by one, with angles `th` in any ordered field. Over
the reals `g` may be the sine function itself. -/
theorem no_lock_of_cut_any {N : Net} (ok : N.Ok) {k P : Nat → K} (hk : ∀ e, e < N.m → 0 ≤ k e) {S : Nat → Bool}
    (bad : ¬ Within (across N S k) (inside N S P)) {g : K → K} (hg : ∀ z, Within 1 (g z)) :
    ¬ ∃ th : Nat → K, Carries N P fun e => k e * g (th (N.src e) - th (N.dst e)) :=
  fun ⟨_, c⟩ => bad (cut_bound ok c (fun e he => within_mul (hk e he) (hg _)) S)

/-! ### How far the cut bound reaches: exact on trees, strictly weaker on meshes -/

/-- Square roots exist. True for the reals, false for the rationals. -/
def Roots (K : Type) [Field K] [LE K] : Prop := ∀ a : K, 0 ≤ a → ∃ r : K, 0 ≤ r ∧ r * r = a

/-- A tree listed from its root: line `e` hangs node `e + 1` below an earlier node. -/
def Tree (N : Net) : Prop := N.n = N.m + 1 ∧ ∀ e, e < N.m → N.src e ≤ e ∧ N.dst e = e + 1

/-- **On a tree the obstruction is complete.** A locked state exists if and only if some flow within the
couplings meets the injections, and then it can be chosen with no line past a quarter turn. -/
theorem tree_lock_iff (R : Roots K) {N : Net} (T : Tree N) {k P : Nat → K} (hk : ∀ e, e < N.m → 0 < k e) :
    (∃ f, Carries N P f ∧ ∀ e, e < N.m → Within (k e) (f e))
      ↔ ∃ x y, Locked N k P x y ∧ ∀ e, e < N.m → 0 ≤ cs N x y e := by
  have ok : N.Ok := fun e he => by have := T.2 e he; have := T.1; omega
  constructor
  · rintro ⟨f, cf, wf⟩
    -- place the nodes one after another, each at the angle its own line needs
    have build : ∀ j, j ≤ N.m → ∃ x y : Nat → K, (∀ i, i ≤ j → x i * x i + y i * y i = 1)
        ∧ ∀ e, e < j → k e * sn N x y e = f e ∧ 0 ≤ cs N x y e := by
      intro j
      induction j with
      | zero => exact fun _ => ⟨fun _ => 1, fun _ => 0, fun _ _ => by grind, fun e h => absurd h (by omega)⟩
      | succ j ih =>
        intro hj
        obtain ⟨x, y, u, q⟩ := ih (by omega)
        have t := T.2 j (by omega)
        have kj := hk j (by omega)
        have w := wf j (by omega)
        let s := f j / k j
        have ks : k j * s = f j := mul_div_self kj
        have ws : Within 1 s := by
          constructor
          · exact (le_div_iff kj).2 (by have := w.1; grind)
          · exact (div_le_iff kj).2 (by have := w.2; grind)
        have s1 := (within_iff_sq (by grind)).1 ws
        obtain ⟨c, c0, c1⟩ := R (1 - s * s) (by grind)
        let xp := x (N.src j); let yp := y (N.src j)
        have up : xp * xp + yp * yp = 1 := u _ t.1
        refine ⟨fun i => if i = j + 1 then c * xp + s * yp else x i,
          fun i => if i = j + 1 then c * yp - s * xp else y i, fun i hi => ?_, fun e he => ?_⟩
        · by_cases z : i = j + 1
          · simp only [z, ite_true]; grind
          · simp only [z, ite_false]; exact u i (by omega)
        · have te := T.2 e (by omega)
          have ne : N.src e ≠ j + 1 := by omega
          by_cases z : e = j
          · subst z
            simp only [sn, cs, t.2, ne, ite_true, ite_false]
            constructor
            · rw [← ks]
              have : y (N.src e) * (c * xp + s * yp) - x (N.src e) * (c * yp - s * xp) = s := by
                show yp * (c * xp + s * yp) - xp * (c * yp - s * xp) = s
                grind
              rw [this]
            · have : x (N.src e) * (c * xp + s * yp) + y (N.src e) * (c * yp - s * xp) = c := by
                show xp * (c * xp + s * yp) + yp * (c * yp - s * xp) = c
                grind
              rw [this]; exact c0
          · have nd : N.dst e ≠ j + 1 := by omega
            have := q e (by omega)
            simp only [sn, cs, ne, nd, ite_false] at this ⊢
            exact this
    obtain ⟨x, y, u, q⟩ := build N.m (Nat.le_refl _)
    refine ⟨x, y, ⟨fun i hi => u i (by have := T.1; omega), fun i hi => ?_⟩, fun e he => (q e he).2⟩
    rw [← cf i hi]; exact div_congr (fun e he => (q e he).1) i
  · rintro ⟨x, y, L, _⟩
    exact ⟨_, L.power, fun e he => within_mul (Std.le_of_lt (hk e he)) (sn_within ok L.unit he)⟩

/-- Lines `0→1`, `0→2`, `2→1`. -/
def triangle : Net := ⟨3, 3, fun e => [0, 0, 2].getD e 0, fun e => [1, 2, 1].getD e 0⟩
theorem triangle_ok : triangle.Ok := by
  intro e he
  match e, he with
  | 0, _ | 1, _ | 2, _ => simp [triangle]
  | e + 3, h => exact absurd h (by simp [triangle])

/-- **On a mesh the cut test is not enough.** Unit couplings on a triangle, `9/5` sent from node 0 to node 1.
Every cut keeps at least ten percent of its capacity in reserve, and still no phase-locked state exists. -/
theorem mesh_gap : (∀ S, Within (9 / 10 * across triangle S (fun _ => (1 : K)))
      (inside triangle S (entries [9 / 5, -9 / 5, 0])))
    ∧ ¬ ∃ x y : Nat → K, Locked triangle (fun _ => 1) (entries [9 / 5, -9 / 5, 0]) x y := by
  constructor
  · intro S
    simp only [across, inside, triangle, sum, entries, bit, Within]
    cases h0 : S 0 <;> cases h1 : S 1 <;> cases h2 : S 2 <;> simp [h0, h1, h2] <;> grind
  · rintro ⟨x, y, u, c⟩
    have u0 := u 0 (by decide)
    have u1 := u 1 (by decide)
    have u2 := u 2 (by decide)
    have c0 := c 0 (by decide)
    have c2 := c 2 (by decide)
    simp [div, triangle, sum, delta, entries, sn] at u0 u1 u2 c0 c2
    -- `a`, `b`: sines on the two-line path; `c`, `d`: their cosines
    have ha : ∃ a, a = y 0 * x 2 - x 0 * y 2 := ⟨_, rfl⟩
    have hb : ∃ b, b = y 2 * x 1 - x 2 * y 1 := ⟨_, rfl⟩
    have hc : ∃ c, c = x 0 * x 2 + y 0 * y 2 := ⟨_, rfl⟩
    have hd : ∃ d, d = x 2 * x 1 + y 2 * y 1 := ⟨_, rfl⟩
    obtain ⟨a, ha⟩ := ha; obtain ⟨b, hb⟩ := hb; obtain ⟨p, hp⟩ := hc; obtain ⟨q, hq⟩ := hd
    have add : y 0 * x 1 - x 0 * y 1 = a * q + p * b := by
      have : a * q + p * b = (x 2 * x 2 + y 2 * y 2) * (y 0 * x 1 - x 0 * y 1) := by
        rw [ha, hb, hp, hq]; grind
      rw [this, u2]; grind
    have r1 : a * a + p * p = 1 := by
      have : a * a + p * p = (x 0 * x 0 + y 0 * y 0) * (x 2 * x 2 + y 2 * y 2) := by rw [ha, hp]; grind
      rw [this, u0, u2]; grind
    have r2 : b * b + q * q = 1 := by
      have : b * b + q * q = (x 2 * x 2 + y 2 * y 2) * (x 1 * x 1 + y 1 * y 1) := by rw [hb, hq]; grind
      rw [this, u1, u2]; grind
    have ab : a = b := by rw [ha, hb]; grind
    have e : a * q + p * b + a = 9 / 5 := by rw [← add, ha]; grind
    subst ab
    have split : (q - p) * (q + p) = 0 := by grind
    have cases : q = p ∨ q = -p := by
      by_cases z : q - p = 0
      · exact .inl (by grind)
      · exact .inr (by grind)
    rcases cases with z | z
    · subst z
      -- `(1 - q^2)(1 + 2q)^2` stays below `(9/5)^2`
      have s1 := sq_nonneg (2 * (q * q) + q - 6 / 5)
      have s2 := sq_nonneg (q - 1)
      have e' : a * (1 + 2 * q) = 9 / 5 := by grind
      have e2 : (1 - q * q) * ((1 + 2 * q) * (1 + 2 * q)) = 81 / 25 := by
        have : (1 - q * q) * ((1 + 2 * q) * (1 + 2 * q)) = (a * (1 + 2 * q)) * (a * (1 + 2 * q)) := by grind
        rw [this, e']; grind
      have z2 : (q - 1) * (q - 1) = 0 := by grind
      have q1 : q = 1 := by grind
      subst q1; grind
    · subst z
      have := sq_nonneg p
      have : a = 9 / 5 := by grind
      subst this; grind

/-! ### Stiffness -/

/-- Quadratic form of the linearized network: `sum c_e (x_u - x_w)^2`, where `c_e` is coupling times cosine. -/
abbrev stiff (N : Net) (c x : Nat → K) : K := loss N c x

/-- The form belongs to the linearized flow: `x · J x`, where `J x` is the divergence of `c_e (x_u - x_w)`. -/
theorem stiff_eq_jacobian {N : Net} (ok : N.Ok) (c x : Nat → K) :
    stiff N c x = sum N.n fun i => x i * div N (fun e => c e * drop N x e) i := by
  rw [by_parts ok]; exact sum_congr fun e _ => by grind

theorem stiff_nonneg {N : Net} {c : Nat → K} (hc : ∀ e, e < N.m → 0 ≤ c e) (x : Nat → K) : 0 ≤ stiff N c x :=
  sum_nonneg fun e he => mul_nonneg (hc e he) (sq_nonneg _)

/-- `g i` carries one unit from node `i` to the common destination profile `q`. -/
def Routed (N : Net) (q : Nat → K) (g : Nat → Nat → K) : Prop :=
  ∀ i, i < N.n → Carries N (fun j => delta i j - q j) (g i)

/-- Cost of all routes, in the Thomson energy with resistance `1 / c`. -/
def routeCost (N : Net) (c : Nat → K) (g : Nat → Nat → K) : K :=
  sum N.n fun i => energy N (fun e => (c e)⁻¹) (g i)

/-- **Poincare inequality from routes.** The routes may follow a spanning tree or be the electrical flows. -/
theorem poincare {N : Net} (ok : N.Ok) {c q : Nat → K} {g : Nat → Nat → K} (hc : ∀ e, e < N.m → 0 < c e)
    (R : Routed N q g) {x : Nat → K} (hx : sum N.n x = 0) :
    sum N.n (fun i => x i * x i) ≤ routeCost N c g * stiff N c x := by
  let mu := sum N.n fun j => x j * q j
  have read : ∀ i, i < N.n → x i - mu = sum N.m fun e => drop N x e * g i e := fun i hi => by
    rw [← by_parts_carries ok (R i hi) x,
      sum_congr (g := fun j => x j * delta i j - x j * q j) fun j _ => by grind, sum_sub, sum_delta x hi]
  have each : ∀ i, i < N.n → (x i - mu) * (x i - mu)
      ≤ stiff N c x * energy N (fun e => (c e)⁻¹) (g i) := fun i hi => by
    rw [read i hi]; exact cauchy hc
  have tot := sum_le each
  rw [sum_mul] at tot
  have ex : sum N.n (fun i => (x i - mu) * (x i - mu))
      = sum N.n (fun i => x i * x i) + nat N.n * (mu * mu) := by
    rw [sum_congr (g := fun i => x i * x i + (-(2 * mu) * x i + mu * mu)) fun i _ => by grind,
      sum_add, sum_add, sum_mul, hx, sum_const]
    grind
  have := mul_nonneg (nat_nonneg (K := K) N.n) (sq_nonneg mu)
  have : stiff N c x * routeCost N c g = routeCost N c g * stiff N c x := by grind
  unfold routeCost at *; grind

/-- **Locking margin.** Any `lam ≥ 0` with `lam * routeCost ≤ 1` is a certified stiffness on balanced
directions. -/
theorem locking_margin {N : Net} (ok : N.Ok) {c q : Nat → K} {g : Nat → Nat → K} (hc : ∀ e, e < N.m → 0 < c e)
    (R : Routed N q g) {lam : K} (hl : 0 ≤ lam) (h : lam * routeCost N c g ≤ 1) {x : Nat → K}
    (hx : sum N.n x = 0) : lam * sum N.n (fun i => x i * x i) ≤ stiff N c x := by
  have a := mul_le_mul_left hl (poincare ok hc R hx)
  have b := mul_nonneg (stiff_nonneg (N := N) (fun e he => Std.le_of_lt (hc e he)) x)
    (show 0 ≤ 1 - lam * routeCost N c g by grind)
  grind

/-- A spanning tree given by parents: node `i > 0` hangs on the earlier node `par i` by line `ln i`. -/
def Spans (N : Net) (par ln : Nat → Nat) : Prop := ∀ i, 0 < i → i < N.n → par i < i ∧ ln i < N.m
  ∧ ((N.src (ln i) = i ∧ N.dst (ln i) = par i) ∨ (N.dst (ln i) = i ∧ N.src (ln i) = par i))

/-- **A spanning tree supplies routes**: every node sends its unit down the tree to node 0. -/
theorem spanning_tree_routes {N : Net} {par ln : Nat → Nat} (T : Spans N par ln) :
    ∃ g : Nat → Nat → K, Routed N (fun j => delta 0 j) g := by
  have each : ∀ i, i < N.n → ∃ f : Nat → K, Carries N (fun j => delta i j - delta 0 j) f := by
    intro i
    induction i using Nat.strongRecOn with
    | _ i ih =>
      intro hi
      by_cases z : i = 0
      · subst z
        exact ⟨fun _ => 0, fun j _ => by
          unfold div; rw [sum_congr (g := fun _ => 0) fun e _ => by grind, sum_zero]; grind⟩
      · obtain ⟨p, l, o⟩ := T i (by omega) hi
        obtain ⟨f, cf⟩ := ih (par i) p (by omega)
        rcases o with o | o
        · refine ⟨fun e => f e + (if e = ln i then 1 else 0), fun j hj => ?_⟩
          rw [div_add, cf j hj, div_single l, o.1, o.2]; grind
        · refine ⟨fun e => f e + (if e = ln i then -1 else 0), fun j hj => ?_⟩
          rw [div_add, cf j hj, div_single l, o.1, o.2]; grind
  exact ⟨fun i => if h : i < N.n then Classical.choose (each i h) else fun _ => 0, fun i hi => by
    simp only [hi, dite_true]; exact Classical.choose_spec (each i hi)⟩

/-- Nodes joined by a chain of lines, in either direction. -/
inductive Reach (N : Net) (i : Nat) : Nat → Prop
  | here : Reach N i i
  | along (e : Nat) : e < N.m → Reach N i (N.src e) → Reach N i (N.dst e)
  | against (e : Nat) : e < N.m → Reach N i (N.dst e) → Reach N i (N.src e)

def Connected (N : Net) : Prop := ∀ i, i < N.n → ∀ j, j < N.n → Reach N i j

theorem reach_eq {N : Net} {x : Nat → K} (h : ∀ e, e < N.m → drop N x e = 0) {i j : Nat} (r : Reach N i j) :
    x j = x i := by
  induction r with
  | here => rfl
  | along e he _ ih => have := h e he; unfold drop at this; grind
  | against e he _ ih => have := h e he; unfold drop at this; grind

theorem stiff_pos {N : Net} {c : Nat → K} (hc : ∀ e, e < N.m → 0 < c e) (conn : Connected N) {x : Nat → K}
    {i j : Nat} (hi : i < N.n) (hj : j < N.n) (ne : x i ≠ x j) : 0 < stiff N c x := by
  have nn := stiff_nonneg (N := N) (fun e he => Std.le_of_lt (hc e he)) x
  by_cases z : stiff N c x = 0
  · exfalso
    have each := sum_eq_zero (fun e he => mul_nonneg (Std.le_of_lt (hc e he)) (sq_nonneg (drop N x e))) z
    refine ne (reach_eq (fun e he => ?_) (conn j hj i hi))
    have := each e he
    have := hc e he
    have : drop N x e * drop N x e = 0 := by grind
    grind
  · grind

/-- Indicator of `S`, shifted to have sum zero. -/
def balanced (N : Net) (S : Nat → Bool) : Nat → K := fun i => bit (S i) - sum N.n (fun j => bit (S j)) / nat N.n

theorem balanced_sum {N : Net} (hn : 0 < N.n) (S : Nat → Bool) : sum N.n (balanced (K := K) N S) = 0 := by
  unfold balanced
  rw [sum_sub, sum_const, mul_div_self (nat_pos hn)]; grind

/-- **Cut stiffness.** Shifting `S` as a block meets exactly the total weight of its boundary. -/
theorem cut_stiffness (N : Net) (S : Nat → Bool) (c : Nat → K) : stiff N c (balanced N S) = across N S c := by
  refine sum_congr fun e _ => ?_
  have : drop N (balanced (K := K) N S) e = bit (S (N.src e)) - bit (S (N.dst e)) := by
    unfold drop balanced; grind
  rw [this]; unfold bit
  cases S (N.src e) <;> cases S (N.dst e) <;> simp <;> grind

/-- **Stiffness is positive on balanced directions if and only if the network is connected.** -/
theorem stiff_pos_iff_connected {N : Net} {c : Nat → K} (hc : ∀ e, e < N.m → 0 < c e) :
    (∀ x : Nat → K, sum N.n x = 0 → (∃ i, i < N.n ∧ x i ≠ 0) → 0 < stiff N c x) ↔ Connected N := by
  constructor
  · intro h i hi j hj
    refine Classical.byContradiction fun nr => ?_
    let S : Nat → Bool := fun k => @decide (Reach N i k) (Classical.propDecidable _)
    have hn : 0 < N.n := by omega
    have si : S i = true := by simp [S, Reach.here]
    have sj : S j = false := by simp [S, nr]
    have flat : across N S c = 0 := by
      unfold across; rw [sum_congr (g := fun _ => 0), sum_zero]
      intro e he
      have : S (N.src e) = S (N.dst e) := by
        simp only [S, decide_eq_decide]
        exact ⟨Reach.along e he, Reach.against e he⟩
      simp [this]
    have := h (balanced N S) (balanced_sum hn S) (by
      by_cases z : balanced (K := K) N S i = 0
      · refine ⟨j, hj, fun w => ?_⟩
        unfold balanced bit at z w; rw [si] at z; rw [sj] at w; simp at z w; grind
      · exact ⟨i, hi, z⟩)
    rw [cut_stiffness, flat] at this
    grind
  · rintro conn x hx ⟨i, hi, ne⟩
    refine Classical.byContradiction fun np => ?_
    -- otherwise `x` is constant, and a constant with sum zero vanishes
    have const : ∀ j, j < N.n → x j = x i := fun j hj => Classical.byContradiction fun q =>
      np (stiff_pos hc conn hj hi q)
    rw [sum_congr const, sum_const] at hx
    have := nat_pos (K := K) (show 0 < N.n by omega)
    grind

/-! ### Angle collapse -/

/-- **Saddle from a cut.** If the cosine-weighted couplings across some cut sum to less than zero, a balanced
direction has negative curvature. -/
theorem negative_cut_saddle {N : Net} (hn : 0 < N.n) {S : Nat → Bool} {c : Nat → K} (neg : across N S c < 0) :
    sum N.n (balanced (K := K) N S) = 0 ∧ stiff N c (balanced N S) < 0 :=
  ⟨balanced_sum hn S, by rw [cut_stiffness]; exact neg⟩

/-- In particular this happens when every line of a nonempty cut is past a quarter turn. -/
theorem past_quarter_turn {N : Net} (hn : 0 < N.n) {S : Nat → Bool} {k x y : Nat → K}
    (hk : ∀ e, e < N.m → 0 < k e) (past : ∀ e, e < N.m → S (N.src e) ≠ S (N.dst e) → cs N x y e < 0)
    {l : Nat} (hl : l < N.m) (cross : S (N.src l) ≠ S (N.dst l)) :
    ∃ z : Nat → K, sum N.n z = 0 ∧ stiff N (fun e => k e * cs N x y e) z < 0 := by
  refine ⟨_, negative_cut_saddle hn (S := S) ?_⟩
  have h : ∀ e, e < N.m → 0 ≤ (if S (N.src e) = S (N.dst e) then 0 else -(k e * cs N x y e)) := fun e he => by
    split
    · exact Std.le_refl _
    · have := mul_pos (hk e he) (show 0 < -cs N x y e by have := past e he ‹_›; grind); grind
  have p := sum_pos h hl (by
    simp only [cross, ite_false]
    have := mul_pos (hk l hl) (show 0 < -cs N x y l by have := past l hl cross; grind); grind)
  have : across N S (fun e => k e * cs N x y e)
      = -1 * sum N.m (fun e => if S (N.src e) = S (N.dst e) then 0 else -(k e * cs N x y e)) := by
    unfold across; rw [← sum_mul]; exact sum_congr fun e _ => by split <;> grind
  rw [this]; grind

/-- **Exact threshold for one line.** Let line `N.m` with weight `k` of either sign join a connected network
with positive weights, and let `R` be the effective resistance between its ends in that network. All
nonconstant directions keep positive stiffness if and only if `0 < 1 + k R`. So one line past a quarter turn is
tolerated until its negative weight reaches `1 / R`. The same factor `1 + k R` governs line additions. -/
theorem negative_line_iff {N : Net} (ok : N.more.Ok) {c h : Nat → K} (hc : ∀ e, e < N.m → 0 < c e)
    (conn : Connected N) (ne : N.src N.m ≠ N.dst N.m) (sh : Transfer N c (N.src N.m) (N.dst N.m) h) (k : K) :
    (∀ x : Nat → K, (∃ i j, i < N.n ∧ j < N.n ∧ x i ≠ x j) →
        0 < stiff N c x + k * (drop N x N.m * drop N x N.m)) ↔ 0 < 1 + k * drop N h N.m := by
  have ok' : N.Ok := fun e he => ok e (Nat.lt_succ_of_lt he)
  have hm : N.src N.m < N.n ∧ N.dst N.m < N.n := ok N.m (Nat.lt_succ_self _)
  have t : stiff N c h = drop N h N.m := transfer_loss ok' hm.1 hm.2 sh
  have hne : h (N.src N.m) ≠ h (N.dst N.m) := by
    intro q
    have z : loss N c h = 0 := by
      have : drop N h N.m = 0 := by unfold drop; grind
      rw [← this]; exact t
    have each := sum_eq_zero (fun e he => mul_nonneg (Std.le_of_lt (hc e he)) (sq_nonneg (drop N h e))) z
    have d := sh _ hm.1
    unfold div at d
    rw [sum_congr (g := fun _ => 0), sum_zero] at d
    · simp only [delta_self, delta_ne (Ne.symm ne)] at d; grind
    · intro e he
      have := each e he; have := hc e he
      have : drop N h e * drop N h e = 0 := by grind
      have : drop N h e = 0 := by grind
      unfold lineFlow; rw [this]; grind
  have rp : 0 < drop N h N.m := by rw [← t]; exact stiff_pos hc conn hm.1 hm.2 hne
  constructor
  · intro H
    have := H h ⟨_, _, hm.1, hm.2, hne⟩
    rw [t] at this
    exact pos_of_mul_pos rp (by grind)
  · rintro H x ⟨i, j, hi, hj, nx⟩
    have Q := stiff_pos hc conn hi hj nx
    rcases Std.le_total (a := 0) (b := k) with s | s
    · have := mul_nonneg s (sq_nonneg (drop N x N.m)); grind
    · -- the angle across the line is read off by the unit transfer, then Cauchy
      have rd : drop N x N.m = sum N.m fun e => drop N h e * (c e * drop N x e) := by
        have := by_parts_carries ok' sh x
        rw [sum_congr (g := fun i => x i * delta (N.src N.m) i - x i * delta (N.dst N.m) i) fun i _ => by grind,
          sum_sub, sum_delta x hm.1, sum_delta x hm.2] at this
        rw [show drop N x N.m = x (N.src N.m) - x (N.dst N.m) from rfl, this]
        exact sum_congr fun e _ => by unfold lineFlow; grind
      have cz := cauchy (f := drop N h) (g := fun e => c e * drop N x e) hc
      have fx : sum N.m (fun e => (c e)⁻¹ * (c e * drop N x e * (c e * drop N x e)))
          = sum N.m (fun e => c e * (drop N x e * drop N x e)) := sum_congr fun e he => by
        have := hc e he; have : c e ≠ 0 := by grind
        grind
      rw [← rd, fx] at cz
      have t' : sum N.m (fun e => c e * (drop N h e * drop N h e)) = drop N h N.m := t
      rw [t'] at cz
      have a := mul_le_mul_left (show 0 ≤ -k by grind) cz
      have b := mul_pos H Q
      show 0 < sum N.m (fun e => c e * (drop N x e * drop N x e)) + _
      have b' : 0 < (1 + k * drop N h N.m) * sum N.m (fun e => c e * (drop N x e * drop N x e)) := b
      grind

/-! ### Two buses: one injection, two locked states -/

def pair : Net := ⟨2, 1, fun _ => 0, fun _ => 1⟩
theorem pair_ok : pair.Ok := fun e he => by simp [pair]

/-- **Sharpness of the cut bound.** At `P = k` two buses still lock, at exactly a quarter turn and with zero
stiffness. Any larger transfer is impossible. -/
theorem pair_sharp {k : K} (hk : 0 < k) :
    (Locked pair (fun _ => k) (entries [k, -k]) (entries [0, 1]) (entries [1, 0])
      ∧ cs pair (entries [(0 : K), 1]) (entries [1, 0]) 0 = 0)
    ∧ ∀ p, k < p → ¬ ∃ x y, Locked pair (fun _ => k) (entries [p, -p]) x y := by
  refine ⟨⟨⟨fun i hi => ?_, fun i hi => ?_⟩, ?_⟩, fun p hp => ?_⟩
  · match i, hi with
    | 0, _ | 1, _ => simp [entries]; grind
    | i + 2, h => exact absurd h (by simp [pair])
  · match i, hi with
    | 0, _ | 1, _ => simp [div, pair, sum, delta, entries, sn]; grind
    | i + 2, h => exact absurd h (by simp [pair])
  · simp [cs, pair, entries]; grind
  · refine no_lock_of_cut pair_ok (fun _ _ => Std.le_of_lt hk) (S := fun i => i == 0) fun w => ?_
    have := w.2
    simp [inside, across, pair, sum, bit, entries] at this
    grind

/-- **Stiffness flip.** The same injection `3k/5` has a stable locked state with cosine `4/5` and a second
locked state with cosine `-4/5`, where the direction `(1, -1)` has negative curvature. -/
theorem pair_flip {k : K} (hk : 0 < k) : ∃ x y x' y' : Nat → K,
    Locked pair (fun _ => k) (entries [3 / 5 * k, -(3 / 5 * k)]) x y
    ∧ Locked pair (fun _ => k) (entries [3 / 5 * k, -(3 / 5 * k)]) x' y'
    ∧ cs pair x y 0 = 4 / 5 ∧ cs pair x' y' 0 = -4 / 5
    ∧ 0 < stiff pair (fun e => k * cs pair x y e) (entries [1, -1])
    ∧ stiff pair (fun e => k * cs pair x' y' e) (entries [1, -1]) < 0 := by
  refine ⟨entries [4 / 5, 1], entries [3 / 5, 0], entries [-4 / 5, 1], entries [3 / 5, 0],
    ⟨fun i hi => ?_, fun i hi => ?_⟩, ⟨fun i hi => ?_, fun i hi => ?_⟩, ?_, ?_, ?_, ?_⟩
  all_goals first
    | (match i, hi with
       | 0, _ | 1, _ => simp [div, pair, sum, delta, entries, sn] <;> grind
       | i + 2, h => exact absurd h (by simp [pair]))
    | (simp [cs, pair, entries, loss, drop, sum] <;> grind)
end
end GridResilience
