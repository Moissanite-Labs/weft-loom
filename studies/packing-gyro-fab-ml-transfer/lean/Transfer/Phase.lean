import PackingGyroFab.Examples

namespace Transfer.Phase
open PackingGyroFab

/-- Integrated squared distance on one gap, in units of 1/12. -/
def cost (g : Rat) := g * g * g

/-- The excess over the tangent at the equal gap is a weighted square. -/
theorem gap_excess (g a : Rat) :
    cost g - cost a - 3*a*a*(g-a) = (g-a)*(g-a)*(g+2*a) := by
  unfold cost
  grind

/-- Any unequal gap makes the count-normalised cost strictly greater than one.
Inputs are gaps multiplied by the number of slots, so their mean is one. -/
theorem grid_optimal (l : List Rat) (hn : ∀ x ∈ l, 0 ≤ x)
    (hs : tally (fun x => x-1) l = 0) (hu : ∃ x ∈ l, x ≠ 1) :
    tally (fun _ => (1 : Rat)) l < tally cost l := by
  have bound : ∀ t : List Rat, (∀ x ∈ t, 0 ≤ x) →
      let D := tally cost t - tally (fun _ => (1 : Rat)) t - 3 * tally (fun x => x-1) t
      0 ≤ D ∧ ((∃ x ∈ t, x ≠ 1) → 0 < D) := by
    intro t
    induction t with
    | nil => simp [tally]; decide +kernel
    | cons x t ih =>
      intro h
      obtain ⟨p,q⟩ := ih (fun y hy => h y (List.mem_cons_of_mem _ hy))
      have hx := h x List.mem_cons_self
      have e := gap_excess x 1
      have c : cost 1 = 1 := by decide +kernel
      have ge := Rat.mul_nonneg (self_mul_nonneg (x-1)) (b := x+2*1) (by grind)
      simp only [tally, List.mem_cons]
      constructor
      · grind
      · rintro ⟨y, hy, ne⟩
        rcases hy with rfl | hy
        · have := Rat.mul_pos (self_mul_pos (a := y-1) (by grind)) (b := y+2*1) (by grind)
          grind
        · have := q ⟨y,hy,ne⟩
          grind
  have := (bound l hn).2 hu
  grind

/-- A gap cost accumulator only needs three possible increments. -/
theorem insertion_cost {t : Rat} {N a b i : Nat} (h : Nearest t N a b)
    (hi : i < N) {g : Rat} (hg : IsGap t N i g) :
    cost g = cost (spot t a) ∨ cost g = cost (1-spot t b) ∨
      cost g = cost (spot t a + (1-spot t b)) := by
  rcases three_distances h hi with u|v|w
  · exact Or.inl (congrArg cost (hg.unique u.2))
  · exact Or.inr (Or.inl (congrArg cost (hg.unique v.2)))
  · exact Or.inr (Or.inr (congrArg cost (hg.unique w.2.2)))

theorem eighth_slot_cost {k i : Nat} (hk : 3 ≤ k) (hi : i < 8)
    {g : Rat} (h : IsGap (fibStep k) 8 i g) :
    cost g = cost ((fibN (k+2-3) : Rat) / fibN (k+3)) ∨
    cost g = cost ((fibN (k+1-3) : Rat) / fibN (k+3)) :=
  (fibonacci_fraction_two_gaps hk hi).imp
    (fun u => congrArg cost (h.unique u)) (fun u => congrArg cost (h.unique u))

/-- A zero collision for the short step, a strict margin for the ideal one. -/
theorem ninth_collision {g : Quad 5} (hg : IsGap turn 9 0 g) :
    IsGap ((3 : Rat)/8) 9 0 0 ∧ 0 < (9 : Nat) * g := by
  have h := golden_gap_floor (N := 9) (by decide) (by decide) hg
  exact ⟨Examples.three_eighths_returns, Std.lt_of_lt_of_le (by decide +kernel : 0 < 2-golden) h⟩

theorem return_threshold (n : Nat) :
    (∃ p q : Int, (n : Int) < q ∧ miss rootTwo p q < Quad.ofRat (9/25)) ∧
    ∀ p q : Int, 0 < q → Quad.ofRat (9/25) < miss golden p q :=
  ⟨(golden_versus_root_two (c := 9/25) (by decide +kernel) (by decide +kernel)).1 n,
    fun p q h => Std.lt_of_lt_of_le (by decide +kernel : Quad.ofRat (9/25) < 2-golden) (golden_floor p q h)⟩

def Budget (n : Nat) (r : Quad 5) := ∃ u, Spread turn n u ∧ u ≤ r

theorem known_and_jump {n : Nat} (h : 2 ≤ n) :
    Spread (1/(n : Rat)) n 1 ∧ (∃ r, Spread turn n r ∧ 1 < r) ∧
    Budget 8 2 ∧ (∃ r, Spread turn 9 r ∧ 2 < r) := by
  obtain ⟨hg,r,hs,hr,_⟩ := golden_never_best_for_known_count h
  obtain ⟨he,hn⟩ := Examples.ratio_jumps_after_eight
  exact ⟨hg, ⟨r,hs,hr⟩, ⟨_,he,by decide +kernel⟩, ⟨_,hn,by decide +kernel⟩⟩

end Transfer.Phase
