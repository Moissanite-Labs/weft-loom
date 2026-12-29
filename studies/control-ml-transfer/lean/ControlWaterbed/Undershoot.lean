import ControlWaterbed.Planar
/-
Step responses and zeros: a real zero beyond 1 forces the step response below zero, by an exact amount that grows
when the response has to settle quickly.
-/
namespace ControlWaterbed

/-- The step response: running sums of the impulse response. -/
def step (h : Nat → Rat) (n : Nat) : Rat := psum h (n + 1)

/-- Summation by parts. -/
theorem weighted_sum (h : Nat → Rat) (r : Rat) (n : Nat) :
    psum (fun k => h k * r ^ k) (n + 1) = step h n * r ^ n + (1 - r) * psum (fun k => step h k * r ^ k) n := by
  induction n with
  | zero => simp only [psum, step, Rat.pow_zero]; grind
  | succ n ih =>
    rw [psum, ih, psum]
    have : step h (n + 1) = step h n + h (n + 1) := rfl
    rw [this, Rat.pow_succ]; grind

/-- **A zero forces both signs.** Let `0 < r < 1` and let the sums of `h k r^k` tend to zero, so that the transfer
function vanishes at the real point `1 / r > 1`. If `h` is not zero, the step response takes a strictly negative and
a strictly positive value. -/
theorem zero_forces_both_signs {h : Nat → Rat} {r : Rat} (h0 : 0 < r) (h1 : r < 1)
    (hz : Tends (fun n => psum (fun k => h k * r ^ k) n) 0) (hh : ∃ m, h m ≠ 0) :
    (∃ n, step h n < 0) ∧ ∃ n, 0 < step h n := by
  -- a nonzero sample of the step response
  obtain ⟨m, hm⟩ : ∃ m, step h m ≠ 0 := by
    apply Classical.byContradiction
    intro hn
    have hs : ∀ k, step h k = 0 := fun k => Classical.byContradiction fun e => hn ⟨k, e⟩
    obtain ⟨m, hm⟩ := hh
    cases m with
    | zero => exact hm (by have := hs 0; simp only [step, psum] at this; grind)
    | succ m =>
      have e1 := hs (m + 1)
      have e2 := hs m
      have : step h (m + 1) = step h m + h (m + 1) := rfl
      exact hm (by grind)
  -- one sign only is impossible
  have one_sign : ∀ s : Rat, s * s = 1 → 0 < s * step h m → ¬ ∀ n, 0 ≤ s * step h n := by
    intro s hs hp hall
    have hz' := hz.mul_const s
    have e : s * 0 = 0 := by grind
    rw [e] at hz'
    refine not_tends_zero (c := (1 - r) * (s * step h m * r ^ m))
      (Rat.mul_pos (by grind) (Rat.mul_pos hp (pow_pos h0 m))) (fun N => ⟨N + m + 2, by omega, ?_⟩) hz'
    rw [show N + m + 2 = N + m + 1 + 1 from rfl, weighted_sum]
    have k1 : ∀ k, 0 ≤ s * step h k * r ^ k := fun k => Rat.mul_nonneg (hall k) (pow_nonneg (Rat.le_of_lt h0) k)
    have k2 := term_le_psum (f := fun k => s * step h k * r ^ k) (n := N + m + 1) (k := m) (fun j _ => k1 j) (by omega)
    have k3 : psum (fun k => s * step h k * r ^ k) (N + m + 1) = s * psum (fun k => step h k * r ^ k) (N + m + 1) := by
      rw [← psum_mul_left]; exact psum_congr fun k _ => by grind
    rw [k3] at k2
    have k4 := mul_le_left k2 (show 0 ≤ 1 - r by grind)
    have k5 := k1 (N + m + 1)
    grind
  constructor
  · apply Classical.byContradiction
    intro hn
    have hall : ∀ n, 0 ≤ step h n := fun n => Rat.not_lt.1 fun e => hn ⟨n, e⟩
    exact one_sign 1 (by grind) (by have := hall m; grind) fun n => by have := hall n; grind
  · apply Classical.byContradiction
    intro hn
    have hall : ∀ n, step h n ≤ 0 := fun n => Rat.not_lt.1 fun e => hn ⟨n, e⟩
    exact one_sign (-1) (by grind) (by have := hall m; grind) fun n => by have := hall n; grind

/-- **The price of settling fast.** If the step response stays above `-U` for `m` steps and above `c` afterwards, then
`c r^m <= U (1 - r^m)`. With `z = 1 / r` this reads `U >= c / (z^m - 1)`. -/
theorem undershoot_size {h : Nat → Rat} {r c U : Rat} (h0 : 0 < r) (h1 : r < 1)
    (hz : Tends (fun n => psum (fun k => h k * r ^ k) n) 0) {m : Nat} (hU : ∀ k, k < m → -U ≤ step h k)
    (hc : ∀ k, m ≤ k → c ≤ step h k) : c * r ^ m ≤ U * (1 - r ^ m) := by
  have key : ∀ j, c * r ^ m - U * (1 - r ^ m) ≤ psum (fun k => h k * r ^ k) (m + j + 1) := by
    intro j
    rw [weighted_sum, psum_split]
    have k1 := psum_le (f := fun k => -U * r ^ k) (g := fun k => step h k * r ^ k) (n := m)
      fun k hk => mul_le_right (hU k hk) (pow_nonneg (Rat.le_of_lt h0) k)
    have k2 := psum_le (f := fun k => c * r ^ m * r ^ k) (g := fun k => step h (m + k) * r ^ (m + k)) (n := j)
      fun k _ => by
        have := mul_le_right (hc (m + k) (by omega)) (pow_nonneg (Rat.le_of_lt h0) (m + k))
        rw [pow_add] at this ⊢; grind
    have k3 := mul_le_right (hc (m + j) (by omega)) (pow_nonneg (Rat.le_of_lt h0) (m + j))
    rw [psum_mul_left] at k1 k2
    have k4 := geometric r m
    have k5 := geometric r j
    have k6 := mul_le_left k1 (show 0 ≤ 1 - r by grind)
    have k7 := mul_le_left k2 (show 0 ≤ 1 - r by grind)
    have e6 : (1 - r) * (-U * psum (fun k => r ^ k) m) = -U * (1 - r ^ m) := by rw [← k4]; grind
    have e7 : (1 - r) * (c * r ^ m * psum (fun k => r ^ k) j) = c * r ^ m * (1 - r ^ j) := by rw [← k5]; grind
    rw [e6] at k6
    rw [e7] at k7
    rw [pow_add] at k3 ⊢
    generalize psum (fun k => step h k * r ^ k) m = a at *
    generalize psum (fun k => step h (m + k) * r ^ (m + k)) j = b at *
    generalize step h (m + j) = y at *
    clear k1 k2 k4 k5 e6 e7 hU hc hz
    grind
  apply Rat.not_lt.1
  intro hn
  exact not_tends_zero (c := c * r ^ m - U * (1 - r ^ m)) (by grind)
    (fun N => ⟨m + N + 1, by omega, key N⟩) hz

/-! ### Systems with one input and one output -/

section StateSpace
variable {n : Nat}

/-- The impulse response `d, c b, c A b, ...` of `x' = A x + b u`, `y = c x + d u`. -/
def impulse (A : Mat n n) (b c : Vec n) (d : Rat) : Nat → Rat
  | 0 => d
  | k + 1 => dot c (iter A b k)

/-- A column as a matrix. -/
def col (b : Vec n) : Mat n 1 := fun i _ => b i

/-- The running sums of the impulse response are the output under the constant input 1. -/
theorem step_is_output (A : Mat n n) (b c : Vec n) (d : Rat) (k : Nat) :
    step (impulse A b c d) k = dot c (traj A (col b) (fun _ _ => 1) 0 k) + d := by
  have e : mv (col b) (fun _ => 1) = b := by
    funext i; show b i * 1 + 0 = b i; grind
  have h : ∀ k, traj A (col b) (fun _ _ => 1) 0 k = vsum (iter A b) k := by
    intro k
    induction k with
    | zero => rfl
    | succ k ih =>
      rw [traj, e, ih, mv_vsum, vsum_head]
      funext i; simp only [add_at, iter]; grind
  rw [h, dot_vsum]
  unfold step
  rw [psum_head]
  show d + psum (fun k => dot c (iter A b k)) k = _
  grind

/-- `z` is a zero: the input `z^k` started in `s` gives no output. -/
def IsZero (A : Mat n n) (b c : Vec n) (d z : Rat) (s : Vec n) : Prop := mv A s + b = z ∙ s ∧ dot c s + d = 0

/-- At a zero the weighted sums of the impulse response telescope. -/
theorem IsZero.sums {A : Mat n n} {b c s : Vec n} {d z : Rat} (hz : z ≠ 0) (h : IsZero A b c d z s) (k : Nat) :
    psum (fun j => impulse A b c d j * (1 / z) ^ j) (k + 1) = -((1 / z) ^ k * dot c (iter A s k)) := by
  induction k with
  | zero =>
    have := h.2
    simp only [psum, impulse, iter, Rat.pow_zero]; grind
  | succ k ih =>
    rw [psum, ih]
    show _ + dot c (iter A b k) * (1 / z) ^ (k + 1) = _
    have e : b = z ∙ s - mv A s := by
      rw [← h.1]; funext i; simp only [sub_at, add_at]; grind
    have e2 : iter A b k = z ∙ iter A s k - iter A s (k + 1) := by
      rw [← pow_mv, e, mv_sub, mv_scale, pow_mv, pow_mv, mv_iter]; rfl
    rw [e2, dot_sub, dot_scale, Rat.pow_succ]
    generalize (1 / z) ^ k = t
    grind

theorem IsZero.tends {A : Mat n n} {b c s : Vec n} {d z : Rat} (hz : 1 < z) (h : IsZero A b c d z s)
    (hA : Stable A) : Tends (fun k => psum (fun j => impulse A b c d j * (1 / z) ^ j) k) 0 := by
  have hr0 : 0 < 1 / z := div_pos (by decide) (by grind)
  have hr1 : 1 / z < 1 := by rw [Rat.div_lt_iff (by grind)]; grind
  have h1 := ((tends_geometric (c := 1) (Rat.le_of_lt hr0) hr1).mul_zero ((hA s).dot_left c)).mul_const (-1)
  have e : (-1 : Rat) * 0 = 0 := by grind
  rw [e] at h1
  refine Tends.of_shift (k := 1) (h1.congr fun k => ?_)
  rw [h.sums (by grind)]; grind

/-- The step response of a stable system settles at `c s + d` where `A s + b = s`. -/
theorem step_settles {A : Mat n n} {b c s : Vec n} {d : Rat} (hA : Stable A) (hs : mv A s + b = s) :
    Tends (step (impulse A b c d)) (dot c s + d) := by
  have e : ∀ k, step (impulse A b c d) k = dot c s + d - dot c (iter A s k) := by
    intro k
    induction k with
    | zero => show 0 + d = _ - dot c s; grind
    | succ k ih =>
      have e1 : step (impulse A b c d) (k + 1) = step (impulse A b c d) k + dot c (iter A b k) := rfl
      have e2 : iter A b k = iter A s k - iter A s (k + 1) := by
        have : b = s - mv A s := by
          funext i; have := congrFun hs i; simp only [add_at, sub_at] at *; grind
        rw [← pow_mv, this, mv_sub, pow_mv, pow_mv, mv_iter]; rfl
      rw [e1, ih, e2, dot_sub]; grind
  have h1 := (tends_const (dot c s + d)).sub ((hA s).dot_left c)
  have e3 : dot c s + d - 0 = dot c s + d := by grind
  rw [e3] at h1
  exact h1.congr fun k => (e k).symm

/-- **Undershoot.** A stable system with a real zero `z > 1` and positive final value has a step response that is
strictly negative at some time before it settles. -/
theorem undershoot {A : Mat n n} {b c s t : Vec n} {d z : Rat} (hA : Stable A) (hz : 1 < z)
    (h : IsZero A b c d z s) (ht : mv A t + b = t) (hg : 0 < dot c t + d) :
    Tends (step (impulse A b c d)) (dot c t + d) ∧ ∃ k, step (impulse A b c d) k < 0 := by
  have h1 := step_settles (c := c) (d := d) hA ht
  refine ⟨h1, (zero_forces_both_signs (r := 1 / z) (div_pos (by decide) (by grind))
    (by rw [Rat.div_lt_iff (by grind)]; grind) (h.tends hz hA) ?_).1⟩
  apply Classical.byContradiction
  intro hn
  have h2 : ∀ m, impulse A b c d m = 0 := fun m => Classical.byContradiction fun e => hn ⟨m, e⟩
  have h3 : ∀ k, step (impulse A b c d) k = 0 := fun k => by
    unfold step; rw [psum_congr fun j _ => h2 j, psum_const]; grind
  have h4 := h1.unique ((tends_const 0).congr fun k => (h3 k).symm)
  grind

end StateSpace

/-! ### The first move -/

/-- Multiplying the transfer function by the factor `1 - z w`, where `w` delays by one step. -/
def withZero (z : Rat) (h : Nat → Rat) : Nat → Rat
  | 0 => h 0
  | k + 1 => h (k + 1) - z * h k

/-- The finite impulse response `g (1 - z₁ w) (1 - z₂ w) ...` -/
def fromZeros (g : Rat) : List Rat → Nat → Rat
  | [] => fun k => if k = 0 then g else 0
  | z :: zs => withZero z (fromZeros g zs)

/-- `(1 - z₁) (1 - z₂) ...` -/
def gainFactor : List Rat → Rat
  | [] => 1
  | z :: zs => (1 - z) * gainFactor zs

theorem fromZeros_first (g : Rat) (zs : List Rat) : fromZeros g zs 0 = g := by
  induction zs with
  | nil => rfl
  | cons z zs ih => exact ih

theorem fromZeros_end (g : Rat) (zs : List Rat) (k : Nat) (hk : zs.length < k) : fromZeros g zs k = 0 := by
  induction zs generalizing k with
  | nil => exact ite_eq_right (by simp only [List.length_nil] at hk; omega)
  | cons z zs ih =>
    simp only [List.length_cons] at hk
    obtain ⟨j, rfl⟩ : ∃ j, k = j + 1 := ⟨k - 1, by omega⟩
    show fromZeros g zs (j + 1) - z * fromZeros g zs j = 0
    rw [ih _ (by omega), ih _ (by omega)]; grind

theorem step_withZero (z : Rat) (h : Nat → Rat) (k : Nat) : step (withZero z h) (k + 1) = step h (k + 1) - z * step h k := by
  induction k with
  | zero => simp only [step, psum, withZero]; grind
  | succ k ih =>
    have e1 : step (withZero z h) (k + 2) = step (withZero z h) (k + 1) + (h (k + 2) - z * h (k + 1)) := rfl
    have e2 : step h (k + 2) = step h (k + 1) + h (k + 2) := rfl
    have e3 : step h (k + 1) = step h k + h (k + 1) := rfl
    rw [e1, ih, e2]; grind

/-- The response starts at `g` and ends at `g (1 - z₁) (1 - z₂) ...` -/
theorem fromZeros_last (g : Rat) (zs : List Rat) (k : Nat) (hk : zs.length ≤ k) :
    step (fromZeros g zs) k = g * gainFactor zs := by
  induction zs generalizing k with
  | nil =>
    show psum (fun k => if k = 0 then g else 0) (k + 1) = g * 1
    rw [psum_head, psum_congr (g := fun _ => 0) fun j _ => ite_eq_right (by omega), psum_const]
    simp only [ite_eq_left]; grind
  | cons z zs ih =>
    simp only [List.length_cons] at hk
    obtain ⟨j, rfl⟩ : ∃ j, k = j + 1 := ⟨k - 1, by omega⟩
    show step (withZero z (fromZeros g zs)) (j + 1) = g * ((1 - z) * gainFactor zs)
    rw [step_withZero, ih _ (by omega), ih _ (by omega)]; grind

/-- With `q` zeros, all real and beyond 1, the final value has the sign `(-1)^q` of the first move. So the first move
goes the wrong way iff `q` is odd. -/
theorem first_move_sign {zs : List Rat} (h : ∀ z ∈ zs, 1 < z) : 0 < (-1) ^ zs.length * gainFactor zs := by
  induction zs with
  | nil => simp only [List.length_nil, Rat.pow_zero, gainFactor]; grind
  | cons z zs ih =>
    have h1 := ih fun y hy => h y (List.mem_cons_of_mem z hy)
    have h2 := h z List.mem_cons_self
    have h3 := Rat.mul_pos (show 0 < z - 1 by grind) h1
    simp only [List.length_cons, Rat.pow_succ, gainFactor]
    generalize (-1 : Rat) ^ zs.length = e at *
    grind

end ControlWaterbed
