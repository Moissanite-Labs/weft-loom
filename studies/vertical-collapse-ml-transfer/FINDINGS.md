# What mirror pruning protects

Across 16 paired seeds in synthetic residual blocks with matched scales, mirror pruning kept both lateral outputs fixed. Ridge compensation did too, and gave lower task loss on all 16 seeds. The Holm-adjusted p-value for that loss comparison was 9/16384.

The distinction matters for anyone compressing a layer. A pair of channels can cancel sideways and still carry useful signal in the task direction.

| Test | Result |
|---|---|
| Greedy pruning | It tied mirror pruning on drift 10 times and lost 6 times. The adjusted p was 1/4. |
| Quantisation | Mirror smoothing reduced drift against independent rounding on all 16 seeds. Ridge tied mirror on drift throughout. Mirror had higher task loss than independent rounding on 9 seeds. |
| Unequal scales | Every mirror cut leaked into a lateral output. |
| Spread | With slanted channels, the mean stayed at 0 while variance rose from 2 to 4. |
| Rank | Counting missed the hidden flex and the redundant gradient on all 16 exact conics. Moving one coordinate by 1/1000 made counting correct on every seed. Uniform shrinkage kept the defect. |
| Sign changes | Reversing every coupling caused growth on all 16 seeds. Flipping one randomly chosen edge caused growth on 6. Forcing every rounded sign to survive gave no significant advantage. |
| Compression path | Euler curvature crossed zero at loads 3 and 3/2 with continuous onset. When the left minimum disappeared, the state jumped by more than 3r, where r is the distance from that minimum to zero at the fold. Mean accuracy fell from 221/256 to 71/256. |
| Strong decay | The step across the old fold cost no accuracy. The same penalty had already reduced dense accuracy from 1 to 169/256. |

The accuracy task uses fixed thresholds labelled by the original left branch. The loss contains the fold by construction. These tests establish mechanisms in small blocks. They give no estimate of how often a trained network encounters them.

The structural laws are known mathematics (N0). The transfer proofs, comparisons and checks are work on those laws (N1). The [report](VERTICAL_COLLAPSE_ML_TRANSFER_REPORT.md) gives the full family of tests and the limits of each claim.
