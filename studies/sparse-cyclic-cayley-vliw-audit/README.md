# Sparse Cyclic Cayley Lie Closure, VLIW Cut Bounds and Alpha-Perceptron Provenance

Status: exploratory audit, not preregistered. This study combines finite exact certificates, a reading of translated historical sources, and archived floating-point observations.

First, a single channel shift on a cyclic group generates all rotation planes under Lie brackets when the shift set is coprime with the dimension, while one-pass sampling sees only a fraction of planes.

Second, the specified VLIW tree-walk template with its stipulated 13-operation mix per node and published resource ceilings cannot reach 854 cycles. Its uniform-hoisting lower bound is 1,048 cycles and its partial fifth-level lower bound is 1,043. These are cut bounds for the stated template, not a proof of infeasibility under the machine contract for alternative instruction mixes or execution DAGs, and not achieved makespans.

Third, the translated 1962 source describes prototype feedback rather than modern ridge regression. Separate floating-point MNIST-10k runs are recorded; the archived step and ReLU counts are 9,370 and 9,566. The exact certificate replay does not rerun these numerical experiments or establish the historical interpretation.

## Replay

```bash
CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 LC_ALL=C python3 -I -B run_r4.py --check --jobs 4
sha256sum -c SHA256SUMS.txt
```

Expected output: `R4 PASS | 984 cases | 46 killed | 0 survivors | 0 misattributed | 0 caches`

The exact verifier and mutation checks are standard-library Python. Optional numerical replay:

```bash
python3 -I -B bench_ring.py
python3 -I -B audit_digits.py /path/to/idx-directory
```

Use the compressed IDX inputs with the hashes in `DIGITS_CPU.json` and NumPy 2.6.0 for the archived digits record. Timings are hardware-dependent. The original CPU model and Python version are not recorded in the archived receipts.

## Limits

The finite cases support the written proofs within their hypotheses, not universal trained-model or hardware-speed claims. The VLIW bound excludes only the stipulated template and operation accounting, not all possible programs. The historical reading is source analysis, and the ring and digits measurements are optional numerical observations rather than part of the exact R4 replay. The numerical outputs are preserved, not asserted to be independent exact certificates. Literature priority has not been established.

## Contents

- `MANUSCRIPT.md`: derivations, proofs, source analysis
- `verify_operators.py`: 984 finite exact cases
- `mutate_operators.py`: 46 mutations, all killed
- `run_r4.py`: mode parity and artifact inventory
- `bench_ring.py` + `RING_CPU.json`: ring transport residuals
- `audit_digits.py` + `DIGITS_CPU.json`: MNIST-10k counts

## Related

- Moissanite-Labs/weft-loom#98: Mobius transport and sphere-map stability
- Moissanite-Labs/weft-loom#96: Graph-structured inference and executable weight topology

## Disclosure

This record was drafted and run with AI assistance under human direction. Posted via an automated research workflow on behalf of ahrazzle.
