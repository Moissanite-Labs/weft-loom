import Transfer.Source.Reader
/- Written by verify_mechanism_consensus.py from certificates.json. The kernel recomputes every verdict from the raw data. -/
namespace MechanismConsensus.Suite
open Raw

/-! ### Genuine certificates -/

def quorum_four : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 4), ("faulty", .int 1), ("quorum", .int 3), ("shared", .int 2),
    ("honestShared", .int 1)]
theorem quorum_four_verdict : quorum_four.verdict = .accepted := by decide +kernel

def quorum_five : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 5), ("faulty", .int 1), ("quorum", .int 4), ("shared", .int 3),
    ("honestShared", .int 2)]
theorem quorum_five_verdict : quorum_five.verdict = .accepted := by decide +kernel

def quorum_seven : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 7), ("faulty", .int 2), ("quorum", .int 5), ("shared", .int 3),
    ("honestShared", .int 1)]
theorem quorum_seven_verdict : quorum_seven.verdict = .accepted := by decide +kernel

def quorum_hundred : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 100), ("faulty", .int 33), ("quorum", .int 67), ("shared", .int
    34), ("honestShared", .int 1)]
theorem quorum_hundred_verdict : quorum_hundred.verdict = .accepted := by decide +kernel

def crash_quorum_three : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 2), ("shared", .int
    1), ("survivesLies", .bool false)]
theorem crash_quorum_three_verdict : crash_quorum_three.verdict = .accepted := by decide +kernel

def crash_quorum_four : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 4), ("faulty", .int 1), ("quorum", .int 3), ("shared", .int
    2), ("survivesLies", .bool true)]
theorem crash_quorum_four_verdict : crash_quorum_four.verdict = .accepted := by decide +kernel

def crash_quorum_five : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 5), ("faulty", .int 2), ("quorum", .int 3), ("shared", .int
    1), ("survivesLies", .bool false)]
theorem crash_quorum_five_verdict : crash_quorum_five.verdict = .accepted := by decide +kernel

def split_three : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 2), ("first", ints [0, 2]),
    ("second", ints [1, 2]), ("liars", ints [2])]
theorem split_three_verdict : split_three.verdict = .accepted := by decide +kernel

def split_six : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 6), ("faulty", .int 2), ("quorum", .int 4), ("first", ints [0, 1, 4,
    5]), ("second", ints [2, 3, 4, 5]), ("liars", ints [4, 5])]
theorem split_six_verdict : split_six.verdict = .accepted := by decide +kernel

def split_five : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 5), ("faulty", .int 1), ("quorum", .int 3), ("first", ints [0, 1,
    4]), ("second", ints [2, 3, 4]), ("liars", ints [4])]
theorem split_five_verdict : split_five.verdict = .accepted := by decide +kernel

def partition_three : Raw :=
  .obj [("kind", .text "partition"), ("faulty", .int 1), ("blocks", ints [0, 1, 2])]
theorem partition_three_verdict : partition_three.verdict = .accepted := by decide +kernel

def partition_five : Raw :=
  .obj [("kind", .text "partition"), ("faulty", .int 2), ("blocks", ints [0, 0, 1, 1, 2])]
theorem partition_five_verdict : partition_five.verdict = .accepted := by decide +kernel

def partition_six : Raw :=
  .obj [("kind", .text "partition"), ("faulty", .int 2), ("blocks", ints [0, 0, 1, 1, 2, 2])]
theorem partition_six_verdict : partition_six.verdict = .accepted := by decide +kernel

def attack_three : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 1), ("liars", ints [2]), ("inputs", .list [.bool true, .bool
    false, .bool false]), ("messages", .list [.list [.list [.null, .null, .null], .list [.null, .null, .null], .list
    [.bool true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool
    true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true,
    .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool
    false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]]]), ("one", .int 0), ("zero", .int 1)]
theorem attack_three_verdict : attack_three.verdict = .accepted := by decide +kernel

def attack_six : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 2), ("liars", ints [4, 5]), ("inputs", .list [.bool true, .bool
    true, .bool false, .bool false, .bool false, .bool false]), ("messages", .list [.list [.list [.null, .null,
    .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null,
    .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool
    false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]],
    .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list
    [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true,
    .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false,
    .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true,
    .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null,
    .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list
    [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool
    false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list
    [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool
    true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null,
    .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null],
    .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool
    false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null,
    .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list
    [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool
    false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]]]), ("one", .int
    0), ("zero", .int 2)]
theorem attack_six_verdict : attack_six.verdict = .accepted := by decide +kernel

def wall_two : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 2), ("faulty", .int 1), ("lies", .bool false), ("sameToAll", .bool
    false), ("crashes", .bool false)]
theorem wall_two_verdict : wall_two.verdict = .accepted := by decide +kernel

def wall_three : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 3), ("faulty", .int 1), ("lies", .bool false), ("sameToAll", .bool
    true), ("crashes", .bool true)]
theorem wall_three_verdict : wall_three.verdict = .accepted := by decide +kernel

def wall_four : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 4), ("faulty", .int 1), ("lies", .bool true), ("sameToAll", .bool
    true), ("crashes", .bool true)]
theorem wall_four_verdict : wall_four.verdict = .accepted := by decide +kernel

def wall_five : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 5), ("faulty", .int 2), ("lies", .bool false), ("sameToAll", .bool
    true), ("crashes", .bool true)]
theorem wall_five_verdict : wall_five.verdict = .accepted := by decide +kernel

def wall_six : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 6), ("faulty", .int 2), ("lies", .bool false), ("sameToAll", .bool
    true), ("crashes", .bool true)]
theorem wall_six_verdict : wall_six.verdict = .accepted := by decide +kernel

def wall_seven : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 7), ("faulty", .int 2), ("lies", .bool true), ("sameToAll", .bool
    true), ("crashes", .bool true)]
theorem wall_seven_verdict : wall_seven.verdict = .accepted := by decide +kernel

/-! ### Tampered certificates -/

def quorum_all_nodes : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 4), ("faulty", .int 1), ("quorum", .int 4), ("shared", .int 4),
    ("honestShared", .int 3)]
theorem quorum_all_nodes_verdict : quorum_all_nodes.verdict = .rejected [.notLive] := by decide +kernel

def quorum_majority : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 5), ("faulty", .int 1), ("quorum", .int 3), ("shared", .int 1),
    ("honestShared", .int 0)]
theorem quorum_majority_verdict : quorum_majority.verdict = .rejected [.notSafe] := by decide +kernel

def quorum_three_nodes : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 3), ("shared", .int 3),
    ("honestShared", .int 2)]
theorem quorum_three_nodes_verdict : quorum_three_nodes.verdict = .rejected [.notLive] := by decide +kernel

def quorum_six_nodes : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 6), ("faulty", .int 2), ("quorum", .int 4), ("shared", .int 2),
    ("honestShared", .int 0)]
theorem quorum_six_nodes_verdict : quorum_six_nodes.verdict = .rejected [.notSafe] := by decide +kernel

def quorum_overlap : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .int 7), ("faulty", .int 2), ("quorum", .int 5), ("shared", .int 3),
    ("honestShared", .int 2)]
theorem quorum_overlap_verdict : quorum_overlap.verdict = .rejected [.overlapMismatch] := by decide +kernel

def crash_quorum_all : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 3), ("shared", .int
    3), ("survivesLies", .bool true)]
theorem crash_quorum_all_verdict : crash_quorum_all.verdict = .rejected [.notLive] := by decide +kernel

def crash_quorum_half : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 4), ("faulty", .int 1), ("quorum", .int 2), ("shared", .int
    0), ("survivesLies", .bool false)]
theorem crash_quorum_half_verdict : crash_quorum_half.verdict = .rejected [.notSafe] := by decide +kernel

def crash_quorum_overlap : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 5), ("faulty", .int 2), ("quorum", .int 3), ("shared", .int
    2), ("survivesLies", .bool false)]
theorem crash_quorum_overlap_verdict : crash_quorum_overlap.verdict = .rejected [.overlapMismatch] := by decide +kernel

def crash_quorum_lies : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 5), ("faulty", .int 2), ("quorum", .int 3), ("shared", .int
    1), ("survivesLies", .bool true)]
theorem crash_quorum_lies_verdict : crash_quorum_lies.verdict = .rejected [.verdictMismatch] := by decide +kernel

def split_small : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 2), ("first", ints [0]),
    ("second", ints [1, 2]), ("liars", ints [2])]
theorem split_small_verdict : split_small.verdict = .rejected [.notQuorum] := by decide +kernel

def split_repeated : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 2), ("first", ints [2, 2]),
    ("second", ints [1, 2]), ("liars", ints [2])]
theorem split_repeated_verdict : split_repeated.verdict = .rejected [.notQuorum] := by decide +kernel

def split_many_liars : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 6), ("faulty", .int 1), ("quorum", .int 4), ("first", ints [0, 1, 4,
    5]), ("second", ints [2, 3, 4, 5]), ("liars", ints [4, 5])]
theorem split_many_liars_verdict : split_many_liars.verdict = .rejected [.tooManyFaulty] := by decide +kernel

def split_witness : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 6), ("faulty", .int 2), ("quorum", .int 4), ("first", ints [0, 1, 4,
    5]), ("second", ints [2, 3, 4, 5]), ("liars", ints [4])]
theorem split_witness_verdict : split_witness.verdict = .rejected [.honestShared] := by decide +kernel

def split_seventh_node : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 7), ("faulty", .int 2), ("quorum", .int 5), ("first", ints [0, 1, 4,
    5, 6]), ("second", ints [2, 3, 4, 5, 6]), ("liars", ints [4, 5])]
theorem split_seventh_node_verdict : split_seventh_node.verdict = .rejected [.honestShared] := by decide +kernel

def partition_fourth_node : Raw :=
  .obj [("kind", .text "partition"), ("faulty", .int 1), ("blocks", ints [0, 1, 2, 2])]
theorem partition_fourth_node_verdict : partition_fourth_node.verdict = .rejected [.blockTooLarge] := by decide +kernel

def partition_empty : Raw :=
  .obj [("kind", .text "partition"), ("faulty", .int 2), ("blocks", ints [0, 0, 2, 2])]
theorem partition_empty_verdict : partition_empty.verdict = .rejected [.blockEmpty] := by decide +kernel

def attack_many : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 2), ("liars", ints [4, 5, 3]), ("inputs", .list [.bool true, .bool
    true, .bool false, .bool false, .bool false, .bool false]), ("messages", .list [.list [.list [.null, .null,
    .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null,
    .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool
    false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]],
    .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list
    [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true,
    .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false,
    .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true,
    .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null,
    .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list
    [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool
    false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list
    [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool
    true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null,
    .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null],
    .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool
    false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null,
    .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list
    [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool
    false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]]]), ("one", .int
    0), ("zero", .int 2)]
theorem attack_many_verdict : attack_many.verdict = .rejected [.tooManyFaulty, .noViolation] := by decide +kernel

def attack_short : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 1), ("liars", ints [2]), ("inputs", .list [.bool true, .bool
    false, .bool false]), ("messages", .list [.list [.list [.null, .null, .null], .list [.null, .null, .null], .list
    [.bool true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool
    true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true,
    .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool
    false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]]]), ("one", .int 0), ("zero", .int 1)]
theorem attack_short_verdict : attack_short.verdict = .rejected [.roundsMismatch] := by decide +kernel

def attack_faulty_witness : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 1), ("liars", ints [2]), ("inputs", .list [.bool true, .bool
    false, .bool false]), ("messages", .list [.list [.list [.null, .null, .null], .list [.null, .null, .null], .list
    [.bool true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool
    true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true,
    .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool
    false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]]]), ("one", .int 0), ("zero", .int 2)]
theorem attack_faulty_witness_verdict : attack_faulty_witness.verdict = .rejected [.faultyWitness] := by decide +kernel

def attack_none : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 1), ("liars", ints [2]), ("inputs", .list [.bool true, .bool
    false, .bool false]), ("messages", .list [.list [.list [.null, .null, .null], .list [.null, .null, .null], .list
    [.bool true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool
    true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true,
    .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool
    false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]]]), ("one", .int 0), ("zero", .int 0)]
theorem attack_none_verdict : attack_none.verdict = .rejected [.noViolation] := by decide +kernel

def attack_no_liar : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 2), ("liars", .list []), ("inputs", .list [.bool true, .bool true,
    .bool false, .bool false, .bool false, .bool false]), ("messages", .list [.list [.list [.null, .null, .null,
    .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool false,
    .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list
    [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list
    [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true,
    .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false,
    .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true,
    .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null,
    .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list
    [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool
    false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list
    [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool
    true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null,
    .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null],
    .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list [.bool true, .bool true, .bool
    false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null, .null, .null], .list [.null,
    .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null,
    .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null], .list
    [.bool true, .bool true, .bool false, .bool false, .null, .null]], .list [.list [.null, .null, .null, .null,
    .null, .null], .list [.null, .null, .null, .null, .null, .null], .list [.null, .null, .null, .null, .null,
    .null], .list [.null, .null, .null, .null, .null, .null], .list [.bool true, .bool true, .bool false, .bool
    false, .null, .null], .list [.bool true, .bool true, .bool false, .bool false, .null, .null]]]), ("one", .int
    0), ("zero", .int 2)]
theorem attack_no_liar_verdict : attack_no_liar.verdict = .rejected [.noViolation] := by decide +kernel

def wall_one : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 1), ("faulty", .int 1), ("lies", .bool false), ("sameToAll", .bool
    false), ("crashes", .bool false)]
theorem wall_one_verdict : wall_one.verdict = .rejected [.nodesTooFew] := by decide +kernel

def wall_lies : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 3), ("faulty", .int 1), ("lies", .bool true), ("sameToAll", .bool
    true), ("crashes", .bool true)]
theorem wall_lies_verdict : wall_lies.verdict = .rejected [.verdictMismatch] := by decide +kernel

def wall_crash : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 5), ("faulty", .int 2), ("lies", .bool false), ("sameToAll", .bool
    true), ("crashes", .bool false)]
theorem wall_crash_verdict : wall_crash.verdict = .rejected [.verdictMismatch] := by decide +kernel

/-! ### Malformed inputs. A text that is not JSON has no counterpart here. -/

def nodes_fraction : Raw :=
  .obj [("kind", .text "quorum"), ("nodes", .frac 7 2), ("faulty", .int 1), ("quorum", .int 3), ("shared", .int 2),
    ("honestShared", .int 1)]
theorem nodes_fraction_verdict : nodes_fraction.verdict = .refused .badNatural := by decide +kernel

def number_as_truth : Raw :=
  .obj [("kind", .text "crashQuorum"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 2), ("shared", .int
    1), ("survivesLies", .int 0)]
theorem number_as_truth_verdict : number_as_truth.verdict = .refused .badBoolean := by decide +kernel

def node_unknown : Raw :=
  .obj [("kind", .text "split"), ("nodes", .int 3), ("faulty", .int 1), ("quorum", .int 2), ("first", ints [0, 2]),
    ("second", ints [1, 2]), ("liars", ints [3])]
theorem node_unknown_verdict : node_unknown.verdict = .refused .badIndex := by decide +kernel

def block_unknown : Raw :=
  .obj [("kind", .text "partition"), ("faulty", .int 1), ("blocks", ints [0, 1, 3])]
theorem block_unknown_verdict : block_unknown.verdict = .refused .badIndex := by decide +kernel

def message_shape : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 1), ("liars", ints [2]), ("inputs", .list [.bool true, .bool
    false, .bool false]), ("messages", .list [.list [.list [.null, .null], .list [.null, .null, .null], .list [.bool
    true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true,
    .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool
    false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]]]), ("one", .int 0), ("zero", .int 1)]
theorem message_shape_verdict : message_shape.verdict = .refused .badShape := by decide +kernel

def message_number : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 1), ("liars", ints [2]), ("inputs", .list [.bool true, .bool
    false, .bool false]), ("messages", .list [.list [.list [.int 1, .null, .null], .list [.null, .null, .null],
    .list [.bool true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list
    [.bool true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool
    true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true,
    .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool
    false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]]]), ("one", .int 0), ("zero", .int 1)]
theorem message_number_verdict : message_number.verdict = .refused .badBoolean := by decide +kernel

def too_many_liars : Raw :=
  .obj [("kind", .text "attack"), ("faulty", .int 9), ("liars", ints [2]), ("inputs", .list [.bool true, .bool
    false, .bool false]), ("messages", .list [.list [.list [.null, .null, .null], .list [.null, .null, .null], .list
    [.bool true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool
    true, .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true,
    .bool false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool
    false, .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]], .list [.list [.null, .null, .null], .list [.null, .null, .null], .list [.bool true, .bool false,
    .null]]]), ("one", .int 0), ("zero", .int 1)]
theorem too_many_liars_verdict : too_many_liars.verdict = .refused .tooLarge := by decide +kernel

def wall_text : Raw :=
  .obj [("kind", .text "wall"), ("nodes", .int 3), ("faulty", .int 1), ("lies", .text "false"), ("sameToAll", .bool
    true), ("crashes", .bool true)]
theorem wall_text_verdict : wall_text.verdict = .refused .badBoolean := by decide +kernel

end MechanismConsensus.Suite
