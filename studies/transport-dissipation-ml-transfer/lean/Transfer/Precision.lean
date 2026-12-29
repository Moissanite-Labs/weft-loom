import Transfer.Source.Examples

namespace Transfer
open EqTransport EqTransport.Examples

def heterogeneous : Table 3 3 := #v[#v[0,2,3], #v[1,0,3], #v[4,2,0]]
def unitCount : Table 3 3 := #v[#v[0,1,-1], #v[-1,0,1], #v[1,-1,0]]
def edgeCount : Table 3 3 := #v[#v[0,1,0], #v[-1,0,0], #v[0,0,0]]
def blindCount : Table 3 3 := #v[#v[0,1,0], #v[-1,0,-1], #v[0,1,0]]

/-- Report a ratio only when the mean is nonzero. -/
def score (c : Grid 3 3) : Option Rat :=
  let w := heterogeneous.fn
  let p := third.get
  let m := observed w p c
  if m = 0 then none else some (variance w p c / (m*m) * dissipation w p)

/-- Traffic differs along a cycle carrying constant current. A unit count loses
    precision, and a cancelling count has a positive variance with no signal. -/
theorem estimator_separation :
    let w := heterogeneous.fn
    let p := third.get
    Stationary w p ∧ dissipation w p = 142/315 ∧
    score (fun i j => current w p i j / traffic w p i j) = some 2 ∧
    score unitCount.fn = some (142/63) ∧ score edgeCount.fn = some (142/35) ∧
    score blindCount.fn = none ∧ observed w p blindCount.fn = 0 ∧
    0 < variance w p blindCount.fn := by decide +kernel

/-- The centred discrete variance changes the product even at the same odds.
    Both the algebraic product and a certified entropy upper bound are below two. -/
theorem step_separation :
    let p : Rat := 9/10
    let q : Rat := 1/10
    let m := p-q
    let V := p*((1-m)*(1-m)) + q*((-1-m)*(-1-m))
    V / (m*m) * (2*m*m/(p+q)) = 18/25 ∧
    (∃ s, LogLe (p/q) s ∧ V / (m*m) * (m*s) = 9/5) ∧
    (18/25 : Rat) < 9/5 ∧ (9/5 : Rat) < 2 := by
  exact ⟨by decide +kernel, steps_beat_the_bound.2.2, by decide +kernel, by decide +kernel⟩

/-- The full response gap is literally the edge current. -/
theorem read_current {n : Nat} {w : Grid n n} {p : Vec n} {X : Fin n → Vec n}
    (h : IsAnswer (flux w p) (fun _ => True) X) {i j : Fin n} (hne : i ≠ j) :
    transport (flux w p) X i j - transport (flux w p) X j i = current w p i j := by
  rw [transport_all h hne, transport_all h (Ne.symm hne)]
  unfold current flux
  grind

def symmetricRates : Table 3 3 :=
  #v[#v[0,14/9,14/9], #v[14/9,0,14/9], #v[14/9,14/9,0]]
def symmetricAnswer : Table 3 3 :=
  #v[#v[1,0,1/2], #v[0,1,1/2], #v[0,0,0]]
def ports (i : Fin 3) := i = 0 ∨ i = 1

/-- The complete two-port response of the driven layer is also realised by a
    balanced layer, even though the full Jacobian of the former has gap 1/3. -/
theorem indistinguishable_layers :
    let f := flux driven.fn third.get
    let g := flux symmetricRates.fn third.get
    ¬ Balanced driven.fn third.get ∧ Balanced symmetricRates.fn third.get ∧
    IsAnswer f ports driveAnswer.fn ∧ IsAnswer g ports symmetricAnswer.fn ∧
    (∀ i j, ports i → ports j →
      transport f driveAnswer.fn i j = transport g symmetricAnswer.fn i j) ∧
    transport f driveAnswer.fn 0 1 = -(7/9) ∧ transport f driveAnswer.fn 1 0 = -(7/9) ∧
    transport f spike 0 1 - transport f spike 1 0 = 1/3 := by
  intro f g
  obtain ⟨hx,h1,h2,hn⟩ := driven_but_reciprocal
  refine ⟨hn, by decide +kernel, hx, ?_, ?_, h1, h2, by decide +kernel⟩
  · have hh : ∀ b : Fin 3, (b = 0 ∨ b = 1) →
        (∀ i : Fin 3, (i = 0 ∨ i = 1) → symmetricAnswer.fn b i = spike b i) ∧
        ∀ i : Fin 3, ¬ (i = 0 ∨ i = 1) → respond g (symmetricAnswer.fn b) i = 0 := by
      unfold g
      decide +kernel
    exact fun b hb => ⟨(hh b hb).1, (hh b hb).2⟩
  · unfold ports f g
    decide +kernel

end Transfer
