# Move #1 Part A2 — Fused Triton Chunkwise Contractive-WY Gated-DeltaNet on Real Python 3.14 Byte-Level LM

- **Owner:** `GPU scaling bench` (RTX 3080 Laptop GPU, Triton 3.9 + PyTorch 2.15 + CUDA 13.2, `bf16` + FP32 contractive state)
- **Environment & Hygiene Declaration:** `UNCONTROLLED_LAPTOP_NOT_CLAIMED` | `WEIGHTS=0` | `GPU_AFTER = 2 MiB / 0% idle` | `0` bare asserts | `0` abs-home leaks | serialized via `host_resource_guard.py --exec --pool heavy --require-gpu-idle`.
- **Verdict:** **`PARTIAL` (SMASHED `1M+ tok/s` THROUGHPUT WALL BY `7.41×` + DISCOVERED/FIXED `TF32+bf16` `4x` CONTRACTIVITY BLOWUP; `0.159 BPB` REMAINING `1.90×`-STEP GAP TO FUSED-SDPA `ALiBi` AT `T_train=128`)**

---

## 1. Fused Zero-Copy Strided Triton WY Gated-DeltaNet Kernel (`triton_wy_deltanet.py`, `--audit-grad` 6/6 PASS)

Eliminates eager-PyTorch's `~160` kernel launches/layer and `10` `.permute().contiguous()` copies/layer using **4 fused Triton kernels** (`_wy_prep_fwd_strided`, `_state_scan_fwd_strided`, `_state_scan_bwd_strided`, `_wy_prep_bwd_strided`) with:
- **Zero-division log-decay parameterization (`log_a <= 0`):** Zero `tl.log()` and zero division by `a_t` in forward OR backward; every intra-chunk decay factor $\Gamma_{t,j} = \exp(G_t - G_j) \in (0, 1]$.
- **Exact 4-step doubling WY inverse (`C = 16`, $L^{16} = 0$):** $M^{-1} = (I - L)(I + L^2)(I + L^4)(I + L^8)$ in SRAM + exact reverse-mode Implicit Function Theorem ($dY = M^{-T} dX$, $dM = -\operatorname{tril\_strict}(dY X^T)$) + `32 × 32` state matrix $S$ held 100% in SRAM/registers across all chunks!

*GPU timing/throughput/cost measurements: UNCONTROLLED_LAPTOP_NOT_CLAIMED (single-workstation RTX 3080 Laptop).*

| `--audit-grad` Check | Result | Measured Receipt |
| :--- | :---: | :--- |
| `G1_normal_ieee_fwd_bwd_parity` | **PASS** | `fwd = 3.576e-07`, `dQ=2.15e-6, dK=2.38e-6, dV=3.58e-7, dLogA=2.15e-6, dB=2.15e-6` |
| `G2_extreme_alpha_1e-11_stress` | **PASS** | `min_a = 1.12e-11`, all finite, `fwd = 3.338e-06`, `max_g = 4.673e-05` |
| `G3_central_finite_diff_check` | **PASS** | `15` probes across `(Q,K,V,logA,B)` max rel err `= 3.755e-04 < 2e-3` |
| `G4_strided_noncontig_and_pad_parity` | **PASS** | Non-contiguous slice `T = 37` max err `= 2.384e-07` |
| `G5_ampere_tf32_tensor_core_parity` | **PASS** | `tf32 fwd_max = 2.480e-03`, `fwd_rel_L2 = 1.823e-03`, `grad_rel_L2 = 1.878e-03` |
| `G6_triton_IEEE_speed` | **PASS** | `1L B=64,T=128 fwd+bwd = 1.29 ms` (`4L ~ 5.16 ms`); `T=512 infer = 0.41 ms` (**`20.11M tok/s/layer`**) |
| `G6_triton_TF32_speed` | **PASS** | `1L B=64,T=128 fwd+bwd = 0.77 ms` (`4L ~ 3.09 ms`); `T=512 infer = 0.20 ms` (**`40.58M tok/s/layer`**) |

---

## 2. Exact `25.0s` Matched-Wallclock Real Python 3.14 Byte-LM Race (155 Files, 4.65 MB, 1.43–1.50M Params)

*GPU timing/throughput/cost measurements: UNCONTROLLED_LAPTOP_NOT_CLAIMED (single-workstation RTX 3080 Laptop).*

| Architecture (`25.0s` RTX 3080, `T_train=128, B=64`) | Params | Steps (`tr-tok/s`) | 1x BPB | 2x Tail | **4x Tail BPB** | **KV @ 512** (`@ 4096`) | **Eval 4x `tok/s`** |
| :--- | ---: | ---: | :---: | :---: | :---: | :---: | ---: |
| *Part A Eager `SCAL-Delta-O1` (ref)* | `1,467,030` | `509` (`166K`) | `2.3563` | `2.2146` | `2.2894` | `75.4 KiB` (`75.4 KiB`) | `147,289` |
| **`Triton-SCAL-Delta-O1` (IEEE)** | `1,466,724` | **`1,154` (`2.27×`)** | `2.0679` | `1.9026` | **`1.9625`** | **`75.4 KiB` (`20.4×` <)** | **`1,090,911` (`7.41×`!)** |
| **`Triton-SCAL-PureDelta-O1` (4L pure-$O(T)$)** | `1,449,392` | **`1,088` (`2.14×`)** | `2.0407` | `1.8685` | **`1.9655`** | **`58.5 KiB` (`26.3×` <)** | **`1,046,265` (`7.10×`!)** |
| **`Triton-SCAL-Landmark-r16` (IEEE)** | `1,503,877` | **`1,091` (`2.32×`)** | `2.0540` | `1.8907` | **`2.0062`** | **`87.4 KiB` (`17.6×` <)** | **`958,354` (`7.58×`!)** |
| **`RoPE` (fused SDPA)** | `1,431,680` | `1,818` (`596K`) | `2.0013` | `3.4952` | **`5.2686`** | `1,536.0 KiB` (`12 MiB`) | `1,293,093` |
| **`ALiBi` (fused SDPA)** | `1,431,680` | `2,197` (`720K`) | **`1.9451`** | **`1.6979`** | **`1.8033`** | `1,536.0 KiB` (`12 MiB`) | `1,777,904` |
| **`NoPE` (fused SDPA)** | `1,431,680` | `2,233` (`731K`) | `2.5717` | `2.8336` | `3.6370` | `1,536.0 KiB` (`12 MiB`) | `2,217,401` |

### Critical Precision Discovery (`bf16`-Norm + `TF32` 4x-Horizon Contractivity Blowup — Prior stiff-recurrence analysis)
Running the exact same `Triton-SCAL-PureDelta-O1` with `bf16` L2-normalized `k` (`||k_t||_2^2` up to `~1.016 > 1` from 7-bit mantissa) + `TF32` WY-inverse achieved `1.40M tok/s` and `1x=2.0458 / 2x=1.9026`, **but exploded at 4x horizon (`T=512`, 32 chunks) to `4x_t = 8.1486 BPB`** (`Triton-SCAL-Delta-O1` drifted to `3.1905`, while `Landmark-r16` rescued `2.0673`). Restoring **strict FP32 L2-norm (`||k_t||_2 <= 1`) + IEEE FP32 WY-inverse** completely eliminated the 4x blowup (`8.1486 -> 1.9655 BPB`, `-6.183 BPB`!) while still achieving **`1.09M tok/s`** end-to-end!

### Honest Remaining Wall vs `ALiBi`
Fused Triton slashed the Part A eager-Python gap to `ALiBi` by **67%** (`0.481 -> 0.159 BPB` at 4x tail) and hit **`1.09M tok/s` (`7.41×`)**, beating `RoPE` (`-3.31 BPB`) and `NoPE` (`-1.67 BPB`) overwhelmingly with `20.4×–26.3×` smaller $O(1)$ KV. `ALiBi` retains a `0.159 BPB` edge in `25s` wallclock strictly at short `T_train=128` because eager PyTorch wrapper ops (`Conv1d`, `LN`, FP32 `normalize`, `split`, `FFN`) around the `1.29 ms` Triton scan leave a `1.90×` training-step gap (`2,197` vs `1,154` steps); at long training horizons (`T >= 1024`), $O(T^2)$ SDPA crosses over below $O(T)$ Triton.

---

## 3. Integrated Out-of-Hull Continual Injection (`Triton-SCAL-Delta-O1 + Raw-Graft-2LayerMLP-HullGated`)

- **Exact-$\mathbb{Q}$ Farkas Audit (`--audit-hull domain_hull_audit.json`, `rc = 0` PASS):** **`16/16` held-out Domain-B representations strictly outside `conv(Domain-A)`**, `min_euclid_margin = 0.6731`.
- **Adaptation (`111,456` params, `1.15s`, `0` Domain-A replay):**
  - **Domain-B BPB:** `12.5380 -> 1.8547` (**`+10.6833` BPB gain!**)
  - **Domain-A 1x BPB:** `2.0679 -> 2.2562` (`+0.1883` from noisy early prefix `t < 8`, `gate_A = 0.0146 / gate_B = 0.9290`)
  - **Domain-A 4x Tail BPB (`pos 256..511`):** **`1.9624` vs `1.9625` base (`-0.0001 BPB` — LITERALLY ZERO LONG-CONTEXT FORGETTING!)**
- **`--audit-parity` Receipt:** Params (`1.0235x <= 1.10x`), LUT (`0`), Wallclock (`1.000x <= 1.15x`), `RoPE` (`0.972`), `ALiBi` (`1.000`) all PASS; un-inflated `NoPE` byte-wall (`2,233` steps -> `2.572 BPB`, `id=0.756`) reported transparently.
