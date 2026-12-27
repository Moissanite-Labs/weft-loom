import ControlWaterbed.Reader
/-
Written by python/test_control_waterbed.py. Do not edit by hand.
-/
namespace ControlWaterbed.Suite
open Raw

def good_tradeoff_no_feedback : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .int 0]), ("sensitivity", .list [.int 1, .int 0]),
    ("complement", .list [.int 0, .int 0]), ("first", .int 1), ("second", .int 0)]

theorem good_tradeoff_no_feedback_verdict : verdict good_tradeoff_no_feedback = .accepted := by decide +kernel

def good_tradeoff_half : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 1, .int 0]), ("sensitivity", .list [.frac 1 2, .int 0]),
    ("complement", .list [.frac 1 2, .int 0]), ("first", .frac 1 2), ("second", .frac 1 2)]

theorem good_tradeoff_half_verdict : verdict good_tradeoff_half = .accepted := by decide +kernel

def good_tradeoff_three_four_five : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .frac 3 4]), ("sensitivity", .list [.frac 16 25,
    .frac (-12) 25]), ("complement", .list [.frac 9 25, .frac 12 25]), ("first", .frac 4 5), ("second", .frac 3 5)]

theorem good_tradeoff_three_four_five_verdict : verdict good_tradeoff_three_four_five = .accepted := by decide +kernel

def good_tradeoff_quarter_turn : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .int 1]), ("sensitivity", .list [.frac 1 2,
    .frac (-1) 2]), ("complement", .list [.frac 1 2, .frac 1 2]), ("first", .frac 3 4), ("second", .frac 3 4)]

theorem good_tradeoff_quarter_turn_verdict : verdict good_tradeoff_quarter_turn = .accepted := by decide +kernel

def good_tradeoff_near_critical : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.frac (-1) 2, .int 0]), ("sensitivity", .list [.int 2, .int 0]),
    ("complement", .list [.int (-1), .int 0]), ("first", .int 2), ("second", .int 1)]

theorem good_tradeoff_near_critical_verdict : verdict good_tradeoff_near_critical = .accepted := by decide +kernel

def good_waterbed_integrator : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 2), ("peakSquare", .int 4), ("forced", .frac 4 3)]

theorem good_waterbed_integrator_verdict : verdict good_waterbed_integrator = .accepted := by decide +kernel

def good_waterbed_flat_peak : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .frac (-1) 3, .frac (-1) 3, .frac (-1) 3]), ("band",
    .list [.int 0]), ("level", .int 0), ("peakAt", .int 1), ("peakSquare", .frac 16 9), ("forced", .frac 4 3)]

theorem good_waterbed_flat_peak_verdict : verdict good_waterbed_flat_peak = .accepted := by decide +kernel

def good_waterbed_double_integrator : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-2), .int 1]), ("band", .list [.int 0]),
    ("level", .int 0), ("peakAt", .int 2), ("peakSquare", .int 16), ("forced", .frac 4 3)]

theorem good_waterbed_double_integrator_verdict : verdict good_waterbed_double_integrator = .accepted := by decide +kernel

def good_waterbed_two_points : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int 0, .int 1]), ("band", .list [.int 1, .int 3]),
    ("level", .int 0), ("peakAt", .int 0), ("peakSquare", .int 4), ("forced", .int 2)]

theorem good_waterbed_two_points_verdict : verdict good_waterbed_two_points = .accepted := by decide +kernel

def good_waterbed_mild : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .frac (-1) 2]), ("band", .list [.int 0]), ("level",
    .frac 1 2), ("peakAt", .int 2), ("peakSquare", .frac 9 4), ("forced", .frac 7 6)]

theorem good_waterbed_mild_verdict : verdict good_waterbed_mild = .accepted := by decide +kernel

def good_undershoot_first_order : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 3 2]), ("direct", .int (-1)), ("form", .list [.list [.frac 4 3]]), ("zero", .int 2), ("zeroState",
    .list [.frac 2 3]), ("steady", .list [.int 2]), ("time", .int 0)]

theorem good_undershoot_first_order_verdict : verdict good_undershoot_first_order = .accepted := by decide +kernel

def good_undershoot_delay_line : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.int 0, .int 0], .list [.int 1, .int 0]]), ("input",
    .list [.int 1, .int 0]), ("output", .list [.int (-1), .int 2]), ("direct", .int 0), ("form",
    .list [.list [.int 2, .int 0], .list [.int 0, .int 1]]), ("zero", .int 2), ("zeroState", .list [.frac 1 2,
    .frac 1 4]), ("steady", .list [.int 1, .int 1]), ("time", .int 1)]

theorem good_undershoot_delay_line_verdict : verdict good_undershoot_delay_line = .accepted := by decide +kernel

def good_undershoot_later : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.int 0, .int 0], .list [.int 1, .int 0]]), ("input",
    .list [.int 1, .int 0]), ("output", .list [.int (-5), .int 6]), ("direct", .int 1), ("form",
    .list [.list [.int 2, .int 0], .list [.int 0, .int 1]]), ("zero", .int 2), ("zeroState", .list [.frac 1 2,
    .frac 1 4]), ("steady", .list [.int 1, .int 1]), ("time", .int 1)]

theorem good_undershoot_later_verdict : verdict good_undershoot_later = .accepted := by decide +kernel

def good_undershoot_slow : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 9 10]]), ("input", .list [.int 1]), ("output",
    .list [.frac 3 10]), ("direct", .int (-1)), ("form", .list [.list [.frac 100 19]]), ("zero", .frac 6 5),
    ("zeroState", .list [.frac 10 3]), ("steady", .list [.int 10]), ("time", .int 0)]

theorem good_undershoot_slow_verdict : verdict good_undershoot_slow = .accepted := by decide +kernel

def good_first_move_one : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .int (-1)), ("zeros", .list [.int 2]), ("wrongWay", .bool true)]

theorem good_first_move_one_verdict : verdict good_first_move_one = .accepted := by decide +kernel

def good_first_move_two : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .int 1), ("zeros", .list [.int 2, .int 3]), ("wrongWay", .bool false)]

theorem good_first_move_two_verdict : verdict good_first_move_two = .accepted := by decide +kernel

def good_first_move_three : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .frac 1 2), ("zeros", .list [.frac 3 2, .int 2, .frac 11 10]),
    ("wrongWay", .bool true)]

theorem good_first_move_three_verdict : verdict good_first_move_three = .accepted := by decide +kernel

def good_first_move_none : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .int 5), ("zeros", .list []), ("wrongWay", .bool false)]

theorem good_first_move_none_verdict : verdict good_first_move_none = .accepted := by decide +kernel

def bad_tradeoff_01 : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .frac 3 4]), ("sensitivity", .list [.frac 1 2,
    .frac (-12) 25]), ("complement", .list [.frac 9 25, .frac 12 25]), ("first", .frac 4 5), ("second", .frac 3 5)]

theorem bad_tradeoff_01_verdict : verdict bad_tradeoff_01 = .rejected [.sensitivityMismatch, .complementMismatch] := by decide +kernel

def bad_tradeoff_02 : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .int 0]), ("sensitivity", .list [.frac 1 2, .int 0]),
    ("complement", .list [.int 0, .int 0]), ("first", .frac 1 2), ("second", .frac 1 2)]

theorem bad_tradeoff_02_verdict : verdict bad_tradeoff_02 = .rejected [.sensitivityMismatch] := by decide +kernel

def bad_tradeoff_03 : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .frac 3 4]), ("sensitivity", .list [.frac 16 25,
    .frac (-12) 25]), ("complement", .list [.int 0, .frac 3 5]), ("first", .frac 4 5), ("second", .frac 3 5)]

theorem bad_tradeoff_03_verdict : verdict bad_tradeoff_03 = .rejected [.complementMismatch] := by decide +kernel

def bad_tradeoff_04 : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .frac 3 4]), ("sensitivity", .list [.frac 16 25,
    .frac (-12) 25]), ("complement", .list [.frac 9 25, .frac 12 25]), ("first", .frac (-4) 5), ("second",
    .frac 3 5)]

theorem bad_tradeoff_04_verdict : verdict bad_tradeoff_04 = .rejected [.boundNegative] := by decide +kernel

def bad_tradeoff_05 : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .int 0]), ("sensitivity", .list [.int 0, .int 0]),
    ("complement", .list [.int 0, .int 0]), ("first", .int 0), ("second", .int 0)]

theorem bad_tradeoff_05_verdict : verdict bad_tradeoff_05 = .rejected [.sensitivityMismatch] := by decide +kernel

def bad_tradeoff_06 : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .frac 3 4]), ("sensitivity", .list [.frac 16 25,
    .frac (-12) 25]), ("complement", .list [.frac 9 25, .frac 12 25]), ("first", .frac 3 5), ("second", .frac 3 5)]

theorem bad_tradeoff_06_verdict : verdict bad_tradeoff_06 = .rejected [.firstBoundExceeded] := by decide +kernel

def bad_tradeoff_07 : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 0, .frac 3 4]), ("sensitivity", .list [.frac 16 25,
    .frac (-12) 25]), ("complement", .list [.frac 9 25, .frac 12 25]), ("first", .frac 4 5), ("second", .frac 2 5)]

theorem bad_tradeoff_07_verdict : verdict bad_tradeoff_07 = .rejected [.secondBoundExceeded] := by decide +kernel

def bad_waterbed_01 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 2, .int (-2)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 2), ("peakSquare", .int 16), ("forced", .frac 4 3)]

theorem bad_waterbed_01_verdict : verdict bad_waterbed_01 = .rejected [.firstNotOne] := by decide +kernel

def bad_waterbed_02 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int 0, .int 0, .int 0, .int (-1)]), ("band",
    .list [.int 0]), ("level", .int 0), ("peakAt", .int 1), ("peakSquare", .int 0), ("forced", .frac 4 3)]

theorem bad_waterbed_02_verdict : verdict bad_waterbed_02 = .rejected [.tooManySamples] := by decide +kernel

def bad_waterbed_03 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int (-1)), ("peakAt", .int 2), ("peakSquare", .int 4), ("forced", .frac 4 3)]

theorem bad_waterbed_03_verdict : verdict bad_waterbed_03 = .rejected [.levelNegative] := by decide +kernel

def bad_waterbed_04 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0, .int 1]),
    ("level", .int 1), ("peakAt", .int 2), ("peakSquare", .int 4), ("forced", .int 1)]

theorem bad_waterbed_04_verdict : verdict bad_waterbed_04 = .rejected [.bandNotQuiet] := by decide +kernel

def bad_waterbed_05 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 0), ("peakSquare", .int 4), ("forced", .frac 4 3)]

theorem bad_waterbed_05_verdict : verdict bad_waterbed_05 = .rejected [.peakInBand, .peakMismatch] := by decide +kernel

def bad_waterbed_06 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 6), ("peakSquare", .int 4), ("forced", .frac 4 3)]

theorem bad_waterbed_06_verdict : verdict bad_waterbed_06 = .rejected [.peakInBand] := by decide +kernel

def bad_waterbed_07 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 2), ("peakSquare", .int 5), ("forced", .frac 4 3)]

theorem bad_waterbed_07_verdict : verdict bad_waterbed_07 = .rejected [.peakMismatch] := by decide +kernel

def bad_waterbed_08 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 1), ("peakSquare", .int 2), ("forced", .frac 4 3)]

theorem bad_waterbed_08_verdict : verdict bad_waterbed_08 = .rejected [.peakMismatch] := by decide +kernel

def bad_waterbed_09 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 2), ("peakSquare", .int 4), ("forced", .frac 3 2)]

theorem bad_waterbed_09_verdict : verdict bad_waterbed_09 = .rejected [.peakNotForced] := by decide +kernel

def bad_waterbed_10 : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.int 0]), ("level",
    .int 0), ("peakAt", .int 2), ("peakSquare", .int 4), ("forced", .int (-1))]

theorem bad_waterbed_10_verdict : verdict bad_waterbed_10 = .rejected [.peakNotForced] := by decide +kernel

def bad_undershoot_01 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 3 2]), ("direct", .int (-1)), ("form", .list [.list [.int 0]]), ("zero", .int 2), ("zeroState",
    .list [.frac 2 3]), ("steady", .list [.int 2]), ("time", .int 0)]

theorem bad_undershoot_01_verdict : verdict bad_undershoot_01 = .rejected [.firstNotStable] := by decide +kernel

def bad_undershoot_02 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 3 2]), ("direct", .int (-1)), ("form", .list [.list [.frac 4 3]]), ("zero", .int 3), ("zeroState",
    .list [.frac 2 3]), ("steady", .list [.int 2]), ("time", .int 0)]

theorem bad_undershoot_02_verdict : verdict bad_undershoot_02 = .rejected [.zeroMismatch] := by decide +kernel

def bad_undershoot_03 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.int 0, .int 0], .list [.int 1, .int 0]]), ("input",
    .list [.int 1, .int 0]), ("output", .list [.frac 9 4, .frac (-1) 2]), ("direct", .int (-1)), ("form",
    .list [.list [.int 2, .int 0], .list [.int 0, .int 1]]), ("zero", .frac 1 4), ("zeroState", .list [.int 4,
    .int 16]), ("steady", .list [.int 1, .int 1]), ("time", .int 0)]

theorem bad_undershoot_03_verdict : verdict bad_undershoot_03 = .rejected [.zeroNotBeyondOne] := by decide +kernel

def bad_undershoot_04 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 1 4]), ("direct", .int 1), ("form", .list [.list [.frac 4 3]]), ("zero", .frac 1 4), ("zeroState",
    .list [.int (-4)]), ("steady", .list [.int 2]), ("time", .int 0)]

theorem bad_undershoot_04_verdict : verdict bad_undershoot_04 = .rejected [.zeroNotBeyondOne, .stepNotNegative] := by decide +kernel

def bad_undershoot_05 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 3 2]), ("direct", .int (-1)), ("form", .list [.list [.frac 4 3]]), ("zero", .int 2), ("zeroState",
    .list [.int 1]), ("steady", .list [.int 2]), ("time", .int 0)]

theorem bad_undershoot_05_verdict : verdict bad_undershoot_05 = .rejected [.zeroMismatch] := by decide +kernel

def bad_undershoot_06 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 3 2]), ("direct", .int (-1)), ("form", .list [.list [.frac 4 3]]), ("zero", .int 2), ("zeroState",
    .list [.frac 2 3]), ("steady", .list [.int 3]), ("time", .int 0)]

theorem bad_undershoot_06_verdict : verdict bad_undershoot_06 = .rejected [.steadyMismatch] := by decide +kernel

def bad_undershoot_07 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac (-3) 2]), ("direct", .int 1), ("form", .list [.list [.frac 4 3]]), ("zero", .int 2), ("zeroState",
    .list [.frac 2 3]), ("steady", .list [.int 2]), ("time", .int 2)]

theorem bad_undershoot_07_verdict : verdict bad_undershoot_07 = .rejected [.finalNotPositive] := by decide +kernel

def bad_undershoot_08 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 1 2]), ("direct", .int (-1)), ("form", .list [.list [.frac 4 3]]), ("zero", .int 1), ("zeroState",
    .list [.int 2]), ("steady", .list [.int 2]), ("time", .int 0)]

theorem bad_undershoot_08_verdict : verdict bad_undershoot_08 = .rejected [.zeroNotBeyondOne, .finalNotPositive] := by decide +kernel

def bad_undershoot_09 : Raw :=
  .obj [("kind", .text "undershoot"), ("A", .list [.list [.frac 1 2]]), ("input", .list [.int 1]), ("output",
    .list [.frac 3 2]), ("direct", .int (-1)), ("form", .list [.list [.frac 4 3]]), ("zero", .int 2), ("zeroState",
    .list [.frac 2 3]), ("steady", .list [.int 2]), ("time", .int 1)]

theorem bad_undershoot_09_verdict : verdict bad_undershoot_09 = .rejected [.stepNotNegative] := by decide +kernel

def bad_firstMove_01 : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .int 0), ("zeros", .list [.int 2]), ("wrongWay", .bool true)]

theorem bad_firstMove_01_verdict : verdict bad_firstMove_01 = .rejected [.gainZero] := by decide +kernel

def bad_firstMove_02 : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .int (-1)), ("zeros", .list [.int 1]), ("wrongWay", .bool true)]

theorem bad_firstMove_02_verdict : verdict bad_firstMove_02 = .rejected [.zeroNotBeyondOne] := by decide +kernel

def bad_firstMove_03 : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .int (-1)), ("zeros", .list [.int 2]), ("wrongWay", .bool false)]

theorem bad_firstMove_03_verdict : verdict bad_firstMove_03 = .rejected [.verdictMismatch] := by decide +kernel

def bad_firstMove_04 : Raw :=
  .obj [("kind", .text "firstMove"), ("gain", .int 1), ("zeros", .list [.int 2, .frac 1 2]), ("wrongWay",
    .bool true)]

theorem bad_firstMove_04_verdict : verdict bad_firstMove_04 = .rejected [.zeroNotBeyondOne, .verdictMismatch] := by decide +kernel

end ControlWaterbed.Suite
