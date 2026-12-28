"""Offline receipts. Fail on drift between raw inputs, dispatch, proofs and scores."""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from score import NULLS, compute, read, validate
from unified_graph_engine.algebra import minors
from unified_graph_engine.engine import Engine
from unified_graph_engine.telemetry import require
from unified_graph_engine.workload import cases


class Recorded:
    def infer(self, prompt, labels, mode, evidence):
        return {k: self.row[k] for k in ("choice", "margin", "scores") if k in self.row}


def replay():
    score = compute()
    require(read("scorecard") == score, "stale decisions")
    changes = {}
    for name in ["A", "B", "D", "five", *NULLS]:
        old = validate("initial/core-" + name)
        require(len(old["rows"]) == 2560, "short window size")
        main = read("core-" + name)
        require(main["metrics"]["repeats"] == 8, "primary window")
        changes[name] = {
            key: sum(
                a[key] != b[key] for a, b in zip(old["rows"], main["rows"], strict=True)
            )
            for key in ("pred", "choice", "passes", "dispatch")
        }
    require(
        all(
            read("training")[key] == read("initial/training")[key]
            for key in ("training_hash", "test_hash")
        ),
        "split changed",
    )
    require(read("initial/core-exit")["nvidia_smi_exit_mib"] < 50, "initial exit")
    require(read("initial/core-device")["cleanup_bytes"] == 0, "initial cleanup")
    trials = cases()
    replayed = 0
    for arm in ["D", "rename", "random", *NULLS]:
        backend = Recorded()
        engine = Engine(backend, arm, read("workload")["mask"])
        for i, (q, r) in enumerate(
            zip(trials, read("mixed-" + arm)["rows"], strict=True)
        ):
            backend.row = r
            result = json.loads(json.dumps(engine.run(q, i)))
            for key in (
                "dispatch",
                "pred",
                "proof",
                "edit",
                "target",
                "order",
                "budget",
            ):
                require(result[key] == r[key], f"{arm} {i} {key}")
            replayed += 1
    for arm in ["A", "B", "C", "D", "rename", "random", *NULLS]:
        for r in read("mixed-" + arm)["rows"]:
            require(len(r["ids"]) == r["tokens"], "count")
            if r["regime"] != "R4":
                require(
                    r["choice"] == r["scores"].index(max(r["scores"])),
                    "closed-set score",
                )
    full, adaptive, hybrid, five = (
        read("core-" + a)["rows"] for a in ("A", "B", "D", "five")
    )
    for a, b, d, f in zip(full, adaptive, hybrid, five, strict=True):
        if b["passes"] == 4:
            require(a["choice"] == b["choice"], "full vs adaptive")
        expected = f if d["order"] == 5 else a if d["order"] >= 3 else b
        require(
            (expected["choice"], expected["passes"]) == (d["choice"], d["passes"]),
            "floor",
        )
    for arm in NULLS:
        for d, r in zip(hybrid, read("core-" + arm)["rows"], strict=True):
            require(
                all(
                    d[k] == r[k]
                    for k in ["choice", "passes", "target", "dispatch", "margin"]
                ),
                "null drift",
            )
    copy = read("copy")
    require(
        all(copy["turbo"][k] == copy["suffix-pld"][k] for k in ("ids", "cache")),
        "copy check",
    )
    p = read("prefill")
    require(
        p["max_difference"] == 0 and p["generated_cache"] == p["reference_cache"],
        "prefill",
    )
    w = read("walsh")
    require({int(k): v for k, v in w["maximal_minors"].items()} == minors(), "Walsh")
    rne = read("alphabet")
    tables = list(rne["tables"].values())
    require(
        sum(any(t["patterns"].values()) for t in tables) == rne["failed"],
        "alphabet count",
    )
    for name, n in rne["patterns"].items():
        require(sum(t["patterns"][name] for t in tables) == n, "pattern count")
    require(len(tables) == read("serial")["books"] == 202, "inventory")
    return {
        "replayed": replayed,
        "core_histories": len(full),
        "telemetry_windows": 29,
        "codebooks": len(tables),
        "decisions": score["decisions"],
        "core_run_changes": changes,
    }


if __name__ == "__main__":
    print(json.dumps(replay(), indent=2))
