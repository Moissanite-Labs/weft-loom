# When can one agent change a decision?

Five judges rank three answers. Five verifiers check a proposed answer. An odd panel settles the first question if everyone ranks answers along a common scale with one preferred point. Three votes out of five can still certify two contradictory answers. One verifier need only vote with both groups.

This study tests which guarantees survive when agents rank responses, allocate compute, match tasks to workers and check decisions. Each experiment feeds synthetic inputs to the source operator. A judge supplies an order, a bidder values outcomes, a worker lists acceptable tasks and a verifier contributes a vote. There are no trained models or human judgements in the sample.

## What the comparisons measure

The registered design fixes 16 paired seeds from 42101 through 42116. Each seed gives 64 cases per experiment. Rules within a case see the same draw. The four experiments use separate streams. The unit for inference is the seed. A profile can have several profitable lies and still count only once. Matching gains count individual receivers or proposers.

Gain means the fraction of profiles, auctions or agents with a strictly profitable unilateral report. A block count is a mean number of mutually preferred pairs per market. Revenue is measured in bid units. Conflicts and feasibility are fractions of panels. Capacity counts certificates per serial vote check.

The table follows the order in `PREREGISTRATION.json`. Its values are means over the 16 blocks. A win, tie or reversal means the left mean in a block is larger than, equal to or smaller than the right mean. Larger can mean more failures. The stress comparisons keep their registered orientation even where the sign reverses.

| Comparison | Role | Left | Right | Wins/ties/reversals | Raw p | Holm p |
|---|---|---:|---:|---:|---:|---:|
| Unrestricted plurality gain / peak median gain | direction | 247/1024 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Unrestricted Borda gain / peak median gain | direction | 9/32 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Unrestricted runoff gain / peak median gain | direction | 57/512 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Completed Condorcet gain / peak median gain | stress | 39/256 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| No strict winner with four / five peaked ballots | stress | 417/1024 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Binary gain / peak median gain | equality | 0 | 0 | 0/16/0 | 1 | 1 |
| First price gain / pivot gain | direction | 373/512 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Equal return gain / pivot gain | direction | 199/256 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Weighted return gain / pivot gain | direction | 199/256 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Pivot revenue / equal return revenue | direction | 2025/512 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Shared revenue with three bidders / two | stress | 2003/1024 | 165/64 | 0/0/16 | 1/32768 | 5/8192 |
| Greedy blocks / task proposal blocks | direction | 441/1024 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Worker proposal blocks / task proposal blocks | equality | 0 | 0 | 0/16/0 | 1 | 1 |
| Receiver gain / proposer gain | direction | 257/3072 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Complete receiver reports / all reports on full markets | stress | 1/256 | 85/512 | 0/0/16 | 1/32768 | 5/8192 |
| Fixed threshold conflicts / adjusted conflicts | direction | 165/1024 | 0 | 16/0/0 | 1/32768 | 5/8192 |
| Double voting / one vote at the fixed threshold | direction | 165/1024 | 7/512 | 16/0/0 | 1/32768 | 5/8192 |
| Feasible with one vote / possible double voting | direction | 1 | 19/32 | 16/0/0 | 1/32768 | 5/8192 |
| Feasible with crashes / one vote | equality | 1 | 1 | 0/16/0 | 1 | 1 |
| Adjusted capacity / fixed capacity | stress | 11077/57344 | 1721/7680 | 0/0/16 | 1/32768 | 5/8192 |

For k non-tied seeds and s the smaller sign count, the two-sided sign probability is twice the binomial mass from 0 through s under fair independent signs, capped at 1. All ties give p = 1. Holm correction sorts raw probabilities from smallest to largest. At rank j starting at 1, take the running maximum of (21 − j) times the raw probability, capped at 1.

Seventeen contrasts passed at 1/20 after correction. Fourteen had positive differences and three had negative differences throughout. The three equality controls tied throughout. The common small p reflects 16 signs in one direction, regardless of magnitude. A tie across the sample cannot establish equivalence outside it.

All arithmetic uses integers or exact fractions. These p-values describe a fair-sign reference distribution for the registered generator. Several directions follow from logical inclusion or a zero bound, so a fair sign is already implausible there. The comparisons share cases. Neither repeating a proof on sampled inputs nor a small p establishes a deployment effect.

## Ranking responses

The three responses sit at 0, 1 and 2. Each of five judges draws a number from 0 through 11. Its residue picks one of six unrestricted orders and one of four single-peaked orders. On the common scale a judge may rank the two sides of the peak differently, but moving away on one side must make the response worse. For three responses this rules out putting 1 last.

Plurality counts firsts. Borda assigns 2, 1 and 0 points. Runoff drops the least popular remaining response each round. A strict Condorcet winner beats every rival head to head. If none exists, the completed rule uses plurality. The lowest ID wins score ties. The highest tied ID leaves in a runoff tie. The median rule takes only the middle of the five reported tops.

The source leaves a score or elimination tie unresolved. The experiment preserves that flag before applying the registered completion. Unrestricted profiles had 389 plurality ties, 171 Borda ties, 289 runoff ties and 94 missing strict winners. The rates depend on the completions. Each cell below counts profiles out of 1,024 with some judge who can get a strictly preferred result.

| Rule | Unrestricted truth and reports | Peaked truth, any report | Peaked truth and reports |
|---|---:|---:|---:|
| Plurality | 247 | 148 | 148 |
| Borda | 288 | 200 | 90 |
| Runoff | 114 | 54 | 54 |
| Condorcet with fallback | 156 | 23 | 0 |
| Median of tops | 253 | 0 | 0 |

Every judge could submit each of the six rankings. The last column restricts reports to the same four admissible rankings. Comparing columns within a rule separates changing the domain from changing the rule. A median on arbitrary rankings can reward a lie. A shared scale alone leaves plurality vulnerable.

The 23 vulnerable profiles under completed Condorcet explain why the distinction matters. A judge who prefers a new response to the old winner already voted for it in that pair. Changing the ballot cannot turn that defeat into a strict win. With a strict winner to start, a profitable change must therefore remove the winner and activate the fallback. Reporting only a peak closes this route.

In seed 42101, case 57, the peaked ballots are 102, 012, 012, 210 and 210. Response 1 wins. A judge who ranks 012 reports 021. Now 1 beats 0, 0 beats 2 and 2 beats 1. Plurality ties 0 with 2 and the lower ID wins. The judge gets its favourite response, even though its reported peak never changed.

Dropping the fifth judge removed the strict winner in 417 panels. Two judges with opposite binary peaks already tie. This loss of decisiveness need not reward a false report. In the separate binary test, votes favour, oppose or abstain. A tie is neutral and an abstainer has no strict preference. No voter gained in any of the 243 five-voter profiles.

A cycle can coexist with a winner. On ballots 3012, 3120 and 3201, each of 0 over 1, 1 over 2 and 2 over 0 has two votes, while all three judges put 3 first. A test that rejects a response whenever it finds any cycle would reject a unanimous winner here.

**Lean.** In `Arrow.lean`, `arrow_iff` concerns a full social order that respects unanimity and depends only on the votes on each pair. With three or more responses this requires a dictator. For a single choice, `gibbard_satterthwaite` forces a dictator if all responses are reachable and no solo lie can ever help on unrestricted profiles.

`plurality_manipulable`, `borda_manipulable` and `runoff_manipulable` underlie `Judges.exposed`. The existence of some profitable lie survives any tie policy consistent with strict outcomes. `black`, `median_wins` and `median_strategyProof` give the majority order, median winner and protection against false peaks.

`Judges.robust_response`, `strict_to_strict` and `fallback_required` connect the two selection procedures. The limits use `odd_needed`, `cycle_beside_winner`, `Vote.may_iff` and `Vote.majority_strategyProof`. May's conditions treat voters and alternatives symmetrically and require a favourable change to break a tie in that direction.

## Charging for compute

In the exclusive auction, three agents value their own slot from 0 to 8 and all other allocations at zero. Each can report any of the nine integers. The highest bid wins, with lower IDs first on ties. Utility is true value received less the charge. First price charges the winner its bid. A Clarke pivot charge equals the best value others could get without the agent less their value at the chosen outcome.

For one exclusive slot the pivot charge is the second bid, paid by the winner. It left a positive balance in 979 auctions and retained 4,050 units in total. All four rules avoided a deficit at truthful bids. The two rebates returned every unit. One split proceeds equally. The other used public compute weights 1, 2 and 3, fixed before bidding.

| Charge | Auctions with a gain | Agents with a gain out of 3,072 | Largest gain | Total retained |
|---|---:|---:|---:|---:|
| Pivot | 0 | 0 | 0 | 4050 |
| First price | 746 | 746 | 7 | 6377 |
| Equal return | 796 | 1495 | 8/3 | 0 |
| Weighted return | 796 | 1495 | 4 | 0 |

A losing bid can change the winner's bill while leaving the allocation intact. With values 4 and 2, the loser raises 2 to 3 and receives half the extra unit. The formal example with bids 2, 5 and 1 isolates both incentives. The winner saves 1 by bidding 4 at first price. The first loser bidding 4 instead of 2 receives its share of the two extra units, or 1/3 under the fixed weights.

The group and entry examples need two shared outcomes. A private slot cannot go to two losers at once. With values (0,5), (2,0), (2,0), the last two agents lose. If either reports (6,0) alone it pays 3 to receive value 2. If both do so each pays zero because the other inflated bid already suffices. Each gains 2.

For (5,0) and (0,6), the second agent pays 5. Add another (0,6) and the preferred outcome stays the same without any one agent. Revenue becomes zero. On the paired draws (a,0), (0,b), (0,c), entry cut revenue in 495 cases, raised it in 273 and left it unchanged in 256. The mean fell by 637/1024.

The impossibility of always balancing the budget assumes all nonnegative value functions, efficiency, dominant truthfulness and at least two agents and two outcomes. It does not set a universal subsidy. A separate bilateral trade with values 1/2 and 1 and costs 1/4 and 2/3 needs at least 1/6 at high value and low cost if both parties must be willing to participate. The checked schedule attains that gap.

With private values (1,3) against (2,4), the transfer from first to second has rows (−2,−2) and (0,−2). A negative entry pays the first agent. The higher value gets the slot and all 24 incentive and participation inequalities hold. With (0,2,4) against (1,3,5), six incentive inequalities cancel all transfers and leave 0 ≤ −1. Even compulsory participation cannot repair this grid.

**Lean.** `groves_truthful`, `clarke_no_deficit` and `no_balanced_mechanism` give `Slots.positive_budget`. `rebate_breaks_truth` treats fixed shares. `Slots.same_route_gain`, `two_requests`, `same_winner` and `joint_only` quantify the incentives.

The examples use `equal_rebate_gain`, `losers_gain_together`, `third_bidder_ends_revenue`, `small_auction_balances`, `larger_auction_fails`, `Trade.deficit` and `Trade.deficit_attained`. Sharing revenue in proportion to the bids themselves would define another rule.

## Matching requests to workers

Each side of a three-by-three market ranks acceptable partners. Even cases use six complete random permutations. Odd cases take independent prefixes of length 0 through 3. An omitted partner ranks alongside being unmatched. Assignment requires mutual acceptance. A pair blocks if both would strictly prefer one another to their current assignments.

Greedy dispatch considers all first choices before second choices, then third choices. Lower task ID and then lower worker ID break ties. It takes an edge when both parties are free. In deferred acceptance the proposing side applies down its lists. Each receiver holds the best acceptable offer so far, freeing rejected proposers to try again.

Greedy left 441 blocking pairs across 356 markets. Both directions of deferred acceptance left zero. In the two-by-two example both tasks list 01 and both workers list 10. Greedy gives worker 0 to task 0. Task 1 and worker 0 both want to switch, even though all slots are full.

Enumerating partial one-to-one assignments produced 1,150 stable matchings across the 1,024 markets. Every stable matching within a market covered the same tasks and workers. One assignment per market occupied 2,224 of 3,072 worker slots. The 848 unmatched workers make this a test of who is matched even when some capacity goes unused.

Each proposing agent got its best stable partner and each receiver its worst. No proposer could gain by changing its list in either direction. For each task-proposing market, the study tried all 16 ordered subsets per receiver, including the empty list. The receiver could gain precisely when swapping the proposing side changed its partner.

| Distinct stable partners | Workers | Workers with a profitable report |
|---|---:|---:|
| 0 | 848 | 0 |
| 1 | 1967 | 0 |
| 2 | 245 | 245 |
| 3 | 12 | 12 |

Report restrictions change that answer. Among 1,536 receivers in the complete three-by-three arm, 255 could gain with arbitrary lists and 6 with complete reports alone. Across all 16 complete two-by-two markets, 4 of 32 receivers could gain with arbitrary lists and zero with complete reports.

In the crossed two-by-two market, tasks list 01 and 10. Workers list 10 and 01. Worker 0 reports only 1 and moves from task 0 to task 1. In the larger witness tasks list 012, 012 and 102. Workers list 201, 021 and 012. Worker 0 reports 210 and moves from task 0 to task 2 without dropping anyone.

**Lean.** `Market.accept_stable`, `accept_best`, `accept_worst` and `matched_invariant` establish stability, rank bounds and the one-to-one Rural Hospitals property. `Dispatch.capacity_and_rank` compares both runs. `Dispatch.full_but_blocked` evaluates the greedy operator.

`Market.proposer_strategyProof` and `receiver_gain_iff` cover unrestricted lists without duplicates. `Dispatch.two_runs` reduces the receiver test to the two extreme assignments. `Market.crossed_gain`, `complete_list_gain` and `Market.complete_two_by_two` mark the report boundaries. The analysis assumes one slot per worker and strict lists.

## Certifying a decision

A certificate contains q distinct votes among n verifiers. Safety rules out certificates for two values in one decision. Liveness here asks whether aligned honest votes suffice even if f verifiers stay silent. It requires q + f ≤ n. A verifier who equivocates can support both values. A crash can suppress a vote. The locked case gives each identity one shared write-once record for this decision.

Two quorums overlap in at least 2q − n identities. If up to e can vote twice, an overlap of e or fewer permits a conflict. The first q and last q identities realise this lower bound whenever it is positive. Thus safety requires 2q > n + e. A safe and live threshold exists precisely when n ≥ 2f + e + 1.

| Fault model | e | Least safe q | Minimum n | Safe and live rows out of 306 |
|---|---:|---|---|---:|
| Equivocating Byzantine | f | floor((n + f)/2) + 1 | 3f + 1 | 82 |
| Enforced single vote | 0 | floor(n/2) + 1 | 2f + 1 | 103 |
| Crash | 0 | floor(n/2) + 1 | 2f + 1 | 103 |

The grid covers n from 2 to 12, f from 0 through min(3,n) and q from 1 to n. For every size the generator fixes the first subset, enumerates intersections with all second subsets and multiplies by the number of first subsets by symmetry. The oracle counts by overlap size using binomial coefficients. A conflicting pair means some allowed fault set enables it.

At n = 4, f = 1, q = 3 any two groups share at least two members. At n = 5 the sets {0,1,2} and {2,3,4} share just verifier 2. Both values can commit. Of 100 ordered pairs of triples, 30 allow a conflict. A fourth vote restores safety and keeps the certificate available. Requiring all five would lose availability.

The fixed threshold 2f + 1 is safe at n = 3f + 1. For every n ≥ 3f + 2 it allows a conflict with up to f double voters. With no double voters the fixed threshold still fails at n ≥ 4f + 2. Disjoint quorums suffice there. These are existence statements. The frequency of an actual conflict depends on how honest votes split.

In each sampled panel, f is uniform on 1 through 3 and the population adds 0, 1 or 2 to 3f + 1. The count of honest votes for zero is uniform from 0 to n − f. The other honest votes support one. All faulty identities try zero then one, or withhold both in the crash arm. The locked arm accepts only the digest recorded on the first attempt.

| n | f | Cases | Fixed q | Least safe Byzantine q | Fixed conflicts with double votes | Fixed conflicts with lock |
|---:|---:|---:|---:|---:|---:|---:|
| 4 | 1 | 97 | 3 | 3 | 0 | 0 |
| 5 | 1 | 117 | 3 | 4 | 34 | 0 |
| 6 | 1 | 115 | 3 | 4 | 36 | 14 |
| 7 | 2 | 115 | 5 | 5 | 0 | 0 |
| 8 | 2 | 130 | 5 | 6 | 24 | 0 |
| 9 | 2 | 114 | 5 | 6 | 31 | 0 |
| 10 | 3 | 101 | 7 | 7 | 0 | 0 |
| 11 | 3 | 120 | 7 | 8 | 14 | 0 |
| 12 | 3 | 115 | 7 | 8 | 26 | 0 |

The adjusted threshold had zero conflicts in all modes. With all f crashes silent, the fixed threshold also had zero sampled conflicts. The safety grid allows fewer than f faults. At six nodes with no crash, two disjoint triples can commit even when the fault budget is one. With one silent node only five votes remain.

A separate population m ranges from 2f + 1 through 4f + 1. A live, safe threshold existed in 608 of 1,024 draws with double voting and all 1,024 without it. For f equal to 1, 2 and 3 the measured population minima fell from 4, 7 and 10 to 3, 5 and 7. Removing equivocation saves f nodes, provided the enforcement assumption holds.

At n = 3f + 1 + d, the safe and live Byzantine interval starts at 2f + 1 + ceil(d/2) and ends at 2f + 1 + d. If each vote costs one serial check, nominal capacity is 1/q certificates per check. For five nodes and one fault it falls from 1/3 to 1/4, a quarter less. The higher figure would allow contradictory decisions.

Over the sampled panels one certificate per panel would cost 5,845 checks at the minimum safe size against 5,134 at the fixed size. The registered endpoint averages the reciprocals, giving 11077/57344 and 1721/7680 respectively. It omits network delay, parallelism, register costs and time to gather aligned votes.

A hash labels a value. A signature can identify its sender. The single shared record enforces one accepted value per identity. The experiment assumes consistent access to that record and distinct digests for its two messages. It neither constructs a distributed register nor measures the cost of obtaining one.

**Lean.** `quorum_safe_iff`, `conflict_iff`, `fixed_quorum_unsafe` and `quorum_live_iff` concern vote sets. The transfer uses `Verifiers.ready_iff`, `partial_lock`, `least_cost`, `growth_cost`, `five_verifiers` and `log_iff`. The root theorem `Transfer.five_agents` pairs the median guarantee with the five-verifier counterexample.

`Protocol.consensus_iff`, `equivocation_cost` and `crash_consensus_iff` concern deterministic synchronous protocols for n ≥ 2, including agreement, validity and termination. The uniform fault result assumes honest broadcast and recipient-independent faulty messages. `Verifiers.protocol_counts` equates the population conditions. Quorum availability alone gives no protocol for making honest inputs agree.

## Evidence and scope

The registration digest is `76357e739f7c2518c0f6dd74933255596003a2c95da4ad0a48cf2b690f3c3d5e`. The local seal predates the paired run. It gives no external timestamp. Fixed examples and exhaustive checks contribute no signs. No seeds, cases or contrasts were replaced.

The first run stopped because the sampled population can reach 13 while the exhaustive grid stops at 12. The corrected implementation searches all candidate thresholds for each sampled population and checks agreement wherever the grid overlaps. There were 36 draws at 13. The grid and sampling rule stayed as registered.

The independent oracle initially charged losing supporters before the collective outcome changed. Correcting that calculation to zero left the study output unchanged. The oracle rebuilds all fields using pairwise scores, direct prices, sequential proposals, subset counts and explicit enumeration of fair signs. All eight CSVs and the oracle receipt match in three Python modes.

Lean 4.37.1 rechecked 560 source theorems and 20 new theorems. Only `propext`, `Classical.choice` and `Quot.sound` occur as axioms. The 23 imported modules match their original hashes after reversing the import prefix. The proofs cover the stated operators and examples. Agreement between two programs does not give a formal proof of either implementation.

N0 denotes the established mathematical results in the source. N1 denotes their combination here, including the transfer proofs and paired checks. No priority claim or literature survey follows from these tags. The study measures incentives, blocking pairs and vote certificates on synthetic data. It makes no estimate of answer quality, real bidder behaviour or production throughput.
