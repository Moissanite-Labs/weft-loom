# Adaptive Conceptual and Surface Residual Ablation

This study tests when a neural model can reason over a small language-independent graph of concepts instead of attending over every raw surface token. It pairs 64 trained PyTorch models on an RTX 3080 Laptop GPU (`SM_86`) with 65 machine-checked Lean 4.37.1 theorems for contributors evaluating representation design under `#104`.

Each model separates input text into a compact 12-node conceptual graph (`C`, entities and relations without verbatim words) and a surface residual stream (`R`, exact spelling, quoted words, and subword suffixes).

Eight architectures with matched parameter counts (`86,196` to `86,307` parameters, within `0.13%`) train across eight paired seeds (`101..808`) with TF32 disabled, zero checkpoints written to disk, and zero leaked VRAM.

## Files

- `Weft104AdaptiveResidualCore.lean`: standalone `import Init` Lean 4.37.1 file proving 65 theorems without Mathlib, `Std`, `sorry`, `native_decide`, or `ofReduceBool`.

- `check_axioms.lean`: kernel axiom inspection script printing the axiom footprint of all 65 public theorems.

- `verify_weft104_mechanisms.py`: standard-library Python verifier using exact `int` and `fractions.Fraction` arithmetic (`860` exact checks, zero floats, zero bare `assert` statements).

- `run_weft104_ablation_sm86.py`: reproducible PyTorch GPU training and evaluation runner implementing all eight arms, adversarial metadata-poison checks, and VRAM leak verification.

- `RECEIPT_WEFT104_SM86_64MODELS.json`: sealed JSON output from the 64-model `SM_86` run (`canonical_metrics_sha256 = 7d41219fa2015dfe296cf3344a5885b5448e3716e79c76f3585fd43e63d93090`).

- `SHA256SUMS.txt`: SHA-256 checksum manifest for all study files.

## Verification Commands

Run the exact rational mechanism oracle across three Python interpreter modes (all three emit byte-identical stdout with SHA-256 `69eb1ceffa0910b8ab14eccd2759fb77ba2ba70bfc101f84bf7e6ccbaeb34d4f`):

```bash
python3 -I -B verify_weft104_mechanisms.py > /tmp/weft104_ib.json
python3 -I -O -B verify_weft104_mechanisms.py > /tmp/weft104_iob.json
python3 -I -B -W error verify_weft104_mechanisms.py > /tmp/weft104_ibwe.json
sha256sum /tmp/weft104_ib.json /tmp/weft104_iob.json /tmp/weft104_ibwe.json
rm -f /tmp/weft104_ib.json /tmp/weft104_iob.json /tmp/weft104_ibwe.json
```

Compile the standalone Lean 4.37.1 proof file and verify it with a fresh kernel replay:

```bash
mkdir -p /tmp/weft104_lean
lean -DwarningAsError=true -M 2048 -j 1 -o /tmp/weft104_lean/Weft104AdaptiveResidualCore.olean Weft104AdaptiveResidualCore.lean
LEAN_PATH="/tmp/weft104_lean:$(lean --print-libdir)" leanchecker --fresh Weft104AdaptiveResidualCore
LEAN_PATH="/tmp/weft104_lean" lean -DwarningAsError=true -M 2048 -j 1 check_axioms.lean
rm -rf /tmp/weft104_lean
sha256sum -c SHA256SUMS.txt
```

To rerun the 64-model PyTorch GPU benchmark on an `SM_86` device when the shared 1,797-row multilingual JSONL fixture (`SHA256 = d96f2dbaf201...`) is present:

```bash
python3 -B run_weft104_ablation_sm86.py --fixture path/to/triad_fixture.jsonl --out /tmp/receipt_sm86.json
```

## Empirical Results Across 8 Paired Seeds (`101..808`)

All wall-clock GPU evaluation times come from an uncontrolled laptop environment (`UNCONTROLLED_LAPTOP_NOT_CLAIMED`) and are recorded only for diagnostic context. Architecture cost comparisons use deterministic operation counts (`FLOPs / Correct`) and peak allocated CUDA memory.

| Architecture Arm | Params | Unseen Worlds Acc (`n=548`) | Residual Subset Acc | Fetch Rate | FLOPs / Correct | Peak Train VRAM | Permuted Dispersed Multi-Hop (`n=64`) | Zero-Shot Swahili (`n=77`) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `arm_c_adaptive_residual` (Adaptive `C` + top-6 `R`) | `86,307` | `99.75% +- 0.29%` | `100.00%` | `14.76% +- 0.21%` | `696,622 +- 2,165` | `158.4 MiB` | `65.62% +- 11.08%` | `69.81% +- 7.88%` |
| `arm_b_output_residual` (`R` at output head only) | `86,196` | `99.45% +- 0.54%` | `100.00%` | `0.00%` (head `100%`) | `807,698 +- 4,438` | `162.9 MiB` | `78.12% +- 18.90%` | `71.27% +- 6.45%` |
| `arm_a_invariant_only` (`C` only, `R` discarded) | `86,244` | `94.00% +- 0.25%` | `0.00%` | `0.00%` | `769,309 +- 2,034` | `151.8 MiB` | `82.03% +- 19.32%` | `38.64% +- 12.14%` |
| `arm_d1_dual_cross_attn` (Full dual cross-attention) | `86,196` | `99.54% +- 0.53%` | `99.22%` | `100.00%` | `5,649,052 +- 29,980` | `1,157.7 MiB` | `72.66% +- 14.92%` | `65.42% +- 6.94%` |
| `arm_d2_dual_split_gdn` (4-chunk split RoPE-GDN) | `86,196` | `99.86% +- 0.19%` | `99.61%` | `100.00%` | `5,630,867 +- 10,676` | `1,168.2 MiB` | `61.72% +- 11.78%` | `63.96% +- 5.80%` |
| `arm_e_nongraph_latent` (Flat bag continuous latent) | `86,244` | `89.99% +- 1.28%` | `0.00%` | `0.00%` | `803,772 +- 11,714` | `134.1 MiB` | `29.69% +- 7.28%` | `27.60% +- 15.20%` |
| `arm_f_token_transformer` (RoPE token baseline) | `86,244` | `95.12% +- 1.92%` | `100.00%` | `100.00%` | `5,847,172 +- 115,699` | `1,149.9 MiB` | `28.91% +- 10.53%` | `60.71% +- 10.27%` |
| `ctrl_shuffled_graph` (Arm C with deranged edges) | `86,307` | `98.86% +- 1.34%` | `100.00%` | `15.01% +- 0.74%` | `703,356 +- 10,595` | `158.4 MiB` | `42.19% +- 11.45%` | `69.32% +- 6.90%` |

In `arm_c_adaptive_residual`, a Stage-1 draft classifier runs on the 12-node conceptual graph first. A tiny 2-layer gate then measures collision impurity (`1 - sum_i p_i^2`, the complement of Rényi-2 purity), normalized Shannon entropy, quote indicators, and unknown-token density, without reading any ground-truth metadata.

When uncertainty is high (`14.76%` of unseen-world examples), the gate fetches up to six residual tokens into Stage 2. Across all `8/8` seeds, `arm_c_adaptive_residual` uses `8.39x` fewer FLOPs per correct answer than `arm_f_token_transformer` (`p_Holm = 0.01953 < 0.05`), uses `7.26x` less peak training VRAM, and improves unseen-world accuracy by `+4.63` percentage points (`p_Holm = 0.02344`).

Deleting surface negation words (`not`, `ليس`, `degil`, `ない`, `si`) and re-running inference flips predictions on `100.0%` of tested negation items across all conceptual graph arms (`93.75% +- 11.57%` on `arm_f_token_transformer`).

## Negative Results and Boundary Conditions

Three empirical boundaries remain unsolved by small scratch-trained models and are preserved in `RECEIPT_WEFT104_SM86_64MODELS.json`:

1. **Unseen compound passive morphology (`test_heldout_family` and `test_ood_2hop_passive`):** Training text has `90` active occurrences of `taught` versus `12` passive occurrences of `by`, and zero occurrences of `taughtby`.

   Scratch character-hash embeddings split across seeds between the active stem (`^ta`) and passive suffix (`by$`), giving `43.75% +- 32.73%` (`arm_c_adaptive_residual`) versus `60.94% +- 40.88%` (`arm_b_output_residual`) on 2-hop passive items (`p_Holm = 1.0`) and `3.12%` versus `34.38%` (`arm_f_token_transformer`) on 1-hop unseen passive items.

2. **Short-sequence eager kernel overhead:** On `test_unseen_worlds` (mostly `6` to `16` tokens), uncontrolled eager-PyTorch GPU evaluation takes `30.11 +- 0.72 ms` for `arm_c_adaptive_residual` versus `27.46 +- 0.36 ms` for `arm_f_token_transformer` and `14.38 +- 0.34 ms` for `arm_e_nongraph_latent`.

   Small CUDA kernel launches (`topk`, `gather`, `scatter_add_`) outweigh arithmetic savings on short inputs, and theoretical FLOPs for a 12-node graph exceed a token transformer when surface length `L <= 5` (`L*(1/5) = 7`).

3. **Zero-shot unseen-language lexical gap (`test_unseen_lang_sw`):** Without Swahili training examples or pretrained multilingual word embeddings, accuracy drops from `99.75%` on seen languages (`ar, en, ja, tr`) to `69.81%` (`arm_c_adaptive_residual`) and `71.27%` (`arm_b_output_residual`) on Swahili when answers depend on untranslated Swahili predicates.

## Machine-Checked Algebraic Mechanisms (`Weft104AdaptiveResidualCore.lean`)

1. **Mechanism M1 (Quotient fiber risk floor and `C_2` jump):** Merging `k` surface-divergent forms into one concept inflates squared probability mass (`c2_jump_pair_strict_pos`, `c2_jump_quad_strict_pos`).

   Uniform `k`-way fibers force conditional error `>= (k - 1) / k` (`1/2` on 2-way anagrams, `3/4` on 4-way cross-lingual quotes, `1` on out-of-vocabulary quotes without a span pointer, and `3/152` across the 228 training alignment groups).

2. **Mechanism M2 (2-hop non-commutative composition obstruction):** Passive role transposition (`T_passive = T_active^T`) does not commute with parent-graph traversal (`parent_and_passive_noncommutative`).

   Any residual-blind core maps distinct parent worlds to the same state before decoding (`output_only_core_state_collision`), capping every deterministic output-only decoder at `<= 1/2` on collided pairs (`output_only_decoder_pair_ceiling`), whereas reasoning-time residual integration recovers all `24/24` entity permutations (`reasoning_time_2hop_universal_recovery`).

3. **Mechanism M3 (4-chunk Split-Stream RoPE-GDN sign flip and FLOP crossovers):** Extending single-stream GatedDeltaNet conservation (`#105`) to a 4-chunk rotary scan, rotating positive ReLU keys in the numerator while keeping the normalizer unrotated drives the unit-gate state to `m_4 = -(k_0 + k_1)` (`split_rope_gdn_4chunk_universal_closed_form`).

   Constant `+1` values invert to `-1` on aligned queries, `-7/4 < 0` on `(3/5, 4/5)`, and arbitrarily large negative ratios across Pythagorean triples (`split_rope_gdn_4chunk_unbounded_negative_blowup`). Exact FLOP polynomials prove `L = 2` overhead and universal dominance above `L*(0) = 6`, `L*(1/5) = 7`, and `L*(1) = 10`.

4. **Mechanism M4 (Flat latent role collapse and paired seed power):** Symmetric bag pooling equates `(u, r, v)` with `(v, r, u)` (`flat_bag_classifier_role_swap_half_ceiling`), whereas directed 3-window bilinear scores are antisymmetric (`directed_edge_score_antisymmetric`).

   Power theorems `holm5_impossible_at_n5_alpha_005` and `holm_power_certified_at_n8_alpha_005` prove why `5` seeds cannot pass 5-way Holm-Bonferroni correction (`5/32 > 0.05`) while `8/8` wins at `8` seeds passes 5-way (`5/256 < 0.05`) and 6-way (`6/256 < 0.05`) correction.
