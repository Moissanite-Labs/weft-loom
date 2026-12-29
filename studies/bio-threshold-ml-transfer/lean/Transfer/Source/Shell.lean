import Transfer.Source.Quasispecies
/-
Binary sequences copied site by site. Grouping sequences by their distance to the master gives an
exact smaller model, the shell model; without selection the only equilibrium is the uniform one.
-/
namespace BioThreshold

theorem lsum_comm {α β : Type} (l : List α) (m : List β) (f : α → β → Rat) :
    lsum l (fun a => lsum m (f a)) = lsum m fun b => lsum l fun a => f a b := by
  induction l with
  | nil => exact (lsum_zero m).symm
  | cons a l ih => rw [lsum_cons, ih, ← lsum_add]; rfl

theorem lsum_mul {α : Type} (l : List α) (c : Rat) (f : α → Rat) :
    lsum l (fun a => f a * c) = lsum l f * c := by
  rw [Rat.mul_comm, ← mul_lsum]; exact lsum_congr fun a _ => Rat.mul_comm _ _

theorem lsum_sum {α : Type} {n : Nat} (l : List α) (f : α → Fin n → Rat) :
    lsum l (fun a => sum (f a)) = sum fun i => lsum l fun a => f a i := by
  induction l with
  | nil => exact sum_zero.symm
  | cons a l ih => rw [lsum_cons, ih, ← sum_add]; rfl

theorem sum_last {n : Nat} (f : Nat → Rat) :
    (sum fun k : Fin (n + 1) => f k.val) = (sum fun k : Fin n => f k.val) + f n := by
  induction n generalizing f with
  | zero => show f 0 + 0 = 0 + f 0; grind
  | succ n ih =>
    have h := ih fun k => f (k + 1)
    have e1 : (sum fun k : Fin (n + 1 + 1) => f k.val) = f 0 + sum fun k : Fin (n + 1) => f (k.val + 1) := rfl
    have e2 : (sum fun k : Fin (n + 1) => f k.val) = f 0 + sum fun k : Fin n => f (k.val + 1) := rfl
    rw [e1, e2, h]; grind

/-! ### Sequences -/

/-- Copying one site with fidelity `q`. -/
def site (q : Rat) (x y : Bool) : Rat := if x = y then q else 1 - q

/-- Probability that a copy of `s` reads `t`. -/
def mutate (q : Rat) : List Bool → List Bool → Rat
  | [], [] => 1
  | x :: s, y :: t => site q x y * mutate q s t
  | _, _ => 0

/-- All sequences of length `L`. -/
def words : Nat → List (List Bool)
  | 0 => [[]]
  | L + 1 => (words L).map (List.cons false) ++ (words L).map (List.cons true)

/-- Distance to the master sequence `false, …, false`. -/
def weight : List Bool → Nat
  | [] => 0
  | x :: s => (if x then 1 else 0) + weight s

theorem weight_le (s : List Bool) : weight s ≤ s.length := by
  induction s with
  | nil => exact Nat.le_refl 0
  | cons x s ih => simp only [weight, List.length_cons]; split <;> omega

theorem mem_words {L : Nat} {s : List Bool} : s ∈ words L ↔ s.length = L := by
  induction L generalizing s with
  | zero => simp [words]
  | succ L ih =>
    simp only [words, List.mem_append, List.mem_map]
    constructor
    · rintro (⟨t, ht, rfl⟩ | ⟨t, ht, rfl⟩) <;> simp [ih.1 ht]
    · intro h
      cases s with
      | nil => simp at h
      | cons x s =>
        have hs : s ∈ words L := ih.2 (by simpa using h)
        cases x
        · exact Or.inl ⟨s, hs, rfl⟩
        · exact Or.inr ⟨s, hs, rfl⟩

theorem lsum_words_succ (L : Nat) (f : List Bool → Rat) :
    lsum (words (L + 1)) f = lsum (words L) (fun t => f (false :: t)) + lsum (words L) fun t => f (true :: t) := by
  show lsum (_ ++ _) f = _
  rw [lsum_append, lsum_map, lsum_map]

theorem mutate_symm (q : Rat) (s t : List Bool) : mutate q s t = mutate q t s := by
  induction s generalizing t with
  | nil => cases t <;> rfl
  | cons x s ih =>
    cases t with
    | nil => rfl
    | cons y t =>
      show site q x y * _ = site q y x * _
      rw [ih t]; cases x <;> cases y <;> rfl

theorem mutate_total (q : Rat) (s : List Bool) : lsum (words s.length) (mutate q s) = 1 := by
  induction s with
  | nil => show (1 : Rat) + 0 = 1; decide +kernel
  | cons x s ih =>
    rw [List.length_cons, lsum_words_succ]
    show lsum _ (fun t => site q x false * mutate q s t) + lsum _ (fun t => site q x true * mutate q s t) = 1
    rw [mul_lsum, mul_lsum, ih]
    cases x <;> simp only [site] <;> simp <;> grind

theorem mutate_pos {q : Rat} (h0 : 0 < q) (h1 : q < 1) {s t : List Bool} (h : s.length = t.length) :
    0 < mutate q s t := by
  induction s generalizing t with
  | nil =>
    cases t with
    | nil => show (0 : Rat) < 1; decide
    | cons => simp at h
  | cons x s ih =>
    cases t with
    | nil => simp at h
    | cons y t =>
      refine Rat.mul_pos ?_ (ih (by simpa using h))
      unfold site; split <;> grind

/-- An error-free copy has probability `q ^ L`. -/
theorem mutate_self (q : Rat) (s : List Bool) : mutate q s s = q ^ s.length := by
  induction s with
  | nil => rw [List.length_nil, Rat.pow_zero]; rfl
  | cons x s ih =>
    show site q x x * mutate q s s = _
    rw [ih, List.length_cons, Rat.pow_succ]; simp [site, Rat.mul_comm]

/-- Without selection a constant distribution over all sequences is reproduced exactly. -/
theorem uniform_stationary (q c : Rat) (t : List Bool) :
    lsum (words t.length) (fun s => mutate q s t * c) = c := by
  rw [lsum_mul, lsum_congr fun s _ => mutate_symm q s t, mutate_total, Rat.one_mul]

theorem exists_max {α : Type} (l : List α) (hl : l ≠ []) (f : α → Rat) :
    ∃ a ∈ l, ∀ b ∈ l, f b ≤ f a := by
  induction l with
  | nil => exact absurd rfl hl
  | cons a l ih =>
    by_cases h : l = []
    · subst h; exact ⟨a, by simp, fun b hb => by simp at hb; subst hb; exact Rat.le_refl⟩
    · obtain ⟨c, hc, h1⟩ := ih h
      rcases Rat.le_total (a := f a) (b := f c) with h2 | h2
      · refine ⟨c, by simp [hc], fun b hb => ?_⟩
        rcases List.mem_cons.1 hb with rfl | hb
        · exact h2
        · exact h1 b hb
      · refine ⟨a, by simp, fun b hb => ?_⟩
        rcases List.mem_cons.1 hb with rfl | hb
        · exact Rat.le_refl
        · exact Rat.le_trans (h1 b hb) h2

theorem lsum_eq_zero {α : Type} {l : List α} {f : α → Rat} (h : ∀ a ∈ l, 0 ≤ f a) (h0 : lsum l f = 0) :
    ∀ a ∈ l, f a = 0 := by
  induction l with
  | nil => intro a ha; cases ha
  | cons b l ih =>
    rw [lsum_cons] at h0
    have h1 := h b (by simp)
    have h2 := lsum_nonneg (l := l) (f := f) fun c hc => h c (by simp [hc])
    intro a ha
    rcases List.mem_cons.1 ha with rfl | ha
    · grind
    · exact ih (fun c hc => h c (by simp [hc])) (by grind) a ha

/-- **Full delocalization.** Without selection every equilibrium gives all sequences of length `L` the
same frequency. -/
theorem flat_equilibrium_uniform {q : Rat} (h0 : 0 < q) (h1 : q < 1) {L : Nat} {x : List Bool → Rat}
    (h : ∀ t ∈ words L, lsum (words L) (fun s => mutate q s t * x s) = x t) :
    ∀ s ∈ words L, ∀ t ∈ words L, x s = x t := by
  have hne : words L ≠ [] := by
    intro h'
    have : List.replicate L false ∈ words L := mem_words.2 (by simp)
    rw [h'] at this; cases this
  obtain ⟨m, hm, hmax⟩ := exists_max (words L) hne x
  have hml := mem_words.1 hm
  have hz : lsum (words L) (fun s => mutate q s m * (x m - x s)) = 0 := by
    have e1 : lsum (words L) (fun s => mutate q s m * x m) = x m := by
      have := uniform_stationary q (x m) m; rwa [hml] at this
    have e2 := h m hm
    rw [lsum_congr (g := fun s => mutate q s m * x m - mutate q s m * x s) fun s _ => by grind,
      lsum_sub, e1, e2]
    grind
  have hall : ∀ s ∈ words L, x s = x m := by
    intro s hs
    have hsl := mem_words.1 hs
    have hp := mutate_pos (q := q) h0 h1 (hsl.trans hml.symm)
    have h2 := lsum_eq_zero (fun s hs => Rat.mul_nonneg
      (Rat.le_of_lt (mutate_pos h0 h1 ((mem_words.1 hs).trans hml.symm)))
      (by have := hmax s hs; grind)) hz s hs
    rcases Rat.mul_eq_zero.1 h2 with h3 | h3 <;> grind
  intro s hs t ht
  rw [hall s hs, hall t ht]

/-! ### Shells -/

/-- Add one site that ends up mutated with probability `p` to a distribution of the distance. -/
def addSite (p : Rat) (f : Nat → Rat) : Nat → Rat
  | 0 => (1 - p) * f 0
  | k + 1 => (1 - p) * f (k + 1) + p * f k

/-- Distribution of the distance after copying `z` unmutated sites. -/
def freshShell (q : Rat) : Nat → Nat → Rat
  | 0 => fun k => if k = 0 then 1 else 0
  | z + 1 => addSite (1 - q) (freshShell q z)

/-- Distribution of the distance to the master after copying a sequence with `a` mutated and `z`
unmutated sites. -/
def shell (q : Rat) : Nat → Nat → Nat → Rat
  | 0, z => freshShell q z
  | a + 1, z => addSite q (shell q a z)

theorem addSite_comm (p p' : Rat) (f : Nat → Rat) :
    addSite p (addSite p' f) = addSite p' (addSite p f) := by
  funext k
  cases k with
  | zero => simp only [addSite]; grind
  | succ k => cases k <;> simp only [addSite] <;> grind

theorem shell_succ_right (q : Rat) (a z : Nat) : shell q a (z + 1) = addSite (1 - q) (shell q a z) := by
  induction a with
  | zero => rfl
  | succ a ih => show addSite q _ = _; rw [ih, addSite_comm]; rfl

/-- **Lumping.** The chance of landing at distance `k` depends only on the current distance. -/
theorem lumping (q : Rat) (s : List Bool) (k : Nat) :
    lsum (words s.length) (fun t => if weight t = k then mutate q s t else 0)
      = shell q (weight s) (s.length - weight s) k := by
  induction s generalizing k with
  | nil =>
    show (if 0 = k then (1 : Rat) else 0) + 0 = if k = 0 then 1 else 0
    by_cases h : k = 0
    · subst h; simp [Rat.add_zero]
    · rw [ite_eq_right h, ite_eq_right (fun h' => h h'.symm)]; grind
  | cons x s ih =>
    have hw := weight_le s
    have e : shell q (weight (x :: s)) ((x :: s).length - weight (x :: s))
        = addSite (site q x true) (shell q (weight s) (s.length - weight s)) := by
      cases x
      · have : (false :: s).length - weight (false :: s) = (s.length - weight s) + 1 := by
          simp only [weight, List.length_cons]; simp; omega
        rw [this, show weight (false :: s) = weight s by simp [weight], shell_succ_right]; rfl
      · have : (true :: s).length - weight (true :: s) = s.length - weight s := by
          simp only [weight, List.length_cons]; simp; omega
        rw [this, show weight (true :: s) = weight s + 1 by simp [weight, Nat.add_comm]]; rfl
    rw [e, List.length_cons, lsum_words_succ]
    have hf : site q x false = 1 - site q x true := by cases x <;> simp [site] <;> grind
    have e1 : lsum (words s.length) (fun t => if weight (false :: t) = k then mutate q (x :: s) (false :: t) else 0)
        = (1 - site q x true) * shell q (weight s) (s.length - weight s) k := by
      rw [← ih k, ← mul_lsum]
      refine lsum_congr fun t _ => ?_
      have : weight (false :: t) = weight t := by simp [weight]
      rw [this, ← hf]
      by_cases h : weight t = k <;> simp [h, mutate]
    rw [e1]
    cases k with
    | zero =>
      have e2 : lsum (words s.length) (fun t => if weight (true :: t) = 0 then mutate q (x :: s) (true :: t) else 0)
          = 0 := by
        refine (lsum_congr fun t _ => ?_).trans (lsum_zero (words s.length))
        simp [weight]
      rw [e2]; show _ + 0 = (1 - _) * _; grind
    | succ k =>
      have e2 : lsum (words s.length) (fun t => if weight (true :: t) = k + 1 then mutate q (x :: s) (true :: t) else 0)
          = site q x true * shell q (weight s) (s.length - weight s) k := by
        rw [← ih k, ← mul_lsum]
        refine lsum_congr fun t _ => ?_
        have : weight (true :: t) = weight t + 1 := by simp [weight, Nat.add_comm]
        rw [this]
        by_cases h : weight t = k <;> simp [h, mutate]
      rw [e2]; rfl

theorem addSite_nonneg {p : Rat} (h0 : 0 ≤ p) (h1 : p ≤ 1) {f : Nat → Rat} (hf : ∀ k, 0 ≤ f k) (k : Nat) :
    0 ≤ addSite p f k := by
  cases k with
  | zero => exact Rat.mul_nonneg (by grind) (hf 0)
  | succ k =>
    have a1 := Rat.mul_nonneg (show 0 ≤ 1 - p by grind) (hf (k + 1))
    have a2 := Rat.mul_nonneg h0 (hf k)
    show 0 ≤ _ + _; grind

theorem shell_nonneg {q : Rat} (h0 : 0 ≤ q) (h1 : q ≤ 1) (a z k : Nat) : 0 ≤ shell q a z k := by
  induction a generalizing k with
  | zero =>
    induction z generalizing k with
    | zero => show 0 ≤ if k = 0 then (1 : Rat) else 0; split <;> decide
    | succ z ih => exact addSite_nonneg (by grind) (by grind) ih k
  | succ a ih => exact addSite_nonneg h0 h1 ih k

theorem addSite_total (p : Rat) (f : Nat → Rat) (N : Nat) (hf : f (N + 1) = 0) :
    (sum fun k : Fin (N + 2) => addSite p f k.val) = sum fun k : Fin (N + 1) => f k.val := by
  have e1 : (sum fun k : Fin (N + 2) => addSite p f k.val)
      = (sum fun k : Fin (N + 2) => (1 - p) * f k.val) + p * sum fun k : Fin (N + 1) => f k.val := by
    have e2 : (sum fun k : Fin (N + 2) => addSite p f k.val)
        = (1 - p) * f 0 + sum fun k : Fin (N + 1) => ((1 - p) * f (k.val + 1) + p * f k.val) := rfl
    have e3 : (sum fun k : Fin (N + 2) => (1 - p) * f k.val)
        = (1 - p) * f 0 + sum fun k : Fin (N + 1) => (1 - p) * f (k.val + 1) := rfl
    rw [e2, e3, sum_add, mul_sum p, Rat.add_assoc]
  rw [e1, mul_sum, sum_last (n := N + 1) f, hf]; grind

theorem shell_support (q : Rat) (a z : Nat) {k : Nat} (h : a + z < k) : shell q a z k = 0 := by
  have step : ∀ (p : Rat) (f : Nat → Rat) (N : Nat), (∀ k, N < k → f k = 0) → ∀ k, N + 1 < k →
      addSite p f k = 0 := by
    intro p f N hf k hk
    cases k with
    | zero => omega
    | succ k => show _ * _ + _ * _ = _; rw [hf _ (by omega), hf _ (by omega)]; grind
  induction a generalizing k with
  | zero =>
    induction z generalizing k with
    | zero => exact ite_eq_right (by omega)
    | succ z ih => exact step _ _ (0 + z) (fun _ hk => ih hk) k (by omega)
  | succ a ih => exact step _ _ (a + z) (fun _ hk => ih hk) k (by omega)

theorem shell_total (q : Rat) (a z : Nat) : (sum fun k : Fin (a + z + 1) => shell q a z k.val) = 1 := by
  induction a with
  | zero =>
    induction z with
    | zero => show (1 : Rat) + 0 = 1; decide +kernel
    | succ z ih =>
      exact (addSite_total _ _ (0 + z) (shell_support q 0 z (by omega))).trans ih
  | succ a ih =>
    have e : a + 1 + z = a + z + 1 := by omega
    rw [e]
    exact (addSite_total _ _ (a + z) (shell_support q a z (by omega))).trans ih

/-- Landing exactly on the master: every mutated site flips back, every other site is kept. -/
theorem shell_zero (q : Rat) (a z : Nat) : shell q a z 0 = (1 - q) ^ a * q ^ z := by
  induction a with
  | zero =>
    induction z with
    | zero => rw [Rat.pow_zero, Rat.pow_zero]; show (1 : Rat) = _; grind
    | succ z ih => show (1 - (1 - q)) * shell q 0 z 0 = _; rw [ih, Rat.pow_succ]; grind
  | succ a ih => show (1 - q) * shell q a z 0 = _; rw [ih, Rat.pow_succ]; grind

/-- The shell model: class `s` holds all sequences at distance `s`. -/
def shellMat (L : Nat) (q : Rat) : Mat (L + 1) := fun k s => shell q s.val (L - s.val) k.val

theorem shellMat_nonneg {q : Rat} (h0 : 0 ≤ q) (h1 : q ≤ 1) (L : Nat) : Nonneg (shellMat L q) :=
  fun _ _ => shell_nonneg h0 h1 _ _ _

theorem shellMat_total (q : Rat) (L : Nat) (s : Fin (L + 1)) : (sum fun k => shellMat L q k s) = 1 := by
  have h := shell_total q s.val (L - s.val)
  have e : s.val + (L - s.val) = L := by have := s.isLt; omega
  rw [e] at h; exact h

theorem shellMat_master (q : Rat) (L : Nat) : shellMat L q 0 0 = q ^ L := by
  show shell q 0 (L - 0) 0 = _
  rw [shell_zero, Rat.pow_zero, Nat.sub_zero]; grind

/-- Back mutation into the master is at most `(1 - q) * q ^ (L - 1)`. -/
theorem shellMat_back {q : Rat} (h0 : 1 / 2 ≤ q) (h1 : q ≤ 1) {L : Nat} (s : Fin L) :
    shellMat L q 0 s.succ ≤ (1 - q) * q ^ (L - 1) := by
  show shell q (s.val + 1) (L - (s.val + 1)) 0 ≤ _
  rw [shell_zero, Rat.pow_succ]
  have hs := s.isLt
  have e : L - 1 = s.val + (L - (s.val + 1)) := by omega
  rw [e, pow_add]
  have a1 := pow_le_pow_left (show 0 ≤ 1 - q by grind) (show 1 - q ≤ q by grind) s.val
  have a2 : 0 ≤ q ^ (L - (s.val + 1)) * (1 - q) :=
    Rat.mul_nonneg (Rat.pow_nonneg (by grind)) (by grind)
  have := mul_le_right a1 a2
  grind

/-! ### Exact reduction of the sequence model -/

/-- Group a distribution on sequences by distance to the master. -/
def group (L : Nat) (x : List Bool → Rat) : Vec (L + 1) :=
  fun k => lsum (words L) fun s => if weight s = k.val then x s else 0

/-- One round of copying on sequences. -/
def wstep (L : Nat) (q A a : Rat) (x : List Bool → Rat) (t : List Bool) : Rat :=
  lsum (words L) (fun s => mutate q s t * ((if weight s = 0 then A else a) * x s))
    / lsum (words L) fun s => (if weight s = 0 then A else a) * x s

theorem lsum_by_weight (L : Nat) (f : List Bool → Rat) :
    (sum fun k : Fin (L + 1) => lsum (words L) fun s => if weight s = k.val then f s else 0)
      = lsum (words L) f := by
  rw [← lsum_sum]
  refine lsum_congr fun s hs => ?_
  have hlt : weight s < L + 1 := by have := weight_le s; rw [mem_words.1 hs] at this; omega
  have h := sum_ite_eq ⟨weight s, hlt⟩ fun _ : Fin (L + 1) => f s
  refine Eq.trans (sum_congr fun k => ?_) h
  by_cases hk : weight s = k.val
  · rw [ite_eq_left hk, ite_eq_left (Fin.ext hk.symm)]
  · rw [ite_eq_right hk, ite_eq_right fun h' => hk (by rw [h'])]

/-- The sequence model with `2 ^ L` types and the shell model with `L + 1` classes agree exactly. -/
theorem group_wstep (L : Nat) (q A a : Rat) {x : List Bool → Rat} (hx : lsum (words L) x = 1) :
    group L (wstep L q A a x) = qstep (shellMat L q) A a (group L x) := by
  let f : Nat → Rat := fun w => if w = 0 then A else a
  -- weighted sums over sequences, grouped by distance
  have key : ∀ g : Nat → Rat, lsum (words L) (fun s => g (weight s) * (f (weight s) * x s))
      = g 0 * (A * group L x 0) + sum fun j : Fin L => g (j.val + 1) * (a * group L x j.succ) := by
    intro g
    rw [← lsum_by_weight, sum_succ]
    have e : ∀ k : Fin (L + 1), lsum (words L)
        (fun s => if weight s = k.val then g (weight s) * (f (weight s) * x s) else 0)
        = g k.val * (f k.val * group L x k) := by
      intro k
      show _ = _ * (_ * lsum _ _)
      rw [← mul_lsum, ← mul_lsum]
      refine lsum_congr fun s _ => ?_
      by_cases h : weight s = k.val <;> simp [h]
    rw [e 0, sum_congr fun j : Fin L => e j.succ]
    have e3 : ∀ j : Fin L, f (j.val + 1) = a := fun j => ite_eq_right (by omega)
    show g 0 * (f 0 * _) + sum (fun j : Fin L => g (j.val + 1) * (f (j.val + 1) * _)) = _
    rw [sum_congr fun j : Fin L => by rw [e3 j]]
    rfl
  have htail : (sum fun j : Fin L => group L x j.succ) = 1 - group L x 0 := by
    have h1 : sum (group L x) = 1 := (lsum_by_weight L x).trans hx
    rw [sum_succ] at h1; grind
  have hmean : lsum (words L) (fun s => f (weight s) * x s)
      = A * group L x 0 + a * (1 - group L x 0) := by
    have h1 := key fun _ => 1
    rw [lsum_congr (g := fun s => f (weight s) * x s) fun s _ => Rat.one_mul _,
      sum_congr (g := fun j : Fin L => a * group L x j.succ) fun j => Rat.one_mul _, mul_sum, htail] at h1
    rw [h1]; grind
  funext k
  show lsum (words L) (fun t => if weight t = k.val then
    lsum (words L) (fun s => mutate q s t * (f (weight s) * x s)) / lsum (words L) (fun s => f (weight s) * x s)
    else 0) = _
  rw [hmean]
  generalize hm : A * group L x 0 + a * (1 - group L x 0) = m
  have e1 : lsum (words L) (fun t => if weight t = k.val then
      lsum (words L) (fun s => mutate q s t * (f (weight s) * x s)) / m else 0)
      = lsum (words L) (fun s => shell q (weight s) (L - weight s) k.val * (f (weight s) * x s)) * (1 / m) := by
    rw [← lsum_mul]
    have e2 : ∀ t, (if weight t = k.val then
        lsum (words L) (fun s => mutate q s t * (f (weight s) * x s)) / m else 0)
        = lsum (words L) fun s => (if weight t = k.val then mutate q s t else 0) *
          ((f (weight s) * x s) * (1 / m)) := by
      intro t
      by_cases h : weight t = k.val
      · simp only [h, ite_true]
        rw [show ∀ y : Rat, y / m = y * (1 / m) from fun y => by grind, ← lsum_mul]
        exact lsum_congr fun s _ => by grind
      · simp only [h, ite_false]
        rw [lsum_congr (g := fun _ => 0) fun s _ => Rat.zero_mul _, lsum_zero]
    rw [lsum_congr fun t _ => e2 t, lsum_comm]
    refine lsum_congr fun s hs => ?_
    rw [lsum_mul]
    have h1 := lumping q s k.val
    rw [mem_words.1 hs] at h1
    rw [h1]; grind
  rw [e1, key fun w => shell q w (L - w) k.val]
  have e4 : qstep (shellMat L q) A a (group L x) k
      = (shell q 0 (L - 0) k.val * (A * group L x 0) + sum fun j : Fin L =>
          shell q (j.val + 1) (L - (j.val + 1)) k.val * (a * group L x j.succ))
        / (A * group L x 0 + a * (1 - group L x 0)) := rfl
  rw [e4, hm]
  grind

/-! ### The transition in the shell model -/

section Transition
variable {L : Nat} {q A a : Rat}

/-- Below the threshold the master stays above every level smaller than the predicted one. -/
theorem shell_persists (ha : 0 < a) (hA : a < A) (h0 : 0 ≤ q) (h1 : q ≤ 1) (h : a < q ^ L * A)
    {x : Vec (L + 1)} (hx : Simplex x) (hx0 : 0 < x 0) {e : Rat} (he : 0 < e) :
    ∃ T, ∀ t, T ≤ t → masterLevel (q ^ L) A a - e < orbit (qstep (shellMat L q) A a) x t 0 := by
  have := master_persists (M := shellMat L q) ha hA (shellMat_nonneg h0 h1 L) (shellMat_total q L)
    (by rw [shellMat_master]; exact h) hx hx0 he
  rwa [shellMat_master] at this

/-- At and beyond the threshold the master ends below every level above `X`, where
`(A - a) X^2 ≥ a (1 - q) q^(L-1)`. -/
theorem shell_collapses (ha : 0 < a) (hA : a < A) (h0 : 1 / 2 ≤ q) (h1 : q ≤ 1) (h : q ^ L * A ≤ a)
    {X : Rat} (hX0 : 0 < X) (hX1 : (A - a) * X ≤ a)
    (hX : a * ((1 - q) * q ^ (L - 1)) ≤ (A - a) * (X * X)) {x : Vec (L + 1)} (hx : Simplex x) {e : Rat}
    (he : 0 < e) : ∃ T, ∀ t, T ≤ t → orbit (qstep (shellMat L q) A a) x t 0 < X + e :=
  master_collapses (M := shellMat L q) ha hA (shellMat_nonneg (by grind) h1 L) (shellMat_total q L)
    (by rw [shellMat_master]; exact h)
    (Rat.mul_nonneg (by grind) (Rat.pow_nonneg (by grind))) (fun s => shellMat_back h0 h1 s) hX0 hX1 hX hx he

end Transition

/-! ### Fast evaluation -/

/-- One site added to a table of probabilities. -/
def addSiteL (p : Rat) : Rat → List Rat → List Rat
  | c, [] => [c]
  | c, x :: l => (c + (1 - p) * x) :: addSiteL p (p * x) l

/-- The table of `freshShell q z`. -/
def freshShellL (q : Rat) : Nat → List Rat
  | 0 => [1]
  | z + 1 => addSiteL (1 - q) 0 (freshShellL q z)

/-- The table of `shell q a z`. -/
def shellL (q : Rat) : Nat → Nat → List Rat
  | 0, z => freshShellL q z
  | a + 1, z => addSiteL q 0 (shellL q a z)

theorem addSiteL_getD (p c : Rat) (l : List Rat) (k : Nat) :
    (addSiteL p c l).getD k 0 = (1 - p) * l.getD k 0 + if k = 0 then c else p * l.getD (k - 1) 0 := by
  induction l generalizing c k with
  | nil =>
    cases k with
    | zero => simp [addSiteL, Rat.zero_add]
    | succ k => simp [addSiteL, Rat.zero_add]
  | cons x l ih =>
    cases k with
    | zero => simp [addSiteL]; grind
    | succ k =>
      have := ih (p * x) k
      cases k with
      | zero => simp [addSiteL] at this ⊢; exact this
      | succ k => simp [addSiteL] at this ⊢; exact this

theorem addSiteL_eq {p : Rat} {l : List Rat} {f : Nat → Rat} (h : ∀ k, l.getD k 0 = f k) (k : Nat) :
    (addSiteL p 0 l).getD k 0 = addSite p f k := by
  rw [addSiteL_getD]
  cases k with
  | zero => rw [h]; simp only [addSite]; simp; grind
  | succ k => rw [h]; simp only [addSite]; simp; rw [← h k]; simp

theorem shellL_eq (q : Rat) (a z k : Nat) : (shellL q a z).getD k 0 = shell q a z k := by
  induction a generalizing k with
  | zero =>
    induction z generalizing k with
    | zero => cases k <;> simp [shellL, shell, freshShellL, freshShell]
    | succ z ih => exact addSiteL_eq ih k
  | succ a ih => exact addSiteL_eq ih k

end BioThreshold
