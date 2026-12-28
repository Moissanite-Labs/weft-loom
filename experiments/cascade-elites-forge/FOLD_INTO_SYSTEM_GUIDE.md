# Folding CascadeElites into a search loop

CascadeElites can replace the loop that proposes and ranks candidates. Keep the host's data loader, exact verifier and export format. A candidate is a tuple of integers. The four checks decide whether it can become a parent.

Make `src/python` available to the host. The circuit example has no dependencies outside the standard library. For weight tables, build `src/cpp/quant.cpp` as a C++17 shared library and set `CASCADE_QUANT` to its location. [The reproduction script](reproduce.sh) shows the build flags.

## SphereMap v4

Start with a copy of a fixed-rate CPU experiment. Split matrices by layer or source before fitting any scales. Use training data to choose a common unit, then round into that unit. Supply adjacent integer pairs in row order, each between −512 and 512. Reject overflow. Hold back a third set of matrices for the final comparison.

```python
from cascade_elites import CascadeElites
from cascade_elites.engine import digest
from cascade_elites.quant import Quant
from cascade_elites.sphere_bridge import SphereBridge

def fit_table(training, validation, bits, seed):
    domain = Quant(seed, bits, train=training, guard=validation)
    run = CascadeElites(domain, seed, migration=256)
    best = run.run(768)
    recipe = domain.certificate(best.genome)
    return recipe, digest(recipe), run.head

def try_table(source, recipe, pinned_digest, weights):
    codec = SphereBridge(source, recipe, pinned_digest)
    tagged = codec.encode(weights)
    return tagged, codec.decode(tagged)
```

The two calls in `try_table` replace the usual `quantize` and `dequantize` calls. Pass the trusted local `sphere.py` as `source`. The [adapter](src/python/cascade_elites/sphere_bridge.py) loads a private copy, changes `POS[bits]`, clears the cached `levels` and uses scalar mode 0. It rotates pairs before packing and applies the inverse after decoding.

The host fits a gain per group of 64. The bridge divides the positive levels by their root mean square before that fit. The host's floating calculation differs from the integer benchmark. Compare both codecs on untouched projections at the same payload rate, counting the shared recipe separately. For custom inputs use your own test matrices. `Quant.test` generates synthetic data.

Store the recipe digest beside the payload and check it against an independent record. A stock reader would silently use a different table. Keep the original reader for older data. Before native export, give the format a distinct version and update the positive levels in `Book` and both pair transforms in `spheremap.hpp`. Mixed widths and polar panels need separate tests.

The [optional smoke test](tests/sphere_smoke.py) takes the path of the reference module. It checked rotations, payload rate, reconstruction shape and rejection of an altered tag on 2,048 weights at each rate. This test requires the host's array library.

## Exact algebra in math0-forge

The three operations below replace a local search over matrix multiplication schedules. The witness contains signed wire lists. The independent reader checks each operand, reconstructs the linear maps and counts additions.

```python
from cascade_elites import CascadeElites
from cascade_elites.circuit import Circuit, verify_certificate

domain = Circuit(7)
run = CascadeElites(domain, 7)
best = run.run(1024)
wires = domain.certificate(best.genome)
if verify_certificate(wires) != -best.score:
    raise ValueError("addition count changed")
```

For another algebraic task, use the following mapping as an adapter contract. The host supplies the methods in the middle column. The [circuit implementation](src/python/cascade_elites/circuit.py) shows a complete example of the search interface.

| Search method | Host responsibility | Return value |
| --- | --- | --- |
| `sample(rng)` | `SeedGenerator` constructs a legal seed | Tuple of integers |
| `mutate(g, feedback, rng)` | `GroupActionOrbit` moves a conflicted orbit | New tuple |
| `stage0(g)` | Check dimensions, indices and canonical form | Boolean `ok` and first bad index on failure |
| `stage1(g)` | `ExactConstraintOracle` tests a necessary condition | Verdict and a failing equation |
| `stage2(g)` | Evaluate the full objective and distinct stress cases | Verdict, `score`, `secondary`, `features` and a diagnostic |
| `stage3(g)` | Reconstruct the witness independently and check its claims | Verdict and `bind` mapping checked fields to their expected values |

Set `identity` to a digest of the task, split, constraints and evaluator revision. Set `widths` to positive integers, one per feature. Each bin index is the floor of the feature divided by its width. Larger scores win. Ties use the secondary objective, the raw feature tuple and finally the genome in descending lexicographic order. Use integers or `Fraction` values.

Every verdict is a dictionary with a boolean `ok`. A rejection must include a diagnostic. A mutation receives the chosen parent's full measurement and can read `rejection` or `nonwinner` from the previous proposal on that island. A rejected child never owns a cell. If a guard can influence an edit, treat its data as validation.

Run the host's `TamperMutator` on a copy of each new witness format. Change one coefficient, one count and one input digest separately. Require rejection of each change. At promotion, feed only verified integers to a trusted `Lean4InitEmitter`. Rebuild from source and require a fresh kernel replay with empty axiom reports before releasing the candidate.

The [witness emitter](src/python/cascade_elites/lean_gate.py) generates the last theorem in the [proof module](lean/CascadeProofs.lean). It uses the unrotated signed pairs, the chosen table and both rotation coefficients. The binding test regenerates that statement for the seed-zero 4-bit winner. The kernel checks its screen numerator of 4,054,310 against a bound of 36,060,375.

## External edits

Supply an argument vector for a trusted local program. No shell interpolation takes place. For a source file use its UTF-8 bytes as the integer tuple and set `encoding="utf8"`. For a numeric genome the default text is a compact integer array. The same four checks run after either kind of edit.

```python
from cascade_elites import CascadeElites
from cascade_elites.adapters import CommandMutator

def external_run(domain, argv, adapter_digest, seed):
    edit = CommandMutator(tuple(argv), timeout=5, allow_rewrite=False)
    return CascadeElites(domain, seed, mutator=edit,
                         mutator_id=adapter_digest, timeout=2)
```

The program reads one object from standard input with `text`, `base`, `feedback`, `seed` and `rewrite`. The base is the SHA-256 digest of the exact input text. A literal edit echoes that digest and supplies a search string and its replacement. The following local stand-in changes the first two fields of a suitable numeric candidate.

```python
import json, sys
request = json.load(sys.stdin)
reply = dict(base=request["base"], search="[1,2,", replace="[2,1,")
print(json.dumps(reply))
```

The target must occur exactly once. A full rewrite requires explicit permission and a reply containing only `base` and `rewrite`, where the latter holds the complete text. A stale digest, ambiguous patch, unchanged result, oversized reply or failed command raises an exception before evaluation. The adapter caps requests and replies at one mebibyte each.

A positive evaluation timeout starts a separate process for each candidate on a single-threaded POSIX host. A timeout stops the process group and records a rejection. The normal benchmarks use trusted local checks in the calling process. Process separation limits stalls. Run untrusted code in a restricted environment with its own file and network policy.

## Resume and release

```python
pin = run.checkpoint("search.json")
restored = CascadeElites.resume(domain, "search.json", pin)
next_best = restored.run(128)
```

Keep the pin separately. For an external mutator, pass the same `mutator` and `mutator_id` to `resume`. A checkpoint restores accepted and rejected decisions and the random stream. Future external replies may vary. Deterministic continuation requires a deterministic adapter or a recording of the replies.

Before publishing a comparison, freeze winners and evaluate the untouched split once per method. Pass paired integer losses in seed order to `assess.matched_null` as baseline minus archive. Require its `passed` flag against both baselines. Keep all seeds, including ties and regressions.
