import ZonotopeRankCliff.Det
/-
Rational Auerbach enclosure of a zonotope: `n` generators, `n` the rank, factor at most `n`.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

/-- Pairing of a sign pattern with a vector. -/
def pair (m : Nat) (e : Nat → Bool) (g : Nat → K) : K := S m (fun c => bs (e c) * g c)

theorem ab_pair_le (m : Nat) (e : Nat → Bool) (g : Nat → K) : ab (pair m e g) ≤ S m (fun c => ab (g c)) :=
  le_tr (ab_S _ _) (S_le (fun c _ => le_eq (by
    rw [ab_mul, ab_bs]; exact ring_eq [ab (g c)])))

theorem pair_le (m : Nat) (e : Nat → Bool) (g : Nat → K) : pair m e g ≤ S m (fun c => ab (g c)) :=
  le_tr (le_ab _) (ab_pair_le m e g)

theorem pair_sg (m : Nat) (g : Nat → K) : pair m (fun c => sg (g c)) g = S m (fun c => ab (g c)) :=
  S_congr (fun _ _ => bs_sg _)

/-- Exact rational Auerbach enclosure. For a matrix whose rows vanish outside the mask `J` there are
`n ≤ |J|` generators `H` with `h_M ≤ h_H ≤ n h_M`, and `n` is at most the rank. -/
theorem auerbach (d m : Nat) (J : Nat → Bool) (M : Nat → Nat → K)
    (hJ : ∀ i, i < d → J i = false → ∀ c, c < m → M i c = 0) :
    ∃ (n : Nat) (H : Nat → Nat → K), n ≤ cnt d J ∧
      (∀ u, sup d m M u ≤ sup d n H u) ∧
      (∀ u, sup d n H u ≤ CSemi.nat n * sup d m M u) ∧
      ∀ r, RowsDependent d m r (fun i => J i = true) M → n ≤ r := by
  obtain ⟨B⟩ := rowBasis m J M d hJ
  let n := B.n
  let A : Nat → Nat → K := fun s => M (B.q s)
  obtain ⟨t, ht⟩ := auerbach_vertices (n := n) A B.X B.dual
  let H : Nat → Nat → K := fun i j => S n (fun s => B.C i s * vert m A (t j) s)
  let w : (Nat → K) → Nat → K := fun u s => S d (fun i => u i * B.C i s)
  -- both support functions read the same vector `g = Mᵀ u`
  have hM : ∀ u c, c < m → dot d u M c = S n (fun s => w u s * A s c) := by
    intro u c hc
    have e1 : dot d u M c = S d (fun i => S n (fun s => u i * B.C i s * A s c)) :=
      S_congr (fun i hi => by
        rw [B.span i hi c hc, ← S_mul]
        exact S_congr (fun s _ => (CSemi.mul_assoc _ _ _).symm))
    rw [e1, S_swap]
    exact S_congr (fun s _ => S_mul_r _ _ _)
  have hV : ∀ u e, S n (fun s => w u s * vert m A e s) = pair m e (dot d u M) := by
    intro u e
    have e1 : S n (fun s => w u s * vert m A e s) =
        S n (fun s => S m (fun c => bs (e c) * (w u s * A s c))) := S_congr (fun s _ => by
      show _ * S m _ = _
      rw [← S_mul]; exact S_congr (fun c _ => ring_eq [w u s, bs (e c), A s c]))
    rw [e1, S_swap]
    exact S_congr (fun c hc => by rw [S_mul, hM u c hc])
  have hH : ∀ u j, dot d u H j = pair m (t j) (dot d u M) := by
    intro u j
    rw [← hV]
    have e1 : dot d u H j = S d (fun i => S n (fun s => u i * B.C i s * vert m A (t j) s)) :=
      S_congr (fun i _ => by
        show u i * S n _ = _
        rw [← S_mul]; exact S_congr (fun s _ => (CSemi.mul_assoc _ _ _).symm))
    rw [e1, S_swap]
    exact S_congr (fun s _ => S_mul_r _ _ _)
  refine ⟨n, H, B.le, fun u => ?_, fun u => ?_, fun r hr => B.le_of_dep hr⟩
  · obtain ⟨a, ha1, ha⟩ := ht (fun c => sg (dot d u M c))
    have e1 : sup d m M u = S n (fun l => a l * dot d u H l) := by
      show S m (fun c => ab (dot d u M c)) = _
      rw [← pair_sg, ← hV]
      have e2 : S n (fun s => w u s * vert m A (fun c => sg (dot d u M c)) s) =
          S n (fun s => S n (fun l => a l * (w u s * vert m A (t l) s))) := S_congr (fun s hs => by
        rw [ha s hs, ← S_mul]
        exact S_congr (fun l _ => ring_eq [w u s, a l, vert m A (t l) s]))
      rw [e2, S_swap]
      exact S_congr (fun l _ => by rw [S_mul, hV, hH])
    rw [e1]
    refine le_tr (le_ab _) (le_tr (ab_S _ _) (S_le (fun l hl => ?_)))
    rw [ab_mul]
    exact le_tr (mul_le_r (ab_nn _) (ha1 l hl)) (le_eq (ring_eq [ab (dot d u H l)]))
  · rw [← S_const]
    exact S_le (fun l _ => by rw [hH]; exact ab_pair_le _ _ _)
end
end ZRC
