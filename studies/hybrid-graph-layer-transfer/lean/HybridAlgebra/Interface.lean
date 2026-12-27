import HybridAlgebra.Packing
/-
Interfaces between two parties: pigeonhole lower bounds from distinct rows and fooling sets, for
deterministic, zero-error stochastic and two-way interfaces.
-/
namespace HybridAlgebra

section
variable {U V B : Type}

/-- `r` inputs whose rows of `f` are pairwise different. -/
def DistinctRows (f : U → V → B) {r : Nat} (x : Fin r → U) : Prop :=
  ∀ i j, i ≠ j → ∃ v, f (x i) v ≠ f (x j) v

/-- A fooling set of size `r` for the value `b`. -/
structure Fooling (f : U → V → B) (b : B) {r : Nat} (x : Fin r → U) (y : Fin r → V) : Prop where
  diag : ∀ i, f (x i) (y i) = b
  cross : ∀ i j, i ≠ j → f (x i) (y j) ≠ b ∨ f (x j) (y i) ≠ b

theorem Fooling.distinctRows {f : U → V → B} {b : B} {r : Nat} {x : Fin r → U} {y : Fin r → V}
    (h : Fooling f b x y) : DistinctRows f x := by
  intro i j hij
  rcases h.cross i j hij with h1 | h1
  · exact ⟨y j, by rw [h.diag j]; exact h1⟩
  · exact ⟨y i, by rw [h.diag i]; exact Ne.symm h1⟩

/-- An identity submatrix is a fooling set for `true`. -/
theorem fooling_of_identity {f : U → V → Bool} {r : Nat} {x : Fin r → U} {y : Fin r → V}
    (h : ∀ i j, f (x i) (y j) = decide (i = j)) : Fooling f true x y :=
  ⟨fun i => by rw [h]; simp, fun i j hij => Or.inl (by rw [h]; simp [hij])⟩

/-! ### Deterministic interfaces -/

/-- **Pigeonhole bound.** With fewer messages than distinct rows, every encoder and decoder fail on
some input pair. -/
theorem interface_must_fail {f : U → V → B} {r M : Nat} {x : Fin r → U} (hx : DistinctRows f x)
    (hM : M < r) (enc : U → Fin M) (dec : Fin M → V → B) : ∃ i v, dec (enc (x i)) v ≠ f (x i) v := by
  obtain ⟨i, j, hij, e⟩ := pigeonhole hM fun i => enc (x i)
  obtain ⟨v, hv⟩ := hx i j hij
  by_cases h : dec (enc (x i)) v = f (x i) v
  · exact ⟨j, v, fun h' => hv (by rw [← h, ← h']; simp only [e])⟩
  · exact ⟨i, v, h⟩

/-- For a fooling set the failure happens on the grid of the set itself. -/
theorem fooling_must_fail {f : U → V → B} {b : B} {r M : Nat} {x : Fin r → U} {y : Fin r → V}
    (h : Fooling f b x y) (hM : M < r) (enc : U → Fin M) (dec : Fin M → V → B) :
    ∃ i j, dec (enc (x i)) (y j) ≠ f (x i) (y j) := by
  obtain ⟨i, j, hij, e⟩ := pigeonhole hM fun i => enc (x i)
  have e' : enc (x i) = enc (x j) := e
  apply Classical.byContradiction
  intro hn
  have ok : ∀ i j, dec (enc (x i)) (y j) = f (x i) (y j) := fun i j =>
    Classical.byContradiction fun hc => hn ⟨i, j, hc⟩
  rcases h.cross i j hij with h1 | h1
  · exact h1 (by rw [← ok, e', ok, h.diag])
  · exact h1 (by rw [← ok, ← e', ok, h.diag])

/-- An exact interface has at least as many messages as there are distinct rows. -/
theorem messages_ge {f : U → V → B} {r M : Nat} {x : Fin r → U} (hx : DistinctRows f x)
    {enc : U → Fin M} {dec : Fin M → V → B} (h : ∀ u v, dec (enc u) v = f u v) : r ≤ M := by
  apply Nat.not_lt.1
  intro hM
  obtain ⟨i, v, hv⟩ := interface_must_fail hx hM enc dec
  exact hv (h _ _)

/-! ### Stochastic interfaces -/

/-- Probability of a wrong answer on `(u, v)` when the message is drawn from `enc u` and the answer
from `dec m v`. -/
def errorProb {W : Type} [Enum W] (f : U → V → B) (enc : U → W → Rat) (dec : W → V → B → Rat) (u : U) (v : V) : Rat :=
  1 - sum fun m => enc u m * dec m v (f u v)

/-- Without error, a message that can occur for `u` answers as the row of `u`. -/
theorem errorProb_zero {W : Type} [Enum W] [Enum B] [DecidableEq B] {f : U → V → B} {enc : U → W → Rat}
    {dec : W → V → B → Rat} (he : ∀ u, IsDist (enc u)) (hd : ∀ m v, IsDist (dec m v)) {u : U} {v : V}
    (h : errorProb f enc dec u v ≤ 0) {m : W} (hm : 0 < enc u m) : dec m v (f u v) = 1 := by
  have hle : ∀ m, dec m v (f u v) ≤ 1 := fun m => by
    rw [← (hd m v).total]; exact le_sum (hd m v).nonneg _
  have h1 : (sum fun m => enc u m * (1 - dec m v (f u v))) = errorProb f enc dec u v := by
    have h2 : (sum fun m => enc u m * (1 - dec m v (f u v)))
        = sum (enc u) - sum fun m => enc u m * dec m v (f u v) := by
      rw [← sum_sub]; exact sum_congr fun m => by grind
    rw [h2, (he u).total]; rfl
  have h0 : ∀ m, 0 ≤ enc u m * (1 - dec m v (f u v)) := fun m =>
    Rat.mul_nonneg ((he u).nonneg m) (by have := hle m; grind)
  have h2 := le_sum h0 m
  rw [h1] at h2
  have h3 : enc u m * (1 - dec m v (f u v)) = 0 := Rat.le_antisymm (Rat.le_trans h2 h) (h0 m)
  rcases Rat.mul_eq_zero.1 h3 with h4 | h4 <;> grind

/-- **Zero-error stochastic interfaces obey the same bound.** With fewer messages than distinct rows,
some input pair has positive error probability, whatever randomness the two sides use. -/
theorem stochastic_must_fail [Enum B] [DecidableEq B] {f : U → V → B} {r M : Nat} {x : Fin r → U}
    (hx : DistinctRows f x) (hM : M < r) {enc : U → Fin M → Rat} {dec : Fin M → V → B → Rat}
    (he : ∀ u, IsDist (enc u)) (hd : ∀ m v, IsDist (dec m v)) :
    ∃ i v, 0 < errorProb f enc dec (x i) v := by
  apply Classical.byContradiction
  intro hn
  have hz : ∀ i v, errorProb f enc dec (x i) v ≤ 0 := fun i v =>
    Rat.not_lt.1 fun h => hn ⟨i, v, h⟩
  have hm : ∀ i, ∃ m, 0 < enc (x i) m := fun i =>
    exists_pos_of_sum_pos (by rw [show sum (enc (x i)) = 1 from (he _).total]; decide)
  obtain ⟨i, j, hij, e⟩ := pigeonhole hM fun i => Classical.choose (hm i)
  obtain ⟨v, hv⟩ := hx i j hij
  have h1 := errorProb_zero he hd (hz i v) (Classical.choose_spec (hm i))
  have h2 := errorProb_zero he hd (hz j v) (Classical.choose_spec (hm j))
  rw [← show Classical.choose (hm i) = Classical.choose (hm j) from e] at h2
  -- one distribution cannot put mass 1 on two answers
  have h3 := (hd (Classical.choose (hm i)) v).total
  have h4 : (sum fun b => if f (x i) v = b then dec (Classical.choose (hm i)) v b else 0) +
      (sum fun b => if f (x j) v = b then dec (Classical.choose (hm i)) v b else 0)
      ≤ sum (dec (Classical.choose (hm i)) v) := by
    rw [← sum_add]
    refine sum_le fun b => ?_
    have := (hd (Classical.choose (hm i)) v).nonneg b
    by_cases h5 : f (x i) v = b
    · have h6 : f (x j) v ≠ b := fun h => hv (h5.trans h.symm)
      simp only [h5, h6, ite_true, ite_false]; grind
    · simp only [h5, ite_false]; split <;> grind
  rw [sum_ite_eq, sum_ite_eq, h1, h2, h3] at h4
  exact absurd h4 (by decide +kernel)

/-- **A strictly contractive channel carries no exact bit.** If the message passes through `n`
independent uses of a channel with coefficient below 1, an exact answer cannot depend on the
sender's input at all. Repetition does not help. -/
theorem noisy_interface_is_blind {W : Type} [Enum W] {Q : W → W → Rat} (hQ : Stochastic Q)
    (hα : alpha Q < 1) {n : Nat} {f : U → V → B} (enc : U → Fin n → W) (dec : (Fin n → W) → V → B)
    (h : ∀ u v (o : Fin n → W), (∀ i, 0 < Q (enc u i) (o i)) → dec o v = f u v) (u u' : U) (v : V) :
    f u v = f u' v := by
  have hc := (alpha_lt_one_iff hQ).1 hα
  let o : Fin n → W := fun i => Classical.choose (hc (enc u i) (enc u' i))
  have ho : ∀ i, 0 < Q (enc u i) (o i) ∧ 0 < Q (enc u' i) (o i) := fun i =>
    Classical.choose_spec (hc (enc u i) (enc u' i))
  rw [← h u v o fun i => (ho i).1, ← h u' v o fun i => (ho i).2]

/-! ### Two-way interfaces -/

/-- A deterministic conversation: at each node one side sends a bit computed from its own input. -/
inductive Protocol (U V B : Type) where
  | leaf (b : B)
  | left (g : U → Bool) (p q : Protocol U V B)
  | right (g : V → Bool) (p q : Protocol U V B)

namespace Protocol

def eval : Protocol U V B → U → V → B
  | leaf b, _, _ => b
  | left g p q, u, v => if g u then p.eval u v else q.eval u v
  | right g p q, u, v => if g v then p.eval u v else q.eval u v

/-- Bits exchanged on `(u, v)`. -/
def transcript : Protocol U V B → U → V → List Bool
  | leaf _, _, _ => []
  | left g p q, u, v => if g u then true :: p.transcript u v else false :: q.transcript u v
  | right g p q, u, v => if g v then true :: p.transcript u v else false :: q.transcript u v

/-- All possible transcripts. -/
def scripts : Protocol U V B → List (List Bool)
  | leaf _ => [[]]
  | left _ p q => p.scripts.map (true :: ·) ++ q.scripts.map (false :: ·)
  | right _ p q => p.scripts.map (true :: ·) ++ q.scripts.map (false :: ·)

def leaves : Protocol U V B → Nat
  | leaf _ => 1
  | left _ p q => p.leaves + q.leaves
  | right _ p q => p.leaves + q.leaves

/-- Largest number of bits exchanged. -/
def depth : Protocol U V B → Nat
  | leaf _ => 0
  | left _ p q => max p.depth q.depth + 1
  | right _ p q => max p.depth q.depth + 1

theorem length_scripts (p : Protocol U V B) : p.scripts.length = p.leaves := by
  induction p with
  | leaf => rfl
  | left _ _ _ h1 h2 => simp [scripts, leaves, h1, h2]
  | right _ _ _ h1 h2 => simp [scripts, leaves, h1, h2]

theorem transcript_mem (p : Protocol U V B) (u : U) (v : V) : p.transcript u v ∈ p.scripts := by
  induction p with
  | leaf => simp [transcript, scripts]
  | left g _ _ h1 h2 => unfold transcript scripts; split <;> simp [h1, h2]
  | right g _ _ h1 h2 => unfold transcript scripts; split <;> simp [h1, h2]

theorem leaves_le (p : Protocol U V B) : p.leaves ≤ 2 ^ p.depth := by
  induction p with
  | leaf => exact Nat.le_refl _
  | left _ p q h1 h2 | right _ p q h1 h2 =>
    have h3 : 2 ^ p.depth ≤ 2 ^ max p.depth q.depth := Nat.pow_le_pow_right (by decide) (by omega)
    have h4 : 2 ^ q.depth ≤ 2 ^ max p.depth q.depth := Nat.pow_le_pow_right (by decide) (by omega)
    show p.leaves + q.leaves ≤ 2 ^ (max p.depth q.depth + 1)
    rw [Nat.pow_succ]; omega

/-- Inputs with a common transcript form a rectangle on which the answer is constant. -/
theorem rectangle (p : Protocol U V B) {u u' : U} {v v' : V}
    (h : p.transcript u v = p.transcript u' v') :
    p.transcript u v' = p.transcript u v ∧ p.eval u v' = p.eval u v := by
  induction p with
  | leaf => exact ⟨rfl, rfl⟩
  | left g p q h1 h2 =>
    unfold transcript at h
    unfold transcript eval
    by_cases hu : g u = true
    · by_cases hu' : g u' = true
      · simp only [hu, hu', ite_true, List.cons.injEq, true_and] at h ⊢; exact h1 h
      · simp [hu, hu'] at h
    · by_cases hu' : g u' = true
      · simp [hu, hu'] at h
      · simp only [hu, hu', ite_false, List.cons.injEq, true_and, Bool.false_eq_true] at h ⊢; exact h2 h
  | right g p q h1 h2 =>
    unfold transcript at h
    unfold transcript eval
    by_cases hv : g v = true
    · by_cases hv' : g v' = true
      · simp only [hv, hv', ite_true, List.cons.injEq, true_and] at h ⊢; exact h1 h
      · simp [hv, hv'] at h
    · by_cases hv' : g v' = true
      · simp [hv, hv'] at h
      · simp only [hv, hv', ite_false, List.cons.injEq, true_and, Bool.false_eq_true] at h ⊢; exact h2 h

/-- **Two-way bound.** Any exact conversation has at least as many transcripts as a fooling set has
elements, so its depth `d` satisfies `r ≤ 2^d`. -/
theorem fooling_bound {f : U → V → B} {b : B} {r : Nat} {x : Fin r → U} {y : Fin r → V}
    (h : Fooling f b x y) (p : Protocol U V B)
    (hp : ∀ i j, p.eval (x i) (y j) = f (x i) (y j)) : r ≤ p.leaves ∧ r ≤ 2 ^ p.depth := by
  have hnd : ((Enum.elems : List (Fin r)).map fun i => p.transcript (x i) (y i)).Nodup := by
    refine nodup_map (fun i j e => ?_) Enum.nodup
    apply Classical.byContradiction
    intro hij
    rcases h.cross i j hij with h1 | h1
    · exact h1 (by rw [← hp, (p.rectangle e).2, hp, h.diag])
    · exact h1 (by rw [← hp, (p.rectangle e.symm).2, hp, h.diag])
  have h1 := hnd.length_le_of_subset (l₂ := p.scripts) (by
    intro t ht
    obtain ⟨i, _, rfl⟩ := List.mem_map.1 ht
    exact p.transcript_mem _ _)
  rw [List.length_map, p.length_scripts] at h1
  have h2 : r ≤ p.leaves := Nat.le_trans (Nat.le_of_eq (card_fin r).symm) h1
  exact ⟨h2, Nat.le_trans h2 p.leaves_le⟩

end Protocol
end

/-! ### Equality -/

/-- Equality of `k`-bit strings. -/
def eqFn (k : Nat) (u v : BitVec k) : Bool := decide (u = v)

/-- All `2^k` strings, indexed. -/
def allBits (k : Nat) : Fin (2 ^ k) → BitVec k := BitVec.ofFin

theorem allBits_injective {k : Nat} {i j : Fin (2 ^ k)} (h : allBits k i = allBits k j) : i = j :=
  congrArg BitVec.toFin h

theorem eq_fooling (k : Nat) : Fooling (eqFn k) true (allBits k) (allBits k) :=
  fooling_of_identity fun i j => by
    unfold eqFn
    exact decide_eq_decide.2 ⟨allBits_injective, fun h => h ▸ rfl⟩

/-- **Equality.** Exact one-way comparison of `k`-bit strings needs exactly `2^k` messages; a two-way
conversation needs at least `k` bits. -/
theorem equality_bound (k : Nat) :
    (∀ M (enc : BitVec k → Fin M) (dec : Fin M → BitVec k → Bool),
      (∀ u v, dec (enc u) v = eqFn k u v) → 2 ^ k ≤ M) ∧
    (∃ (enc : BitVec k → Fin (2 ^ k)) (dec : Fin (2 ^ k) → BitVec k → Bool),
      ∀ u v, dec (enc u) v = eqFn k u v) ∧
    (∀ p : Protocol (BitVec k) (BitVec k) Bool, (∀ u v, p.eval u v = eqFn k u v) → k ≤ p.depth) :=
  ⟨fun _ _ _ h => messages_ge (eq_fooling k).distinctRows h,
   ⟨BitVec.toFin, fun m v => eqFn k (BitVec.ofFin m) v, fun _ _ => rfl⟩,
   fun p hp => (Nat.pow_le_pow_iff_right (by decide)).1 (p.fooling_bound (eq_fooling k) fun _ _ => hp _ _).2⟩

/-! ### Disjointness -/

/-- Disjointness of two subsets of `{0, …, k-1}` given as bit strings. -/
def disjFn (k : Nat) (u v : BitVec k) : Bool := decide (u &&& v = 0#k)

theorem disj_iff {k : Nat} (u v : BitVec k) :
    disjFn k u v = true ↔ ∀ i, i < k → ¬ (u.getLsbD i = true ∧ v.getLsbD i = true) := by
  unfold disjFn
  rw [decide_eq_true_iff]
  constructor
  · intro h i _ hc
    have := congrArg (fun w : BitVec k => w.getLsbD i) h
    simp [hc.1, hc.2] at this
  · intro h
    apply BitVec.eq_of_getLsbD_eq
    intro i hi
    have := h i hi
    simp only [BitVec.getLsbD_and, BitVec.getLsbD_zero]
    cases h1 : u.getLsbD i <;> cases h2 : v.getLsbD i <;> simp_all

/-- Each set against its complement. -/
theorem disj_fooling (k : Nat) :
    Fooling (disjFn k) true (allBits k) (fun i => ~~~ allBits k i) := by
  constructor
  · intro i
    rw [disj_iff]
    intro j hj hc
    simp [hj] at hc
  · intro i j hij
    apply Classical.byContradiction
    intro hn
    have h1 : disjFn k (allBits k i) (~~~ allBits k j) = true := by
      cases h : disjFn k (allBits k i) (~~~ allBits k j)
      · exact absurd (Or.inl (by simp [h])) hn
      · rfl
    have h2 : disjFn k (allBits k j) (~~~ allBits k i) = true := by
      cases h : disjFn k (allBits k j) (~~~ allBits k i)
      · exact absurd (Or.inr (by simp [h])) hn
      · rfl
    rw [disj_iff] at h1 h2
    refine hij (allBits_injective (BitVec.eq_of_getLsbD_eq fun m hm => ?_))
    have h3 := h1 m hm; have h4 := h2 m hm
    simp only [BitVec.getLsbD_not, hm, decide_true, Bool.true_and] at h3 h4
    cases h5 : (allBits k i).getLsbD m <;> cases h6 : (allBits k j).getLsbD m <;> simp_all

/-- **Disjointness.** Same numbers as equality. -/
theorem disjointness_bound (k : Nat) :
    (∀ M (enc : BitVec k → Fin M) (dec : Fin M → BitVec k → Bool),
      (∀ u v, dec (enc u) v = disjFn k u v) → 2 ^ k ≤ M) ∧
    (∃ (enc : BitVec k → Fin (2 ^ k)) (dec : Fin (2 ^ k) → BitVec k → Bool),
      ∀ u v, dec (enc u) v = disjFn k u v) ∧
    (∀ p : Protocol (BitVec k) (BitVec k) Bool, (∀ u v, p.eval u v = disjFn k u v) → k ≤ p.depth) :=
  ⟨fun _ _ _ h => messages_ge (disj_fooling k).distinctRows h,
   ⟨BitVec.toFin, fun m v => disjFn k (BitVec.ofFin m) v, fun _ _ => rfl⟩,
   fun p hp => (Nat.pow_le_pow_iff_right (by decide)).1 (p.fooling_bound (disj_fooling k) fun _ _ => hp _ _).2⟩

/-! ### Group products -/

/-- **An exact group fiber needs one message per element.** To finish the product `u * v` exactly on
the far side of an interface, `|Γ|` messages are necessary and sufficient. -/
theorem group_product_bound {Γ : Type} [Grp Γ] {r : Nat} (x : Fin r → Γ) (hx : ∀ i j, x i = x j → i = j) :
    ∀ M (enc : Γ → Fin M) (dec : Fin M → Γ → Γ), (∀ u v, dec (enc u) v = u * v) → r ≤ M :=
  fun _ _ _ h => messages_ge (f := fun u v : Γ => u * v) (x := x)
    (fun i j hij => ⟨1, fun e => hij (hx i j (by simpa only [Grp.mul_one] using e))⟩) h

/-! ### Graph connectivity -/

/-- Undirected connectivity for an edge relation. -/
inductive Conn {W : Type} (R : W → W → Prop) (a : W) : W → Prop
  | refl : Conn R a a
  | step {b c : W} : Conn R a b → R b c ∨ R c b → Conn R a c

/-- Vertices: two terminals and a layer of middle vertices. -/
inductive Term (I : Type) where
  | s | t | mid (i : I)

/-- Union of the edges held by the two sides. -/
def both {W : Type} (R R' : W → W → Prop) : W → W → Prop := fun a b => R a b ∨ R' a b

/-- The first side joins `s` to the middle vertices in its set. -/
def fanOut {k : Nat} (u : BitVec k) : Term (Fin k) → Term (Fin k) → Prop
  | .s, .mid i => u.getLsbD i.val = true
  | _, _ => False

/-- The second side joins the middle vertices in its set to `t`. -/
def fanIn {k : Nat} (v : BitVec k) : Term (Fin k) → Term (Fin k) → Prop
  | .mid i, .t => v.getLsbD i.val = true
  | _, _ => False

/-- `s` reaches `t` through the middle layer exactly when the two sets meet. -/
theorem reach_iff_not_disjoint {k : Nat} (u v : BitVec k) :
    Conn (both (fanOut u) (fanIn v)) .s .t ↔ disjFn k u v = false := by
  constructor
  · intro h
    cases hd : disjFn k u v with
    | false => rfl
    | true =>
      rw [disj_iff] at hd
      -- the part reachable from `s` is `s` and the middle vertices of `u`
      have inv : ∀ w, Conn (both (fanOut u) (fanIn v)) .s w →
          match w with | .s => True | .t => False | .mid i => u.getLsbD i.val = true := by
        intro w hw
        induction hw with
        | refl => trivial
        | @step b c _ hbc ih =>
          cases b <;> cases c <;> simp only [both, fanOut, fanIn] at hbc ih ⊢ <;> simp_all
      exact (inv _ h).elim
  · intro h
    have : ¬ ∀ i, i < k → ¬ (u.getLsbD i = true ∧ v.getLsbD i = true) := fun hc => by
      rw [(disj_iff u v).2 hc] at h; cases h
    have : ∃ i, i < k ∧ u.getLsbD i = true ∧ v.getLsbD i = true := by
      apply Classical.byContradiction
      intro hn
      exact this fun i hi hc => hn ⟨i, hi, hc⟩
    obtain ⟨i, hi, h1, h2⟩ := this
    have h1 : fanOut u .s (.mid ⟨i, hi⟩) := h1
    have h2 : fanIn v (.mid ⟨i, hi⟩) .t := h2
    exact Conn.step (b := Term.mid ⟨i, hi⟩) (Conn.step (b := Term.s) Conn.refl (Or.inl (Or.inl h1)))
      (Or.inl (Or.inr h2))

/-- **Connectivity.** On graphs with `k + 2` vertices, an exact interface for `s`-`t` reachability
needs at least `2^k` messages one way and at least `k` bits of conversation. -/
theorem connectivity_bound (k : Nat) (f : BitVec k → BitVec k → Bool)
    (hf : ∀ u v, f u v = true ↔ Conn (both (fanOut u) (fanIn v)) .s .t) :
    (∀ M (enc : BitVec k → Fin M) (dec : Fin M → BitVec k → Bool),
      (∀ u v, dec (enc u) v = f u v) → 2 ^ k ≤ M) ∧
    (∀ p : Protocol (BitVec k) (BitVec k) Bool, (∀ u v, p.eval u v = f u v) → k ≤ p.depth) := by
  have e : ∀ u v, f u v = !disjFn k u v := by
    intro u v
    have := (hf u v).trans (reach_iff_not_disjoint u v)
    cases h1 : f u v <;> cases h2 : disjFn k u v <;> simp_all
  have hfool : Fooling f false (allBits k) (fun i => ~~~ allBits k i) := by
    have h := disj_fooling k
    exact ⟨fun i => by rw [e, h.diag]; rfl, fun i j hij => by
      rcases h.cross i j hij with h1 | h1
      · left; rw [e]; intro h2; exact h1 (by simpa using h2)
      · right; rw [e]; intro h2; exact h1 (by simpa using h2)⟩
  exact ⟨fun _ _ _ h => messages_ge hfool.distinctRows h,
    fun p hp => (Nat.pow_le_pow_iff_right (by decide)).1 (p.fooling_bound hfool fun _ _ => hp _ _).2⟩

/-- A graph on the middle vertices, seen inside the larger graph. -/
def inner {I : Type} (A : I → I → Prop) : Term I → Term I → Prop
  | .mid i, .mid j => A i j
  | _, _ => False

/-- The probe `s - a`, `b - t`. -/
def probe {I : Type} (a b : I) : Term I → Term I → Prop
  | .s, .mid i => i = a
  | .mid i, .t => i = b
  | _, _ => False

/-- A probe reads off one bit of the connectivity relation. -/
theorem probe_reads {I : Type} (A : I → I → Prop) (a b : I) :
    Conn (both (inner A) (probe a b)) .s .t ↔ Conn A a b := by
  constructor
  · intro h
    have inv : ∀ w, Conn (both (inner A) (probe a b)) .s w →
        match w with | .s => True | .t => Conn A a b | .mid i => Conn A a i ∨ Conn A a b := by
      intro w hw
      induction hw with
      | refl => trivial
      | @step x y _ hxy ih =>
        cases x <;> cases y <;> simp only [both, inner, probe, false_or, or_false] at hxy ih ⊢
        case s.mid i => exact Or.inl (hxy ▸ Conn.refl)
        case mid.t i => rcases ih with h | h
                        · exact hxy ▸ h
                        · exact h
        case t.mid i => exact Or.inr ih
        case mid.mid i j =>
          rcases ih with h | h
          · exact Or.inl (h.step hxy)
          · exact Or.inr h
    exact inv _ h
  · intro h
    have lift : ∀ i, Conn A a i → Conn (both (inner A) (probe a b)) .s (.mid i) := by
      intro i hi
      induction hi with
      | refl => exact Conn.refl.step (Or.inl (Or.inr rfl))
      | step _ hs ih =>
        refine ih.step ?_
        rcases hs with h | h
        · exact Or.inl (Or.inl h)
        · exact Or.inr (Or.inl h)
    exact (lift b h).step (Or.inl (Or.inr rfl))

/-- **One message per partition.** If the first side may hold any graph on the middle vertices, an
exact one-way interface sends different messages for graphs with different components. The number of
messages is then at least the number of partitions of the middle vertices. -/
theorem partition_bound {I : Type} {r M : Nat} (A : Fin r → I → I → Prop)
    (hA : ∀ i j, i ≠ j → ∃ a b, ¬ (Conn (A i) a b ↔ Conn (A j) a b))
    (f : (I → I → Prop) → I × I → Bool)
    (hf : ∀ A a b, f A (a, b) = true ↔ Conn (both (inner A) (probe a b)) .s .t)
    (enc : (I → I → Prop) → Fin M) (dec : Fin M → I × I → Bool)
    (h : ∀ A v, dec (enc A) v = f A v) : r ≤ M := by
  refine messages_ge (x := A) (fun i j hij => ?_) h
  obtain ⟨a, b, hab⟩ := hA i j hij
  refine ⟨(a, b), fun e => hab ?_⟩
  rw [← probe_reads (A i) a b, ← probe_reads (A j) a b, ← hf, ← hf, e]

end HybridAlgebra
