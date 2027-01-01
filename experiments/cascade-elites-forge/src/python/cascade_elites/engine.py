"""Deterministic, maximising MAP-Elites. Domain callbacks must be pure."""
from __future__ import annotations

import json
import os
import tempfile
from dataclasses import dataclass
from fractions import Fraction
from hashlib import sha256
from pathlib import Path
from random import Random
from typing import Protocol

Genome = tuple[int, ...]
Exact = int | Fraction


class Domain(Protocol):
    identity: str
    widths: tuple[int, ...]
    def sample(self, rng: Random) -> Genome: ...
    def mutate(self, parent: Genome, feedback: dict, rng: Random) -> Genome: ...
    def stage0(self, g: Genome) -> dict: ...
    def stage1(self, g: Genome) -> dict: ...
    def stage2(self, g: Genome) -> dict: ...
    def stage3(self, g: Genome) -> dict: ...


class Mutator(Protocol):
    def __call__(self, parent: Genome, feedback: dict, rng: Random) -> Genome: ...


def _encode(obj):
    if isinstance(obj, Fraction):
        return {"$rational": [obj.numerator, obj.denominator]}
    raise TypeError(type(obj).__name__)


def _decode(obj):
    if "$rational" in obj:
        if len(obj) != 1:
            raise ValueError("reserved key")
        return Fraction(*obj["$rational"])
    return obj


def canonical(obj) -> bytes:
    return json.dumps(obj, default=_encode, sort_keys=True, ensure_ascii=True,
                      allow_nan=False, separators=(",", ":")).encode()


def digest(obj) -> str:
    return sha256(canonical(obj)).hexdigest()


def _load(data):
    return json.loads(data, object_hook=_decode)


def _validate(x):
    if type(x) in (int, Fraction, str, bool, type(None)):
        return
    if type(x) is dict and all(type(k) is str and k != "$rational" for k in x):
        for y in x.values():
            _validate(y)
    elif type(x) in (tuple, list):
        for y in x:
            _validate(y)
    else:
        raise TypeError("expected exact JSON data")


def _exact(x):
    if type(x) not in (int, Fraction):
        raise TypeError("expected int or Fraction")
    return x


@dataclass(frozen=True)
class Entry:
    genome: Genome
    score: Exact
    secondary: Exact
    features: tuple[Exact, ...]
    artifact: bytes

    @property
    def rank(self):
        return self.score, self.secondary, self.features, self.genome

    @property
    def feedback(self):
        return _load(self.artifact)


class Archive:
    """One winner per cell. Retain trade-offs independently of cell eviction."""
    def __init__(self, widths, islands):
        if not widths or any(type(w) is not int or w <= 0 for w in widths):
            raise ValueError("positive integer bin widths required")
        if type(islands) is not int or islands < 1:
            raise ValueError("positive island count required")
        self.widths = tuple(widths)
        self.cells = [{} for _ in range(islands)]
        self.frontier = {}
        self.best = [None] * islands

    def bin(self, features):
        return tuple(_exact(f) // w for f, w in zip(features, self.widths, strict=True))

    def insert(self, i, e: Entry):
        key = self.bin(e.features)
        x, y = _exact(e.score), _exact(e.secondary)
        cells = self.cells[i]
        front = self.frontier
        if (x, y) in front:
            if front[x, y].rank < e.rank:
                front[x, y] = e
        elif not any(a >= x and b >= y for a, b in front):
            for pair in [(a, b) for a, b in front if a <= x and b <= y]:
                del front[pair]
            front[x, y] = e

        if key in cells and cells[key].rank >= e.rank:
            return False
        cells[key] = e
        if self.best[i] is None or self.best[i].rank < e.rank:
            self.best[i] = e
        return True

    def migrate(self):
        changed = []
        for i, entry in enumerate(tuple(self.best)):
            dest = (i + 1) % len(self.cells)
            if entry is not None and self.insert(dest, entry):
                changed.append([i, dest, entry.genome])
        return changed


def cascade(domain, genome):
    """Each stage must explicitly return a boolean verdict. Stop on first failure."""
    if type(genome) is not tuple or any(type(x) is not int for x in genome):
        raise TypeError("mutators must return tuples of integers")
    trace = []
    for k in range(4):
        report = getattr(domain, f"stage{k}")(genome)
        _validate(report)
        if type(report.get("ok")) is not bool:
            raise ValueError("missing stage verdict")
        if not report["ok"] and len(report) < 2:
            raise ValueError("rejections need a diagnostic")
        if k == 2 and report["ok"]:
            _exact(report["score"])
            _exact(report["secondary"])
            if len(report["features"]) != len(domain.widths):
                raise ValueError("feature dimension mismatch")
            for feature in report["features"]:
                _exact(feature)
            if len(report) < 5:
                raise ValueError("a score needs an obstruction or witness")
        if k == 3 and report["ok"]:
            for key, value in report.get("bind", {}).items():
                if key not in trace[2] or canonical(value) != canonical(trace[2][key]):
                    report = dict(ok=False, kind="certificate_mismatch", field=key,
                                  expected=value, actual=trace[2].get(key))
                    break
        trace.append(report)
        if not report["ok"]:
            break
    return trace


class CascadeElites:
    """Single writer. Resume from a separately pinned checkpoint digest."""
    def __init__(self, domain: Domain, seed: int, mode="elites", *, islands=4,
                 migration=48, exploit=70, restart=5, mutator: Mutator | None = None,
                 mutator_id=None, timeout=None):
        if mode not in ("random", "chain", "elites"):
            raise ValueError(mode)
        if not 0 <= exploit <= 100 - restart <= 100 or migration <= 0:
            raise ValueError("invalid policy")
        if mutator is not None and not mutator_id:
            raise ValueError("supply a stable mutator_id for replay")
        if timeout is not None and (timeout < .001 or round(timeout*1000)/1000 != timeout):
            raise ValueError("timeout must be a positive whole number of milliseconds")
        self.domain = domain
        self.mutate = domain.mutate if mutator is None else mutator
        self.mode = mode
        self.rng = Random(seed)
        self.archive = Archive(domain.widths, islands if mode == "elites" else 1)
        self.timeout = timeout
        self.config = dict(version=1, domain=domain.identity, seed=seed, mode=mode,
                           widths=domain.widths, islands=islands, migration=migration,
                           exploit=exploit, restart=restart, mutator=mutator_id,
                           timeout_ms=None if timeout is None else round(timeout*1000))
        self.head = digest(self.config)
        self.events = []
        self.pending = [None] * len(self.archive.cells)
        self.visits = [0] * 4
        self.failures = [0] * 4
        self.moves = 0

    @property
    def winner(self):
        return max((x for x in self.archive.best if x is not None),
                   key=lambda e: e.rank, default=None)

    def _choose(self, i):
        best = self.archive.best[i]
        if self.mode == "random" or best is None:
            return None
        if self.mode == "chain":
            return best
        roll = self.rng.randrange(100)
        if roll < self.config["restart"]:
            return None
        if roll < self.config["restart"] + self.config["exploit"]:
            return best
        return self.rng.choice(tuple(self.archive.cells[i].values()))

    def _commit(self, i, parent, genome, trace):
        last = trace[-1]
        changed = False
        if last["ok"]:
            if len(trace) != 4:
                raise ValueError("incomplete cascade")
            report = trace[2]
            e = Entry(genome, report["score"], report["secondary"],
                      tuple(report["features"]), canonical(report))
            changed = self.archive.insert(i, e)
            self.pending[i] = None if changed else e.artifact
        else:
            self.failures[len(trace)-1] += 1
            self.pending[i] = canonical(last)
        for k in range(len(trace)):
            self.visits[k] += 1
        moves = []
        if self.mode == "elites" and (len(self.events)+1) % self.config["migration"] == 0:
            moves = self.archive.migrate()
            self.moves += len(moves)
        row = dict(index=len(self.events), island=i, parent=parent, genome=genome,
                   trace=trace, changed=changed, moves=moves, previous=self.head)
        raw = canonical(row)
        self.head = sha256(raw).hexdigest()
        self.events.append(raw)

    def evaluate(self, genome):
        if self.timeout is None:
            return cascade(self.domain, genome)
        from .adapters import isolated
        return isolated(self.domain, genome, self.timeout)

    def step(self):
        i = len(self.events) % len(self.archive.cells)
        parent = self._choose(i)
        if parent is None:
            g = self.domain.sample(self.rng)
        else:
            feedback = parent.feedback
            if self.pending[i] is not None:
                prev = _load(self.pending[i])
                feedback["nonwinner" if prev["ok"] else "rejection"] = prev
            g = self.mutate(parent.genome, feedback, self.rng)
        trace = self.evaluate(g)
        self._commit(i, None if parent is None else parent.genome, g, trace)
        return trace

    def run(self, budget: int):
        for _ in range(budget):
            self.step()
        if self.winner is None:
            raise ValueError("no verified candidates")
        return self.winner

    def checkpoint(self, path):
        path = Path(path)
        raw = canonical(dict(config=self.config, rng=self.rng.getstate(), head=self.head,
                             events=[_load(row) for row in self.events]))
        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
            tmp.write(raw)
            tmp.flush()
            os.fsync(tmp.fileno())
        os.replace(tmp.name, path)
        return sha256(raw).hexdigest()

    @classmethod
    def resume(cls, domain, path, expected, *, mutator=None, mutator_id=None):
        raw = Path(path).read_bytes()
        if sha256(raw).hexdigest() != expected:
            raise ValueError("checkpoint digest mismatch")
        data = _load(raw)
        c = data["config"]
        timeout = c["timeout_ms"]
        run = cls(domain, c["seed"], c["mode"], islands=c["islands"],
                  migration=c["migration"], exploit=c["exploit"], restart=c["restart"],
                  timeout=None if timeout is None else timeout/1000,
                  mutator=mutator, mutator_id=mutator_id)
        if canonical(c) != canonical(run.config):
            raise ValueError("domain or policy mismatch")
        for row in data["events"]:
            g = tuple(row["genome"])
            i = len(run.events) % len(run.archive.cells)
            trace = row["trace"]
            if trace[-1]["ok"] or trace[-1].get("kind") not in ("timeout", "worker_exit"):
                trace = run.evaluate(g)
            run._commit(i, row["parent"], g, trace)
            if run.events[-1] != canonical(row):
                raise ValueError("oracle or event mismatch")
        if run.head != data["head"]:
            raise ValueError("chain mismatch")
        v, state, gaussian = data["rng"]
        run.rng.setstate((v, tuple(state), gaussian))
        return run
