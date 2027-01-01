# Post-pause experiment on RTX 3080 and M1 Max

Can a model trained on 16-step examples improve its **neural** answer on longer programs when it reads graph states? Score that answer separately from the exact return value. This is an experiment specification. The CPU package contains the operator reference and its tests. Accelerator ports and training remain future work.

## Fixed model

Train from random initialization. Use tied 256-byte input and output embeddings, width 640, 12 pre-normalized blocks, two RMSNorm gains per block, a final RMSNorm, epsilon $10^{-5}$, and SwiGLU with inner width 1,664. Use no linear biases except the scalar graph gate. No dropout. Each block has four square projections, one Local42 parameter vector and three feed-forward matrices.

$$
N=256(640)+640+12[4(640)^2+3(640)(1664)+2(640)+7(640)+1]
=58,232,972.
$$

Allocate the same slots in every arm and report both allocated and active counts. For the sparse model let $h=\mathrm{RMSNorm}(x)$, $u=W_vh$ and $a=\sigma(W_gh)$. Compute $b=B(u,F,c)-u$ with the reference block $B$. Set $x'=x+W_o(a\odot b+(1-a)\odot W_l h)$. Add a residual SwiGLU on the second normalized state. All arrays are batched per independent packet.

Use degree four, fixed unit 64 and causal stage $(\ell\bmod 6)$ at zero-based block $\ell$. This covers 4,096 previous and current byte positions in six stages. Make the sparse gather relative to the packet start. Mask invalid slots to zero and divide by four. Keep the first phase pair undamped. Copy the initial gate, frequency and projection arrays from `block.initialize(640, seed+layer)`.

For dense arms use ten 64-channel heads and the four projections for Q, K, V and output. Replace the sparse residual with conventional causal attention. Apply the graph contribution to V before mixing when enabled. Base 10,000 RoPE rotates all pairs. Use an extra sparse rotary control with the identical frequency schedule as Loxo-Rel, setting $\beta=0$. This holds the frequencies fixed for the dilation comparison.

Initialize remaining weights from a zero-mean Gaussian with standard deviation .02. Divide output and feed-forward residual projections by $\sqrt{24}$. Set normalization gains to one. Initialize on CPU once per seed, save tensor names and shapes, and distribute identical arrays to both ports. Never share state between training arms.

## Data and causal interface

Use an offline generator with NumPy PCG64. For packet index $j$, seed it with `SeedSequence([42, split, task, L, j])`. Use splits 0, 1 and 2 for training, validation and test. Train only at 16 records. Validate at 16 and 32. Test lengths 16, 32, 64, 128, 256, 512, 1,024, 2,048 and 4,096 with 256 packets per task and length. Use independent data across splits and pair packets across arms.

Use the four generators in `reasoning.trial` with independent streams per task. Draw the pointer start uniformly. For chains choose a correct demand or a single selected-edge error with equal probability.

For decimal strings force a carry across the whole input with probability 1/8. Randomize the symbol dictionary once with seed 424242. Train the S₅ parser on the same 60 length-16 examples as `fit_decoder` and freeze it. Log parser accuracy.

Serialize a one-byte task tag (0 through 3 in table order), a two-byte length and a two-byte query field. Unsigned integers are little-endian. The length and task determine boundaries. Predict answer bytes after the last record. Optimize mean answer-byte cross entropy per packet, with no loss on prompt bytes. Evaluate greedy exact match across the whole answer without teacher forcing.

| Task | Record | Query field | Answer |
|---|---|---|---|
| Pointer | uint16 successor | initial vertex | uint16 destination after $\lfloor L/2\rfloor+3$ hops |
| Word | one cipher ID | zero | five final images in order |
| Chain | two uint16 endpoints, one selection byte, one demand byte in vertex order | zero | one validity bit as a byte |
| Carry | two decimal bytes | zero | $L+1$ little-endian sum digits |

For prefix programs emit $F$ at the last byte of each complete record. Carry the latest view forward until the next complete record. For pointers emit the queried destination view only when the packet is complete. For chains emit the boundary at vertex zero with the packet certificate at completion. Fill every unavailable slot with zeros and $c=0$. Never feed answer bytes to the graph.

Pointer and chain views can convey solution information directly. Report this as access to a structured executor. Include a comparison with the same features on a fixed tape in the dense model.

Add a separate robustness split with one wrong valid word symbol and a second split with a valid irrelevant packet in the graph lane, leaving neural inputs and targets clean. Test 256 examples per length and report clean-to-corrupt changes.

## Arms and controls

| Arm | Neural mixer | Graph |
|---|---|---|
| A | Dense RoPE | Off |
| B | Dense RoPE | Same fixed program and feature stream as F |
| C | Causal degree four, fixed stride one | Off, rotary only |
| D | Causal degree four, growing stride | Off, rotary only |
| E | D plus learned dilation | Off |
| F | E | Learned gate with certificate |
| G | E | Always inject valid features with gain one |
| H | E | Permute valid views across packets of the same task and length |

Compare C to D for reach, D to E for geometry, E to F for graph access, F to B for sparse versus dense with graph information and F to G for gating. H checks whether the association matters. For paired evaluation, count a solver win only on the separately reported discrete output. Disable the optional last-layer cache in the primary runs.

## Schedule and hardware checks

1. Port `block.forward` to PyTorch tensor operations and MLX arrays. Start with explicit gathers and no custom kernels. Compare FP32 outputs and all continuous gradients to CPU float64 at $(L,d)=(7,6),(64,32)$ on exactly the same fixtures. Require maximum absolute error below $3\cdot10^{-5}$, full integer equality, and no changed past outputs after a future edit. Stop a failing port before mixed precision.

2. On the RTX 3080 use PyTorch FP16 matmuls with FP32 master weights, loss scaling initially 1,024, and FP32 phase, normalization, reductions and optimizer state. On M1 Max use MLX FP16 matmuls with the same FP32 exceptions. Keep exact graph updates on CPU and charge transfer time separately. Checkpoint each block. Clamp no gradients except the global norm. Reject nonfinite updates and retry at half loss scale.

3. On both machines run 128 updates of each arm with seed 42. Compare step-zero losses and gradient norms within 0.5% relative error. Record throughput after 16 warm-ups. On a mismatch replay in FP32 before proceeding. For each measured window synchronize the device before and after. Materialize lazy MLX results. Record peak accelerator memory and host memory separately.

4. Train each arm for 4,096 accepted steps on RTX with seeds 42, 43 and 44. Replicate A, E and F for seed 42 on M1 Max. One update uses 64 independent packets, 16 per task. Use eight microbatches of eight packets with two per task. H swaps views within each pair. Halve the microbatch on memory failure, precompute H pairs and preserve the update batch and order. This gives 262,144 packets per run.

5. Use AdamW with $(.9,.95)$, epsilon $10^{-8}$, weight decay .1 on matrices only and global gradient norm cap 1. Linearly warm to .0003 over 256 updates. Cosine decay to .00003 over the remaining 3,840. Save optimizer, weights, RNG and data index every 512 steps. Select the final checkpoint for the primary result. Record loss, exact match, accepted steps, token counts and elapsed time.

6. Evaluate one long packet at a time. Dense scores can exceed memory at 24,582 bytes for the longest chain with its answer. Use exact causal tiled online softmax, query tiles of 64 and key tiles of 512. Check against materialized attention at length 128. If a run exceeds resources, mark that cell missing. Report the actual evaluated denominator and preserve shorter-length results.

Use mean neural exact match over tasks and lengths 128 through 4,096 as the primary endpoint. Publish all paired seed differences, the worst task and every per-length count.

Advance F only if it beats both E and B by at least two percentage points on the primary endpoint for every RTX seed and loses at most one point against B on clean length 16. Otherwise keep the simpler winning control. Report corrupt-packet failure rates and hardware cost independently.

## Evidence behind these choices

These are observations from earlier studies.

- An architecture pilot records indexed attention every fourth layer, partial rotary dimensions, gated output and four-token indexing groups. It isolates the output gate and ordering mechanism. It omits expert routing and indexed search.

- The weft-loom issue 61 excavation identifies the originating proposal. Its pilot tied retrieval and a fixed tape on 512 examples. That motivates arm B.

- A Loxo-Rel versus RoPE study reports 99.78% local offset retrieval but only 13.84% first-token recall with pure damping at length 144. An avian continuum latency study distinguishes arrival from raw sign accuracy. Both motivate separate reach and accuracy tests.

- A validity and relevance dual-gate study found 512 neutral decoys accepted. A hybrid graph machine-learning transfer study reports persistent errors after one corrupted command. These motivate H and both robustness splits.

- A wave digest describes the kernels 64 M1 Max arithmetic witness with 245,936 FP32 words per path. That motivates separate arithmetic and timing checks here. Its bit matches do not certify transcendental functions on this block.

