# Report: dilated operator, adaptive gamma, and mixed graph routing

## Summary

Three preregistered experiments tested whether architectural changes improve sequence model training. The dilated operator carried most of the NLL gain. The adaptive gyroscopic preconditioner optimized modal contraction exactly but failed the end-to-end gate. The typed graph router passed all correctness and latency gates.

The original GPU execution harness was sealed under preregistration digest `860f36c7c41f94bae254f97582e08fcd73d7746d65be2ab0d9d02e14aee1e7d6` before any experiment ran. The seal covered 100 of 100 replay mutations on the original host.

This public package ships the scrubbed datasets, the exact algebraic proof, the standalone typed graph router, and the offline verifier. The verifier runs with `WEIGHTS=0`, uses zero host-specific data paths, and needs only the Python standard library.

## E1: the dilated operator carries most of the NLL gain

Four arms were trained with matched parameter counts (464,130 each). BlockBase uses a dense kernel K = aI + bJ. The three dilated arms share L = aI - diag(b)S_d with grounded delays d in {1, 2, 4, 8}.

| Arm | Wiki NLL at 64 / 128 / 256 | Train ms/step | Train tok/J |
|---|---|---:|---:|
| BlockBase | 2.41346 / 2.44270 / 2.45820 | 20.25 | 1,952 |
| DilatedDiff | 2.16220 / 2.14315 / 2.12260 | 50.58 | 714 |
| DilatedInertial | 2.15120 / 2.13219 / 2.11230 | 41.33 | 864 |
| DilatedUnderdamped | 2.15825 / 2.13807 / 2.11891 | 41.99 | 833 |

Diffusion minus BlockBase averaged -0.25125 / -0.29956 / -0.33560 nats at lengths 64 / 128 / 256. The operator gate requires both long-length deltas below zero on every seed. All three seeds passed. **Operator: PASS.**

Critical inertia (BAOAB) minus diffusion averaged -0.01100 / -0.01095 / -0.01030. The inertia gate requires one of four criteria on all three seeds: NLL delta at most -0.02 at both long lengths, parity gain at least +0.05 at both, 15% fewer train ticks, or 15% lower train wall time. No criterion held on all seeds.

The predictive-match falsification (all seeds within both margins) also failed because seed 16061 cleared -0.02 at both long lengths. **Inertia: PARTIAL.**

## E2: optimal modal contraction

For a, c > 0 define q = c^2(a^2 + b^2), U = 1 + q + q*gamma^2, and A = a - b*gamma. The midpoint iteration uses B = I + gamma*J and the Cayley transform M = (I - cBK)(I + cBK)^{-1}. Its squared modulus is

rho_gamma^2 = (U - 2cA) / (U + 2cA).

Minimizing over gamma gives the unique optimum

gamma* = -b*u / (a + sqrt(a^2 + b^2*u)),  where u = (1+q)/q.

The exact proof represents x + y*sqrt(D) as a pair of Fractions and verifies the rationalization, root sign, stationarity, strict improvement, global optimality, and Cayley denominator identity across 144 nonzero-skew and 16 zero-skew cases. Taking z = 0 in the global optimality identity proves rho_*^2 < rho_0^2 for every nonzero skew.

| Regime / arm | b/a | gamma | rho | Train ticks | Wiki 256 | Oscillator 256 |
|---|---:|---:|---:|---:|---:|---:|
| L Base | 0.192 | 0 | 0.515 | 177,929 | 2.47034 | 0.34496 |
| L Fixed | 0.192 | -2 | 0.517 | 184,375 | 2.46532 | 0.33159 |
| L Adaptive | 0.192 | -0.897 | 0.473 | 159,744 | 2.46411 | 0.57703 |
| H Base | 1.627 | 0 | 0.607 | 264,135 | 2.45295 | 0.51474 |
| H Fixed | 1.631 | -2 | 0.246 | 96,946 | 2.45918 | 0.30908 |
| H Adaptive | 1.625 | -1.402 | 0.170 | 85,730 | 2.46268 | 0.46405 |

The H WrongSign arm was rejected as an iterative solver: 96.63% of sampled modes had rho >= 1. A preregistered diagnostic applied one raw step followed by a direct residual correction. All 16,128 such solves are marked as rescued. No converged H WrongSign speed or NLL claim is made.

The adaptive gate requires, on every seed: H setup-inclusive train time at most 0.80x baseline, NVML tokens per joule at least 1.20x, and maximum absolute Wiki and oscillator test NLL drift at most 0.005 across all lengths. All speed and energy comparisons passed. The drift gate failed on all three H seeds (0.01345, 0.32149, 0.18285). **Adaptive: FALSIFIED.**

## E3: pre-sync routing and mixed queries

The host examines typed headers before any GPU cue read. Four serialization modes were tested: S_perm (edge order shuffled), S_relabel (node labels permuted), S_interleave (noise tokens interleaved), and S_mixed_batch (all three combined with text rows in one padded slab).

| Seed | Standalone ms/batch | Routed ms/batch | Overhead | Structured correct | Path pair contrasts |
|---|---:|---:|---:|---:|---:|
| 16007 | 15.972 | 16.442 | +2.94% | 1,536/1,536 | 512/512 |
| 16033 | 15.842 | 15.440 | -2.54% | 1,536/1,536 | 512/512 |
| 16061 | 16.244 | 15.789 | -2.80% | 1,536/1,536 | 512/512 |

Each of S_perm, S_relabel, S_interleave, and S_mixed_batch scored 1,152 of 1,152. BagPool (1-nearest training token histogram) scored at most 20.31% on any cell, within the 50% null bound. The 384 distinct path pairs yielded 1,536 of 1,536 correct two-answer contrasts. All 768 word contrasts passed. All 34,603,008 FP32 logit values matched standalone byte-for-byte. **E3: PASS.**

The standalone CPU verifier in this package regenerates the graph fixtures deterministically, executes all queries on CPU, and independently verifies every witness certificate. It confirms the serialization invariance property: permuting edge order, relabeling nodes, or interleaving noise tokens does not change the structured answer.

## Energy telemetry

| Metered phase | Mean W | Tokens/J | Wh |
|---|---:|---:|---:|
| E1 training | 56.76 | 936.29 | 3.7331 |
| E1 decode | 42.36 | 1.56 | 0.5485 |
| E2 training | 51.33 | 1,887.62 | 3.7033 |
| E2 decode | 50.05 | 2.63 | 0.6489 |
| E3 standalone | 70.18 | 1,821.72 | 0.5996 |
| E3 routed text | 69.30 | 1,859.74 | 0.5873 |
| E3 structured | 33.81 | 60,279.18 | 0.0507 |
| E3 mixed | 72.04 | 5,764.66 | 0.3404 |

One NVIDIA GeForce RTX 3080 Laptop GPU. NVML board telemetry can repeat hardware-averaged values. Trapezoids include board idle draw and exclude CPU, system power, and wall losses. Metered phases consumed an estimated 10.212 Wh. Continuous traces including warmup and evaluation integrate to 13.218 Wh.

## Verification

The offline verifier (`verify_study.py`) independently checks four things.

1. The exact Q(sqrt(D)) algebraic proof across 160 cases (144 nonzero + 16 zero skew).

2. All E1, E2, E3, and energy summary metrics recomputed from the CSV tables, with Law-4 verdicts matching the sealed decisions.

3. Live CPU execution of the typed graph layer: 144 cells across 3 seeds, 4 depths, 3 tasks, and 4 serialization modes. All 4,608 answers correct, all witnesses verified, all 2,304 contrast pairs confirmed, BagPool null bound at most 50%.

4. 93 adversarial mutations across algebraic, CSV, gate-logic, graph-witness, energy, and source categories. All 93 rejected, zero survived.

Run `sha256sum -c SHA256SUMS` then `python3 -I -B verify_study.py`. The three isolated interpreter modes (`-I -B`, `-I -O -B`, `-I -B -W error`) produce byte-identical output.

## Limits

The backbone changed between the original paired-lane construction and this study, so E3 timing is not a direct estimate of synchronization cost alone. General parsing and adversarial malformed inputs remain untested. The graph router handles the tested query grammar only. NVML board power excludes CPU and wall-plug losses. Different window sets at different sequence lengths limit within-arm length comparisons in E1.
