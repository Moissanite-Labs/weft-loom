# Decision rules fixed before device execution

Each cell has seeds 1729, 2718, 3141. Compare means over seeds within each format and rotation width. The benefit test requires strictly lower mean forward divergence and mean absolute log error on spikes. The matched reversal test requires both higher on the corresponding inverse input. Report both directions without pooling widths.

Require no pointwise upper excess above 1e-10, including normalization and reconstruction errors. For spikes require both the maximum log error and average forward divergence upper estimates within 10 times observation in every seed and arm. Also score the 2 times criterion separately. Score residual and prior envelopes separately. Compare each unit penalty step against the free step on mean reverse divergence per cell. Zero restoration requires reverse divergence at most 1e-12.

Require worst attention and scalar relative error (absolute for attention) below 1e-5 and channel discrepancy above 1e-3. Use relative Frobenius tolerances 1e-5 and 0.05 for single and brain floating point chunk parity and 1e-6 for both inverse products. Report recurrent errors without truncating or dropping large values. Score drift below 0.1 at every checkpoint. No performance or downstream training claims.
