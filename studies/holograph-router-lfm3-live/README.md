# HoloGraph-Router with a live 1.7B backbone

This study puts a deterministic routing layer in front of a live language model. A typed graph query that arrives as a complete HG1 record is solved and certified on the CPU before the model reads anything. Every other byte passes through to the model untouched. Everything here re-verifies offline with the Python standard library alone: no GPU, no deep-learning framework, no network and no model weights (WEIGHTS=0).

[Report and scope](REPORT.md) · [Recorded verdicts](VERDICTS.json) · [Artifact manifest](SHA256SUMS)

## Files

| File | What it is |
|---|---|
| [router.py](router.py) | The HG1 grammar, parser, certifying executors and dispatch wrapper |
| [certificates.py](certificates.py) | Independent oracle: Bellman-Ford replay, closed cuts, topological order, S4 image tracing |
| [fixtures.py](fixtures.py) | Seeded generator for the 1,120 queries and the 512 fuzzing payloads |
| [verify_holograph.py](verify_holograph.py) | Standalone offline verifier, standard library only |
| [E3.csv](E3.csv) | Per task and depth scores for the base model and the router |
| [POWER_E3.csv](POWER_E3.csv) | NVML energy ledger for the measured intervals |
| [VERDICTS.json](VERDICTS.json) | Recorded gate verdicts and the preregistration seal |
| [REPORT.md](REPORT.md) | Methods, results and scope boundaries |
| [SHA256SUMS](SHA256SUMS) | SHA-256 manifest for every file above |

## Reproduce

Run from this directory. The reference environment is Python 3.14.8.

```sh
sha256sum -c SHA256SUMS
python3 -I -B verify_holograph.py
python3 -I -O -B verify_holograph.py
python3 -I -B -W error verify_holograph.py
```

Each run prints one JSON line and exits zero. The three lines are byte-identical; their SHA-256 is recorded in [REPORT.md](REPORT.md).

The verifier regenerates all 280 instances across four renderings and checks every witness with the router and again with the independent oracle. It runs all 512 fuzzing payloads, reconciles the score and energy tables against the recorded verdicts, and kills 150 adversarial mutations with zero survivors.

It also scans this directory for host paths, internal identifiers, vendor and tool names, weight files and bare asserts, and reports zero finds.
