import Init

/- Rational inner products, with the two subtraction laws made explicit.
   No dimension, choice of basis, or numerical rank oracle is built in. -/
namespace Local43
structure Form (V : Type) [Sub V] where
  dot : V → V → Rat
  symm : ∀ x y, dot x y = dot y x
  left : ∀ x y z, dot (x - y) z = dot x z - dot y z
  nn : ∀ x, 0 ≤ dot x x

variable {V W Z : Type} [Sub V] [Sub W] [Sub Z]
theorem Form.right (D : Form V) (x y z : V) :
    D.dot x (y - z) = D.dot x y - D.dot x z := by
  rw [D.symm, D.left, D.symm y, D.symm z]

structure Frame (D : Form V) (F : Form W) where
  read : V → W
  write : W → V
  adj : ∀ x u, D.dot x (write u) = F.dot (read x) u
  iso : ∀ u, read (write u) = u

variable {D : Form V} {F : Form W} {G : Form Z}
def Frame.project (A : Frame D F) (x : V) := A.write (A.read x)
theorem idempotent (A : Frame D F) (x : V) :
    A.project (A.project x) = A.project x := by
  unfold Frame.project
  rw [A.iso]

theorem selfAdjoint (A : Frame D F) (x y : V) :
    D.dot (A.project x) y = D.dot x (A.project y) := by
  unfold Frame.project
  rw [D.symm, A.adj, A.adj, F.symm]

theorem orthogonal (A : Frame D F) (x : V) (u : W) :
    D.dot (x - A.project x) (A.write u) = 0 := by
  unfold Frame.project
  rw [D.left, A.adj, A.adj, A.iso, Rat.sub_self]

def Form.loss (T : Form V) (x y : V) := T.dot (x - y) (x - y)
theorem pythagoras (A : Frame D F) (x : V) (u : W) :
    D.loss x (A.write u) = D.loss x (A.project x) + F.loss (A.read x) u := by
  unfold Form.loss Frame.project
  simp only [Form.left, Form.right]
  rw [D.symm (A.write u) x, D.symm (A.write (A.read x)) x, A.adj, A.adj,
      A.adj, A.adj, A.iso, A.iso, F.symm u (A.read x)]
  grind

theorem leastDistortion (A : Frame D F) (x : V) (u : W) :
    D.loss x (A.project x) ≤ D.loss x (A.write u) := by
  rw [pythagoras A x u]
  exact Rat.le_trans (Rat.le_refl) (by
    have h := Rat.add_le_add_left (c := D.loss x (A.project x)) |>.mpr (F.nn (A.read x - u))
    rw [Rat.add_zero] at h
    exact h)

theorem noninterference [Zero V] [Zero W] (A : Frame D F) (B : Frame D G)
    (z : A.write 0 = 0) (sep : ∀ u, A.read (B.write u) = 0) (x : V) :
    A.project (B.project x) = 0 := by
  unfold Frame.project
  rw [sep, z]

theorem contraction [Zero W] (A : Frame D F)
    (hz : ∀ x, D.loss x (A.write 0) = D.dot x x)
    (hu : ∀ y, F.loss y 0 = F.dot y y) (x : V) :
    F.dot (A.read x) (A.read x) ≤ D.dot x x := by
  have eq := pythagoras A x 0
  rw [hz, hu] at eq
  rw [eq]
  have step := Rat.add_le_add_right (c := F.dot (A.read x) (A.read x)) |>.mpr
    (D.nn (x - A.project x))
  rw [Rat.zero_add] at step
  exact step

theorem leakage [Zero Z] (A : Frame D F) (B : Frame D G)
    (hz : ∀ x, D.loss x (B.write 0) = D.dot x x)
    (hu : ∀ y, G.loss y 0 = G.dot y y)
    (c : Rat) (hc : 0 ≤ c)
    (overlap : ∀ z, F.dot (A.read (B.write z)) (A.read (B.write z)) ≤ c * G.dot z z)
    (x : V) :
    D.dot (A.project (B.project x)) (A.project (B.project x)) ≤ c * D.dot x x := by
  unfold Frame.project
  rw [A.adj, A.iso]
  exact Rat.le_trans (overlap (B.read x))
    (Rat.mul_le_mul_of_nonneg_left (contraction B hz hu x) hc)

theorem composeIdem [Add V] [Zero V] (A : Frame D F) (B : Frame D G)
    (la : ∀ x y, A.project (x + y) = A.project x + A.project y)
    (lb : ∀ x y, B.project (x + y) = B.project x + B.project y)
    (ab : ∀ x, A.project (B.project x) = 0) (ba : ∀ x, B.project (A.project x) = 0)
    (z : ∀ x : V, x + 0 = x) (z' : ∀ x : V, 0 + x = x) (x : V) :
    A.project (A.project x + B.project x) + B.project (A.project x + B.project x) =
      A.project x + B.project x := by
  rw [la, lb, idempotent, idempotent, ab, ba, z, z']

def mask {I : Type} (s : I → Bool) (x : I → Rat) (i : I) := if s i then x i else 0
theorem maskIdem {I : Type} (s : I → Bool) (x : I → Rat) (i : I) :
    mask s (mask s x) i = mask s x i := by
  unfold mask
  cases s i <;> rfl

theorem disjointUnion {I : Type} (s t : I → Bool)
    (sep : ∀ i, s i = true → t i = false) (x : I → Rat) (i : I) :
    mask s (mask t x) i = 0 ∧
    mask (fun j => s j || t j) x i = mask s x i + mask t x i := by
  cases h : s i with
  | true => simp [mask, h, sep i h, Rat.add_zero]
  | false => simp [mask, h, Rat.zero_add]

/- A list entry gives a singular value and the matching query coefficient.
   Sum exactly the squared output errors on axes discarded at rank r. -/
def sq (x : Rat) := x * x
theorem squareNN (x : Rat) : 0 ≤ sq x := by
  unfold sq
  rcases (@Rat.le_total 0 x) with h | h
  · exact Rat.mul_nonneg h h
  · have hn := Rat.neg_le_neg h
    rw [Rat.neg_zero] at hn
    have hh := Rat.mul_nonneg hn hn
    rw [Rat.neg_mul, Rat.mul_neg, Rat.neg_neg] at hh
    exact hh

abbrev Axis := Rat × Rat
def energy : List Axis → Rat
  | [] => 0
  | (_, q) :: tail => sq q + energy tail
def errorSq : List Axis → Rat
  | [] => 0
  | (s, q) :: tail => sq (s * q) + errorSq tail

theorem spectral (xs : List Axis) (cap : Rat) (h : ∀ p ∈ xs, sq p.1 ≤ sq cap) :
    errorSq xs ≤ sq cap * energy xs := by
  induction xs with
  | nil => simp [energy, errorSq, Rat.mul_zero]
  | cons p ps ih =>
    rcases p with ⟨s,q⟩
    have hs : sq s ≤ sq cap := h (s,q) (by simp)
    have step := Rat.mul_le_mul_of_nonneg_right hs (squareNN q)
    have prod : sq (s*q) = sq s * sq q := by
      unfold sq
      rw [Rat.mul_assoc, ← Rat.mul_assoc q s, Rat.mul_comm q s, Rat.mul_assoc s q,
          Rat.mul_assoc s s]
    rw [energy, errorSq, Rat.mul_add, prod]
    exact Rat.le_trans (Rat.add_le_add_right.mpr step)
      (Rat.add_le_add_left.mpr (ih (fun p hp => h p (List.mem_cons_of_mem _ hp))))

theorem energyNN (xs : List Axis) : 0 ≤ energy xs := by
  induction xs with
  | nil => exact Rat.le_refl
  | cons p ps ih =>
    rcases p with ⟨s,q⟩
    have h := Rat.add_le_add_left (c := sq q) |>.mpr ih
    rw [Rat.add_zero] at h
    exact Rat.le_trans (squareNN q) h

theorem kvRankBound (xs : List Axis) (r : Nat) (cap : Rat)
    (h : ∀ p ∈ xs.drop r, sq p.1 ≤ sq cap) :
    errorSq (xs.drop r) ≤ sq cap * energy xs := by
  have drop : energy (xs.drop r) ≤ energy xs := by
    induction xs generalizing r with
    | nil => simp
    | cons p ps ih =>
      rcases p with ⟨s,q⟩
      cases r with
      | zero => exact Rat.le_refl
      | succ n =>
        have a := Rat.add_le_add_right (c := energy ps) |>.mpr (squareNN q)
        rw [Rat.zero_add] at a
        exact Rat.le_trans (ih n (by simpa using h)) a
  exact Rat.le_trans (spectral _ cap h) (Rat.mul_le_mul_of_nonneg_left drop (squareNN cap))

/- Gate input is a dimensionless ratio of integer energies n/d.
   This also handles d=0 as a fail-closed alarm. -/
def alarm (n d a b : Nat) : Prop := a * d ≤ b * n
theorem gateMonotone {n d n' d' a b : Nat} (hn : n ≤ n') (hd : d' ≤ d)
    (h : alarm n d a b) : alarm n' d' a b :=
  Nat.le_trans (Nat.mul_le_mul_left a hd) (Nat.le_trans h (Nat.mul_le_mul_left b hn))

theorem gateRatio {n d n' d' a b : Nat} (hd : 0 < d)
    (rise : n * d' ≤ n' * d) (h : alarm n d a b) : alarm n' d' a b := by
  unfold alarm at *
  have step := Nat.le_trans (Nat.mul_le_mul_right d' h)
    (by rw [Nat.mul_assoc b n d']; exact Nat.mul_le_mul_left b rise)
  rw [Nat.mul_assoc a, Nat.mul_comm d d', ← Nat.mul_assoc, ← Nat.mul_assoc b] at step
  exact Nat.le_of_mul_le_mul_right step hd
end Local43
