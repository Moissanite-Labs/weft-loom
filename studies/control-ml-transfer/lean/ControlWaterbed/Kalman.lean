import ControlWaterbed.LinAlg
/-
Linear systems `x (k+1) = A x k + B u k`, `y k = C x k`: what inputs can reach, what outputs can see, the duality
of the two questions, and directions that no input can touch.
-/
namespace ControlWaterbed

/-! ### Sums of vectors -/

/-- `f 0 + ... + f (N-1)` for vectors. -/
def vsum {n : Nat} (f : Nat → Vec n) (N : Nat) : Vec n := fun i => psum (fun k => f k i) N

section VSum
variable {m n : Nat}

theorem vsum_succ (f : Nat → Vec n) (N : Nat) : vsum f (N + 1) = vsum f N + f N := rfl

theorem vsum_head (f : Nat → Vec n) (N : Nat) : vsum f (N + 1) = f 0 + vsum (fun k => f (k + 1)) N :=
  funext fun i => psum_head (fun k => f k i) N

theorem vsum_congr {f g : Nat → Vec n} {N : Nat} (h : ∀ k, k < N → f k = g k) : vsum f N = vsum g N :=
  funext fun i => psum_congr fun k hk => by rw [h k hk]

theorem dot_vsum (y : Vec n) (f : Nat → Vec n) (N : Nat) : dot y (vsum f N) = psum (fun k => dot y (f k)) N := by
  induction N with
  | zero => exact dot_zero y
  | succ N ih => rw [vsum_succ, dot_add, ih]; rfl

theorem mv_vsum (A : Mat m n) (f : Nat → Vec n) (N : Nat) : mv A (vsum f N) = vsum (fun k => mv A (f k)) N :=
  funext fun i => dot_vsum (A i) f N

theorem vsum_sub (f g : Nat → Vec n) (N : Nat) : vsum (fun k => f k - g k) N = vsum f N - vsum g N :=
  funext fun i => psum_sub (fun k => f k i) (fun k => g k i) N

end VSum

/-! ### Trajectories and the two Kalman matrices -/

section Kalman
variable {n m p : Nat}

/-- The state after `k` steps, started in `x` and driven by `u`. -/
def traj (A : Mat n n) (B : Mat n m) (u : Nat → Vec m) (x : Vec n) : Nat → Vec n
  | 0 => x
  | k + 1 => mv A (traj A B u x k) + mv B (u k)

/-- `B w 0 + A B w 1 + ... + A^(N-1) B w (N-1)`. -/
def reach (A : Mat n n) (B : Mat n m) (w : Nat → Vec m) (N : Nat) : Vec n :=
  vsum (fun k => iter A (mv B (w k)) k) N

/-- The state is the free motion plus the filtered inputs. -/
theorem traj_eq (A : Mat n n) (B : Mat n m) (u : Nat → Vec m) (x : Vec n) (N : Nat) :
    traj A B u x N = iter A x N + reach A B (fun k => u (N - 1 - k)) N := by
  induction N with
  | zero => exact (add_zero x).symm
  | succ N ih =>
    have h1 : reach A B (fun k => u (N + 1 - 1 - k)) (N + 1)
        = mv B (u N) + mv A (reach A B (fun k => u (N - 1 - k)) N) := by
      unfold reach
      rw [vsum_head, mv_vsum]
      congr 1
      refine vsum_congr fun k _ => ?_
      have : N + 1 - 1 - (k + 1) = N - 1 - k := by omega
      show iter A (mv B (u (N + 1 - 1 - (k + 1)))) (k + 1) = _
      rw [this]; rfl
    rw [h1, traj, ih, mv_add]
    funext i; simp only [add_at, iter]; grind

/-- The difference of two motions with the same start does not see the start. -/
theorem traj_sub (A : Mat n n) (B : Mat n m) (u v : Nat → Vec m) (x : Vec n) (N : Nat) :
    traj A B u x N - traj A B v x N = traj A B (fun k => u k - v k) 0 N := by
  induction N with
  | zero => exact sub_self x
  | succ N ih =>
    simp only [traj, mv_sub, ← ih]
    funext i; simp only [sub_at, add_at]; grind

/-- Block `k` of the controllability matrix: `A^k B`. -/
def ctrbBlock (A : Mat n n) (B : Mat n m) (k : Nat) : Mat n m := mm (pow A k) B

/-- Block `k` of the observability matrix: `C A^k`. -/
def obsvBlock (C : Mat p n) (A : Mat n n) (k : Nat) : Mat p n := mm C (pow A k)

/-- Column number inside a block. -/
def inner {N m : Nat} (j : Fin (N * m)) : Fin m :=
  ⟨j.val % m, Nat.mod_lt _ (Nat.pos_of_ne_zero fun h => by have := j.isLt; subst h; simp at this)⟩

/-- The controllability matrix `[B, A B, ..., A^(N-1) B]`. -/
def ctrb (A : Mat n n) (B : Mat n m) (N : Nat) : Mat n (N * m) := fun i j => ctrbBlock A B (j.val / m) i (inner j)

/-- The observability matrix with the rows of `C, C A, ..., C A^(N-1)`. -/
def obsv (C : Mat p n) (A : Mat n n) (N : Nat) : Mat (N * p) n := fun i j => obsvBlock C A (i.val / p) (inner i) j

/-- Full row rank: the columns reach every vector. -/
def FullRowRank {a b : Nat} (M : Mat a b) : Prop := ∀ y, ∃ x, mv M x = y

/-- Full column rank: only the zero vector is sent to zero. -/
def FullColRank {a b : Nat} (M : Mat a b) : Prop := ∀ x, mv M x = 0 → x = 0

/-- **Duality, blocks.** `(A^k B)ᵀ = Bᵀ (Aᵀ)^k`. -/
theorem duality_block (A : Mat n n) (B : Mat n m) (k : Nat) : tr (ctrbBlock A B k) = obsvBlock (tr B) (tr A) k := by
  unfold ctrbBlock obsvBlock; rw [tr_mm, tr_pow]

/-- **Duality, whole matrices.** The transposed controllability matrix of `(A, B)` is the observability matrix of
`(Bᵀ, Aᵀ)`. -/
theorem duality_transpose (A : Mat n n) (B : Mat n m) (N : Nat) : tr (ctrb A B N) = obsv (tr B) (tr A) N := by
  funext j i
  show tr (ctrbBlock A B (j.val / m)) (inner j) i = _
  rw [duality_block]; rfl

theorem rowRank_iff_transpose {a b : Nat} (M : Mat a b) : FullRowRank M ↔ FullColRank (tr M) := by
  constructor
  · intro h y hy
    obtain ⟨x, hx⟩ := h y
    apply eq_zero_of_dot_self
    have : dot y (mv M x) = 0 := by rw [dot_mv, hy, zero_dot]
    rwa [hx] at this
  · intro h b
    exact (solvable_iff M b).2 fun y hy => by rw [h y hy, zero_dot]

/-- **Kalman duality.** -/
theorem kalman_duality (A : Mat n n) (B : Mat n m) (N : Nat) :
    FullRowRank (ctrb A B N) ↔ FullColRank (obsv (tr B) (tr A) N) := by
  rw [rowRank_iff_transpose, duality_transpose]

/-! ### Stacked sums -/

/-- A vector as a sequence that continues with zeros. -/
def ext {n : Nat} (f : Vec n) (k : Nat) : Rat := if h : k < n then f ⟨k, h⟩ else 0

theorem sum_eq_psum {n : Nat} (f : Vec n) : sum f = psum (ext f) n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [psum_head]
    show f 0 + sum (fun i => f i.succ) = _
    rw [ih fun i => f i.succ]
    congr 1
    refine psum_congr fun k hk => ?_
    simp only [ext, dite_eq_left hk, dite_eq_left (Nat.succ_lt_succ hk)]; rfl

theorem psum_blocks (f : Nat → Rat) (N m : Nat) :
    psum f (N * m) = psum (fun k => psum (fun j => f (k * m + j)) m) N := by
  induction N with
  | zero => rw [Nat.zero_mul]; rfl
  | succ N ih => rw [Nat.succ_mul, psum_split, ih]; rfl

/-- Inputs stacked into one vector. -/
def stack (w : Nat → Vec m) (N : Nat) : Vec (N * m) := fun j => w (j.val / m) (inner j)

/-- The inputs of a stacked vector. -/
def unstack {N : Nat} (x : Vec (N * m)) (k : Nat) : Vec m := fun j => ext x (k * m + j.val)

theorem stack_unstack {N : Nat} (x : Vec (N * m)) : stack (unstack x) N = x := by
  funext j
  show ext x (j.val / m * m + j.val % m) = x j
  rw [Nat.div_add_mod', ext, dite_eq_left j.isLt]

/-- The controllability matrix applied to stacked inputs. -/
theorem ctrb_stack (A : Mat n n) (B : Mat n m) (w : Nat → Vec m) (N : Nat) :
    mv (ctrb A B N) (stack w N) = reach A B w N := by
  funext i
  show sum (fun j => ctrb A B N i j * stack w N j) = psum (fun k => iter A (mv B (w k)) k i) N
  rw [sum_eq_psum, psum_blocks]
  refine psum_congr fun k hk => ?_
  rw [← pow_mv, ← mm_mv]
  show _ = sum fun j => ctrbBlock A B k i j * w k j
  rw [sum_eq_psum]
  refine psum_congr fun j hj => ?_
  have h1 : k * m + j < N * m := by
    have := Nat.mul_le_mul_right m (show k + 1 ≤ N from hk)
    rw [Nat.succ_mul] at this; omega
  have h2 : (k * m + j) / m = k := by
    rw [Nat.mul_comm, Nat.mul_add_div (by omega), Nat.div_eq_of_lt hj]; rfl
  have h3 : (k * m + j) % m = j := by rw [Nat.mul_comm, Nat.mul_add_mod, Nat.mod_eq_of_lt hj]
  simp only [ext, dite_eq_left h1, dite_eq_left hj, ctrb, stack, inner, h2, h3]

/-! ### Reachability -/

/-- A direction `v` that the inputs never touch during `N` steps. -/
def Hidden (A : Mat n n) (B : Mat n m) (N : Nat) (v : Vec n) : Prop :=
  ∀ k, k < N → mv (tr B) (iter (tr A) v k) = 0

theorem dot_reach (A : Mat n n) (B : Mat n m) (w : Nat → Vec m) (N : Nat) (v : Vec n) :
    dot v (reach A B w N) = psum (fun k => dot (mv (tr B) (iter (tr A) v k)) (w k)) N := by
  unfold reach
  rw [dot_vsum]
  exact psum_congr fun k _ => by rw [dot_iter, dot_mv]

theorem hidden_iff_kernel (A : Mat n n) (B : Mat n m) (N : Nat) (v : Vec n) :
    mv (tr (ctrb A B N)) v = 0 ↔ Hidden A B N v := by
  constructor
  · intro h k hk
    apply eq_zero_of_dot_self
    let w : Nat → Vec m := fun j => if j = k then mv (tr B) (iter (tr A) v k) else 0
    have h1 : dot v (reach A B w N) = 0 := by rw [← ctrb_stack, dot_mv, h, zero_dot]
    rw [dot_reach] at h1
    have h2 := term_le_psum (n := N) (k := k) (f := fun j => dot (mv (tr B) (iter (tr A) v j)) (w j))
      (fun j _ => by
        by_cases e : j = k
        · subst e; simp only [w, ite_eq_left]; exact dot_self_nonneg _
        · simp only [w, ite_eq_right e, dot_zero]; exact Rat.le_refl) hk
    rw [h1] at h2
    have h3 := dot_self_nonneg (mv (tr B) (iter (tr A) v k))
    simp only [w, ite_eq_left] at h2
    grind
  · intro h
    apply eq_zero_of_dot_self
    have key : ∀ z : Vec (N * m), dot (mv (tr (ctrb A B N)) v) (stack (unstack z) N) = 0 := by
      intro z
      rw [← dot_mv, ctrb_stack, dot_reach, psum_congr fun k hk => by rw [h k hk, zero_dot], psum_const]
      grind
    have h1 := key (mv (tr (ctrb A B N)) v)
    rwa [stack_unstack] at h1

theorem reach_iff_stack (A : Mat n n) (B : Mat n m) (N : Nat) (x : Vec n) :
    (∃ u, traj A B u 0 N = x) ↔ ∃ z, mv (ctrb A B N) z = x := by
  constructor
  · rintro ⟨u, rfl⟩
    exact ⟨stack (fun k => u (N - 1 - k)) N, by rw [ctrb_stack, traj_eq, iter_zero, zero_add]⟩
  · rintro ⟨z, rfl⟩
    refine ⟨fun k => unstack z (N - 1 - k), ?_⟩
    rw [traj_eq, iter_zero, zero_add]
    conv => rhs; rw [← stack_unstack z, ctrb_stack]
    exact vsum_congr fun k hk => by
      have : N - 1 - (N - 1 - k) = k := by omega
      simp only [this]

/-- **What inputs can reach.** From rest, `x` is reachable in `N` steps iff no hidden direction sees it. -/
theorem reachable_iff (A : Mat n n) (B : Mat n m) (N : Nat) (x : Vec n) :
    (∃ u, traj A B u 0 N = x) ↔ ∀ v, Hidden A B N v → dot v x = 0 := by
  rw [reach_iff_stack, solvable_iff]
  exact forall_congr' fun v => by rw [hidden_iff_kernel]

/-- A direction hidden for `n` steps is hidden forever. -/
theorem hidden_stops {A : Mat n n} {B : Mat n m} {v : Vec n} (h : Hidden A B n v) (N : Nat) : Hidden A B N v := by
  intro k _
  funext j
  exact krylov_stops (tr A) (tr B j) v (fun k hk => congrFun (h k hk) j) k

/-- **`n` steps are enough.** What `N` steps reach from rest, `n` steps reach. -/
theorem reach_stops {A : Mat n n} {B : Mat n m} {N : Nat} {x : Vec n} (h : ∃ u, traj A B u 0 N = x) :
    ∃ u, traj A B u 0 n = x :=
  (reachable_iff A B n x).2 fun v hv => (reachable_iff A B N x).1 h v (hidden_stops hv N)

/-- Every state can be steered into every other one within `n` steps. -/
def Controllable (A : Mat n n) (B : Mat n m) : Prop := ∀ x y, ∃ u, traj A B u x n = y

/-- **Kalman's rank condition for control.** -/
theorem controllable_iff (A : Mat n n) (B : Mat n m) : Controllable A B ↔ FullRowRank (ctrb A B n) := by
  constructor
  · intro h y
    exact (reach_iff_stack A B n y).1 (h 0 y)
  · intro h x y
    obtain ⟨u, hu⟩ := (reach_iff_stack A B n (y - iter A x n)).2 (h _)
    refine ⟨u, ?_⟩
    rw [traj_eq, iter_zero, zero_add] at hu
    rw [traj_eq, hu]
    funext i; simp only [add_at, sub_at]; grind

theorem controllable_iff_hidden (A : Mat n n) (B : Mat n m) :
    Controllable A B ↔ ∀ v, Hidden A B n v → v = 0 := by
  rw [controllable_iff, rowRank_iff_transpose]
  exact forall_congr' fun v => by rw [hidden_iff_kernel]

/-! ### Observability -/

/-- **What outputs cannot see.** The kernel of the observability matrix. -/
theorem obsv_kernel (C : Mat p n) (A : Mat n n) (N : Nat) (x : Vec n) :
    mv (obsv C A N) x = 0 ↔ ∀ k, k < N → mv C (iter A x k) = 0 := by
  have h := hidden_iff_kernel (tr A) (tr C) N x
  rwa [duality_transpose] at h

/-- Outputs that agree for `n` steps agree forever. -/
theorem unseen_stops {C : Mat p n} {A : Mat n n} {x : Vec n} (h : ∀ k, k < n → mv C (iter A x k) = 0) (k : Nat) :
    mv C (iter A x k) = 0 := by
  funext j
  exact krylov_stops A (C j) x (fun k hk => congrFun (h k hk) j) k

/-- Two starting states with equal outputs under some common input are equal. -/
def Observable (C : Mat p n) (A : Mat n n) : Prop :=
  ∀ x y, (∀ k, mv C (iter A x k) = mv C (iter A y k)) → x = y

/-- **Kalman's rank condition for observation.** -/
theorem observable_iff (C : Mat p n) (A : Mat n n) : Observable C A ↔ FullColRank (obsv C A n) := by
  constructor
  · intro h x hx
    refine h x 0 fun k => ?_
    rw [iter_zero, mv_zero]
    exact unseen_stops ((obsv_kernel C A n x).1 hx) k
  · intro h x y hxy
    have h1 : x - y = 0 := h _ ((obsv_kernel C A n _).2 fun k _ => by
      have e : x - y = (1 : Rat) ∙ x + (-1 : Rat) ∙ y := by
        funext i; simp only [sub_at, add_at, scale_at]; grind
      rw [e, iter_linear, mv_add, mv_scale, mv_scale, hxy k]
      funext i; simp only [add_at, scale_at, zero_at]; grind)
    funext i
    have := congrFun h1 i
    simp only [sub_at, zero_at] at this
    grind

/-- **Duality of the two questions.** `(A, B)` can be steered iff `(Bᵀ, Aᵀ)` can be observed. -/
theorem controllable_iff_dual (A : Mat n n) (B : Mat n m) : Controllable A B ↔ Observable (tr B) (tr A) := by
  rw [controllable_iff, observable_iff, kalman_duality]

/-- Inputs do not help to tell two states apart: the outputs differ by the free motion of the difference. -/
theorem output_difference (A : Mat n n) (B : Mat n m) (C : Mat p n) (u : Nat → Vec m) (x y : Vec n) (k : Nat) :
    mv C (traj A B u x k) - mv C (traj A B u y k) = mv C (iter A x k) - mv C (iter A y k) := by
  simp only [traj_eq, mv_add]
  funext i; simp only [add_at, sub_at]; grind

/-! ### Directions that no input can touch -/

theorem iter_eigen {A : Mat n n} {w : Vec n} {lam : Rat} (h : mv A w = lam ∙ w) (k : Nat) :
    iter A w k = lam ^ k ∙ w := by
  induction k with
  | zero => funext i; simp only [iter, scale_at, Rat.pow_zero]; grind
  | succ k ih =>
    rw [iter, ih, mv_scale, h]
    funext i; simp only [scale_at, Rat.pow_succ]; grind

/-- **The Hautus obstruction.** Along a left eigenvector that `B` misses, the state follows `lam ^ k` whatever the
inputs are. -/
theorem hautus_invariant {A : Mat n n} {B : Mat n m} {v : Vec n} {lam : Rat} (h1 : mv (tr A) v = lam ∙ v)
    (h2 : mv (tr B) v = 0) (u : Nat → Vec m) (x : Vec n) (k : Nat) :
    dot v (traj A B u x k) = lam ^ k * dot v x := by
  induction k with
  | zero => rw [Rat.pow_zero, Rat.one_mul]; rfl
  | succ k ih =>
    rw [traj, dot_add, dot_mv, dot_mv v B, h1, h2, scale_dot, zero_dot, ih, Rat.pow_succ]; grind

/-- Such a direction destroys controllability. -/
theorem hautus_uncontrollable {A : Mat n n} {B : Mat n m} {v : Vec n} {lam : Rat} (h0 : v ≠ 0)
    (h1 : mv (tr A) v = lam ∙ v) (h2 : mv (tr B) v = 0) : ¬ Controllable A B := by
  intro h
  obtain ⟨u, hu⟩ := h 0 v
  have h3 := hautus_invariant h1 h2 u 0 n
  rw [hu, dot_zero] at h3
  exact h0 (eq_zero_of_dot_self (by grind))

/-- An eigenvector that the outputs miss stays invisible. -/
theorem unseen_eigen {A : Mat n n} {C : Mat p n} {w : Vec n} {lam : Rat} (h1 : mv A w = lam ∙ w) (h2 : mv C w = 0)
    (k : Nat) : mv C (iter A w k) = 0 := by
  rw [iter_eigen h1, mv_scale, h2, scale_zero]

/-- With `lam ^ 2 > 1` the free motion of an eigenvector leaves every ball. -/
theorem eigen_unbounded {A : Mat n n} {w : Vec n} {lam : Rat} (h0 : w ≠ 0) (h1 : mv A w = lam ∙ w)
    (h2 : 1 < lam * lam) (M : Rat) : ∃ k, M < dot (iter A w k) (iter A w k) := by
  have hp := dot_self_pos h0
  obtain ⟨k, hk⟩ := pow_unbounded h2 (M / dot w w)
  refine ⟨k, ?_⟩
  rw [iter_eigen h1, dot_scale, scale_dot]
  rw [Rat.div_lt_iff hp, mul_pow] at hk
  grind

/-- Steering to the origin is weaker than reaching everything, but for injective `A` the two agree. -/
theorem controllable_of_null {A : Mat n n} {B : Mat n m} (hA : ∀ x, mv A x = 0 → x = 0)
    (h : ∀ x, ∃ u, traj A B u x n = 0) : Controllable A B := by
  rw [controllable_iff_hidden]
  intro v hv
  have hinj : ∀ k x, iter A x k = 0 → x = 0 := by
    intro k
    induction k with
    | zero => exact fun x hx => hx
    | succ k ih => exact fun x hx => ih x (hA _ hx)
  obtain ⟨y, hy⟩ := onto_of_injective (M := pow A n) (fun x hx => hinj n x (by rwa [pow_mv] at hx)) v
  obtain ⟨u, hu⟩ := h y
  rw [traj_eq] at hu
  have h1 : dot v (iter A y n) + dot v (reach A B (fun k => u (n - 1 - k)) n) = 0 := by
    rw [← dot_add, hu, dot_zero]
  have h2 : dot v (reach A B (fun k => u (n - 1 - k)) n) = 0 := by
    rw [dot_reach, psum_congr fun k hk => by rw [hv k hk, zero_dot], psum_const]; grind
  rw [h2, ← pow_mv, hy] at h1
  exact eq_zero_of_dot_self (by grind)

end Kalman

end ControlWaterbed
