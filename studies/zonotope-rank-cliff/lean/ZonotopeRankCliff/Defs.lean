import ZonotopeRankCliff.Rational
/-
Core definitions. A matrix is a function `Nat → Nat → K` read on `d` rows and `m` columns.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

/-- Column `c` of `Mᵀ u`. -/
def dot (d : Nat) (u : Nat → K) (M : Nat → Nat → K) (c : Nat) : K := S d (fun i => u i * M i c)

/-- Support function `‖Mᵀ u‖₁` of the zonotope of a `d × m` matrix. -/
def sup (d m : Nat) (M : Nat → Nat → K) (u : Nat → K) : K := S m (fun c => ab (dot d u M c))

/-- Support function `Σ ρᵢ |uᵢ|` of the box remainder. -/
def box (d : Nat) (ρ u : Nat → K) : K := S d (fun i => ρ i * ab (u i))

/-- Width assigned by the code `(H, ρ)` to the query `u`. -/
def code (d r : Nat) (H : Nat → Nat → K) (ρ u : Nat → K) : K := sup d r H u + box d ρ u

/-- Number of nonzero entries among the first `n`. -/
def nnz (n : Nat) (u : Nat → K) : Nat := cnt n (fun i => decide (u i ≠ 0))

/-- `u` has at most `k` nonzero coordinates. -/
def Sparse (d k : Nat) (u : Nat → K) : Prop := nnz d u ≤ k

/-- Exact enclosure `Z(G) ⊆ Z(H) + B(ρ)`, in support-function form, with `ρ ≥ 0`. -/
def Encloses (d m r : Nat) (G H : Nat → Nat → K) (ρ : Nat → K) : Prop :=
  (∀ i, i < d → 0 ≤ ρ i) ∧ ∀ u, sup d m G u ≤ code d r H ρ u

/-- `k`-sparse distortion at most `κ`. -/
def DistortionLe (d m k r : Nat) (G H : Nat → Nat → K) (ρ : Nat → K) (κ : K) : Prop :=
  ∀ u, Sparse d k u → code d r H ρ u ≤ κ * sup d m G u

/-- Finite `k`-sparse distortion: some `κ ≥ 1` works. -/
def HasFiniteDistortion (d m k r : Nat) (G H : Nat → Nat → K) (ρ : Nat → K) : Prop :=
  ∃ κ : K, 1 ≤ κ ∧ DistortionLe d m k r G H ρ κ

/-- General rank-`r` re-encoding with finite `k`-sparse distortion exists. -/
def CReenc (d m k r : Nat) (G : Nat → Nat → K) : Prop :=
  ∃ H ρ, Encloses d m r G H ρ ∧ HasFiniteDistortion d m k r G H ρ

/-- Row `i` keeps the columns `c` with `s i c = true`. -/
def keep (s : Nat → Nat → Bool) (G : Nat → Nat → K) (i c : Nat) : K :=
  if s i c = true then G i c else 0

/-- Remainder `ρᵢ = Σ_{c dropped} |G i c|`. -/
def dropped (m : Nat) (s : Nat → Nat → Bool) (G : Nat → Nat → K) (i : Nat) : K :=
  S m (fun c => if s i c = true then 0 else ab (G i c))

/-- Per-coordinate subset code of rank `r` with finite `k`-sparse distortion exists. -/
def CCoord (d m k r : Nat) (G : Nat → Nat → K) : Prop :=
  ∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt m (s i) ≤ r) ∧
    HasFiniteDistortion d m k m G (keep s G) (dropped m s G)

/-- Shared-subset code of rank `r` with finite `k`-sparse distortion exists. -/
def CSub (d m k r : Nat) (G : Nat → Nat → K) : Prop :=
  ∃ s : Nat → Bool, cnt m s ≤ r ∧
    HasFiniteDistortion d m k m G (keep (fun _ => s) G) (dropped m (fun _ => s) G)

/-- `i ∈ I(G, k)`: some `k`-sparse `u` with `Gᵀ u = 0` has `uᵢ ≠ 0`. -/
def KernelSupport (d m k : Nat) (G : Nat → Nat → K) (i : Nat) : Prop :=
  ∃ u : Nat → K, Sparse d k u ∧ (∀ c, c < m → dot d u G c = 0) ∧ u i ≠ 0

/-- Rows in `I` factor through `r` columns: `G_I = A B`. -/
def RankLe (d m r : Nat) (I : Nat → Prop) (G : Nat → Nat → K) : Prop :=
  ∃ A B : Nat → Nat → K, ∀ i, i < d → I i → ∀ c, c < m → G i c = S r (fun j => A i j * B j c)

/-- Any `r + 1` rows with indices in `I` are linearly dependent. -/
def RowsDependent (d m r : Nat) (I : Nat → Prop) (G : Nat → Nat → K) : Prop :=
  ∀ p : Nat → Nat, (∀ s, s ≤ r → p s < d ∧ I (p s)) →
    ∃ y : Nat → K, (∃ s, s ≤ r ∧ y s ≠ 0) ∧
      ∀ c, c < m → S (r + 1) (fun s => y s * G (p s) c) = 0

/-- The rows in `I` have at most `r` columns that are not identically zero. -/
def NonzeroColsLe (d m r : Nat) (I : Nat → Prop) (G : Nat → Nat → K) : Prop :=
  ∃ t : Nat → Bool, cnt m t ≤ r ∧ ∀ i, i < d → I i → ∀ c, c < m → G i c ≠ 0 → t c = true

/-- The two finite families of inequalities that decide rank-1 containment. -/
def HellyCondition (d m : Nat) (G : Nat → Nat → K) (h ρ : Nat → K) : Prop :=
  (∀ i, i < d → S m (fun c => ab (G i c)) ≤ ab (h i) + ρ i) ∧
  ∀ i j, i < d → j < d → h i ≠ 0 → h j ≠ 0 →
    S m (fun c => ab (h j * G i c - h i * G j c)) ≤ ab (h j) * ρ i + ab (h i) * ρ j

/-- The matrix `J - I`: zero on the diagonal and one elsewhere. -/
def JdMinusId (i c : Nat) : K := if i = c then 0 else 1

/-- A one-column matrix. -/
def col (h : Nat → K) (i _c : Nat) : K := h i

/-- Unit vector. -/
def unit (p i : Nat) : K := if i = p then 1 else 0

/-! ### Basic facts about support functions -/

theorem dot_add (d : Nat) (u v : Nat → K) (M : Nat → Nat → K) (c : Nat) :
    dot d (fun i => u i + v i) M c = dot d u M c + dot d v M c := by
  unfold dot; rw [← S_add]
  exact S_congr (fun i _ => ring_eq [u i, v i, M i c])

theorem dot_smul (d : Nat) (a : K) (u : Nat → K) (M : Nat → Nat → K) (c : Nat) :
    dot d (fun i => a * u i) M c = a * dot d u M c := by
  unfold dot; rw [← S_mul]
  exact S_congr (fun i _ => ring_eq [a, u i, M i c])

theorem dot_unit {d p : Nat} (hp : p < d) (M : Nat → Nat → K) (c : Nat) :
    dot d (unit p) M c = M p c := S_pick hp (fun i => M i c)

theorem dot_sum (d n : Nat) (y : Nat → K) (v : Nat → Nat → K) (M : Nat → Nat → K) (c : Nat) :
    dot d (fun i => S n (fun s => y s * v s i)) M c = S n (fun s => y s * dot d (v s) M c) := by
  unfold dot
  have e : S d (fun i => S n (fun s => y s * v s i) * M i c) =
      S d (fun i => S n (fun s => y s * (v s i * M i c))) := S_congr (fun i _ => by
    rw [← S_mul_r]; exact S_congr (fun s _ => ring_eq [y s, v s i, M i c]))
  rw [e, S_swap]
  exact S_congr (fun s _ => S_mul _ _ _)

theorem dot_rows {d n : Nat} (y : Nat → K) (q : Nat → Nat) (hq : ∀ s, s < n → q s < d)
    (M : Nat → Nat → K) (c : Nat) :
    dot d (fun i => S n (fun s => y s * unit (q s) i)) M c = S n (fun s => y s * M (q s) c) := by
  rw [dot_sum]
  exact S_congr (fun s hs => by rw [dot_unit (hq s hs)])

theorem sup_nn (d m : Nat) (M : Nat → Nat → K) (u : Nat → K) : 0 ≤ sup d m M u :=
  S_nn (fun _ _ => ab_nn _)

theorem sup_congr_dot {d m : Nat} {M N : Nat → Nat → K} {u v : Nat → K}
    (h : ∀ c, c < m → dot d u M c = dot d v N c) : sup d m M u = sup d m N v :=
  S_congr (fun c hc => by rw [h c hc])

theorem sup_congr {d m : Nat} {M N : Nat → Nat → K} {u v : Nat → K}
    (h : ∀ i, i < d → ∀ c, c < m → u i * M i c = v i * N i c) : sup d m M u = sup d m N v :=
  sup_congr_dot (fun c hc => S_congr (fun i hi => h i hi c hc))

theorem sup_add (d m : Nat) (M : Nat → Nat → K) (u v : Nat → K) :
    sup d m M (fun i => u i + v i) ≤ sup d m M u + sup d m M v := by
  unfold sup; rw [← S_add]
  exact S_le (fun c _ => by rw [dot_add]; exact ab_add _ _)

theorem sup_smul (d m : Nat) (M : Nat → Nat → K) (a : K) (u : Nat → K) :
    sup d m M (fun i => a * u i) = ab a * sup d m M u := by
  unfold sup; rw [← S_mul]
  exact S_congr (fun c _ => by rw [dot_smul, ab_mul])

theorem sup_zero_iff {d m : Nat} {M : Nat → Nat → K} {u : Nat → K} :
    sup d m M u = 0 ↔ ∀ c, c < m → dot d u M c = 0 := by
  constructor
  · intro h c hc
    exact ab_eq_zero (S_all_zero (fun _ _ => ab_nn _) (le_eq h) c hc)
  · intro h
    exact S_zero (fun c hc => by rw [h c hc, ab_zero])

theorem sup_unit {d m p : Nat} (hp : p < d) (M : Nat → Nat → K) :
    sup d m M (unit p) = S m (fun c => ab (M p c)) :=
  S_congr (fun c _ => by rw [dot_unit hp])

theorem box_nn {d : Nat} {ρ : Nat → K} (h : ∀ i, i < d → 0 ≤ ρ i) (u : Nat → K) : 0 ≤ box d ρ u :=
  S_nn (fun i hi => nn_mul (h i hi) (ab_nn _))

theorem code_nn {d r : Nat} {H : Nat → Nat → K} {ρ : Nat → K} (h : ∀ i, i < d → 0 ≤ ρ i)
    (u : Nat → K) : 0 ≤ code d r H ρ u := nn_add (sup_nn _ _ _ _) (box_nn h u)

/-- Padding a code with zero columns does not change its support function. -/
theorem sup_pad {d r r' : Nat} (h : r' ≤ r) (H : Nat → Nat → K) (u : Nat → K) :
    sup d r (fun i c => if c < r' then H i c else 0) u = sup d r' H u := by
  unfold sup
  rw [S_tail h (fun c hc _ => ?_)]
  · refine S_congr (fun c hc => ?_)
    exact congrArg ab (S_congr (fun i _ => by
      show u i * (if c < r' then H i c else 0) = _
      rw [ite_eq_left hc]))
  · have e : dot d u (fun i c => if c < r' then H i c else 0) c = 0 :=
      S_zero (fun i _ => by
        show u i * (if c < r' then H i c else 0) = 0
        rw [ite_eq_right (by omega)]; exact ring_eq [u i])
    rw [e, ab_zero]

/-- A sum over an additive perturbation `e` of the rows is bounded by row norms. -/
theorem sup_le_box (d m : Nat) (M : Nat → Nat → K) (u : Nat → K) :
    sup d m M u ≤ box d (fun i => S m (fun c => ab (M i c))) u := by
  have h1 : sup d m M u ≤ S m (fun c => S d (fun i => ab (u i) * ab (M i c))) :=
    S_le (fun c _ => le_tr (ab_S _ _) (S_le (fun i _ => le_eq (ab_mul _ _))))
  refine le_tr h1 (le_eq ?_)
  rw [S_swap]
  exact S_congr (fun i _ => by rw [S_mul]; exact CSemi.mul_comm _ _)

/-- Triangle inequality for a row-wise decomposition `M = N + E`. -/
theorem sup_split {d m : Nat} {M N E : Nat → Nat → K} {u : Nat → K}
    (h : ∀ i, i < d → ∀ c, c < m → u i * M i c = u i * N i c + u i * E i c) :
    sup d m M u ≤ sup d m N u + sup d m E u := by
  unfold sup; rw [← S_add]
  refine S_le (fun c hc => ?_)
  have e : dot d u M c = dot d u N c + dot d u E c := by
    unfold dot; rw [← S_add]; exact S_congr (fun i hi => h i hi c hc)
  rw [e]; exact ab_add _ _

theorem nnz_mono {n : Nat} {u v : Nat → K} (h : ∀ i, i < n → u i ≠ 0 → v i ≠ 0) :
    nnz n u ≤ nnz n v :=
  cnt_mono (fun i hi h1 => decide_eq_true (h i hi (of_decide_eq_true h1)))
end
end ZRC
