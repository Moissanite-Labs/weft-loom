import Init

namespace GraphInference
open Std Lean.Grind
set_option maxHeartbeats 1000000

/- A straight-line grammar. A production is indexed by its entire right subtree
shape, including the leaf character. The table is the quotient by equality. -/
inductive Tree where
  | leaf
  | fork (left right : Tree)

def tower : Nat → Tree
  | 0 => .leaf
  | n+1 => .fork (tower n) (tower n)

def span : Tree → Nat
  | .leaf => 1
  | .fork u v => span u + span v

def contains (x : Tree) : Tree → Prop
  | .leaf => x = .leaf
  | .fork u v => x = .fork u v ∨ contains x u ∨ contains x v

def table : Nat → List Tree
  | 0 => [.leaf]
  | n+1 => tower (n+1) :: table n

theorem exponentialYield (n : Nat) : span (tower n) = 2^n := by
  induction n with
  | zero => rfl
  | succ n ih => simp [tower,span,ih,Nat.pow_succ,Nat.mul_two]

theorem tableComplete (n : Nat) (x : Tree) : x ∈ table n ↔ contains x (tower n) := by
  induction n with
  | zero => simp [table,tower,contains]
  | succ n ih => simp [table,tower,contains,ih]

theorem shorterEntries (n : Nat) (x : Tree) (h : x ∈ table n) : span x ≤ 2^n := by
  induction n with
  | zero => simp [table] at h; subst x; decide
  | succ n ih =>
    rw [table,List.mem_cons] at h
    rcases h with rfl|h
    · exact Nat.le_of_eq (exponentialYield _)
    · rw [Nat.pow_succ]; have := ih h; omega

theorem quotientSize (n : Nat) : (table n).Nodup ∧ (table n).length = n+1 := by
  induction n with
  | zero => simp [table]
  | succ n ih =>
    have fresh : tower (n+1) ∉ table n := by
      intro h
      have v := shorterEntries _ _ h
      rw [exponentialYield,Nat.pow_succ] at v
      have : 0 < 2^n := Nat.pow_pos (by decide)
      omega
    simp [table,fresh,ih]

-- Attach absolute offsets during traversal, then project them away.
def scan : Tree → Nat → List (Nat × Tree)
  | .leaf, p => [(p,.leaf)]
  | .fork u v, p => (p,.fork u v) :: (scan u p ++ scan v (p+span u))

theorem offsetInvariant (t : Tree) (p q : Nat) :
    (scan t p).map Prod.snd = (scan t q).map Prod.snd := by
  induction t generalizing p q with
  | leaf => rfl
  | fork a b ha hb =>
    simp only [scan,List.map_cons,List.map_append]
    rw [ha p q,hb (p+span a) (q+span a)]

theorem embedded (x a b : Tree) (p : Nat) (h : x ∈ (scan b 0).map Prod.snd) :
    x ∈ (scan (.fork a b) p).map Prod.snd := by
  rw [offsetInvariant b 0 (p+span a)] at h
  simp [scan,h]

-- Width bound applies to any dictionary, including prefix-free dictionaries.
theorem partitionBound (widths : List Nat) (k : Nat) (h : ∀ w ∈ widths, w ≤ k) :
    widths.sum ≤ widths.length * k := by
  induction widths with
  | nil => simp
  | cons a l ih =>
    simp only [List.sum_cons,List.length_cons,Nat.succ_mul]
    have := h a (by simp)
    have := ih (by grind)
    omega

theorem dictionarySeparation (n k : Nat) (widths : List Nat)
    (h : ∀ w ∈ widths, w ≤ k) (cover : widths.sum = span (tower n)) :
    2^n ≤ widths.length*k ∧ (table n).length = n+1 := by
  have := partitionBound widths k h
  rw [cover,exponentialYield] at this
  exact ⟨this,(quotientSize n).2⟩

-- Leftmost greedy aa merge on an all-a run, counting complete pairs only.
def starts : Nat → Nat → List Nat
  | 0, _ => []
  | n+1, p => p :: starts n (p+2)

theorem pairPhase (n p x : Nat) (h : x ∈ starts n p) :
    ∃ j, j < n ∧ x = p+2*j := by
  induction n generalizing p with
  | zero => simp [starts] at h
  | succ n ih =>
    rw [starts,List.mem_cons] at h
    rcases h with h|h
    · exact ⟨0,by omega,by omega⟩
    · obtain ⟨j,hj,hx⟩ := ih _ h
      exact ⟨j+1,by omega,by omega⟩

theorem boundaryDrift (n m p x : Nat) (h : x ∈ starts n p) :
    x ∉ starts m (p+1) := by
  intro g
  obtain ⟨j,_,_⟩ := pairPhase _ _ _ h
  obtain ⟨k,_,_⟩ := pairPhase _ _ _ g
  omega

-- The ordered two-neighbour update includes multiset hashing as a special case.
def wl {C : Type} (hash : C → C → C → C) (base : C)
    (l r : Fin 6 → Fin 6) : Nat → Fin 6 → C
  | 0, _ => base
  | n+1, x => hash (wl hash base l r n x) (wl hash base l r n (l x))
      (wl hash base l r n (r x))

theorem regularBlind {C : Type} (hash : C → C → C → C) (base : C)
    (l r s t : Fin 6 → Fin 6) (n : Nat) (x y : Fin 6) :
    wl hash base l r n x = wl hash base s t n y := by
  induction n generalizing x y with
  | zero => rfl
  | succ n ih => simp only [wl,ih x y,ih (l x) (s y),ih (r x) (t y)]

def ring6 (x : Fin 6) : Fin 6 := (x+1)
def tri2 (x : Fin 6) : Fin 6 :=
  match x with
  | 0 => 1 | 1 => 2 | 2 => 0 | 3 => 4 | 4 => 5 | 5 => 3
def inverse6 (r : Fin 6 → Fin 6) (x : Fin 6) := r (r (r (r (r x))))
def adj (r : Fin 6 → Fin 6) (x y : Fin 6) := r x = y ∨ r y = x
instance (r : Fin 6 → Fin 6) (x y : Fin 6) : Decidable (adj r x y) := by unfold adj; infer_instance

theorem wlWitness {C : Type} (hash : C → C → C → C) (base : C) (n : Nat) :
    wl hash base (inverse6 ring6) ring6 n = wl hash base (inverse6 tri2) tri2 n := by
  funext x
  exact regularBlind _ _ _ _ _ _ _ _ _

theorem triangleDistinguishes :
    (∀ x y z, adj ring6 x y → adj ring6 y z → ¬ adj ring6 z x) ∧
    (adj tri2 0 1 ∧ adj tri2 1 2 ∧ adj tri2 2 0) := by decide

theorem noIsomorphism (f : Fin 6 → Fin 6)
    (h : ∀ x y, adj tri2 x y → adj ring6 (f x) (f y)) : False := by
  obtain ⟨a,b,c⟩ := triangleDistinguishes.2
  exact triangleDistinguishes.1 _ _ _ (h _ _ a) (h _ _ b) (h _ _ c)

/- Boundary and interior may have any dimensions. The additive maps can be
instantiated with matrix-vector products over any ordered field. -/
section Blocks
variable {X Y R : Type} [AddCommGroup X] [AddCommGroup Y] [Field R]
structure Network (X Y : Type) [AddCommGroup X] [AddCommGroup Y] where
  A : X → X
  B : Y → X
  C : X → Y
  D : Y → Y
  inv : Y → Y
  right : ∀ y, D (inv y) = y
  left : ∀ y, inv (D y) = y
  addD : ∀ u v, D (u+v) = D u + D v
  addB : ∀ u v, B (u+v) = B u + B v

variable (L : Network X Y)
def liftY (x : X) := L.inv (-L.C x)
def schur (x : X) := L.A x + L.B (liftY L x)
def solves (b x : X) (y : Y) := L.A x + L.B y = b ∧ L.C x + L.D y = 0

theorem harmonic (x : X) : L.C x + L.D (liftY L x) = 0 := by
  rw [liftY,L.right]; exact AddCommGroup.add_neg_cancel _

theorem uniqueInterior (x : X) (y : Y) :
    L.C x + L.D y = 0 ↔ y = liftY L x := by
  constructor
  · intro h
    have eq : L.D y = -L.C x := by
      rw [← AddCommMonoid.zero_add (L.D y),← AddCommGroup.neg_add_cancel (L.C x),
          AddCommMonoid.add_assoc,h,AddCommMonoid.add_zero]
    exact (L.left y).symm.trans (congrArg L.inv eq)
  · rintro rfl
    exact harmonic L x

theorem schurSolve (b x : X) (y : Y) :
    solves L b x y ↔ schur L x = b ∧ y = liftY L x := by
  unfold solves schur
  rw [uniqueInterior]
  grind

theorem greenBlock (G : X → X × Y) (S : X → X)
    (full : ∀ b, solves L b (G b).1 (G b).2)
    (left : ∀ x, S (schur L x) = x) (b : X) : (G b).1 = S b := by
  have h := ((schurSolve L _ _ _).mp (full b)).1
  exact (left _).symm.trans (congrArg S h)

omit [Field R] in
theorem resistance (G : X → X × Y) (S : X → X) (volt : X → R)
    (full : ∀ b, solves L b (G b).1 (G b).2)
    (left : ∀ x, S (schur L x) = x) (dipole : X) :
    volt (G dipole).1 = volt (S dipole) :=
  congrArg volt (greenBlock L G S full left dipole)

variable (p : X → X → R) (q : Y → Y → R)
def energy (x : X) (y : Y) :=
  p x (L.A x + L.B y) + q y (L.C x + L.D y)

theorem boundaryForm (zero : ∀ y, q y 0 = 0) (x : X) :
    energy L p q x (liftY L x) = p x (schur L x) := by
  unfold energy schur
  rw [harmonic,zero]
  grind

theorem completeSquare
    (pa : ∀ x y z, p x (y+z) = p x y + p x z)
    (qa : ∀ y z u, q (y+z) u = q y u + q z u)
    (qn : ∀ y z, q y (-z) = -q y z)
    (cross : ∀ x y, p x (L.B y) = q y (L.C x))
    (sym : ∀ y z, q y (L.D z) = q z (L.D y)) (x : X) (v : Y) :
    energy L p q x (liftY L x+v) = p x (schur L x) + q v (L.D v) := by
  have h : L.C x + (L.D (liftY L x) + L.D v) = L.D v := by
    have := harmonic L x
    rw [← AddCommMonoid.add_assoc,this,AddCommMonoid.zero_add]
  have e : L.A x + (L.B (liftY L x) + L.B v) = schur L x + L.B v := by
    unfold schur; exact (AddCommMonoid.add_assoc _ _ _).symm
  unfold energy
  rw [L.addB,L.addD,h,e,pa,qa,sym (liftY L x) v,cross]
  unfold liftY
  rw [L.right,qn]
  grind

theorem schurSubtract (x : X) : schur L x = L.A x - L.B (L.inv (L.C x)) := by
  have dz : L.D 0 = 0 := by
    have h := L.addD 0 0
    rw [AddCommMonoid.add_zero] at h
    have a := congrArg (fun v => -L.D 0 + v) h
    rw [← AddCommMonoid.add_assoc,AddCommGroup.neg_add_cancel,AddCommMonoid.zero_add] at a
    exact a.symm
  have h : liftY L x + L.inv (L.C x) = 0 := by
    have eq : L.D (liftY L x + L.inv (L.C x)) = L.D 0 := by
      rw [L.addD,dz,liftY,L.right,L.right,AddCommGroup.neg_add_cancel]
    exact (L.left _).symm.trans ((congrArg L.inv eq).trans (L.left _))
  have bz : L.B 0 = 0 := by
    have a := L.addB 0 0
    rw [AddCommMonoid.add_zero] at a
    have e := congrArg (fun v => -L.B 0 + v) a
    rw [← AddCommMonoid.add_assoc,AddCommGroup.neg_add_cancel,AddCommMonoid.zero_add] at e
    exact e.symm
  have e := congrArg L.B h
  rw [L.addB,bz] at e
  unfold schur
  rw [AddCommGroup.sub_eq_add_neg]
  have a := congrArg (fun v => v + -L.B (L.inv (L.C x))) e
  rw [AddCommMonoid.add_assoc,AddCommGroup.add_neg_cancel,AddCommMonoid.add_zero,
    AddCommMonoid.zero_add] at a
  rw [a]

-- Multiplying L on the right by the unit lower block shear.
theorem blockTriangular (x : X) (v : Y) :
    (L.A x + L.B (liftY L x+v),L.C x + L.D (liftY L x+v)) =
    (schur L x + L.B v,L.D v) := by
  rw [L.addB,L.addD,← AddCommMonoid.add_assoc,← AddCommMonoid.add_assoc (L.C x),
      harmonic,AddCommMonoid.zero_add]
  rfl

end Blocks

section Scalar
variable {R : Type} [Field R]

theorem pivotDet (a b c d i : R) (hi : d*i=1) :
    a*d-b*c = d*(a-b*i*c) := by grind

def det3 (a b c d e f g h i : R) :=
  a*(e*i-f*h)-b*(d*i-f*g)+c*(d*h-e*g)

theorem twoPivots (a b c d e f g h i j : R) (hj : i*j=1) :
    det3 a b c d e f g h i =
    i*((a-c*j*g)*(e-f*j*h)-(b-c*j*h)*(d-f*j*g)) := by
  unfold det3
  grind

inductive Chain : R → List R → R → Prop where
  | stop (x : R) : Chain x [] x
  | step {x y z p : R} {ps : List R} : x = p*y → Chain y ps z → Chain x (p::ps) z

theorem determinantTelescope {x y : R} {ps : List R} (h : Chain x ps y) :
    x = ps.prod*y := by
  induction h with
  | stop => simp [List.prod_nil]; grind
  | step h _ ih => rw [List.prod_cons,h,ih]; grind

theorem seriesLaw (a b i u v : R) (hi : (a+b)*i=1) :
    let z := (a*u+b*v)*i
    a*(u-z)^2+b*(v-z)^2 = a*b*i*(u-v)^2 := by
  dsimp
  have h : (a+b)*i^2=i := by grind
  grind

theorem unitCurrent (a b r s : R) (ha : a*r=1) (hb : b*s=1) :
    a*((r+s)-s)=1 ∧ b*s=1 ∧ a*b*(r+s)=a+b := by grind
end Scalar

section Markov
variable {R : Type} [Field R] [LE R] [LT R] [LawfulOrderLT R]
  [IsLinearOrder R] [OrderedRing R]
variable {E : Type}
def total (rows : List (E × R)) (f : E → R) : R :=
  match rows with
  | [] => 0
  | (x,w)::xs => w*f x + total xs f

theorem weightedMonotone (rows : List (E × R)) (f g : E → R)
    (pos : ∀ e ∈ rows, 0 ≤ e.2) (le : ∀ x, f x ≤ g x) :
    total rows f ≤ total rows g := by
  induction rows with
  | nil => simp [total]
  | cons e xs ih =>
    obtain ⟨x,w⟩ := e
    have hw : 0 ≤ w := pos (x,w) (by simp)
    have hx := OrderedRing.mul_le_mul_of_nonneg_left (le x) hw
    have ht := ih (by grind)
    rw [total,total]; grind

omit [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R] in
theorem moments (rows : List (E × R)) (f : E → R) (a : R) :
    total rows (fun x => (f x-a)^2) =
    total rows (fun x => (f x)^2) - 2*a*total rows f + a^2*total rows (fun _ => 1) := by
  induction rows with
  | nil => simp [total]; grind
  | cons e xs ih =>
    obtain ⟨x,w⟩ := e
    simp only [total,ih]
    grind

theorem jensenRow (rows : List (E × R)) (f : E → R)
    (pos : ∀ e ∈ rows, 0 ≤ e.2) (mass : total rows (fun _ => 1) = 1) :
    (total rows f)^2 ≤ total rows (fun x => (f x)^2) := by
  have nonneg : 0 ≤ total rows (fun x => (f x-total rows f)^2) := by
    generalize total rows f = a
    clear mass
    induction rows with
    | nil => simp [total]
    | cons e xs ih =>
      obtain ⟨x,w⟩ := e
      have hw : 0 ≤ w := pos (x,w) (by simp)
      have := OrderedRing.mul_nonneg hw (OrderedRing.sq_nonneg (a:=f x-a))
      have ht := ih (by grind)
      rw [total]; grind
  rw [moments,mass] at nonneg
  grind

-- Edge differences transported by a nonnegative coupling with stationary edge mass.
theorem dirichletContraction (edges : List (E × R)) (K : E → List (E × R))
    (before after : E → R) (weights : ∀ e ∈ edges, 0 ≤ e.2)
    (pos : ∀ x, ∀ e ∈ K x, 0 ≤ e.2) (stoch : ∀ x, total (K x) (fun _ => 1) = 1)
    (coupling : ∀ x, after x = total (K x) before)
    (stationary : ∀ f, total edges (fun x => total (K x) f) = total edges f) :
    total edges (fun x => (after x)^2) ≤ total edges (fun x => (before x)^2) := by
  rw [← stationary (fun x => (before x)^2)]
  apply weightedMonotone _ _ _ weights
  intro x
  rw [coupling]
  exact jensenRow _ _ (pos x) (stoch x)

theorem binaryMix (u v p q : R) (hp : 0 ≤ p) (hp' : p ≤ 1)
    (hq : 0 ≤ q) (hq' : q ≤ 1) :
    ((p*u+(1-p)*v)-(q*u+(1-q)*v))^2 ≤ (u-v)^2 := by
  have h := OrderedRing.mul_nonneg (show 0 ≤ 1-p+q by grind) (show 0 ≤ 1+p-q by grind)
  have := OrderedRing.mul_nonneg h (OrderedRing.sq_nonneg (a:=u-v))
  grind

-- A permutation of the middle and final vertex of a three-vertex path.
theorem pathFailure (x : R) (h : x ≠ 0) :
    (0-x)^2+(x-2*x)^2 < (0-2*x)^2+(2*x-x)^2 := by
  have := OrderedRing.sq_pos h
  grind
end Markov

/- Tree transport trivialises the fibres. For a connected graph each extra
edge contributes one based loop, and fixing every such loop is sufficient. -/
section Transport
variable {V E X : Type} [Zero X]
structure Frames (V E X : Type) [Zero X] where
  fromV : E → V
  toV : E → V
  frame : V → X → X
  back : V → X → X
  edge : E → X → X
  left : ∀ v x, back v (frame v x) = x
  right : ∀ v x, frame v (back v x) = x
  anchored : ∀ v, frame v 0 = 0

variable (U : Frames V E X)
def loopAt (e : E) (x : X) := U.back (U.toV e) (U.edge e (U.frame (U.fromV e) x))
def parallel (s : V → X) := ∀ e, U.edge e (s (U.fromV e)) = s (U.toV e)

theorem parallelIff (x : X) :
    parallel U (fun v => U.frame v x) ↔ ∀ e, loopAt U e x = x := by
  constructor
  · intro h e
    unfold loopAt
    rw [h e,U.left]
  · intro h e
    have z := congrArg (U.frame (U.toV e)) (h e)
    unfold loopAt at z
    rw [U.right] at z
    exact z

theorem fullFlatness :
    (∀ x, parallel U (fun v => U.frame v x)) ↔ ∀ e x, loopAt U e x = x := by
  simp only [parallelIff]; grind

theorem commonFixed (r : V) (tree : ∀ s, parallel U s → ∀ v, s v = U.frame v (s r)) :
    (∃ s, parallel U s ∧ s r ≠ 0) ↔ (∃ x, x ≠ 0 ∧ ∀ e, loopAt U e x = x) := by
  constructor
  · rintro ⟨s,h,ne⟩
    refine ⟨s r,ne,(parallelIff U _).mp ?_⟩
    have eq := funext (tree s h)
    exact eq ▸ h
  · rintro ⟨x,ne,h⟩
    refine ⟨_,(parallelIff U x).mpr h,?_⟩
    intro hz
    have z : U.frame r x = U.frame r 0 := hz.trans (U.anchored r).symm
    have := congrArg (U.back r) z
    rw [U.left,U.left] at this
    exact ne this

theorem fixedFreeObstruction (e : E) (h : ∀ x, loopAt U e x = x → x = 0)
    (x : X) (hs : parallel U (fun v => U.frame v x)) : x = 0 :=
  h x ((parallelIff U x).mp hs e)

def mirror (p : Int × Int) := (p.1,-p.2)
theorem nonflatKernel :
    (∀ p, (mirror p).1^2+(mirror p).2^2 = p.1^2+p.2^2) ∧
    mirror (1,0) = (1,0) ∧ mirror (0,1) ≠ (0,1) := by
  exact ⟨by simp [mirror]; grind,by decide,by decide⟩
end Transport

section Gap
variable {R : Type} [Field R] [LE R] [LT R] [LawfulOrderLT R]
  [IsLinearOrder R] [OrderedRing R]

theorem energyZero {E : Type} (es : List E) (f : E → R) (pos : ∀ e, 0 ≤ f e) :
    (es.map f).sum = 0 ↔ ∀ e ∈ es, f e = 0 := by
  have nonneg : ∀ l : List E, 0 ≤ (l.map f).sum := by
    intro l
    induction l with
    | nil => simp
    | cons e l ih => simp only [List.map_cons,List.sum_cons]; have := pos e; grind
  induction es with
  | nil => simp
  | cons e l ih =>
    simp only [List.map_cons,List.sum_cons]
    have := nonneg l
    have := pos e
    grind

theorem laplacianKernel {V E X : Type} [Zero X] (U : Frames V E X)
    (es : List E) (covers : ∀ e, e ∈ es) (res : (V → X) → E → R)
    (pos : ∀ s e, 0 ≤ res s e)
    (zero : ∀ s e, res s e = 0 ↔ U.edge e (s (U.fromV e)) = s (U.toV e))
    (lap : (V → X) → V → X) (pair : (V → X) → (V → X) → R)
    (gram : ∀ s, pair s (lap s) = (es.map (res s)).sum)
    (pz : ∀ s, pair s (fun _ => 0) = 0)
    (factor : ∀ s, parallel U s → lap s = fun _ => 0) (s : V → X) :
    lap s = (fun _ => 0) ↔ parallel U s := by
  refine ⟨?_,factor s⟩
  intro h e
  apply (zero s e).mp
  apply (energyZero es _ (pos s)).mp _ e (covers e)
  rw [← gram,h,pz]

theorem signedFlat {E : Type} (sign : E → R) :
    (∃ x : R, x ≠ 0 ∧ ∀ e, sign e*x = x) ↔ ∀ e, sign e = 1 := by
  constructor
  · rintro ⟨x,h,f⟩ e
    have := f e
    grind
  · intro h
    exact ⟨1,by grind,by intro e; rw [h]; grind⟩

-- Squared distance satisfies the relaxed triangle inequality with factor 2.
theorem loopDisplacement {X : Type} (d : X → X → R)
    (tri : ∀ a b c, d a c ≤ 2*(d a b+d b c))
    (pos : ∀ a b, 0 ≤ d a b) (A B C : X → X)
    (bIso : ∀ x y, d (B x) (B y) = d x y)
    (cIso : ∀ x y, d (C x) (C y) = d x y) (x y z : X) :
    d x (C (B (A x))) ≤ 4*(d y (A x)+d z (B y)+d x (C z)) := by
  have h := tri x (C z) (C (B (A x)))
  have h' := tri z (B y) (B (A x))
  rw [cIso] at h
  rw [bIso] at h'
  have := pos x (C z)
  grind

theorem triangleGap {X : Type} (d : X → X → R) (norm : X → R)
    (tri : ∀ a b c, d a c ≤ 2*(d a b+d b c)) (pos : ∀ a b, 0 ≤ d a b)
    (A B C : X → X) (ai : ∀ x y, d (A x) (A y) = d x y)
    (bi : ∀ x y, d (B x) (B y) = d x y) (ci : ∀ x y, d (C x) (C y) = d x y)
    (g : R) (hg : 0 < g)
    (ga : ∀ v, g*norm v ≤ d v (C (B (A v))))
    (gb : ∀ v, g*norm v ≤ d v (A (C (B v))))
    (gc : ∀ v, g*norm v ≤ d v (B (A (C v)))) (x y z : X) :
    0 < g ∧ g*(norm x+norm y+norm z) ≤ 12*(d y (A x)+d z (B y)+d x (C z)) := by
  have := loopDisplacement d tri pos A B C bi ci x y z
  have := loopDisplacement d tri pos B C A ci ai y z x
  have := loopDisplacement d tri pos C A B ai bi z x y
  have := ga x
  have := gb y
  have := gc z
  grind

theorem sharpFrustration (x y z : R) :
    x^2+y^2+z^2 ≤ (x-y)^2+(y-z)^2+(z+x)^2 ∧
    ((x-y)^2+(y-z)^2+(z+x)^2 = x^2+y^2+z^2 ↔ x-y+z=0) := by
  have e : (x-y)^2+(y-z)^2+(z+x)^2 = x^2+y^2+z^2+(x-y+z)^2 := by grind
  have := OrderedRing.sq_nonneg (a:=x-y+z)
  grind

theorem frustratedCycle (x y z : R) (ne : x ≠ 0 ∨ y ≠ 0 ∨ z ≠ 0) :
    0 < (x-y)^2+(y-z)^2+(z+x)^2 := by
  have := (sharpFrustration x y z).1
  have := OrderedRing.sq_nonneg (a:=x)
  have := OrderedRing.sq_nonneg (a:=y)
  have := OrderedRing.sq_nonneg (a:=z)
  rcases ne with e|e|e <;> have := OrderedRing.sq_pos e <;> grind
-- A walk in a metric fibre. The successor carries a transported section value.
inductive Walk {X : Type} (d : X → X → R) : X → X → (X → X) → Nat → R → Prop where
  | nil (x : X) : Walk d x x id 0 0
  | snoc {x y z : X} {F : X → X} {m : Nat} {e : R} (A : X → X)
      (iso : ∀ u v, d (A u) (A v) = d u v)
      (tail : Walk d x y F m e) :
      Walk d x z (A ∘ F) (m+1) (e+d z (A y))

theorem walkBound {X : Type} (d : X → X → R) (zero : ∀ x, d x x = 0)
    (pos : ∀ x y, 0 ≤ d x y) (tri : ∀ a b c, d a c ≤ 2*(d a b+d b c))
    {x y : X} {F : X → X} {n : Nat} {e : R} (w : Walk d x y F n e) :
    d y (F x) ≤ 2^n*e := by
  induction w with
  | nil => simp [zero]; grind
  | @snoc y z F n e A iso _ ih =>
    have step := tri z (A y) (A (F x))
    rw [iso] at step
    have big : (1:R) ≤ 2^n := by
      have pow : ∀ k : Nat, (1:R) ≤ 2^k := by
        intro k
        induction k with
        | zero => grind
        | succ k i => rw [Semiring.pow_succ]; grind
      exact pow n
    have := OrderedRing.mul_le_mul_of_nonneg_right big (pos z (A y))
    simp only [Function.comp_apply,Semiring.pow_succ]
    grind

theorem cycleCoercive {X : Type} (d : X → X → R) (zero : ∀ x, d x x = 0)
    (pos : ∀ x y, 0 ≤ d x y) (tri : ∀ a b c, d a c ≤ 2*(d a b+d b c))
    (norm : X → R) (g : R) (hg : 0 < g) (n : Nat) (e : R) (xs : List X)
    (loops : ∀ x ∈ xs, ∃ F, Walk d x x F n e ∧ g*norm x ≤ d x (F x)) :
    0 < g ∧ g*(xs.map norm).sum ≤ (xs.map (fun _ => 2^n*e)).sum := by
  refine ⟨hg,?_⟩
  induction xs with
  | nil => simp; grind
  | cons x xs ih =>
    obtain ⟨F,w,h⟩ := loops x (by simp)
    have := walkBound d zero pos tri w
    have := ih (by grind)
    simp only [List.map_cons,List.sum_cons]
    grind

end Gap

/- Noncommutative composition. D is the transport back from w to u.
For orthogonal frames the inverse is the adjoint. -/
section Gauge
variable {M R : Type} [Mul M] [One M] [Add R] [Zero R]
structure TraceLaw (M R : Type) [Mul M] [One M] where
  tr : M → R
  cyc : ∀ x y, tr (x*y) = tr (y*x)
  assoc : ∀ x y z : M, x*y*z = x*(y*z)
  unit : ∀ x : M, 1*x = x
  runit : ∀ x : M, x*1 = x

structure Gauge (M : Type) [Mul M] [One M] where
  a : M
  b : M
  inv : b*a = 1

variable (T : TraceLaw M R)
def change (g h : Gauge M) (x : M) := h.a*x*g.b

omit [Add R] [Zero R] in
include T in
theorem cancelGauge (a b : M) (g : Gauge M) : a*(g.b*(g.a*b)) = a*b := by
  rw [← T.assoc g.b,g.inv,T.unit]

omit [Add R] [Zero R] in
theorem triangleGauge (u v w : Gauge M) (A B D : M) :
    T.tr (change w u D * change v w B * change u v A) = T.tr (D*B*A) := by
  unfold change
  simp only [T.assoc]
  rw [cancelGauge T B (A*u.b) v,cancelGauge T D (B*(A*u.b)) w]
  rw [T.cyc]
  simp only [T.assoc,u.inv,T.runit]


structure Face (M V : Type) where
  u : V
  v : V
  w : V
  A : M
  B : M
  D : M

theorem surfaceGauge {V : Type} (g : V → Gauge M) (fs : List (Face M V)) :
    (fs.map (fun t => T.tr (change (g t.w) (g t.u) t.D *
      change (g t.v) (g t.w) t.B * change (g t.u) (g t.v) t.A))).sum =
    (fs.map (fun t => T.tr (t.D*t.B*t.A))).sum := by
  induction fs with
  | nil => rfl
  | cons t fs _ => simp only [List.map_cons,List.sum_cons,triangleGauge]
end Gauge

section Separation
def norms (a b c : Int) := (a*a,b*b,c*c)
def faceScore (a b c : Int) := c*b*a

theorem faceWitness :
    norms 1 1 1 = norms 1 1 (-1) ∧ faceScore 1 1 1 ≠ faceScore 1 1 (-1) := by decide

theorem pairOnlyFails (predict : Int × Int × Int → Int) :
    ¬ ∀ a b c, predict (norms a b c) = faceScore a b c := by
  intro h
  exact faceWitness.2 ((h 1 1 1).symm.trans
    ((congrArg predict faceWitness.1).trans (h 1 1 (-1))))

theorem cycleBridge (base : Int × Int × Int → Int) (a b c : Int) :
    base (norms a b c) + (faceScore a b c - base (norms a b c)) = c*b*a := by
  unfold faceScore; omega

def outer (a b c d : Int) := (a*c,a*d,b*c,b*d)

theorem rankOneMinor (a b c d : Int) :
    (a*c)*(b*d) = (a*d)*(b*c) := by grind

theorem twoBindings (a b c d : Int) : outer a b c d ≠ (1,0,0,1) := by
  have := rankOneMinor a b c d
  simp [outer]; grind

def act (m : Int × Int × Int × Int) (x y : Int) :=
  (m.1*x+m.2.1*y,m.2.2.1*x+m.2.2.2*y)

theorem mutableSlot (x y : Int) (write : Bool) :
    let v := act (outer 1 0 1 0) x y
    let w := act (outer 0 1 0 (if write then 1 else 0)) x y
    (v.1+w.1,v.2+w.2) = (if write then (x,y) else (x,0)) := by
  cases write <;> simp [act,outer]

-- Arbitrary factorisations with a non-injective intermediate representation.
theorem cutObstruction {X Y Z : Type} (compress : X → Y) (readout : Y → Z)
    (target : X → Z) (x y : X) (same : compress x = compress y) (diff : target x ≠ target y) :
    ¬ ∀ z, readout (compress z) = target z := by
  intro h
  exact diff ((h x).symm.trans ((congrArg readout same).trans (h y)))

theorem keyedUpdate {K W : Type} [DecidableEq K] (store : K → W) (a b : K)
    (value : W) (h : b ≠ a) :
    let updated := fun k => if k = a then value else store k
    updated a = value ∧ updated b = store b := by simp [h]

theorem frozenExtension (base : Int → Int) (x y : Int) :
    (base x + (x - base x),0+y) = (x,y) := by simp; omega

-- On duplicated inputs carrying both possible independent labels, every
-- deterministic rule, with any workspace, has the same number of hits.
def hits {X : Type} (f : X → Bool) (xs : List X) :=
  (xs.map (fun x => (if f x then 1 else 0)+(if f x then 0 else 1) : X → Nat)).sum

theorem noAdvantage {X : Type} (f g : X → Bool) (xs : List X) :
    hits f xs = xs.length ∧ hits g xs = xs.length := by
  induction xs with
  | nil => simp [hits]
  | cons x xs ih =>
    unfold hits at *
    cases h : f x <;> cases j : g x <;> simp only [List.map_cons,List.sum_cons,List.length_cons,h,j,ih.1,ih.2] <;> simp <;> omega
end Separation
end GraphInference
