import Init

namespace Transfer

/-- Homogeneous Jury conditions for A z² - P z + Q, A positive. -/
def jury (A P Q : Rat) : Prop := Q < A ∧ -(A+Q) < P ∧ P < A+Q

theorem centred_margin (b x : Rat) :
    jury (2+b) (4-2*x) (2-b) ↔ 0 < b ∧ 0 < x ∧ x < 4 := by
  unfold jury
  grind

theorem explicit_margin (b x : Rat) :
    jury 1 (2-b-x) (1-b) ↔ 0 < b ∧ 0 < x ∧ x < 4-2*b := by
  unfold jury
  grind

theorem gap_witness :
    jury (2+1) (4-2*(7/2)) (2-1) ∧ ¬ jury 1 (2-1-7/2) (1-1) ∧
    (-5/2 : Rat)^2 - (2-1-7/2)*(-5/2) + (1-1) = 0 ∧ (-5/2 : Rat) < -1 := by
  rw [centred_margin, explicit_margin]
  have h := Rat.div_mul_cancel (a := 7) (b := 2) (by grind)
  have j := Rat.div_mul_cancel (a := -5) (b := 2) (by grind)
  rw [Rat.pow_succ, Rat.pow_one]
  grind

/-- Linearised planar spin with angular half step s. -/
theorem spin_elimination (h k b u v w s t f : Rat)
    (e : v-u = h*s) (d : w-v = h*t)
    (r : (2+b)*t = (2-b)*s - 2*h*k*v + 2*h*f) :
    (2+b)*w = (4-2*h*h*k)*v - (2-b)*u + 2*h*h*f := by
  grind

theorem square_nonnegative (x : Rat) : 0 ≤ x*x := by
  by_cases h : 0 ≤ x
  · exact Rat.mul_nonneg h h
  · have hn : 0 ≤ -x := by grind
    have := Rat.mul_nonneg hn hn
    grind

theorem stretch (w c d : Rat) (hw : 1 ≤ w) (hc : 0 ≤ c) (hd : 0 ≤ d) :
    4*c*c*w ≤ (c*(w+1)+d*(w-1))*(c*(w+1)+d*(w-1)) := by
  have h := square_nonnegative ((c+d)*(w-1))
  have hm := Rat.mul_nonneg (Rat.mul_nonneg hc hd) (show 0 ≤ w-1 by grind)
  grind

/-- Clear the conjugate in (1+a)z² - (2-p-iq)z + 1-a = 0. -/
theorem clear_root (a p q u v : Rat)
    (hr : (1+a)*(u*u-v*v) - (2-p)*u - q*v + (1-a) = 0)
    (hi : 2*(1+a)*u*v - (2-p)*v + q*u = 0) :
    let w := u*u+v*v
    (2-p)*w = (1*(w+1)+a*(w-1))*u ∧
    -q*w = (a*(w+1)+1*(w-1))*v := by
  dsimp
  grind

/-- Sufficient discrete ellipse for a rational complex mode. -/
theorem discrete_damping (a p q u v : Rat) (ha : 0 < a)
    (hm : q*q < a*a*p*(4-p))
    (hr : (1+a)*(u*u-v*v) - (2-p)*u - q*v + (1-a) = 0)
    (hi : 2*(1+a)*u*v - (2-p)*v + q*u = 0) :
    u*u+v*v < 1 := by
  let w := u*u+v*v
  apply Classical.byContradiction
  intro h
  have hw : 1 ≤ w := by unfold w; grind
  obtain ⟨hx,hy⟩ := clear_root a p q u v hr hi
  have hu := Rat.mul_le_mul_of_nonneg_right (stretch w 1 a hw (by grind) (by grind))
    (square_nonnegative u)
  have hv := Rat.mul_le_mul_of_nonneg_right (stretch w a 1 hw (by grind) (by grind))
    (square_nonnegative v)
  have hx2 : (2-p)*(2-p)*w*w ≥ 4*w*(u*u) := by
    rw [show (2-p)*(2-p)*w*w = ((2-p)*w)*((2-p)*w) by grind, hx]
    unfold w at *
    grind
  have hy2 : q*q*w*w ≥ 4*a*a*w*(v*v) := by
    rw [show q*q*w*w = (-q*w)*(-q*w) by grind, hy]
    unfold w at *
    grind
  have hu2 := Rat.mul_le_mul_of_nonneg_left hx2 (square_nonnegative a)
  have hpos : 0 < w := by grind
  have hf := Rat.mul_lt_mul_of_pos_left hm (Rat.mul_pos hpos hpos)
  unfold w at *
  grind

theorem pair_torque (w r x y u v : Rat) :
    w*(x*v-y*u)+r*(u*y-v*x) = (w-r)*(x*v-y*u) := by grind

/-- Change of squared norm under a midpoint exchange across one edge. -/
theorem exchange_drift (w r h x y X Y : Rat)
    (hx : 2*(X-x) = h*w*(Y+y)) (hy : 2*(Y-y) = -h*r*(X+x)) :
    2*(X*X+Y*Y-x*x-y*y) = h*(w-r)*(X+x)*(Y+y) := by grind

theorem symmetric_exchange (w h x y X Y : Rat)
    (hx : 2*(X-x) = h*w*(Y+y)) (hy : 2*(Y-y) = -h*w*(X+x)) :
    X*X+Y*Y = x*x+y*y := by
  have := exchange_drift w w h x y X Y hx hy
  grind

theorem delay_budget (k t e : Rat) (hk : 0 < k) (h : k*t < e) :
    t < e/k := by
  apply Rat.lt_of_mul_lt_mul_left (c := k) _ (by grind)
  have := Rat.div_mul_cancel (a := e) (b := k) (by grind)
  grind

abbrev Pair := Rat × Rat
def rot (z v : Pair) : Pair := (z.1*v.1-z.2*v.2, z.2*v.1+z.1*v.2)
def step (z : Pair) (u : Rat) (v : Pair) : Pair := ((rot z v).1+u, (rot z v).2)
def response (z : Pair) : List Rat → Pair
  | [] => (0,0)
  | u::us => step z u (response z us)

theorem compose_rotation (z w v : Pair) : rot z (rot w v) = rot (rot z w) v := by
  simp only [rot, Prod.mk.injEq]
  grind

/-- Newest input first. The sum of impulses and the running state agree. -/
def impulse (z : Pair) (u : Rat) : Nat → Pair
  | 0 => (u,0)
  | n+1 => rot z (impulse z u n)
def conv (z : Pair) : Nat → List Rat → Pair
  | _, [] => (0,0)
  | n, u::us =>
    let a := impulse z u n
    let b := conv z (n+1) us
    (a.1+b.1,a.2+b.2)

theorem shift_conv (z : Pair) (us : List Rat) (n : Nat) :
    conv z (n+1) us = rot z (conv z n us) := by
  induction us generalizing n with
  | nil => simp [conv,rot]; grind
  | cons u us ih =>
    simp only [conv, impulse, ih n.succ, rot, Prod.mk.injEq]
    grind

theorem exact_local (z : Pair) (us : List Rat) : response z us = conv z 0 us := by
  induction us with
  | nil => rfl
  | cons u us ih =>
    rw [response, conv, shift_conv z us 0, ih]
    simp [step, impulse, Rat.add_comm]; grind

def geom (r : Rat) : Nat → Rat
  | 0 => 1
  | n+1 => 1+r*geom r n

theorem aligned_tail (r : Rat) (hr : r < 1) (p : Nat) :
    1/(1-r) - geom r p = r^(p+1)/(1-r) := by
  have hn : 1-r ≠ 0 := by grind
  have h := Rat.div_mul_cancel (a := 1) hn
  have he : (1-r)*geom r p = 1-r^(p+1) := by
    induction p with
    | zero => simp [geom]
    | succ n ih => rw [geom, Rat.pow_succ r (n+1)]; grind
  have h' := Rat.div_mul_cancel (a := r^(p+1)) hn
  apply Rat.le_antisymm <;> apply Rat.le_of_mul_le_mul_right (c := 1-r) _ (by grind)
  all_goals grind

def bounded (e b : Rat) : Prop := -b ≤ e ∧ e ≤ b
theorem hybrid_error (z : Pair) (us : List Rat) (f g r mass : Rat) (p : Nat)
    (hf : bounded (f-g) (mass*(r^(p+1)/(1-r)))) :
    bounded (((conv z 0 us).1+f) - ((response z us).1+g)) (mass*(r^(p+1)/(1-r))) := by
  rw [exact_local]
  unfold bounded at *
  grind

theorem join_clusters (e f m n t : Rat) (he : bounded e (m*t)) (hf : bounded f (n*t)) :
    bounded (e+f) ((m+n)*t) := by
  unfold bounded at *
  grind

/-- Per value channel. Each live block uses p+1 moments per key and two indices. -/
def storage (pairs keys p blocks : Nat) := 2*pairs + blocks*(2+keys*(p+1))

theorem cache_cap (pairs keys p : Nat) (levels : List Nat)
    (h : ∀ n ∈ levels, n ≤ 2) :
    storage pairs keys p levels.sum ≤ 2*pairs + 2*levels.length*(2+keys*(p+1)) := by
  have hs : levels.sum ≤ 2*levels.length := by
    induction levels with
    | nil => simp
    | cons a l ih =>
      have := h a (by simp)
      have := ih (by intro n hn; exact h n (by simp [hn]))
      simp only [List.sum_cons,List.length_cons]
      omega
  exact Nat.add_le_add_left (Nat.mul_le_mul_right _ hs) _

/-- One job per coordinate. A slow job costs a+d ticks. -/
def spike (M a d i k : Nat) := a + if k % M = i then d else 0
def wave (T : Nat → Nat → Nat) : Nat → Nat → Nat
  | 0,0 => T 0 0
  | i+1,0 => wave T i 0 + T (i+1) 0
  | 0,k+1 => wave T 0 k + T 0 (k+1)
  | i+1,k+1 => max (wave T i (k+1)) (wave T (i+1) k) + T (i+1) (k+1)

def tickets (M i k : Nat) := i+k/M + if i ≤ k%M then 1 else 0

theorem horizontal (M i k : Nat) (hm : 0 < M) :
    tickets M i k + (if (k+1)%M = i then 1 else 0) ≤ tickets M i (k+1) := by
  have h := Nat.div_add_mod k M
  have h' := Nat.div_add_mod (k+1) M
  have l := Nat.mod_lt k hm
  have l' := Nat.mod_lt (k+1) hm
  have hle := Nat.div_le_div_right (c := M) (show k ≤ k+1 by omega)
  have hcases : (k+1)/M = k/M ∨ (k+1)%M = 0 := by
    by_cases he : (k+1)/M = k/M
    · exact Or.inl he
    have := Nat.mul_le_mul_left M (show k/M+1 ≤ (k+1)/M by omega)
    rw [Nat.mul_add,Nat.mul_one] at this
    omega
  unfold tickets
  rcases hcases with e | e
  · rw [e] at h'
    split <;> split <;> split <;> omega
  · have neq : (k+1)/M ≠ k/M := by intro he; rw [he] at h'; omega
    split <;> split <;> split <;> omega

theorem vertical (M i k : Nat) :
    tickets M i k + (if k%M = i+1 then 1 else 0) ≤ tickets M (i+1) k := by
  unfold tickets
  split <;> split <;> split <;> omega

def limit (M a d i k : Nat) := (i+k+1)*a + tickets M i k*d

theorem extend_wave (M a d i k j l : Nat) (hn : i+k+1 = j+l)
    (hc : tickets M i k + (if l%M = j then 1 else 0) ≤ tickets M j l) :
    limit M a d i k + spike M a d j l ≤ limit M a d j l := by
  have h := Nat.mul_le_mul_right d hc
  rw [Nat.add_mul] at h
  unfold limit spike
  rw [hn,Nat.succ_mul]
  split <;> rename_i he
  · simp [he] at h
    omega
  · simp [he] at h
    omega

theorem wave_bound (M a d i k : Nat) (hm : 0 < M) :
    wave (spike M a d) i k ≤ limit M a d i k := by
  induction i, k using wave.induct with
  | case1 => simp [wave,spike,limit,tickets]
  | case2 i ih =>
    have := extend_wave M a d i 0 (i+1) 0 (by omega) (vertical M i 0)
    rw [wave]; simp only [Nat.succ_eq_add_one] at *
    omega
  | case3 k ih =>
    have := extend_wave M a d 0 k 0 (k+1) (by omega) (horizontal M 0 k hm)
    rw [wave]; simp only [Nat.succ_eq_add_one] at *
    omega
  | case4 i k ih jh =>
    have := extend_wave M a d i (k+1) (i+1) (k+1) (by omega) (vertical M i (k+1))
    have := extend_wave M a d (i+1) k (i+1) (k+1) (by omega) (horizontal M (i+1) k hm)
    rw [wave]; simp only [Nat.succ_eq_add_one] at *
    omega

def diag (M k : Nat) := k + k%M

theorem distinct_slow (M k l : Nat) (odd : M%2 = 1) (hlt : k < l) :
    diag M k ≠ diag M l := by
  intro h
  unfold diag at h
  have hm : 0 < M := by omega
  have r := Nat.mod_lt k hm
  have s := Nat.mod_lt l hm
  have hk := Nat.div_add_mod k M
  have hl := Nat.div_add_mod l M
  have neq : k/M < l/M := by
    have hle := Nat.div_le_div_right (c := M) (Nat.le_of_lt hlt)
    by_cases e : k/M = l/M
    · rw [e] at hk
      omega
    omega
  have e : l/M = k/M+1 := by
    by_cases he : l/M = k/M+1
    · exact he
    have := Nat.mul_le_mul_left M (show k/M+2 ≤ l/M by omega)
    rw [Nat.add_comm (k/M),Nat.mul_add,Nat.mul_comm M 2] at this
    omega
  rw [e,Nat.mul_add,Nat.mul_one] at hl
  omega

/-- Barrier = base cost for all diagonals plus the premium on each slow diagonal. -/
def slowCycles (M N : Nat) := (List.range (N+M-1)).filter
  (fun m => (List.range N).any (fun k => diag M k == m))
def barrier (M N a d : Nat) := (N+M-1)*a + (slowCycles M N).length*d

theorem barrier_floor (M N a d : Nat) (odd : M%2 = 1) :
    (N+M-1)*a + N*d ≤ barrier M N a d := by
  have h : ((List.range N).map (diag M)).Nodup := by
    unfold List.Nodup
    rw [List.pairwise_map]
    exact List.pairwise_lt_range.imp (fun {k l} hlt => distinct_slow M k l odd hlt)
  have sub : (List.range N).map (diag M) ⊆ slowCycles M N := by
    intro m hm
    obtain ⟨k,hk,rfl⟩ := List.mem_map.mp hm
    have := Nat.mod_lt k (show 0 < M by omega)
    apply List.mem_filter.mpr
    refine ⟨List.mem_range.mpr ?_, List.any_eq_true.mpr ⟨k,hk,by simp⟩⟩
    have := List.mem_range.mp hk
    unfold diag
    omega
  have hl := h.length_le_of_subset sub
  rw [List.length_map,List.length_range] at hl
  exact Nat.add_le_add_left (Nat.mul_le_mul_right _ hl) _

theorem rotating_delay_gap (M q a b : Nat) (odd : M%2 = 1) (hq : 1 ≤ q) (_hab : a ≤ b) :
    wave (spike M a (b-a)) (M-1) (M*q-1) + (b-a)*((M-1)*q-M) ≤
      barrier M (M*q) a (b-a) := by
  have hm : 0 < M := by omega
  have hn := Nat.mul_pos hm (show 0 < q by omega)
  have hw := wave_bound M a (b-a) (M-1) (M*q-1) hm
  have hf := barrier_floor M (M*q) a (b-a) odd
  have hd : (M*q-1)/M < q := Nat.div_lt_of_lt_mul (by omega)
  have ht : tickets M (M-1) (M*q-1) ≤ M-1+q := by
    unfold tickets
    split <;> omega
  have hcount : tickets M (M-1) (M*q-1) + ((M-1)*q-M) ≤ M*q := by
    rw [Nat.sub_mul, Nat.one_mul]
    have := Nat.mul_le_mul_left M hq
    rw [Nat.mul_one] at this
    have hmul := Nat.mul_le_mul_right q (show 1 ≤ M by omega)
    rw [Nat.one_mul] at hmul
    have hprod := Nat.mul_le_mul_left (M-1) hq
    rw [Nat.mul_one, Nat.sub_mul, Nat.one_mul] at hprod
    omega
  have := Nat.mul_le_mul_right (b-a) hcount
  rw [Nat.add_mul] at this
  unfold limit at hw
  rw [show M-1+(M*q-1)+1 = M*q+M-1 by omega] at hw
  rw [Nat.mul_comm (b-a)]
  omega

/-- Dynamic credit is 1+C i k. Reserve at start and release on downstream finish. -/
def finish (T C : Nat → Nat → Nat) (M i k : Nat) : Nat :=
  let up := if i > 0 then finish T C M (i-1) k else 0
  let prev := if k > 0 then finish T C M i (k-1) else 0
  let reuse := if i+1 < M ∧ C i k < k then finish T C M (i+1) (k-(C i k+1)) else 0
  max (max up prev) reuse + T i k
termination_by (k,i)
decreasing_by all_goals decreasing_tactic

def predJob (C : Nat → Nat → Nat) (M i k j l : Nat) : Prop :=
  (i > 0 ∧ j = i-1 ∧ l = k) ∨ (k > 0 ∧ j = i ∧ l = k-1) ∨
  (i+1 < M ∧ C i k < k ∧ j = i+1 ∧ l = k-(C i k+1))

theorem rank_decreases (C : Nat → Nat → Nat) (M i k j l : Nat)
    (hi : i < M) (h : predJob C M i k j l) : l*M+j < k*M+i := by
  have aux : l < k → l*M+j < k*M+i ∨ M ≤ j := by
    intro e
    have := Nat.mul_le_mul_right M (show l+1 ≤ k by omega)
    rw [Nat.succ_mul] at this
    omega
  unfold predJob at h
  rcases h with ⟨_,rfl,rfl⟩ | ⟨_,rfl,rfl⟩ | ⟨_,_,rfl,rfl⟩
  · omega
  · have := aux (by omega); omega
  · have := aux (by omega); omega

/-- A nonempty set of pending jobs has a job with no pending dependency. -/
theorem deadlock_free (C : Nat → Nat → Nat) (M : Nat) (P : Nat → Nat → Prop)
    (someJob : ∃ i k, i < M ∧ P i k) :
    ∃ i k, i < M ∧ P i k ∧ ∀ j l, predJob C M i k j l → ¬ P j l := by
  obtain ⟨i,k,hi,hp⟩ := someJob
  suffices ∀ n, ∀ x y, y*M+x = n → x < M → P x y →
      ∃ u v, u < M ∧ P u v ∧ ∀ j l, predJob C M u v j l → ¬ P j l from
    this _ i k rfl hi hp
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro x y he hx hy
    by_cases h : ∃ j l, predJob C M x y j l ∧ P j l
    · obtain ⟨j,l,hj,hl⟩ := h
      have := rank_decreases C M x y j l hx hj
      apply ih (l*M+j) (by omega) j l rfl _ hl
      unfold predJob at hj
      omega
    · exact ⟨x,y,hx,hy,fun j l a b => h ⟨j,l,a,b⟩⟩

theorem precedence (T C : Nat → Nat → Nat) (M i k j l : Nat)
    (hp : predJob C M i k j l) :
    finish T C M j l + T i k ≤ finish T C M i k := by
  conv => rhs; rw [finish]
  unfold predJob at hp
  rcases hp with ⟨h,rfl,rfl⟩ | ⟨h,rfl,rfl⟩ | ⟨h,g,rfl,rfl⟩
  · simp only [ite_eq_left h]; omega
  · simp only [ite_eq_left h]; omega
  · simp only [ite_eq_left (And.intro h g)]; omega

/-- After reserving space for job k let r be the length of the completed downstream prefix. -/
theorem buffer_cap (T C : Nat → Nat → Nat) (M i k r cap t : Nat)
    (link : i+1 < M) (hc : C i k+1 ≤ cap)
    (started : finish T C M i k ≤ t+T i k)
    (completed : ∀ l, finish T C M (i+1) l ≤ t → l < r) :
    k+1-r ≤ C i k+1 ∧ k+1-r ≤ cap := by
  by_cases h : C i k < k
  · have hpre := precedence T C M i k (i+1) (k-(C i k+1)) (Or.inr (Or.inr ⟨link,h,rfl,rfl⟩))
    have := completed (k-(C i k+1)) (by omega)
    omega
  · omega

def energy (p x y : Rat) := (x-y)*(x-y)+p*x*y

theorem mode_energy_drift (a p q x y X Y u v : Rat)
    (hx : (1+a)*X = (2-p)*x + q*y - (1-a)*u)
    (hy : (1+a)*Y = (2-p)*y - q*x - (1-a)*v) :
    energy p X x + energy p Y y - energy p x u - energy p y v =
      q*((X-u)*y-(Y-v)*x) - a*((X-u)*(X-u)+(Y-v)*(Y-v)) := by
  unfold energy
  grind

theorem signed_gap (M q a b : Nat) (odd : M%2 = 1) (hq : 1 ≤ q) (hab : a ≤ b) :
    ((b : Int)-a)*(((M : Int)-1)*q-M) ≤
    (barrier M (M*q) a (b-a) : Int) - wave (spike M a (b-a)) (M-1) (M*q-1) := by
  have hs := rotating_delay_gap M q a b odd hq hab
  have hm : 1 ≤ M := by omega
  have h : (((M : Int)-1)*q-M) ≤ (((M-1)*q-M : Nat) : Int) := by
    rw [show (M : Int)-1 = ↑(M-1 : Nat) by omega, ← Int.natCast_mul]
    omega
  have hmul := Int.mul_le_mul_of_nonneg_left h (show 0 ≤ (b : Int)-a by omega)
  apply Int.le_trans hmul
  rw [← Int.ofNat_sub hab, ← Int.natCast_mul]
  omega


theorem power_mono (x r : Rat) (hx : 0 ≤ x) (h : x ≤ r) (n : Nat) :
    x^n ≤ r^n := by
  induction n with
  | zero => simp [Rat.pow_zero]
  | succ k ih =>
    rw [Rat.pow_succ, Rat.pow_succ]
    exact Rat.le_trans (Rat.mul_le_mul_of_nonneg_right ih hx)
      (Rat.mul_le_mul_of_nonneg_left h (Rat.pow_nonneg (Rat.le_trans hx h)))

theorem tail_mono (x r : Rat) (hx : 0 ≤ x) (h : x ≤ r) (hr : r < 1) (n : Nat) :
    0 ≤ x^n/(1-x) ∧ x^n/(1-x) ≤ r^n/(1-r) := by
  have cx := Rat.div_mul_cancel (a := x^n) (b := 1-x) (by grind)
  have cr := Rat.div_mul_cancel (a := r^n) (b := 1-r) (by grind)
  have h0 : 0 ≤ x^n/(1-x) := by
    apply Rat.le_of_mul_le_mul_right (c := 1-x) _ (by grind)
    rw [cx,Rat.zero_mul]
    exact Rat.pow_nonneg hx
  refine ⟨h0, ?_⟩
  apply Rat.le_of_mul_le_mul_right (c := 1-r) _ (by grind)
  rw [cr]
  exact Rat.le_trans (Rat.mul_le_mul_of_nonneg_left (show 1-r ≤ 1-x by grind) h0)
    (by rw [cx]; exact power_mono x r hx h n)

/-- A source has normalised offset x, signed weight m/R and magnitude bound b/R. -/
structure Source where
  x : Rat
  weight : Rat
  budget : Rat

def valid (r : Rat) (s : Source) := 0 ≤ s.x ∧ s.x ≤ r ∧ bounded s.weight s.budget
def field (f : Rat → Rat) (ss : List Source) := (ss.map (fun s => s.weight*f s.x)).sum
def mass (ss : List Source) := (ss.map Source.budget).sum

theorem cluster_error (ss : List Source) (p : Nat) (r : Rat) (hr : r < 1)
    (ok : ∀ s ∈ ss, valid r s) :
    bounded (field (fun x => 1/(1-x)) ss - field (fun x => geom x p) ss)
      (mass ss * (r^(p+1)/(1-r))) := by
  induction ss with
  | nil => simp [field,mass,bounded]; grind
  | cons s ss ih =>
    obtain ⟨hx,hl,hw⟩ := ok s (by simp)
    obtain ⟨hn,ht⟩ := tail_mono s.x r hx hl hr (p+1)
    have hb : 0 ≤ s.budget := by unfold bounded at hw; grind
    have t := Rat.mul_le_mul_of_nonneg_left ht hb
    have l := Rat.mul_le_mul_of_nonneg_right hw.1 hn
    have u := Rat.mul_le_mul_of_nonneg_right hw.2 hn
    have e := aligned_tail s.x (by grind) p
    have he : bounded (s.weight*(1/(1-s.x))-s.weight*geom s.x p)
        (s.budget*(r^(p+1)/(1-r))) := by
      rw [show s.weight*(1/(1-s.x))-s.weight*geom s.x p =
        s.weight*(1/(1-s.x)-geom s.x p) by grind, e]
      unfold bounded
      grind
    have all := join_clusters _ _ _ _ _ he (ih (by intro s hs; exact ok s (by simp [hs])))
    simp only [field,mass,List.map_cons,List.sum_cons,bounded] at all ⊢
    grind

theorem hybrid_composition (z : Pair) (us : List Rat) (ss : List Source)
    (p : Nat) (r : Rat) (hr : r < 1) (ok : ∀ s ∈ ss, valid r s) :
    bounded (((conv z 0 us).1 + field (fun x => 1/(1-x)) ss) -
      ((response z us).1 + field (fun x => geom x p) ss))
      (mass ss*(r^(p+1)/(1-r))) :=
  hybrid_error z us _ _ r _ p (cluster_error ss p r hr ok)


/-- If at least two credits are granted at each link, a barrier clock
that covers each diagonal also bounds all wavefront finish times. -/
theorem two_credits (T C : Nat → Nat → Nat) (M : Nat) (clock : Nat → Nat)
    (mono : ∀ x y, x ≤ y → clock x ≤ clock y)
    (cover : ∀ i k, i < M → clock (i+k) + T i k ≤ clock (i+k+1))
    (credits : ∀ i k, i+1 < M → 1 ≤ C i k)
    (i k : Nat) (hi : i < M) :
    finish T C M i k ≤ clock (i+k+1) := by
  suffices ∀ n x y, y*M+x = n → x < M → finish T C M x y ≤ clock (x+y+1) from
    this _ i k rfl hi
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro x y he hx
    have prior (j l : Nat) (hp : predJob C M x y j l) :
        finish T C M j l ≤ clock (x+y) := by
      have rank := rank_decreases C M x y j l hx hp
      have hc := credits x y
      unfold predJob at hp
      have hb : j+l+1 ≤ x+y := by
        rcases hp with h | h | h
        · omega
        · omega
        · have := hc h.1
          omega
      exact Nat.le_trans (ih (l*M+j) (by omega) j l rfl (by omega)) (mono _ _ hb)
    rw [finish]
    apply Nat.le_trans _ (cover x y hx)
    apply Nat.add_le_add_right
    apply Nat.max_le.mpr
    constructor
    · apply Nat.max_le.mpr
      constructor
      · split
        · exact prior _ _ (Or.inl ⟨by omega,rfl,rfl⟩)
        · omega
      · split
        · exact prior _ _ (Or.inr (Or.inl ⟨by omega,rfl,rfl⟩))
        · omega
    · split
      · rename_i h
        exact prior _ _ (Or.inr (Or.inr ⟨h.1,h.2,rfl,rfl⟩))
      · omega

end Transfer
