import PackingGyroFab.Rotation
/-
The rotation by the golden ratio and by Fibonacci fractions: all distances for every number of points,
the bounds that hold for all counts at once, and what fails for a single count.
-/
namespace PackingGyroFab
open Lean.Grind

/-- Fibonacci numbers as natural numbers, used to count points. -/
def fibN : Nat → Nat
  | 0 => 0
  | 1 => 1
  | n + 2 => fibN n + fibN (n + 1)

theorem fibN_cast (n : Nat) : (fibN n : Int) = fib n ∧ (fibN (n + 1) : Int) = fib (n + 1) := by
  induction n with
  | zero => decide
  | succ n ih => refine ⟨ih.2, ?_⟩; simp only [fibN, fib]; omega

theorem fibN_pos (n : Nat) : 0 < fibN (n + 1) := by
  have := (fibN_cast n).2; have := (fib_nonneg n).2; omega

theorem fibN_mono (n : Nat) : fibN n ≤ fibN (n + 1) := by
  have := fibN_cast n; have := fib_mono n; omega

section General
variable {K : Type} [CommRing K] [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K]
  [DecidableLT K]

/-- `1, θ, 1 - θ, ...`: each term is the difference of the two before it. -/
def eps (θ : K) : Nat → K
  | 0 => 1
  | 1 => θ
  | n + 2 => eps θ n - eps θ (n + 1)

/-- The rotation behaves like the golden one up to index `M`: the terms stay positive. -/
structure Golden (θ : K) (M : Nat) : Prop where
  step : 0 < θ ∧ θ < 1
  pos : ∀ n, n ≤ M → 0 < eps θ n

variable {θ : K} {M : Nat}

omit [DecidableLT K] in
theorem Golden.decreasing (h : Golden θ M) (n : Nat) (hn : n + 2 ≤ M) : eps θ (n + 1) < eps θ n := by
  have := h.pos (n + 2) hn; simp only [eps] at this; grind

omit [DecidableLT K] in
theorem Golden.le_one (h : Golden θ M) (n : Nat) (hn : n + 1 ≤ M) : eps θ n ≤ 1 := by
  induction n with
  | zero => exact Std.le_refl _
  | succ n ih => have := h.decreasing n (by omega); have := ih (by omega); grind

/-- Fibonacci-numbered points fall alternately just after and just before the start. -/
theorem Golden.spot_fib (h : Golden θ M) (n : Nat) (hn : n + 2 ≤ M) :
    (alt (n + 1) = -1 → spot θ (fibN (n + 1)) = eps θ (n + 1)) ∧
    (alt (n + 1) = 1 → spot θ (fibN (n + 1)) = 1 - eps θ (n + 1)) ∧
    (alt (n + 1) = -1 → spot θ (fibN (n + 2)) = 1 - eps θ (n + 2)) ∧
    (alt (n + 1) = 1 → spot θ (fibN (n + 2)) = eps θ (n + 2)) := by
  induction n with
  | zero =>
    have := spot_one h.step.2
    simp only [fibN, alt, eps] at *
    exact ⟨fun _ => this, fun h => absurd h (by decide), fun _ => by rw [this]; grind, fun h => absurd h (by decide)⟩
  | succ n ih =>
    obtain ⟨h1, h2, h3, h4⟩ := ih (by omega)
    have e : alt (n + 1 + 1) = -alt (n + 1) := rfl
    have hr := spot_range (Std.le_of_lt h.step.1) h.step.2 (fibN (n + 1) + fibN (n + 2))
    have hs := spot_add (Std.le_of_lt h.step.1) h.step.2 (fibN (n + 1)) (fibN (n + 2))
    have p2 := h.pos (n + 2) (by omega)
    have p3 := h.pos (n + 3) (by omega)
    have l1 := h.le_one (n + 1) (by omega)
    have e3 : eps θ (n + 3) = eps θ (n + 1) - eps θ (n + 2) := rfl
    refine ⟨fun he => h4 (by omega), fun he => h3 (by omega), fun he => ?_, fun he => ?_⟩
    · have g1 := h2 (by omega)
      have g2 := h4 (by omega)
      show spot θ (fibN (n + 1) + fibN (n + 2)) = 1 - eps θ (n + 3)
      rw [g1, g2] at hs; grind
    · have g1 := h1 (by omega)
      have g2 := h3 (by omega)
      show spot θ (fibN (n + 1) + fibN (n + 2)) = eps θ (n + 3)
      rw [g1, g2] at hs; grind

/-- Until the next Fibonacci number no point comes closer to the start. -/
theorem Golden.closest (h : Golden θ M) (n : Nat) (hn : n + 1 ≤ M) (k : Nat) (hk : 0 < k) (hk' : k < fibN (n + 2)) :
    (alt n = -1 → eps θ n ≤ spot θ k ∧ spot θ k ≤ 1 - eps θ (n + 1)) ∧
    (alt n = 1 → eps θ (n + 1) ≤ spot θ k ∧ spot θ k ≤ 1 - eps θ n) := by
  induction n using Nat.strongRecOn generalizing k with
  | _ n ih =>
    match n, hk', ih, hn with
    | 0, hk', _, _ => simp only [fibN] at hk'; omega
    | 1, hk', _, _ =>
      have hk1 : k = 1 := by simp only [fibN] at hk'; omega
      have := spot_one h.step.2
      subst hk1
      refine ⟨fun _ => ?_, fun he => absurd he (by decide)⟩
      simp only [eps] at *; rw [this]; grind
    | n + 2, hk', ih, hn =>
      have e : alt (n + 2) = alt n := by simp only [alt]; omega
      have e1 : alt (n + 1) = -alt n := rfl
      have p3 := h.pos (n + 3) hn
      have p2 := h.pos (n + 2) (by omega)
      have e3 : eps θ (n + 3) = eps θ (n + 1) - eps θ (n + 2) := rfl
      have e2 : eps θ (n + 2) = eps θ n - eps θ (n + 1) := rfl
      have l1 := h.le_one (n + 1) (by omega)
      rcases Nat.lt_trichotomy k (fibN (n + 3)) with h1 | h1 | h1
      · obtain ⟨g1, g2⟩ := ih (n + 1) (by omega) (by omega) k hk h1
        refine ⟨fun he => ?_, fun he => ?_⟩
        · have := g2 (by omega); grind
        · have := g1 (by omega); grind
      · subst h1
        obtain ⟨_, _, g3, g4⟩ := h.spot_fib (n + 1) (by omega)
        refine ⟨fun he => ?_, fun he => ?_⟩
        · have := g3 (by simp only [alt] at *; omega); rw [this]; grind
        · have := g4 (by simp only [alt] at *; omega); rw [this]; grind
      · obtain ⟨j, rfl⟩ := Nat.exists_eq_add_of_lt h1
        rw [Nat.add_assoc] at *
        have hj : j + 1 < fibN (n + 2) := by
          have : fibN (n + 2 + 2) = fibN (n + 2) + fibN (n + 3) := rfl
          omega
        obtain ⟨f1, f2⟩ := ih n (by omega) (by omega) (j + 1) (by omega) hj
        obtain ⟨_, _, g3, g4⟩ := h.spot_fib (n + 1) (by omega)
        have hs := spot_add (Std.le_of_lt h.step.1) h.step.2 (fibN (n + 3)) (j + 1)
        have hr := spot_range (Std.le_of_lt h.step.1) h.step.2 (fibN (n + 3) + (j + 1))
        refine ⟨fun he => ?_, fun he => ?_⟩
        · have a1 := g3 (by simp only [alt] at *; omega)
          have a2 := f1 (by omega)
          rw [show n + 1 + 2 = n + 3 from rfl] at a1
          rw [a1] at hs; grind
        · have a1 := g4 (by simp only [alt] at *; omega)
          have a2 := f2 (by omega)
          rw [show n + 1 + 2 = n + 3 from rfl] at a1
          rw [a1] at hs; grind

/-- Between two Fibonacci numbers the closest steps are the two last Fibonacci numbers. -/
theorem Golden.nearest (h : Golden θ M) {n N : Nat} (hn : n + 2 ≤ M) (h1 : fibN (n + 2) < N) (h2 : N ≤ fibN (n + 3)) :
    (alt (n + 1) = -1 → Nearest θ N (fibN (n + 1)) (fibN (n + 2)) ∧ spot θ (fibN (n + 1)) = eps θ (n + 1) ∧
      1 - spot θ (fibN (n + 2)) = eps θ (n + 2)) ∧
    (alt (n + 1) = 1 → Nearest θ N (fibN (n + 2)) (fibN (n + 1)) ∧ spot θ (fibN (n + 2)) = eps θ (n + 2) ∧
      1 - spot θ (fibN (n + 1)) = eps θ (n + 1)) := by
  obtain ⟨g1, g2, g3, g4⟩ := h.spot_fib n hn
  have c := h.closest (n + 1) hn
  have q1 := fibN_pos n
  have q2 : 0 < fibN (n + 2) := fibN_pos (n + 1)
  have q3 : fibN (n + 1) ≤ fibN (n + 2) := fibN_mono (n + 1)
  have p1 := h.pos (n + 1) (by omega)
  have p2 := h.pos (n + 2) (by omega)
  have hs : 0 ≤ θ ∧ θ < 1 := ⟨Std.le_of_lt h.step.1, h.step.2⟩
  constructor
  · intro he
    have a1 := g1 he
    have a2 := g3 he
    refine ⟨⟨hs, fun k h3 h4 => ?_, ⟨q1, by omega⟩, ⟨q2, h1⟩, fun k h3 h4 => ?_, fun k h3 h4 => ?_⟩, a1, by rw [a2]; grind⟩
    all_goals have := (c k h3 (Nat.lt_of_lt_of_le h4 h2)).1 he
    · grind
    · rw [a1]; exact this.1
    · rw [a2]; exact this.2
  · intro he
    have a1 := g2 he
    have a2 := g4 he
    refine ⟨⟨hs, fun k h3 h4 => ?_, ⟨q2, h1⟩, ⟨q1, by omega⟩, fun k h3 h4 => ?_, fun k h3 h4 => ?_⟩, a2, by rw [a1]; grind⟩
    all_goals have := (c k h3 (Nat.lt_of_lt_of_le h4 h2)).2 he
    · grind
    · rw [a2]; exact this.1
    · rw [a1]; exact this.2

variable [DecidableLE K]

/-- The largest distance is `r` times the smallest one. -/
def Spread (θ : K) (N : Nat) (r : K) : Prop := ∃ lo hi, (∃ i, i < N ∧ IsGap θ N i lo) ∧ (∃ i, i < N ∧ IsGap θ N i hi) ∧
  (∀ i, i < N → ∀ g, IsGap θ N i g → lo ≤ g ∧ g ≤ hi) ∧ hi = r * lo

/-- Spread from the two basic distances `α`, `β` and, if some points are left, their sum. -/
theorem Nearest.spread {N a b : Nat} (h : Nearest θ N a b) {α β lo hi r : K} (ha : spot θ a = α) (hb : 1 - spot θ b = β)
    (hl : lo = α ∨ lo = β) (h1 : lo ≤ α) (h2 : lo ≤ β)
    (hh : (N < a + b ∧ hi = α + β) ∨ (N = a + b ∧ (hi = α ∨ hi = β) ∧ α ≤ hi ∧ β ≤ hi)) (hr : hi = r * lo) :
    Spread θ N r := by
  have fa := h.first
  have fb := h.last
  have hα : 0 < α := ha ▸ h.apart a fa.1 fa.2
  have hβ : 0 < β := by have := spot_range h.step.1 h.step.2 b; grind
  have ga : IsGap θ N 0 α := ha ▸ h.gap_first (by omega)
  have gb : IsGap θ N (N - 1) β := hb ▸ h.gap_last (by omega) (by omega)
  refine ⟨lo, hi, ?_, ?_, fun i hi' g hg => ?_, hr⟩
  · rcases hl with e | e <;> rw [e]
    · exact ⟨0, by omega, ga⟩
    · exact ⟨N - 1, by omega, gb⟩
  · rcases hh with ⟨h3, e⟩ | ⟨_, e | e, _⟩ <;> rw [e]
    · exact ⟨N - a, by omega, by have := h.gap_joined (i := N - a) (by omega) (by omega); rwa [ha, hb] at this⟩
    · exact ⟨0, by omega, ga⟩
    · exact ⟨N - 1, by omega, gb⟩
  · rcases three_distances h hi' with ⟨_, h4⟩ | ⟨_, h4⟩ | ⟨h5, h6, h4⟩ <;> have e := hg.unique h4
    · rw [ha] at e; grind
    · rw [hb] at e; grind
    · rw [ha, hb] at e
      rcases hh with h7 | h7
      · grind
      · omega

/-- The spread determines its ratio. -/
theorem Spread.unique {N : Nat} {r s : K} (h1 : Spread θ N r) (h2 : Spread θ N s) (hp : ∀ i, i < N → ∀ g, IsGap θ N i g → 0 < g)
    (hc : ∀ x y : K, x * y = 0 → x = 0 ∨ y = 0) : r = s := by
  obtain ⟨lo, hi, ⟨i, hi1, gi⟩, ⟨j, hj, gj⟩, hall, he⟩ := h1
  obtain ⟨lo', hi', ⟨i', hi1', gi'⟩, ⟨j', hj', gj'⟩, hall', he'⟩ := h2
  have e1 : lo = lo' := by have := (hall _ hi1' _ gi').1; have := (hall' _ hi1 _ gi).1; grind
  have e2 : hi = hi' := by have := (hall _ hj' _ gj').2; have := (hall' _ hj _ gj).2; grind
  have := hp i hi1 lo gi
  rcases hc (r - s) lo (by grind) with h | h <;> grind

/-- All distances of a golden-like rotation: two consecutive terms, and their sum while the next Fibonacci
count is not reached. -/
theorem Golden.distances (h : Golden θ M) {n N : Nat} (hn : n + 2 ≤ M) (h1 : fibN (n + 2) < N) (h2 : N ≤ fibN (n + 3))
    {i : Nat} (hi : i < N) :
    IsGap θ N i (eps θ (n + 1)) ∨ IsGap θ N i (eps θ (n + 2)) ∨ (N < fibN (n + 3) ∧ IsGap θ N i (eps θ n)) := by
  obtain ⟨g1, g2⟩ := h.nearest hn h1 h2
  have e : eps θ n = eps θ (n + 1) + eps θ (n + 2) := by simp only [eps]; grind
  have ef : fibN (n + 3) = fibN (n + 1) + fibN (n + 2) := rfl
  rcases alt_cases (n + 1) with he | he
  · obtain ⟨g, a1, a2⟩ := g2 he
    rcases three_distances g hi with ⟨_, h4⟩ | ⟨_, h4⟩ | ⟨h5, h6, h4⟩
    · rw [a1] at h4; exact Or.inr (Or.inl h4)
    · rw [a2] at h4; exact Or.inl h4
    · rw [a1, a2] at h4; exact Or.inr (Or.inr ⟨by omega, by rw [e, AddCommMonoid.add_comm]; exact h4⟩)
  · obtain ⟨g, a1, a2⟩ := g1 he
    rcases three_distances g hi with ⟨_, h4⟩ | ⟨_, h4⟩ | ⟨h5, h6, h4⟩
    · rw [a1] at h4; exact Or.inl h4
    · rw [a2] at h4; exact Or.inr (Or.inl h4)
    · rw [a1, a2] at h4; exact Or.inr (Or.inr ⟨by omega, by rw [e]; exact h4⟩)

/-- Ratio of largest to smallest distance: `ε(n+1)/ε(n+2)` at a Fibonacci count, `ε(n)/ε(n+2)` before it. -/
theorem Golden.spread (h : Golden θ M) {n N : Nat} (hn : n + 3 ≤ M) (h1 : fibN (n + 2) < N) (h2 : N ≤ fibN (n + 3)) :
    (∀ r, N = fibN (n + 3) → eps θ (n + 1) = r * eps θ (n + 2) → Spread θ N r) ∧
    (∀ r, N < fibN (n + 3) → eps θ n = r * eps θ (n + 2) → Spread θ N r) := by
  obtain ⟨g1, g2⟩ := h.nearest (by omega) h1 h2
  have e : eps θ n = eps θ (n + 1) + eps θ (n + 2) := by simp only [eps]; grind
  have ef : fibN (n + 3) = fibN (n + 1) + fibN (n + 2) := rfl
  have hd := Std.le_of_lt (h.decreasing (n + 1) hn)
  rcases alt_cases (n + 1) with he | he
  · obtain ⟨g, a1, a2⟩ := g2 he
    refine ⟨fun r h3 h4 => g.spread a1 a2 (Or.inl rfl) (Std.le_refl _) hd (Or.inr ⟨by omega, Or.inr rfl, hd, Std.le_refl _⟩) h4,
      fun r h3 h4 => g.spread a1 a2 (Or.inl rfl) (Std.le_refl _) hd (Or.inl ⟨by omega, by rw [e, AddCommMonoid.add_comm]⟩) h4⟩
  · obtain ⟨g, a1, a2⟩ := g1 he
    refine ⟨fun r h3 h4 => g.spread a1 a2 (Or.inr rfl) hd (Std.le_refl _) (Or.inr ⟨by omega, Or.inl rfl, Std.le_refl _, hd⟩) h4,
      fun r h3 h4 => g.spread a1 a2 (Or.inr rfl) hd (Std.le_refl _) (Or.inl ⟨by omega, e⟩) h4⟩

end General

/-! ## The golden angle -/

/-- `1/φ = φ - 1`, about 222.5 degrees. The golden angle of about 137.5 degrees is `1 - turn`. -/
def turn : Quad 5 := golden - 1

theorem eps_turn (n : Nat) : eps turn n = turn ^ n ∧ eps turn (n + 1) = turn ^ (n + 1) := by
  induction n with
  | zero => decide +kernel
  | succ n ih =>
    refine ⟨ih.2, ?_⟩
    have h : turn * turn = 1 - turn := by decide +kernel
    simp only [eps, ih.1, ih.2, Semiring.pow_succ]; grind

theorem turn_golden (M : Nat) : Golden turn M :=
  ⟨by decide +kernel, fun n _ => by rw [(eps_turn n).1]; exact Quad.pow_pos (by decide +kernel) n⟩

/-- Every count `N ≥ 2` lies between two Fibonacci numbers. -/
theorem fib_bracket (N : Nat) (h : 2 ≤ N) : ∃ n, fibN (n + 2) < N ∧ N ≤ fibN (n + 3) := by
  induction N with
  | zero => omega
  | succ N ih =>
    rcases Nat.lt_or_ge N 2 with h1 | h1
    · exact ⟨0, by simp only [fibN]; omega, by simp only [fibN]; omega⟩
    · obtain ⟨n, h2, h3⟩ := ih h1
      rcases Nat.lt_or_ge N (fibN (n + 3)) with h4 | h4
      · exact ⟨n, by omega, by omega⟩
      · have e : fibN (n + 1 + 3) = fibN (n + 2) + fibN (n + 3) := rfl
        have h5 : 0 < fibN (n + 2) := fibN_pos (n + 1)
        exact ⟨n + 1, by show fibN (n + 3) < N + 1; omega, by rw [e]; omega⟩

theorem turn_ratio (n : Nat) : eps turn n = golden * eps turn (n + 1) := by
  rw [(eps_turn n).1, (eps_turn n).2, Semiring.pow_succ]
  have : golden * turn = 1 := by decide +kernel
  grind

/-- The exact ratio of largest to smallest distance for every count: `φ` at Fibonacci numbers, `φ² = φ + 1` at all others. -/
theorem golden_spread {N n : Nat} (h1 : fibN (n + 2) < N) (h2 : N ≤ fibN (n + 3)) :
    Spread turn N (if N = fibN (n + 3) then golden else golden + 1) := by
  have h := (turn_golden (n + 3)).spread (Nat.le_refl _) h1 h2
  split
  · exact h.1 _ (by omega) (turn_ratio (n + 1))
  · exact h.2 _ (by omega) (by rw [turn_ratio n, turn_ratio (n + 1)]; have := golden_sq; grind)

/-- At a Fibonacci count at most two distances occur. -/
theorem fibonacci_two_gaps (n : Nat) {i : Nat} (hi : i < fibN (n + 3)) :
    IsGap turn (fibN (n + 3)) i (turn ^ (n + 1)) ∨ IsGap turn (fibN (n + 3)) i (turn ^ (n + 2)) := by
  have hlt : fibN (n + 2) < fibN (n + 3) := by
    show fibN (n + 2) < fibN (n + 1) + fibN (n + 2); have := fibN_pos n; omega
  rcases (turn_golden (n + 2)).distances (Nat.le_refl _) hlt (Nat.le_refl _) hi with h | h | h
  · rw [(eps_turn (n + 1)).1] at h; exact Or.inl h
  · rw [(eps_turn (n + 2)).1] at h; exact Or.inr h
  · omega

/-- One point later the ratio jumps from `φ` to `φ²`. -/
theorem one_past_fibonacci (n : Nat) : Spread turn (fibN (n + 4)) golden ∧ Spread turn (fibN (n + 4) + 1) (golden + 1) := by
  have h3 : fibN (n + 4) = fibN (n + 2) + fibN (n + 3) := rfl
  have h4 : fibN (n + 5) = fibN (n + 3) + fibN (n + 4) := rfl
  have h5 : fibN (n + 3) = fibN (n + 1) + fibN (n + 2) := rfl
  have p1 := fibN_pos n
  have p2 : 0 < fibN (n + 2) := fibN_pos (n + 1)
  constructor
  · have := golden_spread (N := fibN (n + 4)) (n := n + 1) (by show fibN (n + 3) < _; omega) (Nat.le_refl _)
    rwa [ite_eq_left rfl] at this
  · have := golden_spread (N := fibN (n + 4) + 1) (n := n + 2) (by show fibN (n + 4) < _; omega) (by show _ ≤ fibN (n + 5); omega)
    rwa [ite_eq_right (by show fibN (n + 4) + 1 ≠ fibN (n + 5); omega)] at this

theorem intCast_natCast {d : Nat} (n : Nat) : (((n : Int)) : Quad d) = (n : Quad d) := Ring.intCast_natCast n

/-- For every count and every point, distance times count is at least `2 - φ`. -/
theorem golden_gap_floor {N i : Nat} (hN : 2 ≤ N) (hi : i < N) {g : Quad 5} (hg : IsGap turn N i g) :
    2 - golden ≤ (N : Quad 5) * g := by
  obtain ⟨n, h1, h2⟩ := fib_bracket N hN
  have hd := turn_golden (n + 3)
  have hge : eps turn (n + 2) ≤ g := by
    have d1 := Std.le_of_lt (hd.decreasing (n + 1) (by omega))
    have d0 := Std.le_of_lt (hd.decreasing n (by omega))
    rcases hd.distances (by omega) h1 h2 hi with h | h | ⟨_, h⟩ <;> rw [hg.unique h]
    · exact d1
    · exact Std.le_refl _
    · exact Std.le_trans d1 d0
  have hf := golden_floor (fib (n + 3)) (fib (n + 2)) (fib_nonneg (n + 1)).2
  unfold miss at hf
  rw [fib_error_abs, ← (fibN_cast (n + 2)).1, intCast_natCast] at hf
  rw [(eps_turn (n + 2)).1] at hge
  have hp : 0 < turn ^ (n + 2) := Quad.pow_pos (by decide +kernel) _
  have hle : (fibN (n + 2) : Quad 5) ≤ (N : Quad 5) := by
    rw [← intCast_natCast, ← intCast_natCast]; exact Quad.intCast_le.mpr (by omega)
  have h0 : (0 : Quad 5) ≤ (N : Quad 5) := by
    rw [← intCast_natCast]; exact (Quad.intCast_le (a := 0)).mpr (by omega)
  have h3 := Quad.mul_nonneg (Quad.sub_nonneg.mpr hle) (Std.le_of_lt hp)
  have h4 := Quad.mul_nonneg h0 (Quad.sub_nonneg.mpr hge)
  have e : (golden - 1) ^ (n + 2) = turn ^ (n + 2) := rfl
  rw [e] at hf; grind

/-! ## Steps that are fractions -/

theorem spot_unit {N : Nat} (hN : 2 ≤ N) (k : Nat) (hk : k < N) : spot (1 / (N : Rat)) k = k / N := by
  have h0 : (0 : Rat) < N := Rat.natCast_pos.mpr (by omega)
  induction k with
  | zero => simp only [spot]; grind
  | succ k ih =>
    have h1 : ((k : Rat) + 1) < N := by
      have := Rat.natCast_lt_natCast.mpr hk; rw [Rat.natCast_add] at this; exact this
    have h2 : (k : Rat) / N + 1 / N < 1 := by
      have : (k : Rat) / N + 1 / N = (k + 1) / N := by grind
      rw [this]; exact Rat.div_lt_iff h0 |>.mpr (by grind)
    simp only [spot]; rw [ih (by omega), ite_eq_left h2, Rat.natCast_add]; grind

/-- For a known count `N` the plain step `1/N` spaces the points evenly: ratio 1. -/
theorem equal_steps_even {N : Nat} (hN : 2 ≤ N) : Spread (1 / (N : Rat)) N 1 := by
  have h0 : (0 : Rat) < N := Rat.natCast_pos.mpr (by omega)
  have h1 : (1 : Rat) < N := Rat.natCast_lt_natCast.mpr (show 1 < N by omega)
  have s1 := spot_unit hN 1 (by omega)
  have s2 := spot_unit hN (N - 1) (by omega)
  have e2 : ((N - 1 : Nat) : Rat) = N - 1 := by
    have := Rat.natCast_add (N - 1) 1; rw [show N - 1 + 1 = N by omega] at this; grind
  have mono : ∀ {x y : Nat}, x ≤ y → (x : Rat) / N ≤ y / N := fun h =>
    div_le_iff h0 |>.mpr (by have := Rat.natCast_le_natCast.mpr h; grind)
  have hn : Nearest (1 / (N : Rat)) N 1 (N - 1) := by
    refine ⟨⟨le_div_iff h0 |>.mpr (by grind), Rat.div_lt_iff h0 |>.mpr (by grind)⟩, fun k h2 h3 => ?_, by omega, by omega, fun k h2 h3 => ?_, fun k h2 h3 => ?_⟩
    · rw [spot_unit hN k h3]
      exact Rat.lt_div_iff h0 |>.mpr (by have := Rat.natCast_pos.mpr h2; grind)
    · rw [s1, spot_unit hN k h3]; exact mono h2
    · rw [s2, spot_unit hN k h3]; exact mono (by omega)
  exact hn.spread (α := 1 / N) (β := 1 / N) (by rw [s1]; rfl) (by rw [s2, e2]; grind) (Or.inl rfl) (Std.le_refl _)
    (Std.le_refl _) (Or.inr ⟨by omega, Or.inl rfl, Std.le_refl _, Std.le_refl _⟩) (by grind)

/-- A step `p/q` returns to its start after `q` steps. From the count `q + 1` on, two points coincide. -/
theorem fraction_returns (p q : Nat) (hp : p < q) {N : Nat} (hN : q < N) : IsGap ((p : Rat) / q) N 0 0 := by
  have h0 : (0 : Rat) < q := Rat.natCast_pos.mpr (by omega)
  have hs : 0 ≤ (p : Rat) / q ∧ (p : Rat) / q < 1 :=
    ⟨le_div_iff h0 |>.mpr (by have := Quad.natCast_nonneg p; grind),
     Rat.div_lt_iff h0 |>.mpr (by have := Rat.natCast_lt_natCast.mpr hp; grind)⟩
  have key : ∀ k : Nat, ∃ m : Int, spot ((p : Rat) / q) k = k * ((p : Rat) / q) - m := by
    intro k
    induction k with
    | zero => exact ⟨0, by simp only [spot]; grind⟩
    | succ k ih =>
      obtain ⟨m, hm⟩ := ih
      simp only [spot]; rw [Rat.natCast_add]
      split
      · exact ⟨m, by rw [hm]; grind⟩
      · exact ⟨m + 1, by rw [hm, Rat.intCast_add]; grind⟩
  have hz : spot ((p : Rat) / q) q = 0 := by
    obtain ⟨m, hm⟩ := key q
    have hr := spot_range hs.1 hs.2 q
    have e : (q : Rat) * ((p : Rat) / q) - m = ((p : Int) - m : Int) := by
      rw [Rat.intCast_sub, Rat.intCast_natCast]; grind
    rw [e] at hm
    rw [hm] at hr ⊢
    have h1 := Rat.intCast_lt_intCast (a := (p : Int) - m) (b := 1) |>.mp hr.2
    have h2 := Rat.intCast_le_intCast (a := 0) (b := (p : Int) - m) |>.mp hr.1
    rw [show (p : Int) - m = 0 by omega]; rfl
  refine ⟨⟨q, hN, by omega, ?_⟩, fun j _ _ => ?_⟩
  · rw [hz]; simp only [spot, ahead]; grind
  · have := spot_range hs.1 hs.2 j
    simp only [spot, ahead]; grind

/-- "The golden angle gives the most even spacing for each fixed number of points" fails for every number `N ≥ 2`:
the step `1/N` has ratio 1, the golden step `φ` or `φ²`. -/
theorem golden_never_best_for_known_count {N : Nat} (hN : 2 ≤ N) :
    Spread (1 / (N : Rat)) N 1 ∧ ∃ r, Spread turn N r ∧ 1 < r ∧ (r = golden ∨ r = golden + 1) := by
  obtain ⟨n, h1, h2⟩ := fib_bracket N hN
  refine ⟨equal_steps_even hN, _, golden_spread h1 h2, ?_, ?_⟩
  · split <;> decide +kernel
  · split
    · exact Or.inl rfl
    · exact Or.inr rfl

/-! ## Comparison with `√2` -/

instance {K : Type} [CommRing K] [LE K] [LT K] [Std.IsLinearOrder K] [DecidableLT K] [DecidableLE K] (θ : K) (N a b : Nat) :
    Decidable (Nearest θ N a b) :=
  decidable_of_iff ((0 ≤ θ ∧ θ < 1) ∧ (∀ k, k < N → 0 < k → 0 < spot θ k) ∧ (0 < a ∧ a < N) ∧ (0 < b ∧ b < N) ∧
    (∀ k, k < N → 0 < k → spot θ a ≤ spot θ k) ∧ (∀ k, k < N → 0 < k → spot θ k ≤ spot θ b))
    ⟨fun ⟨h1, h2, h3, h4, h5, h6⟩ => ⟨h1, fun k a b => h2 k b a, h3, h4, fun k a b => h5 k b a, fun k a b => h6 k b a⟩,
     fun ⟨h1, h2, h3, h4, h5, h6⟩ => ⟨h1, fun k a b => h2 k b a, h3, h4, fun k a b => h5 k b a, fun k a b => h6 k b a⟩⟩

/-- Six points with the step `√2 - 1` have ratio `2 + √2`, more than the golden step ever has. -/
theorem root_two_spread : Spread (rootTwo - 1) 6 (2 + rootTwo) ∧ 27/8 < 2 + rootTwo ∧ golden + 1 < 21/8 := by
  have h : Nearest (rootTwo - 1) 6 5 2 := by decide +kernel
  refine ⟨h.spread rfl rfl (Or.inl rfl) ?_ ?_ (Or.inl ⟨?_, rfl⟩) ?_, ?_, ?_⟩ <;> decide +kernel

/-! ## Fibonacci fractions as steps -/

/-- The step `F(k+2)/F(k+3)`. -/
def fibStep (k : Nat) : Rat := (fibN (k + 2) : Rat) / fibN (k + 3)

theorem eps_fibStep (k n : Nat) (hn : n ≤ k + 2) :
    eps (fibStep k) n = (fibN (k + 3 - n) : Rat) / fibN (k + 3) ∧
    eps (fibStep k) (n + 1) = (fibN (k + 3 - (n + 1)) : Rat) / fibN (k + 3) := by
  have h0 : (fibN (k + 3) : Rat) ≠ 0 := by
    have : (0 : Rat) < fibN (k + 3) := Rat.natCast_pos.mpr (fibN_pos (k + 2)); grind
  induction n with
  | zero => exact ⟨by simp only [eps, Nat.sub_zero]; grind, rfl⟩
  | succ n ih =>
    obtain ⟨h1, h2⟩ := ih (by omega)
    refine ⟨h2, ?_⟩
    obtain ⟨m, hm⟩ := Nat.exists_eq_add_of_le (show n + 2 ≤ k + 3 by omega)
    have e : fibN (m + 2) = fibN m + fibN (m + 1) := rfl
    simp only [eps]; rw [h1, h2, hm, show n + 2 + m - n = m + 2 by omega, show n + 2 + m - (n + 1) = m + 1 by omega,
      show n + 2 + m - (n + 1 + 1) = m by omega, e, Rat.natCast_add]; grind

theorem fibStep_golden (k : Nat) : Golden (fibStep k) (k + 2) := by
  have h0 : (0 : Rat) < fibN (k + 3) := Rat.natCast_pos.mpr (fibN_pos (k + 2))
  have h1 : (0 : Rat) < fibN (k + 2) := Rat.natCast_pos.mpr (fibN_pos (k + 1))
  have h2 : (fibN (k + 2) : Rat) < fibN (k + 3) := Rat.natCast_lt_natCast.mpr (by
    show fibN (k + 2) < fibN (k + 1) + fibN (k + 2); have := fibN_pos k; omega)
  refine ⟨⟨Rat.lt_div_iff h0 |>.mpr (by grind), Rat.div_lt_iff h0 |>.mpr (by grind)⟩, fun n hn => ?_⟩
  rw [(eps_fibStep k n hn).1]
  obtain ⟨m, hm⟩ := Nat.exists_eq_add_of_le (show n + 1 ≤ k + 3 by omega)
  have h3 : (0 : Rat) < fibN (m + 1) := Rat.natCast_pos.mpr (fibN_pos m)
  rw [show k + 3 - n = m + 1 by omega]
  exact Rat.lt_div_iff h0 |>.mpr (by grind)

/-- With the step `F(k+2)/F(k+3)` and a Fibonacci number of points, at most two distances occur, both with
denominator `F(k+3)`. -/
theorem fibonacci_fraction_two_gaps {k n : Nat} (hn : n ≤ k) {i : Nat} (hi : i < fibN (n + 3)) :
    IsGap (fibStep k) (fibN (n + 3)) i ((fibN (k + 2 - n) : Rat) / fibN (k + 3)) ∨
    IsGap (fibStep k) (fibN (n + 3)) i ((fibN (k + 1 - n) : Rat) / fibN (k + 3)) := by
  have hlt : fibN (n + 2) < fibN (n + 3) := by
    show fibN (n + 2) < fibN (n + 1) + fibN (n + 2); have := fibN_pos n; omega
  have e1 := (eps_fibStep k (n + 1) (by omega)).1
  have e2 := (eps_fibStep k (n + 2) (by omega)).1
  rw [show k + 3 - (n + 1) = k + 2 - n by omega] at e1
  rw [show k + 3 - (n + 2) = k + 1 - n by omega] at e2
  rcases (fibStep_golden k).distances (n := n) (by omega) hlt (Nat.le_refl _) hi with h | h | h
  · rw [e1] at h; exact Or.inl h
  · rw [e2] at h; exact Or.inr h
  · omega

end PackingGyroFab
