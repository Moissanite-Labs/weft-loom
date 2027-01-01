import PackingGyroFab.Basic
/-
Ball bearings: speeds without slip, how many balls fit on a pitch circle, and the difference between a
polygon and its circle. All statements hold over any ordered field.
-/
namespace PackingGyroFab
open Lean.Grind

section Bearing
variable {K : Type} [Field K] [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K]

theorem self_mul_nonneg (a : K) : 0 ≤ a * a := by have := OrderedRing.sq_nonneg (a := a); grind
theorem self_mul_pos {a : K} (h : a ≠ 0) : 0 < a * a := by have := OrderedRing.sq_pos h; grind
theorem lt_of_sq_lt {a b : K} (hb : 0 ≤ b) (h : a * a < b * b) : a < b := by
  rcases Classical.em (a < b) with h1 | h1
  · exact h1
  · have := OrderedRing.mul_nonneg (a := a - b) (b := a + b) (by grind) (by grind); grind
theorem le_of_sq_le {a b : K} (hb : 0 ≤ b) (h : a * a ≤ b * b) : a ≤ b := by
  rcases Classical.em (a ≤ b) with h1 | h1
  · exact h1
  · have := OrderedRing.mul_pos (a := a - b) (b := a + b) (by grind) (by grind); grind

/-! ## Rolling without slip -/

/-- A ball of radius `(ro - ri)/2` between rings of radii `ri < ro`. Its centre moves with the cage at speed
`wc (ri + ro)/2`, it spins at `ws`, and both contact points move with the rings. -/
structure NoSlip (ri ro wi wo wc ws : K) : Prop where
  inner : wc * ((ri + ro) / 2) - ws * ((ro - ri) / 2) = wi * ri
  outer : wc * ((ri + ro) / 2) + ws * ((ro - ri) / 2) = wo * ro

/-- The two contact conditions fix the speeds of cage and ball. -/
theorem no_slip_iff {ri ro wi wo wc ws : K} (h1 : 0 < ri) (h2 : ri < ro) :
    NoSlip ri ro wi wo wc ws ↔
      wc = (wi * ri + wo * ro) / (ri + ro) ∧ ws = (wo * ro - wi * ri) / (ro - ri) := by
  have h3 : ri + ro ≠ 0 := by grind
  have h4 : ro - ri ≠ 0 := by grind
  constructor
  · rintro ⟨h5, h6⟩; constructor <;> grind
  · rintro ⟨h5, h6⟩; constructor <;> grind

/-- Seen from the cage, the rings turn in opposite directions with speeds in the ratio `ro : ri`. -/
theorem epicyclic {ri ro wi wo wc ws : K} (h : NoSlip ri ro wi wo wc ws) :
    ri * (wi - wc) = -(ro * (wo - wc)) := by
  obtain ⟨h1, h2⟩ := h; grind

/-- "The cage runs at half the speed of the shaft" fails: with the outer ring at rest it is always slower. -/
theorem cage_below_half {ri ro wi wc ws : K} (h1 : 0 < ri) (h2 : ri < ro) (hw : 0 < wi)
    (h : NoSlip ri ro wi 0 wc ws) : 0 < wc ∧ wc < wi / 2 := by
  obtain ⟨h3, h4⟩ := h
  have h5 : wc * (ri + ro) = wi * ri := by grind
  have h6 := OrderedRing.mul_pos hw h1
  have h7 := OrderedRing.mul_pos hw (b := ro - ri) (by grind)
  constructor
  · rcases Classical.em (0 < wc) with h | h
    · exact h
    · have := OrderedRing.mul_nonneg (a := -wc) (b := ri + ro) (by grind) (by grind); grind
  · rcases Classical.em (wc < wi / 2) with h | h
    · exact h
    · have := OrderedRing.mul_nonneg (a := wc - wi / 2) (b := ri + ro) (by grind) (by grind); grind

/-! ## Balls on the pitch circle -/

/-- Squared distance of two points of the plane. -/
def dist2 (p q : K × K) : K := (p.1 - q.1) * (p.1 - q.1) + (p.2 - q.2) * (p.2 - q.2)

/-- Balls of radius `r` with centres on the circle of radius `R` that do not overlap: every chord between two centres
is at least `2r` long. -/
structure Clear (R r : K) (P : List (K × K)) : Prop where
  distinct : P.Nodup
  circle : ∀ p ∈ P, p.1 * p.1 + p.2 * p.2 = R * R
  chord : ∀ p ∈ P, ∀ q ∈ P, p ≠ q → 4 * (r * r) ≤ dist2 p q

/-- Position of `q` seen from `p`: the cotangent of half the angle between them. It runs once through all values as `q`
runs once around the circle. -/
def cot (R : K) (p q : K × K) : K := (p.1 * q.2 - p.2 * q.1) / (R * R - (p.1 * q.1 + p.2 * q.2))

/-- Two positions `s`, `t` seen from `p` have distance `2R |s - t| / √((1 + s²)(1 + t²))`. -/
theorem cot_dist {R : K} {p q q' : K × K} (hR : 0 < R) (hp : p.1 * p.1 + p.2 * p.2 = R * R)
    (hq : q.1 * q.1 + q.2 * q.2 = R * R) (hq' : q'.1 * q'.1 + q'.2 * q'.2 = R * R)
    (h1 : 0 < dist2 p q) (h2 : 0 < dist2 p q') :
    dist2 p q * (1 + cot R p q * cot R p q) = 4 * (R * R) ∧
    dist2 q q' * ((1 + cot R p q * cot R p q) * (1 + cot R p q' * cot R p q')) =
      4 * (R * R) * ((cot R p q - cot R p q') * (cot R p q - cot R p q')) := by
  obtain ⟨a, b⟩ := p
  obtain ⟨x, y⟩ := q
  obtain ⟨z, w⟩ := q'
  simp only [dist2, cot] at *
  have hR2 := OrderedRing.mul_pos hR hR
  -- `c` and `k` are the inner and the cross product with `p`
  have e1 : (a - x) * (a - x) + (b - y) * (b - y) = 2 * (R * R - (a * x + b * y)) := by grind
  have e2 : (a - z) * (a - z) + (b - w) * (b - w) = 2 * (R * R - (a * z + b * w)) := by grind
  have e3 : (x - z) * (x - z) + (y - w) * (y - w) = 2 * (R * R - (x * z + y * w)) := by grind
  have f1 : (a * x + b * y) * (a * x + b * y) + (a * y - b * x) * (a * y - b * x) = R * R * (R * R) := by
    have : R * R * (R * R) = (a * a + b * b) * (x * x + y * y) := by rw [hp, hq]
    rw [this]; grind
  have f2 : (a * z + b * w) * (a * z + b * w) + (a * w - b * z) * (a * w - b * z) = R * R * (R * R) := by
    have : R * R * (R * R) = (a * a + b * b) * (z * z + w * w) := by rw [hp, hq']
    rw [this]; grind
  have f3 : (a * x + b * y) * (a * z + b * w) + (a * y - b * x) * (a * w - b * z) = R * R * (x * z + y * w) := by
    rw [← hp]; grind
  rw [e1] at h1 ⊢
  rw [e2] at h2
  rw [e3]
  generalize a * x + b * y = c at *
  generalize a * y - b * x = k at *
  generalize a * z + b * w = c' at *
  generalize a * w - b * z = k' at *
  generalize x * z + y * w = g at *
  generalize R * R = S at *
  have n1 : S - c ≠ 0 := by grind
  have n2 : S - c' ≠ 0 := by grind
  have g1 : 1 + k / (S - c) * (k / (S - c)) = 2 * S / (S - c) := by grind
  have g2 : 1 + k' / (S - c') * (k' / (S - c')) = 2 * S / (S - c') := by grind
  constructor
  · rw [g1]; grind
  · rw [g1, g2]
    have : (k / (S - c) - k' / (S - c')) * (k / (S - c) - k' / (S - c')) =
        (2 * S / (S - c) - 1) + (2 * S / (S - c') - 1) - 2 * (k / (S - c)) * (k' / (S - c')) := by grind
    rw [this]
    have a1 : (2 * S / (S - c) - 1) + (2 * S / (S - c') - 1) - 2 * (k / (S - c)) * (k' / (S - c')) =
        (2 * S * (S - c') + 2 * S * (S - c) - 2 * ((S - c) * (S - c')) - 2 * (k * k')) * (1 / (S - c) * (1 / (S - c'))) := by
      grind
    have a2 : 2 * S * (S - c') + 2 * S * (S - c) - 2 * ((S - c) * (S - c')) - 2 * (k * k') = 2 * S * (S - g) := by grind
    have a3 : 2 * S / (S - c) * (2 * S / (S - c')) = 4 * S * S * (1 / (S - c) * (1 / (S - c'))) := by grind
    rw [a1, a2, a3]; grind

/-- Marks on the scale of cotangents, starting at the first free place after the ball at `p` and moving on by one ball
each time. The number `t` is a lower bound for `r / √(R² - r²)`. -/
def mark (t : K) : Nat → K
  | 0 => -(1 / t)
  | k + 1 => (mark t k + t) / (1 - mark t k * t)

/-- At most one element per cell bounds the length of a list. -/
theorem length_le_of_cells {α : Type} (M : Nat) : ∀ (l : List α) (cell : α → Nat → Prop), l.Nodup →
    (∀ a ∈ l, ∃ k, k < M ∧ cell a k) → (∀ a ∈ l, ∀ b ∈ l, ∀ k, k < M → cell a k → cell b k → a = b) → l.length ≤ M := by
  induction M with
  | zero =>
    intro l cell _ h1 _
    cases l with
    | nil => exact Nat.le_refl _
    | cons a l => obtain ⟨k, hk, _⟩ := h1 a List.mem_cons_self; omega
  | succ M ih =>
    intro l cell hn h1 h2
    classical
    rcases Classical.em (∃ a ∈ l, cell a M) with ⟨a, ha, hc⟩ | h
    · have h3 := List.length_erase_of_mem ha
      have := ih (l.erase a) cell (hn.erase a) (fun b hb => by
          obtain ⟨h4, h5⟩ := (hn.mem_erase_iff).mp hb
          obtain ⟨k, hk, hck⟩ := h1 b h5
          rcases Nat.lt_or_ge k M with h6 | h6
          · exact ⟨k, h6, hck⟩
          · have : k = M := by omega
            subst this; exact absurd (h2 b h5 a ha k hk hck hc) h4)
        (fun b hb c hc' k hk => h2 b (List.mem_of_mem_erase hb) c (List.mem_of_mem_erase hc') k (by omega))
      have := List.length_pos_of_mem ha
      omega
    · have := ih l cell hn (fun b hb => by
          obtain ⟨k, hk, hck⟩ := h1 b hb
          rcases Nat.lt_or_ge k M with h6 | h6
          · exact ⟨k, h6, hck⟩
          · have : k = M := by omega
            subst this; exact absurd ⟨b, hb, hck⟩ h)
        (fun b hb c hc' k hk => h2 b hb c hc' k (by omega))
      omega

/-- If `M` marks do not yet pass the last free place and the next one does, then at most `M + 1` balls fit, in any
arrangement. -/
theorem ball_bound {R r t : K} (hr : 0 < r) (hR : r < R) (ht : 0 < t) (htau : t * t * (R * R - r * r) ≤ r * r)
    {M : Nat} (h1 : ∀ k, k < M → mark t k * t < 1) (h2 : 1 < mark t M * t) (P : List (K × K)) (h : Clear R r P) :
    P.length ≤ M + 1 := by
  cases P with
  | nil => exact Nat.zero_le _
  | cons p P =>
    have hR0 : 0 < R := by grind
    have hrr := OrderedRing.mul_pos hr hr
    have hRR := OrderedRing.mul_pos hR0 hR0
    have hgap : 0 < R * R - r * r := by
      have := OrderedRing.mul_pos (a := R - r) (b := R + r) (by grind) (by grind); grind
    obtain ⟨hp, hn⟩ := List.nodup_cons.mp h.distinct
    have hpc := h.circle p List.mem_cons_self
    have far : ∀ q ∈ P, 4 * (r * r) ≤ dist2 p q := fun q hq =>
      h.chord p List.mem_cons_self q (List.mem_cons_of_mem _ hq) (fun e => hp (e ▸ hq))
    -- positions lie between `-1/t` and `1/t`
    have range : ∀ q ∈ P, -1 ≤ cot R p q * t ∧ cot R p q * t ≤ 1 := by
      intro q hq
      have hqc := h.circle q (List.mem_cons_of_mem _ hq)
      have hf := far q hq
      obtain ⟨e, _⟩ := cot_dist hR0 hpc hqc hqc (by grind) (by grind)
      generalize cot R p q = s at *
      have hss := self_mul_nonneg s
      have a1 : r * r * (1 + s * s) ≤ R * R := by
        have := OrderedRing.mul_nonneg (a := dist2 p q - 4 * (r * r)) (b := 1 + s * s) (by grind) (by grind); grind
      have a2 : (s * t) * (s * t) ≤ 1 * 1 := by
        rcases Classical.em ((s * t) * (s * t) ≤ 1 * 1) with h | h
        · exact h
        · have b1 := OrderedRing.mul_pos (a := (s * t) * (s * t) - 1) (b := r * r) (by grind) hrr
          have b2 := OrderedRing.mul_nonneg (a := t * t) (b := R * R - r * r * (1 + s * s)) (self_mul_nonneg t) (by grind)
          grind
      have a3 := le_of_sq_le (OrderedRing.zero_le_one) a2
      have a4 := le_of_sq_le (a := -(s * t)) OrderedRing.zero_le_one (by grind)
      grind
    -- two positions `s < s'` are at least one mark apart
    have apart : ∀ q ∈ P, ∀ q' ∈ P, q ≠ q' → cot R p q ≤ cot R p q' →
        t * (1 + cot R p q * cot R p q') ≤ cot R p q' - cot R p q := by
      intro q hq q' hq' hne hle
      have hqc := h.circle q (List.mem_cons_of_mem _ hq)
      have hqc' := h.circle q' (List.mem_cons_of_mem _ hq')
      obtain ⟨_, e⟩ := cot_dist hR0 hpc hqc hqc' (by have := far q hq; grind) (by have := far q' hq'; grind)
      have hc := h.chord q (List.mem_cons_of_mem _ hq) q' (List.mem_cons_of_mem _ hq') hne
      generalize cot R p q = s at *
      generalize cot R p q' = s' at *
      have hs := self_mul_nonneg s
      have hs' := self_mul_nonneg s'
      have a0 := OrderedRing.mul_nonneg (a := 1 + s * s) (b := 1 + s' * s') (by grind) (by grind)
      have a1 : r * r * ((1 + s * s) * (1 + s' * s')) ≤ R * R * ((s - s') * (s - s')) := by
        have := OrderedRing.mul_nonneg (a := dist2 q q' - 4 * (r * r)) (by grind) a0; grind
      have a2 : r * r * ((1 + s * s') * (1 + s * s')) ≤ (R * R - r * r) * ((s' - s) * (s' - s)) := by grind
      refine le_of_sq_le (by grind) ?_
      rcases Classical.em (t * (1 + s * s') * (t * (1 + s * s')) ≤ (s' - s) * (s' - s)) with h | h
      · exact h
      · have b1 := OrderedRing.mul_pos (a := t * (1 + s * s') * (t * (1 + s * s')) - (s' - s) * (s' - s)) (by grind) hgap
        have b2 := OrderedRing.mul_nonneg (a := r * r - t * t * (R * R - r * r)) (by grind) (self_mul_nonneg (1 + s * s'))
        have b3 := OrderedRing.mul_nonneg (self_mul_nonneg (1 + s * s')) (Std.le_of_lt hrr)
        grind
    have ht1 : 1 / t * t = 1 := by grind
    have first : mark t 0 * t = -1 := by simp only [mark]; grind
    have key := length_le_of_cells M P (fun q k => mark t k ≤ cot R p q ∧ cot R p q < mark t (k + 1)) hn
      (fun q hq => by
        have hrg := range q hq
        -- the last mark not above the position
        have : ∀ k, k ≤ M → (∃ j, j < k ∧ mark t j ≤ cot R p q ∧ cot R p q < mark t (j + 1)) ∨ mark t k ≤ cot R p q := by
          intro k
          induction k with
          | zero =>
            intro _; right
            rcases Classical.em (mark t 0 ≤ cot R p q) with h | h
            · exact h
            · have := OrderedRing.mul_pos (a := mark t 0 - cot R p q) (b := t) (by grind) ht; grind
          | succ k ih =>
            intro hk
            rcases ih (by omega) with ⟨j, hj, hj'⟩ | h3
            · exact Or.inl ⟨j, by omega, hj'⟩
            · rcases Classical.em (mark t (k + 1) ≤ cot R p q) with h | h
              · exact Or.inr h
              · exact Or.inl ⟨k, by omega, h3, by grind⟩
        rcases this M (Nat.le_refl _) with h3 | h3
        · exact h3
        · have := OrderedRing.mul_nonneg (a := cot R p q - mark t M) (b := t) (by grind) (Std.le_of_lt ht); grind)
      (by
        have two : ∀ q ∈ P, ∀ q' ∈ P, ∀ k, k < M → mark t k ≤ cot R p q → cot R p q' < mark t (k + 1) →
            cot R p q ≤ cot R p q' → q = q' := by
          intro q hq q' hq' k hk h3 h4 h5
          rcases Classical.em (q = q') with e | e
          · exact e
          · exfalso
            have h6 := apart q hq q' hq' e h5
            have h7 := h1 k hk
            obtain ⟨h8', h8⟩ := range q' hq'
            simp only [mark] at h4
            generalize cot R p q = s at *
            generalize cot R p q' = s' at *
            generalize mark t k = m at *
            have p1 : 0 < 1 - m * t := by grind
            -- `s' < (m + t)/(1 - m t)` and `(s + t) ≤ s' (1 - s t)` contradict `m ≤ s`
            have h9 : s' * (1 - m * t) < m + t := by
              have e1 : (m + t) / (1 - m * t) * (1 - m * t) = m + t := by grind
              have e2 := OrderedRing.mul_pos (a := (m + t) / (1 - m * t) - s') (b := 1 - m * t) (by grind) p1
              rw [← e1]; grind
            have h10 := OrderedRing.mul_nonneg (a := s - m) (b := 1 + s' * t) (by grind) (by grind)
            grind
        intro q hq q' hq' k hk ⟨h3, h4⟩ ⟨h5, h6⟩
        rcases Std.le_total (a := cot R p q) (b := cot R p q') with h | h
        · exact two q hq q' hq' k hk h3 h6 h
        · exact (two q' hq' q hq k hk h5 h4 h).symm)
    simp only [List.length_cons]; omega

/-! ## Polygon and circle -/

/-- A point of the chord from `p` to `q` misses the circle by exactly `x (1 - x) |p - q|²` in squared distance. -/
theorem chord_point {R : K} {p q : K × K} (hp : p.1 * p.1 + p.2 * p.2 = R * R) (hq : q.1 * q.1 + q.2 * q.2 = R * R) (x : K) :
    R * R - (((1 - x) * p.1 + x * q.1) * ((1 - x) * p.1 + x * q.1) + ((1 - x) * p.2 + x * q.2) * ((1 - x) * p.2 + x * q.2)) =
      x * (1 - x) * dist2 p q := by
  unfold dist2; grind

/-- So every inner point of an edge lies strictly inside, whatever the number of corners. -/
theorem edge_inside {R : K} {p q : K × K} (hp : p.1 * p.1 + p.2 * p.2 = R * R) (hq : q.1 * q.1 + q.2 * q.2 = R * R)
    (hne : 0 < dist2 p q) {x : K} (h0 : 0 < x) (h1 : x < 1) :
    ((1 - x) * p.1 + x * q.1) * ((1 - x) * p.1 + x * q.1) + ((1 - x) * p.2 + x * q.2) * ((1 - x) * p.2 + x * q.2) < R * R := by
  have := chord_point hp hq x
  have := OrderedRing.mul_pos (OrderedRing.mul_pos h0 (b := 1 - x) (by grind)) hne
  grind

/-- Twice the signed area of a triangle. -/
def area2 (p q s : K × K) : K := (q.1 - p.1) * (s.2 - p.2) - (q.2 - p.2) * (s.1 - p.1)

/-- Curvature through three points is `2 |area2| / (product of the sides)`. On the circle it is `1/R` for any three points. -/
theorem circle_curvature {R : K} {p q s : K × K} (hp : p.1 * p.1 + p.2 * p.2 = R * R) (hq : q.1 * q.1 + q.2 * q.2 = R * R)
    (hs : s.1 * s.1 + s.2 * s.2 = R * R) :
    4 * (R * R) * (area2 p q s * area2 p q s) = dist2 p q * dist2 q s * dist2 s p := by
  obtain ⟨a, b⟩ := p
  obtain ⟨x, y⟩ := q
  obtain ⟨z, w⟩ := s
  simp only [dist2, area2] at *
  have e1 : (a - x) * (a - x) + (b - y) * (b - y) = 2 * (R * R - (a * x + b * y)) := by grind
  have e2 : (x - z) * (x - z) + (y - w) * (y - w) = 2 * (R * R - (x * z + y * w)) := by grind
  have e3 : (z - a) * (z - a) + (w - b) * (w - b) = 2 * (R * R - (z * a + w * b)) := by grind
  have e4 : (x - a) * (w - b) - (y - b) * (z - a) = (a * y - b * x) + (x * w - y * z) + (z * b - w * a) := by grind
  -- inner products `A, B, C` and cross products `X, Y, Z` of the three points
  have x1 : (a * y - b * x) * (a * y - b * x) = R * R * (R * R) - (a * x + b * y) * (a * x + b * y) := by
    have : R * R * (R * R) = (a * a + b * b) * (x * x + y * y) := by rw [hp, hq]
    rw [this]; grind
  have x2 : (x * w - y * z) * (x * w - y * z) = R * R * (R * R) - (x * z + y * w) * (x * z + y * w) := by
    have : R * R * (R * R) = (x * x + y * y) * (z * z + w * w) := by rw [hq, hs]
    rw [this]; grind
  have x3 : (z * b - w * a) * (z * b - w * a) = R * R * (R * R) - (z * a + w * b) * (z * a + w * b) := by
    have : R * R * (R * R) = (z * z + w * w) * (a * a + b * b) := by rw [hs, hp]
    rw [this]; grind
  have y1 : (a * y - b * x) * (x * w - y * z) = (a * x + b * y) * (x * z + y * w) - (z * a + w * b) * (R * R) := by
    rw [← hq]; grind
  have y2 : (x * w - y * z) * (z * b - w * a) = (x * z + y * w) * (z * a + w * b) - (a * x + b * y) * (R * R) := by
    rw [← hs]; grind
  have y3 : (z * b - w * a) * (a * y - b * x) = (z * a + w * b) * (a * x + b * y) - (x * z + y * w) * (R * R) := by
    rw [← hp]; grind
  -- three vectors of a plane are dependent, so their Gram determinant is zero
  have gram : R * R * (R * R) * (R * R) + 2 * ((a * x + b * y) * (x * z + y * w) * (z * a + w * b)) -
      R * R * ((x * z + y * w) * (x * z + y * w)) - R * R * ((z * a + w * b) * (z * a + w * b)) -
      R * R * ((a * x + b * y) * (a * x + b * y)) = 0 := by
    have : (a * a + b * b) * (x * x + y * y) * (z * z + w * w) + 2 * ((a * x + b * y) * (x * z + y * w) * (z * a + w * b)) -
      (a * a + b * b) * ((x * z + y * w) * (x * z + y * w)) - (x * x + y * y) * ((z * a + w * b) * (z * a + w * b)) -
      (z * z + w * w) * ((a * x + b * y) * (a * x + b * y)) = 0 := by grind
    rwa [hp, hq, hs] at this
  have sq : ∀ X Y Z : K, (X + Y + Z) * (X + Y + Z) = X * X + Y * Y + Z * Z + 2 * (X * Y) + 2 * (Y * Z) + 2 * (Z * X) := by
    intro X Y Z; grind
  rw [e1, e2, e3, e4, sq, x1, x2, x3, y1, y2, y3]
  generalize a * x + b * y = A at *
  generalize x * z + y * w = B at *
  generalize z * a + w * b = C at *
  generalize R * R = S at *
  grind

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- On an edge the curvature is zero. -/
theorem edge_curvature (p q : K × K) (x y z : K) :
    area2 ((1 - x) * p.1 + x * q.1, (1 - x) * p.2 + x * q.2) ((1 - y) * p.1 + y * q.1, (1 - y) * p.2 + y * q.2)
      ((1 - z) * p.1 + z * q.1, (1 - z) * p.2 + z * q.2) = 0 := by
  unfold area2; grind

/-- Height `s` of the arc over a chord of length `c`: `s (2R - s) = c²/4`. Halving the arc replaces `s` by `s'` with
`s' (2R - s') = R s / 2`, and `s'` lies between a quarter and a half of `s`. -/
theorem sagitta_halving {R s s' : K} (hR0 : 0 < R) (hs : 0 < s) (hs' : 0 ≤ s') (hR : s' ≤ R)
    (h : s' * (2 * R - s') = R * s / 2) : s / 4 < s' ∧ s' ≤ s / 2 := by
  have h1 := OrderedRing.mul_pos hR0 hs
  have h2 : s' ≠ 0 := by intro e; rw [e] at h; grind
  have h3 := self_mul_pos h2
  constructor
  · rcases Classical.em (s / 4 < s') with h4 | h4
    · exact h4
    · have := OrderedRing.mul_nonneg (a := s / 4 - s') (b := R) (by grind) (Std.le_of_lt hR0); grind
  · rcases Classical.em (s' ≤ s / 2) with h4 | h4
    · exact h4
    · have := OrderedRing.mul_pos (a := s' - s / 2) (b := R) (by grind) hR0
      have := OrderedRing.mul_nonneg (a := s') (b := R - s') hs' (by grind); grind

/-- No number of halvings makes the height vanish. -/
theorem never_round {R : K} (hR : 0 < R) (s : Nat → K) (h0 : 0 < s 0) (h1 : ∀ k, 0 ≤ s k ∧ s k ≤ R)
    (h : ∀ k, s (k + 1) * (2 * R - s (k + 1)) = R * s k / 2) (k : Nat) : 0 < s k ∧ s 0 ≤ 4 ^ k * s k := by
  induction k with
  | zero => exact ⟨h0, by rw [Semiring.pow_zero]; grind⟩
  | succ k ih =>
    obtain ⟨h2, h3⟩ := ih
    have h4 := (sagitta_halving hR h2 (h1 (k + 1)).1 (h1 (k + 1)).2 (h k)).1
    have h5 : (0 : K) < 4 ^ k := by
      clear h2 h3 h4
      induction k with
      | zero => rw [Semiring.pow_zero]; exact OrderedRing.zero_lt_one
      | succ k ih => rw [Semiring.pow_succ]; exact OrderedRing.mul_pos ih (by have := OrderedRing.zero_lt_one (R := K); grind)
    have h6 := OrderedRing.mul_pos h5 (b := 4 * s (k + 1) - s k) (by grind)
    exact ⟨by grind, by rw [Semiring.pow_succ]; grind⟩

end Bearing

end PackingGyroFab
