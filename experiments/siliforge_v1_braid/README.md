# SiliForge v1

SiliForge helps inference engineers choose a precision for each layer, pack local weights and check whether a faster prediction agrees with a full run.

**All 42 memory plans fit their stated budgets.** They cover seven assumed layouts, two memory limits and three context lengths. The tightest plan leaves 681,612 bytes. A change in the checkpoint layout or in the space the runtime needs can erase that margin.

**The guarded engine preserved all 30,720 decisions in the synthetic study.** With every switch on, it exited early on 1,282 of 1,920 queries. It ran another 51 to full depth and retried 587 at reference precision. Without the guards, 998 winners changed. The [interference report](BRAID_INTERFERENCE_REPORT.md) separates routing failures from numerical errors.

## Run locally

Use the versions in [Requirements](REQUIREMENTS.txt). Run the following from the package directory. The test suite needs no network, checkpoint or accelerator.

```sh
./reproduce.sh
```

The runner checks every file digest, builds the optimised and instrumented engines, runs the tests and compares fresh results with the saved tables. It also verifies the proofs in a temporary copy. The two native builds must agree with the array implementation on every recorded integer field.

The [conversion guide](FORGE_RUNBOOK.md) gives the input format and one command to pack a checkpoint. The [memory table](results/footprints.csv) identifies the manifest for each layout and lists exact byte counts. The packer rejects a mismatched inventory before writing weights.

## How a weight gets its bits

The planner groups projections that share a precision. A group with $N$ weights, positive sensitivity $s$ and $b$ bits has a proxy loss of $Ns/4^b$. The improvement from two to three bits is four times the improvement from three to four. Groups differ in size, so an upgrade with the best gain per byte can still block a better combination.

The solver subtracts fixed costs and reserves the cheapest feasible completion. At each step it discards an allocation only if it exceeds the remaining budget or another allocation costs no more and gives at least as much gain. It compares rational gains after multiplying by a common denominator. This finds the lowest loss at fixed placement. The number of surviving allocations can grow exponentially.

The sensitivity estimates and expert order are assumptions. They do not predict the loss of a real checkpoint. The converter measures the fourth moment of each submitted matrix and selects a codebook without changing the assigned rate.

| Centred kurtosis | Codebook | Encoding rule |
|---|---|---|
| At most 40 | W80 | Choose a direction and radius for each four weights. Encode the remaining error with any spare bits. |
| Above 40 and below 80 | SphereMap v4 | Choose scalar or circular lookup tables, with or without rotation, for each group of 64. |
| At least 80 | Residual vector quantisation | Fit a dictionary of pairs, then fit a second dictionary to the first error. Both have a zero entry. |

Kurtosis compares the fourth central moment with the square of the variance. The router sums integer powers of the stored values and compares fractions exactly. Constant matrices take the first route. Codebook fitting and the projections use floating point.

W80 here uses the 80 nonzero vectors in $\{-1,0,1\}^4$, each divided by its length. For a fixed number of nonzero entries, matching signs on the largest magnitudes maximises the inner product. Sorting once leaves four support sizes to compare. Three radii give 240 base codes per byte. This construction extends the fixed lookup tables and has its own container.

## What the proofs cover

The [proof source](lean/SiliForge.lean) imports only the initial library. Version 4.37.1 replayed all 32 theorems from a clean build. The [dependency check](results/axioms.txt) found no axioms in any theorem.

| Result | Guarantee |
|---|---|
| `braidedSoundness` | Given the error recurrence, tail bound and strict score gaps, the winning class and every route agree with the reference. Equal routes give the same deterministic walk. |
| `quotientTail` | A repeated pair of updates with slope one quarter gives a finite bound on the remaining motion. |
| `allocationOptimality` | Every feasible collection of discrete menus admits an optimal retained plan under the proved pruning conditions. |
| `finiteClash` and `boundaryTie` | Separate tolerances can allow a joint reversal. Equality at twice the error can allow a tie. |

The proofs use integers after clearing denominators. They assume the stated error bounds and a common score offset where needed. Tests cover the floating kernels, file formats and agreement between implementations. Real checkpoint quality, peak device memory and elapsed inference time remain unmeasured.
