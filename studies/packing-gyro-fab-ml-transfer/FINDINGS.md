# Where the advantage reverses

This study tests four geometric rules for codebooks, quantization, rotation updates and sparse network edits.
Across 20 preregistered contrasts and 16 paired seeds, the left score was lower 202 times, higher 102 times and equal 16 times.

The two-sided sign tests rejected 18 of 20 nulls at 1/20 after Holm correction. Twelve favoured the left side and six the right. The two exceptions were the comparison between cubic lattices and a repeated pruning pass.

| Question | Measured result | Boundary |
|---|---|---|
| Where should the next phase go? | Golden fractions beat each of three online schedules on 16/16 weighted runs. | With the count known, equal spacing won 16/16. The gap ratio rose from below 2 at eight slots to above 2 at nine. |
| Which lattice reduces mean error? | Hexagonal beat square on 14/16 white batches. Four-dimensional D4 beat the scalar grid on 16/16. | Scalar grids won all 16 pooled sparse comparisons. Face-centred beat body-centred on 12/16, against forecast. Adjusted p was 2517/16384. |
| Do contacts or table size settle accuracy? | Six contacts gave 531 failed guard probes against 630 for eight, each out of 1,024. | All 72 bounds on radial error stayed above the initial height divided by four per doubling. |
| Which rotation stays stable? | All 496 explicit steps on the flip path raised energy. The matched midpoint steps conserved it. Only the middle axis reversed sign in all 16 runs. | Sustained damping reduced the excess below 1/1000000 by step 12. With summable damping the excess stays above 6/125. |
| Which edits reach the target? | Growth reached the 26-entry vault. Pruning reached the 13-entry jack. Only the combined edit reached the 38-entry target. | The bend and joint mask blocked straight pruning. The second round pass tied the first with positive residual loss 16/16. |

The kernel checked 454 reused and 35 new theorems. An independent program verified 45,492 rows. Three interpreter modes gave identical bytes. See [the report](PACKING_GYRO_FAB_ML_TRANSFER_REPORT.md) and [the comparisons](contrasts.csv).

**Law-4 N0** covers the known geometric results, update rules and sign test. **N1** covers their combination in a checked transfer study with paired benchmarks. No priority claim follows.

The seeds index constructed cases. The probabilities describe a fair-sign reference law. The proofs cover the stated operators. They give no estimate of accuracy on trained networks and do not certify the experiment code.
