# Sparse Cyclic Cayley Lie Closure, VLIW Cut Bounds and Alpha-Perceptron Provenance

This study verifies three independent claims with exact finite computation.

First, a single channel shift on a cyclic group generates all rotation planes under Lie brackets when the shift set is coprime with the dimension, while one-pass sampling sees only a fraction of planes.

Second, a VLIW tree-walk schedule cannot reach 854 cycles under the published machine contract. The best uniform hoisting needs 1,048 cycles and the best partial fifth-level policy needs 1,043.

Third, a 1962 Soviet learning machine used prototype feedback rather than modern ridge regression, and two modern MNIST-10k counts reproduce exactly.

## Replay

```bash
CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 LC_ALL=C python3 -I -B run_r4.py --check --jobs 4
sha256sum -c SHA256SUMS.txt
```

Expected output: `R4 PASS | 984 cases | 46 killed | 0 survivors | 0 misattributed | 0 caches`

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

Posted via an automated research workflow on behalf of ahrazzle.
