import Transfer.Source.Checker
/-
Certificates as they arrive: untyped data with the content of a JSON text. `verdict` reads such data and
answers accepted, rejected or refused, with the same reasons and in the same order as the Python checker.
An accepted input proves its claim.
-/
namespace MechanismConsensus

/-- The content of a JSON value. A string of the form "p/q" is kept as two numbers, all other strings as text.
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

/-- Short form for a list of integers. -/
def Raw.ints (l : List Int) : Raw := .list (l.map .int)

/-- Why an input is refused. -/
inductive Reason where
  | floatNumber | duplicateKey | notObject | unknownKind | missingField | unknownField
  | badShape | badIndex | badNatural | badRational | notReduced | badBoolean | unknownWord | tooLarge
  deriving DecidableEq, Repr

inductive Verdict where
  | accepted
  | rejected (tags : List Tag)
  | refused (why : Reason)
  deriving DecidableEq, Repr

abbrev Read := Except Reason

/-! ## Problems of the text -/

/-- Number of decimal digits, counted up to `fuel + 1`. -/
def digits : Nat → Nat → Nat
  | 0, _ => 1
  | fuel + 1, n => if n < 10 then 1 else digits fuel (n / 10) + 1

/-- Characters needed to write an integer, counted up to about 2000. -/
def width (z : Int) : Nat := digits 2000 z.natAbs + if z < 0 then 1 else 0

mutual
/-- The first number that is too long or not an integer, or the first object with a repeated key. -/
def Raw.problem : Raw → Option Reason
  | .int z => if 1000 < width z then some .tooLarge else none
  | .decimal => some .floatNumber
  | .list l => Raw.problems l
  | .obj l => (Raw.fieldProblems l).or (if (l.map Prod.fst).Nodup then none else some .duplicateKey)
  | _ => none
def Raw.problems : List Raw → Option Reason
  | [] => none
  | x :: l => x.problem.or (Raw.problems l)
def Raw.fieldProblems : List (String × Raw) → Option Reason
  | [] => none
  | (_, x) :: l => x.problem.or (Raw.fieldProblems l)
end

/-! ## Values -/

namespace Raw

def natural : Raw → Read Nat
  | .int z => if z < 0 then .error .badNatural else if 1000000 < z then .error .tooLarge else .ok z.toNat
  | _ => .error .badNatural

/-- An integer, or a fraction in lowest terms that is not an integer. -/
def rational : Raw → Read Rat
  | .int z => .ok z
  | .frac p q =>
    if 2000 < width p + 1 + digits 2000 q then .error .tooLarge
    else if q = 0 then .error .badRational
    else if q = 1 ∨ p.natAbs.gcd q ≠ 1 then .error .notReduced
    else .ok (mkRat p q)
  | .text s => .error (if 2000 < s.length then .tooLarge else .badRational)
  | _ => .error .badRational

def boolean : Raw → Read Bool
  | .bool b => .ok b
  | _ => .error .badBoolean

/-- One of the words in the table. -/
def word {α : Type} (table : List (String × α)) : Raw → Read α
  | .text s => match table.lookup s with
    | some a => .ok a
    | none => .error .unknownWord
  | _ => .error .unknownWord

def optional {α : Type} (item : Raw → Read α) : Raw → Read (Option α)
  | .null => .ok none
  | x => some <$> item x

def listing {α : Type} (item : Raw → Read α) (limit : Nat := 64) : Raw → Read (List α)
  | .list l => if limit < l.length then .error .tooLarge else l.mapM item
  | _ => .error .badShape

def naturals : Raw → Read (List Nat) := listing natural
def row : Raw → Read (List Rat) := listing rational
def table : Raw → Read (List (List Rat)) := listing row
def mates : Raw → Read (List (Option Nat)) := listing (optional natural)

end Raw

/-- Go on only if `b` holds. -/
def shape (b : Bool) : Read Unit := if b then .ok () else .error .badShape

def index (m i : Nat) : Read (Fin m) := if h : i < m then .ok ⟨i, h⟩ else .error .badIndex

def indices (m : Nat) (l : List Nat) : Read (List (Fin m)) := l.mapM (index m)

def indexOption (m : Nat) : Option Nat → Read (Option (Fin m))
  | none => .ok none
  | some i => some <$> index m i

/-- A list as a vector of its own length. -/
def vec {α : Type} (l : List α) : Vector α l.length := ⟨l.toArray, List.size_toArray⟩

/-- A list as a vector of a given length. -/
def sized {α : Type} (n : Nat) (l : List α) : Read (Vector α n) :=
  if h : l.length = n then .ok ⟨l.toArray, by simp [h]⟩ else .error .badShape

/-! ## Certificates of all kinds -/

inductive Certificate where
  | cycle {n m : Nat} (c : CycleCert n m)
  | peaked {n m : Nat} (c : PeakedCert n m)
  | manipulation {n m : Nat} (c : ManipulationCert n m)
  | reversal {n m : Nat} (c : ReversalCert n m)
  | tally (c : TallyCert)
  | clarke {n k : Nat} (c : ClarkeCert n k)
  | rebate {n k : Nat} (c : RebateCert n k)
  | collusion {n k : Nat} (c : CollusionCert n k)
  | unbalanced {p q k : Nat} (c : UnbalancedCert p q k)
  | settled {p q k : Nat} (c : SettledCert p q k)
  | trade (c : TradeCert)
  | acceptance {m n : Nat} (c : AcceptanceCert m n)
  | blocked {m n : Nat} (c : BlockedCert m n)
  | lattice {m n : Nat} (c : LatticeCert m n)
  | receiver {m n : Nat} (c : ReceiverCert m n)
  | unique {m n : Nat} (c : UniqueCert m n)
  | quorum (c : QuorumCert)
  | crashQuorum (c : CrashQuorumCert)
  | split {n : Nat} (c : SplitCert n)
  | partition {n : Nat} (c : PartitionCert n)
  | attack {n : Nat} (c : AttackCert n)
  | wall (c : WallCert)

namespace Certificate

def faults : Certificate → List Tag
  | cycle c => c.faults | peaked c => c.faults | manipulation c => c.faults | reversal c => c.faults
  | tally c => c.faults | clarke c => c.faults | rebate c => c.faults | collusion c => c.faults
  | unbalanced c => c.faults | settled c => c.faults | trade c => c.faults | acceptance c => c.faults
  | blocked c => c.faults | lattice c => c.faults | receiver c => c.faults | unique c => c.faults
  | quorum c => c.faults | crashQuorum c => c.faults | split c => c.faults | partition c => c.faults
  | attack c => c.faults | wall c => c.faults

/-- What the certificate claims; see the structure `Claim` of each kind. -/
def Claim : Certificate → Prop
  | cycle c => c.Claim | peaked c => c.Claim | manipulation c => c.Claim | reversal c => c.Claim
  | tally c => c.Claim | clarke c => c.Claim | rebate c => c.Claim | collusion c => c.Claim
  | unbalanced c => c.Claim | settled c => c.Claim | trade c => c.Claim | acceptance c => c.Claim
  | blocked c => c.Claim | lattice c => c.Claim | receiver c => c.Claim | unique c => c.Claim
  | quorum c => c.Claim | crashQuorum c => c.Claim | split c => c.Claim | partition c => c.Claim
  | attack c => c.Claim | wall c => c.Claim

/-- A certificate of any kind without faults proves its claim. -/
theorem sound : ∀ {c : Certificate}, c.faults = [] → c.Claim
  | cycle c, h => c.sound h | peaked c, h => c.sound h | manipulation c, h => c.sound h
  | reversal c, h => c.sound h | tally c, h => c.sound h | clarke c, h => c.sound h
  | rebate c, h => c.sound h | collusion c, h => c.sound h | unbalanced c, h => c.sound h
  | settled c, h => c.sound h | trade c, h => c.sound h | acceptance c, h => c.sound h
  | blocked c, h => c.sound h | lattice c, h => c.sound h | receiver c, h => c.sound h
  | unique c, h => c.sound h | quorum c, h => c.sound h | crashQuorum c, h => c.sound h
  | split c, h => c.sound h | partition c, h => c.sound h | attack c, h => c.sound h
  | wall c, h => c.sound h

end Certificate

/-! ## Reading each kind

Fields are read in the order in which they are listed. Then lengths and indices are compared. -/

namespace Raw

/-- The fields of an object. All of them are present when this is called. -/
abbrev Fields := List (String × Raw)

def get {α : Type} (c : Fields) (name : String) (item : Raw → Read α) : Read α :=
  match c.lookup name with
  | some x => item x
  | none => .error .missingField

def votes : List (String × Vote) := [("favor", .favor), ("against", .against), ("abstain", .abstain)]
def rules : List (String × Rule) := [("plurality", .plurality), ("borda", .borda), ("runoff", .runoff)]

def readCycle (c : Fields) : Read Certificate := do
  let m ← get c "alternatives" natural
  let ballots ← get c "ballots" (listing naturals)
  let ring ← get c "cycle" naturals
  let ballots ← ballots.mapM (indices m)
  return .cycle ⟨vec ballots, ← indices m ring⟩

def readPeaked (c : Fields) : Read Certificate := do
  let m ← get c "alternatives" natural
  let ballots ← get c "ballots" (listing naturals)
  let peaks ← get c "peaks" naturals
  let winner ← get c "winner" natural
  let ballots ← ballots.mapM (indices m)
  let peaks ← indices m peaks
  let winner ← index m winner
  return .peaked ⟨vec ballots, ← sized _ peaks, winner⟩

def readManipulation (c : Fields) : Read Certificate := do
  let m ← get c "alternatives" natural
  let rule ← get c "rule" (word rules)
  let ballots ← get c "ballots" (listing naturals)
  let group ← get c "group" naturals
  let truth ← get c "truth" naturals
  let lie ← get c "lie" naturals
  let honest ← get c "honest" natural
  let gained ← get c "gained" natural
  let ballots ← ballots.mapM (indices m)
  return .manipulation ⟨rule, vec ballots, ← indices _ group, ← indices m truth, ← indices m lie,
    ← index m honest, ← index m gained⟩

def readReversal (c : Fields) : Read Certificate := do
  let m ← get c "alternatives" natural
  let before ← get c "before" (listing naturals)
  let after ← get c "after" (listing naturals)
  let a ← get c "a" natural
  let b ← get c "b" natural
  let before ← before.mapM (indices m)
  let after ← after.mapM (indices m)
  let a ← index m a
  let b ← index m b
  return .reversal ⟨vec before, ← sized _ after, a, b⟩

def readTally (c : Fields) : Read Certificate := do
  let ballots ← get c "votes" (listing (word votes) 1000)
  let favor ← get c "favor" natural
  let against ← get c "against" natural
  return .tally ⟨ballots, favor, against, ← get c "result" (word votes)⟩

/-- The number of outcomes minus one: the first agent must exist and value something. -/
def outcomes (values : List (List Rat)) : Read Nat :=
  match values with
  | (_ :: rest) :: _ => .ok rest.length
  | _ => .error .badShape

def readClarke (c : Fields) : Read Certificate := do
  let values ← get c "values" table
  let pick ← get c "pick" natural
  let payments ← get c "payments" row
  let surplus ← get c "surplus" rational
  let k ← outcomes values
  let values ← values.mapM (sized (k + 1))
  let payments ← sized values.length payments
  return .clarke ⟨vec values, ← index (k + 1) pick, payments, surplus⟩

def readRebate (c : Fields) : Read Certificate := do
  let values ← get c "values" table
  let shares ← get c "shares" row
  let agent ← get c "agent" natural
  let lie ← get c "lie" row
  let honest ← get c "honest" natural
  let after ← get c "after" natural
  let gain ← get c "gain" rational
  let k ← outcomes values
  let values ← values.mapM (sized (k + 1))
  let lie ← sized (k + 1) lie
  let shares ← sized values.length shares
  return .rebate ⟨vec values, shares, ← index _ agent, lie, ← index _ honest, ← index _ after, gain⟩

def readCollusion (c : Fields) : Read Certificate := do
  let values ← get c "values" table
  let reports ← get c "reports" table
  let honest ← get c "honest" natural
  let after ← get c "after" natural
  let k ← outcomes values
  let values ← values.mapM (sized (k + 1))
  let reports ← reports.mapM (sized (k + 1))
  let reports ← sized values.length reports
  return .collusion ⟨vec values, reports, ← index _ honest, ← index _ after⟩

/-- A weight, the name of a condition and its types. -/
def weighted : Raw → Read (Rat × String × List Nat)
  | .list (w :: name :: at_) => do
    let (name, arity) ← word [("first", ("first", 3)), ("second", ("second", 3)),
      ("firstIn", ("firstIn", 2)), ("secondIn", ("secondIn", 2))] name
    shape (at_.length == arity)
    return (← rational w, name, ← at_.mapM natural)
  | _ => .error .badShape

def step (p q : Nat) : Rat × String × List Nat → Read (Rat × Domain.Step p q)
  | (w, "first", [x, x', y]) => return (w, .first (← index p x) (← index p x') (← index q y))
  | (w, "second", [x, y, y']) => return (w, .second (← index p x) (← index q y) (← index q y'))
  | (w, "firstIn", [x, y]) => return (w, .firstIn (← index p x) (← index q y))
  | (w, "secondIn", [x, y]) => return (w, .secondIn (← index p x) (← index q y))
  | _ => .error .badShape

/-- Values of both agents and the outcome for every pair of types, for `p` and `q` types and `k` outcomes. -/
def types (first second : List (List Rat)) (pick : List (List Nat)) :
    Read ((p q k : Nat) × Vector (Row k) p × Vector (Row k) q × Vector (Vector (Fin k) q) p) := do
  let p := first.length
  let q := second.length
  shape (0 < p && 0 < q)
  let k := (first.headD []).length
  let first ← first.mapM (sized k)
  let second ← second.mapM (sized k)
  shape (pick.length == p && pick.all fun r => r.length == q)
  let pick ← pick.mapM (indices k)
  return ⟨p, q, k, ← sized p first, ← sized q second, ← sized p (← pick.mapM (sized q))⟩

def readUnbalanced (c : Fields) : Read Certificate := do
  let first ← get c "first" table
  let second ← get c "second" table
  let pick ← get c "pick" (listing naturals)
  let weights ← get c "weights" (listing weighted 1000)
  let ⟨p, q, _, first, second, pick⟩ ← types first second pick
  return .unbalanced ⟨first, second, pick, ← weights.mapM (step p q)⟩

def readSettled (c : Fields) : Read Certificate := do
  let first ← get c "first" table
  let second ← get c "second" table
  let pick ← get c "pick" (listing naturals)
  let transfers ← get c "transfers" table
  let ⟨p, q, _, first, second, pick⟩ ← types first second pick
  return .settled ⟨first, second, pick, ← sized p (← transfers.mapM (sized q))⟩

def readTrade (c : Fields) : Read Certificate := do
  return .trade ⟨← get c "valueLow" rational, ← get c "valueHigh" rational, ← get c "costLow" rational,
    ← get c "costHigh" rational, ← get c "deficit" rational⟩

/-- The lists of both sides. -/
def lists (left right : List (List Nat)) : Read ((m n : Nat) × Lists m n) := do
  let l ← left.mapM (indices right.length)
  let r ← right.mapM (indices left.length)
  return ⟨left.length, right.length, ← sized _ l, ← sized _ r⟩

/-- One partner or none for each proposer. -/
def partners (m n : Nat) (l : List (Option Nat)) : Read (Vector (Option (Fin n)) m) := do
  shape (l.length == m)
  sized m (← l.mapM (indexOption n))

def readAcceptance (c : Fields) : Read Certificate := do
  let left ← get c "left" (listing naturals)
  let right ← get c "right" (listing naturals)
  let rounds ← get c "rounds" natural
  let found ← get c "partners" mates
  let ⟨_, _, l⟩ ← lists left right
  return .acceptance ⟨l, rounds, ← partners _ _ found⟩

def readBlocked (c : Fields) : Read Certificate := do
  let left ← get c "left" (listing naturals)
  let right ← get c "right" (listing naturals)
  let found ← get c "partners" mates
  let proposer ← get c "proposer" natural
  let receiver ← get c "receiver" natural
  let ⟨_, _, l⟩ ← lists left right
  return .blocked ⟨l, ← partners _ _ found, ← index _ proposer, ← index _ receiver⟩

def readLattice (c : Fields) : Read Certificate := do
  let left ← get c "left" (listing naturals)
  let right ← get c "right" (listing naturals)
  let one ← get c "one" mates
  let two ← get c "two" mates
  let join ← get c "join" mates
  let meet ← get c "meet" mates
  let ⟨_, _, l⟩ ← lists left right
  return .lattice ⟨l, ← partners _ _ one, ← partners _ _ two, ← partners _ _ join, ← partners _ _ meet⟩

def readReceiver (c : Fields) : Read Certificate := do
  let left ← get c "left" (listing naturals)
  let right ← get c "right" (listing naturals)
  let receiver ← get c "receiver" natural
  let lie ← get c "lie" naturals
  let honest ← get c "honest" (optional natural)
  let gained ← get c "gained" (optional natural)
  let ⟨_, _, l⟩ ← lists left right
  return .receiver ⟨l, ← index _ receiver, ← indices _ lie, ← indexOption _ honest, ← indexOption _ gained⟩

def readUnique (c : Fields) : Read Certificate := do
  let left ← get c "left" (listing naturals)
  let right ← get c "right" (listing naturals)
  let found ← get c "partners" mates
  let ⟨_, _, l⟩ ← lists left right
  return .unique ⟨l, ← partners _ _ found⟩

def readQuorum (c : Fields) : Read Certificate := do
  return .quorum ⟨← get c "nodes" natural, ← get c "faulty" natural, ← get c "quorum" natural,
    ← get c "shared" natural, ← get c "honestShared" natural⟩

def readCrashQuorum (c : Fields) : Read Certificate := do
  return .crashQuorum ⟨← get c "nodes" natural, ← get c "faulty" natural, ← get c "quorum" natural,
    ← get c "shared" natural, ← get c "survivesLies" boolean⟩

def readSplit (c : Fields) : Read Certificate := do
  let nodes ← get c "nodes" natural
  let faulty ← get c "faulty" natural
  let quorum ← get c "quorum" natural
  let first ← get c "first" naturals
  let second ← get c "second" naturals
  let liars ← get c "liars" naturals
  return .split (n := nodes) ⟨faulty, quorum, ← indices _ first, ← indices _ second, ← indices _ liars⟩

def readPartition (c : Fields) : Read Certificate := do
  let faulty ← get c "faulty" natural
  let blocks ← get c "blocks" naturals
  return .partition ⟨faulty, vec (← indices 3 blocks)⟩

def readAttack (c : Fields) : Read Certificate := do
  let faulty ← get c "faulty" natural
  let liars ← get c "liars" naturals
  let inputs ← get c "inputs" (listing boolean)
  let messages ← get c "messages" (listing (listing (listing (optional boolean))))
  let high ← get c "one" natural
  let low ← get c "zero" natural
  if 8 < faulty then throw .tooLarge
  let messages ← messages.mapM fun said => do sized inputs.length (← said.mapM (sized inputs.length))
  return .attack ⟨faulty, ← indices _ liars, vec inputs, messages, ← index _ high, ← index _ low⟩

def readWall (c : Fields) : Read Certificate := do
  return .wall ⟨← get c "nodes" natural, ← get c "faulty" natural, ← get c "lies" boolean,
    ← get c "sameToAll" boolean, ← get c "crashes" boolean⟩

/-- Every kind with its fields. -/
def kinds : List (String × List String × (Fields → Read Certificate)) := [
  ("cycle", ["alternatives", "ballots", "cycle"], readCycle),
  ("peaked", ["alternatives", "ballots", "peaks", "winner"], readPeaked),
  ("manipulation", ["alternatives", "rule", "ballots", "group", "truth", "lie", "honest", "gained"],
    readManipulation),
  ("reversal", ["alternatives", "before", "after", "a", "b"], readReversal),
  ("tally", ["votes", "favor", "against", "result"], readTally),
  ("clarke", ["values", "pick", "payments", "surplus"], readClarke),
  ("rebate", ["values", "shares", "agent", "lie", "honest", "after", "gain"], readRebate),
  ("collusion", ["values", "reports", "honest", "after"], readCollusion),
  ("unbalanced", ["first", "second", "pick", "weights"], readUnbalanced),
  ("settled", ["first", "second", "pick", "transfers"], readSettled),
  ("trade", ["valueLow", "valueHigh", "costLow", "costHigh", "deficit"], readTrade),
  ("acceptance", ["left", "right", "rounds", "partners"], readAcceptance),
  ("blocked", ["left", "right", "partners", "proposer", "receiver"], readBlocked),
  ("lattice", ["left", "right", "one", "two", "join", "meet"], readLattice),
  ("receiver", ["left", "right", "receiver", "lie", "honest", "gained"], readReceiver),
  ("unique", ["left", "right", "partners"], readUnique),
  ("quorum", ["nodes", "faulty", "quorum", "shared", "honestShared"], readQuorum),
  ("crashQuorum", ["nodes", "faulty", "quorum", "shared", "survivesLies"], readCrashQuorum),
  ("split", ["nodes", "faulty", "quorum", "first", "second", "liars"], readSplit),
  ("partition", ["faulty", "blocks"], readPartition),
  ("attack", ["faulty", "liars", "inputs", "messages", "one", "zero"], readAttack),
  ("wall", ["nodes", "faulty", "lies", "sameToAll", "crashes"], readWall)]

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

/-- **Soundness from raw input to claim**: whatever is accepted is a certificate whose claim holds. -/
theorem accepted_claim {x : Raw} (h : x.verdict = .accepted) : ∃ c, x.certificate = .ok c ∧ c.Claim := by
  unfold verdict at h
  split at h
  · cases h
  · split at h
    · cases h
    · rename_i c hc
      split at h
      · rename_i hf
        exact ⟨c, hc, Certificate.sound hf⟩
      · cases h

/-- A rejected input could be read, and the answer lists its faults, at least one. -/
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
end MechanismConsensus
