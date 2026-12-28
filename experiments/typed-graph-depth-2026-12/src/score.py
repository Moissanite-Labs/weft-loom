"""Recompute decisions from raw trials, re-integrating every NVML window."""

import gzip
import json
import random
import sys
from fractions import Fraction
from itertools import pairwise
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unified_graph_engine.algebra import cliff
from unified_graph_engine.scoring import distribution, gates, summary
from unified_graph_engine.telemetry import Sample, energy, require
from unified_graph_engine.workload import SEED, cases

OUT = Path(__file__).resolve().parents[1] / "results"
NULLS = ["S" + str(i) for i in range(1, 6)]


def read(name):
    # Fresh measurements take priority over the compressed reference traces.
    path = OUT / (name + ".json")
    if path.exists():
        return json.loads(path.read_text())
    with gzip.open(OUT / "raw" / (name + ".json.gz"), "rt") as f:
        return json.load(f)


def validate(name):
    raw = read(name)
    m = raw["metrics"]
    trace = read(name + "-nvml")
    require(trace["columns"] == list(Sample._fields), "telemetry schema")
    samples = list(map(Sample._make, trace["samples"]))
    require(all(a.t < b.t for a, b in pairwise(samples)), "clock")
    rows = raw["rows"]
    n = sum(r.get("tokens", 1) for r in rows) * m.get("repeats", 1)
    require(n == m["tokens"] and n / (m["end"] - m["start"]) == m["tok_s"], "time")
    recomputed = energy(samples, m["start"], m["end"], n, "NVML")
    require(all(m[k] == v for k, v in recomputed.items()), name + " energy drift")
    require(m["max_sample_gap_ms"] == 1000 * recomputed["max_sample_gap_s"] < 50, "gap")
    return raw


def compute():
    data = {}
    for suite, arms in [
        ("mixed", ["A", "B", "C", "D", "rename", "random"]),
        ("core", ["A", "B", "D", "five"]),
    ]:
        require(
            read(suite + "-device")["cleanup_bytes"] == 0
            and read(suite + "-exit")["nvidia_smi_exit_mib"] < 50,
            "cleanup",
        )
        results = {a: validate(suite + "-" + a) for a in arms + NULLS}
        table = {a: summary(raw, suite == "mixed") for a, raw in results.items()}
        for k in ("multi", "hard"):
            table[k + "_null"] = distribution([table[a][k]["accuracy"] for a in NULLS])
        data[suite] = table
        if suite == "core":
            ref = results["A"]["rows"]
            for raw in results.values():
                require(
                    [(q["order"], q["target"]) for q in raw["rows"]]
                    == [(q["order"], q["target"]) for q in ref],
                    "unpaired core",
                )
            continue
        fixture = cases()
        mask = [bool(q.edges) for q in fixture]
        random.Random(SEED + 3).shuffle(mask)
        require(
            json.loads(json.dumps([vars(q) for q in fixture]))
            == read("workload")["cases"],
            "workload drift",
        )
        require(
            mask == [q["dispatch"] for q in results["random"]["rows"]],
            "random schedule",
        )
        require(table["D"]["dispatches"] == sum(mask), "unmatched dispatch")
        for i, q in enumerate(fixture):
            for a, raw in results.items():
                r = raw["rows"][i]
                require(
                    (r["i"], r["target"], r["regime"]) == (i, q.target, q.regime),
                    "unpaired cases",
                )
                if a in ("C", "D"):
                    require(
                        r["input_tokens"]
                        == results["B"]["rows"][i]["input_tokens"] + 96 * bool(q.edges),
                        "budget",
                    )
                if a == "D" and q.edit:
                    rec = r["edit"]
                    require(rec["width"] == min(rec["b"], rec["h"]), "edit budget")
        table["prose_changes"] = {
            arm: sum(
                x != y
                for a, b in zip(results["B"]["rows"], results[arm]["rows"], strict=True)
                if a["regime"] == "R4"
                for x, y in zip(a["ids"], b["ids"], strict=True)
            )
            for arm in ("A", "D")
        }
    table = data["mixed"]
    d, b = table["D"], table["B"]
    rank = read("rank")
    require(
        rank == [row for size in (3, 4, 8, 12, 16) for row in cliff(size)],
        "CPU/CUDA rank disagreement",
    )
    worst = max(Fraction(r["reencode"]["measured"]) for r in rank)
    data["inputs"] = {
        "accuracy": d["hard"]["accuracy"],
        "delta_pp": 100 * (d["hard"]["accuracy"] - b["hard"]["accuracy"]),
        "auroc": d["contradiction"]["auroc"],
        "speed": d["metrics"]["tok_s"] / b["metrics"]["tok_s"],
        "efficiency": d["metrics"]["energy_tok_per_j"]
        / b["metrics"]["energy_tok_per_j"],
        "mib": read("residence")["gpu_delta_bytes"] / 2**20,
        "gap_pp": 100 * (d["multi"]["accuracy"] - table["multi_null"]["mean"]),
        "rank": float(worst),
        "forbidden": read("alphabet")["failed"],
    }
    data["decisions"] = gates(**data["inputs"])
    return data


if __name__ == "__main__":
    result = compute()
    print(result["inputs"], result["decisions"])
    (OUT / "scorecard.json").write_text(
        json.dumps(result, allow_nan=False, indent=2) + "\n"
    )
