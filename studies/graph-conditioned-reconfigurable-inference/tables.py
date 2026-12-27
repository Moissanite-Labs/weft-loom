"""Readable tables, including a second frontier without oracle information."""
import csv
from fractions import Fraction as F
from io import StringIO
import json
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parent
AXES = ("accuracy", "certified", "calls", "flops", "proposals", "checks")


def frontier(points, target):
    def tuple_of(pt):
        c = pt["totals"]
        return tuple(F(c[k], c["n"])*(1 if i < 2 else -1) for i, k in enumerate(AXES))
    target_vec = tuple_of(target)
    for pt in points:
        v = tuple_of(pt)
        if all(a >= b for a, b in zip(v, target_vec)) and v != target_vec:
            return False
    return True


def tables(result, timing):
    out = StringIO()
    write = csv.writer(out, lineterminator="\n").writerow
    keys = AXES+("integer_ops", "comparisons", "route_integer_ops", "priority_comparisons",
                 "lookup_comparisons", "search_checks", "judge_checks", "graph_bytes",
                 "state_bytes", "failed_branches", "complete")
    write(["suite", "arm", "cap", "cases", *keys, "exact_per_call",
           "frontier_with_oracle", "frontier_without_oracle"])
    for suite in ("ood", "cut", "joint", "retention"):
        points = result["pareto"][suite]
        eligible = [p for p in points if p["arm"] != "oracle_frozen"]
        for p in points:
            c = p["totals"]
            write([suite, p["arm"], p["cap"], c["n"],
                   *[str(F(c[k], c["n"])) for k in keys], p["exact_per_call"],
                   int(frontier(points, p)), int(frontier(eligible, p)) if p in eligible else "NA"])
    latency = StringIO()
    wt = csv.writer(latency, lineterminator="\n").writerow
    wt(["arm", "group", "n", "median_controller_execution_ns", "median_checker_ns"])
    for arm in sorted(timing[str(result["seeds"][0])]):
        for group, lo, hi in (("ood", 0, 64), ("cut", 64, 96), ("joint", 96, 192),
                              ("stream", 192, 232), ("retention", 216, 228)):
            rows = [v for block in timing.values() for v in block[arm][lo:hi]]
            wt([arm, group, len(rows), *[median(x) for x in zip(*rows)]])
    return {"pareto.csv": out.getvalue(), "timing.csv": latency.getvalue()}


if __name__ == "__main__":
    data = json.loads((ROOT/"results.json").read_bytes())
    times = json.loads((ROOT/"experiments"/"latency.json").read_bytes())
    for name, body in tables(data, times).items():
        (ROOT/name).write_text(body)
