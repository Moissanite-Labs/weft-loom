# Searching for local learning rules

Can a binary network learn from a fixed return wire when its hidden units are saturated? A search over short arithmetic programs found a rule that did. It updates on mistakes, uses a fixed sign at each hidden unit and stores small changes between sign flips.

On 64 fresh problems the rule classified **91.44%** of held-out inputs correctly. Two standard backpropagation baselines reached 86.80% and 88.68%. A variant that allows updates through saturated hidden units reached **92.16%**. The comparison points to a useful design choice in the update gate. The results give no evidence for broad superiority over backpropagation.

The one-bit result uses binary weights and activations during training and inference. Training keeps a higher-precision accumulator behind each weight. Discarding that accumulator after each update freezes this rule on the tested one-bit grid.

## Reading guide

- [Findings](FINDINGS.md) gives the equations, paired comparisons and limits of the claim.
- [Search and benchmark](METHODS.md) specifies the circuits, tasks, costs, controls and full accuracy tables.
- [Mechanism and proofs](WHY_PEEL_AND_THEOREMS.md) explains the convergence bound and a two-input obstruction.
- [Initial protocol](PROTOCOL.md) and [follow-up protocol](CONFIRMATION.md) separate exploration from confirmation. The follow-up studied the third-ranked program after the first two turned out to be equivalent.
- [Reproduction](REPRODUCE.md) covers full replay, independent arithmetic, proof checks and file integrity.
- [Measurements](results.json) contains the archive, rate selection, test counts and paired statistics.

All inputs are generated from fixed seeds. The experiment runs on a processor without an accelerator and needs no external datasets.
