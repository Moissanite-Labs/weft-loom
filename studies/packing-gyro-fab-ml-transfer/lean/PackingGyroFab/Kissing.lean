import PackingGyroFab.Lattice
/-
At most six balls of equal size touch one ball of that size in the plane, for any arrangement, by a
polynomial that is a positive combination of `cos (kθ)`.
-/
namespace PackingGyroFab
open Lean.Grind

section Plane
variable {K : Type} [CommRing K] [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K]

/-- Sum over a list. -/
def tally {α : Type} (f : α → K) : List α → K
  | [] => 0
  | a :: l => f a + tally f l

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
theorem tally_add {α : Type} (f g : α → K) (l : List α) : tally (fun a => f a + g a) l = tally f l + tally g l := by
  induction l with
  | nil => simp only [tally]; grind
  | cons a l ih => simp only [tally, ih]; grind

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
theorem tally_mul {α : Type} (c : K) (f : α → K) (l : List α) : tally (fun a => c * f a) l = c * tally f l := by
  induction l with
  | nil => simp only [tally]; grind
  | cons a l ih => simp only [tally, ih]; grind

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
theorem tally_congr {α : Type} {f g : α → K} (l : List α) (h : ∀ a ∈ l, f a = g a) : tally f l = tally g l := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    simp only [tally]; rw [h a List.mem_cons_self, ih fun b hb => h b (List.mem_cons_of_mem _ hb)]

theorem tally_le {α : Type} {f g : α → K} (l : List α) (h : ∀ a ∈ l, f a ≤ g a) : tally f l ≤ tally g l := by
  induction l with
  | nil => exact Std.le_refl _
  | cons a l ih =>
    have := h a List.mem_cons_self
    have := ih fun b hb => h b (List.mem_cons_of_mem _ hb)
    simp only [tally]; grind

/-- If all terms except the one of `u` are at most zero, the sum is at most the term of `u`. -/
theorem tally_le_one {α : Type} {f : α → K} {u : α} (l : List α) (hn : l.Nodup) (hu : 0 ≤ f u)
    (h : ∀ a ∈ l, a ≠ u → f a ≤ 0) : tally f l ≤ f u := by
  have rest : ∀ l : List α, (∀ a ∈ l, f a ≤ 0) → tally f l ≤ 0 := by
    intro l h
    induction l with
    | nil => exact Std.le_refl _
    | cons a l ih =>
      have := h a List.mem_cons_self
      have := ih fun b hb => h b (List.mem_cons_of_mem _ hb)
      simp only [tally]; grind
  induction l with
  | nil => exact hu
  | cons a l ih =>
    obtain ⟨h1, h2⟩ := List.nodup_cons.mp hn
    simp only [tally]
    rcases Classical.em (a = u) with e | e
    · subst e
      have := rest l fun b hb => h b (List.mem_cons_of_mem _ hb) fun e => h1 (e ▸ hb)
      grind
    · have := h a List.mem_cons_self e
      have := ih h2 fun b hb => h b (List.mem_cons_of_mem _ hb)
      grind

/-- Inner product of the plane with the form `x² + d y²`. For `d = 1` this is the ordinary one. -/
def dot (d : K) (u v : K × K) : K := u.1 * v.1 + d * (u.2 * v.2)

/-- Real and imaginary part of `(x + y √-d)^k`. -/
def wave (d : K) (u : K × K) : Nat → K × K
  | 0 => (1, 0)
  | k + 1 => (u.1 * (wave d u k).1 - d * (u.2 * (wave d u k).2), u.1 * (wave d u k).2 + u.2 * (wave d u k).1)

omit [LE K] [LT K] [Std.LawfulOrderLT K] [Std.IsLinearOrder K] [OrderedRing K] in
/-- `m^k cos (kθ)` as an inner product, for `k = 2, 3, 4`. -/
theorem wave_dot {d m : K} {u v : K × K} (hu : dot d u u = m) (hv : dot d v v = m) :
    dot d (wave d u 1) (wave d v 1) = dot d u v ∧
    dot d (wave d u 2) (wave d v 2) = 2 * dot d u v * dot d u v - m * m ∧
    dot d (wave d u 3) (wave d v 3) = 4 * dot d u v * dot d u v * dot d u v - 3 * (m * m) * dot d u v ∧
    dot d (wave d u 4) (wave d v 4) =
      8 * dot d u v * dot d u v * dot d u v * dot d u v - 8 * (m * m) * (dot d u v * dot d u v) + m * m * (m * m) := by
  obtain ⟨x, y⟩ := u
  obtain ⟨p, q⟩ := v
  have step : ∀ k, dot d (wave d (x, y) (k + 2)) (wave d (p, q) (k + 2)) =
      2 * dot d (x, y) (p, q) * dot d (wave d (x, y) (k + 1)) (wave d (p, q) (k + 1)) -
      m * m * dot d (wave d (x, y) k) (wave d (p, q) k) := by
    intro k
    simp only [dot, wave] at *
    generalize (wave d (x, y) k).1 = a at *
    generalize (wave d (x, y) k).2 = b at *
    generalize (wave d (p, q) k).1 = e at *
    generalize (wave d (p, q) k).2 = f at *
    have : m * m = (x * x + d * (y * y)) * (p * p + d * (q * q)) := by rw [hu, hv]
    rw [this]; grind
  have h0 : dot d (wave d (x, y) 0) (wave d (p, q) 0) = 1 := by simp only [dot, wave]; grind
  have h1 : dot d (wave d (x, y) 1) (wave d (p, q) 1) = dot d (x, y) (p, q) := by simp only [dot, wave]; grind
  have h2 := step 0
  have h3 := step 1
  have h4 := step 2
  simp only [Nat.zero_add] at *
  rw [show (1 + 2 : Nat) = 3 from rfl, show (1 + 1 : Nat) = 2 from rfl] at h3
  rw [show (2 + 2 : Nat) = 4 from rfl, show (2 + 1 : Nat) = 3 from rfl] at h4
  rw [h0, h1] at h2
  rw [h2, h1] at h3
  rw [h3, h2] at h4
  exact ⟨h1, by rw [h2]; grind, by rw [h3]; grind, by rw [h4]; grind⟩

/-- `8 (t + m)(t + m/2)² (t - m/2)`: at most zero from `-m` to `m/2`. -/
def probe (m t : K) : K := (t + m) * ((2 * t + m) * (2 * t + m)) * (2 * t - m)

theorem mul_self_nonneg (a : K) : 0 ≤ a * a := by
  have := OrderedRing.sq_nonneg (a := a); grind

theorem dot_bound {d m : K} (hd : 0 ≤ d) (hm : 0 < m) {u v : K × K} (hu : dot d u u = m) (hv : dot d v v = m) :
    -m ≤ dot d u v := by
  rcases Classical.em (-m ≤ dot d u v) with h | h
  · exact h
  · have h1 : m * m - dot d u v * dot d u v = d * ((u.1 * v.2 - u.2 * v.1) * (u.1 * v.2 - u.2 * v.1)) := by
      have : m * m = dot d u u * dot d v v := by rw [hu, hv]
      rw [this]; simp only [dot]; grind
    have h2 := OrderedRing.mul_nonneg hd (mul_self_nonneg (u.1 * v.2 - u.2 * v.1))
    have h3 := OrderedRing.mul_pos (a := -m - dot d u v) (b := m - dot d u v) (by grind) (by grind)
    grind

/-- Sum of all pairwise terms: at least the constant part `3 m⁴` for each pair. -/
theorem probe_sum {d m : K} (hd : 0 ≤ d) (hm : 0 < m) (L : List (K × K)) (h : ∀ u ∈ L, dot d u u = m) :
    3 * (m * m * (m * m)) * (tally (fun _ => 1) L * tally (fun _ => 1) L) ≤
      tally (fun u => tally (fun v => probe m (dot d u v)) L) L := by
  have one : ∀ u ∈ L, ∀ v ∈ L, probe m (dot d u v) = 3 * (m * m * (m * m)) * (1 * 1) +
      (6 * (m * m * m) * dot d (wave d u 1) (wave d v 1) + (5 * (m * m) * dot d (wave d u 2) (wave d v 2) +
      (3 * m * dot d (wave d u 3) (wave d v 3) + 1 * dot d (wave d u 4) (wave d v 4)))) := by
    intro u hu v hv
    obtain ⟨h1, h2, h3, h4⟩ := wave_dot (h u hu) (h v hv)
    rw [h1, h2, h3, h4]; unfold probe; grind
  have square : ∀ (c : K) (f : K × K → K × K), 0 ≤ c → 0 ≤ tally (fun u => tally (fun v => c * dot d (f u) (f v)) L) L := by
    intro c f hc
    have e : tally (fun u => tally (fun v => c * dot d (f u) (f v)) L) L =
        c * (tally (fun u => (f u).1) L * tally (fun u => (f u).1) L +
          d * (tally (fun u => (f u).2) L * tally (fun u => (f u).2) L)) := by
      have e1 : ∀ u ∈ L, tally (fun v => c * dot d (f u) (f v)) L =
          (c * tally (fun u => (f u).1) L) * (f u).1 + (c * d * tally (fun u => (f u).2) L) * (f u).2 := by
        intro u _
        have : tally (fun v => c * dot d (f u) (f v)) L =
            tally (fun v => (c * (f u).1) * (f v).1 + (c * d * (f u).2) * (f v).2) L :=
          tally_congr L fun v _ => by simp only [dot]; grind
        rw [this, tally_add, tally_mul, tally_mul]; grind
      rw [tally_congr L e1, tally_add, tally_mul, tally_mul]; grind
    rw [e]
    have h1 := mul_self_nonneg (tally (fun u => (f u).1) L)
    have h2 := OrderedRing.mul_nonneg hd (mul_self_nonneg (tally (fun u => (f u).2) L))
    exact OrderedRing.mul_nonneg hc (by grind)
  have e : tally (fun u => tally (fun v => probe m (dot d u v)) L) L =
      3 * (m * m * (m * m)) * (tally (fun _ => 1) L * tally (fun _ => 1) L) +
      (tally (fun u => tally (fun v => 6 * (m * m * m) * dot d (wave d u 1) (wave d v 1)) L) L +
      (tally (fun u => tally (fun v => 5 * (m * m) * dot d (wave d u 2) (wave d v 2)) L) L +
      (tally (fun u => tally (fun v => 3 * m * dot d (wave d u 3) (wave d v 3)) L) L +
      tally (fun u => tally (fun v => 1 * dot d (wave d u 4) (wave d v 4)) L) L))) := by
    rw [tally_congr L fun u hu => tally_congr L (one u hu)]
    simp only [tally_add]
    congr 1
    rw [tally_congr L fun u _ => tally_mul (3 * (m * m * (m * m))) (fun _ => 1 * 1) L, tally_mul]
    have : ∀ l : List (K × K), tally (fun _ => tally (fun _ => (1 : K) * 1) L) l = tally (fun _ => 1) l * tally (fun _ => 1) L := by
      intro l
      induction l with
      | nil => simp only [tally]; grind
      | cons a l ih => simp only [tally, ih]; rw [show (1 : K) * 1 = 1 by grind]; grind
    rw [this]
  have hmm := OrderedRing.mul_pos hm hm
  have hmmm := OrderedRing.mul_pos hmm hm
  have s1 := square (6 * (m * m * m)) (fun u => wave d u 1) (by grind)
  have s2 := square (5 * (m * m)) (fun u => wave d u 2) (by grind)
  have s3 := square (3 * m) (fun u => wave d u 3) (by grind)
  have s4 := square 1 (fun u => wave d u 4) OrderedRing.zero_le_one
  rw [e]; grind

/-- Six is the largest number of vectors of equal length with pairwise angles of at least 60 degrees in a plane. The
plane may carry any form `x² + d y²` with `d ≥ 0`, over any ordered field or ring. -/
theorem planar_kissing {d m : K} (hd : 0 ≤ d) (hm : 0 < m) (L : List (K × K)) (hn : L.Nodup)
    (h : ∀ u ∈ L, dot d u u = m) (hp : ∀ u ∈ L, ∀ v ∈ L, u ≠ v → 2 * dot d u v ≤ m) : L.length ≤ 6 := by
  rcases Nat.lt_or_ge 6 L.length with h7 | h7
  · -- seven of the vectors already give a contradiction
    have hsub : (L.take 7).Sublist L := List.take_sublist 7 L
    have hlen : (L.take 7).length = 7 := by rw [List.length_take]; omega
    have hn' := hsub.nodup hn
    have h' : ∀ u ∈ L.take 7, dot d u u = m := fun u hu => h u (hsub.subset hu)
    have hp' : ∀ u ∈ L.take 7, ∀ v ∈ L.take 7, u ≠ v → 2 * dot d u v ≤ m :=
      fun u hu v hv => hp u (hsub.subset hu) v (hsub.subset hv)
    generalize L.take 7 = l at *
    have low := probe_sum hd hm l h'
    have diag : ∀ u ∈ l, probe m (dot d u u) = 18 * (m * m * (m * m)) := by
      intro u hu; rw [h' u hu]; unfold probe; grind
    have mpos := OrderedRing.mul_pos (OrderedRing.mul_pos hm hm) (OrderedRing.mul_pos hm hm)
    have high : tally (fun u => tally (fun v => probe m (dot d u v)) l) l ≤ tally (fun _ => 18 * (m * m * (m * m))) l := by
      refine tally_le l fun u hu => ?_
      rw [← diag u hu]
      refine tally_le_one (f := fun v => probe m (dot d u v)) l hn' (by rw [diag u hu]; grind) fun v hv hne => ?_
      have b1 := dot_bound hd hm (h' u hu) (h' v hv)
      have b2 := hp' u hu v hv (Ne.symm hne)
      unfold probe
      have b3 := OrderedRing.mul_nonneg (OrderedRing.mul_nonneg (a := dot d u v + m) (by grind)
        (mul_self_nonneg (2 * dot d u v + m))) (b := m - 2 * dot d u v) (by grind)
      grind
    have count : ∀ c : K, ∀ l : List (K × K), l.length = 7 → tally (fun _ => c) l = 7 * c := by
      intro c l hl
      match l, hl with
      | [_, _, _, _, _, _, _], _ => simp only [tally]; grind
    rw [count _ l hlen] at low high
    grind
  · exact h7

end Plane

/-- Six is reached: the hexagon in the form `x² + 3y²`. -/
def hexagon : List (Rat × Rat) := [(2, 0), (1, 1), (-1, 1), (-2, 0), (-1, -1), (1, -1)]

theorem hexagon_attains : hexagon.length = 6 ∧ hexagon.Nodup ∧ (∀ u ∈ hexagon, dot 3 u u = 4) ∧
    ∀ u ∈ hexagon, ∀ v ∈ hexagon, u ≠ v → 2 * dot 3 u v ≤ 4 := by decide +kernel

/-- The regular hexagon in the ordinary plane over `ℚ(√3)`. -/
def regularHexagon : List (Quad 3 × Quad 3) :=
  [(1, 0), (⟨1/2, 0⟩, ⟨0, 1/2⟩), (⟨-1/2, 0⟩, ⟨0, 1/2⟩), (-1, 0), (⟨-1/2, 0⟩, ⟨0, -1/2⟩), (⟨1/2, 0⟩, ⟨0, -1/2⟩)]

theorem regular_hexagon_attains : regularHexagon.length = 6 ∧ regularHexagon.Nodup ∧
    (∀ u ∈ regularHexagon, dot 1 u u = 1) ∧
    ∀ u ∈ regularHexagon, ∀ v ∈ regularHexagon, u ≠ v → 2 * dot 1 u v ≤ 1 := by decide +kernel

end PackingGyroFab
