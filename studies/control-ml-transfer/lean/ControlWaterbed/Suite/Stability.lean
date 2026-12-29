import ControlWaterbed.Reader
/-
Written by python/test_control_waterbed.py. Do not edit by hand.
-/
namespace ControlWaterbed.Suite
open Raw

def good_stein_scalar : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac (-1) 2]]), ("form", .list [.list [.frac 4 3]]), ("loss",
    .list [.list [.int 1]]), ("rate", .frac 3 4)]

theorem good_stein_scalar_verdict : verdict good_stein_scalar = .accepted := by decide +kernel

def good_stein_shear : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("rate", .frac 243 1928)]

theorem good_stein_shear_verdict : verdict good_stein_shear = .accepted := by decide +kernel

def good_stein_spring : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.int 0, .int 1], .list [.frac (-9) 10, .frac 3 10]]), ("form",
    .list [.list [.frac 1715 176, .frac (-135) 88], .list [.frac (-135) 88, .frac 475 44]]), ("loss",
    .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("rate", .frac 176 3615)]

theorem good_stein_spring_verdict : verdict good_stein_spring = .accepted := by decide +kernel

def good_stein_three_states : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .int 1, .int 0], .list [.int 0, .frac 1 3, .int 1],
    .list [.frac 1 5, .int 0, .frac 1 4]]), ("form", .list [.list [.frac 3302756 966249, .frac 1267351 322083,
    .frac 1611700 322083], .list [.frac 1267351 322083, .frac 6803707 858888, .frac 1833265 214722],
    .list [.frac 1611700 322083, .frac 1833265 214722, .frac 1510550 107361]]), ("loss", .list [.list [.int 1,
    .int 0, .int 0], .list [.int 0, .int 1, .int 0], .list [.int 0, .int 0, .int 1]]), ("rate",
    .frac 7729992 196415011)]

theorem good_stein_three_states_verdict : verdict good_stein_three_states = .accepted := by decide +kernel

def good_schur_shear : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("stable",
    .bool true)]

theorem good_schur_shear_verdict : verdict good_schur_shear = .accepted := by decide +kernel

def good_schur_spring : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.int 0, .int 1], .list [.frac (-9) 10, .frac 3 10]]), ("stable",
    .bool true)]

theorem good_schur_spring_verdict : verdict good_schur_spring = .accepted := by decide +kernel

def good_schur_quarter_turn : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.int 0, .int (-1)], .list [.int 1, .int 0]]), ("stable",
    .bool false)]

theorem good_schur_quarter_turn_verdict : verdict good_schur_quarter_turn = .accepted := by decide +kernel

def good_schur_unit_root : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.int 1, .int 0], .list [.int 0, .frac 1 2]]), ("stable",
    .bool false)]

theorem good_schur_unit_root_verdict : verdict good_schur_unit_root = .accepted := by decide +kernel

def good_schur_growing : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.int 0, .int 1], .list [.int 2, .frac 1 2]]), ("stable",
    .bool false)]

theorem good_schur_growing_verdict : verdict good_schur_growing = .accepted := by decide +kernel

def good_hurwitz_spiral : Raw :=
  .obj [("kind", .text "hurwitz"), ("A", .list [.list [.int (-1), .int (-2)], .list [.int 2, .int (-1)]]), ("stable",
    .bool true)]

theorem good_hurwitz_spiral_verdict : verdict good_hurwitz_spiral = .accepted := by decide +kernel

def good_hurwitz_shear : Raw :=
  .obj [("kind", .text "hurwitz"), ("A", .list [.list [.int (-1), .int 100], .list [.int 0, .frac (-1) 10]]),
    ("stable", .bool true)]

theorem good_hurwitz_shear_verdict : verdict good_hurwitz_shear = .accepted := by decide +kernel

def good_hurwitz_saddle : Raw :=
  .obj [("kind", .text "hurwitz"), ("A", .list [.list [.int 1, .int 0], .list [.int 0, .int (-3)]]), ("stable",
    .bool false)]

theorem good_hurwitz_saddle_verdict : verdict good_hurwitz_saddle = .accepted := by decide +kernel

def good_hurwitz_undamped : Raw :=
  .obj [("kind", .text "hurwitz"), ("A", .list [.list [.int 0, .int 1], .list [.int (-1), .int 0]]), ("stable",
    .bool false)]

theorem good_hurwitz_undamped_verdict : verdict good_hurwitz_undamped = .accepted := by decide +kernel

def good_cayley_scalar : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-10)]]), ("form", .list [.list [.frac 1 20]]), ("loss",
    .list [.list [.int 1]]), ("length", .int 1), ("step", .list [.list [.frac (-2) 3]])]

theorem good_cayley_scalar_verdict : verdict good_cayley_scalar = .accepted := by decide +kernel

def good_cayley_spiral : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-1), .int (-2)], .list [.int 2, .int (-1)]]), ("form",
    .list [.list [.frac 1 2, .int 0], .list [.int 0, .frac 1 2]]), ("loss", .list [.list [.int 1, .int 0],
    .list [.int 0, .int 1]]), ("length", .frac 1 2), ("step", .list [.list [.frac 11 29, .frac (-16) 29],
    .list [.frac 16 29, .frac 11 29]])]

theorem good_cayley_spiral_verdict : verdict good_cayley_spiral = .accepted := by decide +kernel

def good_cayley_long_step : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-1), .int (-2)], .list [.int 2, .int (-1)]]), ("form",
    .list [.list [.frac 1 2, .int 0], .list [.int 0, .frac 1 2]]), ("loss", .list [.list [.int 1, .int 0],
    .list [.int 0, .int 1]]), ("length", .int 100), ("step", .list [.list [.frac (-12499) 12601, .frac (-200) 12601],
    .list [.frac 200 12601, .frac (-12499) 12601]])]

theorem good_cayley_long_step_verdict : verdict good_cayley_long_step = .accepted := by decide +kernel

def good_cayley_three_states : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-1), .int 1, .int 0], .list [.int 0, .int (-2), .int 1],
    .list [.int 0, .int 0, .frac (-1) 2]]), ("form", .list [.list [.frac 1 2, .frac 1 6, .frac 1 9],
    .list [.frac 1 6, .frac 1 3, .frac 8 45], .list [.frac 1 9, .frac 8 45, .frac 61 45]]), ("loss",
    .list [.list [.int 1, .int 0, .int 0], .list [.int 0, .int 1, .int 0], .list [.int 0, .int 0, .int 1]]),
    ("length", .int 2), ("step", .list [.list [.int 0, .frac 1 3, .frac 2 9], .list [.int 0, .frac (-1) 3,
    .frac 4 9], .list [.int 0, .int 0, .frac 1 3]])]

theorem good_cayley_three_states_verdict : verdict good_cayley_three_states = .accepted := by decide +kernel

def good_euler_short : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .frac 1 3), ("regime",
    .text "decays")]

theorem good_euler_short_verdict : verdict good_euler_short = .accepted := by decide +kernel

def good_euler_limit : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .frac 2 5), ("regime",
    .text "keeps")]

theorem good_euler_limit_verdict : verdict good_euler_limit = .accepted := by decide +kernel

def good_euler_long : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .frac 1 2), ("regime",
    .text "grows")]

theorem good_euler_long_verdict : verdict good_euler_long = .accepted := by decide +kernel

def good_euler_no_turn : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 3), ("turn", .int 0), ("length", .frac 2 3), ("regime",
    .text "keeps")]

theorem good_euler_no_turn_verdict : verdict good_euler_no_turn = .accepted := by decide +kernel

def good_switching_shears : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27, .frac 4 3]]), ("vector", .list [.int 3, .int 1]),
    ("factor", .frac 9 4)]

theorem good_switching_shears_verdict : verdict good_switching_shears = .accepted := by decide +kernel

def good_switching_sign_change : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac (-1) 2, .int 0], .list [.frac (-4) 3, .frac (-1) 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27, .frac 4 3]]), ("vector", .list [.int 3, .int 1]),
    ("factor", .frac (-9) 4)]

theorem good_switching_sign_change_verdict : verdict good_switching_sign_change = .accepted := by decide +kernel

def good_switching_three_states : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3, .int 0], .list [.int 0, .frac 1 2,
    .int 0], .list [.int 0, .int 0, .frac 1 2]]), ("second", .list [.list [.frac 1 2, .int 0, .int 0],
    .list [.frac 4 3, .frac 1 2, .int 0], .list [.int 0, .int 0, .int 0]]), ("firstForm", .list [.list [.frac 4 3,
    .frac 32 27, .int 0], .list [.frac 32 27, .frac 1604 243, .int 0], .list [.int 0, .int 0, .frac 4 3]]),
    ("secondForm", .list [.list [.frac 1604 243, .frac 32 27, .int 0], .list [.frac 32 27, .frac 4 3, .int 0],
    .list [.int 0, .int 0, .int 1]]), ("vector", .list [.int 3, .int 1, .int 0]), ("factor", .frac 9 4)]

theorem good_switching_three_states_verdict : verdict good_switching_three_states = .accepted := by decide +kernel

def good_common_turns : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("modes",
    .list [.list [.list [.int 0, .frac 1 2], .list [.frac (-1) 2, .int 0]], .list [.list [.frac 1 2, .int 0],
    .list [.int 0, .frac (-1) 3]], .list [.list [.frac 1 4, .frac 1 4], .list [.frac 1 4, .frac 1 4]]]), ("rate",
    .frac 1 4)]

theorem good_common_turns_verdict : verdict good_common_turns = .accepted := by decide +kernel

def good_common_weighted : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int 4]]), ("modes",
    .list [.list [.list [.frac 1 2, .frac 1 2], .list [.int 0, .frac 1 2]], .list [.list [.frac 1 2, .int 0],
    .list [.frac 1 8, .frac 1 2]]]), ("rate", .frac 3 4)]

theorem good_common_weighted_verdict : verdict good_common_weighted = .accepted := by decide +kernel

def good_common_single : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 2]]), ("modes", .list [.list [.list [.frac (-9) 10]]]),
    ("rate", .frac 81 100)]

theorem good_common_single_verdict : verdict good_common_single = .accepted := by decide +kernel

def good_common_stop_at_once : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1]]), ("modes", .list [.list [.list [.int 0]]]),
    ("rate", .int 0)]

theorem good_common_stop_at_once_verdict : verdict good_common_stop_at_once = .accepted := by decide +kernel

def good_dwell_shears : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 2), ("modes", .list [.list [.list [.frac 1 2, .frac 4 3],
    .list [.int 0, .frac 1 2]], .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]]), ("forms",
    .list [.list [.list [.int 1, .int 0], .list [.int 0, .int 20]], .list [.list [.int 20, .int 0], .list [.int 0,
    .int 1]]]), ("rate", .frac 9 20), ("jump", .int 20), ("stay", .int 4)]

theorem good_dwell_shears_verdict : verdict good_dwell_shears = .accepted := by decide +kernel

def good_dwell_longer : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 2), ("modes", .list [.list [.list [.frac 1 2, .frac 4 3],
    .list [.int 0, .frac 1 2]], .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]]), ("forms",
    .list [.list [.list [.int 1, .int 0], .list [.int 0, .int 9]], .list [.list [.int 9, .int 0], .list [.int 0,
    .int 1]]]), ("rate", .frac 3 5), ("jump", .int 9), ("stay", .int 5)]

theorem good_dwell_longer_verdict : verdict good_dwell_longer = .accepted := by decide +kernel

def good_dwell_scalar : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 1]], .list [.list [.int 1]]]), ("rate",
    .frac 1 4), ("jump", .int 1), ("stay", .int 1)]

theorem good_dwell_scalar_verdict : verdict good_dwell_scalar = .accepted := by decide +kernel

def good_dwell_stop_at_once : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.int 0]]]), ("forms",
    .list [.list [.list [.int 1]]]), ("rate", .int 0), ("jump", .int 1), ("stay", .int 1)]

theorem good_dwell_stop_at_once_verdict : verdict good_dwell_stop_at_once = .accepted := by decide +kernel

def bad_stein_01 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.int 0, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("rate", .frac 243 1928)]

theorem bad_stein_01_verdict : verdict bad_stein_01 = .rejected [.formNotPositive, .steinMismatch, .rateTooFast] := by decide +kernel

def bad_stein_02 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.int 2]]), ("form", .list [.list [.frac (-1) 3]]), ("loss",
    .list [.list [.int 1]]), ("rate", .frac 3 4)]

theorem bad_stein_02_verdict : verdict bad_stein_02 = .rejected [.formNotPositive] := by decide +kernel

def bad_stein_03 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac (-1) 2]]), ("form", .list [.list [.frac (-4) 3]]),
    ("loss", .list [.list [.int (-1)]]), ("rate", .frac 3 4)]

theorem bad_stein_03_verdict : verdict bad_stein_03 = .rejected [.formNotPositive, .lossNotPositive] := by decide +kernel

def bad_stein_04 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 0]]), ("rate", .int 1)]

theorem bad_stein_04_verdict : verdict bad_stein_04 = .rejected [.lossNotPositive, .steinMismatch, .rateTooFast] := by decide +kernel

def bad_stein_05 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1,
    .frac 1 2], .list [.int 0, .int 1]]), ("rate", .frac 243 1928)]

theorem bad_stein_05_verdict : verdict bad_stein_05 = .rejected [.steinMismatch] := by decide +kernel

def bad_stein_06 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("rate", .int 0)]

theorem bad_stein_06_verdict : verdict bad_stein_06 = .rejected [.rateRange] := by decide +kernel

def bad_stein_07 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("rate", .int 2)]

theorem bad_stein_07_verdict : verdict bad_stein_07 = .rejected [.rateRange, .rateTooFast] := by decide +kernel

def bad_stein_08 : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("rate", .int 1)]

theorem bad_stein_08_verdict : verdict bad_stein_08 = .rejected [.rateTooFast] := by decide +kernel

def bad_schur_01 : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("stable",
    .bool false)]

theorem bad_schur_01_verdict : verdict bad_schur_01 = .rejected [.verdictMismatch] := by decide +kernel

def bad_schur_02 : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.int 1, .int 0], .list [.int 0, .frac 1 2]]), ("stable",
    .bool true)]

theorem bad_schur_02_verdict : verdict bad_schur_02 = .rejected [.verdictMismatch] := by decide +kernel

def bad_hurwitz_01 : Raw :=
  .obj [("kind", .text "hurwitz"), ("A", .list [.list [.int (-1), .int (-2)], .list [.int 2, .int (-1)]]), ("stable",
    .bool false)]

theorem bad_hurwitz_01_verdict : verdict bad_hurwitz_01 = .rejected [.verdictMismatch] := by decide +kernel

def bad_hurwitz_02 : Raw :=
  .obj [("kind", .text "hurwitz"), ("A", .list [.list [.int 0, .int 1], .list [.int (-1), .int 0]]), ("stable",
    .bool true)]

theorem bad_hurwitz_02_verdict : verdict bad_hurwitz_02 = .rejected [.verdictMismatch] := by decide +kernel

def bad_cayley_01 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int 1]]), ("form", .list [.list [.frac (-1) 2]]), ("loss",
    .list [.list [.int 1]]), ("length", .int 1), ("step", .list [.list [.int 3]])]

theorem bad_cayley_01_verdict : verdict bad_cayley_01 = .rejected [.formNotPositive] := by decide +kernel

def bad_cayley_02 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int 0]]), ("form", .list [.list [.int 1]]), ("loss",
    .list [.list [.int 0]]), ("length", .int 1), ("step", .list [.list [.int 1]])]

theorem bad_cayley_02_verdict : verdict bad_cayley_02 = .rejected [.lossNotPositive] := by decide +kernel

def bad_cayley_03 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-10)]]), ("form", .list [.list [.frac (-1) 20]]),
    ("loss", .list [.list [.int (-1)]]), ("length", .int 1), ("step", .list [.list [.frac (-2) 3]])]

theorem bad_cayley_03_verdict : verdict bad_cayley_03 = .rejected [.formNotPositive, .lossNotPositive] := by decide +kernel

def bad_cayley_04 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-10)]]), ("form", .list [.list [.int 0]]), ("loss",
    .list [.list [.int 1]]), ("length", .int 1), ("step", .list [.list [.frac (-2) 3]])]

theorem bad_cayley_04_verdict : verdict bad_cayley_04 = .rejected [.formNotPositive, .lyapunovMismatch] := by decide +kernel

def bad_cayley_05 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-1), .int (-2)], .list [.int 2, .int (-1)]]), ("form",
    .list [.list [.frac 1 2, .int 0], .list [.int 0, .frac 1 2]]), ("loss", .list [.list [.int (-1), .int 0],
    .list [.int 0, .int 1]]), ("length", .frac 1 2), ("step", .list [.list [.frac 11 29, .frac (-16) 29],
    .list [.frac 16 29, .frac 11 29]])]

theorem bad_cayley_05_verdict : verdict bad_cayley_05 = .rejected [.lossNotPositive, .lyapunovMismatch] := by decide +kernel

def bad_cayley_06 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-1), .int (-2)], .list [.int 2, .int (-1)]]), ("form",
    .list [.list [.int 1, .int 0], .list [.int 0, .frac 1 2]]), ("loss", .list [.list [.int 1, .int 0],
    .list [.int 0, .int 1]]), ("length", .frac 1 2), ("step", .list [.list [.frac 11 29, .frac (-16) 29],
    .list [.frac 16 29, .frac 11 29]])]

theorem bad_cayley_06_verdict : verdict bad_cayley_06 = .rejected [.lyapunovMismatch] := by decide +kernel

def bad_cayley_07 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-10)]]), ("form", .list [.list [.frac 1 20]]), ("loss",
    .list [.list [.int 1]]), ("length", .int 0), ("step", .list [.list [.int 1]])]

theorem bad_cayley_07_verdict : verdict bad_cayley_07 = .rejected [.stepNotPositive] := by decide +kernel

def bad_cayley_08 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-10)]]), ("form", .list [.list [.frac 1 20]]), ("loss",
    .list [.list [.int 1]]), ("length", .frac (-1) 10), ("step", .list [.list [.int 3]])]

theorem bad_cayley_08_verdict : verdict bad_cayley_08 = .rejected [.stepNotPositive] := by decide +kernel

def bad_cayley_09 : Raw :=
  .obj [("kind", .text "cayley"), ("A", .list [.list [.int (-1), .int (-2)], .list [.int 2, .int (-1)]]), ("form",
    .list [.list [.frac 1 2, .int 0], .list [.int 0, .frac 1 2]]), ("loss", .list [.list [.int 1, .int 0],
    .list [.int 0, .int 1]]), ("length", .frac 1 3), ("step", .list [.list [.frac 11 29, .frac (-16) 29],
    .list [.frac 16 29, .frac 11 29]])]

theorem bad_cayley_09_verdict : verdict bad_cayley_09 = .rejected [.cayleyMismatch] := by decide +kernel

def bad_euler_01 : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int (-1)), ("turn", .int 0), ("length", .frac 2 3), ("regime",
    .text "grows")]

theorem bad_euler_01_verdict : verdict bad_euler_01 = .rejected [.dampingNotPositive] := by decide +kernel

def bad_euler_02 : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 0), ("turn", .int 0), ("length", .frac 2 3), ("regime",
    .text "grows")]

theorem bad_euler_02_verdict : verdict bad_euler_02 = .rejected [.dampingNotPositive] := by decide +kernel

def bad_euler_03 : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .int (-1)), ("regime",
    .text "decays")]

theorem bad_euler_03_verdict : verdict bad_euler_03 = .rejected [.stepNotPositive] := by decide +kernel

def bad_euler_04 : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .int 0), ("regime", .text "decays")]

theorem bad_euler_04_verdict : verdict bad_euler_04 = .rejected [.stepNotPositive] := by decide +kernel

def bad_euler_05 : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .frac 1 3), ("regime",
    .text "keeps")]

theorem bad_euler_05_verdict : verdict bad_euler_05 = .rejected [.regimeMismatch] := by decide +kernel

def bad_euler_06 : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .frac 39 100), ("regime",
    .text "keeps")]

theorem bad_euler_06_verdict : verdict bad_euler_06 = .rejected [.regimeMismatch] := by decide +kernel

def bad_switching_01 : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("secondForm", .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27,
    .frac 4 3]]), ("vector", .list [.int 3, .int 1]), ("factor", .frac 9 4)]

theorem bad_switching_01_verdict : verdict bad_switching_01 = .rejected [.firstNotStable] := by decide +kernel

def bad_switching_02 : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.int 0, .int 0], .list [.int 0, .int 0]]), ("vector", .list [.int 3, .int 1]), ("factor",
    .frac 9 4)]

theorem bad_switching_02_verdict : verdict bad_switching_02 = .rejected [.secondNotStable] := by decide +kernel

def bad_switching_03 : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27, .frac 4 3]]), ("vector", .list [.int 0, .int 0]),
    ("factor", .frac 9 4)]

theorem bad_switching_03_verdict : verdict bad_switching_03 = .rejected [.zeroVector] := by decide +kernel

def bad_switching_04 : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27, .frac 4 3]]), ("vector", .list [.int 1, .int 0]),
    ("factor", .frac 9 4)]

theorem bad_switching_04_verdict : verdict bad_switching_04 = .rejected [.notEigen] := by decide +kernel

def bad_switching_05 : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27, .frac 4 3]]), ("vector", .list [.int 3, .int 1]),
    ("factor", .int 1)]

theorem bad_switching_05_verdict : verdict bad_switching_05 = .rejected [.notEigen, .modeNotGrowing] := by decide +kernel

def bad_switching_06 : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27, .frac 4 3]]), ("vector", .list [.int 1,
    .int (-3)]), ("factor", .frac 1 36)]

theorem bad_switching_06_verdict : verdict bad_switching_06 = .rejected [.modeNotGrowing] := by decide +kernel

def bad_common_01 : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 0, .int 0], .list [.int 0, .int 0]]), ("modes",
    .list [.list [.list [.int 0, .frac 1 2], .list [.frac (-1) 2, .int 0]], .list [.list [.frac 1 2, .int 0],
    .list [.int 0, .frac (-1) 3]], .list [.list [.frac 1 4, .frac 1 4], .list [.frac 1 4, .frac 1 4]]]), ("rate",
    .frac 1 4)]

theorem bad_common_01_verdict : verdict bad_common_01 = .rejected [.formNotPositive] := by decide +kernel

def bad_common_02 : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int (-1)]]), ("modes",
    .list [.list [.list [.int 0, .frac 1 2], .list [.frac (-1) 2, .int 0]], .list [.list [.frac 1 2, .int 0],
    .list [.int 0, .frac (-1) 3]], .list [.list [.frac 1 4, .frac 1 4], .list [.frac 1 4, .frac 1 4]]]), ("rate",
    .frac 1 4)]

theorem bad_common_02_verdict : verdict bad_common_02 = .rejected [.formNotPositive, .modeNotContracting] := by decide +kernel

def bad_common_03 : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("modes",
    .list [.list [.list [.int 0, .frac 1 2], .list [.frac (-1) 2, .int 0]], .list [.list [.frac 1 2, .int 0],
    .list [.int 0, .frac (-1) 3]], .list [.list [.frac 1 4, .frac 1 4], .list [.frac 1 4, .frac 1 4]]]), ("rate",
    .int 1)]

theorem bad_common_03_verdict : verdict bad_common_03 = .rejected [.rateRange] := by decide +kernel

def bad_common_04 : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("modes",
    .list [.list [.list [.int 0, .frac 1 2], .list [.frac (-1) 2, .int 0]], .list [.list [.frac 1 2, .int 0],
    .list [.int 0, .frac (-1) 3]], .list [.list [.frac 1 4, .frac 1 4], .list [.frac 1 4, .frac 1 4]]]), ("rate",
    .int (-1))]

theorem bad_common_04_verdict : verdict bad_common_04 = .rejected [.rateRange, .modeNotContracting] := by decide +kernel

def bad_common_05 : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("modes",
    .list [.list [.list [.int 0, .frac 1 2], .list [.frac (-1) 2, .int 0]], .list [.list [.frac 1 2, .int 0],
    .list [.int 0, .frac (-1) 3]], .list [.list [.frac 1 4, .frac 1 4], .list [.frac 1 4, .frac 1 4]]]), ("rate",
    .frac 1 5)]

theorem bad_common_05_verdict : verdict bad_common_05 = .rejected [.modeNotContracting] := by decide +kernel

def bad_common_06 : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("modes",
    .list [.list [.list [.int 0, .frac 1 2], .list [.frac (-1) 2, .int 0]], .list [.list [.int 1, .int 0],
    .list [.int 0, .int 0]], .list [.list [.frac 1 4, .frac 1 4], .list [.frac 1 4, .frac 1 4]]]), ("rate",
    .frac 1 4)]

theorem bad_common_06_verdict : verdict bad_common_06 = .rejected [.modeNotContracting] := by decide +kernel

def bad_dwell_01 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 2), ("modes", .list [.list [.list [.frac 1 2, .frac 4 3],
    .list [.int 0, .frac 1 2]], .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]]), ("forms",
    .list [.list [.list [.int 0, .int 0], .list [.int 0, .int 0]], .list [.list [.int 0, .int 0], .list [.int 0,
    .int 0]]]), ("rate", .frac 9 20), ("jump", .int 20), ("stay", .int 4)]

theorem bad_dwell_01_verdict : verdict bad_dwell_01 = .rejected [.formNotPositive] := by decide +kernel

def bad_dwell_02 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 1]], .list [.list [.int 1]]]), ("rate",
    .int 2), ("jump", .int 1), ("stay", .int 1)]

theorem bad_dwell_02_verdict : verdict bad_dwell_02 = .rejected [.rateRange, .stayTooShort] := by decide +kernel

def bad_dwell_03 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 1]], .list [.list [.int 1]]]), ("rate",
    .int 1), ("jump", .int 1), ("stay", .int 1)]

theorem bad_dwell_03_verdict : verdict bad_dwell_03 = .rejected [.stayTooShort] := by decide +kernel

def bad_dwell_04 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 0]], .list [.list [.int 0]]]), ("rate",
    .frac 1 4), ("jump", .int 0), ("stay", .int 1)]

theorem bad_dwell_04_verdict : verdict bad_dwell_04 = .rejected [.formNotPositive] := by decide +kernel

def bad_dwell_05 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 1]], .list [.list [.int 1]]]), ("rate",
    .frac 1 4), ("jump", .int 4), ("stay", .int 1)]

theorem bad_dwell_05_verdict : verdict bad_dwell_05 = .rejected [.stayTooShort] := by decide +kernel

def bad_dwell_06 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 0]], .list [.list [.int 0]]]), ("rate",
    .int 2), ("jump", .frac 1 4), ("stay", .int 1)]

theorem bad_dwell_06_verdict : verdict bad_dwell_06 = .rejected [.formNotPositive, .rateRange] := by decide +kernel

def bad_dwell_07 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 2), ("modes", .list [.list [.list [.frac 1 2, .frac 4 3],
    .list [.int 0, .frac 1 2]], .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]]), ("forms",
    .list [.list [.list [.int 1, .int 0], .list [.int 0, .int 20]], .list [.list [.int 20, .int 0], .list [.int 0,
    .int 1]]]), ("rate", .frac 2 5), ("jump", .int 20), ("stay", .int 4)]

theorem bad_dwell_07_verdict : verdict bad_dwell_07 = .rejected [.modeNotContracting] := by decide +kernel

def bad_dwell_08 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 2), ("modes", .list [.list [.list [.frac 1 2, .frac 4 3],
    .list [.int 0, .frac 1 2]], .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]]), ("forms",
    .list [.list [.list [.int 1, .int 0], .list [.int 0, .int 20]], .list [.list [.int 20, .int 0], .list [.int 0,
    .int 1]]]), ("rate", .frac 9 20), ("jump", .int 19), ("stay", .int 4)]

theorem bad_dwell_08_verdict : verdict bad_dwell_08 = .rejected [.jumpTooSmall] := by decide +kernel

def bad_dwell_09 : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 2), ("modes", .list [.list [.list [.frac 1 2, .frac 4 3],
    .list [.int 0, .frac 1 2]], .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]]), ("forms",
    .list [.list [.list [.int 1, .int 0], .list [.int 0, .int 20]], .list [.list [.int 20, .int 0], .list [.int 0,
    .int 1]]]), ("rate", .frac 9 20), ("jump", .int 20), ("stay", .int 3)]

theorem bad_dwell_09_verdict : verdict bad_dwell_09 = .rejected [.stayTooShort] := by decide +kernel

end ControlWaterbed.Suite
