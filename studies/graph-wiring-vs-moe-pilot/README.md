# Graph wiring vs fixed interconnect: a bounded pilot

This record holds a bounded CPU study of one question: can a model learn the wiring that composes its operators, not only the operators themselves? Fourteen arms ran on sealed synthetic programs with exact replay, a 70-mutant kill suite and three proved theorems. The verdict is no promotion: learned wiring solved 512/512 held-out programs but tied a fixed-interconnect mixture of experts at the same score.

## Question and status

Does learning the composition graph add held-out accuracy over learning the operators alone, at matched parameter, memory and compute budget? Status: pilot, ran as designed, verdict no promotion. The study answers the wiring part of issue #96 and extends the #65 negative control, where learned rewiring, a fixed tape and retrieval all tied.

## Preregistration

The design was sealed before evaluation in [PREREGISTRATION.json](PREREGISTRATION.json); [PREREGISTRATION.sha256](PREREGISTRATION.sha256) carries its digest and the runner pins that digest. The [full report](REPORT.md) records the design, every table and the proofs.

## How to rerun

Run from this directory with Python 3.14 (standard library only) and a C11 compiler named `cc`. No network or accelerator is needed. Seeds are 101, 211, 307, 401, 503, 601, 701, 809 and batch sizes are 1, 7, 64.

```sh
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1
sha256sum -c SHA256SUMS.txt
sha256sum -c PREREGISTRATION.sha256
python3 -I -B run_r4.py --check
python3 -I -B verify_weft96_theory.py
python3 -I -B mutate_weft96.py
```

`run_r4.py --check` replays every program in three isolated interpreter modes and compares raw bytes; `--write` regenerates the ledgers, results, receipt and manifest. The mutation suite must report 70 killed and 0 survivors.

## Results

| Claim | Number |
|---|---|
| Learned wiring (arm 111), held-out programs | 512/512 |
| Fixed-interconnect MoE and oracle | 512/512 each |
| Fixed tape, retrieval, plan, random | 0, 0, 2, 1 of 512 |
| Paired wins vs the four non-MoE controls | raw p = 1/128, Holm p = 5/128 |
| Cue shift, fast minus weight adaptation | +255/256 |
| Operator shift, fast minus weight adaptation | -255/256 |
| Source retention of each winning refit | 0/128 |
| Train/test overlap across seven checks | 0 |
| Assigned mutants killed | 70/70 |
| Byte-identical replay modes | 3 |

All numbers trace to [PILOT_RESULTS.json](PILOT_RESULTS.json), [DISJOINTNESS_AUDIT.json](DISJOINTNESS_AUDIT.json), [MUTATIONS.json](MUTATIONS.json), [R4_RECEIPT.json](R4_RECEIPT.json) and [THEORY_LEDGER.json](THEORY_LEDGER.json).

The theory ledger proves an exact finite procedure that separates a DAG from every left fold, and minimal bilinear counterexamples where greedy rank picks the wrong port.

A local probe of size at most two succeeds in at most one of four hidden worlds, a universal bound of 1/4. With a valid singleton at 1/4, an invalid competitor at 1/2 and the true winner at 3/4, no single threshold yields the desired admission set.

## Limits

The records are synthetic integers with explicit references; no natural language was involved and no trained language model was loaded.

512 held-out programs per regime over 8 seeds is a bounded pilot: it shows direction, not a law. Budgets are matched within each regime, so no latency or standalone-efficiency claim follows.

The MoE tie means the same evidence supports an equally accurate fixed interconnect, and no architectural priority claim follows. Each transfer winner solved the new codebook but retained 0/128 original-distribution cases, so there is no evidence of consolidation.

## Disclosure

This record was drafted and run with AI assistance under human direction. The sealed design, commands and committed outputs support independent replay.
