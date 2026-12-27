import Transfer.Source.Transport
/-
A cheapest plan exists, and it is made of fractions. Variables are eliminated one at a time, which turns
"some plan costs at most z" into finitely many inequalities on z.
-/
namespace EqTransport

section Elimination
variable {ι : Type}

/-- The inequality `lsum vs (c * x) + e * z <= d`, for unknowns `x` and a level `z`. -/
structure Bound (ι : Type) where
  c : ι → Rat
  e : Rat
  d : Rat

def Bound.Holds (vs : List ι) (k : Bound ι) (x : ι → Rat) (z : Rat) : Prop :=
  lsum vs (fun i => k.c i * x i) + k.e * z ≤ k.d

/-- Removing one unknown. -/
theorem eliminate_one [DecidableEq ι] (v : ι) (vs : List ι) (hv : v ∉ vs) (L : List (Bound ι)) :
    ∃ M : List (Bound ι), ∀ z, (∃ x, ∀ k ∈ M, k.Holds vs x z) ↔ ∃ x, ∀ k ∈ L, k.Holds (v :: vs) x z := by
  let up := L.filter fun k => 0 < k.c v
  let down := L.filter fun k => k.c v < 0
  let flat := L.filter fun k => k.c v = 0
  let mix : Bound ι → Bound ι → Bound ι := fun p q =>
    ⟨fun i => p.c v * q.c i - q.c v * p.c i, p.c v * q.e - q.c v * p.e, p.c v * q.d - q.c v * p.d⟩
  refine ⟨flat ++ up.flatMap fun p => down.map fun q => mix p q, fun z => ⟨?_, ?_⟩⟩
  · rintro ⟨x, hx⟩
    let r : Bound ι → Rat := fun k => (k.d - (lsum vs (fun i => k.c i * x i) + k.e * z)) / k.c v
    obtain ⟨t, h1, h2⟩ := exists_between down up r r (by
      intro q hq p hp
      have h := hx (mix p q) (List.mem_append.2 (.inr (List.mem_flatMap.2 ⟨p, hp, List.mem_map.2 ⟨q, hq, rfl⟩⟩)))
      simp only [up, down, List.mem_filter, decide_eq_true_eq] at hp hq
      unfold Bound.Holds at h
      simp only [mix] at h
      rw [show (fun i => (p.c v * q.c i - q.c v * p.c i) * x i) =
        fun i => p.c v * (q.c i * x i) - q.c v * (p.c i * x i) from by funext i; grind,
        lsum_sub, mul_lsum, mul_lsum] at h
      simp only [r]
      generalize lsum vs (fun i => p.c i * x i) = P at *
      generalize lsum vs (fun i => q.c i * x i) = Q at *
      rw [le_div_iff hp.2]
      have h3 : 0 < -q.c v := by grind
      have h4 : (q.d - (Q + q.e * z)) / q.c v = ((Q + q.e * z) - q.d) / (-q.c v) := by grind
      rw [h4]
      refine Rat.le_of_mul_le_mul_right ?_ h3
      have h5 := div_mul_self (a := (Q + q.e * z) - q.d) h3
      generalize ((Q + q.e * z) - q.d) / (-q.c v) = y at *
      have h6 : y * p.c v * -q.c v = (y * -q.c v) * p.c v := by grind
      rw [h6, h5]; grind)
    refine ⟨fun i => if i = v then t else x i, fun k hk => ?_⟩
    have hs : lsum vs (fun i => k.c i * if i = v then t else x i) = lsum vs fun i => k.c i * x i :=
      lsum_congr fun i hi => by rw [ite_eq_right fun e : i = v => hv (e ▸ hi)]
    unfold Bound.Holds
    rw [lsum_cons, hs]
    simp only [ite_true]
    rcases Std.lt_trichotomy (k.c v) 0 with h | h | h
    · have h3 := h1 k (by simp [down, hk, h])
      simp only [r] at h3
      have h4 : (k.d - (lsum vs (fun i => k.c i * x i) + k.e * z)) / k.c v =
        ((lsum vs (fun i => k.c i * x i) + k.e * z) - k.d) / (-k.c v) := by grind
      rw [h4, div_le_iff (by grind)] at h3
      grind
    · have h3 := hx k (List.mem_append.2 (.inl (by simp [flat, hk, h])))
      unfold Bound.Holds at h3
      rw [h]; grind
    · have h3 := h2 k (by simp [up, hk, h])
      simp only [r] at h3
      rw [le_div_iff h] at h3
      grind
  · rintro ⟨x, hx⟩
    refine ⟨x, fun k hk => ?_⟩
    rcases List.mem_append.1 hk with hk | hk
    · simp only [flat, List.mem_filter, decide_eq_true_eq] at hk
      have := hx k hk.1
      unfold Bound.Holds at this ⊢
      rw [lsum_cons, hk.2] at this; grind
    · obtain ⟨p, hp, hk⟩ := List.mem_flatMap.1 hk
      obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hk
      simp only [up, down, List.mem_filter, decide_eq_true_eq] at hp hq
      have h1 := hx p hp.1
      have h2 := hx q hq.1
      unfold Bound.Holds at h1 h2 ⊢
      rw [lsum_cons] at h1 h2
      simp only [mix]
      rw [show (fun i => (p.c v * q.c i - q.c v * p.c i) * x i) =
        fun i => p.c v * (q.c i * x i) - q.c v * (p.c i * x i) from by funext i; grind,
        lsum_sub, mul_lsum, mul_lsum]
      have h3 := mul_le_left h1 (show 0 ≤ -q.c v by grind)
      have h4 := mul_le_left h2 (Rat.le_of_lt hp.2)
      grind

/-- Removing all unknowns leaves finitely many inequalities on the level. -/
theorem eliminate_all [DecidableEq ι] (vs : List ι) (hv : vs.Nodup) : ∀ L : List (Bound ι),
    ∃ M : List (Rat × Rat), ∀ z, (∀ k ∈ M, k.1 * z ≤ k.2) ↔ ∃ x, ∀ k ∈ L, k.Holds vs x z := by
  induction vs with
  | nil =>
    intro L
    refine ⟨L.map fun k => (k.e, k.d), fun z => ⟨fun h => ⟨fun _ => 0, fun k hk => ?_⟩, ?_⟩⟩
    · have := h (k.e, k.d) (List.mem_map.2 ⟨k, hk, rfl⟩)
      unfold Bound.Holds; rw [lsum_nil]; grind
    · rintro ⟨x, hx⟩ k hk
      obtain ⟨k', hk', rfl⟩ := List.mem_map.1 hk
      have := hx k' hk'
      unfold Bound.Holds at this; rw [lsum_nil] at this; grind
  | cons v vs ih =>
    intro L
    obtain ⟨h1, h2⟩ := List.nodup_cons.1 hv
    obtain ⟨M, hM⟩ := eliminate_one v vs h1 L
    obtain ⟨N, hN⟩ := ih h2 M
    exact ⟨N, fun z => (hN z).trans (hM z)⟩

/-- A nonempty set of levels that is bounded below and cut out by finitely many inequalities has a
least element. -/
theorem least_level (M : List (Rat × Rat)) {z0 B : Rat} (h0 : ∀ k ∈ M, k.1 * z0 ≤ k.2)
    (hB : ∀ z, (∀ k ∈ M, k.1 * z ≤ k.2) → B ≤ z) :
    ∃ z, (∀ k ∈ M, k.1 * z ≤ k.2) ∧ ∀ y, (∀ k ∈ M, k.1 * y ≤ k.2) → z ≤ y := by
  let N := M.filter fun k => k.1 < 0
  have down : ∀ y z : Rat, z ≤ y → (∀ k ∈ M, k.1 * y ≤ k.2) → (∀ k ∈ N, k.1 * z ≤ k.2) →
      ∀ k ∈ M, k.1 * z ≤ k.2 := by
    intro y z hzy hy hz k hk
    by_cases h : k.1 < 0
    · exact hz k (by simp [N, hk, h])
    · have := mul_le_left hzy (show 0 ≤ k.1 by grind)
      have := hy k hk
      grind
  by_cases hN : N = []
  · have hz : min (B - 1) z0 ≤ z0 := by grind
    have := hB (min (B - 1) z0) (down z0 _ hz h0 (by rw [hN]; simp))
    grind
  · obtain ⟨k, hk, h1⟩ := exists_max N hN fun k => k.2 / k.1
    have key : ∀ q ∈ N, ∀ z : Rat, q.1 * z ≤ q.2 ↔ q.2 / q.1 ≤ z := by
      intro q hq z
      simp only [N, List.mem_filter, decide_eq_true_eq] at hq
      have : q.2 / q.1 = -q.2 / -q.1 := by grind
      rw [this, div_le_iff (by grind)]; grind
    have hlow : ∀ y, (∀ k ∈ M, k.1 * y ≤ k.2) → k.2 / k.1 ≤ y := fun y hy =>
      (key k hk y).1 (hy k (List.mem_filter.1 hk).1)
    exact ⟨_, down z0 _ (hlow z0 h0) h0 fun q hq => (key q hq _).2 (h1 q hq), hlow⟩

end Elimination

/-! ### Cheapest plans -/

section Cheapest
variable {m n : Nat}

theorem lsum_flatMap {α β : Type} (l : List α) (g : α → List β) (f : β → Rat) :
    lsum (l.flatMap g) f = lsum l fun a => lsum (g a) f := by
  induction l with
  | nil => rfl
  | cons a l ih => rw [List.flatMap_cons, lsum_append, lsum_cons, ih]

theorem lsum_finRange {k : Nat} (f : Fin k → Rat) : lsum (List.finRange k) f = sum f := by
  induction k with
  | zero => rfl
  | succ k ih => rw [List.finRange_succ, lsum_cons, lsum_map, ih]; rfl

theorem lsum_pairs (f : Fin m × Fin n → Rat) :
    lsum (pairs m n) f = sum fun i => sum fun j => f (i, j) := by
  unfold pairs
  rw [lsum_flatMap, lsum_finRange]
  exact sum_congr fun i => by rw [lsum_map, lsum_finRange]

theorem nodup_pairs : (pairs m n).Nodup := by
  unfold pairs
  refine List.pairwise_flatMap.2 ⟨fun i _ => ?_, ?_⟩
  · exact List.Pairwise.map _ (fun a b h e => h (Prod.mk.inj e).2) (List.nodup_finRange n)
  · refine List.Pairwise.imp ?_ (List.nodup_finRange m)
    intro i k hik x hx y hy e
    obtain ⟨j, -, rfl⟩ := List.mem_map.1 hx
    obtain ⟨j', -, rfl⟩ := List.mem_map.1 hy
    exact hik (Prod.mk.inj e).1

/-- The inequalities that say: `x` is a plan of cost at most `z`. -/
def planBounds (c : Grid m n) (a : Vec m) (b : Vec n) : List (Bound (Fin m × Fin n)) :=
  ((pairs m n).map fun y => ⟨fun x => if x = y then -1 else 0, 0, 0⟩) ++
  ((List.finRange m).map fun i => ⟨fun x => if x.1 = i then 1 else 0, 0, a i⟩) ++
  ((List.finRange m).map fun i => ⟨fun x => if x.1 = i then -1 else 0, 0, -a i⟩) ++
  ((List.finRange n).map fun j => ⟨fun x => if x.2 = j then 1 else 0, 0, b j⟩) ++
  ((List.finRange n).map fun j => ⟨fun x => if x.2 = j then -1 else 0, 0, -b j⟩) ++
  [⟨fun x => c x.1 x.2, -1, 0⟩]

theorem row_sum (p : Grid m n) (e : Rat) (i : Fin m) :
    lsum (pairs m n) (fun x => (if x.1 = i then e else 0) * p x.1 x.2) = e * sum (p i) := by
  rw [lsum_pairs, ← sum_ite_eq i fun k => e * sum (p k)]
  refine sum_congr fun k => ?_
  by_cases h : k = i
  · simp only [h, ite_true, mul_sum]
  · simp only [h, ite_false]
    exact (sum_congr fun j => Rat.zero_mul _).trans sum_zero

theorem col_sum (p : Grid m n) (e : Rat) (j : Fin n) :
    lsum (pairs m n) (fun x => (if x.2 = j then e else 0) * p x.1 x.2) = e * sum fun i => p i j := by
  rw [lsum_pairs, ← mul_sum]
  refine sum_congr fun i => ?_
  rw [← sum_ite_eq j fun k => e * p i k]
  exact sum_congr fun k => by by_cases h : k = j <;> simp [h]

theorem entry_sum (p : Grid m n) (y : Fin m × Fin n) :
    lsum (pairs m n) (fun x => (if x = y then -1 else 0) * p x.1 x.2) = -p y.1 y.2 := by
  rw [lsum_pairs, ← sum_ite_eq y.1 fun i => -p i y.2]
  refine sum_congr fun i => ?_
  by_cases h : i = y.1
  · rw [ite_eq_left h, ← sum_ite_eq y.2 fun j => -p i j]
    refine sum_congr fun j => ?_
    by_cases h' : j = y.2
    · have : (i, j) = y := by rw [h, h']
      rw [ite_eq_left this, ite_eq_left h']; grind
    · have : (i, j) ≠ y := fun e => h' (congrArg Prod.snd e)
      rw [ite_eq_right this, ite_eq_right h']; grind
  · rw [ite_eq_right h]
    refine (sum_congr fun j => ?_).trans sum_zero
    have : (i, j) ≠ y := fun e => h (congrArg Prod.fst e)
    rw [ite_eq_right this]; exact Rat.zero_mul _

theorem planBounds_iff (c p : Grid m n) (a : Vec m) (b : Vec n) (z : Rat) :
    (∀ k ∈ planBounds c a b, k.Holds (pairs m n) (fun x => p x.1 x.2) z) ↔
      IsPlan a b p ∧ cost c p ≤ z := by
  have hc : lsum (pairs m n) (fun x => c x.1 x.2 * p x.1 x.2) = cost c p := lsum_pairs _
  constructor
  · intro h
    simp only [planBounds, List.mem_append] at h
    refine ⟨⟨fun i j => ?_, fun i => ?_, fun j => ?_⟩, ?_⟩
    · have := h _ (.inl (.inl (.inl (.inl (.inl (List.mem_map.2 ⟨(i, j), mem_pairs _, rfl⟩))))))
      unfold Bound.Holds at this; simp only [entry_sum] at this; grind
    · have h1 := h _ (.inl (.inl (.inl (.inl (.inr (List.mem_map.2 ⟨i, List.mem_finRange i, rfl⟩))))))
      have h2 := h _ (.inl (.inl (.inl (.inr (List.mem_map.2 ⟨i, List.mem_finRange i, rfl⟩)))))
      unfold Bound.Holds at h1 h2; rw [row_sum] at h1 h2; grind
    · have h1 := h _ (.inl (.inl (.inr (List.mem_map.2 ⟨j, List.mem_finRange j, rfl⟩))))
      have h2 := h _ (.inl (.inr (List.mem_map.2 ⟨j, List.mem_finRange j, rfl⟩)))
      unfold Bound.Holds at h1 h2; rw [col_sum] at h1 h2; grind
    · have := h _ (.inr (List.mem_singleton.2 rfl))
      unfold Bound.Holds at this; rw [hc] at this; grind
  · rintro ⟨hp, hz⟩ k hk
    simp only [planBounds, List.mem_append] at hk
    unfold Bound.Holds
    rcases hk with ((((hk | hk) | hk) | hk) | hk) | hk
    · obtain ⟨y, -, rfl⟩ := List.mem_map.1 hk
      rw [entry_sum]; have := hp.nonneg y.1 y.2; grind
    · obtain ⟨i, -, rfl⟩ := List.mem_map.1 hk
      rw [row_sum, hp.row i]; grind
    · obtain ⟨i, -, rfl⟩ := List.mem_map.1 hk
      rw [row_sum, hp.row i]; grind
    · obtain ⟨j, -, rfl⟩ := List.mem_map.1 hk
      rw [col_sum, hp.col j]; grind
    · obtain ⟨j, -, rfl⟩ := List.mem_map.1 hk
      rw [col_sum, hp.col j]; grind
    · rw [List.mem_singleton.1 hk]
      simp only; rw [hc]; grind

/-- Any cost table admits prices, so costs of plans are bounded below. -/
theorem exists_dual (c : Grid m n) : ∃ u v, Dual c u v := by
  have : ∀ i, ∃ y, ∀ j, y ≤ c i j := by
    intro i
    by_cases hn : 0 < n
    · obtain ⟨j, -, h⟩ := exists_min _ (finRange_ne_nil hn) (c i)
      exact ⟨c i j, fun k => h k (List.mem_finRange k)⟩
    · exact ⟨0, fun j => absurd j.pos hn⟩
  exact ⟨fun i => Classical.choose (this i), fun _ => 0, fun i j => by
    have := Classical.choose_spec (this i) j; grind⟩

/-- **A cheapest plan exists**, as a table of fractions, as soon as any plan exists. -/
theorem exists_optimal (c : Grid m n) {a : Vec m} {b : Vec n} {p : Grid m n} (hp : IsPlan a b p) :
    ∃ q, Optimal c a b q := by
  obtain ⟨M, hM⟩ := eliminate_all (pairs m n) nodup_pairs (planBounds c a b)
  have hM' : ∀ z, (∀ k ∈ M, k.1 * z ≤ k.2) ↔ ∃ q, IsPlan a b q ∧ cost c q ≤ z := by
    intro z
    rw [hM]
    constructor
    · rintro ⟨x, hx⟩
      exact ⟨fun i j => x (i, j), (planBounds_iff c _ a b z).1 hx⟩
    · rintro ⟨q, hq⟩
      exact ⟨fun x => q x.1 x.2, (planBounds_iff c q a b z).2 hq⟩
  obtain ⟨u, v, hd⟩ := exists_dual c
  obtain ⟨z, hz, hmin⟩ := least_level M ((hM' (cost c p)).2 ⟨p, hp, Rat.le_refl⟩)
    (B := worth a b u v) (fun z hz => by
      obtain ⟨q, hq, h⟩ := (hM' z).1 hz
      exact Rat.le_trans (weak_duality hq hd) h)
  obtain ⟨q, hq, h⟩ := (hM' z).1 hz
  refine ⟨q, hq, fun r hr => Rat.le_trans h (hmin _ ((hM' _).2 ⟨r, hr, Rat.le_refl⟩))⟩

/-- **Strong duality.** The least cost and the greatest value of prices are both attained and equal. -/
theorem strong_duality (c : Grid m n) {a : Vec m} {b : Vec n} {p : Grid m n} (hp : IsPlan a b p) :
    ∃ q u v, IsPlan a b q ∧ Dual c u v ∧ cost c q = worth a b u v ∧
      (∀ r, IsPlan a b r → cost c q ≤ cost c r) ∧ ∀ u' v', Dual c u' v' → worth a b u' v' ≤ worth a b u v := by
  obtain ⟨q, hq⟩ := exists_optimal c hp
  obtain ⟨u, v, hd, ht⟩ := prices_of_monotone hq.monotone
  have e := (slackness hq.1 hd).2 ht
  exact ⟨q, u, v, hq.1, hd, e, hq.2, fun u' v' hd' => by rw [← e]; exact weak_duality hq.1 hd'⟩

/-- Marginals have a plan iff they are nonnegative and carry the same total mass. -/
theorem plan_exists_iff {a : Vec m} {b : Vec n} :
    (∃ p, IsPlan a b p) ↔ (∀ i, 0 ≤ a i) ∧ (∀ j, 0 ≤ b j) ∧ sum a = sum b := by
  constructor
  · rintro ⟨p, hp⟩
    refine ⟨fun i => hp.row i ▸ sum_nonneg (hp.nonneg i),
      fun j => hp.col j ▸ sum_nonneg fun i => hp.nonneg i j, ?_⟩
    rw [← sum_congr hp.row, ← sum_congr hp.col, sum_comm]
  · rintro ⟨ha, hb, h⟩
    by_cases h0 : sum b = 0
    · have h1 := sum_eq_zero hb h0
      have h2 := sum_eq_zero ha (h.trans h0)
      exact ⟨fun _ _ => 0, fun _ _ => Rat.le_refl, fun i => by rw [sum_zero, h2 i],
        fun j => by rw [sum_zero, h1 j]⟩
    · have hpos : 0 < sum b := by have := sum_nonneg hb; grind
      refine ⟨fun i j => a i / sum b * b j, fun i j => Rat.mul_nonneg (div_nonneg (ha i) hpos) (hb j),
        fun i => by rw [mul_sum]; exact div_mul_self hpos, fun j => ?_⟩
      rw [sum_mul]
      have : sum (fun i => a i / sum b) = 1 := by
        rw [show (fun i => a i / sum b) = fun i => (1 / sum b) * a i from by funext i; grind, mul_sum, h]
        grind
      rw [this]; grind

end Cheapest

end EqTransport
