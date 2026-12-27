# Can a graph resolve a noisy sequence?

The split layer beat all five primary controls on noisy composition. **Suite C was PARTIAL across all eight arms.** The uncertified version tied it and the frozen version got ten more answers right.

Each cell counts correct answers over 16 paired seeds at equal arithmetic cost and 480 coefficients. C has 1,152 cases. Each other column has 1,024.

|Predictor|A structure|B noise|C composition|D decoys|
|---|---:|---:|---:|---:|
|Dense bytes|519|867|575|854|
|Graph with fitted votes|1,024|672|545|575|
|Parallel addition|881|809|562|782|
|Learned parallel gate|877|859|570|844|
|Hidden injection|642|862|577|848|
|Split without certificate|1,024|502|913|499|
|Certified split|1,024|867|913|854|
|Frozen upgrade|1,024|884|923|866|

The eight primary tests use two-sided seed signs and Holm correction at 0.05.

- **G1 PASS.** All B scores matched dense byte for byte (adjusted p = 1). The split gained 58 hits over addition (14 wins, one loss, one tie, p = 1/512).

- **G2 PASS for the five registered controls.** Each C comparison against dense, graph, addition, learned gate and hidden injection gave 16 wins and p = 1/4,096. Both secondary comparisons with the other split versions gave p = 1.

- **G3 PASS.** The checker rejected 768/768 contradictions and 256/256 incomplete graphs. It fired on 0/1,024 decoys. All D scores matched dense. The win over blind routing gave p = 1/4,096.

At equal total work, fallback predictions still matched but some scores differed. The 45 checked theorems cover fixed streams and restricted function classes. Overall strict dominance failed.

In exploratory tests, moving the sign to the readout reproduced every C score. Two learned linear rules plus the graph scored 958. Consistent decoys triggered 1,024/1,024 writes and cut accuracy to 523. The certificate cannot tell whether a valid graph matters.

[Scope and tests](HYBRID_DETERMINISTIC_GRAPH_LAYER_REPORT.md) · [Replay](README.md)
