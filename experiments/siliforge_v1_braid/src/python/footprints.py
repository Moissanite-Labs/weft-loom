"""Stable crosswalk from public table rows to the canonical manifests."""
import csv
from pathlib import Path
import sys
import planner


def footprints(directory, output):
    paths = sorted(Path(directory).glob("*.json"))
    pairs = {}
    for path in paths:
        for n in planner.CONTEXTS:
            plan = planner.read_plan(path, n)
            key = (plan["model"], plan["target"], n)
            if key in pairs:
                raise ValueError("repeated configuration")
            pairs[key] = dict(manifest=path.name, **plan["memory"], host_bytes=plan["host"]["total"],
                              **{k: plan["placement"][k] for k in
                                 ("hot_per_layer", "cold_per_layer", "pcie_worst_bytes_per_token")})
    with Path(output).open("w", newline="") as f:
        cols = ["row", "model", "target", "context", *next(iter(pairs.values()))]
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(cols)
        for i, name in enumerate(planner.PROFILES, 1):
            for device in planner.LIMITS:
                for length in planner.CONTEXTS:
                    k = (name, device, length)
                    writer.writerow([i, *k, *pairs[k].values()])


if __name__ == "__main__":
    footprints(*sys.argv[1:])
