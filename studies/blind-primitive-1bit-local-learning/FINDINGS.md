# OUTCOME_A | A narrow one-bit win

On 64 fresh signed-majority problems, rank three beat gated backpropagation with SGD and Adam, one-sweep contrastive Hebbian learning (CHL) and feedback alignment (FA). It did not beat every surrogate. The one-bit result requires master weights.

## What the search selected

The 2,084 programs produced 302 occupied cells and 27 shortlisted codes. Ranks one and two commute. Rank three was the next distinct code. See src/blind_search.cpp:85, src/local.hpp:30, results.json:8385.
Let C(z)=min(1,max(-1,z)), Q the activation grid, s the layer scale, u=sWx, h=Q(u), o=Q(sVh), t the label and B a fixed random sign per hidden unit. Include constant presynaptic bias features. Apply C to each updated master weight.
- Ranks 1/2 use H=Q(u+s sign(V)(t-o)), ΔW=ηs H xᵀ, ΔV=ηs t Hᵀ.
- Rank 3 uses b=-B, ΔW=ηs C(s b(t-o)xᵀ), ΔV=ηs C((t-o)hᵀ).
- At one bit with s=1/4 and η=1/2, hold if t=o. Otherwise ΔW=b t xᵀ/16 and ΔV=t hᵀ/8.

## Two disjoint tests

In the original 24 seeds, rank one passed 2/40 Holm tests, both against centered CHL only. Parity was 79.38% vs 50.46% and direct four-bit was 84.07% vs 61.41%. Rank three's 93.65% on one bit motivated a separate test. See results.json:8581 and results.json:8623.
The follow-up froze that rule and axis, recalibrated all methods on eight new seeds, then used seeds 2001 to 2064. All runs had 133 parameters, 768 presentations, 102,144 write opportunities and 256 test cases. See src/benchmark.py:249 and results.json:2198.
Rank three scored **14,982/16,384 = 91.44%**. W/T/L counts paired seeds for rank three. Adjusted p uses six one-sided exact sign tests.

| Reference | Accuracy | W/T/L | Holm p |
|---|---:|---:|---:|
| SGD | 86.80% | 47/0/17 | 0.000681 |
| Adam | 88.68% | 42/1/21 | 0.02228 |
| CHL | 88.02% | 46/0/18 | 0.00154 |
| FA | 88.57% | 41/1/22 | 0.03386 |
| Centered CHL | 91.28% | 32/1/31 | 0.52577 |
| Ungated SGD | 92.16% | 34/2/28 | 0.52577 |

Random programs averaged 49.74%, scrambled signs 52.61%, permuted writes 50.08%, zero return 66.00%, gated rank three 90.39% and tied return 91.98%. See results.json:2256.
No global win. In the 24-seed suite rank three scored 64.79% on parity, 88.64% at length 32, 51.95% with direct one-bit writes and 70.20% under drops. Adam scored 100%, 89.88%, 69.66% and 100%, respectively.

## What is certified

25 checked theorems. One fixed binary example reaches a correct fixed point within 26 presentations. The projection threshold and two-input saturation obstruction are exact. See lean/AntiPriorMLRule.lean:123, lean/AntiPriorMLRule.lean:297, lean/AntiPriorMLRule.lean:307, lean/AntiPriorMLRule.lean:336 and lean/AntiPriorMLRule.lean:354.
The independent integer oracle reproduces 176 binary trajectories, including live bit changes. See verify_exact_q.py:31, verify_exact_q.py:68 and verify_exact_q.py:192. The accuracy comparisons are empirical.
