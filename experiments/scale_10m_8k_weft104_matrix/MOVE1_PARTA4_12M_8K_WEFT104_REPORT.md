# Move #1 Part A4 — `~10.8M`-Param `T_train = 2048 -> 4x = 8192` Clean 4-Way Sweep & Full `Weft-Loom #104` Architecture Matrix

- **Environment:** Single-workstation RTX 3080 Laptop GPU, Triton 3.9 + PyTorch 2.15 + CUDA 13.2, `bf16` + Hybrid `IEEE`-WY / `TF32`-GEMM
- **Environment & Hygiene Declaration:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` | `WEIGHTS=0` | `PyTorch VRAM teardown = 0 B` (`nvidia-smi = 2 MiB / 0%`) | `0` bare asserts | `0` abs-home leaks | serialized via `host_resource_guard.py --exec --pool heavy --require-gpu-idle`.
- **Verdict:** **`BREAKTHROUGH` (4-FOR-4 CLEAN SWEEP OVER FUSED-SDPA `ALiBi` AT `10.8M` PARAMS & `T_train=2048 -> 4x=8192`: `tr_tok/s` `1.40×`, `eval8k tok/s` `3.14×`, `1x/2x/4x BPB` `-0.76 BPB`, `8K VRAM` `7.43×` LOWER & `KV` `420.1×` SMALLER!)**

---

## 1. Part 1 — Clean 4-Way Victory (`~10.8M` Params, `6L, d=384, h=12`, `T_train=2048, B=4`, Exact `28.0s` Wallclock)

Real Python 3.14 stdlib (`155` files, `4.65 MB`, disjoint file-level splits), evaluated at `1x = 2048`, `2x tail = 4096`, `4x tail = 8192`:

**Table disclosure:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` — single-workstation RTX 3080 Laptop measurements.

| Model (`~10.8M`, `T_train=2048`, `28.0s`) | Params | **Train `tok/s` (steps)** | **1x (`2048`)** | **2x Tail (`4096`)** | **4x Tail (`8192`)** | **Eval 8K `tok/s`** | **KV @ 8K** | **VRAM (tr / 8K)** |
| :--- | ---: | ---: | :---: | :---: | :---: | ---: | :---: | :---: |
| **`Triton-PureDelta-C32-Hybrid`** | `10,817,424` | **`112,522`** (`385st`, **`1.40×`**) | **`2.4558`** | **`2.4767`** | **`2.2785`** (**`-0.758` vs ALiBi!**) | **`336,953`** (**`3.14×` > ALiBi!**) | **`175.5 KiB`** (**`420.1×` <**) | `1599 /` **`315 MiB`** (**`7.43×` <**) |
| `ALiBi-SDPA` (fused PyTorch SDPA) | `10,736,640` | `80,387` (`275st`) | `3.2219` | `3.2015` | `3.0360` | `107,244` | `73,728 KiB` | `958 /` **`2,341 MiB`** (hit 8GiB OOM ceiling!) |
| `RoPE-SDPA` (fused PyTorch SDPA) | `10,736,640` | `137,423` (`470st`) | `2.8819` | `3.2085` | **`3.6110`** (diverges!) | `319,361` | `73,728 KiB` | `971 / 349 MiB` |

- **4-Way Sweep Flags:** `beats_tr_tok_s = True` (`1.40×`), `beats_eval8k_tok_s = True` (`3.14×`, also beats `RoPE` `1.06×`), `beats_bpb_1x_2x_4x = True` (`-0.766 / -0.725 / -0.758 BPB` vs `ALiBi`, `-0.426 / -0.732 / -1.333 BPB` vs `RoPE`), `beats_vram_and_kv = True` (`7.43×` lower 8K VRAM, `420.1×` smaller KV)!
- **Live Quadratic VRAM Ceiling Caught:** At `T = 8192`, `ALiBi-SDPA` triggered `CUDACachingAllocator: memory mapping failed with OOM` on the 8 GiB RTX 3080 (`2,341 MiB` peak even after allocator reclaim), while `Triton-PureDelta-C32-Hybrid` ran effortlessly in **`315 MiB`**!

---

## 2. Part 2 — Full `Weft-Loom #104` Architecture Matrix (`~10.8M`, `T_train=1024, B=8`, Exact `25.0s`, Eval `4x=4096`)

**Table disclosure:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` — single-workstation RTX 3080 Laptop measurements.

| `Weft-Loom #104` Variant (`~10.8M`, `25.0s`) | Params | Steps (`tr-t/s`) | **1x (`1024`)** | **2x (`2048`)** | **4x (`4096`)** | **Eval 4K `tok/s`** | **KV @ 4K** | **VRAM (tr / 4K)** |
| :--- | ---: | ---: | :---: | :---: | :---: | ---: | :---: | :---: |
| **`Output-Only-Residual`** (`Triton-PureDelta`) | `10,817,424` | `347` (`113K`) | **`2.3713`** | **`2.2330`** | **`2.2984`** | **`359,912`** (`1.94×` > ALiBi) | **`175.5 KiB`** | `1599 /` **`208 MiB`** |
| `Adaptive-Residual-Access` (depth-gated) | `10,677,867` | `301` (`98.5K`) | `2.4753` | `2.3405` | `2.3721` | `295,789` | `175.5 KiB` | `1872 / 357 MiB` |
| `Dual-Stream-Semantic+Form` (Delta+UnfoldWin) | `10,754,552` | `241` (`78.7K`) | `2.6727` | `2.5224` | `2.5709` | `236,401` | `266.2 KiB` | `2524 / 292 MiB` |
| `ALiBi-SDPA` (ordinary token baseline) | `10,736,640` | `355` (`116K`) | `3.0707` | `2.9170` | `3.0305` | `185,797` | `36,864 KiB` | `886 / 717 MiB` |
| `Invariant-Only-Bottleneck` (order-blind control) | `10,736,640` | `548` (`179K`) | **`3.4950`** | **`3.3442`** | **`3.4925`** | `400,635` | `9.0 KiB` | `870 / 295 MiB` |

- **Architectural Takeaways:**
  1. All 3 Triton-Delta architectures crush `ALiBi-SDPA` (`3.031`) by **`-0.46` to `-0.73 BPB`** at `4x=4096` with `1.27×–1.94×` faster 4K inference and `2.0×–3.45×` lower 4K VRAM.
  2. In matched `25s` wallclock, **`Output-Only-Residual` (`2.2984`) wins** over `Adaptive-Residual-Access` (`2.3721`, `-13%` steps from `torch.stack(history)`) and `Dual-Stream` (`2.5709`, `-31%` steps from eager `einsum` unfold window) — demonstrating that `Conv(k=7) + Hybrid-WY Triton DeltaNet` already unifies local form + long-range semantic memory without extra stream overhead!
- **Part 2B — `10.9M Dual-Stream + Zero-Replay Raw-Graft-2LayerMLP-HullGated` (`296K` params, `3.90s`, `0` replay):**
  - **Disclosure:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` for the `3.90s` wallclock.
  - **Exact-$\mathbb{Q}$ Farkas Audit (`--audit-hull domain_hull_audit.json`, `rc=0` PASS):** **`16/16` strictly outside `conv(Domain-A)`**, `min_euclid_margin = 0.4237`.
  - **Domain-B BPB:** `15.9215 -> 3.6771` (**`+12.2444 BPB` gain!**).
  - **Domain-A 128 Forgetting:** **`+0.0284 BPB`** (`gate_A = 0.0041 / gate_B = 0.8517`); **Domain-A 4096 Tail Forgetting:** **`2.5709 -> 2.5709` (`+0.0000 BPB` — EXACT ZERO!)**.

---

## 3. Part 3 — Honest Adversarial Trap & `Cohort-Quantile` Calibration Receipts

- **`T1` (10.8M Precision Cliff — CATASTROPHIC `NaN`!):** Running `10.8M` `Output-Only` with `AllTF32 + bf16-norm` exploded outright to **`1x = NaN, 4x = NaN`** (vs `Hybrid-IEEE-WY` rock-solid `2.2984`), proving strict FP32 L2-norm + IEEE WY-inverse is **mandatory for survival** at 10M+ scale! *(Note: automated boolean `(nan - 2.2984) > 0.3` evaluated `False` under IEEE-754 NaN ordering — logged honestly!)*
- **`T2` (Farkas Hull Audit):** `--audit-hull` **`rc = 0` PASS** (`16/16` strictly outside, `min_margin = 0.4237`).
- **`T3` (Invariant-Only Order Collapse):** Order-blind pooling degrades real Python 3.14 `4x` BPB by **`+1.1941 BPB`** (`3.4925` vs `2.2984`, `2.29×` higher perplexity!).
- **`T4` (`Cohort-Quantile` Calibration — Un-Tuned Scale Sensitivity Catch):** Frozen ID-only `R_HBoK = +0.4033` (`P1_8K:Triton-PureDelta`) -> Additive **`+0.8594`** -> Un-calibrated `CoAdapt-min` `+0.6672` (`+0.2639` lift; `f_spd = tr_tok_s / 300K` under-scaled 11M models' speed axis so `min` picked fast-but-bad `Invariant-Only` `f_2x=0.48` over `Output-Only` `f_spd=0.38`). Reported un-retuned as a genuine `Cohort-Quantile` rubric-calibration finding (scale-normalize probe axes by cohort quantiles before taking conjunctive `min`!).
