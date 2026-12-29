import Transfer.Source.Basic
/-
Self-sustaining catalytic networks. A set of reactions is a RAF when every reactant can be built from
the food by the set itself and every reaction has a catalyst that can be built in the same way.
-/
namespace BioThreshold

structure Reaction where
  reactants : List Nat
  products : List Nat
  catalysts : List Nat
  deriving DecidableEq, Repr

/-- Molecules that the reactions `S` can build from the food. -/
inductive Gen (food : List Nat) (S : List Reaction) : Nat → Prop
  | food {m : Nat} : m ∈ food → Gen food S m
  | react {r : Reaction} {m : Nat} : r ∈ S → (∀ u ∈ r.reactants, Gen food S u) → m ∈ r.products →
      Gen food S m

/-- A reaction that the set `S` can run and catalyze. -/
def Supported (food : List Nat) (S : List Reaction) (r : Reaction) : Prop :=
  (∀ m ∈ r.reactants, Gen food S m) ∧ ∃ c ∈ r.catalysts, Gen food S c

/-- Reflexively autocatalytic and food-generated. -/
def IsRaf (food : List Nat) (S : List Reaction) : Prop := S ≠ [] ∧ ∀ r ∈ S, Supported food S r

section Theory
variable {food : List Nat} {S T : List Reaction}

theorem Gen.mono (h : ∀ r ∈ S, r ∈ T) {m : Nat} (hm : Gen food S m) : Gen food T m := by
  induction hm with
  | food h' => exact .food h'
  | react hr _ hp ih => exact .react (h _ hr) ih hp

theorem Supported.mono (h : ∀ r ∈ S, r ∈ T) {r : Reaction} (hr : Supported food S r) :
    Supported food T r :=
  ⟨fun m hm => (hr.1 m hm).mono h, hr.2.imp fun _ hc => ⟨hc.1, hc.2.mono h⟩⟩

/-- A set that contains the food and is closed under the reactions contains everything generated. -/
theorem Gen.mem_of_closed {H : Nat → Prop} (h0 : ∀ m ∈ food, H m)
    (h1 : ∀ r ∈ S, (∀ m ∈ r.reactants, H m) → ∀ m ∈ r.products, H m) {m : Nat} (hm : Gen food S m) :
    H m := by
  induction hm with
  | food h' => exact h0 _ h'
  | react hr _ hp ih => exact h1 _ hr ih _ hp

/-! ### Computing the generated molecules -/

/-- All reactants are present. -/
def ready (H : List Nat) (r : Reaction) : Bool := r.reactants.all fun m => H.contains m

/-- Run every ready reaction once, then continue with the rest. -/
def close : Nat → List Reaction → List Nat → List Nat
  | 0, _, H => H
  | k + 1, rest, H =>
    match rest.filter (ready H) with
    | [] => H
    | f :: fs => close k (rest.filter fun r => !ready H r) (H ++ (f :: fs).flatMap Reaction.products)

def closure (food : List Nat) (S : List Reaction) : List Nat := close S.length S food

theorem ready_iff {H : List Nat} {r : Reaction} : ready H r = true ↔ ∀ m ∈ r.reactants, m ∈ H := by
  simp [ready]

theorem close_sound : ∀ (k : Nat) (rest : List Reaction) (H : List Nat), (∀ r ∈ rest, r ∈ S) →
    (∀ m ∈ H, Gen food S m) → ∀ m ∈ close k rest H, Gen food S m
  | 0, _, _, _, hH => hH
  | k + 1, rest, H, hr, hH => by
    unfold close
    split
    · exact hH
    · next f fs hf =>
      refine close_sound k _ _ (fun r h => hr r (List.mem_filter.1 h).1) fun m hm => ?_
      rcases List.mem_append.1 hm with h | h
      · exact hH m h
      · obtain ⟨r, h1, h2⟩ := List.mem_flatMap.1 h
        rw [← hf] at h1
        obtain ⟨h3, h4⟩ := List.mem_filter.1 h1
        exact .react (hr r h3) (fun u hu => hH u (ready_iff.1 h4 u hu)) h2

theorem close_mono : ∀ (k : Nat) (rest : List Reaction) (H : List Nat), ∀ m ∈ H, m ∈ close k rest H
  | 0, _, _, _, hm => hm
  | k + 1, rest, H, m, hm => by
    unfold close
    split
    · exact hm
    · exact close_mono k _ _ m (List.mem_append_left _ hm)

theorem close_closed : ∀ (k : Nat) (rest : List Reaction) (H : List Nat), rest.length ≤ k →
    (∀ r ∈ S, r ∈ rest ∨ ∀ m ∈ r.products, m ∈ H) →
    ∀ r ∈ S, ready (close k rest H) r = true → ∀ m ∈ r.products, m ∈ close k rest H
  | 0, rest, H, hk, hinv => by
    intro r hr _ m hm
    have : rest = [] := List.length_eq_zero_iff.1 (by omega)
    subst this
    rcases hinv r hr with h | h
    · cases h
    · exact h m hm
  | k + 1, rest, H, hk, hinv => by
    unfold close
    split
    · next hf =>
      intro r hr hrd m hm
      rcases hinv r hr with h | h
      · have : r ∈ rest.filter (ready H) := List.mem_filter.2 ⟨h, hrd⟩
        rw [hf] at this; cases this
      · exact h m hm
    · next f fs hf =>
      refine close_closed k _ _ ?_ ?_
      · have h1 : f ∈ rest.filter (ready H) := by rw [hf]; simp
        obtain ⟨h2, h3⟩ := List.mem_filter.1 h1
        have h4 : (rest.filter fun r => !ready H r).length < rest.length :=
          List.length_filter_lt_length_iff_exists.2 ⟨f, h2, by simp [h3]⟩
        omega
      · intro r hr
        rcases hinv r hr with h | h
        · by_cases h1 : ready H r = true
          · right
            intro m hm
            exact List.mem_append_right _ (List.mem_flatMap.2
              ⟨r, by rw [← hf]; exact List.mem_filter.2 ⟨h, h1⟩, hm⟩)
          · left; exact List.mem_filter.2 ⟨h, by simpa using h1⟩
        · right; exact fun m hm => List.mem_append_left _ (h m hm)

/-- The computed closure is the set of generated molecules. -/
theorem mem_closure_iff {m : Nat} : m ∈ closure food S ↔ Gen food S m := by
  constructor
  · exact close_sound S.length S food (fun _ h => h) (fun _ h => .food h) m
  · refine Gen.mem_of_closed (fun m h => close_mono _ _ _ m h) fun r hr h => ?_
    exact close_closed S.length S food (Nat.le_refl _) (fun r h => Or.inl h) r hr (ready_iff.2 h)

/-! ### Pruning -/

def supportedB (H : List Nat) (r : Reaction) : Bool :=
  ready H r && r.catalysts.any fun c => H.contains c

theorem supportedB_iff {r : Reaction} : supportedB (closure food S) r = true ↔ Supported food S r := by
  simp only [supportedB, Bool.and_eq_true, ready_iff, List.any_eq_true, List.contains_iff_mem,
    mem_closure_iff, Supported]

/-- Drop every reaction that the current set cannot run and catalyze. -/
def prune (food : List Nat) (S : List Reaction) : List Reaction :=
  S.filter (supportedB (closure food S))

def pruneN (food : List Nat) : Nat → List Reaction → List Reaction
  | 0, S => S
  | k + 1, S => pruneN food k (prune food S)

/-- Prune once per reaction. -/
def maxRaf (food : List Nat) (S : List Reaction) : List Reaction := pruneN food S.length S

theorem mem_prune {r : Reaction} : r ∈ prune food S ↔ r ∈ S ∧ Supported food S r := by
  rw [prune, List.mem_filter, supportedB_iff]

theorem pruneN_fixed (h : prune food S = S) (k : Nat) : pruneN food k S = S := by
  induction k with
  | zero => rfl
  | succ k ih => show pruneN food k (prune food S) = S; rw [h]; exact ih

/-- **Termination.** After as many rounds as there are reactions nothing changes any more. -/
theorem pruneN_stable : ∀ (k : Nat) (S : List Reaction), S.length ≤ k →
    prune food (pruneN food k S) = pruneN food k S
  | 0, S, h => by
    have : S = [] := List.length_eq_zero_iff.1 (by omega)
    subst this; rfl
  | k + 1, S, h => by
    by_cases he : prune food S = S
    · rw [pruneN_fixed he, he]
    · show prune food (pruneN food k (prune food S)) = pruneN food k (prune food S)
      refine pruneN_stable k _ ?_
      have h1 : (prune food S).length ≤ S.length := List.length_filter_le _ _
      have h2 : (prune food S).length ≠ S.length := fun h' =>
        he (List.filter_eq_self.2 (List.length_filter_eq_length_iff.1 h'))
      omega

theorem maxRaf_fixed (food : List Nat) (S : List Reaction) :
    prune food (maxRaf food S) = maxRaf food S := pruneN_stable _ _ (Nat.le_refl _)

theorem pruneN_subset (k : Nat) {r : Reaction} (h : r ∈ pruneN food k S) : r ∈ S := by
  induction k generalizing S with
  | zero => exact h
  | succ k ih => exact (mem_prune.1 (ih h)).1

theorem maxRaf_subset {r : Reaction} (h : r ∈ maxRaf food S) : r ∈ S := pruneN_subset _ h

theorem pruneN_contains (k : Nat) (hT : ∀ r ∈ T, Supported food T r) (h : ∀ r ∈ T, r ∈ S) :
    ∀ r ∈ T, r ∈ pruneN food k S := by
  induction k generalizing S with
  | zero => exact h
  | succ k ih => exact ih fun r hr => mem_prune.2 ⟨h r hr, (hT r hr).mono h⟩

/-- Every RAF inside `S` is contained in the result. -/
theorem raf_subset_maxRaf (hT : IsRaf food T) (h : ∀ r ∈ T, r ∈ S) : ∀ r ∈ T, r ∈ maxRaf food S :=
  pruneN_contains _ hT.2 h

/-- The result is itself a RAF unless it is empty. -/
theorem maxRaf_isRaf (h : maxRaf food S ≠ []) : IsRaf food (maxRaf food S) := by
  refine ⟨h, fun r hr => ?_⟩
  rw [← maxRaf_fixed] at hr
  exact (mem_prune.1 hr).2

/-- **Fixed-point characterization.** The result is the unique largest RAF: any RAF inside `S` that
contains all others has the same reactions. -/
theorem maxRaf_unique {M : List Reaction} (hM : IsRaf food M) (hMS : ∀ r ∈ M, r ∈ S)
    (hmax : ∀ T, IsRaf food T → (∀ r ∈ T, r ∈ S) → ∀ r ∈ T, r ∈ M) (r : Reaction) :
    r ∈ M ↔ r ∈ maxRaf food S := by
  refine ⟨raf_subset_maxRaf hM hMS r, fun h => ?_⟩
  have hne : maxRaf food S ≠ [] := fun h' => by rw [h'] at h; cases h
  exact hmax _ (maxRaf_isRaf hne) (fun _ => maxRaf_subset) r h

/-- **Empty result.** Pruning returns nothing exactly when every nonempty subset has a reaction with an
ungenerated reactant or without a generated catalyst. -/
theorem maxRaf_empty_iff : maxRaf food S = [] ↔ ∀ T : List Reaction, T ≠ [] → (∀ r ∈ T, r ∈ S) →
    ∃ r ∈ T, (∃ m ∈ r.reactants, ¬ Gen food T m) ∨ ∀ c ∈ r.catalysts, ¬ Gen food T c := by
  constructor
  · intro h T hT hTS
    apply Classical.byContradiction
    intro hn
    have hraf : IsRaf food T := by
      refine ⟨hT, fun r hr => ⟨fun m hm => ?_, ?_⟩⟩
      · exact Classical.byContradiction fun h' => hn ⟨r, hr, Or.inl ⟨m, hm, h'⟩⟩
      · exact Classical.byContradiction fun h' => hn ⟨r, hr, Or.inr fun c hc hg => h' ⟨c, hc, hg⟩⟩
    cases T with
    | nil => exact hT rfl
    | cons r T =>
      have := raf_subset_maxRaf hraf hTS r (by simp)
      rw [h] at this; cases this
  · intro h
    apply Classical.byContradiction
    intro hne
    obtain ⟨r, hr, hb⟩ := h _ hne fun _ => maxRaf_subset
    have hs := (maxRaf_isRaf hne).2 r hr
    rcases hb with ⟨m, hm, h1⟩ | h1
    · exact h1 (hs.1 m hm)
    · obtain ⟨c, hc, h2⟩ := hs.2
      exact h1 c hc h2

/-! ### A finite obstruction -/

/-- A reaction blocked by the molecule set `H`: a reactant is missing or all catalysts are. -/
def blocked (H : List Nat) (r : Reaction) : Bool :=
  (r.reactants.any fun m => !H.contains m) || r.catalysts.all fun c => !H.contains c

/-- `H` contains the food and is closed under the reactions `S`. -/
def closedB (food : List Nat) (S : List Reaction) (H : List Nat) : Bool :=
  (food.all fun m => H.contains m) &&
    S.all fun r => !ready H r || r.products.all fun m => H.contains m

/-- Peel the network in stages. Stage `H` removes all reactions blocked by the closed set `H`. -/
def peel : List (List Nat) → List Reaction → List Reaction
  | [], S => S
  | H :: hs, S => peel hs (S.filter fun r => !blocked H r)

def peelOk (food : List Nat) : List (List Nat) → List Reaction → Bool
  | [], _ => true
  | H :: hs, S => closedB food S H && peelOk food hs (S.filter fun r => !blocked H r)

theorem blocked_not_supported {H : List Nat} (h : closedB food S H = true) {r : Reaction}
    (hb : blocked H r = true) : ¬ Supported food S r := by
  simp only [closedB, Bool.and_eq_true, List.all_eq_true, List.contains_iff_mem, Bool.or_eq_true,
    Bool.not_eq_true'] at h
  have hgen : ∀ m, Gen food S m → m ∈ H := fun m hm => hm.mem_of_closed h.1 fun r hr h1 => by
    rcases h.2 r hr with h2 | h2
    · rw [ready_iff.2 h1] at h2; cases h2
    · exact h2
  intro hs
  simp only [blocked, Bool.or_eq_true, List.any_eq_true, List.all_eq_true, Bool.not_eq_true'] at hb
  rcases hb with ⟨m, hm, h1⟩ | h1
  · have := hgen m (hs.1 m hm)
    simp [this] at h1
  · obtain ⟨c, hc, h2⟩ := hs.2
    have := h1 c hc
    simp [hgen c h2] at this

/-- **Obstruction witness.** A peeling into nothing proves that the network contains no RAF. -/
theorem peel_no_raf : ∀ (hs : List (List Nat)) (S : List Reaction), peelOk food hs S = true →
    ∀ T, IsRaf food T → (∀ r ∈ T, r ∈ S) → ∀ r ∈ T, r ∈ peel hs S
  | [], _, _, _, _, hTS => hTS
  | H :: hs, S, h, T, hT, hTS => by
    simp only [peelOk, Bool.and_eq_true] at h
    refine peel_no_raf hs _ h.2 T hT fun r hr => List.mem_filter.2 ⟨hTS r hr, ?_⟩
    have h1 : ¬ blocked H r = true := fun hb =>
      blocked_not_supported h.1 hb ((hT.2 r hr).mono hTS)
    simpa using h1

theorem no_raf_of_peel {hs : List (List Nat)} (h : peelOk food hs S = true) (h0 : peel hs S = []) :
    maxRaf food S = [] := by
  apply Classical.byContradiction
  intro hne
  have h1 := peel_no_raf hs S h _ (maxRaf_isRaf hne) fun _ => maxRaf_subset
  rw [h0] at h1
  cases hm : maxRaf food S with
  | nil => exact hne hm
  | cons r l => have := h1 r (by rw [hm]; simp); cases this

end Theory

end BioThreshold
