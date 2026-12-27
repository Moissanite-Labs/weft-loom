import Init

namespace Highway

/- The two fields have disjoint coordinates. -/
abbrev Vec (n : Nat) := Fin n → Int

def combine {n} (v : Vec n × Vec n) (gate : Int) : Vec n :=
  fun i => v.1 i + gate * v.2 i

theorem preserve {n} (p h : Vec n) : combine (p,h) 0 = p := by
  funext i
  simp [combine]

theorem preserveLoss {n} (p h : Vec n) (loss : Vec n → Int) :
    loss (combine (p,h) 0) = loss p := by
  rw [preserve]

variable {α : Type}

def inner (xs : List α) (u v : α → Int) : Int :=
  (xs.map (fun x => u x * v x)).sum

def mix (u v : α → Int) (a : Int) := fun x => u x + a * v x

def energy (xs : List α) (u : α → Int) := inner xs u u

theorem energyExpansion (xs : List α) (u v : α → Int) (a : Int) :
    energy xs (mix u v a) =
      energy xs u + 2 * a * inner xs u v + a*a * energy xs v := by
  unfold energy inner
  induction xs with
  | nil => simp
  | cons x xs ih =>
    simp only [List.map_cons, List.sum_cons]
    rw [ih]
    unfold mix
    grind

theorem squarePositive (a : Int) (ha : a ≠ 0) : 0 < a*a := by
  by_cases h : 0 < a
  · exact Int.mul_pos h h
  · have t : 0 < -a := by omega
    simpa only [Int.neg_mul_neg] using Int.mul_pos t t

theorem energyNonnegative (xs : List α) (u : α → Int) : 0 ≤ energy xs u := by
  unfold energy inner
  induction xs with
  | nil => simp
  | cons x xs ih =>
    simp only [List.map_cons, List.sum_cons]
    by_cases h : u x = 0
    · simpa [h]
    · have := squarePositive _ h
      omega

theorem activeChannel (xs : List α) (v : α → Int)
    (active : ∃ x ∈ xs, v x ≠ 0) : 0 < energy xs v := by
  induction xs with
  | nil => simp at active
  | cons x xs ih =>
    have eq : energy (x::xs) v = v x * v x + energy xs v := by simp [energy, inner]
    rw [eq]
    by_cases h : v x = 0
    · obtain ⟨y, hy, hn⟩ := active
      have m : y ∈ xs := by
        rcases List.mem_cons.mp hy with rfl | hm
        · contradiction
        · exact hm
      simpa [h] using ih ⟨y, m, hn⟩
    · have := squarePositive _ h
      have := energyNonnegative xs v
      omega

theorem strictInterference (xs : List α) (u v : α → Int) (a : Int)
    (orth : inner xs u v = 0) (active : ∃ x ∈ xs, v x ≠ 0) (ha : a ≠ 0) :
    energy xs u < energy xs (mix u v a) := by
  rw [energyExpansion, orth]
  have pos := Int.mul_pos (squarePositive _ ha) (activeChannel xs v active)
  simp only [Int.mul_zero, Int.add_zero]
  omega

theorem strictSquaredError (xs : List α) (p y v : α → Int) (a : Int)
    (orth : inner xs (fun x => p x - y x) v = 0)
    (active : ∃ x ∈ xs, v x ≠ 0) (ha : a ≠ 0) :
    energy xs (fun x => p x - y x) < energy xs (fun x => mix p v a x - y x) := by
  have eq : (fun x => mix p v a x - y x) = mix (fun x => p x - y x) v a := by
    funext x
    simp only [mix]
    omega
  rw [eq]
  exact strictInterference xs _ v a orth active ha

theorem meanMargin (xs : List α) (p y v : α → Int) (a : Int)
    (orth : inner xs y v = 0) : inner xs y (mix p v a) = inner xs y p := by
  have h : inner xs y (mix p v a) = inner xs y p + a * inner xs y v := by
    clear orth
    unfold inner
    induction xs with
    | nil => simp
    | cons x xs ih =>
      simp only [List.map_cons, List.sum_cons]
      rw [ih]
      unfold mix
      grind
  rw [h, orth]
  simp

theorem targetAloneInsufficient :
    let y : Bool → Int := fun _ => 1
    let v : Bool → Int := fun b => if b then 1 else -1
    let p := fun b => y b - v b
    inner [false,true] y v = 0 ∧
    energy [false,true] (fun b => mix p v 1 b - y b) <
      energy [false,true] (fun b => p b - y b) := by decide

/- An integer cue with bounded perturbation, followed by a signed loop. -/
def positive (x : Int) : Bool := decide (0 ≤ x)

def cue (b : Bool) (δ : Int) := (if b then 2 else -2) + δ

theorem decodeCue (b : Bool) (δ : Int) (lo : -1 ≤ δ) (hi : δ ≤ 1) :
    positive (cue b δ) = b := by
  cases b <;> simp [positive, cue] <;> omega

def loop : List Bool → Bool
  | [] => false
  | b :: bs => b ^^ loop bs

def target (b : Bool) (s : List Bool) := b ^^ loop s

def hit (a b : Bool) : Nat := if a = b then 1 else 0

def pairedHits (f : List Bool → Bool) (ss : List (List Bool)) :=
  (ss.map fun s => hit (f s) (target false s) + hit (f s) (target true s)).sum

theorem syntaxChance (f : List Bool → Bool) (ss : List (List Bool)) :
    pairedHits f ss = ss.length := by
  unfold pairedHits
  induction ss with
  | nil => rfl
  | cons s ss ih =>
    rw [List.map_cons, List.sum_cons, ih, List.length_cons]
    unfold target
    cases f s <;> cases loop s <;> simp [hit] <;> omega

def evenFace : List Bool := [false, false, false, false]
def oddFace : List Bool := [false, false, false, true]

theorem noAdditive (u : Int → Int) (v : List Bool → Int) :
    ¬ ∀ b s, positive (u (cue b 0) + v s) = target b s := by
  intro h
  have a := h false evenFace
  have b := h false oddFace
  have c := h true evenFace
  have d := h true oddFace
  simp only [target, positive, show loop evenFace = false by rfl,
    show loop oddFace = true by rfl] at a b c d
  simp at a b c d
  omega

theorem noWeightedBridge (a b : Int) (u : Int → Int) (v : List Bool → Int) :
    ¬ ∀ t s, positive (a * u (cue t 0) + b * v s) = target t s :=
  noAdditive (fun x => a*u x) (fun s => b*v s)

theorem noAffine (a bias : Int) (weights : List Int) :
    ¬ ∀ b s, positive (a * cue b 0 +
      (bias + (List.zipWith (fun w e => w * cue e 0) weights s).sum)) = target b s :=
  noAdditive (fun x => a*x)
    (fun s => bias + (List.zipWith (fun w e => w * cue e 0) weights s).sum)

def embedded (x : Int) (s : List Int) : Bool :=
  if loop (s.map positive) then !(positive x) else positive x

theorem decodeEdges (edges : List (Bool × Int))
    (bound : ∀ z ∈ edges, -1 ≤ z.2 ∧ z.2 ≤ 1) :
    (edges.map (fun z => cue z.1 z.2)).map positive = edges.map Prod.fst := by
  induction edges with
  | nil => rfl
  | cons z zs ih =>
    obtain ⟨l,h⟩ := bound z (by simp)
    simp only [List.map_cons, decodeCue z.1 z.2 l h]
    rw [ih (fun x hx => bound x (by simp [hx]))]

theorem exactComposition (b : Bool) (δ : Int) (edges : List (Bool × Int))
    (lo : -1 ≤ δ) (hi : δ ≤ 1) (bound : ∀ z ∈ edges, -1 ≤ z.2 ∧ z.2 ≤ 1) :
    embedded (cue b δ) (edges.map fun z => cue z.1 z.2) =
      target b (edges.map Prod.fst) := by
  unfold embedded target
  rw [decodeEdges edges bound, decodeCue b δ lo hi]
  cases b <;> cases loop (edges.map Prod.fst) <;> rfl

/- Depth counts binary gates. Each leaf has access to one edge or the query. -/
inductive Circuit : Nat → Type where
  | leaf (index : Nat) : Circuit 0
  | query : Circuit 0
  | join {d} (f : Int → Int → Int) (left right : Circuit d) : Circuit (d+1)

def evaluate {d} (c : Circuit d) (x : Int) (s : Nat → Bool) : Int :=
  match c with
  | .leaf i => cue (s i) 0
  | .query => x
  | .join f l r => f (evaluate l x s) (evaluate r x s)

theorem supportBound {d} (c : Circuit d) :
    ∃ l : List Nat, l.length ≤ 2^d ∧ ∀ x s t,
      (∀ i ∈ l, s i = t i) → evaluate c x s = evaluate c x t := by
  induction c with
  | leaf i =>
    refine ⟨[i], by simp, ?_⟩
    intro x s t h
    simp [evaluate, h i (by simp)]
  | query => exact ⟨[], by decide, fun _ _ _ _ => rfl⟩
  | @join d f a b ha hb =>
    obtain ⟨l, hl, el⟩ := ha
    obtain ⟨r, hr, er⟩ := hb
    refine ⟨l++r, ?_, ?_⟩
    · rw [List.length_append, Nat.pow_succ]
      omega
    · intro x s t h
      simp only [evaluate]
      rw [el x s t (fun i hi => h i (List.mem_append.mpr (.inl hi))),
          er x s t (fun i hi => h i (List.mem_append.mpr (.inr hi)))]

def pulse (j i : Nat) := decide (i = j)

theorem allOff (l : List Nat) : loop (l.map (fun _ => false)) = false := by
  induction l with
  | nil => rfl
  | cons i l ih => simp [loop, ih]

theorem onePulse (l : List Nat) (nd : l.Nodup) (j : Nat) :
    loop (l.map (pulse j)) = decide (j ∈ l) := by
  induction l with
  | nil => simp [loop]
  | cons i l ih =>
    obtain ⟨fresh, rest⟩ := List.nodup_cons.mp nd
    simp only [List.map_cons, loop, ih rest, List.mem_cons]
    by_cases e : i = j
    · subst i
      simp [pulse, fresh]
    · have e' : j ≠ i := Ne.symm e
      simp [pulse, e, e']

theorem shallowFailure {d k} (c : Circuit d) (big : 2^d < k) :
    ¬ ∀ b s, positive (evaluate c (cue b 0) s) =
      target b ((List.range k).map s) := by
  intro solveAll
  obtain ⟨l, hl, eq⟩ := supportBound c
  have sub : List.range k ⊆ l := by
    intro j hj
    by_cases h : j ∈ l
    · exact h
    · have same := eq (cue false 0) (fun _ => false) (pulse j) (by
        intro i hi
        have ne : i ≠ j := by
          intro e
          exact h (e ▸ hi)
        simp [pulse, ne])
      have bad := congrArg positive same
      rw [solveAll, solveAll, target, target, allOff,
          onePulse _ List.nodup_range] at bad
      simp [hj] at bad
  have n := List.nodup_range.length_le_of_subset sub
  rw [List.length_range] at n
  omega

/- The supplied potential is a certificate on every connected component. -/
structure Edge where
  src : Nat
  dst : Nat
  flip : Bool

abbrev Potential := Nat → Bool

def verifyEdge (p : Potential) (e : Edge) :=
  decide (p e.dst = (p e.src ^^ e.flip))

def check (closed : Bool) (es : List Edge) (p : Potential) :=
  closed && es.all (verifyEdge p)

inductive Walk (es : List Edge) : Nat → Nat → Bool → Prop where
  | stop (i) : Walk es i i false
  | step {i j t} (e : Edge) (inGraph : e ∈ es)
      (link : (j = e.src ∧ i = e.dst) ∨ (j = e.dst ∧ i = e.src))
      {k} (prev : Walk es k j t) : Walk es k i (t ^^ e.flip)

def Frustrated (es : List Edge) := ∃ i, Walk es i i true

theorem checkedIff (closed : Bool) (es : List Edge) (p : Potential) :
    check closed es p = true ↔
      closed = true ∧ ∀ e ∈ es, p e.dst = (p e.src ^^ e.flip) := by
  simp [check, List.all_eq_true, verifyEdge]

theorem propagate {es : List Edge} {p : Potential} {closed : Bool}
    (ok : check closed es p = true) {i j t} (walk : Walk es i j t) :
    p j = (p i ^^ t) := by
  induction walk with
  | stop => simp
  | @step i j t e mem link k prev ih =>
    have he := ((checkedIff _ _ _).mp ok).2 e mem
    rw [← Bool.xor_assoc, ← ih]
    rcases link with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
    · exact he
    · rw [he, Bool.xor_assoc, Bool.xor_self]
      simp

theorem rejectCycle {es : List Edge} (bad : Frustrated es)
    (p : Potential) (closed : Bool) : check closed es p = false := by
  obtain ⟨i, walk⟩ := bad
  apply Bool.eq_false_iff.mpr
  intro ok
  have h := propagate ok walk
  cases h' : p i <;> simp [h'] at h

theorem pathIndependent {es : List Edge} {p : Potential} {closed : Bool}
    (ok : check closed es p = true) {i j t u}
    (a : Walk es i j t) (b : Walk es i j u) : t = u := by
  have h := (propagate ok a).symm.trans (propagate ok b)
  cases h' : p i <;> simp [h'] at h <;> exact h

theorem rejectPartial (es : List Edge) (p : Potential) :
    check false es p = false := rfl

def gate (closed : Bool) (es : List Edge) (p : Potential) : Int :=
  if check closed es p then 1 else 0

theorem forcedZero {es : List Edge} (bad : Frustrated es)
    (p : Potential) (closed : Bool) : gate closed es p = 0 := by
  simp [gate, rejectCycle bad]

theorem fallback {n} {es : List Edge} (bad : Frustrated es)
    (p : Potential) (closed : Bool) (base graph : Vec n) (loss : Vec n → Int) :
    loss (combine (base,graph) (gate closed es p)) = loss base := by
  rw [forcedZero bad, preserveLoss base graph loss]

theorem fallbackBound {n} {es : List Edge} (bad : Frustrated es)
    (p : Potential) (closed : Bool) (base graph : Vec n)
    (loss : Vec n → Int) {bound : Int} (h : loss base ≤ bound) :
    loss (combine (base,graph) (gate closed es p)) ≤ bound := by
  rw [fallback bad p closed base graph loss]
  exact h

/- A scalar projection cannot distinguish a nonzero integer kernel vector. -/
abbrev Pair := Int × Int

def bottle (a b bias : Int) (φ : Int → Int) (z : Pair) :=
  φ (bias + a*z.1 + b*z.2)

theorem kernelCollision (a b bias : Int) (φ : Int → Int) (nonzero : a ≠ 0 ∨ b ≠ 0) :
    (b,-a) ≠ ((0,0) : Pair) ∧
      bottle a b bias φ (b,-a) = bottle a b bias φ (0,0) := by
  constructor
  · intro h
    have e := congrArg Prod.fst h
    have f := congrArg Prod.snd h
    simp at e f
    omega
  · simp only [bottle]
    congr 1
    grind

theorem downstreamCollision {X Y Z : Type} (f : X → Y) (read : Y → Z)
    {x y : X} (h : f x = f y) : read (f x) = read (f y) :=
  congrArg read h

theorem splitDistinct {X Y : Type} (p q : X) {x y : Y} (h : x ≠ y) :
    (p,x) ≠ (q,y) := fun e => h (congrArg Prod.snd e)

theorem quantisedCollision :
    (0 : Int) ≠ 1 ∧ (0 : Int)/2 = 1/2 := by decide

theorem scalingCanSeparate (x y : Int) (hne : x ≠ y) :
    (2*x : Int) / 2 ≠ (2*y : Int) / 2 := by omega

/- Scatter equals the population variance times the squared sample count. -/
def scatter (xs : List α) (p : α → Int) :=
  let s := inner xs (fun _ => 1) p
  (xs.length : Int) * energy xs p - s*s

theorem varianceIncrease (xs : List α) (y v : α → Int) (a : Int)
    (orth : inner xs y v = 0) (centred : inner xs (fun _ => 1) v = 0)
    (active : ∃ x ∈ xs, v x ≠ 0) (ha : a ≠ 0) :
    scatter xs y < scatter xs (mix y v a) := by
  have strict := strictInterference xs y v a orth active ha
  obtain ⟨x, h, _⟩ := active
  have n := List.length_pos_of_mem h
  have hm := Int.mul_lt_mul_of_pos_left strict (show (0:Int) < xs.length by omega)
  simp only [scatter]
  rw [meanMargin xs y _ v a centred]
  omega

theorem nonnegativeSum (xs : List α) (f : α → Int)
    (h : ∀ x ∈ xs, 0 ≤ f x) : 0 ≤ (xs.map f).sum := by
  induction xs with
  | nil => simp
  | cons x xs ih =>
    have u := h x (by simp)
    have v := ih (fun y hy => h y (by simp [hy]))
    rw [List.map_cons, List.sum_cons]
    omega

theorem strictSum (xs : List α) (f : α → Int)
    (h : ∀ x ∈ xs, 0 ≤ f x) (active : ∃ x ∈ xs, f x ≠ 0) :
    0 < (xs.map f).sum := by
  induction xs with
  | nil => simp at active
  | cons x xs ih =>
    have u := h x (by simp)
    have v : ∀ y ∈ xs, 0 ≤ f y := fun y hy => h y (by simp [hy])
    rw [List.map_cons, List.sum_cons]
    by_cases hx : f x = 0
    · obtain ⟨y, hy, hn⟩ := active
      have m : y ∈ xs := by
        rcases List.mem_cons.mp hy with rfl | hm
        · contradiction
        · exact hm
      have := ih v ⟨y,m,hn⟩
      omega
    · have := nonnegativeSum _ _ v
      omega

theorem damagedMargin (xs : List α) (p y v : α → Int) (a : Int)
    (orth : inner xs y v = 0) (active : ∃ x ∈ xs, y x ≠ 0 ∧ v x ≠ 0) (ha : a ≠ 0) :
    ∃ x ∈ xs, y x * mix p v a x < y x * p x := by
  let f := fun x => y x * (a * v x)
  have total : (xs.map f).sum = a * inner xs y v := by
    clear orth active
    unfold inner
    induction xs with
    | nil => simp
    | cons x xs ih =>
      rw [List.map_cons, List.sum_cons, ih, List.map_cons, List.sum_cons]
      unfold f
      grind
  apply Classical.byContradiction
  intro none
  have hn : ∀ x ∈ xs, 0 ≤ f x := by
    intro x hx
    have h : ¬ y x * mix p v a x < y x * p x := fun bad => none ⟨x,hx,bad⟩
    rw [mix, Int.mul_add] at h
    unfold f
    omega
  obtain ⟨x, hx, sy, sv⟩ := active
  have positiveSum := strictSum xs f hn ⟨x,hx,Int.mul_ne_zero sy (Int.mul_ne_zero ha sv)⟩
  rw [total, orth, Int.mul_zero] at positiveSum
  omega

/- Existence of a certificate needs no connectedness assumption. -/
theorem joinWalk {es : List Edge} {i j k a b} (u : Walk es i j a) (v : Walk es j k b) :
    Walk es i k (a ^^ b) := by
  induction v with
  | stop => simpa using u
  | step e mem link prev ih =>
    rw [← Bool.xor_assoc]
    exact .step e mem link (ih u)

theorem reverseWalk {es : List Edge} {i j a} (u : Walk es i j a) :
    Walk es j i a := by
  induction u with
  | stop => exact .stop _
  | @step i j t e mem link k prev ih =>
    have rev : Walk es i j (false ^^ e.flip) :=
      .step e mem (by
        rcases link with ⟨h,g⟩ | ⟨h,g⟩
        · exact .inr ⟨g,h⟩
        · exact .inl ⟨g,h⟩) (.stop i)
    simpa [Bool.xor_comm] using joinWalk rev ih

theorem uniqueTransport {es : List Edge} (good : ¬ Frustrated es)
    {i j a b} (u : Walk es i j a) (v : Walk es i j b) : a = b := by
  have w := joinWalk u (reverseWalk v)
  cases a <;> cases b <;> first | rfl | exact False.elim (good ⟨i,w⟩)

def reaches (es : List Edge) (i r : Nat) := ∃ b, Walk es r i b

noncomputable def selectRoot (p : Nat → Prop) : Nat := by
  classical
  exact if h : ∃ r, p r then Classical.choose h else 0

theorem selected (es : List Edge) (i : Nat) :
    reaches es i (selectRoot (reaches es i)) := by
  have h : ∃ r, reaches es i r := ⟨i,false,.stop i⟩
  unfold selectRoot
  rw [dite_eq_left h]
  exact Classical.choose_spec h

theorem sameRoots {es : List Edge} {i j t} (w : Walk es i j t) :
    reaches es i = reaches es j := by
  funext r
  apply propext
  constructor
  · rintro ⟨b,u⟩
    exact ⟨_,joinWalk u w⟩
  · rintro ⟨b,u⟩
    exact ⟨_,joinWalk u (reverseWalk w)⟩

theorem completeCheck (es : List Edge) (good : ¬ Frustrated es) :
    ∃ p, check true es p = true := by
  let p := fun i => Classical.choose (selected es i)
  have routes : ∀ i, Walk es (selectRoot (reaches es i)) i (p i) :=
    fun i => Classical.choose_spec (selected es i)
  refine ⟨p, (checkedIff _ _ _).mpr ⟨rfl, ?_⟩⟩
  intro e he
  have w : Walk es e.src e.dst (false ^^ e.flip) :=
    .step e he (.inl ⟨rfl,rfl⟩) (.stop _)
  have src := routes e.src
  rw [sameRoots w] at src
  exact uniqueTransport good (routes e.dst) (.step e he (.inl ⟨rfl,rfl⟩) src)

theorem certificateCharacterisation (es : List Edge) :
    (∃ p, check true es p = true) ↔ ¬ Frustrated es := by
  constructor
  · rintro ⟨p,h⟩ bad
    rw [rejectCycle bad] at h
    contradiction
  · exact completeCheck es

end Highway
