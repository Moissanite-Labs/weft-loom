import RigidityCollapse.Prestress
/-
Positive definite forms with exact `L D Lᵀ` certificates, and their use on the flex space.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

section Forms
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {η : Type} [Enum η]

/-- Quadratic form `x · H x`. -/
def quad (H : η → η → K) (x : η → K) : K := sum fun i => x i * sum fun j => H i j * x j

def PosDef (H : η → η → K) : Prop := ∀ x, (∃ i, x i ≠ 0) → 0 < quad H x

/-- `H = L D Lᵀ` with unit lower triangular `L`. -/
structure LDL {n : Nat} (H L : Fin n → Fin n → K) (D : Fin n → K) : Prop where
  one : ∀ i, L i i = 1
  lower : ∀ i k, i < k → L i k = 0
  prod : ∀ i j, H i j = sum fun k => L i k * D k * L j k

/-- The form is a sum of squares with the pivots as weights. -/
theorem LDL.squares {n : Nat} {H L : Fin n → Fin n → K} {D : Fin n → K} (h : LDL H L D) (x : Fin n → K) :
    quad H x = sum fun k => D k * ((sum fun i => L i k * x i) * sum fun i => L i k * x i) := by
  unfold quad
  rw [sum_congr (g := fun i => sum fun k => D k * (L i k * x i) * sum fun j => L j k * x j) fun i => by
    rw [sum_congr (g := fun j => sum fun k => D k * L i k * (L j k * x j)) fun j => by
      rw [h.prod, ← sum_mul]; exact sum_congr fun k => by grind, sum_comm, ← mul_sum]
    exact sum_congr fun k => by rw [mul_sum]; grind, sum_comm]
  exact sum_congr fun k => by
    rw [sum_mul, mul_sum]; grind

/-- A nonzero vector has a last nonzero entry. -/
theorem last_nonzero {n : Nat} {x : Fin n → K} (h : ∃ i, x i ≠ 0) : ∃ i, x i ≠ 0 ∧ ∀ j, i < j → x j = 0 := by
  have go : ∀ m, ∀ i : Fin n, x i ≠ 0 → n - i.1 ≤ m → ∃ i, x i ≠ 0 ∧ ∀ j, i < j → x j = 0 := by
    intro m
    induction m with
    | zero => intro i _ h; have := i.2; omega
    | succ m ih =>
      intro i hi hm
      by_cases q : ∃ j, i < j ∧ x j ≠ 0
      · obtain ⟨j, ij, hj⟩ := q
        exact ih j hj (by have : i.1 < j.1 := ij; omega)
      · exact ⟨i, hi, fun j ij => Classical.byContradiction fun e => q ⟨j, ij, e⟩⟩
  obtain ⟨i, hi⟩ := h
  exact go _ i hi (Nat.le_refl _)

/-- A triangular change of variables loses nothing. -/
theorem LDL.injective {n : Nat} {H L : Fin n → Fin n → K} {D : Fin n → K} (h : LDL H L D) {x : Fin n → K}
    (hx : ∃ i, x i ≠ 0) : ∃ k, (sum fun i => L i k * x i) ≠ 0 := by
  obtain ⟨k, hk, z⟩ := last_nonzero hx
  refine ⟨k, ?_⟩
  rw [sum_congr (g := fun i => if i = k then x i else 0) fun i => by
    by_cases e : i = k
    · subst e; rw [h.one]; simp; grind
    · simp only [e, ite_false]
      rcases Nat.lt_or_gt_of_ne (fun q => e (Fin.ext q)) with l | l
      · rw [h.lower i k l]; grind
      · rw [z i l]; grind, sum_ite_eq]
  exact hk

/-- **Positive pivots prove positive definiteness.** -/
theorem LDL.posDef {n : Nat} {H L : Fin n → Fin n → K} {D : Fin n → K} (h : LDL H L D) (hD : ∀ k, 0 < D k) :
    PosDef H := by
  intro x hx
  obtain ⟨k, hk⟩ := h.injective hx
  rw [h.squares]
  exact sum_pos (fun k => mul_nonneg (by have := hD k; grind) (sq_nonneg _)) (mul_pos (hD k) (sq_pos hk))

theorem LDL.nonneg {n : Nat} {H L : Fin n → Fin n → K} {D : Fin n → K} (h : LDL H L D) (hD : ∀ k, 0 ≤ D k)
    (x : Fin n → K) : 0 ≤ quad H x := by
  rw [h.squares]; exact sum_nonneg fun k => mul_nonneg (hD k) (sq_nonneg _)

/-- **Sylvester's criterion for two variables.** -/
theorem sylvester_two {a b c : K} :
    (∀ x y : K, (x ≠ 0 ∨ y ≠ 0) → 0 < a * (x * x) + 2 * b * (x * y) + c * (y * y)) ↔ 0 < a ∧ 0 < a * c - b * b := by
  constructor
  · intro h
    have ha : 0 < a := by have := h 1 0 (.inl (by grind)); grind
    refine ⟨ha, ?_⟩
    have := h (-b) a (.inr (by grind))
    exact pos_of_mul_pos ha (by grind)
  · rintro ⟨ha, hd⟩ x y n
    refine pos_of_mul_pos ha ?_
    have e : a * (a * (x * x) + 2 * b * (x * y) + c * (y * y))
      = (a * x + b * y) * (a * x + b * y) + (a * c - b * b) * (y * y) := by grind
    rw [e]
    have s := sq_nonneg (a * x + b * y)
    by_cases hy : y = 0
    · subst hy
      have : a * x ≠ 0 := by grind
      have := sq_pos this; grind
    · have := mul_pos hd (sq_pos hy); grind

/-- Independent vectors stay independent when a positive definite form is evaluated on them. -/
theorem energy_comb {V ε δ : Type} [Enum V] [DecidableEq V] [Enum ε] [Enum δ] (G : Graph V ε) (w : ε → K)
    (f : η → V × δ → K) (c : η → K) :
    energy G w (fun x => sum fun i => c i * f i x) = quad (fun i j => bilin G w (f i) (f j)) c := by
  have lin : ∀ u : V × δ → K, bilin G w u (fun x => sum fun i => c i * f i x) = sum fun i => c i * bilin G w u (f i) := by
    intro u
    show bilin G w u (fun x => lsum Enum.elems fun i => c i * f i x) = lsum Enum.elems fun i => c i * bilin G w u (f i)
    generalize (Enum.elems : List η) = l
    induction l with
    | nil =>
      refine sum_eq_zero fun e => ?_
      rw [show dot (diff G u e) (diff G (fun x => lsum [] fun i => c i * f i x) e) = 0 from
        sum_eq_zero fun a => by unfold diff; simp only [lsum]; grind]
      grind
    | cons i l ih => simp only [lsum]; rw [bilin_add, bilin_smul, ih]
  unfold energy quad
  rw [lin]
  exact sum_congr fun i => by
    rw [bilin_comm, lin]; exact congrArg _ (sum_congr fun j => by grind)

/-- **From a certificate to stability.** A complete list of flexes and a positive definite table of their mutual
energies show that the prestress stabilizes the framework against every flex. -/
theorem stabilizes_of_gram {V ε : Type} [Enum V] [DecidableEq V] [Enum ε] {d : Nat} {G : Graph V ε}
    {p : V × Fin d → K} {w : ε → K} {f : η → V × Fin d → K} (F : Faithful p)
    (B : Basis (Motion G p) (Sum.elim (triv p) f)) (hw : Stress G p w)
    (pd : PosDef fun i j => bilin G w (f i) (f j)) : Stabilizes G p w := by
  refine ⟨hw, fun v hv n => ?_⟩
  obtain ⟨c, hc⟩ := B.span v hv
  have T : Triv p fun x => sum fun k => c (.inl k) * triv p k x :=
    (triv_subspace p).lcomb _ (triv_basis F).mem
  have e : v = fun x => (sum fun i => c (.inr i) * f i x) + sum fun k => c (.inl k) * triv p k x :=
    funext fun x => by rw [hc x, sum_sum]; simp only [Sum.elim]; grind
  rw [e, energy_triv hw T, energy_comb]
  refine pd _ (Classical.byContradiction fun no => n ?_)
  have z : ∀ i, c (.inr i) = 0 := fun i => Classical.byContradiction fun e => no ⟨i, e⟩
  rw [e, show (fun x => (sum fun i => c (.inr i) * f i x) + sum fun k => c (.inl k) * triv p k x)
    = fun x => sum fun k => c (.inl k) * triv p k x from funext fun x => by
      rw [sum_eq_zero fun i => by rw [z]; grind]; grind]
  exact T

end Forms
end RigidityCollapse
