"""Exact resident allocation for declared, synthetic checkpoint layouts.

A decision covers all the projections in one layer group. The solver makes
no claim of optimality across different architectures, cache settings or
expert rankings. Tied weights occur once. All sizes here are bytes.
"""
from __future__ import annotations

import argparse
from dataclasses import asdict, dataclass
from fractions import Fraction as F
from functools import lru_cache
from hashlib import sha256
import json
from math import lcm
from pathlib import Path


GIB = 1 << 30
RTX = "RTX 3080"
MAC = "M1 Max"
LIMITS = {RTX: F(36, 5), MAC: F(52)}
CONTEXTS = (4096, 16384, 65536)
RATES = (2, 3, 4)


@dataclass(frozen=True)
class Profile:
    width: int
    mlp: int
    layers: int
    kv_heads: int
    vocab: int
    head_dim: int = 128
    experts: int = 0
    active: int = 0
    shared_mlp: int = 0
    visits: int = 1
    attention_every: int = 1
    kv_share: int = 1


# These are sizing hypotheses, never checkpoint metadata. The canonical
# projection inventory below defines exactly which tensors are included.
PROFILES = {
    "Dory-8B": Profile(4096, 15360, 32, 8, 131072, visits=2),
    "Qwen4-35B-A3B": Profile(2048, 1024, 42, 4, 131072, experts=128,
                             active=8, shared_mlp=1024),
    "Gemma-4": Profile(3072, 12288, 32, 8, 262144, kv_share=2),
    "Nemotron-3.5-8B": Profile(4096, 15360, 32, 8, 131072, attention_every=4),
    "Inkling-2-Mini": Profile(2048, 1536, 24, 4, 65536, experts=32, active=4),
    "Glimmer-1.5": Profile(4096, 14336, 32, 8, 65536),
    "Mistral-5-Nano": Profile(3072, 8192, 28, 8, 131072),
}
_FIXTURE = "tiny-hybrid"
_MINI = Profile(64, 128, 2, 1, 128, head_dim=64, experts=2, active=1,
                attention_every=2)


@dataclass(frozen=True)
class Choice:
    cost: int
    gain: F
    bits: int


def allocate(menus: list[list[Choice]], budget: int) -> tuple[int, F, tuple[int, ...]]:
    """Maximise total gain under an integer cost ceiling, then minimise cost.

    A state is (spent, gain, prefix). At a fixed depth any cheaper prefix
    with at least as much gain admits every continuation of a dearer one.
    No discretisation of costs or values. Worst case exponential frontier.
    """
    if type(budget) is not int or budget < 0:
        raise ValueError("nonnegative integer byte budget required")
    scale = 1
    for row in menus:
        if not row:
            raise ValueError("empty menu")
        for x in row:
            if (type(x.cost) is not int or x.cost < 0 or type(x.gain) not in (int, F)
                    or x.gain < 0 or type(x.bits) is not int):
                raise ValueError("nonnegative integral costs and exact gains required")
            scale = lcm(scale, x.gain.denominator)
    if sum(min(x.cost for x in row) for row in menus) > budget:
        raise ValueError("no feasible assignment")
    best = [max(row, key=lambda x: (x.gain, -x.cost)) for row in menus]
    cost = sum(x.cost for x in best)
    if cost <= budget:
        return cost, sum((x.gain for x in best), F(0)), tuple(x.bits for x in best)

    states = {0: (0, ())}
    reserved = sum(min(x.cost for x in row) for row in menus)
    for row in menus:
        reserved -= min(x.cost for x in row)
        cap = budget - reserved
        candidate = {}
        for x in row:
            gain = int(scale * x.gain)
            for prev, (value, path) in states.items():
                spent = prev + x.cost
                if spent > cap:
                    continue
                value += gain
                if spent not in candidate or candidate[spent][0] < value:
                    candidate[spent] = (value, path + (x.bits,))
        states = {}
        highest = -1
        for spent in sorted(candidate):
            value, path = candidate[spent]
            if value > highest:
                highest = value
                states[spent] = value, path
    spent = max(states)
    value, path = states[spent]
    return spent, F(value, scale), path


@dataclass(frozen=True)
class Group:
    name: str
    # Templates use {e} for the stable logical expert index.
    matrices: tuple[tuple[str, int, int, str], ...]
    prior: F = F(0)
    kappa: F = F(0)
    first: int = 0
    repeat: int = 1
    host: bool = False

    @property
    def count(self):
        return self.repeat * sum(r * c for _, r, c, _ in self.matrices)

    def sizes(self, bits):
        """Code plane or raw, group scales, and headers with sidecars."""
        if not self.prior:
            if bits != 32:
                raise ValueError("protected slice")
            return (4 * self.count, 0, 0)
        if bits not in RATES or any(c % 64 for _, _, c, _ in self.matrices):
            raise ValueError("invalid rate or grouping")
        overhead = self.repeat * sum(64 + c + 256 for _, _, c, _ in self.matrices)
        return (self.count * bits // 8, self.count // 32, overhead)

    def loss(self, bits):
        # First differences of this nonnegative proxy are increasing.
        return self.count * self.prior / (4 ** bits)

    def choices(self):
        base = self.loss(min(RATES))
        return [Choice(self.sizes(b)[0], base - self.loss(b), b) for b in RATES]


def _layout(p, hot):
    """Canonical input-major column convention, fused gate and up rows."""
    d = p.width
    kv = p.kv_heads * p.head_dim
    yield Group("tied", (("embedding", p.vocab, d, "linear"),), F(2), F(4))
    yield Group("final_norm", (("final_norm", 1, d, "norm"),))
    for i in range(p.layers):
        prefix = f"layers.{i}."
        keep = [(prefix + n, 1, d, "norm") for n in ("norm_in", "norm_out")]
        # Rational, depth-dependent stress priors. Replace by calibration
        # estimates before interpreting the proxy as a quality estimate.
        depth = 1 + F(i + 1, p.layers)
        if (i + 1) % p.attention_every == 0:
            yield Group(prefix + "attn", (
                (prefix + "attn.qkv", d + 2 * kv, d, "linear"),
                (prefix + "attn.o", d, d, "linear")), 2 * depth, F(7))
        else:
            keep.append((prefix + "ssm.diagonal", 1, d, "transition"))
            yield Group(prefix + "ssm", (
                (prefix + "ssm.in", 2 * d, d, "linear"),
                (prefix + "ssm.out", d, d, "linear")), 3 * depth, F(37))
        if p.experts:
            keep.append((prefix + "router", p.experts, d, "router"))
        yield Group(prefix + "protected", tuple(keep))
        f = p.shared_mlp if p.experts else p.mlp
        if f:
            yield Group(prefix + "mlp", (
                (prefix + "mlp.gate_up", 2 * f, d, "linear"),
                (prefix + "mlp.down", d, f, "linear")),
                depth, (F(96), F(55), F(12), F(32))[i % 4])
        if p.experts:
            pool = ((prefix + "experts.{e}.gate_up", 2 * p.mlp, d, "linear"),
                    (prefix + "experts.{e}.down", d, p.mlp, "linear"))
            for label, first, count, host in (
                    ("hot", 0, hot, False), ("cold", hot, p.experts - hot, True)):
                if count:
                    yield Group(prefix + label, pool, depth * F(p.active, p.experts),
                                F(82) if i % 3 == 0 else F(28), first, count, host)


def _cache(p, length):
    # Half-precision HKV. A suffix per executed owner, and cold K/V codes,
    # two rectangular maps and two endpoint arrays per span and head.
    attention = p.layers // p.attention_every
    owners = p.visits * ((attention + p.kv_share - 1) // p.kv_share)
    width, span, rank, block = p.head_dim, 2, p.head_dim // 2, 32
    hot = min(128, length // 2)
    cold = length - hot
    bundles = (owners + span - 1) // span
    unit = 2 * 2 * p.kv_heads
    suffix = unit * owners * hot * width
    codes = unit * bundles * rank * cold
    maps = unit * bundles * rank * width
    boxes = unit * bundles * rank * ((cold + block - 1) // block)
    return dict(owners=owners, span=span, rank=rank, block=block, hot=hot,
                item_bytes=2, suffix=suffix, codes=codes, maps=maps, boxes=boxes,
                total=suffix + codes + maps + boxes,
                dense=unit * owners * width * length)


def _scratch(p, length, staging):
    """Explicit reserved buffers for one stream and tiled prefill."""
    tile = min(length, 256)
    scan = p.layers - p.layers // p.attention_every
    return dict(
        runtime_reserve=384 << 20,
        activations=4 * tile * (6 * p.width + 2 * max(p.mlp, p.shared_mlp)
                                + 2 * p.kv_heads * p.head_dim),
        attention=4 * tile * (p.width // p.head_dim) * min(length, 1024),
        graph=16 * length * 8,
        logits=4 * p.vocab,
        scan=4 * scan * p.width * 128,
        pcie_double_buffer=staging,
    )


def _resident(p, hot, cache, length):
    groups = list(_layout(p, hot))
    staging = 0
    dev = [g for g in groups if not g.host]
    if hot < p.experts:
        example = next(g for g in groups if g.host)
        staging = 2 * (sum(example.sizes(4)) // example.repeat)
    scratch = _scratch(p, length, staging)
    scales = metadata = protected = 0
    for g in dev:
        w, s, m = g.sizes(2 if g.prior else 32)
        if not g.prior:
            protected += w
        scales += s
        metadata += m
    # A resident index entry for every matrix, including host tensors.
    descriptors = 64 * sum(len(g.matrices) * g.repeat for g in groups)
    metadata += descriptors
    fixed = protected + scales + metadata + sum(scratch.values()) + cache["total"]
    return groups, scratch, protected, scales, metadata, descriptors, fixed


def _placement(p, target, cache, length, budget):
    """Lexicographic expert residency policy, followed by the rate solver.

    Keep the largest ranked prefix compatible with a uniform 3-bit trial.
    Search descending, including the discontinuity when staging disappears.
    The host is a separate store. Traffic is charged by logical dispatch.
    """
    if target == MAC or not p.experts:
        return p.experts
    for hot in range(p.experts, -1, -1):
        groups, *_, fixed = _resident(p, hot, cache, length)
        if fixed + sum(g.sizes(3)[0] for g in groups if g.prior and not g.host) <= budget:
            return hot
    # If even the common backbone needs a lower rate, allow the solver
    # to try its full menu with all experts streamed.
    return 0


def _group_record(g, bits):
    info = dict(group=g.name, bits=bits, location="host" if g.host else "device",
                first=g.first, repeat=g.repeat, matrices=g.matrices,
                bytes=sum(g.sizes(bits)))
    if g.prior:
        info.update(sensitivity=str(g.prior), kappa_prior=str(g.kappa),
                    route_prior="W80" if g.kappa <= 40 else "RVQ" if g.kappa >= 80 else "LUT")
    return info


def _expand(plan):
    for group in plan["groups"]:
        b = group["bits"]
        first = group["first"]
        for expert in range(first, first + group["repeat"]):
            for name, rows, cols, role in group["matrices"]:
                n = rows * cols
                size = 4 * n if b == 32 else (8 * b + 2) * (n // 64) + 320 + cols
                yield dict(name=name.format(e=expert), shape=[rows, cols], bits=b,
                           role=role, location=group["location"], bytes=size)


def _canonical(x):
    return json.dumps(x, sort_keys=True, separators=(",", ":"), allow_nan=False)


@lru_cache(maxsize=48)
def _encoded(model, target, context):
    p = _MINI if model == _FIXTURE else PROFILES[model]
    limit = LIMITS[target]
    budget = int(limit * GIB)
    cache = _cache(p, context)
    hot = _placement(p, target, cache, context, budget)
    groups, scratch, protected, scales, metadata, descriptors, fixed = _resident(
        p, hot, cache, context)
    variable = [g for g in groups if g.prior and not g.host]
    used, gain, bits = allocate([g.choices() for g in variable], budget - fixed)
    rates = iter(bits)
    records = []
    loss = F(0)
    host_w = host_s = host_m = 0
    for g in groups:
        b = (4 if g.host else next(rates)) if g.prior else 32
        if g.host:
            w, s, m = g.sizes(b)
            host_w += w
            host_s += s
            host_m += m
        if g.prior:
            loss += g.loss(b)
        records.append(_group_record(g, b))
    staging = scratch["pcie_double_buffer"]
    plan = dict(
        schema="siliforge.plan/1",
        model=model, target=target, context=context, profile=asdict(p),
        assumptions="Synthetic layout, sensitivity, kurtosis and expert popularity order. "
                    "Verify the inventory and remeasure each matrix before deployment.",
        parameters=sum(g.count for g in groups),
        memory=dict(weights=used + protected, scales=scales, metadata=metadata,
                    kv=cache["total"], scratch=sum(scratch.values()),
                    total=fixed + used, budget=budget, free=budget - fixed - used),
        host=dict(weights=host_w, scales=host_s, metadata=host_m, staging=staging,
                  total=host_w + host_s + host_m + staging),
        placement=dict(hot_per_layer=hot, cold_per_layer=p.experts - hot,
                       order="stable IDs ranked by assumed frequency, hot first",
                       policy="maximum uniform 3-bit prefix on discrete memory, "
                              "all resident on unified memory, cold stored at 4 bits",
                       pcie_worst_bytes_per_token=p.visits * p.layers *
                       min(p.active, p.experts - hot) * (staging // 2)),
        optimization=dict(rates=RATES, gain_vs_2bit=str(gain), loss=str(loss),
                          objective="minimise sum(count * sensitivity / 4^bits) by group "
                                    "at fixed placement, then minimise bytes",
                          capacity_gib=str(limit), fixed_bytes=fixed,
                          code_budget=budget - fixed, code_used=used),
        cache=cache, buffers=scratch, index_bytes=descriptors,
        protected_bytes=protected, groups=records)
    digest = sha256()
    for item in _expand(plan):
        digest.update((_canonical(item) + "\n").encode())
    plan["inventory_sha256"] = digest.hexdigest()
    return _canonical(plan)


def make_plan(model, target, context):
    if (type(context) is not int or context not in CONTEXTS or type(model) is not str
            or model not in PROFILES or type(target) is not str or target not in LIMITS):
        raise ValueError("unsupported model, target or context")
    return json.loads(_encoded(model, target, context))


def fixture_plan():
    """A tiny, separately named contract for conversion and guard tests."""
    return json.loads(_encoded(_FIXTURE, RTX, 256))


def verify(plan):
    """Reject edits to parameters, calibration priors, rates or size claims."""
    try:
        expected = (fixture_plan() if plan["model"] == _FIXTURE else
                    make_plan(plan["model"], plan["target"], plan["context"]))
        if _canonical(plan) != _canonical(expected):
            raise ValueError("noncanonical plan")
    except (KeyError, TypeError, OverflowError) as exc:
        raise ValueError("invalid plan") from exc


def tensors(plan):
    verify(plan)
    yield from _expand(plan)


def manifest(model, target):
    return dict(schema="siliforge.manifest/1", model=model, target=target,
                plans=[make_plan(model, target, n) for n in CONTEXTS])


def _unique(pairs):
    out = {}
    for name, value in pairs:
        if name in out:
            raise ValueError("duplicate key")
        out[name] = value
    return out


def read_plan(path, context):
    obj = json.loads(Path(path).read_text(encoding="utf-8"), object_pairs_hook=_unique)
    try:
        plan = make_plan(obj["model"], obj["target"], context)
        if _canonical(obj) != _canonical(manifest(plan["model"], plan["target"])):
            raise ValueError("manifest differs from recomputed assignments")
        return plan
    except (TypeError, KeyError, OverflowError) as exc:
        raise ValueError("invalid manifest") from exc


def emit(directory):
    directory = Path(directory)
    directory.mkdir(exist_ok=True, parents=True)
    for model in PROFILES:
        for target, slug in ((RTX, "rtx3080"), (MAC, "m1max")):
            key = model.lower().replace(".", "-")
            path = directory / f"{key}-{slug}.json"
            data = manifest(model, target)
            with path.open("x", encoding="utf-8", newline="\n") as handle:
                handle.write(_canonical(data) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="new or empty manifest directory")
    emit(parser.parse_args().output)
