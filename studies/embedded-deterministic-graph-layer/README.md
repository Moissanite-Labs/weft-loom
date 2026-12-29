# A graph layer for noisy sequences

This experiment tests whether a sequence classifier can read noisy signs, follow an exact path and use its sign to interpret a second noisy signal. The code, proof project and per-seed predictions let researchers check where the gain comes from.

[Findings](FINDINGS.md) · [Architecture, controls and limits](HYBRID_DETERMINISTIC_GRAPH_LAYER_REPORT.md) · [Inference costs](pareto.csv)

## Reproduce the scores

Run from this directory. The reference environment uses Python 3.14.8 and the standard library. The scripts use `math.sumprod` and launch up to eight isolated workers. The primary run took about eight seconds here. Other machines and arithmetic libraries can change timing and the last bits of trained weights.

```sh
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B verify_exact_oracle.py
python3 -I -B stress.py
```

The first program retrains all 16 seeds, checks the saved tables byte for byte and prints [the primary replay](oracle_replay.txt). The second repeats the exploratory interventions after checking the original weight digests. Neither command changes the records.

```sh
python3 -I -B check_modes.py
```

This repeats both programs with isolation, with optimisation and with warnings promoted to errors. It requires exit code zero, empty standard error and identical standard output for each program across modes. It also parses every Python file for bare assertions. [Mode checks](mode_checks.json) records the flags and digests.

## Replay the proofs

The project pins Lean 4.37.1 and imports only `Init` in the proof module. It has no package dependencies. From this directory run

```sh
sh lean/check.sh
```

The script builds the module, rechecks it once in a fresh environment and inspects the dependencies of every named theorem. A successful kernel check can be silent. The script stops on a failed command. The [saved proof log](lean_replay.txt) includes all 45 declarations. Building locally creates a disposable cache under `lean/.lake`.

## Inspect the record

|File|What to check|
|---|---|
|[Registration](PREREGISTRATION.json)|Seeds, splits, hypotheses, failure rules and hashes of the four implementation files|
|[Primary data](results.json)|Scores, two separate test families, per-seed digests, prediction bits, confidence bins and budget totals|
|[Exploratory data](stress.json)|Results collected after the primary analysis, including a simpler successful classifier and valid decoys|
|[Task generator](data.py)|Byte records, continuous inputs and the separate labels used for fitting or scoring|
|[Sequence layers](sequence.py)|Attention, reverse derivatives, confidence calibration and ridge regression|
|[Graph program](graph.py)|Alias classes, modular distances, signed cycles and the potential check|
|[Predictors](arms.py)|The eight data paths and the allocation of inference work|
|[Proofs](lean/Highway.lean)|Exact statements and proofs, including the limits of the separation claims|

Within a suite, truth and predictions follow generator order. A one denotes the positive class. The CSV frontier flag compares hits, arithmetic and logical work within the same suite and panel. Only the eight comparisons marked primary decide the three gates.
