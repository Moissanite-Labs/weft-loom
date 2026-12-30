# Signed equilibrium, typed graph layer and spectral observer: sealed GPU report

**No promotion.** The signed solver lost training efficiency. The graph layer solved every structured query but narrowly missed its text latency gate. The observer improved both pooled scores with too few joint window wins. Two failed graph attempts also prevent an all-attempts host compliance claim.

| Sealed test | Law-4 | Decisive result |
|---|---|---|
| Signed equilibrium | **FALSIFIED** | +9.30% train time and −12.36% train tokens/J vs Base. Zero seeds cleared both 15% thresholds. |
| Invariant graph | **PARTIAL** | 3,456/3,456 stressed answers and 1,152/1,152 stressed path pairs correct. Text overhead reached 15.38% on one seed. |
| Spectral observer | **PARTIAL** | Joint KL and NLL wins in 2/3 sources, 14/24 windows vs M2 and 11/24 vs the null. Both window gates required 18. |

[Preregistration](PREREGISTRATION.json) sealed 2026-12-30 07:30:44 UTC, before the first guard launch at 07:30:51 UTC. SHA-256 `86c17e9c2e60666764e317344b8d263415605d7ba2ddc228a9f22ceecc7c8a63`. No tuning or edits to sealed code. E1 and E2 use held-out seeds 14011, 14029 and 14057. E3 retains the original three corpus seeds and targets. These are three linked experiments with distinct models and token units.

The graph layer and observer were evaluated separately.

The published [preregistration](PREREGISTRATION.json) is a de-identified re-issue: internal system, host path and vendor identifiers were generalized, and its own seal appears in [PREREGISTRATION.sha256](PREREGISTRATION.sha256). The hash quoted above belongs to the original sealed file, which is withheld because it names internal systems. Every numeric threshold, seed, gate and result file is byte-exact.

## 1. The gyro sign matters, but −2 does not accelerate this model

Four 128-wide implicit blocks use causal four-head attention to form the drive and a learned operator on 64 real pairs. All arms have 464,386 parameters. Each of 128 AdamW updates mixes 16 WikiText-2 and 16 synthetic sequences of length 64. Timing includes operator construction, both solves, per-tick checks and optimizer steps after two discarded warm-ups.

Decode grows a single prefix greedily for 64 steps, recomputing context. Times exclude model creation and loading.

| Arm | Train ms/step | Decode ms/token | Train forward / adjoint ticks | Wiki test NLL at 64 / 128 / 256 | Train / decode tokens/J |
|---|---:|---:|---:|---:|---:|
| Base | 15.218 | 6.052 | 21,760 / 21,566 | 2.497207 / 2.499363 / 2.492206 | 2,394 / 2.915 |
| Signed | 16.633 | 6.031 | 23,040 / 23,040 | 2.497209 / 2.499368 / 2.492211 | 2,098 / 2.964 |
| WrongSign | 30.938 | 12.349 | 62,987 / 63,363 | 2.497205 / 2.499359 / 2.492204 | 1,163 / 1.509 |
| InertialWave | 32.863 | 14.008 | 32,696 / 31,234 | 2.347623 / 2.330761 / 2.310669 | 993 / 1.287 |

Times and NLL are three-seed means. Ticks sum across seeds. Efficiencies divide total tokens by total joules. Wiki scores are nats per UTF-8 byte on disjoint official splits, with 256 test windows at 64 and 64 each at 128 and 256. All arms got **100% at all three lengths** on the marked first/last bit XOR among random bits, 512 trials per seed and length. Attention can access both markers.

This saturated test cannot distinguish long-range transport mechanisms.

| Seed | Signed train time / efficiency vs Base | Decode time / efficiency | Δ test NLL at 64 |
|---|---:|---:|---:|
| 14011 | +10.07% / −33.42% | −13.00% / +16.57% | +0.00000769 |
| 14029 | +19.83% / −11.70% | +19.07% / −8.80% | +0.00000436 |
| 14057 | −0.19% / +9.15% | −1.59% / −2.59% | −0.00000765 |

Signed beat WrongSign on training ticks and both wall times for every seed. The largest NLL increase was 0.00000769 against a 0.01 limit. The gate required −15% time and +15% efficiency in both phases on every seed. Signed used **6.36% more** training ticks than Base.

### Mechanism

With $J(x,y)=(-y,x)$, $K=aI+bJ$, $a=1+0.05\tanh u$ from the first token and $b=0.19+0.07\tanh v$ from the current token, midpoint dynamics solve $x'=B(r-Kx)$ with $B=I+\gamma J$. The adjoint solves $y'=B^\top(g-K^\top y)$, yielding $\bar r=y$ and $\bar K=-yx^\top$ before parameter contraction. For $c=0.65/2$ and $q=c^2(a^2+b^2)$ the exact modal contraction is

$$
\rho_\gamma^2=\frac{1-2c(a-\gamma b)+(1+\gamma^2)q}{1+2c(a-\gamma b)+(1+\gamma^2)q},
\qquad
\rho_{-2}<\rho_0\iff b/a>2q/(1+q).
$$

At $a=1,b=0.19$, the crossover is 0.19729. Signed had mean $b/a=0.19136$. On the first test minibatch across blocks and seeds, mean $\rho$ was 0.51175, 0.51582 and 0.76741 for Base, Signed and WrongSign. Peak values were 0.53091, 0.56094 and 0.82907. The signed drift increases real damping, but the midpoint denominator also depends on squared frequency. The learned skew was constrained positive by design.

This result concerns that range and step size.

The wave arm changes the equilibrium itself. Its grounded directed operator is $L=aI-\operatorname{diag}(b)S_d$ with zero-padded causal delays $d=1,2,4,8$. Each lane has $\lambda_{\min}=a$ by triangularity, $\chi=J_{\rm wave}=1$ and $\eta=2\sqrt a$. Zero-temperature BAOAB integrates $\ddot x+\eta\dot x+Lx=r$ with the transpose operator for the adjoint.

The NLL reduction of 0.14958 at 64 merits an operator-matched control. This comparison cannot isolate inertia from the added links.

All 19,200 monitored solves reached relative Frobenius residual below $10^{-4}$ by tick 44 of 64. Every one of 439,110 ticks was checked. Maximum state norm divided by RHS norm was 1.52603 under a bound of 4. The largest relative implicit VJP discrepancy on the separate small FP64 direct check was 0.000325. Stopping uses a whole-batch residual.

Tick selection can depend on later positions in teacher-forced batches, even with causal operators. [E1 rows](E1.csv) and [tick profiles](E1.json).

## 2. The incidence layer survives serialization

A two-layer causal Transformer and a mean-pool head trained on canonical graphs and WikiText-2/MBPP continuation batches. Neural and both routed arms share the same trained backbone. Batches carry one type at a time. The surface control recognizes sorted triples with source zero and falls back to Neural otherwise.

The test permutes triples nontrivially, moves the root by bijection or inserts real held-out bytes between triples. These stresses deliberately break its assumptions.

| Arm | Canonical | Permute | Relabel | Interleave | Text / graph tokens/J |
|---|---:|---:|---:|---:|---:|
| Neural | 18.92% | 18.84% | 18.32% | 19.36% | 84,431 / 57,630 |
| SurfaceRouter | 100% | 18.84% | 18.32% | 19.36% | 71,669 / 18,561 |
| InvariantGraphLayer | 100% | 100% | 100% | 100% | 72,711 / 18,547 |
| BagPool | 18.58% | 18.58% | 18.58% | 13.19% | 420,830 / 216,964 |

The parser lifts triples into sparse source and destination indices. GPU relaxation uses $d'_v=\min(d_v,\min_{u\to v}(d_u+w_{uv}))$ with unit costs for reachability. It checks all edge inequalities and tight incoming edges for each reachable non-source vertex. Positive weights imply strict descent to the source.

The $S_4$ executor follows the directed word, checks the visited path and reverses the product with inverses. A verified answer $k$ enters the residual as $\tanh z+2e_k$. Exactness comes from explicit types, deterministic execution and this bounded readout.

At each depth 4, 8, 16 and 32, each task has 16 test pairs per seed. For the two path tasks, $(u,v,w),(x,y,z)$ become $(u,y,w),(x,v,z)$. The CPU replay checks vertex and edge counts, every in/out degree, weights, serialized token histogram and reference answers. Distance labels must flip parity and scoring requires the **full distance**. The word control swaps adjacent noncommuting factors.

Pair members have identical bags and different answers, so BagPool can get at most one right. Its maximum cell accuracy was 50%. The 384 distinct path pairs each have three stressed renderings. Each cleared both-answer contrast. The graphs are constructed lane and word families, with no claim for arbitrary graph parsing.

The routed and Neural text logits were identical. Wiki and Python NLL were 2.63696 and 3.40670 nats/byte. Overheads including GPU cue inspection were **15.378%, 14.602%, 14.817%**. Pooled overhead of 14.933% cannot override the first seed. [Cell results](E2.csv) and [predictions and witness flags](E2.json).

## 3. Spectral correction improves pooled means but misses consistency

On the frozen offline LFM3-1.7B, all nine BF16 teacher, Raw and M2 logit hashes matched the prior cold receipts. Exactly 153 scale tensors changed from Raw to M2. The WikiText-2, MBPP and Ibn al-Baytar plans each used 48 training windows, skipped the eight validation windows and evaluated eight untouched test windows with reset caches and a fresh model load per arm.

The 1,536 targets used cached batch-four decoding and 64-row full-vocabulary head chunks. These are previously benchmarked windows, held out from this fit. Scores are forward KL / target NLL in nats per token.

| Source | Raw | M2 | SpecDeconv | Permuted | Joint wins vs M2 / null |
|---|---:|---:|---:|---:|---:|
| Wiki | .096659 / 4.168622 | .071866 / 4.097393 | .071576 / 4.093959 | .071760 / 4.095711 | 4 / 5 |
| Python | .127753 / 1.952337 | .109159 / 1.902641 | .108508 / 1.904713 | .109761 / 1.899127 | 2 / 1 |
| Arabic | .296039 / 6.232057 | .259315 / 6.174329 | .250697 / 6.150066 | .260514 / 6.167016 | 8 / 5 |
| Pooled | .173484 / 4.117672 | .146780 / 4.058121 | .143594 / 4.049579 | .147345 / 4.053952 | 14 / 11 |

M2 reproduced the 15.39% KL reduction. SpecDeconv reduced KL a further **2.17%** and NLL by **0.008542**. Arabic supplied 90.16% of the net KL decrease. The null lost the pooled KL gain but retained some NLL benefit. A general anisotropy advantage remains unproven.

For each 32-channel group, $X=[z,h_{-4}]$ stacks the M2 final state and fourth-from-last feed-forward input. Let $E=z-z_{\rm teacher}$, $n=3072$, $C=X^\top X/n$, and $(U,\Lambda)$ be its leading 16 eigenpairs. With $\lambda=0.01\operatorname{tr}(C)/64$ the fitted residual and correction are

$$
D=XB,\quad B=U(\Lambda+\lambda I)^{-1}U^\top X^\top E/n,\quad
P=D^\top D/n,\quad R=(E-D)^\top(E-D)/n,
$$

$$
\hat z=z-XB(P+R+\delta I)^{-1}P,\qquad \delta=10^{-5}\operatorname{tr}(P+R)/32.
$$

In whitened coordinates the gains are eigenvalues of $(P+R+\delta I)^{-1/2}P(P+R+\delta I)^{-1/2}$. The matched null permutes both taps together and inverts that permutation at the output, preserving the correction spectrum.

For baseline logits $\ell$, change $d$, teacher distribution $p$, target $y$ and $A=\log\sum_i e^{\ell_i+d_i}-\log\sum_i e^{\ell_i}$, the exact shifts are

$$
\Delta{\rm KL}=A-p^\top d,\qquad
\Delta{\rm NLL}=A-d_y,\qquad
\Delta{\rm NLL}-\Delta{\rm KL}=p^\top d-d_y.
$$

Isotropic shrinkage $d=-\alpha\ell$ can penalize a confident correct token. Suppressing large noise modes alone gives no guarantee on $d_y$. Python illustrates the split with mean $A=-0.070713$, $p^\top d=-0.070063$, $d_y=-0.072784$. KL fell 0.000650 while NLL rose 0.002071.

The identity explains the tradeoff without attributing causality to an earlier model. [Per-window decomposition](E3.csv) and [fit diagnostics](E3.json).

## Energy and operational record

One RTX 3080 Laptop GPU, PyTorch 2.15.0+cu132, CUDA 13.2, Triton 3.9.0. Each launch used [guard.sh](guard.sh) with a 10 GiB host floor, idle GPU check, 900-second timeout, shared host exclusion lock and workspace-local writable metadata. Offline throughout. No Lean build, weight export or remote write. First measured worker start through final teardown spanned 200.67 s including retries and gaps.

| Metered work | Mean W | J/token | Tokens/J | Wh |
|---|---:|---:|---:|---:|
| E1 Base train | 56.22 | .00041776 | 2,393.73 | .091260 |
| E1 Signed train | 58.69 | .00047670 | 2,097.75 | .104137 |
| E1 Base decode | 56.68 | .343047 | 2.915 | .018296 |
| E1 Signed decode | 55.95 | .337418 | 2.964 | .017996 |
| E2 Neural text | 51.53 | .00001184 | 84,431 | .012937 |
| E2 Invariant text | 52.06 | .00001375 | 72,711 | .015022 |
| E2 Invariant graph | 72.56 | .00005392 | 18,547 | .005958 |
| E3 Raw | 70.12 | .433749 | 2.305 | .185066 |
| E3 M2 | 72.31 | .430183 | 2.325 | .183545 |
| E3 SpecDeconv | 72.66 | .434611 | 2.301 | .185434 |
| E3 Permuted | 71.74 | .429604 | 2.328 | .183298 |

[All arm totals](ENERGY.csv) and [99 synchronized intervals](NVML_TELEMETRY.json) include `nvml_avg_power_w`, `energy_j_per_tok`, `energy_tok_per_j` and `energy_wh_run`. E1 counts training input positions or new decode bytes. E2 counts text targets or all serialized graph input tokens. E3 counts predicted tokens including receiver and head work, excluding fitting and scoring.

The observer readout processes collected hidden states in a batch. The cached body uses the local PyTorch convolution fallback. Cold intervals may include startup effects.

Direct `libnvidia-ml` background polling every 10 ms, synchronized endpoints and trapezoidal integration gave at least 97.28 Hz per metered interval. Continuous traces averaged 87–96 Hz. Gross GPU board energy includes idle draw, with **no idle subtraction**. It excludes host and mains energy. Hardware power updates can lag and repeat, especially in the shortest graph intervals of roughly 8 ms.

Sampling frequency does not imply equal sensor bandwidth. Clocks, thermals and run order limit efficiency comparisons.

| Completed run | Continuous Wh | Peak allocated / reserved / board GiB | Live bytes at teardown | Post-exit MiB |
|---|---:|---:|---:|---:|
| E1 | .957080 | .075 / .129 / .630 | 0 | 2 |
| E2 | .107608 | .084 / .146 / .648 | 0 | 2 |
| E3 | 1.211562 | 3.509 / 3.613 / 4.112 | 0 | 2 |

**Operational exception.** Two earlier E2 attempts stopped when a BagPool graph interval lacked an interior sample. Exception frames retained 47,755,264 allocated bytes through each cleanup check. Both exited nonzero, then returned to 2 MiB. Both attempt logs remain excluded from this release. Both retries used identical sealed code. Continuous measurements include loading, evaluation and gaps inside each trace.

Completed traces total 2.27625 Wh, rising to 2.42401 Wh with failed attempts. [Stage verdict](STAGE1_VERDICT.json) records the cleanup failure across attempts and blocks promotion.

## Audit and next steps

[Verification](R4.json) replayed the 17 external file hashes, 2,768 byte spans, 192 tokenized plan windows, graph fixtures, certificate outcomes, timing, energy, gate logic and CSVs. All three isolated modes had empty stderr and identical stdout SHA-256 `a75a7e1e6075dc293cc7e874b117a6c1bf53ee2e76da68f94ba6c62e6d053b9f`. Each rejected 53 semantic mutations and 33 changed source buffers. R4 checks CPU evidence replay.

It does not establish repeatability of GPU training or energy measurements.

From this directory, `sha256sum -c SHA256SUMS` checks the artifact set. Run `python3 -I -B run_r4.py` for the standalone fresh-clone replay; it needs only the Python standard library. The active session log, raw power traces and transient caches are excluded from the manifest.

| Moissanite-Labs repository | Next falsifiable change |
|---|---|
| `weft-loom` | Keep Base as default. Compare first-order and BAOAB solvers on the **same** directed operator. Test a training-only skew criterion on fresh seeds and parity with multiple unmarked flips. |
