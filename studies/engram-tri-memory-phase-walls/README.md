# Engram Tri-Memory: Phase Walls and Gating

This package verifies a Tri-Memory synthesis (`DeltaNet` x `Engram` x Disjoint Subspace-Graft) that achieves `1.0000` on all 4 axes with `0%` forgetting on `A -> B -> C` continual learning and `6.09x` min-axis lift over the un-gated baseline, at a cost of only `+64 FLOPs/tok (+2.38%, 0 B)`.

Start with [the full report](ENGRAM_TRI_MEMORY_SYNTHESIS_REPORT.md).

## Key Results

- **Engram hash-load phase wall:** exact `alpha* = 5.7708` (50% retrieval cliff at `H*d_e/(2*ln M)`); exact `(256/257)^255 = 0.370037` single-head uncorrupted occupancy at `B=257, M=256`.
- **RMSNorm collision-spike erasure catch:** `engram_demo_v1.py` applies `RMSNorm` immediately after lookup, dividing out the norm-inflation signature (`||e_read||_2^2` rising from `1.0468` to `3.9658` as `alpha` goes `0.25 -> 16.0`) that diagnoses table saturation. Gating on the pre-RMSNorm clean SNR band `||e||_2^2 in [0.65, 1.45]` plus top-class cosine `>= 0.75` provides a zero-parameter collision detector.
- **Paraphrase `(1-rho)^2` collapse:** exact n-gram hashing has zero semantic neighborhood; substituting each bigram token with probability `rho` collapses lookup hit rate strictly along `(1-rho)^2`.
- **LaxEq+SNR Gated Tri-Memory:** pre-RMSNorm gating costs `+64 FLOPs/tok (+2.38%)` and `0` extra bytes over the un-gated baseline, lifting `min_4axis` from `0.1641` to `1.0000` (`6.09x`).

## Reproduce

```sh
python3 -I -B verify_engram_tri_memory.py
python3 -I -O -B verify_engram_tri_memory.py
python3 -I -B -W error verify_engram_tri_memory.py
```

All three modes exit `0` with zero stderr and byte-identical stdout (`PASS=6/6`, `TRAPS=6/6`). The verifier uses only the Python standard library, runs CPU-only with `WEIGHTS=0`, and reads its domain geometry from the co-located `domain_hull_audit.json`.

## Files

| File | What it contains |
|---|---|
| `verify_engram_tri_memory.py` | Pure-stdlib oracle: 6 checks (C01-C06) + 6 adversarial traps (T1-T6) across all 8 architecture combinations |
| `domain_hull_audit.json` | Frozen 10.9M domain-hull geometry (`bank_A`: 32 x 6 floats, `bank_B`: 16 x 6 floats) for the continual zero-replay graft axis |
| `ENGRAM_TRI_MEMORY_SYNTHESIS_REPORT.md` | Full synthesis report with phase-boundary curves, 8-architecture showdown table, trap ledger, and scope limits |

## Attribution

- `deepseek-ai/Engram` (`engram_demo_v1.py`): `CompressedTokenizer`, `NgramHashMapping`, `MultiHeadEmbedding`, signed-sqrt `RMSNorm` context gate, `ShortConv`.
- Jane Street Math+AI Workshop, `arXiv:2612.50916v1` ("Report on the first Jane Street Math+AI Workshop"): Contribution 15 (Zhang Thm 7, Equalizers as Lax Equalizers under `alpha*beta^R = 0`), Contribution 4 (Engel-Marquand Thm 7, orthogonal block decomposition), Contribution 13 (Li, Homotopy Index). This is a mathematics workshop report, not an ML memory paper; we extract only its bare structural operators and make no false ML attribution.
