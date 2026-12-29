import RigidityCollapse.Toolkit
/-
Exact finite-dimensional linear algebra: dual bases, dimension, trace, the index law
`dim ker A - dim ker Aᵀ = columns - rows`, and the solvability criterion for `A x = w`.
-/
open Lean.Grind Std
set_option linter.unusedSectionVars false

namespace RigidityCollapse

section Algebra
variable {K : Type} [Field K]
variable {κ ρ ι ι' : Type} [Enum κ] [Enum ρ] [Enum ι] [Enum ι']

/-- Dot product. -/
def dot (u v : κ → K) : K := sum fun x => u x * v x

theorem dot_comm (u v : κ → K) : dot u v = dot v u := sum_congr fun x => by grind
theorem dot_add (u v w : κ → K) : dot u (fun x => v x + w x) = dot u v + dot u w := by
  rw [dot, dot, dot, ← sum_add]; exact sum_congr fun x => by grind
theorem dot_sub (u v w : κ → K) : dot u (fun x => v x - w x) = dot u v - dot u w := by
  rw [dot, dot, dot, ← sum_sub]; exact sum_congr fun x => by grind
theorem dot_smul (c : K) (u v : κ → K) : dot u (fun x => c * v x) = c * dot u v := by
  rw [dot, dot, ← mul_sum]; exact sum_congr fun x => by grind
theorem dot_zero (u : κ → K) : dot u (fun _ => 0) = 0 := sum_eq_zero fun x => by grind
theorem add_dot (u v w : κ → K) : dot (fun x => u x + v x) w = dot u w + dot v w := by
  rw [dot_comm, dot_add, dot_comm w u, dot_comm w v]
theorem sub_dot (u v w : κ → K) : dot (fun x => u x - v x) w = dot u w - dot v w := by
  rw [dot_comm, dot_sub, dot_comm w u, dot_comm w v]
theorem smul_dot (c : K) (u v : κ → K) : dot (fun x => c * u x) v = c * dot u v := by
  rw [dot_comm, dot_smul, dot_comm]

/-- Dot product with a linear combination. -/
theorem dot_comb (u : κ → K) (c : ι → K) (b : ι → κ → K) :
    dot u (fun x => sum fun i => c i * b i x) = sum fun i => c i * dot u (b i) := by
  show sum (fun x => u x * sum fun i => c i * b i x) = _
  rw [sum_congr (g := fun x => sum fun i => u x * (c i * b i x)) fun x => (mul_sum _ _).symm, sum_comm]
  exact sum_congr fun i => by
    rw [dot, ← mul_sum]; exact sum_congr fun x => by grind

theorem comb_dot (u : κ → K) (c : ι → K) (b : ι → κ → K) :
    dot (fun x => sum fun i => c i * b i x) u = sum fun i => c i * dot (b i) u := by
  rw [dot_comm, dot_comb]; exact sum_congr fun i => by rw [dot_comm]

/-- The coordinate vector `e_x`. -/
def unit [DecidableEq κ] (x : κ) : κ → K := fun y => if y = x then 1 else 0

theorem dot_unit [DecidableEq κ] (u : κ → K) (x : κ) : dot u (unit x) = u x := by
  rw [← sum_ite_eq x u]; exact sum_congr fun y => by unfold unit; split <;> grind
theorem unit_dot [DecidableEq κ] (u : κ → K) (x : κ) : dot (unit x) u = u x := by
  rw [dot_comm, dot_unit]

/-- An identity `c · A + b · b' = e_x` recovers the entry `v x` from `A v` and the numbers `b' i · v`. -/
theorem resolve [DecidableEq κ] {A : ρ → κ → K} {b' : ι → κ → K} {c : ρ → K} {b : ι → K} {x : κ}
    (h : ∀ y, (sum fun r => c r * A r y) + (sum fun i => b i * b' i y) = if y = x then 1 else 0) (v : κ → K) :
    v x = (sum fun r => c r * dot (A r) v) + sum fun i => b i * dot (b' i) v := by
  rw [← comb_dot, ← comb_dot, ← add_dot, ← unit_dot v x]
  exact congrArg (dot · v) (funext fun y => (h y).symm)

/-- A vector orthogonal to everything is zero. -/
theorem eq_zero_of_dot {u : κ → K} (h : ∀ v, dot v u = 0) (x : κ) : u x = 0 := by
  have := decEq κ
  rw [← unit_dot u x]; exact h _

/-- Matrix times vector. A matrix is a function `row → column → K`. -/
def app (A : ρ → κ → K) (v : κ → K) : ρ → K := fun r => dot (A r) v
/-- Transpose. -/
def tr (A : ρ → κ → K) : κ → ρ → K := fun x r => A r x

/-- `u · (A v) = (Aᵀ u) · v`. -/
theorem dot_app (A : ρ → κ → K) (u : ρ → K) (v : κ → K) : dot u (app A v) = dot (app (tr A) u) v := by
  show sum (fun r => u r * sum fun x => A r x * v x) = sum fun x => (sum fun r => A r x * u r) * v x
  rw [sum_congr (g := fun r => sum fun x => u r * (A r x * v x)) fun r => (mul_sum _ _).symm, sum_comm]
  exact sum_congr fun x => by rw [← sum_mul]; exact sum_congr fun r => by grind

theorem app_add (A : ρ → κ → K) (u v : κ → K) (r : ρ) :
    app A (fun x => u x + v x) r = app A u r + app A v r := dot_add _ _ _
theorem app_sub (A : ρ → κ → K) (u v : κ → K) (r : ρ) :
    app A (fun x => u x - v x) r = app A u r - app A v r := dot_sub _ _ _
theorem app_smul (A : ρ → κ → K) (c : K) (v : κ → K) (r : ρ) :
    app A (fun x => c * v x) r = c * app A v r := dot_smul _ _ _
theorem app_comb (A : ρ → κ → K) (c : ι → K) (b : ι → κ → K) (r : ρ) :
    app A (fun x => sum fun i => c i * b i x) r = sum fun i => c i * app A (b i) r := dot_comb _ _ _

/-- Kernel of a matrix. -/
def Ker (A : ρ → κ → K) (v : κ → K) : Prop := ∀ r, app A v r = 0

/-! ### Subspaces and bases -/

structure Subspace (S : (κ → K) → Prop) : Prop where
  zero : S fun _ => 0
  add : ∀ {u v}, S u → S v → S fun x => u x + v x
  smul : ∀ (c : K) {v}, S v → S fun x => c * v x

theorem ker_subspace (A : ρ → κ → K) : Subspace (Ker A) where
  zero r := dot_zero _
  add hu hv r := by rw [app_add, hu r, hv r]; grind
  smul c v hv r := by rw [app_smul, hv r]; grind

theorem Subspace.lcomb {S : (κ → K) → Prop} (hS : Subspace S) (c : ι → K) {b : ι → κ → K}
    (h : ∀ i, S (b i)) : S fun x => sum fun i => c i * b i x := by
  show S fun x => lsum Enum.elems _
  generalize (Enum.elems : List ι) = l
  induction l with
  | nil => exact hS.zero
  | cons i l ih => exact hS.add (hS.smul (c i) (h i)) ih

/-- `b` lists independent vectors of `S` that span `S`. -/
structure Basis (S : (κ → K) → Prop) (b : ι → κ → K) : Prop where
  mem : ∀ i, S (b i)
  indep : ∀ c : ι → K, (∀ x, (sum fun i => c i * b i x) = 0) → ∀ i, c i = 0
  span : ∀ v, S v → ∃ c : ι → K, ∀ x, v x = sum fun i => c i * b i x

/-- `S` has dimension `k`: it has a basis with `k` members. -/
def Dim (S : (κ → K) → Prop) (k : Nat) : Prop :=
  ∃ (ι : Type) (_ : Enum ι) (b : ι → κ → K), card ι = k ∧ Basis S b

/-- A basis `b` together with dual functionals `b'`. This is the form a certificate has. -/
structure DualBasis [DecidableEq ι] (S : (κ → K) → Prop) (b b' : ι → κ → K) : Prop where
  mem : ∀ i, S (b i)
  dual : ∀ i j, dot (b' i) (b j) = if j = i then 1 else 0
  span : ∀ v, S v → ∀ x, v x = sum fun i => dot (b' i) v * b i x

theorem dual_comb [DecidableEq ι] {S : (κ → K) → Prop} {b b' : ι → κ → K} (h : DualBasis S b b')
    (c : ι → K) (i : ι) : dot (b' i) (fun x => sum fun j => c j * b j x) = c i := by
  rw [dot_comb, ← sum_ite_eq i c]
  exact sum_congr fun j => by rw [h.dual]; split <;> grind

theorem DualBasis.basis [DecidableEq ι] {S : (κ → K) → Prop} {b b' : ι → κ → K}
    (h : DualBasis S b b') : Basis S b where
  mem := h.mem
  indep c hc i := by
    rw [← dual_comb h c i, show (fun x => sum fun j => c j * b j x) = fun _ => 0 from funext hc, dot_zero]
  span v hv := ⟨_, h.span v hv⟩

/-- Every subspace has a basis with dual functionals. The proof removes one coordinate at a time. -/
theorem exists_dual_list (l : List κ) : ∀ S : (κ → K) → Prop, Subspace S →
    (∀ v, S v → ∀ x, x ∉ l → v x = 0) →
    ∃ (ι : Type) (_ : Enum ι) (_ : DecidableEq ι) (b b' : ι → κ → K), DualBasis S b b' := by
  have := decEq κ
  induction l with
  | nil =>
    intro S hS h0
    exact ⟨Empty, inferInstance, inferInstance, fun i => i.elim, fun i => i.elim, fun i => i.elim,
      fun i => i.elim, fun v hv x => h0 v hv x (by simp)⟩
  | cons a l ih =>
    intro S hS h0
    by_cases hz : ∀ v, S v → v a = 0
    · refine ih S hS fun v hv x hx => ?_
      by_cases e : x = a
      · exact e ▸ hz v hv
      · exact h0 v hv x (by simp [e, hx])
    · obtain ⟨w, hw⟩ := Classical.not_forall.1 hz
      obtain ⟨hw, wa⟩ := Classical.not_imp.1 hw
      -- scale so that the coordinate is one
      obtain ⟨u, hu, ua⟩ : ∃ u, S u ∧ u a = 1 := ⟨_, hS.smul (w a)⁻¹ hw, by grind⟩
      obtain ⟨ι, i1, i2, b, b', B⟩ := ih (fun v => S v ∧ v a = 0)
        ⟨⟨hS.zero, rfl⟩, fun hu hv => ⟨hS.add hu.1 hv.1, by have := hu.2; have := hv.2; grind⟩,
          fun c v hv => ⟨hS.smul c hv.1, by have := hv.2; grind⟩⟩ (fun v hv x hx => by
          by_cases e : x = a
          · exact e ▸ hv.2
          · exact h0 v hv.1 x (by simp [e, hx]))
      refine ⟨Option ι, inferInstance, inferInstance, fun o => o.elim u b,
        fun o => o.elim (unit a) fun i x => b' i x - dot (b' i) u * unit a x, ?_, ?_, ?_⟩
      · rintro (_ | i)
        · exact hu
        · exact (B.mem i).1
      · rintro (_ | i) (_ | j)
        · show dot (unit a) u = _
          rw [unit_dot, ua]; simp
        · show dot (unit a) (b j) = _
          rw [unit_dot, (B.mem j).2]; simp
        · show dot (fun x => b' i x - dot (b' i) u * unit a x) u = _
          rw [sub_dot, smul_dot, unit_dot, ua]; simp; grind
        · show dot (fun x => b' i x - dot (b' i) u * unit a x) (b j) = _
          rw [sub_dot, smul_dot, unit_dot, (B.mem j).2, B.dual]; simp; grind
      · intro v hv x
        have m : S fun x => v x - v a * u x := by
          have := hS.add hv (hS.smul (-(v a)) hu)
          rwa [show (fun x => v x + -(v a) * u x) = fun x => v x - v a * u x from funext fun x => by grind] at this
        have e := B.span _ ⟨m, by rw [ua]; grind⟩ x
        rw [sum_option]
        show v x = dot (unit a) v * u x + sum fun i => dot (fun x => b' i x - dot (b' i) u * unit a x) v * b i x
        rw [unit_dot, sum_congr (g := fun i => dot (b' i) (fun x => v x - v a * u x) * b i x) fun i => by
          rw [sub_dot, smul_dot, unit_dot, dot_sub, dot_smul]; grind, ← e]
        grind

theorem exists_dual {S : (κ → K) → Prop} (hS : Subspace S) :
    ∃ (ι : Type) (_ : Enum ι) (_ : DecidableEq ι) (b b' : ι → κ → K), DualBasis S b b' :=
  exists_dual_list Enum.elems S hS fun _ _ x hx => absurd (Enum.complete x) hx

theorem exists_dim {S : (κ → K) → Prop} (hS : Subspace S) : ∃ k, Dim S k :=
  have ⟨ι, e, _, b, _, B⟩ := exists_dual hS
  ⟨_, ι, e, b, rfl, B.basis⟩

/-- Every basis of a subspace has dual functionals. -/
theorem Basis.exists_dual [DecidableEq ι] {S : (κ → K) → Prop} (hS : Subspace S) {b : ι → κ → K}
    (h : Basis S b) : ∃ b' : ι → κ → K, DualBasis S b b' := by
  obtain ⟨η, _, _, n, n', N⟩ := RigidityCollapse.exists_dual hS
  let D : η → ι → K := fun j => Classical.choose (h.span _ (N.mem j))
  have hD : ∀ j x, n j x = sum fun i => D j i * b i x := fun j => Classical.choose_spec (h.span _ (N.mem j))
  let b' : ι → κ → K := fun i x => sum fun j => D j i * n' j x
  have span : ∀ v, S v → ∀ x, v x = sum fun i => dot (b' i) v * b i x := by
    intro v hv x
    rw [N.span v hv x, sum_congr (g := fun j => sum fun i => dot (n' j) v * (D j i * b i x)) fun j => by
      rw [hD, ← mul_sum], sum_comm]
    exact sum_congr fun i => by
      rw [show dot (b' i) v = _ from comb_dot v (fun j => D j i) n', ← sum_mul]
      exact sum_congr fun j => by grind
  refine ⟨b', h.mem, fun i j => ?_, span⟩
  -- independence turns the expansion of `b j` into the dual relation
  have := h.indep (fun i => dot (b' i) (b j) - if j = i then 1 else 0) (fun x => by
    have e := span _ (h.mem j) x
    rw [sum_congr (g := fun i => dot (b' i) (b j) * b i x - if i = j then b i x else 0) fun i => by
      by_cases k : i = j
      · subst k; simp; grind
      · have : j ≠ i := fun e => k e.symm
        simp [k, this]; grind, sum_sub, ← e, sum_ite_eq]
    grind) i
  grind

/-- **Fredholm splitting.** Every matrix has a generalized inverse. -/
theorem exists_ginv (A : ρ → κ → K) : ∃ X : κ → ρ → K, ∀ v r, app A (app X (app A v)) r = app A v r := by
  have hS : Subspace fun w : ρ → K => ∃ v, w = app A v :=
    ⟨⟨fun _ => 0, funext fun r => (dot_zero _).symm⟩,
      by rintro _ _ ⟨u, rfl⟩ ⟨v, rfl⟩; exact ⟨_, funext fun r => (app_add A u v r).symm⟩,
      by rintro c _ ⟨v, rfl⟩; exact ⟨_, funext fun r => (app_smul A c v r).symm⟩⟩
  obtain ⟨ι, _, _, b, b', B⟩ := exists_dual hS
  let g : ι → κ → K := fun i => Classical.choose (B.mem i)
  have hg : ∀ i, b i = app A (g i) := fun i => Classical.choose_spec (B.mem i)
  refine ⟨fun x r => sum fun i => g i x * b' i r, fun v r => ?_⟩
  have : app (fun x r => sum fun i => g i x * b' i r) (app A v)
      = fun x => sum fun i => dot (b' i) (app A v) * g i x := funext fun x => by
    rw [show app (fun x r => sum fun i => g i x * b' i r) (app A v) x = _ from comb_dot _ (fun i => g i x) b']
    exact sum_congr fun i => by grind
  rw [this, app_comb, B.span _ ⟨v, rfl⟩ r]
  exact sum_congr fun i => by rw [hg i]

/-- **Solvability.** `A x = w` has a solution exactly when `w` is orthogonal to the kernel of `Aᵀ`. -/
theorem solvable_iff (A : ρ → κ → K) (w : ρ → K) :
    (∃ v, ∀ r, app A v r = w r) ↔ ∀ s, Ker (tr A) s → dot s w = 0 := by
  constructor
  · rintro ⟨v, hv⟩ s hs
    rw [← show app A v = w from funext hv, dot_app, dot_comm,
      show app (tr A) s = fun _ => 0 from funext hs, dot_zero]
  · intro h
    obtain ⟨X, hX⟩ := exists_ginv A
    refine ⟨app X w, fun r => ?_⟩
    have := eq_zero_of_dot (u := fun r => w r - app A (app X w) r) (fun s => by
      -- `s - (A X)ᵀ s` lies in the kernel of `Aᵀ`
      have k : Ker (tr A) fun r => s r - app (tr X) (app (tr A) s) r := fun x => by
        refine eq_zero_of_dot (u := app (tr A) _) (fun v => ?_) x
        rw [dot_comm, ← dot_app, sub_dot, dot_app A s v]
        have : dot (app (tr X) (app (tr A) s)) (app A v) = dot (app (tr A) s) v := by
          rw [← dot_app, ← dot_app, show app A (app X (app A v)) = app A v from funext (hX v), dot_app]
        rw [this]; grind
      have := h _ k
      rw [sub_dot, ← dot_app, ← dot_app] at this
      rw [dot_sub]; exact this) r
    grind

end Algebra

/-! ### Dimension counts by trace -/

section Trace
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {κ ρ ι ι' : Type} [Enum κ] [Enum ρ] [Enum ι] [Enum ι']

/-- Trace of a square matrix. -/
def trace (A : κ → κ → K) : K := sum fun x => A x x

/-- The trace of a projection onto `S` is the size of any basis of `S`. -/
theorem trace_eq_card [DecidableEq ι] {S : (κ → K) → Prop} {b b' : ι → κ → K} (h : DualBasis S b b')
    {E : κ → κ → K} (into : ∀ v, S (app E v)) (fix : ∀ v, S v → ∀ x, app E v x = v x) :
    trace E = nat (card ι) := by
  have := decEq κ
  have e : ∀ x, E x x = sum fun i => dot (b' i) (app E (unit x)) * b i x := fun x => by
    rw [← h.span _ (into _) x]; exact (dot_unit (E x) x).symm
  rw [trace, sum_congr e, sum_comm, show nat (card ι) = sum fun _ : ι => (1 : K) by rw [sum_const]; grind]
  refine sum_congr fun i => ?_
  -- move the sum over `x` inside `E`
  rw [sum_congr (g := fun x => app (tr E) (b' i) x * b i x) fun x => by rw [dot_app, dot_unit]]
  show dot (app (tr E) (b' i)) (b i) = 1
  rw [← dot_app, show app E (b i) = b i from funext (fix _ (h.mem i)), h.dual]; simp

/-- The matrix of the projection given by a basis and its dual. -/
def proj (b b' : ι → κ → K) : κ → κ → K := fun x y => sum fun i => b i x * b' i y

theorem app_proj (b b' : ι → κ → K) (v : κ → K) (x : κ) :
    app (proj b b') v x = sum fun i => dot (b' i) v * b i x := by
  show dot (fun y => sum fun i => b i x * b' i y) v = _
  rw [comb_dot]; exact sum_congr fun i => by grind

/-- **Dimension is well defined.** -/
theorem dim_unique {S : (κ → K) → Prop} (hS : Subspace S) {k l : Nat} (hk : Dim S k) (hl : Dim S l) :
    k = l := by
  obtain ⟨ι, _, b, rfl, B⟩ := hk
  obtain ⟨η, _, c, rfl, C⟩ := hl
  have := decEq ι
  have := decEq η
  obtain ⟨b', B⟩ := B.exists_dual hS
  obtain ⟨c', C⟩ := C.exists_dual hS
  have into : ∀ v, S (app (proj b b') v) := fun v => by
    rw [show app (proj b b') v = _ from funext (app_proj b b' v)]
    exact hS.lcomb _ B.mem
  have fix : ∀ v, S v → ∀ x, app (proj b b') v x = v x := fun v hv x => by rw [app_proj, ← B.span v hv]
  exact nat_inj (K := K) ((trace_eq_card B into fix).symm.trans (trace_eq_card C into fix))

theorem Basis.dim {S : (κ → K) → Prop} {b : ι → κ → K} (h : Basis S b) : Dim S (card ι) :=
  ⟨ι, _, b, rfl, h⟩

/-- **Index law.** For every matrix, `dim ker A + rows = dim ker Aᵀ + columns`. Both sides are traces: with a
generalized inverse `X`, `1 - X A` projects onto `ker A` and `1 - (A X)ᵀ` onto `ker Aᵀ`, and
`trace (X A) = trace (A X)`. -/
theorem index_law (A : ρ → κ → K) {k l : Nat} (hk : Dim (Ker A) k) (hl : Dim (Ker (tr A)) l) :
    k + card ρ = l + card κ := by
  have := decEq κ
  have := decEq ρ
  obtain ⟨X, hX⟩ := exists_ginv A
  obtain ⟨ι, _, b, rfl, B⟩ := hk
  obtain ⟨η, _, c, rfl, C⟩ := hl
  have := decEq ι
  have := decEq η
  obtain ⟨b', B⟩ := B.exists_dual (ker_subspace _)
  obtain ⟨c', C⟩ := C.exists_dual (ker_subspace _)
  have t1 := trace_eq_card B (E := fun x y => unit x y - sum fun r => X x r * A r y) (fun v r => by
      rw [show app (fun x y => unit x y - sum fun r => X x r * A r y) v = fun x => v x - app X (app A v) x from
        funext fun x => by
          show dot (fun y => unit x y - _) v = _
          rw [sub_dot, unit_dot, comb_dot]; rfl, app_sub, hX]
      grind) (fun v hv x => by
      show dot (fun y => unit x y - _) v = _
      rw [sub_dot, unit_dot, comb_dot, sum_eq_zero fun r => by
        rw [show dot (A r) v = 0 from hv r]; grind]
      grind)
  have t2 := trace_eq_card C (E := fun r q => unit r q - sum fun x => X x r * A q x) (fun s x => by
      rw [show app (fun r q => unit r q - sum fun x => X x r * A q x) s
          = fun r => s r - app (tr X) (app (tr A) s) r from funext fun r => by
          show dot (fun q => unit r q - _) s = _
          rw [sub_dot, unit_dot, show dot (fun q => sum fun x => X x r * A q x) s = _ from
            comb_dot s (fun x => X x r) (tr A)]; rfl]
      refine eq_zero_of_dot (u := app (tr A) _) (fun v => ?_) x
      rw [dot_comm, ← dot_app, sub_dot, dot_app A s v]
      have : dot (app (tr X) (app (tr A) s)) (app A v) = dot (app (tr A) s) v := by
        rw [← dot_app, ← dot_app, show app A (app X (app A v)) = app A v from funext (hX v), dot_app]
      rw [this]; grind) (fun s hs r => by
      show dot (fun q => unit r q - _) s = _
      rw [sub_dot, unit_dot, show dot (fun q => sum fun x => X x r * A q x) s = _ from
        comb_dot s (fun x => X x r) (tr A), sum_eq_zero fun x => by
        rw [show dot (tr A x) s = 0 from hs x]; grind]
      grind)
  refine nat_inj (K := K) ?_
  rw [nat_add, nat_add, ← t1, ← t2]
  show sum (fun x => unit x x - _) + nat (card ρ) = sum (fun r => unit r r - _) + nat (card κ)
  rw [sum_sub, sum_sub, sum_comm (fun x r => X x r * A r x)]
  have one : ∀ (η : Type) [Enum η] [DecidableEq η], (sum fun x : η => unit x x) = (nat (card η) : K) := by
    intro η _ _
    rw [sum_congr (g := fun _ => (1 : K)) fun x => by simp [unit], sum_const]; grind
  rw [one, one]; grind

/-- A basis of a smaller subspace extends to a basis of a larger one. -/
theorem extend_basis [DecidableEq ι] {T S : (κ → K) → Prop} (hS : Subspace S) (sub : ∀ v, T v → S v)
    {b b' : ι → κ → K} (B : DualBasis T b b') :
    ∃ (η : Type) (_ : Enum η) (f : η → κ → K), Basis S (Sum.elim b f) := by
  obtain ⟨η, _, _, f, f', F⟩ := exists_dual (S := fun v => S v ∧ ∀ i, dot (b' i) v = 0)
    ⟨⟨hS.zero, fun i => dot_zero _⟩,
      fun hu hv => ⟨hS.add hu.1 hv.1, fun i => by rw [dot_add, hu.2, hv.2]; grind⟩,
      fun c v hv => ⟨hS.smul c hv.1, fun i => by rw [dot_smul, hv.2]; grind⟩⟩
  refine ⟨η, inferInstance, f, ?_, ?_, ?_⟩
  · rintro (i | j)
    · exact sub _ (B.mem i)
    · exact (F.mem j).1
  · intro c hc
    simp only [sum_sum, Sum.elim] at hc
    have ci : ∀ i, c (.inl i) = 0 := fun i => by
      have h := congrArg (dot (b' i)) (funext hc)
      rw [dot_zero, dot_add, dual_comb B (fun i => c (.inl i)), dot_comb, sum_eq_zero fun j => by
        rw [(F.mem j).2]; grind] at h
      grind
    have cj : ∀ j, c (.inr j) = 0 := F.basis.indep (fun j => c (.inr j)) fun x => by
      have := hc x
      rw [sum_eq_zero (f := fun i => c (.inl i) * b i x) fun i => by rw [ci]; grind] at this
      grind
    rintro (i | j)
    · exact ci i
    · exact cj j
  · intro v hv
    have m : S fun x => v x - sum fun i => dot (b' i) v * b i x := by
      have := hS.add hv (hS.smul (-1) (hS.lcomb (fun i => dot (b' i) v) fun i => sub _ (B.mem i)))
      rwa [show (fun x => v x + -1 * sum fun i => dot (b' i) v * b i x)
        = fun x => v x - sum fun i => dot (b' i) v * b i x from funext fun x => by grind] at this
    have e := F.span _ ⟨m, fun i => by rw [dot_sub, dual_comb B]; grind⟩
    refine ⟨Sum.elim (fun i => dot (b' i) v) fun j => dot (f' j) fun x => v x - sum fun i => dot (b' i) v * b i x,
      fun x => ?_⟩
    rw [sum_sum]; simp only [Sum.elim]; rw [← e x]; grind

/-- Dimension is monotone. -/
theorem dim_mono {T S : (κ → K) → Prop} (hT : Subspace T) (hS : Subspace S) (sub : ∀ v, T v → S v)
    {k l : Nat} (hk : Dim T k) (hl : Dim S l) : k ≤ l := by
  obtain ⟨ι, _, b, rfl, B⟩ := hk
  have := decEq ι
  obtain ⟨b', B⟩ := B.exists_dual hT
  obtain ⟨η, _, f, F⟩ := extend_basis hS sub B
  have := dim_unique hS hl F.dim
  rw [card_sum] at this; omega

theorem no_elements {η : Type} [Enum η] (h : card η = 0) (j : η) : False := by
  have m := Enum.complete j
  rw [List.eq_nil_of_length_eq_zero h] at m; cases m

/-- A subspace with the full dimension is everything. -/
theorem full_of_dim {T S : (κ → K) → Prop} (hT : Subspace T) (hS : Subspace S) (sub : ∀ v, T v → S v)
    {k : Nat} (hk : Dim T k) (hl : Dim S k) {v : κ → K} (hv : S v) : T v := by
  obtain ⟨ι, _, b, rfl, B⟩ := hk
  have := decEq ι
  obtain ⟨b', B⟩ := B.exists_dual hT
  obtain ⟨η, _, f, F⟩ := extend_basis hS sub B
  have e := dim_unique hS hl F.dim
  rw [card_sum] at e
  obtain ⟨c, hc⟩ := F.span v hv
  rw [show v = fun x => sum fun i => c (.inl i) * b i x from funext fun x => by
    rw [hc x, sum_sum, sum_eq_zero (f := fun j => c (.inr j) * _) fun j =>
      (no_elements (by omega) j).elim]
    simp only [Sum.elim]; grind]
  exact hT.lcomb _ B.mem

/-- A subspace has a nonzero vector exactly when its dimension is positive. -/
theorem dim_pos_iff {S : (κ → K) → Prop} (hS : Subspace S) {k : Nat} (hk : Dim S k) :
    0 < k ↔ ∃ v, S v ∧ ∃ x, v x ≠ 0 := by
  have z : Dim (fun v : κ → K => ∀ x, v x = 0) 0 := ⟨Empty, inferInstance, fun i => i.elim, rfl,
    fun i => i.elim, fun _ _ i => i.elim, fun v hv => ⟨fun i => i.elim, hv⟩⟩
  have Z : Subspace fun v : κ → K => ∀ x, v x = 0 :=
    ⟨fun _ => rfl, fun hu hv x => by have := hu x; have := hv x; grind, fun c v hv x => by have := hv x; grind⟩
  have sub : ∀ v : κ → K, (∀ x, v x = 0) → S v := fun v hv => by rw [show v = _ from funext hv]; exact hS.zero
  constructor
  · intro h
    refine Classical.byContradiction fun no => ?_
    have := dim_mono hS Z (fun v hv x => Classical.byContradiction fun e => no ⟨v, hv, x, e⟩) hk z
    omega
  · rintro ⟨v, hv, x, hx⟩
    refine Nat.pos_of_ne_zero fun e => hx ?_
    subst e; exact full_of_dim Z hS sub z hk hv x

end Trace
end RigidityCollapse
