/-
Exact rational matrices in pure `Init`: ring laws, entrywise boundedness,
nilpotence, and the bounded Newton-series lemma.
-/

namespace X1Coboundary

/-- Exact rational `d x d` matrices. -/
def Mat (d : Nat) := Fin d → Fin d → Rat

/-- Exact rational vectors. -/
def Vec (d : Nat) := Fin d → Rat

/-- Finite sum over `Fin n`. -/
def finSum : (n : Nat) → (Fin n → Rat) → Rat
  | 0, _ => 0
  | n + 1, f => finSum n (fun i => f i.castSucc) + f (Fin.last n)

variable {d : Nat}

def matZero : Mat d := fun _ _ => 0
def matId : Mat d := fun i j => if i = j then 1 else 0
def matAdd (M N : Mat d) : Mat d := fun i j => M i j + N i j
def matSub (M N : Mat d) : Mat d := fun i j => M i j - N i j
def matNeg (M : Mat d) : Mat d := fun i j => -M i j
def matSmul (c : Rat) (M : Mat d) : Mat d := fun i j => c * M i j
def matMul (M N : Mat d) : Mat d := fun i j => finSum d (fun k => M i k * N k j)
def matPow (M : Mat d) : Nat → Mat d
  | 0 => matId
  | n + 1 => matMul (matPow M n) M

/-- `matSum n f = f 0 + ... + f (n - 1)`. -/
def matSum : Nat → (Nat → Mat d) → Mat d
  | 0, _ => matZero
  | n + 1, f => matAdd (matSum n f) (f n)

/-- Absolute value on `Rat`. -/
def ratAbs (a : Rat) : Rat := if a < 0 then -a else a

/-- Uniform entrywise boundedness of a matrix sequence. -/
def MatSeqBounded (F : Nat → Mat d) : Prop :=
  ∃ B : Rat, ∀ t i j, ratAbs (F t i j) ≤ B

/-- Nilpotence. -/
def IsNilpotent (M : Mat d) : Prop := ∃ k : Nat, matPow M k = matZero

/-! ### Notation (definitionally the named operations above) -/

instance : Zero (Mat d) := ⟨matZero⟩
instance : One (Mat d) := ⟨matId⟩
instance : Add (Mat d) := ⟨matAdd⟩
instance : Sub (Mat d) := ⟨matSub⟩
instance : Neg (Mat d) := ⟨matNeg⟩
instance : Mul (Mat d) := ⟨matMul⟩
instance : SMul Rat (Mat d) := ⟨matSmul⟩
instance : HPow (Mat d) Nat (Mat d) := ⟨matPow⟩

theorem Mat.ext {M N : Mat d} (h : ∀ i j, M i j = N i j) : M = N :=
  funext fun i => funext fun j => h i j

instance : DecidableEq (Mat d) := fun M N =>
  have : Decidable (∀ i j, M i j = N i j) :=
    @Nat.decidableForallFin d _ fun i => @Nat.decidableForallFin d _ fun j =>
      instDecidableEqRat (M i j) (N i j)
  decidable_of_iff (∀ i j, M i j = N i j) ⟨Mat.ext, fun h _ _ => h ▸ rfl⟩

theorem zero_apply (i j : Fin d) : (0 : Mat d) i j = 0 := rfl
theorem add_apply (M N : Mat d) (i j : Fin d) : (M + N) i j = M i j + N i j := rfl
theorem sub_apply (M N : Mat d) (i j : Fin d) : (M - N) i j = M i j - N i j := rfl
theorem neg_apply (M : Mat d) (i j : Fin d) : (-M) i j = -M i j := rfl
theorem smul_apply (c : Rat) (M : Mat d) (i j : Fin d) : (c • M) i j = c * M i j := rfl
theorem mul_apply (M N : Mat d) (i j : Fin d) :
    (M * N) i j = finSum d (fun k => M i k * N k j) := rfl
theorem one_apply (i j : Fin d) : (1 : Mat d) i j = if i = j then 1 else 0 := rfl

/-- Closes linear identities between matrices, treating products as atoms. -/
macro "mat_lin" : tactic => `(tactic|
  (refine Mat.ext fun i j => ?_
   simp only [add_apply, sub_apply, neg_apply, smul_apply, zero_apply]
   grind))

/-! ### Finite sums -/

theorem finSum_congr {n : Nat} {f g : Fin n → Rat} (h : ∀ i, f i = g i) :
    finSum n f = finSum n g := by
  rw [funext h]

theorem finSum_zero : ∀ n : Nat, finSum n (fun _ => 0) = 0
  | 0 => rfl
  | n + 1 => by simp only [finSum, finSum_zero n]; grind

theorem finSum_add : ∀ (n : Nat) (f g : Fin n → Rat),
    finSum n (fun i => f i + g i) = finSum n f + finSum n g
  | 0, _, _ => by simp only [finSum]; grind
  | n + 1, f, g => by simp only [finSum, finSum_add n]; grind

theorem finSum_mul_left (c : Rat) : ∀ (n : Nat) (f : Fin n → Rat),
    finSum n (fun i => c * f i) = c * finSum n f
  | 0, _ => by simp only [finSum]; grind
  | n + 1, f => by simp only [finSum, finSum_mul_left c n]; grind

theorem finSum_mul_right (c : Rat) : ∀ (n : Nat) (f : Fin n → Rat),
    finSum n (fun i => f i * c) = finSum n f * c
  | 0, _ => by simp only [finSum]; grind
  | n + 1, f => by simp only [finSum, finSum_mul_right c n]; grind

theorem finSum_comm (m : Nat) : ∀ (n : Nat) (f : Fin n → Fin m → Rat),
    finSum n (fun i => finSum m (fun j => f i j)) =
      finSum m (fun j => finSum n (fun i => f i j))
  | 0, _ => by simp only [finSum, finSum_zero]
  | n + 1, f => by
      simp only [finSum, finSum_add]
      rw [finSum_comm m n]

theorem finSum_ite_left : ∀ (n : Nat) (i : Fin n) (f : Fin n → Rat),
    finSum n (fun k => (if i = k then 1 else 0) * f k) = f i
  | 0, i, _ => i.elim0
  | n + 1, i, f => by
      simp only [finSum]
      refine Fin.lastCases ?_ (fun i => ?_) i
      · have : ∀ k : Fin n, (if Fin.last n = k.castSucc then (1 : Rat) else 0) *
            f k.castSucc = 0 := fun k => by
          rw [ite_eq_right (fun h => by have := congrArg Fin.val h; simp at this; omega)]; grind
        rw [finSum_congr this, finSum_zero, ite_eq_left rfl]; grind
      · have : ∀ k : Fin n, (if i.castSucc = k.castSucc then (1 : Rat) else 0) *
            f k.castSucc = (if i = k then 1 else 0) * f k.castSucc := fun k => by
          simp only [Fin.castSucc_inj]
        rw [finSum_congr this, finSum_ite_left n i (fun k => f k.castSucc),
          ite_eq_right (fun h => by have := congrArg Fin.val h; simp at this; omega)]
        grind

theorem finSum_ite_right (n : Nat) (j : Fin n) (f : Fin n → Rat) :
    finSum n (fun k => f k * (if k = j then 1 else 0)) = f j := by
  rw [← finSum_ite_left n j f]
  refine finSum_congr fun k => ?_
  by_cases h : j = k
  · rw [ite_eq_left h, ite_eq_left h.symm]; grind
  · rw [ite_eq_right h, ite_eq_right (fun e => h e.symm)]; grind

/-! ### Ring laws -/

theorem mul_assoc (M N K : Mat d) : M * N * K = M * (N * K) := by
  refine Mat.ext fun i j => ?_
  simp only [mul_apply]
  rw [finSum_congr fun k => (finSum_mul_right (K k j) d (fun l => M i l * N l k)).symm,
    finSum_comm]
  refine finSum_congr fun l => ?_
  rw [← finSum_mul_left]
  exact finSum_congr fun k => by grind

theorem mul_add (M N K : Mat d) : M * (N + K) = M * N + M * K := by
  refine Mat.ext fun i j => ?_
  simp only [mul_apply, add_apply]
  rw [← finSum_add]
  exact finSum_congr fun k => by grind

theorem add_mul (M N K : Mat d) : (M + N) * K = M * K + N * K := by
  refine Mat.ext fun i j => ?_
  simp only [mul_apply, add_apply]
  rw [← finSum_add]
  exact finSum_congr fun k => by grind

theorem mul_smul (c : Rat) (M N : Mat d) : M * (c • N) = c • (M * N) := by
  refine Mat.ext fun i j => ?_
  simp only [mul_apply, smul_apply]
  rw [← finSum_mul_left]
  exact finSum_congr fun k => by grind

theorem smul_mul (c : Rat) (M N : Mat d) : (c • M) * N = c • (M * N) := by
  refine Mat.ext fun i j => ?_
  simp only [mul_apply, smul_apply]
  rw [← finSum_mul_left]
  exact finSum_congr fun k => by grind

theorem one_mul (M : Mat d) : 1 * M = M := by
  refine Mat.ext fun i j => ?_
  simp only [mul_apply, one_apply]
  exact finSum_ite_left d i (fun k => M k j)

theorem mul_one (M : Mat d) : M * 1 = M := by
  refine Mat.ext fun i j => ?_
  simp only [mul_apply, one_apply]
  exact finSum_ite_right d j (fun k => M i k)

theorem smul_zero (c : Rat) : c • (0 : Mat d) = 0 := by mat_lin
theorem zero_smul (M : Mat d) : (0 : Rat) • M = 0 := by mat_lin
theorem one_smul (M : Mat d) : (1 : Rat) • M = M := by mat_lin
theorem smul_smul (a b : Rat) (M : Mat d) : a • b • M = (a * b) • M := by mat_lin
theorem smul_add (c : Rat) (M N : Mat d) : c • (M + N) = c • M + c • N := by mat_lin
theorem add_zero (M : Mat d) : M + 0 = M := by mat_lin
theorem zero_add (M : Mat d) : 0 + M = M := by mat_lin
theorem neg_eq_smul (M : Mat d) : -M = (-1 : Rat) • M := by mat_lin
theorem sub_eq (M N : Mat d) : M - N = M + (-1 : Rat) • N := by mat_lin

theorem mul_zero (M : Mat d) : M * 0 = 0 := by
  have h := mul_smul 0 M (0 : Mat d)
  rwa [zero_smul, zero_smul] at h
theorem zero_mul (M : Mat d) : 0 * M = 0 := by
  have h := smul_mul 0 (0 : Mat d) M
  rwa [zero_smul, zero_smul] at h
theorem mul_neg (M N : Mat d) : M * (-N) = -(M * N) := by
  rw [neg_eq_smul, mul_smul, ← neg_eq_smul]
theorem neg_mul (M N : Mat d) : (-M) * N = -(M * N) := by
  rw [neg_eq_smul, smul_mul, ← neg_eq_smul]
theorem mul_sub (M N K : Mat d) : M * (N - K) = M * N - M * K := by
  rw [sub_eq, mul_add, mul_smul, ← sub_eq]
theorem sub_mul (M N K : Mat d) : (M - N) * K = M * K - N * K := by
  rw [sub_eq, add_mul, smul_mul, ← sub_eq]

theorem eq_of_sub_eq_zero {M N : Mat d} (h : M - N = 0) : M = N := by
  refine Mat.ext fun i j => ?_
  have := congrFun (congrFun h i) j
  simp only [sub_apply, zero_apply] at this
  grind

/-! ### Powers -/

theorem pow_zero (M : Mat d) : M ^ 0 = 1 := rfl
theorem pow_succ (M : Mat d) (n : Nat) : M ^ (n + 1) = M ^ n * M := rfl
theorem pow_one (M : Mat d) : M ^ 1 = M := by rw [pow_succ, pow_zero, one_mul]
theorem pow_two (M : Mat d) : M ^ 2 = M * M := by rw [pow_succ, pow_one]

theorem pow_add (M : Mat d) (m : Nat) : ∀ n : Nat, M ^ (m + n) = M ^ m * M ^ n
  | 0 => by rw [pow_zero, mul_one]; rfl
  | n + 1 => by rw [← Nat.add_assoc, pow_succ, pow_add M m n, pow_succ, mul_assoc]

theorem pow_succ' (M : Mat d) (n : Nat) : M ^ (n + 1) = M * M ^ n := by
  rw [Nat.add_comm, pow_add, pow_one]

theorem one_pow : ∀ n : Nat, (1 : Mat d) ^ n = 1
  | 0 => rfl
  | n + 1 => by rw [pow_succ, one_pow n, one_mul]

theorem pow_eq_zero_of_le {M : Mat d} {m n : Nat} (h : M ^ m = 0) (hmn : m ≤ n) :
    M ^ n = 0 := by
  obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le hmn
  rw [pow_add, h, zero_mul]

theorem commute_pow {H M : Mat d} (h : H * M = M * H) : ∀ n : Nat, H * M ^ n = M ^ n * H
  | 0 => by rw [pow_zero, one_mul, mul_one]
  | n + 1 => by rw [pow_succ, ← mul_assoc, commute_pow h n, mul_assoc, h, mul_assoc]

/-! ### Matrix sums -/

theorem matSum_zero (f : Nat → Mat d) : matSum 0 f = 0 := rfl
theorem matSum_succ (n : Nat) (f : Nat → Mat d) : matSum (n + 1) f = matSum n f + f n := rfl

theorem matSum_congr {f g : Nat → Mat d} : ∀ {n : Nat}, (∀ k, k < n → f k = g k) →
    matSum n f = matSum n g
  | 0, _ => rfl
  | n + 1, h => by
      rw [matSum_succ, matSum_succ, h n (by omega), matSum_congr fun k hk => h k (by omega)]

theorem matSum_mul (f : Nat → Mat d) (X : Mat d) : ∀ n,
    matSum n f * X = matSum n (fun k => f k * X)
  | 0 => zero_mul X
  | n + 1 => by rw [matSum_succ, matSum_succ, add_mul, matSum_mul f X n]

theorem mul_matSum (f : Nat → Mat d) (X : Mat d) : ∀ n,
    X * matSum n f = matSum n (fun k => X * f k)
  | 0 => mul_zero X
  | n + 1 => by rw [matSum_succ, matSum_succ, mul_add, mul_matSum f X n]

theorem matSum_sub (f g : Nat → Mat d) : ∀ n,
    matSum n f - matSum n g = matSum n (fun k => f k - g k)
  | 0 => by rw [matSum_zero, matSum_zero, matSum_zero]; mat_lin
  | n + 1 => by
      rw [matSum_succ, matSum_succ, matSum_succ, ← matSum_sub f g n]; mat_lin

/-! ### Absolute value and boundedness -/

theorem ratAbs_nonneg (a : Rat) : 0 ≤ ratAbs a := by unfold ratAbs; grind
theorem ratAbs_add_le (a b : Rat) : ratAbs (a + b) ≤ ratAbs a + ratAbs b := by
  unfold ratAbs; grind
theorem ratAbs_neg (a : Rat) : ratAbs (-a) = ratAbs a := by unfold ratAbs; grind
theorem ratAbs_zero : ratAbs 0 = 0 := by unfold ratAbs; grind
theorem ratAbs_eq_zero {a : Rat} (h : ratAbs a ≤ 0) : a = 0 := by
  unfold ratAbs at h; grind

theorem ratAbs_mul (a b : Rat) : ratAbs (a * b) = ratAbs a * ratAbs b := by
  have key : ∀ x y : Rat, 0 ≤ x → 0 ≤ y → ratAbs (x * y) = x * y := fun x y hx hy => by
    have := Rat.mul_nonneg hx hy
    unfold ratAbs; grind
  have habs : ∀ x : Rat, 0 ≤ x → ratAbs x = x := fun x hx => by unfold ratAbs; grind
  have hneg : ∀ x : Rat, x < 0 → ratAbs x = -x := fun x hx => by unfold ratAbs; grind
  by_cases ha : a < 0 <;> by_cases hb : b < 0
  · rw [hneg a ha, hneg b hb, ← key (-a) (-b) (by grind) (by grind)]; congr 1; grind
  · rw [hneg a ha, habs b (by grind), ← key (-a) b (by grind) (by grind), ← ratAbs_neg]
    congr 1; grind
  · rw [habs a (by grind), hneg b hb, ← key a (-b) (by grind) (by grind), ← ratAbs_neg]
    congr 1; grind
  · rw [habs a (by grind), habs b (by grind), key a b (by grind) (by grind)]

theorem ratAbs_finSum_le (C : Rat) : ∀ (n : Nat) (f : Fin n → Rat),
    (∀ k, ratAbs (f k) ≤ C) → ratAbs (finSum n f) ≤ (n : Rat) * C
  | 0, _, _ => by simp only [finSum, ratAbs_zero]; grind
  | n + 1, f, h => by
      have h1 := ratAbs_finSum_le C n (fun i => f i.castSucc) (fun k => h _)
      have h2 := h (Fin.last n)
      have h3 := ratAbs_add_le (finSum n (fun i => f i.castSucc)) (f (Fin.last n))
      simp only [finSum]
      grind

theorem finSum_nonneg : ∀ (n : Nat) (f : Fin n → Rat), (∀ k, 0 ≤ f k) → 0 ≤ finSum n f
  | 0, _, _ => by simp only [finSum]; grind
  | n + 1, f, h => by
      have h1 := finSum_nonneg n (fun i => f i.castSucc) (fun k => h _)
      have h2 := h (Fin.last n)
      simp only [finSum]; grind

theorem le_finSum : ∀ (n : Nat) (f : Fin n → Rat), (∀ k, 0 ≤ f k) → ∀ i, f i ≤ finSum n f
  | 0, _, _, i => i.elim0
  | n + 1, f, h, i => by
      simp only [finSum]
      refine Fin.lastCases ?_ (fun i => ?_) i
      · have := finSum_nonneg n (fun i => f i.castSucc) (fun k => h _)
        grind
      · have h1 := le_finSum n (fun i => f i.castSucc) (fun k => h _) i
        have h2 := h (Fin.last n)
        grind

theorem mat_bound (M : Mat d) : ∃ B : Rat, ∀ i j, ratAbs (M i j) ≤ B := by
  refine ⟨finSum d fun i => finSum d fun j => ratAbs (M i j), fun i j => ?_⟩
  have h1 := le_finSum d (fun j => ratAbs (M i j)) (fun _ => ratAbs_nonneg _) j
  have h2 := le_finSum d (fun i => finSum d fun j => ratAbs (M i j))
    (fun _ => finSum_nonneg _ _ fun _ => ratAbs_nonneg _) i
  exact Rat.le_trans h1 h2

theorem bounded_const (M : Mat d) : MatSeqBounded (fun _ => M) :=
  let ⟨B, h⟩ := mat_bound M
  ⟨B, fun _ => h⟩

theorem bounded_add {F G : Nat → Mat d} (hF : MatSeqBounded F) (hG : MatSeqBounded G) :
    MatSeqBounded (fun t => F t + G t) := by
  obtain ⟨B, hB⟩ := hF
  obtain ⟨C, hC⟩ := hG
  refine ⟨B + C, fun t i j => ?_⟩
  have := ratAbs_add_le (F t i j) (G t i j)
  have := hB t i j
  have := hC t i j
  simp only [add_apply]; grind

theorem bounded_smul {F : Nat → Mat d} {s : Nat → Rat} (hF : MatSeqBounded F)
    (hs : ∃ C, ∀ t, ratAbs (s t) ≤ C) : MatSeqBounded (fun t => s t • F t) := by
  obtain ⟨B, hB⟩ := hF
  obtain ⟨C, hC⟩ := hs
  refine ⟨C * B, fun t i j => ?_⟩
  simp only [smul_apply, ratAbs_mul]
  exact Rat.le_trans (Rat.mul_le_mul_of_nonneg_right (hC t) (ratAbs_nonneg _))
    (Rat.mul_le_mul_of_nonneg_left (hB t i j) (Rat.le_trans (ratAbs_nonneg _) (hC t)))

theorem bounded_sub {F G : Nat → Mat d} (hF : MatSeqBounded F) (hG : MatSeqBounded G) :
    MatSeqBounded (fun t => F t - G t) := by
  have h := bounded_add hF (bounded_smul (s := fun _ => -1) hG ⟨_, fun _ => Rat.le_refl⟩)
  simpa only [sub_eq] using h

theorem bounded_mul {F G : Nat → Mat d} (hF : MatSeqBounded F) (hG : MatSeqBounded G) :
    MatSeqBounded (fun t => F t * G t) := by
  obtain ⟨B, hB⟩ := hF
  obtain ⟨C, hC⟩ := hG
  refine ⟨(d : Rat) * (B * C), fun t i j => ?_⟩
  simp only [mul_apply]
  refine ratAbs_finSum_le _ _ _ fun k => ?_
  rw [ratAbs_mul]
  exact Rat.le_trans (Rat.mul_le_mul_of_nonneg_right (hB t i k) (ratAbs_nonneg _))
    (Rat.mul_le_mul_of_nonneg_left (hC t k j) (Rat.le_trans (ratAbs_nonneg _) (hB t i k)))

theorem bounded_comp {F : Nat → Mat d} (hF : MatSeqBounded F) (g : Nat → Nat) :
    MatSeqBounded (fun t => F (g t)) :=
  let ⟨B, h⟩ := hF
  ⟨B, fun t => h (g t)⟩

/-- A periodic matrix sequence is bounded. -/
theorem bounded_of_periodic {F : Nat → Mat d} {p : Nat} (hp : p > 0)
    (h : ∀ t, F (t + p) = F t) : MatSeqBounded F := by
  have hfin : ∀ n, ∃ B : Rat, ∀ t, t < n → ∀ i j, ratAbs (F t i j) ≤ B := by
    intro n
    induction n with
    | zero => exact ⟨0, fun t ht => absurd ht (by omega)⟩
    | succ n ih =>
      obtain ⟨B, hB⟩ := ih
      obtain ⟨C, hC⟩ := mat_bound (F n)
      refine ⟨if B ≤ C then C else B, fun t ht i j => ?_⟩
      by_cases htn : t = n
      · subst htn; have := hC i j; grind
      · have := hB t (by omega) i j; grind
  obtain ⟨B, hB⟩ := hfin p
  refine ⟨B, fun t => ?_⟩
  induction t using Nat.strongRecOn with
  | ind t ih =>
    by_cases ht : t < p
    · exact hB t ht
    · have := h (t - p)
      rw [show t - p + p = t by omega] at this
      rw [this]
      exact ih (t - p) (by omega)

/-! ### Newton series: a bounded one is constant -/

/-- Binomial coefficients (`Init` has none). -/
def natChoose : Nat → Nat → Nat
  | _, 0 => 1
  | 0, _ + 1 => 0
  | n + 1, k + 1 => natChoose n k + natChoose n (k + 1)

theorem natChoose_zero_right (n : Nat) : natChoose n 0 = 1 := by cases n <;> rfl

theorem natChoose_one_right : ∀ n, natChoose n 1 = n
  | 0 => rfl
  | n + 1 => by
      show natChoose n 0 + natChoose n 1 = n + 1
      rw [natChoose_zero_right, natChoose_one_right n]; omega

theorem natChoose_succ (t k : Nat) :
    (natChoose (t + 1) (k + 1) : Rat) = natChoose t k + natChoose t (k + 1) := by
  show ((natChoose t k + natChoose t (k + 1) : Nat) : Rat) = _
  exact Rat.natCast_add _ _

def ratSum : Nat → (Nat → Rat) → Rat
  | 0, _ => 0
  | n + 1, f => ratSum n f + f n

theorem ratSum_succ (n : Nat) (f : Nat → Rat) : ratSum (n + 1) f = ratSum n f + f n := rfl

theorem matSum_apply (f : Nat → Mat d) (i j : Fin d) : ∀ n,
    matSum n f i j = ratSum n (fun k => f k i j)
  | 0 => rfl
  | n + 1 => by rw [matSum_succ, add_apply, matSum_apply f i j n]; rfl

theorem exists_nat_gt (q : Rat) : ∃ n : Nat, q < n := by
  refine ⟨q.num.toNat + 1, ?_⟩
  rw [Rat.lt_iff]
  have h1 : (1 : Int) ≤ q.den := by have := q.den_pos; omega
  have h2 : q.num < ((q.num.toNat + 1 : Nat) : Int) := by omega
  have h3 : ((q.num.toNat + 1 : Nat) : Int) * 1 ≤ ((q.num.toNat + 1 : Nat) : Int) * q.den :=
    Int.mul_le_mul_of_nonneg_left h1 (by omega)
  simp only [Rat.num_natCast, Rat.den_natCast]
  omega

theorem linear_bounded {a b B : Rat} (h : ∀ t : Nat, ratAbs (a + t * b) ≤ B) : b = 0 := by
  refine Classical.byContradiction fun hb => ?_
  have hpos : 0 < ratAbs b := by unfold ratAbs; grind
  obtain ⟨n, hn⟩ := exists_nat_gt ((B + ratAbs a) / ratAbs b)
  rw [Rat.div_lt_iff hpos] at hn
  have h1 := h n
  have h2 := ratAbs_add_le (a + n * b) (-a)
  rw [show a + (n : Rat) * b + -a = n * b by grind, ratAbs_mul, ratAbs_neg] at h2
  have h3 : ratAbs (n : Rat) = n := by
    have := @Rat.natCast_nonneg n
    unfold ratAbs; grind
  rw [h3] at h2
  grind

theorem ratSum_delta (c : Nat → Rat) (t : Nat) : ∀ N,
    ratSum (N + 1) (fun k => natChoose (t + 1) k * c k) -
      ratSum (N + 1) (fun k => natChoose t k * c k) =
      ratSum N (fun k => natChoose t k * c (k + 1))
  | 0 => by simp only [ratSum, natChoose_zero_right]; grind
  | N + 1 => by
      have ih := ratSum_delta c t N
      have := natChoose_succ t N
      rw [ratSum_succ (N + 1), ratSum_succ (N + 1) (fun k => (natChoose t k : Rat) * c k),
        ratSum_succ N (fun k => (natChoose t k : Rat) * c (k + 1))]
      grind

theorem newton_bounded_scalar : ∀ (m : Nat) (c : Nat → Rat),
    (∃ B, ∀ t : Nat, ratAbs (ratSum (m + 1) (fun k => natChoose t k * c k)) ≤ B) →
    ∀ k, 1 ≤ k → k ≤ m → c k = 0
  | 0, _, _, k, h1, h2 => absurd h2 (by omega)
  | m + 1, c, ⟨B, hB⟩, k, h1, h2 => by
      have htail : ∀ k, 1 ≤ k → k ≤ m → c (k + 1) = 0 := by
        refine newton_bounded_scalar m (fun k => c (k + 1)) ⟨B + B, fun t => ?_⟩
        rw [← ratSum_delta c t (m + 1), Rat.sub_eq_add_neg]
        have a1 := hB t
        have a2 := hB (t + 1)
        have a3 := ratAbs_add_le (ratSum (m + 1 + 1) (fun k => natChoose (t + 1) k * c k))
          (-ratSum (m + 1 + 1) (fun k => natChoose t k * c k))
        rw [ratAbs_neg] at a3
        grind
      have hlin : ∀ (t n : Nat), n ≤ m →
          ratSum (n + 2) (fun k => natChoose t k * c k) = c 0 + t * c 1 := by
        intro t n hn
        induction n with
        | zero => simp only [ratSum, natChoose_zero_right, natChoose_one_right]; grind
        | succ n ih =>
          rw [ratSum, ih (by omega), htail (n + 1) (by omega) (by omega)]; grind
      have h1' : c 1 = 0 := linear_bounded (a := c 0) (B := B) fun t => by
        rw [← hlin t m (Nat.le_refl m)]; exact hB t
      match k, h1 with
      | 1, _ => exact h1'
      | k + 2, _ => exact htail (k + 1) (by omega) (by omega)

/-- Step 1: a bounded matrix Newton series has no coefficient beyond the constant one. -/
theorem newton_bounded {C : Nat → Mat d} {N : Nat}
    (h : MatSeqBounded (fun t => matSum N (fun k => (natChoose t k : Rat) • C k)))
    {k : Nat} (h1 : 1 ≤ k) (h2 : k < N) : C k = 0 := by
  obtain ⟨B, hB⟩ := h
  refine Mat.ext fun i j => ?_
  obtain ⟨m, rfl⟩ : ∃ m, N = m + 1 := ⟨N - 1, by omega⟩
  refine newton_bounded_scalar m (fun k => C k i j) ⟨B, fun t => ?_⟩ k h1 (by omega)
  have h : ratAbs (matSum (m + 1) (fun k => (natChoose t k : Rat) • C k) i j) ≤ B := hB t i j
  rwa [matSum_apply] at h

theorem matSum_pascal (C : Nat → Mat d) (t : Nat) : ∀ n,
    matSum (n + 1) (fun k => (natChoose (t + 1) k : Rat) • C k) =
      matSum (n + 1) (fun k => (natChoose t k : Rat) • C k) +
        matSum n (fun k => (natChoose t k : Rat) • C (k + 1))
  | 0 => by
      simp only [matSum_succ, matSum_zero, natChoose_zero_right]; mat_lin
  | n + 1 => by
      rw [matSum_succ, matSum_pascal C t n, matSum_succ (n + 1),
        matSum_succ n (fun k => (natChoose t k : Rat) • C (k + 1)), natChoose_succ]
      mat_lin

/-- The Newton expansion `(1 + X)^t = sum_k binom(t, k) X^k` for nilpotent `X`. -/
theorem newton_pow {X : Mat d} {n : Nat} (hX : X ^ (n + 1) = 0) : ∀ t,
    (1 + X) ^ t = matSum (n + 1) (fun k => (natChoose t k : Rat) • X ^ k)
  | 0 => by
      have : ∀ n, matSum (n + 1) (fun k => (natChoose 0 k : Rat) • X ^ k) = 1 := by
        intro n
        induction n with
        | zero =>
          rw [matSum_succ, matSum_zero, pow_zero, zero_add]; exact one_smul 1
        | succ n ih =>
          rw [matSum_succ, ih, show ((natChoose 0 (n + 1) : Nat) : Rat) = 0 from rfl,
            zero_smul, add_zero]
      rw [this n, pow_zero]
  | t + 1 => by
      have h : matSum (n + 1) (fun k => (natChoose t k : Rat) • X ^ k) * X =
          matSum n (fun k => (natChoose t k : Rat) • X ^ (k + 1)) := by
        rw [matSum_mul, matSum_succ, smul_mul, ← pow_succ, hX, smul_zero, add_zero]
        exact matSum_congr fun k _ => by rw [smul_mul, ← pow_succ]
      rw [pow_succ, newton_pow hX t, mul_add, mul_one, h, matSum_pascal]

end X1Coboundary
