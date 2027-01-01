import Init

/- A cell key pairs an island with a fixed descriptor bin. Objectives are
   integer ranks (higher is better). Cell selection uses the first rank.
   The separate global list retains tradeoffs even on cell replacement. -/
namespace CascadeProofs

structure Point where
  quality : Nat
  economy : Nat

abbrev Cell := Nat × Nat

structure Archive where
  champ : Cell → Option Point
  front : List Point

def Covers (p q : Point) : Prop :=
  q.quality ≤ p.quality ∧ q.economy ≤ p.economy

instance (p q : Point) : Decidable (Covers p q) := by
  unfold Covers
  infer_instance

theorem coversRefl (p : Point) : Covers p p :=
  ⟨Nat.le_refl _, Nat.le_refl _⟩

theorem coversTrans {p q r : Point} (h : Covers p q) (g : Covers q r) : Covers p r :=
  ⟨Nat.le_trans g.1 h.1, Nat.le_trans g.2 h.2⟩

def Covered (f : List Point) (p : Point) : Prop := ∃ q, q ∈ f ∧ Covers q p

instance (f : List Point) (p : Point) : Decidable (Covered f p) :=
  List.decidableBEx (fun q => Covers q p) f

def Antichain (f : List Point) : Prop :=
  ∀ p q, p ∈ f → q ∈ f → Covers p q → p = q

def retain (p : Point) : List Point → List Point
  | [] => []
  | q :: qs => if Covers p q then retain p qs else q :: retain p qs

theorem retainSpec (p q : Point) (f : List Point) :
    q ∈ retain p f ↔ q ∈ f ∧ ¬ Covers p q := by
  induction f with
  | nil =>
    constructor
    · intro h
      cases h
    · intro h
      cases h.1
  | cons x xs ih =>
    change q ∈ (if Covers p x then retain p xs else x :: retain p xs) ↔ _
    by_cases h : Covers p x
    · rw [ite_eq_left h]
      constructor
      · intro g
        exact ⟨.tail x (ih.mp g).1, (ih.mp g).2⟩
      · rintro ⟨m, n⟩
        cases m with
        | head => exact False.elim (n h)
        | tail _ t => exact ih.mpr ⟨t, n⟩
    · rw [ite_eq_right h]
      constructor
      · intro g
        cases g with
        | head => exact ⟨.head _, h⟩
        | tail _ t => exact ⟨.tail x (ih.mp t).1, (ih.mp t).2⟩
      · rintro ⟨m, n⟩
        cases m with
        | head => exact .head _
        | tail _ t => exact .tail _ (ih.mpr ⟨t, n⟩)

def extend (f : List Point) (p : Point) : List Point :=
  if Covered f p then f else p :: retain p f

theorem newCovered (f : List Point) (p : Point) : Covered (extend f p) p := by
  unfold extend
  by_cases h : Covered f p
  · rw [ite_eq_left h]
    exact h
  · rw [ite_eq_right h]
    exact ⟨p, .head _, coversRefl _⟩

theorem oldCovered (f : List Point) (p q : Point) (m : q ∈ f) :
    Covered (extend f p) q := by
  unfold extend
  by_cases h : Covered f p
  · rw [ite_eq_left h]
    exact ⟨q, m, coversRefl _⟩
  · rw [ite_eq_right h]
    by_cases g : Covers p q
    · exact ⟨p, .head _, g⟩
    · exact ⟨q, .tail p ((retainSpec p q f).mpr ⟨m, g⟩), coversRefl _⟩

theorem frontOrigin (f : List Point) (p q : Point) (m : q ∈ extend f p) :
    q = p ∨ q ∈ f := by
  unfold extend at m
  by_cases h : Covered f p
  · rw [ite_eq_left h] at m
    exact .inr m
  · rw [ite_eq_right h] at m
    cases m with
    | head => exact .inl rfl
    | tail _ t => exact .inr ((retainSpec p q f).mp t).1

theorem frontAntichain {f : List Point} (h : Antichain f) (p : Point) :
    Antichain (extend f p) := by
  unfold extend
  by_cases c : Covered f p
  · rw [ite_eq_left c]
    exact h
  · rw [ite_eq_right c]
    intro x y hx hy d
    cases hx with
    | head =>
      cases hy with
      | head => rfl
      | tail _ t => exact False.elim (((retainSpec _ _ _).mp t).2 d)
    | tail _ s =>
      have m := ((retainSpec _ _ _).mp s).1
      cases hy with
      | head => exact False.elim (c ⟨x, m, d⟩)
      | tail _ t => exact h _ _ m ((retainSpec _ _ _).mp t).1 d

/- Rows and bins are fixed during insertion. A tie can use either candidate
   without changing the primary score. A new candidate always reaches the
   Pareto update, even if it loses its cell. -/
def choose (p : Point) (old : Option Point) : Point :=
  match old with
  | none => p
  | some q => if q.quality ≤ p.quality then p else q

def insert (a : Archive) (c : Cell) (p : Point) : Archive where
  champ d := if d = c then some (choose p (a.champ c)) else a.champ d
  front := extend a.front p

def AtLeast (a : Archive) (c : Cell) (p : Point) : Prop :=
  ∃ q, a.champ c = some q ∧ p.quality ≤ q.quality

structure Growth (a b : Archive) : Prop where
  cells : ∀ c p, a.champ c = some p → AtLeast b c p
  pareto : ∀ p, p ∈ a.front → Covered b.front p
  valid : Antichain a.front → Antichain b.front

theorem growthRefl (a : Archive) : Growth a a :=
  ⟨fun _ p h => ⟨p, h, Nat.le_refl _⟩, fun p h => ⟨p, h, coversRefl _⟩, id⟩

theorem growthTrans {a b c : Archive} (h : Growth a b) (g : Growth b c) :
    Growth a c := by
  constructor
  · intro k p m
    obtain ⟨q, s, l⟩ := h.cells k p m
    obtain ⟨r, t, u⟩ := g.cells k q s
    exact ⟨r, t, Nat.le_trans l u⟩
  · intro p m
    obtain ⟨q, s, l⟩ := h.pareto p m
    obtain ⟨r, t, u⟩ := g.pareto q s
    exact ⟨r, t, coversTrans u l⟩
  · exact fun v => g.valid (h.valid v)

theorem insertCovers (a : Archive) (c : Cell) (p : Point) :
    AtLeast (insert a c p) c p ∧ Covered (insert a c p).front p := by
  refine ⟨⟨choose p (a.champ c), ?_, ?_⟩, newCovered _ _⟩
  · unfold insert
    exact ite_eq_left rfl
  · cases a.champ c with
    | none => exact Nat.le_refl _
    | some q =>
      change p.quality ≤ (if q.quality ≤ p.quality then p else q).quality
      by_cases h : q.quality ≤ p.quality
      · rw [ite_eq_left h]
        exact Nat.le_refl _
      · rw [ite_eq_right h]
        exact Nat.le_of_not_ge h

theorem insertMonotone (a : Archive) (c : Cell) (p : Point) : Growth a (insert a c p) := by
  refine ⟨?_, oldCovered a.front p, fun h => frontAntichain h p⟩
  intro d q m
  by_cases e : d = c
  · subst d
    refine ⟨choose p (a.champ c), ?_, ?_⟩
    · exact ite_eq_left rfl
    · rw [m]
      change q.quality ≤ (if q.quality ≤ p.quality then p else q).quality
      by_cases h : q.quality ≤ p.quality
      · rw [ite_eq_left h]
        exact h
      · rw [ite_eq_right h]
        exact Nat.le_refl _
  · exact ⟨q, Eq.trans (ite_eq_right e) m, Nat.le_refl _⟩

/- Read from a snapshot, so a donor cannot make a second hop in the
   same round. The ring contains n + 1 islands. -/
def nextCell (n : Nat) (c : Cell) : Cell := ((c.1 + 1) % (n + 1), c.2)

def copy (snapshot : Archive) (n : Nat) (a : Archive) (c : Cell) : Archive :=
  match snapshot.champ c with
  | none => a
  | some p => insert a (nextCell n c) p

def migrate (snapshot : Archive) (n : Nat) (a : Archive) (donors : List Cell) : Archive :=
  donors.foldl (copy snapshot n) a

theorem migrationMonotone (snapshot : Archive) (n : Nat) (a : Archive) (donors : List Cell) :
    Growth a (migrate snapshot n a donors) := by
  induction donors generalizing a with
  | nil => exact growthRefl a
  | cons c cs ih =>
    refine growthTrans ?_ (ih (copy snapshot n a c))
    unfold copy
    cases snapshot.champ c with
    | none => exact growthRefl _
    | some p => exact insertMonotone _ _ _

theorem migrationCovers (snapshot : Archive) (n : Nat) (a : Archive) (donors : List Cell)
    (c : Cell) (p : Point) (m : c ∈ donors) (s : snapshot.champ c = some p) :
    AtLeast (migrate snapshot n a donors) (nextCell n c) p := by
  induction donors generalizing a with
  | nil => cases m
  | cons x xs ih =>
    cases m with
    | tail _ t => exact ih (copy snapshot n a x) t
    | head =>
      change AtLeast (migrate snapshot n (copy snapshot n a c) xs) _ _
      unfold copy
      rw [s]
      have g := migrationMonotone snapshot n (insert a (nextCell n c) p) xs
      obtain ⟨q, eq, l⟩ := (insertCovers a (nextCell n c) p).1
      obtain ⟨r, t, u⟩ := g.cells _ q eq
      exact ⟨r, t, Nat.le_trans l u⟩

/- The continuation only runs on success. The exact specification need
   not be executable to reason about the necessity of any early guard. -/
variable {α : Type}

abbrev Check (α : Type) := α → Bool

def guardThen (gate later : Check α) (x : α) : Bool :=
  if gate x then later x else false

theorem guardSpec (gate later : Check α) (x : α) :
    guardThen gate later x = true ↔ gate x = true ∧ later x = true := by
  unfold guardThen
  cases gate x with
  | false =>
    constructor
    · intro h
      cases h
    · intro h
      exact h.1
  | true => exact ⟨fun h => ⟨rfl, h⟩, fun h => h.2⟩

structure Checks (α : Type) where
  syntaxOK : Check α
  proxy : Check α
  heldOut : Check α
  certificate : Check α

def cascade (g : Checks α) : Check α :=
  guardThen g.syntaxOK (guardThen g.proxy (guardThen g.heldOut g.certificate))

def allPass (g : Checks α) (x : α) : Prop :=
  g.syntaxOK x = true ∧ g.proxy x = true ∧ g.heldOut x = true ∧ g.certificate x = true

theorem cascadeSound (g : Checks α) (x : α) : cascade g x = true ↔ allPass g x := by
  constructor
  · intro h
    obtain ⟨s, t⟩ := (guardSpec _ _ _).mp h
    obtain ⟨p, r⟩ := (guardSpec _ _ _).mp t
    exact ⟨s, p, (guardSpec _ _ _).mp r⟩
  · rintro ⟨s, p, r⟩
    exact (guardSpec _ _ _).mpr ⟨s, (guardSpec _ _ _).mpr ⟨p, (guardSpec _ _ _).mpr r⟩⟩

theorem earlyRejection (spec : α → Prop) (gate exactCheck : Check α)
    (correct : ∀ x, exactCheck x = true ↔ spec x) :
    (∀ x, guardThen gate exactCheck x = true ↔ spec x) ↔
      (∀ x, spec x → gate x = true) := by
  constructor
  · intro guarded x hx
    exact ((guardSpec _ _ _).mp ((guarded x).mpr hx)).1
  · intro necessary x
    constructor
    · intro h
      exact (correct x).mp ((guardSpec _ _ _).mp h).2
    · intro h
      exact (guardSpec _ _ _).mpr ⟨necessary x h, (correct x).mpr h⟩

inductive Stage where
  | syntaxOK | proxy | heldOut | certificate

def atStage (g : Checks α) : Stage → Check α
  | .syntaxOK => g.syntaxOK
  | .proxy => g.proxy
  | .heldOut => g.heldOut
  | .certificate => g.certificate

theorem anyStagePreserves (g : Checks α) (k : Stage) (x : α) :
    guardThen (atStage g k) (cascade g) x = true ↔ allPass g x := by
  refine ((earlyRejection (allPass g) (atStage g k) (cascade g) (cascadeSound g)).mpr ?_) x
  rintro y ⟨s, p, h, c⟩
  cases k with
  | syntaxOK => exact s
  | proxy => exact p
  | heldOut => exact h
  | certificate => exact c

/- Two constant predictors. Training target 0, unseen target 2. The
   allowed squared error is 1 on each. A correct certificate of training
   loss can accompany a predictor that misses the unseen target. -/
inductive Predictor where
  | middle | fitTrain

def prediction : Predictor → Nat
  | .middle => 1
  | .fitTrain => 0

def claim : Predictor → Nat
  | .middle => 1
  | .fitTrain => 0

def train (p : Predictor) : Nat := prediction p * prediction p

def unseen (p : Predictor) : Nat := (2 - prediction p) * (2 - prediction p)

def exampleChecks : Checks Predictor where
  syntaxOK p := decide (prediction p ≤ 2)
  proxy p := decide (train p ≤ 1)
  heldOut p := decide (unseen p ≤ 1)
  certificate p := decide (train p = claim p)

def skipHeldOut (g : Checks α) : Check α :=
  guardThen g.syntaxOK (guardThen g.proxy g.certificate)

theorem finiteCounterexample :
    train .fitTrain < train .middle ∧ unseen .middle < unseen .fitTrain ∧
    cascade exampleChecks .middle = true ∧
    skipHeldOut exampleChecks .fitTrain = true ∧
    exampleChecks.heldOut .fitTrain = false ∧
    cascade exampleChecks .fitTrain = false := by
  exact ⟨by decide, by decide, rfl, rfl, rfl, rfl⟩

/- Keep the dependency report in the build output. -/
#print axioms coversRefl
#print axioms coversTrans
#print axioms retainSpec
#print axioms newCovered
#print axioms oldCovered
#print axioms frontOrigin
#print axioms frontAntichain
#print axioms growthRefl
#print axioms growthTrans
#print axioms insertCovers
#print axioms insertMonotone
#print axioms migrationMonotone
#print axioms migrationCovers
#print axioms guardSpec
#print axioms cascadeSound
#print axioms earlyRejection
#print axioms anyStagePreserves
#print axioms finiteCounterexample

end CascadeProofs

namespace QuantWitness

def table : List Nat := [3, 10, 18, 29, 43, 68, 118, 196]

def sample : List (Int × Int) :=
  [ (18, 6),
    (-62, -30),
    (-23, -13),
    (18, 8),
    (-20, -9),
    (-21, -12),
    (11, 12),
    (-12, -12),
    (-89, -46),
    (18, 7),
    (17, -33),
    (-12, -2),
    (-180, -93),
    (-22, -5),
    (-100, -47),
    (10, -2),
    (-19, -9),
    (-180, -91),
    (-11, -1),
    (26, 28),
    (-8, 11),
    (-14, -15),
    (-12, -4),
    (-10, -6),
    (-20, -8),
    (9, 3),
    (68, 32),
    (-8, 11),
    (-180, -89),
    (-8, -6),
    (-21, -2),
    (-13, -9) ]

def nearest (x : Int) : Nat :=
  table.foldl (fun best p =>
    let delta := (x.natAbs : Int) - 65 * Int.ofNat p
    Nat.min best (delta * delta).natAbs) (2^48)

def squaredError : Nat :=
  sample.foldl (fun total w =>
    total + nearest (52 * w.1 + 39 * w.2) + nearest (52 * w.2 - 39 * w.1)) 0

set_option maxRecDepth 4096 in
set_option maxHeartbeats 4000000 in
theorem checkedScreen :
    squaredError = 4054310 ∧ squaredError ≤ 36060375 := by decide

#print axioms checkedScreen

end QuantWitness
