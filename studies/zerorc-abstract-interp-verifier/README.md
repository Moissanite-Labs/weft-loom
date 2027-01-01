# Exact-Rational Abstract-Interpretation Verifier and Zero-Search Witness Checker

This study adds a pure-Python, exact-rational abstract-interpretation verifier (`verifier.py`) and test suite (`verify_suite.py`) under `studies/zerorc-abstract-interp-verifier/`. It checks numeric bounds across neural quantization, tensor rounding and strides, and continuum dynamics without floating-point arithmetic, external SMT solvers, or `assume` ops.

## Question

Can a small, deterministic checker that separates forward bound inference (`mode_infer`) from linear-time certificate replay (`mode_check`) catch real quantization, rounding, stride, and stability defects in domains where dependent theorem proving is heavy?

## Status

`complete` (self-contained CPU study; zero GPU or Lean build dependencies; clean-room Python 3 standard library).

## Design and attribution

The verification mechanisms in `verifier.py` are clean-room Python ports of bare algebraic patterns studied from [anomalyco/blood](https://github.com/anomalyco/blood) (MIT license, branch `dev`, commit `9c199f5`). No source code from that repository is copied here.

### Separated inference and zero-search checking

Forward inference (`mode_infer`) propagates closed exact rational intervals (`QInterval`) and exact IEEE-754 `binary16` and `binary32` directed rounding (`RNE`, `RU`, `RD`) using `int` and `fractions.Fraction`. The checker (`mode_check`) replays every transfer, loop invariant, and obligation in one linear pass, walking dead branches too so forged claims cannot hide.

The proof starts from declared inputs. Loop coefficients and initial ranges come from the certificate and have no binding to named graph nodes. The A2 ball and box meet requires both input intervals to enclose the same dot product. Its fixture supplies those intervals directly, so the result depends on that shared enclosure.

### Scoped difference-edge and negative-cycle replay

`replay_diff_witness_scoped` verifies integer difference chains (`a - b <= c`) in linear time with signed 64-bit overflow detection, active-edge bounds, and node limits. `replay_neg_cycle_i64` checks closed negative-weight cycles proving unsatisfiability. Bounded relaxation (`bounded_relax`) returns `BUDGET_PARTIAL_SOUND` on timeout instead of a false contradiction.

### Negative-dependency cache keys and sticky gaps

`canonicalize_reads` and `judgment_digest` record absent inputs explicitly (`Presence(present=False)`) in strictly ascending UTF-8 selector order and refuse unsorted or conflicting keys without silent repair. `evidence_join` models `TRACKED < RUN_ONLY(Gap)` so skipping any check downgrades the result permanently.

### Five-state evidence lattice and pinned mutation gate

`ProofState` orders `VIOLATED < UNKNOWN < SAMPLED < BOUNDED < PROVED` under a non-escalating meet (`proof_meet`). `evaluate_break_gate` pins each mutant to its expected `(op, kind)` failure identity so unrelated crashes report `WRONG_FAILURE` rather than a false kill.

## Preregistration

Kill criteria fixed before writing the reference implementation: zero Python `float` operations in the trusted checker, at least one real certificate in each of the three domains (neural networks, tensor math, continuum dynamics), zero false negatives on planted real bugs, rejection of 10/10 forged certificates, and byte-identical output across three isolated Python modes.

## How to rerun

Run the bundled check script on any machine with Python 3.10 or newer:

```bash
cd studies/zerorc-abstract-interp-verifier
chmod +x check.sh
./check.sh
```

`verify_suite.py` is read-only by default and checks its recomputed JSON summary byte-for-byte against `certificate.json`. Pass `--write-cert` only to regenerate `certificate.json`.

## Results

Every figure below is committed in `certificate.json` and rechecked by `./check.sh`:

| Group | Certified | Real Defects Caught | Key Verified Facts |
|---|---:|---:|---|
| Neural networks | 3 | 2 | `Q15.16` overflow (`38448.5 > 32767`) caught and cured by 2-spike peel (`5765.7 <= 32767`); hybrid ball-box meet (`0.0003` skew) and raw simplex midpoint (`15 > 10`) refuted; Householder-Delta (`|a_t| <= 1`, `beta_t in [0, 2]`) all-step norm invariant |
| Tensor math | 3 | 3 | `binary16` RNE block-scale underestimation (`8255/65536 = 0.1259613 < 0.126`) caught and `fp16_ru` ceiling proved across 64 intervals; `binary32` reciprocal ceiling drop (`50 < 51` at `bscale = 49/65536`) caught; 5D GQA stride chain (`sum = -1`) and off-by-one (`t <= 32`) caught |
| Continuum dynamics | 3 | 2 | Perturbed dissipative gradient flow (`lambda_L <= -1/4`, absorbing ball `R* = 1/25`) proved and unstable step (`eta > 2/L`) refuted; Steklov scale-crossing tube (`C(1, 100) in [0.2026, 0.2028]`) via Maclaurin sine and Machin pi; Bruhat-Tits subcritical Schur bound (`rho < p`) vs critical pinch (`rho = p`) |
| Adversarial forgeries | 10/10 | 10 | Forged interval, bad loop init, bad loop consecution, dead-branch forgery, out-of-range edge, broken chain, `i64` overflow, empty cycle, non-negative cycle, and pass-budget cutoff law |
| Cache keys & lattice | Pass | 2 | `2,920/2,920` LEB128 varint checks; open-world shadowing false hits cut from `1` to `0`; `2/2` malformed wire refusals; `125/125` lattice triples non-escalating; unrelated-crash false kills cut from `1` to `0` |

## Limits

This study verifies fixed straight-line numeric graphs, exact rational interval arithmetic, affine loop invariants, and integer difference constraints. It does not perform full dependent-type proofs, non-convex multi-layer Lipschitz search over raw model weights, or GPU kernel code generation.

## Disclosure

The clean-room Python verifier, test suite, and documentation were written and checked by an agentic coding team under human review.
