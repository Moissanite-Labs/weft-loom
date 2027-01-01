# Exact graph memory alongside two CUDA decoders

Can a frozen model answer questions about freshly named entities after a fact changes? The [measurements](RESULTS.md) separate the answer the system returns from the label the neural model prefers, including cases where the model has just read a correct proof.

**Status** is pilot. The study brief fixed eight decision rules before measurement. The fixture sizes, implementation and run order were not preregistered. Codex wrote the integration, ran the experiments and prepared the analysis with AI assistance.

Uncontrolled laptop. Board only, excluding CPU and RAM. Energy readings are not guaranteed to be consistent due to uncontrollable variables (thermal state, ambient temperature, fan curve, and dynamic power limits).

## Run the checks

From this folder, Python 3.12 or newer can check the graph, recompute scores and replay the recorded decisions without Torch, a GPU or a checkpoint.

```sh
sha256sum -c SHA256SUMS
python3 -I -B -m unittest discover -s tests
python3 -I -O -B -m unittest discover -s tests
python3 -I -B -W error -m unittest discover -s tests
python3 -I -B src/verify.py
```

For a fresh measurement, work in a copy because rerunning replaces results. The target is an RTX 3080 Laptop GPU with 8 GiB, SM 86, NVML, nvcc and the packages in `requirements.txt`. The launcher requires the host resource guard, 12 GiB available system memory and an idle GPU.

```sh
test -f "$HOME/hf-releases/Dory-2.0-4B-SphereMap-v4-LUT4/model.safetensors"
test -f "$HOME/.gemini/config/plugins/aletheia-research/scripts/host_resource_guard.py"
test -x "$HOME/.venvs/aletheia-gpu/bin/python3"
bash run.sh mixed
bash run.sh core
python3 -I -B src/corridor.py
python3 -I -B src/score.py
python3 -I -B src/pack.py
python3 -I -B src/verify.py
```

The external release supplies the tokenizer, read-only checkpoint, Python loader and CUDA sources. The loader verifies the published file digests. The native build uses a temporary directory. No neural weights ship here. Training the small core leaves its parameters in memory only.

## What runs

The input has typed facts, a start entity and a sequence of relations, or a consistency request. Ordinary text goes directly to Dory. The benchmark renders the same facts as text for the neural controls. It supplies structured fields to the router. A separate extractor would be needed for arbitrary documents.

`memory.py` indexes active clauses by endpoint, relation and sign. It retains the epoch for stale-write detection. Breadth-first search gives a shortest path. Layered composition returns one witness per reachable endpoint for one to six relations. Only a unique endpoint on a consistent graph can become a certified answer.

The verifier minimises witness length over opposite signs, conflicting functional values, mutually exclusive relations and cycles in a strict order. A batch becomes visible as one snapshot. From a consistent graph it checks new edges against that snapshot. From an inconsistent graph it recomputes the minimum after edits.

`engine.py` routes consistency checks, unseen identifiers and multi-hop requests. A low margin can also route a known one-hop request. The checkpoint compares positive logit counts with the open interval between 2^k and 5·2^k/4. Logits need not satisfy the balance hypotheses of the [interaction-order result](https://github.com/Moissanite-Labs/interp/pull/39). This signal is heuristic.

`dory.py` captures the published scalar and eight-token graphs once. Prefill reverses the byte permutation for one projection at a time. Each new prompt starts with a fresh cache. An eight-step comparison against the release reference checks every logit byte and hashes all four cache stores before timing.

`core.py` uses the same router and solver. Its first graph runs two passes. A pinned flag selects the suffix at a 0.25 margin. The hybrid enforces four passes on hard chains and five on swap networks. The standalone four- and five-pass controls use the same trained parameters.

## Reading the evidence


- `results/workload.json` records the fixed seed 819603, task sequence, labels and random dispatch schedule. Each rewire uses a different seed and retains directed in-degree and out-degree. Renaming also remaps options and edits.

- `results/training.json` records split and parameter digests. Training uses seed 11, histories from 1011, ordinary evaluation from 73611 and swaps from 74011.

- `results/scorecard.json` contains all metrics and decisions. Each arm has per-query records and a separate NVML trace. Bulk records use gzip under `results/raw/`. Fresh JSON takes precedence during replay. `src/score.py` repeats the trapezoidal integration with interpolation at the window boundaries.

- `results/alphabet.json` records all seventeen predicates per table. `serial.json`, `rank.json`, `walsh.json`, `refresh.json` and `corridor.json` cover the arithmetic and edit checks.

The experiment follows the [graph-conditioned inference proposal](https://github.com/Moissanite-Labs/weft-loom/issues/61), [split-stream study](https://github.com/Moissanite-Labs/weft-loom/pull/66), [embedded graph study](https://github.com/Moissanite-Labs/weft-loom/pull/68) and [sequence transfer study](https://github.com/Moissanite-Labs/weft-loom/pull/73).

The [M1 Max follow-ups](M1_MAX_CONVERGENCE_DIRECTIVE.md) specify the next comparisons.
