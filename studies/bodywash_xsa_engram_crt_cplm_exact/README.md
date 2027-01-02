# Exact rational verification of four published operator studies

This study packages a single pure-stdlib, zero-float Python oracle that verifies exact
rational claims from four published works: BodyWash signed cross-gram spectral
optimization, Exclusive Self Attention (XSA) combined with the modded-nanoGPT gated
reflection record, the DeepSeek Engram multi-prime CRT lookup table, and Copy-Paste
Language Models (CPLM) with In-Context Language Learning (ICLL). Every quantity is
computed with `int` and `Fraction` arithmetic only: no float literals, no `float()`
calls, no `math` import, no bare `assert`, and no third-party dependencies.

## Pillars

### 1. Signed cross-gram spectral optimization (BodyWash)

Checks `C01`, `C02`, `C08`; traps `T01`, `T02`, `T08`.

On the exact orthogonal basis `V = (1/5)[[3, -4], [4, 3]]`, the signed cross-gram
`S = (1/2)(M1^T M2 + M2^T M1)` has exact spectrum `S = V diag(9, -20) V^T`: a
cooperative mode `+9` and an antiparallel conflict `-20`. Plain Muon applied to the
naive sum `M1 + M2` (singular values `[6, 1]`) inflates the tiny `-1` residual into a
full-unit polar direction flip on the conflicting mode (alignment `-4`, trap `T01`).
Global symmetric PCGrad is trace-blind: it only sees `tr(S) = 9 - 20 = -11 < 0`,
leaves the conflicting mode coefficient at `-729/850 < 0`, and Muon on the
Sym-PCGrad sum still flips the mode to `-4` (trap `T08`). BodyWash instead
diagonalizes `S` per mode: the cooperative mode is preserved exactly (alignment
`+3`), the antiparallel conflict is silenced (`0`), and an oblique `3-4-5` conflict
with cosine `c1 = 3/5` is damped by `w1 = kappa(1 - c1) = 1/5` to a positive aligned
step (`+1`). The BodyWash output `U_bw = O * (V W V^T)` is exactly a multiplicative
polar factor `Q * P` with `U_bw^T U_bw = P^2 <= I`. In 1D, the uncancelled second
moment `g1^2 + g2^2` preserves `1,998,001x` the variance of the naive Adam sum
`(g1 + g2)^2` at `g1 = 1`, `g2 = -999/1000` (trap `T02`), and exact square completion
`(w - 1)^2 + w^2 = 2(w - 1/2)^2 + 1/2` proves `kappa = 1/2` is the unique MMSE
optimum at SNR 1.

### 2. Exclusive Self Attention x modded-nanoGPT gated reflection

Check `C03`; traps `T03`, `T07`. Reference: arXiv:2603.09078v1.

The gated projection `T_g = I - g v_h v_h^T` for a unit vector `v_h` has exact
spectrum `{1, ..., 1, 1 - g}` and `det(T_g) = 1 - g`, verified across
`g in {0, 1/2, 1, 2, -7/20}`. At `g = 1` (textbook XSA) the operator is idempotent
(`T_1^2 = T_1`) and annihilates the self-attention component identically, confirming
the implicit attention-sink claim; at `g = 0` it is the identity, giving step-0
bit-identity. The operator is contractive (`||T_g||_2 <= 1`) exactly for
`g in [0, 2]`. Because the modded-nanoGPT gate uses `tanh`, a negative gate
`g = -7/20` yields eigenvalue `27/20 > 1`, which amplifies over `L = 24` layers by
exactly `(27/20)^24 = 1342.797x` (trap `T03`), while a contractive gate `g = 1/2`
stays bounded at `1`. Trap `T07` also records that a nonzero gate init breaks
step-0 identity (squared distortion `1/4`) and that a 3-stage compile curriculum
turns `3 s` of theoretical FLOP savings into a net `-3/2 s` wall-clock regression
after the `3 x 3/2 s` compile tax.

### 3. Engram multi-prime CRT lookup table

Check `C04`; trap `T04`. Reference: deepseek-ai/Engram (`engram_demo_v1.py`).

The Engram demo hashes n-grams with XOR-multiplicative mixing modulo 8 distinct
primes `[17, 19, 23, 29, 31, 37, 41, 43]` whose product is `435,656,388,001`. Over
all 100 bigrams `(a, b)` with `a, b in 1..10` (4,950 unordered pairs), a single head
(`p = 17`) produces 382 colliding pairs while the 8-prime joint CRT signature
produces exactly 0. Odd multipliers are bijective mod `2^8` (256 of 256 residues
reached) while even multipliers reach only 128; identical multipliers collapse all
50 palindromes `(t, t)` to hash `0` (trap `T04`). The demo configuration allocates
`1,323,827,200` O(1)-lookup parameters (`2 * 2 * 8 * 646,400 * 64`).

### 4. CPLM and ICLL

Checks `C05`, `C06`, `C07`; traps `T05`, `T06`. References: arXiv:2610.19247v1
(CPLM) and arXiv:2401.12973v2 (ICLL).

CPLM mixes a static LM distribution with a context copy distribution,
`p(v) = (1 - c_t(1 - s_t)) p_LM(v) + c_t(1 - s_t) p_CP(v)`. With hidden dim `D = 2`
and vocabulary `|V| = 6`, any static LM head plus log-partition shift produces
log-probability matrices of rank at most `D + 1 = 3`, while the dynamic copy matrix
achieves full rank `6` with exact determinant `(4/5)^5 = 1024/3125` (check `C05`).
The paper reports `7/2x` fewer induction heads (`14 -> 4`) and `12x` sliding-window
KV memory reduction. Dropping the sink token (`s_t = 0`) at `c_t = 1` forces
`p(v_novel) = 0` for out-of-context tokens (trap `T05`). For ICLL, every linear
time-invariant filter gives an alternating bigram-retrieval sum that vanishes
identically (`delta = 0` across 5 arbitrary rational kernels, trap `T06`), while a
2-layer induction head recovers the exact nonzero alternating delta
`2(e_b - e_d)` and the exact empirical bigram distribution `[0, 1/2, 1/4, 1/4]`.
Check `C07` records the orthogonal three-axis factorization: static O(1) LUT
(Engram), dynamic context copy (CPLM/ICLL), and self-value orthogonal projection
(XSA gated reflection).

## Reproduction

Run from this directory with Python 3 (standard library only):

```sh
python3 -I -B verify_bodywash_xsa_engram_cplm.py
python3 -I -O -B verify_bodywash_xsa_engram_cplm.py
python3 -I -B -W error verify_bodywash_xsa_engram_cplm.py
```

Each run writes `results.json` next to the script, prints the per-check and
per-trap verdicts, and exits nonzero if any check fails or any trap misses.

## Verification receipts

All three interpreter modes exit `0` with empty stderr, report `8/8 PASS` checks
and `8/8 FIRED` traps, and produce byte-identical stdout:

| Mode | Exit | stderr | stdout SHA-256 |
| :--- | :-: | :-: | :--- |
| `python3 -I -B` | 0 | 0 B | `134e8433d9a79bd5219e7bc2cc8d75c4205f79c592113e597878fb4f52bdb040` |
| `python3 -I -O -B` | 0 | 0 B | `134e8433d9a79bd5219e7bc2cc8d75c4205f79c592113e597878fb4f52bdb040` |
| `python3 -I -B -W error` | 0 | 0 B | `134e8433d9a79bd5219e7bc2cc8d75c4205f79c592113e597878fb4f52bdb040` |

The canonical result payload carries the short hash `43336cb543f4`
(`payload_sha256_12` in `results.json`). AST inspection of the verifier confirms
0 bare `assert` statements, 0 float literals, 0 absolute host paths, and only
standard-library imports (`fractions`, `hashlib`, `json`, `os`, `sys`).
