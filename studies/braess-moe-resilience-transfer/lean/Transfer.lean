import GridResilience.Inertia
import GridResilience.Examples

open Lean.Grind Std GridResilience
set_option autoImplicit false
namespace Transfer

section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
/-- For a token of mass h joining load f, the charge is the new delay plus
the delay it imposes on earlier tokens. -/
theorem token_charge (a c f h : K) :
    (f+h)*(a*(f+h)+c) - f*(a*f+c) = h*((a*(f+h)+c)+a*f) := by grind

/-- The first order equilibrium condition at doubled slopes certifies a
global minimum of *physical* delay over every feasible split. -/
theorem marginal_optimal {N : Net} (ok : N.Ok) {a c f w g : Nat → K} {s t : Nat} {d : K}
    (hs : s < N.n) (ht : t < N.n) (ha : ∀ e, e < N.m → 0 ≤ a e)
    (W : Wardrop N (fun e => 2 * a e) c s t d f w)
    (cg : Carries N (demand s t d) g) (hg : ∀ e, e < N.m → 0 ≤ g e) :
    travel N a c f ≤ travel N a c g := by
  have p := wardrop_price ok hs ht W cg hg
  rw [← wardrop_travel ok hs ht W] at p
  have b : sum N.m (fun e => delay (fun j => 2 * a j) c f e * g e) - travel N (fun e => 2 * a e) c f
      ≤ travel N a c g - travel N a c f := by
    unfold travel
    rw [← sum_sub, ← sum_sub]
    refine sum_le fun e he => ?_
    have := mul_nonneg (ha e he) (sq_nonneg (g e - f e))
    unfold delay
    grind
  grind

/-- Opening a route cannot raise aggregate physical delay under marginal
pricing. This inequality imposes no individual capacity bound. -/
theorem priced_no_braess {N : Net} (ok : N.more.Ok) {a c f w g : Nat → K} {s t : Nat} {d : K}
    (hs : s < N.n) (ht : t < N.n) (ha : ∀ e, e < N.more.m → 0 ≤ a e)
    (W : Wardrop N.more (fun e => 2 * a e) c s t d f w)
    (cg : Carries N (demand s t d) g) (hg : ∀ e, e < N.m → 0 ≤ g e) :
    travel N.more a c f ≤ travel N a c g := by
  have nn : ∀ e, e < N.more.m → 0 ≤ (if e = N.m then 0 else g e) := by
    intro e he
    split
    · exact Std.le_refl _
    · exact hg e (by change e < N.m + 1 at he; omega)
  have h := marginal_optimal ok hs ht ha W (extend_carries cg) nn
  have x : travel N.more a c (fun e => if e = N.m then 0 else g e) = travel N a c g :=
    extend_sum (fun e y => (a e * y + c e) * y) (by grind)
  exact x ▸ h

/-- In the normalised game with 1/2 <= d <= 1, an optimum uses
z=1-d and x=y=d-1/2. This square gap works at integer token granularity too. -/
theorem expert_gap (d x y z : K) (h : x + y + z = d) :
    (x+z)*(x+z)+(y+z)*(y+z)+x+y - (2*d-1/2) =
      (x+z-1/2)*(x+z-1/2)+(y+z-1/2)*(y+z-1/2) ∧
    2*d-1/2 ≤ (x+z)*(x+z)+(y+z)*(y+z)+x+y := by
  have := sq_nonneg (x+z-1/2)
  have := sq_nonneg (y+z-1/2)
  grind

/-- The thermal routing plan for a two-unit batch, including throughput limits. -/
theorem slot_shrink :
    ((∃ v, Solves (diamond 4) squareB (entries [(2 : K),0,0,-2]) v ∧
        Safe (diamond 4) (fun _ => 11/10) (lineFlow (diamond 4) squareB v)) ∧
      ¬ ∃ v, Solves (diamond 5) squareB (entries [(2 : K),0,0,-2]) v ∧
        Safe (diamond 5) (fun _ => 11/10) (lineFlow (diamond 5) squareB v)) ∧
    loss (diamond 4) squareB (entries [(3/2 : K),1,1/2,0]) = 3 ∧
    loss (diamond 5) squareB (entries [(7/5 : K),4/5,3/5,0]) = 14/5 := by
  have c := capacity_falls (2 : K)
  refine ⟨⟨c.1.mpr (by unfold Within; grind), fun x => ?_⟩, ?_, ?_⟩
  · have := c.2.mp x; unfold Within at this; grind
  · simp [loss, sum, drop, diamond, squareB, entries]; grind
  · simp [loss, sum, drop, diamond, squareB, entries]; grind

/-- On a bridge-free mesh every intact worker can be rounded up to an
integer budget covering both signs of every predicted net load. -/
theorem reserve_all {N : Net} (ok : N.Ok) {b C p v : Nat → K} (h : Nat → Nat → K)
    (hb : ∀ e, e < N.m → 0 ≤ b e) (intact : Solves N b p v)
    (pre : Safe N C (lineFlow N b v)) (mesh : ∀ l, l < N.m → ¬Bridge N b l)
    (unit : ∀ l, l < N.m → GridResilience.Transfer N b (N.src l) (N.dst l) (h l))
    (cover : ∀ l, l < N.m → ∀ e, e < N.m → e ≠ l →
      Within (C e) (lineFlow N b v e + lodf N b (h l) l e * lineFlow N b v l)) :
    ∀ l, l < N.m → SecureAfter N b C p l := by
  intro l hl
  have ne := mt (bridge_iff_share_one ok hl hb (unit l hl)).mpr (mesh l hl)
  exact secure_after ok hl hb intact pre (unit l hl) ne (cover l hl)

/-- A grounded consensus update dissipates disagreement infinitesimally
exactly on the positive side of the resistance threshold. -/
theorem signed_head {N : Net} (ok : N.more.Ok) {c h : Nat → K} (hc : ∀ e, e < N.m → 0 < c e)
    (conn : Connected N) (ne : N.src N.m ≠ N.dst N.m)
    (sh : GridResilience.Transfer N c (N.src N.m) (N.dst N.m) h) (k : K) :
    (∀ x : Nat → K, (∃ i j, i < N.n ∧ j < N.n ∧ x i ≠ x j) →
      0 < sum N.more.n (fun i => x i * GridResilience.div N.more
        (lineFlow N.more (fun e => if e = N.m then k else c e) x) i)) ↔
      0 < 1 + k * drop N h N.m := by
  rw [← negative_line_iff ok hc conn ne sh k]
  have eq : ∀ x : Nat → K, sum N.more.n (fun i => x i * GridResilience.div N.more
        (lineFlow N.more (fun e => if e = N.m then k else c e) x) i) =
        stiff N c x + k * (drop N x N.m * drop N x N.m) := by
    intro x
    rw [← loss_eq ok (v := x) (b := fun e => if e = N.m then k else c e)
      (fun _ _ => rfl)]
    simp only [loss, Net.more, sum, ite_true, stiff]
    congr 1
    exact sum_congr fun e he => by simp [Nat.ne_of_lt he, drop]
  simp only [eq]

/-- Squared norms of the two-entry block are k^2 and 2 k^2.
The same weight passes both caps on a weak path, and both caps
cut a safe stronger inhibition on a strong path. -/
theorem norm_counterexamples :
    let a : K := -7/25
    let b : K := -2/5
    (a*a ≤ (3/10)*(3/10) ∧ 2*a*a ≤ (1/2)*(1/2) ∧
      0 < 1+a*(10/3) ∧ 1+a*5 < 0) ∧
    ((3/10)*(3/10) < b*b ∧ (1/2)*(1/2) < 2*b*b ∧ 0 < 1+b*2) := by
  dsimp; grind

/-- First update of heavy ball from rest and its fixed point, without
assuming the first step is the largest. -/
theorem heavy_ball_observables {M D P R W x u : K} (m : 0 < M) (d : 0 < D) (p : 0 ≤ P)
    (first : M*u = P) (fixed : P-D*x = 0) :
    (Within R u ∧ Within W x) ↔ P ≤ M*R ∧ P ≤ D*W := by
  have a := nonneg_of_mul_nonneg m (show 0 ≤ M*u by grind)
  have b := nonneg_of_mul_nonneg d (show 0 ≤ D*x by grind)
  unfold Within
  constructor
  · intro h
    have := mul_le_mul_left (Std.le_of_lt m) h.1.2
    have := mul_le_mul_left (Std.le_of_lt d) h.2.2
    grind
  · intro h
    have := le_of_mul_le_mul m (show M*u ≤ M*R by grind)
    have := le_of_mul_le_mul d (show D*x ≤ D*W by grind)
    grind

/-- Kick then drift is a momentum update on the quadratic. Decay of
velocity and curvature of the objective occupy different coefficients. -/
theorem kick_identity {M D P k x u v : K} (m : 0 < M) :
    M*(v-u) = P-k*x-D*u ↔ v = (1-D/M)*u+(P-k*x)/M := by
  have a := mul_div_self (b := D) m
  have b := mul_div_self (b := P-k*x) m
  constructor
  · intro h
    have : M*(v-((1-D/M)*u+(P-k*x)/M)) = 0 := by grind
    grind
  · intro h
    rw [h]; grind

/-- Extra momentum breaks the peak step implication even when the
initial step and fixed point meet both limits. -/
theorem second_kick :
    let u : K := 1/8
    let v : K := (4/5)*u + (1-2*u)/8
    1 ≤ (8 : K)*(1/8) ∧ 1 ≤ (2 : K)*(1/2) ∧ 1/8 < v := by
  dsimp; grind

/-- A linear controller on the gradient of k*x^2/2-P*x. -/
structure PI (M D k P : K) (x v a : K → K) : Prop where
  start : x 0 = 0 ∧ v 0 = 0
  rates : ∀ t, 0 ≤ t → Rate x t (v t) ∧ Rate v t (a t)
  update : ∀ t, 0 ≤ t → M * a t = P - k*x t - D*v t

theorem pi_governor {M D k P : K} {x v a : K → K} (u : PI M D k P x v a) :
    Governor M D k P (fun t => -1*v t) (fun t => k*x t)
      (fun t => -1*a t) (fun t => k*v t) := by
  refine ⟨by simp [u.start]; grind, fun t ht => ⟨((u.rates t ht).2).smul (-1),
    ((u.rates t ht).1).smul k⟩, fun t ht => ?_, fun t _ => ?_⟩
  · have := u.update t ht; grind
  · grind

/-- Max of the two independent lower bounds, using the order on K. -/
def wall [DecidableLE K] (P R k W : K) :=
  if P/R ≤ P*P/(k*(W*W)) then P*P/(k*(W*W)) else P/R

theorem wall_iff [DecidableLE K] {M P R k W : K} (r : 0 < R) (q : 0 < k) (w : 0 < W) :
    wall P R k W ≤ M ↔ P ≤ M*R ∧ P*P ≤ k*M*(W*W) := by
  have t := mul_pos q (mul_pos w w)
  have a := div_le_iff (a := M) (b := P) r
  have b := div_le_iff (a := M) (b := P*P) t
  unfold wall
  split <;> grind

/-- Zero damping makes the continuous velocity and acceleration bounds sharp. -/
theorem pi_sizing [DecidableLE K] (C : Complete K) {M k P R W : K} {x v a : K → K}
    (m : 0 < M) (q : 0 < k) (p : 0 ≤ P) (r : 0 < R) (w : 0 < W) (u : PI M 0 k P x v a) :
    (∀ t, 0 ≤ t → Within R (a t) ∧ Within W (v t)) ↔ wall P R k W ≤ M := by
  rw [wall_iff r q w, ← governor_sizing_iff C m q p (Std.le_of_lt w) (pi_governor u)]
  unfold Within
  constructor <;> intro h t ht <;> have := h t ht <;> grind

theorem pi_damped [DecidableLE K] (C : Complete K) {M D k P R W : K} {x v a : K → K}
    (m : 0 < M) (d : 0 ≤ D) (q : 0 < k) (p : 0 ≤ P) (r : 0 < R) (w : 0 < W)
    (u : PI M D k P x v a) (h : wall P R k W ≤ M) :
    ∀ t, 0 ≤ t → Within R (a t) ∧ Within W (v t) := by
  intro t ht
  obtain ⟨b,c⟩ := (wall_iff r q w).mp h
  have z := governor_safe C m d q (Std.le_of_lt w) (pi_governor u) p b c ht
  unfold Within at *
  grind

/-- For a slot limit 3/4, the interval from 3/4 to 1 admits a cheaper
priced plan even though the loaded outer route still takes longer.
The unpriced all-shortcut load d exceeds the limit. -/
theorem central_rescue {d : K} (lo : 3/4 < d) (hi : d < 1) :
    let x := d - 1/2
    let z := 1 - d
    0 < x ∧ 0 < z ∧ x+x+z = d ∧ x+z ≤ 3/4 ∧ 3/4 < d ∧
    (x+z)*(x+z)+(x+z)*(x+z)+x+x < d*(1+d/2) ∧
    1+d/2 < 1+(x+z) ∧ 1+d/2 < 2*d ∧ 2*d < 1+d := by
  have := sq_pos (show 1-d ≠ 0 by grind)
  dsimp; grind

/-- The spectral bound of the symmetric inhibitory block acting by
(u,v) -> (k*v,k*u), compared in squared units. -/
theorem spectral_block (k c : K) :
    (∀ u v : K, (k*v)*(k*v)+(k*u)*(k*u) ≤ c*c*(u*u+v*v)) ↔ k*k ≤ c*c := by
  constructor
  · intro h; have := h 1 0; grind
  · intro h u v
    have z : 0 ≤ u*u+v*v := by have := sq_nonneg u; have := sq_nonneg v; grind
    have := mul_le_mul_left z h
    grind

/-- The two nonzero coefficients of the block contribute equally. -/
theorem frobenius_block (k c : K) :
    0*0 + k*k + k*k + 0*0 ≤ c*c ↔ 2*k*k ≤ c*c := by grind

/-- For plain gradient descent with step 1/M and decay D <= M the peak
step and the entire trajectory have independent sharp bounds. -/
theorem gradient_wall (A : Arch K) {M D P R W : K} (d : 0 < D) (fine : D ≤ M)
    (p : 0 ≤ P) (x : Nat → K) (start : x 0 = 0)
    (law : ∀ n, M*(x (n+1)-x n) = P-D*x n) :
    (∀ n, Within R (x (n+1)-x n) ∧ Within W (x n)) ↔ P ≤ M*R ∧ P ≤ D*W := by
  have m : 0 < M := by grind
  have bounds : ∀ n, 0 ≤ x n ∧ D*x n ≤ P := by
    intro n
    induction n with
    | zero => rw [start]; grind
    | succ n ih =>
      have h := law n
      have t := nonneg_of_mul_nonneg m (show 0 ≤ M*(x (n+1)-x n) by grind)
      have := mul_le_mul_left t fine
      grind
  constructor
  · intro h
    have := mul_le_mul_left (Std.le_of_lt m) (h 0).1.2
    have := law 0
    refine ⟨by grind, Classical.byContradiction fun no => ?_⟩
    have pos : 0 < P-D*W := by grind
    let c := (P-D*W)/M
    have mc : M*c = P-D*W := mul_div_self m
    have cp : 0 < c := div_pos pos m
    have growth : ∀ n, nat n*c ≤ x n := by
      intro n
      induction n with
      | zero => show 0*c ≤ x 0; grind
      | succ n ih =>
        have := mul_le_mul_left (Std.le_of_lt d) (h n).2.2
        have := law n
        have := le_of_mul_le_mul m (show M*c ≤ M*(x (n+1)-x n) by grind)
        show (nat n+1)*c ≤ x (n+1); grind
    obtain ⟨n,hn⟩ := A ((W+1)/c)
    have := (div_le_iff cp).mp hn
    have := growth n
    have := (h n).2.2
    grind
  · rintro ⟨a,b⟩ n
    have w := bounds n
    have := mul_nonneg (Std.le_of_lt d) w.1
    have := law n
    have := le_of_mul_le_mul d (show D*x n ≤ D*W by grind)
    have := le_of_mul_le_mul m (show M*(x (n+1)-x n) ≤ M*R by grind)
    have := nonneg_of_mul_nonneg m (show 0 ≤ M*(x (n+1)-x n) by grind)
    unfold Within; grind
end

/- Every mask in the concrete cascade names the indices already lost.
   An edge is a worker. All worker loads are absolute net flows. -/
def mesh : Net := ⟨5,8, fun e => [0,0,0,1,1,2,2,3].getD e 0,
  fun e => [1,2,4,2,3,3,4,4].getD e 0⟩
def slots : Nat → Rat := entries [1,2,3,1,3/2,1,1,1]
def batch : Nat → Rat := entries [4,1,-1,-1,-3]
def live (out : List Nat) (e : Nat) := !(out.contains e)

theorem edges {P : Nat → Prop} (a : P 0) (b : P 1) (c : P 2) (d : P 3)
    (e : P 4) (f : P 5) (g : P 6) (h : P 7) : ∀ i, i < mesh.m → P i
  | 0,_ => a | 1,_ => b | 2,_ => c | 3,_ => d | 4,_ => e | 5,_ => f | 6,_ => g | 7,_ => h
  | i+8,r => absurd r (by simp [mesh])

theorem mesh_ok : mesh.Ok := by
  apply edges <;> decide

set_option maxHeartbeats 3000000 in
theorem intact_two_thirds :
    let v := entries [(2 : Rat),4/3,2/3,1/3,0]
    Solves mesh (fun _ => 1) batch v ∧
    Safe mesh (fun e => 2*slots e/3) (lineFlow mesh (fun _ => 1) v) := by
  constructor
  · apply below5 <;> decide +kernel
  · apply edges <;> unfold Within <;> decide +kernel

set_option maxHeartbeats 5000000 in
theorem worker_cascade :
    Chain mesh (fun _ => 1) slots batch 3 (live [4]) (live [4,3,1,2]) ∧
    Blackout mesh (fun _ => 1) batch (live [4,3,1,2]) := by
  constructor
  · refine .round (mid := live [4,3]) ?_ (.round (mid := live [4,3,1]) ?_ (.round ?_ (.done _)))
    · refine ⟨entries [16/7,43/21,17/21,-2/21,0], ?_, ⟨3, by decide, by decide, ?_⟩, ?_⟩
      · apply below5 <;> decide +kernel
      · unfold Within; decide +kernel
      · apply edges <;> unfold Within <;> decide +kernel
    · refine ⟨entries [11/4,15/4,1/2,-1/4,0], ?_, ⟨1, by decide, by decide, ?_⟩, ?_⟩
      · apply below5 <;> decide +kernel
      · unfold Within; decide +kernel
      · apply edges <;> unfold Within <;> decide +kernel
    · refine ⟨entries [5,6,-1,-1,0], ?_, ⟨2, by decide, by decide, ?_⟩, ?_⟩
      · apply below5 <;> decide +kernel
      · unfold Within; decide +kernel
      · apply edges <;> unfold Within <;> decide +kernel
  · apply blackout_of_cut mesh_ok (S := fun i => decide (i < 2))
    · apply edges <;> decide +kernel
    · decide +kernel

/-- Exact off-grid boundary check for the discrete kick then drift rule. -/
def kicks : Nat → Rat × Rat
  | 0 => (0,0)
  | n+1 =>
    let (x,v) := kicks n
    let u := v + (1-x/2)/8
    (x+u,u)

theorem six_kicks :
    wall (1 : Rat) (1/8) (1/2) (1/2) = 8 ∧
    (kicks 6).2 = 4218015/8388608 ∧ 1/2 < (kicks 6).2 := by decide +kernel

end Transfer
