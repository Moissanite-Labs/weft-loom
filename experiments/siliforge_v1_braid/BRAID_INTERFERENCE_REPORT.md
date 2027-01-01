# When compression changes an early exit

This study tests whether a compressed inference engine can stop early and still return the winner of an uncompressed run at full depth. It also checks the exact destination of each graph query.

With all four switches on, the unguarded engine changed **998 of 1,920 winners**. Most errors involved an altered graph path. Even with intact paths and expert assignments, five early exits failed on queries where each source of numerical error alone had preserved the winner.

The guards restored **1,920 of 1,920 graph destinations** and left **zero final flips**. They certified 1,282 early answers and 51 more at the eighth visit. The other 587 queries required exact replay. Of these, 74 had the wrong provisional class.

## What each switch changes

The five mechanisms are weight coding, adaptive depth, graph execution, programmable readouts and recurrent cache reuse. The last two share switch D. The sixteen settings cannot distinguish their individual effects.

| Switch | Enabled operation | Control |
|---|---|---|
| A | W80 on the expansion matrix and a three or four bit lookup table on the contraction | Original weights |
| B | ClockGate checks the score gap at the end of each pair of visits | All eight visits |
| C | Meridian uses pointer doubling and relative transport along the selected edge | Serial walk with the same endpoint calculation |
| D | Select one cartridge by owner, reuse a weight set and read a compressed cache | Evaluate all four specialist readouts and gather the selected one with full cache rows |

Each seed from 0 through 9 supplies one weight set and 32 calibration rows. Each of six longer sequences supplies 32 queries without replacement. Every query uses the graph, dense projections and repeated attention together. Reusing the same queries makes the comparisons paired. A query repeated under sixteen settings counts sixteen times in totals across settings.

A random cycle supplies the true successor at each node. A signed projection determines which of two slots holds that successor. The other leads to a different node. The reference destination comes directly from the cycle position after $L/2+3$ hops. The graph score tests length extrapolation on typed records. No language or graph parser was trained.

Loxo-Rel rotates pairs of coordinates through angle $t\omega$ and scales them by $\exp(-|t|(\omega/4)^2)$. The lag $t$ is the signed difference in positions divided by 64. The 32 frequencies run from $1/32$ to 1. The start row, transported endpoint and a view of the endpoint modulo five feed a dense block of widths 64, 128 and 64.

The block uses hyperbolic tangents. A shared readout, the selected specialist and a residual produce four scores. The expansion matrix uses four bits. An impulse in the contraction matrix places its measured kurtosis between 40 and 80. Even seeds use three bits there and odd seeds use four. Calibration tests the change of scale before the audit.

HKV stores eight coordinates of the old keys and values and all sixteen coordinates of the last eight rows. A tied prefix serves every visit. Two queries alternate over this frozen memory. LoopedWSP reuses the same projection weights across all visits. The replay computes each distinct attention phase once. There is no attention pruning.

## Failures and controls

**Routing.** The naive combination of A and C quantises the scalar projection that places the edge. It changes 2,175 of 40,320 local decisions and 1,873 of 1,920 final destinations. The guarded version keeps all 64 router weights at reference precision and rejects ties. This sets the router error to zero for this calculation.

**Ownership.** The injected integration fault swaps the first two physical specialist slots after fusion. Reading by position assigns 943 wrong specialists in CD. Keeping the map from logical identifiers to slots restores their identities. The frequency of this injected fault gives no estimate of its prevalence in deployed systems.

**Numerical interference.** In seed 5, length 256, query 6, the reference and each single compression choose class 0. Together they choose class 2 at visit 6. The gap of 17,976 exceeds twice the tail of 7,242. The extra error allowance is 263,160 per score. The protected clock continues, rejects the final gap of 18,190 and returns class 0 on replay.

## Exact clock

The dense output $m$ and attention readout $k$ are rounded to integer sensor units. The recurrence starts from zero. It applies $s_{t+1}=s_t/2+256(m+2k_t)$ for at most eight visits. Every division is exact on this grid. The phase of $k_t$ repeats after two visits.

The sensors compare approximate and reference inputs for the same query after rounding. Let $\varepsilon_Q$ be the largest absolute dense discrepancy and $\varepsilon_{KV}$ the largest attention discrepancy over both phases and all four scores. With $L_Q=1$, $L_{KV}=2$, $\rho=1/2$ and $T=8$, the full depth error in state units is bounded by

$$
E=256\frac{1-\rho^T}{1-\rho}(L_Q\varepsilon_Q+L_{KV}\varepsilon_{KV})
=510(\varepsilon_Q+2\varepsilon_{KV}).
$$

Each pair contracts by one quarter. If $d$ is the maximum absolute score change over the last pair and $r$ pairs remain, the remaining change is at most $\tau=d(4^r-1)/(3\cdot4^r)$. This follows by summing the next $r$ changes. The guarded exit requires $\Delta>2(E+\tau)$ and every router gap must satisfy $\gamma>2\varepsilon_R$.

An exact run at full depth resolves ties by the first index. An approximate run that lacks a certificate invokes the exact calculation. The gate never receives the reference class. Its paired input bounds require access to reference projections. A deployment needs those probes or independent valid bounds. A past maximum on calibration rows cannot certify a new prompt.

A finite proof gives a smaller example. With two visits and contraction one half, local error two can grow to three per source. Scores of 17 and 10 become 14 and 13 with either source alone, then 11 and 16 with both. The strict inequality also matters. An error of two can turn scores of 7 and 3 into a tie.

## All settings

Each row covers 1,920 queries. The first three counts describe the naive run. Early answers and retries refer to the guarded run. Every guarded row has zero wrong destinations, zero wrong owners and zero final flips. The last column is the modelled traffic ratio relative to the first row.

| On | Flips | Wrong early | Wrong paths | Early answers | Retries | Ratio |
|---|---:|---:|---:|---:|---:|---:|
| base | 0 | 0 | 0 | 0 | 0 | 1.0000× |
| A | 48 | 0 | 0 | 0 | 246 | 1.2375× |
| B | 0 | 0 | 0 | 1864 | 0 | 1.7271× |
| AB | 48 | 29 | 0 | 1631 | 246 | 1.7790× |
| C | 0 | 0 | 0 | 0 | 0 | 1.2724× |
| AC | 982 | 0 | 1873 | 0 | 246 | 1.6835× |
| BC | 0 | 0 | 0 | 1864 | 0 | 2.7405× |
| ABC | 982 | 950 | 1873 | 1631 | 246 | 2.8735× |
| D | 65 | 0 | 0 | 0 | 356 | 1.4029× |
| AD | 74 | 0 | 0 | 0 | 587 | 1.5654× |
| BD | 65 | 40 | 0 | 1515 | 356 | 1.8045× |
| ABD | 74 | 60 | 0 | 1282 | 587 | 1.8213× |
| CD | 199 | 0 | 0 | 0 | 356 | 2.0053× |
| ACD | 998 | 0 | 1873 | 0 | 587 | 2.3546× |
| BCD | 199 | 171 | 0 | 1515 | 356 | 2.9405× |
| ABCD | 998 | 962 | 1873 | 1282 | 587 | 2.9853× |

Across the matrix, the unguarded run changed 4,732 of 30,720 answers. With all switches enabled, the number of naive flips ranged from 90 to 108 per seed out of 192. The guarded retry count ranged from 52 to 64. The [trials](results/trials.csv) preserve every seed and length. The [summary](results/matrix.csv) gives the counts and exact ratios.

| Tokens | Naive flips | Guarded early | Guarded retries | Guarded flips |
|---|---:|---:|---:|---:|
| 64 | 143 | 215 | 97 | 0 |
| 128 | 182 | 226 | 84 | 0 |
| 256 | 170 | 205 | 105 | 0 |
| 512 | 163 | 199 | 115 | 0 |
| 1,024 | 182 | 207 | 102 | 0 |
| 2,048 | 158 | 230 | 84 | 0 |

## When the gains multiply

Assume that throughput is limited by bytes moved at constant bandwidth. The schedule retains a weight panel for one pair of visits when D is on. It charges online reference probes and reuses the resulting phase inputs on a retry. Across the whole workload this gives 1,546,314,240 bytes for the reference and 517,975,728 for the guarded combination, a **2.9853× modelled speedup**.

For each switch, compare all eight pairs of settings that differ only in that switch. Divide the traffic with the switch off by the traffic with it on. Even the smallest ratio exceeds one in each column. The [machine results](results/matrix.json) include all 32 comparisons, the five joint failures and a digest of the full integer trace.

| Switch added | Weakest starting set | Minimum gain |
|---|---|---:|
| A | BD | 1.009296× |
| B | AD | 1.163420× |
| C | None | 1.272422× |
| D | AB | 1.023742× |

Every order of enabling the switches uses one ratio from each set. The product of the four exact minima therefore gives a **1.529596× lower bound** rounded down. The tests check all 24 orders using fractions. The individual gains depend on the other switches. Multiplying four isolated gains would ignore that dependence.

### Traffic assumptions

A graph pass reads two indices and writes one, or 12 bytes per node. The serial walk makes one pass per hop. Doubling makes one pass per squaring and per set bit in the hop count. The router costs 128 input bytes per node and 256 weight bytes per sequence.

A dense visit reads 16,384 weights and five readouts of 256 weights each at two bytes per weight. A replaces the dense weights by actual packed lengths. D reads only two readouts, shares the panel across a pair and changes the cache read from $64L$ bytes to $4(8\cdot16+(L-8)8)$ bytes per visit.

The paired schedule adds one dense probe for A and two full cache reads for D per query. It charges 16 bytes per query for error bounds when either is enabled, eight per visit for the adaptive clock and 64 per state update, including each replay step. One graph computation serves 32 queries. The ledger excludes arithmetic, synchronisation, transfer stalls and the cost of building the cache.

A second schedule retains the panel for the whole loop but rereads the full inputs on every exact retry. Its ratio is 1.8298× with online probes and 2.5269× with bounds supplied in advance. In that schedule A can increase traffic when the other switches are on. The multiplicative bound belongs to the paired schedule.

These ratios describe a proposed memory schedule. The CPU audit shares immutable calculations across settings for reproducibility. Since the two phases repeat, a reference implementation could cache them too. No throughput advantage over such an implementation has been measured.
