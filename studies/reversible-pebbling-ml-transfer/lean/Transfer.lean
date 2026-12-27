import PathCore

open Lean.Grind Std ReversiblePebblingThermo
set_option autoImplicit false

namespace Transfer

/- One-way schedules. The initial state is available and the working register
   may be overwritten. A zero-slot subproblem may only turn one final step
   in place. This base case also represents a serial replay of the prefix. -/
inductive Plan : Nat → Nat → Nat → Prop where
  | one (s : Nat) : Plan 1 s 0
  | pin {a b s x y : Nat} : Plan a (s+1) x → Plan b s y →
      Plan (a+b) (s+1) (a+x+y)

/-- Pascal's triangle in coordinates (s,t), entry C(s+t,s). -/
def capacity : Nat → Nat → Nat
  | 0 => fun _ => 1
  | s+1 => fun t => Nat.rec 1 (fun j v => v + capacity s (j+1)) t

theorem pascal (s t : Nat) :
    capacity (s+1) (t+1) = capacity (s+1) t + capacity s (t+1) := rfl

def rebate (s : Nat) : Nat → Nat
  | 0 => 0
  | t+1 => capacity (s+1) t

theorem cap_zero (s : Nat) : capacity s 0 = 1 := by cases s <;> rfl

theorem cap_pos (s t : Nat) : 1 ≤ capacity s t := by
  induction t with
  | zero => rw [cap_zero]; exact Nat.le_refl _
  | succ t ih =>
    cases s with
    | zero => exact Nat.le_refl _
    | succ s => rw [pascal]; omega

theorem cap_mono (s t : Nat) : capacity s (t-1) ≤ capacity s t := by
  cases t with
  | zero => exact Nat.le_refl _
  | succ t =>
    cases s with
    | zero => exact Nat.le_refl _
    | succ s => rw [Nat.add_sub_cancel, pascal]; omega

theorem cap_one (t : Nat) : capacity 1 t = t+1 := by
  induction t with
  | zero => rfl
  | succ t ih => rw [pascal, ih]; rfl

theorem cap_lower (s t : Nat) : t+1 ≤ capacity (s+1) t := by
  induction t with
  | zero => exact Nat.le_refl _
  | succ t ih =>
    have := cap_pos s (t+1)
    rw [pascal]; omega

theorem rebate_split (s t : Nat) :
    rebate (s+1) (t+1) = rebate (s+1) t + rebate s (t+1) := by
  cases t with
  | zero => rfl
  | succ t => rfl

/-- Each t gives a lower supporting line, whether or not it is the least feasible t. -/
theorem plan_floor {n s p : Nat} (h : Plan n s p) (t : Nat) :
    t*n ≤ p + rebate s t := by
  induction h generalizing t with
  | one s =>
    cases t with
    | zero => simp
    | succ t => simpa only [Nat.mul_one, Nat.zero_add, rebate] using cap_lower s t
  | @pin a b s x y _ _ i j =>
    cases t with
    | zero => simp
    | succ t =>
      have := i t
      have := j (t+1)
      rw [Nat.mul_add, Nat.succ_mul t a, rebate_split]
      omega

theorem unit_band {s t : Nat} (lo : capacity s (t-1) ≤ 1) : rebate s t = t := by
  cases t with
  | zero => rfl
  | succ t =>
    cases s with
    | zero => exact cap_one t
    | succ s =>
      rw [Nat.add_sub_cancel] at lo
      have := cap_lower s t
      have : t = 0 := by omega
      subst t; rfl

/-- Every length between successive binomial capacities attains that line.
    The overlap at the lower endpoint accounts for ties between slopes. -/
theorem plan_attains (n s t : Nat) (hn : 1 ≤ n)
    (lo : capacity s (t-1) ≤ n) (hi : n ≤ capacity s t) :
    ∃ p, Plan n s p ∧ t*n = p + rebate s t := by
  induction n using Nat.strongRecOn generalizing s t with
  | ind n ih =>
    by_cases one : n = 1
    · subst n
      exact ⟨0, .one s, by rw [unit_band lo, Nat.mul_one, Nat.zero_add]⟩
    cases s with
    | zero => change n ≤ 1 at hi; omega
    | succ s =>
      cases t with
      | zero => rw [cap_zero] at hi; omega
      | succ t =>
        rw [Nat.add_sub_cancel] at lo
        rw [pascal] at hi
        have low : capacity (s+1) (t-1) + capacity s t ≤ n := by
          cases t with
          | zero => rw [cap_zero, cap_zero]; omega
          | succ t => rw [Nat.add_sub_cancel]; rw [pascal] at lo; exact lo
        let a := max (capacity (s+1) (t-1)) (n - capacity s (t+1))
        have l := cap_mono (s+1) t
        have r := cap_mono s (t+1)
        rw [Nat.add_sub_cancel] at r
        have p := cap_pos (s+1) (t-1)
        have q := cap_pos s t
        have ha : 1 ≤ a ∧ a < n := by unfold a; omega
        obtain ⟨x, hx, ex⟩ := ih a ha.2 (s+1) t ha.1 (by unfold a; omega) (by unfold a; omega)
        obtain ⟨y, hy, ey⟩ := ih (n-a) (by omega) s (t+1) (by omega)
          (by rw [Nat.add_sub_cancel]; unfold a; omega) (by unfold a; omega)
        have eq : a+(n-a) = n := by omega
        have run := Plan.pin hx hy
        rw [eq] at run
        refine ⟨_, run, ?_⟩
        have sum : (t+1)*n = t*a+a+(t+1)*(n-a) := by
          rw [← Nat.succ_mul, ← Nat.mul_add, eq]
        rw [sum, rebate_split]; omega

/-- Exact Griewank-Walther count and comparison with every admissible split schedule. -/
theorem revolve_exact (n s t : Nat) (hn : 1 ≤ n)
    (lo : capacity s (t-1) ≤ n) (hi : n ≤ capacity s t) :
    Plan n s (t*n - rebate s t) ∧ ∀ p, Plan n s p → t*n - rebate s t ≤ p := by
  obtain ⟨p, run, eq⟩ := plan_attains n s t hn lo hi
  constructor
  · rwa [eq, Nat.add_sub_cancel]
  · intro q h; have := plan_floor h t; omega

theorem serial_plan (n s : Nat) : Plan (n+1) (s+1) (n*(n+1)/2) := by
  induction n with
  | zero => exact .one _
  | succ n ih =>
    have h := Plan.pin ih (.one s)
    rw [show (n+1)*(n+1+1)/2 = n+1+n*(n+1)/2+0 by
      rw [Nat.mul_succ (n+1) (n+1), Nat.succ_mul n (n+1)]; omega]
    exact h

/-- Uniform widths produce a series of equal pins followed by a possibly
    shorter last block. Each left block may use any valid local schedule. -/
inductive Uniform (w : Nat) : Nat → Nat → Nat → Prop where
  | last {n s p : Nat} : n ≤ w → Plan n s p → Uniform w n s p
  | block {n s p q : Nat} : Plan w (s+1) p → Uniform w n s q →
      Uniform w (w+n) (s+1) (w+p+q)

theorem uniform_plan {w n s p : Nat} (h : Uniform w n s p) : Plan n s p := by
  induction h with
  | last _ h => exact h
  | block h _ ih => exact .pin h ih

theorem revolve_uniform {w n s p t : Nat} (h : Uniform w n s p) :
    t*n - rebate s t ≤ p := by
  have := plan_floor (uniform_plan h) t
  omega

theorem revolve_eight : Plan 8 4 10 ∧ (∀ p, Plan 8 4 p → 10 ≤ p) ∧
    Uniform 3 8 4 11 ∧ 8+10 < 8+11 ∧ 8+10 < 2*25 := by
  have a : Plan 3 4 2 := (revolve_exact 3 4 1 (by decide) (by decide) (by decide)).1
  have b : Plan 3 3 2 := (revolve_exact 3 3 1 (by decide) (by decide) (by decide)).1
  have c : Plan 2 2 1 := (revolve_exact 2 2 1 (by decide) (by decide) (by decide)).1
  have r := revolve_exact 8 4 2 (by decide) (by decide) (by decide)
  exact ⟨r.1, r.2, .block a (.block b (.last (by decide) c)), by decide, by decide⟩

/- Reversible paths. The return leg has the same cost and does not need
   the same strategy as the outward leg. -/
def Minimum (n s f : Nat) : Prop := Cost n s f ∧ ∀ g, Cost n s g → f ≤ g

theorem minimize {n s h : Nat} (w : Cost n s h) : ∃ f, Minimum n s f ∧ f ≤ h := by
  induction h using Nat.strongRecOn with
  | ind h ih =>
    by_cases lower : ∃ g, Cost n s g ∧ g < h
    · obtain ⟨g, c, lt⟩ := lower
      obtain ⟨f, m, bound⟩ := ih g lt c
      exact ⟨f, m, by omega⟩
    · exact ⟨h, ⟨w, fun g c => Nat.le_of_not_lt fun lt => lower ⟨g,c,lt⟩⟩, Nat.le_refl _⟩

theorem round_trip {n s f : Nat} (h : Minimum n s f) :
    (∃ a b, Run (path n) s empty a 0 (single n) ∧ Run (path n) s (single n) b 0 empty ∧
      a.length + b.length = 2*f) ∧
    ∀ a b, Run (path n) s empty a 0 (single n) → Run (path n) s (single n) b 0 empty →
      2*f ≤ a.length + b.length := by
  obtain ⟨⟨a, run, eq⟩, bound⟩ := least_moves h.1.pos.1 h.1 h.2
  have start : count (path n).size empty ≤ s := by rw [count_empty]; omega
  constructor
  · exact ⟨a, a.reverse, run, run.reverse (path_acyclic n) rfl start, by rw [List.length_reverse]; omega⟩
  · intro x y u v
    have := bound _ u
    have b := bound _ (v.reverse (path_acyclic n) rfl (u.capacity start))
    rw [List.length_reverse] at b
    omega

/-- Reuse the eight-node saving in all three children of each larger problem. -/
theorem improved_halves (i : Nat) :
    Cost (2^(3+i)) (3+i+1) (25*3^i) := by
  induction i with
  | zero => exact bennett_not_optimal
  | succ i ih =>
    have c := Cost.split (ih.mono (Nat.le_succ _)) ih ih
    rw [Nat.pow_succ 3, ← Nat.mul_assoc, Nat.add_succ 3 i, Nat.pow_succ 2]
    rw [Nat.mul_two, show 25*3^i*3 = 25*3^i+25*3^i+25*3^i by omega]
    exact c

theorem divide_strict_bennett (i s : Nat) (hs : 3+i+1 ≤ s) :
    ∃ f, Minimum (2^(3+i)) s f ∧ 2*f < 2*3^(3+i) := by
  obtain ⟨f, h, bound⟩ := minimize ((improved_halves i).mono hs)
  have : 0 < 3^i := Nat.pow_pos (by decide)
  refine ⟨f, h, ?_⟩
  rw [Nat.pow_add]
  omega

/-- q+1 uniform chunks, each of width 2^j. Retain q boundaries and undo
    their construction after producing the last chunk. -/
theorem chunk_cost (q j : Nat) :
    Cost ((q+1)*2^j) (q+(j+1)) ((2*q+1)*3^j) := by
  induction q with
  | zero => simpa using Cost.bennett j
  | succ q ih =>
    have a := (Cost.bennett j).mono (t := q+(j+1)) (by omega)
    have c := Cost.split (a.mono (Nat.le_succ _)) a ih
    rw [Nat.succ_mul, Nat.add_comm ((q+1)*2^j), Nat.succ_add,
        show (2*(q+1)+1)*3^j = 3^j+3^j+(2*q+1)*3^j by
          rw [show 2*(q+1)+1 = 2+(2*q+1) by omega, Nat.add_mul]; omega]
    exact c

/-- Choose j = ceil(k/2), q+1 = 2^floor(k/2) for the square-root policy. -/
theorem divide_uniform (q j s : Nat) (hs : q+(j+1) ≤ s) :
    ∃ f, Minimum ((q+1)*2^j) s f ∧ f ≤ (2*q+1)*3^j :=
  minimize ((chunk_cost q j).mono hs)

theorem exact_eight :
    Minimum 8 4 25 ∧ Cost 8 4 27 ∧ 25 < (2*1+1)*3^2 ∧ 25 < 3^3 := by
  exact ⟨⟨bennett_not_optimal, fun _ c => c.at_least_space (k := 3) rfl rfl⟩,
          chunk_cost 1 2, by decide, by decide⟩

/- An interval limit is an explicit hypothesis. A path erasure permits
   one additional span beyond two initial spans. -/
theorem envelope (n d e : Nat) (hd : 0 < d) :
    (n+d-1)/d - 2 ≤ e ↔ n ≤ (e+2)*d := by
  rw [Nat.sub_le_iff_le_add, ← Nat.lt_succ_iff, Nat.div_lt_iff_lt_mul hd, Nat.succ_mul]
  omega

theorem bounded_drift (parts : List Nat) (d e : Nat) (hd : 0 < d)
    (bound : ∀ x ∈ parts, x ≤ d) (count : parts.length ≤ e+2) :
    (parts.sum+d-1)/d - 2 ≤ e := by
  have total : parts.sum ≤ parts.length*d := by
    clear count
    induction parts with
    | nil => simp
    | cons x xs ih =>
      have a := bound x (by simp)
      have b := ih (fun y hy => bound y (by simp [hy]))
      rw [List.sum_cons, List.length_cons, Nat.succ_mul]; omega
  exact (envelope _ _ _ hd).2 (Nat.le_trans total (Nat.mul_le_mul_right d count))

/-- Ordinary interior refreshes buy only one new span per reset after
    the first. This differs from the two initial spans in the path law. -/
theorem interior_envelope (n d r : Nat) (hd : 0 < d) :
    (n+d-1)/d - 1 ≤ r ↔ n ≤ (r+1)*d := by
  rw [Nat.sub_le_iff_le_add, ← Nat.lt_succ_iff, Nat.div_lt_iff_lt_mul hd, Nat.succ_mul]
  omega

theorem endpoint_resets {n s : Nat} (hn : 1 ≤ n) (hs : 2 ≤ s) :
    (∃ a, Run (path n) s empty a (minErasures n s) (single n)) ∧
    ∀ a e, Run (path n) s empty a e (single n) → minErasures n s ≤ e := by
  have floor : ∀ a e, Run (path n) s empty a e (single n) → minErasures n s ≤ e :=
    fun a e h => (erasures_exact hn hs).1 ⟨a,e,Nat.le_refl e,h⟩
  obtain ⟨a,e,le,h⟩ := (erasures_exact hn hs).2 (Nat.le_refl (minErasures n s))
  exact ⟨⟨a, by rwa [← Nat.le_antisymm le (floor a e h)]⟩, floor⟩

theorem dirty_limit {n s e i : Nat} {a : List Nat} {z : ReversiblePebblingThermo.Config}
    (r : Run (path n) (s+2) empty a e z) (hi : z i = true) :
    i ≤ 2^(s+2)-1 + e*2^s := by
  have x := erasure_reach r hi
  rw [show s+2-1 = s+1 by omega, Nat.pow_succ 2 s, ← Nat.mul_assoc e] at x
  omega

theorem buffer_exact (k m : Nat) (hm : 0 < m) :
    k/m*m ≤ k ∧ k < (k/m+1)*m := by
  exact ⟨Nat.div_mul_le_self k m, (Nat.div_lt_iff_lt_mul hm).1 (Nat.lt_succ_self _)⟩

/-- A path through the recursion uses a repetition whenever it descends
    left, and consumes an available checkpoint when it descends right. -/
inductive Fits : Nat → Nat → Nat → Prop where
  | leaf (s t : Nat) : Fits 1 s t
  | fork {s t m n : Nat} : Fits m (s+1) t → Fits n s (t+1) → Fits (m+n) (s+1) (t+1)

theorem binomial_bound {n s t : Nat} (h : Fits n s t) : n ≤ capacity s t := by
  induction h with
  | leaf => exact cap_pos _ _
  | fork _ _ i j => rw [pascal]; exact Nat.add_le_add i j

theorem binomial_sharp (s t : Nat) : Fits (capacity s t) s t := by
  induction s generalizing t with
  | zero => exact .leaf 0 t
  | succ s ih =>
    induction t with
    | zero => exact .leaf _ _
    | succ t jt => rw [pascal]; exact .fork jt (ih _)

section Prices
attribute [local instance] Semiring.natCast
variable {K : Type} [Field K]

/-- One real additive coupling layer can be inverted with no stored prefix.
    This equality has no rounding step. -/
theorem coupling_inverse (x y a b : K) :
    let u := x+a*y
    let v := y+b*u
    (u-a*(v-b*u), v-b*u) = (x,y) := by
  dsimp
  congr 1 <;> grind

/-- Pairing the tangent with the output cotangent gives the same scalar
    as pairing the input and parameter perturbations with the pullback.
    The saved u may be rounded under the straight-through convention. -/
theorem coupling_adjoint (y u a b dx dy da db p q : K) :
    let du := dx+a*dy+da*y
    let dv := dy+b*du+db*u
    let r := p+b*q
    p*du+q*dv = r*dx+(q+a*r)*dy+(r*y)*da+(q*u)*db := by
  dsimp
  grind

variable [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

/-- Transport is modelled as serial equal-charge transfers. -/
theorem traffic_bound {m : Nat} {r q : K} {times : Nat → K}
    (hm : 1 ≤ m) (hr : 0 < r) (ht : ∀ i, i < m → 0 < times i) :
    r*q*q*(m : K)*(m : K) ≤ gates r q times m * sum m times :=
  gates_floor hr hm ht

theorem analytic_optimum {A B t u : K} (hb : 0 < B) (ht : 0 < t) (hu : 0 < u)
    (bal : A = B*u*u) :
    4*A*B ≤ dual A B t * dual A B t ∧ dual A B u = 2*B*u ∧
    dual A B u ≤ dual A B t ∧ (dual A B u = dual A B t ↔ t = u) := by
  have eq := (dual_unique hb hu bal).2.mpr rfl
  obtain ⟨h,iff⟩ := dual_unique hb ht bal
  rw [eq]
  exact ⟨dual_floor ht, rfl, h, Eq.comm.trans iff⟩

/-- Rounding to a positive integer k within half a unit adds at most B/(4k).
    Stated with denominators cleared. -/
theorem rounding_bound {A B u : K} (k : Nat) (hk : 0 < k)
    (hb : 0 < B) (bal : A = B*u*u)
    (lo : -1 ≤ 2*((k : K)-u)) (hi : 2*((k : K)-u) ≤ 1) :
    4*(k : K)*(dual A B (k : K)-2*B*u) ≤ B := by
  have pos : 0 < (k : K) := OrderedRing.pos_natCast_of_pos k hk
  have sq := mul_nonneg (a := 1-2*((k : K)-u)) (b := 1+2*((k : K)-u)) (by grind) (by grind)
  have p := mul_nonneg (a := B) (by grind) sq
  have id : B - 4*(k : K)*(dual A B (k : K)-2*B*u) =
      B*((1-2*((k : K)-u))*(1+2*((k : K)-u))) := by
    unfold dual; subst A; grind
  rw [← id] at p
  grind

theorem compare_intervals {A B x y : K} (hx : 0 < x) (hy : 0 < y)
    (h : 0 ≤ (y-x)*(B*x*y-A)) : dual A B x ≤ dual A B y := by
  refine le_of_mul_le (mul_pos hx hy) ?_
  have id : x*y*dual A B y - x*y*dual A B x = (y-x)*(B*x*y-A) := by
    unfold dual; grind
  rw [← id] at h
  grind

/-- Adjacent cross-products give the exact discrete minimizer, including ties. -/
theorem discrete_optimum {A B : K} (k j : Nat) (hk : 0 < k) (hj : 0 < j)
    (hb : 0 < B) (low : B*(k : K)*((k : K)-1) ≤ A)
    (high : A ≤ B*(k : K)*((k : K)+1)) :
    dual A B (k : K) ≤ dual A B (j : K) := by
  have x : 0 < (k : K) := OrderedRing.pos_natCast_of_pos k hk
  have y : 0 < (j : K) := OrderedRing.pos_natCast_of_pos j hj
  have w := mul_pos hb x
  refine compare_intervals x y ?_
  by_cases eq : k = j
  · subst j; grind
  by_cases lt : k < j
  · have b := OrderedRing.natCast_le_natCast_of_le (R := K) (k+1) j lt
    rw [Semiring.natCast_succ] at b
    have := mul_le_mul_left (c := B*(k : K)) (by grind) b
    exact mul_nonneg (by grind) (by grind)
  · have b := OrderedRing.natCast_le_natCast_of_le (R := K) (j+1) k (by omega)
    rw [Semiring.natCast_succ] at b
    have := mul_le_mul_left (c := B*(k : K)) (by grind) b
    have p := mul_nonneg (a := (k : K)-(j : K)) (b := A-B*(k : K)*(j : K)) (by grind) (by grind)
    grind

theorem total_interval_floor {A B u : K} (hb : 0 < B) (bal : A = B*u*u)
    (n : Nat) (times : Nat → K) (pos : ∀ i, i < n → 0 < times i) :
    2*B*u*(n : K) ≤ sum n (fun i => dual A B (times i)) := by
  have h := sum_le (n := n) (f := fun _ => 2*B*u) (g := fun i => dual A B (times i))
    (fun i hi => (dual_unique hb (pos i hi) bal).1)
  rw [sum_const] at h
  grind
end Prices

end Transfer
