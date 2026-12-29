import ControlWaterbed.Suite.Linear
import ControlWaterbed.Suite.Stability
import ControlWaterbed.Suite.Feedback
import ControlWaterbed.Suite.Loops
import ControlWaterbed.Suite.Refused
/-
Written by python/test_control_waterbed.py. Do not edit by hand.
-/
namespace ControlWaterbed.Suite
open Raw

/-- All genuine inputs. -/
def genuine : List Raw :=
  [good_reach_scalar, good_reach_double_integrator, good_reach_three_states, good_reach_two_inputs,
   good_untouched_growing, good_untouched_filter_first, good_untouched_equal_modes, good_cancelled_plant_first,
   good_cancelled_alternating, good_cancelled_silent, good_energy_two_steps, good_energy_five_steps,
   good_energy_moving_start, good_energy_two_inputs, good_stein_scalar, good_stein_shear, good_stein_spring,
   good_stein_three_states, good_schur_shear, good_schur_spring, good_schur_quarter_turn, good_schur_unit_root,
   good_schur_growing, good_hurwitz_spiral, good_hurwitz_shear, good_hurwitz_saddle, good_hurwitz_undamped,
   good_cayley_scalar, good_cayley_spiral, good_cayley_long_step, good_cayley_three_states, good_euler_short,
   good_euler_limit, good_euler_long, good_euler_no_turn, good_switching_shears, good_switching_sign_change,
   good_switching_three_states, good_common_turns, good_common_weighted, good_common_single,
   good_common_stop_at_once, good_dwell_shears, good_dwell_longer, good_dwell_scalar, good_dwell_stop_at_once,
   good_tradeoff_no_feedback, good_tradeoff_half, good_tradeoff_three_four_five, good_tradeoff_quarter_turn,
   good_tradeoff_near_critical, good_waterbed_integrator, good_waterbed_flat_peak, good_waterbed_double_integrator,
   good_waterbed_two_points, good_waterbed_mild, good_undershoot_first_order, good_undershoot_delay_line,
   good_undershoot_later, good_undershoot_slow, good_first_move_one, good_first_move_two, good_first_move_three,
   good_first_move_none, good_delay_none_inside, good_delay_none_limit, good_delay_one_inside, good_delay_one_limit,
   good_delay_two_below, good_delay_two_above, good_delay_two_limit, good_delay_helps, good_small_gain_lags,
   good_small_gain_direct, good_small_gain_silent, good_passive_unit, good_passive_large, good_passive_all_lost,
   good_passive_mixed, good_observer_scalar, good_observer_double_integrator, good_observer_two_channels,
   good_saturation_stable_plant, good_saturation_two_cycle, good_saturation_stuck, good_runaway_double,
   good_runaway_slow]

/-- All inputs with a fault. -/
def tampered : List Raw :=
  [bad_reach_01, bad_reach_02, bad_untouched_01, bad_untouched_02, bad_untouched_03, bad_untouched_04,
   bad_cancelled_01, bad_cancelled_02, bad_cancelled_03, bad_cancelled_04, bad_cancelled_05, bad_cancelled_06,
   bad_cancelled_07, bad_cancelled_08, bad_cancelled_09, bad_cancelled_10, bad_cancelled_11, bad_cancelled_12,
   bad_cancelled_13, bad_energy_01, bad_energy_02, bad_energy_03, bad_stein_01, bad_stein_02, bad_stein_03,
   bad_stein_04, bad_stein_05, bad_stein_06, bad_stein_07, bad_stein_08, bad_schur_01, bad_schur_02, bad_hurwitz_01,
   bad_hurwitz_02, bad_cayley_01, bad_cayley_02, bad_cayley_03, bad_cayley_04, bad_cayley_05, bad_cayley_06,
   bad_cayley_07, bad_cayley_08, bad_cayley_09, bad_euler_01, bad_euler_02, bad_euler_03, bad_euler_04, bad_euler_05,
   bad_euler_06, bad_switching_01, bad_switching_02, bad_switching_03, bad_switching_04, bad_switching_05,
   bad_switching_06, bad_common_01, bad_common_02, bad_common_03, bad_common_04, bad_common_05, bad_common_06,
   bad_dwell_01, bad_dwell_02, bad_dwell_03, bad_dwell_04, bad_dwell_05, bad_dwell_06, bad_dwell_07, bad_dwell_08,
   bad_dwell_09, bad_tradeoff_01, bad_tradeoff_02, bad_tradeoff_03, bad_tradeoff_04, bad_tradeoff_05,
   bad_tradeoff_06, bad_tradeoff_07, bad_waterbed_01, bad_waterbed_02, bad_waterbed_03, bad_waterbed_04,
   bad_waterbed_05, bad_waterbed_06, bad_waterbed_07, bad_waterbed_08, bad_waterbed_09, bad_waterbed_10,
   bad_undershoot_01, bad_undershoot_02, bad_undershoot_03, bad_undershoot_04, bad_undershoot_05, bad_undershoot_06,
   bad_undershoot_07, bad_undershoot_08, bad_undershoot_09, bad_firstMove_01, bad_firstMove_02, bad_firstMove_03,
   bad_firstMove_04, bad_delay_01, bad_delay_02, bad_delay_03, bad_delay_04, bad_smallGain_01, bad_smallGain_02,
   bad_smallGain_03, bad_smallGain_04, bad_smallGain_05, bad_smallGain_06, bad_passive_01, bad_passive_02,
   bad_passive_03, bad_passive_04, bad_passive_05, bad_passive_06, bad_passive_07, bad_observer_01, bad_observer_02,
   bad_observer_03, bad_saturation_01, bad_saturation_02, bad_saturation_03, bad_saturation_04, bad_saturation_05,
   bad_saturation_06, bad_saturation_07, bad_saturation_08, bad_runaway_01, bad_runaway_02, bad_runaway_03,
   bad_runaway_04]

/-- All inputs that do not fit the format. -/
def malformed : List Raw :=
  [odd_list, odd_number, odd_null, odd_no_kind, odd_kind_is_number, odd_kind_is_fraction, odd_kind_with_capital,
   odd_field_missing, odd_field_added, odd_field_renamed, odd_key_twice, odd_kind_twice, odd_key_twice_inside,
   odd_decimal, odd_exponent, odd_not_a_number, odd_infinite, odd_decimal_before_key_twice,
   odd_decimal_in_unknown_kind, odd_not_reduced, odd_whole_as_fraction, odd_zero_as_fraction,
   odd_minus_zero_as_fraction, odd_zero_denominator, odd_minus_in_denominator, odd_space_in_fraction,
   odd_leading_zero, odd_other_digits, odd_integer_as_text, odd_boolean_as_number, odd_null_as_number,
   odd_number_with_61_digits, odd_fraction_with_61_digits, odd_number_with_60_digits_unknown, odd_negative_delay,
   odd_delay_as_fraction, odd_delay_as_boolean, odd_delay_of_65, odd_number_as_boolean, odd_text_as_boolean,
   odd_unknown_regime, odd_regime_as_list, odd_matrix_not_square, odd_matrix_empty, odd_matrix_ragged,
   odd_matrix_as_list, odd_matrix_as_number, odd_input_without_columns, odd_output_without_rows, odd_vector_too_long,
   odd_planar_only, odd_no_modes, odd_size_zero, odd_forms_missing, odd_block_of_three, odd_complex_of_three,
   odd_cycle_empty, odd_cycle_without_estimate, odd_band_as_number, odd_band_with_fraction, odd_too_many_items]

/-- **Every genuine input proves its claim.** There are 87 of them. -/
theorem genuine_claims : ∀ x ∈ genuine, ∃ c, x.certificate = .ok c ∧ c.Claim := by
  refine List.forall_mem_cons.2 ⟨accepted_claim good_reach_scalar_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_reach_double_integrator_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_reach_three_states_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_reach_two_inputs_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_untouched_growing_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_untouched_filter_first_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_untouched_equal_modes_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_cancelled_plant_first_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_cancelled_alternating_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_cancelled_silent_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_energy_two_steps_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_energy_five_steps_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_energy_moving_start_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_energy_two_inputs_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_stein_scalar_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_stein_shear_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_stein_spring_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_stein_three_states_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_schur_shear_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_schur_spring_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_schur_quarter_turn_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_schur_unit_root_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_schur_growing_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_hurwitz_spiral_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_hurwitz_shear_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_hurwitz_saddle_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_hurwitz_undamped_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_cayley_scalar_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_cayley_spiral_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_cayley_long_step_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_cayley_three_states_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_euler_short_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_euler_limit_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_euler_long_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_euler_no_turn_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_switching_shears_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_switching_sign_change_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_switching_three_states_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_common_turns_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_common_weighted_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_common_single_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_common_stop_at_once_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_dwell_shears_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_dwell_longer_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_dwell_scalar_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_dwell_stop_at_once_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_tradeoff_no_feedback_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_tradeoff_half_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_tradeoff_three_four_five_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_tradeoff_quarter_turn_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_tradeoff_near_critical_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_waterbed_integrator_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_waterbed_flat_peak_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_waterbed_double_integrator_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_waterbed_two_points_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_waterbed_mild_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_undershoot_first_order_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_undershoot_delay_line_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_undershoot_later_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_undershoot_slow_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_first_move_one_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_first_move_two_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_first_move_three_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_first_move_none_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_none_inside_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_none_limit_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_one_inside_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_one_limit_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_two_below_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_two_above_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_two_limit_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_delay_helps_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_small_gain_lags_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_small_gain_direct_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_small_gain_silent_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_passive_unit_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_passive_large_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_passive_all_lost_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_passive_mixed_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_observer_scalar_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_observer_double_integrator_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_observer_two_channels_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_saturation_stable_plant_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_saturation_two_cycle_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_saturation_stuck_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_runaway_double_verdict, ?_⟩
  refine List.forall_mem_cons.2 ⟨accepted_claim good_runaway_slow_verdict, ?_⟩
  exact fun _ h => nomatch h

/-- Every one of the 132 tampered inputs is rejected with a list of faults. -/
theorem tampered_rejected : ∀ x ∈ tampered, ∃ tags, x.verdict = .rejected tags := by
  refine List.forall_mem_cons.2 ⟨⟨_, bad_reach_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_reach_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_untouched_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_untouched_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_untouched_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_untouched_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_08_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_09_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_10_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_11_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_12_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cancelled_13_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_energy_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_energy_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_energy_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_stein_08_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_schur_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_schur_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_hurwitz_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_hurwitz_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_08_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_cayley_09_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_euler_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_euler_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_euler_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_euler_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_euler_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_euler_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_switching_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_switching_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_switching_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_switching_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_switching_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_switching_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_common_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_common_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_common_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_common_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_common_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_common_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_08_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_dwell_09_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_tradeoff_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_tradeoff_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_tradeoff_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_tradeoff_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_tradeoff_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_tradeoff_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_tradeoff_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_08_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_09_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_waterbed_10_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_08_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_undershoot_09_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_firstMove_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_firstMove_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_firstMove_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_firstMove_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_delay_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_delay_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_delay_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_delay_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_smallGain_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_smallGain_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_smallGain_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_smallGain_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_smallGain_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_smallGain_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_passive_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_passive_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_passive_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_passive_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_passive_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_passive_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_passive_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_observer_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_observer_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_observer_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_04_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_05_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_06_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_07_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_saturation_08_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_runaway_01_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_runaway_02_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_runaway_03_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, bad_runaway_04_verdict⟩, ?_⟩
  exact fun _ h => nomatch h

/-- Every one of the 61 malformed inputs is refused with a reason. -/
theorem malformed_refused : ∀ x ∈ malformed, ∃ why, x.verdict = .refused why := by
  refine List.forall_mem_cons.2 ⟨⟨_, odd_list_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_number_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_null_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_no_kind_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_kind_is_number_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_kind_is_fraction_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_kind_with_capital_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_field_missing_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_field_added_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_field_renamed_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_key_twice_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_kind_twice_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_key_twice_inside_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_decimal_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_exponent_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_not_a_number_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_infinite_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_decimal_before_key_twice_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_decimal_in_unknown_kind_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_not_reduced_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_whole_as_fraction_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_zero_as_fraction_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_minus_zero_as_fraction_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_zero_denominator_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_minus_in_denominator_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_space_in_fraction_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_leading_zero_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_other_digits_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_integer_as_text_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_boolean_as_number_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_null_as_number_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_number_with_61_digits_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_fraction_with_61_digits_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_number_with_60_digits_unknown_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_negative_delay_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_delay_as_fraction_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_delay_as_boolean_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_delay_of_65_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_number_as_boolean_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_text_as_boolean_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_unknown_regime_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_regime_as_list_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_matrix_not_square_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_matrix_empty_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_matrix_ragged_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_matrix_as_list_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_matrix_as_number_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_input_without_columns_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_output_without_rows_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_vector_too_long_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_planar_only_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_no_modes_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_size_zero_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_forms_missing_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_block_of_three_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_complex_of_three_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_cycle_empty_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_cycle_without_estimate_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_band_as_number_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_band_with_fraction_verdict⟩, ?_⟩
  refine List.forall_mem_cons.2 ⟨⟨_, odd_too_many_items_verdict⟩, ?_⟩
  exact fun _ h => nomatch h

end ControlWaterbed.Suite
