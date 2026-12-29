import GridResilience.Network
open Lean.Grind Std
set_option autoImplicit false
set_option linter.unusedSectionVars false
namespace GridResilience
/-! ## 3. Selfish routing: Braess's paradox, its exact window and its exact ceiling

Traffic of size `d` goes from `s` to `t`. The delay on line `e` at flow `f e` is `a e * f e + c e`. A Wardrop
equilibrium is written with node times `w`: no line offers a shortcut, and every used line is on a fastest
route. This is Kirchhoff's voltage law with a one-way valve on every line. -/
section
variable {K : Type} [Field K] [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

def delay (a c f : Nat → K) (e : Nat) : K := a e * f e + c e
/-- `d` units enter at `s` and leave at `t`. -/
def demand (s t : Nat) (d : K) : Nat → K := fun i => d * (delta s i - delta t i)

structure Wardrop (N : Net) (a c : Nat → K) (s t : Nat) (d : K) (f w : Nat → K) : Prop where
  carries : Carries N (demand s t d) f
  nonneg : ∀ e, e < N.m → 0 ≤ f e
  noShortcut : ∀ e, e < N.m → w (N.dst e) ≤ w (N.src e) + delay a c f e
  usedTight : ∀ e, e < N.m → 0 < f e → w (N.dst e) = w (N.src e) + delay a c f e

/-- Total travel time per unit of time. -/
def travel (N : Net) (a c f : Nat → K) : K := sum N.m fun e => delay a c f e * f e

theorem demand_pairing {N : Net} (ok : N.Ok) {s t : Nat} (hs : s < N.n) (ht : t < N.n) {d : K} {g : Nat → K}
    (cg : Carries N (demand s t d) g) (w : Nat → K) :
    d * (w t - w s) = sum N.m fun e => (w (N.dst e) - w (N.src e)) * g e := by
  have h := by_parts_carries ok cg (fun i => -w i)
  rw [sum_congr (g := fun i => d * (w i * delta t i - w i * delta s i)) (fun i _ => by unfold demand; grind),
    sum_mul, sum_sub, sum_delta w hs, sum_delta w ht] at h
  rw [h]; exact sum_congr fun e _ => by unfold drop; grind

/-- Prices of an equilibrium applied to any other nonnegative flow of the same demand. -/
theorem wardrop_price {N : Net} (ok : N.Ok) {a c f w g : Nat → K} {s t : Nat} {d : K} (hs : s < N.n) (ht : t < N.n)
    (W : Wardrop N a c s t d f w) (cg : Carries N (demand s t d) g) (hg : ∀ e, e < N.m → 0 ≤ g e) :
    d * (w t - w s) ≤ sum N.m fun e => delay a c f e * g e := by
  rw [demand_pairing ok hs ht cg w]
  exact sum_le fun e he => by
    have := mul_nonneg (hg e he) (show 0 ≤ w (N.src e) + delay a c f e - w (N.dst e) by
      have := W.noShortcut e he; grind)
    grind

/-- At equilibrium the total travel time is demand times the common route time. -/
theorem wardrop_travel {N : Net} (ok : N.Ok) {a c f w : Nat → K} {s t : Nat} {d : K} (hs : s < N.n) (ht : t < N.n)
    (W : Wardrop N a c s t d f w) : travel N a c f = d * (w t - w s) := by
  rw [demand_pairing ok hs ht W.carries w]
  exact sum_congr fun e he => by
    rcases lt_or_le 0 (f e) with k | k
    · rw [W.usedTight e he k]; grind
    · have : f e = 0 := by have := W.nonneg e he; grind
      rw [this]; grind

/-- **Equilibrium times are unique.** With delays that do not fall with load, any two equilibria have the same
delay on every line and the same route time. -/
theorem wardrop_unique {N : Net} (ok : N.Ok) {a c f w g u : Nat → K} {s t : Nat} {d : K} (hs : s < N.n)
    (ht : t < N.n) (ha : ∀ e, e < N.m → 0 ≤ a e) (hd : 0 < d) (W : Wardrop N a c s t d f w)
    (U : Wardrop N a c s t d g u) : (∀ e, e < N.m → delay a c f e = delay a c g e) ∧ w t - w s = u t - u s := by
  have p1 := wardrop_price ok hs ht W U.carries U.nonneg
  have p2 := wardrop_price ok hs ht U W.carries W.nonneg
  have q1 := wardrop_travel ok hs ht W
  have q2 := wardrop_travel ok hs ht U
  have id : sum N.m (fun e => a e * ((f e - g e) * (f e - g e)))
      = travel N a c f - sum N.m (fun e => delay a c f e * g e)
        + (travel N a c g - sum N.m (fun e => delay a c g e * f e)) := by
    unfold travel; rw [← sum_sub, ← sum_sub, ← sum_add]
    exact sum_congr fun e _ => by unfold delay; grind
  have nn : ∀ e, e < N.m → 0 ≤ a e * ((f e - g e) * (f e - g e)) :=
    fun e he => mul_nonneg (ha e he) (sq_nonneg _)
  have z := sum_eq_zero nn (by have := sum_nonneg nn; grind)
  have same : ∀ e, e < N.m → delay a c f e = delay a c g e := fun e he => by
    have := z e he; unfold delay
    have : (a e * (f e - g e)) * (a e * (f e - g e)) = 0 := by grind
    grind
  refine ⟨same, ?_⟩
  have e1 : sum N.m (fun e => delay a c f e * g e) = travel N a c g :=
    sum_congr fun e he => by rw [same e he]
  have e2 : sum N.m (fun e => delay a c g e * f e) = travel N a c f :=
    sum_congr fun e he => by rw [same e he]
  rw [e1, q2] at p1
  rw [e2, q1] at p2
  have a1 := le_of_mul_le_mul hd p1
  have a2 := le_of_mul_le_mul hd p2
  grind

/-! ### What a traveller sees -/

/-- A walk along directed lines. -/
inductive Walk (N : Net) : Nat → Nat → List Nat → Prop
  | stop (i : Nat) : Walk N i i []
  | go {j : Nat} {l : List Nat} (e : Nat) : e < N.m → Walk N (N.dst e) j l → Walk N (N.src e) j (e :: l)

def walkTime (a c f : Nat → K) : List Nat → K
  | [] => 0
  | e :: l => delay a c f e + walkTime a c f l

/-- No walk is faster than the equilibrium time, and every walk along used lines takes exactly that time. -/
theorem walk_time {N : Net} {a c f w : Nat → K} {s t : Nat} {d : K} (W : Wardrop N a c s t d f w) {i j : Nat}
    {l : List Nat} (h : Walk N i j l) : w j - w i ≤ walkTime a c f l
      ∧ ((∀ e, e ∈ l → 0 < f e) → walkTime a c f l = w j - w i) := by
  induction h with
  | stop i => constructor <;> (try intro _) <;> simp only [walkTime] <;> grind
  | go e he _ ih =>
    have := W.noShortcut e he
    refine ⟨by simp only [walkTime]; grind, fun u => ?_⟩
    have a1 := W.usedTight e he (u e (List.mem_cons_self ..))
    have a2 := ih.2 fun x hx => u x (List.mem_cons_of_mem _ hx)
    simp only [walkTime]; grind

/-! ### General limits of the paradox -/

theorem extend_carries {N : Net} {p f : Nat → K} (c : Carries N p f) :
    Carries N.more p (fun e => if e = N.m then 0 else f e) := fun i hi => by
  rw [div_more, div_congr (g := f) fun e he => by simp [Nat.ne_of_lt he], c i hi]; simp; grind

theorem extend_sum {N : Net} {f : Nat → K} (x : Nat → K → K) (z : x N.m 0 = 0) :
    sum N.more.m (fun e => x e (if e = N.m then 0 else f e)) = sum N.m fun e => x e (f e) := by
  show sum N.m _ + x N.m (if N.m = N.m then 0 else f N.m) = _
  rw [sum_congr (g := fun e => x e (f e)) fun e he => by simp [Nat.ne_of_lt he]]
  simp only [ite_true]; rw [z]; grind

/-- **Equilibrium against coordination.** With affine delays the total time at equilibrium is at most 4/3 of
the total time of any other flow of the same demand. -/
theorem four_thirds {N : Net} (ok : N.Ok) {a c f w g : Nat → K} {s t : Nat} {d : K} (hs : s < N.n) (ht : t < N.n)
    (ha : ∀ e, e < N.m → 0 ≤ a e) (hc : ∀ e, e < N.m → 0 ≤ c e) (W : Wardrop N a c s t d f w)
    (cg : Carries N (demand s t d) g) (hg : ∀ e, e < N.m → 0 ≤ g e) :
    3 * travel N a c f ≤ 4 * travel N a c g := by
  have p := wardrop_price ok hs ht W cg hg
  rw [← wardrop_travel ok hs ht W] at p
  have q : 4 * sum N.m (fun e => delay a c f e * g e) ≤ travel N a c f + 4 * travel N a c g := by
    unfold travel; rw [← sum_mul, ← sum_mul, ← sum_add]
    refine sum_le fun e he => ?_
    have s1 := mul_nonneg (ha e he) (sq_nonneg (f e - 2 * g e))
    have s2 := mul_nonneg (hc e he) (W.nonneg e he)
    unfold delay; grind
  grind

/-- **Ceiling of the paradox.** Adding one line of any delay to any network with affine delays raises the
equilibrium time by a factor of at most 4/3. `braess_example` below attains it. -/
theorem braess_ceiling {N : Net} (ok : N.more.Ok) {a c f w f' w' : Nat → K} {s t : Nat} {d : K} (hs : s < N.n)
    (ht : t < N.n) (hd : 0 < d) (ha : ∀ e, e < N.more.m → 0 ≤ a e) (hc : ∀ e, e < N.more.m → 0 ≤ c e)
    (W : Wardrop N a c s t d f w) (W' : Wardrop N.more a c s t d f' w') :
    3 * (w' t - w' s) ≤ 4 * (w t - w s) := by
  have ok' : N.Ok := fun e he => ok e (Nat.lt_succ_of_lt he)
  have q := four_thirds ok hs ht ha hc W' (extend_carries W.carries) fun e he => by
    by_cases k : e = N.m
    · simp only [k, ite_true]; exact Std.le_refl _
    · simp only [k, ite_false]; exact W.nonneg e (by have : e < N.m + 1 := he; omega)
  have x : travel N.more a c (fun e => if e = N.m then 0 else f e) = travel N a c f :=
    extend_sum (fun e y => (a e * y + c e) * y) (by grind)
  rw [x, wardrop_travel ok hs ht W', wardrop_travel ok' hs ht W] at q
  exact le_of_mul_le_mul hd (by grind)

/-- **No paradox without fixed delays.** If every delay is proportional to load, the equilibrium is the
Thomson flow of a network with one-way lines, and a new line never raises the route time. -/
theorem no_paradox_without_fixed_delay {N : Net} (ok : N.more.Ok) {a f w f' w' : Nat → K} {s t : Nat} {d : K}
    (hs : s < N.n) (ht : t < N.n) (hd : 0 < d) (ha : ∀ e, e < N.more.m → 0 ≤ a e)
    (W : Wardrop N a (fun _ => 0) s t d f w) (W' : Wardrop N.more a (fun _ => 0) s t d f' w') :
    w' t - w' s ≤ w t - w s := by
  have ok' : N.Ok := fun e he => ok e (Nat.lt_succ_of_lt he)
  let g : Nat → K := fun e => if e = N.m then 0 else f e
  have hg : ∀ e, e < N.more.m → 0 ≤ g e := fun e he => by
    by_cases k : e = N.m
    · simp only [g, k, ite_true]; exact Std.le_refl _
    · simp only [g, k, ite_false]; exact W.nonneg e (by have : e < N.m + 1 := he; omega)
  have p := wardrop_price ok hs ht W' (extend_carries W.carries) hg
  have x : travel N.more a (fun _ => 0) g = travel N a (fun _ => 0) f :=
    extend_sum (fun e y => (a e * y + 0) * y) (by grind)
  have q : 2 * sum N.more.m (fun e => delay a (fun _ => 0) f' e * g e)
      ≤ travel N.more a (fun _ => 0) f' + travel N.more a (fun _ => 0) g := by
    unfold travel; rw [← sum_mul, ← sum_add]
    refine sum_le fun e he => ?_
    have := mul_nonneg (ha e he) (sq_nonneg (f' e - g e))
    unfold delay; grind
  rw [x, wardrop_travel ok hs ht W', wardrop_travel ok' hs ht W] at q
  exact le_of_mul_le_mul hd (by grind)

/-! ### The four-node example -/

/-- Lines `0→1, 0→2, 1→3, 2→3`, and `1→2` as the fifth line. -/
def diamond (m : Nat) : Net :=
  ⟨4, m, fun e => [0, 0, 1, 2, 1].getD e 0, fun e => [1, 2, 3, 3, 2].getD e 0⟩

theorem diamond_ok {m : Nat} (h : m ≤ 5) : (diamond m).Ok := by
  intro e he
  have : e < 5 := Nat.lt_of_lt_of_le he h
  match e, this with
  | 0, _ | 1, _ | 2, _ | 3, _ | 4, _ => simp [diamond]
  | e + 5, h => omega

/-- Lines 0 and 3 are congestible, lines 1 and 2 have fixed delay `be`, the shortcut has fixed delay `ga`. -/
def slope (al : K) : Nat → K := fun e => [al, 0, 0, al, 0].getD e 0
def fixed (be ga : K) : Nat → K := fun e => [0, be, be, 0, ga].getD e 0
/-- Entries of a list as a function, `0` outside. -/
def entries (l : List K) : Nat → K := fun i => l.getD i 0

theorem below4 {P : Nat → Prop} (h0 : P 0) (h1 : P 1) (h2 : P 2) (h3 : P 3) : ∀ e, e < 4 → P e
  | 0, _ => h0 | 1, _ => h1 | 2, _ => h2 | 3, _ => h3 | e + 4, h => absurd h (by omega)
theorem below5 {P : Nat → Prop} (h0 : P 0) (h1 : P 1) (h2 : P 2) (h3 : P 3) (h4 : P 4) : ∀ e, e < 5 → P e
  | 0, _ => h0 | 1, _ => h1 | 2, _ => h2 | 3, _ => h3 | 4, _ => h4 | e + 5, h => absurd h (by omega)

theorem diamond_div4 (f : Nat → K) : div (diamond 4) f 0 = f 0 + f 1 ∧ div (diamond 4) f 1 = f 2 - f 0
    ∧ div (diamond 4) f 2 = f 3 - f 1 ∧ div (diamond 4) f 3 = -f 2 - f 3 := by
  simp [div, diamond, sum, delta]; grind
theorem diamond_div5 (f : Nat → K) : div (diamond 5) f 0 = f 0 + f 1 ∧ div (diamond 5) f 1 = f 2 + f 4 - f 0
    ∧ div (diamond 5) f 2 = f 3 - f 1 - f 4 ∧ div (diamond 5) f 3 = -f 2 - f 3 := by
  simp [div, diamond, sum, delta]; grind

/-- Without the shortcut the traffic splits evenly and needs `be + al d / 2`. -/
theorem diamond_before {al be ga d : K} (hd : 0 ≤ d) :
    Wardrop (diamond 4) (slope al) (fixed be ga) 0 3 d (fun _ => d / 2)
      (entries [0, al * (d / 2), be, be + al * (d / 2)]) := by
  have v := diamond_div4 (fun _ => d / 2)
  refine ⟨below4 ?_ ?_ ?_ ?_, fun _ _ => by grind, below4 ?_ ?_ ?_ ?_, below4 ?_ ?_ ?_ ?_⟩ <;>
    simp [demand, delta, diamond, delay, slope, fixed, entries] at * <;> grind

/-- Light traffic: everybody takes the shortcut. -/
theorem diamond_light {al be ga d : K} (hd : 0 ≤ d) (h : al * d ≤ be - ga) :
    Wardrop (diamond 5) (slope al) (fixed be ga) 0 3 d (entries [d, 0, 0, d, d])
      (entries [0, al * d, al * d + ga, 2 * (al * d) + ga]) := by
  have v := diamond_div5 (entries [d, 0, 0, d, d])
  refine ⟨below4 ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_⟩ <;>
    simp [demand, delta, diamond, delay, slope, fixed, entries] at * <;> grind

/-- Medium traffic: all three routes are used. -/
theorem diamond_medium {al be ga d : K} (ha : 0 < al) (h : be - ga ≤ al * d) (h' : al * d ≤ 2 * (be - ga)) :
    Wardrop (diamond 5) (slope al) (fixed be ga) 0 3 d
      (entries [(be - ga) / al, d - (be - ga) / al, d - (be - ga) / al, (be - ga) / al, 2 * ((be - ga) / al) - d])
      (entries [0, be - ga, be, 2 * be - ga]) := by
  have e : al * ((be - ga) / al) = be - ga := mul_div_self ha
  have x1 : (be - ga) / al ≤ d := (div_le_iff ha).2 h
  have x2 : d / 2 ≤ (be - ga) / al := (le_div_iff ha).2 (by grind)
  generalize (be - ga) / al = x at *
  have x3 : 0 ≤ x := by
    rcases lt_or_le x 0 with k | k
    · have := mul_pos ha (show 0 < -x by grind); grind
    · exact k
  have v := diamond_div5 (entries [x, d - x, d - x, x, 2 * x - d])
  refine ⟨below4 ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_⟩ <;>
    simp [demand, delta, diamond, delay, slope, fixed, entries] at * <;> grind

/-- Heavy traffic: the shortcut is idle. -/
theorem diamond_heavy {al be ga d : K} (hd : 0 ≤ d) (h : 2 * (be - ga) ≤ al * d) :
    Wardrop (diamond 5) (slope al) (fixed be ga) 0 3 d (entries [d / 2, d / 2, d / 2, d / 2, 0])
      (entries [0, al * (d / 2), be, be + al * (d / 2)]) := by
  have v := diamond_div5 (entries [d / 2, d / 2, d / 2, d / 2, 0])
  refine ⟨below4 ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_, below5 ?_ ?_ ?_ ?_ ?_⟩ <;>
    simp [demand, delta, diamond, delay, slope, fixed, entries] at * <;> grind

/-- **Exact paradox window.** For every slope `al > 0`, fixed delays `be`, `ga` and demand `d > 0`, opening the
shortcut raises the equilibrium time if and only if `(2/3)(be - ga) < al d < 2 (be - ga)`. -/
theorem braess_window {al be ga d : K} (ha : 0 < al) (hd : 0 < d) {f w f' w' : Nat → K}
    (W : Wardrop (diamond 4) (slope al) (fixed be ga) 0 3 d f w)
    (W' : Wardrop (diamond 5) (slope al) (fixed be ga) 0 3 d f' w') :
    w 3 - w 0 < w' 3 - w' 0 ↔ 2 * (be - ga) < 3 * (al * d) ∧ al * d < 2 * (be - ga) := by
  have hs : ∀ e, 0 ≤ slope al e := fun e => by
    unfold slope
    match e with
    | 0 | 1 | 2 | 3 | 4 => simp <;> grind
    | e + 5 => simp
  have u := (wardrop_unique (diamond_ok (by omega)) (by decide) (by decide) (fun e _ => hs e) hd W
    (diamond_before (Std.le_of_lt hd))).2
  have adp := mul_pos ha hd
  rcases Std.le_total (a := al * d) (b := be - ga) with r | r
  · have u' := (wardrop_unique (diamond_ok (by omega)) (by decide) (by decide) (fun e _ => hs e) hd W'
      (diamond_light (Std.le_of_lt hd) r)).2
    simp [entries] at u u'; grind
  · rcases Std.le_total (a := al * d) (b := 2 * (be - ga)) with q | q
    · have u' := (wardrop_unique (diamond_ok (by omega)) (by decide) (by decide) (fun e _ => hs e) hd W'
        (diamond_medium ha r q)).2
      simp [entries] at u u'; grind
    · have u' := (wardrop_unique (diamond_ok (by omega)) (by decide) (by decide) (fun e _ => hs e) hd W'
        (diamond_heavy (Std.le_of_lt hd) q)).2
      simp [entries] at u u'; grind

/-- **Braess's example.** One unit of traffic, slope 1, fixed delay 1, free shortcut: the equilibrium time is
`3/2` before and `2` after, whatever equilibrium is chosen. Every used route takes the full time and no route
is faster, so the loss falls on every traveller. The ratio `4/3` meets `braess_ceiling`. -/
theorem braess_example {f w f' w' : Nat → K} (W : Wardrop (diamond 4) (slope 1) (fixed 1 0) 0 3 1 f w)
    (W' : Wardrop (diamond 5) (slope 1) (fixed 1 0) 0 3 1 f' w') :
    w 3 - w 0 = 3 / 2 ∧ w' 3 - w' 0 = 2
      ∧ (∀ l, Walk (diamond 5) 0 3 l → 2 ≤ walkTime (slope 1) (fixed 1 0) f' l)
      ∧ ∀ l, Walk (diamond 4) 0 3 l → (∀ e, e ∈ l → 0 < f e) → walkTime (slope 1) (fixed 1 0) f l = 3 / 2 := by
  have hs : ∀ e, (0 : K) ≤ slope 1 e := fun e => by
    unfold slope
    match e with
    | 0 | 1 | 2 | 3 | 4 => simp <;> grind
    | e + 5 => simp
  have h1 : (0 : K) < 1 := by grind
  have u := (wardrop_unique (diamond_ok (by omega)) (by decide) (by decide) (fun e _ => hs e) h1 W
    (diamond_before (Std.le_of_lt h1))).2
  have u' := (wardrop_unique (diamond_ok (by omega)) (by decide) (by decide) (fun e _ => hs e) h1 W'
    (diamond_light (Std.le_of_lt h1) (by grind))).2
  simp [entries] at u u'
  refine ⟨by grind, by grind, fun l h => ?_, fun l h q => ?_⟩
  · have := (walk_time W' h).1; grind
  · have := (walk_time W h).2 q; grind
end
end GridResilience
