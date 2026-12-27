import ControlWaterbed.Lyapunov
/-
Cancelled modes: a system can answer every bounded input with a bounded output while its state grows without bound.
-/
namespace ControlWaterbed

section Hidden
variable {n m p r : Nat}

/-- The impulse response `C A^k B`. -/
def markov (A : Mat n n) (B : Mat n m) (C : Mat p n) (k : Nat) : Mat p m := mm C (ctrbBlock A B k)

/-- Bounded inputs give bounded outputs, starting from rest. -/
def Bibo (A : Mat n n) (B : Mat n m) (C : Mat p n) : Prop :=
  ∀ U, ∃ M, ∀ u : Nat → Vec m, (∀ k, dot (u k) (u k) ≤ U) → ∀ k, dot (mv C (traj A B u 0 k)) (mv C (traj A B u 0 k)) ≤ M

/-- `T` maps the large system onto the small one. -/
structure Reduces (T : Mat r n) (A : Mat n n) (B : Mat n m) (C : Mat p n) (A' : Mat r r) (B' : Mat r m)
    (C' : Mat p r) : Prop where
  state : mm T A = mm A' T
  input : mm T B = B'
  output : C = mm C' T

variable {T : Mat r n} {A : Mat n n} {B : Mat n m} {C : Mat p n} {A' : Mat r r} {B' : Mat r m} {C' : Mat p r}

theorem Reduces.traj (h : Reduces T A B C A' B' C') (u : Nat → Vec m) (x : Vec n) (k : Nat) :
    mv T (traj A B u x k) = ControlWaterbed.traj A' B' u (mv T x) k := by
  induction k with
  | zero => rfl
  | succ k ih =>
    rw [ControlWaterbed.traj, ControlWaterbed.traj, mv_add, ← mm_mv, ← mm_mv, h.state, h.input, mm_mv, ih]

/-- Both systems give the same outputs for all inputs. -/
theorem Reduces.outputs (h : Reduces T A B C A' B' C') (u : Nat → Vec m) (x : Vec n) (k : Nat) :
    mv C (ControlWaterbed.traj A B u x k) = mv C' (ControlWaterbed.traj A' B' u (mv T x) k) := by
  rw [h.output, mm_mv, h.traj]

theorem Reduces.iter (h : Reduces T A B C A' B' C') (x : Vec n) (k : Nat) :
    mv T (iter A x k) = ControlWaterbed.iter A' (mv T x) k := by
  induction k with
  | zero => rfl
  | succ k ih => rw [ControlWaterbed.iter, ControlWaterbed.iter, ← mm_mv, h.state, mm_mv, ih]

/-- Both systems have the same impulse response. -/
theorem Reduces.markov (h : Reduces T A B C A' B' C') (k : Nat) : markov A B C k = ControlWaterbed.markov A' B' C' k := by
  refine mat_ext fun x => ?_
  unfold ControlWaterbed.markov ctrbBlock
  rw [mm_mv, mm_mv, pow_mv, mm_mv, mm_mv, pow_mv, h.output, mm_mv, h.iter, ← h.input, mm_mv]

/-- The impulse response is what the output shows after a single unit input. -/
theorem impulse_response (A : Mat n n) (B : Mat n m) (C : Mat p n) (e : Vec m) (k : Nat) :
    mv C (ControlWaterbed.traj A B (fun j => if j = 0 then e else 0) 0 (k + 1)) = mv (ControlWaterbed.markov A B C k) e := by
  have h : ControlWaterbed.traj A B (fun j => if j = 0 then e else 0) 0 (k + 1) = ControlWaterbed.iter A (mv B e) k := by
    induction k with
    | zero => show mv A 0 + mv B e = mv B e; rw [mv_zero, zero_add]
    | succ k ih =>
      rw [ControlWaterbed.traj, ih]
      show _ + mv B 0 = _
      rw [mv_zero, add_zero]; rfl
  unfold ControlWaterbed.markov ctrbBlock
  rw [h, mm_mv, mm_mv, pow_mv]

theorem bibo_of_contracts {P : Mat n n} {q : Rat} (hP : PosDef P) (h : Contracts P A q) (h0 : 0 ≤ q) (h1 : q < 1)
    (B : Mat n m) (C : Mat p n) : Bibo A B C := by
  intro U
  obtain ⟨M, hM⟩ := bounded_input_bounded_state hP h h0 h1 B 0 (le_larger_right U 0)
  refine ⟨size C * M, fun u hu k => ?_⟩
  have h2 := hM u (fun k => Rat.le_trans (hu k) (le_larger_left U 0)) k
  exact Rat.le_trans (mv_size C _) (mul_le_left h2 (size_nonneg C))

/-- The output of the large system is bounded whenever the small one is stable. -/
theorem Reduces.bibo (h : Reduces T A B C A' B' C') {P : Mat r r} {q : Rat} (hP : PosDef P) (hq : Contracts P A' q)
    (h0 : 0 ≤ q) (h1 : q < 1) : Bibo A B C := by
  intro U
  obtain ⟨M, hM⟩ := bibo_of_contracts hP hq h0 h1 B' C' U
  refine ⟨M, fun u hu k => ?_⟩
  rw [h.outputs, mv_zero]
  exact hM u hu k

/-- One unit input can drive a mode with `lam ^ 2 > 1` beyond every bound. -/
theorem driven_growth {v : Vec n} {lam : Rat} {e : Vec m} (h1 : mv (tr A) v = lam ∙ v) (h2 : 1 < lam * lam)
    (h3 : dot v (mv B e) ≠ 0) (M : Rat) :
    ∃ k, M < dot (ControlWaterbed.traj A B (fun j => if j = 0 then e else 0) 0 k)
      (ControlWaterbed.traj A B (fun j => if j = 0 then e else 0) 0 k) := by
  have hv : v ≠ 0 := fun h => h3 (by rw [h, zero_dot])
  have hp := dot_self_pos hv
  have hb := sq_pos h3
  obtain ⟨k, hk⟩ := pow_unbounded h2 (larger M 0 * dot v v / (dot v (mv B e) * dot v (mv B e)))
  refine ⟨k + 1, ?_⟩
  have key : dot v (ControlWaterbed.traj A B (fun j => if j = 0 then e else 0) 0 (k + 1)) = lam ^ k * dot v (mv B e) := by
    clear hk
    induction k with
    | zero =>
      show dot v (mv A 0 + mv B e) = _
      rw [mv_zero, zero_add, Rat.pow_zero, Rat.one_mul]
    | succ k ih =>
      rw [ControlWaterbed.traj]
      show dot v (mv A _ + mv B 0) = _
      rw [mv_zero, add_zero, dot_mv, h1, scale_dot, ih, Rat.pow_succ]; grind
  have h4 := cauchy v (ControlWaterbed.traj A B (fun j => if j = 0 then e else 0) 0 (k + 1))
  rw [key] at h4
  rw [Rat.div_lt_iff hb, mul_pow] at hk
  have h5 := le_larger_left M 0
  apply lt_of_le_of_lt h5
  apply Rat.not_le.1
  intro h6
  have h7 := mul_le_left h6 (Rat.le_of_lt hp)
  grind

/-- **Bounded outputs do not imply internal stability.** If the outputs factor through a stable smaller system and
some mode with `lam ^ 2 > 1` is lost on the way, the outputs stay bounded for all bounded inputs, while from the
state `w` the system grows without bound and shows nothing. -/
theorem cancellation (h : Reduces T A B C A' B' C') {P : Mat r r} {q : Rat} (hP : PosDef P) (hq : Contracts P A' q)
    (h0 : 0 ≤ q) (h1 : q < 1) {w : Vec n} {lam : Rat} (hw : w ≠ 0) (hA : mv A w = lam ∙ w) (hT : mv T w = 0)
    (hl : 1 < lam * lam) :
    Bibo A B C ∧ ¬ Stable A ∧ (∀ k, mv C (ControlWaterbed.iter A w k) = 0) ∧
      ∀ M, ∃ k, M < dot (ControlWaterbed.iter A w k) (ControlWaterbed.iter A w k) := by
  have hg := eigen_unbounded hw hA hl
  refine ⟨h.bibo hP hq h0 h1, fun hs => ?_, unseen_eigen hA (by rw [h.output, mm_mv, hT, mv_zero]), hg⟩
  refine not_tends_zero (c := 1) (by decide) (fun N => ?_) (hs w).dot_self
  obtain ⟨k, hk⟩ := pow_unbounded hl (1 / dot w w)
  have hp := dot_self_pos hw
  refine ⟨N + k, by omega, ?_⟩
  rw [iter_eigen hA, dot_scale, scale_dot]
  rw [Rat.div_lt_iff hp, mul_pow] at hk
  have h2 := one_le_pow (Rat.le_of_lt hl) N
  rw [mul_pow] at h2
  rw [pow_add]
  have h3 := mul_le_right h2 (show 0 ≤ lam ^ k * lam ^ k * dot w w by grind)
  grind

end Hidden

end ControlWaterbed
