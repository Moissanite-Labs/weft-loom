# Search and measurement

## What was blind

The inner loop receives port numbers and gate numbers. Its only score inputs are correct counts on development examples and gate depth. There is no learned proposal model, rule library or human screening of expressions. The grammar, phase interface, return options, tasks and budget are human choices. In particular, making local forcing available is a strong prior. The search cannot establish novelty or independence from all prior knowledge.

The search executable includes only the network and circuit headers. It emits numeric programs. A separate executable adds comparators and interventions. The first selection used numeric programs only. Decoding revealed a familiar positive-phase correlation and a clipped variant of random feedback. No architecture changed in response to those discoveries.

## Network and phase semantics

Use nine inputs, twelve hidden units and one output. Append a constant 1 to the input and hidden vectors, giving 120 incoming and 13 outgoing weights. Initialize master weights uniformly on the dyadic lattice from -1/2 inclusive to +1/2 exclusive in steps of 2^-24. Each hidden unit has a fixed independent sign B. Initial activations and edge registers are zero except for constant features.

Let C project onto [-1,1]. At width r in {1,2,4} use M=2^r-1 and Q(z) equal to the nearest odd numerator divided by M in [-1,1]. Exact midpoints go upward. The continuous condition uses Q=C. Computation uses binary64 with contraction disabled. Thirds and fifteenths are rounded in this implementation, so the ideal midpoint statement on those grids is a mathematical specification. The one-bit runs for the two studied programs have exact dyadic arithmetic and independent integer replays.

The layer factor s is 1/4 on the majority task, including its continuous control, and 1 elsewhere. All proposals use the same pre-write snapshot. For a target t in {-1,1} the fields and states are

    u = s W x             h = Q(u)
    a = s V h             o = Q(a)
    d = t - o             H = Q(u + s b d)

Use the sign of o as prediction with zero positive. The vector b selects one of B, -B, V without its bias entry, or sign(V) without its bias. The bias feature remains 1 in each phase. H is one simultaneous nudge. Neither H nor the target enters test inference. There is no simulation to equilibrium.

In a continuous or master run, an accepted update adds η times the proposal to the master register and clips it. The live weight is Q of that register. In a direct run even initialization projects, and after every write the live value replaces the master. T3 quantizes forward weights, hidden and output states and nudged hidden states during both training and evaluation where applicable. Inputs are binary there. Sums, error messages and optimizer registers can be wider. A bit width here describes live weights and activations, without any claim about total device memory.

## Synthesis

Each edge gets the same program. On incoming edge ij use local free states (xᵢ,hⱼ), nudged states (xᵢ,Hⱼ), local return bⱼ and force s bⱼ d. On outgoing edge j use (hⱼ,o), (Hⱼ,t), return 1 and force d. The network offers the following terminals, in order.

| Ports | Meaning |
|---|---|
| 0, 1 | local free pre and post states x,y |
| 2, 3 | local nudged pre and post states X,Y |
| 4, 5 | X-x and Y-y |
| 6, 7, 8 | live edge weight, return coefficient, local force |
| 9 | last accepted proposal projected by Q |
| 10 | C of free field minus free post state |
| 11 | previous presentation's free post state |

Start with one port, then apply one to four instructions. Binary instructions take the accumulator and another port. In order they are addition, subtraction, multiplication, minimum and maximum. Unary instructions are negation, clipping, sign with positive tie, two-bit rounding, absolute value, the indicator of at least 1/2 and sign with zero preserved. Each result saturates to [-2,2]. The proposal equals s times the final accumulator. The code format and trial numbers are in results.json. Unused operands have canonical zero encodings.

1. Enumerate all 804 depth-one expressions with individually sampled rate and route. Use 10 rounds of 128 new unique mutations. Sample parents uniformly over occupied cells at the start of each round. Mutations change a port, opcode, length, route or rate. Identity includes the rate. The 2,084 trials thus need not be semantically distinct.
2. Score 192 presentations per run and 96 examples per test slice on each of two development seeds. Denote the four task accuracies by A, B', C' and D. Average the two longer lengths inside B' and the three master grids inside C'. A cell is the tuple of floors of 16 times (A+D)/2, B' and C', followed by depth. Maximize the four-task mean within each cell and retain the earlier trial on ties.
3. The archive had 302 occupied cells. Deduplicating codes across rates and taking the union of the top 24 overall and top four per task gave 27 programs. Rank on fresh seeds per [the initial protocol](PROTOCOL.md). The leading scores were 14996/18432 twice and 14848/18432. Trial 162 and trial 228 only interchange operands. Trial 1980 came from mutation. The two selected operators both ignore the lag and register ports.
4. Fit learning rates independently for each method and condition on a common grid from 2^-9 through 2^1. Repeat from the same initial snapshot per paired seed. All tests measure the last iterate. Test inputs and correctness counts never guide a write. The descriptive signal for trial 1980 motivated a single new family on disjoint seeds under [the follow-up protocol](CONFIRMATION.md). The two families have separate error control. The protocols are local records without external timestamping.

## Problems

| Condition | Training and evaluation |
|---|---|
| T1 | Three-sign parity, equivalent to a two-stage XOR chain up to sign convention. A random permutation selects three coordinates with absolute value between 0.75 and 1. Six nuisance coordinates lie in [-0.125,0.125). A fixed seed-specific sign multiplies the product. Training and tests use separate streams. |
| T2 | A random binary vector starts nine memory traces. Recall the signed first symbol of one seed-selected coordinate. For each later step update all traces by x ← (15x+ξ)/16 with independent uniform noise in [-1,1). Train on final traces at length 8. Test on independent length 8, 16 and 32 sequences. |
| T3 | Predict the majority of five randomly selected and signed bits among nine. Shuffle 256 complementary input pairs. Use 128 pairs for three shuffled training epochs and the other 128 for testing. All 512 inputs are distinct across the two sets. Reuse the identical partition, teacher and initialization across widths. Q means master storage and D means direct projection. |
| T4 | Reuse T1 exactly with a 2-in-5 independent chance of dropping each weight write, including its local optimizer state. Lagged activities still advance. The 24 runs accepted 1,470,075 of 2,451,456 opportunities per method. This measures dropped writes at a synchronous snapshot. |

The sequence state is a fixed leaky memory. Only its decoder learns. Length changes the signal to noise ratio. Longer lengths are unseen by each trained learner but known to search and calibration. This experiment tests generalization to new longer sequences, with no claim of discovering a recurrent transition or an unanticipated length regime.

## Comparators and controls

Write G for the indicator |u| < 1. Products apply per component, and outer products cover all incident edges. All proposals below are multiplied by the selected learning rate before projection.

- Synchronous SGD uses outgoing proposal s d hᵀ and incoming proposal s² (Vᵀ d ⊙ G) xᵀ with the output bias excluded from feedback. In the continuous case this is descent on the integral from zero to a of C(z)-t. The derivative with respect to a is o-t. At low bits it uses the analogous residual with a straight-through estimator for hidden rounding and the same saturation gate.
- Adam uses these gradients, first and second decay factors 0.9 and 0.999, per-edge bias correction and an additive denominator constant 10^-8. The clock advances on accepted writes. FA replaces the returning V by fixed B. The follow-up's SGD-wide sets G to one everywhere.
- CHL does one free sweep starting with zero return, followed by one clamped hidden sweep U=Q(u+s Vᵀ t). Its incoming proposal is s(U-h)xᵀ and outgoing proposal is s(t Uᵀ-o hᵀ). Centered CHL replaces t by d only in the hidden sweep. This is a matched finite-step contrastive comparison. It does not measure a converged equilibrium propagation baseline.
- The sign control independently flips each proposed change with probability 1/2. The permutation control applies fixed random nonzero cyclic shifts within each of the two edge arrays. The eight random draws per panel have the target's depth and return route, uniformly drawn opcodes and uniformly drawn relevant ports, with replacement. Each gets its own rate. The first panel perturbs rank one and the second perturbs rank three.
- Return ablations set b to zero, the tied weight, the fixed sign or the opposite of sign(V) as labeled. The gated ablation multiplies rank three's incoming proposal by G. All are recalibrated, so their differences include the effect of recalibration.

## Budget and pairing

Every measured trajectory trains exactly 133 weights for 768 presentations. Each presentation permits 133 forward edge contributions, 12 hidden return sites and 133 local proposals with one masked commit per edge. Each test slice takes 256 forward sweeps. Every measured run has 102,144 weight-write opportunities. No early stopping, extra epochs, test-time adaptation or best-of-seed selection occurs.

On the measured trajectories the same instrumentation computes all reference proposals, both wiring controls and the local program on the trajectory's current state. Only the chosen vector reaches the commit operation. The other vectors feed counts of nonzeros and sign agreement with SGD. The evolving moment registers never feed a local program. The primary comparisons use the same local tape on the candidate and its references in each family. The two different ranks take one and two gates within a four-gate capacity. Selection disables instrumentation on short runs. Dispatch, arithmetic and projection costs can differ. The controlled budget is edge visits and update opportunities, without any equality claim for elapsed time or energy.

Program discovery is an additional cost. The search used 2,084 × 2 × 6 short runs, then 27 × 3 × 6 × 4 shortlisting runs. Within each experiment each method gets the same calibration budget per condition. Random streams are indexed by seed and purpose. The split, teacher, initialization and mask are identical across competing methods on a paired run. The unit for inference is the seed, since examples share a fitted network. For w wins in n non-tied pairs the one-sided probability is the sum of binomial coefficients from w through n divided by 2^n. Holm adjustment uses the running maximum of the sorted probabilities times the remaining family size, capped at one. A small probability supports a difference in paired win frequency. Mean differences are descriptive.

## Accuracy by condition

Each cell is the mean percentage correct on 24 paired seeds. The random row averages all eight draws. Rank two duplicates rank one exactly. The two first-panel wiring controls and all return interventions in this table apply to rank one.

| Method | T1 | L8 | L16 | L32 | T4 |
|---|---:|---:|---:|---:|---:|
| Rank 1 | 79.38 | 97.46 | 93.98 | 74.54 | 72.88 |
| Rank 3 | 64.79 | 100.00 | 99.98 | 88.64 | 70.20 |
| SGD | 95.88 | 100.00 | 100.00 | 89.84 | 99.66 |
| Adam | 100.00 | 100.00 | 100.00 | 89.88 | 100.00 |
| CHL | 87.50 | 100.00 | 100.00 | 89.11 | 99.77 |
| Centered CHL | 50.46 | 100.00 | 100.00 | 89.55 | 61.31 |
| FA | 100.00 | 100.00 | 100.00 | 89.81 | 99.80 |
| Random mean | 53.26 | 50.69 | 50.71 | 50.08 | 51.31 |
| Sign flips | 50.41 | 50.86 | 50.78 | 50.57 | 49.15 |
| Permuted writes | 50.08 | 50.94 | 50.72 | 51.19 | 47.35 |
| No return | 49.10 | 74.71 | 68.78 | 57.01 | 55.83 |
| Reversed sign | 56.10 | 57.16 | 55.99 | 51.63 | 47.31 |
| Tied return | 74.17 | 87.17 | 82.70 | 67.51 | 72.40 |
| Fixed return | 72.09 | 93.68 | 87.34 | 67.22 | 77.86 |

| Method | real | Q1 | Q2 | Q4 | D1 | D2 | D4 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Rank 1 | 84.91 | 66.37 | 83.30 | 82.39 | 51.95 | 62.65 | 84.07 |
| Rank 3 | 99.45 | 93.65 | 99.33 | 100.00 | 51.95 | 60.21 | 91.72 |
| SGD | 98.76 | 87.01 | 99.89 | 99.89 | 50.49 | 60.21 | 95.00 |
| Adam | 99.37 | 87.68 | 100.00 | 100.00 | 69.66 | 92.76 | 99.98 |
| CHL | 98.14 | 87.09 | 96.29 | 97.51 | 51.95 | 50.28 | 85.35 |
| Centered CHL | 99.64 | 88.92 | 99.89 | 99.51 | 51.95 | 50.73 | 61.41 |
| FA | 99.61 | 89.23 | 100.00 | 99.50 | 50.49 | 60.21 | 84.23 |
| Random mean | 50.24 | 49.78 | 50.28 | 50.36 | 51.95 | 51.33 | 52.33 |
| Sign flips | 52.80 | 49.50 | 48.93 | 51.74 | 51.95 | 50.83 | 52.59 |
| Permuted writes | 56.64 | 55.91 | 58.25 | 56.51 | 51.95 | 53.45 | 56.05 |
| No return | 71.22 | 66.28 | 69.79 | 70.00 | 51.95 | 58.79 | 64.60 |
| Reversed sign | 59.34 | 63.30 | 59.51 | 58.97 | 51.95 | 56.04 | 55.34 |
| Tied return | 80.50 | 66.37 | 83.14 | 79.93 | 51.95 | 59.90 | 79.51 |
| Fixed return | 84.93 | 66.36 | 83.30 | 84.72 | 51.95 | 65.07 | 84.57 |

## Independent Q1 follow-up

Rank three is the target here. The table gives percentages on 64 new seeds. SD is across seeds. The random mean pools draws and seeds for the mean only. The rate column gives e in η=2^e. The final two columns compare rank three against the six specified references.

| Method | Mean | SD | e | W / tie / L | Adjusted p |
|---|---:|---:|---:|---:|---:|
| Rank 3 | 91.44 | 7.55 | -1 |  |  |
| SGD | 86.80 | 6.32 | -2 | 47 / 0 / 17 | 0.000681 |
| Adam | 88.68 | 4.57 | -7 | 42 / 1 / 21 | 0.022283 |
| CHL | 88.02 | 5.43 | -5 | 46 / 0 / 18 | 0.001543 |
| Centered CHL | 91.28 | 4.96 | -2 | 32 / 1 / 31 | 0.525773 |
| FA | 88.57 | 6.22 | -3 | 41 / 1 / 22 | 0.033862 |
| SGD-wide | 92.16 | 5.28 | -2 | 34 / 2 / 28 | 0.525773 |
| Rank 1 | 73.43 | 5.92 | -1 |  |  |
| No return | 66.00 | 6.45 | -5 |  |  |
| Gated rank 3 | 90.39 | 6.01 | -2 |  |  |
| Tied return | 91.98 | 5.20 | -3 |  |  |
| Sign flips | 52.61 | 8.66 | -1 |  |  |
| Permuted writes | 50.08 | 8.75 | -8 |  |  |
| Random mean | 49.74 |  |  |  |  |

Rank three scored between 185 and 256 hits per seed. It has a lower mean than SGD-wide despite winning more pairs, because some of its losses were larger. The two panels use different tuning and test seeds. Their observations are kept separate.
