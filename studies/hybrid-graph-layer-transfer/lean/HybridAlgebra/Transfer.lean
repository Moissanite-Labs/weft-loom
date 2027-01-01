import HybridAlgebra.Coupling

namespace HybridAlgebra.Transfer
open Grp

section Parser
variable {Γ : Type} [Grp Γ]

/-- Cancellation on both sides rules out repair by any common suffix. -/
theorem persistent_slip (s : Γ) (u v : List Γ) {a b : Γ} (h : a ≠ b) :
    s * word (u ++ a :: v) ≠ s * word (u ++ b :: v) := by
  rw [word_append, word_append]
  exact fun e => h (mul_right_cancel (mul_left_cancel (mul_left_cancel e)))

/-- The exact product driven by the corrupted word puts zero mass on the clean answer. -/
theorem parser_miss {X Y : Type} [Enum X] [Enum Γ] [DecidableEq Γ]
    {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P) (hR : ∀ y, Stochastic (R y))
    (guard : Γ → Option Y) {μ : X → Rat} (hμ : IsDist μ) (s : Γ)
    (u v : List Γ) {a b : Γ} (h : a ≠ b) :
    margS (runWord (guarded P R guard step) (u ++ b :: v) (prodLaw μ (dirac s)))
      (s * word (u ++ a :: v)) = 0 := by
  rw [fiber_word_value hP hR guard _ hμ, dirac, ite_eq_right (persistent_slip s u v (Ne.symm h))]

/-- Independent extraction flips toggle the binary error bit. Repeated flips can cancel. -/
theorem binary_drift (ε : Rat) (L : Nat) :
    run (bsc ε) (dirac false) L true = (1 - (1 - 2*ε)^L) / 2 := by
  rw [run_bsc, ite_eq_right (by decide : false ≠ true)]
  grind

theorem positive_drift {ε : Rat} (h : 0 < ε) (h' : ε ≤ 1/2) (m : Nat) :
    ε ≤ run (bsc ε) (dirac false) (m+1) true := by
  rw [binary_drift]
  have := pow_succ_le (a := 1-2*ε) (by grind) (by grind) m
  grind

theorem sharp_binary :
    tv (run (bsc (1/10)) (dirac false) 6) (run (bsc (1/10)) (dirac true) 6) =
      4096/15625 := by
  rw [bsc_exact_decay (by decide +kernel), alpha_bsc (by decide +kernel)]
  decide +kernel

/-- Symmetric replacement noise commutes with right multiplication. -/
def blur [DecidableEq Γ] (c d : Rat) (s t : Γ) := if s = t then c else d

theorem commute [DecidableEq Γ] [Enum Γ] (c d : Rat) (a s : Γ) :
    push (blur c d s) (det (step a)) = blur c d (s*a) := by
  funext t
  have iff1 (i : Γ) : step a i = t ↔ t * inv a = i := by
    unfold step
    constructor
    · rintro rfl; rw [mul_assoc, mul_inv, mul_one]
    · rintro rfl; rw [mul_assoc, inv_mul', mul_one]
  have e : push (blur c d s) (det (step a)) t = blur c d s (t * inv a) := by
    rw [push, ← sum_ite_eq (t * inv a) (blur c d s)]
    apply sum_congr
    intro i
    simp only [det, dirac, iff1]
    split <;> simp
  rw [e]
  unfold blur
  have iff2 : s = t * inv a ↔ s * a = t := (eq_comm.trans (iff1 s).symm)
  simp only [iff2]

/-- The two placements have identical rows even before running a word. -/
theorem matched_heads [DecidableEq Γ] [Enum Γ] (c d : Rat) (a s : Γ) :
    push (blur c d s) (serial step (blur c d) a) =
    push (serial step (blur c d) a s) (blur c d) := by
  have h : serial step (blur c d) a = comp (det (step a)) (blur c d) := by
    funext i
    simp only [comp, det, push_dirac, serial]
  conv => lhs; rw [h, ← push_assoc, commute]
  rfl

end Parser

section Width

/-- Any fixed learned front end is included in the encoder. -/
theorem compressed {U V A : Type} {k M : Nat} {f : U → V → Bool}
    {x : Fin (2^k) → U} (h : DistinctRows f x) (small : M < 2^k)
    (learn : U → A) (send : A → Fin M) (read : Fin M → V → Bool) :
    ∃ i v, read (send (learn (x i))) v ≠ f (x i) v :=
  interface_must_fail h small (send ∘ learn) read

theorem private_coins {U V A : Type} {k M : Nat} {f : U → V → Bool}
    {x : Fin (2^k) → U} (h : DistinctRows f x) (small : M < 2^k)
    (learn : U → A) {send : A → Fin M → Rat} {read : Fin M → V → Bool → Rat}
    (hs : ∀ a, IsDist (send a)) (hr : ∀ m v, IsDist (read m v)) :
    ∃ i v, 0 < errorProb f (send ∘ learn) read (x i) v :=
  stochastic_must_fail h small (fun u => hs (learn u)) hr

theorem fans_tight (k : Nat) :
    (∀ M (enc : BitVec k → Fin M) (dec : Fin M → BitVec k → Bool),
      (∀ u v, dec (enc u) v = !disjFn k u v) → 2^k ≤ M) ∧
    (∃ (enc : BitVec k → Fin (2^k)) (dec : Fin (2^k) → BitVec k → Bool),
      ∀ u v, dec (enc u) v = true ↔ Conn (both (fanOut u) (fanIn v)) .s .t) := by
  have h (u v : BitVec k) : (!disjFn k u v) = true ↔ Conn (both (fanOut u) (fanIn v)) .s .t := by
    rw [reach_iff_not_disjoint, Bool.not_eq_true']
  exact ⟨(connectivity_bound k (fun u v => !disjFn k u v) h).1,
    BitVec.toFin, fun m v => !disjFn k (BitVec.ofFin m) v, h⟩

/-- A k-bit vector, with the first coordinate exposed for induction. -/
def Bits : Nat → Type
  | 0 => Unit
  | n+1 => Bool × Bits n

def dot : (n : Nat) → Bits n → Bits n → Bool
  | 0, _, _ => false
  | n+1, (a,x), (b,y) => (a && b) ^^ dot n x y

/-- Exact expectation over independent fair bits, including the all-zero mask. -/
def avg : (n : Nat) → (Bits n → Rat) → Rat
  | 0, f => f ()
  | n+1, f => avg n fun m => (f (false,m) + f (true,m))/2

theorem avg_const (n : Nat) (c : Rat) : avg n (fun _ => c) = c := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [avg, show (c+c)/2 = c by grind, ih]

/-- On unequal inputs a single public row distinguishes them with probability one half. -/
theorem balanced (n : Nat) (x y : Bits n) (hne : x ≠ y) (f : Bool → Rat) :
    avg n (fun m => f (dot n m x ^^ dot n m y)) = (f false + f true)/2 := by
  induction n with
  | zero => exact False.elim (hne (Subsingleton.elim (α := Unit) x y))
  | succ n ih =>
    obtain ⟨a,x⟩ := x
    obtain ⟨b,y⟩ := y
    rw [avg]
    by_cases hab : a = b
    · subst b
      have hxy : x ≠ y := fun h => hne (by rw [h])
      rw [← ih x y hxy]
      apply congrArg (avg n)
      funext m
      simp only [dot]
      cases a <;> cases dot n m x <;> cases dot n m y <;> simp <;> grind
    · rw [← avg_const n ((f false + f true)/2)]
      apply congrArg (avg n)
      funext m
      simp only [dot]
      cases a <;> cases b <;> cases dot n m x <;> cases dot n m y <;> simp_all <;> grind

/-- The next independent row must match, then the remaining rows must match. -/
def collide (n : Nat) (x y : Bits n) : Nat → Rat
  | 0 => 1
  | b+1 => avg n fun m => if dot n m x ^^ dot n m y then 0 else collide n x y b

theorem no_false_negative (n : Nat) (x : Bits n) (b : Nat) : collide n x x b = 1 := by
  induction b with
  | zero => rfl
  | succ b ih =>
    rw [collide]
    simp only [Bool.xor_self, Bool.false_eq_true, ite_false, ih, avg_const]

theorem public_xor (n : Nat) (x y : Bits n) (h : x ≠ y) (b : Nat) :
    collide n x y b = (1/2)^b := by
  induction b with
  | zero => rw [collide, Rat.pow_zero]
  | succ b ih =>
    have he := balanced n x y h (fun t => if t then 0 else collide n x y b)
    rw [collide, he, Rat.pow_succ]
    simp only [Bool.false_eq_true, ite_false, ite_true, ih]
    grind

theorem tolerance (n : Nat) (x y : Bits n) (h : x ≠ y) :
    collide n x y 7 ≤ 1/100 ∧ collide n x y 10 ≤ 1/1000 := by
  rw [public_xor n x y h, public_xor n x y h]
  decide +kernel

end Width

section Cliques
def k5Edges (i : Fin 10) : Fin 5 × Fin 5 :=
  (#v[(0, 1), (0, 2), (0, 3), (0, 4), (1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 4)] : Vector (Fin 5 × Fin 5) 10).get i

def oddK5 : LGraph (Fin 5) (Fin 10) (Z 2) :=
  ⟨fun e => (k5Edges e).1, fun e => (k5Edges e).2, fun _ => z 2 1⟩

def triangle (i : Fin 10) : List (Fin 10 × Bool) :=
  (#v[[(0, true), (4, true), (1, false)],
      [(0, true), (5, true), (2, false)],
      [(0, true), (6, true), (3, false)],
      [(1, true), (7, true), (2, false)],
      [(1, true), (8, true), (3, false)],
      [(2, true), (9, true), (3, false)],
      [(4, true), (7, true), (5, false)],
      [(4, true), (8, true), (6, false)],
      [(5, true), (9, true), (6, false)],
      [(7, true), (9, true), (8, false)]] : Vector (List (Fin 10 × Bool)) 10).get i

def start (i : Fin 10) : Fin 5 := oddK5.src (triangle i).head!.1

def supports (i : Fin 22) : List (Fin 10) :=
  (#v[[0, 1, 4],
      [0, 2, 5],
      [0, 3, 6],
      [1, 2, 7],
      [1, 3, 8],
      [2, 3, 9],
      [4, 5, 7],
      [4, 6, 8],
      [5, 6, 9],
      [7, 8, 9],
      [0, 3, 4, 7, 9],
      [0, 2, 4, 8, 9],
      [0, 3, 5, 7, 8],
      [0, 1, 5, 8, 9],
      [0, 2, 6, 7, 8],
      [0, 1, 6, 7, 9],
      [1, 3, 4, 5, 9],
      [1, 2, 4, 6, 9],
      [1, 3, 5, 6, 7],
      [1, 2, 5, 6, 8],
      [2, 3, 4, 5, 8],
      [2, 3, 4, 6, 7]] : Vector (List (Fin 10)) 22).get i

theorem triangles : oddK5.FrustratedFamily (Fin 10) start triangle :=
  ⟨by decide +kernel, by decide +kernel⟩

theorem primal5 :
    (∀ e : Fin 10, (sum fun i => if e ∈ (triangle i).map Prod.fst then (1/3 : Rat) else 0) = 1) ∧
    sum (fun _ : Fin 10 => (1/3 : Rat)) = 10/3 := by decide +kernel

theorem k5_floor (φ : Fin 5 → Z 2) : 10/3 ≤ oddK5.violation (fun _ => 1) φ := by
  have h := LGraph.weighted_floor triangles (y := fun _ => 1/3) (fun _ => by decide +kernel)
    (c := fun _ => 1) (fun e => by rw [primal5.1]; exact Rat.le_refl) φ
  rwa [primal5.2] at h

def five (a b c d e : Fin 2) : Fin 5 → Z 2 :=
  fun i => ⟨(#v[a,b,c,d,e] : Vector (Fin 2) 5).get i⟩

theorem k5_minimum : (∀ φ, 4 ≤ oddK5.violated φ) ∧ oddK5.violated (five 0 0 1 1 1) = 4 := by
  refine ⟨fun φ => ?_, by decide +kernel⟩
  have all : ∀ a b c d e, 4 ≤ oddK5.violated (five a b c d e) := by decide +kernel
  have h : φ = five (φ 0).val (φ 1).val (φ 2).val (φ 3).val (φ 4).val := by
    funext i
    have : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 := by omega
    rcases this with rfl|rfl|rfl|rfl|rfl <;> rfl
  rw [h]
  apply all

def cuts : List (Fin 5 → Z 2) :=
  [false,true].flatMap fun a => [false,true].flatMap fun b =>
  [false,true].flatMap fun c => [false,true].map fun d =>
    five 0 (if a then 1 else 0) (if b then 1 else 0) (if c then 1 else 0) (if d then 1 else 0)

def covered (take : Fin 10 → Bool) : Bool :=
  (List.finRange 22).any (fun i => (supports i).all take) ||
  cuts.any fun φ => (List.finRange 10).all fun e => !take e || decide (oddK5.SatEdge φ e)

set_option maxHeartbeats 3000000 in
theorem support_or_cut (a b c d e f g h i j : Bool) :
    covered (#v[a,b,c,d,e,f,g,h,i,j] : Vector Bool 10).get = true := by
  revert a b c d e f g h i j
  decide +kernel

theorem contains_support {u : Fin 5} {p : List (Fin 10 × Bool)}
    (hp : oddK5.IsWalk u p u) (hh : oddK5.hol p ≠ 1) :
    ∃ t, ∀ k ∈ supports t, k ∈ p.map Prod.fst := by
  let take := fun k => decide (k ∈ p.map Prod.fst)
  have ht : (#v[take 0,take 1,take 2,take 3,take 4,take 5,take 6,take 7,take 8,take 9] :
      Vector Bool 10).get = take := by
    funext k
    have : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 ∨ k = 8 ∨ k = 9 := by omega
    rcases this with rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl <;> rfl
  have h := support_or_cut (take 0) (take 1) (take 2) (take 3) (take 4)
    (take 5) (take 6) (take 7) (take 8) (take 9)
  rw [ht, covered, Bool.or_eq_true] at h
  rcases h with h|h
  · obtain ⟨t,_,ht'⟩ := List.any_eq_true.mp h
    exact ⟨t, fun k hk => of_decide_eq_true (List.all_eq_true.mp ht' k hk)⟩
  · obtain ⟨φ,_,hφ⟩ := List.any_eq_true.mp h
    obtain ⟨k, hk, hn⟩ := LGraph.exists_violated_edge hp hh φ
    have hh' := List.all_eq_true.mp hφ k (List.mem_finRange k)
    have tk : take k = true := decide_eq_true hk
    simp [tk, hn] at hh'

def separate (a b : Fin 22) : Prop := ∀ e ∈ supports a, e ∉ supports b
instance (a b : Fin 22) : Decidable (separate a b) :=
  inferInstanceAs (Decidable (∀ e ∈ supports a, e ∉ supports b))

theorem no_three : ∀ a b, separate a b → ∀ c, separate b c → ¬ separate a c := by
  decide +kernel

theorem no_disjoint_triple {u v w : Fin 5} {p q r : List (Fin 10 × Bool)}
    (hp : oddK5.IsWalk u p u) (hq : oddK5.IsWalk v q v) (hr : oddK5.IsWalk w r w)
    (h1 : oddK5.hol p ≠ 1) (h2 : oddK5.hol q ≠ 1) (h3 : oddK5.hol r ≠ 1)
    (pq : ∀ e ∈ p.map Prod.fst, e ∉ q.map Prod.fst)
    (qr : ∀ e ∈ q.map Prod.fst, e ∉ r.map Prod.fst)
    (pr : ∀ e ∈ p.map Prod.fst, e ∉ r.map Prod.fst) : False := by
  obtain ⟨a, ha⟩ := contains_support hp h1
  obtain ⟨b, hb⟩ := contains_support hq h2
  obtain ⟨c, hc⟩ := contains_support hr h3
  exact no_three a b (fun e x y => pq e (ha e x) (hb e y)) c
    (fun e x y => qr e (hb e x) (hc e y)) (fun e x y => pr e (ha e x) (hc e y))

theorem two_disjoint : ∀ e ∈ (triangle 0).map Prod.fst, e ∉ (triangle 5).map Prod.fst := by
  decide +kernel

/-- The uniform edge cover is feasible on every frustrated walk, including repeated edges. -/
theorem cover5 {u : Fin 5} {p : List (Fin 10 × Bool)}
    (hp : oddK5.IsWalk u p u) (hh : oddK5.hol p ≠ 1) :
    1 ≤ sum fun e => if e ∈ p.map Prod.fst then (1/3 : Rat) else 0 := by
  obtain ⟨t,ht⟩ := contains_support hp hh
  have h : ∀ i, 1 ≤ sum fun e => if e ∈ supports i then (1/3 : Rat) else 0 := by decide +kernel
  refine Rat.le_trans (h t) (sum_le fun e => ?_)
  by_cases he : e ∈ supports t
  · simp only [he, ht e he, ite_true]; exact Rat.le_refl
  · simp only [he, ite_false]; split <;> decide +kernel

theorem lp5_upper {I : Type} [Enum I] {s : I → Fin 5} {p : I → List (Fin 10 × Bool)}
    (hf : oddK5.FrustratedFamily I s p) {y : I → Rat} (hy : ∀ i, 0 ≤ y i)
    (hc : ∀ e, (sum fun i => if e ∈ (p i).map Prod.fst then y i else 0) ≤ 1) :
    sum y ≤ 10/3 := by
  have total : sum (fun _ : Fin 10 => (1/3 : Rat)) = 10/3 := primal5.2
  let v := fun i e => (if e ∈ (p i).map Prod.fst then y i else 0) * (1/3)
  have low : sum y ≤ sum (fun i => sum (v i)) := by
    refine sum_le fun i => ?_
    have h := Rat.mul_le_mul_of_nonneg_left (cover5 (hf.closed i) (hf.frustrated i)) (hy i)
    rw [Rat.mul_one, ← mul_sum] at h
    refine Rat.le_trans h (sum_le fun e => ?_)
    unfold v
    split <;> simp
  rw [sum_comm] at low
  rw [← total]
  refine Rat.le_trans low (sum_le fun e => ?_)
  have h := Rat.mul_le_mul_of_nonneg_right (hc e) (by decide +kernel : (0 : Rat) ≤ 1/3)
  rwa [Rat.one_mul, ← sum_mul] at h

theorem lp4_optimal {I : Type} [Enum I] {s : I → Fin 4} {p : I → List (Fin 6 × Bool)}
    (hf : oddK4.FrustratedFamily I s p) {y : I → Rat} (hy : ∀ i, 0 ≤ y i)
    (hc : ∀ e, (sum fun i => if e ∈ (p i).map Prod.fst then y i else 0) ≤ 1) :
    sum y ≤ 2 ∧ sum (fun _ : Fin 4 => (1/2 : Rat)) = 2 ∧
    (∀ e, (sum fun i => if e ∈ (k4Tri i).map Prod.fst then (1/2 : Rat) else 0) = 1) := by
  refine ⟨?_, by decide +kernel, by decide +kernel⟩
  have h := LGraph.weighted_floor hf hy (c := fun _ => 1) hc
    (fun v => if v.val < 2 then z 2 0 else z 2 1)
  rwa [oddK4_minimum.2] at h

end Cliques

/-- A fixed command gives a homogeneous product with eternal separation. -/
theorem product_boundary {X Y Γ : Type} [Enum X] [DecidableEq X] [Enum Γ] [DecidableEq Γ] [Grp Γ]
    {P : X → X → Rat} {R : Y → X → X → Rat} (hP : Stochastic P) (hR : ∀ y, Stochastic (R y))
    (guard : Γ → Option Y) (x : X) (a s t : Γ) (hne : s ≠ t) :
    alpha (mpow (guarded P R guard step a) (horizon (X × Γ))) = 1 := by
  have h := guarded_stochastic hP hR guard step a
  exact (sharp_boundary h).2.1.mp ((sharp_boundary h).1.mp
    ⟨_, _, IsDist.dirac (x,s), IsDist.dirac (x,t), keepsClasses_eternal h _
      (guarded_keepsClasses guard step a (step_injective a)) hne⟩)

/-- In the parity triangle, the first two edges report equal with confidence 19/20,
and the last edge reports different with confidence 3/5. Root zero is fixed. -/
def triangleMass (a b : Bool) : Rat :=
  (if a then 1 else 19) * (if a = b then 19 else 1) * (if b then 3 else 2)

theorem rejected_signal :
    (LGraph.ring 2 (z 2 1)).verdict 0 1 = none ∧
    (sum (triangleMass false)) / (sum fun a => sum (triangleMass a)) = 779/838 ∧
    (1/2 : Rat) < 779/838 := by
  refine ⟨?_, by decide +kernel, by decide +kernel⟩
  let p : List (Fin 3 × Bool) := [(0,true),(1,true),(2,true)]
  have h : ¬ (LGraph.ring 2 (z 2 1)).Satisfiable :=
    LGraph.frustrated_of_closed_walk (u := 0) (p := p) (by decide +kernel) (by decide +kernel)
  unfold LGraph.verdict
  split
  · rename_i he
    exact False.elim (h he.1)
  · rfl

end HybridAlgebra.Transfer
