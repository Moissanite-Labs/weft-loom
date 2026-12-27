import Transfer.Source.Reader
/- Written by verify_mechanism_consensus.py from certificates.json. The kernel recomputes every verdict from the raw data. -/
namespace MechanismConsensus.Suite
open Raw

/-! ### Genuine certificates -/

def acceptance_three : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("rounds", .int 2), ("partners", ints [0, 2, 1])]
theorem acceptance_three_verdict : acceptance_three.verdict = .accepted := by decide +kernel

def acceptance_four_rounds : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 1, 2], ints [0, 1, 2]]), ("rounds", .int 4), ("partners", ints [1, 2, 0])]
theorem acceptance_four_rounds_verdict : acceptance_four_rounds.verdict = .accepted := by decide +kernel

def acceptance_nine_rounds : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 3, 2], ints [1, 3, 0, 2], ints [3, 0, 1, 2], ints
    [0, 3, 1, 2]]), ("right", .list [ints [1, 2, 0, 3], ints [3, 0, 2, 1], ints [0, 1, 2, 3], ints [0, 1, 3, 2]]),
    ("rounds", .int 9), ("partners", ints [3, 0, 2, 1])]
theorem acceptance_nine_rounds_verdict : acceptance_nine_rounds.verdict = .accepted := by decide +kernel

def acceptance_unequal : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1], ints [0], ints [0, 2], ints [2]]), ("right",
    .list [ints [2, 1, 0], ints [0], ints [3, 2]]), ("rounds", .int 1), ("partners", .list [.int 1, .null, .int 0,
    .int 2])]
theorem acceptance_unequal_verdict : acceptance_unequal.verdict = .accepted := by decide +kernel

def blocked_crossed : Raw :=
  .obj [("kind", .text "blocked"), ("left", .list [ints [0, 1], ints [0, 1]]), ("right", .list [ints [0, 1], ints
    [0, 1]]), ("partners", ints [1, 0]), ("proposer", .int 0), ("receiver", .int 0)]
theorem blocked_crossed_verdict : blocked_crossed.verdict = .accepted := by decide +kernel

def blocked_unmatched : Raw :=
  .obj [("kind", .text "blocked"), ("left", .list [ints [0, 1], ints [0], ints [0, 2], ints [2]]), ("right", .list
    [ints [2, 1, 0], ints [0], ints [3, 2]]), ("partners", .list [.null, .null, .int 0, .int 2]), ("proposer", .int
    0), ("receiver", .int 1)]
theorem blocked_unmatched_verdict : blocked_unmatched.verdict = .accepted := by decide +kernel

def lattice_crossed : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("one", ints [0, 1]), ("two", ints [1, 0]), ("join", ints [0, 1]), ("meet", ints [1, 0])]
theorem lattice_crossed_verdict : lattice_crossed.verdict = .accepted := by decide +kernel

def lattice_pairs : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1], ints [1, 0], ints [2, 3], ints [3, 2]]), ("right",
    .list [ints [1, 0], ints [0, 1], ints [3, 2], ints [2, 3]]), ("one", ints [0, 1, 3, 2]), ("two", ints [1, 0, 2,
    3]), ("join", ints [0, 1, 2, 3]), ("meet", ints [1, 0, 3, 2])]
theorem lattice_pairs_verdict : lattice_pairs.verdict = .accepted := by decide +kernel

def receiver_shortened : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("receiver", .int 0), ("lie", ints [1]), ("honest", .int 0), ("gained", .int 1)]
theorem receiver_shortened_verdict : receiver_shortened.verdict = .accepted := by decide +kernel

def receiver_complete : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("receiver", .int 0), ("lie", ints [2, 1, 0]),
    ("honest", .int 0), ("gained", .int 2)]
theorem receiver_complete_verdict : receiver_complete.verdict = .accepted := by decide +kernel

def unique_common_taste : Raw :=
  .obj [("kind", .text "unique"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2]]), ("right", .list
    [ints [2, 1, 0], ints [0, 1, 2], ints [1, 2, 0]]), ("partners", ints [1, 2, 0])]
theorem unique_common_taste_verdict : unique_common_taste.verdict = .accepted := by decide +kernel

def unique_unequal : Raw :=
  .obj [("kind", .text "unique"), ("left", .list [ints [0, 1], ints [0], ints [0, 2], ints [2]]), ("right", .list
    [ints [2, 1, 0], ints [0], ints [3, 2]]), ("partners", .list [.int 1, .null, .int 0, .int 2])]
theorem unique_unequal_verdict : unique_unequal.verdict = .accepted := by decide +kernel

/-! ### Tampered certificates -/

def acceptance_twice : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 1], ints [0], ints [0, 2], ints [2]]), ("right",
    .list [ints [2, 1, 0], ints [0], ints [3, 2]]), ("rounds", .int 1), ("partners", .list [.int 1, .null, .int 0,
    .int 2])]
theorem acceptance_twice_verdict : acceptance_twice.verdict = .rejected [.duplicateEntry] := by decide +kernel

def acceptance_asks_again : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1], ints [0, 0], ints [0, 2], ints [2]]), ("right",
    .list [ints [2, 1, 0], ints [0], ints [3, 2]]), ("rounds", .int 1), ("partners", .list [.int 1, .null, .int 0,
    .int 2])]
theorem acceptance_asks_again_verdict : acceptance_asks_again.verdict = .rejected [.duplicateEntry, .roundsMismatch, .partnerMismatch] := by decide +kernel

def acceptance_rounds : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 1, 2], ints [0, 1, 2]]), ("rounds", .int 5), ("partners", ints [1, 2, 0])]
theorem acceptance_rounds_verdict : acceptance_rounds.verdict = .rejected [.roundsMismatch] := by decide +kernel

def acceptance_early : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("rounds", .int 1), ("partners", ints [0, 2, 1])]
theorem acceptance_early_verdict : acceptance_early.verdict = .rejected [.roundsMismatch, .partnerMismatch] := by decide +kernel

def acceptance_partner : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1], ints [0], ints [0, 2], ints [2]]), ("right",
    .list [ints [2, 1, 0], ints [0], ints [3, 2]]), ("rounds", .int 1), ("partners", ints [1, 1, 0, 2])]
theorem acceptance_partner_verdict : acceptance_partner.verdict = .rejected [.partnerMismatch] := by decide +kernel

def blocked_twice : Raw :=
  .obj [("kind", .text "blocked"), ("left", .list [ints [0, 1], ints [0, 1]]), ("right", .list [ints [0, 1, 1], ints
    [0, 1]]), ("partners", ints [1, 0]), ("proposer", .int 0), ("receiver", .int 0)]
theorem blocked_twice_verdict : blocked_twice.verdict = .rejected [.duplicateEntry] := by decide +kernel

def blocked_shared : Raw :=
  .obj [("kind", .text "blocked"), ("left", .list [ints [0, 1], ints [0, 1]]), ("right", .list [ints [0, 1], ints
    [0, 1]]), ("partners", ints [0, 0]), ("proposer", .int 0), ("receiver", .int 0)]
theorem blocked_shared_verdict : blocked_shared.verdict = .rejected [.notMatching, .notBlocking] := by decide +kernel

def blocked_content : Raw :=
  .obj [("kind", .text "blocked"), ("left", .list [ints [0, 1], ints [0, 1]]), ("right", .list [ints [0, 1], ints
    [0, 1]]), ("partners", ints [1, 0]), ("proposer", .int 0), ("receiver", .int 1)]
theorem blocked_content_verdict : blocked_content.verdict = .rejected [.notBlocking] := by decide +kernel

def blocked_unlisted : Raw :=
  .obj [("kind", .text "blocked"), ("left", .list [ints [0, 1], ints [0], ints [0, 2], ints [2]]), ("right", .list
    [ints [2, 1, 0], ints [0], ints [3, 2]]), ("partners", .list [.null, .null, .int 0, .int 2]), ("proposer", .int
    1), ("receiver", .int 1)]
theorem blocked_unlisted_verdict : blocked_unlisted.verdict = .rejected [.notBlocking] := by decide +kernel

def lattice_twice : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1, 1], ints [1, 0], ints [2, 3], ints [3, 2]]),
    ("right", .list [ints [1, 0], ints [0, 1], ints [3, 2], ints [2, 3]]), ("one", ints [0, 1, 3, 2]), ("two", ints
    [1, 0, 2, 3]), ("join", ints [0, 1, 2, 3]), ("meet", ints [1, 0, 3, 2])]
theorem lattice_twice_verdict : lattice_twice.verdict = .rejected [.duplicateEntry] := by decide +kernel

def lattice_shared : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("one", ints [1, 1]), ("two", ints [1, 0]), ("join", ints [1, 0]), ("meet", ints [1, 1])]
theorem lattice_shared_verdict : lattice_shared.verdict = .rejected [.notMatching, .notStable, .joinMismatch, .meetMismatch] := by decide +kernel

def lattice_unstable : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1], ints [1, 0], ints [2, 3], ints [3, 2]]), ("right",
    .list [ints [1, 0], ints [0, 1], ints [3, 2], ints [2, 3]]), ("one", .list [.int 0, .int 1, .null, .null]),
    ("two", ints [1, 0, 2, 3]), ("join", ints [0, 1, 2, 3]), ("meet", .list [.int 1, .int 0, .null, .null])]
theorem lattice_unstable_verdict : lattice_unstable.verdict = .rejected [.notStable] := by decide +kernel

def lattice_join : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1], ints [1, 0], ints [2, 3], ints [3, 2]]), ("right",
    .list [ints [1, 0], ints [0, 1], ints [3, 2], ints [2, 3]]), ("one", ints [0, 1, 3, 2]), ("two", ints [1, 0, 2,
    3]), ("join", ints [0, 1, 3, 2]), ("meet", ints [1, 0, 3, 2])]
theorem lattice_join_verdict : lattice_join.verdict = .rejected [.joinMismatch] := by decide +kernel

def lattice_meet : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1], ints [1, 0], ints [2, 3], ints [3, 2]]), ("right",
    .list [ints [1, 0], ints [0, 1], ints [3, 2], ints [2, 3]]), ("one", ints [0, 1, 3, 2]), ("two", ints [1, 0, 2,
    3]), ("join", ints [0, 1, 2, 3]), ("meet", ints [0, 1, 3, 2])]
theorem lattice_meet_verdict : lattice_meet.verdict = .rejected [.meetMismatch] := by decide +kernel

def receiver_twice : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1], ints [1, 0, 0]]), ("right", .list [ints [1, 0],
    ints [0, 1]]), ("receiver", .int 0), ("lie", ints [1]), ("honest", .int 0), ("gained", .int 1)]
theorem receiver_twice_verdict : receiver_twice.verdict = .rejected [.duplicateEntry] := by decide +kernel

def receiver_lie_twice : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("receiver", .int 0), ("lie", ints [1, 1]), ("honest", .int 0), ("gained", .int 1)]
theorem receiver_lie_twice_verdict : receiver_lie_twice.verdict = .rejected [.lieDuplicate] := by decide +kernel

def receiver_honest : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("receiver", .int 0), ("lie", ints [2, 1, 0]),
    ("honest", .int 1), ("gained", .int 2)]
theorem receiver_honest_verdict : receiver_honest.verdict = .rejected [.honestMismatch] := by decide +kernel

def receiver_gained : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("receiver", .int 0), ("lie", ints [2, 1, 0]),
    ("honest", .int 0), ("gained", .null)]
theorem receiver_gained_verdict : receiver_gained.verdict = .rejected [.gainedMismatch, .notProfitable] := by decide +kernel

def receiver_truth_told : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("receiver", .int 0), ("lie", ints [2, 0, 1]),
    ("honest", .int 0), ("gained", .int 2)]
theorem receiver_truth_told_verdict : receiver_truth_told.verdict = .rejected [.gainedMismatch] := by decide +kernel

def receiver_complete_pair : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("receiver", .int 0), ("lie", ints [0, 1]), ("honest", .int 0), ("gained", .int 0)]
theorem receiver_complete_pair_verdict : receiver_complete_pair.verdict = .rejected [.notProfitable] := by decide +kernel

def receiver_greedy : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("receiver", .int 0), ("lie", .list []), ("honest", .int 0), ("gained", .null)]
theorem receiver_greedy_verdict : receiver_greedy.verdict = .rejected [.notProfitable] := by decide +kernel

def unique_twice : Raw :=
  .obj [("kind", .text "unique"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2]]), ("right", .list
    [ints [2, 1, 0], ints [0, 1, 2], ints [1, 2, 1]]), ("partners", ints [1, 2, 0])]
theorem unique_twice_verdict : unique_twice.verdict = .rejected [.duplicateEntry] := by decide +kernel

def unique_partner : Raw :=
  .obj [("kind", .text "unique"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2]]), ("right", .list
    [ints [2, 1, 0], ints [0, 1, 2], ints [1, 2, 0]]), ("partners", ints [0, 1, 2])]
theorem unique_partner_verdict : unique_partner.verdict = .rejected [.partnerMismatch] := by decide +kernel

def unique_two : Raw :=
  .obj [("kind", .text "unique"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints [0,
    1]]), ("partners", ints [0, 1])]
theorem unique_two_verdict : unique_two.verdict = .rejected [.notUnique] := by decide +kernel

/-! ### Malformed inputs. A text that is not JSON has no counterpart here. -/

def partner_missing : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("rounds", .int 2), ("partners", ints [0, 1])]
theorem partner_missing_verdict : partner_missing.verdict = .refused .badShape := by decide +kernel

def partner_unknown : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("rounds", .int 2), ("partners", ints [3, 2, 1])]
theorem partner_unknown_verdict : partner_unknown.verdict = .refused .badIndex := by decide +kernel

def listed_unknown : Raw :=
  .obj [("kind", .text "blocked"), ("left", .list [ints [0, 2], ints [0, 1]]), ("right", .list [ints [0, 1], ints
    [0, 1]]), ("partners", ints [1, 0]), ("proposer", .int 0), ("receiver", .int 0)]
theorem listed_unknown_verdict : listed_unknown.verdict = .refused .badIndex := by decide +kernel

def holder_unknown : Raw :=
  .obj [("kind", .text "receiver"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("receiver", .int 0), ("lie", ints [1]), ("honest", .int 2), ("gained", .int 1)]
theorem holder_unknown_verdict : holder_unknown.verdict = .refused .badIndex := by decide +kernel

def join_short : Raw :=
  .obj [("kind", .text "lattice"), ("left", .list [ints [0, 1], ints [1, 0]]), ("right", .list [ints [1, 0], ints
    [0, 1]]), ("one", ints [0, 1]), ("two", ints [1, 0]), ("join", ints [0]), ("meet", ints [1, 0])]
theorem join_short_verdict : join_short.verdict = .refused .badShape := by decide +kernel

def rounds_huge : Raw :=
  .obj [("kind", .text "acceptance"), ("left", .list [ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2]]), ("right",
    .list [ints [2, 0, 1], ints [0, 2, 1], ints [0, 1, 2]]), ("rounds", .int 1000001), ("partners", ints [0, 2, 1])]
theorem rounds_huge_verdict : rounds_huge.verdict = .refused .tooLarge := by decide +kernel

def partners_as_object : Raw :=
  .obj [("kind", .text "unique"), ("left", .list [ints [0, 1], ints [0], ints [0, 2], ints [2]]), ("right", .list
    [ints [2, 1, 0], ints [0], ints [3, 2]]), ("partners", .obj [("0", .int 1)])]
theorem partners_as_object_verdict : partners_as_object.verdict = .refused .badShape := by decide +kernel

end MechanismConsensus.Suite
