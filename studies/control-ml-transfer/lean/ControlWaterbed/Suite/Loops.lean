import ControlWaterbed.Reader
/-
Written by python/test_control_waterbed.py. Do not edit by hand.
-/
namespace ControlWaterbed.Suite
open Raw

def good_delay_none_inside : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 19 10), ("delay", .int 0), ("stable", .bool true)]

theorem good_delay_none_inside_verdict : verdict good_delay_none_inside = .accepted := by decide +kernel

def good_delay_none_limit : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .int 2), ("delay", .int 0), ("stable", .bool false)]

theorem good_delay_none_limit_verdict : verdict good_delay_none_limit = .accepted := by decide +kernel

def good_delay_one_inside : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 9 10), ("delay", .int 1), ("stable", .bool true)]

theorem good_delay_one_inside_verdict : verdict good_delay_one_inside = .accepted := by decide +kernel

def good_delay_one_limit : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .int 1), ("delay", .int 1), ("stable", .bool false)]

theorem good_delay_one_limit_verdict : verdict good_delay_one_limit = .accepted := by decide +kernel

def good_delay_two_below : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem good_delay_two_below_verdict : verdict good_delay_two_below = .accepted := by decide +kernel

def good_delay_two_above : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 89 144), ("delay", .int 2), ("stable",
    .bool false)]

theorem good_delay_two_above_verdict : verdict good_delay_two_above = .accepted := by decide +kernel

def good_delay_two_limit : Raw :=
  .obj [("kind", .text "delay"), ("plant", .frac 5 6), ("gain", .frac 2 3), ("delay", .int 2), ("stable",
    .bool false)]

theorem good_delay_two_limit_verdict : verdict good_delay_two_limit = .accepted := by decide +kernel

def good_delay_helps : Raw :=
  .obj [("kind", .text "delay"), ("plant", .frac (-1) 2), ("gain", .frac 3 4), ("delay", .int 1), ("stable",
    .bool true)]

theorem good_delay_helps_verdict : verdict good_delay_helps = .accepted := by decide +kernel

def good_small_gain_lags : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 2, .int 0]), ("second",
    .list [.frac 1 3, .int 1, .frac 1 2, .int 0]), ("firstStorage", .frac 1 2), ("secondStorage", .frac 3 8),
    ("firstGain", .int 1), ("secondGain", .frac 3 4)]

theorem good_small_gain_lags_verdict : verdict good_small_gain_lags = .accepted := by decide +kernel

def good_small_gain_direct : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 6, .frac 1 6]), ("second",
    .list [.int 0, .int 0, .int 0, .frac (-3) 2]), ("firstStorage", .frac 1 12), ("secondStorage", .int 0),
    ("firstGain", .frac 1 2), ("secondGain", .frac 3 2)]

theorem good_small_gain_direct_verdict : verdict good_small_gain_direct = .accepted := by decide +kernel

def good_small_gain_silent : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .int 0, .int 0]), ("second", .list [.int 0,
    .int 0, .int 0, .int 1000]), ("firstStorage", .int 0), ("secondStorage", .int 0), ("firstGain", .int 0),
    ("secondGain", .int 1000)]

theorem good_small_gain_silent_verdict : verdict good_small_gain_silent = .accepted := by decide +kernel

def good_passive_unit : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1, .int 1]), ("second", .list [.frac 1 2,
    .int 1, .int 1, .int 1]), ("firstStorage", .int 1), ("secondStorage", .int 1), ("loss", .frac 3 4)]

theorem good_passive_unit_verdict : verdict good_passive_unit = .accepted := by decide +kernel

def good_passive_large : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1000, .int 1000]), ("second",
    .list [.frac 1 2, .int 1, .int 1000, .int 1000]), ("firstStorage", .int 1000), ("secondStorage", .int 1000),
    ("loss", .frac 3 4)]

theorem good_passive_large_verdict : verdict good_passive_large = .accepted := by decide +kernel

def good_passive_all_lost : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.int 0, .int 1, .int 0, .int 2]), ("second", .list [.int 0,
    .int 1, .int 0, .int 2]), ("firstStorage", .int 1), ("secondStorage", .int 1), ("loss", .int 1)]

theorem good_passive_all_lost_verdict : verdict good_passive_all_lost = .accepted := by decide +kernel

def good_passive_mixed : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1, .int 2]), ("second", .list [.frac 1 2,
    .int 1, .int 3, .int 3]), ("firstStorage", .frac 1 2), ("secondStorage", .int 3), ("loss", .frac 1 2)]

theorem good_passive_mixed_verdict : verdict good_passive_mixed = .accepted := by decide +kernel

def good_observer_scalar : Raw :=
  .obj [("kind", .text "observer"), ("A", .list [.list [.int 2]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.frac 3 2]]), ("L", .list [.list [.frac 5 3]]), ("controllerForm",
    .list [.list [.frac 4 3]]), ("observerForm", .list [.list [.frac 9 8]])]

theorem good_observer_scalar_verdict : verdict good_observer_scalar = .accepted := by decide +kernel

def good_observer_double_integrator : Raw :=
  .obj [("kind", .text "observer"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.frac 1 4,
    .int 1]]), ("L", .list [.list [.int 1], .list [.frac 1 4]]), ("controllerForm", .list [.list [.frac 85 27,
    .frac 68 27], .list [.frac 68 27, .frac 112 27]]), ("observerForm", .list [.list [.frac 37 27, .frac (-32) 27],
    .list [.frac (-32) 27, .frac 160 27]])]

theorem good_observer_double_integrator_verdict : verdict good_observer_double_integrator = .accepted := by decide +kernel

def good_observer_two_channels : Raw :=
  .obj [("kind", .text "observer"), ("A", .list [.list [.int 2, .int 1], .list [.int 0, .int 3]]), ("B",
    .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("C", .list [.list [.int 1, .int 0], .list [.int 0,
    .int 1]]), ("K", .list [.list [.frac 3 2, .int 1], .list [.int 0, .int 3]]), ("L", .list [.list [.int 2, .int 1],
    .list [.int 0, .frac 5 2]]), ("controllerForm", .list [.list [.frac 4 3, .int 0], .list [.int 0, .int 1]]),
    ("observerForm", .list [.list [.int 1, .int 0], .list [.int 0, .frac 4 3]])]

theorem good_observer_two_channels_verdict : verdict good_observer_two_channels = .accepted := by decide +kernel

def good_saturation_stable_plant : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 0, .int 1], .list [.frac (-9) 10, .frac 3 10]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.int 0,
    .int 2]]), ("L", .list [.list [.frac 3 10], .list [.frac (-81) 100]]), ("controllerForm",
    .list [.list [.frac 175 4, .frac 85 2], .list [.frac 85 2, .frac 475 9]]), ("observerForm",
    .list [.list [.frac 10981 10000, .frac (-327) 1000], .list [.frac (-327) 1000, .frac 209 100]]), ("limit",
    .int 1), ("cycle", .list [.list [.list [.int 2, .int (-4)], .list [.int 2, .int (-4)]], .list [.list [.int (-4),
    .int (-2)], .list [.int (-4), .int (-2)]], .list [.list [.int (-2), .int 4], .list [.int (-2), .int 4]],
    .list [.list [.int 4, .int 2], .list [.int 4, .int 2]]])]

theorem good_saturation_stable_plant_verdict : verdict good_saturation_stable_plant = .accepted := by decide +kernel

def good_saturation_two_cycle : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int (-2)]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int (-2)]]), ("L", .list [.list [.int (-2)]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 1), ("cycle",
    .list [.list [.list [.int 1], .list [.int 1]], .list [.list [.int (-1)], .list [.int (-1)]]])]

theorem good_saturation_two_cycle_verdict : verdict good_saturation_two_cycle = .accepted := by decide +kernel

def good_saturation_stuck : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 2]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int 2]]), ("L", .list [.list [.int 2]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 1), ("cycle",
    .list [.list [.list [.int 1], .list [.int 1]]])]

theorem good_saturation_stuck_verdict : verdict good_saturation_stuck = .accepted := by decide +kernel

def good_runaway_double : Raw :=
  .obj [("kind", .text "runaway"), ("plant", .int 2), ("limit", .int 1), ("start", .frac 3 2)]

theorem good_runaway_double_verdict : verdict good_runaway_double = .accepted := by decide +kernel

def good_runaway_slow : Raw :=
  .obj [("kind", .text "runaway"), ("plant", .frac 101 100), ("limit", .int 1), ("start", .frac 1001 10)]

theorem good_runaway_slow_verdict : verdict good_runaway_slow = .accepted := by decide +kernel

def bad_delay_01 : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 3), ("stable",
    .bool true)]

theorem bad_delay_01_verdict : verdict bad_delay_01 = .rejected [.delayNotCovered] := by decide +kernel

def bad_delay_02 : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool false)]

theorem bad_delay_02_verdict : verdict bad_delay_02 = .rejected [.verdictMismatch] := by decide +kernel

def bad_delay_03 : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .int 1), ("delay", .int 1), ("stable", .bool true)]

theorem bad_delay_03_verdict : verdict bad_delay_03 = .rejected [.verdictMismatch] := by decide +kernel

def bad_delay_04 : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .int 0), ("delay", .int 0), ("stable", .bool true)]

theorem bad_delay_04_verdict : verdict bad_delay_04 = .rejected [.verdictMismatch] := by decide +kernel

def bad_smallGain_01 : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 6, .frac 1 6]), ("second",
    .list [.int 0, .int 0, .int 0, .frac (-3) 2]), ("firstStorage", .frac 1 12), ("secondStorage", .int (-1)),
    ("firstGain", .frac 1 2), ("secondGain", .frac 3 2)]

theorem bad_smallGain_01_verdict : verdict bad_smallGain_01 = .rejected [.storageNegative, .secondGainExceeded] := by decide +kernel

def bad_smallGain_02 : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 6, .frac 1 6]), ("second",
    .list [.int 1, .int 0, .int 0, .int 1]), ("firstStorage", .frac 1 12), ("secondStorage", .int (-1)),
    ("firstGain", .frac 1 2), ("secondGain", .frac 3 2)]

theorem bad_smallGain_02_verdict : verdict bad_smallGain_02 = .rejected [.storageNegative] := by decide +kernel

def bad_smallGain_03 : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 2, .int 0]), ("second",
    .list [.frac 1 3, .int 1, .frac 1 2, .int 0]), ("firstStorage", .frac 1 2), ("secondStorage", .frac 3 8),
    ("firstGain", .int (-1)), ("secondGain", .frac 3 4)]

theorem bad_smallGain_03_verdict : verdict bad_smallGain_03 = .rejected [.gainNegative] := by decide +kernel

def bad_smallGain_04 : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 2, .int 0]), ("second",
    .list [.frac 1 3, .int 1, .frac 1 2, .int 0]), ("firstStorage", .frac 1 2), ("secondStorage", .frac 3 8),
    ("firstGain", .frac 9 10), ("secondGain", .frac 3 4)]

theorem bad_smallGain_04_verdict : verdict bad_smallGain_04 = .rejected [.firstGainExceeded] := by decide +kernel

def bad_smallGain_05 : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 2, .int 0]), ("second",
    .list [.frac 1 3, .int 1, .frac 1 2, .int 0]), ("firstStorage", .frac 1 2), ("secondStorage", .int 1),
    ("firstGain", .int 1), ("secondGain", .frac 3 4)]

theorem bad_smallGain_05_verdict : verdict bad_smallGain_05 = .rejected [.secondGainExceeded] := by decide +kernel

def bad_smallGain_06 : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.frac 1 2, .int 1, .frac 1 2, .int 0]), ("second",
    .list [.frac 1 3, .int 1, .frac 1 2, .int 0]), ("firstStorage", .frac 1 2), ("secondStorage", .frac 3 8),
    ("firstGain", .int 1), ("secondGain", .int 1)]

theorem bad_smallGain_06_verdict : verdict bad_smallGain_06 = .rejected [.productNotSmall] := by decide +kernel

def bad_passive_01 : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1, .int 1]), ("second", .list [.frac 1 2,
    .int 1, .int 1, .int 1]), ("firstStorage", .int 0), ("secondStorage", .int 1), ("loss", .frac 3 4)]

theorem bad_passive_01_verdict : verdict bad_passive_01 = .rejected [.storageNotPositive, .firstNotPassive] := by decide +kernel

def bad_passive_02 : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 0, .int 3]), ("second", .list [.frac 1 2,
    .int 1, .int 1, .int 1]), ("firstStorage", .int 0), ("secondStorage", .int 1), ("loss", .frac 3 4)]

theorem bad_passive_02_verdict : verdict bad_passive_02 = .rejected [.storageNotPositive] := by decide +kernel

def bad_passive_03 : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1, .int 1]), ("second", .list [.frac 1 2,
    .int 1, .int 1, .int 1]), ("firstStorage", .int 1), ("secondStorage", .int 1), ("loss", .int 0)]

theorem bad_passive_03_verdict : verdict bad_passive_03 = .rejected [.lossRange] := by decide +kernel

def bad_passive_04 : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1, .int 1]), ("second", .list [.frac 1 2,
    .int 1, .int 1, .int 1]), ("firstStorage", .int 1), ("secondStorage", .int 1), ("loss", .int 2)]

theorem bad_passive_04_verdict : verdict bad_passive_04 = .rejected [.lossRange, .firstNotPassive, .secondNotPassive] := by decide +kernel

def bad_passive_05 : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1, .frac 9 10]), ("second",
    .list [.frac 1 2, .int 1, .int 1, .int 1]), ("firstStorage", .int 1), ("secondStorage", .int 1), ("loss",
    .frac 3 4)]

theorem bad_passive_05_verdict : verdict bad_passive_05 = .rejected [.firstNotPassive] := by decide +kernel

def bad_passive_06 : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .int 1, .int 1]), ("second", .list [.frac 1 2,
    .int 1, .int (-1), .int 3]), ("firstStorage", .int 1), ("secondStorage", .int 1), ("loss", .frac 3 4)]

theorem bad_passive_06_verdict : verdict bad_passive_06 = .rejected [.secondNotPassive] := by decide +kernel

def bad_passive_07 : Raw :=
  .obj [("kind", .text "passive"), ("first", .list [.frac 1 2, .int 1, .frac 1 9, .frac 1 9]), ("second",
    .list [.frac 1 2, .int 1, .int 1, .int 1]), ("firstStorage", .frac 1 9), ("secondStorage", .int 1), ("loss",
    .frac 3 4)]

theorem bad_passive_07_verdict : verdict bad_passive_07 = .rejected [.productNotLarge] := by decide +kernel

def bad_observer_01 : Raw :=
  .obj [("kind", .text "observer"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.int 0,
    .int 0]]), ("L", .list [.list [.int 1], .list [.frac 1 4]]), ("controllerForm", .list [.list [.frac 85 27,
    .frac 68 27], .list [.frac 68 27, .frac 112 27]]), ("observerForm", .list [.list [.frac 37 27, .frac (-32) 27],
    .list [.frac (-32) 27, .frac 160 27]])]

theorem bad_observer_01_verdict : verdict bad_observer_01 = .rejected [.controllerNotStable] := by decide +kernel

def bad_observer_02 : Raw :=
  .obj [("kind", .text "observer"), ("A", .list [.list [.int 1, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.frac 1 4,
    .int 1]]), ("L", .list [.list [.int 1], .list [.frac 1 4]]), ("controllerForm", .list [.list [.frac 85 27,
    .frac 68 27], .list [.frac 68 27, .frac 112 27]]), ("observerForm", .list [.list [.int 1, .int 0], .list [.int 0,
    .int 1]])]

theorem bad_observer_02_verdict : verdict bad_observer_02 = .rejected [.observerNotStable] := by decide +kernel

def bad_observer_03 : Raw :=
  .obj [("kind", .text "observer"), ("A", .list [.list [.int 3, .int 1], .list [.int 0, .int 1]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.frac 1 4,
    .int 1]]), ("L", .list [.list [.int 1], .list [.frac 1 4]]), ("controllerForm", .list [.list [.frac 85 27,
    .frac 68 27], .list [.frac 68 27, .frac 112 27]]), ("observerForm", .list [.list [.frac 37 27, .frac (-32) 27],
    .list [.frac (-32) 27, .frac 160 27]])]

theorem bad_observer_03_verdict : verdict bad_observer_03 = .rejected [.controllerNotStable, .observerNotStable] := by decide +kernel

def bad_saturation_01 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 0, .int 1], .list [.frac (-9) 10, .frac 3 10]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.int 0,
    .int 2]]), ("L", .list [.list [.frac 3 10], .list [.frac (-81) 100]]), ("controllerForm", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("observerForm", .list [.list [.frac 10981 10000, .frac (-327) 1000],
    .list [.frac (-327) 1000, .frac 209 100]]), ("limit", .int 1), ("cycle", .list [.list [.list [.int 2, .int (-4)],
    .list [.int 2, .int (-4)]], .list [.list [.int (-4), .int (-2)], .list [.int (-4), .int (-2)]],
    .list [.list [.int (-2), .int 4], .list [.int (-2), .int 4]], .list [.list [.int 4, .int 2], .list [.int 4,
    .int 2]]])]

theorem bad_saturation_01_verdict : verdict bad_saturation_01 = .rejected [.controllerNotStable] := by decide +kernel

def bad_saturation_02 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 0, .int 1], .list [.frac (-9) 10, .frac 3 10]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.int 0,
    .int 2]]), ("L", .list [.list [.frac 3 10], .list [.frac (-81) 100]]), ("controllerForm",
    .list [.list [.frac 175 4, .frac 85 2], .list [.frac 85 2, .frac 475 9]]), ("observerForm", .list [.list [.int 1,
    .int 0], .list [.int 0, .int 1]]), ("limit", .int 1), ("cycle", .list [.list [.list [.int 2, .int (-4)],
    .list [.int 2, .int (-4)]], .list [.list [.int (-4), .int (-2)], .list [.int (-4), .int (-2)]],
    .list [.list [.int (-2), .int 4], .list [.int (-2), .int 4]], .list [.list [.int 4, .int 2], .list [.int 4,
    .int 2]]])]

theorem bad_saturation_02_verdict : verdict bad_saturation_02 = .rejected [.observerNotStable] := by decide +kernel

def bad_saturation_03 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 0, .int 1], .list [.frac (-9) 10, .frac 3 10]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.int 0,
    .int 2]]), ("L", .list [.list [.frac 3 10], .list [.frac (-81) 100]]), ("controllerForm",
    .list [.list [.frac 175 4, .frac 85 2], .list [.frac 85 2, .frac 475 9]]), ("observerForm",
    .list [.list [.frac 10981 10000, .frac (-327) 1000], .list [.frac (-327) 1000, .frac 209 100]]), ("limit",
    .int (-1)), ("cycle", .list [.list [.list [.int 2, .int (-4)], .list [.int 2, .int (-4)]],
    .list [.list [.int (-4), .int (-2)], .list [.int (-4), .int (-2)]], .list [.list [.int (-2), .int 4],
    .list [.int (-2), .int 4]], .list [.list [.int 4, .int 2], .list [.int 4, .int 2]]])]

theorem bad_saturation_03_verdict : verdict bad_saturation_03 = .rejected [.limitNotPositive, .cycleBroken] := by decide +kernel

def bad_saturation_04 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 2]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int 2]]), ("L", .list [.list [.int 2]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 0), ("cycle",
    .list [.list [.list [.int 0], .list [.int 0]]])]

theorem bad_saturation_04_verdict : verdict bad_saturation_04 = .rejected [.limitNotPositive, .startZero] := by decide +kernel

def bad_saturation_05 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 0, .int 1], .list [.frac (-9) 10, .frac 3 10]]), ("B",
    .list [.list [.int 0], .list [.int 1]]), ("C", .list [.list [.int 1, .int 0]]), ("K", .list [.list [.int 0,
    .int 2]]), ("L", .list [.list [.frac 3 10], .list [.frac (-81) 100]]), ("controllerForm",
    .list [.list [.frac 175 4, .frac 85 2], .list [.frac 85 2, .frac 475 9]]), ("observerForm",
    .list [.list [.frac 10981 10000, .frac (-327) 1000], .list [.frac (-327) 1000, .frac 209 100]]), ("limit",
    .int 1), ("cycle", .list [.list [.list [.int 2, .int (-4)], .list [.int 2, .int (-4)]], .list [.list [.int (-4),
    .int (-2)], .list [.int (-4), .int (-2)]], .list [.list [.int (-2), .int 4], .list [.int (-2), .int 3]],
    .list [.list [.int 4, .int 2], .list [.int 4, .int 2]]])]

theorem bad_saturation_05_verdict : verdict bad_saturation_05 = .rejected [.cycleBroken] := by decide +kernel

def bad_saturation_06 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int (-2)]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int (-2)]]), ("L", .list [.list [.int (-2)]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 1), ("cycle",
    .list [.list [.list [.int 1], .list [.int 1]]])]

theorem bad_saturation_06_verdict : verdict bad_saturation_06 = .rejected [.cycleBroken] := by decide +kernel

def bad_saturation_07 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int (-2)]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int (-2)]]), ("L", .list [.list [.int (-2)]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 1), ("cycle",
    .list [.list [.list [.int 0], .list [.int 0]]])]

theorem bad_saturation_07_verdict : verdict bad_saturation_07 = .rejected [.startZero] := by decide +kernel

def bad_saturation_08 : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 1]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int 1]]), ("L", .list [.list [.int 1]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 0), ("cycle",
    .list [.list [.list [.int 1], .list [.int 1]]])]

theorem bad_saturation_08_verdict : verdict bad_saturation_08 = .rejected [.limitNotPositive] := by decide +kernel

def bad_runaway_01 : Raw :=
  .obj [("kind", .text "runaway"), ("plant", .int 1), ("limit", .int 1), ("start", .frac 3 2)]

theorem bad_runaway_01_verdict : verdict bad_runaway_01 = .rejected [.plantNotGrowing, .startInside] := by decide +kernel

def bad_runaway_02 : Raw :=
  .obj [("kind", .text "runaway"), ("plant", .int 0), ("limit", .int 1), ("start", .int (-2))]

theorem bad_runaway_02_verdict : verdict bad_runaway_02 = .rejected [.plantNotGrowing] := by decide +kernel

def bad_runaway_03 : Raw :=
  .obj [("kind", .text "runaway"), ("plant", .int 2), ("limit", .int 0), ("start", .frac 3 2)]

theorem bad_runaway_03_verdict : verdict bad_runaway_03 = .rejected [.limitNotPositive] := by decide +kernel

def bad_runaway_04 : Raw :=
  .obj [("kind", .text "runaway"), ("plant", .int 2), ("limit", .int 1), ("start", .int 1)]

theorem bad_runaway_04_verdict : verdict bad_runaway_04 = .rejected [.startInside] := by decide +kernel

end ControlWaterbed.Suite
