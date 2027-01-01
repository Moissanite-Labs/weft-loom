#!/usr/bin/env python3
"""Track X1 exact arithmetic, certificate replay, and recorded spatial ANE witness."""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import re
import sys
from dataclasses import dataclass
from enum import IntEnum, Enum
from fractions import Fraction
from math import comb
from pathlib import Path
from typing import NamedTuple


HERE = Path(__file__).resolve().parent
STUDY_ROOT = HERE.parent
ZONOTOPE_SOURCE = HERE / "vendor/verify_tfp6_s8_codesign.py"
SPATIAL_SOURCE = STUDY_ROOT / "data/ane_q15_16_spatial_witness.txt"
ZONOTOPE_SHA = "86171df4cd57431f8de2ce9ad23d5b7f24e3845b436a3d9c427fca5a07e0b6c2"
SPATIAL_SHA = "dbad358f0eae94ac8d0bfeb69cfca110830bdf49dfc73bada09e2614ff23b3c4"
ALGEBRA_DOMAIN = "x1.multiplicative_periodic_reset.v1"
SPATIAL_DOMAIN = "x1.ane_q15_16_spatial_slots.v1"
ADDITIVE_DOMAIN = "x1.additive_periodic_reset.v1"
ROLLOUT_DOMAIN = "x1.nanbeige_end_to_end_2pass.v1"
E3_DOMAIN = "x1.multiplicative_e3_nonzero_e2.v1"

Q = Fraction
ZERO, ONE = Q(0), Q(1)
Matrix = tuple[tuple[Fraction, ...], ...]


class ErrorCode(str, Enum):
    INVALID_INPUT = "INVALID_INPUT"
    FLOAT_FORBIDDEN = "FLOAT_FORBIDDEN"
    WRONG_SIGMA_SIGN = "WRONG_SIGMA_SIGN"
    BROKEN_INVOLUTION = "BROKEN_INVOLUTION"
    NONZERO_EW = "NONZERO_EW"
    NONZERO_E2 = "NONZERO_E2"
    BAD_NILPOTENCE = "BAD_NILPOTENCE"
    BAD_ROUNDING = "BAD_ROUNDING"
    PERIOD_BUDGET = "PERIOD_BUDGET"
    INSUFFICIENT_ROOT_MULT = "INSUFFICIENT_ROOT_MULT"
    FORGED_QUOTIENT_POLY = "FORGED_QUOTIENT_POLY"
    FAILED_PERIOD_RESET = "FAILED_PERIOD_RESET"
    BROKEN_COBOUNDARY_INV = "BROKEN_COBOUNDARY_INV"
    BROKEN_COBOUNDARY = "BROKEN_COBOUNDARY"
    BROKEN_AFFINE_EMBEDDING = "BROKEN_AFFINE_EMBEDDING"
    DECORRELATED_NOISE_FRAUD = "DECORRELATED_NOISE_FRAUD"
    DECOY_SURVIVED = "DECOY_SURVIVED"
    MISSING_EQUIVARIANCE_PERTURB = "MISSING_EQUIVARIANCE_PERTURB"
    VACUOUS_MAX_DROP = "VACUOUS_MAX_DROP"
    BAD_EQUIVARIANCE = "BAD_EQUIVARIANCE"
    BAD_POSITIVE_CONTROL = "BAD_POSITIVE_CONTROL"
    DROPPED_FRAME = "DROPPED_FRAME"
    HELPER_DIGEST_DRIFT = "HELPER_DIGEST_DRIFT"
    BARE_ASSERT_DETECTED = "BARE_ASSERT_DETECTED"
    COMPOUND_FALSIFIED_AUDIT_PARSE = "COMPOUND_FALSIFIED_AUDIT_PARSE"
    CS33_NO_INPUT = "CS33_NO_INPUT"
    CLAIM_WITNESS_MISMATCH = "CLAIM_WITNESS_MISMATCH"
    BAD_SPATIAL_RECEIPT = "BAD_SPATIAL_RECEIPT"
    BAD_ROLLOUT = "BAD_ROLLOUT"
    STALE_PARENT = "STALE_PARENT"
    BAD_ANE_PLACEMENT = "BAD_ANE_PLACEMENT"
    OVERFLOW = "OVERFLOW"
    BAD_CERTIFICATE = "BAD_CERTIFICATE"
    KL_KILL = "KL_KILL"
    DRIFT_KILL = "DRIFT_KILL"
    STEER_KILL = "STEER_KILL"
    SELECTOR_KILL = "SELECTOR_KILL"
    HOLM_KILL = "HOLM_KILL"
    HARNESS_HARD_ZERO_BROKEN = "HARNESS_HARD_ZERO_BROKEN"
    README_INTEGRITY_FAILED = "README_INTEGRITY_FAILED"


class VerificationError(ValueError):
    def __init__(self, code: ErrorCode, message: str):
        self.code = code
        super().__init__(f"{code.value}: {message}")


def require(cond: bool, msg: str, code: ErrorCode = ErrorCode.INVALID_INPUT) -> None:
    if not cond:
        raise VerificationError(code, msg)


class ProofState(IntEnum):
    VIOLATED = 0
    UNKNOWN = 1
    SAMPLED = 2
    BOUNDED = 3
    PROVED = 4


def proof_meet(*states: ProofState) -> ProofState:
    return min(states)


def exact(value) -> Fraction:
    require(not isinstance(value, float), "pass exact rational text", ErrorCode.FLOAT_FORBIDDEN)
    if type(value) in (int, Fraction):
        return Q(value)
    require(isinstance(value, str) and len(value) <= 4096, "expected rational text")
    require(bool(re.fullmatch(r"[+-]?[0-9]+(?:/[1-9][0-9]*|\.[0-9]+)?", value)),
            "invalid rational text")
    return Q(value)


def no_floats(value) -> None:
    require(not isinstance(value, float), "binary floating-point input", ErrorCode.FLOAT_FORBIDDEN)
    if isinstance(value, dict):
        for key, item in value.items():
            no_floats(key)
            no_floats(item)
    elif isinstance(value, (tuple, list)):
        for item in value:
            no_floats(item)


def _duplicate_keys(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def _noninteger(token):
    raise VerificationError(ErrorCode.FLOAT_FORBIDDEN, f"use rational strings for {token!r}")


def read_json(raw: bytes | str):
    try:
        return json.loads(raw, object_pairs_hook=_duplicate_keys,
                          parse_float=_noninteger, parse_constant=_noninteger)
    except VerificationError:
        raise
    except (ValueError, RecursionError) as exc:
        raise VerificationError(ErrorCode.INVALID_INPUT, "invalid JSON") from exc


def json_bytes(value) -> bytes:
    no_floats(value)
    return (json.dumps(value, default=_encode_fraction, sort_keys=True, ensure_ascii=True,
                       separators=(",", ":"), allow_nan=False) + "\n").encode("ascii")


def _encode_fraction(value):
    require(type(value) is Fraction, "unsupported JSON value")
    return str(value)


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def fields(value, names, code=ErrorCode.INVALID_INPUT):
    require(type(value) is dict and value.keys() == set(names.split()),
            f"expected fields {names}", code)
    return value


def matrix(rows, n=None) -> Matrix:
    require(isinstance(rows, (tuple, list)) and bool(rows), "matrix must have rows")
    size = len(rows)
    require(n is None or size == n, "matrix dimension mismatch")
    require(all(isinstance(row, (list, tuple)) and len(row) == size for row in rows),
            "expected a square matrix")
    return tuple(tuple(map(exact, row)) for row in rows)


def wire_matrix(rows, n=None) -> Matrix:
    result = matrix(rows, n)
    require(rows == [[str(q) for q in row] for row in result], "noncanonical matrix encoding")
    return result


def table(n, entry) -> Matrix:
    return tuple(tuple(Q(entry(i, j)) for j in range(n)) for i in range(n))


def eye(n) -> Matrix:
    return table(n, lambda i, j: int(i == j))


def zeros(n) -> Matrix:
    return ((ZERO,) * n,) * n


def add(a, b, scale=ONE) -> Matrix:
    return tuple(tuple(x + scale * y for x, y in zip(row_a, row_b))
                 for row_a, row_b in zip(a, b))


def scale(a, factor) -> Matrix:
    return tuple(tuple(factor * x for x in row) for row in a)


def neg(a) -> Matrix:
    return scale(a, -1)


def mul(a, b) -> Matrix:
    result = []
    for row in a:
        accum = [ZERO] * len(b)
        for coefficient, other in zip(row, b):
            if coefficient:
                for j, entry in enumerate(other):
                    if entry:
                        accum[j] += coefficient * entry
        result.append(tuple(accum))
    return tuple(result)


def power(a, exponent) -> Matrix:
    result = eye(len(a))
    while exponent:
        if exponent & 1:
            result = mul(result, a)
        exponent //= 2
        if exponent:
            a = mul(a, a)
    return result


def round_matrix(w) -> Matrix:
    """Nearest integer with ties to even, directly on Fraction."""
    return tuple(tuple(Q(round(q)) for q in row) for row in w)


def check_hypotheses(w, e, h) -> None:
    identity, zero = eye(len(w)), zeros(len(w))
    require(mul(h, h) == identity and mul(mul(h, w), h) == w and mul(mul(h, e), h) == neg(e),
            "H must square to I, fix W and flip E", ErrorCode.BROKEN_INVOLUTION)
    require(mul(e, w) == zero, "EW is nonzero", ErrorCode.NONZERO_EW)
    require(mul(e, e) == zero, "E squared is nonzero", ErrorCode.NONZERO_E2)
    require(e != zero, "E must be nonzero", ErrorCode.BAD_NILPOTENCE)


def first_zero(w, start) -> int:
    zero = zeros(len(w))
    for exponent in range(len(w) + 1):
        if start == zero:
            return exponent
        start = mul(w, start)
    raise VerificationError(ErrorCode.BAD_NILPOTENCE, "no vanishing power within dimension")


def thue_morse(r) -> tuple[int, ...]:
    return tuple((-1) ** j.bit_count() for j in range(1 << r))


# A symmetric length-48 Littlewood word, verified by division at inference
# and by exact factorization at replay. Berend-Golan gives the r=6
# non-optimality of the length-64 Thue-Morse construction.
WORD_48 = "--++++-++-----+--+++--++++--+++--+-----++-++++--"


def schedule(r, max_period):
    require(type(max_period) is int and max_period > 0, "invalid period limit")
    period = (1 << r) if r < 6 else (48 << (r - 6))
    require(period <= max_period, f"construction requires period {period}", ErrorCode.PERIOD_BUDGET)
    if r < 6:
        return thue_morse(r)
    signs = tuple(1 if token == "+" else -1 for token in WORD_48)
    for _ in range(6, r):
        signs += tuple(-s for s in signs)
    return signs


def checked_signs(values):
    require(isinstance(values, (list, tuple)) and len(values) > 0
            and all(type(s) is int and abs(s) == 1 for s in values),
            "sign word must contain only integer +1 and -1", ErrorCode.WRONG_SIGMA_SIGN)
    return tuple(values)


def quotient(signs, r):
    """Synthetic division at 1 in descending coefficient order."""
    coeffs = tuple(Q(s) for s in signs)
    for _ in range(r):
        carry, output = ZERO, []
        for entry in coeffs:
            carry += entry
            output.append(carry)
        require(len(output) >= 2 and carry == 0, "root multiplicity below r",
                ErrorCode.INSUFFICIENT_ROOT_MULT)
        coeffs = tuple(output[:-1])
    return coeffs


def check_polynomial(signs, r, q) -> None:
    # Binomial basis gives an independently checked order of vanishing.
    p = len(signs)
    require(all(sum(s * comb(p - 1 - j, k) for j, s in enumerate(signs)) == 0
                for k in range(r)), "root multiplicity below r", ErrorCode.INSUFFICIENT_ROOT_MULT)
    require(len(q) == p - r and q and q[0] != 0, "quotient degree mismatch",
            ErrorCode.FORGED_QUOTIENT_POLY)
    expanded = q
    for _ in range(r):
        expanded = tuple(a - b for a, b in zip(expanded + (ZERO,), (ZERO,) + expanded))
    require(expanded == signs, "factorization does not reconstruct f",
            ErrorCode.FORGED_QUOTIENT_POLY)


def affine_block(linear, offset) -> Matrix:
    n = len(linear)
    return tuple(row + (value,) for row, value in zip(linear, offset)) + ((ZERO,) * n + (ONE,),)


def affine_frame(a, f0, f1) -> Matrix:
    """Translation potential u_t = F_t e_1 and forcing d_t = u_(t+1) - A u_t."""
    delta = add(f1, mul(a, f0), -1)
    return affine_block(a, tuple(row[0] for row in delta))


def verifier_dependencies() -> dict:
    return {"helpers": {"x1_exact_verifier.py": sha(Path(__file__).read_bytes())}}


def negative_dependencies(rounded: bool) -> dict:
    return {"rounding": {"present": rounded, "value": "nearest_even_integer" if rounded else None}}


@dataclass(frozen=True)
class Claim:
    domain: str
    subject_sha256: str

    @property
    def claim_id(self):
        return sha(json_bytes({"domain": self.domain, "subject": self.subject_sha256}))


def algebra_claim(w, e, h, r, rounded=False) -> Claim:
    subject = {"W": w, "E": e, "H": h, "r": r, "rounding": negative_dependencies(rounded)}
    return Claim(ALGEBRA_DOMAIN, sha(json_bytes(subject)))


def bind_claim(actual: Claim, expected: Claim) -> None:
    require(type(expected) is Claim and actual == expected,
            "the validated witness has a different claim, subject or scope",
            ErrorCode.CLAIM_WITNESS_MISMATCH)


@dataclass(frozen=True)
class ProofCertificate:
    """Immutable canonical wire bytes. Replay distrusts all fields in the payload."""

    wire: bytes

    def __post_init__(self):
        require(type(self.wire) is bytes, "certificate must contain immutable JSON bytes")

    def to_json(self) -> str:
        return self.wire.decode("ascii")

    @classmethod
    def from_json(cls, raw: bytes | str):
        return cls(json_bytes(read_json(raw)))


class Replay(NamedTuple):
    claim: Claim
    state: ProofState
    r: int
    sigma: tuple[int, ...]
    defects: tuple[Matrix, ...]
    bound: Fraction


def max_entry(a):
    return max(abs(value) for row in a for value in row)


def mode_infer(W, E, H, max_period, *, rounded=False, sigma=None) -> ProofCertificate:
    """Find nilpotence indices and a schedule, then construct a JSON certificate.

    Passing sigma selects a particular candidate for inference. The default uses
    Thue-Morse and the length-48 construction starting at r=6.
    """
    require(type(rounded) is bool, "rounded must be boolean")
    require(type(max_period) is int and max_period > 0, "invalid period limit")
    w = matrix(W)
    n = len(w)
    e, h = matrix(E, n), matrix(H, n)
    check_hypotheses(w, e, h)
    if rounded:
        require(add(round_matrix(w), w, -1) == e, "wrong rounding cells", ErrorCode.BAD_ROUNDING)
    nw, ne, r = first_zero(w, eye(n)), first_zero(e, eye(n)), first_zero(w, e)
    signs = schedule(r, max_period) if sigma is None else checked_signs(sigma)
    require(len(signs) <= max_period, "sign word exceeds budget", ErrorCode.PERIOD_BUDGET)
    q = quotient(signs, r)
    a, f = add(eye(n), w), zeros(n)
    inverse, affine, defects = [], [], [f]
    for s in signs:
        f_next = add(mul(a, f), e, s)
        inverse.append(add(eye(n), f, -1))
        affine.append(affine_frame(a, f, f_next))
        defects.append(f_next)
        f = f_next
    claim = algebra_claim(w, e, h, r, rounded)
    payload = {
        "schema": ALGEBRA_DOMAIN, "claim_id": claim.claim_id, "W": w, "E": e, "H": h,
        "nW": nw, "nE": ne, "r": r, "sigma": signs, "q": q,
        "rounded": rounded, "dependencies": verifier_dependencies() | negative_dependencies(rounded),
        "period_product": power(a, len(signs)), "inverse": inverse, "affine": affine,
        "bound": max(map(max_entry, defects)),
    }
    return ProofCertificate(json_bytes(payload))


def mode_check(cert: ProofCertificate | str | bytes, *, expected_claim: Claim | None = None) -> Replay:
    """Replay one supplied word using bounded passes and supplied exponents."""
    cert = cert if isinstance(cert, ProofCertificate) else ProofCertificate.from_json(cert)
    data = fields(read_json(cert.wire), "schema claim_id W E H nW nE r sigma q rounded dependencies "
                  "period_product inverse affine bound")
    require(data["schema"] == ALGEBRA_DOMAIN, "wrong certificate domain",
            ErrorCode.CLAIM_WITNESS_MISMATCH)
    rounded = data["rounded"]
    require(type(rounded) is bool, "rounded must be boolean")
    require(data["dependencies"] == verifier_dependencies() | negative_dependencies(rounded),
            "certificate dependencies differ from the replay inputs", ErrorCode.HELPER_DIGEST_DRIFT)
    w = wire_matrix(data["W"])
    n = len(w)
    e, h = wire_matrix(data["E"], n), wire_matrix(data["H"], n)
    zero, identity = zeros(n), eye(n)
    nw, ne, r = (data[key] for key in ("nW", "nE", "r"))
    require(all(type(k) is int and 1 <= k <= n for k in (nw, ne, r)),
            "exponents must be in [1, dimension]", ErrorCode.BAD_NILPOTENCE)
    check_hypotheses(w, e, h)
    if rounded:
        require(add(round_matrix(w), w, -1) == e, "wrong rounding cells", ErrorCode.BAD_ROUNDING)
    require(power(w, nw) == zero and power(e, ne) == zero,
            "a declared power did not vanish", ErrorCode.BAD_NILPOTENCE)
    last_nonzero = mul(power(w, r - 1), e)
    require(last_nonzero != zero and mul(w, last_nonzero) == zero,
            "wrong exact Krylov order", ErrorCode.BAD_NILPOTENCE)
    signs = checked_signs(data["sigma"])
    q = tuple(map(exact, data["q"])) if type(data["q"]) is list else ()
    require(data["q"] == list(map(str, q)), "noncanonical quotient", ErrorCode.FORGED_QUOTIENT_POLY)
    check_polynomial(signs, r, q)

    p = len(signs)
    for key, code in (("inverse", ErrorCode.BROKEN_COBOUNDARY_INV),
                      ("affine", ErrorCode.BROKEN_AFFINE_EMBEDDING)):
        require(isinstance(data[key], list) and len(data[key]) == p, f"incorrect {key} frame count", code)
    a = add(identity, w)
    product = nominal = identity
    defects = [zero]
    for t, s in enumerate(signs):
        defect = defects[-1]
        b = add(a, e, s)
        product, nominal = mul(b, product), mul(a, nominal)
        next_defect = add(product, nominal, -1)
        defects.append(next_defect)
        require(next_defect == add(mul(a, defect), e, s),
                f"additive reduction failed at {t}", ErrorCode.BROKEN_COBOUNDARY)
        u, u_next = add(identity, defect), add(identity, next_defect)
        inv = wire_matrix(data["inverse"][t], n)
        require(inv == add(identity, defect, -1) and mul(u, inv) == identity and mul(inv, u) == identity,
                f"wrong inverse at {t}", ErrorCode.BROKEN_COBOUNDARY_INV)
        require(mul(mul(u_next, a), inv) == b, f"wrong transfer at {t}", ErrorCode.BROKEN_COBOUNDARY)
        positive = affine_block(identity, tuple(row[0] for row in next_defect))
        negative = affine_block(identity, tuple(-row[0] for row in defect))
        embedded = mul(mul(positive, affine_block(a, (ZERO,) * n)), negative)
        require(wire_matrix(data["affine"][t], n + 1) == affine_frame(a, defect, next_defect) == embedded,
                f"wrong affine embedding at {t}", ErrorCode.BROKEN_AFFINE_EMBEDDING)
    require(product == nominal == wire_matrix(data["period_product"], n) and defects[-1] == zero,
            "ordered product did not reset to the nominal period", ErrorCode.FAILED_PERIOD_RESET)
    bound = exact(data["bound"])
    require(data["bound"] == str(bound) and bound == max(map(max_entry, defects)),
            "wrong uniform entrywise bound", ErrorCode.BROKEN_COBOUNDARY)
    claim = algebra_claim(w, e, h, r, rounded)
    require(data["claim_id"] == claim.claim_id, "certificate claim ID changed",
            ErrorCode.CLAIM_WITNESS_MISMATCH)
    if expected_claim is not None:
        bind_claim(claim, expected_claim)
    return Replay(claim, ProofState.PROVED, r, signs, tuple(defects), bound)


def walsh_shear(r):
    require(type(r) is int and r >= 2, "Walsh family starts at r=2")
    n = r + 3
    m = (-1, 1, 1, 1) + (0,) * (r - 1)
    v = (1, 1, 0, 0) + (0,) * (r - 1)
    u = (1, -1, 3, -1)
    w = table(n, lambda i, j: Q(u[i] * v[j], 4) if i < 4 else m[j] if i == 4 else int(j == i - 1))
    e = table(n, lambda i, j: Q(m[i] * v[j], 4))
    h = table(n, lambda i, j: int(i == j) - Q(m[i] * m[j], 2) if i < 4 else -int(i == j))
    return w, e, h


def load_zonotope():
    source = ZONOTOPE_SOURCE.read_bytes()
    require(sha(source) == ZONOTOPE_SHA, "upstream #57 source changed", ErrorCode.HELPER_DIGEST_DRIFT)
    name = "_x1_weft_loom_57"
    if name not in sys.modules:
        spec = importlib.util.spec_from_file_location(name, ZONOTOPE_SOURCE)
        module = importlib.util.module_from_spec(spec)
        sys.modules[name] = module
        try:
            # Execute the checked source bytes directly, bypassing cached bytecode.
            exec(compile(source, str(ZONOTOPE_SOURCE), "exec"), module.__dict__)
        except BaseException:
            del sys.modules[name]
            raise
    return sys.modules[name]


def noise_ids(uses, shared):
    require(type(shared) is bool and type(uses) is int and uses > 0, "bad noise allocation")
    return (1,) * uses if shared else tuple(range(1, uses + 1))


def check_noise_ids(ids, uses, *, shared):
    require(isinstance(ids, (list, tuple)) and all(type(s) is int and s > 0 for s in ids)
            and tuple(ids) == noise_ids(uses, shared),
            "noise IDs conflict with the independent allocation contract",
            ErrorCode.DECORRELATED_NOISE_FRAUD)


def ordered_chords(a, e, signs):
    """Yield each prefix's coefficient matrices in amplitude u."""
    coeffs = [eye(len(a))]
    for sign in signs:
        prev = coeffs
        coeffs = [mul(a, prev[0])]
        coeffs.extend(add(mul(a, prev[k]), mul(e, prev[k - 1]), sign)
                      for k in range(1, len(prev)))
        coeffs.append(scale(mul(e, prev[-1]), sign))
        yield coeffs


def check_walsh_zonotope(r):
    expected = {2: (1, 28), 3: (2, 560), 4: (8, 35960), 5: (64, 7624512)}
    require(r in expected, "no preregistered zonotope control at this order")
    w, e, h = walsh_shear(r)
    base = mode_check(mode_infer(w, e, h, 1 << r, rounded=True))
    p, n = len(base.sigma), len(w)
    a = add(eye(n), w)
    zono = load_zonotope()
    interval = zono.QInterval(-ONE, ONE)
    shared, independent = (noise_ids(2 * p, flag) for flag in (True, False))
    check_noise_ids(shared, 2 * p, shared=True)
    check_noise_ids(independent, 2 * p, shared=False)
    k_forms = [zono.zono_const(0) for _ in range(r)]
    krylov = [mul(power(w, k), e) for k in range(r)]
    peak = ZERO
    for t, sign in enumerate(base.sigma * 2, 1):
        fresh = zono.zono_from_interval(interval, shared[t - 1], ctx=1)
        for k in reversed(range(r)):
            drive = k_forms[k - 1] if k else fresh
            k_forms[k] = zono.zono_affine_comb(ONE, k_forms[k], ONE if k else Q(sign),
                                               drive, max_rank=1)[0]
        direct = base.defects[t % p]
        for i in range(n):
            observed = zono.zono_const(0)
            for form, wk in zip(k_forms, krylov):
                observed = zono.zono_affine_comb(ONE, observed, wk[i][0], form)[0]
            radius = zono.zono_interval(observed).hi
            require(zono.zono_interval(observed).lo == -radius
                    and radius == abs(direct[i][0]) and observed.rem == 0
                    and direct[i] == (direct[i][0], direct[i][0]) + (ZERO,) * (n - 2),
                    "shared radius or protected kernel disagrees with the product")
            if i == n - 1:
                peak = max(peak, radius)
        # Transport each distinct use to the final coordinate. In this chain
        # the factor is binomial(t-j, r-1), including the zero initial taps.
        incoming = zono.zono_const(0)
        for j in range(t):
            tap = sum((comb(t - 1 - j, k) * wk[-1][0] for k, wk in enumerate(krylov)), ZERO)
            term = zono.zono_from_interval(interval, independent[j], ctx=1)
            incoming = zono.zono_affine_comb(ONE, incoming, tap * base.sigma[j % p], term)[0]
        condensed, _ = zono.zono_condense(incoming, 8)
        radius = zono.zono_radius(incoming)
        require(len(incoming.terms) == max(0, t - r + 1)
                and zono.zono_radius(condensed) == radius == comb(t, r),
                "independent radius or rank-8 condensation changed the scalar envelope")
    require((peak, radius) == expected[r], "wrong separation at two periods")

    for amplitude in (Q(-3, 2), ZERO, Q(2, 3)):
        product = nominal = eye(n)
        for t, sign in enumerate(base.sigma, 1):
            product = mul(add(a, e, sign * amplitude), product)
            nominal = mul(a, nominal)
            require(add(product, nominal, -1) == scale(base.defects[t], amplitude),
                    "error was nonlinear in amplitude")
    # Every two E factors are separated by a power of A, and E A^k E = E^2.
    for t, coeffs in enumerate(ordered_chords(a, e, base.sigma), 1):
        require(coeffs[1] == base.defects[t] and all(c == zeros(n) for c in coeffs[2:]),
                "a higher chord survived")
    return {"r": r, "period": p, "horizon": 2 * p, "shared_peak": str(peak),
            "independent_radius": str(radius), "chord_prefixes": p, "amplitude_replays": 3}


def units3(i, j):
    return table(3, lambda row, col: int((row, col) == (i, j)))


def cex_drop_involution():
    w, e = units3(2, 1), add(units3(1, 0), units3(2, 1))
    a = add(eye(3), w)
    square = mul(e, e)
    require(mul(e, w) == zeros(3) and mul(w, e) == square != zeros(3)
            and power(e, 3) == zeros(3), "wrong dropped-involution counterexample")
    require(mul(add(a, e, -1), add(a, e)) == power(a, 2), "counterexample failed to reset")
    return True


def cex_drop_nilpotent_E():
    i = eye(2)
    e = table(2, lambda a, b: int(a != b))
    h = table(2, lambda a, b: (1 if a == 0 else -1) * int(a == b))
    require(mul(e, e) == i and mul(h, h) == i and mul(mul(h, e), h) == neg(e),
            "wrong non-nilpotent error counterexample")
    require(mul(add(i, e, -1), add(i, e)) == zeros(2),
            "alternating product should vanish at the first period and remain zero")
    return True


def cex_additive_vs_multiplicative():
    e = add(units3(1, 0), units3(2, 1))
    i, z = eye(3), zeros(3)
    square = mul(e, e)
    monodromy = mul(add(i, e, -1), add(i, e))
    require(add(e, e, -1) == z and square != z and mul(square, e) == z
            and monodromy == add(i, square, -1) and mul(square, square) == z,
            "wrong additive/multiplicative counterexample")
    # N^2 = 0 makes the affine-in-k formula an induction over every k.
    require(mul(monodromy, square) == square and square[2][0] == 1,
            "missing the unbounded linear coefficient")
    for k in (0, 1, 2, 31):
        require(power(monodromy, k) == add(i, square, -k), "linear growth identity failed")
    return Claim(ADDITIVE_DOMAIN, sha(json_bytes({"W": z, "E": e, "sigma": [1, -1]})))


def decode_half(word: str) -> Fraction:
    require(bool(re.fullmatch("[0-9a-f]{4}", word)), "invalid binary16 hex", ErrorCode.BAD_SPATIAL_RECEIPT)
    bits = int(word, 16)
    exponent, mantissa = (bits >> 10) & 31, bits & 1023
    require(exponent != 31, "nonfinite binary16", ErrorCode.BAD_SPATIAL_RECEIPT)
    signed = -1 if bits >> 15 else 1
    ticks = ((1024 + mantissa) << (exponent - 1)) if exponent else mantissa
    return Q(signed * ticks, 1 << 24)


def check_spatial_witness(raw: bytes | None = None, *, expected_claim=None):
    """Decode the recorded M1 Max ANE spatial slots using the Q15.16 RNA rule."""
    raw = SPATIAL_SOURCE.read_bytes() if raw is None else raw
    code = ErrorCode.BAD_SPATIAL_RECEIPT
    require(type(raw) is bytes and raw.isascii(), "invalid spatial receipt bytes", code)
    lines = raw.decode("ascii").splitlines()
    require(len(lines) == 75 and lines[0] == "plan ane=6 cpu=3 gpu=0", "wrong placement plan", code)
    ops = [re.fullmatch(r"    op\[(\d{2})\] (ios18\.(?:cast|conv|concat)) +out=(\w+) +-> (CPU|ANE)", s)
           for s in lines[1:10]]
    require(all(ops), "malformed operation receipt", code)
    convs = [(m[3], m[4]) for m in ops if m[2] == "ios18.conv"]
    require(convs == [(f"conv_{i}", "ANE") for i in range(5)]
            and sum(m[4] == "ANE" for m in ops) == 6
            and len({m[1] for m in ops}) == 9, "target convolution placement differs", code)
    metadata = re.fullmatch(r"ane0_rd=([1-9]\d*) dcs=([1-9]\d*) calls=5", lines[10])
    require(metadata is not None, "missing ANE hardware counters", code)
    tau = Q(1, 1 << 16)
    weight = Q(1, 64)
    for i in range(32):
        sign, n = (-1) ** i, (i % 16) // 2 + 1
        offset = 1 if i < 16 else 3
        errors = []
        for gain in (1, 2):
            slot = 2 * i + gain - 1
            parts = lines[11 + slot].split()
            require(len(parts) == 5 and parts[:2] == ["slot", str(slot)], "slot mismatch", code)
            x, measured, companion = map(decode_half, parts[2:])
            require(x == Q(sign * gain * (4 * n + offset), 4096)
                    and companion == 10000 * gain, f"wrong operands at slot {slot}", code)
            unrounded_ticks = x * weight / tau
            magnitude = abs(unrounded_ticks) + Q(1, 2)
            rna = sign * (magnitude.numerator // magnitude.denominator)
            require(measured == rna * tau, f"RNA mismatch at slot {slot}", code)
            errors.append((measured - x * weight) / gain)
        quarter = sign * tau / 4
        require(errors == ([-quarter, quarter] if i < 16 else [quarter, quarter]),
                f"wrong decoded errors for pair {i}", code)
    require(sha(raw) == SPATIAL_SHA, "receipt differs from recorded bytes", ErrorCode.HELPER_DIGEST_DRIFT)
    claim = Claim(SPATIAL_DOMAIN, SPATIAL_SHA)
    if expected_claim is not None:
        bind_claim(claim, expected_claim)
    return claim, {"state": ProofState.SAMPLED.name, "scope": claim.domain, "slots": 64,
                   "opposite_error_pairs": 16, "same_sign_controls": 16,
                   "ane_convolutions": 5, "dcs_bytes": int(metadata[2]), "ane_read_bytes": int(metadata[1])}


def verify_exact():
    zonotopes = [check_walsh_zonotope(r) for r in range(2, 6)]
    w, e, h = walsh_shear(6)
    short = mode_check(mode_infer(w, e, h, 48, rounded=True))
    require(len(short.sigma) == 48 and len(thue_morse(6)) == 64, "length-48 witness failed")
    cex_drop_involution()
    cex_drop_nilpotent_E()
    cex_additive_vs_multiplicative()
    _, spatial = check_spatial_witness()
    return {"status": "PASS", "algebra_certificates": 5, "order_six_period": len(short.sigma),
            "coboundary_frames": sum(z["period"] for z in zonotopes) + len(short.sigma),
            "zonotope_frames": sum(z["horizon"] for z in zonotopes),
            "zonotopes": zonotopes, "sharpness_counterexamples": 3, "zonotope_helper_sha256": ZONOTOPE_SHA,
            "recorded_spatial_sha256": SPATIAL_SHA, "spatial": spatial}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command")
    infer = commands.add_parser("infer", help="infer from a JSON matrix input")
    infer.add_argument("input", type=Path)
    check = commands.add_parser("check", help="replay an inferred certificate")
    check.add_argument("certificate", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "infer":
            payload = fields(read_json(args.input.read_bytes()), "W E H max_period rounded")
            cert = mode_infer(payload["W"], payload["E"], payload["H"], payload["max_period"],
                              rounded=payload["rounded"])
            sys.stdout.buffer.write(cert.wire)
        elif args.command == "check":
            replay = mode_check(args.certificate.read_bytes())
            sys.stdout.buffer.write(json_bytes({"state": replay.state.name, "r": replay.r,
                                               "claim_id": replay.claim.claim_id,
                                               "period": len(replay.sigma), "bound": replay.bound}))
        else:
            sys.stdout.buffer.write(json_bytes(verify_exact()))
    except (VerificationError, OSError) as exc:
        print(exc, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
