"""Check the theorem audit and compare freshly reproduced data with the snapshot."""
import csv
from fractions import Fraction
from hashlib import sha256
import json
from pathlib import Path
import re
from statistics import median
import sys


def check(condition, message):
    if not condition:
        raise SystemExit(message)


def formal(source, build, replay, target):
    code = source.read_text()
    check(re.findall(r"^import .*", code, re.M) == ["import Init"], "unexpected dependency")
    check(not re.search(r"\b(?:sorry|admit|axiom|unsafe|native_decide)\b", code),
          "unexpected declaration or tactic")
    names, scope = [], []
    for line in code.splitlines():
        if line.startswith("namespace "):
            scope.append(line.split()[1])
        elif line.startswith("end "):
            check(scope.pop() == line.split()[1], "mismatched namespace")
        elif line.startswith("theorem "):
            names.append(".".join(scope+[line.split()[1]]))
    trace = build.read_text()
    found = re.findall(r"'([^']+)' does not depend on any axioms", trace)
    check(len(names) and sorted(found) == sorted(names), "incomplete axiom audit")
    check("depends on axioms" not in trace and "warning:" not in trace, "unexpected dependency")
    fresh = replay.read_text()
    check("DecisionBounds" in fresh, "empty replay")
    report = dict(version="4.37.1", module="DecisionBounds", imports=["Init"],
                  source_sha256=sha256(source.read_bytes()).hexdigest(),
                  build_wfail=True, checker_fresh=True, theorem_count=len(names),
                  axiom_free=sorted(names))
    target.write_text(json.dumps(report, indent=2)+"\n")
    print(len(names), "axiom-free theorem declarations, fresh replay passed")


def without_times(x):
    if isinstance(x, dict):
        return {k: without_times(v) for k, v in x.items()
                if k not in {"median_ns", "speedup", "trials_ns"}}
    return x


def clock(directory):
    with (directory/"clock.csv").open() as stream:
        rows = list(csv.DictReader(stream))
    report = json.loads((directory/"clock.json").read_text())
    for row in rows:
        times = list(map(int, row["trials_ns"].split()))
        check(len(times) == {"cpp": 7, "python": 3}[row["kernel"]] and min(times) > 0
              and median(times) == int(row["median_ns"]), "invalid trial times")
    for family, groups in [(None, report["totals"]), *report["by_family"].items()]:
        for kernel, methods in groups.items():
            for name, summary in methods.items():
                group = [r for r in rows if r["kernel"] == kernel and r["method"] == name
                         and (family is None or family == r["family"])]
                for k in ("median_ns", "sequences", "flips", "early", "steps", "unstable"):
                    check(sum(int(r[k]) for r in group) == summary[k], f"bad aggregate {k}")
                base = methods["full"]
                check(round(base["median_ns"]/summary["median_ns"], 6) == summary["speedup"],
                      "incorrect speed ratio")
                check(1-Fraction(summary["steps"], base["steps"]) == Fraction(summary["reduction"]),
                      "incorrect step reduction")
    return without_times(report), [without_times(r) for r in rows]


def compare(reference, actual):
    paths = {p.name for p in actual.iterdir()}
    check(paths == {p.name for p in reference.iterdir()}, "result inventory changed")
    check(clock(actual) == clock(reference), "clock decisions changed")
    for name in sorted(paths - {"clock.csv", "clock.json"}):
        check((actual/name).read_bytes() == (reference/name).read_bytes(), f"changed {name}")
    print("Matched all deterministic results and checked timing aggregates.")


if __name__ == "__main__":
    {"formal": formal, "compare": compare}[sys.argv[1]](*map(Path, sys.argv[2:]))
