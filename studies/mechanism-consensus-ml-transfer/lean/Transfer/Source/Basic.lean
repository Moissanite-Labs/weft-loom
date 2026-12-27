/-
Counting and exact sums over finite index sets.
Everything in this project imports only `Init`.
-/
namespace MechanismConsensus

/-! ### Counting -/

/-- Number of indices below `n` that satisfy `p`. -/
def count {n : Nat} (p : Fin n → Bool) : Nat := (List.finRange n).countP p

theorem countP_split {α : Type} (p q : α → Bool) (l : List α) :
    l.countP p + l.countP q = l.countP (fun x => p x && q x) + l.countP (fun x => p x || q x) := by
  induction l with
  | nil => rfl
  | cons a l ih =>
    simp only [List.countP_cons]
    cases p a <;> cases q a <;> simp <;> omega

theorem countP_eq_imp {α : Type} {p q : α → Bool} {l : List α} (h : ∀ x ∈ l, p x → q x)
    (he : l.countP q ≤ l.countP p) : ∀ x ∈ l, q x → p x := by
  induction l with
  | nil => intro x hx; simp at hx
  | cons a l ih =>
    have hl := List.countP_mono_left (p := p) (q := q) (l := l) fun x hx => h x (List.mem_cons_of_mem _ hx)
    have ha := h a List.mem_cons_self
    simp only [List.countP_cons] at he
    intro x hx hq
    rcases List.mem_cons.1 hx with rfl | hx
    · cases hp : p x
      · simp [hp, hq] at he; omega
      · rfl
    · refine ih (fun x hx => h x (List.mem_cons_of_mem _ hx)) ?_ x hx hq
      cases hp : p a <;> cases hq' : q a <;> simp_all <;> omega

theorem count_le {n : Nat} (p : Fin n → Bool) : count p ≤ n := by
  have := List.countP_le_length (p := p) (l := List.finRange n)
  simpa [count] using this

theorem count_mono {n : Nat} {p q : Fin n → Bool} (h : ∀ i, p i = true → q i = true) :
    count p ≤ count q := List.countP_mono_left fun x _ => h x

theorem count_congr {n : Nat} {p q : Fin n → Bool} (h : ∀ i, p i = q i) : count p = count q := by
  rw [show p = q from funext h]

theorem count_split {n : Nat} (p q : Fin n → Bool) :
    count p + count q = count (fun i => p i && q i) + count (fun i => p i || q i) :=
  countP_split p q _

theorem count_all (n : Nat) : count (fun _ : Fin n => true) = n := by simp [count]

theorem count_none (n : Nat) : count (fun _ : Fin n => false) = 0 := by simp [count]

theorem count_not {n : Nat} (p : Fin n → Bool) : count p + count (fun i => !p i) = n := by
  have h := count_split p fun i => !p i
  rw [count_congr (p := fun i => p i && !p i) (q := fun _ => false) (by intro i; cases p i <;> rfl),
    count_congr (p := fun i => p i || !p i) (q := fun _ => true) (by intro i; cases p i <;> rfl),
    count_all, count_none] at h
  omega

theorem count_pos {n : Nat} {p : Fin n → Bool} : 0 < count p ↔ ∃ i, p i = true := by
  simp [count]

theorem count_eq_zero {n : Nat} {p : Fin n → Bool} : count p = 0 ↔ ∀ i, p i = false := by
  simp [count]

theorem count_eq_all {n : Nat} {p : Fin n → Bool} (h : ∀ i, p i = true) : count p = n := by
  rw [count_congr (q := fun _ => true) h, count_all]

/-- Two sets whose sizes add up to more than `n` overlap by at least the excess. -/
theorem count_overlap {n : Nat} (p q : Fin n → Bool) :
    count p + count q ≤ n + count (fun i => p i && q i) := by
  have := count_split p q
  have := count_le fun i => p i || q i
  omega

theorem count_or_le {n : Nat} (p q : Fin n → Bool) :
    count (fun i => p i || q i) ≤ count p + count q := by
  have := count_split p q
  omega

theorem count_eq_imp {n : Nat} {p q : Fin n → Bool} (h : ∀ i, p i = true → q i = true)
    (he : count q ≤ count p) (i : Fin n) : q i = true → p i = true :=
  countP_eq_imp (fun x _ => h x) he i (List.mem_finRange i)

theorem count_single {n : Nat} (i : Fin n) : count (fun j => decide (j = i)) = 1 := by
  have h : (List.finRange n).count i = 1 :=
    (List.nodup_finRange n).count.trans (ite_eq_left (List.mem_finRange i))
  rw [← h]
  exact List.countP_congr fun x _ => by simp

theorem count_succ {n : Nat} (p : Fin (n + 1) → Bool) :
    count p = (if p 0 then 1 else 0) + count fun i => p i.succ := by
  simp only [count, List.finRange_succ, List.countP_cons, List.countP_map]
  rw [Nat.add_comm]; rfl

/-- The number of indices below a bound. -/
theorem count_lt {n k : Nat} (h : k ≤ n) : count (fun i : Fin n => decide (i.val < k)) = k := by
  induction n generalizing k with
  | zero => simp [count]; omega
  | succ n ih =>
    rw [count_succ]
    cases k with
    | zero => simp [count]
    | succ k =>
      rw [count_congr (q := fun i : Fin n => decide (i.val < k)) (by intro i; simp), ih (by omega)]
      simp; omega

/-- Different entries of a list have different positions. -/
theorem idxOf_inj {α : Type} [BEq α] [LawfulBEq α] {l : List α} {a b : α} (ha : a ∈ l)
    (h : l.idxOf a = l.idxOf b) : a = b := by
  have h1 := List.idxOf_lt_length_of_mem ha
  have h2 : l.idxOf b < l.length := h ▸ h1
  rw [← List.getElem_idxOf h1, ← List.getElem_idxOf h2]
  simp [h]

/-! ### Sums of whole numbers -/

/-- Sum of whole numbers over all indices. -/
def total {n : Nat} (f : Fin n → Nat) : Nat := ((List.finRange n).map f).sum

theorem total_add {n : Nat} (f g : Fin n → Nat) : total f + total g = total fun i => f i + g i := by
  simp only [total]
  induction List.finRange n with
  | nil => rfl
  | cons a l ih => simp only [List.map_cons, List.sum_cons]; omega

theorem total_le {n : Nat} {f g : Fin n → Nat} (h : ∀ i, f i ≤ g i) : total f ≤ total g := by
  simp only [total]
  induction List.finRange n with
  | nil => exact Nat.le_refl _
  | cons a l ih => simp only [List.map_cons, List.sum_cons]; have := h a; omega

theorem total_const {n : Nat} (c : Nat) : total (fun _ : Fin n => c) = n * c := by
  have : ∀ l : List (Fin n), (l.map fun _ => c).sum = l.length * c := by
    intro l
    induction l with
    | nil => simp
    | cons a l ih => simp only [List.map_cons, List.sum_cons, List.length_cons, ih, Nat.succ_mul]; omega
  simp [total, this]

theorem total_lt {n : Nat} {f g : Fin n → Nat} (h : ∀ i, f i ≤ g i) {i : Fin n} (hi : f i < g i) :
    total f < total g := by
  have key : ∀ l : List (Fin n), i ∈ l → (l.map f).sum < (l.map g).sum := by
    intro l
    induction l with
    | nil => intro h; simp at h
    | cons a l ih =>
      intro hm
      have hl : (l.map f).sum ≤ (l.map g).sum := by
        clear ih hm
        induction l with
        | nil => exact Nat.le_refl _
        | cons a l ih => simp only [List.map_cons, List.sum_cons]; have := h a; omega
      simp only [List.map_cons, List.sum_cons]
      have := h a
      rcases List.mem_cons.1 hm with rfl | hm
      · omega
      · have := ih hm; omega
  exact key _ (List.mem_finRange i)

/-! ### Sums of fractions -/

/-- Sum over all indices below `n`. -/
def sum : {n : Nat} → (Fin n → Rat) → Rat
  | 0, _ => 0
  | _ + 1, f => f 0 + sum fun i => f i.succ

theorem sum_congr {n : Nat} {f g : Fin n → Rat} (h : ∀ i, f i = g i) : sum f = sum g := by
  rw [show f = g from funext h]

theorem sum_zero (n : Nat) : sum (fun _ : Fin n => 0) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [sum]; rw [ih]; grind

theorem sum_add {n : Nat} (f g : Fin n → Rat) : sum (fun i => f i + g i) = sum f + sum g := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum]; rw [ih]; grind

theorem sum_sub {n : Nat} (f g : Fin n → Rat) : sum (fun i => f i - g i) = sum f - sum g := by
  induction n with
  | zero => simp only [sum]; grind
  | succ n ih => simp only [sum]; rw [ih]; grind

theorem sum_mul {n : Nat} (c : Rat) (f : Fin n → Rat) : sum (fun i => c * f i) = c * sum f := by
  induction n with
  | zero => simp [sum]
  | succ n ih => simp only [sum]; rw [ih]; grind

theorem sum_le {n : Nat} {f g : Fin n → Rat} (h : ∀ i, f i ≤ g i) : sum f ≤ sum g := by
  induction n with
  | zero => exact Rat.le_refl
  | succ n ih =>
    simp only [sum]
    have := ih fun i => h i.succ
    have := h 0
    grind

theorem sum_nonneg {n : Nat} {f : Fin n → Rat} (h : ∀ i, 0 ≤ f i) : 0 ≤ sum f := by
  have := sum_le h
  rwa [sum_zero] at this

theorem sum_const {n : Nat} (c : Rat) : sum (fun _ : Fin n => c) = n * c := by
  induction n with
  | zero => simp [sum]
  | succ n ih => simp only [sum]; rw [ih, Rat.natCast_add]; simp; grind

/-- Sum over all indices except `i`. -/
def others {n : Nat} (i : Fin n) (f : Fin n → Rat) : Rat := sum fun j => if j = i then 0 else f j

theorem others_congr {n : Nat} {i : Fin n} {f g : Fin n → Rat} (h : ∀ j, j ≠ i → f j = g j) :
    others i f = others i g := sum_congr fun j => by by_cases hj : j = i <;> simp [hj, h]

theorem sum_ite_eq {n : Nat} (i : Fin n) (c : Rat) : sum (fun j => if j = i then c else 0) = c := by
  induction n with
  | zero => exact i.elim0
  | succ n ih =>
    simp only [sum]
    by_cases h : i = 0
    · subst h
      rw [sum_congr (g := fun _ => 0) (by intro j; simp [Fin.succ_ne_zero]), sum_zero]
      simp; grind
    · obtain ⟨k, rfl⟩ : ∃ k : Fin n, i = k.succ := ⟨i.pred h, by simp⟩
      rw [sum_congr (g := fun j => if j = k then c else 0) (by intro j; simp), ih]
      simp [Ne.symm (Fin.succ_ne_zero k)]; grind

theorem sum_others {n : Nat} (i : Fin n) (f : Fin n → Rat) : sum f = f i + others i f := by
  rw [others, ← sum_ite_eq i (f i), ← sum_add]
  exact sum_congr fun j => by by_cases h : j = i <;> simp [h] <;> grind

theorem others_nonneg {n : Nat} {i : Fin n} {f : Fin n → Rat} (h : ∀ j, 0 ≤ f j) : 0 ≤ others i f :=
  sum_nonneg fun j => by by_cases hj : j = i <;> simp [hj, h]

/-- Adding up, over all agents, what the others have counts everybody `n - 1` times. -/
theorem sum_others_all {n : Nat} (f : Fin n → Rat) : sum (fun i => others i f) = (n - 1) * sum f := by
  have h : ∀ i, others i f = sum f - f i := fun i => by have := sum_others i f; grind
  rw [sum_congr h, sum_sub, sum_const]; grind

/-! ### Changing one entry -/

/-- Replace the entry of `i` by `x`. -/
def update {n : Nat} {α : Type} (f : Fin n → α) (i : Fin n) (x : α) : Fin n → α :=
  fun j => if j = i then x else f j

@[simp] theorem update_self {n : Nat} {α : Type} (f : Fin n → α) (i : Fin n) (x : α) :
    update f i x i = x := by simp [update]

theorem update_ne {n : Nat} {α : Type} (f : Fin n → α) {i j : Fin n} (x : α) (h : j ≠ i) :
    update f i x j = f j := by simp [update, h]

/-! ### Largest value -/

/-- Largest value of a function on a nonempty index set. -/
def top : {k : Nat} → (Fin (k + 1) → Rat) → Rat
  | 0, f => f 0
  | _ + 1, f => max (f 0) (top fun i => f i.succ)

theorem le_top {k : Nat} (f : Fin (k + 1) → Rat) (i : Fin (k + 1)) : f i ≤ top f := by
  induction k with
  | zero => rw [show i = 0 by omega]; exact Rat.le_refl
  | succ k ih =>
    simp only [top]
    by_cases h : i = 0
    · subst h; grind
    · have h' : i = (i.pred h).succ := by simp
      have := ih (fun i => f i.succ) (i.pred h)
      rw [← h'] at this
      grind

theorem top_attained {k : Nat} (f : Fin (k + 1) → Rat) : ∃ i, f i = top f := by
  induction k with
  | zero => exact ⟨0, rfl⟩
  | succ k ih =>
    obtain ⟨i, hi⟩ := ih fun i => f i.succ
    simp only [top]
    by_cases h : f 0 ≤ top fun i => f i.succ
    · exact ⟨i.succ, by rw [hi]; grind⟩
    · exact ⟨0, by grind⟩

theorem top_le {k : Nat} {f : Fin (k + 1) → Rat} {c : Rat} (h : ∀ i, f i ≤ c) : top f ≤ c := by
  obtain ⟨i, hi⟩ := top_attained f
  rw [← hi]; exact h i

theorem top_congr {k : Nat} {f g : Fin (k + 1) → Rat} (h : ∀ i, f i = g i) : top f = top g := by
  rw [show f = g from funext h]

end MechanismConsensus
