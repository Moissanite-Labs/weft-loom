import Transfer.Source.Reader
/- Written by verify_mechanism_consensus.py from certificates.json. The kernel recomputes every verdict from the raw data. -/
namespace MechanismConsensus.Suite
open Raw

/-! ### Genuine certificates -/

def cycle_three : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [1, 2, 0], ints
    [2, 0, 1]]), ("cycle", ints [0, 1, 2])]
theorem cycle_three_verdict : cycle_three.verdict = .accepted := by decide +kernel

def cycle_five : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 5), ("ballots", .list [ints [0, 1, 2, 3, 4], ints [1, 2, 3,
    4, 0], ints [2, 3, 4, 0, 1], ints [3, 4, 0, 1, 2], ints [4, 0, 1, 2, 3]]), ("cycle", ints [0, 1, 2, 3, 4])]
theorem cycle_five_verdict : cycle_five.verdict = .accepted := by decide +kernel

def cycle_below_winner : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 4), ("ballots", .list [ints [3, 0, 1, 2], ints [3, 1, 2, 0],
    ints [3, 2, 0, 1]]), ("cycle", ints [0, 1, 2])]
theorem cycle_below_winner_verdict : cycle_below_winner.verdict = .accepted := by decide +kernel

def peaked_three : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [1, 2, 0], ints
    [2, 1, 0]]), ("peaks", ints [0, 1, 2]), ("winner", .int 1)]
theorem peaked_three_verdict : peaked_three.verdict = .accepted := by decide +kernel

def peaked_five : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 5), ("ballots", .list [ints [0, 1, 2, 3, 4], ints [1, 0, 2,
    3, 4], ints [3, 2, 4, 1, 0], ints [4, 3, 2, 1, 0], ints [3, 4, 2, 1, 0]]), ("peaks", ints [0, 1, 3, 4, 3]),
    ("winner", .int 3)]
theorem peaked_five_verdict : peaked_five.verdict = .accepted := by decide +kernel

def manipulation_plurality_pair : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "plurality"), ("alternatives", .int 3), ("ballots", .list
    [ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1,
    0]]), ("group", ints [5, 6]), ("truth", ints [2, 1, 0]), ("lie", ints [1, 2, 0]), ("honest", .int 0), ("gained",
    .int 1)]
theorem manipulation_plurality_pair_verdict : manipulation_plurality_pair.verdict = .accepted := by decide +kernel

def manipulation_borda_one : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "borda"), ("alternatives", .int 4), ("ballots", .list [ints
    [0, 1, 2, 3], ints [0, 1, 2, 3], ints [1, 0, 2, 3]]), ("group", ints [2]), ("truth", ints [1, 0, 2, 3]), ("lie",
    ints [1, 2, 3, 0]), ("honest", .int 0), ("gained", .int 1)]
theorem manipulation_borda_one_verdict : manipulation_borda_one.verdict = .accepted := by decide +kernel

def manipulation_borda_pair : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "borda"), ("alternatives", .int 3), ("ballots", .list [ints
    [1, 2, 0], ints [1, 2, 0], ints [2, 0, 1], ints [2, 1, 0]]), ("group", ints [0, 1]), ("truth", ints [1, 2, 0]),
    ("lie", ints [1, 0, 2]), ("honest", .int 2), ("gained", .int 1)]
theorem manipulation_borda_pair_verdict : manipulation_borda_pair.verdict = .accepted := by decide +kernel

def manipulation_runoff_one : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "runoff"), ("alternatives", .int 3), ("ballots", .list [ints
    [0, 2, 1], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1, 0]]), ("group", ints [1]), ("truth", ints
    [1, 0, 2]), ("lie", ints [0, 1, 2]), ("honest", .int 2), ("gained", .int 0)]
theorem manipulation_runoff_one_verdict : manipulation_runoff_one.verdict = .accepted := by decide +kernel

def reversal_borda : Raw :=
  .obj [("kind", .text "reversal"), ("alternatives", .int 3), ("before", .list [ints [0, 2, 1], ints [1, 0, 2]]),
    ("after", .list [ints [0, 1, 2], ints [1, 2, 0]]), ("a", .int 0), ("b", .int 1)]
theorem reversal_borda_verdict : reversal_borda.verdict = .accepted := by decide +kernel

def tally_passes : Raw :=
  .obj [("kind", .text "tally"), ("votes", .list [.text "favor", .text "abstain", .text "favor", .text "against"]),
    ("favor", .int 2), ("against", .int 1), ("result", .text "favor")]
theorem tally_passes_verdict : tally_passes.verdict = .accepted := by decide +kernel

def tally_fails : Raw :=
  .obj [("kind", .text "tally"), ("votes", .list [.text "against", .text "abstain", .text "against"]), ("favor",
    .int 0), ("against", .int 2), ("result", .text "against")]
theorem tally_fails_verdict : tally_fails.verdict = .accepted := by decide +kernel

def tally_tie : Raw :=
  .obj [("kind", .text "tally"), ("votes", .list [.text "favor", .text "against", .text "abstain"]), ("favor", .int
    1), ("against", .int 1), ("result", .text "abstain")]
theorem tally_tie_verdict : tally_tie.verdict = .accepted := by decide +kernel

/-! ### Tampered certificates -/

def cycle_repeated_name : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 1], ints [1, 2, 0], ints
    [2, 0, 1]]), ("cycle", ints [0, 1, 2])]
theorem cycle_repeated_name_verdict : cycle_repeated_name.verdict = .rejected [.notBallot] := by decide +kernel

def cycle_empty : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [1, 2, 0], ints
    [2, 0, 1]]), ("cycle", .list [])]
theorem cycle_empty_verdict : cycle_empty.verdict = .rejected [.cycleShort] := by decide +kernel

def cycle_backwards : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [1, 2, 0], ints
    [2, 0, 1]]), ("cycle", ints [2, 1, 0])]
theorem cycle_backwards_verdict : cycle_backwards.verdict = .rejected [.notBeaten] := by decide +kernel

def cycle_with_the_winner : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 4), ("ballots", .list [ints [3, 0, 1, 2], ints [3, 1, 2, 0],
    ints [3, 2, 0, 1]]), ("cycle", ints [0, 1, 2, 3])]
theorem cycle_with_the_winner_verdict : cycle_with_the_winner.verdict = .rejected [.notBeaten] := by decide +kernel

def cycle_two_voters_turned : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 5), ("ballots", .list [ints [4, 3, 2, 1, 0], ints [0, 4, 3,
    2, 1], ints [2, 3, 4, 0, 1], ints [3, 4, 0, 1, 2], ints [4, 0, 1, 2, 3]]), ("cycle", ints [0, 1, 2, 3, 4])]
theorem cycle_two_voters_turned_verdict : cycle_two_voters_turned.verdict = .rejected [.notBeaten] := by decide +kernel

def peaked_missing_name : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1], ints [1, 2, 0], ints [2,
    1, 0]]), ("peaks", ints [0, 1, 2]), ("winner", .int 1)]
theorem peaked_missing_name_verdict : peaked_missing_name.verdict = .rejected [.notBallot] := by decide +kernel

def peaked_even : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [2, 1, 0]]),
    ("peaks", ints [0, 2]), ("winner", .int 1)]
theorem peaked_even_verdict : peaked_even.verdict = .rejected [.evenElectorate, .notMedian] := by decide +kernel

def peaked_even_agreed : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 3), ("ballots", .list [ints [1, 0, 2], ints [1, 2, 0]]),
    ("peaks", ints [1, 1]), ("winner", .int 1)]
theorem peaked_even_agreed_verdict : peaked_even_agreed.verdict = .rejected [.evenElectorate] := by decide +kernel

def peaked_valley : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 5), ("ballots", .list [ints [0, 4, 1, 2, 3], ints [1, 0, 2,
    3, 4], ints [3, 2, 4, 1, 0], ints [4, 3, 2, 1, 0], ints [3, 4, 2, 1, 0]]), ("peaks", ints [0, 1, 3, 4, 3]),
    ("winner", .int 3)]
theorem peaked_valley_verdict : peaked_valley.verdict = .rejected [.notPeaked] := by decide +kernel

def peaked_wrong_peak : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [1, 2, 0], ints
    [2, 1, 0]]), ("peaks", ints [1, 1, 2]), ("winner", .int 1)]
theorem peaked_wrong_peak_verdict : peaked_wrong_peak.verdict = .rejected [.notPeaked] := by decide +kernel

def peaked_average : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 5), ("ballots", .list [ints [0, 1, 2, 3, 4], ints [1, 0, 2,
    3, 4], ints [3, 2, 4, 1, 0], ints [4, 3, 2, 1, 0], ints [3, 4, 2, 1, 0]]), ("peaks", ints [0, 1, 3, 4, 3]),
    ("winner", .int 2)]
theorem peaked_average_verdict : peaked_average.verdict = .rejected [.notMedian] := by decide +kernel

def manipulation_bad_ballot : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "borda"), ("alternatives", .int 3), ("ballots", .list [ints
    [1, 2, 0], ints [1, 2, 0], ints [2, 0, 1], ints [2, 2, 0]]), ("group", ints [0, 1]), ("truth", ints [1, 2, 0]),
    ("lie", ints [1, 0, 2]), ("honest", .int 2), ("gained", .int 1)]
theorem manipulation_bad_ballot_verdict : manipulation_bad_ballot.verdict = .rejected [.notBallot, .gainedMismatch] := by decide +kernel

def manipulation_repeated_name : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "plurality"), ("alternatives", .int 3), ("ballots", .list
    [ints [0, 1, 1], ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1,
    0]]), ("group", ints [5, 6]), ("truth", ints [2, 1, 0]), ("lie", ints [1, 2, 0]), ("honest", .int 0), ("gained",
    .int 1)]
theorem manipulation_repeated_name_verdict : manipulation_repeated_name.verdict = .rejected [.notBallot] := by decide +kernel

def manipulation_mixed_group : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "plurality"), ("alternatives", .int 3), ("ballots", .list
    [ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1,
    0]]), ("group", ints [4, 5, 6]), ("truth", ints [2, 1, 0]), ("lie", ints [1, 2, 0]), ("honest", .int 0),
    ("gained", .int 1)]
theorem manipulation_mixed_group_verdict : manipulation_mixed_group.verdict = .rejected [.groupDiffers] := by decide +kernel

def manipulation_bad_lie : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "plurality"), ("alternatives", .int 3), ("ballots", .list
    [ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1,
    0]]), ("group", ints [5, 6]), ("truth", ints [2, 1, 0]), ("lie", ints [1, 1, 0]), ("honest", .int 0), ("gained",
    .int 1)]
theorem manipulation_bad_lie_verdict : manipulation_bad_lie.verdict = .rejected [.lieNotBallot] := by decide +kernel

def manipulation_tie : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "plurality"), ("alternatives", .int 3), ("ballots", .list
    [ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1,
    0]]), ("group", ints [5]), ("truth", ints [2, 1, 0]), ("lie", ints [1, 2, 0]), ("honest", .int 0), ("gained",
    .int 1)]
theorem manipulation_tie_verdict : manipulation_tie.verdict = .rejected [.gainedMismatch] := by decide +kernel

def manipulation_honest : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "borda"), ("alternatives", .int 4), ("ballots", .list [ints
    [0, 1, 2, 3], ints [0, 1, 2, 3], ints [1, 0, 2, 3]]), ("group", ints [2]), ("truth", ints [1, 0, 2, 3]), ("lie",
    ints [1, 2, 3, 0]), ("honest", .int 2), ("gained", .int 1)]
theorem manipulation_honest_verdict : manipulation_honest.verdict = .rejected [.honestMismatch] := by decide +kernel

def manipulation_gained : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "runoff"), ("alternatives", .int 3), ("ballots", .list [ints
    [0, 2, 1], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1, 0]]), ("group", ints [1]), ("truth", ints
    [1, 0, 2]), ("lie", ints [0, 1, 2]), ("honest", .int 2), ("gained", .int 1)]
theorem manipulation_gained_verdict : manipulation_gained.verdict = .rejected [.gainedMismatch] := by decide +kernel

def manipulation_truth_told : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "runoff"), ("alternatives", .int 3), ("ballots", .list [ints
    [0, 2, 1], ints [1, 0, 2], ints [1, 0, 2], ints [2, 1, 0], ints [2, 1, 0]]), ("group", ints [1]), ("truth", ints
    [1, 0, 2]), ("lie", ints [1, 0, 2]), ("honest", .int 2), ("gained", .int 2)]
theorem manipulation_truth_told_verdict : manipulation_truth_told.verdict = .rejected [.notProfitable] := by decide +kernel

def manipulation_other_rule : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "plurality"), ("alternatives", .int 4), ("ballots", .list
    [ints [0, 1, 2, 3], ints [0, 1, 2, 3], ints [1, 0, 2, 3]]), ("group", ints [2]), ("truth", ints [1, 0, 2, 3]),
    ("lie", ints [1, 2, 3, 0]), ("honest", .int 0), ("gained", .int 1)]
theorem manipulation_other_rule_verdict : manipulation_other_rule.verdict = .rejected [.gainedMismatch] := by decide +kernel

def reversal_bad_ballot : Raw :=
  .obj [("kind", .text "reversal"), ("alternatives", .int 3), ("before", .list [ints [0, 2, 1], ints [1, 0, 2]]),
    ("after", .list [ints [0, 1, 2], ints [1, 2]]), ("a", .int 0), ("b", .int 1)]
theorem reversal_bad_ballot_verdict : reversal_bad_ballot.verdict = .rejected [.notBallot] := by decide +kernel

def reversal_turned : Raw :=
  .obj [("kind", .text "reversal"), ("alternatives", .int 3), ("before", .list [ints [0, 2, 1], ints [1, 0, 2]]),
    ("after", .list [ints [1, 0, 2], ints [1, 2, 0]]), ("a", .int 0), ("b", .int 1)]
theorem reversal_turned_verdict : reversal_turned.verdict = .rejected [.pairChanged] := by decide +kernel

def reversal_before : Raw :=
  .obj [("kind", .text "reversal"), ("alternatives", .int 3), ("before", .list [ints [0, 1, 2], ints [1, 2, 0]]),
    ("after", .list [ints [0, 1, 2], ints [1, 2, 0]]), ("a", .int 0), ("b", .int 1)]
theorem reversal_before_verdict : reversal_before.verdict = .rejected [.scoreNotAbove] := by decide +kernel

def reversal_after : Raw :=
  .obj [("kind", .text "reversal"), ("alternatives", .int 3), ("before", .list [ints [0, 2, 1], ints [1, 0, 2]]),
    ("after", .list [ints [0, 2, 1], ints [1, 0, 2]]), ("a", .int 0), ("b", .int 1)]
theorem reversal_after_verdict : reversal_after.verdict = .rejected [.scoreNotBelow] := by decide +kernel

def tally_count : Raw :=
  .obj [("kind", .text "tally"), ("votes", .list [.text "favor", .text "abstain", .text "favor", .text "against"]),
    ("favor", .int 2), ("against", .int 2), ("result", .text "favor")]
theorem tally_count_verdict : tally_count.verdict = .rejected [.countMismatch] := by decide +kernel

def tally_result : Raw :=
  .obj [("kind", .text "tally"), ("votes", .list [.text "favor", .text "against", .text "abstain"]), ("favor", .int
    1), ("against", .int 1), ("result", .text "favor")]
theorem tally_result_verdict : tally_result.verdict = .rejected [.resultMismatch] := by decide +kernel

/-! ### Malformed inputs. A text that is not JSON has no counterpart here. -/

def ballot_name_out_of_range : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [ints [3, 1, 2], ints [1, 2, 0], ints
    [2, 0, 1]]), ("cycle", ints [0, 1, 2])]
theorem ballot_name_out_of_range_verdict : ballot_name_out_of_range.verdict = .refused .badIndex := by decide +kernel

def ballot_name_negative : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [ints [(-1), 1, 2], ints [1, 2, 0],
    ints [2, 0, 1]]), ("cycle", ints [0, 1, 2])]
theorem ballot_name_negative_verdict : ballot_name_negative.verdict = .refused .badNatural := by decide +kernel

def ballot_name_text : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [.list [.text "a", .int 1, .int 2],
    ints [1, 2, 0], ints [2, 0, 1]]), ("cycle", ints [0, 1, 2])]
theorem ballot_name_text_verdict : ballot_name_text.verdict = .refused .badNatural := by decide +kernel

def ballot_not_a_list : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [.int 7, ints [1, 2, 0], ints [2, 0,
    1]]), ("cycle", ints [0, 1, 2])]
theorem ballot_not_a_list_verdict : ballot_not_a_list.verdict = .refused .badShape := by decide +kernel

def many_voters : Raw :=
  .obj [("kind", .text "cycle"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints
    [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2], ints [0, 1, 2]]),
    ("cycle", ints [0, 1, 2])]
theorem many_voters_verdict : many_voters.verdict = .refused .tooLarge := by decide +kernel

def peak_missing : Raw :=
  .obj [("kind", .text "peaked"), ("alternatives", .int 3), ("ballots", .list [ints [0, 1, 2], ints [1, 2, 0], ints
    [2, 1, 0]]), ("peaks", ints [0, 1]), ("winner", .int 1)]
theorem peak_missing_verdict : peak_missing.verdict = .refused .badShape := by decide +kernel

def rule_unknown : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "approval"), ("alternatives", .int 4), ("ballots", .list
    [ints [0, 1, 2, 3], ints [0, 1, 2, 3], ints [1, 0, 2, 3]]), ("group", ints [2]), ("truth", ints [1, 0, 2, 3]),
    ("lie", ints [1, 2, 3, 0]), ("honest", .int 0), ("gained", .int 1)]
theorem rule_unknown_verdict : rule_unknown.verdict = .refused .unknownWord := by decide +kernel

def voter_unknown : Raw :=
  .obj [("kind", .text "manipulation"), ("rule", .text "borda"), ("alternatives", .int 4), ("ballots", .list [ints
    [0, 1, 2, 3], ints [0, 1, 2, 3], ints [1, 0, 2, 3]]), ("group", ints [3]), ("truth", ints [1, 0, 2, 3]), ("lie",
    ints [1, 2, 3, 0]), ("honest", .int 0), ("gained", .int 1)]
theorem voter_unknown_verdict : voter_unknown.verdict = .refused .badIndex := by decide +kernel

def profile_lengths : Raw :=
  .obj [("kind", .text "reversal"), ("alternatives", .int 3), ("before", .list [ints [0, 2, 1], ints [1, 0, 2]]),
    ("after", .list [ints [0, 1, 2]]), ("a", .int 0), ("b", .int 1)]
theorem profile_lengths_verdict : profile_lengths.verdict = .refused .badShape := by decide +kernel

def vote_unknown : Raw :=
  .obj [("kind", .text "tally"), ("votes", .list [.text "favor", .text "against", .text "maybe"]), ("favor", .int
    1), ("against", .int 1), ("result", .text "abstain")]
theorem vote_unknown_verdict : vote_unknown.verdict = .refused .unknownWord := by decide +kernel

end MechanismConsensus.Suite
