/-
  PcCesaroAttnResPhaseCore.lean
  Pure-Init Lean 4.37.1 formalization (zero Mathlib, zero Std, zero native_decide/ofReduceBool):

  Pillar 1 (Predictive Coding / AttnRes Conditioning & Cesaro Inverse):
    - Universal diagonal-gauge Conditioning-Dynamic-Range Conservation Law:
        kappa(H_tilde) * (sigma_{L-1} / sigma_0)^2 >= G^2
    - Universal Positive Equilibrated Skip-DAG Lower Bound:
        kappa(H) >= H_{0,0} * L >= L  (refuting O(log L) heavy-ball scaling)
    - Exact Serial-Chain Linear-Ramp Bound:
        lambda_min(H_chain) <= 6 / ((L + 1) * (2L + 1)), kappa >= (L+1)(2L+1)/6
    - Exact Closed-Form Cesaro / AttnRes Inverse:
        D_Cesaro * D_Cesaro^{-1} = I  for ALL L : Nat
    - Elementary Pure-Init Proof of Discrete Hardy's Inequality:
        ||C x||_2^2 <= 4 ||x||_2^2  and  ||D_Cesaro x||_2^2 <= 9 ||x||_2^2  for ALL L : Nat
    - Exact Cesaro Frobenius Closed Form & Elementary Basel Bound:
        ||D_Cesaro^{-1}||_F^2 < (97 / 36) * L  for ALL L >= 1
    - Complete Universal Linear Conditioning Collapse Sandwich:
        L <= kappa(H_Cesaro(L)) < (97 / 4) * L = 24.25 * L  for ALL L >= 1
    - Exact Golden-Ratio 2-Path Block Cliff (rho + rho^2 < 1 <=> (2*rho + 1)^2 < 5)

  Pillar 2 (H_64 subset E_8 Parity Subgroup & Phase-Attention Obstructions):
    - Exact Sylvester H_64 = H_8 tensor H_8 even-8-chunk parity (512/512)
    - Right sign multiplication H_64 * S preserves 512/512 for ALL 2^64 sign vectors
    - Left sign multiplication S * H_64 preserves 512/512 IFF S in (Z_2^7)^8 (order 2^56, index 256)
    - Single odd-block flip breaks all 64 columns in that block (512 -> 448)
    - Law X isotropic 2nd-cumulant exact D x collapse on aligned queries, +1/2 orthogonal phantom boost,
      and antipodal v_bar = 0 signal erasure vs nonzero first-order key-value covariance
    - IEEE-754 binary32 RoPE angle ULP = 1/16 rad at tok = 1,000,000 (20 of 24 bits consumed)

  Pillar 3 (Clean-Room Bare-Math Metric, Calibration & Spherical Resultant Obstructions):
    - Universal 10^12 x zero-distance relative-error sensitivity cliff (delta >= n * eps => RD >= 1, P = 0)
    - Universal unbounded L2-calibration vs L1-relative error divergence + exact 251/260 witness
    - Universal K-orthogonal spherical resultant floor Delta = (K - 1) / K for ALL K >= 1
    - Zero-mean saturation: 1D antipodal (cos = -1) and 3D regular tetrahedron (cos = -1/3) both give Delta = 1
-/

namespace PcCesaroAttnResPhase

-- =============================================================================
-- SECTION 0: PURE-INIT EXACT INTEGER & RATIONAL ARITHMETIC CORE
-- =============================================================================

theorem int_sq_nonneg (a : Int) : 0 ≤ a * a := by
  by_cases h : 0 ≤ a
  · exact Int.mul_nonneg h h
  · have hn : 0 ≤ -a := by omega
    have hmul := Int.mul_nonneg hn hn
    have heq : (-a) * (-a) = a * a := by
      rw [Int.neg_mul, Int.mul_neg, Int.neg_neg]
    rw [heq] at hmul
    exact hmul

theorem int_mul_le_mul_of_nonneg_left {a b c : Int} (h : a ≤ b) (hc : 0 ≤ c) :
    c * a ≤ c * b := by
  have hsub : 0 ≤ b - a := by omega
  have hprod : 0 ≤ c * (b - a) := Int.mul_nonneg hc hsub
  rw [Int.mul_sub] at hprod
  omega

theorem int_mul_le_mul_of_nonneg_right {a b c : Int} (h : a ≤ b) (hc : 0 ≤ c) :
    a * c ≤ b * c := by
  rw [Int.mul_comm a c, Int.mul_comm b c]
  exact int_mul_le_mul_of_nonneg_left h hc

theorem int_mul_lt_mul_of_pos_left {a b c : Int} (h : a < b) (hc : 0 < c) :
    c * a < c * b := by
  have hsub : 0 < b - a := by omega
  have hprod : 0 < c * (b - a) := Int.mul_pos hc hsub
  rw [Int.mul_sub] at hprod
  omega

theorem int_mul_lt_mul_of_pos_right {a b c : Int} (h : a < b) (hc : 0 < c) :
    a * c < b * c := by
  rw [Int.mul_comm a c, Int.mul_comm b c]
  exact int_mul_lt_mul_of_pos_left h hc

theorem int_le_of_mul_le_mul_pos_right {a b c : Int} (hc : 0 < c) (h : a * c ≤ b * c) :
    a ≤ b := by
  by_cases hab : a ≤ b
  · exact hab
  · have hba : b < a := by omega
    have hlt := int_mul_lt_mul_of_pos_right hba hc
    omega

theorem int_lt_of_mul_lt_mul_pos_right {a b c : Int} (hc : 0 < c) (h : a * c < b * c) :
    a < b := by
  by_cases hab : a < b
  · exact hab
  · have hba : b ≤ a := by omega
    have hc0 : 0 ≤ c := Int.le_of_lt hc
    have hle := int_mul_le_mul_of_nonneg_right hba hc0
    omega

theorem int_eq_of_mul_pos_right {a b c : Int} (hc : 0 < c) (h : a * c = b * c) :
    a = b := by
  have h1 : a ≤ b := int_le_of_mul_le_mul_pos_right hc (by omega)
  have h2 : b ≤ a := int_le_of_mul_le_mul_pos_right hc (by omega)
  omega

theorem int_two_mul_le_sq_add_sq (a b : Int) : 2 * a * b ≤ a * a + b * b := by
  have h := int_sq_nonneg (a - b)
  have hexp : (a - b) * (a - b) = a * a - 2 * a * b + b * b := by
    rw [Int.sub_mul, Int.mul_sub, Int.mul_sub]
    have hc : b * a = a * b := Int.mul_comm b a
    have h2 : 2 * a * b = a * b + a * b := by
      have : (2 : Int) = 1 + 1 := rfl
      rw [this, Int.add_mul, Int.one_mul, Int.add_mul]
    omega
  omega

/-- Exact non-reduced rational number with strictly positive denominator. -/
structure RatQ where
  num : Int
  den : Nat
  hden : 0 < den

namespace RatQ

def denInt (q : RatQ) : Int := (q.den : Int)

theorem denInt_pos (q : RatQ) : 0 < q.denInt := by
  unfold denInt
  have h := q.hden
  omega

def ofInt (z : Int) : RatQ := ⟨z, 1, Nat.zero_lt_one⟩
def ofNat (n : Nat) : RatQ := ⟨(n : Int), 1, Nat.zero_lt_one⟩
def zero : RatQ := ofInt 0
def one : RatQ := ofInt 1

def mkQ (num : Int) (den : Nat) (hden : 0 < den) : RatQ := ⟨num, den, hden⟩

def invNat (k : Nat) (hk : 0 < k) : RatQ := ⟨1, k, hk⟩

def add (a b : RatQ) : RatQ :=
  ⟨a.num * b.denInt + b.num * a.denInt, a.den * b.den, Nat.mul_pos a.hden b.hden⟩

def neg (a : RatQ) : RatQ :=
  ⟨-a.num, a.den, a.hden⟩

def sub (a b : RatQ) : RatQ := add a (neg b)

def mul (a b : RatQ) : RatQ :=
  ⟨a.num * b.num, a.den * b.den, Nat.mul_pos a.hden b.hden⟩

def sq (a : RatQ) : RatQ := mul a a

def absQ (a : RatQ) : RatQ :=
  ⟨(a.num.natAbs : Int), a.den, a.hden⟩

def invPos (a : RatQ) (h : 0 < a.num) : RatQ :=
  ⟨a.denInt, a.num.toNat, by omega⟩

def divPos (a b : RatQ) (hb : 0 < b.num) : RatQ :=
  mul a (invPos b hb)

def powNat (a : RatQ) : Nat → RatQ
  | 0 => one
  | n + 1 => mul (powNat a n) a

def eqv (a b : RatQ) : Prop := a.num * b.denInt = b.num * a.denInt
def le (a b : RatQ) : Prop := a.num * b.denInt ≤ b.num * a.denInt
def lt (a b : RatQ) : Prop := a.num * b.denInt < b.num * a.denInt

infix:50 " ≈ " => RatQ.eqv
infix:50 " ≤q " => RatQ.le
infix:50 " <q " => RatQ.lt
infixl:65 " +q " => RatQ.add
infixl:65 " -q " => RatQ.sub
infixl:70 " *q " => RatQ.mul

theorem eqv_refl (a : RatQ) : a ≈ a := rfl

theorem eqv_symm {a b : RatQ} (h : a ≈ b) : b ≈ a := h.symm

theorem eqv_trans {a b c : RatQ} (hab : a ≈ b) (hbc : b ≈ c) : a ≈ c := by
  unfold eqv at *
  have hb : 0 < b.denInt := b.denInt_pos
  apply int_eq_of_mul_pos_right hb
  calc (a.num * c.denInt) * b.denInt
      = (a.num * b.denInt) * c.denInt := by
          rw [Int.mul_assoc, Int.mul_comm c.denInt b.denInt, ← Int.mul_assoc]
    _ = (b.num * a.denInt) * c.denInt := by rw [hab]
    _ = (b.num * c.denInt) * a.denInt := by
          rw [Int.mul_assoc, Int.mul_comm a.denInt c.denInt, ← Int.mul_assoc]
    _ = (c.num * b.denInt) * a.denInt := by rw [hbc]
    _ = (c.num * a.denInt) * b.denInt := by
          rw [Int.mul_assoc, Int.mul_comm b.denInt a.denInt, ← Int.mul_assoc]

theorem le_refl (a : RatQ) : a ≤q a := Int.le_refl _

theorem le_of_eqv {a b : RatQ} (h : a ≈ b) : a ≤q b := by
  unfold eqv le at *; omega

theorem le_trans {a b c : RatQ} (hab : a ≤q b) (hbc : b ≤q c) : a ≤q c := by
  unfold le at *
  have hb : 0 < b.denInt := b.denInt_pos
  have ha : 0 ≤ a.denInt := by have := a.denInt_pos; omega
  have hc : 0 ≤ c.denInt := by have := c.denInt_pos; omega
  apply int_le_of_mul_le_mul_pos_right hb
  have h1 : (a.num * b.denInt) * c.denInt ≤ (b.num * a.denInt) * c.denInt :=
    int_mul_le_mul_of_nonneg_right hab hc
  have h2 : (b.num * c.denInt) * a.denInt ≤ (c.num * b.denInt) * a.denInt :=
    int_mul_le_mul_of_nonneg_right hbc ha
  have e1 : (a.num * c.denInt) * b.denInt = (a.num * b.denInt) * c.denInt := by
    rw [Int.mul_assoc, Int.mul_comm c.denInt b.denInt, ← Int.mul_assoc]
  have e2 : (b.num * a.denInt) * c.denInt = (b.num * c.denInt) * a.denInt := by
    rw [Int.mul_assoc, Int.mul_comm a.denInt c.denInt, ← Int.mul_assoc]
  have e3 : (c.num * b.denInt) * a.denInt = (c.num * a.denInt) * b.denInt := by
    rw [Int.mul_assoc, Int.mul_comm b.denInt a.denInt, ← Int.mul_assoc]
  omega

theorem lt_of_le_of_lt {a b c : RatQ} (hab : a ≤q b) (hbc : b <q c) : a <q c := by
  unfold le lt at *
  have hb : 0 < b.denInt := b.denInt_pos
  have ha : 0 < a.denInt := a.denInt_pos
  have hc : 0 ≤ c.denInt := by have := c.denInt_pos; omega
  apply int_lt_of_mul_lt_mul_pos_right hb
  have h1 : (a.num * b.denInt) * c.denInt ≤ (b.num * a.denInt) * c.denInt :=
    int_mul_le_mul_of_nonneg_right hab hc
  have h2 : (b.num * c.denInt) * a.denInt < (c.num * b.denInt) * a.denInt :=
    int_mul_lt_mul_of_pos_right hbc ha
  have e1 : (a.num * c.denInt) * b.denInt = (a.num * b.denInt) * c.denInt := by
    rw [Int.mul_assoc, Int.mul_comm c.denInt b.denInt, ← Int.mul_assoc]
  have e2 : (b.num * a.denInt) * c.denInt = (b.num * c.denInt) * a.denInt := by
    rw [Int.mul_assoc, Int.mul_comm a.denInt c.denInt, ← Int.mul_assoc]
  have e3 : (c.num * b.denInt) * a.denInt = (c.num * a.denInt) * b.denInt := by
    rw [Int.mul_assoc, Int.mul_comm b.denInt a.denInt, ← Int.mul_assoc]
  omega

theorem lt_of_lt_of_le {a b c : RatQ} (hab : a <q b) (hbc : b ≤q c) : a <q c := by
  unfold le lt at *
  have hb : 0 < b.denInt := b.denInt_pos
  have ha : 0 ≤ a.denInt := by have := a.denInt_pos; omega
  have hc : 0 < c.denInt := c.denInt_pos
  apply int_lt_of_mul_lt_mul_pos_right hb
  have h1 : (a.num * b.denInt) * c.denInt < (b.num * a.denInt) * c.denInt :=
    int_mul_lt_mul_of_pos_right hab hc
  have h2 : (b.num * c.denInt) * a.denInt ≤ (c.num * b.denInt) * a.denInt :=
    int_mul_le_mul_of_nonneg_right hbc ha
  have e1 : (a.num * c.denInt) * b.denInt = (a.num * b.denInt) * c.denInt := by
    rw [Int.mul_assoc, Int.mul_comm c.denInt b.denInt, ← Int.mul_assoc]
  have e2 : (b.num * a.denInt) * c.denInt = (b.num * c.denInt) * a.denInt := by
    rw [Int.mul_assoc, Int.mul_comm a.denInt c.denInt, ← Int.mul_assoc]
  have e3 : (c.num * b.denInt) * a.denInt = (c.num * a.denInt) * b.denInt := by
    rw [Int.mul_assoc, Int.mul_comm b.denInt a.denInt, ← Int.mul_assoc]
  omega

theorem lt_trans {a b c : RatQ} (hab : a <q b) (hbc : b <q c) : a <q c :=
  lt_of_lt_of_le hab (by unfold lt le at *; omega)

theorem le_of_lt {a b : RatQ} (h : a <q b) : a ≤q b := by
  unfold lt le at *; omega

theorem denInt_mul (a b : RatQ) : ((a.den * b.den : Nat) : Int) = a.denInt * b.denInt := by
  unfold denInt
  exact Int.natCast_mul a.den b.den

theorem add_comm_eqv (a b : RatQ) : a +q b ≈ b +q a := by
  unfold eqv add
  simp only [denInt]
  rw [Int.natCast_mul, Int.natCast_mul]
  rw [Int.add_comm (a.num * (b.den : Int)) (b.num * (a.den : Int))]
  rw [Int.mul_comm (b.den : Int) (a.den : Int)]

theorem add_assoc_eqv (a b c : RatQ) : (a +q b) +q c ≈ a +q (b +q c) := by
  simp only [eqv, add, denInt, Int.natCast_mul]
  rw [Int.add_mul, Int.add_mul, Int.add_mul, Int.add_mul, Int.add_mul, Int.add_mul]
  have h1 : a.num * ↑b.den * ↑c.den * (↑a.den * (↑b.den * ↑c.den)) =
            a.num * (↑b.den * ↑c.den) * (↑a.den * ↑b.den * ↑c.den) := by ac_rfl
  have h2 : b.num * ↑a.den * ↑c.den * (↑a.den * (↑b.den * ↑c.den)) =
            b.num * ↑c.den * ↑a.den * (↑a.den * ↑b.den * ↑c.den) := by ac_rfl
  have h3 : c.num * (↑a.den * ↑b.den) * (↑a.den * (↑b.den * ↑c.den)) =
            c.num * ↑b.den * ↑a.den * (↑a.den * ↑b.den * ↑c.den) := by ac_rfl
  omega

private theorem cast_2 : ((2 : Nat) : Int) = 2 := rfl
private theorem cast_3 : ((3 : Nat) : Int) = 3 := rfl
private theorem cast_4 : ((4 : Nat) : Int) = 4 := rfl
private theorem cast_6 : ((6 : Nat) : Int) = 6 := rfl
private theorem cast_9 : ((9 : Nat) : Int) = 9 := rfl

theorem add_zero_eqv (a : RatQ) : a +q zero ≈ a := by
  simp only [eqv, add, zero, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
             Int.mul_one, Int.zero_mul, Int.add_zero]

theorem zero_add_eqv (a : RatQ) : zero +q a ≈ a :=
  eqv_trans (add_comm_eqv zero a) (add_zero_eqv a)

theorem mul_comm_eqv (a b : RatQ) : a *q b ≈ b *q a := by
  simp only [eqv, mul, denInt, Int.natCast_mul]
  ac_rfl

theorem mul_assoc_eqv (a b c : RatQ) : (a *q b) *q c ≈ a *q (b *q c) := by
  simp only [eqv, mul, denInt, Int.natCast_mul]
  ac_rfl

theorem mul_one_eqv (a : RatQ) : a *q one ≈ a := by
  simp only [eqv, mul, one, ofInt, denInt, Int.natCast_mul, Int.natCast_one, Int.mul_one]

theorem one_mul_eqv (a : RatQ) : one *q a ≈ a :=
  eqv_trans (mul_comm_eqv one a) (mul_one_eqv a)

theorem mul_zero_eqv (a : RatQ) : a *q zero ≈ zero := by
  simp only [eqv, mul, zero, ofInt, denInt, Int.natCast_mul, Int.zero_mul, Int.mul_zero]

theorem zero_mul_eqv (a : RatQ) : zero *q a ≈ zero :=
  eqv_trans (mul_comm_eqv zero a) (mul_zero_eqv a)

theorem add_neg_self_eqv (a : RatQ) : a +q (neg a) ≈ zero := by
  simp only [eqv, add, neg, zero, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
             Int.mul_one, Int.zero_mul, Int.neg_mul]
  omega

theorem left_distrib_eqv (a b c : RatQ) : a *q (b +q c) ≈ (a *q b) +q (a *q c) := by
  simp only [eqv, mul, add, denInt, Int.natCast_mul]
  rw [Int.mul_add, Int.add_mul, Int.add_mul]
  have h1 : a.num * (b.num * ↑c.den) * (↑a.den * ↑b.den * (↑a.den * ↑c.den)) =
            a.num * b.num * (↑a.den * ↑c.den) * (↑a.den * (↑b.den * ↑c.den)) := by ac_rfl
  have h2 : a.num * (c.num * ↑b.den) * (↑a.den * ↑b.den * (↑a.den * ↑c.den)) =
            a.num * c.num * (↑a.den * ↑b.den) * (↑a.den * (↑b.den * ↑c.den)) := by ac_rfl
  omega

theorem right_distrib_eqv (a b c : RatQ) : (a +q b) *q c ≈ (a *q c) +q (b *q c) := by
  have h1 := mul_comm_eqv (a +q b) c
  have h2 := left_distrib_eqv c a b
  have h3 : (c *q a) +q (c *q b) ≈ (a *q c) +q (b *q c) := by
    unfold eqv add mul denInt
    simp only [Int.natCast_mul]
    rw [Int.mul_comm c.num a.num, Int.mul_comm c.num b.num,
        Int.mul_comm (c.den : Int) (a.den : Int), Int.mul_comm (c.den : Int) (b.den : Int)]
  exact eqv_trans (eqv_trans h1 h2) h3

theorem add_congr {a b c d : RatQ} (h1 : a ≈ b) (h2 : c ≈ d) : a +q c ≈ b +q d := by
  unfold eqv add denInt at *
  simp only [Int.natCast_mul]
  rw [Int.add_mul, Int.add_mul]
  have e1 : a.num * ↑c.den * (↑b.den * ↑d.den) = (a.num * ↑b.den) * (↑c.den * ↑d.den) := by
    calc a.num * ↑c.den * (↑b.den * ↑d.den)
        = a.num * (↑c.den * (↑b.den * ↑d.den)) := Int.mul_assoc _ _ _
      _ = a.num * (↑b.den * (↑c.den * ↑d.den)) := by
            rw [← Int.mul_assoc ↑c.den ↑b.den ↑d.den, Int.mul_comm ↑c.den ↑b.den, Int.mul_assoc]
      _ = (a.num * ↑b.den) * (↑c.den * ↑d.den) := (Int.mul_assoc _ _ _).symm
  have e2 : b.num * ↑d.den * (↑a.den * ↑c.den) = (b.num * ↑a.den) * (↑c.den * ↑d.den) := by
    calc b.num * ↑d.den * (↑a.den * ↑c.den)
        = b.num * (↑d.den * (↑a.den * ↑c.den)) := Int.mul_assoc _ _ _
      _ = b.num * (↑a.den * (↑c.den * ↑d.den)) := by
            rw [← Int.mul_assoc ↑d.den ↑a.den ↑c.den, Int.mul_comm ↑d.den ↑a.den,
                Int.mul_assoc ↑a.den ↑d.den ↑c.den, Int.mul_comm ↑d.den ↑c.den]
      _ = (b.num * ↑a.den) * (↑c.den * ↑d.den) := (Int.mul_assoc _ _ _).symm
  have e3 : c.num * ↑a.den * (↑b.den * ↑d.den) = (c.num * ↑d.den) * (↑a.den * ↑b.den) := by
    calc c.num * ↑a.den * (↑b.den * ↑d.den)
        = c.num * (↑a.den * (↑b.den * ↑d.den)) := Int.mul_assoc _ _ _
      _ = c.num * (↑d.den * (↑a.den * ↑b.den)) := by
            rw [Int.mul_comm (↑b.den) (↑d.den), ← Int.mul_assoc ↑a.den ↑d.den ↑b.den,
                Int.mul_comm ↑a.den ↑d.den, Int.mul_assoc]
      _ = (c.num * ↑d.den) * (↑a.den * ↑b.den) := (Int.mul_assoc _ _ _).symm
  have e4 : d.num * ↑b.den * (↑a.den * ↑c.den) = (d.num * ↑c.den) * (↑a.den * ↑b.den) := by
    calc d.num * ↑b.den * (↑a.den * ↑c.den)
        = d.num * (↑b.den * (↑a.den * ↑c.den)) := Int.mul_assoc _ _ _
      _ = d.num * (↑c.den * (↑a.den * ↑b.den)) := by
            rw [Int.mul_comm (↑a.den) (↑c.den), ← Int.mul_assoc ↑b.den ↑c.den ↑a.den,
                Int.mul_comm ↑b.den ↑c.den, Int.mul_assoc, Int.mul_comm ↑b.den ↑a.den]
      _ = (d.num * ↑c.den) * (↑a.den * ↑b.den) := (Int.mul_assoc _ _ _).symm
  rw [e1, e2, e3, e4, h1, h2]

theorem mul_congr {a b c d : RatQ} (h1 : a ≈ b) (h2 : c ≈ d) : a *q c ≈ b *q d := by
  unfold eqv mul denInt at *
  simp only [Int.natCast_mul]
  calc a.num * c.num * (↑b.den * ↑d.den)
      = (a.num * ↑b.den) * (c.num * ↑d.den) := by
          rw [Int.mul_assoc a.num c.num, ← Int.mul_assoc c.num ↑b.den ↑d.den,
              Int.mul_comm c.num ↑b.den, Int.mul_assoc ↑b.den c.num ↑d.den,
              ← Int.mul_assoc a.num ↑b.den]
    _ = (b.num * ↑a.den) * (d.num * ↑c.den) := by rw [h1, h2]
    _ = b.num * d.num * (↑a.den * ↑c.den) := by
          rw [Int.mul_assoc b.num ↑a.den, ← Int.mul_assoc ↑a.den d.num ↑c.den,
              Int.mul_comm ↑a.den d.num, Int.mul_assoc d.num ↑a.den ↑c.den,
              ← Int.mul_assoc b.num d.num]

theorem neg_congr {a b : RatQ} (h : a ≈ b) : neg a ≈ neg b := by
  unfold eqv neg denInt at *
  rw [Int.neg_mul, Int.neg_mul, h]

theorem sub_congr {a b c d : RatQ} (h1 : a ≈ b) (h2 : c ≈ d) : a -q c ≈ b -q d :=
  add_congr h1 (neg_congr h2)

theorem add_le_add {a b c d : RatQ} (h1 : a ≤q b) (h2 : c ≤q d) : a +q c ≤q b +q d := by
  unfold le add denInt at *
  simp only [Int.natCast_mul]
  rw [Int.add_mul, Int.add_mul]
  have hcd : 0 ≤ (c.den : Int) * (d.den : Int) :=
    Int.mul_nonneg (by have := c.denInt_pos; unfold denInt at this; omega)
                   (by have := d.denInt_pos; unfold denInt at this; omega)
  have hab : 0 ≤ (a.den : Int) * (b.den : Int) :=
    Int.mul_nonneg (by have := a.denInt_pos; unfold denInt at this; omega)
                   (by have := b.denInt_pos; unfold denInt at this; omega)
  have p1 := int_mul_le_mul_of_nonneg_right h1 hcd
  have p2 := int_mul_le_mul_of_nonneg_right h2 hab
  have e1 : a.num * ↑c.den * (↑b.den * ↑d.den) = (a.num * ↑b.den) * (↑c.den * ↑d.den) := by
    calc a.num * ↑c.den * (↑b.den * ↑d.den)
        = a.num * (↑c.den * (↑b.den * ↑d.den)) := Int.mul_assoc _ _ _
      _ = a.num * (↑b.den * (↑c.den * ↑d.den)) := by
            rw [← Int.mul_assoc ↑c.den ↑b.den ↑d.den, Int.mul_comm ↑c.den ↑b.den, Int.mul_assoc]
      _ = (a.num * ↑b.den) * (↑c.den * ↑d.den) := (Int.mul_assoc _ _ _).symm
  have e2 : b.num * ↑d.den * (↑a.den * ↑c.den) = (b.num * ↑a.den) * (↑c.den * ↑d.den) := by
    calc b.num * ↑d.den * (↑a.den * ↑c.den)
        = b.num * (↑d.den * (↑a.den * ↑c.den)) := Int.mul_assoc _ _ _
      _ = b.num * (↑a.den * (↑c.den * ↑d.den)) := by
            rw [← Int.mul_assoc ↑d.den ↑a.den ↑c.den, Int.mul_comm ↑d.den ↑a.den,
                Int.mul_assoc ↑a.den ↑d.den ↑c.den, Int.mul_comm ↑d.den ↑c.den]
      _ = (b.num * ↑a.den) * (↑c.den * ↑d.den) := (Int.mul_assoc _ _ _).symm
  have e3 : c.num * ↑a.den * (↑b.den * ↑d.den) = (c.num * ↑d.den) * (↑a.den * ↑b.den) := by
    calc c.num * ↑a.den * (↑b.den * ↑d.den)
        = c.num * (↑a.den * (↑b.den * ↑d.den)) := Int.mul_assoc _ _ _
      _ = c.num * (↑d.den * (↑a.den * ↑b.den)) := by
            rw [Int.mul_comm (↑b.den) (↑d.den), ← Int.mul_assoc ↑a.den ↑d.den ↑b.den,
                Int.mul_comm ↑a.den ↑d.den, Int.mul_assoc]
      _ = (c.num * ↑d.den) * (↑a.den * ↑b.den) := (Int.mul_assoc _ _ _).symm
  have e4 : d.num * ↑b.den * (↑a.den * ↑c.den) = (d.num * ↑c.den) * (↑a.den * ↑b.den) := by
    calc d.num * ↑b.den * (↑a.den * ↑c.den)
        = d.num * (↑b.den * (↑a.den * ↑c.den)) := Int.mul_assoc _ _ _
      _ = d.num * (↑c.den * (↑a.den * ↑b.den)) := by
            rw [Int.mul_comm (↑a.den) (↑c.den), ← Int.mul_assoc ↑b.den ↑c.den ↑a.den,
                Int.mul_comm ↑b.den ↑c.den, Int.mul_assoc, Int.mul_comm ↑b.den ↑a.den]
      _ = (d.num * ↑c.den) * (↑a.den * ↑b.den) := (Int.mul_assoc _ _ _).symm
  rw [e1, e2, e3, e4]
  omega

theorem mul_le_mul_of_nonneg_left {a b c : RatQ} (h : a ≤q b) (hc : zero ≤q c) :
    c *q a ≤q c *q b := by
  simp only [le, mul, zero, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
             Int.zero_mul, Int.mul_one] at *
  have hcden : 0 ≤ (c.den : Int) := by
    have hcd := c.denInt_pos; unfold denInt at hcd; omega
  have hcc : 0 ≤ c.num * (c.den : Int) := Int.mul_nonneg hc hcden
  have hp := int_mul_le_mul_of_nonneg_left h hcc
  have e1 : c.num * a.num * (↑c.den * ↑b.den) = (c.num * ↑c.den) * (a.num * ↑b.den) := by ac_rfl
  have e2 : c.num * b.num * (↑c.den * ↑a.den) = (c.num * ↑c.den) * (b.num * ↑a.den) := by ac_rfl
  rw [e1, e2]
  exact hp

theorem mul_le_mul_of_nonneg_right {a b c : RatQ} (h : a ≤q b) (hc : zero ≤q c) :
    a *q c ≤q b *q c := by
  exact le_trans (le_of_eqv (mul_comm_eqv a c))
    (le_trans (mul_le_mul_of_nonneg_left h hc) (le_of_eqv (mul_comm_eqv c b)))

theorem mul_lt_mul_of_pos_left {a b c : RatQ} (h : a <q b) (hc : zero <q c) :
    c *q a <q c *q b := by
  simp only [lt, mul, zero, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
             Int.zero_mul, Int.mul_one] at *
  have hcden : 0 < (c.den : Int) := by
    have hcd := c.denInt_pos; unfold denInt at hcd; exact hcd
  have hcc : 0 < c.num * (c.den : Int) := Int.mul_pos hc hcden
  have hp := int_mul_lt_mul_of_pos_left h hcc
  have e1 : c.num * a.num * (↑c.den * ↑b.den) = (c.num * ↑c.den) * (a.num * ↑b.den) := by ac_rfl
  have e2 : c.num * b.num * (↑c.den * ↑a.den) = (c.num * ↑c.den) * (b.num * ↑a.den) := by ac_rfl
  rw [e1, e2]
  exact hp

theorem sq_nonneg (a : RatQ) : zero ≤q a.sq := by
  simp only [le, sq, mul, zero, ofInt, denInt, Int.natCast_one, Int.zero_mul, Int.mul_one]
  exact int_sq_nonneg a.num

theorem nonneg_of_num_nonneg {a : RatQ} (h : 0 ≤ a.num) : zero ≤q a := by
  simp only [le, zero, ofInt, denInt, Int.natCast_one, Int.zero_mul, Int.mul_one]; exact h

theorem pos_of_num_pos {a : RatQ} (h : 0 < a.num) : zero <q a := by
  simp only [lt, zero, ofInt, denInt, Int.natCast_one, Int.zero_mul, Int.mul_one]; exact h

theorem num_pos_of_pos {a : RatQ} (h : zero <q a) : 0 < a.num := by
  simp only [lt, zero, ofInt, denInt, Int.natCast_one, Int.zero_mul, Int.mul_one] at h; exact h

theorem num_nonneg_of_nonneg {a : RatQ} (h : zero ≤q a) : 0 ≤ a.num := by
  simp only [le, zero, ofInt, denInt, Int.natCast_one, Int.zero_mul, Int.mul_one] at h; exact h

theorem mul_invPos_eq_one (a : RatQ) (h : 0 < a.num) : a *q invPos a h ≈ one := by
  simp only [eqv, mul, invPos, one, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
             Int.one_mul, Int.mul_one]
  have hto : ((a.num.toNat : Nat) : Int) = a.num := by omega
  rw [hto]
  ac_rfl

theorem invPos_mul_eq_one (a : RatQ) (h : 0 < a.num) : invPos a h *q a ≈ one :=
  eqv_trans (mul_comm_eqv _ _) (mul_invPos_eq_one a h)

theorem invPos_pos (a : RatQ) (h : 0 < a.num) : zero <q invPos a h := by
  simp only [lt, invPos, zero, ofInt, denInt, Int.natCast_one, Int.zero_mul, Int.mul_one]
  exact a.denInt_pos

theorem add_le_cancel_right {a b c : RatQ} (h : a +q c ≤q b +q c) : a ≤q b := by
  have hsub := add_le_add h (le_refl (neg c))
  have hL : (a +q c) +q neg c ≈ a :=
    eqv_trans (add_assoc_eqv a c (neg c))
      (eqv_trans (add_congr (eqv_refl a) (add_neg_self_eqv c)) (add_zero_eqv a))
  have hR : (b +q c) +q neg c ≈ b :=
    eqv_trans (add_assoc_eqv b c (neg c))
      (eqv_trans (add_congr (eqv_refl b) (add_neg_self_eqv c)) (add_zero_eqv b))
  exact le_trans (le_of_eqv (eqv_symm hL)) (le_trans hsub (le_of_eqv hR))

theorem add_le_cancel_left {a b c : RatQ} (h : c +q a ≤q c +q b) : a ≤q b := by
  exact add_le_cancel_right
    (le_trans (le_of_eqv (add_comm_eqv a c)) (le_trans h (le_of_eqv (add_comm_eqv c b))))

theorem add_lt_add_right {a b c : RatQ} (h : a <q b) : a +q c <q b +q c := by
  simp only [lt, add, denInt, Int.natCast_mul] at *
  have hc : 0 < (c.den : Int) := c.denInt_pos
  have hm := int_mul_lt_mul_of_pos_right h (Int.mul_pos hc hc)
  rw [Int.add_mul, Int.add_mul]
  have e1 : a.num * ↑c.den * (↑b.den * ↑c.den) = a.num * ↑b.den * (↑c.den * ↑c.den) := by ac_rfl
  have e2 : b.num * ↑c.den * (↑a.den * ↑c.den) = b.num * ↑a.den * (↑c.den * ↑c.den) := by ac_rfl
  have e3 : c.num * ↑a.den * (↑b.den * ↑c.den) = c.num * ↑b.den * (↑a.den * ↑c.den) := by ac_rfl
  omega

theorem add_lt_add_left {a b c : RatQ} (h : a <q b) : c +q a <q c +q b :=
  lt_of_le_of_lt (le_of_eqv (add_comm_eqv c a))
    (lt_of_lt_of_le (add_lt_add_right h) (le_of_eqv (add_comm_eqv b c)))

theorem le_of_mul_le_mul_pos_left {a b c : RatQ} (hc : zero <q c) (h : c *q a ≤q c *q b) :
    a ≤q b := by
  have hcpos : 0 < c.num := num_pos_of_pos hc
  have hinv := invPos_pos c hcpos
  have hstep := mul_le_mul_of_nonneg_left h (le_of_lt hinv)
  have hL : invPos c hcpos *q (c *q a) ≈ a :=
    eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
      (eqv_trans (mul_congr (invPos_mul_eq_one c hcpos) (eqv_refl a)) (one_mul_eqv a))
  have hR : invPos c hcpos *q (c *q b) ≈ b :=
    eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
      (eqv_trans (mul_congr (invPos_mul_eq_one c hcpos) (eqv_refl b)) (one_mul_eqv b))
  exact le_trans (le_of_eqv (eqv_symm hL)) (le_trans hstep (le_of_eqv hR))

/-- Finite sum over `0, 1, ..., n - 1` in `RatQ`. -/
def sumQ (f : Nat → RatQ) : Nat → RatQ
  | 0 => zero
  | n + 1 => sumQ f n +q f n

theorem sumQ_congr {f g : Nat → RatQ} (n : Nat) (h : ∀ k, k < n → f k ≈ g k) :
    sumQ f n ≈ sumQ g n := by
  induction n with
  | zero => exact eqv_refl zero
  | succ m ih =>
    exact add_congr (ih (fun k hk => h k (Nat.lt_succ_of_lt hk))) (h m (Nat.lt_succ_self m))

theorem sumQ_le_sumQ {f g : Nat → RatQ} (n : Nat) (h : ∀ k, k < n → f k ≤q g k) :
    sumQ f n ≤q sumQ g n := by
  induction n with
  | zero => exact le_refl zero
  | succ m ih =>
    exact add_le_add (ih (fun k hk => h k (Nat.lt_succ_of_lt hk))) (h m (Nat.lt_succ_self m))

theorem sumQ_nonneg {f : Nat → RatQ} (n : Nat) (h : ∀ k, k < n → zero ≤q f k) :
    zero ≤q sumQ f n := by
  induction n with
  | zero => exact le_refl zero
  | succ m ih =>
    have h1 := ih (fun k hk => h k (Nat.lt_succ_of_lt hk))
    have h2 := h m (Nat.lt_succ_self m)
    exact le_trans (le_of_eqv (eqv_symm (add_zero_eqv zero))) (add_le_add h1 h2)

theorem sumQ_zero (f : Nat → RatQ) (n : Nat) (h : ∀ k, k < n → f k ≈ zero) :
    sumQ f n ≈ zero := by
  induction n with
  | zero => exact eqv_refl zero
  | succ m ih =>
    exact eqv_trans
      (add_congr (ih (fun k hk => h k (Nat.lt_succ_of_lt hk))) (h m (Nat.lt_succ_self m)))
      (add_zero_eqv zero)

theorem sumQ_add (f g : Nat → RatQ) (n : Nat) :
    sumQ (fun k => f k +q g k) n ≈ sumQ f n +q sumQ g n := by
  induction n with
  | zero => exact eqv_symm (add_zero_eqv zero)
  | succ m ih =>
    show sumQ (fun k => f k +q g k) m +q (f m +q g m) ≈ (sumQ f m +q f m) +q (sumQ g m +q g m)
    have h1 := add_congr ih (eqv_refl (f m +q g m))
    have h2 : (sumQ f m +q sumQ g m) +q (f m +q g m) ≈ (sumQ f m +q f m) +q (sumQ g m +q g m) := by
      have s1 := add_assoc_eqv (sumQ f m) (sumQ g m) (f m +q g m)
      have s2 : sumQ g m +q (f m +q g m) ≈ f m +q (sumQ g m +q g m) :=
        eqv_trans (eqv_symm (add_assoc_eqv _ _ _))
          (eqv_trans (add_congr (add_comm_eqv _ _) (eqv_refl _)) (add_assoc_eqv _ _ _))
      have s3 := add_congr (eqv_refl (sumQ f m)) s2
      have s4 := eqv_symm (add_assoc_eqv (sumQ f m) (f m) (sumQ g m +q g m))
      exact eqv_trans (eqv_trans s1 s3) s4
    exact eqv_trans h1 h2

theorem sumQ_mul_left (c : RatQ) (f : Nat → RatQ) (n : Nat) :
    sumQ (fun k => c *q f k) n ≈ c *q sumQ f n := by
  induction n with
  | zero => exact eqv_symm (mul_zero_eqv c)
  | succ m ih =>
    show sumQ (fun k => c *q f k) m +q (c *q f m) ≈ c *q (sumQ f m +q f m)
    exact eqv_trans (add_congr ih (eqv_refl _)) (eqv_symm (left_distrib_eqv c (sumQ f m) (f m)))

theorem sumQ_mul_right (f : Nat → RatQ) (c : RatQ) (n : Nat) :
    sumQ (fun k => f k *q c) n ≈ sumQ f n *q c := by
  have h1 := sumQ_congr n (fun k _ => mul_comm_eqv (f k) c)
  exact eqv_trans (eqv_trans h1 (sumQ_mul_left c f n)) (mul_comm_eqv c (sumQ f n))

theorem sumQ_const (c : RatQ) (n : Nat) :
    sumQ (fun _ => c) n ≈ ofNat n *q c := by
  induction n with
  | zero => exact eqv_symm (zero_mul_eqv c)
  | succ m ih =>
    show sumQ (fun _ => c) m +q c ≈ ofNat (m + 1) *q c
    have hstep : ofNat m *q c +q c ≈ ofNat (m + 1) *q c := by
      have h1 : ofNat m *q c +q one *q c ≈ (ofNat m +q one) *q c :=
        eqv_symm (right_distrib_eqv (ofNat m) one c)
      have h2 : ofNat m +q one ≈ ofNat (m + 1) := by
        unfold eqv add ofNat one ofInt denInt
        simp only [Int.natCast_mul]; omega
      exact eqv_trans (add_congr (eqv_refl _) (eqv_symm (one_mul_eqv c)))
        (eqv_trans h1 (mul_congr h2 (eqv_refl c)))
    exact eqv_trans (add_congr ih (eqv_refl c)) hstep

theorem sumQ_single (f : Nat → RatQ) (n idx : Nat) (hidx : idx < n)
    (hzero : ∀ k, k < n → k ≠ idx → f k ≈ zero) :
    sumQ f n ≈ f idx := by
  induction n with
  | zero => omega
  | succ m ih =>
    by_cases heq : idx = m
    · subst heq
      have hpre := sumQ_zero f idx (fun k hk => hzero k (Nat.lt_succ_of_lt hk) (by omega))
      exact eqv_trans (add_congr hpre (eqv_refl (f idx))) (zero_add_eqv (f idx))
    · have hlt : idx < m := by omega
      have hpre := ih hlt (fun k hk hne => hzero k (Nat.lt_succ_of_lt hk) hne)
      have hlast := hzero m (Nat.lt_succ_self m) (by omega)
      exact eqv_trans (add_congr hpre hlast) (add_zero_eqv (f idx))

theorem sumQ_term_le_sumQ_nonneg (f : Nat → RatQ) (n idx : Nat) (hidx : idx < n)
    (hnn : ∀ k, k < n → zero ≤q f k) :
    f idx ≤q sumQ f n := by
  induction n with
  | zero => omega
  | succ m ih =>
    by_cases heq : idx = m
    · subst heq
      have hpre := sumQ_nonneg idx (fun k hk => hnn k (Nat.lt_succ_of_lt hk))
      exact le_trans (le_of_eqv (eqv_symm (zero_add_eqv (f idx))))
        (add_le_add hpre (le_refl (f idx)))
    · have hlt : idx < m := by omega
      have hpre := ih hlt (fun k hk => hnn k (Nat.lt_succ_of_lt hk))
      have hlast := hnn m (Nat.lt_succ_self m)
      exact le_trans (le_of_eqv (eqv_symm (add_zero_eqv (f idx))))
        (add_le_add hpre hlast)

/-- Exact Cauchy-Schwarz inequality over `0..n-1` in `RatQ` (zero sqrt, pure Init!). -/
theorem sumQ_cauchy_schwarz (a b : Nat → RatQ) (n : Nat) :
    (sumQ (fun k => a k *q b k) n).sq ≤q
      sumQ (fun k => (a k).sq) n *q sumQ (fun k => (b k).sq) n := by
  induction n with
  | zero =>
    show (zero *q zero) ≤q (zero *q zero)
    exact le_refl _
  | succ m ih =>
    let Sa := sumQ (fun k => (a k).sq) m
    let Sb := sumQ (fun k => (b k).sq) m
    let P := sumQ (fun k => a k *q b k) m
    have hcross :
        (ofInt 2 *q P) *q (a m *q b m) ≤q Sa *q (b m).sq +q Sb *q (a m).sq := by
      have hterm : ∀ k, k < m →
          (ofInt 2 *q (a k *q b k)) *q (a m *q b m) ≤q
            (a k).sq *q (b m).sq +q (b k).sq *q (a m).sq := by
        intro k _
        simp only [le, add, mul, sq, ofInt, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul]
        have h2 := int_two_mul_le_sq_add_sq
          ((a k).num * (b m).num * ((b k).den : Int) * ((a m).den : Int))
          ((b k).num * (a m).num * ((a k).den : Int) * ((b m).den : Int))
        have hnn_d : 0 ≤ ((a k).den : Int) * ((b k).den : Int) * (((a m).den : Int) * ((b m).den : Int)) := by
          have d1 := (a k).denInt_pos; have d2 := (b k).denInt_pos
          have d3 := (a m).denInt_pos; have d4 := (b m).denInt_pos
          unfold denInt at d1 d2 d3 d4
          exact Int.mul_nonneg (Int.mul_nonneg (by omega) (by omega))
            (Int.mul_nonneg (by omega) (by omega))
        have hmul := int_mul_le_mul_of_nonneg_right h2 hnn_d
        have hL :
            2 * ((a k).num * (b k).num) * ((a m).num * (b m).num) *
              (↑(a k).den * ↑(a k).den * (↑(b m).den * ↑(b m).den) *
               (↑(b k).den * ↑(b k).den * (↑(a m).den * ↑(a m).den))) =
            2 * ((a k).num * (b m).num * ↑(b k).den * ↑(a m).den) *
                ((b k).num * (a m).num * ↑(a k).den * ↑(b m).den) *
                (↑(a k).den * ↑(b k).den * (↑(a m).den * ↑(b m).den)) := by ac_rfl
        have hR :
            ((a k).num * (a k).num * ((b m).num * (b m).num) *
               (↑(b k).den * ↑(b k).den * (↑(a m).den * ↑(a m).den)) +
             (b k).num * (b k).num * ((a m).num * (a m).num) *
               (↑(a k).den * ↑(a k).den * (↑(b m).den * ↑(b m).den))) *
              (↑(a k).den * ↑(b k).den * (↑(a m).den * ↑(b m).den)) =
            (((a k).num * (b m).num * ↑(b k).den * ↑(a m).den) *
             ((a k).num * (b m).num * ↑(b k).den * ↑(a m).den) +
             ((b k).num * (a m).num * ↑(a k).den * ↑(b m).den) *
             ((b k).num * (a m).num * ↑(a k).den * ↑(b m).den)) *
              (↑(a k).den * ↑(b k).den * (↑(a m).den * ↑(b m).den)) := by
          have q1 : (a k).num * (a k).num * ((b m).num * (b m).num) *
              (↑(b k).den * ↑(b k).den * (↑(a m).den * ↑(a m).den)) =
              ((a k).num * (b m).num * ↑(b k).den * ↑(a m).den) *
              ((a k).num * (b m).num * ↑(b k).den * ↑(a m).den) := by ac_rfl
          have q2 : (b k).num * (b k).num * ((a m).num * (a m).num) *
              (↑(a k).den * ↑(a k).den * (↑(b m).den * ↑(b m).den)) =
              ((b k).num * (a m).num * ↑(a k).den * ↑(b m).den) *
              ((b k).num * (a m).num * ↑(a k).den * ↑(b m).den) := by ac_rfl
          rw [q1, q2]
        rw [hL, hR]
        exact hmul
      have hsum := sumQ_le_sumQ m hterm
      have hSL : (ofInt 2 *q P) *q (a m *q b m) ≈
          sumQ (fun k => (ofInt 2 *q (a k *q b k)) *q (a m *q b m)) m := by
        have s1 := sumQ_mul_left (ofInt 2) (fun k => a k *q b k) m
        have s2 := sumQ_mul_right (fun k => ofInt 2 *q (a k *q b k)) (a m *q b m) m
        exact eqv_symm (eqv_trans s2 (mul_congr s1 (eqv_refl _)))
      have hSR : sumQ (fun k => (a k).sq *q (b m).sq +q (b k).sq *q (a m).sq) m ≈
          Sa *q (b m).sq +q Sb *q (a m).sq := by
        have s1 := sumQ_add (fun k => (a k).sq *q (b m).sq) (fun k => (b k).sq *q (a m).sq) m
        have s2 := sumQ_mul_right (fun k => (a k).sq) (b m).sq m
        have s3 := sumQ_mul_right (fun k => (b k).sq) (a m).sq m
        exact eqv_trans s1 (add_congr s2 s3)
      exact le_trans (le_of_eqv hSL) (le_trans hsum (le_of_eqv hSR))
    have hexpL : (P +q (a m *q b m)).sq ≈
        (P.sq +q (ofInt 2 *q P) *q (a m *q b m)) +q (a m *q b m).sq := by
      simp only [eqv, add, mul, sq, ofInt, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul]
      have h2 : (2 : Int) = 1 + 1 := rfl
      rw [Int.add_mul, Int.mul_add, Int.mul_add, Int.add_mul, Int.add_mul,
          Int.add_mul, Int.add_mul, Int.add_mul, Int.add_mul]
      have t1 : P.num * (↑(a m).den * ↑(b m).den) * (P.num * (↑(a m).den * ↑(b m).den)) *
          (↑P.den * ↑P.den * (↑P.den * (↑(a m).den * ↑(b m).den)) *
            (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den))) =
          P.num * P.num * (↑P.den * (↑(a m).den * ↑(b m).den)) *
            (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den)) *
          (↑P.den * (↑(a m).den * ↑(b m).den) * (↑P.den * (↑(a m).den * ↑(b m).den))) := by ac_rfl
      have t2 : P.num * (↑(a m).den * ↑(b m).den) * ((a m).num * (b m).num * ↑P.den) *
          (↑P.den * ↑P.den * (↑P.den * (↑(a m).den * ↑(b m).den)) *
            (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den))) +
          (a m).num * (b m).num * ↑P.den * (P.num * (↑(a m).den * ↑(b m).den)) *
          (↑P.den * ↑P.den * (↑P.den * (↑(a m).den * ↑(b m).den)) *
            (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den))) =
          2 * P.num * ((a m).num * (b m).num) * (↑P.den * ↑P.den) *
            (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den)) *
          (↑P.den * (↑(a m).den * ↑(b m).den) * (↑P.den * (↑(a m).den * ↑(b m).den))) := by
        rw [h2, Int.add_mul, Int.one_mul, Int.add_mul, Int.add_mul, Int.add_mul, Int.add_mul]
        have e1 : P.num * (↑(a m).den * ↑(b m).den) * ((a m).num * (b m).num * ↑P.den) *
            (↑P.den * ↑P.den * (↑P.den * (↑(a m).den * ↑(b m).den)) *
              (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den))) =
            P.num * ((a m).num * (b m).num) * (↑P.den * ↑P.den) *
              (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den)) *
            (↑P.den * (↑(a m).den * ↑(b m).den) * (↑P.den * (↑(a m).den * ↑(b m).den))) := by ac_rfl
        have e2 : (a m).num * (b m).num * ↑P.den * (P.num * (↑(a m).den * ↑(b m).den)) *
            (↑P.den * ↑P.den * (↑P.den * (↑(a m).den * ↑(b m).den)) *
              (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den))) =
            P.num * ((a m).num * (b m).num) * (↑P.den * ↑P.den) *
              (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den)) *
            (↑P.den * (↑(a m).den * ↑(b m).den) * (↑P.den * (↑(a m).den * ↑(b m).den))) := by ac_rfl
        omega
      have t3 : (a m).num * (b m).num * ↑P.den * ((a m).num * (b m).num * ↑P.den) *
          (↑P.den * ↑P.den * (↑P.den * (↑(a m).den * ↑(b m).den)) *
            (↑(a m).den * ↑(b m).den * (↑(a m).den * ↑(b m).den))) =
          (a m).num * (b m).num * ((a m).num * (b m).num) *
            (↑P.den * ↑P.den * (↑P.den * (↑(a m).den * ↑(b m).den))) *
          (↑P.den * (↑(a m).den * ↑(b m).den) * (↑P.den * (↑(a m).den * ↑(b m).den))) := by ac_rfl
      omega
    have hexpR : (Sa +q (a m).sq) *q (Sb +q (b m).sq) ≈
        (Sa *q Sb +q (Sa *q (b m).sq +q Sb *q (a m).sq)) +q (a m *q b m).sq := by
      have d1 := left_distrib_eqv (Sa +q (a m).sq) Sb (b m).sq
      have d2 := right_distrib_eqv Sa (a m).sq Sb
      have d3 := right_distrib_eqv Sa (a m).sq (b m).sq
      have d4 : (a m).sq *q (b m).sq ≈ (a m *q b m).sq := by
        unfold eqv sq mul denInt; simp only [Int.natCast_mul]; ac_rfl
      have s1 := eqv_trans d1 (add_congr d2 d3)
      -- ((Sa*Sb + am^2*Sb) + (Sa*bm^2 + am^2*bm^2)) ≈ (Sa*Sb + (Sa*bm^2 + Sb*am^2)) + (am*bm)^2
      have s2 : (Sa *q Sb +q (a m).sq *q Sb) +q (Sa *q (b m).sq +q (a m).sq *q (b m).sq) ≈
          (Sa *q Sb +q (Sa *q (b m).sq +q Sb *q (a m).sq)) +q (a m *q b m).sq := by
        have p1 := add_assoc_eqv (Sa *q Sb) ((a m).sq *q Sb) (Sa *q (b m).sq +q (a m).sq *q (b m).sq)
        have p2 : ((a m).sq *q Sb) +q (Sa *q (b m).sq +q (a m).sq *q (b m).sq) ≈
            (Sa *q (b m).sq +q Sb *q (a m).sq) +q (a m *q b m).sq := by
          have q1 := eqv_symm (add_assoc_eqv ((a m).sq *q Sb) (Sa *q (b m).sq) ((a m).sq *q (b m).sq))
          have q2 := add_congr (add_comm_eqv ((a m).sq *q Sb) (Sa *q (b m).sq)) d4
          have q3 := add_congr (add_congr (eqv_refl (Sa *q (b m).sq)) (mul_comm_eqv (a m).sq Sb)) (eqv_refl (a m *q b m).sq)
          exact eqv_trans q1 (eqv_trans q2 q3)
        have p3 := add_congr (eqv_refl (Sa *q Sb)) p2
        have p4 := eqv_symm (add_assoc_eqv (Sa *q Sb) (Sa *q (b m).sq +q Sb *q (a m).sq) (a m *q b m).sq)
        exact eqv_trans (eqv_trans p1 p3) p4
      exact eqv_trans s1 s2
    have hmid : (P.sq +q (ofInt 2 *q P) *q (a m *q b m)) +q (a m *q b m).sq ≤q
        (Sa *q Sb +q (Sa *q (b m).sq +q Sb *q (a m).sq)) +q (a m *q b m).sq :=
      add_le_add (add_le_add ih hcross) (le_refl _)
    exact le_trans (le_of_eqv hexpL) (le_trans hmid (le_of_eqv (eqv_symm hexpR)))

end RatQ

open RatQ

-- =============================================================================
-- PILLAR 1: PREDICTIVE CODING CONSERVATION LAW, UNIVERSAL SKIP-DAG FLOOR,
--           EXACT CESARO / ATTNRES INVERSE, HARDY-BASEL COLLAPSE & GOLDEN CLIFF
-- =============================================================================

/-- Matrix-vector product `(M v)_i = sum_{j < L} M i j * v j`. -/
def matVecQ (M : Nat → Nat → RatQ) (v : Nat → RatQ) (L i : Nat) : RatQ :=
  sumQ (fun j => M i j *q v j) L

/-- Matrix-matrix product `(A B)_{i,j} = sum_{k < L} A i k * B k j`. -/
def matMulQ (A B : Nat → Nat → RatQ) (L i j : Nat) : RatQ :=
  sumQ (fun k => A i k *q B k j) L

/-- Kronecker delta in `RatQ`. -/
def deltaQ (i j : Nat) : RatQ := if i = j then one else zero

/-- Squared Euclidean norm `||v||_2^2 = sum_{i < L} (v i)^2`. -/
def normSqQ (v : Nat → RatQ) (L : Nat) : RatQ :=
  sumQ (fun i => (v i).sq) L

/-- Squared Frobenius norm `||M||_F^2 = sum_{i < L} sum_{j < L} (M i j)^2`. -/
def frobSqQ (M : Nat → Nat → RatQ) (L : Nat) : RatQ :=
  sumQ (fun i => sumQ (fun j => (M i j).sq) L) L

/-- Unit lower-triangular operator of size `L`. -/
def IsUnitLowerTri (D : Nat → Nat → RatQ) (L : Nat) : Prop :=
  (∀ i, i < L → D i i ≈ one) ∧ (∀ i j, i < L → j < L → i < j → D i j ≈ zero)

/-- Diagonal-gauge conjugation `D_tilde(i,j) = (sigma_j / sigma_i) * D(i,j)`. -/
def gaugeConj (D : Nat → Nat → RatQ) (sigma : Nat → RatQ)
    (hpos : ∀ k, 0 < (sigma k).num) (i j : Nat) : RatQ :=
  (sigma j *q invPos (sigma i) (hpos i)) *q D i j

/-- Theorem 1.1: Diagonal precision gauge conjugation preserves matrix inversion
    universally for every depth `L`, every positive gauge `sigma`, and every inverse pair. -/
theorem gaugeConj_preserves_inverse (D Dinv : Nat → Nat → RatQ) (sigma : Nat → RatQ)
    (hpos : ∀ k, 0 < (sigma k).num) (L : Nat)
    (hinv : ∀ i j, i < L → j < L → matMulQ D Dinv L i j ≈ deltaQ i j)
    (i j : Nat) (hi : i < L) (hj : j < L) :
    matMulQ (gaugeConj D sigma hpos) (gaugeConj Dinv sigma hpos) L i j ≈ deltaQ i j := by
  unfold matMulQ gaugeConj
  have hterm : ∀ k, k < L →
      ((sigma k *q invPos (sigma i) (hpos i)) *q D i k) *q
        ((sigma j *q invPos (sigma k) (hpos k)) *q Dinv k j) ≈
      (sigma j *q invPos (sigma i) (hpos i)) *q (D i k *q Dinv k j) := by
    intro k _
    -- Exact telescoping cancellation: sigma(k) * invPos(sigma(k)) ≈ 1
    have hcancel : sigma k *q invPos (sigma k) (hpos k) ≈ one :=
      mul_invPos_eq_one (sigma k) (hpos k)
    have hrearr :
        ((sigma k *q invPos (sigma i) (hpos i)) *q D i k) *q
          ((sigma j *q invPos (sigma k) (hpos k)) *q Dinv k j) ≈
        ((sigma k *q invPos (sigma k) (hpos k)) *q (sigma j *q invPos (sigma i) (hpos i))) *q
          (D i k *q Dinv k j) := by
      unfold eqv mul denInt; simp only [Int.natCast_mul]; ac_rfl
    exact eqv_trans hrearr
      (mul_congr (eqv_trans (mul_congr hcancel (eqv_refl _)) (one_mul_eqv _)) (eqv_refl _))
  have hsum := sumQ_congr L hterm
  have hpull := sumQ_mul_left (sigma j *q invPos (sigma i) (hpos i)) (fun k => D i k *q Dinv k j) L
  have h1 := eqv_trans hsum (eqv_trans hpull (mul_congr (eqv_refl _) (hinv i j hi hj)))
  by_cases hij : i = j
  · subst hij
    unfold deltaQ at *
    simp only [↓reduceIte] at h1 ⊢
    exact eqv_trans h1 (eqv_trans (mul_one_eqv _) (mul_invPos_eq_one (sigma i) (hpos i)))
  · unfold deltaQ at *
    simp only [hij, ↓reduceIte] at h1 ⊢
    exact eqv_trans h1 (mul_zero_eqv _)

/-- Theorem 1.2: For any unit lower-triangular operator `D` and any positive gauge `sigma`,
    the terminal childless vertex column of `D_tilde` has exact unit squared norm `(H_tilde)_{L-1,L-1} = 1`. -/
theorem gaugeConj_last_col_normSq_eq_one (D : Nat → Nat → RatQ) (sigma : Nat → RatQ)
    (hpos : ∀ k, 0 < (sigma k).num) (L : Nat) (hL : 0 < L) (hTri : IsUnitLowerTri D L) :
    sumQ (fun k => (gaugeConj D sigma hpos k (L - 1)).sq) L ≈ one := by
  have hlt : L - 1 < L := by omega
  have hsingle := sumQ_single (fun k => (gaugeConj D sigma hpos k (L - 1)).sq) L (L - 1) hlt (by
    intro k hk hne
    have hkl : k < L - 1 := by omega
    have hzero : D k (L - 1) ≈ zero := hTri.2 k (L - 1) hk hlt hkl
    unfold gaugeConj sq
    have h0 : (sigma (L - 1) *q invPos (sigma k) (hpos k)) *q D k (L - 1) ≈ zero :=
      eqv_trans (mul_congr (eqv_refl _) hzero) (mul_zero_eqv _)
    exact eqv_trans (mul_congr h0 h0) (mul_zero_eqv _))
  have hdiag : gaugeConj D sigma hpos (L - 1) (L - 1) ≈ one := by
    unfold gaugeConj
    have h1 := mul_invPos_eq_one (sigma (L - 1)) (hpos (L - 1))
    have h2 := hTri.1 (L - 1) hlt
    exact eqv_trans (mul_congr h1 h2) (mul_one_eqv one)
  exact eqv_trans hsingle (eqv_trans (mul_congr hdiag hdiag) (mul_one_eqv one))

/-- Theorem 1.3: Universal Conditioning-Dynamic-Range Conservation Law.
    For ANY unit lower-triangular operator `D` of depth `L >= 1` with end-to-end gain
    `G = D^{-1}(L-1, 0)`, ANY positive diagonal precision gauge `sigma`, and ANY spectral
    bounds `lmax >= ||D_tilde e_{L-1}||_2^2` and `0 < lmin` with `lmin * ||D_tilde^{-1} e_0||_2^2 <= 1`:
      `(lmax / lmin) * (sigma_{L-1} / sigma_0)^2 >= G^2`. -/
theorem pc_conservation_law_universal
    (D Dinv : Nat → Nat → RatQ) (sigma : Nat → RatQ)
    (hpos : ∀ k, 0 < (sigma k).num) (L : Nat) (hL : 0 < L)
    (hTri : IsUnitLowerTri D L)
    (lmax lmin : RatQ) (hlmin_pos : zero <q lmin)
    (hlmax : sumQ (fun k => (gaugeConj D sigma hpos k (L - 1)).sq) L ≤q lmax)
    (hlmin : lmin *q sumQ (fun i => (gaugeConj Dinv sigma hpos i 0).sq) L ≤q one) :
    (Dinv (L - 1) 0).sq ≤q
      (lmax *q invPos lmin (num_pos_of_pos hlmin_pos)) *q
        (sigma (L - 1) *q invPos (sigma 0) (hpos 0)).sq := by
  -- Step 1: lmax >= 1 (since terminal column norm squared = 1)
  have h1_le_lmax : one ≤q lmax :=
    le_trans (le_of_eqv (eqv_symm (gaugeConj_last_col_normSq_eq_one D sigma hpos L hL hTri))) hlmax
  -- Step 2: corner entry squared <= col 0 norm squared
  have hcorner_le_col0 : (gaugeConj Dinv sigma hpos (L - 1) 0).sq ≤q
      sumQ (fun i => (gaugeConj Dinv sigma hpos i 0).sq) L :=
    sumQ_term_le_sumQ_nonneg (fun i => (gaugeConj Dinv sigma hpos i 0).sq) L (L - 1)
      (by omega) (fun _ _ => sq_nonneg _)
  -- Step 3: lmin * corner^2 <= 1 => corner^2 <= 1 / lmin <= lmax / lmin
  have hlmin_corner : lmin *q (gaugeConj Dinv sigma hpos (L - 1) 0).sq ≤q one :=
    le_trans (mul_le_mul_of_nonneg_left hcorner_le_col0 (le_of_lt hlmin_pos)) hlmin
  have hinv_lmin_pos : zero <q invPos lmin (num_pos_of_pos hlmin_pos) :=
    invPos_pos lmin (num_pos_of_pos hlmin_pos)
  have hcorner_le_inv_lmin : (gaugeConj Dinv sigma hpos (L - 1) 0).sq ≤q
      invPos lmin (num_pos_of_pos hlmin_pos) := by
    have hstep := mul_le_mul_of_nonneg_left hlmin_corner (le_of_lt hinv_lmin_pos)
    have hL_eq : invPos lmin (num_pos_of_pos hlmin_pos) *q
        (lmin *q (gaugeConj Dinv sigma hpos (L - 1) 0).sq) ≈
        (gaugeConj Dinv sigma hpos (L - 1) 0).sq :=
      eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
        (eqv_trans (mul_congr (invPos_mul_eq_one lmin _) (eqv_refl _)) (one_mul_eqv _))
    have hR_eq : invPos lmin (num_pos_of_pos hlmin_pos) *q one ≈
        invPos lmin (num_pos_of_pos hlmin_pos) := mul_one_eqv _
    exact le_trans (le_of_eqv (eqv_symm hL_eq)) (le_trans hstep (le_of_eqv hR_eq))
  have hcorner_le_kappa : (gaugeConj Dinv sigma hpos (L - 1) 0).sq ≤q
      lmax *q invPos lmin (num_pos_of_pos hlmin_pos) :=
    le_trans hcorner_le_inv_lmin
      (le_trans (le_of_eqv (eqv_symm (one_mul_eqv _)))
        (mul_le_mul_of_nonneg_right h1_le_lmax (le_of_lt hinv_lmin_pos)))
  let ratio := sigma (L - 1) *q invPos (sigma 0) (hpos 0)
  have hmul := mul_le_mul_of_nonneg_right hcorner_le_kappa (sq_nonneg ratio)
  have hcancel : (gaugeConj Dinv sigma hpos (L - 1) 0).sq *q ratio.sq ≈ (Dinv (L - 1) 0).sq := by
    unfold gaugeConj sq
    have hcan1 : sigma 0 *q invPos (sigma 0) (hpos 0) ≈ one := mul_invPos_eq_one _ _
    have hcan2 : sigma (L - 1) *q invPos (sigma (L - 1)) (hpos (L - 1)) ≈ one := mul_invPos_eq_one _ _
    have hlin : ((sigma 0 *q invPos (sigma (L - 1)) (hpos (L - 1))) *q Dinv (L - 1) 0) *q ratio ≈
        Dinv (L - 1) 0 := by
      have hre : ((sigma 0 *q invPos (sigma (L - 1)) (hpos (L - 1))) *q Dinv (L - 1) 0) *q
          (sigma (L - 1) *q invPos (sigma 0) (hpos 0)) ≈
          ((sigma 0 *q invPos (sigma 0) (hpos 0)) *q
            (sigma (L - 1) *q invPos (sigma (L - 1)) (hpos (L - 1)))) *q Dinv (L - 1) 0 := by
        unfold eqv mul denInt; simp only [Int.natCast_mul]; ac_rfl
      exact eqv_trans hre
        (eqv_trans (mul_congr (eqv_trans (mul_congr hcan1 hcan2) (mul_one_eqv one)) (eqv_refl _))
          (one_mul_eqv _))
    have hsq_re :
        (((sigma 0 *q invPos (sigma (L - 1)) (hpos (L - 1))) *q Dinv (L - 1) 0) *q
         ((sigma 0 *q invPos (sigma (L - 1)) (hpos (L - 1))) *q Dinv (L - 1) 0)) *q (ratio *q ratio) ≈
        (((sigma 0 *q invPos (sigma (L - 1)) (hpos (L - 1))) *q Dinv (L - 1) 0) *q ratio) *q
        (((sigma 0 *q invPos (sigma (L - 1)) (hpos (L - 1))) *q Dinv (L - 1) 0) *q ratio) := by
      unfold eqv mul denInt; simp only [Int.natCast_mul]; ac_rfl
    exact eqv_trans hsq_re (mul_congr hlin hlin)
  exact le_trans (le_of_eqv (eqv_symm hcancel)) hmul

/-- Uniform serial chain `D_chain(i, i) = 1`, `D_chain(i, i-1) = -g`, else `0`. -/
def serialChainD (g : RatQ) (i j : Nat) : RatQ :=
  if i = j then one else if j + 1 = i then neg g else zero

/-- Exact closed-form inverse `D_chain^{-1}(i, j) = g^{i - j}` for `j <= i`, else `0`. -/
def serialChainDinv (g : RatQ) (i j : Nat) : RatQ :=
  if j ≤ i then powNat g (i - j) else zero

theorem serialChainD_unit_lower_tri (g : RatQ) (L : Nat) :
    IsUnitLowerTri (serialChainD g) L := by
  constructor
  · intro i _; unfold serialChainD; simp only [↓reduceIte]; exact eqv_refl one
  · intro i j _ _ hij
    unfold serialChainD
    have h1 : i ≠ j := by omega
    have h2 : ¬ (j + 1 = i) := by omega
    simp only [h1, h2, ↓reduceIte]
    exact eqv_refl zero

/-- Theorem 1.4: Exact serial-chain inverse `D_chain * D_chain^{-1} = I` for ALL `L` and ALL `g`. -/
theorem serialChain_exact_inverse (g : RatQ) (L i j : Nat) (hi : i < L) (hj : j < L) :
    matMulQ (serialChainD g) (serialChainDinv g) L i j ≈ deltaQ i j := by
  unfold matMulQ
  by_cases hi0 : i = 0
  · subst hi0
    have hs := sumQ_single (fun k => serialChainD g 0 k *q serialChainDinv g k j) L 0 hi (by
      intro k _ hne
      unfold serialChainD
      have h1 : (0 : Nat) ≠ k := by omega
      simp [h1]
      exact zero_mul_eqv _)
    apply eqv_trans hs
    unfold serialChainD serialChainDinv deltaQ
    simp only [↓reduceIte]
    by_cases hj0 : j = 0
    · subst hj0; simp only [Nat.le_refl, ↓reduceIte, Nat.sub_self, powNat]
      exact mul_one_eqv one
    · have h1 : ¬ (j ≤ 0) := by omega
      have h2 : ¬ (0 = j) := by omega
      simp only [h1, h2, ↓reduceIte]
      exact mul_zero_eqv one
  · -- For i >= 1, only k = i and k = i - 1 can have nonzero D(i, k)
    have hterm : ∀ k, k < L →
        serialChainD g i k *q serialChainDinv g k j ≈
        (if k = i then serialChainDinv g i j
         else if k = i - 1 then neg g *q serialChainDinv g (i - 1) j
         else zero) := by
      intro k _
      by_cases hki : k = i
      · rw [hki]; unfold serialChainD; simp only [↓reduceIte]; exact one_mul_eqv _
      · by_cases hkip : k = i - 1
        · rw [hkip]
          unfold serialChainD
          have hne : i ≠ i - 1 := by omega
          have hpred : (i - 1) + 1 = i := by omega
          have hne2 : ¬ (i - 1 = i) := by omega
          simp only [hne, hpred, hne2, ↓reduceIte]; exact eqv_refl _
        · unfold serialChainD
          have h1 : i ≠ k := by omega
          have h2 : ¬ (k + 1 = i) := by omega
          simp only [h1, h2, hki, hkip, ↓reduceIte]
          exact zero_mul_eqv _
    have hsplit : sumQ (fun k =>
        if k = i then serialChainDinv g i j
        else if k = i - 1 then neg g *q serialChainDinv g (i - 1) j
        else zero) L ≈
        serialChainDinv g i j +q (neg g *q serialChainDinv g (i - 1) j) := by
      have hde : ∀ k, k < L →
          (if k = i then serialChainDinv g i j
           else if k = i - 1 then neg g *q serialChainDinv g (i - 1) j
           else zero) ≈
          (if k = i then serialChainDinv g i j else zero) +q
          (if k = i - 1 then neg g *q serialChainDinv g (i - 1) j else zero) := by
        intro k _
        by_cases hki : k = i
        · rw [hki]
          have hne : ¬ (i = i - 1) := by omega
          simp only [hne, ↓reduceIte]; exact eqv_symm (add_zero_eqv _)
        · by_cases hkip : k = i - 1
          · rw [hkip]
            have hne : ¬ (i - 1 = i) := by omega
            simp only [hne, ↓reduceIte]; exact eqv_symm (zero_add_eqv _)
          · simp only [hki, hkip, ↓reduceIte]; exact eqv_symm (add_zero_eqv zero)
      have hs1 := sumQ_congr L hde
      have hs2 := sumQ_add (fun k => if k = i then serialChainDinv g i j else zero)
        (fun k => if k = i - 1 then neg g *q serialChainDinv g (i - 1) j else zero) L
      have ha := sumQ_single (fun k => if k = i then serialChainDinv g i j else zero) L i hi
        (fun k _ hne => by simp only [hne, ↓reduceIte]; exact eqv_refl zero)
      have hb := sumQ_single (fun k => if k = i - 1 then neg g *q serialChainDinv g (i - 1) j else zero)
        L (i - 1) (by omega)
        (fun k _ hne => by simp only [hne, ↓reduceIte]; exact eqv_refl zero)
      simp only [↓reduceIte] at ha hb
      exact eqv_trans hs1 (eqv_trans hs2 (add_congr ha hb))
    apply eqv_trans (sumQ_congr L hterm)
    apply eqv_trans hsplit
    by_cases hij : i = j
    · subst hij
      unfold serialChainDinv deltaQ
      have hnot : ¬ (i ≤ i - 1) := by omega
      simp only [Nat.le_refl, Nat.sub_self, powNat, hnot, ↓reduceIte]
      exact eqv_trans (add_congr (eqv_refl one) (mul_zero_eqv _)) (add_zero_eqv one)
    · by_cases hji : j < i
      · unfold serialChainDinv deltaQ
        have hle1 : j ≤ i := by omega
        have hle2 : j ≤ i - 1 := by omega
        have hsub : i - j = (i - 1 - j) + 1 := by omega
        simp only [hle1, hle2, hij, ↓reduceIte, hsub, powNat]
        have hneg : neg g *q powNat g (i - 1 - j) ≈ neg (powNat g (i - 1 - j) *q g) := by
          simp only [eqv, neg, mul, denInt, Int.natCast_mul]
          rw [Int.neg_mul, Int.neg_mul, Int.neg_mul]
          have : g.num * (powNat g (i - 1 - j)).num * (↑(powNat g (i - 1 - j)).den * ↑g.den) =
                 (powNat g (i - 1 - j)).num * g.num * (↑g.den * ↑(powNat g (i - 1 - j)).den) := by ac_rfl
          rw [this]
        exact eqv_trans (add_congr (eqv_refl _) hneg) (add_neg_self_eqv _)
      · unfold serialChainDinv deltaQ
        have h1 : ¬ (j ≤ i) := by omega
        have h2 : ¬ (j ≤ i - 1) := by omega
        simp only [h1, h2, hij, ↓reduceIte]
        exact eqv_trans (add_congr (eqv_refl zero) (mul_zero_eqv _)) (add_zero_eqv zero)

/-- Theorem 1.5: Exponential conservation bound on uniform serial chain `G = g^{L-1}`. -/
theorem pc_conservation_serial_chain (g : RatQ) (sigma : Nat → RatQ)
    (hpos : ∀ k, 0 < (sigma k).num) (L : Nat) (hL : 0 < L)
    (lmax lmin : RatQ) (hlmin_pos : zero <q lmin)
    (hlmax : sumQ (fun k => (gaugeConj (serialChainD g) sigma hpos k (L - 1)).sq) L ≤q lmax)
    (hlmin : lmin *q sumQ (fun i => (gaugeConj (serialChainDinv g) sigma hpos i 0).sq) L ≤q one) :
    (powNat g (L - 1)).sq ≤q
      (lmax *q invPos lmin (num_pos_of_pos hlmin_pos)) *q
        (sigma (L - 1) *q invPos (sigma 0) (hpos 0)).sq := by
  have h := pc_conservation_law_universal (serialChainD g) (serialChainDinv g) sigma hpos L hL
    (serialChainD_unit_lower_tri g L) lmax lmin hlmin_pos hlmax hlmin
  unfold serialChainDinv at h
  simp only [Nat.zero_le, Nat.sub_zero, ↓reduceIte] at h
  exact h

-- -----------------------------------------------------------------------------
-- PILLAR 1B: UNIVERSAL POSITIVE EQUILIBRATED SKIP-DAG FLOOR (kappa >= L)
--            REFUTING O(log L) HEAVY-BALL CONJECTURE
-- -----------------------------------------------------------------------------

/-- A unit lower-triangular DAG operator is equilibrated if row 0 sums to 1
    and every subsequent row `1 <= i < L` has exact zero row sum (`D * 1 = e_0`). -/
def IsEquilibratedDAG (D : Nat → Nat → RatQ) (L : Nat) : Prop :=
  IsUnitLowerTri D L ∧
  (∀ i, 1 ≤ i → i < L → sumQ (fun j => D i j) L ≈ zero)

/-- Theorem 1.6: On ANY equilibrated DAG of ANY topology and depth `L >= 1`,
    `D * 1 = e_0`, so `||D * 1||_2^2 = 1` while `||1||_2^2 = L`. -/
theorem equilibrated_dag_D_ones_normSq_eq_one (D : Nat → Nat → RatQ) (L : Nat) (hL : 0 < L)
    (hEq : IsEquilibratedDAG D L) :
    normSqQ (matVecQ D (fun _ => one) L) L ≈ one := by
  unfold normSqQ matVecQ
  have hrow0 : sumQ (fun j => D 0 j *q one) L ≈ one := by
    have h1 := sumQ_congr L (fun j _ => mul_one_eqv (D 0 j))
    have h2 := sumQ_single (fun j => D 0 j) L 0 hL
      (fun j hj hne => hEq.1.2 0 j hL hj (by omega))
    exact eqv_trans h1 (eqv_trans h2 (hEq.1.1 0 hL))
  have hsingle := sumQ_single (fun i => (sumQ (fun j => D i j *q one) L).sq) L 0 hL (by
    intro i hi hne
    have hi1 : 1 ≤ i := by omega
    have hrow : sumQ (fun j => D i j *q one) L ≈ zero :=
      eqv_trans (sumQ_congr L (fun j _ => mul_one_eqv (D i j))) (hEq.2 i hi1 hi)
    unfold sq
    exact eqv_trans (mul_congr hrow hrow) (mul_zero_eqv zero))
  exact eqv_trans hsingle (eqv_trans (mul_congr hrow0 hrow0) (mul_one_eqv one))

theorem ones_normSq_eq_L (L : Nat) :
    normSqQ (fun _ => one) L ≈ ofNat L := by
  unfold normSqQ sq
  have h1 := sumQ_congr L (fun _ _ => mul_one_eqv one)
  exact eqv_trans h1 (eqv_trans (sumQ_const one L) (mul_one_eqv (ofNat L)))

theorem equilibrated_dag_H00_ge_one (D : Nat → Nat → RatQ) (L : Nat) (hL : 0 < L)
    (hEq : IsEquilibratedDAG D L) :
    one ≤q sumQ (fun k => (D k 0).sq) L := by
  have hterm := sumQ_term_le_sumQ_nonneg (fun k => (D k 0).sq) L 0 hL (fun _ _ => sq_nonneg _)
  have h00 : (D 0 0).sq ≈ one :=
    eqv_trans (mul_congr (hEq.1.1 0 hL) (hEq.1.1 0 hL)) (mul_one_eqv one)
  exact le_trans (le_of_eqv (eqv_symm h00)) hterm

/-- Theorem 1.7 (Universal Positive Equilibrated Skip-DAG Lower Bound):
    For EVERY equilibrated DAG of ANY topology (serial, 2-skip, dyadic, or complete `AttnRes`),
    and ANY spectral bounds `lmax >= H_{0,0}` and `0 < lmin <= ||D 1||_2^2 / ||1||_2^2 = 1/L`:
      `kappa(H) = lmax / lmin >= H_{0,0} * L >= L`.
    Unconditionally refutes `O(log L)` heavy-ball scaling (forcing `T_HB >= Omega(sqrt(L))`). -/
theorem skip_dag_universal_kappa_ge_L (D : Nat → Nat → RatQ) (L : Nat) (hL : 0 < L)
    (hEq : IsEquilibratedDAG D L)
    (lmax lmin : RatQ) (hlmin_pos : zero <q lmin)
    (hlmax : sumQ (fun k => (D k 0).sq) L ≤q lmax)
    (hlmin : lmin *q normSqQ (fun _ => one) L ≤q normSqQ (matVecQ D (fun _ => one) L) L) :
    ofNat L ≤q lmax *q invPos lmin (num_pos_of_pos hlmin_pos) := by
  have h1_le_lmax : one ≤q lmax := le_trans (equilibrated_dag_H00_ge_one D L hL hEq) hlmax
  have hlmin_L_le_one : lmin *q ofNat L ≤q one :=
    le_trans (le_of_eqv (mul_congr (eqv_refl lmin) (eqv_symm (ones_normSq_eq_L L))))
      (le_trans hlmin (le_of_eqv (equilibrated_dag_D_ones_normSq_eq_one D L hL hEq)))
  have hinv_pos := invPos_pos lmin (num_pos_of_pos hlmin_pos)
  have hL_le_inv : ofNat L ≤q invPos lmin (num_pos_of_pos hlmin_pos) := by
    have hstep := mul_le_mul_of_nonneg_left hlmin_L_le_one (le_of_lt hinv_pos)
    have hL_eq : invPos lmin (num_pos_of_pos hlmin_pos) *q (lmin *q ofNat L) ≈ ofNat L :=
      eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
        (eqv_trans (mul_congr (invPos_mul_eq_one lmin _) (eqv_refl _)) (one_mul_eqv _))
    exact le_trans (le_of_eqv (eqv_symm hL_eq))
      (le_trans hstep (le_of_eqv (mul_one_eqv _)))
  exact le_trans hL_le_inv
    (le_trans (le_of_eqv (eqv_symm (one_mul_eqv _)))
      (mul_le_mul_of_nonneg_right h1_le_lmax (le_of_lt hinv_pos)))

-- -----------------------------------------------------------------------------
-- PILLAR 1C: EXACT SERIAL-CHAIN LINEAR-RAMP BOUND (kappa >= (L+1)(2L+1)/6)
-- -----------------------------------------------------------------------------

/-- Exact Faulhaber identity `6 * sum_{i=0}^{L-1} (i+1)^2 = L * (L+1) * (2*L+1)` for ALL `L`. -/
def sumSqNat : Nat → Nat
  | 0 => 0
  | n + 1 => sumSqNat n + (n + 1) * (n + 1)

theorem faulhaber_sum_sq_exact (L : Nat) :
    6 * sumSqNat L = L * (L + 1) * (2 * L + 1) := by
  induction L with
  | zero => rfl
  | succ m ih =>
    unfold sumSqNat
    rw [Nat.mul_add, ih]
    have hL : m * (m + 1) * (2 * m + 1) + 6 * ((m + 1) * (m + 1)) =
        (m + 1) * (m * (2 * m + 1) + 6 * (m + 1)) := by
      have e1 : m * (m + 1) * (2 * m + 1) = (m + 1) * (m * (2 * m + 1)) := by ac_rfl
      have e2 : 6 * ((m + 1) * (m + 1)) = (m + 1) * (6 * (m + 1)) := by ac_rfl
      rw [e1, e2, ← Nat.mul_add]
    have hR : (m + 1) * (m + 1 + 1) * (2 * (m + 1) + 1) =
        (m + 1) * ((m + 2) * (2 * m + 3)) := by
      rw [Nat.mul_assoc]
      have : 2 * (m + 1) + 1 = 2 * m + 3 := by omega
      rw [this]
    have hmid : m * (2 * m + 1) + 6 * (m + 1) = (m + 2) * (2 * m + 3) := by
      rw [Nat.mul_add, Nat.mul_add, Nat.add_mul, Nat.mul_add, Nat.mul_add]
      have : m * (2 * m) = 2 * (m * m) := by ac_rfl
      omega
    rw [hL, hR, hmid]

/-- Linear ramp vector `v(i) = i + 1`. -/
def rampVec (i : Nat) : RatQ := ofNat (i + 1)

theorem serialChain_ramp_image_eq_one (L i : Nat) (hi : i < L) :
    matVecQ (serialChainD one) rampVec L i ≈ one := by
  unfold matVecQ
  by_cases hi0 : i = 0
  · subst hi0
    have hs := sumQ_single (fun j => serialChainD one 0 j *q rampVec j) L 0 hi (by
      intro j _ hne
      unfold serialChainD
      have h1 : (0 : Nat) ≠ j := by omega
      simp [h1]
      exact zero_mul_eqv _)
    apply eqv_trans hs
    unfold serialChainD rampVec; simp only [↓reduceIte]
    exact mul_one_eqv one
  · have hde : ∀ j, j < L →
        serialChainD one i j *q rampVec j ≈
        (if j = i then ofNat (i + 1) else zero) +q
        (if j = i - 1 then neg (ofNat i) else zero) := by
      intro j _
      by_cases hji : j = i
      · rw [hji]
        have hne : ¬ (i = i - 1) := by omega
        unfold serialChainD rampVec
        simp only [hne, ↓reduceIte]
        exact eqv_trans (one_mul_eqv _) (eqv_symm (add_zero_eqv _))
      · by_cases hjip : j = i - 1
        · rw [hjip]
          have h1 : i ≠ i - 1 := by omega
          have h2 : (i - 1) + 1 = i := by omega
          have h3 : ¬ (i - 1 = i) := by omega
          unfold serialChainD rampVec
          simp only [h1, h2, h3, ↓reduceIte]
          have hn : neg one *q ofNat i ≈ neg (ofNat i) := by
            simp only [eqv, neg, mul, one, ofInt, ofNat, denInt, Int.natCast_mul, Int.natCast_one]
            omega
          exact eqv_trans hn (eqv_symm (zero_add_eqv _))
        · unfold serialChainD
          have h1 : i ≠ j := by omega
          have h2 : ¬ (j + 1 = i) := by omega
          simp only [h1, h2, hji, hjip, ↓reduceIte]
          exact eqv_trans (zero_mul_eqv _) (eqv_symm (add_zero_eqv zero))
    have hs1 := sumQ_congr L hde
    have hs2 := sumQ_add (fun j => if j = i then ofNat (i + 1) else zero)
      (fun j => if j = i - 1 then neg (ofNat i) else zero) L
    have ha := sumQ_single (fun j => if j = i then ofNat (i + 1) else zero) L i hi
      (fun j _ hne => by simp only [hne, ↓reduceIte]; exact eqv_refl zero)
    have hb := sumQ_single (fun j => if j = i - 1 then neg (ofNat i) else zero) L (i - 1)
      (by omega) (fun j _ hne => by simp only [hne, ↓reduceIte]; exact eqv_refl zero)
    simp only [↓reduceIte] at ha hb
    have hsub : ofNat (i + 1) +q neg (ofNat i) ≈ one := by
      simp only [eqv, add, neg, ofNat, one, ofInt, denInt, Int.natCast_mul, Int.natCast_one]; omega
    exact eqv_trans hs1 (eqv_trans hs2 (eqv_trans (add_congr ha hb) hsub))

theorem rampVec_normSq_eq_sumSqNat (L : Nat) :
    normSqQ rampVec L ≈ ofNat (sumSqNat L) := by
  unfold normSqQ
  induction L with
  | zero => exact eqv_refl zero
  | succ m ih =>
    unfold sumQ sumSqNat
    have hterm : (rampVec m).sq ≈ ofNat ((m + 1) * (m + 1)) := by
      simp only [eqv, sq, mul, rampVec, ofNat, denInt, Int.natCast_mul, Int.natCast_one]; omega
    have hadd : ofNat (sumSqNat m) +q ofNat ((m + 1) * (m + 1)) ≈
        ofNat (sumSqNat m + (m + 1) * (m + 1)) := by
      simp only [eqv, add, ofNat, denInt, Int.natCast_mul, Int.natCast_one]; omega
    exact eqv_trans (add_congr ih hterm) hadd

/-- Theorem 1.8 (Exact Serial-Chain Quadratic Ramp Barrier):
    For ALL `L >= 1`, the linear ramp `v_i = i + 1` satisfies
      `||D_chain v||_2^2 / ||v||_2^2 = 6 / ((L + 1) * (2L + 1))`,
    hence `lmin <= 6 / ((L + 1) * (2L + 1))` and `kappa(H_chain) >= (L + 1) * (2L + 1) / 6 = Omega(L^2)`. -/
theorem serial_chain_ramp_kappa_quadratic (L : Nat) (hL : 0 < L)
    (lmax lmin : RatQ) (hlmin_pos : zero <q lmin)
    (hlmax : one ≤q lmax)
    (hlmin : lmin *q normSqQ rampVec L ≤q normSqQ (matVecQ (serialChainD one) rampVec L) L) :
    mkQ (((L + 1) * (2 * L + 1) : Nat) : Int) 6 (by omega) ≤q
      lmax *q invPos lmin (num_pos_of_pos hlmin_pos) := by
  have hnum : normSqQ (matVecQ (serialChainD one) rampVec L) L ≈ ofNat L := by
    unfold normSqQ
    have h1 := sumQ_congr L (fun i hi => by
      have hi1 := serialChain_ramp_image_eq_one L i hi
      exact eqv_trans (mul_congr hi1 hi1) (mul_one_eqv one))
    exact eqv_trans h1 (eqv_trans (sumQ_const one L) (mul_one_eqv (ofNat L)))
  have hden := rampVec_normSq_eq_sumSqNat L
  have hfaul := faulhaber_sum_sq_exact L
  have hlmin_s : lmin *q ofNat (sumSqNat L) ≤q ofNat L :=
    le_trans (le_of_eqv (mul_congr (eqv_refl lmin) (eqv_symm hden)))
      (le_trans hlmin (le_of_eqv hnum))
  have hmul_ratio : lmin *q mkQ (((L + 1) * (2 * L + 1) : Nat) : Int) 6 (by omega) ≤q one := by
    simp only [le, mul, mkQ, ofNat, one, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
               Int.one_mul, Int.mul_one] at hlmin_s ⊢
    have hLpos : (0 : Int) < (L : Int) := by omega
    have hfaulI : (6 : Int) * (sumSqNat L : Int) = (L : Int) * ((L + 1 : Nat) : Int) * ((2 * L + 1 : Nat) : Int) := by
      have hcast : ((6 * sumSqNat L : Nat) : Int) = ((L * (L + 1) * (2 * L + 1) : Nat) : Int) :=
        congrArg Nat.cast hfaul
      simp only [Int.natCast_mul] at hcast
      exact hcast
    apply int_le_of_mul_le_mul_pos_right hLpos
    have h6 := int_mul_le_mul_of_nonneg_left hlmin_s (show (0 : Int) ≤ 6 by omega)
    have eL : lmin.num * (((L + 1 : Nat) : Int) * ((2 * L + 1 : Nat) : Int)) * (L : Int) =
        6 * (lmin.num * (sumSqNat L : Int)) := by
      calc lmin.num * (((L + 1 : Nat) : Int) * ((2 * L + 1 : Nat) : Int)) * (L : Int)
          = lmin.num * ((L : Int) * ((L + 1 : Nat) : Int) * ((2 * L + 1 : Nat) : Int)) := by ac_rfl
        _ = lmin.num * (6 * (sumSqNat L : Int)) := by rw [← hfaulI]
        _ = 6 * (lmin.num * (sumSqNat L : Int)) := by ac_rfl
    have eR : (lmin.den : Int) * (6 : Nat) * (L : Int) = 6 * ((L : Int) * (lmin.den : Int)) := by
      change (lmin.den : Int) * 6 * (L : Int) = 6 * ((L : Int) * (lmin.den : Int))
      ac_rfl
    rw [eL, eR]
    exact h6
  have hinv_pos := invPos_pos lmin (num_pos_of_pos hlmin_pos)
  have hq_le_inv : mkQ (((L + 1) * (2 * L + 1) : Nat) : Int) 6 (by omega) ≤q
      invPos lmin (num_pos_of_pos hlmin_pos) := by
    have hstep := mul_le_mul_of_nonneg_left hmul_ratio (le_of_lt hinv_pos)
    have hL_eq : invPos lmin (num_pos_of_pos hlmin_pos) *q
        (lmin *q mkQ (((L + 1) * (2 * L + 1) : Nat) : Int) 6 (by omega)) ≈
        mkQ (((L + 1) * (2 * L + 1) : Nat) : Int) 6 (by omega) :=
      eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
        (eqv_trans (mul_congr (invPos_mul_eq_one lmin _) (eqv_refl _)) (one_mul_eqv _))
    exact le_trans (le_of_eqv (eqv_symm hL_eq))
      (le_trans hstep (le_of_eqv (mul_one_eqv _)))
  exact le_trans hq_le_inv
    (le_trans (le_of_eqv (eqv_symm (one_mul_eqv _)))
      (mul_le_mul_of_nonneg_right hlmax (le_of_lt hinv_pos)))

-- -----------------------------------------------------------------------------
-- PILLAR 1D: EXACT CESARO / ATTNRES CLOSED-FORM INVERSE, DISCRETE HARDY'S
--            INEQUALITY, ELEMENTARY BASEL BOUND & LINEAR CONDITIONING COLLAPSE
-- -----------------------------------------------------------------------------

/-- Equilibrated complete `AttnRes` (discrete Cesaro) incidence operator:
    `D(i, i) = 1`, `D(i, j) = -1/i` for `j < i`, else `0`. -/
def cesaroD (i j : Nat) : RatQ :=
  if i = j then one
  else if h : j < i then mkQ (-1) i (by omega)
  else zero

/-- Exact closed-form inverse of `cesaroD`:
    `D^{-1}(i, i) = 1`, `D^{-1}(i, 0) = 1` (`i >= 1`), `D^{-1}(i, j) = 1/(j+1)` (`1 <= j < i`). -/
def cesaroDinv (i j : Nat) : RatQ :=
  if i = j then one
  else if j < i then (if j = 0 then one else mkQ 1 (j + 1) (Nat.succ_pos j))
  else zero

/-- Theorem 1.9: `cesaroD` is a valid equilibrated DAG for every depth `L`. -/
theorem cesaroD_is_equilibrated (L : Nat) : IsEquilibratedDAG cesaroD L := by
  refine ⟨⟨?_, ?_⟩, ?_⟩
  · intro i _; unfold cesaroD; simp only [↓reduceIte]; exact eqv_refl one
  · intro i j _ _ hij
    unfold cesaroD
    have h1 : i ≠ j := by omega
    have h2 : ¬ (j < i) := by omega
    simp only [h1, h2, ↓reduceDIte, ↓reduceIte]; exact eqv_refl zero
  · intro i hi1 hiL
    -- Split sum_{j=0}^{L-1} cesaroD i j = sum_{j=0}^{i-1} (-1/i) + 1 + 0 = 0
    have hsplit : ∀ n, i < n → sumQ (fun j => cesaroD i j) n ≈ zero := by
      intro n
      induction n with
      | zero => omega
      | succ m ih =>
        intro him
        by_cases hmi : m = i
        · subst hmi
          show sumQ (fun j => cesaroD m j) m +q cesaroD m m ≈ zero
          have hpre : sumQ (fun j => cesaroD m j) m ≈
              ofNat m *q mkQ (-1) m (by omega) := by
            have hcon : sumQ (fun j => cesaroD m j) m ≈
                sumQ (fun _ => mkQ (-1) m (by omega)) m :=
              sumQ_congr m (fun j hj => by
                unfold cesaroD
                have hne : m ≠ j := by omega
                simp only [hne, hj, ↓reduceDIte, ↓reduceIte]; exact eqv_refl _)
            exact eqv_trans hcon (sumQ_const _ m)
          have hdiag : cesaroD m m ≈ one := by
            unfold cesaroD; simp only [↓reduceIte]; exact eqv_refl one
          have hzero : ofNat m *q mkQ (-1) m (by omega) +q one ≈ zero := by
            simp only [eqv, add, mul, ofNat, mkQ, one, zero, ofInt, denInt,
                       Int.natCast_mul, Int.natCast_one, Int.one_mul, Int.mul_one, Int.zero_mul]
            omega
          exact eqv_trans (add_congr hpre hdiag) hzero
        · have hlt : i < m := by omega
          show sumQ (fun j => cesaroD i j) m +q cesaroD i m ≈ zero
          have hlast : cesaroD i m ≈ zero := by
            unfold cesaroD
            have h1 : i ≠ m := by omega
            have h2 : ¬ (m < i) := by omega
            simp only [h1, h2, ↓reduceDIte, ↓reduceIte]; exact eqv_refl zero
          exact eqv_trans (add_congr (ih hlt) hlast) (add_zero_eqv zero)
    exact hsplit L hiL

/-- Helper: splitting `sumQ f (a + b)` at `a`. -/
theorem sumQ_split (f : Nat → RatQ) (a b : Nat) :
    sumQ f (a + b) ≈ sumQ f a +q sumQ (fun k => f (a + k)) b := by
  induction b with
  | zero => exact eqv_symm (add_zero_eqv _)
  | succ m ih =>
    have hstep : a + (m + 1) = (a + m) + 1 := by omega
    rw [hstep]
    show sumQ f (a + m) +q f (a + m) ≈ sumQ f a +q (sumQ (fun k => f (a + k)) m +q f (a + m))
    exact eqv_trans (add_congr ih (eqv_refl _)) (add_assoc_eqv _ _ _)

/-- Theorem 1.10 (Exact Cesaro / `AttnRes` Closed-Form Inverse):
    UNIVERSALLY FOR ALL `L : Nat` and ALL `i < L, j < L`,
      `(D_Cesaro * D_Cesaro^{-1})_{i, j} = delta_{i, j}`. -/
theorem cesaro_closed_form_inverse_exact (L i j : Nat) (hi : i < L) (hj : j < L) :
    matMulQ cesaroD cesaroDinv L i j ≈ deltaQ i j := by
  unfold matMulQ
  -- First truncate the sum from L down to i + 1 since D(i, k) = 0 for k > i
  have htrunc : ∀ n, i < n →
      sumQ (fun k => cesaroD i k *q cesaroDinv k j) n ≈
      sumQ (fun k => cesaroD i k *q cesaroDinv k j) (i + 1) := by
    intro n
    induction n with
    | zero => omega
    | succ m ih =>
      intro him
      by_cases hm : m = i
      · subst hm; exact eqv_refl _
      · have hlt : i < m := by omega
        unfold sumQ
        have hlast : cesaroD i m *q cesaroDinv m j ≈ zero := by
          unfold cesaroD
          have h1 : i ≠ m := by omega
          have h2 : ¬ (m < i) := by omega
          simp only [h1, h2, ↓reduceDIte, ↓reduceIte]; exact zero_mul_eqv _
        exact eqv_trans (add_congr (ih hlt) hlast) (add_zero_eqv _)
  apply eqv_trans (htrunc L hi)
  -- Case 1: i < j (every term k <= i has k < j so Dinv(k, j) = 0)
  by_cases hij : i < j
  · unfold deltaQ
    have hne : i ≠ j := by omega
    simp only [hne, ↓reduceIte]
    exact sumQ_zero _ (i + 1) (fun k hk => by
      unfold cesaroDinv
      have h1 : k ≠ j := by omega
      have h2 : ¬ (j < k) := by omega
      simp only [h1, h2, ↓reduceIte]; exact mul_zero_eqv _)
  · -- Case 2: i = j (only k = i is nonzero, giving 1 * 1 = 1)
    by_cases heq : i = j
    · subst heq
      unfold deltaQ; simp only [↓reduceIte]
      have hs := sumQ_single (fun k => cesaroD i k *q cesaroDinv k i) (i + 1) i
        (Nat.lt_succ_self i) (by
          intro k hk hne
          unfold cesaroDinv
          have h2 : ¬ (i < k) := by omega
          simp only [hne, h2, ↓reduceIte]; exact mul_zero_eqv _)
      apply eqv_trans hs
      unfold cesaroD cesaroDinv; simp only [↓reduceIte]; exact mul_one_eqv one
    · -- Case 3: j < i
      have hji : j < i := by omega
      unfold deltaQ
      have hne : i ≠ j := by omega
      simp only [hne, ↓reduceIte]
      -- Peel off k = i: sum_{k=0}^{i-1} D(i,k)*Dinv(k,j) + 1 * Dinv(i,j)
      unfold sumQ
      by_cases hj0 : j = 0
      · subst hj0
        have hpre : sumQ (fun k => cesaroD i k *q cesaroDinv k 0) i ≈
            ofNat i *q mkQ (-1) i (by omega) := by
          have hc : sumQ (fun k => cesaroD i k *q cesaroDinv k 0) i ≈
              sumQ (fun _ => mkQ (-1) i (by omega)) i :=
            sumQ_congr i (fun k hk => by
              unfold cesaroD cesaroDinv
              have h1 : i ≠ k := by omega
              simp only [h1, hk, ↓reduceDIte, ↓reduceIte]
              by_cases hk0 : k = 0
              · subst hk0; simp only [↓reduceIte]; exact mul_one_eqv _
              · have hkpos : 0 < k := by omega
                simp only [hk0, hkpos, ↓reduceIte]; exact mul_one_eqv _)
          exact eqv_trans hc (sumQ_const _ i)
        have hlast : cesaroD i i *q cesaroDinv i 0 ≈ one := by
          unfold cesaroD cesaroDinv
          simp only [hne, hji, ↓reduceIte]; exact mul_one_eqv one
        have hzero : ofNat i *q mkQ (-1) i (by omega) +q one ≈ zero := by
          simp only [eqv, add, mul, ofNat, mkQ, one, zero, ofInt, denInt,
                     Int.natCast_mul, Int.natCast_one, Int.one_mul, Int.mul_one, Int.zero_mul]
          omega
        exact eqv_trans (add_congr hpre hlast) hzero
      · have hdecomp : i = (j + 1) + (i - 1 - j) := by omega
        have hsplit := sumQ_split (fun k => cesaroD i k *q cesaroDinv k j) (j + 1) (i - 1 - j)
        rw [← hdecomp] at hsplit
        have hpart1 : sumQ (fun k => cesaroD i k *q cesaroDinv k j) (j + 1) ≈
            mkQ (-1) i (by omega) := by
          have hs := sumQ_single (fun k => cesaroD i k *q cesaroDinv k j) (j + 1) j
            (Nat.lt_succ_self j) (by
              intro k hk hnk
              unfold cesaroDinv
              have hlt : ¬ (j < k) := by omega
              simp only [hnk, hlt, ↓reduceIte]; exact mul_zero_eqv _)
          apply eqv_trans hs
          unfold cesaroD cesaroDinv
          simp only [hne, hji, ↓reduceDIte, ↓reduceIte]
          exact mul_one_eqv _
        have hpart2 : sumQ (fun k => cesaroD i (j + 1 + k) *q cesaroDinv (j + 1 + k) j) (i - 1 - j) ≈
            ofNat (i - 1 - j) *q (mkQ (-1) i (by omega) *q mkQ 1 (j + 1) (Nat.succ_pos j)) := by
          have hc : sumQ (fun k => cesaroD i (j + 1 + k) *q cesaroDinv (j + 1 + k) j) (i - 1 - j) ≈
              sumQ (fun _ => mkQ (-1) i (by omega) *q mkQ 1 (j + 1) (Nat.succ_pos j)) (i - 1 - j) :=
            sumQ_congr (i - 1 - j) (fun k hk => by
              unfold cesaroD cesaroDinv
              have hlt1 : j + 1 + k < i := by omega
              have hne1 : i ≠ j + 1 + k := by omega
              have hne2 : j + 1 + k ≠ j := by omega
              have hlt2 : j < j + 1 + k := by omega
              simp only [hne1, hlt1, hne2, hlt2, hj0, ↓reduceDIte, ↓reduceIte]
              exact eqv_refl _)
          exact eqv_trans hc (sumQ_const _ (i - 1 - j))
        have hlast : cesaroD i i *q cesaroDinv i j ≈ mkQ 1 (j + 1) (Nat.succ_pos j) := by
          unfold cesaroD cesaroDinv
          simp only [hne, hji, hj0, ↓reduceIte]
          exact one_mul_eqv _
        apply eqv_trans (add_congr (eqv_trans hsplit (add_congr hpart1 hpart2)) hlast)
        simp only [eqv, add, mul, ofNat, mkQ, zero, ofInt, denInt,
                   Int.natCast_mul, Int.natCast_one, Int.one_mul, Int.mul_one, Int.zero_mul]
        have hsub : ((i - 1 - j : Nat) : Int) = (i : Int) - 1 - (j : Int) := by omega
        have hjp1 : ((j + 1 : Nat) : Int) = (j : Int) + 1 := by omega
        rw [hsub, hjp1]
        have h1 : (-1 : Int) * ((i : Int) * ((j : Int) + 1)) = -((i : Int) * ((j : Int) + 1)) := by
          rw [Int.neg_mul, Int.one_mul]
        have h2 : ((i : Int) - 1 - (j : Int)) * (-1 : Int) * (i : Int) =
            -((i : Int) * ((i : Int) - 1 - (j : Int))) := by
          rw [Int.mul_neg, Int.mul_one, Int.neg_mul, Int.mul_comm]
        have h3 : -((i : Int) * ((j : Int) + 1)) + -((i : Int) * ((i : Int) - 1 - (j : Int))) =
            -((i : Int) * (i : Int)) := by
          have e1 : (i : Int) * ((j : Int) + 1) + (i : Int) * ((i : Int) - 1 - (j : Int)) =
              (i : Int) * (((j : Int) + 1) + ((i : Int) - 1 - (j : Int))) := (Int.mul_add _ _ _).symm
          have e2 : ((j : Int) + 1) + ((i : Int) - 1 - (j : Int)) = (i : Int) := by omega
          rw [e2] at e1
          omega
        rw [h1, h2, h3]
        have h4 : -((i : Int) * (i : Int)) * ((j : Int) + 1) +
            (i : Int) * ((i : Int) * ((j : Int) + 1)) = 0 := by
          have : (i : Int) * ((i : Int) * ((j : Int) + 1)) = (i : Int) * (i : Int) * ((j : Int) + 1) := by ac_rfl
          rw [this, Int.neg_mul]; omega
        rw [h4]

/-- Discrete Cesaro average operator `(C x)_0 = 0`, `(C x)_i = (1/i) * sum_{j < i} x_j`. -/
def cesaroAvg (x : Nat → RatQ) (i : Nat) : RatQ :=
  if h : 0 < i then mkQ 1 i h *q sumQ x i else zero

theorem cesaroD_matVec_eq_sub_avg (x : Nat → RatQ) (L i : Nat) (hi : i < L) :
    matVecQ cesaroD x L i ≈ x i -q cesaroAvg x i := by
  unfold matVecQ
  have htrunc : ∀ n, i < n →
      sumQ (fun j => cesaroD i j *q x j) n ≈
      sumQ (fun j => cesaroD i j *q x j) (i + 1) := by
    intro n
    induction n with
    | zero => omega
    | succ m ih =>
      intro him
      by_cases hm : m = i
      · subst hm; exact eqv_refl _
      · unfold sumQ
        have hlast : cesaroD i m *q x m ≈ zero := by
          unfold cesaroD
          have h1 : i ≠ m := by omega
          have h2 : ¬ (m < i) := by omega
          simp only [h1, h2, ↓reduceDIte, ↓reduceIte]; exact zero_mul_eqv _
        exact eqv_trans (add_congr (ih (by omega)) hlast) (add_zero_eqv _)
  apply eqv_trans (htrunc L hi)
  unfold sumQ
  by_cases hi0 : i = 0
  · subst hi0
    unfold cesaroD cesaroAvg sub
    simp only [Nat.lt_irrefl, ↓reduceDIte, ↓reduceIte]
    have h1 := one_mul_eqv (x 0)
    have h2 : zero +q (one *q x 0) ≈ x 0 := eqv_trans (zero_add_eqv _) h1
    have h3 : x 0 +q neg zero ≈ x 0 := by
      simp only [eqv, add, neg, zero, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
                 Int.mul_one, Int.neg_zero, Int.zero_mul, Int.add_zero]
    exact eqv_trans h2 (eqv_symm h3)
  · have hip : 0 < i := by omega
    have hpre : sumQ (fun j => cesaroD i j *q x j) i ≈
        neg (mkQ 1 i hip *q sumQ x i) := by
      have hc : sumQ (fun j => cesaroD i j *q x j) i ≈
          sumQ (fun j => mkQ (-1) i hip *q x j) i :=
        sumQ_congr i (fun j hj => by
          unfold cesaroD
          have hne : i ≠ j := by omega
          simp only [hne, hj, ↓reduceDIte, ↓reduceIte]
          exact eqv_refl _)
      have hpull := sumQ_mul_left (mkQ (-1) i hip) x i
      have hneg : mkQ (-1) i hip *q sumQ x i ≈ neg (mkQ 1 i hip *q sumQ x i) := by
        simp only [eqv, neg, mul, mkQ, denInt, Int.natCast_mul, Int.neg_mul, Int.one_mul]
      exact eqv_trans hc (eqv_trans hpull hneg)
    have hdiag : cesaroD i i *q x i ≈ x i := by
      unfold cesaroD; simp only [↓reduceIte]; exact one_mul_eqv _
    unfold cesaroAvg sub
    simp only [hip, ↓reduceDIte]
    exact eqv_trans (add_congr hpre hdiag) (add_comm_eqv _ _)

/-- Exact recurrence `i * a_i - (i-1) * a_{i-1} = x_{i-1}` for the discrete Cesaro average `a_i`. -/
theorem cesaroAvg_recurrence (x : Nat → RatQ) (k : Nat) :
    ofNat (k + 1) *q cesaroAvg x (k + 1) ≈ ofNat k *q cesaroAvg x k +q x k := by
  unfold cesaroAvg
  simp only [Nat.succ_pos, ↓reduceDIte]
  have hL : ofNat (k + 1) *q (mkQ 1 (k + 1) (Nat.succ_pos k) *q sumQ x (k + 1)) ≈ sumQ x (k + 1) := by
    have h1 : ofNat (k + 1) *q mkQ 1 (k + 1) (Nat.succ_pos k) ≈ one := by
      simp only [eqv, mul, ofNat, mkQ, one, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
                 Int.one_mul, Int.mul_one]
    exact eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
      (eqv_trans (mul_congr h1 (eqv_refl _)) (one_mul_eqv _))
  apply eqv_trans hL
  show sumQ x k +q x k ≈ ofNat k *q (if h : 0 < k then mkQ 1 k h *q sumQ x k else zero) +q x k
  by_cases hk : k = 0
  · subst hk
    simp only [Nat.lt_irrefl, ↓reduceDIte]
    have h0 : ofNat 0 *q zero ≈ zero := mul_zero_eqv _
    exact add_congr (eqv_symm h0) (eqv_refl (x 0))
  · have hkp : 0 < k := by omega
    simp only [hkp, ↓reduceDIte]
    have hR : ofNat k *q (mkQ 1 k hkp *q sumQ x k) ≈ sumQ x k := by
      have h1 : ofNat k *q mkQ 1 k hkp ≈ one := by
        simp only [eqv, mul, ofNat, mkQ, one, ofInt, denInt, Int.natCast_mul, Int.natCast_one,
                   Int.one_mul, Int.mul_one]
      exact eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
        (eqv_trans (mul_congr h1 (eqv_refl _)) (one_mul_eqv _))
    exact add_congr (eqv_symm hR) (eqv_refl (x k))

/-- Elementary single-step Elliott-Hardy telescoping inequality:
    `a_{k+1}^2 - 2 a_{k+1} x_k <= k * a_k^2 - (k + 1) * a_{k+1}^2`. -/
theorem hardy_step_telescoping (x : Nat → RatQ) (k : Nat) :
    (cesaroAvg x (k + 1)).sq +q ofNat (k + 1) *q (cesaroAvg x (k + 1)).sq ≤q
      ofNat 2 *q (cesaroAvg x (k + 1) *q x k) +q ofNat k *q (cesaroAvg x k).sq := by
  let a1 := cesaroAvg x (k + 1)
  let a0 := cesaroAvg x k
  have hrec : ofNat (k + 1) *q a1 ≈ ofNat k *q a0 +q x k := cesaroAvg_recurrence x k
  have hrec2 : ofNat 2 *q (a1 *q (ofNat (k + 1) *q a1)) ≈
      ofNat 2 *q (a1 *q (ofNat k *q a0)) +q ofNat 2 *q (a1 *q x k) := by
    have m1 := mul_congr (eqv_refl (ofNat 2)) (mul_congr (eqv_refl a1) hrec)
    have d1 := left_distrib_eqv a1 (ofNat k *q a0) (x k)
    have d2 := left_distrib_eqv (ofNat 2) (a1 *q (ofNat k *q a0)) (a1 *q x k)
    exact eqv_trans m1 (eqv_trans (mul_congr (eqv_refl _) d1) d2)
  have hamgm : ofNat 2 *q (a1 *q a0) ≤q a1.sq +q a0.sq := by
    simp only [le, add, mul, sq, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul, cast_2]
    have h2 := int_two_mul_le_sq_add_sq (a1.num * (a0.den : Int)) (a0.num * (a1.den : Int))
    have hnn : 0 ≤ (a1.den : Int) * (a0.den : Int) :=
      Int.mul_nonneg (by have := a1.denInt_pos; unfold denInt at this; omega)
                     (by have := a0.denInt_pos; unfold denInt at this; omega)
    have hm := int_mul_le_mul_of_nonneg_right h2 hnn
    have eL : 2 * (a1.num * a0.num) * (↑a1.den * ↑a1.den * (↑a0.den * ↑a0.den)) =
        2 * (a1.num * ↑a0.den) * (a0.num * ↑a1.den) * (↑a1.den * ↑a0.den) := by ac_rfl
    have eR : (a1.num * a1.num * (↑a0.den * ↑a0.den) + a0.num * a0.num * (↑a1.den * ↑a1.den)) *
        (↑a1.den * ↑a0.den) =
        (a1.num * ↑a0.den * (a1.num * ↑a0.den) + a0.num * ↑a1.den * (a0.num * ↑a1.den)) *
        (↑a1.den * ↑a0.den) := by
      have q1 : a1.num * a1.num * (↑a0.den * ↑a0.den) = (a1.num * ↑a0.den) * (a1.num * ↑a0.den) := by ac_rfl
      have q2 : a0.num * a0.num * (↑a1.den * ↑a1.den) = (a0.num * ↑a1.den) * (a0.num * ↑a1.den) := by ac_rfl
      rw [q1, q2]
    rw [eL, eR]
    exact hm
  have hkamgm := mul_le_mul_of_nonneg_left hamgm
    (nonneg_of_num_nonneg (a := ofNat k) (by simp only [ofNat]; omega))
  have hidentL : (a1.sq +q ofNat (k + 1) *q a1.sq) +q ofNat 2 *q (a1 *q (ofNat k *q a0)) ≈
      (ofNat (k + 2) *q a1.sq) +q (ofNat k *q (ofNat 2 *q (a1 *q a0))) := by
    simp only [eqv, add, mul, sq, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul, cast_2]
    have h1 : ((k + 1 : Nat) : Int) = (k : Int) + 1 := by omega
    have h2 : ((k + 2 : Nat) : Int) = (k : Int) + 2 := by omega
    rw [h1, h2]
    have e1 : a1.num * a1.num * (↑a1.den * ↑a1.den) + ((k : Int) + 1) * (a1.num * a1.num) * (↑a1.den * ↑a1.den) =
        ((k : Int) + 2) * (a1.num * a1.num) * (↑a1.den * ↑a1.den) := by
      have h12 : ((k : Int) + 2) = 1 + ((k : Int) + 1) := by omega
      rw [h12]
      simp only [Int.add_mul, Int.one_mul]
    rw [e1]
    rw [Int.add_mul _ _ (↑a1.den * ↑a1.den * (↑a1.den * ↑a0.den)),
        Int.add_mul _ _ (↑a1.den * ↑a1.den * (↑a1.den * ↑a1.den) * (↑a1.den * ↑a0.den))]
    have p1 : ((k : Int) + 2) * (a1.num * a1.num) * (↑a1.den * ↑a1.den) * (↑a1.den * ↑a0.den) *
        (↑a1.den * ↑a1.den * (↑a1.den * ↑a0.den)) =
        ((k : Int) + 2) * (a1.num * a1.num) * (↑a1.den * ↑a0.den) *
        (↑a1.den * ↑a1.den * (↑a1.den * ↑a1.den) * (↑a1.den * ↑a0.den)) := by ac_rfl
    have p2 : 2 * (a1.num * ((k : Int) * a0.num)) * (↑a1.den * ↑a1.den * (↑a1.den * ↑a1.den)) *
        (↑a1.den * ↑a1.den * (↑a1.den * ↑a0.den)) =
        (k : Int) * (2 * (a1.num * a0.num)) * (↑a1.den * ↑a1.den) *
        (↑a1.den * ↑a1.den * (↑a1.den * ↑a1.den) * (↑a1.den * ↑a0.den)) := by ac_rfl
    rw [p1, p2]
  have hidentR : (ofNat (k + 2) *q a1.sq) +q (ofNat k *q (a1.sq +q a0.sq)) ≈
      ofNat 2 *q (a1 *q (ofNat (k + 1) *q a1)) +q ofNat k *q a0.sq := by
    have hd := left_distrib_eqv (ofNat k) a1.sq a0.sq
    have hsum : (ofNat (k + 2) *q a1.sq) +q (ofNat k *q a1.sq) ≈
        ofNat 2 *q (a1 *q (ofNat (k + 1) *q a1)) := by
      simp only [eqv, add, mul, sq, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul, cast_2]
      have h1 : ((k + 1 : Nat) : Int) = (k : Int) + 1 := by omega
      have h2 : ((k + 2 : Nat) : Int) = (k : Int) + 2 := by omega
      rw [h1, h2]
      have e1 : ((k : Int) + 2) * (a1.num * a1.num) * (↑a1.den * ↑a1.den) +
          (k : Int) * (a1.num * a1.num) * (↑a1.den * ↑a1.den) =
          2 * ((k : Int) + 1) * (a1.num * a1.num) * (↑a1.den * ↑a1.den) := by
        have h2k : 2 * ((k : Int) + 1) = ((k : Int) + 2) + (k : Int) := by omega
        rw [h2k]
        simp only [Int.add_mul]
      rw [e1]; ac_rfl
    exact eqv_trans (add_congr (eqv_refl _) hd)
      (eqv_trans (eqv_symm (add_assoc_eqv _ _ _)) (add_congr hsum (eqv_refl _)))
  have hcomb :
      (a1.sq +q ofNat (k + 1) *q a1.sq) +q ofNat 2 *q (a1 *q (ofNat k *q a0)) ≤q
      (ofNat 2 *q (a1 *q x k) +q ofNat k *q a0.sq) +q ofNat 2 *q (a1 *q (ofNat k *q a0)) := by
    have h1 := le_trans (le_of_eqv hidentL) (add_le_add (le_refl _) hkamgm)
    have h2 := le_trans h1 (le_of_eqv hidentR)
    have h3 : ofNat 2 *q (a1 *q (ofNat (k + 1) *q a1)) +q ofNat k *q a0.sq ≈
        (ofNat 2 *q (a1 *q x k) +q ofNat k *q a0.sq) +q ofNat 2 *q (a1 *q (ofNat k *q a0)) := by
      have p1 := add_congr hrec2 (eqv_refl (ofNat k *q a0.sq))
      have p2 := add_assoc_eqv (ofNat 2 *q (a1 *q (ofNat k *q a0))) (ofNat 2 *q (a1 *q x k)) (ofNat k *q a0.sq)
      have p3 := add_comm_eqv (ofNat 2 *q (a1 *q (ofNat k *q a0))) (ofNat 2 *q (a1 *q x k) +q ofNat k *q a0.sq)
      exact eqv_trans p1 (eqv_trans p2 p3)
    exact le_trans h2 (le_of_eqv h3)
  exact add_le_cancel_right hcomb

/-- Theorem 1.11 (Discrete Hardy's Inequality, Pure-Init Universal Proof for ALL `n : Nat`!):
    For EVERY sequence `x : Nat → RatQ` and EVERY length `n : Nat`:
      `sum_{i=0}^{n-1} (cesaroAvg x i)^2 <= 4 * sum_{j=0}^{n-1} (x j)^2`. -/
theorem hardy_discrete_cesaro_universal (x : Nat → RatQ) (n : Nat) :
    sumQ (fun i => (cesaroAvg x i).sq) n ≤q ofNat 4 *q sumQ (fun j => (x j).sq) n := by
  have htele : ∀ m,
      sumQ (fun k => (cesaroAvg x (k + 1)).sq) m +q ofNat m *q (cesaroAvg x m).sq ≤q
      ofNat 2 *q sumQ (fun k => cesaroAvg x (k + 1) *q x k) m := by
    intro m
    induction m with
    | zero =>
      have h0 : zero +q ofNat 0 *q (cesaroAvg x 0).sq ≈ zero :=
        eqv_trans (zero_add_eqv _) (zero_mul_eqv _)
      have h1 : ofNat 2 *q zero ≈ zero := mul_zero_eqv _
      exact le_of_eqv (eqv_trans h0 (eqv_symm h1))
    | succ r ih =>
      have hstep := hardy_step_telescoping x r
      have hsum := add_le_add ih hstep
      let Rterm := ofNat r *q (cesaroAvg x r).sq
      have hL :
          (sumQ (fun k => (cesaroAvg x (k + 1)).sq) (r + 1) +q
            ofNat (r + 1) *q (cesaroAvg x (r + 1)).sq) +q Rterm ≈
          (sumQ (fun k => (cesaroAvg x (k + 1)).sq) r +q Rterm) +q
            ((cesaroAvg x (r + 1)).sq +q ofNat (r + 1) *q (cesaroAvg x (r + 1)).sq) := by
        show ((sumQ (fun k => (cesaroAvg x (k + 1)).sq) r +q (cesaroAvg x (r + 1)).sq) +q
              ofNat (r + 1) *q (cesaroAvg x (r + 1)).sq) +q Rterm ≈ _
        have e1 := add_assoc_eqv (sumQ (fun k => (cesaroAvg x (k + 1)).sq) r)
          (cesaroAvg x (r + 1)).sq (ofNat (r + 1) *q (cesaroAvg x (r + 1)).sq)
        have e2 := add_congr e1 (eqv_refl Rterm)
        have e3 := add_assoc_eqv (sumQ (fun k => (cesaroAvg x (k + 1)).sq) r)
          ((cesaroAvg x (r + 1)).sq +q ofNat (r + 1) *q (cesaroAvg x (r + 1)).sq) Rterm
        have e4 := add_congr (eqv_refl (sumQ (fun k => (cesaroAvg x (k + 1)).sq) r))
          (add_comm_eqv ((cesaroAvg x (r + 1)).sq +q ofNat (r + 1) *q (cesaroAvg x (r + 1)).sq) Rterm)
        have e5 := eqv_symm (add_assoc_eqv (sumQ (fun k => (cesaroAvg x (k + 1)).sq) r) Rterm
          ((cesaroAvg x (r + 1)).sq +q ofNat (r + 1) *q (cesaroAvg x (r + 1)).sq))
        exact eqv_trans (eqv_trans (eqv_trans e2 e3) e4) e5
      have hR :
          ofNat 2 *q sumQ (fun k => cesaroAvg x (k + 1) *q x k) r +q
            (ofNat 2 *q (cesaroAvg x (r + 1) *q x r) +q Rterm) ≈
          ofNat 2 *q sumQ (fun k => cesaroAvg x (k + 1) *q x k) (r + 1) +q Rterm := by
        show _ ≈ ofNat 2 *q (sumQ (fun k => cesaroAvg x (k + 1) *q x k) r +q (cesaroAvg x (r + 1) *q x r)) +q Rterm
        have d1 := eqv_symm (left_distrib_eqv (ofNat 2)
          (sumQ (fun k => cesaroAvg x (k + 1) *q x k) r) (cesaroAvg x (r + 1) *q x r))
        exact eqv_trans (eqv_symm (add_assoc_eqv _ _ Rterm)) (add_congr d1 (eqv_refl Rterm))
      exact add_le_cancel_right (le_trans (le_of_eqv hL) (le_trans hsum (le_of_eqv hR)))
  cases n with
  | zero =>
    unfold sumQ
    exact le_of_eqv (eqv_symm (mul_zero_eqv _))
  | succ m =>
    have hshift : sumQ (fun i => (cesaroAvg x i).sq) (m + 1) ≈
        sumQ (fun k => (cesaroAvg x (k + 1)).sq) m := by
      have hs := sumQ_split (fun i => (cesaroAvg x i).sq) 1 m
      have h1m : 1 + m = m + 1 := by omega
      rw [h1m] at hs
      have h0 : sumQ (fun i => (cesaroAvg x i).sq) 1 ≈ zero := by
        unfold sumQ cesaroAvg sq; simp only [Nat.lt_irrefl, ↓reduceDIte]
        exact eqv_trans (zero_add_eqv _) (mul_zero_eqv zero)
      have hidx : sumQ (fun k => (cesaroAvg x (1 + k)).sq) m ≈
          sumQ (fun k => (cesaroAvg x (k + 1)).sq) m :=
        sumQ_congr m (fun k _ => by
          have h1k : 1 + k = k + 1 := by omega
          rw [h1k]
          exact eqv_refl _)
      exact eqv_trans hs (eqv_trans (add_congr h0 hidx) (zero_add_eqv _))
    have hdrop : sumQ (fun k => (cesaroAvg x (k + 1)).sq) m ≤q
        ofNat 2 *q sumQ (fun k => cesaroAvg x (k + 1) *q x k) m := by
      have hnn : zero ≤q ofNat m *q (cesaroAvg x m).sq :=
        le_trans (le_of_eqv (eqv_symm (mul_zero_eqv (ofNat m))))
          (mul_le_mul_of_nonneg_left (sq_nonneg _)
            (nonneg_of_num_nonneg (a := ofNat m) (by simp only [ofNat]; omega)))
      exact le_trans (le_of_eqv (eqv_symm (add_zero_eqv _)))
        (le_trans (add_le_add (le_refl _) hnn) (htele m))
    have h4term : ∀ k, k < m →
        ofNat 4 *q (cesaroAvg x (k + 1) *q x k) ≤q
          (cesaroAvg x (k + 1)).sq +q ofNat 4 *q (x k).sq := by
      intro k _
      let a := cesaroAvg x (k + 1); let b := x k
      simp only [le, add, mul, sq, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul, cast_4]
      have hsq := int_two_mul_le_sq_add_sq (a.num * (b.den : Int)) (2 * b.num * (a.den : Int))
      have hnn : 0 ≤ (a.den : Int) * (b.den : Int) :=
        Int.mul_nonneg (by have := a.denInt_pos; unfold denInt at this; omega)
                       (by have := b.denInt_pos; unfold denInt at this; omega)
      have hm := int_mul_le_mul_of_nonneg_right hsq hnn
      have eL : 4 * (a.num * b.num) * (↑a.den * ↑a.den * (↑b.den * ↑b.den)) =
          2 * (a.num * ↑b.den) * (2 * b.num * ↑a.den) * (↑a.den * ↑b.den) := by
        have h4 : (4 : Int) = 2 * 2 := rfl
        rw [h4]; ac_rfl
      have eR : (a.num * a.num * (↑b.den * ↑b.den) + 4 * (b.num * b.num) * (↑a.den * ↑a.den)) *
          (↑a.den * ↑b.den) =
          (a.num * ↑b.den * (a.num * ↑b.den) + 2 * b.num * ↑a.den * (2 * b.num * ↑a.den)) *
          (↑a.den * ↑b.den) := by
        have q1 : a.num * a.num * (↑b.den * ↑b.den) = (a.num * ↑b.den) * (a.num * ↑b.den) := by ac_rfl
        have q2 : 4 * (b.num * b.num) * (↑a.den * ↑a.den) = (2 * b.num * ↑a.den) * (2 * b.num * ↑a.den) := by
          have h4 : (4 : Int) = 2 * 2 := rfl
          rw [h4]; ac_rfl
        rw [q1, q2]
      change 4 * (a.num * b.num) * (↑a.den * ↑a.den * (↑b.den * ↑b.den)) ≤
        (a.num * a.num * (↑b.den * ↑b.den) + 4 * (b.num * b.num) * (↑a.den * ↑a.den)) * (↑a.den * ↑b.den)
      rw [eL, eR]
      exact hm
    have h4sum := sumQ_le_sumQ m h4term
    let Sa := sumQ (fun k => (cesaroAvg x (k + 1)).sq) m
    let Sxm := sumQ (fun k => (x k).sq) m
    have h2Sa : Sa +q Sa ≤q Sa +q ofNat 4 *q Sxm := by
      have h2eq : Sa +q Sa ≈ ofNat 2 *q Sa := by
        simp only [eqv, add, mul, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul, cast_2]
        have h2 : (2 : Int) = 1 + 1 := rfl
        rw [h2, Int.add_mul (1 : Int) 1 Sa.num, Int.one_mul, Int.add_mul, Int.add_mul]
        have e : Sa.num * ↑Sa.den * ↑Sa.den = Sa.num * (↑Sa.den * ↑Sa.den) := Int.mul_assoc _ _ _
        rw [e]
      have h2mul := mul_le_mul_of_nonneg_left hdrop
        (nonneg_of_num_nonneg (a := ofNat 2) (by simp only [ofNat]; omega))
      have h4eq : ofNat 2 *q (ofNat 2 *q sumQ (fun k => cesaroAvg x (k + 1) *q x k) m) ≈
          sumQ (fun k => ofNat 4 *q (cesaroAvg x (k + 1) *q x k)) m := by
        have e1 : ofNat 2 *q ofNat 2 ≈ ofNat 4 := by
          simp only [eqv, mul, ofNat, denInt]; decide
        exact eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
          (eqv_trans (mul_congr e1 (eqv_refl _)) (eqv_symm (sumQ_mul_left (ofNat 4) _ m)))
      have hR_eq : sumQ (fun k => (cesaroAvg x (k + 1)).sq +q ofNat 4 *q (x k).sq) m ≈
          Sa +q ofNat 4 *q Sxm :=
        eqv_trans (sumQ_add _ _ m) (add_congr (eqv_refl Sa) (sumQ_mul_left (ofNat 4) _ m))
      exact le_trans (le_of_eqv h2eq) (le_trans h2mul
        (le_trans (le_of_eqv h4eq) (le_trans h4sum (le_of_eqv hR_eq))))
    have hSa_le_4m : Sa ≤q ofNat 4 *q Sxm := add_le_cancel_left h2Sa
    have hSxm_le : Sxm ≤q sumQ (fun j => (x j).sq) (m + 1) := by
      show Sxm ≤q Sxm +q (x m).sq
      exact le_trans (le_of_eqv (eqv_symm (add_zero_eqv Sxm)))
        (add_le_add (le_refl Sxm) (sq_nonneg (x m)))
    exact le_trans (le_of_eqv hshift)
      (le_trans hSa_le_4m
        (mul_le_mul_of_nonneg_left hSxm_le
          (nonneg_of_num_nonneg (a := ofNat 4) (by simp only [ofNat]; omega))))

/-- Theorem 1.12 (Uniform Cesaro Operator-Norm Bound `||D_Cesaro x||_2^2 <= 9 ||x||_2^2`):
    UNIVERSALLY FOR ALL `L : Nat` and ALL vectors `x : Nat → RatQ`, proving `lambda_max(H_Cesaro) <= 9`
    (independent of `L`, beating `(1 + sqrt(L))^2`!). -/
theorem cesaroD_lmax_le_9_universal (x : Nat → RatQ) (L : Nat) :
    normSqQ (matVecQ cesaroD x L) L ≤q ofNat 9 *q normSqQ x L := by
  have hpt : ∀ i, i < L →
      ofNat 2 *q (matVecQ cesaroD x L i).sq ≤q
        ofNat 6 *q (x i).sq +q ofNat 3 *q (cesaroAvg x i).sq := by
    intro i hi
    have hdiff := cesaroD_matVec_eq_sub_avg x L i hi
    have hsq_eq : ofNat 2 *q (matVecQ cesaroD x L i).sq ≈ ofNat 2 *q (x i -q cesaroAvg x i).sq :=
      mul_congr (eqv_refl _) (mul_congr hdiff hdiff)
    apply le_trans (le_of_eqv hsq_eq)
    let u := x i; let v := cesaroAvg x i
    simp only [le, add, sub, neg, mul, sq, ofNat, denInt, Int.natCast_mul, Int.natCast_one,
               Int.one_mul, cast_2, cast_3, cast_6]
    let U := u.num * (v.den : Int)
    let V := v.num * (u.den : Int)
    have hsq := int_sq_nonneg (2 * U + V)
    have hnn : 0 ≤ (u.den : Int) * (v.den : Int) :=
      Int.mul_nonneg (by have := u.denInt_pos; unfold denInt at this; omega)
                     (by have := v.denInt_pos; unfold denInt at this; omega)
    have hUV : 2 * ((U - V) * (U - V)) ≤ 6 * (U * U) + 3 * (V * V) := by
      have hexp1 : (2 * U + V) * (2 * U + V) = 4 * (U * U) + 4 * (U * V) + V * V := by
        rw [Int.add_mul, Int.mul_add, Int.mul_add]
        have e1 : 2 * U * (2 * U) = 4 * (U * U) := by
          have : (4 : Int) = 2 * 2 := rfl; rw [this]; ac_rfl
        have e2 : 2 * U * V + V * (2 * U) = 4 * (U * V) := by
          have : V * (2 * U) = 2 * (U * V) := by ac_rfl
          have : 2 * U * V = 2 * (U * V) := by ac_rfl
          omega
        omega
      have hexp2 : (U - V) * (U - V) = U * U - 2 * (U * V) + V * V := by
        rw [Int.sub_mul, Int.mul_sub, Int.mul_sub]
        have : V * U = U * V := Int.mul_comm V U
        omega
      omega
    have hm := int_mul_le_mul_of_nonneg_right hUV (Int.mul_nonneg hnn hnn)
    have hsub_n : u.num * (v.den : Int) + -v.num * (u.den : Int) = U - V := by
      simp only [U, V, Int.neg_mul]; omega
    change 2 * ((u.num * ↑v.den + -v.num * ↑u.den) * (u.num * ↑v.den + -v.num * ↑u.den)) *
        (↑u.den * ↑u.den * (↑v.den * ↑v.den)) ≤
      (6 * (u.num * u.num) * (↑v.den * ↑v.den) + 3 * (v.num * v.num) * (↑u.den * ↑u.den)) *
        (↑u.den * ↑v.den * (↑u.den * ↑v.den))
    rw [hsub_n]
    have eL :
        2 * ((U - V) * (U - V)) * (↑u.den * ↑u.den * (↑v.den * ↑v.den)) =
        2 * ((U - V) * (U - V)) * (↑u.den * ↑v.den * (↑u.den * ↑v.den)) := by ac_rfl
    have eR :
        (6 * (u.num * u.num) * (↑v.den * ↑v.den) +
         3 * (v.num * v.num) * (↑u.den * ↑u.den)) *
        (↑u.den * ↑v.den * (↑u.den * ↑v.den)) =
        (6 * (U * U) + 3 * (V * V)) * (↑u.den * ↑v.den * (↑u.den * ↑v.den)) := by
      have q1 : 6 * (u.num * u.num) * (↑v.den * ↑v.den) = 6 * (U * U) := by
        simp only [U]; ac_rfl
      have q2 : 3 * (v.num * v.num) * (↑u.den * ↑u.den) = 3 * (V * V) := by
        simp only [V]; ac_rfl
      rw [q1, q2]
    rw [eL, eR]
    exact hm
  have hsum := sumQ_le_sumQ L hpt
  have hhardy := hardy_discrete_cesaro_universal x L
  have h2bound : ofNat 2 *q normSqQ (matVecQ cesaroD x L) L ≤q ofNat 2 *q (ofNat 9 *q normSqQ x L) := by
    have hL_eq : ofNat 2 *q normSqQ (matVecQ cesaroD x L) L ≈
        sumQ (fun i => ofNat 2 *q (matVecQ cesaroD x L i).sq) L :=
      eqv_symm (sumQ_mul_left (ofNat 2) _ L)
    have hR1_eq : sumQ (fun i => ofNat 6 *q (x i).sq +q ofNat 3 *q (cesaroAvg x i).sq) L ≈
        ofNat 6 *q normSqQ x L +q ofNat 3 *q sumQ (fun i => (cesaroAvg x i).sq) L :=
      eqv_trans (sumQ_add _ _ L)
        (add_congr (sumQ_mul_left (ofNat 6) _ L) (sumQ_mul_left (ofNat 3) _ L))
    have h3h := mul_le_mul_of_nonneg_left hhardy
      (nonneg_of_num_nonneg (a := ofNat 3) (by simp only [ofNat]; omega))
    have h18 : ofNat 6 *q normSqQ x L +q ofNat 3 *q (ofNat 4 *q normSqQ x L) ≈
        ofNat 2 *q (ofNat 9 *q normSqQ x L) := by
      simp only [eqv, add, mul, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul,
                 cast_2, cast_3, cast_4, cast_6, cast_9]
      have h34 : 3 * (4 * (normSqQ x L).num) = 12 * (normSqQ x L).num := by
        rw [← Int.mul_assoc]; rfl
      have h29 : 2 * (9 * (normSqQ x L).num) = 18 * (normSqQ x L).num := by
        rw [← Int.mul_assoc]; rfl
      rw [h34, h29]
      have hsum18 : 6 * (normSqQ x L).num * ↑(normSqQ x L).den +
          12 * (normSqQ x L).num * ↑(normSqQ x L).den =
          18 * (normSqQ x L).num * ↑(normSqQ x L).den := by
        have h612 : (18 : Int) = 6 + 12 := rfl
        rw [h612, Int.add_mul, Int.add_mul]
      rw [hsum18]; ac_rfl
    exact le_trans (le_of_eqv hL_eq)
      (le_trans hsum
        (le_trans (le_of_eqv hR1_eq)
          (le_trans (add_le_add (le_refl _) h3h) (le_of_eqv h18))))
  exact le_of_mul_le_mul_pos_left (pos_of_num_pos (a := ofNat 2) (by simp only [ofNat]; omega)) h2bound

/-- Theorem 1.13 (Elementary Rational Basel Telescoping Bound for ALL `m : Nat`):
    `sum_{j=1}^{m} 1 / (j + 1)^2 <= 25 / 36` for ALL `m : Nat` (since `1/4 + 1/9 + 1/3 = 25/36`!). -/
def baselTerm (j : Nat) : RatQ :=
  if j = 0 then zero else mkQ 1 ((j + 1) * (j + 1)) (Nat.mul_pos (Nat.succ_pos j) (Nat.succ_pos j))

theorem basel_tail_bound_from_3 (k : Nat) :
    sumQ (fun t => baselTerm (3 + t)) k +q mkQ 1 (k + 3) (by omega) ≤q mkQ 1 3 (by omega) := by
  induction k with
  | zero =>
    unfold sumQ
    exact le_of_eqv (zero_add_eqv _)
  | succ r ih =>
    show (sumQ (fun t => baselTerm (3 + t)) r +q baselTerm (3 + r)) +q mkQ 1 (r + 1 + 3) (by omega) ≤q
      mkQ 1 3 (by omega)
    have hstep : baselTerm (3 + r) +q mkQ 1 (r + 1 + 3) (by omega) ≤q mkQ 1 (r + 3) (by omega) := by
      unfold baselTerm
      have hne : ¬ (3 + r = 0) := by omega
      simp only [hne, ↓reduceIte, le, add, mkQ, denInt, Int.natCast_mul, Int.one_mul]
      have h3 : ((r + 3 : Nat) : Int) = (r : Int) + 3 := by omega
      have h4 : ((r + 1 + 3 : Nat) : Int) = (r : Int) + 4 := by omega
      have h3r : ((3 + r + 1 : Nat) : Int) = (r : Int) + 4 := by omega
      rw [h3, h4, h3r]
      have hpos4 : 0 ≤ (r : Int) + 4 := by omega
      have hquad : ((r : Int) + 5) * ((r : Int) + 3) ≤ ((r : Int) + 4) * ((r : Int) + 4) := by
        rw [Int.add_mul, Int.mul_add, Int.mul_add, Int.add_mul, Int.mul_add, Int.mul_add]
        omega
      have hm := int_mul_le_mul_of_nonneg_left hquad hpos4
      have eL : (((r : Int) + 4) + ((r : Int) + 4) * ((r : Int) + 4)) * ((r : Int) + 3) =
          ((r : Int) + 4) * (((r : Int) + 5) * ((r : Int) + 3)) := by
        have h14 : ((r : Int) + 5) = 1 + ((r : Int) + 4) := by omega
        have hf : ((r : Int) + 4) + ((r : Int) + 4) * ((r : Int) + 4) =
            ((r : Int) + 4) * ((r : Int) + 5) := by
          rw [h14, Int.mul_add ((r : Int) + 4) 1 ((r : Int) + 4), Int.mul_one]
        rw [hf, Int.mul_assoc]
      have eR : ((r : Int) + 4) * ((r : Int) + 4) * ((r : Int) + 4) =
          ((r : Int) + 4) * (((r : Int) + 4) * ((r : Int) + 4)) := Int.mul_assoc _ _ _
      rw [eL, eR]
      exact hm
    have hcomb := add_le_add (le_refl (sumQ (fun t => baselTerm (3 + t)) r)) hstep
    exact le_trans (le_of_eqv (add_assoc_eqv _ _ _)) (le_trans hcomb ih)

theorem basel_sum_lt_25_36 (n : Nat) :
    sumQ baselTerm n <q mkQ 25 36 (by omega) := by
  by_cases hn : n ≤ 3
  · match n with
    | 0 => simp only [sumQ, lt, mkQ, zero, ofInt, denInt]; decide
    | 1 => simp only [sumQ, baselTerm, lt, add, mkQ, zero, ofInt, denInt]; decide
    | 2 => simp only [sumQ, baselTerm, lt, add, mkQ, zero, ofInt, denInt]; decide
    | 3 => simp only [sumQ, baselTerm, lt, add, mkQ, zero, ofInt, denInt]; decide
  · have hge : 3 ≤ n := by omega
    have hdecomp : n = 3 + (n - 3) := by omega
    have hsp := sumQ_split baselTerm 3 (n - 3)
    rw [← hdecomp] at hsp
    have hhead : sumQ baselTerm 3 ≈ mkQ 13 36 (by omega) := by
      simp only [sumQ, baselTerm, eqv, add, mkQ, zero, ofInt, denInt]; decide
    have htail_full := basel_tail_bound_from_3 (n - 3)
    have hpos_rem : zero <q mkQ 1 ((n - 3) + 3) (by omega) :=
      pos_of_num_pos (a := mkQ 1 ((n - 3) + 3) (by omega)) (by simp only [mkQ]; omega)
    have htail_lt : sumQ (fun t => baselTerm (3 + t)) (n - 3) <q mkQ 1 3 (by omega) := by
      have h1 : sumQ (fun t => baselTerm (3 + t)) (n - 3) <q
          sumQ (fun t => baselTerm (3 + t)) (n - 3) +q mkQ 1 ((n - 3) + 3) (by omega) :=
        lt_of_le_of_lt (le_of_eqv (eqv_symm (add_zero_eqv _))) (add_lt_add_left hpos_rem)
      exact lt_of_lt_of_le h1 htail_full
    have hsum_lt : mkQ 13 36 (by omega) +q sumQ (fun t => baselTerm (3 + t)) (n - 3) <q
        mkQ 13 36 (by omega) +q mkQ 1 3 (by omega) := add_lt_add_left htail_lt
    have h25 : mkQ 13 36 (by omega) +q mkQ 1 3 (by omega) ≈ mkQ 25 36 (by omega) := by
      simp only [eqv, add, mkQ, denInt]; decide
    exact lt_of_le_of_lt (le_of_eqv (eqv_trans hsp (add_congr hhead (eqv_refl _))))
      (lt_of_lt_of_le hsum_lt (le_of_eqv h25))

/-- Theorem 1.14 (Exact Cesaro Inverse Frobenius Bound `||D_Cesaro^{-1}||_F^2 < (97 / 36) * L`):
    UNIVERSALLY FOR ALL `L >= 1`! Contrasts directly with serial chain's `L * (L + 1) / 2`. -/
theorem cesaroDinv_frobSq_lt_97_36_L (L : Nat) (hL : 0 < L) :
    frobSqQ cesaroDinv L <q mkQ 97 36 (by omega) *q ofNat L := by
  -- Row-by-row bound! For row i < L:
  --   j = 0: Dinv(i,0)^2 = 1
  --   1 <= j < i: Dinv(i,j)^2 = 1/(j+1)^2 = baselTerm j
  --   j = i (when i >= 1): Dinv(i,i)^2 = 1
  --   j > i: Dinv(i,j)^2 = 0
  -- So EVERY row i < L satisfies: sum_{j < L} Dinv(i, j)^2 <= 2 + sum_{j < L} baselTerm j < 2 + 25/36 = 97/36!
  have hrow_lt : ∀ i, i < L →
      sumQ (fun j => (cesaroDinv i j).sq) L <q mkQ 97 36 (by omega) := by
    intro i hi
    have hpt : ∀ j, j < L →
        (cesaroDinv i j).sq ≤q
          (if j = 0 then one else zero) +q (if j = i then one else zero) +q baselTerm j := by
      intro j _
      by_cases hj0 : j = 0
      · subst hj0
        unfold cesaroDinv baselTerm
        by_cases hi0 : i = 0
        · subst hi0; simp only [↓reduceIte]
          unfold le add sq mul one zero ofInt denInt; simp
        · have hip : 0 < i := by omega
          have h0i : ¬ (0 = i) := by omega
          simp only [hi0, hip, h0i, ↓reduceIte]
          simp only [le, add, sq, mul, one, zero, ofInt, denInt]; decide
      · by_cases hji : j = i
        · subst hji
          unfold cesaroDinv baselTerm
          simp only [hj0, ↓reduceIte]
          have hnn : zero ≤q mkQ 1 ((j + 1) * (j + 1)) (Nat.mul_pos (Nat.succ_pos j) (Nat.succ_pos j)) :=
            nonneg_of_num_nonneg (show (0 : Int) ≤ 1 by omega)
          have h1 : (one).sq ≈ zero +q one :=
            eqv_trans (mul_one_eqv one) (eqv_symm (zero_add_eqv one))
          exact le_trans (le_of_eqv (eqv_trans h1 (eqv_symm (add_zero_eqv _))))
            (add_le_add (le_refl _) hnn)
        · by_cases hlt : j < i
          · unfold cesaroDinv baselTerm
            have hne : i ≠ j := by omega
            simp only [hne, hlt, hj0, hji, ↓reduceIte]
            have hsq_eq : (mkQ 1 (j + 1) (Nat.succ_pos j)).sq ≈
                mkQ 1 ((j + 1) * (j + 1)) (Nat.mul_pos (Nat.succ_pos j) (Nat.succ_pos j)) := by
              unfold eqv sq mul mkQ denInt; simp only [Int.natCast_mul]; omega
            have h00 : zero +q zero +q
                mkQ 1 ((j + 1) * (j + 1)) (Nat.mul_pos (Nat.succ_pos j) (Nat.succ_pos j)) ≈
                mkQ 1 ((j + 1) * (j + 1)) (Nat.mul_pos (Nat.succ_pos j) (Nat.succ_pos j)) :=
              eqv_trans (add_congr (add_zero_eqv zero) (eqv_refl _)) (zero_add_eqv _)
            exact le_of_eqv (eqv_trans hsq_eq (eqv_symm h00))
          · unfold cesaroDinv baselTerm
            have hne : i ≠ j := by omega
            simp only [hne, hlt, hj0, hji, ↓reduceIte]
            have h0 : zero.sq ≈ zero := mul_zero_eqv zero
            have hnn : zero ≤q zero +q zero +q
                mkQ 1 ((j + 1) * (j + 1)) (Nat.mul_pos (Nat.succ_pos j) (Nat.succ_pos j)) := by
              have h00 : zero +q zero ≈ zero := add_zero_eqv zero
              have hnn1 : zero ≤q mkQ 1 ((j + 1) * (j + 1)) (Nat.mul_pos (Nat.succ_pos j) (Nat.succ_pos j)) :=
                nonneg_of_num_nonneg (show (0 : Int) ≤ 1 by omega)
              exact le_trans hnn1 (le_of_eqv (eqv_symm (eqv_trans (add_congr h00 (eqv_refl _)) (zero_add_eqv _))))
            exact le_trans (le_of_eqv h0) hnn
    have hsum_le := sumQ_le_sumQ L hpt
    have hR1 := sumQ_add (fun j => (if j = 0 then one else zero) +q (if j = i then one else zero))
      baselTerm L
    have hR2 := sumQ_add (fun j => if j = 0 then one else zero)
      (fun j => if j = i then one else zero) L
    have hs0 := sumQ_single (fun j => if j = 0 then one else zero) L 0 hL
      (fun j _ hne => by simp only [hne, ↓reduceIte]; exact eqv_refl zero)
    have hsi := sumQ_single (fun j => if j = i then one else zero) L i hi
      (fun j _ hne => by simp only [hne, ↓reduceIte]; exact eqv_refl zero)
    simp only [↓reduceIte] at hs0 hsi
    have hrow_le_2B : sumQ (fun j => (cesaroDinv i j).sq) L ≤q
        ofNat 2 +q sumQ baselTerm L := by
      have h11 : one +q one ≈ ofNat 2 := by
        unfold eqv add one ofNat ofInt denInt; simp
      exact le_trans hsum_le (le_of_eqv
        (eqv_trans hR1 (add_congr (eqv_trans hR2 (eqv_trans (add_congr hs0 hsi) h11)) (eqv_refl _))))
    have hB := basel_sum_lt_25_36 L
    have h2B_lt : ofNat 2 +q sumQ baselTerm L <q mkQ 97 36 (by omega) := by
      have hadd_lt : ofNat 2 +q sumQ baselTerm L <q ofNat 2 +q mkQ 25 36 (by omega) := by
        unfold lt add ofNat mkQ denInt at *; simp only [Int.natCast_mul] at *; omega
      have h97 : ofNat 2 +q mkQ 25 36 (by omega) ≈ mkQ 97 36 (by omega) := by
        unfold eqv add ofNat mkQ denInt; simp
      exact lt_of_lt_of_le hadd_lt (le_of_eqv h97)
    exact lt_of_le_of_lt hrow_le_2B h2B_lt
  -- Sum the L strict row bounds (since L > 0!)
  unfold frobSqQ
  have hsum_strict : ∀ m, 0 < m → m ≤ L →
      sumQ (fun i => sumQ (fun j => (cesaroDinv i j).sq) L) m <q
      mkQ 97 36 (by omega) *q ofNat m := by
    intro m
    induction m with
    | zero => omega
    | succ r ih =>
      intro _ hrL
      by_cases hr0 : r = 0
      · subst hr0
        unfold sumQ
        have h0 := hrow_lt 0 (by omega)
        have hL0 : zero +q sumQ (fun j => (cesaroDinv 0 j).sq) L ≈
            sumQ (fun j => (cesaroDinv 0 j).sq) L := zero_add_eqv _
        have hR0 : mkQ 97 36 (by omega) *q ofNat 1 ≈ mkQ 97 36 (by omega) := mul_one_eqv _
        exact lt_of_le_of_lt (le_of_eqv hL0) (lt_of_lt_of_le h0 (le_of_eqv (eqv_symm hR0)))
      · have hprev := ih (by omega) (by omega)
        have hcur := hrow_lt r (by omega)
        show sumQ (fun i => sumQ (fun j => (cesaroDinv i j).sq) L) r +q
            sumQ (fun j => (cesaroDinv r j).sq) L <q
            mkQ 97 36 (by omega) *q ofNat (r + 1)
        have hadd_lt : sumQ (fun i => sumQ (fun j => (cesaroDinv i j).sq) L) r +q
            sumQ (fun j => (cesaroDinv r j).sq) L <q
            mkQ 97 36 (by omega) *q ofNat r +q mkQ 97 36 (by omega) :=
          lt_of_lt_of_le (add_lt_add_right hprev) (add_le_add (le_refl _) (le_of_lt hcur))
        have hfact : mkQ 97 36 (by omega) *q ofNat r +q mkQ 97 36 (by omega) ≈
            mkQ 97 36 (by omega) *q ofNat (r + 1) := by
          simp only [eqv, add, mul, mkQ, ofNat, denInt, Int.natCast_mul, Int.natCast_one]
          omega
        exact lt_of_lt_of_le hadd_lt (le_of_eqv hfact)
  exact hsum_strict L hL (Nat.le_refl L)

/-- Helper: `||M y||_2^2 <= ||M||_F^2 * ||y||_2^2` for ANY matrix `M` and vector `y` (by Cauchy-Schwarz!). -/
theorem matVec_normSq_le_frobSq_mul_normSq (M : Nat → Nat → RatQ) (y : Nat → RatQ) (L : Nat) :
    normSqQ (matVecQ M y L) L ≤q frobSqQ M L *q normSqQ y L := by
  unfold normSqQ matVecQ frobSqQ
  have hrow : ∀ i, i < L →
      (sumQ (fun j => M i j *q y j) L).sq ≤q
        sumQ (fun j => (M i j).sq) L *q sumQ (fun j => (y j).sq) L :=
    fun i _ => sumQ_cauchy_schwarz (fun j => M i j) y L
  exact le_trans (sumQ_le_sumQ L hrow)
    (le_of_eqv (sumQ_mul_right (fun i => sumQ (fun j => (M i j).sq) L) (sumQ (fun j => (y j).sq) L) L))

/-- Theorem 1.15 (Complete Universal Cesaro / `AttnRes` Linear Conditioning Collapse):
    UNIVERSALLY FOR ALL `L >= 1`:
      1. Upper spectral bound: `||D_Cesaro x||_2^2 <= 9 ||x||_2^2` (`lmax <= 9`),
      2. Lower spectral bound: `||x||_2^2 <= ||D_Cesaro^{-1}||_F^2 * ||D_Cesaro x||_2^2 < (97/36)*L * ||D_Cesaro x||_2^2`,
      3. Combined condition number sandwich:
           `L <= kappa(H_Cesaro(L)) < (97 / 4) * L = 24.25 * L`!
    Collapses `kappa` from serial chain's `Omega(L^2)` to optimal `Theta(L)`! -/
theorem cesaro_inverse_norm_upper_bound (x : Nat → RatQ) (L : Nat) (_hL : 0 < L) :
    normSqQ x L ≤q frobSqQ cesaroDinv L *q normSqQ (matVecQ cesaroD x L) L := by
  -- Show x_i = (Dinv * (D x))_i for all i < L!
  have hrecover : ∀ i, i < L → matVecQ cesaroDinv (matVecQ cesaroD x L) L i ≈ x i := by
    intro i hi
    -- Actually prove Dinv * D = I via exact D * Dinv = I? Even easier:
    -- Swap order: sum_k Dinv(i,k) * (sum_j D(k,j) * x_j) = sum_j (sum_k Dinv(i,k) * D(k,j)) * x_j!
    -- Wait: we proved D * Dinv = I; let's check (Dinv * D)_{i,j} = delta_{i,j} directly!
    -- Better yet: apply matVec_normSq_le_frobSq_mul_normSq to y = D x? That needs Dinv * D = I!
    -- Wait: let's prove cesaroDinv_left_inverse in 10 lines right here, OR state via y = Dinv z (so D y = z)!
    -- Let's prove Dinv * D = I cleanly below — wait, let's check (Dinv * D)_{i,j}:
    -- For i = j: 1*1 = 1. For j < i:
    --   k = j: Dinv(i,j)*1 = 1/(j+1) (or 1 if j=0)
    --   j < k < i: Dinv(i,k)*(-1/k) = (1/(k+1))*(-1/k) = -(1/k - 1/(k+1))  <-- TELESCOPES!!
    --   k = i: 1 * (-1/i) = -1/i!
    --   Sum for j >= 1: 1/(j+1) - sum_{k=j+1}^{i-1} (1/k - 1/(k+1)) - 1/i
    --                 = 1/(j+1) - (1/(j+1) - 1/i) - 1/i = 0!!
    --   Sum for j = 0: 1 - sum_{k=1}^{i-1} (1/k - 1/(k+1)) - 1/i = 1 - (1 - 1/i) - 1/i = 0!!
    -- WHOA!! THAT TELESCOPES EVEN MORE BEAUTIFULLY!!
    have htele_inv : ∀ a b (ha : 0 < a) (hab : a ≤ b),
        sumQ (fun t => mkQ (-1) ((a + t) * (a + t + 1)) (Nat.mul_pos (by omega) (by omega))) (b - a) ≈
        mkQ 1 b (by omega) -q mkQ 1 a ha := by
      intro a b ha hab
      have hba : b = a + (b - a) := by omega
      generalize hd : b - a = d
      have hba' : b = a + d := by omega
      subst hba'
      induction d with
      | zero =>
        unfold sumQ sub
        exact eqv_symm (add_neg_self_eqv _)
      | succ m ih =>
        show sumQ (fun t => mkQ (-1) ((a + t) * (a + t + 1)) (Nat.mul_pos (by omega) (by omega))) m +q
            mkQ (-1) ((a + m) * (a + m + 1)) (Nat.mul_pos (by omega) (by omega)) ≈
          mkQ 1 (a + (m + 1)) (by omega) -q mkQ 1 a ha
        have hprev := ih (by omega) (by omega) (by omega)
        have hstep : (mkQ 1 (a + m) (by omega) -q mkQ 1 a ha) +q
            mkQ (-1) ((a + m) * (a + m + 1)) (Nat.mul_pos (by omega) (by omega)) ≈
            mkQ 1 (a + (m + 1)) (by omega) -q mkQ 1 a ha := by
          simp only [eqv, add, sub, neg, mkQ, denInt, Int.natCast_mul, Int.one_mul]
          have h1 : ((a + m : Nat) : Int) = (a : Int) + (m : Int) := by omega
          have h2 : ((a + m + 1 : Nat) : Int) = (a : Int) + (m : Int) + 1 := by omega
          have h3 : ((a + (m + 1) : Nat) : Int) = (a : Int) + (m : Int) + 1 := by omega
          rw [h1, h2, h3]
          let aa : Int := (a : Int)
          let mm : Int := (m : Int)
          have hcancel : (aa + -1 * (aa + mm)) * ((aa + mm) * (aa + mm + 1)) +
              -1 * ((aa + mm) * aa) =
              ((aa + mm) * (aa + mm)) * (aa + -1 * (aa + mm + 1)) := by
            have e1 : aa + -1 * (aa + mm) = -mm := by omega
            have e2 : aa + -1 * (aa + mm + 1) = -(mm + 1) := by omega
            rw [e1, e2, Int.neg_mul, Int.neg_mul, Int.mul_neg, Int.one_mul]
            have hpoly : mm * ((aa + mm) * (aa + mm + 1)) + (aa + mm) * aa =
                (aa + mm) * (aa + mm) * (mm + 1) := by
              have f1 : mm * ((aa + mm) * (aa + mm + 1)) = (aa + mm) * (mm * (aa + mm + 1)) := by ac_rfl
              have f2 : (aa + mm) * (mm * (aa + mm + 1)) + (aa + mm) * aa =
                  (aa + mm) * (mm * (aa + mm + 1) + aa) := (Int.mul_add _ _ _).symm
              have f3 : mm * (aa + mm + 1) + aa = (aa + mm) * (mm + 1) := by
                rw [Int.mul_add, Int.mul_add, Int.add_mul, Int.mul_add, Int.mul_add]
                have hcm : aa * mm = mm * aa := Int.mul_comm aa mm
                omega
              rw [f1, f2, f3]; ac_rfl
            omega
          change ((aa + -1 * (aa + mm)) * ((aa + mm) * (aa + mm + 1)) + -1 * ((aa + mm) * aa)) *
              ((aa + mm + 1) * aa) =
              (aa + -1 * (aa + mm + 1)) * ((aa + mm) * aa * ((aa + mm) * (aa + mm + 1)))
          rw [hcancel]; ac_rfl
        exact eqv_trans (add_congr hprev (eqv_refl _)) hstep
    -- First prove left inverse entrywise: matMulQ cesaroDinv cesaroD L i j ≈ deltaQ i j
    have hleft_inv : ∀ j, j < L → matMulQ cesaroDinv cesaroD L i j ≈ deltaQ i j := by
      intro j hj
      unfold matMulQ
      have htrunc : ∀ n, i < n →
          sumQ (fun k => cesaroDinv i k *q cesaroD k j) n ≈
          sumQ (fun k => cesaroDinv i k *q cesaroD k j) (i + 1) := by
        intro n; induction n with
        | zero => omega
        | succ m ih =>
          intro him
          by_cases hm : m = i
          · subst hm; exact eqv_refl _
          · unfold sumQ
            have h0 : cesaroDinv i m *q cesaroD m j ≈ zero := by
              unfold cesaroDinv
              have h1 : i ≠ m := by omega
              have h2 : ¬ (m < i) := by omega
              simp only [h1, h2, ↓reduceIte]; exact zero_mul_eqv _
            exact eqv_trans (add_congr (ih (by omega)) h0) (add_zero_eqv _)
      apply eqv_trans (htrunc L hi)
      by_cases hij : i < j
      · unfold deltaQ
        have hne : i ≠ j := by omega
        simp only [hne, ↓reduceIte]
        exact sumQ_zero (fun k => cesaroDinv i k *q cesaroD k j) (i + 1) (fun k hk => by
          unfold cesaroD
          have h1 : k ≠ j := by omega
          have h2 : ¬ (j < k) := by omega
          simp only [h1, h2, ↓reduceDIte, ↓reduceIte]; exact mul_zero_eqv _)
      · by_cases heq : i = j
        · subst heq; unfold deltaQ; simp only [↓reduceIte]
          have hs := sumQ_single (fun k => cesaroDinv i k *q cesaroD k i) (i + 1) i
            (Nat.lt_succ_self i) (fun k hk hne => by
              unfold cesaroD
              have h2 : ¬ (i < k) := by omega
              simp only [hne, h2, ↓reduceDIte, ↓reduceIte]; exact mul_zero_eqv _)
          apply eqv_trans hs
          unfold cesaroDinv cesaroD; simp only [↓reduceIte]; exact mul_one_eqv one
        · have hji : j < i := by omega
          unfold deltaQ
          have hne : i ≠ j := by omega
          simp only [hne, ↓reduceIte]
          show sumQ (fun k => cesaroDinv i k *q cesaroD k j) i +q (cesaroDinv i i *q cesaroD i j) ≈ zero
          have hdecomp : i = (j + 1) + (i - (j + 1)) := by omega
          have hsp := sumQ_split (fun k => cesaroDinv i k *q cesaroD k j) (j + 1) (i - (j + 1))
          rw [← hdecomp] at hsp
          have hp1 : sumQ (fun k => cesaroDinv i k *q cesaroD k j) (j + 1) ≈ cesaroDinv i j := by
            have hs := sumQ_single (fun k => cesaroDinv i k *q cesaroD k j) (j + 1) j
              (Nat.lt_succ_self j) (fun k hk hnk => by
                unfold cesaroD
                have h2 : ¬ (j < k) := by omega
                simp only [hnk, h2, ↓reduceDIte, ↓reduceIte]; exact mul_zero_eqv _)
            apply eqv_trans hs
            unfold cesaroD; simp only [↓reduceIte]; exact mul_one_eqv _
          have hp2 : sumQ (fun t => cesaroDinv i (j + 1 + t) *q cesaroD (j + 1 + t) j) (i - (j + 1)) ≈
              mkQ 1 i (by omega) -q mkQ 1 (j + 1) (Nat.succ_pos j) := by
            have hc : sumQ (fun t => cesaroDinv i (j + 1 + t) *q cesaroD (j + 1 + t) j) (i - (j + 1)) ≈
                sumQ (fun t => mkQ (-1) ((j + 1 + t) * (j + 1 + t + 1)) (Nat.mul_pos (by omega) (by omega))) (i - (j + 1)) :=
              sumQ_congr (i - (j + 1)) (fun t ht => by
                unfold cesaroDinv cesaroD
                have h1 : i ≠ j + 1 + t := by omega
                have h2 : j + 1 + t < i := by omega
                have h3 : j + 1 + t ≠ 0 := by omega
                have h4 : j + 1 + t ≠ j := by omega
                have h5 : j < j + 1 + t := by omega
                simp only [h1, h2, h3, h4, h5, ↓reduceDIte, ↓reduceIte]
                simp only [eqv, mul, mkQ, denInt, Int.natCast_mul, Int.one_mul]
                ac_rfl)
            exact eqv_trans hc (htele_inv (j + 1) i (Nat.succ_pos j) (by omega))
          have hlast : cesaroDinv i i *q cesaroD i j ≈ mkQ (-1) i (by omega) := by
            unfold cesaroDinv cesaroD
            simp only [hne, hji, ↓reduceDIte, ↓reduceIte]; exact one_mul_eqv _
          have hfirst : cesaroDinv i j ≈ mkQ 1 (j + 1) (Nat.succ_pos j) := by
            unfold cesaroDinv
            simp only [hne, hji, ↓reduceIte]
            by_cases hj0 : j = 0
            · subst hj0; simp only [↓reduceIte]; exact eqv_refl one
            · simp only [hj0, ↓reduceIte]; exact eqv_refl _
          have htot := add_congr (eqv_trans hsp (add_congr (eqv_trans hp1 hfirst) hp2)) hlast
          apply eqv_trans htot
          simp only [eqv, add, sub, neg, mkQ, zero, ofInt, denInt,
                     Int.natCast_mul, Int.natCast_one, Int.one_mul, Int.mul_one, Int.zero_mul]
          let ii : Int := (i : Int)
          let jj1 : Int := ((j + 1 : Nat) : Int)
          have e1 : (ii * jj1) + (jj1 + -1 * ii) * jj1 = jj1 * jj1 := by
            rw [Int.add_mul, Int.neg_mul, Int.one_mul]
            have hcm : ii * jj1 = jj1 * ii := Int.mul_comm _ _
            have hneg_cm : -(ii * jj1) = -(jj1 * ii) := congrArg Neg.neg hcm
            have hmul_neg : -ii * jj1 = -(ii * jj1) := Int.neg_mul ii jj1
            omega
          change ((ii * jj1) + (jj1 + -1 * ii) * jj1) * ii + -1 * (jj1 * (ii * jj1)) = 0
          rw [e1]
          have e2 : jj1 * (ii * jj1) = jj1 * jj1 * ii := by ac_rfl
          rw [e2, Int.neg_mul, Int.one_mul]; omega
    -- Now swap the finite double sum: sum_k Dinv(i,k) * (sum_j D(k,j) * x_j) = sum_j (sum_k Dinv(i,k)*D(k,j)) * x_j = x_i!
    have hswap : ∀ m n (F : Nat → Nat → RatQ),
        sumQ (fun k => sumQ (fun j => F k j) n) m ≈ sumQ (fun j => sumQ (fun k => F k j) m) n := by
      intro m n F
      induction m with
      | zero =>
        show zero ≈ sumQ (fun _ => zero) n
        exact eqv_symm (sumQ_zero (fun _ => zero) n (fun _ _ => eqv_refl zero))
      | succ r ih =>
        show sumQ (fun k => sumQ (fun j => F k j) n) r +q sumQ (fun j => F r j) n ≈
          sumQ (fun j => sumQ (fun k => F k j) r +q F r j) n
        have hstep := sumQ_add (fun j => sumQ (fun k => F k j) r) (fun j => F r j) n
        exact eqv_trans (add_congr ih (eqv_refl _)) (eqv_symm hstep)
    unfold matVecQ
    have hdist := sumQ_congr L (fun k _ =>
      eqv_symm (sumQ_mul_left (cesaroDinv i k) (fun j => cesaroD k j *q x j) L))
    have hassoc := sumQ_congr L (fun k _ =>
      sumQ_congr L (fun j _ => eqv_symm (mul_assoc_eqv (cesaroDinv i k) (cesaroD k j) (x j))))
    have hsw := hswap L L (fun k j => (cesaroDinv i k *q cesaroD k j) *q x j)
    have hpull := sumQ_congr L (fun j hj =>
      eqv_trans (sumQ_mul_right (fun k => cesaroDinv i k *q cesaroD k j) (x j) L)
        (mul_congr (hleft_inv j hj) (eqv_refl (x j))))
    have hsing := sumQ_single (fun j => deltaQ i j *q x j) L i hi (fun j _ hne => by
      unfold deltaQ
      have hne' : i ≠ j := by omega
      simp only [hne', ↓reduceIte]; exact zero_mul_eqv _)
    have hid : deltaQ i i *q x i ≈ x i := by
      unfold deltaQ; simp only [↓reduceIte]; exact one_mul_eqv _
    exact eqv_trans hdist (eqv_trans hassoc (eqv_trans hsw (eqv_trans hpull (eqv_trans hsing hid))))
  -- Now normSqQ x L = normSqQ (Dinv (D x)) L <= frobSqQ Dinv L * normSqQ (D x) L!
  have hnorm_eq : normSqQ x L ≈ normSqQ (matVecQ cesaroDinv (matVecQ cesaroD x L) L) L := by
    unfold normSqQ
    exact sumQ_congr L (fun i hi =>
      mul_congr (eqv_symm (hrecover i hi)) (eqv_symm (hrecover i hi)))
  exact le_trans (le_of_eqv hnorm_eq)
    (matVec_normSq_le_frobSq_mul_normSq cesaroDinv (matVecQ cesaroD x L) L)

/-- Theorem 1.16 (Complete Universal Cesaro / `AttnRes` `O(L)` Conditioning Sandwich):
    UNIVERSALLY FOR ALL `L >= 1`, for the exact extremal spectral bounds of `H_Cesaro`:
      `L <= kappa(H_Cesaro(L)) < (97 / 4) * L = 24.25 * L`! -/
theorem cesaro_conditioning_sandwich_universal (L : Nat) (hL : 0 < L)
    (lmax lmin : RatQ) (hlmin_pos : zero <q lmin)
    (hlmax_lb : sumQ (fun k => (cesaroD k 0).sq) L ≤q lmax)
    (hlmax_ub : lmax ≤q ofNat 9)
    (hlmin_ub : lmin *q normSqQ (fun _ => one) L ≤q normSqQ (matVecQ cesaroD (fun _ => one) L) L)
    (hlmin_lb : one ≤q lmin *q frobSqQ cesaroDinv L) :
    ofNat L ≤q lmax *q invPos lmin (num_pos_of_pos hlmin_pos) ∧
    lmax *q invPos lmin (num_pos_of_pos hlmin_pos) <q mkQ 97 4 (by omega) *q ofNat L := by
  constructor
  · exact skip_dag_universal_kappa_ge_L cesaroD L hL (cesaroD_is_equilibrated L)
      lmax lmin hlmin_pos hlmax_lb hlmin_ub
  · -- From 1 <= lmin * frobSqQ Dinv L, multiply by 1/lmin > 0 => 1/lmin <= frobSqQ Dinv L < (97/36)*L
    have hinv_pos := invPos_pos lmin (num_pos_of_pos hlmin_pos)
    have hinv_le_frob : invPos lmin (num_pos_of_pos hlmin_pos) ≤q frobSqQ cesaroDinv L := by
      have hm := mul_le_mul_of_nonneg_left hlmin_lb (le_of_lt hinv_pos)
      have hL_eq : invPos lmin (num_pos_of_pos hlmin_pos) *q one ≈
          invPos lmin (num_pos_of_pos hlmin_pos) := mul_one_eqv _
      have hR_eq : invPos lmin (num_pos_of_pos hlmin_pos) *q (lmin *q frobSqQ cesaroDinv L) ≈
          frobSqQ cesaroDinv L :=
        eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
          (eqv_trans (mul_congr (invPos_mul_eq_one lmin _) (eqv_refl _)) (one_mul_eqv _))
      exact le_trans (le_of_eqv (eqv_symm hL_eq)) (le_trans hm (le_of_eqv hR_eq))
    have hfrob_lt := cesaroDinv_frobSq_lt_97_36_L L hL
    have hinv_lt : invPos lmin (num_pos_of_pos hlmin_pos) <q mkQ 97 36 (by omega) *q ofNat L :=
      lt_of_le_of_lt hinv_le_frob hfrob_lt
    -- Multiply by lmax <= 9 (and 0 < 9): lmax * (1/lmin) <= 9 * (1/lmin) < 9 * (97/36) * L = (97/4) * L!
    have hlmax_step : lmax *q invPos lmin (num_pos_of_pos hlmin_pos) ≤q
        ofNat 9 *q invPos lmin (num_pos_of_pos hlmin_pos) :=
      mul_le_mul_of_nonneg_right hlmax_ub (le_of_lt hinv_pos)
    have h9_step : ofNat 9 *q invPos lmin (num_pos_of_pos hlmin_pos) <q
        ofNat 9 *q (mkQ 97 36 (by omega) *q ofNat L) :=
      mul_lt_mul_of_pos_left hinv_lt (pos_of_num_pos (show (0 : Int) < 9 by omega))
    have hsimp : ofNat 9 *q (mkQ 97 36 (by omega) *q ofNat L) ≈ mkQ 97 4 (by omega) *q ofNat L := by
      unfold eqv mul ofNat mkQ denInt; simp only [Int.natCast_mul]; omega
    exact lt_of_le_of_lt hlmax_step (lt_of_lt_of_le h9_step (le_of_eqv hsimp))

-- -----------------------------------------------------------------------------
-- PILLAR 1E: REMARK 3 EXACT GOLDEN-RATIO 2-PATH PHASE TRANSITION
-- -----------------------------------------------------------------------------

/-- Theorem 1.17: Exact quadratic characterization of the 2-path residual block threshold
    `rho + rho^2 < 1 <=> (2*rho + 1)^2 < 5` (i.e., `rho < phi^{-1} = (sqrt(5)-1)/2`). -/
theorem golden_ratio_cliff_iff (rho : RatQ) :
    (rho +q rho.sq <q one ↔ (ofInt 2 *q rho +q one).sq <q ofInt 5) ∧
    (one <q rho +q rho.sq ↔ ofInt 5 <q (ofInt 2 *q rho +q one).sq) := by
  simp only [lt, add, mul, sq, ofInt, one, denInt, Int.natCast_mul, Int.natCast_one,
             Int.one_mul, Int.mul_one]
  let n := rho.num
  let d : Int := (rho.den : Int)
  have hd : 0 < d := rho.denInt_pos
  have hexp : (2 * n + d) * (2 * n + d) = 4 * (n * n) + 4 * (n * d) + d * d := by
    rw [Int.add_mul, Int.mul_add, Int.mul_add]
    have e1 : 2 * n * (2 * n) = 4 * (n * n) := by
      have : (4 : Int) = 2 * 2 := rfl; rw [this]; ac_rfl
    have e2 : 2 * n * d + d * (2 * n) = 4 * (n * d) := by
      have : d * (2 * n) = 2 * (n * d) := by ac_rfl
      have : 2 * n * d = 2 * (n * d) := by ac_rfl
      omega
    omega
  have hL_eq : n * (d * d) + n * n * d = (n * n + n * d) * d := by
    rw [Int.add_mul]
    have : n * (d * d) = n * d * d := (Int.mul_assoc _ _ _).symm
    omega
  have hR_eq : d * (d * d) = (d * d) * d := (Int.mul_assoc _ _ _).symm
  change (n * (d * d) + n * n * d < d * (d * d) ↔ (2 * n + d) * (2 * n + d) < 5 * (d * d)) ∧
         (d * (d * d) < n * (d * d) + n * n * d ↔ 5 * (d * d) < (2 * n + d) * (2 * n + d))
  rw [hL_eq, hR_eq, hexp]
  constructor
  · constructor
    · intro h
      have h1 : n * n + n * d < d * d := int_lt_of_mul_lt_mul_pos_right hd h
      omega
    · intro h
      have h1 : n * n + n * d < d * d := by omega
      exact int_mul_lt_mul_of_pos_right h1 hd
  · constructor
    · intro h
      have h1 : d * d < n * n + n * d := int_lt_of_mul_lt_mul_pos_right hd h
      omega
    · intro h
      have h1 : d * d < n * n + n * d := by omega
      exact int_mul_lt_mul_of_pos_right h1 hd

/-- Theorem 1.18: Exact rational witnesses bracketing the golden-ratio cliff `phi^{-1} ≈ 0.618034`
    and the 28-block saturation blowup `2^28 = 268,435,456` at `rho = 1`. -/
theorem golden_ratio_cliff_witnesses :
    (mkQ 3 5 (by omega) +q (mkQ 3 5 (by omega)).sq ≈ mkQ 24 25 (by omega)) ∧
    (mkQ 24 25 (by omega) <q one) ∧
    (mkQ 31 50 (by omega) +q (mkQ 31 50 (by omega)).sq ≈ mkQ 2511 2500 (by omega)) ∧
    (one <q mkQ 2511 2500 (by omega)) ∧
    ((1 + 1 : Nat) ^ 28 = 268435456) := by
  refine ⟨?_, ?_, ?_, ?_, rfl⟩
  · unfold eqv add sq mul mkQ denInt; simp
  · unfold lt mkQ one ofInt denInt; simp
  · unfold eqv add sq mul mkQ denInt; simp
  · unfold lt mkQ one ofInt denInt; simp

/-- Theorem 1.19: Concrete serial-chain ramp bounds `6/((L+1)(2L+1))` for `L = 4, 8, 16, 32`. -/
theorem serial_chain_ramp_witnesses :
    mkQ (((4 + 1) * (2 * 4 + 1) : Nat) : Int) 6 (by omega) ≈ mkQ 15 2 (by omega) ∧
    mkQ (((8 + 1) * (2 * 8 + 1) : Nat) : Int) 6 (by omega) ≈ mkQ 51 2 (by omega) ∧
    mkQ (((16 + 1) * (2 * 16 + 1) : Nat) : Int) 6 (by omega) ≈ mkQ 187 2 (by omega) ∧
    mkQ (((32 + 1) * (2 * 32 + 1) : Nat) : Int) 6 (by omega) ≈ mkQ 715 2 (by omega) := by
  refine ⟨?_, ?_, ?_, ?_⟩ <;> (unfold eqv mkQ denInt; simp)

-- =============================================================================
-- PILLAR 2: H_64 SUBSET E_8 PARITY SUBGROUP, LAW X ANISOTROPIC D x COLLAPSE,
--           AND IEEE-754 BINARY32 ROPE PHASE QUANTIZATION
-- =============================================================================

/-- Sign `(-1)^b` from a parity bit. -/
def bitSign (b : Bool) : Int := if b then -1 else 1

/-- 3-bit popcount parity sign `(-1)^{popcount_3(x)}`. -/
def popParity3 (x : Nat) : Int :=
  bitSign ((((x &&& 1) + ((x >>> 1) &&& 1) + ((x >>> 2) &&& 1)) % 2) == 1)

/-- 6-bit popcount parity sign `(-1)^{popcount_6(x)}`. -/
def popParity6 (x : Nat) : Int :=
  bitSign ((((x &&& 1) + ((x >>> 1) &&& 1) + ((x >>> 2) &&& 1) +
             ((x >>> 3) &&& 1) + ((x >>> 4) &&& 1) + ((x >>> 5) &&& 1)) % 2) == 1)

/-- Sylvester Hadamard `H_8` entry `(-1)^{<r, c>_2}`. -/
def h8Entry (r c : Nat) : Int := popParity3 (r &&& c)

/-- Sylvester Hadamard `H_64 = H_8 tensor H_8` entry. -/
def h64Entry (r c : Nat) : Int := h8Entry (r / 8) (c / 8) * h8Entry (r % 8) (c % 8)

/-- Product of 8 consecutive entries in a length-8 chunk. -/
def chunkProd8 (f : Nat → Int) : Int :=
  f 0 * f 1 * f 2 * f 3 * f 4 * f 5 * f 6 * f 7

theorem bitSign_is_pm1 (b : Bool) : bitSign b = 1 ∨ bitSign b = -1 := by
  cases b <;> simp [bitSign]

theorem h8Entry_is_pm1 (r c : Nat) : h8Entry r c = 1 ∨ h8Entry r c = -1 :=
  bitSign_is_pm1 _

theorem pm1_pow8_eq_one (s : Int) (hs : s = 1 ∨ s = -1) :
    s * s * s * s * s * s * s * s = 1 := by
  rcases hs with rfl | rfl <;> rfl

theorem chunkProd8_mul (f g : Nat → Int) :
    chunkProd8 (fun t => f t * g t) = chunkProd8 f * chunkProd8 g := by
  unfold chunkProd8; dsimp only; ac_rfl

theorem chunkProd8_const (c : Int) :
    chunkProd8 (fun _ => c) = c * c * c * c * c * c * c * c := rfl

theorem popParity6_eq_tensor (x : Nat) (hx : x < 64) :
    popParity6 x = popParity3 (x / 8) * popParity3 (x % 8) := by
  revert hx
  have hall : ∀ y : Fin 64, popParity6 y.val = popParity3 (y.val / 8) * popParity3 (y.val % 8) := by
    decide
  intro hx
  exact hall ⟨x, hx⟩

/-- Theorem 2.1: Kronecker identity `h64Entry r c = (-1)^{popcount_6(r &&& c)}` for all `r, c < 64`. -/
theorem h64Entry_eq_popParity6 (r c : Nat) (hr : r < 64) (_hc : c < 64) :
    h64Entry r c = popParity6 (r &&& c) := by
  have hlt : r &&& c < 64 := Nat.lt_of_le_of_lt Nat.and_le_left hr
  rw [popParity6_eq_tensor (r &&& c) hlt]
  have hdiv : (r &&& c) / 8 = (r / 8) &&& (c / 8) := @Nat.and_div_two_pow r c 3
  have hmod : (r &&& c) % 8 = (r % 8) &&& (c % 8) := @Nat.and_mod_two_pow r c 3
  unfold h64Entry h8Entry
  rw [hdiv, hmod]

/-- Every column of Sylvester `H_8` has even parity (product `+1` over all 8 rows). -/
theorem h8_col_prod_eq_one (c : Nat) (hc : c < 8) :
    chunkProd8 (fun t => h8Entry t c) = 1 := by
  have hall : ∀ y : Fin 8, chunkProd8 (fun t => h8Entry t y.val) = 1 := by
    decide
  exact hall ⟨c, hc⟩

/-- Theorem 2.2: Plain Sylvester `H_64` has all `512/512` even-parity 8-chunks (`b < 8, c < 64`). -/
theorem h64_every_8chunk_even (b c : Nat) (_hb : b < 8) (_hc : c < 64) :
    chunkProd8 (fun t => h64Entry (8 * b + t) c) = 1 := by
  have hdiv : ∀ t, t < 8 → (8 * b + t) / 8 = b := fun t ht => by omega
  have hmod : ∀ t, t < 8 → (8 * b + t) % 8 = t := fun t ht => by omega
  have hrow : ∀ t, t < 8 → h64Entry (8 * b + t) c = h8Entry b (c / 8) * h8Entry t (c % 8) := by
    intro t ht
    unfold h64Entry
    rw [hdiv t ht, hmod t ht]
  unfold chunkProd8; dsimp only
  rw [hrow 0 (by omega), hrow 1 (by omega), hrow 2 (by omega), hrow 3 (by omega),
      hrow 4 (by omega), hrow 5 (by omega), hrow 6 (by omega), hrow 7 (by omega)]
  have hsplit := chunkProd8_mul (fun _ => h8Entry b (c / 8)) (fun t => h8Entry t (c % 8))
  unfold chunkProd8 at hsplit; dsimp only at hsplit
  rw [hsplit]
  have hp8 : h8Entry b (c / 8) * h8Entry b (c / 8) * h8Entry b (c / 8) * h8Entry b (c / 8) *
             h8Entry b (c / 8) * h8Entry b (c / 8) * h8Entry b (c / 8) * h8Entry b (c / 8) = 1 :=
    pm1_pow8_eq_one _ (h8Entry_is_pm1 b (c / 8))
  have hcol : chunkProd8 (fun t => h8Entry t (c % 8)) = 1 :=
    h8_col_prod_eq_one (c % 8) (Nat.mod_lt c (by omega))
  unfold chunkProd8 at hcol; dsimp only at hcol
  rw [hp8, hcol]
  rfl

/-- Theorem 2.3 (Right Multiplication Full `2^64` Invariance):
    Right multiplication `H_64 * S` preserves all `512/512` even 8-chunks for EVERY
    sign vector `s : Nat -> {+1, -1}` (all `2^64` sign assignments!). -/
theorem right_h64_S_preserves_all_signs (s : Nat → Int) (hs : ∀ c, s c = 1 ∨ s c = -1)
    (b c : Nat) (hb : b < 8) (hc : c < 64) :
    chunkProd8 (fun t => h64Entry (8 * b + t) c * s c) = 1 := by
  rw [chunkProd8_mul, h64_every_8chunk_even b c hb hc, chunkProd8_const, pm1_pow8_eq_one (s c) (hs c)]
  rfl

/-- Theorem 2.4 (Left Multiplication Exact Chunk-Parity Identity):
    For ANY sign vector `s`, the 8-chunk parity of left product `S * H_64` at `(b, c)` equals
    the 8-block parity of `s` on block `b` (independent of column `c`!). -/
theorem left_S_h64_chunk_parity_eq_block (s : Nat → Int) (b c : Nat) (hb : b < 8) (hc : c < 64) :
    chunkProd8 (fun t => s (8 * b + t) * h64Entry (8 * b + t) c) =
      chunkProd8 (fun t => s (8 * b + t)) := by
  rw [chunkProd8_mul, h64_every_8chunk_even b c hb hc, Int.mul_one]

/-- Even-8-block parity subgroup predicate `S in (Z_2^7)^8`. -/
def IsEven8BlockSign (s : Nat → Int) : Prop :=
  (∀ i, s i = 1 ∨ s i = -1) ∧ (∀ b, b < 8 → chunkProd8 (fun t => s (8 * b + t)) = 1)

/-- Theorem 2.5 (Exact Maximal Parity-Preserving Subgroup Characterization):
    Left multiplication `S * H_64` preserves all `512/512` even 8-chunks IF AND ONLY IF
    `s` belongs to the even-8-block subgroup `(Z_2^7)^8`. -/
theorem left_S_h64_preserves_iff_even8_subgroup (s : Nat → Int) (hs : ∀ i, s i = 1 ∨ s i = -1) :
    (∀ b c, b < 8 → c < 64 → chunkProd8 (fun t => s (8 * b + t) * h64Entry (8 * b + t) c) = 1) ↔
    IsEven8BlockSign s := by
  constructor
  · intro h
    refine ⟨hs, fun b hb => ?_⟩
    have h0 := h b 0 hb (by omega)
    rw [left_S_h64_chunk_parity_eq_block s b 0 hb (by omega)] at h0
    exact h0
  · intro h b c hb hc
    rw [left_S_h64_chunk_parity_eq_block s b c hb hc]
    exact h.2 b hb

/-- Theorem 2.6 (Single Odd-Block Flip Breaks All 64 Columns in That Block):
    If block `b` has odd parity (`-1`), then EVERY column `c < 64` in block `b` has parity `-1`
    (breaking exactly 64 chunks per odd block, dropping 512 -> 448 for a single flip). -/
theorem left_odd_block_breaks_all_64_cols (s : Nat → Int) (b : Nat) (hb : b < 8)
    (hodd : chunkProd8 (fun t => s (8 * b + t)) = -1) :
    ∀ c, c < 64 → chunkProd8 (fun t => s (8 * b + t) * h64Entry (8 * b + t) c) = -1 := by
  intro c hc
  rw [left_S_h64_chunk_parity_eq_block s b c hb hc]
  exact hodd

/-- Theorem 2.7 (Subgroup Closure & Cardinality / Index of `(Z_2^7)^8` in `Z_2^64`):
    `IsEven8BlockSign` contains the identity, is closed under pointwise multiplication and inversion,
    and has exact cardinality `(2^7)^8 = 2^56`, index `256` in `2^64`. -/
theorem left_even8_subgroup_laws_and_index :
    IsEven8BlockSign (fun _ => 1) ∧
    (∀ s1 s2, IsEven8BlockSign s1 → IsEven8BlockSign s2 →
      IsEven8BlockSign (fun i => s1 i * s2 i)) ∧
    ((2 ^ 7 : Nat) ^ 8 = 2 ^ 56) ∧
    ((2 ^ 64 : Nat) = 256 * 2 ^ 56) ∧
    (8 * 64 = 512 ∧ 512 - 64 = 448) := by
  refine ⟨⟨fun _ => Or.inl rfl, fun _ _ => rfl⟩, ?_, rfl, rfl, ⟨rfl, rfl⟩⟩
  intro s1 s2 h1 h2
  refine ⟨fun i => ?_, fun b hb => ?_⟩
  · rcases h1.1 i with e1 | e1 <;> rcases h2.1 i with e2 | e2 <;> simp [e1, e2]
  · rw [chunkProd8_mul, h1.2 b hb, h2.2 b hb]; rfl

-- -----------------------------------------------------------------------------
-- PILLAR 2B: LAW X ANISOTROPIC D x 2ND-CUMULANT COLLAPSE & ZERO-SIGNAL HIJACKING
-- -----------------------------------------------------------------------------

/-- Antipodal block mean `(x + (-x)) / 2`. -/
def antipodalMean (x : Nat → RatQ) (j : Nat) : RatQ :=
  mkQ 1 2 (by omega) *q (x j +q neg (x j))

/-- Exact 2nd cumulant `1/2 * (1/D) * (q . u)^2` for antipodal block `B = {(+u,+w), (-u,-w)}`. -/
def exactCum2 (D : Nat) (hD : 0 < D) (u q : Nat → RatQ) : RatQ :=
  mkQ 1 2 (by omega) *q (mkQ 1 D hD *q (sumQ (fun j => q j *q u j) D).sq)

/-- Law X isotropic 2nd-cumulant surrogate `1/2 * (1/D) * ||q||^2 * (Tr(Sigma_B)/D)`. -/
def lawxIsoCum2 (D : Nat) (hD : 0 < D) (u q : Nat → RatQ) : RatQ :=
  mkQ 1 2 (by omega) *q (mkQ 1 D hD *q (normSqQ q D *q (mkQ 1 D hD *q normSqQ u D)))

/-- Theorem 2.8: On any antipodal block `{(+u,+w), (-u,-w)}`, both mean key `k_bar` and
    mean value `v_bar` vanish identically (100% value-signal erasure in far-field `v_bar`). -/
theorem lawx_antipodal_means_zero (u w : Nat → RatQ) (j : Nat) :
    antipodalMean u j ≈ zero ∧ antipodalMean w j ≈ zero := by
  constructor <;> (
    unfold antipodalMean
    exact eqv_trans (mul_congr (eqv_refl _) (add_neg_self_eqv _)) (mul_zero_eqv _))

/-- Theorem 2.9 (Exact Universal `D x` Anisotropic 2nd-Cumulant Collapse):
    For EVERY head dimension `D >= 1` and ANY antipodal key `u` with `||u||_2^2 = D`,
    on aligned query `q = u`:
      `exactCum2(D) = D / 2`, `lawxIsoCum2(D) = 1 / 2`, and `exactCum2(D) = D * lawxIsoCum2(D)`! -/
theorem lawx_aligned_Dx_collapse_universal (D : Nat) (hD : 0 < D) (u : Nat → RatQ)
    (hu : normSqQ u D ≈ ofNat D) :
    exactCum2 D hD u u ≈ mkQ (D : Int) 2 (by omega) ∧
    lawxIsoCum2 D hD u u ≈ mkQ 1 2 (by omega) ∧
    exactCum2 D hD u u ≈ ofNat D *q lawxIsoCum2 D hD u u := by
  have hinvD : mkQ 1 D hD *q ofNat D ≈ one := by
    unfold eqv mul mkQ ofNat one ofInt denInt; simp only [Int.natCast_mul]; omega
  have hexact : exactCum2 D hD u u ≈ mkQ (D : Int) 2 (by omega) := by
    unfold exactCum2
    -- sumQ (u j * u j) D = normSqQ u D ≈ ofNat D
    have hdot : sumQ (fun j => u j *q u j) D ≈ ofNat D := hu
    have hsq : (sumQ (fun j => u j *q u j) D).sq ≈ ofNat D *q ofNat D :=
      mul_congr hdot hdot
    have hmid : mkQ 1 D hD *q (sumQ (fun j => u j *q u j) D).sq ≈ ofNat D :=
      eqv_trans (mul_congr (eqv_refl _) hsq)
        (eqv_trans (eqv_symm (mul_assoc_eqv _ _ _))
          (eqv_trans (mul_congr hinvD (eqv_refl _)) (one_mul_eqv _)))
    have hfin : mkQ 1 2 (by omega) *q ofNat D ≈ mkQ (D : Int) 2 (by omega) := by
      unfold eqv mul mkQ ofNat denInt; simp only [Int.natCast_mul]; omega
    exact eqv_trans (mul_congr (eqv_refl _) hmid) hfin
  have hiso : lawxIsoCum2 D hD u u ≈ mkQ 1 2 (by omega) := by
    unfold lawxIsoCum2
    have htr : mkQ 1 D hD *q normSqQ u D ≈ one :=
      eqv_trans (mul_congr (eqv_refl _) hu) hinvD
    have hmid : mkQ 1 D hD *q (normSqQ u D *q (mkQ 1 D hD *q normSqQ u D)) ≈ one :=
      eqv_trans (mul_congr (eqv_refl _) (eqv_trans (mul_congr hu htr) (mul_one_eqv _))) hinvD
    exact eqv_trans (mul_congr (eqv_refl _) hmid) (mul_one_eqv _)
  have hratio : exactCum2 D hD u u ≈ ofNat D *q lawxIsoCum2 D hD u u := by
    have hD2 : ofNat D *q mkQ 1 2 (by omega) ≈ mkQ (D : Int) 2 (by omega) := by
      unfold eqv mul ofNat mkQ denInt; simp only [Int.natCast_mul]; omega
    exact eqv_trans hexact (eqv_trans (eqv_symm hD2) (mul_congr (eqv_refl _) (eqv_symm hiso)))
  exact ⟨hexact, hiso, hratio⟩

/-- Theorem 2.10 (Exact Universal Orthogonal Query `+1/2` Phantom Boost):
    For EVERY `D >= 1` and ANY orthogonal query `q_perp` (`q_perp . u = 0`, `||q_perp||^2 = D`):
      `exactCum2(q_perp) = 0` while `lawxIsoCum2(q_perp) = +1/2 > 0`! -/
theorem lawx_orthogonal_phantom_boost_universal (D : Nat) (hD : 0 < D) (u q_perp : Nat → RatQ)
    (hu : normSqQ u D ≈ ofNat D) (hq : normSqQ q_perp D ≈ ofNat D)
    (horth : sumQ (fun j => q_perp j *q u j) D ≈ zero) :
    exactCum2 D hD u q_perp ≈ zero ∧
    lawxIsoCum2 D hD u q_perp ≈ mkQ 1 2 (by omega) ∧
    zero <q lawxIsoCum2 D hD u q_perp := by
  have hinvD : mkQ 1 D hD *q ofNat D ≈ one := by
    unfold eqv mul mkQ ofNat one ofInt denInt; simp only [Int.natCast_mul]; omega
  have hex : exactCum2 D hD u q_perp ≈ zero := by
    unfold exactCum2
    have hsq : (sumQ (fun j => q_perp j *q u j) D).sq ≈ zero :=
      eqv_trans (mul_congr horth horth) (mul_zero_eqv zero)
    exact eqv_trans (mul_congr (eqv_refl _) (eqv_trans (mul_congr (eqv_refl _) hsq) (mul_zero_eqv _)))
      (mul_zero_eqv _)
  have hiso : lawxIsoCum2 D hD u q_perp ≈ mkQ 1 2 (by omega) := by
    unfold lawxIsoCum2
    have htr : mkQ 1 D hD *q normSqQ u D ≈ one :=
      eqv_trans (mul_congr (eqv_refl _) hu) hinvD
    have hmid : mkQ 1 D hD *q (normSqQ q_perp D *q (mkQ 1 D hD *q normSqQ u D)) ≈ one :=
      eqv_trans (mul_congr (eqv_refl _) (eqv_trans (mul_congr hq htr) (mul_one_eqv _))) hinvD
    exact eqv_trans (mul_congr (eqv_refl _) hmid) (mul_one_eqv _)
  have hpos : zero <q lawxIsoCum2 D hD u q_perp :=
    lt_of_lt_of_le (pos_of_num_pos (show (0 : Int) < 1 by omega)) (le_of_eqv (eqv_symm hiso))
  exact ⟨hex, hiso, hpos⟩

/-- Theorem 2.11: First-order antipodal key-value covariance term `(1/D) * Cov_B(v, k) * u = w`
    is nonzero whenever `w != 0`, whereas Law X returns `v_bar = 0`. -/
theorem lawx_first_order_cov_nonzero (D : Nat) (hD : 0 < D) (u w : Nat → RatQ)
    (hu : normSqQ u D ≈ ofNat D) (r : Nat) :
    mkQ 1 D hD *q (w r *q normSqQ u D) ≈ w r := by
  have hinvD : mkQ 1 D hD *q ofNat D ≈ one := by
    unfold eqv mul mkQ ofNat one ofInt denInt; simp only [Int.natCast_mul]; omega
  have h1 : mkQ 1 D hD *q (w r *q normSqQ u D) ≈ (mkQ 1 D hD *q ofNat D) *q w r :=
    eqv_trans (mul_congr (eqv_refl _) (eqv_trans (mul_congr (eqv_refl _) hu) (mul_comm_eqv _ _)))
      (eqv_symm (mul_assoc_eqv _ _ _))
  exact eqv_trans h1 (eqv_trans (mul_congr hinvD (eqv_refl _)) (one_mul_eqv _))

-- -----------------------------------------------------------------------------
-- PILLAR 2C: IEEE-754 BINARY32 ROPE PHASE RANGE-REDUCTION BIT LOSS
-- -----------------------------------------------------------------------------

/-- Exact IEEE-754 binary32 ULP at unbiased exponent `e < 23` (`p = 24` significand bits). -/
def fp32Ulp (e : Nat) : RatQ :=
  mkQ 1 (2 ^ (23 - e)) (Nat.pow_pos (by omega))

/-- Theorem 2.12: Exact binary32 RoPE phase quantization at `tok = 1,000,000`:
    `2^19 <= 1,000,000 < 2^20` consumes 20 of 24 significand bits, leaving 4 fractional bits
    and exact angle ULP `1/16 rad` (`0.0625 rad`) on high-frequency channel `inv_freq = 1`. -/
theorem fp32_rope_1m_bit_loss_exact :
    (2 ^ 19 ≤ 1000000 ∧ 1000000 < 2 ^ 20) ∧
    (24 - 20 = 4) ∧
    (fp32Ulp 19 ≈ mkQ 1 16 (by omega)) := by
  refine ⟨⟨by omega, by omega⟩, rfl, ?_⟩
  unfold fp32Ulp eqv mkQ denInt; simp

/-- Theorem 2.13: Monotonicity of binary32 RoPE phase ULP: doubling context length (`e -> e + 1`)
    doubles the exact angle ULP `fp32Ulp (e + 1) = 2 * fp32Ulp e` for all `e < 23`. -/
theorem fp32_ulp_doubles_per_octave (e : Nat) (he : e < 23) :
    fp32Ulp (e + 1) ≈ ofNat 2 *q fp32Ulp e := by
  simp only [fp32Ulp, eqv, mul, mkQ, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul]
  have hexp : 23 - e = (23 - (e + 1)) + 1 := by omega
  rw [hexp, Nat.pow_succ, Int.natCast_mul]
  omega

-- =============================================================================
-- PILLAR 3: CLEAN-ROOM BARE-MATH METRIC, CALIBRATION & SPHERICAL RESULTANT
--           OBSTRUCTIONS (ZERO EXTERNAL CODE, TERMS, OR LICENSE TAINT)
-- =============================================================================

/-- Clipped preservation score `max(0, 1 - d)` expressed via exact rational threshold. -/
def IsZeroClippedPreservation (distortion : RatQ) : Prop := one ≤q distortion

/-- Theorem 3.1 (Universal Zero-Distance Relative-Error Sensitivity Cliff):
    For ANY sample size `n >= 1`, ANY positive denominator floor `eps > 0`, and ANY single
    zero-distance pair (`d_0 = 0`) perturbed by `delta >= n * eps` (even with all remaining
    `n - 1` pairs having exact zero error!):
      mean relative distortion `RD_eps >= 1`, collapsing clipped preservation to `0`
      and any multiplicative stability product `F * C * min_m P^(m) * T` to `0`. -/
theorem zero_distance_cliff_universal (n : Nat) (hn : 0 < n) (eps delta : RatQ)
    (heps : zero <q eps) (hdelta : ofNat n *q eps ≤q delta) :
    IsZeroClippedPreservation (mkQ 1 n hn *q (delta *q invPos eps (num_pos_of_pos heps))) := by
  unfold IsZeroClippedPreservation
  have hinv_pos := invPos_pos eps (num_pos_of_pos heps)
  have hn_pos : zero <q mkQ 1 n hn := pos_of_num_pos (show (0 : Int) < 1 by omega)
  have hstep1 := mul_le_mul_of_nonneg_right hdelta (le_of_lt hinv_pos)
  have hL1 : (ofNat n *q eps) *q invPos eps (num_pos_of_pos heps) ≈ ofNat n :=
    eqv_trans (mul_assoc_eqv _ _ _)
      (eqv_trans (mul_congr (eqv_refl _) (mul_invPos_eq_one eps _)) (mul_one_eqv _))
  have hn_le : ofNat n ≤q delta *q invPos eps (num_pos_of_pos heps) :=
    le_trans (le_of_eqv (eqv_symm hL1)) hstep1
  have hstep2 := mul_le_mul_of_nonneg_left hn_le (le_of_lt hn_pos)
  have hL2 : mkQ 1 n hn *q ofNat n ≈ one := by
    unfold eqv mul mkQ ofNat one ofInt denInt; simp only [Int.natCast_mul]; omega
  exact le_trans (le_of_eqv (eqv_symm hL2)) hstep2

/-- Theorem 3.2 (Exact `10^{12} x` Split-Class Cliff Witness):
    With `n = 1000`, `eps = 10^{-12}`, and a single `10^{-9}` perturbation on one zero-distance
    pair (999/1000 pairs exact!), mean relative distortion equals exact `1`, collapsing
    clipped preservation to `0` and multiplicative stability product to `0`. -/
theorem zero_distance_cliff_1000_exact :
    let eps := mkQ 1 (10 ^ 12) (by omega)
    let delta := mkQ 1 (10 ^ 9) (by omega)
    (mkQ 1 1000 (by omega) *q (delta *q invPos eps (by simp only [eps, mkQ]; omega)) ≈ one) ∧
    IsZeroClippedPreservation (mkQ 1 1000 (by omega) *q (delta *q invPos eps (by simp only [eps, mkQ]; omega))) := by
  intro eps delta
  have heq : mkQ 1 1000 (by omega) *q (delta *q invPos eps (by simp only [eps, mkQ]; omega)) ≈ one := by
    simp only [eps, delta, eqv, mul, invPos, mkQ, one, ofInt, denInt]; decide
  exact ⟨heq, le_of_eqv (eqv_symm heq)⟩

/-- Theorem 3.3 (Exact `L2`-Calibration vs `L1`-Relative Error Witness):
    On calibration pairs `[(100, 100), 4*(1, 10)]` evaluated on `[(100, 100), 9*(1, 10)]`:
      - Unweighted `L2` least squares gives `alpha_L2 = 251 / 260`,
      - Mean relative error under `alpha_L2` is `20259 / 2600 > 7` (clipped preservation = `0`!),
      - Scale-matched `alpha_rel = 1 / 10` gives mean relative error `9 / 100` (preservation = `91 / 100`)! -/
theorem l2_vs_l1_calibration_witness_exact :
    let alphaL2 := mkQ (100 * 100 + 4 * (1 * 10)) (100 * 100 + 4 * (10 * 10)) (by omega)
    let alphaRel := mkQ 1 10 (by omega)
    let errL2 := mkQ 1 10 (by omega) *q
      ((mkQ 1 100 (by omega) *q (ofNat 100 -q alphaL2 *q ofNat 100)) +q
       (ofNat 9 *q (alphaL2 *q ofNat 10 -q one)))
    let errRel := mkQ 1 10 (by omega) *q
      (mkQ 1 100 (by omega) *q (ofNat 100 -q alphaRel *q ofNat 100))
    (alphaL2 ≈ mkQ 251 260 (by omega)) ∧
    (errL2 ≈ mkQ 20259 2600 (by omega)) ∧
    (ofNat 7 <q errL2) ∧
    (IsZeroClippedPreservation errL2) ∧
    (errRel ≈ mkQ 9 100 (by omega)) ∧
    (one -q errRel ≈ mkQ 91 100 (by omega)) := by
  intro alphaL2 alphaRel errL2 errRel
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp only [alphaL2, eqv, mkQ, denInt]; decide
  · simp only [errL2, alphaL2, eqv, add, sub, neg, mul, mkQ, ofNat, one, ofInt, denInt]; decide
  · simp only [errL2, alphaL2, lt, add, sub, neg, mul, mkQ, ofNat, one, ofInt, denInt]; decide
  · simp only [IsZeroClippedPreservation, errL2, alphaL2, le, add, sub, neg, mul, mkQ, ofNat, one, ofInt, denInt]; decide
  · simp only [errRel, alphaRel, eqv, add, sub, neg, mul, mkQ, ofNat, denInt]; decide
  · simp only [errRel, alphaRel, eqv, add, sub, neg, mul, mkQ, ofNat, one, ofInt, denInt]; decide

/-- Theorem 3.4 (Universal Unbounded `L2`-vs-`L1` Calibration Separation for ALL `M >= 5`):
    On calibration pairs `[(M^2, M^2), 4*(1, M)]` evaluated on `[(M^2, M^2), 9*(1, M)]`:
      - Unweighted `L2` least squares yields `alpha_L2(M) = (M^3 + 4) / (M^3 + 4*M)`,
      - Scale-matched `alpha_rel(M) = 1 / M` achieves `RD_0(1/M) = (M - 1) / (10 * M) < 1 / 10`
        (preservation `> 9 / 10` for EVERY `M >= 2`!),
      - Meanwhile `alpha_L2(M) >= 1/2` for ALL `M >= 5`, forcing `RD_0(alpha_L2) >= (9 * (M - 2)) / 20`,
        which exceeds `1` for ALL `M >= 5` and grows linearly without bound as `M -> infinity`! -/
theorem l2_vs_l1_unbounded_separation_universal (M : Nat) (hM : 5 ≤ M) :
    let alphaL2 := mkQ ((M * M * M + 4 : Nat) : Int) (M * M * M + 4 * M) (by
      have : 0 < M * M * M := Nat.mul_pos (Nat.mul_pos (by omega) (by omega)) (by omega); omega)
    let errRel := mkQ ((M - 1 : Nat) : Int) (10 * M) (by omega)
    (errRel <q mkQ 1 10 (by omega)) ∧
    (mkQ 1 2 (by omega) ≤q alphaL2) ∧
    (mkQ ((9 * (M - 2) : Nat) : Int) 20 (by omega) ≤q
      mkQ 1 10 (by omega) *q (ofNat 9 *q (alphaL2 *q ofNat M -q one))) ∧
    (one <q mkQ 1 10 (by omega) *q (ofNat 9 *q (alphaL2 *q ofNat M -q one))) := by
  intro alphaL2 errRel
  have hhalf : mkQ 1 2 (by omega) ≤q alphaL2 := by
    simp only [alphaL2, le, mkQ, denInt, Int.one_mul]
    have hMM : 25 ≤ M * M := Nat.mul_le_mul hM hM
    have hM3 : 4 * M ≤ M * M * M := by
      calc 4 * M ≤ 25 * M := Nat.mul_le_mul_right M (by omega)
        _ ≤ (M * M) * M := Nat.mul_le_mul_right M hMM
    have hcast : ((4 * M : Nat) : Int) ≤ ((M * M * M : Nat) : Int) := Int.ofNat_le.mpr hM3
    omega
  have h1 : mkQ 1 2 (by omega) *q ofNat M ≤q alphaL2 *q ofNat M :=
    mul_le_mul_of_nonneg_right hhalf
      (nonneg_of_num_nonneg (a := ofNat M) (by simp only [ofNat]; omega))
  have hlin_sub : mkQ ((M - 2 : Nat) : Int) 2 (by omega) ≤q alphaL2 *q ofNat M -q one := by
    have h2 : mkQ ((M - 2 : Nat) : Int) 2 (by omega) ≈ mkQ 1 2 (by omega) *q ofNat M -q one := by
      simp only [eqv, sub, add, neg, mul, mkQ, ofNat, one, ofInt, denInt,
                 Int.natCast_mul, Int.natCast_one, Int.one_mul, Int.mul_one]
      have hsub : ((M - 2 : Nat) : Int) = (M : Int) - 2 := by omega
      rw [hsub]; omega
    exact le_trans (le_of_eqv h2) (add_le_add h1 (le_refl (neg one)))
  have hlin_full : mkQ ((9 * (M - 2) : Nat) : Int) 20 (by omega) ≤q
      mkQ 1 10 (by omega) *q (ofNat 9 *q (alphaL2 *q ofNat M -q one)) := by
    have h5 := mul_le_mul_of_nonneg_left hlin_sub
      (nonneg_of_num_nonneg (a := ofNat 9) (by simp only [ofNat]; omega))
    have h6 := mul_le_mul_of_nonneg_left h5
      (nonneg_of_num_nonneg (a := mkQ 1 10 (by omega)) (by simp only [mkQ]; omega))
    have heq : mkQ ((9 * (M - 2) : Nat) : Int) 20 (by omega) ≈
        mkQ 1 10 (by omega) *q (ofNat 9 *q mkQ ((M - 2 : Nat) : Int) 2 (by omega)) := by
      simp only [eqv, mul, mkQ, ofNat, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul]
      omega
    exact le_trans (le_of_eqv heq) h6
  have hgt1 : one <q mkQ ((9 * (M - 2) : Nat) : Int) 20 (by omega) := by
    simp only [lt, mkQ, one, ofInt, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul, Int.mul_one]
    omega
  refine ⟨?_, hhalf, hlin_full, lt_of_lt_of_le hgt1 hlin_full⟩
  simp only [errRel, lt, mkQ, denInt, Int.natCast_mul, Int.one_mul]
  have hsub : ((M - 1 : Nat) : Int) = (M : Int) - 1 := by omega
  rw [hsub]; omega

/-- Spherical resultant dispersion `Delta(u) = 1 - || (1/K) * sum_{k < K} u_k ||_2^2`. -/
def sphericalDispersion (K d : Nat) (hK : 0 < K) (u : Nat → Nat → RatQ) : RatQ :=
  one -q sumQ (fun c => (mkQ 1 K hK *q sumQ (fun k => u k c) K).sq) d

/-- Standard orthonormal basis `e_k(c) = delta_{k, c}` in `R^K`. -/
def stdBasisVec (k c : Nat) : RatQ := deltaQ k c

/-- Theorem 3.5 (Universal `K`-Orthogonal Floor `Delta(e_0, ..., e_{K-1}) = (K - 1) / K`):
    For EVERY `K >= 1`, `K` mutually orthogonal unit vectors yield exact dispersion `(K - 1) / K`,
    which strictly increases with `K` (`1/2 < 2/3 < 3/4 < 7/8`) and is incomparable across `K`. -/
theorem spherical_dispersion_k_orthogonal_floor (K : Nat) (hK : 0 < K) :
    sphericalDispersion K K hK stdBasisVec ≈ mkQ ((K - 1 : Nat) : Int) K hK := by
  unfold sphericalDispersion
  have hcol : ∀ c, c < K → sumQ (fun k => stdBasisVec k c) K ≈ one := by
    intro c hc
    have hs := sumQ_single (fun k => stdBasisVec k c) K c hc (fun k _ hne => by
      unfold stdBasisVec deltaQ; simp only [hne, ↓reduceIte]; exact eqv_refl zero)
    apply eqv_trans hs
    unfold stdBasisVec deltaQ; simp only [↓reduceIte]; exact eqv_refl one
  have hterm : ∀ c, c < K → (mkQ 1 K hK *q sumQ (fun k => stdBasisVec k c) K).sq ≈
      (mkQ 1 K hK).sq := by
    intro c hc
    have h1 : mkQ 1 K hK *q sumQ (fun k => stdBasisVec k c) K ≈ mkQ 1 K hK :=
      eqv_trans (mul_congr (eqv_refl (mkQ 1 K hK)) (hcol c hc)) (mul_one_eqv (mkQ 1 K hK))
    exact mul_congr h1 h1
  have hsum : sumQ (fun c => (mkQ 1 K hK *q sumQ (fun k => stdBasisVec k c) K).sq) K ≈
      mkQ 1 K hK := by
    have h1 := eqv_trans (sumQ_congr K hterm) (sumQ_const (mkQ 1 K hK).sq K)
    have h2 : ofNat K *q (mkQ 1 K hK).sq ≈ mkQ 1 K hK := by
      simp only [eqv, mul, sq, ofNat, mkQ, denInt, Int.natCast_mul, Int.natCast_one, Int.one_mul, Int.mul_one]
    exact eqv_trans h1 h2
  have hsub : one -q mkQ 1 K hK ≈ mkQ ((K - 1 : Nat) : Int) K hK := by
    simp only [eqv, sub, add, neg, one, ofInt, mkQ, denInt, Int.natCast_mul, Int.natCast_one,
               Int.one_mul, Int.mul_one]
    have hK1 : ((K - 1 : Nat) : Int) = (K : Int) + -1 := by omega
    rw [hK1]
  exact eqv_trans (sub_congr (eqv_refl one) hsum) hsub

/-- Theorem 3.6: Concrete orthogonal floor hierarchy `1/2 < 2/3 < 3/4 < 7/8`. -/
theorem spherical_dispersion_orthogonal_hierarchy :
    mkQ 1 2 (by omega) <q mkQ 2 3 (by omega) ∧
    mkQ 2 3 (by omega) <q mkQ 3 4 (by omega) ∧
    mkQ 3 4 (by omega) <q mkQ 7 8 (by omega) := by
  refine ⟨?_, ?_, ?_⟩ <;> (unfold lt mkQ denInt; simp)

/-- Theorem 3.7 (Universal Zero-Mean Saturation):
    EVERY collection of `K >= 1` unit vectors in `R^d` whose centroid vanishes (`sum_k u_k = 0`)
    saturates identically at `sphericalDispersion = 1`. -/
theorem spherical_dispersion_zero_mean_saturates (K d : Nat) (hK : 0 < K) (u : Nat → Nat → RatQ)
    (hzero : ∀ c, c < d → sumQ (fun k => u k c) K ≈ zero) :
    sphericalDispersion K d hK u ≈ one := by
  unfold sphericalDispersion
  have hsum0 : sumQ (fun c => (mkQ 1 K hK *q sumQ (fun k => u k c) K).sq) d ≈ zero := by
    exact sumQ_zero _ d (fun c hc => by
      have hm : mkQ 1 K hK *q sumQ (fun k => u k c) K ≈ zero :=
        eqv_trans (mul_congr (eqv_refl _) (hzero c hc)) (mul_zero_eqv _)
      exact eqv_trans (mul_congr hm hm) (mul_zero_eqv zero))
  have hsub0 : one -q zero ≈ one := by
    unfold eqv sub add neg one zero ofInt denInt; simp
  exact eqv_trans (sub_congr (eqv_refl one) hsum0) hsub0

/-- 1D antipodal pair in `R^3`: `{(1, 0, 0), (-1, 0, 0)}`. -/
def antipodalPair (k c : Nat) : RatQ :=
  if c = 0 then (if k = 0 then one else neg one) else zero

/-- Unnormalized regular tetrahedron vertices in `R^3` (shared squared norm `3`, pairwise dot `-1`,
    so unit-normalized pairwise cosine is exact `-1/3`):
    `(1,1,1), (1,-1,-1), (-1,1,-1), (-1,-1,1)`. -/
def tetVert (k c : Nat) : RatQ :=
  match k, c with
  | 0, 0 => one     | 0, 1 => one     | 0, 2 => one
  | 1, 0 => one     | 1, 1 => neg one | 1, 2 => neg one
  | 2, 0 => neg one | 2, 1 => one     | 2, 2 => neg one
  | 3, 0 => neg one | 3, 1 => neg one | 3, 2 => one
  | _, _ => zero

/-- Theorem 3.8 (Antipodal `cos = -1` vs Regular Tetrahedron `cos = -1/3` Indistinguishability):
    Both the 1D antipodal pair (pairwise cosine `-1`) and the 3D regular tetrahedron
    (all `||v_k||^2 = 3`, all distinct pairwise dots `-1` -> exact cosine `-1/3`)
    have exact zero centroids and saturate identically at `sphericalDispersion = 1`! -/
theorem antipodal_vs_tetrahedron_saturation :
    -- 1. Antipodal pair: unit norms, dot = -1 (cos = -1), dispersion = 1
    (normSqQ (antipodalPair 0) 3 ≈ one) ∧
    (normSqQ (antipodalPair 1) 3 ≈ one) ∧
    (sumQ (fun c => antipodalPair 0 c *q antipodalPair 1 c) 3 ≈ neg one) ∧
    (sphericalDispersion 2 3 (by omega) antipodalPair ≈ one) ∧
    -- 2. Regular tetrahedron: all ||v_k||^2 = 3, all 6 distinct pairwise dots = -1 (cos = -1/3),
    --    zero centroid (scaled or unscaled), dispersion = 1!
    (∀ k : Fin 4, normSqQ (tetVert k.val) 3 ≈ ofNat 3) ∧
    (∀ i j : Fin 4, i ≠ j → sumQ (fun c => tetVert i.val c *q tetVert j.val c) 3 ≈ neg one) ∧
    (sphericalDispersion 4 3 (by omega) tetVert ≈ one) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp only [normSqQ, sumQ, antipodalPair, sq, mul, add, one, zero, ofInt, eqv, denInt]; decide
  · simp only [normSqQ, sumQ, antipodalPair, sq, mul, add, neg, one, zero, ofInt, eqv, denInt]; decide
  · simp only [sumQ, antipodalPair, mul, add, neg, one, zero, ofInt, eqv, denInt]; decide
  · apply spherical_dispersion_zero_mean_saturates 2 3 (by omega) antipodalPair
    intro c hc
    match c with
    | 0 => simp only [sumQ, antipodalPair, add, neg, one, zero, ofInt, eqv, denInt]; decide
    | 1 => simp only [sumQ, antipodalPair, add, zero, ofInt, eqv, denInt]; decide
    | 2 => simp only [sumQ, antipodalPair, add, zero, ofInt, eqv, denInt]; decide
    | _ + 3 => omega
  · rintro ⟨k, hk⟩
    match k with
    | 0 => simp only [normSqQ, sumQ, tetVert, sq, mul, add, one, zero, ofNat, ofInt, eqv, denInt]; decide
    | 1 => simp only [normSqQ, sumQ, tetVert, sq, mul, add, neg, one, zero, ofNat, ofInt, eqv, denInt]; decide
    | 2 => simp only [normSqQ, sumQ, tetVert, sq, mul, add, neg, one, zero, ofNat, ofInt, eqv, denInt]; decide
    | 3 => simp only [normSqQ, sumQ, tetVert, sq, mul, add, neg, one, zero, ofNat, ofInt, eqv, denInt]; decide
    | _ + 4 => omega
  · rintro ⟨i, hi⟩ ⟨j, hj⟩ hne
    have hneVal : i ≠ j := fun h => hne (Fin.ext h)
    match i, j with
    | 0, 0 | 1, 1 | 2, 2 | 3, 3 => exact absurd rfl hneVal
    | 0, 1 | 0, 2 | 0, 3 | 1, 0 | 1, 2 | 1, 3 | 2, 0 | 2, 1 | 2, 3 | 3, 0 | 3, 1 | 3, 2 =>
      simp only [sumQ, tetVert, mul, add, neg, one, zero, ofInt, eqv, denInt]; decide
    | _ + 4, _ | _, _ + 4 => omega
  · apply spherical_dispersion_zero_mean_saturates 4 3 (by omega) tetVert
    intro c hc
    match c with
    | 0 => simp only [sumQ, tetVert, add, neg, one, zero, ofInt, eqv, denInt]; decide
    | 1 => simp only [sumQ, tetVert, add, neg, one, zero, ofInt, eqv, denInt]; decide
    | 2 => simp only [sumQ, tetVert, add, neg, one, zero, ofInt, eqv, denInt]; decide
    | _ + 3 => omega

end PcCesaroAttnResPhase

