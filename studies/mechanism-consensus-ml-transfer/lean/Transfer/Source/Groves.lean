import Transfer.Source.Basic
/-
Payments that make truth-telling optimal: Groves mechanisms, their uniqueness, the Clarke rule, and the
impossibility of balancing the budget.
-/
namespace MechanismConsensus

/-- How much an agent values each of `k` outcomes. -/
abbrev Value (k : Nat) := Fin k → Rat

/-- One reported value function for each agent. -/
abbrev Bids (n k : Nat) := Fin n → Value k

/-- Total reported value of an outcome. -/
def welfare {n k : Nat} (b : Bids n k) (x : Fin k) : Rat := sum fun i => b i x

/-- What the others report for an outcome. -/
def rivals {n k : Nat} (b : Bids n k) (i : Fin n) (x : Fin k) : Rat := others i fun j => b j x

/-- An outcome and a payment by each agent, for every list of reports. -/
structure Mechanism (n k : Nat) where
  pick : Bids n k → Fin k
  pay : Bids n k → Fin n → Rat

/-- Net benefit of agent `i` with true values `v` when the reports are `b`. -/
def Mechanism.utility {n k : Nat} (M : Mechanism n k) (v : Value k) (b : Bids n k) (i : Fin n) : Rat :=
  v (M.pick b) - M.pay b i

/-- No outcome is ever worse than zero for the agent. -/
def Nonneg {k : Nat} (v : Value k) : Prop := ∀ x, 0 ≤ v x

/-- All reports satisfy `D`. -/
def All {n k : Nat} (D : Value k → Prop) (b : Bids n k) : Prop := ∀ i, D (b i)

/-- The outcome has the largest total value for all reports in `D`. -/
def Mechanism.Efficient {n k : Nat} (D : Value k → Prop) (M : Mechanism n k) : Prop :=
  ∀ b, All D b → ∀ x, welfare b x ≤ welfare b (M.pick b)

/-- Truth is a dominant strategy: whatever the others report, no false report is better. -/
def Mechanism.Truthful {n k : Nat} (D : Value k → Prop) (M : Mechanism n k) : Prop :=
  ∀ b, All D b → ∀ i r, D r → M.utility (b i) (update b i r) i ≤ M.utility (b i) b i

/-- Truthful agents never lose by taking part. -/
def Mechanism.Rational {n k : Nat} (D : Value k → Prop) (M : Mechanism n k) : Prop :=
  ∀ b, All D b → ∀ i, 0 ≤ M.utility (b i) b i

/-- All payments add up to zero. -/
def Mechanism.Balanced {n k : Nat} (D : Value k → Prop) (M : Mechanism n k) : Prop :=
  ∀ b, All D b → sum (M.pay b) = 0

/-- Payments of Groves form: a term that ignores the agent's own report, minus the value the outcome has
for the others. -/
def Mechanism.Groves {n k : Nat} (M : Mechanism n k) : Prop :=
  ∃ h : Fin n → Bids n k → Rat, (∀ i b r, h i (update b i r) = h i b) ∧
    ∀ b i, M.pay b i = h i b - rivals b i (M.pick b)

section
variable {n k : Nat}

theorem welfare_split (b : Bids n k) (i : Fin n) (x : Fin k) : welfare b x = b i x + rivals b i x :=
  sum_others i _

theorem rivals_update (b : Bids n k) (i : Fin n) (r : Value k) (x : Fin k) :
    rivals (update b i r) i x = rivals b i x :=
  others_congr fun j hj => by rw [update_ne _ _ hj]

theorem welfare_update (b : Bids n k) (i : Fin n) (r : Value k) (x : Fin k) :
    welfare (update b i r) x = r x + rivals b i x := by
  rw [welfare_split _ i, update_self, rivals_update]

theorem rivals_nonneg {b : Bids n k} (hb : All Nonneg b) (i : Fin n) (x : Fin k) : 0 ≤ rivals b i x :=
  others_nonneg fun j => hb j x

theorem update_all {D : Value k → Prop} {b : Bids n k} (hb : All D b) (i : Fin n) {r : Value k}
    (hr : D r) : All D (update b i r) := by
  intro j
  by_cases hj : j = i
  · subst hj; simpa using hr
  · rw [update_ne _ _ hj]; exact hb j

theorem update_update (b : Bids n k) (i : Fin n) (r s : Value k) :
    update (update b i r) i s = update b i s := by
  funext j
  by_cases hj : j = i
  · subst hj; simp
  · simp [update_ne _ _ hj]

theorem update_eq (b : Bids n k) (i : Fin n) : update b i (b i) = b := by
  funext j
  by_cases hj : j = i
  · subst hj; simp
  · simp [update_ne _ _ hj]

/-- **Groves mechanisms are truthful**: with an efficient outcome and Groves payments, truth is a dominant
strategy, on any domain of values. -/
theorem groves_truthful {D : Value k → Prop} {M : Mechanism n k} (he : M.Efficient D) (hg : M.Groves) :
    M.Truthful D := by
  obtain ⟨h, h1, h2⟩ := hg
  intro b hb i r _
  have h3 := he b hb (M.pick (update b i r))
  rw [welfare_split b i, welfare_split b i] at h3
  simp only [Mechanism.utility, h2, h1, rivals_update]
  grind

/-- An outcome of largest total value exists. -/
theorem exists_efficient (n k : Nat) :
    ∃ pick : Bids n (k + 1) → Fin (k + 1), ∀ b x, welfare b x ≤ welfare b (pick b) := by
  have h := fun b : Bids n (k + 1) => top_attained (welfare b)
  exact ⟨fun b => (h b).choose, fun b x => by rw [(h b).choose_spec]; exact le_top _ x⟩

/-! ### The Clarke rule -/

/-- Each agent pays what the others lose because of the agent's report. -/
def clarke (pick : Bids n (k + 1) → Fin (k + 1)) : Mechanism n (k + 1) where
  pick := pick
  pay b i := top (rivals b i) - rivals b i (pick b)

theorem clarke_groves (pick : Bids n (k + 1) → Fin (k + 1)) : (clarke pick).Groves :=
  ⟨fun i b => top (rivals b i), fun i b r => top_congr fun x => rivals_update b i r x, fun _ _ => rfl⟩

theorem clarke_truthful {D : Value (k + 1) → Prop} {pick : Bids n (k + 1) → Fin (k + 1)}
    (he : (clarke pick).Efficient D) : (clarke pick).Truthful D := groves_truthful he (clarke_groves pick)

/-- Nobody is ever paid. -/
theorem clarke_pay_nonneg (pick : Bids n (k + 1) → Fin (k + 1)) (b : Bids n (k + 1)) (i : Fin n) :
    0 ≤ (clarke pick).pay b i := by
  have := le_top (rivals b i) (pick b)
  simp only [clarke]; grind

/-- **No deficit**: the payments never add up to less than zero. -/
theorem clarke_no_deficit (pick : Bids n (k + 1) → Fin (k + 1)) (b : Bids n (k + 1)) :
    0 ≤ sum ((clarke pick).pay b) := sum_nonneg fun i => clarke_pay_nonneg pick b i

/-- An agent pays something iff the others would rather have had a different outcome. -/
theorem clarke_pay_pos_iff (pick : Bids n (k + 1) → Fin (k + 1)) (b : Bids n (k + 1)) (i : Fin n) :
    0 < (clarke pick).pay b i ↔ ∃ x, rivals b i (pick b) < rivals b i x := by
  simp only [clarke]
  constructor
  · intro h
    obtain ⟨x, hx⟩ := top_attained (rivals b i)
    exact ⟨x, by rw [hx]; grind⟩
  · rintro ⟨x, hx⟩
    have := le_top (rivals b i) x
    grind

/-- **Individual rationality**: with values that are never negative, truthful agents never lose. -/
theorem clarke_rational {pick : Bids n (k + 1) → Fin (k + 1)} (he : (clarke pick).Efficient Nonneg) :
    (clarke pick).Rational Nonneg := by
  intro b hb i
  obtain ⟨x, hx⟩ := top_attained (rivals b i)
  have h1 := he b hb x
  rw [welfare_split b i, welfare_split b i] at h1
  have h2 := hb i x
  simp only [Mechanism.utility, clarke] at h1 ⊢
  grind

/-- The surplus that leaves the group. -/
theorem clarke_surplus (pick : Bids n (k + 1) → Fin (k + 1)) (b : Bids n (k + 1)) :
    sum ((clarke pick).pay b) = sum (fun i => top (rivals b i)) - (n - 1) * welfare b (pick b) := by
  simp only [clarke, sum_sub, welfare, ← sum_others_all]
  rfl

/-- Outcome 0 costs agent 0 one unit and is worth 2 to agent 1. -/
def harmful : Bids 2 2 := fun i x => if x = 0 then if i = 0 then -1 else 2 else 0

/-- Values below zero break individual rationality: agent 0 is hurt and gets nothing for it. -/
theorem nonneg_needed {pick : Bids 2 2 → Fin 2} (he : (clarke pick).Efficient fun _ => True) :
    (clarke pick).utility (harmful 0) harmful 0 = -1 := by
  have h0 : pick harmful = 0 := by
    apply Classical.byContradiction
    intro hne
    have h := he harmful (fun _ => trivial) 0
    rw [show (clarke pick).pick harmful = 1 from (show pick harmful = 1 by omega)] at h
    revert h
    decide +kernel
  simp only [Mechanism.utility, clarke, h0]
  decide +kernel

/-- **Sealed-bid auction**: when outcome `x` gives one item to agent `x`, the winner pays the highest losing
bid and the others pay nothing. -/
theorem vickrey (bid : Fin (k + 1) → Rat) (hbid : ∀ i, 0 ≤ bid i)
    {pick : Bids (k + 1) (k + 1) → Fin (k + 1)}
    (he : (clarke pick).Efficient Nonneg) (i : Fin (k + 1)) :
    let b : Bids (k + 1) (k + 1) := fun j x => if x = j then bid j else 0
    (∀ x, bid x ≤ bid (pick b)) ∧
    (clarke pick).pay b i = if i = pick b then top (fun j => if j = i then 0 else bid j) else 0 := by
  intro b
  have hr : ∀ j x, rivals b j x = if x = j then 0 else bid x := by
    intro j x
    have h1 : welfare b x = bid x := by
      rw [welfare, sum_congr (g := fun l => if l = x then bid x else 0), sum_ite_eq]
      intro l; by_cases hl : x = l <;> simp [b, hl, Ne.symm, eq_comm]
    have h2 := welfare_split b j x
    by_cases hx : x = j <;> simp [b, hx] at h1 h2 ⊢ <;> grind
  have hb : All Nonneg b := fun j x => by simp only [b]; split; exact hbid j; exact Rat.le_refl
  have hw : ∀ x, bid x ≤ bid (pick b) := fun x => by
    have h1 : ∀ x, welfare b x = bid x := fun x => by
      have := welfare_split b x x
      rw [hr] at this; simp [b] at this; grind
    have := he b hb x
    rwa [h1, h1] at this
  refine ⟨hw, ?_⟩
  have h3 : top (rivals b i) = top fun j => if j = i then 0 else bid j := top_congr fun x => hr i x
  simp only [clarke, h3, hr]
  by_cases hi : i = pick b
  · simp [← hi]; grind
  · simp only [ite_eq_right hi, ite_eq_right (Ne.symm hi)]
    have h4 := le_top (fun j => if j = i then 0 else bid j) (pick b)
    have h5 : top (fun j => if j = i then 0 else bid j) ≤ bid (pick b) := top_le fun j => by
      split
      · exact hbid _
      · exact hw j
    simp only [ite_eq_right (Ne.symm hi)] at h4
    grind

/-! ### Uniqueness of the payments -/

/-- **Only Groves payments work**: if an efficient mechanism is truthful for all values that are not
negative, then payment plus value for the others does not depend on the agent's own report. -/
theorem groves_unique {M : Mechanism n (k + 1)} (he : M.Efficient Nonneg) (ht : M.Truthful Nonneg)
    {b : Bids n (k + 1)} (hb : All Nonneg b) (i : Fin n) {r : Value (k + 1)} (hr : Nonneg r) :
    M.pay (update b i r) i + rivals b i (M.pick (update b i r)) = M.pay b i + rivals b i (M.pick b) := by
  have key : ∀ {b : Bids n (k + 1)} {r : Value (k + 1)}, All Nonneg b → Nonneg r →
      M.pay (update b i r) i + rivals b i (M.pick (update b i r)) ≤ M.pay b i + rivals b i (M.pick b) := by
    intro b r hb hr
    have hc := update_all hb i hr
    have back : update (update b i r) i (b i) = b := by rw [update_update, update_eq]
    by_cases hsame : M.pick (update b i r) = M.pick b
    · have h1 := ht _ hc i (b i) (hb i)
      simp only [Mechanism.utility, update_self, back, hsame] at h1 ⊢
      grind
    · apply Rat.not_lt.1
      intro hlt
      -- a report that makes the second outcome just barely the best one
      let K := top (rivals b i)
      let e := (M.pay (update b i r) i + rivals b i (M.pick (update b i r))
        - (M.pay b i + rivals b i (M.pick b))) / 2
      have hepos : 0 < e := by grind
      let s : Value (k + 1) := fun x => if x = M.pick b then K - rivals b i x
        else if x = M.pick (update b i r) then K - rivals b i x + e else 0
      have hK : ∀ x, rivals b i x ≤ K := le_top _
      have hs : Nonneg s := by
        intro x
        have := hK x
        simp only [s]
        split
        · grind
        · split
          · grind
          · exact Rat.le_refl
      have hd := update_all hb i hs
      have hpick : M.pick (update b i s) = M.pick (update b i r) := by
        apply Classical.byContradiction
        intro hne
        have h1 := he _ hd (M.pick (update b i r))
        rw [welfare_update, welfare_update] at h1
        have h2 := hK (M.pick (update b i s))
        simp only [s, ite_eq_right hsame, ite_true, ite_eq_right hne] at h1
        split at h1 <;> grind
      -- the agent with values `s` could report the old values
      have h1 := ht _ hd i (b i) (hb i)
      rw [update_update, update_eq] at h1
      -- the agent with values `r` could report `s`
      have h2 := ht _ hc i s hs
      rw [update_update] at h2
      simp only [Mechanism.utility, update_self, hpick, s, ite_true, ite_eq_right hsame] at h1 h2
      grind
  have h1 := key hb hr
  have h2 := key (update_all hb i hr) (hb i)
  rw [update_update, update_eq, rivals_update, rivals_update] at h2
  exact Rat.le_antisymm h1 h2

/-- **The Clarke rule raises the most**: no efficient, truthful and individually rational mechanism
charges anybody more. -/
theorem clarke_largest {M : Mechanism n (k + 1)} (he : M.Efficient Nonneg) (ht : M.Truthful Nonneg)
    (hr : M.Rational Nonneg) {b : Bids n (k + 1)} (hb : All Nonneg b) (i : Fin n) :
    M.pay b i ≤ (clarke M.pick).pay b i := by
  have hz : Nonneg (fun _ : Fin (k + 1) => (0 : Rat)) := fun _ => Rat.le_refl
  have h1 := groves_unique he ht hb i hz
  have h2 := hr _ (update_all hb i hz) i
  have h3 := le_top (rivals b i) (M.pick (update b i fun _ => 0))
  simp only [Mechanism.utility, update_self, clarke] at h2 ⊢
  grind

/-! ### No balanced budget -/

/-- Put `a` in front of a list of `n` entries. -/
def push {α : Type} (a : α) (s : Fin n → α) : Fin (n + 1) → α := fun i =>
  if h : i = 0 then a else s (i.pred h)

@[simp] theorem push_zero {α : Type} (a : α) (s : Fin n → α) : push a s 0 = a := by simp [push]
@[simp] theorem push_succ {α : Type} (a : α) (s : Fin n → α) (i : Fin n) : push a s i.succ = s i := by
  simp [push, Fin.succ_ne_zero]

/-- Alternating sum over all choices of `n` switches. -/
def alternating : {n : Nat} → ((Fin n → Bool) → Rat) → Rat
  | 0, g => g fun i => i.elim0
  | _ + 1, g => alternating (fun s => g (push true s)) - alternating fun s => g (push false s)

theorem alternating_congr {g g' : (Fin n → Bool) → Rat} (h : ∀ s, g s = g' s) :
    alternating g = alternating g' := by rw [show g = g' from funext h]

theorem alternating_zero : alternating (fun _ : Fin n → Bool => 0) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [alternating, ih]; grind

theorem alternating_add (g g' : (Fin n → Bool) → Rat) :
    alternating (fun s => g s + g' s) = alternating g + alternating g' := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [alternating]; rw [ih, ih]; grind

theorem alternating_mul (c : Rat) (g : (Fin n → Bool) → Rat) :
    alternating (fun s => c * g s) = c * alternating g := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [alternating]; rw [ih, ih]; grind

/-- The alternating sum forgets every function that ignores one of the switches. -/
theorem alternating_ignores {g : (Fin n → Bool) → Rat} (i : Fin n)
    (h : ∀ s x, g (update s i x) = g s) : alternating g = 0 := by
  induction n with
  | zero => exact i.elim0
  | succ n ih =>
    simp only [alternating]
    by_cases hi : i = 0
    · subst hi
      rw [alternating_congr (g := fun s => g (push true s)) (g' := fun s => g (push false s))]
      · grind
      · intro s
        rw [← h (push false s) true]
        congr 1
        funext j
        by_cases hj : j = 0
        · subst hj; simp
        · rw [update_ne _ _ hj]; simp [push, hj]
    · have hs : ∀ a, alternating (fun s => g (push a s)) = 0 := fun a => by
        refine ih (i.pred hi) fun s x => ?_
        rw [← h (push a s) x]
        congr 1
        funext j
        by_cases hj : j = 0
        · subst hj; rw [update_ne _ _ (Ne.symm hi)]; simp
        · by_cases hji : j = i
          · subst hji; simp [push, hj]
          · rw [update_ne _ _ hji]
            simp only [push, hj, dite_false]
            exact update_ne _ _ fun e => hji (by simpa using congrArg Fin.succ e)
      rw [hs, hs]; grind

theorem alternating_sum {l : Nat} (g : Fin l → (Fin n → Bool) → Rat) :
    alternating (fun s => sum fun i => g i s) = sum fun i => alternating (g i) := by
  induction l with
  | zero => exact alternating_zero
  | succ l ih => simp only [sum]; rw [alternating_add, ih]

/-- The indicator of "all switches on" has alternating sum 1. -/
theorem alternating_all : alternating (fun s : Fin n → Bool => if ∀ i, s i = true then 1 else 0) = 1 := by
  induction n with
  | zero => simp [alternating]
  | succ n ih =>
    simp only [alternating]
    rw [alternating_congr (g := fun s => if ∀ i, push true s i = true then (1 : Rat) else 0)
      (g' := fun s => if ∀ i, s i = true then 1 else 0), ih,
      alternating_congr (g := fun s => if ∀ i, push false s i = true then (1 : Rat) else 0)
      (g' := fun _ => 0), alternating_zero]
    · grind
    · intro s
      exact ite_eq_right fun h => by simpa using h 0
    · intro s
      refine ite_congr (propext ⟨fun h i => by simpa using h i.succ, fun h i => ?_⟩) (fun _ => rfl) fun _ => rfl
      by_cases hi : i = 0
      · subst hi; simp
      · simp [push, hi, h]

/-- Agent 0 always values outcome 0 at `n - 1`; agent `i` values outcome 1 at 1 or 0. -/
def switched (n k : Nat) (s : Fin n → Bool) : Bids n (k + 2) := fun i x =>
  if x.val = 1 then (if s i then 1 else 0) else if x.val = 0 ∧ i.val = 0 then n - 1 else 0

theorem switched_nonneg (hn : 1 ≤ n) (s : Fin n → Bool) : All Nonneg (switched n k s) := by
  intro i x
  have : (1 : Rat) ≤ n := by exact_mod_cast hn
  simp only [switched]
  split
  · split <;> grind
  · split <;> grind

theorem switched_welfare (hn : 1 ≤ n) (s : Fin n → Bool) {x : Fin (k + 2)}
    (hx : ∀ y, welfare (switched n k s) y ≤ welfare (switched n k s) x) :
    welfare (switched n k s) x = (n - 1) + if ∀ i, s i = true then 1 else 0 := by
  have h0 : welfare (switched n k s) ⟨0, by omega⟩ = n - 1 := by
    rw [welfare, sum_congr (g := fun i => if i = ⟨0, hn⟩ then (n : Rat) - 1 else 0), sum_ite_eq]
    intro i; simp [switched, Fin.ext_iff]
  have h1 : ∀ s : Fin n → Bool, welfare (switched n k s) ⟨1, by omega⟩ = sum fun i => if s i then 1 else 0 := by
    intro s; exact sum_congr fun i => by simp [switched]
  have h2 : ∀ y : Fin (k + 2), 2 ≤ y.val → welfare (switched n k s) y = 0 := by
    intro y hy
    rw [welfare, sum_congr (g := fun _ => 0), sum_zero]
    intro i; simp only [switched]
    rw [ite_eq_right (by omega), ite_eq_right (by omega)]
  have hn' : (1 : Rat) ≤ n := by exact_mod_cast hn
  by_cases hall : ∀ i, s i = true
  · have h3 : (sum fun i => if s i then (1 : Rat) else 0) = n := by
      rw [sum_congr (g := fun _ => 1) (by intro i; simp [hall i]), sum_const]; grind
    have h4 := hx ⟨1, by omega⟩
    rw [h1, h3] at h4
    rw [ite_eq_left hall]
    rcases Nat.lt_or_ge x.val 2 with hx2 | hx2
    · rcases Nat.lt_or_ge x.val 1 with hx1 | hx1
      · rw [show x = ⟨0, by omega⟩ from Fin.ext (show x.val = 0 by omega), h0] at h4 ⊢; grind
      · rw [show x = ⟨1, by omega⟩ from Fin.ext (show x.val = 1 by omega), h1, h3]; grind
    · rw [h2 x hx2] at h4; grind
  · have h3 : (sum fun i => if s i then (1 : Rat) else 0) ≤ n - 1 := by
      obtain ⟨i, hi⟩ := Classical.not_forall.1 hall
      have h5 := sum_others i fun i => if s i then (1 : Rat) else 0
      have h6 := sum_others i fun _ : Fin n => (1 : Rat)
      have h7 : others i (fun i => if s i then (1 : Rat) else 0) ≤ others i fun _ => 1 :=
        sum_le fun j => by split <;> (try split) <;> grind
      rw [sum_const] at h6
      simp only [hi] at h5
      simp at h5; grind
    have h4 := hx ⟨0, by omega⟩
    rw [h0] at h4
    rw [ite_eq_right hall]
    rcases Nat.lt_or_ge x.val 2 with hx2 | hx2
    · rcases Nat.lt_or_ge x.val 1 with hx1 | hx1
      · rw [show x = ⟨0, by omega⟩ from Fin.ext (show x.val = 0 by omega), h0]; grind
      · rw [show x = ⟨1, by omega⟩ from Fin.ext (show x.val = 1 by omega), h1] at h4 ⊢; grind
    · rw [h2 x hx2] at h4 ⊢; grind

/-- **Green-Laffont impossibility**: for `n >= 2` agents and at least two outcomes, no mechanism is
efficient, truthful and balanced for all values that are not negative. Individual rationality is not
even needed. -/
theorem no_balanced_mechanism (hn : 2 ≤ n) (M : Mechanism n (k + 2)) :
    ¬ (M.Efficient Nonneg ∧ M.Truthful Nonneg ∧ M.Balanced Nonneg) := by
  rintro ⟨he, ht, hbal⟩
  have hsw := fun s => switched_nonneg (k := k) (show 1 ≤ n by omega) s
  let g : Fin n → (Fin n → Bool) → Rat := fun i s =>
    M.pay (switched n k s) i + rivals (switched n k s) i (M.pick (switched n k s))
  have hg : ∀ i s x, g i (update s i x) = g i s := by
    intro i s x
    have hup : switched n k (update s i x) = update (switched n k s) i (switched n k (update s i x) i) := by
      funext j
      by_cases hj : j = i
      · subst hj; simp
      · rw [update_ne _ _ hj]; funext y; simp only [switched, update_ne _ _ hj]
    have := groves_unique he ht (hsw s) i (hsw (update s i x) i)
    rw [← hup] at this
    simp only [g]
    rw [← this]
    congr 1
    rw [hup, rivals_update]
  have hsum : ∀ s, (sum fun i => g i s) = (n - 1) * ((n - 1) + if ∀ i, s i = true then 1 else 0) := by
    intro s
    simp only [g, sum_add]
    rw [show sum (fun i => M.pay (switched n k s) i) = 0 from hbal _ (hsw s)]
    rw [show (sum fun i => rivals (switched n k s) i (M.pick (switched n k s))) =
      (n - 1) * welfare (switched n k s) (M.pick (switched n k s)) from sum_others_all _]
    rw [switched_welfare (by omega) s (he _ (hsw s))]
    grind
  have h1 : alternating (fun s => sum fun i => g i s) = 0 := by
    rw [alternating_sum, sum_congr (g := fun _ => 0) fun i => alternating_ignores i (hg i), sum_zero]
  have h2 : alternating (fun _ : Fin n → Bool => (n : Rat) - 1) = 0 :=
    alternating_ignores ⟨0, by omega⟩ fun _ _ => rfl
  rw [alternating_congr hsum, alternating_mul, alternating_add, h2, alternating_all] at h1
  have : (2 : Rat) ≤ n := by exact_mod_cast hn
  grind

/-- Give the surplus of the Clarke rule back to the agents in fixed shares. -/
def rebated (pick : Bids n (k + 1) → Fin (k + 1)) (share : Fin n → Rat) : Mechanism n (k + 1) where
  pick := pick
  pay b i := (clarke pick).pay b i - share i * sum ((clarke pick).pay b)

theorem rebated_balanced (pick : Bids n (k + 1) → Fin (k + 1)) {share : Fin n → Rat} (hs : sum share = 1)
    (b : Bids n (k + 1)) : sum ((rebated pick share).pay b) = 0 := by
  simp only [rebated, sum_sub]
  rw [sum_congr (f := fun i => share i * _) (g := fun i => sum ((clarke pick).pay b) * share i)
    (fun i => Rat.mul_comm _ _), sum_mul, hs]
  grind

/-- **Rebates destroy truthfulness**: if the surplus of the Clarke rule goes back to the agents in any
fixed shares, some agent gains by a false report. -/
theorem rebate_breaks_truth (hn : 2 ≤ n) {pick : Bids n (k + 2) → Fin (k + 2)}
    (he : (clarke pick).Efficient Nonneg) {share : Fin n → Rat} (hs : sum share = 1) :
    ∃ b, All Nonneg b ∧ ∃ i r, Nonneg r ∧
      (rebated pick share).utility (b i) b i < (rebated pick share).utility (b i) (update b i r) i := by
  apply Classical.byContradiction
  intro hno
  refine no_balanced_mechanism hn (rebated pick share) ⟨he, ?_, fun b _ => rebated_balanced pick hs b⟩
  intro b hb i r hr
  exact Rat.not_lt.1 fun hlt => hno ⟨b, hb, i, r, hr, hlt⟩

/-- One agent alone can balance the budget: the impossibility needs two. -/
theorem one_agent_balanced (k : Nat) : ∃ M : Mechanism 1 (k + 1),
    M.Efficient Nonneg ∧ M.Truthful Nonneg ∧ M.Rational Nonneg ∧ M.Balanced Nonneg := by
  obtain ⟨pick, hp⟩ := exists_efficient 1 k
  have zero : ∀ (b : Bids 1 (k + 1)) i x, rivals b i x = 0 := fun b i x => by
    rw [show i = 0 by omega]; simp [rivals, others, sum]; grind
  have hpay : ∀ b i, (clarke pick).pay b i = 0 := fun b i => by
    simp only [clarke, zero]
    obtain ⟨x, hx⟩ := top_attained (rivals b i)
    rw [zero] at hx; rw [← hx]; grind
  have he : (clarke pick).Efficient Nonneg := fun b _ => hp b
  refine ⟨clarke pick, he, clarke_truthful he, clarke_rational he, fun b _ => ?_⟩
  rw [sum_congr (g := fun _ => 0) (hpay b), sum_zero]

end

end MechanismConsensus
