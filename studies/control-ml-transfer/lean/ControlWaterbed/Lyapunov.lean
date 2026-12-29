import ControlWaterbed.Stein
import ControlWaterbed.Kalman
/-
The discrete Lyapunov theorem: exact contraction factors, the converse, the version with a semidefinite loss, and
systems with inputs.
-/
namespace ControlWaterbed

/-- Every free motion tends to zero. -/
def Stable {n : Nat} (A : Mat n n) : Prop := ∀ x, Vanishes (iter A x)

/-- `V(A x) <= r V(x)` for the form `V` of `P`. -/
def Contracts {n : Nat} (P A : Mat n n) (r : Rat) : Prop := ∀ x, quad P (mv A x) ≤ r * quad P x

/-- The Stein equation `Aᵀ P A - P = -Q`. -/
def SteinEq {n : Nat} (A P Q : Mat n n) : Prop := mm (mm (tr A) P) A - P = -Q

section Discrete
variable {n m : Nat}

theorem quad_neg_mat (P : Mat n n) (x : Vec n) : quad (-P) x = -quad P x := by
  have h : (-P : Mat n n) = (0 : Mat n n) - P := by funext i j; simp only [neg_at, sub_at, zero_at]; grind
  have h0 : mv (0 : Mat n n) x = 0 := funext fun i => zero_dot x
  rw [h, quad_sub_mat]
  unfold quad; rw [h0, dot_zero]; grind

theorem SteinEq.drop {A P Q : Mat n n} (h : SteinEq A P Q) (x : Vec n) :
    quad P (mv A x) = quad P x - quad Q x := by
  have h1 := quad_neg_mat Q x
  rw [← h, quad_sub_mat, quad_congruence] at h1
  grind

theorem contracts_iter {A P : Mat n n} {r : Rat} (h : Contracts P A r) (hr : 0 ≤ r) (x : Vec n) (k : Nat) :
    quad P (iter A x k) ≤ r ^ k * quad P x := by
  induction k with
  | zero => rw [Rat.pow_zero, Rat.one_mul]; exact Rat.le_refl
  | succ k ih =>
    have h1 := h (iter A x k)
    have h2 := mul_le_left ih hr
    rw [iter, Rat.pow_succ]; grind

/-- A sequence whose energy tends to zero tends to zero. -/
theorem vanishes_of_quad {P : Mat n n} (hP : PosDef P) {x : Nat → Vec n} (h : Tends (fun k => quad P (x k)) 0) :
    Vanishes x := by
  obtain ⟨c, hc, h1⟩ := hP.coercive
  have h2 := h.mul_const (1 / c)
  have e : 1 / c * 0 = 0 := by grind
  rw [e] at h2
  refine vanishes_of_sq h2 fun k => ?_
  have h3 := mul_le_left (h1 (x k)) (Rat.le_of_lt (div_pos (show (0 : Rat) < 1 by decide) hc))
  have h4 : 1 / c * (c * dot (x k) (x k)) = dot (x k) (x k) := by grind
  rw [h4] at h3; exact h3

theorem quad_tends_zero (P : Mat n n) {x : Nat → Vec n} (hP : PosSemi P) (h : Vanishes x) :
    Tends (fun k => quad P (x k)) 0 := by
  have h1 := h.dot_self.mul_const (size P + 1)
  have e : (size P + 1) * 0 = 0 := by grind
  rw [e] at h1
  exact tends_of_abs_le h1 fun k => by
    have h2 := hP (x k)
    have h3 := quad_le P (x k)
    exact ⟨by grind, h3⟩

theorem stable_of_contracts {A P : Mat n n} {r : Rat} (hP : PosDef P) (h : Contracts P A r) (h0 : 0 ≤ r)
    (h1 : r < 1) : Stable A := by
  intro x
  apply vanishes_of_quad hP
  exact tends_of_abs_le (tends_geometric (c := quad P x) h0 h1) fun k => by
    have h2 := contracts_iter h h0 x k
    have h3 := hP.semi (iter A x k)
    exact ⟨by grind, by grind⟩

/-- **Exact contraction factor.** A Stein equation with positive definite `P` and `Q` gives one factor
`1 - a < 1` for all states. -/
theorem stein_contracts {A P Q : Mat n n} (hP : PosDef P) (hQ : PosDef Q) (h : SteinEq A P Q) :
    ∃ a, 0 < a ∧ a ≤ 1 ∧ Contracts P A (1 - a) := by
  obtain ⟨c, hc, h1⟩ := hQ.coercive
  have hs := size_nonneg P
  have hd : 0 < size P + 1 := by grind
  refine ⟨smaller (c / (size P + 1)) 1, smaller_pos (div_pos hc hd) (by decide), smaller_le_right _ _, fun x => ?_⟩
  rw [h.drop]
  have h2 := h1 x
  have h3 := quad_le P x
  have h4 := hP.semi x
  have h5 := mul_le_right (smaller_le_left (c / (size P + 1)) 1) h4
  have h6 := mul_le_left h3 (Rat.le_of_lt (div_pos hc hd))
  have h7 : c / (size P + 1) * ((size P + 1) * dot x x) = c * dot x x := by grind
  rw [h7] at h6
  grind

theorem stein_stable {A P Q : Mat n n} (hP : PosDef P) (hQ : PosDef Q) (h : SteinEq A P Q) : Stable A := by
  obtain ⟨a, h0, h1, h2⟩ := stein_contracts hP hQ h
  exact stable_of_contracts hP h2 (by grind) (by grind)

/-! ### The converse -/

theorem size_columns (A : Mat m n) : size A = sum fun j => dot (mv A fun i => one n i j) (mv A fun i => one n i j) := by
  have h : ∀ j i, mv A (fun k => one n k j) i = A i j := fun j i => congrFun (congrFun (mm_one A) i) j
  unfold size dot
  simp only [h]
  exact sum_comm _

theorem stable_size {A : Mat n n} (h : Stable A) : Tends (fun k => size (pow A k)) 0 := by
  have h1 := tends_sum (x := fun k j => dot (iter A (fun i => one n i j) k) (iter A (fun i => one n i j) k))
    (c := fun _ => 0) fun j => (h fun i => one n i j).dot_self
  rw [sum_zero] at h1
  exact h1.congr fun k => by rw [size_columns]; exact sum_congr fun j => by rw [pow_mv]

/-- `1 + Aᵀ A + ... + (Aᵀ)^(N-1) A^(N-1)`. -/
def energyMat (A : Mat n n) : Nat → Mat n n
  | 0 => 0
  | N + 1 => energyMat A N + mm (tr (pow A N)) (pow A N)

theorem quad_energyMat (A : Mat n n) (N : Nat) (x : Vec n) :
    quad (energyMat A N) x = psum (fun k => dot (iter A x k) (iter A x k)) N := by
  induction N with
  | zero =>
    show dot x (mv (0 : Mat n n) x) = 0
    have h0 : mv (0 : Mat n n) x = 0 := funext fun i => zero_dot x
    rw [h0, dot_zero]
  | succ N ih =>
    rw [energyMat, quad_add_mat, ih, psum]
    congr 1
    unfold quad
    rw [mm_mv, dot_mv, tr_tr, pow_mv]

/-- **Every stable rational system has a rational certificate.** -/
theorem converse_stein {A : Mat n n} (h : Stable A) : ∃ P Q, PosDef P ∧ PosDef Q ∧ SteinEq A P Q := by
  obtain ⟨N, hN⟩ := stable_size h (1 / 2) (by grind)
  have h1 := (hN (N + 1) (by omega)).2
  have hd : ∀ x, quad (energyMat A (N + 1)) (mv A x)
      = quad (energyMat A (N + 1)) x - dot x x + dot (iter A x (N + 1)) (iter A x (N + 1)) := by
    intro x
    rw [quad_energyMat, quad_energyMat]
    have e1 := psum_head (fun k => dot (iter A x k) (iter A x k)) (N + 1)
    have e2 : psum (fun k => dot (iter A (mv A x) k) (iter A (mv A x) k)) (N + 1)
        = psum (fun k => dot (iter A x (k + 1)) (iter A x (k + 1))) (N + 1) :=
      psum_congr fun k _ => by rw [mv_iter]; rfl
    rw [e2]
    rw [psum] at e1
    have e3 : dot (iter A x 0) (iter A x 0) = dot x x := rfl
    grind
  refine ⟨energyMat A (N + 1), energyMat A (N + 1) - mm (mm (tr A) (energyMat A (N + 1))) A, fun x hx => ?_,
    fun x hx => ?_, ?_⟩
  · rw [quad_energyMat, psum_head]
    have h2 := dot_self_pos hx
    have h3 := psum_nonneg (f := fun k => dot (iter A x (k + 1)) (iter A x (k + 1))) (n := N)
      fun k _ => dot_self_nonneg _
    have e3 : dot (iter A x 0) (iter A x 0) = dot x x := rfl
    grind
  · rw [quad_sub_mat, quad_congruence, hd]
    have h2 := dot_self_pos hx
    have h3 := mv_size (pow A (N + 1)) x
    rw [pow_mv] at h3
    have h4 := Rat.mul_lt_mul_of_pos_right h1 h2
    grind
  · funext i j; simp only [sub_at, neg_at]; grind

/-- **The discrete Lyapunov theorem.** -/
theorem stable_iff_stein (A : Mat n n) : Stable A ↔ ∃ P Q, PosDef P ∧ PosDef Q ∧ SteinEq A P Q :=
  ⟨converse_stein, fun ⟨_, _, hP, hQ, h⟩ => stein_stable hP hQ h⟩

/-! ### A loss that is only semidefinite -/

theorem quad_drop_outputs {p : Nat} {A P : Mat n n} {C : Mat p n}
    (h : ∀ x, quad P (mv A x) = quad P x - dot (mv C x) (mv C x)) (x : Vec n) (N : Nat) :
    quad P (iter A x N) = quad P x - psum (fun k => dot (mv C (iter A x k)) (mv C (iter A x k))) N := by
  induction N with
  | zero => simp only [psum, iter]; grind
  | succ N ih => rw [iter, h, ih, psum]; grind

/-- **A semidefinite loss is enough when it is observable.** If the energy drops by `|C x|^2` and no nonzero state
keeps `C x` at zero for `n` steps, all motions tend to zero. -/
theorem stable_of_observable {p : Nat} {A P : Mat n n} {C : Mat p n} (hP : PosDef P)
    (h : ∀ x, quad P (mv A x) = quad P x - dot (mv C x) (mv C x))
    (hC : ∀ x, (∀ k, k < n → mv C (iter A x k) = 0) → x = 0) : Stable A := by
  -- over n steps the loss is positive definite
  let L : Mat n n := P - mm (mm (tr (pow A n)) P) (pow A n)
  have hL : ∀ x, quad L x = psum (fun k => dot (mv C (iter A x k)) (mv C (iter A x k))) n := by
    intro x
    show quad (P - mm (mm (tr (pow A n)) P) (pow A n)) x = _
    rw [quad_sub_mat, quad_congruence, pow_mv, quad_drop_outputs h]; grind
  have hLpos : PosDef L := by
    intro x hx
    rw [hL]
    have h0 := psum_nonneg (f := fun k => dot (mv C (iter A x k)) (mv C (iter A x k))) (n := n)
      fun k _ => dot_self_nonneg _
    have h1 : psum (fun k => dot (mv C (iter A x k)) (mv C (iter A x k))) n ≠ 0 := by
      intro e
      refine hx (hC x fun k hk => eq_zero_of_dot_self ?_)
      have h2 := term_le_psum (f := fun k => dot (mv C (iter A x k)) (mv C (iter A x k))) (n := n)
        (fun j _ => dot_self_nonneg _) hk
      have h3 := dot_self_nonneg (mv C (iter A x k))
      grind
    grind
  obtain ⟨a, h0, h1, h2⟩ := stein_contracts (A := pow A n) hP hLpos (by
    funext i j
    show mm (mm (tr (pow A n)) P) (pow A n) i j - P i j = -(P i j - mm (mm (tr (pow A n)) P) (pow A n) i j)
    grind)
  -- the energy never grows and shrinks by a fixed factor every n steps
  have mono : ∀ x k, quad P (iter A x k) ≤ quad P x := by
    intro x k
    rw [quad_drop_outputs h]
    have := psum_nonneg (f := fun k => dot (mv C (iter A x k)) (mv C (iter A x k))) (n := k) fun k _ => dot_self_nonneg _
    grind
  have blocks : ∀ x j, quad P (iter A x (j * n)) ≤ (1 - a) ^ j * quad P x := by
    intro x j
    have h3 := contracts_iter h2 (by grind) x j
    have e : ∀ j, iter (pow A n) x j = iter A x (j * n) := by
      intro j
      induction j with
      | zero => rw [Nat.zero_mul]; rfl
      | succ j ih => rw [iter, ih, pow_mv, Nat.succ_mul, iter_add]
    rwa [e] at h3
  intro x
  apply vanishes_of_quad hP
  intro e he
  obtain ⟨N, hN⟩ := tends_geometric (c := quad P x) (a := 1 - a) (by grind) (by grind) e he
  refine ⟨N * n, fun k hk => ?_⟩
  obtain ⟨j, rfl⟩ := Nat.exists_eq_add_of_le hk
  have h3 := (hN N (Nat.le_refl N)).2
  have h4 := blocks x N
  have h5 := mono (iter A x (N * n)) j
  rw [← iter_add] at h5
  have h6 := hP.semi (iter A x (N * n + j))
  clear hN mono blocks hk
  exact ⟨by grind, by grind⟩

/-! ### Systems with inputs -/

/-- One step with an input: `V(A x + b) <= s V(x) + c V(b)` with `s < 1`. -/
theorem forced_step {A P : Mat n n} {r : Rat} (hP : PosDef P) (h : Contracts P A r) (h0 : 0 ≤ r) (h1 : r < 1) :
    ∃ s c, 0 ≤ s ∧ s < 1 ∧ 0 ≤ c ∧ ∀ x b, quad P (mv A x + b) ≤ s * quad P x + c * quad P b := by
  have ht : 0 < (1 - r) / 2 := by grind
  have h2 := Rat.mul_pos (a := 1 - r) (b := 2 - r) (by grind) (by grind)
  have h3 := Rat.mul_nonneg h0 (show 0 ≤ 3 - r by grind)
  refine ⟨r * (3 - r) / 2, 1 + 1 / ((1 - r) / 2), by grind, by grind, ?_, fun x b => ?_⟩
  · have := div_pos (show (0 : Rat) < 1 by decide) ht; grind
  · have h4 := quad_add_le hP.semi ht (mv A x) b
    have h5 := mul_le_left (h x) (show 0 ≤ 1 + (1 - r) / 2 by grind)
    grind

/-- A damped sequence with bounded supply stays bounded. -/
theorem damped_bounded {v w : Nat → Rat} {s W : Rat} (h0 : 0 ≤ s) (h1 : s < 1) (hW : 0 ≤ W) (hv : 0 ≤ v 0)
    (hw : ∀ k, w k ≤ W) (h : ∀ k, v (k + 1) ≤ s * v k + w k) (k : Nat) : v k ≤ v 0 + W / (1 - s) := by
  have hd : 0 < 1 - s := by grind
  have h2 := div_nonneg hW hd
  have h3 : W / (1 - s) * (1 - s) = W := div_mul_self hd
  induction k with
  | zero => grind
  | succ k ih =>
    have h4 := h k
    have h5 := hw k
    have h6 := mul_le_left ih h0
    have h7 := mul_le_right (Rat.le_of_lt h1) hv
    grind

/-- A damped sequence with vanishing supply vanishes. -/
theorem damped_tends {v w : Nat → Rat} {s : Rat} (h0 : 0 ≤ s) (h1 : s < 1) (hv : ∀ k, 0 ≤ v k) (hw : Tends w 0)
    (h : ∀ k, v (k + 1) ≤ s * v k + w k) : Tends v 0 := by
  intro e he
  have hd : 0 < 1 - s := by grind
  obtain ⟨N, hN⟩ := hw (e * (1 - s) / 2) (by have := Rat.mul_pos he hd; grind)
  have h2 : ∀ j, v (N + j) ≤ s ^ j * v N + e / 2 := by
    intro j
    induction j with
    | zero => rw [Rat.pow_zero]; show v N ≤ _; grind
    | succ j ih =>
      have h3 := h (N + j)
      have h4 := (hN (N + j) (by omega)).2
      have h5 := mul_le_left ih h0
      rw [Rat.pow_succ]
      show v (N + j + 1) ≤ _
      grind
  obtain ⟨M, hM⟩ := tends_geometric (c := v N) h0 h1 (e / 2) (by grind)
  refine ⟨N + M, fun k hk => ?_⟩
  obtain ⟨j, rfl⟩ := Nat.exists_eq_add_of_le (show N ≤ k by omega)
  have h3 := h2 j
  have h4 := (hM j (by omega)).2
  have h5 := hv (N + j)
  clear h2 hM hN h hv
  exact ⟨by grind, by grind⟩

/-- **Bounded inputs give bounded states.** One bound works for all inputs with `|u k|^2 <= U`. -/
theorem bounded_input_bounded_state {A P : Mat n n} {r : Rat} (hP : PosDef P) (h : Contracts P A r) (h0 : 0 ≤ r)
    (h1 : r < 1) (B : Mat n m) (x : Vec n) {U : Rat} (hU : 0 ≤ U) :
    ∃ M, ∀ u : Nat → Vec m, (∀ k, dot (u k) (u k) ≤ U) → ∀ k, dot (traj A B u x k) (traj A B u x k) ≤ M := by
  obtain ⟨s, c, hs0, hs1, hc, hstep⟩ := forced_step hP h h0 h1
  obtain ⟨q, hq, hco⟩ := hP.coercive
  have hS := size_nonneg P
  have hB := size_nonneg B
  have hW : 0 ≤ c * ((size P + 1) * (size B * U)) :=
    Rat.mul_nonneg hc (Rat.mul_nonneg (by grind) (Rat.mul_nonneg hB hU))
  refine ⟨(quad P x + c * ((size P + 1) * (size B * U)) / (1 - s)) / q, fun u hu k => ?_⟩
  have h2 := damped_bounded (v := fun k => quad P (traj A B u x k)) (w := fun k => c * quad P (mv B (u k))) hs0 hs1 hW
    (hP.semi x) (fun k => by
      have h3 := quad_le P (mv B (u k))
      have h4 := mv_size B (u k)
      have h5 := mul_le_left (hu k) hB
      have h6 := mul_le_left (Rat.le_trans h4 h5) (show 0 ≤ size P + 1 by grind)
      exact mul_le_left (Rat.le_trans h3 h6) hc) (fun k => hstep _ _) k
  rw [le_div_iff hq]
  have h3 := hco (traj A B u x k)
  have h4 : traj A B u x 0 = x := rfl
  simp only [h4] at h2
  grind

/-- **Cascades.** A contracting system driven by a vanishing sequence vanishes. -/
theorem cascade {A P : Mat n n} {r : Rat} (hP : PosDef P) (h : Contracts P A r) (h0 : 0 ≤ r) (h1 : r < 1)
    {x b : Nat → Vec n} (hx : ∀ k, x (k + 1) = mv A (x k) + b k) (hb : Vanishes b) : Vanishes x := by
  obtain ⟨s, c, hs0, hs1, _, hstep⟩ := forced_step hP h h0 h1
  apply vanishes_of_quad hP
  have h2 := (quad_tends_zero P hP.semi hb).mul_const c
  have e : c * 0 = 0 := by grind
  rw [e] at h2
  exact damped_tends hs0 hs1 (fun k => hP.semi (x k)) h2 fun k => by rw [hx]; exact hstep _ _

end Discrete

end ControlWaterbed
