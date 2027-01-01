import ZonotopeRankCliff.Auerbach
/-
Exact attainment of `τ i = min { h_G(u) : u k-sparse, u i = 1 }` over an ordered field, by
Fourier–Motzkin elimination on finitely many affine forms. No compactness and no choice.
-/
universe u v
namespace ZRC
section
variable {K : Type u} [OField K]

/-- Maximum of `v` over the members of a list that satisfy `P`. -/
theorem maxOn {ι : Type v} (P : ι → Prop) (hP : ∀ i, P i ∨ ¬ P i) (v : ι → K) : ∀ L : List ι,
    (∃ i, i ∈ L ∧ P i ∧ ∀ j, j ∈ L → P j → v j ≤ v i) ∨ (∀ j, j ∈ L → ¬ P j)
  | [] => .inr (fun _ h => nomatch h)
  | a :: L => by
    rcases maxOn P hP v L with ⟨i, hi, hPi, h⟩ | h
    · rcases hP a with q | q
      · rcases OField.le_total (v a) (v i) with q' | q'
        · refine .inl ⟨i, List.mem_cons_of_mem _ hi, hPi, fun j hj hPj => ?_⟩
          rcases List.mem_cons.1 hj with e | e
          · rw [e]; exact q'
          · exact h j e hPj
        · refine .inl ⟨a, List.mem_cons_self, q, fun j hj hPj => ?_⟩
          rcases List.mem_cons.1 hj with e | e
          · rw [e]; exact le_rfl'
          · exact le_tr (h j e hPj) q'
      · refine .inl ⟨i, List.mem_cons_of_mem _ hi, hPi, fun j hj hPj => ?_⟩
        rcases List.mem_cons.1 hj with e | e
        · rw [e] at hPj; exact absurd hPj q
        · exact h j e hPj
    · rcases hP a with q | q
      · refine .inl ⟨a, List.mem_cons_self, q, fun j hj hPj => ?_⟩
        rcases List.mem_cons.1 hj with e | e
        · rw [e]; exact le_rfl'
        · exact absurd hPj (h j e)
      · refine .inr (fun j hj => ?_)
        rcases List.mem_cons.1 hj with e | e
        · rw [e]; exact q
        · exact h j e

/-- One-dimensional Helly: finitely many lower and upper bounds that are pairwise compatible have
a common point. -/
theorem between {ι : Type v} (L : List ι) (P R : ι → Prop) (hP : ∀ i, P i ∨ ¬ P i)
    (hR : ∀ i, R i ∨ ¬ R i) (lo hi : ι → K)
    (h : ∀ i, i ∈ L → ∀ j, j ∈ L → P i → R j → lo i ≤ hi j) :
    ∃ y, (∀ i, i ∈ L → P i → lo i ≤ y) ∧ (∀ j, j ∈ L → R j → y ≤ hi j) := by
  rcases maxOn P hP lo L with ⟨i, hi', hPi, h1⟩ | h1
  · exact ⟨lo i, h1, fun j hj hRj => h i hi' j hj hPi hRj⟩
  · rcases maxOn R hR (fun i => -hi i) L with ⟨j, _, _, h2⟩ | h2
    · refine ⟨hi j, fun i hi' hPi => absurd hPi (h1 i hi'), fun l hl hRl => ?_⟩
      exact le_by (sub_nn (h2 l hl hRl)) (ring_eq [hi l, hi j])
    · exact ⟨0, fun i hi' hPi => absurd hPi (h1 i hi'), fun j hj hRj => absurd hRj (h2 j hj)⟩

/-- Affine form `Σ_{j<n} q j x j + p`, stored as `(q, p)`. -/
def ev (n : Nat) (f : (Nat → K) × K) (x : Nat → K) : K := S n (fun j => f.1 j * x j) + f.2

/-- Set coordinate `n` to `y`. -/
def ext (n : Nat) (x : Nat → K) (y : K) (j : Nat) : K := if j = n then y else x j

theorem ev_ext (n : Nat) (f : (Nat → K) × K) (x : Nat → K) (y : K) :
    ev (n + 1) f (ext n x y) = ev n f x + f.1 n * y := by
  show S n (fun j => f.1 j * ext n x y j) + f.1 n * ext n x y n + f.2 = S n (fun j => f.1 j * x j) + f.2 + _
  have e1 : S n (fun j => f.1 j * ext n x y j) = S n (fun j => f.1 j * x j) :=
    S_congr (fun j hj => by unfold ext; rw [ite_eq_right (by omega)])
  have e2 : ext n x y n = y := ite_eq_left rfl
  rw [e1, e2]; exact ring_eq [S n (fun j => f.1 j * x j), f.1 n, y, f.2]

/-- Convex combination that cancels coordinate `n`. -/
def comb (n : Nat) (f g : (Nat → K) × K) : (Nat → K) × K :=
  let z := OField.inv (g.1 n - f.1 n)
  (fun j => z * (g.1 n * f.1 j - f.1 n * g.1 j), z * (g.1 n * f.2 - f.1 n * g.2))

theorem ev_comb (n : Nat) (f g : (Nat → K) × K) (x : Nat → K) :
    ev n (comb n f g) x =
      OField.inv (g.1 n - f.1 n) * (g.1 n * ev n f x - f.1 n * ev n g x) := by
  show S n (fun j => OField.inv (g.1 n - f.1 n) * (g.1 n * f.1 j - f.1 n * g.1 j) * x j) +
    OField.inv (g.1 n - f.1 n) * (g.1 n * f.2 - f.1 n * g.2) =
    OField.inv (g.1 n - f.1 n) * (g.1 n * (S n (fun j => f.1 j * x j) + f.2) -
      f.1 n * (S n (fun j => g.1 j * x j) + g.2))
  generalize OField.inv (g.1 n - f.1 n) = z
  have e : S n (fun j => z * (g.1 n * f.1 j - f.1 n * g.1 j) * x j) =
      z * (g.1 n * S n (fun j => f.1 j * x j) - f.1 n * S n (fun j => g.1 j * x j)) := by
    rw [← S_mul, ← S_mul, ← S_sub, ← S_mul]
    exact S_congr (fun j _ => ring_eq [z, g.1 n, f.1 j, f.1 n, g.1 j, x j])
  rw [e]
  exact ring_eq [z, g.1 n, f.1 n, S n (fun j => f.1 j * x j), S n (fun j => g.1 j * x j), f.2, g.2]

/-- Fourier–Motzkin elimination of the last coordinate from a system `ev f ≤ t`. -/
def elim (n : Nat) (L : List ((Nat → K) × K)) : List ((Nat → K) × K) :=
  L.flatMap (fun f => if f.1 n = 0 then [f] else
    L.flatMap (fun g => if f.1 n < 0 ∧ 0 < g.1 n then [comb n f g] else []))

theorem elim_iff (n : Nat) (L : List ((Nat → K) × K)) (x : Nat → K) (t : K) :
    (∃ y, ∀ f, f ∈ L → ev (n + 1) f (ext n x y) ≤ t) ↔ ∀ f, f ∈ elim n L → ev n f x ≤ t := by
  constructor
  · rintro ⟨y, hy⟩ h hh
    obtain ⟨f, hf, hh⟩ := List.mem_flatMap.1 hh
    have h1 := hy f hf
    rw [ev_ext] at h1
    split at hh
    · rename_i q
      rw [List.mem_singleton.1 hh]
      rw [q] at h1; exact le_tr (le_eq (ring_eq [ev n f x, y])) h1
    · obtain ⟨g, hg, hh⟩ := List.mem_flatMap.1 hh
      have h2 := hy g hg
      rw [ev_ext] at h2
      split at hh
      · rename_i q
        rw [List.mem_singleton.1 hh, ev_comb]
        have hz : 0 < g.1 n - f.1 n := lt_by (pos_add_nn q.2 (le_of_lt' (sub_pos' q.1)))
          (ring_eq [g.1 n, f.1 n])
        have h3 := nn_add (nn_mul (le_of_lt' q.2) (sub_nn h1)) (nn_mul (le_of_lt' (sub_pos' q.1)) (sub_nn h2))
        refine le_of_mul_le hz ?_
        have hi := mul_inv' (ne_of_lt' hz)
        generalize OField.inv (g.1 n - f.1 n) = z at hi
        generalize ev n f x = F at *
        generalize ev n g x = G at *
        have e : (g.1 n - f.1 n) * (z * (g.1 n * F - f.1 n * G)) = g.1 n * F - f.1 n * G :=
          lc1 [g.1 n, f.1 n, z, F, G] (g.1 n * F - f.1 n * G) hi
        rw [e]
        exact le_by h3 (ring_eq [g.1 n, f.1 n, F, G, t, y])
      · exact nomatch hh
  · intro h
    obtain ⟨y, hy1, hy2⟩ := between L (fun f => f.1 n < 0) (fun f => 0 < f.1 n)
      (fun _ => Decidable.em _) (fun _ => Decidable.em _)
      (fun f => (t - ev n f x) * OField.inv (f.1 n)) (fun f => (t - ev n f x) * OField.inv (f.1 n))
      (by
        intro f hf g hg hf0 hg0
        have hz : 0 < g.1 n - f.1 n := lt_by (pos_add_nn hg0 (le_of_lt' (sub_pos' hf0)))
          (ring_eq [g.1 n, f.1 n])
        have h1 := h (comb n f g) (List.mem_flatMap.2 ⟨f, hf, by
          rw [ite_eq_right (fun e => ne_of_lt' hf0 e.symm)]
          exact List.mem_flatMap.2 ⟨g, hg, by rw [ite_eq_left ⟨hf0, hg0⟩]; exact List.mem_singleton.2 rfl⟩⟩)
        rw [ev_comb] at h1
        have h1 := mul_le_l (le_of_lt' hz) h1
        have hi := mul_inv' (ne_of_lt' hz)
        have hfi := mul_inv' (fun e => ne_of_lt' hf0 e.symm : f.1 n ≠ 0)
        have hgi := mul_inv' (ne_of_lt' hg0)
        have hfn : 0 < 0 - f.1 n := sub_pos' hf0
        generalize OField.inv (g.1 n - f.1 n) = z at *
        generalize OField.inv (f.1 n) = zf at *
        generalize OField.inv (g.1 n) = zg at *
        generalize ev n f x = F at *
        generalize ev n g x = G at *
        generalize f.1 n = a at *
        generalize g.1 n = b at *
        have e : (b - a) * (z * (b * F - a * G)) = b * F - a * G := lc1 [a, b, z, F, G] (b * F - a * G) hi
        rw [e] at h1
        refine le_of_mul_le (pos_mul hg0 hfn) (le_by (sub_nn h1) ?_)
        exact lc2 [a, b, zf, zg, F, G, t] ((0 - a) * (t - G)) hgi (b * (t - F)) hfi)
    refine ⟨y, fun f hf => ?_⟩
    rw [ev_ext]
    rcases Decidable.em (f.1 n = 0) with q | q
    · have h1 := h f (List.mem_flatMap.2 ⟨f, hf, by rw [ite_eq_left q]; exact List.mem_singleton.2 rfl⟩)
      rw [q]; exact le_tr (le_eq (ring_eq [ev n f x, y])) h1
    · have hi := mul_inv' q
      rcases Decidable.em (0 < f.1 n) with q' | q'
      · have h1 := mul_le_l (le_of_lt' q') (hy2 f hf q')
        refine le_by (sub_nn h1) ?_
        generalize OField.inv (f.1 n) = z at *
        exact lc1 [t, ev n f x, f.1 n, y, z] (-(t - ev n f x)) hi
      · have q2 : f.1 n < 0 := lt_of_le_ne (Decidable.not_not.1 q') (fun e => q e.symm)
        have h1 := mul_le_l (le_of_lt' (sub_pos' q2)) (hy1 f hf q2)
        refine le_by (sub_nn h1) ?_
        generalize OField.inv (f.1 n) = z at *
        exact lc1 [t, ev n f x, f.1 n, y, z] (-(t - ev n f x)) hi

theorem ev_congr {n : Nat} {f : (Nat → K) × K} {x y : Nat → K} (h : ∀ j, j < n → x j = y j) :
    ev n f x = ev n f y := by
  unfold ev; rw [S_congr (fun j hj => by rw [h j hj])]

/-- A maximum of finitely many affine forms that is bounded below by zero attains its minimum. -/
theorem lp_min : ∀ (n : Nat) (L : List ((Nat → K) × K)),
    (∀ x t, (∀ f, f ∈ L → ev n f x ≤ t) → 0 ≤ t) →
    ∃ x t, (∀ f, f ∈ L → ev n f x ≤ t) ∧ ∀ y s, (∀ f, f ∈ L → ev n f y ≤ s) → t ≤ s
  | 0, L, h => by
    rcases maxOn (fun _ => True) (fun _ => .inl trivial) (fun f : (Nat → K) × K => ev 0 f (fun _ => 0)) L
      with ⟨f, hf, _, h1⟩ | h1
    · exact ⟨fun _ => 0, _, fun g hg => h1 g hg trivial, fun y s hs => hs f hf⟩
    · have h2 := h (fun _ => 0) (-1) (fun f hf => absurd trivial (h1 f hf))
      exact absurd (le_by h2 (ring_eq []) : (1 : K) ≤ 0) OField.one_pos
  | n + 1, L, h => by
    obtain ⟨x, t, h1, h2⟩ := lp_min n (elim n L) (fun x t hx => by
      obtain ⟨y, hy⟩ := (elim_iff n L x t).2 hx
      exact h _ t hy)
    obtain ⟨y, hy⟩ := (elim_iff n L x t).2 h1
    refine ⟨ext n x y, t, hy, fun z s hs => h2 z s ((elim_iff n L z s).1 ⟨z n, fun f hf => ?_⟩)⟩
    refine le_tr (le_eq (ev_congr (fun j _ => ?_))) (hs f hf)
    unfold ext; split
    · rename_i e; rw [e]
    · rfl

/-- All boolean patterns of length `M`. -/
def pats : Nat → List (Nat → Bool)
  | 0 => [fun _ => false]
  | M + 1 => pats M ++ (pats M).map (fun s i => if i = M then true else s i)

theorem pats_false : ∀ (M : Nat) (s : Nat → Bool), s ∈ pats M → ∀ i, M ≤ i → s i = false
  | 0, s, hs, i, _ => by rw [List.mem_singleton.1 hs]
  | M + 1, s, hs, i, hi => by
    rcases List.mem_append.1 hs with h | h
    · exact pats_false M s h i (by omega)
    · obtain ⟨t, ht, e⟩ := List.mem_map.1 h
      rw [← e]
      show (if i = M then true else t i) = false
      rw [ite_eq_right (by omega)]; exact pats_false M t ht i (by omega)

theorem pats_all : ∀ (M : Nat) (s : Nat → Bool), ∃ t, t ∈ pats M ∧ ∀ i, i < M → t i = s i
  | 0, _ => ⟨_, List.mem_singleton.2 rfl, fun i hi => absurd hi (Nat.not_lt_zero i)⟩
  | M + 1, s => by
    obtain ⟨t, ht, h⟩ := pats_all M s
    cases q : s M with
    | false =>
      refine ⟨t, List.mem_append.2 (.inl ht), fun i hi => ?_⟩
      rcases Decidable.em (i = M) with e | e
      · rw [e, q]; exact pats_false M t ht M (Nat.le_refl M)
      · exact h i (by omega)
    | true =>
      refine ⟨_, List.mem_append.2 (.inr (List.mem_map.2 ⟨t, ht, rfl⟩)), fun i hi => ?_⟩
      show (if i = M then true else t i) = s i
      rcases Decidable.em (i = M) with e | e
      · rw [ite_eq_left e, e, q]
      · rw [ite_eq_right e]; exact h i (by omega)

theorem pair_congr {m : Nat} {e e' : Nat → Bool} {g : Nat → K} (h : ∀ c, c < m → e c = e' c) :
    pair m e g = pair m e' g := S_congr (fun c hc => by rw [h c hc])

/-- `Σ_c |a c + Σ_j x j B j c|` attains its minimum over all `x`. -/
theorem l1_min (n m : Nat) (a : Nat → K) (B : Nat → Nat → K) :
    ∃ x : Nat → K, ∀ y : Nat → K,
      S m (fun c => ab (a c + dot n x B c)) ≤ S m (fun c => ab (a c + dot n y B c)) := by
  let form : (Nat → Bool) → (Nat → K) × K := fun e => (fun j => pair m e (B j), pair m e a)
  have hform : ∀ e x, ev n (form e) x = pair m e (fun c => a c + dot n x B c) := by
    intro e x
    show S n (fun j => pair m e (B j) * x j) + pair m e a = _
    have e1 : pair m e (fun c => a c + dot n x B c) =
        pair m e a + S m (fun c => S n (fun j => bs (e c) * B j c * x j)) := by
      unfold pair; rw [← S_add]
      refine S_congr (fun c _ => ?_)
      have e2 : S n (fun j => bs (e c) * B j c * x j) = bs (e c) * dot n x B c := by
        unfold dot; rw [← S_mul]; exact S_congr (fun j _ => ring_eq [bs (e c), B j c, x j])
      rw [e2]; exact CSemi.mul_add _ _ _
    rw [e1, S_swap, CSemi.add_comm]
    congr 1
    exact S_congr (fun j _ => (S_mul_r _ _ _).symm)
  have key : ∀ x t, (∀ f, f ∈ (pats m).map form → ev n f x ≤ t) ↔
      S m (fun c => ab (a c + dot n x B c)) ≤ t := by
    intro x t
    constructor
    · intro h
      obtain ⟨e, he, h1⟩ := pats_all m (fun c => sg (a c + dot n x B c))
      have h2 := h _ (List.mem_map.2 ⟨e, he, rfl⟩)
      rw [hform, pair_congr h1, pair_sg] at h2; exact h2
    · intro h f hf
      obtain ⟨e, _, rfl⟩ := List.mem_map.1 hf
      rw [hform]; exact le_tr (pair_le _ _ _) h
  obtain ⟨x, t, h1, h2⟩ := lp_min n ((pats m).map form)
    (fun x t h => le_tr (S_nn (fun _ _ => ab_nn _)) ((key x t).1 h))
  exact ⟨x, fun y => le_tr ((key x t).1 h1) (h2 y _ ((key y _).2 le_rfl'))⟩

/-- Smallest value of a relation over a nonempty list. -/
theorem minRel {ι : Type v} {P : ι → K → Prop} : ∀ (a : ι) (L : List ι),
    (∀ s, s ∈ a :: L → ∃ v, P s v) →
    ∃ s v, s ∈ a :: L ∧ P s v ∧ ∀ s', s' ∈ a :: L → ∃ v', P s' v' ∧ v ≤ v'
  | a, [], h => by
    obtain ⟨v, hv⟩ := h a List.mem_cons_self
    refine ⟨a, v, List.mem_cons_self, hv, fun s' hs' => ⟨v, ?_, le_rfl'⟩⟩
    rw [List.mem_singleton.1 hs']; exact hv
  | a, b :: L, h => by
    obtain ⟨v, hv⟩ := h a List.mem_cons_self
    obtain ⟨s, w, hs, hw, h1⟩ := minRel b L (fun s hs => h s (List.mem_cons_of_mem _ hs))
    rcases OField.le_total v w with q | q
    · refine ⟨a, v, List.mem_cons_self, hv, fun s' hs' => ?_⟩
      rcases List.mem_cons.1 hs' with e | e
      · exact ⟨v, by rw [e]; exact hv, le_rfl'⟩
      · obtain ⟨v', hv', h2⟩ := h1 s' e
        exact ⟨v', hv', le_tr q h2⟩
    · refine ⟨s, w, List.mem_cons_of_mem _ hs, hw, fun s' hs' => ?_⟩
      rcases List.mem_cons.1 hs' with e | e
      · exact ⟨v, by rw [e]; exact hv, q⟩
      · exact h1 s' e

/-- Exact attainment of `τ i`: a `k`-sparse `u` with `u i = 1` such that every `k`-sparse `v`
satisfies `|v i| · h_G(u) ≤ h_G(v)`. -/
theorem tau_attained (d m k : Nat) (hk : 1 ≤ k) (G : Nat → Nat → K) {i : Nat} (hi : i < d) :
    ∃ u : Nat → K, Sparse d k u ∧ u i = 1 ∧
      ∀ v, Sparse d k v → ab (v i) * sup d m G u ≤ sup d m G v := by
  -- query with support in the mask `s ∪ {i}`, value 1 at `i`, value `x j` elsewhere
  let q : (Nat → Bool) → (Nat → K) → Nat → K := fun s x j => if j = i then 1 else if s j = true then x j else 0
  let only : Nat → Bool := fun j => decide (j = i)
  let fix : (Nat → Bool) → Nat → Bool := fun s => if cnt d s ≤ k ∧ s i = true then s else only
  have hsup : ∀ s x, sup d m G (q s x) = S m (fun c => ab (G i c + dot d x (fun j c =>
      if j = i then 0 else if s j = true then G j c else 0) c)) := by
    intro s x
    refine S_congr (fun c _ => congrArg ab ?_)
    rw [← S_single hi (G i c)]
    unfold dot
    rw [← S_add]
    refine S_congr (fun j _ => ?_)
    show (if j = i then 1 else if s j = true then x j else 0) * G j c =
      (if j = i then G i c else 0) + x j * (if j = i then 0 else if s j = true then G j c else 0)
    rcases Decidable.em (j = i) with h | h
    · rw [ite_eq_left h, ite_eq_left h, ite_eq_left h, h]; exact ring_eq [G i c, x i]
    · rw [ite_eq_right h, ite_eq_right h, ite_eq_right h]
      split
      · exact ring_eq [x j, G j c]
      · exact ring_eq [x j, G j c]
  have honly : cnt d only ≤ 1 := by
    have h1 : ∀ n, cnt n only = if i < n then 1 else 0 := by
      intro n
      induction n with
      | zero => rfl
      | succ n ih =>
        show cnt n only + (if decide (n = i) = true then 1 else 0) = _
        rw [ih]
        rcases Decidable.em (n = i) with h | h
        · rw [ite_eq_right (by omega), ite_eq_left (decide_eq_true h), ite_eq_left (by omega)]
        · rw [ite_eq_right (c := decide (n = i) = true) (fun e => h (of_decide_eq_true e))]
          rcases Decidable.em (i < n) with h' | h'
          · rw [ite_eq_left h', ite_eq_left (by omega)]
          · rw [ite_eq_right h', ite_eq_right (by omega)]
    rw [h1, ite_eq_left hi]; exact Nat.le_refl 1
  have hfix : ∀ s, cnt d (fix s) ≤ k ∧ fix s i = true := by
    intro s
    show cnt d (if cnt d s ≤ k ∧ s i = true then s else only) ≤ k ∧
      (if cnt d s ≤ k ∧ s i = true then s else only) i = true
    split
    · assumption
    · exact ⟨Nat.le_trans honly hk, decide_eq_true rfl⟩
  have hsparse : ∀ s x, Sparse d k (q (fix s) x) := by
    intro s x
    refine Nat.le_trans (cnt_mono (fun j _ hj => ?_)) (hfix s).1
    have hj : (if j = i then (1 : K) else if fix s j = true then x j else 0) ≠ 0 := of_decide_eq_true hj
    rcases Decidable.em (j = i) with h | h
    · rw [h]; exact (hfix s).2
    · rw [ite_eq_right h] at hj
      rcases Decidable.em (fix s j = true) with h' | h'
      · exact h'
      · rw [ite_eq_right h'] at hj; exact absurd rfl hj
  let P : (Nat → Bool) → K → Prop := fun s v =>
    ∃ x, v = sup d m G (q (fix s) x) ∧ ∀ y, sup d m G (q (fix s) x) ≤ sup d m G (q (fix s) y)
  have hP : ∀ s, ∃ v, P s v := by
    intro s
    obtain ⟨x, hx⟩ := l1_min d m (G i) (fun j c =>
      if j = i then 0 else if fix s j = true then G j c else 0)
    exact ⟨_, x, rfl, fun y => by rw [hsup, hsup]; exact hx y⟩
  obtain ⟨s0, L, hL⟩ : ∃ a L, pats d = a :: L := by
    cases h : pats d with
    | nil =>
      obtain ⟨t, ht, _⟩ := pats_all d (fun _ => false)
      rw [h] at ht; exact nomatch ht
    | cons a L => exact ⟨a, L, rfl⟩
  obtain ⟨s, v, _, ⟨x, hv, _⟩, hmin⟩ := minRel (P := P) s0 L (fun s _ => hP s)
  refine ⟨q (fix s) x, hsparse s x, ite_eq_left rfl, ?_⟩
  -- normalised queries first
  have hone : ∀ w, Sparse d k w → w i = 1 → sup d m G (q (fix s) x) ≤ sup d m G w := by
    intro w hw hwi
    obtain ⟨t, ht, h1⟩ := pats_all d (fun j => decide (w j ≠ 0))
    rw [hL] at ht
    obtain ⟨v', ⟨y, hv', hy⟩, h2⟩ := hmin t ht
    rw [hv, hv'] at h2
    refine le_tr h2 (le_tr (hy w) (le_eq (sup_congr (fun j hj c _ => ?_))))
    have hgood : cnt d t ≤ k ∧ t i = true :=
      ⟨Nat.le_trans (cnt_mono (fun j hj h => by rw [h1 j hj] at h; exact h)) hw, by
        rw [h1 i hi]; exact decide_eq_true (by rw [hwi]; exact one_ne)⟩
    have hft : fix t = t := ite_eq_left hgood
    have hqj : q (fix t) w j = w j := by
      show (if j = i then 1 else if fix t j = true then w j else 0) = w j
      rw [hft]
      rcases Decidable.em (j = i) with h | h
      · rw [ite_eq_left h, h, hwi]
      · rw [ite_eq_right h]
        rcases Decidable.em (w j = 0) with h' | h'
        · rw [h']; split <;> rfl
        · rw [ite_eq_left (by rw [h1 j hj]; exact decide_eq_true h')]
    rw [hqj]
  intro w hw
  rcases Decidable.em (w i = 0) with h | h
  · rw [h, ab_zero]
    exact le_tr (le_eq (ring_eq [sup d m G (q (fix s) x)])) (sup_nn _ _ _ _)
  · have hi := mul_inv' h
    have h1 := hone (fun j => OField.inv (w i) * w j)
      (Nat.le_trans (nnz_mono (fun j _ h2 h3 => h2 (by rw [h3]; exact ring_eq [OField.inv (w i)]))) hw)
      (by rw [CSemi.mul_comm]; exact hi)
    rw [sup_smul] at h1
    have h2 := mul_le_l (ab_nn (w i)) h1
    have h3 : ab (w i) * ab (OField.inv (w i)) = 1 := by rw [← ab_mul, hi, ab_one]
    refine le_tr h2 (le_eq ?_)
    exact lc1 [ab (w i), ab (OField.inv (w i)), sup d m G w] (sup d m G w) h3
end
end ZRC
