import ControlWaterbed.Reader
/-
Written by python/test_control_waterbed.py. Do not edit by hand.
-/
namespace ControlWaterbed.Suite
open Raw

def odd_list : Raw :=
  .list []

theorem odd_list_verdict : verdict odd_list = .refused .notObject := by decide +kernel

def odd_number : Raw :=
  .int 1

theorem odd_number_verdict : verdict odd_number = .refused .notObject := by decide +kernel

def odd_null : Raw :=
  .null

theorem odd_null_verdict : verdict odd_null = .refused .notObject := by decide +kernel

def odd_no_kind : Raw :=
  .obj [("plant", .int 1)]

theorem odd_no_kind_verdict : verdict odd_no_kind = .refused .unknownKind := by decide +kernel

def odd_kind_is_number : Raw :=
  .obj [("kind", .int 3)]

theorem odd_kind_is_number_verdict : verdict odd_kind_is_number = .refused .unknownKind := by decide +kernel

def odd_kind_is_fraction : Raw :=
  .obj [("kind", .frac 1 2)]

theorem odd_kind_is_fraction_verdict : verdict odd_kind_is_fraction = .refused .unknownKind := by decide +kernel

def odd_kind_with_capital : Raw :=
  .obj [("kind", .text "Delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_kind_with_capital_verdict : verdict odd_kind_with_capital = .refused .unknownKind := by decide +kernel

def odd_field_missing : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2)]

theorem odd_field_missing_verdict : verdict odd_field_missing = .refused .missingField := by decide +kernel

def odd_field_added : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true), ("note", .int 1)]

theorem odd_field_added_verdict : verdict odd_field_added = .refused .unknownField := by decide +kernel

def odd_field_renamed : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("Gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_field_renamed_verdict : verdict odd_field_renamed = .refused .missingField := by decide +kernel

def odd_key_twice : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool false), ("stable", .bool true)]

theorem odd_key_twice_verdict : verdict odd_key_twice = .refused .duplicateKey := by decide +kernel

def odd_kind_twice : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true), ("kind", .text "delay")]

theorem odd_kind_twice_verdict : verdict odd_kind_twice = .refused .duplicateKey := by decide +kernel

def odd_key_twice_inside : Raw :=
  .obj [("kind", .text "delay"), ("x", .obj [("a", .int 1), ("a", .int 2)])]

theorem odd_key_twice_inside_verdict : verdict odd_key_twice_inside = .refused .duplicateKey := by decide +kernel

def odd_decimal : Raw :=
  .obj [("kind", .text "delay"), ("plant", .decimal), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_decimal_verdict : verdict odd_decimal = .refused .floatNumber := by decide +kernel

def odd_exponent : Raw :=
  .obj [("kind", .text "delay"), ("plant", .decimal), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_exponent_verdict : verdict odd_exponent = .refused .floatNumber := by decide +kernel

def odd_not_a_number : Raw :=
  .obj [("kind", .text "delay"), ("plant", .decimal), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_not_a_number_verdict : verdict odd_not_a_number = .refused .floatNumber := by decide +kernel

def odd_infinite : Raw :=
  .obj [("kind", .text "delay"), ("plant", .decimal), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_infinite_verdict : verdict odd_infinite = .refused .floatNumber := by decide +kernel

def odd_decimal_before_key_twice : Raw :=
  .obj [("kind", .text "delay"), ("kind", .decimal)]

theorem odd_decimal_before_key_twice_verdict : verdict odd_decimal_before_key_twice = .refused .floatNumber := by decide +kernel

def odd_decimal_in_unknown_kind : Raw :=
  .obj [("kind", .text "nothing"), ("x", .list [.list [.decimal]])]

theorem odd_decimal_in_unknown_kind_verdict : verdict odd_decimal_in_unknown_kind = .refused .floatNumber := by decide +kernel

def odd_not_reduced : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 288 466), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_not_reduced_verdict : verdict odd_not_reduced = .refused .notReduced := by decide +kernel

def odd_whole_as_fraction : Raw :=
  .obj [("kind", .text "delay"), ("plant", .frac 1 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_whole_as_fraction_verdict : verdict odd_whole_as_fraction = .refused .notReduced := by decide +kernel

def odd_zero_as_fraction : Raw :=
  .obj [("kind", .text "delay"), ("plant", .frac 0 5), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_zero_as_fraction_verdict : verdict odd_zero_as_fraction = .refused .notReduced := by decide +kernel

def odd_minus_zero_as_fraction : Raw :=
  .obj [("kind", .text "delay"), ("plant", .frac 0 5), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_minus_zero_as_fraction_verdict : verdict odd_minus_zero_as_fraction = .refused .notReduced := by decide +kernel

def odd_zero_denominator : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 1 0), ("delay", .int 2), ("stable", .bool true)]

theorem odd_zero_denominator_verdict : verdict odd_zero_denominator = .refused .badRational := by decide +kernel

def odd_minus_in_denominator : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .text "1/-2"), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_minus_in_denominator_verdict : verdict odd_minus_in_denominator = .refused .badRational := by decide +kernel

def odd_space_in_fraction : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .text "144 /233"), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_space_in_fraction_verdict : verdict odd_space_in_fraction = .refused .badRational := by decide +kernel

def odd_leading_zero : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .text "0144/233"), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_leading_zero_verdict : verdict odd_leading_zero = .refused .badRational := by decide +kernel

def odd_other_digits : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .text "١/2"), ("delay", .int 2), ("stable", .bool true)]

theorem odd_other_digits_verdict : verdict odd_other_digits = .refused .badRational := by decide +kernel

def odd_integer_as_text : Raw :=
  .obj [("kind", .text "delay"), ("plant", .text "1"), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_integer_as_text_verdict : verdict odd_integer_as_text = .refused .badRational := by decide +kernel

def odd_boolean_as_number : Raw :=
  .obj [("kind", .text "delay"), ("plant", .bool true), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_boolean_as_number_verdict : verdict odd_boolean_as_number = .refused .badRational := by decide +kernel

def odd_null_as_number : Raw :=
  .obj [("kind", .text "delay"), ("plant", .null), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_null_as_number_verdict : verdict odd_null_as_number = .refused .badRational := by decide +kernel

def odd_number_with_61_digits : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1000000000000000000000000000000000000000000000000000000000000),
    ("gain", .frac 144 233), ("delay", .int 2), ("stable", .bool true)]

theorem odd_number_with_61_digits_verdict : verdict odd_number_with_61_digits = .refused .tooLarge := by decide +kernel

def odd_fraction_with_61_digits : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain",
    .frac 1 1000000000000000000000000000000000000000000000000000000000000), ("delay", .int 2), ("stable",
    .bool true)]

theorem odd_fraction_with_61_digits_verdict : verdict odd_fraction_with_61_digits = .refused .tooLarge := by decide +kernel

def odd_number_with_60_digits_unknown : Raw :=
  .obj [("kind", .int 999999999999999999999999999999999999999999999999999999999999)]

theorem odd_number_with_60_digits_unknown_verdict : verdict odd_number_with_60_digits_unknown = .refused .unknownKind := by decide +kernel

def odd_negative_delay : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int (-1)), ("stable",
    .bool true)]

theorem odd_negative_delay_verdict : verdict odd_negative_delay = .refused .badNatural := by decide +kernel

def odd_delay_as_fraction : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .frac 1 2), ("stable",
    .bool true)]

theorem odd_delay_as_fraction_verdict : verdict odd_delay_as_fraction = .refused .badNatural := by decide +kernel

def odd_delay_as_boolean : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .bool true), ("stable",
    .bool true)]

theorem odd_delay_as_boolean_verdict : verdict odd_delay_as_boolean = .refused .badNatural := by decide +kernel

def odd_delay_of_65 : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 65), ("stable",
    .bool true)]

theorem odd_delay_of_65_verdict : verdict odd_delay_of_65 = .refused .tooLarge := by decide +kernel

def odd_number_as_boolean : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable", .int 1)]

theorem odd_number_as_boolean_verdict : verdict odd_number_as_boolean = .refused .badBoolean := by decide +kernel

def odd_text_as_boolean : Raw :=
  .obj [("kind", .text "delay"), ("plant", .int 1), ("gain", .frac 144 233), ("delay", .int 2), ("stable",
    .text "true")]

theorem odd_text_as_boolean_verdict : verdict odd_text_as_boolean = .refused .badBoolean := by decide +kernel

def odd_unknown_regime : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .frac 1 3), ("regime",
    .text "shrinks")]

theorem odd_unknown_regime_verdict : verdict odd_unknown_regime = .refused .unknownWord := by decide +kernel

def odd_regime_as_list : Raw :=
  .obj [("kind", .text "euler"), ("decay", .int 1), ("turn", .int 2), ("length", .frac 1 3), ("regime",
    .list [.text "decays"])]

theorem odd_regime_as_list_verdict : verdict odd_regime_as_list = .refused .unknownWord := by decide +kernel

def odd_matrix_not_square : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.int 1, .int 0, .int 0], .list [.int 0, .int 1, .int 0]]),
    ("form", .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("loss",
    .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("rate", .frac 243 1928)]

theorem odd_matrix_not_square_verdict : verdict odd_matrix_not_square = .refused .badShape := by decide +kernel

def odd_matrix_empty : Raw :=
  .obj [("kind", .text "stein"), ("A", .list []), ("form", .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27,
    .frac 1604 243]]), ("loss", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("rate", .frac 243 1928)]

theorem odd_matrix_empty_verdict : verdict odd_matrix_empty = .refused .badShape := by decide +kernel

def odd_matrix_ragged : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]), ("form",
    .list [.list [.int 1, .int 0], .list [.int 1]]), ("loss", .list [.list [.int 1, .int 0], .list [.int 0,
    .int 1]]), ("rate", .frac 243 1928)]

theorem odd_matrix_ragged_verdict : verdict odd_matrix_ragged = .refused .badShape := by decide +kernel

def odd_matrix_as_list : Raw :=
  .obj [("kind", .text "stein"), ("A", .list [.int 1, .int 0]), ("form", .list [.list [.frac 4 3, .frac 32 27],
    .list [.frac 32 27, .frac 1604 243]]), ("loss", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("rate",
    .frac 243 1928)]

theorem odd_matrix_as_list_verdict : verdict odd_matrix_as_list = .refused .badShape := by decide +kernel

def odd_matrix_as_number : Raw :=
  .obj [("kind", .text "stein"), ("A", .int 1), ("form", .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27,
    .frac 1604 243]]), ("loss", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("rate", .frac 243 1928)]

theorem odd_matrix_as_number_verdict : verdict odd_matrix_as_number = .refused .badShape := by decide +kernel

def odd_input_without_columns : Raw :=
  .obj [("kind", .text "reach"), ("A", .list [.list [.int 2]]), ("B", .list [.list []]), ("inverse",
    .list [.list [.frac 1 3]])]

theorem odd_input_without_columns_verdict : verdict odd_input_without_columns = .refused .badShape := by decide +kernel

def odd_output_without_rows : Raw :=
  .obj [("kind", .text "observer"), ("A", .list [.list [.int 2]]), ("B", .list [.list [.int 1]]), ("C", .list []),
    ("K", .list [.list [.frac 3 2]]), ("L", .list [.list [.frac 5 3]]), ("controllerForm",
    .list [.list [.frac 4 3]]), ("observerForm", .list [.list [.frac 9 8]])]

theorem odd_output_without_rows_verdict : verdict odd_output_without_rows = .refused .badShape := by decide +kernel

def odd_vector_too_long : Raw :=
  .obj [("kind", .text "switching"), ("first", .list [.list [.frac 1 2, .frac 4 3], .list [.int 0, .frac 1 2]]),
    ("second", .list [.list [.frac 1 2, .int 0], .list [.frac 4 3, .frac 1 2]]), ("firstForm",
    .list [.list [.frac 4 3, .frac 32 27], .list [.frac 32 27, .frac 1604 243]]), ("secondForm",
    .list [.list [.frac 1604 243, .frac 32 27], .list [.frac 32 27, .frac 4 3]]), ("vector", .list [.int 3, .int 1,
    .int 0]), ("factor", .frac 9 4)]

theorem odd_vector_too_long_verdict : verdict odd_vector_too_long = .refused .badShape := by decide +kernel

def odd_planar_only : Raw :=
  .obj [("kind", .text "schur"), ("A", .list [.list [.int 1, .int 0, .int 0], .list [.int 0, .int 1, .int 0],
    .list [.int 0, .int 0, .int 1]]), ("stable", .bool true)]

theorem odd_planar_only_verdict : verdict odd_planar_only = .refused .badShape := by decide +kernel

def odd_no_modes : Raw :=
  .obj [("kind", .text "common"), ("form", .list [.list [.int 1, .int 0], .list [.int 0, .int 1]]), ("modes",
    .list []), ("rate", .frac 1 4)]

theorem odd_no_modes_verdict : verdict odd_no_modes = .refused .badShape := by decide +kernel

def odd_size_zero : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 0), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 1]], .list [.list [.int 1]]]), ("rate",
    .frac 1 4), ("jump", .int 1), ("stay", .int 1)]

theorem odd_size_zero_verdict : verdict odd_size_zero = .refused .badShape := by decide +kernel

def odd_forms_missing : Raw :=
  .obj [("kind", .text "dwell"), ("size", .int 1), ("modes", .list [.list [.list [.frac 1 2]],
    .list [.list [.frac (-1) 3]]]), ("forms", .list [.list [.list [.int 1]]]), ("rate", .frac 1 4), ("jump", .int 1),
    ("stay", .int 1)]

theorem odd_forms_missing_verdict : verdict odd_forms_missing = .refused .badShape := by decide +kernel

def odd_block_of_three : Raw :=
  .obj [("kind", .text "smallGain"), ("first", .list [.int 1, .int 1, .int 1]), ("second", .list [.frac 1 3, .int 1,
    .frac 1 2, .int 0]), ("firstStorage", .frac 1 2), ("secondStorage", .frac 3 8), ("firstGain", .int 1),
    ("secondGain", .frac 3 4)]

theorem odd_block_of_three_verdict : verdict odd_block_of_three = .refused .badShape := by decide +kernel

def odd_complex_of_three : Raw :=
  .obj [("kind", .text "tradeoff"), ("loop", .list [.int 1, .int 0, .int 0]), ("sensitivity", .list [.frac 1 2,
    .int 0]), ("complement", .list [.frac 1 2, .int 0]), ("first", .frac 1 2), ("second", .frac 1 2)]

theorem odd_complex_of_three_verdict : verdict odd_complex_of_three = .refused .badShape := by decide +kernel

def odd_cycle_empty : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 2]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int 2]]), ("L", .list [.list [.int 2]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 1), ("cycle", .list [])]

theorem odd_cycle_empty_verdict : verdict odd_cycle_empty = .refused .badShape := by decide +kernel

def odd_cycle_without_estimate : Raw :=
  .obj [("kind", .text "saturation"), ("A", .list [.list [.int 2]]), ("B", .list [.list [.int 1]]), ("C",
    .list [.list [.int 1]]), ("K", .list [.list [.int 2]]), ("L", .list [.list [.int 2]]), ("controllerForm",
    .list [.list [.int 1]]), ("observerForm", .list [.list [.int 1]]), ("limit", .int 1), ("cycle",
    .list [.list [.list [.int 1]]])]

theorem odd_cycle_without_estimate_verdict : verdict odd_cycle_without_estimate = .refused .badShape := by decide +kernel

def odd_band_as_number : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .int 0), ("level", .int 0),
    ("peakAt", .int 2), ("peakSquare", .int 4), ("forced", .frac 4 3)]

theorem odd_band_as_number_verdict : verdict odd_band_as_number = .refused .badShape := by decide +kernel

def odd_band_with_fraction : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int (-1)]), ("band", .list [.frac 1 2]), ("level",
    .int 0), ("peakAt", .int 2), ("peakSquare", .int 4), ("forced", .frac 4 3)]

theorem odd_band_with_fraction_verdict : verdict odd_band_with_fraction = .refused .badNatural := by decide +kernel

def odd_too_many_items : Raw :=
  .obj [("kind", .text "waterbed"), ("samples", .list [.int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1,
    .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1,
    .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1, .int 1,
    .int 1, .int 1, .int 1, .int 1, .int 1, .int 1]), ("band", .list [.int 0]), ("level", .int 0), ("peakAt",
    .int 2), ("peakSquare", .int 4), ("forced", .frac 4 3)]

theorem odd_too_many_items_verdict : verdict odd_too_many_items = .refused .tooLarge := by decide +kernel

end ControlWaterbed.Suite
