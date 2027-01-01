import ZonotopeRankCliff.Helly
/-
Part 4: in the plane, the sharp support-function distortion of rank-1 codes is exactly `2`.
-/
universe u
namespace ZRC
section
variable {K : Type u} [OField K]

theorem S_two (f : Nat → K) : S 2 f = f 0 + f 1 := (ring_eq [f 0, f 1] : 0 + f 0 + f 1 = f 0 + f 1)

/-- The diamond `[[1, 1], [1, -1]]`, padded with zero columns. -/
def diamond (i c : Nat) : K :=
  if c = 0 then 1 else if c = 1 then (if i = 0 then 1 else -1) else 0

/-- The planar query `(a, b)`. -/
def vec2 (a b : K) (i : Nat) : K := if i = 0 then a else b

theorem dot_vec2 (a b : K) (M : Nat → Nat → K) (c : Nat) : dot 2 (vec2 a b) M c = a * M 0 c + b * M 1 c :=
  S_two _

theorem sup_diamond {m : Nat} (hm : 2 ≤ m) (a b : K) :
    sup 2 m diamond (vec2 a b) = ab (a + b) + ab (a - b) := by
  unfold sup
  rw [S_tail hm (fun c hc _ => ?_), S_two, dot_vec2, dot_vec2]
  · have e1 : a * diamond 0 0 + b * diamond 1 0 = a + b := (ring_eq [a, b] : a * 1 + b * 1 = a + b)
    have e2 : a * diamond 0 1 + b * diamond 1 1 = a - b := (ring_eq [a, b] : a * 1 + b * -1 = a - b)
    rw [e1, e2]
  · rw [dot_vec2]
    have e : ∀ i, diamond (K := K) i c = 0 := fun i => by
      unfold diamond; rw [ite_eq_right (by omega), ite_eq_right (by omega)]
    rw [e, e]
    have e2 : a * 0 + b * 0 = 0 := ring_eq [a, b]
    rw [e2, ab_zero]

theorem code_vec2 (h ρ : Nat → K) (a b : K) :
    code 2 1 (col h) ρ (vec2 a b) = ab (h 0 * a + h 1 * b) + (ρ 0 * ab a + ρ 1 * ab b) := by
  unfold code box
  rw [sup_col, S_two, S_two]; rfl

/-- Part 4, lower bound. Every rank-1 rational enclosure of the (padded) diamond has distortion at
least `2` on one of the queries `(1, 1)`, `(1, -1)`, both of true width `2`. -/
theorem planar_lower {m : Nat} (hm : 2 ≤ m) (h ρ : Nat → K) (hE : Encloses 2 m 1 diamond (col h) ρ) :
    ∃ b : K, (b = 1 ∨ b = -1) ∧ sup 2 m diamond (vec2 1 b) = 2 ∧
      2 * sup 2 m diamond (vec2 1 b) ≤ code 2 1 (col h) ρ (vec2 1 b) := by
  have a2 : ab (1 + 1 : K) = 2 := (ab_nn' (nn_add one_nn one_nn)).trans (ring_eq [])
  have a0 : ab (1 - 1 : K) = 0 := by
    have e : (1 : K) - 1 = 0 := ring_eq []
    rw [e, ab_zero]
  have h0 := hE.2 (vec2 1 0)
  have h1 := hE.2 (vec2 0 1)
  rw [sup_diamond hm, code_vec2] at h0 h1
  have e1 : ab (1 + 0 : K) = 1 := by
    have e : (1 : K) + 0 = 1 := ring_eq []
    rw [e, ab_one]
  have e2 : ab (1 - 0 : K) = 1 := by
    have e : (1 : K) - 0 = 1 := ring_eq []
    rw [e, ab_one]
  have e3 : ab (0 + 1 : K) = 1 := by
    have e : (0 : K) + 1 = 1 := ring_eq []
    rw [e, ab_one]
  have e4 : ab (0 - 1 : K) = 1 := by
    have e : (0 : K) - 1 = -1 := ring_eq []
    rw [e, ab_neg, ab_one]
  have e5 : h 0 * 1 + h 1 * 0 = h 0 := ring_eq [h 0, h 1]
  have e6 : h 0 * 0 + h 1 * 1 = h 1 := ring_eq [h 0, h 1]
  rw [e1, e2, e5, ab_one, ab_zero] at h0
  rw [e3, e4, e6, ab_one, ab_zero] at h1
  have w1 : sup 2 m diamond (vec2 1 (1 : K)) = 2 := by
    rw [sup_diamond hm, a2, a0]; exact ring_eq []
  have w2 : sup 2 m diamond (vec2 1 (-1 : K)) = 2 := by
    rw [sup_diamond hm]
    have e : (1 : K) + -1 = 1 - 1 := ring_eq []
    have e' : (1 : K) - -1 = 1 + 1 := ring_eq []
    rw [e, e', a2, a0]; exact ring_eq []
  -- choose the sign of `b` so that `|h 0 + b h 1| = |h 0| + |h 1|`
  have key : ∃ b : K, (b = 1 ∨ b = -1) ∧ ab (h 0) + ab (h 1) ≤ ab (h 0 * 1 + h 1 * b) := by
    rcases ab_cases (h 0) with ⟨_, q⟩ | ⟨_, q⟩ <;> rcases ab_cases (h 1) with ⟨_, q'⟩ | ⟨_, q'⟩ <;>
      rw [q, q']
    · exact ⟨1, .inl rfl, le_tr (le_eq (ring_eq [h 0, h 1])) (le_ab _)⟩
    · exact ⟨-1, .inr rfl, le_tr (le_eq (ring_eq [h 0, h 1])) (le_ab _)⟩
    · exact ⟨-1, .inr rfl, le_tr (le_eq (ring_eq [h 0, h 1])) (neg_le_ab _)⟩
    · exact ⟨1, .inl rfl, le_tr (le_eq (ring_eq [h 0, h 1])) (neg_le_ab _)⟩
  obtain ⟨b, hb, h2⟩ := key
  have hbw : sup 2 m diamond (vec2 1 b) = 2 := by
    rcases hb with q | q
    · rw [q]; exact w1
    · rw [q]; exact w2
  have hba : ab b = 1 := by
    rcases hb with q | q
    · rw [q, ab_one]
    · rw [q, ab_neg, ab_one]
  refine ⟨b, hb, hbw, ?_⟩
  rw [hbw, code_vec2, hba, ab_one]
  refine le_by (nn_add (nn_add (sub_nn h0) (sub_nn h1)) (sub_nn h2)) ?_
  exact ring_eq [ab (h 0), ab (h 1), ρ 0, ρ 1, ab (h 0 * 1 + h 1 * b)]

/-! ### Upper bound -/

/-- `h_G(1, 0)`. -/
def width0 (m : Nat) (G : Nat → Nat → K) : K := sup 2 m G (vec2 1 0)
/-- `h_G(t, 1)`. -/
def phi (m : Nat) (G : Nat → Nat → K) (t : K) : K := sup 2 m G (vec2 t 1)

/-- `β ∈ U`: `N (t - β) + φ β ≤ 2 φ t` for every `t ≥ β`. With `f = φ / N` this is
`t - β + f β ≤ 2 f t`. -/
def UpRay (m : Nat) (G : Nat → Nat → K) (b : K) : Prop :=
  ∀ t, b ≤ t → width0 m G * (t - b) + phi m G b ≤ 2 * phi m G t
/-- `β ∈ D`: the mirror condition for every `t ≤ β`. -/
def DownRay (m : Nat) (G : Nat → Nat → K) (b : K) : Prop :=
  ∀ t, t ≤ b → width0 m G * (b - t) + phi m G b ≤ 2 * phi m G t

theorem sup2_eq (m : Nat) (G : Nat → Nat → K) (u : Nat → K) (a b : K) (h0 : u 0 = a) (h1 : u 1 = b) :
    sup 2 m G u = sup 2 m G (vec2 a b) :=
  sup_congr (fun i hi c _ => by
    rcases Decidable.em (i = 0) with q | q
    · rw [q, h0]; rfl
    · have e : i = 1 := by omega
      rw [e, h1]; rfl)

/-- `h_G(x (t,1) + y (s,1))` against the two values. -/
theorem sup2_comb (m : Nat) (G : Nat → Nat → K) (x y a b a' b' : K) :
    sup 2 m G (vec2 (x * a + y * a') (x * b + y * b')) ≤
      ab x * sup 2 m G (vec2 a b) + ab y * sup 2 m G (vec2 a' b') := by
  rw [← sup_smul, ← sup_smul]
  refine le_tr (le_eq (Eq.symm (sup2_eq m G _ _ _ ?_ ?_))) (sup_add _ _ _ _ _)
  · rfl
  · rfl

theorem phi_nn (m : Nat) (G : Nat → Nat → K) (t : K) : 0 ≤ phi m G t := sup_nn _ _ _ _
theorem width0_nn (m : Nat) (G : Nat → Nat → K) : 0 ≤ width0 m G := sup_nn _ _ _ _

/-- `φ` is `N`-Lipschitz. -/
theorem phi_lip (m : Nat) (G : Nat → Nat → K) (s t : K) :
    phi m G t ≤ phi m G s + width0 m G * ab (t - s) := by
  have h := sup2_comb m G 1 (t - s) s 1 1 0
  have e1 : 1 * s + (t - s) * 1 = t := ring_eq [s, t]
  have e2 : (1 : K) * 1 + (t - s) * 0 = 1 := ring_eq [s, t]
  rw [e1, e2, ab_one] at h
  refine le_tr h (le_eq ?_)
  exact (ring_eq [phi m G s, width0 m G, ab (t - s)] :
    1 * phi m G s + ab (t - s) * width0 m G = phi m G s + width0 m G * ab (t - s))

/-- `N |t - s| ≤ φ s + φ t`. -/
theorem phi_spread (m : Nat) (G : Nat → Nat → K) (s t : K) :
    width0 m G * ab (t - s) ≤ phi m G t + phi m G s := by
  have h := sup2_comb m G 1 (-1) t 1 s 1
  have e1 : 1 * t + -1 * s = (t - s) * 1 := ring_eq [s, t]
  have e2 : (1 : K) * 1 + -1 * 1 = (t - s) * 0 := ring_eq [s, t]
  rw [e1, e2, ab_neg, ab_one] at h
  have h2 := sup_smul 2 m G (t - s) (vec2 1 0)
  rw [sup2_eq m G (fun i => (t - s) * vec2 1 0 i) ((t - s) * 1) ((t - s) * 0) rfl rfl] at h2
  rw [h2] at h
  refine le_tr (le_eq (CSemi.mul_comm _ _)) (le_tr h (le_eq ?_))
  exact (ring_eq [phi m G t, phi m G s] : 1 * phi m G t + 1 * phi m G s = phi m G t + phi m G s)

/-- Convexity of `φ` in homogeneous form. -/
theorem phi_convex (m : Nat) (G : Nat → Nat → K) {b x y : K} (hx : 0 ≤ x) (hy : 0 ≤ y) :
    (x + y) * phi m G b ≤ y * phi m G (b + x) + x * phi m G (b - y) := by
  have h := sup2_comb m G y x (b + x) 1 (b - y) 1
  have e1 : y * (b + x) + x * (b - y) = (x + y) * b := ring_eq [b, x, y]
  have e2 : y * 1 + x * 1 = (x + y) * 1 := ring_eq [x, y]
  rw [e1, e2, ab_nn' hx, ab_nn' hy] at h
  have h2 := sup_smul 2 m G (x + y) (vec2 b 1)
  rw [sup2_eq m G (fun i => (x + y) * vec2 b 1 i) ((x + y) * b) ((x + y) * 1) rfl rfl,
    ab_nn' (nn_add hx hy)] at h2
  rw [h2] at h; exact h

/-- No `β` fails both ray conditions. -/
theorem rays_cover (m : Nat) (G : Nat → Nat → K) (hN : 0 < width0 m G) {b t s : K}
    (h1 : 2 * phi m G t < width0 m G * (t - b) + phi m G b)
    (h2 : 2 * phi m G s < width0 m G * (b - s) + phi m G b) : False := by
  have hx : 0 < t - b := by
    rcases lt_or_ge' b t with q | q
    · exact sub_pos' q
    · have h3 := phi_lip m G t b
      rw [ab_nn' (sub_nn q)] at h3
      refine absurd ?_ h1
      exact le_by (nn_add (sub_nn h3) (phi_nn m G t)) (ring_eq [phi m G t, phi m G b, width0 m G, t, b])
  have hy : 0 < b - s := by
    rcases lt_or_ge' s b with q | q
    · exact sub_pos' q
    · have h3 := phi_lip m G s b
      have e : ab (b - s) = s - b := by
        have e1 : b - s = -(s - b) := ring_eq [b, s]
        rw [e1, ab_neg, ab_nn' (sub_nn q)]
      rw [e] at h3
      refine absurd ?_ h2
      exact le_by (nn_add (sub_nn h3) (phi_nn m G s)) (ring_eq [phi m G s, phi m G b, width0 m G, s, b])
  have h3 := phi_spread m G s t
  have h4 := phi_convex m G (b := b) (le_of_lt' hx) (le_of_lt' hy)
  have e1 : b + (t - b) = t := ring_eq [b, t]
  have e2 : b - (b - s) = s := ring_eq [b, s]
  have e3 : t - s = (t - b) + (b - s) := ring_eq [b, s, t]
  rw [e1, e2] at h4
  rw [e3, ab_nn' (nn_add (le_of_lt' hx) (le_of_lt' hy))] at h3
  have h1 := sub_pos' h1
  have h2 := sub_pos' h2
  generalize t - b = x at *
  generalize b - s = y at *
  generalize phi m G t = p at *
  generalize phi m G s = q at *
  generalize phi m G b = a at *
  generalize width0 m G = N at *
  -- `2a > N(x+y)` and `(x+y)a < 2Nxy`, so `N(x-y)² < 0`
  have hA : 0 < 2 * a - N * (x + y) := fun h => by
    have h5 := nn_add (nn_add (sub_nn h) (sub_nn h3)) (sub_nn h3)
    exact pos_add_nn h1 (le_of_lt' h2) (le_by h5 (ring_eq [a, N, x, y, p, q]))
  have hB : 0 < 2 * N * (x * y) - (x + y) * a := fun h => by
    have h5 := nn_add (nn_add (sub_nn h) (sub_nn h4)) (sub_nn h4)
    exact pos_add_nn (pos_mul hy h1) (le_of_lt' (pos_mul hx h2)) (le_by h5 (ring_eq [a, N, x, y, p, q]))
  have hC := pos_add_nn (pos_mul (pos_add_nn hx (le_of_lt' hy)) hA) (le_of_lt' (pos_mul two_pos' hB))
  have hD := nn_mul (le_of_lt' hN) (sq_nn (x - y))
  exact hC (le_by hD (ring_eq [a, N, x, y]))

/-- Value of the affine piece of `φ` for a sign pattern. -/
theorem phi_pieces (m : Nat) (G : Nat → Nat → K) (t c : K) :
    phi m G t ≤ c ↔ ∀ e, e ∈ pats m → pair m e (G 0) * t + pair m e (G 1) ≤ c := by
  have h : ∀ e, pair m e (G 0) * t + pair m e (G 1) = pair m e (dot 2 (vec2 t 1) G) := by
    intro e
    unfold pair; rw [← S_mul_r, ← S_add]
    refine S_congr (fun c _ => ?_)
    rw [dot_vec2]; exact ring_eq [bs (e c), G 0 c, G 1 c, t]
  constructor
  · intro h1 e _
    rw [h]; exact le_tr (pair_le _ _ _) h1
  · intro h1
    obtain ⟨e, he, h2⟩ := pats_all m (fun c => sg (dot 2 (vec2 t 1) G c))
    have h3 := h1 e he
    rw [h, pair_congr h2, pair_sg] at h3; exact h3

theorem width0_eq (m : Nat) (G : Nat → Nat → K) : width0 m G = S m (fun c => ab (G 0 c)) :=
  S_congr (fun c _ => by rw [dot_vec2]; exact congrArg ab (ring_eq [G 0 c, G 1 c]))

/-- `2 φ t + a t` attains its minimum when `|a| ≤ N`. -/
theorem tilt_min (m : Nat) (G : Nat → Nat → K) (a : K) (ha : ab a ≤ width0 m G) :
    ∃ t, ∀ s, 2 * phi m G t + a * t ≤ 2 * phi m G s + a * s := by
  let form : (Nat → Bool) → (Nat → K) × K := fun e =>
    (fun _ => 2 * pair m e (G 0) + a, 2 * pair m e (G 1) + 2 * phi m G 0)
  have hev : ∀ e x, ev 1 (form e) x =
      2 * (pair m e (G 0) * x 0 + pair m e (G 1)) + a * x 0 + 2 * phi m G 0 := fun e x =>
    (ring_eq [pair m e (G 0), pair m e (G 1), a, x 0, phi m G 0] :
      0 + (2 * pair m e (G 0) + a) * x 0 + (2 * pair m e (G 1) + 2 * phi m G 0) =
      2 * (pair m e (G 0) * x 0 + pair m e (G 1)) + a * x 0 + 2 * phi m G 0)
  have key : ∀ x c, (∀ f, f ∈ (pats m).map form → ev 1 f x ≤ c) ↔
      2 * phi m G (x 0) + a * x 0 + 2 * phi m G 0 ≤ c := by
    intro x c
    constructor
    · intro h
      have hi := mul_inv' (ne_of_lt' (two_pos' (K := K)))
      have h1 := (phi_pieces m G (x 0) (OField.inv 2 * (c - a * x 0 - 2 * phi m G 0))).2 (fun e he => by
        have h2 := h _ (List.mem_map.2 ⟨e, he, rfl⟩)
        rw [hev] at h2
        refine le_of_mul_le two_pos' (le_by (sub_nn h2) ?_)
        generalize pair m e (G 0) * x 0 + pair m e (G 1) = z
        generalize OField.inv (2 : K) = i2 at hi
        exact lc1 [i2, c, a, x 0, phi m G 0, z] (c - a * x 0 - 2 * phi m G 0) hi)
      have h2 := mul_le_l (le_of_lt' (two_pos' (K := K))) h1
      refine le_by (sub_nn h2) ?_
      generalize OField.inv (2 : K) = i2 at *
      exact lc1 [i2, c, a, x 0, phi m G 0, phi m G (x 0)] (-(c - a * x 0 - 2 * phi m G 0)) hi
    · intro h f hf
      obtain ⟨e, he, rfl⟩ := List.mem_map.1 hf
      have h1 := (phi_pieces m G (x 0) _).1 le_rfl' e he
      rw [hev]
      refine le_tr (le_by (nn_add (sub_nn h1) (sub_nn h1)) ?_) h
      exact ring_eq [pair m e (G 0), pair m e (G 1), a, x 0, phi m G 0, phi m G (x 0)]
  obtain ⟨x, c, h1, h2⟩ := lp_min 1 ((pats m).map form) (fun x c h => by
    refine le_tr ?_ ((key x c).1 h)
    have h3 := phi_spread m G 0 (x 0)
    have e : x 0 - 0 = x 0 := ring_eq [x 0]
    rw [e] at h3
    have h4 := neg_le_ab (a * x 0)
    rw [ab_mul] at h4
    have h5 := mul_le_r (ab_nn (x 0)) ha
    have h6 := nn_add (phi_nn m G (x 0)) (phi_nn m G 0)
    refine nn_of (nn_add (nn_add (nn_add (sub_nn h3) (sub_nn h4)) (sub_nn h5)) h6) ?_
    exact ring_eq [phi m G (x 0), phi m G 0, width0 m G, ab (x 0), ab a, a, x 0])
  refine ⟨x 0, fun s => ?_⟩
  have h3 := (key x c).1 h1
  have h4 := h2 (fun _ => s) _ ((key (fun _ => s) _).2 le_rfl')
  exact le_by (nn_add (sub_nn h3) (sub_nn h4))
    (ring_eq [phi m G (x 0), phi m G s, phi m G 0, a, x 0, s, c])
where
  nn_of {a b : K} (h : 0 ≤ b) (e : a = b) : 0 ≤ a := e ▸ h

/-- The exact threshold. When `h_G(1,0) > 0` the up-ray has a least element `β` in the field, and
that `β` also lies in the down-ray. -/
theorem betaU_exact (m : Nat) (G : Nat → Nat → K) (hN : 0 < width0 m G) :
    ∃ b, UpRay m G b ∧ (∀ b', UpRay m G b' → b ≤ b') ∧ DownRay m G b := by
  have hN' := le_of_lt' hN
  obtain ⟨t0, ht0⟩ := tilt_min m G (-width0 m G) (le_eq (by rw [ab_neg, ab_nn' hN']))
  obtain ⟨s0, hs0⟩ := tilt_min m G (width0 m G) (le_eq (ab_nn' hN'))
  let μ := 2 * phi m G t0 - width0 m G * t0
  let ν := 2 * phi m G s0 + width0 m G * s0
  -- membership in the rays is one inequality each
  have hU : ∀ b, UpRay m G b ↔ phi m G b - width0 m G * b ≤ μ := by
    intro b
    constructor
    · intro h
      rcases lt_or_ge' t0 b with q | q
      · have h3 := phi_lip m G t0 b
        rw [ab_nn' (sub_nn (le_of_lt' q))] at h3
        exact le_by (nn_add (sub_nn h3) (phi_nn m G t0)) (ring_eq [phi m G t0, phi m G b, width0 m G, t0, b])
      · exact le_by (sub_nn (h t0 q)) (ring_eq [phi m G t0, phi m G b, width0 m G, t0, b])
    · intro h t _
      exact le_by (nn_add (sub_nn h) (sub_nn (ht0 t)))
        (ring_eq [phi m G t0, phi m G b, phi m G t, width0 m G, t0, b, t])
  have hD : ∀ b, phi m G b + width0 m G * b ≤ ν → DownRay m G b := by
    intro b h t _
    exact le_by (nn_add (sub_nn h) (sub_nn (hs0 t)))
      (ring_eq [phi m G s0, phi m G b, phi m G t, width0 m G, s0, b, t])
  let q : (Nat → Bool) → K := fun e => pair m e (G 0)
  let p : (Nat → Bool) → K := fun e => pair m e (G 1)
  have hq : ∀ e, q e ≤ width0 m G := fun e => by rw [width0_eq]; exact pair_le _ _ _
  -- largest lower bound over the finitely many affine pieces with slope below `N`
  rcases maxOn (fun e => q e < width0 m G) (fun _ => Decidable.em _)
    (fun e => (p e - μ) * OField.inv (width0 m G - q e)) (pats m) with ⟨e0, he0, hqe0, hmax⟩ | hnone
  · let b := (p e0 - μ) * OField.inv (width0 m G - q e0)
    have hb1 : ∀ e, q e < width0 m G → (width0 m G - q e) * ((p e - μ) * OField.inv (width0 m G - q e)) = p e - μ := by
      intro e he
      have hi := mul_inv' (ne_of_lt' (sub_pos' he))
      generalize width0 m G - q e = w at hi
      exact lc1 [w, p e - μ, OField.inv w] (p e - μ) hi
    have hbU : phi m G b - width0 m G * b ≤ μ := by
      have h1 := (phi_pieces m G b (μ + width0 m G * b)).2 (fun e he => by
        rcases Decidable.em (q e < width0 m G) with h | h
        · have h2 := mul_le_l (le_of_lt' (sub_pos' h)) (hmax e he h)
          rw [hb1 e h] at h2
          exact le_by (sub_nn h2) (ring_eq [q e, p e, μ, width0 m G, b])
        · have h2 : q e = width0 m G := OField.le_antisymm _ _ (hq e) (Decidable.not_not.1 h)
          have h3 := (phi_pieces m G t0 _).1 le_rfl' e he
          have h3 : q e * t0 + p e ≤ phi m G t0 := h3
          show q e * b + p e ≤ μ + width0 m G * b
          rw [h2] at h3 ⊢
          exact le_by (nn_add (sub_nn h3) (phi_nn m G t0)) (ring_eq [phi m G t0, p e, width0 m G, t0, b]))
      exact le_by (sub_nn h1) (ring_eq [phi m G b, μ, width0 m G, b])
    refine ⟨b, (hU b).2 hbU, fun b' hb' => ?_, hD b ?_⟩
    · have h1 := (hU b').1 hb'
      have h2 := (phi_pieces m G b' _).1 le_rfl' e0 he0
      have h2 : q e0 * b' + p e0 ≤ phi m G b' := h2
      refine le_of_mul_le (sub_pos' hqe0) ?_
      show (width0 m G - q e0) * ((p e0 - μ) * OField.inv (width0 m G - q e0)) ≤ _
      rw [hb1 e0 hqe0]
      exact le_by (nn_add (sub_nn h1) (sub_nn h2)) (ring_eq [phi m G b', q e0, p e0, μ, width0 m G, b'])
    · -- otherwise a slightly smaller point fails both ray conditions
      rcases lt_or_ge' ν (phi m G b + width0 m G * b) with h | h
      · exfalso
        have hg := sub_pos' h
        have h4N : 0 < 4 * width0 m G := pos_mul (nat_pos' (by decide)) hN
        have hi := mul_inv' (ne_of_lt' h4N)
        let δ := (phi m G b + width0 m G * b - ν) * OField.inv (4 * width0 m G)
        have hδ : 0 < δ := pos_mul hg (inv_pos' h4N)
        have hδ2 : 4 * width0 m G * δ = phi m G b + width0 m G * b - ν := by
          show 4 * width0 m G * ((phi m G b + width0 m G * b - ν) * OField.inv (4 * width0 m G)) = _
          generalize phi m G b + width0 m G * b - ν = g
          generalize 4 * width0 m G = w at hi
          exact lc1 [w, g, OField.inv w] g hi
        refine rays_cover m G hN (b := b - δ) (t := t0) (s := s0) ?_ ?_
        · have h2 := (phi_pieces m G (b - δ) _).1 le_rfl' e0 he0
          have h2 : q e0 * (b - δ) + p e0 ≤ phi m G (b - δ) := h2
          have h3 : (width0 m G - q e0) * b = p e0 - μ := hb1 e0 hqe0
          refine lt_by (pos_add_nn (pos_mul (sub_pos' hqe0) hδ) (sub_nn h2)) ?_
          show width0 m G * (t0 - (b - δ)) + phi m G (b - δ) - 2 * phi m G t0 = _
          have h3 : (width0 m G - q e0) * b = p e0 - (2 * phi m G t0 - width0 m G * t0) := h3
          exact lc1 [width0 m G, t0, b, δ, phi m G (b - δ), phi m G t0, q e0, p e0] (-1) h3
        · have h2 := phi_lip m G (b - δ) b
          have e : b - (b - δ) = δ := ring_eq [b, δ]
          rw [e, ab_nn' (le_of_lt' hδ)] at h2
          have h5 := pos_mul (pos_mul two_pos' hN) hδ
          refine lt_by (pos_add_nn h5 (sub_nn h2)) ?_
          have h6 : 4 * width0 m G * δ = phi m G b + width0 m G * b - (2 * phi m G s0 + width0 m G * s0) := hδ2
          exact lc1 [width0 m G, s0, b, δ, phi m G (b - δ), phi m G s0, phi m G b] (-1) h6
      · exact h
  · -- the all-minus pattern has slope `-N < N`
    obtain ⟨e, he, h1⟩ := pats_all m (fun c => !sg (G 0 c))
    refine absurd ?_ (hnone e he)
    have h2 : q e = -width0 m G := by
      show pair m e (G 0) = _
      rw [width0_eq, ← S_neg, pair_congr h1]
      refine S_congr (fun c _ => ?_)
      rw [← bs_sg]
      have e1 : ∀ b : Bool, (bs (!b) : K) = -bs b := by
        intro b
        cases b with
        | true => rfl
        | false => exact (ring_eq [] : (1 : K) = - -1)
      rw [e1]; exact ring_eq [bs (sg (G 0 c)), G 0 c]
    rw [h2]
    exact lt_by (pos_add_nn hN hN') (ring_eq [width0 m G])

/-- Part 4, upper bound. Every planar matrix has a rational rank-1 code with exact enclosure and
distortion at most `2` on every query. -/
theorem planar_upper (m : Nat) (G : Nat → Nat → K) :
    ∃ h ρ, Encloses 2 m 1 G (col h) ρ ∧ ∀ u, code 2 1 (col h) ρ u ≤ 2 * sup 2 m G u := by
  have hu : ∀ u : Nat → K, sup 2 m G u = sup 2 m G (vec2 (u 0) (u 1)) := fun u => sup2_eq m G u _ _ rfl rfl
  have hcode : ∀ h ρ u : Nat → K, code 2 1 (col h) ρ u =
      ab (h 0 * u 0 + h 1 * u 1) + (ρ 0 * ab (u 0) + ρ 1 * ab (u 1)) := by
    intro h ρ u
    unfold code box; rw [sup_col, S_two, S_two]
  rcases Decidable.em (width0 m G = 0) with q | q
  · -- first row zero: the zonotope is a segment
    let N1 := sup 2 m G (vec2 0 1)
    have hN1 : 0 ≤ N1 := sup_nn _ _ _ _
    have h0 : ∀ c, c < m → G 0 c = 0 := fun c hc => by
      rw [width0_eq] at q
      exact ab_eq_zero (S_all_zero (fun _ _ => ab_nn _) (le_eq q) c hc)
    have key : ∀ u, code 2 1 (col (vec2 0 N1)) (fun _ => 0) u = sup 2 m G u := by
      intro u
      rw [hcode, hu]
      have e1 : sup 2 m G (vec2 (u 0) (u 1)) = sup 2 m G (fun i => u 1 * vec2 0 1 i) :=
        sup_congr_dot (fun c hc => by
          rw [dot_vec2, dot_smul, dot_vec2, h0 c hc]; exact ring_eq [u 0, u 1, G 1 c])
      rw [e1, sup_smul]
      have e2 : vec2 0 N1 0 * u 0 + vec2 0 N1 1 * u 1 = u 1 * N1 := (ring_eq [u 0, u 1, N1] : 0 * u 0 + N1 * u 1 = u 1 * N1)
      rw [e2, ab_mul, ab_nn' hN1]
      exact ring_eq [ab (u 1), N1, ab (u 0)]
    refine ⟨_, _, ⟨fun _ _ => le_rfl', fun u => le_eq (key u).symm⟩, fun u => ?_⟩
    rw [key]
    exact le_by (sup_nn 2 m G u) (ring_eq [sup 2 m G u])
  · have hN : 0 < width0 m G := lt_of_le_ne (width0_nn m G) q
    obtain ⟨b, hU, _, hD⟩ := betaU_exact m G hN
    have hφ := phi_nn m G b
    have hNn := le_of_lt' hN
    have hall : ∀ t, width0 m G * ab (t - b) + phi m G b ≤ 2 * phi m G t := by
      intro t
      rcases OField.le_total b t with h | h
      · rw [ab_nn' (sub_nn h)]; exact hU t h
      · have e : t - b = -(b - t) := ring_eq [t, b]
        rw [e, ab_neg, ab_nn' (sub_nn h)]; exact hD t h
    have hc : ∀ u, code 2 1 (col (vec2 (width0 m G) (-(width0 m G * b)))) (vec2 0 (phi m G b)) u =
        ab (u 0 - u 1 * b) * width0 m G + ab (u 1) * phi m G b := by
      intro u
      rw [hcode]
      have e1 : vec2 (width0 m G) (-(width0 m G * b)) 0 * u 0 + vec2 (width0 m G) (-(width0 m G * b)) 1 * u 1 =
          (u 0 - u 1 * b) * width0 m G :=
        (ring_eq [width0 m G, b, u 0, u 1] :
          width0 m G * u 0 + -(width0 m G * b) * u 1 = (u 0 - u 1 * b) * width0 m G)
      rw [e1, ab_mul, ab_nn' hNn]
      exact (ring_eq [ab (u 0 - u 1 * b), width0 m G, ab (u 0), phi m G b, ab (u 1)] :
        ab (u 0 - u 1 * b) * width0 m G + (0 * ab (u 0) + phi m G b * ab (u 1)) =
          ab (u 0 - u 1 * b) * width0 m G + ab (u 1) * phi m G b)
    refine ⟨vec2 (width0 m G) (-(width0 m G * b)), vec2 0 (phi m G b), ⟨fun i _ => ?_, fun u => ?_⟩, fun u => ?_⟩
    · unfold vec2; split
      · exact le_rfl'
      · exact hφ
    · rw [hc, hu]
      have h := sup2_comb m G (u 0 - u 1 * b) (u 1) 1 0 b 1
      have e1 : (u 0 - u 1 * b) * 1 + u 1 * b = u 0 := ring_eq [u 0, u 1, b]
      have e2 : (u 0 - u 1 * b) * 0 + u 1 * 1 = u 1 := ring_eq [u 0, u 1, b]
      rw [e1, e2] at h; exact h
    · rw [hc, hu]
      rcases Decidable.em (u 1 = 0) with z | z
      · have h := sup_smul 2 m G (u 0) (vec2 1 0)
        rw [sup2_eq m G (fun i => u 0 * vec2 1 0 i) (u 0) (u 1) (ring_eq [u 0] : u 0 * 1 = u 0)
          (by rw [z]; exact (ring_eq [u 0] : u 0 * 0 = 0))] at h
        rw [h, z, ab_zero]
        have e : u 0 - 0 * b = u 0 := ring_eq [u 0, b]
        rw [e]
        have h2 := nn_mul (ab_nn (u 0)) hNn
        exact le_by h2 (ring_eq [ab (u 0), width0 m G, phi m G b] :
          2 * (ab (u 0) * width0 m G) - (ab (u 0) * width0 m G + 0 * phi m G b) = ab (u 0) * width0 m G)
      · have hi := mul_inv' z
        let t := u 0 * OField.inv (u 1)
        have ht : u 1 * t = u 0 := lc1 [u 0, u 1, OField.inv (u 1)] (u 0) hi
        have h := sup_smul 2 m G (u 1) (vec2 t 1)
        rw [sup2_eq m G (fun i => u 1 * vec2 t 1 i) (u 0) (u 1) ht (ring_eq [u 1] : u 1 * 1 = u 1)] at h
        rw [h]
        have e : u 0 - u 1 * b = u 1 * (t - b) := by
          rw [← ht]; exact ring_eq [u 1, t, b]
        rw [e, ab_mul]
        have h2 := mul_le_l (ab_nn (u 1)) (hall t)
        refine le_by (sub_nn h2) ?_
        exact (ring_eq [ab (u 1), ab (t - b), width0 m G, phi m G b, phi m G t] :
          2 * (ab (u 1) * phi m G t) - (ab (u 1) * ab (t - b) * width0 m G + ab (u 1) * phi m G b) =
          ab (u 1) * (2 * phi m G t) - ab (u 1) * (width0 m G * ab (t - b) + phi m G b))
end
end ZRC
