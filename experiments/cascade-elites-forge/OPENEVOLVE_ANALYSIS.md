# What OpenEvolve keeps after a failed check

OpenEvolve searches for better programs. Its cascade can stop work on a weak program and still return its partial score. For an engineer admitting only verified results, the crucial distinction is whether the evaluator stopped or the candidate passed every required check.

## Evidence

The [source revision](https://github.com/algorithmicsuperintelligence/openevolve/tree/e289fc8a1e640f922fabd5eb58dfa2fce76ebeb1) is `e289fc8a` on 27 December 2026. The shallow checkout has 685 paths, including 64 in the package, 191 in tests and 373 in examples. The static review scanned all branches, parsed 393 Python files on main and traced search and evaluation without running upstream code.

The [inventory](results/upstream.json) records all three branch tips and all 62 open pull requests at 23:55 UTC. Four were drafts and 47 changed package files. Each proposed revision matched its fetched head. The count includes separate proposals on the same topic. File and line references below use the pinned package unless the path starts with `examples/` or `tests/`.

| Other tip | Change relative to its parent | Consequence |
| --- | --- | --- |
| [05ad0995](https://github.com/algorithmicsuperintelligence/openevolve/commit/05ad099570c45167d35fd9f19bf04516e081a9df) | Sorts program identifiers before sampling for diversity and adds ten test scripts. | Sorting stabilises a sample only if the identifiers are stable across runs. |
| [1b3968a6](https://github.com/algorithmicsuperintelligence/openevolve/commit/1b3968a6a8bb5a3f3d32c4440a315804dba8c872) | Reverts labels in the architecture image. | The tip changes no executable files. |

## How a program wins a cell

MAP-Elites groups candidates by what they do and keeps a winner in each group. In this implementation a program can lose its cell contest and still enter the island population. The island grid, the population, the global list of elites and the best program each have different jobs.

| Decision | Behaviour on main | Evidence |
| --- | --- | --- |
| Capacity | Five islands share a limit of 1,000 programs. The elite list holds 100. The default grid starts with ten bins on each of two axes. Scalar bin counts can grow with the archive size. | `config.py` 436–471, `database.py` 365–398 |
| Coordinates | An evaluator metric overrides a built-in feature. Otherwise complexity uses code length. Features use running minima and maxima. A constant feature maps to 0.5. Multiply by the bin count, truncate and clamp. | `database.py` 1287–1408, 2751–2817 |
| Diversity | Compare against up to 20 references. Distance is 0.1 times the length gap plus 10 times the line count gap plus 0.5 times the number of characters unique to one alphabet. Average over unequal references and cache. Large pools use a random start and then add the farthest remaining program by minimum distance. | `database.py` 2614–2722 |
| Fitness | Prefer a numeric `combined_score`, converted to floating point. Otherwise average numeric metrics excluding features, with a fallback to all numeric metrics. Valid finite results outrank failures, including when valid scores are negative. | `utils/metrics_utils.py` 98–164, `database.py` 1453–1496 |
| Admission | The default rule fills an empty cell or replaces a weaker occupant. A displaced owner leaves that island. The global archive fills free places and can replace its worst member. At the population cap, nonowners go first, then eligible cell owners. | [Insertion](https://github.com/algorithmicsuperintelligence/openevolve/blob/e289fc8a1e640f922fabd5eb58dfa2fce76ebeb1/openevolve/database.py#L629-L738), `database.py` 1535–1573, 2250–2298 |

Moving ranges can change the cell for an unchanged feature. With ten bins and a range of 0 to 10, a value of 8 lands in bin 8. Once the maximum reaches 20 it lands in bin 4. Insertion updates the new key without moving all prior owners. Fixed widths let a replay compare like with like.

## How the next parent gets picked

In the parallel island sampler, the default draw is 20% uniform from the island, 70% from the elite archive and 10% by island fitness. Archive sampling prefers the island, then allows any archived program. Fitness weights have a floor of 0.001, so a population of purely negative scores loses selection pressure in that draw. See `database.py` 786–865, 1863–1919 and 1951–1988.

The separate 0.1 elite ratio sets the number of high scorers to show as examples. The sampler tries the island champion, other top programs, nearby cells within two bins per axis and random fillers. The worker also sorts programs by fitness for its history section. A label such as “previous attempts” therefore need not describe chronological history. See `database.py` 2055–2160 and `process_parallel.py` 508–562.

Every 50 generations on the leading island, [migration](https://github.com/algorithmicsuperintelligence/openevolve/blob/e289fc8a1e640f922fabd5eb58dfa2fce76ebeb1/openevolve/database.py#L2318-L2439) runs both ways around a ring. Each nonempty source pool sends its top 10% rounded down, with a minimum of one. Copies cannot migrate again. The destination skips identical code and checks novelty locally.

The optional novelty screen compares the candidate with its closest island neighbour above a cosine similarity threshold. A judge can decide whether the difference matters. A failed screen call defers the check to insertion. A worker that already checked successfully marks the result to avoid duplicate work. See `process_parallel.py` 410–459 and `database.py` 284–327, 612–627.

| Optional mechanism | Search effect | Evidence |
| --- | --- | --- |
| Epsilon lexicase | Shuffle test cases. Keep errors within a margin of the best. Use a fixed margin or the median absolute deviation among survivors. Skip cases with no usable data. Pick among survivors. Integer cases can trigger rational comparisons. | `lexicase.py` 77–130 |
| Population hooks | Read snapshots to override admission, eviction, sampling, replacement and migration. A Pareto sampler selects examples along a quality versus cost trade-off. The list is rebuilt from surviving island members. | `population.py` 14–122 |
| Island policy | A selector sees pending work, island sizes, best and mean scores, diversity and generation. Individual islands can start with different programs and instructions. | `process_parallel.py` 1108–1135, `config.py` 288, 440–442 |
| Coevolution | Two populations alternate. Freeze recent distinct opposing champions, rescore retained programs against them and commit each completed phase. A new opponent set changes the objective. | `coevolution.py` 88–123, 210–305 |

## What stops an evaluation

The [cascade](https://github.com/algorithmicsuperintelligence/openevolve/blob/e289fc8a1e640f922fabd5eb58dfa2fce76ebeb1/openevolve/evaluator.py#L913-L1063) calls the direct evaluator when the first stage is absent. Default thresholds of 0.5 and 0.75 control progression. The third value, 0.9, has no fourth stage to trigger. A missing next function or a low score returns the current result.

A stage can overwrite numeric metrics and artifact names from an earlier stage. Later errors have explicit failure markers so a good early score cannot mask a crash. Missing a threshold alone creates no such marker. For example, a first score of 0.49 can reach the database without a second score. See `evaluator.py` 826–901, 1259–1319 and `process_parallel.py` 1384–1409.

The examples define stage one 17 times, stage two 16 times and stage three once. The [blur benchmark](https://github.com/algorithmicsuperintelligence/openevolve/blob/e289fc8a1e640f922fabd5eb58dfa2fce76ebeb1/examples/background_blur/evaluator.py#L181-L325) checks two frames, checks the worst frame and region across the sequence, then times both implementations and checks the timed output again.

A worker process and an evaluation process serve different purposes. The default evaluator replaces its thread pool after a timeout. Work already running in a thread can continue. Optional process isolation can end a stalled evaluation and monitor memory used by descendants. Successful replies allow reuse. A crash or memory failure on a reused process can trigger a fresh attempt within the remaining time.

The outer deadline includes queue time. Cancelling a pending result cannot stop a worker already running. Neither mode restricts access to files or the network. See `config.py` 512–562, `evaluator.py` 232–259, `evaluation_process.py` 98–131, 302–405 and `process_parallel.py` 1187–1222, 1329–1341.

## What changes the next proposal

| Step | Information carried forward | Evidence |
| --- | --- | --- |
| Choose a change | A seeded draw per iteration can mix whole rewrites into the default patch mode. Weighted generator choice also gets an iteration seed. | `process_parallel.py` 171–187, `llm/ensemble.py` 164–190 |
| Apply it | Match each search block in sequence, first exactly, then ignoring trailing whitespace. Apply the first match. Zero changes fail. Partial matches can proceed with a warning. Optional region enforcement restores protected text. | `utils/code_utils.py` 96–152, 444–460, `process_parallel.py` 602–715 |
| Collect evidence | Timeouts, tracebacks and evaluator output travel separately from scores. A packing evaluator records the first overlap or boundary violation. Optional judging can blend 70% measured score and 30% judge average after a successful evaluation. | `evaluator.py` 617–737, `examples/circle_packing_with_artifacts/evaluator.py` 409–488 |
| Reuse evidence | Small artifacts live in the program record. Larger ones go to disk above 32 KiB by default. The snapshot puts the parent first under a 100-program limit. The prompt filters text and truncates each decoded item to 20,480 characters by default. | `database.py` 2950–3000, `process_parallel.py` 1069–1106, `prompt/sampler.py` 707–779 |

A rejected proposal may appear in the trace without ever becoming a parent. Even a successful migrant copies metrics but leaves the stored feedback behind. Directly routing a failure to the next mutation on that island avoids relying on the failed child winning a future draw.

## What survives a restart

The controller limits pending work, processes available results and replenishes island queues. It checks the target, a configurable plateau and a token budget. Outstanding work can take usage past the budget while the queue drains. See `process_parallel.py` 1190–1326, 1513–1595 and 1664–1701.

Checkpoints include individual programs, grids, populations, best identifiers, feature ranges, generation counters, token counts and optional lexicase random state. Ordinary parent draws use a separate global random stream. Its position and the completion order of pending work are absent from the checkpoint. A seed alone cannot recover both. See `database.py` 422–427, 989–1044 and `controller.py` 624–691.

The tracer appends line records, while the two whole-file formats write on close. Coevolution hashes the run identity and replaces its phase file atomically. These features leave room for an ordered chain linking each proposal to the previous result. See `evolution_trace.py` 332–406 and `coevolution.py` 56–86, 161–208.

## Open proposals that affect these decisions

The [open queue](https://github.com/algorithmicsuperintelligence/openevolve/pulls) describes proposed work. Some topics already have independent implementations on main. The inventory records the revision and patch scope for every entry.

| Proposals | Finding from the changes |
| --- | --- |
| [709](https://github.com/algorithmicsuperintelligence/openevolve/pull/709), 716 | Transfer both kinds of feedback on migration and preserve names for large items. |
| [586](https://github.com/algorithmicsuperintelligence/openevolve/pull/586), 587, 720, 585 | Address content hashes and atomic checkpoint publication, the actual stop iteration, earlier traces on resume and string round trips. |
| [476](https://github.com/algorithmicsuperintelligence/openevolve/pull/476) | A redacted manifest hashes the seed and evaluator. Linking consecutive results requires an additional step. |
| [480](https://github.com/algorithmicsuperintelligence/openevolve/pull/480), 443, 393 | Remember measured behaviours after eviction, prune previously tried edits, send failures to a repair loop or score prompts by their offspring. Count repair attempts against the same budget. |
| [416](https://github.com/algorithmicsuperintelligence/openevolve/pull/416), 458, 672 | Explore distance based competition, ordered vectors of scores and full edit distance. Ordering vectors lexicographically can discard useful trade-offs. |
| 418, 419, 430, 718, 719 | Separate stalled work, cancellation, worker recovery, manual deadlines and reuse of an event loop. |
| 456, 459, 641, 675, 687 | Main already has island examples, early novelty screening, a regression split, finite feature statistics and failure ordering. Open status alone gives a misleading account of these features. |

## Which guarantees belong in CascadeElites

The [paired example](https://github.com/algorithmicsuperintelligence/openevolve/blob/e289fc8a1e640f922fabd5eb58dfa2fce76ebeb1/examples/lexicase_parent_selection/paired_experiment.py#L260-L329) measures holdout error after search. Its tests change that data and check that search stays fixed. Each task must define its own split and matched control.

The package has no general release rule requiring paired wins against controls. CascadeElites runs the same seeds against random draws and a single chain, then counts the label swaps that would give at least as large a gain. This check governs the claim across runs. A candidate still has to pass its own four checks. See `tests/test_lexicase_example_holdout.py` 228–262.

| Risk | Design decision |
| --- | --- |
| A score survives partial evaluation | Require four explicit verdicts before admission. An early filter preserves the acceptance set only if passing it is necessary. A convenient proxy alone cannot establish necessity. |
| Floating point hides a tie | Compare integers or rational values, then use features and the genome for a stable order. Keep the proof of the search rules separate from the certificate for a particular candidate. Upstream has no mandatory proof check without axioms. |
| A better cell owner hides a trade-off | Use fixed bin widths and keep a separate global Pareto set. Copy the best entry and its evidence one step around a directed ring from a snapshot. |
| Repeated validation rewards overfitting | Treat a split that influences admission as validation. Assess the frozen winner on untouched data. Compare paired seeds under a common budget and report losses as well as wins. |
| A changed file looks like a replay | Link ordered events with SHA-256, retain random state and compare the checkpoint digest with a copy kept separately. Anyone who can replace both the data and its trusted digest can rewrite the record. |
