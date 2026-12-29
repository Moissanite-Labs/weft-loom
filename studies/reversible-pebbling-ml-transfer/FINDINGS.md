# Checkpointing under a memory limit

The best reversible split saved work against Bennett halving. It lost to one-way checkpointing whenever both could run. These are synthetic chain and attention experiments for engineers deciding which states to keep.

Across 16 paired seeds, 16 of 23 two-sided sign tests passed Holm correction at 0.05. The candidates had **7 wins and 9 losses**. Two comparisons tied on every seed and five remained unresolved.

## Backpropagation

At depth 8 with four slots, divide needed 25 moves to leave the output alone. Bennett and uniform chunks needed 27. Including the return trip gave 50 versus 54 block evaluations. Griewank and Walther's one-way `revolve` used 18.

Divide beat Bennett in 11 of 11 feasible cells and uniform chunks in 7 of 7. The other 19 cells could not finish cleanly without erasures. All 3,344 feasible one-way and clean gradient runs matched the stored reference.

The path erasure count missed the first acceptable inverse reset count in 318 of 480 comparisons. At depth 64 with five slots, six resets reduced gradient error on all 16 seeds. They split 9 to 7 against seven resets.

## Key and value cache

All exact policies recovered all full-cache answers. Periodic replay moved 287,552 bytes per batch against 746,432 for divide. Both had a 6,144-byte cap. Neither met the stricter traffic budget.

With ample time, divide beat both eviction policies on old keys. Against four-bit storage it won only 4 of 16 hard retrieval pairs. On soft attention it won all 16 pairs with ample time and lost all 16 with little time under the assumed quadratic traffic charge.

## Refresh intervals

The interval predicted by the linear error law was five by design. It minimised measured cost on 0 of 16 activation chains, 0 of 16 key and value chains and 2 of 16 inverse chains. The ideal control picked five every time.

N0 covers Bennett pebbling, `revolve`, RevNet and the arithmetic-geometric mean bound. N1 covers the paired suite with its Init-only proofs. No N2 claim is made. Timing and dissipation are modelled. No device was measured.
