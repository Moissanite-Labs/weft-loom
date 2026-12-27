import Init

open Lean.Grind Std
open Lean.Grind.OrderedRing
namespace Transfer
set_option maxHeartbeats 2000000
variable {R : Type} [Field R] [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R]

def energy (x y : R) := 3*x^2+2*x*y+y^2

theorem energy_positive (x y : R) (nz : x ≠ 0 ∨ y ≠ 0) : 0 < energy x y := by
  have e : energy x y = 2*x^2 + (x+y)^2 := by unfold energy; grind
  have h := sq_nonneg (a := x+y)
  by_cases hx : x = 0
  · have hy := sq_pos (a := y) (by grind)
    grind
  · have := sq_pos hx
    grind

theorem alternating_error (x y s : R) :
    let u := s*(3*x/2+y)
    let v := s*y/2
    16*energy (s*u/2) (s*(3*v/2-u)) = 9*s^4*energy x y := by
  dsimp [energy]
  grind

theorem expansive_axes :
    (1:Rat) < 3/2 ∧ (9:Rat)/16 < 1 ∧
    ((3:Rat)/2+0, (0:Rat)/2) = (3/2,0) ∧
    ((0:Rat)/2, 3*(1:Rat)/2-0) = (0,3/2) := by decide +kernel

theorem different_orders (x y : R) :
    let ab := (3*(x/2)/2+(3*y/2-x), (3*y/2-x)/2)
    let ba := ((3*x/2+y)/2, 3*(y/2)/2-(3*x/2+y))
    ab.1 - ba.1 = y-x ∧ ab.2 - ba.2 = x+y := by
  dsimp
  grind

theorem commuting_diagonals (x y : R) :
    (2*(x/4), (2*y)/4) = (x/2,y/2) ∧
    ((2*x)/4, 2*(y/4)) = (x/2,y/2) := by
  simp only [Prod.mk.injEq]
  grind

theorem static_mixture_floor (t : R) :
    let det := (3/2-t)*(1/2+t)+t*(1-t)
    let trace := (3/2-t)+(1/2+t)
    1-trace+det ≤ 0 ∨ 1 ≤ det := by
  dsimp; grind

theorem static_inverse (x y l : R) (hl : l ≠ 0) :
    x-l*(x-y)/l = y := by grind

theorem step_cycle (l : R) (lo : 0 < l) (hi : l ≤ 1) :
    -1 < (1-3*l)*(1-l) ∧ (1-3*l)*(1-l) < 1 := by
  have := sq_nonneg (a := 3*l-2)
  have := mul_pos lo (show 0 < 4-3*l by grind)
  grind

theorem static_rate_floor (a l : R) (lo : 0 < l) :
    1-l ≤ (1+l)*(1-a*l) ∨ 1-l ≤ (1+l)*(a-1) := by
  by_cases h : (1+l)*a ≤ 2
  · have := mul_le_mul_of_nonneg_left h (show 0 ≤ l by grind)
    left; grind
  · right; grind

omit [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R] in
theorem focus_trace (r k : R) :
    (r*(2+k))*(r*(2-k))-2*r^2 = 2*r^2-(r*k)^2 := by grind

theorem focus_window (r k : R) (hr : 0 < r) (hu : r < 1) (hk : 0 < k) :
    (1-r*(2+k)+r^2 ≤ 0 ∧ 0 < 1-(2*r^2-(r*k)^2)+r^4 ∧
      0 < 1+(2*r^2-(r*k)^2)+r^4 ∧ r^4 < 1) ↔
    ((1-r)^2 ≤ r*k ∧ r*k < 1+r^2) := by
  have h := mul_pos hr hk
  have t := sq_nonneg (a := r)
  have p := sq_pos (a := r*k) (by grind)
  have s := sq_nonneg (a := 1-r^2)
  have u := mul_pos (show 0 < 1-r by grind) (show 0 < 1+r by grind)
  have v := mul_pos (show 0 < 1-r^2 by grind) (show 0 < 1+r^2 by grind)
  have z := mul_pos_iff (a := 1+r^2-r*k) (b := 1+r^2+r*k)
  grind

def norm2 (x y : R) := x^2+y^2
def num (h a m : R) := norm2 (2+h*a) (h*m)
def den (h a m : R) := norm2 (2-h*a) (h*m)

-- Left modal coordinate v - (b+i n) z for a root pair a+i m, b+i n.
-- Use endpoint sums, so the midpoint equations need no division.
theorem modal_equations (k g d w a m b n h x y u v X Y U V : R)
    (re : a+b = -d) (im : m+n = -g)
    (prodRe : a*b-m*n = -k) (prodIm : a*n+b*m = -(d*w))
    (dx : 2*X = h*u) (dy : 2*Y = h*v)
    (du : 2*U = h*(k*x-d*w*y-d*u+g*v))
    (dv : 2*V = h*(k*y+d*w*x-d*v-g*u)) :
    2*(U-b*X+n*Y) = h*(a*(u-b*x+n*y)-m*(v-b*y-n*x)) ∧
    2*(V-b*Y-n*X) = h*(a*(v-b*y-n*x)+m*(u-b*x+n*y)) := by
  have fk : k = -(a*b-m*n) := by grind
  have fw : d*w = -(a*n+b*m) := by grind
  have fg : g = -(m+n) := by grind
  have fd : d = -(a+b) := by grind
  rw [fk,fw,fg,fd] at du dv
  clear re im prodRe prodIm fk fw fg fd
  grind

omit [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R] in
theorem norm_product (x y u v : R) :
    norm2 (x*u-y*v) (x*v+y*u) = norm2 x y * norm2 u v := by
  unfold norm2
  grind

theorem modal_update (h a m x y X Y : R)
    (hx : 2*(X-x) = h*(a*(X+x)-m*(Y+y)))
    (hy : 2*(Y-y) = h*(a*(Y+y)+m*(X+x))) :
    den h a m * norm2 X Y = num h a m * norm2 x y := by
  have e : (2-h*a)*X-(-(h*m))*Y = (2+h*a)*x-h*m*y := by grind
  have f : (2-h*a)*Y+(-(h*m))*X = (2+h*a)*y+h*m*x := by grind
  have u := norm_product (2-h*a) (-(h*m)) X Y
  rw [e,f,norm_product] at u
  unfold den num norm2
  unfold norm2 at u
  grind

theorem cayley_sign (h a m : R) (hh : 0 < h) :
    (num h a m < den h a m ↔ a < 0) ∧
    (den h a m < num h a m ↔ 0 < a) := by
  have p := mul_pos_iff (a := h) (b := a)
  have q := mul_pos_iff (a := h) (b := -a)
  unfold den num norm2
  grind

theorem mode_identity (k g d w a m b n : R)
    (re : a+b = -d) (im : m+n = -g)
    (prodRe : a*b-m*n = -k) (prodIm : a*n+b*m = -(d*w)) :
    a*b*(d^2+(m-n)^2) = -(d^2*(k+g*w+w^2)) := by
  have cross : d*w = -(a*n+b*m) := by grind
  have sq : (d*w)^2 = (-(a*n+b*m))^2 := by rw [cross]
  grind

theorem turning_schur (k g d w a m b n h : R)
    (hd : 0 < d) (hh : 0 < h)
    (re : a+b = -d) (im : m+n = -g)
    (pr : a*b-m*n = -k) (pi : a*n+b*m = -(d*w)) :
    (num h a m < den h a m ∧ num h b n < den h b n) ↔
      k+g*w+w^2 < 0 := by
  rw [(cayley_sign h a m hh).1, (cayley_sign h b n hh).1]
  have id := mode_identity k g d w a m b n re im pr pi
  have d2 := sq_pos (a := d) (by grind)
  have gap := sq_nonneg (a := m-n)
  have p := mul_pos_iff (a := a*b) (b := d^2+(m-n)^2)
  have q := mul_pos_iff (a := d^2) (b := -(k+g*w+w^2))
  have t := mul_pos_iff (a := a) (b := b)
  grind

theorem stationary_expands (k g d a m b n h : R)
    (hk : 0 < k) (hd : 0 < d) (hh : 0 < h)
    (re : a+b = -d) (im : m+n = -g)
    (pr : a*b-m*n = -k) (pi : a*n+b*m = 0) :
    (den h a m < num h a m ∧ num h b n < den h b n) ∨
    (den h b n < num h b n ∧ num h a m < den h a m) := by
  rw [(cayley_sign h a m hh).2, (cayley_sign h b n hh).1,
      (cayley_sign h b n hh).2, (cayley_sign h a m hh).1]
  have id := mode_identity k g d 0 a m b n re im pr (by grind)
  have d2 := sq_pos (a := d) (by grind)
  have gap := sq_nonneg (a := m-n)
  have t := mul_pos d2 hk
  have p := mul_pos_iff (a := -(a*b)) (b := d^2+(m-n)^2)
  have q := mul_pos_iff (a := -a) (b := b)
  grind

theorem amplified_orbit (s : Nat → R) (D N : R) (hd : 0 < D) (grow : D < N)
    (pos : 0 < s 0) (step : ∀ i, D*s (i+1) = N*s i) (i : Nat) :
    s i = (N/D)^i*s 0 ∧ s i < s (i+1) := by
  have gt : 0 < N/D := by
    have inv := Field.IsOrdered.inv_pos_iff.mpr hd
    have h := mul_pos (show 0 < N by grind) inv
    grind
  have hp : ∀ j : Nat, s j = (N/D)^j*s 0 ∧ 0 < s j := by
    intro j
    induction j with
    | zero => grind
    | succ j ih =>
      have hs := step j
      have e : s (j+1) = N/D*s j := by
        clear step ih
        rw [Field.div_mul, ← hs]
        grind
      have t := mul_pos gt ih.2
      rw [e, ih.1, Semiring.pow_succ]
      grind
  have g := mul_lt_mul_of_pos_right grow (hp i).2
  have h := step i
  have t := mul_pos_iff (a := D) (b := s (i+1)-s i)
  exact ⟨(hp i).1, by grind⟩

theorem rest_excites (b n x y : R) (hb : b ≠ 0) (nz : x ≠ 0 ∨ y ≠ 0) :
    0 < norm2 (b*x-n*y) (b*y+n*x) := by
  rw [norm_product]
  apply mul_pos
  · have := sq_pos hb
    have := sq_nonneg (a := n)
    unfold norm2; grind
  · unfold norm2
    rcases nz with hx | hy
    · have := sq_pos hx
      have := sq_nonneg (a := y)
      grind
    · have := sq_pos hy
      have := sq_nonneg (a := x)
      grind

omit [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R] in
theorem base_neutral (h m : R) : num h 0 m = den h 0 m := by
  unfold num den norm2
  grind

omit [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R] in
theorem damping_window (k g w : R) :
    4*(k+g*w+w^2) = (2*w+g)^2+4*k-g^2 := by grind

theorem source_rates :
    (1:Rat)+3*(-3/2)+(-3/2)^2 < 0 ∧
    0 < (1:Rat)+3*(-1/4)+(-1/4)^2 ∧
    (1:Rat)-1/2 > 0 ∧ (3:Rat)^2 > 4*(1-1/2) := by decide +kernel

-- True simultaneous descent-ascent with decay on a centred bilinear game.
theorem decay_counterexample (x y : R) :
    16*norm2 (x+y/2) (y-x/2) = 20*norm2 x y ∧
    16*norm2 (x+y/2-x/4) (y-x/2-y/4) = 13*norm2 x y := by
  unfold norm2
  grind

theorem extragradient (x y t : R) :
    norm2 (x+t*(y-t*x)) (y-t*(x+t*y)) =
      (3/4+(t^2-1/2)^2)*norm2 x y := by
  unfold norm2
  grind

theorem eg_floor (t : R) :
    3 ≤ 4*((1-t^2)^2+t^2) ∧
    (4*((1-t^2)^2+t^2) = 3 ↔ 2*t^2 = 1) := by
  have := sq_nonneg (a := 2*t^2-1)
  by_cases h : 2*t^2-1 = 0
  · grind
  · have := sq_pos h
    grind

-- Real and imaginary residuals of z^2 - (1-2it)z - it.
def optimisticRoot (t x y : R) : Prop :=
  x^2-y^2-x-2*t*y = 0 ∧ 2*x*y-y+2*t*x-t = 0

theorem optimistic_small (t u : R) (disc : u^2 = 1-4*t^2) :
    optimisticRoot t ((1+u)/2) (-t) ∧
    2*norm2 ((1+u)/2) (-t) = 1+u := by
  unfold optimisticRoot norm2
  grind

theorem optimistic_large (t v : R) (disc : v^2 = 4*t^2-1) :
    optimisticRoot t (1/2) (-t-v/2) ∧
    2*norm2 (1/2) (-t-v/2) = 1+v^2+2*t*v := by
  unfold optimisticRoot norm2
  grind

theorem optimistic_floor (t u : R) (ht : 0 ≤ t) (hu : 0 ≤ u)
    (disc : u^2 = 1-4*t^2 ∨ u^2 = 4*t^2-1) :
    ∃ x y, optimisticRoot t x y ∧ 1 ≤ 2*norm2 x y := by
  rcases disc with h | h
  · have p := optimistic_small t u h
    exact ⟨_,_,p.1,by grind⟩
  · have p := optimistic_large t u h
    have := mul_nonneg ht hu
    have := sq_nonneg (a := u)
    exact ⟨_,_,p.1,by grind⟩

theorem optimistic_attained (x y : R) (root : optimisticRoot (1/2) x y) :
    2*norm2 x y = 1 := by
  unfold optimisticRoot at root
  have p : (2*x-1)*(2*y+1) = 0 := by grind
  have s : (2*x-1)^2 = (2*y+1)^2 := by grind
  by_cases h : 2*x-1 = 0
  · by_cases f : 2*y+1 = 0
    · unfold norm2; grind
    · have := sq_pos f; grind
  · have := sq_pos h
    have e : 2*y+1 = 0 := by grind
    grind

theorem critical_modes (x y : R) (r : x^2-y^2+2*x-2*y = 0)
    (i : 2*x*y+2*x+2*y+2 = 0) : x = -1 ∧ y = -1 := by
  have p : (x+1)*(y+1) = 0 := by grind
  have s : (x+1)^2 = (y+1)^2 := by grind
  by_cases h : x+1 = 0
  · by_cases f : y+1 = 0
    · grind
    · have := sq_pos f; grind
  · have := sq_pos h
    have e : y+1 = 0 := by grind
    grind

theorem radius_boundaries (h : R) :
    let N := num h (-1) (-1)
    let D := den h (-1) (-1)
    0 < N ∧ 0 < D ∧
    (2*N < D ↔ h^2-6*h+2 < 0) ∧
    (4*N < 3*D ↔ h^2-14*h+2 < 0) ∧
    (4*N^2 < 3*D^2 ↔ (h^2+2)^2-28*h*(h^2+2)+4*h^2 < 0) := by
  dsimp [num,den,norm2]
  have := sq_nonneg (a := h-1)
  have := sq_nonneg (a := h+1)
  grind

theorem hgd_block (x y c k t : R) (inv : t*(k^2+c^2) = 1) :
    let u := -k*x-c*y
    let v := c*x-k*y
    x-t*(-k*u+c*v) = 0 ∧ y-t*(-c*u-k*v) = 0 := by
  dsimp
  grind

def total (f : R → R) : List R → R
  | [] => 0
  | x :: xs => f x + total f xs

theorem sum_nonneg (f : R → R) (xs : List R)
    (hf : ∀ x ∈ xs, 0 ≤ f x) : 0 ≤ total f xs := by
  induction xs with
  | nil => simp [total]
  | cons x xs ih =>
    have h := hf x (by simp)
    have t := ih (by intro z hz; exact hf z (by simp [hz]))
    rw [total]
    grind

omit [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R] in
theorem total_linear (f g : R → R) (a b : R) (xs : List R) :
    total (fun x => a*f x+b*g x) xs = a*total f xs+b*total g xs := by
  induction xs with
  | nil => simp only [total]; grind
  | cons x xs ih => simp only [total, ih]; grind

omit [LE R] [LT R] [LawfulOrderLT R] [IsLinearOrder R] [OrderedRing R] in
theorem total_equal (f g : R → R) (xs : List R)
    (h : ∀ x ∈ xs, f x = g x) : total f xs = total g xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [total, total, h x (by simp), ih (by intro z hz; exact h z (by simp [hz]))]

def quad (a b c x : R) := a*x^2+b*x+c

theorem quadratic_slack (a b c m : R) (xs : List R) (ha : 0 ≤ a)
    (mean : total (fun x => x-m) xs = 0) :
    total (fun x => quad a b c x - quad a b c m) xs =
      a*total (fun x => (x-m)^2) xs ∧
    0 ≤ total (fun x => quad a b c x - quad a b c m) xs := by
  have t := total_linear (fun x => (x-m)^2) (fun x => x-m) a (2*a*m+b) xs
  have e := total_equal (fun x => quad a b c x - quad a b c m)
    (fun x => a*(x-m)^2+(2*a*m+b)*(x-m)) xs (by intro x _; unfold quad; grind)
  have p := sum_nonneg (fun x => (x-m)^2) xs (by intro x _; exact sq_nonneg)
  rw [e, t, mean]
  have := mul_nonneg ha p
  grind

-- Quadratic unit curvature, two gradient evaluations, fixed sum of rates.
theorem terminal_reversal (x : R) (hx : x ≠ 0) :
    let risk := fun (u v : R) => ((1-u)*(1-v)*x)^2/2
    risk (1/4) (3/4) < risk (1/2) (1/2) ∧
    risk 0 1 = 0 ∧ 0 < risk (1/4) (3/4) := by
  dsimp
  have := sq_pos hx
  grind

def sat (x : R) := x/(1+x)

theorem saturating_identity (x : R) (hx : 0 ≤ x) : sat x*(1+x) = x :=
  Field.div_mul_cancel (by grind)

theorem utility_tangent (x m : R) (hx : 0 ≤ x) :
    (1+x)*(x+m^2-(1+m)^2*sat x) = (x-m)^2 := by
  have := saturating_identity x hx
  grind

theorem utility_uniform (m : R) (xs : List R) (hm : 0 ≤ m)
    (hx : ∀ x ∈ xs, 0 ≤ x) (mean : total (fun x => x-m) xs = 0) :
    total (fun x => sat x - sat m) xs ≤ 0 := by
  have hm' := saturating_identity m hm
  have e : ∀ x ∈ xs, 0 ≤ 1*(x-m)+(-((1+m)^2))*(sat x-sat m) := by
    intro x h
    have ht := utility_tangent x m (hx x h)
    have p := sq_nonneg (a := x-m)
    have g := mul_nonneg_iff (a := 1+x) (b := x+m^2-(1+m)^2*sat x)
    have := hx x h
    grind
  have h := sum_nonneg _ xs e
  rw [total_linear, mean] at h
  have g := sq_pos (a := 1+m) (by grind)
  have t := mul_nonneg_iff (a := -((1+m)^2)) (b := total (fun x => sat x-sat m) xs)
  grind

theorem chord_gap (x J : R) (hx : 0 ≤ x) :
    (1+x)*((1+J)*sat x-x) = x*(J-x) := by
  have := saturating_identity x hx
  grind

theorem output_bound (xs : List R) (m J : R) (hm : 0 < m) (hp : m < J)
    (caps : ∀ x ∈ xs, 0 ≤ x ∧ x ≤ J)
    (budget : total sat xs ≤ total (fun _ => sat m) xs) :
    total (fun x => x) xs ≤ total (fun _ => m*((1+J)/(1+m))) xs := by
  have e : ∀ x ∈ xs, 0 ≤ (1+J)*sat x+(-1)*x := by
    intro x h
    obtain ⟨lo,hi⟩ := caps x h
    have gap := chord_gap x J lo
    have p := mul_nonneg lo (show 0 ≤ J-x by grind)
    have g := mul_nonneg_iff (a := 1+x) (b := (1+J)*sat x-x)
    grind
  have s := sum_nonneg _ xs e
  rw [total_linear] at s
  have t := mul_le_mul_of_nonneg_left budget (show 0 ≤ 1+J by grind)
  have z : total (fun _ => m*((1+J)/(1+m))) xs = (1+J)*total (fun _ => sat m) xs := by
    have k : m*((1+J)/(1+m)) = (1+J)*sat m := by unfold sat; grind
    rw [k]
    clear s t budget e caps
    induction xs with
    | nil => simp only [total]; grind
    | cons x xs ih => simp only [total, ih]; grind
  rw [z]
  grind

theorem optimal_duty (m J : R) (hm : 0 < m) (hp : m < J) :
    let t := m*(1+J)/(J*(1+m))
    0 < t ∧ t < 1 ∧ t*sat J = sat m ∧ t*J = m*((1+J)/(1+m)) := by
  let t := m*(1+J)/(J*(1+m))
  have p : 0 < J*(1+m) := mul_pos (by grind) (by grind)
  have q : 0 < m*(1+J) := mul_pos hm (by grind)
  have f : t*(J*(1+m)) = m*(1+J) := Field.div_mul_cancel (by grind)
  have i := mul_pos_iff (a := t) (b := J*(1+m))
  have u := mul_pos_iff (a := 1-t) (b := J*(1+m))
  have v := saturating_identity m (by grind)
  have z := saturating_identity J (by grind)
  have r : t*J = m*((1+J)/(1+m)) := by
    have c : 1+m ≠ 0 := by grind
    grind
  have s : t*sat J = sat m := by
    have c : (1+m)*(1+J) ≠ 0 := by
      have := mul_pos (show 0 < 1+m by grind) (show 0 < 1+J by grind)
      grind
    grind
  exact ⟨by change 0 < t; grind, by change t < 1; grind, s, r⟩

theorem fixed_input_witness :
    (1:Rat)/3*sat 3 = 1/4 ∧ sat (1:Rat) = 1/2 ∧
    (2:Rat)/3*sat 3 = sat 1 ∧ (2:Rat)/3*3 = 2 := by decide +kernel

-- Determinant of the commutator in four coordinates per map.
def commDet (a b c d e f g h : R) :=
  (b*g-f*c)*(c*f-g*b)-(a*f+b*h-e*b-f*d)*(c*e+d*g-g*a-h*c)

theorem commutator_floor (a b c d e f g h : R)
    (ha : a*d-b*c = 1) (hb : e*h-f*g = 1) :
    let t := a*e+b*g+c*f+d*h
    ((a+d)^2-4)*(4-t^2) ≤ -4*commDet a b c d e f g h := by
  dsimp [commDet]
  have := sq_nonneg (a := 2*(e+h)-(a+d)*(a*e+b*g+c*f+d*h))
  have eq : commDet a b c d e f g h = 4*(a*d-b*c)*(e*h-f*g) - (a*d-b*c)*(e+h)^2 -
      (e*h-f*g)*(a+d)^2 + (a+d)*(e+h)*(a*e+b*g+c*f+d*h) - (a*e+b*g+c*f+d*h)^2 := by
    clear ha hb
    unfold commDet; grind
  rw [ha,hb] at eq
  unfold commDet at eq
  grind

inductive Mixture (f : R → R) : R → R → Prop
  | single (x : R) : Mixture f x (f x)
  | join {x y p q t : R} : 0 ≤ t → t ≤ 1 → Mixture f x p → Mixture f y q →
      Mixture f ((1-t)*x+t*y) ((1-t)*p+t*q)

theorem no_pulse_iff_convex (f : R → R) :
    (∀ x p, Mixture f x p → f x ≤ p) ↔
    (∀ x y t : R, 0 ≤ t → t ≤ 1 → f ((1-t)*x+t*y) ≤ (1-t)*f x+t*f y) := by
  constructor
  · intro h x y t lo hi
    exact h _ _ (.join lo hi (.single x) (.single y))
  · intro h x p hx
    induction hx with
    | single => grind
    | @join x y p q t lo hi _ _ il ir =>
      have g := h x y t lo hi
      have u := mul_le_mul_of_nonneg_left il (show 0 ≤ 1-t by grind)
      have v := mul_le_mul_of_nonneg_left ir lo
      grind

theorem threshold_limit (xs : List R) (J : R) (done : R → R)
    (caps : ∀ x ∈ xs, J*done x ≤ x) :
    J*total done xs ≤ total (fun x => x) xs := by
  induction xs with
  | nil => simp only [total]; grind
  | cons x xs ih =>
    have a := caps x (by simp)
    have b := ih (by intro z hz; exact caps z (by simp [hz]))
    rw [total,total]
    grind

attribute [local instance] Semiring.natCast
theorem mode_growth_floor (s : Nat → R) (D N : R) (hd : 0 < D) (grow : D < N)
    (pos : 0 < s 0) (step : ∀ i, D*s (i+1) = N*s i) (i : Nat) :
    D*s 0 + (i:R)*((N-D)*s 0) ≤ D*s i := by
  have m : ∀ j, s 0 ≤ s j := by
    intro j
    induction j with
    | zero => grind
    | succ j ih =>
      have g := (amplified_orbit s D N hd grow pos step j).2
      grind
  induction i with
  | zero => grind
  | succ j ih =>
    have t := mul_le_mul_of_nonneg_left (m j) (show 0 ≤ N-D by grind)
    have g := step j
    rw [Semiring.natCast_succ]
    grind

theorem position_penalty_neutral (h k g p m : R)
    (root : m^2+g*m+(k-p) = 0) :
    m^2+g*m+k = p ∧ 0 < den h 0 m ∧ num h 0 m = den h 0 m := by
  have t := sq_nonneg (a := h*m)
  unfold den num norm2
  grind

def HasRoots (R : Type) [Field R] [LE R] :=
  ∀ t : R, 0 ≤ t → ∃ u : R, 0 ≤ u ∧ u^2 = t

theorem complex_split (roots : HasRoots R) (x y : R) :
    ∃ u v, u^2-v^2 = x ∧ 2*u*v = y := by
  have hx := sq_nonneg (a := x)
  have hy := sq_nonneg (a := y)
  obtain ⟨r,hr,he⟩ := roots (x^2+y^2) (by grind)
  have q := mul_nonneg_iff (a := r-x) (b := r+x)
  obtain ⟨u,_,hu⟩ := roots ((r+x)/2) (by grind)
  obtain ⟨v,_,hv⟩ := roots ((r-x)/2) (by grind)
  have p : (2*u*v-y)*(2*u*v+y) = 0 := by grind
  by_cases h : 2*u*v = y
  · exact ⟨u,v,by grind,h⟩
  · exact ⟨u,-v,by grind,by grind⟩

theorem split_field (roots : HasRoots R) (k g d w : R) :
    ∃ a m b n, a+b = -d ∧ m+n = -g ∧ a*b-m*n = -k ∧ a*n+b*m = -(d*w) := by
  obtain ⟨u,v,hu,hv⟩ := complex_split roots (d^2-g^2+4*k) (2*d*g+4*d*w)
  exact ⟨(u-d)/2,(v-g)/2,(-u-d)/2,(-v-g)/2,by grind⟩

theorem discrete_stability_iff (roots : HasRoots R) (k g d w h : R)
    (hd : 0 < d) (hh : 0 < h) :
    (∃ a m b n, a+b = -d ∧ m+n = -g ∧ a*b-m*n = -k ∧ a*n+b*m = -(d*w) ∧
      num h a m < den h a m ∧ num h b n < den h b n) ↔ k+g*w+w^2 < 0 := by
  constructor
  · rintro ⟨a,m,b,n,e,f,p,q,l⟩
    exact (turning_schur k g d w a m b n h hd hh e f p q).mp l
  · intro hs
    obtain ⟨a,m,b,n,e,f,p,q⟩ := split_field roots k g d w
    exact ⟨a,m,b,n,e,f,p,q,(turning_schur k g d w a m b n h hd hh e f p q).mpr hs⟩

theorem stationary_mode (roots : HasRoots R) (k g d h : R)
    (hk : 0 < k) (hg : g ≠ 0) (hd : 0 < d) (hh : 0 < h) :
    ∃ a m b n, a+b = -d ∧ m+n = -g ∧ a*b-m*n = -k ∧ a*n+b*m = 0 ∧
      0 < den h a m ∧ den h a m < num h a m ∧ b < 0 := by
  have aux : ∀ a m b n : R, m+n = -g → a*n+b*m = 0 →
      den h a m < num h a m → num h b n < den h b n → 0 < den h a m ∧ b < 0 := by
    intro a m b n im pi grow shrink
    have pos := (cayley_sign h a m hh).2.mp grow
    have neg := (cayley_sign h b n hh).1.mp shrink
    have nz : m ≠ 0 := by grind
    have p := sq_pos (a := h*m) (by grind)
    have q := sq_nonneg (a := 2-h*a)
    unfold den norm2; grind
  obtain ⟨a,m,b,n,e,f,p,q⟩ := split_field roots k g d 0
  have pi : a*n+b*m = 0 := by grind
  rcases stationary_expands k g d a m b n h hk hd hh e f p pi with t|t
  · have u := aux a m b n f pi t.1 t.2
    exact ⟨a,m,b,n,e,f,p,pi,u.1,t.1,u.2⟩
  · have u := aux b n a m (by grind) (by grind) t.1 t.2
    exact ⟨b,n,a,m,by grind,by grind,by grind,by grind,u.1,t.1,u.2⟩

theorem beat_every_constant (t : R) :
    let loss := fun (a b : R) => ((1-a)*(1-b))^2 + 2*((1-2*a)*(1-2*b))^2
    loss (1/2) 1 = 0 ∧ loss (1/2) 1 < loss t t := by
  dsimp
  have p := sq_nonneg (a := (1-t)*(1-t))
  have q := sq_nonneg (a := (1-2*t)*(1-2*t))
  by_cases h : t = 1
  · subst t; grind
  · have := sq_pos (a := (1-t)*(1-t)) (by grind)
    grind

end Transfer
