import Transfer.Source.Reader
/- Written by verify_mechanism_consensus.py from certificates.json. The kernel recomputes every verdict from the raw data. -/
namespace MechanismConsensus.Suite
open Raw

/-! ### Genuine certificates -/

def clarke_one_item : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, 0], ints [0, 2]]), ("pick", .int 0), ("payments", ints
    [2, 0]), ("surplus", .int 2)]
theorem clarke_one_item_verdict : clarke_one_item.verdict = .accepted := by decide +kernel

def clarke_project : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [0, 3], ints [2, 0], ints [2, 0]]), ("pick", .int 0),
    ("payments", ints [0, 1, 1]), ("surplus", .int 2)]
theorem clarke_project_verdict : clarke_project.verdict = .accepted := by decide +kernel

def clarke_two_items : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [5, 0, 0, 0, 0, 0, 0, 0, 0], ints [0, 3, 0, 0, 3, 0, 0, 3,
    0], .list [.int 0, .int 0, .int 0, .int 0, .int 0, .int 0, .frac 7 2, .frac 7 2, .frac 7 2]]), ("pick", .int 7),
    ("payments", .list [.int 0, .frac 3 2, .int 2]), ("surplus", .frac 7 2)]
theorem clarke_two_items_verdict : clarke_two_items.verdict = .accepted := by decide +kernel

def clarke_two_bidders : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [5, 0], ints [0, 6]]), ("pick", .int 1), ("payments", ints
    [0, 5]), ("surplus", .int 5)]
theorem clarke_two_bidders_verdict : clarke_two_bidders.verdict = .accepted := by decide +kernel

def clarke_third_bidder : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [5, 0], ints [0, 6], ints [0, 6]]), ("pick", .int 1),
    ("payments", ints [0, 0, 0]), ("surplus", .int 0)]
theorem clarke_third_bidder_verdict : clarke_third_bidder.verdict = .accepted := by decide +kernel

def rebate_auction : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, 0], ints [0, 2]]), ("shares", .list [.frac 1 2, .frac 1
    2]), ("agent", .int 1), ("lie", ints [0, 3]), ("honest", .int 0), ("after", .int 0), ("gain", .frac 1 2)]
theorem rebate_auction_verdict : rebate_auction.verdict = .accepted := by decide +kernel

def rebate_project : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [0, 3], ints [2, 0], ints [2, 0]]), ("shares", .list [.frac
    1 3, .frac 1 3, .frac 1 3]), ("agent", .int 0), ("lie", .list [.int 0, .frac 7 2]), ("honest", .int 0),
    ("after", .int 0), ("gain", .frac 1 3)]
theorem rebate_project_verdict : rebate_project.verdict = .accepted := by decide +kernel

def collusion_two_items : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [5, 0, 0, 0, 0, 0, 0, 0, 0], ints [0, 2, 0, 0, 2, 0, 0,
    2, 0], ints [0, 0, 0, 0, 0, 0, 2, 2, 2]]), ("reports", .list [ints [5, 0, 0, 0, 0, 0, 0, 0, 0], ints [0, 6, 0,
    0, 6, 0, 0, 6, 0], ints [0, 0, 0, 0, 0, 0, 6, 6, 6]]), ("honest", .int 0), ("after", .int 7)]
theorem collusion_two_items_verdict : collusion_two_items.verdict = .accepted := by decide +kernel

def collusion_project : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [0, 5], ints [2, 0], ints [2, 0]]), ("reports", .list
    [ints [0, 5], ints [6, 0], ints [6, 0]]), ("honest", .int 1), ("after", .int 0)]
theorem collusion_project_verdict : collusion_project.verdict = .accepted := by decide +kernel

def unbalanced_auction : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 0], ints [2, 0], ints [4, 0]]), ("second", .list
    [ints [0, 1], ints [0, 3], ints [0, 5]]), ("pick", .list [ints [1, 1, 1], ints [0, 1, 1], ints [0, 0, 1]]),
    ("weights", .list [.list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "second", .int 0,
    .int 2, .int 0], .list [.int 1, .text "first", .int 0, .int 2, .int 2], .list [.int 1, .text "second", .int 2,
    .int 1, .int 2], .list [.int 1, .text "second", .int 2, .int 0, .int 1], .list [.int 1, .text "first", .int 2,
    .int 1, .int 0]])]
theorem unbalanced_auction_verdict : unbalanced_auction.verdict = .accepted := by decide +kernel

def unbalanced_project : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [2, 0], ints [2, 2], ints [2, 4]]), ("second", .list
    [ints [2, 1], ints [2, 3], ints [2, 5]]), ("pick", .list [ints [0, 0, 1], ints [0, 1, 1], ints [1, 1, 1]]),
    ("weights", .list [.list [.int 1, .text "first", .int 2, .int 1, .int 1], .list [.int 1, .text "second", .int 1,
    .int 2, .int 1], .list [.int 1, .text "first", .int 1, .int 0, .int 2], .list [.int 1, .text "second", .int 0,
    .int 1, .int 2], .list [.int 1, .text "second", .int 0, .int 0, .int 1], .list [.int 1, .text "first", .int 0,
    .int 1, .int 0], .list [.int 1, .text "first", .int 1, .int 2, .int 0], .list [.int 1, .text "second", .int 2,
    .int 1, .int 0]])]
theorem unbalanced_project_verdict : unbalanced_project.verdict = .accepted := by decide +kernel

def unbalanced_trade : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 1], ints [0, 3]]), ("second", .list [ints [0, 0],
    ints [0, (-2)]]), ("pick", .list [ints [1, 0], ints [1, 1]]), ("weights", .list [.list [.int 1, .text "second",
    .int 1, .int 0, .int 1], .list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "firstIn",
    .int 0, .int 0], .list [.int 1, .text "secondIn", .int 1, .int 1]])]
theorem unbalanced_trade_verdict : unbalanced_trade.verdict = .accepted := by decide +kernel

def settled_auction : Raw :=
  .obj [("kind", .text "settled"), ("first", .list [ints [1, 0], ints [3, 0]]), ("second", .list [ints [0, 2], ints
    [0, 4]]), ("pick", .list [ints [1, 1], ints [0, 1]]), ("transfers", .list [ints [(-2), (-2)], ints [0, (-2)]])]
theorem settled_auction_verdict : settled_auction.verdict = .accepted := by decide +kernel

def settled_trade : Raw :=
  .obj [("kind", .text "settled"), ("first", .list [ints [0, 2], ints [0, 3]]), ("second", .list [ints [0, 0], ints
    [0, (-1)]]), ("pick", .list [ints [1, 1], ints [1, 1]]), ("transfers", .list [ints [1, 1], ints [1, 1]])]
theorem settled_trade_verdict : settled_trade.verdict = .accepted := by decide +kernel

def trade_whole : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .int 1), ("valueHigh", .int 3), ("costLow", .int 0), ("costHigh", .int
    2), ("deficit", .int 1)]
theorem trade_whole_verdict : trade_whole.verdict = .accepted := by decide +kernel

def trade_fraction : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem trade_fraction_verdict : trade_fraction.verdict = .accepted := by decide +kernel

/-! ### Tampered certificates -/

def clarke_negative : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, (-1)], ints [0, 2]]), ("pick", .int 0), ("payments",
    ints [2, 0]), ("surplus", .int 2)]
theorem clarke_negative_verdict : clarke_negative.verdict = .rejected [.valueNegative] := by decide +kernel

def clarke_wrong_winner : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, 0], ints [0, 2]]), ("pick", .int 1), ("payments", ints
    [0, 4]), ("surplus", .int 4)]
theorem clarke_wrong_winner_verdict : clarke_wrong_winner.verdict = .rejected [.notEfficient] := by decide +kernel

def clarke_tie : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, 0], ints [0, 4]]), ("pick", .int 0), ("payments", ints
    [4, 0]), ("surplus", .int 4)]
theorem clarke_tie_verdict : clarke_tie.verdict = .rejected [.notEfficient] := by decide +kernel

def clarke_first_price : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, 0], ints [0, 2]]), ("pick", .int 0), ("payments", ints
    [4, 0]), ("surplus", .int 4)]
theorem clarke_first_price_verdict : clarke_first_price.verdict = .rejected [.paymentMismatch] := by decide +kernel

def clarke_no_surplus : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [5, 0, 0, 0, 0, 0, 0, 0, 0], ints [0, 3, 0, 0, 3, 0, 0, 3,
    0], .list [.int 0, .int 0, .int 0, .int 0, .int 0, .int 0, .frac 7 2, .frac 7 2, .frac 7 2]]), ("pick", .int 7),
    ("payments", .list [.int 0, .frac 3 2, .int 2]), ("surplus", .int 0)]
theorem clarke_no_surplus_verdict : clarke_no_surplus.verdict = .rejected [.surplusMismatch] := by decide +kernel

def rebate_negative : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, (-1)], ints [0, 2]]), ("shares", .list [.frac 1 2,
    .frac 1 2]), ("agent", .int 1), ("lie", ints [0, 3]), ("honest", .int 0), ("after", .int 0), ("gain", .frac 1
    2)]
theorem rebate_negative_verdict : rebate_negative.verdict = .rejected [.valueNegative] := by decide +kernel

def rebate_shares : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, 0], ints [0, 2]]), ("shares", .list [.frac 1 3, .frac 1
    2]), ("agent", .int 1), ("lie", ints [0, 3]), ("honest", .int 0), ("after", .int 0), ("gain", .frac 1 2)]
theorem rebate_shares_verdict : rebate_shares.verdict = .rejected [.shareSum] := by decide +kernel

def rebate_honest : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, 0], ints [0, 2]]), ("shares", .list [.frac 1 2, .frac 1
    2]), ("agent", .int 1), ("lie", ints [0, 3]), ("honest", .int 1), ("after", .int 0), ("gain", .frac 3 2)]
theorem rebate_honest_verdict : rebate_honest.verdict = .rejected [.notBest] := by decide +kernel

def rebate_after : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, 0], ints [0, 2]]), ("shares", .list [.frac 1 2, .frac 1
    2]), ("agent", .int 1), ("lie", ints [0, 3]), ("honest", .int 0), ("after", .int 1), ("gain", .int (-1))]
theorem rebate_after_verdict : rebate_after.verdict = .rejected [.notBestAfter, .notProfitable] := by decide +kernel

def rebate_gain : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, 0], ints [0, 2]]), ("shares", .list [.frac 1 2, .frac 1
    2]), ("agent", .int 1), ("lie", ints [0, 3]), ("honest", .int 0), ("after", .int 0), ("gain", .int 1)]
theorem rebate_gain_verdict : rebate_gain.verdict = .rejected [.gainMismatch] := by decide +kernel

def rebate_harmless : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, 0], ints [0, 2]]), ("shares", .list [.frac 1 2, .frac 1
    2]), ("agent", .int 1), ("lie", ints [0, 1]), ("honest", .int 0), ("after", .int 0), ("gain", .frac (-1) 2)]
theorem rebate_harmless_verdict : rebate_harmless.verdict = .rejected [.notProfitable] := by decide +kernel

def collusion_negative : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [(-1), 5], ints [2, 0], ints [2, 0]]), ("reports", .list
    [ints [(-1), 5], ints [6, 0], ints [6, 0]]), ("honest", .int 1), ("after", .int 0)]
theorem collusion_negative_verdict : collusion_negative.verdict = .rejected [.valueNegative] := by decide +kernel

def collusion_honest : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [5, 0, 0, 0, 0, 0, 0, 0, 0], ints [0, 2, 0, 0, 2, 0, 0,
    2, 0], ints [0, 0, 0, 0, 0, 0, 2, 2, 2]]), ("reports", .list [ints [5, 0, 0, 0, 0, 0, 0, 0, 0], ints [0, 6, 0,
    0, 6, 0, 0, 6, 0], ints [0, 0, 0, 0, 0, 0, 6, 6, 6]]), ("honest", .int 8), ("after", .int 7)]
theorem collusion_honest_verdict : collusion_honest.verdict = .rejected [.notBest] := by decide +kernel

def collusion_after : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [0, 5], ints [2, 0], ints [2, 0]]), ("reports", .list
    [ints [0, 5], ints [6, 0], ints [6, 0]]), ("honest", .int 1), ("after", .int 1)]
theorem collusion_after_verdict : collusion_after.verdict = .rejected [.notBestAfter, .liarLoses] := by decide +kernel

def collusion_honest_group : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [0, 5], ints [2, 0], ints [2, 0]]), ("reports", .list
    [ints [0, 5], ints [2, 0], ints [2, 0]]), ("honest", .int 1), ("after", .int 1)]
theorem collusion_honest_group_verdict : collusion_honest_group.verdict = .rejected [.nobodyLies] := by decide +kernel

def collusion_one_alone : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [0, 5], ints [2, 0], ints [2, 0]]), ("reports", .list
    [ints [0, 5], ints [6, 0], ints [2, 0]]), ("honest", .int 1), ("after", .int 0)]
theorem collusion_one_alone_verdict : collusion_one_alone.verdict = .rejected [.liarLoses] := by decide +kernel

def unbalanced_pick : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 1], ints [0, 3]]), ("second", .list [ints [0, 0],
    ints [0, (-2)]]), ("pick", .list [ints [1, 0], ints [1, 0]]), ("weights", .list [])]
theorem unbalanced_pick_verdict : unbalanced_pick.verdict = .rejected [.pickNotBest, .notNegative] := by decide +kernel

def unbalanced_weight : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 0], ints [2, 0], ints [4, 0]]), ("second", .list
    [ints [0, 1], ints [0, 3], ints [0, 5]]), ("pick", .list [ints [1, 1, 1], ints [0, 1, 1], ints [0, 0, 1]]),
    ("weights", .list [.list [.int (-1), .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "second", .int
    0, .int 2, .int 0], .list [.int 1, .text "first", .int 0, .int 2, .int 2], .list [.int 1, .text "second", .int
    2, .int 1, .int 2], .list [.int 1, .text "second", .int 2, .int 0, .int 1], .list [.int 1, .text "first", .int
    2, .int 1, .int 0]])]
theorem unbalanced_weight_verdict : unbalanced_weight.verdict = .rejected [.weightNegative, .notCancelled] := by decide +kernel

def unbalanced_undone : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 0], ints [2, 0], ints [4, 0]]), ("second", .list
    [ints [0, 1], ints [0, 3], ints [0, 5]]), ("pick", .list [ints [1, 1, 1], ints [0, 1, 1], ints [0, 0, 1]]),
    ("weights", .list [.list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "second", .int 0,
    .int 2, .int 0], .list [.int 1, .text "first", .int 0, .int 2, .int 2], .list [.int 1, .text "second", .int 2,
    .int 1, .int 2], .list [.int 1, .text "second", .int 2, .int 0, .int 1], .list [.int 1, .text "first", .int 2,
    .int 1, .int 0], .list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int (-1), .text "first", .int 1,
    .int 0, .int 0]])]
theorem unbalanced_undone_verdict : unbalanced_undone.verdict = .rejected [.weightNegative] := by decide +kernel

def unbalanced_tie : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 0], ints [2, 0], ints [5, 0]]), ("second", .list
    [ints [0, 1], ints [0, 3], ints [0, 5]]), ("pick", .list [ints [1, 1, 1], ints [0, 1, 1], ints [0, 0, 1]]),
    ("weights", .list [.list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "second", .int 0,
    .int 2, .int 0], .list [.int 1, .text "first", .int 0, .int 2, .int 2], .list [.int 1, .text "second", .int 2,
    .int 1, .int 2], .list [.int 1, .text "second", .int 2, .int 0, .int 1], .list [.int 1, .text "first", .int 2,
    .int 1, .int 0]])]
theorem unbalanced_tie_verdict : unbalanced_tie.verdict = .rejected [.pickNotBest] := by decide +kernel

def unbalanced_gap : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [2, 0], ints [2, 2], ints [2, 4]]), ("second", .list
    [ints [2, 1], ints [2, 3], ints [2, 5]]), ("pick", .list [ints [0, 0, 1], ints [0, 1, 1], ints [1, 1, 1]]),
    ("weights", .list [.list [.int 2, .text "first", .int 2, .int 1, .int 1], .list [.int 1, .text "second", .int 1,
    .int 2, .int 1], .list [.int 1, .text "first", .int 1, .int 0, .int 2], .list [.int 1, .text "second", .int 0,
    .int 1, .int 2], .list [.int 1, .text "second", .int 0, .int 0, .int 1], .list [.int 1, .text "first", .int 0,
    .int 1, .int 0], .list [.int 1, .text "first", .int 1, .int 2, .int 0], .list [.int 1, .text "second", .int 2,
    .int 1, .int 0]])]
theorem unbalanced_gap_verdict : unbalanced_gap.verdict = .rejected [.notCancelled] := by decide +kernel

def unbalanced_nothing : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 0], ints [2, 0], ints [4, 0]]), ("second", .list
    [ints [0, 1], ints [0, 3], ints [0, 5]]), ("pick", .list [ints [1, 1, 1], ints [0, 1, 1], ints [0, 0, 1]]),
    ("weights", .list [])]
theorem unbalanced_nothing_verdict : unbalanced_nothing.verdict = .rejected [.notNegative] := by decide +kernel

def unbalanced_harmless : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 1], ints [0, 3]]), ("second", .list [ints [0, 0],
    ints [0, (-2)]]), ("pick", .list [ints [1, 0], ints [1, 1]]), ("weights", .list [.list [.int 1, .text "first",
    .int 0, .int 1, .int 0], .list [.int 1, .text "first", .int 1, .int 0, .int 0]])]
theorem unbalanced_harmless_verdict : unbalanced_harmless.verdict = .rejected [.notNegative] := by decide +kernel

def settled_pick : Raw :=
  .obj [("kind", .text "settled"), ("first", .list [ints [0, 2], ints [0, 3]]), ("second", .list [ints [0, 0], ints
    [0, (-1)]]), ("pick", .list [ints [0, 1], ints [1, 1]]), ("transfers", .list [ints [1, 1], ints [1, 1]])]
theorem settled_pick_verdict : settled_pick.verdict = .rejected [.pickNotBest, .lyingPays, .staysAway] := by decide +kernel

def settled_tie : Raw :=
  .obj [("kind", .text "settled"), ("first", .list [ints [0, 2], ints [0, 3]]), ("second", .list [ints [0, 0], ints
    [0, (-2)]]), ("pick", .list [ints [1, 1], ints [1, 1]]), ("transfers", .list [ints [2, 2], ints [2, 2]])]
theorem settled_tie_verdict : settled_tie.verdict = .rejected [.pickNotBest] := by decide +kernel

def settled_lie : Raw :=
  .obj [("kind", .text "settled"), ("first", .list [ints [0, 2], ints [0, 3]]), ("second", .list [ints [0, 0], ints
    [0, (-1)]]), ("pick", .list [ints [1, 1], ints [1, 1]]), ("transfers", .list [ints [2, 1], ints [1, 1]])]
theorem settled_lie_verdict : settled_lie.verdict = .rejected [.lyingPays] := by decide +kernel

def settled_leave : Raw :=
  .obj [("kind", .text "settled"), ("first", .list [ints [0, 2], ints [0, 3]]), ("second", .list [ints [0, 0], ints
    [0, (-1)]]), ("pick", .list [ints [1, 1], ints [1, 1]]), ("transfers", .list [ints [3, 3], ints [3, 3]])]
theorem settled_leave_verdict : settled_leave.verdict = .rejected [.staysAway] := by decide +kernel

def trade_no_overlap : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .int 1), ("valueHigh", .int 3), ("costLow", .int 0), ("costHigh", .int
    1), ("deficit", .int 0)]
theorem trade_no_overlap_verdict : trade_no_overlap.verdict = .rejected [.orderWrong] := by decide +kernel

def trade_deficit : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 12)]
theorem trade_deficit_verdict : trade_deficit.verdict = .rejected [.deficitMismatch] := by decide +kernel

/-! ### Malformed inputs. A text that is not JSON has no counterpart here. -/

def top_level_list : Raw :=
  .list [.obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]]
theorem top_level_list_verdict : top_level_list.verdict = .refused .notObject := by decide +kernel

def top_level_null : Raw :=
  .null
theorem top_level_null_verdict : top_level_null.verdict = .refused .notObject := by decide +kernel

def duplicate_key : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6), ("deficit", .frac 1 6)]
theorem duplicate_key_verdict : duplicate_key.verdict = .refused .duplicateKey := by decide +kernel

def duplicate_inside : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6), ("note", .obj [("a", .int 1), ("a", .int 1)])]
theorem duplicate_inside_verdict : duplicate_inside.verdict = .refused .duplicateKey := by decide +kernel

def kind_missing : Raw :=
  .obj [("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh", .frac 2 3), ("deficit",
    .frac 1 6)]
theorem kind_missing_verdict : kind_missing.verdict = .refused .unknownKind := by decide +kernel

def kind_unknown : Raw :=
  .obj [("kind", .text "barter"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem kind_unknown_verdict : kind_unknown.verdict = .refused .unknownKind := by decide +kernel

def kind_number : Raw :=
  .obj [("kind", .int 3), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh", .frac
    2 3), ("deficit", .frac 1 6)]
theorem kind_number_verdict : kind_number.verdict = .refused .unknownKind := by decide +kernel

def kind_fraction : Raw :=
  .obj [("kind", .frac 1 2), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh",
    .frac 2 3), ("deficit", .frac 1 6)]
theorem kind_fraction_verdict : kind_fraction.verdict = .refused .unknownKind := by decide +kernel

def field_missing : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3)]
theorem field_missing_verdict : field_missing.verdict = .refused .missingField := by decide +kernel

def field_extra : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6), ("note", .int 1)]
theorem field_extra_verdict : field_extra.verdict = .refused .unknownField := by decide +kernel

def decimal : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .decimal), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh",
    .frac 2 3), ("deficit", .frac 1 6)]
theorem decimal_verdict : decimal.verdict = .refused .floatNumber := by decide +kernel

def not_a_number : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .decimal), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh",
    .frac 2 3), ("deficit", .frac 1 6)]
theorem not_a_number_verdict : not_a_number.verdict = .refused .floatNumber := by decide +kernel

def infinite : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .decimal), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh",
    .frac 2 3), ("deficit", .frac 1 6)]
theorem infinite_verdict : infinite.verdict = .refused .floatNumber := by decide +kernel

def exponent : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .decimal), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh",
    .frac 2 3), ("deficit", .frac 1 6)]
theorem exponent_verdict : exponent.verdict = .refused .floatNumber := by decide +kernel

def decimal_string : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .text "0.5"), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem decimal_string_verdict : decimal_string.verdict = .refused .badRational := by decide +kernel

def zero_denominator : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .text "1/0"), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem zero_denominator_verdict : zero_denominator.verdict = .refused .badRational := by decide +kernel

def spaces : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .text " 1/2"), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem spaces_verdict : spaces.verdict = .refused .badRational := by decide +kernel

def other_digits : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .text "١/2"), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem other_digits_verdict : other_digits.verdict = .refused .badRational := by decide +kernel

def truth_as_fraction : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .bool true), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem truth_as_fraction_verdict : truth_as_fraction.verdict = .refused .badRational := by decide +kernel

def null_as_fraction : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .null), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh",
    .frac 2 3), ("deficit", .frac 1 6)]
theorem null_as_fraction_verdict : null_as_fraction.verdict = .refused .badRational := by decide +kernel

def not_reduced : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 2 4), ("valueHigh", .int 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem not_reduced_verdict : not_reduced.verdict = .refused .notReduced := by decide +kernel

def whole_as_fraction : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac 1 2), ("valueHigh", .frac 1 1), ("costLow", .frac 1 4),
    ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem whole_as_fraction_verdict : whole_as_fraction.verdict = .refused .notReduced := by decide +kernel

def huge_integer : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .int
    10000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000),
    ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem huge_integer_verdict : huge_integer.verdict = .refused .tooLarge := by decide +kernel

def huge_fraction : Raw :=
  .obj [("kind", .text "trade"), ("valueLow", .frac
    100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
    3), ("valueHigh", .int 1), ("costLow", .frac 1 4), ("costHigh", .frac 2 3), ("deficit", .frac 1 6)]
theorem huge_fraction_verdict : huge_fraction.verdict = .refused .tooLarge := by decide +kernel

def no_agents : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list []), ("pick", .int 0), ("payments", .list []), ("surplus", .int
    2)]
theorem no_agents_verdict : no_agents.verdict = .refused .badShape := by decide +kernel

def no_outcomes : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [.list [], .list []]), ("pick", .int 0), ("payments", ints [2,
    0]), ("surplus", .int 2)]
theorem no_outcomes_verdict : no_outcomes.verdict = .refused .badShape := by decide +kernel

def values_uneven : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, 0], ints [0]]), ("pick", .int 0), ("payments", ints [2,
    0]), ("surplus", .int 2)]
theorem values_uneven_verdict : values_uneven.verdict = .refused .badShape := by decide +kernel

def payment_missing : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, 0], ints [0, 2]]), ("pick", .int 0), ("payments", ints
    [2]), ("surplus", .int 2)]
theorem payment_missing_verdict : payment_missing.verdict = .refused .badShape := by decide +kernel

def outcome_unknown : Raw :=
  .obj [("kind", .text "clarke"), ("values", .list [ints [4, 0], ints [0, 2]]), ("pick", .int 2), ("payments", ints
    [2, 0]), ("surplus", .int 2)]
theorem outcome_unknown_verdict : outcome_unknown.verdict = .refused .badIndex := by decide +kernel

def agent_unknown : Raw :=
  .obj [("kind", .text "rebate"), ("values", .list [ints [4, 0], ints [0, 2]]), ("shares", .list [.frac 1 2, .frac 1
    2]), ("agent", .int 2), ("lie", ints [0, 3]), ("honest", .int 0), ("after", .int 0), ("gain", .frac 1 2)]
theorem agent_unknown_verdict : agent_unknown.verdict = .refused .badIndex := by decide +kernel

def report_missing : Raw :=
  .obj [("kind", .text "collusion"), ("values", .list [ints [0, 5], ints [2, 0], ints [2, 0]]), ("reports", .list
    [ints [0, 5], ints [6, 0]]), ("honest", .int 1), ("after", .int 0)]
theorem report_missing_verdict : report_missing.verdict = .refused .badShape := by decide +kernel

def condition_unknown : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 1], ints [0, 3]]), ("second", .list [ints [0, 0],
    ints [0, (-2)]]), ("pick", .list [ints [1, 0], ints [1, 1]]), ("weights", .list [.list [.int 1, .text "third",
    .int 1, .int 0, .int 1], .list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "firstIn",
    .int 0, .int 0], .list [.int 1, .text "secondIn", .int 1, .int 1]])]
theorem condition_unknown_verdict : condition_unknown.verdict = .refused .unknownWord := by decide +kernel

def condition_length : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 1], ints [0, 3]]), ("second", .list [ints [0, 0],
    ints [0, (-2)]]), ("pick", .list [ints [1, 0], ints [1, 1]]), ("weights", .list [.list [.int 1, .text "first",
    .int 0], .list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "firstIn", .int 0, .int 0],
    .list [.int 1, .text "secondIn", .int 1, .int 1]])]
theorem condition_length_verdict : condition_length.verdict = .refused .badShape := by decide +kernel

def type_unknown : Raw :=
  .obj [("kind", .text "unbalanced"), ("first", .list [ints [0, 1], ints [0, 3]]), ("second", .list [ints [0, 0],
    ints [0, (-2)]]), ("pick", .list [ints [1, 0], ints [1, 1]]), ("weights", .list [.list [.int 1, .text "first",
    .int 0, .int 2, .int 0], .list [.int 1, .text "first", .int 1, .int 0, .int 0], .list [.int 1, .text "firstIn",
    .int 0, .int 0], .list [.int 1, .text "secondIn", .int 1, .int 1]])]
theorem type_unknown_verdict : type_unknown.verdict = .refused .badIndex := by decide +kernel

def transfer_missing : Raw :=
  .obj [("kind", .text "settled"), ("first", .list [ints [1, 0], ints [3, 0]]), ("second", .list [ints [0, 2], ints
    [0, 4]]), ("pick", .list [ints [1, 1], ints [0, 1]]), ("transfers", .list [ints [0], ints [0, (-2)]])]
theorem transfer_missing_verdict : transfer_missing.verdict = .refused .badShape := by decide +kernel

end MechanismConsensus.Suite
