import Transfer.Source.Hypercycle
import Transfer.Source.RAF

namespace Transfer
open BioThreshold

theorem shortcut_takeover {x : Rat × Rat} (hx : 0 < x.1) (hy : 0 < x.2) :
    (∀ t : Nat, x.2 / x.1 + (t : Rat) * ((x.2 / x.1) / (2 + x.2 / x.1))
      ≤ (orbit (mix 1 2) x t).2 / (orbit (mix 1 2) x t).1) ∧
    Vanishes (fun t => (orbit (mix 1 2) x t).1 /
      ((orbit (mix 1 2) x t).1 + (orbit (mix 1 2) x t).2)) := by
  refine ⟨fun t => ?_, cooperators_vanish (by decide) (by decide) hx hy⟩
  have h := mix_ratio_linear (a := 1) (b := 2) (by decide) (by decide) hx hy t
  rw [show (2:Rat)-1 = 1 by decide +kernel, show (1:Rat)+1 = 2 by decide +kernel, Rat.one_mul] at h
  exact h

theorem rescue {l : List (Rat × Rat)} (hc : Cells l)
    (hm : fracBefore (cells 1 2 l) = 1/2) :
    1/2 < fracAfter (cells 1 2 l) ↔ 1/12 < variance (cells 1 2 l) := by
  rw [variance_threshold (by decide) (by decide) hc hm (by decide +kernel) (by decide +kernel)]
  rw [show ((2:Rat)-1)*(1/2*(1/2))*(1-1/2) / (1*(1-1/2)+2*(1/2)) = 1/12 by decide +kernel]

theorem witnesses :
    fracAfter (cells 1 2 [(1,1/10),(1,9/10)]) = 91/159 ∧
    fracAfter (cells 1 2 [(1,2/5),(1,3/5)]) = 38/87 ∧
    founder 1 2 3 (1/2) = 1/2 := by decide +kernel

/-- Masses from the first two moments for equal global shares.
    Retention r acts on contributors after allocation. -/
def retained (r v : Rat) : Rat :=
  r*(3/4 + v) / (r*(3/4 + v) + (1 - 2*v))

theorem moments {l : List (Rat × Rat)} (hc : Cells l)
    (hm : fracBefore (cells 1 2 l) = 1/2) :
    fracAfter (cells 1 2 l) = retained 1 (variance (cells 1 2 l)) := by
  rw [fracAfter_cells (by decide) (by decide) hc]
  unfold retained variance
  rw [hm]
  congr 1 <;> grind

theorem overhead_threshold {r v : Rat} (hr : 0 ≤ r) (hv : 0 ≤ v) (hu : v ≤ 1/4) :
    1/2 < retained r v ↔ 1 - 3*r/4 < (2+r)*v := by
  have hd : 0 < r*(3/4 + v) + (1 - 2*v) := by
    have := Rat.mul_nonneg hr (show 0 ≤ 3/4 + v by grind)
    grind
  unfold retained
  rw [lt_div_iff hd]
  constructor <;> intro h <;> grind

theorem costly_groups {v : Rat} (_hv : 0 ≤ v) (hu : v ≤ (9/20)^2) :
    retained (3/5) v < 1/2 := by
  rw [Rat.pow_succ, Rat.pow_one] at hu
  unfold retained
  rw [div_lt_iff (by grind)]
  grind

theorem mixing_loss {v : Rat} (_hv : 0 ≤ v) (hu : v ≤ 1/4) :
    retained 1 ((1/4)^2 * v) < 1/2 := by
  unfold retained
  rw [Rat.pow_succ, Rat.pow_one, div_lt_iff (by grind)]
  grind

/-- Adding inputs and modules preserves all members of the old core.
    The two computations may take different numbers of pruning rounds. -/
theorem core_monotone {f g : List Nat} {s t : List Reaction}
    (inputs : ∀ u ∈ f, u ∈ g) (mods : ∀ r ∈ s, r ∈ t) :
    ∀ r ∈ maxRaf f s, r ∈ maxRaf g t := by
  have lift {u : Nat} (h : Gen f (maxRaf f s) u) : Gen g (maxRaf f s) u := by
    induction h with
    | food h => exact .food (inputs _ h)
    | react hr _ hp ih => exact .react hr ih hp
  apply pruneN_contains
  · intro r hr
    rw [← maxRaf_fixed] at hr
    obtain ⟨_,hi,c,hc,hg⟩ := mem_prune.1 hr
    exact ⟨fun u hu => lift (hi u hu), c, hc, lift hg⟩
  · exact fun r hr => mods r (maxRaf_subset hr)

/-- Mixing a fraction m of each equal group with the common mean p
    scales its mean squared deviation by the square of the retained fraction. -/
theorem mixing_variance {n : Nat} (x : Vec n) (m p : Rat) :
    (sum fun i => ((1-m)*x i + m*p - p)*((1-m)*x i + m*p - p)) / n =
      (1-m)^2 * ((sum fun i => (x i-p)*(x i-p)) / n) := by
  have e : (sum fun i => ((1-m)*x i + m*p - p)*((1-m)*x i + m*p - p)) =
      (1-m)^2 * (sum fun i => (x i-p)*(x i-p)) := by
    rw [← mul_sum]
    exact sum_congr fun i => by rw [Rat.pow_succ, Rat.pow_one]; grind
  rw [e, Rat.div_def, Rat.div_def]
  grind
end Transfer
