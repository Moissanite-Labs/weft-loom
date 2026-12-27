import RigidityCollapse.Rigidity
/-
Joints on a quadric. A bipartite framework whose joints lie on a quadric has a flex, although a count of
members may predict none. For `K_{3,3}` in the plane the conic is also necessary.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

section Quadric
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {V ε : Type} [Enum V] [DecidableEq V] [Enum ε] {d : Nat}

/-- `x · M x + 2 b · x + c`. -/
def quadric (M : Fin d → Fin d → K) (b : Fin d → K) (c : K) (x : Fin d → K) : K :=
  (sum fun i => x i * sum fun j => M i j * x j) + 2 * (sum fun i => b i * x i) + c

/-- Half the gradient of the quadric at each joint, with sign `s i`. -/
def gradFlex (M : Fin d → Fin d → K) (b : Fin d → K) (s : V → K) (p : V × Fin d → K) : V × Fin d → K :=
  fun x => s x.1 * ((sum fun j => M x.2 j * p (x.1, j)) + b x.2)

theorem quadric_sub {M : Fin d → Fin d → K} (hM : ∀ i j, M i j = M j i) (b : Fin d → K) (c : K)
    (x y : Fin d → K) :
    (sum fun i => (x i - y i) * (((sum fun j => M i j * x j) + b i) + ((sum fun j => M i j * y j) + b i)))
      = quadric M b c x - quadric M b c y := by
  have swap : (sum fun i => x i * sum fun j => M i j * y j) = sum fun i => y i * sum fun j => M i j * x j := by
    rw [sum_congr (g := fun i => sum fun j => x i * (M i j * y j)) fun i => (mul_sum _ _).symm, sum_comm]
    exact sum_congr fun j => by rw [← mul_sum]; exact sum_congr fun i => by rw [hM i j]; grind
  rw [sum_congr (g := fun i => ((x i * sum fun j => M i j * x j) + 2 * (b i * x i))
      + (((x i * sum fun j => M i j * y j) - (y i * sum fun j => M i j * x j))
      - ((y i * sum fun j => M i j * y j) + 2 * (b i * y i)))) fun i => by grind,
    sum_add, sum_add, sum_sub, sum_sub, sum_add, swap, mul_sum, mul_sum]
  unfold quadric; grind

/-- **Quadric flex.** If every member joins a joint of sign `+1` to one of sign `-1` and all joints lie on one
quadric, then moving along the signed gradient changes no length to first order. Any dimension, any graph. -/
theorem quadric_motion {G : Graph V ε} {p : V × Fin d → K} {M : Fin d → Fin d → K} {b : Fin d → K} {c : K}
    {s : V → K} (hM : ∀ i j, M i j = M j i) (on : ∀ i, quadric M b c (fun j => p (i, j)) = 0)
    (two : ∀ e, s (G.a e) = -s (G.b e)) : Motion G p (gradFlex M b s p) := by
  rw [motion_iff]
  intro e
  have q := quadric_sub hM b c (fun j => p (G.a e, j)) (fun j => p (G.b e, j))
  rw [on, on] at q
  show sum (fun i => (p (G.a e, i) - p (G.b e, i)) * (gradFlex M b s p (G.a e, i) - gradFlex M b s p (G.b e, i))) = 0
  unfold gradFlex
  rw [sum_congr (g := fun i => s (G.a e) * ((p (G.a e, i) - p (G.b e, i)) *
    (((sum fun j => M i j * p (G.a e, j)) + b i) + ((sum fun j => M i j * p (G.b e, j)) + b i)))) fun i => by
      rw [two e]; grind, mul_sum, q]
  grind

/-- The flex is not trivial as soon as two joints of equal sign differ by a direction off the quadric's cone. -/
theorem quadric_not_triv {p : V × Fin d → K} {M : Fin d → Fin d → K} {b : Fin d → K} {s : V → K} {i j : V}
    (si : s i ≠ 0) (sij : s i = s j)
    (off : (sum fun x => (p (i, x) - p (j, x)) * sum fun y => M x y * (p (i, y) - p (j, y))) ≠ 0) :
    ¬ Triv p (gradFlex M b s p) := by
  intro h
  have t := triv_pair h i j
  rw [sum_congr (g := fun x => s i * ((p (i, x) - p (j, x)) * sum fun y => M x y * (p (i, y) - p (j, y)))) fun x => by
    rw [sum_congr (f := fun y => M x y * (p (i, y) - p (j, y))) (g := fun y => M x y * p (i, y) - M x y * p (j, y))
      fun y => by grind, sum_sub]
    unfold gradFlex; rw [← sij]; grind, mul_sum] at t
  grind

end Quadric

/-! ### Complete bipartite frameworks -/

/-- `K_{m,n}`. -/
def bip (m n : Nat) : Graph (Fin m ⊕ Fin n) (Fin m × Fin n) := ⟨fun e => .inl e.1, fun e => .inr e.2⟩

section Bipartite
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- **`K_{3,3}` on a conic.** The member count predicts `m - s = 0`, and on a conic both numbers are at least
one: a flex and a self-stress appear together. -/
theorem k33_on_conic {p : (Fin 3 ⊕ Fin 3) × Fin 2 → K} {M : Fin 2 → Fin 2 → K} {b : Fin 2 → K} {c : K}
    (hM : ∀ i j, M i j = M j i) (on : ∀ i, quadric M b c (fun j => p (i, j)) = 0) {i j : Fin 3}
    (off : (sum fun x => (p (.inl i, x) - p (.inl j, x)) *
      sum fun y => M x y * (p (.inl i, y) - p (.inl j, y))) ≠ 0) {m s : Nat}
    (hm : Flexes (bip 3 3) p m) (hs : Stresses (bip 3 3) p s) : m = s ∧ 1 ≤ m := by
  have ne : p (.inl i, 0) ≠ p (.inl j, 0) ∨ p (.inl i, 1) ≠ p (.inl j, 1) := by
    refine Classical.byContradiction fun no => off ?_
    refine sum_eq_zero fun x => ?_
    have : p (.inl i, x) = p (.inl j, x) := match x with | 0 => by grind | 1 => by grind
    rw [this]; grind
  have l := maxwell_calladine (faithful_plane ne) hm hs
  simp only [card_sum, card_prod, card_fin] at l
  have := (flexes_pos_iff hm).2 ⟨_, quadric_motion (G := bip 3 3) (s := Sum.elim (fun _ => 1) fun _ => -1) hM on
    fun e => by simp only [bip, Sum.elim]; grind,
    quadric_not_triv (i := .inl i) (j := .inl j) (by simp only [Sum.elim]; grind) rfl off⟩
  omega

/-! ### The conic is necessary -/

/-- Homogeneous coordinates `(x, y, 1)`. -/
def hat (p : (Fin 3 ⊕ Fin 3) × Fin 2 → K) (i : Fin 3 ⊕ Fin 3) : Fin 3 → K
  | 0 => p (i, 0)
  | 1 => p (i, 1)
  | 2 => 1

/-- Values of the six quadratic monomials at the six joints. -/
def monomials (p : (Fin 3 ⊕ Fin 3) × Fin 2 → K) : Fin 3 ⊕ Fin 3 → Pair 3 → K :=
  fun i k => hat p i k.1.1 * hat p i k.1.2

/-- Some conic (a nonzero quadratic polynomial) vanishes at all six joints. -/
def OnConic (p : (Fin 3 ⊕ Fin 3) × Fin 2 → K) : Prop :=
  ∃ c, Ker (monomials p) c ∧ ∃ k, c k ≠ 0

/-- A dependence between the six squares of the homogeneous coordinate vectors. -/
def SquareDependence (p : (Fin 3 ⊕ Fin 3) × Fin 2 → K) (r : Fin 3 ⊕ Fin 3 → K) : Prop :=
  ∀ a b, (sum fun i => r i * (hat p i a * hat p i b)) = 0

/-- Six points lie on a conic exactly when their squares are dependent: a `6 × 6` matrix and its transpose have
kernels of equal dimension. -/
theorem conic_iff_dependence (p : (Fin 3 ⊕ Fin 3) × Fin 2 → K) :
    OnConic p ↔ ∃ r, SquareDependence p r ∧ ∃ i, r i ≠ 0 := by
  obtain ⟨k, hk⟩ := exists_dim (ker_subspace (monomials p))
  obtain ⟨l, hl⟩ := exists_dim (ker_subspace (tr (monomials p)))
  have e := index_law _ hk hl
  rw [card_sum, card_fin, show card (Pair 3) = 6 from rfl] at e
  have e : k = l := by omega
  subst e
  unfold OnConic
  rw [← dim_pos_iff (ker_subspace _) hk, dim_pos_iff (ker_subspace _) hl]
  constructor
  · rintro ⟨r, h, n⟩
    refine ⟨r, fun a b => ?_, n⟩
    by_cases le : a ≤ b
    · rw [← h ⟨(a, b), le⟩]
      exact sum_congr (g := fun i => hat p i a * hat p i b * r i) fun i => by grind
    · rw [← h ⟨(b, a), by simp; omega⟩]
      exact sum_congr (g := fun i => hat p i b * hat p i a * r i) fun i => by grind
  · rintro ⟨r, h, n⟩
    refine ⟨r, fun x => ?_, n⟩
    rw [← h x.1.1 x.1.2]
    exact sum_congr (f := fun i => hat p i x.1.1 * hat p i x.1.2 * r i) fun i => by grind

/-- Balance of a member force distribution of `K_{3,3}`, in homogeneous coordinates. -/
theorem k33_stress_iff (p : (Fin 3 ⊕ Fin 3) × Fin 2 → K) (w : Fin 3 × Fin 3 → K) :
    Stress (bip 3 3) p w ↔
      (∀ i a, (sum fun j => w (i, j) * hat p (.inr j) a) = (sum fun j => w (i, j)) * hat p (.inl i) a) ∧
      ∀ j a, (sum fun i => w (i, j) * hat p (.inl i) a) = (sum fun i => w (i, j)) * hat p (.inr j) a := by
  have left : ∀ i c, app (tr (rig (bip 3 3) p)) w (.inl i, c)
      = (sum fun j => w (i, j)) * p (.inl i, c) - sum fun j => w (i, j) * p (.inr j, c) := by
    intro i c
    show sum (fun e => rig (bip 3 3) p e (.inl i, c) * w e) = _
    rw [sum_prod, ← sum_mul, ← sum_sub, ← sum_ite_eq i fun a =>
      sum fun j => w (a, j) * p (.inl a, c) - w (a, j) * p (.inr j, c)]
    refine sum_congr fun a => ?_
    by_cases h : a = i
    · subst h; simp only [ite_true]
      exact sum_congr fun j => by simp [rig, bip, diff]; grind
    · have : ¬ i = a := fun e => h e.symm
      simp only [h, ite_false]; exact sum_eq_zero fun j => by simp [rig, bip, this]; grind
  have right : ∀ j c, app (tr (rig (bip 3 3) p)) w (.inr j, c)
      = (sum fun i => w (i, j)) * p (.inr j, c) - sum fun i => w (i, j) * p (.inl i, c) := by
    intro j c
    show sum (fun e => rig (bip 3 3) p e (.inr j, c) * w e) = _
    rw [sum_prod, sum_comm, ← sum_mul, ← sum_sub, ← sum_ite_eq j fun b =>
      sum fun i => w (i, b) * p (.inr b, c) - w (i, b) * p (.inl i, c)]
    refine sum_congr fun b => ?_
    by_cases h : b = j
    · subst h; simp only [ite_true]
      exact sum_congr fun i => by simp [rig, bip, diff]; grind
    · have : ¬ j = b := fun e => h e.symm
      simp only [h, ite_false]; exact sum_eq_zero fun i => by simp [rig, bip, this]; grind
  constructor
  · intro h
    refine ⟨fun i a => ?_, fun j a => ?_⟩
    · have h0 := left i 0; have h1 := left i 1
      rw [h (.inl i, 0)] at h0; rw [h (.inl i, 1)] at h1
      match a with
      | 0 => simp only [hat]; grind
      | 1 => simp only [hat]; grind
      | 2 => simp only [hat]; rw [sum_mul]
    · have h0 := right j 0; have h1 := right j 1
      rw [h (.inr j, 0)] at h0; rw [h (.inr j, 1)] at h1
      match a with
      | 0 => simp only [hat]; grind
      | 1 => simp only [hat]; grind
      | 2 => simp only [hat]; rw [sum_mul]
  · rintro ⟨h1, h2⟩ ⟨i | j, c⟩
    · rw [left]
      match c with
      | 0 => have := h1 i 0; simp only [hat] at this; grind
      | 1 => have := h1 i 1; simp only [hat] at this; grind
    · rw [right]
      match c with
      | 0 => have := h2 j 0; simp only [hat] at this; grind
      | 1 => have := h2 j 1; simp only [hat] at this; grind

/-- The first three joints are not on one line. -/
def Triangle (p : (Fin 3 ⊕ Fin 3) × Fin 2 → K) : Prop :=
  ∀ u : Fin 3 → K, (∀ a, (sum fun i => u i * hat p (.inl i) a) = 0) → ∀ i, u i = 0

/-- **`K_{3,3}` theorem.** If the first three joints form a triangle, then `K_{3,3}` carries a self-stress exactly
when its six joints lie on a conic. -/
theorem k33_stress_iff_conic {p : (Fin 3 ⊕ Fin 3) × Fin 2 → K} (T : Triangle p) :
    (∃ w, Stress (bip 3 3) p w ∧ ∃ e, w e ≠ 0) ↔ OnConic p := by
  rw [conic_iff_dependence]
  constructor
  · rintro ⟨w, hw, ⟨i0, j0⟩, n⟩
    obtain ⟨h1, h2⟩ := (k33_stress_iff p w).1 hw
    refine ⟨Sum.elim (fun i => sum fun j => w (i, j)) fun j => -sum fun i => w (i, j), fun a b => ?_, ?_⟩
    · rw [sum_sum]; simp only [Sum.elim]
      rw [sum_congr (g := fun i => sum fun j => w (i, j) * (hat p (.inr j) a * hat p (.inl i) b)) fun i => by
          rw [show (sum fun j => w (i, j)) * (hat p (.inl i) a * hat p (.inl i) b)
            = ((sum fun j => w (i, j)) * hat p (.inl i) a) * hat p (.inl i) b by grind, ← h1, ← sum_mul]
          exact sum_congr fun j => by grind,
        sum_congr (f := fun j => (-sum fun i => w (i, j)) * _)
          (g := fun j => -sum fun i => w (i, j) * (hat p (.inr j) a * hat p (.inl i) b)) fun j => by
          rw [show (-sum fun i => w (i, j)) * (hat p (.inr j) a * hat p (.inr j) b)
            = -(((sum fun i => w (i, j)) * hat p (.inr j) b) * hat p (.inr j) a) by grind, ← h2, ← sum_mul]
          exact congrArg (- ·) (sum_congr fun i => by grind), sum_neg, sum_comm]
      grind
    · refine Classical.byContradiction fun no => n ?_
      refine T (fun i => w (i, j0)) (fun a => ?_) i0
      rw [h2]
      have : -(sum fun i => w (i, j0)) = 0 := Classical.byContradiction fun e => no ⟨.inr j0, e⟩
      rw [show (sum fun i => w (i, j0)) = 0 by grind]; grind
  · rintro ⟨r, hr, i0, n⟩
    -- the first triangle is a basis, so the other three joints have coordinates in it
    have coords : ∀ j : Fin 3, ∃ c : Fin 3 → K, ∀ a, (sum fun i => c i * hat p (.inl i) a) = hat p (.inr j) a := by
      intro j
      obtain ⟨c, hc⟩ := (solvable_iff (fun a i => hat p (.inl i) a) (hat p (.inr j))).2 fun s hs => by
        have z : ∀ i, s i = 0 := by
          -- a square matrix with trivial kernel has a transpose with trivial kernel
          obtain ⟨k, hk⟩ := exists_dim (ker_subspace fun a i => hat p (.inl i) a)
          obtain ⟨l, hl⟩ := exists_dim (ker_subspace (tr fun a i => hat p (.inl i) a))
          have e := index_law _ hk hl
          have k0 : ¬ 0 < k := fun h => by
            obtain ⟨v, hv, x, hx⟩ := (dim_pos_iff (ker_subspace _) hk).1 h
            exact hx (T v (fun a =>
              (sum_congr (g := fun i => hat p (.inl i) a * v i) fun i => by grind).trans (hv a)) x)
          intro i
          refine Classical.byContradiction fun e' => ?_
          have := (dim_pos_iff (ker_subspace _) hl).2 ⟨s, hs, i, e'⟩
          omega
        rw [show s = fun _ => 0 from funext z, dot_comm, dot_zero]
      exact ⟨c, fun a =>
        (sum_congr (g := fun i => hat p (.inl i) a * c i) fun i => by grind).trans (hc a)⟩
    let c : Fin 3 → Fin 3 → K := fun j => Classical.choose (coords j)
    have hc : ∀ j a, (sum fun i => c j i * hat p (.inl i) a) = hat p (.inr j) a := fun j =>
      Classical.choose_spec (coords j)
    have one : ∀ j, (sum fun i => c j i) = 1 := fun j => by
      have := hc j 2; simp only [hat] at this
      rw [← this]; exact sum_congr fun i => by grind
    -- rows: use the dependence, expanded in the triangle basis
    have row : ∀ i a, r (.inl i) * hat p (.inl i) a + (sum fun j => r (.inr j) * c j i * hat p (.inr j) a) = 0 := by
      intro i a
      refine T (fun i => r (.inl i) * hat p (.inl i) a + sum fun j => r (.inr j) * c j i * hat p (.inr j) a)
        (fun b => ?_) i
      rw [← hr a b, sum_sum, sum_congr (g := fun i => r (.inl i) * (hat p (.inl i) a * hat p (.inl i) b)
        + sum fun j => r (.inr j) * hat p (.inr j) a * (c j i * hat p (.inl i) b)) fun i => by
          rw [show (r (.inl i) * hat p (.inl i) a + sum fun j => r (.inr j) * c j i * hat p (.inr j) a) * hat p (.inl i) b
            = r (.inl i) * (hat p (.inl i) a * hat p (.inl i) b)
              + (sum fun j => r (.inr j) * c j i * hat p (.inr j) a) * hat p (.inl i) b by grind, ← sum_mul]
          exact congrArg _ (sum_congr fun j => by grind), sum_add,
        sum_comm (fun i j => r (.inr j) * hat p (.inr j) a * (c j i * hat p (.inl i) b))]
      refine congrArg _ (sum_congr fun j => ?_)
      rw [mul_sum, hc]; grind
    refine ⟨fun e => r (.inr e.2) * c e.2 e.1, (k33_stress_iff p _).2 ⟨fun i a => ?_, fun j a => ?_⟩, ?_⟩
    · have h1 := row i a
      have h2 := row i 2
      simp only [hat] at h2
      rw [sum_congr (f := fun j => r (.inr j) * c j i * 1) (g := fun j => r (.inr j) * c j i) fun j => by grind] at h2
      grind
    · show (sum fun i => r (.inr j) * c j i * hat p (.inl i) a) = (sum fun i => r (.inr j) * c j i) * _
      rw [sum_congr (g := fun i => r (.inr j) * (c j i * hat p (.inl i) a)) fun i => by grind, mul_sum, hc, mul_sum, one]
      grind
    · refine Classical.byContradiction fun no => n ?_
      have z : ∀ j i, r (.inr j) * c j i = 0 := fun j i => Classical.byContradiction fun e => no ⟨(i, j), e⟩
      have rj : ∀ j, r (.inr j) = 0 := fun j => by
        have := mul_sum (r (.inr j)) (c j)
        rw [sum_eq_zero (z j), one] at this; grind
      cases i0 with
      | inr j => exact rj j
      | inl i =>
        have := row i 2
        rw [sum_eq_zero fun j => by rw [z]; grind] at this
        simp only [hat] at this; grind

/-- With the count, the same condition decides infinitesimal rigidity. -/
theorem k33_rigid_iff {p : (Fin 3 ⊕ Fin 3) × Fin 2 → K} (T : Triangle p) (F : Faithful p) :
    (∀ v, Motion (bip 3 3) p v → Triv p v) ↔ ¬ OnConic p := by
  obtain ⟨m, hm⟩ := flexes_exist (bip 3 3) p
  obtain ⟨s, hs⟩ := stresses_exist (bip 3 3) p
  have l := maxwell_calladine F hm hs
  simp only [card_sum, card_prod, card_fin] at l
  have a := flexes_pos_iff hm
  have b := stresses_pos_iff hs
  rw [k33_stress_iff_conic T] at b
  rw [← b]
  constructor
  · intro h k
    obtain ⟨v, hv, n⟩ := a.1 (by omega)
    exact n (h v hv)
  · intro h v hv
    exact Classical.byContradiction fun n => h (by have := a.2 ⟨v, hv, n⟩; omega)

end Bipartite
end RigidityCollapse
