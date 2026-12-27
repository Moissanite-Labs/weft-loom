import RigidityCollapse.Rigidity
/-
Prestress. The stress matrix, the energy form on flexes, second-order rigidity, the effect of
reversing the sign of the prestress, and the exact elastic energy of a displaced framework.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

section Energy
variable {K : Type} [Field K]
variable {V ε δ : Type} [Enum V] [DecidableEq V] [Enum ε] [Enum δ]

/-- Bilinear energy form `sum of w e (u_a - u_b) · (v_a - v_b)` over the members. -/
def bilin (G : Graph V ε) (w : ε → K) (u v : V × δ → K) : K :=
  sum fun e => w e * dot (diff G u e) (diff G v e)

/-- Energy form of the stress `w`: `sum of w e |v_a - v_b|^2`. -/
def energy (G : Graph V ε) (w : ε → K) (v : V × δ → K) : K := bilin G w v v

/-- Squared length of member `e` in the placement `q`. -/
def len2 (G : Graph V ε) (q : V × δ → K) (e : ε) : K := dot (diff G q e) (diff G q e)

/-- The stress matrix: `-w` summed over the members between `i` and `j`, and row sums zero. -/
def stressMatrix (G : Graph V ε) (w : ε → K) (i j : V) : K :=
  sum fun e => w e * (((if i = G.a e then 1 else 0) - if i = G.b e then 1 else 0)
    * ((if j = G.a e then 1 else 0) - if j = G.b e then 1 else 0))

theorem bilin_comm (G : Graph V ε) (w : ε → K) (u v : V × δ → K) : bilin G w u v = bilin G w v u :=
  sum_congr fun e => by rw [dot_comm]

theorem diff_add (G : Graph V ε) (u v : V × δ → K) (e : ε) :
    diff G (fun x => u x + v x) e = fun c => diff G u e c + diff G v e c :=
  funext fun c => by unfold diff; grind
theorem diff_smul (G : Graph V ε) (k : K) (v : V × δ → K) (e : ε) :
    diff G (fun x => k * v x) e = fun c => k * diff G v e c := funext fun c => by unfold diff; grind

theorem bilin_add (G : Graph V ε) (w : ε → K) (u v v' : V × δ → K) :
    bilin G w u (fun x => v x + v' x) = bilin G w u v + bilin G w u v' := by
  unfold bilin; rw [← sum_add]; exact sum_congr fun e => by rw [diff_add, dot_add]; grind
theorem bilin_smul (G : Graph V ε) (w : ε → K) (k : K) (u v : V × δ → K) :
    bilin G w u (fun x => k * v x) = k * bilin G w u v := by
  unfold bilin; rw [← mul_sum]; exact sum_congr fun e => by rw [diff_smul, dot_smul]; grind

theorem energy_add (G : Graph V ε) (w : ε → K) (u v : V × δ → K) :
    energy G w (fun x => u x + v x) = energy G w u + 2 * bilin G w u v + energy G w v := by
  unfold energy
  rw [bilin_add, bilin_comm G w (fun x => u x + v x) u, bilin_comm G w (fun x => u x + v x) v, bilin_add, bilin_add,
    bilin_comm G w v u]
  grind
theorem energy_smul (G : Graph V ε) (w : ε → K) (k : K) (v : V × δ → K) :
    energy G w (fun x => k * v x) = k * k * energy G w v := by
  unfold energy; rw [bilin_smul, bilin_comm, bilin_smul]; grind

/-- **Stress matrix identity.** The energy form is `vᵀ (Ω ⊗ I) v`. -/
theorem bilin_eq_matrix (G : Graph V ε) (w : ε → K) (u v : V × δ → K) :
    bilin G w u v = sum fun c => sum fun i => sum fun j => u (i, c) * stressMatrix G w i j * v (j, c) := by
  have pull : ∀ (f : V → K) (e : ε), (sum fun i => ((if i = G.a e then 1 else 0) - if i = G.b e then 1 else 0) * f i)
      = f (G.a e) - f (G.b e) := fun f e => by
    rw [← sum_ite_eq (G.a e) f, ← sum_ite_eq (G.b e) f, ← sum_sub]
    exact sum_congr fun i => by split <;> split <;> grind
  unfold bilin dot
  rw [sum_congr (g := fun e => sum fun c => w e * (diff G u e c * diff G v e c)) fun e => (mul_sum _ _).symm,
    sum_comm]
  refine sum_congr fun c => ?_
  rw [sum_congr (f := fun i => sum fun j => u (i, c) * stressMatrix G w i j * v (j, c))
    (g := fun i => sum fun e => w e * (((if i = G.a e then 1 else 0) - if i = G.b e then 1 else 0) * u (i, c))
      * diff G v e c) fun i => ?_]
  · rw [sum_comm]
    refine sum_congr fun e => ?_
    rw [sum_mul, mul_sum, pull fun i => u (i, c)]
    unfold diff; grind
  · rw [sum_congr (g := fun j => sum fun e => w e * (((if i = G.a e then 1 else 0) - if i = G.b e then 1 else 0)
      * u (i, c)) * (((if j = G.a e then 1 else 0) - if j = G.b e then 1 else 0) * v (j, c))) fun j => by
        unfold stressMatrix
        rw [show u (i, c) * (sum fun e => w e * _) * v (j, c) = (u (i, c) * v (j, c)) * sum fun e => w e *
          (((if i = G.a e then 1 else 0) - if i = G.b e then 1 else 0)
          * ((if j = G.a e then 1 else 0) - if j = G.b e then 1 else 0)) by grind, ← mul_sum]
        exact sum_congr fun e => by grind, sum_comm]
    refine sum_congr fun e => ?_
    rw [mul_sum, pull fun j => v (j, c)]; rfl

/-- Against the placement itself, a self-stress does no work. -/
theorem bilin_stress {G : Graph V ε} {p : V × δ → K} {w : ε → K} (hw : Stress G p w) (v : V × δ → K) :
    bilin G w p v = 0 := by
  rw [bilin, ← virtual_work, force, show app (tr (rig G p)) w = fun _ => 0 from funext hw, dot_comm, dot_zero]

/-- **Exact expansion around equilibrium.** No remainder term. -/
theorem energy_shift {G : Graph V ε} {p : V × δ → K} {w : ε → K} (hw : Stress G p w) (u : V × δ → K) :
    energy G w (fun x => p x + u x) = energy G w u := by
  rw [energy_add, bilin_stress hw]
  show bilin G w p p + _ + _ = _
  rw [bilin_stress hw]; grind

theorem len2_shift (G : Graph V ε) (p u : V × δ → K) (e : ε) :
    len2 G (fun x => p x + u x) e = len2 G p e + (2 * dot (diff G p e) (diff G u e) + len2 G u e) := by
  unfold len2; rw [diff_add, dot_add, add_dot, add_dot, dot_comm (diff G u e) (diff G p e)]; grind

theorem energy_eq_len2 (G : Graph V ε) (w : ε → K) (v : V × δ → K) :
    energy G w v = sum fun e => w e * len2 G v e := rfl

/-- **Sign reversal.** Tension replaced by compression reverses the energy of every displacement. -/
theorem energy_neg (G : Graph V ε) (w : ε → K) (v : V × δ → K) :
    energy G (fun e => -w e) v = -energy G w v := by
  unfold energy bilin; rw [← sum_neg]; exact sum_congr fun e => by grind

theorem stress_neg {G : Graph V ε} {p : V × δ → K} {w : ε → K} (hw : Stress G p w) :
    Stress G p fun e => -w e := fun x => by
  have := (ker_subspace (tr (rig G p))).smul (-1) hw x
  rwa [show (fun e => -1 * w e) = fun e => -w e from funext fun e => by grind] at this

/-! ### Second-order motions -/

/-- `a` extends the first-order motion `v`: along `p + t v + t² a` no squared length has a term in `t` or `t²`. -/
def SecondOrder (G : Graph V ε) (p v a : V × δ → K) : Prop :=
  Motion G p v ∧ ∀ e, 2 * dot (diff G p e) (diff G a e) + len2 G v e = 0

/-- **Duality for second-order motions.** A first-order motion extends to second order exactly when every
self-stress gives it zero energy. -/
theorem second_order_iff [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
    {G : Graph V ε} {p v : V × δ → K} (hv : Motion G p v) :
    (∃ a, SecondOrder G p v a) ↔ ∀ w, Stress G p w → energy G w v = 0 := by
  have key := solvable_iff (rig G p) fun e => -(1 / 2) * len2 G v e
  have dotw : ∀ w : ε → K, dot w (fun e => -(1 / 2) * len2 G v e) = -(1 / 2) * energy G w v := fun w => by
    rw [dot_smul]; rfl
  constructor
  · rintro ⟨a, _, ha⟩ w hw
    have := key.1 ⟨a, fun e => by rw [rig_app]; have := ha e; grind⟩ w hw
    rw [dotw] at this; grind
  · intro h
    obtain ⟨a, ha⟩ := key.2 fun w hw => by rw [dotw, h w hw]; grind
    exact ⟨a, hv, fun e => by have := ha e; rw [rig_app] at this; grind⟩

end Energy

section Rigid
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {V ε : Type} [Enum V] [DecidableEq V] [Enum ε] {d : Nat}

/-- Trivial motions carry no energy and do not interact with other motions. -/
theorem bilin_triv {G : Graph V ε} {p v : V × Fin d → K} {w : ε → K} (hw : Stress G p w) (hv : Triv p v)
    (u : V × Fin d → K) : bilin G w v u = 0 := by
  obtain ⟨t, W, _, h⟩ := hv
  -- the difference of `v` across a member is `W` applied to the difference of `p`
  have dv : ∀ e c, diff G v e c = sum fun b => W c b * diff G p e b := fun e c => by
    unfold diff
    rw [h, h, sum_congr (f := fun b => W c b * (p (G.a e, b) - p (G.b e, b)))
      (g := fun b => W c b * p (G.a e, b) - W c b * p (G.b e, b)) fun b => by grind, sum_sub]; grind
  -- so its work is the work of `p` against a transformed velocity
  have : bilin G w v u = bilin G w p fun x => sum fun c => W c x.2 * u (x.1, c) := by
    refine sum_congr fun e => congrArg (w e * ·) ?_
    have du : ∀ b, diff G (fun x => sum fun c => W c x.2 * u (x.1, c)) e b = sum fun c => W c b * diff G u e c :=
      fun b => by
        unfold diff; rw [← sum_sub]; exact sum_congr fun c => by grind
    unfold dot
    rw [sum_congr (g := fun c => sum fun b => W c b * diff G p e b * diff G u e c) fun c => by
      rw [dv, ← sum_mul], sum_comm]
    refine sum_congr fun b => ?_
    rw [du, ← mul_sum]; exact sum_congr fun c => by grind
  rw [this, bilin_stress hw]

theorem energy_triv {G : Graph V ε} {p u v : V × Fin d → K} {w : ε → K} (hw : Stress G p w) (hv : Triv p v) :
    energy G w (fun x => u x + v x) = energy G w u := by
  rw [energy_add, bilin_comm, bilin_triv hw hv]
  show _ + _ + bilin G w v v = _
  rw [bilin_triv hw hv]; grind

/-- The self-stress `w` stabilizes `p`: every motion that is not trivial has positive energy. -/
def Stabilizes (G : Graph V ε) (p : V × Fin d → K) (w : ε → K) : Prop :=
  Stress G p w ∧ ∀ v, Motion G p v → ¬ Triv p v → 0 < energy G w v

/-- The self-stress `w` destabilizes `p`: every motion that is not trivial has negative energy. -/
def Destabilizes (G : Graph V ε) (p : V × Fin d → K) (w : ε → K) : Prop :=
  Stress G p w ∧ ∀ v, Motion G p v → ¬ Triv p v → energy G w v < 0

/-- **Sign-reversal dual.** `w` stabilizes exactly when `-w` destabilizes. -/
theorem destabilizes_neg_iff {G : Graph V ε} {p : V × Fin d → K} {w : ε → K} :
    Destabilizes G p (fun e => -w e) ↔ Stabilizes G p w := by
  have back : (fun e => - -w e) = w := funext fun e => by grind
  constructor
  · rintro ⟨s, h⟩
    refine ⟨back ▸ stress_neg s, fun v hv n => ?_⟩
    have := h v hv n; rw [energy_neg] at this; grind
  · rintro ⟨s, h⟩
    refine ⟨stress_neg s, fun v hv n => ?_⟩
    have := h v hv n; rw [energy_neg]; grind

/-- **Second-order rigidity.** Under a stabilizing prestress no motion that is not trivial extends to second order,
although such motions may exist at first order. -/
theorem second_order_rigid {G : Graph V ε} {p : V × Fin d → K} {w : ε → K} (h : Stabilizes G p w)
    {v a : V × Fin d → K} (s : SecondOrder G p v a) : Triv p v := by
  refine Classical.byContradiction fun n => ?_
  have := (second_order_iff s.1).1 ⟨a, s⟩ w h.1
  have := h.2 v s.1 n
  grind

/-! ### Motions given by a power series -/

/-- `sum of f j` for `j < n`. -/
def rsum : Nat → (Nat → K) → K
  | 0, _ => 0
  | n + 1, f => rsum n f + f n

theorem rsum_zero {f : Nat → K} : ∀ {n : Nat}, (∀ j, j < n → f j = 0) → rsum n f = 0
  | 0, _ => rfl
  | n + 1, h => by
    rw [rsum, rsum_zero fun j hj => h j (by omega), h n (by omega)]; grind

/-- Only one term survives. -/
theorem rsum_one {f : Nat → K} {k : Nat} : ∀ {n : Nat}, k < n → (∀ j, j < n → j ≠ k → f j = 0) → rsum n f = f k
  | 0, h, _ => absurd h (by omega)
  | n + 1, h, z => by
    rw [rsum]
    by_cases e : k = n
    · subst e; rw [rsum_zero fun j hj => z j (by omega) (by omega)]; grind
    · rw [rsum_one (by omega) fun j hj n => z j (by omega) n, z n (by omega) fun e' => e e'.symm]; grind

/-- First and last terms split off, everything between vanishes except one. -/
theorem rsum_ends {f : Nat → K} {k n : Nat} (hk : 0 < k) (hn : k < n)
    (z : ∀ j, 0 < j → j < n → j ≠ k → f j = 0) : rsum (n + 1) f = f 0 + f k + f n := by
  rw [rsum]
  have : rsum n f = f 0 + f k := by
    have split : ∀ m, rsum m f = rsum m (fun j => if j = 0 then f 0 else 0) + rsum m fun j => if j = 0 then 0 else f j := by
      intro m
      induction m with
      | zero => simp only [rsum]; grind
      | succ m ih =>
        simp only [rsum, ih]; by_cases e : m = 0
        · subst e; simp only [ite_true]; grind
        · simp only [e, ite_false]; grind
    rw [split, rsum_one (k := 0) (by omega) fun j _ n => by simp [n], rsum_one (k := k) hn fun j hj n => by
      by_cases e : j = 0
      · simp [e]
      · simp only [e, ite_false]; exact z j (by omega) hj n]
    have : k ≠ 0 := by omega
    simp [this]
  rw [this]

/-- Coefficient of `t^n` in the squared length of member `e` along the path `sum of t^j q j`. -/
def lenCoeff (G : Graph V ε) (q : Nat → V × Fin d → K) (e : ε) (n : Nat) : K :=
  rsum (n + 1) fun j => dot (diff G (q j) e) (diff G (q (n - j)) e)

/-- A formal motion from `p`: a power series in `t` that keeps every length exactly. -/
def FormalMotion (G : Graph V ε) (p : V × Fin d → K) (q : Nat → V × Fin d → K) : Prop :=
  q 0 = p ∧ ∀ e n, 0 < n → lenCoeff G q e n = 0

/-- **Obstruction at every order.** Let the first nonzero displacement term of an exact motion appear at order
`k ≥ 1`. It is a first-order motion, and every self-stress gives it zero energy. -/
theorem leading_term {G : Graph V ε} {p : V × Fin d → K} {q : Nat → V × Fin d → K} (h : FormalMotion G p q)
    {k : Nat} (hk : 0 < k) (z : ∀ j, 0 < j → j < k → q j = fun _ => 0) :
    Motion G p (q k) ∧ ∀ w, Stress G p w → energy G w (q k) = 0 := by
  obtain ⟨h0, h⟩ := h
  have dz : ∀ (u : Fin d → K) e, dot u (diff G (fun _ => (0 : K)) e) = 0 := fun u e =>
    sum_eq_zero fun c => by unfold diff; grind
  have first : ∀ e, dot (diff G p e) (diff G (q k) e) = 0 := fun e => by
    have c := h e k hk
    unfold lenCoeff at c
    rw [rsum, show rsum k (fun j => dot (diff G (q j) e) (diff G (q (k - j)) e)) = dot (diff G p e) (diff G (q k) e) by
      rw [rsum_one (k := 0) hk fun j hj n => by rw [z j (by omega) hj, dot_comm, dz], h0]; rfl,
      Nat.sub_self, h0, dot_comm (diff G (q k) e)] at c
    grind
  refine ⟨(motion_iff G p _).2 first, fun w hw => ?_⟩
  have second : ∀ e, len2 G (q k) e = -2 * dot (diff G p e) (diff G (q (k + k)) e) := fun e => by
    have c := h e (k + k) (by omega)
    unfold lenCoeff at c
    rw [rsum_ends (k := k) hk (by omega) fun j j0 j1 n => by
      rcases Nat.lt_or_gt_of_ne n with l | l
      · rw [z j j0 l, dot_comm, dz]
      · rw [z (k + k - j) (by omega) (by omega), dz], Nat.sub_self, Nat.add_sub_cancel, h0, Nat.sub_zero,
      dot_comm (diff G (q (k + k)) e)] at c
    unfold len2; grind
  rw [energy_eq_len2, sum_congr (g := fun e => -2 * (w e * dot (diff G p e) (diff G (q (k + k)) e))) fun e => by
    rw [second]; grind, mul_sum]
  show -2 * bilin G w p (q (k + k)) = 0
  rw [bilin_stress hw]; grind

/-- **No exact motion.** Under a stabilizing prestress the leading term of every exact motion is trivial. -/
theorem formal_rigid {G : Graph V ε} {p : V × Fin d → K} {w : ε → K} (s : Stabilizes G p w)
    {q : Nat → V × Fin d → K} (h : FormalMotion G p q) {k : Nat} (hk : 0 < k)
    (z : ∀ j, 0 < j → j < k → q j = fun _ => 0) : Triv p (q k) := by
  have ⟨m, e⟩ := leading_term h hk z
  refine Classical.byContradiction fun n => ?_
  have := s.2 _ m n; have := e w s.1; grind

/-- **Pinned form.** If the pins allow no trivial motion, every exact motion that respects them is constant. -/
theorem pinned_rigid {G : Graph V ε} {p : V × Fin d → K} {w : ε → K} (s : Stabilizes G p w)
    {Pin : V × Fin d → Prop} (pins : ∀ v, Triv p v → (∀ x, Pin x → v x = 0) → ∀ x, v x = 0)
    {q : Nat → V × Fin d → K} (h : FormalMotion G p q) (fixed : ∀ j, 0 < j → ∀ x, Pin x → q j x = 0) :
    ∀ k, 0 < k → q k = fun _ => 0 := by
  intro k
  induction k using Nat.strongRecOn with
  | _ k ih =>
    intro hk
    exact funext (pins _ (formal_rigid s h hk fun j j0 jk => ih j jk j0) (fixed k hk))

/-! ### Exact elastic energy -/

/-- Elastic energy of the placement `q` relative to `p`: member `e` has prestress `w e` and stiffness `c e`. -/
def elastic (G : Graph V ε) (p : V × Fin d → K) (w c : ε → K) (q : V × Fin d → K) : K :=
  sum fun e => w e / 2 * (len2 G q e - len2 G p e) + c e / 4 * ((len2 G q e - len2 G p e) * (len2 G q e - len2 G p e))

/-- **Exact energy of a displacement.** Half the prestress energy plus the stretching energy. -/
theorem elastic_shift {G : Graph V ε} {p : V × Fin d → K} {w : ε → K} (hw : Stress G p w) (c : ε → K)
    (u : V × Fin d → K) :
    elastic G p w c (fun x => p x + u x) = energy G w u / 2 + sum fun e => c e / 4 *
      ((2 * dot (diff G p e) (diff G u e) + len2 G u e) * (2 * dot (diff G p e) (diff G u e) + len2 G u e)) := by
  unfold elastic
  rw [sum_add]
  have a : (sum fun e => w e / 2 * (len2 G (fun x => p x + u x) e - len2 G p e)) = energy G w u / 2 := by
    rw [sum_congr (g := fun e => w e * dot (diff G p e) (diff G u e) + (1 / 2) * (w e * len2 G u e)) fun e => by
      rw [len2_shift]; grind, sum_add, mul_sum]
    show bilin G w p u + _ = _
    rw [bilin_stress hw, ← energy_eq_len2]; grind
  rw [a]
  exact congrArg _ (sum_congr fun e => by rw [len2_shift]; grind)

/-- Along a first-order motion the energy is an exact quartic in the amplitude. -/
theorem elastic_flex {G : Graph V ε} {p v : V × Fin d → K} {w : ε → K} (hw : Stress G p w) (hv : Motion G p v)
    (c : ε → K) (t : K) : elastic G p w c (fun x => p x + t * v x)
      = t * t / 2 * energy G w v + t * t * (t * t) * sum fun e => c e / 4 * (len2 G v e * len2 G v e) := by
  rw [elastic_shift hw c fun x => t * v x, energy_smul, ← mul_sum]
  have h := (motion_iff G p v).1 hv
  rw [show t * t * energy G w v / 2 = t * t / 2 * energy G w v by grind]
  refine congrArg _ (sum_congr fun e => ?_)
  unfold len2; rw [diff_smul, dot_smul, h e, dot_smul, smul_dot]; grind

/-- A stabilizing prestress makes the energy rise along every flex, at every amplitude. -/
theorem elastic_rises {G : Graph V ε} {p v : V × Fin d → K} {w c : ε → K} (s : Stabilizes G p w)
    (hv : Motion G p v) (n : ¬ Triv p v) (hc : ∀ e, 0 ≤ c e) {t : K} (ht : t ≠ 0) :
    0 < elastic G p w c fun x => p x + t * v x := by
  rw [elastic_flex s.1 hv]
  have a := mul_pos (sq_pos ht) (s.2 v hv n)
  have b := mul_nonneg (mul_nonneg (sq_nonneg t) (sq_nonneg t)) (sum_nonneg
    (f := fun e => c e / 4 * (len2 G v e * len2 G v e)) fun e => mul_nonneg (by have := hc e; grind) (sq_nonneg _))
  grind

/-- **Exact range of instability.** A reversed prestress makes the energy fall below the equilibrium value for every
amplitude with `t² S < -2 energy`, where `S` is the summed stretching stiffness. Every flex has such amplitudes. -/
theorem elastic_falls {G : Graph V ε} {p v : V × Fin d → K} {w : ε → K} (s : Destabilizes G p w)
    (hv : Motion G p v) (c : ε → K) {t : K} (ht : t ≠ 0)
    (small : t * t * (sum fun e => c e * (len2 G v e * len2 G v e)) < -2 * energy G w v) :
    elastic G p w c (fun x => p x + t * v x) < 0 := by
  rw [elastic_flex s.1 hv, sum_congr (g := fun e => 1 / 4 * (c e * (len2 G v e * len2 G v e))) fun e => by grind,
    mul_sum]
  have := mul_pos (sq_pos ht) (show 0 < -2 * energy G w v - t * t * (sum fun e => c e * (len2 G v e * len2 G v e)) by grind)
  grind

end Rigid
end RigidityCollapse
