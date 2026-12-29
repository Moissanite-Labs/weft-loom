import Init

namespace Gate

structure Edge (n : Nat) where
  src : Fin n
  dst : Fin n
  bit : Bool

abbrev Graph (n : Nat) := List (Edge n)
abbrev State (n : Nat) := Fin n → Bool

variable {n : Nat} {g : Graph n} {a b c : Fin n} {s t : Bool}

inductive Walk (g : Graph n) : Fin n → Fin n → Bool → Prop
  | stay (x) : Walk g x x false
  | edge (e) : e ∈ g → Walk g e.src e.dst e.bit
  | rev {a b : Fin n} {s : Bool} : Walk g a b s → Walk g b a s
  | join {a b c : Fin n} {s t : Bool} : Walk g a b s → Walk g b c t → Walk g a c (s ^^ t)

def Linked (g : Graph n) (a b : Fin n) := ∃ s, Walk g a b s

def Exact (g : Graph n) (p : State n) :=
  ∀ e ∈ g, (p e.src ^^ p e.dst) = e.bit

def Clean (g : Graph n) := ∀ x, ¬ Walk g x x true

theorem transport {p : State n} (h : Exact g p) (w : Walk g a b s) :
    (p a ^^ p b) = s := by
  induction w with
  | stay => exact Bool.xor_self _
  | edge e he => exact h e he
  | rev _ ih => rw [Bool.xor_comm, ih]
  | @join i j k u v _ _ ih ik =>
    rw [← ih, ← ik, Bool.xor_assoc, ← Bool.xor_assoc (p j), Bool.xor_self, Bool.false_xor]

theorem unique (h : Clean g) (w : Walk g a b s) (v : Walk g a b t) : s = t := by
  have bad := w.join v.rev
  cases s <;> cases t
  · rfl
  · exact False.elim (h a bad)
  · exact False.elim (h a bad)
  · rfl

theorem linkedRefl (g : Graph n) (x : Fin n) : Linked g x x :=
  ⟨false, .stay x⟩

theorem linkedStep (l : Linked g a b) (w : Walk g b c t) : Linked g a c := by
  obtain ⟨u, hu⟩ := l
  exact ⟨_, hu.join w⟩

noncomputable def root (g : Graph n) (x : Fin n) :=
  Classical.choose (show ∃ y, Linked g y x from ⟨x, linkedRefl g x⟩)

theorem rootLinked (g : Graph n) (x : Fin n) : Linked g (root g x) x :=
  Classical.choose_spec (show ∃ y, Linked g y x from ⟨x, linkedRefl g x⟩)

theorem sameRoot (w : Walk g a b s) : root g a = root g b := by
  have eq : (fun x => Linked g x a) = (fun x => Linked g x b) :=
    funext fun _ => propext ⟨fun l => linkedStep l w, fun l => linkedStep l w.rev⟩
  have pick : ∀ (p q : Fin n → Prop) (hp : ∃ x, p x) (hq : ∃ x, q x),
      p = q → Classical.choose hp = Classical.choose hq := by
    intro p q hp hq e
    cases e
    rfl
  exact pick _ _ _ _ eq

theorem cycleCriterion : (∃ p, Exact g p) ↔ Clean g := by
  constructor
  · rintro ⟨p, hp⟩ x hx
    have bad := transport hp hx
    simp at bad
  · intro h
    let p : State n := fun x => Classical.choose (rootLinked g x)
    have path (x) : Walk g (root g x) x (p x) := Classical.choose_spec (rootLinked g x)
    refine ⟨p, ?_⟩
    intro e he
    have w := path e.dst
    rw [← sameRoot (Walk.edge e he)] at w
    exact unique h ((path e.src).rev.join w) (.edge e he)

-- A finite executable reference checker. Enumerate all two-colourings.
def extend (v : Bool) (p : State n) : State (n+1) :=
  fun i => Fin.cases (motive := fun _ => Bool) v p i

def states : (k : Nat) → List (State k)
  | 0 => [fun i => Fin.elim0 i]
  | k+1 => (states k).map (extend false) ++ (states k).map (extend true)

theorem exhaustive (p : State n) : p ∈ states n := by
  induction n with
  | zero =>
    have eq : p = fun i => Fin.elim0 i := funext fun i => Fin.elim0 i
    rw [eq]
    exact List.mem_cons_self
  | succ k ih =>
    let q : State k := fun i => p i.succ
    have ext : extend (p 0) q = p := by
      funext i
      refine Fin.cases ?_ (fun j => ?_) i
      · simp [extend]
      · simp [extend, q]
    rw [states, List.mem_append]
    cases e : p 0
    · exact Or.inl (List.mem_map.mpr ⟨q, ih q, e ▸ ext⟩)
    · exact Or.inr (List.mem_map.mpr ⟨q, ih q, e ▸ ext⟩)

def consistent (g : Graph n) (p : State n) : Bool :=
  g.all fun e => decide ((p e.src ^^ p e.dst) = e.bit)

theorem consistentSpec (p : State n) : consistent g p = true ↔ Exact g p := by
  simp [consistent, Exact, List.all_eq_true]

def uniform (g : Graph n) (p : State n) : Bool :=
  g.all fun e => decide (p e.src = p e.dst)

def reachable (g : Graph n) (a b : Fin n) : Bool :=
  (states n).all fun p => !(uniform g p) || decide (p a = p b)

theorem cutConstant {p : State n} (hp : uniform g p = true) (w : Walk g a b s) :
    p a = p b := by
  simp [uniform, List.all_eq_true] at hp
  induction w with
  | stay => rfl
  | edge e he => exact hp e he
  | rev _ ih => exact ih.symm
  | join _ _ ih ik => exact ih.trans ik

theorem reachableSpec : reachable g a b = true ↔ Linked g a b := by
  classical
  rw [reachable, List.all_eq_true]
  constructor
  · intro h
    let p : State n := fun x => decide (Linked g a x)
    have hp : uniform g p = true := by
      rw [uniform, List.all_eq_true]
      intro e he
      have w := Walk.edge e he
      have eq : Linked g a e.src = Linked g a e.dst :=
        propext ⟨fun l => linkedStep l w, fun l => linkedStep l w.rev⟩
      simp [p, eq]
    have eq := h p (exhaustive p)
    simpa [hp, p, linkedRefl] using eq
  · rintro ⟨v, w⟩ p _
    cases e : uniform g p with
    | false => rfl
    | true => simp [cutConstant e w]

def valid (g : Graph n) (a b : Fin n) (complete : Bool) : Bool :=
  complete && (states n).any (consistent g) && reachable g a b

theorem validSpec {complete : Bool} :
    valid g a b complete = true ↔ (complete = true ∧ Clean g) ∧ Linked g a b := by
  have eq : (states n).any (consistent g) = true ↔ Clean g := by
    rw [List.any_eq_true, ← cycleCriterion]
    exact ⟨fun ⟨p, _, h⟩ => ⟨p, (consistentSpec p).mp h⟩,
           fun ⟨p,h⟩ => ⟨p, exhaustive p, (consistentSpec p).mpr h⟩⟩
  simp only [valid, Bool.and_eq_true, eq, reachableSpec]

def answer (g : Graph n) (a b : Fin n) : Bool :=
  (states n).any fun p => consistent g p && (p a ^^ p b)

theorem answerSpec {complete : Bool} (h : valid g a b complete = true)
    (w : Walk g a b s) : answer g a b = s := by
  obtain ⟨p, hp⟩ := cycleCriterion.mpr (validSpec.mp h).1.2
  rw [Bool.eq_iff_iff, answer, List.any_eq_true]
  constructor
  · rintro ⟨q, _, hq⟩
    obtain ⟨hq, eq⟩ := (Bool.and_eq_true _ _).mp hq
    exact (transport ((consistentSpec q).mp hq) w).symm.trans eq
  · intro hs
    exact ⟨p, exhaustive p, (Bool.and_eq_true _ _).mpr
      ⟨(consistentSpec p).mpr hp, (transport hp w).trans hs⟩⟩

theorem rejectConflict (w : Walk g c c true) (complete : Bool) :
    valid g a b complete = false :=
  Bool.eq_false_iff.mpr fun hv => (validSpec.mp hv).1.2 c w

theorem rejectIncomplete (h : ¬ Linked g a b) (complete : Bool) :
    valid g a b complete = false :=
  Bool.eq_false_iff.mpr fun hv => h (validSpec.mp hv).2

theorem rejectMalformed (g : Graph n) (a b : Fin n) : valid g a b false = false := rfl

def bound (g : Graph n) (a b x y : Fin n) :=
  decide (x = a) && decide (y = b) && reachable g x y

theorem boundSpec {x y : Fin n} :
    bound g a b x y = true ↔ (x = a ∧ y = b) ∧ Linked g x y := by
  simp only [bound, Bool.and_eq_true, decide_eq_true_eq, reachableSpec]

theorem rejectDisjoint {x y : Fin n}
    (unbound : x ≠ a ∨ y ≠ b ∨ ¬ Linked g x y) :
    bound g a b x y = false := by
  apply Bool.eq_false_iff.mpr
  intro hb
  obtain ⟨⟨rfl, rfl⟩, h⟩ := boundSpec.mp hb
  simp [h] at unbound

theorem preserveRelevant {x y : Fin n} {complete : Bool}
    (ok : valid g a b complete = true) (hx : x = a) (hy : y = b) :
    (valid g a b complete && bound g a b x y) = true := by
  subst x
  subst y
  exact (Bool.and_eq_true _ _).mpr ⟨ok, boundSpec.mpr ⟨⟨rfl,rfl⟩, (validSpec.mp ok).2⟩⟩

-- Zero drift holds at any output type and under any deterministic observation.
def highway {Y : Type} (v r : Bool) (base graph : Y) : Y :=
  if v && r then graph else base

theorem fallback {Y : Type} {v r : Bool} (base graph : Y) (off : v = false ∨ r = false) :
    highway v r base graph = base := by
  rcases off with h | h <;> simp [highway, h]

theorem byteIdentity {Y : Type} (encode : Y → List UInt8) (predict : Y → Bool)
    (base graph : Y) {v bnd rel : Bool} (off : v = false ∨ bnd = false ∨ rel = false) :
    let out := highway v (bnd && rel) base graph
    encode out = encode base ∧ predict out = predict base := by
  have h : v = false ∨ (bnd && rel) = false := by
    rcases off with e | e | e <;> simp [e]
  simp [fallback base graph h]

variable {X G Y : Type}

theorem validityError (accept : G → Bool) (solve : G → Y) (graph : G)
    (base y : Y) (ok : accept graph = true) :
    highway (accept graph) true base (solve graph) ≠ y ↔ solve graph ≠ y := by
  simp [highway, ok]

theorem sharedGraph (accept : G → Bool) (solve : G → Y) (graph : G)
    (base₁ base₂ pos neg : Y) (ok : accept graph = true)
    (on : solve graph = pos) (off : solve graph ≠ neg) :
    highway (accept graph) true base₁ (solve graph) = pos ∧
    highway (accept graph) true base₂ (solve graph) ≠ neg :=
  ⟨by simp [highway, ok, on], (validityError accept solve graph base₂ neg ok).mpr off⟩

def mass (w : X → Nat) (f : X → Bool) : List X → Nat
  | [] => 0
  | x :: xs => (if f x then w x else 0) + mass w f xs

theorem massMono (w : X → Nat) (f h : X → Bool)
    (imp : ∀ x, f x = true → h x = true) (xs : List X) : mass w f xs ≤ mass w h xs := by
  induction xs with
  | nil => exact Nat.le_refl 0
  | cons x _ ih =>
    simp only [mass]
    apply Nat.add_le_add _ ih
    cases e : f x with
    | true => simp [imp x e]
    | false => simp

theorem validityLower [DecidableEq Y] (w : X → Nat) (input : X → G)
    (accept : G → Bool) (solve : G → Y) (base label : X → Y) (xs : List X) :
    mass w (fun x => accept (input x) && decide (solve (input x) ≠ label x)) xs ≤
    mass w (fun x => decide (highway (accept (input x)) true (base x) (solve (input x))
      ≠ label x)) xs := by
  apply massMono
  intro x hx
  obtain ⟨ok, bad⟩ := (Bool.and_eq_true _ _).mp hx
  exact decide_eq_true ((validityError _ _ _ _ _ ok).mpr (of_decide_eq_true bad))

theorem validitySharp [DecidableEq Y] (w : X → Nat) (input : X → G)
    (accept : G → Bool) (solve : G → Y) (base label : X → Y) (xs : List X)
    (ok : ∀ x ∈ xs, accept (input x) = true) :
    mass w (fun x => decide (highway (accept (input x)) true (base x) (solve (input x))
      ≠ label x)) xs = mass w (fun x => decide (solve (input x) ≠ label x)) xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    have hx := ok x List.mem_cons_self
    have ht := ih fun z hz => ok z (List.mem_cons_of_mem x hz)
    rw [mass, mass, ht]
    simp [hx, highway]

-- Risks are integer numerators over a common positive denominator.
-- The four cells allow either expert to fail even on its own population.
structure Trial where
  denseOK : Bool
  graphOK : Bool
  fire : Bool
  weight : Nat

def lose (r : Trial) := !r.denseOK && !r.graphOK
def gain (r : Trial) := !r.denseOK && r.graphOK
def harm (r : Trial) := r.denseOK && !r.graphOK
def miss (r : Trial) := gain r && !r.fire
def alarm (r : Trial) := harm r && r.fire
def dualWrong (r : Trial) := !(if r.fire then r.graphOK else r.denseOK)
def risk (f : Trial → Bool) := mass Trial.weight f

theorem risks (xs : List Trial) :
    risk dualWrong xs = risk lose xs + (risk miss xs + risk alarm xs) ∧
    risk (fun r => !r.denseOK) xs = risk lose xs + risk gain xs ∧
    risk (fun r => !r.graphOK) xs = risk lose xs + risk harm xs := by
  induction xs with
  | nil => exact ⟨rfl,rfl,rfl⟩
  | cons x xs ih =>
    obtain ⟨d,g₁,f,k⟩ := x
    unfold risk at *
    simp only [mass, ih.1, ih.2.1, ih.2.2]
    cases d <;> cases g₁ <;> cases f <;>
      simp [dualWrong, lose, miss, alarm, gain, harm] <;> omega

theorem strictBoth (xs : List Trial) :
    (risk dualWrong xs < risk (fun r => !r.denseOK) xs ∧
     risk dualWrong xs < risk (fun r => !r.graphOK) xs) ↔
     risk miss xs + risk alarm xs < min (risk gain xs) (risk harm xs) := by
  rw [(risks xs).1, (risks xs).2.1, (risks xs).2.2]
  omega

-- β = u/v and α = i/j, conditioned on opportunities and hazards respectively.
theorem rationalThreshold (xs : List Trial) (u v i j : Nat)
    (hv : 0 < v) (hj : 0 < j)
    (beta : risk miss xs * v = risk gain xs * u)
    (alpha : risk alarm xs * j = risk harm xs * i) :
    (risk dualWrong xs < risk (fun r => !r.denseOK) xs ∧
     risk dualWrong xs < risk (fun r => !r.graphOK) xs) ↔
    risk gain xs * u * j + risk harm xs * i * v <
      min (risk gain xs) (risk harm xs) * (v*j) := by
  rw [strictBoth, ← beta, ← alpha, Nat.mul_assoc (risk miss xs),
      Nat.mul_assoc (risk alarm xs), Nat.mul_comm j v]
  rw [← Nat.add_mul, Nat.mul_lt_mul_right (Nat.mul_pos hv hj)]

-- Each observation bin contains masses r and d, possibly including class costs.
structure Bin where
  yes : Nat
  no : Nat

def threshold (k l : Nat) (z : Bin) := decide (k*(z.yes+z.no) ≤ l*z.yes)

theorem posteriorOdds (z : Bin) (k l : Nat) (h : k ≤ l) :
    threshold k l z = true ↔ k*z.no ≤ (l-k)*z.yes := by
  rw [threshold, decide_eq_true_eq, Nat.mul_add, Nat.sub_mul]
  have he := Nat.mul_le_mul_right z.yes h
  omega

def rejectRisk (rule : Bin → Bool) := mass Bin.yes (fun z => !rule z)
def acceptRisk (rule : Bin → Bool) := mass Bin.no rule

theorem bayes (bins : List Bin) (k l : Nat) (h : k ≤ l) (rule : Bin → Bool) :
    (l-k)*rejectRisk (threshold k l) bins + k*acceptRisk (threshold k l) bins ≤
    (l-k)*rejectRisk rule bins + k*acceptRisk rule bins := by
  induction bins with
  | nil => exact Nat.le_refl _
  | cons z zs ih =>
    unfold rejectRisk acceptRisk at *
    simp only [mass, Nat.mul_add]
    have h₁ := posteriorOdds z k l h
    by_cases e : threshold k l z = true <;> by_cases er : rule z = true <;>
      simp [e, er] at h₁ ⊢ <;> omega

theorem neymanPearson (bins : List Bin) (k l : Nat) (h : k < l) (rule : Bin → Bool)
    (cap : acceptRisk rule bins ≤ acceptRisk (threshold k l) bins) :
    rejectRisk (threshold k l) bins ≤ rejectRisk rule bins := by
  have riskBound := bayes bins k l (Nat.le_of_lt h) rule
  have costBound := Nat.mul_le_mul_left k cap
  apply Nat.le_of_mul_le_mul_left _ (show 0 < l-k by omega)
  omega

theorem halfCut (z : Bin) : threshold 1 2 z = true ↔ z.no ≤ z.yes := by
  simp [threshold]
  omega

-- With no class information, the same fraction a/m of either population fires.
theorem noSignal (r d a m : Nat) (ha : a ≤ m) :
    min r d * m ≤ r*(m-a) + d*a := by
  have h₁ := Nat.mul_le_mul_right (m-a) (Nat.min_le_left r d)
  have h₂ := Nat.mul_le_mul_right a (Nat.min_le_right r d)
  have he : min r d * (m-a) + min r d * a = min r d * m := by
    rw [← Nat.mul_add, Nat.sub_add_cancel ha]
  omega

theorem equalPrior (r a m : Nat) (ha : a ≤ m) :
    r*(m-a) + r*a = r*m := by
  rw [← Nat.mul_add, Nat.sub_add_cancel ha]

theorem noSignalSharp (r d m : Nat) :
    ∃ a ≤ m, r*(m-a) + d*a = min r d * m := by
  by_cases h : r ≤ d
  · exact ⟨0, Nat.zero_le _, by simp [h]⟩
  · exact ⟨m, Nat.le_refl _, by simp [Nat.min_def, h]⟩

theorem constantPosterior (k l r d m : Nat) (hm : 0 < m) :
    threshold k l ⟨r*m,d*m⟩ = threshold k l ⟨r,d⟩ := by
  simp only [threshold, ← Nat.add_mul, ← Nat.mul_assoc, Nat.mul_le_mul_right_iff hm]

theorem identicalObservation {Z : Type} (classifier : Z → Bool) (x : Z) (y : Bool) :
    (if classifier x = y then 1 else 0) + (if classifier x = !y then 1 else 0) = 1 := by
  cases h : classifier x <;> cases y <;> decide

-- Common denominator m for the two conditional rates, a/m and b/m.
def beats (r d a b m : Nat) := r*b + d*a < min (r*m) (d*m)

theorem mixtureWindow {a b m : Nat} (ha : a ≤ m) (hb : b ≤ m) (r d : Nat) :
    beats r d a b m ↔ d*a < r*(m-b) ∧ r*b < d*(m-a) := by
  have e₁ : r*(m-b) + r*b = r*m := by rw [← Nat.mul_add, Nat.sub_add_cancel hb]
  have e₂ : d*(m-a) + d*a = d*m := by rw [← Nat.mul_add, Nat.sub_add_cancel ha]
  unfold beats
  omega

theorem distinguishingNecessary {r d a b m : Nat} (h : beats r d a b m) : a+b < m := by
  unfold beats at h
  apply Nat.lt_of_mul_lt_mul_left (a := min r d)
  rw [Nat.mul_add]
  have h₁ := Nat.mul_le_mul_right b (Nat.min_le_left r d)
  have h₂ := Nat.mul_le_mul_right a (Nat.min_le_right r d)
  by_cases q : r ≤ d
  · rw [Nat.min_eq_left q] at *
    omega
  · rw [Nat.min_eq_right (show d ≤ r by omega)] at *
    omega

theorem distinguishingSufficient {a b m : Nat} (h : a+b < m) : beats 1 1 a b m := by
  simp [beats]
  omega

theorem rateBoundary {a b m : Nat} : (∃ r d, beats r d a b m) ↔ a+b < m :=
  ⟨fun ⟨_,_,h⟩ => distinguishingNecessary h, fun h => ⟨1,1,distinguishingSufficient h⟩⟩

-- Identical conditional observation laws imply identical firing rates for every rule.

theorem commonLaw (r d : Nat) (xs : List Nat) (rule : Bin → Bool) :
    let bins := xs.map (fun w => Bin.mk (r*w) (d*w))
    let a := mass id (fun w => rule ⟨r*w,d*w⟩) xs
    let m := xs.sum
    a ≤ m ∧ rejectRisk rule bins = r*(m-a) ∧ acceptRisk rule bins = d*a := by
  induction xs with
  | nil => simp [rejectRisk, acceptRisk, mass]
  | cons x xs ih =>
    simp only [List.map_cons, List.sum_cons, rejectRisk, acceptRisk, mass] at *
    obtain ⟨hle, h₁, h₂⟩ := ih
    rw [h₁, h₂]
    by_cases h : rule ⟨r*x,d*x⟩ = true
    · simp [h, Nat.mul_add, hle]
      congr 1
      omega
    · simp [h]
      constructor
      · omega
      · rw [← Nat.mul_add]
        congr 1
        omega

theorem bayesCeiling (r d : Nat) (xs : List Nat) (rule : Bin → Bool) :
    let bins := xs.map (fun w => Bin.mk (r*w) (d*w))
    min r d * xs.sum ≤ rejectRisk rule bins + acceptRisk rule bins := by
  obtain ⟨ha, e₁, e₂⟩ := commonLaw r d xs rule
  dsimp only
  rw [e₁, e₂]
  exact noSignal _ _ _ _ ha


-- The two class risks for a threshold at k/l with a common rate denominator m.
def classMass (f : Bin → Nat) := mass f (fun _ => true)

theorem routingCriterion (zs : List Bin) (k l a b m : Nat) (hm : 0 < m)
    (alpha : acceptRisk (threshold k l) zs * m = classMass Bin.no zs * a)
    (beta : rejectRisk (threshold k l) zs * m = classMass Bin.yes zs * b) :
    (rejectRisk (threshold k l) zs + acceptRisk (threshold k l) zs < classMass Bin.yes zs ∧
     rejectRisk (threshold k l) zs + acceptRisk (threshold k l) zs < classMass Bin.no zs) ↔
    beats (classMass Bin.yes zs) (classMass Bin.no zs) a b m := by
  unfold beats
  rw [← alpha, ← beta, ← Nat.add_mul]
  have cut (x y : Nat) : x*m < y*m ↔ x < y := Nat.mul_lt_mul_right hm
  rw [Nat.lt_min, cut, cut]

-- Arbitrary observation types, including distinct observations of equal mass.
theorem indistinguishable (w : X → Nat) (xs : List X) (rule : X → Bool) (r d : Nat) :
    let pos := mass w rule xs
    let neg := mass w (fun x => !rule x) xs
    let total := mass w (fun _ => true) xs
    pos + neg = total ∧ min r d * total ≤ r*neg + d*pos := by
  have split : mass w rule xs + mass w (fun x => !rule x) xs =
      mass w (fun _ => true) xs := by
    induction xs with
    | nil => rfl
    | cons x xs ih =>
      simp only [mass]
      by_cases h : rule x = true <;> simp [h] <;> omega
  dsimp only
  refine ⟨split, ?_⟩
  rw [← split, Nat.mul_add]
  have h₁ := Nat.mul_le_mul_right (mass w rule xs) (Nat.min_le_right r d)
  have h₂ := Nat.mul_le_mul_right (mass w (fun x => !rule x) xs) (Nat.min_le_left r d)
  omega

theorem conflictCeiling (guess y z : Bool) :
    (if guess = y then 1 else 0) + (if guess = z then 1 else 0) ≤
      (if y = z then 2 else 1) := by
  cases guess <;> cases y <;> cases z <;> decide

theorem conflictAttained (y z : Bool) :
    (if y = y then 1 else 0) + (if y = z then 1 else 0) =
      (if y = z then 2 else 1) := by
  cases y <;> cases z <;> decide

end Gate
