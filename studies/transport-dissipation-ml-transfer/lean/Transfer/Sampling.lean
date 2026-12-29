import Transfer.Source.Examples

namespace Transfer
open EqTransport

/-- At a common target, fixed off-diagonal traffic on a tree fixes all transition probabilities.
    The support condition is on off-diagonal jumps, holding is completed separately. -/
theorem tree_kernel_unique {n : Nat} {p : Vec n} (hp : ∀ i, 0 < p i)
    {w v : Grid n n} (hw : IsRates w) (hf : Acyclic (Link w)) (hs : Stationary w p)
    (hb : Balanced v p) (ht : ∀ i j, i ≠ j → traffic w p i j = traffic v p i j)
    (hr : ∀ i, sum (w i) = 1) (hr' : ∀ i, sum (v i) = 1) :
    w = v ∧ dissipation w p = 0 := by
  have bal := forest_steady_balanced hw hf hp hs
  have off : ∀ i j, i ≠ j → w i j = v i j := by
    intro i j hij
    have h := ht i j hij
    unfold traffic at h
    have h1 := bal i j
    have h2 := hb i j
    have e : p i * (w i j - v i j) = 0 := by grind
    have := hp i
    rcases Rat.mul_eq_zero.1 e with h3 | h3 <;> grind
  refine ⟨?_, (dissipation_zero_iff hw hp).2 bal⟩
  funext i j
  by_cases h : i = j
  · subst j
    have e : sum (fun k => w i k - v i k) = w i i - v i i := by
      rw [← sum_ite_eq i (fun k => w i k - v i k)]
      refine sum_congr fun k => ?_
      by_cases hk : k = i
      · subst k; simp
      · have := off i k (Ne.symm hk)
        split <;> grind
    rw [sum_sub, hr, hr'] at e
    grind
  · exact off i j h

/-- Lag-one covariance at a centred feature. -/
def lag {n : Nat} (p f : Vec n) (w : Grid n n) :=
  sum fun i => sum fun j => flux w p i j * (f i * f j)

/-- Antisymmetric flux cannot change a scalar lag-one statistic. -/
theorem same_lag {n : Nat} (p f : Vec n) {w v : Grid n n}
    (h : ∀ i j, traffic w p i j = traffic v p i j) : lag p f w = lag p f v := by
  have twice (q : Grid n n) : lag p f q + lag p f q =
      sum fun i => sum fun j => traffic q p i j * (f i * f j) := by
    unfold lag
    conv => lhs; rhs; rw [sum_comm]
    rw [← sum_add]
    refine sum_congr fun i => ?_
    rw [← sum_add]
    exact sum_congr fun j => by unfold flux traffic; grind
  have e := twice w
  rw [show traffic w p = traffic v p from funext fun i => funext (h i), ← twice v] at e
  grind

def lazySquare : Table 4 4 :=
  #v[#v[1/2,1/4,0,1/4], #v[1/4,1/2,1/4,0], #v[0,1/4,1/2,1/4], #v[1/4,0,1/4,1/2]]
def biasedSquare : Table 4 4 :=
  #v[#v[1/2,3/8,0,1/8], #v[1/8,1/2,3/8,0], #v[0,1/8,1/2,3/8], #v[3/8,0,1/8,1/2]]
def uniform4 : Vec 4 := fun _ => 1/4
def feature : Vec 4 := (#v[1,0,-1,0] : Row 4).get
def poisson (w : Grid 4 4) (g : Vec 4) : Prop :=
  sum g = 0 ∧ ∀ i, g i - act w g i = feature i
def factor (g : Vec 4) := 2 * dot feature g / sq feature - 1

/-- A chordless square with common target and traffic. These centred solutions give
    different integrated correlations despite identical first lags. -/
theorem square_poisson :
    let w := lazySquare.fn
    let v := biasedSquare.fn
    let g := (#v[2,0,-2,0] : Row 4).get
    let k := (#v[8/5,-4/5,-8/5,4/5] : Row 4).get
    Stationary w uniform4 ∧ Stationary v uniform4 ∧ Balanced w uniform4 ∧
    (∀ i j, traffic w uniform4 i j = traffic v uniform4 i j) ∧
    dissipation v uniform4 = 1/4 ∧
    forward v 0 [1,2,3] = 81 * backward v 0 [1,2,3] ∧
    (∀ a b c : Fin 4, ¬ IsCycle (Link v) a [b,c]) ∧
    poisson w g ∧ poisson v k ∧ factor g = 3 ∧ factor k = 11/5 ∧ factor k < factor g := by
  unfold poisson
  decide +kernel

end Transfer
