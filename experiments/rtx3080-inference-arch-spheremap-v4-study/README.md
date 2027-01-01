# RTX 3080 inference and weight study

Read [the measured results](RESULTS.md) for comparisons. All packet lengths count input records. All energy figures describe the laptop GPU board. The package contains source and numerical observations. It contains no model weights.

## Reproduction

Run the following from a separate copy of the directory. The two runs replace their own measurements. Use the original workstation with its local guard and offline model snapshots. The shell wrapper sets the required environment, enforces admission, removes temporary compiler files and checks device memory after the Python process exits. A busy guard must clear before launch.

```bash
export HF_HUB_OFFLINE=1 PYTHONDONTWRITEBYTECODE=1
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True OMP_NUM_THREADS=2
python3 -I -B weights.py
bash run.sh B
bash run.sh A
```

To check the shipped observations without a GPU or weight cache, run the commands below in the original directory. The verifier checks the data independently of the prose, including time windows and energy integrals.

```bash
sha256sum -c SHA256SUMS
python3 -I -B verify.py
python3 -I -O -B verify.py
python3 -I -B -W error verify.py
```

## Paired tasks

Each fit trains both tasks. Seeds 42, 43 and 44 determine initialization and independent packet draws. All arms see the same draws within a seed. Each update uses 32 packets per task. Training lengths 1, 2, 4, 8 and 16 receive 24, 16, 16, 16 and 184 updates respectively. Test draws use a separate random stream with 64 packets per task and length per seed.

Length 16 measures performance within the training range.

**Permutation composition.** The six symbols represent four adjacent swaps on five points, a cycle and the identity. Exact match requires all five final images. Marginal predictions can repeat an image. A uniform random permutation would score one in 120.

**Directed reachability.** Each record links two successive layers of four vertices. Two pairs on the left connect to two pairs on the right through complete bipartite subgraphs. Each record can swap the pairs. Adjacent records share a partition. The task asks whether vertex zero reaches vertex zero in the final layer. Boolean adjacency products supply labels.

A parity check independently validates them. This family tests long paths with branching and merging, but its parity structure limits generalization to other graphs.

## Architectures

Six residual blocks use width 256, halfwise RMS normalization, bias-free projections and a SwiGLU with inner width 512. Dense uses four causal attention heads with rotary base 10000. Sparse stages read offsets 0, 1, 2 and 3 multiplied by 4 to the stage index power. Zero padding and division by four apply even at the boundary. The six base-four digits cover every lag through 4095.

Reach alone gives no accuracy guarantee.

Loxo rotates each channel pair by omega times lag divided by 64 and multiplies it by exp of minus squared beta times that scaled lag. A learned sigmoid mixes this signal with a local projection. Meridian adds a trainable action distribution per input symbol over a supplied task-specific transition library. Soft matrices compose by multiplication.

Task loss trains the router through final marginal probabilities and through a learned gate on log probabilities. The hard executor picks one action per symbol. The graph library spreads probability equally along each of two edges. On this graph family, twice the final mass at vertex zero represents the binary answer.

The neural pass disables executor input at evaluation. Meridian still had joint training. Assisted rows combine the executor with neural logits. Executor rows omit the neural head. None of the bridge scores establishes that a network learned group multiplication from scratch.

## Growth and stopping

Age, Global and Freeze start with width 128 on the sparse trunk. After 192 updates, they double both hidden and feed-forward widths while preserving the old parameters and optimizer state. Every new-to-old matrix block starts at zero. Age and Global draw active incoming rows with unit expected old-input squared row norm. Freeze zeros the incoming rows and new embeddings too.

Separate RMS statistics preserve the old stream. The shock check reuses the same batch before and after expansion in both FP32 and BF16 autocast.

AdamW uses betas 0.9 and 0.95, weight decay 0.01 and a global gradient norm limit of one. FP32 parameters and optimizer state accompany BF16 autocast. The router uses a separate constant step of 0.15 without decay. Other original parameters follow a cosine from 0.0006 to zero over 256 updates. Global gives newborns the same decayed rate.

Age and Freeze restart the same cosine over the 64 remaining updates for newborns alone. This comparison isolates the schedule between the two active starts. It changes both cumulative rate and its timing.

Meridian and the three growth arms project each decision logit to two three-vectors. Normalize the first to s and call the second h. Add 0.01 times the mean squared norm of their cross product to the objective. The first cross product coordinate initializes update v. Each of 12 steps adds v to the logits and cyclically shifts v within the decision before halving it. This is a bounded readout loop.

The guarantee is specific to this recurrence.

After a step, the sum of future absolute changes to one logit is bounded by twice the maximum absolute entry of the next v, by geometric summation. The leader is safe if its gap exceeds four times that maximum. A further FP32 cushion of 0.00001 times one plus the two maximum magnitudes covers accumulation roundoff for these finite, normal-range values.

The adaptive pass removes decided rows. Every decision is checked against a separate full pass. One permutation has five decisions. Saved steps count individual decisions, excluding the trunk. Timings use full depth.

## Weight sample and compression

The pinned BF16 shards in `weights.py` provide 21 Qwen2.5 0.5B projections and 18 Dory 2.0 4B projections. Dory has different mixer types and no separate gate projection in the selected feed-forward blocks. Each tile contains 64 evenly spaced rows and four evenly spaced contiguous blocks of 128 columns.

The separate Qwen2.5 1.5B stress tile includes the largest magnitude by replacing the nearest row and block. It was selected after screening Q, K and O projections in three Qwen sizes.

`inventory.json` gives the original keys, shapes, tile hashes and exact rational population excess kurtosis for full matrices and tiles. A BF16 histogram yields integer moments in common units. The ratio of the fourth central moment to squared variance minus three cancels that unit.

The CPU reference in `sphere.py` fits group-64 scalar and polar panels in raw and signed Walsh frames. Mixed-4 also competes adjacent 3 and 5 bit groups against two 4 bit groups. Both v4 formats use 4.25 bits per weight including metadata. The v3 control fits a signed Walsh scalar table with FP16 scales. NF4 and symmetric INT4 use group absolute maxima.

The spherical W80 and residual VQ routines in `spherical.py` follow the SiliForge reference. W80 uses the 80 normalized nonzero four-dimensional ternary vectors, three radii and two residual bits per coordinate. RVQ uses two learned 16-entry pair dictionaries.

Meridian's Fold80 is a different control. It shares one of 80 learned centers across two folded pairs with individual signs and swaps. VQ uses 128 signed centers. The pair controls have different rates. The audit includes their dictionary and framing costs. The other rates omit common file headers. All fits use the sampled weights.

CUDA measures reconstruction errors and projection errors with 64 Gaussian probes per tile. These probes cannot establish language model quality.

## Measurement details

`B.py` compiles a Triton kernel that consumes a byte per weight pair and two metadata bytes per group. It selects scalar or polar entries and raw or transformed inputs. The signed input transform runs on every call. Each output row and batch member has a separate thread block.

The three large shapes repeat the first Qwen 0.5B query tile, including its sign pattern, and truncate only on group boundaries. They measure shape cost. The audit also runs the packed kernel on every original tile.

Synchronized wall times include launches. GEMV uses the median of 12 warmed blocks per cell, packed first, then dense FP16 with the same dequantized weights. Effective bandwidth counts the two planes and one FP32 input and output per batch once. Hardware memory traffic can differ. The denominator uses twice the reported maximum memory clock times bus bytes.

Prefill and cached decode use a single permutation packet. Decode replays the last token with an identical prefix of length L minus one, including cache concatenation. Meridian includes hard routing. Rates use the middle sorted block of five calls after warmup. Cache and full-sequence differences appear in `throughput.csv`.

The power traces use monotonic host times on receipt of NVIDIA management samples requested every 40 ms. Each sample covers its nearest part of a measurement window. Average power is integrated joules divided by elapsed seconds. Counts use input records for training and prefill, new records for decode and individual vectors for GEMV.

Laptop board readings include idle draw and can lag short bursts. They exclude host and display system costs. No idle subtraction or wall-power estimate was applied.

## File guide

`training.csv` records parameter counts, gradients, shocks, learning-rate sums, training windows and allocator peaks. `history.csv` samples the optimization trajectory. `accuracy.csv` counts exact packets, component answers, steps and flips. The throughput file includes independent energy measurements for prefill and decode.

`summary.json` aggregates the measured CSV files. Run `python3 -I -B summarize.py` after collecting both experiments. The historical interruptions are listed separately and included in the original campaign budget. For a fresh run compare the individual A and B device records. The tables in this report describe the original runs.

`fixtures.py` checks sequential labels, spherical nearest directions, codec round trips, fourth moments and the decision bound on CPU. The frozen reference modules are included locally. The host driver, Python environment, resource guard and listed model cache entries are external prerequisites.
