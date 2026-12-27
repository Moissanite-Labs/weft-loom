# When waiting helps and when it costs accuracy

This study tests whether formal control laws appear in controlled discrete machine learning (ML), state-space model (SSM) and feedback loops. In synthetic CPU-only transfer experiments, holding a route for four steps beat alternating routes on final state energy across 16 seeds. The same rule raised prediction error on every seed when the correct route changed inside the block.

Across 25 contrasts the left score was lower 205 times, higher 130 times and equal 65 times. At a threshold of `1/20`, the two-sided sign tests rejected 18 nulls after Holm correction for multiple comparisons. Eleven favoured the left side and seven the right.

| Question | Observation | Limit or reversal |
|---|---|---|
| Can a falling loss hide growth? | The full and reduced outputs tied 16/16. A second sensor recovered the hidden perturbation 16/16. | A small readout error briefly lowered loss on six seeds. In seed 1 the loss reached zero at step 6 while the first coordinate reached 120. |
| How long should a route stay fixed? | Alternating two stable blocks multiplied a chosen state by `9/4` every two steps. Four steps per block beat both one and three at step 24. | With a constant target and noisy requests, holding won 11/16. Its adjusted p was 1. |
| Where does the removed disturbance go? | Subtracting the previous sample removed a constant and quadrupled the mean squared error of an alternating input. | On mixed inputs, full subtraction beat half subtraction only on seeds 7 and 16. Adjusted p was `137/4096`. |
| Is a fresh gradient safer? | With two steps of delay, error fell between windows at gain `144/233` and rose at `89/144` on all seeds. | One step of delay stabilised an oscillating update. It destabilised the integrator at gain `5/4`. |
| Does a gain product above one imply growth? | With opposing feedback signs, energy fell to a quarter per step even at a product of 900. | Flipping one sign made equal states grow at product `9/4`. At `9/25` the small-gain bound held on all 16 driven runs. |
| Does a perfect estimate prevent cycling? | Clipping and rounding to three levels preserved the four states and squared norm 20 for 48 steps. | Clipping reduced the first error after a large estimation shock 16/16. Rounding near zero helped 10/16, with adjusted p of 1. |

The [report](CONTROL_ML_TRANSFER_REPORT.md) separates proofs valid for all times from finite scores. The [contrast table](data/contrasts.csv) includes every tie and forecast. The seeds vary constructed inputs, sometimes only in scale or phase. The probabilities compare the signs with independent fair coin flips. They cannot estimate how often these effects occur in trained networks.

The kernel checked 796 reused and 44 new theorems. An independent checker verified 12,945 rows. Three interpreter modes produced identical bytes.

N0 covers established control laws and tests. N1 covers their application to these specific recurrences and comparisons. The study uses no external weights and makes no claims about large pretrained language model (LLM) weights or GPU wall-clock speedups.
