import Lean
import ZonotopeRankCliff
/-
Independent restatement of the headline theorems and definitions, compared with the library as
kernel expressions, plus an audit of every constant in the library.

1. `Exp_*` restates 43 definitions, `Sig_*` restates the 29 headline theorems. The comparison is
   `Lean.Expr.equal` on types and values (binder names, binder infos and structure) together with
   equality of universe parameters. Hygienic binder names are reduced to their base name first.
2. The `Lock_*` theorems pin recursive functions, the arithmetic of `Q` and every data field of its
   instances by `rfl`. This includes the values the field laws leave open, such as the inverse of 0.
3. `Lean.collectAxioms` runs on every library constant and on every `Exp_*`, `Sig_*` and `Lock_*`.
   Only `propext` and `Quot.sound` may appear.
4. The 639 public theorems and definitions, and the public theorems that need no axioms at all, are
   pinned by name in both directions. The commands of `VerifyAxioms.lean` are read from disk and must
   name the same 639 declarations in the same order, with no other command in that file.
5. `Exp_Q`, `Exp_CSemi`, `Exp_CRing`, `Exp_OField` and `Exp_RowBasis` restate the five structures.
   Constructor name, constructor type (so every field name and field type), structure type and
   universe parameters must agree.
6. `libraryFingerprint` pins the type of every library constant and the value of every one that is
   not a theorem. It is a 64-bit hash made for detecting edits. It is not cryptographic.
-/
universe u
namespace ZRC.Audit
section
variable {K : Type u} [OField K]

def Exp_ab (x : K) : K := if 0 ≤ x then x else -x

def Exp_dot (d : Nat) (u : Nat → K) (M : Nat → Nat → K) (c : Nat) : K := S d (fun i => u i * M i c)

def Exp_sup (d m : Nat) (M : Nat → Nat → K) (u : Nat → K) : K := S m (fun c => ab (dot d u M c))

def Exp_box (d : Nat) (ρ u : Nat → K) : K := S d (fun i => ρ i * ab (u i))

def Exp_code (d r : Nat) (H : Nat → Nat → K) (ρ u : Nat → K) : K := sup d r H u + box d ρ u

def Exp_nnz (n : Nat) (u : Nat → K) : Nat := cnt n (fun i => decide (u i ≠ 0))

def Exp_Sparse (d k : Nat) (u : Nat → K) : Prop := nnz d u ≤ k

def Exp_Encloses (d m r : Nat) (G H : Nat → Nat → K) (ρ : Nat → K) : Prop :=
  (∀ i, i < d → 0 ≤ ρ i) ∧ ∀ u, sup d m G u ≤ code d r H ρ u

def Exp_DistortionLe (d m k r : Nat) (G H : Nat → Nat → K) (ρ : Nat → K) (κ : K) : Prop :=
  ∀ u, Sparse d k u → code d r H ρ u ≤ κ * sup d m G u

def Exp_HasFiniteDistortion (d m k r : Nat) (G H : Nat → Nat → K) (ρ : Nat → K) : Prop :=
  ∃ κ : K, 1 ≤ κ ∧ DistortionLe d m k r G H ρ κ

def Exp_CReenc (d m k r : Nat) (G : Nat → Nat → K) : Prop :=
  ∃ H ρ, Encloses d m r G H ρ ∧ HasFiniteDistortion d m k r G H ρ

def Exp_keep (s : Nat → Nat → Bool) (G : Nat → Nat → K) (i c : Nat) : K :=
  if s i c = true then G i c else 0

def Exp_dropped (m : Nat) (s : Nat → Nat → Bool) (G : Nat → Nat → K) (i : Nat) : K :=
  S m (fun c => if s i c = true then 0 else ab (G i c))

def Exp_CCoord (d m k r : Nat) (G : Nat → Nat → K) : Prop :=
  ∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt m (s i) ≤ r) ∧
    HasFiniteDistortion d m k m G (keep s G) (dropped m s G)

def Exp_CSub (d m k r : Nat) (G : Nat → Nat → K) : Prop :=
  ∃ s : Nat → Bool, cnt m s ≤ r ∧
    HasFiniteDistortion d m k m G (keep (fun _ => s) G) (dropped m (fun _ => s) G)

def Exp_KernelSupport (d m k : Nat) (G : Nat → Nat → K) (i : Nat) : Prop :=
  ∃ u : Nat → K, Sparse d k u ∧ (∀ c, c < m → dot d u G c = 0) ∧ u i ≠ 0

def Exp_RankLe (d m r : Nat) (I : Nat → Prop) (G : Nat → Nat → K) : Prop :=
  ∃ A B : Nat → Nat → K, ∀ i, i < d → I i → ∀ c, c < m → G i c = S r (fun j => A i j * B j c)

def Exp_RowsDependent (d m r : Nat) (I : Nat → Prop) (G : Nat → Nat → K) : Prop :=
  ∀ p : Nat → Nat, (∀ s, s ≤ r → p s < d ∧ I (p s)) →
    ∃ y : Nat → K, (∃ s, s ≤ r ∧ y s ≠ 0) ∧
      ∀ c, c < m → S (r + 1) (fun s => y s * G (p s) c) = 0

def Exp_NonzeroColsLe (d m r : Nat) (I : Nat → Prop) (G : Nat → Nat → K) : Prop :=
  ∃ t : Nat → Bool, cnt m t ≤ r ∧ ∀ i, i < d → I i → ∀ c, c < m → G i c ≠ 0 → t c = true

def Exp_HellyCondition (d m : Nat) (G : Nat → Nat → K) (h ρ : Nat → K) : Prop :=
  (∀ i, i < d → S m (fun c => ab (G i c)) ≤ ab (h i) + ρ i) ∧
  ∀ i j, i < d → j < d → h i ≠ 0 → h j ≠ 0 →
    S m (fun c => ab (h j * G i c - h i * G j c)) ≤ ab (h j) * ρ i + ab (h i) * ρ j

def Exp_JdMinusId (i c : Nat) : K := if i = c then 0 else 1

def Exp_col (h : Nat → K) (i _c : Nat) : K := h i

def Exp_unit (p i : Nat) : K := if i = p then 1 else 0

def Exp_nceil (d k : Nat) : Nat := (d + k - 1) / k

def Exp_cliffMatrix (r k i c : Nat) : K :=
  if i < r + 1 then (if i = c then 1 else 0)
  else if c < r + 1 ∧ c / (k - 1) = i - (r + 1) then 1 else 0

def Exp_onesMatrix (i _c : Nat) : K := if i < 2 then 1 else 0

def Exp_diffQuery (i j l : Nat) : K := unit i l - unit j l

def Exp_cliffRank (d k : Nat) : Nat := d - nceil d k

def Exp_kappa (d k : Nat) : Nat :=
  cliffRank d k + (cliffRank d k + 1) * (2 ^ nceil d k - 2 ^ (nceil d k - k))

def Exp_diamond (i c : Nat) : K :=
  if c = 0 then 1 else if c = 1 then (if i = 0 then 1 else -1) else 0

def Exp_vec2 (a b : K) (i : Nat) : K := if i = 0 then a else b

def Exp_width0 (m : Nat) (G : Nat → Nat → K) : K := sup 2 m G (vec2 1 0)

def Exp_phi (m : Nat) (G : Nat → Nat → K) (t : K) : K := sup 2 m G (vec2 t 1)

def Exp_UpRay (m : Nat) (G : Nat → Nat → K) (b : K) : Prop :=
  ∀ t, b ≤ t → width0 m G * (t - b) + phi m G b ≤ 2 * phi m G t

def Exp_DownRay (m : Nat) (G : Nat → Nat → K) (b : K) : Prop :=
  ∀ t, t ≤ b → width0 m G * (b - t) + phi m G b ≤ 2 * phi m G t

def Exp_addQuery (i j l : Nat) : K := unit i l + unit j l

def Exp_Octagonal (d : Nat) (u : Nat → K) : Prop :=
  ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ (u = unit i ∨ u = addQuery i j ∨ u = diffQuery i j)

def Exp_jdGen (d _i : Nat) : K := CSemi.nat (d - 2)

def Exp_ip (m : Nat) (x y : Nat → K) : K := S m (fun c => x c * y c)

/-! Recursion equations determine `S`, `cnt` and `npow`. -/
theorem Lock_S_zero (f : Nat → K) : S 0 f = 0 := rfl
theorem Lock_S_succ (n : Nat) (f : Nat → K) : S (n + 1) f = S n f + f n := rfl
theorem Lock_cnt_zero (s : Nat → Bool) : cnt 0 s = 0 := rfl
theorem Lock_cnt_succ (n : Nat) (s : Nat → Bool) :
    cnt (n + 1) s = cnt n s + (if s n = true then 1 else 0) := rfl
theorem Lock_npow_zero (a : K) : a ^ 0 = 1 := rfl
theorem Lock_npow_succ (a : K) (n : Nat) : a ^ (n + 1) = a ^ n * a := rfl
theorem Lock_lt (a b : K) : (a < b) = ¬ b ≤ a := rfl
theorem Lock_ofNat (n : Nat) : (OfNat.ofNat n : K) = CSemi.nat n := rfl
theorem Lock_ip (m : Nat) (x y : Nat → K) : ip m x y = S m (fun c => x c * y c) := rfl
end

/-! Four functions of `Q` that carry no proof term, restated. -/
def Exp_Q_invAux (d : Nat) (z : Int) : Q :=
  if h : 0 < z.natAbs then Q.mk' (z.sign * (d : Int)) z.natAbs h else Q.ofNat 0

def Exp_Q_inv (a : Q) : Q := Q.invAux a.den a.num

def Exp_Q_le (a b : Q) : Prop := a.num * (b.den : Int) ≤ b.num * (a.den : Int)

def Exp_Q_Rep (a : Q) (n : Int) (d : Nat) : Prop := a.num * (d : Int) = n * (a.den : Int) ∧ 0 < d

/-! Normal forms of `Q.mk'`, `Q.add`, `Q.mul`, `Q.neg`, `Q.ofNat` and `Q.frac`. -/
theorem Lock_mk' (n : Int) (d : Nat) (h : 0 < d) :
    (Q.mk' n d h).num = n / (Nat.gcd n.natAbs d : Int) ∧ (Q.mk' n d h).den = d / Nat.gcd n.natAbs d :=
  ⟨rfl, rfl⟩
theorem Lock_Q_add (a b : Q) : Q.add a b = Q.mk' (a.num * (b.den : Int) + b.num * (a.den : Int))
    (a.den * b.den) (Nat.mul_pos a.den_pos b.den_pos) := rfl
theorem Lock_Q_mul (a b : Q) :
    Q.mul a b = Q.mk' (a.num * b.num) (a.den * b.den) (Nat.mul_pos a.den_pos b.den_pos) := rfl
theorem Lock_neg (a : Q) : (Q.neg a).num = -a.num ∧ (Q.neg a).den = a.den := ⟨rfl, rfl⟩
theorem Lock_natQ (n : Nat) : (Q.ofNat n).num = n ∧ (Q.ofNat n).den = 1 := ⟨rfl, rfl⟩
theorem Lock_frac (n : Int) (d : Nat) (hd : 0 < d) : Q.frac n d hd = Q.mk' n d hd := rfl
theorem Lock_frac_one : Q.frac 1 1 = 1 ∧ Q.frac (-3) 1 = -3 ∧ Q.frac 0 1 = 0 ∧ Q.frac 6 (4) = Q.frac 3 2 := by
  decide +kernel

/-! Every data field of the instances of `Q`, reached through `instOField` and through the
standalone instances. The remaining fields are proofs. -/
theorem Lock_inst_add : (Q.instOField.toCRing.toCSemi.toAdd).add = Q.add := rfl
theorem Lock_inst_mul : (Q.instOField.toCRing.toCSemi.toMul).mul = Q.mul := rfl
theorem Lock_inst_nat : (Q.instOField.toCRing.toCSemi).nat = Q.ofNat := rfl
theorem Lock_inst_neg : (Q.instOField.toCRing.toNeg).neg = Q.neg := rfl
theorem Lock_inst_sub (a b : Q) : (Q.instOField.toCRing.toSub).sub a b = Q.add a (Q.neg b) := rfl
theorem Lock_inst_le : (Q.instOField.toLE).le = Q.le := rfl
theorem Lock_inst_inv : Q.instOField.inv = Q.inv := rfl
theorem Lock_inst_decLe (a b : Q) :
    Q.instOField.decLe a b = Int.decLe (a.num * (b.den : Int)) (b.num * (a.den : Int)) := rfl
theorem Lock_inst_ring : Q.instOField.toCRing = Q.instCRing := rfl
theorem Lock_std_add : Q.instAdd.add = Q.add := rfl
theorem Lock_std_mul : Q.instMul.mul = Q.mul := rfl
theorem Lock_std_neg : Q.instNeg.neg = Q.neg := rfl
theorem Lock_std_sub (a b : Q) : Q.instSub.sub a b = Q.add a (Q.neg b) := rfl
theorem Lock_std_le : Q.instLE.le = Q.le := rfl
theorem Lock_std_default : Q.instInhabited.default = Q.ofNat 0 := rfl

/-! The values that the field laws do not determine. -/
theorem Lock_inv_zero : OField.inv (0 : Q) = 0 := rfl
theorem Lock_invAux_zero (d : Nat) : Q.invAux d 0 = Q.ofNat 0 := rfl

/-! The same operations through the notation used in the headline statements. -/
theorem Lock_add (a b : Q) : a + b = Q.mk' (a.num * (b.den : Int) + b.num * (a.den : Int)) (a.den * b.den)
    (Nat.mul_pos a.den_pos b.den_pos) := rfl
theorem Lock_mul (a b : Q) :
    a * b = Q.mk' (a.num * b.num) (a.den * b.den) (Nat.mul_pos a.den_pos b.den_pos) := rfl
theorem Lock_minus (a : Q) : (-a).num = -a.num ∧ (-a).den = a.den := ⟨rfl, rfl⟩
theorem Lock_sub (a b : Q) : a - b = a + -b := rfl
theorem Lock_le (a b : Q) : (a ≤ b) = (a.num * (b.den : Int) ≤ b.num * (a.den : Int)) := rfl
theorem Lock_nat (n : Nat) : (CSemi.nat n : Q) = Q.ofNat n := rfl
theorem Lock_numerals : (0 : Q) = Q.ofNat 0 ∧ (1 : Q) = Q.ofNat 1 ∧ (2 : Q) = Q.ofNat 2 := ⟨rfl, rfl, rfl⟩

theorem Sig_q_le_iff (a b : Q) : a ≤ b ↔ a.num * (b.den : Int) ≤ b.num * (a.den : Int) :=
  Z1A.q_le_iff a b

theorem Sig_q_arith (a b : Q) :
    a + b = Q.mk' (a.num * (b.den : Int) + b.num * (a.den : Int)) (a.den * b.den)
      (Nat.mul_pos a.den_pos b.den_pos) ∧
    a * b = Q.mk' (a.num * b.num) (a.den * b.den) (Nat.mul_pos a.den_pos b.den_pos) :=
  Z1A.q_arith a b

theorem Sig_nceil_spec {d k : Nat} (hk : 1 ≤ k) (l : Nat) : nceil d k ≤ l ↔ d ≤ l * k :=
  Z1A.nceil_spec hk l

theorem Sig_part1_reenc_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    CReenc d m k r G ↔ RankLe d m r (KernelSupport d m k G) G :=
  Z1A.part1_reenc_iff hk G

theorem Sig_part1_rank_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    RankLe d m r (KernelSupport d m k G) G ↔ RowsDependent d m r (KernelSupport d m k G) G :=
  Z1A.part1_rank_iff hk G

theorem Sig_part1_coord_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    CCoord d m k r G ↔ ∀ i, i < d → KernelSupport d m k G i → nnz m (G i) ≤ r :=
  Z1A.part1_coord_iff hk G

theorem Sig_part1_sub_iff {d m k r : Nat} (hk : 1 ≤ k) (G : Nat → Nat → Q) :
    CSub d m k r G ↔ NonzeroColsLe d m r (KernelSupport d m k G) G :=
  Z1A.part1_sub_iff hk G

theorem Sig_part1_subset_encloses (d m : Nat) (s : Nat → Nat → Bool) (G : Nat → Nat → Q) :
    Encloses d m m G (keep s G) (dropped m s G) :=
  Z1A.part1_subset_encloses d m s G

theorem Sig_part2_reenc_obstruction {d m k r : Nat} (hk : 2 ≤ k) (hr : r < min m (d - nceil d k))
    (H : Nat → Nat → Q) (ρ : Nat → Q) (hE : Encloses d m r (cliffMatrix r k) H ρ) :
    ∃ u : Nat → Q, Sparse d k u ∧ sup d m (cliffMatrix r k) u = 0 ∧ 0 < code d r H ρ u :=
  Z1A.part2_reenc_obstruction hk hr H ρ hE

theorem Sig_part2_coord_obstruction {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) (hm : r < m)
    (s : Nat → Nat → Bool) (hs : ∀ i, i < d → cnt m (s i) ≤ r) :
    ∃ u : Nat → Q, Sparse d k u ∧ sup d m onesMatrix u = 0 ∧
      0 < code d m (keep s onesMatrix) (dropped m s onesMatrix) u :=
  Z1A.part2_coord_obstruction hd hk hm s hs

theorem Sig_part2_sub_obstruction {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) (hm : r < m)
    (s : Nat → Bool) (hs : cnt m s ≤ r) :
    ∃ u : Nat → Q, Sparse d k u ∧ sup d m onesMatrix u = 0 ∧
      0 < code d m (keep (fun _ => s) onesMatrix) (dropped m (fun _ => s) onesMatrix) u :=
  Z1A.part2_sub_obstruction hd hk hm s hs

theorem Sig_part2_exact {d m r : Nat} (h : m ≤ r) (G : Nat → Nat → Q) :
    (∃ H ρ, Encloses d m r G H ρ ∧ ∀ u, code d r H ρ u = sup d m G u) ∧
    (∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt m (s i) ≤ r) ∧
      ∀ u, code d m (keep s G) (dropped m s G) u = sup d m G u) ∧
    (∃ s : Nat → Bool, cnt m s ≤ r ∧
      ∀ u, code d m (keep (fun _ => s) G) (dropped m (fun _ => s) G) u = sup d m G u) :=
  Z1A.part2_exact h G

theorem Sig_part2_uniform_iff {d m k r : Nat} (hd : 2 ≤ d) (hk : 2 ≤ k) :
    ((∀ G : Nat → Nat → Q, CReenc d m k r G) ↔ min m (d - nceil d k) ≤ r) ∧
    ((∀ G : Nat → Nat → Q, CCoord d m k r G) ↔ m ≤ r) ∧
    ((∀ G : Nat → Nat → Q, CSub d m k r G) ↔ m ≤ r) :=
  Z1A.part2_uniform_iff hd hk

theorem Sig_part3_uniform_bound {d m k r : Nat} (hk : 1 ≤ k) (hr : d - nceil d k ≤ r) (G : Nat → Nat → Q) :
    ∃ H ρ, Encloses d m r G H ρ ∧ DistortionLe d m k r G H ρ
      (Q.ofNat ((d - nceil d k) +
        (d - nceil d k + 1) * (2 ^ nceil d k - 2 ^ (nceil d k - k)))) :=
  Z1A.part3_uniform_bound hk hr G

theorem Sig_part3_simple_bound {d m k r : Nat} (hk : 1 ≤ k) (hr : d - nceil d k ≤ r) (G : Nat → Nat → Q) :
    ∃ H ρ, Encloses d m r G H ρ ∧ DistortionLe d m k r G H ρ
      (Q.ofNat ((d - nceil d k) + (d - nceil d k + 1) * (2 ^ nceil d k - 1))) :=
  Z1A.part3_simple_bound hk hr G

theorem Sig_part3_tau_attained (d m k : Nat) (hk : 1 ≤ k) (G : Nat → Nat → Q) {i : Nat} (hi : i < d) :
    ∃ u : Nat → Q, Sparse d k u ∧ u i = 1 ∧
      ∀ v, Sparse d k v → ab (v i) * sup d m G u ≤ sup d m G v :=
  Z1A.part3_tau_attained d m k hk G hi

theorem Sig_part3_auerbach (d m : Nat) (J : Nat → Bool) (M : Nat → Nat → Q)
    (hJ : ∀ i, i < d → J i = false → ∀ c, c < m → M i c = 0) :
    ∃ (n : Nat) (H : Nat → Nat → Q), n ≤ cnt d J ∧
      (∀ u, sup d m M u ≤ sup d n H u) ∧
      (∀ u, sup d n H u ≤ CSemi.nat n * sup d m M u) ∧
      ∀ r, RowsDependent d m r (fun i => J i = true) M → n ≤ r :=
  Z1A.part3_auerbach d m J M hJ

theorem Sig_part4_diamond_lower {m : Nat} (hm : 2 ≤ m) (h ρ : Nat → Q)
    (hE : Encloses 2 m 1 diamond (col h) ρ) :
    ∃ b : Q, (b = 1 ∨ b = -1) ∧ sup 2 m diamond (vec2 1 b) = 2 ∧
      2 * sup 2 m diamond (vec2 1 b) ≤ code 2 1 (col h) ρ (vec2 1 b) :=
  Z1A.part4_diamond_lower hm h ρ hE

theorem Sig_part4_betaU (m : Nat) (G : Nat → Nat → Q) (hN : 0 < width0 m G) :
    ∃ b, UpRay m G b ∧ (∀ b', UpRay m G b' → b ≤ b') ∧ DownRay m G b :=
  Z1A.part4_betaU m G hN

theorem Sig_part4_planar_upper (m : Nat) (G : Nat → Nat → Q) :
    ∃ h ρ, Encloses 2 m 1 G (col h) ρ ∧ ∀ u, code 2 1 (col h) ρ u ≤ 2 * sup 2 m G u :=
  Z1A.part4_planar_upper m G

theorem Sig_part4_constant_two {m : Nat} (hm : 2 ≤ m) (κ : Q) :
    (∀ G : Nat → Nat → Q, ∃ h ρ, Encloses 2 m 1 G (col h) ρ ∧
      ∀ u, code 2 1 (col h) ρ u ≤ κ * sup 2 m G u) ↔ 2 ≤ κ :=
  Z1A.part4_constant_two hm κ

theorem Sig_part5_helly_iff {d m : Nat} (G : Nat → Nat → Q) (h ρ : Nat → Q) (hρ : ∀ i, i < d → 0 ≤ ρ i) :
    (∀ u : Nat → Q, sup d m G u ≤ ab (S d (fun i => h i * u i)) + S d (fun i => ρ i * ab (u i))) ↔
      HellyCondition d m G h ρ :=
  Z1A.part5_helly_iff G h ρ hρ

theorem Sig_part5_jd_rank1 {d : Nat} (hd : 3 ≤ d) :
    Encloses d d 1 (JdMinusId (K := Q)) (col (jdGen d)) (fun _ => 1) ∧
    ∀ u : Nat → Q, Octagonal d u → code d 1 (col (jdGen d)) (fun _ => 1) u = sup d d JdMinusId u :=
  Z1A.part5_jd_rank1 hd

theorem Sig_part5_jd_coord_lower {d r : Nat} (hd : 2 ≤ d) (hr1 : 1 ≤ r) (hr : r < d) (s : Nat → Nat → Bool)
    (hs : ∀ i, i < d → cnt d (s i) ≤ r) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := Q)) (diffQuery i j) = 2 ∧
      Q.ofNat (d - r) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := Q))) (diffQuery i j) :=
  Z1A.part5_jd_coord_lower hd hr1 hr s hs

theorem Sig_part5_jd_coord_sharp {d r : Nat} (hr : r < d) :
    ∃ s : Nat → Nat → Bool, (∀ i, i < d → cnt d (s i) ≤ r) ∧ ∀ u : Nat → Q, Octagonal d u →
      code d d (keep s JdMinusId) (dropped d s JdMinusId) u ≤ Q.ofNat (d - r) * sup d d JdMinusId u :=
  Z1A.part5_jd_coord_sharp hr

theorem Sig_part5_jd_sub_lower_one {d : Nat} (hd : 2 ≤ d) (s : Nat → Bool) (hs : cnt d s ≤ 1) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := Q)) (diffQuery i j) = 2 ∧
      Q.ofNat (d - 1) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) (JdMinusId (K := Q)))
          (diffQuery i j) :=
  Z1A.part5_jd_sub_lower_one hd s hs

theorem Sig_part5_jd_sub_lower {d r : Nat} (hr2 : 2 ≤ r) (hr : r < d) (s : Nat → Bool) (hs : cnt d s ≤ r) :
    ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧ sup d d (JdMinusId (K := Q)) (diffQuery i j) = 2 ∧
      Q.ofNat (d - r + 1) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) (JdMinusId (K := Q)))
          (diffQuery i j) :=
  Z1A.part5_jd_sub_lower hr2 hr s hs

theorem Sig_part5_jd_sub_sharp {d r : Nat} (hr : r < d) :
    ∃ s : Nat → Bool, cnt d s ≤ r ∧ ∀ u : Nat → Q, Octagonal d u →
      code d d (keep (fun _ => s) JdMinusId) (dropped d (fun _ => s) JdMinusId) u ≤
        Q.ofNat (if r = 1 then d - 1 else d - r + 1) * sup d d JdMinusId u :=
  Z1A.part5_jd_sub_sharp hr

theorem Sig_part5_coord_claim_refuted {d r : Nat} (hr2 : 2 ≤ r) (hr : r < d) :
    ¬ ∀ s : Nat → Nat → Bool, (∀ i, i < d → cnt d (s i) ≤ r) → ∃ i j, i < d ∧ j < d ∧ i ≠ j ∧
      Q.ofNat (d - r + 1) * sup d d (JdMinusId (K := Q)) (diffQuery i j) ≤
        code d d (keep s JdMinusId) (dropped d s (JdMinusId (K := Q))) (diffQuery i j) :=
  Z1A.part5_coord_claim_refuted hr2 hr

/-! The five structures, restated. Each extends the library parents, which are locked themselves. -/
structure Exp_Q where
  num : Int
  den : Nat
  den_pos : 0 < den
  red : Nat.gcd num.natAbs den = 1

class Exp_CSemi (K : Type u) extends Add K, Mul K where
  nat : Nat → K
  add_assoc : ∀ a b c : K, a + b + c = a + (b + c)
  add_comm : ∀ a b : K, a + b = b + a
  mul_assoc : ∀ a b c : K, a * b * c = a * (b * c)
  mul_comm : ∀ a b : K, a * b = b * a
  mul_add : ∀ a b c : K, a * (b + c) = a * b + a * c
  zero_add : ∀ a : K, nat 0 + a = a
  zero_mul : ∀ a : K, nat 0 * a = nat 0
  one_mul : ∀ a : K, nat 1 * a = a
  nat_succ : ∀ n : Nat, nat (n + 1) = nat n + nat 1

class Exp_CRing (K : Type u) extends CSemi K, Neg K, Sub K where
  add_neg : ∀ a : K, a + -a = nat 0
  sub_eq : ∀ a b : K, a - b = a + -b

class Exp_OField (K : Type u) extends CRing K, LE K where
  inv : K → K
  mul_inv : ∀ a : K, a ≠ CSemi.nat 0 → a * inv a = CSemi.nat 1
  decLe : ∀ a b : K, Decidable (a ≤ b)
  le_refl : ∀ a : K, a ≤ a
  le_trans : ∀ a b c : K, a ≤ b → b ≤ c → a ≤ c
  le_antisymm : ∀ a b : K, a ≤ b → b ≤ a → a = b
  le_total : ∀ a b : K, a ≤ b ∨ b ≤ a
  add_le : ∀ a b c : K, a ≤ b → a + c ≤ b + c
  mul_nn : ∀ a b : K, CSemi.nat 0 ≤ a → CSemi.nat 0 ≤ b → CSemi.nat 0 ≤ a * b
  one_pos : ¬ (CSemi.nat 1 : K) ≤ CSemi.nat 0

structure Exp_RowBasis {K : Type u} [OField K] (N m : Nat) (J : Nat → Bool) (M : Nat → Nat → K) where
  n : Nat
  q : Nat → Nat
  C : Nat → Nat → K
  X : Nat → Nat → K
  le : n ≤ cnt N J
  mem : ∀ s, s < n → q s < N ∧ J (q s) = true
  span : ∀ i, i < N → ∀ c, c < m → M i c = S n (fun s => C i s * M (q s) c)
  dual : ∀ s, s < n → ∀ t, t < n → ip m (M (q s)) (X t) = if s = t then 1 else 0

open Lean

/-- Reduce hygienic binder names to their base names. Structural recursion. -/
def baseNames : Expr → Expr
  | .app f a => .app (baseNames f) (baseNames a)
  | .lam n t b i => .lam n.eraseMacroScopes (baseNames t) (baseNames b) i
  | .forallE n t b i => .forallE n.eraseMacroScopes (baseNames t) (baseNames b) i
  | .letE n t v b d => .letE n.eraseMacroScopes (baseNames t) (baseNames v) (baseNames b) d
  | .mdata _ e => baseNames e
  | .proj n i e => .proj n i (baseNames e)
  | e => e

/-- Exact structural equality, including binder names and binder infos. -/
def eqExprExact (a b : Expr) : Bool := Expr.equal (baseNames a) (baseNames b)

/-- Universe parameters, type and (for definitions) value agree exactly. -/
def sameDecl : ConstantInfo → ConstantInfo → Bool
  | .thmInfo a, .thmInfo b => a.levelParams == b.levelParams && eqExprExact a.type b.type
  | .defnInfo a, .defnInfo b =>
      a.levelParams == b.levelParams && eqExprExact a.type b.type && eqExprExact a.value b.value
  | _, _ => false

/-- Rename one constant. -/
def renameConst (old new : Name) (e : Expr) : Expr :=
  e.replace fun
    | .const n ls => if n == old then some (.const new ls) else none
    | _ => none

/-- Library structure, its exact constructor name, number of fields, restated structure. -/
def lockedStructures : List (Name × Name × Nat × Name) := [
    (`ZRC.Q, `ZRC.Q.mk, 4, ``Exp_Q),
    (`ZRC.CSemi, `ZRC.CSemi.mk, 12, ``Exp_CSemi),
    (`ZRC.CRing, `ZRC.CRing.mk, 5, ``Exp_CRing),
    (`ZRC.OField, `ZRC.OField.mk, 12, ``Exp_OField),
    (`ZRC.RowBasis, `ZRC.RowBasis.mk, 8, ``Exp_RowBasis)]

/-- The first difference between a library structure and its restatement, if there is one. -/
def structureDrift (env : Environment) (lib ctor : Name) (fields : Nat) (exp : Name) : Option String :=
  match env.find? lib, env.find? exp with
  | some (.inductInfo i), some (.inductInfo j) =>
    if i.ctors != [ctor] then some "constructor name" else
    match env.find? ctor, j.ctors.map env.find? with
    | some (.ctorInfo c), [some (.ctorInfo e)] =>
      if c.name != ctor || c.induct != lib then some "constructor name"
      else if c.numFields != fields || e.numFields != fields then some "field count"
      else if i.levelParams != j.levelParams || c.levelParams != e.levelParams then
        some "universe parameters"
      else if i.numParams != j.numParams || c.numParams != e.numParams || i.isUnsafe || c.isUnsafe
          || isClass env lib != isClass env exp || !eqExprExact i.type j.type then
        some "structure type"
      else if !eqExprExact c.type (renameConst exp lib e.type) then some "constructor type"
      else none
    | _, _ => some "constructor"
  | _, _ => some "structure"

def lockedDefs : List (Name × Name) := [
    (``ZRC.ab, ``Exp_ab),
    (``ZRC.dot, ``Exp_dot),
    (``ZRC.sup, ``Exp_sup),
    (``ZRC.box, ``Exp_box),
    (``ZRC.code, ``Exp_code),
    (``ZRC.nnz, ``Exp_nnz),
    (``ZRC.Sparse, ``Exp_Sparse),
    (``ZRC.Encloses, ``Exp_Encloses),
    (``ZRC.DistortionLe, ``Exp_DistortionLe),
    (``ZRC.HasFiniteDistortion, ``Exp_HasFiniteDistortion),
    (``ZRC.CReenc, ``Exp_CReenc),
    (``ZRC.keep, ``Exp_keep),
    (``ZRC.dropped, ``Exp_dropped),
    (``ZRC.CCoord, ``Exp_CCoord),
    (``ZRC.CSub, ``Exp_CSub),
    (``ZRC.KernelSupport, ``Exp_KernelSupport),
    (``ZRC.RankLe, ``Exp_RankLe),
    (``ZRC.RowsDependent, ``Exp_RowsDependent),
    (``ZRC.NonzeroColsLe, ``Exp_NonzeroColsLe),
    (``ZRC.HellyCondition, ``Exp_HellyCondition),
    (``ZRC.JdMinusId, ``Exp_JdMinusId),
    (``ZRC.col, ``Exp_col),
    (``ZRC.unit, ``Exp_unit),
    (``ZRC.nceil, ``Exp_nceil),
    (``ZRC.cliffMatrix, ``Exp_cliffMatrix),
    (``ZRC.onesMatrix, ``Exp_onesMatrix),
    (``ZRC.diffQuery, ``Exp_diffQuery),
    (``ZRC.cliffRank, ``Exp_cliffRank),
    (``ZRC.kappa, ``Exp_kappa),
    (``ZRC.diamond, ``Exp_diamond),
    (``ZRC.vec2, ``Exp_vec2),
    (``ZRC.width0, ``Exp_width0),
    (``ZRC.phi, ``Exp_phi),
    (``ZRC.UpRay, ``Exp_UpRay),
    (``ZRC.DownRay, ``Exp_DownRay),
    (``ZRC.addQuery, ``Exp_addQuery),
    (``ZRC.Octagonal, ``Exp_Octagonal),
    (``ZRC.jdGen, ``Exp_jdGen),
    (``ZRC.ip, ``Exp_ip),
    (``ZRC.Q.invAux, ``Exp_Q_invAux),
    (``ZRC.Q.inv, ``Exp_Q_inv),
    (``ZRC.Q.le, ``Exp_Q_le),
    (``ZRC.Q.Rep, ``Exp_Q_Rep)]

def lockedTheorems : List (Name × Name) := [
    (``Z1A.q_le_iff, ``Sig_q_le_iff),
    (``Z1A.q_arith, ``Sig_q_arith),
    (``Z1A.nceil_spec, ``Sig_nceil_spec),
    (``Z1A.part1_reenc_iff, ``Sig_part1_reenc_iff),
    (``Z1A.part1_rank_iff, ``Sig_part1_rank_iff),
    (``Z1A.part1_coord_iff, ``Sig_part1_coord_iff),
    (``Z1A.part1_sub_iff, ``Sig_part1_sub_iff),
    (``Z1A.part1_subset_encloses, ``Sig_part1_subset_encloses),
    (``Z1A.part2_reenc_obstruction, ``Sig_part2_reenc_obstruction),
    (``Z1A.part2_coord_obstruction, ``Sig_part2_coord_obstruction),
    (``Z1A.part2_sub_obstruction, ``Sig_part2_sub_obstruction),
    (``Z1A.part2_exact, ``Sig_part2_exact),
    (``Z1A.part2_uniform_iff, ``Sig_part2_uniform_iff),
    (``Z1A.part3_uniform_bound, ``Sig_part3_uniform_bound),
    (``Z1A.part3_simple_bound, ``Sig_part3_simple_bound),
    (``Z1A.part3_tau_attained, ``Sig_part3_tau_attained),
    (``Z1A.part3_auerbach, ``Sig_part3_auerbach),
    (``Z1A.part4_diamond_lower, ``Sig_part4_diamond_lower),
    (``Z1A.part4_betaU, ``Sig_part4_betaU),
    (``Z1A.part4_planar_upper, ``Sig_part4_planar_upper),
    (``Z1A.part4_constant_two, ``Sig_part4_constant_two),
    (``Z1A.part5_helly_iff, ``Sig_part5_helly_iff),
    (``Z1A.part5_jd_rank1, ``Sig_part5_jd_rank1),
    (``Z1A.part5_jd_coord_lower, ``Sig_part5_jd_coord_lower),
    (``Z1A.part5_jd_coord_sharp, ``Sig_part5_jd_coord_sharp),
    (``Z1A.part5_jd_sub_lower_one, ``Sig_part5_jd_sub_lower_one),
    (``Z1A.part5_jd_sub_lower, ``Sig_part5_jd_sub_lower),
    (``Z1A.part5_jd_sub_sharp, ``Sig_part5_jd_sub_sharp),
    (``Z1A.part5_coord_claim_refuted, ``Sig_part5_coord_claim_refuted)]

def libraryModules : List Name := [
    `ZonotopeRankCliff,
    `ZonotopeRankCliff.Ring,
    `ZonotopeRankCliff.Field,
    `ZonotopeRankCliff.Rational,
    `ZonotopeRankCliff.Defs,
    `ZonotopeRankCliff.LinAlg,
    `ZonotopeRankCliff.Det,
    `ZonotopeRankCliff.Auerbach,
    `ZonotopeRankCliff.Attain,
    `ZonotopeRankCliff.Dichotomy,
    `ZonotopeRankCliff.Cliff,
    `ZonotopeRankCliff.Uniform,
    `ZonotopeRankCliff.Helly,
    `ZonotopeRankCliff.Planar,
    `ZonotopeRankCliff.JdMinusId,
    `ZonotopeRankCliff.Main]

/-- Public theorems that depend on no axioms (251 names). -/
def zeroAxiomTheorems : List Name := [
    ``ZRC.CRing.add_neg, ``ZRC.CRing.sub_eq, ``ZRC.CSemi.add_assoc, ``ZRC.CSemi.add_comm,
    ``ZRC.CSemi.mul_add, ``ZRC.CSemi.mul_assoc, ``ZRC.CSemi.mul_comm, ``ZRC.CSemi.nat_succ,
    ``ZRC.CSemi.one_mul, ``ZRC.CSemi.zero_add, ``ZRC.CSemi.zero_mul, ``ZRC.Ex.add.inj,
    ``ZRC.Ex.add.sizeOf_spec, ``ZRC.Ex.brecOn.eq, ``ZRC.Ex.mul.inj, ``ZRC.Ex.mul.sizeOf_spec,
    ``ZRC.Ex.neg.inj, ``ZRC.Ex.neg.sizeOf_spec, ``ZRC.Ex.num.inj, ``ZRC.Ex.num.sizeOf_spec,
    ``ZRC.Ex.pow.inj, ``ZRC.Ex.pow.sizeOf_spec, ``ZRC.Ex.sub.inj, ``ZRC.Ex.sub.sizeOf_spec,
    ``ZRC.Ex.var.inj, ``ZRC.Ex.var.sizeOf_spec, ``ZRC.Lk.eq, ``ZRC.OField.add_le, ``ZRC.OField.le_antisymm,
    ``ZRC.OField.le_refl, ``ZRC.OField.le_total, ``ZRC.OField.le_trans, ``ZRC.OField.mul_inv,
    ``ZRC.OField.mul_nn, ``ZRC.OField.one_pos, ``ZRC.Q.Rep.self, ``ZRC.Q.den_pos, ``ZRC.Q.ext',
    ``ZRC.Q.mk.inj, ``ZRC.Q.mk.sizeOf_spec, ``ZRC.Q.red, ``ZRC.Rf.eq, ``ZRC.RowBasis.dual,
    ``ZRC.RowBasis.le, ``ZRC.RowBasis.mem, ``ZRC.RowBasis.mk.inj, ``ZRC.RowBasis.mk.sizeOf_spec,
    ``ZRC.RowBasis.span, ``ZRC.Rp.add, ``ZRC.Rp.mul, ``ZRC.Rp.neg, ``ZRC.Rp.one, ``ZRC.Rp.powGo,
    ``ZRC.S_add, ``ZRC.S_b2, ``ZRC.S_cnt, ``ZRC.S_congr, ``ZRC.S_const, ``ZRC.S_le, ``ZRC.S_mul,
    ``ZRC.S_mul_r, ``ZRC.S_neg, ``ZRC.S_nn, ``ZRC.S_ones, ``ZRC.S_sub, ``ZRC.S_swap, ``ZRC.S_two,
    ``ZRC.S_zero, ``ZRC.Z1A.q_le_iff, ``ZRC.ab00, ``ZRC.ab01, ``ZRC.ab10, ``ZRC.ab11, ``ZRC.ab_S,
    ``ZRC.ab_ab, ``ZRC.ab_add, ``ZRC.ab_addQuery, ``ZRC.ab_bs, ``ZRC.ab_cases, ``ZRC.ab_diffQuery,
    ``ZRC.ab_eq_zero, ``ZRC.ab_jd, ``ZRC.ab_le, ``ZRC.ab_mul, ``ZRC.ab_neg, ``ZRC.ab_nn, ``ZRC.ab_nn',
    ``ZRC.ab_np, ``ZRC.ab_one, ``ZRC.ab_pair_le, ``ZRC.ab_pos, ``ZRC.ab_sub, ``ZRC.ab_unit, ``ZRC.ab_zero,
    ``ZRC.addAux.eq_def, ``ZRC.add_add_comm', ``ZRC.add_le_add', ``ZRC.add_left_comm', ``ZRC.add_lt_add',
    ``ZRC.add_mul', ``ZRC.add_right_cancel', ``ZRC.add_zero', ``ZRC.b2_and_le, ``ZRC.b2_f, ``ZRC.b2_le_one,
    ``ZRC.b2_nn, ``ZRC.b2_t, ``ZRC.beq_sound, ``ZRC.box_nn, ``ZRC.box_zero, ``ZRC.bs_sg,
    ``ZRC.ccoord_of_csub, ``ZRC.chk_sound, ``ZRC.cmpM.eq_def, ``ZRC.cmpM_eq, ``ZRC.code_nn, ``ZRC.code_vec2,
    ``ZRC.cost_01, ``ZRC.cost_10, ``ZRC.cost_11, ``ZRC.dot_add, ``ZRC.dot_smul, ``ZRC.dot_sum,
    ``ZRC.dot_vec2, ``ZRC.dropped_nn, ``ZRC.eqM.eq_def, ``ZRC.eqM_sound, ``ZRC.eqP.eq_def, ``ZRC.eqP_sound,
    ``ZRC.evM_merge, ``ZRC.evM_mergeAux, ``ZRC.evP_addAux, ``ZRC.evP_addP, ``ZRC.evP_mulP, ``ZRC.evP_one,
    ``ZRC.evP_powP, ``ZRC.evP_scaleP, ``ZRC.ev_comb, ``ZRC.ev_congr, ``ZRC.finite_of_exact, ``ZRC.inv_ne,
    ``ZRC.inv_pos', ``ZRC.ip_congr, ``ZRC.ip_lin, ``ZRC.ip_lin_l, ``ZRC.ip_sum, ``ZRC.ip_sum_l,
    ``ZRC.jd_cost, ``ZRC.jd_diag, ``ZRC.jd_eq, ``ZRC.jd_nn, ``ZRC.jd_off, ``ZRC.keep_encloses,
    ``ZRC.keep_le, ``ZRC.keep_part, ``ZRC.keep_row, ``ZRC.lc1, ``ZRC.lc2, ``ZRC.lc3, ``ZRC.lc4, ``ZRC.le_ab,
    ``ZRC.le_by, ``ZRC.le_eq, ``ZRC.le_of_lt', ``ZRC.le_of_mul_le, ``ZRC.le_of_sub_nn, ``ZRC.le_rfl',
    ``ZRC.le_tr, ``ZRC.left_zero, ``ZRC.lkSucc, ``ZRC.lkZero, ``ZRC.lt_by, ``ZRC.lt_irrefl',
    ``ZRC.lt_of_le_ne, ``ZRC.lt_of_le_of_lt', ``ZRC.lt_of_lt_of_le', ``ZRC.lt_or_ge', ``ZRC.maskRho_nn,
    ``ZRC.mergeAux.eq_def, ``ZRC.mul_eq_zero', ``ZRC.mul_inv', ``ZRC.mul_le_l, ``ZRC.mul_le_r,
    ``ZRC.mul_left_comm', ``ZRC.mul_lt_l, ``ZRC.mul_mul_comm', ``ZRC.mul_ne, ``ZRC.mul_one',
    ``ZRC.mul_zero', ``ZRC.nat_add, ``ZRC.nat_mul, ``ZRC.nat_nn, ``ZRC.nat_pos', ``ZRC.ne_of_lt',
    ``ZRC.neg_le_ab, ``ZRC.neg_mul', ``ZRC.neg_ne, ``ZRC.nf_sound, ``ZRC.nn_add, ``ZRC.nn_add_pos,
    ``ZRC.nn_mul, ``ZRC.not_finite_of_witness, ``ZRC.not_le', ``ZRC.not_lt_le, ``ZRC.one_ne, ``ZRC.one_nn,
    ``ZRC.one_pos', ``ZRC.pair_congr, ``ZRC.pair_le, ``ZRC.pair_sg, ``ZRC.phi_nn, ``ZRC.pos_add_nn,
    ``ZRC.pos_mul, ``ZRC.pow_sum, ``ZRC.rfAdd, ``ZRC.rfMul, ``ZRC.rfNat, ``ZRC.rfNeg, ``ZRC.rfNum0,
    ``ZRC.rfNum1, ``ZRC.rfNum2, ``ZRC.rfNum3, ``ZRC.rfNum4, ``ZRC.rfPow, ``ZRC.rfSub, ``ZRC.rfVar,
    ``ZRC.right_zero, ``ZRC.ring_eq, ``ZRC.sgn_ne, ``ZRC.skip_lt, ``ZRC.sq_nn, ``ZRC.stepc, ``ZRC.sub_nn,
    ``ZRC.sub_pos', ``ZRC.sup_add, ``ZRC.sup_col, ``ZRC.sup_congr, ``ZRC.sup_congr_dot, ``ZRC.sup_le_box,
    ``ZRC.sup_nn, ``ZRC.sup_perturb, ``ZRC.sup_smul, ``ZRC.sup_split, ``ZRC.tilt_min.nn_of, ``ZRC.two_pos',
    ``ZRC.unit_f, ``ZRC.unit_t, ``ZRC.upd_ne, ``ZRC.upd_same, ``ZRC.width0_eq, ``ZRC.width0_nn]

/-- All public theorems and definitions (639 names), in the order in which `VerifyAxioms.lean` prints
them. The audit below compares this list with the library and with the text of that file. -/
def publicDeclarations : List Name := [
    ``ZRC.Z1A.q_le_iff, ``ZRC.Z1A.q_arith, ``ZRC.Z1A.nceil_spec, ``ZRC.Z1A.part1_reenc_iff,
    ``ZRC.Z1A.part1_rank_iff, ``ZRC.Z1A.part1_coord_iff, ``ZRC.Z1A.part1_sub_iff,
    ``ZRC.Z1A.part1_subset_encloses, ``ZRC.Z1A.part2_reenc_obstruction,
    ``ZRC.Z1A.part2_coord_obstruction, ``ZRC.Z1A.part2_sub_obstruction, ``ZRC.Z1A.part2_exact,
    ``ZRC.Z1A.part2_uniform_iff, ``ZRC.Z1A.part3_uniform_bound, ``ZRC.Z1A.part3_simple_bound,
    ``ZRC.Z1A.part3_tau_attained, ``ZRC.Z1A.part3_auerbach, ``ZRC.Z1A.part4_diamond_lower,
    ``ZRC.Z1A.part4_betaU, ``ZRC.Z1A.part4_planar_upper, ``ZRC.Z1A.part4_constant_two,
    ``ZRC.Z1A.part5_helly_iff, ``ZRC.Z1A.part5_jd_rank1, ``ZRC.Z1A.part5_jd_coord_lower,
    ``ZRC.Z1A.part5_jd_coord_sharp, ``ZRC.Z1A.part5_jd_sub_lower_one, ``ZRC.Z1A.part5_jd_sub_lower,
    ``ZRC.Z1A.part5_jd_sub_sharp, ``ZRC.Z1A.part5_coord_claim_refuted, ``ZRC.CSemi.toAdd,
    ``ZRC.CSemi.toMul, ``ZRC.CSemi.nat, ``ZRC.CSemi.add_assoc, ``ZRC.CSemi.add_comm,
    ``ZRC.CSemi.mul_assoc, ``ZRC.CSemi.mul_comm, ``ZRC.CSemi.mul_add, ``ZRC.CSemi.zero_add,
    ``ZRC.CSemi.zero_mul, ``ZRC.CSemi.one_mul, ``ZRC.CSemi.nat_succ, ``ZRC.CRing.toCSemi,
    ``ZRC.CRing.toNeg, ``ZRC.CRing.toSub, ``ZRC.CRing.add_neg, ``ZRC.CRing.sub_eq,
    ``ZRC.instOfNatCSemi, ``ZRC.npow, ``ZRC.instPowCSemi, ``ZRC.add_zero', ``ZRC.mul_zero',
    ``ZRC.mul_one', ``ZRC.add_mul', ``ZRC.add_left_comm', ``ZRC.mul_left_comm', ``ZRC.add_add_comm',
    ``ZRC.mul_mul_comm', ``ZRC.nat_add, ``ZRC.nat_mul, ``ZRC.lk, ``ZRC.evM, ``ZRC.evP,
    ``ZRC.mergeAux, ``ZRC.merge, ``ZRC.cmpM, ``ZRC.addAux, ``ZRC.addP, ``ZRC.insP, ``ZRC.scaleP,
    ``ZRC.mulP, ``ZRC.eqM, ``ZRC.eqP, ``ZRC.beq_sound, ``ZRC.cmpM_eq, ``ZRC.eqM_sound,
    ``ZRC.eqP_sound, ``ZRC.evM_mergeAux, ``ZRC.evM_merge, ``ZRC.evP_addAux, ``ZRC.evP_addP,
    ``ZRC.evP_scaleP, ``ZRC.evP_mulP, ``ZRC.powP, ``ZRC.evP_one, ``ZRC.evP_powP, ``ZRC.numP,
    ``ZRC.Ex.nf, ``ZRC.Ex.nf.go, ``ZRC.chk, ``ZRC.Ex.ev, ``ZRC.add_right_cancel', ``ZRC.Rp,
    ``ZRC.Rp.add, ``ZRC.neg_mul', ``ZRC.Rp.neg, ``ZRC.Rp.mul, ``ZRC.Rp.one, ``ZRC.Rp.powGo,
    ``ZRC.nf_sound, ``ZRC.chk_sound, ``ZRC.Lk.eq, ``ZRC.lkZero, ``ZRC.lkSucc, ``ZRC.Rf.eq,
    ``ZRC.rfAdd, ``ZRC.rfMul, ``ZRC.rfSub, ``ZRC.rfNeg, ``ZRC.rfPow, ``ZRC.rfNum0, ``ZRC.rfNum1,
    ``ZRC.rfNum2, ``ZRC.rfNum3, ``ZRC.rfNum4, ``ZRC.rfNat, ``ZRC.rfVar, ``ZRC.ring_eq, ``ZRC.lc1,
    ``ZRC.stepc, ``ZRC.lc2, ``ZRC.lc3, ``ZRC.lc4, ``ZRC.CRing.casesOn, ``ZRC.CRing.ctorIdx,
    ``ZRC.CRing.mk.noConfusion, ``ZRC.CRing.noConfusion, ``ZRC.CRing.noConfusionType,
    ``ZRC.CRing.recOn, ``ZRC.CSemi.casesOn, ``ZRC.CSemi.ctorIdx, ``ZRC.CSemi.mk.noConfusion,
    ``ZRC.CSemi.noConfusion, ``ZRC.CSemi.noConfusionType, ``ZRC.CSemi.recOn, ``ZRC.Ex.add.elim,
    ``ZRC.Ex.add.inj, ``ZRC.Ex.add.injEq, ``ZRC.Ex.add.noConfusion, ``ZRC.Ex.add.sizeOf_spec,
    ``ZRC.Ex.below, ``ZRC.Ex.brecOn, ``ZRC.Ex.brecOn.eq, ``ZRC.Ex.brecOn.go, ``ZRC.Ex.casesOn,
    ``ZRC.Ex.ctorElim, ``ZRC.Ex.ctorElimType, ``ZRC.Ex.ctorIdx, ``ZRC.Ex.mul.elim, ``ZRC.Ex.mul.inj,
    ``ZRC.Ex.mul.injEq, ``ZRC.Ex.mul.noConfusion, ``ZRC.Ex.mul.sizeOf_spec, ``ZRC.Ex.neg.elim,
    ``ZRC.Ex.neg.inj, ``ZRC.Ex.neg.injEq, ``ZRC.Ex.neg.noConfusion, ``ZRC.Ex.neg.sizeOf_spec,
    ``ZRC.Ex.noConfusion, ``ZRC.Ex.noConfusionType, ``ZRC.Ex.num.elim, ``ZRC.Ex.num.inj,
    ``ZRC.Ex.num.injEq, ``ZRC.Ex.num.noConfusion, ``ZRC.Ex.num.sizeOf_spec, ``ZRC.Ex.pow.elim,
    ``ZRC.Ex.pow.inj, ``ZRC.Ex.pow.injEq, ``ZRC.Ex.pow.noConfusion, ``ZRC.Ex.pow.sizeOf_spec,
    ``ZRC.Ex.recOn, ``ZRC.Ex.sub.elim, ``ZRC.Ex.sub.inj, ``ZRC.Ex.sub.injEq,
    ``ZRC.Ex.sub.noConfusion, ``ZRC.Ex.sub.sizeOf_spec, ``ZRC.Ex.var.elim, ``ZRC.Ex.var.inj,
    ``ZRC.Ex.var.injEq, ``ZRC.Ex.var.noConfusion, ``ZRC.Ex.var.sizeOf_spec, ``ZRC.Lk.casesOn,
    ``ZRC.Lk.recOn, ``ZRC.Rf.casesOn, ``ZRC.Rf.recOn, ``ZRC.addAux.eq_def, ``ZRC.cmpM.eq_def,
    ``ZRC.eqM.eq_def, ``ZRC.eqP.eq_def, ``ZRC.mergeAux.eq_def, ``ZRC.OField.toCRing,
    ``ZRC.OField.toLE, ``ZRC.OField.inv, ``ZRC.OField.mul_inv, ``ZRC.OField.decLe,
    ``ZRC.OField.le_refl, ``ZRC.OField.le_trans, ``ZRC.OField.le_antisymm, ``ZRC.OField.le_total,
    ``ZRC.OField.add_le, ``ZRC.OField.mul_nn, ``ZRC.OField.one_pos, ``ZRC.instLTOField,
    ``ZRC.instDecLe, ``ZRC.instDecLt, ``ZRC.instDecEqO, ``ZRC.le_rfl', ``ZRC.le_tr, ``ZRC.le_eq,
    ``ZRC.not_le', ``ZRC.le_of_lt', ``ZRC.lt_or_ge', ``ZRC.lt_irrefl', ``ZRC.not_lt_le,
    ``ZRC.lt_of_lt_of_le', ``ZRC.lt_of_le_of_lt', ``ZRC.ne_of_lt', ``ZRC.lt_of_le_ne, ``ZRC.sub_nn,
    ``ZRC.le_of_sub_nn, ``ZRC.le_by, ``ZRC.sub_pos', ``ZRC.lt_by, ``ZRC.nn_add, ``ZRC.nn_mul,
    ``ZRC.one_pos', ``ZRC.one_nn, ``ZRC.one_ne, ``ZRC.pos_add_nn, ``ZRC.nn_add_pos,
    ``ZRC.add_le_add', ``ZRC.mul_le_l, ``ZRC.mul_le_r, ``ZRC.nat_nn, ``ZRC.nat_pos', ``ZRC.nat_le,
    ``ZRC.two_pos', ``ZRC.mul_inv', ``ZRC.mul_eq_zero', ``ZRC.mul_ne, ``ZRC.neg_ne, ``ZRC.pos_mul,
    ``ZRC.inv_ne, ``ZRC.sq_nn, ``ZRC.inv_pos', ``ZRC.le_of_mul_le, ``ZRC.mul_lt_l,
    ``ZRC.add_lt_add', ``ZRC.left_zero, ``ZRC.right_zero, ``ZRC.ab, ``ZRC.ab_nn', ``ZRC.ab_np,
    ``ZRC.ab_cases, ``ZRC.ab_nn, ``ZRC.le_ab, ``ZRC.neg_le_ab, ``ZRC.ab_le, ``ZRC.ab_zero,
    ``ZRC.ab_neg, ``ZRC.ab_add, ``ZRC.ab_sub, ``ZRC.ab_mul, ``ZRC.ab_eq_zero, ``ZRC.ab_pos,
    ``ZRC.ab_ab, ``ZRC.ab_one, ``ZRC.S, ``ZRC.S_congr, ``ZRC.S_zero, ``ZRC.S_add, ``ZRC.S_mul,
    ``ZRC.S_mul_r, ``ZRC.S_neg, ``ZRC.S_sub, ``ZRC.S_le, ``ZRC.S_nn, ``ZRC.S_term, ``ZRC.S_all_zero,
    ``ZRC.S_single, ``ZRC.S_pick, ``ZRC.S_pick_r, ``ZRC.S_swap, ``ZRC.S_tail, ``ZRC.ab_S,
    ``ZRC.S_const, ``ZRC.search, ``ZRC.ne_search, ``ZRC.fin_choice, ``ZRC.cnt, ``ZRC.cnt_mono,
    ``ZRC.cnt_le, ``ZRC.cnt_compl, ``ZRC.cnt_or, ``ZRC.cnt_lt, ``ZRC.S_cnt, ``ZRC.OField.casesOn,
    ``ZRC.OField.ctorIdx, ``ZRC.OField.mk.noConfusion, ``ZRC.OField.noConfusion,
    ``ZRC.OField.noConfusionType, ``ZRC.OField.recOn, ``ZRC.instCRingInt, ``ZRC.rfIntLit0,
    ``ZRC.rfIntLit1, ``ZRC.Q.num, ``ZRC.Q.den, ``ZRC.Q.den_pos, ``ZRC.Q.red, ``ZRC.Q.ext',
    ``ZRC.Q.den_ne, ``ZRC.Q.den_dvd, ``ZRC.Q.eq_of_cross, ``ZRC.Q.Rep, ``ZRC.Q.Rep.congr,
    ``ZRC.Q.Rep.uniq, ``ZRC.Q.Rep.self, ``ZRC.Q.natAbs_div, ``ZRC.Q.mk', ``ZRC.Q.Rep.mk,
    ``ZRC.Q.add, ``ZRC.Q.mul, ``ZRC.Q.neg, ``ZRC.Q.ofNat, ``ZRC.Q.invAux, ``ZRC.Q.inv,
    ``ZRC.Q.instAdd, ``ZRC.Q.instMul, ``ZRC.Q.instNeg, ``ZRC.Q.instSub, ``ZRC.Q.Rep.add,
    ``ZRC.Q.Rep.mul, ``ZRC.Q.Rep.neg, ``ZRC.Q.Rep.nat, ``ZRC.Q.Rep.zero_num, ``ZRC.Q.mul_inv'',
    ``ZRC.Q.instCRing, ``ZRC.Q.le, ``ZRC.Q.instLE, ``ZRC.Q.Rep.le_iff, ``ZRC.Q.nonneg_iff,
    ``ZRC.Q.instOField, ``ZRC.Q.frac, ``ZRC.Q.mul_den, ``ZRC.Q.instInhabited, ``ZRC.Q.eval_test,
    ``ZRC.Q.casesOn, ``ZRC.Q.ctorIdx, ``ZRC.Q.mk.inj, ``ZRC.Q.mk.injEq, ``ZRC.Q.mk.noConfusion,
    ``ZRC.Q.mk.sizeOf_spec, ``ZRC.Q.noConfusion, ``ZRC.Q.noConfusionType, ``ZRC.Q.recOn, ``ZRC.dot,
    ``ZRC.sup, ``ZRC.box, ``ZRC.code, ``ZRC.nnz, ``ZRC.Sparse, ``ZRC.Encloses, ``ZRC.DistortionLe,
    ``ZRC.HasFiniteDistortion, ``ZRC.CReenc, ``ZRC.keep, ``ZRC.dropped, ``ZRC.CCoord, ``ZRC.CSub,
    ``ZRC.KernelSupport, ``ZRC.RankLe, ``ZRC.RowsDependent, ``ZRC.NonzeroColsLe,
    ``ZRC.HellyCondition, ``ZRC.JdMinusId, ``ZRC.col, ``ZRC.unit, ``ZRC.dot_add, ``ZRC.dot_smul,
    ``ZRC.dot_unit, ``ZRC.dot_sum, ``ZRC.dot_rows, ``ZRC.sup_nn, ``ZRC.sup_congr_dot,
    ``ZRC.sup_congr, ``ZRC.sup_add, ``ZRC.sup_smul, ``ZRC.sup_zero_iff, ``ZRC.sup_unit,
    ``ZRC.box_nn, ``ZRC.code_nn, ``ZRC.sup_pad, ``ZRC.sup_le_box, ``ZRC.sup_split, ``ZRC.nnz_mono,
    ``ZRC.skip, ``ZRC.skip_lt, ``ZRC.skip_ge, ``ZRC.S_skip, ``ZRC.dep, ``ZRC.ip, ``ZRC.ip_lin,
    ``ZRC.ip_lin_l, ``ZRC.ip_sum, ``ZRC.ip_sum_l, ``ZRC.ip_congr, ``ZRC.ip_unit, ``ZRC.RowBasis.n,
    ``ZRC.RowBasis.q, ``ZRC.RowBasis.C, ``ZRC.RowBasis.X, ``ZRC.RowBasis.le, ``ZRC.RowBasis.mem,
    ``ZRC.RowBasis.span, ``ZRC.RowBasis.dual, ``ZRC.rowBasis, ``ZRC.RowBasis.indep,
    ``ZRC.RowBasis.le_of_dep, ``ZRC.RowBasis.casesOn, ``ZRC.RowBasis.ctorIdx, ``ZRC.RowBasis.mk.inj,
    ``ZRC.RowBasis.mk.injEq, ``ZRC.RowBasis.mk.noConfusion, ``ZRC.RowBasis.mk.sizeOf_spec,
    ``ZRC.RowBasis.noConfusion, ``ZRC.RowBasis.noConfusionType, ``ZRC.RowBasis.recOn,
    ``ZRC.instInhK, ``ZRC.sgn, ``ZRC.sgn_ne, ``ZRC.det, ``ZRC.det_congr, ``ZRC.upd, ``ZRC.upd_same,
    ``ZRC.upd_ne, ``ZRC.upd_self, ``ZRC.upd_skip_self, ``ZRC.unskip, ``ZRC.upd_skip,
    ``ZRC.det_functional, ``ZRC.det_add, ``ZRC.det_comb, ``ZRC.S_adj, ``ZRC.det_adj, ``ZRC.upd_comm,
    ``ZRC.det_swap, ``ZRC.det_rows_eq, ``ZRC.det_two_eq, ``ZRC.det_replace, ``ZRC.det_zero_row,
    ``ZRC.det_span, ``ZRC.det_one_ne, ``ZRC.trunc, ``ZRC.argmax, ``ZRC.bs, ``ZRC.ab_bs, ``ZRC.sg,
    ``ZRC.bs_sg, ``ZRC.vert, ``ZRC.auerbach_vertices, ``ZRC.pair, ``ZRC.ab_pair_le, ``ZRC.pair_le,
    ``ZRC.pair_sg, ``ZRC.auerbach, ``ZRC.maxOn, ``ZRC.between, ``ZRC.ev, ``ZRC.ext, ``ZRC.ev_ext,
    ``ZRC.comb, ``ZRC.ev_comb, ``ZRC.elim, ``ZRC.elim_iff, ``ZRC.ev_congr, ``ZRC.lp_min, ``ZRC.pats,
    ``ZRC.pats_false, ``ZRC.pats_all, ``ZRC.pair_congr, ``ZRC.l1_min, ``ZRC.minRel,
    ``ZRC.tau_attained, ``ZRC.kernelSupport_iff_sup, ``ZRC.kernel_or_tau, ``ZRC.not_kernel_of_tau,
    ``ZRC.kernel_mask, ``ZRC.mask_true, ``ZRC.rho_zero, ``ZRC.finite_of, ``ZRC.sup_perturb,
    ``ZRC.maskRows, ``ZRC.maskRho, ``ZRC.maskRho_nn, ``ZRC.mask_le, ``ZRC.rowsDependent_of_rankLe,
    ``ZRC.rankLe_of_rowsDependent, ``ZRC.rankLe_iff_rowsDependent, ``ZRC.kernelSupport_dec,
    ``ZRC.dependent_of_rho_zero, ``ZRC.creenc_iff, ``ZRC.dropped_nn, ``ZRC.keep_le,
    ``ZRC.keep_encloses, ``ZRC.dropped_zero, ``ZRC.keep_finite_iff, ``ZRC.ccoord_iff,
    ``ZRC.csub_iff, ``ZRC.ccoord_of_csub, ``ZRC.nceil, ``ZRC.cliffMatrix, ``ZRC.blockQuery,
    ``ZRC.cnt_single, ``ZRC.cnt_interval, ``ZRC.blockQuery_sparse, ``ZRC.blockQuery_kernel,
    ``ZRC.blocks_fit, ``ZRC.reenc_obstruction, ``ZRC.onesMatrix, ``ZRC.diffQuery,
    ``ZRC.diffQuery_sparse, ``ZRC.dot_diff, ``ZRC.coord_obstruction, ``ZRC.sub_obstruction,
    ``ZRC.not_finite_of_witness, ``ZRC.box_zero, ``ZRC.reenc_exact, ``ZRC.sub_exact,
    ``ZRC.coord_exact, ``ZRC.finite_of_exact, ``ZRC.ccoord_uniform_iff, ``ZRC.csub_uniform_iff,
    ``ZRC.cliffRank, ``ZRC.kappa, ``ZRC.piv, ``ZRC.piv_iff, ``ZRC.piv_false_of_inj, ``ZRC.S_piv,
    ``ZRC.cnt_piv, ``ZRC.pivots, ``ZRC.pow_sum, ``ZRC.elimination, ``ZRC.active_weight,
    ``ZRC.nceil_mul_lt, ``ZRC.nceil_le, ``ZRC.uniform_bound, ``ZRC.kappa_le,
    ``ZRC.uniform_bound_simple, ``ZRC.creenc_uniform_iff, ``ZRC.sup_col, ``ZRC.ab_unit,
    ``ZRC.box_unit, ``ZRC.helly_iff, ``ZRC.encloses_iff_helly, ``ZRC.S_two, ``ZRC.diamond,
    ``ZRC.vec2, ``ZRC.dot_vec2, ``ZRC.sup_diamond, ``ZRC.code_vec2, ``ZRC.planar_lower,
    ``ZRC.width0, ``ZRC.phi, ``ZRC.UpRay, ``ZRC.DownRay, ``ZRC.sup2_eq, ``ZRC.sup2_comb,
    ``ZRC.phi_nn, ``ZRC.width0_nn, ``ZRC.phi_lip, ``ZRC.phi_spread, ``ZRC.phi_convex,
    ``ZRC.rays_cover, ``ZRC.phi_pieces, ``ZRC.width0_eq, ``ZRC.tilt_min, ``ZRC.tilt_min.nn_of,
    ``ZRC.betaU_exact, ``ZRC.planar_upper, ``ZRC.addQuery, ``ZRC.Octagonal, ``ZRC.b2, ``ZRC.S_b2,
    ``ZRC.S_unit, ``ZRC.S_ones, ``ZRC.jd_eq, ``ZRC.jd_diag, ``ZRC.jd_off, ``ZRC.ab_jd, ``ZRC.jd_row,
    ``ZRC.ab_diffQuery, ``ZRC.ab_addQuery, ``ZRC.S_units, ``ZRC.box_diff, ``ZRC.box_add,
    ``ZRC.dot_addQ, ``ZRC.jd_sup_diff, ``ZRC.jd_nn, ``ZRC.jd_sup_add, ``ZRC.nat_sub_eq, ``ZRC.jdGen,
    ``ZRC.jd_rank1_encloses, ``ZRC.jd_rank1_exact, ``ZRC.colCost, ``ZRC.code_diff, ``ZRC.ab01,
    ``ZRC.ab10, ``ZRC.ab00, ``ZRC.ab11, ``ZRC.cost_01, ``ZRC.cost_10, ``ZRC.cost_11, ``ZRC.jd_cost,
    ``ZRC.unit_t, ``ZRC.unit_f, ``ZRC.b2_t, ``ZRC.b2_f, ``ZRC.b2_nn, ``ZRC.b2_le_one,
    ``ZRC.b2_and_le, ``ZRC.S_profile, ``ZRC.jd_empty_row, ``ZRC.jd_coord_lower, ``ZRC.two_or_one,
    ``ZRC.jd_two_kept, ``ZRC.two_le_cnt, ``ZRC.jd_sub_lower_one, ``ZRC.jd_sub_lower,
    ``ZRC.sharpKeep, ``ZRC.cnt_below, ``ZRC.sharpKeep_cnt, ``ZRC.keep_part, ``ZRC.keep_row,
    ``ZRC.sharp_diff, ``ZRC.oct_of_diff, ``ZRC.jd_coord_sharp, ``ZRC.jd_diff_le,
    ``ZRC.jd_prefix_diff, ``ZRC.jd_sub_sharp, ``ZRC.coord_claim_refuted]

/-- The first lines of `VerifyAxioms.lean`. After them the file may hold only empty lines, one
section heading per library module and `#print axioms` commands. -/
def axiomsHeader : List String := [
    "import Lean",
    "import ZonotopeRankCliff",
    "/-",
    "Prints the axioms of all 639 public declarations of the library (455 theorems and 184 definitions),",
    "headline theorems first. Public means that `Lean.Name.isInternalDetail` is false, so generated",
    "declarations such as constructor injectivity are included. `CheckSignatures.lean` pins the same names.",
    "The output is stored in `data/z1a_lean_axioms_receipt.txt`.",
    "-/",
    ""]

/-- Mixes the name, universe parameters and type of a constant, and its value unless it is a theorem. -/
def constantFingerprint (ci : ConstantInfo) : UInt64 :=
  let head := mixHash (hash ci.name) (mixHash (hash ci.levelParams) (hash ci.type))
  match ci with
  | .defnInfo d => mixHash head (hash d.value)
  | _ => head

run_cmd Elab.Command.liftCoreM do
  let env ← getEnv
  -- the comparison itself must be able to fail
  let some dSup := env.find? ``ZRC.sup | throwError "missing sup"
  let some dBox := env.find? ``ZRC.box | throwError "missing box"
  if sameDecl dSup dBox then throwError "comparison is vacuous"
  for (lib, exp) in lockedDefs ++ lockedTheorems do
    let some a := env.find? lib | throwError "missing {lib}"
    let some b := env.find? exp | throwError "missing {exp}"
    unless sameDecl a b do throwError "statement or definition drift: {lib}"
  -- the structure comparison must be able to fail as well
  if (structureDrift env `ZRC.CSemi `ZRC.CSemi.mk 12 ``Exp_OField).isNone then
    throwError "structure comparison is vacuous"
  for (lib, ctor, fields, exp) in lockedStructures do
    if let some what := structureDrift env lib ctor fields exp then
      throwError "structure drift: {lib}, {what}"
  -- every module of the library is on the list, and imports only `Init` and the library
  for m in env.header.moduleNames do
    if (`ZonotopeRankCliff).isPrefixOf m && !libraryModules.contains m then
      throwError "unlisted module {m}"
  let mut total : Nat := 0
  let mut theorems : Nat := 0
  let mut generated : Nat := 0
  let mut noAxioms : Nat := 0
  let mut zeroSeen : NameSet := {}
  let mut publicSeen : NameSet := {}
  let mut publicTheorems : Nat := 0
  let mut libraryFingerprint : UInt64 := 0
  for m in libraryModules do
    let some idx := env.getModuleIdx? m | throwError "missing module {m}"
    let data := env.header.moduleData[idx.toNat]!
    for i in data.imports do
      unless i.module == `Init || libraryModules.contains i.module do
        throwError "module {m} imports {i.module}"
    for n in data.constNames do
      let some ci := env.find? n | throwError "missing constant {n}"
      total := total + 1
      -- a sum, so the order of the constants inside a module does not matter
      libraryFingerprint := libraryFingerprint + constantFingerprint ci
      match ci with
      | .axiomInfo _ => throwError "postulate {n}"
      | .opaqueInfo _ => throwError "sealed constant {n}"
      | _ => pure ()
      if ci.isUnsafe || ci.isPartial then
        -- only compiler companions such as `f._unsafe_rec` and `f._impl` may be non-safe
        unless n.isInternalDetail do throwError "non-safe constant {n}"
        generated := generated + 1
      let deps ← collectAxioms n
      for a in deps do
        unless a == ``propext || a == ``Quot.sound do throwError "{n} depends on {a}"
      if deps.isEmpty then noAxioms := noAxioms + 1
      if !n.isInternalDetail && (ci matches .thmInfo _ || ci matches .defnInfo _) then
        publicSeen := publicSeen.insert n
        if ci matches .thmInfo _ then publicTheorems := publicTheorems + 1
      if ci matches .thmInfo _ then
        theorems := theorems + 1
        if deps.isEmpty && !n.isInternalDetail then zeroSeen := zeroSeen.insert n
  let pinned : NameSet := zeroAxiomTheorems.foldl (fun s n => s.insert n) {}
  for n in zeroSeen.toList do
    unless pinned.contains n do throwError "theorem without axioms is not pinned: {n}"
  for n in zeroAxiomTheorems do
    unless zeroSeen.contains n do throwError "pinned theorem now needs axioms or is gone: {n}"
  unless pinned.size == 251 do throwError "pinned list has {pinned.size} names"
  let listed : NameSet := publicDeclarations.foldl (fun s n => s.insert n) {}
  for n in publicSeen.toList do
    unless listed.contains n do throwError "public declaration is not listed: {n}"
  for n in publicDeclarations do
    unless publicSeen.contains n do throwError "listed public declaration is gone: {n}"
  unless listed.size == 639 && publicDeclarations.length == 639 && publicTheorems == 455 do
    throwError "public list has {listed.size} names and {publicTheorems} theorems"
  -- `VerifyAxioms.lean` prints exactly the listed declarations, in the same order, and nothing else
  let axiomsFile : System.FilePath ←
    if ← System.FilePath.pathExists "VerifyAxioms.lean" then pure "VerifyAxioms.lean"
    else if ← System.FilePath.pathExists "lean/VerifyAxioms.lean" then pure "lean/VerifyAxioms.lean"
    else throwError "VerifyAxioms.lean not found"
  let axiomsLines := (← IO.FS.readFile axiomsFile).splitOn "\n"
  unless axiomsLines.take axiomsHeader.length == axiomsHeader do
    throwError "VerifyAxioms.lean does not start with the expected imports and comment"
  let headings := libraryModules.map fun m => s!"/-! ### {m} -/"
  let mut headingsSeen : List String := []
  let mut verifyTargets : List Name := []
  let mut verifySeen : NameSet := {}
  for line in axiomsLines.drop axiomsHeader.length do
    if line == "" then continue
    if headings.contains line then
      if headingsSeen.contains line then throwError "VerifyAxioms.lean repeats the heading {line}"
      headingsSeen := line :: headingsSeen
      continue
    let ["#print", "axioms", target] := line.splitOn " "
      | throwError "unexpected line in VerifyAxioms.lean: {line}"
    let n := target.toName
    unless !n.isAnonymous && n.toString == target do
      throwError "unexpected target in VerifyAxioms.lean: {target}"
    if verifySeen.contains n then throwError "VerifyAxioms.lean prints a declaration twice: {n}"
    unless listed.contains n do
      throwError "VerifyAxioms.lean prints a name that is not a public declaration: {n}"
    verifySeen := verifySeen.insert n
    verifyTargets := n :: verifyTargets
  for n in publicDeclarations do
    unless verifySeen.contains n do throwError "VerifyAxioms.lean does not print {n}"
  unless verifyTargets.reverse == publicDeclarations do
    throwError "VerifyAxioms.lean prints the public declarations in a different order"
  -- the restatements and locks of this file obey the same axiom rule
  let mut locks : Nat := 0
  for (n, _) in env.constants.map₂.toList do
    unless (`ZRC.Audit).isPrefixOf n do continue
    let base := n.replacePrefix `ZRC.Audit .anonymous |>.getRoot.toString
    if base.startsWith "Lock_" || base.startsWith "Exp_" || base.startsWith "Sig_" then
      for a in ← collectAxioms n do
        unless a == ``propext || a == ``Quot.sound do throwError "{n} depends on {a}"
      if base.startsWith "Lock_" && !n.isInternalDetail then locks := locks + 1
  unless locks == 40 do throwError "expected 40 locks, found {locks}"
  unless libraryFingerprint == 12027645412385801070 do
    throwError "library fingerprint changed: {libraryFingerprint}"
  unless total == 1594 && theorems == 1167 && generated == 24 && noAxioms == 1068 do
    throwError "inventory changed: {total} {theorems} {generated} {noAxioms}"
  IO.println s!"CheckSignatures OK: {lockedTheorems.length} theorems and {lockedDefs.length} definitions locked, {locks} locks, {listed.size} public declarations listed, {total} constants swept, {theorems} theorems, {noAxioms} constants without axioms, {pinned.size} public theorems without axioms"
end ZRC.Audit
