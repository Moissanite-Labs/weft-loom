# What survives the transfer?

A hub cut drove every nonnegative fault towards zero in one synthetic attention head. With the same budget on two linked blocks, only uniform decay did. The second block can sustain its own error.

These tests show ML researchers which thresholds a finite run can resolve. All 12 primary contrasts passed Holm correction across 20 tests. Seven of eight stress forecasts held.

| Test | Wins | Ties | Reversals |
|---|---:|---:|---:|
| Routing | 62 | 2 | 16 |
| Recurrent error | 55 | 0 | 25 |
| Self-training | 49 | 15 | 16 |
| Expert pools | 48 | 0 | 32 |
| Total | 214 | 17 | 89 |

Each domain counts five comparisons on the same 16 seeds. A win favours the stated direction, even when the forecast called for reversal. Several comparisons share a control.

**Routing.** Damping the hub cost 91/100. Uniform control required more than 900/109. The missed forecast concerned saturation. Error rose from step 6 to 24 in 15 runs. Each step closed 10/19 of the remaining gap to the cap.

**Timing.** Error rebounded on the first update after release in all 16 runs. Freezing three quarters of active error at step 18 saved more capacity than waiting for peak 19 in all 16 runs. Faster coupling favoured peak 10 every time. With noisy coupling, early won seven and lost nine.

**Self-training.** At 95% fidelity and tenfold reward the exact ceiling was 44 steps. Giving errors the expected reward under 5% false positives cut it to 37. At 99%, lengths 229 and 230 straddle the threshold, yet both lost every exact trace in 15 of 16 paired batches. At 94% over 40 steps, credit and repair for one mistake raised the median exact count from 0 to 242 out of 2,048.

**Experts.** Contributors lost share inside every mixed group. Across groups they gained when composition variance exceeded 1/12 at equal starting shares. Mixing away three quarters of the local difference or charging contributors 40% of output reversed the gain.

Deleting one module shrank nine of 16 self-supporting cores. Exhaustive search over 6,144 subsets agreed with pruning.

**Scope.** N0 covers the source laws. N1 covers their joint implementation and tests. Lean checked 31 new theorems. An independent oracle reproduced all 320 pairs. No trained model or live routing system was measured.
