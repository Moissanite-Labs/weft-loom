# What transferred to learning?

Two individually unstable updates can give stable regression. The same construction lost to a static diagonal filter on both tasks. In games, the rotating update won more often, although its advantage over Hamiltonian descent depended on noise and the budget.

## Results across 16 paired seeds

| Question | Result |
|---|---|
| Can alternation repair instability? | Yes. Every two steps multiplied a positive quadratic error by 9/16. Repeating either map alone gave mean final squared errors above 10^180. |
| Did the tuned pair track best? | No. Error was 0.02872 against 0.009345 for the diagonal filter and 0.02214 for Nesterov. The comparison with Polyak remained unresolved. |
| Did tuning preserve the proposed mechanism? | No. Both maps were already stable at the selected scales. With the original expansive maps, stationary error was 0.01330 against 0.005321 for Chebyshev. |
| Did cycling the learning rate beat Polyak? | On stationary regression it lost on 15 of 16 seeds. |
| Does ordinary damping destabilise? | Velocity friction did. At damping 0.1 the squared state grew to 101.19 times its start by step 247. Position decay can instead stabilise a bilinear game. |
| Did rotation repair the oscillator? | At damping 0.5 and rate -1.5 the squared state fell to 0.007503 of its start in 20 steps. Rate -0.25 failed. |
| Did rotation win the games? | It beat extragradient and optimistic descent in both pooled tests. Hamiltonian descent solved either clean single plane in one update and won the pooled noisy test. |
| Does convex risk rule out pulsing? | Quadratic allocation cost increased by its quadratic coefficient times the variance. Two unequal learning rates reduced terminal training loss on every seed. |
| Does concave utility favour bursts? | At 120 raw units, mean utility fell from 1/2 to 1/4. A separate threshold reward rose from zero to 40 completions. |
| When did output double? | At equal saturating cost, 80 of 120 queries at level 3 gave mean output 2. Raw input doubled too. |

The 16 primary comparisons gave ten wins, five losses and one unresolved result for the first method listed. No paired differences were exactly zero. The family used two-sided sign tests with Holm correction at 0.05.

## Scope

These are synthetic problems with known linear operators. On the indefinite game the target is a stationary point. The experiment gives no performance estimate for a trained adversarial network.

N0 denotes classical ingredients. N1 denotes the combined tests and proofs assembled here. No priority claim follows from either label.

The [report](FLOQUET_ML_TRANSFER_REPORT.md) gives the boundaries and budgets. The [primary table](primary.csv) gives each comparison.
