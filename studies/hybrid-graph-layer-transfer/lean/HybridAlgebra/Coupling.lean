import HybridAlgebra.Interface
/-
The pieces combined: what a contractive stream must lose, what the exact fiber keeps, and how a
certified contradiction turns into an abstention that leaves the stream untouched.
-/
namespace HybridAlgebra
open Grp

section
variable {X Γ : Type} [Enum X] [Enum Γ] [DecidableEq Γ] [Grp Γ]

/-- **Old evidence fades in series.** Two words that differ in one letter, followed by a common
word `v`, leave the series coupling at distance at most `alpha Q ^ (|v| + 1)`. -/
theorem early_letter_fades {A S : Type} [Enum S] {δ : A → S → S} {Q : S → S → Rat}
    (hQ : Stochastic Q) (u v : List A) (a b : A) {μ : S → Rat} (hμ : IsDist μ) :
    tv (runWord (serial δ Q) (u ++ a :: v) μ) (runWord (serial δ Q) (u ++ b :: v) μ)
      ≤ alpha Q ^ (v.length + 1) := by
  classical
  have hs := serial_stochastic (δ := δ) hQ
  rw [runWord_append, runWord_append]
  have hρ := IsDist.runWord hs hμ u
  generalize runWord (serial δ Q) u μ = ρ at hρ
  show tv (runWord _ v (push ρ (serial δ Q a))) (runWord _ v (push ρ (serial δ Q b))) ≤ _
  have h1 := serial_contraction (δ := δ) hQ v (hρ.push (hs a)) (hρ.push (hs b))
  -- one step: both laws are images under `Q` of two laws
  have e : ∀ c, push ρ (serial δ Q c) = push (push ρ (det (δ c))) Q := fun c => by
    rw [push_assoc]
    congr 1
    funext s
    exact (push_dirac (δ c s) Q).symm
  have h2 : tv (push ρ (serial δ Q a)) (push ρ (serial δ Q b)) ≤ alpha Q := by
    rw [e, e]
    have ha := hρ.push (Stochastic.det (δ a))
    have hb := hρ.push (Stochastic.det (δ b))
    have h3 := tv_push_le Q ha hb
    have h4 := Rat.mul_le_mul_of_nonneg_left (tv_le_one ha hb) (alpha_nonneg Q)
    grind
  have h3 := Rat.mul_le_mul_of_nonneg_left h2 (Rat.pow_nonneg (n := v.length) (alpha_nonneg Q))
  rw [Rat.pow_succ]
  exact Rat.le_trans h1 h3

/-- **Exact coupling.** Let `P` drive the stochastic coordinate, let `Q` be a channel on the group
with coefficient below 1, and read any nonempty word `w`.
1. In series, separating two start elements costs total error at least `1 - alpha Q ^ |w| > 0`.
2. In the fibered product the group coordinate is the exact word value.
3. The stochastic coordinate has the law of the uncoupled chain.
4. Handing the exact fiber across an interface takes at least `|Γ|` messages. -/
theorem exact_coupling {P : X → X → Rat} (hP : Stochastic P) {Q : Γ → Γ → Rat} (hQ : Stochastic Q)
    (hα : alpha Q < 1) {w : List Γ} (hw : w ≠ []) {μ : X → Rat} (hμ : IsDist μ) (s : Γ) :
    (∀ t g, (∀ a, 0 ≤ g a) → (∀ a, g a ≤ 1) → 0 < 1 - alpha Q ^ w.length ∧
      1 - alpha Q ^ w.length ≤ totalError g (runWord (serial step Q) w (dirac s))
        (runWord (serial step Q) w (dirac t))) ∧
    margS (runWord (split P step) w (prodLaw μ (dirac s))) = dirac (s * word w) ∧
    margX (runWord (split P step) w (prodLaw μ (dirac s))) = run P μ w.length ∧
    (∀ M (enc : Γ → Fin M) (dec : Fin M → Γ → Γ), (∀ u v, dec (enc u) v = u * v) → card Γ ≤ M) := by
  refine ⟨fun t g g0 g1 => serial_no_exact_readout hQ hα hw s t g0 g1, ?_, ?_, ?_⟩
  · rw [split_eq_guarded]; exact fiber_word_value hP (fun y : Empty => y.elim) _ w hμ s
  · rw [split_marginal, margX_prodLaw _ (IsDist.dirac s)]
  · refine group_product_bound (fun i : Fin (card Γ) => (Enum.elems : List Γ)[i.val]'i.isLt) ?_
    intro i j h
    exact Fin.ext ((List.Nodup.getElem_inj Enum.nodup).1 h)

open Classical in
/-- Final readout of a graph query: the fiber value if the constraints are satisfiable, nothing if
they contradict each other. -/
noncomputable def graphExact {V E : Type} (G : LGraph V E Γ) : Γ → Option Γ :=
  fun s => if G.Satisfiable then some s else none

/-- **Guarded graph query.** The fiber reads the labels along a walk from `u` to `v` while `P` drives
the stochastic coordinate. If the constraints are satisfiable, the output is the value that every
potential assigns to the pair, with probability 1. If they are contradictory, there is a frustrated
closed walk of at most `n` steps on the `n` vertices, and the output law is that of the uncoupled chain. -/
theorem guarded_graph_query {V E : Type} [Enum V] (G : LGraph V E Γ) {u v : V}
    {p : List (E × Bool)} (hp : G.IsWalk u p v) {P : X → X → Rat} (hP : Stochastic P)
    {μ : X → Rat} (hμ : IsDist μ) (guess : X → Γ) :
    (∀ φ, G.Sat φ → outLaw (graphExact G) guess
        (runWord (split P step) (p.map G.val) (prodLaw μ (dirac 1))) = dirac (inv (φ u) * φ v)) ∧
    (¬ G.Satisfiable →
      (∃ r c, G.IsWalk r c r ∧ G.hol c ≠ 1 ∧ c.length ≤ card V) ∧
      outLaw (graphExact G) guess (runWord (split P step) (p.map G.val) (prodLaw μ (dirac 1)))
        = push (run P μ p.length) (det guess)) := by
  have hquiet : ∀ (w : List Γ) (s : Γ), Quiet (fun _ : Γ => (none : Option Empty)) step w s := by
    intro w
    induction w with
    | nil => intro _; trivial
    | cons a w ih => intro s; exact ⟨rfl, ih _⟩
  constructor
  · intro φ hφ
    rw [split_eq_guarded]
    refine readout_exact hP (fun y : Empty => y.elim) _ _ _ _ hμ _ _ ?_
    have h1 : G.Satisfiable := ⟨φ, hφ⟩
    have h2 := LGraph.transport hp fun e _ => hφ e
    unfold graphExact
    rw [ite_eq_left h1, act_step, one_mul', h2, ← mul_assoc, inv_mul', one_mul']; rfl
  · intro h
    refine ⟨?_, ?_⟩
    · obtain ⟨r, c, h1, h2, _, h3⟩ := LGraph.exists_short_certificate G h
      exact ⟨r, c, h1, h2, h3⟩
    rw [split_eq_guarded, readout_abstain _ _ _ _ _ _ _ _ _ (hquiet _ _) (by
      unfold graphExact; rw [ite_eq_right h]), List.length_map]

end
end HybridAlgebra
