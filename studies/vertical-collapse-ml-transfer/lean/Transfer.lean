import RigidityCollapse.Toppling
import RigidityCollapse.Conic
import RigidityCollapse.Cusp

/- The readouts below are changes from a dense reference at a fixed input.
   Each branch contributes a side signal and a moment before height mixing. -/
open Lean.Grind Std RigidityCollapse
set_option autoImplicit false
namespace Transfer

variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

section Balance
variable {I : Type} [Enum I]

def balanced (s m h : I → K) : Prop :=
  sum s = 0 ∧ (sum fun i => m i - h i * s i) = 0

theorem level_iff (s m : I → K) (h : K) :
    balanced s m (fun _ => h) ↔ sum s = 0 ∧ sum m = 0 := by
  unfold balanced
  rw [sum_sub, mul_sum]
  grind

/-- For additive residual depth the two channels vanish at every prefix
    exactly when both increments vanish at every layer. -/
theorem every_prefix (s m h : Nat → K) :
    (∀ n, rsum n s = 0 ∧ rsum n (fun j => m j - h j * s j) = 0) ↔
    ∀ j, s j = 0 ∧ m j = 0 := by
  constructor
  · intro p j
    have a := p j
    have b := p (j+1)
    simp only [rsum] at b
    grind
  · intro p n
    induction n with
    | zero => exact ⟨rfl,rfl⟩
    | succ n ih =>
      have := p n
      simp only [rsum]
      grind

/-- The common effective change can be a mask or the error of any shared grid. -/
theorem paired_gate (rev : I → I) (inv : ∀ i, rev (rev i) = i)
    (z w side arm : I → K) (compress : K → K) (h : K)
    (hz : ∀ i, z (rev i) = z i) (hw : ∀ i, w (rev i) = w i)
    (hs : ∀ i, side (rev i) = -side i) (ha : ∀ i, arm (rev i) = -arm i) :
    balanced (fun i => (compress (w i) - w i) * z i * side i)
      (fun i => (compress (w i) - w i) * z i * arm i) (fun _ => h) := by
  rw [level_iff]
  constructor
  · apply sum_odd rev inv
    intro i
    rw [hw, hz, hs]
    grind
  · apply sum_odd rev inv
    intro i
    rw [hw, hz, ha]
    grind

theorem smooth_gate {g : K} (hg : 0 < g) (w z : K) (q : K → K) :
    (g*z)*(w/g) = z*w ∧ z*q (g*(w/g)) - (g*z)*(w/g) = (q w-w)*z := by
  rw [mul_div_self hg]
  have := mul_div_self (b := w) hg
  grind

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem nonlevel_leak (m h k s : K) :
    (m-h*s) + (-m-k*(-s)) = (k-h)*s := by grind

theorem positive_leak {h k s : K} (hk : h < k) (hs : 0 < s) (m : K) :
    0 < (m-h*s) + (-m-k*(-s)) := by
  rw [nonlevel_leak]
  exact mul_pos (by grind) hs

/-- The one-sided moment controls the mixed coordinate if the side sum is zero. -/
theorem load_bound {x w s : I → K} {M g a d : K} (h : K) (hm : 0 < M) (hd : 0 < d)
    (hx : ∀ i, d ≤ x i) (hw : ∀ i, 0 ≤ w i) (hs : sum s = 0)
    (load : sum w = M*(g-a)) :
    M*(g-a)*d ≤ sum fun i => x i*w i-h*s i := by
  rw [sum_sub, mul_sum, hs]
  have e := (asymmetric_cut_moment hm hd hx hw (a := a) (g := g) (by grind)).1
  grind

theorem mask_cost [DecidableEq I] {x w c : I → K} {o : I} {d f : K}
    (hd : 0 < d) (hf : 0 ≤ f) (hw : ∀ i, 0 ≤ w i)
    (initial : -d*f + (sum fun i => x i*w i) = 0)
    (xo : x o = d) (wo : w o = f) (outer : ∀ i, x i ≤ d) (cut : CounterCut x w c) :
    CounterCut x w (fun i => if i = o then f else 0) ∧
    (sum fun i => if i = o then f else 0) = f ∧ f ≤ sum c := by
  refine ⟨?_, sum_ite_eq o (fun _ => f), mirror_cut_least hd hf hw initial xo wo outer cut⟩
  constructor
  · intro i
    dsimp only
    split
    · subst i
      rw [wo]
      exact ⟨hf, Std.le_refl _⟩
    · exact ⟨Std.le_refl _, hw i⟩
  · rw [sum_congr (g := fun i => x i*w i - if i = o then x i*f else 0)
        (fun i => by split <;> grind), sum_sub, sum_ite_eq o (fun i => x i*f), xo]
    grind

theorem farther_is_cheaper :
    (8 : Rat)*(1/2) = 4*1 ∧ (1/2 : Rat) < 1 := by decide +kernel

def avg4 (a b c d : K) : K := (a+b+c+d)/4
def var4 (a b c d : K) : K := avg4 (a*a) (b*b) (c*c) (d*d) -
  avg4 a b c d * avg4 a b c d

theorem slanted_pair (x y : K) :
    2*x + ((y-x)/2+x) + ((y-x)/2-x) = x+y ∧ x+y+x+(-x) = x+y := by grind

theorem spread_probe :
    avg4 (-2 : Rat) 0 0 2 = 0 ∧ avg4 (-2 : Rat) (-2) 2 2 = 0 ∧
    var4 (-2 : Rat) 0 0 2 = 2 ∧ var4 (-2 : Rat) (-2) 2 2 = 4 := by decide +kernel

end Balance

section Rank
variable {V E D : Type} [Enum V] [DecidableEq V] [Enum E] [Enum D]

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
/-- Norm skips and a product form the squared distance output. -/
theorem distance_skip (u v : D → K) :
    dot (fun i => u i-v i) (fun i => u i-v i) = dot u u + dot v v - 2*dot u v := by
  rw [sub_dot, dot_sub, dot_sub, dot_comm v u]
  grind

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem distance_change (G : Graph V E) (p v : V × D → K) (e : E) :
    len2 G (fun i => p i + v i) e - len2 G p e =
      2 * app (rig G p) v e + len2 G v e := by
  rw [len2_shift, rig_app]
  grind

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem factor_change (u v du dv : D → K) (t : K) :
    dot (fun i => u i+t*du i) (fun i => v i+t*dv i) =
      dot u v + t*(dot du v+dot u dv) + t*t*dot du dv := by
  rw [add_dot, dot_add, dot_smul, smul_dot, dot_add, dot_smul]
  grind

theorem paired_defect (A : E → D → K) {g m s : Nat}
    (right : Dim (Ker A) (g+m)) (left : Dim (Ker (tr A)) s)
    (square : card D = g + card E) : m = s := by
  have := index_law A right left
  omega

theorem conic_defect {p : (Fin 3 ⊕ Fin 3) × Fin 2 → K} (T : Triangle p) (F : Faithful p)
    {m s : Nat} (hm : Flexes (bip 3 3) p m) (hs : Stresses (bip 3 3) p s) :
    m = s ∧ (0 < m ↔ OnConic p) := by
  have h := maxwell_calladine F hm hs
  rw [card_sum, card_prod, card_fin] at h
  have eq : m = s := by omega
  exact ⟨eq, eq.symm ▸ ((stresses_pos_iff hs).trans (k33_stress_iff_conic T))⟩

omit [Enum E] in
theorem scale_kernel (A : E → D → K) {a : K} (ha : 0 < a) (v : D → K) :
    Ker (fun e j => a*A e j) v ↔ Ker A v := by
  have hz : a ≠ 0 := by grind
  constructor <;> intro h e <;> have h' := h e <;> unfold app at * <;>
    first | rw [smul_dot] at h'; grind | rw [smul_dot, h']; grind

theorem ridge_lifts {q pen v : K} (flat : q = 0) (pos : 0 < pen) (ne : v ≠ 0) :
    0 < q + pen*(v*v) := by
  have := mul_pos pos (sq_pos ne)
  grind

end Rank

section Sign

def stepGain (q : K) : K := 1-q/16

def chainQ (a b c t : K) : K := a+b*((1-t)*(1-t))+c*(t*t)

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem chain_form (c t : K) :
    chainQ (2*c) (2*c) (-c) t = c*((2-t)*(2-t)) ∧
    chainQ (-2*c) (-2*c) c t = -chainQ (2*c) (2*c) (-c) t := by
  unfold chainQ
  grind

theorem skip_reversal {V E : Type} [Enum V] [DecidableEq V] [Enum E]
    {d : Nat} {G : Graph V E} {p v : V × Fin d → K} {w : E → K}
    (h : Stabilizes G p w) (mv : Motion G p v) (nontrivial : ¬Triv p v) :
    Destabilizes G p (fun e => -w e) ∧ (¬ ∃ a, SecondOrder G p v a) ∧
    1 < stepGain (energy G (fun e => -w e) v) := by
  refine ⟨destabilizes_neg_iff.mpr h, ?_, ?_⟩
  · rintro ⟨a, ha⟩
    exact nontrivial (second_order_rigid h ha)
  · rw [energy_neg]
    have := h.2 v mv nontrivial
    unfold stepGain
    grind

def depthGain (q : K) : Nat → K
  | 0 => 1
  | n+1 => stepGain q * depthGain q n

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem geometric_gain (q : K) (n : Nat) : depthGain q n = (stepGain q)^n := by
  induction n with
  | zero => rw [depthGain]; grind
  | succ n ih => rw [depthGain, ih, Semiring.pow_succ]; grind

theorem grow_reversed {q : K} (hq : 0 < q) (n : Nat) :
    0 < depthGain (-q) n ∧ depthGain (-q) n < depthGain (-q) (n+1) := by
  have large : 1 < stepGain (-q) := by unfold stepGain; grind
  have pos : ∀ j, 0 < depthGain (-q) j := by
    intro j
    induction j with
    | zero => rw [depthGain]; grind
    | succ j ih => rw [depthGain]; exact mul_pos (by grind) ih
  refine ⟨pos n, ?_⟩
  rw [depthGain]
  have := mul_pos (show 0 < stepGain (-q)-1 by grind) (pos n)
  grind

/-- At t=1 a single changed edge can make curvature negative or leave it positive. -/
theorem isolated_edges :
    chainQ (-2 : Rat) 2 (-1) 1 < 0 ∧ 0 < chainQ (2 : Rat) (-2) (-1) 1 ∧
    0 < chainQ (2 : Rat) 2 1 1 := by decide +kernel

/-- Nearest and sign constrained grid choices at scale 3/16. -/
theorem preserved_sign_can_hurt :
    0 < chainQ (1/2 : Rat) (1/2) 0 (3/2) ∧
    chainQ (1/2 : Rat) (1/2) (-1/2) (3/2) < 0 := by decide +kernel

end Sign

section Path

def tiedLoss (r b pen x : K) : K :=
  (x*x-(1+3*(r*r)))*(x*x-(1+3*(r*r)))/4 + (x-b)*(x-b)/2 + pen*(x*x)/2

theorem tied_cusp (r b pen x : K) :
    tiedLoss r b pen x - tiedLoss r b pen 0 = cuspV (3*(r*r)-pen) b x := by
  unfold tiedLoss cuspV
  grind

theorem two_minima (R : CubicRoots K) (r b pen : K) :
    (∃ x z, x < z ∧ LocalMin (fun y => tiedLoss r b pen y - tiedLoss r b pen 0) x ∧
       LocalMin (fun y => tiedLoss r b pen y - tiedLoss r b pen 0) z) ↔
        0 < disc (3*(r*r)-pen) b := by
  rw [show (fun y => tiedLoss r b pen y - tiedLoss r b pen 0) =
    cuspV (3*(r*r)-pen) b from funext (tied_cusp r b pen)]
  exact double_well_iff R _ _

theorem decay_condition (r b pen : K) :
    (∀ x y, x < y → cuspF (3*(r*r)-pen) b x < cuspF (3*(r*r)-pen) b y) ↔
    3*(r*r) ≤ pen := by
  rw [cuspF_mono_iff]
  grind

theorem decay_path {a x y b c : K} (ha : a ≤ 0) (bc : b < c)
    (hx : cuspF a b x = 0) (hy : cuspF a c y = 0) : x < y := by
  have mono := (cuspF_mono_iff a b).2 ha
  have val : cuspF a b y = c-b := by unfold cuspF at *; grind
  rcases lt_or_le y x with h|h
  · have := mono _ _ h
    grind
  · have ne : x ≠ y := by grind
    grind

theorem wall_loss (r : K) :
    tiedLoss r (2*(r*r*r)) 0 (-r) - tiedLoss r (2*(r*r*r)) 0 (2*r) =
    27*(r*r*(r*r))/4 := by
  have a := tied_cusp r (2*(r*r*r)) 0 (-r)
  have b := tied_cusp r (2*(r*r*r)) 0 (2*r)
  rw [show 3*(r*r)-(0:K) = 3*(r*r) by grind] at a b
  have := (fold_release r).1
  grind

theorem lost_label {r b x threshold : K} (past : 2*(r*r*r) < b)
    (root : cuspF (3*(r*r)) b x = 0) (low : -r < threshold) (high : threshold ≤ 2*r) :
    3*r < x- -r ∧ ¬(-r ≥ threshold) ∧ x ≥ threshold := by
  obtain ⟨_, a, d⟩ := snap_through past root
  grind

theorem one_root_region :
    disc (3 : Rat) 4 = -324 ∧ cuspF (3 : Rat) 4 1 < cuspF 3 4 0 ∧
    (∀ x y : Rat, cuspF 3 4 x = 0 → cuspF 3 4 y = 0 → x = y) := by
  exact ⟨by decide +kernel, by decide +kernel,
    fun _ _ => unique_equilibrium (.inl (by decide +kernel))⟩

theorem soft_modes {x y : Nat → K} (hx : Held 1 x) (hy : Held 2 y)
    (eq : y 1 = y 2) (P : K) :
    column 3 2 P 1 straight x = (3-P)/2 * (x 1*x 1) ∧
    column 3 2 P 2 straight y = (3/2-P)/2 * (y 1*y 1) := by
  rw [two_link_energy (by grind) hx, three_link_energy (by grind) hy, eq]
  grind

theorem continuous_onset (pc P x : K) :
    (pc-P)/2*(x*x) + (x*x)*(x*x)/4 =
      (x*x-(P-pc))*(x*x-(P-pc))/4 - (P-pc)*(P-pc)/4 := by grind

theorem quartic_minimum {pc P x : K} (hx : x*x = P-pc) (y : K) :
    (pc-P)/2*(x*x)+(x*x)*(x*x)/4 ≤ (pc-P)/2*(y*y)+(y*y)*(y*y)/4 := by
  rw [continuous_onset, continuous_onset, hx]
  have := sq_nonneg (y*y-(P-pc))
  grind

theorem below_load {pc P : K} (h : P ≤ pc) (x : K) :
    0 ≤ (pc-P)/2*(x*x)+(x*x)*(x*x)/4 := by
  have := mul_nonneg (show 0 ≤ pc-P by grind) (sq_nonneg x)
  have := sq_nonneg (x*x)
  grind

theorem strong_bound {x y b c k : K} (hk : 0 < k) (bc : b < c)
    (hx : cuspF (-k) b x = 0) (hy : cuspF (-k) c y = 0) :
    0 < y-x ∧ k*(y-x) ≤ c-b := by
  have lt := decay_path (by grind) bc hx hy
  have nonneg : 0 ≤ x*x+x*y+y*y := by
    have := sq_nonneg (x+y)
    have := sq_nonneg x
    have := sq_nonneg y
    grind
  have := mul_nonneg (show 0 ≤ y-x by grind) nonneg
  unfold cuspF at hx hy
  grind

end Path

theorem positive_contracts {q : K} (h : 0 < q) (b : q < 16) :
    0 < stepGain q ∧ stepGain q < 1 := by
  unfold stepGain
  grind

theorem one_flip_test (a b c t : K) :
    stepGain (chainQ (-a) b c t) > 1 ↔ chainQ a b c t < 2*a := by
  unfold stepGain chainQ
  grind

theorem outer_flip_safe {c : K} (h : 0 < c) (t : K) :
    0 < chainQ (2*c) (2*c) c t := by
  have := mul_pos (show 0 < 2*c by grind) (show 0 < 1+(1-t)*(1-t) by
    have := sq_nonneg (1-t); grind)
  have := mul_nonneg (Std.le_of_lt h) (sq_nonneg t)
  unfold chainQ
  grind

end Transfer
