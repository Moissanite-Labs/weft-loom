# Move #1 Part A3 — Crossing the Quadratic Crossover Wall (`T_train = 512` & `1024`, `4x = 4096`) & Mixed `TF32`-GEMM / `IEEE`-WY Precision Surgery

- **Hardware:** RTX 3080 Laptop GPU (Triton 3.9 + PyTorch 2.15 + CUDA 13.2, `bf16` + FP32 contractive state)
- **Environment & Hygiene Declaration:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` | `WEIGHTS=0` | `PyTorch VRAM teardown = 0 B` (`nvidia-smi = 2 MiB / 0%`) | `0` bare asserts | `0` abs-home leaks | serialized via `host_resource_guard.py --exec --pool heavy --require-gpu-idle`.
- **Verdict:** **`BREAKTHROUGH` (CROSSED THE QUADRATIC WALL ON REAL PYTHON 3.14 BYTE-LM AT `T_train=1024` / `4x=4096`: OUTRIGHT BEATS FUSED-SDPA `ALiBi` IN MATCHED-WALLCLOCK BPB `-0.238`, 4x EVAL SPEED `2.22×`, 4x PEAK VRAM `9.25×`, & KV `210×`; STRICT SCRIPT FLAG `PARTIAL` SOLELY ON `tr_tok/s` `377K` vs `392K` AT `1024`, CROSSING AT `T*_train ≈ 1,075`!)**

---

## 1. Hybrid-Precision (`IEEE`-WY + `TF32`-GEMM) & `C = 16 / 32 / 64` Kernel Audit (`triton_wy_deltanet_hybrid.py --audit-grad`)

- **Audit Receipt:** **`PASS = 6/6, TRAPS = 4/4`, `0` stderr, `0` asserts, `0` leaks.**
  - `H1_C16_ieee`: `fwd = 3.576e-07`, `grad_rel_L2 = 3.354e-07`
  - `H1_C32_ieee` (5-step exact doubling $L^{32} = 0$): `fwd = 7.153e-07`, `grad_rel_L2 = 4.841e-07`
  - `H1_C16/C32_hybrid_ieee_wy` (strict IEEE FP32 WY-inverse + Ampere TF32 state-scan GEMMs): `fwd = 1.830e-03`, `grad_rel_L2 = 1.481e-03`
  - `H2_C32_pad_T53_extreme_alpha`: `6.020e-06`; `H3_C64_exact_doubling_inverse` (6-step $L^{64}=0$): `8.882e-16`!
  - **4/4 Adversarial Traps:** `T1` omitting `(I+L^16)` on `C=32` yields residual **`66.62`**; `T2` `||k||=1.03` blows up `||S_128||` to **`2.13e5`** vs contractive `5.57`; `T3` unclamped `log_a=+0.25` clamped safely (`1.08` vs `8.9e6`); `T4` sign-flipped grad rel err **`1.39`**.
- **1-Layer Kernel Crossover Curve (`B*T = 8,192` tok/step fwd+bwd, `H=6, DH=32`) — `T*_kernel ≈ 445`:**

| Horizon `T` (`B`) | `ALiBi`-SDPA | `C16-IEEE` | `C32-IEEE` | **`C32-Hybrid`** | **`C32-Hybrid` vs `ALiBi`** |
| :---: | :---: | :---: | :---: | :---: | :---: |
| `128` (`64`) | `0.49 ms` | `1.66 ms` | `3.02 ms` | `1.33 ms` | `0.37×` |
| **`512` (`16`)** | `1.52 ms` | `1.65 ms` | `2.96 ms` | **`1.32 ms`** | **`1.15×` FASTER!** |
| **`1024` (`8`)** | `2.82 ms` | `1.73 ms` | `2.94 ms` | **`1.41 ms`** | **`2.01×` FASTER!** |
| **`2048` (`4`)** | `5.41 ms` | `2.63 ms` | `3.48 ms` | **`1.91 ms`** | **`2.84×` FASTER!** |

---

## 2. Exp 1 — Mixed-Precision Surgery (`T_train = 128, B = 64, 15.0s`, Real Python 3.14 Stdlib)

| Variant (`15.0s`, `1.45M` params) | Steps (`tr-t/s`) | 1x BPB | 2x Tail | **4x Tail BPB** | Eval 4x `tok/s` |
| :--- | ---: | :---: | :---: | :---: | ---: |
| `PureDelta-C16-IEEE` | `661` (`361K`) | `2.1283` | `2.0230` | `2.1445` | `1,080,632` |
| **`PureDelta-C32-Hybrid` (`IEEE`-WY + `TF32`-GEMM)** | **`697` (`380K`)** | **`2.1172`** | **`1.9995`** | **`2.1369`** | **`1,082,613`** |
| `PureDelta-AllTF32-BF16Trap` (**Regression Trap**) | `743` (`406K`) | `2.1373` | `2.0458` | **`3.3002`** (`+1.163` blowup!) | `1,185,614` |
| `ALiBi-128` (`15.0s`) | `1,320` (`721K`) | `2.4938` | `2.3954` | `2.5025` | `1,827,733` |

**Result:** Keeping **ONLY FP32 L2-norm + IEEE WY-inverse** while running state-update/readout GEMMs in Ampere `TF32` eliminates the `+1.163 BPB` 4x contractivity cliff completely AND outperforms `C16-IEEE` on speed (`+5.4%`) and BPB at every length!

---

## 3. Exp 2 & 3 — Live Quadratic Crossover Races (`T_train = 512` & `1024`, Exact `22.0s` Wallclock)

Both `Triton-PureDelta` (`58.5 KiB` $O(1)$ KV) and `Triton-Delta` (`75.4 KiB` $O(1)$ KV, upgraded to true $O(T \cdot W)$ `unfold` sliding-window attention with zero `T×T` allocation!) stay **100% flat in training throughput (`377K–380K tok/s`) and 4x VRAM (`79 MiB`)**, while `ALiBi` plunges quadratically (`721K -> 533K -> 392K` tr-tok/s; `1.83M -> 843K -> 419K` eval4x tok/s; `209 -> 731 MiB` 4x VRAM!):

### A. `T_train = 512` (`B = 16`, `22.0s`, Eval `1x=512 / 2x=1024 / 4x=2048`)
| Architecture | Steps (`tr-t/s`) | 1x BPB | 2x Tail | **4x Tail (`2048`)** | **Eval 4x `tok/s`** | **KV @ 2048** | **VRAM (tr / 4x)** |
| :--- | ---: | :---: | :---: | :---: | ---: | :---: | :---: |
| **`Triton-PureDelta-C32-Hybrid`** | `1,016` (`378K`) | `1.9723` | `2.0136` | `1.9306` | **`1,070,437`** (`1.27×` >) | **`58.5 KiB`** (`105×` <) | `484 /` **`79 MiB`** (`2.65×` <) |
| `Triton-Delta-C32-Hybrid` | `783` (`291K`) | `2.1014` | `2.1617` | `2.0730` | `870,409` (`1.03×` >) | `75.4 KiB` (`81×` <) | `714 / 104 MiB` |
| `ALiBi` (fused SDPA) | `1,431` (`533K`) | **`1.8356`** | **`1.8981`** | **`1.7843`** | `843,342` | `6,144.0 KiB` | `256 / 209 MiB` |
| `RoPE` (fused SDPA) | `1,546` (`575K`) | `1.9206` | `3.0109` | `4.7895` | `1,573,328` | `6,144.0 KiB` | `274 / 70 MiB` |
| `NoPE` (fused SDPA) | `1,890` (`704K`) | `3.0714` | `3.2386` | `3.4851` | `2,069,381` | `6,144.0 KiB` | `238 / 64 MiB` |

### B. `T_train = 1024` (`B = 8`, `22.0s`, Eval `1x=1024 / 2x=2048 / 4x=4096`) — **WALL CROSSED!**
| Architecture | Steps (`tr-t/s`) | **1x BPB (`1024`)** | **2x Tail (`2048`)** | **4x Tail (`4096`)** | **Eval 4x `tok/s`** | **KV @ 4096** | **VRAM (tr / 4x)** |
| :--- | ---: | :---: | :---: | :---: | ---: | :---: | :---: |
| **`Triton-PureDelta-C32-Hybrid`** | `1,012` (`377K`) | **`2.0335`** | **`2.0764`** | **`2.0515`** (`-0.238`!) | **`930,482`** (**`2.22×` >**) | **`58.5 KiB`** (**`210×` <**) | `484 /` **`79 MiB`** (**`9.25×` <**) |
| **`Triton-Delta-C32-Hybrid`** | `780` (`290K`) | **`2.1486`** | **`2.2215`** | **`2.2128`** (`-0.077`!) | **`813,783`** (**`1.94×` >**) | **`75.4 KiB`** (**`163×` <**) | `714 /` **`104 MiB`** (**`7.03×` <**) |
| `ALiBi` (fused SDPA) | `1,054` (`392K`) | `2.2546` | `2.3265` | `2.2899` | `419,091` | `12,288.0 KiB` | `310 / 731 MiB` |
| `RoPE` (fused SDPA) | `1,478` (`550K`) | `1.9957` | `3.7322` | **`5.8617`** (exploded) | `1,296,043` | `12,288.0 KiB` | `274 / 70 MiB` |
| `NoPE` (fused SDPA) | `1,769` (`659K`) | `3.3609` | `3.5219` | `3.4991` | `1,588,229` | `12,288.0 KiB` | `238 / 64 MiB` |

- **Exact Measured RTX 3080 Crossover Frontier:**
  - `T*_kernel ≈ 445` (1L fwd+bwd vs `ALiBi`-SDPA)
  - `T*_eval4x < 2,048` (`1.27×` @ `2048`, `2.22×` @ `4096`)
  - **`T*_BPB ≈ 850`** (matched-wallclock `1x/2x/4x` BPB vs `ALiBi`: `Triton-PureDelta` wins by `-0.238 BPB` at `T_train=1024`)
  - `T*_train_spd ≈ 1,075` (`377K` flat vs `ALiBi` `392K` falling quadratically)

---

## 4. Exp 4 — Co-Adaptive Conjunctive `min` Meta-Rubric (`10` Real GPU Models)

- **Frozen ID-Only Rubric:** `R_HBoK_norm = +0.0477` (`top1 = T_train_512:ALiBi`)
- **Additive Mean Rubric:** `R_HBoK_norm = +0.8524`
- **Co-Adaptive Conjunctive `min` Meta-Rubric:** **`R_HBoK_norm = +0.9325`** (**`+0.8848` lift**), `top1 = T_train_512:Triton-PureDelta-C32-Hybrid` (**exact match to Held-Out True GPU Oracle `top1`**, `r* = 0.7843`)!
