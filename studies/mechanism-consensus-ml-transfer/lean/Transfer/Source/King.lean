import Transfer.Source.Consensus
/-
The phase king protocol of Berman, Garay and Perry: consensus for every `n >= 3f + 1`, so the wall at
`n = 3f` is exact.
-/
namespace MechanismConsensus
namespace Protocol
variable {n : Nat}

/-- State of a node: its current value, the value it proposes, and whether it is sure of its value. -/
structure Node where
  value : Bool
  proposal : Option Bool
  sure : Bool
  deriving DecidableEq, Repr

/-- How many messages say `v`. -/
def heard (m : Fin n → Option Bool) (v : Bool) : Nat := count fun j => m j == some v

/-- Round 1 of a phase: propose a value that at least `n - f` nodes have. -/
def onVote (f : Nat) (s : Node) (m : Fin n → Option Bool) : Node :=
  { s with proposal := if n ≤ heard m true + f then some true
      else if n ≤ heard m false + f then some false else none }

/-- Round 2: adopt a value proposed by more than `f` nodes; be sure if at least `n - f` propose it. -/
def onProposal (f : Nat) (s : Node) (m : Fin n → Option Bool) : Node :=
  let v := if f < heard m true then true else if f < heard m false then false else s.value
  { s with value := v, sure := decide (n ≤ heard m v + f) }

/-- Round 3: whoever is not sure adopts the value of the king. -/
def onKing (s : Node) (m : Option Bool) : Node := if s.sure then s else { s with value := m.getD false }

theorem onKing_value {s : Node} {v : Bool} (h : s.sure = true → s.value = v) :
    (onKing s (some v)).value = v := by
  unfold onKing
  cases hs : s.sure
  · rfl
  · exact h hs

/-- The protocol: `f + 1` phases of three rounds. Node `k` is the king of phase `k`. -/
def king (n f : Nat) : Protocol n where
  State := Node
  Msg := Option Bool
  start _ b := ⟨b, none, false⟩
  send t _ s _ := if t % 3 = 1 then s.proposal else some s.value
  receive t _ s m :=
    if t % 3 = 0 then onVote f s m
    else if t % 3 = 1 then onProposal f s m
    else onKing s (if h : t / 3 < n then m ⟨t / 3, h⟩ else none)
  out t _ s := if t = 3 * (f + 1) then some s.value else none

theorem king_broadcast (n f : Nat) : (king n f).Broadcast := fun _ _ _ _ _ => rfl

section
variable {f : Nat} (F : Fin n → Bool)

/-- What a node receives if the honest nodes send `x` and the faulty ones send `y`. -/
def mixed (x y : Fin n → Option Bool) : Fin n → Option Bool := fun j => if F j then y j else x j

/-- Honest nodes that send `v`. -/
def honestSend (x : Fin n → Option Bool) (v : Bool) : Nat := count fun j => !F j && (x j == some v)

theorem heard_ge (x y : Fin n → Option Bool) (v : Bool) : honestSend F x v ≤ heard (mixed F x y) v :=
  count_mono fun j hj => by
    simp only [Bool.and_eq_true, Bool.not_eq_true'] at hj
    simp only [mixed, hj.1]; exact hj.2

theorem heard_le (x y : Fin n → Option Bool) (v : Bool) :
    heard (mixed F x y) v ≤ honestSend F x v + count F := by
  refine Nat.le_trans (count_mono (q := fun j => (!F j && (x j == some v)) || F j) fun j hj => ?_)
    (count_or_le _ _)
  cases hF : F j
  · simp only [mixed, hF] at hj; simpa using hj
  · simp

/-- Honest nodes send one message each, so they cannot support two values with more than all of them. -/
theorem honestSend_add (x : Fin n → Option Bool) :
    honestSend F x true + honestSend F x false ≤ count fun j => !F j := by
  have h1 := count_split (fun j => !F j && (x j == some true)) fun j => !F j && (x j == some false)
  have h0 : (count fun j => (!F j && (x j == some true)) && (!F j && (x j == some false))) = 0 :=
    count_eq_zero.2 fun j => by rcases x j with _ | _ | _ <;> cases F j <;> rfl
  have h2 : (count fun j => (!F j && (x j == some true)) || (!F j && (x j == some false))) ≤
      count fun j => !F j := count_mono fun j hj => by cases hF : F j <;> simp [hF] at hj ⊢
  simp only [honestSend]; omega

/-- If all honest nodes send `v`, everybody hears `v` from all of them and the other value only from
faulty nodes. -/
theorem honestSend_all {x : Fin n → Option Bool} {v : Bool} (h : ∀ j, F j = false → x j = some v) :
    honestSend F x v = (count fun j => !F j) ∧ honestSend F x (!v) = 0 := by
  constructor
  · refine count_congr fun j => ?_
    cases hF : F j
    · simp [h j hF]
    · simp
  · refine count_eq_zero.2 fun j => ?_
    cases hF : F j
    · simp [h j hF]
    · simp

end

section
variable {f : Nat} {F input : Fin n → Bool} {attack : (king n f).Attack}

/-- All honest nodes hold the value `v`. -/
def Agreed (F : Fin n → Bool) (s : Fin n → Node) (v : Bool) : Prop := ∀ i, F i = false → (s i).value = v

/-- The three rounds of phase `p`, written out. -/
theorem king_phase (p : Nat) (hp : p < n) (i : Fin n) :
    let s := (king n f).run F input attack (3 * p)
    let s1 := (king n f).run F input attack (3 * p + 1)
    let s2 := (king n f).run F input attack (3 * p + 2)
    s1 i = onVote f (s i) (mixed F (fun j => some (s j).value) fun j => attack (3 * p) j i) ∧
    s2 i = onProposal f (s1 i) (mixed F (fun j => (s1 j).proposal) fun j => attack (3 * p + 1) j i) ∧
    (king n f).run F input attack (3 * (p + 1)) i =
      onKing (s2 i) (if F ⟨p, hp⟩ then attack (3 * p + 2) ⟨p, hp⟩ i else some (s2 ⟨p, hp⟩).value) := by
  have e0 : (3 * p) % 3 = 0 := by omega
  have e1 : (3 * p + 1) % 3 = 1 := by omega
  have e2 : (3 * p + 2) % 3 = 2 := by omega
  have e3 : (3 * p + 2) / 3 = p := by omega
  refine ⟨?_, ?_, ?_⟩
  · simp only [run, king, e0, ite_true]; rfl
  · rw [show 3 * p + 2 = 3 * p + 1 + 1 from rfl]
    simp only [run, king, e1, ite_true]; rfl
  · rw [show 3 * (p + 1) = 3 * p + 2 + 1 by omega]
    simp only [run, king, e2, e3, hp, dite_true]
    rfl

/-- Two honest nodes never propose different values. -/
theorem proposal_unique (hn : 3 * f < n) (hF : count F ≤ f) {s : Fin n → Node}
    {y y' : Fin n → Option Bool} {i j : Node} {v w : Bool}
    (hi : (onVote f i (mixed F (fun k => some (s k).value) y)).proposal = some v)
    (hj : (onVote f j (mixed F (fun k => some (s k).value) y')).proposal = some w) : v = w := by
  have big : ∀ {i : Node} {y v}, (onVote f i (mixed F (fun k => some (s k).value) y)).proposal = some v →
      n ≤ honestSend F (fun k => some (s k).value) v + count F + f := by
    intro i y v h
    have hle := fun v => heard_le F (fun k => some (s k).value) y v
    simp only [onVote] at h
    split at h
    · have := hle true; obtain rfl := Option.some.inj h; omega
    · split at h
      · have := hle false; obtain rfl := Option.some.inj h; omega
      · simp at h
  have h1 := big hi
  have h2 := big hj
  have h3 := honestSend_add F fun k => some (s k).value
  have h4 := count_not F
  cases v <;> cases w <;> first | rfl | omega

/-- **Persistence**: once all honest nodes hold `v`, they keep it through every phase. -/
theorem king_persists (hn : 3 * f < n) (hF : count F ≤ f) {p : Nat} (hp : p < n) {v : Bool}
    (h : Agreed F ((king n f).run F input attack (3 * p)) v) :
    Agreed F ((king n f).run F input attack (3 * (p + 1))) v := by
  intro i hi
  have hh := count_not F
  have s1 : ∀ j, F j = false →
      ((king n f).run F input attack (3 * p + 1) j).proposal = some v := by
    intro j hj
    rw [(king_phase p hp j).1]
    obtain ⟨h1, h2⟩ := honestSend_all F (x := fun k => some
      ((king n f).run F input attack (3 * p) k).value) (v := v) fun k hk => congrArg some (h k hk)
    have g := heard_ge F (fun k => some ((king n f).run F input attack (3 * p) k).value)
      (fun k => attack (3 * p) k j)
    have l := heard_le F (fun k => some ((king n f).run F input attack (3 * p) k).value)
      (fun k => attack (3 * p) k j)
    have g1 := g v
    have l1 := l (!v)
    simp only [onVote]
    cases v
    · simp only [Bool.not_false] at h2 l1
      rw [ite_eq_right (by omega), ite_eq_left (by omega)]
    · rw [ite_eq_left (by omega)]
  have hv := (king_phase (F := F) (input := input) (attack := attack) (f := f) p hp i).2
  obtain ⟨h1, h2⟩ := honestSend_all F
    (x := fun k => ((king n f).run F input attack (3 * p + 1) k).proposal) (v := v) s1
  have g1 := heard_ge F (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal)
    (fun k => attack (3 * p + 1) k i) v
  have l1 := heard_le F (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal)
    (fun k => attack (3 * p + 1) k i) (!v)
  have s2 : ((king n f).run F input attack (3 * p + 2) i).value = v ∧
      ((king n f).run F input attack (3 * p + 2) i).sure = true := by
    rw [hv.1]
    simp only [onProposal]
    cases v
    · simp only [Bool.not_false] at h2 l1
      rw [ite_eq_right (show ¬ f < _ by omega), ite_eq_left (show f < _ by omega)]
      exact ⟨rfl, decide_eq_true (by omega)⟩
    · rw [ite_eq_left (show f < _ by omega)]
      exact ⟨rfl, decide_eq_true (by omega)⟩
  rw [hv.2]
  simp only [onKing, s2.2]
  exact s2.1

/-- **An honest king brings agreement.** -/
theorem king_unites (hn : 3 * f < n) (hF : count F ≤ f) {p : Nat} (hp : p < n) (hk : F ⟨p, hp⟩ = false) :
    ∃ v, Agreed F ((king n f).run F input attack (3 * (p + 1))) v := by
  have hh := count_not F
  -- if an honest node is sure of `v`, every honest node holds `v` after round 2
  have sure : ∀ i, F i = false → ((king n f).run F input attack (3 * p + 2) i).sure = true →
      ∀ j, F j = false → ((king n f).run F input attack (3 * p + 2) j).value =
        ((king n f).run F input attack (3 * p + 2) i).value := by
    intro i _ hs j _
    have ei := (king_phase (F := F) (input := input) (attack := attack) (f := f) p hp i).2.1
    have ej := (king_phase (F := F) (input := input) (attack := attack) (f := f) p hp j).2.1
    generalize hv : ((king n f).run F input attack (3 * p + 2) i).value = v
    have hcount : n ≤ heard (mixed F (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal)
        fun k => attack (3 * p + 1) k i) v + f := by
      rw [ei] at hs hv
      simp only [onProposal] at hs hv
      rw [hv] at hs
      exact of_decide_eq_true hs
    have l1 := heard_le F (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal)
      (fun k => attack (3 * p + 1) k i) v
    -- some honest node proposed `v`, so no honest node proposed the other value
    obtain ⟨a, ha⟩ := count_pos.1 (show 0 < honestSend F
      (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal) v by omega)
    have ha' : ((king n f).run F input attack (3 * p + 1) a).proposal = some v := by
      simp only [Bool.and_eq_true, beq_iff_eq] at ha; exact ha.2
    have hz : honestSend F (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal) (!v) = 0 := by
      refine count_eq_zero.2 fun b => ?_
      cases hb : (!F b && (((king n f).run F input attack (3 * p + 1) b).proposal == some !v))
      · rfl
      · simp only [Bool.and_eq_true, beq_iff_eq] at hb
        have hb' := hb.2
        rw [(king_phase p hp b).1] at hb'
        rw [(king_phase p hp a).1] at ha'
        have := proposal_unique hn hF ha' hb'
        cases v <;> simp at this
    have g2 := heard_ge F (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal)
      (fun k => attack (3 * p + 1) k j) v
    have l2 := heard_le F (fun k => ((king n f).run F input attack (3 * p + 1) k).proposal)
      (fun k => attack (3 * p + 1) k j) (!v)
    rw [ej]
    simp only [onProposal]
    cases v
    · simp only [Bool.not_false] at hz l2
      rw [ite_eq_right (show ¬ f < _ by omega), ite_eq_left (show f < _ by omega)]
    · rw [ite_eq_left (show f < _ by omega)]
  refine ⟨((king n f).run F input attack (3 * p + 2) ⟨p, hp⟩).value, fun i hi => ?_⟩
  refine (congrArg Node.value ((king_phase p hp i).2.2.trans (congrArg (onKing _)
    (ite_eq_right (by rw [hk]; decide))))).trans ?_
  exact onKing_value fun hs => (sure i hi hs ⟨p, hp⟩ hk).symm

/-- After `f + 1` phases one king was honest, and all honest nodes agree. -/
theorem king_agreed (hn : 3 * f < n) (hF : count F ≤ f) :
    ∃ v, Agreed F ((king n f).run F input attack (3 * (f + 1))) v := by
  obtain ⟨k, hk, hkF⟩ : ∃ k : Fin n, k.val < f + 1 ∧ F k = false := by
    apply Classical.byContradiction
    intro hno
    have : count (fun i : Fin n => decide (i.val < f + 1)) ≤ count F := count_mono fun i hi => by
      cases hFi : F i
      · exact absurd ⟨i, of_decide_eq_true hi, hFi⟩ hno
      · rfl
    rw [count_lt (by omega)] at this
    omega
  have later : ∀ d, k.val + 1 + d ≤ f + 1 →
      ∃ v, Agreed F ((king n f).run F input attack (3 * (k.val + 1 + d))) v := by
    intro d
    induction d with
    | zero => intro _; exact king_unites hn hF k.isLt hkF
    | succ d ih =>
      intro hd
      obtain ⟨v, hv⟩ := ih (by omega)
      exact ⟨v, king_persists hn hF (p := k.val + 1 + d) (by omega) hv⟩
  have := later (f - k.val) (by omega)
  rwa [show k.val + 1 + (f - k.val) = f + 1 by omega] at this

theorem king_decides (i : Fin n) (b : Bool) : (king n f).Decides F input attack i b ↔
    b = ((king n f).run F input attack (3 * (f + 1)) i).value := by
  have h1 : FirstOutput (fun t => (king n f).out t i ((king n f).run F input attack t i))
      ((king n f).run F input attack (3 * (f + 1)) i).value := by
    refine ⟨3 * (f + 1), ?_, fun s hs => ?_⟩
    · simp only [king, ite_true]
    · simp only [king]; exact ite_eq_right (by omega)
  exact ⟨fun hb => hb.unique h1, fun hb => hb ▸ h1⟩

end

/-- **The phase king protocol works for all `n >= 3f + 1`**, in `3(f + 1)` rounds. -/
theorem king_solves {f : Nat} (hn : 3 * f < n) : (king n f).Solves f (king n f).Any where
  terminates F input attack _ _ i _ := ⟨_, (king_decides i _).2 rfl⟩
  agreement F input attack hF _ i j hi hj b c hb hc := by
    obtain ⟨v, hv⟩ := king_agreed (input := input) (attack := attack) hn hF
    rw [(king_decides i b).1 hb, (king_decides j c).1 hc, hv i hi, hv j hj]
  validity F input attack hF _ b hb i hi c hc := by
    have keep : ∀ p, p ≤ f + 1 → Agreed F ((king n f).run F input attack (3 * p)) b := by
      intro p
      induction p with
      | zero => intro _ j hj; exact hb j hj
      | succ p ih => intro hp; exact king_persists hn hF (by omega) (ih (by omega))
    rw [(king_decides i c).1 hc]
    exact keep (f + 1) (Nat.le_refl _) i hi

/-- **The Byzantine wall is exact**: for `n >= 2` nodes, a deterministic protocol that survives `f` faulty
nodes exists iff `n >= 3f + 1`. -/
theorem consensus_iff {f : Nat} (hn : 2 ≤ n) :
    (∃ P : Protocol n, P.Solves f P.Any) ↔ 3 * f + 1 ≤ n := by
  constructor
  · rintro ⟨P, hP⟩
    apply Classical.byContradiction
    intro h
    exact no_consensus hn (by omega) P hP
  · intro h; exact ⟨king n f, king_solves (by omega)⟩

/-- **Equivocation costs `f` nodes**: when all honest messages are broadcasts, `3f + 1` nodes are needed if
faulty nodes may tell different nodes different things, and `2f + 1` if they may not. -/
theorem equivocation_cost {f : Nat} (hn : 2 ≤ n) :
    ((∃ P : Protocol n, P.Broadcast ∧ P.Solves f P.Any) ↔ 3 * f + 1 ≤ n) ∧
    ((∃ P : Protocol n, P.Broadcast ∧ P.Solves f P.Uniform) ↔ 2 * f + 1 ≤ n) := by
  refine ⟨⟨fun ⟨P, _, hP⟩ => (consensus_iff hn).1 ⟨P, hP⟩, fun h => ?_⟩, broadcast_consensus_iff hn⟩
  exact ⟨king n f, king_broadcast n f, king_solves (by omega)⟩

/-- A single node has nobody to disagree with, so the wall starts at two nodes. -/
theorem one_node (f : Nat) : ∃ P : Protocol 1, P.Solves f P.Any := by
  let P : Protocol 1 := ⟨Bool, Unit, fun _ b => b, fun _ _ _ _ => (), fun _ _ s _ => s, fun _ _ s => some s⟩
  have dec : ∀ F input attack i b, P.Decides F input attack i b ↔ b = input i := by
    intro F input attack i b
    have h1 : FirstOutput (fun t => P.out t i (P.run F input attack t i)) (input i) :=
      ⟨0, rfl, fun s hs => absurd hs (Nat.not_lt_zero s)⟩
    exact ⟨fun hb => hb.unique h1, fun hb => hb ▸ h1⟩
  refine ⟨P, fun F input attack _ _ i _ => ⟨_, (dec F input attack i _).2 rfl⟩, ?_, ?_⟩
  · intro F input attack _ _ i j _ _ b c hb hc
    rw [(dec _ _ _ _ _).1 hb, (dec _ _ _ _ _).1 hc, show i = j by omega]
  · intro F input attack _ _ b hb i hi c hc
    rw [(dec _ _ _ _ _).1 hc, hb i hi]

end Protocol
end MechanismConsensus
