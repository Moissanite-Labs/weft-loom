# Preregistration: exact amounts in repair, trained at a fixed cap

Status: registered when this file is merged to the default branch, and the merge commit fixes the text. Edits made in answer to review before the merge are part of review.

No model has been trained, and the registered model has not been sampled on the paid service. A local quantised copy of the model was sampled once, for free, on pilot evaluation seeds only (see "What the local model did"). A paid run starts only after the owner approves that run. That was the state when the plan was written. One pilot then ran on the paid service on 2026-11-22: see the last revision note.

Every number or setting marked (choice) is a decision made while drafting. Every number marked (measurement) was counted from real files by a script in this folder. Every number marked (arithmetic) follows from stated inputs.
A statement marked (expected) is a belief that no script here checks.

## Question

When a model must repair a rejected answer to a rational difference-constraint puzzle, and it may answer only with the repaired assignment under one small token cap, does training on feedback that gives the exact amount of each violation let it repair more often than training on feedback that names only the violated constraints?

## Why this run

The finished experiment tested the same idea without training and did not support it. Its main confound was that one model escaped into long open reasoning, which the other arms could not use equally.

Here every arm answers under the same cap with answer text only. The prompt of every arm ends with the model's turn already opened for an answer, so no arm can spend its cap on a thinking block. Training gives each arm the chance to learn to use its own feedback.

## Model and training

- Model: thinkingmachines/Inkling-2-Mini on the Tinker service, LoRA only.
- LoRA rank 8 (choice). The train_mlp, train_attn and train_unembed switches all on (choice, the library default).
- One epoch of plain cross-entropy on the target, loss on the target tokens only. Batch 32 (choice), so 64 steps per adapter (arithmetic from 2048 examples).
- AdamW, learning rate 1e-3 (choice, taken from an earlier smoke script and not tuned).
- Two training seeds (choice). Each trains its own three adapters, one per trained text.
- Chat layout: role and end markers are special tokens, not text. Prompts and targets are built by codec.py and checked id for id against the tml_renderers Inkling2 renderer (measurement, tests/test_layout_real.py). Every prompt ends with the forced opening, the model role marker followed by the text content marker, which carries no loss. The target is the reply followed by the end marker.
- The renderer has no form of its completion prompt that ends with the opening. The offline check therefore compares the prompt with the renderer's completion prompt plus the two opening ids, and compares the prompt and target together with the renderer's own SFT ids of the whole turn.
- System line: `Thinking effort level: 0`, the text the renderer writes for effort 0.0 (choice). The model card says minimum effort does not fully disable reasoning, and none of the four switches tried locally turned it off (see "What the local model did"). The forced opening below is the control.
- Sampling: greedy, temperature 0.0, one sample per episode (choice).
- Stop tokens: both end_message and content_model_end_sampling (choice). The renderer's own stop is content_model_end_sampling alone. Stopping on end_message as well ends the reply at the end of the model's message.

## Texts

All texts follow the same puzzle, the same failed attempt and the same first message. They differ in what follows the failed attempt.

- A: the verdict only.
- B: the verdict and the violated constraints with their places.
- C: B plus an exact amount for each listed constraint, under one neutral label with no sentence that defines its sign. For example `(s +1/2)`.
- E: the same format as C, with the amounts of another puzzle that has the same number of violations. Only the pairing with the truth is broken, so E looks like C: every amount is positive and of similar size (mean 1.466 against 1.412 in the training set, about 4 percent apart, measurement).
- N: the amounts of C with the sign flipped, written `(s -1/2)`.

Adapters are trained on A, B and C only. E and N are test-time controls. Only violated constraints are listed, so every true amount is positive: the text C shows "+" in all 2048 training episodes and N is C with "+" changed to "-" in all of them (measurement, a test checks it). An adapter trained on N would only relabel C, so N is not trained.

The sign and value controls are done by showing the C adapter the texts E, N and B on the same episodes (paired), which is the only place where the amount can be wrong while the adapter has learned to rely on it.

## Training target

One canonical repair is the target in every arm, so the arms differ only in what they can see. It is built from the failed attempt and the exact checker, never from the planted point unless nothing else works:

1. A variable that every violated constraint names, moved the right way by the largest true excess, if the checker accepts it. A variable named first in every violated constraint comes before one named second, then the lower index. So a text that lists `x1 - x3` has the target lower x1.
2. Else the passing one- or two-variable move of smallest total size, each step being one of the true excesses. A step lowers the first-named variable of a violated constraint by its excess, or raises the second-named one by it. Moves are tried by total size, then fewer variables, then by their (variable, step) pairs in increasing order: lower variable index first, then the more negative step.
Pairs never move one variable twice. The first passing move in that order is the target (choice, the tie-break).
3. Else the planted solution.

In the training set the rules give 1450, 491 and 107 of 2048 targets (71 percent, 24 percent and 5 percent, measurement).

Rule 2 has a tie in its first place, another passing move of the same total size that gives a different repaired answer, in 159 of the 491 training episodes where it fires, 90 of 259 in the first held-out set and 73 of 244 in the second (measurement, checks/rule2_ties.py). The split and the means come from checks/targets.py.
The order above decides these, and a different order would give a different target in those episodes. The order uses only the roles of the violated constraints, which every text shows, so it gives no arm information that another arm lacks. The planted point alone, which an earlier draft used, equals a repair that C can reproduce in only 557 of 2048 episodes (a reviewer's count).

## Mechanism and what it predicts

The cheap rule for C is: move the variable shared by all violated constraints by the largest amount. It is exact when one variable was moved (440 of 440 episodes in the first held-out set, measurement).

It is partial when two were moved: it applies and passes in 251 of 560 episodes of the first held-out set, a small search finds the repair in 259 more, and 50 need the planted point. A rule of one subtraction per violated constraint passes only 476 of 1000 episodes there, so it is not the mechanism (measurement, checks/targets.py).

From B the same excess is two subtractions away (the attempt's values give x_u - x_w - c), so B asks for a little more arithmetic, not a full recomputation. The gap between C and B may therefore be small. This is a prediction, not a result.

## Arms of the test and predictions

The predicted order for adapters on their own text is C above B and B above A (prediction). For the C adapter shown other texts on the same episodes: C text above E text, C text above N text, C text above B text (prediction). N is expected to hurt most if the adapter uses the sign. If it uses the size only, N will match C, and the report says that.
These three comparisons are interpretive readings. They are not part of the decision rule below and cannot change its verdict.

### Chance floor on text E

An adapter that applies the largest-excess rule mechanically to the amounts text E shows still passes some episodes, because an overshoot often stays inside the constraints' slack. On the first held-out set (1000 episodes, exact enumeration, checks/e_floor.py):

| Rule applied to | Mechanical (first variable in order) | With the checker's look-ahead (first variable that passes) |
|---|---|---|
| E's amounts | 207 of 1000 | 264 of 1000 |
| the true amounts (text C) | 574 of 1000 | 691 of 1000 |

E's amounts equal the true amounts, in order, in 53 episodes, as a multiset in 58 and in their largest in 95. Of 1864 single amounts, 190 match. By number of violations the mechanical rule on E passes 116 of 420 (one violation), 71 of 362 (two), 19 of 166 (three), 1 of 39 (four), 0 of 13 (five or six).

So a C adapter that reads the values and applies the rule, but is shown the wrong values, should score near 21 to 26 percent on E, and one that does not apply the rule at all should score below that. A score on E between zero and about 26 percent does not show that the adapter ignores the values. The floor is exact for the first held-out set only. For the second it is not computed.

## Sizes and seeds

| Item | Value | Kind |
|---|---|---|
| Training episodes per adapter | 2048, half tier S and half tier M | choice |
| Training seeds | 300000 to 301023 (S) and 350000 to 351023 (M) | choice |
| First held-out set | 500 S and 500 M, seeds 400000 to 400499 and 450000 to 450499 | choice |
| Second held-out set | 500 S and 500 M, seeds 500000 to 500499 and 550000 to 550499 | choice |
| Pilot training | 256 examples in text C only, 128 S and 128 M, seeds 302000 to 302127 and 352000 to 352127 | choice |
| Pilot evaluation | 50 S and 50 M from training-range seeds 310000 to 310049 and 360000 to 360049 | choice |

All sets are disjoint from the registered ranges 100000 to 100099 and 200000 to 200099 of the earlier experiment, and the episode builder refuses any seed outside the range of its kind and tier. The pilot's training seeds lie above the first 1024 seeds of each tier that the full run trains on, so the pilot shares no episode with the full run (a test checks it).

Disjoint seeds can still generate the same puzzle, so the sets were also checked by content (measurement, `checks/split_overlap.py`, output in `data/split-overlap.txt`, test in `tests/test_split_overlap.py`).

Every episode of the five sets was built from its seed with the episode builder: training 2048, first held-out 1000, second held-out 1000, pilot training 256, pilot evaluation 100. Two forms were compared, both the exact text a model is shown. The puzzle form is the first message, with every constraint. The episode form adds the failed attempt and the canonical repair.

The count of repeated episodes inside each set is 0 at both levels, and the count of forms shared by any two sets is 0 at both levels. So 0 of the 1000 episodes of the first held-out set and 0 of the 1000 of the second have a training puzzle. A test fails if a training puzzle equals a held-out puzzle.

Had any been found, the seeds would stay as registered, and this plan would also report the primary comparison with those episodes left out. Nothing was found, so no such analysis is added.

The same episodes are used in every comparison, so comparisons are paired. The text E draws its amounts from decoy puzzles at seeds 700000 and up, outside every range above.

## Compute cap

Every reply is capped at 96 tokens (choice) and every comparison uses the same cap.

The forced opening is in the prompt and the end marker is not counted. The cap counts answer tokens only, for every arm alike, and a call asks the service for at most 97 tokens.

A reply must be the answer only, one line per variable, with decimals and fractions read as exact rationals, and an optional leading plus sign is allowed. A reply that breaks the format is counted as its own outcome and is not a failed repair.
A reply that had to be cut at the cap is counted as a format break even if the cut text still parses, because the cut can land inside the last number and leave a different but valid value (it is stored with a cut flag, and the cut replies are counted).

## The forced opening and the thinking block

Every prompt that is sampled from ends with the model's turn opened for an answer: the model role marker followed by the text content marker (choice). This holds for every adapter, every text, the untrained baseline and the pilot.

The plan does not rely on training to make an adapter answer directly, and an adapter that sometimes opens a thinking block cannot lose replies to the cap for that reason.

A reply that opens a block of its own, shown by any marker id or other special id of the tokenizer before the end marker, such as a thinking marker, is written into the stored text as `<|name|>`, so it breaks the reply grammar. The pilot counts such replies.

The layout's own markers are counted by name, and any other special id by the tokenizer's own test (`is_special_token`, checked in tests/test_layout_real.py for content_xml, content_invoke_tool_json, message_tool, endoftext and content_tool_error).

### What the local model did

These are exploratory measurements, made for free on 2026-11-21 and 2026-11-22 (UTC) with a local quantised copy of the model (a Q8_0 file and llama.cpp tag b12613, both taken from the local setup notes, which are not committed), which is not the model the service runs. The logs, request scripts and the script that prints the numbers below are committed in `local-baseline/` (`logs/`, `facts.py`, `facts.txt`, `summary.json`, `results.jsonl`).

Paths of the local machine are removed from the committed copies.

They use the pilot evaluation seeds only (tier S 310000 to 310049, tier M 360000 to 360049), one greedy run, and a text layout built locally that gave the same token ids as codec.py on 15 prompts (`logs/baseline-stdout.txt`).

In the calls that left the opening to the model, it opened a thinking block every time: the 60 free-reasoning calls each had at least 531 thinking tokens (`facts.txt`), and the 7 calls of the two smoke runs each returned reasoning text (`logs/smoke.out`, `logs/smoke2.out`). That is 67 calls.

None of the four switches tried turned the thinking block off: the server's reasoning flag, reasoning_effort none in the request, the same as a template argument, and enable_thinking false. In 5 tries at a cap of 96 tokens on a puzzle-shaped request (those four and the default) the model never reached an answer. Five tries are too few to say how often it would.

A one-line arithmetic question did reach its answer in 82 tokens. With a cap of 1500 tokens it wrote 569 tokens and answered one test puzzle correctly (`facts.txt`, `logs/smoke.out`, `logs/smoke2.out`).

With the answer block forced and a cap of 96 tokens, passed out of 50 per cell:

| Text | Passed, tier S | Passed, tier M | Format breaks, S and M | Cut by the cap, S and M |
|---|---|---|---|---|
| A | 10 | 0 | 1, 0 | 0, 0 |
| B | 19 | 9 | 1, 0 | 0, 1 |
| C | 19 | 9 | 1, 2 | 0, 0 |
| E | 19 | 13 | 1, 1 | 0, 0 |
| N | 21 | 7 | 1, 1 | 0, 0 |

The format breaks are counted without the cut replies. Under the plan's rule a cut reply is a format break too.

Paired over the 100 episodes, text C against text B: only C passed 4, only B passed 4, both passed 24 and neither passed 68.

Free reasoning is a different compute budget, so it is a reference line only and is never compared with the capped arms. With up to 2000 tokens on texts B and C, on the first 15 episodes of each tier, the model passed 15 of 15 in tier S for both texts, with a median of 773 (B) and 751 (C) generated tokens.

In tier M it passed 5 of 15 (B) and 4 of 15 (C). Reasoning ran past 2000 tokens before any answer in 8 (B) and 10 (C) of those calls, and 2 (B) and 1 (C) more calls were cut by the limit with a partial answer, so 5 + 8 + 2 and 4 + 10 + 1 make 15 each.

That run was stopped at its time budget after 60 of 80 planned calls.

A call took about 3.3 seconds with the answer forced and about 71 seconds with free reasoning. At the local 3.305 seconds, the 21,000 sampling calls of the full plan would take 19.28 hours, which is above the 12 hour time gate of the pilot (arithmetic, `facts.txt`). The service's speed is not known, and a local quantised copy on one laptop says nothing certain about it.

A no-go on this gate is a live outcome, and the section "After the pilot" says what follows.

What this shows and does not show:

- Under the cap, the untrained model showed no difference between text C and text B: 4 episodes passed only with C and 4 only with B, among 100. Eight discordant episodes are too few to detect a moderate effect, so this does not show that the model ignores the amounts.
- The texts with wrong amounts (E) and flipped signs (N) passed about as often as C. That is consistent with no use of the amounts, and it is not a test of it.
- The capped pass rates are neither at the floor nor at the ceiling, between 14 and 42 percent for B, C, E and N in each tier. Only text A in tier M is at 0 of 50.
- It does not test the hypothesis, which is about what training adds. It is one run of 50 episodes per cell on a quantised copy, and the service's model may behave differently.

## Primary comparison and the decision rule

The adapter trained on C, shown text C, against the adapter trained on B, shown text B, on the same episodes. Each test is the exact one-sided paired sign test on the episodes where exactly one of the two passes, at alpha 1/40 (choice). The claim is supported only if every item below holds. Each item is a separate test at 1/40, all of them are required, so no alpha is split.

1. C beats B on pass rate over all episodes of the first held-out set, for both training seeds.
2. The same test on the stratum where neither adapter broke the format, for both seeds. When item 1 holds and item 2 does not, the result is reported as not supported: the stratum governs.
3. B does not beat C on staying in the format, tested at 1/40 in the direction that C breaks the format more often, for both seeds. This is a no-harm gate. Failing to reach 1/40 does not show that the two break the format equally often.
4. Items 1 to 3 hold on the second held-out set for training seed 0, chosen before looking.

The second held-out set is touched only if items 1 to 3 hold for both seeds on the first set.

### When a comparison cannot test the claim

Items 1 and 2 count only if the comparison can test the claim (choice, as in the earlier plan). It can when both of these hold:

- there are at least 10 discordant episodes (episodes where exactly one of the two adapters passes), and
- neither adapter passes 5 percent or fewer, or 95 percent or more, of all episodes of the held-out set (the full held-out denominator governs both item 1 and item 2; only the discordant count in item 2 is restricted to the non-broken stratum).

Otherwise the verdict for that seed and set is `cannot_test`, which is not `not_supported`: the set could not show a difference whatever the truth is. Item 3 is a no-harm gate and has no such condition. In the code these are `GATES` in driver.py, and `judge` gives one verdict per seed and set:

1. Item 3 first: if C breaks the format more often at 1/40, `not_supported`. Item 3 has no testability condition, so a format harm gives `not_supported` even when item 1 or item 2 could not be tested.
2. Item 1. Not testable gives `cannot_test`. Testable and not won gives `not_supported`.
3. Item 2 the same way.
4. Otherwise `support`.

This one ordered procedure is the decision rule, and the code follows it (`judge` in driver.py, with a test for a format harm when item 1 or item 2 cannot be tested).

The overall verdict is `support` only if every seed and set that was run gives `support`. It is `not_supported` if any testable item failed (item 3 is always testable). It is `cannot_test` only when no testable item failed and at least one could not be tested. When item 2 cannot be tested because few episodes are in the stratum, the result is `cannot_test` and not support, even if item 1 holds.

### The E, N and B controls

The C adapter on texts E, N and B (and C on its own text) is read, never decided on. For each the report gives whether the C text beats that text at 1/40 on the paired sign test, as a description. No result there changes the verdict. A C adapter that scores as well on E as on C is reported as possibly not using the values, and the primary claim is judged on items 1 to 4 alone.

## Power

Power is the exact probability that the first adapter wins the test of item 1, from the multinomial law over the three states of an episode: only C passes, only B passes, no difference (power.py, exact fractions). A second checker with scipy, sharing no code, agrees to 0.000035 (measurement). The table is for 1000 paired episodes, alpha 1/40, at least 10 discordant episodes.

The last column is the approximate power of items 1 and 4 together for both seeds and the confirmation, taken as the cube of the single power. This assumes independence. The same adapter is tested on both sets, so the tests are expected to be positively associated and the true figure to be somewhat higher than the cube (expected, not computed).
The single-test column is a strict upper bound for the whole rule, because the rule needs every item to hold. Items 2 and 3 can only lower it.

| Discordant episodes | Net effect | One test | Whole rule (approximate) |
|---|---|---|---|
| 15% | 2 points | 0.3423 | 0.0401 |
| 15% | 3 points | 0.6625 | 0.2908 |
| 15% | 4 points | 0.8953 | 0.7177 |
| 15% | 5 points | 0.9824 | 0.9481 |
| 25% | 3 points | 0.4513 | 0.0919 |
| 25% | 4 points | 0.6968 | 0.3383 |
| 25% | 5 points | 0.8763 | 0.6729 |
| 25% | 6 points | 0.9643 | 0.8968 |
| 35% | 4 points | 0.5510 | 0.1673 |
| 35% | 5 points | 0.7475 | 0.4177 |
| 35% | 6 points | 0.8864 | 0.6964 |
| 35% | 8 points | 0.9892 | 0.9680 |

The share of discordant episodes is not known before the run. The smallest net effect for which the whole rule (the cube above) has power at least 0.8 is 4.5 points at 15 percent discordant, 5.5 points at 25 percent and 6.5 points at 35 percent (arithmetic, printed by power.py with half-point steps).
A smaller true effect is mostly missed, so a result of "not supported" is not evidence that no smaller effect exists.

At 400 episodes per set, an earlier size, a 5-point effect at 15 percent had power 0.35 for the whole rule. The sets are larger for that reason (choice). The cost of the larger sets is small, but sampling is one call per episode, so the pilot measures the time per call before the full run is started.

## What counts against the hypothesis

- C does not beat B under the decision rule. The result is reported as not supported.
- B matches or beats C.
- The comparison cannot test the claim: fewer than 10 discordant pairs, or an adapter at 5 percent or below, or 95 percent or above (choice, as in the earlier plan). The report says `cannot_test`, and does not call this support or evidence against.

A result against the claim is reported with the same weight as one for it.

Not part of the verdict, reported as interpretation (see the controls above): the C adapter passing as often on text E as on text C (it may not use the values, and part of any gain over B may come from reading that a number is present), and passing as often on text N as on text C (it may not use the sign).

## Co-primary outcome: format breaks

The share of replies that break the format is reported for every adapter and text, next to the pass rate. The decision rule above fixes its direction (item 3), its stratum (item 2) and what happens when the all-episodes test and the stratum test disagree. The stratum is fixed here so that an adapter cannot win by leaving the format less often than another.

## Exploratory

These are one of many looks and are not findings.

- Tier S against tier M.
- A against B.
- The untrained model on each of the five texts, with the same forced opening and the same cap of 96, on held-out set 1, as a baseline for what training added. A free-reasoning baseline is a different compute budget. It is reported only as a reference line and is never compared with the capped arms.
- Learning curves over the 64 steps, if loss is logged.
- Whether the repaired answer moves the summed violation down when it does not pass.
- Any effect of LoRA rank.

## Stopping rule

Each adapter trains for the fixed 64 steps with no early stopping and no look at either held-out set during training. The second held-out set is touched once for this decision, under the registered decision id primary-c-vs-b-seed0-confirm (decisions.json, sha256 209f953163eb70e072c1f9d89f3c13adbc37572be340a76a8ab0f489098131e6).

The touch is recorded before any evaluation, as a receipt in the hash chain and as a line in the latch file. It names the four evaluations it covers, and its token covers those four only, once each. A second touch for the same decision id is refused if either the chain or the latch file holds one, so a new latch path or a deleted latch file does not buy a second touch.
One limit remains: a new chain together with a new latch file is a new experiment, and nothing in the files can tell. The head of the chain is pinned in memory within a process and can be passed in to a new process.

Before the touch the code checks that the ceiling left covers the four set-2 evaluations at their upper bounds (the prompts and the full cap plus overhead sampled for every reply), so that running out of budget cannot lose the one touch part way through.
If spending reaches the ceiling, the run stops before the call that would reach it, the report says it is incomplete, and no decision is made from partial results.

The spend is kept in an append-only ledger, written and flushed to disk before each call and settled after it. A new process for the same run id reads the ledger and counts all earlier spend against the ceiling.
A run id that has already started refuses to start again unless the owner asks for a resume, the plan must be the same plan (a hash of the whole plan is stored), a restart runs the plan again from the start, and the whole plan must fit under what is left of the ceiling. A service that returns more tokens than the limit asked for is counted in full and stops the run at the first such reply.
The ceiling is therefore a total for the run id across restarts.

Two limits of the ledger are closed in code and stated here. At most one process may hold a ledger: a run takes an exclusive lock (`flock`, macOS and Linux) on a lock file beside the ledger from its start until it is closed or the process ends, and a second process is refused.

Without the lock, two live processes on one run id each kept their own spend in memory and both spent up to the ceiling (a test now starts a second real process against a live one and shows the refusal). The ledger path is always the approvals file's path plus `.spend.jsonl`, and a run cannot name another one.

Two copies of the approvals file in two places make two ledgers, so the owner keeps one approvals file for a run.

One loss is accepted. An overrun, where the service returns more tokens than the limit asked for, is written to the ledger after the call, so a crash between the call and that write loses the extra tokens of that one overrun from the ledger. A service that ignores `max_tokens` is already a fault, and the loss is only the overrun.

The approvals file and the ledger belong to the owner's write area in a real run, and the code cannot enforce that.

## Spend

| Item | Tokens | Dollars | Kind |
|---|---|---|---|
| Pilot (one adapter, 256 examples, base model and adapter on 100 episodes each) | 184,306 | 0.0924 | tokens counted with the local tokenizer, dollars arithmetic at the published prices |
| Full plan (three trained texts, 2048 examples, two seeds, both held-out sets, controls) | 13,385,972 | 5.3646 | same |
| Pilot ceiling | | 0.50 | choice |
| Full run ceiling | | 12.00 | choice |

The exact full-plan cost is 26823111/5000000 dollars (arithmetic). Prices are the published rates for the 64K context: 0.75 dollars per million training tokens, 0.15 per million prefill tokens and 0.50 per million sampled tokens.

The sampling figure assumes the full cap plus the end marker is sampled for every reply, so it is an upper bound. Every prompt carries the two opening ids, which count as prefill. The meter counts the tokens a call returns, not the cap. The token counts use the tokenizer carried by tml_renderers, and whether it matches the Mini model is not verified.

The pilot has one job. It checks the chat layout, the tokenizer, the step time, the time per sampling call and the format-break rate before any larger spend. Its results are not part of the registered result and its episodes are not reused.

The pilot has its own run id, its own ceiling and its own code path (run_pilot in driver.py): a run started for the pilot plan cannot run the full plan, and the reverse.

Each row of the approvals file names the plan it approves, by name and by the fingerprint of the plan, and a run for any other plan is refused, so an id the owner approved for the pilot cannot run the full plan, and an id approved for the full plan cannot be used for the pilot.

Only `start_run` counts a plan's tokens, and `run_registered` and `run_pilot` refuse a run it did not count for the plan given. It trains one adapter on text C, evaluates the untrained model and the adapter on the pilot's 100 evaluation episodes (training-range seeds, never a held-out set) in text C, and writes its measurements as one receipt.
Its gates, all required for a go (choices):

| Gate | Pass if |
|---|---|
| Forced opening | the service accepted every one of the 200 calls, whose prompts end with the forced opening (no call was refused, and each returned one sequence) |
| New blocks | at most 5 percent of the 200 sampled replies open a block of their own (a marker id or other special id before the end marker, such as a thinking block) |
| Format | the adapter breaks the format in 20 percent or fewer of its 100 replies |
| Testable | the adapter's pass rate on the 100 episodes is above 5 percent and below 95 percent |
| Time | the sampling time per call times the 21,000 calls of the full plan, plus the step time times its 384 steps, is at most 12 hours |

The call and step counts come from the plan (driver.plan_calls). The pilot gate on time uses the service's own speed. The local figures are in "What the local model did". The offline layout check against the renderer is a separate test and does not replace the first two gates, which measure what the service does.

A service that refused the forced opening would raise an error in the call and stop the pilot, so the first gate records that no call failed.

## After the pilot

The go is the owner's call, and the code does not enforce it: `run_registered` reads no pilot receipt and checks no go flag. The pilot writes its measurements and the five gate results as one receipt (`kind` pilot, with `go` 1 or 0) in its own chain. The owner reads that receipt, and approves a run id for the full plan, with its own ceiling, only after a go.

The full run must not start after a no-go. A no-go means the plan is amended before anything else is spent: the amendment goes in the dated amendments section, names the gate that failed, the change and the reason, and the amended plan has a new fingerprint.

The pilot is then run again, under a new pilot run id with its own approval, and the full run is approved only after a go of that rerun. No gate threshold is changed to turn a no-go into a go except by such an amendment, written before the rerun.

What an amendment may weigh for the time gate is fewer sampling calls (which changes the power table) or a longer time gate with a stated reason. Neither is decided here.

One further option, sampling several calls at once, is built as a proposal and is not approved: see the last section, "Proposed change after the pilot (not approved)".

## Gates

The loop runs under the five gates of the ratchet: the harness locked by hash (including the registry of decision ids), receipts chained and float-free with every decided result matched to a receipt and its counts recomputed.

The other three: a candidate identical to the baseline rejected, the second held-out set touched once per registered decision with a token that covers only the named evaluations, and one cap for every comparison.

The exact checker is the only judge. The paid backend refuses to start without an approval for this exact run id and a plan that names training, prefill and sampling under the ceiling, and a run is tied to one plan.

Every reply is stored whole, with its episode id and cut flag, in a replies file beside the chain, and the receipt names it by hash. Before any decision the replies are rescored with the exact checker on episodes rebuilt from their seeds, and the counts must match. A result that no evaluation produced cannot be decided on unless replies exist that give it.
Invented replies would still pass this check, and the check proves only that the recorded outcomes follow from the recorded replies.

The approvals file is written by the owner outside the agent's write area, with the run id, the ceiling and the plan the run is approved for.

A sixth guard, added on 2026-11-22 before any registered run, binds each evaluation to the adapter it names.

- An adapter is evaluated only after the run trained it, saved its one checkpoint and wrote a training receipt for it: label, text, seed, descriptor, step count and an identifier of the sampler.
- The evaluation receipt must name the same descriptor, label, step count and identifier, and the check is made before any sampling call. The untrained model's evaluations are marked as such.
- The installed service library (version 0.39.0) gives a saved checkpoint no public identifier. The identifier is the SHA-256 of the sampler handle the library offers, read once when the checkpoint is saved, and the run also holds the sampler object itself.
- The handle also encodes client configuration that the library refreshes, so the identifier is consistent inside one run and is not expected to be reproducible later.

What is guaranteed: no evaluation made through the driver (`evaluate_recorded`, `run_pilot`, `run_registered`) is recorded for a sampler object this run did not issue after training that arm, under that arm's own receipt.

The second-set models are read from the responders that sample.

The untrained model cannot be recorded under an adapter's descriptor. `ratchet.record` trusts the model description its caller passes.

What is not guaranteed: that the service's weights behind the sampler are the weights of those steps, and that the handle is stable or unique on the real service, which no run has observed.

## Limits of the registered numbers

Every registered number is measured on the service's own sampler for the saved checkpoint of an adapter. A merged, exported or quantised copy of an adapter is another model. It needs its own evaluation under this same harness, with the same prompts, cap and sets, before anything is said about it. Nothing in this plan carries the result over to such a copy.

## Revision notes

Changes made to this draft after an independent review on 2026-11-21, before any registration:

- N and E moved from trained arms to test-time controls on the C adapter, because N is C relabelled.
- Prompts and targets built with special tokens through the renderer layout instead of literal marker text.
- One canonical repair as the target in every arm.
- The mechanism restated as the largest-excess rule, with measured coverage.
- Power computed, held-out sets enlarged from 400 to 1000 episodes each.
- Decision rule written out for the format outcome, the stratum and the second set.
- Pilot training seeds moved out of the full training range.

Changes made after a second independent review on 2026-11-21, before any registration:

- The spend ceiling now holds across restarts: an append-only ledger written before each call, a restart needs an explicit resume, the same plan and room under what is left. The stopping rule text was rewritten to say so.
- A run is tied to one plan by a hash. The pilot has its own code path, run id and ceiling, and gates with thresholds. The one touch of the second set is protected by a headroom check against the remaining ceiling.
- The decision rule in the code now has the 10-discordant and 5 and 95 percent conditions, and the verdict `cannot_test` apart from `not_supported`. The E, N and B controls are labelled interpretive and cannot change the verdict.
- The chance floor of the C adapter on text E is stated (207 and 264 of 1000), with a script.
- A touch is a receipt in the chain, and the registry is read from the hashed file by both the latch and the evaluation. Raw replies are stored and rescored before any decision. The chain head is pinned within a process.
- A reply cut at the cap counts as a format break.
- Choices now marked: sampling temperature, the system line, the stop tokens, the tie-break in rule 2 (now written out, with its tie counts). The dependence statement for the whole-rule power is labelled expected. The minimal detectable effects are printed by code. The wording about E's amounts is "similar size". The C adapter on text B moved from the exploratory list to the interpretive controls.

Changes made on 2026-11-22, before any registration, after the local measurements above:

- The prompt of every sampled arm now ends with the forced opening (the model role marker and the text content marker). The untrained model opened a thinking block in every local call that left the opening to it, and none of the four switches tried turned it off.
- Before this change the plan left the opening for the model to write. An untrained baseline would have scored zero for a reason unrelated to the question, and an adapter that opened a thinking block would have lost replies to the cap.
- In training the two opening ids are part of the prompt without loss, and the target is the reply followed by the end marker.
- The pilot gate that 95 percent of replies begin with the model's own turn opening is replaced by two gates: the service accepted the forced opening, and at most 5 percent of replies open a block of their own.
- The exploratory baseline is defined: the untrained model on each text with the same forced opening and cap. A free-reasoning baseline is a reference line only.
- A section on the thinking block records the local measurements, marked exploratory. Costs, test counts and dry-run counts were recomputed.

Changes made on 2026-11-22 (UTC), before any registration, after a third independent review:

- The spend ceiling now holds for concurrent processes and for a restart that names another ledger. A run holds an exclusive lock on a lock file beside the ledger, and the ledger path can no longer be chosen by the caller. The accepted loss of an overrun on a crash is stated.
- Each approvals row names the plan and its fingerprint, and a run for another plan is refused. Only `start_run` counts a plan's tokens, and the two run functions refuse a run it did not count for the plan given. Before this, an id approved for the pilot could start the full plan, and the reverse.
- A new section "After the pilot" says who acts on a pilot's go or no-go and what follows a no-go. Before, the gates were "all required for a go" with no consequence written.
- The decision rule is now one ordered procedure. Item 3 is read first, so a format harm gives `not_supported` even when item 1 or item 2 cannot be tested. Before, the ordered list and the sentence under it gave different verdicts for that case, and the code followed the list.
- The sampling responder that sent plain chat messages (`local_backend.py`, with its tests and mutations) is removed. It did not use the forced opening, and the baseline script never used it.
- Every number of the local section now has a committed source: the smoke logs, the baseline's standard output and a script, `local-baseline/facts.py`, with its output.
- The wording of the local section says only what the data show: no difference between C and B among 8 discordant episodes, a thinking block in every call that left the opening to the model, and none of four switches turned it off.
- The free-reasoning cuts in tier M are added, the dates are given in UTC, and the projected sampling time at the local speed is printed.
- The pilot's new-block count now covers any special id of the tokenizer, not only the seven named markers.

Pilot run on 2026-11-22 (UTC), after the changes above. No plan field and no gate value is changed:

- The pilot ran once on the real service as run id pilot-2026-11-22-a, with the owner's approval and a ceiling of 0.50 dollars, on the code of commit a868e96. Its files and a script that rescores every reply are in the folder `pilot/`. The pilot is not part of the registered result.
- The forced opening, new blocks, format and testable gates passed. The time gate failed: the full plan projects to 15.759 hours against the 12 allowed, from 2.573 seconds per sampling call sent one at a time, 7.049 seconds per training step, 21,000 calls and 384 steps. The verdict is a no-go.
- By the section "After the pilot", the full run waits for a dated change to the plan that names the time gate, the change and the reason, then a new pilot under a new run id, then a new approval. No such change is made here.
- The pilot did not compare any token count from the service with the tokenizer, and the service bill has not been compared with the ledger.

Changes made on 2026-11-22 (UTC), before any registered run and before any registered data. No plan field is changed: sizes, seeds, cap and decision rule stand as written.

- Identical puzzles across sets. The seed ranges were already proved disjoint. The sets were now also compared by content, at two levels: the same puzzle, and the same puzzle with the same failed attempt and repair.
- The result is 0 repeated episodes inside any set and 0 forms shared by any two sets, so 0 of 1000 episodes of each held-out set share a puzzle with the training set. The script, its committed output and a test are in the record. The seeds are unchanged.
- The rule to report the primary comparison with such episodes left out was conditional on a finding and does not apply.
- Which adapter is evaluated. A new guard binds every adapter evaluation to a training receipt of this run (see "Gates"). The pilot ran with the earlier code, so its two evaluations were recorded without it.
- What the result is about. A limit is added: registered numbers are for the service's sampler for the checkpoint, and a merged, exported or quantised copy needs its own evaluation (see "Limits of the registered numbers").

## Statement

No registered result exists yet. This file was written before any model was trained or evaluated in this loop. The only measurements are the exploratory local ones under "What the local model did" and the one pilot run named in the last revision note. From the merge onward, later changes go in a dated amendments section at the end and never replace the text above it.

## Proposed change after the pilot (not approved)

Date: 2026-11-22. This section is a proposal, written on the branch `proposal/parallel-sampling`. The owner has not approved it, no new pilot has run, and no paid call was made to build it. Until the owner approves a change, the plan above stands as written.

### Why

The first pilot (run id pilot-2026-11-22-a) passed four gates and failed the time gate. Calls were sent one at a time and took 2.573 seconds each, so the full plan projects to 15.759 hours against the 12 allowed. By "After the pilot" the full run must not start, and the plan needs a dated change before a new pilot.

This proposal is one of three ways forward. The other two are listed at the end.

### What changes

- Sampling calls are sent up to the window size at a time. The proposed window is 8 (choice, not a measurement). The evaluation still asks for one reply at a time in episode order, and each reply is read from its own call.
- The window is a field of the plan and part of the plan fingerprint. A window of 1 is the plan the first pilot ran under, and it keeps that plan's fingerprint.
- With a window above 1 the sampling clients are built with the library's own retry loop switched off (`RetryConfig(enable_retry_logic=False)`). A window of 1 builds them as the first pilot did, with the library's retries on. The runner's default window is 1, so its default approval row is the approved plan's row, and a window above 1 must be asked for with `--window`.
- The pilot measures the time of each evaluation as a whole, as wall-clock time, and divides by the evaluation's calls. With a window a reply may already be waiting when it is asked for, so the wait for one call is kept only as a reading.
- The time gate keeps its formula: the time per call times the 21,000 calls of the full plan, plus the time per step times its 384 steps, at most 12 hours.

### What does not change

Sizes, seeds, the cap of 96 reply tokens, the texts, the primary comparison and the decision rule stand. So do the five pilot gates with their thresholds, the 12 hour limit and the ceilings (0.50 dollars for the pilot, 12.00 for the full run). Sampling stays greedy, so each reply depends on its prompt alone.

Every spend rule stands: the plan and approval checks, the one-process lock, the ledger across restarts, the stop before a call that would reach the ceiling, the stop at the first reply over its limit, and one checkpoint per adapter.

### Spend with calls in flight

Spend safety is the point of this change, so the rules are written out.

- Every call is reserved in the ledger, prefill then sample limit, and written to disk before it is sent. At any moment the ledger holds one open reservation for each call in flight.
- The ceiling check before a send counts those reservations. A windowed run can stop earlier than a sequential run would, because the sequential run settles each call before the next. The difference is at most the unused part of the sample limits in flight, under 0.0004 dollars for a window of 8.
- If a send fails, a call fails, or the budget stop fires, the calls already sent are awaited and settled before the error is raised. A call that failed keeps its full reservation.
- A reply with more tokens than reserved is counted in full and stops the run after the calls in flight are settled. The overshoot past the ceiling is then the sum of the excess of up to `window` replies, because every call in flight can come back oversize before the stop, and the excess of each has no upper limit. A test shows the sum for windows of 1, 2, 4 and 8.
- An answer with the wrong number of sequences is settled against the tokens of all its sequences before it is refused, so the ledger counts every returned token.
- A process killed with calls in flight leaves their reservations in the ledger. A restart counts each one as spent at its full limit.
- An interrupt (SIGINT, SIGTERM or SIGHUP) does not skip the settling. The driver settles the calls in flight when an evaluation ends for any reason, so an interrupt waits for every call in flight and settles it. That takes as long as the slowest call, and with the library's retries off there is no timeout of its own, so a call the service never answers holds the run until the owner interrupts again.
- A second interrupt during the wait leaves the calls not yet settled at their full limit, which is an upper bound.
- An oversize reply found while the calls are settled stops the run with the budget stop in place of the interrupt. Tests cover the wait, the second interrupt and the oversize reply.
- The library's whole-call retry would bill a sample again where the meter cannot see it. Read from the installed library (0.39.0): a sampling client runs each call through a retry handler, and every retry sends a new request with a new request id that the service cannot deduplicate.
- Retries follow errors after the request was accepted (a broken or expired promise, a dropped connection, a timeout, a 408, 409, 429 or 5xx reply). Their number has no limit, and the 120 minute stuck detection clock is shared by all calls of the handler, so calls that finish keep pushing it back. A window multiplies all of this by its size.
- A plan with a window above 1 therefore builds its sampling clients with the retry loop off. Every billed sample is then a call the meter reserved, and a transient service error stops the run: the failed call keeps its full reservation, and a restart starts the plan again (with `resume`) at that cost.
- The request itself is sent with no retry below the handler (`max_retries=0` in the library's sample request). `checks/tinker_api_check.py` reads each link of this from the installed library.
- A plan with a window of 1 keeps the library's retries, as the first pilot ran, and the bound for it is the unknown listed below.
- At the first pilot's mean prompt of 341 tokens (68,218 prefill tokens over 200 calls) a call reserves 341 prefill and 97 sample tokens, about 0.0001 dollars. A window of 8 holds about 0.0008 dollars in open reservations (arithmetic).

### What the new pilot must show

The same five gates as before, read with the new time measurement. In addition the window may not add differences to the replies.

- The new pilot samples the untrained model on the 100 pilot puzzles twice, once with the window and once one call at a time. The first pilot's committed replies of the untrained model on the same 100 puzzles (`pilot/pilot-2026-11-22-a/replies.jsonl`, same evaluation set, same episode ids, same codec, all ok) are a free third reading.
- The reference replies are taken from that file after its SHA-256 is checked against the pinned value. A reply differs when the text or the cut flag differs.
- Three counts are reported, decided before the run: windowed against sequential now (`window_check_differing`), sequential now against the first pilot (`ref_differing_sequential`), and windowed against the first pilot (`ref_differing_windowed`).
- The gate `window_adds_no_differences` passes when the first count is at most the second: the window may not make the replies differ in more puzzles than a second sequential run differs from the first pilot. Zero differences everywhere passes.
- A positive second count is information about the service, which is not deterministic across runs even one call at a time, and it is not counted against the window. With a positive second count the gate is a weak test, because chance alone can move the first count past the second, and the owner reads the three counts together instead of the gate alone.
- A failure with the second count at zero is the window's: the sequential run repeats the first pilot exactly and the windowed run does not.
- The time gate reads the windowed evaluations only. The one-at-a-time evaluation is a check and is not part of the projected time.
- The extra evaluation adds 100 sampling calls. By cost.py it adds 43,809 tokens and 199327/20000000 dollars (arithmetic, tokenizer count). The planned cost of the new pilot is 2048301/20000000 dollars, about 0.1024, against the ceiling of 0.50.
- The reference reading costs nothing and is part of the same pilot, so no further evaluation is proposed.

### What a new run needs

The plan fingerprint changes for the pilot (the window and the added evaluation) and for the full plan (the window). So the owner approves a new pilot run id with an approval row that names the new fingerprint, and later a full run id the same way. No gate threshold is changed.

### What cannot be known before a real run

- Whether the service accepts 8 requests at once for this account without slowing them. The library sets a request limit from the server, and after a busy reply it throttles to 10 at a time.
- How much the time per call falls. Calls at once may share the service's capacity.
- Whether greedy replies stay identical when calls are batched differently. The check and the reference reading exist for this.
- Whether a request the library retries was already accepted and billed, for a plan with a window of 1, which keeps the library's retries. The meter cannot see them. A plan with a window above 1 switches them off, and what it cannot know is whether the service answers a call when the library no longer retries it, so how often a run stops on a transient error is unknown.
- The step time, which rests on 8 steps and is unchanged by the window.

### The other two ways forward

- Keep sampling sequential and change the time gate for a stated reason. The projection is about 16 hours. This needs no new code, a dated change of the gate, and a new pilot.
- Shrink the held-out sets. This cuts the sampling calls, which are most of the projected time, and loses power. The power table in this file shows what each size can see.

The three can be combined. A smaller set with a window needs its own power reading and its own fingerprint.
