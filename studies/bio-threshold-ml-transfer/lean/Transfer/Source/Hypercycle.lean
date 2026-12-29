import Transfer.Source.SIS
/-
Cooperators catalyze replication, parasites take the catalysis and give none back. In one well-mixed
pool parasites always win. Splitting the pool into compartments can reverse the global result.
-/
namespace BioThreshold

/-! ### One well-mixed pool -/

/-- Numbers of cooperators and parasites after one round. Catalysis is proportional to the fraction of
cooperators; it speeds up cooperators by `a` and parasites by `b`. -/
def mix (a b : Rat) (x : Rat × Rat) : Rat × Rat :=
  (x.1 * (1 + a * (x.1 / (x.1 + x.2))), x.2 * (1 + b * (x.1 / (x.1 + x.2))))

section Mixed
variable {a b : Rat}

/-- Whatever the positive catalysis level `h`, a parasite that is served better gains on its host.
This is the same statement for a hypercycle of any length: `h` is then the level of the member that
catalyzes both. -/
theorem parasite_gains (ha : 0 ≤ a) (hab : a < b) {h X P : Rat} (hh : 0 < h) (hX : 0 < X) (hP : 0 < P) :
    P / X < P * (1 + b * h) / (X * (1 + a * h)) := by
  have h1 := Rat.mul_nonneg ha (Rat.le_of_lt hh)
  have hd : 0 < X * (1 + a * h) := Rat.mul_pos hX (by grind)
  rw [lt_div_iff hd]
  have e : P / X * (X * (1 + a * h)) = P / X * X * (1 + a * h) := by grind
  rw [e, div_mul_self hX]
  have := Rat.mul_pos hP (Rat.mul_pos (show 0 < b - a by grind) hh)
  grind

/-- A hypercycle with members `X i`, each catalyzed by its predecessor `pre i`, and a parasite on the
member `j`: the parasite gains on that member in every round. -/
theorem cycle_parasite_gains {n : Nat} (ha : 0 ≤ a) (hab : a < b) {X : Fin n → Rat} {P : Rat}
    (pre : Fin n → Fin n) (j : Fin n) (hX : ∀ i, 0 < X i) (hP : 0 < P) :
    P / X j < P * (1 + b * X (pre j)) / (X j * (1 + a * X (pre j))) :=
  parasite_gains ha hab (hX _) (hX j) hP

theorem mix_pos (ha : 0 ≤ a) (hb : 0 ≤ b) {x : Rat × Rat} (h1 : 0 < x.1) (h2 : 0 < x.2) :
    0 < (mix a b x).1 ∧ 0 < (mix a b x).2 := by
  have hc : 0 < x.1 / (x.1 + x.2) := div_pos h1 (by grind)
  have ha' := Rat.mul_nonneg ha (Rat.le_of_lt hc)
  have hb' := Rat.mul_nonneg hb (Rat.le_of_lt hc)
  exact ⟨Rat.mul_pos h1 (by grind), Rat.mul_pos h2 (by grind)⟩

/-- Exact recursion of the ratio of parasites to cooperators. -/
theorem mix_ratio (ha : 0 ≤ a) {x : Rat × Rat} (h1 : 0 < x.1) (h2 : 0 < x.2) :
    (mix a b x).2 / (mix a b x).1
      = x.2 / x.1 * ((1 + b + x.2 / x.1) / (1 + a + x.2 / x.1)) := by
  obtain ⟨C, P⟩ := x
  show P * (1 + b * (C / (C + P))) / (C * (1 + a * (C / (C + P)))) = _
  simp only at h1 h2 ⊢
  have hs : 0 < C + P := by grind
  have hz : 0 < P / C := div_pos h2 h1
  have hP : P = P / C * C := (div_mul_self h1).symm
  generalize P / C = z at *
  subst hP
  have e1 : C / (C + z * C) = 1 / (1 + z) := by
    have h3 : 0 < 1 + z := by grind
    have := div_mul_self (a := C) hs
    have := div_mul_self (a := 1) h3
    have : C / (C + z * C) * (C + z * C) = 1 / (1 + z) * (C + z * C) := by grind
    have h4 := Rat.mul_eq_zero.1 (show (C / (C + z * C) - 1 / (1 + z)) * (C + z * C) = 0 by grind)
    rcases h4 with h4 | h4 <;> grind
  rw [e1]
  have h3 : 0 < 1 + z := by grind
  have h4 : 0 < 1 + a + z := by grind
  have e2 : 1 + a * (1 / (1 + z)) = (1 + a + z) / (1 + z) := by grind
  have e3 : 1 + b * (1 / (1 + z)) = (1 + b + z) / (1 + z) := by grind
  rw [e2, e3]
  grind

/-- The ratio strictly increases in every round. -/
theorem mix_ratio_lt (ha : 0 ≤ a) (hab : a < b) {x : Rat × Rat} (h1 : 0 < x.1) (h2 : 0 < x.2) :
    x.2 / x.1 < (mix a b x).2 / (mix a b x).1 := by
  have h := parasite_gains ha hab (div_pos h1 (show 0 < x.1 + x.2 by grind)) h1 h2
  exact h

/-- **Parasite takeover.** The ratio of parasites to cooperators grows at least linearly without
bound. -/
theorem mix_ratio_linear (ha : 0 ≤ a) (hab : a < b) {x : Rat × Rat} (h1 : 0 < x.1) (h2 : 0 < x.2)
    (t : Nat) :
    x.2 / x.1 + (t : Rat) * ((b - a) * (x.2 / x.1) / (1 + a + x.2 / x.1))
      ≤ (orbit (mix a b) x t).2 / (orbit (mix a b) x t).1 := by
  have hpos : ∀ t, 0 < (orbit (mix a b) x t).1 ∧ 0 < (orbit (mix a b) x t).2 := by
    intro t
    induction t with
    | zero => exact ⟨h1, h2⟩
    | succ t ih => exact mix_pos ha (by grind) ih.1 ih.2
  have hz : 0 < x.2 / x.1 := div_pos h2 h1
  have hz' : 0 < 1 + a + x.2 / x.1 := by grind
  have hd : 0 ≤ (b - a) * (x.2 / x.1) / (1 + a + x.2 / x.1) :=
    div_nonneg (Rat.mul_nonneg (by grind) (Rat.le_of_lt hz)) hz'
  induction t with
  | zero => show _ + ((0 : Nat) : Rat) * _ ≤ x.2 / x.1; simp; grind
  | succ t ih =>
    obtain ⟨h3, h4⟩ := hpos t
    show _ ≤ (mix a b (orbit (mix a b) x t)).2 / (mix a b (orbit (mix a b) x t)).1
    rw [mix_ratio ha h3 h4]
    have hge : x.2 / x.1 ≤ (orbit (mix a b) x t).2 / (orbit (mix a b) x t).1 := by
      have := Rat.mul_nonneg (Rat.natCast_nonneg (a := t)) hd; grind
    have hw : 0 < (orbit (mix a b) x t).2 / (orbit (mix a b) x t).1 := div_pos h4 h3
    generalize (orbit (mix a b) x t).2 / (orbit (mix a b) x t).1 = w at *
    generalize x.2 / x.1 = z at *
    have hw' : 0 < 1 + a + w := by grind
    -- the step gain `(b - a) w / (1 + a + w)` is increasing in `w`
    have e1 : w * ((1 + b + w) / (1 + a + w)) = w + (b - a) * w / (1 + a + w) := by grind
    have h5 : (b - a) * z / (1 + a + z) ≤ (b - a) * w / (1 + a + w) := by
      rw [div_le_iff hz']
      have e2 : (b - a) * w / (1 + a + w) * (1 + a + z) = (b - a) * w * (1 + a + z) / (1 + a + w) := by
        grind
      rw [e2, le_div_iff hw']
      have := Rat.mul_nonneg (Rat.mul_nonneg (show 0 ≤ b - a by grind) (show 0 ≤ 1 + a by grind))
        (show 0 ≤ w - z by grind)
      grind
    rw [e1, Rat.natCast_add]
    have : ((1 : Nat) : Rat) = 1 := rfl
    grind

theorem mix_ratio_diverges (ha : 0 ≤ a) (hab : a < b) {x : Rat × Rat} (h1 : 0 < x.1) (h2 : 0 < x.2) :
    Diverges fun t => (orbit (mix a b) x t).2 / (orbit (mix a b) x t).1 := by
  have hz : 0 < x.2 / x.1 := div_pos h2 h1
  have hd : 0 < (b - a) * (x.2 / x.1) / (1 + a + x.2 / x.1) :=
    div_pos (Rat.mul_pos (by grind) hz) (by grind)
  intro B
  obtain ⟨T, hT⟩ := exists_nat_mul_gt hd B
  refine ⟨T, fun t ht => ?_⟩
  have h3 := mix_ratio_linear ha hab h1 h2 t
  have h4 := mul_le_right (natCast_le ht) (Rat.le_of_lt hd)
  show B < _ / _
  grind

/-- The fraction of cooperators, and with it all catalysis, vanishes. -/
theorem cooperators_vanish (ha : 0 ≤ a) (hab : a < b) {x : Rat × Rat} (h1 : 0 < x.1) (h2 : 0 < x.2) :
    Vanishes fun t => (orbit (mix a b) x t).1 / ((orbit (mix a b) x t).1 + (orbit (mix a b) x t).2) := by
  have hpos : ∀ t, 0 < (orbit (mix a b) x t).1 ∧ 0 < (orbit (mix a b) x t).2 := by
    intro t
    induction t with
    | zero => exact ⟨h1, h2⟩
    | succ t ih => exact mix_pos ha (by grind) ih.1 ih.2
  intro e he
  obtain ⟨T, hT⟩ := mix_ratio_diverges ha hab h1 h2 (1 / e)
  refine ⟨T, fun t ht => ?_⟩
  obtain ⟨h3, h4⟩ := hpos t
  have h5 : 1 / e < (orbit (mix a b) x t).2 / (orbit (mix a b) x t).1 := hT t ht
  show _ / _ < e
  rw [div_lt_iff (by grind)]
  have h6 := (lt_div_iff h3).1 h5
  have h7 := Rat.mul_lt_mul_of_pos_right h6 he
  have h8 := div_mul_self (a := 1) he
  have h9 : 1 / e * (orbit (mix a b) x t).1 * e = (orbit (mix a b) x t).1 := by grind
  rw [h9] at h7
  have h10 := Rat.mul_pos he h3
  grind

end Mixed

/-! ### The Price equation -/

/-- A compartment: its size, its growth factor, and its cooperator fraction before and after the
growth phase. -/
structure Cell where
  size : Rat
  grow : Rat
  before : Rat
  after : Rat

/-- Total size. -/
def total (l : List Cell) : Rat := lsum l Cell.size
/-- Average over compartments, weighted by size. -/
def avg (l : List Cell) (f : Cell → Rat) : Rat := lsum l (fun c => c.size * f c) / total l
/-- Global cooperator fraction before the cycle. -/
def fracBefore (l : List Cell) : Rat := avg l Cell.before
/-- Global cooperator fraction after growth and pooling. -/
def fracAfter (l : List Cell) : Rat :=
  lsum l (fun c => c.size * (c.grow * c.after)) / lsum l fun c => c.size * c.grow
/-- Covariance of growth and cooperator fraction between compartments. -/
def covar (l : List Cell) : Rat :=
  avg l (fun c => c.grow * c.before) - avg l Cell.grow * avg l Cell.before
/-- Average loss inside compartments, weighted by growth. -/
def withinLoss (l : List Cell) : Rat := avg l fun c => c.grow * (c.before - c.after)

section Price
variable {l : List Cell}

/-- **Price equation.** The global change is what selection between compartments gives minus what
selection inside them takes. -/
theorem price (hW : 0 < lsum l fun c => c.size * c.grow) :
    avg l Cell.grow * (fracAfter l - fracBefore l) = covar l - withinLoss l := by
  have hE : avg l Cell.grow * fracAfter l = avg l fun c => c.grow * c.after := by
    unfold avg fracAfter
    generalize hU : lsum l (fun c => c.size * (c.grow * c.after)) = U
    generalize lsum l (fun c => c.size * c.grow) = W at *
    generalize total l = N at *
    have := div_mul_self (a := U) hW
    grind
  have hL : withinLoss l = avg l (fun c => c.grow * c.before) - avg l fun c => c.grow * c.after := by
    unfold withinLoss avg
    have e : lsum l (fun c => c.size * (c.grow * (c.before - c.after)))
        = lsum l (fun c => c.size * (c.grow * c.before)) - lsum l fun c => c.size * (c.grow * c.after) := by
      rw [← lsum_sub]; exact lsum_congr fun c _ => by grind
    rw [e]
    generalize total l = N at *
    grind
  have hC : covar l = avg l (fun c => c.grow * c.before) - avg l Cell.grow * fracBefore l := rfl
  rw [hL, hC]
  grind

/-- **Rescue threshold.** The global cooperator fraction rises exactly when the covariance between
compartments exceeds the loss inside them. -/
theorem rescue_iff (hN : 0 < total l) (hW : 0 < lsum l fun c => c.size * c.grow) :
    fracBefore l < fracAfter l ↔ withinLoss l < covar l := by
  have h := price hW
  have hG : 0 < avg l Cell.grow := div_pos hW hN
  constructor
  · intro h1
    have := Rat.mul_pos hG (show 0 < fracAfter l - fracBefore l by grind)
    grind
  · intro h1
    apply Rat.not_le.1
    intro h2
    have := Rat.mul_nonneg (Rat.le_of_lt hG) (show 0 ≤ fracBefore l - fracAfter l by grind)
    grind

/-- When no compartment gains inside, the loss is the growth-weighted size of the inner changes. -/
theorem withinLoss_abs (h : ∀ c ∈ l, c.after ≤ c.before) :
    withinLoss l = avg l fun c => c.grow * (c.after - c.before).abs := by
  have : lsum l (fun c => c.size * (c.grow * (c.before - c.after)))
      = lsum l fun c => c.size * (c.grow * (c.after - c.before).abs) :=
    lsum_congr fun c hc => by
      have := h c hc
      rw [Rat.abs_of_nonpos (by grind)]; grind
  show _ / _ = _ / _
  rw [this]

theorem rescue_iff_abs (hN : 0 < total l) (hW : 0 < lsum l fun c => c.size * c.grow)
    (h : ∀ c ∈ l, c.after ≤ c.before) :
    fracBefore l < fracAfter l ↔ (avg l fun c => c.grow * (c.after - c.before).abs) < covar l := by
  rw [← withinLoss_abs h]; exact rescue_iff hN hW

end Price

/-! ### Compartments with the catalytic growth law -/

/-- Growth factor of a compartment with cooperator fraction `p`. -/
def cellGrowth (a b p : Rat) : Rat := 1 + p * (a * p + b * (1 - p))

/-- A compartment of size `n` with cooperator fraction `p` after one round of the pool dynamics. -/
def catalytic (a b n p : Rat) : Cell := ⟨n, cellGrowth a b p, p, p * (1 + a * p) / cellGrowth a b p⟩

def variance (l : List Cell) : Rat :=
  avg l (fun c => c.before * c.before) - fracBefore l * fracBefore l

section Catalytic
variable {a b : Rat}

theorem cellGrowth_pos (ha : 0 ≤ a) (hb : 0 ≤ b) {p : Rat} (h0 : 0 ≤ p) (h1 : p ≤ 1) :
    0 < cellGrowth a b p := by
  have a1 := Rat.mul_nonneg ha h0
  have a2 := Rat.mul_nonneg hb (show 0 ≤ 1 - p by grind)
  have := Rat.mul_nonneg h0 (show 0 ≤ a * p + b * (1 - p) by grind)
  unfold cellGrowth; grind

/-- Parasites win inside every mixed compartment. -/
theorem loses_inside (ha : 0 ≤ a) (hab : a < b) {n p : Rat} (h0 : 0 < p) (h1 : p < 1) :
    (catalytic a b n p).after < (catalytic a b n p).before := by
  have hg := cellGrowth_pos ha (show 0 ≤ b by grind) (Rat.le_of_lt h0) (Rat.le_of_lt h1)
  show p * (1 + a * p) / cellGrowth a b p < p
  rw [div_lt_iff hg]
  have := Rat.mul_pos (Rat.mul_pos h0 h0) (Rat.mul_pos (show 0 < 1 - p by grind) (show 0 < b - a by grind))
  unfold cellGrowth; grind

/-- Compartments given by size and cooperator fraction. -/
def cells (a b : Rat) (l : List (Rat × Rat)) : List Cell := l.map fun x => catalytic a b x.1 x.2

/-- Admissible compartments. -/
def Cells (l : List (Rat × Rat)) : Prop := l ≠ [] ∧ ∀ x ∈ l, 0 < x.1 ∧ 0 ≤ x.2 ∧ x.2 ≤ 1

theorem cells_total_pos {l : List (Rat × Rat)} (h : Cells l) : 0 < total (cells a b l) := by
  show 0 < lsum (l.map _) _
  rw [lsum_map]; exact lsum_pos h.1 fun x hx => (h.2 x hx).1

theorem cells_growth_pos (ha : 0 ≤ a) (hb : 0 ≤ b) {l : List (Rat × Rat)} (h : Cells l) :
    0 < lsum (cells a b l) fun c => c.size * c.grow := by
  unfold cells
  rw [lsum_map]
  exact lsum_pos h.1 fun x hx =>
    Rat.mul_pos (h.2 x hx).1 (cellGrowth_pos ha hb (h.2 x hx).2.1 (h.2 x hx).2.2)

/-- The global fraction after one cycle depends only on the first two moments of the cooperator
fraction. -/
theorem fracAfter_cells (ha : 0 ≤ a) (hb : 0 ≤ b) {l : List (Rat × Rat)} (h : Cells l) :
    fracAfter (cells a b l) =
      (fracBefore (cells a b l) + a * avg (cells a b l) fun c => c.before * c.before) /
      (1 + a * (avg (cells a b l) fun c => c.before * c.before)
        + b * (fracBefore (cells a b l) - avg (cells a b l) fun c => c.before * c.before)) := by
  have hN := cells_total_pos (a := a) (b := b) h
  let N := total (cells a b l)
  let S1 := lsum l fun x => x.1 * x.2
  let S2 := lsum l fun x => x.1 * (x.2 * x.2)
  have e0 : lsum l (fun x => x.1) = N := by
    show _ = lsum (l.map _) _; rw [lsum_map]; rfl
  have e1 : fracBefore (cells a b l) = S1 / N := by
    show lsum (l.map _) _ / _ = _; rw [lsum_map]; rfl
  have e2 : (avg (cells a b l) fun c => c.before * c.before) = S2 / N := by
    show lsum (l.map _) _ / _ = _; rw [lsum_map]; rfl
  have e3 : lsum (cells a b l) (fun c => c.size * (c.grow * c.after)) = S1 + a * S2 := by
    show lsum (l.map _) _ = _
    rw [lsum_map, ← mul_lsum, ← lsum_add]
    refine lsum_congr fun x hx => ?_
    have hg := cellGrowth_pos ha hb (h.2 x hx).2.1 (h.2 x hx).2.2
    show x.1 * (cellGrowth a b x.2 * (x.2 * (1 + a * x.2) / cellGrowth a b x.2)) = _
    have := div_mul_self (a := x.2 * (1 + a * x.2)) hg
    rw [Rat.mul_comm (cellGrowth a b x.2), this]; grind
  have e4 : lsum (cells a b l) (fun c => c.size * c.grow) = N + a * S2 + b * (S1 - S2) := by
    show lsum (l.map _) _ = _
    rw [lsum_map, ← e0, ← mul_lsum, ← lsum_add, ← lsum_sub, ← mul_lsum, ← lsum_add]
    exact lsum_congr fun x _ => by show x.1 * (1 + x.2 * _) = _; grind
  have hW := cells_growth_pos ha hb h
  rw [e4] at hW
  unfold fracAfter
  rw [e1, e2, e3, e4]
  have hN' : 0 < N := hN
  generalize N = N at *
  generalize S1 = S1 at *
  generalize S2 = S2 at *
  have hq := div_mul_self (a := 1) hN'
  have hq0 : 0 < 1 / N := div_pos (by decide) hN'
  have f1 : S1 / N + a * (S2 / N) = (S1 + a * S2) * (1 / N) := by grind
  have f2 : 1 + a * (S2 / N) + b * (S1 / N - S2 / N) = (N + a * S2 + b * (S1 - S2)) * (1 / N) := by grind
  rw [f1, f2]
  generalize N + a * S2 + b * (S1 - S2) = W at *
  generalize S1 + a * S2 = U
  have hWq : 0 < W * (1 / N) := Rat.mul_pos hW hq0
  have g1 := div_mul_self (a := U) hW
  have g2 : U * (1 / N) = U / W * (W * (1 / N)) := by grind
  rw [g2]
  generalize W * (1 / N) = Y at *
  grind

/-- **Exact variance threshold.** With global cooperator fraction `P` strictly between 0 and 1, one
growth-and-pooling cycle raises it exactly when
`Var(p) > (b - a) P^2 (1 - P) / (a (1 - P) + b P)`. -/
theorem variance_threshold (ha : 0 ≤ a) (hab : a < b) {l : List (Rat × Rat)} (h : Cells l) {P : Rat}
    (hP : fracBefore (cells a b l) = P) (h0 : 0 < P) (h1 : P < 1) :
    P < fracAfter (cells a b l) ↔
      (b - a) * (P * P) * (1 - P) / (a * (1 - P) + b * P) < variance (cells a b l) := by
  have hb : 0 ≤ b := by grind
  have hb0 : 0 < b := by grind
  have hW := cells_growth_pos ha hb h
  have hN := cells_total_pos (a := a) (b := b) h
  have hden : 0 < avg (cells a b l) Cell.grow := div_pos hW hN
  have hform := fracAfter_cells ha hb h
  have hgr : avg (cells a b l) Cell.grow
      = 1 + a * (avg (cells a b l) fun c => c.before * c.before)
        + b * (fracBefore (cells a b l) - avg (cells a b l) fun c => c.before * c.before) := by
    have e : lsum (cells a b l) (fun c => c.size * c.grow) = lsum (cells a b l) (fun c =>
        c.size + a * (c.size * (c.before * c.before)) + b * (c.size * c.before - c.size * (c.before * c.before))) := by
      show lsum (l.map _) _ = lsum (l.map _) _
      rw [lsum_map, lsum_map]
      exact lsum_congr fun x _ => by show x.1 * (1 + x.2 * _) = x.1 + _ * (x.1 * (x.2 * x.2)) + _ * (x.1 * x.2 - x.1 * (x.2 * x.2)); grind
    unfold avg fracBefore avg
    rw [e, lsum_add, lsum_add, mul_lsum, mul_lsum, lsum_sub]
    have : lsum (cells a b l) (fun c => c.size) = total (cells a b l) := rfl
    rw [this]
    generalize total (cells a b l) = N at *
    grind
  unfold variance
  rw [hform, hP]
  rw [hP] at hgr
  rw [hgr] at hden
  generalize (avg (cells a b l) fun c => c.before * c.before) = M at *
  have hD : 0 < a * (1 - P) + b * P := by
    have := Rat.mul_nonneg ha (show 0 ≤ 1 - P by grind); have := Rat.mul_pos hb0 h0; grind
  rw [lt_div_iff hden, div_lt_iff hD]
  constructor <;> intro h2 <;> grind

/-- Full separation of cooperators and parasites always rescues, for every positive benefit `a`. -/
theorem separation_rescues (ha : 0 < a) (hab : a < b) {P : Rat} (h0 : 0 < P) (h1 : P < 1) :
    (b - a) * (P * P) * (1 - P) / (a * (1 - P) + b * P) < P * (1 - P) := by
  have hD : 0 < a * (1 - P) + b * P := by
    have := Rat.mul_pos ha (show 0 < 1 - P by grind)
    have := Rat.mul_pos (show 0 < b by grind) h0; grind
  rw [div_lt_iff hD]
  have := Rat.mul_pos (Rat.mul_pos h0 (show 0 < 1 - P by grind)) ha
  grind

end Catalytic

/-! ### Compartments founded at random -/

/-- Expected value of `f k`, where `k` counts cooperators among `N` founders drawn independently from a
pool with cooperator fraction `P`. -/
def binom (P : Rat) : Nat → (Nat → Rat) → Rat
  | 0, f => f 0
  | N + 1, f => (1 - P) * binom P N f + P * binom P N fun k => f (k + 1)

section Founders
variable {a b P : Rat}

theorem binom_add (P : Rat) (N : Nat) (f g : Nat → Rat) :
    binom P N (fun k => f k + g k) = binom P N f + binom P N g := by
  induction N generalizing f g with
  | zero => rfl
  | succ N ih =>
    show _ * _ + _ * _ = (_ * _ + _ * _) + (_ * _ + _ * _)
    rw [ih, ih (fun k => f (k + 1)) fun k => g (k + 1)]; grind

theorem binom_mul (P c : Rat) (N : Nat) (f : Nat → Rat) :
    binom P N (fun k => c * f k) = c * binom P N f := by
  induction N generalizing f with
  | zero => rfl
  | succ N ih =>
    show _ * _ + _ * _ = c * (_ * _ + _ * _)
    rw [ih, ih fun k => f (k + 1)]; grind

theorem binom_const (P c : Rat) (N : Nat) : binom P N (fun _ => c) = c := by
  induction N with
  | zero => rfl
  | succ N ih => show _ * _ + _ * _ = c; rw [ih]; grind

theorem binom_mean (P : Rat) (N : Nat) : binom P N (fun k => (k : Rat)) = N * P := by
  induction N with
  | zero => show ((0 : Nat) : Rat) = _; simp
  | succ N ih =>
    show _ * _ + _ * _ = _
    have : (fun k : Nat => ((k + 1 : Nat) : Rat)) = fun k : Nat => (k : Rat) + 1 :=
      funext fun k => Rat.natCast_add _ _
    rw [this, binom_add, binom_const, ih, Rat.natCast_add]
    have : ((1 : Nat) : Rat) = 1 := rfl
    grind

theorem binom_square (P : Rat) (N : Nat) :
    binom P N (fun k => (k : Rat) * k) = N * (P * (1 - P)) + N * N * (P * P) := by
  induction N with
  | zero => show ((0 : Nat) : Rat) * _ = _; simp; grind
  | succ N ih =>
    show _ * _ + _ * _ = _
    have : (fun k : Nat => ((k + 1 : Nat) : Rat) * ((k + 1 : Nat) : Rat))
        = fun k : Nat => (k : Rat) * k + (2 * (k : Rat) + 1) := by
      funext k; rw [Rat.natCast_add]; have : ((1 : Nat) : Rat) = 1 := rfl; grind
    rw [this, binom_add, binom_add, binom_mul, binom_const, binom_mean, ih, Rat.natCast_add]
    have : ((1 : Nat) : Rat) = 1 := rfl
    grind

/-- Global cooperator fraction after one cycle of random founding by `N` individuals, growth and
pooling. -/
def founder (a b : Rat) (N : Nat) (P : Rat) : Rat :=
  binom P N (fun k => (k : Rat) / N * (1 + a * ((k : Rat) / N))) /
    binom P N fun k => cellGrowth a b ((k : Rat) / N)

/-- Second moment of the cooperator fraction among compartments. -/
def founderMoment (N : Nat) (P : Rat) : Rat := P * P + P * (1 - P) / N

theorem founder_eq (a b : Rat) {N : Nat} (hN : 0 < N) (P : Rat) :
    founder a b N P = (P + a * founderMoment N P)
      / (1 + a * founderMoment N P + b * (P - founderMoment N P)) := by
  have hN' : (0 : Rat) < N := Rat.natCast_pos.2 hN
  have e := div_mul_self (a := 1) hN'
  have m1 : binom P N (fun k => 1 / (N : Rat) * k) = P := by rw [binom_mul, binom_mean]; grind
  have m2 : binom P N (fun k => 1 / (N : Rat) * (1 / N) * (k * k)) = founderMoment N P := by
    rw [binom_mul, binom_square]; unfold founderMoment
    have : P * (1 - P) / N = P * (1 - P) * (1 / N) := by grind
    rw [this]
    generalize 1 / (N : Rat) = u at *
    have h1 : u * u * (N * (P * (1 - P)) + N * N * (P * P))
        = (u * N) * u * (P * (1 - P)) + (u * N) * (u * N) * (P * P) := by grind
    rw [h1, e]; grind
  have e1 : (fun k : Nat => (k : Rat) / N * (1 + a * ((k : Rat) / N)))
      = fun k : Nat => 1 / (N : Rat) * k + a * (1 / (N : Rat) * (1 / N) * (k * k)) := by
    funext k; grind
  have e2 : (fun k : Nat => cellGrowth a b ((k : Rat) / N))
      = fun k : Nat => 1 + ((a - b) * (1 / (N : Rat) * (1 / N) * (k * k)) + b * (1 / (N : Rat) * k)) := by
    funext k; unfold cellGrowth; grind
  unfold founder
  rw [e1, e2, binom_add, binom_mul P a, m1, m2, binom_add, binom_const, binom_add, binom_mul P (a - b),
    m2, binom_mul P b, m1]
  congr 1
  grind

theorem founder_den_pos (ha : 0 ≤ a) (hb : 0 ≤ b) {N : Nat} (hN : 0 < N) (h0 : 0 ≤ P) (h1 : P ≤ 1) :
    0 < 1 + a * founderMoment N P + b * (P - founderMoment N P) := by
  have hN' : (1 : Rat) ≤ N := by have := natCast_le hN; exact this
  have hN0 : (0 : Rat) < N := by grind
  have hq : 0 ≤ P * (1 - P) := Rat.mul_nonneg h0 (by grind)
  have hm : 0 ≤ founderMoment N P := by
    have := sq_nonneg P; have := div_nonneg hq hN0; unfold founderMoment; grind
  have hm' : founderMoment N P ≤ P := by
    have : P * (1 - P) / N ≤ P * (1 - P) := by
      rw [div_le_iff hN0]; have := mul_le_left hN' hq; grind
    unfold founderMoment; grind
  have := Rat.mul_nonneg ha hm
  have := Rat.mul_nonneg hb (show 0 ≤ P - founderMoment N P by grind)
  grind

/-- **Founder threshold.** With `N` random founders per compartment the cooperator fraction rises
exactly when `(N - 1) (b - a) P < a`. -/
theorem founder_rescue_iff (ha : 0 ≤ a) (hb : 0 ≤ b) {N : Nat} (hN : 0 < N) (h0 : 0 < P) (h1 : P < 1) :
    P < founder a b N P ↔ ((N : Rat) - 1) * (b - a) * P < a := by
  have hN' : (0 : Rat) < N := Rat.natCast_pos.2 hN
  rw [founder_eq a b hN, lt_div_iff (founder_den_pos ha hb hN (Rat.le_of_lt h0) (Rat.le_of_lt h1))]
  have hq : 0 < P * (1 - P) := Rat.mul_pos h0 (by grind)
  have e := div_mul_self (a := P * (1 - P)) hN'
  have hc : 0 < P * (1 - P) / N := div_pos hq hN'
  have key : P + a * founderMoment N P - P * (1 + a * founderMoment N P + b * (P - founderMoment N P))
      = P * (1 - P) / N * (a - ((N : Rat) - 1) * (b - a) * P) := by
    unfold founderMoment
    generalize P * (1 - P) / N = c at *
    generalize (N : Rat) = N at *
    have h2 : P * P = P - c * N := by grind
    grind
  constructor
  · intro h
    apply Rat.not_le.1; intro h'
    have := Rat.mul_nonneg (Rat.le_of_lt hc) (show 0 ≤ ((N : Rat) - 1) * (b - a) * P - a by grind)
    grind
  · intro h
    have := Rat.mul_pos hc (show 0 < a - ((N : Rat) - 1) * (b - a) * P by grind)
    grind

/-- **Lasting rescue.** Any level `m` with `(N - 1) (b - a) m ≤ a` is a floor: once above it,
cooperators stay above it through every later cycle. -/
theorem founder_floor (ha : 0 ≤ a) (hb : 0 ≤ b) {N : Nat} (hN : 0 < N) {m : Rat} (hm0 : 0 ≤ m)
    (hm : ((N : Rat) - 1) * (b - a) * m ≤ a) (h0 : m ≤ P) (h1 : P ≤ 1) : m ≤ founder a b N P := by
  have hP0 : 0 ≤ P := Rat.le_trans hm0 h0
  have hN' : (1 : Rat) ≤ N := by have := natCast_le hN; exact this
  have hN0 : (0 : Rat) < N := by grind
  rw [founder_eq a b hN, le_div_iff (founder_den_pos ha hb hN hP0 h1)]
  have hu : 0 < 1 / (N : Rat) := div_pos (by decide) hN0
  have hu' := div_mul_self (a := 1) hN0
  have e : founderMoment N P = P * P + P * (1 - P) * (1 / N) := by unfold founderMoment; grind
  rw [e]
  have hm' := mul_le_right hm (Rat.le_of_lt hu)
  have e2 : ((N : Rat) - 1) * (b - a) * m * (1 / N) = (1 - 1 / N) * (b - a) * m := by grind
  rw [e2] at hm'
  have hk : 0 ≤ 1 - 1 / (N : Rat) := by
    have := (div_le_iff (a := 1) (c := 1) hN0).2 (by grind); grind
  generalize 1 / (N : Rat) = u at *
  -- `f P = f m + (P - m) * slope` with both parts nonnegative
  have g1 := Rat.mul_nonneg (Rat.mul_nonneg hm0 (show 0 ≤ 1 - m by grind))
    (show 0 ≤ a * u - (1 - u) * (b - a) * m by grind)
  have g2 := Rat.mul_nonneg (Rat.mul_nonneg ha (show 0 ≤ 1 - m by grind)) hP0
  have g3 := Rat.mul_nonneg (Rat.mul_nonneg hb hm0) hP0
  have g4 := Rat.mul_nonneg hk (show 0 ≤ a * (1 - m) * P + b * m * P by grind)
  have g5 := Rat.mul_nonneg (show 0 ≤ P - m by grind)
    (show 0 ≤ 1 + (1 - u) * (a * (1 - m) * P + b * m * P)
      + (1 - m) * (a * u - (1 - u) * (b - a) * m) by
      have := Rat.mul_nonneg (show 0 ≤ 1 - m by grind) (show 0 ≤ a * u - (1 - u) * (b - a) * m by grind)
      grind)
  grind

theorem founder_le_one (ha : 0 ≤ a) (hb : 0 ≤ b) {N : Nat} (hN : 0 < N) (h0 : 0 ≤ P) (h1 : P ≤ 1) :
    founder a b N P ≤ 1 := by
  rw [founder_eq a b hN, div_le_iff (founder_den_pos ha hb hN h0 h1)]
  have hN' : (1 : Rat) ≤ N := by have := natCast_le hN; exact this
  have hN0 : (0 : Rat) < N := by grind
  have hq : 0 ≤ P * (1 - P) := Rat.mul_nonneg h0 (by grind)
  have hm' : founderMoment N P ≤ P := by
    have : P * (1 - P) / N ≤ P * (1 - P) := by
      rw [div_le_iff hN0]; have := mul_le_left hN' hq; grind
    unfold founderMoment; grind
  have := Rat.mul_nonneg hb (show 0 ≤ P - founderMoment N P by grind)
  grind

theorem founder_persists (ha : 0 ≤ a) (hb : 0 ≤ b) {N : Nat} (hN : 0 < N) {m : Rat} (hm0 : 0 ≤ m)
    (hm : ((N : Rat) - 1) * (b - a) * m ≤ a) (h0 : m ≤ P) (h1 : P ≤ 1) (t : Nat) :
    m ≤ orbit (founder a b N) P t ∧ orbit (founder a b N) P t ≤ 1 := by
  induction t with
  | zero => exact ⟨h0, h1⟩
  | succ t ih =>
    exact ⟨founder_floor ha hb hN hm0 hm ih.1 ih.2,
      founder_le_one ha hb hN (Rat.le_trans hm0 ih.1) ih.2⟩

end Founders

end BioThreshold
