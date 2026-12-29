import ControlWaterbed.Kalman
/-
Least energy: among all inputs that steer `x` to a target in `N` steps, the one built from the Gramian is the only
cheapest one.
-/
namespace ControlWaterbed

section Energy
variable {n m : Nat}

/-- The energy `|u 0|^2 + ... + |u (N-1)|^2`. -/
def energy (u : Nat → Vec m) (N : Nat) : Rat := psum (fun k => dot (u k) (u k)) N

theorem energy_nonneg (u : Nat → Vec m) (N : Nat) : 0 ≤ energy u N := psum_nonneg fun k _ => dot_self_nonneg (u k)

theorem energy_zero {u : Nat → Vec m} {N : Nat} (h : energy u N ≤ 0) (k : Nat) (hk : k < N) : u k = 0 := by
  have h1 := term_le_psum (fun j (_ : j < N) => dot_self_nonneg (u j)) hk
  have h2 := dot_self_nonneg (u k)
  unfold energy at h
  exact eq_zero_of_dot_self (by grind)

/-- The controllability Gramian `B Bᵀ + A B Bᵀ Aᵀ + ... + A^(N-1) B Bᵀ (Aᵀ)^(N-1)`. -/
def gramian (A : Mat n n) (B : Mat n m) (N : Nat) : Mat n n :=
  fun i j => psum (fun k => mm (ctrbBlock A B k) (tr (ctrbBlock A B k)) i j) N

/-- The input `u k = Bᵀ (Aᵀ)^(N-1-k) h`. -/
def gramInput (A : Mat n n) (B : Mat n m) (N : Nat) (h : Vec n) (k : Nat) : Vec m :=
  mv (tr B) (iter (tr A) h (N - 1 - k))

theorem mv_gramian (A : Mat n n) (B : Mat n m) (N : Nat) (h : Vec n) :
    mv (gramian A B N) h = vsum (fun k => mv (mm (ctrbBlock A B k) (tr (ctrbBlock A B k))) h) N := by
  funext i
  show sum (fun j => psum (fun k => mm (ctrbBlock A B k) (tr (ctrbBlock A B k)) i j) N * h j) = _
  have h1 : ∀ j, psum (fun k => mm (ctrbBlock A B k) (tr (ctrbBlock A B k)) i j) N * h j
      = psum (fun k => mm (ctrbBlock A B k) (tr (ctrbBlock A B k)) i j * h j) N := by
    intro j
    rw [Rat.mul_comm, ← psum_mul_left]
    exact psum_congr fun k _ => Rat.mul_comm _ _
  rw [sum_congr h1, sum_psum]; rfl

/-- The Gramian input moves the free motion by exactly `W h`. -/
theorem gramInput_effect (A : Mat n n) (B : Mat n m) (N : Nat) (h x : Vec n) :
    traj A B (gramInput A B N h) x N = iter A x N + mv (gramian A B N) h := by
  rw [traj_eq, mv_gramian]
  congr 1
  refine vsum_congr fun k hk => ?_
  have h1 : N - 1 - (N - 1 - k) = k := by omega
  show iter A (mv B (mv (tr B) (iter (tr A) h (N - 1 - (N - 1 - k))))) k = _
  rw [h1, mm_mv]
  unfold ctrbBlock
  rw [mm_mv, tr_mm, mm_mv, tr_pow, pow_mv, pow_mv]

/-- An input change that does not move the endpoint is orthogonal to the Gramian input. -/
theorem gramInput_orthogonal (A : Mat n n) (B : Mat n m) (N : Nat) (h : Vec n) (d : Nat → Vec m)
    (hd : traj A B d 0 N = 0) : psum (fun k => dot (gramInput A B N h k) (d k)) N = 0 := by
  rw [traj_eq, iter_zero, zero_add] at hd
  have h1 : dot h (reach A B (fun k => d (N - 1 - k)) N) = 0 := by rw [hd, dot_zero]
  rw [dot_reach] at h1
  rw [← h1, ← psum_reverse (fun k => dot (gramInput A B N h k) (d k)) N]
  refine psum_congr fun k hk => ?_
  have h2 : N - 1 - (N - 1 - k) = k := by omega
  simp only [gramInput, h2]

theorem energy_split (A : Mat n n) (B : Mat n m) (N : Nat) (h x : Vec n) (u : Nat → Vec m)
    (hu : traj A B u x N = traj A B (gramInput A B N h) x N) :
    energy u N = energy (gramInput A B N h) N + energy (fun k => u k - gramInput A B N h k) N := by
  have h1 := gramInput_orthogonal A B N h (fun k => u k - gramInput A B N h k) (by
    rw [← traj_sub A B u (gramInput A B N h) x N, hu, sub_self])
  have h2 : energy u N = psum (fun k => (dot (gramInput A B N h k) (gramInput A B N h k)
      + dot (u k - gramInput A B N h k) (u k - gramInput A B N h k))
      + 2 * dot (gramInput A B N h k) (u k - gramInput A B N h k)) N := by
    refine psum_congr fun k _ => ?_
    simp only [dot_sub, sub_dot, dot_comm (gramInput A B N h k) (u k)]
    grind
  rw [h2, psum_add, psum_add, psum_mul_left, h1]
  unfold energy; grind

/-- **Least energy.** No input with the same start and the same endpoint costs less, and only the Gramian input
itself costs the same. -/
theorem least_energy (A : Mat n n) (B : Mat n m) (N : Nat) (h x : Vec n) (u : Nat → Vec m)
    (hu : traj A B u x N = traj A B (gramInput A B N h) x N) :
    energy (gramInput A B N h) N ≤ energy u N ∧
      (energy u N = energy (gramInput A B N h) N → ∀ k, k < N → u k = gramInput A B N h k) := by
  have h1 := energy_split A B N h x u hu
  have h2 := energy_nonneg (fun k => u k - gramInput A B N h k) N
  refine ⟨by grind, fun e k hk => ?_⟩
  have h3 := energy_zero (u := fun k => u k - gramInput A B N h k) (N := N) (by grind) k hk
  funext i
  have := congrFun h3 i
  simp only [sub_at, zero_at] at this
  grind

/-- The least energy is `h . (target - A^N x)`. -/
theorem least_energy_value (A : Mat n n) (B : Mat n m) (N : Nat) (h x : Vec n) :
    energy (gramInput A B N h) N = dot h (traj A B (gramInput A B N h) x N - iter A x N) := by
  rw [traj_eq]
  have h1 : ∀ a b : Vec n, a + b - a = b := fun a b => by funext i; simp only [sub_at, add_at]; grind
  rw [h1, dot_reach]
  unfold energy
  rw [← psum_reverse]
  refine psum_congr fun k hk => ?_
  have h2 : N - 1 - (N - 1 - k) = k := by omega
  simp only [gramInput, h2]

theorem quad_gramian (A : Mat n n) (B : Mat n m) (N : Nat) (h : Vec n) :
    dot h (mv (gramian A B N) h) = psum (fun k => dot (mv (tr B) (iter (tr A) h k)) (mv (tr B) (iter (tr A) h k))) N := by
  rw [mv_gramian, dot_vsum]
  refine psum_congr fun k _ => ?_
  rw [mm_mv, dot_mv, duality_block]
  unfold obsvBlock
  rw [mm_mv, pow_mv]

theorem gramian_symm (A : Mat n n) (B : Mat n m) (N : Nat) : tr (gramian A B N) = gramian A B N := by
  funext i j
  refine psum_congr fun k _ => sum_congr fun l => ?_
  simp only [tr]; grind

/-- The kernel of the Gramian consists of the hidden directions. -/
theorem gramian_kernel (A : Mat n n) (B : Mat n m) (N : Nat) (h : Vec n) :
    mv (gramian A B N) h = 0 ↔ Hidden A B N h := by
  constructor
  · intro e k hk
    have h1 := quad_gramian A B N h
    rw [e, dot_zero] at h1
    exact energy_zero (u := fun k => mv (tr B) (iter (tr A) h k)) (N := N) (by unfold energy; grind) k hk
  · intro e
    rw [mv_gramian]
    have h1 : ∀ k, k < N → mv (mm (ctrbBlock A B k) (tr (ctrbBlock A B k))) h = 0 := by
      intro k hk
      rw [mm_mv, duality_block]
      unfold obsvBlock
      rw [mm_mv, pow_mv, e k hk, mv_zero]
    rw [vsum_congr h1]
    funext i
    show psum (fun _ => 0) N = 0
    rw [psum_const]; grind

/-- **The Gramian always has an answer.** If any input steers `x` to `y` in `N` steps, a Gramian input does. -/
theorem least_energy_exists (A : Mat n n) (B : Mat n m) (N : Nat) (x y : Vec n)
    (hy : ∃ u, traj A B u x N = y) : ∃ h, traj A B (gramInput A B N h) x N = y := by
  obtain ⟨u, hu⟩ := hy
  obtain ⟨h, hh⟩ := (solvable_iff (gramian A B N) (y - iter A x N)).2 fun v hv => by
    rw [gramian_symm] at hv
    have h1 := (gramian_kernel A B N v).1 hv
    have h2 := (reachable_iff A B N (y - iter A x N)).1 ⟨u, by
      rw [traj_eq, iter_zero, zero_add, ← hu, traj_eq A B u x N]
      funext i; simp only [sub_at, add_at]; grind⟩
    exact h2 v h1
  refine ⟨h, ?_⟩
  rw [gramInput_effect, hh]
  funext i; simp only [sub_at, add_at]; grind

/-- `(A, B)` is controllable iff its Gramian over `n` steps is invertible. -/
theorem controllable_iff_gramian (A : Mat n n) (B : Mat n m) :
    Controllable A B ↔ ∀ h, mv (gramian A B n) h = 0 → h = 0 := by
  rw [controllable_iff_hidden]
  exact forall_congr' fun v => by rw [gramian_kernel]

end Energy

end ControlWaterbed
