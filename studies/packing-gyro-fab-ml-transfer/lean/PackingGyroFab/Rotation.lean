import PackingGyroFab.Golden
/-
Points `0, θ, 2θ, ...` on a circle of length 1, and the distances between neighbours.
The results hold over any ordered commutative ring, so they apply to fractions and to `ℚ(√d)`.
-/
namespace PackingGyroFab
open Lean.Grind

section General
variable {K : Type} [CommRing K] [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K]
  [DecidableLT K]

/-- Position of the `n`-th point: `n θ` with whole turns removed. -/
def spot (θ : K) : Nat → K
  | 0 => 0
  | n + 1 => if spot θ n + θ < 1 then spot θ n + θ else spot θ n + θ - 1

theorem spot_range {θ : K} (h0 : 0 ≤ θ) (h1 : θ < 1) (n : Nat) : 0 ≤ spot θ n ∧ spot θ n < 1 := by
  induction n with
  | zero => simp only [spot]; exact ⟨by grind, OrderedRing.zero_lt_one⟩
  | succ n ih => simp only [spot]; grind

theorem spot_one {θ : K} (h1 : θ < 1) : spot θ 1 = θ := by simp only [spot]; grind

/-- Positions add up, except for at most one whole turn. -/
theorem spot_add {θ : K} (h0 : 0 ≤ θ) (h1 : θ < 1) (i j : Nat) :
    spot θ (i + j) = spot θ i + spot θ j ∨ spot θ (i + j) = spot θ i + spot θ j - 1 := by
  induction j with
  | zero => left; simp only [spot, Nat.add_zero]; grind
  | succ j ih =>
    have hi := spot_range h0 h1 i
    have hj := spot_range h0 h1 j
    have hij := spot_range h0 h1 (i + j)
    rw [show i + (j + 1) = i + j + 1 by omega]
    simp only [spot]
    generalize spot θ (i + j) = z at *
    grind

variable [DecidableLE K]

/-- Way from `x` to `y` in the positive direction. -/
def ahead (x y : K) : K := if x ≤ y then y - x else y - x + 1

/-- `g` is the distance from point `i` to the next one, among the first `N` points. -/
structure IsGap (θ : K) (N i : Nat) (g : K) : Prop where
  attained : ∃ j, j < N ∧ j ≠ i ∧ ahead (spot θ i) (spot θ j) = g
  least : ∀ j, j < N → j ≠ i → g ≤ ahead (spot θ i) (spot θ j)

theorem IsGap.unique {θ : K} {N i : Nat} {g h : K} (h1 : IsGap θ N i g) (h2 : IsGap θ N i h) : g = h := by
  obtain ⟨j, a, b, c⟩ := h1.attained
  obtain ⟨j', a', b', c'⟩ := h2.attained
  have := h1.least j' a' b'
  have := h2.least j a b
  grind

theorem ahead_later {θ : K} (h0 : 0 ≤ θ) (h1 : θ < 1) (i k : Nat) : ahead (spot θ i) (spot θ (i + k)) = spot θ k := by
  have hi := spot_range h0 h1 i
  have hk := spot_range h0 h1 k
  unfold ahead
  rcases spot_add h0 h1 i k with h | h <;> rw [h] <;> split <;> grind

theorem ahead_earlier {θ : K} (h0 : 0 ≤ θ) (h1 : θ < 1) (i k : Nat) (hp : 0 < spot θ k) :
    ahead (spot θ (i + k)) (spot θ i) = 1 - spot θ k := by
  have hi := spot_range h0 h1 i
  have hk := spot_range h0 h1 k
  unfold ahead
  rcases spot_add h0 h1 i k with h | h <;> rw [h] <;> split <;> grind

/-- Data that fixes all distances: `a` is the step whose point lies closest after the start,
`b` the one closest before it. -/
structure Nearest (θ : K) (N a b : Nat) : Prop where
  step : 0 ≤ θ ∧ θ < 1
  apart : ∀ k, 0 < k → k < N → 0 < spot θ k
  first : 0 < a ∧ a < N
  last : 0 < b ∧ b < N
  above : ∀ k, 0 < k → k < N → spot θ a ≤ spot θ k
  below : ∀ k, 0 < k → k < N → spot θ k ≤ spot θ b

variable {θ : K} {N a b : Nat}

omit [DecidableLE K] in
theorem Nearest.cover (h : Nearest θ N a b) : N ≤ a + b := by
  rcases Nat.lt_or_ge (a + b) N with h1 | h1
  · have h2 := h.above (a + b) (by have := h.first; omega) h1
    have h3 := h.below (a + b) (by have := h.first; omega) h1
    have h4 := spot_add h.step.1 h.step.2 a b
    have h5 := h.apart a h.first.1 h.first.2
    have h6 := spot_range h.step.1 h.step.2 b
    grind
  · exact h1

omit [DecidableLE K] in
theorem Nearest.ne (h : Nearest θ N a b) (h3 : 3 ≤ N) : a ≠ b := by
  intro e
  subst e
  have h1 := h.above 1 (by omega) (by omega)
  have h2 := h.below 1 (by omega) (by omega)
  have h4 := h.above 2 (by omega) (by omega)
  have h5 := h.below 2 (by omega) (by omega)
  have h6 := spot_add h.step.1 h.step.2 1 1
  have h7 := h.apart 1 (by omega) (by omega)
  have h8 := spot_range h.step.1 h.step.2 1
  rw [show 1 + 1 = 2 from rfl] at h6
  grind

/-- Points with a later neighbour `a` steps on. -/
theorem Nearest.gap_first (h : Nearest θ N a b) {i : Nat} (hi : i + a < N) : IsGap θ N i (spot θ a) := by
  obtain ⟨h0, h1⟩ := h.step
  refine ⟨⟨i + a, hi, by have := h.first; omega, ahead_later h0 h1 i a⟩, fun j hj hne => ?_⟩
  rcases Nat.lt_or_ge i j with h2 | h2
  · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_lt h2
    rw [Nat.add_assoc, ahead_later h0 h1]; exact h.above _ (by omega) (by omega)
  · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le h2
    have hk : 0 < k := by omega
    rw [ahead_earlier h0 h1 j k (h.apart k hk (by omega))]
    have h3 := spot_add h0 h1 k a
    have h4 := h.above (k + a) (by omega) (by omega)
    have h5 := spot_range h0 h1 k
    have h6 := spot_range h0 h1 (k + a)
    grind

/-- Points with an earlier neighbour `b` steps back. -/
theorem Nearest.gap_last (h : Nearest θ N a b) {i : Nat} (hi : i < N) (hb : b ≤ i) : IsGap θ N i (1 - spot θ b) := by
  obtain ⟨h0, h1⟩ := h.step
  obtain ⟨c, rfl⟩ := Nat.exists_eq_add_of_le hb
  refine ⟨⟨c, by omega, by have := h.last; omega, ?_⟩, fun j hj hne => ?_⟩
  · rw [Nat.add_comm b c]; exact ahead_earlier h0 h1 c b (h.apart b h.last.1 h.last.2)
  · rcases Nat.lt_or_ge (b + c) j with h2 | h2
    · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_lt h2
      rw [Nat.add_assoc, ahead_later h0 h1]
      have h3 := spot_add h0 h1 (k + 1) b
      have h4 := h.below (k + 1 + b) (by omega) (by omega)
      have h5 := h.apart (k + 1) (by omega) (by omega)
      have h6 := spot_range h0 h1 (k + 1 + b)
      grind
    · obtain ⟨k, hk⟩ := Nat.exists_eq_add_of_le h2
      rw [hk, ahead_earlier h0 h1 j k (h.apart k (by omega) (by omega))]
      have := h.below k (by omega) (by omega)
      grind

/-- All other points: the two distances join. -/
theorem Nearest.gap_joined (h : Nearest θ N a b) {i : Nat} (ha : N ≤ i + a) (hb : i < b) :
    IsGap θ N i (spot θ a + (1 - spot θ b)) := by
  obtain ⟨h0, h1⟩ := h.step
  have hf := h.first
  have hl := h.last
  have hab : a ≠ b := by
    rcases Nat.lt_or_ge N 3 with h3 | h3
    · omega
    · exact h.ne h3
  have hra := spot_range h0 h1 a
  have hrb := spot_range h0 h1 b
  have hpa := h.apart a hf.1 hf.2
  have hle := h.above b hl.1 hl.2
  constructor
  · rcases Nat.lt_or_ge a b with h2 | h2
    · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_lt h2
      refine ⟨i - (k + 1), by omega, by omega, ?_⟩
      have h3 := h.apart (k + 1) (by omega) (by omega)
      have h4 := ahead_earlier h0 h1 (i - (k + 1)) (k + 1) h3
      rw [show i - (k + 1) + (k + 1) = i by omega] at h4
      have h5 := spot_add h0 h1 a (k + 1)
      have h6 := spot_range h0 h1 (k + 1)
      rw [h4]; rw [Nat.add_assoc] at *; grind
    · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le h2
      refine ⟨i + k, by omega, by omega, ?_⟩
      have h5 := spot_add h0 h1 b k
      have h3 := h.apart k (by omega) (by omega)
      have h6 := spot_range h0 h1 k
      rw [ahead_later h0 h1]; grind
  · intro j hj hne
    rcases Nat.lt_or_ge i j with h2 | h2
    · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_lt h2
      rw [Nat.add_assoc, ahead_later h0 h1]
      obtain ⟨m, hm⟩ := Nat.exists_eq_add_of_lt (show k + 1 < a by omega)
      rw [Nat.add_assoc] at hm
      have h3 := spot_add h0 h1 (k + 1) (m + 1)
      rw [← hm] at h3
      have h4 := h.below (m + 1) (by omega) (by omega)
      have h5 := h.above (k + 1) (by omega) (by omega)
      have h6 := h.apart (m + 1) (by omega) (by omega)
      grind
    · obtain ⟨k, hk⟩ := Nat.exists_eq_add_of_le h2
      have hp := h.apart k (by omega) (by omega)
      rw [hk, ahead_earlier h0 h1 j k hp]
      obtain ⟨m, hm⟩ := Nat.exists_eq_add_of_lt (show k < b by omega)
      rw [Nat.add_assoc] at hm
      have h3 := spot_add h0 h1 k (m + 1)
      rw [← hm] at h3
      have h4 := h.above (m + 1) (by omega) (by omega)
      have h5 := h.below k (by omega) (by omega)
      have h6 := spot_range h0 h1 (m + 1)
      grind

/-- Three-distance theorem, with the place of each distance: `N - a` points have distance `α`, `N - b` have `β`,
and `a + b - N` have `α + β`. -/
theorem three_distances (h : Nearest θ N a b) {i : Nat} (hi : i < N) :
    (i < N - a ∧ IsGap θ N i (spot θ a)) ∨ (b ≤ i ∧ IsGap θ N i (1 - spot θ b)) ∨
    (N - a ≤ i ∧ i < b ∧ IsGap θ N i (spot θ a + (1 - spot θ b))) := by
  rcases Nat.lt_or_ge (i + a) N with h1 | h1
  · exact Or.inl ⟨by omega, h.gap_first h1⟩
  · rcases Nat.lt_or_ge i b with h2 | h2
    · exact Or.inr (Or.inr ⟨by omega, h2, h.gap_joined h1 h2⟩)
    · exact Or.inr (Or.inl ⟨h2, h.gap_last hi h2⟩)

/-- If `N = a + b`, only two distances are left. -/
theorem two_distances (h : Nearest θ N a b) (hN : N = a + b) {i : Nat} (hi : i < N) :
    IsGap θ N i (spot θ a) ∨ IsGap θ N i (1 - spot θ b) := by
  rcases three_distances h hi with h1 | h1 | h1
  · exact Or.inl h1.2
  · exact Or.inr h1.2
  · omega

omit [DecidableLE K] in
/-- For distinct points the closest steps on both sides exist, so every such rotation is covered. -/
theorem nearest_exists (h0 : 0 ≤ θ) (h1 : θ < 1) (hN : 2 ≤ N) (h : ∀ k, 0 < k → k < N → 0 < spot θ k) :
    ∃ a b, Nearest θ N a b := by
  have key : ∀ f : Nat → K, ∀ n, 1 ≤ n → ∃ a, 0 < a ∧ a ≤ n ∧ ∀ k, 0 < k → k ≤ n → f a ≤ f k := by
    intro f n hn
    induction n with
    | zero => omega
    | succ n ih =>
      rcases Nat.eq_zero_or_pos n with h2 | h2
      · subst h2; exact ⟨1, by omega, by omega, fun k h3 h4 => by rw [show k = 1 by omega]; exact Std.le_refl _⟩
      · obtain ⟨a, h3, h4, h5⟩ := ih h2
        rcases Std.le_total (a := f a) (b := f (n + 1)) with h6 | h6
        · refine ⟨a, h3, by omega, fun k h7 h8 => ?_⟩
          rcases Nat.lt_or_ge n k with h9 | h9
          · rw [show k = n + 1 by omega]; exact h6
          · exact h5 k h7 h9
        · refine ⟨n + 1, by omega, by omega, fun k h7 h8 => ?_⟩
          rcases Nat.lt_or_ge n k with h9 | h9
          · rw [show k = n + 1 by omega]; exact Std.le_refl _
          · exact Std.le_trans h6 (h5 k h7 h9)
  obtain ⟨a, h2, h3, h4⟩ := key (spot θ) (N - 1) (by omega)
  obtain ⟨b, h5, h6, h7⟩ := key (fun k => -spot θ k) (N - 1) (by omega)
  exact ⟨a, b, ⟨h0, h1⟩, h, ⟨h2, by omega⟩, ⟨h5, by omega⟩, fun k h8 h9 => h4 k h8 (by omega),
    fun k h8 h9 => by have := h7 k h8 (by omega); grind⟩

omit [DecidableLE K] in
/-- Turning the other way gives the same distances in the opposite order. -/
theorem spot_mirror (h0 : 0 < θ) (h1 : θ < 1) (n : Nat) (h : 0 < spot θ n) : spot (1 - θ) n = 1 - spot θ n := by
  have key : ∀ n, spot (1 - θ) n = 1 - spot θ n ∨ (spot (1 - θ) n = 0 ∧ spot θ n = 0) := by
    intro n
    induction n with
    | zero => exact Or.inr ⟨rfl, rfl⟩
    | succ n ih =>
      have h2 := spot_range (Std.le_of_lt h0) h1 n
      have h3 := spot_range (θ := 1 - θ) (by grind) (by grind) n
      simp only [spot]; grind
  rcases key n with h2 | h2
  · exact h2
  · grind

omit [DecidableLE K] in
theorem Nearest.mirror (h : Nearest θ N a b) (h0 : 0 < θ) : Nearest (1 - θ) N b a := by
  obtain ⟨_, h1⟩ := h.step
  have e : ∀ k, 0 < k → k < N → spot (1 - θ) k = 1 - spot θ k := fun k hk hN => spot_mirror h0 h1 k (h.apart k hk hN)
  refine ⟨⟨by grind, by grind⟩, fun k hk hN => ?_, h.last, h.first, fun k hk hN => ?_, fun k hk hN => ?_⟩
  · rw [e k hk hN]; have := spot_range (Std.le_of_lt h0) h1 k; grind
  · rw [e k hk hN, e b h.last.1 h.last.2]; have := h.below k hk hN; grind
  · rw [e k hk hN, e a h.first.1 h.first.2]; have := h.above k hk hN; grind

end General

end PackingGyroFab
