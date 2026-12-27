import PackingGyroFab.Examples

namespace Transfer.Editing
open PackingGyroFab
open Classical

/-- Output row (x,y) on the unit input at column z. -/
noncomputable def probe (w : Cell → Rat) (S : Solid) (p : Cell) : Rat :=
  if S p then w p else 0

def adapter (w : Cell → Rat) (c p : Cell) : Rat :=
  (if (p.x,p.y) = (c.x,c.y) then w c else 0) * (if p.z = c.z then 1 else 0)

variable {w : Cell → Rat} {S V : Solid} {c : Cell}

theorem rank_one_insert (w : Cell → Rat) (fresh : ¬ S c) (p : Cell) :
    probe w (fun x => S x ∨ x = c) p = probe w S p + adapter w c p := by
  by_cases h : p = c
  · subst p; simp [probe,adapter,fresh]; grind
  · have ne : ¬ ((p.x,p.y) = (c.x,c.y) ∧ p.z = c.z) := by
      intro e
      exact h (by ext <;> simp_all)
    simp only [probe,adapter]
    split <;> split <;> split <;> split <;> grind

theorem identifies (hw : ∀ p, w p ≠ 0) (eq : probe w S = probe w V) : S = V := by
  funext p
  have h := congrFun eq p
  have := hw p
  unfold probe at h
  apply propext
  split at h <;> split at h <;> grind

def CanGrow (w : Cell → Rat) (S : Solid) : Prop :=
  ∃ P d, Buildable (diamond 1) d P ∧ probe w P = probe w S

def pruned (r : Nat) (S : Solid) : Solid := fun p => ∀ d, ¬ Cleared (drill d r) S p

def CanCut (w : Cell → Rat) (r : Nat) (S : Solid) : Prop :=
  probe w (pruned r S) = probe w S

theorem cut_iff (hw : ∀ p, w p ≠ 0) (r : Nat) (S : Solid) :
    CanCut w r S ↔ Machinable r S := by
  constructor
  · intro h c hc
    have e : pruned r S = S := identifies hw h
    exact Classical.byContradiction fun no =>
      hc (e ▸ (show pruned r S c from fun d hd => no ⟨d,hd⟩))
  · intro h
    have e : pruned r S = S := by
      funext c
      apply propext
      constructor
      · intro hp
        exact Classical.byContradiction fun no =>
          (h c no).elim fun d hd => hp d hd
      · exact fun hc _ hd => cleared_outside hd hc
    unfold CanCut
    rw [e]

theorem unsupported (hw : ∀ p, w p ≠ 0)
    (h : ∀ d, ¬ Buildable (square 1) d S) : ¬ CanGrow w S := by
  rintro ⟨P,d,b,e⟩
  have eq := identifies hw e
  subst P
  exact h d (b.mono (fun a b h => (rules_nested 1 a b).2 ((rules_nested 1 a b).1 h)))

theorem hybrid_output (w : Cell → Rat) {r : Nat} (h : Hybrid (diamond 1) r S) :
    ∃ P d, Buildable (diamond 1) d P ∧ probe w (fun p => P p ∧ pruned r S p) = probe w S := by
  obtain ⟨d,P,hp,b,hc⟩ := h
  refine ⟨P,d,b,congrArg (probe w) ?_⟩
  funext p
  apply propext
  constructor
  · rintro ⟨a,f⟩
    exact Classical.byContradiction fun no => (hc p a no).elim fun d hd => f d hd
  · exact fun hs => ⟨hp p hs, fun _ hd => cleared_outside hd hs⟩

theorem separated_outputs (hw : ∀ p, w p ≠ 0) (r : Nat) :
    (CanGrow w (vaulted 1) ∧ ¬ CanCut w r (vaulted 1)) ∧
    (CanCut w r (jack 2) ∧ ¬ CanGrow w (jack 2)) ∧
    (¬ CanGrow w (armed 1 1) ∧ ¬ CanCut w r (armed 1 1) ∧
      ∃ P d, Buildable (diamond 1) d P ∧
        probe w (fun p => P p ∧ pruned r (armed 1 1) p) = probe w (armed 1 1)) := by
  obtain ⟨⟨v,nv⟩,⟨j,nj⟩,a,na,ca⟩ := processes_differ (k := 1) (by decide) 1 r
  exact ⟨⟨⟨_,_,v,rfl⟩,fun h => nv r ((cut_iff hw r _).mp h)⟩,
    ⟨(cut_iff hw r _).mpr j, unsupported hw nj⟩,
    unsupported hw na, fun h => ca r ((cut_iff hw r _).mp h), hybrid_output w a⟩

theorem hidden_error (w : Cell → Rat) (h : ¬ Seen S c) (hc : ¬ S c) (r : Nat) :
    probe w (pruned r S) c - probe w S c = w c := by
  have hp : pruned r S c := fun _ hd => h (cleared_seen hd)
  simp [probe,hp,hc]; grind

theorem cavity_error (w : Cell → Rat) (h : Enclosed S V) {N : Nat}
    (hn : Within N V) (hc : V c) (r : Nat) :
    probe w (pruned r S) c - probe w S c = w c :=
  hidden_error w (enclosed_unseen h hn hc) (h.empty _ hc) r

theorem elbow_error (w : Cell → Rat) {l h : Nat} (hl : 3 ≤ l) (hh : 2 ≤ h) (r : Nat) :
    Walk (elbow l h) ⟨0,0,h⟩ ⟨l,0,0⟩ ∧
    probe w (pruned r (elbow l h)) ⟨0,0,h⟩ - probe w (elbow l h) ⟨0,0,h⟩ = w ⟨0,0,h⟩ := by
  obtain ⟨a,b,_⟩ := connected_but_unreachable hl hh
  exact ⟨a 0, hidden_error w b (by dsimp only [elbow,Passage]; omega) r⟩

theorem coupled (hw : ∀ p, w p ≠ 0) :
    CanCut w 0 Examples.pot ∧ CanCut w 0 Examples.lid ∧
    ¬ CanCut w 0 (fun p => Examples.pot p ∨ Examples.lid p) := by
  obtain ⟨p,l,j⟩ := Examples.joined_parts
  exact ⟨(cut_iff hw _ _).mpr p, (cut_iff hw _ _).mpr l, fun h => j 0 ((cut_iff hw _ _).mp h)⟩

theorem corner_residual (w : Cell → Rat) (d : Dir) {r : Nat} (hr : 1 ≤ r) (z : Int) :
    let T := drill d r
    let C := corner d
    let p := d.cell z 0 0
    probe w (leftover T C) p - probe w C p = w p ∧
      probe w (leftover T (leftover T C)) = probe w (leftover T C) := by
  have h : leftover (drill d r) (corner d) (d.cell z 0 0) := corner_remains d hr z
  have e : ¬ corner d (d.cell z 0 0) := by
    unfold corner
    rw [d.left_cell,d.side_cell]
    omega
  refine ⟨by simp [probe,h,e]; grind, congrArg (probe w) ?_⟩
  funext c
  exact propext (not_congr (second_pass _ _ c))

end Transfer.Editing
