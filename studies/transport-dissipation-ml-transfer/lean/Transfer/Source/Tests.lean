import Transfer.Source.Attain
import Transfer.Source.Metric
import Transfer.Source.Entropy
import Transfer.Source.Flow
import Transfer.Source.Precision
import Transfer.Source.Network
/-
Finite tests that the certificate checkers run, each proved to decide or imply the matching definition.
-/
namespace EqTransport

/-! ### All maps between finite sets -/

/-- All maps from `m` sources to `n` targets. -/
def allMaps : (m n : Nat) → List (Fin m → Fin n)
  | 0, _ => [fun i => i.elim0]
  | m + 1, n => (List.finRange n).flatMap fun j => (allMaps m n).map fun t i => Fin.cases j t i

theorem mem_allMaps {m n : Nat} (t : Fin m → Fin n) : t ∈ allMaps m n := by
  induction m with
  | zero => rw [show t = fun i => i.elim0 from funext fun i => i.elim0]; exact List.mem_singleton.2 rfl
  | succ m ih =>
    refine List.mem_flatMap.2 ⟨t 0, List.mem_finRange _, List.mem_map.2 ⟨fun i => t i.succ, ih _, ?_⟩⟩
    funext i
    rcases Fin.eq_zero_or_eq_succ i with rfl | ⟨k, rfl⟩ <;> rfl

instance {m n : Nat} (a : Vec m) (b : Vec n) (t : Fin m → Fin n) : Decidable (Pushes a b t) :=
  inferInstanceAs (Decidable (∀ j, sum (fun i => if t i = j then a i else 0) = b j))

/-! ### Trees given by parents -/

section Parents
variable {n : Nat}

/-- Every state except the first has a parent with a smaller index. -/
def Ordered (par : Fin n → Fin n) : Prop := ∀ i : Fin n, 0 < i.val → par i < i

/-- A state is joined only to its parent and its children. -/
def Within (E : Fin n → Fin n → Prop) (par : Fin n → Fin n) : Prop :=
  ∀ i j, E i j → (0 < i.val ∧ par i = j) ∨ (0 < j.val ∧ par j = i)

theorem connected_of_parents {E : Fin n → Fin n → Prop} (hE : ∀ i j, E i j → E j i) {par : Fin n → Fin n}
    (h : Ordered par) (hp : ∀ i : Fin n, 0 < i.val → E (par i) i) : Connected E := by
  by_cases hn : 0 < n
  · have h1 : ∀ k : Nat, ∀ i : Fin n, i.val ≤ k → (⟨0, hn⟩ : Fin n) = i ∨ ∃ l, IsWalk E ⟨0, hn⟩ (l ++ [i]) := by
      intro k
      induction k with
      | zero => intro i hi; exact .inl (Fin.ext (by simp; omega))
      | succ k ih =>
        intro i hi
        by_cases h0 : 0 < i.val
        · have h2 := h i h0
          have h3 := hp i h0
          rcases ih (par i) (by omega) with e | ⟨l, hl⟩
          · rw [← e] at h3; exact .inr ⟨[], h3, trivial⟩
          · refine .inr ⟨l ++ [par i], ?_⟩
            rw [List.append_assoc, List.singleton_append, isWalk_append]; exact ⟨hl, h3, trivial⟩
        · exact .inl (Fin.ext (by simp; omega))
    intro a b
    rcases h1 a a (Nat.le_refl _) with rfl | ⟨l, hl⟩
    · exact h1 b b (Nat.le_refl _)
    · have h2 := Connected.symm_walk hE hl
      rcases h1 b b (Nat.le_refl _) with rfl | ⟨m, hm⟩
      · exact .inr ⟨_, h2⟩
      · refine .inr ⟨l.reverse ++ ⟨0, hn⟩ :: m, ?_⟩
        rw [List.append_assoc, List.cons_append, isWalk_append]; exact ⟨h2, hm⟩
  · intro a; exact absurd a.pos hn

/-- If every flow on a graph is a gradient, the graph has no cycle. -/
theorem acyclic_of_gradients {E : Fin n → Fin n → Prop}
    (h : ∀ J : Grid n n, (∀ i j, J i j = -J j i) → ∃ q : Vec n, ∀ i j, E i j → J i j = q j - q i) : Acyclic E := by
  intro a l ⟨hl, hd, hlen⟩
  have hanti := cycleFlow_anti a l
  obtain ⟨q, hq⟩ := h (cycleFlow a l) hanti
  have h1 : loop (cycleFlow a l) a l = 0 := by
    have := along_congr (g := fun x y => q y - q x) hq hl
    unfold loop; rw [this]; exact loop_potential q a l
  have h2 := cost_cycleFlow _ hanti a l
  rw [h1] at h2
  have h3 : (sum fun i => sum fun j => cycleFlow a l i j * cycleFlow a l i j) = 0 := by
    have : cost (cycleFlow a l) (cycleFlow a l) = 0 := by grind
    exact this
  match l, hl, hd, hlen with
  | b :: c :: l, hl, hd, _ =>
    have h4 := sum_eq_zero (fun i => sum_nonneg fun j => sq_nonneg (cycleFlow a (b :: c :: l) i j)) h3 a
    have h5 := sum_eq_zero (fun j => sq_nonneg (cycleFlow a (b :: c :: l) a j)) h4 b
    have h6 : (a, b) ∈ steps a (b :: c :: l ++ [a]) := List.mem_cons_self
    have h7 : (b, a) ∉ steps a (b :: c :: l ++ [a]) := by
      intro hm
      -- the only step that starts at `b` goes to `c`
      have h8 : steps a (b :: c :: l ++ [a]) = (a, b) :: (b, c) :: steps c (l ++ [a]) := rfl
      rw [h8] at hm
      simp only [List.mem_cons, Prod.mk.injEq] at hm
      have hd1 := List.nodup_cons.1 hd
      have hd2 := List.nodup_cons.1 hd1.2
      rcases hm with ⟨e, -⟩ | ⟨-, e⟩ | hm
      · exact hd1.1 (by rw [e]; simp)
      · exact hd1.1 (by rw [e]; simp)
      · have : b ∈ (steps c (l ++ [a])).map Prod.fst := List.mem_map.2 ⟨_, hm, rfl⟩
        rw [steps_fst] at this
        exact hd2.1 this
    rw [cycleFlow_eq hd, ite_eq_left h6, ite_eq_right h7] at h5
    exact absurd h5 (by grind)

/-- A graph in which every edge joins a state to its parent has no cycle. -/
theorem acyclic_of_parents {E : Fin n → Fin n → Prop} {par : Fin n → Fin n} (h : Ordered par)
    (hw : Within E par) : Acyclic E := by
  apply acyclic_of_gradients
  intro J hJ
  have h1 : ∀ k : Nat, ∃ q : Vec n, ∀ i : Fin n, 0 < i.val → i.val < k → q i = q (par i) + J (par i) i := by
    intro k
    induction k with
    | zero => exact ⟨fun _ => 0, fun i _ h => absurd h (by omega)⟩
    | succ k ih =>
      obtain ⟨q, hq⟩ := ih
      refine ⟨fun i => if i.val = k then q (par i) + J (par i) i else q i, fun i h0 hi => ?_⟩
      have h2 := h i h0
      have h3 : (par i).val ≠ k := by omega
      by_cases h4 : i.val = k
      · simp only [h4, h3, ite_true, ite_false]
      · simp only [h4, h3, ite_false]; exact hq i h0 (by omega)
  obtain ⟨q, hq⟩ := h1 n
  refine ⟨q, fun i j hij => ?_⟩
  rcases hw i j hij with ⟨h0, rfl⟩ | ⟨h0, rfl⟩
  · have := hq i h0 i.isLt
    rw [hJ]; grind
  · have := hq j h0 j.isLt
    grind

end Parents

/-! ### Sums of squares -/

/-- `sum of d * v v^T` over a list. -/
def squares {n : Nat} (l : List (Rat × Vec n)) (i j : Fin n) : Rat := lsum l fun k => k.1 * (k.2 i * k.2 j)

/-- A list of nonnegative squares certifies the convexity constant. -/
theorem modulus_of_squares {n : Nat} {Q : Fin n → Fin n → Rat} {lam : Rat} {l : List (Rat × Vec n)}
    (h0 : ∀ k ∈ l, 0 ≤ k.1) (h : ∀ i j, Q i j = (if j = i then lam else 0) + squares l i j) (x : Vec n) :
    lam * sq x ≤ dot x (act Q x) := by
  have h1 : ∀ l : List (Rat × Vec n), dot x (act (squares l) x) = lsum l fun k => k.1 * (dot k.2 x * dot k.2 x) := by
    intro l
    induction l with
    | nil =>
      refine (sum_congr fun i => ?_).trans sum_zero
      have : act (squares []) x i = 0 := (sum_congr fun j => by unfold squares; rw [lsum_nil]; grind).trans sum_zero
      rw [this]; grind
    | cons k l ih =>
      rw [lsum_cons, ← ih]
      have h2 : ∀ i, act (squares (k :: l)) x i = k.1 * dot k.2 x * k.2 i + act (squares l) x i := by
        intro i
        unfold act dot; rw [← mul_sum, ← sum_mul, ← sum_add]
        exact sum_congr fun j => by unfold squares; rw [lsum_cons]; grind
      rw [show act (squares (k :: l)) x = fun i => k.1 * dot k.2 x * k.2 i + act (squares l) x i from funext h2,
        dot_add_right, dot_smul_right, dot_comm x k.2]
      grind
  have h2 : dot x (act Q x) = lam * sq x + dot x (act (squares l) x) := by
    unfold sq; rw [← dot_smul_right, ← dot_add_right]
    refine sum_congr fun i => ?_
    congr 1
    show act Q x i = lam * x i + act (squares l) x i
    unfold act
    rw [← sum_ite_eq i fun j => lam * x j, ← sum_add]
    exact sum_congr fun j => by rw [h i j]; split <;> grind
  rw [h2, h1]
  have := lsum_nonneg (l := l) (f := fun k => k.1 * (dot k.2 x * dot k.2 x)) fun k hk =>
    Rat.mul_nonneg (h0 k hk) (sq_nonneg _)
  grind

/-! ### Logarithms from factor lists -/

def factorProduct : List Rat → Rat
  | [] => 1
  | r :: l => r * factorProduct l

/-- Sum of `2 (r-1)/(r+1)` over the factors. -/
def factorLower (l : List Rat) : Rat := lsum l fun r => 2 * (r - 1) / (r + 1)

/-- Sum of `r - 1` over the factors. -/
def factorUpper (l : List Rat) : Rat := lsum l fun r => r - 1

theorem factor_bounds {l : List Rat} (h : ∀ r ∈ l, 1 ≤ r) :
    0 ≤ factorLower l ∧ 0 ≤ factorUpper l ∧ LogGe (factorProduct l) (factorLower l) ∧
      LogLe (factorProduct l) (factorUpper l) := by
  induction l with
  | nil =>
    refine ⟨Rat.le_refl, Rat.le_refl, logGe_zero Rat.le_refl, ?_⟩
    have := logLe_tangent (x := 1) Rat.le_refl
    rwa [show (1 : Rat) - 1 = 0 by grind] at this
  | cons r l ih =>
    have h1 := h r (by simp)
    obtain ⟨a, b, c, d⟩ := ih fun s hs => h s (by simp [hs])
    have h2 : 0 ≤ 2 * (r - 1) / (r + 1) := div_nonneg (by grind) (by grind)
    have h3 : 0 ≤ r - 1 := by grind
    refine ⟨?_, ?_, (logGe_two h1).mul c (.inl ⟨h2, a⟩), (logLe_tangent h1).mul d h3 b⟩
    · unfold factorLower at a ⊢; rw [lsum_cons]; grind
    · unfold factorUpper at b ⊢; rw [lsum_cons]; grind

/-! ### Decidable walks -/

instance walkDecidable {V : Type} (E : V → V → Prop) [∀ a b, Decidable (E a b)] :
    (a : V) → (l : List V) → Decidable (IsWalk E a l)
  | _, [] => isTrue trivial
  | a, b :: l =>
    match (inferInstance : Decidable (E a b)), walkDecidable E b l with
    | isTrue h, isTrue h' => isTrue ⟨h, h'⟩
    | isFalse h, _ => isFalse fun k => h k.1
    | _, isFalse h => isFalse fun k => h k.2

end EqTransport
