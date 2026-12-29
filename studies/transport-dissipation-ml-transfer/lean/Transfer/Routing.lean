import Transfer.Source.Examples

namespace Transfer
open EqTransport EqTransport.Examples

/-- Column charges 0, 2, 4 make the serial choices unique while cancelling from every exchange. -/
def fees : Table 3 3 := #v[#v[1,2,7], #v[3,3,4], #v[0,5,5]]
def rotated : Table 3 3 := #v[#v[0,1,0], #v[0,0,1], #v[1,0,0]]

/-- In order 0,1,2 the cheapest remaining expert is the diagonal. Every swap costs one.
    The three-cycle saves three even against this strict local optimum. -/
theorem serial_trap :
    (∀ i j : Fin 3, i < j → fees.fn i i < fees.fn i j) ∧
    IsPlan ones.get ones.get diagonal.fn ∧
    (∀ i j : Fin 3, i ≠ j → loop (reroute fees.fn) (i,i) [(j,j)] = 1) ∧
    loop (reroute fees.fn) (0,0) [(1,1),(2,2)] = -3 ∧
    cost fees.fn diagonal.fn = 9 ∧ cost fees.fn rotated.fn = 6 ∧
    Optimal fees.fn ones.get ones.get rotated.fn ∧ Monotone fees.fn rotated.fn := by
  have opt := optimal_of_tight (c := fees.fn) (u := fun _ => 0)
    (v := (#v[0,2,4] : Row 3).get)
    ((planFaults_nil (a := ones) (b := ones) (p := rotated)).1 (by decide +kernel))
    (by unfold Dual; decide +kernel) (by unfold Tight; decide +kernel)
  exact ⟨by decide +kernel, planFaults_nil.1 (by decide +kernel), by decide +kernel,
    by decide +kernel, by decide +kernel, by decide +kernel, opt, opt.monotone⟩

/-- A bound on the gap of *every* single critic on a line with two positive gaps. -/
theorem squared_deficit (a b : Rat) (ha : 0 < a) (hb : 0 < b) {c : Grid 3 3}
    (h01 : c 0 1 = a*a) (h12 : c 1 2 = b*b) (h02 : c 0 2 = (a+b)*(a+b))
    {f : Vec 3} (hf : Lipschitz c f) :
    0 < 2*a*b ∧ 2*a*b ≤ c 0 2 - (f 0 - f 2) := by
  have h := hf 0 1
  have k := hf 1 2
  have := Rat.mul_pos ha hb
  grind

def line : Table 3 3 := #v[#v[0,1,2], #v[1,0,1], #v[2,1,0]]
def critic : Vec 3 := (#v[2,1,0] : Row 3).get

/-- The same critic attains the two best single-price values, while only one matches cost. -/
theorem same_critic :
    Optimal line.fn atZero.get atTwo.get jump.fn ∧
    Lipschitz line.fn critic ∧ Lipschitz squareCost.fn critic ∧
    dot critic (fun i => atZero.get i - atTwo.get i) = cost line.fn jump.fn ∧
    cost squareCost.fn jump.fn - dot critic (fun i => atZero.get i - atTwo.get i) = 2 ∧
    (∀ f, Lipschitz squareCost.fn f →
      dot f (fun i => atZero.get i - atTwo.get i) ≤ dot critic (fun i => atZero.get i - atTwo.get i)) := by
  have h : Lipschitz line.fn critic := by unfold Lipschitz; decide +kernel
  have p : IsPlan atZero.get atTwo.get jump.fn := planFaults_nil.1 (by decide +kernel)
  refine ⟨optimal_of_tight p (lipschitz_dual.1 h) (by unfold Tight; decide +kernel),
    h, by unfold Lipschitz; decide +kernel, by decide +kernel, by decide +kernel, fun f hf => ?_⟩
  exact Rat.le_trans (one_potential_needs_triangle.2.2 f hf) (by decide +kernel)

/-- A feasible split exists for any two positive demands and no hard route can realise them. -/
theorem one_token (u v : Rat) (hu : 0 < u) (hv : 0 < v) :
    let a : Vec 1 := fun _ => u+v
    let b : Vec 2 := fun j => if j = 0 then u else v
    IsPlan a b (fun _ => b) ∧ ∀ t, ¬ Pushes a b t := by
  intro a b
  refine ⟨⟨fun _ j => ?_, fun _ => ?_, fun j => ?_⟩, split_forced hu hv⟩
  · unfold b; split <;> grind
  · change u + (v + 0) = u + v
    grind
  · change b j + 0 = b j
    grind

end Transfer
