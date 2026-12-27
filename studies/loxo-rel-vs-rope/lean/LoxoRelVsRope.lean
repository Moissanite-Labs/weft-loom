module

public import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
public import Mathlib.Analysis.SpecialFunctions.Log.Basic
public import Mathlib.Tactic.Linarith
public import Mathlib.Tactic.Ring
public import Mathlib.Tactic.FieldSimp
public import Mathlib.Tactic.Positivity
public import Mathlib.Tactic.NormNum

open Real

public noncomputable section
namespace Loxo

abbrev Plane := ℝ × ℝ

def dot (u v : Plane) := u.1*v.1 + u.2*v.2

def rot (w : ℝ) (p : Plane) : Plane :=
  (cos w * p.1 - sin w * p.2, sin w * p.1 + cos w * p.2)

def screw (a w m : ℝ) (p : Plane) : Plane :=
  (exp (m*a) * (rot (m*w) p).1, exp (m*a) * (rot (m*w) p).2)

theorem rope (w m n : ℝ) (q k : Plane) :
    dot (rot (m*w) q) (rot (n*w) k) = dot q (rot ((n-m)*w) k) := by
  unfold dot rot
  rw [sub_mul n m w, cos_sub, sin_sub]
  ring

theorem dual (a w m n : ℝ) (q k : Plane) :
    dot (screw a w m q) (screw (-a) w n k) =
      exp ((m-n)*a) * dot q (rot ((n-m)*w) k) := by
  rw [← rope, sub_mul, exp_sub, div_eq_mul_inv, ← exp_neg, ← mul_neg]
  unfold screw dot
  ring

theorem boundary (w m : ℝ) (p : Plane) : screw 0 w m p = rot (m*w) p := by
  simp [screw]

theorem centre (a w m n b : ℝ) (q k : Plane) :
    dot (screw a w (m-b) q) (screw (-a) w (n-b) k) =
      dot (screw a w m q) (screw (-a) w n k) := by
  rw [dual, dual, sub_sub_sub_cancel_right, sub_sub_sub_cancel_right]

theorem dualRatio (a L : ℝ) :
    exp (L*|a|) / exp (-(L*|a|)) = exp (2*L*|a|) := by
  rw [← exp_sub]
  congr 1
  ring

theorem overflow (a L M : ℝ) (h : 0 < M) :
    M < exp (L*|a|) ↔ log M < L*|a| := (log_lt_iff_lt_exp h).symm

theorem underflow (a L u : ℝ) (h : 0 < u) :
    exp (-(L*|a|)) < u ↔ -log u < L*|a| := by
  rw [← Real.lt_log_iff_exp_lt h, neg_lt]

theorem inevitable (a M : ℝ) (ha : a ≠ 0) (hM : 0 < M) :
    ∃ L : ℕ, M < exp (L*|a|) := by
  obtain ⟨L,h⟩ := exists_nat_gt (log M / |a|)
  exact ⟨L, (overflow a L M hM).mpr ((div_lt_iff₀ (abs_pos.mpr ha)).mp h)⟩

structure Event where
  t : ℝ
  z : ℝ
  xy : Plane

def eta (p q : Event) := p.t*q.t - p.z*q.z - dot p.xy q.xy

def lor (r w : ℝ) (p : Event) : Event :=
  ⟨cosh r*p.t + sinh r*p.z, sinh r*p.t + cosh r*p.z, rot w p.xy⟩

theorem relative (a w m n : ℝ) (p q : Event) :
    eta (lor (m*a) (m*w) p) (lor (n*a) (n*w) q) =
      eta p (lor ((n-m)*a) ((n-m)*w) q) := by
  unfold eta lor
  dsimp only
  rw [rope, sub_mul n m a, cosh_sub, sinh_sub]
  ring

theorem isometry (r w : ℝ) (p q : Event) :
    eta (lor r w p) (lor r w q) = eta p q := by
  simpa [lor, rot] using relative r w 1 1 p q

theorem csFails (r : ℝ) (h : 1 < cosh r) :
    ∃ p q, eta p p = 1 ∧ eta q q = 1 ∧ 1 < eta p q := by
  let p : Event := ⟨1,0,(0,0)⟩
  refine ⟨p, lor r 0 p, ?_, ?_, ?_⟩
  · simp [eta, dot, p]
  · rw [isometry]
    simp [eta, dot, p]
  · simpa [eta, dot, p, lor] using h

/-- Coefficients are stored in row order. -/
@[ext] structure Mat where
  a : ℂ
  b : ℂ
  c : ℂ
  d : ℂ

def mul (x y : Mat) : Mat :=
  ⟨x.a*y.a+x.b*y.c, x.a*y.b+x.b*y.d, x.c*y.a+x.d*y.c, x.c*y.b+x.d*y.d⟩
local infixl:70 " ⬝ " => mul

def det (x : Mat) := x.a*x.d - x.b*x.c
def adj (x : Mat) : Mat :=
  ⟨star x.a, star x.c, star x.b, star x.d⟩

theorem detMul (x y : Mat) : det (x ⬝ y) = det x * det y := by
  unfold det mul
  ring

theorem detSpin (a x : Mat) (h : det a = 1) :
    det (a ⬝ x ⬝ adj a) = det x := by
  have h' : det (adj a) = star (det a) := by
    simp [det, adj, mul_comm]
  rw [detMul, detMul, h', h, star_one, one_mul, mul_one]

open ComplexConjugate

def herm (p : Event) : Mat :=
  ⟨↑(p.t+p.z), (p.xy.1:ℂ) + p.xy.2 * Complex.I,
    (p.xy.1:ℂ) - p.xy.2 * Complex.I, ↑(p.t-p.z)⟩

theorem detHerm (p : Event) : det (herm p) = ↑(eta p p) := by
  apply Complex.ext <;> simp [det, herm, eta, dot] <;> ring

def half (a w : ℝ) : ℂ := ((a:ℂ) + w*Complex.I)/2

def diag (u v : ℂ) : Mat := ⟨u,0,0,v⟩
def spin (a w : ℝ) : Mat := diag (Complex.exp (half a w)) (Complex.exp (-half a w))

theorem spinDet (a w : ℝ) : det (spin a w) = 1 := by
  simp [det, spin, diag, ← Complex.exp_add]

theorem spinAction (a w : ℝ) (p : Event) :
    spin a w ⬝ herm p ⬝ adj (spin a w) = herm (lor a w p) := by
  have e (x y z : ℂ) :
      Complex.exp x * z * star (Complex.exp y) = Complex.exp (x + conj y) * z := by
    rw [Complex.exp_add, Complex.exp_conj, Complex.star_def]
    ring
  have two : conj (2:ℂ) = 2 := by rw [show (2:ℂ) = 1+1 by norm_num, map_add, map_one]
  have h₁ : half a w + conj (half a w) = (a:ℂ) := by simp [half, two]; ring
  have h₂ : half a w + conj (-half a w) = w * Complex.I := by simp [half, two]; ring
  have h₃ : -half a w + conj (half a w) = -(w * Complex.I) := by simp [half, two]; ring
  have h₄ : -half a w + conj (-half a w) = -(a:ℂ) := by simp [half, two]; ring
  apply Mat.ext <;>
    simp only [spin, diag, mul, adj, star_zero, zero_mul, mul_zero, zero_add, add_zero,
      e, h₁, h₂, h₃, h₄] <;>
    apply Complex.ext <;>
    simp [herm, lor, rot, Complex.exp_re, Complex.exp_im, -Complex.ofReal_cos, -Complex.ofReal_sin, cosh_eq, sinh_eq] <;> ring


/-- A representation of the quotient, pulled back to determinant-one matrices.
    No condition on the map away from this subset is used. -/
def one : Mat := diag 1 1
def neg (x : Mat) : Mat := ⟨-x.a,-x.b,-x.c,-x.d⟩
def inv (x : Mat) : Mat := ⟨x.d,-x.b,-x.c,x.a⟩
def tr (x : Mat) := x.a+x.d

structure Rep where
  f : Mat → Mat
  unit : f one = one
  descend : ∀ x, det x = 1 → f (neg x) = f x
  prod : ∀ x y, det x = 1 → det y = 1 → f (x ⬝ y) = f x ⬝ f y

@[simp] theorem leftOne (x : Mat) : one ⬝ x = x := by
  apply Mat.ext <;> simp [mul, one, diag]

@[simp] theorem rightOne (x : Mat) : x ⬝ one = x := by
  apply Mat.ext <;> simp [mul, one, diag]

theorem assoc (x y z : Mat) : x ⬝ y ⬝ z = x ⬝ (y ⬝ z) := by
  apply Mat.ext <;> simp only [mul] <;> ring

theorem rightInv (x : Mat) (h : det x = 1) : x ⬝ inv x = one := by
  unfold det at h
  apply Mat.ext <;> simp only [mul, inv, one, diag]
  · linear_combination h
  · ring
  · ring
  · linear_combination h

theorem leftInv (x : Mat) (h : det x = 1) : inv x ⬝ x = one := by
  unfold det at h
  apply Mat.ext <;> simp only [mul, inv, one, diag]
  · linear_combination h
  · ring
  · ring
  · linear_combination h

theorem invDet (x : Mat) (h : det x = 1) : det (inv x) = 1 := by
  simpa [det, inv, mul_comm] using h

theorem trSwap (x y : Mat) : tr (x ⬝ y) = tr (y ⬝ x) := by
  unfold tr mul
  ring

theorem Rep.similar (r : Rep) (x y p : Mat) (hx : det x = 1) (hy : det y = 1)
    (hp : det p = 1) (e : p ⬝ x = y ⬝ p) :
    r.f y = r.f p ⬝ r.f x ⬝ r.f (inv p) ∧ tr (r.f x) = tr (r.f y) := by
  have he : r.f y = r.f p ⬝ r.f x ⬝ r.f (inv p) := by
    rw [← r.prod p x hp hx, e, r.prod y p hy hp, assoc, ← r.prod p _ hp (invDet p hp),
        rightInv p hp, r.unit, rightOne]
  refine ⟨he, ?_⟩
  rw [he, trSwap, ← assoc, ← r.prod _ p (invDet p hp) hp, leftInv p hp, r.unit, leftOne]

/-- A non-scalar involution in dimension two has trace zero. -/
theorem scalarOrTrace (x : Mat) (h : x ⬝ x = one) (ht : tr x ≠ 0) :
    ∀ y, y ⬝ x = x ⬝ y := by
  have b : tr x * x.b = 0 := by
    simpa only [tr, mul, one, diag, add_mul, mul_add, mul_comm] using congrArg Mat.b h
  have c : tr x * x.c = 0 := by
    simpa only [tr, mul, one, diag, add_mul, mul_add, mul_comm] using congrArg Mat.c h
  have ad : tr x * (x.a-x.d) = 0 := by
    have u := congrArg Mat.a h
    have v := congrArg Mat.d h
    simp only [mul, one, diag] at u v
    unfold tr
    linear_combination u - v
  have ha := sub_eq_zero.mp ((mul_eq_zero.mp ad).resolve_left ht)
  have hb := (mul_eq_zero.mp b).resolve_left ht
  have hc := (mul_eq_zero.mp c).resolve_left ht
  intro y
  apply Mat.ext <;> simp [mul, ha, hb, hc, mul_comm]

theorem involutions (x y p q : Mat) (h : x ⬝ x = one)
    (comm : x ⬝ y = y ⬝ x) (ty : tr x = tr y) (tz : tr x = tr (x ⬝ y))
    (ey : y = p ⬝ x ⬝ q) (pq : p ⬝ q = one) : x = one := by
  by_cases ht : tr x = 0
  · have xd : x.d = -x.a := by unfold tr at ht; linear_combination ht
    have yd : y.d = -y.a := by rw [ht] at ty; unfold tr at ty; linear_combination -ty
    have hzero : x ⬝ y = diag 0 0 := by
      have a := congrArg Mat.a comm
      have b := congrArg Mat.b comm
      have c := congrArg Mat.c comm
      rw [ht] at tz
      simp only [tr, mul, xd, yd] at a b c tz
      apply Mat.ext <;> simp only [mul, diag, xd, yd]
      · linear_combination (a - tz) / 2
      · linear_combination b / 2
      · linear_combination c / 2
      · linear_combination (-a - tz) / 2
    have zy : y = diag 0 0 := by
      calc
        y = x ⬝ (x ⬝ y) := by rw [← assoc, h, leftOne]
        _ = diag 0 0 := by rw [hzero]; apply Mat.ext <;> simp [mul, diag]
    have : p ⬝ x ⬝ q = diag 0 0 := ey.symm.trans zy
    have hp : det p * det q = 1 := by rw [← detMul, pq]; simp [det, one, diag]
    have hd := congrArg det this
    rw [detMul, detMul, mul_right_comm, hp, one_mul] at hd
    have hx := congrArg det h
    rw [detMul, hd] at hx
    norm_num [det, diag, one] at hx
  · have ey' : y = x := by
      rw [ey, scalarOrTrace x h ht p, assoc, pq, rightOne]
    rw [ey', h] at tz
    have tt : tr x = 2 := by norm_num [tr, one, diag] at tz; exact tz
    have hb := congrArg Mat.b h
    have hc := congrArg Mat.c h
    have ha := congrArg Mat.a h
    have hd := congrArg Mat.d h
    simp only [tr, mul, one, diag] at tt hb hc ha hd
    apply Mat.ext <;> simp only [one, diag]
    · linear_combination ((2+x.d-x.a)*tt+ha-hd)/4
    · linear_combination (hb - x.b*tt)/2
    · linear_combination (hc - x.c*tt)/2
    · linear_combination ((2+x.a-x.d)*tt+hd-ha)/4

open Complex (I)

def A := diag I (-I)
def B : Mat := ⟨0,1,-1,0⟩
def P : Mat := ⟨1,I/2,I,1/2⟩
def Q : Mat := ⟨1,-1/2,1,1/2⟩

theorem detA : det A = 1 := by simp [A, diag, det]
theorem detB : det B = 1 := by simp [B, det]

theorem Rep.killA (r : Rep) : r.f A = one := by
  have hp : det P = 1 := by norm_num [det, P, div_mul_eq_mul_div]
  have hq : det Q = 1 := by norm_num [det, Q]
  have i : A ⬝ A = neg one := by apply Mat.ext <;> simp [mul, A, diag, neg, one]
  have j : B ⬝ A = neg (A ⬝ B) := by apply Mat.ext <;> simp [mul, A, B, diag, neg]
  have ab : det (A ⬝ B) = 1 := by rw [detMul, detA, detB, one_mul]
  have k : P ⬝ A = B ⬝ P := by
    apply Mat.ext <;> norm_num [mul, P, A, B, diag, div_mul_eq_mul_div]
  have l : Q ⬝ A = (A ⬝ B) ⬝ Q := by
    apply Mat.ext <;> norm_num [mul, Q, A, B, diag] <;> ring
  obtain ⟨ey, ty⟩ := r.similar A B P detA detB hp k
  have tz := (r.similar A (A ⬝ B) Q detA ab hq l).2
  rw [r.prod A B detA detB] at tz
  apply involutions _ _ _ _ _ _ ty tz ey
  · rw [← r.prod P _ hp (invDet P hp), rightInv P hp, r.unit]
  · rw [← r.prod A A detA detA, i, r.descend one (by simp [det, one, diag]), r.unit]
  · rw [← r.prod A B detA detB, ← r.prod B A detB detA, j, r.descend _ ab]

def upper (z : ℂ) : Mat := ⟨1,z,0,1⟩
def lower (z : ℂ) : Mat := ⟨1,0,z,1⟩

theorem detU (z : ℂ) : det (upper z) = 1 := by simp [det, upper]
theorem detL (z : ℂ) : det (lower z) = 1 := by simp [det, lower]

theorem Rep.killShear (r : Rep) (u : ℂ → Mat) (hu : ∀ z, det (u z) = 1)
    (h : ∀ z, A ⬝ u z = u (-z) ⬝ A)
    (add : ∀ z w, u z ⬝ u w = u (z+w)) (hz : u 0 = one) (z : ℂ) : r.f (u z) = one := by
  have he : r.f (u (z/2)) = r.f (u (-(z/2))) := by
    have he' := congrArg r.f (h (z/2))
    rw [r.prod _ _ detA (hu _), r.prod _ _ (hu _) detA, r.killA, leftOne, rightOne] at he'
    exact he'
  calc
    r.f (u z) = r.f (u (z/2)) ⬝ r.f (u (z/2)) := by
      rw [← r.prod _ _ (hu _) (hu _), add, add_halves]
    _ = one := by
      conv => lhs; lhs; rw [he]
      rw [← r.prod _ _ (hu _) (hu _), add, neg_add_cancel, hz, r.unit]

theorem Rep.killU (r : Rep) : ∀ z, r.f (upper z) = one := by
  apply r.killShear upper detU
  · intro z; apply Mat.ext <;> simp [mul, A, upper, diag, mul_comm]
  · intro z w; apply Mat.ext <;> simp [mul, upper, add_comm]
  · rfl

theorem Rep.killL (r : Rep) : ∀ z, r.f (lower z) = one := by
  apply r.killShear lower detL
  · intro z; apply Mat.ext <;> simp [mul, A, lower, diag, mul_comm]
  · intro z w; apply Mat.ext <;> simp [mul, lower, add_comm]
  · rfl

theorem Rep.bigCell (r : Rep) (x : Mat) (hx : det x = 1) (hc : x.c ≠ 0) : r.f x = one := by
  have e : upper ((x.a-1)/x.c) ⬝ lower x.c ⬝ upper ((x.d-1)/x.c) = x := by
    unfold det at hx
    apply Mat.ext <;> simp only [mul, upper, lower, mul_one, one_mul, mul_zero,
      add_zero, zero_add] <;> field_simp <;> first | ring1 | linear_combination hx
  have h := detMul (upper ((x.a-1)/x.c)) (lower x.c)
  rw [detU, detL, one_mul] at h
  calc
    r.f x = r.f (upper ((x.a-1)/x.c) ⬝ lower x.c ⬝ upper ((x.d-1)/x.c)) := congrArg r.f e.symm
    _ = one := by
      rw [r.prod _ _ h (detU _), r.prod _ _ (detU _) (detL _), r.killU, r.killL,
        r.killU, leftOne, leftOne]

/-- Applies to all abstract two-dimensional complex representations of PSL(2,C). -/
theorem projectiveTrivial (r : Rep) (x : Mat) (hx : det x = 1) : r.f x = one := by
  by_cases hc : x.c = 0
  · have ha : x.a ≠ 0 := by
      intro h
      simp [det, hc, h] at hx
    have h := r.bigCell (lower 1 ⬝ x) (by rw [detMul, detL, hx, one_mul])
      (by simpa [mul, lower, hc] using ha)
    rwa [r.prod _ _ (detL _) hx, r.killL, leftOne] at h
  · exact r.bigCell x hx hc


/-- A single eigenline already excludes any invariant positive Hermitian form.
    E is its squared norm and u is a non-zero eigenvector. -/
theorem eigenObstruction {V : Type} [SMul ℂ V] (E : V → ℝ) (T : V → V)
    (u : V) (z : ℂ) (h : 0 < E u) (hs : E (z • u) = ‖z‖^2 * E u)
    (he : T u = z • u) (hz : ‖z‖ ≠ 1) : E (T u) ≠ E u := by
  rw [he, hs]
  intro e
  have h' := mul_right_cancel₀ h.ne' (e.trans (one_mul (E u)).symm)
  apply hz
  nlinarith [norm_nonneg z]

theorem spinModulus (a w : ℝ) (ha : a ≠ 0) : ‖Complex.exp (half a w)‖ ≠ 1 := by
  rw [Complex.norm_exp, Ne, Real.exp_eq_one_iff]
  simp [half, ha]

/-- Simultaneous invariance is necessary and sufficient for a relative law. -/
theorem relativeCriterion {V W : Type} (g : ℝ → V → V)
    (action : ∀ m n x, g m (g n x) = g (m+n) x) (unit : ∀ x, g 0 x = x)
    (b : V → V → W) :
    (∀ m n x y, b (g m x) (g n y) = b x (g (n-m) y)) ↔
      ∀ m x y, b (g m x) (g m y) = b x y := by
  constructor
  · intro h m x y
    simpa [unit] using h m m x y
  · intro h m n x y
    simpa [action, add_sub_cancel] using h m x (g (n-m) y)

/-- The score envelope on a causal ray and its sharp, repeated contacts. -/
def wave (a w d : ℝ) := exp (d*a) * cos (d*w)

theorem envelope (a w d : ℝ) : |wave a w d| ≤ exp (d*a) := by
  rw [wave, abs_mul, abs_of_pos (exp_pos _)]
  exact mul_le_of_le_one_right (exp_pos _).le (abs_cos_le_one _)

theorem phaseReturn (a w d : ℝ) (n : ℕ) (e : d*w = n*(2*π)) :
    wave a w d = exp (d*a) ∧ wave 0 w d = 1 := by
  simp [wave, e, cos_nat_mul_two_pi]

theorem wall (a w d : ℝ) (ha : a < 0) (hd : 0 < d) : |wave a w d| < 1 :=
  (envelope a w d).trans_lt (exp_lt_one_iff.mpr (mul_neg_of_pos_of_neg hd ha))

theorem aliasWinner (a d T : ℝ) (ha : a < 0) (hd : 0 < d) (hp : 0 < T) :
    ∃ S, T < S ∧ exp (d*a)*S < T := by
  have he : 1 < exp (-(d*a)) := one_lt_exp_iff.mpr (neg_pos.mpr (mul_neg_of_pos_of_neg hd ha))
  obtain ⟨S,h,hgap⟩ := exists_between (lt_mul_of_one_lt_left hp he)
  have hh := mul_lt_mul_of_pos_left hgap (exp_pos (d*a))
  rw [← mul_assoc, ← exp_add, add_neg_cancel, exp_zero, one_mul] at hh
  exact ⟨S,h,hh⟩

def pole (r x : ℝ) : ℂ := r * Complex.exp (x*I)

theorem poleNorm (r x : ℝ) (hr : 0 ≤ r) : ‖pole r x‖ = r := by
  simp [pole, Complex.norm_exp, abs_of_nonneg hr]

theorem transfer (r x : ℝ) (hr : 0 ≤ r) (h : r < 1) :
    HasSum (fun n : ℕ => pole r x ^ n) (1-pole r x)⁻¹ :=
  hasSum_geometric_of_norm_lt_one ((poleNorm r x hr).trans_lt h)

def power (r x : ℝ) := (1-r)^2 / ((1-r)^2 + 2*r*(1-cos x))

theorem powerLaw (r x : ℝ) (hr : 0 ≤ r) :
    (1-r)^2 * ‖(1-pole r x)⁻¹‖^2 = power r x := by
  rw [Complex.sq_norm, Complex.normSq_inv, Complex.normSq_sub,
      Complex.normSq_eq_norm_sq (pole r x), poleNorm r x hr]
  simp [pole, Complex.exp_re, -Complex.ofReal_cos, power, div_eq_mul_inv]
  ring_nf
  simp

theorem minimumPower (r x : ℝ) (hr : 0 ≤ r) (h : r < 1) :
    power r π ≤ power r x := by
  have h1 : 0 < (1-r)^2 := by positivity
  have h2 := mul_nonneg (show 0 ≤ 2*r by positivity) (sub_nonneg.mpr (cos_le_one x))
  unfold power
  rw [cos_pi]
  apply div_le_div_of_nonneg_left (sq_nonneg _) (by linarith)
  exact add_le_add_right (mul_le_mul_of_nonneg_left
    (by linarith [Real.neg_one_le_cos x]) (by positivity)) _

theorem wider (r s x : ℝ) (hr : 0 < r) (hrs : r < s) (hs : s < 1)
    (hx : cos x < 1) : power s x < power r x := by
  have h1 : 0 < 1 - r := by linarith
  have h2 : 0 < 1 - s := by linarith
  have h3 : 0 < 1 - cos x := by linarith
  have h4 : 0 < s := hr.trans hrs
  have h5 : 0 < 1 - s*r := by nlinarith
  unfold power
  rw [div_lt_div_iff₀ (by positivity) (by positivity)]
  have hh : 0 < 2*(1-cos x)*(s-r)*(1-s*r) := by
    have : 0 < s-r := by linarith
    positivity
  linarith only [hh]

/-- The additive bias is a separate parameter from the multiplier. -/
def score (a b d v : ℝ) := exp (d*a)*v + d*b

theorem scoreRope (d v : ℝ) : score 0 0 d v = v := by simp [score]
theorem scoreAlibi (b d v : ℝ) : score 0 b d v = v+d*b := by simp [score]
theorem alibiWeight (b d v : ℝ) : exp (score 0 b d v) = exp v * exp (d*b) := by
  rw [scoreAlibi, exp_add]

theorem xpos (r : ℝ) (h : 0 < r) (n : ℕ) (v : ℝ) :
    score (log r) 0 n v = r^n * v := by
  simp [score, exp_natCast_mul, exp_log h]

theorem noBias (a d : ℝ) (ha : a < 0) (hd : 0 < d) :
    ¬ ∃ b, ∀ v, score a 0 d v = score 0 b d v := by
  rintro ⟨b,h⟩
  have h₀ := h 0
  have h₁ := h 1
  simp [score] at h₀ h₁
  have hh := exp_lt_one_iff.mpr (mul_neg_of_pos_of_neg hd ha)
  have hb := h₀.resolve_left hd.ne'
  rw [hb, mul_zero, add_zero] at h₁
  exact hh.ne h₁

variable {ι : Type}

def mix (s : Finset ι) (a w c : ι → ℝ) (d : ℝ) :=
  ∑ i ∈ s, c i * wave (a i) (w i) d

theorem mixRope (s : Finset ι) (w c : ι → ℝ) (d : ℝ) :
    mix s (fun _ => 0) w c d = ∑ i ∈ s, c i * cos (d*w i) := by
  simp [mix, wave]

theorem mixBound (s : Finset ι) (a w c : ι → ℝ) (d b : ℝ) (hd : 0 ≤ d)
    (ha : ∀ i ∈ s, a i ≤ b) :
    |mix s a w c d| ≤ (∑ i ∈ s, |c i|)*exp (d*b) := by
  rw [Finset.sum_mul]
  apply (Finset.abs_sum_le_sum_abs _ _).trans
  apply Finset.sum_le_sum
  intro i hi
  rw [abs_mul]
  exact mul_le_mul_of_nonneg_left ((envelope _ _ _).trans
    (exp_le_exp.mpr (mul_le_mul_of_nonneg_left (ha i hi) hd))) (abs_nonneg _)

theorem anchor (s : Finset ι) (a w c : ι → ℝ) (d b u : ℝ) (hd : 0 ≤ d)
    (ha : ∀ i ∈ s, a i ≤ b) :
    |u * wave 0 0 d + mix s a w c d| ≥ |u| - (∑ i ∈ s, |c i|)*exp (d*b) := by
  have hh := abs_add_le (u + mix s a w c d) (-mix s a w c d)
  simp only [add_neg_cancel_right, abs_neg] at hh
  simp only [wave, mul_zero, exp_zero, cos_zero, mul_one]
  linarith [mixBound s a w c d b hd ha]

/-- Applying shift minus one pole removes a mode from a putative finite expansion. -/
theorem separate (s : Finset ι) (z : ι → ℂ) (u : ℂ)
    (hu : ∀ i ∈ s, u ≠ z i) (c : ι → ℂ) (v : ℂ)
    (e : ∀ n : ℕ, ∑ i ∈ s, c i * z i ^ n = v * u^n) : v = 0 := by
  classical
  induction s using Finset.induction_on generalizing c v with
  | empty => simpa using (e 0).symm
  | @insert j s hj ih =>
    have h := ih (fun i hi => hu i (Finset.mem_insert_of_mem hi))
      (fun i => c i * (z i - z j)) (v * (u-z j)) (by
        intro n
        have h₀ := e n
        have h₁ := e (n+1)
        rw [Finset.sum_insert hj] at h₀ h₁
        calc
          _ = (∑ i ∈ s, c i * z i^(n+1)) - (∑ i ∈ s, c i * z i^n)*z j := by
            rw [Finset.sum_mul, ← Finset.sum_sub_distrib]
            apply Finset.sum_congr rfl
            intro i _
            ring
          _ = _ := by linear_combination h₁ - z j * h₀)
    exact (mul_eq_zero.mp h).resolve_right (sub_ne_zero.mpr (hu j (by simp)))

theorem strictExtension (s : Finset ι) (z c : ι → ℂ) (r w : ℝ)
    (hr : 0 ≤ r) (h : r < 1) (hz : ∀ i ∈ s, ‖z i‖ = 1) :
    ¬ ∀ n : ℕ, ∑ i ∈ s, c i * z i^n = pole r w ^ n := by
  intro e
  have hne : ∀ i ∈ s, pole r w ≠ z i := by
    intro i hi hi'
    have eq := congrArg norm hi'
    rw [poleNorm _ _ hr, hz i hi] at eq
    exact h.ne eq
  exact one_ne_zero (separate s z _ hne c 1 (by simpa using e))

/-- Finite witnesses for an exact alias, a reversed ranking and failure of
    normalisation to respect products. -/
theorem rationalWitness :
    (3/5:ℚ)^2 + (4/5:ℚ)^2 = 1 ∧
    (5/4:ℚ)^2 - (3/4:ℚ)^2 = 1 ∧
    (1/2:ℚ)^4 * 3 < 1 ∧ (1:ℚ) < 3 ∧
    (2/(4+1):ℚ)^2 ≠ 2/(16+1) ∧ (2:ℚ)^20 > 65504 := by
  norm_num


theorem lostNeedle (a d T : ℝ) (ha : a < 0) (hd : 0 < d) (hp : 0 < T) :
    ∃ S, S < T ∧ exp (d*a)*T < S := by
  obtain ⟨S,h₁,h₂⟩ := exists_between
    (mul_lt_of_lt_one_left hp (exp_lt_one_iff.mpr (mul_neg_of_pos_of_neg hd ha)))
  exact ⟨S,h₂,h₁⟩

theorem chunkBound (a m b C : ℝ) (h : |m-b| ≤ C) :
    exp ((m-b)*a) ≤ exp (C*|a|) ∧ exp (-((m-b)*a)) ≤ exp (C*|a|) := by
  have hh : |(m-b)*a| ≤ C*|a| := by
    rw [abs_mul]
    exact mul_le_mul_of_nonneg_right h (abs_nonneg _)
  exact ⟨exp_le_exp.mpr ((le_abs_self _).trans hh),
    exp_le_exp.mpr ((neg_le_abs _).trans hh)⟩

def quarter (x : ℚ × ℚ) : ℚ × ℚ := (-x.2,x.1)
theorem periodFour (x : ℚ × ℚ) : quarter (quarter (quarter (quarter x))) = x := by
  simp [quarter]

theorem boundedNotMultiplicative :
    (2/(1+(2:ℚ)^2))^2 ≠ 2/(1+(2:ℚ)^4) := by norm_num


/-- Real chart. Four basis evaluations of an invariant bilinear form imply
    that the form vanishes. The two columns of the map are (u,v), (-v,u). -/
def bil (a b c d : ℝ) (x y : Plane) :=
  x.1*(a*y.1+b*y.2) + x.2*(c*y.1+d*y.2)

theorem chartObstruction (a b c d u v : ℝ) (h : u^2+v^2 ≠ 1)
    (ha : bil a b c d (u,v) (u,v) = a)
    (hb : bil a b c d (u,v) (-v,u) = b)
    (hc : bil a b c d (-v,u) (u,v) = c)
    (hd : bil a b c d (-v,u) (-v,u) = d) :
    a = 0 ∧ b = 0 ∧ c = 0 ∧ d = 0 := by
  have e : (u^2+v^2)^2*(a^2+b^2+c^2+d^2) =
      bil a b c d (u,v) (u,v) ^ 2 + bil a b c d (u,v) (-v,u) ^ 2 +
      bil a b c d (-v,u) (u,v) ^ 2 + bil a b c d (-v,u) (-v,u) ^ 2 := by
    simp only [bil]
    ring
  rw [ha, hb, hc, hd] at e
  have hh : (u^2+v^2)^2 ≠ 1 := by
    intro he
    apply h
    rcases sq_eq_one_iff.mp he with h₁ | h₁
    · exact h₁
    · nlinarith [sq_nonneg u, sq_nonneg v]
  have hz := (mul_eq_zero.mp (show ((u^2+v^2)^2-1)*(a^2+b^2+c^2+d^2) = 0 by
    rw [sub_mul, e, one_mul, sub_self])).resolve_left (sub_ne_zero.mpr hh)
  have sa := sq_nonneg a
  have sb := sq_nonneg b
  have sc := sq_nonneg c
  have sd := sq_nonneg d
  refine ⟨?_, ?_, ?_, ?_⟩ <;> nlinarith

/-- A fixed underdamped scalar wave mode in displacement and velocity. -/
def phase (g w : ℝ) (p : Plane) : Plane := (w*p.1, -(p.2+g*p.1))
def oscillator (g w : ℝ) (p : Plane) : Plane :=
  (p.2, -(w^2+g^2)*p.1 - 2*g*p.2)
def spiral (g w : ℝ) (x : Plane) : Plane :=
  (-g*x.1-w*x.2, w*x.1-g*x.2)

theorem modeIntertwining (g w : ℝ) (p : Plane) :
    phase g w (oscillator g w p) = spiral g w (phase g w p) := by
  apply Prod.ext <;> simp only [phase, oscillator, spiral] <;> ring

theorem recoverMode (g w : ℝ) (hw : w ≠ 0) (p : Plane) :
    ((phase g w p).1/w, -(phase g w p).2-g*(phase g w p).1/w) = p := by
  apply Prod.ext <;> simp only [phase] <;> field_simp; ring

theorem headingObstruction (g w : ℝ) :
    ¬ ∃ f : ℝ → ℝ, ∀ p : Plane, (oscillator g w p).1 = f p.1 := by
  rintro ⟨f,h⟩
  exact zero_ne_one ((h (0,0)).trans (h (0,1)).symm)

end Loxo
