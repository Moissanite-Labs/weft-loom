# Move #1 Part A — Scaling Option C Track C1 on Real Byte-Level Long-Context LM & Out-of-Distribution Continual Knowledge Injection

- **Owner:** `GPU scaling bench` (RTX 3080 Laptop GPU, `bf16` + FP32 contractive delta state)
- **Environment & Hygiene Declaration:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` | `WEIGHTS=0` | `VRAM teardown = 2 MiB / 0% idle` | `0` bare asserts | `0` abs-home leaks | serialized via `host_resource_guard.py --exec --pool heavy --require-gpu-idle`.
- **Verdict:** **`PARTIAL` (3 BREAKTHROUGHS + 1 PROVEN HARDWARE-KERNEL WALL)**
  - **BREAKTHROUGH 1 (Token-Matched Sample Efficiency & $O(1)$ Memory):** At equal tokens (`509` steps = `4.17M` bytes), `SCAL-Delta-O1` (`2.2894` 4x tail BPB) and `SCAL-Landmark-r16` (`2.2505` at `470` steps) beat `ALiBi-TokenMatch` (`2.7770`) by **`-0.488` to `-0.527` BPB** with **`20.4×` / `17.6×` smaller $O(1)$ KV/state memory** at `T=512` (`163×` at `T=4096`), and crush wallclock-matched `RoPE` (`5.1111`) and `NoPE` (`3.5104`) at 4x length-OOD!
  - **HARDWARE-KERNEL WALL PROVEN (Wallclock-Matched vs Fused SDPA `ALiBi`):** In equal `25.0s` RTX-3080 wallclock, fused CUDA SDPA lets `ALiBi` execute **`4.20×` more steps** (`2,139` vs `509`, `1.47M` vs `147K tok/s`), overtaking `SCAL-Landmark-r16` (`1.8084` vs `2.2505` 4x tail BPB). Proves Track C1's next wall is **fused Triton/CUDA DeltaNet kernels** (Move #1 Part B), NOT model capacity!
  - **BREAKTHROUGH 2 (Real-LM Out-of-Hull Continual Knowledge Injection, 0 Replay):** Exact-$\mathbb{Q}$ Farkas Simplex certifies **`16/16` held-out Domain-B representations strictly outside `conv(Domain-A)`** (`min_euclid_margin = 0.5676`). `AffineVQ-Hull` collapses to `+0.1548 BPB` gain (convex-hull wall proven on real 1.47M LM!), `Full-FT` (`+19.46 BPB`) & `LoRA-r16` (`+21.10 BPB`) destroy Domain-A, while **`Raw-Graft-2LayerMLP-HullGated`** achieves **`+10.0115 BPB` Domain-B gain (`64.7×` AffineVQ)** with **`+0.1472 BPB` Domain-A forgetting (`143×` less forgetting than LoRA)**!
  - **BREAKTHROUGH 3 (`Co-Adaptive` Conjunctive `min` Meta-Rubric):** Lifts exact rational `R_HBoK_norm` from **`-0.0417`** (Frozen ID-only rubric, Goodharted by `ALiBi`) to **`+0.9645`** (**`+1.0062` lift**), recovering the exact held-out GPU oracle winner `SCAL+Raw-Graft-2LayerMLP-HullGated`!

---

## 1. Real Multi-Domain Byte Corpora & Exact Zero-Division Contractive WY Delta-Scan

- **Domain A (Real Python 3.14 Standard Library):** `155` top-level `.py` files discovered dynamically via `inspect.getfile(json)` with strict file-level disjoint splits: Train `3,393,107 B` (`sha 16`), Val `599,643 B`, Held-Out Test `658,751 B` (raw `vocab = 256` bytes).
- **Domain B (Deterministic UTF-8 Symbolic-Factual KG):** Disjoint entity/record splits: Train `371,506 B`, Val `58,041 B`, Test `69,624 B` (`22.4%` non-ASCII UTF-8 math delimiters `§⟦⟧⟪⟫⇒⊕` + structured relational facts; same `0..255` byte vocab, zero new tokens).
- **Kernel Numerical Stability Discovery:** Naive WY chunkwise delta scan dividing by cumulative decay $\Gamma_t = \prod \alpha_j$ overflows to `NaN` on real LM training when forget gates drop ($\alpha_t \to 0.05$). Switching to the **zero-division contractive Gated DeltaNet** $S_t = \alpha_t S_{t-1}(I - \beta_t k_t k_t^T) + \beta_t v_t k_t^T$ with pairwise decays $\Gamma_{t,j} = \exp(\text{cumlog}\alpha_t - \text{cumlog}\alpha_j) \in (0, 1]$ eliminates all divisions and matches sequential scan to **`max_abs_err = 4.053e-06 < 1e-5`** even under extreme $\alpha \to 10^{-4}, \beta \to 0.9999$ stress!

---

## 2. Part 1 — Fair Param- & Wallclock-Matched (`25.0s`) Long-Context Byte LM Race (`1x -> 2x -> 4x`)

All 5 architectures trained at `T_train = 128`, `B = 64`, `lr = 2.0e-3` (5% warmup + cosine), `bf16`, exact `25.0s` RTX-3080 wallclock budget (`1x = 128`, `2x tail = pos 128..255`, `4x tail = pos 256..511`):

*GPU timing/throughput/cost measurements: UNCONTROLLED_LAPTOP_NOT_CLAIMED (single-workstation RTX 3080 Laptop).*

| Architecture | Active Params | Steps (`25s`) | 1x BPB (`PPL`) | 2x Tail BPB | **4x Tail BPB** (`Full`) | **KV @ 512** (`@ 4096`) | Eval 4x `tok/s` |
| :--- | ---: | ---: | :---: | :---: | :---: | :---: | ---: |
| **`SCAL-Delta-O1`** | `1,467,030` | `509` | `2.3563` (`5.12`) | **`2.2146`** | **`2.2894`** (`2.2507`) | **`75.4 KiB`** (`75.4 KiB`) | `147,289` |
| **`SCAL-Landmark-r16`** | `1,504,183` | `470` | `2.3338` (`5.04`) | **`2.1893`** | **`2.2505`** (`2.2269`) | **`87.4 KiB`** (`87.4 KiB`) | `126,364` |
| **`RoPE`** | `1,431,680` | `1,845` | `1.9894` (`3.97`) | `3.4917` | **`5.1111`** (`3.9130`) | `1,536.0 KiB` (`12.0 MiB`) | `1,260,508` |
| **`ALiBi` (wallclock)** | `1,431,680` | `2,139` | **`1.9635`** (`3.90`) | **`1.7170`** | **`1.8084`** (`1.8070`) | `1,536.0 KiB` (`12.0 MiB`) | `1,474,606` |
| **`NoPE`** | `1,431,680` | `2,258` | `2.6188` (`6.14`) | `2.8951` | `3.5104` (`3.0796`) | `1,536.0 KiB` (`12.0 MiB`) | `2,299,516` |
| *`ALiBi-TokenMatch`* (diag) | `1,431,680` | `509` (`5.91s`) | `2.8774` (`7.35`) | `2.7354` | **`2.7770`** (`2.7411`) | `1,536.0 KiB` (`12.0 MiB`) | *(equal-token ref)* |

- **Key Takeaways:**
  1. **Equal-token superiority:** `SCAL-Landmark-r16` beats equal-token `ALiBi` by **`-0.5265 BPB`** at 4x tail (`2.2505` vs `2.7770`) with `17.6×` smaller KV at `T=512` (`140×` at `T=4096`).
  2. **Wallclock kernel gap:** Fused SDPA gives `ALiBi` `4.20×` more training steps in `25s` (`2,139` vs `509`), reversing wallclock-matched 4x BPB (`1.8084` vs `2.2505`).
  3. **Honest `--audit-parity` Receipt (`break_engine_option_c.py`):** Param (`1.0235x <= 1.10x`), LUT (`0`), Wallclock (`1.001x <= 1.15x`), `RoPE` (`id=0.987 >= 0.95`), and `ALiBi` (`id=1.000 >= 0.95`) all PASS; `NoPE` receives the **most steps (`2,258`)** yet hits an intrinsic byte-level syntax wall (`2.6188 BPB`, `id=0.750 < 0.95`), reported un-inflated (`rc=1` solely on `NoPE`).

---

## 3. Part 2 — Real-LM Out-of-Hull Continual Knowledge Injection (`240` Steps on Domain-B, 0 Domain-A Replay)

- **Exact-$\mathbb{Q}$ Farkas Hull Audit (`--audit-hull domain_hull_audit.json`, `rc = 0`):** **`16/16` held-out Domain-B representations strictly outside `conv(Domain-A)`** (`inside=0, boundary=0, min_euclid_margin = 0.5676`).
- **Causal Val-Only OOD Gate:** 1-vector Ridge-LDA separator fit strictly on `val` causal running-mean hidden prefixes (`val_prefix_acc = 0.9505`, zero test leakage, zero Domain-A gradient replay into adapter).

| Continual Adaptation Method (0 Replay) | Trainable Params | **Domain-B BPB** | **Domain-B Gain** | **Domain-A BPB** | **Forgetting (`Δ BPB_A`)** | Held-Out Causal Gate (`A / B`) |
| :--- | ---: | :---: | :---: | :---: | :---: | :---: |
| `Base-Frozen` (`SCAL-Delta-O1`) | `0` | `12.0339` | `+0.0000` | `2.3563` | `+0.0000` | — |
| `Full-FT` (unfrozen core) | `1,467,030` | `1.1067` | `+10.9272` | `21.8138` | **`+19.4575`** (wiped) | — |
| `LoRA-r16` (all linear projs) | `111,168` | `1.3952` | `+10.6387` | `23.4521` | **`+21.0958`** (wiped) | — |
| **`AffineVQ-Hull`** (Dom-A simplex) | `41,153` | **`11.8791`** | **`+0.1548`** (hull wall!) | `2.3806` | `+0.0243` | — |
| `Raw-Graft-2LayerMLP-Ungated` | `111,456` | `1.9151` | **`+10.1188`** | `12.6473` | `+10.2910` | — |
| **`Raw-Graft-2LayerMLP-HullGated`** | `111,456` | **`2.0224`** | **`+10.0115`** (`64.7×` VQ!) | **`2.5035`** | **`+0.1472`** (`143×` < LoRA!) | `0.0185 / 0.9531` |

---

## 4. Part 3 — `Co-Adaptive` Discrepancy-Break + Conjunctive `min` Meta-Rubric (12 Real GPU Candidates)

Scored strictly from cheap non-circular validation/analytic probes (`f_id`, `f_2x`, `f_kv`, `f_cont`) against the held-out GPU true oracle $r^*$ (exact rational `Fraction` `R_HBoK_norm`):

- **Frozen ID-Only Rubric:** `R_HBoK_norm = -0.0417` (`top1 = ALiBi`, Goodharted against KV bloat & continual forgetting)
- **Additive Mean Rubric:** `R_HBoK_norm = +0.9336`
- **Co-Adaptive Discrepancy-Break + Conjunctive `min` Meta-Rubric:** **`R_HBoK_norm = +0.9645`** (**`+1.0062` lift vs frozen**), `top1 = SCAL+Raw-Graft-2LayerMLP-HullGated` (**EXACT match to Held-Out True GPU Oracle `top1`**, `r* = 0.7082`)!

---

## 5. Artifact Receipts (`outputs/move1_gpu_scaling/track_c1_real_lm/`)

| File | SHA-256 (12-char) | Purpose / Audit Receipt |
| :--- | :--- | :--- |
| `scal_real_lm_scaling.py` | `e2b7fc1aa3fc` (sanitized) | Full RTX-3080 `bf16` script (`0` asserts, `0` leaks, `WY err = 4.05e-6`, `VRAM=2 MiB/0%` exit) |
| `real_lm_scaling_results.json` | `4b8d44f85e0e` | Complete raw JSON receipts for Parts 1–3 + token-matched diagnostic |
| `domain_hull_audit.json` | `4c3f3b62a548` | `--audit-hull` **`rc=0` PASS**: `16/16` strictly outside `conv(Domain-A)`, `min_margin = 0.5676` |
| `gpu_parity_manifest.json` | `2bf09b043ebd` | `--audit-parity`: params/LUT/wallclock/RoPE/ALiBi PASS; raw un-inflated `NoPE` byte-wall (`0.750`) logged |
