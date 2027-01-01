# What a fixed search budget bought

CascadeElites found better weight tables and shorter matrix circuits on average across 32 seeds. The comparisons below separate the quality of the result from the cost of finding it.

## What was held fixed

All three methods used seeds 0 through 31, identical data for a given seed and the same four checks. Every proposal counted, including repeats and early rejections. The random arm drew independent tables or schedules. The climbing arm mutated its best verified candidate. Neither baseline sampled other cells or received migrants.

The archive visited four islands in turn. With an eligible parent it chose the island champion 70% of the time, drew a cell uniformly 25% of the time and started afresh 5% of the time. Each island sent its best entry one hop every 256 proposals for tables and every 48 for circuits. Every donor came from the same snapshot.

The table search used 768 proposals per method and seed. The circuit search used 1,024. Each row below compares the same seeds. A win means a strictly lower test loss or addition count. The percentage is the reduction in the sum across seeds.

| Task | Against | Wins | Ties | Losses | Reduction | Exact one-sided probability |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 3 bits | Chain | 14 | 14 | 4 | 10.73% | 1/16384 |
| 3 bits | Random | 32 | 0 | 0 | 29.40% | 1/4294967296 |
| 4 bits | Chain | 18 | 2 | 12 | 7.09% | 151713/268435456 |
| 4 bits | Random | 32 | 0 | 0 | 33.88% | 1/4294967296 |
| Circuit | Chain | 24 | 8 | 0 | 1.65% | 1/16777216 |
| Circuit | Random | 22 | 7 | 3 | 1.53% | 73/4194304 |

The [paired check](src/python/assess.py) asks how often the sum of improvements could be at least this large if the two labels were interchangeable within each seed. It splits the 32 differences into two groups of 16 and counts all 2³² sign choices, including ties. A comparison passes for a positive sum and a probability at most 1/20. The report requires all six to pass.

This calculation assumes independent, exchangeable pairs under the null. It measures the size as well as the direction of the differences. A few large wins can outweigh many small losses. Each probability applies to one comparison. The two widths share data, and repeated budgets reuse search histories.

On [4-bit seed 22](results/q4.jsonl) the archive lost to the chain by 9.96%. Both chose rotation 6 and largest level 167. Their interior levels differed. On [3-bit seed 9](results/q3.jsonl) the archive cut error by 45.90%. The chain had spent 515 of its 768 proposals on candidates rejected by the proxy.

## Synthetic weight matrices

Each row has 64 integer weights. For each adjacent pair, draw two independent integers uniformly from 1 through 65,536 and independent signs. Divide 65,536 times the scale by each draw, round down and clip before applying the sign. The first coordinate uses scale 8 and cap 180. The second uses scale 1 and cap 60. Add the first coordinate divided by two, rounded down, to the second.

This gives correlated pairs with truncated heavy tails. A training matrix has 32 rows. A 16-row validation matrix and an independent 128-row test matrix raise the first scale to 10. Validation can influence search through rejection and repair. The test generator runs only after the winners are fixed.

The candidate rotates each pair by the matrix with rows `(a,b)` and `(-b,a)`, divided by 65. All nine choices satisfy `a² + b² = 65²`. A symmetric table has four or eight positive integer levels and their negatives. Choosing one level per rotated coordinate gives a Cartesian product with six or eight bits per pair. This rate excludes the shared recipe.

The [native evaluator](src/cpp/quant.cpp) keeps the squared error numerator with denominator 4,225. It chooses the lower magnitude at a midpoint. The [independent check](src/python/cascade_elites/quant.py) sorts the rotated magnitudes and sums each interval from its count, sum and sum of squares. The largest residual in each interval occurs at an endpoint.

The proxy and validation losses must each be at most 1.5 times the corresponding loss of the fixed unrotated starting table. The proxy uses the first 64 training coordinates. Both bounds are part of admission. Removing the proxy requirement could admit other tables. The proof of early rejection requires a necessary condition.

Training loss determines rank, then the largest training residual. Cells use rotation and the largest level divided by 32, rounded down. Edits move one rotation step, update all occupied levels towards their means, repair the channel with the largest total loss or perturb a level. The same operator runs in the climbing arm.

Development used separate seeds starting at 100. An early pilot changed the correlation between training and test. Its 4-bit archive lost to the chain on average. The reported experiment changes the tail scale and also updates several levels at once. It does not establish robustness to general distribution changes or gains on production weights.

### Work skipped

| Width | Archive proposals | Proxy rejections | Validation rejections | Full coordinates skipped | Proxy coordinates read |
| --- | ---: | ---: | ---: | ---: | ---: |
| 3 bits | 24,576 | 755 | 52 | 2,319,360 | 1,572,864 |
| 4 bits | 24,576 | 2,264 | 306 | 6,955,008 | 1,572,864 |

Each early rejection avoided a scan of 2,048 training and 1,024 validation coordinates. Subtracting every proxy read leaves 6,128,640 fewer coordinate evaluations than a full scan on every proposal, or 4.06%. This count excludes certificate work, setup and bookkeeping. It measures avoided arithmetic. Timing includes search overhead.

In the [overfitting test](tests/test_quant.py), one table fits every training pair of 5 and 13. Its largest level is 18. On 64 validation coordinates of magnitude 95, its error numerator is `64 × (77 × 65)²`. The reference fits validation exactly. Stage 2 records the first worst coordinate and keeps the candidate out of both archives.

## Matrix multiplication

The [circuit search](src/python/cascade_elites/circuit.py) uses an outer Strassen product and an inner Winograd variant. It changes factor order and the priority of terms within each input and output transform. Reusing a partial sum up to sign saves an addition. Sign routing is free. The search holds the 49 multiplications fixed.

The first probe checks local sums. The full probes use dense small integers and sparse large integers. The certificate checks every wire, count and coefficient. With at most 102 gates per phase, each coefficient has magnitude at most 2¹⁰². Packing basis values in radix 2¹⁰⁴ makes any nonzero coefficient difference detectable by reducing the lowest differing digit modulo the radix.

Checking the two small products on all pairs of matrix units gives the tensor identity by bilinearity. The independent test interpreter checks the exported schedules on all 256 pairs of units in each of eight orientations. Every generated schedule passed. The circuit experiment saved no work at Stage 1.

Enumerating local priority orders gives a minimum of 177 additions within this family. The archive reached it 17 times, the chain twice and random search four times. The archive represented all eight layouts on every seed and at least seven on each island. The minimum says nothing about unrestricted circuits.

## Cost controls

A second comparison gave each table search 2,408,448 native coordinate evaluations per seed. The search stopped when a complete next proposal might exceed the allowance. At most 3,135 coordinates went unused. Against the chain the error fell by 10.73% and 8.31% at 3 and 4 bits. Against random draws it fell by 27.82% and 29.16%.

The [time comparison](results/cpu-summary.json) gave each arm 200 ms of process CPU time per seed for tables and 900 ms for circuits. A proposal finishing late received no credit. Identical streams can be replayed from the [recorded stopping points](results/cpu-prefixes.jsonl). Setup and scoring the frozen winner fall outside the clock.

| Task | Reduction vs chain at equal time | Reduction vs random at equal time | Archive proposals per CPU second | Speed ratio vs chain | Speed ratio vs random |
| --- | ---: | ---: | ---: | ---: | ---: |
| 3 bits | 10.75% | 27.57% | 3,546 | 0.962 | 0.651 |
| 4 bits | 7.86% | 28.95% | 3,079 | 0.984 | 0.420 |
| Circuit | 1.50% | 2.00% | 967 | 0.933 | 1.104 |

[Speed ratios](results/timing.json) divide baseline CPU time by archive CPU time at the same proposal count. Below one means slower. Random tables often fail cheaply. Each timing comes from a single local run, with the order of the methods rotating across seeds. The [paired totals](results/summary.json) are independent of those timings.

The [native loop](results/native.json) processed 128 tables per width and matched every count, sum and residual from a direct Python loop on 262,144 coordinates per width. It ran 71.37 times as fast at 3 bits and 51.43 times as fast at 4 bits, including the call from Python. All three search methods used this same loop.
