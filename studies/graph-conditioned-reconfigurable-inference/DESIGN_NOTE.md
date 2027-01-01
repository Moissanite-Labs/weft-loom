# Does the wiring earn its cost?

This CPU experiment tests whether a learned controller can connect fixed operators better than a fixed circuit can use them. A second test asks what survives a change of skill. The third asks which losses can be proved before training.

[Issue 61](https://github.com/Moissanite-Labs/weft-loom/issues/61) separates four questions. The [registration](PREREGISTRATION.json) fixes the decisions before measurement. Its SHA-256 is `320f9404a0f1d70fb013daec728ab0b9a2b382b902ea4ec5e23935775d9a379f`.

| Arm | Intervention | What can refute it |
|---|---|---|
| A | Search exact rules over typed premises. Record failed proposals, compose successful rules and close finite impossibilities by saturation. | A missing premise, an invalid step or a reachable goal in a claimed closed set invalidates a proof. |
| B | Rank proposals with a trained threshold network. Check each against trusted facts before extending a proof. | Compare graph search without the policy, the policy alone and retrieval on the same facts. |
| C | Keep the operator bank fixed. Change which earlier results each unit consumes. | A fixed interpreter may reach the same answers by carrying addresses as data. Retrieval may already supply the useful distinction. |
| D | Charge a cut for lost gain and for sharing a representation between tasks. | Compare equal ranks at different gains and identical observations under different compositions. |

## The intervention

A term arrives as values and symbols. The controller has to recover what the symbols mean and which pair to contract. Higher classes bind first. Equal classes reduce from the left. The four scalar functions are sum, difference, double the first plus the second, and the positive part of the second minus the first.

A hyperedge needs both operands and a unit address. A ready edge may run once. An output has a single writer. A list gives a topological schedule. The dependencies determine the answer even when disjoint reductions exchange places. The fixed tape performs the same arithmetic on a pair inside a seven-slot state, shifts the suffix and returns the entire state.

The bank consists of specified integer weights. The only learned decisions in the main routing test come from the symbol classifier and the precedence rule that uses its scores. The rule itself is given. The controller sees no labelled test parse. The upper reference alone receives one. Independent checking reconstructs the expression from the trusted grammar.

| Control | What it spends its budget on |
|---|---|
| Fixed | Apply the learned unit addresses along a left fold. |
| Random | Select a legal live gap at each step. |
| Oracle | Execute the intended reductions. This measures feasibility. |
| Learned | Select the next pair from predicted classes. |
| Exact | Try rules without learned scores. |
| Neural search | Try high scoring rules first and reject unsupported steps. |
| Retrieval | Look up the nearest labelled primitive and evaluate on the fixed tape. |
| Fixed with extra budget | Use all the learned scores to supply data to a fixed sequence of tape transitions. |
| Rewire and adapt | Correct classifier weights and fit a separate skill adapter. A fixed counterpart completes the factorial comparison. |

All controls have the same example pool, permitted operations and call ceiling. The neural comparisons share the training order and parameter count. Rule search and lookup use no fitted weights. A proposal can fail before execution. Each arm gets one execution attempt. The independent judge can reject an answer but cannot feed it back to a controller.

## Where shortcuts would show

The split withholds mixed neighbours from training. The four test groups separate a new pair, a longer chain, two branches that meet, and a term accompanied by competing claims. A wrong proof can still give the right number. Score both rates over all trials.

Only one sensor may be read. For each fixed sensor there is a cue that erases it. There are two inputs with that cue and opposite answers. A computed choice can pick a surviving sensor. The selector can also choose the erased one every time. A second experiment changes the sign of a rectified circuit's last link and measures every subset and order.

In the stream, a demonstration names a two-step expression. A later problem embeds it in a larger one with new values. Keep the same evidence available when dropping the compiled circuit. Measure early skills after each change. Compare this with learning the assignments in weights and with wiring and weight updates together.

## Decision rules

H1 requires a corrected accuracy or efficiency win over each fixed and random control. H2 also requires a win over retrieval. H3 reserves perfect oracle execution for feasibility alone. H4 requires diminishing returns for observations and a witness for the limit of that rule. H5 asks whether rank suffices and tests separate necessary conditions for gain and switching.

H6 requires a measured third difference beyond the pair responses and an order effect. H7 requires better retention under persistence. A cheaper lookup alone cannot pass it. The full comparison family is fixed in advance. With eight seeds the smallest two-sided sign probability is 1/128. The first Holm threshold is 1/17400, so this design cannot certify a statistical win.

The [capacity note](https://github.com/Moissanite-Labs/weft-loom/blob/main/notes/closure-causal-capacity.md) already bounds exact rank by a cut. It reports different widths at different training lengths. A gain bound needs measured gains. A shared-width bound needs a common encoding. Neither premise follows from a score table.
