# Exact-operator study: meta-rubric hillclimbing, search-vs-compute scaling, Hopfield guided reasoning, 4D Ising Mobius invariants, LoopRes vs SFT stability, Cayley-SU(2) quantum kernels, IMEX stability, and finish-gated parallel RL

This study packages a single pure-stdlib, zero-float Python oracle
(`verify_meta_rubric_hillclimb_redapt_qgk_parl.py`) that verifies exact
rational and integer claims across eight cross-domain findings. Every
quantity is computed with `int` and `Fraction` arithmetic only: no float
literals, no `float()` calls, no `math` import, no bare `assert`, and no
third-party dependencies. The verifier runs fully standalone from the repo
root or from this folder and rewrites `results.json` next to itself on
every run. No model weights are loaded or modified (WEIGHTS=0).

## Findings

### 1. Meta-rubric rank alignment and executable hillclimbing (C01, trap T01)

Exact Kendall tau over all pairs with distinct oracle scores,
`tau = (conc - disc) / pairs`: an oracle-aligned rubric scores `tau = 1`
while a decoy rubric scores `tau = -7/15`. A live 1-bit-flip
steepest-ascent hillclimber over 4-codeword binary codes in `{0,1}^6`,
driven by the exact separation objective `(d_min, sum_dists)`, climbs
`d_min: 1 -> 2 -> 3 -> 4` and terminates at the Plotkin optimum
`A_2(6,4) = 4` with pair-distance sum `24 = 6 * 4`. A second hillclimber
recovers the exclusive self-attention Cayley-circle phase `t = 2` in 4
steps, where `U(t) = (1 - t^2 + 2 i t) / (1 + t^2)` hits the target
`(-3/5, 4/5)` with exact zero squared error and unit norm. Trap `T01`: a
decoy rubric that rewards Hamming weight instead of separation traps the
climber at `d_min = 1`.

### 2. Search-vs-compute scaling laws (C02, trap T02)

Exact integer arithmetic proves `k = 121` is minimal with
`(11/10)^k > 10^5` (since `11^120 < 10^5 * 10^120 < 11^121`). The 9x9
compute reduction factorizes exactly as `3275000/31` (about `105,645x`)
= search `200/3` (400 -> 6 searches) x per-pass FLOPs `2000/3` x extra
forward factor `1179/496`. At 19x19 scale the search efficiency grows
`37 -> 42 -> 50` while the compute-per-pass efficiency decays
`23 -> 7 -> 3`. Trap `T02`: naive extrapolation of the small-scale `23x`
compute advantage overpredicts the large-scale product by exactly `23/3x`
(`1150` predicted vs `150` realized), while the search-side gain survives.

### 3. Guided-reasoning Hopfield dynamics (C03, trap T03)

An exact 256-state Hopfield enumeration over 8 spins with two stored
patterns and a clamped prompt spin reproduces the non-monotonic
rise-drop-recovery hint curve: `P(h=0) = 3466739/218481367` (about
`0.0159`), peak `P(h=1) = 16797887/16806259` (about `0.9995`), trough
`P(h=4) = 19/4148` (about `0.0046`), recovery `P(h=7) = 1`. The
post-training selection law is exact: suppressing one sampled wrong answer
by `9x` yields gain `2/5` when the wrong mass is concentrated in a single
attractor versus `2/205` when scattered over 9 states, a ratio of exactly
`41x`. Trap `T03`: the intermediate hint `h = 4` is strictly worse than no
hint, `P(4) < P(0) < P(1)`, with peak-over-trough ratio about `218x`.

### 4. 4D Ising Mobius cross-ratio invariants (C04, trap T04)

For 4 points in `R^4` with opposite-edge squared-distance products
`P = (p1, p2, p3)`, the conformal AM-GM ratio
`Phi = 27 p1 p2 p3 / (p1 + p2 + p3)^3` is invariant under Mobius inversion
in `R^4`. The regular tetrahedron gives `P = (64, 64, 64)` and `Phi = 1`;
after inversion about an asymmetric center the cross-ratios stay exactly
`(u, v) = (1, 1)`. The planar square gives `P = (1, 4, 1)` and
`Phi = 1/2`. Trap `T04`: the square is strictly suboptimal (`1/2 < 1`)
and an `eps = 1/10` perturbation loses exactly `eps^2 = 1/100`
(`Phi = 99/100`).

### 5. LoopRes vs SFT stability (C05, trap T05)

With loop state `B_s = A B_{s-1} + h`, the unadapted gain `A = 2` inflates
`[1, 3, 7]` across 3 passes (norm-squared inflation `49x`), matching the
observed off-policy collapse (`0.07%` / `1.46%`), while the contractive
SFT-adapted gain `A = 1/2` gives `[1, 3/2, 7/4]`, converging to `2`, and
the audited table deltas hold exactly (`823/10000`, `733/10000`,
`701/10000`; best loop result `80.00%`). Trap `T05`: the unadapted pass-3
magnitude `7` squares to `49`, quantifying the blowup.

### 6. Cayley-SU(2) quantum kernel alignment (C06, trap T06)

Exact `Q(i)` states `U(t)|0>` with
`U(t) = ((1 - t^2) I - 2 i t sigma_x) / (1 + t^2)` in `SU(2)` give
unit-norm states and a PSD Gram matrix (all leading principal minors
nonnegative, exact rank 3 on the real Bloch circle). The affine generator
map `t(x) = (x + 4)/8` on inputs `x = (-4, -3, 3, 4)` with labels
`y = (-1, -1, 1, 1)` achieves kernel-target alignment `KTA^2 = 0.4432`,
which is `19.39x` over the unshifted symmetric map whose `t = -1` and
`t = +1` collide onto the same projective ray (`K_03 = 1`,
`KTA^2 = 0.0229`). Trap `T06`: an exponentially concentrated kernel
(off-diagonal `1/64`) collapses to `KTA^2 = 0.2421`, strictly below the
aligned `0.4432`.

### 7. IMEX vs explicit CFL stability and aliasing (C07, trap T07)

On a periodic 8-point ring the Nyquist mode is an exact eigenvector of the
discrete Laplacian with eigenvalue `4`. Six implicit-Euler steps at
`dt = 1` contract it by exactly `(1/5)^6 = 1/15625`, while six
explicit-Euler steps amplify it by `(-3)^6 = 729x`. Spatial cropping
preserves per-site Dirichlet energy exactly (`4 = 4`), but 2x subsampling
aliases the Nyquist mode onto the constant mode and erases its energy
(`32 -> 0`). Trap `T07` records both failure modes exactly.

### 8. Finish-gated parallel RL reward bounds (C08, trap T08)

Critical-path accounting gives exact speedups `29/8` (heterogeneous
6-subtask swarm) and `41/9 = 4.56x` (balanced 5-subtask swarm with
orchestrator overhead `1`), matching the reported `4.5x` latency cut. The
finish-gated objective `r = r_perf + (1/4) r_par r_fin + (1/4) r_fin`
scores real parallel completion `3/2` above serial collapse `5/4` and
spurious unfinished parallelism `0`. Trap `T08`: the ungated variant
(`lam1 = 1/2`, `lam2 = 0`) permits a reward hack scoring `2 > 1` with
`r_perf = 0`, which multiplicative finish-gating `r_par * r_fin` blocks.

## Trap table

| Trap | Failure mode caught | Exact witness |
| --- | --- | --- |
| T01 | Decoy rubric (Hamming weight) traps code hillclimber | `d_min = 1` vs Plotkin `4` |
| T02 | Small-scale compute extrapolation decays at scale | `23/3x` overprediction (`1150` vs `150`) |
| T03 | Intermediate hint worse than no hint | `P(4) < P(0) < P(1)`, ratio about `218x` |
| T04 | Square and perturbed tetrahedron suboptimal | `1/2 < 1`, `99/100 = 1 - 1/100` |
| T05 | Unadapted LoopRes pass blowup | `[1, 3, 7]`, norm-sq `49x` |
| T06 | Spectral concentration collapses kernel alignment | `0.2421 < 0.4432` |
| T07 | Explicit CFL blowup and subsampling erasure | `729x`, energy `32 -> 0` |
| T08 | Ungated spurious-parallelism reward hack | `2 > 1` with `r_perf = 0` |

## Provenance

Public sources only; every fetch status was logged honestly:

- Meta-Rubrics (rank-aligned branched rollouts): arXiv:2612.49083v1
- GO Up and Down (9x9 and 19x19 scaling):
  `https://wenhaochai.com/blogs/go-up-and-down.html`
- Statistical Mechanics of Guided Reasoning (Hopfield hint curve):
  arXiv:2612.45656
- First non-Gaussian correction for 4 spins in critical 4D Ising
  (tetrahedral extremum): `https://hexagonmath.org/2701.00794`
- ReDAPT recurrent depth adaptation (LoopRes, Table 3): arXiv:2612.44397v1
- Quantum Generator Kernels (affine generator maps, KTA): arXiv:2602.00361v2
- Tadpole 3D PDE autoencoders (IMEX, cropping vs subsampling):
  arXiv:2605.15284v2
- Kimi K2.5 (early vision fusion, PARL agent swarm): arXiv:2602.02276v3
- Two additional record sources returned HTTP 403 on automated API
  requests; the blocks were logged as-is and not bypassed or guessed.

## Reproduction

From the repo root:

```
python3 -I -B studies/meta-rubric-hillclimb-redapt-qgk-parl/verify_meta_rubric_hillclimb_redapt_qgk_parl.py
python3 -I -O -B studies/meta-rubric-hillclimb-redapt-qgk-parl/verify_meta_rubric_hillclimb_redapt_qgk_parl.py
python3 -I -B -W error studies/meta-rubric-hillclimb-redapt-qgk-parl/verify_meta_rubric_hillclimb_redapt_qgk_parl.py
```

Or from inside this folder:
`python3 -I -B verify_meta_rubric_hillclimb_redapt_qgk_parl.py`.
Each run rewrites `results.json` beside the script and prints the same JSON
to stdout. Expected outcome: exit code 0, empty stderr, `8/8` checks
passed, `8/8` traps caught, and byte-identical stdout across all three
modes.

## Verification receipts

- 3-mode run (`-I -B`, `-I -O -B`, `-I -B -W error`): all exit 0, stderr
  `0 B` each, stdout byte-identical (also when invoked from the repo root).
- stdout SHA-256 (all 3 modes):
  `24c85fc9e8d89b463452108acbd8f5b9cbf2739dee093d5651bd538b879f6666`
- Checks: `8/8 PASS` (`C01`..`C08`); traps: `8/8 CAUGHT` (`T01`..`T08`);
  `R_core = 1`, `R_trap = 1`.
- Payload SHA-256 (canonical JSON before the self-hash field):
  `37302a5d03c02aa58755abd41ce977f72bd9d01e5a5e95d0230015d8929a392a`.
- AST scan of the verifier: `0` `ast.Assert` nodes, `0` float literals,
  `0` `float()` calls; imports stdlib-only (`fractions`, `hashlib`, `json`,
  `os`, `sys`).
- Hygiene: no host paths, no internal identifiers, no binary weights,
  ASCII only (no em or en dashes) in all committed files. No model weights
  were loaded or modified (WEIGHTS=0).
