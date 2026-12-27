# A valid graph can answer the wrong question

A classifier that checked context recovered 204 answers on 512 marked decoys. The same rule accepted all 512 decoys with a neutral cue. Each had an identical visible counterpart whose answer depended on the graph.

The table counts correct answers over 16 paired seeds. Each predictor stored 15 numbers and had the same arithmetic budget per packet.

|Predictor|Exact /1,024|Noise /1,024|Composition /1,152|Structural decoys /1,024|Same names /1,024|
|---|---:|---:|---:|---:|---:|
|Frozen dense|491|873|558|891|879|
|Validity only|1,024|873|939|687|483|
|Validity and binding|1,024|873|939|891|483|
|Frozen dual gate|1,024|873|920|891|687|
|Learned soft mixture|1,024|873|914|891|693|
|Oracle with hidden relevance|1,024|873|939|891|879|
|Joint training|1,024|904|944|914|690|

Validity rejected all 512 broken graphs. Binding rejected the other 512 structural attacks. The dual gate preserved every dense score on pure noise in the arithmetic panel.

Across composition and same-name decoys, the dual gate gained 170 answers over dense and 185 over validity. It won both comparisons in every seed, with Holm p = 1/2,048 each. On composition alone it lost 19 answers to validity, with adjusted p = 7/1,024.

Soft mixing tied the dual gate in each seed on the combined task. Joint training led by 27 pooled answers, with adjusted p = 1. The study found no reliable advantage for freezing.

The 512 neutral pairs contained 252 conflicting labels. Every predictor restricted to the visible packet must miss one answer in each conflicting pair. Even a perfect table of the visible inputs could get at most 772 of the 1,024 answers right. The dual gate got 664.

At 90% decoys with half the cues neutral, the fixed gate made 31.57% errors against 17.91% for dense. Raising the threshold to 0.9 cut the gate's error to 17.21% in this stress sample.

[Risk bounds and experiments](VALIDITY_RELEVANCE_DUAL_GATE_REPORT.md) · [Replay and data](README.md)
