# HoloGraph-Router live study report

## What was measured

A live 1.7B-parameter language model (LiquidAI LFM3-1.7B, BF16, local snapshot) answered typed graph queries under a 12-token greedy two-shot budget, with and without the HoloGraph-Router layer in front of it. The router intercepts only a complete, bounded HG1 record starting at byte zero; the CPU solves and certifies it before any model read. All other input reaches the model unchanged.

These numbers come from a sealed host run. The original preregistration SHA-256 is `973a49793203341ffda38835990cb7f6fdaf7a774ed5de4a0dad3e86af4c270e`, recorded in [VERDICTS.json](VERDICTS.json) as the seal field. This package ships the routing layer, the independent verifier and the E3 tables only; it has no dependency on that host.

## Results

| Check | Result |
|---|---|
| Typed queries certified by router and independent oracle | 1,120 / 1,120 |
| Serialization flips (canonical vs other renderings) | 0 / 840 |
| Contrast pairs with both answers correct | 560 / 560 |
| Fuzzing payloads handled | 512 / 512 (448 passed through unintercepted, 64 valid edge and loop inputs certified) |
| Base model correct under the 12-token budget | 275 / 1,120, with 524 format failures |
| Pure-text overhead, pooled | -0.173% across 177,664,000 bitwise-identical BF16 logits |
| Structured-query energy ratio | 5686.95x GPU-board joules per query |
| Adversarial mutations killed by this verifier | 150 / 150, zero survivors |

## Scope boundaries

The accuracy lift reflects deterministic host execution plus the base model's format failures under a 12-token greedy two-shot grammar budget. It says little about longer deliberation or general prose reasoning.

The 5686.95x energy ratio counts GPU-board joules only. It excludes CPU electricity, other system power and wall losses, so it cannot establish a whole-system energy ratio. The -0.173% text overhead is within timing noise.

## Offline verification

[verify_holograph.py](verify_holograph.py) uses only the Python standard library. It regenerates the seeded corpus and re-runs the router and the independent oracle on all 1,120 renderings.

It executes the 512 fuzzing payloads and reconciles [E3.csv](E3.csv) and [POWER_E3.csv](POWER_E3.csv) against [VERDICTS.json](VERDICTS.json).

It runs 150 adversarial mutations covering path, cut, potential, topological-order and S4 witness corruption, serialization bypasses, parser bypasses and table tallies.

Three interpreter modes (`-I -B`, `-I -O -B`, `-I -B -W error`) produce byte-identical output with empty stderr. The SHA-256 of that output line is `303870b7817cd9ef0ae147897c3faaf06a4fa5f2603c563ef318c2b395b66148`.

## Provenance and hygiene

The seal above cites the original host preregistration; no host file is needed or included. The verifier scans this directory at runtime and reports zero host paths, zero internal identifiers, zero vendor or tool names, zero weight files and zero bare asserts. WEIGHTS=0: no model weights are included or required.
