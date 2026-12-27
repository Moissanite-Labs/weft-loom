# Extract and evaluate a bank after the pause

The commands start from native activation traces. They run on CPU and never fetch a checkpoint. The demonstration supplies the same files from a small model. For a real checkpoint the integration point is the native forward pass at its additive readout and attention call. No checkpoint adapter or measured model result is assumed.

## Run the whole file path first

From the deliverable directory, use Python 3.10 or newer with NumPy. The default below selects the interpreter used for this run. Point PYTHON at another environment if needed. Use a fresh output directory. Writers refuse to overwrite existing NPZ files.

```bash
set -euo pipefail
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 PYTHONDONTWRITEBYTECODE=1
export OPENBLAS_NUM_THREADS=2 MKL_NUM_THREADS=2
export PYTHON="${PYTHON:-python3}"
run=$(mktemp -d "$PWD/postpause.XXXXXXXX")
"$PYTHON" pipeline.py demo "$run/example" > "$run/example.json"
"$PYTHON" pipeline.py audit "$run/example/bank.npz" "$run/example/test.npz" \
  --span 8 --hot 8 --rank 8 --block 32 --exact > "$run/rational.json"
"$PYTHON" -c 'import json,sys; print(json.load(open(sys.argv[1]))["kv"]["rational"])' "$run/rational.json"
```

The example has three tasks and four owners. Expect 2,256 checked KV rows and a true rational pass. The example bank contains linear readouts. Keep trace files local. Even when prompt text is absent, activation arrays can disclose input content.

## Capture a checkpoint

Pin the model revision, tokenizer, numerical format, runtime, site, visit order and unit numbering. Put a digest of the immutable configuration in `revision`. Separate tasks with integer IDs starting at one. Assign entire prompts to donor or held-out sets before any rank choice. Reserve a further untouched test for decisions made from the first audit.

Record unmodified post-selection gates, without new normalisation. Use the contribution to the common residual width after each unit's output linear and before mixing. Remove any once-only bias from the reference sum and carry it in the backbone. Compare against an independently recorded sum in the same precision. Keep the native low-precision discrepancy as a separate measurement.

Use this call inside the native runner after copying a small trace to host arrays. The arguments are arrays from one instrumented site. Each row belongs to one selected token. The token vector for hashing is its parent prompt before generation. Pad unused top-k slots with a valid index and zero gate. Repeated indices are summed.

```python
from native import record, routed, heads

def export_moe(path, family, revision, site, prompts, tasks, expert_ids,
               post_topk_gates, expert_outputs, unit_count, reference_sum, **extra):
    inputs = routed(expert_ids, post_topk_gates, expert_outputs, unit_count)
    record(path, family=family, revision=revision, site=site, tokens=prompts,
           tasks=tasks, bank_input=inputs, dense=reference_sum, **extra)

def export_heads(path, family, revision, site, prompts, tasks, premerge_heads,
                 out_weight, reference_without_bias, **extra):
    inputs = heads(premerge_heads, out_weight)
    record(path, family=family, revision=revision, site=site, tokens=prompts,
           tasks=tasks, bank_input=inputs, dense=reference_without_bias, **extra)
```

| Input | Shape and interpretation |
|---|---|
| expert_ids, post_topk_gates | N by K, aligned with K dispatched slots |
| expert_outputs | N by K by D, before the recorded gate |
| premerge_heads, out_weight | N by U by head width, and D by concatenated width |
| reference sum | N by D, from the native reduction |
| optional weights | U by hidden width by D, linear readouts in input-first order |
| optional signals | S by lanes, signed integers from one ordered sequence at fixed scale |
| optional keys, values | L by T by d, one compatible KV head across executed visits |
| optional queries | L by d, one corresponding final query per visit |

Supply extra arrays as keywords, for example `keys=k, values=v, queries=q, signals=z`. Use equal K and V widths. Supply all three attention arrays together. Scale the recorded query by the actual logit scale times the square root of d. Include native positional transforms and normalization. Use only positions allowed by the final query. Require ordinary dot-product softmax with no remaining bias or clipping.

For each attention site verify native output parity against `engine.attention` before fitting. Split mixed attention types and windows. Keep cache owners distinct from consumers. Repeat the audit per query head, while charging shared KV once. Do not combine incompatible depth groups or average away a failing head. The extractor accepts separate attention and expert sites with distinct manifests.

For a dense unit that always fires, the default rule keeps it shared. To study genuinely sparse channels, partition the final linear by input channels and emit their actual contributions with the real zero pattern. Never invent top-k gates for a dense layer. With very large banks collect small shards. The current extractor materialises N by U by D in float64. Budget at least 8NUD bytes plus working arrays.

### Select the native path

| Family tag | Treatment |
|---|---|
| qwen4 | For Qwen4-35B-A3B capture selected experts after dispatch, retaining shared experts, PLE, router bias and any separate recurrence. Keep scan state exact. Audit only compatible softmax heads. Track live nonzeros, padded slots and resident bytes separately. |
| dory | Give every repeated visit a distinct index. Preserve the deployed loop schedule, output weights and KV precision as the baseline. First share only within a loop. Test cross-loop anchors separately with ordered rollback of every visit. |
| nemotron-decision | The local Nemotron 3.5 Decision 8B baseline scores options bidirectionally. Capture heads or additive channels on the full masked input. Omit causal KV arrays. Compare native option scores and argmax with exactly the same visible evidence. |
| gemma4 | Preserve native shared KV ownership, local windows, media paths and tied readouts. Charge each existing cache once. Exclude incompatible score transforms. |
| glimmer | Use the same tensor contract on a host that fits the chosen Glimmer 1.5 checkpoint. Keep modality-specific gates separate. Check the actual attention and expert layouts before grouping. |

A different Nemotron variant needs its own inspected execution path. This recipe does not treat its name as evidence that KV is causal. The five tags describe trace contracts. The kit has no bundled model weights, vendor runtime hooks or automatic architecture discovery.

## Fit once and audit a frozen bank

Store each site in its own directory with `donor.npz` and `test.npz`. The shell function below takes the directory, group span, hot rows, KV rank and then one positive readout rank per owner starting with the core. Choose ranks from donor data. The values shown are trial settings for two domains. Set a rank no larger than the available feature dimension and keep more than the hot count in each prefix.

```bash
run_bank_site() {
  local site="$1" span="$2" hot="$3" rank="$4"
  shift 4
  "$PYTHON" pipeline.py fit "$site/donor.npz" "$site/bank.npz" \
    --ranks "$@" > "$site/fit.json"
  "$PYTHON" pipeline.py audit "$site/bank.npz" "$site/test.npz" \
    --span "$span" --hot "$hot" --rank "$rank" --block 32 > "$site/audit.json"
}
run_bank_site "$run/qwen4" 4 16 32 64 16 16
run_bank_site "$run/dory" 2 16 32 64 16 16
run_bank_site "$run/nemotron-decision" 1 1 1 64 16 16
```

The last call ignores KV options for a shard without KV. The audit rejects prompt overlap, a changed site or revision, malformed gates, and a mismatched dense sum. It excludes unseen routes from sparse error metrics and counts the required dense replays. A known unit used in a new domain contributes to the measured omission error.

For a small causal shard rerun with `--exact`. Rational reconstruction costs roughly L times T times d times rank per side. The pass applies to logged queries and stored binary inputs only. For long contexts start with a short shard, then use the floating audit on larger shards. Label any unaudited rows explicitly.

```bash
"$PYTHON" pipeline.py audit "$run/qwen4/bank.npz" "$run/qwen4/test.npz" \
  --span 4 --hot 16 --rank 32 --block 32 --exact > "$run/qwen4/exact.json"
```

## Mount a readout and handle a swap

When weights were exported, the bank contains a basis and packed coefficients per owner. The host supplies the original pre-readout features only for requested units and rows. Pin the digest from the reviewed fit report. Without weights, use the bank for analysis and replay, then pack the original readouts with `CartridgeExtractor.pack_linear` in a separate local build.

```python
from native import ReadoutBank
from engine import CoherenceRouter

def mount(bank_path, digest, domain):
    return ReadoutBank(bank_path, [domain], expected=digest)

def run_site(view, gates, original_features, bias):
    return view.apply(gates, original_features) + bias

def advance(session, probe, proposed, run, verify, check):
    return session.step(probe, proposed, run=run, verify=verify, check=check)
```

Initialise one `CoherenceRouter(reference, active_domain)` per stream. In `run(domain, extra)` use a private view, perform zero or one additional visit and return the result plus its trace. In `verify()` restore the last committed state and run the deterministic reference or task solver. It returns the replacement and its trace. The independent `check(result)` decides acceptance.

For every speculative call stage KV, recurrent state, positions, stream-to-batch mapping and the selected bank together. Commit only after acceptance. Replay the prefix if a switch changes previous states. Recompute the anchor before crossing a chunk boundary. If the checker fails twice, abstain. Do not leave a dense shadow cache out of memory accounting.

## Evaluate paired native outputs

Run dense, core, selected, wrong-domain, full bank, sharing only, rank only, joint, and joint with routing on the same prompts. Hold prompts, decoding constraints and token budgets fixed. For a scorer use identical candidate ordering. Record cold and warm timing separately. Include prefill, transfers, refits, swaps, retries and verifier cost in the reported end-to-end timing.

Write one JSON line per arm and prompt with the fields below. Use the task's checker for pass. Use a canonical answer or its digest. Record actual peak KV bytes, including fallback history. For a scorer without persistent cache use zero. The scorer requires exactly paired IDs and counts a loop hitting its limit separately.

```json
{"arm":"dense","id":"example-01","task":"option","answer":"A","pass":true,"fallback":false,"looped_out":false,"ms":10.0,"kv_bytes":0}
```

```bash
"$PYTHON" score.py "$run/native.jsonl" > "$run/paired.json"
```

Report wins and losses per task. The two-sided sign test assumes independent paired samples and has no multiple-testing correction. Check prompt-family dependence before interpreting it.

Separate exact answer agreement from semantic correctness. Reject any claimed 4× to 16× regime that fails either error threshold, the byte count, the task-specific quality target or causal replay. Keep the original checkpoint available for rollback.

