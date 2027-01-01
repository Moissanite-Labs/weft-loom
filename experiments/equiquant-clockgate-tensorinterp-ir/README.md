# When can a prediction change?

This CPU library helps inference engineers stop a loop early or use fewer bits while preserving the winning class. It checks whether the lead over each rival exceeds the largest change still possible.

## Early exits

ClockGate compares that lead with a bound on future movement. On 15,840 synthetic attention sequences, both certified rules stopped early on every sequence. Every subsequent step through step 22 kept the same winner. A separate tie test forced both rules to run all 22 steps.

| Rule | Steps | Steps saved | Changed winners | Python speedup | C++ speedup |
|---|---:|---:|---:|---:|---:|
| Full depth | 348,480 | 0% | 0 | 1.00× | 1.00× |
| ClockGate L1 | 77,018 | 77.90% | 0 | 2.14× | 1.88× |
| ClockGate Fisher | 75,721 | 78.27% | 0 | 1.68× | 1.03× |
| Entropy | 309,324 | 11.24% | 1,280 | 0.67× | 0.22× |
| Logit change | 231,992 | 33.43% | 1,897 | 1.06× | 0.78× |

L1 sums absolute changes. Fisher weights each change by the probability of its class. Fisher saved another 1,297 steps, but its extra arithmetic cost more time. Its C++ speedup ranged from 0.75× to 1.14× across seeds. These timings cover a small fixed attention loop. They give no throughput estimate for a deployed network.

## Quantisation

EquiQuant learns a table of weight magnitudes and a scale. Anti-Flip checks the change in every winning margin. If a fit fails, it can reuse a certified fit within the bit budget or decline the request.

On 32 inputs, nearest rounding and rounding with the best uniform scale for squared error both scored 100%, 0%, 100% and 0% at five, four, three and two bits. Guarded EquiQuant scored 100% throughout. A second test caused EquiQuant itself to miss all 182 inputs at three bits. Reusing the two-bit table recovered all 182.

On handwritten digits, the original classifier got 535 of 597 held-out examples right. The columns below separate accuracy from agreement with the original winner. A certificate can preserve a wrong answer.

| Bits | Nearest correct | EquiQuant correct | EquiQuant changed winners | Spectral checks passed | Input boxes certified |
|---|---:|---:|---:|---:|---:|
| 5 | 537 | 531 | 6 | 533 | 563 |
| 4 | 537 | 534 | 5 | 480 | 559 |
| 3 | 529 | 536 | 18 | 288 | 553 |
| 2 | 488 | 510 | 52 | 0 | 505 |

The spectral check uses a bound on the change in curvature. It declined every two-bit example. TensorInterp-IR can use the actual signs of the weight errors. Its separate check certified 479 input boxes across all four learned tables and both packed variants, allowing each pixel to vary by 1/8 and each row gain by 1/32 of its value.

## Reproduce locally

Run `./reproduce.sh` from this directory. It needs a Unix shell, Python 3.12 or later, a C++17 compiler with unsigned 128-bit integers, the GMP C++ headers and libraries, SHA-256 utilities and the 4.37.1 proof toolchain with its checker. The script uses installed tools and the bundled data. It builds in a temporary directory and removes it on exit.

The script checks the manifest, builds the three C++ programs, runs the tests and repeats the experiments. It compares all deterministic results and checks the timing calculations independently for each run. The original measurements stay in `results/`.

The proof build treats warnings as errors. Fresh replay passed for `DecisionBounds`. All 87 theorem declarations, including arithmetic helpers, report zero axioms. The proofs cover the mathematical implications under the assumptions in the [specification](SPECIFICATION.md). The code that generates and checks those assumptions has separate tests.

## Try a certificate

With `src/` on the Python import path, this example checks the saved program against its certificate. The first argument is the trusted description of the network and the claims to check.

```python
from tensor_ir import load, verify

program = load("results/program.json")
report = verify(program, load("results/certificate.json"))
print(report["winner"], report["guards"]["out2"]["certified_margin"])
```

The verifier rejected 1,355 individual edits. Each row of `results/tamper.csv` names the changed field and gives the two exact values. A parameter edit can leave the winning class unchanged. For a concrete flip, `results/ir.json` gives the input and scores after changing one gain.

## Data

The bundled `optdigits.tes` is unchanged from E. Alpaydin and C. Kaynak, [Optical Recognition of Handwritten Digits](https://doi.org/10.24432/C50P49), UCI Machine Learning Repository, 1998. The data carry the [CC BY 4.0 licence](https://creativecommons.org/licenses/by/4.0/). This experiment splits the 1,797 rows again, so its scores use a different split from the original study.
