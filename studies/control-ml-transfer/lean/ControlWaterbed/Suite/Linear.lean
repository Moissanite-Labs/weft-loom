import ControlWaterbed.Reader
/-
Written by python/test_control_waterbed.py. Do not edit by hand.
-/
namespace ControlWaterbed.Suite
open Raw

def good_reach_scalar : Raw :=
  .obj [("kind", .text "reach"), ("A", .list [.list [.int 2]]), ("B", .list [.list [.int 3]]), ("inverse",
    .list [.list [.frac 1 3]])]

theorem good_reach_scalar_verdict : verdict good_reach_scalar = .accepted := by decide +kernel

def good_reach_double_integrator : Raw :=
  .obj [("kind", .text "reach"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("inverse", .list [.list [.int (-1), .int 1], .list [.int 1, .int 0]])]

theorem good_reach_double_integrator_verdict : verdict good_reach_double_integrator = .accepted := by decide +kernel

def good_reach_three_states : Raw :=
  .obj [("kind", .text "reach"), ("A", .list [.list [.int 0, .int 1, .int 0], .list [.int 0, .int 0, .int 1],
    .list [.frac 1 2, .int (-1), .int 2]]), ("B", .list [.list [.int 0], .list [.int 0], .list [.int 1]]),
    ("inverse", .list [.list [.int 1, .int (-2), .int 1], .list [.int (-2), .int 1, .int 0], .list [.int 1, .int 0,
    .int 0]])]

theorem good_reach_three_states_verdict : verdict good_reach_three_states = .accepted := by decide +kernel

def good_reach_two_inputs : Raw :=
  .obj [("kind", .text "reach"), ("A", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("inverse", .list [.list [.frac 1 2, .frac (-1) 2],
    .list [.int 0, .frac 1 2], .list [.frac 1 2, .frac (-1) 2], .list [.int 0, .frac 1 2]])]

theorem good_reach_two_inputs_verdict : verdict good_reach_two_inputs = .accepted := by decide +kernel

def good_untouched_growing : Raw :=
  .obj [("kind", .text "untouched"), ("A", .list [.list [.int 2, .int 0], .list [.int 0, .frac 1 2]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("vector", .list [.int 1, .int 0]), ("factor", .int 2)]

theorem good_untouched_growing_verdict : verdict good_untouched_growing = .accepted := by decide +kernel

def good_untouched_filter_first : Raw :=
  .obj [("kind", .text "untouched"), ("A", .list [.list [.int 2, .frac (-3) 2], .list [.int 0, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 1]]), ("vector", .list [.int 1, .int (-1)]), ("factor", .int 2)]

theorem good_untouched_filter_first_verdict : verdict good_untouched_filter_first = .accepted := by decide +kernel

def good_untouched_equal_modes : Raw :=
  .obj [("kind", .text "untouched"), ("A", .list [.list [.frac 1 3, .int 0, .int 0], .list [.int 0, .frac 1 3,
    .int 0], .list [.int 0, .int 0, .int 1]]), ("B", .list [.list [.int 1], .list [.int 1], .list [.int 1]]),
    ("vector", .list [.int 1, .int (-1), .int 0]), ("factor", .frac 1 3)]

theorem good_untouched_equal_modes_verdict : verdict good_untouched_equal_modes = .accepted := by decide +kernel

def good_cancelled_plant_first : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem good_cancelled_plant_first_verdict : verdict good_cancelled_plant_first = .accepted := by decide +kernel

def good_cancelled_alternating : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.frac 1 2, .int 1, .int 0], .list [.int 0, .frac 1 3,
    .int 0], .list [.int 0, .int 0, .frac (-3) 2]]), ("B", .list [.list [.int 1], .list [.int 1], .list [.int 1]]),
    ("C", .list [.list [.int 1, .int 0, .int 0], .list [.int 0, .int 1, .int 0]]), ("reduction",
    .list [.list [.int 1, .int 0, .int 0], .list [.int 0, .int 1, .int 0]]), ("smallA", .list [.list [.frac 1 2,
    .int 1], .list [.int 0, .frac 1 3]]), ("smallB", .list [.list [.int 1], .list [.int 1]]), ("smallC",
    .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("form", .list [.list [.frac 4 3, .frac 4 5],
    .list [.frac 4 5, .frac 129 40]]), ("rate", .frac 9 10), ("mode", .list [.int 0, .int 0, .int 1]), ("factor",
    .frac (-3) 2)]

theorem good_cancelled_alternating_verdict : verdict good_cancelled_alternating = .accepted := by decide +kernel

def good_cancelled_silent : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 0, .int 0], .list [.int 0, .int 3]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("reduction",
    .list [.list [.int 1, .int 0]]), ("smallA", .list [.list [.int 0]]), ("smallB", .list [.list [.int 0]]),
    ("smallC", .list [.list [.int 1]]), ("form", .list [.list [.int 1]]), ("rate", .int 0), ("mode", .list [.int 0,
    .int 1]), ("factor", .int 3)]

theorem good_cancelled_silent_verdict : verdict good_cancelled_silent = .accepted := by decide +kernel

def good_energy_two_steps : Raw :=
  .obj [("kind", .text "energy"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("steps", .int 2), ("start", .list [.int 0, .int 0]), ("target",
    .list [.int 1, .int 0]), ("multiplier", .list [.int 2, .int (-1)]), ("energy", .int 2)]

theorem good_energy_two_steps_verdict : verdict good_energy_two_steps = .accepted := by decide +kernel

def good_energy_five_steps : Raw :=
  .obj [("kind", .text "energy"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("steps", .int 5), ("start", .list [.int 0, .int 0]), ("target",
    .list [.int 1, .int 0]), ("multiplier", .list [.frac 1 10, .frac (-1) 5]), ("energy", .frac 1 10)]

theorem good_energy_five_steps_verdict : verdict good_energy_five_steps = .accepted := by decide +kernel

def good_energy_moving_start : Raw :=
  .obj [("kind", .text "energy"), ("A", .list [.list [.frac 1 2, .int 1], .list [.int 0, .int 2]]), ("B",
    .list [.list [.int 1], .list [.int 1]]), ("steps", .int 3), ("start", .list [.int 1, .int (-1)]), ("target",
    .list [.int 0, .int 0]), ("multiplier", .list [.int (-6), .frac 14 3]), ("energy", .frac 79 12)]

theorem good_energy_moving_start_verdict : verdict good_energy_moving_start = .accepted := by decide +kernel

def good_energy_two_inputs : Raw :=
  .obj [("kind", .text "energy"), ("A", .list [.list [.int 0, .int 1], .list [.int (-1), .int 0]]), ("B",
    .list [.list [.int 1, .int 0], .list [.int 1, .int 1]]), ("steps", .int 2), ("start", .list [.int 1, .int 2]),
    ("target", .list [.int 3, .frac 1 2]), ("multiplier", .list [.frac 4 3, .frac 5 6]), ("energy", .frac 89 12)]

theorem good_energy_two_inputs_verdict : verdict good_energy_two_inputs = .accepted := by decide +kernel

def bad_reach_01 : Raw :=
  .obj [("kind", .text "reach"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("inverse", .list [.list [.int 2, .int 1], .list [.int 1, .int 0]])]

theorem bad_reach_01_verdict : verdict bad_reach_01 = .rejected [.notInverse] := by decide +kernel

def bad_reach_02 : Raw :=
  .obj [("kind", .text "reach"), ("A", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 1, .int 1], .list [.int 1, .int 1]]), ("inverse", .list [.list [.frac 1 2, .frac (-1) 2],
    .list [.int 0, .frac 1 2], .list [.frac 1 2, .frac (-1) 2], .list [.int 0, .frac 1 2]])]

theorem bad_reach_02_verdict : verdict bad_reach_02 = .rejected [.notInverse] := by decide +kernel

def bad_untouched_01 : Raw :=
  .obj [("kind", .text "untouched"), ("A", .list [.list [.int 2, .int 0], .list [.int 0, .frac 1 2]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("vector", .list [.int 0, .int 0]), ("factor", .int 2)]

theorem bad_untouched_01_verdict : verdict bad_untouched_01 = .rejected [.zeroVector] := by decide +kernel

def bad_untouched_02 : Raw :=
  .obj [("kind", .text "untouched"), ("A", .list [.list [.int 2, .int 0], .list [.int 0, .frac 1 2]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("vector", .list [.int 1, .int 0]), ("factor", .int 3)]

theorem bad_untouched_02_verdict : verdict bad_untouched_02 = .rejected [.notEigen] := by decide +kernel

def bad_untouched_03 : Raw :=
  .obj [("kind", .text "untouched"), ("A", .list [.list [.int 2, .int 0], .list [.int 0, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 1]]), ("vector", .list [.int 1, .int 0]), ("factor", .int 2)]

theorem bad_untouched_03_verdict : verdict bad_untouched_03 = .rejected [.inputTouches] := by decide +kernel

def bad_untouched_04 : Raw :=
  .obj [("kind", .text "untouched"), ("A", .list [.list [.int 2, .frac (-3) 2], .list [.int 0, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 1]]), ("vector", .list [.int 1, .int 1]), ("factor", .int 2)]

theorem bad_untouched_04_verdict : verdict bad_untouched_04 = .rejected [.notEigen, .inputTouches] := by decide +kernel

def bad_cancelled_01 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 3]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem bad_cancelled_01_verdict : verdict bad_cancelled_01 = .rejected [.stateMismatch] := by decide +kernel

def bad_cancelled_02 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 1]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem bad_cancelled_02_verdict : verdict bad_cancelled_02 = .rejected [.inputMismatch] := by decide +kernel

def bad_cancelled_03 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .int (-1)]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem bad_cancelled_03_verdict : verdict bad_cancelled_03 = .rejected [.outputMismatch] := by decide +kernel

def bad_cancelled_04 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 0]]), ("rate", .frac 1 4), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem bad_cancelled_04_verdict : verdict bad_cancelled_04 = .rejected [.formNotPositive] := by decide +kernel

def bad_cancelled_05 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int (-1)]]), ("rate", .frac 1 2), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem bad_cancelled_05_verdict : verdict bad_cancelled_05 = .rejected [.formNotPositive, .rateTooFast] := by decide +kernel

def bad_cancelled_06 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .int 1), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem bad_cancelled_06_verdict : verdict bad_cancelled_06 = .rejected [.rateRange] := by decide +kernel

def bad_cancelled_07 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 5), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 2)]

theorem bad_cancelled_07_verdict : verdict bad_cancelled_07 = .rejected [.rateTooFast] := by decide +kernel

def bad_cancelled_08 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 0, .int 0]), ("factor", .int 2)]

theorem bad_cancelled_08_verdict : verdict bad_cancelled_08 = .rejected [.zeroVector] := by decide +kernel

def bad_cancelled_09 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 3, .int 2]), ("factor", .int 3)]

theorem bad_cancelled_09_verdict : verdict bad_cancelled_09 = .rejected [.notEigen] := by decide +kernel

def bad_cancelled_10 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 1, .int 1]), ("factor", .int 2)]

theorem bad_cancelled_10_verdict : verdict bad_cancelled_10 = .rejected [.notEigen, .modeSeen] := by decide +kernel

def bad_cancelled_11 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 2, .int 0], .list [.int 1, .frac 1 2]]), ("B",
    .list [.list [.int 1], .list [.int 0]]), ("C", .list [.list [.int 1, .frac (-3) 2]]), ("reduction",
    .list [.list [.int 2, .int (-3)]]), ("smallA", .list [.list [.frac 1 2]]), ("smallB", .list [.list [.int 2]]),
    ("smallC", .list [.list [.frac 1 2]]), ("form", .list [.list [.int 1]]), ("rate", .frac 1 4), ("mode",
    .list [.int 0, .int 1]), ("factor", .frac 1 2)]

theorem bad_cancelled_11_verdict : verdict bad_cancelled_11 = .rejected [.modeSeen, .modeNotGrowing] := by decide +kernel

def bad_cancelled_12 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 0, .int 0], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("reduction",
    .list [.list [.int 1, .int 0]]), ("smallA", .list [.list [.int 0]]), ("smallB", .list [.list [.int 0]]),
    ("smallC", .list [.list [.int 1]]), ("form", .list [.list [.int 1]]), ("rate", .int 0), ("mode", .list [.int 0,
    .int 1]), ("factor", .int 1)]

theorem bad_cancelled_12_verdict : verdict bad_cancelled_12 = .rejected [.modeNotGrowing] := by decide +kernel

def bad_cancelled_13 : Raw :=
  .obj [("kind", .text "cancelled"), ("A", .list [.list [.int 0, .int 0], .list [.int 0, .int 3]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 1]]), ("reduction",
    .list [.list [.int 1, .int 1]]), ("smallA", .list [.list [.int 0]]), ("smallB", .list [.list [.int 1]]),
    ("smallC", .list [.list [.int 1]]), ("form", .list [.list [.int 1]]), ("rate", .int 0), ("mode", .list [.int 0,
    .int 1]), ("factor", .int 3)]

theorem bad_cancelled_13_verdict : verdict bad_cancelled_13 = .rejected [.stateMismatch, .modeSeen] := by decide +kernel

def bad_energy_01 : Raw :=
  .obj [("kind", .text "energy"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("steps", .int 2), ("start", .list [.int 0, .int 0]), ("target",
    .list [.int 2, .int 2]), ("multiplier", .list [.int 2, .int (-1)]), ("energy", .int 2)]

theorem bad_energy_01_verdict : verdict bad_energy_01 = .rejected [.targetMissed] := by decide +kernel

def bad_energy_02 : Raw :=
  .obj [("kind", .text "energy"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("steps", .int 2), ("start", .list [.int 0, .int 0]), ("target",
    .list [.int 1, .int 0]), ("multiplier", .list [.int 2, .int (-1)]), ("energy", .int 1)]

theorem bad_energy_02_verdict : verdict bad_energy_02 = .rejected [.energyMismatch] := by decide +kernel

def bad_energy_03 : Raw :=
  .obj [("kind", .text "energy"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("steps", .int 4), ("start", .list [.int 0, .int 0]), ("target",
    .list [.int 2, .int 0]), ("multiplier", .list [.frac 1 10, .frac (-1) 5]), ("energy", .frac 1 10)]

theorem bad_energy_03_verdict : verdict bad_energy_03 = .rejected [.targetMissed, .energyMismatch] := by decide +kernel

end ControlWaterbed.Suite
