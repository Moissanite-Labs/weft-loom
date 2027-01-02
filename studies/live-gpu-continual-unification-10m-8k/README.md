# Live GPU Continual Unification — 10.84M `A->B->C->D` Zero-Replay Capstone

This package verifies a live RTX 3080 Grand Unification capstone: a `10.84M`-param `Triton-PureDelta-C32-Hybrid` (`d=384`, `T=2048` & `4x=8192`, `175.5 KiB` O(1) KV) combined with a Dual-Gram PCA-Subspace Disjoint Router, Dual Woodbury Trimmed-Lev V-EIG active selector, and an RRNS Stiff-Gram Orthogonalizer Guard.

Start with [the full report](REPORT.md).

## Key Results

- **Continual `A->B->C->D` zero-replay showdown** (live RTX 3080, `UNCONTROLLED_LAPTOP_NOT_CLAIMED`): `100%/100%/100%/100%` exact diagonal routing, `+0.0000` forgetting at both `2K` and `8K`, `-5.276` (2K) / `-5.301` (8K) avg `(B,C,D)` BPB gain, `5.6%` overhead / `201 MiB` at `8K` — vs `Full-FT +7.478`, `LoRA +7.940`, `Raw-ConvHull-d384 100% FP_A`, `Naive-1D 100% B->C`.
- **`40%`-Poison Active Stream** (`10.8M` `d=384`, `Q=24`, 3 seeds): `Trimmed-Lev V-EIG` Dual Woodbury picks `0/24` poison (`BPB 4.570`, `24.35 ms`, `256x` FLOP cut) vs D-opt `24/24` (`8.844`) & Random `7.3/24` (`5.343`).
- **`RRNS` Stiff-Gram Orthogonalizer Guard** ($\kappa=10^8..10^{19}$): `6.92x->4.11x` faster than `FP64`, `0.0000` leakage vs `FP64 2.305` at $\kappa=10^{19}$.
- **Honest overlapping-support boundary** (`90%`-A `A_mix`): the disjoint gate conservatively abstains `100%` — overlapping tasks require token-level routing.

## Reproduce (CPU verifier, pure stdlib)

```sh
python3 -I -B verify_unification_cpu.py
python3 -I -O -B verify_unification_cpu.py
python3 -I -B -W error verify_unification_cpu.py
```

All three modes exit `0` with zero stderr and byte-identical stdout (`PASS=11/11`). The verifier uses only the Python standard library, runs CPU-only with `WEIGHTS=0`, and reads its benchmark data from the co-located `benchmark_results.json`.

## Files

| File | What it contains |
|---|---|
| `verify_unification_cpu.py` | Pure-stdlib exact CPU verifier: 2 hygiene self-checks + 3 exact-Q math theorems (Wendel/Donoho-Tanner, Dual Woodbury identity, RRNS step-0 promotion) + 6 live-GPU artifact audit checks (G1-G6) |
| `live_gpu_continual_unification.py` | The full live RTX 3080 benchmark suite that produced `benchmark_results.json` (requires CUDA + Triton sibling kernels on the GPU host; included for transparency — do not run on CPU) |
| `benchmark_results.json` | Frozen benchmark output: continual showdown, poison stream, RRNS guard, 6 traps, coadaptive cohort |
| `REPORT.md` | Full capstone report with all tables, trap ledger, and scope limits |
