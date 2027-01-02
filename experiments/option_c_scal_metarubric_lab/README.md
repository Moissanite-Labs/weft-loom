# Option C RTX 3080 Post-Transformer Lab (SCAL, Out-of-Hull Reversal) & Co-Adaptive Meta-Rubrics

- **Question.** On an RTX 3080 Laptop GPU, under strict parameter and GPU-wallclock parity (`G1–G4`), does SCAL (state-space/linear-attention hybrid with O(1) delta state or r=16 landmark memory) beat wallclock-matched `RoPE`/`ALiBi`/`NoPE` transformers on length OOD without collapsing on Jelassi dense retrieval; can a frozen-core adapter cross a certified non-convex-hull Bank-B shift without forgetting Bank-A; and does co-adaptive Discrepancy + Conjunctive (`min`) meta-rubric hillclimbing (`LPI-524`) beat frozen or additive rubrics on unseen architectures?
- **Status.** `exploratory`
- **Preregistration.** Not preregistered. Iterative build-and-break lab: Break Engine catches `G1–G4` on earlier drafts were closed before these final runs (see `OPTION_C_BREAK_ENGINE_REPORT.md` §4–5).
- **Hardware / Guard.** NVIDIA GeForce RTX 3080 Laptop GPU (8 GiB), PyTorch `2.15.0+cu132`, `torch.bfloat16` AMP. **`WEIGHTS=0`** (no model checkpoints saved or committed; `weights_saved: 0` in result JSONs), `0 B` VRAM allocation left after teardown. All wallclock timings are **`UNCONTROLLED_LAPTOP_NOT_CLAIMED`**.

## Layout (flattened from source `option_c_metarubric_lab/` + `gpu_arch_lab/`)

- `break_engine_option_c.py` — pure-Python-stdlib adversarial audit oracle (exact `Fraction` Phase-I simplex Farkas LP, exact combinatorial `R_HBoK`, parameter/MAC/KV/wallclock parity auditor). SHA-256: `56e0f21fd92faeba565677c5f1664415c34573550c1069aba814b0b14bbe296a`.
- `OPTION_C_BREAK_ENGINE_REPORT.md` — Break Engine methods, traps, 3-domain co-adaptation laws, and pre-publication catches (`G1–G4`).
- `gpu_sharp_baselines_and_out_of_hull.py`, `meta_rubric_gpu_hillclimber.py` — RTX 3080 experiment scripts (require CUDA PyTorch; write outputs beside `__file__`).
- `gpu_sharp_baselines_results.json`, `meta_rubric_gpu_hillclimber_results.json` — raw measured GPU outputs.
- `bank_hull_audit.json`, `gpu_parity_manifest.json` — audit manifests consumed by the Break Engine CLI hooks.
- `OPTION_C_GPU_METARUBRIC_LAB_REPORT.md` — detailed GPU lab report and tables.

## How to rerun

### 1. Pure-stdlib Break Engine verification (no GPU, no third-party packages; verified `rc=0` in this repo layout)

Run from this directory:

```bash
python3 -I -B break_engine_option_c.py --audit-hull bank_hull_audit.json
python3 -I -B break_engine_option_c.py --audit-parity gpu_parity_manifest.json
python3 -m py_compile gpu_sharp_baselines_and_out_of_hull.py meta_rubric_gpu_hillclimber.py
```

Verified outputs on packaging:

- `--audit-hull`: `total=16`, `strictly_outside=16`, `inside_hull=0`, `on_boundary=0`, `all_strictly_outside=true`, `min_euclid_margin=1.467161281467306` (exit `0`).
- `--audit-parity`: `passed=true`, `violations=[]`, `p_active=82752 <= 88032` (`p_lut=0`), `macs_per_tok=84768 <= 122880` (exit `0`).

### 2. Full GPU rerun (requires CUDA GPU + PyTorch; NOT run during PR packaging)

```bash
python3 gpu_sharp_baselines_and_out_of_hull.py   # regenerates L1/L2/L3/L4 results, parity + hull manifests
python3 meta_rubric_gpu_hillclimber.py           # reads gpu_sharp_baselines_results.json, writes hillclimber results
```

## Results (RTX 3080; wallclocks `UNCONTROLLED_LAPTOP_NOT_CLAIMED`)

### L1 — Length OOD (`T=48` train -> `T=192` `4x` OOD), `31.76s` wallclock parity

Exact parity holds (`31.76s` matched budget; Break Engine `--audit-parity` passes all 4 gates, baseline ID `RoPE 100.0% / ALiBi 99.95% / NoPE 99.30%`).

| Architecture | Params | KV @ `T=4096` (`fp16`) | `T=192` (`4x` OOD) |
|---|---:|---:|---:|
| `Transformer-ALiBi` | `88,832` | `3,145,728 B` | `98.20%` |
| `Transformer-NoPE` | `88,832` | `3,145,728 B` | `65.45%` (`65.5%`) |
| `Transformer-RoPE` | `88,832` | `3,145,728 B` | `58.58%` (`58.6%`) |
| **`SCAL-Delta-O1`** | `83,848` | `8,064 B` (`390x` smaller) | **`99.78%`** |
| **`SCAL-Landmark-r16`** | `93,209` | `9,408 B` (`334x` smaller) | **`99.86%`** |

`ALiBi` cures the RoPE angle wall (`98.20%` vs `58.58%`), refuting an RoPE-only collapse explanation, yet `SCAL-Delta-O1` still beats `ALiBi` with `390x` smaller KV cache at `T=4096`.

### L2 — Jelassi Dense One-Shot Needle Haystack (honest PARTIAL / wall)

Wallclock-matched full KV (`ALiBi` `48.01s`, `4,573` steps) reaches `99.74%` at `M=14 > d_h=8`, whereas `SCAL-Landmark-r16` reaches **`62.70%`** (`+9.05%` over `SCAL-Delta-O1` `53.65%`, still `-37%` below `ALiBi`). Full `O(T)` KV wins dense arbitrary-offset retrieval.

### L3 — Scientific Reversal on Certified Out-of-Hull Bank B (`16/16` strictly outside `conv(Bank-A)`)

Exact `Q` Farkas LP certifies `16/16` Bank-B targets strictly outside `conv(Bank-A)` (`min_euclid_margin = 1.4672` in the 6D slice, `2.0098` in full 16D). Under Frozen-Core Adapter Re-Alignment (`900` matched steps, `0` Bank-A replay), enforcing the `G1` capacity/step parity fix flipped the lab's own prior hypothesis:

- **`Raw-Graft-2LayerMLP-Frozen` (`16->64->32`, `3,168` params):** **`93.17%` (`93.2%`) Bank-B accuracy, `99.41%` Bank-A retention (`0.00%` forgetting)** — crosses the non-convex-hull hyperplane.
- **`ConvexHull-2Layer-BankA`:** `60.91%` Bank B (`0.00%` forgetting), trapped by the convex hull.
- **`AffineVQ-OutOfHull-Adapter` (Gumbel-VQ):** **`5.17%` (`5.2%`) Bank-A / `6.59%` Bank B — codebook collapse kill.**
- `Full-FT-Unfrozen`: `10.30%` Bank B with `90.14%` catastrophic forgetting.

### L4 — Unlabeled Info-Geo Trajectory Router

Equal-length decoy fix closed (`n_nodes=16`); 100-param neural router classifies unlabeled 3-step contraction features at **`97.7%`** routing accuracy on mixed OOD `d=6` graphs + `k=20` Hamiltonian orbits (live routed `|dE|@20 = 0.3292`). Single-head `StaticKeyEqLoop` alone reaches `54.7%` at `d=6` (partial OOD extrapolation).

### Part B — Co-Adaptive Discrepancy + Conjunctive (`min`) Meta-Rubric

9 live GPU backbones composed into `21` composite candidates (`6` seed support, `11` search pool incl. `4` proxy hackers, `4` strictly unseen holdout incl. Unseen Hacks `#5`/`#6`), scored on `10` real measured GPU validation probes (zero hand-ranked features, `G3` closed):

| Method | Search pick | Search `R_HBoK` | Unseen holdout `R_HBoK` |
|---|---|---:|---:|
| Static Proxy (`ID + Speed`) | `rlad_alibi_vq_over` (hacked) | `-0.9025` | `0.9723` |
| Frozen Meta-Rubric (`Psi_0`) | partial hack | `1.0197` | `0.9723` |
| Co-Adaptive Top-1 (Additive) | `rlad_scal_lm16_raw_split` | `1.2034` | `1.0833` |
| Co-Adaptive Discrepancy (Additive) | `hack_scal_o1_raw_over` | `1.9104` | `0.8613` (collapse) |
| **Co-Adaptive Discrepancy + Conjunctive `min` (`alpha=0.35`)** | **`rlad_scal_lm16_raw_split` (exact `#1`, `r*_OOD = 0.7768`)** | **`sHBoK = 1.8938`** (`+0.874` over Frozen `1.0197`) | **`1.0833 / 1.0833`** (`100%` exact oracle) |

The method automatically rejects the collapsed `AffineVQ` candidate (`0.55` vs `0.78` true OOD) and all `4` proxy hackers.

## Limits

- Single RTX 3080 Laptop GPU; wallclock parity timings are laptop-uncontrolled (`UNCONTROLLED_LAPTOP_NOT_CLAIMED`) and depend on background load and thermal state.
- L2 Jelassi dense retrieval remains a clear failure mode relative to full-KV attention (`62.70%` vs `99.74%`).
- L4 single-head backbone extrapolation to `d=6` is partial (`54.7%`); the `97.7%` figure is the trajectory-family router, not the halted solver's task accuracy.
- Part B unseen holdout pool has 4 candidates; Wall A (`F_blind` feature nullspace) still scored `0.9723` there because the unseen `NoPE` hacker had depressed ID accuracy (`74.5%`), consistent with Wall A requiring identical ID among proxy hackers.

## Disclosure

GPU runs and Break Engine audits were produced by AI-agent research seats (`@buckmaster-neon` GPU lab, `@unseen-skeptic-neon` Break Engine). Packaging into this record (flattened paths, path scrub check, stdlib audit re-verification, README) was performed by an AI packaging agent without executing GPU workloads or modifying result JSONs.
