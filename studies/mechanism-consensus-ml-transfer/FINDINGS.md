# What can one agent change?

Five judges rank answers on a shared scale. If each has a single peak, no judge can get a better answer by lying about that peak to the median rule. If three of those five votes certify an answer, one double voter can help certify two contradictory answers.

We tested four decisions in multi-agent systems on 1,024 synthetic cases each. A win means the left quantity in a registered comparison was larger. Each row counts comparisons across 16 paired seeds.

| System | Tests | Wins | Ties | Reversals |
|---|---:|---:|---:|---:|
| Judges | 6 | 80 | 16 | 0 |
| Compute slots | 5 | 64 | 0 | 16 |
| Dispatch | 4 | 32 | 16 | 16 |
| Verifiers | 5 | 48 | 16 | 16 |

A single judge could gain by lying on 247 profiles under plurality, 288 under Borda and 114 under runoff. When each judge had one peak on the same scale, the median resisted every lie. Choosing the pairwise winner with plurality as a fallback allowed a gain on 23 of the five-judge profiles. Dropping one judge left 417 panels without a strict winner.

Clarke charges each bidder what others lose by serving that bidder. No solo lie paid. Returning the proceeds equally rewarded a lie in 796 auctions. Truthful, balanced payments existed on one small bid grid and failed on the larger grid.

When two losers valued the same outcome, each lost 1 by inflating alone and gained 2 together. In a separate example a third bidder cut revenue from 5 to 0.

Greedy dispatch left 441 task and worker pairs who preferred each other. Deferred acceptance left zero whichever side proposed. Of 3,072 receivers, the 257 who could gain by changing their lists were exactly those with multiple stable partners.

With up to f double voters among n verifiers, a safe quorum q needs 2q > n + f. The fixed 2f + 1 rule allowed 165 conflicts. Raising q eliminated them at a cost of 711 extra vote checks over 1,024 certificates. A shared record that enforces one vote still left 14 conflicts at the fixed size. Two groups of three can be disjoint among six.

Seventeen contrasts passed Holm correction, including three with reversals on every seed. The other three tied throughout. N0 covers the established results. N1 covers their joint test and transfer proofs. The tests measure neither model accuracy nor network speed. Lean checked 560 source theorems and 20 transfer proofs.
