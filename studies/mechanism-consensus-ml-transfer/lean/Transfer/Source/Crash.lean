import Transfer.Source.Consensus
/-
Nodes that crash but never lie: `n >= 2f + 1` is the exact condition, also when a node crashes halfway
through sending.
-/
namespace MechanismConsensus
namespace Protocol
variable {n : Nat}

/-- Faulty nodes follow the protocol until they crash. In the round of the crash only some of the messages
arrive; afterwards the node is silent. `up t j` means that `j` has not crashed before round `t`. -/
def Crash (P : Protocol n) (silent : P.Msg) : P.Faults := fun F input attack =>
  ∃ up : Nat → Fin n → Bool, (∀ t j, up (t + 1) j = true → up t j = true) ∧
    ∀ t j i, F j = true →
      (up (t + 1) j = true → attack t j i = P.send t j (P.run F input attack t j) i) ∧
      (attack t j i = P.send t j (P.run F input attack t j) i ∨ attack t j i = silent) ∧
      (up t j = false → attack t j i = silent)

/-- With `2 <= n <= 2f` nodes, consensus is impossible even if faulty nodes only crash. -/
theorem no_crash_consensus {f : Nat} (hn : 2 ≤ n) (h : n ≤ 2 * f) (P : Protocol n) (silent : P.Msg) :
    ¬ P.Solves f (P.Crash silent) := no_consensus_of_mimic hn h fun F input =>
  ⟨fun _ _ => true, fun _ _ _ => rfl, fun t j i _ => by
    have : P.mimic input t j i = P.send t j (P.run F input (P.mimic input) t j) i := by
      rw [run_mimic]; rfl
    exact ⟨fun _ => this, Or.inl this, fun h => by simp at h⟩⟩

/-- Everybody passes on all inputs heard so far, for `f + 1` rounds, and then takes the majority. -/
def flood (n f : Nat) : Protocol n where
  State := Fin n → Option Bool
  Msg := Option (Fin n → Option Bool)
  start i b := fun x => if x = i then some b else none
  send _ _ s _ := some s
  receive _ _ s m := fun x => (s x).or ((List.finRange n).findSome? fun j => (m j).bind fun s' => s' x)
  out t _ s := if t = f + 1 then some (decide (count (fun x => s x == some false) <
    count fun x => s x == some true)) else none

section
variable {f : Nat} {F input : Fin n → Bool} {attack : (flood n f).Attack}

/-- What `i` receives from `j` in round `t`. -/
def delivered (F input : Fin n → Bool) (attack : (flood n f).Attack) (t : Nat) (j i : Fin n) :
    Option (Fin n → Option Bool) := if F j then attack t j i else some ((flood n f).run F input attack t j)

theorem flood_succ (t : Nat) (i x : Fin n) : (flood n f).run F input attack (t + 1) i x =
    ((flood n f).run F input attack t i x).or
      ((List.finRange n).findSome? fun j => (delivered F input attack t j i).bind fun s => s x) := rfl

/-- Node `i` knows the input of `x` after `t` rounds. -/
def Knows (F input : Fin n → Bool) (attack : (flood n f).Attack) (t : Nat) (i x : Fin n) : Prop :=
  ((flood n f).run F input attack t i x).isSome = true

/-- Crashing nodes never pass on anything false. -/
theorem delivered_cases (h : (flood n f).Crash none F input attack) (t : Nat) (j i : Fin n) :
    delivered F input attack t j i = some ((flood n f).run F input attack t j) ∨
    delivered F input attack t j i = none := by
  obtain ⟨up, _, h2⟩ := h
  unfold delivered
  cases hF : F j
  · exact Or.inl rfl
  · exact (h2 t j i hF).2.1

theorem knows_succ (h : (flood n f).Crash none F input attack) {t : Nat} {i x : Fin n} :
    Knows F input attack (t + 1) i x ↔ Knows F input attack t i x ∨
      ∃ j, delivered F input attack t j i = some ((flood n f).run F input attack t j) ∧
        Knows F input attack t j x := by
  unfold Knows
  rw [flood_succ, Option.isSome_or, Bool.or_eq_true, List.findSome?_isSome_iff]
  refine or_congr Iff.rfl ⟨?_, ?_⟩
  · rintro ⟨j, _, hj⟩
    rcases delivered_cases h t j i with hd | hd
    · rw [hd] at hj; exact ⟨j, hd, hj⟩
    · rw [hd] at hj; simp at hj
  · rintro ⟨j, hd, hj⟩
    exact ⟨j, List.mem_finRange j, by rw [hd]; exact hj⟩

/-- What a node knows is true. -/
theorem flood_true (h : (flood n f).Crash none F input attack) (t : Nat) (i x : Fin n) (b : Bool)
    (hb : (flood n f).run F input attack t i x = some b) : b = input x := by
  induction t generalizing i with
  | zero =>
    simp only [run, flood] at hb
    split at hb
    · next e => rw [e]; exact (Option.some.inj hb).symm
    · simp at hb
  | succ t ih =>
    rw [flood_succ, Option.or_eq_some_iff] at hb
    rcases hb with hb | ⟨_, hb⟩
    · exact ih i hb
    · obtain ⟨j, _, hj⟩ := List.exists_of_findSome?_eq_some hb
      rcases delivered_cases h t j i with hd | hd
      · rw [hd] at hj; exact ih j hj
      · rw [hd] at hj; simp at hj

/-- What an honest node knows, everybody knows one round later. -/
theorem knows_spread (h : (flood n f).Crash none F input attack) {t : Nat} {i j x : Fin n}
    (hi : F i = false) (hk : Knows F input attack t i x) : Knows F input attack (t + 1) j x :=
  (knows_succ h).2 (Or.inr ⟨i, by simp only [delivered, hi]; rfl, hk⟩)

/-- If `k` different values of `g` occur among the nodes in `F`, then `F` has at least `k` nodes. -/
theorem count_ge_of_values (F : Fin n → Bool) (g : Nat → Fin n → Bool) (k : Nat)
    (h1 : ∀ s, s < k → ∃ j, F j = true ∧ g s j = true)
    (h2 : ∀ s s' j, g s j = true → g s' j = true → s = s') : k ≤ count F := by
  have key : ∀ l, l ≤ k → l ≤ count fun j => F j && (List.range l).any fun s => g s j := by
    intro l
    induction l with
    | zero => intro _; exact Nat.zero_le _
    | succ l ih =>
      intro hl
      have ih := ih (by omega)
      obtain ⟨a, ha, hg⟩ := h1 l (by omega)
      have h3 := count_split (fun j => F j && (List.range l).any fun s => g s j) fun j => decide (j = a)
      rw [count_single] at h3
      have h4 : (count fun j => (F j && (List.range l).any fun s => g s j) && decide (j = a)) = 0 := by
        refine count_eq_zero.2 fun j => ?_
        by_cases hj : j = a
        · subst hj
          have : ((List.range l).any fun s => g s j) = false := by
            rw [List.any_eq_false]
            intro s hs hgs
            have := h2 s l j hgs hg
            have := List.mem_range.1 hs
            omega
          rw [this]; simp
        · simp [hj]
      have h5 : (count fun j => (F j && (List.range l).any fun s => g s j) || decide (j = a)) ≤
          count fun j => F j && (List.range (l + 1)).any fun s => g s j := count_mono fun j hj => by
        by_cases hja : j = a
        · subst hja; simp [ha, List.range_succ, hg]
        · simp only [hja, decide_false, Bool.or_false, Bool.and_eq_true] at hj
          simp [hj.1, List.range_succ, hj.2]
      omega
  exact Nat.le_trans (key k (Nat.le_refl _)) (count_mono fun j hj => (Bool.and_eq_true _ _ ▸ hj).1)

/-- **After `f + 1` rounds all honest nodes know the same.** Otherwise the missing input travelled along
`f + 1` different nodes that all crashed. -/
theorem flood_same (hF : count F ≤ f) (h : (flood n f).Crash none F input attack) {i i' x : Fin n}
    (hi : F i = false) (hk : Knows F input attack (f + 1) i x) : Knows F input attack (f + 1) i' x := by
  classical
  apply Classical.byContradiction
  intro hno
  -- no honest node knew the input earlier
  have hidden : ∀ t, t ≤ f → ∀ a, F a = false → ¬ Knows F input attack t a x := by
    intro t ht a ha hka
    have later : ∀ d, Knows F input attack (t + 1 + d) i' x := by
      intro d
      induction d with
      | zero => exact knows_spread h ha hka
      | succ d ih => exact (knows_succ h).2 (Or.inl ih)
    exact hno (by have := later (f - t); rwa [show t + 1 + (f - t) = f + 1 by omega] at this)
  -- whoever passes the input on in round `t` learned it just before
  have fresh : ∀ t j b, t ≤ f → delivered F input attack t j b = some ((flood n f).run F input attack t j) →
      Knows F input attack t j x → F j = true ∧ ∀ s, s < t → ¬ Knows F input attack s j x := by
    intro t j b ht hd hkj
    have hFj : F j = true := by
      cases hFj : F j
      · exact absurd hkj (hidden t ht j hFj)
      · rfl
    refine ⟨hFj, fun s hs hks => ?_⟩
    obtain ⟨up, h1, h2⟩ := h
    have hup : up t j = true := by
      cases hu : up t j
      · have := (h2 t j b hFj).2.2 hu
        simp only [delivered, hFj, ite_true, this] at hd
        simp at hd
      · rfl
    have down : ∀ d, d ≤ t → up (t - d) j = true := by
      intro d
      induction d with
      | zero => intro _; exact hup
      | succ d ih =>
        intro hd
        refine h1 _ _ ?_
        rw [show t - (d + 1) + 1 = t - d by omega]; exact ih (by omega)
    have hs1 : up (s + 1) j = true := by
      have := down (t - (s + 1)) (by omega)
      rwa [show t - (t - (s + 1)) = s + 1 by omega] at this
    refine hidden (s + 1) (by omega) i hi ((knows_succ ⟨up, h1, h2⟩).2 (Or.inr ⟨j, ?_, hks⟩))
    simp only [delivered, hFj]
    exact (h2 s j i hFj).1 hs1
  -- so for every round there is a crashed node that learned the input in that round
  have chain : ∀ d, d ≤ f → ∃ j, F j = true ∧ Knows F input attack (f - d) j x ∧
      ∀ s, s < f - d → ¬ Knows F input attack s j x := by
    intro d
    induction d with
    | zero =>
      intro _
      rcases (knows_succ h).1 hk with hk' | ⟨j, hd, hkj⟩
      · exact absurd hk' (hidden f (Nat.le_refl _) i hi)
      · have := fresh f j i (Nat.le_refl _) hd hkj
        exact ⟨j, this.1, hkj, this.2⟩
    | succ d ih =>
      intro hd
      obtain ⟨j, _, hkj, hold⟩ := ih (by omega)
      rw [show f - d = f - (d + 1) + 1 by omega] at hkj
      rcases (knows_succ h).1 hkj with hk' | ⟨j', hd', hkj'⟩
      · exact absurd hk' (hold _ (by omega))
      · have := fresh _ j' j (by omega) hd' hkj'
        exact ⟨j', this.1, hkj', this.2⟩
  have := count_ge_of_values F
    (fun t j => decide (Knows F input attack t j x ∧ ∀ s, s < t → ¬ Knows F input attack s j x)) (f + 1)
    (fun s hs => by
      obtain ⟨j, h1, h2, h3⟩ := chain (f - s) (by omega)
      rw [show f - (f - s) = s by omega] at h2 h3
      exact ⟨j, h1, decide_eq_true ⟨h2, h3⟩⟩)
    (fun s s' j h1 h2 => by
      have h1 := of_decide_eq_true h1
      have h2 := of_decide_eq_true h2
      rcases Nat.lt_trichotomy s s' with hlt | he | hlt
      · exact absurd h1.1 (h2.2 s hlt)
      · exact he
      · exact absurd h2.1 (h1.2 s' hlt))
  omega

theorem flood_decides (i : Fin n) (b : Bool) : (flood n f).Decides F input attack i b ↔
    b = decide (count (fun x => (flood n f).run F input attack (f + 1) i x == some false) <
      count fun x => (flood n f).run F input attack (f + 1) i x == some true) := by
  have h1 : FirstOutput (fun t => (flood n f).out t i ((flood n f).run F input attack t i))
      (decide (count (fun x => (flood n f).run F input attack (f + 1) i x == some false) <
        count fun x => (flood n f).run F input attack (f + 1) i x == some true)) := by
    refine ⟨f + 1, ?_, fun s hs => ?_⟩
    · exact ite_eq_left rfl
    · exact ite_eq_right (by omega)
  exact ⟨fun hb => hb.unique h1, fun hb => hb ▸ h1⟩

end

/-- After flooding, all honest nodes decide the same, whatever the number of faulty nodes. -/
theorem flood_agreement {f : Nat} {F input : Fin n → Bool} {attack : (flood n f).Attack} (hF : count F ≤ f)
    (hC : (flood n f).Crash none F input attack) {i j : Fin n} (hi : F i = false) (hj : F j = false)
    {b c : Bool} (hb : (flood n f).Decides F input attack i b) (hc : (flood n f).Decides F input attack j c) :
    b = c := by
  rw [(flood_decides i b).1 hb, (flood_decides j c).1 hc]
  have : (flood n f).run F input attack (f + 1) i = (flood n f).run F input attack (f + 1) j := by
    funext x
    have h1 := flood_same (i' := j) (x := x) hF hC hi
    have h2 := flood_same (i' := i) (x := x) hF hC hj
    unfold Knows at h1 h2
    cases hx : (flood n f).run F input attack (f + 1) i x with
    | some a =>
      obtain ⟨a', ha'⟩ := Option.isSome_iff_exists.1 (h1 (by rw [hx]; rfl))
      rw [ha', flood_true hC _ _ _ _ hx, flood_true hC _ _ _ _ ha']
    | none =>
      cases hy : (flood n f).run F input attack (f + 1) j x with
      | none => rfl
      | some a => have := h2 (by rw [hy]; rfl); rw [hx] at this; simp at this
  rw [this]

/-- If all nodes start with `b`, including those that crash, they decide `b` for every `n` and `f`. The bound
`n >= 2f + 1` below is needed because inputs of crashed nodes do not count in `Solves`. -/
theorem flood_unanimous {f : Nat} {F input : Fin n → Bool} {attack : (flood n f).Attack}
    (hC : (flood n f).Crash none F input attack) {b : Bool} (hb : ∀ i, input i = b) {i : Fin n} {c : Bool}
    (hc : (flood n f).Decides F input attack i c) : c = b := by
  rw [(flood_decides i c).1 hc]
  have own : ∀ t, Knows F input attack t i i := by
    intro t
    induction t with
    | zero => simp [Knows, run, flood]
    | succ t ih => exact (knows_succ hC).2 (Or.inl ih)
  obtain ⟨a, ha⟩ := Option.isSome_iff_exists.1 (own (f + 1))
  have hab : a = b := by rw [flood_true hC _ _ _ _ ha, hb]
  have one : 1 ≤ count fun x => (flood n f).run F input attack (f + 1) i x == some b :=
    count_pos.2 ⟨i, by rw [ha, hab]; simp⟩
  have zero : (count fun x => (flood n f).run F input attack (f + 1) i x == some (!b)) = 0 :=
    count_eq_zero.2 fun x => by
      cases hx : (flood n f).run F input attack (f + 1) i x with
      | none => rfl
      | some a' => rw [flood_true hC _ _ _ _ hx, hb]; cases b <;> rfl
  cases b
  · exact decide_eq_false (by simp only [Bool.not_false] at zero; omega)
  · exact decide_eq_true (by simp only [Bool.not_true] at zero; omega)

/-- **Crashes alone need only `n >= 2f + 1`.** -/
theorem flood_solves {f : Nat} (hn : 2 * f < n) : (flood n f).Solves f ((flood n f).Crash none) where
  terminates F input attack _ _ i _ := ⟨_, (flood_decides i _).2 rfl⟩
  agreement F input attack hF hC i j hi hj b c hb hc := flood_agreement hF hC hi hj hb hc
  validity F input attack hF hC b hb i hi c hc := by
    rw [(flood_decides i c).1 hc]
    have hh := count_not F
    -- all honest inputs are known, and every entry for the other value belongs to a faulty node
    have known : ∀ x, F x = false → (flood n f).run F input attack (f + 1) i x = some b := by
      intro x hx
      have h0 : Knows F input attack 0 x x := by simp [Knows, run, flood]
      have later : ∀ d, Knows F input attack (1 + d) i x := by
        intro d
        induction d with
        | zero => exact knows_spread hC hx h0
        | succ d ih => exact (knows_succ hC).2 (Or.inl ih)
      have := later f
      rw [Nat.add_comm] at this
      obtain ⟨a, ha⟩ := Option.isSome_iff_exists.1 this
      rw [ha, flood_true hC _ _ _ _ ha, hb x hx]
    have low : ∀ v, v = b → (count fun x => !F x) ≤
        count fun x => (flood n f).run F input attack (f + 1) i x == some v := fun v hv =>
      count_mono fun x hx => by rw [known x (by simpa using hx), hv]; simp
    have high : ∀ v, v ≠ b → (count fun x => (flood n f).run F input attack (f + 1) i x == some v) ≤
        count F := fun v hv => count_mono fun x hx => by
      cases hFx : F x
      · rw [known x hFx] at hx
        exact absurd (Option.some.inj (beq_iff_eq.1 hx)).symm hv
      · rfl
    cases b
    · have h1 := low false rfl
      have h2 := high true (by decide)
      exact decide_eq_false (by omega)
    · have h1 := low true rfl
      have h2 := high false (by decide)
      exact decide_eq_true (by omega)

/-- **The crash wall is at `n = 2f`.** -/
theorem crash_consensus_iff {f : Nat} (hn : 2 ≤ n) :
    (∃ (P : Protocol n) (silent : P.Msg), P.Solves f (P.Crash silent)) ↔ 2 * f + 1 ≤ n := by
  constructor
  · rintro ⟨P, silent, hP⟩
    apply Classical.byContradiction
    intro h
    exact no_crash_consensus hn (by omega) P silent hP
  · intro h; exact ⟨flood n f, none, flood_solves (by omega)⟩

end Protocol
end MechanismConsensus
