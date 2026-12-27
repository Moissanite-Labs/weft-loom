import Transfer.Source.Basic
/-
Linear systems with a positive definite table have exactly one solution, made of fractions. Symmetry is not
needed, which matters for driven networks.
-/
namespace EqTransport

section Systems
variable {n : Nat}

/-- Table times vector. -/
def act (A : Fin n → Fin n → Rat) (x : Vec n) : Vec n := fun i => sum fun j => A i j * x j

theorem act_add (A : Fin n → Fin n → Rat) (x y : Vec n) (i : Fin n) :
    act A (fun j => x j + y j) i = act A x i + act A y i := by
  unfold act; rw [← sum_add]; exact sum_congr fun j => by grind

theorem act_sub (A : Fin n → Fin n → Rat) (x y : Vec n) (i : Fin n) :
    act A (fun j => x j - y j) i = act A x i - act A y i := by
  unfold act; rw [← sum_sub]; exact sum_congr fun j => by grind

theorem act_smul (A : Fin n → Fin n → Rat) (c : Rat) (x : Vec n) (i : Fin n) :
    act A (fun j => c * x j) i = c * act A x i := by
  unfold act; rw [← mul_sum]; exact sum_congr fun j => by grind

/-- `x A x > 0` for every nonzero `x`. -/
def Definite (A : Fin n → Fin n → Rat) : Prop := ∀ x : Vec n, (∃ i, x i ≠ 0) → 0 < dot x (act A x)

theorem Definite.unique {A : Fin n → Fin n → Rat} (h : Definite A) {x y : Vec n}
    (e : ∀ i, act A x i = act A y i) (i : Fin n) : x i = y i := by
  apply Classical.byContradiction
  intro hne
  have h1 := h (fun i => x i - y i) ⟨i, by grind⟩
  have h2 : dot (fun i => x i - y i) (act A fun i => x i - y i) = 0 :=
    (sum_congr fun i => by rw [act_sub, e i]; grind).trans sum_zero
  rw [h2] at h1; exact absurd h1 (by decide)

end Systems

/-- **Solvability**, by eliminating one unknown at a time. -/
theorem Definite.solve : ∀ {n : Nat} {A : Fin n → Fin n → Rat}, Definite A →
    ∀ b : Vec n, ∃ x, ∀ i, act A x i = b i := by
  intro n
  induction n with
  | zero => intro A _ b; exact ⟨fun _ => 0, fun i => i.elim0⟩
  | succ n ih =>
    intro A hA b
    have expand : ∀ (t : Rat) (y : Vec n), dot (fun i => Fin.cases t y i) (act A fun i => Fin.cases t y i) =
        t * (A 0 0 * t + sum fun j => A 0 j.succ * y j) +
        ((sum fun i => y i * A i.succ 0) * t + sum fun i => y i * sum fun j => A i.succ j.succ * y j) := by
      intro t y
      show t * (A 0 0 * t + sum fun j => A 0 j.succ * y j) +
        sum (fun i => y i * (A i.succ 0 * t + sum fun j => A i.succ j.succ * y j)) = _
      rw [← sum_mul, ← sum_add]
      congr 1
      exact sum_congr fun i => by grind
    have hp : 0 < A 0 0 := by
      have h1 := hA (fun i => Fin.cases 1 (fun _ => 0) i) ⟨0, by show (1 : Rat) ≠ 0; decide⟩
      rw [expand] at h1
      have e1 : (sum fun j : Fin n => A 0 j.succ * 0) = 0 := (sum_congr fun j => Rat.mul_zero _).trans sum_zero
      have e2 : (sum fun i : Fin n => 0 * A i.succ 0) = 0 := (sum_congr fun j => Rat.zero_mul _).trans sum_zero
      have e3 : (sum fun i : Fin n => 0 * sum fun j => A i.succ j.succ * 0) = 0 :=
        (sum_congr fun j => Rat.zero_mul _).trans sum_zero
      rw [e1, e2, e3] at h1; grind
    -- the table that remains after eliminating the first unknown
    let S : Fin n → Fin n → Rat := fun i j => A i.succ j.succ - A i.succ 0 / A 0 0 * A 0 j.succ
    have hS : ∀ y i, act S y i = (sum fun j => A i.succ j.succ * y j) -
        A i.succ 0 / A 0 0 * sum fun j => A 0 j.succ * y j := by
      intro y i
      unfold act
      rw [← mul_sum, ← sum_sub]
      exact sum_congr fun j => by simp only [S]; grind
    have hSd : Definite S := by
      rintro y ⟨i, hi⟩
      have h1 := hA (fun i => Fin.cases (-(sum fun j => A 0 j.succ * y j) / A 0 0) y i)
        ⟨i.succ, by show y i ≠ 0; exact hi⟩
      rw [expand] at h1
      have h2 : dot y (act S y) = (sum fun i => y i * sum fun j => A i.succ j.succ * y j) -
          (sum fun i => y i * A i.succ 0) * ((sum fun j => A 0 j.succ * y j) / A 0 0) := by
        rw [← sum_mul, ← sum_sub]
        exact sum_congr fun i => by rw [hS]; grind
      rw [h2]
      generalize (sum fun j => A 0 j.succ * y j) = u at *
      generalize (sum fun i => y i * A i.succ 0) = v at *
      have h3 : A 0 0 * (-u / A 0 0) + u = 0 := by grind
      rw [h3] at h1; grind
    obtain ⟨y, hy⟩ := ih hSd fun i => b i.succ - A i.succ 0 / A 0 0 * b 0
    refine ⟨fun i => Fin.cases ((b 0 - sum fun j => A 0 j.succ * y j) / A 0 0) y i, fun i => ?_⟩
    rcases Fin.eq_zero_or_eq_succ i with rfl | ⟨k, rfl⟩
    · show A 0 0 * ((b 0 - sum fun j => A 0 j.succ * y j) / A 0 0) + (sum fun j => A 0 j.succ * y j) = b 0
      grind
    · show A k.succ 0 * ((b 0 - sum fun j => A 0 j.succ * y j) / A 0 0) +
        (sum fun j => A k.succ j.succ * y j) = b k.succ
      have := hy k
      rw [hS] at this
      grind

end EqTransport
