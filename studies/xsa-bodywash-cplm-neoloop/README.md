# XSA-BodyWash-CPLM-NeoLoop: Pure-Init Lean 4.37.1 Formalization

Author: Moissanite-Labs weft-loom contributors
Date: 2027-01-01
Branch: feat/xsa-bodywash-cplm-neoloop-lean4
Lean: 4.37.1 (Pure-Init, zero Mathlib, zero Std, zero sorry, zero native_decide)

## Overview

Unified bare-operator synthesis of attention and optimizer mechanisms, formalized after
7 rounds of adversarial falsification.

### Theorems Formalized

| ID | Theorem | Verification |
|---|---|---|
| T1' | XSA annihilation: P_g y = 0 iff y in span(v_hat) and (g=1 or y=0) | 4 decide + 2 forall-Int universal |
| T4 | Visit-indexed KV aliasing: 96 slots, 24 layers x3, B_visit=2*B_phys | 9 decide/omega theorems |
| C1 | GLM valve: contraction iff 0<beta(1-lambda)<2 | 13 decide + 4 forall-Int universal |
| T5' | [P,L]=0 iff C*v_hat in span(v_hat) and C^T*v_hat in span(v_hat) | 3 decide + 1 forall-Int universal |
| T2' | BodyWash cross-Gram: S^q = beta1*beta2*[S_true + eps*L + eps^2*E^T*E] | 1 decide instance |

Total: 37 Lean theorems (30 concrete decide + 7 forall-Int universal).

## Files

- XsaBodywashCplmNeoloopCore.lean: Main formalization (37 theorems)
- check_axioms.lean: Axiom audit (0 non-Init axioms)
- verify_xsa_bodywash_cplm_neoloop.py: 3-mode byte-identical Python verifier (36 checks)
- lean-toolchain: Pins leanprover/lean4:v4.37.1
- SHA256SUMS.txt: File integrity hashes

## Verification

```bash
# Lean compilation (strict warnings as errors)
lean -DwarningAsError=true -M 2048 -j 1 XsaBodywashCplmNeoloopCore.lean
# Expected: exit 0, no output

# Python 3-mode (byte-identical stdout)
python3 -I -B verify_xsa_bodywash_cplm_neoloop.py
python3 -I -O -B verify_xsa_bodywash_cplm_neoloop.py
python3 -I -B -W error verify_xsa_bodywash_cplm_neoloop.py
# Expected: 36/36 PASS, identical MD5 across modes
```

## Provenance

All theorems were adversarially verified across 7 rounds:
- Round 1-2: Initial synthesis (122 checks, 43% tautological, falsified)
- Round 3: Repaired theorems (49 checks, 0 tautologies)
- Round 4: Convergence seed response (25 checks)
- Round 5: Arcee Neo Deep collision analysis (51 checks)
- Round 6: T2 regime-3 repair (13 checks)
- Round 7: T2 case-2 quadratic root fix (19 checks)

Total: 272+ exact zero-float Python checks across all rounds, 0 tautologies in final versions.

## Constraints Honored

- WEIGHTS=0 (no model weights downloaded)
- Zero upstream posts
- Zero git push/gh (local commit only)
- Zero floats (int/Fraction only)
- Zero Mathlib, zero Std, zero sorry, zero native_decide, zero ofReduceBool
