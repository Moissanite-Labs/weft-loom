import GridResilience.Sync
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false
namespace GridResilience
/-! ## 5. Just enough calculus

Continuous time needs an ordered field without gaps. `Complete K` is the least upper bound property, which
characterizes the real numbers among ordered fields. Everything here is derived from it, with rates of change
defined by epsilon and delta on the half line `t ≥ 0`. -/
section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- Every nonempty bounded set has a least upper bound. -/
def Complete (K : Type) [LE K] : Prop := ∀ A : K → Prop, (∃ x, A x) → (∃ B, ∀ x, A x → x ≤ B) →
  ∃ c, (∀ x, A x → x ≤ c) ∧ ∀ B, (∀ x, A x → x ≤ B) → c ≤ B

/-- `f` changes at rate `d` at time `t`, looking back no further than time 0. -/
def Rate (f : K → K) (t d : K) : Prop := ∀ e, 0 < e → ∃ r, 0 < r ∧ ∀ h, 0 < h → h < r →
  Within (e * h) (f (t + h) - f t - d * h) ∧ (h ≤ t → Within (e * h) (f (t - h) - f t + d * h))

theorem below_both {a b : K} (ha : 0 < a) (hb : 0 < b) : ∃ m, 0 < m ∧ m < a ∧ m < b := by
  rcases Std.le_total (a := a) (b := b) with h | h
  · exact ⟨a / 2, by grind, by grind, by grind⟩
  · exact ⟨b / 2, by grind, by grind, by grind⟩

/-- A step small enough for two bounds and one slope. -/
theorem small_step {r c g : K} (m : K) (hr : 0 < r) (hc : 0 < c) (hg : 0 < g) :
    ∃ h, 0 < h ∧ h < r ∧ h < c ∧ m * h < g := by
  have q : 0 < m * m + 1 := by have := sq_nonneg m; grind
  obtain ⟨a, a0, a1, a2⟩ := below_both hr hc
  obtain ⟨h, h0, h1, h2⟩ := below_both a0 (div_pos hg q)
  have := (lt_div_iff q).1 h2
  have s := mul_nonneg (Std.le_of_lt h0) (show 0 ≤ m * m + 1 - m by
    have := sq_nonneg (2 * m - 1); grind)
  exact ⟨h, h0, by grind, by grind, by grind⟩

/-- **Barrier lemma.** A quantity that starts at or below zero, and that cannot rise while it is slightly above
zero, never gets above zero. -/
theorem barrier (C : Complete K) {f f' : K → K} {T n : K} (hT : 0 ≤ T) (hn : 0 < n)
    (d : ∀ t, 0 ≤ t → t ≤ T → Rate f t (f' t)) (h0 : f 0 ≤ 0)
    (stop : ∀ t, 0 ≤ t → t ≤ T → 0 < f t → f t ≤ n → f' t ≤ 0) : f T ≤ 0 := by
  refine Classical.byContradiction fun no => ?_
  have fT : 0 < f T := by grind
  -- a slope `e` whose line `e (1 + t)` stays under both `n` and `f T`
  obtain ⟨m, m0, m1, m2⟩ := below_both hn fT
  have t1 : 0 < 1 + T := by grind
  let e := m / (1 + T)
  have e0 : 0 < e := div_pos m0 t1
  have eT : e * (1 + T) = m := by have := mul_div_self (b := m) t1; grind
  have line : ∀ t, 0 ≤ t → t ≤ T → 0 < e * (1 + t) ∧ e * (1 + t) ≤ m := fun t a b =>
    ⟨mul_pos e0 (by grind), by rw [← eT]; exact mul_le_mul_left (Std.le_of_lt e0) (by grind)⟩
  let A : K → Prop := fun t => 0 ≤ t ∧ t ≤ T ∧ ∀ s, 0 ≤ s → s ≤ t → f s ≤ e * (1 + s)
  have A0 : A 0 := ⟨Std.le_refl _, hT, fun s a b => by
    have z : s = 0 := by grind
    rw [z]; grind⟩
  obtain ⟨c, up, least⟩ := C A ⟨0, A0⟩ ⟨T, fun x h => h.2.1⟩
  have c0 : 0 ≤ c := up 0 A0
  have cT : c ≤ T := least T fun x h => h.2.1
  have before : ∀ s, 0 ≤ s → s < c → f s ≤ e * (1 + s) := fun s a b => by
    refine Classical.byContradiction fun q => ?_
    have := least s fun x h => by
      rcases lt_or_le s x with k | k
      · exact absurd (h.2.2 s a (Std.le_of_lt k)) q
      · exact k
    grind
  have atc : f c ≤ e * (1 + c) := by
    refine Classical.byContradiction fun q => ?_
    have cp : 0 < c := by
      by_cases z : c = 0
      · exfalso; rw [z] at q; grind
      · grind
    obtain ⟨r, r0, near⟩ := d c c0 cT 1 (by grind)
    obtain ⟨h, h1, h2, h3, h4⟩ := small_step (f' c + 1) r0 cp (show 0 < f c - e * (1 + c) by grind)
    have k := ((near h h1 h2).2 (Std.le_of_lt h3)).1
    have b := before (c - h) (by grind) (by grind)
    have := mul_pos e0 h1
    grind
  have cl : c < T := by
    by_cases z : c = T
    · exfalso; rw [z, eT] at atc; grind
    · grind
  -- the bound survives a little longer, which contradicts the choice of `c`
  have further : ∃ r, 0 < r ∧ ∀ h, 0 < h → h < r → f (c + h) ≤ e * (1 + (c + h)) := by
    by_cases z : f c = e * (1 + c)
    · have l := line c c0 cT
      have s := stop c c0 cT (by rw [z]; exact l.1) (by rw [z]; grind)
      obtain ⟨r, r0, near⟩ := d c c0 cT e e0
      refine ⟨r, r0, fun h h1 h2 => ?_⟩
      have := (near h h1 h2).1.2
      have := mul_nonneg (Std.le_of_lt h1) (show 0 ≤ -f' c by grind)
      grind
    · obtain ⟨r, r0, near⟩ := d c c0 cT 1 (by grind)
      have q : 0 < f' c * f' c + 1 + 1 := by have := sq_nonneg (f' c); grind
      obtain ⟨r', a1, a2, a3⟩ := below_both r0 (div_pos (show 0 < e * (1 + c) - f c by grind) q)
      refine ⟨r', a1, fun h h1 h2 => ?_⟩
      have k := (near h h1 (by grind)).1.2
      have g := (lt_div_iff q).1 (show h < _ from Std.lt_trans h2 a3)
      have := mul_pos e0 h1
      have := mul_nonneg (Std.le_of_lt h1) (show 0 ≤ f' c * f' c + 1 - f' c by
        have := sq_nonneg (2 * f' c - 1); grind)
      grind
  obtain ⟨r, r0, ext⟩ := further
  obtain ⟨h, h1, h2, h3⟩ := below_both r0 (show 0 < T - c by grind)
  have := up (c + h) ⟨by grind, by grind, fun s a b => by
    rcases lt_or_le s c with k | k
    · exact before s a k
    · by_cases z : s = c
      · rw [z]; exact atc
      · have := ext (s - c) (by grind) (by grind)
        have q : c + (s - c) = s := by grind
        rw [q] at this; exact this⟩
  grind

/-! ### Rates of combinations -/

theorem Rate.congr {f g : K → K} {t d : K} (ht : 0 ≤ t) (h : ∀ s, 0 ≤ s → f s = g s) (r : Rate f t d) :
    Rate g t d := fun e e0 => by
  obtain ⟨r, r0, near⟩ := r e e0
  refine ⟨r, r0, fun k k0 k1 => ⟨?_, fun kt => ?_⟩⟩
  · rw [← h _ (show 0 ≤ t + k by grind), ← h t ht]; exact (near k k0 k1).1
  · rw [← h _ (show 0 ≤ t - k by grind), ← h t ht]; exact (near k k0 k1).2 kt

theorem Rate.add {f g : K → K} {t d d' : K} (hf : Rate f t d) (hg : Rate g t d') :
    Rate (fun s => f s + g s) t (d + d') := fun e e0 => by
  obtain ⟨r, r0, a⟩ := hf (e / 2) (by grind)
  obtain ⟨r', r0', b⟩ := hg (e / 2) (by grind)
  obtain ⟨m, m0, m1, m2⟩ := below_both r0 r0'
  refine ⟨m, m0, fun h h0 h1 => ?_⟩
  have x := a h h0 (by grind)
  have y := b h h0 (by grind)
  unfold Within at *
  exact ⟨by grind, fun ht => by have := x.2 ht; have := y.2 ht; grind⟩

theorem Rate.smul {f : K → K} {t d : K} (c : K) (hf : Rate f t d) : Rate (fun s => c * f s) t (c * d) :=
    fun e e0 => by
  have q : 0 < c * c + 1 := by have := sq_nonneg c; grind
  obtain ⟨r, r0, a⟩ := hf (e / (c * c + 1)) (div_pos e0 q)
  refine ⟨r, r0, fun h h0 h1 => ?_⟩
  have key : ∀ z, Within (e / (c * c + 1) * h) z → Within (e * h) (c * z) := fun z w => by
    have u0 : 0 ≤ e / (c * c + 1) * h := Std.le_of_lt (mul_pos (div_pos e0 q) h0)
    have eu : (c * c + 1) * (e / (c * c + 1) * h) = e * h := by
      have := mul_div_self (b := e) q; grind
    refine (within_iff_sq (Std.le_of_lt (mul_pos e0 h0))).2 ?_
    have := (within_iff_sq u0).1 w
    rw [← eu]
    generalize e / (c * c + 1) * h = u at *
    have a1 := mul_le_mul_left (sq_nonneg c) this
    have a2 := mul_nonneg (sq_nonneg u) (show 0 ≤ (c * c + 1) * (c * c + 1) - c * c by
      have := sq_nonneg (c * c); have := sq_nonneg c; grind)
    grind
  have x := a h h0 h1
  refine ⟨?_, fun ht => ?_⟩
  · have := key _ x.1; unfold Within at *; grind
  · have := key _ (x.2 ht); unfold Within at *; grind

theorem Rate.const (c t : K) : Rate (fun _ => c) t 0 := fun e e0 =>
  ⟨1, by grind, fun h h0 _ => by have := mul_pos e0 h0; unfold Within; grind⟩

theorem Rate.time (t : K) : Rate (fun s => s) t 1 := fun e e0 =>
  ⟨1, by grind, fun h h0 _ => by have := mul_pos e0 h0; unfold Within; grind⟩

theorem Rate.sq {f : K → K} {t d : K} (hf : Rate f t d) : Rate (fun s => f s * f s) t (2 * (f t * d)) :=
    fun e e0 => by
  have qa : 0 < f t * f t + 1 := by have := sq_nonneg (f t); grind
  obtain ⟨u, u0, u1, u2⟩ := below_both (show (0 : K) < 1 by grind) (div_pos (show 0 < e / 2 by grind) qa)
  have u3 := (lt_div_iff qa).1 u2
  obtain ⟨r, r0, a⟩ := hf u u0
  obtain ⟨m, m0, m1, _, m3⟩ := small_step (2 * (d * d) + 2) r0 (show (0 : K) < 1 by grind)
    (show 0 < e / 2 by grind)
  refine ⟨m, m0, fun h h0 h1 => ?_⟩
  have uh := mul_pos u0 h0
  -- error `z` of `f` gives error `2 f z + (d h + z)^2` of the square
  have key : ∀ z c, c * c = d * d → Within (u * h) z → Within (e * h) (2 * (f t * z) + (c * h + z) * (c * h + z)) := by
    intro z c cd w
    have lin : Within (e / 2 * h) (2 * (f t * z)) := by
      have p1 := mul_nonneg (Std.le_of_lt qa) (show 0 ≤ u * h - z by have := w.2; grind)
      have p2 := mul_nonneg (Std.le_of_lt qa) (show 0 ≤ u * h + z by have := w.1; grind)
      have p3 := mul_nonneg (sq_nonneg (f t - 1)) (show 0 ≤ u * h - z by have := w.2; grind)
      have p4 := mul_nonneg (sq_nonneg (f t + 1)) (show 0 ≤ u * h + z by have := w.1; grind)
      have p5 := mul_nonneg (sq_nonneg (f t - 1)) (show 0 ≤ u * h + z by have := w.1; grind)
      have p6 := mul_nonneg (sq_nonneg (f t + 1)) (show 0 ≤ u * h - z by have := w.2; grind)
      have p7 := mul_nonneg (Std.le_of_lt h0) (show 0 ≤ e / 2 - (f t * f t + 1) * u by grind)
      constructor <;> grind
    have z2 : z * z ≤ h * h := by
      have := (within_iff_sq (Std.le_of_lt uh)).1 w
      have := mul_nonneg (mul_nonneg (Std.le_of_lt h0) (Std.le_of_lt h0)) (show 0 ≤ 1 - u * u by
        have := mul_nonneg (show 0 ≤ 1 - u by grind) (show 0 ≤ 1 + u by grind); grind)
      grind
    have quad : (c * h + z) * (c * h + z) ≤ e / 2 * h := by
      have := sq_nonneg (c * h - z)
      have b1 : (c * h + z) * (c * h + z) ≤ 2 * (d * d * (h * h)) + 2 * (h * h) := by
        have : c * h * (c * h) = d * d * (h * h) := by rw [← cd]; grind
        grind
      have b2 := mul_nonneg (Std.le_of_lt h0) (show 0 ≤ e / 2 - (2 * (d * d) + 2) * h by
        have := mul_nonneg (show 0 ≤ 2 * (d * d) + 2 by have := sq_nonneg d; grind) (show 0 ≤ m - h by grind)
        grind)
      grind
    have := sq_nonneg (c * h + z)
    unfold Within at *; grind
  have x := a h h0 (by grind)
  refine ⟨?_, fun ht => ?_⟩
  · have := key _ d rfl x.1; unfold Within at *; grind
  · have := key _ (-d) (by grind) (x.2 ht); unfold Within at *; grind

/-- If the rate never exceeds `m`, the value grows by at most `m T`. -/
theorem growth_le (C : Complete K) {f f' : K → K} {T : K} (m : K) (hT : 0 ≤ T)
    (d : ∀ t, 0 ≤ t → t ≤ T → Rate f t (f' t)) (h : ∀ t, 0 ≤ t → t ≤ T → f' t ≤ m) : f T ≤ f 0 + m * T := by
  have := barrier C (f := fun s => f s + (-m * s + -f 0)) (f' := fun t => f' t + (-m * 1 + 0)) hT
    (show (0 : K) < 1 by grind)
    (fun t a b => (d t a b).add (((Rate.time t).smul (-m)).add (Rate.const _ t))) (by grind)
    (fun t a b _ _ => by have := h t a b; grind)
  grind

/-- **Energy argument.** A weighted sum of three squares whose rate is never positive stays below its start. -/
theorem energy_decays (C : Complete K) {a b c : K} {x y z x' y' z' : K → K}
    (dx : ∀ t, 0 ≤ t → Rate x t (x' t)) (dy : ∀ t, 0 ≤ t → Rate y t (y' t)) (dz : ∀ t, 0 ≤ t → Rate z t (z' t))
    (m : K) (h : ∀ t, 0 ≤ t → 2 * (a * (x t * x' t) + b * (y t * y' t) + c * (z t * z' t)) ≤ m)
    {T : K} (hT : 0 ≤ T) :
    a * (x T * x T) + (b * (y T * y T) + c * (z T * z T))
      ≤ a * (x 0 * x 0) + (b * (y 0 * y 0) + c * (z 0 * z 0)) + m * T :=
  growth_le C (f := fun t => a * (x t * x t) + (b * (y t * y t) + c * (z t * z t)))
    (f' := fun t => a * (2 * (x t * x' t)) + (b * (2 * (y t * y' t)) + c * (2 * (z t * z' t)))) m hT
    (fun t t0 _ => ((dx t t0).sq.smul a).add (((dy t t0).sq.smul b).add ((dz t t0).sq.smul c)))
    (fun t t0 _ => by have := h t t0; grind)

/-- Such a sum cannot lose energy at a fixed positive rate forever. -/
theorem energy_cannot_drain (C : Complete K) {a b c : K} (ha : 0 ≤ a) (hb : 0 ≤ b) (hc : 0 ≤ c)
    {x y z x' y' z' : K → K}
    (dx : ∀ t, 0 ≤ t → Rate x t (x' t)) (dy : ∀ t, 0 ≤ t → Rate y t (y' t)) (dz : ∀ t, 0 ≤ t → Rate z t (z' t))
    {m : K} (hm : 0 < m)
    (h : ∀ t, 0 ≤ t → 2 * (a * (x t * x' t) + b * (y t * y' t) + c * (z t * z' t)) ≤ -m) : False := by
  have nn : ∀ t, 0 ≤ a * (x t * x t) + (b * (y t * y t) + c * (z t * z t)) := fun t => by
    have := mul_nonneg ha (sq_nonneg (x t)); have := mul_nonneg hb (sq_nonneg (y t))
    have := mul_nonneg hc (sq_nonneg (z t)); grind
  have v0 := nn 0
  have T0 := div_nonneg (show 0 ≤ a * (x 0 * x 0) + (b * (y 0 * y 0) + c * (z 0 * z 0)) + 1 by grind) hm
  have e := energy_decays C dx dy dz (-m) h T0
  have := nn ((a * (x 0 * x 0) + (b * (y 0 * y 0) + c * (z 0 * z 0)) + 1) / m)
  have k := mul_div_self (b := a * (x 0 * x 0) + (b * (y 0 * y 0) + c * (z 0 * z 0)) + 1) hm
  grind

/-- A complete ordered field has square roots, so `tree_lock_iff` applies to it. -/
theorem roots_of_complete (C : Complete K) : Roots K := by
  intro a ha
  obtain ⟨c, up, least⟩ := C (fun x => 0 ≤ x ∧ x * x ≤ a) ⟨0, Std.le_refl _, by grind⟩ ⟨a + 1, fun x h => by
    rcases lt_or_le (a + 1) x with k | k
    · have := mul_pos (show 0 < x - 1 by grind) (show 0 < x by grind); grind
    · exact k⟩
  have c0 : 0 ≤ c := up 0 ⟨Std.le_refl _, by grind⟩
  refine ⟨c, c0, ?_⟩
  have le : ¬ c * c < a := fun lt => by
    obtain ⟨h, h0, h1, _, h3⟩ := small_step (2 * c + 1) (show (0 : K) < 1 by grind) (show (0 : K) < 1 by grind)
      (show 0 < a - c * c by grind)
    have := mul_nonneg (Std.le_of_lt h0) (show 0 ≤ 1 - h by grind)
    have := up (c + h) ⟨by grind, by grind⟩
    grind
  have ge : ¬ a < c * c := fun lt => by
    have cp : 0 < c := by
      by_cases z : c = 0
      · subst z; grind
      · grind
    obtain ⟨h, h0, h1, _, h3⟩ := small_step (2 * c) cp cp (show 0 < c * c - a by grind)
    have := least (c - h) fun x q => by
      rcases lt_or_le (c - h) x with k | k
      · have := mul_pos (show 0 < x - (c - h) by grind) (show 0 < x + (c - h) by grind)
        have := sq_nonneg h
        grind
      · exact k
    grind
  grind
end
end GridResilience
