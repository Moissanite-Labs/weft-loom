import Init

/- Algebra over arbitrary ordered fields. A velocity is a first-order jet.
The two components of a complex number are independent field coordinates. -/
namespace AvianContinuumLatency
open Std Lean.Grind

set_option maxHeartbeats 1200000
variable {R : Type} [Field R]

structure Vec (R : Type) where
  x : R
  y : R
  z : R

def dot (v w : Vec R) : R := v.x*w.x + v.y*w.y + v.z*w.z
def scale (a : R) (v : Vec R) : Vec R := ⟨a*v.x, a*v.y, a*v.z⟩
def plus (v w : Vec R) : Vec R := ⟨v.x+w.x,v.y+w.y,v.z+w.z⟩
def cross (v w : Vec R) : Vec R :=
  ⟨v.y*w.z-v.z*w.y, v.z*w.x-v.x*w.z, v.x*w.y-v.y*w.x⟩

def dDot (v dv w dw : Vec R) : R := dot dv w + dot v dw

theorem jetProduct (v dv w dw : Vec R) (t : R) :
    dot (plus v (scale t dv)) (plus w (scale t dw)) =
    dot v w + t * dDot v dv w dw + t^2 * dot dv dw := by
  simp only [dDot, dot, plus, scale]
  grind

theorem spinTangency (v s f : Vec R) (b g : R) :
    let dv := scale b (cross s v)
    let ds := plus (cross v f) (scale (-g) s)
    dDot v dv v dv = 0 ∧ dDot s ds v dv = -g * dot s v ∧
      b * dot s ds - dot f dv = -(g*b) * dot s s := by
  simp only [dDot, dot, plus, scale, cross]
  exact ⟨by grind, by grind, by grind⟩

theorem preservesConstraint (v s f : Vec R) (b g : R) (h : dot s v = 0) :
    dDot s (plus (cross v f) (scale (-g) s)) v (scale b (cross s v)) = 0 := by
  rw [(spinTangency v s f b g).2.1,h]
  grind

theorem llgTangency (v f : Vec R) (a b : R) :
    let dv := plus (scale a (cross v f)) (scale b (cross v (cross v f)))
    dDot v dv v dv = 0 := by
  simp only [dDot, dot, plus, scale, cross]
  grind

def step (z x prev : R) := (2-z)*x - prev
def energy (z x prev : R) := (x-prev)^2 + z*x*prev

theorem verlet (z x y u v : R) :
    energy z (step z x y) x = energy z x y ∧
    step z x y * u - x * step z u v = x*v-y*u := by
  simp only [energy, step]
  exact ⟨by grind, by grind⟩

theorem energySplit (z x y : R) :
    4 * energy z x y = (4-z)*(x-y)^2 + z*(x+y)^2 := by
  unfold energy
  grind

theorem centeredLoss (z d next x prev : R)
    (h : (1+d)*next = (2-z)*x - (1-d)*prev) :
    energy z next x - energy z x prev = -d * (next-prev)^2 := by
  have eq := congrArg (fun r => r*(next-prev)) h
  unfold energy
  grind

-- At Courant number one on the infinite chain, a translated profile
-- solves u(i,n+1) = u(i-1,n)+u(i+1,n)-u(i,n-1).
def travel (f : Int → R) (i n : Int) := f (i-n)

theorem exactTravel (f : Int → R) (i n : Int) :
    travel f i (n+1) = travel f (i-1) n + travel f (i+1) n - travel f i (n-1) := by
  unfold travel
  rw [show i-(n+1) = i-1-n by omega, show i-(n-1) = i+1-n by omega]
  grind

theorem arrival (f : Int → R) (L t : Int) (h : ∀ i, 0 < i → f i = 0)
    (ht : t < L) : travel f L t = 0 ∧ travel f L L = f 0 := by
  unfold travel
  exact ⟨h _ (by omega), by rw [show L-L = 0 by omega]⟩

-- Fourier sign exp(i(kx - wt)), multiplied by chi.
theorem dispersion (x y J chi eta k : R) :
    (chi*(x^2-y^2)-eta*y-J*k^2 = 0 ∧ 2*chi*x*y+eta*x = 0) →
    ((2*chi*x)^2-(2*chi*y+eta)^2 = 4*J*chi*k^2-eta^2 ∧
      2*(2*chi*x)*(2*chi*y+eta) = 0) := by
  rintro ⟨a,b⟩
  have := congrArg (fun r => 4*chi*r) a
  have := congrArg (fun r => 4*chi*r) b
  grind

theorem dispersionRoots (x y J chi eta k : R) (hc : chi ≠ 0)
    (h4 : (4:R) ≠ 0) (hr : (2*chi*x)^2-(2*chi*y+eta)^2 = 4*J*chi*k^2-eta^2)
    (hi : 2*(2*chi*x)*(2*chi*y+eta) = 0) :
    chi*(x^2-y^2)-eta*y-J*k^2 = 0 ∧ 2*chi*x*y+eta*x = 0 := by
  grind

variable [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R]

theorem posScale {a b c : R} (h : 0 < c) : c*a < c*b ↔ a < b := by
  constructor
  · intro x
    by_cases e : a < b
    · exact e
    · have h' : b ≤ a := by grind
      have := OrderedRing.mul_le_mul_of_nonneg_left h' (Std.le_of_lt h)
      grind
  · intro x
    exact OrderedRing.mul_lt_mul_of_pos_left x h

theorem sqCmp {a b : R} (h : 0 < a+b) : a^2 < b^2 ↔ a < b := by
  rw [← posScale (a:=a) (b:=b) h]
  grind

-- k L = 1 and (eta Lc)^2 = 4 J chi fix the length convention.
theorem crossover (J chi eta k L Lc : R) (he : 0 < eta)
    (hl : 0 < L) (hc : 0 < Lc) (hk : k*L = 1) (hs : (eta*Lc)^2 = 4*J*chi) :
    eta^2 < 4*J*chi*k^2 ↔ L < Lc := by
  have h := OrderedRing.sq_pos (a:=L) (by grind)
  have h1 := OrderedRing.mul_pos he hl
  have h2 := OrderedRing.mul_pos he hc
  have heq : L^2*(4*J*chi*k^2) = (eta*Lc)^2 := by
    rw [← hs]
    have eq : (k*L)^2 = 1 := by rw [hk]; grind
    have := congrArg (fun r => r*(eta*Lc)^2) eq
    grind
  rw [← posScale (a:=eta^2) (b:=4*J*chi*k^2) h, heq,
      show L^2*eta^2 = (eta*L)^2 by grind, sqCmp (by grind), posScale he]

-- A = sqrt(chi/J), B = eta/J. Equality of reference times is at A/B.
theorem latency (L A B : R) (h : 0 < L) :
    A*L < B*L^2 ↔ A < B*L := by
  rw [← posScale (a:=A) (b:=B*L) h]
  grind

theorem timeVsLength (L A B Lc : R) (hl : 0 < L) (hb : 0 < B)
    (h : B*Lc = 2*A) : A*L < B*L^2 ↔ Lc < 2*L := by
  rw [latency L A B hl, ← posScale (a:=Lc) (b:=2*L) hb, h]
  grind

def Root (z a b : R) : Prop :=
  a^2-b^2-(2-z)*a+1 = 0 ∧ 2*a*b-(2-z)*b = 0

theorem cfl (z a b : R) (h : Root z a b) :
    a^2+b^2 = 1 ↔ 0 ≤ z ∧ z ≤ 4 := by
  obtain ⟨u,v⟩ := h
  have ru := congrArg (fun r => r*a) u
  have iv := congrArg (fun r => r*b) v
  have iu := congrArg (fun r => r*a) v
  have rv := congrArg (fun r => r*b) u
  have s1 : (2-z)*(a^2+b^2) = a*(a^2+b^2+1) := by grind
  have s2 : b*(a^2+b^2-1) = 0 := by grind
  constructor
  · intro h1
    rw [h1] at s1
    have := OrderedRing.sq_nonneg (a:=a-1)
    have := OrderedRing.sq_nonneg (a:=a+1)
    have := OrderedRing.sq_nonneg (a:=b)
    grind
  · rintro ⟨lo,hi⟩
    by_cases hb : b = 0
    · subst b
      have hn := OrderedRing.mul_nonneg lo (show 0 ≤ 4-z by grind)
      have hn' := OrderedRing.sq_nonneg (a:=2*a-(2-z))
      have eq : (2*a-(2-z))^2 = -(z*(4-z)) := by grind
      have hz : 2*a-(2-z) = 0 := by
        by_cases he : 2*a-(2-z) = 0
        · exact he
        · have := OrderedRing.sq_pos he
          grind
      have := congrArg (fun r => r*a) hz
      grind
    · grind

theorem rootExists (sqrt : R → R) (hs : ∀ x, 0 ≤ x → sqrt x ^ 2 = x)
    (z : R) : ∃ a b, Root z a b := by
  have h : (2:R) ≠ 0 := by grind
  have a : 2*((2-z)/2) = 2-z := by grind
  generalize (2-z)/2 = x at a
  by_cases p : 0 ≤ 1-x^2
  · refine ⟨x, sqrt (1-x^2), ?_⟩
    unfold Root
    rw [← a, hs _ p]
    grind
  · refine ⟨x + sqrt (x^2-1),0,?_⟩
    unfold Root
    rw [← a]
    have := hs (x^2-1) (by grind)
    grind

theorem bandIff (sqrt : R → R) (hs : ∀ x, 0 ≤ x → sqrt x ^ 2 = x) (z : R) :
    (∀ a b, Root z a b → a^2+b^2 = 1) ↔ 0 ≤ z ∧ z ≤ 4 := by
  obtain ⟨a,b,h⟩ := rootExists sqrt hs z
  exact ⟨fun f => (cfl z a b h).mp (f a b h), fun p x y q => (cfl z x y q).mpr p⟩

-- A sample of the outgoing ray is the Green jet (G,G',G'').
-- C can be the complex numbers. q = -kappa + i k, w = chi W² + i eta W.
section Kernel
variable {C : Type} [CommRing C]

def ray (q : C) : Nat → C
  | 0 => 0
  | n+1 => ray q n + q

def loxo (u : C) : Nat → C
  | 0 => 1
  | n+1 => loxo u n * u

theorem rayExp (exp : C → C) (e0 : exp 0 = 1)
    (ea : ∀ a b, exp (a+b) = exp a * exp b) (q : C) (m : Nat) :
    exp (ray q m) = loxo (exp q) m := by
  induction m with
  | zero => exact e0
  | succ m ih => rw [ray, ea, ih, loxo]

theorem compose (u : C) (m n : Nat) :
    loxo u (m+n) = loxo u m * loxo u n := by
  induction n with
  | zero => rw [loxo]; grind
  | succ n ih => rw [Nat.add_succ, loxo, ih, loxo]; grind

theorem green (exp : C → C) (e0 : exp 0 = 1)
    (ea : ∀ a b, exp (a+b) = exp a * exp b)
    (J q w A : C) (h : J*q^2+w = 0) (ha : -(2*J*q)*A = 1) (m n : Nat) :
    let d := m - n + (n - m)
    let g := A*exp (ray q d);
    -(J*(q^2*g)) - w*g = 0 ∧
    -J*(q*A-(-q)*A) = 1 ∧ -(2*J*q)*g = loxo (exp q) d := by
  dsimp only
  rw [rayExp exp e0 ea]
  have := congrArg (fun r => r*(A*loxo (exp q) (m-n+(n-m)))) h
  have := congrArg (fun r => r*loxo (exp q) (m-n+(n-m))) ha
  grind

-- A fractional diagonal lift acts by the ratio of its diagonal entries.
theorem projectiveRatio (a b u x y : C) (h : a = u*b) :
    (a*x)*y = u*x*(b*y) := by
  rw [h]
  grind

end Kernel

-- A rank counts the candidates ahead of j, breaking ties by identifier.
noncomputable def rank (d : Nat → Nat → R) (xs : List Nat) (i j : Nat) : Nat := by
  classical
  exact (xs.filter (fun u => decide (u ≠ i ∧
    (d i u < d i j ∨ (d i u = d i j ∧ u < j))))).length

def edge (d : Nat → Nat → R) (xs : List Nat) (k i j : Nat) :=
  i ≠ j ∧ j ∈ xs ∧ rank d xs i j < k

theorem knn (d d' : Nat → Nat → R) (c : R) (hc : 0 < c)
    (hd : ∀ i j, d' i j = c * d i j) (xs : List Nat) (k i j : Nat) :
    edge d' xs k i j ↔ edge d xs k i j := by
  have eq (x y : R) : c*x = c*y ↔ x = y := by grind
  unfold edge
  suffices he : rank d' xs i j = rank d xs i j by rw [he]
  unfold rank
  apply congrArg List.length
  apply List.filter_congr
  intro u _
  rw [decide_eq_decide]
  simp only [hd, posScale hc, eq]

def dist2 (v w : Vec R) := (v.x-w.x)^2 + (v.y-w.y)^2 + (v.z-w.z)^2

theorem homothety (x : Nat → Vec R) (c : R) (hc : 0 < c)
    (xs : List Nat) (k i j : Nat) :
    edge (fun u v => dist2 (scale c (x u)) (scale c (x v))) xs k i j ↔
    edge (fun u v => dist2 (x u) (x v)) xs k i j := by
  apply knn _ _ (c^2) (OrderedRing.sq_pos (by grind))
  intro u v
  simp only [dist2, scale]
  grind

-- Two points 0,1 and radius 2. Dilation by 3 leaves only the diagonal.
def ball (c : Nat) (i j : Bool) := (if i = j then 0 else c) ≤ 2
theorem metricBreak : (∀ i j, ball 1 i j) ∧ (∀ i j, ball 3 i j → i = j) := by
  constructor <;> intro i j <;> cases i <;> cases j <;> unfold ball <;> decide

section Schedule

-- finish times include zero-cost sentinels on both axes.
def finish (t : Nat → Nat → Nat) : Nat → Nat → Nat
  | 0, _ => 0
  | _, 0 => 0
  | i+1, j+1 => max (finish t i (j+1)) (finish t (i+1) j) + t i j
termination_by i j => i+j

def barrier (d : Nat → Nat) : Nat → Nat
  | 0 => 0
  | n+1 => barrier d n + d n

theorem waveBound (t : Nat → Nat → Nat) (d : Nat → Nat)
    (h : ∀ i j, t i j ≤ d (i+j)) (i j : Nat) :
    finish t (i+1) (j+1) ≤ barrier d (i+j+1) := by
  rw [finish, barrier]
  apply Nat.add_le_add _ (h i j)
  apply Nat.max_le_of_le_of_le
  · cases i with
    | zero => rw [finish] <;> omega
    | succ i =>
      rw [Nat.succ_add]
      exact waveBound t d h i j
  · cases j with
    | zero => rw [finish] <;> omega
    | succ j => exact waveBound t d h i j
termination_by i+j

-- Each extra job costs only the bottleneck duration in a fixed pipeline.
theorem phaseBound (work bottleneck jobs : Nat) (h : bottleneck ≤ work) :
    work + jobs*bottleneck ≤ (jobs+1)*work := by
  rw [Nat.succ_mul, Nat.add_comm work]
  exact Nat.add_le_add_right (Nat.mul_le_mul_left jobs h) work

-- A fixed stage prefix has work s and bottleneck p. Adding a stage of
-- duration w yields this exact solution of the interior max recurrence.
theorem fixedStep (s p w j : Nat) :
    max (s+(j+1)*p) (s+w+j*max p w) + w = s+w+(j+1)*max p w := by
  by_cases h : p ≤ w
  · rw [Nat.max_eq_right h, Nat.succ_mul, Nat.succ_mul]
    have := Nat.mul_le_mul_left j h
    omega
  · rw [Nat.max_eq_left (by omega : w ≤ p), Nat.succ_mul]
    omega

end Schedule
end AvianContinuumLatency
