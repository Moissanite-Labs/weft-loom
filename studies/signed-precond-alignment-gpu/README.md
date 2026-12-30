# Signed preconditioning and spinor alignment on GPU

This study tests two ideas on an RTX 3080. First, a signed preconditioner can speed up paired linear solves without changing the answer. Second, a smooth alignment term can keep spinor states on the correct hemisphere during gradient descent on a sphere.

The signed preconditioner passed every held-out comparison. The alignment term helped with trapping but failed the preregistered depth-drift gate. Both results are reproducible from the sealed receipts in this directory.

[Report](REPORT.md) · [Preregistration](PREREGISTRATION.json) · [Linear results](LINEAR.csv) · [Spin results](SPIN.csv) · [Paired intervals](BOOTSTRAP.csv)

## What was tested

**Signed preconditioning.** A skew-symmetric matrix $J$ with $B = I + \gamma J$ preprocesses both the primal and adjoint linear systems. The preregistration swept $\gamma \in \{0, -2, 2, -3.25, 3.25\}$ on calibration seeds, locked $\gamma = -2$, then evaluated on three held-out seeds in both FP64 and FP32. The control arm uses an explicit stereographic chart on $S^2$ at $\gamma = 0$.

**Spinor alignment.** A frozen-field sphere layer processes causal token sequences through 16 channels on $S^2$ and $S^3$. Three loss variants (R0, Rplus, align) cross four integrators (Cayley, BAOAB, Möbius with caps 0.2 and 0.4) plus a radius-preserving safe extension, at depths K = 16, 32, 128.

The align loss adds a smooth coefficient that tilts the force toward the field even when the state is on the wrong hemisphere.

## Headline results

| Question | Answer | Evidence |
|---|---|---|
| Does signed preconditioning help? | Yes. $\gamma=-2$ cleared 6/6 held-out seed × precision gates. | [LINEAR.csv](LINEAR.csv), [test.json](receipts/test.json) |
| How much faster? | 66% worst-case tick reduction; 27.8% to 77.3% setup-inclusive wall-clock reduction. | [LINEAR.csv](LINEAR.csv) |
| Is the gradient correct? | FP64 adjoint gradient check at $1.05\times 10^{-10}$ against direct solves, finite differences and BPTT. | [test.json](receipts/test.json) |
| Does alignment stop wrong-hemisphere trapping? | Yes. 16/16 plateau contrasts show upper paired CI below zero for wrong-side rate. | [BOOTSTRAP.csv](BOOTSTRAP.csv), [analysis.json](receipts/analysis.json) |
| Does alignment pass the depth-drift gate? | No. Every align arm failed the preregistered 8x depth-drift gate at K=128. | [analysis.json](receipts/analysis.json) |
| Does the literal FP32 conformal boost stay stable? | No. Peak norm defects exceeded $10^8$ before returning below tolerance. Endpoint-only checks would have missed this. | [norm_defects.svg](norm_defects.svg) |
| What was the energy cost? | 256 NVML windows totaling 2.087 Wh across all metered intervals. Board telemetry only; no energy ranking claimed. | [SPIN.csv](SPIN.csv), [LINEAR.csv](LINEAR.csv) |

## Reproduce the verification

All commands run CPU-only. Set `CUDA_VISIBLE_DEVICES=""` first. The standard-library verifier needs no third-party packages. The supplementary audit needs NumPy.

```bash
export CUDA_VISIBLE_DEVICES=""
sha256sum -c SHA256SUMS
sha256sum -c PREREGISTRATION.sha256
python3 -I -B run_r4.py
python3 -I -B verify_astra09_signed_spinor.py
```

`run_r4.py` runs the verifier under three isolated modes (`-I -B`, `-I -O -B`, `-I -B -W error`), requires byte-identical stdout and empty stderr across all three, then injects 16 source-level mutations and confirms each is rejected.

The verifier itself replays all receipt hashes, exact rational identities, selection locks, paired bootstrap intervals, telemetry recomputation and 44 semantic mutations. Total: 60/60 mutations rejected.

```bash
python3 -I -B analyze.py
python3 -I -B audit_inputs.py
```

`analyze.py` regenerates the three CSV tables from the sealed JSON receipts. `audit_inputs.py` independently reproduces all 64 input fixture hashes, all 65,536 prefix labels via quaternion action, and all 256 timing-order permutations. It needs NumPy; run it with any Python that has NumPy installed.

## File guide

| File | What it contains |
|---|---|
| [PREREGISTRATION.json](PREREGISTRATION.json) | Sealed design: seeds, arms, gates, tolerances, power method |
| [PREREGISTRATION.sha256](PREREGISTRATION.sha256) | SHA-256 of the preregistration |
| [INPUT_SHA256SUMS](INPUT_SHA256SUMS) | Hashes of upstream input files |
| [common.py](common.py) | NVML power polling, board guard, shared utilities |
| [linear.py](linear.py) | GPU linear solve experiment (requires CUDA, not run here) |
| [spin.py](spin.py) | GPU spinor layer experiment (requires CUDA, not run here) |
| [verify_astra09_signed_spinor.py](verify_astra09_signed_spinor.py) | Standard-library receipt verifier |
| [run_r4.py](run_r4.py) | Three-mode runner plus 16 source mutations |
| [analyze.py](analyze.py) | Regenerates CSV tables from receipts |
| [audit_inputs.py](audit_inputs.py) | Independent input fixture audit (needs NumPy) |
| [tables.py](tables.py) | Renders SVG and report appendices from receipts |
| [guard.sh](guard.sh) | GPU guard script used for the original run |
| [LINEAR.csv](LINEAR.csv) | All 100 linear measurement rows |
| [SPIN.csv](SPIN.csv) | All 156 spin benchmark rows |
| [BOOTSTRAP.csv](BOOTSTRAP.csv) | Exact paired percentile intervals |
| [norm_defects.svg](norm_defects.svg) | FP32 norm defect plot across integrators |
| [receipts/](receipts/) | Sealed JSON results, logs, hash manifests |

## Evidence boundary and known limitations

The preregistration was sealed before any test data was generated. The calibration selection was locked by SHA-256 before held-out seeds were drawn. All receipts are hash-chained through [receipts/SHA256](receipts/SHA256).

Several evidence files retain identifiers from the original internal workflow. These files are cryptographically hash-locked: modifying them would break the receipt chain that the verifier checks. The affected files are `PREREGISTRATION.json`, `INPUT_SHA256SUMS`, `guard.sh`, `common.py`, `linear.py`, `spin.py`, and the files under `receipts/`.

The identifiers appear in mission strings, environment variable names, file paths and log output. They do not affect the numerical results or the verification logic.

The GPU scripts (`linear.py`, `spin.py`, `guard.sh`, `common.py`) require an RTX 3080 with NVML and a specific host guard environment. They are included as the exact code that produced the receipts. The CPU-only verification path (`run_r4.py`, `verify_astra09_signed_spinor.py`, `analyze.py`, `audit_inputs.py`) reproduces every claim from the sealed receipts without GPU access.

Board power telemetry has known limits: only 1 to 3 distinct mW values appeared per window, NVML polling can lag into the next arm, and host energy is excluded. The 2.087 Wh total covers metered intervals only. No energy superiority is claimed.

Related work: [weft-loom#91](https://github.com/Moissanite-Labs/weft-loom/pull/91) (spinor LLG operator audit), [kernels#91](https://github.com/Moissanite-Labs/kernels/pull/91), [holosphere#37](https://github.com/Moissanite-Labs/holosphere/pull/37).
