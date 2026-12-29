# Reproducing the routing and shock study

Engineers can replay four synthetic tests of expert routing, serving outages, signed consensus and online learning.
The [findings](FINDINGS.md) summarise the outcomes. The [report](BRAESS_MOE_TRANSFER_REPORT.md) defines the systems and distinguishes proofs from measurements.

## Reproduction

The recorded runs used Python 3.14.8 with its standard library and Lean 4.37.1 with Init. The scripts below run from this directory on a system with both installed. The Python entry points use isolated mode and disable bytecode caches.

```sh
./verify_exact_oracle.py
./replay.py
./check_modes.py
(cd lean && ./check.sh)
```

The first script checks the exact examples and enumerates 217,757 token splits. Replay simulates into a temporary directory, recomputes the seed contrasts from the tables and compares the bytes to the saved files. Mode checks repeat simulation, oracle and table audit under ordinary, optimised and warnings-as-errors execution.

The proof script builds the local modules, rechecks them in a fresh kernel and audits the dependencies of every named theorem. It also checks that the list in `lean/Check.lean` agrees with the source. It creates a disposable `lean/.lake/` directory. The saved transcript is `lean_replay.txt`.

To save another run separately, use `./study.py --out ../reproduction` and `./replay.py --audit ../reproduction`. The default study destination is this directory. The `--record` option on the mode checker replaces saved tables and evidence after all three runs agree.

## File guide

| File | Unit of observation |
|---|---|
| `PREREGISTRATION.json`, `PREREGISTRATION.sha256` | Frozen design and its digest, also checked in the simulator |
| `primary.csv`, `pairs.csv` | 16 family members and 256 seed contrasts, left minus right |
| `routing.csv` | One rule, batch and bridge state. Counts x, y, z follow the route order in the report. |
| `reserves.csv`, `outages.csv` | One allocation and one outage. Vector positions are zero-based edge indices. Slashes separate rounds in the trip columns. |
| `heads.csv`, `thresholds.csv` | One signed graph and weight per rule, then alternative norm limits |
| `phase.csv` | One nonlinear phase trial per seed and injection |
| `drift.csv`, `integral.csv` | One optimiser or controller trajectory per parameter setting |
| `oracle_replay.txt`, `mode_checks.json` | Exact checks, return codes, error stream sizes and hashes |
| `lean/Transfer.lean`, `lean/GridResilience/` | New proofs and the local mathematical sources they use |
| `SHA256SUMS` | SHA-256 of every distributed file except the inventory itself |

Fractions use `numerator/denominator`. Vector entries use spaces. A blank trip field means no subsequent trip. Binary columns use 1 for true. Continuous simulation summaries use 12 significant digits. The pass tests use the original precision.

To check the inventory from this directory with the standard library, the following snippet also catches extra files outside the build cache.

```python
from hashlib import sha256
from pathlib import Path
manifest = Path("SHA256SUMS")
saved = dict(line.split("  ", 1)[::-1] for line in manifest.read_text().splitlines())
local = {p.as_posix(): sha256(p.read_bytes()).hexdigest()
         for p in Path(".").rglob("*") if p.is_file() and p != manifest and ".lake" not in p.parts}
if local != saved:
    raise ValueError("inventory mismatch")
```
