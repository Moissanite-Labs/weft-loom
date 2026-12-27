import Transfer.Source.Basic
/-
Deterministic consensus in synchronous rounds with faulty nodes, and the wall at `n = 3f`.
-/
namespace MechanismConsensus

/-- A deterministic protocol for `n` nodes that proceeds in rounds. Inputs and decisions are bits. In round
`t`, node `i` sends a message to each node, and then updates its state with the messages it received. Node
`i` decides when `out` first gives a value. -/
structure Protocol (n : Nat) where
  State : Type
  Msg : Type
  start : Fin n → Bool → State
  send : Nat → Fin n → State → Fin n → Msg
  receive : Nat → Fin n → State → (Fin n → Msg) → State
  out : Nat → Fin n → State → Option Bool

/-- The first value in a run of outputs. -/
def FirstOutput (x : Nat → Option Bool) (b : Bool) : Prop := ∃ t, x t = some b ∧ ∀ s, s < t → x s = none

theorem FirstOutput.unique {x : Nat → Option Bool} {b c : Bool} (hb : FirstOutput x b)
    (hc : FirstOutput x c) : b = c := by
  obtain ⟨t, h1, h2⟩ := hb
  obtain ⟨s, h3, h4⟩ := hc
  rcases Nat.lt_trichotomy t s with h | h | h
  · rw [h4 t h] at h1; simp at h1
  · subst h; rw [h1] at h3; exact Option.some.inj h3
  · rw [h2 s h] at h3; simp at h3

namespace Protocol
variable {n : Nat} (P : Protocol n)

/-- What faulty nodes send: round, sender, receiver. -/
abbrev Attack := Nat → Fin n → Fin n → P.Msg

/-- The states when the nodes in `F` are faulty. Messages of faulty nodes come from the attack; everybody
else follows the protocol. -/
def run (F input : Fin n → Bool) (attack : P.Attack) : Nat → Fin n → P.State
  | 0, i => P.start i (input i)
  | t + 1, i => P.receive t i (run F input attack t i) fun j =>
      if F j then attack t j i else P.send t j (run F input attack t j) i

/-- Node `i` decides `b`. -/
def Decides (F input : Fin n → Bool) (attack : P.Attack) (i : Fin n) (b : Bool) : Prop :=
  FirstOutput (fun t => P.out t i (P.run F input attack t i)) b

/-- A class of attacks; it may depend on who is faulty and on the inputs. -/
abbrev Faults := (Fin n → Bool) → (Fin n → Bool) → P.Attack → Prop

/-- The protocol reaches consensus against all attacks in `C` by at most `f` faulty nodes: honest nodes
decide, they decide the same, and if all honest nodes start with `b`, they decide `b`. -/
structure Solves (f : Nat) (C : P.Faults) : Prop where
  terminates : ∀ F input attack, count F ≤ f → C F input attack → ∀ i, F i = false →
    ∃ b, P.Decides F input attack i b
  agreement : ∀ F input attack, count F ≤ f → C F input attack → ∀ i j, F i = false → F j = false →
    ∀ b c, P.Decides F input attack i b → P.Decides F input attack j c → b = c
  validity : ∀ F input attack, count F ≤ f → C F input attack → ∀ b, (∀ i, F i = false → input i = b) →
    ∀ i, F i = false → ∀ c, P.Decides F input attack i c → c = b

/-- Faulty nodes may send anything, and different things to different nodes. -/
def Any : P.Faults := fun _ _ _ => True

/-- Faulty nodes may send anything, but the same to everybody. -/
def Uniform : P.Faults := fun _ _ attack => ∀ t j i i', attack t j i = attack t j i'

/-- Nodes that follow the protocol send the same to everybody. -/
def Broadcast : Prop := ∀ t j s i i', P.send t j s i = P.send t j s i'

/-! ### Split brain -/

variable {P}

section
variable (block : Fin n → Fin 3)

/-- Two copies of every node are wired up. Between blocks 0 and 1 the wires cross over to the other copy;
all other wires stay within one copy. -/
def wire (i : Fin n) (c : Bool) (j : Fin n) : Bool :=
  if (block i = 0 ∧ block j = 1) ∨ (block i = 1 ∧ block j = 0) then !c else c

variable (P) in
/-- The doubled system: copy `c` of every node starts with input `c`, and nobody is faulty. -/
def doubled : Nat → Fin n → Bool → P.State
  | 0, i, c => P.start i c
  | t + 1, i, c => P.receive t i (doubled t i c) fun j => P.send t j (doubled t j (wire block i c j)) i

variable (P) in
/-- Faulty nodes behave towards `i` like the copies that `i` is wired to. -/
def splitAttack (copy : Fin n → Bool) : P.Attack := fun t j i =>
  P.send t j (doubled P block t j (wire block i (copy i) j)) i

/-- **Indistinguishability**: if the wires between honest nodes respect the chosen copies, honest nodes see
the same in the real run and in the doubled system. -/
theorem run_eq_doubled {F copy : Fin n → Bool}
    (h : ∀ i j, F i = false → F j = false → wire block i (copy i) j = copy j) (t : Nat) (i : Fin n)
    (hi : F i = false) : P.run F copy (splitAttack P block copy) t i = doubled P block t i (copy i) := by
  induction t generalizing i with
  | zero => rfl
  | succ t ih =>
    simp only [run, doubled]
    rw [ih i hi]
    congr 1
    funext j
    cases hj : F j
    · simp only [Bool.false_eq_true, ite_false]
      rw [ih j hj, h i j hi hj]
    · simp [splitAttack]

/-- **Split-brain impossibility**: if the nodes fall into three blocks of at most `f` nodes, two of them not
empty, no protocol reaches consensus against `f` faulty nodes. -/
theorem no_consensus_of_blocks {f : Nat} (hsize : ∀ c, count (fun i => decide (block i = c)) ≤ f) {a b : Fin n}
    (ha : block a = 0) (hb : block b = 1) : ¬ P.Solves f P.Any := by
  intro h
  have three : ∀ x : Fin 3, x = 0 ∨ x = 1 ∨ x = 2 := by decide
  -- one block is faulty, the others run the copies given by `copy`
  have scene : ∀ (c : Fin 3) (copy : Fin n → Bool),
      (∀ i j, block i ≠ c → block j ≠ c → wire block i (copy i) j = copy j) →
      ∀ i, block i ≠ c → ∀ x, P.Decides (fun i => decide (block i = c)) copy (splitAttack P block copy) i x ↔
        FirstOutput (fun t => P.out t i (doubled P block t i (copy i))) x := by
    intro c copy hw i hi x
    have : (fun t => P.out t i (P.run (fun i => decide (block i = c)) copy (splitAttack P block copy) t i)) =
        fun t => P.out t i (doubled P block t i (copy i)) := funext fun t => by
      rw [run_eq_doubled block (fun i j hi hj => hw i j (of_decide_eq_false hi) (of_decide_eq_false hj)) t i
        (decide_eq_false hi)]
    unfold Decides; rw [this]
  -- block 0 faulty, everybody else starts with 0: `b` decides 0
  have w1 : ∀ i j, block i ≠ 0 → block j ≠ 0 → wire block i false j = false := fun i j hi hj => by
    simp [wire, hi, hj]
  have hb0 : block b ≠ 0 := by rw [hb]; decide
  obtain ⟨x, hx⟩ := h.terminates _ (fun _ => false) (splitAttack P block fun _ => false) (hsize 0) trivial b
    (decide_eq_false hb0)
  obtain rfl := h.validity _ _ _ (hsize 0) trivial false (fun _ _ => rfl) b (decide_eq_false hb0) x hx
  have hx := (scene 0 (fun _ => false) w1 b hb0 _).1 hx
  -- block 1 faulty, everybody else starts with 1: `a` decides 1
  have w2 : ∀ i j, block i ≠ 1 → block j ≠ 1 → wire block i true j = true := fun i j hi hj => by
    simp [wire, hi, hj]
  have ha1 : block a ≠ 1 := by rw [ha]; decide
  obtain ⟨y, hy⟩ := h.terminates _ (fun _ => true) (splitAttack P block fun _ => true) (hsize 1) trivial a
    (decide_eq_false ha1)
  obtain rfl := h.validity _ _ _ (hsize 1) trivial true (fun _ _ => rfl) a (decide_eq_false ha1) y hy
  have hy := (scene 1 (fun _ => true) w2 a ha1 _).1 hy
  -- block 2 faulty: `a` and `b` see exactly what they saw before, and disagree
  have w3 : ∀ i j, block i ≠ 2 → block j ≠ 2 →
      wire block i (decide (block i = 0)) j = decide (block j = 0) := fun i j hi hj => by
    rcases three (block i) with h1 | h1 | h1 <;> rcases three (block j) with h2 | h2 | h2 <;>
      simp_all [wire]
  have s3 := scene 2 (fun i => decide (block i = 0)) w3
  have hx3 := (s3 b (by rw [hb]; decide) false).2 (by simpa [hb] using hx)
  have hy3 := (s3 a (by rw [ha]; decide) true).2 (by simpa [ha] using hy)
  have := h.agreement _ _ _ (hsize 2) trivial b a (decide_eq_false (by rw [hb]; decide))
    (decide_eq_false (by rw [ha]; decide)) _ _ hx3 hy3
  simp at this

end

/-- At most every third number has a given remainder. -/
theorem count_mod_three : ∀ (n k c : Nat), 3 * count (fun i : Fin n => decide ((i.val + k) % 3 = c)) ≤ n + 2
  | 0, _, _ => by simp [count]
  | 1, k, c => by
    have := count_le fun i : Fin 1 => decide ((i.val + k) % 3 = c); omega
  | 2, k, c => by
    rw [count_succ, count_succ]
    have : (count fun i : Fin 0 => decide ((i.succ.succ.val + k) % 3 = c)) = 0 := by simp [count]
    rw [this]
    simp only [decide_eq_true_eq, Fin.val_succ, Fin.val_zero]
    split <;> split <;> omega
  | n + 3, k, c => by
    have ih := count_mod_three n (k + 3) c
    rw [count_succ, count_succ, count_succ]
    rw [count_congr (q := fun i : Fin n => decide ((i.val + (k + 3)) % 3 = c)) (by
      intro i; simp only [Fin.val_succ]; exact decide_eq_decide.2 (by omega))]
    show 3 * ((if decide ((0 + k) % 3 = c) = true then 1 else 0) +
      ((if decide ((1 + k) % 3 = c) = true then 1 else 0) +
      ((if decide ((2 + k) % 3 = c) = true then 1 else 0) + _))) ≤ _
    simp only [decide_eq_true_eq]
    split <;> split <;> split <;> omega

/-- **The Byzantine wall**: with `2 <= n <= 3f` nodes, no deterministic protocol reaches consensus against
`f` faulty nodes, for any number of rounds and any kind of messages. -/
theorem no_consensus {f : Nat} (hn : 2 ≤ n) (h : n ≤ 3 * f) (P : Protocol n) : ¬ P.Solves f P.Any := by
  refine no_consensus_of_blocks (fun i => ⟨i.val % 3, Nat.mod_lt _ (by decide)⟩) (fun c => ?_)
    (a := ⟨0, by omega⟩) (b := ⟨1, by omega⟩) rfl rfl
  have := count_mod_three n 0 c
  rw [count_congr (q := fun i : Fin n => decide ((i.val + 0) % 3 = c.val)) (by
    intro i; exact decide_eq_decide.2 (by simp [Fin.ext_iff]))]
  omega

/-! ### Without equivocation -/

variable (P) in
/-- The states when nobody is faulty. -/
def clean (input : Fin n → Bool) : Nat → Fin n → P.State
  | 0, i => P.start i (input i)
  | t + 1, i => P.receive t i (clean input t i) fun j => P.send t j (clean input t j) i

variable (P) in
/-- The attack in which faulty nodes follow the protocol. -/
def mimic (input : Fin n → Bool) : P.Attack := fun t j i => P.send t j (P.clean input t j) i

/-- Faulty nodes that follow the protocol cannot be noticed. -/
theorem run_mimic (F input : Fin n → Bool) (t : Nat) (i : Fin n) :
    P.run F input (P.mimic input) t i = P.clean input t i := by
  induction t generalizing i with
  | zero => rfl
  | succ t ih =>
    simp only [run, clean]
    rw [ih i]
    congr 1
    funext j
    rw [ih j]
    cases F j <;> simp [mimic]

/-- If faulty nodes may follow the protocol, `2 <= n <= 2f` is impossible: each half must stick to its own
input, because the other half could be faulty. -/
theorem no_consensus_of_mimic {f : Nat} (hn : 2 ≤ n) (h : n ≤ 2 * f) {C : P.Faults}
    (hC : ∀ F input, C F input (P.mimic input)) : ¬ P.Solves f C := by
  intro hs
  have same : ∀ F input i b, P.Decides F input (P.mimic input) i b ↔
      FirstOutput (fun t => P.out t i (P.clean input t i)) b := by
    intro F input i b
    have : (fun t => P.out t i (P.run F input (P.mimic input) t i)) =
        fun t => P.out t i (P.clean input t i) := funext fun t => congrArg _ (run_mimic F input t i)
    unfold Decides; rw [this]
  -- the first `k` nodes start with 1, the others with 0, and both groups have at most `f` nodes
  obtain ⟨k, hk0, hkn, hkf, hkf'⟩ : ∃ k, 0 < k ∧ k < n ∧ k ≤ f ∧ n - k ≤ f := by
    by_cases hf : f < n
    · exact ⟨f, by omega, hf, Nat.le_refl _, by omega⟩
    · exact ⟨1, by omega, by omega, by omega, by omega⟩
  let input : Fin n → Bool := fun i => decide (i.val < k)
  have c1 : count input = k := count_lt (by omega)
  have c2 : count (fun i => !input i) ≤ f := by have := count_not input; omega
  have none : count (fun _ : Fin n => false) ≤ f := by rw [count_none]; omega
  obtain ⟨x, hx⟩ := hs.terminates _ input _ none (hC _ _) ⟨0, by omega⟩ rfl
  obtain ⟨y, hy⟩ := hs.terminates _ input _ none (hC _ _) ⟨k, hkn⟩ rfl
  have e := hs.agreement _ input _ none (hC _ _) _ _ rfl rfl x y hx hy
  -- the other group could be faulty, so each group decides its own input
  have h1 : x = true := hs.validity _ input _ c2 (hC _ _) true (fun j hj => by simpa using hj) ⟨0, by omega⟩
    (by simp [input, hk0]) x ((same _ _ _ _).2 ((same _ _ _ _).1 hx))
  have h2 : y = false := hs.validity _ input _ (show count input ≤ f by omega) (hC _ _) false
    (fun j hj => hj) ⟨k, hkn⟩ (by simp [input]) y ((same _ _ _ _).2 ((same _ _ _ _).1 hy))
  rw [h1, h2] at e
  simp at e

/-- If every node must tell everybody the same, `2 <= n <= 2f` is still impossible. -/
theorem no_broadcast_consensus {f : Nat} (hn : 2 ≤ n) (h : n ≤ 2 * f) (hP : P.Broadcast) :
    ¬ P.Solves f P.Uniform := no_consensus_of_mimic hn h fun _ _ t j i i' => hP t j _ i i'

/-- One round of voting: everybody announces the input and takes the majority. -/
def vote (n : Nat) : Protocol n where
  State := Bool
  Msg := Bool
  start _ b := b
  send _ _ s _ := s
  receive _ _ _ m := decide (n < 2 * count m)
  out t _ s := if t = 1 then some s else none

/-- If faulty nodes tell everybody the same, one round of voting works for all `n > 2f`. -/
theorem vote_solves {f : Nat} (h : 2 * f < n) : (vote n).Broadcast ∧ (vote n).Solves f (vote n).Uniform := by
  let heard (F input : Fin n → Bool) (attack : (vote n).Attack) (i : Fin n) : Fin n → Bool := fun j =>
    if F j then attack 0 j i else input j
  have dec : ∀ F input attack i b, (vote n).Decides F input attack i b ↔
      b = decide (n < 2 * count (heard F input attack i)) := by
    intro F input attack i b
    have h1 : FirstOutput (fun t => (vote n).out t i ((vote n).run F input attack t i))
        (decide (n < 2 * count (heard F input attack i))) := by
      refine ⟨1, rfl, fun s hs => ?_⟩
      rw [show s = 0 by omega]; rfl
    exact ⟨fun hb => hb.unique h1, fun hb => hb ▸ h1⟩
  refine ⟨fun _ _ _ _ _ => rfl, ?_, ?_, ?_⟩
  · exact fun F input attack _ _ i _ => ⟨_, (dec F input attack i _).2 rfl⟩
  · intro F input attack _ hu i j _ _ b c hb hc
    rw [(dec _ _ _ _ _).1 hb, (dec _ _ _ _ _).1 hc]
    have : heard F input attack i = heard F input attack j := funext fun k => by
      simp only [heard]; rw [hu 0 k i j]
    rw [this]
  · intro F input attack hF _ b hb i _ c hc
    rw [(dec _ _ _ _ _).1 hc]
    have hn := count_not F
    cases b
    · refine decide_eq_false ?_
      have : count (heard F input attack i) ≤ count F := count_mono fun j hj => by
        cases hFj : F j
        · simp only [heard, hFj, Bool.false_eq_true] at hj
          rw [hb j hFj] at hj; simp at hj
        · rfl
      omega
    · refine decide_eq_true ?_
      have : (count fun j => !F j) ≤ count (heard F input attack i) := count_mono fun j hj => by
        have hFj : F j = false := by simpa using hj
        simp only [heard, hFj, Bool.false_eq_true]
        exact hb j hFj
      omega

/-- **The wall without equivocation is at `n = 2f`**: if nodes cannot tell different things to different
nodes, consensus is possible iff `n >= 2f + 1`. -/
theorem broadcast_consensus_iff {f : Nat} (hn : 2 ≤ n) :
    (∃ P : Protocol n, P.Broadcast ∧ P.Solves f P.Uniform) ↔ 2 * f + 1 ≤ n := by
  constructor
  · rintro ⟨P, h1, h2⟩
    apply Classical.byContradiction
    intro h
    exact no_broadcast_consensus hn (by omega) h1 h2
  · intro h; exact ⟨vote n, vote_solves (by omega)⟩

end Protocol
end MechanismConsensus
