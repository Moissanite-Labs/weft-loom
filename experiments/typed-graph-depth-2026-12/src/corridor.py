"""Independent host replay. Initial graph construction is outside the edit clock."""

import json
import statistics
import sys
from pathlib import Path
from time import perf_counter_ns

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unified_graph_engine.memory import Edge, Memory
from unified_graph_engine.telemetry import require
from unified_graph_engine.workload import cases


def replay(rounds=100):
    work = cases()
    rows = []
    for i, q in enumerate(work):
        if not q.edit:
            continue
        times = []
        for _ in range(rounds):
            graph = Memory(work[i - 1].edges)
            t = perf_counter_ns()
            receipt = graph.edit([q.edit], len(q.relations))
            times.append(perf_counter_ns() - t)
            require(graph.cert == Memory(q.edges).cert, "batch disagreement")
            require(
                set(graph.compose(q.start, q.relations)) == {q.options[q.target]},
                "stale read",
            )
        rows.append({"i": i, "receipt": receipt, "ns": times})
    joint = []
    for b in range(1, 7):
        for h in range(1, 7):
            edits = [(None, Edge("a", "owns", str(i), 1, 1)) for i in range(b)]
            graph = Memory()
            item = graph.edit(edits, h)
            require(
                item["width"] == min(b, h) and graph.cert.C == int(b > 1), "row check"
            )
            joint.append(item)
    ring = Memory([Edge("a", "before", "b")])
    cycle = ring.edit(
        [
            (None, Edge("b", "before", "c", 1, 1)),
            (None, Edge("c", "before", "a", 1, 1)),
        ],
        3,
    )
    require(len(ring.cert.path) == 3 and cycle["width"] == 1, "cross-row witness")
    return {
        "rounds": rounds,
        "median_ns": statistics.median(t for r in rows for t in r["ns"]),
        "rows": rows,
        "joint": joint,
        "cross_row": cycle,
    }


if __name__ == "__main__":
    result = replay()
    print("median ns", result["median_ns"])
    (Path(__file__).resolve().parents[1] / "results/corridor.json").write_text(
        json.dumps(result) + "\n"
    )
