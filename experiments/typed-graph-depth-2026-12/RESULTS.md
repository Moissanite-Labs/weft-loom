# Measured results on the RTX 3080 Laptop GPU

The system answered 32/32 hard chains correctly. The neural baseline answered 9/32. The graph supplied the answer and witness to Dory. Dory preferred the supplied label on all 144 structured requests. This measures a system given typed facts and a query plan. It leaves extraction from natural language open.

The mixed run took 111.00 seconds with graph memory and 99.82 with suffix lookup alone. Both emitted 685 answer or text tokens. The extra 13,824 input tokens in D include evidence and padding.

Uncontrolled laptop. Board only, excluding CPU and RAM. Energy readings are not guaranteed to be consistent due to uncontrollable variables (thermal state, ambient temperature, fan curve, and dynamic power limits).

## Eight fixed decisions

| Test | Pass | Kill | Observed | Decision |
| --- | --- | --- | --- | --- |
| Three and four hops | D ≥99% and gain ≥5 pp | Gain <2 pp | 100.00%, +71.875 pp | PASS |
| Contradiction AUROC | ≥0.995 | <0.98 | 1.0000 | PASS |
| Mixed tok/s, D/B | ≥0.95 | <0.80 | 0.899326 | PARTIAL |
| Board tok/J, D/B | ≥1.00 | <0.85 | 0.899775 | PARTIAL |
| Additional graph VRAM | ≤512 MiB | >1,024 MiB | 0 MiB | PASS |
| D minus five rewires, hops 2 to 5 | ≥10 pp | <3 pp | 97.1875 pp | PASS |
| Re-encoding at d−1 | Zero excess, ratio 1 | Ratio >1 | Worst ratio 1 | PASS |
| LUT4 tables | No forbidden pattern | Any hit | 202/202 failed | KILLED |

The score uses observed fractions. Even 32 successes in 32 trials give a two-sided exact 95% lower confidence limit of 89.11% under independent Bernoulli sampling. The pass threshold describes this sample.

## Frozen 4B comparison

A uses full-context Turbo. B adds suffix lookup. C adds lexical retrieval to B. D adds the router and verified memory to B. C and D both retain all facts and add exactly 96 tokens on each structured prompt. C ranks lines by query word overlap. D adds the certificate and label. A space token fills unused slots.

The model scores eight one-token letters for chains and two for consistency after an answer prefix. The best allowed label is the neural choice. The system returns a certified label on dispatch. A missing or ambiguous endpoint counts as wrong. No structured answer has room for a speculative block.

| Arm | Hard % | Multi % | AUROC | F1 | After edits % | Routed | tok/s | tok/J |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 28.12 | 26.56 | 0.5694 | 0.6667 | 25.00 | 0 | 6.8669 | 0.08604 |
| B | 28.12 | 26.56 | 0.5694 | 0.6667 | 25.00 | 0 | 6.8622 | 0.08604 |
| C | 21.88 | 25.00 | 0.6293 | 0.6667 | 25.00 | 0 | 6.1679 | 0.07740 |
| D | 100.00 | 100.00 | 1.0000 | 1.0000 | 100.00 | 144 | 6.1713 | 0.07742 |
| rename | 100.00 | 100.00 | 1.0000 | 1.0000 | 100.00 | 144 | 6.1697 | 0.07737 |
| random | 93.75 | 96.88 | 1.0000 | 0.9600 | 100.00 | 144 | 6.2165 | 0.07797 |
| S1 | 3.12 | 3.12 | 0.6250 | 0.5000 | 0.00 | 144 | 6.1752 | 0.07741 |
| S2 | 0.00 | 4.69 | 0.6667 | 0.5294 | 0.00 | 144 | 6.1665 | 0.07735 |
| S3 | 0.00 | 0.00 | 0.5833 | 0.4444 | 0.00 | 144 | 6.1685 | 0.07738 |
| S4 | 0.00 | 1.56 | 0.6250 | 0.4375 | 0.00 | 144 | 6.1649 | 0.07733 |
| S5 | 3.12 | 4.69 | 0.6042 | 0.4571 | 0.00 | 144 | 6.1642 | 0.07728 |

Hard covers hops 3 and 4. Multi covers 64 chains at hops 2 through 5. S1 through S5 rewire the memory edges, preserving each node's directed degrees. The text retains the original facts. Rewiring costs are inside these 4B windows. The null mean and sample standard deviation are 2.81% ± 2.04 pp.

A broken path can force abstention. The five rewires yielded 52, 54, 53, 55, 53 abstentions out of 64 each. The gap includes this loss of reachability.

The random schedule sends 133 structured and 11 text requests to the graph. Its 144 dispatches match D. This high base rate limits sensitivity.

### Interaction order

There are 16 chains per row. The synthetic identifiers trigger memory even at one hop. The curve cannot isolate the support heuristic. Supports come from allowed logits, which differ from balanced interaction arrays.

| Hops | A % | B % | C % | D % | D routed % |
| --- | --- | --- | --- | --- | --- |
| 1 | 62.50 | 62.50 | 87.50 | 100.00 | 100.00 |
| 2 | 31.25 | 31.25 | 50.00 | 100.00 | 100.00 |
| 3 | 25.00 | 25.00 | 31.25 | 100.00 | 100.00 |
| 4 | 31.25 | 31.25 | 12.50 | 100.00 | 100.00 |
| 5 | 18.75 | 18.75 | 6.25 | 100.00 | 100.00 |

### Contradictions and edits

D found 24/24 contradictions and rejected none of the 24 consistent graphs. AUROC uses a binary certificate on dispatch and the two-label probability otherwise, counting ties as half. Strict-order cycles span two to four edges. Functional clashes, opposite signs and exclusions have two-edge witnesses even when embedded in longer chains.

All eight final-edge replacements changed the correct label. D answered 8/8 after the edit. B answered 2/8. Each edit touched one row and required one new clause check. Across 100 host replays per edit, median update time was 7.923 µs, excluding initial construction.

The [corridor result](https://github.com/Moissanite-Labs/weft/pull/565) concerns specific neural edits. We record min(b,h) for maximum edits per source-relation row b and chosen horizon h. The replay covers 36 combinations. Two edits to different rows can complete a cycle. The verifier searches the full updated graph for a return path even at width one.

### Everyday generation

On 12 prose and code requests, D changed 0 of 541 tokens relative to B. A changed 0. D's mean initial routing time was 2.117 µs. D and B took 17.617 and 17.640 seconds. D accepted 48 draft tokens in 14 blocks. One separate 128-token copy test matched the entire cache and accepted 104 draft tokens across 20 blocks.

### Memory and timing

The graph uses CPU dictionaries. Retaining 144 stores with 1,964 facts added 0.809 MiB of process RSS and 0.950 MiB of peak traced host allocations after fixture creation. Torch allocated zero extra device bytes for the stores. The full D window peaked at 4280.94 MiB by NVML.

One warmed 4B window per arm includes prompt construction, routing, graph work, prefill and decoding. Loading, graph capture and the copy check precede measurement. The order was C, B, D, A, rename, random and five rewires. Neither timing nor power has replicate confidence intervals.

| Arm | Seconds | Tokens | Board W | J/token | Wh | Hz | Max gap ms |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A | 99.753 | 685 | 79.81434 | 11.62299 | 2.21160 | 99.99999 | 12.22822 |
| B | 99.823 | 685 | 79.75456 | 11.62236 | 2.21148 | 100.00001 | 10.14826 |
| C | 111.058 | 685 | 79.68556 | 12.91931 | 2.45826 | 99.99995 | 12.01293 |
| D | 110.997 | 685 | 79.71481 | 12.91697 | 2.45781 | 99.99996 | 11.09779 |
| rename | 111.026 | 685 | 79.73806 | 12.92411 | 2.45917 | 100.00001 | 10.42382 |
| random | 110.190 | 685 | 79.73192 | 12.82583 | 2.44047 | 99.99994 | 10.16821 |
| S1 | 110.927 | 685 | 79.77650 | 12.91878 | 2.45816 | 99.99996 | 10.71938 |
| S2 | 111.084 | 685 | 79.72366 | 12.92851 | 2.46001 | 100.00001 | 10.18106 |
| S3 | 111.049 | 685 | 79.71691 | 12.92331 | 2.45902 | 99.99994 | 10.16213 |
| S4 | 111.113 | 685 | 79.71654 | 12.93077 | 2.46044 | 99.99999 | 10.19328 |
| S5 | 111.125 | 685 | 79.76632 | 12.94018 | 2.46223 | 100.00006 | 10.43227 |

## Batch-one looped core

The same trained parameters serve all arms within a run. A uses four passes. B exits after two at margin 0.25 or runs four. D retains B on easy histories and forces four passes for hard histories and five for swaps. A five-pass control separates depth from memory.

The test contains 2,048 pointer histories, including 711 hard queries, and 512 five-layer two-wire networks. Each layer either swaps or preserves the wires. Histories and typed input tuples are prepared before timing. Timed work includes graph installation on dispatch, GPU inference, confidence readout and host decisions. One token is one history's answer.

We extended the short initial windows to reduce power-sensor lag. Each arm warms up on all histories and processes them eight more times. Accuracy counts distinct histories once. Training and test inputs matched the first run. The parameter hashes differed, with zero changes to choices, exits or dispatches. The initial records remain in `results/raw/initial/`.

| Arm | All % | Hard % | Swap % | Exit at two % | tok/s | tok/J |
| --- | --- | --- | --- | --- | --- | --- |
| A | 80.66 | 100.00 | 3.32 | 0.00 | 2886.00 | 37.437 |
| B | 80.66 | 100.00 | 3.32 | 52.23 | 3445.18 | 44.660 |
| D | 100.00 | 100.00 | 100.00 | 52.23 | 2400.60 | 36.781 |
| five | 100.00 | 100.00 | 100.00 | 0.00 | 2297.30 | 29.631 |
| S1 | 37.58 | 0.84 | 50.20 | 52.23 | 2385.10 | 36.562 |
| S2 | 37.15 | 1.27 | 46.88 | 52.23 | 2433.15 | 36.932 |
| S3 | 37.62 | 1.83 | 49.02 | 52.23 | 2433.41 | 37.203 |
| S4 | 37.70 | 1.69 | 50.00 | 52.23 | 2442.62 | 37.290 |
| S5 | 38.28 | 1.83 | 53.12 | 52.23 | 2452.61 | 37.280 |

Core rewires shuffle pointer targets or switch the wires independently at each layer. The neural input stays fixed. Rewired multi-hop accuracy averaged 14.75% ± 0.55 pp. The hybrid's neural choice alone scored 100.00% on swaps. Five layers also impose a five-step dependency through the pointer mask. This does not establish a general depth requirement.

## Algebra checks

- **RNE.** Round each centroid to its runtime FP16 value and multiply by the least common power-of-two denominator per book. Every book mixes signs. Of 202 books, 202 hit F1, 79 hit F3, six hit F4 and 202 hit N1. F2, F5 through F10 and N2 through N7 each had zero hits. Patterns overlap.

The [classification](https://github.com/Moissanite-Labs/kernels/pull/64) concerns collisions between serial addition maps across one spacing boundary. Units matter. CUDA serial addition disagreed with the integer oracle on 0 of 258,560 ordered pair and offset tests. Neither result determines how often full GEMV reductions change a greedy choice.

- **Rank.** CUDA integer products and CPU fractions agreed on 38 rank settings for J−I at dimensions 3, 4, 8, 12 and 16. Each row uses all unit directions and signed pairs. Re-encoding reached ratio one. For r ≥ 2 the per-row and shared codes reached d−r and d−r+1. Both reached d−1 at rank one.

These are [width ratios](https://github.com/Moissanite-Labs/weft-loom/pull/63) for the specified family. The re-encoding uses one generator and zero padding. The online store retains all edges.

- **Walsh.** Rows 0 through 3 of the eight-column Walsh matrix have 54 zero maximal minors and 16 of magnitude 16. All 16 binary blocks round-tripped. CUDA integer products matched the endpoint sets on 96 queries and 296 steps. The [unimodularity check](https://github.com/Foundation-0/math0/pull/378) applies to this encoding.

- **Refresh.** In complex128 on CUDA, the largest absolute entry of the half-turn operator went from 3.69552 at power three to 2.95e-15 at four. The swap operator went from 3.75847 at four to 1.65e-14 at five. This replays numerical centres from the [SU(3) study](https://github.com/Moissanite-Labs/holosphere/pull/36).

The 20 primary timed windows sampled NVML at 99.999 to 100.001 Hz, with maximum gaps of 10.085 to 12.228 ms. All three completed processes released their Torch allocations. After exit, nvidia-smi showed 2 MiB for the 4B run and 2 MiB for the compact run.

The [scorecard](results/scorecard.json) includes each window and the five-seed distributions.
