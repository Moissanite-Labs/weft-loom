import ControlWaterbed.Checker
/-
Certificates as untyped data with the content of a JSON text. `Raw.verdict` answers accepted, rejected or refused, with
the same reasons in the same order as the Python checker. An accepted input proves its claim.
-/
namespace ControlWaterbed

/-- The content of a JSON value. A string of the form "p/q" is kept as two numbers, every other string as text.
`decimal` stands for any number that is not written as an integer. -/
inductive Raw where
  | null
  | bool (b : Bool)
  | int (z : Int)
  | frac (p : Int) (q : Nat)
  | text (s : String)
  | decimal
  | list (l : List Raw)
  | obj (l : List (String × Raw))

/-- Why an input is refused. -/
inductive Reason where
  | floatNumber | duplicateKey | notObject | unknownKind | missingField | unknownField
  | badShape | badNatural | badRational | notReduced | badBoolean | unknownWord | tooLarge
  deriving DecidableEq, Repr

inductive Verdict where
  | accepted
  | rejected (tags : List Tag)
  | refused (why : Reason)
  deriving DecidableEq, Repr

abbrev Read := Except Reason

namespace Raw

/-- Numbers with more than 60 digits are refused. -/
def tooLong (n : Nat) : Bool := decide (10 ^ 60 ≤ n)

mutual
/-- The first number that is too long or not an integer, or the first object with a repeated key. -/
def problem : Raw → Option Reason
  | .int z => if tooLong z.natAbs then some .tooLarge else none
  | .frac p q => if tooLong p.natAbs || tooLong q then some .tooLarge else none
  | .decimal => some .floatNumber
  | .list l => problems l
  | .obj l => (fieldProblems l).or (if (l.map Prod.fst).Nodup then none else some .duplicateKey)
  | _ => none
def problems : List Raw → Option Reason
  | [] => none
  | x :: l => x.problem.or (problems l)
def fieldProblems : List (String × Raw) → Option Reason
  | [] => none
  | (_, x) :: l => x.problem.or (fieldProblems l)
end

/-! ### Values -/

/-- A natural number up to 64. -/
def natural : Raw → Read Nat
  | .int z => if z < 0 then .error .badNatural else if 64 < z then .error .tooLarge else .ok z.toNat
  | _ => .error .badNatural

/-- An integer, or a fraction in lowest terms that is not an integer. -/
def rational : Raw → Read Rat
  | .int z => .ok z
  | .frac p q =>
    if q = 0 then .error .badRational
    else if q = 1 ∨ p.natAbs.gcd q ≠ 1 then .error .notReduced
    else .ok (mkRat p q)
  | _ => .error .badRational

def boolean : Raw → Read Bool
  | .bool b => .ok b
  | _ => .error .badBoolean

def regime : Raw → Read Regime
  | .text "decays" => .ok .decays
  | .text "keeps" => .ok .keeps
  | .text "grows" => .ok .grows
  | _ => .error .unknownWord

/-- Read all items, from the first to the last. -/
def each {α : Type} (item : Raw → Read α) : List Raw → Read (List α)
  | [] => .ok []
  | x :: l => do
    let a ← item x
    let r ← each item l
    return a :: r

/-- A list with at most 40 items. -/
def listing {α : Type} (item : Raw → Read α) : Raw → Read (List α)
  | .list l => if 40 < l.length then .error .tooLarge else each item l
  | _ => .error .badShape

def table : Raw → Read (List (List Rat)) := listing (listing rational)

/-- Go on only if `b` holds. -/
def shape (b : Bool) : Read Unit := if b then .ok () else .error .badShape

/-- The table as a matrix. Entries outside the table do not occur in tables of the right shape. -/
def matrix (m n : Nat) (t : List (List Rat)) : Mat m n := fun i j => (t.getD i.val []).getD j.val 0

/-- A matrix of a known shape. -/
def fit (m n : Nat) (x : Raw) : Read (Mat m n) := do
  let t ← x.table
  shape (t.length == m && t.all fun r => r.length == n)
  return matrix m n t

/-- A square matrix with at least one row. -/
def square (x : Raw) : Read (Σ n, Mat n n) := do
  let t ← x.table
  shape (0 < t.length && t.all fun r => r.length == t.length)
  return ⟨t.length, matrix _ _ t⟩

/-- A matrix with `n` rows and at least one column. -/
def wide (n : Nat) (x : Raw) : Read (Σ m, Mat n m) := do
  let t ← x.table
  let m := (t.headD []).length
  shape (t.length == n && 0 < m && t.all fun r => r.length == m)
  return ⟨m, matrix _ _ t⟩

/-- A matrix with `n` columns and at least one row. -/
def tall (n : Nat) (x : Raw) : Read (Σ p, Mat p n) := do
  let t ← x.table
  shape (0 < t.length && t.all fun r => r.length == n)
  return ⟨t.length, matrix _ _ t⟩

/-- A vector of a known length. -/
def vector (n : Nat) (x : Raw) : Read (Vec n) := do
  let l ← x.listing rational
  shape (l.length == n)
  return fun i => l.getD i.val 0

/-- A nonempty list of square matrices of a known size. -/
def family (n : Nat) (x : Raw) : Read (List (Mat n n)) := do
  let l ← x.listing (fit n n)
  shape (0 < l.length)
  return l

/-- A list with a known length, as a function. -/
def member {n : Nat} (l : List (Mat n n)) (i : Fin l.length) : Mat n n := l.get i

/-- A complex number, written `[re, im]`. -/
def complex (x : Raw) : Read (Cx Rat) := do
  let l ← x.listing rational
  shape (l.length == 2)
  return ⟨l.getD 0 0, l.getD 1 0⟩

/-- A linear block, written `[a, b, c, d]`. -/
def numbers (x : Raw) : Read Numbers := do
  let l ← x.listing rational
  shape (l.length == 4)
  return ⟨l.getD 0 0, l.getD 1 0, l.getD 2 0, l.getD 3 0⟩

/-- A pair of state and estimate, written `[x, z]`. -/
def state (n : Nat) (x : Raw) : Read (Vec n × Vec n) := do
  let l ← x.listing (vector n)
  match l with
  | [a, b] => return (a, b)
  | _ => .error .badShape

/-! ### Certificates -/

/-- The fields of a certificate. -/
abbrev Fields := List (String × Raw)

def field (c : Fields) (name : String) : Raw := (c.lookup name).getD .null

def readReach (c : Fields) : Read Certificate := do
  let ⟨n, A⟩ ← (field c "A").square
  let ⟨m, B⟩ ← (field c "B").wide n
  let inverse ← (field c "inverse").fit (n * m) n
  return .reach ⟨A, B, inverse⟩

def readUntouched (c : Fields) : Read Certificate := do
  let ⟨n, A⟩ ← (field c "A").square
  let ⟨_, B⟩ ← (field c "B").wide n
  let v ← (field c "vector").vector n
  let factor ← (field c "factor").rational
  return .untouched ⟨A, B, v, factor⟩

def readCancelled (c : Fields) : Read Certificate := do
  let ⟨n, A⟩ ← (field c "A").square
  let ⟨m, B⟩ ← (field c "B").wide n
  let ⟨p, C⟩ ← (field c "C").tall n
  let ⟨r, reduction⟩ ← (field c "reduction").tall n
  let smallA ← (field c "smallA").fit r r
  let smallB ← (field c "smallB").fit r m
  let smallC ← (field c "smallC").fit p r
  let form ← (field c "form").fit r r
  let rate ← (field c "rate").rational
  let mode ← (field c "mode").vector n
  let factor ← (field c "factor").rational
  return .cancelled ⟨A, B, C, reduction, smallA, smallB, smallC, form, rate, mode, factor⟩

def readEnergy (c : Fields) : Read Certificate := do
  let ⟨n, A⟩ ← (field c "A").square
  let ⟨_, B⟩ ← (field c "B").wide n
  let steps ← (field c "steps").natural
  let start ← (field c "start").vector n
  let target ← (field c "target").vector n
  let multiplier ← (field c "multiplier").vector n
  let energy ← (field c "energy").rational
  return .energy ⟨A, B, steps, start, target, multiplier, energy⟩

def readStein (c : Fields) : Read Certificate := do
  let ⟨n, A⟩ ← (field c "A").square
  let form ← (field c "form").fit n n
  let loss ← (field c "loss").fit n n
  let rate ← (field c "rate").rational
  return .stein ⟨A, form, loss, rate⟩

def readSchur (c : Fields) : Read Certificate := do
  let A ← (field c "A").fit 2 2
  let stable ← (field c "stable").boolean
  return .schur ⟨A, stable⟩

def readHurwitz (c : Fields) : Read Certificate := do
  let A ← (field c "A").fit 2 2
  let stable ← (field c "stable").boolean
  return .hurwitz ⟨A, stable⟩

def readCayley (c : Fields) : Read Certificate := do
  let ⟨n, A⟩ ← (field c "A").square
  let form ← (field c "form").fit n n
  let loss ← (field c "loss").fit n n
  let length ← (field c "length").rational
  let step ← (field c "step").fit n n
  return .cayley ⟨A, form, loss, length, step⟩

def readEuler (c : Fields) : Read Certificate := do
  let decay ← (field c "decay").rational
  let turn ← (field c "turn").rational
  let length ← (field c "length").rational
  let regime ← (field c "regime").regime
  return .euler ⟨decay, turn, length, regime⟩

def readSwitching (c : Fields) : Read Certificate := do
  let ⟨n, first⟩ ← (field c "first").square
  let second ← (field c "second").fit n n
  let firstForm ← (field c "firstForm").fit n n
  let secondForm ← (field c "secondForm").fit n n
  let v ← (field c "vector").vector n
  let factor ← (field c "factor").rational
  return .switching ⟨first, second, firstForm, secondForm, v, factor⟩

def readCommon (c : Fields) : Read Certificate := do
  let ⟨n, form⟩ ← (field c "form").square
  let modes ← (field c "modes").family n
  let rate ← (field c "rate").rational
  return .common ⟨form, member modes, rate⟩

def readDwell (c : Fields) : Read Certificate := do
  let size ← (field c "size").natural
  shape (0 < size)
  let modes ← (field c "modes").family size
  let forms ← (field c "forms").family size
  if h : modes.length = forms.length then
    let rate ← (field c "rate").rational
    let jump ← (field c "jump").rational
    let stay ← (field c "stay").natural
    return .dwell ⟨member modes, fun i => member forms ⟨i.val, h ▸ i.isLt⟩, rate, jump, stay⟩
  else .error .badShape

def readTradeoff (c : Fields) : Read Certificate := do
  let loop ← (field c "loop").complex
  let sensitivity ← (field c "sensitivity").complex
  let complement ← (field c "complement").complex
  let first ← (field c "first").rational
  let second ← (field c "second").rational
  return .tradeoff ⟨loop, sensitivity, complement, first, second⟩

def readWaterbed (c : Fields) : Read Certificate := do
  let samples ← (field c "samples").listing rational
  let band ← (field c "band").listing natural
  let level ← (field c "level").rational
  let peakAt ← (field c "peakAt").natural
  let peakSquare ← (field c "peakSquare").rational
  let forced ← (field c "forced").rational
  return .waterbed ⟨samples, band, level, peakAt, peakSquare, forced⟩

def readUndershoot (c : Fields) : Read Certificate := do
  let ⟨n, A⟩ ← (field c "A").square
  let input ← (field c "input").vector n
  let output ← (field c "output").vector n
  let direct ← (field c "direct").rational
  let form ← (field c "form").fit n n
  let zero ← (field c "zero").rational
  let zeroState ← (field c "zeroState").vector n
  let steady ← (field c "steady").vector n
  let time ← (field c "time").natural
  return .undershoot ⟨A, input, output, direct, form, zero, zeroState, steady, time⟩

def readFirstMove (c : Fields) : Read Certificate := do
  let gain ← (field c "gain").rational
  let zeros ← (field c "zeros").listing rational
  let wrongWay ← (field c "wrongWay").boolean
  return .firstMove ⟨gain, zeros, wrongWay⟩

def readDelay (c : Fields) : Read Certificate := do
  let plant ← (field c "plant").rational
  let gain ← (field c "gain").rational
  let delay ← (field c "delay").natural
  let stable ← (field c "stable").boolean
  return .delay ⟨plant, gain, delay, stable⟩

def readSmallGain (c : Fields) : Read Certificate := do
  let first ← (field c "first").numbers
  let second ← (field c "second").numbers
  let firstStorage ← (field c "firstStorage").rational
  let secondStorage ← (field c "secondStorage").rational
  let firstGain ← (field c "firstGain").rational
  let secondGain ← (field c "secondGain").rational
  return .smallGain ⟨first, second, firstStorage, secondStorage, firstGain, secondGain⟩

def readPassive (c : Fields) : Read Certificate := do
  let first ← (field c "first").numbers
  let second ← (field c "second").numbers
  let firstStorage ← (field c "firstStorage").rational
  let secondStorage ← (field c "secondStorage").rational
  let loss ← (field c "loss").rational
  return .passive ⟨first, second, firstStorage, secondStorage, loss⟩

/-- The part that observer and saturation certificates share. -/
def readLoop (c : Fields) : Read (Σ n m p, ObserverCert n m p) := do
  let ⟨n, A⟩ ← (field c "A").square
  let ⟨m, B⟩ ← (field c "B").wide n
  let ⟨p, C⟩ ← (field c "C").tall n
  let K ← (field c "K").fit m n
  let L ← (field c "L").fit n p
  let controllerForm ← (field c "controllerForm").fit n n
  let observerForm ← (field c "observerForm").fit n n
  return ⟨n, m, p, A, B, C, K, L, controllerForm, observerForm⟩

def readObserver (c : Fields) : Read Certificate := do
  let ⟨_, _, _, loop⟩ ← readLoop c
  return .observer loop

def readSaturation (c : Fields) : Read Certificate := do
  let ⟨n, _, _, loop⟩ ← readLoop c
  let limit ← (field c "limit").rational
  let cycle ← (field c "cycle").listing (state n)
  match cycle with
  | [] => .error .badShape
  | start :: others => return .saturation { loop with limit, start, others }

def readRunaway (c : Fields) : Read Certificate := do
  let plant ← (field c "plant").rational
  let limit ← (field c "limit").rational
  let start ← (field c "start").rational
  return .runaway ⟨plant, limit, start⟩

/-- The kinds, with their fields and readers. -/
def kinds : List (String × List String × (Fields → Read Certificate)) := [
  ("reach", ["A", "B", "inverse"], readReach),
  ("untouched", ["A", "B", "vector", "factor"], readUntouched),
  ("cancelled", ["A", "B", "C", "reduction", "smallA", "smallB", "smallC", "form", "rate", "mode", "factor"],
    readCancelled),
  ("energy", ["A", "B", "steps", "start", "target", "multiplier", "energy"], readEnergy),
  ("stein", ["A", "form", "loss", "rate"], readStein),
  ("schur", ["A", "stable"], readSchur),
  ("hurwitz", ["A", "stable"], readHurwitz),
  ("cayley", ["A", "form", "loss", "length", "step"], readCayley),
  ("euler", ["decay", "turn", "length", "regime"], readEuler),
  ("switching", ["first", "second", "firstForm", "secondForm", "vector", "factor"], readSwitching),
  ("common", ["form", "modes", "rate"], readCommon),
  ("dwell", ["size", "modes", "forms", "rate", "jump", "stay"], readDwell),
  ("tradeoff", ["loop", "sensitivity", "complement", "first", "second"], readTradeoff),
  ("waterbed", ["samples", "band", "level", "peakAt", "peakSquare", "forced"], readWaterbed),
  ("undershoot", ["A", "input", "output", "direct", "form", "zero", "zeroState", "steady", "time"], readUndershoot),
  ("firstMove", ["gain", "zeros", "wrongWay"], readFirstMove),
  ("delay", ["plant", "gain", "delay", "stable"], readDelay),
  ("smallGain", ["first", "second", "firstStorage", "secondStorage", "firstGain", "secondGain"], readSmallGain),
  ("passive", ["first", "second", "firstStorage", "secondStorage", "loss"], readPassive),
  ("observer", ["A", "B", "C", "K", "L", "controllerForm", "observerForm"], readObserver),
  ("saturation", ["A", "B", "C", "K", "L", "controllerForm", "observerForm", "limit", "cycle"], readSaturation),
  ("runaway", ["plant", "limit", "start"], readRunaway)]

/-- Turn raw data into a certificate, or say why not. -/
def certificate : Raw → Read Certificate
  | .obj c =>
    match c.lookup "kind" with
    | some (.text kind) => match kinds.lookup kind with
      | some (fields, read) =>
        if !fields.all fun f => (c.lookup f).isSome then .error .missingField
        else if !c.all fun f => f.1 == "kind" || fields.contains f.1 then .error .unknownField
        else read c
      | none => .error .unknownKind
    | _ => .error .unknownKind
  | _ => .error .notObject

/-- The answer of the checker. -/
def verdict (x : Raw) : Verdict :=
  match x.problem with
  | some why => .refused why
  | none => match x.certificate with
    | .error why => .refused why
    | .ok c => match c.faults with
      | [] => .accepted
      | tags => .rejected tags

/-- **From raw input to claim.** Whatever is accepted is a certificate whose claim holds. -/
theorem accepted_claim {x : Raw} (h : x.verdict = .accepted) : ∃ c, x.certificate = .ok c ∧ c.Claim := by
  unfold verdict at h
  split at h
  · cases h
  · split at h
    · cases h
    · rename_i c hc
      split at h
      · rename_i hf; exact ⟨c, hc, Certificate.sound hf⟩
      · cases h

/-- A rejected input could be read, and the answer is its list of faults, which is not empty. -/
theorem rejected_faults {x : Raw} {tags : List Tag} (h : x.verdict = .rejected tags) :
    tags ≠ [] ∧ ∃ c, x.certificate = .ok c ∧ c.faults = tags := by
  unfold verdict at h
  split at h
  · cases h
  · split at h
    · cases h
    · rename_i c hc
      split at h
      · cases h
      · rename_i hne
        injection h with h
        exact ⟨fun e => hne (h.trans e), c, hc, h⟩

end Raw

end ControlWaterbed
